import * as T from 'three';
import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js';

export async function createAssetStore(binding, assetHashes) {
  const response = await fetch('/assets/te01/catalog.json');
  if (!response.ok) throw new Error('Asset catalog unavailable');
  const catalog = await response.json();
  const loader = new GLTFLoader();
  const packs = new Map(), sources = new Map();
  const mounted = [];
  async function readPack(file, catalogDigest = null){
    const expected=assetHashes[file.split('/').at(-1)] ?? catalogDigest;
    if(!expected)throw new Error('Bake has no digest for '+file);
    const response=await fetch(file);
    if(!response.ok)throw new Error('Asset pack unavailable: '+file);
    const bytes=await response.arrayBuffer();
    const binary=await crypto.subtle.digest('SHA-256',bytes);
    const hash=Array.from(new Uint8Array(binary),v=>v.toString(16).padStart(2,'0')).join('');
    if(hash!==expected)throw new Error('Asset pack changed; rebake transport: '+file);
    return loader.parseAsync(bytes,file.slice(0,file.lastIndexOf('/')+1));
  }
  function getPack(file, catalogDigest = null) {
    if (!packs.has(file)) packs.set(file, readPack(file, catalogDigest).then(gltf => {
      for (const group of gltf.scene.children) {
        const id = group.userData.assetId;
        if (!id || sources.has(id)) throw new Error('Missing or duplicate asset identifier in ' + file);
        sources.set(id, group);
      }
    }));
    return packs.get(file);
  }
  async function copy(id, config, targetBinding = binding) {
    const record = catalog[id];
    if (!record || record.units !== 'm' || record.up !== '+Y') throw new Error('Asset contract mismatch: ' + id);
    await getPack(record.file, record.sha256 ?? null);
    const source = sources.get(id);
    if (!source) throw new Error('GLB node not registered: ' + id);
    const group = source.clone(true);
    const foliage = [];
    group.traverse(mesh => {
      if (!mesh.isMesh) return;
      targetBinding.bind(mesh, config);
      if (mesh.userData.materialClass === 'foliage') foliage.push([mesh, mesh.rotation.x, mesh.rotation.z]);
    });
    return {group, foliage};
  }
  async function instantiate(config, targetBinding = binding) {
    const base = await copy(config.asset, config, targetBinding);
    let object = base.group;
    const foliage = base.foliage;
    if (config.lod) {
      const lod = new T.LOD();
      const far = await copy(config.lod.asset, config, targetBinding);
      lod.addLevel(base.group, 0);
      lod.addLevel(far.group, config.lod.distance, .12);
      foliage.push(...far.foliage);
      object = lod;
    }
    object.name = config.id ?? config.asset;
    object.userData.assetId = config.asset;
    object.position.fromArray(config.at);
    object.rotation.y = config.yaw ?? 0;
    const scale = config.scale ?? 1;
    if (Array.isArray(scale)) object.scale.fromArray(scale);
    else object.scale.setScalar(scale);
    mounted.push({object, foliage, phase: config.at[0] * 1.45 + config.at[2] * .29});
    return object;
  }
  function sway(time, wind) {
    for (const {foliage, phase} of mounted) {
      for (const [mesh, x, z] of foliage) {
        mesh.rotation.x = x + Math.sin(time*1.62 + phase)*wind.y*.039;
        mesh.rotation.z = z + Math.sin(time*1.29 + phase*.71)*wind.x*.041;
      }
    }
  }
  return {instantiate, sway, catalog, packs};
}
