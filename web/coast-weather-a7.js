import * as T from 'three';

const ASSETS = 'assets/coast-a7/';

export async function loadCoastalWeather(loader) {
  const response = await fetch(ASSETS+'weather.json');
  if (!response.ok) throw Error('Missing coastal weather profiles');
  const profiles = await response.json();
  const skies = await Promise.all([profiles.day,profiles.storm].map(async profile => {
    const texture = await loader.loadAsync(ASSETS+profile.sky);
    texture.colorSpace = T.SRGBColorSpace;
    texture.mapping = T.EquirectangularReflectionMapping;
    texture.wrapS = T.RepeatWrapping;
    texture.minFilter = T.LinearMipmapLinearFilter;
    return texture;
  }));
  const sunDirection = new T.Vector3().fromArray(profiles.sunDirection).normalize();
  const uniforms = {
    skyMap:{value:skies[0]}, horizon:{value:new T.Color()}, fogDensity:{value:0},
    extinction:{value:0}, storm:{value:0}, sunDirection:{value:sunDirection},
    sunlight:{value:0}, seaRoughness:{value:0}, swell:{value:0}, wind:{value:new T.Vector2()},
    rainStrength:{value:0}, clock:{value:0},
  };
  function apply(storm,sun) {
    const profile = storm ? profiles.storm : profiles.day;
    uniforms.skyMap.value=skies[Number(storm)];
    uniforms.horizon.value.setRGB(...profile.horizon);
    uniforms.fogDensity.value=profile.fog;
    uniforms.extinction.value=profile.marineExtinction;
    uniforms.storm.value=Number(storm);
    uniforms.sunlight.value=sun;
    uniforms.seaRoughness.value=profile.roughness;
    uniforms.swell.value=profile.swell;
    uniforms.wind.value.fromArray(profile.wind);
    uniforms.rainStrength.value=profile.rain;
    return profile;
  }
  apply(false,0);
  return {uniforms,skies,apply};
}

// Same linear, Y-up equirectangular sampling for the sky dome, water and
// airlight. TextureLoader decodes these tagged sRGB panoramas to linear.
export const marineSky = `
  uniform sampler2D skyMap;
  uniform vec3 horizon;
  uniform float extinction, storm;
  vec2 skyUV(vec3 dir) {
    return vec2(atan(dir.z,dir.x)*.159154943+.5,asin(clamp(dir.y,-1.,1.))*.318309886+.5);
  }
  vec3 skyRadiance(vec3 dir,float lod) {
    return textureLod(skyMap,skyUV(dir),lod).rgb;
  }
  vec3 airlight(vec3 dir) {
    return mix(horizon,skyRadiance(normalize(vec3(dir.x,.042,dir.z)),3.),.25);
  }
  vec3 farSea(vec3 dir) {
    // The distant surface approaches the sky from below. Keep a gentle
    // horizon even in rain, with ray angle softening the lowest pixels.
    float angle = smoothstep(0.,.10,-dir.y);
    return airlight(dir)*mix(vec3(.96,.97,.975),vec3(.75,.81,.85),angle);
  }
`;
