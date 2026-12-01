import * as T from 'three';

async function getFile(folder, file) {
  const r = await fetch(folder + file);
  if (!r.ok) throw new Error('Sky datum unavailable: ' + file);
  return r;
}

export async function loadPhysicalSkies(folder) {
  const data = await (await getFile(folder, 'sky-index.json')).json();
  const [width,height] = data.model.resolution;
  const feeds = await Promise.all(Object.entries(data.modes).map(async ([key,meta]) => {
    const buffer = await (await getFile(folder, 'physical-' + key + '.rgba16f')).arrayBuffer();
    const binary = await crypto.subtle.digest('SHA-256', buffer);
    const sha = Array.from(new Uint8Array(binary),x=>x.toString(16).padStart(2,'0')).join('');
    if (buffer.byteLength !== width*height*8 || sha !== meta.sha256['.rgba16f']) {
      throw new Error('Invalid calibration sky: ' + key);
    }
    const sky = new T.DataTexture(new Uint16Array(buffer),width,height,T.RGBAFormat,T.HalfFloatType);
    sky.flipY = true;
    sky.mapping = T.EquirectangularReflectionMapping;
    sky.colorSpace = T.LinearSRGBColorSpace;
    sky.minFilter = sky.magFilter = T.LinearFilter;
    sky.needsUpdate = true;
    const sun = data.model.modes[key].sunNormal;
    const strength = Math.max(...sun);
    return [key,{
      sky, sha256:sha, sunNormal:sun,
      sun:strength ? {kind:'sun',at:data.model.sunDirection,strength,color:sun.map(c=>c/strength),shadow:true} : null,
    }];
  }));
  return Object.fromEntries(feeds);
}
