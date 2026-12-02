const fs = require('node:fs/promises');
const {execFileSync} = require('node:child_process');
const launch = require('./browser.cjs');
const views = require('../../web/assets/te02/views.json');

const origin = process.argv[2] ?? 'http://127.0.0.1:4211';
const output = process.argv[3] ?? '/tmp/te03-n04-perf.json';
const formalSeconds = Number(process.env.TE03_SECONDS ?? 60);
const formalRepeats = Number(process.env.TE03_REPEATS ?? 3);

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
    const {renderer, scene, region, reflections, town, shadowSystem, env} = window.te01;
    const gl = renderer.getContext(), name = gl.getExtension('WEBGL_debug_renderer_info');
    const timer = gl.getExtension('EXT_disjoint_timer_query_webgl2');
    const pct = (source, p) => source.length ? [...source].sort((a, b) => a - b)[Math.floor((source.length - 1) * p)] : null;
    const stats = samples => ({samples: samples.length, p50: pct(samples, .5), p95: pct(samples, .95), p99: pct(samples, .99)});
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
    return {
      elapsedMs: previous - began,
      rafMs: stats(raf),
      renderSubmitMs: stats(submit),
      gpuMs: timer ? stats(gpu) : null,
      gpuQueries: submitted,
      disjoint,
      renderer: name ? gl.getParameter(name.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER),
      userAgent: navigator.userAgent,
      weather: env.state.id,
      calls,
      triangles,
      peakTextureCount: textures,
      peakGeometryCount: geometries,
      probeBytes: town ? town.stats().gpuVramBytes : (region.bytes ?? 0),
      reflectionVramBytes: reflections?.gpuVramBytes ?? 0,
      townStats: town ? town.stats() : null,
      shadowStats: shadowSystem ? shadowSystem.stats : null,
      resolution: [renderer.domElement.width, renderer.domElement.height],
      dpr: devicePixelRatio,
    };
  }, seconds);
}

(async () => {
  const results = {
    browserTarget: {width: 1280, height: 720, dpr: 1},
    isolation: 'solo headless Chrome run, zero concurrent Blender or WebGL tasks',
    thermalStart: readThermal(),
    formalRuns: [],
    scalingRuns: [],
  };
  const browser = await launch();
  try {
    // 1. Formal 3x60s benchmark on cafe-day + 1x30s cafe-night + 1x30s cafe-partitioned-day
    const formalPlan = [
      {label: 'cafe-day-formal', query: 'world=cafe&weather=day', viewId: 'cafe-day', weather: 'day', seconds: formalSeconds, repeats: formalRepeats},
      {label: 'cafe-night-formal', query: 'world=cafe&weather=night', viewId: 'cafe-night', weather: 'night', seconds: Math.min(formalSeconds, 30), repeats: 1},
      {label: 'cafe-partitioned-day', query: 'world=cafe&layout=partitioned&weather=day', viewId: 'cafe-day', weather: 'day', seconds: Math.min(formalSeconds, 30), repeats: 1},
    ];
    for (const cfg of formalPlan) {
      const view = views.find(x => x.id === cfg.viewId);
      for (let r = 0; r < cfg.repeats; r++) {
        const thermalBefore = readThermal();
        const page = await browser.newPage({viewport: {width: 1280, height: 720}, deviceScaleFactor: 1});
        const traffic = new Map();
        page.on('response', resp => {
          if (resp.url().startsWith(origin + '/')) traffic.set(resp.url(), Number(resp.headers()['content-length']) || 0);
        });
        await page.goto(`${origin}/te01.html?inspect=1&${cfg.query}`);
        await page.waitForFunction(() => window.te01 || document.body.hasAttribute('data-failed'), null, {timeout: 90000});
        await page.evaluate(({v, w}) => {
          const {camera, world, setWeather} = window.te01;
          setWeather(w);
          camera.position.copy(world.point(v.at));
          camera.lookAt(world.point(v.look));
          camera.updateMatrixWorld(true);
        }, {v: view, w: cfg.weather});
        const data = await measure(page, cfg.seconds);
        data.transferContentLength = [...traffic.values()].reduce((a, b) => a + b, 0);
        const thermalAfter = readThermal();
        results.formalRuns.push({
          label: cfg.label,
          sample: r + 1,
          thermalBefore,
          thermalAfter,
          ...data,
        });
        await page.close();
        await fs.writeFile(output, JSON.stringify(results, null, 2) + '\n');
        console.log('FORMAL', cfg.label, r + 1,
          'gpu:', data.gpuMs?.p50?.toFixed(2), data.gpuMs?.p95?.toFixed(2), data.gpuMs?.p99?.toFixed(2),
          'sub:', data.renderSubmitMs.p50.toFixed(2), data.renderSubmitMs.p95.toFixed(2), data.renderSubmitMs.p99.toFixed(2),
          'raf95:', data.rafMs.p95.toFixed(2), 'therm:', thermalAfter.thermalState);
      }
    }

    // 2. Real 1 / 5 / 10 / 20 building scaling in coastal_town_01 (real independent lights, probes, reflections, active budget=4)
    for (const count of [1, 5, 10, 20]) {
      for (const weather of ['day', 'night']) {
        if (weather === 'night' && count !== 1 && count !== 20) continue;
        const thermalBefore = readThermal();
        const page = await browser.newPage({viewport: {width: 1280, height: 720}, deviceScaleFactor: 1});
        const traffic = new Map();
        page.on('response', resp => {
          if (resp.url().startsWith(origin + '/')) traffic.set(resp.url(), Number(resp.headers()['content-length']) || 0);
        });
        const tLoad = performance.now();
        await page.goto(`${origin}/te01.html?inspect=1&world=town&buildings=${count}&maxActive=4&weather=${weather}`);
        await page.waitForFunction(() => window.te01 || document.body.hasAttribute('data-failed'), null, {timeout: 120000});
        const loadMs = performance.now() - tLoad;
        await page.evaluate(() => {
          const {camera} = window.te01;
          camera.position.set(16, 18, 30);
          camera.lookAt(12, 1.2, -8);
          camera.updateMatrixWorld(true);
        });
        const data = await measure(page, 15);
        data.transferContentLength = [...traffic.values()].reduce((a, b) => a + b, 0);
        const thermalAfter = readThermal();
        results.scalingRuns.push({
          buildings: count,
          weather,
          loadMs,
          thermalBefore,
          thermalAfter,
          ...data,
        });
        await page.close();
        await fs.writeFile(output, JSON.stringify(results, null, 2) + '\n');
        console.log('SCALE', count, weather,
          'vis/act:', data.townStats.visibleBuildings + '/' + data.townStats.activeBuildings,
          'spotAct/Cand:', data.shadowStats.active.spot + '/' + data.shadowStats.candidates.spot,
          'gpu95:', data.gpuMs?.p95?.toFixed(2),
          'sub95:', data.renderSubmitMs.p95.toFixed(2),
          'raf95:', data.rafMs.p95.toFixed(2),
          'calls:', data.calls, 'tex:', data.peakTextureCount, 'vramMB:', (data.townStats.gpuVramBytes / 1048576).toFixed(2));
      }
    }

    results.thermalEnd = readThermal();
    await fs.writeFile(output, JSON.stringify(results, null, 2) + '\n');
  } finally {
    await browser.close();
  }
})().catch(e => {
  console.error(e);
  process.exitCode = 1;
});
