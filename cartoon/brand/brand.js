#!/usr/bin/env node
// Renders the profile pictures, logos and YouTube banners into brand/out/.
const { chromium } = require("playwright");
const fs = require("fs"), path = require("path");
(async () => {
  const out = path.join(__dirname, "out"); fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch(), p = await b.newPage();
  p.on("pageerror", (e) => { console.error(e.message); process.exitCode = 1; });
  await p.goto("file://" + path.join(__dirname, "brand.html"));
  await p.evaluate(async () => { await document.fonts.load("900 40px Rubik", "AБ"); await document.fonts.load("800 40px Rubik", "AБ"); });
  for (const lang of ["en", "ru"]) for (const kind of ["avatar", "wordmark", "banner"]) {
    const url = await p.evaluate(([k, l]) => { window.brand[k](l); return document.getElementById("c").toDataURL("image/png"); }, [kind, lang]);
    const file = path.join(out, `${kind === "wordmark" ? "logo" : kind}-${lang}.png`);
    fs.writeFileSync(file, Buffer.from(url.split(",")[1], "base64")); console.log(file);
  }
  await b.close();
})();
