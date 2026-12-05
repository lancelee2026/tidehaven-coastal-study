// Converts the actual archived Three meshes to reusable glTF. The source archive is never modified.
import {readFileSync, writeFileSync, mkdirSync, copyFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {createRequire} from 'node:module';
import {resolve, join} from 'node:path';
import {pathToFileURL} from 'node:url';

const [sourcePath, modulesPath, previewPath, outputPath] = process.argv.slice(2);
if (![sourcePath, modulesPath, previewPath, outputPath].every(Boolean)) {
  throw Error('Usage: node recover_g07_reef.mjs <unpacked source root> <historical blue-hour app root> <unpacked preview> <G07 godot root>');
}
const archive = resolve(sourcePath,'apps/blue-hour/studies/reef-canyon');
const app = resolve(modulesPath);
const out = resolve(outputPath,'assets/reef');
mkdirSync(out,{recursive:true});
const req = createRequire(join(app,'package.json'));
const {build} = req('esbuild');
const Three = await import(pathToFileURL(req.resolve('three')).href);
const { text } = (await build({
  stdin:{contents:`
import * as geo from './landscape.ts';
import * as ocean from './open-water.ts';
import * as plants from './ecology.ts';
import {decodeAuditedGeometry} from './audit-mesh.ts';
import {auditedModels} from './audited-models.ts';
import {conchModel} from './wildlife-assets.ts';
import {placeWreck,wreckSite} from './wreck.ts';
export {geo,ocean,plants,decodeAuditedGeometry,auditedModels,conchModel,placeWreck,wreckSite};`,resolveDir:archive,sourcefile:'g07-export.ts'},
  nodePaths:[join(app,'node_modules'),join(app,'../../node_modules')],
  bundle:true,platform:'node',format:'esm',write:false,logLevel:'warning',
})).outputFiles[0];
const {geo,ocean,plants,decodeAuditedGeometry,auditedModels,conchModel,placeWreck,wreckSite} =
  await import('data:text/javascript;base64,'+Buffer.from(text).toString('base64'));

const definition = JSON.parse(readFileSync(join(outputPath,'assets/data/worlds/cottage_a87_phase1.json'),'utf8'));
const rows = readFileSync(join(outputPath,'assets/data/ground-height.bin'));
const [xmin,xmax,ymin,ymax,nx,ny] = definition.terrain.grid;
const spacing=(xmax-xmin)/(nx-1);
const cutColumn=128;
const seam=xmin+spacing*cutColumn;
const shore = {x:41,z:10,sourceX:ocean.shallowSite.x,sourceZ:ocean.shallowSite.z,level:definition.terrain.waterlineY};
const transform = (x,y,z) => [shore.x+shore.sourceZ-z, shore.level+y-9, shore.z+x-shore.sourceX];
const smooth = (a,b,v) => {let t=Math.min(1,Math.max(0,(v-a)/(b-a)));return t*t*(3-2*t);};
const localX=(x,z)=>z-shore.z+shore.sourceX, localZ=x=>shore.x+shore.sourceZ-x;
function oldBed(x,z) {
  const gx=Math.min(nx-1.00001,Math.max(0,(x-xmin)/spacing));
  const gy=Math.min(ny-1.00001,Math.max(0,(-z-ymin)*(ny-1)/(ymax-ymin)));
  const i=Math.floor(gx),j=Math.floor(gy),u=gx-i,v=gy-j;
  const a=rows.readFloatLE(4*(j*nx+i)),b=rows.readFloatLE(4*(j*nx+i+1));
  const c=rows.readFloatLE(4*((j+1)*nx+i+1)),d=rows.readFloatLE(4*((j+1)*nx+i));
  return u>=v ? a+u*(b-a)+v*(c-b) : a+u*(c-d)+v*(d-a);
}
const bed=(x,z)=>{
  const f=smooth(seam,seam+14,x);
  const old=oldBed(x,z);
  return old + f*(shore.level-9+ocean.bedHeight(localX(x,z),localZ(x))-old);
};
const bounds=[seam,-71,187,38];

class Pack {
  constructor() {
    this.data=[];this.size=0;this.views=[];this.attrs=[];this.meshes=[];this.nodes=[];
    this.materials=[];this.images=[];this.textures=[];
  }
  view(data,target) {
    const bytes = Buffer.from(data.buffer ?? data,data.byteOffset ?? 0,data.byteLength ?? data.length);
    const i=this.views.length;
    this.views.push({buffer:0,byteOffset:this.size,byteLength:bytes.length,...(target?{target}:{})});
    const pad=Buffer.alloc((4-bytes.length%4)%4);
    this.data.push(bytes,pad);this.size+=bytes.length+pad.length;
    return i;
  }
  accessor(array,components,index=false,limits=false) {
    const row={bufferView:this.view(array,index?34963:34962),componentType:index?5125:5126,
      count:array.length/components,type:components===1?'SCALAR':'VEC'+components};
    if(limits) {
      row.min=Array(components).fill(Infinity); row.max=Array(components).fill(-Infinity);
      for(let i=0;i<array.length;i++){const c=i%components;row.min[c]=Math.min(row.min[c],array[i]);row.max[c]=Math.max(row.max[c],array[i]);}
    }
    return this.attrs.push(row)-1;
  }
  material(name, color, path, doubleSided=false) {
    const pbrMetallicRoughness={baseColorFactor:[...color,1],roughnessFactor:.78,metallicFactor:0};
    if(path){
      const image=this.images.push({uri:path})-1;
      pbrMetallicRoughness.baseColorTexture={index:this.textures.push({source:image,sampler:0})-1};
    }
    return this.materials.push({name,pbrMetallicRoughness,doubleSided})-1;
  }
  mesh(name,{position,normal,uv,color,index},material) {
    const attributes={POSITION:this.accessor(position,3,false,true)};
    if(normal)attributes.NORMAL=this.accessor(normal,3);
    if(uv)attributes.TEXCOORD_0=this.accessor(uv,2);
    if(color)attributes.COLOR_0=this.accessor(color,3);
    const primitive={attributes,material};
    if(index)primitive.indices=this.accessor(Uint32Array.from(index),1,true);
    return this.meshes.push({name,primitives:[primitive]})-1;
  }
  node(name,mesh,props={}) {this.nodes.push({name,mesh,...props});}
  write(name) {
    const json={asset:{version:'2.0',generator:'G07 historical Reef Canyon converter'},scene:0,
      scenes:[{nodes:this.nodes.map((_,i)=>i)}],nodes:this.nodes,meshes:this.meshes,
      buffers:[{byteLength:this.size}],bufferViews:this.views,accessors:this.attrs,materials:this.materials};
    if(this.images.length)Object.assign(json,{images:this.images,textures:this.textures,samplers:[{wrapS:10497,wrapT:10497}]});
    const raw=Buffer.from(JSON.stringify(json));const padded=Buffer.concat([raw,Buffer.alloc((4-raw.length%4)%4,0x20)]);
    const head=Buffer.alloc(20);head.write('glTF');head.writeUInt32LE(2,4);head.writeUInt32LE(28+padded.length+this.size,8);
    head.writeUInt32LE(padded.length,12);head.write('JSON',16);
    const bin=Buffer.alloc(8);bin.writeUInt32LE(this.size);bin.write('BIN\x00',4);
    writeFileSync(join(out,name+'.glb'),Buffer.concat([head,padded,bin,...this.data]));
  }
}
const geom = (g, f, rotation = false) => {
  const attrs = g.attributes, result={position:new Float32Array(attrs.position.array.length)};
  for(let i=0;i<result.position.length;i+=3)result.position.set(f(...attrs.position.array.subarray(i,i+3)),i);
  if(attrs.normal){
    result.normal=Float32Array.from(attrs.normal.array);
    if(rotation)for(let i=0;i<result.normal.length;i+=3){
      const x=result.normal[i],z=result.normal[i+2];result.normal[i]=-z;result.normal[i+2]=x;
    }
  }
  if(attrs.uv)result.uv=Float32Array.from(attrs.uv.array,(v,i)=>i%2 ? 1-v : v);
  if(attrs.color)result.color=Float32Array.from(attrs.color.array);
  if(g.index)result.index=g.index.array;
  return result;
};

// G16 is additive: never rewrite the surveyed G07 meshes or the save IDs.
// Load the original exported apron rather than guessing its shoreline profile.
function readSouthApron() {
  const glb=readFileSync(join(outputPath,'assets/glb/cottage_a87_phase1.glb'));
  const length=glb.readUInt32LE(12), root=JSON.parse(glb.subarray(20,20+length));
  const node=root.nodes.find(n=>n.name==='Land | distant bluffs · Far meadow');
  const attr=root.accessors[root.meshes[node.mesh].primitives[0].attributes.POSITION];
  const offset=28+length+root.bufferViews[attr.bufferView].byteOffset+(attr.byteOffset??0);
  const sampleRows=new Map();
  for (let i=0;i<attr.count;i++){
    const x=glb.readFloatLE(offset+i*12),y=glb.readFloatLE(offset+i*12+4),z=glb.readFloatLE(offset+i*12+8);
    if(z<38||x<xmin-1)continue;
    if(!sampleRows.has(z))sampleRows.set(z,new Map());
    sampleRows.get(z).set(x,y);
  }
  const zs=[...sampleRows.keys()].sort((a,b)=>a-b), xs=[...sampleRows.get(zs[0]).keys()].sort((a,b)=>a-b);
  const west=xmin;
  const bracket=(keys,v)=>{
    const upper=keys.findIndex(p=>p>v);
    return upper<0?keys.length-2:Math.max(0,upper-1);
  };
  const at=(x,z)=>{
    const i=bracket(xs,x),j=bracket(zs,z);
    const a=sampleRows.get(zs[j]), b=sampleRows.get(zs[j+1]);
    const u=(x-xs[i])/(xs[i+1]-xs[i]), v=(z-zs[j])/(zs[j+1]-zs[j]);
    const h00=a.get(xs[i]),h10=a.get(xs[i+1]),h01=b.get(xs[i]),h11=b.get(xs[i+1]);
    return u+v<=1?h00+u*(h10-h00)+v*(h01-h00):h11+(1-u)*(h01-h11)+(1-v)*(h10-h11);
  };
  return {west,zs,at};
}

const discovery=process.argv.includes('--discovery');
if(process.argv.includes('--coast')||discovery){
  const path='coast/';
  mkdirSync(join(out,path),{recursive:true});
  const width=(187-seam)/7;
  const apron=discovery?readSouthApron():null;
  // The southern seam follows an existing original mesh column. The first
  // rows retain the surveyed G07 edge, including its graded depths.
  const height=(x,z)=>{
    const h=bed(x,z), deep=shore.level-9+ocean.bedHeight(localX(x,z),localZ(x));
    const openBed=h+(deep-h)*smooth(39,60,z);
    if(!apron||z<38||x>=43)return openBed;
    // HS coast.py: retain the headland and its two scales of shoreline
    // meander, set back from the canyon to leave a submerged tidal bench.
    const tide=-13+3.3*Math.sin(-z*.104-.30)+1.7*Math.sin(-z*.245+.4)
      +12*Math.exp(-(((z-78)/19)**2));
    const d=tide-x;
    const upland=2.48*smooth(-.7,10.8,d)+.06*d
      +(.31*Math.sin(-z*.19)+.19*Math.sin(x*.62-z*.33))*smooth(2,8,d);
    // Graded gullies follow the original Reef Canyon relief, not tile axes.
    const toe=35+4*Math.sin(z*.13)+2*Math.sin(z*.37);
    const t=smooth(tide-1,toe,x);
    const shelf=upland+(deep-upland)*t
      +4*t*(1-t)*(1.25*Math.sin(z*.39+x*.14)+.38*Math.sin(z*.84-x*.4));
    const inland=smooth(apron.west,Math.min(tide-5,-9),x);
    const old=apron.at(x,z);
    const coastal=old+(shelf-old)*inland;
    const north=bed(x,38)+(old-oldBed(x,38))*(1-smooth(seam,seam+14,x))+(openBed-bed(x,38))*smooth(seam,seam+14,x);
    return north+(coastal-north)*smooth(38,62,z);
  };
  const chunks=[];
  for(let j=0;j<4;j++) for(let i=-1;i<8;i++){
    const a=i===-1&&apron?apron.west:seam+i*width,b=seam+(i+1)*width,z0=38+32*j;
    const pack=new Pack(), id='s'+(i+1)+'_'+j;
    const chunk={id,rect:[a,z0,b-a,32],plants:[]};
    const pos=[],norm=[],uv=[],ix=[];
    const west=apron&&i===-1;
    if(apron&&i<=0)chunk.shoreline=true;
    const add=(x,z)=>{
      const n=pos.length/3;
      const dx=height(x-.25,z)-height(x+.25,z),dz=height(x,z-.25)-height(x,z+.25);
      const length=Math.hypot(dx,.5,dz);
      pos.push(x,height(x,z),z);norm.push(dx/length,.5/length,dz/length);uv.push(x*.22,z*.22);
      return n;
    };
    const rows=Array.from({length:33},(_,v)=>z0+v);
    // The distant headland continues to the original HS survey limit.
    if(west&&j===3)rows.push(...apron.zs.filter(z=>z>166));
    const cols=west?64:32, stride=cols+1;
    for(const z of rows)for(let u=0;u<=cols;u++)add(a+(b-a)*u/cols,z);
    for(let v=0;v<rows.length-1;v++)for(let u=0;u<cols;u++){
      const n=stride*v+u;
      // Fan through every original HS breakpoint on both shared borders.
      const edge=[n];
      if(west&&u===0)
        for(const z of apron.zs.filter(z=>z>rows[v]&&z<rows[v+1]))edge.push(add(a,z));
      edge.push(n+stride);
      if(west&&j===0&&v===0){
        const mid=add(a+(b-a)*(u+.5)/cols,38);
        for(let k=1;k<edge.length;k++)ix.push(edge[k-1],edge[k],mid);
        ix.push(mid,n+stride,n+1);
      }else for(let k=1;k<edge.length;k++)ix.push(edge[k-1],edge[k],n+1);
      ix.push(n+1,n+stride,n+stride+1);
    }
    pack.node('Bed-col',pack.mesh('Bed',{position:Float32Array.from(pos),normal:Float32Array.from(norm),
      uv:Float32Array.from(uv),index:ix},pack.material('ReefSand',[1,1,1])));
    const inside=(x,z)=>x>=a&&x<b&&z>=z0&&z<z0+32;
    for(let tx=0;tx<=5;tx++)for(let tz=-5;tz<=2;tz++){
      const site=ocean.oasisForTile(tx,tz);
      if(site){
        const [x,,z]=transform(site.x,0,site.z);
        if(inside(x,z)&&x>41&&x<178&&z>49&&z<145){
          const oasis=geo.makeOasisReef(tx,tz,new Three.MeshStandardMaterial());
          const data=geom(oasis.mesh.geometry,transform,true);
          data.uv=Float32Array.from({length:data.position.length/3*2},(_,k)=>{
            const n=Math.floor(k/2)*3;
            return data.position[n+(k%2?2:0)]*.29+data.position[n+1]*(k%2?.12:.16);
          });
          const name='Bank_'+tx+'_'+tz;
          pack.node(name+'-col',pack.mesh(name,data,pack.material('ReefStone',[1,1,1])));
          console.log(id,name,x,z);
          oasis.release();
        }
      }
      for(const t of ocean.sectorPlants(tx,tz)){
        const [x,,z]=transform(t.x,0,t.z);
        if(!inside(x,z)||x<37||!['kelp','seagrass'].includes(t.kind))continue;
        chunk.plants.push([t.kind,x,height(x,z)-.13,z,t.turn,t.scale]);
      }
    }
    if(discovery&&id==='s2_0'){
      const [cx,cz]=[64,60];
      const [sourceX,sourceZ]=wreckSite;
      const wreck=placeWreck(decodeAuditedGeometry(auditedModels.wreck),new Three.MeshStandardMaterial());
      const [oldX,oldY,oldZ]=transform(sourceX,ocean.bedHeight(sourceX,sourceZ)-.22,sourceZ);
      // Keep the historical hull size and yaw, replacing only its old
      // settlement grade with the tangent plane of the destination bed.
      const anchorY=height(cx,cz)-.49;
      const gradeX=(height(cx+4,cz)-height(cx-4,cz))/8+(ocean.bedHeight(sourceX,sourceZ+4)-ocean.bedHeight(sourceX,sourceZ-4))/8;
      const gradeZ=(height(cx,cz+4)-height(cx,cz-4))/8-(ocean.bedHeight(sourceX+4,sourceZ)-ocean.bedHeight(sourceX-4,sourceZ))/8;
      const data=geom(wreck.geometry,(x,y,z)=>{
        const [wx,wy,wz]=transform(x,y,z), dx=wx-oldX, dz=wz-oldZ;
        return [cx+dx,wy-oldY+anchorY+gradeX*dx+gradeZ*dz,cz+dz];
      },true);
      for(let i=0;i<data.normal.length;i+=3){
        const y=data.normal[i+1], x=data.normal[i]-gradeX*y, z=data.normal[i+2]-gradeZ*y;
        const n=Math.hypot(x,y,z);
        data.normal.set([x/n,y/n,z/n],i);
      }
      // Three uses flipY=false on the reprojected scan, so retain original V.
      data.uv=Float32Array.from(wreck.geometry.attributes.uv.array);
      pack.node('Wreck-col',pack.mesh('Wreck',data,
        pack.material('ReefTimber',[1,1,1],null,true)));
      chunk.discovery={id:'coast_wreck_point_reyes',title:'沉木湾的旧船',at:[cx,anchorY+3,cz],radius:11.0};
      chunk.forage=[
        {id:'reef_coast_s2_0_wreck_conch',item:'reef_conch',mesh:'conch',x:57.5,z:53.5,scale:3.315,yaw:0.72},
        {id:'reef_coast_s2_0_wreck_scallop',item:'reef_scallop',mesh:'scallop',species:'reef_scallop',aim_height:0.055,x:68,z:51.5,scale:0.30,yaw:1.65},
      ].map(({x,z,...spec})=>({...spec,at:[x,height(x,z),z],water_id:'reef_coast'}));
      console.log('wreck mesh bounds relative to original anchor',wreck.geometry.boundingBox.min.toArray(),
        wreck.geometry.boundingBox.max.toArray(),'destination',cx,anchorY,cz,chunk.forage);
    }
    if(discovery&&id==='s2_1'){
      const [x,z]=[58,83];
      chunk.forage=[{id:'reef_coast_s2_1_sand_scallop',item:'reef_scallop',mesh:'scallop',
        at:[x,height(x,z),z],water_id:'reef_coast',species:'reef_scallop',aim_height:0.055,scale:0.30,yaw:2.22}];
    }
    pack.write(path+id);
    chunks.push(chunk);
  }
  writeFileSync(join(out,'coast.json'),JSON.stringify({version:1,swim:[35,25,165,126],...(apron?{apronWest:apron.west}:{}),chunks},
    (_,v)=>typeof v==='number'?Number(v.toFixed(6)):v));
  if(discovery){
    for(const file of ['wreck-color.webp','wreck-timber-color.webp','wreck-timber-relief.jpg']){
      copyFileSync(join(previewPath,'assets/textures',file),join(out,file));
    }
  }else{
    copyFileSync(join(previewPath,'assets/textures/conch-normal.jpg'),join(out,'conch-normal.jpg'));
  }
  process.exit();
}

const mapNames={sand:'reef-sand-color.webp',rock:'reef-stone-color.webp',conch:'conch-color.webp',
  cucumber:'benthic-color.webp',scallop:'benthic-color.webp',branching:'branching-color.webp',massive:'massive-color.webp',
  herring:'herring-color.jpg',caustics:'caustics.png'};
for(const file of new Set(Object.values(mapNames))) {
  if(file==='caustics.png')copyFileSync(resolve(sourcePath,'apps/blue-hour/public/assets/textures',file),join(out,file));
  else copyFileSync(resolve(previewPath,'assets/textures',file),join(out,file));
}

const land=new Pack(), sand=land.material('ReefSand',[.92,.95,.97],mapNames.sand);
const rock=land.material('ReefStone',[.83,.89,.93],mapNames.rock);
const subdivisions=Array.from({length:8},(_,i)=>seam+(bounds[2]-seam)*i/7);
for(let k=0;k<subdivisions.length-1;k++){
  const pos=[],norm=[],u=[],ix=[];
  const [a,b]=subdivisions.slice(k,k+2);
  const nxBed=Math.ceil((b-a)/.75),nzBed=109;
  for(let j=0;j<=nzBed;j++)for(let i=0;i<=nxBed;i++){
    const x=a+(b-a)*i/nxBed,z=bounds[1]+j;
    const y=bed(x,z),dx=bed(x-.25,z)-bed(x+.25,z),dz=bed(x,z-.25)-bed(x,z+.25);
    const len=Math.hypot(dx,.5,dz);
    pos.push(x,y,z);norm.push(dx/len,.5/len,dz/len);u.push(x*.22,z*.22);
    if(j<nzBed&&i<nxBed){const h=j*(nxBed+1)+i;ix.push(h,h+nxBed+1,h+1,h+1,h+nxBed+1,h+nxBed+2);}
  }
  land.node('Bed_'+k,land.mesh('Bed_'+k,{position:Float32Array.from(pos),normal:Float32Array.from(norm),
    uv:Float32Array.from(u),index:ix},sand));
}
const originalReef=geo.terrain();
for(const [i,m] of originalReef.children.entries()) {
  const data=geom(m.geometry,transform,true);
  // Use metres for material coordinates rather than the old triplanar seed field.
  data.uv=Float32Array.from({length:data.position.length/3*2},(_,j)=>{
    const k=Math.floor(j/2)*3;return j%2 ? data.position[k+2]*.29+data.position[k+1]*.12 : data.position[k]*.29+data.position[k+1]*.16;
  });
  land.node('ReefBank_'+i,land.mesh('ReefBank_'+i,data,rock));
}
land.write('reef-canyon-terrain');

const objects=new Pack();
const specs={
  conch:[conchModel,[1,1,1],mapNames.conch],cucumber:[auditedModels.cucumber,[1,1,1],mapNames.cucumber],
  scallop:[auditedModels.scallop,[1,1,1],mapNames.scallop],
  branching:[auditedModels.branching,[.91,.86,.76],mapNames.branching],
  massive:[auditedModels.massive,[.76,.80,.70],mapNames.massive],
  herring:[auditedModels.herring,[.84,.92,.96],mapNames.herring],
};
function decode(source) {
  if ('data' in source) return decodeAuditedGeometry(source);
  const p=[],n=[],uv=[];
  for(let i=0;i<source.vertices.length;i+=8){
    const v=source.vertices.slice(i,i+8).map((value,j)=>value/source.scales[j]);
    p.push(...v.slice(0,3));n.push(...v.slice(3,6));uv.push(...v.slice(6));
  }
  const g=new Three.BufferGeometry();
  g.setAttribute('position',new Three.Float32BufferAttribute(p,3));
  g.setAttribute('normal',new Three.Float32BufferAttribute(n,3));
  g.setAttribute('uv',new Three.Float32BufferAttribute(uv,2));
  g.setIndex(source.indices);
  return g;
}
const models={};
for(const [kind,[source,color,image]] of Object.entries(specs)){
  const g=decode(source); if(kind==='conch')g.rotateZ(Math.PI*.86);
  if(kind==='scallop')g.rotateX(Math.PI);
  g.computeBoundingBox();
  const min=g.boundingBox.min.y;
  const shift=kind==='herring'?0:min;
  if(['conch','cucumber','scallop'].includes(kind)){
    const m=objects.mesh(kind,geom(g,(x,y,z)=>[x,y-shift,z]),objects.material(kind,color,image));
    objects.node(kind,m);
  }
  models[kind]={vertices:g.attributes.position.count,triangles:g.index.count/3,extents:g.boundingBox.getSize(new Three.Vector3()).toArray()};
}
objects.write('reef-canyon-specimens');
const ecology=new Pack(), ecoMesh={};
for(const [kind,[source,color,image]] of Object.entries(specs)){
  if(!['branching','massive','herring'].includes(kind))continue;
  const g=decode(source);
  ecoMesh[kind]=ecology.mesh(kind,geom(g,(x,y,z)=>[x,y,z]),ecology.material(kind,color,image));
}
for(const kind of ['kelp','seagrass']){
  const g=kind==='kelp'?plants.kelpGeometry(31,4.4,true):plants.meadowGeometry(731,true);
  ecoMesh[kind]=ecology.mesh(kind,geom(g,(x,y,z)=>[x,y,z]),ecology.material(kind,kind==='kelp'?[.068,.11,.036]:[.083,.17,.052],null,true));
}
for(let tx=-1;tx<=1;tx++)for(let tz=-4;tz<=1;tz++){
  const plantsThisTile=ocean.sectorPlants(tx,tz);
  for(const [i,t] of plantsThisTile.entries()){
    if(i%3 || !(t.kind in ecoMesh) || t.z>44 || Math.abs(t.x)>22)continue;
    const pos=transform(t.x,0,t.z);
    pos[1]=bed(pos[0],pos[2]);
    if(pos[1]>shore.level-.6)continue;
    ecology.node('Plant_'+tx+'_'+tz+'_'+i,ecoMesh[t.kind],{translation:pos,
      rotation:[0,Math.sin(t.turn*.5),0,Math.cos(t.turn*.5)],
      scale:[t.scale,Math.min(t.scale,(shore.level-pos[1]-.40)/(t.kind==='kelp'?4.9:1.5)),t.scale]});
  }
}
for(const [i,[dx,dz,scale]] of [[-3.9,1.8,.62],[3.4,.8,.54],[2.7,-4,.67],[-2.6,-4.4,.72]].entries()){
  const p=transform(ocean.shallowSite.x+dx,0,ocean.shallowSite.z+dz);p[1]=bed(p[0],p[2]);
  ecology.node('ShallowMeadow_'+i,ecoMesh.seagrass,{translation:p,scale:[scale,scale,scale]});
}
for(const {id,site} of geo.coastalColonies(originalReef,new Three.MeshBasicMaterial(),[])){
  if(site.kind!=='anemone')continue;
  const kind=(id+site.slot)%3?'massive':'branching';
  const [x,y,z]=site.point.toArray();
  const scale=.53*site.size;
  ecology.node('Coral_'+id+'_'+site.slot,ecoMesh[kind],{translation:transform(x,y,z),scale:[scale,scale,scale]});
}
for(let i=0;i<16;i++){
  const row=Math.floor(i/4),col=i%4;
  const point=transform(-3+col*.64,4.75+row*.22,40-row*.86);
  ecology.node('School_'+i,ecoMesh.herring,{translation:point,scale:[.45,.45,.45]});
}
ecology.write('reef-canyon-ecology');
const pick=(id,item,mesh,x,z,scale,yaw)=>{
  const p=transform(x,0,z);p[1]=bed(p[0],p[2]);
  return {id,item,mesh,at:p.map(t=>+t.toFixed(4)),scale:scale*(mesh==='conch'?3.9:1),yaw,water_id:'reef_canyon'};
};
const data={
  version:1,id:'reef_canyon',world_id:'cottage',waterline:shore.level,cottageCutColumn:cutColumn,
  seamX:seam,bounds,swimBounds:[5,-66,179,33],historicalTransform:shore,
  safeShore:[3.2,0.66,10.4],focus:[42,shore.level-1.4,10],
  spawns:[
    pick('reef_canyon_conch_01','reef_conch','conch',1.5,40.5,.85,.6),
    pick('reef_canyon_cucumber_01','reef_cucumber','cucumber',-.9,38.7,1.04,1.35),
    pick('reef_canyon_scallop_01','reef_scallop','scallop',2.45,36.7,.92,1.12),
    pick('reef_canyon_conch_02','reef_conch','conch',3,10,.8,1.0),
    pick('reef_canyon_cucumber_02','reef_cucumber','cucumber',3.7,4.5,1.05,1.0),
  ],
  models, triangles:land.attrs.filter(a=>a.componentType===5125).reduce((n,a)=>n+a.count/3,0)
};
writeFileSync(join(out,'reef-canyon-waters.json'),JSON.stringify(data,null,2)+'\n');
const history=['open-water.ts','landscape.ts','reef-profiles.ts','ecology.ts','audited-models.ts','wildlife-assets.ts','shallow-life.ts'];
const sha=file=>createHash('sha256').update(readFileSync(file)).digest('hex');
writeFileSync(join(out,'reef-canyon-provenance.json'),JSON.stringify({
  source:history.map(file=>({file,sha256:sha(join(archive,file))})),
  artifacts:['reef-canyon-terrain.glb','reef-canyon-ecology.glb','reef-canyon-specimens.glb','reef-canyon-waters.json',
    ...new Set(Object.values(mapNames))].map(file=>({file,sha256:sha(join(out,file))}))
},null,2)+'\n');
console.log(JSON.stringify(data,null,2));
