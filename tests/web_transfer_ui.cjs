'use strict';
// Local-only browser check. The supplied directory contains a unique QA export.
const { chromium } = require(process.env.EDILAS_PLAYWRIGHT_MODULE);
const http = require('http');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const out = path.resolve(process.argv[2]);
const web = path.join(out, 'web');
const mime = { '.html':'text/html', '.js':'application/javascript', '.wasm':'application/wasm', '.pck':'application/octet-stream', '.png':'image/png' };
const lines = [];
const note = (...args) => { const line = args.join(' '); lines.push(line); console.log(line); };
const assert = (ok, what) => { if (!ok) throw new Error(what); note('PASS', what); };
const waitFor = async (predicate, label, ms=12000) => {
  const until = Date.now() + ms;
  while (Date.now() < until) { if (predicate()) return; await new Promise(r => setTimeout(r,100)); }
  throw new Error('Timed out waiting for ' + label);
};
(async () => {
  const server = http.createServer((req,res) => {
    const name = decodeURIComponent((req.url || '/').split('?')[0]).replace(/^\/+/, '');
    const file = path.resolve(web,name);
    if (!file.startsWith(web + path.sep) || !fs.existsSync(file) || !fs.statSync(file).isFile()) return res.writeHead(404).end();
    res.setHeader('Content-Type',mime[path.extname(file)] || 'application/octet-stream');
    fs.createReadStream(file).pipe(res);
  });
  let browser;
  try {
    await new Promise(resolve => server.listen(0,'127.0.0.1',resolve));
    browser = await chromium.launch({headless:true,args:['--use-angle=swiftshader']});
    const context = await browser.newContext({acceptDownloads:true,viewport:{width:1280,height:720}});
    const page = await context.newPage();
    let pageErrors = [];
    page.on('console', m => note('CONSOLE', m.type(), m.text()));
    page.on('pageerror', e => { pageErrors.push(String(e)); note('PAGEERROR',String(e)); });
    // A persistent handler is installed before any clicks, in addition to event waits.
    page.on('filechooser', () => note('FILE_CHOOSER'));
    await page.goto(`http://127.0.0.1:${server.address().port}/index.html`);
    await waitFor(() => lines.some(x => x.includes('QA_SEEDED sha256=')), 'synthetic record');
    await waitFor(() => lines.some(x => x.includes('QA_BRANCH_COUNT 0')), 'empty branch namespace');
    await page.waitForTimeout(1200);
    await page.screenshot({path:path.join(out,'01-title.png')});
    await page.mouse.click(180,500);
    await page.waitForTimeout(700);
    await page.screenshot({path:path.join(out,'02-transfer.png')});
    const downloadWait = page.waitForEvent('download',{timeout:12000});
    await page.mouse.click(400,350);
    const download = await downloadWait;
    const downloaded = path.join(out,'synthetic.edilas');
    await download.saveAs(downloaded);
    const bytes = fs.readFileSync(downloaded);
    const digest = crypto.createHash('sha256').update(bytes).digest('hex');
    const seed = lines.find(x=>x.includes('QA_SEEDED sha256='));
    assert(bytes.length > 0 && seed.includes(digest), 'download bytes match the isolated source');
    await page.waitForTimeout(600);
    const firstWait = page.waitForEvent('filechooser',{timeout:12000});
    await page.mouse.click(400,270);
    const late = await firstWait;
    await page.mouse.click(960,90); // Back cancels pending transfer.
    await page.waitForTimeout(400);
    try { await late.setFiles(downloaded); note('LATE_SELECTION dispatched to detached input'); }
    catch (e) { note('LATE_SELECTION rejected',String(e)); }
    await page.waitForTimeout(800);
    assert(!lines.some(x=>x.includes('QA_BRANCH_COUNT 1')), 'late picker result does not create a branch');
    await page.mouse.click(180,500);
    await page.waitForTimeout(600);
    await page.screenshot({path:path.join(out,'03-after-cancel.png')});
    const secondWait = page.waitForEvent('filechooser',{timeout:12000});
    await page.mouse.click(400,270);
    const chooser = await secondWait;
    await chooser.setFiles(downloaded);
    await waitFor(() => lines.some(x=>x.includes('QA_BRANCH_COUNT 1')), 'new branch after import');
    await page.waitForTimeout(700);
    await page.screenshot({path:path.join(out,'04-imported.png')});
    await page.mouse.click(400,425);
    await waitFor(() => lines.some(x=>x.includes('QA_BRANCH_OPEN gold=137 slot=1')), 'open imported branch');
    await page.screenshot({path:path.join(out,'05-opened.png')});
    assert(pageErrors.length === 0, 'no page exceptions');
    note('PASS actual Web title export, cancellation, import and branch opening');
    await context.close();
  } catch (error) {
    note('FAIL',error && error.stack ? error.stack : String(error));
    process.exitCode = 1;
  } finally {
    if (browser) await browser.close();
    server.close();
    fs.writeFileSync(path.join(out,'browser-console.log'),lines.join('\n')+'\n');
  }
})();
