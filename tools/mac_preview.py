#!/usr/bin/env python3
"""Build a separate, local-only Apple Silicon preview using an installed EDILAS runtime."""
import argparse
import hashlib
import os
from pathlib import Path
import plistlib
import runpy
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BUILDER = runpy.run_path(str(ROOT / 'export-local'))
TITLE = 'EDILAS Preview'
APP_ID = 'io.github.stabrea.edilas.preview'
PROFILE = 'EDILAS_Preview_3D'


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--runtime', type=Path, default=Path('/Applications/EDILAS.app'))
    cli.add_argument('--out', type=Path, required=True)
    args = cli.parse_args()
    parent = args.out.expanduser().resolve()
    base = args.runtime.expanduser().resolve()
    if parent in (ROOT, base) or any(p in parent.parents for p in (base, ROOT)):
        cli.error('Output must be outside the project and the installed game')
    subprocess.run(['codesign', '--verify', '--deep', '--strict', base], check=True)
    engine = subprocess.check_output([ROOT/'godot', '--version']).strip()
    runtime = base/'Contents/MacOS/EDILAS'
    with (base/'Contents/Info.plist').open('rb') as f:
        info = plistlib.load(f)
    if info.get('CFBundleIdentifier') != 'io.github.stabrea.edilas' or info.get('CFBundleExecutable') != 'EDILAS':
        raise RuntimeError('Expected an installed EDILAS app')
    if not engine.startswith(b'4.8.stable.') or engine != subprocess.check_output([runtime,'--version']).strip():
        raise RuntimeError('Runtime and editor versions must match')
    parent.mkdir(exist_ok=True, parents=True)
    dest = Path(tempfile.mkdtemp(prefix='private-', dir=parent))
    pack = dest/'EDILAS-preview.pck'
    app = dest/(TITLE+'.app')
    with tempfile.TemporaryDirectory(dir=dest) as scratch:
        stage = Path(scratch)/'source'
        BUILDER['snapshot'](ROOT,stage,PROFILE)
        for name in ['build.json','source.json']:
            (stage/'updater'/name).unlink(missing_ok=True)
        cfg = stage/'export_presets.cfg'
        preset = cfg.read_text().split('[preset.1]\n',1)[1].split('[preset.2]',1)[0]
        preset = ('[preset.0]\ncustom_features="edilas_preview"\n'+preset).replace('preset.1.options','preset.0.options')
        cfg.write_text(preset.replace('io.github.stabrea.edilas"', APP_ID+'"'))
        BUILDER['run'](['--path',stage,'--import'], dest/'import.log')
        BUILDER['run'](['--path',stage,'--export-pack','macOS',pack], dest/'pack.log')
        BUILDER['verify_pack'](dest/'pack.log',pack,stage)
        contents = pack.read_bytes()
        if any(word in contents for word in (b'updater/source.json',b'updater/build.json',b'EDILAS_Pilgrimage_G4_1218')) or PROFILE.encode() not in contents:
            raise RuntimeError('Check the preview isolation settings')
    # Copy only the needed executable, icon and privacy notice into a fresh bundle.
    res = app/'Contents/Resources'
    res.mkdir(parents=True)
    (app/'Contents/MacOS').mkdir()
    shutil.copy2(runtime,app/'Contents/MacOS/EDILAS')
    for name in ('icon.icns','PrivacyInfo.xcprivacy'):
        shutil.copy2(base/'Contents/Resources'/name,res/name)
    shutil.copy2(pack,res/'EDILAS.pck')
    info.update(CFBundleIdentifier=APP_ID, CFBundleDisplayName=TITLE, CFBundleName=TITLE,
                CFBundleShortVersionString='1.2.0', CFBundleVersion='4')
    with (app/'Contents/Info.plist').open('xb') as f:
        plistlib.dump(info,f)
    subprocess.run(['codesign','--force','--sign','-','--timestamp=none',app],check=True)
    subprocess.run(['codesign','--verify','--strict','--deep',app],check=True)
    (dest/'SHA256SUMS').write_text(''.join(
        hashlib.sha256(p.read_bytes()).hexdigest()+'  '+str(p.relative_to(dest))+'\n'
        for p in sorted([pack,*app.rglob('*')]) if p.is_file()))
    print(app)

if __name__ == '__main__':
    main()
