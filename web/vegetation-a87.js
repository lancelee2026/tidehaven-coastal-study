import * as T from 'three';

const PATH='assets/vegetation-a87/';
const LEGACY_POTS=/^Collected \| potted-houseplant(?:\.(?:00[1-367]))?$/;
const BEDSIDE='A5 | bedside lamp | ';
const REPLACED=new Set([
  'Collected | folded-wool-throw',
  'Joinery | window seat and ledge · Stripes',
  'Joinery | window seat and ledge · Linen',
  'Furniture | library birch reading lamp',
  'Furniture | library birch reading lamp.001',
  'A3 | bookcase reading stack | books_stack',
  'Cabinet | hall library · Book blue',
  'Cabinet | hall library · Book sage',
  'Cabinet | hall library · Book rose',
  'Cabinet | hall library · Honey',
]);

export async function loadVegetation(models,loader){
  const load=async (name,srgb=true)=>{
    const tex=await loader.loadAsync(PATH+name);
    if(srgb)tex.colorSpace=T.SRGBColorSpace;
    tex.flipY=!name.endsWith('.png') || name==='ground-light.png';
    tex.anisotropy=4;
    return tex;
  };
  const layout=fetch(PATH+'layout.json').then(r=>{
    if(!r.ok)throw Error('A8.7 plant layout unavailable');
    return r.json();
  });
  const [layer,model,bark,near,mid,legacy,groundLight]=await Promise.all([
    layout,models.loadAsync(PATH+'plants-props.glb'),load('bark.jpg'),
    load('olive-near.png'),load('olive-mid.png'),load('tree-leaves.png'),load('ground-light.png',false),
  ]);
  bark.wrapS=bark.wrapT=T.RepeatWrapping;
  return {layer,model:model.scene,bark,groundLight,leafMaps:new Map([
    ['olive_leaves',near],['olive_leaves_lod1',mid],
    ['island_tree_01_leaves',legacy],['island_tree_02_leaves',legacy],
  ])};
}

export function leafMaterial(source,map){
  const m=source.clone();
  m.map=map;
  m.alphaMap=null;
  m.alphaTest=.53;
  m.transparent=false;
  m.side=T.DoubleSide;
  return m;
}

export function treeBark(source,texture){
  const m=source.clone();
  m.name='A87 scanned olive bark '+source.name;
  m.roughness=.88;
  m.envMapIntensity=.42;
  m.customProgramCacheKey=()=> 'a87 bark projection';
  m.onBeforeCompile=shader=>{
    shader.uniforms.a87Bark={value:texture};
    shader.vertexShader='varying vec3 barkPoint,barkNormal;\n'+shader.vertexShader.replace('#include <begin_vertex>',`
      #include <begin_vertex>
      barkPoint=(modelMatrix*vec4(position,1.)).xyz;
      barkNormal=normalize(mat3(modelMatrix)*normal);
    `);
    shader.fragmentShader='uniform sampler2D a87Bark; varying vec3 barkPoint,barkNormal;\n'+shader.fragmentShader.replace('#include <map_fragment>',`{
      vec3 n=abs(normalize(barkNormal));
      vec3 w=pow(n,vec3(4.));w/=max(.001,w.x+w.y+w.z);
      vec3 p=barkPoint*vec3(1.52,1.18,1.52);
      vec3 bark=texture2D(a87Bark,p.zy).rgb*w.x+texture2D(a87Bark,p.xz).rgb*w.y
        +texture2D(a87Bark,p.xy).rgb*w.z;
      diffuseColor.rgb*=bark*vec3(1.06,1.02,.93);
    }`);
  };
  return m;
}

function removeFruit(object){
  const geom=object.geometry.clone(),p=geom.attributes.position,index=geom.index;
  const kept=[],v=new T.Vector3();
  for(let i=0;i<index.count;i+=3){
    let fruit=0;
    for(let j=0;j<3;j++){
      v.fromBufferAttribute(p,index.getX(i+j)).applyMatrix4(object.matrixWorld);
      if(v.x>-6.44&&v.x<-6.15&&v.y>3.526&&v.y<3.69&&v.z>-4.69&&v.z<-4.47)fruit++;
    }
    if(fruit<3)for(let j=0;j<3;j++)kept.push(index.getX(i+j));
  }
  geom.setIndex(kept);
  object.geometry=geom;
}

function settleSheet(object){
  const geometry=object.geometry.clone(),p=geometry.attributes.position;
  const local=object.matrixWorld.clone().invert(),v=new T.Vector3();
  for(let i=0;i<p.count;i++){
    v.fromBufferAttribute(p,i).applyMatrix4(object.matrixWorld);
    const end=T.MathUtils.smoothstep(-v.z,6.37,6.68);
    const edge=T.MathUtils.smoothstep(Math.abs(v.x+11.04),.70,.848);
    const tuck=end*edge;
    if(tuck===0)continue;
    v.x-=Math.sign(v.x+11.04)*.062*tuck;
    v.z+=.071*tuck;
    v.y-=.022*tuck;
    v.applyMatrix4(local);
    p.setXYZ(i,v.x,v.y,v.z);
  }
  geometry.computeVertexNormals();
  geometry.computeBoundingBox();
  object.geometry=geometry;
}

function restoreHeadRail(material){
  const original=material.onBeforeCompile;
  material.customProgramCacheKey=()=> 'a87 headboard albedo';
  material.onBeforeCompile=function(shader,renderer){
    original.call(this,shader,renderer);
    shader.vertexShader='varying vec3 a87WoodPoint;\n'+shader.vertexShader.replace('#include <begin_vertex>',
      '#include <begin_vertex>\n a87WoodPoint=(modelMatrix*vec4(position,1.)).xyz;');
    shader.fragmentShader='varying vec3 a87WoodPoint;\n'+shader.fragmentShader.replace('#include <map_fragment>',`
      #include <map_fragment>
      #ifdef USE_MAP
      {
        float rail=smoothstep(3.47,3.55,a87WoodPoint.y)*smoothstep(6.54,6.64,-a87WoodPoint.z);
        vec3 broad=(texture2D(map,vMapUv+vec2(-.011,0.),2.).rgb+texture2D(map,vMapUv+vec2(.011,0.),2.).rgb)*.5;
        float luminance=dot(broad,vec3(.2126,.7152,.0722));
        float gain=clamp(pow(.23/max(.065,luminance),.54),.84,1.46);
        diffuseColor.rgb*=mix(1.,gain,rail);
      }
      #endif
    `);
  };
}

export function fitVegetation(root,data){
  const removed=[];
  const oldTreeLevels=new Map();
  root.updateMatrixWorld(true);
  root.traverse(o=>{
    const name=o.userData.name;
    if(!name)return;
    if(o.userData.range_variant==='near' && data.layer.canopies[name])oldTreeLevels.set(name,o);
    if(REPLACED.has(name)||LEGACY_POTS.test(name)||name.startsWith('A85 | shelf collection 4')){
      removed.push(o);
      return;
    }
    if(name.startsWith(BEDSIDE))o.position.add(new T.Vector3(.086,0,-.025));
    if(name==='A5 | bed | frame')restoreHeadRail(o.material);
    if(name==='A5 | bed | sheet')settleSheet(o);
    if(o.isMesh&&/^Furniture \| dining table settings · (Honey|Earthenware|Book rose|Warm wood)$/.test(name))removeFruit(o);
  });
  removed.forEach(o=>o.removeFromParent());
  const matrix=new T.Matrix4();
  root.add(data.model);
  root.updateMatrixWorld(true);
  const canopy=data.model.children.filter(o=>o.userData.name?.startsWith('A87 | legacy canopy spray'));
  if(!canopy.length)throw Error('Missing fitted coastal tree canopy');
  for(const [name,patches] of Object.entries(data.layer.canopies)){
    const branch=oldTreeLevels.get(name);
    if(!branch)throw Error('Missing original tree '+name);
    const inverse=branch.matrixWorld.clone().invert();
    for(const template of canopy){
      const crown=new T.InstancedMesh(template.geometry,template.material,patches.length);
      crown.name='A87 connected canopy '+name;
      patches.forEach((pose,i)=>crown.setMatrixAt(i,matrix.fromArray(pose).premultiply(inverse)));
      crown.computeBoundingSphere();
      branch.add(crown);
    }
  }
  canopy.forEach(o=>o.removeFromParent());
  for(const [kind,placements] of Object.entries(data.layer.grass)){
    const plant=data.model.children.find(o=>o.userData.name?.startsWith('A87 | field grass '+kind+' ·'));
    if(!plant?.isMesh)throw Error('Missing A8.7 grass variety '+kind);
    const plots=new Map();
    for(const pose of placements){
      const key=Math.floor(pose[12]/8)+'/'+Math.floor(pose[14]/8);
      if(!plots.has(key))plots.set(key,[]);
      plots.get(key).push(pose);
    }
    for(const poses of plots.values()){
      const patch=new T.InstancedMesh(plant.geometry,plant.material,poses.length);
      patch.name='A87 low meadow '+kind;
      patch.userData.a8SmallPlant=true;
      poses.forEach((pose,i)=>patch.setMatrixAt(i,matrix.fromArray(pose)));
      patch.computeBoundingSphere();
      root.add(patch);
    }
    plant.removeFromParent();
  }
}
