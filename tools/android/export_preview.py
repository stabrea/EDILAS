#!/usr/bin/env python3
"""Build an arm64 EDILAS Preview. Networking requires --lantern. The result is unsigned and cannot be installed."""
import argparse
import configparser
import hashlib
import json
import os
from pathlib import Path
import re
import runpy
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET
import zipfile

PROJECT = Path(__file__).resolve().parents[2]
NAME = "EDILAS Preview"
PACKAGE = "io.github.stabrea.edilas.preview"
SAVE = "EDILAS_Preview_3D"
ANDROID = "{http://schemas.android.com/apk/res/android}"
PROVIDER = runpy.run_path(str(Path(__file__).with_name("provider_manifest.py")))
FORBIDDEN = {"INTERNET", "ACCESS_NETWORK_STATE", "REQUEST_INSTALL_PACKAGES",
             "INSTALL_PACKAGES", "REQUEST_DELETE_PACKAGES", "DELETE_PACKAGES"}
RESOURCES = {".gd", ".gdshader", ".uid", ".tscn", ".png", ".ttf", ".res", ".import"}
EXTRA = {"project.godot", "export_presets.cfg", "fonts/Cinzel-OFL.txt"}


def digest(path):
    sha = hashlib.sha256()
    with path.open("rb") as src:
        for chunk in iter(lambda: src.read(1024 * 1024), b""):
            sha.update(chunk)
    return sha.hexdigest()


def stage_project(source, stage, template, *, lantern=False):
    skip_sources = runpy.run_path(str(PROJECT / "export-local"))["skip_sources"]

    def ignore(directory, names):
        excluded = skip_sources(directory, names)
        for name in names:
            item = Path(directory) / name
            if name in excluded or name.startswith(".") or name in {"build", "dist", "export", "tools"}:
                excluded.add(name)
            elif not item.is_dir() and (not item.is_file() or (
                    item.suffix not in RESOURCES and item.relative_to(source).as_posix() not in EXTRA)):
                excluded.add(name)
        return excluded

    shutil.copytree(source, stage, ignore=ignore)
    project = stage / "project.godot"
    text = project.read_text()
    for setting in ["config/use_custom_user_dir=true", f'config/custom_user_dir_name.edilas_preview="{SAVE}"',
                    "boot_splash/show_image=false"]:
        if text.splitlines().count(setting) != 1:
            raise ValueError("Missing preview setting " + setting)
    text, edits = re.subn(r"^config/custom_user_dir_name=.*$", f'config/custom_user_dir_name="{SAVE}"',
                          text, flags=re.MULTILINE)
    if edits != 1:
        raise ValueError("Cannot isolate the default record directory")
    project.write_text(text)

    # Export a single profile. Never let Godot load release credentials or
    # inherited Android settings from another preset in this temporary project.
    preset = stage / "export_presets.cfg"
    cfg = configparser.ConfigParser(interpolation=None)
    cfg.optionxform = str
    cfg.read_string(preset.read_text())
    selected, = [s for s in cfg.sections() if cfg[s].get("name") == json.dumps(NAME)]
    header, opts = cfg[selected], cfg[selected + ".options"]
    if header["platform"] != '"Android"' or header["custom_features"] != '"edilas_preview"':
        raise ValueError("Expected a dedicated preview feature")
    required = {"package/unique_name": json.dumps(PACKAGE), "package/name": json.dumps(NAME),
                "package/signed": "false", "gradle_build/use_gradle_build": "false",
                "architectures/arm64-v8a": "true", "architectures/armeabi-v7a": "false",
                "architectures/x86_64": "false", "permissions/internet": "false",
                "permissions/custom_permissions": "PackedStringArray()",
                "splash_screen/disable_godot_boot_splash": "true",
                "splash_screen/icon": '"res://icons/emblem.png"'}
    if any(opts.get(k) != v for k, v in required.items()):
        raise ValueError("Unexpected Android preview profile")
    allowed = set(required) | {"version/code", "version/name", "splash_screen/background_color"}
    if set(opts) - allowed:
        raise ValueError("Unexpected Android export options")
    version = json.loads(opts["version/name"])
    code = int(opts["version/code"])
    if not re.fullmatch(r"1\.\d+\.\d+-preview", version) or not 1 <= code <= 2100000000:
        raise ValueError("Expected a 1.x preview")
    profile = configparser.ConfigParser(interpolation=None)
    profile.optionxform = str
    profile["preset.0"] = {key: header[key] for key in
                           ("name", "platform", "runnable", "custom_features", "export_filter",
                            "include_filter", "exclude_filter", "script_export_mode")}
    profile["preset.0.options"] = {**opts, "custom_template/release": json.dumps(str(template))}
    if lantern:
        profile["preset.0"]["custom_features"] = '"edilas_preview,edilas_lantern"'
        profile["preset.0.options"]["permissions/internet"] = "true"
    with preset.open("w") as output:
        profile.write(output, space_around_delimiters=False)
    return code, version


def verify_manifest(root, code, version, *, lantern=False):
    if (root.get("package"), root.get(ANDROID + "versionCode"), root.get(ANDROID + "versionName")) != (
            PACKAGE, str(code), version):
        raise ValueError("Wrong preview APK identity")
    PROVIDER["verify"](root, PACKAGE)
    if root.find("application").get(ANDROID + "debuggable", "false") != "false":
        raise ValueError("Debuggable APK")
    found = {item.get(ANDROID + "name", "") for item in root if item.tag.startswith("uses-permission")}
    internet = "android.permission.INTERNET"
    if lantern != (internet in found):
        raise ValueError("Unexpected preview networking profile")
    if any(name.split(".")[-1] in FORBIDDEN for name in found - {internet}):
        raise ValueError("Unexpected network or package-management permission")


def verify_files(apk):
    with zipfile.ZipFile(apk) as z:
        files = z.namelist()
        if len(files) != len(set(files)) or z.testzip():
            raise ValueError("Duplicate or corrupt APK entry")
        if {f.split("/")[1] for f in files if f.startswith("lib/") and f.endswith(".so")} != {"arm64-v8a"}:
            raise ValueError("Expected arm64 libraries only")
        if any(re.search(r"^META-INF/.*\.(sf|rsa|dsa|ec)$", f, re.I) for f in files):
            raise ValueError("Unexpected JAR signature")
        with apk.open("rb") as src:
            src.seek(z.start_dir - 16)
            if src.read(16) == b"APK Sig Block 42":
                raise ValueError("Unexpected APK signing block")
        for name in files:
            if name.startswith("assets/") and re.search(
                    r"^assets/(tests/|evidence/|tools/|updater/(source|build)\.json|export_credentials\.cfg)"
                    r"|(?:/\.env(?:\.|$)|\.(?:edilas|writing|p12|pfx|keystore|pem|key|jks)$)", name, re.I):
                raise ValueError("Private files or public update configuration entered preview")
        settings = z.read("assets/project.binary")
        if SAVE.encode() not in settings or b"edilas_preview" not in settings:
            raise ValueError("Missing preview feature or record directory")
        if not z.read("assets/fonts/Cinzel-OFL.txt"):
            raise ValueError("Missing font license")


def editor_env(godot, work):
    # Godot validates SDKs and a debug keystore even for package/signed=false.
    # Require the already provisioned portable editor to avoid creating a key.
    base = godot.parents[3] if godot.parent.name == "MacOS" else godot.parent
    data = base / "editor_data"
    settings = data / "editor_settings-4.8.tres"
    if not (base / "_sc_").is_file() or not settings.is_file():
        raise ValueError("Use a dedicated self-contained Godot 4.8 editor")
    configured = {}
    for line in settings.read_text().splitlines():
        key, _, value = line.partition(" = ")
        if key in ("export/android/java_sdk_path", "export/android/android_sdk_path",
                   "export/android/debug_keystore"):
            configured[key] = Path(json.loads(value))
    java = configured.get("export/android/java_sdk_path",data/"java-sdk-17")
    sdk = configured.get("export/android/android_sdk_path",data/"android-sdk")
    debug = data/"keystores/debug.keystore"
    if configured.get("export/android/debug_keystore",debug) != debug:
        raise ValueError("Expected the existing portable debug keystore")
    for path in (java/"bin/java", java/"bin/keytool", sdk/"platform-tools/adb", debug):
        if not path.is_absolute() or not path.is_file() or not path.stat().st_size:
            raise ValueError("Android editor is not fully provisioned: " + path.name)
    return {"HOME": str(work), "TMPDIR": str(work), "PATH": "/usr/bin:/bin",
            "LANG": "en_US.UTF-8", "JAVA_HOME": str(java), "ANDROID_HOME": str(sdk)}


def build(godot, template, sdk, out, *, lantern=False):
    tools = sdk / "build-tools/36.0.0"
    for path in [godot, template, tools / "aapt2", tools / "zipalign", sdk / "cmdline-tools/latest/bin/apkanalyzer"]:
        if not path.is_file():
            raise FileNotFoundError(path)
    if out == PROJECT or PROJECT in out.parents or template.suffix != ".apk":
        raise ValueError("Use an APK template and an output directory outside the project")
    out.mkdir(exist_ok=True, parents=True)
    dest = Path(tempfile.mkdtemp(prefix="edilas-preview-", dir=out))
    print("Local output", dest, flush=True)
    with tempfile.TemporaryDirectory(dir=dest) as tmp:
        work = Path(tmp)
        env = editor_env(godot, work)
        engine = subprocess.check_output([godot, "--version"], text=True, env=env).strip()
        if not engine.startswith("4.8.stable."):
            raise ValueError("Expected Godot 4.8 stable")
        project = work / "project"
        code, version = stage_project(PROJECT, project, template, lantern=lantern)
        sources = {str(p.relative_to(project)): digest(p) for p in sorted(project.rglob("*")) if p.is_file()}
        run = runpy.run_path(str(PROJECT / "export-android"))["run"]
        cmd = [godot, "--headless", "--path", project]
        run(cmd + ["--import"], dest / "import.log", env)
        unsigned = work / "unsigned.apk"
        run(cmd + ["--export-release", NAME, unsigned], dest / "export.log", env)
        PROVIDER["correct_unsigned"](unsigned, sdk, tools, work, PACKAGE)
        aligned = work / "aligned.apk"
        run([tools / "zipalign", "-P", "16", "4", unsigned, aligned], dest / "align.log")
        run([tools / "zipalign", "-c", "-P", "16", "4", aligned], dest / "check.log")
        root = PROVIDER["manifest"](aligned, sdk)
        verify_manifest(root, code, version, lantern=lantern)
        verify_files(aligned)
        with zipfile.ZipFile(aligned) as package:
            if lantern != (b"edilas_lantern" in package.read("assets/project.binary")):
                raise ValueError("LAN controls do not match Android permission")
        ET.ElementTree(root).write(dest / "AndroidManifest.xml", encoding="utf-8")
        info = dict(engine=engine, package=PACKAGE, version_code=code, version_name=version, signed=False, lantern=lantern,
                    save_dir=SAVE, template_sha256=digest(template), sha256=sources)
        (dest / "manifest.json").write_text(json.dumps(info, indent=2) + "\n")
        apk = dest / "EDILAS-Preview-unsigned.apk"
        (dest / "SHA256SUMS").write_text(f"{digest(aligned)}  {apk.name}\n")
        aligned.rename(apk)
    print("Unsigned. Signing is required before installation.", apk)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True, help="Portable Godot 4.8 stable executable")
    parser.add_argument("--template", type=Path, required=True, help="Godot 4.8 stable android_release.apk")
    parser.add_argument("--sdk", type=Path, required=True, help="Android SDK with build-tools 36.0.0")
    parser.add_argument("--out", type=Path, default=PROJECT.parent / "EDILAS-Local-Builds")
    parser.add_argument("--lantern", action="store_true",
                        help="Allow optional player-initiated co-op. The default preview stays offline.")
    args = parser.parse_args()
    build(args.godot.resolve(), args.template.resolve(), args.sdk.resolve(), args.out.resolve(), lantern=args.lantern)
