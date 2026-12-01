import * as T from 'three';

// Returned rows start at the upper left. Raw values are in linear sRGB.
export function captureLinear(renderer, scene, camera, width, height) {
  const gl = renderer.getContext();
  if (!gl.getExtension('EXT_color_buffer_float')) throw new Error('RGBA32F color attachment unavailable');
  const target = new T.WebGLRenderTarget(width, height, {
    type: T.FloatType,
    colorSpace: T.LinearSRGBColorSpace,
    minFilter: T.NearestFilter,
    magFilter: T.NearestFilter,
  });
  const active = renderer.getRenderTarget();
  const toneMapping = renderer.toneMapping;
  let bottomUp = new Float32Array(width * height * 4);
  try {
    renderer.toneMapping = T.NoToneMapping;
    renderer.setRenderTarget(target);
    if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE) {
      throw new Error('RGBA32F framebuffer is incomplete');
    }
    renderer.clear(true, true, true);
    renderer.render(scene, camera);
    renderer.readRenderTargetPixels(target, 0, 0, width, height, bottomUp);
    if (gl.getError() !== gl.NO_ERROR) throw new Error('Float readback failed');
  } finally {
    renderer.setRenderTarget(active);
    renderer.toneMapping = toneMapping;
    target.dispose();
  }
  const stride = width * 4;
  const topDown = new Float32Array(bottomUp.length);
  for (let y = 0; y < height; y++) {
    const from = (height - 1 - y) * stride;
    topDown.set(bottomUp.subarray(from, from + stride), y * stride);
  }
  return topDown;
}

export function encodeDisplay(linear) {
  const rgb = new Uint8ClampedArray(linear.length);
  for (let i = 0; i < linear.length; i += 4) {
    for (let c = 0; c < 3; c++) {
      const energy = Math.max(linear[i + c], 0);
      const x = energy / (1 + energy);
      const srgb = x <= 0.0031308 ? 12.92 * x : 1.055 * x ** (1 / 2.4) - 0.055;
      rgb[i + c] = Math.round(srgb * 255);
    }
    rgb[i + 3] = 255;
  }
  return rgb;
}
