#!/usr/bin/env node
// TE-G06 W1 Real Chrome WebGL2 Verification Harness (HTTP 127.0.0.1:4216)
// - Verifies Production Web build has ZERO QA command bridge!
// - Measures exact compressed network transfer bytes, cold load breakdown (HTTP vs WASM/PCK init), 20 Mbps throttled cold load (2,500,000 B/s), warm reload, IndexedDB persistence, and focus recovery.
// - Captures Condition B (No GI) vs Condition C (Real Godot-baked LightmapGI) Day & Night + dynamic shared_coastal_table_lamp movement.
// - Measures SEPARATE 60s real keyboard/mouse input (CDP Input.dispatchKeyEvent/MouseEvent) and 60s scripted tour!

import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { spawn } from "node:child_process";

const ROOT = "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G06";
const QA_DIR = path.join(ROOT, "dist/web-te-g06-w1");
const PROD_DIR = path.join(ROOT, "dist/web-te-g06-w1-prod");
const SHOT_DIR = "/tmp/te-g06-w1-shots";
const OUT_JSON = path.join(ROOT, "docs/engine/TE-G06-W1-WEB-DATA.json");
const PORT = 4216;
const CDP_PORT = 9316;
const CHROME_BIN = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";

fs.mkdirSync(SHOT_DIR, { recursive: true });

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".wasm": "application/wasm",
  ".pck": "application/octet-stream",
  ".png": "image/png",
  ".svg": "image/svg+xml",
  ".json": "application/json",
};

// Pre-compress static assets in memory once so HTTP server never adds CPU jitter to 20 Mbps / cold load timing!
const gzCache = new Map();
function serveDir(baseDir, req, res, relUrl) {
  let clean = relUrl.split("?")[0];
  if (clean === "" || clean === "/") clean = "/index.html";
  const fp = path.join(baseDir, clean);
  if (!fs.existsSync(fp) || !fs.statSync(fp).isFile()) {
    res.writeHead(404); res.end("Not found"); return;
  }
  const ext = path.extname(fp);
  const ct = MIME[ext] || "application/octet-stream";
  const ae = String(req.headers["accept-encoding"] || "");
  if (ae.includes("gzip") && [".html", ".js", ".wasm", ".pck", ".json"].includes(ext)) {
    let buf = gzCache.get(fp);
    if (!buf) {
      buf = zlib.gzipSync(fs.readFileSync(fp), { level: 6 });
      gzCache.set(fp, buf);
    }
    res.writeHead(200, {
      "Content-Type": ct,
      "Content-Encoding": "gzip",
      "Content-Length": buf.length,
      "Cache-Control": "public, max-age=3600",
    });
    res.end(buf);
  } else {
    const raw = fs.readFileSync(fp);
    res.writeHead(200, { "Content-Type": ct, "Content-Length": raw.length, "Cache-Control": "public, max-age=3600" });
    res.end(raw);
  }
}

const server = http.createServer((req, res) => {
  const u = req.url || "/";
  if (u.startsWith("/prod")) {
    serveDir(PROD_DIR, req, res, u.slice(5) || "/");
  } else {
    serveDir(QA_DIR, req, res, u);
  }
});

class CDPClient {
  constructor(wsUrl) {
    this.ws = new WebSocket(wsUrl);
    this.id = 0;
    this.pending = new Map();
    this.listeners = new Map();
  }
  async connect() {
    await new Promise((resolve, reject) => {
      this.ws.addEventListener("open", resolve, { once: true });
      this.ws.addEventListener("error", reject, { once: true });
    });
    this.ws.addEventListener("message", (ev) => {
      const m = JSON.parse(String(ev.data));
      if (m.id && this.pending.has(m.id)) {
        const p = this.pending.get(m.id);
        this.pending.delete(m.id);
        if (m.error) p.reject(new Error(JSON.stringify(m.error)));
        else p.resolve(m.result);
      } else if (m.method && this.listeners.has(m.method)) {
        for (const fn of this.listeners.get(m.method)) fn(m.params);
      }
    });
  }
  on(method, fn) {
    if (!this.listeners.has(method)) this.listeners.set(method, []);
    this.listeners.get(method).push(fn);
  }
  send(method, params = {}) {
    const id = ++this.id;
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject });
      this.ws.send(JSON.stringify({ id, method, params }));
    });
  }
  close() { try { this.ws.close(); } catch {} }
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function waitW1Ready(cdp, timeoutMs = 120000) {
  const t0 = Date.now();
  while (Date.now() - t0 < timeoutMs) {
    const r = await cdp.send("Runtime.evaluate", {
      expression: "({ready: Boolean(window.__W1_READY), loadMs: window.__W1_LOAD_MS || 0, qa: Boolean(window.__W1_QA_ENABLED), hasCmd: typeof window.__W1_QA_CMD_PENDING !== 'undefined'})",
      returnByValue: true,
    });
    if (r?.result?.value?.ready) return { ...r.result.value, totalWallMs: Date.now() - t0 };
    await sleep(120);
  }
  throw new Error("Timed out waiting for __W1_READY");
}

async function qaCmd(cdp, obj) {
  const before = await cdp.send("Runtime.evaluate", { expression: "window.__W1_QA_SEQ || 0", returnByValue: true });
  const prevSeq = before?.result?.value || 0;
  await cdp.send("Runtime.evaluate", {
    expression: `window.__W1_QA_CMD_PENDING = ${JSON.stringify(JSON.stringify(obj))};`,
  });
  const t0 = Date.now();
  while (Date.now() - t0 < 10000) {
    const r = await cdp.send("Runtime.evaluate", {
      expression: `({seq: window.__W1_QA_SEQ || 0, res: window.__W1_QA_RES || null})`,
      returnByValue: true,
    });
    if ((r?.result?.value?.seq || 0) > prevSeq) {
      return r.result.value.res || {};
    }
    await sleep(25);
  }
  throw new Error("qaCmd timed out: " + JSON.stringify(obj));
}

async function snap(cdp, name) {
  await sleep(350);
  const r = await cdp.send("Page.captureScreenshot", { format: "jpeg", quality: 92 });
  fs.writeFileSync(path.join(SHOT_DIR, name), Buffer.from(r.data, "base64"));
}

async function main() {
  await new Promise((r) => server.listen(PORT, "127.0.0.1", r));
  console.log(`W1 HTTP listening on http://127.0.0.1:${PORT}/`);

  const userDataDir = `/tmp/te-g06-w1-chrome-${Date.now()}`;
  const chrome = spawn(CHROME_BIN, [
    `--remote-debugging-port=${CDP_PORT}`,
    `--user-data-dir=${userDataDir}`,
    "--window-size=1280,780",
    "--no-first-run",
    "--no-default-browser-check",
    "--autoplay-policy=no-user-gesture-required",
    "--use-gl=angle",
    "--enable-webgl",
    "--ignore-gpu-blocklist",
    "about:blank",
  ], { stdio: "ignore" });

  let cdp = null;
  try {
    let wsUrl = null;
    for (let i = 0; i < 60; i++) {
      try {
        const resp = await fetch(`http://127.0.0.1:${CDP_PORT}/json/list`);
        const pages = await resp.json();
        const pg = pages.find((p) => p.type === "page" && p.webSocketDebuggerUrl);
        if (pg) { wsUrl = pg.webSocketDebuggerUrl; break; }
      } catch {}
      await sleep(250);
    }
    if (!wsUrl) throw new Error("Chrome CDP not ready");
    cdp = new CDPClient(wsUrl);
    await cdp.connect();
    await cdp.send("Page.enable");
    await cdp.send("Page.bringToFront");
    await cdp.send("Runtime.enable");
    await cdp.send("Network.enable");
    await cdp.send("Emulation.setFocusEmulationEnabled", { enabled: true });
    await cdp.send("Emulation.setDeviceMetricsOverride", { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });

    const verInfo = await cdp.send("Browser.getVersion");
    const consoleErrors = [];
    cdp.on("Runtime.consoleAPICalled", (p) => {
      if (p.type === "error") consoleErrors.push(p.args.map((a) => a.value || a.description).join(" "));
    });
    cdp.on("Runtime.exceptionThrown", (p) => consoleErrors.push(p.exceptionDetails?.text || "exception"));

    let netBytes = 0;
    let netFinishedTs = 0;
    let netStartTs = 0;
    cdp.on("Network.loadingFinished", (p) => {
      netBytes += (p.encodedDataLength || 0);
      netFinishedTs = Date.now();
    });

    const report = {
      phase: "TE-G06-W1",
      browser: verInfo.product,
      engine: "Godot 4.7.2-stable (official)",
      renderer: "gl_compatibility (WebGL2 single-threaded)",
      viewport: [1280, 720],
      dpr: 1,
      port: PORT,
      bakeMeta: JSON.parse(fs.readFileSync(path.join(ROOT, "experiments/w1-web-lightmap/w1_bake_meta.json"), "utf-8")),
    };

    // 1. Verify Production Web Export has ZERO QA command bridge!
    console.log("1. Checking Production Web Export (/prod/) QA-bridge isolation...");
    await cdp.send("Network.clearBrowserCache");
    await cdp.send("Page.navigate", { url: `http://127.0.0.1:${PORT}/prod/` });
    const prodReady = await waitW1Ready(cdp, 90000);
    report.prodIsolation = {
      ready: prodReady.ready,
      qaEnabledFlag: prodReady.qa,
      qaCmdExposed: prodReady.hasCmd,
      pass: prodReady.ready === true && prodReady.qa === false && prodReady.hasCmd === false,
    };
    console.log("   prodIsolation:", JSON.stringify(report.prodIsolation));

    // 2. Unthrottled Cold Load of WebW1QA (measuring exact encoded transfer bytes & breakdown)
    console.log("2. Measuring unthrottled local cold load...");
    await cdp.send("Page.navigate", { url: "about:blank" });
    await cdp.send("Network.clearBrowserCache");
    netBytes = 0; netStartTs = Date.now(); netFinishedTs = netStartTs;
    await cdp.send("Page.navigate", { url: `http://127.0.0.1:${PORT}/` });
    const localCold = await waitW1Ready(cdp, 90000);
    report.coldLoadLocal = {
      totalWallMs: localCold.totalWallMs,
      httpTransferMs: Math.max(0, netFinishedTs - netStartTs),
      wasmAndSceneInitMs: Math.max(0, localCold.totalWallMs - Math.max(0, netFinishedTs - netStartTs)),
      godotReadyMs: localCold.loadMs,
      transferredBytes: netBytes,
      transferredMiB: Number((netBytes / 1048576).toFixed(2)),
    };
    console.log("   coldLoadLocal:", JSON.stringify(report.coldLoadLocal));

    // 3. 20 Mbps Throttled Cold Load (20 Mbps = 2,500,000 bytes/sec, 30ms RTT)
    console.log("3. Measuring 20 Mbps throttled cold load (2,500,000 B/s)...");
    await cdp.send("Page.navigate", { url: "about:blank" });
    await cdp.send("Network.clearBrowserCache");
    await cdp.send("Network.emulateNetworkConditions", {
      offline: false, latency: 30, downloadThroughput: 2500000, uploadThroughput: 1250000,
    });
    netBytes = 0; netStartTs = Date.now(); netFinishedTs = netStartTs;
    await cdp.send("Page.navigate", { url: `http://127.0.0.1:${PORT}/` });
    const cold20 = await waitW1Ready(cdp, 120000);
    await cdp.send("Network.emulateNetworkConditions", {
      offline: false, latency: 0, downloadThroughput: -1, uploadThroughput: -1,
    });
    report.coldLoad20Mbps = {
      throughputUnit: "20 Mbps = 2,500,000 bytes/sec (CDP Network.emulateNetworkConditions), 30ms latency",
      totalWallSec: Number((cold20.totalWallMs / 1000).toFixed(2)),
      httpTransferSec: Number((Math.max(0, netFinishedTs - netStartTs) / 1000).toFixed(2)),
      transferredMiB: Number((netBytes / 1048576).toFixed(2)),
      within45sRef: cold20.totalWallMs <= 45000,
    };
    console.log("   coldLoad20Mbps:", JSON.stringify(report.coldLoad20Mbps));

    // 4. Warm Reload + IndexedDB Persistence Check
    console.log("4. Checking IndexedDB persistence & warm reload...");
    await qaCmd(cdp, { cmd: "set_condition", cond: "C_LIGHTMAP_GI", weather: "night", lock0ev: false });
    await qaCmd(cdp, { cmd: "move_lamp", spotIdx: 2, on: true });
    const saveRes = await qaCmd(cdp, { cmd: "save_idb" });
    await sleep(600);
    const tWarm = Date.now();
    await cdp.send("Page.reload", { ignoreCache: false });
    const warmReady = await waitW1Ready(cdp, 60000);
    const loadRes = await qaCmd(cdp, { cmd: "load_idb" });
    report.warmAndIndexedDB = {
      warmReloadSec: Number(((Date.now() - tWarm) / 1000).toFixed(2)),
      saved: Boolean(saveRes.saved),
      loadedAfterPageReload: Boolean(loadRes.loaded),
      restoredData: loadRes.data || {},
      pass: Boolean(saveRes.saved && loadRes.loaded && loadRes.data?.lampSpotIdx === 2 && loadRes.data?.lampOn === true && loadRes.data?.weather === "night"),
    };
    console.log("   warmAndIndexedDB:", JSON.stringify(report.warmAndIndexedDB));

    // 5. Same-Camera Visual Comparison: Condition B (No GI) vs Condition C (Real Baked LightmapGI) + Dynamic Lamp Move!
    console.log("5. Capturing Condition B (No GI) vs Condition C (LightmapGI) shots in Chrome WebGL2...");
    const info = await qaCmd(cdp, { cmd: "info" });
    report.roomInfo = info;
    await qaCmd(cdp, { cmd: "set_hud", visible: false });
    const camPos = [-3.35, 4.18, -0.35];
    const camTgt = [-5.80, 3.45, -3.90];
    await qaCmd(cdp, { cmd: "set_cam", pos: camPos, target: camTgt });

    // B: No GI Day 0EV & User Exposure
    await qaCmd(cdp, { cmd: "move_lamp", spotIdx: 0, on: false });
    await qaCmd(cdp, { cmd: "set_condition", cond: "B_NO_GI", weather: "day", lock0ev: true });
    await snap(cdp, "b_nogi_living_day_0ev.jpg");
    await qaCmd(cdp, { cmd: "set_condition", cond: "B_NO_GI", weather: "day", lock0ev: false });
    await snap(cdp, "b_nogi_living_day_user.jpg");

    // C: Real Baked LightmapGI Day 0EV & User Exposure
    await qaCmd(cdp, { cmd: "set_condition", cond: "C_LIGHTMAP_GI", weather: "day", lock0ev: true });
    await snap(cdp, "c_lmgi_living_day_0ev.jpg");
    await qaCmd(cdp, { cmd: "set_condition", cond: "C_LIGHTMAP_GI", weather: "day", lock0ev: false });
    await snap(cdp, "c_lmgi_living_day_user.jpg");

    // B & C: Night User Exposure + Dynamic Table Lamp (real assetId = shared_coastal_table_lamp!)
    await qaCmd(cdp, { cmd: "move_lamp", spotIdx: 0, on: true });
    await qaCmd(cdp, { cmd: "set_condition", cond: "B_NO_GI", weather: "night", lock0ev: false });
    await snap(cdp, "b_nogi_living_night_user.jpg");

    await qaCmd(cdp, { cmd: "set_condition", cond: "C_LIGHTMAP_GI", weather: "night", lock0ev: false });
    await snap(cdp, "c_lmgi_living_night_user.jpg");

    // Move dynamic lamp to sea_window_sill (spotIdx=1) & verify!
    const movedLamp = await qaCmd(cdp, { cmd: "move_lamp", spotIdx: 1, on: true });
    await snap(cdp, "c_lmgi_lamp_moved_night.jpg");
    report.dynamicLampCheck = movedLamp;

    // 6. Focus / Blur Recovery check
    await cdp.send("Emulation.setFocusEmulationEnabled", { enabled: false });
    await sleep(300);
    await cdp.send("Emulation.setFocusEmulationEnabled", { enabled: true });
    await sleep(300);
    const afterFocus = await qaCmd(cdp, { cmd: "info" });
    report.focusRecoveryPass = Boolean(afterFocus.ok);

    // 7. 60s REAL KEYBOARD/MOUSE INPUT Performance Run (Condition C LightmapGI, Daylight, 1280x720 DPR 1)
    console.log("6. Running 60s REAL KEYBOARD/MOUSE INPUT benchmark (Condition C Day)...");
    await qaCmd(cdp, { cmd: "set_hud", visible: true });
    await qaCmd(cdp, { cmd: "set_condition", cond: "C_LIGHTMAP_GI", weather: "day", lock0ev: false });
    await qaCmd(cdp, { cmd: "set_cam", pos: camPos, target: camTgt });
    // Focus canvas via real mouse click
    await cdp.send("Input.dispatchMouseEvent", { type: "mousePressed", x: 640, y: 360, button: "left", clickCount: 1 });
    await cdp.send("Input.dispatchMouseEvent", { type: "mouseReleased", x: 640, y: 360, button: "left", clickCount: 1 });
    await sleep(300);

    await qaCmd(cdp, { cmd: "start_rec", scripted: false });
    const tIn0 = Date.now();
    let stepIdx = 0;
    while (Date.now() - tIn0 < 60000) {
      const keys = ["KeyW", "KeyA", "KeyS", "KeyD", "KeyQ", "KeyE"];
      const k = keys[stepIdx % keys.length];
      await cdp.send("Input.dispatchKeyEvent", { type: "keyDown", code: k, key: k.slice(3).toLowerCase(), windowsVirtualKeyCode: k.charCodeAt(3) });
      // Also drag mouse slightly to look around
      await cdp.send("Input.dispatchMouseEvent", { type: "mousePressed", x: 640, y: 360, button: "left", clickCount: 1 });
      await cdp.send("Input.dispatchMouseEvent", { type: "mouseMoved", x: 640 + ((stepIdx % 2 === 0) ? 40 : -40), y: 360, buttons: 1 });
      await sleep(750);
      await cdp.send("Input.dispatchMouseEvent", { type: "mouseReleased", x: 640, y: 360, button: "left", clickCount: 1 });
      await cdp.send("Input.dispatchKeyEvent", { type: "keyUp", code: k, key: k.slice(3).toLowerCase(), windowsVirtualKeyCode: k.charCodeAt(3) });
      // Toggle & move lamp periodically via real keys L and G
      if (stepIdx % 6 === 3) {
        await cdp.send("Input.dispatchKeyEvent", { type: "keyDown", code: "KeyL", key: "l", windowsVirtualKeyCode: 76 });
        await sleep(80);
        await cdp.send("Input.dispatchKeyEvent", { type: "keyUp", code: "KeyL", key: "l", windowsVirtualKeyCode: 76 });
      }
      if (stepIdx % 10 === 5) {
        await cdp.send("Input.dispatchKeyEvent", { type: "keyDown", code: "KeyG", key: "g", windowsVirtualKeyCode: 71 });
        await sleep(80);
        await cdp.send("Input.dispatchKeyEvent", { type: "keyUp", code: "KeyG", key: "g", windowsVirtualKeyCode: 71 });
      }
      stepIdx++;
    }
    const realInStats = await qaCmd(cdp, { cmd: "stop_rec" });
    const realInSec = (Date.now() - tIn0) / 1000;
    report.perf60sRealInputDay = {
      inputType: "real_cdp_keyboard_mouse",
      elapsedSec: Number(realInSec.toFixed(2)),
      frames: realInStats.wallMs.n,
      avgFps: Number((realInStats.wallMs.n / realInSec).toFixed(2)),
      ...realInStats,
    };
    console.log("   perf60sRealInputDay:", JSON.stringify({ avgFps: report.perf60sRealInputDay.avgFps, wallMs: realInStats.wallMs, drawCalls: realInStats.drawCalls }));

    // 8. 60s SCRIPTED TOUR Performance Run (Condition C Day) + 30s Night!
    console.log("7. Running 60s SCRIPTED TOUR benchmark (Condition C Day)...");
    await qaCmd(cdp, { cmd: "set_condition", cond: "C_LIGHTMAP_GI", weather: "day", lock0ev: false });
    await qaCmd(cdp, { cmd: "move_lamp", spotIdx: 0, on: false });
    await qaCmd(cdp, { cmd: "start_rec", scripted: true });
    const tSc0 = Date.now();
    await sleep(60000);
    const scDay = await qaCmd(cdp, { cmd: "stop_rec" });
    const scDaySec = (Date.now() - tSc0) / 1000;
    report.perf60sScriptedDay = {
      inputType: "scripted_tour",
      elapsedSec: Number(scDaySec.toFixed(2)),
      frames: scDay.wallMs.n,
      avgFps: Number((scDay.wallMs.n / scDaySec).toFixed(2)),
      ...scDay,
    };
    console.log("   perf60sScriptedDay:", JSON.stringify({ avgFps: report.perf60sScriptedDay.avgFps, wallMs: scDay.wallMs, drawCalls: scDay.drawCalls }));

    console.log("8. Running 30s SCRIPTED TOUR benchmark (Condition C Night + Dynamic Lamp)...");
    const tSw0 = Date.now();
    await qaCmd(cdp, { cmd: "set_condition", cond: "C_LIGHTMAP_GI", weather: "night", lock0ev: false });
    await qaCmd(cdp, { cmd: "move_lamp", spotIdx: 0, on: true });
    const weatherSwitchMs = Date.now() - tSw0;
    await qaCmd(cdp, { cmd: "start_rec", scripted: true });
    const tNi0 = Date.now();
    await sleep(30000);
    const scNight = await qaCmd(cdp, { cmd: "stop_rec" });
    const scNightSec = (Date.now() - tNi0) / 1000;
    report.perf30sScriptedNight = {
      inputType: "scripted_tour",
      weatherSwitchRoundtripMs: weatherSwitchMs,
      elapsedSec: Number(scNightSec.toFixed(2)),
      frames: scNight.wallMs.n,
      avgFps: Number((scNight.wallMs.n / scNightSec).toFixed(2)),
      ...scNight,
    };
    console.log("   perf30sScriptedNight:", JSON.stringify({ avgFps: report.perf30sScriptedNight.avgFps, wallMs: scNight.wallMs, drawCalls: scNight.drawCalls }));

    // JS Heap
    const heap = await cdp.send("Runtime.evaluate", {
      expression: "performance.memory ? Math.round(performance.memory.usedJSHeapSize/1048576) : -1",
      returnByValue: true,
    });
    report.jsHeapMB = heap?.result?.value ?? -1;
    report.consoleErrors = consoleErrors;

    fs.writeFileSync(OUT_JSON, JSON.stringify(report, null, 2) + "\n");
    console.log("W1_CHROME_VERIFY_DONE ->", OUT_JSON);
  } finally {
    if (cdp) cdp.close();
    chrome.kill("SIGTERM");
    server.close();
  }
}

main().catch((e) => { console.error(e); process.exit(1); });
