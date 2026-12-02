import * as T from 'three';
import {resolveTransport, loadRegion} from './region.js';
import {loadReflections} from './reflections.js';
import {createContactCapture} from './contact.js';
import {createMaterialBinding} from './materials.js';
import {createAssetStore} from './assets.js';
import {createProbeCache} from './probe-cache.js';

function makeBuildingSpace(id, def, placement) {
  const group = new T.Group();
  group.name = id;
  group.position.fromArray(placement.at);
  group.rotation.y = placement.yaw ?? 0;
  const scale = placement.scale ?? 1;
  group.scale.setScalar(scale);
  group.updateMatrixWorld(true);
  const localFromWorld = group.matrixWorld.clone().invert();
  const point = p => new T.Vector3().fromArray(p).applyMatrix4(group.matrixWorld);
  return {group, def, scale, point, localFromWorld};
}

export function createBuildingManager({scene, renderer, env, shadowSystem, budget = {}}) {
  const cache = createProbeCache(budget);
  const buildings = [];
  const byId = new Map();
  let sharedStore = null;
  let sharedAssetHashes = null;
  let currentMode = 'beauty';

  async function mountBuilding(spec) {
    if (byId.has(spec.id)) throw new Error('Duplicate building id: ' + spec.id);
    const def = await cache.fetchJSON('/worlds/' + spec.world + '.json');
    const layout = await resolveTransport(def, spec.variant ?? null, cache);
    const placement = {
      at: spec.at ?? layout.transform.at,
      yaw: spec.yaw ?? layout.transform.yaw ?? 0,
      scale: spec.scale ?? layout.transform.scale ?? 1,
    };
    const space = makeBuildingSpace(spec.id, layout.def, placement);
    scene.add(space.group);

    const [region, reflections] = await Promise.all([
      loadRegion(layout, space.localFromWorld, space.group.matrixWorld, env, cache),
      loadReflections(layout, renderer, env, cache),
    ]);
    const contact = createContactCapture(renderer, space);
    const binding = createMaterialBinding(env, region, contact, shadowSystem, reflections);

    if (!sharedStore) {
      sharedAssetHashes = region.metadata.assetsSHA256;
      sharedStore = await createAssetStore(binding, sharedAssetHashes);
    }

    // Filter out shared terrain if requested (town world uses one shared coastal terrain instead of 20 overlapping ones).
    const skipTerrain = Boolean(spec.skipTerrain);
    const skipOutdoorProps = Boolean(spec.skipOutdoorProps);
    const filteredInstances = layout.def.instances.filter(inst => {
      if (skipTerrain && inst.purpose === 'terrain') return false;
      if (skipOutdoorProps && !['architecture', 'canopy'].includes(inst.purpose) &&
          !['counter', 'pendant-0', 'pendant-1'].includes(inst.id) &&
          inst.asset === 'shared_cove_grass') return false;
      return true;
    });

    const models = await Promise.all(filteredInstances.map(inst => sharedStore.instantiate(inst, binding)));
    models.forEach((model, i) => {
      space.group.add(model);
      if (!layout.fixed.includes(filteredInstances[i])) contact.register(model);
    });

    const fixtureGroup = env.mountFixtureGroup(spec.id, layout.def.fixtures, space.point, space.scale);

    // Compute world-space bounding center & radius for frustum/distance scheduling.
    const r = layout.def.region;
    const localCenter = new T.Vector3(
      (r.min[0] + r.max[0]) * 0.5,
      (r.min[1] + r.max[1]) * 0.5,
      (r.min[2] + r.max[2]) * 0.5
    );
    const halfExt = new T.Vector3(
      (r.max[0] - r.min[0]) * 0.5,
      (r.max[1] - r.min[1]) * 0.5,
      (r.max[2] - r.min[2]) * 0.5
    );
    const worldRadius = halfExt.length() * space.scale + 2.5;
    const tmpLocal = new T.Vector3();

    const estimatedGpuBytes = region.bytes + reflections.vramBytes + contact.vramBytes;
    let isHydrated = true;

    const record = {
      id: spec.id,
      worldId: spec.world,
      variant: spec.variant ?? 'default',
      placement,
      space,
      layout,
      region,
      reflections,
      contact,
      binding,
      fixtureGroup,
      worldRadius,
      estimatedGpuBytes,
      get isHydrated() { return isHydrated; },
      get gpuVramBytes() {
        return region.gpuVramBytes + reflections.gpuVramBytes + contact.gpuVramBytes;
      },
      getWorldCenter(out) {
        return out.copy(localCenter).applyMatrix4(space.group.matrixWorld);
      },
      containsWorldPoint(worldPos) {
        tmpLocal.copy(worldPos).applyMatrix4(space.localFromWorld);
        return tmpLocal.x >= r.min[0] - 0.6 && tmpLocal.x <= r.max[0] + 0.6 &&
               tmpLocal.y >= r.min[1] - 0.5 && tmpLocal.y <= r.max[1] + 1.0 &&
               tmpLocal.z >= r.min[2] - 0.6 && tmpLocal.z <= r.max[2] + 1.5;
      },
      syncLightingState() {
        const weatherId = env.state.id;
        const lv = fixtureGroup.level();
        region.select(weatherId, lv);
        reflections.select(weatherId, lv);
        binding.refresh(lv);
      },
      setFixtures(enabled) {
        fixtureGroup.setEnabled(enabled);
        record.syncLightingState();
      },
      evict() {
        if (!isHydrated) return;
        isHydrated = false;
        region.evict();
        reflections.evict();
        contact.evict();
        fixtureGroup.setActive(false);
        binding.refresh(0);
      },
      hydrate() {
        if (isHydrated) return;
        isHydrated = true;
        region.hydrate();
        reflections.hydrate();
        contact.hydrate();
        fixtureGroup.setActive(true);
        record.syncLightingState();
        binding.inspect(currentMode, true);
      },
      dispose() {
        record.evict();
        region.dispose();
        reflections.dispose();
        contact.dispose();
        fixtureGroup.dispose();
        for (const mat of binding.materials) mat.dispose();
        scene.remove(space.group);
      },
    };

    record.syncLightingState();
    if (currentMode !== 'beauty') binding.inspect(currentMode, true);
    buildings.push(record);
    byId.set(spec.id, record);
    return record;
  }

  function removeBuilding(id) {
    const rec = byId.get(id);
    if (!rec) return false;
    rec.dispose();
    byId.delete(id);
    const idx = buildings.indexOf(rec);
    if (idx >= 0) buildings.splice(idx, 1);
    return true;
  }

  function setWeather(id) {
    env.select(id);
    for (const b of buildings) b.syncLightingState();
  }

  function setBuildingFixtures(id, enabled) {
    const b = byId.get(id);
    if (!b) throw new Error('Unknown building id: ' + id);
    b.setFixtures(enabled);
  }

  function setAllFixtures(enabled) {
    env.setFixtures(enabled);
    for (const b of buildings) b.syncLightingState();
  }

  function inspect(mode) {
    currentMode = mode;
    for (const b of buildings) b.binding.inspect(mode, true);
    env.refresh();
  }

  function update(camera, dtTime = 0) {
    const sched = cache.scheduleBuildings(buildings, camera, renderer);
    for (const b of buildings) {
      if (b.isHydrated) b.contact.update();
    }
    if (sharedStore && dtTime !== null) sharedStore.sway(env.state.time, env.state.wind);
    return sched;
  }

  function disposeAll() {
    for (const b of [...buildings]) removeBuilding(b.id);
    cache.clearRawCache();
  }

  return {
    cache,
    buildings,
    get(id) { return byId.get(id); },
    get store() { return sharedStore; },
    mountBuilding,
    removeBuilding,
    setWeather,
    setBuildingFixtures,
    setAllFixtures,
    inspect,
    update,
    disposeAll,
    stats() { return cache.stats(); },
  };
}
