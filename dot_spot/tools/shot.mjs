#!/usr/bin/env node
// Dev helper: screenshots of the real rendering without opening any window.
// It serves a Web export, loads it in headless Chrome (own profile, muted) and saves PNGs.
//
//   godot --headless --path . --export-release "Web" build/web/index.html
//   node tools/shot.mjs <web dir> <out dir> <port> [--size 1280x720] [--wait 6] [--log] name="game args" ...
//
// Each scenario is name="args" (the args go to the game after "--"), optionally followed
// by @step;step... = things to do before the picture is taken:
//   x,y    a tap at that point (page pixels)
//   WxH    save a picture <name>_1.png, _2.png ... and then change the page to that size,
//          as when a folding phone is opened or turned in the middle of a level
// for example
//   l3="--level 3 --no-save"   tap="--level 1 --no-save@230,480"
//   fold="--level 7 --no-save@150,300;1840x2208;904x2316"
// Needs node 22+ and Google Chrome. Uses two ports: <port> (files) and <port>+1 (DevTools).
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { spawn } from "node:child_process";

const [webDir, outDir, portArg, ...rest] = process.argv.slice(2);
if (!webDir || !outDir || !portArg) {
  console.error("usage: shot.mjs <web dir> <out dir> <port> [--size WxH] [--wait s] name=\"args\" ...");
  process.exit(2);
}
const port = Number(portArg);
let size = [1280, 720];
let wait = 6;
let showLog = false;
const scenarios = [];
for (let i = 0; i < rest.length; i++) {
  if (rest[i] === "--size") size = rest[++i].split("x").map(Number);
  else if (rest[i] === "--wait") wait = Number(rest[++i]);
  else if (rest[i] === "--log") showLog = true;
  else {
    const eq = rest[i].indexOf("=");
    let spec = rest[i].slice(eq + 1);
    let taps = [];
    const at = spec.lastIndexOf("@");
    if (at >= 0) {
      taps = spec.slice(at + 1).split(";").map((p) => (p.includes("x") ? { size: p.split("x").map(Number) } : { at: p.split(",").map(Number) }));
      spec = spec.slice(0, at);
    }
    scenarios.push({ name: rest[i].slice(0, eq), args: spec.split(" ").filter(Boolean), taps });
  }
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const MIME = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png", ".pck": "application/octet-stream" };

const index = fs.readFileSync(path.join(webDir, "index.html"), "utf8");
if (!index.includes('"args":[]')) throw new Error('index.html has no "args":[] to replace');
const pages = new Map();
for (const s of scenarios) pages.set(`/shot_${s.name}.html`, index.replace('"args":[]', '"args":' + JSON.stringify(["--", ...s.args])));

const server = http.createServer((req, res) => {
  const url = decodeURIComponent(req.url.split("?")[0]);
  if (pages.has(url)) {
    res.writeHead(200, { "Content-Type": "text/html" });
    return res.end(pages.get(url));
  }
  const file = path.join(webDir, path.normalize(url).replace(/^(\.\.[/\\])+/, ""));
  if (!file.startsWith(path.resolve(webDir)) && !file.startsWith(webDir)) return res.writeHead(403).end();
  fs.readFile(file, (err, data) => {
    if (err) return res.writeHead(404).end();
    res.writeHead(200, { "Content-Type": MIME[path.extname(file)] || "application/octet-stream" });
    res.end(data);
  });
});
await new Promise((r) => server.listen(port, "127.0.0.1", r));

const profile = fs.mkdtempSync(path.join(os.tmpdir(), "shot-chrome-"));
const chrome = spawn("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", [
  "--headless=new", "--mute-audio", "--no-first-run", "--no-default-browser-check", "--hide-scrollbars",
  "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist",
  `--remote-debugging-port=${port + 1}`, `--user-data-dir=${profile}`, `--window-size=${size[0]},${size[1]}`, "about:blank",
], { stdio: "ignore" });

async function devtools(pathname, method = "GET") {
  for (let i = 0; i < 50; i++) {
    try {
      const r = await fetch(`http://127.0.0.1:${port + 1}${pathname}`, { method });
      const text = await r.text();
      try { return JSON.parse(text); } catch { return text; }
    } catch {
      await sleep(200);
    }
  }
  throw new Error("Chrome DevTools did not answer");
}

let failed = false;
try {
  fs.mkdirSync(outDir, { recursive: true });
  for (const s of scenarios) {
    const target = await devtools(`/json/new?${encodeURIComponent(`http://127.0.0.1:${port}/shot_${s.name}.html`)}`, "PUT");
    const ws = new WebSocket(target.webSocketDebuggerUrl);
    await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; });
    let id = 0;
    const pending = new Map();
    const logs = [];
    ws.onmessage = (m) => {
      const msg = JSON.parse(m.data);
      if (msg.id && pending.has(msg.id)) { pending.get(msg.id)(msg.result); pending.delete(msg.id); }
      if (msg.method === "Runtime.consoleAPICalled") logs.push(msg.params.args.map((a) => a.value ?? a.description ?? "").join(" "));
      if (msg.method === "Runtime.exceptionThrown") logs.push("EXCEPTION " + (msg.params.exceptionDetails.exception?.description ?? msg.params.exceptionDetails.text));
    };
    const send = (method, params = {}) => new Promise((r) => { pending.set(++id, r); ws.send(JSON.stringify({ id, method, params })); });
    await send("Runtime.enable");
    await send("Emulation.setDeviceMetricsOverride", { width: size[0], height: size[1], deviceScaleFactor: 1, mobile: false });
    await send("Page.reload");
    await sleep(wait * 1000);
    let part = 0;
    for (const step of s.taps) {
      if (step.size) {
        const before = await send("Page.captureScreenshot", { format: "png" });
        fs.writeFileSync(path.join(outDir, `${s.name}_${++part}.png`), Buffer.from(before.data, "base64"));
        await send("Emulation.setDeviceMetricsOverride", { width: step.size[0], height: step.size[1], deviceScaleFactor: 1, mobile: false });
        await sleep(2500);
        continue;
      }
      const [x, y] = step.at;
      await send("Input.dispatchMouseEvent", { type: "mousePressed", x, y, button: "left", clickCount: 1 });
      await send("Input.dispatchMouseEvent", { type: "mouseReleased", x, y, button: "left", clickCount: 1 });
      await sleep(900);
    }
    const shot = await send("Page.captureScreenshot", { format: "png" });
    const file = path.join(outDir, `${s.name}.png`);
    fs.writeFileSync(file, Buffer.from(shot.data, "base64"));
    const errors = logs.filter((l) => /ERROR|EXCEPTION|SCRIPT/.test(l));
    console.log(`${file}${errors.length ? "\n  " + errors.slice(0, 8).join("\n  ") : ""}`);
    // --log: everything the game printed (test reports, "LOG" lines).
    if (showLog) console.log(logs.filter((l) => !/^\s*$/.test(l)).map((l) => "  | " + l).join("\n"));
    if (errors.length) failed = true;
    ws.close();
    await devtools(`/json/close/${target.id}`);
  }
} finally {
  chrome.kill("SIGKILL");
  server.close();
  await sleep(300);
  fs.rmSync(profile, { recursive: true, force: true });
}
process.exit(failed ? 1 : 0);
