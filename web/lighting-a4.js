import * as T from 'three';

const ASSETS = 'assets/lighting-a4/';
const ROOM = {west: -9.12, east: 0, south: 0, north: 7.35};
const REFLECTORS = /^(kitchen_base_0|Satin galvanized steel|Blackened steel mounting hardware|Warm ivory satin cabinet enamel|Dark inactive display glass|kettle_0|tea_set_01|toaster_0)$/;
const CONTACT_ACTORS = /^(Collected \| (coastal-sofa|Rockingchair_01|open bookcase)|Furniture \| (library (oak coffee table|farmhouse table|farmhouse chair)|night reading standard)|Cabinet \| blue inset fronts|A3 \| (inset sink|range \||range fillers))/;
const WEST_CONTACT_ACTORS = /^(Furniture \| (turned double bed|bedside table|bedroom writing desk|front reading table|south window settle|chair)|Cabinet \| linen armoire)/;
const A5_CONTACT_ACTORS = /^A5 \| (bed \||nightstand|writing desk|desk chair|cabin cupboard|dining chair)/;
const FABRICS = /^(sofa_fabric|sofa_velvet|sofa_herringbone)$/;
const WOOD = /^(coffee_table_0|sofa_oak|Sash oak|Cabinet oak)$/;
const SUN_SHADOWS = T.ShaderChunk.lights_fragment_begin.replace(
  'directionalLightShadow.shadowRadius, vDirectionalShadowCoord',
  'directionalLightShadow.shadowRadius * mix(1., 1.65, a4RoomWeight()), vDirectionalShadowCoord'
);
const HOUSE_SHADOWS = SUN_SHADOWS.replace(
  'getPointLightInfo( pointLight, geometryPosition, directLight );',
  `getPointLightInfo( pointLight, geometryPosition, directLight );
   if (a4Day < .5 && directLight.visible) {
     vec3 lampDelta = pointLight.position - geometryPosition;
     vec3 lampWorld = a4World + (vec4(lampDelta, 0.) * viewMatrix).xyz;
     float radiusSquared = dot(lampDelta, lampDelta);
     directLight.color *= a41LampVisibility(lampWorld) * radiusSquared / (radiusSquared + .0169);
   }`
);

async function halfFloats(path, count) {
  const response = await fetch(path);
  if (!response.ok) throw Error('A4 光照数据缺失 · ' + path);
  const bytes = new DataView(await response.arrayBuffer());
  if (bytes.byteLength !== count * 2) throw Error('A4 光照数据长度错误 · ' + path);
  return Uint16Array.from({length: count}, (_, i) => bytes.getUint16(i * 2, true));
}

function linearHalfTexture(texture) {
  texture.format = T.RGBAFormat;
  texture.type = T.HalfFloatType;
  texture.colorSpace = T.LinearSRGBColorSpace;
  texture.minFilter = texture.magFilter = T.LinearFilter;
  texture.needsUpdate = true;
  return texture;
}

async function loadProbes() {
  const response = await fetch(ASSETS + 'probes.json');
  if (!response.ok) throw Error('A4 探针索引缺失');
  const layout = await response.json();
  const [nx, ny, nz] = layout.grid;
  const depth = nz * layout.directions.length;
  const data = await halfFloats(ASSETS + 'daylight.rgba16f', nx * ny * depth * 4);
  return {layout, texture: linearHalfTexture(new T.Data3DTexture(data, nx, ny, depth))};
}

async function loadReflection(renderer, path, width, height) {
  const data = await halfFloats(path, width * height * 4);
  const image = linearHalfTexture(new T.DataTexture(data, width, height));
  image.mapping = T.EquirectangularReflectionMapping;
  const pmrem = new T.PMREMGenerator(renderer);
  const room = pmrem.fromEquirectangular(image);
  pmrem.dispose();
  image.dispose();
  return room;
}

function sourceLabel(object) {
  for (let node = object; node; node = node.parent) {
    if (typeof node.userData.name === 'string') return node.userData.name;
  }
  return object.name;
}

// Adapt the A2 floor-facing depth capture. It tracks the real undersides,
// and redraws only when the source transforms or visibility change.
function floorContact(renderer, floor, room, wholeHouse, artPass) {
  const scene = new T.Scene();
  const actors = [];
  const width = room.east - room.west, depth = room.north - room.south;
  const camera = new T.OrthographicCamera(-width/2, width/2, depth/2, -depth/2, .01, .54);
  camera.up.set(0, 0, 1);
  camera.position.set((room.west+room.east)/2, floor-.055, -(room.north+room.south)/2);
  camera.lookAt(camera.position.x, floor+1, camera.position.z);
  const target = new T.WebGLRenderTarget(wholeHouse ? 720 : 512, 416, {depthBuffer: true});
  const height = new T.ShaderMaterial({
    side: T.DoubleSide,
    uniforms: {floor: {value: floor}},
    vertexShader: `varying float worldY;
      void main() {
        vec4 p = modelMatrix * vec4(position, 1.);
        worldY = p.y;
        gl_Position = projectionMatrix * viewMatrix * p;
      }`,
    fragmentShader: `uniform float floor; varying float worldY;
      void main() { gl_FragColor = vec4(vec3(clamp((worldY-floor)/.38, 0., 1.)), 1.); }`,
  });

  function add(object) {
    const label = sourceLabel(object);
    if (!CONTACT_ACTORS.test(label) && !(wholeHouse && WEST_CONTACT_ACTORS.test(label)) &&
        !(artPass && A5_CONTACT_ACTORS.test(label))) return false;
    const proxy = new T.Mesh(object.geometry, height);
    proxy.matrixAutoUpdate = false;
    scene.add(proxy);
    actors.push({object, proxy});
    return true;
  }

  let dirty = true;
  const previousColor = new T.Color();
  function update() {
    for (const {object, proxy} of actors) {
      object.updateWorldMatrix(true, false);
      let visible = !!object.parent;
      for (let node = object; node && visible; node = node.parent) visible = node.visible;
      if (proxy.visible !== visible || !proxy.matrix.equals(object.matrixWorld)) {
        proxy.visible = visible;
        proxy.matrix.copy(object.matrixWorld);
        proxy.matrixWorldNeedsUpdate = true;
        dirty = true;
      }
    }
    if (!dirty) return;
    dirty = false;
    const previous = renderer.getRenderTarget();
    renderer.getClearColor(previousColor);
    const alpha = renderer.getClearAlpha();
    renderer.setRenderTarget(target);
    renderer.setClearColor(0xffffff, 1);
    renderer.clear();
    renderer.render(scene, camera);
    renderer.setRenderTarget(previous);
    renderer.setClearColor(previousColor, alpha);
  }
  return {add, update, texture: target.texture};
}

const num = n => n.toFixed(6);
const pair = a => 'vec2(' + a.map(num).join(', ') + ')';

function probeSource(layout) {
  const [nx, ny, nz] = layout.grid;
  return `
varying vec3 a4World;
uniform highp sampler3D a4Probes;
uniform float a4Day;

float a4Roof(float planY) {
  return ${num(layout.floor+layout.ridge)} -
    ${num(layout.ridge-layout.wall)} * abs(2. * planY / ${num(layout.depth)} - 1.);
}

float a4RoomWeight() {
  vec3 p = vec3(a4World.x, -a4World.z, a4World.y);
  vec2 nearWall = smoothstep(vec2(-9.16, .015), vec2(-8.99, .105), p.xy);
  vec2 farWall = 1. - smoothstep(vec2(-.105, 7.245), vec2(-.025, 7.335), p.xy);
  float insideHeight = smoothstep(${num(layout.floor-.018)}, ${num(layout.floor-.001)}, p.z) *
    (1. - smoothstep(.027, .085, p.z - a4Roof(p.y)));
  return a4Day * nearWall.x * nearWall.y * farWall.x * farWall.y * insideHeight;
}

vec3 a4ProbePoint() {
  vec2 p = vec2(a4World.x, -a4World.z);
  vec2 uv = (p - vec2(${num(layout.x[0])}, ${num(layout.planY[0])})) /
    vec2(${num(layout.x[1]-layout.x[0])}, ${num(layout.planY[1]-layout.planY[0])});
  float y = clamp(p.y, ${pair(layout.planY)}.x, ${pair(layout.planY)}.y);
  float height = (a4World.y - ${num(layout.bottom)}) /
    (a4Roof(y) - ${num(layout.clearance+layout.bottom)});
  return clamp(vec3(uv, height), 0., 1.) * vec3(${num(nx-1)}, ${num(ny-1)}, ${num(nz-1)}) + .5;
}

vec3 a4Sample(vec3 p, float face) {
  p.z += face * ${num(nz)};
  return texture(a4Probes, p / vec3(${num(nx)}, ${num(ny)}, ${num(nz*6)})).rgb;
}

vec3 a4Irradiance(vec3 normal) {
  vec3 p = a4ProbePoint();
  vec3 n = vec3(normal.x, -normal.z, normal.y);
  vec3 w = n*n;
  // Convert white Lambert radiance to incident irradiance and calibrate
  // the room against the existing renderer exposure.
  return PI * 1.48 * (
    w.x * a4Sample(p, n.x < 0. ? 1. : 0.) +
    w.y * a4Sample(p, n.y < 0. ? 3. : 2.) +
    w.z * a4Sample(p, n.z < 0. ? 5. : 4.));
}
`;
}

function contactSource(room) {
  return `
uniform sampler2D a4Contact;
float a4ContactTap(vec2 offset) {
  vec2 uv = (a4World.xz + vec2(${num(-room.west)}, ${num(room.north)}) + offset) /
    vec2(${num(room.east-room.west)}, ${num(room.north-room.south)});
  return smoothstep(.02, .91, texture2D(a4Contact, uv).r);
}
float a4FloorVisibility() {
  float visible = .24 * a4ContactTap(vec2(0.));
  visible += .11 * (a4ContactTap(vec2(.055, 0.)) + a4ContactTap(vec2(-.055, 0.)) +
                    a4ContactTap(vec2(0., .055)) + a4ContactTap(vec2(0., -.055)));
  visible += .08 * (a4ContactTap(vec2(.050, .050)) + a4ContactTap(vec2(-.050, .050)) +
                    a4ContactTap(vec2(.050, -.050)) + a4ContactTap(vec2(-.050, -.050)));
  return mix(.55, 1., visible);
}
`;
}

function bindProbes(material, volume, contact, day, floorReceiver, shaderSource, room, wholeHouse, artPass) {
  const previous = material.onBeforeCompile;
  const key = material.customProgramCacheKey();
  const walls = material.name === 'Interior lime';
  const shade = material.name === 'Linen';
  const fabric = FABRICS.test(material.name);
  const wood = WOOD.test(material.name);
  const sink = material.name === 'kitchen_base_0';
  const steel = material.name === 'Satin galvanized steel';
  const buildingAO = walls || material.name === 'Roof lining' || material.name === 'Floor';
  const weight = wholeHouse ? 'a4LightingWeight()' : 'a4RoomWeight()';
  const variant = [floorReceiver, walls, shade, fabric, wood, sink, steel, buildingAO].map(Number).join('');
  material.customProgramCacheKey = () => key + '|A4 diffuse probes/' + variant;
  material.onBeforeCompile = function (shader, renderer) {
    previous.call(this, shader, renderer);
    Object.assign(shader.uniforms, {a4Probes: volume, a4Day: day});
    if (floorReceiver) shader.uniforms.a4Contact = {value: contact.texture};
    shader.vertexShader = 'varying vec3 a4World;\n' + shader.vertexShader.replace(
      '#include <worldpos_vertex>', `#include <worldpos_vertex>
      vec4 a4Point = vec4(transformed, 1.);
      #ifdef USE_INSTANCING
        a4Point = instanceMatrix * a4Point;
      #endif
      a4World = (modelMatrix * a4Point).xyz;`
    );
    shader.fragmentShader = shader.fragmentShader.replace('#include <common>',
      '#include <common>\n' + shaderSource + (floorReceiver ? contactSource(room) : '')
    );
    shader.fragmentShader = shader.fragmentShader.replace('#include <lights_fragment_begin>',
      artPass ? HOUSE_SHADOWS.replace('a41LampVisibility(lampWorld)',
        'a41LampVisibility(lampWorld) * a5FixtureVisibility(lampWorld)') : wholeHouse ? HOUSE_SHADOWS : SUN_SHADOWS);
    shader.fragmentShader = shader.fragmentShader.replace('#include <lights_fragment_end>', `
      float a4Weight = ${weight};
      if (a4Weight > 0.) {
        vec3 a4Normal = transformNormalByInverseViewMatrix(normalize(mix(nonPerturbedNormal, normal, .30)), viewMatrix);
        vec3 a4Indirect = a4Irradiance(a4Normal);
        ${floorReceiver ? 'a4Indirect *= a4FloorVisibility();' : ''}
        irradiance = mix(irradiance, a4Indirect, a4Weight);
        iblIrradiance *= 1. - a4Weight;
        ${fabric ? 'radiance *= 1. - .29 * a4Weight * a4Day;' : ''}
        ${sink || steel ? 'radiance = mix(radiance, vec3(dot(radiance, vec3(.2126,.7152,.0722))), a4Weight * a4Day * .48);' : ''}
      }
      #include <lights_fragment_end>`);
    if (buildingAO) {
      // The architectural vertex colors carry legacy accessibility only.
      // Keep a little of the fine geometry contact while reducing its
      // overlap with the probe field. Furniture tint is left as authored.
      shader.fragmentShader = shader.fragmentShader.replace('#include <color_fragment>', `
        vec3 beforeVertexAO = diffuseColor.rgb;
        #include <color_fragment>
        diffuseColor.rgb = mix(diffuseColor.rgb, beforeVertexAO, .18 * ${weight});
      `);
    }
    if (floorReceiver) {
      // The original floor pass contains a static furniture footprint. Fade
      // it away where the live floor-contact pass supplies daytime occlusion.
      shader.fragmentShader = shader.fragmentShader.replace(
        'diffuseColor.rgb*=texture2D(floorAO,uvAO).rrr;',
        'diffuseColor.rgb*=mix(texture2D(floorAO,uvAO).rrr,vec3(1.),'+weight+');'
      );
    }
    if (walls) {
      shader.fragmentShader = shader.fragmentShader.replace('#include <emissivemap_fragment>',
        '#include <emissivemap_fragment>\n totalEmissiveRadiance *= 1. - a4RoomWeight();'
      );
    }
    if (shade) {
      // Low transmission approximation on the existing floor lamp's fabric.
      // The shade's texture stays visible and the actual point light remains
      // the source of light on its surroundings.
      shader.fragmentShader = shader.fragmentShader.replace('#include <emissivemap_fragment>', `
        #include <emissivemap_fragment>
        vec3 fromBulb = a4World - vec3(-.71, 4.12, -5.80);
        float onShade = 1. - smoothstep(.25, .32, length(fromBulb));
        ${wholeHouse ? `
          onShade += .68 * (1. - smoothstep(.18, .27, distance(a4World, vec3(-12.28, 3.76, -6.27))));
          onShade += .65 * (1. - smoothstep(.21, .29, distance(a4World, vec3(-10.22, 3.90, -.51))));
        ` : ''}
        totalEmissiveRadiance += (1. - a4Day) * onShade *
          diffuseColor.rgb * vec3(.31, .18, .091);
      `);
    }
    if (fabric || wood || sink || steel) {
      shader.fragmentShader = shader.fragmentShader.replace('#include <metalnessmap_fragment>', `
        #include <metalnessmap_fragment>
        float finishWeight = ${weight};
        ${fabric ? 'roughnessFactor = mix(roughnessFactor, max(roughnessFactor, .73), finishWeight);' : ''}
        ${wood ? 'roughnessFactor = min(1., roughnessFactor + .045 * finishWeight);' : ''}
        ${steel ? 'roughnessFactor = mix(roughnessFactor, max(roughnessFactor, .48), finishWeight);' : ''}
        ${sink ? `
          float steelWeight = finishWeight * smoothstep(.35, .85, metalnessFactor);
          roughnessFactor = mix(roughnessFactor, max(roughnessFactor, .34), steelWeight);
          float grey = dot(diffuseColor.rgb, vec3(.2126,.7152,.0722));
          diffuseColor.rgb = mix(diffuseColor.rgb, vec3(grey), .62 * steelWeight);
        ` : ''}
      `);
    }
  };
}

export async function createA4Lighting(renderer, wholeHouse, artPass, detailAssets) {
  const house = wholeHouse ? await import('./lighting-house.js') : null;
  const [probes, reflection, nightReflection] = await Promise.all([
    house ? house.loadHouseProbes(halfFloats, linearHalfTexture, artPass, detailAssets) : loadProbes(),
    loadReflection(renderer, ASSETS + 'kitchen.rgba16f', 256, 128),
    house ? loadReflection(renderer, (detailAssets??'assets/'+(artPass?'lighting-a5':'lighting-a41')+'/')+'kitchen-night.rgba16f', 128, 64) : null
  ]);
  const [west, east, south, north] = house ? probes.layout.envelope : [ROOM.west, ROOM.east, ROOM.south, ROOM.north];
  const room = {west, east, south, north};
  const shaderSource = house ? house.houseProbeSource(probes.layout, artPass) : probeSource(probes.layout);
  const contact = floorContact(renderer, probes.layout.floor, room, wholeHouse, artPass);
  const volume = {value: probes.texture};
  const day = {value: 1};
  const surfaces = new Set(), reflectors = new Set(), kitchenClones = new Map();
  const bounds = new T.Box3();
  const region = new T.Box3(
    new T.Vector3(west-.05, 2.65, -north),
    new T.Vector3(east, 7.41, wholeHouse ? .40 : 0)
  );

  function register(object) {
    let material = object.material;
    if (!material.isMeshStandardMaterial || material.name === 'Casement glass') return false;
    if (!object.geometry.boundingBox) object.geometry.computeBoundingBox();
    bounds.copy(object.geometry.boundingBox).applyMatrix4(object.matrixWorld);
    if (!bounds.intersectsBox(region)) return false;
    const inKitchen = /^(A3|A5|A85) \|/.test(sourceLabel(object)) && bounds.max.z < -6.25;
    if (REFLECTORS.test(material.name) && (!house || inKitchen)) {
      if (house) {
        if (!kitchenClones.has(material)) kitchenClones.set(material, material.clone());
        material = object.material = kitchenClones.get(material);
      }
      reflectors.add(material);
    }
    surfaces.add(material);
    return bounds.min.y < probes.layout.floor+.41 && contact.add(object);
  }

  function bind() {
    for (const material of surfaces) {
      const floorReceiver = ['Floor', 'kilim_0', 'braided_0'].includes(material.name) ||
        (wholeHouse && material.name === 'Tapestry');
      bindProbes(material, volume, contact, day, floorReceiver, shaderSource, room, wholeHouse, artPass);
    }
  }

  function setWeather(storm) {
    day.value = storm ? 0 : 1;
    if (house) volume.value = storm ? probes.nightTexture : probes.texture;
    for (const material of reflectors) {
      const isSink = material.name === 'kitchen_base_0';
      material.envMap = storm ? nightReflection?.texture ?? null : reflection.texture;
      material.envMapIntensity = storm ? (nightReflection ? .83 : 1) : (isSink ? 1.16 : .96);
    }
  }

  function update() {
    if (day.value || house) contact.update();
  }

  return {register, bind, setWeather, update, nightLights:house ? probes.layout.nightLights : null};
}
