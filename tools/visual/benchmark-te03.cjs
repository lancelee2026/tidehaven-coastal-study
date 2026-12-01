const fs = require('node:fs/promises');
const launch = require('./browser.cjs');
const views = require('../../web/assets/te02/views.json');

const duration = Number(process.env.TE03_SECONDS ?? 60);
const repeats = Number(process.env.TE03_REPEATS ?? 3);
if (!(duration > 0 && Number.isInteger(repeats) && repeats > 0)) throw new Error('Invalid test duration or repeat count');
const output = process.argv[2] ?? '/tmp/te03-perf.json';
const view = views.find(x => x.id === 'cafe-day');
const runs = [4208,4209,4210].map((port,i) => ({
  origin:'http://127.0.0.1:' + port, label:'TE0' + (i+1), mode:'beauty', seconds:duration, repeats,
}));
for (const mode of ['no-probe','no-contact','no-shadow']) {
  runs.push({...runs[2],mode,seconds:Math.min(duration,15),repeats:1});
}
const results = {browserTarget:{width:1280,height:720,dpr:1},weather:'day',thermal:'not logged',runs:[]};

async function measure(page, seconds) {
  return page.evaluate(async seconds => {
    const {renderer,scene,region,env} = window.te01;
    const gl = renderer.getContext(), name = gl.getExtension('WEBGL_debug_renderer_info');
    const timer = gl.getExtension('EXT_disjoint_timer_query_webgl2');
    const pct = (source,p) => source.length ? [...source].sort((a,b)=>a-b)[Math.floor((source.length-1)*p)] : null;
    const stats = samples => ({samples:samples.length,p50:pct(samples,.5),p95:pct(samples,.95),p99:pct(samples,.99)});
    const raf = [], submit = [], gpu = [], pending = [];
    const next = () => new Promise(requestAnimationFrame);
    const warm = performance.now();
    while ((performance.now()-warm)<2500) await next();
    const original = renderer.render;
    let submitted=0, counted=0, busy=false, disjoint=0, calls=0, triangles=0, textures=0;
    renderer.render = function(active,camera) {
      if (active !== scene || busy) return original.call(this,active,camera);
      busy = true;
      const q = timer && counted%10===0 && pending.length<8 ? gl.createQuery() : null;
      counted++;
      if (q) gl.beginQuery(timer.TIME_ELAPSED_EXT,q);
      const start = performance.now();
      try { return original.call(this,active,camera); }
      finally {
        submit.push(performance.now()-start);
        if (q) { gl.endQuery(timer.TIME_ELAPSED_EXT); pending.push(q); submitted++; }
        calls = renderer.info.render.calls;
        triangles = renderer.info.render.triangles;
        textures = Math.max(textures,renderer.info.memory.textures);
        busy = false;
      }
    };
    let previous = await next();
    const began = previous;
    try {
      while (previous-began<seconds*1000) {
        const current = await next();
        raf.push(current-previous);
        previous=current;
        if (!timer) continue;
        if (gl.getParameter(timer.GPU_DISJOINT_EXT)) {
          disjoint++;
          while (pending.length) gl.deleteQuery(pending.pop());
          continue;
        }
        while (pending.length && gl.getQueryParameter(pending[0],gl.QUERY_RESULT_AVAILABLE)) {
          const query=pending.shift();
          gpu.push(gl.getQueryParameter(query,gl.QUERY_RESULT)/1e6);
          gl.deleteQuery(query);
        }
      }
    } finally {
      renderer.render = original;
      while(pending.length) gl.deleteQuery(pending.pop());
    }
    return {elapsedMs:previous-began,rafMs:stats(raf),renderSubmitMs:stats(submit),gpuMs:timer ? stats(gpu) : null,
      gpuQueries:submitted,disjoint,renderer:name ? gl.getParameter(name.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER),
      userAgent:navigator.userAgent,weather:env.state.id,calls,triangles,peakTextureCount:textures,
      probeBytes:region.bytes ?? (8*3*4),resolution:[renderer.domElement.width,renderer.domElement.height],dpr:devicePixelRatio};
  }, seconds);
}

(async () => {
  const browser = await launch();
  try {
    for (const config of runs) {
      for (let repeat=0; repeat<config.repeats; repeat++) {
        const page = await browser.newPage({viewport:{width:1280,height:720},deviceScaleFactor:1});
        const traffic = new Map();
        page.on('response',r=>{
          if (r.url().startsWith(config.origin+'/')) traffic.set(r.url(),Number(r.headers()['content-length'])||0);
        });
        await page.goto(config.origin+'/te01.html?world=cafe&inspect=1&weather=day');
        await page.waitForFunction(()=>window.te01||document.body.hasAttribute('data-failed'),null,{timeout:90000});
        await page.evaluate(v=>{
          const {camera,world,setWeather}=window.te01;
          setWeather('day');
          camera.position.copy(world.point(v.at));
          camera.lookAt(world.point(v.look));
          camera.updateMatrixWorld(true);
        }, view);
        await page.selectOption('#view',config.mode);
        const data = await measure(page,config.seconds);
        data.transferContentLength=[...traffic.values()].reduce((a,b)=>a+b,0);
        results.runs.push({build:config.label,mode:config.mode,sample:repeat+1,...data});
        await page.close();
        await fs.writeFile(output,JSON.stringify(results,null,2)+'\n');
        console.log(config.label,config.mode,repeat+1,data.rafMs.p95,data.renderSubmitMs.p95,data.gpuMs?.p95 ?? 'GPU unavailable');
      }
    }
  } finally { await browser.close(); }
})().catch(error=>{console.error(error);process.exitCode=1;});
