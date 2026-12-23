"""Run with python3 -B tools/android/test_export_preview.py. No engine or device required."""
from pathlib import Path
import tempfile
import unittest
import xml.etree.ElementTree as ET
import zipfile

if __package__:
    from . import export_preview as preview
else:
    import export_preview as preview


class PreviewTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.source = self.root / "source"
        self.source.mkdir()
        for name in ("project.godot", "export_presets.cfg"):
            (self.source / name).write_bytes((preview.PROJECT / name).read_bytes())
        self.stage = self.root / "stage"
        self.template = self.root / "android_release.apk"

    def test_preview_only(self):
        for name in [".env", "export_credentials.cfg", "records/1.edilas", "1.edilas.writing",
                     "updater/source.json", "updater/build.json", "test.p12", "user.jks",
                     "tests/a.gd", ".godot/state.res", "evidence/record.png", "notes.txt", "private.json"]:
            file = self.source / name
            file.parent.mkdir(exist_ok=True)
            file.write_text("excluded")
        (self.source / "main.gd").write_text("extends Node")
        (self.source / "symlink.gd").symlink_to("main.gd")
        preview.stage_project(self.source, self.stage, self.template)
        names = {p.name for p in self.stage.rglob("*") if p.is_file()}
        self.assertEqual(names, {"export_presets.cfg", "project.godot", "main.gd"})
        preset = (self.stage / "export_presets.cfg").read_text()
        self.assertEqual(preset.count("[preset."), 2)
        self.assertIn(f'custom_template/release="{self.template}"', preset)
        self.assertIn(f'package/unique_name="{preview.PACKAGE}"', preset)
        self.assertNotIn("Google Play", preset)
        self.assertIn(f'config/custom_user_dir_name="{preview.SAVE}"', (self.stage / "project.godot").read_text())

    def test_lantern_requires_opt_in(self):
        preview.stage_project(self.source, self.stage, self.template, lantern=True)
        preset = (self.stage / "export_presets.cfg").read_text()
        self.assertIn('custom_features="edilas_preview,edilas_lantern"',preset)
        self.assertIn('permissions/internet=true',preset)
        self.assertNotIn('REQUEST_INSTALL_PACKAGES',preset)
        self.assertIn('package/signed=false',preset)
        self.assertFalse((self.stage/"updater/source.json").exists())

    def test_reject_signing(self):
        cfg = self.source / "export_presets.cfg"
        cfg.write_text(cfg.read_text().replace("package/signed=false", "package/signed=true"))
        with self.assertRaises(ValueError):
            preview.stage_project(self.source, self.stage, self.template)

    def test_environment(self):
        editor = self.root / "Godot.app/Contents/MacOS/Godot"
        (self.root / "_sc_").touch()
        data = self.root / "editor_data"
        data.mkdir()
        cfg = data / "editor_settings-4.8.tres"
        cfg.write_text("")
        with self.assertRaises(ValueError):
            preview.editor_env(editor, self.root)
        for name in ("java-sdk-17/bin/java","java-sdk-17/bin/keytool","android-sdk/platform-tools/adb"):
            f = data/name
            f.parent.mkdir(parents=True, exist_ok=True)
            f.write_text("fixture")
        with self.assertRaises(ValueError):
            preview.editor_env(editor, self.root)
        (data/"keystores").mkdir()
        (data/"keystores/debug.keystore").write_text("fixture")
        self.assertEqual(preview.editor_env(editor,self.root)["JAVA_HOME"],str(data/"java-sdk-17"))
        cfg.write_text(f'export/android/debug_keystore = "{data}/other"')
        with self.assertRaises(ValueError):
            preview.editor_env(editor, self.root)

    def test_final_manifest(self):
        pkg = preview.PACKAGE
        xml = ET.fromstring(f'''<manifest xmlns:android="http://schemas.android.com/apk/res/android"
            package="{pkg}" android:versionCode="1" android:versionName="1.0.1-preview">
            <application>
            <provider android:name="androidx.core.content.FileProvider" android:exported="false"
                      android:grantUriPermissions="true" android:authorities="{pkg}.fileprovider">
              <meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/paths"/>
            </provider>
            <provider android:name="androidx.startup.InitializationProvider" android:exported="false"
                      android:authorities="{pkg}.androidx-startup">
              <meta-data android:name="androidx.profileinstaller.ProfileInstallerInitializer" android:value="androidx.startup"/>
            </provider></application></manifest>''')
        preview.verify_manifest(xml, 1, "1.0.1-preview")
        with self.assertRaises(ValueError):
            preview.verify_manifest(xml, 2, "1.0.1-preview")
        for name in ("INTERNET", "REQUEST_INSTALL_PACKAGES"):
            node = ET.SubElement(xml, "uses-permission-sdk-23", {preview.ANDROID + "name": "android.permission." + name})
            with self.assertRaises(ValueError):
                preview.verify_manifest(xml, 1, "1.0.1-preview")
            xml.remove(node)
        with self.assertRaises(ValueError):
            preview.verify_manifest(xml, 1, "1.0.1-preview", lantern=True)
        net=ET.SubElement(xml,"uses-permission",{preview.ANDROID+"name":"android.permission.INTERNET"})
        preview.verify_manifest(xml, 1, "1.0.1-preview", lantern=True)
        install=ET.SubElement(xml,"uses-permission",{preview.ANDROID+"name":"android.permission.REQUEST_INSTALL_PACKAGES"})
        with self.assertRaises(ValueError):
            preview.verify_manifest(xml, 1, "1.0.1-preview", lantern=True)
        xml.remove(net)
        xml.remove(install)
        xml.findall("./application/provider")[1].set(preview.ANDROID + "authorities", pkg + ".fileprovider")
        with self.assertRaises(ValueError):
            preview.verify_manifest(xml, 1, "1.0.1-preview")

    def test_apk_entries(self):
        with zipfile.ZipFile(self.template, "w") as z:
            z.writestr("lib/arm64-v8a/libgodot_android.so", b"stub")
            z.writestr("assets/project.binary", b"edilas_preview EDILAS_Preview_3D")
            z.writestr("assets/fonts/Cinzel-OFL.txt", b"test")
        preview.verify_files(self.template)
        with zipfile.ZipFile(self.template, "a") as z:
            z.writestr("assets/updater/source.json", b"{}")
        with self.assertRaises(ValueError):
            preview.verify_files(self.template)


if __name__ == "__main__":
    unittest.main()
