"""Run the exported GDScript from two existing APKs against one disposable record."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import zipfile


def main(old_apk, new_apk):
    project = Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory(prefix="edilas-upgrade-") as temp:
        folder = Path(temp)
        for version, apk, steps in [("old", old_apk, ["write"]), ("new", new_apk, ["read", "reopen"])]:
            pack = folder / (version + ".zip")
            with zipfile.ZipFile(apk) as source, zipfile.ZipFile(pack, "w") as dest:
                for name in source.namelist():
                    if name.startswith("assets/") and not name.endswith("/"):
                        dest.writestr(name[7:], source.read(name))
                dest.write(project / "tests/updater_save_probe.gd", "upgrade_probe.gd")
                dest.writestr("override.cfg", '[application]\nconfig/custom_user_dir_name="EDILAS_QA_' + folder.name + '"\n')
            for step in steps:
                env = dict(os.environ, EDILAS_UPGRADE_QA=temp, EDILAS_UPGRADE_STEP=step)
                result = subprocess.run([project / "godot", "--headless", "--main-pack", pack,
                                         "--log-file", folder / "run.log", "--script", "res://upgrade_probe.gd"],
                                        cwd=folder, env=env, capture_output=True, text=True, timeout=40)
                output = result.stdout + result.stderr
                print(output, flush=True)
                if result.returncode or "ERROR:" in output or "save " + step + " OK" not in output:
                    return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
