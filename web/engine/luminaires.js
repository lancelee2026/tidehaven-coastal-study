/**
 * Portable Declarative Luminaire Runtime & Room-Aware Dynamic Local Indirect Bounce.
 *
 * Drives all 5 formal luminaire types (pendant, table lamp, floor lamp, flashlight, candlestick)
 * from a single engine-agnostic JSON contract (/assets/rc2/luminaires.json).
 * - Model transforms automatically propagate to lights, emitters, and local bounce VPLs.
 * - Single enabled/intensity state drives both emissive/shade meshes and real illumination (no double-counting).
 * - Dynamic indirect bounce is room-zone bounded & wall-occluded (zero leak through sealed walls,
 *   zero offline rebake, zero residual when moved/toggled/removed).
 */
import * as T from 'three';

export const MAX_DYNAMIC_BOUNCE = 6;
const STORAGE_KEY_PREFIX = 'tidehaven-rc2-luminaires-v1:';

export const dynamicBounceGLSL = `
  uniform vec4 teDynBouncePos[${MAX_DYNAMIC_BOUNCE}];
  uniform vec4 teDynBounceColor[${MAX_DYNAMIC_BOUNCE}];
  uniform vec4 teDynBounceDir[${MAX_DYNAMIC_BOUNCE}];
  uniform float teDynBounceCount;

  vec3 teEvalDynamicBounce(vec3 roomPos, vec3 localNormal, float regionW) {
    int count = int(teDynBounceCount + 0.5);
    if (count <= 0) return vec3(0.0);
    int fragZone = -1;
    if (regionW > 0.05) {
      #ifdef TE_ZONES
        fragZone = teNearestZoneAt(roomPos);
      #else
        fragZone = 0;
      #endif
    }
    vec3 total = vec3(0.0);
    for (int i = 0; i < ${MAX_DYNAMIC_BOUNCE}; i++) {
      if (i >= count) break;
      vec4 bp = teDynBouncePos[i];
      float radius = bp.w;
      if (radius <= 0.001) continue;
      vec4 bc = teDynBounceColor[i];
      int lightZone = int(floor(bc.w + 0.5));
      float zoneWeight = 0.0;
      if (lightZone < 0) {
        // Outdoor dynamic luminaire: illuminates exterior + soft spill through front portal only
        if (regionW < 0.99) {
          zoneWeight = 1.0 - regionW;
        }
        // Soft spill just inside open exterior front portal
        float portalD = length(vec2(roomPos.x - tePortal.x, roomPos.z - teRegionMax.z));
        zoneWeight = max(zoneWeight, regionW * smoothstep(2.2, 0.25, portalD) * 0.65);
      } else {
        // Indoor luminaire in room lightZone: strict wall isolation!
        if (fragZone == lightZone) {
          zoneWeight = 1.0;
        } else if (fragZone >= 0) {
          #ifdef TE_ZONES
            if (teJoinFade > 0.5) {
              vec3 joinMid = 0.5 * (teJoinMin + teJoinMax);
              float dDoor = length(roomPos - joinMid) + length(bp.xyz - joinMid);
              zoneWeight = smoothstep(radius * 1.15, 0.6, dDoor) * 0.52;
            }
          #endif
        } else {
          // Exterior surface near front portal can receive warm indoor doorway spill
          float portalD = length(vec2(roomPos.x - tePortal.x, roomPos.z - teRegionMax.z));
          float lightPortalD = length(vec2(bp.x - tePortal.x, bp.z - teRegionMax.z));
          zoneWeight = smoothstep(2.8, 0.3, portalD) * smoothstep(3.6, 0.5, lightPortalD) * 0.45;
        }
      }
      if (zoneWeight <= 0.001) continue;

      vec3 toFrag = roomPos - bp.xyz;
      float dist = length(toFrag);
      if (dist >= radius) continue;
      vec3 dirToFrag = toFrag / max(dist, 0.001);
      float edgeFade = 1.0 - dist / radius;
      float att = (edgeFade * edgeFade) / (0.42 + dist * dist * 0.52);

      // Directional surface-to-surface indirect response (wrapped diffuse + ceiling/floor bounce bias)
      vec4 bd = teDynBounceDir[i];
      float facing = 0.32 + 0.68 * max(0.0, dot(localNormal, -dirToFrag));
      float upBias = bd.w;
      // Upward light hits ceiling -> bounces down onto upward normals; downward pool bounces up onto walls/ceiling
      float verticalBounce = mix(
        0.55 + 0.45 * max(0.0, -localNormal.y),
        0.48 + 0.52 * max(0.0, localNormal.y),
        upBias
      );
      float hemi = mix(facing, verticalBounce, 0.38);
      total += bc.rgb * (att * hemi * zoneWeight);
    }
    return total;
  }
`;

export function createDynamicBounceUniforms() {
  return {
    teDynBouncePos: {value: Array.from({length: MAX_DYNAMIC_BOUNCE}, () => new T.Vector4(0, 0, 0, 0))},
    teDynBounceColor: {value: Array.from({length: MAX_DYNAMIC_BOUNCE}, () => new T.Vector4(0, 0, 0, -1))},
    teDynBounceDir: {value: Array.from({length: MAX_DYNAMIC_BOUNCE}, () => new T.Vector4(0, -1, 0, 0.5))},
    teDynBounceCount: {value: 0},
  };
}

let cachedContract = null;
export async function loadLuminaireContract(url = '/assets/rc2/luminaires.json') {
  if (cachedContract) return cachedContract;
  const r = await fetch(url);
  if (!r.ok) throw new Error('Luminaire contract unavailable: ' + url);
  cachedContract = await r.json();
  return cachedContract;
}

/**
 * Compute analytic ray hit distance inside an axis-aligned box [bMin, bMax] for flashlight VPL bounce.
 */
function rayBoxHitDistance(origin, dir, bMin, bMax, maxDist) {
  let tMax = maxDist;
  for (let a = 0; a < 3; a++) {
    const d = dir.getComponent(a);
    const o = origin.getComponent(a);
    if (Math.abs(d) < 1e-5) continue;
    const bound = d > 0 ? bMax[a] : bMin[a];
    const t = (bound - o) / d;
    if (t > 0.08 && t < tMax) tMax = t;
  }
  return tMax;
}

function classifyLocalZone(localPos, regionMeta) {
  const r = regionMeta.region;
  const inside =
    localPos.x >= r.min[0] && localPos.x <= r.max[0] &&
    localPos.y >= r.min[1] && localPos.y <= r.max[1] &&
    localPos.z >= r.min[2] && localPos.z <= r.max[2];
  if (!inside) return -1;
  const zones = regionMeta.zones;
  if (!zones || !zones.length) return 0;
  for (let i = 0; i < zones.length; i++) {
    const z = zones[i];
    if (
      localPos.x >= z.min[0] && localPos.x <= z.max[0] &&
      localPos.y >= z.min[1] && localPos.y <= z.max[1] &&
      localPos.z >= z.min[2] && localPos.z <= z.max[2]
    ) return i;
  }
  return 0;
}

/**
 * Create a building-agnostic dynamic luminaire manager.
 * Works identically in single-building (Lab, Cafe, Grocery) and multi-building (Town / Coexist) worlds.
 * `getTargets()` returns array of `{id, space, region, binding, bounceUniforms}`.
 */
export function createLuminaireManager({scene, renderer, env, store, getTargets, storageScope = 'default'}) {
  const items = [];
  const byId = new Map();
  let contract = null;
  let seq = 0;
  const tmpWorldPos = new T.Vector3();
  const tmpWorldDir = new T.Vector3();
  const tmpQuat = new T.Quaternion();
  const tmpLocalPos = new T.Vector3();
  const tmpLocalDir = new T.Vector3();
  const tmpCamPos = new T.Vector3();
  const tmpColor = new T.Color();

  async function init() {
    contract = await loadLuminaireContract();
    return contract;
  }

  function findTarget(buildingId) {
    const targets = getTargets();
    if (buildingId) {
      const exact = targets.find(t => t.id === buildingId);
      if (exact) return exact;
    }
    return targets[0];
  }

  function resolveContainingTarget(worldPos) {
    const targets = getTargets();
    for (const t of targets) {
      tmpLocalPos.copy(worldPos).applyMatrix4(t.space.localFromWorld);
      const r = t.region.metadata.region;
      if (
        tmpLocalPos.x >= r.min[0] - 0.5 && tmpLocalPos.x <= r.max[0] + 0.5 &&
        tmpLocalPos.y >= r.min[1] - 0.5 && tmpLocalPos.y <= r.max[1] + 0.8 &&
        tmpLocalPos.z >= r.min[2] - 0.5 && tmpLocalPos.z <= r.max[2] + 1.5
      ) return t;
    }
    // Nearest building fallback
    let best = targets[0], bestDist = Infinity;
    for (const t of targets) {
      const c = t.space.point([0, 1.2, 0]);
      const d = c.distanceToSquared(worldPos);
      if (d < bestDist) { bestDist = d; best = t; }
    }
    return best;
  }

  async function spawn({id = null, assetId, buildingId = null, at = [0, 0, 0], yaw = 0, pitch = 0, enabled = true, intensityScale = 1.0, worldCoords = false}) {
    if (!contract) await init();
    const spec = contract.luminaires[assetId];
    if (!spec) throw new Error('Unknown luminaire in contract: ' + assetId);
    const uid = id ?? (`dyn-${assetId.replace('shared_coastal_', '')}-${++seq}`);
    if (byId.has(uid)) throw new Error('Duplicate luminaire id: ' + uid);

    const target = findTarget(buildingId);
    const model = await store.instantiate({id: uid, asset: assetId, at: [0, 0, 0], yaw: 0}, target.binding);
    model.userData.luminaireId = uid;
    model.userData.luminaireAssetId = assetId;

    // Place in world space directly so moving across buildings works seamlessly!
    const root = new T.Group();
    root.name = 'luminaire:' + uid;
    if (worldCoords) {
      root.position.fromArray(at);
    } else {
      root.position.copy(target.space.point(at));
    }
    root.rotation.order = 'YXZ';
    root.rotation.y = yaw + (worldCoords ? 0 : (target.space.group.rotation.y ?? 0));
    root.rotation.x = pitch;
    root.add(model);
    scene.add(root);

    // Collect emissive bulb meshes & translucent shade meshes from the instantiated GLB
    const emissiveMats = [];
    const shadeMats = [];
    const emitterHints = new Set(spec.emissiveMeshHints ?? []);
    const shadeHint = spec.shade?.shadeMeshHint ?? null;
    model.traverse(mesh => {
      if (!mesh.isMesh) return;
      const mat = mesh.material;
      // Avoid shadow self-occlusion from thin lamp shade/emitter around internal bulb!
      if (emitterHints.has(mesh.name) || mesh.userData.materialClass === 'emissive') {
        mesh.castShadow = false;
        mat.emissive = new T.Color(spec.color);
        emissiveMats.push(mat);
      } else if (shadeHint && mesh.name === shadeHint) {
        mesh.castShadow = false;
        mat.emissive = new T.Color(spec.shade.translucencyTint ?? spec.color);
        shadeMats.push(mat);
      }
    });

    // Build physical light rig matching declarative luminaire contract (NOT uniform bare spots!)
    const lightGroup = new T.Group();
    lightGroup.name = 'rig:' + uid;
    root.add(lightGroup);

    const anchor = new T.Vector3().fromArray(spec.localEmitterAnchor);
    const localDir = new T.Vector3().fromArray(spec.localDirection).normalize();
    let primaryLight = null;
    let fillLight = null;
    const shadowMapSize = spec.shadowPolicy?.mapSize ?? 1024;
    const wantsShadow = Boolean(spec.shadowPolicy?.castShadow);

    if (spec.lightType === 'candle-omni') {
      const pt = new T.PointLight(spec.color, 0, spec.beam.distance, 2);
      pt.name = uid + '/omni';
      pt.position.copy(anchor);
      pt.castShadow = wantsShadow;
      pt.userData.wantsShadow = wantsShadow;
      pt.userData.lightRadius = spec.physicalRadiusM;
      pt.userData.priority = spec.shadowPolicy?.priority ?? 0.7;
      pt.shadow.mapSize.set(shadowMapSize, shadowMapSize);
      pt.shadow.camera.near = 0.08;
      pt.shadow.camera.far = spec.beam.distance;
      pt.shadow.bias = -0.0012;
      pt.shadow.normalBias = 0.016;
      lightGroup.add(pt);
      primaryLight = pt;
    } else {
      const spot = new T.SpotLight(spec.color, 0, spec.beam.distance, spec.beam.angle, spec.beam.penumbra, 2);
      spot.name = uid + '/primary';
      spot.position.copy(anchor);
      const tgt = new T.Object3D();
      tgt.position.copy(anchor).add(localDir);
      lightGroup.add(spot, tgt);
      spot.target = tgt;
      spot.castShadow = wantsShadow;
      spot.userData.wantsShadow = wantsShadow;
      spot.userData.lightRadius = spec.physicalRadiusM;
      spot.userData.priority = spec.shadowPolicy?.priority ?? 1.0;
      spot.shadow.mapSize.set(shadowMapSize, shadowMapSize);
      spot.shadow.camera.near = spec.lightType === 'flashlight-beam' ? 0.08 : 0.14;
      spot.shadow.camera.far = spec.beam.distance;
      spot.shadow.bias = -0.0005;
      spot.shadow.normalBias = 0.015;
      primaryLight = spot;

      // Shaded lamps (table/floor/pendant) emit soft translucent/upward wrap through linen/opal shade
      if ((spec.beam.upwardFillRatio ?? 0) > 0.01) {
        const fill = new T.PointLight(spec.shade?.translucencyTint ?? spec.color, 0, spec.beam.distance * 0.65, 2);
        fill.name = uid + '/shade-fill';
        fill.position.copy(anchor).add(new T.Vector3(0, spec.lightType === 'shaded-floor' ? 0.12 : 0.05, 0));
        fill.castShadow = false;
        fill.userData.wantsShadow = false;
        lightGroup.add(fill);
        fillLight = fill;
      }
    }

    const entry = {
      id: uid,
      assetId,
      spec,
      root,
      model,
      primaryLight,
      fillLight,
      emissiveMats,
      shadeMats,
      anchor,
      localDir,
      enabled: Boolean(enabled),
      intensityScale: Number(intensityScale),
      degraded: false,
    };

    items.push(entry);
    byId.set(uid, entry);
    applyEntryVisuals(entry);
    renderer.shadowMap.needsUpdate = true;
    return entry;
  }

  function applyEntryVisuals(entry) {
    const directOn = env.direct.value ? 1 : 0;
    const eff = entry.enabled ? Math.max(0, entry.intensityScale) : 0;
    const baseI = entry.spec.intensity * eff * directOn;
    const upRatio = entry.spec.beam?.upwardFillRatio ?? 0;

    if (entry.primaryLight.isPointLight) {
      entry.primaryLight.intensity = baseI;
    } else {
      // Split lamp energy conservatively between primary downward/beam cone & shade fill (zero double-counting!)
      const primaryShare = entry.fillLight ? (1.0 - upRatio * 0.38) : 1.0;
      entry.primaryLight.intensity = baseI * primaryShare;
      if (entry.fillLight) {
        entry.fillLight.intensity = baseI * upRatio * 0.36;
      }
    }
    entry.primaryLight.visible = eff > 0;
    if (entry.fillLight) entry.fillLight.visible = eff > 0;

    // Single state drives emissive bulb + translucent linen shade!
    const bulbEmissive = eff > 0 ? Math.min(2.4, 0.95 * eff) : 0.0;
    for (const m of entry.emissiveMats) m.emissiveIntensity = bulbEmissive;
    const shadeGain = entry.spec.shade?.shadeEmissiveGain ?? 0;
    for (const m of entry.shadeMats) m.emissiveIntensity = eff > 0 ? shadeGain * Math.min(1.5, eff) : 0.0;
  }

  function setTransform(id, {at, yaw, pitch, buildingId = null, worldCoords = true}) {
    const entry = byId.get(id);
    if (!entry) throw new Error('Unknown luminaire: ' + id);
    if (at) {
      if (worldCoords) {
        entry.root.position.fromArray(at);
      } else {
        const t = findTarget(buildingId);
        entry.root.position.copy(t.space.point(at));
      }
    }
    if (yaw !== undefined) entry.root.rotation.y = yaw;
    if (pitch !== undefined) entry.root.rotation.x = pitch;
    entry.root.updateMatrixWorld(true);
    renderer.shadowMap.needsUpdate = true;
    return entry;
  }

  function setEnabled(id, enabled) {
    const entry = byId.get(id);
    if (!entry) throw new Error('Unknown luminaire: ' + id);
    entry.enabled = Boolean(enabled);
    applyEntryVisuals(entry);
    renderer.shadowMap.needsUpdate = true;
    return entry;
  }

  function setIntensity(id, scale) {
    const entry = byId.get(id);
    if (!entry) throw new Error('Unknown luminaire: ' + id);
    entry.intensityScale = Math.max(0, Number(scale));
    applyEntryVisuals(entry);
    renderer.shadowMap.needsUpdate = true;
    return entry;
  }

  function remove(id) {
    const entry = byId.get(id);
    if (!entry) return false;
    entry.primaryLight.shadow?.map?.dispose();
    entry.primaryLight.shadow?.dispose();
    entry.primaryLight.dispose();
    entry.fillLight?.dispose();
    entry.model.traverse(o => {
      if (o.isMesh && o.material) o.material.dispose();
    });
    scene.remove(entry.root);
    byId.delete(id);
    const idx = items.indexOf(entry);
    if (idx >= 0) items.splice(idx, 1);
    renderer.shadowMap.needsUpdate = true;
    return true;
  }

  function clearAll() {
    for (const e of [...items]) remove(e.id);
  }

  /**
   * Synchronize all dynamic luminaire direct states and upload room-aware bounded bounce uniforms
   * to each building target (max MAX_DYNAMIC_BOUNCE=6 per building, priority-sorted).
   */
  function sync(camera = null) {
    const targets = getTargets();
    if (camera) camera.getWorldPosition(tmpCamPos);
    const indirectOn = env.indirect.value;

    // Refresh direct intensities & collect active bounce candidates
    const candidates = [];
    for (const entry of items) {
      applyEntryVisuals(entry);
      entry.degraded = false;
      if (!entry.enabled || entry.intensityScale <= 0) continue;
      entry.root.updateMatrixWorld(true);
      tmpWorldPos.copy(entry.anchor).applyMatrix4(entry.root.matrixWorld);
      entry.root.getWorldQuaternion(tmpQuat);
      tmpWorldDir.copy(entry.localDir).applyQuaternion(tmpQuat).normalize();
      const distCam = camera ? tmpWorldPos.distanceTo(tmpCamPos) : 1.0;
      const priority = (entry.spec.shadowPolicy?.priority ?? 1.0) * entry.spec.intensity * entry.intensityScale / (1.0 + distCam * distCam * 0.15);
      candidates.push({
        entry,
        worldPos: tmpWorldPos.clone(),
        worldDir: tmpWorldDir.clone(),
        priority,
      });
    }
    candidates.sort((a, b) => b.priority - a.priority);

    // Push per-building room-local bounce slots (strictly wall-occluded & bounded!)
    for (const target of targets) {
      const bu = target.bounceUniforms;
      if (!bu) continue;
      const posArr = bu.teDynBouncePos.value;
      const colArr = bu.teDynBounceColor.value;
      const dirArr = bu.teDynBounceDir.value;
      if (!indirectOn || !candidates.length) {
        bu.teDynBounceCount.value = 0;
        for (let i = 0; i < MAX_DYNAMIC_BOUNCE; i++) posArr[i].set(0, 0, 0, 0);
        continue;
      }

      const rMeta = target.region.metadata;
      const rBox = rMeta.region;
      const bCenter = target.space.point([0, 1.2, 0]);
      // Sort candidates relevant to this building
      const localList = candidates
        .map(c => {
          const dBld = c.worldPos.distanceTo(bCenter);
          return {...c, dBld, score: c.priority / (1 + dBld * dBld * 0.08)};
        })
        .filter(c => c.dBld < 14.0)
        .sort((a, b) => b.score - a.score);

      const used = Math.min(MAX_DYNAMIC_BOUNCE, localList.length);
      bu.teDynBounceCount.value = used;
      for (let i = 0; i < MAX_DYNAMIC_BOUNCE; i++) {
        if (i >= used) {
          posArr[i].set(0, 0, 0, 0);
          colArr[i].set(0, 0, 0, -1);
          continue;
        }
        const {entry, worldPos, worldDir} = localList[i];
        const ip = entry.spec.indirectPolicy;
        tmpLocalPos.copy(worldPos).applyMatrix4(target.space.localFromWorld);
        tmpLocalDir.copy(worldDir).transformDirection(target.space.localFromWorld).normalize();
        const lightZone = classifyLocalZone(tmpLocalPos, rMeta);

        // For directional flashlight, project virtual bounce spot onto the wall/floor/ceiling hit point!
        let bouncePos = tmpLocalPos.clone();
        if (entry.spec.lightType === 'flashlight-beam') {
          const zBox = (lightZone >= 0 && rMeta.zones?.[lightZone]) ? rMeta.zones[lightZone] : rBox;
          const hitD = rayBoxHitDistance(tmpLocalPos, tmpLocalDir, zBox.min, zBox.max, Math.min(ip.bounceRadiusM, 5.0));
          bouncePos.addScaledVector(tmpLocalDir, Math.max(0.15, hitD - 0.14));
        }

        // Convert relative intensity to linear irradiance scale consistent with TE03 white-Lambert (I / (4*pi) * bounceGain)
        tmpColor.set(entry.spec.color);
        const energy = (entry.spec.intensity * entry.intensityScale * ip.bounceGain) / (4.0 * Math.PI);
        posArr[i].set(bouncePos.x, bouncePos.y, bouncePos.z, ip.bounceRadiusM);
        colArr[i].set(tmpColor.r * energy, tmpColor.g * energy, tmpColor.b * energy, lightZone);
        dirArr[i].set(tmpLocalDir.x, tmpLocalDir.y, tmpLocalDir.z, ip.ceilingBounceBias ?? 0.45);
      }
      // Mark overflow luminaires beyond MAX_DYNAMIC_BOUNCE as degraded
      for (let i = MAX_DYNAMIC_BOUNCE; i < localList.length; i++) {
        localList[i].entry.degraded = true;
      }
    }

    return {
      totalCount: items.length,
      activeCount: candidates.length,
      bounceBudget: MAX_DYNAMIC_BOUNCE,
      degradedCount: items.filter(e => e.degraded).length,
    };
  }

  function serialize() {
    return items.map(e => ({
      id: e.id,
      assetId: e.assetId,
      at: [Number(e.root.position.x.toFixed(4)), Number(e.root.position.y.toFixed(4)), Number(e.root.position.z.toFixed(4))],
      yaw: Number(e.root.rotation.y.toFixed(4)),
      pitch: Number(e.root.rotation.x.toFixed(4)),
      enabled: e.enabled,
      intensityScale: Number(e.intensityScale.toFixed(3)),
      worldCoords: true,
    }));
  }

  async function restore(records) {
    clearAll();
    for (const rec of records) {
      await spawn({...rec, worldCoords: rec.worldCoords ?? true});
    }
    sync();
    return items.length;
  }

  function saveToStorage() {
    const data = serialize();
    try { localStorage.setItem(STORAGE_KEY_PREFIX + storageScope, JSON.stringify(data)); } catch {}
    return data;
  }

  async function loadFromStorage() {
    try {
      const raw = localStorage.getItem(STORAGE_KEY_PREFIX + storageScope);
      if (!raw) return null;
      const parsed = JSON.parse(raw);
      await restore(parsed);
      return parsed;
    } catch {
      return null;
    }
  }

  return {
    init,
    get contract() { return contract; },
    get items() { return items; },
    get(id) { return byId.get(id); },
    spawn,
    setTransform,
    setEnabled,
    setIntensity,
    remove,
    clearAll,
    sync,
    serialize,
    restore,
    saveToStorage,
    loadFromStorage,
  };
}
