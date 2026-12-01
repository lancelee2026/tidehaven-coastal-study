const assert=require('node:assert/strict');
const fs=require('node:fs/promises');
const path=require('node:path');
const browser=require('./browser.cjs');
const views=require('../../web/assets/te02/views.json');

const base=process.argv[2]??'http://127.0.0.1:4209';
const frozen=process.env.TE01_BASE??'http://127.0.0.1:4208';
const a87=process.env.A87_BASE??'http://127.0.0.1:4207';
const output=process.argv[3]??'/tmp/tidehaven-te02-runtime';
const spread=(a,b)=>Math.max(...a.map((v,i)=>Math.abs(v-b[i])));
const luma=([r,g,b])=>r*.2126+g*.7152+b*.0722;

async function open(chrome,origin,world,layout){
  const page=await chrome.newPage({viewport:{width:1280,height:720},deviceScaleFactor:1});
  const errors=[],files=new Map();
  page.on('pageerror',e=>errors.push(e.message));
  page.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
  page.on('response',r=>{
    const u=new URL(r.url());
    if(u.origin===origin)files.set(u.pathname,Number(r.headers()['content-length'])||0);
  });
  await page.goto(origin+'/te01.html?inspect=1&world='+world+(layout?'&layout='+layout:''));
  await page.waitForFunction(()=>window.te01||document.body.hasAttribute('data-failed'),null,{timeout:90000});
  assert(await page.evaluate(()=>!!window.te01),errors.join('\n')+' '+await page.locator('#loading').textContent());
  return {page,errors,files};
}

async function aim(page,view){
  await page.evaluate(v=>{
    const {world,camera,walk,draw}=te01;
    if(walk.blocked(v.at[0],v.at[2]))throw new Error('Acceptance camera is in solid geometry: '+v.id);
    camera.position.copy(world.point(v.at));
    camera.lookAt(world.point(v.look));
    camera.updateMatrixWorld(true);
    draw();
  },view);
}

async function shot(page,file) {
  await page.screenshot({path:path.join(output,file+'.jpg'),type:'jpeg',quality:89,
    style:'header,footer{visibility:hidden}'});
}

async function walkThrough(page,door){
  await page.evaluate(async x=>{
    const {walk,world,camera,draw,renderer}=te01;
    if(!walk.blocked(x-.79,2.41))throw new Error('Wall collision missing');
    camera.position.copy(world.point([x,1.64,3.11]));
    const end=world.point([x,1.64,1.45]);
    camera.lookAt(end);
    renderer.setAnimationLoop(null);
    try{
      walk.keys.add('KeyW');
      for(let i=0;i<19;i++)walk.advance(.042);
    }finally{
      walk.keys.delete('KeyW');
      document.dispatchEvent(new Event('visibilitychange'));
    }
    const p=camera.position.clone().applyMatrix4(world.localFromWorld);
    if(p.z>1.62 || p.z<1.10)throw new Error('Passage trace '+p.toArray());
    draw();
  },door);
}

async function sample(page,at,norm,channel=null){
  return page.evaluate(async ([at,norm,channel])=>{
    const T=await import('three'),{world,region}=te01;
    const n=new T.Vector3().fromArray(norm).transformDirection(world.group.matrixWorld);
    return region.sample(world.point(at),n,channel).toArray();
  },[at,norm,channel]);
}

async function measure(page){
  return page.evaluate(async ()=>{
    const {renderer,draw,region,env}=te01;
    const gl=renderer.getContext();
    const ext=gl.getExtension('WEBGL_debug_renderer_info');
    const pct=(samples,p)=>[...samples].sort((a,b)=>a-b)[Math.floor((samples.length-1)*p)];
    const drawMs=[],raf=[];
    for(let i=0;i<12;i++)await new Promise(requestAnimationFrame);
    let elapsed=0,last=performance.now();
    for(let i=0;i<30;i++){
      const frame=await new Promise(requestAnimationFrame);
      raf.push(frame-last);last=frame;
      elapsed+=raf.at(-1);
    }
    renderer.setAnimationLoop(null);
    for(let i=0;i<30;i++){
      await new Promise(requestAnimationFrame);
      const t=performance.now();draw();drawMs.push(performance.now()-t);
    }
    document.dispatchEvent(new Event('visibilitychange'));
    return {calls:renderer.info.render.calls,triangles:renderer.info.render.triangles,
      rgba16fBytes:region.bytes??0,exposure:renderer.toneMappingExposure,weather:env.state.id,
      drawSubmitMedianMs:pct(drawMs,.5),drawSubmitP95Ms:pct(drawMs,.95),
      rafMedianMs:pct(raf,.5),rafP95Ms:pct(raf,.95),elapsedMs:elapsed,samples:drawMs.length,
      renderer:ext?gl.getParameter(ext.UNMASKED_RENDERER_WEBGL):gl.getParameter(gl.RENDERER),
      browser:navigator.userAgent,width:renderer.domElement.width,height:renderer.domElement.height,dpr:devicePixelRatio};
  });
}

async function testLab(page,report){
  const p=[.3,.95,.55], nx=[1,0,0], up=[0,1,0], down=[0,-1,0];
  await walkThrough(page,-1.2);
  await page.evaluate(()=>te01.setWeather('day'));
  report.L01={pos:p,positiveX:await sample(page,p,nx),negativeX:await sample(page,p,[-1,0,0]),
    skyUp:await sample(page,p,up,'day'),skyDown:await sample(page,p,down,'day')};
  assert(spread(report.L01.positiveX,report.L01.negativeX)>.001);
  assert(spread(report.L01.skyUp,report.L01.skyDown)>.001);

  await aim(page,views.find(x=>x.id==='lab-night'));
  await page.evaluate(()=>te01.setWeather('night'));
  const on=await sample(page,p,up);
  const read=()=>page.evaluate(()=>{
    const t=te01;t.draw();
    return {direct:t.fixtures.map(f=>f.light.intensity),bounce:t.region.uniforms.teFixture.value,exposure:t.renderer.toneMappingExposure};
  });
  const meterOn=await read();
  await page.keyboard.press('KeyL');
  const off=await sample(page,p,up),meterOff=await read();
  assert(meterOn.direct[0]>0&&meterOn.bounce===1&&meterOff.direct[0]===0&&meterOff.bounce===0);
  assert(luma(on)>luma(off)&&meterOn.exposure===meterOff.exposure);
  report.L03={on,off,meterOn,meterOff};
  await shot(page,'webgl-lab-fixtures-off');
  await page.keyboard.press('KeyL');
  await page.locator('#view').selectOption('direct');
  assert(await page.evaluate(()=>te01.region.uniforms.teProbeOn.value===0&&!te01.env.indirect.value));
  await page.locator('#view').selectOption('diffuse-only');
  assert(await page.evaluate(()=>te01.fixtures[0].light.intensity===0&&te01.region.uniforms.teFixture.value>0));
  await page.locator('#view').selectOption('no-shadow');
  assert(await page.evaluate(()=>!te01.renderer.shadowMap.enabled));
  await page.locator('#view').selectOption('no-probe');
  assert(await page.evaluate(()=>te01.renderer.shadowMap.enabled&&te01.region.uniforms.teProbeOn.value===0));
  await page.locator('#view').selectOption('beauty');

  await page.evaluate(()=>te01.setWeather('day'));
  const footprint=()=>page.evaluate(()=>{
    const {contact,renderer,draw}=te01;draw();
    const {width,height}=contact.target, bytes=new Uint8Array(width*height*4);
    renderer.readRenderTargetPixels(contact.target,0,0,width,height,bytes);
    let count=0,checksum=0;
    for(let k=0;k<bytes.length;k+=4)if(bytes[k]<230){count++;checksum=(checksum+k*bytes[k])>>>0;}
    return {count,checksum};
  });
  const initial=await footprint();
  await page.locator('#move-sample').click();
  const moved=await footprint();
  assert(initial.count>0&&initial.checksum!==moved.checksum);
  report.L08={before:initial,after:moved};
  for(let i=0;i<3;i++)await page.locator('#move-sample').click();
  await page.locator('#duplicate').click();
  await page.waitForFunction(()=>te01.world.group.getObjectByName('duplicate-1'));
  assert(await page.evaluate(()=>{
    const root=te01.world.group;
    const leaf=o=>{let match;o.traverse(x=>{if(!match&&x.userData.materialClass==='foliage'&&x.isMesh)match=x;});return match;};
    const a=leaf(root.getObjectByName('pot')),b=leaf(root.getObjectByName('duplicate-1'));
    return a.geometry===b.geometry&&a.material!==b.material&&a.material.color.getHex()!==b.material.color.getHex();
  }));
  const rest=await page.evaluate(()=>{
    const {scene,world,camera,draw,effects}=te01;
    let leaves=0,glazing=0;
    scene.traverse(o=>{
      if(o.userData.materialClass==='foliage'&&o.isMesh){if(o.material.emissiveIntensity!==0)throw new Error('Foliage emitted');leaves++;}
      if(o.userData.materialClass==='glass'&&o.isMesh){if(o.castShadow)throw new Error('Glass blocked direct');glazing++;}
    });
    const tree=world.group.getObjectByName('olive');
    camera.position.copy(world.point([-3.4,1.64,4.7]));camera.lookAt(tree.position);draw();
    const a=tree.levels.map(v=>v.object.visible);
    camera.position.copy(world.point([14.8,1.64,10.4]));camera.lookAt(tree.position);draw();
    const b=tree.levels.map(v=>v.object.visible);
    camera.position.copy(world.point([-3.4,1.64,4.7]));camera.lookAt(tree.position);draw();
    return {leaves,glazing,near:a,far:b,returnNear:tree.levels.map(v=>v.object.visible),
      rainProof:[effects.sheltered(0,1,0),effects.sheltered(8,1,4)]};
  });
  assert(rest.leaves>0&&rest.glazing>0);
  assert.deepEqual(rest.near,[true,false]);assert.deepEqual(rest.far,[false,true]);assert.deepEqual(rest.returnNear,[true,false]);
  assert.deepEqual(rest.rainProof,[true,false]);
  report.L09=rest;
  const paused=await page.evaluate(()=>{
    Object.defineProperty(document,'hidden',{configurable:true,get:()=>true});
    document.dispatchEvent(new Event('visibilitychange'));
    return [te01.frame,te01.env.state.time];
  });
  await page.waitForTimeout(250);
  assert.deepEqual(await page.evaluate(()=>[te01.frame,te01.env.state.time]),paused);
  await page.evaluate(()=>{delete document.hidden;document.dispatchEvent(new Event('visibilitychange'));});
  await page.waitForFunction(f=>te01.frame>f,paused[0]);
}

(async()=>{
  await fs.mkdir(output,{recursive:true});
  const chrome=await browser();
  const report={runtime:{},baseline:{},cases:{}};
  try{
    for (const [label,origin] of [['runtime',base],['baseline',frozen]]){
      for (const [world,layout] of [['lab',null],['cafe',null],['cafe','rotated'],['lab','sealed-window']]){
        if(label==='baseline'&&layout==='sealed-window')continue;
        const run=await open(chrome,origin,world,layout);
        const p=run.page,id=layout?world+'-'+layout:world;
        if(label==='runtime'&&world==='cafe')await walkThrough(p,2.4);
        for(const view of views.filter(v=>v.world===world&&(v.layout??null)===layout)){
          await p.evaluate(w=>te01.setWeather(w),view.weather);
          if(view.mode)await p.locator('#view').selectOption(view.mode);
          await aim(p,view);
          await shot(p,(label==='runtime'?'webgl-':'te01-')+view.id);
          if(view.mode)await p.locator('#view').selectOption('beauty');
        }
        if(!layout){
          const v=views.find(x=>x.id===world+'-day');
          await p.evaluate(()=>te01.setWeather('day'));await aim(p,v);
          const metrics=await measure(p);
          // Request volume covers the cold-page assets used by these modes.
          metrics.transferBytes=[...run.files.values()].reduce((a,b)=>a+b,0);
          metrics.uniqueRequests=run.files.size;
          report[label][id]=metrics;
        }
        if(label==='runtime' && world==='lab'&&!layout)await testLab(p,report.cases);
        if(label==='runtime'){
          const point=world==='lab'?[1.20,1.10,-1.87]:[1.7,1.22,-1.53];
          const byMode={};
          for(const weather of ['day','overcast','night']){
            await p.evaluate(w=>{te01.setWeather(w);te01.draw();},weather);
            byMode[weather]={rgb:await sample(p,point,[0,1,0]),rain:await p.evaluate(()=>te01.effects.rain.visible)};
          }
          assert(!byMode.day.rain&&byMode.overcast.rain&&byMode.night.rain);
          await p.evaluate(()=>te01.setWeather('day'));
          report.runtime[id+'-field']={byMode,point,sun:await sample(p,point,[0,1,0],'sun')};
          assert(![...run.files].some(([k])=>k.includes('lighting-a41')));
        }
        assert.deepEqual(run.errors,[]);
        await p.close();
      }
    }
    const c=report.runtime['cafe-field'],r=report.runtime['cafe-rotated-field'];
    const l=report.runtime['lab-field'],s=report.runtime['lab-sealed-window-field'];
    assert(spread(c.sun,r.sun)>.0002);
    assert(spread(l.byMode.day.rgb,s.byMode.day.rgb)>.002);
    report.cases.L06={base:c.sun,reoriented:r.sun};
    report.cases.L07={open:l.byMode.day.rgb,sealed:s.byMode.day.rgb};

    const old=await chrome.newPage({viewport:{width:900,height:600},deviceScaleFactor:1});
    const requests=[];
    old.on('request',r=>requests.push(new URL(r.url()).pathname));
    await old.goto(a87);
    await old.waitForFunction(()=>document.body.hasAttribute('data-ready')||document.querySelector('#loading').textContent.includes('失败'),null,{timeout:120000});
    assert(await old.locator('body[data-ready]').count(),await old.locator('#loading').textContent());
    await old.keyboard.press('KeyR');
    assert.match(await old.locator('button').textContent(),/切换晴天/);
    assert(requests.includes('/assets/vegetation-a87/layout.json')&&!requests.includes('/engine/start.js'));
    await old.close();
    report.cases.L10={frozenA87:true,passesLOD:true,pausedClock:true};
    await fs.writeFile(path.join(output,'browser.json'),JSON.stringify(report,null,2)+'\n');
    console.log(JSON.stringify(report,null,2));
  }finally{await chrome.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
