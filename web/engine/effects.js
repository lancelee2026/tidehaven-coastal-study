import * as T from 'three';

function waveNormals() {
  const n = 64, data = new Uint8Array(n*n*4);
  for (let y=0;y<n;y++) for (let x=0;x<n;x++) {
    const a=2*Math.PI*x/n, b=2*Math.PI*y/n;
    const k=(y*n+x)*4;
    data[k]=128+21*Math.sin(a*3+b*2)+13*Math.cos(b*4-a*3);
    data[k+1]=128+23*Math.cos(b*3+a*2)+9*Math.sin(a*6+b*3);
    data[k+2]=245;
    data[k+3]=255;
  }
  const tex=new T.DataTexture(data,n,n);
  tex.wrapS=tex.wrapT=T.RepeatWrapping;
  tex.repeat.set(178,178);
  tex.minFilter=T.LinearMipmapLinearFilter;
  tex.magFilter=T.LinearFilter;
  tex.generateMipmaps=true;
  tex.needsUpdate=true;
  return tex;
}

export function attachWeather(world, binding, state) {
  const normals=waveNormals();
  const water=new T.Mesh(new T.PlaneGeometry(310,210), new T.MeshPhysicalMaterial({
    color:'#246c79',roughness:.31,metalness:.32,clearcoat:.35,normalMap:normals,
    normalScale:new T.Vector2(.82,.82)
  }));
  water.name='Coastal water plane';
  water.userData.materialClass='water';
  water.position.set(0,-.28,-110);
  water.rotation.x=-Math.PI*.5;
  world.group.add(water);
  const waterMaterial=binding.bind(water);

  const count=350, seeds=[];
  let seed=203;
  const random=()=>((seed=Math.imul(seed,1664525)+1013904223>>>0)/4294967296);
  for(let i=0;i<count;i++) seeds.push([random(),random(),random()]);
  const points=new Float32Array(count*6);
  const geometry=new T.BufferGeometry();
  const attribute=new T.BufferAttribute(points,3).setUsage(T.DynamicDrawUsage);
  geometry.setAttribute('position',attribute);
  const material=new T.LineBasicMaterial({color:'#adbed0',transparent:true,opacity:0,depthWrite:false});
  const rain=new T.LineSegments(geometry,material);
  rain.name='Shared local weather rain';
  rain.frustumCulled=false;
  world.group.add(rain);
  const local=new T.Vector3();
  const blocks=[world.def.region.occluder,world.def.region.canopy].filter(Boolean);
  function sheltered(x,y,z) {
    return blocks.some(([[minX,minZ],[maxX,maxZ],height])=>
      x>minX && x<maxX && z>minZ && z<maxZ && y<height);
  }
  function update(camera) {
    normals.offset.set(state.time*(.009+state.wind.x*.024),state.time*(.005+state.wind.y*.021));
    waterMaterial.roughness=.28+state.wet.value*.13;
    const strength=state.preset.rain;
    rain.visible=strength>0;
    if(!rain.visible)return;
    material.opacity=.16+strength*.12;
    local.copy(camera.position).applyMatrix4(world.localFromWorld);
    const wind=state.wind;
    for(let i=0;i<count;i++){
      const [a,b,c]=seeds[i];
      const phase=((c-state.time*(.79+c*.19))%1+1)%1;
      const x=local.x+(a-.5)*22+wind.x*phase*2.1;
      const y=phase*10;
      const z=local.z+(b-.5)*22+wind.y*phase*2.1;
      const end=sheltered(x,y,z)?0:.17+c*.19;
      points.set([x,y,z,x+wind.x*end*.32,y+end,z+wind.y*end*.32],i*6);
    }
    attribute.needsUpdate=true;
  }
  return {update,rain,water,sheltered};
}
