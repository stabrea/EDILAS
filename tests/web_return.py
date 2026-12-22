#!/usr/bin/env python3
"""Check two Chromium launches against a local Web package in a disposable profile."""
import argparse
import functools
import http.server
import json
import secrets
import tempfile
import threading
import time
from pathlib import Path
from web_play import browser, action

def sample(command, name):
    # The browser animation callback is a cadence proxy, not a GPU timestamp.
    command("snapshot")
    code = """async page => {
        return await page.evaluate(() => new Promise(resolve => {
            const gl = document.querySelector("canvas").getContext("webgl2");
            const ext = gl && gl.getExtension("WEBGL_debug_renderer_info");
            const renderer = ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : "unknown";
            const samples = [];
            let t0, prev;
            function frame(now) {
                if (t0 === undefined) t0 = now;
                if (prev !== undefined) samples.push(now - prev);
                prev = now;
                if (now - t0 < 5000) return requestAnimationFrame(frame);
                samples.sort((a,b)=>a-b);
                const q = p => samples[Math.ceil(samples.length*p)-1];
                resolve({label:'LABEL',renderer,n:samples.length,duration_ms:now-t0,
                         p50:q(.5),p95:q(.95),p99:q(.99),max:q(1)});
            }
            requestAnimationFrame(frame);
        }));
    }"""
    result = command("run-code", code.replace("LABEL", name))
    data = json.loads(result.split("### Result", 1)[1].split("###", 1)[0].strip())
    print(data,flush=True)
    return data

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    parser.add_argument("--metal",action="store_true",help="Request hardware ANGLE on macOS. Confirm the backend in timing.json.")
    args = parser.parse_args()
    folder = args.build.resolve()
    assert (folder/"web/index.html").is_file() and (folder/"manifest.json").is_file()
    dest=Path(__file__).resolve().parents[1]/"evidence"
    log=Path(tempfile.mkdtemp(prefix="web-return-",dir=dest))
    print(log,flush=True)
    config = {"browser":{"browserName":"chromium","launchOptions":{"headless":True,"args":(["--use-angle=metal","--enable-gpu"] if args.metal else ["--use-angle=swiftshader"])},
                         "contextOptions":{"viewport":{"width":1280,"height":720}}}}
    (log/"profile.json").write_text(json.dumps(config))
    handler = functools.partial(http.server.SimpleHTTPRequestHandler,directory=str(folder/"web"))
    with tempfile.TemporaryDirectory(prefix="edilas-web-") as profile, http.server.ThreadingHTTPServer(("127.0.0.1",0),handler) as server:
        worker=threading.Thread(target=server.serve_forever,daemon=True)
        worker.start()
        samples=[]
        try:
            for n in [1,2]:
                call=browser(log,"edilas"+secrets.token_hex(6))
                try:
                    call("open",f"http://127.0.0.1:{server.server_port}/","--config","profile.json","--persistent","--profile",profile)
                    call("snapshot")
                    time.sleep(3)
                    action(call,"shot:title"+str(n))
                    call("press","Enter")
                    if n==1:
                        call("press","2")
                        call("press","2")
                        call("press","Escape")
                        action(call,"hold:d,570")
                        action(call,"shot:field")
                        samples.append(sample(call,"Haven"))
                        call("press","m")
                        action(call,"shot:map")
                        samples.append(sample(call,"Map"))
                        call("press","m")
                        call("press","Escape")
                        call("press","2")
                        action(call,"shot:saved")
                        time.sleep(4)
                    else:
                        action(call,"shot:records")
                        call("press","1")
                        action(call,"shot:reopened")
                    messages=call("console","--all")
                    (log/f"console{n}.log").write_text(messages)
                    assert "WebGL 2.0" in messages and "Errors: 0" in messages and "SCRIPT ERROR" not in messages
                finally:
                    call("close")
                (log/"timing.json").write_text(json.dumps(samples,indent=2))
                time.sleep(1)
        finally:
            server.shutdown()
            worker.join()
    print("Two launches complete. Compare saved, records and reopened screenshots.")
if __name__ == "__main__":
    main()
