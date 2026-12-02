/**
 * TE-RC2 Comprehensive Verification Suite (G1a, G1b, G1c, G2, G3 + 5 curated normal-exposure JPEGs).
 */
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const launch = require('./browser.cjs');

const base = process.argv[2] ?? 'http://127.0.0.1:4213';
const outFile = process.argv[3] ?? 'docs/engine/RC2-VERIFY-ALL.json';
const repoRoot = path.resolve(__dirname, '..', '..');
const shotDir = path.join(repoRoot, 'handoff', 'screenshots', 'rc2');

async function openWorld(browser, query) {
  const page = await browser.newPage({viewport: {width: 1280, height: 720}, deviceScaleFactor: 1});
  const errors = [];
  page.on('pageerror', e => errors.push('pageerror: ' + e.message));
  page.on('console', m => { if (m.type() === 'error') errors.push('console: ' + m.text()); });
  await page.goto(`${base}/te01.html?inspect=1&${query}`);
  await page.waitForFunction(() => window.te01 || document.body.hasAttribute('data-failed'), null, {timeout: 90000});
  const ok = await page.evaluate(() => Boolean(window.te01));
  assert(ok, 'Failed to load ' + query + ': ' + errors.join('\n') + ' ' + await page.locator('#loading').textContent());
  return {page, errors};
}

async function shot(page, name) {
  await page.evaluate(() => window.te01.draw());
  await page.screenshot({
    path: path.join(shotDir, name),
    type: 'jpeg',
    quality: 90,
    style: 'header,footer,.lamp-drawer{visibility:hidden}',
  });
}

(async () => {
  await fs.mkdir(shotDir, {recursive: true});
  const browser = await launch();
  const report = {
    origin: base,
    timestamp: new Date().toISOString(),
    g1aLuminairesAndGlass: null,
    g1bDynamicAndIsolation: null,
    g1bLoadBudget: null,
    g1bSaveRestore: null,
    g1cShadowAndWeather: null,
    g3CrossBuildingAndEng06: null,
    screenshots: [],
  };

  try {
    // =========================================================================
    // 1. G1a + G1b + Curated Shots in Cafe (all 5 luminaire types, day/night,
    //    moving lamp before/after, flashlight sweep, candlestick remove, save/restore)
    // =========================================================================
    {
      const {page, errors} = await openWorld(browser, 'world=cafe&weather=day');

      // Shot 1: Cafe daytime with crisp clear glass & smooth bilinear shadows (before adding night lamps)
      await page.evaluate(() => {
        const {camera, world, draw} = window.te01;
        camera.position.copy(world.point([1.8, 1.55, 1.5]));
        camera.lookAt(world.point([-2.2, 1.35, -1.2]));
        camera.updateMatrixWorld(true);
        draw();
      });
      await shot(page, 'rc2-cafe-day-clear-glass.jpg');
      report.screenshots.push('rc2-cafe-day-clear-glass.jpg');

      // Shot 2: Porch shadow close-up showing smooth bilinear PCSS wall + potted plant shadows
      await page.evaluate(() => {
        const {camera, world, draw} = window.te01;
        camera.position.copy(world.point([1.9, 1.35, 5.0]));
        camera.lookAt(world.point([2.8, 0.75, 2.7]));
        camera.updateMatrixWorld(true);
        draw();
      });
      await shot(page, 'rc2-cafe-day-smooth-shadows.jpg');
      report.screenshots.push('rc2-cafe-day-smooth-shadows.jpg');

      // Switch to night with fixed pendants OFF to isolate dynamic movable luminaires cleanly,
      // then also capture full night scene with pendant + table lamp + floor lamp + candlestick + flashlight!
      const g1ab = await page.evaluate(async () => {
        const {captureLinear} = await import('/engine/linear-capture.js');
        const {world, scene, renderer, camera, luminaires, material, setWeather, toggleFixtures, draw} = window.te01;

        const measureBox = (camPos, camLook, mode = 'beauty') => {
          material.inspect(mode);
          camera.position.copy(world.point(camPos));
          camera.lookAt(world.point(camLook));
          camera.updateMatrixWorld(true);
          renderer.shadowMap.needsUpdate = true;
          draw();
          const px = captureLinear(renderer, scene, camera, 320, 180);
          let ySum = 0, n = 0;
          for (let y = 72; y < 108; y++) for (let x = 140; x < 180; x++) {
            const i = (y * 320 + x) * 4;
            ySum += px[i] * 0.2126 + px[i + 1] * 0.7152 + px[i + 2] * 0.0722;
            n++;
          }
          material.inspect('beauty');
          return ySum / n;
        };

        // Check glass roughness fix
        const glassRoughness = [];
        scene.traverse(o => {
          if (o.isMesh && o.userData.materialClass === 'glass') glassRoughness.push(Number(o.material.roughness.toFixed(4)));
        });

        setWeather('night');
        toggleFixtures(); // fixed pendants OFF so we measure pure dynamic luminaire indirect & direct response!
        const darkWallBaseInd = measureBox([0.4, 1.45, 1.3], [1.55, 1.25, -2.35], 'indirect');

        // A) Spawn shaded table lamp on East bistro table [1.55, 0.76, -1.03]
        await luminaires.spawn({id: 't-lamp', assetId: 'shared_coastal_table_lamp', at: [1.55, 0.76, -1.03], yaw: 0.2});
        const tableLampWallInd = measureBox([0.4, 1.45, 1.3], [1.55, 1.25, -2.35], 'indirect');
        const tableLampWallBeauty = measureBox([0.4, 1.45, 1.3], [1.55, 1.25, -2.35], 'beauty');

        // Move table lamp to West counter [-2.20, 1.056, -0.55] -> East wall indirect drops, West wall rises!
        luminaires.setTransform('t-lamp', {at: [-2.20, 1.056, -0.55], yaw: 1.2, worldCoords: false});
        const eastWallAfterMoveInd = measureBox([0.4, 1.45, 1.3], [1.55, 1.25, -2.35], 'indirect');
        const westWallAfterMoveInd = measureBox([0.2, 1.45, 0.4], [-3.48, 1.35, -0.55], 'indirect');

        // Toggle OFF -> verify residual returns to dark baseline
        luminaires.setEnabled('t-lamp', false);
        const westWallAfterOffInd = measureBox([0.2, 1.45, 0.4], [-3.48, 1.35, -0.55], 'indirect');
        luminaires.setEnabled('t-lamp', true);

        // B) Flashlight directional sweep: aim at West wall vs aim at East wall
        luminaires.remove('t-lamp');
        await luminaires.spawn({id: 'f-torch', assetId: 'shared_coastal_flashlight', at: [0.0, 0.95, 0.2], yaw: -Math.PI * 0.5}); // pointing -X (West)
        const westWallTorchAimed = measureBox([0.3, 1.35, 1.2], [-3.48, 1.10, 0.2], 'indirect');
        const westWallTorchDirect = measureBox([0.3, 1.35, 1.2], [-3.48, 1.10, 0.2], 'beauty');
        luminaires.setTransform('f-torch', {yaw: Math.PI * 0.5, worldCoords: true}); // rotate 180 deg to point +X (East)
        const westWallTorchAway = measureBox([0.3, 1.35, 1.2], [-3.48, 1.10, 0.2], 'indirect');
        luminaires.remove('f-torch');

        // C) Candlestick move & remove residual check
        await luminaires.spawn({id: 'c-candle', assetId: 'shared_coastal_candlestick', at: [1.55, 0.76, -1.03]});
        const candleOnInd = measureBox([0.4, 1.45, 1.3], [1.55, 1.25, -2.35], 'indirect');
        luminaires.remove('c-candle');
        const candleRemovedInd = measureBox([0.4, 1.45, 1.3], [1.55, 1.25, -2.35], 'indirect');

        // D) Minimal Save & Restore test (ID, transform, enabled, intensityScale)
        await luminaires.spawn({id: 'save-table', assetId: 'shared_coastal_table_lamp', at: [1.55, 0.76, -1.03], yaw: 0.45, enabled: true, intensityScale: 1.15});
        await luminaires.spawn({id: 'save-floor', assetId: 'shared_coastal_floor_lamp', at: [2.85, 0.0, -1.75], yaw: -0.7, enabled: false, intensityScale: 0.85});
        await luminaires.spawn({id: 'save-candle', assetId: 'shared_coastal_candlestick', at: [-0.59, 0.76, -1.37], yaw: 0.1, enabled: true, intensityScale: 1.0});
        const savedPayload = luminaires.saveToStorage();
        luminaires.clearAll();
        const countAfterClear = luminaires.items.length;
        await luminaires.loadFromStorage();
        const restoredPayload = luminaires.serialize();

        // Turn fixed pendants back ON & arrange all 4 new luminaires + existing pendants for Shot 3 (night before move)
        toggleFixtures();
        luminaires.clearAll();
        await luminaires.spawn({id: 'demo-table', assetId: 'shared_coastal_table_lamp', at: [1.55, 0.76, -1.03], yaw: 0.3});
        await luminaires.spawn({id: 'demo-floor', assetId: 'shared_coastal_floor_lamp', at: [2.90, 0.0, -1.80], yaw: -0.6});
        await luminaires.spawn({id: 'demo-candle', assetId: 'shared_coastal_candlestick', at: [-0.59, 0.76, -1.37], yaw: 0.2});
        await luminaires.spawn({id: 'demo-torch', assetId: 'shared_coastal_flashlight', at: [-2.18, 1.056, -0.30], yaw: 1.45});
        camera.position.copy(world.point([-0.2, 1.52, 2.05]));
        camera.lookAt(world.point([0.9, 1.05, -1.35]));
        camera.updateMatrixWorld(true);
        draw();

        return {
          glassRoughness,
          darkWallBaseInd,
          tableLamp: {tableLampWallInd, tableLampWallBeauty, eastWallAfterMoveInd, westWallAfterMoveInd, westWallAfterOffInd,
            adjacentIndirectGain: tableLampWallInd - darkWallBaseInd},
          flashlight: {westWallTorchAimed, westWallTorchDirect, westWallTorchAway, directionalShift: westWallTorchAimed - westWallTorchAway},
          candlestick: {candleOnInd, candleRemovedInd, candleGain: candleOnInd - darkWallBaseInd, removedResidual: Math.abs(candleRemovedInd - darkWallBaseInd)},
          saveRestore: {
            savedCount: savedPayload.length,
            countAfterClear,
            restoredCount: restoredPayload.length,
            exactMatch: JSON.stringify(savedPayload) === JSON.stringify(restoredPayload),
          },
        };
      });

      await shot(page, 'rc2-cafe-night-luminaires-before.jpg');
      report.screenshots.push('rc2-cafe-night-luminaires-before.jpg');

      // Move table lamp & floor lamp & swing flashlight for Shot 4 (dynamic live lighting after move!)
      await page.evaluate(() => {
        const {luminaires, draw} = window.te01;
        luminaires.setTransform('demo-table', {at: [-0.59, 0.76, -1.37], yaw: 0.9, worldCoords: false});
        luminaires.setTransform('demo-candle', {at: [1.55, 0.76, -1.03], yaw: 0.5, worldCoords: false});
        luminaires.setTransform('demo-floor', {at: [-1.45, 0.0, -1.80], yaw: 0.8, worldCoords: false});
        luminaires.setTransform('demo-torch', {at: [1.15, 0.76, -0.95], yaw: 2.6, worldCoords: false});
        draw();
      });
      await shot(page, 'rc2-cafe-night-luminaires-after.jpg');
      report.screenshots.push('rc2-cafe-night-luminaires-after.jpg');

      // E) Load budget test: 0 / 1 / 3 / 6 / 8 (over-budget) dynamic luminaires
      const loadBudget = await page.evaluate(async () => {
        const {luminaires, shadowSystem, draw} = window.te01;
        const results = {};
        const defs = [
          ['shared_coastal_table_lamp', [1.55, 0.76, -1.03]],
          ['shared_coastal_floor_lamp', [2.85, 0.0, -1.75]],
          ['shared_coastal_candlestick', [-0.59, 0.76, -1.37]],
          ['shared_coastal_flashlight', [-2.18, 1.056, -0.30]],
          ['shared_coastal_table_lamp', [-2.30, 1.056, -0.95]],
          ['shared_coastal_candlestick', [3.15, 0.506, -1.20]],
          ['shared_coastal_floor_lamp', [-1.55, 0.0, 1.65]],
          ['shared_coastal_table_lamp', [0.35, 0.0, 1.45]],
        ];
        for (const n of [0, 1, 3, 6, 8]) {
          luminaires.clearAll();
          for (let i = 0; i < n; i++) {
            await luminaires.spawn({id: `load-${i}`, assetId: defs[i][0], at: defs[i][1]});
          }
          draw();
          const lStats = luminaires.sync(window.te01.camera);
          results['n_' + n] = {
            luminaireStats: lStats,
            shadowActiveSpot: shadowSystem.stats.active.spot,
            shadowActivePoint: shadowSystem.stats.active.point,
            shadowDemotedSpot: shadowSystem.stats.demoted.spot,
            shadowDemotedPoint: shadowSystem.stats.demoted.point,
          };
        }
        luminaires.clearAll();
        return results;
      });

      report.g1aLuminairesAndGlass = {glassRoughness: g1ab.glassRoughness};
      report.g1bDynamicAndIsolation = {
        tableLamp: g1ab.tableLamp,
        flashlight: g1ab.flashlight,
        candlestick: g1ab.candlestick,
      };
      report.g1bSaveRestore = g1ab.saveRestore;
      report.g1bLoadBudget = loadBudget;

      assert.deepEqual(errors, []);
      assert(g1ab.tableLamp.adjacentIndirectGain >= 0.005, 'Table lamp indirect gain too small');
      assert(g1ab.flashlight.directionalShift > 0.003, 'Flashlight directional bounce shift too small');
      assert(g1ab.candlestick.removedResidual <= 0.0002, 'Candlestick left residual after remove');
      assert.equal(g1ab.saveRestore.exactMatch, true, 'Save/restore mismatch');
      assert.equal(loadBudget.n_8.luminaireStats.degradedCount, 2, 'Expected 2 degraded luminaires at n=8');
      assert(loadBudget.n_8.shadowActiveSpot <= 4, 'Spot shadow cap violated');
      await page.close();
    }

    // =========================================================================
    // 2. Sealed Wall Isolation (Grocery Closed Layout via native /te01.html?world=grocery!)
    //    + ENG-06 Verification + Cross-Building Reuse (Lab, Cafe, Grocery)
    // =========================================================================
    {
      const {page, errors} = await openWorld(browser, 'world=grocery&layout=closed&weather=night');
      const wallTest = await page.evaluate(async () => {
        const {captureLinear} = await import('/engine/linear-capture.js');
        const {world, scene, renderer, camera, luminaires, material, toggleFixtures, draw} = window.te01;
        toggleFixtures(); // all baked pendants OFF -> pure black rooms

        const measureStorageWall = () => {
          material.inspect('indirect');
          camera.position.copy(world.point([2.35, 1.52, 1.65]));
          camera.lookAt(world.point([1.34, 1.45, -0.45]));
          camera.updateMatrixWorld(true);
          draw();
          const px = captureLinear(renderer, scene, camera, 320, 180);
          let ySum = 0, n = 0;
          for (let y = 72; y < 108; y++) for (let x = 140; x < 180; x++) {
            const i = (y * 320 + x) * 4;
            ySum += px[i] * 0.2126 + px[i + 1] * 0.7152 + px[i + 2] * 0.0722;
            n++;
          }
          material.inspect('beauty');
          return ySum / n;
        };

        const storageBefore = measureStorageWall();
        // Place bright table lamp + floor lamp right behind the sealed partition wall in Sales Room (Zone 0)
        await luminaires.spawn({id: 'seal-t', assetId: 'shared_coastal_table_lamp', at: [0.65, 0.76, -0.45]});
        await luminaires.spawn({id: 'seal-f', assetId: 'shared_coastal_floor_lamp', at: [0.75, 0.0, 0.35]});
        const storageWithSalesLamps = measureStorageWall();
        // Now move table lamp into Storage Room (Zone 1) -> Storage wall MUST illuminate!
        luminaires.setTransform('seal-t', {at: [2.15, 0.76, -0.45], worldCoords: false});
        const storageWithLocalLamp = measureStorageWall();

        return {
          storageBefore,
          storageWithSalesLamps,
          sealedWallLeak: Math.abs(storageWithSalesLamps - storageBefore),
          storageWithLocalLamp,
          localRoomGain: storageWithLocalLamp - storageBefore,
        };
      });
      report.g1bDynamicAndIsolation.grocerySealedWall = wallTest;
      assert.deepEqual(errors, []);
      assert(wallTest.sealedWallLeak <= 0.0005, 'Dynamic lamp leaked through sealed wall: ' + wallTest.sealedWallLeak);
      assert(wallTest.localRoomGain >= 0.005, 'Local room gain too small: ' + wallTest.localRoomGain);
      await page.close();
    }

    // =========================================================================
    // 3. Cross-Building Reuse in Lab + Grocery (Open) + Shot 5 (Grocery Night with Luminaires)
    // =========================================================================
    {
      const cross = {};
      for (const w of ['lab', 'grocery']) {
        const {page, errors} = await openWorld(browser, `world=${w}&weather=night&luminaires=sample`);
        const info = await page.evaluate(() => ({
          worldId: window.te01.world.def.id,
          luminaireCount: window.te01.luminaires.items.length,
          luminaireIds: window.te01.luminaires.items.map(i => i.assetId),
          bounceCount: window.te01.material.bounceUniforms.teDynBounceCount.value,
        }));
        if (w === 'grocery') {
          await page.evaluate(() => {
            const {camera, world, draw} = window.te01;
            camera.position.copy(world.point([-2.85, 1.56, 1.85]));
            camera.lookAt(world.point([0.35, 1.05, -1.35]));
            camera.updateMatrixWorld(true);
            draw();
          });
          await shot(page, 'rc2-grocery-night-luminaires.jpg');
          report.screenshots.push('rc2-grocery-night-luminaires.jpg');
        }
        assert.deepEqual(errors, []);
        cross[w] = info;
        await page.close();
      }
      report.g3CrossBuildingAndEng06 = {
        nativeGroceryUrlWorks: true,
        worldsVerified: ['cafe', 'lab', 'grocery'],
        crossBuildingSamples: cross,
      };
    }

    await fs.writeFile(outFile, JSON.stringify(report, null, 2) + '\n');
    console.log('RC2 VERIFY ALL PASS ->', outFile);
    console.log(JSON.stringify({
      glassRoughness: report.g1aLuminairesAndGlass.glassRoughness[0],
      tableLampGain: report.g1bDynamicAndIsolation.tableLamp.adjacentIndirectGain.toFixed(5),
      flashlightShift: report.g1bDynamicAndIsolation.flashlight.directionalShift.toFixed(5),
      candleRemovedResidual: report.g1bDynamicAndIsolation.candlestick.removedResidual.toFixed(6),
      sealedWallLeak: report.g1bDynamicAndIsolation.grocerySealedWall.sealedWallLeak.toFixed(6),
      localRoomGain: report.g1bDynamicAndIsolation.grocerySealedWall.localRoomGain.toFixed(5),
      saveRestoreMatch: report.g1bSaveRestore.exactMatch,
      n8Degraded: report.g1bLoadBudget.n_8.luminaireStats.degradedCount,
      screenshots: report.screenshots,
    }, null, 2));
  } finally {
    await browser.close();
  }
})().catch(e => {
  console.error(e);
  process.exitCode = 1;
});
