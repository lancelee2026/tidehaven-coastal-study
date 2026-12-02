#!/usr/bin/env node
/**
 * TE-G05 W0 Real Chrome WebGL2 Browser Verifier (Zero external npm deps!).
 * - Hosts dist/web-te-g05/ over real HTTP (127.0.0.1:4215) with real gzip compression & byte tracking.
 * - Launches real macOS Google Chrome with WebGL2 GPU enabled via CDP (--remote-debugging-port=9225).
 * - Measures:
 *     1. Real compressed wire transfer bytes vs uncompressed disk bytes.
 *     2. Cold load (local + real CDP 20 Mbps throttled cold load) and warm reload.
 *     3. Compatibility WebGL2 visuals (day/overcast/night, living/bedroom, locked 0 EV vs user exposure,
 *        dynamic lamp move & toggle on bedside/desk/window, ocean, rain window, hearth, cat closeup).
 *     4. WebAudio unlock gesture, IndexedDB save -> REAL Page.reload() -> restore, blur/focus recovery.
 *     5. Real 60 s browser operation performance at 720p (1280x720) & 1080p (1920x1080).
 */
import http from 'http';
import fs from 'fs';
import path from 'path';
import zlib from 'zlib';
import { spawn } from 'child_process';

const REPO = '/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G05';
const WEB_DIR = path.join(REPO, 'dist', 'web-te-g05');
const SHOT_DIR = '/tmp/te-g05-w0-shots';
const OUT_JSON = path.join(REPO, 'docs', 'engine', 'TE-G05-W0-WEB-DATA.json');
const PORT = 4215;
const CDP_PORT = 9225;
const CHROME_BIN = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';

fs.mkdirSync(SHOT_DIR, { recursive: true });

// Pre-compress static assets once so local HTTP server delivers authentic gzip transfer bytes quickly
const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.wasm': 'application/wasm',
  '.pck': 'application/octet-stream',
  '.png': 'image/png',
  '.ico': 'image/x-icon',
};
const cache = new Map();
for (const fn of fs.readdirSync(WEB_DIR)) {
  const fp = path.join(WEB_DIR, fn);
  if (!fs.statSync(fp).isFile()) continue;
  const raw = fs.readFileSync(fp);
  const gz = zlib.gzipSync(raw, { level: 6 });
  cache.set('/' + fn, { raw, gz, mime: MIME[path.extname(fn)] || 'application/octet-stream' });
}

let reqLog = [];
const server = http.createServer((req, res) => {
  const urlPath = (req.url || '/').split('?')[0];
  const key = urlPath === '/' ? '/index.html' : urlPath;
  const item = cache.get(key);
  if (!item) {
    res.writeHead(404);
    res.end('Not found');
    return;
  }
  const acceptGz = (req.headers['accept-encoding'] || '').includes('gzip');
  const body = acceptGz ? item.gz : item.raw;
  reqLog.push({ path: key, diskBytes: item.raw.length, wireBytes: body.length, gzip: acceptGz });
  const headers = {
    'Content-Type': item.mime,
    'Content-Length': body.length,
    'Cache-Control': 'public, max-age=3600',
  };
  if (acceptGz) headers['Content-Encoding'] = 'gzip';
  res.writeHead(200, headers);
  res.end(body);
});

class CDPClient {
  constructor(wsUrl) {
    this.wsUrl = wsUrl;
    this.id = 1;
    this.pending = new Map();
    this.consoleErrors = [];
    this.consoleWarnings = [];
    this.pageErrors = [];
  }
  async connect() {
    this.ws = new WebSocket(this.wsUrl);
    await new Promise((resolve, reject) => {
      this.ws.addEventListener('open', resolve);
      this.ws.addEventListener('error', reject);
    });
    this.ws.addEventListener('message', (ev) => {
      const msg = JSON.parse(ev.data.toString());
      if (msg.id && this.pending.has(msg.id)) {
        const { resolve, reject } = this.pending.get(msg.id);
        this.pending.delete(msg.id);
        if (msg.error) reject(new Error(msg.error.message));
        else resolve(msg.result);
      } else if (msg.method === 'Runtime.consoleAPICalled') {
        const text = (msg.params.args || []).map((a) => a.value ?? a.description ?? '').join(' ');
        if (msg.params.type === 'error') this.consoleErrors.push(text);
        else if (msg.params.type === 'warning') this.consoleWarnings.push(text);
      } else if (msg.method === 'Runtime.exceptionThrown') {
        this.pageErrors.push(msg.params.exceptionDetails?.text || 'exception');
      }
    });
  }
  send(method, params = {}) {
    const id = this.id++;
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject });
      this.ws.send(JSON.stringify({ id, method, params }));
    });
  }
  async evalJS(expr) {
    const r = await this.send('Runtime.evaluate', { expression: expr, returnByValue: true, awaitPromise: true });
    return r?.result?.value;
  }
  async shot(filename) {
    const r = await this.send('Page.captureScreenshot', { format: 'jpeg', quality: 88 });
    const out = path.join(SHOT_DIR, filename);
    fs.writeFileSync(out, Buffer.from(r.data, 'base64'));
    return out;
  }
  close() {
    try { this.ws.close(); } catch {}
  }
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function waitForGodotReady(cdp, timeoutMs = 90000) {
  const t0 = Date.now();
  while (Date.now() - t0 < timeoutMs) {
    const st = await cdp.evalJS('window.__teWebState && window.__teWebState.ready ? window.__teWebState : null');
    if (st && st.ready) return { elapsedMs: Date.now() - t0, state: st };
    await sleep(250);
  }
  throw new Error('Timeout waiting for Godot Web ready');
}

async function sendGodotCmd(cdp, cmdObj) {
  await cdp.evalJS(`window.__teWebLastRes = null; window.__teWebCmd = ${JSON.stringify(JSON.stringify(cmdObj))};`);
  const t0 = Date.now();
  while (Date.now() - t0 < 15000) {
    const r = await cdp.evalJS('window.__teWebLastRes');
    if (r && r.action === cmdObj.action) return r;
    await sleep(60);
  }
  return { action: cmdObj.action, timeout: true };
}

async function run() {
  await new Promise((r) => server.listen(PORT, '127.0.0.1', r));
  console.log(`W0 HTTP server listening on http://127.0.0.1:${PORT}/`);

  const userDataDir = '/tmp/te-g05-chrome-profile';
  fs.rmSync(userDataDir, { recursive: true, force: true });
  fs.mkdirSync(userDataDir, { recursive: true });

  const chrome = spawn(CHROME_BIN, [
    `--remote-debugging-port=${CDP_PORT}`,
    `--user-data-dir=${userDataDir}`,
    '--window-size=1280,820',
    '--no-first-run',
    '--no-default-browser-check',
    '--disable-background-timer-throttling',
    '--disable-renderer-backgrounding',
    '--disable-backgrounding-occluded-windows',
    '--autoplay-policy=no-user-gesture-required',
    'about:blank',
  ], { stdio: 'ignore' });

  let targets = null;
  for (let i = 0; i < 40; i++) {
    try {
      const res = await fetch(`http://127.0.0.1:${CDP_PORT}/json/list`);
      targets = await res.json();
      if (targets.length > 0) break;
    } catch {}
    await sleep(250);
  }
  const pageTarget = targets.find((t) => t.type === 'page') || targets[0];
  const verRes = await (await fetch(`http://127.0.0.1:${CDP_PORT}/json/version`)).json();

  const cdp = new CDPClient(pageTarget.webSocketDebuggerUrl);
  await cdp.connect();
  await cdp.send('Page.enable');
  await cdp.send('Runtime.enable');
  await cdp.send('Network.enable');
  await cdp.send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });

  const report = {
    chromeBrowser: verRes.Browser,
    protocol: verRes['Protocol-Version'],
    webProfile: 'Godot 4.7.2 WebGL2 GL Compatibility (single-threaded, threads=false)',
    diskAndWireSizes: {},
  };
  let totDisk = 0, totGz = 0;
  for (const [k, v] of cache.entries()) {
    report.diskAndWireSizes[k.slice(1)] = {
      diskMB: +(v.raw.length / 1048576).toFixed(3),
      gzipWireMB: +(v.gz.length / 1048576).toFixed(3),
    };
    totDisk += v.raw.length;
    totGz += v.gz.length;
  }
  report.totalDiskMiB = +(totDisk / 1048576).toFixed(2);
  report.totalGzipWireMiB = +(totGz / 1048576).toFixed(2);

  // 1. Cold load (unthrottled local HTTP)
  reqLog = [];
  await cdp.send('Network.setCacheDisabled', { cacheDisabled: true });
  const tCold0 = Date.now();
  await cdp.send('Page.navigate', { url: `http://127.0.0.1:${PORT}/index.html` });
  const cold = await waitForGodotReady(cdp, 90000);
  const coldTotalMs = Date.now() - tCold0;
  const coldWireBytes = reqLog.reduce((a, b) => a + b.wireBytes, 0);
  const coldDiskBytes = reqLog.reduce((a, b) => a + b.diskBytes, 0);
  report.coldLoadLocal = {
    interactiveReadyMs: coldTotalMs,
    godotInternalLoadMs: cold.state.coldLoadMs,
    wireTransferMiB: +(coldWireBytes / 1048576).toFixed(2),
    diskUncompressedMiB: +(coldDiskBytes / 1048576).toFixed(2),
    renderer: cold.state.renderer,
    gpu: cold.state.gpu,
    viewport: cold.state.viewport,
  };
  console.log('COLD_LOCAL:', JSON.stringify(report.coldLoadLocal));

  // Real click gesture inside canvas to unlock WebAudio & focus
  await cdp.send('Input.dispatchMouseEvent', { type: 'mousePressed', x: 640, y: 360, button: 'left', clickCount: 1 });
  await cdp.send('Input.dispatchMouseEvent', { type: 'mouseReleased', x: 640, y: 360, button: 'left', clickCount: 1 });
  await sleep(600);
  await sendGodotCmd(cdp, { action: 'set_hud', visible: false });
  await sendGodotCmd(cdp, { action: 'set_quality', tier: 'medium' });

  // 2. Visual shots — Condition B (Compatibility No-Lightmap): Day + Night + Bedroom + Dynamic Lamp + Cat
  // 2a. Living Day (User Exposure & Fixed 0 EV)
  await sendGodotCmd(cdp, { action: 'set_weather', weather: 'day' });
  await sendGodotCmd(cdp, { action: 'set_lock_exposure', locked: false });
  await sendGodotCmd(cdp, { action: 'set_cam', pos: [-6.80, 4.15, -0.95], look: [-1.85, 3.65, -2.55] });
  await sendGodotCmd(cdp, { action: 'set_cat', pos: [-4.95, 2.68, -2.30], yaw: -2.55, state: 'idle' });
  await sleep(700);
  await cdp.shot('w0_b_living_day_user_exp.jpg');

  await sendGodotCmd(cdp, { action: 'set_lock_exposure', locked: true });
  await sleep(400);
  await cdp.shot('w0_b_living_day_fixed_0ev.jpg');

  // 2b. Bedroom Day (User Exposure & Fixed 0 EV)
  await sendGodotCmd(cdp, { action: 'set_lock_exposure', locked: false });
  await sendGodotCmd(cdp, { action: 'set_cam', pos: [-9.55, 4.18, -2.45], look: [-12.10, 3.55, -5.00] });
  await sleep(500);
  await cdp.shot('w0_b_bedroom_day_user_exp.jpg');
  await sendGodotCmd(cdp, { action: 'set_lock_exposure', locked: true });
  await sleep(400);
  await cdp.shot('w0_b_bedroom_day_fixed_0ev.jpg');

  // 2c. Cat Closeup + Ocean/Window View
  await sendGodotCmd(cdp, { action: 'set_lock_exposure', locked: false });
  await sendGodotCmd(cdp, { action: 'set_cat', pos: [-4.95, 2.68, -2.30], yaw: -2.55, state: 'sit' });
  await sendGodotCmd(cdp, { action: 'set_cam', pos: [-4.28, 3.00, -1.68], look: [-4.95, 2.86, -2.30] });
  await sleep(500);
  await cdp.shot('w0_b_cat_closeup_day.jpg');

  // 2d. Rainy Night (Hearth + Rain Windows + Dynamic Table Lamp moved to Bedroom Bedside!)
  await sendGodotCmd(cdp, { action: 'set_weather', weather: 'night' });
  await sendGodotCmd(cdp, { action: 'set_cam', pos: [-6.80, 4.15, -0.95], look: [-4.85, 3.55, -4.85] });
  await sleep(700);
  await cdp.shot('w0_b_living_rain_night.jpg');

  // Dynamic lamp moved to bedroom bedside & toggled ON vs OFF
  const lampBedOn = await sendGodotCmd(cdp, { action: 'move_table_lamp', pos: [-11.55, 3.30, -4.80], on: true });
  await sendGodotCmd(cdp, { action: 'set_cam', pos: [-9.55, 4.18, -2.45], look: [-12.10, 3.55, -5.00] });
  await sleep(500);
  await cdp.shot('w0_b_bedroom_night_dyn_lamp_on.jpg');
  const lampBedOff = await sendGodotCmd(cdp, { action: 'move_table_lamp', pos: [-11.55, 3.30, -4.80], on: false });
  await sleep(400);
  await cdp.shot('w0_b_bedroom_night_dyn_lamp_off.jpg');
  // Restore lamp to living room coffee table
  await sendGodotCmd(cdp, { action: 'move_table_lamp', pos: [-3.95, 3.16, -2.65], on: true });
  report.dynamicLampWebTest = { lampBedOn, lampBedOff };

  // 3. IndexedDB Persistence across REAL browser Page.reload()!
  await sendGodotCmd(cdp, { action: 'set_weather', weather: 'overcast' });
  await sendGodotCmd(cdp, { action: 'set_cat', pos: [-5.40, 2.68, -2.10], yaw: 1.2, state: 'sit' });
  const saveRes = await sendGodotCmd(cdp, { action: 'save_session' });
  await sleep(1200); // Allow Emscripten IDBFS sync flush
  await cdp.send('Network.setCacheDisabled', { cacheDisabled: false });
  const tWarm0 = Date.now();
  await cdp.send('Page.reload', { ignoreCache: false });
  const warm = await waitForGodotReady(cdp, 90000);
  const warmTotalMs = Date.now() - tWarm0;
  await sleep(800);
  const loadRes = await sendGodotCmd(cdp, { action: 'load_session' });
  const afterReloadState = await cdp.evalJS('window.__teWebState');
  report.warmReloadAndIndexedDB = {
    warmReloadReadyMs: warmTotalMs,
    savedOk: !!(saveRes && saveRes.save && saveRes.save.saved),
    loadedAfterPageReload: !!(loadRes && loadRes.load && loadRes.load.loaded),
    weatherRestoredOvercast: afterReloadState?.weather === 'overcast',
    catPosAfterReload: afterReloadState?.catPos || [],
  };
  console.log('WARM_AND_IDB:', JSON.stringify(report.warmReloadAndIndexedDB));

  // 4. Focus loss / blur & recovery check
  await cdp.evalJS('window.dispatchEvent(new Event("blur")); document.dispatchEvent(new Event("visibilitychange"));');
  await sleep(600);
  await cdp.evalJS('window.dispatchEvent(new Event("focus"));');
  await sleep(600);
  const afterFocusState = await cdp.evalJS('window.__teWebState');
  report.focusRecovery = { alive: !!afterFocusState?.ready, fpsAfterFocus: afterFocusState?.fps || 0 };

  // 5. Real 60 s browser operation performance at 720p (1280x720 Medium, Day 30s + Rain Night 30s = 60s continuous!)
  await sendGodotCmd(cdp, { action: 'set_hud', visible: false });
  await sendGodotCmd(cdp, { action: 'set_quality', tier: 'medium' });
  await sendGodotCmd(cdp, { action: 'set_weather', weather: 'day' });
  await sleep(1000);
  await sendGodotCmd(cdp, { action: 'start_perf', tour: true });
  await sleep(30000);
  await sendGodotCmd(cdp, { action: 'set_weather', weather: 'night' });
  await sleep(30000);
  const perf720 = await sendGodotCmd(cdp, { action: 'stop_perf' });
  const heap720 = await cdp.evalJS('performance.memory ? Math.round(performance.memory.usedJSHeapSize/1048576) : -1');
  const st720 = await cdp.evalJS('window.__teWebState');
  report.perf_720p_medium_60s = {
    durationSec: 60,
    avgFps: +(perf720.frames / 60.0).toFixed(2),
    ...perf720,
    jsHeapMB: heap720,
    vramMB: st720?.vramMB,
  };
  console.log('PERF_720P_60S:', JSON.stringify(report.perf_720p_medium_60s));

  // 6. Real 60 s browser operation performance at 1080p (1920x1080 Medium, Day 30s + Rain Night 30s!)
  await cdp.send('Emulation.setDeviceMetricsOverride', { width: 1920, height: 1080, deviceScaleFactor: 1, mobile: false });
  await sendGodotCmd(cdp, { action: 'set_weather', weather: 'day' });
  await sleep(1200);
  await sendGodotCmd(cdp, { action: 'start_perf', tour: true });
  await sleep(30000);
  await sendGodotCmd(cdp, { action: 'set_weather', weather: 'night' });
  await sleep(30000);
  const perf1080 = await sendGodotCmd(cdp, { action: 'stop_perf' });
  const heap1080 = await cdp.evalJS('performance.memory ? Math.round(performance.memory.usedJSHeapSize/1048576) : -1');
  const st1080 = await cdp.evalJS('window.__teWebState');
  report.perf_1080p_medium_60s = {
    durationSec: 60,
    avgFps: +(perf1080.frames / 60.0).toFixed(2),
    ...perf1080,
    jsHeapMB: heap1080,
    vramMB: st1080?.vramMB,
  };
  console.log('PERF_1080P_60S:', JSON.stringify(report.perf_1080p_medium_60s));

  // 7. Real 20 Mbps throttled cold-load timing (20 Mbps = 2,621,440 bytes/sec)
  await cdp.send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });
  await cdp.send('Network.setCacheDisabled', { cacheDisabled: true });
  await cdp.send('Network.emulateNetworkConditions', {
    offline: false,
    latency: 35,
    downloadThroughput: Math.floor((20 * 1024 * 1024) / 8),
    uploadThroughput: Math.floor((10 * 1024 * 1024) / 8),
  });
  reqLog = [];
  const t20 = Date.now();
  await cdp.send('Page.navigate', { url: `http://127.0.0.1:${PORT}/index.html?cold20=1` });
  const cold20 = await waitForGodotReady(cdp, 150000);
  const cold20Ms = Date.now() - t20;
  report.coldLoad20Mbps = {
    interactiveReadySec: +(cold20Ms / 1000).toFixed(2),
    wireTransferMiB: +(reqLog.reduce((a, b) => a + b.wireBytes, 0) / 1048576).toFixed(2),
    targetSec: 45,
    meets45sRef: cold20Ms <= 45000,
  };
  console.log('COLD_20MBPS:', JSON.stringify(report.coldLoad20Mbps));

  report.consoleErrors = cdp.consoleErrors.slice(0, 20);
  report.consoleWarningsCount = cdp.consoleWarnings.length;
  report.pageErrors = cdp.pageErrors.slice(0, 20);
  report.otherPlatforms = { safari: 'NOT_RUN', windowsBrowser: 'NOT_RUN', mobileBrowser: 'NOT_RUN' };

  fs.writeFileSync(OUT_JSON, JSON.stringify(report, null, 2) + '\n');
  console.log('W0_DATA_SAVED:', OUT_JSON);

  cdp.close();
  chrome.kill('SIGTERM');
  server.close();
}

run().catch((err) => {
  console.error('W0_ERROR:', err);
  try { server.close(); } catch {}
  process.exit(1);
});
