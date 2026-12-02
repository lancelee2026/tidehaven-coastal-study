/**
 * TE-RC2-FINAL Phase F0.1, F0.2 & F0.3: WebGL Linear Diagnostics on Port 4214.
 *
 * Covers:
 *  1. F0.1 Glass 3-state (A_rc2_glass / B_ideal_clear_glass / C_no_glass) x beauty/direct-diffuse/diffuse-only/indirect/no-contact/no-local-refl/no-probe
 *     - Optionally loads rebaked temp Cycles probe packs (/tmp/rc2-final-f0/cafe-probe-{A,B,C}.rgba16f) to separate runtime vs offline transport!
 *  2. F0.2 Daytime outdoor vs indoor plaster ratio & layer-by-layer ablation.
 *  3. F0.3 Solo audit of all 5 luminaires individually (pendant, table, floor, flashlight, candlestick) + all 6 original night ROIs separated into beauty/direct/indirect.
 *  4. F0.3 Dynamic foliage & walk shadow 3-group test (live wind foliage vs shadow-only, frozen wind, slow walk world-projected point stability).
 */
const fs = require('node:fs/promises');
const path = require('node:path');
const launch = require('./browser.cjs');

const base = process.argv[2] ?? 'http://127.0.0.1:4214';
const outDir = '/tmp/rc2-final-f0';
const rootDir = path.resolve(__dirname, '../..');

function sampleRoisFromRGBA(px, w, h, rois) {
  const out = {};
  for (const r of rois) {
    const [x0, y0, x1, y1] = r.normBox;
    const ix0 = Math.max(0, Math.round(x0 * w));
    const ix1 = Math.min(w, Math.round(x1 * w));
    const iy0 = Math.max(0, Math.round(y0 * h));
    const iy1 = Math.min(h, Math.round(y1 * h));
    const ys = [];
    let sr = 0, sg = 0, sb = 0, sy = 0, cnt = 0;
    for (let py = iy0; py < iy1; py++) {
      // captureLinear ALREADY returns top-down rows (y=0 is top)!
      const glY = py;
      for (let pxX = ix0; pxX < ix1; pxX++) {
        const idx = (glY * w + pxX) * 4;
        const rV = px[idx], gV = px[idx + 1], bV = px[idx + 2];
        const yV = rV * 0.2126 + gV * 0.7152 + bV * 0.0722;
        ys.push(yV);
        sr += rV; sg += gV; sb += bV; sy += yV; cnt++;
      }
    }
    ys.sort((a, b) => a - b);
    out[r.id] = {
      meanY: Number((sy / Math.max(1, cnt)).toFixed(6)),
      p50Y: Number((ys[Math.floor(ys.length * 0.5)] ?? 0).toFixed(6)),
      rgbMean: [
        Number((sr / Math.max(1, cnt)).toFixed(6)),
        Number((sg / Math.max(1, cnt)).toFixed(6)),
        Number((sb / Math.max(1, cnt)).toFixed(6)),
      ],
    };
  }
  const allY = [];
  let sumAll = 0;
  for (let i = 0; i < px.length; i += 4) {
    const yV = px[i] * 0.2126 + px[i + 1] * 0.7152 + px[i + 2] * 0.0722;
    allY.push(yV);
    sumAll += yV;
  }
  allY.sort((a, b) => a - b);
  out._wholeFrame = {
    meanY: Number((sumAll / allY.length).toFixed(6)),
    p50Y: Number(allY[Math.floor(allY.length * 0.5)].toFixed(6)),
    p95Y: Number(allY[Math.floor(allY.length * 0.95)].toFixed(6)),
  };
  return out;
}

(async () => {
  await fs.mkdir(outDir, {recursive: true});
  const prereg = JSON.parse(await fs.readFile(path.join(rootDir, 'docs/engine/RC2-FINAL-PREREGISTRATION.json'), 'utf8'));
  const dayRois = prereg.f0Experiments.F0_1_glassThreeState.rois;
  const dayCam = prereg.f0Experiments.F0_1_glassThreeState.camera;
  const outCam = prereg.f0Experiments.F0_1_glassThreeState.outdoorCheckCamera;

  // Check if rebaked temp Cycles probe packs exist from F0 Cycles run
  const tempProbes = {};
  for (const st of ['A_rc2_glass', 'B_ideal_clear_glass', 'C_no_glass']) {
    const fp = path.join(outDir, `cafe-probe-${st}.rgba16f`);
    try {
      const buf = await fs.readFile(fp);
      tempProbes[st] = buf.toString('base64');
    } catch {}
  }

  const browser = await launch();
  const report = {
    origin: base,
    timestamp: new Date().toISOString(),
    hasTempRebakedProbes: Object.keys(tempProbes),
    f0_1_glassThreeState: {},
    f0_2_daytimeAblation: {},
    f0_3_soloLuminaires: {},
    f0_3_original6NightRois: {},
    f0_3_dynamicShadows: {},
  };

  try {
    const page = await browser.newPage({viewport: {width: 1280, height: 720}, deviceScaleFactor: 1});
    await page.goto(`${base}/te01.html?inspect=1&world=cafe&weather=day`);
    await page.waitForFunction(() => window.te01, null, {timeout: 90000});

    // Helper in page to capture linear RGBA array & return summary
    const W = 480, H = 270;

    // -------------------------------------------------------------------------
    // F0.1 + F0.2: GLASS 3-STATE & DAYTIME INDIRECT ABLATION
    // -------------------------------------------------------------------------
    const f0DayData = await page.evaluate(async ({dayCam, outCam, dayRois, tempProbes, W, H}) => {
      const T = await import('three');
      const {captureLinear} = await import('/engine/linear-capture.js');
      const {createDirectionTexture} = await import('/engine/region.js');
      const {world, scene, renderer, camera, region, material, draw, setWeather} = window.te01;

      function sampleRois(px, w, h, rois) {
        const out = {};
        for (const r of rois) {
          const [x0, y0, x1, y1] = r.normBox;
          const ix0 = Math.max(0, Math.round(x0 * w));
          const ix1 = Math.min(w, Math.round(x1 * w));
          const iy0 = Math.max(0, Math.round(y0 * h));
          const iy1 = Math.min(h, Math.round(y1 * h));
          const ys = [];
          let sr = 0, sg = 0, sb = 0, sy = 0, cnt = 0;
          for (let py = iy0; py < iy1; py++) {
            const glY = py;
            for (let pxX = ix0; pxX < ix1; pxX++) {
              const idx = (glY * w + pxX) * 4;
              const rV = px[idx], gV = px[idx + 1], bV = px[idx + 2];
              const yV = rV * 0.2126 + gV * 0.7152 + bV * 0.0722;
              ys.push(yV);
              sr += rV; sg += gV; sb += bV; sy += yV; cnt++;
            }
          }
          ys.sort((a, b) => a - b);
          out[r.id] = {
            meanY: Number((sy / Math.max(1, cnt)).toFixed(6)),
            p50Y: Number((ys[Math.floor(ys.length * 0.5)] ?? 0).toFixed(6)),
            rgbMean: [
              Number((sr / Math.max(1, cnt)).toFixed(6)),
              Number((sg / Math.max(1, cnt)).toFixed(6)),
              Number((sb / Math.max(1, cnt)).toFixed(6)),
            ],
          };
        }
        const allY = [];
        let sumAll = 0;
        for (let i = 0; i < px.length; i += 4) {
          const yV = px[i] * 0.2126 + px[i + 1] * 0.7152 + px[i + 2] * 0.0722;
          allY.push(yV);
          sumAll += yV;
        }
        allY.sort((a, b) => a - b);
        out._wholeFrame = {
          meanY: Number((sumAll / allY.length).toFixed(6)),
          p50Y: Number(allY[Math.floor(allY.length * 0.5)].toFixed(6)),
          p95Y: Number(allY[Math.floor(allY.length * 0.95)].toFixed(6)),
        };
        return out;
      }

      setWeather('day');
      camera.position.copy(world.point(dayCam.at));
      camera.lookAt(world.point(dayCam.look));
      camera.updateMatrixWorld(true);

      // Save original glass meshes & original probe texture
      const glassMeshes = [];
      scene.traverse(o => {
        if (o.isMesh && o.userData.materialClass === 'glass') {
          glassMeshes.push({
            mesh: o,
            origColor: o.material.color.clone(),
            origRoughness: o.material.roughness,
            origTransmission: o.material.transmission,
            origTransparent: o.material.transparent,
            origOpacity: o.material.opacity,
            origDepthWrite: o.material.depthWrite,
          });
        }
      });
      const origFieldTex = region.uniforms.teField.value;
      const grid = region.metadata.grid;

      function applyGlassState(st) {
        for (const g of glassMeshes) {
          const m = g.mesh.material;
          if (st === 'C_no_glass') {
            g.mesh.visible = false;
          } else if (st === 'B_ideal_clear_glass') {
            g.mesh.visible = true;
            m.color.set('#ffffff');
            m.roughness = 0.02;
            m.transmission = 0.0;
            m.transparent = true;
            m.opacity = 0.12;
            m.depthWrite = false;
            m.needsUpdate = true;
          } else {
            g.mesh.visible = true;
            m.color.copy(g.origColor);
            m.roughness = g.origRoughness;
            m.transmission = g.origTransmission;
            m.transparent = g.origTransparent;
            m.opacity = g.origOpacity;
            m.depthWrite = g.origDepthWrite;
            m.needsUpdate = true;
          }
        }
      }

      function swapProbePack(b64) {
        if (!b64) {
          region.uniforms.teField.value = origFieldTex;
          return null;
        }
        const binStr = atob(b64);
        const bytes = new Uint8Array(binStr.length);
        for (let i = 0; i < binStr.length; i++) bytes[i] = binStr.charCodeAt(i);
        const tex = createDirectionTexture(grid, bytes.buffer, 1);
        region.uniforms.teField.value = tex;
        return tex;
      }

      const glassStates = {};
      for (const st of ['A_rc2_glass', 'B_ideal_clear_glass', 'C_no_glass']) {
        applyGlassState(st);
        // 1) Runtime glass change ONLY (original frozen probe pack)
        region.uniforms.teField.value = origFieldTex;
        const runtimeOnly = {};
        for (const mode of ['beauty', 'direct-diffuse', 'diffuse-only', 'indirect']) {
          material.inspect(mode);
          draw();
          const px = captureLinear(renderer, scene, camera, W, H);
          runtimeOnly[mode] = sampleRois(px, W, H, dayRois);
        }
        // 2) With matching rebaked Cycles probe pack (if available!)
        let withRebakedProbe = null;
        if (tempProbes[st]) {
          const tmpTex = swapProbePack(tempProbes[st]);
          withRebakedProbe = {};
          for (const mode of ['beauty', 'direct-diffuse', 'diffuse-only', 'indirect']) {
            material.inspect(mode);
            draw();
            const px = captureLinear(renderer, scene, camera, W, H);
            withRebakedProbe[mode] = sampleRois(px, W, H, dayRois);
          }
          region.uniforms.teField.value = origFieldTex;
          tmpTex.dispose();
        }
        glassStates[st] = {runtimeOnly, withRebakedProbe};
      }

      // F0.2 Layer-by-layer daytime ablation on State A (original probe pack)
      applyGlassState('A_rc2_glass');
      region.uniforms.teField.value = origFieldTex;
      const ablation = {};
      for (const mode of ['beauty', 'direct-diffuse', 'diffuse-only', 'indirect', 'no-contact', 'no-local-refl', 'no-probe']) {
        material.inspect(mode);
        draw();
        const px = captureLinear(renderer, scene, camera, W, H);
        ablation[mode] = sampleRois(px, W, H, dayRois);
      }

      // Outdoor plaster ref
      material.inspect('beauty');
      camera.position.copy(world.point(outCam.at));
      camera.lookAt(world.point(outCam.look));
      camera.updateMatrixWorld(true);
      draw();
      const outPx = captureLinear(renderer, scene, camera, W, H);
      const outdoorRef = sampleRois(outPx, W, H, [])._wholeFrame;

      // Also sample raw CPU probe values at key interior points (far wall, center floor, near window)
      const probeCheck = {
        farWallCenter: region.sample(world.point([-3.1, 1.5, 0.0]), new T.Vector3(1, 0, 0)).toArray().map(v => Number(v.toFixed(5))),
        midRoomUp: region.sample(world.point([0.0, 0.5, 0.0]), new T.Vector3(0, 1, 0)).toArray().map(v => Number(v.toFixed(5))),
        nearNorthWinUp: region.sample(world.point([0.0, 0.9, -1.9]), new T.Vector3(0, 1, 0)).toArray().map(v => Number(v.toFixed(5))),
        midRoomSkyOnly: region.sample(world.point([0.0, 0.5, 0.0]), new T.Vector3(0, 1, 0), 'day').toArray().map(v => Number(v.toFixed(5))),
        midRoomSunOnly: region.sample(world.point([0.0, 0.5, 0.0]), new T.Vector3(0, 1, 0), 'sun').toArray().map(v => Number(v.toFixed(5))),
        midRoomFixOnly: region.sample(world.point([0.0, 0.5, 0.0]), new T.Vector3(0, 1, 0), 'fixtures').toArray().map(v => Number(v.toFixed(5))),
      };

      return {glassStates, ablation, outdoorRef, probeCheck};
    }, {dayCam, outCam, dayRois, tempProbes, W, H});

    report.f0_1_glassThreeState = f0DayData.glassStates;
    report.f0_2_daytimeAblation = {
      ablation: f0DayData.ablation,
      outdoorRef: f0DayData.outdoorRef,
      probeCheck: f0DayData.probeCheck,
    };

    // Save WebGL normal-exposure JPEGs for glass states A / B / C
    for (const st of ['A_rc2_glass', 'B_ideal_clear_glass', 'C_no_glass']) {
      await page.evaluate(({dayCam, st, tempProbes}) => {
        const {world, scene, camera, region, material, draw, setWeather} = window.te01;
        setWeather('day');
        material.inspect('beauty');
        camera.position.copy(world.point(dayCam.at));
        camera.lookAt(world.point(dayCam.look));
        camera.updateMatrixWorld(true);
        scene.traverse(o => {
          if (o.isMesh && o.userData.materialClass === 'glass') {
            if (st === 'C_no_glass') o.visible = false;
            else if (st === 'B_ideal_clear_glass') {
              o.visible = true;
              o.material.color.set('#ffffff');
              o.material.roughness = 0.02;
              o.material.transmission = 0.0;
              o.material.transparent = true;
              o.material.opacity = 0.12;
              o.material.depthWrite = false;
              o.material.needsUpdate = true;
            } else {
              o.visible = true;
              o.material.color.set('#d6ecea');
              o.material.roughness = 0.035;
              o.material.transmission = 0.96;
              o.material.transparent = false;
              o.material.opacity = 1.0;
              o.material.depthWrite = true;
              o.material.needsUpdate = true;
            }
          }
        });
        draw();
      }, {dayCam, st, tempProbes});
      await page.screenshot({path: path.join(outDir, `webgl-day-${st}.jpg`), type: 'jpeg', quality: 90, style: 'header,footer{visibility:hidden}'});
    }

    // -------------------------------------------------------------------------
    // F0.3A: SOLO LUMINAIRE AUDIT (all 5 individually) + ORIGINAL 6 NIGHT ROIS
    // -------------------------------------------------------------------------
    const nightRois = [
      {id: 'table_lamp_floor_pool', normBox: [0.55, 0.65, 0.72, 0.85]},
      {id: 'floor_lamp_bench_wall', normBox: [0.76, 0.35, 0.94, 0.62]},
      {id: 'candlestick_left_table', normBox: [0.22, 0.56, 0.38, 0.72]},
      {id: 'left_wall_indirect', normBox: [0.04, 0.32, 0.18, 0.60]},
      {id: 'center_floor_bounce', normBox: [0.36, 0.74, 0.56, 0.92]},
      {id: 'upper_wall_bounce', normBox: [0.32, 0.12, 0.62, 0.28]},
    ];
    const nightCam = prereg.f0Experiments.F0_3_singleLuminaireAndDynamicBounce.camera;

    const soloSpecs = [
      {id: 'pendant_only', useFixedFixtures: true, dyn: null},
      {id: 'table_lamp_only', useFixedFixtures: false, dyn: {id: 'solo-table', assetId: 'shared_coastal_table_lamp', at: [1.55, 0.76, -1.03], yaw: 0.3}},
      {id: 'floor_lamp_only', useFixedFixtures: false, dyn: {id: 'solo-floor', assetId: 'shared_coastal_floor_lamp', at: [2.90, 0.0, -1.80], yaw: -0.6}},
      {id: 'flashlight_only', useFixedFixtures: false, dyn: {id: 'solo-torch', assetId: 'shared_coastal_flashlight', at: [-2.18, 1.056, -0.30], yaw: 1.45}},
      {id: 'candlestick_only', useFixedFixtures: false, dyn: {id: 'solo-candle', assetId: 'shared_coastal_candlestick', at: [-0.59, 0.76, -1.37], yaw: 0.2}},
      {id: 'all4_dynamic_no_fixed', useFixedFixtures: false, dynList: [
        {id: 'demo-table', assetId: 'shared_coastal_table_lamp', at: [1.55, 0.76, -1.03], yaw: 0.3},
        {id: 'demo-floor', assetId: 'shared_coastal_floor_lamp', at: [2.90, 0.0, -1.80], yaw: -0.6},
        {id: 'demo-candle', assetId: 'shared_coastal_candlestick', at: [-0.59, 0.76, -1.37], yaw: 0.2},
        {id: 'demo-torch', assetId: 'shared_coastal_flashlight', at: [-2.18, 1.056, -0.30], yaw: 1.45},
      ]},
    ];

    for (const sc of soloSpecs) {
      const meas = await page.evaluate(async ({sc, nightCam, nightRois, W, H}) => {
        const {captureLinear} = await import('/engine/linear-capture.js');
        const {world, scene, renderer, camera, env, region, reflections, material, luminaires, draw, setWeather} = window.te01;

        setWeather('night');
        env.setFixtures(sc.useFixedFixtures);
        region.select('night');
        reflections.select('night');
        material.refresh();
        luminaires.clearAll();
        if (sc.dyn) await luminaires.spawn(sc.dyn);
        if (sc.dynList) {
          for (const d of sc.dynList) await luminaires.spawn(d);
        }

        camera.position.copy(world.point(nightCam.at));
        camera.lookAt(world.point(nightCam.look));
        camera.updateMatrixWorld(true);
        luminaires.sync(camera);

        function sampleRois(px, w, h, rois) {
          const out = {};
          for (const r of rois) {
            const [x0, y0, x1, y1] = r.normBox;
            const ix0 = Math.max(0, Math.round(x0 * w)), ix1 = Math.min(w, Math.round(x1 * w));
            const iy0 = Math.max(0, Math.round(y0 * h)), iy1 = Math.min(h, Math.round(y1 * h));
            const ys = [];
            let sy = 0, cnt = 0;
            for (let py = iy0; py < iy1; py++) {
              const glY = py;
              for (let pxX = ix0; pxX < ix1; pxX++) {
                const idx = (glY * w + pxX) * 4;
                const yV = px[idx] * 0.2126 + px[idx + 1] * 0.7152 + px[idx + 2] * 0.0722;
                ys.push(yV); sy += yV; cnt++;
              }
            }
            ys.sort((a, b) => a - b);
            out[r.id] = {
              meanY: Number((sy / Math.max(1, cnt)).toFixed(6)),
              p50Y: Number((ys[Math.floor(ys.length * 0.5)] ?? 0).toFixed(6)),
              maxY: Number((ys[ys.length - 1] ?? 0).toFixed(6)),
            };
          }
          let sumAll = 0, maxAll = 0;
          for (let i = 0; i < px.length; i += 4) {
            const yV = px[i] * 0.2126 + px[i + 1] * 0.7152 + px[i + 2] * 0.0722;
            sumAll += yV;
            if (yV > maxAll) maxAll = yV;
          }
          out._wholeFrame = {
            meanY: Number((sumAll / (w * h)).toFixed(6)),
            maxY: Number(maxAll.toFixed(6)),
          };
          return out;
        }

        const out = {};
        for (const mode of ['beauty', 'direct', 'indirect', 'diffuse-only']) {
          material.inspect(mode);
          luminaires.sync(camera);
          draw();
          const px = captureLinear(renderer, scene, camera, W, H);
          out[mode] = sampleRois(px, W, H, nightRois);
        }
        material.inspect('beauty');
        luminaires.sync(camera);
        draw();
        return out;
      }, {sc, nightCam, nightRois, W, H});

      if (sc.id === 'all4_dynamic_no_fixed') {
        report.f0_3_original6NightRois = meas;
      } else {
        report.f0_3_soloLuminaires[sc.id] = meas;
      }
      await page.screenshot({path: path.join(outDir, `webgl-night-${sc.id}.jpg`), type: 'jpeg', quality: 90, style: 'header,footer{visibility:hidden}'});
    }

    // -------------------------------------------------------------------------
    // F0.3B: DYNAMIC FOLIAGE & WALK SHADOW STABILITY (3 MANDATORY GROUPS)
    // -------------------------------------------------------------------------
    report.f0_3_dynamicShadows = await page.evaluate(async () => {
      const T = await import('three');
      const {captureLinear} = await import('/engine/linear-capture.js');
      const {world, scene, renderer, camera, env, store, luminaires, material, setWeather, draw} = window.te01;

      luminaires.clearAll();
      material.inspect('beauty');
      setWeather('day');
      const next = () => new Promise(requestAnimationFrame);
      const W = 320, H = 180;

      const diffStats = (snaps) => {
        const diffs = [];
        let worstMax = 0, worstMean = 0, maxOver002 = 0;
        for (let i = 1; i < snaps.length; i++) {
          const a = snaps[i - 1], b = snaps[i];
          let sum = 0, maxD = 0, over = 0;
          const ds = [];
          for (let p = 0; p < a.length; p += 4) {
            const ya = a[p] * 0.2126 + a[p + 1] * 0.7152 + a[p + 2] * 0.0722;
            const yb = b[p] * 0.2126 + b[p + 1] * 0.7152 + b[p + 2] * 0.0722;
            const d = Math.abs(yb - ya);
            sum += d; ds.push(d);
            if (d > maxD) maxD = d;
            if (d > 0.02) over++;
          }
          ds.sort((x, y) => x - y);
          const mean = sum / (W * H);
          const p99 = ds[Math.floor(ds.length * 0.99)];
          diffs.push({meanAbsY: Number(mean.toFixed(6)), p99AbsY: Number(p99.toFixed(5)), maxAbsY: Number(maxD.toFixed(5)), pixelsOver002: over});
          worstMax = Math.max(worstMax, maxD);
          worstMean = Math.max(worstMean, mean);
          maxOver002 = Math.max(maxOver002, over);
        }
        return {worstMaxAbsY: Number(worstMax.toFixed(5)), worstMeanAbsY: Number(worstMean.toFixed(6)), maxPixelsOver002: maxOver002, frameDiffs: diffs};
      };

      // Group 1a: Static camera looking at porch potted plant + shadow WITH live wind AND live shadow re-render
      camera.position.copy(world.point([2.2, 1.35, 5.1]));
      camera.lookAt(world.point([3.2, 0.35, 3.8]));
      camera.updateMatrixWorld(true);
      const snapsLiveWindWithShadowUpdate = [];
      for (let f = 0; f < 10; f++) {
        for (let k = 0; k < 4; k++) await next();
        renderer.shadowMap.needsUpdate = true;
        draw();
        snapsLiveWindWithShadowUpdate.push(captureLinear(renderer, scene, camera, W, H));
      }

      // Group 1b: Static camera looking at ONLY stone paving shadow of potted plant WITH live wind + live shadow re-render
      camera.position.copy(world.point([2.55, 0.95, 4.45]));
      camera.lookAt(world.point([2.85, 0.02, 3.65]));
      camera.updateMatrixWorld(true);
      const snapsShadowPatchLiveShadowUpdate = [];
      for (let f = 0; f < 10; f++) {
        for (let k = 0; k < 4; k++) await next();
        renderer.shadowMap.needsUpdate = true;
        draw();
        snapsShadowPatchLiveShadowUpdate.push(captureLinear(renderer, scene, camera, W, H));
      }

      // Group 1c: Same paving shadow patch with live wind, NO forced shadowMap.needsUpdate (default runtime behavior!)
      const snapsShadowPatchDefaultRuntime = [];
      for (let f = 0; f < 10; f++) {
        for (let k = 0; k < 4; k++) await next();
        snapsShadowPatchDefaultRuntime.push(captureLinear(renderer, scene, camera, W, H));
      }

      // Group 2: Static camera + frozen wind (wind=0)
      const savedWind = env.state.wind.clone();
      env.state.wind.set(0, 0);
      store.sway(0, env.state.wind);
      camera.position.copy(world.point([2.2, 1.35, 5.1]));
      camera.lookAt(world.point([3.2, 0.35, 3.8]));
      camera.updateMatrixWorld(true);
      renderer.shadowMap.needsUpdate = true;
      const snapsFrozenWind = [];
      for (let f = 0; f < 6; f++) {
        draw();
        snapsFrozenWind.push(captureLinear(renderer, scene, camera, W, H));
      }
      env.state.wind.copy(savedWind);

      // Group 3: Slow moving camera + static wall shadow, measuring BOTH raw unaligned diff AND world-projected 3D point stability!
      // Pick 25 fixed 3D points along the porch canopy shadow edge on the south facade wall (z=2.52)
      const worldPts = [];
      for (let ix = 0; ix < 5; ix++) {
        for (let iy = 0; iy < 5; iy++) {
          worldPts.push(world.point([1.5 + ix * 0.35, 0.6 + iy * 0.35, 2.53]));
        }
      }
      const walkRawSnaps = [];
      const walkWorldSamples = []; // [frame][ptIdx] = Y
      for (let f = 0; f < 10; f++) {
        camera.position.copy(world.point([0.2 + f * 0.04, 1.55, 5.2]));
        camera.lookAt(world.point([2.4, 1.2, 2.4]));
        camera.updateMatrixWorld(true);
        draw();
        const px = captureLinear(renderer, scene, camera, W, H);
        walkRawSnaps.push(px);
        const frameVals = [];
        for (const wp of worldPts) {
          const ndc = wp.clone().project(camera);
          const u = Math.round((ndc.x * 0.5 + 0.5) * (W - 1));
          const v = Math.round((ndc.y * 0.5 + 0.5) * (H - 1));
          if (u >= 1 && u < W - 1 && v >= 1 && v < H - 1) {
            // 3x3 average around projected 3D point to remove subpixel raster shift
            let s = 0;
            for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
              const idx = ((v + dy) * W + (u + dx)) * 4;
              s += px[idx] * 0.2126 + px[idx + 1] * 0.7152 + px[idx + 2] * 0.0722;
            }
            frameVals.push(s / 9);
          } else {
            frameVals.push(null);
          }
        }
        walkWorldSamples.push(frameVals);
      }
      let worldMaxStep = 0, worldSumStep = 0, worldStepCnt = 0;
      for (let f = 1; f < walkWorldSamples.length; f++) {
        for (let p = 0; p < worldPts.length; p++) {
          const a = walkWorldSamples[f - 1][p], b = walkWorldSamples[f][p];
          if (a !== null && b !== null) {
            const d = Math.abs(b - a);
            worldMaxStep = Math.max(worldMaxStep, d);
            worldSumStep += d;
            worldStepCnt++;
          }
        }
      }

      return {
        group1a_staticCam_liveWind_forcedShadowUpdate_foliageView: diffStats(snapsLiveWindWithShadowUpdate),
        group1b_staticCam_liveWind_forcedShadowUpdate_shadowPatch: diffStats(snapsShadowPatchLiveShadowUpdate),
        group1c_staticCam_liveWind_defaultRuntime_shadowPatch: diffStats(snapsShadowPatchDefaultRuntime),
        group2_staticCam_frozenWind: diffStats(snapsFrozenWind),
        group3_slowWalk_rawUnaligned: diffStats(walkRawSnaps),
        group3_slowWalk_worldAligned3x3: {
          pointsTracked: worldPts.length,
          meanStepAbsY: Number((worldSumStep / Math.max(1, worldStepCnt)).toFixed(6)),
          maxStepAbsY: Number(worldMaxStep.toFixed(5)),
        },
      };
    });

    await page.close();
    const outPath = path.join(outDir, 'f0-webgl-diagnosis.json');
    await fs.writeFile(outPath, JSON.stringify(report, null, 2) + '\n');
    console.log('F0 WEBGL DIAGNOSIS SAVED ->', outPath);
  } finally {
    await browser.close();
  }
})().catch(e => {
  console.error(e);
  process.exitCode = 1;
});
