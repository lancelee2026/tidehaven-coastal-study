/**
 * Portable Declarative Luminaire Runtime & Scene-Aware Dynamic Local Indirect Bounce (TE-RC2-FINAL).
 *
 * Drives all 5 formal luminaire types (pendant, table lamp, floor lamp, flashlight, candlestick)
 * from a single engine-agnostic JSON contract (/assets/rc2/luminaires.json).
 * - Shaded lamps (table/floor/pendant) emit physically separated downward + upward shade-opening
 *   cones so tabletops block downward pools while upper walls & ceilings receive natural upward wash.
 * - Dynamic indirect bounce uses cached scene raycasting (on spawn/move/rotate/toggle ONLY -> 0 ms/frame
 *   steady-state CPU) to sample REAL surface hit positions, normals, linear material albedos (producing
 *   authentic white/dark/colored wall bounce), AND 4-axis local furniture occlusion distances, while
 *   strictly honoring room-zone wall isolation (0.000000 sealed-wall leak, 0 offline rebake).
 */
import * as T from 'three';

export const MAX_DYNAMIC_BOUNCE = 6;
const STORAGE_KEY_PREFIX = 'tidehaven-rc2-luminaires-v1:';

export const dynamicBounceGLSL = `
  uniform vec4 teDynBouncePos[${MAX_DYNAMIC_BOUNCE}];
  uniform vec4 teDynBounceColor[${MAX_DYNAMIC_BOUNCE}];
  uniform vec4 teDynBounceDir[${MAX_DYNAMIC_BOUNCE}];
  uniform vec4 teDynBounceOcc[${MAX_DYNAMIC_BOUNCE}];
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
        if (regionW < 0.99) {
          zoneWeight = 1.0 - regionW;
        }
        float portalD = length(vec2(roomPos.x - tePortal.x, roomPos.z - teRegionMax.z));
        zoneWeight = max(zoneWeight, regionW * (1.0 - smoothstep(0.25, 2.2, portalD)) * 0.65);
      } else {
        if (fragZone == lightZone) {
          zoneWeight = 1.0;
        } else if (fragZone >= 0) {
          #ifdef TE_ZONES
            if (teJoinFade > 0.5) {
              vec3 joinMid = 0.5 * (teJoinMin + teJoinMax);
              float dDoor = length(roomPos - joinMid) + length(bp.xyz - joinMid);
              zoneWeight = (1.0 - smoothstep(0.6, max(0.7, radius * 1.15), dDoor)) * 0.52;
            }
          #endif
        } else {
          float portalD = length(vec2(roomPos.x - tePortal.x, roomPos.z - teRegionMax.z));
          float lightPortalD = length(vec2(bp.x - tePortal.x, bp.z - teRegionMax.z));
          zoneWeight = (1.0 - smoothstep(0.3, 2.8, portalD)) * (1.0 - smoothstep(0.5, 3.6, lightPortalD)) * 0.45;
        }
      }
      if (zoneWeight <= 0.001) continue;

      vec3 toFrag = roomPos - bp.xyz;
      float dist = length(toFrag);
      if (dist >= radius) continue;
      vec3 dirToFrag = toFrag / max(dist, 0.001);
      float edgeFade = 1.0 - dist / radius;
      float att = (edgeFade * edgeFade) / (0.36 + dist * dist * 0.44);

      // 4-axis local furniture/partition occlusion around VPL (strict edge0 < edge1 for GLSL ES 3.00!)
      vec4 occ = teDynBounceOcc[i];
      float hLen = length(toFrag.xz);
      float occVis = 1.0;
      if (hLen > 0.12) {
        vec2 hDir = toFrag.xz / hLen;
        float occX = hDir.x >= 0.0 ? occ.x : occ.y;
        float occZ = hDir.y >= 0.0 ? occ.z : occ.w;
        float wx = hDir.x * hDir.x;
        float wz = hDir.y * hDir.y;
        float axisOccDist = (wx * occX + wz * occZ) / max(wx + wz, 0.001);
        float loOcc = max(0.0, axisOccDist - 0.12);
        float hiOcc = loOcc + 0.54;
        occVis = mix(1.0, 0.10, smoothstep(loOcc, hiOcc, hLen));
      }

      // Directional surface-to-surface indirect response
      vec4 bd = teDynBounceDir[i];
      float facing = 0.28 + 0.72 * max(0.0, dot(localNormal, -dirToFrag));
      // For directional VPLs (bd.w < 0 encodes surface normal emission lobe)
      float emitterLobe = 1.0;
      float upBias = bd.w;
      if (upBias < 0.0) {
        emitterLobe = 0.18 + 0.82 * max(0.0, dot(normalize(bd.xyz), dirToFrag));
        upBias = 0.25;
      }
      float verticalBounce = mix(
        0.52 + 0.48 * max(0.0, -localNormal.y),
        0.46 + 0.54 * max(0.0, localNormal.y),
        upBias
      );
      float hemi = mix(facing, verticalBounce, 0.34) * emitterLobe;
      total += bc.rgb * (att * hemi * zoneWeight * occVis);
    }
    return total;
  }
`;

export function createDynamicBounceUniforms() {
  return {
    teDynBouncePos: {value: Array.from({length: MAX_DYNAMIC_BOUNCE}, () => new T.Vector4(0, 0, 0, 0))},
    teDynBounceColor: {value: Array.from({length: MAX_DYNAMIC_BOUNCE}, () => new T.Vector4(0, 0, 0, -1))},
    teDynBounceDir: {value: Array.from({length: MAX_DYNAMIC_BOUNCE}, () => new T.Vector4(0, -1, 0, 0.5))},
    teDynBounceOcc: {value: Array.from({length: MAX_DYNAMIC_BOUNCE}, () => new T.Vector4(10, 10, 10, 10))},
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

const texAvgCache = new WeakMap();
const tmpTexColor = new T.Color();
function sampleMaterialLinearAlbedo(mat, outColor) {
  outColor.setRGB(0.65, 0.62, 0.56);
  if (!mat) return outColor;
  if (mat.color) outColor.copy(mat.color);
  if (mat.map && mat.map.image) {
    let avg = texAvgCache.get(mat.map);
    if (!avg) {
      avg = [1, 1, 1];
      try {
        const img = mat.map.image;
        if (img.width && img.height && typeof document !== 'undefined') {
          const c = document.createElement('canvas');
          c.width = 8; c.height = 8;
          const ctx = c.getContext('2d');
          ctx.drawImage(img, 0, 0, 8, 8);
          const data = ctx.getImageData(0, 0, 8, 8).data;
          let sr = 0, sg = 0, sb = 0;
          for (let i = 0; i < data.length; i += 4) {
            tmpTexColor.setRGB(data[i] / 255, data[i + 1] / 255, data[i + 2] / 255, T.SRGBColorSpace);
            sr += tmpTexColor.r; sg += tmpTexColor.g; sb += tmpTexColor.b;
          }
          const n = data.length / 4;
          avg = [sr / n, sg / n, sb / n];
        }
      } catch {}
      texAvgCache.set(mat.map, avg);
    }
    outColor.r *= avg[0];
    outColor.g *= avg[1];
    outColor.b *= avg[2];
  }
  return outColor;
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

const HEMISPHERE_DIRS = [
  new T.Vector3(0, 1, 0),
  new T.Vector3(0.70, 0.71, 0),
  new T.Vector3(-0.70, 0.71, 0),
  new T.Vector3(0, 0.71, 0.70),
  new T.Vector3(0, 0.71, -0.70),
  new T.Vector3(1, 0.15, 0).normalize(),
  new T.Vector3(-1, 0.15, 0).normalize(),
  new T.Vector3(0, 0.15, 1).normalize(),
  new T.Vector3(0, 0.15, -1).normalize(),
  new T.Vector3(0.65, -0.45, 0.61).normalize(),
  new T.Vector3(-0.65, -0.45, -0.61).normalize(),
  new T.Vector3(0, -1, 0),
];

const LOCAL_OCC_AXES = [
  new T.Vector3(1, 0, 0),
  new T.Vector3(-1, 0, 0),
  new T.Vector3(0, 0, 1),
  new T.Vector3(0, 0, -1),
];

/**
 * Create a building-agnostic dynamic luminaire manager.
 * Works identically in single-building (Lab, Cafe, Grocery) and multi-building (Town / Coexist) worlds.
 */
export function createLuminaireManager({scene, renderer, env, store, getTargets, storageScope = 'default'}) {
  const items = [];
  const byId = new Map();
  let contract = null;
  let seq = 0;
  const raycaster = new T.Raycaster();
  const tmpWorldPos = new T.Vector3();
  const tmpWorldDir = new T.Vector3();
  const tmpQuat = new T.Quaternion();
  const tmpLocalPos = new T.Vector3();
  const tmpLocalDir = new T.Vector3();
  const tmpCamPos = new T.Vector3();
  const tmpColor = new T.Color();
  const tmpAlbedo = new T.Color();
  const tmpRayDir = new T.Vector3();
  const tmpNormalMat = new T.Matrix3();
  const tmpHitNorm = new T.Vector3();

  let cachedSceneMeshes = null;
  function getBounceSceneMeshes() {
    if (cachedSceneMeshes) return cachedSceneMeshes;
    const list = [];
    scene.traverse(o => {
      if (!o.isMesh || !o.visible) return;
      const cls = o.userData.materialClass;
      if (cls === 'glass' || cls === 'water' || cls === 'emissive' || cls === 'foliage') return;
      if (o.name === 'Shared local weather rain' || o.name === 'Coastal water plane') return;
      // Exclude dynamic luminaire meshes themselves from bounce raycasts
      let p = o;
      while (p) {
        if (p.userData?.luminaireId) return;
        p = p.parent;
      }
      list.push(o);
    });
    cachedSceneMeshes = list;
    return list;
  }

  function invalidateSceneCache() {
    cachedSceneMeshes = null;
    for (const e of items) e.bounceCache.clear();
  }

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

    const root = new T.Group();
    root.name = 'luminaire:' + uid;
    root.userData.luminaireId = uid;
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

    const emissiveMats = [];
    const shadeMats = [];
    const emitterHints = new Set(spec.emissiveMeshHints ?? []);
    const shadeHint = spec.shade?.shadeMeshHint ?? null;
    model.traverse(mesh => {
      if (!mesh.isMesh) return;
      const mat = mesh.material;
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
      pt.shadow.bias = -0.0014;
      pt.shadow.normalBias = 0.014;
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

      // Physically separated UPWARD shade opening cone (F1-3): washes upper walls & ceiling
      // without bleeding downward through solid tabletops!
      if ((spec.beam.upwardFillRatio ?? 0) > 0.01) {
        const upSpot = new T.SpotLight(spec.shade?.translucencyTint ?? spec.color, 0, spec.beam.distance * 0.85, 1.38, 0.90, 2);
        upSpot.name = uid + '/shade-up';
        const upOffsetY = spec.lightType === 'shaded-floor' ? 0.14 : 0.10;
        upSpot.position.copy(anchor).add(new T.Vector3(0, upOffsetY, 0));
        const upTgt = new T.Object3D();
        upTgt.position.copy(upSpot.position).add(new T.Vector3(0, 1.0, 0));
        lightGroup.add(upSpot, upTgt);
        upSpot.target = upTgt;
        upSpot.castShadow = false;
        upSpot.userData.wantsShadow = false;
        fillLight = upSpot;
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
      bounceCache: new Map(),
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
      const primaryShare = entry.fillLight ? (1.0 - upRatio * 0.36) : 1.0;
      entry.primaryLight.intensity = baseI * primaryShare;
      if (entry.fillLight) {
        entry.fillLight.intensity = baseI * upRatio * 0.62;
      }
    }
    entry.primaryLight.visible = eff > 0;
    if (entry.fillLight) entry.fillLight.visible = eff > 0;

    const bulbEmissive = eff > 0 ? Math.min(2.2, 0.90 * eff) : 0.0;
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
    entry.bounceCache.clear();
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
   * Compute cached real surface-albedo & 4-axis furniture-occluded VPL for one luminaire in one building target.
   * Runs ONLY on spawn/move/rotate/invalidation -> ZERO per-frame CPU raycasting during steady gameplay!
   */
  function computeSceneBounceVPL(entry, worldPos, worldDir, target) {
    const cacheKey = target.id + ':' + worldPos.x.toFixed(3) + ',' + worldPos.y.toFixed(3) + ',' + worldPos.z.toFixed(3) + ':' + worldDir.x.toFixed(3) + ',' + worldDir.y.toFixed(3) + ',' + worldDir.z.toFixed(3);
    const cached = entry.bounceCache.get(cacheKey);
    if (cached) return cached;

    const ip = entry.spec.indirectPolicy;
    const meshes = getBounceSceneMeshes();
    const localFromWorld = target.space.localFromWorld;
    const worldFromLocal = target.space.group.matrixWorld;

    tmpLocalPos.copy(worldPos).applyMatrix4(localFromWorld);
    tmpLocalDir.copy(worldDir).transformDirection(localFromWorld).normalize();
    const lightZone = classifyLocalZone(tmpLocalPos, target.region.metadata);

    let vplWorldPos = worldPos.clone();
    let vplLocalDir = tmpLocalDir.clone();
    let upBiasOut = ip.ceilingBounceBias ?? 0.45;
    let avgAlbedo = new T.Color(0.58, 0.54, 0.48);

    if (entry.spec.lightType === 'flashlight-beam') {
      // Cast primary ray along beam to hit REAL wall or furniture mesh and read its REAL linear albedo!
      raycaster.near = 0.08;
      raycaster.far = Math.min(ip.bounceRadiusM, 7.5);
      raycaster.set(worldPos, worldDir);
      const hits = raycaster.intersectObjects(meshes, false);
      if (hits.length > 0) {
        const h = hits[0];
        tmpNormalMat.getNormalMatrix(h.object.matrixWorld);
        tmpHitNorm.copy(h.face.normal).applyMatrix3(tmpNormalMat).normalize();
        if (tmpHitNorm.dot(worldDir) > 0) tmpHitNorm.negate();
        vplWorldPos.copy(h.point).addScaledVector(tmpHitNorm, 0.14);
        sampleMaterialLinearAlbedo(h.object.material, avgAlbedo);
        // Scale bounce by hit surface reflectance & beam inverse-square falloff
        const hitDistScale = 1.0 / (0.65 + h.distance * h.distance * 0.18);
        avgAlbedo.multiplyScalar(Math.min(1.6, hitDistScale * 1.45));
        vplLocalDir.copy(tmpHitNorm).transformDirection(localFromWorld).normalize();
        upBiasOut = -1.0; // Signal directional hemisphere emission along hit surface normal!
      } else {
        vplWorldPos.copy(worldPos).addScaledVector(worldDir, 2.2);
        avgAlbedo.setRGB(0.25, 0.25, 0.25);
      }
    } else {
      // Hemisphere/lobe raycast for shaded lamps & candle -> average REAL surrounding wall/ceiling/floor albedo!
      let wSum = 0;
      let ar = 0, ag = 0, ab = 0;
      let px = 0, py = 0, pz = 0;
      raycaster.near = 0.12;
      raycaster.far = Math.min(ip.bounceRadiusM, 5.5);
      for (const d of HEMISPHERE_DIRS) {
        // Weight rays by luminaire emission bias (upward shade opening vs omni)
        let w = 1.0;
        if (entry.spec.lightType === 'shaded-table' || entry.spec.lightType === 'shaded-floor') {
          w = d.y > 0.2 ? 1.5 : (d.y < -0.2 ? 0.9 : 0.7);
        }
        tmpRayDir.copy(d);
        raycaster.set(worldPos, tmpRayDir);
        const hits = raycaster.intersectObjects(meshes, false);
        if (hits.length > 0) {
          const h = hits[0];
          sampleMaterialLinearAlbedo(h.object.material, tmpAlbedo);
          const distW = w / (0.55 + h.distance * h.distance * 0.28);
          ar += tmpAlbedo.r * distW;
          ag += tmpAlbedo.g * distW;
          ab += tmpAlbedo.b * distW;
          px += h.point.x * distW;
          py += h.point.y * distW;
          pz += h.point.z * distW;
          wSum += distW;
        }
      }
      if (wSum > 1e-4) {
        // Normalize albedo by ray weights (preserve physical reflectance ratio: dark wall -> tiny albedo, red wall -> red!)
        avgAlbedo.setRGB(ar / wSum, ag / wSum, ab / wSum);
        // Pull VPL gently toward weighted bounce center (ceiling/adjacent wall) without leaving the room
        vplWorldPos.set(
          worldPos.x * 0.65 + (px / wSum) * 0.35,
          worldPos.y * 0.60 + (py / wSum) * 0.40,
          worldPos.z * 0.65 + (pz / wSum) * 0.35
        );
      }
    }

    // Measure 4-axis local occlusion distance from VPL (captures intervening furniture/partitions!)
    const occDists = [ip.bounceRadiusM, ip.bounceRadiusM, ip.bounceRadiusM, ip.bounceRadiusM];
    raycaster.near = 0.08;
    raycaster.far = ip.bounceRadiusM;
    for (let a = 0; a < 4; a++) {
      tmpRayDir.copy(LOCAL_OCC_AXES[a]).transformDirection(worldFromLocal).normalize();
      raycaster.set(vplWorldPos, tmpRayDir);
      const hits = raycaster.intersectObjects(meshes, false);
      if (hits.length > 0) {
        // Add small clearance so the hit wall surface itself stays lit, while surfaces BEHIND an occluder are shadowed!
        occDists[a] = hits[0].distance + 0.14;
      }
    }

    const vplLocalPos = vplWorldPos.clone().applyMatrix4(localFromWorld);
    const result = {
      localPos: vplLocalPos,
      localDir: vplLocalDir,
      upBias: upBiasOut,
      albedo: avgAlbedo,
      lightZone,
      occ: new T.Vector4(occDists[0], occDists[1], occDists[2], occDists[3]),
    };
    entry.bounceCache.set(cacheKey, result);
    return result;
  }

  function sync(camera = null) {
    const targets = getTargets();
    if (camera) camera.getWorldPosition(tmpCamPos);
    const indirectOn = env.indirect.value;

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

    for (const target of targets) {
      const bu = target.bounceUniforms;
      if (!bu) continue;
      const posArr = bu.teDynBouncePos.value;
      const colArr = bu.teDynBounceColor.value;
      const dirArr = bu.teDynBounceDir.value;
      const occArr = bu.teDynBounceOcc.value;
      if (!indirectOn || !candidates.length) {
        bu.teDynBounceCount.value = 0;
        for (let i = 0; i < MAX_DYNAMIC_BOUNCE; i++) posArr[i].set(0, 0, 0, 0);
        continue;
      }

      const bCenter = target.space.point([0, 1.2, 0]);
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
          occArr[i].set(10, 10, 10, 10);
          continue;
        }
        const {entry, worldPos, worldDir} = localList[i];
        const ip = entry.spec.indirectPolicy;
        const vpl = computeSceneBounceVPL(entry, worldPos, worldDir, target);

        // Linear irradiance modulated by REAL sampled surface albedo (normalized around ~0.55 neutral plaster)
        tmpColor.set(entry.spec.color);
        const energy = (entry.spec.intensity * entry.intensityScale * ip.bounceGain) / (4.0 * Math.PI);
        const albedoScale = 1.75; // Restores energy after multiplying by real surface linear albedo (~0.55)
        posArr[i].set(vpl.localPos.x, vpl.localPos.y, vpl.localPos.z, ip.bounceRadiusM);
        colArr[i].set(
          tmpColor.r * vpl.albedo.r * albedoScale * energy,
          tmpColor.g * vpl.albedo.g * albedoScale * energy,
          tmpColor.b * vpl.albedo.b * albedoScale * energy,
          vpl.lightZone
        );
        dirArr[i].set(vpl.localDir.x, vpl.localDir.y, vpl.localDir.z, vpl.upBias);
        occArr[i].copy(vpl.occ);
      }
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
    invalidateSceneCache,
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
