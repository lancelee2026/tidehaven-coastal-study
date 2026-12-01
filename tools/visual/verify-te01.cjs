const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const browser = require('./browser.cjs');

const base = process.argv[2] || 'http://127.0.0.1:4208';
const baseline = process.env.TE01_BASELINE || 'http://127.0.0.1:4207/';
const shots = process.argv[3];
const width = shots ? 1920 : 1200, height = shots ? 1080 : 760;

async function enter(chrome, world, query = '') {
  const page = await chrome.newPage({viewport:{width,height}, deviceScaleFactor:1});
  const errors = [], requests = [];
  page.on('pageerror', e=>errors.push(e.message));
  page.on('console', m=>{if(m.type()==='error')errors.push(m.text());});
  page.on('request', r=>requests.push(new URL(r.url()).pathname));
  await page.goto(base+'/te01.html?inspect=1&world='+world+query);
  await page.waitForFunction(()=>window.te01||document.body.hasAttribute('data-failed'),null,{timeout:90000});
  assert(await page.evaluate(()=>!!window.te01),errors.join('\n')+' '+await page.locator('#loading').textContent());
  return {page,errors,requests};
}

// The diagnostic camera only changes its look direction. Translation uses
// the normal movement controller and collision substeps from spawn onward.
async function walk(page, x, z, lookAt) {
  const actual = await page.evaluate(async ([tx,tz,target]) => {
    const {walk,world,camera,draw}=te01;
    const start=camera.position.clone().applyMatrix4(world.localFromWorld);
    const q=.17, todo=[[0,0]], previous=new Map([['0,0',null]]);
    let endpoint;
    for(let i=0;i<todo.length;i++){
      const [a,b]=todo[i], x=start.x+a*q,z=start.z+b*q;
      if(Math.hypot(x-tx,z-tz)<q*.83){endpoint=[a,b];break;}
      for(const [da,db] of [[-1,0],[1,0],[0,1],[0,-1],[-1,-1],[1,1],[-1,1],[1,-1]]){
        const k=a+da,l=b+db,key=k+','+l,nx=start.x+k*q,nz=start.z+l*q;
        if(previous.has(key)||walk.blocked(nx,nz))continue;
        if(da&&db&&(walk.blocked(nx,z)||walk.blocked(x,nz)))continue;
        previous.set(key,[a,b]);todo.push([k,l]);
      }
    }
    if(!endpoint)throw new Error('Could not walk to '+[tx,tz]);
    const route=[];
    for(let point=endpoint;point;point=previous.get(point.join(',')))route.push(point);
    for(const [index,[a,b]] of route.reverse().entries()){
      const p=world.point([start.x+a*q,start.y,start.z+b*q]);
      const distance=camera.position.distanceTo(p);
      if(distance<.0001)continue;
      camera.lookAt(p);
      walk.keys.add('KeyW');walk.advance(distance/2.18);walk.keys.delete('KeyW');
      if(index%15===0)await new Promise(requestAnimationFrame);
    }
    if(target)camera.lookAt(world.point(target));
    draw();
    return camera.position.clone().applyMatrix4(world.localFromWorld).toArray();
  },[x,z,lookAt]);
  assert(Math.hypot(actual[0]-x,actual[2]-z)<.21,JSON.stringify({x,z,actual}));
  return actual;
}

async function photo(page, name) {
  if(!shots)return;
  await page.screenshot({path:path.join(shots,name+'.jpg'),type:'jpeg',quality:88,
    style:'footer { visibility:hidden } nav { visibility:hidden }'});
}

async function inspect(page) {
  return page.evaluate(()=>{
    te01.draw();
    const {world,env,region,effects,renderer,fixtures}=te01;
    const here=world.point([.54,1.18,.2]);
    const categories={};
    world.group.traverse(o=>{
      const c=o.userData.materialClass;
      if(o.isMesh)categories[c]=(categories[c]||0)+1;
    });
    return {id:world.def.id, mode:env.state.id,
      useWebGL2:renderer.getContext() instanceof WebGL2RenderingContext,
      rain:effects.rain.visible, wet:env.state.wet.value, wind:env.state.wind.toArray(),
      exposure:renderer.toneMappingExposure, fixture:fixtures.map(f=>f.light.intensity),
      fixtureWorld:fixtures.map(f=>f.light.position.toArray()), probe:region.sample(here).toArray(),
      categories, assets:[...new Set(world.def.instances.flatMap(i=>[i.asset,...(i.lod?[i.lod.asset]:[])]))],
      calls:renderer.info.render.calls,triangles:renderer.info.render.triangles,
    };
  });
}

function compare(a,b){
  return Math.max(...a.map((v,i)=>Math.abs(v-b[i])));
}

(async()=>{
  if(shots)await fs.mkdir(shots,{recursive:true});
  const chrome=await browser();
  try{
    const lab=await enter(chrome,'lab');
    const p=lab.page;
    assert.match(await p.locator('#identity').textContent(), /TE01.*rendering_lab_01.*WebGL2/);
    const receipts={lab:{},cafe:{}};

    const before=await p.evaluate(()=>te01.camera.position.toArray());
    await p.locator('canvas').click();
    await p.keyboard.down('KeyW');await p.waitForTimeout(280);await p.keyboard.up('KeyW');
    assert(compare(before,await p.evaluate(()=>te01.camera.position.toArray()))>.05);
    await p.evaluate(()=>document.exitPointerLock());
    assert(await p.evaluate(()=>te01.walk.blocked(-.55,2.41)));

    const stations=[];
    for(let i=0;i<4;i++){
      stations.push(await p.evaluate(()=>{
        const {group}=te01.world;
        return ['chair','pot','rock','linen'].map(id=>group.getObjectByName(id).position.toArray());
      }));
      await p.locator('#move-sample').click();
    }
    assert.equal(new Set(stations.map(x=>JSON.stringify(x))).size,4);
    assert.deepEqual(await p.evaluate(()=>te01.world.group.getObjectByName('chair').position.toArray()),stations[0][0]);

    await walk(p,-1.15,3.03,[.20,1.27,-1.0]);
    await walk(p,-1.15,1.84,[.22,1.28,-1.04]);
    await walk(p,.17,.49,[.7,.46,-.29]);
    await walk(p,-1.15,1.84,[-1.15,1.54,3.8]);
    await walk(p,-1.15,3.07,[-1.15,1.49,4.7]);
    // Keep the three-dimensional samples under the real canopy for the
    // daylight and rain-night pair, visible beside the olive and doorway.
    await p.locator('#move-sample').click();
    await p.locator('#move-sample').click();
    await walk(p,-3.45,6.33,[-.58,1.24,2.02]);
    receipts.lab.day=await inspect(p);
    assert(receipts.lab.day.useWebGL2 && !receipts.lab.day.rain);
    await photo(p,'01_lab_day');
    await p.keyboard.press('KeyR');
    receipts.lab.overcast=await inspect(p);
    assert.equal(receipts.lab.overcast.mode,'overcast');assert(receipts.lab.overcast.rain);
    await p.keyboard.press('KeyR');
    receipts.lab.night=await inspect(p);
    assert.equal(receipts.lab.night.mode,'night');assert(receipts.lab.night.rain);
    assert(receipts.lab.day.wet<receipts.lab.overcast.wet&&receipts.lab.overcast.wet<receipts.lab.night.wet);
    assert(receipts.lab.night.fixture[0]>receipts.lab.overcast.fixture[0]);
    assert(compare(receipts.lab.day.probe,receipts.lab.night.probe)>.001);
    await photo(p,'02_lab_night');

    await walk(p,-3.33,4.87,[-4.12,1.42,3.65]);
    await photo(p,'lab_leaf_pbr');
    await p.locator('#leaf-method').selectOption('legacy');
    assert(await p.evaluate(()=>{
      let active=false;te01.world.group.getObjectByName('olive').traverse(o=>{if(o.material?.isShaderMaterial)active=true;});
      return active;
    }));
    await photo(p,'lab_leaf_legacy');
    await p.locator('#leaf-method').selectOption('pbr');
    for(const mode of ['albedo','normal','ao','direct','indirect','no-shadow','no-probe','beauty']){
      await p.locator('#view').selectOption(mode);
      await p.evaluate(()=>te01.draw());
    }
    await p.keyboard.press('KeyR');
    assert.equal((await inspect(p)).mode,'day');

    const source=await p.evaluate(()=>{
      const find=g=>{let mesh;g.traverse(o=>{if(!mesh&&o.userData.materialClass==='foliage'&&o.isMesh)mesh=o;});return mesh;};
      return find(te01.world.group.getObjectByName('pot')).material.color.getHex();
    });
    await p.locator('#duplicate').click();
    await p.waitForFunction(()=>te01.world.group.getObjectByName('duplicate-1'));
    const isolation=await p.evaluate(()=>{
      const find=g=>{let mesh;g.traverse(o=>{if(!mesh&&o.userData.materialClass==='foliage'&&o.isMesh)mesh=o;});return mesh;};
      const g=te01.world.group;
      const a=find(g.getObjectByName('pot')), b=find(g.getObjectByName('duplicate-1'));
      return {geo:a.geometry===b.geometry,material:a.material!==b.material,
        a:a.material.color.getHex(),b:b.material.color.getHex(),casts:b.castShadow,
        rotation:g.getObjectByName('duplicate-1').rotation.y};
    });
    assert(isolation.geo&&isolation.material&&isolation.casts&&isolation.a===source&&isolation.a!==isolation.b&&isolation.rotation>1);
    await p.locator('#duplicate').click();
    await p.waitForFunction(()=>te01.world.group.getObjectByName('duplicate-2'));
    const lod=()=>p.evaluate(()=>te01.world.group.getObjectByName('olive').levels.map(l=>l.object.visible));
    await walk(p,-3.34,4.94,[-4.12,2.33,3.65]);
    await p.evaluate(()=>te01.draw());assert.deepEqual(await lod(),[true,false]);
    await walk(p,14.64,10.21,[-4.12,1.4,3.65]);await p.evaluate(()=>te01.draw());
    assert.deepEqual(await lod(),[false,true]);
    await walk(p,-3.35,4.94,[-4.12,2.95,3.65]);await p.evaluate(()=>te01.draw());
    assert.deepEqual(await lod(),[true,false]);

    const pause=await p.evaluate(()=>{
      Object.defineProperty(document,'hidden',{configurable:true,get:()=>true});
      document.dispatchEvent(new Event('visibilitychange'));
      return [te01.frame,te01.env.state.time];
    });
    await p.waitForTimeout(310);
    assert.deepEqual(await p.evaluate(()=>[te01.frame,te01.env.state.time]),pause);
    await p.evaluate(()=>{delete document.hidden;document.dispatchEvent(new Event('visibilitychange'));});
    await p.waitForFunction(frame=>te01.frame>frame,pause[0]);
    assert.deepEqual(lab.errors,[]);
    receipts.lab.packs=lab.requests.filter(u=>u.endsWith('.glb'));
    assert.equal(new Set(receipts.lab.packs).size,receipts.lab.packs.length);
    assert(lab.requests.includes('/engine/start.js'));
    assert(lab.requests.includes('/lab/diagnostics.js'));
    await p.close();

    const cafe=await enter(chrome,'cafe');
    const q=cafe.page;
    assert(await q.locator('#lab-tools').isHidden());
    assert(cafe.requests.includes('/engine/start.js')&&!cafe.requests.includes('/lab/diagnostics.js'));
    await walk(q,2.40,3.12,[2.40,1.2,0]);
    await walk(q,2.40,1.75,[-.76,1.34,-1.60]);
    await walk(q,2.43,.89,[-.96,1.30,-1.72]);
    receipts.cafe.day=await inspect(q);
    await photo(q,'03_cafe_day');
    await q.keyboard.press('KeyR');
    receipts.cafe.overcast=await inspect(q);
    assert.equal(receipts.cafe.overcast.mode,'overcast');
    await q.keyboard.press('KeyR');
    receipts.cafe.night=await inspect(q);
    await photo(q,'04_cafe_night');
    await q.keyboard.press('KeyR');assert.equal((await inspect(q)).mode,'day');
    assert.equal(receipts.cafe.night.rain,true);
    assert.deepEqual(receipts.cafe.night.wind,receipts.lab.night.wind);
    assert.equal(receipts.cafe.night.exposure,receipts.lab.night.exposure);
    assert.equal(receipts.cafe.night.fixture.length,2);
    assert.deepEqual(cafe.errors,[]);
    receipts.cafe.packs=cafe.requests.filter(u=>u.endsWith('.glb'));
    assert.deepEqual([...receipts.lab.packs].sort(),[...receipts.cafe.packs].sort());
    receipts.shared=receipts.lab.day.assets.filter(id=>receipts.cafe.day.assets.includes(id));
    assert(receipts.shared.includes('shared_cove_chair')&&receipts.shared.includes('shared_coastal_rock')&&receipts.shared.includes('shared_cove_aspidistra'));
    assert.equal(receipts.cafe.day.categories.glass>0,true);
    assert.equal(receipts.cafe.day.categories.foliage>0,true);
    await q.close();

    const rotated=await enter(chrome,'cafe','&layout=rotated');
    const r=rotated.page;
    await walk(r,2.40,3.18,[2.40,1.27,0]);
    await walk(r,2.43,.89,[-.96,1.30,-1.72]);
    const variant=await inspect(r);
    assert(compare(variant.probe,receipts.cafe.day.probe)<1e-6);
    assert(compare(variant.fixtureWorld[0],receipts.cafe.day.fixtureWorld[0])>2);
    assert.deepEqual(rotated.errors,[]);
    await photo(r,'05_cafe_rotated');
    receipts.variant={position:variant.fixtureWorld[0],probeDelta:compare(variant.probe,receipts.cafe.day.probe)};
    await r.close();

    const frozen=await chrome.newPage({viewport:{width:1000,height:700}});
    const frozenAssets=[], frozenErrors=[];
    frozen.on('pageerror',e=>frozenErrors.push(e.message));
    frozen.on('console',m=>{if(m.type()==='error')frozenErrors.push(m.text());});
    frozen.on('request',r=>frozenAssets.push(new URL(r.url()).pathname));
    await frozen.goto(baseline);
    await frozen.waitForFunction(()=>document.body.hasAttribute('data-ready') ||
      document.querySelector('#loading').textContent.includes('失败'),null,{timeout:120000});
    assert(await frozen.locator('body[data-ready]').count(),frozenErrors.join('\n')+' '+await frozen.locator('#loading').textContent());
    await frozen.keyboard.press('KeyR');
    assert.match(await frozen.locator('button').textContent(),/切换晴天/);
    assert(frozenAssets.includes('/assets/vegetation-a87/layout.json'));
    assert(!frozenAssets.includes('/engine/start.js'));
    console.log(JSON.stringify(receipts,null,2));
    console.log('TE01 collision paths, weather, pause, shared assets, private materials, LOD, relocated probes and A8.7 passed.');
  }finally{await chrome.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
