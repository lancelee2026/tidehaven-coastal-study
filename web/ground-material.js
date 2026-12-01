import * as T from 'three';
export function groundSurface(source,shadows,flora,weather){
 const m=new T.ShaderMaterial({
  uniforms:{surface:{value:source.map},shadows:{value:shadows},day:flora.day,sun:flora.sun,sky:flora.sky,
   ...(weather?{fogDensity:weather.fogDensity,horizon:weather.horizon,sunDirection:weather.sunDirection}:{})},
  vertexColors:true,
  vertexShader:`varying vec2 atlas,lightUV;varying vec3 irradiance;varying float depth;uniform float day,sun,sky;
   ${weather?'uniform vec3 sunDirection;':''}
   void main(){atlas=uv;vec4 p=modelMatrix*vec4(position,1.);lightUV=vec2((p.x+34.)/68.,(-p.z+38.)/109.);
   float sunCos=max(0.,dot(normalize(mat3(modelMatrix)*normal),${weather?'sunDirection':'normalize(vec3(12.5,15.,16.))'}));
   irradiance=(sky*vec3(.25,.26,.27)+sun*sunCos*vec3(.33,.30,.25))*color.rgb;
   vec4 mv=viewMatrix*p;depth=-mv.z;gl_Position=projectionMatrix*mv;}`,
  fragmentShader:`varying vec2 atlas,lightUV;varying vec3 irradiance;varying float depth;uniform sampler2D surface,shadows;uniform float day;
   ${weather?'uniform float fogDensity;uniform vec3 horizon;':''}
   void main(){
    vec3 c=texture2D(surface,atlas).rgb*mix(vec3(.09,.12,.17),irradiance*texture2D(shadows,lightUV).r,day);
    float haze=1.-exp(-pow(max(0.,depth)*${weather?'fogDensity':'mix(.016,.0048,day)'},2.));
    gl_FragColor=vec4(mix(c,${weather?'horizon':'mix(vec3(.032,.062,.101),vec3(.48,.64,.72),day)'},haze),1.);
    #include <tonemapping_fragment>
    #include <colorspace_fragment>
   }`});
 m.name=source.name;return m;
}
