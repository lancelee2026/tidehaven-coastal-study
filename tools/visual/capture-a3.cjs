const fs = require('node:fs/promises');
const path = require('node:path');
const browser = require('./browser.cjs');
const poses = require('./a3-cameras.json');

async function main() {
  const out = process.argv[2];
  if (!out) throw Error('Pass a destination directory.');
  const entry = process.argv[3] || 'http://127.0.0.1:4199/';
  const names={
    '01_livingroom_ocean.jpg':'02_game_day.jpg',
    '06_kitchen_details.jpg':'03_game_kitchen.jpg',
    '08_storm_livingroom.jpg':'04_game_storm.jpg',
  };
  const requested=process.argv.slice(4);
  const cameras=requested.length
    ? requested.map(id=>{
        const pose=poses.cameras.find(p=>p.file===id+'.jpg');
        if (!pose) throw Error('Unknown camera: '+id);
        return pose;
      })
    : poses.cameras.filter(p=>Object.hasOwn(names,p.file));
  const chrome = await browser();
  try {
    const page = await chrome.newPage({viewport:{width:1920,height:1080},deviceScaleFactor:1});
    const errors=[];
    page.on('pageerror',e=>errors.push(e.message));
    page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
    // The local inspection tab exposes the live player camera while leaving
    // the renderer, animation and built assets on their ordinary code paths.
    await page.route('**/scene.js', async route=>{
      const response=await route.fetch();
      const body=(await response.text()).replace(' const frames=[];', ' window.inspection={camera,draw,renderer,controller};const frames=[];');
      await route.fulfill({response,body});
    });
    await page.goto(entry);
    await page.waitForFunction(()=>window.inspection || document.querySelector('#loading').textContent.includes('失败'),null,{timeout:120000});
    if (!await page.evaluate(()=>!!window.inspection)) throw Error(errors.join('\n') || await page.locator('#loading').textContent());
    await fs.mkdir(out,{recursive:true});
    let weather='sun';
    for(const pose of cameras) {
      if(pose.weather!==weather) await page.keyboard.press('KeyR');
      weather=pose.weather;
      await page.evaluate(async p=>{
        const {camera,draw}=inspection;
        if(camera.fov!==p.verticalFovDeg || Math.abs(camera.aspect-p.aspect)>.000001) throw Error('Player camera no longer matches');
        camera.position.fromArray(p.position);
        camera.quaternion.fromArray(p.quaternionXYZW);
        camera.updateMatrixWorld(true);
        draw();
        await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)));
      },pose);
      if (!(await page.locator('button').textContent()).includes(pose.weather==='storm'?'晴天':'雨夜')) throw Error('Weather mismatch');
      if(errors.length) throw Error(errors.join('\n'));
      const file=requested.length ? pose.file : names[pose.file];
      await page.screenshot({path:path.join(out,file),type:'jpeg',quality:90,style:'aside,button { visibility: hidden !important; }'});
    }
    if(errors.length) throw Error(errors.join('\n'));
  } finally {
    await chrome.close();
  }
}
main().catch(e=>{console.error(e);process.exitCode=1});
