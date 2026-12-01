import * as T from 'three';

export const MAX_SHADOW_LIGHTS = 4;
export const SHADOW_TIERS = Object.freeze({hard: 0, low: 1, medium: 2, high: 3});

export function createShadowSystem(tier = 'high') {
  const dirParams = Array.from({length: MAX_SHADOW_LIGHTS}, () => new T.Vector4(0, 0, 0.0005, 0.08));
  const spotParams = Array.from({length: MAX_SHADOW_LIGHTS}, () => new T.Vector4(0, 0.5, 20, 0.002));
  const pointParams = Array.from({length: MAX_SHADOW_LIGHTS}, () => new T.Vector4(0, 0.5, 25, 0.002));
  const quality = {value: SHADOW_TIERS[tier] ?? SHADOW_TIERS.high};

  function setQuality(name) {
    if (!Object.hasOwn(SHADOW_TIERS, name)) throw new Error('Unknown shadow quality tier: ' + name);
    quality.value = SHADOW_TIERS[name];
  }

  function sync(scene) {
    let di = 0, si = 0, pi = 0;
    scene.traverse(obj => {
      if (!obj.isLight || !obj.castShadow || !obj.visible) return;
      const sh = obj.shadow;
      const cam = sh?.camera;
      if (!cam) return;
      const mapSize = Math.max(1, sh.mapSize?.x ?? 1024);
      if (obj.isDirectionalLight && di < MAX_SHADOW_LIGHTS) {
        const ang = Math.max(0, obj.userData.angularDiameter ?? 0);
        const halfTan = Math.tan(ang * 0.5);
        const orthoW = Math.max(1e-3, Math.abs(cam.right - cam.left));
        const depthRange = Math.max(1e-3, Math.abs(cam.far - cam.near));
        const kUV = halfTan * depthRange / orthoW;
        const maxBlockerDist = Math.min(15.0, depthRange * 0.35);
        const texel = 1.0 / mapSize;
        const searchUV = ang > 0 ? Math.min(0.08, Math.max(2.0 * texel, halfTan * maxBlockerDist / orthoW)) : 1.5 * texel;
        dirParams[di++].set(kUV, searchUV, 0.75 * texel, 0.08);
      } else if (obj.isSpotLight && si < MAX_SHADOW_LIGHTS) {
        const radius = Math.max(0, obj.userData.lightRadius ?? 0);
        const halfFovRad = (cam.fov * Math.PI / 180) * 0.5;
        const projScale = radius / Math.max(1e-3, 2.0 * Math.tan(halfFovRad));
        spotParams[si++].set(projScale, cam.near, cam.far, 1.0 / mapSize);
      } else if (obj.isPointLight && pi < MAX_SHADOW_LIGHTS) {
        const radius = Math.max(0, obj.userData.lightRadius ?? 0);
        pointParams[pi++].set(radius, cam.near, cam.far, 2.0 / mapSize);
      }
    });
  }

  return {
    uniforms: {
      teDirShadowParam: {value: dirParams},
      teSpotShadowParam: {value: spotParams},
      tePointShadowParam: {value: pointParams},
      teShadowQuality: quality,
    },
    sync,
    setQuality,
    get tier() {
      return Object.entries(SHADOW_TIERS).find(([, v]) => v === quality.value)?.[0] ?? 'high';
    },
  };
}

export const shadowGLSL = `
#ifdef USE_SHADOWMAP
  uniform vec4 teDirShadowParam[${MAX_SHADOW_LIGHTS}];
  uniform vec4 teSpotShadowParam[${MAX_SHADOW_LIGHTS}];
  uniform vec4 tePointShadowParam[${MAX_SHADOW_LIGHTS}];
  uniform float teShadowQuality;

  float teShadowIGN(vec2 p){
    return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
  }
  vec2 teVogel(int i, int count, float phi){
    float r = sqrt((float(i) + 0.5) / float(count));
    float a = float(i) * 2.399963229728653 + phi;
    return vec2(cos(a), sin(a)) * r;
  }
  float teLinDepth(float d, float nearZ, float farZ){
    return (nearZ * farZ) / max(farZ - d * (farZ - nearZ), 1e-5);
  }
  vec2 teShadowPlaneSlope(vec3 sc){
    vec3 ddx = dFdx(sc);
    vec3 ddy = dFdy(sc);
    if(abs(ddx.z) > 0.004 || abs(ddy.z) > 0.004) return vec2(0.0);
    float det = ddx.x * ddy.y - ddx.y * ddy.x;
    if(abs(det) < 1e-8) return vec2(0.0);
    vec2 dz = vec2(ddy.y * ddx.z - ddx.y * ddy.z, ddx.x * ddy.z - ddy.x * ddx.z) / det;
    return clamp(dz, vec2(-1.0), vec2(1.0));
  }
  void teShadowTaps(out int blockerTaps, out int pcfTaps){
    if(teShadowQuality >= 2.5){ blockerTaps = 12; pcfTaps = 16; }
    else if(teShadowQuality >= 1.5){ blockerTaps = 8; pcfTaps = 12; }
    else { blockerTaps = 6; pcfTaps = 8; }
  }

  #if defined(SHADOWMAP_TYPE_BASIC)
    #if NUM_DIR_LIGHT_SHADOWS > 0
      float teGetDirShadow(int idx, sampler2D shadowMap, vec2 shadowMapSize, float shadowIntensity, float shadowBias, float shadowRadius, vec4 shadowCoord){
        if(teShadowQuality < 0.5) return getShadow(shadowMap, shadowMapSize, shadowIntensity, shadowBias, shadowRadius, shadowCoord);
        vec3 sc = shadowCoord.xyz / shadowCoord.w;
        if(sc.x < 0.0 || sc.x > 1.0 || sc.y < 0.0 || sc.y > 1.0 || sc.z > 1.0) return 1.0;
        vec4 param = teDirShadowParam[min(idx, ${MAX_SHADOW_LIGHTS - 1})];
        float kUV = param.x;
        float searchUV = param.y;
        float minUV = param.z;
        float maxUV = param.w;
        vec2 slope = teShadowPlaneSlope(sc);
        float phi = teShadowIGN(gl_FragCoord.xy) * 6.28318530718;
        int blockerTaps, pcfTaps;
        teShadowTaps(blockerTaps, pcfTaps);

        float blockerSum = 0.0;
        int blockers = 0;
        float zBias = sc.z + shadowBias;
        if(kUV > 0.0){
          for(int i = 0; i < 12; i++){
            if(i >= blockerTaps) break;
            vec2 off = teVogel(i, blockerTaps, phi) * searchUV;
            vec2 uv = clamp(sc.xy + off, vec2(0.0), vec2(1.0));
            float d = texture2D(shadowMap, uv).r;
            float zPlane = zBias + clamp(dot(slope, off), -0.003, 0.003);
            if(d < zPlane){
              blockerSum += d;
              blockers++;
            }
          }
          if(blockers == 0) return 1.0;
        }
        float filterUV = minUV;
        if(kUV > 0.0 && blockers > 0){
          float avgBlocker = blockerSum / float(blockers);
          filterUV = clamp(max(sc.z - avgBlocker, 0.0) * kUV, minUV, maxUV);
        }
        int taps = (filterUV <= minUV * 1.8) ? min(pcfTaps, 5) : pcfTaps;
        float lit = 0.0;
        for(int i = 0; i < 16; i++){
          if(i >= taps) break;
          vec2 off = teVogel(i, taps, phi + 1.13) * filterUV;
          vec2 uv = clamp(sc.xy + off, vec2(0.0), vec2(1.0));
          float d = texture2D(shadowMap, uv).r;
          float zPlane = zBias + clamp(dot(slope, off), -0.003, 0.003);
          lit += step(zPlane, d);
        }
        return mix(1.0, lit / float(taps), shadowIntensity);
      }
    #endif

    #if NUM_SPOT_LIGHT_SHADOWS > 0
      float teGetSpotShadow(int idx, sampler2D shadowMap, vec2 shadowMapSize, float shadowIntensity, float shadowBias, float shadowRadius, vec4 shadowCoord){
        if(teShadowQuality < 0.5) return getShadow(shadowMap, shadowMapSize, shadowIntensity, shadowBias, shadowRadius, shadowCoord);
        vec3 sc = shadowCoord.xyz / shadowCoord.w;
        if(sc.x < 0.0 || sc.x > 1.0 || sc.y < 0.0 || sc.y > 1.0 || sc.z > 1.0) return 1.0;
        vec4 param = teSpotShadowParam[min(idx, ${MAX_SHADOW_LIGHTS - 1})];
        float projK = param.x;
        float nearZ = param.y;
        float farZ = param.z;
        float texel = param.w;
        float minUV = 0.75 * texel;
        float dR = teLinDepth(sc.z, nearZ, farZ);
        vec2 slope = teShadowPlaneSlope(sc);
        float phi = teShadowIGN(gl_FragCoord.xy) * 6.28318530718;
        int blockerTaps, pcfTaps;
        teShadowTaps(blockerTaps, pcfTaps);

        float zBias = sc.z + shadowBias;
        float dBlockerSum = 0.0;
        int blockers = 0;
        if(projK > 0.0){
          float searchUV = clamp(1.35 * projK / max(dR, nearZ), 2.0 * texel, 0.12);
          for(int i = 0; i < 12; i++){
            if(i >= blockerTaps) break;
            vec2 off = teVogel(i, blockerTaps, phi) * searchUV;
            vec2 uv = clamp(sc.xy + off, vec2(0.0), vec2(1.0));
            float d = texture2D(shadowMap, uv).r;
            float zPlane = zBias + clamp(dot(slope, off), -0.003, 0.003);
            if(d < zPlane){
              dBlockerSum += teLinDepth(d, nearZ, farZ);
              blockers++;
            }
          }
          if(blockers == 0) return 1.0;
        }
        float filterUV = minUV;
        if(projK > 0.0 && blockers > 0){
          float avgDB = dBlockerSum / float(blockers);
          filterUV = clamp(projK * max(dR - avgDB, 0.0) / max(avgDB * dR, 1e-4), minUV, 0.12);
        }
        int taps = (filterUV <= minUV * 1.8) ? min(pcfTaps, 5) : pcfTaps;
        float lit = 0.0;
        for(int i = 0; i < 16; i++){
          if(i >= taps) break;
          vec2 off = teVogel(i, taps, phi + 1.13) * filterUV;
          vec2 uv = clamp(sc.xy + off, vec2(0.0), vec2(1.0));
          float d = texture2D(shadowMap, uv).r;
          float zPlane = zBias + clamp(dot(slope, off), -0.003, 0.003);
          lit += step(zPlane, d);
        }
        return mix(1.0, lit / float(taps), shadowIntensity);
      }
    #endif

    #if NUM_POINT_LIGHT_SHADOWS > 0
      float teGetPointShadow(int idx, samplerCube shadowMap, vec2 shadowMapSize, float shadowIntensity, float shadowBias, float shadowRadius, vec4 shadowCoord, float shadowCameraNear, float shadowCameraFar, vec3 worldNormal){
        if(teShadowQuality < 0.5) return getPointShadow(shadowMap, shadowMapSize, shadowIntensity, shadowBias, shadowRadius, shadowCoord, shadowCameraNear, shadowCameraFar);
        vec3 v = shadowCoord.xyz;
        vec3 absVec = abs(v);
        float viewSpaceZ = max(max(absVec.x, absVec.y), absVec.z);
        if(viewSpaceZ > shadowCameraFar || viewSpaceZ < shadowCameraNear) return 1.0;

        float distR = length(v);
        vec3 bd3D = v / max(distR, 1e-5);
        vec4 param = tePointShadowParam[min(idx, ${MAX_SHADOW_LIGHTS - 1})];
        float lightRadius = param.x;
        float texelAng = param.w;
        float minAng = 0.75 * texelAng;
        float worldBias = clamp(abs(shadowBias) * distR * distR / max(shadowCameraNear, 0.2), 0.0025, 0.025);
        float vn = dot(v, worldNormal);

        vec3 absDir = abs(bd3D);
        vec3 tangent = absDir.x > absDir.z ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
        tangent = normalize(cross(bd3D, tangent));
        vec3 bitangent = cross(bd3D, tangent);
        float phi = teShadowIGN(gl_FragCoord.xy) * 6.28318530718;
        int blockerTaps, pcfTaps;
        teShadowTaps(blockerTaps, pcfTaps);

        float dBlockerSum = 0.0;
        int blockers = 0;
        if(lightRadius > 0.0){
          float searchAng = clamp(1.35 * lightRadius / max(distR, shadowCameraNear), 2.0 * texelAng, 0.16);
          for(int i = 0; i < 12; i++){
            if(i >= blockerTaps) break;
            vec2 off = teVogel(i, blockerTaps, phi) * searchAng;
            vec3 s = normalize(bd3D + tangent * off.x + bitangent * off.y);
            float rawD = textureCube(shadowMap, s).r;
            vec3 as = abs(s);
            float distB = teLinDepth(rawD, shadowCameraNear, shadowCameraFar) / max(max(as.x, as.y), as.z);
            float sn = dot(s, worldNormal);
            float distPlane = (vn < -1e-4 && sn < -0.15) ? clamp(vn / sn, distR * 0.7, distR * 1.35) : distR;
            if(distB < distPlane - worldBias){
              dBlockerSum += distB;
              blockers++;
            }
          }
          if(blockers == 0) return 1.0;
        }
        float filterAng = minAng;
        if(lightRadius > 0.0 && blockers > 0){
          float avgDB = dBlockerSum / float(blockers);
          filterAng = clamp((lightRadius / max(distR, 1e-4)) * max(distR - avgDB, 0.0) / max(avgDB, 1e-4), minAng, 0.16);
        }
        int taps = (filterAng <= minAng * 1.8) ? min(pcfTaps, 5) : pcfTaps;
        float lit = 0.0;
        for(int i = 0; i < 16; i++){
          if(i >= taps) break;
          vec2 off = teVogel(i, taps, phi + 1.13) * filterAng;
          vec3 s = normalize(bd3D + tangent * off.x + bitangent * off.y);
          float rawD = textureCube(shadowMap, s).r;
          vec3 as = abs(s);
          float distB = teLinDepth(rawD, shadowCameraNear, shadowCameraFar) / max(max(as.x, as.y), as.z);
          float sn = dot(s, worldNormal);
          float distPlane = (vn < -1e-4 && sn < -0.15) ? clamp(vn / sn, distR * 0.7, distR * 1.35) : distR;
          lit += step(distPlane - worldBias, distB);
        }
        return mix(1.0, lit / float(taps), shadowIntensity);
      }
    #endif
  #endif
#endif
`;

export function patchShadowCalls(lightsFragmentBegin) {
  return lightsFragmentBegin
    .replace(
      'getPointShadow( pointShadowMap[ i ], pointLightShadow.shadowMapSize, pointLightShadow.shadowIntensity, pointLightShadow.shadowBias, pointLightShadow.shadowRadius, vPointShadowCoord[ i ], pointLightShadow.shadowCameraNear, pointLightShadow.shadowCameraFar )',
      'teGetPointShadow( UNROLLED_LOOP_INDEX, pointShadowMap[ i ], pointLightShadow.shadowMapSize, pointLightShadow.shadowIntensity, pointLightShadow.shadowBias, pointLightShadow.shadowRadius, vPointShadowCoord[ i ], pointLightShadow.shadowCameraNear, pointLightShadow.shadowCameraFar, normalize( transpose( mat3( viewMatrix ) ) * nonPerturbedNormal ) )'
    )
    .replace(
      'getShadow( spotShadowMap[ i ], spotLightShadow.shadowMapSize, spotLightShadow.shadowIntensity, spotLightShadow.shadowBias, spotLightShadow.shadowRadius, vSpotLightCoord[ i ] )',
      'teGetSpotShadow( UNROLLED_LOOP_INDEX, spotShadowMap[ i ], spotLightShadow.shadowMapSize, spotLightShadow.shadowIntensity, spotLightShadow.shadowBias, spotLightShadow.shadowRadius, vSpotLightCoord[ i ] )'
    )
    .replace(
      'getShadow( directionalShadowMap[ i ], directionalLightShadow.shadowMapSize, directionalLightShadow.shadowIntensity, directionalLightShadow.shadowBias, directionalLightShadow.shadowRadius, vDirectionalShadowCoord[ i ] )',
      'teGetDirShadow( UNROLLED_LOOP_INDEX, directionalShadowMap[ i ], directionalLightShadow.shadowMapSize, directionalLightShadow.shadowIntensity, directionalLightShadow.shadowBias, directionalLightShadow.shadowRadius, vDirectionalShadowCoord[ i ] )'
    );
}
