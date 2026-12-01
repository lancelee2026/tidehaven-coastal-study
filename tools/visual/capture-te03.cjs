const fs = require('node:fs/promises');
const path = require('node:path');
const launch = require('./browser.cjs');

const url = process.argv[2] ?? 'http://127.0.0.1:4210';
const output = process.argv[3] ?? '/tmp/tidehaven-te03-webgl';
const requested = process.argv.slice(4);

(async () => {
  const browser = await launch();
  try {
    const page = await browser.newPage({viewport:{width:1000,height:760},deviceScaleFactor:1});
    const faults = [];
    page.on('pageerror', error => faults.push(error.message));
    await page.goto(url + '/te03.html?inspect=1');
    await page.waitForFunction(() => document.body.matches('[data-ready], [data-failed]'));
    if (await page.locator('body[data-failed]').count()) throw new Error(await page.locator('#status').textContent());
    await fs.mkdir(output, {recursive:true});
    const report = await page.evaluate(() => ({
      ...window.te03.report, userAgent:navigator.userAgent,
      cases:Object.fromEntries(Object.entries(window.te03.config.scenes).map(([id,value]) => [id,Object.keys(value.cases)])),
      views:{},
    }));
    for (const [scene, cases] of Object.entries(report.cases)) {
      if (requested.length && !requested.includes(scene)) continue;
      await page.selectOption('#scene', scene);
      for (const condition of cases) {
        await page.selectOption('#condition', condition);
        const frame = await page.evaluate(() => {
          if (document.body.hasAttribute('data-failed')) throw new Error(document.querySelector('#status').textContent);
          const {pixels, points} = window.te03.latest;
          const bytes = new Uint8Array(pixels.buffer);
          let binary = '';
          for (let i=0; i<bytes.length; i+=0x4000) binary += String.fromCharCode(...bytes.subarray(i,i+0x4000));
          return {raw:btoa(binary), points, png:document.querySelector('#display').toDataURL('image/png').split(',')[1]};
        });
        const key = scene + '-' + condition;
        await fs.writeFile(path.join(output, 'webgl-' + key + '.rgba32f'), Buffer.from(frame.raw,'base64'));
        await fs.writeFile(path.join(output, 'webgl-' + key + '.png'), Buffer.from(frame.png,'base64'));
        report.views[key] = frame.points;
        console.log(key);
      }
    }
    if (faults.length) throw new Error(faults.join('\n'));
    await fs.writeFile(path.join(output,'browser.json'), JSON.stringify(report,null,2)+'\n');
  } finally { await browser.close(); }
})().catch(error => {console.error(error); process.exitCode=1;});
