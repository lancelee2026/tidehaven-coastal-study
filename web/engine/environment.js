import * as T from 'three';
import {loadPhysicalSkies} from './physical-sky.js';

export async function loadEnvironment(scene, renderer) {
  const response = await fetch('/engine/environment-presets.json');
  if (!response.ok) throw new Error('Environment presets unavailable');
  const config = await response.json();
  const physical = await loadPhysicalSkies(config.skyFolder);
  const skyHashes = Object.fromEntries(
    Object.keys(config.modes).map(id => {
      if (!physical[id]) throw new Error('Physical sky missing for weather mode: ' + id);
      return [id, physical[id].sha256];
    })
  );
  const sun = new T.DirectionalLight();
  sun.castShadow = true;
  sun.userData.wantsShadow = true;
  sun.userData.angularDiameter = config.sunAngularDiameter ?? 0.00918;
  sun.shadow.mapSize.set(2048, 2048);
  Object.assign(sun.shadow.camera, {left: -17, right: 17, top: 17, bottom: -17, near: .5, far: 65});
  sun.shadow.normalBias = .022;
  sun.shadow.bias = -.00025;
  scene.add(sun, sun.target);
  scene.fog = new T.FogExp2();
  renderer.outputColorSpace = T.SRGBColorSpace;
  renderer.toneMapping = T.ACESFilmicToneMapping;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = T.BasicShadowMap;
  renderer.shadowMap.autoUpdate = false;
  renderer.transmissionResolutionScale = .5;

  // Mutable uniform objects preserve bindings over weather changes.
  const state = {
    id: null, time: 0, wet: {value: 0}, wind: new T.Vector2(),
    sunDirection: {value: new T.Vector3().fromArray(config.sunDirection).normalize()},
    horizon: {value: new T.Color()}, fogDensity: {value: 0}, preset: null,
  };
  const direct = {value: true}, indirect = {value: true};
  let groupEnabled = true;
  let fixtures = [];
  const fixtureGroups = [];
  let lockExposure = false;
  let currentExposure = 1.0;
  const fixtureLevel = () => groupEnabled ? state.preset.fixture : 0;
  function setLockExposure(v) {
    lockExposure = Boolean(v);
    if (lockExposure && state.preset) {
      currentExposure = state.preset.exposure;
      renderer.toneMappingExposure = currentExposure;
    }
  }
  const tmpCamLocal = new T.Vector3();
  /**
   * Physical camera eye adaptation (F1-2): real sunlit coastal exterior (~0.83 Y) vs shaded
   * north-facing interior (~0.020 Y) spans 4-5 EV even in zero-glass Cycles path tracing.
   * Adapts display tone-mapping exposure smoothly as camera enters/exits interior regions,
   * while leaving linear float capture (toneMapping=NoToneMapping) and lockExposure=1 untouched.
   */
  function updateEyeAdaptation(camera, dt, targets = [], isBeauty = true) {
    if (!state.preset) return;
    const baseExp = state.preset.exposure;
    if (lockExposure || !isBeauty || state.id === 'night') {
      currentExposure = baseExp;
      renderer.toneMappingExposure = baseExp;
      return;
    }
    let insideFactor = 0.0;
    for (const t of targets) {
      if (!t?.space?.localFromWorld || !t?.region?.metadata?.region) continue;
      tmpCamLocal.copy(camera.position).applyMatrix4(t.space.localFromWorld);
      const r = t.region.metadata.region;
      const dx = Math.min(tmpCamLocal.x - r.min[0], r.max[0] - tmpCamLocal.x);
      const dy = Math.min(tmpCamLocal.y - r.min[1], r.max[1] - tmpCamLocal.y);
      const dz = Math.min(tmpCamLocal.z - r.min[2], r.max[2] - tmpCamLocal.z);
      const m = Math.min(dx, dy, dz);
      // Smooth 0.9m transition across doorways/walls
      const w = Math.max(0, Math.min(1, (m + 0.35) / 0.90));
      if (w > insideFactor) insideFactor = w;
    }
    const indoorExp = state.id === 'day' ? 2.45 : (state.id === 'overcast' ? 1.65 : baseExp);
    const targetExp = baseExp + (indoorExp - baseExp) * insideFactor;
    if (dt === null || dt <= 0) {
      currentExposure = targetExp;
    } else {
      const k = 1 - Math.exp(-dt * 2.4);
      currentExposure += (targetExp - currentExposure) * k;
    }
    renderer.toneMappingExposure = currentExposure;
  }
  function refresh() {
    const p = state.preset;
    const sunSpec = physical[state.id].sun;
    const sunStrength = sunSpec ? sunSpec.strength : 0;
    sun.intensity = direct.value ? sunStrength : 0;
    // Keep sun.castShadow structurally stable across weather switches so Three.js NEVER
    // invalidates NUM_DIR_LIGHT_SHADOWS and triggers 380-866ms synchronous shader recompiles (RC-02).
    sun.castShadow = true;
    sun.shadow.autoUpdate = direct.value && sunStrength > .25;
    scene.environmentIntensity = indirect.value ? 1.0 : 0;
    for (const {light, intensity} of fixtures) light.intensity = direct.value ? intensity * fixtureLevel() : 0;
    for (const grp of fixtureGroups) grp.refresh();
    renderer.shadowMap.needsUpdate = true;
  }
  function select(id) {
    const p = config.modes[id];
    const weather = physical[id];
    if (!p || !weather) throw new Error('Unknown environment preset: ' + id);
    state.id = id;
    state.preset = p;
    state.wet.value = p.wet;
    state.wind.fromArray(p.wind);
    state.horizon.value.set(p.fogColor);
    state.fogDensity.value = p.fog;
    scene.fog.color.copy(state.horizon.value);
    scene.fog.density = p.fog;
    scene.background = scene.environment = weather.sky;
    scene.backgroundIntensity = 1.0;
    if (weather.sun) {
      sun.color.setRGB(...weather.sun.color, T.LinearSRGBColorSpace);
    } else {
      sun.color.setRGB(0, 0, 0, T.LinearSRGBColorSpace);
    }
    renderer.toneMappingExposure = p.exposure;
    refresh();
  }
  function buildFixtureLights(specs, getWorldPoint, scale, prefix = '') {
    const ids = new Set();
    return specs.map(spec => {
      if (ids.has(spec.id) || spec.type !== 'spot') throw new Error('Invalid fixture ' + spec.id);
      ids.add(spec.id);
      const light = new T.SpotLight(spec.color, 0, (spec.distance ?? 7.5) * scale, spec.angle, spec.penumbra ?? .56, 2);
      light.name = prefix ? prefix + '/' + spec.id : spec.id;
      light.userData.lightRadius = (spec.radius ?? 0.045) * scale;
      light.userData.wantsShadow = Boolean(spec.shadow);
      light.userData.keepShadowSlot = Boolean(spec.shadow);
      light.userData.priority = spec.priority ?? 0.9;
      light.position.copy(getWorldPoint(spec.at));
      light.target.position.copy(getWorldPoint(spec.target));
      light.castShadow = Boolean(spec.shadow);
      light.shadow.mapSize.set(1024, 1024);
      light.shadow.camera.near = 0.2 * scale;
      light.shadow.bias = -.0005;
      light.shadow.normalBias = .015;
      scene.add(light, light.target);
      return {light, intensity: spec.intensity * scale * scale};
    });
  }
  function setSunTarget(centre, extent = 17) {
    const texelWorld = (extent * 2) / Math.max(1, sun.shadow.mapSize.x);
    const snapped = new T.Vector3(
      Math.round(centre.x / texelWorld) * texelWorld,
      Math.round(centre.y / texelWorld) * texelWorld,
      Math.round(centre.z / texelWorld) * texelWorld
    );
    sun.target.position.copy(snapped);
    sun.position.copy(snapped).addScaledVector(state.sunDirection.value, Math.max(33, extent * 1.9));
    Object.assign(sun.shadow.camera, {left: -extent, right: extent, top: extent, bottom: -extent, near: .5, far: Math.max(65, extent * 4)});
    sun.shadow.camera.updateProjectionMatrix();
  }
  function mountFixtures(specs, getWorldPoint, centre, scale) {
    sun.target.position.copy(centre);
    sun.position.copy(centre).addScaledVector(state.sunDirection.value, 33);
    fixtures = buildFixtureLights(specs, getWorldPoint, scale);
    if (state.preset) refresh();
    return fixtures;
  }
  function mountFixtureGroup(id, specs, getWorldPoint, scale) {
    const items = buildFixtureLights(specs, getWorldPoint, scale, id);
    let enabled = true;
    let active = true;
    const level = () => (enabled && active && state.preset) ? state.preset.fixture : 0;
    const groupRefresh = () => {
      const lv = level();
      for (const {light, intensity} of items) {
        light.visible = active;
        light.intensity = direct.value ? intensity * lv : 0;
        if (!active || lv <= 0) light.castShadow = false;
      }
    };
    const handle = {
      id,
      items,
      get enabled() { return enabled; },
      get active() { return active; },
      level,
      refresh: groupRefresh,
      setEnabled(v) { enabled = Boolean(v); groupRefresh(); renderer.shadowMap.needsUpdate = true; },
      setActive(v) { active = Boolean(v); groupRefresh(); renderer.shadowMap.needsUpdate = true; },
      dispose() {
        const idx = fixtureGroups.indexOf(handle);
        if (idx >= 0) fixtureGroups.splice(idx, 1);
        for (const {light} of items) {
          scene.remove(light, light.target);
          light.shadow?.dispose();
          light.dispose();
        }
      },
    };
    fixtureGroups.push(handle);
    if (state.preset) groupRefresh();
    return handle;
  }
  select('day');
  function setFixtures(enabled) {
    groupEnabled=Boolean(enabled);
    for (const grp of fixtureGroups) grp.setEnabled(groupEnabled);
    refresh();
  }
  return {state,config,skyHashes,select,refresh,mountFixtures,mountFixtureGroup,setSunTarget,updateEyeAdaptation,setLockExposure,get currentExposure(){return currentExposure;},sun,direct,indirect,fixtureLevel,setFixtures,modes:Object.keys(config.modes)};
}
