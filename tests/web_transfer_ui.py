#!/usr/bin/env python3
"""Exercise Web title record transfer with an isolated synthetic save and browser."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import runpy
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TOOLS = Path(tempfile.gettempdir())
SEED = '''extends Node
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Transfer = preload("res://sync/transfer.gd")
var last_count := -1
var shown := false
func _ready() -> void:
 var a := Archive.new()
 if a.occupied(1):
  printerr("QA_FAIL namespace was not empty")
  return
 var game := Session.new()
 game.begin(1,3947,0)
 game.s.gold = 137
 if not a.write(game.s):
  printerr("QA_FAIL seed write ",a.error)
  return
 var bytes := Transfer.new().read_record("slots",1)
 var h := HashingContext.new()
 h.start(HashingContext.HASH_SHA256)
 h.update(bytes)
 print("QA_SEEDED sha256=",h.finish().hex_encode())
func _process(_delta: float) -> void:
 var count := 0
 var d := DirAccess.open("user://")
 if d:
  d.list_dir_begin()
  var name := d.get_next()
  while name != "":
   if d.current_is_dir() and name.begins_with("sync_branch_"): count += 1
   name = d.get_next()
  d.list_dir_end()
 if count != last_count:
  last_count = count
  print("QA_BRANCH_COUNT ",count)
 var m := get_tree().root.get_node_or_null("Pilgrimage")
 if m and not shown:
  var state: Variant = m.get("s")
  var db: Variant = m.get("archive")
  if state != null and db != null and str(db.get("_directory")).get_file().begins_with("sync_branch_"):
   shown = true
   print("QA_BRANCH_OPEN gold=",state.gold," slot=",state.slot)
'''


def run(args, log, **kwargs):
    result = subprocess.run([str(x) for x in args], stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True, **kwargs)
    log.write_text(result.stdout)
    if result.returncode:
        raise SystemExit(f'Command failed ({result.returncode}). See {log}')
    if re.search(r'(?:SCRIPT ERROR|Parse Error|ERROR):', result.stdout):
        raise SystemExit(f'Godot reported an error. See {log}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--playwright-module', default=os.environ.get('EDILAS_PLAYWRIGHT_MODULE',''),
                        help='Path to installed playwright package (or set EDILAS_PLAYWRIGHT_MODULE)')
    args = parser.parse_args()
    module = Path(args.playwright_module).expanduser() if args.playwright_module else None
    if not module or not (module / 'package.json').is_file():
        parser.error('Provide --playwright-module or EDILAS_PLAYWRIGHT_MODULE pointing to an installed playwright package')
    if not shutil.which('node'):
        parser.error('node is required')
    evidence = ROOT / 'evidence'
    evidence.mkdir(exist_ok=True)
    out = Path(tempfile.mkdtemp(prefix='web-transfer-ui-',dir=evidence))
    print('Evidence',out,flush=True)
    parent = TOOLS if TOOLS.is_dir() else None
    with tempfile.TemporaryDirectory(prefix='edilas-web-ui-',dir=parent) as tmp:
        stage = Path(tmp) / 'game'
        exporter = runpy.run_path(str(ROOT / 'export-local'))
        qa = 'EDILAS_QA_WebTransfer_' + out.name.replace('-','_')
        hashes = exporter['snapshot'](ROOT,stage,qa)
        cfg = stage / 'project.godot'
        contents = cfg.read_text()
        if re.search(r'^\[autoload\]',contents,re.MULTILINE):
            raise SystemExit('Project already has an autoload section; adapt test seeding safely')
        cfg.write_text(contents+'\n[autoload]\nQASeed="*res://qa_seed.gd"\n')
        (stage/'qa_seed.gd').write_text(SEED)
        (out/'snapshot.json').write_text(json.dumps({'qa_user_dir':qa,'source_sha256':hashes},indent=2)+'\n')
        web=out/'web';web.mkdir()
        engine=ROOT/'godot'
        run([engine,'--headless','--path',stage,'--import'],out/'import.log',timeout=180)
        run([engine,'--headless','--path',stage,'--export-release','Web',web/'index.html'],out/'export.log',timeout=180)
        env=os.environ.copy();env['EDILAS_PLAYWRIGHT_MODULE']=str(module.resolve())
        run(['node',ROOT/'tests/web_transfer_ui.cjs',out],out/'browser-run.log',env=env,timeout=120)
    print('Web transfer UI test passed. Evidence',out,flush=True)

if __name__=='__main__':
    main()
