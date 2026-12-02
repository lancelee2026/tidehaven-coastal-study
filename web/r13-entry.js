/**
 * R13 standalone data-driven entry (OUTSIDE frozen web/engine/).
 * Uses ONLY unmodified frozen /engine/*.js public modules.
 * Exists solely because frozen web/engine/start.js hardcodes WORLD_FILES={lab,cafe,town}.
 */
import * as T from 'three';
import {loadEnvironment} from '/engine/environment.js';
import {loadRegion, resolveTransport} from '/engine/region.js';
import {createMaterialBinding} from '/engine/materials.js';
import {createAssetStore} from '/engine/assets.js';
import {createWalk} from '/engine/walk.js';
import {attachWeather} from '/engine/effects.js';
import {createContactCapture} from '/engine/contact.js';
import {createShadowSystem} from '/engine/shadows.js';
import {loadReflections} from '/engine/reflections.js';
import {createBuildingManager} from '/engine/building-manager.js';

const MODES = {day: '晴天', overcast: '阴雨', night: '雨夜'};
const canvas = document.querySelector('canvas');
const getJSON = async url => {
  const r = await fetch(url);
  if (!r.ok) throw new Error('Cannot load ' + url);
  return r.json();
};

const PROP_STATIONS = [
  {id: 'indoor-sales', label: '室内', at: [-1.75, 0, 0.95], yaw: 0.45, plantOffset: [0.60, 0.003, 0.40]},
  {id: 'front-doorway', label: '门洞', at: [-2.40, 0, 2.38], yaw: 0.45, plantOffset: [0.46, 0.003, 0.02]},
  {id: 'porch-canopy', label: '廊下', at: [-2.40, 0, 3.30], yaw: 0.45, plantOffset: [0.55, 0.003, 0.12]},
  {id: 'outdoor-sun', label: '室外', at: [-2.40, 0, 5.40], yaw: 0.45, plantOffset: [0.62, 0.003, 0.15]},
];

function worldSpace(def, transform) {
  const group = new T.Group();
  group.name = def.id;
  group.position.fromArray(transform.at);
  group.rotation.y = transform.yaw ?? 0;
  const scale = transform.scale ?? 1;
  group.scale.setScalar(scale);
  group.updateMatrixWorld(true);
  const localFromWorld = group.matrixWorld.clone().invert();
  const point = p => new T.Vector3().fromArray(p).applyMatrix4(group.matrixWorld);
  return {group, def, scale, point, localFromWorld};
}

async function startCoexist(flags) {
  const def = await getJSON('/worlds/r13_coexist.json');
  const renderer = new T.WebGLRenderer({canvas, antialias: true, powerPreference: 'high-performance'});
  const scene = new T.Scene();
  const camera = new T.PerspectiveCamera(58, 1, .055, 480);
  const resize = () => {
    renderer.setPixelRatio(Math.min(devicePixelRatio, 1.5));
    renderer.setSize(innerWidth, innerHeight, false);
    camera.aspect = innerWidth / innerHeight;
    camera.updateProjectionMatrix();
  };
  resize();
  addEventListener('resize', resize);

  const env = await loadEnvironment(scene, renderer);
  const maxActive = Number(flags.get('maxActive') || def.budget?.maxActiveBuildings || 3);
  const maxVramMiB = Number(flags.get('maxVramMiB') || 0);
  const budget = {
    ...(def.budget ?? {}),
    maxActiveBuildings: maxActive,
    ...(maxVramMiB > 0 ? {maxGpuVramBytes: maxVramMiB * 1024 * 1024} : {}),
  };
  const shadowSystem = createShadowSystem(flags.get('shadowQuality') || 'medium', def.shadowBudget ?? {});
  const manager = createBuildingManager({scene, renderer, env, shadowSystem, budget});

  for (const spec of def.buildings) await manager.mountBuilding(spec);
  env.setSunTarget(new T.Vector3(0, 1.2, 0), 28);

  const primary = manager.buildings[0];
  const world = {
    group: primary.space.group,
    def: {
      ...primary.space.def,
      metrics: {walkBounds: [-32, 32, -25, 25], floorHeight: 0},
      colliders: [],
    },
    scale: 1,
    point: p => new T.Vector3().fromArray(p),
    localFromWorld: new T.Matrix4(),
  };
  const effects = attachWeather(world, primary.binding, env.state);
  const walk = createWalk(camera, canvas, world);
  camera.position.fromArray(def.spawn);
  camera.lookAt(...def.lookAt);

  const viewSelect = document.querySelector('#view');
  const toggle = document.querySelector('#weather');
  const fixtureToggle = document.querySelector('#fixtures');
  let fixturesEnabled = true;

  function setWeather(id) {
    manager.setWeather(id);
    toggle.textContent = MODES[id] + ' · R';
    document.body.dataset.weather = id;
  }
  function toggleFixtures() {
    fixturesEnabled = !fixturesEnabled;
    manager.setAllFixtures(fixturesEnabled);
    fixtureToggle.setAttribute('aria-pressed', String(fixturesEnabled));
    fixtureToggle.textContent = fixturesEnabled ? '灯组开启 · L' : '灯组关闭 · L';
  }
  function cycle() {
    const modes = env.modes;
    setWeather(modes[(modes.indexOf(env.state.id) + 1) % modes.length]);
  }
  toggle.onclick = () => { cycle(); canvas.focus(); };
  fixtureToggle.onclick = () => { toggleFixtures(); canvas.focus(); };
  viewSelect.onchange = () => {
    manager.inspect(viewSelect.value);
    renderer.shadowMap.enabled = viewSelect.value !== 'no-shadow';
    renderer.shadowMap.needsUpdate = true;
  };
  document.addEventListener('keydown', e => {
    if (e.code === 'KeyR' && !e.repeat) cycle();
    if (e.code === 'KeyL' && !e.repeat) toggleFixtures();
  });

  document.querySelector('#world-title').textContent = def.label;
  document.querySelector('#identity').textContent = 'R13 RC1 Frozen / ' + def.id + ' (' + manager.buildings.length + ' 栋) / Three.js r' + T.REVISION + ' WebGL2';
  document.title = def.label + ' · R13';
  document.querySelector('#coexist-link')?.setAttribute('aria-current', 'page');

  setWeather(env.modes.includes(flags.get('weather')) ? flags.get('weather') : 'day');
  manager.update(camera, 0);
  shadowSystem.sync(scene, camera, renderer);
  await renderer.compileAsync(scene, camera);

  let last = performance.now(), frame = 0, shadows = 0;
  function draw() {
    effects.update(camera);
    manager.update(camera, null);
    shadowSystem.sync(scene, camera, renderer);
    renderer.render(scene, camera);
    frame++;
  }
  function animate(now) {
    const dt = Math.min((now - last) / 1000, .083);
    last = now;
    env.state.time += dt;
    walk.advance(dt);
    manager.store?.sway(env.state.time, env.state.wind);
    shadows += dt;
    if (shadows > .24) { renderer.shadowMap.needsUpdate = true; shadows = 0; }
    draw();
  }
  function visibility() {
    last = performance.now();
    walk.keys.clear();
    renderer.setAnimationLoop(document.hidden ? null : animate);
  }
  document.addEventListener('visibilitychange', visibility);
  draw();
  visibility();
  document.querySelector('#loading').hidden = true;
  document.body.dataset.ready = '';
  if (flags.has('inspect')) {
    window.te01 = {
      world, scene, renderer, camera, env, town: manager,
      region: primary.region, reflections: primary.reflections, contact: primary.contact, material: primary.binding,
      store: manager.store, walk, effects, shadowSystem, setWeather, toggleFixtures, draw,
      get frame() { return frame; },
    };
  }
}

async function startSolo(flags) {
  const def = await getJSON('/worlds/coastal_grocery_01.json');
  const variant = flags.get('layout') || null;
  const layout = await resolveTransport(def, variant);
  const world = worldSpace(layout.def, layout.transform);
  const renderer = new T.WebGLRenderer({canvas, antialias: true, powerPreference: 'high-performance'});
  const scene = new T.Scene();
  const camera = new T.PerspectiveCamera(58, 1, .055, 380);
  const resize = () => {
    renderer.setPixelRatio(Math.min(devicePixelRatio, 1.5));
    renderer.setSize(innerWidth, innerHeight, false);
    camera.aspect = innerWidth / innerHeight;
    camera.updateProjectionMatrix();
  };
  resize();
  addEventListener('resize', resize);
  scene.add(world.group);

  const env = await loadEnvironment(scene, renderer);
  const [region, reflections] = await Promise.all([
    loadRegion(layout, world.localFromWorld, world.group.matrixWorld, env),
    loadReflections(layout, renderer, env),
  ]);
  const contact = createContactCapture(renderer, world);
  const shadowSystem = createShadowSystem(flags.get('shadowQuality') || 'medium');
  const material = createMaterialBinding(env, region, contact, shadowSystem, reflections);
  const store = await createAssetStore(material, region.metadata.assetsSHA256);
  const all = await Promise.all(world.def.instances.map(i => store.instantiate(i)));
  all.forEach((model, i) => {
    world.group.add(model);
    if (!layout.fixed.includes(world.def.instances[i])) contact.register(model);
  });
  const fixtures = env.mountFixtures(def.fixtures, world.point, world.point([0, 1.2, 0]), world.scale);
  const effects = attachWeather(world, material, env.state);
  const walk = createWalk(camera, canvas, world);
  camera.position.copy(world.point(def.spawn));
  camera.lookAt(world.point(def.lookAt));

  const toolsBar = document.querySelector('#r13-tools');
  const movePropBtn = document.querySelector('#move-prop');
  toolsBar.hidden = false;
  let propStationIdx = 0;
  function moveProp(idx) {
    propStationIdx = idx % PROP_STATIONS.length;
    const st = PROP_STATIONS[propStationIdx];
    const chair = world.group.getObjectByName('test-chair');
    const plant = world.group.getObjectByName('test-plant');
    if (chair) {
      chair.position.fromArray(st.at);
      chair.rotation.y = st.yaw;
      chair.updateMatrixWorld(true);
    }
    if (plant) {
      plant.position.set(st.at[0] + st.plantOffset[0], st.at[1] + st.plantOffset[1], st.at[2] + st.plantOffset[2]);
      plant.updateMatrixWorld(true);
    }
    movePropBtn.textContent = '移动测试道具 · ' + st.label;
    renderer.shadowMap.needsUpdate = true;
    return st;
  }
  movePropBtn.onclick = () => { moveProp(propStationIdx + 1); canvas.focus(); };

  const viewSelect = document.querySelector('#view');
  const toggle = document.querySelector('#weather');
  const fixtureToggle = document.querySelector('#fixtures');
  let fixturesEnabled = true;

  function setWeather(id) {
    env.select(id);
    region.select(id);
    reflections.select(id);
    material.refresh();
    toggle.textContent = MODES[id] + ' · R';
    document.body.dataset.weather = id;
  }
  function toggleFixtures() {
    fixturesEnabled = !fixturesEnabled;
    env.setFixtures(fixturesEnabled);
    region.select(env.state.id);
    reflections.select(env.state.id);
    material.refresh();
    fixtureToggle.setAttribute('aria-pressed', String(fixturesEnabled));
    fixtureToggle.textContent = fixturesEnabled ? '灯组开启 · L' : '灯组关闭 · L';
  }
  function cycle() {
    const modes = env.modes;
    setWeather(modes[(modes.indexOf(env.state.id) + 1) % modes.length]);
  }
  toggle.onclick = () => { cycle(); canvas.focus(); };
  fixtureToggle.onclick = () => { toggleFixtures(); canvas.focus(); };
  viewSelect.onchange = () => {
    material.inspect(viewSelect.value);
    renderer.shadowMap.enabled = viewSelect.value !== 'no-shadow';
    renderer.shadowMap.needsUpdate = true;
  };
  document.addEventListener('keydown', e => {
    if (e.code === 'KeyR' && !e.repeat) cycle();
    if (e.code === 'KeyL' && !e.repeat) toggleFixtures();
  });

  document.querySelector('#world-title').textContent = def.label + (variant === 'closed' ? '（储藏封门）' : '');
  document.querySelector('#identity').textContent = 'R13 RC1 Frozen / ' + def.id + (variant ? ' · ' + variant : '') + ' / Three.js r' + T.REVISION + ' WebGL2';
  document.title = def.label + ' · R13';
  document.querySelector(variant === 'closed' ? '#closed-link' : '#solo-link')?.setAttribute('aria-current', 'page');

  setWeather(env.modes.includes(flags.get('weather')) ? flags.get('weather') : 'day');
  shadowSystem.sync(scene, camera, renderer);
  await renderer.compileAsync(scene, camera);

  let last = performance.now(), frame = 0, shadows = 0;
  function draw() {
    effects.update(camera);
    contact.update();
    shadowSystem.sync(scene, camera, renderer);
    renderer.render(scene, camera);
    frame++;
  }
  function animate(now) {
    const dt = Math.min((now - last) / 1000, .083);
    last = now;
    env.state.time += dt;
    walk.advance(dt);
    store.sway(env.state.time, env.state.wind);
    shadows += dt;
    if (shadows > .24) { renderer.shadowMap.needsUpdate = true; shadows = 0; }
    draw();
  }
  function visibility() {
    last = performance.now();
    walk.keys.clear();
    renderer.setAnimationLoop(document.hidden ? null : animate);
  }
  document.addEventListener('visibilitychange', visibility);
  draw();
  visibility();
  document.querySelector('#loading').hidden = true;
  document.body.dataset.ready = '';
  if (flags.has('inspect')) {
    window.te01 = {
      world, scene, renderer, camera, env, region, reflections, contact, material,
      store, fixtures, walk, effects, shadowSystem, setWeather, toggleFixtures, moveProp, PROP_STATIONS, draw,
      get frame() { return frame; },
    };
  }
}

async function main() {
  const flags = new URLSearchParams(location.search);
  const mode = flags.get('mode') || 'solo';
  if (mode === 'coexist') await startCoexist(flags);
  else await startSolo(flags);
}

main().catch(err => {
  console.error(err);
  document.querySelector('#loading').textContent = '载入失败：' + err.message;
  document.body.dataset.error = err.message;
});
