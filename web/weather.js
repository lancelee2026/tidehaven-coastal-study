import * as T from 'three';
export function legacyRain(scene, walls){
 const pos=[],rand=T.MathUtils.seededRandom;
 rand(916);
 for(let i=0;i<4400;i++){
  const x=rand()*67-28,z=rand()*84-52,y=rand()*13;
  if(x>walls[0]-.35&&x<.35&&z>-walls[3]-.35&&z<.35)continue;
  pos.push(x,y,z,x,y+.20,z+.047);
 }
 const geometry=new T.BufferGeometry();
 geometry.setAttribute('position',new T.Float32BufferAttribute(pos,3));
 const material=new T.ShaderMaterial({transparent:true,depthWrite:false,uniforms:{uTime:{value:0}},vertexShader:`
 uniform float uTime;void main(){vec3 p=position;float anchor=position.y-(gl_VertexID%2==1?.20:0.);p.y=mod(anchor-uTime*7.,13.)+(position.y-anchor);gl_Position=projectionMatrix*modelViewMatrix*vec4(p,1.);}`,fragmentShader:`void main(){gl_FragColor=vec4(.61,.72,.84,.31);}`});
 const rain=new T.LineSegments(geometry,material);scene.add(rain);
 return {rain,update:time=>{material.uniforms.uTime.value=time}};
}
export function wetWindows(scene,panes){
 const glass=new T.ShaderMaterial({uniforms:{uTime:{value:0}},transparent:true,depthWrite:false,side:T.DoubleSide,
 vertexShader:`varying vec2 v;void main(){v=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:`varying vec2 v;uniform float uTime;
 float hash(float x){return fract(sin(x*127.53)*438.76);}
 void main(){
 vec2 p=v*vec2(135.,4.);float k=floor(p.x);
 float drift=.10*sin(p.y*1.9+k);float x=fract(p.x+drift)-.5;float t=fract(p.y+uTime*(.10+.23*hash(k))+hash(k+18.));
 float band=exp(-x*x*133.)*exp(-t*8.);
 float dotlet=exp(-x*x*85.-(t-.06)*(t-.06)*3100.);
 float a=(band*.38+dotlet*.73)*smoothstep(.12,.24,hash(k+7.));
 gl_FragColor=vec4(.61,.75,.92,a+.013);}`});
 const group=new T.Group();for(const [x,y,z,w,h,an] of panes){
  const g=new T.Mesh(new T.PlaneGeometry(w,h),glass);g.position.set(x+.014*Math.sin(an),z,-y+.014*Math.cos(an));g.rotation.y=an;g.renderOrder=5;group.add(g);
 }scene.add(group);return {group,glass};
}
export function firebox(scene){
 const m=new T.ShaderMaterial({side:T.DoubleSide,uniforms:{uTime:{value:0},night:{value:0}},
 vertexShader:`varying vec2 v;void main(){v=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:`varying vec2 v;uniform float uTime,night;
 void main(){float t=uTime;vec3 c=vec3(.026,.020,.017);
 for(int i=0;i<5;i++){float f=float(i),x=.13+f*.18+.035*sin(t*(2.+f*.15)+v.y*7.+f*4.2)*v.y;
 float h=.41+.21*sin(f*3.+t*2.9)+.12*sin(t*5.1+f);
 float d=abs(v.x-x)/(max(.015,.11*(1.-v.y)))+v.y/max(.10,h);
 c+=vec3(1.9,.43,.038)*pow(max(0.,1.1-d*.70),1.7);}
 c+=vec3(.68,.13,.018)*exp(-v.y*10.)*(.45+.3*sin(v.x*24.+t)); gl_FragColor=vec4(c*mix(.25,1.35,night),1.);
 #include <tonemapping_fragment>
 #include <colorspace_fragment>
 }`});
 const fire=new T.Mesh(new T.PlaneGeometry(.66,.50),m);fire.position.set(-8.504,3.18,-5.82);fire.rotation.y=Math.PI/2;scene.add(fire);return m;
}
