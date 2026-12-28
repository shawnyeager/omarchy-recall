#!/usr/bin/env node
/**
 * Programmatic 60 FPS Chrome CDP film renderer for Omarchy Recall.
 *
 * Pipeline:
 *   1. Decodes video-project/footage/raw.mkv into high-speed sequential JPEG frames in /tmp.
 *   2. Serves scene.html, engine.js, local fonts, beats.json, and decoded footage over loopback HTTP.
 *   3. Launches headless Google Chrome and renders every 1920x1080 frame deterministically via
 *      `window.renderAt(t)` across parallel CDP tabs (pure function of time `t`).
 *   4. Synthesizes synced UI foley + harmonic bed (audio.py), encodes 1080p60 MP4 + GIF,
 *      and generates a 3x3 QA contact sheet covering key beats, peak zooms, and the closing lockup.
 */

import fs from "node:fs";
import path from "node:path";
import http from "node:http";
import os from "node:os";
import { spawn, execFileSync } from "node:child_process";
import { buildPlan } from "./engine.js";

const PROJ_DIR = path.dirname(new URL(import.meta.url).pathname);
const ROOT_DIR = path.resolve(PROJ_DIR, "..");
const OUT_DIR = process.argv[2] ? path.resolve(process.argv[2]) : path.join(ROOT_DIR, "demo-out");
const FOOTAGE_DIR = path.join(PROJ_DIR, "footage");
const RAW_MKV = path.join(FOOTAGE_DIR, "raw.mkv");
const BEATS_JSON = path.join(FOOTAGE_DIR, "beats.json");
const CHROME_BIN = process.env.CHROME_BIN || "/opt/google/chrome/chrome";
const FPS = Number(process.env.FPS || 60);
const WORKERS = Math.max(1, Math.min(8, Number(process.env.WORKERS || 6)));

const INTER_FONT = [
  process.env.INTER_FONT,
  "/usr/share/fonts/TTF/InterVariable.ttf",
  "/usr/share/fonts/inter/InterVariable.ttf",
  path.join(os.homedir(), ".local/share/fonts/bfa-deck/inter.ttf"),
].find((p) => p && fs.existsSync(p)) || "/usr/share/fonts/TTF/InterVariable.ttf";

const FONT_MAP = {
  "/fonts/inter.ttf": INTER_FONT,
  "/fonts/jb-regular.ttf": "/usr/share/fonts/TTF/JetBrainsMonoNerdFont-Regular.ttf",
  "/fonts/jb-bold.ttf": "/usr/share/fonts/TTF/JetBrainsMonoNerdFont-Bold.ttf",
};

if (!fs.existsSync(RAW_MKV) || !fs.existsSync(BEATS_JSON)) {
  console.error("Missing footage. Run ./video-project/capture.sh first.");
  process.exit(1);
}

fs.mkdirSync(OUT_DIR, { recursive: true });
const workDir = fs.mkdtempSync(path.join(os.tmpdir(), "omarchy-recall-render-"));
const srcFramesDir = path.join(workDir, "src_frames");
const outFramesDir = path.join(workDir, "out_frames");
const chromeProfileDir = path.join(workDir, "chrome_profile");
fs.mkdirSync(srcFramesDir);
fs.mkdirSync(outFramesDir);
fs.mkdirSync(chromeProfileDir);

let server = null;
let chromeProc = null;

function cleanup() {
  try { server?.close(); } catch {}
  try { chromeProc?.kill("SIGKILL"); } catch {}
  try { fs.rmSync(workDir, { recursive: true, force: true }); } catch {}
}
process.on("exit", cleanup);
process.on("SIGINT", () => { cleanup(); process.exit(130); });

// Minimal zero-dependency CDP WebSocket client using Node 26 built-in WebSocket.
class CdpClient {
  constructor(wsUrl) {
    this.ws = new WebSocket(wsUrl);
    this.nextId = 1;
    this.pending = new Map();
    this.ready = new Promise((resolve, reject) => {
      this.ws.addEventListener("open", resolve);
      this.ws.addEventListener("error", reject);
    });
    this.ws.addEventListener("message", (ev) => {
      const msg = JSON.parse(ev.data);
      if (msg.id && this.pending.has(msg.id)) {
        const { resolve, reject } = this.pending.get(msg.id);
        this.pending.delete(msg.id);
        if (msg.error) reject(new Error(msg.error.message || JSON.stringify(msg.error)));
        else resolve(msg.result);
      }
    });
  }

  async send(method, params = {}, sessionId = undefined) {
    await this.ready;
    const id = this.nextId++;
    const payload = sessionId ? { id, method, params, sessionId } : { id, method, params };
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject });
      this.ws.send(JSON.stringify(payload));
    });
  }

  close() {
    try { this.ws.close(); } catch {}
  }
}

async function waitForChromeWs(port) {
  for (let i = 0; i < 80; i++) {
    try {
      const res = await fetch(`http://127.0.0.1:${port}/json/version`);
      if (res.ok) {
        const data = await res.json();
        if (data.webSocketDebuggerUrl) return data.webSocketDebuggerUrl;
      }
    } catch {}
    await new Promise((r) => setTimeout(r, 100));
  }
  throw new Error("Timed out waiting for headless Chrome DevTools endpoint.");
}

async function main() {
  const beats = JSON.parse(fs.readFileSync(BEATS_JSON, "utf-8"));
  const plan = buildPlan(beats);
  const totalFrames = Math.ceil(plan.totalDuration * FPS);

  console.log(`==> [render 1/5] Extracting native HiDPI footage frames (${FPS} fps, ${plan.totalDuration.toFixed(2)}s -> ${totalFrames} frames)...`);
  // Keep native 2400x1350 Retina resolution so camera punch-ins stay 1:1 pixel-sharp
  execFileSync("ffmpeg", [
    "-y", "-loglevel", "error", "-i", RAW_MKV,
    "-vf", `fps=${FPS}`,
    "-q:v", "2",
    path.join(srcFramesDir, "f_%05d.jpg"),
  ]);
  const srcCount = fs.readdirSync(srcFramesDir).filter((f) => f.endsWith(".jpg")).length;

  // Start lightweight local asset server
  const mime = {
    ".html": "text/html; charset=utf-8",
    ".js": "application/javascript; charset=utf-8",
    ".json": "application/json; charset=utf-8",
    ".jpg": "image/jpeg",
    ".png": "image/png",
    ".ttf": "font/ttf",
  };

  server = http.createServer((req, res) => {
    const reqPath = (req.url || "/").split("?")[0];
    if (reqPath === "/frames/meta.json") {
      res.writeHead(200, { "Content-Type": "application/json" });
      res.end(JSON.stringify({ fps: FPS, count: srcCount }));
      return;
    }
    let filePath = null;
    if (FONT_MAP[reqPath]) {
      filePath = FONT_MAP[reqPath];
    } else if (reqPath.startsWith("/frames/")) {
      filePath = path.join(srcFramesDir, path.basename(reqPath));
    } else if (reqPath === "/footage/beats.json") {
      filePath = BEATS_JSON;
    } else if (reqPath === "/" || reqPath === "/scene.html") {
      filePath = path.join(PROJ_DIR, "scene.html");
    } else if (reqPath === "/engine.js") {
      filePath = path.join(PROJ_DIR, "engine.js");
    }

    if (!filePath || !fs.existsSync(filePath)) {
      res.writeHead(404);
      res.end("Not found");
      return;
    }
    const ext = path.extname(filePath);
    res.writeHead(200, { "Content-Type": mime[ext] || "application/octet-stream" });
    fs.createReadStream(filePath).pipe(res);
  });

  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  const port = server.address().port;
  const sceneUrl = `http://127.0.0.1:${port}/scene.html`;

  console.log(`==> [render 2/5] Launching headless Chrome (${WORKERS} parallel CDP workers)...`);
  const debugPort = 9222 + Math.floor(Math.random() * 400);
  chromeProc = spawn(CHROME_BIN, [
    "--headless=new",
    "--no-sandbox",
    "--disable-gpu-sandbox",
    "--disable-dev-shm-usage",
    "--disable-background-timer-throttling",
    "--disable-renderer-backgrounding",
    "--disable-backgrounding-occluded-windows",
    "--hide-scrollbars",
    "--mute-audio",
    "--force-device-scale-factor=1",
    "--window-size=1920,1080",
    `--user-data-dir=${chromeProfileDir}`,
    `--remote-debugging-port=${debugPort}`,
    "about:blank",
  ], { stdio: "ignore" });

  const browserWs = await waitForChromeWs(debugPort);
  const cdp = new CdpClient(browserWs);

  // Create worker windows so every worker is foregrounded (never background-throttled)
  const sessions = [];
  for (let w = 0; w < WORKERS; w++) {
    const { targetId } = await cdp.send("Target.createTarget", {
      url: sceneUrl,
      width: 1920,
      height: 1080,
      newWindow: true,
    });
    const { sessionId } = await cdp.send("Target.attachToTarget", { targetId, flatten: true });
    await cdp.send("Emulation.setDeviceMetricsOverride", {
      width: 1920, height: 1080, deviceScaleFactor: 1, mobile: false,
    }, sessionId);
    await cdp.send("Page.enable", {}, sessionId);
    // Wait until fonts + beats.json + initial render are ready
    for (let tries = 0; tries < 100; tries++) {
      const ev = await cdp.send("Runtime.evaluate", {
        expression: "Boolean(window.__ready) && document.fonts.status === 'loaded'",
        returnByValue: true,
      }, sessionId);
      if (ev?.result?.value === true) break;
      await new Promise((r) => setTimeout(r, 50));
    }
    sessions.push(sessionId);
  }

  console.log(`==> [render 3/5] Rendering ${totalFrames} frames at 1920x1080 @ ${FPS}fps...`);
  const tStart = Date.now();
  let nextIdx = 0;
  let doneCount = 0;

  async function workerLoop(sessionId) {
    while (true) {
      const idx = nextIdx++;
      if (idx >= totalFrames) break;
      const t = idx / FPS;
      await cdp.send("Runtime.evaluate", {
        expression: `(async () => { await window.renderAt(${t.toFixed(6)}); document.body.offsetHeight; return true; })()`,
        awaitPromise: true,
        returnByValue: true,
      }, sessionId);
      const { data } = await cdp.send("Page.captureScreenshot", {
        format: "jpeg",
        quality: 96,
      }, sessionId);
      const outName = path.join(outFramesDir, `out_${String(idx + 1).padStart(5, "0")}.jpg`);
      fs.writeFileSync(outName, Buffer.from(data, "base64"));
      doneCount++;
      if (doneCount % 150 === 0 || doneCount === totalFrames) {
        const elapsed = ((Date.now() - tStart) / 1000).toFixed(1);
        console.log(`    ${doneCount}/${totalFrames} frames (${elapsed}s)`);
      }
    }
  }

  await Promise.all(sessions.map((sid) => workerLoop(sid)));
  cdp.close();

  console.log(`==> [render 4/5] Synthesizing synced audio & encoding 1080p${FPS} MP4 + GIF...`);
  const audioPath = path.join(workDir, "audio.m4a");
  execFileSync("python3", [
    path.join(PROJ_DIR, "audio.py"),
    BEATS_JSON,
    plan.totalDuration.toFixed(3),
    audioPath,
  ]);

  const outMp4 = path.join(OUT_DIR, "demo.mp4");
  const outGif = path.join(OUT_DIR, "demo.gif");
  const outSheet = path.join(OUT_DIR, "qa-contact-sheet.png");

  execFileSync("ffmpeg", [
    "-y", "-loglevel", "error",
    "-framerate", String(FPS),
    "-i", path.join(outFramesDir, "out_%05d.jpg"),
    "-i", audioPath,
    "-c:v", "libx264", "-preset", "slow", "-crf", "16", "-pix_fmt", "yuv420p",
    "-c:a", "copy", "-shortest", "-movflags", "+faststart",
    outMp4,
  ]);

  execFileSync("ffmpeg", [
    "-y", "-loglevel", "error",
    "-i", outMp4,
    "-vf", "fps=12,scale=960:-1:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=128:stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=3",
    outGif,
  ]);

  console.log("==> [render 5/5] Generating 3x3 QA contact sheet for visual inspection...");
  const e = plan.events;
  const sampleTs = [
    Math.min(0.60, plan.totalDuration - 0.1),
    (e.summon_recall ?? 1.1) + 0.9,
    (e.action_jump_live ?? 3.6) + 0.8,
    (e.quicklook_sql ?? 7.4) + 0.45,
    (e.action_open_folio ?? 9.5) + 0.95,
    (e.action_open_plain ?? 14.3) + 0.95,
    (e.open_scopes ?? 16.7) + 0.55,
    (e.action_open_terminal ?? 22.1) + 0.85,
    plan.outroStart + 1.6,
  ];
  const sampleInputs = [];
  for (const st of sampleTs) {
    const fidx = Math.max(1, Math.min(totalFrames, Math.round(st * FPS) + 1));
    sampleInputs.push("-i", path.join(outFramesDir, `out_${String(fidx).padStart(5, "0")}.jpg`));
  }
  const fc = [
    "[0:v]scale=640:360[v0]", "[1:v]scale=640:360[v1]", "[2:v]scale=640:360[v2]",
    "[3:v]scale=640:360[v3]", "[4:v]scale=640:360[v4]", "[5:v]scale=640:360[v5]",
    "[6:v]scale=640:360[v6]", "[7:v]scale=640:360[v7]", "[8:v]scale=640:360[v8]",
    "[v0][v1][v2]hstack=inputs=3[r0]",
    "[v3][v4][v5]hstack=inputs=3[r1]",
    "[v6][v7][v8]hstack=inputs=3[r2]",
    "[r0][r1][r2]vstack=inputs=3[out]",
  ].join(";");
  execFileSync("ffmpeg", [
    "-y", "-loglevel", "error",
    ...sampleInputs,
    "-filter_complex", fc,
    "-map", "[out]",
    outSheet,
  ]);

  console.log(`\nRendered:\n  ${outMp4}\n  ${outGif}\n  ${outSheet}`);
  cleanup();
  process.exit(0);
}

main().catch((err) => {
  console.error(err);
  cleanup();
  process.exit(1);
});
