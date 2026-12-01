import * as T from 'three';

export async function loadEnvironment(scene, renderer) {
  const path = '/assets/coast-a7/';
  const response = await fetch('/engine/environment-presets.json');
  if (!response.ok) throw new Error('Environment presets unavailable');
  const config = await response.json();
  const loader = new T.TextureLoader();
  const skyHashes = {};
  const skies = new Map(await Promise.all([...new Set(Object.values(config.modes).map(x => x.sky))].map(async id => {
    const picture = await fetch(path + id);
    if (!picture.ok) throw new Error('Environment image unavailable: '+id);
    const blob = await picture.blob();
    const bytes = await crypto.subtle.digest('SHA-256',await blob.arrayBuffer());
    skyHashes[id] = Array.from(new Uint8Array(bytes),v=>v.toString(16).padStart(2,'0')).join('');
    const url = URL.createObjectURL(blob);
    let image;
    try { image = await loader.loadAsync(url); }
    finally { URL.revokeObjectURL(url); }
    image.mapping = T.EquirectangularReflectionMapping;
    image.colorSpace = T.SRGBColorSpace;
    return [id, image];
  })));
  const sun = new T.DirectionalLight();
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  Object.assign(sun.shadow.camera, {left: -17, right: 17, top: 17, bottom: -17, near: .5, far: 65});
  sun.shadow.normalBias = .022;
  sun.shadow.bias = -.00025;
  const hemi = new T.HemisphereLight();
  scene.add(sun, sun.target, hemi);
  scene.fog = new T.FogExp2();
  renderer.outputColorSpace = T.SRGBColorSpace;
  renderer.toneMapping = T.ACESFilmicToneMapping;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = T.PCFShadowMap;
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
  const fixtureLevel = () => groupEnabled ? state.preset.fixture : 0;
  function refresh() {
    const p = state.preset;
    sun.intensity = direct.value ? p.sun : 0;
    sun.castShadow = direct.value && p.sun > .25;
    hemi.intensity = indirect.value ? p.hemisphere : 0;
    scene.environmentIntensity = indirect.value ? p.environment : 0;
    for (const {light, intensity} of fixtures) light.intensity = direct.value ? intensity * fixtureLevel() : 0;
    renderer.shadowMap.needsUpdate = true;
  }
  function select(id) {
    const p = config.modes[id];
    if (!p) throw new Error('Unknown environment preset: ' + id);
    state.id = id;
    state.preset = p;
    state.wet.value = p.wet;
    state.wind.fromArray(p.wind);
    state.horizon.value.set(p.fogColor);
    state.fogDensity.value = p.fog;
    scene.fog.color.copy(state.horizon.value);
    scene.fog.density = p.fog;
    scene.background = scene.environment = skies.get(p.sky);
    scene.backgroundIntensity = p.skyDisplay;
    hemi.color.set(p.skyColor);
    hemi.groundColor.set(p.groundColor);
    sun.color.set(p.sunColor);
    renderer.toneMappingExposure = p.exposure;
    refresh();
  }
  function mountFixtures(specs, getWorldPoint, centre, scale) {
    sun.target.position.copy(centre);
    sun.position.copy(centre).addScaledVector(state.sunDirection.value, 33);
    const ids = new Set();
    fixtures = specs.map(spec => {
      if (ids.has(spec.id) || spec.type !== 'spot') throw new Error('Invalid fixture ' + spec.id);
      ids.add(spec.id);
      const light = new T.SpotLight(spec.color, 0, 7 * scale, spec.angle, .49, 2);
      light.name = spec.id;
      light.position.copy(getWorldPoint(spec.at));
      light.target.position.copy(getWorldPoint(spec.target));
      light.castShadow = spec.shadow;
      light.shadow.mapSize.set(512, 512);
      light.shadow.bias = -.0007;
      light.shadow.normalBias = .014;
      scene.add(light, light.target);
      return {light, intensity: spec.intensity * scale * scale};
    });
    if (state.preset) refresh();
    return fixtures;
  }
  select('day');
  function setFixtures(enabled) {
    groupEnabled=Boolean(enabled);
    refresh();
  }
  return {state,config,skyHashes,select,refresh,mountFixtures,direct,indirect,fixtureLevel,setFixtures,modes:Object.keys(config.modes)};
}
