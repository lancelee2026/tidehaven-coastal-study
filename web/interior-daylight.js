// Diffuse daylight bounced from the seaward and front sills into the living room.
export function bindInteriorDaylight(material, strength) {
  const previous=material.onBeforeCompile;
  const key=material.customProgramCacheKey();
  material.customProgramCacheKey=()=>key+'|living-sill-bounce';
  material.onBeforeCompile=function(shader,renderer) {
    previous.call(this,shader,renderer);
    shader.uniforms.sillBounce=strength;
    shader.vertexShader='varying vec3 receivingPoint;\n'+shader.vertexShader.replace(
      '#include <worldpos_vertex>',
      `#include <worldpos_vertex>
       vec4 daylightPoint=vec4(transformed,1.);
       #ifdef USE_INSTANCING
       daylightPoint=instanceMatrix*daylightPoint;
       #endif
       receivingPoint=(modelMatrix*daylightPoint).xyz;`
    );
    shader.fragmentShader='uniform float sillBounce;varying vec3 receivingPoint;\n'+shader.fragmentShader.replace(
      '#include <lights_fragment_end>',
      `#include <lights_fragment_end>
       vec3 p=receivingPoint;
       if(sillBounce>0. && p.x<-.14 && p.x>-8.8 && p.z<-.14 && p.z>-7.20 && p.y>2.675 && p.y<7.3) {
         vec3 west=normalize(vec3(.55,.38,-.13));
         vec3 south=normalize(vec3(.06,.34,.86));
         vec3 towardSea=normalize((viewMatrix*vec4(west,0.)).xyz);
         vec3 towardPorch=normalize((viewMatrix*vec4(south,0.)).xyz);
         float fromSea=exp(p.x*.37)*exp(-pow((p.z+3.63)*.46,2.));
         float fromPorch=exp(p.z*.30)*exp(-pow((p.x+3.25)*.35,2.));
         float height=1.-smoothstep(4.9,7.1,p.y);
         float fromKitchen=exp(-abs(p.z+7.03)*.51)*exp(-pow((p.x+5.10)*.68,2.));
         float irradiance=(.17+.61*max(dot(normal,towardSea),0.))*fromSea
                          +(.18+.53*max(dot(normal,towardPorch),0.))*fromPorch+fromKitchen*.088;
         reflectedLight.indirectDiffuse+=sillBounce*height*diffuseColor.rgb*vec3(1.,.94,.82)*irradiance;
       }`
    );
  };
}
