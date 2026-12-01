import * as T from 'three';

const PATH = 'assets/windows-a6/';
const WIDTH = 128, HEIGHT = 64;

async function panorama(file, path=PATH) {
  const response = await fetch(path+file);
  if (!response.ok) throw Error('Missing window reflection: '+file);
  const bytes = new DataView(await response.arrayBuffer());
  const count = WIDTH*HEIGHT*4;
  if (bytes.byteLength !== count*2) throw Error('Invalid window reflection size: '+file);
  const data = Uint16Array.from({length:count},(_,i)=>bytes.getUint16(i*2,true));
  const texture = new T.DataTexture(data,WIDTH,HEIGHT,T.RGBAFormat,T.HalfFloatType);
  texture.colorSpace = T.LinearSRGBColorSpace;
  texture.wrapS = T.RepeatWrapping;
  texture.minFilter = texture.magFilter = T.LinearFilter;
  texture.needsUpdate = true;
  return texture;
}

async function layout() {
  const response = await fetch(PATH+'layout.json');
  if (!response.ok) throw Error('Missing A6 window survey');
  return response.json();
}

export async function loadA6Windows(models, detailAssets) {
  const [survey,textiles,mainDay,mainStorm,bedDay,bedStorm] = await Promise.all([
    layout(),models.loadAsync(PATH+'textiles.glb'),
    panorama('main-day.rgba16f'),panorama('main-storm.rgba16f',detailAssets),
    panorama('bedroom-day.rgba16f'),panorama('bedroom-storm.rgba16f',detailAssets),
  ]);
  return {survey,textiles:textiles.scene,
    reflections:{main:[mainDay,mainStorm],bedroom:[bedDay,bedStorm]}};
}

export function fitA6Textiles(root, a6, weather) {
  const materials = new Map(), objects = new Map(), cotton = new Map();
  root.traverse(o=>{
    if (o.isMesh && typeof o.userData.name==='string') objects.set(o.userData.name,o);
  });
  a6.textiles.traverse(o=>{
    if (!o.isMesh) return;
    const patch = a6.survey.patches[o.userData.name];
    const original = patch && objects.get(patch.materialFrom);
    if (!original) throw Error('Missing textile material source: '+o.userData.name);
    const source = original.material;
    if (!materials.has(source)) {
      const mat = source.clone();
      // The replacement meshes carry geometry and UVs. The old cabinet
      // meshes' baked vertex accessibility doesn't apply to the new hanger.
      mat.vertexColors = false;
      if (patch.kind==='cotton') {
        mat.name = 'A6 cotton '+source.name;
        mat.side = T.DoubleSide;
        mat.transparent = false;
        mat.depthWrite = true;
        mat.roughness = .88;
        if (mat.normalMap) mat.normalScale.multiplyScalar(.70);
      } else if (o.userData.name==='A6 | rail towel') {
        mat.side = T.DoubleSide;
      }
      materials.set(source,mat);
    }
    o.material = materials.get(source);
    if (patch.kind==='cotton') cotton.set(o.material,weather);
  });
  for (const label of a6.survey.retire) {
    const object = objects.get(label);
    if (!object) throw Error('Missing A5 textile to retire: '+label);
    object.removeFromParent();
  }
  for (const window of a6.survey.windows) {
    const original = objects.get('Sash | '+window.label+' · Casement glass');
    if (!original) throw Error('Missing A5 window: '+window.id);
    original.removeFromParent();
  }
  root.add(a6.textiles);
  return cotton;
}

export function bindCotton(material, weather) {
  const before = material.onBeforeCompile;
  const key = material.customProgramCacheKey();
  material.customProgramCacheKey = ()=>key+'|A6 cotton';
  material.onBeforeCompile = function(shader,renderer) {
    before.call(this,shader,renderer);
    shader.uniforms.a6Storm = weather;
    shader.fragmentShader = 'uniform float a6Storm;\n'+shader.fragmentShader.replace(
      '#include <lights_fragment_end>', `
      #include <lights_fragment_end>
      // A small diffuse transmission term on a thin, woven opaque surface.
      // Depth remains solid, so exterior rain cannot paint through the cloth.
      float throughFibre = (gl_FrontFacing ? .78 : 1.) * mix(.036,.006,a6Storm);
      reflectedLight.indirectDiffuse += diffuseColor.rgb * throughFibre;
    `);
  };
}

const vertex = `
attribute vec2 paneUV;
attribute float paneKey;
varying vec2 vPane;
varying float vKey;
varying vec3 vWorld;
void main() {
  vPane = paneUV;
  vKey = paneKey;
  vWorld = (modelMatrix * vec4(position, 1.)).xyz;
  gl_Position = projectionMatrix * viewMatrix * vec4(vWorld, 1.);
}
`;

const fragment = `
varying vec2 vPane;
varying float vKey;
varying vec3 vWorld;
uniform vec3 outward, tangent, probe, roomLow, roomHigh;
uniform sampler2D localReflection, outdoorReflection;
uniform vec3 lightPos[REFLECTION_LIGHTS], lightColor[REFLECTION_LIGHTS];
uniform float storm, clock;

float h(vec2 v) {
  vec3 p = fract(vec3(v.xyx)*.1031);
  p += dot(p, p.yzx+33.33);
  return fract((p.x+p.y)*p.z);
}
vec3 bead(vec2 p, float scale, float key) {
  vec2 cell = floor(p*scale), f = fract(p*scale);
  cell += vec2(key*5.27, key*.74);
  float show = h(cell);
  vec2 shift = vec2(h(cell+6.33),h(cell-18.4));
  float radius = .115+.135*h(cell-9.7);
  vec2 rel = (f - (.22+.56*shift))/radius;
  rel.y *= .92;
  float b = dot(rel,rel);
  float edge = max(0.,1.-b);
  float density = .5+.5*sin(4.1*p.x+key)*sin(3.6*p.y-key*.52);
  float lit = smoothstep(0.,.43,edge)*step(.53+.15*density,show);
  return vec3(rel*edge*lit,lit);
}
vec3 flow(vec2 p, float columns, float key) {
  float i = floor(p.x*columns);
  float speed = .073+.241*h(vec2(i,key+7.1));
  float stepped = (p.y+clock*speed)*(2.1+1.22*h(vec2(i,key)));
  float j = floor(stepped);
  vec2 cell = vec2(i+key*13.53,j+key*.76);
  float show = step(.60,h(cell+9.5));
  float fromHead = fract(stepped)-(.22+.32*h(cell-6.6));
  float center = .27+.45*h(cell+.75)+.034*sin(fromHead*10.+i*.62);
  float dx = fract(p.x*columns)-center;
  float r = .077+.148*h(cell+17.1);
  vec2 q = vec2(dx/r, fromHead/(.022+.041*h(cell-9.4)));
  float shape = max(0.,1.-dot(q,q));
  float run = smoothstep(.014,.04,fromHead)
              *(1.-smoothstep(.11,.15+.25*h(cell+3.5),fromHead));
  float tail = run * exp(-dx*dx/(r*r*.19));
  return show*vec3(q*shape+vec2(dx/r*tail*.56,-tail*.09),max(shape,tail*.42));
}
vec2 spherical(vec3 direction) {
  direction = normalize(direction);
  return vec2(atan(direction.z,direction.x)*.159154943+.5,
              asin(clamp(direction.y,-1.,1.))*.318309886+.5);
}
vec3 projected(vec3 origin, vec3 ray) {
  // Correct most of the off-axis drift in a single captured room per probe.
  vec3 safe = mix(vec3(-1.),vec3(1.),step(vec3(0.),ray))*max(abs(ray),vec3(.0001));
  vec3 dist = (mix(roomLow,roomHigh,step(vec3(0.),ray))-origin)/safe;
  float reach = max(.10,min(dist.x,min(dist.y,dist.z)));
  return origin+ray*reach-probe;
}
void main() {
  vec3 toEye = normalize(cameraPosition-vWorld);
  bool inside = dot(outward,toEye)<0.;
  vec3 n = inside ? -outward : outward;
  vec3 water = vec3(0.);
  if (storm>.5) {
    // Two independently seeded bead scales and two irregular runoff streams.
    // The field is fixed to the glass and attenuates when below a pixel.
    float footprint = max(length(dFdx(vPane)),length(dFdy(vPane)));
    vec3 small = bead(vPane,63.,vKey)*.56*(1.-smoothstep(.004,.012,footprint));
    vec3 large = bead(vPane+.136,27.,vKey+149.)*.92*(1.-smoothstep(.010,.025,footprint));
    vec3 runoff = flow(vPane,16.3,vKey) + .65*flow(vPane+.104,11.3,vKey+37.);
    water = small+large+runoff*(1.-smoothstep(.013,.032,footprint));
  }
  vec3 surface = normalize(n + tangent*water.x*1.42 + vec3(0.,water.y*1.42,0.));
  vec3 ray = reflect(-toEye,surface);
  float edge = 1.-clamp(dot(surface,toEye),0.,1.);
  float grazing = pow(edge,4.);
  float wet = min(water.z,1.);
  vec3 color;
  if (inside) {
    vec2 at = spherical(projected(vWorld,ray));
    color = texture2D(localReflection,at).rgb*.62;
    vec2 blur = vec2(.008,.004);
    color += (texture2D(localReflection,at+blur).rgb+
              texture2D(localReflection,at-blur).rgb)*.19;
    if (storm>.5) {
      // Broadened reflections of the actual fixtures. Tiny droplet normals
      // see a different part of these lobes than the flat dry surface.
      for (int i=0;i<REFLECTION_LIGHTS;i++) {
        vec3 delta = lightPos[i]-vWorld;
        float facing = max(0.,dot(ray,normalize(delta)));
        color += lightColor[i]*exp2(-56.*(1.-facing))/(1.+.52*dot(delta,delta));
      }
      vec3 sky = texture2D(outdoorReflection,spherical(ray)).rgb;
      color = mix(color, sky, wet * .13);
    }
  } else {
    color = texture2D(outdoorReflection,spherical(ray)).rgb;
  }
  // Clear transmission in the normal view, more reflection at a glancing
  // angle. Beads change the reflection normal and its local strength.
  float coverage = .032+.23*grazing + wet*(.32+.17*grazing);
  gl_FragColor=vec4(color,coverage);
  #include <tonemapping_fragment>
  #include <colorspace_fragment>
}
`;

function panes(window, material, seed) {
  const positions=[],uv=[],keys=[],indices=[];
  const right = new T.Vector3(window.normal[2],0,-window.normal[0]);
  for (const [i,pane] of window.panes.entries()) {
    const [w,h] = pane.size, start=positions.length/3;
    for (const [u,v] of [[0,0],[1,0],[1,1],[0,1]]) {
      positions.push(pane.center[0]+right.x*w*(u-.5),
        pane.center[1]+h*(v-.5),pane.center[2]+right.z*w*(u-.5));
      uv.push(u*w,v*h);keys.push(seed*4+i+1);
    }
    indices.push(start,start+1,start+2,start,start+2,start+3);
  }
  const geo=new T.BufferGeometry();
  geo.setAttribute('position',new T.Float32BufferAttribute(positions,3));
  geo.setAttribute('paneUV',new T.Float32BufferAttribute(uv,2));
  geo.setAttribute('paneKey',new T.Float32BufferAttribute(keys,1));
  geo.setIndex(indices);
  const mesh=new T.Mesh(geo,material);
  mesh.name='A6 glass '+window.id;
  mesh.renderOrder=4;
  return mesh;
}

function bindSheer(material) {
  const before=material.onBeforeCompile;
  const key=material.customProgramCacheKey();
  material.customProgramCacheKey=()=>key+'|A6 sheer';
  material.onBeforeCompile=function(shader,renderer) {
    before.call(this,shader,renderer);
    shader.fragmentShader=shader.fragmentShader.replace('#include <opaque_fragment>', `
      // Oblique sightlines traverse more threads. Keep head-on views
      // translucent while reducing the sharpness of droplets through folds.
      float clothAngle=abs(dot(normal, normalize(vViewPosition)));
      float pathLength=mix(1.08,1.73,pow(1.-clamp(clothAngle,0.,1.),1.4));
      diffuseColor.a=1.-pow(max(.0001,1.-diffuseColor.a),pathLength);
      #include <opaque_fragment>
    `);
  };
}

export function windowSurfaces(scene,a6,sky,squall,storm,fixtures) {
  const group = new T.Group();
  const panesById = new Map();
  const reflectedLights=fixtures[0].id ? fixtures.filter(p=>p.reflect || ['dining','porch','bedside','floor'].includes(p.id)):
    [1,3,4,6].map(index=>fixtures[index]);
  const lightPos={value:reflectedLights.map(light=>new T.Vector3().fromArray(light.position))};
  const lightColor={value:reflectedLights.map(light=>new T.Color(light.color).multiplyScalar(light.intensity*(light.reflect??.48)))};
  a6.survey.windows.forEach((window,i)=>{
    if (!window.closed) return;
    const reflection = a6.survey.probes[window.room];
    const outward = new T.Vector3().fromArray(window.normal);
    const material = new T.ShaderMaterial({
      defines:{REFLECTION_LIGHTS:reflectedLights.length},
      transparent:true,depthWrite:false,side:T.DoubleSide,forceSinglePass:true,
      vertexShader:vertex,fragmentShader:fragment,
      uniforms:{outward:{value:outward}, tangent:{value:new T.Vector3(outward.z,0,-outward.x)},
        probe:{value:new T.Vector3().fromArray(reflection.position)},
        roomLow:{value:new T.Vector3().fromArray(reflection.box[0])},
        roomHigh:{value:new T.Vector3().fromArray(reflection.box[1])},
        localReflection:{value:a6.reflections[window.room][0]},outdoorReflection:{value:sky},
        storm,clock:{value:0},lightPos,lightColor},
    });
    const mesh=panes(window,material,i);
    group.add(mesh);
    panesById.set(window.id,{window,material});
  });
  scene.add(group);
  const sea=a6.survey.windows.find(window=>window.id==='sea');
  const curtain=[];
  const sheer=new Set();
  scene.traverse(o=>{
    if (o.isMesh && o.material.name==='curtains_open_fabric_0') {
      o.material.depthWrite=false;
      curtain.push(o);
      sheer.add(o.material);
    }
  });
  for (const material of sheer) bindSheer(material);
  function setWeather(wet) {
    for (const {window,material} of panesById.values()) {
      material.uniforms.localReflection.value=a6.reflections[window.room][Number(wet)];
      material.uniforms.outdoorReflection.value=wet?squall:sky;
    }
  }
  function update(time,camera) {
    for (const {material} of panesById.values()) material.uniforms.clock.value=time;
    // Both surfaces are transparent, so reverse just this pair when the
    // observer crosses its physical plane. Cotton curtains use opaque depth.
    const inside = camera.position.x < sea.panes[0].center[0];
    // The unchanged translucent ocean draws at 2, behind both surfaces.
    for (const object of curtain) object.renderOrder=inside?5:3;
  }
  return {group,setWeather,update};
}
