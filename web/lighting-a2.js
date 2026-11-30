import * as T from 'three';
import {HDRLoader} from 'three/addons/loaders/HDRLoader.js';

const assetPath = 'assets/lighting-a2/';
const room = {west: -9.055, east: -.09, north: -7.26, south: -.09, floor: 2.68};

async function loadAtlas() {
  const [charts, bytes] = await Promise.all([
    fetch(assetPath + 'charts.json').then(r => r.json()),
    fetch(assetPath + 'daylight.rgba16f').then(r => r.arrayBuffer())
  ]);
  const [width, height] = charts.size;
  if (bytes.byteLength !== width * height * 8) throw Error('A2 lightmap size mismatch');
  const data = new Uint16Array(width * height * 4);
  const source = new DataView(bytes);
  for (let i = 0; i < data.length; i++) data[i] = source.getUint16(i * 2, true);
  const map = new T.DataTexture(data, width, height, T.RGBAFormat, T.HalfFloatType);
  map.colorSpace = T.LinearSRGBColorSpace;
  map.minFilter = map.magFilter = T.LinearFilter;
  map.needsUpdate = true;
  return {map, charts};
}

function sourceNodeName(object) {
  // GLTFLoader sanitizes Object3D.name for animation paths. userData.name
  // preserves the glTF node label, including on a multi-primitive parent.
  for (let node=object; node; node=node.parent) {
    if (typeof node.userData.name==='string') return node.userData.name;
  }
  return object.name;
}

function movableFurniture(label) {
  return /^(Furniture \| library (oak coffee|farmhouse (table|chair)|indigo kilim|braided dining)|Collected \| (coastal-sofa|Rockingchair_01)|Furniture \| sewn sea-blue)/.test(label);
}

function indoorDetail(o, label) {
  if (!/^(Collected \||Cabinet \||Furniture \||Curtains \||Joinery \| (window seat|woven pendants))/.test(label)) return false;
  if (/cut flowers|breakfast under roses|Porch elevation|Garden elevation/.test(label)) return false;
  o.geometry.computeBoundingBox();
  const bounds = o.geometry.boundingBox.clone().applyMatrix4(o.matrixWorld);
  return bounds.min.z > -7.36 && bounds.max.z < .04 && bounds.min.x > -9.16 && bounds.max.x < .04;
}

function contactShadows(renderer, labelFor) {
  // A floor-facing depth capture tracks the actual undersides/feet. Props can
  // move without leaving a shape in the architectural irradiance texture.
  const scene = new T.Scene(), actors = [];
  const span = [room.east - room.west, room.south - room.north];
  const target = new T.WebGLRenderTarget(512, 416, {magFilter:T.LinearFilter, minFilter:T.LinearFilter});
  const camera = new T.OrthographicCamera(-span[0]/2, span[0]/2, span[1]/2, -span[1]/2, .01, .52);
  camera.up.set(0, 0, 1);
  camera.position.set((room.west+room.east)/2, room.floor-.055, (room.north+room.south)/2);
  camera.lookAt(camera.position.x, room.floor+1, camera.position.z);
  const height = new T.ShaderMaterial({
    side:T.DoubleSide,
    vertexShader:`varying float h;
      void main(){vec4 w=modelMatrix*vec4(position,1.);h=w.y;gl_Position=projectionMatrix*viewMatrix*w;}`,
    fragmentShader:`varying float h;
      void main(){gl_FragColor=vec4(vec3(clamp((h-${room.floor.toFixed(2)})/.42,0.,1.)),1.);}`
  });
  function add(object) {
    const label=labelFor(object);
    if (!movableFurniture(label) || /kilim|braided dining/.test(label)) return;
    const proxy = new T.Mesh(object.geometry, height);
    proxy.matrixAutoUpdate = false;
    scene.add(proxy);
    actors.push({object, proxy});
  }
  let first = true;
  function update() {
    let changed = first;
    for (const {object, proxy} of actors) {
      object.updateWorldMatrix(true, false);
      let visible = !!object.parent;
      for (let p = object; p && visible; p = p.parent) visible = p.visible;
      if (proxy.visible !== visible || !proxy.matrix.equals(object.matrixWorld)) {
        proxy.visible = visible;
        proxy.matrix.copy(object.matrixWorld);
        proxy.matrixWorldNeedsUpdate = true;
        changed = true;
      }
    }
    if (!changed) return;
    first = false;
    const previous = renderer.getRenderTarget(), color = renderer.getClearColor(new T.Color()), alpha = renderer.getClearAlpha();
    renderer.setRenderTarget(target);
    renderer.setClearColor(0xffffff, 1);
    renderer.clear();
    renderer.render(scene, camera);
    renderer.setRenderTarget(previous);
    renderer.setClearColor(color, alpha);
  }
  return {add, update, texture:target.texture};
}

function shaderLogic(charts, windowLighting) {
  const number = n => Number(n).toFixed(6);
  const pair = a => 'vec2(' + a.map(number).join(',') + ')';
  const uv = (domain, axis, i) => {
    const a = domain.map(d => d[0]), b = domain.map(d => d[1]);
    const swizzle = axis.map(j => 'xyz'[j]).join('');
    return `if(chart==${i}) uv=(p.${swizzle}-${pair(a)})/(${pair(b)}-${pair(a)});`;
  };
  return `
varying vec3 a2World;
uniform sampler2D a2Day;
uniform sampler2D a2Contact;
uniform float a2Weather;
bool a2InRoom() {
  return a2World.x>${number(room.west)} && a2World.x<${number(room.east)}
      && a2World.z>${number(room.north)} && a2World.z<${number(room.south)}
      && a2World.y>=2.67 && a2World.y<7.404;
}
vec3 a2Sample(int chart) {
  vec3 p=vec3(a2World.x,-a2World.z,a2World.y);
  vec2 uv=vec2(0.);
  ${charts.domains.map((domain,i)=>uv(domain,charts.axes[i],i)).join('\n  ')}
  vec2 cell=vec2(float(chart%3),float(chart/3));
  uv=(cell*${number(charts.tile)}+${number(charts.padding)}+clamp(uv,0.,1.)*${number(charts.tile-2*charts.padding)})/${pair(charts.size)};
  return texture2D(a2Day,uv).rgb;
}
float a2Visibility(vec2 offset) {
  vec2 uv=(a2World.xz-${pair([room.west,room.north])}+offset)/${pair([room.east-room.west,room.south-room.north])};
  return smoothstep(.02,.67,texture2D(a2Contact,uv).r);
}
float a2ContactShade() {
  float a=.24*a2Visibility(vec2(0.));
  a+=.12*(a2Visibility(vec2(.045,0.))+a2Visibility(vec2(-.045,0.))+a2Visibility(vec2(0.,.045))+a2Visibility(vec2(0.,-.045)));
  a+=.07*(a2Visibility(vec2(.065,.065))+a2Visibility(vec2(-.065,.065))+a2Visibility(vec2(.065,-.065))+a2Visibility(vec2(-.065,-.065)));
  return mix(${windowLighting ? '.72' : '.59'},1.,a);
}
`;
}

function bindAtlas(material, atlases, weather, contact, surface, windowLighting) {
  const previous = material.onBeforeCompile;
  const source = shaderLogic(atlases.charts, windowLighting);
  const chart = {floor:'0', south:'1', north:'2', east:'3', roof:'(a2World.z>-3.675?4:5)'}[surface];
  const normals = {floor:'n.y>.95', south:'n.z<-.95', north:'n.z>.95', east:'n.x<-.95', roof:'n.y<-.8'};
  const condition = chart === undefined ? 'true' : 'a2InRoom() && '+normals[surface];
  const isFixed = chart !== undefined;
  const floorContact = surface === 'floor' || surface === 'rug';
  material.customProgramCacheKey = () => 'Tidehaven-A2/' + (windowLighting ? 'a21/' : '') + surface;
  material.onBeforeCompile = function(shader, renderer) {
    previous.call(this,shader,renderer);
    Object.assign(shader.uniforms, {a2Day:{value:atlases.map}, a2Contact:{value:contact.texture},a2Weather:weather});
    shader.vertexShader = 'varying vec3 a2World;\n' + shader.vertexShader.replace('#include <worldpos_vertex>', `#include <worldpos_vertex>
      vec4 a2Point = vec4(transformed,1.);
      #ifdef USE_INSTANCING
        a2Point=instanceMatrix*a2Point;
      #endif
      a2World=(modelMatrix*a2Point).xyz;`);
    shader.fragmentShader = source + (windowLighting?.indirect ?? '') + shader.fragmentShader;
    if(windowLighting) shader.fragmentShader = shader.fragmentShader.replace('#include <lights_fragment_begin>',windowLighting.direct);
    if(isFixed) {
      shader.fragmentShader = shader.fragmentShader.replace('#include <color_fragment>', `
        vec3 unoccluded = diffuseColor.rgb;
        #include <color_fragment>
        // GLB color here is legacy baked layout AO. Retain it outside the A2 room.
        if(a2InRoom()) diffuseColor.rgb=unoccluded;`);
    }
    shader.fragmentShader = shader.fragmentShader
      .replace('#include <lights_fragment_end>', `
      vec3 n=transformNormalByInverseViewMatrix(nonPerturbedNormal,viewMatrix);
      if(${condition}) {
        if(a2Weather<.5) {
          // Cycles' white Lambert indirect response is divided by pi. Three's
          // physical diffuse function expects irradiance before the Lambert BRDF.
          ${windowLighting
            ? isFixed
              ? `irradiance = irradiance*.41 + a2Sample(${chart})*PI*2.5; iblIrradiance *= .18;`
              : `if(a2InRoom()) { irradiance = irradiance*.60 + a2Sample(0)*PI*(1.05+.72*max(0.,-n.y)); iblIrradiance *= .27; }`
            : isFixed
              ? `irradiance = irradiance*.41 + a2Sample(${chart})*PI*1.8; iblIrradiance *= .18;`
              : `if(a2InRoom()) { irradiance = irradiance*.64 + a2Sample(0)*PI*(.50+.72*max(0.,-n.y)); iblIrradiance *= .27; }`}
        }
        ${floorContact ? 'if(a2InRoom()) { float a2Shade=a2ContactShade(); irradiance*=a2Shade; iblIrradiance*=a2Shade; }' : ''}
      }
      ${windowLighting ? `if(a2InRoom()) {
        vec3 normalWorld = transformNormalByInverseViewMatrix(normal,viewMatrix);
        irradiance += a2Weather<.5 ? windowIrradiance(normalWorld) : floorLampBounce(normalWorld);
      }` : ''}
      #include <lights_fragment_end>`);
  };
}

export async function createInteriorLighting(renderer, squall, mode) {
  const a21 = mode === 'a21';
  const [atlases, windowLighting] = await Promise.all([
    mode === 'a2' || a21 ? loadAtlas() : null,
    a21 ? import('./lighting-a21.js').then(m=>m.loadWindowLighting()) : null
  ]);
  const hdr = await new HDRLoader().setDataType(T.FloatType).loadAsync(assetPath + 'kloofendal.hdr');
  // Preserve multi-stop sky luminance. The sun is already a shadow-casting
  // directional light, so suppress the solar hotspot before convolution.
  const pixels = hdr.image.data;
  let peak = 0;
  const half = new Uint16Array(pixels.length);
  for (let i=0; i<pixels.length; i+=4) {
    const l = pixels[i]*.2126 + pixels[i+1]*.7152 + pixels[i+2]*.0722;
    peak = Math.max(peak,l);
    const scale = Math.min(1,12/Math.max(l,1e-7));
    for(let c=0;c<3;c++) half[i+c]=T.DataUtils.toHalfFloat(pixels[i+c]*scale);
    half[i+3]=T.DataUtils.toHalfFloat(1);
  }
  if (peak < 16) throw Error('A2 environment input is not scene-referred HDR');
  const sky = new T.DataTexture(half,hdr.image.width,hdr.image.height,T.RGBAFormat,T.HalfFloatType);
  sky.colorSpace = T.LinearSRGBColorSpace;
  sky.mapping = T.EquirectangularReflectionMapping;
  sky.magFilter = sky.minFilter = T.LinearFilter;
  sky.flipY = hdr.flipY;
  sky.needsUpdate = true;
  const pmrem = new T.PMREMGenerator(renderer);
  const dayEnvironment = pmrem.fromEquirectangular(sky);
  const nightEnvironment = pmrem.fromEquirectangular(squall);
  pmrem.dispose();
  sky.dispose();
  hdr.dispose();

  const labelFor = a21 ? sourceNodeName : o=>o.name;
  const contact = atlases ? contactShadows(renderer,labelFor) : null;
  const weather = {value:0}, indoor = [], clones = new Map();
  function assign(object, original) {
    const label=labelFor(object), name=original.name;
    let surface;
    if (label.startsWith('Structure') && name==='Interior lime') {
      surface = label.includes('Porch elevation')?'south':label.includes('Kitchen elevation')?'north':label.includes('Sea elevation')?'east':undefined;
    }
    if (label.startsWith('Structure') && name==='Floor') surface='floor';
    if (label.startsWith('Structure | roof and') && name==='Roof lining') surface='roof';
    if (a21 && !surface && label.startsWith('Structure | sleeping room') && name==='Interior lime') surface='partition';
    if (a21 && /^(Joinery \| roof beams|Structure \| roof and gables)/.test(label) && (name==='Oak'||name==='Warm wood')) surface='timber';
    if (name==='kilim_0' || name==='braided_0') surface='rug';
    const detail = indoorDetail(object,label) && !/^(Structure|Sash)/.test(label);
    if ((!atlases || !surface) && !detail) return original;
    // GLTFLoader's PBR values and textures are shared; shader and environment
    // overrides remain local to the selected scene nodes.
    const key=original.uuid+'/'+(surface ?? 'detail')+'/'+detail;
    if (!clones.has(key)) {
      const mat=original.clone();
      if (detail) {
        mat.envMap=dayEnvironment.texture;
        mat.envMapIntensity=.65;
        indoor.push(mat);
      }
      if (atlases) bindAtlas(mat,atlases,weather,contact,surface ?? 'detail',windowLighting);
      clones.set(key,mat);
    }
    return clones.get(key);
  }
  function setWeather(storm) {
    weather.value = +storm;
    for (const mat of indoor) {
      mat.envMap=storm?nightEnvironment.texture:dayEnvironment.texture;
      mat.envMapIntensity=storm?.48:.65;
    }
  }
  return {assign, setWeather, contact, movableFurniture:o=>movableFurniture(labelFor(o))};
}
