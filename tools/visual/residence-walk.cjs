const fs=require('node:fs/promises'),path=require('node:path'),os=require('node:os');
(async()=>{
 const browser=await require('./browser.cjs')();
 try{
  const out=await fs.mkdtemp(path.join(os.tmpdir(),'tidehaven-residence-'));
  const page=await browser.newPage({viewport:{width:1000,height:706}});
  const errors=[];page.on('pageerror',e=>errors.push(e.message));page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
  // Instrument only this local inspection tab. The public page uses its ordinary entry point.
  await page.route('**/walk.js',async r=>{
    const res=await r.fetch();await r.fulfill({response:res,body:(await res.text()).replace('return {step,keys,look};','return {step,keys,look,blocked};')});
  });
  await page.route('**/scene.js',async r=>{
    const res=await r.fetch();await r.fulfill({response:res,body:(await res.text()).replace("const frames=[];",'window.inspection={camera,controller,draw,survey,scene};const frames=[];')});
  });
  await page.goto('http://127.0.0.1:4196/');
  await page.waitForFunction(()=>window.inspection,null,{timeout:120000});
  await page.locator('canvas').click();await page.keyboard.down('KeyW');await page.waitForTimeout(200);await page.keyboard.up('KeyW');
  const walkTo=async(x,y)=>{
    const result=await page.evaluate(async ([tx,ty])=>{
      const {camera:c,controller:w,draw}=window.inspection;
      const quantum=.16,sx=c.position.x,sy=-c.position.z,queue=[[0,0]],previous=new Map([['0,0',null]]);
      let destination=null;
      for(let front=0;front<queue.length;front++){
        const current=queue[front], [i,j]=current;
        if(Math.hypot(sx+i*quantum-tx,sy+j*quantum-ty)<quantum*.8){destination=current;break}
        for(const [di,dj] of [[0,1],[1,0],[0,-1],[-1,0],[1,1],[1,-1],[-1,1],[-1,-1]]){
          const a=i+di,b=j+dj,k=a+','+b,px=sx+a*quantum,py=sy+b*quantum;
          if(previous.has(k)||px< -20||px>12||py< -17||py>20||w.blocked(px,py))continue;
          if(di&&dj&&(w.blocked(px,sy+j*quantum)||w.blocked(sx+i*quantum,py)))continue;
          queue.push([a,b]);previous.set(k,current);
        }
      }
      if(!destination)throw Error('No walking route to '+[tx,ty]+' from '+[sx,sy]);
      const steps=[];for(let v=destination;v;v=previous.get(v.join(',')))steps.push(v);
      let counter=0;
      for(const [i,j] of steps.reverse()){
        const dx=sx+i*quantum-c.position.x,dy=sy+j*quantum+c.position.z;
        const distance=Math.hypot(dx,dy);if(distance<.001)continue;
        c.rotation.order='YXZ';c.rotation.set(0,Math.atan2(-dx,dy),0);
        w.keys.add('KeyW');w.step(distance/2);w.keys.delete('KeyW');
        if(++counter%10===0)await new Promise(requestAnimationFrame);
      }
      draw();return [c.position.x,-c.position.z,c.position.y];
    },[x,y]);
    if(Math.hypot(result[0]-x,result[1]-y)>.21)throw Error('Blocked '+JSON.stringify({x,y,result}));
    console.log('walked to',x,y);
  };
  async function view(name,x,y,z){await page.evaluate(([x,y,z])=>{const s=inspection;s.camera.lookAt(x,z,-y);s.draw()},[x,y,z]);await page.waitForTimeout(130);await page.screenshot({path:path.join(out,name+'.jpg'),quality:85})}
  if(process.argv[2]==='asset-pilots'){
    if(!process.env.DOOR_ONLY){await walkTo(2.33,-8.10);await view('rocks',4.03,-7.88,.22);}
    await walkTo(-6.48,-3.32);await walkTo(-6.48,.71);
    await walkTo(-6.30,1.36);await view('lever-open-side',-6.97,.91,3.7);
    await walkTo(-7.52,1.24);await view('lever-other-side',-6.97,.91,3.7);
    if(!process.env.DOOR_ONLY){
      await walkTo(-5.17,2.97);await view('dining-chairs',-6.39,4.82,3.40);
      await walkTo(-5.2,5.64);await walkTo(-8.35,3.69);await walkTo(-9.69,3.72);
    }
    if(errors.length)throw Error(errors.join('\n'));
    console.log(out);return;
  }
  if(process.argv[2]==='interior-a'){
    await walkTo(-6.48,-3.32);await walkTo(-6.48,.71);await walkTo(-5.05,1.80);
    await view('living-a',-1.70,3.88,3.70);
    await walkTo(-4.66,3.32);if(!process.env.DETAIL_ONLY)await view('living-library',-.35,.85,3.96);
    await walkTo(-4.66,5.37);await view('runner-a',-6.29,4.64,3.40);
    await walkTo(-8.35,3.69);await walkTo(-9.69,3.72);await walkTo(-8.35,3.69);
    await page.keyboard.press('KeyR');
    if(!(await page.locator('button').textContent()).includes('晴天'))throw Error('Rain-night switch did not apply');
    if(errors.length)throw Error(errors.join('\n'));
    console.log(out);return;
  }
  if(process.argv[2]==='living'){
    await walkTo(-6.48,-3.32);await walkTo(-6.48,.71);await walkTo(-5.57,1.50);
    if(!process.env.DETAIL_ONLY)await view('living',-1.61,4.35,3.65);
    await walkTo(-4.56,3.36);await view('textiles',-1.27,3.45,3.21);
    await walkTo(-5.20,5.64);await view('kitchen',-3.42,6.85,3.83);
    await walkTo(-8.35,3.69);await walkTo(-9.69,3.72);await walkTo(-8.35,3.69);
    await page.keyboard.press('KeyR');
    if(!(await page.locator('button').textContent()).includes('晴天'))throw Error('Rain-night switch did not apply');
    if(errors.length)throw Error(errors.join('\n'));
    console.log(out);return;
  }
  if(process.argv[2]==='bedroom'){
    await walkTo(-6.48,-3.32);await walkTo(-6.48,.71);await walkTo(-8.35,3.69);await walkTo(-9.69,3.72);
    await view('bedroom',-11.28,5.87,3.65);
    await walkTo(-8.35,3.69);await walkTo(-4.45,2.18);await view('kitchen',-3.9,6.83,3.91);
    await page.keyboard.press('KeyR');await view('night',-6.25,5,3.7);
    if(errors.length)throw Error(errors.join('\n'));
    console.log(out);return;
  }
  await walkTo(-3,-6);await view('porch',-6,-1.2,4.15);
  await walkTo(-9.7,-4.4);await view('root',-11.3,-3.45,2.9);
  await walkTo(-14,.2);await walkTo(-14,8.5);await walkTo(.75,8.5);
  await walkTo(1.35,3.88);await view('inward',-4.1,4.55,3.78);
  await walkTo(-6.48,-3.32);await walkTo(-6.48,.71);await walkTo(-5.9,1.5);
  await view('living',-2.22,4.42,3.72);
  await walkTo(-8.35,3.69);await walkTo(-9.69,3.72);await view('bedroom',-11.28,5.87,3.65);
  await walkTo(-9.71,4.63);await walkTo(-8.37,3.70);await walkTo(-4.03,2.14);
  await walkTo(-.74,1.91);await view('outward',44,30,3.14);
  await page.keyboard.press('KeyR');await page.waitForTimeout(180);await view('night',28,17.2,3.33);
  if(errors.length)throw Error(errors.join('\n'));
  console.log(out)
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
