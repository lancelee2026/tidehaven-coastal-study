import * as T from 'three';

const ENCODING = 'equirect-linear-srgb-rgba16f-le';
const COMPONENTS = ['day', 'overcast', 'night', 'sun', 'fixtures'];
const layoutURL = '/assets/te02/';

const HALF_TO_FLOAT = new Float32Array(65536);
for (let i = 0; i < 65536; i++) HALF_TO_FLOAT[i] = T.DataUtils.fromHalfFloat(i);

function canonical(input) {
  if (Array.isArray(input)) return '[' + input.map(canonical).join(',') + ']';
  if (input && typeof input === 'object') {
    return '{' + Object.keys(input).sort().map(k => JSON.stringify(k) + ':' + canonical(input[k])).join(',') + '}';
  }
  return JSON.stringify(input);
}

async function sha256Hex(buffer) {
  const digest = await crypto.subtle.digest('SHA-256', buffer);
  return Array.from(new Uint8Array(digest), b => b.toString(16).padStart(2, '0')).join('');
}

export function defaultReflectionSpec(def, roof = null) {
  const r = def.region;
  const insetX = Math.min(0.06, (r.max[0] - r.min[0]) * 0.05);
  const insetZ = Math.min(0.06, (r.max[2] - r.min[2]) * 0.05);
  const floorY = def.metrics?.floorHeight ?? 0;
  const ceilY = roof && roof[0] > r.max[1] ? roof[0] : r.max[1];
  return {
    resolution: [256, 128],
    probe: [(r.min[0] + r.max[0]) * 0.5, floorY + 1.5, (r.min[2] + r.max[2]) * 0.5],
    boxMin: [r.min[0] + insetX, floorY, r.min[2] + insetZ],
    boxMax: [r.max[0] - insetX, ceilY, r.max[2] - insetZ],
  };
}

export function createNoopReflections() {
  const dummy = new T.DataTexture(new Uint8Array([0, 0, 0, 255]), 1, 1);
  dummy.needsUpdate = true;
  const uniforms = {
    teReflMap: {value: dummy},
    teReflOrigin: {value: new T.Vector3()},
    teReflBoxMin: {value: new T.Vector3()},
    teReflBoxMax: {value: new T.Vector3()},
    teReflMaxMip: {value: 4},
    teReflTexel: {value: new T.Vector2(1, 1)},
    teReflOn: {value: 0},
  };
  return {
    available: false,
    uniforms,
    bytes: 0,
    vramBytes: 0,
    lastComposeMs: 0,
    lastPmremMs: 0,
    select() {},
    dispose() { dummy.dispose(); },
  };
}

export function createReflectionPack({buffer, resolution, probe, boxMin, boxMax, renderer, environment, metadata = null}) {
  const [width, height] = resolution;
  const texels = width * height;
  const stride = texels * 4;
  const expectedBytes = COMPONENTS.length * stride * 2;
  if (buffer.byteLength !== expectedBytes) {
    throw new Error('Invalid local reflection pack length: ' + buffer.byteLength + ' !== ' + expectedBytes);
  }
  const packed = new Uint16Array(buffer);
  for (let i = 0; i < packed.length; i++) {
    const v = packed[i];
    if ((v & 0x8000) !== 0 || (v & 0x7c00) === 0x7c00) {
      throw new Error('Invalid linear HDR reflection radiance values');
    }
  }

  const composedData = new Float32Array(stride);
  for (let p = 3; p < stride; p += 4) composedData[p] = 1.0;
  const composedTexture = new T.DataTexture(composedData, width, height, T.RGBAFormat, T.FloatType);
  composedTexture.colorSpace = T.LinearSRGBColorSpace;
  composedTexture.mapping = T.EquirectangularReflectionMapping;
  composedTexture.minFilter = composedTexture.magFilter = T.LinearFilter;
  composedTexture.wrapS = T.RepeatWrapping;
  composedTexture.wrapT = T.ClampToEdgeWrapping;
  composedTexture.flipY = false;

  const pmrem = new T.PMREMGenerator(renderer);
  pmrem.compileEquirectangularShader();

  const cubeSize = Math.pow(2, Math.floor(Math.log2(width / 4)));
  const maxMip = Math.floor(Math.log2(cubeSize));
  let pmremTarget = null;

  const uniforms = {
    teReflMap: {value: null},
    teReflOrigin: {value: new T.Vector3().fromArray(probe)},
    teReflBoxMin: {value: new T.Vector3().fromArray(boxMin)},
    teReflBoxMax: {value: new T.Vector3().fromArray(boxMax)},
    teReflMaxMip: {value: maxMip},
    teReflTexel: {value: new T.Vector2(1, 1)},
    teReflOn: {value: 1},
  };

  let lastKey = '';
  let lastComposeMs = 0;
  let lastPmremMs = 0;

  function compose(skyIndex, sunRGB, fixtureLevel, skyOn = 1) {
    const key = [skyIndex, skyOn, sunRGB[0], sunRGB[1], sunRGB[2], fixtureLevel].join('|');
    if (key === lastKey && pmremTarget) return;
    lastKey = key;

    const t0 = performance.now();
    const skyOff = skyIndex * stride;
    const sunOff = 3 * stride;
    const fixOff = 4 * stride;
    const sr = sunRGB[0], sg = sunRGB[1], sb = sunRGB[2];
    const hasSun = sr > 0 || sg > 0 || sb > 0;
    const hasFix = fixtureLevel > 0;
    const hasSky = skyOn > 0;

    for (let i = 0; i < stride; i += 4) {
      let r = hasSky ? HALF_TO_FLOAT[packed[skyOff + i]] * skyOn : 0;
      let g = hasSky ? HALF_TO_FLOAT[packed[skyOff + i + 1]] * skyOn : 0;
      let b = hasSky ? HALF_TO_FLOAT[packed[skyOff + i + 2]] * skyOn : 0;
      if (hasSun) {
        r += HALF_TO_FLOAT[packed[sunOff + i]] * sr;
        g += HALF_TO_FLOAT[packed[sunOff + i + 1]] * sg;
        b += HALF_TO_FLOAT[packed[sunOff + i + 2]] * sb;
      }
      if (hasFix) {
        r += HALF_TO_FLOAT[packed[fixOff + i]] * fixtureLevel;
        g += HALF_TO_FLOAT[packed[fixOff + i + 1]] * fixtureLevel;
        b += HALF_TO_FLOAT[packed[fixOff + i + 2]] * fixtureLevel;
      }
      composedData[i] = r;
      composedData[i + 1] = g;
      composedData[i + 2] = b;
    }
    composedTexture.needsUpdate = true;
    lastComposeMs = performance.now() - t0;

    const t1 = performance.now();
    pmremTarget = pmrem.fromEquirectangular(composedTexture, pmremTarget);
    lastPmremMs = performance.now() - t1;

    uniforms.teReflMap.value = pmremTarget.texture;
    uniforms.teReflTexel.value.set(1 / pmremTarget.width, 1 / pmremTarget.height);
  }

  function select(id) {
    if (!Object.hasOwn(environment.config.modes, id)) throw new Error('No reflection state for ' + id);
    const mode = environment.config.modes[id];
    compose(COMPONENTS.indexOf(id), mode.sunNormal, environment.fixtureLevel(), 1);
  }

  function sampleRaw(localDir) {
    const d = localDir.clone().normalize();
    const u = ((Math.atan2(d.z, d.x) / (Math.PI * 2) + 0.5) % 1 + 1) % 1;
    const v = Math.max(0, Math.min(1, Math.asin(Math.max(-1, Math.min(1, d.y))) / Math.PI + 0.5));
    const ix = Math.min(width - 1, Math.floor(u * width));
    const iy = Math.min(height - 1, Math.floor(v * height));
    const idx = (iy * width + ix) * 4;
    return [composedData[idx], composedData[idx + 1], composedData[idx + 2]];
  }

  if (environment?.state?.id) select(environment.state.id);
  else compose(0, [0, 0, 0], 0, 1);

  const pmremVramBytes = pmremTarget ? pmremTarget.width * pmremTarget.height * 8 : 0;
  const stagingVramBytes = width * height * 16;

  return {
    available: true,
    uniforms,
    bytes: buffer.byteLength,
    vramBytes: pmremVramBytes + stagingVramBytes,
    pmremResolution: pmremTarget ? [pmremTarget.width, pmremTarget.height] : [0, 0],
    resolution,
    metadata,
    get lastComposeMs() { return lastComposeMs; },
    get lastPmremMs() { return lastPmremMs; },
    compose,
    select,
    sampleRaw,
    dispose() {
      pmremTarget?.dispose();
      composedTexture.dispose();
      pmrem.dispose();
    },
  };
}

export async function loadReflections(layout, renderer, environment) {
  const response = await fetch(layoutURL + layout.file + '-refl.json');
  if (!response.ok) throw new Error('Local reflection bake index unavailable: ' + layout.file);
  const meta = await response.json();
  const spec = layout.reflection ?? defaultReflectionSpec(layout.def, layout.roof);
  const expected = {
    resolution: spec.resolution,
    probe: spec.probe,
    boxMin: spec.boxMin,
    boxMax: spec.boxMax,
    transform: layout.transform,
    fixed: layout.fixed,
    region: layout.def.region,
    skiesSHA256: environment.skyHashes,
    fixtures: layout.def.fixtures,
    sunDirection: environment.config.sunDirection,
    environment: environment.config.modes,
    components: COMPONENTS,
  };
  for (const [key, value] of Object.entries(expected)) {
    if (canonical(meta[key]) !== canonical(value)) {
      throw new Error('Local reflection bake is stale: ' + key);
    }
  }
  if (meta.version !== 1 || meta.encoding !== ENCODING) {
    throw new Error('Unsupported local reflection pack');
  }
  const binary = await fetch(layoutURL + meta.file);
  if (!binary.ok) throw new Error('Local reflection texture unavailable: ' + meta.file);
  const buffer = await binary.arrayBuffer();
  const digest = await sha256Hex(buffer);
  if (meta.sha256 && digest !== meta.sha256) {
    throw new Error('Local reflection pack checksum mismatch: ' + meta.file);
  }
  return createReflectionPack({
    buffer,
    resolution: meta.resolution,
    probe: meta.probe,
    boxMin: meta.boxMin,
    boxMax: meta.boxMax,
    renderer,
    environment,
    metadata: meta,
  });
}

export const reflectionGLSL = `
  uniform sampler2D teReflMap;
  uniform vec3 teReflOrigin, teReflBoxMin, teReflBoxMax;
  uniform float teReflMaxMip, teReflOn;
  uniform vec2 teReflTexel;

  float teReflFace(vec3 d) {
    vec3 a = abs(d);
    if (a.x > a.z) return a.x > a.y ? (d.x > 0. ? 0. : 3.) : (d.y > 0. ? 1. : 4.);
    return a.z > a.y ? (d.z > 0. ? 2. : 5.) : (d.y > 0. ? 1. : 4.);
  }

  vec2 teReflUV(vec3 d, float face) {
    vec2 uv;
    if (face == 0.) uv = vec2(d.z, d.y) / abs(d.x);
    else if (face == 1.) uv = vec2(-d.x, -d.z) / abs(d.y);
    else if (face == 2.) uv = vec2(-d.x, d.y) / abs(d.z);
    else if (face == 3.) uv = vec2(-d.z, d.y) / abs(d.x);
    else if (face == 4.) uv = vec2(-d.x, d.z) / abs(d.y);
    else uv = vec2(d.x, d.y) / abs(d.z);
    return 0.5 * (uv + 1.0);
  }

  vec3 teReflBilinear(vec3 d, float mipInt) {
    float face = teReflFace(d);
    float filterInt = max(4.0 - mipInt, 0.0);
    mipInt = max(mipInt, 4.0);
    float faceSize = exp2(mipInt);
    highp vec2 uv = teReflUV(d, face) * (faceSize - 2.0) + 1.0;
    if (face > 2.0) {
      uv.y += faceSize;
      face -= 3.0;
    }
    uv.x += face * faceSize + filterInt * 48.0;
    uv.y += 4.0 * (exp2(teReflMaxMip) - faceSize);
    uv *= teReflTexel;
    return texture2D(teReflMap, uv).rgb;
  }

  float teReflRoughnessToMip(float r) {
    if (r >= 0.8) return (1.0 - r) * 5.0 - 2.0;
    if (r >= 0.4) return (0.8 - r) * 7.5 - 1.0;
    if (r >= 0.305) return (0.4 - r) * 10.5263158 + 2.0;
    if (r >= 0.21) return (0.305 - r) * 10.5263158 + 3.0;
    return -2.0 * log2(max(1.16 * r, 1e-4));
  }

  vec3 teSampleLocalRefl(vec3 localDir, float roughness) {
    float mip = clamp(teReflRoughnessToMip(roughness), -2.0, teReflMaxMip);
    float mipF = fract(mip);
    float mipInt = floor(mip);
    vec3 c0 = teReflBilinear(localDir, mipInt);
    if (mipF == 0.0) return c0;
    vec3 c1 = teReflBilinear(localDir, mipInt + 1.0);
    return mix(c0, c1, mipF);
  }

  vec3 teBoxProject(vec3 localPos, vec3 localDir) {
    vec3 p = clamp(localPos, teReflBoxMin + vec3(0.01), teReflBoxMax - vec3(0.01));
    vec3 safeDir = mix(vec3(-1.0), vec3(1.0), step(vec3(0.0), localDir)) * max(abs(localDir), vec3(1e-4));
    vec3 tMin = (teReflBoxMin - p) / safeDir;
    vec3 tMax = (teReflBoxMax - p) / safeDir;
    vec3 tFar = max(tMin, tMax);
    float tHit = max(0.05, min(tFar.x, min(tFar.y, tFar.z)));
    if (teRoof.x > 0.0 && teRoof.y > 0.0) {
      float dPos = localDir.y + teRoof.y * localDir.z;
      if (dPos > 1e-4) {
        float tR = (teRoof.x - (p.y + teRoof.y * p.z)) / dPos;
        if (tR > 0.05) tHit = min(tHit, tR);
      }
      float dNeg = localDir.y - teRoof.y * localDir.z;
      if (dNeg > 1e-4) {
        float tR = (teRoof.x - (p.y - teRoof.y * p.z)) / dNeg;
        if (tR > 0.05) tHit = min(tHit, tR);
      }
    }
    vec3 hit = p + localDir * tHit;
    return normalize(hit - teReflOrigin);
  }
`;
