import * as T from 'three';
const sm=(a,b,x)=>{const t=Math.min(1,Math.max(0,(x-a)/(b-a)));return t*t*(3-2*t)};
export function shore(y){return 8.7+3.3*Math.sin(y*.104-.30)+1.7*Math.sin(y*.245+.4)+13*Math.exp(-(((y-37)/10)**2))+27*Math.exp(-(((y+78)/19)**2))}
let layout,heights;
export function setSurvey(plan,values){layout=plan;heights=values}
function terrain(x,y){
  const [xmin,xmax,ymin,ymax,nx,ny]=layout.grid;
  const u=T.MathUtils.clamp((x-xmin)*(nx-1)/(xmax-xmin),0,nx-1.000001),v=T.MathUtils.clamp((y-ymin)*(ny-1)/(ymax-ymin),0,ny-1.000001);
  const i=Math.floor(u),j=Math.floor(v),s=u-i,t=v-j,k=j*nx+i;
  const a=heights[k],b=heights[k+1],c=heights[k+nx+1],d=heights[k+nx];
  return a+(s>=t?s*(b-a)+t*(c-b):s*(c-d)+t*(d-a));
}
export function ground(x,y){
  const [w,e,s,n]=layout.walls;
  if(x>w-.095&&x<e+.095&&y>=s-.098&&y<n+.095)return 2.68;
  if(x>-8.135&&x<-3.965&&y>=-3.055&&y<-.097)return 2.68;
  const z=terrain(x,y);
  if(x>-7.39&&x<-5.83&&y>-3.70&&y<=-3.055)return Math.max(z,2.68+.34*(y+3.055));
  return z;
}
export function walk(camera,canvas,onWeather,onMove,obstacles=[]){
  const keys=new Set();let drag=false;const euler=new T.Euler(0,0,0,'YXZ'),speed=2;
  function look(dx,dy){euler.setFromQuaternion(camera.quaternion,'YXZ');euler.y-=dx*.0021;euler.x=T.MathUtils.clamp(euler.x-dy*.0021,-1.45,1.44);camera.quaternion.setFromEuler(euler)}
  const codes=['KeyW','KeyA','KeyS','KeyD','ArrowLeft','ArrowRight','ArrowUp','ArrowDown'];
  onkeydown=e=>{if(codes.includes(e.code)){e.preventDefault();keys.add(e.code);onMove()}if(e.code==='KeyR'&&!e.repeat)onWeather()};
  onkeyup=e=>keys.delete(e.code);onblur=()=>{keys.clear();drag=false};
  canvas.onpointerdown=e=>{if(e.pointerType==='mouse'){drag=true;if(document.pointerLockElement!==canvas)canvas.requestPointerLock?.()?.catch(()=>{});}onMove()};
  onpointerup=()=>{drag=false};onmousemove=e=>{if(document.pointerLockElement===canvas||drag)look(e.movementX,e.movementY)};
  function blocked(x,y){
    if(x<-24||x>shore(y)+3||y< -30||y>53)return true;
    const r=.19;
    if(obstacles.some(([px,py,rx,ry])=>((x-px)/(rx+r))**2+((y-py)/(ry+r))**2<1))return true;
    return layout.blocks.some(([a,b,c,d])=>x>a-r&&x<b+r&&y>c-r&&y<d+r);
  }
  function step(dt){
    const f=Number(keys.has('KeyW')||keys.has('ArrowUp'))-Number(keys.has('KeyS')||keys.has('ArrowDown'));
    const s=Number(keys.has('KeyD'))-Number(keys.has('KeyA'));
    if(keys.has('ArrowLeft')||keys.has('ArrowRight'))look((Number(keys.has('ArrowRight'))-Number(keys.has('ArrowLeft')))*dt*680,0);
    if(!f&&!s)return;
    euler.setFromQuaternion(camera.quaternion,'YXZ');const a=euler.y,scale=speed*dt/Math.max(1,Math.hypot(s,f));
    const dx=(s*Math.cos(a)-f*Math.sin(a))*scale,dy=(f*Math.cos(a)+s*Math.sin(a))*scale;
    // Substeps preserve wall collisions at low frame rates while distance remains time based.
    const steps=Math.max(1,Math.ceil(scale/.085));
    for(let i=0;i<steps;i++){
      if(!blocked(camera.position.x+dx/steps,-camera.position.z))camera.position.x+=dx/steps;
      if(!blocked(camera.position.x,-camera.position.z+dy/steps))camera.position.z-=dy/steps;
    }
    camera.position.y=ground(camera.position.x,-camera.position.z)+layout.eye;
  }
  return {step,keys,look};
}
