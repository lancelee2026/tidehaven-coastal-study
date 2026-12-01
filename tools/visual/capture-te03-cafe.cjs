const fs = require('node:fs/promises');
const path = require('node:path');
const launch = require('./browser.cjs');
const views = require('../../web/assets/te02/views.json').filter(v => ['cafe-day','cafe-overcast','cafe-night'].includes(v.id));

const origin = process.argv[2] ?? 'http://127.0.0.1:4210';
const dest = process.argv[3] ?? '/tmp/tidehaven-te03-cafe';
const width = 960, height = 540;

(async () => {
  await fs.mkdir(dest,{recursive:true});
  const browser = await launch();
  try {
    const page = await browser.newPage({viewport:{width,height},deviceScaleFactor:1});
    await page.goto(origin + '/te01.html?world=cafe&inspect=1');
    await page.waitForFunction(() => window.te01 || document.body.hasAttribute('data-failed'),null,{timeout:90000});
    for (const view of views) {
      const frame = await page.evaluate(async ({view,width,height}) => {
        const {captureLinear,encodeDisplay} = await import('/engine/linear-capture.js');
        const {world,camera,scene,renderer,setWeather,draw,effects} = window.te01;
        renderer.setAnimationLoop(null);
        setWeather(view.weather);
        camera.position.copy(world.point(view.at));
        camera.lookAt(world.point(view.look));
        camera.updateMatrixWorld(true);
        draw();
        effects.rain.visible=false;
        const previousFog=scene.fog;
        scene.fog=null;
        let pixels;
        try { pixels=captureLinear(renderer,scene,camera,width,height); }
        finally { scene.fog=previousFog; }
        const bytes=new Uint8Array(pixels.buffer);
        let output='';
        for(let i=0;i<bytes.length;i+=0x4000) output+=String.fromCharCode(...bytes.subarray(i,i+0x4000));
        const picture=document.createElement('canvas');
        picture.width=width;picture.height=height;
        picture.getContext('2d').putImageData(new ImageData(encodeDisplay(pixels),width,height),0,0);
        return {raw:btoa(output),image:picture.toDataURL('image/png').split(',')[1]};
      },{view,width,height});
      await fs.writeFile(path.join(dest,'webgl-'+view.id+'.rgba32f'),Buffer.from(frame.raw,'base64'));
      await fs.writeFile(path.join(dest,'webgl-'+view.id+'.png'),Buffer.from(frame.image,'base64'));
      console.log(view.id);
    }
  } finally { await browser.close(); }
})().catch(e=>{console.error(e);process.exitCode=1;});
