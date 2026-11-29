const path=require('node:path');
(async()=>{const b=await require('./browser.cjs')();try{const p=await b.newPage();p.on('console',m=>{if(m.type()==='error')console.error(m.text())});await p.goto('http://127.0.0.1:4196/conversion/convert.html');await p.waitForFunction(()=>window.decode);
for(const name of ['corner-sofa','open-book','cappuccino-cup-and-saucer','folded-wool-throw','potted-houseplant','blue-enamel-coffee-pot']){
 const dl=p.waitForEvent('download',{timeout:80000});await p.evaluate(n=>window.decode(n),name);await (await dl).saveAs(path.join('art/source/props',name+'.glb'));console.log(name);
}}finally{await b.close()}})();
