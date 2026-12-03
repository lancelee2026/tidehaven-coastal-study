// Recover the committed T01 meshes with the original Three geometry constructors.
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {createRequire} from 'node:module';
import {mkdirSync, writeFileSync, mkdtempSync, rmSync} from 'node:fs';
import {resolve, join} from 'node:path';
import {tmpdir} from 'node:os';
import {pathToFileURL} from 'node:url';

const [history, moduleRoot, output] = process.argv.slice(2);
if (!output) throw Error('Usage: node recover_g08_coast.mjs <HS09-Tidehaven> <blue-hour app> <Godot asset output>');
const revision = '95d766ba8e51bf6cc111c126832e98349aebce28';
const gitShow = path => execFileSync('git', ['-C', history, 'show', `${revision}:${path}`]);
const coast = gitShow('t01/coast-art.js');
const geo = gitShow('t01/geo.js');
const req = createRequire(join(resolve(moduleRoot),'package.json'));
const {build} = req('esbuild');
globalThis.FileReader = class {
  readAsArrayBuffer(blob) {
    blob.arrayBuffer().then(result => { this.result = result; this.onloadend(); });
  }
};
const source = geo.toString() + '\n' + coast.toString().replace(/^import .*'\.\/geo\.js'\n/m, '') + `
import {GLTFExporter} from 'three/addons/exporters/GLTFExporter.js';
export async function extract() {
  // Recover the geometry and original material factors. Image assets are
  // assigned by the native material profile after independent license checks.
  T.TextureLoader.prototype.load = function(path) {
    const texture = new T.Texture();
    texture.name = path;
    return texture;
  };
  const materials = palette(null);
  const scene = new T.Scene();
  const root = new T.Group();
  root.name = 'T01CoastalTransit';
  scene.add(root);
  const parts = [
    ['Lighthouse', lighthouse, new T.Vector3(13, ground(13, 48), 48)],
    ['Quay', quay, new T.Vector3(8, 9, 54)],
    ['Dinghy', dinghy, new T.Vector3(0, 0, 0)],
  ];
  for (const [name, construct, pivot] of parts) {
    const asset = new T.Group();
    asset.name = name;
    root.add(asset);
    construct(asset, materials);
    asset.children[0].position.sub(pivot);
  }
  const rendered = new Set();
  root.traverse(o => {
    if (!o.isMesh || rendered.has(o.material)) return;
    rendered.add(o.material);
    const m=o.material;
    const known = Object.entries(materials).find(([, value]) => value === m);
    const deck = materials.decking.indexOf(m);
    m.name = (known ? known[0] : deck < 0 ? 'paint' : 'decking' + deck);
    for (const k of ['map','normalMap']) m[k] = null;
  });
  return new GLTFExporter().parseAsync(scene,{binary:true});
}`;
const {text} = (await build({
  stdin:{contents:source,resolveDir:resolve(moduleRoot),sourcefile:'t01-coastal-godot.mjs'},
  write:false, bundle:true, platform:'node', format:'esm',
})).outputFiles[0];
const scratch = mkdtempSync(join(tmpdir(), 'tidehaven-g08-'));
let glb;
try {
  const bundle=join(scratch,'export.mjs');
  writeFileSync(bundle,text);
  const {extract}=await import(pathToFileURL(bundle).href);
  glb=Buffer.from(await extract());
} finally {
  rmSync(scratch,{recursive:true,force:true});
}
mkdirSync(output,{recursive:true});
writeFileSync(join(output,'t01-coastal-transit.glb'),glb);
const paths=['t01/coast-art.js','t01/geo.js','t01/world-driver.js','t01/art/sources.json',
 'qa/t01/02-lighthouse.jpg','qa/t01/03-pier.jpg','qa/t01/04-boat.jpg','qa/t01/07-cargo.jpg','qa/t01/route.json'];
const hash = value => createHash('sha256').update(value).digest('hex');
writeFileSync(join(output,'t01-coastal-transit.source.json'),JSON.stringify({
  revision,coordinates:'Y up, original metre scale. Quay rebased at [8,9,54].',
  assets:paths.map(path=>({path,sha256:hash(gitShow(path))})), runtimeSha256:hash(glb),
},null,2)+'\n');
