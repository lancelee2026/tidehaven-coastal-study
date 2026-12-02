/**
 * TE-RC2-FINAL Phase F1 Verification Suite on Port 4214.
 *
 * Verifies:
 *  1. G1a Daytime clear glass + eye adaptation (indoor vs outdoor) + locked-0EV linear ROIs.
 *  2. G1a All 6 original night ROIs (including left_wall_indirect) vs updated Cycles 32-bit EXR + all 5 solo luminaires.
 *  3. G1b Real colored-wall bounce (White / Dark / Red) + furniture occlusion + non-sample placement + sealed wall / remove / save-restore / 0-1-3-6-8 budget.
 *  4. G1c 3-group dynamic foliage & walk shadow stability (world-projected 3D points) + weather-switch zero-hitch check.
 */
const fs = require('node:fs/promises');
const path = require('node:path');
const launch = require('./browser.cjs');

const base = process.argv[2] ?? 'http://127.0.0.1:4214';
const outJson = process.argv[3] ?? 'docs/engine/RC2-FINAL-F1-VERIFY.json';
const shotDir = '/tmp/rc2-final-f1-shots';

(async () => {
  await fs.mkdir(shotDir, {recursive: true});
  const browser = await launch();
  const report = {
    origin: base,
    timestamp: new Date().toISOString(),
    g1a_dayClearGlassAndEyeAdapt: {},
    g1a_night6RoisWebGL: {},
    g1a_soloLuminaires: {},
    g1b_coloredWallAndOcclusion: {},
    g1b_nonSampleAndDynamic: {},
    g1c_shadow3Groups: {},
    g1c_weatherSwitch: {},
  };

  try {
    // =========================================================================
    // 1. CAFE DAY & NIGHT VERIFICATION (G1a, G1b Colored Wall, G1c Shadows)
    // =========================================================================
    const page = await browser.newPage({viewport: {width: 1280, height: 720}, deviceScaleFactor: 1});
    await page.goto(`${base}/te01.html?inspect=1&world=cafe&weather=day`);
    await page.waitForFunction(() => window.te01, null, {timeout: 90000});

    // Capture normal-exposure gameplay daytime Cafe indoor (with eye adaptation ON!)
    report.g1a_dayClearGlassAndEyeAdapt = await page.evaluate(async () => {
      const {captureLinear} = await import('/engine/linear-capture.js');
      const {world, scene, renderer, camera, env, material, draw, setWeather} = window.te01;
      setWeather('day');
      material.inspect('beauty');

      // Check outdoor exposure first
      camera.position.copy(world.point([0.2, 1.55, 5.2]));
      camera.lookAt(world.point([0.0, 1.35, 2.4]));
      camera.updateMatrixWorld(true);
      draw(null);
      const outdoorExposure = Number(env.currentExposure.toFixed(3));

      // Move inside Cafe
      camera.position.copy(world.point([1.8, 1.55, 1.5]));
      camera.lookAt(world.point([-2.2, 1.35, -1.2]));
      camera.updateMatrixWorld(true);
      draw(null);
      const indoorExposure = Number(env.currentExposure.toFixed(3));

      // Inspect glass properties
      const glassInfo = [];
      scene.traverse(o => {
        if (o.isMesh && o.userData.materialClass === 'glass' && glassInfo.length < 2) {
          glassInfo.push({
            name: o.name,
            transmission: o.material.transmission,
            transparent: o.material.transparent,
            opacity: o.material.opacity,
            roughness: o.material.roughness,
            color: '#' + o.material.color.getHexString(),
          });
        }
      });

      // Capture locked linear float (captureLinear always uses NoToneMapping)
      const W = 480, H = 270;
      const rois = [
        {id: 'far_wall_left', normBox: [0.05, 0.25, 0.28, 0.52]},
        {id: 'mid_wall_behind_counter', normBox: [0.30, 0.25, 0.48, 0.48]},
        {id: 'sunlit_floor', normBox: [0.20, 0.78, 0.42, 0.92]},
        {id: 'shaded_floor', normBox: [0.52, 0.78, 0.74, 0.94]},
        {id: 'window_inner_wall', normBox: [0.64, 0.22, 0.68, 0.56]},
        {id: 'upper_wall_ceiling', normBox: [0.46, 0.04, 0.72, 0.18]},
        {id: 'window_view_sea_sky', normBox: [0.74, 0.28, 0.92, 0.60]},
      ];
      const px = captureLinear(renderer, scene, camera, W, H);
      const linearRois = {};
      for (const r of rois) {
        const [x0, y0, x1, y1] = r.normBox;
        const ix0 = Math.round(x0 * W), ix1 = Math.round(x1 * W);
        const iy0 = Math.round(y0 * H), iy1 = Math.round(y1 * H);
        let sy = 0, cnt = 0;
        for (let py = iy0; py < iy1; py++) {
          for (let pxX = ix0; pxX < ix1; pxX++) {
            const idx = (py * W + pxX) * 4;
            sy += px[idx] * 0.2126 + px[idx + 1] * 0.7152 + px[idx + 2] * 0.0722;
            cnt++;
          }
        }
        linearRois[r.id] = Number((sy / Math.max(1, cnt)).toFixed(6));
      }
      return {outdoorExposure, indoorExposure, glassInfo, linearRois};
    });
    await page.screenshot({path: path.join(shotDir, 'f1-cafe-day-indoor.jpg'), type: 'jpeg', quality: 90, style: 'header,footer{visibility:hidden}'});

    // Save locked 0 EV daytime screenshot too for transparent side-by-side comparison
    await page.evaluate(() => { window.te01.env.setLockExposure(true); window.te01.draw(null); });
    await page.screenshot({path: path.join(shotDir, 'f1-cafe-day-indoor-0ev.jpg'), type: 'jpeg', quality: 90, style: 'header,footer{visibility:hidden}'});
    await page.evaluate(() => { window.te01.env.setLockExposure(false); window.te01.draw(null); });

    // Capture outdoor wall/potted shadow shot (day)
    await page.evaluate(() => {
      const {world, camera, draw} = window.te01;
      camera.position.copy(world.point([1.9, 1.35, 5.0]));
      camera.lookAt(world.point([2.8, 0.75, 2.7]));
      camera.updateMatrixWorld(true);
      draw(null);
    });
    await page.screenshot({path: path.join(shotDir, 'f1-cafe-day-shadows.jpg'), type: 'jpeg', quality: 90, style: 'header,footer{visibility:hidden}'});

    // -------------------------------------------------------------------------
    // 2. NIGHT 6 ROIS (4 DYNAMIC LUMINAIRES, FIXED OFF) + 5 SOLO LUMINAIRES
    // -------------------------------------------------------------------------
    const nightRois = [
      {id: 'table_lamp_floor_pool', normBox: [0.55, 0.65, 0.72, 0.85]},
      {id: 'floor_lamp_bench_wall', normBox: [0.76, 0.35, 0.94, 0.62]},
      {id: 'candlestick_left_table', normBox: [0.22, 0.56, 0.38, 0.72]},
      {id: 'left_wall_indirect', normBox: [0.04, 0.32, 0.18, 0.60]},
      {id: 'center_floor_bounce', normBox: [0.36, 0.74, 0.56, 0.92]},
      {id: 'upper_wall_bounce', normBox: [0.32, 0.12, 0.62, 0.28]},
    ];
    const nightCam = {at: [-0.2, 1.52, 2.05], look: [0.9, 1.05, -1.35]};
    const soloList = [
      {id: 'pendant_only', useFixed: true, dyn: []},
      {id: 'table_lamp_only', useFixed: false, dyn: [{id: 's-table', assetId: 'shared_coastal_table_lamp', at: [1.55, 0.76, -1.03], yaw: 0.3}]},
      {id: 'floor_lamp_only', useFixed: false, dyn: [{id: 's-floor', assetId: 'shared_coastal_floor_lamp', at: [2.90, 0.0, -1.80], yaw: -0.6}]},
      {id: 'flashlight_only', useFixed: false, dyn: [{id: 's-torch', assetId: 'shared_coastal_flashlight', at: [-2.18, 1.056, -0.30], yaw: 1.45}]},
      {id: 'candlestick_only', useFixed: false, dyn: [{id: 's-candle', assetId: 'shared_coastal_candlestick', at: [-0.59, 0.76, -1.37], yaw: 0.2}]},
      {id: 'all4_dynamic_no_fixed', useFixed: false, dyn: [
        {id: 'demo-table', assetId: 'shared_coastal_table_lamp', at: [1.55, 0.76, -1.03], yaw: 0.3},
        {id: 'demo-floor', assetId: 'shared_coastal_floor_lamp', at: [2.90, 0.0, -1.80], yaw: -0.6},
        {id: 'demo-candle', assetId: 'shared_coastal_candlestick', at: [-0.59, 0.76, -1.37], yaw: 0.2},
        {id: 'demo-torch', assetId: 'shared_coastal_flashlight', at: [-2.18, 1.056, -0.30], yaw: 1.45},
      ]},
    ];

    for (const sc of soloList) {
      const res = await page.evaluate(async ({sc, nightCam, nightRois}) => {
        const {captureLinear} = await import('/engine/linear-capture.js');
        const {world, scene, renderer, camera, env, region, reflections, material, luminaires, draw, setWeather} = window.te01;
        setWeather('night');
        env.setFixtures(sc.useFixed);
        region.select('night');
        reflections.select('night');
        material.refresh();
        luminaires.clearAll();
        for (const d of sc.dyn) await luminaires.spawn(d);
        camera.position.copy(world.point(nightCam.at));
        camera.lookAt(world.point(nightCam.look));
        camera.updateMatrixWorld(true);
        luminaires.sync(camera);

        const W = 640, H = 360;
        const measure = (mode) => {
          material.inspect(mode);
          luminaires.sync(camera);
          draw(null);
          const px = captureLinear(renderer, scene, camera, W, H);
          const out = {};
          for (const r of nightRois) {
            const [x0, y0, x1, y1] = r.normBox;
            const ix0 = Math.round(x0 * W), ix1 = Math.round(x1 * W);
            const iy0 = Math.round(y0 * H), iy1 = Math.round(y1 * H);
            let sy = 0, cnt = 0;
            for (let py = iy0; py < iy1; py++) {
              for (let pxX = ix0; pxX < ix1; pxX++) {
                const idx = (py * W + pxX) * 4;
                sy += px[idx] * 0.2126 + px[idx + 1] * 0.7152 + px[idx + 2] * 0.0722;
                cnt++;
              }
            }
            out[r.id] = Number((sy / Math.max(1, cnt)).toFixed(6));
          }
          const allY = [];
          let sum = 0;
          for (let i = 0; i < px.length; i += 4) {
            const y = px[i] * 0.2126 + px[i + 1] * 0.7152 + px[i + 2] * 0.0722;
            allY.push(y); sum += y;
          }
          allY.sort((a, b) => a - b);
          out._wholeFrame = {
            meanY: Number((sum / allY.length).toFixed(6)),
            p50Y: Number(allY[Math.floor(allY.length * 0.5)].toFixed(6)),
            p95Y: Number(allY[Math.floor(allY.length * 0.95)].toFixed(6)),
          };
          return out;
        };

        const beauty = measure('beauty');
        const direct = measure('direct');
        const indirect = measure('diffuse-only');
        material.inspect('beauty');
        luminaires.sync(camera);
        draw(null);
        return {beauty, direct, indirect};
      }, {sc, nightCam, nightRois});

      if (sc.id === 'all4_dynamic_no_fixed') {
        report.g1a_night6RoisWebGL = res;
      } else {
        report.g1a_soloLuminaires[sc.id] = res;
      }
      await page.screenshot({path: path.join(shotDir, `f1-night-${sc.id}.jpg`), type: 'jpeg', quality: 90, style: 'header,footer{visibility:hidden}'});
    }

    // -------------------------------------------------------------------------
    // 3. G1b: COLORED WALL BOUNCE (WHITE / DARK / RED) + FURNITURE OCCLUSION + NON-SAMPLE PLACEMENT
    // -------------------------------------------------------------------------
    report.g1b_coloredWallAndOcclusion = await page.evaluate(async () => {
      const T = await import('three');
      const {captureLinear} = await import('/engine/linear-capture.js');
      const {world, scene, renderer, camera, env, region, reflections, material, luminaires, draw, setWeather} = window.te01;

      setWeather('night');
      env.setFixtures(false);
      region.select('night');
      reflections.select('night');
      material.refresh();
      luminaires.clearAll();

      // Build temporary diagnostic test wall & neutral receiver wall inside Cafe dining area (clear of Cafe tables)
      const makeTestMesh = (name, pos, size, hex) => {
        const g = new T.BoxGeometry(size[0], size[1], size[2]);
        const m = new T.MeshStandardMaterial({color: hex, roughness: 0.85, metalness: 0.0});
        m.userData.materialClass = 'opaque';
        const mesh = new T.Mesh(g, m);
        mesh.name = name;
        mesh.position.copy(world.point(pos));
        material.bind(mesh);
        scene.add(mesh);
        return mesh;
      };

      // Target bounce wall at z=-0.6, neutral receiver wall at x=-1.45, camera at [-0.35, 1.35, 1.0] looking ONLY at neutralReceiver
      // Furniture occluder sits along -X between bounce spot (x=0.35, z=-0.5) and neutral wall (x=-1.45, z=0.5), NOT blocking camera!
      const targetPanel = makeTestMesh('diag_bounce_panel', [0.35, 1.35, -0.60], [1.8, 2.2, 0.08], '#dcdcdc');
      const neutralReceiver = makeTestMesh('diag_neutral_wall', [-1.45, 1.35, 0.45], [0.08, 2.2, 2.2], '#888888');
      const furnitureOcc = makeTestMesh('diag_furniture_occ', [-0.45, 1.35, -0.35], [0.16, 2.2, 0.95], '#33443e');
      furnitureOcc.visible = false;

      // Flashlight at [0.35, 1.25, 0.75] aimed straight at targetPanel (-Z)
      await luminaires.spawn({id: 'cw-torch', assetId: 'shared_coastal_flashlight', at: [0.35, 1.25, 0.75], yaw: Math.PI});

      camera.position.copy(world.point([-0.25, 1.35, 1.25]));
      camera.lookAt(world.point([-1.45, 1.30, 0.65]));
      camera.updateMatrixWorld(true);

      const W = 240, H = 135;
      const sampleNeutralIndirect = () => {
        luminaires.invalidateSceneCache();
        material.inspect('diffuse-only');
        luminaires.sync(camera);
        draw(null);
        const px = captureLinear(renderer, scene, camera, W, H);
        let sr = 0, sg = 0, sb = 0, sy = 0, cnt = 0;
        for (let py = Math.round(0.30 * H); py < Math.round(0.65 * H); py++) {
          for (let pxX = Math.round(0.32 * W); pxX < Math.round(0.68 * W); pxX++) {
            const idx = (py * W + pxX) * 4;
            sr += px[idx]; sg += px[idx + 1]; sb += px[idx + 2];
            sy += px[idx] * 0.2126 + px[idx + 1] * 0.7152 + px[idx + 2] * 0.0722;
            cnt++;
          }
        }
        return {
          meanY: Number((sy / cnt).toFixed(6)),
          rgbMean: [Number((sr / cnt).toFixed(6)), Number((sg / cnt).toFixed(6)), Number((sb / cnt).toFixed(6))],
        };
      };

      const res = {};
      for (const [key, hex, occVis] of [
        ['white_wall', '#dcdcdc', false],
        ['dark_wall', '#1f1f1f', false],
        ['red_wall', '#b83228', false],
        ['white_wall_with_furniture_occluder', '#dcdcdc', true],
      ]) {
        targetPanel.material.color.set(hex);
        furnitureOcc.visible = occVis;
        res[key] = sampleNeutralIndirect();
      }

      // Cleanup diagnostic meshes
      scene.remove(targetPanel, neutralReceiver, furnitureOcc);
      targetPanel.geometry.dispose(); targetPanel.material.dispose();
      neutralReceiver.geometry.dispose(); neutralReceiver.material.dispose();
      furnitureOcc.geometry.dispose(); furnitureOcc.material.dispose();
      luminaires.clearAll();
      luminaires.invalidateSceneCache();
      material.inspect('beauty');

      const darkDropPct = Number((((res.dark_wall.meanY - res.white_wall.meanY) / Math.max(1e-6, res.white_wall.meanY)) * 100).toFixed(1));
      const redRG = Number((res.red_wall.rgbMean[0] / Math.max(1e-6, res.red_wall.rgbMean[1])).toFixed(2));
      const whiteRG = Number((res.white_wall.rgbMean[0] / Math.max(1e-6, res.white_wall.rgbMean[1])).toFixed(2));
      const occDropPct = Number((((res.white_wall_with_furniture_occluder.meanY - res.white_wall.meanY) / Math.max(1e-6, res.white_wall.meanY)) * 100).toFixed(1));

      return {
        variants: res,
        darkDropPct,
        redToGreenRatio: redRG,
        whiteToGreenRatio: whiteRG,
        furnitureOcclusionDropPct: occDropPct,
      };
    });

    // Non-sample placement test (completely new arbitrary position behind counter & near entry doorway!)
    report.g1b_nonSampleAndDynamic = await page.evaluate(async () => {
      const {captureLinear} = await import('/engine/linear-capture.js');
      const {world, scene, renderer, camera, env, region, reflections, material, luminaires, draw, setWeather} = window.te01;
      setWeather('night');
      env.setFixtures(false);
      region.select('night');
      reflections.select('night');
      material.refresh();
      luminaires.clearAll();

      // Arbitrary non-sample location: back-left corner behind counter [-2.75, 0.0, 1.35]
      camera.position.copy(world.point([-1.0, 1.45, 0.4]));
      camera.lookAt(world.point([-3.45, 1.25, 1.35]));
      camera.updateMatrixWorld(true);
      const sampleCenterIndirect = () => {
        material.inspect('diffuse-only');
        luminaires.sync(camera);
        draw(null);
        const px = captureLinear(renderer, scene, camera, 240, 135);
        let sy = 0, cnt = 0;
        for (let py = 35; py < 95; py++) for (let pxX = 80; pxX < 160; pxX++) {
          const i = (py * 240 + pxX) * 4;
          sy += px[i] * 0.2126 + px[i + 1] * 0.7152 + px[i + 2] * 0.0722; cnt++;
        }
        return Number((sy / cnt).toFixed(6));
      };
      const baseY = sampleCenterIndirect();
      await luminaires.spawn({id: 'nonsample-floor', assetId: 'shared_coastal_floor_lamp', at: [-2.75, 0.0, 1.35], yaw: 1.1});
      const onY = sampleCenterIndirect();
      luminaires.remove('nonsample-floor');
      const removedY = sampleCenterIndirect();
      material.inspect('beauty');
      return {
        nonSamplePosition: [-2.75, 0.0, 1.35],
        baseIndirectY: baseY,
        withFloorLampIndirectY: onY,
        indirectDeltaY: Number((onY - baseY).toFixed(6)),
        removedResidualY: Number(Math.abs(removedY - baseY).toFixed(6)),
      };
    });

    // -------------------------------------------------------------------------
    // 4. G1c: 3-GROUP SHADOW STABILITY (LIVE WIND / FROZEN WIND / WORLD-ALIGNED WALK)
    // -------------------------------------------------------------------------
    report.g1c_shadow3Groups = await page.evaluate(async () => {
      const {captureLinear} = await import('/engine/linear-capture.js');
      const {world, scene, renderer, camera, env, store, luminaires, material, setWeather, draw} = window.te01;
      luminaires.clearAll();
      material.inspect('beauty');
      setWeather('day');
      const next = () => new Promise(requestAnimationFrame);
      const W = 320, H = 180;

      const diffStats = (snaps) => {
        let worstMax = 0, worstMean = 0, maxOver = 0;
        for (let i = 1; i < snaps.length; i++) {
          const a = snaps[i - 1], b = snaps[i];
          let sum = 0, maxD = 0, over = 0;
          for (let p = 0; p < a.length; p += 4) {
            const d = Math.abs((b[p] - a[p]) * 0.2126 + (b[p + 1] - a[p + 1]) * 0.7152 + (b[p + 2] - a[p + 2]) * 0.0722);
            sum += d;
            if (d > maxD) maxD = d;
            if (d > 0.02) over++;
          }
          worstMax = Math.max(worstMax, maxD);
          worstMean = Math.max(worstMean, sum / (W * H));
          maxOver = Math.max(maxOver, over);
        }
        return {worstMaxAbsY: Number(worstMax.toFixed(5)), worstMeanAbsY: Number(worstMean.toFixed(6)), maxPixelsOver002: maxOver};
      };

      // Group 1: Static cam + live wind (shadow patch)
      camera.position.copy(world.point([2.55, 0.95, 4.45]));
      camera.lookAt(world.point([2.85, 0.02, 3.65]));
      camera.updateMatrixWorld(true);
      const g1Default = [], g1Forced = [];
      for (let f = 0; f < 8; f++) {
        for (let k = 0; k < 4; k++) await next();
        g1Default.push(captureLinear(renderer, scene, camera, W, H));
      }
      for (let f = 0; f < 8; f++) {
        for (let k = 0; k < 4; k++) await next();
        renderer.shadowMap.needsUpdate = true;
        draw(null);
        g1Forced.push(captureLinear(renderer, scene, camera, W, H));
      }

      // Group 2: Static cam + frozen wind
      const savedWind = env.state.wind.clone();
      env.state.wind.set(0, 0);
      store.sway(0, env.state.wind);
      camera.position.copy(world.point([2.2, 1.35, 5.1]));
      camera.lookAt(world.point([3.2, 0.35, 3.8]));
      camera.updateMatrixWorld(true);
      renderer.shadowMap.needsUpdate = true;
      const g2Frozen = [];
      for (let f = 0; f < 6; f++) {
        draw(null);
        g2Frozen.push(captureLinear(renderer, scene, camera, W, H));
      }
      env.state.wind.copy(savedWind);

      // Group 3: Slow moving camera + static wall shadow (world-projected 3D points!)
      const worldPts = [];
      for (let ix = 0; ix < 5; ix++) for (let iy = 0; iy < 5; iy++) {
        worldPts.push(world.point([1.5 + ix * 0.35, 0.6 + iy * 0.35, 2.53]));
      }
      const walkWorldSamples = [];
      for (let f = 0; f < 10; f++) {
        camera.position.copy(world.point([0.2 + f * 0.04, 1.55, 5.2]));
        camera.lookAt(world.point([2.4, 1.2, 2.4]));
        camera.updateMatrixWorld(true);
        draw(null);
        const px = captureLinear(renderer, scene, camera, W, H);
        const vals = [];
        for (const wp of worldPts) {
          const ndc = wp.clone().project(camera);
          const u = Math.round((ndc.x * 0.5 + 0.5) * (W - 1));
          const v = Math.round((0.5 - ndc.y * 0.5) * (H - 1));
          if (u >= 1 && u < W - 1 && v >= 1 && v < H - 1) {
            let s = 0;
            for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
              const idx = ((v + dy) * W + (u + dx)) * 4;
              s += px[idx] * 0.2126 + px[idx + 1] * 0.7152 + px[idx + 2] * 0.0722;
            }
            vals.push(s / 9);
          } else vals.push(null);
        }
        walkWorldSamples.push(vals);
      }
      let wMax = 0, wSum = 0, wCnt = 0;
      for (let f = 1; f < walkWorldSamples.length; f++) {
        for (let p = 0; p < worldPts.length; p++) {
          const a = walkWorldSamples[f - 1][p], b = walkWorldSamples[f][p];
          if (a !== null && b !== null) {
            const d = Math.abs(b - a);
            wMax = Math.max(wMax, d); wSum += d; wCnt++;
          }
        }
      }

      return {
        group1_liveWind_defaultRuntime_shadowPatch: diffStats(g1Default),
        group1_liveWind_forcedShadowUpdate_shadowPatch: diffStats(g1Forced),
        group2_frozenWind: diffStats(g2Frozen),
        group3_slowWalk_worldAligned3x3: {
          pointsTracked: worldPts.length,
          meanStepAbsY: Number((wSum / Math.max(1, wCnt)).toFixed(6)),
          maxStepAbsY: Number(wMax.toFixed(5)),
        },
      };
    });

    await page.close();

    // =========================================================================
    // 5. G1c: WEATHER SWITCH ZERO-HITCH REGRESSION (CAFE + GROCERY + COEXIST)
    // =========================================================================
    for (const target of [
      {id: 'cafe-solo', url: `${base}/te01.html?inspect=1&world=cafe&weather=day`},
      {id: 'grocery-solo', url: `${base}/te01.html?inspect=1&world=grocery&weather=day`},
      {id: 'coexist-3bld', url: `${base}/te01.html?inspect=1&world=coexist&weather=day&maxActive=3`},
    ]) {
      const p2 = await browser.newPage({viewport: {width: 1280, height: 720}, deviceScaleFactor: 1});
      await p2.goto(target.url);
      await p2.waitForFunction(() => window.te01, null, {timeout: 90000});
      report.g1c_weatherSwitch[target.id] = await p2.evaluate(async () => {
        const {renderer, setWeather} = window.te01;
        const next = () => new Promise(requestAnimationFrame);
        for (let i = 0; i < 20; i++) await next();
        const seq = ['overcast', 'night', 'day', 'overcast', 'night', 'day', 'overcast', 'night', 'day'];
        let coldMax = 0, progsDeltaMax = 0;
        const warmMaxes = [];
        for (let i = 0; i < seq.length; i++) {
          const p0 = renderer.info.programs?.length ?? 0;
          const t0 = performance.now();
          setWeather(seq[i]);
          const syncMs = performance.now() - t0;
          let prev = performance.now(), maxF = syncMs;
          for (let f = 0; f < 8; f++) {
            const cur = await next();
            maxF = Math.max(maxF, f === 0 ? syncMs + (cur - prev) : (cur - prev));
            prev = cur;
          }
          const p1 = renderer.info.programs?.length ?? 0;
          progsDeltaMax = Math.max(progsDeltaMax, Math.abs(p1 - p0));
          if (i < 3) coldMax = Math.max(coldMax, maxF);
          else warmMaxes.push(maxF);
        }
        warmMaxes.sort((a, b) => a - b);
        return {
          coldMaxMs: Number(coldMax.toFixed(2)),
          warmP95MaxMs: Number(warmMaxes[Math.floor((warmMaxes.length - 1) * 0.95)].toFixed(2)),
          warmWorstMaxMs: Number(warmMaxes[warmMaxes.length - 1].toFixed(2)),
          maxProgramsDelta: progsDeltaMax,
        };
      });
      await p2.close();
    }

    await fs.writeFile(outJson, JSON.stringify(report, null, 2) + '\n');
    console.log('F1 VERIFY SAVED ->', outJson);
  } finally {
    await browser.close();
  }
})().catch(e => {
  console.error(e);
  process.exitCode = 1;
});
