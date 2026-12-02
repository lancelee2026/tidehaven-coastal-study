const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs/promises');
const path = require('node:path');
const browser = require('./browser.cjs');

const base = process.argv[2] ?? 'http://127.0.0.1:4212';
const webglOut = process.argv[3] ?? '/tmp/r13-webgl';
const repoRoot = path.resolve(__dirname, '..', '..');
const shotOut = path.join(repoRoot, 'handoff', 'screenshots', 'r13');

async function sha256File(absPath) {
  const buf = await fs.readFile(absPath);
  return crypto.createHash('sha256').update(buf).digest('hex');
}

async function openR13(chrome, query) {
  const page = await chrome.newPage({viewport: {width: 1280, height: 720}, deviceScaleFactor: 1});
  const errors = [];
  page.on('pageerror', e => errors.push('pageerror: ' + e.message));
  page.on('console', m => { if (m.type() === 'error') errors.push('console: ' + m.text()); });
  await page.goto(`${base}/r13.html?inspect=1&${query}`);
  await page.waitForFunction(() => window.te01 || document.body.dataset.error, null, {timeout: 90000});
  const loadErr = await page.evaluate(() => document.body.dataset.error || null);
  assert(!loadErr, 'r13.html load error: ' + loadErr + ' ' + errors.join('\n'));
  return {page, errors};
}

async function captureJpeg(page, filename) {
  await page.evaluate(() => window.te01.draw());
  await page.screenshot({
    path: path.join(shotOut, filename),
    type: 'jpeg',
    quality: 90,
    style: 'header,footer{visibility:hidden}',
  });
}

(async () => {
  await fs.mkdir(webglOut, {recursive: true});
  await fs.mkdir(shotOut, {recursive: true});
  const prereg = JSON.parse(await fs.readFile(path.join(repoRoot, 'docs/engine/R13-PREREGISTRATION.json'), 'utf8'));
  const frozenManifest = JSON.parse(await fs.readFile(path.join(repoRoot, 'docs/engine/R13-FROZEN-HASHES.json'), 'utf8'));

  const report = {
    origin: base,
    timestamp: new Date().toISOString(),
    f01FrozenCheck: null,
    rc1InterfaceRepro: null,
    f02ValidationAndStaleCheck: null,
    f03WebglCaptures: {},
    f04SpatialIsolation: null,
    f05MovingPropAndMaterials: null,
    f06Coexistence: null,
    screenshots: [],
  };

  // ===========================================================================
  // F01: Verify SHA-256 of all 70 frozen files
  // ===========================================================================
  {
    const mismatches = [];
    for (const [rel, expected] of Object.entries(frozenManifest.hashes)) {
      const actual = await sha256File(path.join(repoRoot, rel));
      if (actual !== expected) mismatches.push({file: rel, expected, actual});
    }
    report.f01FrozenCheck = {
      checkedFiles: Object.keys(frozenManifest.hashes).length,
      mismatches,
      ok: mismatches.length === 0,
    };
    assert.equal(mismatches.length, 0, 'Frozen files modified: ' + JSON.stringify(mismatches));
  }

  const chrome = await browser();
  try {
    // =========================================================================
    // RC1 Interface Repro: frozen /te01.html?world=grocery must fail with Unknown world
    // =========================================================================
    {
      const page = await chrome.newPage({viewport: {width: 800, height: 600}, deviceScaleFactor: 1});
      const errs = [];
      page.on('pageerror', e => errs.push(e.message));
      page.on('console', m => { if (m.type() === 'error') errs.push(m.text()); });
      await page.goto(`${base}/te01.html?world=grocery`);
      await page.waitForTimeout(800);
      const loadingText = await page.locator('#loading').textContent();
      report.rc1InterfaceRepro = {
        url: '/te01.html?world=grocery',
        loadingText: loadingText?.trim(),
        errors: errs,
        confirmedBlockedByHardcodedWorldFiles: errs.some(e => e.includes('Unknown world: grocery')) || (loadingText || '').includes('Unknown world'),
      };
      await page.close();
    }

    // =========================================================================
    // F02 Stale/Corrupted Pack Rejection Check (using frozen loadRegion & loadReflections)
    // =========================================================================
    {
      const {page, errors} = await openR13(chrome, 'mode=solo&layout=default&weather=day');
      const staleCheck = await page.evaluate(async () => {
        const T = await import('three');
        const {resolveTransport, loadRegion} = await import('/engine/region.js');
        const {loadReflections} = await import('/engine/reflections.js');
        const {env, renderer} = window.te01;
        const def = await (await fetch('/worlds/coastal_grocery_01.json')).json();
        const layout = await resolveTransport(def, 'default');
        // Mutate fixture intensity in memory to simulate stale bake metadata
        const mutatedLayout = {
          ...layout,
          def: {
            ...layout.def,
            fixtures: layout.def.fixtures.map((f, idx) => idx === 0 ? {...f, intensity: f.intensity + 1} : f),
          },
        };
        let regionRejected = null;
        try {
          await loadRegion(mutatedLayout, new T.Matrix4(), new T.Matrix4(), env);
        } catch (e) {
          regionRejected = e.message;
        }
        let reflRejected = null;
        try {
          await loadReflections(mutatedLayout, renderer, env);
        } catch (e) {
          reflRejected = e.message;
        }
        // Also check metadata of active loaded packs
        const regionMeta = window.te01.region.metadata;
        const reflMeta = window.te01.reflections.metadata;
        return {
          regionRejected,
          reflRejected,
          regionValidProbes: regionMeta.validProbes,
          regionZones: regionMeta.zones?.length ?? 0,
          regionJoinOpen: regionMeta.join?.open ?? null,
          reflProbes: reflMeta.probes?.length ?? 0,
          regionBytes: window.te01.region.bytes,
          reflVramBytes: window.te01.reflections.vramBytes,
        };
      });
      report.f02ValidationAndStaleCheck = {
        ...staleCheck,
        consoleErrors: errors,
        staleRejectionConfirmed: Boolean(staleCheck.regionRejected && staleCheck.reflRejected),
      };
      assert.deepEqual(errors, []);
      assert(staleCheck.regionRejected && staleCheck.regionRejected.includes('stale'), 'Expected stale rejection for region');
      assert(staleCheck.reflRejected && staleCheck.reflRejected.includes('stale'), 'Expected stale rejection for reflections');
      await page.close();
    }

    // =========================================================================
    // F03: Linear RGBA32F captures for ALL pre-registered cameras x weathers
    //      + Curated real Chrome JPEGs for default & closed layouts
    // =========================================================================
    for (const layoutName of ['default', 'closed']) {
      const cams = prereg.cameras.filter(c => c.layout === layoutName);
      if (!cams.length) continue;
      const {page, errors} = await openR13(chrome, `mode=solo&layout=${layoutName}&weather=day`);

      for (const cam of cams) {
        for (const weather of cam.weathers) {
          const tag = `${cam.id}-${weather}`;
          const cap = await page.evaluate(async ({cam, weather}) => {
            const {captureLinear} = await import('/engine/linear-capture.js');
            const {world, scene, renderer, camera, setWeather, draw} = window.te01;
            setWeather(weather);
            camera.fov = cam.fov;
            camera.aspect = cam.width / cam.height;
            camera.updateProjectionMatrix();
            camera.position.copy(world.point(cam.pos));
            camera.lookAt(world.point(cam.lookAt));
            camera.updateMatrixWorld(true);
            renderer.shadowMap.needsUpdate = true;
            draw();
            draw();
            const px = captureLinear(renderer, scene, camera, cam.width, cam.height);
            const bytes = new Uint8Array(px.buffer);
            let binary = '';
            for (let i = 0; i < bytes.length; i += 0x4000) {
              binary += String.fromCharCode(...bytes.subarray(i, i + 0x4000));
            }
            // Compute whole-frame linear stats
            let minY = Infinity, maxY = 0, sumY = 0, nonFinite = 0;
            const n = cam.width * cam.height;
            for (let i = 0; i < px.length; i += 4) {
              const r = px[i], g = px[i + 1], b = px[i + 2];
              if (!Number.isFinite(r) || !Number.isFinite(g) || !Number.isFinite(b)) { nonFinite++; continue; }
              const y = r * 0.2126 + g * 0.7152 + b * 0.0722;
              if (y < minY) minY = y;
              if (y > maxY) maxY = y;
              sumY += y;
            }
            return {
              rawB64: btoa(binary),
              stats: {minY, maxY, meanY: sumY / n, nonFinite},
              renderInfo: {
                calls: renderer.info.render.calls,
                triangles: renderer.info.render.triangles,
                textures: renderer.info.memory.textures,
                geometries: renderer.info.memory.geometries,
              },
            };
          }, {cam, weather});

          await fs.writeFile(path.join(webglOut, `webgl-${tag}.rgba32f`), Buffer.from(cap.rawB64, 'base64'));
          report.f03WebglCaptures[tag] = {
            layout: layoutName,
            weather,
            pos: cam.pos,
            lookAt: cam.lookAt,
            stats: cap.stats,
            renderInfo: cap.renderInfo,
          };
          console.log('Captured F03 linear:', tag, 'meanY=', cap.stats.meanY.toFixed(4), 'maxY=', cap.stats.maxY.toFixed(3));

          // Save curated JPEGs matching spec (3-5 curated real JPEGs)
          if (tag === 'sales-overview-day') {
            await captureJpeg(page, 'grocery-sales-day.jpg');
            report.screenshots.push('grocery-sales-day.jpg');
          } else if (tag === 'sales-overview-night') {
            await captureJpeg(page, 'grocery-sales-night.jpg');
            report.screenshots.push('grocery-sales-night.jpg');
          } else if (tag === 'doorway-threshold-day') {
            await captureJpeg(page, 'grocery-doorway-materials.jpg');
            report.screenshots.push('grocery-doorway-materials.jpg');
          } else if (tag === 'storage-interior-night') {
            await captureJpeg(page, 'grocery-storage-night.jpg');
            report.screenshots.push('grocery-storage-night.jpg');
          }
        }
      }

      // =======================================================================
      // F04: Spatial Isolation (interior doorway trace + open vs closed probes)
      // =======================================================================
      if (layoutName === 'default' || layoutName === 'closed') {
        const f04Data = await page.evaluate(async ({traceSpec}) => {
          const T = await import('three');
          const {captureLinear} = await import('/engine/linear-capture.js');
          const {world, scene, renderer, camera, region, reflections, material, setWeather, draw} = window.te01;
          setWeather('day');
          const zoneCount = region.zoneCount;
          const reflZoneCount = reflections.zoneCount;
          const joinOpen = region.uniforms.teJoinFade?.value ?? 0;

          // Sample diffuse field in sales-room (Zone 0) vs storage-room (Zone 1)
          const salesDiffDay = region.sample(world.point([-1.2, 1.2, 0.2]), new T.Vector3(0, 1, 0)).toArray();
          const storageDiffDay = region.sample(world.point([2.4, 1.2, 0.2]), new T.Vector3(0, 1, 0)).toArray();
          const salesDiffFix = region.sample(world.point([-1.2, 1.2, 0.2]), new T.Vector3(0, 1, 0), 'fixtures').toArray();
          const storageDiffFix = region.sample(world.point([2.4, 1.2, 0.2]), new T.Vector3(0, 1, 0), 'fixtures').toArray();

          // Sample raw reflection probes for Zone 0 vs Zone 1 looking along -Z and +X
          const z0ReflPosX = reflections.sampleRaw(new T.Vector3(1, 0, 0), 0);
          const z1ReflPosX = reflections.sampleRaw(new T.Vector3(1, 0, 0), 1);
          const z0ReflNegZ = reflections.sampleRaw(new T.Vector3(0, 0, -1), 0);
          const z1ReflNegZ = reflections.sampleRaw(new T.Vector3(0, 0, -1), 1);

          // 13-point doorway trace from Sales Room (x=0.55) through doorway (x=1.2, z=-1.2) to Storage (x=1.85)
          const [sx, sy, sz] = traceSpec.start;
          const [ex, ey, ez] = traceSpec.end;
          const nVec = new T.Vector3(...traceSpec.normal);
          const fieldTrace = [];
          for (let i = 0; i < traceSpec.steps; i++) {
            const t = i / (traceSpec.steps - 1);
            const p = [sx + (ex - sx) * t, sy + (ey - sy) * t, sz + (ez - sz) * t];
            const rgb = region.sample(world.point(p), nVec).toArray();
            const y = rgb[0] * 0.2126 + rgb[1] * 0.7152 + rgb[2] * 0.0722;
            fieldTrace.push({step: i, x: Number(p[0].toFixed(3)), rgb, y});
          }

          // Mirror sphere diagnostic trace in indirect mode (temporary diagnostic layer only, immediately removed)
          const mat = new T.MeshPhysicalMaterial({color: '#dcdcdc', metalness: 0.95, roughness: 0.10});
          const sphere = new T.Mesh(new T.SphereGeometry(0.11, 32, 24), mat);
          material.bind(sphere, {materialClass: 'opaque'});
          mat.dispose();
          world.group.add(sphere);
          material.inspect('indirect');
          const mirrorTrace = [];
          for (let i = 0; i < traceSpec.steps; i++) {
            const t = i / (traceSpec.steps - 1);
            const x = sx + (ex - sx) * t;
            sphere.position.set(x, sy, sz);
            sphere.updateMatrixWorld(true);
            camera.position.copy(world.point([x - 0.85, sy + 0.04, sz]));
            camera.lookAt(world.point([x, sy, sz]));
            camera.updateMatrixWorld(true);
            draw();
            const px = captureLinear(renderer, scene, camera, 320, 180);
            let ySum = 0, cnt = 0;
            for (let py = 76; py < 104; py++) for (let ix = 146; ix < 174; ix++) {
              const idx = (py * 320 + ix) * 4;
              ySum += px[idx] * 0.2126 + px[idx + 1] * 0.7152 + px[idx + 2] * 0.0722;
              cnt++;
            }
            mirrorTrace.push({step: i, x: Number(x.toFixed(3)), indirectMirrorY: ySum / cnt});
          }
          material.inspect('beauty');
          world.group.remove(sphere);
          sphere.geometry.dispose();
          sphere.material.dispose();

          // Night bounce isolation measurement in storage room
          setWeather('night');
          const storageNightDiff = region.sample(world.point([2.4, 1.2, 0.2]), new T.Vector3(0, 1, 0)).toArray();
          const salesNightDiff = region.sample(world.point([-1.2, 1.2, 0.2]), new T.Vector3(0, 1, 0)).toArray();

          return {
            zoneCount, reflZoneCount, joinOpen,
            salesDiffDay, storageDiffDay, salesDiffFix, storageDiffFix,
            salesNightDiff, storageNightDiff,
            z0ReflPosX, z1ReflPosX, z0ReflNegZ, z1ReflNegZ,
            fieldTrace, mirrorTrace,
          };
        }, {traceSpec: prereg.f04DoorwayTrace});

        if (!report.f04SpatialIsolation) report.f04SpatialIsolation = {};
        report.f04SpatialIsolation[layoutName] = f04Data;
      }

      // =======================================================================
      // F05: Moving same prop (test-chair + test-plant) across 4 stations with ZERO material edits
      // =======================================================================
      if (layoutName === 'default') {
        const f05Data = await page.evaluate(async () => {
          const {captureLinear} = await import('/engine/linear-capture.js');
          const {world, scene, renderer, camera, material, setWeather, moveProp, PROP_STATIONS, draw} = window.te01;
          setWeather('day');

          const measureCenter = (w, h) => {
            draw();
            const px = captureLinear(renderer, scene, camera, w, h);
            let r = 0, g = 0, b = 0, n = 0;
            const x0 = Math.floor(w * 0.44), x1 = Math.floor(w * 0.56);
            const y0 = Math.floor(h * 0.44), y1 = Math.floor(h * 0.56);
            for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) {
              const i = (y * w + x) * 4;
              r += px[i]; g += px[i + 1]; b += px[i + 2]; n++;
            }
            r /= n; g /= n; b /= n;
            return {rgb: [r, g, b], y: r * 0.2126 + g * 0.7152 + b * 0.0722};
          };

          const chair = world.group.getObjectByName('test-chair');
          const matUuidsBefore = [];
          chair.traverse(m => { if (m.isMesh && m.material) matUuidsBefore.push(m.material.uuid); });

          const stationResults = [];
          for (let i = 0; i < PROP_STATIONS.length; i++) {
            const st = moveProp(i);
            const target = [st.at[0], st.at[1] + 0.48, st.at[2]];
            // Camera at fixed local offset relative to the chair (+1.15 Z, +0.95 Y, +0.35 X)
            camera.position.copy(world.point([st.at[0] + 0.35, st.at[1] + 0.95, st.at[2] + 1.25]));
            camera.lookAt(world.point(target));
            camera.updateMatrixWorld(true);
            renderer.shadowMap.needsUpdate = true;

            const components = {};
            for (const mode of ['beauty', 'direct', 'indirect', 'diffuse-only', 'no-local-refl', 'no-shadow']) {
              material.inspect(mode);
              renderer.shadowMap.enabled = mode !== 'no-shadow';
              renderer.shadowMap.needsUpdate = true;
              components[mode] = measureCenter(320, 180);
            }
            material.inspect('beauty');
            renderer.shadowMap.enabled = true;

            // Night beauty at same station
            setWeather('night');
            const nightBeauty = measureCenter(320, 180);
            setWeather('day');

            stationResults.push({
              station: st.id,
              at: st.at,
              day: components,
              nightBeauty,
            });
          }

          const matUuidsAfter = [];
          chair.traverse(m => { if (m.isMesh && m.material) matUuidsAfter.push(m.material.uuid); });

          // Also restore station 0
          moveProp(0);
          return {
            zeroMaterialEdits: JSON.stringify(matUuidsBefore) === JSON.stringify(matUuidsAfter),
            materialCountOnChair: matUuidsBefore.length,
            stations: stationResults,
          };
        });
        report.f05MovingPropAndMaterials = f05Data;
        assert.equal(f05Data.zeroMaterialEdits, true);
      }

      assert.deepEqual(errors, []);
      await page.close();
    }

    // =========================================================================
    // F06: Multi-building coexistence (grocery-main + cafe-duplex + lab-studio)
    // =========================================================================
    {
      const {page, errors} = await openR13(chrome, 'mode=coexist&weather=night&maxActive=3');
      // Capture curated overview JPEG in day weather first
      await page.evaluate(() => {
        const {camera, setWeather, draw} = window.te01;
        setWeather('day');
        camera.position.set(0.5, 2.5, 16.5);
        camera.lookAt(0.0, 1.35, 0.0);
        camera.updateMatrixWorld(true);
        draw();
      });
      await captureJpeg(page, 'r13-coexist-town.jpg');
      report.screenshots.push('r13-coexist-town.jpg');

      const f06Data = await page.evaluate(async () => {
        const T = await import('three');
        const {captureLinear} = await import('/engine/linear-capture.js');
        const {scene, renderer, camera, town, shadowSystem, setWeather, draw} = window.te01;
        setWeather('night');

        const measureIndoor = (buildingId, localPos, camOffset) => {
          const b = town.get(buildingId);
          camera.position.copy(b.space.point([localPos[0] + camOffset[0], localPos[1] + camOffset[1], localPos[2] + camOffset[2]]));
          camera.lookAt(b.space.point(localPos));
          camera.updateMatrixWorld(true);
          renderer.shadowMap.needsUpdate = true;
          draw();
          draw();
          const px = captureLinear(renderer, scene, camera, 320, 180);
          let ySum = 0, n = 0;
          for (let y = 72; y < 108; y++) for (let x = 140; x < 180; x++) {
            const i = (y * 320 + x) * 4;
            ySum += px[i] * 0.2126 + px[i + 1] * 0.7152 + px[i + 2] * 0.0722;
            n++;
          }
          return ySum / n;
        };

        // 1) Independent fixture control: toggle grocery-main OFF while cafe-duplex & lab-studio stay ON
        const groceryOnY = measureIndoor('grocery-main', [-0.45, 1.10, -1.60], [-1.35, 0.45, 2.35]);
        const cafeBeforeY = measureIndoor('cafe-duplex', [1.10, 1.05, -1.10], [0.0, 0.45, 2.10]);
        const labBeforeY = measureIndoor('lab-studio', [0.20, 1.05, -1.20], [0.0, 0.45, 2.10]);

        town.setBuildingFixtures('grocery-main', false);
        const groceryOffY = measureIndoor('grocery-main', [-0.45, 1.10, -1.60], [-1.35, 0.45, 2.35]);
        const cafeAfterY = measureIndoor('cafe-duplex', [1.10, 1.05, -1.10], [0.0, 0.45, 2.10]);
        const labAfterY = measureIndoor('lab-studio', [0.20, 1.05, -1.20], [0.0, 0.45, 2.10]);
        const groceryTeFixOff = town.get('grocery-main').region.uniforms.teFixture.value;
        const cafeTeFixOn = town.get('cafe-duplex').region.uniforms.teFixture.value;
        const labTeFixOn = town.get('lab-studio').region.uniforms.teFixture.value;
        town.setBuildingFixtures('grocery-main', true);

        // Shadow budget check with 3 buildings (3 + 2 + 1 = 6 spot candidates -> capped at 4)
        camera.position.set(-4.0, 2.4, 12.0);
        camera.lookAt(-2.0, 1.2, 0.0);
        camera.updateMatrixWorld(true);
        draw();
        const shadowStats = JSON.parse(JSON.stringify(shadowSystem.stats));

        // 2) Eviction & restore continuity check on grocery-main (window glass + indoor + exposure + textures)
        const measureGroceryWindowAndInterior = () => {
          const b = town.get('grocery-main');
          const glassY = measureIndoor('grocery-main', [0.0, 1.45, 2.40], [-0.4, 0.05, 2.6]);
          const interiorY = measureIndoor('grocery-main', [-0.45, 1.10, -1.60], [-1.35, 0.45, 2.35]);
          return {
            glassY,
            interiorY,
            isHydrated: b.isHydrated,
            fixtureLevel: b.fixtureGroup.level(),
            exposure: renderer.toneMappingExposure,
            gpuVramBytes: b.gpuVramBytes,
            textures: renderer.info.memory.textures,
          };
        };

        const beforeEvict = measureGroceryWindowAndInterior();
        const statsBefore = town.stats();

        // Lower budget maxActiveBuildings 3 -> 2 and look at lab-studio so distant grocery-main is evicted
        town.cache.setBudget({maxActiveBuildings: 2});
        camera.position.set(11.5, 1.6, 5.5);
        camera.lookAt(11.5, 1.3, 0.5);
        camera.updateMatrixWorld(true);
        draw();
        const groceryHydratedWhileEvicted = town.get('grocery-main').isHydrated;
        const groceryFixtureWhileEvicted = town.get('grocery-main').fixtureGroup.level();
        const groceryVramWhileEvicted = town.get('grocery-main').gpuVramBytes;
        const statsWhileEvicted = town.stats();
        const texturesWhileEvicted = renderer.info.memory.textures;

        // Restore budget to 3 and return to grocery-main
        town.cache.setBudget({maxActiveBuildings: 3});
        const afterRestore = measureGroceryWindowAndInterior();
        const statsAfterRestore = town.stats();

        return {
          buildingCount: town.buildings.length,
          buildingIds: town.buildings.map(b => b.id),
          independentFixtures: {
            groceryOnY, groceryOffY,
            cafeBeforeY, cafeAfterY, cafeBleedAbs: Math.abs(cafeAfterY - cafeBeforeY),
            labBeforeY, labAfterY, labBleedAbs: Math.abs(labAfterY - labBeforeY),
            groceryTeFixOff, cafeTeFixOn, labTeFixOn,
          },
          shadowStats,
          evictionRestore: {
            beforeEvict, statsBefore,
            evicted: {
              groceryHydratedWhileEvicted,
              groceryFixtureWhileEvicted,
              groceryVramWhileEvicted,
              texturesWhileEvicted,
              statsWhileEvicted,
            },
            afterRestore, statsAfterRestore,
            glassContinuityDelta: Math.abs(afterRestore.glassY - beforeEvict.glassY),
            interiorContinuityDelta: Math.abs(afterRestore.interiorY - beforeEvict.interiorY),
            exposureContinuityDelta: Math.abs(afterRestore.exposure - beforeEvict.exposure),
            textureLeakDelta: afterRestore.textures - beforeEvict.textures,
          },
        };
      });

      report.f06Coexistence = f06Data;
      assert.deepEqual(errors, []);
      await page.close();
    }

    await fs.writeFile(path.join(webglOut, 'r13-verify-webgl.json'), JSON.stringify(report, null, 2) + '\n');
    console.log('R13 WebGL verification complete ->', path.join(webglOut, 'r13-verify-webgl.json'));
  } finally {
    await chrome.close();
  }
})().catch(err => {
  console.error(err);
  process.exitCode = 1;
});
