import * as T from 'three';
import {regionGLSL} from './region.js';
import {contactGLSL} from './contact.js';
import {shadowGLSL, patchShadowCalls} from './shadows.js';
import {createNoopReflections, reflectionGLSL} from './reflections.js';
import {createDynamicBounceUniforms, dynamicBounceGLSL} from './luminaires.js';

export const classes = Object.freeze(['opaque','fabric','foliage','glass','water','emissive']);
export const diagnostics = Object.freeze(['beauty','albedo','normal','ao','direct','indirect','no-shadow','no-probe','diffuse-only','no-contact','direct-diffuse','no-sky-occ','no-local-refl']);

export function createMaterialBinding(environment, region, contact, shadows = null, reflections = null) {
  const refl = reflections ?? createNoopReflections();
  const bounceUniforms = createDynamicBounceUniforms();
  const diagnostic = {value: 0};
  const skyOccOn = {value: 1};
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
      mesh.castShadow = false;
      // Architectural thin clear glazing (F1-1): kit.glb ships solid transmission=0.96, roughness=0.14,
      // tint #d6ecea which triggers a full extra half-res opaque scene render pass every frame and blurs/dims
      // the exterior view by -45%. Convert flat transmissive panes into crisp physical Fresnel clear glass.
      if ((material.transmission ?? 0) > 0.5) {
        material.transmission = 0;
        material.transparent = true;
        material.depthWrite = false;
        material.premultipliedAlpha = true;
        material.opacity = 0.12;
        material.roughness = 0.02;
        material.color.set('#ffffff');
        material.envMapIntensity = 1.0;
      } else {
        material.transparent = false;
        material.depthWrite = true;
      }
    }
    if (kind === 'emissive' && config.id) {
      material.emissive.set('#ffdcb4');
      emitters.push(material);
    }

    material.customProgramCacheKey = () => 'te03-pbr-transport-' + kind + '-' + (region.zoneCount ?? 0) + (shadows ? '-pcss' : '') + (refl.available ? '-lrefl' : '') + '-dynb';
    material.onBeforeCompile = shader => {
      if (region.zoneCount) shader.defines = {...shader.defines, TE_ZONES:region.zoneCount};
      Object.assign(shader.uniforms, region.uniforms, contact.uniforms, refl.uniforms, bounceUniforms, shadows ? shadows.uniforms : {}, {
        teWet: environment.state.wet, teDebug: diagnostic, teSkyOccOn: skyOccOn,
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
      shader.fragmentShader = 'uniform float teWet,teDebug,teSkyOccOn;\n' + regionGLSL + '\n' + contactGLSL + '\n' + reflectionGLSL + '\n' + dynamicBounceGLSL + '\n' + shader.fragmentShader;
      if (shadows) {
        shader.fragmentShader = shader.fragmentShader
          .replace('#include <shadowmap_pars_fragment>', '#include <shadowmap_pars_fragment>\n' + shadowGLSL)
          .replace('#include <lights_fragment_begin>', '#if defined(SHADOWMAP_TYPE_BASIC)\n' + patchShadowCalls(T.ShaderChunk.lights_fragment_begin) + '\n#else\n#include <lights_fragment_begin>\n#endif');
      }
      // A white Lambert bake returns L=E/pi. Reconstruct E here and let
      // Three's standard BRDF apply diffuse, Fresnel energy conservation,
      // and multi-scattering once. Specular IBL comes from the shared local
      // box-projected PMREM, keeping diffuse and specular responsibilities separate.
      shader.fragmentShader = shader.fragmentShader
        .replace('#include <roughnessmap_fragment>', `
          #include <roughnessmap_fragment>
          ${kind === 'glass' ? '' : `roughnessFactor=mix(roughnessFactor,max(.18,roughnessFactor*.72),teWet*${kind==='water'?'1.':'(1.-teRegionWeight())*.75'});`}
        `)
        .replace('#include <lights_fragment_end>', `
          vec3 teWorldNormal=normalize(transpose(mat3(viewMatrix))*normalize(mix(nonPerturbedNormal,normal,.30)));
          vec3 teLocalNormal=normalize(teNormalLocal*teWorldNormal);
          ${kind === 'glass' ? `
            vec3 teWorldFaceNormal=normalize(transpose(mat3(viewMatrix))*nonPerturbedNormal);
            vec3 teLocalFaceNormal=normalize(teNormalLocal*teWorldFaceNormal);
            vec3 teGlassProbePos=teRoomPoint+teLocalFaceNormal*.15;
            float teGlassWeight=teRegionWeightAt(teGlassProbePos);
            if(teSkyOccOn>0. && teGlassWeight<1.){
              float teExtVis=teSkyVisibility(teRoomPoint,teLocalFaceNormal);
              iblIrradiance*=teExtVis;
              #if defined( RE_IndirectSpecular )
                radiance*=teExtVis;
                #ifdef USE_CLEARCOAT
                  clearcoatRadiance*=teExtVis;
                #endif
              #endif
            }
            if(teGlassWeight>0.){
              if(teProbeOn>0.){
                vec3 teGlassIrr=PI*teRadianceAt(teGlassProbePos,teWorldFaceNormal);
                iblIrradiance=mix(iblIrradiance,teGlassIrr,teGlassWeight);
              }else if(teReflOn>0.){
                iblIrradiance*=1.-teGlassWeight;
              }
              #if defined( RE_IndirectSpecular )
                if(teReflOn>0.){
                  vec3 teViewRefl=normalize(mix(reflect(-geometryViewDir,geometryNormal),geometryNormal,pow4(material.roughness)));
                  vec3 teWorldRefl=transformDirectionByInverseViewMatrix(teViewRefl,viewMatrix);
                  vec3 teLocalRefl=normalize(teNormalLocal*teWorldRefl);
                  vec3 teLocalSpec=teSampleLocalReflAt(teGlassProbePos,teLocalRefl,material.roughness);
                  radiance=mix(radiance,teLocalSpec,teGlassWeight);
                  #ifdef USE_CLEARCOAT
                    vec3 teCCViewRefl=normalize(mix(reflect(-geometryViewDir,geometryClearcoatNormal),geometryClearcoatNormal,pow4(material.clearcoatRoughness)));
                    vec3 teCCWorldRefl=transformDirectionByInverseViewMatrix(teCCViewRefl,viewMatrix);
                    vec3 teCCLocalRefl=normalize(teNormalLocal*teCCWorldRefl);
                    vec3 teCCLocalSpec=teSampleLocalReflAt(teGlassProbePos,teCCLocalRefl,material.clearcoatRoughness);
                    clearcoatRadiance=mix(clearcoatRadiance,teCCLocalSpec,teGlassWeight);
                  #endif
                }
              #endif
            }
          ` : kind === 'water' ? '' : `
            float teRegionW=teRegionWeight();
            if(teSkyOccOn>0. && teRegionW<1.){
              float teExtVis=teSkyVisibility(teRoomPoint,teLocalNormal);
              iblIrradiance*=teExtVis;
              #if defined( RE_IndirectSpecular )
                radiance*=teExtVis;
                #ifdef USE_CLEARCOAT
                  clearcoatRadiance*=teExtVis;
                #endif
              #endif
            }
            if(teRegionW>0.){
              float teVis=1.;
              #ifndef USE_AOMAP
                if(teDebug!=9.) teVis=teContactVisibility(teLocalNormal);
              #endif
              if(teProbeOn>0.){
                vec3 teIncoming=PI*teRadiance(teWorldNormal)*teVis${kind === 'foliage' ? '*0.55' : ''};
                #if defined( RE_IndirectSpecular )
                  iblIrradiance=mix(iblIrradiance,teIncoming,teRegionW);
                #else
                  irradiance=mix(irradiance,teIncoming,teRegionW);
                  iblIrradiance*=1.-teRegionW;
                #endif
              }
              #if defined( RE_IndirectSpecular )
                if(teReflOn>0.){
                  vec3 teViewRefl=normalize(mix(reflect(-geometryViewDir,geometryNormal),geometryNormal,pow4(material.roughness)));
                  vec3 teWorldRefl=transformDirectionByInverseViewMatrix(teViewRefl,viewMatrix);
                  vec3 teLocalRefl=normalize(teNormalLocal*teWorldRefl);
                  vec3 teLocalSpec=teSampleLocalReflAt(teRoomPoint,teLocalRefl,material.roughness);
                  #ifndef USE_AOMAP
                    if(teDebug!=9.){
                      float teDotNV=saturate(dot(geometryNormal,geometryViewDir));
                      teLocalSpec*=computeSpecularOcclusion(teDotNV,teVis,material.roughness);
                    }
                  #endif
                  radiance=mix(radiance,teLocalSpec,teRegionW);
                  #ifdef USE_CLEARCOAT
                    vec3 teCCViewRefl=normalize(mix(reflect(-geometryViewDir,geometryClearcoatNormal),geometryClearcoatNormal,pow4(material.clearcoatRoughness)));
                    vec3 teCCWorldRefl=transformDirectionByInverseViewMatrix(teCCViewRefl,viewMatrix);
                    vec3 teCCLocalRefl=normalize(teNormalLocal*teCCWorldRefl);
                    vec3 teCCLocalSpec=teSampleLocalReflAt(teRoomPoint,teCCLocalRefl,material.clearcoatRoughness);
                    #ifndef USE_AOMAP
                      if(teDebug!=9.){
                        float teDotNVcc=saturate(dot(geometryClearcoatNormal,geometryViewDir));
                        teCCLocalSpec*=computeSpecularOcclusion(teDotNVcc,teVis,material.clearcoatRoughness);
                      }
                    #endif
                    clearcoatRadiance=mix(clearcoatRadiance,teCCLocalSpec,teRegionW);
                  #endif
                }
              #endif
            }
            if(teDynBounceCount>0.5 && teDebug!=4. && teDebug!=10.){
              float teDynVis=1.;
              #ifndef USE_AOMAP
                if(teDebug!=9. && teRegionW>0.) teDynVis=teContactVisibility(teLocalNormal);
              #endif
              vec3 teDynIrr=PI*teEvalDynamicBounce(teRoomPoint,teLocalNormal,teRegionW)*teDynVis${kind === 'foliage' ? '*0.55' : ''};
              #if defined( RE_IndirectSpecular )
                iblIrradiance+=teDynIrr;
              #else
                irradiance+=teDynIrr;
              #endif
            }
          `}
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
  function refresh(fixtureOverride = null) {
    const level = fixtureOverride !== null ? fixtureOverride : environment.fixtureLevel();
    for (const o of emitters) o.emissiveIntensity = level * .63;
  }
  function inspect(mode, skipEnvRefresh = false) {
    if (!diagnostics.includes(mode)) throw new Error('Unknown diagnostics mode');
    diagnostic.value = diagnostics.indexOf(mode);
    const indirectOn = mode !== 'direct' && mode !== 'direct-diffuse';
    region.uniforms.teProbeOn.value = (region.hydrated === false) || mode === 'no-probe' || !indirectOn ? 0 : 1;
    skyOccOn.value = mode === 'no-sky-occ' || !indirectOn ? 0 : 1;
    refl.uniforms.teReflOn.value = !refl.available || (refl.hydrated === false) || mode === 'no-local-refl' || !indirectOn ? 0 : 1;
    environment.direct.value = mode !== 'indirect' && mode !== 'diffuse-only';
    environment.indirect.value = indirectOn;
    if (!skipEnvRefresh) environment.refresh();
  }
  return {bind, refresh, inspect, materials, bounceUniforms};
}
