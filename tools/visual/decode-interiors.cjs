const fs=require('node:fs/promises'), path=require('node:path');
const names=process.argv.length>2 ? process.argv.slice(2) : ['coffee-table','braided-oval-rug','flatweave-kilim-rug','sheer-linen-curtains-open','short-hanging-vine','table-lamp','dried-flowers-in-jug'];
(async()=>{
 const browser=await require('./browser.cjs')();
 try{
  const root=path.resolve(__dirname,'../..'), source=path.join(root,'art/library/sources');
  const output=process.env.TIDEHAVEN_DECODE_DIR;
  const textureSize=Number(process.env.TIDEHAVEN_DECODE_TEXTURE_SIZE || 4096);
  if(!Number.isInteger(textureSize)||textureSize<128||textureSize>4096)throw Error('Invalid decode texture size');
  const p=await browser.newPage();
  await p.goto('http://127.0.0.1:'+(process.env.TIDEHAVEN_PORT || 4196)+'/conversion/convert.html');
  await p.waitForFunction(()=>window.decode);
  for(const name of names){
   const pending=p.waitForEvent('download');
   await p.evaluate(([n,size])=>window.decode(n,size),[name,textureSize]);
   await (await pending).saveAs(output ? path.join(output,name+'.glb') : path.join(source,name,'decoded.glb'));
   console.log(name);
  }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
