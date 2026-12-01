import * as T from 'three';
import {regionGLSL} from './region.js';
import {contactGLSL} from './contact.js';
import {shadowGLSL, patchShadowCalls} from './shadows.js';

export const classes = Object.freeze(['opaque','fabric','foliage','glass','water','emissive']);
export const diagnostics = Object.freeze(['beauty','albedo','normal','ao','direct','indirect','no-shadow','no-probe','diffuse-only','no-contact','direct-diffuse','no-sky-occ','no-spec-approx']);

export function createMaterialBinding(environment, region, contact, shadows = null) {
  const diagnostic = {value: 0};
  const skyOccOn = {value: 1};
  const specApproxOn = {value: 1};
  const materials = new Set();
  const emitters = [];
  const colourKeys = ['map','emissiveMap'];
  const dataKeys = ['normalMap','roughnessMap','metalnessMap','aoMap','alphaMap'];
  function bind(mesh, config = {}) {
    const original = mesh.material;
    const kind = original.userData.materialClass ?? mesh.userData.materialClass ?? config.materialClass;
    if (!classes.includes(kind)) throw new Error('Unregistered material class on ' + mesh.name + ': ' + kind);
    if (!original.isMeshStandardMaterial) throw new Error('Expected glTF metal/rough material on ' + mesh.name);
    const material = original.clone();
    mesh.material = material;
    mesh.userData.materialClass = kind;
    if (config.color) material.color.multiply(new T.Color(config.color));
    if (config.uvRepeat && material.map) {
      material.map=material.map.clone();
      material.map.wrapS=material.map.wrapT=T.RepeatWrapping;
      material.map.repeat.fromArray(config.uvRepeat);
      material.map.needsUpdate=true;
    }
    for (const key of colourKeys) if (material[key]) material[key].colorSpace = T.SRGBColorSpace;
    for (const key of dataKeys) if (material[key]) material[key].colorSpace = T.NoColorSpace;
    for (const key of [...colourKeys, ...dataKeys]) if (material[key]) material[key].anisotropy = 4;
    mesh.castShadow = !['glass','water','emissive'].includes(kind);
    mesh.receiveShadow = kind !== 'water';
    if (kind === 'foliage') {
      material.emissive.set(0);
      material.emissiveIntensity = 0;
      material.side = T.DoubleSide;
      if (material.alphaTest) {
        material.alphaTest = .53;
        material.alphaToCoverage = true;
      }
    }
    if (kind === 'glass') {
      material.transparent = false;
      material.depthWrite = true;
      mesh.castShadow = false;
    }
    if (kind === 'emissive' && config.id) {
      material.emissive.set('#ffdcb4');
      emitters.push(material);
    }

    material.customProgramCacheKey = () => 'te03-pbr-transport-' + kind + '-' + (region.zoneCount ?? 0) + (shadows ? '-pcss' : '');
    material.onBeforeCompile = shader => {
      if (region.zoneCount) shader.defines = {...shader.defines, TE_ZONES:region.zoneCount};
      Object.assign(shader.uniforms, region.uniforms, contact.uniforms, shadows ? shadows.uniforms : {}, {
        teWet: environment.state.wet, teDebug: diagnostic, teSkyOccOn: skyOccOn, teSpecApproxOn: specApproxOn,
      });
      shader.vertexShader = 'uniform mat4 teLocal; varying vec3 teRoomPoint;\n' +
        shader.vertexShader.replace('#include <begin_vertex>', `
          #include <begin_vertex>
          vec4 tePosition=vec4(transformed,1.);
          #ifdef USE_INSTANCING
          tePosition=instanceMatrix*tePosition;
          #endif
          teRoomPoint=(teLocal*modelMatrix*tePosition).xyz;
        `);
      shader.fragmentShader = 'uniform float teWet,teDebug,teSkyOccOn,teSpecApproxOn;\n' + regionGLSL + '\n' + contactGLSL + '\n' + shader.fragmentShader;
      if (shadows) {
        shader.fragmentShader = shader.fragmentShader
          .replace('#include <shadowmap_pars_fragment>', '#include <shadowmap_pars_fragment>\n' + shadowGLSL)
          .replace('#include <lights_fragment_begin>', '#if defined(SHADOWMAP_TYPE_BASIC)\n' + patchShadowCalls(T.ShaderChunk.lights_fragment_begin) + '\n#else\n#include <lights_fragment_begin>\n#endif');
      }
      // A white Lambert bake returns L=E/pi. Reconstruct E here and let
      // Three's standard BRDF apply the material diffuse and 1/pi once.
      shader.fragmentShader = shader.fragmentShader
        .replace('#include <roughnessmap_fragment>', `
          #include <roughnessmap_fragment>
          roughnessFactor=mix(roughnessFactor,max(.18,roughnessFactor*.72),teWet*${kind==='water'?'1.':'(1.-teRegionWeight())*.75'});
        `)
        .replace('#include <lights_fragment_end>', `
          float teWeight=teProbeOn*${kind==='water'||kind==='glass'?'0.':'teRegionWeight()'};
          if(teProbeOn>0.){
            vec3 teWorldNormal=normalize(transpose(mat3(viewMatrix))*normalize(mix(nonPerturbedNormal,normal,.30)));
            vec3 teLocalNormal=normalize(teNormalLocal*teWorldNormal);
            if(teSkyOccOn>0. && teWeight<1. && ${kind==='water'||kind==='glass'?'false':'true'}){
              float teExtVis=teSkyVisibility(teRoomPoint,teLocalNormal);
              iblIrradiance*=teExtVis;
              #if defined( RE_IndirectSpecular )
                radiance*=teExtVis;
                #ifdef USE_CLEARCOAT
                  clearcoatRadiance*=teExtVis;
                #endif
              #endif
            }
            if(teWeight>0.){
              vec3 teIncoming=PI*teRadiance(teWorldNormal);
              #if defined( RE_IndirectSpecular )
                vec3 teSpecIncoming=vec3(0.);
                if(teSpecApproxOn>0.){
                  vec3 teWorldView=normalize(transpose(mat3(viewMatrix))*geometryViewDir);
                  vec3 teWorldSpecNormal=normalize(transpose(mat3(viewMatrix))*normal);
                  teSpecIncoming=teRadiance(reflect(-teWorldView,teWorldSpecNormal));
                }
              #endif
              #ifndef USE_AOMAP
                if(teDebug!=9.){
                  float teVis=teContactVisibility(teLocalNormal);
                  teIncoming*=teVis;
                  #if defined( RE_IndirectSpecular )
                    teSpecIncoming*=teVis;
                  #endif
                }
              #endif
              irradiance=mix(irradiance,teIncoming,teWeight);
              iblIrradiance*=1.-teWeight;
              #if defined( RE_IndirectSpecular )
                if(teSpecApproxOn>0.){
                  radiance=mix(radiance,teSpecIncoming,teWeight);
                  #ifdef USE_CLEARCOAT
                    clearcoatRadiance=mix(clearcoatRadiance,teSpecIncoming,teWeight);
                  #endif
                }
              #endif
            }
          }
          #include <lights_fragment_end>
        `)
        .replace('#include <opaque_fragment>', `
          if(teDebug==1.) outgoingLight=diffuseColor.rgb;
          if(teDebug==2.) outgoingLight=normal*.5+.5;
          if(teDebug==3.){
            #ifdef USE_AOMAP
            outgoingLight=vec3(texture2D(aoMap,vAoMapUv).r);
            #else
            outgoingLight=vec3(1.);
            #endif
          }
          if(teDebug==4.) outgoingLight=reflectedLight.directDiffuse+reflectedLight.directSpecular;
          if(teDebug==5.) outgoingLight=reflectedLight.indirectDiffuse+reflectedLight.indirectSpecular;
          if(teDebug==8.) outgoingLight=reflectedLight.indirectDiffuse;
          if(teDebug==10.) outgoingLight=reflectedLight.directDiffuse;
          #include <opaque_fragment>
        `);
    };
    materials.add(material);
    return material;
  }
  function refresh() {
    for (const o of emitters) o.emissiveIntensity = environment.fixtureLevel() * .63;
  }
  function inspect(mode) {
    if (!diagnostics.includes(mode)) throw new Error('Unknown diagnostics mode');
    diagnostic.value = diagnostics.indexOf(mode);
    region.uniforms.teProbeOn.value = mode === 'no-probe' || mode === 'direct' || mode === 'direct-diffuse' ? 0 : 1;
    skyOccOn.value = mode === 'no-sky-occ' ? 0 : 1;
    specApproxOn.value = mode === 'no-spec-approx' ? 0 : 1;
    environment.direct.value = mode !== 'indirect' && mode !== 'diffuse-only';
    environment.indirect.value = mode !== 'direct' && mode !== 'direct-diffuse';
    environment.refresh();
  }
  return {bind, refresh, inspect, materials};
}
