#!/usr/bin/env python3
"""Two actual Godot processes over loopback, in an isolated project copy."""
import argparse
import ipaddress
import hashlib
import json
from pathlib import Path
import re
import shutil
import socket
import subprocess
import tempfile
import time
import uuid

ROOT = Path(__file__).resolve().parents[1]
ENGINE = ROOT / 'godot'
TOOLS = Path(tempfile.gettempdir())
IGNORE = {'.git','.godot','evidence','docs','__pycache__','output','build','.DS_Store'}

def ignore(folder, names):
    return [n for n in names if n in IGNORE or (Path(folder)/n).is_symlink() or (Path(folder)/n/'.gdignore').exists()]

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--address', default='127.0.0.1', help='Explicit loopback or private IPv4 interface. Default is loopback only.')
    args=parser.parse_args()
    address=ipaddress.ip_address(args.address)
    if address.version != 4 or address.is_unspecified or not (address.is_loopback or address.is_private):
        parser.error('Address must be an explicit loopback or private IPv4 interface')
    address=str(address)
    out = Path(tempfile.mkdtemp(prefix='lan-pair-', dir=ROOT/'evidence'))
    print('Evidence', out, flush=True)
    with tempfile.TemporaryDirectory(prefix='lan-pair-', dir=TOOLS if TOOLS.is_dir() else None) as tmp:
        stage = Path(tmp)/'game'
        shutil.copytree(ROOT,stage,ignore=ignore)
        (stage/'evidence').mkdir()
        (stage/'evidence'/'.gdignore').touch()
        cfg=stage/'project.godot'
        original=cfg.read_text()
        patched=re.sub(r'(?m)^config/custom_user_dir_name=.*$', 'config/custom_user_dir_name="EDILAS_LAN_QA_'+uuid.uuid4().hex+'"', original)
        if patched == original:
            raise RuntimeError('Refusing to run without isolated save directory')
        cfg.write_text(patched)
        # No production save file is opened or modified by this fixture.
        cmd=[str(ENGINE),'--headless','--path',str(stage)]
        imp=subprocess.run(cmd+['--import'],capture_output=True,text=True,timeout=90)
        (out/'import.log').write_text(imp.stdout+imp.stderr)
        if imp.returncode or re.search(r'(SCRIPT ERROR|Parse Error|ERROR):', imp.stdout+imp.stderr):
            raise RuntimeError('Godot import failed. See import.log')
        with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as s:
            s.bind((address,0))
            port=s.getsockname()[1]
        base=cmd+['--script','res://multiplayer/test_pair.gd','--']
        host=subprocess.Popen(base+['host',str(port),address],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
        client=None
        try:
            ready=host.stdout.readline()
            # Godot writes a banner and blank line before our ready marker.
            header=ready
            while 'PAIR_READY' not in header and host.poll() is None:
                header += host.stdout.readline()
            if 'PAIR_READY' not in header:
                raise RuntimeError('Host failed to start: '+header[-3000:])
            with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as probe:
                for packet in (b'not json',b'{}',b'{"v":999,"t":"hello"}'):
                    probe.sendto(packet,(address,port))
            time.sleep(1.0)
            client=subprocess.Popen(base+['client',str(port),address],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
            client_text,_=client.communicate(timeout=25)
            host_text,_=host.communicate(timeout=25)
            host_text=header+host_text
            (out/'host.log').write_text(host_text)
            (out/'client.log').write_text(client_text)
            failures=[]
            def report(prefix, log):
                found=re.findall(r'^'+prefix+r' (\{.*\})$',log,re.MULTILINE)
                if len(found)!=1:
                    failures.append('missing or duplicate '+prefix)
                    return {}
                return json.loads(found[0])
            h=report('PAIR_HOST',host_text)
            c=report('PAIR_CLIENT',client_text)
            if host.returncode or client.returncode: failures.append('process failed')
            if h.get('initial_rejected',0)<3: failures.append('malformed/version packets not rejected before client join')
            if h.get('received',0)<=0 or h.get('sent',0)<=0: failures.append('host exchanged no packets')
            if not 3.7 <= h.get('position',[0])[0] < 4.0: failures.append('collision wall did not constrain motion')
            if h.get('ticks',0)<100 or h.get('tick_interval_p95_ms',-1)<0: failures.append('tick measurement missing')
            if c.get('errors') or h.get('errors'): failures.append('fixture reported failed assertions')
            for line in (host_text+'\n'+client_text).splitlines():
                if re.search(r'(SCRIPT ERROR|Parse Error|ERROR):',line): failures.append(line)
            result={'host':h,'client':c,'failures':failures,'transport':'UDP, two Godot processes','address':address,'physical_devices':False}
            (out/'results.json').write_text(json.dumps(result,indent=2)+'\n')
            print(json.dumps(result,indent=2))
            return 1 if failures else 0
        finally:
            for proc in (client,host):
                if proc and proc.poll() is None:
                    proc.kill()
                    proc.wait()
if __name__ == '__main__':
    raise SystemExit(main())
