import * as T from 'three';
import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js';
import {ocean} from './water.js';
import {attachTreeLevels} from './tree-distance.js';
import {groundSurface} from './ground-material.js';
import {botany} from './botany.js';
import {wetWindows,firebox} from './weather.js';
import {bindInteriorDaylight} from './interior-daylight.js';
import {ground,walk,setSurvey} from './walk.js';
const canvas=document.querySelector('canvas'),status=document.querySelector('#loading'),button=document.querySelector('button');
function applyInteriorLayer(scene, [replacement, selection], label){
 const pending=new Set(selection.removeNodes),removed=[];
 scene.traverse(o=>{if(pending.delete(o.userData.name))removed.push(o)});
 if(pending.size)throw Error(label+' is missing '+pending.size+' original mesh labels');
 for(const object of removed)object.removeFromParent();
 scene.add(replacement.scene);
}
async function boot(){
 const flags=new URLSearchParams(location.search),capture=flags.has('capture');
 if(capture)document.body.dataset.capture='';
 const renderer=new T.WebGLRenderer({canvas,antialias:true,alpha:false,powerPreference:'high-performance'});
 renderer.outputColorSpace=T.SRGBColorSpace;renderer.toneMapping=T.ACESFilmicToneMapping;
 renderer.shadowMap.enabled=true;renderer.shadowMap.type=T.PCFShadowMap;renderer.shadowMap.autoUpdate=false;
 const scene=new T.Scene(),camera=new T.PerspectiveCamera(59,1,.055,620);
 function resize(){renderer.setPixelRatio(capture?1.5:Math.min(2,Math.max(1.5,devicePixelRatio)));renderer.setSize(innerWidth,innerHeight,false);camera.aspect=innerWidth/innerHeight;camera.updateProjectionMatrix()}
 onresize=resize;resize();
 const loader=new T.TextureLoader(), models=new GLTFLoader();
 const useA3Assets=flags.get('interior')!=='a';
 const lightingMode=flags.get('lighting');
 const wholeHouse=useA3Assets && lightingMode!=='a3' && lightingMode!=='a4';
 const artPass=wholeHouse && flags.get('interior')!=='a41';
 const interior=useA3Assets ? Promise.all([
   models.loadAsync('assets/a3-interior.glb'),
   fetch('assets/a3-interior.json').then(r=>r.json())
 ]) : Promise.resolve(null);
 const artLayer=artPass ? Promise.all([
   models.loadAsync('assets/a5-interior.glb'),
   fetch('assets/a5-interior.json').then(r=>r.json())
 ]) : null;
 const lightingA4=useA3Assets && lightingMode!=='a3'
   ? import('./lighting-a4.js').then(m=>m.createA4Lighting(renderer,wholeHouse,artPass)) : null;
 const [gltf,sky,waves,survey,defaults,squall,interiorLayer,a4,a5]=await Promise.all([
   models.loadAsync('assets/cove.glb'),loader.loadAsync('assets/clouds.jpg'),loader.loadAsync('assets/wind-waves.png'),fetch('assets/survey.json').then(r=>r.json()),fetch('look.json').then(r=>r.json()),loader.loadAsync('assets/squall.jpg'),interior,lightingA4,artLayer]);
 const heights=await fetch('assets/ground-height.bin').then(r=>r.arrayBuffer());setSurvey(survey.layout,new Float32Array(heights));
 const config={...defaults};sky.colorSpace=T.SRGBColorSpace;sky.mapping=T.EquirectangularReflectionMapping;scene.background=sky;scene.backgroundRotation.y=.0;
 squall.colorSpace=T.SRGBColorSpace;squall.mapping=T.EquirectangularReflectionMapping;scene.environment=sky;scene.fog=new T.FogExp2(0xb8d6df,.0055);
 // The original glTF labels survive as userData.name.
 if(interiorLayer)applyInteriorLayer(gltf.scene,interiorLayer,'A3');
 if(a5)applyInteriorLayer(gltf.scene,a5,'A5');
 scene.add(gltf.scene);gltf.scene.updateMatrixWorld(true);attachTreeLevels(gltf.scene);
 const [footAO,groundSun]=await Promise.all(['floor-ao','ground-sun'].map(n=>loader.loadAsync('assets/'+n+'.png')));
 const flora=botany();
 const maxAniso=Math.min(8,renderer.capabilities.getMaxAnisotropy()),materials=new Map(),instances=new Map(),fixtureMaterials=new Set();
 gltf.scene.traverse(o=>{if(!o.isMesh)return;
   let m=o.material;
   if(m.name==='Ground'){m.map.anisotropy=maxAniso;m=o.material=groundSurface(m,groundSun,flora);}
   if(/^(Petal|Vine|Meadow|Blades|Coastal groundcover|island_tree_.*leaves|searsia_lucida_leaves|fern_02|shrub_sorrel_01)$/.test(m.name))m=o.material=flora.material(m);
   if(m.name==='Casement glass'){m.depthWrite=false;m.envMapIntensity=.72;o.renderOrder=3;}
   materials.set(m.name,m);o.receiveShadow=true;o.castShadow=!['Casement glass','Ground','Far meadow','Blades','Meadow','Petal'].includes(m.name);
   if(m.name.startsWith('A5 light ')){o.castShadow=false;fixtureMaterials.add(m);}
   if(m.name==='A5 bedside linen'){m.emissiveMap=m.map;fixtureMaterials.add(m);}
   if(m.name==='curtains_open_fabric_0' && m.transparent){o.renderOrder=4;o.castShadow=false;}
   if(m.name==='Coastal groundcover'){m.transparent=false;m.alphaTest=.36;o.castShadow=false;}
   if(m.alphaTest>0){m.alphaToCoverage=true;m.alphaTest=.44}
   for(const k of ['map','normalMap','roughnessMap','aoMap'])if(m[k])m[k].anisotropy=maxAniso;
   if(o.userData.treeLevel||a4?.register(o))return;
   const id=o.geometry.uuid+':'+o.material.uuid;
   if(!instances.has(id))instances.set(id,[]);instances.get(id).push(o);
 });
 for(const list of instances.values())if(list.length>2){
   const first=list[0],batch=new T.InstancedMesh(first.geometry,first.material,list.length);
   list.forEach((o,i)=>{batch.setMatrixAt(i,o.matrixWorld);o.removeFromParent()});batch.castShadow=first.castShadow;batch.receiveShadow=true;batch.computeBoundingSphere();scene.add(batch);
 }
 const receivers=[...materials.values()].filter(m=>['Floor','kilim_0','braided_0'].includes(m.name));
 for(const flooring of receivers)flooring.onBeforeCompile=shader=>{
   shader.uniforms.floorAO={value:footAO};
   shader.vertexShader='varying vec3 floorPoint;\n'+shader.vertexShader.replace('#include <worldpos_vertex>', '#include <worldpos_vertex>\n floorPoint=(modelMatrix*vec4(transformed,1.)).xyz;');
   shader.fragmentShader='uniform sampler2D floorAO;varying vec3 floorPoint;\n'+shader.fragmentShader.replace('#include <color_fragment>',`#include <color_fragment>\n vec2 uvAO=vec2((floorPoint.x+${-survey.layout.walls[0]})/${survey.layout.walls[1]-survey.layout.walls[0]},-floorPoint.z/${survey.layout.walls[3]});if(min(uvAO.x,uvAO.y)>=0.&&max(uvAO.x,uvAO.y)<=1.)diffuseColor.rgb*=texture2D(floorAO,uvAO).rrr;`);
 };
 const sillBounce={value:0};
 for(const material of materials.values()) {
   if(material.isMeshStandardMaterial && material.name!=='Casement glass')bindInteriorDaylight(material,sillBounce);
 }
 a4?.bind();
 const sun=new T.DirectionalLight(0xffeed1,2.4);sun.position.set(9.5,16,14);sun.target.position.set(-3,1,-2);
 sun.castShadow=true;Object.assign(sun.shadow.camera,{left:-21,right:21,top:21,bottom:-21,near:1,far:74});sun.shadow.mapSize.set(3072,3072);sun.shadow.normalBias=.022;sun.shadow.bias=-.00021;scene.add(sun,sun.target);
 const hemi=new T.HemisphereLight(0xeaf6ff,0xc9ad85,1.32);scene.add(hemi);
 const warm=[];
 const lampPositions=[[-3.42,3.34,-4.045],[-6.30,4.86,-4.64],[-8.33,3.18,-5.82],[-5,4.78,1.55],[-12.28,3.74,-6.27],[-10.22,3.86,-.51],[-.71,4.12,-5.80]];
 const nightLights=a4?.nightLights;
 for(const [index,position] of lampPositions.entries()){
   const lamp=new T.PointLight(nightLights?.[index].color??0xffad60,1,7,2);
   lamp.position.fromArray(nightLights?.[index].position??position);scene.add(lamp);warm.push(lamp);
 }
 // The A4 comparison uses its original tabletop emitter position.
 if(a4&&!wholeHouse)warm[0].position.y=3.39;
 // Reflected garden daylight enters the two bedroom windows below the low ceiling.
 const gardenFill=new T.PointLight(0xffe6c5,4.3,4.2,2);
 gardenFill.position.set(-11.26,4.48,-6.83);scene.add(gardenFill);
 const wet=wetWindows(scene,survey.layout.panes),fire=firebox(scene);
 const {sea,uniforms}=ocean(waves,sky);scene.add(sea);
 // Rain streaks move in world space. The cottage and the covered patio have dry interiors.
 const pos=[],rand=T.MathUtils.seededRandom;
 rand(916);
 for(let i=0;i<4400;i++){const x=rand()*67-28,z=rand()*84-52,y=rand()*13; if(x>survey.layout.walls[0]-.35&&x<.35&&z> -survey.layout.walls[3]-.35&&z<.35)continue;pos.push(x,y,z,x,y+.20,z+.047);}
 const rg=new T.BufferGeometry();rg.setAttribute('position',new T.Float32BufferAttribute(pos,3));
 const rainMat=new T.ShaderMaterial({transparent:true,depthWrite:false,uniforms:{uTime:{value:0}},vertexShader:`
 uniform float uTime;void main(){vec3 p=position;float anchor=position.y-(gl_VertexID%2==1?.20:0.);p.y=mod(anchor-uTime*7.,13.)+(position.y-anchor);gl_Position=projectionMatrix*modelViewMatrix*vec4(p,1.);}`,fragmentShader:`void main(){gl_FragColor=vec4(.61,.72,.84,.31);}`});
 const rain=new T.LineSegments(rg,rainMat);scene.add(rain);
 const glass=materials.get('Glass lamp'),flame=materials.get('vintage_oil_lamp_flame');
 let storm=false,time=0,fixed=capture,stamp=performance.now(),moved=false,shown='';
 function lighting(){
   gardenFill.visible=!storm&&!wholeHouse;
   sillBounce.value=storm||a4?0:.83;
   a4?.setWeather(storm);
   const lining=materials.get('Interior lime');if(lining){lining.emissive.set(0xe6caaa);lining.emissiveIntensity=storm?.003:.055;}
   flora.update(storm,config);
   scene.backgroundIntensity=storm?.65:1.03;scene.environmentIntensity=storm?.15:.32;
   if(wholeHouse)scene.environment=storm?squall:sky;
   scene.background=storm?squall:sky;uniforms.skyMap.value=storm?squall:sky;wet.group.visible=storm;fire.uniforms.night.value=Number(storm);scene.fog.color.set(storm?0x32475b:0xb6d2dd);scene.fog.density=storm?.016:.0048;
   sun.color.set(storm?0x9cb5e0:0xffeed5);sun.intensity=storm?(wholeHouse?0:.22):config.sun;
   hemi.color.set(storm?0x7997b4:0xf2f6fc);hemi.groundColor.set(storm?0x8b685a:0xc9ad87);hemi.intensity=storm?.53:config.ambient;
   renderer.toneMappingExposure=storm?1.04:config.exposure;
   warm.forEach((l,i)=>{l.visible=storm;l.intensity=storm?(nightLights?.[i].intensity??[a4?2.5:4.1,15,10,8.2,11,8,9.5][i]):0;});
   if(glass){glass.emissive.set(storm?0xffa246:0xffce85);glass.emissiveIntensity=storm?1.25:.12}
   for(const material of fixtureMaterials){
     const linen=material.name==='A5 bedside linen';
     material.emissive.set(linen?0xffe5c8:0xffe2c1);
     material.emissiveIntensity=storm?(linen?.68:.96):0;
   }
   rain.visible=storm;uniforms.storm.value=Number(storm);uniforms.seaTint.value=config.seaTint;button.textContent=storm?'切换晴天 · R':'切换雨夜 · R';
   renderer.shadowMap.needsUpdate=true;
 }
 function setWeather(v){storm=v;lighting()}
 button.onclick=()=>{setWeather(!storm);canvas.focus()};
 const controller=walk(camera,canvas,()=>setWeather(!storm),()=>{if(!moved){moved=true;document.querySelector('aside').style.display='none'}},survey.obstacles);
 function pose(id,play=false){
   const [p,t,fov]=survey.cameras[id],v=(a)=>new T.Vector3(a[0],a[2],-a[1]);
   camera.position.copy(v(p));camera.lookAt(v(t));if(play)camera.position.y=ground(p[0],p[1])+survey.layout.eye;
   camera.fov=play?59:fov;camera.updateProjectionMatrix();shown=id;setWeather(id==='C1');
 }
 pose('A1',!capture);time=capture?16.8:0;
 function draw(){wet.glass.uniforms.uTime.value=time;fire.uniforms.uTime.value=time;uniforms.clock.value=time;rainMat.uniforms.uTime.value=time;
   if(storm){const f=1+.11*Math.sin(time*7.8)+.07*Math.sin(time*11.3);warm[2].intensity=(artPass?nightLights[2].intensity:10)*f;if(flame)flame.emissiveIntensity=f*1.6;glass.emissiveIntensity=f*1.25;}
   a4?.update();
   renderer.render(scene,camera);
 }
 setWeather(true);await renderer.compileAsync(scene,camera);draw();setWeather(false);await renderer.compileAsync(scene,camera);draw();status.hidden=true;document.body.dataset.ready='';
 const frames=[];let sampling=false;
 function animate(now){const dt=Math.max(0,(now-stamp)/1000);stamp=now;controller.step(Math.min(dt,.5));if(!fixed)time+=Math.min(dt,.5);draw();if(sampling&&dt<1)frames.push(dt*1000)}
 function syncVisibility(){stamp=performance.now();controller.keys.clear();renderer.setAnimationLoop(document.hidden?null:animate)}
 document.addEventListener('visibilitychange',syncVisibility);syncVisibility();
 const mask=capture?(await import('./masks.js')).createMask(scene,renderer,camera,sea,wet.group,rain):null;
 if(capture||flags.has('probe'))window.slice={mask,
   pose:(id)=>{pose(id);time=16.8;draw()},apply:(values)=>{Object.assign(config,values);lighting();draw()},poseData:()=>({shown,position:camera.position.toArray(),yaw:camera.rotation.y}),
   measure:(on)=>{sampling=on;if(on)frames.length=0;return frames.slice()},
   travelProbe:()=>{const [x,y,z]=camera.position.toArray();const q=camera.quaternion.clone();const sample=(px,py)=>{camera.position.set(px,ground(px,py)+survey.layout.eye,-py);camera.rotation.set(0,0,0);controller.keys.add('KeyW');for(let i=0;i<60;i++)controller.step(1/60);controller.keys.clear();return {from:[px,py],to:[camera.position.x,-camera.position.z],distance:Math.hypot(camera.position.x-px,-camera.position.z-py),eye:camera.position.y}};const report=[sample(-6.48,-1),sample(-4.38,.72),sample(1,-9)];camera.position.set(x,y,z);camera.quaternion.copy(q);return report},
   info:()=>({revision:T.REVISION,css:[innerWidth,innerHeight],buffer:[canvas.width,canvas.height],msaa:renderer.getContext().getContextAttributes().antialias,calls:renderer.info.render.calls,triangles:renderer.info.render.triangles}),
 };
}
boot().catch(e=>{status.textContent='场景载入失败 · '+e.message;console.error(e)});
