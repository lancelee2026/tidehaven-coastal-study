const fs=require('node:fs'),path=require('node:path');
(async()=>{
 const browser=await require('./browser.cjs')(),mode=process.argv[2]||'views',out='review',issues=[];
 try{
  const p=await browser.newPage({viewport:{width:1120,height:630},deviceScaleFactor:1});
  p.on('pageerror',e=>issues.push(e.message));p.on('console',m=>{if(m.type()==='error')issues.push(m.text())});
  await p.goto('http://127.0.0.1:4196/?capture');await p.waitForFunction(()=>window.slice,null,{timeout:90000});await p.waitForTimeout(800);
  async function snap(name){await p.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))));await p.screenshot({path:path.join(out,name+'.png')})}
  if(mode==='search'){
   fs.mkdirSync('review/candidates',{recursive:true});const options=JSON.parse(fs.readFileSync('tools/visual/search.json'));
   await p.evaluate(()=>slice.mask(true));await snap('A1-mask');await p.evaluate(()=>slice.mask(false));
   for(const [i,v] of options.entries()){await p.evaluate(v=>slice.apply(v),v);await snap('candidates/'+i)}
  }else{
   for(const id of (mode==='outside'?['A1','A2','V1']:['A1','A2','B1','C1','V1'])){
    await p.setViewportSize(id==='B1'||id==='C1'?{width:768,height:960}:{width:1120,height:630});
    await p.evaluate(id=>slice.pose(id),id);await snap(id);if(['A1','B1','C1'].includes(id)){await p.evaluate(()=>slice.mask(true));await snap(id+'-mask');await p.evaluate(()=>slice.mask(false))}
   }
   if(mode==='verify'){
    await p.close();
    const live=await browser.newPage({viewport:{width:1440,height:900},deviceScaleFactor:2});
    live.on('pageerror',e=>issues.push(e.message));await live.goto('http://127.0.0.1:4196/?probe');await live.waitForFunction(()=>window.slice,null,{timeout:90000});
    await live.waitForTimeout(650);await live.locator('canvas').click();const before=await live.evaluate(()=>slice.poseData());await live.mouse.move(698,440);await live.evaluate(()=>slice.measure(true));await live.keyboard.down('KeyW');await live.waitForTimeout(2100);await live.keyboard.up('KeyW');await live.keyboard.press('ArrowLeft');
    const check=await live.evaluate(()=>({info:slice.info(),ms:slice.measure(false),walk:slice.travelProbe(),after:slice.poseData(),pointerLocked:!!document.pointerLockElement}));check.before=before;
    if(check.walk.some(w=>Math.abs(w.distance-2)>.01))throw Error('Movement '+JSON.stringify(check.walk));
    fs.writeFileSync('review/play-check.json',JSON.stringify({...check,issues},null,2));console.log(check.info,check.walk,'frame median ms',check.ms.sort((a,b)=>a-b)[Math.floor(check.ms.length/2)]);
   }
  }
  if(issues.length)throw Error(issues.join('\n'));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
