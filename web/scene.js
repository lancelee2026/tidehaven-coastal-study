import * as T from 'three';
import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js';
import {ocean} from './water.js';
import {attachTreeLevels} from './tree-distance.js';
import {groundSurface} from './ground-material.js';
import {botany} from './botany.js';
import {wetWindows,firebox,legacyRain} from './weather.js';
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
 const wetGlass=artPass && flags.get('interior')!=='a5';
 const oceanPass=wetGlass && flags.get('interior')!=='a6';
 const outdoorPass=oceanPass && flags.get('interior')!=='a7';
 const detailPass=outdoorPass && flags.get('interior')!=='a8';
 const vegetationPass=detailPass && flags.get('interior')!=='a85';
 const detailModule=detailPass ? import('./details-a85.js') : null;
 const vegetationLoad=vegetationPass ? import('./vegetation-a87.js')
   .then(async module=>({module,data:await module.loadVegetation(models,loader)})) : null;
 const interior=useA3Assets ? Promise.all([
   models.loadAsync('assets/a3-interior.glb'),
   fetch('assets/a3-interior.json').then(r=>r.json())
 ]) : Promise.resolve(null);
 const artLayer=artPass ? Promise.all([
   models.loadAsync('assets/a5-interior.glb'),
   fetch('assets/a5-interior.json').then(r=>r.json())
 ]) : null;
 const lightingA4=useA3Assets && lightingMode!=='a3'
   ? import('./lighting-a4.js').then(async m=>m.createA4Lighting(renderer,wholeHouse,artPass,(await detailModule)?.DETAIL_ASSETS)) : null;
 const a6Load=wetGlass ? import('./windows-a6.js').then(async module=>({module,data:await module.loadA6Windows(models,(await detailModule)?.DETAIL_ASSETS)})) : null;
 const rainLoad=wetGlass ? import('./rain-a6.js') : null;
 const coastLoad=oceanPass ? import('./coast-weather-a7.js').then(m=>m.loadCoastalWeather(loader)) : null;
 const waterLoad=oceanPass ? import('./water-a7.js') : null;
 const outdoorLoad=outdoorPass ? import('./outdoors-a8.js').then(async module=>({module,data:await module.loadOutdoors(loader,models)})) : null;
 const detailsLoad=detailModule?.then(async module=>({module,data:await module.loadDetails(models,loader)}));
 const skies=coastLoad ? coastLoad.then(coast=>coast.skies) : Promise.all([
   loader.loadAsync('assets/clouds.jpg'),loader.loadAsync('assets/squall.jpg')
 ]);
 const [gltf,[sky,squall],waves,survey,defaults,interiorLayer,a4,a5,a6,weatherFX,coast,waterModule,a8,details,vegetation]=await Promise.all([
   models.loadAsync('assets/cove.glb'),skies,loader.loadAsync('assets/wind-waves.png'),fetch('assets/survey.json').then(r=>r.json()),fetch('look.json').then(r=>r.json()),interior,lightingA4,artLayer,a6Load,rainLoad,coastLoad,waterLoad,outdoorLoad,detailsLoad,vegetationLoad]);
 const heights=new Float32Array(await fetch('assets/ground-height.bin').then(r=>r.arrayBuffer()));
 setSurvey(survey.layout,heights);
 const config={...defaults};
 if(!coast)for(const texture of [sky,squall]){
   texture.colorSpace=T.SRGBColorSpace;texture.mapping=T.EquirectangularReflectionMapping;
 }
 scene.background=coast?null:sky;scene.environment=sky;scene.fog=new T.FogExp2(0xb8d6df,.0055);
 // The original glTF labels survive as userData.name.
 if(interiorLayer)applyInteriorLayer(gltf.scene,interiorLayer,'A3');
 if(a5)applyInteriorLayer(gltf.scene,a5,'A5');
 const glassStorm={value:0};
 const cotton=a6?.module.fitA6Textiles(gltf.scene,a6.data,glassStorm);
 const outdoor=a8?.module.mountOutdoors(gltf.scene,a8.data,coast.uniforms,vegetation);
 if(details){
   details.module.fitDetails(gltf.scene,details.data);
   applyInteriorLayer(gltf.scene,[details.data.modelsLayer,details.data.layout],'A8.5');
 }
 vegetation?.module.fitVegetation(gltf.scene,vegetation.data);
 scene.add(gltf.scene);gltf.scene.updateMatrixWorld(true);attachTreeLevels(gltf.scene,a8?29:19);
 const field=vegetation?.data.groundLight;
 const [footAO,groundSun]=await Promise.all([loader.loadAsync('assets/floor-ao.png'),field??a8?.data.shadows??loader.loadAsync('assets/ground-sun.png')]);
 const flora=botany(coast?.uniforms,a8?.data.cutouts,field);
 let porchEnamel,diningEnamel;
 const maxAniso=Math.min(8,renderer.capabilities.getMaxAnisotropy()),materials=new Map(),instances=new Map(),fixtureMaterials=new Set();
 gltf.scene.traverse(o=>{if(!o.isMesh)return;
   let m=o.material;
   if(coast && o.userData.name==='A5 | porch pendant | mesh_1'){
     m=o.material=m.clone();m.name='A7 porch enamel';porchEnamel=m;
   }
   if(details && o.userData.name==='A5 | dining pendant | mesh_1'){
     m=o.material=m.clone();m.name='A85 dining enamel';diningEnamel=m;
   }
   if(m.name==='Ground'){m.map.anisotropy=maxAniso;m=o.material=groundSurface(m,groundSun,flora,coast?.uniforms,a8?.data,Boolean(field));}
   if(/^(?:A87 (?:plant |meadow blades|ivy leaf)|A8 plant |Petal$|Vine$|Meadow$|Blades$|Coastal groundcover$|island_tree_.*leaves$|searsia_lucida_leaves$|fern_02$|shrub_sorrel_01$)/.test(m.name))m=o.material=flora.material(m);
   if(m.name==='Casement glass'){m.depthWrite=false;m.envMapIntensity=.72;o.renderOrder=3;}
   materials.set(m.name,m);o.receiveShadow=true;o.castShadow=!['Casement glass','Ground','Far meadow','Blades','Meadow','Petal'].includes(m.name);
   if(o.userData.a8SmallPlant)o.castShadow=false;
   if(m.name.startsWith('A5 light ')||m.name.startsWith('A85 light ')){o.castShadow=false;fixtureMaterials.add(m);}
   if(m.name==='A5 bedside linen'){m.emissiveMap=m.map;fixtureMaterials.add(m);}
   if(m.name==='curtains_open_fabric_0' && m.transparent){o.renderOrder=4;o.castShadow=false;}
   if(m.name==='Coastal groundcover'){m.transparent=false;m.alphaTest=.36;o.castShadow=false;}
   if(m.alphaTest>0){m.alphaToCoverage=true;m.alphaTest=.44}
   for(const k of ['map','normalMap','roughnessMap','aoMap'])if(m[k])m[k].anisotropy=maxAniso;
   if(o.isInstancedMesh||o.userData.treeLevel||a4?.register(o))return;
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
 if(cotton)for(const [material,weather] of cotton)a6.module.bindCotton(material,weather);
 a4?.bind();
 if(coast){
   const receivers=new Set();
   scene.traverse(o=>{if(o.isMesh && o.material.isMeshStandardMaterial)receivers.add(o.material);});
   for(const material of receivers)waterModule.bindMarineFog(material,coast.uniforms.horizon);
 }
 const sun=new T.DirectionalLight(0xffeed1,2.4);sun.position.set(9.5,16,14);sun.target.position.set(-3,1,-2);
 sun.castShadow=true;Object.assign(sun.shadow.camera,{left:-21,right:21,top:21,bottom:-21,near:1,far:74});sun.shadow.mapSize.set(3072,3072);sun.shadow.normalBias=.022;sun.shadow.bias=-.00021;scene.add(sun,sun.target);
 const hemi=new T.HemisphereLight(0xeaf6ff,0xc9ad85,1.32);scene.add(hemi);
 const warm=[];
 const lampPositions=[[-3.42,3.34,-4.045],[-6.30,4.86,-4.64],[-8.33,3.18,-5.82],[-5,4.78,1.55],[-12.28,3.74,-6.27],[-10.22,3.86,-.51],[-.71,4.12,-5.80]];
 const nightLights=a4?.nightLights;
 const legacyLightIds=['table','dining','hearth','porch','bedside','hall','floor'];
 const legacyLevels=[a4?2.5:4.1,15,10,8.2,11,8,9.5];
 const lampById=new Map();
 for(const [index,position] of (nightLights?.map(p=>p.position)??lampPositions).entries()){
   const p=nightLights?.[index];
   const lamp=new T.PointLight(p?.color??0xffad60,1,p?.aim?3.8:7,2);
   const id=p?.id??legacyLightIds[index];
   lamp.name=id;lampById.set(id,lamp);
   lamp.position.fromArray(position);
   if(vegetation && id==='bedside'){lamp.position.x+=.086;lamp.position.z-=.025;}
   scene.add(lamp);warm.push(lamp);
 }
 if(porchEnamel)waterModule.bindPorchEnamel(porchEnamel,lampById.get('porch').position,details ? .21 : 1);
 if(diningEnamel)waterModule.bindPorchEnamel(diningEnamel,lampById.get('dining').position,.27);
 // The A4 comparison uses its original tabletop emitter position.
 if(a4&&!wholeHouse)warm[0].position.y=3.39;
 // Reflected garden daylight enters the two bedroom windows below the low ceiling.
 const gardenFill=new T.PointLight(0xffe6c5,4.3,4.2,2);
 gardenFill.position.set(-11.26,4.48,-6.83);scene.add(gardenFill);
 const wet=a6?a6.module.windowSurfaces(scene,a6.data,sky,squall,glassStorm,nightLights):wetWindows(scene,survey.layout.panes);
 const fire=details?details.module.hearthFire(scene):firebox(scene);
 const {sea,uniforms}=coast?waterModule.coastalWater(scene,waves,coast,heights,survey.layout.grid,outdoorPass):ocean(waves,sky);
 const backdrop=coast?waterModule.marineBackdrop(scene,uniforms):null;
 if(!coast)scene.add(sea);
 const rideSwell=coast?waterModule.fitLandmark(scene,uniforms):null;
 const rainSystem=weatherFX?weatherFX.outdoorRain(scene,survey.layout.walls,coast?.uniforms):legacyRain(scene,survey.layout.walls);
 const {rain}=rainSystem;
 const glass=materials.get('Glass lamp'),flame=materials.get('vintage_oil_lamp_flame');
 const hearthLamp=lampById.get('hearth');
 const hearthIntensity=artPass?nightLights.find((p,i)=>(p.id??legacyLightIds[i])==='hearth').intensity:10;
 let storm=false,time=0,fixed=capture,stamp=performance.now(),moved=false,shown='';
 function lighting(){
   gardenFill.visible=!storm&&!wholeHouse;
   sillBounce.value=storm||a4?0:.83;
   a4?.setWeather(storm);
   const lining=materials.get('Interior lime');if(lining){lining.emissive.set(0xe6caaa);lining.emissiveIntensity=storm?.003:.055;}
   flora.update(storm,config);
   const coastal=coast?.apply(storm,storm?0:config.sun/2.98);
   scene.environmentIntensity=coastal?.environmentIntensity??(storm?.15:.32);
   if(coastal){
     scene.environment=uniforms.skyMap.value;
     scene.fog.color.copy(uniforms.horizon.value);
     scene.fog.density=coastal.fog;
   }else{
     scene.backgroundIntensity=storm?.65:1.03;
     if(wholeHouse)scene.environment=storm?squall:sky;
     scene.background=storm?squall:sky;uniforms.skyMap.value=storm?squall:sky;
     scene.fog.color.set(storm?0x32475b:0xb6d2dd);scene.fog.density=storm?.016:.0048;
   }
   glassStorm.value=Number(storm);
   if(a6)wet.setWeather(storm);else wet.group.visible=storm;
   outdoor?.setWeather(storm);
   fire.uniforms.night.value=Number(storm);
   sun.color.set(coastal?.sunColor??(storm?0x9cb5e0:0xffeed5));sun.intensity=storm?(wholeHouse?0:.22):config.sun;
   if(coast) sun.position.copy(sun.target.position).addScaledVector(uniforms.sunDirection.value,Math.hypot(12.5,15,16));
   hemi.color.set(coastal?.hemisphereSky??(storm?0x7997b4:0xf2f6fc));
   hemi.groundColor.set(coastal?.hemisphereGround??(storm?0x8b685a:0xc9ad87));hemi.intensity=storm?.53:config.ambient;
   renderer.toneMappingExposure=storm?1.04:config.exposure;
   warm.forEach((l,i)=>{l.visible=storm;l.intensity=storm?(nightLights?.[i].intensity??legacyLevels[i]):0;});
   if(glass){glass.emissive.set(storm?0xffa246:0xffce85);glass.emissiveIntensity=storm?1.25:.12}
   for(const material of fixtureMaterials){
     const linen=material.name==='A5 bedside linen';
     material.emissive.set(linen?0xffe5c8:0xffe2c1);
     const fixture=material.name.startsWith('A85 light ');
     material.emissiveIntensity=storm?(fixture?1.37:coast && material.name==='A5 light porch'?.56:linen?.68:.96):0;
   }
   rain.visible=coast?uniforms.rainStrength.value>0:storm;
   if(!coast){uniforms.storm.value=Number(storm);uniforms.seaTint.value=config.seaTint;}
   button.textContent=storm?'切换晴天 · R':'切换雨夜 · R';
   renderer.shadowMap.needsUpdate=true;
 }
 function setWeather(v){storm=v;lighting()}
 button.onclick=()=>{setWeather(!storm);canvas.focus()};
 const controller=walk(camera,canvas,()=>setWeather(!storm),()=>{if(!moved){moved=true;document.querySelector('aside').style.display='none'}},a8?.data.manifest.obstacles??survey.obstacles);
 function pose(id,play=false){
   const [p,t,fov]=survey.cameras[id],v=(a)=>new T.Vector3(a[0],a[2],-a[1]);
   camera.position.copy(v(p));camera.lookAt(v(t));if(play)camera.position.y=ground(p[0],p[1])+survey.layout.eye;
   camera.fov=play?59:fov;camera.updateProjectionMatrix();shown=id;setWeather(id==='C1');
 }
 pose('A1',!capture);time=capture?16.8:0;
 function draw(){
   if(a6)wet.update(time,camera);else wet.glass.uniforms.uTime.value=time;
   if(storm)rainSystem.update(time,camera);
   fire.uniforms.uTime.value=time;uniforms.clock.value=time;
   rideSwell?.(time);
   if(storm){const f=1+(details?.08:.11)*Math.sin(time*7.8)+(details?.052:.07)*Math.sin(time*11.3);
     hearthLamp.intensity=hearthIntensity*f;
     if(flame)flame.emissiveIntensity=details?1.2:f*1.6;
     if(glass)glass.emissiveIntensity=details?.59:f*1.25;
   }
   a4?.update();
   renderer.render(scene,camera);
 }
 setWeather(true);await renderer.compileAsync(scene,camera);draw();setWeather(false);await renderer.compileAsync(scene,camera);draw();status.hidden=true;document.body.dataset.ready='';
 const frames=[];let sampling=false;
 function animate(now){const dt=Math.max(0,(now-stamp)/1000);stamp=now;controller.step(Math.min(dt,.5));if(!fixed)time+=Math.min(dt,.5);draw();if(sampling&&dt<1)frames.push(dt*1000)}
 function syncVisibility(){stamp=performance.now();controller.keys.clear();renderer.setAnimationLoop(document.hidden?null:animate)}
 document.addEventListener('visibilitychange',syncVisibility);syncVisibility();
 const mask=capture?(await import('./masks.js')).createMask(scene,renderer,camera,sea,wet.group,rain,backdrop):null;
 if(capture||flags.has('probe'))window.slice={mask,
   pose:(id)=>{pose(id);time=16.8;draw()},apply:(values)=>{Object.assign(config,values);lighting();draw()},poseData:()=>({shown,position:camera.position.toArray(),yaw:camera.rotation.y}),
   measure:(on)=>{sampling=on;if(on)frames.length=0;return frames.slice()},
   travelProbe:()=>{const [x,y,z]=camera.position.toArray();const q=camera.quaternion.clone();const sample=(px,py)=>{camera.position.set(px,ground(px,py)+survey.layout.eye,-py);camera.rotation.set(0,0,0);controller.keys.add('KeyW');for(let i=0;i<60;i++)controller.step(1/60);controller.keys.clear();return {from:[px,py],to:[camera.position.x,-camera.position.z],distance:Math.hypot(camera.position.x-px,-camera.position.z-py),eye:camera.position.y}};const report=[sample(-6.48,-1),sample(-4.38,.72),sample(1,-9)];camera.position.set(x,y,z);camera.quaternion.copy(q);return report},
   info:()=>({revision:T.REVISION,css:[innerWidth,innerHeight],buffer:[canvas.width,canvas.height],msaa:renderer.getContext().getContextAttributes().antialias,calls:renderer.info.render.calls,triangles:renderer.info.render.triangles}),
 };
}
boot().catch(e=>{status.textContent='场景载入失败 · '+e.message;console.error(e)});
