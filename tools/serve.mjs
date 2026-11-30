import { createServer } from 'node:http';
import { createReadStream, statSync } from 'node:fs';
import { resolve, extname, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
const root=fileURLToPath(new URL('../web/',import.meta.url));
const port=Number(process.env.TIDEHAVEN_PORT || 4196);
const types={'.html':'text/html; charset=utf-8','.js':'text/javascript','.mjs':'text/javascript','.jpg':'image/jpeg','.png':'image/png','.json':'application/json','.glb':'model/gltf-binary','.wasm':'application/wasm','.webp':'image/webp'};
createServer((req,res)=>{
  try {
    const url=new URL(req.url,'http://localhost');
    const path=resolve(root,'.'+decodeURIComponent(url.pathname==='/'?'/index.html':url.pathname));
    if(!path.startsWith(resolve(root)+sep)||!statSync(path).isFile())throw Error();
    res.writeHead(200,{'Content-Type':types[extname(path)]||'application/octet-stream','Content-Length':statSync(path).size});
    createReadStream(path).pipe(res);
  }catch{res.writeHead(404).end();}
}).listen(port,'127.0.0.1',()=>console.log('http://127.0.0.1:'+port+'/'));
