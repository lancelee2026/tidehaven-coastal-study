import * as T from 'three';
export function ocean(waves,sky) {
  waves.wrapS=waves.wrapT=T.RepeatWrapping; waves.anisotropy=4;
  const uniforms={clock:{value:0},storm:{value:0},seaTint:{value:1},waves:{value:waves},skyMap:{value:sky}};
  const material=new T.ShaderMaterial({uniforms,transparent:true,depthWrite:false,vertexShader:`
    varying vec3 vWorld;uniform float clock,storm;
    void main(){
      vec4 p=modelMatrix*vec4(position,1.);
      float wave=sin(p.x*1.05+p.z*.38-clock*1.45+.55*sin(p.z*.49))+.48*sin(p.x*1.61-p.z*.76-clock*1.89);
      p.y+=wave*(.028+storm*.082);
      vWorld=p.xyz; gl_Position=projectionMatrix*viewMatrix*p;
    }`,fragmentShader:`
    uniform sampler2D waves,skyMap; uniform float clock,storm,seaTint;
    varying vec3 vWorld;
    float shore(float y){return 8.7+3.3*sin(y*.104-.30)+1.7*sin(y*.245+.4)+13.*exp(-((y-37.)*(y-37.)/100.))+27.*exp(-((y+78.)*(y+78.)/361.));}
    void main(){
      vec2 p=vWorld.xz; float t=clock*.027;float dist=length(cameraPosition-vWorld);
      vec4 a=texture2D(waves,p*vec2(.108,.088)+vec2(-t,t*.34));
      vec4 b=texture2D(waves,mat2(.74,.67,-.67,.74)*p*.256+vec2(-t*.57,t));
      vec4 c=texture2D(waves,p*.027+vec2(-t*.38,-t*.29));
      float far=1.-smoothstep(25.,145.,dist);
      vec2 slope=((a.rg-.5)*.44+(b.rg-.5)*.21*far+(c.rg-.5)*.37)*(1.+storm*.48);
      vec3 n=normalize(vec3(slope.x,1.,slope.y));vec3 view=normalize(cameraPosition-vWorld);
      float d=p.x-shore(-p.y);float deep=smoothstep(-1.5,16.,d);
      vec3 water=mix(vec3(.042,.43,.40),vec3(.009,.145,.28),deep);
      water.rg*=vec2(1.,seaTint); water*=.85+.26*c.b;
      float fr=.034+.61*pow(1.-max(dot(view,n),0.),3.);
      vec3 refl=reflect(-view,n);refl.y=abs(refl.y);
      vec2 uv=vec2(atan(refl.z,refl.x)/6.283185+.5,asin(clamp(refl.y,-1.,1.))/3.14159+.5);
      vec3 sky=texture2D(skyMap,uv).rgb;
      vec3 col=mix(water,sky*.66,fr);
      float glint=pow(max(dot(n,normalize(view+normalize(vec3(.50,.75,.43)))),0.),125.);
      col+=vec3(1.,.91,.72)*glint*.92;
      float trough=abs(a.b+b.b*.7-.87);
      col+=vec3(.24,.32,.22)*(1.-smoothstep(.012,.072,trough))*(1.-deep)*far*.42;
      float lip=d-.45+.37*sin(clock*.70+p.y*.42)+.46*(c.a-.5)+.25*(b.b-.5);
      float edge=(1.-smoothstep(.04,.48,abs(lip)))*smoothstep(.22,.57,b.a+.20*a.b);
      float wash=(1.-smoothstep(.44,2.1,abs(lip)))*(1.-smoothstep(.035,.15,abs(a.a+b.a*.59-.78)));
      col=mix(col,vec3(.88,.94,.90),clamp(edge*(.41+.28*smoothstep(.21,.74,c.a+b.b*.24))+wash*.46,0.,.77));
      col=mix(col,col*vec3(.12,.21,.32)+vec3(.008,.019,.036)+vec3(.16)*edge,storm*.95);
      float haze=smoothstep(55.,460.,dist)*.68;
      col=mix(col,mix(vec3(.19,.43,.64),vec3(.036,.069,.105),storm),haze);
      gl_FragColor=vec4(col,clamp(.26+.70*smoothstep(-.75,6.7,d)+fr*.21+edge+wash*.46,.24,1.));
      #include <tonemapping_fragment>
      #include <colorspace_fragment>
    }`});
  const geo=new T.PlaneGeometry(500,600,220,178);geo.rotateX(-Math.PI/2);
  const sea=new T.Mesh(geo,material);sea.position.x=210;sea.position.y=.034;sea.renderOrder=2;
  return {sea,uniforms};
}
