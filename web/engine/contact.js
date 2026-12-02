import * as T from 'three';

// A4's floor-facing depth pass, expressed in the building's local coordinates.
// Only registered moving props participate. Fixed geometry is already in Cycles.
export function createContactCapture(renderer, world) {
  const region=world.def.region;
  const floor=world.def.metrics.floorHeight;
  const min=new T.Vector2(region.min[0],region.min[2]);
  const max=new T.Vector2(region.max[0],region.max[2]);
  const span=max.clone().sub(min);
  const centre=min.clone().add(max).multiplyScalar(.5);
  const near=.013, depth=.38;
  const scene=new T.Scene();
  const camera=new T.OrthographicCamera(-span.x*.5,span.x*.5,span.y*.5,-span.y*.5,near,depth+.07);
  camera.up.set(0,0,1);
  camera.position.set(centre.x,floor-.045,centre.y);
  camera.lookAt(centre.x,floor+1,centre.y);
  let target=new T.WebGLRenderTarget(192,144,{depthBuffer:true});
  const whiteDummy=new T.DataTexture(new Uint8Array([255,255,255,255]),1,1);
  whiteDummy.needsUpdate=true;
  let hydrated=true;
  const uniforms={
    teContact:{value:target.texture},teContactMin:{value:min},teContactSpan:{value:span},
    teContactFloor:{value:floor}
  };
  const material=new T.ShaderMaterial({
    side:T.DoubleSide,
    uniforms:{heightFloor:{value:floor},heightRange:{value:depth}},
    vertexShader:`
      varying float localHeight;
      void main(){
        vec4 p=modelMatrix*vec4(position,1.);
        localHeight=p.y;
        gl_Position=projectionMatrix*viewMatrix*p;
      }`,
    fragmentShader:`
      uniform float heightFloor,heightRange;
      varying float localHeight;
      void main(){gl_FragColor=vec4(vec3(clamp((localHeight-heightFloor)/heightRange,0.,1.)),1.);}
    `,
  });
  const items=[];
  let dirty=true;
  const local=new T.Matrix4(), oldColor=new T.Color();
  function register(root){
    root.traverse(mesh=>{
      if(!mesh.isMesh || !['opaque','fabric'].includes(mesh.userData.materialClass))return;
      const proxy=new T.Mesh(mesh.geometry,material);
      proxy.matrixAutoUpdate=false;
      scene.add(proxy);
      items.push({mesh,proxy});
    });
    dirty=true;
  }
  function update(){
    if(!hydrated || !target)return;
    for(const {mesh,proxy} of items){
      mesh.updateWorldMatrix(true,false);
      local.multiplyMatrices(world.localFromWorld,mesh.matrixWorld);
      let visible=Boolean(mesh.parent);
      for(let p=mesh;p&&visible;p=p.parent)visible=p.visible;
      if(visible!==proxy.visible || !proxy.matrix.equals(local)){
        proxy.visible=visible;
        proxy.matrix.copy(local);
        proxy.matrixWorldNeedsUpdate=true;
        dirty=true;
      }
    }
    if(!dirty)return;
    dirty=false;
    const former=renderer.getRenderTarget();
    renderer.getClearColor(oldColor);
    const alpha=renderer.getClearAlpha();
    try {
      renderer.setRenderTarget(target);
      renderer.setClearColor(0xffffff,1);
      renderer.clear();
      renderer.render(scene,camera);
    } finally {
      renderer.setRenderTarget(former);
      renderer.setClearColor(oldColor,alpha);
    }
  }
  function evict(){
    if(!hydrated)return;
    hydrated=false;
    uniforms.teContact.value=whiteDummy;
    target?.dispose();
    target=null;
  }
  function hydrate(){
    if(hydrated)return;
    target=new T.WebGLRenderTarget(192,144,{depthBuffer:true});
    uniforms.teContact.value=target.texture;
    hydrated=true;
    dirty=true;
  }
  function dispose(){
    evict();
    whiteDummy.dispose();
    material.dispose();
  }
  const rtBytes = 192 * 144 * 8;
  return {
    register,update,evict,hydrate,dispose,
    get target(){return target;},
    get hydrated(){return hydrated;},
    get gpuVramBytes(){return hydrated ? rtBytes : 0;},
    vramBytes:rtBytes,
    uniforms,
  };
}

export const contactGLSL=`
  uniform sampler2D teContact;
  uniform vec2 teContactMin,teContactSpan;
  uniform float teContactFloor;
  float teContactVisibility(vec3 n){
    float onFloor=(1.-smoothstep(.035,.083,abs(teRoomPoint.y-teContactFloor)))*
      smoothstep(.75,.96,n.y);
    if(onFloor<=0.)return 1.;
    vec2 uv=(teRoomPoint.xz-teContactMin)/teContactSpan;
    vec2 t=vec2(.046)/teContactSpan;
    float h=.36*texture2D(teContact,uv).r;
    h+=.16*(texture2D(teContact,uv+vec2(t.x,0.)).r+texture2D(teContact,uv-vec2(t.x,0.)).r+
      texture2D(teContact,uv+vec2(0.,t.y)).r+texture2D(teContact,uv-vec2(0.,t.y)).r);
    return 1.-.45*onFloor*(1.-smoothstep(.04,.94,h));
  }`;
