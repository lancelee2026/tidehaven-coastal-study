import * as T from 'three';

export function createWalk(camera, canvas, world) {
  const keys = new Set();
  const angles = new T.Euler(0, 0, 0, 'YXZ');
  const output = new T.Vector3(), local = new T.Vector3();
  const right = new T.Vector3(), forward = new T.Vector3();
  const controls = new Set(['KeyW','KeyA','KeyS','KeyD','ArrowUp','ArrowDown','ArrowLeft','ArrowRight']);
  const look = (dx, dy) => {
    angles.setFromQuaternion(camera.quaternion, 'YXZ');
    angles.y -= dx*.0022;
    angles.x = T.MathUtils.clamp(angles.x-dy*.0022, -1.45, 1.43);
    camera.quaternion.setFromEuler(angles);
  };
  canvas.addEventListener('click', () => {
    canvas.focus();
    if (document.pointerLockElement !== canvas) canvas.requestPointerLock?.()?.catch(()=>{});
  });
  document.addEventListener('mousemove', e => {
    if (document.pointerLockElement === canvas) look(e.movementX, e.movementY);
  });
  document.addEventListener('keydown', e => {
    if (!controls.has(e.code) || e.target instanceof HTMLSelectElement) return;
    e.preventDefault();
    keys.add(e.code);
  });
  document.addEventListener('keyup', e => keys.delete(e.code));
  addEventListener('blur', () => keys.clear());

  function blocked(x, z) {
    const [xmin,xmax,zmin,zmax] = world.def.metrics.walkBounds;
    if (x < xmin || x > xmax || z < zmin || z > zmax) return true;
    const r = .19 / world.scale;
    return world.def.colliders.some(([a,b,c,d]) => x > a-r && x < b+r && z > c-r && z < d+r);
  }
  function advance(dt) {
    const k = key => Number(keys.has(key));
    if (k('ArrowLeft') || k('ArrowRight')) look((k('ArrowRight')-k('ArrowLeft'))*dt*760, 0);
    const f = Number(keys.has('KeyW')||keys.has('ArrowUp'))-Number(keys.has('KeyS')||keys.has('ArrowDown'));
    const s = k('KeyD')-k('KeyA');
    if (!f && !s) return;
    camera.getWorldDirection(forward);
    forward.y = 0;
    forward.normalize();
    right.crossVectors(forward, camera.up);
    output.copy(camera.position).addScaledVector(forward, f*dt*2.18).addScaledVector(right, s*dt*2.18);
    output.applyMatrix4(world.localFromWorld);
    local.copy(camera.position).applyMatrix4(world.localFromWorld);
    const distance = local.distanceTo(output);
    const steps = Math.max(1, Math.ceil(distance/.074));
    const dx = (output.x-local.x)/steps, dz = (output.z-local.z)/steps;
    for (let i=0;i<steps;i++) {
      if (!blocked(local.x+dx, local.z)) local.x += dx;
      if (!blocked(local.x, local.z+dz)) local.z += dz;
    }
    camera.position.copy(local.applyMatrix4(world.group.matrixWorld));
  }
  return {keys, advance, blocked};
}
