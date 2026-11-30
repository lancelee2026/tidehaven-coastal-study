const fs=require('node:fs/promises'), path=require('node:path');
const names=process.argv.length>2 ? process.argv.slice(2) : ['coffee-table','braided-oval-rug','flatweave-kilim-rug','sheer-linen-curtains-open','short-hanging-vine','table-lamp','dried-flowers-in-jug'];
(async()=>{
 const browser=await require('./browser.cjs')();
 try{
  const root=path.resolve(__dirname,'../..'), source=path.join(root,'art/library/sources');
  const p=await browser.newPage();
  await p.goto('http://127.0.0.1:'+(process.env.TIDEHAVEN_PORT || 4196)+'/conversion/convert.html');
  await p.waitForFunction(()=>window.decode);
  for(const name of names){
   const pending=p.waitForEvent('download');
   await p.evaluate(n=>window.decode(n,4096),name);
   await (await pending).saveAs(path.join(source,name,'decoded.glb'));
   console.log(name);
  }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
