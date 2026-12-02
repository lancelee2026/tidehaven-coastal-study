const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const browser = require('./browser.cjs');

const base = process.argv[2] ?? 'http://127.0.0.1:4211';
const output = process.argv[3] ?? '/tmp/te03-n04-verify';

async function openPage(chrome, query) {
  const page = await chrome.newPage({viewport: {width: 1280, height: 720}, deviceScaleFactor: 1});
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
  await page.goto(`${base}/te01.html?inspect=1&${query}`);
  await page.waitForFunction(() => window.te01 || document.body.hasAttribute('data-failed'), null, {timeout: 90000});
  assert(await page.evaluate(() => !!window.te01), errors.join('\n') + ' ' + await page.locator('#loading').textContent());
  return {page, errors};
}

async function shot(page, name) {
  await page.evaluate(() => window.te01.draw());
  await page.screenshot({
    path: path.join(output, name + '.jpg'),
    type: 'jpeg',
    quality: 91,
    style: 'header,footer{visibility:hidden}',
  });
}

(async () => {
  await fs.mkdir(output, {recursive: true});
  const chrome = await browser();
  const report = {origin: base, timestamp: new Date().toISOString()};

  try {
    // =========================================================================
    // A. MULTI-ROOM PRODUCTION CAFE: partitioned (open doorway) vs partitioned-closed
    // =========================================================================
    {
      const testPartition = async (layout) => {
        const {page, errors} = await openPage(chrome, `world=cafe&layout=${layout}&weather=day`);
        const res = await page.evaluate(async (layoutName) => {
          const T = await import('three');
          const {captureLinear} = await import('/engine/linear-capture.js');
          const {world, scene, renderer, camera, region, reflections, material, draw} = window.te01;

          // Verify 2-zone metadata
          const zoneCount = region.zoneCount;
          const reflZoneCount = reflections.zoneCount;
          const joinOpen = region.uniforms.teJoinFade?.value ?? 0;

          // Sample diffuse field in Room 0 (counter-room) vs Room 1 (dining-room)
          const r0Diff = region.sample(world.point([-2.4, 1.2, 0.4]), new T.Vector3(0, 1, 0)).toArray();
          const r1Diff = region.sample(world.point([1.2, 1.2, 0.4]), new T.Vector3(0, 1, 0)).toArray();

          // Sample raw reflection probes in Room 0 vs Room 1 looking along -Z and +X
          const r0Refl = reflections.sampleRaw(new T.Vector3(1, 0, 0), 0);
          const r1Refl = reflections.sampleRaw(new T.Vector3(1, 0, 0), 1);

          // Mount a neutral mirror sphere to trace across the interior doorway (x = -1.7 -> -0.6 at z = 1.2, y = 1.15)
          const mat = new T.MeshPhysicalMaterial({color: '#dcdcdc', metalness: 0.95, roughness: 0.10});
          const sphere = new T.Mesh(new T.SphereGeometry(0.11, 32, 24), mat);
          material.bind(sphere, {materialClass: 'opaque'});
          mat.dispose();
          world.group.add(sphere);

          material.inspect('indirect');
          const xs = [-1.75, -1.55, -1.45, -1.35, -1.25, -1.15, -1.05, -0.95, -0.85, -0.65];
          const trace = [];
          for (const x of xs) {
            sphere.position.set(x, 1.15, 1.20);
            sphere.updateMatrixWorld(true);
            // Look along the open doorway axis (+X -> -X at z = 1.20) so jambs never occlude the sphere
            camera.position.copy(world.point([x + 0.95, 1.18, 1.20]));
            camera.lookAt(world.point([x, 1.15, 1.20]));
            camera.updateMatrixWorld(true);
            draw();
            const px = captureLinear(renderer, scene, camera, 320, 180);
            let ySum = 0, n = 0;
            for (let y = 76; y < 104; y++) for (let ix = 146; ix < 174; ix++) {
              const i = (y * 320 + ix) * 4;
              ySum += px[i] * 0.2126 + px[i + 1] * 0.7152 + px[i + 2] * 0.0722;
              n++;
            }
            trace.push({x, indirectMirrorY: ySum / n});
          }
          material.inspect('beauty');
          world.group.remove(sphere);

          // Set scenic camera showing partition wall & doorway from dining room
          camera.position.copy(world.point([1.85, 1.55, 1.65]));
          camera.lookAt(world.point([-1.4, 1.25, 0.35]));
          camera.updateMatrixWorld(true);
          draw();
          return {layout: layoutName, zoneCount, reflZoneCount, joinOpen, r0Diff, r1Diff, r0Refl, r1Refl, trace};
        }, layout);

        await shot(page, `n04-cafe-${layout}-day`);
        await page.evaluate(() => {
          window.te01.setWeather('night');
          window.te01.draw();
        });
        await shot(page, `n04-cafe-${layout}-night`);
        // Also capture view from inside counter room (Room 0) looking through doorway/wall toward Room 1
        await page.evaluate(() => {
          const {world, camera, draw} = window.te01;
          camera.position.copy(world.point([-2.95, 1.55, 1.85]));
          camera.lookAt(world.point([-0.5, 1.25, 0.65]));
          camera.updateMatrixWorld(true);
          draw();
        });
        await shot(page, `n04-cafe-${layout}-room0-night`);

        assert.deepEqual(errors, []);
        await page.close();
        return res;
      };

      const openPart = await testPartition('partitioned');
      const closedPart = await testPartition('partitioned-closed');
      report.multiRoom = {open: openPart, closed: closedPart};

      assert.equal(openPart.zoneCount, 2);
      assert.equal(openPart.reflZoneCount, 2);
      assert.equal(openPart.joinOpen, 1);
      assert.equal(closedPart.zoneCount, 2);
      assert.equal(closedPart.reflZoneCount, 2);
      assert.equal(closedPart.joinOpen, 0);
      // Distinct room reflection probes (counter-room vs dining-room)
      const diffR0R1 = Math.max(...openPart.r0Refl.map((v, i) => Math.abs(v - openPart.r1Refl[i])));
      assert(diffR0R1 > 0.005, `Expected distinct Room 0 vs Room 1 reflection probes, got diff=${diffR0R1}`);
      // Open doorway transition is smooth (no giant step across interior portal)
      const openMaxStep = Math.max(...openPart.trace.slice(1).map((r, i) => Math.abs(r.indirectMirrorY - openPart.trace[i].indirectMirrorY)));
      report.multiRoom.openMaxInteriorPortalStepY = openMaxStep;
      assert(openMaxStep < 0.04, `Interior doorway indirect step too large: ${openMaxStep}`);
    }

    // =========================================================================
    // B + C + D. MULTI-BUILDING TOWN WORLD:
    //   - Coexistence of 4 distinct buildings with independent lights/probes/reflections
    //   - Independent per-building lamp toggle (no cross-building leakage)
    //   - Dynamic shadow scheduling (>4 candidate SpotLights -> <=4 active + smooth swap)
    //   - Probe cache LRU eviction, reload, and full unload zero-leak verification
    // =========================================================================
    {
      const {page, errors} = await openPage(chrome, 'world=town&weather=night&maxActive=4');
      await shot(page, 'n04-town-overview-night');

      const townResult = await page.evaluate(async () => {
        const T = await import('three');
        const {captureLinear} = await import('/engine/linear-capture.js');
        const {scene, renderer, camera, town, shadowSystem, draw} = window.te01;

        const measureBuildingMirror = (buildingId, localPos, camLocalOffset) => {
          const b = town.get(buildingId);
          const m = new T.MeshPhysicalMaterial({color: '#dcdcdc', metalness: 0.92, roughness: 0.14});
          const s = new T.Mesh(new T.SphereGeometry(0.14, 28, 20), m);
          s.position.fromArray(localPos);
          b.binding.bind(s, {materialClass: 'opaque'});
          m.dispose();
          b.space.group.add(s);
          camera.position.copy(b.space.point([localPos[0] + camLocalOffset[0], localPos[1] + camLocalOffset[1], localPos[2] + camLocalOffset[2]]));
          camera.lookAt(b.space.point(localPos));
          camera.updateMatrixWorld(true);
          draw();
          const px = captureLinear(renderer, scene, camera, 320, 180);
          b.space.group.remove(s);
          s.geometry.dispose();
          s.material.dispose();
          let ySum = 0, n = 0;
          for (let y = 76; y < 104; y++) for (let x = 146; x < 174; x++) {
            const i = (y * 320 + x) * 4;
            ySum += px[i] * 0.2126 + px[i + 1] * 0.7152 + px[i + 2] * 0.0722;
            n++;
          }
          return ySum / n;
        };

        // 1) Independent per-building lamp control at night
        const cafeOnY = measureBuildingMirror('cafe-duplex', [1.1, 1.15, -0.3], [0, 0.1, 1.4]);
        const labBeforeY = measureBuildingMirror('lab-studio', [1.0, 1.15, -0.2], [0, 0.1, 1.4]);

        town.setBuildingFixtures('cafe-duplex', false);
        const cafeOffY = measureBuildingMirror('cafe-duplex', [1.1, 1.15, -0.3], [0, 0.1, 1.4]);
        const labAfterY = measureBuildingMirror('lab-studio', [1.0, 1.15, -0.2], [0, 0.1, 1.4]);
        const cafeTeFixOff = town.get('cafe-duplex').region.uniforms.teFixture.value;
        const labTeFixOn = town.get('lab-studio').region.uniforms.teFixture.value;
        town.setBuildingFixtures('cafe-duplex', true);

        // 2) Dynamic shadow scheduling (>4 spotlights across 4 buildings: 7 total candidates, cap 4)
        // Camera at west side (near cafe-west & cafe-duplex)
        camera.position.set(-8.0, 2.2, 8.5);
        camera.lookAt(-6.0, 1.2, 0.5);
        camera.updateMatrixWorld(true);
        draw();
        const shadowWest = JSON.parse(JSON.stringify(shadowSystem.stats));

        // Camera at east side (near lab-studio & cafe-east-closed)
        camera.position.set(19.5, 2.2, 8.5);
        camera.lookAt(18.0, 1.2, -0.5);
        camera.updateMatrixWorld(true);
        draw();
        const shadowEast = JSON.parse(JSON.stringify(shadowSystem.stats));

        // Verify exact slot parameter alignment for active shadow spotlights
        const activeSpotLights = [];
        scene.traverse(o => { if (o.isSpotLight && o.castShadow && o.visible) activeSpotLights.push(o); });
        const slotMismatch = activeSpotLights.some((l, idx) => {
          const p = shadowSystem.uniforms.teSpotShadowParam.value[idx];
          const expectedNear = l.shadow.camera.near;
          return Math.abs(p.y - expectedNear) > 1e-4;
        });

        // 3) Probe cache budget enforcement: shrink maxActiveBuildings 4 -> 2, teleport west -> east -> disposeAll
        const texAt4 = renderer.info.memory.textures;
        const statsAt4 = town.stats();

        town.cache.setBudget({maxActiveBuildings: 2});
        camera.position.set(-13.5, 1.6, 5.0);
        camera.lookAt(-13.5, 1.4, 0.0);
        camera.updateMatrixWorld(true);
        draw();
        const texAt2West = renderer.info.memory.textures;
        const statsAt2West = town.stats();

        camera.position.set(23.5, 1.6, 5.0);
        camera.lookAt(23.5, 1.4, -1.0);
        camera.updateMatrixWorld(true);
        draw();
        const texAt2East = renderer.info.memory.textures;
        const statsAt2East = town.stats();

        // Return west after all base asset textures have been uploaded once to verify zero leak on repeated LRU swaps
        camera.position.set(-13.5, 1.6, 5.0);
        camera.lookAt(-13.5, 1.4, 0.0);
        camera.updateMatrixWorld(true);
        draw();
        const texAt2WestReturn = renderer.info.memory.textures;
        const statsAt2WestReturn = town.stats();

        // Full unload leak check
        town.disposeAll();
        draw();
        const texAfterDispose = renderer.info.memory.textures;
        const statsAfterDispose = town.stats();

        return {
          independentFixtures: {cafeOnY, cafeOffY, labBeforeY, labAfterY, cafeTeFixOff, labTeFixOn},
          shadowScheduling: {
            west: shadowWest,
            east: shadowEast,
            activeSpotCount: activeSpotLights.length,
            slotMismatch,
          },
          probeCache: {
            texAt4, statsAt4,
            texAt2West, statsAt2West,
            texAt2East, statsAt2East,
            texAt2WestReturn, statsAt2WestReturn,
            texAfterDispose, statsAfterDispose,
          },
        };
      });

      report.town = townResult;
      assert.deepEqual(errors, []);

      // Independent building lighting assertions
      const fx = townResult.independentFixtures;
      assert.equal(fx.cafeTeFixOff, 0);
      assert.equal(fx.labTeFixOn, 1);
      assert(fx.cafeOnY > fx.cafeOffY * 40, `Expected cafe-duplex off drop >40x, got on=${fx.cafeOnY} off=${fx.cafeOffY}`);
      assert(Math.abs(fx.labBeforeY - fx.labAfterY) / Math.max(fx.labBeforeY, 1e-5) < 0.02,
        `Turning off cafe-duplex lamps affected lab-studio: before=${fx.labBeforeY} after=${fx.labAfterY}`);

      // Dynamic shadow scheduling assertions (7 candidates > 4 cap)
      const sh = townResult.shadowScheduling;
      assert(sh.west.candidates.spot === 7, `Expected 7 candidate spots in 4-building town, got ${sh.west.candidates.spot}`);
      assert(sh.west.active.spot === 4 && sh.east.active.spot === 4, 'Expected active spots capped at 4');
      assert(sh.west.demoted.spot === 3 && sh.east.demoted.spot === 3, 'Expected 3 distant spots demoted');
      assert(sh.east.swaps > sh.west.swaps, 'Expected dynamic shadow slot handover when moving across town');
      assert.notDeepEqual(sh.west.slots.spot, sh.east.slots.spot, 'Expected different active spotlight slots west vs east');
      assert.equal(sh.slotMismatch, false, 'Shadow uniform slot parameters mismatched active spotlights');

      // Probe cache load/evict/reload/unload assertions
      const pc = townResult.probeCache;
      assert.equal(pc.statsAt4.activeBuildings, 4);
      assert.equal(pc.statsAt2West.activeBuildings, 2);
      assert.equal(pc.statsAt2West.evictedBuildings, 2);
      assert(pc.texAt2West < pc.texAt4, `Expected GPU texture count to drop on eviction: at4=${pc.texAt4} at2=${pc.texAt2West}`);
      assert(pc.statsAt2East.hydrateOps > pc.statsAt2West.hydrateOps && pc.statsAt2East.evictOps > pc.statsAt2West.evictOps,
        'Expected LRU hydrate + evict ops on teleporting across town');
      assert(Math.abs(pc.texAt2WestReturn - pc.texAt2East) <= 1,
        `Expected zero texture leak on round-trip LRU swap: east=${pc.texAt2East} westReturn=${pc.texAt2WestReturn}`);
      assert(pc.texAfterDispose < pc.texAt2WestReturn,
        `Expected texture count to drop after disposeAll: before=${pc.texAt2WestReturn} after=${pc.texAfterDispose}`);

      await page.close();
    }

    // Also capture a clean daylight town overview screenshot
    {
      const {page, errors} = await openPage(chrome, 'world=town&weather=day&maxActive=4');
      await shot(page, 'n04-town-overview-day');
      assert.deepEqual(errors, []);
      await page.close();
    }

    // =========================================================================
    // E. SHADOW TEMPORAL STABILITY UNDER CONTINUOUS CAMERA MOTION (ENG-02)
    // =========================================================================
    {
      const testTemporal = async (weather, startPos, endPos, lookTarget, anchorWorld) => {
        const {page, errors} = await openPage(chrome, `world=cafe&weather=${weather}`);
        const trace = await page.evaluate(async ({startPos, endPos, lookTarget, anchorWorld}) => {
          const T = await import('three');
          const {captureLinear} = await import('/engine/linear-capture.js');
          const {world, scene, renderer, camera, draw} = window.te01;
          renderer.setAnimationLoop(null);
          const anchor = world.point(anchorWorld);
          const steps = 20;
          const samples = [];
          for (let i = 0; i < steps; i++) {
            const t = i / (steps - 1);
            const p = startPos.map((v, k) => v + (endPos[k] - v) * t);
            camera.position.copy(world.point(p));
            camera.lookAt(world.point(lookTarget));
            camera.updateMatrixWorld(true);
            draw();
            const px = captureLinear(renderer, scene, camera, 640, 360);
            const proj = anchor.clone().project(camera);
            const cx = Math.round((proj.x + 1) * 0.5 * 640);
            const cy = Math.round((1 - proj.y) * 0.5 * 360);
            // Average 5x5 patch centered on the projected 3D anchor point to measure temporal shimmer
            let ySum = 0, n = 0;
            for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) {
              const x = Math.max(0, Math.min(639, cx + dx));
              const y = Math.max(0, Math.min(359, cy + dy));
              const idx = (y * 640 + x) * 4;
              ySum += px[idx] * 0.2126 + px[idx + 1] * 0.7152 + px[idx + 2] * 0.0722;
              n++;
            }
            samples.push({frame: i, px: [cx, cy], Y: ySum / n});
          }
          const deltas = samples.slice(1).map((s, i) => Math.abs(s.Y - samples[i].Y));
          const ys = samples.map(s => s.Y);
          const mean = ys.reduce((a, b) => a + b, 0) / ys.length;
          const std = Math.sqrt(ys.reduce((a, b) => a + (b - mean) ** 2, 0) / ys.length);
          const maxStep = Math.max(...deltas);
          const meanStep = deltas.reduce((a, b) => a + b, 0) / deltas.length;
          return {meanY: mean, stdY: std, maxFrameStepY: maxStep, meanFrameStepY: meanStep, relStep: meanStep / Math.max(mean, 1e-4), samples};
        }, {startPos, endPos, lookTarget, anchorWorld});
        assert.deepEqual(errors, []);
        await page.close();
        return trace;
      };

      // Day sun mullion shadow patch on floor while walking & panning smoothly
      const daySunMotion = await testTemporal('day', [2.2, 1.60, 1.10], [1.4, 1.60, 0.75], [-1.6, 0.35, 0.5], [-1.7, 0.01, 0.65]);
      // Night pendant spotlight penumbra on oak floor while walking smoothly
      const nightSpotMotion = await testTemporal('night', [2.2, 1.60, 1.10], [1.4, 1.60, 0.75], [-0.5, 0.20, -0.7], [-0.8, 0.01, -0.6]);

      report.shadowTemporalStability = {daySunMotion, nightSpotMotion};
      assert(daySunMotion.maxFrameStepY < 0.025, `Day sun shadow motion jitter too large: ${daySunMotion.maxFrameStepY}`);
      assert(nightSpotMotion.maxFrameStepY < 0.025, `Night spot shadow motion jitter too large: ${nightSpotMotion.maxFrameStepY}`);
    }

    await fs.writeFile(path.join(output, 'n04-verify.json'), JSON.stringify(report, null, 2) + '\n');
    console.log('N04_VERIFY_ALL_PASS');
    console.log(JSON.stringify({
      multiRoomOpenStep: report.multiRoom.openMaxInteriorPortalStepY,
      townShadowWest: report.town.shadowScheduling.west.slots.spot,
      townShadowEast: report.town.shadowScheduling.east.slots.spot,
      townTexBudget: {
        at4: report.town.probeCache.texAt4,
        at2West: report.town.probeCache.texAt2West,
        at2East: report.town.probeCache.texAt2East,
        afterDispose: report.town.probeCache.texAfterDispose,
      },
      temporal: {
        dayMaxStep: report.shadowTemporalStability.daySunMotion.maxFrameStepY,
        dayMeanStep: report.shadowTemporalStability.daySunMotion.meanFrameStepY,
        nightMaxStep: report.shadowTemporalStability.nightSpotMotion.maxFrameStepY,
        nightMeanStep: report.shadowTemporalStability.nightSpotMotion.meanFrameStepY,
      },
    }, null, 2));
  } finally {
    await chrome.close();
  }
})().catch(e => {
  console.error(e);
  process.exitCode = 1;
});
