import {Data3DTexture} from 'three';

const ASSETS = 'assets/lighting-a41/';
const ART_ASSETS = 'assets/lighting-a5/';
const num = n => n.toFixed(6);

export async function loadHouseProbes(halfFloats, linearHalfTexture, artPass, detailAssets) {
  const response = await fetch(ASSETS + 'probes.json');
  if (!response.ok) throw Error('A4.1 全屋探针索引缺失');
  const layout = await response.json();
  const [x, y, z] = layout.size;
  const count = x*y*z*4;
  const [day, night] = await Promise.all([
    halfFloats(ASSETS + 'day.rgba16f', count),
    halfFloats((detailAssets ?? (artPass ? ART_ASSETS : ASSETS)) + 'night.rgba16f', count),
  ]);
  if (artPass) {
    const offset = x*y*layout.main.height.length*layout.directions.length*4;
    const [bedroom, calibration] = await Promise.all([
      halfFloats(ART_ASSETS+'bedroom-day.rgba16f', count-offset),
      fetch((detailAssets??ART_ASSETS)+'calibration.json').then(r=>r.json()),
    ]);
    day.set(bedroom,offset);
    Object.assign(layout,calibration);
  }
  const texture = data => linearHalfTexture(new Data3DTexture(data,x,y,z));
  return {layout, texture:texture(day), nightTexture:texture(night)};
}

// A short nonuniform axis keeps the A4 living-room sample positions and adds
// detail near surveyed openings without increasing density in empty space.
function gridAxis(name, points) {
  const intervals = points.slice(0, -1).map((lo, i) => {
    const hi = points[i+1];
    return `if (v < ${num(hi)}) return ${num(i+.5)} + clamp((v - (${num(lo)}))/${num(hi-lo)}, 0., 1.);`;
  });
  return `float ${name}(float v) { ${intervals.join('\n')} return ${num(points.length-.5)}; }`;
}

export function houseProbeSource(layout, artPass) {
  const {main, bedroom, partition, frontDoor} = layout;
  const [west, east, south, north] = layout.envelope;
  const [doorLow, doorHigh, doorTop] = partition.door;
  const [nx, ny, nz] = layout.size;
  const mainLayers = main.height.length, bedLayers = bedroom.height.length;
  return `
varying vec3 a4World;
uniform highp sampler3D a4Probes;
uniform float a4Day;

float a41Roof(float y) {
  return ${num(layout.floor+layout.ridge)} -
    ${num(layout.ridge-layout.wall)} * abs(2. * y / ${num(layout.depth)} - 1.);
}

float a4LightingWeight() {
  vec3 p = vec3(a4World.x, -a4World.z, a4World.y);
  float height = smoothstep(${num(layout.floor-.018)}, ${num(layout.floor-.001)}, p.z) *
    (1. - smoothstep(.027, .085, p.z - a41Roof(p.y)));
  float shell = smoothstep(${num(west+.025)}, ${num(west+.109)}, p.x) *
    (1. - smoothstep(${num(east-.105)}, ${num(east-.025)}, p.x)) *
    smoothstep(${num(south+.015)}, ${num(south+.105)}, p.y) *
    (1. - smoothstep(${num(north-.105)}, ${num(north-.015)}, p.y));
  // Outdoor probes are used only on the open front threshold. Outward-
  // facing walls, windows and the rest of the porch stay on exterior light.
  float frontOpening = (1. - smoothstep(${num(frontDoor.width/2-.12)},
        ${num(frontDoor.width/2-.015)}, abs(p.x - (${num(frontDoor.x)})))) *
    (1. - smoothstep(${num(frontDoor.top-.12)}, ${num(frontDoor.top-.02)}, p.z));
  float threshold = frontOpening * smoothstep(-.40, .105, p.y);
  return height * max(shell, threshold * step(p.y, .105));
}

float a4RoomWeight() {
  return a4Day * a4LightingWeight();
}

${gridAxis('a41MainX', main.x)}
${gridAxis('a41MainY', main.planY)}
${gridAxis('a41MainHeight', main.height)}
${gridAxis('a41BedX', bedroom.x)}
${gridAxis('a41BedY', bedroom.planY)}
${gridAxis('a41BedHeight', bedroom.height)}

vec3 a41MainPoint(vec3 p) {
  float y = clamp(p.y, ${num(main.planY[0])}, ${num(main.planY.at(-1))});
  float h = (p.z - ${num(layout.bottom)}) / (a41Roof(y) - ${num(layout.bottom+layout.clearance)});
  return vec3(a41MainX(p.x), a41MainY(p.y), a41MainHeight(h));
}

vec4 a41Probe(vec3 p, float face, float layers, float offset) {
  p.z += face * layers + offset;
  return texture(a4Probes, p / vec3(${num(nx)}, ${num(ny)}, ${num(nz)}));
}

vec4 a41Direction(vec3 p, vec3 n, float layers, float offset) {
  vec3 w = n*n;
  return w.x * a41Probe(p, n.x < 0. ? 1. : 0., layers, offset) +
         w.y * a41Probe(p, n.y < 0. ? 3. : 2., layers, offset) +
         w.z * a41Probe(p, n.z < 0. ? 5. : 4., layers, offset);
}

vec3 a41ReadMain(vec3 p, vec3 n) {
  vec4 light = a41Direction(a41MainPoint(p), n, ${num(mainLayers)}, 0.);
  // If all the adjoining lattice points fall inside the partition, use the
  // same-height open space on its near side. Never borrow across the wall.
  if (light.a < .001) {
    p.y = clamp(p.y, .29, 6.38);
    if (p.x < ${num(partition.x)} && p.y < ${num(partition.front)}) p.y = min(p.y, 1.96);
    else p.x = max(p.x, ${num(partition.x+.51)});
    light = a41Direction(a41MainPoint(p), n, ${num(mainLayers)}, 0.);
  }
  return light.rgb / max(light.a, .001);
}

vec3 a4Irradiance(vec3 normal) {
  vec3 p = vec3(a4World.x, -a4World.z, a4World.y);
  vec3 n = vec3(normal.x, -normal.z, normal.y);
  float dx = p.x - (${num(partition.x)});
  bool inBed = dx < 0. && p.y > ${num(partition.front)} && p.z < ${num(partition.ceiling+.045)};
  float door = smoothstep(${num(doorLow-.01)}, ${num(doorLow+.085)}, p.y) *
    (1. - smoothstep(${num(doorHigh-.085)}, ${num(doorHigh+.01)}, p.y)) *
    (1. - smoothstep(${num(doorTop-.11)}, ${num(doorTop+.01)}, p.z));
  // Mix the two valid, independently baked fields within sight of the door.
  // Solid partitions and the bedroom ceiling keep their two sides separate.
  float bed = mix(inBed ? 1. : 0., 1. - smoothstep(-.65, .65, dx), door);
  vec3 response = vec3(0.);
  if (bed < 1.) response = (1. - bed) * a41ReadMain(p, n);
  if (bed > 0.) {
    vec3 at = vec3(a41BedX(p.x), a41BedY(p.y), a41BedHeight(p.z));
    vec4 light = a41Direction(at, n, ${num(bedLayers)}, ${num(mainLayers*6)});
    response += bed * light.rgb / max(light.a, .001);
  }
  return PI * mix(${num(layout.nightGain)}, ${num(layout.dayGain)}, a4Day) * response;
}

${nightVisibility(layout)}
${artPass ? fixtureVisibility(layout.nightLights) : ''}
`;
}

function fixtureVisibility(profiles) {
  const center = i => 'vec3('+profiles[i].position.map(num).join(', ')+')';
  const aimed=profiles.filter(p=>p.aim).map(p=>`
  if (distance(lamp, vec3(${p.position.map(num).join(',')})) < .04) {
    vec3 ray = a4World-lamp;
    return smoothstep(.10,.73,dot(normalize(ray), normalize(vec3(${p.aim.map(num).join(',')}))))
        ${p.nearLimit ? `* mix(.18,1.,smoothstep(.17,${num(p.nearLimit)},length(ray)))` : ''};
  }`).join('');
  return `
float a5FixtureVisibility(vec3 lamp) {
  ${aimed}
  if (distance(lamp, ${center(1)}) > .04 && distance(lamp, ${center(3)}) > .04) return 1.;
  vec3 ray = a4World - lamp;
  return 1. - .88 * smoothstep(-.18, .43, ray.y / max(length(ray), .001));
}
`;
}

function nightVisibility(layout) {
  const {partition, wallOpenings, envelope} = layout;
  const [west, east, south, north] = envelope;
  const [doorLow, doorHigh, doorTop] = partition.door;
  const walls = [
    ['west', 'x', 'y', west, south, north], ['east', 'x', 'y', east, south, north],
    ['south', 'y', 'x', south, west, east], ['north', 'y', 'x', north, west, east]
  ];
  // Trace against the surveyed wall planes. A crossing through the opaque
  // portion blocks a point light; windows and open doors transmit separately.
  const shell = walls.map(([label, across, along, plane, lo, hi])=>{
    const windows = wallOpenings[label].map(([a, b, bottom, top, door]) => {
      return `    pass = max(pass, ${door ? '1.' : '.64'} * a41Opening(q.${along}, q.z,
          vec4(${num(a)}, ${num(b)}, ${num(bottom)}, ${num(top)})));`;
    });
    return `
  if (a41Between(a.${across}, b.${across}, ${num(plane)})) {
    vec3 q = mix(a, b, ((${num(plane)}) - a.${across}) / (b.${across} - a.${across}));
    if (q.${along} > ${num(lo)} && q.${along} < ${num(hi)} && q.z <= a41Roof(q.y) && q.z > ${num(layout.floor-.30)}) {
      float pass = 0.;
${windows.join('\n')}
      visible *= pass;
    }
  }`;
  });
  return `
bool a41Between(float a, float b, float plane) { return (a < plane) != (b < plane); }
float a41Opening(float along, float height, vec4 aperture) {
  // A small penumbra at the jamb, not a fade across a solid wall.
  return smoothstep(aperture.x, aperture.x+.065, along) *
    (1. - smoothstep(aperture.y-.065, aperture.y, along)) *
    smoothstep(aperture.z-.022, aperture.z+.025, height) *
    (1. - smoothstep(aperture.w-.065, aperture.w, height));
}
float a41LampVisibility(vec3 worldLight) {
  vec3 a = vec3(a4World.x, -a4World.z, a4World.y);
  vec3 b = vec3(worldLight.x, -worldLight.z, worldLight.y);
  float visible = 1.;
  if (a41Between(a.x, b.x, ${num(partition.x)})) {
    vec3 q = mix(a, b, ((${num(partition.x)}) - a.x) / (b.x - a.x));
    if (q.y > ${num(partition.front)} && q.y < ${num(north)} && q.z < ${num(partition.ceiling)} && q.z >= ${num(layout.floor-.02)}) {
      visible *= a41Opening(q.y, q.z, vec4(${num(doorLow)}, ${num(doorHigh)}, ${num(layout.floor)}, ${num(doorTop)}));
    }
  }
  if (a41Between(a.y, b.y, ${num(partition.front)})) {
    vec3 q = mix(a, b, (${num(partition.front)} - a.y) / (b.y - a.y));
    if (q.x < ${num(partition.x)} && q.x > ${num(west)} && q.z < ${num(partition.ceiling)} && q.z >= ${num(layout.floor-.02)}) return 0.;
  }
  if (a41Between(a.z, b.z, ${num(partition.ceiling+.055)})) {
    vec3 q = mix(a, b, (${num(partition.ceiling+.055)} - a.z) / (b.z - a.z));
    if (q.x < ${num(partition.x)} && q.x > ${num(west)} && q.y > ${num(partition.front)} && q.y < ${num(north)}) return 0.;
  }
  ${shell.join('\n')}
  if (a.x > ${num(west)} && a.x < ${num(east)} && a.y > ${num(south)} && a.y < ${num(north)} &&
      a.z > a41Roof(a.y)+.10 && b.y > ${num(south)} && b.y < ${num(north)}) return 0.;
  return visible;
}
`;
}
