const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const browser = require('./browser.cjs');

const base = process.argv[2] ?? 'http://127.0.0.1:4211';
const output = process.argv[3] ?? '/tmp/te03-n03-verify';

async function openWorld(chrome, world, layout = null, weather = 'day') {
  const page = await chrome.newPage({viewport: {width: 1280, height: 720}, deviceScaleFactor: 1});
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
  const url = `${base}/te01.html?inspect=1&world=${world}${layout ? '&layout=' + layout : ''}&weather=${weather}`;
  await page.goto(url);
  await page.waitForFunction(() => window.te01 || document.body.hasAttribute('data-failed'), null, {timeout: 90000});
  assert(await page.evaluate(() => !!window.te01), errors.join('\n'));
  return {page, errors};
}

async function captureLinearPatch(page, width, height, regions) {
  return page.evaluate(async ({width, height, regions}) => {
    const {captureLinear} = await import('/engine/linear-capture.js');
    const {renderer, scene, camera, contact, shadowSystem, effects} = window.te01;
    effects.update(camera);
    contact.update();
    shadowSystem.sync(scene);
    const prevW = renderer.domElement.width;
    const prevH = renderer.domElement.height;
    const prevPR = renderer.getPixelRatio();
    renderer.setPixelRatio(1);
    renderer.setSize(width, height, false);
    camera.aspect = width / height;
    camera.updateProjectionMatrix();
    const pixels = captureLinear(renderer, scene, camera, width, height);
    renderer.setPixelRatio(prevPR);
    renderer.setSize(prevW / prevPR, prevH / prevPR, false);
    camera.aspect = prevW / prevH;
    camera.updateProjectionMatrix();
    const out = {};
    for (const [name, [x0, y0, x1, y1]] of Object.entries(regions)) {
      const ix0 = Math.max(0, Math.floor(x0 * width));
      const ix1 = Math.min(width, Math.ceil(x1 * width));
      const iy0 = Math.max(0, Math.floor(y0 * height));
      const iy1 = Math.min(height, Math.ceil(y1 * height));
      let r = 0, g = 0, b = 0, ySum = 0, ySq = 0, n = 0;
      for (let y = iy0; y < iy1; y++) {
        for (let x = ix0; x < ix1; x++) {
          const i = (y * width + x) * 4;
          const pr = pixels[i], pg = pixels[i + 1], pb = pixels[i + 2];
          const l = pr * 0.2126 + pg * 0.7152 + pb * 0.0722;
          r += pr; g += pg; b += pb; ySum += l; ySq += l * l; n++;
        }
      }
      const meanY = ySum / Math.max(1, n);
      const variance = Math.max(0, ySq / Math.max(1, n) - meanY * meanY);
      out[name] = {
        rgb: [r / Math.max(1, n), g / Math.max(1, n), b / Math.max(1, n)],
        Y: meanY,
        stdY: Math.sqrt(variance),
        pixels: n,
      };
    }
    return out;
  }, {width, height, regions});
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
    // 1. LAB: Material & Roughness Rack + Indoor Ceiling Leak + Portal Continuity
    //    + Rotated Reflector + Diagnostic Decoupling
    // =========================================================================
    {
      const {page, errors} = await openWorld(chrome, 'lab', null, 'day');

      // Mount a public-material diagnostic rack (uses material.bind ONLY — zero custom shaders!)
      await page.evaluate(async () => {
        const T = await import('three');
        const {world, material} = window.te01;
        const rack = new T.Group();
        rack.name = 'N03_MaterialRack';
        const specs = [
          {id: 'mirror-metal', x: -0.75, mat: {color: '#dcdcdc', metalness: 0.95, roughness: 0.08}, kind: 'opaque'},
          {id: 'satin-metal', x: -0.45, mat: {color: '#c9b38c', metalness: 0.90, roughness: 0.35}, kind: 'opaque'},
          {id: 'rough-metal', x: -0.15, mat: {color: '#c8c8c8', metalness: 0.90, roughness: 0.70}, kind: 'opaque'},
          {id: 'glazed-ceramic', x: 0.15, mat: {color: '#224152', metalness: 0.0, roughness: 0.12}, kind: 'opaque'},
          {id: 'lacquered-wood', x: 0.45, mat: {color: '#5a3620', metalness: 0.0, roughness: 0.25, clearcoat: 0.85, clearcoatRoughness: 0.10}, kind: 'opaque'},
          {id: 'glass-sphere', x: 0.75, mat: {color: '#c6deda', metalness: 0.0, roughness: 0.08, transmission: 0.96, ior: 1.47, thickness: 0.04}, kind: 'glass'},
        ];
        const geo = new T.SphereGeometry(0.11, 36, 24);
        for (const s of specs) {
          const m = new T.MeshPhysicalMaterial(s.mat);
          const mesh = new T.Mesh(geo, m);
          mesh.name = s.id;
          mesh.position.set(s.x, 1.15, 0);
          material.bind(mesh, {materialClass: s.kind});
          m.dispose();
          rack.add(mesh);
        }
        rack.position.set(0.0, 0.0, -0.35);
        world.group.add(rack);
        window.__n03Rack = rack;
      });

      const aimRack = async (rackPos, camOffset) => {
        return page.evaluate(({rackPos, camOffset}) => {
          const {world, camera, draw, renderer} = window.te01;
          const rack = window.__n03Rack;
          rack.position.fromArray(rackPos);
          rack.updateMatrixWorld(true);
          const target = world.point([rackPos[0], 1.15, rackPos[2]]);
          camera.position.copy(world.point([rackPos[0] + camOffset[0], 1.15 + camOffset[1], rackPos[2] + camOffset[2]]));
          camera.lookAt(target);
          camera.updateMatrixWorld(true);
          renderer.shadowMap.needsUpdate = true;
          draw();
          const proj = {};
          for (const child of rack.children) {
            const c = child.getWorldPosition(child.position.clone()).project(camera);
            const u = (c.x + 1) * 0.5, v = (1 - c.y) * 0.5;
            proj[child.name] = [u - 0.025, v - 0.045, u + 0.025, v + 0.045];
            if (child.name === 'mirror-metal') {
              proj['mirror-top'] = [u - 0.018, v - 0.042, u + 0.018, v - 0.010];
            }
          }
          return proj;
        }, {rackPos, camOffset});
      };

      // Test 1A: Indoor Day — beauty vs no-local-refl (No outdoor sky leak through ceiling!)
      const projIndoor = await aimRack([0.0, 0.0, -0.35], [0.0, 0.12, 1.65]);
      await shot(page, 'n03-lab-rack-indoor-day');
      const indoorDayBeauty = await captureLinearPatch(page, 640, 360, projIndoor);

      await page.locator('#view').selectOption('no-local-refl');
      await shot(page, 'n03-lab-rack-indoor-day-no-local-refl');
      const indoorDayNoRefl = await captureLinearPatch(page, 640, 360, projIndoor);
      await page.locator('#view').selectOption('beauty');

      // Test 1B: Indoor Night — fixtures ON vs OFF
      await page.evaluate(() => window.te01.setWeather('night'));
      await shot(page, 'n03-lab-rack-indoor-night-on');
      const indoorNightOn = await captureLinearPatch(page, 640, 360, projIndoor);
      const reflTimingsNightOn = await page.evaluate(() => ({
        composeMs: window.te01.reflections.lastComposeMs,
        pmremMs: window.te01.reflections.lastPmremMs,
        bytes: window.te01.reflections.bytes,
        vramBytes: window.te01.reflections.vramBytes,
        pmremResolution: window.te01.reflections.pmremResolution,
      }));

      await page.evaluate(() => window.te01.toggleFixtures());
      await shot(page, 'n03-lab-rack-indoor-night-off');
      const indoorNightOff = await captureLinearPatch(page, 640, 360, projIndoor);
      await page.evaluate(() => window.te01.toggleFixtures());

      // Test 1C: Outdoor Day — same rack moved outside onto terrace
      await page.evaluate(() => window.te01.setWeather('day'));
      const projOutdoor = await aimRack([0.0, 0.0, 4.35], [0.0, 0.12, 1.65]);
      await shot(page, 'n03-lab-rack-outdoor-day');
      const outdoorDay = await captureLinearPatch(page, 640, 360, projOutdoor);

      // Test 1D: Doorway Portal Continuity — move centered 3-sphere cluster (fits cleanly inside 1.24 m doorway) across z = 1.4 -> 4.2 at x = -1.2
      await page.evaluate(() => {
        const rack = window.__n03Rack;
        for (const c of rack.children) {
          if (c.name === 'mirror-metal') { c.visible = true; c.position.x = -0.24; }
          else if (c.name === 'glazed-ceramic') { c.visible = true; c.position.x = 0.0; }
          else if (c.name === 'glass-sphere') { c.visible = true; c.position.x = 0.24; }
          else c.visible = false;
        }
      });
      const portalZ = [1.4, 1.9, 2.2, 2.4, 2.6, 3.0, 4.2];
      const portalTrace = [];
      for (const z of portalZ) {
        const proj = await aimRack([-1.2, 0.0, z], [0.0, 0.10, 1.45]);
        const vals = await captureLinearPatch(page, 480, 270, {
          'mirror-metal': proj['mirror-metal'],
          'glazed-ceramic': proj['glazed-ceramic'],
          'glass-sphere': proj['glass-sphere'],
        });
        if (z === 2.4) await shot(page, 'n03-lab-rack-doorway-day');
        portalTrace.push({
          z,
          mirrorY: vals['mirror-metal'].Y,
          ceramicY: vals['glazed-ceramic'].Y,
          glassY: vals['glass-sphere'].Y,
        });
      }

      // Test 1D-ii: Indirect-only portal continuity across z = 1.8 -> 4.2 (isolates local->outdoor IBL blend from direct sun shadow edge)
      await page.locator('#view').selectOption('indirect');
      const indirectPortalTrace = [];
      for (const z of [1.8, 2.0, 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.8, 3.2, 4.2]) {
        const proj = await aimRack([-1.2, 0.0, z], [0.0, 0.10, 1.45]);
        const vals = await captureLinearPatch(page, 480, 270, {
          'mirror-metal': proj['mirror-metal'],
          'glazed-ceramic': proj['glazed-ceramic'],
        });
        indirectPortalTrace.push({
          z,
          mirrorY: vals['mirror-metal'].Y,
          ceramicY: vals['glazed-ceramic'].Y,
        });
      }
      await page.locator('#view').selectOption('beauty');
      const maxIndirectStep = Math.max(...indirectPortalTrace.slice(1).map((r, i) => Math.abs(r.mirrorY - indirectPortalTrace[i].mirrorY)));
      assert(maxIndirectStep < 0.035, `Expected smooth indirect portal transition (maxStep < 0.035), got ${maxIndirectStep}`);

      // Test 1E: Rotating flat specular reflector inside Lab (facing north window vs facing solid south-west wall)
      const rotationTrace = await page.evaluate(async () => {
        const T = await import('three');
        const {world, material, camera, draw} = window.te01;
        window.__n03Rack.visible = false;
        const panelMat = new T.MeshPhysicalMaterial({color: '#e0e0e0', metalness: 0.98, roughness: 0.08, side: T.DoubleSide});
        const panel = new T.Mesh(new T.BoxGeometry(0.65, 0.65, 0.03), panelMat);
        panel.position.set(1.1, 1.35, -0.5);
        material.bind(panel, {materialClass: 'opaque'});
        panelMat.dispose();
        world.group.add(panel);
        const {captureLinear} = await import('/engine/linear-capture.js');
        const samples = [];
        // Orient panel at yaw = 0 (facing +Z / south window), pi/2 (facing +X / east window), pi (facing -Z / north window), -pi/2 (facing -X / solid west wall)
        const dirs = [
          {label: 'face_north_window', yaw: Math.PI, cam: [1.1, 1.35, -1.65]},
          {label: 'face_west_solid_wall', yaw: -Math.PI / 2, cam: [-0.05, 1.35, -0.5]},
          {label: 'face_east_window', yaw: Math.PI / 2, cam: [2.15, 1.35, -0.5]},
        ];
        for (const d of dirs) {
          panel.rotation.y = d.yaw;
          panel.updateMatrixWorld(true);
          camera.position.copy(world.point(d.cam));
          camera.lookAt(world.point([1.1, 1.35, -0.5]));
          camera.updateMatrixWorld(true);
          draw();
          const prevW = window.te01.renderer.domElement.width;
          const prevH = window.te01.renderer.domElement.height;
          const prevPR = window.te01.renderer.getPixelRatio();
          window.te01.renderer.setPixelRatio(1);
          window.te01.renderer.setSize(320, 180, false);
          camera.aspect = 320 / 180;
          camera.updateProjectionMatrix();
          const px = captureLinear(window.te01.renderer, window.te01.scene, camera, 320, 180);
          window.te01.renderer.setPixelRatio(prevPR);
          window.te01.renderer.setSize(prevW / prevPR, prevH / prevPR, false);
          camera.aspect = prevW / prevH;
          camera.updateProjectionMatrix();
          let ySum = 0, n = 0;
          for (let y = 75; y < 105; y++) for (let x = 140; x < 180; x++) {
            const i = (y * 320 + x) * 4;
            ySum += px[i] * 0.2126 + px[i + 1] * 0.7152 + px[i + 2] * 0.0722;
            n++;
          }
          samples.push({label: d.label, yawRad: d.yaw, centerY: ySum / n});
        }
        world.group.remove(panel);
        window.__n03Rack.visible = true;
        return samples;
      });

      // Test 1F: Diagnostic Decoupling (N02 Backlog #3: no-probe must NOT disable exterior sky occlusion!)
      const diagDecoupling = await page.evaluate(async () => {
        const {world, camera, material, region, reflections} = window.te01;
        window.__n03Rack.visible = false;
        // Aim at shaded porch paving under canopy (outside room, teRegionW == 0, teSkyVisibility < 1)
        camera.position.copy(world.point([-1.2, 1.6, 4.4]));
        camera.lookAt(world.point([-1.2, 0.0, 3.1]));
        camera.updateMatrixWorld(true);
        const {captureLinear} = await import('/engine/linear-capture.js');
        const measureMode = mode => {
          material.inspect(mode);
          window.te01.draw();
          const prevW = window.te01.renderer.domElement.width;
          const prevH = window.te01.renderer.domElement.height;
          const prevPR = window.te01.renderer.getPixelRatio();
          window.te01.renderer.setPixelRatio(1);
          window.te01.renderer.setSize(320, 180, false);
          camera.aspect = 320 / 180;
          camera.updateProjectionMatrix();
          const px = captureLinear(window.te01.renderer, window.te01.scene, camera, 320, 180);
          window.te01.renderer.setPixelRatio(prevPR);
          window.te01.renderer.setSize(prevW / prevPR, prevH / prevPR, false);
          camera.aspect = prevW / prevH;
          camera.updateProjectionMatrix();
          let ySum = 0, n = 0;
          for (let y = 80; y < 120; y++) for (let x = 130; x < 190; x++) {
            const i = (y * 320 + x) * 4;
            ySum += px[i] * 0.2126 + px[i + 1] * 0.7152 + px[i + 2] * 0.0722;
            n++;
          }
          return {
            Y: ySum / n,
            teProbeOn: region.uniforms.teProbeOn.value,
            teReflOn: reflections.uniforms.teReflOn.value,
          };
        };
        const beauty = measureMode('beauty');
        const noProbe = measureMode('no-probe');
        const noSkyOcc = measureMode('no-sky-occ');
        const noLocalRefl = measureMode('no-local-refl');
        material.inspect('beauty');
        return {beauty, noProbe, noSkyOcc, noLocalRefl};
      });

      report.lab = {
        indoorDayBeauty,
        indoorDayNoRefl,
        indoorNightOn,
        indoorNightOff,
        outdoorDay,
        portalTrace,
        indirectPortalTrace,
        maxIndirectPortalStepY: maxIndirectStep,
        rotationTrace,
        diagDecoupling,
        reflectionStats: reflTimingsNightOn,
      };

      // Assertions
      assert.deepEqual(errors, []);
      // Ceiling leak eliminated: indoor mirror top hemisphere is substantially darker than leaked sky (no-local-refl)
      assert(indoorDayBeauty['mirror-top'].Y < indoorDayNoRefl['mirror-top'].Y * 0.5,
        `Expected indoor mirror top (${indoorDayBeauty['mirror-top'].Y}) < 0.5x sky-leaked (${indoorDayNoRefl['mirror-top'].Y})`);
      // Roughness progression: sharp mirror has higher spatial contrast (stdY) than rough metal
      assert(indoorDayBeauty['mirror-metal'].stdY > indoorDayBeauty['satin-metal'].stdY &&
             indoorDayBeauty['satin-metal'].stdY > indoorDayBeauty['rough-metal'].stdY,
        'Expected monotonic roughness contrast smoothing across 0.08 -> 0.35 -> 0.70');
      // Night lamp toggle updates reflections live
      assert(indoorNightOn['mirror-metal'].Y > indoorNightOff['mirror-metal'].Y * 50,
        'Expected night fixture toggle to dramatically change indoor reflections');
      // Diagnostic decoupling: no-probe keeps porch sky occlusion equal to beauty, while no-sky-occ brightens porch!
      assert(Math.abs(diagDecoupling.beauty.Y - diagDecoupling.noProbe.Y) < 0.002,
        `no-probe coupled with exterior sky occlusion: beauty=${diagDecoupling.beauty.Y} vs noProbe=${diagDecoupling.noProbe.Y}`);
      assert(diagDecoupling.noSkyOcc.Y > diagDecoupling.beauty.Y * 1.05,
        `no-sky-occ did not remove canopy sky occlusion: beauty=${diagDecoupling.beauty.Y} vs noSkyOcc=${diagDecoupling.noSkyOcc.Y}`);
      // Rotated panel: facing windows (north/east) must reflect clearly brighter than facing solid west wall
      const westY = rotationTrace.find(x => x.label === 'face_west_solid_wall').centerY;
      const northY = rotationTrace.find(x => x.label === 'face_north_window').centerY;
      const eastY = rotationTrace.find(x => x.label === 'face_east_window').centerY;
      assert(westY > 0 && northY > westY * 2.5 && eastY > westY * 2.5,
        `Expected window-facing reflections (north=${northY}, east=${eastY}) > 2.5x solid west wall (${westY})`);

      await page.close();
    }

    // =========================================================================
    // 2. LAB vs LAB-SEALED: Sealing North Window Removes Window Highlight in Reflection
    // =========================================================================
    {
      const compareSealed = async (layout) => {
        const {page, errors} = await openWorld(chrome, 'lab', layout, 'day');
        const res = await page.evaluate(async () => {
          const T = await import('three');
          const {world, material, camera, draw, reflections} = window.te01;
          const m = new T.MeshPhysicalMaterial({color: '#e0e0e0', metalness: 0.98, roughness: 0.08});
          const s = new T.Mesh(new T.SphereGeometry(0.18, 36, 24), m);
          s.position.set(1.0, 1.35, -0.8);
          material.bind(s, {materialClass: 'opaque'});
          m.dispose();
          world.group.add(s);
          // Camera positioned looking from north-window side back toward sphere so sphere reflects north window!
          // Actually: to see the north window (z=-2.4) reflected in the sphere at (1.0,1.35,-0.8), place camera at (1.0, 1.35, -1.7) looking toward +Z, or at (0.3,1.35,-1.5) looking at sphere!
          camera.position.copy(world.point([0.65, 1.35, -1.75]));
          camera.lookAt(world.point([1.0, 1.35, -0.8]));
          camera.updateMatrixWorld(true);
          draw();
          const probeNorth = reflections.sampleRaw(new T.Vector3(0.45, 0.0, -0.9));
          return {probeNorth};
        });
        const patch = await captureLinearPatch(page, 480, 270, {
          sphere: [0.43, 0.36, 0.57, 0.64],
          windowPatch: [0.45, 0.44, 0.51, 0.54],
        });
        await shot(page, layout ? 'n03-lab-sealed-mirror' : 'n03-lab-open-mirror');
        assert.deepEqual(errors, []);
        await page.close();
        return {probeNorth: res.probeNorth, sphere: patch.sphere, windowPatch: patch.windowPatch};
      };
      const openLab = await compareSealed(null);
      const sealedLab = await compareSealed('sealed-window');
      report.sealedWindow = {open: openLab, sealed: sealedLab};
      const openBR = openLab.windowPatch.rgb[2] / Math.max(openLab.windowPatch.rgb[0], 1e-5);
      const sealedBR = sealedLab.windowPatch.rgb[2] / Math.max(sealedLab.windowPatch.rgb[0], 1e-5);
      assert(openBR > sealedBR * 1.4,
        `Expected sealing north window to remove cool sky reflection in mirror: open B/R=${openBR.toFixed(3)} sealed B/R=${sealedBR.toFixed(3)}`);
    }

    // =========================================================================
    // 3. CAFE: Night Window Glass (Beauty vs no-local-refl vs L-off) + Exterior
    //    Side of Same Window Pane + Cafe vs Cafe-Rotated Reflection Rotation
    // =========================================================================
    {
      const {page, errors} = await openWorld(chrome, 'cafe', null, 'night');
      // Cafe night canonical view
      await page.evaluate(() => {
        const {world, camera, draw} = window.te01;
        camera.position.copy(world.point([2.43, 1.64, 0.89]));
        camera.lookAt(world.point([-0.96, 1.30, -1.72]));
        camera.updateMatrixWorld(true);
        draw();
      });
      const winRegions = {
        win_center: [0.58, 0.30, 0.64, 0.44],
        win_left: [0.44, 0.36, 0.48, 0.48],
        win_right: [0.89, 0.25, 0.96, 0.45],
      };
      await shot(page, 'n03-cafe-night-beauty');
      const nightBeauty = await captureLinearPatch(page, 640, 360, winRegions);

      await page.locator('#view').selectOption('no-local-refl');
      await shot(page, 'n03-cafe-night-no-local-refl');
      const nightNoRefl = await captureLinearPatch(page, 640, 360, winRegions);
      await page.locator('#view').selectOption('beauty');

      await page.evaluate(() => window.te01.toggleFixtures());
      await shot(page, 'n03-cafe-night-fixtures-off');
      const nightFixOff = await captureLinearPatch(page, 640, 360, winRegions);
      await page.evaluate(() => window.te01.toggleFixtures());

      // Same north window bay viewed from OUTSIDE in daylight (must reflect outdoor sky, NOT interior!)
      await page.evaluate(() => {
        const {world, camera, setWeather, draw} = window.te01;
        setWeather('day');
        camera.position.copy(world.point([1.8, 1.65, -4.6]));
        camera.lookAt(world.point([0.0, 1.55, -2.4]));
        camera.updateMatrixWorld(true);
        draw();
      });
      await shot(page, 'n03-cafe-window-exterior-day');
      const extDayBeauty = await captureLinearPatch(page, 640, 360, {ext_pane: [0.42, 0.36, 0.58, 0.58]});
      await page.locator('#view').selectOption('no-local-refl');
      const extDayNoRefl = await captureLinearPatch(page, 640, 360, {ext_pane: [0.42, 0.36, 0.58, 0.58]});
      await page.locator('#view').selectOption('beauty');

      assert.deepEqual(errors, []);
      await page.close();

      // Compare cafe vs cafe-rotated with identical local mirror sphere + camera
      const cafeMirror = async (layout) => {
        const {page: p2, errors: e2} = await openWorld(chrome, 'cafe', layout, 'day');
        await p2.evaluate(async () => {
          const T = await import('three');
          const {world, material, camera, draw} = window.te01;
          const m = new T.MeshPhysicalMaterial({color: '#e0e0e0', metalness: 0.96, roughness: 0.10});
          const s = new T.Mesh(new T.SphereGeometry(0.18, 36, 24), m);
          s.position.set(0.0, 1.35, -0.35);
          material.bind(s, {materialClass: 'opaque'});
          m.dispose();
          world.group.add(s);
          camera.position.copy(world.point([0.0, 1.35, 1.15]));
          camera.lookAt(world.point([0.0, 1.35, -0.35]));
          camera.updateMatrixWorld(true);
          draw();
        });
        const patch = await captureLinearPatch(p2, 480, 270, {
          sphere: [0.43, 0.35, 0.57, 0.65],
          leftHalf: [0.44, 0.42, 0.50, 0.58],
          rightHalf: [0.50, 0.42, 0.56, 0.58],
        });
        await shot(p2, layout ? 'n03-cafe-rotated-mirror' : 'n03-cafe-default-mirror');
        assert.deepEqual(e2, []);
        await p2.close();
        return patch;
      };
      const cafeDefaultMirror = await cafeMirror(null);
      const cafeRotatedMirror = await cafeMirror('rotated');

      report.cafe = {
        nightBeauty,
        nightNoRefl,
        nightFixOff,
        extDayBeauty,
        extDayNoRefl,
        cafeDefaultMirror,
        cafeRotatedMirror,
      };

      // Assertions
      // Night window local specular reflection adds a clear >35% Fresnel lift on top of 4% indoor diffuse + transmitted sky,
      // and drops >10x when interior fixtures toggle off (L) down to the ~0.00085 transmitted moonless sky floor.
      assert(nightBeauty.win_center.Y > nightNoRefl.win_center.Y * 1.35,
        `Night center window local specular lift too small: beauty=${nightBeauty.win_center.Y} vs noRefl=${nightNoRefl.win_center.Y}`);
      assert(nightBeauty.win_center.Y > nightFixOff.win_center.Y * 10.0,
        `Night window reflection did not clear on lamp toggle off: on=${nightBeauty.win_center.Y} vs off=${nightFixOff.win_center.Y}`);
      // Exterior window side reflects outdoor sky (unchanged by indoor local reflection toggle!)
      assert(Math.abs(extDayBeauty.ext_pane.Y - extDayNoRefl.ext_pane.Y) < 0.005,
        `Exterior window face leaked indoor reflection: beauty=${extDayBeauty.ext_pane.Y} vs noRefl=${extDayNoRefl.ext_pane.Y}`);
    }

    await fs.writeFile(path.join(output, 'n03-reflections.json'), JSON.stringify(report, null, 2) + '\n');
    console.log(JSON.stringify(report, null, 2));
  } finally {
    await chrome.close();
  }
})().catch(e => {
  console.error(e);
  process.exitCode = 1;
});
