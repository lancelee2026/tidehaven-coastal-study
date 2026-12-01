import * as T from 'three';

export const DETAIL_ASSETS='assets/details-a85/';

export async function loadDetails(models,loader) {
  const survey=fetch(DETAIL_ASSETS+'layout.json').then(r=>{
    if(!r.ok)throw Error('A8.5 detail survey missing');
    return r.json();
  });
  const [layout,modelsLayer,frame,sheet]=await Promise.all([
    survey,models.loadAsync(DETAIL_ASSETS+'details.glb'),
    loader.loadAsync(DETAIL_ASSETS+'bed-frame.jpg'),loader.loadAsync(DETAIL_ASSETS+'bed-sheet.jpg'),
  ]);
  return {layout,modelsLayer,albedo:new Map([
    ['A5 | bed | frame',frame],['A5 | bed | sheet',sheet],
  ])};
}

export function fitDetails(root,data) {
  const materials=new Map();
  root.traverse(o=>{if(o.isMesh && !materials.has(o.material.name))materials.set(o.material.name,o.material);});
  data.modelsLayer.scene.traverse(o=>{
    if(!o.isMesh || !o.material.name.startsWith('A85 reuse '))return;
    const original=materials.get(o.material.name.slice('A85 reuse '.length));
    if(!original)throw Error('A8.5 base material missing: '+o.material.name);
    if(original.vertexColors && !o.geometry.hasAttribute('color')){
      const source=original.name;
      if(!materials.has('A85 fitted '+source)){
        const m=original.clone();m.vertexColors=false;m.name='A85 fitted '+source;
        materials.set(m.name,m);
      }
      o.material=materials.get('A85 fitted '+source);
    }else o.material=original;
  });
  root.traverse(o=>{
    const texture=data.albedo.get(o.userData.name);
    if(!texture)return;
    const previous=o.material.map;
    texture.colorSpace=T.SRGBColorSpace;
    texture.flipY=false;
    texture.channel=previous.channel;
    texture.wrapS=previous.wrapS;
    texture.wrapT=previous.wrapT;
    o.material=o.material.clone();
    o.material.map=texture;
  });
  data.modelsLayer.scene.traverse(o=>{
    if(o.isMesh && o.userData.name.startsWith('A85 | charred split log')){
      o.material.color.setRGB(.33,.24,.19);
    }
  });
}

function flameGeometry() {
  const columns=6,rows=9;
  const points=[],coords=[],keys=[],faces=[];
  const tongues=[
    [-8.715,-5.96,2.950,.127,.32,.2],[-8.816,-5.715,2.953,.140,.41,2.2],
    [-8.791,-5.840,2.971,.145,.43,-.41],[-8.900,-5.894,2.943,.152,.38,1.84],
    [-8.853,-5.671,2.947,.102,.27,4.3],[-8.754,-5.756,2.973,.131,.33,2.83],
    [-8.88,-6.005,2.937,.095,.26,5.41],
  ];
  for(const [index,[x,z,y,width,height,angle]] of tongues.entries()){
    const offset=points.length/3;
    for(let j=0;j<=rows;j++)for(let i=0;i<=columns;i++){
      const u=i/columns,v=j/rows,rr=(u-.5)*width;
      points.push(x+rr*Math.sin(angle),y+v*height,z+rr*Math.cos(angle));
      coords.push(u,v);keys.push(index+1);
      if(i&&j){
        const a=offset+(j-1)*(columns+1)+i-1;
        faces.push(a,a+1,a+columns+2,a,a+columns+2,a+columns+1);
      }
    }
  }
  const geometry=new T.BufferGeometry();
  geometry.setIndex(faces);
  geometry.setAttribute('position',new T.Float32BufferAttribute(points,3));
  geometry.setAttribute('uv',new T.Float32BufferAttribute(coords,2));
  geometry.setAttribute('seed',new T.Float32BufferAttribute(keys,1));
  return geometry;
}

export function hearthFire(scene) {
  const material=new T.ShaderMaterial({
    side:T.DoubleSide,forceSinglePass:true,transparent:true,depthWrite:false,
    uniforms:{uTime:{value:0},night:{value:0}},
    vertexShader:`
      attribute float seed;
      uniform float uTime;
      varying vec2 flameUV;
      varying float key;
      void main(){
        vec3 p=position;
        float v=uv.y;
        p.x+=v*.017*sin(6.8*uTime+seed*4.92+v*4.);
        p.z+=v*.036*sin(4.2*uTime+seed*2.57+v*6.);
        flameUV=uv; key=seed;
        gl_Position=projectionMatrix*modelViewMatrix*vec4(p,1.);
      }`,
    fragmentShader:`
      uniform float uTime,night;
      varying vec2 flameUV;
      varying float key;
      float hash(vec2 v){return fract(sin(dot(v,vec2(127.1,311.7)))*43758.545313);}
      float noise(vec2 p){
        vec2 i=floor(p), f=fract(p);
        f=f*f*(3.-2.*f);
        return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
          mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
      }
      void main() {
        float t=uTime*(1.0+.083*key),v=flameUV.y;
        float turn=(noise(vec2(key+t*2.5,v*3.1-t*1.8))-.5)*.48*v;
        float height=.62+.18*sin(t*4.+key*5.1)+.13*sin(t*7.3+key);
        float wiggle=sin(v*10.-t*5.6+key)*.11*v;
        float w=(.43-.34*pow(v,.85))*(1.+.22*sin(v*16.-t*9.+key));
        float shape=1.-smoothstep(.62,1.,abs(flameUV.x-.5+turn+wiggle)/max(w,.035));
        shape*=smoothstep(.008,.135,v)*(1.-smoothstep(height-.18,height+.02,v));
        float stream=noise(vec2(flameUV.x*6.+key,v*9.-t*3.));
        float heat=(.63-.50*v)*shape+stream*.23;
        if(shape<.012)discard;
        vec3 ember=mix(vec3(.63,.069,.010),vec3(1.92,.42,.034),smoothstep(.07,.57,heat));
        ember=mix(ember,vec3(2.75,1.31,.25),smoothstep(.57,.86,heat));
        gl_FragColor=vec4(ember*mix(.57,1.,night),shape*mix(.78,.92,night)*mix(.69,1.,stream));
        #include <tonemapping_fragment>
        #include <colorspace_fragment>
      }`,
  });
  const fire=new T.Mesh(flameGeometry(),material);
  fire.name='A85 layered hearth flames';
  scene.add(fire);
  return material;
}
