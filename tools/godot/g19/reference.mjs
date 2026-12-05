// Inputs: frozen Reef Canyon source directory, installed blue-hour package, pinned T01 geo.js.
import fs from 'node:fs';
import {createRequire} from 'node:module';
import path from 'node:path';
import crypto from 'node:crypto';
const [reef,app,geo]=process.argv.slice(2).map(a=>path.resolve(a));
const require=createRequire(path.join(app,'package.json'));
const source=fs.readFileSync(path.join(reef,'open-water.ts'),'utf8');
const sha=crypto.createHash('sha256').update(source).digest('hex');
if(sha!=='b323cf7475e990515c96b9ed456192a40fd10c46b0b79e946dc02c64dcac9924')throw Error('Unexpected open-water.ts');
const bundle=require('esbuild').buildSync({stdin:{contents:source+'\nexport {field};',loader:'ts',resolveDir:reef},nodePaths:[path.join(app,'node_modules'),path.resolve(app,'../../node_modules')],bundle:true,platform:'node',format:'esm',write:false});
const ocean=await import('data:text/javascript;base64,'+Buffer.from(bundle.outputFiles[0].contents).toString('base64'));
const coast=await import('data:text/javascript;base64,'+fs.readFileSync(geo).toString('base64'));
const points=[[0,0],[.8,38],[.8,46.8],[.8,58],[-32,32],[31.999,32.001],[-32.001,-31.999],[524288.125,-190001.25],...Array.from({length:24},(_,i)=>[(i-12)*18.532,(i%7-3)*29.719])];
const tiles=[[0,1],[-1,1],[0,0],[-1,-1],[3,-2],[-9,-11],[51,38],[-224,147],[7,9],[5,-5]].map(([x,z])=>{
 const g=ocean.bedTile(x,z);
 return {x,z,oasis:ocean.oasisForTile(x,z)??{},plants:ocean.sectorPlants(x,z),vertices:[0,32,1088,477].map(i=>[i,...['position','normal','uv'].flatMap(k=>Array.from(g.attributes[k].array.slice(i*g.attributes[k].itemSize,(i+1)*g.attributes[k].itemSize)))])};
});
const out='godot/experiments/g19/';
fs.writeFileSync(out+'reference.json',JSON.stringify({sha,points:points.map(([x,z])=>[x,z,ocean.hash(x,z)*2**32,ocean.field(x,z),ocean.bedVertex(x,z),ocean.bedHeight(x,z)]),tiles}));
// T01 coast-art only drew triangles reaching Y6.9. Extend the toe from
// that actual contour, instead of inheriting the unrendered island undersides.
const size=181, grid=Buffer.alloc(size*size*4),shore=[];
for(let z=28;z<=116;z++)for(let x=-44;x<=44;x++){
 const h=coast.ground(x,z);
 if(h>=6.9 && [[0,-1],[0,1],[-1,0],[1,0]].some(([dx,dz])=>coast.ground(x+dx,z+dz)<6.9))
  shore.push([x,z,h]);
}
for(let j=0;j<size;j++)for(let i=0;i<size;i++){
 const x=i-90,z=j-20,h=coast.ground(x,z),bed=ocean.bedVertex(x,z);
 let y=h;
 if(h<6.9){
  let nearest=Infinity;
  for(const [sx,sz,sh] of shore)nearest=Math.min(nearest,Math.hypot(x-sx,z-sz)+(6.9-sh)*.35);
  const d=Math.max(0,nearest);
  const shelf=6.9-.28*d-.006*d*d;
  // Smooth upper envelope joins the original reef with no carved trench.
  const k=2, overlap=Math.max(k-Math.abs(shelf-bed),0);
  y=Math.max(shelf,bed)+overlap*overlap/(4*k);
 }
 grid.writeFloatLE(y,4*(j*size+i));
}
fs.writeFileSync(out+'t01-ground.bin',grid);

// Reuse surveyed silhouettes. Bake unit rocks only; placement and collision are coordinate driven.
const landscape=fs.readFileSync(path.join(reef,'landscape.ts'),'utf8');
const {outputFiles}=require('esbuild').buildSync({stdin:{contents:landscape+'\nexport {rockSolid,rockMesh};',loader:'ts',resolveDir:reef},nodePaths:[path.join(app,'node_modules'),path.resolve(app,'../../node_modules')],bundle:true,platform:'node',format:'esm',write:false});
const rocks=await import('data:text/javascript;base64,'+Buffer.from(outputFiles[0].contents).toString('base64'));
const chunks=[];
for(let seed=0;seed<4;seed++){
 const solid=rocks.rockSolid(0,0,1,1,1,0,seed);
 solid.center.set(0,0,0); solid.gradeX=solid.gradeZ=0;
 const g=rocks.rockMesh(solid,seed,5), head=Buffer.alloc(8);
 head.writeUInt32LE(g.attributes.position.count); head.writeUInt32LE(g.index.count,4);
 chunks.push(head,...['position','normal','uv'].map(k=>Buffer.from(g.attributes[k].array.buffer)),Buffer.from(Uint32Array.from(g.index.array).buffer));
}
fs.writeFileSync(out+'reef-profiles.bin',Buffer.concat(chunks));
