import * as T from 'three';

export function createProbeCache(options = {}) {
  const budget = {
    maxActiveBuildings: options.maxActiveBuildings ?? 4,
    maxGpuVramBytes: options.maxGpuVramBytes ?? 16 * 1024 * 1024,
    maxRawCacheBytes: options.maxRawCacheBytes ?? 32 * 1024 * 1024,
  };

  // LRU cache of fetched binary & JSON packs so repeated buildings share raw buffers.
  const rawEntries = new Map(); // key -> {promise, bytes, lastUsed, refs}
  let rawCacheBytes = 0;
  let rawFetches = 0;
  let rawEvictions = 0;

  let hydrateOps = 0;
  let evictOps = 0;
  let lastSchedule = {
    totalBuildings: 0,
    visibleBuildings: 0,
    activeBuildings: 0,
    evictedBuildings: 0,
    gpuVramBytes: 0,
    activeIds: [],
    evictedIds: [],
  };

  const frustum = new T.Frustum();
  const projScreen = new T.Matrix4();
  const camPos = new T.Vector3();
  const bCentre = new T.Vector3();
  const bSphere = new T.Sphere();

  function touchRaw(key) {
    const entry = rawEntries.get(key);
    if (!entry) return;
    entry.lastUsed = performance.now();
    rawEntries.delete(key);
    rawEntries.set(key, entry);
  }

  function evictRawIfNeeded() {
    for (const [key, entry] of rawEntries) {
      if (rawCacheBytes <= budget.maxRawCacheBytes) break;
      if (entry.refs > 0) continue;
      rawEntries.delete(key);
      rawCacheBytes -= entry.bytes;
      rawEvictions++;
    }
  }

  async function fetchBinary(url) {
    const existing = rawEntries.get(url);
    if (existing) {
      existing.refs++;
      touchRaw(url);
      return existing.promise;
    }
    rawFetches++;
    const entry = {promise: null, bytes: 0, lastUsed: performance.now(), refs: 1};
    entry.promise = fetch(url).then(async r => {
      if (!r.ok) throw new Error('Pack unavailable: ' + url);
      const buf = await r.arrayBuffer();
      entry.bytes = buf.byteLength;
      rawCacheBytes += buf.byteLength;
      evictRawIfNeeded();
      return buf;
    });
    rawEntries.set(url, entry);
    return entry.promise;
  }

  async function fetchJSON(url) {
    const existing = rawEntries.get(url);
    if (existing) {
      existing.refs++;
      touchRaw(url);
      return existing.promise;
    }
    rawFetches++;
    const entry = {promise: null, bytes: 0, lastUsed: performance.now(), refs: 1};
    entry.promise = fetch(url).then(async r => {
      if (!r.ok) throw new Error('Metadata unavailable: ' + url);
      const text = await r.text();
      entry.bytes = text.length;
      rawCacheBytes += text.length;
      evictRawIfNeeded();
      return JSON.parse(text);
    });
    rawEntries.set(url, entry);
    return entry.promise;
  }

  function releaseRaw(url) {
    const entry = rawEntries.get(url);
    if (!entry) return;
    entry.refs = Math.max(0, entry.refs - 1);
    evictRawIfNeeded();
  }

  function clearRawCache() {
    for (const [key, entry] of [...rawEntries]) {
      if (entry.refs === 0) {
        rawEntries.delete(key);
        rawCacheBytes -= entry.bytes;
        rawEvictions++;
      }
    }
  }

  function setBudget(next) {
    if (next.maxActiveBuildings !== undefined) budget.maxActiveBuildings = Math.max(0, next.maxActiveBuildings);
    if (next.maxGpuVramBytes !== undefined) budget.maxGpuVramBytes = Math.max(0, next.maxGpuVramBytes);
    if (next.maxRawCacheBytes !== undefined) {
      budget.maxRawCacheBytes = Math.max(0, next.maxRawCacheBytes);
      evictRawIfNeeded();
    }
  }

  function scheduleBuildings(buildings, camera, renderer) {
    if (camera) {
      camera.updateMatrixWorld();
      projScreen.multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse);
      frustum.setFromProjectionMatrix(projScreen);
      camera.getWorldPosition(camPos);
    }

    let visibleCount = 0;
    const scored = buildings.map((b, idx) => {
      b.getWorldCenter(bCentre);
      const radius = b.worldRadius;
      bSphere.set(bCentre, radius);
      const dist = camera ? bCentre.distanceTo(camPos) : idx;
      const inside = camera ? b.containsWorldPoint(camPos) : false;
      const inFrustum = !camera || inside || frustum.intersectsSphere(bSphere);
      if (inFrustum) visibleCount++;
      const hysteresis = b.isHydrated ? 1.2 : 1.0;
      const score = inside
        ? 1e6 + hysteresis
        : ((inFrustum ? 10.0 : 0.25) / (1 + dist * dist * 0.02)) * hysteresis;
      return {building: b, score, idx, dist, inside, inFrustum};
    });
    scored.sort((a, b) => (b.score - a.score) || (a.idx - b.idx));

    const keep = new Set();
    let vram = 0;
    for (const item of scored) {
      if (keep.size >= budget.maxActiveBuildings) break;
      const est = item.building.estimatedGpuBytes;
      if (keep.size > 0 && vram + est > budget.maxGpuVramBytes) continue;
      keep.add(item.building);
      vram += est;
    }

    let changed = false;
    // Evict first to free GPU VRAM before hydrating newly active buildings.
    for (const item of scored) {
      const b = item.building;
      if (!keep.has(b) && b.isHydrated) {
        b.evict();
        evictOps++;
        changed = true;
      }
    }
    for (const item of scored) {
      const b = item.building;
      if (keep.has(b) && !b.isHydrated) {
        b.hydrate();
        hydrateOps++;
        changed = true;
      }
    }
    if (changed && renderer?.shadowMap) renderer.shadowMap.needsUpdate = true;

    let actualVram = 0;
    const activeIds = [];
    const evictedIds = [];
    for (const b of buildings) {
      if (b.isHydrated) {
        activeIds.push(b.id);
        actualVram += b.gpuVramBytes;
      } else {
        evictedIds.push(b.id);
      }
    }
    lastSchedule = {
      totalBuildings: buildings.length,
      visibleBuildings: visibleCount,
      activeBuildings: activeIds.length,
      evictedBuildings: evictedIds.length,
      gpuVramBytes: actualVram,
      activeIds,
      evictedIds,
    };
    return lastSchedule;
  }

  function stats() {
    return {
      budget: {...budget},
      ...lastSchedule,
      rawCacheBytes,
      rawCacheEntries: rawEntries.size,
      rawFetches,
      rawEvictions,
      hydrateOps,
      evictOps,
    };
  }

  return {
    fetchBinary,
    fetchJSON,
    releaseRaw,
    clearRawCache,
    setBudget,
    scheduleBuildings,
    stats,
  };
}
