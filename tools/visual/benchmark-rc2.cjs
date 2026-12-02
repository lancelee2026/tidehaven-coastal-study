const fs = require('node:fs/promises');
const {execFileSync} = require('node:child_process');
const launch = require('./browser.cjs');

const origin = process.argv[2] ?? 'http://127.0.0.1:4213';
const output = process.argv[3] ?? 'docs/engine/RC2-PERF-M4.json';
const soloSeconds = Number(process.env.RC2_SOLO_SECONDS ?? 60);
const soloRepeats = Number(process.env.RC2_SOLO_REPEATS ?? 3);
const coexistSeconds = Number(process.env.RC2_COEXIST_SECONDS ?? 30);

function readThermal() {
  try {
    const py = `
import ctypes, ctypes.util, subprocess, json
state_map = {0:'Nominal', 1:'Fair', 2:'Serious', 3:'Critical'}
state = -1
try:
    objc = ctypes.cdll.LoadLibrary(ctypes.util.find_library('objc'))
    ctypes.cdll.LoadLibrary('/System/Library/Frameworks/Foundation.framework/Foundation')
    objc.objc_getClass.restype = ctypes.c_void_p
    objc.sel_registerName.restype = ctypes.c_void_p
    objc.objc_msgSend.restype = ctypes.c_void_p
    objc.objc_msgSend.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
    cls = objc.objc_getClass(b'NSProcessInfo')
    proc = objc.objc_msgSend(cls, objc.sel_registerName(b'processInfo'))
    msg_int = ctypes.CFUNCTYPE(ctypes.c_long, ctypes.c_void_p, ctypes.c_void_p)(('objc_msgSend', objc))
    state = int(msg_int(proc, objc.sel_registerName(b'thermalState')))
except Exception:
    pass
pm = subprocess.run(['pmset', '-g', 'therm'], capture_output=True, text=True).stdout.strip()
print(json.dumps({'thermalStateCode': state, 'thermalState': state_map.get(state, 'Unknown'), 'pmsetTherm': pm}))
`;
    return JSON.parse(execFileSync('python3', ['-c', py], {encoding: 'utf8'}));
  } catch (e) {
    return {thermalStateCode: -1, thermalState: 'Unavailable', error: String(e)};
  }
}

async function measure(page, seconds) {
  return page.evaluate(async seconds => {
    const {renderer, scene, region, reflections, town, shadowSystem, env, luminaires} = window.te01;
    const gl = renderer.getContext(), name = gl.getExtension('WEBGL_debug_renderer_info');
    const timer = gl.getExtension('EXT_disjoint_timer_query_webgl2');
    const pct = (source, p) => source.length ? [...source].sort((a, b) => a - b)[Math.floor((source.length - 1) * p)] : null;
    const stats = samples => ({
      samples: samples.length,
      mean: samples.length ? samples.reduce((a, b) => a + b, 0) / samples.length : null,
      p50: pct(samples, .5),
      p95: pct(samples, .95),
      p99: pct(samples, .99),
      max: samples.length ? Math.max(...samples) : null,
    });
    const raf = [], submit = [], gpu = [], pending = [];
    const next = () => new Promise(requestAnimationFrame);
    const warm = performance.now();
    while ((performance.now() - warm) < 3000) await next();
    const original = renderer.render;
    let submitted = 0, counted = 0, busy = false, disjoint = 0, calls = 0, triangles = 0, textures = 0, geometries = 0;
    renderer.render = function(active, camera) {
      if (active !== scene || busy) return original.call(this, active, camera);
      busy = true;
      const q = timer && counted % 10 === 0 && pending.length < 8 ? gl.createQuery() : null;
      counted++;
      if (q) gl.beginQuery(timer.TIME_ELAPSED_EXT, q);
      const start = performance.now();
      try { return original.call(this, active, camera); }
      finally {
        submit.push(performance.now() - start);
        if (q) { gl.endQuery(timer.TIME_ELAPSED_EXT); pending.push(q); submitted++; }
        calls = renderer.info.render.calls;
        triangles = renderer.info.render.triangles;
        textures = Math.max(textures, renderer.info.memory.textures);
        geometries = Math.max(geometries, renderer.info.memory.geometries);
        busy = false;
      }
    };
    let previous = await next();
    const began = previous;
    try {
      while (previous - began < seconds * 1000) {
        const current = await next();
        raf.push(current - previous);
        previous = current;
        if (!timer) continue;
        if (gl.getParameter(timer.GPU_DISJOINT_EXT)) {
          disjoint++;
          while (pending.length) gl.deleteQuery(pending.pop());
          continue;
        }
        while (pending.length && gl.getQueryParameter(pending[0], gl.QUERY_RESULT_AVAILABLE)) {
          const query = pending.shift();
          gpu.push(gl.getQueryParameter(query, gl.QUERY_RESULT) / 1e6);
          gl.deleteQuery(query);
        }
      }
    } finally {
      renderer.render = original;
      while (pending.length) gl.deleteQuery(pending.pop());
    }
    const elapsedMs = previous - began;
    return {
      elapsedMs,
      actualMeanFps: raf.length / (elapsedMs / 1000),
      rafMs: stats(raf),
      renderSubmitMs: stats(submit),
      gpuMs: timer ? stats(gpu) : null,
      gpuQueries: submitted,
      disjoint,
      renderer: name ? gl.getParameter(name.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER),
      weather: env.state.id,
      dynamicLuminaireCount: luminaires ? luminaires.items.length : 0,
      calls,
      triangles,
      peakTextureCount: textures,
      peakGeometryCount: geometries,
      probeBytes: town ? town.stats().gpuVramBytes : (region.bytes ?? 0),
      reflectionVramBytes: reflections?.gpuVramBytes ?? 0,
      shadowStats: shadowSystem ? shadowSystem.stats : null,
      resolution: [renderer.domElement.width, renderer.domElement.height],
      dpr: devicePixelRatio,
    };
  }, seconds);
}

(async () => {
  const results = {
    browserTarget: {width: 1280, height: 720, dpr: 1, shadowQuality: 'medium'},
    isolation: 'solo headless Chrome run, zero concurrent Blender or WebGL tasks',
    thermalStart: readThermal(),
    soloRuns: [],
    coexistRuns: [],
  };

  const planSolo = [
    {label: 'rc2-cafe-dyn-night', query: 'world=cafe&weather=night&luminaires=sample', pos: [-0.2, 1.52, 2.05], lookAt: [0.9, 1.05, -1.35], weather: 'night', seconds: soloSeconds, repeats: soloRepeats},
    {label: 'rc2-cafe-day', query: 'world=cafe&weather=day&luminaires=sample', pos: [1.8, 1.55, 1.5], lookAt: [-2.2, 1.35, -1.2], weather: 'day', seconds: soloSeconds, repeats: 1},
    {label: 'rc2-grocery-dyn-night', query: 'world=grocery&weather=night&luminaires=sample', pos: [-2.85, 1.56, 1.85], lookAt: [0.35, 1.05, -1.35], weather: 'night', seconds: soloSeconds, repeats: 1},
  ];
  const planCoexist = [
    {label: 'rc2-coexist-3bld-dyn-day', query: 'world=coexist&weather=day&maxActive=3', pos: [0.5, 2.5, 16.5], lookAt: [0.0, 1.35, 0.0], weather: 'day', seconds: coexistSeconds},
    {label: 'rc2-coexist-3bld-dyn-night', query: 'world=coexist&weather=night&maxActive=3', pos: [0.5, 2.5, 16.5], lookAt: [0.0, 1.35, 0.0], weather: 'night', seconds: coexistSeconds},
  ];

  const browser = await launch();
  try {
    for (const cfg of planSolo) {
      for (let r = 0; r < cfg.repeats; r++) {
        const thermalBefore = readThermal();
        const page = await browser.newPage({viewport: {width: 1280, height: 720}, deviceScaleFactor: 1});
        await page.goto(`${origin}/te01.html?inspect=1&${cfg.query}`);
        await page.waitForFunction(() => window.te01, null, {timeout: 90000});
        await page.evaluate(({pos, lookAt, weather}) => {
          const {camera, world, setWeather} = window.te01;
          setWeather(weather);
          camera.position.copy(world.point(pos));
          camera.lookAt(world.point(lookAt));
          camera.updateMatrixWorld(true);
        }, cfg);
        const data = await measure(page, cfg.seconds);
        const thermalAfter = readThermal();
        results.soloRuns.push({label: cfg.label, sample: r + 1, thermalBefore, thermalAfter, ...data});
        await page.close();
        await fs.writeFile(output, JSON.stringify(results, null, 2) + '\n');
        console.log('SOLO', cfg.label, r + 1,
          'fps:', data.actualMeanFps.toFixed(2),
          'raf50/95/99/max:', data.rafMs.p50.toFixed(2), data.rafMs.p95.toFixed(2), data.rafMs.p99.toFixed(2), data.rafMs.max.toFixed(2),
          'gpu50/95/99:', data.gpuMs?.p50?.toFixed(2), data.gpuMs?.p95?.toFixed(2), data.gpuMs?.p99?.toFixed(2),
          'sub50/95/99:', data.renderSubmitMs.p50.toFixed(2), data.renderSubmitMs.p95.toFixed(2), data.renderSubmitMs.p99.toFixed(2),
          'therm:', thermalAfter.thermalState);
      }
    }

    for (const cfg of planCoexist) {
      const thermalBefore = readThermal();
      const page = await browser.newPage({viewport: {width: 1280, height: 720}, deviceScaleFactor: 1});
      await page.goto(`${origin}/te01.html?inspect=1&${cfg.query}`);
      await page.waitForFunction(() => window.te01, null, {timeout: 90000});
      await page.evaluate(async ({pos, lookAt, weather}) => {
        const {camera, setWeather, luminaires} = window.te01;
        // Spawn 3 dynamic luminaires across the 3 buildings!
        await luminaires.spawn({id: 'cx-table', assetId: 'shared_coastal_table_lamp', buildingId: 'grocery-main', at: [-0.35, 0.76, 0.35]});
        await luminaires.spawn({id: 'cx-floor', assetId: 'shared_coastal_floor_lamp', buildingId: 'cafe-duplex', at: [2.85, 0.0, -1.75]});
        await luminaires.spawn({id: 'cx-candle', assetId: 'shared_coastal_candlestick', buildingId: 'lab-studio', at: [0.35, 0.0, -0.65]});
        setWeather(weather);
        camera.position.set(...pos);
        camera.lookAt(...lookAt);
        camera.updateMatrixWorld(true);
      }, cfg);
      const data = await measure(page, cfg.seconds);
      const thermalAfter = readThermal();
      results.coexistRuns.push({label: cfg.label, thermalBefore, thermalAfter, ...data});
      await page.close();
      await fs.writeFile(output, JSON.stringify(results, null, 2) + '\n');
      console.log('COEXIST', cfg.label,
        'fps:', data.actualMeanFps.toFixed(2),
        'raf95/max:', data.rafMs.p95.toFixed(2), data.rafMs.max.toFixed(2),
        'gpu95:', data.gpuMs?.p95?.toFixed(2),
        'sub95:', data.renderSubmitMs.p95.toFixed(2),
        'calls:', data.calls, 'tris:', data.triangles, 'dynLamps:', data.dynamicLuminaireCount,
        'therm:', thermalAfter.thermalState);
    }

    results.thermalEnd = readThermal();
    await fs.writeFile(output, JSON.stringify(results, null, 2) + '\n');
    console.log('RC2 FORMAL PERF COMPLETE ->', output);
  } finally {
    await browser.close();
  }
})().catch(e => {
  console.error(e);
  process.exitCode = 1;
});
