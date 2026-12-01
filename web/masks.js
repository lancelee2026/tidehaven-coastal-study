// Diagnostic-only palette. Each solid colour labels the nearest visible surface.
import * as T from 'three';
const labels={sky:1,sea:2,shallows:3,sand:4,grass:5,leaf:6,flower:7,wall:8,wood:9,cloth:10,floor:11,lamps:12,rock:13};
export function createMask(scene,renderer,camera,sea,wet,rain,backdrop){
 const copies=new Map(),hidden=[],bg=scene.background;
 const classify=(m)=>{
  const n=m.name||'';
  if(n==='Ground')return -1;
  if(n==='Granite'||n==='Footing')return labels.rock;
  if(/Far meadow|Blades|groundcover/i.test(n))return labels.grass;
  if(/canopy|vine|searsia|island_tree.*leaves|fern|Meadow|sorrel/.test(n))return labels.leaf;
  if(n==='Petal')return labels.flower;
  if(n==='Limewash')return labels.wall;
  if(/Oak|Warm wood|Roof lining|Honey/.test(n))return labels.wood;
  if(/Linen|sofa_fabric|velvet|herringbone|Tapestry|throw_blanket/.test(n))return labels.cloth;
  if(n==='Floor')return labels.floor;
  if(/Glass lamp|flame|Window light/.test(n))return labels.lamps;
  return 0;
 };
 const key=(v)=>new T.Vector3(v/255,0,0);
 const records=[];
 scene.traverse(o=>{
  if(!o.isMesh||o===backdrop)return;
  const orig=o.material,tag=o===sea?-2:classify(orig),id=orig.uuid+'-'+tag;
  if(!copies.has(id)){
    const mask=new T.ShaderMaterial({
     uniforms:{...(o===sea?sea.material.uniforms:{}),code:{value:key(Math.max(tag,0))},cut:{value:orig.alphaTest||0},atlas:{value:orig.map||null}},
     side:orig.side,depthWrite:true,toneMapped:false,
     vertexShader:o===sea?sea.material.vertexShader:`varying vec3 vWorld;varying vec2 tuv;void main(){tuv=uv;vec4 p=vec4(position,1.);
      #ifdef USE_INSTANCING
       p=instanceMatrix*p;
      #endif
      p=modelMatrix*p;vWorld=p.xyz;gl_Position=projectionMatrix*viewMatrix*p;}`,
     fragmentShader:`varying vec3 vWorld;${o===sea?'':'varying vec2 tuv;'}uniform vec3 code;uniform sampler2D atlas;uniform float cut;
      float shore(float y){return 8.7+3.3*sin(y*.104-.30)+1.7*sin(y*.245+.4)+13.*exp(-((y-37.)*(y-37.)/100.))+27.*exp(-((y+78.)*(y+78.)/361.));}
      void main(){${o===sea?'':'if(cut>0.&&texture2D(atlas,tuv).a<cut)discard;'}
      vec3 label=code;float d=vWorld.x-shore(-vWorld.z);
      ${tag===-1?'label.r=(d< -3.6?5.:4.)/255.;':tag===-2?'label.r=(d>11.?2.:3.)/255.;':''}
      gl_FragColor=vec4(label,1.);}`});
    copies.set(id,mask);
  }records.push([o,orig,copies.get(id)]);
 });
 let previous;
 return enable=>{
  if(enable){previous=[scene.background,wet.visible,rain.visible];scene.background=new T.Color().setRGB(1/255,0,0,T.SRGBColorSpace);wet.visible=false;rain.visible=false;if(backdrop)backdrop.visible=false}
  else {scene.background=previous[0];wet.visible=previous[1];rain.visible=previous[2];if(backdrop)backdrop.visible=true}
  for(const [o,orig,mask] of records)o.material=enable?mask:orig;
  renderer.render(scene,camera);
 };
}
