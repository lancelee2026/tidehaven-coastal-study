const fs = require('node:fs/promises');
const path = require('node:path');
const launch = require('./browser.cjs');
const spec = require('./n02-shadow-cases.json');

const url = process.argv[2] ?? 'http://127.0.0.1:4211';
const out = process.argv[3] ?? '/tmp/te03-n02-matrix';

(async () => {
  await fs.mkdir(out, {recursive: true});
  const browser = await launch();
  try {
    const page = await browser.newPage({viewport: {width: 800, height: 600}, deviceScaleFactor: 1});
    const errors = [];
    page.on('pageerror', e => errors.push(e.message));
    page.on('console', m => { if (m.type() === 'error' && !m.text().includes('404 (Not Found)')) errors.push(m.text()); });
    await page.goto(url + '/te03.html?inspect=1');
    await page.waitForFunction(() => document.body.hasAttribute('data-ready'));

    const results = await page.evaluate(async ({spec}) => {
      const T = await import('three');
      const {captureLinear, encodeDisplay} = await import('/engine/linear-capture.js');
      const {mountFixture} = await import('/lab/calibration/fixtures.js');
      const {SHADOW_TIERS} = await import('/engine/shadows.js');
      const [width, height] = spec.resolution;
      const renderer = new T.WebGLRenderer({antialias: false, powerPreference: 'high-performance'});
      renderer.setSize(width, height, false);
      renderer.outputColorSpace = T.SRGBColorSpace;
      const outFrames = {};

      function encodeB64(pixels) {
        const bytes = new Uint8Array(pixels.buffer);
        let bin = '';
        for (let i = 0; i < bytes.length; i += 0x4000) bin += String.fromCharCode(...bytes.subarray(i, i + 0x4000));
        const c = document.createElement('canvas'); c.width = width; c.height = height;
        c.getContext('2d').putImageData(new ImageData(encodeDisplay(pixels), width, height), 0, 0);
        return {raw: btoa(bin), png: c.toDataURL('image/png').split(',')[1]};
      }

      for (const key of Object.keys(spec.cases)) {
        const fx = mountFixture(spec, key, renderer, width, height, 'beauty', {}, null);
        try {
          const px = captureLinear(renderer, fx.scene, fx.camera, width, height);
          outFrames[key] = encodeB64(px);
        } finally { fx.dispose(); }
      }

      // Also capture quality tier comparison on point-r032 (high/medium/low/hard)
      for (const tier of ['high', 'low', 'hard']) {
        const fx = mountFixture(spec, 'point-r032', renderer, width, height, 'beauty', {}, null);
        try {
          fx.scene.traverse(o => {
            if (o.isMesh && o.material?.onBeforeCompile) {
              const orig = o.material.onBeforeCompile;
              o.material.onBeforeCompile = s => { orig(s); if (s.uniforms.teShadowQuality) s.uniforms.teShadowQuality.value = SHADOW_TIERS[tier]; };
              o.material.customProgramCacheKey = () => 'n02-tier-' + tier;
              o.material.needsUpdate = true;
            }
          });
          const px = captureLinear(renderer, fx.scene, fx.camera, width, height);
          outFrames['point-r032-' + tier] = encodeB64(px);
        } finally { fx.dispose(); }
      }
      renderer.dispose();
      return outFrames;
    }, {spec});

    if (errors.length) throw new Error(errors.join('\n'));
    for (const [k, v] of Object.entries(results)) {
      await fs.writeFile(path.join(out, `webgl-${k}.rgba32f`), Buffer.from(v.raw, 'base64'));
      await fs.writeFile(path.join(out, `webgl-${k}.png`), Buffer.from(v.png, 'base64'));
      console.log('captured', k);
    }
  } finally {
    await browser.close();
  }
})();
