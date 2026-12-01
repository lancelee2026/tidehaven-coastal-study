import * as T from 'three';
export function groundSurface(source,shadows,flora,weather,detail,plantContact=false){
 const m=new T.ShaderMaterial({
  uniforms:{surface:{value:source.map},shadows:{value:shadows},day:flora.day,sun:flora.sun,sky:flora.sky,
   ...(weather?{fogDensity:weather.fogDensity,horizon:weather.horizon,sunDirection:weather.sunDirection}:{}),
   ...(detail?{grassTile:{value:detail.grass},sandTile:{value:detail.sand},trailTile:{value:detail.track},sandNormal:{value:detail.normal},groundTime:weather.clock}:{})},
  vertexColors:true,
  vertexShader:`varying vec2 atlas,lightUV;varying vec3 irradiance;varying float depth;uniform float day,sun,sky;
   ${weather?'uniform vec3 sunDirection;':''}
   ${detail?'varying vec3 groundPoint;':''}
   void main(){atlas=uv;vec4 p=modelMatrix*vec4(position,1.);lightUV=vec2((p.x+34.)/68.,(-p.z+38.)/109.);
   ${detail?'groundPoint=p.xyz;':''}
   float sunCos=max(0.,dot(normalize(mat3(modelMatrix)*normal),${weather?'sunDirection':'normalize(vec3(12.5,15.,16.))'}));
   irradiance=(sky*vec3(.25,.26,.27)+sun*sunCos*vec3(.33,.30,.25))*color.rgb;
   vec4 mv=viewMatrix*p;depth=-mv.z;gl_Position=projectionMatrix*mv;}`,
  fragmentShader:`varying vec2 atlas,lightUV;varying vec3 irradiance;varying float depth;uniform sampler2D surface,shadows;uniform float day;
   ${weather?'uniform float fogDensity;uniform vec3 horizon;':''}
   ${detail?`
    varying vec3 groundPoint;
    uniform sampler2D grassTile,sandTile,trailTile,sandNormal;
    uniform vec3 sunDirection;
    uniform float groundTime;
    vec3 detailSurface(vec3 base) {
      vec2 p=vec2(groundPoint.x,-groundPoint.z);
      float u=clamp((-p.y-1.6)/10.4,0.,1.);
      float path=abs(p.x-(-6.45+9.1*u*u*(3.-2.*u)))+max(0.,p.y+1.8)+max(0.,-12.5-p.y);
      float exposed=1.-smoothstep(.38,.99,path);
      float coast=1.-smoothstep(.36,1.55,groundPoint.y+.09*sin(p.x*2.8+p.y*1.3));
      vec2 turn=mat2(.838,.546,-.546,.838)*p;
      vec3 grass=texture2D(grassTile,turn*.73).rgb;
      ${plantContact?`
      vec3 litter=texture2D(grassTile,turn*2.48+vec2(7.2,-4.6)).rgb;
      float dry=.5+.29*sin(p.x*.86+p.y*.48)+.19*sin(p.y*1.60-p.x*.43);
      grass=mix(grass,litter,.27)*mix(vec3(.62,.91,.57),vec3(.97,1.,.76),dry);
      `:''}
      vec3 sand=texture2D(sandTile,p*.63).rgb;
      vec3 gravel=texture2D(trailTile,turn*.88).rgb;
      vec3 surface=mix(mix(grass,gravel,exposed),sand,coast);
      vec3 grain=texture2D(sandNormal,p*.92).xyz*2.-1.;
      float shading=dot(grain.xy,sunDirection.xz)*.31;
      float wetEdge=.105+.067*sin(p.y*.85+groundTime*1.44);
      float wet=max(1.-smoothstep(wetEdge,wetEdge+.47,groundPoint.y), (1.-day)*.62);
      float near=1.-smoothstep(6.,23.,distance(cameraPosition,groundPoint));
      vec3 ground=mix(base,surface,${plantContact?'mix(.66,.88,1.-max(exposed,coast))':'.66'}*near)*mix(1.,.58,wet);
      return ground*(1.+shading*coast*near*mix(.42,1.,day));
    }`:''}
   void main(){
    vec3 base=texture2D(surface,atlas).rgb;
    ${detail?'base=detailSurface(base);':''}
    vec2 visibility=texture2D(shadows,lightUV).rg;
    vec3 c=base*mix(vec3(.09,.12,.17),irradiance*visibility.r,day)${plantContact?'*visibility.y':''};
    float haze=1.-exp(-pow(max(0.,depth)*${weather?'fogDensity':'mix(.016,.0048,day)'},2.));
    gl_FragColor=vec4(mix(c,${weather?'horizon':'mix(vec3(.032,.062,.101),vec3(.48,.64,.72),day)'},haze),1.);
    #include <tonemapping_fragment>
    #include <colorspace_fragment>
   }`});
 m.name=source.name;return m;
}
