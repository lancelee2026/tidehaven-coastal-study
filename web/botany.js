import * as T from 'three';
// One sun/sky diffuse evaluation per vertex for rough foliage, with MSAA coverage.
// Preserve the scanned silhouettes, UVs, leaf colour and per-petal tints.
export function botany(weather,cutouts){
 const cache=new Map(),day={value:1},sun={value:2.6},sky={value:1.32};
 const direction=weather?.sunDirection??{value:new T.Vector3(12.5,15,16).normalize()};
 function material(source){
  if(cache.has(source))return cache.get(source);
  const tex=source.map||null;
  const cutout=cutouts?.get(source.name);
  const cut=source.alphaTest>0||/groundcover|island_tree_.*leaves/.test(source.name)||Boolean(cutout);
  const olive=source.name.startsWith('A8 plant olive_leaves');
  const m=new T.ShaderMaterial({side:source.side,alphaToCoverage:cut,forceSinglePass:true,
   defines:{...(source.name==='Coastal groundcover'?{PORTRAIT:1}:{}),...(tex?{LEAF_MAP:1}:{}),...(source.vertexColors?{HERB_TINT:1}:{}),...(cut?{CUTOUT:1}:{}),...(cutout?{LEAF_MASK:1}:{})},
   vertexColors:!!source.vertexColors,
   uniforms:{leafMap:{value:tex},leafMask:{value:cutout},colour:{value:source.color},day,sun,sky,direction,
    ...(weather?{fogDensity:weather.fogDensity,horizon:weather.horizon}:{})},
   vertexShader:`varying vec2 vUv;varying vec3 shade;varying float depth;uniform vec3 colour,direction;uniform float day,sun,sky;
    void main(){
     vUv=uv;vec4 p=vec4(position,1.);vec3 n=normal;
     #ifdef USE_INSTANCING
     n=mat3(instanceMatrix)*n;p=instanceMatrix*p;
     #endif
     n=normalize(mat3(modelMatrix)*n);
     float diffuse=.13+.72*max(0.,dot(n,direction))+.09*max(0.,-dot(n,direction));
     vec3 lighting=sky*mix(vec3(.18,.16,.12),vec3(.36,.39,.40),n.y*.5+.5)+sun*diffuse*vec3(.32,.30,.25);
     shade=colour*mix(vec3(.14,.20,.29),lighting,day);
     #ifdef HERB_TINT
     shade*=color.rgb;
     #endif
     vec4 view=modelViewMatrix*p;depth=-view.z;gl_Position=projectionMatrix*view;
    }`,
   fragmentShader:`varying vec2 vUv;varying vec3 shade;varying float depth;uniform sampler2D leafMap,leafMask;uniform float day;
    ${weather?'uniform float fogDensity;uniform vec3 horizon;':''}
    void main(){vec4 albedo=vec4(1.);
     #ifdef LEAF_MAP
     albedo=texture2D(leafMap,vUv);
     #ifdef PORTRAIT
     albedo.rgb=mix(albedo.rgb,sqrt(albedo.rgb)*vec3(.80,.84,.62),.79);
     #endif
     #endif
     #ifdef LEAF_MASK
     albedo.a *= texture2D(leafMask,vUv).r;
     #endif
     ${olive?`
     // Suppress pale atlas fringes on the photographed olive silhouettes.
     albedo.rgb*=mix(.48,.96,smoothstep(.75,.99,albedo.a));
     `:''}
     #ifdef CUTOUT
     float coverage=(albedo.a-${olive?'.76':cutout?'.42':'.33'})/max(.06,fwidth(albedo.a))+.5;if(coverage<=0.)discard;albedo.a=clamp(coverage,0.,1.);
     #endif
     vec3 c=albedo.rgb*shade;float fog=1.-exp(-pow(max(0.,depth)*${weather?'fogDensity':'mix(.016,.0048,day)'},2.));
     gl_FragColor=vec4(mix(c,${weather?'horizon':'mix(vec3(.032,.062,.101),vec3(.48,.64,.72),day)'},fog),albedo.a);
     #include <tonemapping_fragment>
     #include <colorspace_fragment>
    }`});
  m.name=source.name;m.map=tex;m.alphaTest=cut?.33:0;cache.set(source,m);return m;
 }
 return {material,day,sun,sky,update(night,params){day.value=night?0:1;sun.value=params.sun;sky.value=params.ambient}};
}
