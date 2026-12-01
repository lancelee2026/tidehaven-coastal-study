import * as T from 'three';

const PATH='assets/outdoors-a8/';
const RETIRED=/^(Hydrangeas \||Furniture \| cut flowers|Meadow \||Garden \| ribbon of sea flowers|Roses \||Rock garden \| tide |Headland \| tidal ledges|Garden pots · (Petal|Meadow)$)/;
const TIDE_SCAN=/^Rock garden \| scan /;
const STEP='Land | winding stone steps · Granite';

export async function loadOutdoors(loader,models) {
  const load=async (file,color=false,tile=false)=>{
    const texture=await loader.loadAsync(PATH+file);
    if(color)texture.colorSpace=T.SRGBColorSpace;
    if(tile)texture.wrapS=texture.wrapT=T.RepeatWrapping;
    texture.anisotropy=4;
    return texture;
  };
  const layer=fetch(PATH+'layer.json').then(r=>{
    if(!r.ok)throw Error('Missing A8 vegetation and rock placements');
    return r.json();
  });
  const [manifest,prefabs,grass,sand,track,normal,shadows,mask1,mask2]=await Promise.all([
    layer,models.loadAsync(PATH+'plants.glb'),load('grass.jpg',true,true),
    load('sand.jpg',true,true),load('trail.jpg',true,true),load('sand-normal.jpg',false,true),
    load('ground-sun.png'),load('island_tree_01-cutout.png'),load('island_tree_02-cutout.png'),
  ]);
  for(const mask of [mask1,mask2])mask.flipY=false; // Match Blender glTF UVs.
  return {manifest,prefabs:prefabs.scene,shadows,grass,sand,track,normal,
    cutouts:new Map([['island_tree_01_leaves',mask1],['island_tree_02_leaves',mask2]])};
}

function pruneLeaves(geometry,centers) {
  const marker=(x,y,z)=>[x,y,z].map(n=>Math.round(n*10000)).join(',');
  const discarded=new Set(centers.map(v=>marker(...v)));
  const index=geometry.index.array, vertices=geometry.attributes.position;
  const kept=[], sum=new T.Vector3(), point=new T.Vector3();
  for(let i=0;i<index.length;i+=3) {
    sum.set(0,0,0);
    for(let j=0;j<3;j++)sum.add(point.fromBufferAttribute(vertices,index[i+j]));
    sum.multiplyScalar(1/3);
    if(!discarded.has(marker(sum.x,sum.y,sum.z)))kept.push(index[i],index[i+1],index[i+2]);
  }
  geometry.setIndex(kept);
  geometry.userData.a8RemovedLeafFaces=(index.length-kept.length)/3;
}

function stoneMaterial(source,weather) {
  const material=source.clone();
  material.name='A8 shore '+source.name;
  const key=material.customProgramCacheKey();
  material.customProgramCacheKey=()=>key+'|A8 wet stone';
  material.onBeforeCompile=(shader)=>{
    shader.uniforms.stoneStorm=weather.storm;
    shader.vertexShader='varying vec3 a8Stone;\n'+shader.vertexShader.replace('#include <worldpos_vertex>',`
      #include <worldpos_vertex>
      vec4 stonePoint=vec4(transformed,1.);
      #ifdef USE_INSTANCING
      stonePoint=instanceMatrix*stonePoint;
      #endif
      a8Stone=(modelMatrix*stonePoint).xyz;
    `);
    shader.fragmentShader='uniform float stoneStorm; varying vec3 a8Stone;\n'+shader.fragmentShader
      .replace('#include <color_fragment>',`
        #include <color_fragment>
        float tideHeight=.18+.053*sin(a8Stone.z*1.93+a8Stone.x*1.42);
        float wet=max(1.-smoothstep(tideHeight-.16,tideHeight+.20,a8Stone.y),stoneStorm*.70);
        float grey=dot(diffuseColor.rgb,vec3(.2126,.7152,.0722));
        diffuseColor.rgb=mix(diffuseColor.rgb,grey*vec3(1.04,1.015,.95),.62)*mix(1.04,.52,wet);
      `)
      .replace('#include <roughnessmap_fragment>',`
        #include <roughnessmap_fragment>
        roughnessFactor=mix(roughnessFactor,.43,wet*.53);
      `);
  };
  return material;
}

export function mountOutdoors(root,outdoors,weather,vegetation) {
  const materials=new Map(), retired=[],pruned=new Set();
  const {manifest,prefabs,cutouts,normal}=outdoors;
  const forest=manifest.trees;
  const olives=manifest.oliveReplacements??{};
  const propFits=manifest.propFits??{};
  const matrix=new T.Matrix4();
  let sail, beacon;
  root.updateMatrixWorld(true);
  root.traverse(o=>{
    const label=o.userData.name || '';
    if(RETIRED.test(label)||label===STEP||Object.hasOwn(olives,label.replace(/^Distance /,'')))retired.push(o);
    if(Object.hasOwn(propFits,label))o.applyMatrix4(matrix.fromArray(propFits[label]));
    if(!o.isMesh)return;
    materials.set(o.material.name,o.material);
    if(cutouts.has(o.material.name) && vegetation?.data.layer.canopies[o.parent?.userData.name]){
      retired.push(o);
      return;
    }
    // The main node owns the near/distance marker, with separate material primitives.
    const near=o.userData.range_variant==='near'?o:o.parent;
    const cut=near?.userData.range_variant==='near' && forest[near.userData.name];
    if(cut?.length && cutouts.has(o.material.name) && !pruned.has(o.geometry)){
      pruneLeaves(o.geometry,cut);
      pruned.add(o.geometry);
    }
    if(label==='Landmark | gaff cutter · Ivory')sail=o;
    if(label==='Landmark | Pelican Light · Window light')beacon=o;
  });
  for(const o of retired)o.removeFromParent();
  const stones=new Map();
  const stone=m=>{
    if(!stones.has(m))stones.set(m,stoneMaterial(m,weather));
    return stones.get(m);
  };
  const depthPatches=new Map();
  const legacyCanopy=new Map();
  root.traverse(o=>{
    if(!o.isMesh)return;
    const label=o.userData.name||'';
    if(TIDE_SCAN.test(label))o.material=stone(o.material);
    const source=o.material;
    const mask=cutouts.get(source.name);
    if(mask){
      let leafMap=vegetation?.data.leafMaps.get(source.name);
      if(leafMap){
        if(!legacyCanopy.has(source)){
          const m=vegetation.module.leafMaterial(source,leafMap);
          m.name='A87 plant '+source.name;legacyCanopy.set(source,m);
        }
        o.material=legacyCanopy.get(source);
      }
      const key=leafMap??mask;
      if(!depthPatches.has(key)){
        depthPatches.set(key,new T.MeshDepthMaterial({depthPacking:T.RGBADepthPacking,
          side:T.DoubleSide,...(leafMap?{map:leafMap,alphaTest:.53}:{alphaMap:mask,alphaTest:.42})}));
      }
      o.customDepthMaterial=depthPatches.get(key);
    }
  });
  if(beacon) {
    beacon.material=beacon.material.clone();
    beacon.material.name='A8 Pelican Light lens';
  }
  prefabs.updateMatrixWorld(true);
  const placed=new T.Group();
  placed.name='A8 outdoor placements';
  const prototype=kind=>{
    const node=prefabs.children.find(node=>node.userData.name==='A8 '+kind);
    if(!node)throw Error('Missing A8 prototype: '+kind);
    return node;
  };
  const oliveMaterial=new Map();
  const oliveWood=new Map();
  for(const [label,m] of Object.entries(olives)){
    const tree=new T.LOD();
    tree.name='A8 sheltered olive '+label.split(' | ')[1];
    tree.applyMatrix4(matrix.fromArray(m));
    for(const [kind,distance] of [['olive-near',0],['olive-mid',32]]){
      const level=prototype(kind).clone(true);
      level.traverse(o=>{
        if(!o.isMesh)return;
        o.userData.treeLevel=true;
        if(o.material.name.includes('olive_leaves')){
          if(!oliveMaterial.has(o.material)){
            const map=vegetation?.data.leafMaps.get(o.material.name);
            const m=map?vegetation.module.leafMaterial(o.material,map):o.material.clone();
            m.name=(map?'A87':'A8')+' plant '+m.name;
            oliveMaterial.set(o.material,m);
          }
          o.material=oliveMaterial.get(o.material);
          o.customDepthMaterial=new T.MeshDepthMaterial({depthPacking:T.RGBADepthPacking,
            side:T.DoubleSide,map:o.material.map,alphaTest:vegetation?.data ? .53 : .76});
        }else if(vegetation){
          if(!oliveWood.has(o.material))oliveWood.set(o.material,vegetation.module.treeBark(o.material,vegetation.data.bark));
          o.material=oliveWood.get(o.material);
        }
      });
      tree.addLevel(level,distance,.10);
    }
    placed.add(tree);
  }
  for(const [kind,mats] of Object.entries(manifest.instances)){
    if(vegetation && (kind==='ivy'||kind==='grass-mat'))continue;
    const template=prototype(kind);
    const templates=[];
    template.traverse(o=>{if(o.isMesh)templates.push(o);});
    const cells=new Map();
    for(const m of mats) {
      const cell=[m[12],m[14]].map(v=>Math.floor(v/14)).join('/');
      if(!cells.has(cell))cells.set(cell,[]);
      cells.get(cell).push(m);
    }
    for(const source of templates) {
      let material=source.material;
      if(material.name.startsWith('A8 reuse ')){
        const existing=materials.get(material.name.slice('A8 reuse '.length));
        if(!existing)throw Error('Missing shared A8 rock material '+material.name);
        if(kind==='steps'){
          material=existing.clone();
          material.name='A8 laid stepping stone';
          material.normalMap=normal;
          material.normalScale.set(.32,.32);
          material.roughness=.91;
        }else material=stone(existing);
      }else{
        material=material.clone();
        material.name='A8 '+(kind.startsWith('cut-')?'cut ':'plant ')+kind+' '+material.name;
        if(kind==='hydrangea'||kind==='cut-blue')material.color.multiply(new T.Color(.73,.81,.83));
        if(vegetation && (kind==='hydrangea'||kind==='cut-blue')){
          const petals=/flower|petal|bloom/i.test(source.material.name);
          if(petals)material.color.multiply(new T.Color(1.03,.93,.67));
        }
      }
      let geometry=source.geometry;
      if(vegetation && (kind==='hydrangea'||kind==='cut-blue')){
        geometry=geometry.clone();
        const p=geometry.attributes.position;
        for(let i=0;i<p.count;i++){
          const x=p.getX(i),y=p.getY(i),z=p.getZ(i);
          const v=T.MathUtils.smoothstep(y,.13,.42);
          p.setXYZ(i,x*(1+.10*v*Math.cos(y*22+z*7)),y+v*.079*Math.sin(x*9+z*6),z+v*.032*Math.sin(x*16+y*11));
        }
        geometry.computeVertexNormals();
      }
      for(const items of cells.values()){
        if(kind.startsWith('cut-')){
          for(const m of items){
            const mesh=new T.Mesh(geometry,material);
            mesh.name='A8 '+kind;
            mesh.applyMatrix4(matrix.fromArray(m).multiply(source.matrixWorld));
            placed.add(mesh);
          }
        }else{
          const batch=new T.InstancedMesh(geometry,material,items.length);
          batch.name='A8 '+kind;
          batch.userData.a8SmallPlant=kind.startsWith('grass');
          items.forEach((m,i)=>batch.setMatrixAt(i,matrix.fromArray(m).multiply(source.matrixWorld)));
          batch.computeBoundingSphere();
          placed.add(batch);
        }
      }
    }
  }
  root.add(placed);
  return {
    setWeather(storm){
      if(sail)sail.visible=!storm;
      if(beacon){
        beacon.material.emissive.set(0xffba61);
        beacon.material.emissiveIntensity=storm?1.25:0;
      }
    },
  };
}
