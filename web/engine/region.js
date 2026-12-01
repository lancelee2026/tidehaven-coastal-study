import * as T from 'three';

const vec = a => new T.Vector3().fromArray(a);
const channel = (values, a, b, t) => values[a].clone().lerp(values[b], t);

export async function loadRegion(definition, url, localFromWorld) {
  const response = await fetch(url);
  if (!response.ok) throw new Error('Local Cycles probes unavailable: ' + url);
  const pack = await response.json();
  const modes = new Map();
  for (const [mode, field] of Object.entries(pack.modes)) {
    if (field.length !== 8 || field.some(rgb => rgb.length !== 3 || rgb.some(x => !Number.isFinite(x) || x < 0))) {
      throw new Error('Invalid probe field: ' + mode);
    }
    modes.set(mode, field.map(vec));
  }
  if (pack.version !== 1) throw new Error('Unsupported probe volume');
  const uniforms = {
    teLocal: {value: localFromWorld}, teCorners: {value: []},
    teRegionMin: {value: vec(definition.min)}, teRegionMax: {value: vec(definition.max)},
    teSampleMin: {value: vec(definition.sampleMin)}, teSampleMax: {value: vec(definition.sampleMax)},
    tePortal: {value: new T.Vector2().fromArray(definition.portal)},
    teProbeOn: {value: 1},
  };
  function select(id) {
    if (!modes.has(id)) throw new Error('Missing Cycles field ' + id);
    uniforms.teCorners.value = modes.get(id);
  }
  select('day');
  function sample(point) {
    const {teLocal, teSampleMin, teSampleMax, teCorners} = uniforms;
    const f = point.clone().applyMatrix4(teLocal.value).sub(teSampleMin.value)
      .divide(teSampleMax.value.clone().sub(teSampleMin.value)).clampScalar(0, 1);
    const v = teCorners.value;
    return channel(v, 0, 1, f.z).lerp(channel(v, 2, 3, f.z), f.y)
      .lerp(channel(v, 4, 5, f.z).lerp(channel(v, 6, 7, f.z), f.y), f.x);
  }
  return {uniforms, select, sample};
}

export const regionGLSL = `
  uniform vec3 teCorners[8],teRegionMin,teRegionMax,teSampleMin,teSampleMax;
  uniform vec2 tePortal;
  uniform float teProbeOn;
  varying vec3 teRoomPoint;
  vec4 teRegion() {
    vec3 margin=min(teRoomPoint-teRegionMin,teRegionMax-teRoomPoint);
    float side=min(margin.x,margin.y);
    float portal=1.-smoothstep(tePortal.y-.03,tePortal.y+.19,abs(teRoomPoint.x-tePortal.x));
    float front=teRegionMax.z-teRoomPoint.z;
    float back=teRoomPoint.z-teRegionMin.z;
    float threshold=mix(smoothstep(-.035,.094,front),smoothstep(-.18,.47,front),portal);
    float blend=smoothstep(-.035,.094,min(side,back))*threshold*teProbeOn;
    vec3 t=clamp((teRoomPoint-teSampleMin)/(teSampleMax-teSampleMin),0.,1.);
    vec3 left=mix(mix(teCorners[0],teCorners[1],t.z),mix(teCorners[2],teCorners[3],t.z),t.y);
    vec3 right=mix(mix(teCorners[4],teCorners[5],t.z),mix(teCorners[6],teCorners[7],t.z),t.y);
    return vec4(mix(left,right,t.x),blend);
  }`;
