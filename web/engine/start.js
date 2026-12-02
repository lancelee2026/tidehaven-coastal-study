import * as T from 'three';
import {loadEnvironment} from './environment.js';
import {loadRegion,resolveTransport} from './region.js';
import {createMaterialBinding} from './materials.js';
import {createAssetStore} from './assets.js';
import {createWalk} from './walk.js';
import {attachWeather} from './effects.js';
import {createContactCapture} from './contact.js';
import {createShadowSystem} from './shadows.js';
import {loadReflections} from './reflections.js';
import {createBuildingManager} from './building-manager.js';

const WORLD_FILES={lab:'rendering_lab_01',cafe:'coastal_cafe_01',town:'coastal_town_01'};
const MODES={day:'晴天',overcast:'阴雨',night:'雨夜'};
const canvas=document.querySelector('canvas');
const fallback={revision:'未提供',state:'静态托管'};
const getJSON=async url=>{
  const r=await fetch(url);
  if(!r.ok)throw new Error('Cannot load '+url);
  return r.json();
};

function worldSpace(def, transform) {
  const group=new T.Group();
  group.name=def.id;
  group.position.fromArray(transform.at);
  group.rotation.y=transform.yaw;
  const scale=transform.scale??1;
  group.scale.setScalar(scale);
  group.updateMatrixWorld(true);
  const localFromWorld=group.matrixWorld.clone().invert();
  const point=p=>new T.Vector3().fromArray(p).applyMatrix4(group.matrixWorld);
  return {group,def,scale,point,localFromWorld};
}

async function startTown(def, build, flags) {
  const renderer=new T.WebGLRenderer({canvas,antialias:true,powerPreference:'high-performance'});
  const scene=new T.Scene();
  const camera=new T.PerspectiveCamera(58,1,.055,480);
  const resize=()=>{
    renderer.setPixelRatio(Math.min(devicePixelRatio,1.5));
    renderer.setSize(innerWidth,innerHeight,false);
    camera.aspect=innerWidth/innerHeight;camera.updateProjectionMatrix();
  };
  resize();
  addEventListener('resize',resize);

  const env=await loadEnvironment(scene,renderer);
  const maxActive=Number(flags.get('maxActive')||def.budget?.maxActiveBuildings||4);
  const maxVramMiB=Number(flags.get('maxVramMiB')||0);
  const budget={
    ...(def.budget ?? {}),
    maxActiveBuildings:maxActive,
    ...(maxVramMiB > 0 ? {maxGpuVramBytes:maxVramMiB * 1024 * 1024} : {}),
  };
  const shadowSystem=createShadowSystem(flags.get('shadowQuality')||'medium', def.shadowBudget ?? {});
  const manager=createBuildingManager({scene,renderer,env,shadowSystem,budget});

  const extraCount=Math.max(0, Number(flags.get('buildings')||0));
  const specs=def.buildings.slice();
  if (extraCount > 0) {
    if (extraCount < specs.length) specs.length = extraCount;
    const templates=[
      {world:'coastal_cafe_01',variant:'partitioned',yaw:0,scale:1},
      {world:'rendering_lab_01',variant:'default',yaw:0,scale:1},
      {world:'coastal_cafe_01',variant:'rotated',yaw:0.97,scale:1.06},
      {world:'coastal_cafe_01',variant:'partitioned-closed',yaw:0,scale:1},
    ];
    for (let i=specs.length; i<extraCount; i++) {
      const tpl=templates[i % templates.length];
      const col=i % 5;
      const row=Math.floor(i / 5);
      const x=(col - 1) * 12.0;
      const z=row * -12.5 + (col % 2) * 1.2;
      specs.push({
        id:`town-b${String(i).padStart(2,'0')}-${tpl.variant}`,
        world:tpl.world,
        variant:tpl.variant,
        at:[x, 0, z],
        yaw:tpl.yaw,
        scale:tpl.scale,
        skipTerrain:true,
        skipOutdoorProps:true,
      });
    }
  }

  for (const spec of specs) await manager.mountBuilding(spec);
  env.setSunTarget(new T.Vector3(5, 1.2, -4), 34);

  const primary=manager.buildings[0];
  const world={
    group:primary.space.group,
    def:{
      ...primary.space.def,
      metrics:{walkBounds:[-45, 55, -60, 35], floorHeight:0},
      colliders:[],
    },
    scale:1,
    point:p=>new T.Vector3().fromArray(p),
    localFromWorld:new T.Matrix4(),
  };
  const effects=attachWeather(world,primary.binding,env.state);
  const walk=createWalk(camera,canvas,world);
  camera.position.fromArray(def.spawn);
  camera.lookAt(...def.lookAt);

  const viewSelect=document.querySelector('#view');
  const toggle=document.querySelector('#weather');
  const fixtureToggle=document.querySelector('#fixtures');
  let fixturesEnabled=true;

  function setWeather(id){
    manager.setWeather(id);
    toggle.textContent=MODES[id]+' · R';
    document.body.dataset.weather=id;
  }
  function toggleFixtures(){
    fixturesEnabled=!fixturesEnabled;
    manager.setAllFixtures(fixturesEnabled);
    fixtureToggle.setAttribute('aria-pressed',String(fixturesEnabled));
    fixtureToggle.textContent=fixturesEnabled?'灯组开启 · L':'灯组关闭 · L';
  }
  function cycle(){
    const modes=env.modes;
    setWeather(modes[(modes.indexOf(env.state.id)+1)%modes.length]);
  }
  toggle.onclick=()=>{cycle();canvas.focus();};
  fixtureToggle.onclick=()=>{toggleFixtures();canvas.focus();};
  viewSelect.onchange=()=>{
    manager.inspect(viewSelect.value);
    renderer.shadowMap.enabled=viewSelect.value!=='no-shadow';
    renderer.shadowMap.needsUpdate=true;
  };
  document.addEventListener('keydown',e=>{
    if(e.code==='KeyR'&&!e.repeat)cycle();
    if(e.code==='KeyL'&&!e.repeat)toggleFixtures();
  });

  document.querySelector('#world-title').textContent=def.label;
  document.querySelector('#identity').textContent='TE03-N04 / '+def.id+' ('+manager.buildings.length+' 栋) / Three.js r'+T.REVISION+' WebGL2 / '+build.revision+' '+build.state;
  document.title=def.label+' · Tidehaven TE03';
  document.querySelector('#town-link')?.setAttribute('aria-current','page');

  setWeather(env.modes.includes(flags.get('weather'))?flags.get('weather'):'day');
  manager.update(camera, 0);
  shadowSystem.sync(scene, camera, renderer);
  await renderer.compileAsync(scene,camera);

  let last=performance.now(), frame=0, shadows=0;
  function draw(){
    effects.update(camera);
    manager.update(camera, null);
    shadowSystem.sync(scene, camera, renderer);
    renderer.render(scene,camera);
    frame++;
  }
  function animate(now){
    const dt=Math.min((now-last)/1000,.083);
    last=now;
    env.state.time+=dt;
    walk.advance(dt);
    manager.store?.sway(env.state.time,env.state.wind);
    shadows+=dt;
    if(shadows>.24){renderer.shadowMap.needsUpdate=true;shadows=0;}
    draw();
  }
  function visibility(){
    last=performance.now();
    walk.keys.clear();
    renderer.setAnimationLoop(document.hidden?null:animate);
  }
  document.addEventListener('visibilitychange',visibility);
  draw();
  visibility();
  document.querySelector('#loading').hidden=true;
  document.body.dataset.ready='';
  if(flags.has('inspect')){
    window.te01={
      world,scene,renderer,camera,env,town:manager,
      region:primary.region,reflections:primary.reflections,contact:primary.contact,material:primary.binding,
      store:manager.store,walk,effects,shadowSystem,setWeather,toggleFixtures,draw,
      get frame(){return frame;},
    };
  }
}

async function start(){
  const flags=new URLSearchParams(location.search);
  const name=flags.get('world')||'lab';
  const id=WORLD_FILES[name];
  if(!id)throw new Error('Unknown world: '+name);
  const [def,build]=await Promise.all([
    getJSON('/worlds/'+id+'.json'), getJSON('/engine/build.json').catch(()=>fallback),
  ]);
  if (name === 'town') {
    await startTown(def, build, flags);
    return;
  }
  const variant=flags.get('layout')||null;
  const layout=await resolveTransport(def,variant);
  const world=worldSpace(layout.def,layout.transform);
  const renderer=new T.WebGLRenderer({canvas,antialias:true,powerPreference:'high-performance'});
  const scene=new T.Scene();
  const camera=new T.PerspectiveCamera(58,1,.055,380);
  const resize=()=>{
    renderer.setPixelRatio(Math.min(devicePixelRatio,1.5));
    renderer.setSize(innerWidth,innerHeight,false);
    camera.aspect=innerWidth/innerHeight;camera.updateProjectionMatrix();
  };
  resize();
  addEventListener('resize',resize);
  scene.add(world.group);
  const env=await loadEnvironment(scene,renderer);
  const [region,reflections]=await Promise.all([
    loadRegion(layout,world.localFromWorld,world.group.matrixWorld,env),
    loadReflections(layout,renderer,env),
  ]);
  const contact=createContactCapture(renderer,world);
  const shadowSystem=createShadowSystem(flags.get('shadowQuality')||'medium');
  const material=createMaterialBinding(env,region,contact,shadowSystem,reflections);
  const store=await createAssetStore(material,region.metadata.assetsSHA256);
  const all=await Promise.all(world.def.instances.map(i=>store.instantiate(i)));
  all.forEach((model,i)=>{
    world.group.add(model);
    if(!layout.fixed.includes(world.def.instances[i]))contact.register(model);
  });
  const fixtures=env.mountFixtures(def.fixtures,world.point,world.point([0,1.2,0]),world.scale);
  const effects=attachWeather(world,material,env.state);
  const walk=createWalk(camera,canvas,world);
  camera.position.copy(world.point(def.spawn));
  camera.lookAt(world.point(def.lookAt));
  const stationButton=document.querySelector('#move-sample');
  const cloneButton=document.querySelector('#duplicate');
  const legacySelect=document.querySelector('#leaf-method');
  const viewSelect=document.querySelector('#view');
  const toggle=document.querySelector('#weather');
  const fixtureToggle=document.querySelector('#fixtures');
  let fixturesEnabled=true;
  let legacy,station=0,clones=0;
  if(def.stations){
    document.querySelector('#lab-tools').hidden=false;
    const lab=await import('../lab/diagnostics.js');
    lab.addNeutralSamples(world.group,material);
    await lab.addTransportRig(world.group,material);
    legacy=lab.legacyComparison(env,world.group.getObjectByName('olive'));
    const label=['室内','门洞','廊下','室外'];
    const samples=['chair','pot','rock','linen'].map(id=>world.group.getObjectByName(id));
    function moveSample() {
      const p=def.stations[station];
      const offsets=[[-.31,0,.34],[.34,.008,.07],[.66,-.11,.22],[-.26,.456,.31]];
      for(const [i,obj] of samples.entries()){
        obj.position.fromArray(p.map((x,j)=>x+offsets[i][j]));
        obj.rotation.y=.33*station + (i===0 ? 2.4 : .41*i);
      }
      stationButton.textContent='样本位置 · '+label[station];
      renderer.shadowMap.needsUpdate=true;
    }
    stationButton.onclick=()=>{station=(station+1)%def.stations.length;moveSample();};
    moveSample();
    cloneButton.onclick=async()=>{
      cloneButton.disabled=true;
      const n=++clones;
      const at=n===1?[3.3,0,4.63]:[5.3,0,2.79];
      const object=await store.instantiate({id:'duplicate-'+n,asset:n===1?'shared_cove_aspidistra':'shared_cove_olive_near',at,yaw:1.23*n,
        ...(n===1?{color:'#d9eac7'}:{lod:{asset:'shared_cove_olive_mid',distance:18}})});
      world.group.add(object);
      contact.register(object);
      renderer.shadowMap.needsUpdate=true;
      if(n<2)cloneButton.disabled=false;
    };
    legacySelect.onchange=()=>{legacy.select(legacySelect.value==='legacy');renderer.shadowMap.needsUpdate=true;};
  }
  function setWeather(id){
    env.select(id);
    region.select(id);
    reflections.select(id);
    material.refresh();
    legacy?.refresh();
    toggle.textContent=MODES[id]+' · R';
    document.body.dataset.weather=id;
  }
  function toggleFixtures(){
    fixturesEnabled=!fixturesEnabled;
    env.setFixtures(fixturesEnabled);
    region.select(env.state.id);
    reflections.select(env.state.id);
    material.refresh();
    fixtureToggle.setAttribute('aria-pressed',String(fixturesEnabled));
    fixtureToggle.textContent=fixturesEnabled?'灯组开启 · L':'灯组关闭 · L';
  }
  function cycle(){
    const modes=env.modes;
    setWeather(modes[(modes.indexOf(env.state.id)+1)%modes.length]);
  }
  toggle.onclick=()=>{cycle();canvas.focus();};
  fixtureToggle.onclick=()=>{toggleFixtures();canvas.focus();};
  viewSelect.onchange=()=>{
    material.inspect(viewSelect.value);
    renderer.shadowMap.enabled=viewSelect.value!=='no-shadow';
    renderer.shadowMap.needsUpdate=true;
  };
  document.addEventListener('keydown',e=>{
    if(e.code==='KeyR'&&!e.repeat)cycle();
    if(e.code==='KeyL'&&!e.repeat)toggleFixtures();
  });
  document.querySelector('#world-title').textContent=def.label;
  document.querySelector('#identity').textContent='TE03-N04 / '+def.id+(variant?' · '+variant:'')+' / Three.js r'+T.REVISION+' WebGL2 / '+build.revision+' '+build.state;
  document.title=def.label+' · Tidehaven TE03';
  document.querySelector('#'+name+'-link')?.setAttribute('aria-current','page');
  if(name==='cafe'){
    document.querySelector('#variant-link').hidden=false;
    document.querySelector('#partitioned-link').hidden=false;
    document.querySelector('#partitioned-closed-link').hidden=false;
  }
  if(name==='lab')document.querySelector('#sealed-link').hidden=false;
  setWeather(env.modes.includes(flags.get('weather'))?flags.get('weather'):'day');
  shadowSystem.sync(scene,camera,renderer);
  await renderer.compileAsync(scene,camera);
  let last=performance.now(), frame=0, shadows=0;
  function draw(){
    effects.update(camera);
    contact.update();
    shadowSystem.sync(scene,camera,renderer);
    renderer.render(scene,camera);
    frame++;
  }
  function animate(now){
    const dt=Math.min((now-last)/1000,.083);
    last=now;
    env.state.time+=dt;
    walk.advance(dt);
    store.sway(env.state.time,env.state.wind);
    shadows+=dt;
    if(shadows>.24){renderer.shadowMap.needsUpdate=true;shadows=0;}
    draw();
  }
  function visibility(){
    last=performance.now();
    walk.keys.clear();
    renderer.setAnimationLoop(document.hidden?null:animate);
  }
  document.addEventListener('visibilitychange',visibility);
  draw();
  visibility();
  document.querySelector('#loading').hidden=true;
  document.body.dataset.ready='';
  if(flags.has('inspect')){
    window.te01={world,scene,renderer,camera,env,region,reflections,store,walk,effects,fixtures,material,contact,shadowSystem,setWeather,toggleFixtures,draw,get frame(){return frame;}};
  }
}

start().catch(error=>{
  console.error(error);
  document.querySelector('#loading').textContent='载入失败 · '+error.message;
  document.body.dataset.failed='';
});
