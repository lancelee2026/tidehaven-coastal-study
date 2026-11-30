const fs = require('node:fs/promises');
const path = require('node:path');
const browser = require('./browser.cjs');
const poses = require('./a2-cameras.json');
const a21Shots = {
  '01_livingroom_ocean.jpg':'02_threejs_day.jpg',
  '08_storm_livingroom.jpg':'03_threejs_storm.jpg'
};

async function main() {
  const out = process.argv[2];
  if (!out) throw Error('Pass a destination directory.');
  const mode = process.argv[3] || 'a2';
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
      const body=(await response.text()).replace(' const frames=[];', ' window.inspection={camera,draw,renderer,controller,scene};const frames=[];');
      await route.fulfill({response,body});
    });
    await page.goto('http://127.0.0.1:'+(process.env.TIDEHAVEN_PORT || 4197)+'/?lighting='+mode);
    await page.waitForFunction(()=>window.inspection || document.querySelector('#loading').textContent.includes('失败'),null,{timeout:120000});
    if (!await page.evaluate(()=>!!window.inspection)) throw Error(errors.join('\n') || await page.locator('#loading').textContent());
    await fs.mkdir(out,{recursive:true});
    for(const pose of poses.cameras) {
      if(mode==='hdri' && !pose.file.startsWith('01')) continue;
      if(mode==='a21' && !a21Shots[pose.file]) continue;
      if(pose.weather==='storm') await page.keyboard.press('KeyR');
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
      if(mode==='a21' && pose.weather==='sun') {
        const bindings=await page.evaluate(()=>{
          const result={sofa:0, wall:0, floor:0};
          inspection.scene.traverse(node=>{
            if(!node.isMesh) return;
            const shader=node.material.customProgramCacheKey();
            if(!shader.startsWith('Tidehaven-A2/a21/')) return;
            if(/coastal-sofa/.test(node.name) && node.material.envMap) result.sofa++;
            if(shader.endsWith('/east')||shader.endsWith('/north')||shader.endsWith('/south')) result.wall++;
            if(shader.endsWith('/floor')) result.floor++;
          });
          return result;
        });
        if(!bindings.sofa || !bindings.wall || !bindings.floor) throw Error('Missing calibrated render bindings: '+JSON.stringify(bindings));
        console.log('Calibrated render bindings',bindings);
      }
      if(errors.length) throw Error(errors.join('\n'));
      await page.screenshot({path:path.join(out,mode==='a21'?a21Shots[pose.file]:pose.file),type:'jpeg',quality:90,style:'aside,button { visibility: hidden !important; }'});
    }
    if(errors.length) throw Error(errors.join('\n'));
  } finally {
    await chrome.close();
  }
}
main().catch(e=>{console.error(e);process.exitCode=1});
