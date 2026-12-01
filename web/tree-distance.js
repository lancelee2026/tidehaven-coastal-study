import * as T from 'three';
export function attachTreeLevels(root,nearDistance=19){
 const groups=new Map();
 root.traverse(obj=>{
  const kind=obj.userData.range_variant;if(!kind)return;
  const key=obj.position.toArray().map(v=>v.toFixed(3)).join('/');
  if(!groups.has(key))groups.set(key,{});
  groups.get(key)[kind]=obj;
 });
 for(const {near,distance} of groups.values()){
  if(!near||!distance)throw Error('Tree distance mesh missing');
  const level=new T.LOD();level.position.copy(near.position);root.add(level);level.updateWorldMatrix(true,false);
  level.attach(near);level.attach(distance);level.addLevel(near,0);level.addLevel(distance,nearDistance,.09);
  level.traverse(o=>{o.userData.treeLevel=true});
 }
}
