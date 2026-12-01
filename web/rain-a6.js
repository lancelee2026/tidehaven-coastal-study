import * as T from 'three';

// The building roof and the pergola strips mirror tools/blender/architecture.py.
export function outdoorRain(scene, walls, weather) {
  const anchors=[],parameters=[],ends=[];
  let state=471286;
  const random=()=>((state=Math.imul(1664525,state)+1013904223|0)>>>0)/4294967296;
  const count=8100;
  for(let i=0;i<count;i++){
    const near=i<5100;
    const x=near?random()*31-19:random()*74-35;
    const z=near?random()*27-14:random()*81-52;
    const seed=random(),speed=4.65+4.05*random(),length=.083+.26*random()**1.50;
    const opacity=.54+.46*random();
    anchors.push(x,seed*15,z,x,seed*15,z);
    parameters.push(speed,length,opacity,speed,length,opacity);
    ends.push(0,1);
  }
  const geo=new T.BufferGeometry();
  geo.setAttribute('position',new T.Float32BufferAttribute(anchors,3));
  geo.setAttribute('rainParams',new T.Float32BufferAttribute(parameters,3));
  geo.setAttribute('trail',new T.Float32BufferAttribute(ends,1));
  const material=new T.ShaderMaterial({
    transparent:true,depthWrite:false,
    uniforms:{uTime:{value:0},walls:{value:new T.Vector4(...walls)},
      wind:weather?.wind??{value:new T.Vector2(.164,.105)},rainStrength:weather?.rainStrength??{value:1}},
    vertexShader:`
    uniform float uTime;
    uniform vec4 walls;
    attribute vec3 rainParams;
    attribute float trail;
    varying float alpha;
    varying float vTrail;
    varying float depth;
    uniform vec2 wind;
    float roof(float z) { return 7.31-1.59*abs((-z-3.675)/3.675)+.19; }
    float exposed(vec3 p) {
      float h=roof(p.z);
      vec2 above=p.xz-wind*(h-p.y);
      h=roof(above.y);
      above=p.xz-wind*(h-p.y);
      bool shell=p.x>walls.x-.01 && p.x<walls.y+.01 && -p.z>walls.z-.01 && -p.z<walls.w+.01;
      if (shell && p.y<roof(p.z)) return 0.;
      if (p.y<h && above.x>walls.x-.43 && above.x<walls.y+.43 &&
          -above.y>walls.z-.43 && -above.y<walls.w+.43) return 0.;
      vec2 deck=p.xz-wind*(5.53-p.y);
      float slat=round((deck.x+8.13)/.456);
      bool strips=slat>=0. && slat<=9. && abs(deck.x-(-8.13+slat*.456))<.051 &&
        deck.y>-.13 && deck.y<3.30;
      if (p.y<5.60 && strips) return 0.;
      if (p.y<5.51 && deck.x>-8.25 && deck.x<-3.85 &&
          (abs(deck.y-.35)<.105 || abs(deck.y-2.94)<.105 ||
          (abs(deck.x+5.)<.075 && deck.y>.21 && deck.y<2.89))) return 0.;
      return 1.;
    }
    void main() {
      float y=mod(position.y-uTime*rainParams.x,15.);
      vec2 shift=wind*(15.-y);
      vec3 start=vec3(position.x+shift.x,y,position.z+shift.y);
      vec3 p=start+trail*rainParams.y*vec3(-wind.x,1.,-wind.y);
      depth=distance(cameraPosition,p);
      float visible=exposed(start)*exposed(p);
      alpha=visible*rainParams.z*smoothstep(.52,2.2,depth)*(1.-smoothstep(22.,49.,depth))
               *smoothstep(0.,.22,y)*(1.-smoothstep(14.51,15.,y));
      vTrail=trail;
      gl_Position=projectionMatrix*viewMatrix*vec4(p,1.);
    }`,
    fragmentShader:`
    varying float alpha;
    varying float vTrail;
    varying float depth;
    uniform float rainStrength;
    void main() {
      float profile = 1.-smoothstep(.20,1.,vTrail);
      float nearStreak = 1.-smoothstep(4.,20.,depth);
      vec3 skyScatter = mix(vec3(.082,.104,.139),vec3(.184,.216,.251),nearStreak);
      gl_FragColor=vec4(skyScatter,alpha*profile*mix(.24,.45,nearStreak)*rainStrength);
      #include <tonemapping_fragment>
      #include <colorspace_fragment>
    }`,
  });
  const rain=new T.LineSegments(geo,material);
  rain.name='A6 outdoor rain';
  rain.frustumCulled=false;
  scene.add(rain);
  function update(time,camera) {
    material.uniforms.uTime.value=time;
    const {x,y,z}=camera.position;
    const within=x>walls[0] && x<walls[1] && -z>walls[2] && -z<walls[3] && y<7.31;
    rain.renderOrder=within?3:6;
  }
  return {rain,update};
}
