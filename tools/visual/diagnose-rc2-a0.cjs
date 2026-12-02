/**
 * TE-RC2 Phase A0: Root-Cause & Baseline Reproduction on Untouched 4212 (R13 / RC1).
 * Measures:
 *  1. Weather toggle cold & warm frame-interval hitches (day -> overcast -> night -> day),
 *     isolating PMREM regen time, shader program count changes (sun.castShadow flip!), and shadow update.
 *  2. Shadow aliasing & temporal crawling/boiling on walls & potted/olive foliage
 *     under static camera (sway ON vs OFF) and slow walk pan.
 *  3. Glass material parameters (roughness, transmission, opacity, thickness, IOR) in kit.glb.
 *  4. Daytime indoor indirect luminance & nighttime pendant wall hotspot profiles (direct vs indirect).
 */
const fs = require('node:fs/promises');
const path = require('node:path');
const launch = require('./browser.cjs');

const base = process.argv[2] ?? 'http://127.0.0.1:4212';
const outFile = process.argv[3] ?? 'docs/engine/RC2-A0-DIAGNOSIS.json';
const shotDir = '/tmp/rc2-a0-shots';

(async () => {
  await fs.mkdir(shotDir, {recursive: true});
  const browser = await launch();
  const report = {
    origin: base,
    timestamp: new Date().toISOString(),
    weatherSwitchHitch: {},
    shadowStability: {},
    glassAudit: {},
    lightingHotspotAndIndirect: {},
  };

  try {
    // =========================================================================
    // 1. WEATHER SWITCH HITCH PROFILING (Cafe Solo + R13 Coexist 3-Building)
    // =========================================================================
    for (const target of [
      {id: 'cafe-solo', url: `${base}/te01.html?inspect=1&world=cafe&weather=day`},
      {id: 'grocery-solo', url: `${base}/te01.html?inspect=1&world=grocery&weather=day`},
      {id: 'coexist-3bld', url: `${base}/te01.html?inspect=1&world=coexist&weather=day&maxActive=3`},
    ]) {
      const page = await browser.newPage({viewport: {width: 1280, height: 720}, deviceScaleFactor: 1});
      await page.goto(target.url);
      await page.waitForFunction(() => window.te01, null, {timeout: 90000});

      const hitch = await page.evaluate(async () => {
        const {renderer, setWeather, reflections, town, env} = window.te01;
        const nextFrame = () => new Promise(requestAnimationFrame);
        // Settle 30 frames first
        for (let i = 0; i < 30; i++) await nextFrame();

        const sequence = ['overcast', 'night', 'day', 'overcast', 'night', 'day', 'overcast', 'night', 'day'];
        const events = [];
        for (let idx = 0; idx < sequence.length; idx++) {
          const w = sequence[idx];
          const progsBefore = renderer.info.programs ? renderer.info.programs.length : -1;
          const sunShadowBefore = env.sun.castShadow;

          const tStart = performance.now();
          setWeather(w);
          const syncSetWeatherMs = performance.now() - tStart;

          const pmremMs = town
            ? town.buildings.reduce((s, b) => s + (b.reflections?.lastPmremMs ?? 0), 0)
            : (reflections?.lastPmremMs ?? 0);
          const composeMs = town
            ? town.buildings.reduce((s, b) => s + (b.reflections?.lastComposeMs ?? 0), 0)
            : (reflections?.lastComposeMs ?? 0);

          // Measure next 10 rAF intervals to catch GPU/shader-compile stall on the draw frame
          const rafDeltas = [];
          let prev = performance.now();
          for (let f = 0; f < 10; f++) {
            const cur = await nextFrame();
            rafDeltas.push(cur - prev);
            prev = cur;
          }
          const progsAfter = renderer.info.programs ? renderer.info.programs.length : -1;
          events.push({
            cycle: Math.floor(idx / 3) + 1,
            phase: idx < 3 ? 'cold' : 'warm',
            toWeather: w,
            sunShadowFlip: `${sunShadowBefore}->${env.sun.castShadow}`,
            programsDelta: progsAfter - progsBefore,
            totalPrograms: progsAfter,
            syncSetWeatherMs: Number(syncSetWeatherMs.toFixed(2)),
            pmremMs: Number(pmremMs.toFixed(2)),
            composeMs: Number(composeMs.toFixed(2)),
            firstFrameMs: Number((syncSetWeatherMs + rafDeltas[0]).toFixed(2)),
            maxFrameMs: Number(Math.max(syncSetWeatherMs + rafDeltas[0], ...rafDeltas).toFixed(2)),
            rafDeltas: rafDeltas.map(v => Number(v.toFixed(2))),
          });
        }
        const warmMaxes = events.filter(e => e.phase === 'warm').map(e => e.maxFrameMs).sort((a, b) => a - b);
        const coldMaxes = events.filter(e => e.phase === 'cold').map(e => e.maxFrameMs).sort((a, b) => a - b);
        return {
          events,
          coldMaxMs: coldMaxes[coldMaxes.length - 1],
          warmP95MaxMs: warmMaxes[Math.floor((warmMaxes.length - 1) * 0.95)],
          warmWorstMaxMs: warmMaxes[warmMaxes.length - 1],
        };
      });
      report.weatherSwitchHitch[target.id] = hitch;
      await page.close();
      console.log('HITCH', target.id, 'coldMax:', hitch.coldMaxMs, 'warmP95:', hitch.warmP95MaxMs, 'warmWorst:', hitch.warmWorstMaxMs);
    }

    // =========================================================================
    // 2. SHADOW CRAWLING / BOILING & WALL ALIASING DIAGNOSIS (Cafe Day + Night)
    // =========================================================================
    {
      const page = await browser.newPage({viewport: {width: 1280, height: 720}, deviceScaleFactor: 1});
      await page.goto(`${base}/te01.html?inspect=1&world=cafe&weather=day`);
      await page.waitForFunction(() => window.te01, null, {timeout: 90000});

      // Capture A0 baseline screenshots of Cafe day wall/plant shadows + night pendant wall hotspot + glass
      const shadowAndGlass = await page.evaluate(async () => {
        const {captureLinear} = await import('/engine/linear-capture.js');
        const {world, scene, renderer, camera, env, store, setWeather, draw} = window.te01;

        // A) Glass material audit across all meshes
        const glassMaterials = [];
        const foliageMaterials = [];
        scene.traverse(o => {
          if (!o.isMesh) return;
          const m = o.material;
          if (o.userData.materialClass === 'glass') {
            glassMaterials.push({
              mesh: o.name,
              color: '#' + m.color.getHexString(),
              roughness: m.roughness,
              metalness: m.metalness,
              transmission: m.transmission ?? 0,
              opacity: m.opacity,
              ior: m.ior ?? null,
              thickness: m.thickness ?? null,
              transparent: m.transparent,
              hasRoughnessMap: Boolean(m.roughnessMap),
              hasNormalMap: Boolean(m.normalMap),
              hasMap: Boolean(m.map),
            });
          } else if (o.userData.materialClass === 'foliage' && foliageMaterials.length < 6) {
            foliageMaterials.push({
              mesh: o.name,
              alphaTest: m.alphaTest,
              alphaToCoverage: m.alphaToCoverage,
              side: m.side,
              roughness: m.roughness,
            });
          }
        });

        // B) Static camera on porch potted plant shadow (sway ON + 0.24s shadow updates vs sway OFF)
        const measureTemporalJitter = async (camPos, camLook, frames, mode) => {
          camera.position.copy(world.point(camPos));
          camera.lookAt(world.point(camLook));
          camera.updateMatrixWorld(true);
          const next = () => new Promise(requestAnimationFrame);
          const W = 320, H = 180;
          const snaps = [];
          for (let f = 0; f < frames; f++) {
            if (mode === 'slow-walk') {
              camera.position.x += 0.015;
              camera.lookAt(world.point(camLook));
              camera.updateMatrixWorld(true);
            }
            if (mode === 'static-sway-frozen') {
              // Force shadow map NOT updated and sway NOT ticking
              draw();
            } else {
              // Wait 4 real rAFs (~67ms) so 0.24s shadow update cadence fires several times
              for (let k = 0; k < 4; k++) await next();
            }
            snaps.push(captureLinear(renderer, scene, camera, W, H));
          }
          const frameDiffs = [];
          let worstPixelJump = 0;
          let pixelsJumpingOver002 = 0;
          for (let i = 1; i < snaps.length; i++) {
            let sum = 0, maxD = 0, jumpCnt = 0;
            const a = snaps[i - 1], b = snaps[i];
            for (let p = 0; p < a.length; p += 4) {
              const ya = a[p] * 0.2126 + a[p + 1] * 0.7152 + a[p + 2] * 0.0722;
              const yb = b[p] * 0.2126 + b[p + 1] * 0.7152 + b[p + 2] * 0.0722;
              const d = Math.abs(yb - ya);
              sum += d;
              if (d > maxD) maxD = d;
              if (d > 0.02) jumpCnt++;
            }
            frameDiffs.push({meanAbsY: Number((sum / (W * H)).toFixed(6)), maxAbsY: Number(maxD.toFixed(5)), pixelsOver002: jumpCnt});
            if (maxD > worstPixelJump) worstPixelJump = maxD;
            pixelsJumpingOver002 = Math.max(pixelsJumpingOver002, jumpCnt);
          }
          return {
            sunMapSize: [env.sun.shadow.mapSize.x, env.sun.shadow.mapSize.y],
            sunOrthoSpanM: env.sun.shadow.camera.right - env.sun.shadow.camera.left,
            sunTexelCm: Number((((env.sun.shadow.camera.right - env.sun.shadow.camera.left) / env.sun.shadow.mapSize.x) * 100).toFixed(2)),
            worstPixelJump: Number(worstPixelJump.toFixed(5)),
            maxPixelsOver002: pixelsJumpingOver002,
            frameDiffs,
          };
        };

        // Potted plant shadow-only ROI on stone paving (excludes physical swaying leaf geometry)
        setWeather('day');
        const staticShadowPatchLive = await measureTemporalJitter([2.55, 0.95, 4.45], [2.85, 0.02, 3.65], 12, 'live');
        const staticFoliageLive = await measureTemporalJitter([2.2, 1.35, 5.1], [3.2, 0.35, 3.8], 12, 'live');
        const staticFoliageFrozen = await measureTemporalJitter([2.2, 1.35, 5.1], [3.2, 0.35, 3.8], 6, 'static-sway-frozen');
        const slowWalkWallShadow = await measureTemporalJitter([0.2, 1.55, 5.2], [2.4, 1.2, 2.4], 10, 'slow-walk');

        // C) Night pendant wall hotspot & direct/indirect separation in Cafe
        setWeather('night');
        camera.position.copy(world.point([1.8, 1.55, 1.5]));
        camera.lookAt(world.point([-2.2, 1.55, -1.8]));
        camera.updateMatrixWorld(true);
        draw();

        const sampleMode = (mode) => {
          window.te01.material.inspect(mode);
          draw();
          const px = captureLinear(renderer, scene, camera, 320, 180);
          let maxY = 0, sumY = 0, n = 320 * 180;
          const ys = [];
          for (let i = 0; i < px.length; i += 4) {
            const y = px[i] * 0.2126 + px[i + 1] * 0.7152 + px[i + 2] * 0.0722;
            ys.push(y);
            sumY += y;
            if (y > maxY) maxY = y;
          }
          ys.sort((a, b) => a - b);
          return {
            meanY: Number((sumY / n).toFixed(5)),
            p50Y: Number(ys[Math.floor(n * 0.5)].toFixed(5)),
            p95Y: Number(ys[Math.floor(n * 0.95)].toFixed(5)),
            p99Y: Number(ys[Math.floor(n * 0.99)].toFixed(5)),
            maxY: Number(maxY.toFixed(5)),
          };
        };
        const nightCafeBeauty = sampleMode('beauty');
        const nightCafeDirect = sampleMode('direct');
        const nightCafeIndirect = sampleMode('indirect');
        window.te01.material.inspect('beauty');

        // Day indoor dark corner separation
        setWeather('day');
        camera.position.copy(world.point([1.8, 1.55, 1.5]));
        camera.lookAt(world.point([-2.2, 1.35, -1.2]));
        camera.updateMatrixWorld(true);
        const dayCafeBeauty = sampleMode('beauty');
        const dayCafeDirect = sampleMode('direct');
        const dayCafeIndirect = sampleMode('indirect');
        window.te01.material.inspect('beauty');
        draw();

        return {
          glassMaterials,
          foliageMaterials,
          staticShadowPatchLive,
          staticFoliageLive,
          staticFoliageFrozen,
          slowWalkWallShadow,
          cafeNightIndoor: {beauty: nightCafeBeauty, direct: nightCafeDirect, indirect: nightCafeIndirect},
          cafeDayIndoor: {beauty: dayCafeBeauty, direct: dayCafeDirect, indirect: dayCafeIndirect},
        };
      });

      report.glassAudit = {
        glassMaterials: shadowAndGlass.glassMaterials,
        foliageMaterials: shadowAndGlass.foliageMaterials,
      };
      report.shadowStability = {
        staticShadowPatchLive: shadowAndGlass.staticShadowPatchLive,
        staticFoliageLive: shadowAndGlass.staticFoliageLive,
        staticFoliageFrozen: shadowAndGlass.staticFoliageFrozen,
        slowWalkWallShadow: shadowAndGlass.slowWalkWallShadow,
      };
      report.lightingHotspotAndIndirect = {
        cafeDayIndoor: shadowAndGlass.cafeDayIndoor,
        cafeNightIndoor: shadowAndGlass.cafeNightIndoor,
      };

      // Save A0 baseline diagnostic shots
      await page.screenshot({path: path.join(shotDir, 'a0-cafe-day-indoor.jpg'), type: 'jpeg', quality: 90, style: 'header,footer{visibility:hidden}'});
      await page.evaluate(() => { window.te01.setWeather('night'); window.te01.draw(); });
      await page.screenshot({path: path.join(shotDir, 'a0-cafe-night-hotspot.jpg'), type: 'jpeg', quality: 90, style: 'header,footer{visibility:hidden}'});
      await page.evaluate(() => {
        window.te01.setWeather('day');
        window.te01.camera.position.copy(window.te01.world.point([1.9, 1.35, 5.0]));
        window.te01.camera.lookAt(window.te01.world.point([2.8, 0.75, 2.7]));
        window.te01.camera.updateMatrixWorld(true);
        window.te01.draw();
      });
      await page.screenshot({path: path.join(shotDir, 'a0-cafe-day-shadow-glass.jpg'), type: 'jpeg', quality: 90, style: 'header,footer{visibility:hidden}'});

      await page.close();
    }

    await fs.writeFile(outFile, JSON.stringify(report, null, 2) + '\n');
    console.log('A0 DIAGNOSIS SAVED ->', outFile);
  } finally {
    await browser.close();
  }
})().catch(e => {
  console.error(e);
  process.exitCode = 1;
});
