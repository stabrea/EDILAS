"""Validate the signed manifest and repair Godot 4.8's non-Gradle export before signing."""
import os
from pathlib import Path
import subprocess
import xml.etree.ElementTree as ET
import zipfile


ANDROID = "{http://schemas.android.com/apk/res/android}"
FILE = "androidx.core.content.FileProvider"
STARTUP = "androidx.startup.InitializationProvider"


def manifest(apk, sdk):
    analyzer = sdk / "cmdline-tools/latest/bin/apkanalyzer"
    return ET.fromstring(subprocess.check_output([analyzer, "manifest", "print", apk]))


def providers(root):
    return root.findall("./application/provider")


def component(root, name):
    matches = [node for node in providers(root) if node.get(ANDROID + "name") == name]
    if len(matches) != 1:
        raise ValueError(f"Expected one {name} declaration")
    return matches[0]


def verify(root, package):
    names = set()
    for node in providers(root):
        for name in node.get(ANDROID + "authorities", "").split(";"):
            if not name or name in names:
                raise ValueError(f"Missing or duplicate provider authority: {name!r}")
            names.add(name)
    for name, suffix, key in [(FILE, ".fileprovider", "android.support.FILE_PROVIDER_PATHS"),
                              (STARTUP, ".androidx-startup", "androidx.profileinstaller.ProfileInstallerInitializer")]:
        node = component(root, name)
        if node.get(ANDROID + "authorities") != package + suffix or node.get(ANDROID + "exported") != "false":
            raise ValueError(f"Incorrect authority or exposure for {name}")
        metadata = [item for item in node.findall("meta-data") if item.get(ANDROID + "name") == key]
        if len(metadata) != 1:
            raise ValueError(f"Missing or duplicate metadata for {name}")
        if name == FILE and (node.get(ANDROID + "grantUriPermissions") != "true" or not metadata[0].get(ANDROID + "resource")):
            raise ValueError("FileProvider needs a paths resource and URI grants")
        if name == STARTUP and metadata[0].get(ANDROID + "value") != "androidx.startup":
            raise ValueError("Missing AndroidX startup initializer")


def correct_unsigned(apk, sdk, build_tools, work, package):
    expected = manifest(apk, sdk)
    startup = component(expected, STARTUP)
    if startup.get(ANDROID + "authorities") == package + ".androidx-startup":
        verify(expected, package)
        return
    startup.set(ANDROID + "authorities", package + ".androidx-startup")
    verify(expected, package)
    xml = "AndroidManifest.xml"
    def convert(source, target, fmt):
        subprocess.run([build_tools / "aapt2", "convert", "--output-format", fmt,
                        "-o", work / target, work / source], check=True)

    with zipfile.ZipFile(apk) as original, zipfile.ZipFile(work / "manifest.apk", "w") as slim:
        slim.writestr(xml, original.read(xml))
    convert("manifest.apk", "proto.apk", "proto")
    with zipfile.ZipFile(work / "proto.apk") as proto:
        (work / xml).write_bytes(proto.read(xml))
    lib = sdk / "cmdline-tools/latest/lib"
    protobuf, = lib.glob("external/com/google/protobuf/protobuf-java/*/*.jar")
    classpath = os.pathsep.join(map(str, [lib / "build-system/aapt2-proto/aapt2-proto.jar", protobuf]))
    subprocess.run(["java", "--class-path", classpath, Path(__file__).with_name("StartupAuthority.java"),
                    work / xml, package], check=True)
    with zipfile.ZipFile(work / "fixed-proto.apk", "w") as proto:
        proto.write(work / xml, xml)
    convert("fixed-proto.apk", "fixed.apk", "binary")
    with zipfile.ZipFile(work / "fixed.apk") as fixed:
        (work / xml).write_bytes(fixed.read(xml))
    subprocess.run(["zip", "-q", apk, xml], cwd=work, check=True)
    def canonical(root):
        return ET.canonicalize(ET.tostring(root, encoding="unicode"), strip_text=True)
    if canonical(manifest(apk, sdk)) != canonical(expected):
        raise ValueError("Recompiled manifest differs beyond the intended startup authority")
