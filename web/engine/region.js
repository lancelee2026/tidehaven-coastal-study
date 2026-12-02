import * as T from 'three';

const ENCODING = 'white-lambert-linear-srgb-rgba16f-le';
const COMPONENTS = ['day','overcast','night','sun','fixtures'];
const vec = x => new T.Vector3().fromArray(x);
const layoutURL = '/assets/te02/';

function canonical(input) {
  if (Array.isArray(input)) return '[' + input.map(canonical).join(',') + ']';
  if (input && typeof input === 'object') {
    return '{' + Object.keys(input).sort().map(k => JSON.stringify(k)+':'+canonical(input[k])).join(',') + '}';
  }
  return JSON.stringify(input);
}

export async function resolveTransport(def, variant, cache = null) {
  const transportDefs = cache ? await cache.fetchJSON('/worlds/transport.json') : await (async () => {
    const response = await fetch('/worlds/transport.json');
    if (!response.ok) throw new Error('Transport layout definitions unavailable');
    return response.json();
  })();
  const source = transportDefs[def.id];
  const layout = source?.layouts[variant ?? 'default'];
  if (!layout) throw new Error('Transport layout unavailable: '+def.id+'/'+variant);
  const transform = layout.transform ?? (variant && variant !== 'default' ? def.variants?.[variant] : def.root);
  if (!transform || !Number.isFinite(transform.scale ?? 1) || (transform.scale ?? 1)<=0) {
    throw new Error('A positive uniform building scale is required');
  }
  const instances = def.instances.slice();
  for (const edit of layout.replace ?? []) {
    const matches = instances.map((inst,i)=>inst.asset===edit.from && canonical(inst.at)===canonical(edit.at) ? i : -1)
      .filter(i=>i>=0);
    if(matches.length!==1) throw new Error('Non-unique transport geometry edit');
    const i=matches[0];
    instances[i]={...instances[i],asset:edit.to};
  }
  for (const add of layout.add ?? []) instances.push(add);
  const fixedIds = new Set([...(source.fixed ?? []), ...(layout.fixed ?? [])]);
  const fixed = instances.filter(i=>['architecture','canopy','terrain'].includes(i.purpose) || fixedIds.has(i.id));
  const zones = layout.zones ?? source.zones ?? null;
  const join = layout.join ?? source.join ?? null;
  const colliders = layout.addColliders ? [...def.colliders, ...layout.addColliders] : def.colliders;
  return {
    def:{...def,instances,colliders},
    transform,fixed,file:layout.file,
    grid:layout.grid ?? source.grid,
    roof:layout.roof ?? source.roof,
    min:layout.sampleMin ?? source.sampleMin,
    max:layout.sampleMax ?? source.sampleMax,
    portalHeight:layout.portalHeight ?? source.portalHeight,
    reflection:layout.reflection ?? source.reflection ?? null,
    zones,join,
  };
}

export async function loadRegion(layout, localFromWorld, worldFromLocal, environment, cache = null) {
  const metaURL = layoutURL + layout.file + '.json';
  const b = cache ? await cache.fetchJSON(metaURL) : await (async () => {
    const response = await fetch(metaURL);
    if (!response.ok) throw new Error('Directional bake index unavailable: '+layout.file);
    return response.json();
  })();
  const expected = {
    grid:layout.grid, roof:layout.roof, transform:layout.transform, fixed:layout.fixed,
    region:layout.def.region, skiesSHA256:environment.skyHashes,
    min:layout.min, max:layout.max, portalHeight:layout.portalHeight,
    fixtures:layout.def.fixtures, sunDirection:environment.config.sunDirection, environment:environment.config.modes,
    components:COMPONENTS
  };
  if (layout.zones) expected.zones = layout.zones;
  if (layout.join) expected.join = layout.join;
  for(const [key,value] of Object.entries(expected)) {
    if(canonical(b[key])!==canonical(value))throw new Error('Directional bake is stale: '+key);
  }
  if(b.version!==2 || b.encoding!==ENCODING || !(b.validProbes>0))throw new Error('Unsupported transport pack');
  const zones = b.zones ?? null;
  const zoneCount = zones ? zones.length : 0;
  const binURL = layoutURL + b.file;
  const buffer = cache ? await cache.fetchBinary(binURL) : await (async () => {
    const binary = await fetch(binURL);
    if(!binary.ok)throw new Error('Directional texture unavailable');
    return binary.arrayBuffer();
  })();
  const [nx,ny,nz] = b.grid;
  let field = createDirectionTexture(b.grid, buffer, zoneCount || 1);
  let hydrated = true;
  const dummyField = new T.Data3DTexture(new Uint16Array([0,0,0,0x3c00]), 1, 1, 1);
  dummyField.format = T.RGBAFormat;
  dummyField.type = T.HalfFloatType;
  dummyField.minFilter = dummyField.magFilter = T.LinearFilter;
  dummyField.colorSpace = T.NoColorSpace;
  dummyField.needsUpdate = true;

  const values = new Uint16Array(buffer);
  const def = layout.def.region;
  const occMin = def.occluder ? new T.Vector3(def.occluder[0][0], def.min[1], def.occluder[0][1]) : new T.Vector3();
  const occMax = def.occluder ? new T.Vector3(def.occluder[1][0], def.occluder[2], def.occluder[1][1]) : new T.Vector3();
  const canMin = def.canopy ? new T.Vector3(def.canopy[0][0], 0, def.canopy[0][1]) : new T.Vector3();
  const canMax = def.canopy ? new T.Vector3(def.canopy[1][0], def.canopy[2], def.canopy[1][1]) : new T.Vector3();
  const uniforms = {
    teField:{value:field}, teLocal:{value:localFromWorld},
    teNormalLocal:{value:new T.Matrix3().setFromMatrix4(worldFromLocal).transpose()},
    teGrid:{value:vec(b.grid)}, teSampleMin:{value:vec(b.min)}, teSampleMax:{value:vec(b.max)},
    teRegionMin:{value:vec(def.min)}, teRegionMax:{value:vec(def.max)},
    teOccMin:{value:occMin}, teOccMax:{value:occMax},
    teCanMin:{value:canMin}, teCanMax:{value:canMax},
    teRoof:{value:new T.Vector2().fromArray(b.roof)},
    tePortal:{value:new T.Vector2().fromArray(def.portal)},
    tePortalHeight:{value:new T.Vector2().fromArray(layout.portalHeight)},
    teSkyComponent:{value:0}, teSkyOn:{value:1}, teSunRGB:{value:new T.Color(0)}, teFixture:{value:0}, teProbeOn:{value:1},
  };
  if (zones) {
    const join = b.join ?? layout.join;
    uniforms.teZoneMin = {value: zones.map(z => vec(z.min))};
    uniforms.teZoneMax = {value: zones.map(z => vec(z.max))};
    uniforms.teZoneSampleMin = {value: zones.map(z => vec(z.sampleMin))};
    uniforms.teZoneSampleMax = {value: zones.map(z => vec(z.sampleMax))};
    uniforms.teJoinMin = {value: join ? vec(join.min) : new T.Vector3(1e4,1e4,1e4)};
    uniforms.teJoinMax = {value: join ? vec(join.max) : new T.Vector3(-1e4,-1e4,-1e4)};
    uniforms.teJoinZones = {value: join ? new T.Vector2().fromArray(join.zones) : new T.Vector2(0, 0)};
    uniforms.teJoinAxis = {value: join ? join.axis : 0};
    uniforms.teJoinFade = {value: join && join.open ? 1 : 0};
  }

  let savedProbeOn = 1;
  function select(id, fixtureOverride = null) {
    if(!Object.hasOwn(environment.config.modes,id))throw new Error('No field for '+id);
    const mode=environment.config.modes[id];
    uniforms.teSkyComponent.value=COMPONENTS.indexOf(id);
    uniforms.teSkyOn.value=1;
    uniforms.teSunRGB.value.setRGB(...mode.sunNormal, T.LinearSRGBColorSpace);
    uniforms.teFixture.value = fixtureOverride !== null ? fixtureOverride : environment.fixtureLevel();
  }
  select('day');

  function evict() {
    if (!hydrated) return;
    hydrated = false;
    savedProbeOn = uniforms.teProbeOn.value;
    uniforms.teField.value = dummyField;
    uniforms.teProbeOn.value = 0;
    field?.dispose();
    field = null;
  }

  function hydrate() {
    if (hydrated) return;
    field = createDirectionTexture(b.grid, buffer, zoneCount || 1);
    uniforms.teField.value = field;
    uniforms.teProbeOn.value = savedProbeOn;
    hydrated = true;
  }

  function dispose() {
    evict();
    dummyField.dispose();
    cache?.releaseRaw(metaURL);
    cache?.releaseRaw(binURL);
  }

  function zoneIndexAt(localPoint) {
    if (!zones) return 0;
    for (let i = 0; i < zones.length; i++) {
      const lo = zones[i].min, hi = zones[i].max;
      if (localPoint.x >= lo[0] && localPoint.x <= hi[0] &&
          localPoint.y >= lo[1] && localPoint.y <= hi[1] &&
          localPoint.z >= lo[2] && localPoint.z <= hi[2]) return i;
    }
    return 0;
  }

  // Same coordinates, normal weights and valid-corner normalization as GLSL.
  function sampleZone(localPoint, localNormal, zoneIdx, only) {
    const sMin = zones ? vec(zones[zoneIdx].sampleMin) : uniforms.teSampleMin.value;
    const sMax = zones ? vec(zones[zoneIdx].sampleMax) : uniforms.teSampleMax.value;
    const fractions = localPoint.clone().sub(sMin)
      .divide(sMax.clone().sub(sMin)).clampScalar(0,1)
      .multiply(new T.Vector3(nx-1,ny-1,nz-1)).toArray();
    const n = localNormal.toArray();
    const low = fractions.map(Math.floor);
    const f = fractions.map((v,i)=>v-low[i]);
    const compOffset = zoneIdx * 5;
    const channels = only !== null ? [[COMPONENTS.indexOf(only) + compOffset, [1,1,1]]] : [
      [uniforms.teSkyComponent.value + compOffset, [1,1,1]],
      [3 + compOffset, uniforms.teSunRGB.value.toArray()],
      [4 + compOffset, Array(3).fill(uniforms.teFixture.value)],
    ];
    const result = new T.Vector3();
    for (const [component, gain] of channels) {
      if (component < 0) throw new Error('Unknown light transport component');
      for (let a = 0; a < 3; a++) {
        if (n[a] === 0) continue;
        const layer = (component * 6 + 2 * a + Number(n[a] < 0)) * nz;
        const rgb = [0,0,0]; let valid = 0;
        for (let k = 0; k < 2; k++) for (let j = 0; j < 2; j++) for (let i = 0; i < 2; i++) {
          const w = (i?f[0]:1-f[0]) * (j?f[1]:1-f[1]) * (k?f[2]:1-f[2]);
          if (!w) continue;
          const offset = (((layer + low[2] + k) * ny + low[1] + j) * nx + low[0] + i) * 4;
          valid += T.DataUtils.fromHalfFloat(values[offset + 3]) * w;
          for (let c = 0; c < 3; c++) rgb[c] += T.DataUtils.fromHalfFloat(values[offset + c]) * w;
        }
        result.addScaledVector(vec(rgb.map((v,i)=>v*gain[i])), n[a]*n[a]/Math.max(.001,valid));
      }
    }
    return result;
  }

  function sample(worldPoint, worldNormal=new T.Vector3(0,1,0), only=null) {
    const p = worldPoint.clone().applyMatrix4(localFromWorld);
    const n = worldNormal.clone().applyMatrix3(uniforms.teNormalLocal.value).normalize();
    if (zones && b.join?.open) {
      const j = b.join;
      if (p.x >= j.min[0] && p.x <= j.max[0] && p.y >= j.min[1] && p.y <= j.max[1] && p.z >= j.min[2] && p.z <= j.max[2]) {
        const axis = j.axis;
        const t = Math.max(0, Math.min(1, (p.getComponent(axis) - j.min[axis]) / Math.max(1e-5, j.max[axis] - j.min[axis])));
        const blend = t * t * (3 - 2 * t);
        return sampleZone(p, n, j.zones[0], only).lerp(sampleZone(p, n, j.zones[1], only), blend);
      }
    }
    return sampleZone(p, n, zoneIndexAt(p), only);
  }

  return {
    uniforms, zoneCount, zones, select, sample, evict, hydrate, dispose,
    get hydrated() { return hydrated; },
    get gpuVramBytes() { return hydrated ? buffer.byteLength : 0; },
    bytes: buffer.byteLength,
    metadata: b,
  };
}

export function createDirectionTexture(grid, buffer, zones=1) {
  const [nx,ny,nz] = grid;
  if (!Number.isInteger(zones) || zones<1 || zones>4) throw new Error('Unsupported transport zone count');
  const depth=nz*6*COMPONENTS.length*zones;
  if(buffer.byteLength!==nx*ny*depth*8)throw new Error('Invalid directional texture length');
  const values=new Uint16Array(buffer);
  if(values.some(v=>(v&0x8000)!==0 || (v&0x7c00)===0x7c00))throw new Error('Invalid radiance values');
  const field=new T.Data3DTexture(values,nx,ny,depth);
  field.format=T.RGBAFormat;
  field.type=T.HalfFloatType;
  field.minFilter=field.magFilter=T.LinearFilter;
  field.colorSpace=T.NoColorSpace;
  field.unpackAlignment=1;
  field.needsUpdate=true;
  return field;
}

export const regionGLSL = `
  uniform highp sampler3D teField;
  uniform vec3 teGrid,teRegionMin,teRegionMax,teSampleMin,teSampleMax,teSunRGB;
  uniform vec3 teOccMin,teOccMax,teCanMin,teCanMax;
  uniform mat3 teNormalLocal;
  uniform vec2 tePortal,tePortalHeight,teRoof;
  uniform float teSkyComponent,teSkyOn,teFixture,teProbeOn;
  varying vec3 teRoomPoint;
  float teEdgeForm(vec3 a,vec3 b,vec3 n){
    vec3 ua=normalize(a),ub=normalize(b);
    vec3 c=cross(ua,ub);
    float cl=length(c);
    return cl>1e-5 ? acos(clamp(dot(ua,ub),-1.,1.))*dot(c/cl,n) : 0.;
  }
  float teQuadFormFactor(vec3 p,vec3 n,vec3 q0,vec3 q1,vec3 q2,vec3 q3){
    vec3 v0=q0-p,v1=q1-p,v2=q2-p,v3=q3-p;
    float d0=dot(v0,n),d1=dot(v1,n),d2=dot(v2,n),d3=dot(v3,n);
    if(max(max(d0,d1),max(d2,d3))<=0.)return 0.;
    float acc=0.;
    vec3 pExit=vec3(0.),pEnter=vec3(0.);
    bool hasExit=false,hasEnter=false;
    for(int i=0;i<4;i++){
      vec3 a=i==0?v0:(i==1?v1:(i==2?v2:v3));
      vec3 b=i==0?v1:(i==1?v2:(i==2?v3:v0));
      float da=i==0?d0:(i==1?d1:(i==2?d2:d3));
      float db=i==0?d1:(i==1?d2:(i==2?d3:d0));
      if(da>=0. && db>=0.){
        acc+=teEdgeForm(a,b,n);
      }else if(da>=0. && db<0.){
        vec3 m=a+(b-a)*(da/(da-db));
        acc+=teEdgeForm(a,m,n);
        pExit=m;hasExit=true;
      }else if(da<0. && db>=0.){
        vec3 m=a+(b-a)*(da/(da-db));
        acc+=teEdgeForm(m,b,n);
        pEnter=m;hasEnter=true;
      }
    }
    if(hasExit && hasEnter)acc+=teEdgeForm(pExit,pEnter,n);
    return abs(acc)/6.28318530718;
  }
  float teBoxSkyOcclusion(vec3 p,vec3 n,vec3 bmin,vec3 bmax,bool ceilingOnly){
    if(bmax.y<=bmin.y)return 0.;
    float F=0.;
    if(ceilingOnly){
      if(p.y<bmax.y-1e-3){
        F+=teQuadFormFactor(p,n,
          vec3(bmin.x,bmax.y,bmin.z),vec3(bmax.x,bmax.y,bmin.z),
          vec3(bmax.x,bmax.y,bmax.z),vec3(bmin.x,bmax.y,bmax.z));
      }
      return min(1.,F);
    }
    float yb=max(bmin.y,p.y);
    if(yb<bmax.y-1e-3){
      if(p.z>bmax.z+1e-3)F+=teQuadFormFactor(p,n,vec3(bmin.x,yb,bmax.z),vec3(bmax.x,yb,bmax.z),vec3(bmax.x,bmax.y,bmax.z),vec3(bmin.x,bmax.y,bmax.z));
      if(p.z<bmin.z-1e-3)F+=teQuadFormFactor(p,n,vec3(bmin.x,yb,bmin.z),vec3(bmin.x,bmax.y,bmin.z),vec3(bmax.x,bmax.y,bmin.z),vec3(bmax.x,yb,bmin.z));
      if(p.x>bmax.x+1e-3)F+=teQuadFormFactor(p,n,vec3(bmax.x,yb,bmin.z),vec3(bmax.x,bmax.y,bmin.z),vec3(bmax.x,bmax.y,bmax.z),vec3(bmax.x,yb,bmax.z));
      if(p.x<bmin.x-1e-3)F+=teQuadFormFactor(p,n,vec3(bmin.x,yb,bmin.z),vec3(bmin.x,yb,bmax.z),vec3(bmin.x,bmax.y,bmax.z),vec3(bmin.x,bmax.y,bmin.z));
    }
    return min(1.,F);
  }
  float teSkyVisibility(vec3 p,vec3 n){
    if(teOccMax.y<=teOccMin.y && teCanMax.y<=teCanMin.y)return 1.;
    vec3 c=.5*(teOccMin+teOccMax);
    vec3 d=p-c;
    if(dot(d,d)>225.)return 1.;
    float occ=teBoxSkyOcclusion(p,n,teOccMin,teOccMax,false)
             +teBoxSkyOcclusion(p,n,teCanMin,teCanMax,true);
    return clamp(1.-occ,0.,1.);
  }
  #ifdef TE_ZONES
    uniform vec3 teZoneMin[TE_ZONES],teZoneMax[TE_ZONES],teZoneSampleMin[TE_ZONES],teZoneSampleMax[TE_ZONES];
    uniform vec3 teJoinMin,teJoinMax;
    uniform vec2 teJoinZones;
    uniform int teJoinAxis;
    uniform float teJoinFade;
    int teZoneAt(vec3 p){
      for(int i=0;i<TE_ZONES;i++){
        vec3 side=min(p-teZoneMin[i],teZoneMax[i]-p);
        if(min(min(side.x,side.y),side.z)>=0.)return i;
      }
      return -1;
    }
    int teZone(){ return teZoneAt(teRoomPoint); }
    bool teInJoinAt(vec3 p){
      return teJoinFade>0. && all(greaterThanEqual(p,teJoinMin)) && all(lessThanEqual(p,teJoinMax));
    }
    bool teInJoin(){ return teInJoinAt(teRoomPoint); }
    float teJoinBlendAt(vec3 p){
      float coord = teJoinAxis==0 ? p.x : (teJoinAxis==1 ? p.y : p.z);
      float lo = teJoinAxis==0 ? teJoinMin.x : (teJoinAxis==1 ? teJoinMin.y : teJoinMin.z);
      float hi = teJoinAxis==0 ? teJoinMax.x : (teJoinAxis==1 ? teJoinMax.y : teJoinMax.z);
      return smoothstep(lo,hi,coord);
    }
  #endif
  float teOuterEnvelopeWeight(vec3 p){
    vec3 border=min(p-teRegionMin,teRegionMax-p);
    float roof=teRoof.x-teRoof.y*abs(p.z)-p.y;
    float side=min(border.x,min(p.y-teRegionMin.y,roof));
    float portal=1.-smoothstep(tePortal.y-.03,tePortal.y+.14,abs(p.x-tePortal.x));
    portal*=1.-smoothstep(tePortalHeight.x,tePortalHeight.y,p.y);
    float front=teRegionMax.z-p.z;
    float back=p.z-teRegionMin.z;
    float threshold=mix(smoothstep(-.035,.094,front),smoothstep(-.19,.36,front),portal);
    return smoothstep(-.035,.094,min(side,back))*threshold;
  }
  float teRegionWeightAt(vec3 p){
    #ifdef TE_ZONES
      if(tePortalHeight.y>tePortalHeight.x){
        return teOuterEnvelopeWeight(p);
      }
      if(teInJoinAt(p))return 1.;
      int i=teZoneAt(p);
      if(i<0)return 0.;
      return smoothstep(0.,.22,teZoneMax[i].z-p.z);
    #else
      return teOuterEnvelopeWeight(p);
    #endif
  }
  float teRegionWeight(){
    return teRegionWeightAt(teRoomPoint);
  }
  vec3 teProbe(vec3 at,float layer){
    float extent=30.;
    #ifdef TE_ZONES
      extent*=float(TE_ZONES);
    #endif
    vec3 uv=(at+vec3(.5,.5,.5+teGrid.z*layer))/(teGrid*vec3(1.,1.,extent));
    vec4 v=texture(teField,uv);
    return v.rgb/max(v.a,.001);
  }
  vec3 teDirection(vec3 at,vec3 n,float component){
    vec3 weights=n*n;
    float layer=component*6.;
    return weights.x*teProbe(at,layer+(n.x<0.?1.:0.))+
      weights.y*teProbe(at,layer+(n.y<0.?3.:2.))+
      weights.z*teProbe(at,layer+(n.z<0.?5.:4.));
  }
  vec3 teCompose(vec3 at,vec3 n,float componentOffset){
    vec3 L=teSkyOn>0. ? teSkyOn*teDirection(at,n,teSkyComponent+componentOffset) : vec3(0.);
    if(max(max(teSunRGB.r,teSunRGB.g),teSunRGB.b)>0.)L+=teSunRGB*teDirection(at,n,3.+componentOffset);
    if(teFixture>0.)L+=teFixture*teDirection(at,n,4.+componentOffset);
    return L;
  }
  #ifdef TE_ZONES
    vec3 teInZoneAt(int zone,vec3 p,vec3 n){
      vec3 at=clamp((p-teZoneSampleMin[zone])/(teZoneSampleMax[zone]-teZoneSampleMin[zone]),0.,1.)*(teGrid-1.);
      return teCompose(at,n,float(zone)*5.);
    }
    int teNearestZoneAt(vec3 p){
      int z=teZoneAt(p);
      if(z>=0)return z;
      int best=0;
      float bestD=1e9;
      for(int i=0;i<TE_ZONES;i++){
        vec3 clamped=clamp(p,teZoneMin[i],teZoneMax[i]);
        vec3 d=p-clamped;
        float dist2=dot(d,d);
        if(dist2<bestD){ bestD=dist2; best=i; }
      }
      return best;
    }
  #endif
  vec3 teRadianceAt(vec3 p,vec3 worldNormal){
    vec3 n=normalize(teNormalLocal*worldNormal);
    #ifdef TE_ZONES
      if(teInJoinAt(p)){
        float blend=teJoinBlendAt(p);
        return mix(teInZoneAt(int(teJoinZones.x),p,n),teInZoneAt(int(teJoinZones.y),p,n),blend);
      }
      return teInZoneAt(teNearestZoneAt(p),p,n);
    #else
      vec3 at=clamp((p-teSampleMin)/(teSampleMax-teSampleMin),0.,1.)*(teGrid-1.);
      return teCompose(at,n,0.);
    #endif
  }
  vec3 teRadiance(vec3 worldNormal){
    return teRadianceAt(teRoomPoint,worldNormal);
  }`;
