const fs = require('node:fs/promises');
const launch = require('./browser.cjs');

const origin=process.argv[2]??'http://127.0.0.1:4210';
const output=process.argv[3]??'/tmp/tidehaven-te03-stress.json';

(async ()=>{
  const browser=await launch();
  const rows=[];
  try {
    for (const count of [1,5,10,20]) {
      const page=await browser.newPage({viewport:{width:1280,height:720},deviceScaleFactor:1});
      await page.goto(origin+'/te01.html?world=cafe&inspect=1');
      await page.waitForFunction(()=>window.te01, null, {timeout:90000});
      const row=await page.evaluate(async count=>{
        const T=await import('three');
        const {world,scene,camera,renderer,effects,draw}=window.te01;
        renderer.setAnimationLoop(null);
        const started=performance.now();
        const buildings=[world.group];
        for(let i=1;i<count;i++){
          const clone=world.group.clone(true);
          clone.getObjectByName(effects.water.name)?.removeFromParent();
          clone.getObjectByName(effects.rain.name)?.removeFromParent();
          const near = i%2 === 0;
          clone.position.set(near ? ((i/2)%5)*10 : 225+i*10,0,-Math.floor(i/10)*11);
          scene.add(clone);
          buildings.push(clone);
        }
        const assemblyMs=performance.now()-started;
        camera.position.set(18,22,38);
        camera.lookAt(18,0,-5);
        camera.updateMatrixWorld(true);
        scene.updateMatrixWorld(true);
        const frustum=new T.Frustum().setFromProjectionMatrix(
          new T.Matrix4().multiplyMatrices(camera.projectionMatrix,camera.matrixWorldInverse));
        const visible = buildings.filter(item=>frustum.intersectsSphere(
          new T.Sphere(new T.Vector3().setFromMatrixPosition(item.matrixWorld),6))).length;
        let retainedMeshes=0;
        for (const item of buildings) item.traverse(o=>{if(o.isMesh)retainedMeshes++;});
        const submit=[],raf=[];
        for(let i=0;i<24;i++) { await new Promise(requestAnimationFrame);draw(); }
        let previous=await new Promise(requestAnimationFrame);
        const start=previous;
        while(previous-start<5000) {
          const current=await new Promise(requestAnimationFrame);
          raf.push(current-previous);
          previous=current;
          const t=performance.now();
          draw();
          submit.push(performance.now()-t);
        }
        const p95=samples=>samples.sort((a,b)=>a-b)[Math.floor((samples.length-1)*.95)];
        const memory=renderer.info.memory;
        return {count,estimatedVisible:visible,estimatedOffscreen:count-visible,retainedMeshes,assemblyMs,
          samples:raf.length,elapsed:previous-start,rafP95Ms:p95(raf),submitP95Ms:p95(submit),
          draws:renderer.info.render.calls,triangles:renderer.info.render.triangles,textures:memory.textures,
          geometries:memory.geometries,probeBytes:window.te01.region.bytes};
      },count);
      await page.close();
      rows.push(row);
      console.log(JSON.stringify(row));
    }
    await fs.writeFile(output,JSON.stringify({
      test:'coastal GLB geometry clones, shared material, sun and single field; no per-building GI, fixtures or scheduling',
      resolution:[1280,720], dpr:1, weather:'day',rows},null,2)+'\n');
  } finally {await browser.close();}
})().catch(err=>{console.error(err);process.exitCode=1;});
