import * as T from 'three';
import {marineSky} from './coast-weather-a7.js';

const waves = `
  uniform float clock, swell;
  uniform vec2 wind;
  vec3 oceanShape(vec2 p) {
    // metres, world anchored. Offshore swell approaches the cove. Short
    // chop follows the separate local wind, including in rain.
    vec2 along = normalize(wind);
    vec2 across = vec2(-along.y,along.x);
    vec2 dirs[5] = vec2[5](vec2(-.970,.243),vec2(-.854,-.520),
      vec2(-.574,.819),normalize(along+.41*across),normalize(along-.63*across));
    float k[5] = float[5](.366,.588,.924,1.47,2.66);
    float a[5] = float[5](.105,.059,.041,.020,.010);
    vec3 shape = vec3(0.);
    for (int i=0;i<5;i++) {
      float gust=i>2 ? (.69+2.0*length(wind)) : 1.;
      float phase=k[i]*dot(dirs[i],p)-clock*sqrt(9.81*k[i])*gust + float(i)*1.87;
      shape.x += a[i]*sin(phase);
      shape.yz += a[i]*k[i]*cos(phase)*dirs[i];
    }
    return shape*swell;
  }
`;

const bottom = `
  uniform sampler2D heights;
  uniform vec4 survey;
  float bedHeight(vec2 world) {
    // Same triangle split as Blender's exported mesh and walk.js.
    vec2 point = vec2(world.x,-world.y);
    vec2 span = survey.zw-survey.xy;
    vec2 edge = min(point-survey.xy,survey.zw-point);
    float inside = min(edge.x,edge.y);
    if (inside < 0.) return -5.;
    ivec2 size = textureSize(heights,0);
    vec2 g = clamp((point-survey.xy)/span*vec2(size-1),vec2(0.),vec2(size-1)-.001);
    ivec2 i = ivec2(g);
    vec2 f = fract(g);
    float a = texelFetch(heights,i,0).r;
    float b = texelFetch(heights,i+ivec2(1,0),0).r;
    float c = texelFetch(heights,i+ivec2(1,1),0).r;
    float d = texelFetch(heights,i+ivec2(0,1),0).r;
    float h = a + (f.x>=f.y ? f.x*(b-a)+f.y*(c-b) : f.x*(c-d)+f.y*(d-a));
    return mix(-5.,h,smoothstep(0.,4.,inside));
  }
`;

function seaGrid() {
  // Dense around the playable shore. The wider last strips already
  // converge to the horizon shader, so they can be much coarser.
  const xs=[-300,-86,-47],zs=[-420,-140,-74];
  for (let x=-37;x<=78;x+=.65) xs.push(x);
  for (let z=-71;z<=43;z+=.70) zs.push(z);
  xs.push(82,96,119,155,209,275,350,440);
  zs.push(48,59,79,112,161,227,307,420);
  const vertices=[],indices=[];
  for (const z of zs) for (const x of xs) vertices.push(x,.034,z);
  for (let j=0;j<zs.length-1;j++) for (let i=0;i<xs.length-1;i++) {
    const p=j*xs.length+i, next=p+xs.length;
    indices.push(p,next,next+1,p,next+1,p+1);
  }
  const geometry=new T.BufferGeometry();
  geometry.setAttribute('position',new T.Float32BufferAttribute(vertices,3));
  geometry.setIndex(indices);
  return geometry;
}

export function coastalWater(scene,ripples,weather,heightSamples,grid,shoreRefinement=false) {
  const [xMin,xMax,yMin,yMax,nx,ny] = grid;
  const heights = new T.DataTexture(heightSamples,nx,ny,T.RedFormat,T.FloatType);
  heights.needsUpdate = true;
  ripples.wrapS=ripples.wrapT=T.RepeatWrapping;
  ripples.anisotropy=4;
  const uniforms = {...weather.uniforms,
    ripples:{value:ripples},heights:{value:heights},survey:{value:new T.Vector4(xMin,yMin,xMax,yMax)}};
  const material = new T.ShaderMaterial({
    uniforms,transparent:true,depthWrite:false,
    vertexShader:`
      ${waves}
      varying vec3 vWorld;
      varying vec2 vSlope;
      void main() {
        vec3 p = (modelMatrix*vec4(position,1.)).xyz;
        vec3 shape = oceanShape(p.xz);
        float fade = 1.-smoothstep(62.,112.,length(p.xz-cameraPosition.xz));
        p.y += shape.x * fade;
        vSlope = shape.yz * fade;
        vWorld = p;
        gl_Position = projectionMatrix*viewMatrix*vec4(p,1.);
      }
    `,
    fragmentShader:`
      ${marineSky}
      ${bottom}
      uniform sampler2D ripples;
      uniform float clock, sunlight, seaRoughness;
      uniform vec2 wind;
      uniform vec3 sunDirection;
      varying vec3 vWorld;
      varying vec2 vSlope;

      void main() {
        vec2 p = vWorld.xz;
        vec3 ray = vWorld-cameraPosition, view = -normalize(ray);
        float distanceToWater = length(ray);
        float depth = vWorld.y-bedHeight(p);
        if (depth < .001) discard;

        float detail = 1.-smoothstep(13.,72.,distanceToWater);
        vec4 riffle = texture2D(ripples,p*.37-clock*wind*.41);
        vec4 lace = texture2D(ripples,mat2(.79,-.61,.61,.79)*p*.68+clock*wind*.137+vec2(.18,.21));
        vec4 bands = texture2D(ripples,mat2(.92,.392,-.392,.92)*p*.068-clock*wind*.078);
        float bandFade = 1.-smoothstep(42.,147.,distanceToWater);
        vec2 rippleSlope = ((riffle.rg-.5)*.25+(lace.rg-.5)*.125)*detail;
        vec2 broadSlope = (bands.rg-.5)*.25*bandFade;
        float footing = min(1.,.46+depth*2.9);
        vec2 slope = vSlope + (rippleSlope+broadSlope)*(1.+.64*storm)*footing;
        vec3 normal = normalize(vec3(-slope.x,1.,-slope.y));
        float NoV = max(dot(normal,view),0.);
        float fresnel = .0204 + .9796*pow(1.-NoV,5.);
        vec3 reflected = reflect(-view,normal);
        float crestShadow = mix(.67,1.,smoothstep(-.18,.045,reflected.y));
        reflected.y = abs(reflected.y);
        float roughness = seaRoughness + .19*(1.-detail);
        vec3 reflection = skyRadiance(reflected,1.+roughness*8.0)*crestShadow;
        float opticalPath = max(depth,0.)/max(.38,NoV);
        vec3 shallow = mix(vec3(.105,.251,.199),vec3(.022,.048,.053),storm);
        vec3 deep = mix(vec3(.018,.109,.137),vec3(.009,.023,.032),storm);
        vec3 body = mix(deep,shallow,exp(-vec3(.90,.59,.43)*opticalPath));
        body *= mix(.90,1.07,bands.b);
        vec3 color = mix(body,reflection,fresnel);

        // A broad, bounded sun lobe that fades before the ripples alias.
        vec3 halfLight = normalize(view+sunDirection);
        float lobe = pow(max(dot(normal,halfLight),0.),mix(132.,38.,roughness));
        color += vec3(1.,.87,.71)*sunlight*.45*lobe*bandFade*max(0.,dot(normal,sunDirection));

        // The active shorebreak follows inundated terrain. A second moving
        // band leaves fine, irregular traces behind the incoming crest.
        float phase = depth*31. + clock*2.63 + (bands.b-.5)*3.1 + p.y*.27;
        float breakLine = smoothstep(.67,.98,cos(phase))*smoothstep(.012,.085,depth)
          *(1.-smoothstep(.17,.43,depth));
        float wash = (1.-smoothstep(.055,.36,depth))*smoothstep(.025,.13,depth);
        float broken = smoothstep(.32,.76, .57*riffle.b+.43*lace.a + .26*(bands.a-.5));
        float tendrils = 1.-smoothstep(.025,.19,abs(riffle.a+.62*lace.b-.79));
        float foam = detail * (breakLine*broken*.76+wash*tendrils*broken*.38);
        float windCrest = smoothstep(.058,.12,vWorld.y-.034)*smoothstep(.57,.79,riffle.b)*detail;
        foam += windCrest*(.12+.30*storm)*smoothstep(.4,2.,depth);
        ${shoreRefinement?`
        float daylightBreak=breakLine*broken*(.69+.08*bands.a);
        float washPatches=smoothstep(.34,.67,bands.a+.18*lace.a);
        float daylightWash=wash*tendrils*broken*washPatches*.085;
        float daylightCrests=windCrest*.035*smoothstep(.42,1.8,depth);
        foam=mix(detail*(daylightBreak+daylightWash)+daylightCrests,foam,storm);
        `:''}
        color = mix(color,mix(vec3(.62,.68,.66),vec3(.103,.134,.156),storm),min(.78,foam));

        float distanceHaze = 1.-exp(-extinction*distanceToWater);
        float boundary = smoothstep(148.,266.,distanceToWater);
        color = mix(color,airlight(-view),distanceHaze*.88);
        color = mix(color,farSea(-view),boundary);
        float cover = clamp(1.-exp(-opticalPath*4.5)+fresnel*.43+foam*.60,0.,1.);
        gl_FragColor = vec4(color,mix(cover,1.,boundary));
        #include <tonemapping_fragment>
        #include <colorspace_fragment>
      }
    `,
  });
  const sea = new T.Mesh(seaGrid(),material);
  sea.name='A7 coastal water';
  sea.renderOrder=2;
  scene.add(sea);
  return {sea,uniforms};
}

export function marineBackdrop(scene, uniforms) {
  const material = new T.ShaderMaterial({
    uniforms,side:T.BackSide,depthTest:false,depthWrite:false,
    vertexShader:`
      varying vec3 direction;
      void main() {
        direction = position;
        gl_Position = projectionMatrix*vec4(mat3(viewMatrix)*position,1.);
      }
    `,
    fragmentShader:`
      ${marineSky}
      varying vec3 direction;
      void main() {
        vec3 ray = normalize(direction);
        float edge = max(.0018,fwidth(ray.y)*2.);
        vec3 color = mix(farSea(ray),skyRadiance(ray,0.),smoothstep(-edge,edge,ray.y));
        gl_FragColor = vec4(color,1.);
        #include <tonemapping_fragment>
        #include <colorspace_fragment>
      }
    `,
  });
  const backdrop=new T.Mesh(new T.SphereGeometry(60,48,24),material);
  backdrop.name='A7 marine sky';
  backdrop.renderOrder=-100;
  backdrop.frustumCulled=false;
  scene.add(backdrop);
  return backdrop;
}

export function bindMarineFog(material, horizon) {
  const previous = material.onBeforeCompile;
  const key = material.customProgramCacheKey();
  material.customProgramCacheKey=()=>key+'|A7 linear airlight';
  material.onBeforeCompile=function(shader,renderer) {
    previous.call(this,shader,renderer);
    shader.uniforms.marineAirlight=horizon;
    shader.fragmentShader='uniform vec3 marineAirlight;\n'+shader.fragmentShader
      .replace('#include <fog_fragment>','')
      .replace('#include <tonemapping_fragment>',`
        #ifdef USE_FOG
          float mist=1.-exp(-pow(vFogDepth*fogDensity,2.));
          gl_FragColor.rgb=mix(gl_FragColor.rgb,marineAirlight,mist);
        #endif
        #include <tonemapping_fragment>
      `);
  };
}

export function bindPorchEnamel(material, position, strength=1) {
  const key = material.customProgramCacheKey();
  const previous = material.onBeforeCompile;
  material.customProgramCacheKey=()=>key+'|A7 porch self-light';
  material.onBeforeCompile=function(shader,renderer) {
    previous.call(this,shader,renderer);
    shader.uniforms.porchLamp={value:position};
    shader.uniforms.porchSelfStrength={value:strength};
    const pointLight='getPointLightInfo( pointLight, geometryPosition, directLight );';
    const lights=T.ShaderChunk.lights_fragment_begin.replace(pointLight,`
      ${pointLight}
      if(length((viewMatrix*vec4(porchLamp,1.)).xyz-pointLight.position)<.01) {
        // Approximate the bulb's finite size and occlusion by the socket.
        // Only the enamel receives this correction. The pergola stays lit.
        float fixtureDistance=length(geometryPosition-pointLight.position);
        directLight.color*=min(1.,(.027+.46*fixtureDistance*fixtureDistance)*porchSelfStrength);
      }
    `);
    shader.fragmentShader='uniform vec3 porchLamp; uniform float porchSelfStrength;\n'+shader.fragmentShader.replace('#include <lights_fragment_begin>',lights);
  };
}

export function fitLandmark(scene, uniforms) {
  const parts=[];
  scene.traverse(object=>{
    if(object.userData.name?.startsWith('Landmark | gaff cutter'))parts.push(object);
  });
  if(!parts.length)return null;
  const pivot=new T.Group();
  pivot.position.set(49,.10,-18.45);
  scene.add(pivot);
  for (const part of parts)pivot.attach(part);
  const phase=.366*(-.970*49+.243*-18.45);
  return time=>{
    const wave=phase-time*Math.sqrt(9.81*.366);
    const swell=uniforms.swell.value;
    pivot.position.y=.011 + .105*swell*Math.sin(wave);
    pivot.rotation.z=.025*swell*Math.cos(wave);
  };
}
