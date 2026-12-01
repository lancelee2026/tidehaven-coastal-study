import * as T from 'three';
import {botany} from '../botany.js';

export function addNeutralSamples(parent,binding){
  const group=new T.Group();
  group.name='Diagnostic only · neutral reflectance';
  group.position.set(.95,.0,3.38);
  const parts=[
    [new T.BoxGeometry(.85,.13,.51),[0,.065,0],'#747875',.82,0],
    [new T.SphereGeometry(.15,28,18),[-.20,.28,0],'#818181',.63,0],
    [new T.SphereGeometry(.15,28,18),[.20,.28,0],'#bcbcbc',.23,.93]
  ];
  for(const [geometry,position,color,roughness,metalness] of parts){
    const item=new T.Mesh(geometry,new T.MeshStandardMaterial({color,roughness,metalness}));
    item.position.fromArray(position);
    binding.bind(item,{materialClass:'opaque'});
    group.add(item);
  }
  parent.add(group);
}

export function legacyComparison(environment, olive) {
  // Frozen A8.7 leaf shader for an A/B on the same lab geometry. Production
  // worlds only mount the registered PBR material.
  const legacy = botany(environment.state);
  const items=[];
  olive.traverse(o=>{
    if(!o.isMesh || o.userData.materialClass!=='foliage' || !o.material.map)return;
    const reference=o.material.clone();
    reference.name='A87 plant olive_leaves';
    items.push({mesh:o,pbr:o.material,old:legacy.material(reference)});
  });
  function select(on) {
    for (const {mesh,pbr,old} of items) mesh.material=on?old:pbr;
  }
  function refresh(){
    const {state}=environment;
    const p=state.preset;
    const sun=p.sunNormal ? Math.max(...p.sunNormal) : (p.sun ?? 0);
    const ambient=p.skyHorizontal ? Math.max(...p.skyHorizontal) : (p.hemisphere ?? 0);
    legacy.update(state.id==='night',{sun,ambient});
  }
  return {select,refresh};
}

export async function addTransportRig(parent,binding){
  const response=await fetch('/assets/te02/lab-rig.json');
  if(!response.ok)throw new Error('Missing Lab reference rig');
  const fixtures=await response.json();
  const assembly=new T.Group();
  assembly.name='Lab diffuse and specular reference';
  for(const item of fixtures){
    const geometry=item.shape==='box' ? new T.BoxGeometry(...item.size) : new T.SphereGeometry(item.radius,32,24);
    const mesh=new T.Mesh(geometry,new T.MeshStandardMaterial({
      color:item.color,roughness:item.roughness,metalness:item.metalness
    }));
    mesh.position.fromArray(item.at);
    mesh.name=item.id;
    binding.bind(mesh,{materialClass:'opaque'});
    assembly.add(mesh);
  }
  parent.add(assembly);
}
