#!/usr/bin/env node
// Step 5a: draw every frame of scene.html in headless Chromium and encode a silent video.
//   node render.js en                -> out/en/frames.mp4 + out/en/sfx.json
//   node render.js en --stills 2.5,8  -> out/en/stills/*.jpg (for checking single moments)
//   node render.js en --sheet 3       -> one still every 3 s (for a contact sheet)
const { chromium } = require("playwright");
const { spawn } = require("child_process");
const fs = require("fs"), path = require("path");

const lang = process.argv[2] || "en";
const opt = (name) => { const i = process.argv.indexOf(name); return i > 0 ? process.argv[i + 1] : null; };
// --dir out/homeless/part1/en and --page story.html select a series part and its drawing
const dir = opt("--dir") ? path.resolve(__dirname, opt("--dir")) : path.join(__dirname, "out", lang);
const pageFile = opt("--page") || "scene.html";
const tl = JSON.parse(fs.readFileSync(path.join(dir, "timeline.json"), "utf8"));

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1080, height: 1920 } });
  page.on("pageerror", (e) => { console.error("page error:", e.message); process.exitCode = 1; });
  await page.goto("file://" + path.join(__dirname, pageFile) + "?render=1");
  await page.evaluate(async (tl) => {
    await Promise.all([900, 800, 500].map((w) => document.fonts.load(`${w} 40px Rubik`, "AБв")));
    await document.fonts.load('40px "Noto Color Emoji"', "👑");
    window.init(tl);
  }, tl);
  const grab = (t) => page.evaluate((t) => { window.draw(t); return document.getElementById("c").toDataURL("image/jpeg", 0.93); }, t)
    .then((u) => Buffer.from(u.split(",")[1], "base64"));

  const stills = opt("--stills"), sheet = opt("--sheet");
  if (stills || sheet) {
    const times = stills ? stills.split(",").map(Number)
      : Array.from({ length: Math.floor(tl.duration / +sheet) + 1 }, (_, i) => +(i * +sheet).toFixed(2));
    fs.mkdirSync(path.join(dir, "stills"), { recursive: true });
    for (const t of times) fs.writeFileSync(path.join(dir, "stills", `t${t.toFixed(2).padStart(6, "0")}.jpg`), await grab(t));
    console.log(`${times.length} stills in ${path.join(dir, "stills")}`);
    await browser.close(); return;
  }

  fs.writeFileSync(path.join(dir, "sfx.json"), JSON.stringify(await page.evaluate(() => window.sfxEvents())));
  const out = path.join(dir, "frames.mp4");
  const ff = spawn("ffmpeg", ["-y", "-v", "error", "-f", "image2pipe", "-framerate", String(tl.fps), "-c:v", "mjpeg", "-i", "-",
    "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p", out], { stdio: ["pipe", "inherit", "inherit"] });
  const t0 = Date.now();
  for (let f = 0; f < tl.frames; f++) {
    const buf = await grab(f / tl.fps);
    if (!ff.stdin.write(buf)) await new Promise((r) => ff.stdin.once("drain", r));
    if (f % 150 === 0) console.log(`frame ${f}/${tl.frames} (${((Date.now() - t0) / 1000).toFixed(0)}s)`);
  }
  ff.stdin.end();
  await new Promise((r) => ff.on("close", r));
  await browser.close();
  console.log(`wrote ${out}`);
})();
