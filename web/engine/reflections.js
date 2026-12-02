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

export function defaultReflectionSpec(def, roof = null, zones = null) {
  const floorY = def.metrics?.floorHeight ?? 0;
  if (zones && zones.length > 0) {
    const probes = zones.map((z, idx) => {
      const insetX = Math.min(0.06, (z.max[0] - z.min[0]) * 0.05);
      const insetZ = Math.min(0.06, (z.max[2] - z.min[2]) * 0.05);
      const ceilY = roof && roof[0] > z.max[1] ? roof[0] : z.max[1];
      return {
        id: z.id ?? ('zone-' + idx),
        probe: z.probe ?? [(z.min[0] + z.max[0]) * 0.5, floorY + 1.5, (z.min[2] + z.max[2]) * 0.5],
        boxMin: [z.min[0] + insetX, floorY, z.min[2] + insetZ],
        boxMax: [z.max[0] - insetX, ceilY, z.max[2] - insetZ],
      };
    });
    return {resolution: [256, 128], probes};
  }
  const r = def.region;
  const insetX = Math.min(0.06, (r.max[0] - r.min[0]) * 0.05);
  const insetZ = Math.min(0.06, (r.max[2] - r.min[2]) * 0.05);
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
    teReflMap1: {value: dummy},
    teReflOrigin: {value: new T.Vector3()},
    teReflBoxMin: {value: new T.Vector3()},
    teReflBoxMax: {value: new T.Vector3()},
    teReflMaxMip: {value: 4},
    teReflTexel: {value: new T.Vector2(1, 1)},
    teReflOn: {value: 0},
  };
  return {
    available: false,
    zoneCount: 0,
    hydrated: false,
    uniforms,
    bytes: 0,
    vramBytes: 0,
    gpuVramBytes: 0,
    lastComposeMs: 0,
    lastPmremMs: 0,
    select() {},
    evict() {},
    hydrate() {},
    dispose() { dummy.dispose(); },
  };
}

export function createReflectionPack({buffer, resolution, probe, boxMin, boxMax, probes = null, renderer, environment, metadata = null, onDispose = null}) {
  const [width, height] = resolution;
  const texels = width * height;
  const stride = texels * 4;
  const zoneSpecs = probes && probes.length > 0 ? probes : [{id: 'main', probe, boxMin, boxMax}];
  const zoneCount = zoneSpecs.length;
  if (zoneCount < 1 || zoneCount > 2) {
    throw new Error('Unsupported reflection zone count (1..2 supported): ' + zoneCount);
  }
  const zoneStride = COMPONENTS.length * stride;
  const expectedBytes = zoneCount * zoneStride * 2;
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

  const dummy = new T.DataTexture(new Uint8Array([0, 0, 0, 255]), 1, 1);
  dummy.needsUpdate = true;

  const cubeSize = Math.pow(2, Math.floor(Math.log2(width / 4)));
  const maxMip = Math.floor(Math.log2(cubeSize));

  let composedData = null;
  let composedTexture = null;
  let pmrem = null;
  let pmremTargets = [];
  const pmremCache = new Map();
  let hydrated = false;
  let savedReflOn = 1;
  let lastState = {skyIndex: 0, sunRGB: [0, 0, 0], fixtureLevel: 0, skyOn: 1};
  let lastKey = '';
  let lastComposeMs = 0;
  let lastPmremMs = 0;
  let pmremRes = [0, 0];

  const uniforms = {
    teReflMap: {value: dummy},
    teReflMap1: {value: dummy},
    teReflOrigin: {value: new T.Vector3().fromArray(zoneSpecs[0].probe)},
    teReflBoxMin: {value: new T.Vector3().fromArray(zoneSpecs[0].boxMin)},
    teReflBoxMax: {value: new T.Vector3().fromArray(zoneSpecs[0].boxMax)},
    teReflMaxMip: {value: maxMip},
    teReflTexel: {value: new T.Vector2(1, 1)},
    teReflOn: {value: 1},
  };
  if (zoneCount > 1) {
    uniforms.teReflZoneOrigin = {value: zoneSpecs.map(z => new T.Vector3().fromArray(z.probe))};
    uniforms.teReflZoneBoxMin = {value: zoneSpecs.map(z => new T.Vector3().fromArray(z.boxMin))};
    uniforms.teReflZoneBoxMax = {value: zoneSpecs.map(z => new T.Vector3().fromArray(z.boxMax))};
  }

  function ensureResources() {
    if (hydrated) return;
    composedData = new Float32Array(stride);
    for (let p = 3; p < stride; p += 4) composedData[p] = 1.0;
    composedTexture = new T.DataTexture(composedData, width, height, T.RGBAFormat, T.FloatType);
    composedTexture.colorSpace = T.LinearSRGBColorSpace;
    composedTexture.mapping = T.EquirectangularReflectionMapping;
    composedTexture.minFilter = composedTexture.magFilter = T.LinearFilter;
    composedTexture.wrapS = T.RepeatWrapping;
    composedTexture.wrapT = T.ClampToEdgeWrapping;
    composedTexture.flipY = false;
    pmrem = new T.PMREMGenerator(renderer);
    pmrem.compileEquirectangularShader();
    pmremTargets = new Array(zoneCount).fill(null);
    hydrated = true;
    lastKey = '';
  }

  function compose(skyIndex, sunRGB, fixtureLevel, skyOn = 1) {
    lastState = {skyIndex, sunRGB: [...sunRGB], fixtureLevel, skyOn};
    if (!hydrated) return;
    const key = [skyIndex, skyOn, sunRGB[0], sunRGB[1], sunRGB[2], fixtureLevel].join('|');
    if (key === lastKey && pmremTargets[0]) return;
    lastKey = key;

    // Fast path: reuse cached PMREM targets for previously composed (weather, fixtureLevel) states (0 ms switch!)
    const cached = pmremCache.get(key);
    if (cached) {
      pmremTargets = cached;
      lastComposeMs = 0;
      lastPmremMs = 0;
      uniforms.teReflMap.value = pmremTargets[0].texture;
      uniforms.teReflMap1.value = zoneCount > 1 ? pmremTargets[1].texture : pmremTargets[0].texture;
      uniforms.teReflTexel.value.set(1 / pmremTargets[0].width, 1 / pmremTargets[0].height);
      pmremRes = [pmremTargets[0].width, pmremTargets[0].height];
      return;
    }

    const sr = sunRGB[0], sg = sunRGB[1], sb = sunRGB[2];
    const hasSun = sr > 0 || sg > 0 || sb > 0;
    const hasFix = fixtureLevel > 0;
    const hasSky = skyOn > 0;

    // Cap cache at 6 states per building to keep VRAM strictly bounded
    if (pmremCache.size >= 6) {
      const oldestKey = pmremCache.keys().next().value;
      const oldest = pmremCache.get(oldestKey);
      pmremCache.delete(oldestKey);
      if (oldest) for (const rt of oldest) rt?.dispose();
    }

    const nextTargets = new Array(zoneCount).fill(null);
    let totalCompose = 0;
    let totalPmrem = 0;
    for (let z = 0; z < zoneCount; z++) {
      const zBase = z * zoneStride;
      const skyOff = zBase + skyIndex * stride;
      const sunOff = zBase + 3 * stride;
      const fixOff = zBase + 4 * stride;

      const t0 = performance.now();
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
      totalCompose += performance.now() - t0;

      const t1 = performance.now();
      nextTargets[z] = pmrem.fromEquirectangular(composedTexture);
      totalPmrem += performance.now() - t1;
    }
    pmremCache.set(key, nextTargets);
    pmremTargets = nextTargets;
    lastComposeMs = totalCompose;
    lastPmremMs = totalPmrem;

    uniforms.teReflMap.value = pmremTargets[0].texture;
    uniforms.teReflMap1.value = zoneCount > 1 ? pmremTargets[1].texture : pmremTargets[0].texture;
    uniforms.teReflTexel.value.set(1 / pmremTargets[0].width, 1 / pmremTargets[0].height);
    pmremRes = [pmremTargets[0].width, pmremTargets[0].height];
  }

  function select(id, fixtureOverride = null) {
    if (!Object.hasOwn(environment.config.modes, id)) throw new Error('No reflection state for ' + id);
    const mode = environment.config.modes[id];
    const fix = fixtureOverride !== null ? fixtureOverride : environment.fixtureLevel();
    compose(COMPONENTS.indexOf(id), mode.sunNormal, fix, 1);
  }

  function evict() {
    if (!hydrated) return;
    hydrated = false;
    savedReflOn = uniforms.teReflOn.value;
    uniforms.teReflMap.value = dummy;
    uniforms.teReflMap1.value = dummy;
    uniforms.teReflOn.value = 0;
    for (const arr of pmremCache.values()) for (const rt of arr) rt?.dispose();
    pmremCache.clear();
    pmremTargets = [];
    composedTexture?.dispose();
    composedTexture = null;
    composedData = null;
    pmrem?.dispose();
    pmrem = null;
    lastKey = '';
  }

  function hydrate() {
    if (hydrated) return;
    ensureResources();
    compose(lastState.skyIndex, lastState.sunRGB, lastState.fixtureLevel, lastState.skyOn);
    uniforms.teReflOn.value = savedReflOn;
  }

  function sampleRaw(localDir, zoneIdx = 0) {
    const z = Math.max(0, Math.min(zoneCount - 1, zoneIdx));
    const d = localDir.clone().normalize();
    const u = ((Math.atan2(d.z, d.x) / (Math.PI * 2) + 0.5) % 1 + 1) % 1;
    const v = Math.max(0, Math.min(1, Math.asin(Math.max(-1, Math.min(1, d.y))) / Math.PI + 0.5));
    const ix = Math.min(width - 1, Math.floor(u * width));
    const iy = Math.min(height - 1, Math.floor(v * height));
    const pOff = (iy * width + ix) * 4;
    const zBase = z * zoneStride;
    const skyOff = zBase + lastState.skyIndex * stride + pOff;
    const sunOff = zBase + 3 * stride + pOff;
    const fixOff = zBase + 4 * stride + pOff;
    const out = [0, 0, 0];
    for (let c = 0; c < 3; c++) {
      out[c] = HALF_TO_FLOAT[packed[skyOff + c]] * lastState.skyOn
             + HALF_TO_FLOAT[packed[sunOff + c]] * lastState.sunRGB[c]
             + HALF_TO_FLOAT[packed[fixOff + c]] * lastState.fixtureLevel;
    }
    return out;
  }

  ensureResources();
  if (environment?.state?.id) select(environment.state.id);
  else compose(0, [0, 0, 0], 0, 1);

  const estimatedPmremBytes = (pmremTargets[0] ? pmremTargets[0].width * pmremTargets[0].height * 8 : 688128) * zoneCount;
  const stagingVramBytes = width * height * 16;

  return {
    available: true,
    zoneCount,
    uniforms,
    bytes: buffer.byteLength,
    vramBytes: estimatedPmremBytes + stagingVramBytes,
    get gpuVramBytes() { return hydrated ? estimatedPmremBytes + stagingVramBytes : 0; },
    get hydrated() { return hydrated; },
    get pmremResolution() { return pmremRes; },
    resolution,
    metadata,
    get lastComposeMs() { return lastComposeMs; },
    get lastPmremMs() { return lastPmremMs; },
    compose,
    select,
    evict,
    hydrate,
    sampleRaw,
    dispose() {
      evict();
      dummy.dispose();
      onDispose?.();
    },
  };
}

export async function loadReflections(layout, renderer, environment, cache = null) {
  const metaURL = layoutURL + layout.file + '-refl.json';
  const meta = cache ? await cache.fetchJSON(metaURL) : await (async () => {
    const response = await fetch(metaURL);
    if (!response.ok) throw new Error('Local reflection bake index unavailable: ' + layout.file);
    return response.json();
  })();
  const spec = layout.reflection ?? defaultReflectionSpec(layout.def, layout.roof, layout.zones);
  const isMulti = Boolean(spec.probes);
  const expected = {
    resolution: spec.resolution,
    ...(isMulti ? {probes: spec.probes} : {probe: spec.probe, boxMin: spec.boxMin, boxMax: spec.boxMax}),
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
  const expectedVersion = isMulti ? 2 : 1;
  if (meta.version !== expectedVersion || meta.encoding !== ENCODING) {
    throw new Error('Unsupported local reflection pack');
  }
  const binURL = layoutURL + meta.file;
  const buffer = cache ? await cache.fetchBinary(binURL) : await (async () => {
    const binary = await fetch(binURL);
    if (!binary.ok) throw new Error('Local reflection texture unavailable: ' + meta.file);
    return binary.arrayBuffer();
  })();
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
    probes: meta.probes ?? null,
    renderer,
    environment,
    metadata: meta,
    onDispose() {
      cache?.releaseRaw(metaURL);
      cache?.releaseRaw(binURL);
    },
  });
}

export const reflectionGLSL = `
  uniform sampler2D teReflMap;
  uniform sampler2D teReflMap1;
  uniform vec3 teReflOrigin, teReflBoxMin, teReflBoxMax;
  uniform float teReflMaxMip, teReflOn;
  uniform vec2 teReflTexel;
  #ifdef TE_ZONES
    uniform vec3 teReflZoneOrigin[TE_ZONES], teReflZoneBoxMin[TE_ZONES], teReflZoneBoxMax[TE_ZONES];
  #endif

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

  vec3 teReflBilinearMap(sampler2D reflTex, vec3 d, float mipInt) {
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
    return texture2D(reflTex, uv).rgb;
  }

  float teReflRoughnessToMip(float r) {
    if (r >= 0.8) return (1.0 - r) * 5.0 - 2.0;
    if (r >= 0.4) return (0.8 - r) * 7.5 - 1.0;
    if (r >= 0.305) return (0.4 - r) * 10.5263158 + 2.0;
    if (r >= 0.21) return (0.305 - r) * 10.5263158 + 3.0;
    return -2.0 * log2(max(1.16 * r, 1e-4));
  }

  vec3 teSampleReflMap(sampler2D reflTex, vec3 localDir, float roughness) {
    float mip = clamp(teReflRoughnessToMip(roughness), -2.0, teReflMaxMip);
    float mipF = fract(mip);
    float mipInt = floor(mip);
    vec3 c0 = teReflBilinearMap(reflTex, localDir, mipInt);
    if (mipF == 0.0) return c0;
    vec3 c1 = teReflBilinearMap(reflTex, localDir, mipInt + 1.0);
    return mix(c0, c1, mipF);
  }

  vec3 teSampleLocalRefl(vec3 localDir, float roughness) {
    return teSampleReflMap(teReflMap, localDir, roughness);
  }

  vec3 teBoxProjectBounds(vec3 localPos, vec3 localDir, vec3 bMin, vec3 bMax, vec3 origin) {
    vec3 p = clamp(localPos, bMin + vec3(0.01), bMax - vec3(0.01));
    vec3 safeDir = mix(vec3(-1.0), vec3(1.0), step(vec3(0.0), localDir)) * max(abs(localDir), vec3(1e-4));
    vec3 tMin = (bMin - p) / safeDir;
    vec3 tMax = (bMax - p) / safeDir;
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
    return normalize(hit - origin);
  }

  vec3 teBoxProject(vec3 localPos, vec3 localDir) {
    return teBoxProjectBounds(localPos, localDir, teReflBoxMin, teReflBoxMax, teReflOrigin);
  }

  vec3 teSampleLocalReflAt(vec3 localPos, vec3 localDir, float roughness) {
    #ifdef TE_ZONES
      if (teInJoinAt(localPos)) {
        int z0 = int(teJoinZones.x);
        int z1 = int(teJoinZones.y);
        vec3 d0 = teBoxProjectBounds(localPos, localDir, teReflZoneBoxMin[z0], teReflZoneBoxMax[z0], teReflZoneOrigin[z0]);
        vec3 d1 = teBoxProjectBounds(localPos, localDir, teReflZoneBoxMin[z1], teReflZoneBoxMax[z1], teReflZoneOrigin[z1]);
        vec3 c0 = z0 == 0 ? teSampleReflMap(teReflMap, d0, roughness) : teSampleReflMap(teReflMap1, d0, roughness);
        vec3 c1 = z1 == 0 ? teSampleReflMap(teReflMap, d1, roughness) : teSampleReflMap(teReflMap1, d1, roughness);
        return mix(c0, c1, teJoinBlendAt(localPos));
      }
      int z = teNearestZoneAt(localPos);
      vec3 dz = teBoxProjectBounds(localPos, localDir, teReflZoneBoxMin[z], teReflZoneBoxMax[z], teReflZoneOrigin[z]);
      return z == 0 ? teSampleReflMap(teReflMap, dz, roughness) : teSampleReflMap(teReflMap1, dz, roughness);
    #else
      return teSampleLocalRefl(teBoxProject(localPos, localDir), roughness);
    #endif
  }
`;
