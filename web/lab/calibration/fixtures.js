import * as T from 'three';
import {createDirectionTexture} from '../../engine/region.js';
import {createMaterialBinding} from '../../engine/materials.js';
import {createShadowSystem} from '../../engine/shadows.js';

const linear = rgb => new T.Color().setRGB(...rgb, T.LinearSRGBColorSpace);
const uniform = value => ({value});

export function mountFixture(definition, key, renderer, width, height, channel, skies, transportBuffer) {
  const scene = new T.Scene();
  scene.background = new T.Color(0);
  const placement = definition.cameraCases?.[key] ?? definition.camera;
  const camera = new T.PerspectiveCamera(placement.fov, width / height, .01, 60);
  camera.position.fromArray(placement.at);
  camera.lookAt(...placement.target);
  camera.updateMatrixWorld();

  const transport = definition.transport;
  const zones = transportBuffer ? transport.zones : null;
  const field = transportBuffer ? createDirectionTexture(transport.grid,transportBuffer,zones?.length ?? 1) :
    new T.Data3DTexture(new Float32Array([0,0,0,1]),1,1,1);
  const vec = a => new T.Vector3().fromArray(a);
  if (!transportBuffer) {
    field.format=T.RGBAFormat;
    field.type=T.FloatType;
    field.needsUpdate=true;
  }
  const skyCase = definition.skyCases?.[key];
  const weather = skyCase && skies[skyCase.weather];
  const weatherIndex = {day:0, overcast:1, night:2};
  const occ = transport?.occluder;
  const can = transport?.canopy;
  const occMin = occ ? new T.Vector3(occ[0][0], 0, occ[0][1]) : new T.Vector3();
  const occMax = occ ? new T.Vector3(occ[1][0], occ[2], occ[1][1]) : new T.Vector3();
  const canMin = can ? new T.Vector3(can[0][0], 0, can[0][1]) : new T.Vector3();
  const canMax = can ? new T.Vector3(can[1][0], can[2], can[1][1]) : new T.Vector3();
  const sunRGB = skyCase?.sun && weather?.sunNormal ? new T.Color().setRGB(...weather.sunNormal, T.LinearSRGBColorSpace) : new T.Color(0);
  const region = {zoneCount:zones?.length,uniforms: {
    teField: uniform(field), teLocal: uniform(new T.Matrix4()), teNormalLocal: uniform(new T.Matrix3()),
    teGrid: uniform(vec(transport?.grid ?? [1,1,1])),
    teSampleMin: uniform(vec(transport?.min ?? [-1,-1,-1])),
    teSampleMax: uniform(vec(transport?.max ?? [1,1,1])),
    teRegionMin: uniform(vec(transport?.bounds?.[0] ?? [0,0,0])),
    teRegionMax: uniform(vec(transport?.bounds?.[1] ?? [0,0,0])),
    teOccMin: uniform(occMin), teOccMax: uniform(occMax),
    teCanMin: uniform(canMin), teCanMax: uniform(canMax),
    teRoof: uniform(new T.Vector2(transport?.bounds?.[1][1] ?? 0,0)),
    tePortal: uniform(new T.Vector2()), tePortalHeight: uniform(new T.Vector2()),
    teSkyComponent: uniform(skyCase ? (weatherIndex[skyCase.weather] ?? 0) : 0),
    teSkyOn: uniform(Number(Boolean(skyCase?.environment))),
    teSunRGB: uniform(sunRGB),
    teFixture: uniform(Number(key===transport?.bakeCase || (zones && !skyCase?.environment && !skyCase?.sun && definition.cases[key].length > 0))),
    teProbeOn: uniform(Number(Boolean(transportBuffer))),
  }};
  if (zones) {
    const join=transport.join;
    for (const [uniformName, property] of Object.entries({
      teZoneMin:'min', teZoneMax:'max', teZoneSampleMin:'sampleMin', teZoneSampleMax:'sampleMax',
    })) region.uniforms[uniformName] = uniform(zones.map(zone=>vec(zone[property])));
    Object.assign(region.uniforms,{
      teJoinMin:uniform(vec(join.min)),teJoinMax:uniform(vec(join.max)),
      teJoinAxis:uniform(join.axis),teJoinZones:uniform(new T.Vector2().fromArray(join.zones)),
      teJoinFade:uniform(Number(join.cases.includes(key))),
    });
  }
  const contact = {uniforms: {
    teContact: uniform(null), teContactMin: uniform(new T.Vector2()), teContactSpan: uniform(new T.Vector2(1, 1)),
    teContactFloor: uniform(-100),
  }};
  const env = {state: {wet: uniform(0)}, direct: uniform(true), indirect: uniform(true), refresh() {}};
  const shadowSystem = createShadowSystem('medium');
  const binding = createMaterialBinding(env, region, contact, shadowSystem);
  const chosen = channel === 'default' ? (definition.defaultChannel ?? (definition.objects.length && definition.objects.every(x => x.lambert) ? 'direct-diffuse' : 'beauty')) : channel;
  binding.inspect(chosen);
  if (!transportBuffer) region.uniforms.teProbeOn.value = 0;
  if (skyCase?.environment && env.indirect.value) scene.environment = weather.sky;
  if (skyCase?.visible) scene.background = weather.sky;
  const textures = [field], meshes = [], lights = [], samples = {};
  let environmentMap;
  if (definition.environment && !skyCase && env.indirect.value) {
    const e = definition.environment;
    const sky = new Uint16Array(128 * 64 * 4);
    const texel = [...e,1].map(T.DataUtils.toHalfFloat);
    for (let i = 0; i < sky.length; i += 4) sky.set(texel, i);
    environmentMap = new T.DataTexture(sky,128,64,T.RGBAFormat,T.HalfFloatType);
    environmentMap.minFilter = environmentMap.magFilter = T.LinearFilter;
    environmentMap.colorSpace = T.LinearSRGBColorSpace;
    environmentMap.mapping = T.EquirectangularReflectionMapping;
    environmentMap.needsUpdate = true;
    scene.environment = environmentMap;
    textures.push(environmentMap);
  }

  for (const spec of definition.objects.filter(x => !x.only || x.only.includes(key))) {
    const color = linear(definition.caseColors?.[key]?.[spec.id] ?? spec.color);
    let map = null;
    if (spec.texel) {
      map = new T.DataTexture(new Uint8Array([...spec.texel, 255]), 1, 1);
      map.colorSpace = spec.textureSpace === 'srgb' ? T.SRGBColorSpace : T.NoColorSpace;
      map.needsUpdate = true;
      textures.push(map);
    }
    const parameters = {color, map, roughness: spec.lambert ? 1 : (spec.roughness ?? .8), metalness: spec.metalness ?? 0};
    const material = spec.constant ? new T.MeshBasicMaterial({color, map, toneMapped: false}) :
      new T.MeshPhysicalMaterial({
        ...parameters, ior: spec.ior ?? 1.5, specularIntensity: spec.lambert ? 0 : 1,
        transmission: spec.transmission ?? 0,
        thickness: spec.transmission ? spec.size[2] : 0,
        clearcoat: spec.coat ?? 0, clearcoatRoughness: spec.coatRoughness ?? 0,
      });
    const geometry = spec.shape === 'box' ? new T.BoxGeometry(...spec.size) :
      spec.shape === 'sphere' ? new T.SphereGeometry(spec.radius, 64, 48) : new T.PlaneGeometry(...spec.size);
    const mesh = new T.Mesh(geometry, material);
    mesh.position.fromArray(spec.at);
    mesh.rotation.y = spec.yaw ?? 0;
    if (!spec.constant) {
      material.userData.materialClass = spec.transmission ? 'glass' : 'opaque';
      binding.bind(mesh);
      material.dispose();
    }
    scene.add(mesh);
    meshes.push(mesh);
    if (spec.constant || spec.shape === 'sphere') {
      const projected = mesh.position.clone().project(camera);
      samples[spec.id] = [(projected.x + 1) * .5, (1 - projected.y) * .5];
    }
  }
  renderer.shadowMap.enabled = Boolean(definition.shadows);
  renderer.shadowMap.type = T.BasicShadowMap;
  const inputs = [...definition.cases[key]];
  if (skyCase?.sun && weather.sun) inputs.push(weather.sun);
  for (const spec of env.direct.value ? inputs : []) {
    const tint = linear(spec.color ?? [1, 1, 1]);
    const light = spec.kind === 'sun' ? new T.DirectionalLight(tint, spec.strength) :
      spec.kind === 'spot' ? new T.SpotLight(tint, spec.strength, 0, spec.angle, spec.penumbra ?? .49, 2) :
      new T.PointLight(tint, spec.strength, 0, 2);
    light.position.fromArray(spec.at);
    if (light.isDirectionalLight) light.userData.angularDiameter = spec.angularDiameter ?? 0;
    else light.userData.lightRadius = spec.radius ?? 0;
    if (light.target) {
      light.target.position.fromArray(spec.target ?? [0, 0, 0]);
      scene.add(light.target);
    }
    if (spec.shadow) {
      light.castShadow = true;
      light.shadow.mapSize.set(1024, 1024);
      light.shadow.normalBias = .009;
      light.shadow.bias = -.00016;
      if (light.isDirectionalLight) {
        Object.assign(light.shadow.camera, {left: -5, right: 5, top: 5, bottom: -5, near: .1, far: 20});
      } else if (light.isPointLight) {
        light.shadow.camera.near = 0.25;
        light.shadow.camera.far = 25;
      } else if (light.isSpotLight) {
        light.shadow.camera.near = 0.25;
        light.shadow.camera.far = 25;
        light.shadow.camera.fov = (spec.angle * 2 * 180) / Math.PI;
        light.shadow.camera.updateProjectionMatrix();
      }
    }
    scene.add(light);
    lights.push(light);
  }
  shadowSystem.sync(scene);
  return {scene, camera, samples, dispose() {
    for (const mesh of meshes) { mesh.geometry.dispose(); mesh.material.dispose(); }
    for (const light of lights) { light.shadow?.dispose(); light.dispose(); }
    for (const texture of textures) texture.dispose();
  }};
}
