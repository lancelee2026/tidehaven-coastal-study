import {ShaderChunk} from 'three';

const number = n => Number(n).toFixed(6);
const world = ([x,y,z]) => `vec3(${number(x)},${number(z)},${number(-y)})`;

export async function loadWindowLighting() {
  const response = await fetch('assets/lighting-a21/apertures.json');
  if (!response.ok) throw Error('The indoor aperture data could not be loaded');
  const windows = await response.json();
  const sunLine = 'getDirectionalLightInfo( directionalLight, directLight );';
  // Scale only the existing sun's indoor BRDF response. The same light,
  // direction and shadow map continue to serve the exterior and the windows.
  const direct = ShaderChunk.lights_fragment_begin.replace(sunLine,
    sunLine + '\nif (a2Weather<.5 && a2InRoom()) directLight.color *= 1.18;');
  return {
    direct,
    indirect: `
float windowContribution(vec3 center, vec3 inward, float area, vec3 normal) {
  vec3 delta = center - a2World;
  float distanceSquared = max(dot(delta,delta), .09);
  vec3 towardWindow = delta * inversesqrt(distanceSquared);
  float intoRoom = max(0., dot(-towardWindow,inward));
  // Approximate projected solid angle, bounded at the aperture plane.
  float solidAngle = area / (distanceSquared + .52 * area);
  return solidAngle * intoRoom * max(0.,dot(normal,towardWindow));
}
vec3 windowIrradiance(vec3 normal) {
  float light = 0.;
  ${windows.map(w => `light += windowContribution(${world(w.center)},${world(w.normal)},${number(w.width*w.height)},normal);`).join('\n  ')}
  return vec3(.92,.97,1.0) * light * 1.04;
}
vec3 floorLampBounce(vec3 normal) {
  // The existing lamp illuminates the seaward reading corner. This broad
  // secondary lobe models light returned by the wall and floor near the seat.
  vec3 d = (a2World - vec3(-1.29,3.70,-4.57)) / vec3(1.50,1.24,2.15);
  float response = 1.0 - smoothstep(.13,1.0,dot(d,d));
  return vec3(1.0,.71,.43) * response * (.59 + .21 * max(normal.y,0.));
}
`
  };
}
