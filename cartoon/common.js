"use strict";
// Shared drawing kit for the cartoons: helpers, captions, people, camel narrator, cards, frame and preview.
// A page defines TEXT, world(t), cards(t), camelOpts() and sfxEvents(), and may define foreground(t), flashTimes(), dimAt(t).
// screen zones: title chip ~200, cards 290-560, captions ~700, the world below ~800
const W = 1080, H = 1920, HS = 1.22, CAP_Y = 700, FEET = 1610;
const cv = document.getElementById("c"), g = cv.getContext("2d");
let TL = null, L = null, A = {}, S = [], CHUNKS = [];
const INK = "#1B1530", CREAM = "#FFF8EC", GOLD = "#FFD23F", RED = "#F0443A", GREEN = "#2BB673", SKIN = "#F2C29B", GREY = "#6B5E86";
const FONT = (w, s) => `${w} ${s}px Rubik, "Noto Color Emoji", sans-serif`;
const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x));
const lerp = (a, b, k) => a + (b - a) * k;
const prog = (t, t0, d) => t0 == null ? 0 : clamp((t - t0) / d);
const eOut = k => 1 - Math.pow(1 - k, 3);
const eInOut = k => k < .5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2;
const eBack = k => { const c = 1.9; return k <= 0 ? 0 : k >= 1 ? 1 : 1 + (c + 1) * Math.pow(k - 1, 3) + c * Math.pow(k - 1, 2); };
const pop = (t, t0, d = .38) => t0 == null ? 0 : eBack(prog(t, t0, d));
const after = (t, t0) => t0 != null && t >= t0;
function rng(seed) { seed = Math.imul(seed ^ 0x9E3779B9, 2654435761) >>> 0; return () => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed / 4294967296; }; }
const hash = i => { const x = Math.sin(i * 12.9898 + 78.233) * 43758.5453; return x - Math.floor(x); };
function hex(c) { const n = parseInt(c.slice(1), 16); return [n >> 16, (n >> 8) & 255, n & 255]; }
function mix(c1, c2, k) { const a = hex(c1), b = hex(c2); return `rgb(${a.map((v, i) => Math.round(lerp(v, b[i], k))).join(",")})`; }
function rr(x, y, w, h, r) { g.beginPath(); g.roundRect(x, y, w, h, r); }
function text(s, x, y, size, color, o = {}) {
  g.font = FONT(o.weight || 900, size); g.textAlign = o.align || "left"; g.textBaseline = "middle";
  if (o.stroke) { g.lineJoin = "round"; g.lineWidth = o.stroke; g.strokeStyle = o.strokeColor || INK; g.strokeText(s, x, y); }
  g.fillStyle = color; g.fillText(s, x, y);
}
function fitSize(s, size, maxW, weight = 900) { g.font = FONT(weight, size); const w = g.measureText(s).width; return w > maxW ? size * maxW / w : size; }
function chip(label, x, y, color = GOLD, size = 34, align = "left", ink = INK) {
  g.font = FONT(900, size);
  const w = g.measureText(label).width + size * 1.1, h = size * 1.6, x0 = align === "center" ? x - w / 2 : x;
  rr(x0, y, w, h, h / 2); g.fillStyle = color; g.fill(); g.lineWidth = 5; g.strokeStyle = INK; g.stroke();
  text(label, x0 + w / 2, y + h / 2 + 2, size, ink, { align: "center" });
  return w;
}
function emoji(e, x, y, size) { g.font = `${size}px "Noto Color Emoji"`; g.textAlign = "center"; g.textBaseline = "middle"; g.fillText(e, x, y); }
// a card that pops in at t0 and lifts away at t1; body(w, h) draws at the card origin
function card(t, t0, t1, x, y, w, h, header, body, headerColor = GOLD) {
  if (t0 == null || t < t0 || t > t1 + .3) return;
  const k = pop(t, t0), out = eInOut(prog(t, t1, .3));
  g.save(); g.translate(x + w / 2, y + h / 2 - out * 60); g.scale(lerp(.6, 1, k), lerp(.6, 1, k));
  g.globalAlpha = clamp(k * 1.5) * (1 - out); g.translate(-w / 2, -h / 2);
  rr(10, 12, w, h, 30); g.fillStyle = "rgba(27,21,48,.55)"; g.fill();
  rr(0, 0, w, h, 30); g.fillStyle = CREAM; g.fill(); g.lineWidth = 7; g.strokeStyle = INK; g.stroke();
  if (header) chip(header, 26, -30, headerColor, 34, "left", headerColor === RED ? "#fff" : INK);
  body(w, h); g.restore();
}
// two lines of text next to an emoji, the usual card body
function cardRow(w, e, big, small, bigColor = INK) {
  emoji(e, 78, small ? 108 : 118, 78);
  text(big, 145, small ? 96 : 120, fitSize(big, 62, w - 175), bigColor);
  if (small) text(small, 147, 160, fitSize(small, 34, w - 175, 800), GREY, { weight: 800 });
}
function stamp(label, x, y, k, color = RED, size = 64, rot = -.14) {
  if (k <= 0) return;
  g.save(); g.translate(x, y); g.rotate(rot); g.scale(lerp(2.3, 1, k), lerp(2.3, 1, k)); g.globalAlpha *= clamp(k * 2);
  const sz = fitSize(label, size, 420); g.font = FONT(900, sz); const w = g.measureText(label).width + 70;
  rr(-w / 2, -sz * .85, w, sz * 1.7, 16); g.fillStyle = "rgba(255,248,236,.92)"; g.fill(); g.lineWidth = 10; g.strokeStyle = color; g.stroke();
  text(label, 0, 4, sz, color, { align: "center" }); g.restore();
}

// ================================================================ timeline + captions
function init(tl) {
  TL = tl; L = TEXT[tl.lang]; A = tl.anchors; S = tl.scenes;
  CHUNKS = []; let cur = null;
  tl.words.forEach((w, i) => {
    const prev = tl.words[i - 1];
    const len = cur ? cur.words.reduce((n, x) => n + x.show.length + 1, 0) : 0;
    if (!cur || w.scene !== prev.scene || /[.!?,:…»”—]$/.test(prev.show) || len + w.show.length > 18 || w.t0 - prev.t1 > .45) { cur = { words: [] }; CHUNKS.push(cur); }
    cur.words.push(w);
  });
  CHUNKS.forEach(c => { c.t0 = c.words[0].t0; });
  CHUNKS.forEach((c, i) => { const n = CHUNKS[i + 1]; c.t1 = n ? Math.min(n.t0, c.words.at(-1).t1 + .7) : c.words.at(-1).t1 + 1.2; });
}
const sc = i => S[i];
const sceneAt = t => { let i = 0; while (i < S.length - 1 && t >= S[i + 1].t0) i++; return i; };
function captions(t) {
  const c = CHUNKS.find(c => t >= c.t0 - .05 && t < c.t1); if (!c) return;
  const k = pop(t, c.t0 - .05, .25), maxW = 980;
  let size = 84; g.font = FONT(900, size);
  const full = c.words.reduce((s, w) => s + g.measureText(w.show).width, 0) + (g.measureText(" ").width + 16) * (c.words.length - 1);
  if (full > maxW && full * 68 / 84 <= maxW) { size = Math.floor(84 * maxW / full); g.font = FONT(900, size); }
  const space = g.measureText(" ").width + 16 * size / 84;
  const lines = [[]]; let lw = 0;
  c.words.forEach(w => { const ww = g.measureText(w.show).width; if (lines.at(-1).length && lw + space + ww > maxW) { lines.push([]); lw = 0; } lines.at(-1).push({ w, ww }); lw += (lw ? space : 0) + ww; });
  const lh = size * 1.12, y0 = CAP_Y - (lines.length - 1) * lh / 2;
  g.save(); g.translate(540, y0); g.scale(lerp(.7, 1, k), lerp(.7, 1, k)); g.translate(-540, -y0);
  lines.forEach((ln, li) => {
    const total = ln.reduce((s, x) => s + x.ww, 0) + space * (ln.length - 1);
    let x = 540 - total / 2; const y = y0 + li * lh;
    ln.forEach(({ w, ww }) => {
      const now = t >= w.t0 - .03 && t < w.t1 + .05, s = now ? 1 + .08 * Math.sin(prog(t, w.t0, .18) * Math.PI) : 1;
      g.save(); g.translate(x + ww / 2, y); g.scale(s, s);
      text(w.show, 0, 0, size, now ? GOLD : "#fff", { align: "center", stroke: 18 }); g.restore(); x += ww + space;
    });
  });
  g.restore();
}

// ================================================================ people (from story.html, plus smock, mustache and hats)
function limb(x, y, a, len, w, color) {
  const ex = x + Math.sin(a) * len, ey = y + Math.cos(a) * len;
  g.lineCap = "round"; g.strokeStyle = INK; g.lineWidth = w + 12; g.beginPath(); g.moveTo(x, y); g.lineTo(ex, ey); g.stroke();
  g.strokeStyle = color; g.lineWidth = w; g.beginPath(); g.moveTo(x, y); g.lineTo(ex, ey); g.stroke();
  return [ex, ey];
}
function person(x, y, o) {
  const s = (o.s || 1) * HS;
  g.save(); g.translate(x, y); g.scale(o.flip ? -s : s, s); g.lineJoin = "round";
  const hipY = -230, legLen = 215, sw = o.walk != null ? Math.sin(o.walk) * .38 : 0;
  [[-26, -sw], [26, sw]].forEach(([hx, a]) => {
    const [fx, fy] = limb(hx, hipY, a, legLen, 50, o.pants || "#3A4A6B");
    g.beginPath(); g.ellipse(fx + 8, fy + 6, 34, 17, 0, 0, 7); g.fillStyle = o.shoes || "#2A2230"; g.fill(); g.lineWidth = 5; g.strokeStyle = INK; g.stroke();
  });
  const top = -430, th = 215;
  const arm = (sx, dir, [a1, a2]) => {
    const [ex, ey] = limb(sx, top + 25, dir * a1, 105, 40, o.sleeve || o.top || "#7A8B5A");
    const [hx, hy] = limb(ex, ey, dir * a2, 100, 38, o.sleeve || o.top || "#7A8B5A");
    g.beginPath(); g.arc(hx, hy, 24, 0, 7); g.fillStyle = o.skin || SKIN; g.fill(); g.lineWidth = 5; g.strokeStyle = INK; g.stroke();
    return [hx, hy];
  };
  const sL = o.walk != null ? [-sw * .8 + .12, -sw * .5 + .1] : (o.armL || [.15, .1]);
  const sR = o.walk != null && !o.armR ? [sw * .8 + .12, sw * .5 + .1] : (o.armR || [.15, .1]);
  if (o.outfit === "smock") { rr(-94, top + 40, 188, th + 40, 26); g.fillStyle = o.top; g.fill(); g.lineWidth = 7; g.strokeStyle = INK; g.stroke(); }
  rr(-86, top, 172, th, 42); g.fillStyle = o.top || "#7A8B5A"; g.fill(); g.lineWidth = 7; g.strokeStyle = INK; g.stroke();
  if (o.outfit === "smock") {
    g.fillStyle = INK; for (let b = 0; b < 4; b++) { g.beginPath(); g.arc(0, top + 60 + b * 52, 6, 0, 7); g.fill(); }
    g.fillStyle = "#fff"; g.beginPath(); g.moveTo(-36, top); g.lineTo(0, top + 40); g.lineTo(36, top); g.fill(); g.lineWidth = 4; g.stroke();
    rr(26, top + 120, 44, 40, 6); g.lineWidth = 4; g.stroke(); // pocket
  } else if (o.outfit === "suit") {
    g.fillStyle = "#fff"; g.beginPath(); g.moveTo(-26, top); g.lineTo(0, top + 90); g.lineTo(26, top); g.fill();
    g.fillStyle = o.tie || RED; g.beginPath(); g.moveTo(-9, top + 8); g.lineTo(9, top + 8); g.lineTo(12, top + 90); g.lineTo(0, top + 110); g.lineTo(-12, top + 90); g.fill(); g.lineWidth = 3; g.stroke();
    g.lineWidth = 5; g.beginPath(); g.moveTo(-40, top); g.lineTo(-8, top + 120); g.moveTo(40, top); g.lineTo(8, top + 120); g.stroke();
  } else if (o.outfit === "uniform") {
    g.fillStyle = GOLD; for (let b = 0; b < 3; b++) { g.beginPath(); g.arc(0, top + 50 + b * 50, 8, 0, 7); g.fill(); g.lineWidth = 3; g.stroke(); }
    g.fillStyle = INK; g.fillRect(-86, top + th - 50, 172, 16);
  } else if (o.outfit === "stripes") {
    g.save(); rr(-86, top, 172, th, 42); g.clip(); g.fillStyle = o.stripe || "#fff";
    for (let yy = top + 22; yy < top + th; yy += 44) g.fillRect(-90, yy, 180, 20); g.restore();
    rr(-86, top, 172, th, 42); g.lineWidth = 7; g.strokeStyle = INK; g.stroke();
  } else if (o.outfit === "coat") {
    g.fillStyle = o.top; g.beginPath(); g.moveTo(-86, top + th - 40); g.lineTo(-96, top + th + 120); g.lineTo(96, top + th + 120); g.lineTo(86, top + th - 40); g.closePath(); g.fill(); g.lineWidth = 7; g.stroke();
    g.lineWidth = 5; g.beginPath(); g.moveTo(0, top + 40); g.lineTo(0, top + th + 118); g.stroke();
    g.fillStyle = o.shirt || "#8FD3E8"; g.beginPath(); g.moveTo(-30, top); g.lineTo(0, top + 60); g.lineTo(30, top); g.fill(); g.lineWidth = 4; g.stroke();
    rr(30, top + 70, 40, 34, 6); g.lineWidth = 4; g.stroke(); g.fillStyle = "#3A7BD5"; g.fillRect(40, top + 62, 6, 26);
  } else if (o.outfit === "dress") {
    g.fillStyle = o.top; g.beginPath(); g.moveTo(-86, top + th - 30); g.lineTo(-120, top + th + 150); g.lineTo(120, top + th + 150); g.lineTo(86, top + th - 30); g.closePath(); g.fill(); g.lineWidth = 7; g.stroke();
  }
  const hL = arm(-80, -1, sL), hR = arm(80, 1, sR);
  if (o.hold) o.hold(hL, hR);
  rr(-22, top - 40, 44, 50, 10); g.fillStyle = o.skin || SKIN; g.fill(); g.lineWidth = 6; g.strokeStyle = INK; g.stroke();
  head(0, top - 100, o);
  g.restore();
}
function head(x, y, o) {
  const skin = o.skin || SKIN, e = o.expr || "neutral", lk = o.look || 0;
  g.save(); g.translate(x, y);
  [-1, 1].forEach(d => { g.beginPath(); g.ellipse(d * 80, 6, 16, 22, 0, 0, 7); g.fillStyle = skin; g.fill(); g.lineWidth = 5; g.strokeStyle = INK; g.stroke(); });
  g.beginPath(); g.ellipse(0, 0, 82, 90, 0, 0, 7); g.fillStyle = skin; g.fill(); g.lineWidth = 7; g.stroke();
  const hc = o.hair || "#3B2A20"; g.fillStyle = hc; g.lineWidth = 6; g.strokeStyle = INK;
  const st = o.style || "neat";
  if (st === "neat" || st === "bowler") { g.beginPath(); g.moveTo(-84, -5); g.bezierCurveTo(-92, -110, 92, -120, 84, -5); g.quadraticCurveTo(30, -60, -30, -50); g.quadraticCurveTo(-70, -40, -84, -5); g.fill(); g.stroke(); }
  if (st === "curly") { for (let i = 0; i < 9; i++) { const a = Math.PI + i / 8 * Math.PI; g.beginPath(); g.arc(Math.cos(a) * 78, Math.sin(a) * 82 - 8, 26, 0, 7); g.fill(); g.stroke(); } }
  if (st === "bun") { g.beginPath(); g.arc(0, -96, 34, 0, 7); g.fill(); g.stroke(); g.beginPath(); g.moveTo(-86, 10); g.bezierCurveTo(-96, -118, 96, -118, 86, 10); g.quadraticCurveTo(0, -50, -86, 10); g.fill(); g.stroke(); }
  if (st === "bowler") {
    g.fillStyle = o.hatColor || "#1E1E26"; g.beginPath(); g.ellipse(0, -52, 104, 18, 0, 0, 7); g.fill(); g.stroke();
    g.beginPath(); g.moveTo(-64, -56); g.bezierCurveTo(-68, -150, 68, -150, 64, -56); g.closePath(); g.fill(); g.stroke();
  }
  if (st === "ladyhat") {
    g.beginPath(); g.moveTo(-86, 10); g.bezierCurveTo(-96, -118, 96, -118, 86, 10); g.quadraticCurveTo(0, -50, -86, 10); g.fill(); g.stroke();
    g.fillStyle = o.hatColor || "#7A3B6A"; g.beginPath(); g.ellipse(0, -66, 140, 26, -.06, 0, 7); g.fill(); g.stroke();
    g.beginPath(); g.ellipse(0, -86, 74, 44, 0, Math.PI, 0); g.fill(); g.stroke();
    g.fillStyle = "#FF8FB1"; g.beginPath(); g.arc(50, -92, 18, 0, 7); g.fill(); g.lineWidth = 3; g.stroke();
  }
  if (st === "beanie") {
    g.fillStyle = o.hatColor || "#2A2A36"; g.beginPath(); g.moveTo(-86, -20); g.bezierCurveTo(-92, -130, 92, -130, 86, -20); g.closePath(); g.fill(); g.stroke();
    rr(-90, -42, 180, 34, 14); g.fill(); g.stroke();
  }
  if (st === "cowboy") {
    g.beginPath(); g.moveTo(-84, -5); g.bezierCurveTo(-92, -110, 92, -120, 84, -5); g.quadraticCurveTo(30, -60, -30, -50); g.quadraticCurveTo(-70, -40, -84, -5); g.fill(); g.stroke();
    g.fillStyle = o.hatColor || "#B07A3E"; g.beginPath(); g.moveTo(-150, -62); g.quadraticCurveTo(-120, -40, 0, -46); g.quadraticCurveTo(120, -40, 150, -62); g.quadraticCurveTo(110, -20, 0, -24); g.quadraticCurveTo(-110, -20, -150, -62); g.fill(); g.stroke();
    g.beginPath(); g.moveTo(-66, -44); g.bezierCurveTo(-76, -150, -20, -120, 0, -136); g.bezierCurveTo(20, -120, 76, -150, 66, -44); g.closePath(); g.fill(); g.stroke();
    g.fillStyle = "#6A3E1E"; g.fillRect(-64, -62, 128, 14);
  }
  if (st === "short") { g.beginPath(); g.moveTo(-82, -20); g.bezierCurveTo(-86, -108, 86, -108, 82, -20); g.quadraticCurveTo(0, -70, -82, -20); g.fill(); g.stroke(); }
  if (o.mirror) { g.fillStyle = "#DDE6F0"; g.beginPath(); g.arc(0, -78, 30, 0, 7); g.fill(); g.lineWidth = 5; g.stroke(); g.beginPath(); g.arc(-6, -84, 9, 0, 7); g.fillStyle = "#fff"; g.fill(); g.lineWidth = 6; }
  if (st === "cap" || st === "kepi") {
    g.fillStyle = o.capColor || "#23305A"; g.beginPath(); g.moveTo(-80, -30); g.lineTo(-70, -128); g.lineTo(70, -128); g.lineTo(80, -30); g.closePath(); g.fill(); g.stroke();
    g.beginPath(); g.ellipse(36, -30, 74, 15, 0, 0, 7); g.fillStyle = "#14193A"; g.fill(); g.stroke();
    g.fillStyle = st === "kepi" ? RED : GOLD; g.fillRect(-76, -70, 152, 14); g.fillStyle = GOLD; g.beginPath(); g.arc(0, -96, 13, 0, 7); g.fill(); g.lineWidth = 3; g.stroke();
  }
  g.lineWidth = 6; g.strokeStyle = INK; g.lineCap = "round";
  const eyeY = -10;
  if (e === "sleep") { [-32, 32].forEach(ex => { g.beginPath(); g.arc(ex, eyeY, 16, .15 * Math.PI, .85 * Math.PI); g.stroke(); }); }
  else {
    const big = e === "wow" ? 1.25 : 1;
    [-32, 32].forEach(ex => { g.beginPath(); g.ellipse(ex, eyeY, 18 * big, 22 * big, 0, 0, 7); g.fillStyle = "#fff"; g.fill(); g.lineWidth = 5; g.stroke(); g.beginPath(); g.arc(ex + lk * 7, eyeY + 2 - (o.lookUp || 0) * 8, 9, 0, 7); g.fillStyle = INK; g.fill(); });
    if (e === "sly") { g.fillStyle = skin; [-32, 32].forEach(ex => { g.fillRect(ex - 22, eyeY - 30, 44, 22); }); g.lineWidth = 6; [-32, 32].forEach(ex => { g.beginPath(); g.moveTo(ex - 20, eyeY - 8); g.lineTo(ex + 20, eyeY - 8); g.stroke(); }); }
  }
  if (o.mask) { g.fillStyle = "#15121E"; g.beginPath(); g.moveTo(-84, -30); g.quadraticCurveTo(0, -46, 84, -30); g.lineTo(84, 8); g.quadraticCurveTo(0, -2, -84, 8); g.closePath(); g.fill();
    [-32, 32].forEach(ex => { g.beginPath(); g.ellipse(ex, eyeY, 16, 14, 0, 0, 7); g.fillStyle = "#fff"; g.fill(); g.beginPath(); g.arc(ex + lk * 6, eyeY + 1, 8, 0, 7); g.fillStyle = INK; g.fill(); }); }
  if (o.glasses) { g.lineWidth = 5; g.strokeStyle = INK; [-32, 32].forEach(ex => { g.beginPath(); g.arc(ex, eyeY, 26, 0, 7); g.stroke(); }); g.beginPath(); g.moveTo(-6, eyeY); g.lineTo(6, eyeY); g.stroke(); }
  g.lineWidth = 7; g.beginPath();
  const up = e === "wow" ? -14 : e === "happy" ? -4 : 0, inner = e === "sad" || e === "worried" ? -12 : e === "angry" || e === "sly" ? 10 : 0;
  g.moveTo(-50, eyeY - 38 + up); g.lineTo(-16, eyeY - 38 + up + inner);
  g.moveTo(50, eyeY - 38 + up); g.lineTo(16, eyeY - 38 + up + inner);
  g.stroke();
  g.lineWidth = 5; g.beginPath(); g.arc(0, 22, 9, .2, Math.PI - .2); g.stroke();
  g.lineWidth = 6; g.beginPath();
  if (e === "happy") { g.moveTo(-30, 48); g.quadraticCurveTo(0, 82, 30, 48); g.closePath(); g.fillStyle = "#5A1E2E"; g.fill(); g.stroke(); }
  else if (e === "wow") { g.ellipse(0, 60, 14, 18, 0, 0, 7); g.fillStyle = "#5A1E2E"; g.fill(); g.stroke(); }
  else if (e === "sad" || e === "worried") { g.moveTo(-24, 62); g.quadraticCurveTo(0, 46, 24, 62); g.stroke(); }
  else if (e === "angry") { g.moveTo(-22, 58); g.lineTo(22, 58); g.stroke(); }
  else if (e === "sly") { g.moveTo(-24, 56); g.quadraticCurveTo(6, 66, 30, 46); g.stroke(); }
  else if (e === "sleep") { g.ellipse(0, 56, 8, 6, 0, 0, 7); g.stroke(); }
  else { g.moveTo(-20, 54); g.quadraticCurveTo(0, 64, 20, 54); g.stroke(); }
  if (o.mustache) {
    g.fillStyle = hc; g.beginPath(); g.moveTo(0, 36); g.bezierCurveTo(-22, 22, -52, 28, -62, 50); g.bezierCurveTo(-42, 42, -20, 48, 0, 44);
    g.bezierCurveTo(20, 48, 42, 42, 62, 50); g.bezierCurveTo(52, 28, 22, 22, 0, 36); g.fill(); g.lineWidth = 3; g.strokeStyle = INK; g.stroke();
  }
  g.restore();
}
const P = (base, extra) => Object.assign({}, base, extra);
function sparkle(x, y, t, s = 1) { const k = .6 + .4 * Math.sin(t * 9); g.save(); g.translate(x, y); g.rotate(t * 2); g.scale(s * k, s * k); g.fillStyle = "#fff"; g.beginPath(); for (let i = 0; i < 8; i++) { const a = i / 8 * Math.PI * 2, r = i % 2 ? 8 : 36; g.lineTo(Math.cos(a) * r, Math.sin(a) * r); } g.fill(); g.restore(); }
function clock(x, y, r, t, t0) {
  g.beginPath(); g.arc(x, y, r, 0, 7); g.fillStyle = "#fff"; g.fill(); g.lineWidth = 6; g.strokeStyle = INK; g.stroke();
  for (let i = 0; i < 12; i++) { const a = i / 12 * Math.PI * 2; g.fillStyle = INK; g.fillRect(x + Math.cos(a) * r * .78 - 3, y + Math.sin(a) * r * .78 - 3, 6, 6); }
  const spin = eInOut(prog(t, t0, 1.6)) * Math.PI * 2 * 2;
  g.lineCap = "round"; g.lineWidth = 7; g.beginPath(); g.moveTo(x, y); g.lineTo(x + Math.sin(spin / 12 * 2) * r * .45, y - Math.cos(spin / 12 * 2) * r * .45); g.stroke();
  g.lineWidth = 5; g.strokeStyle = RED; g.beginPath(); g.moveTo(x, y); g.lineTo(x + Math.sin(spin * 2) * r * .7, y - Math.cos(spin * 2) * r * .7); g.stroke();
}
function followButton(t) {
  if (!after(t, A.follow)) return;
  const k = pop(t, A.follow, .45), pulse = 1 + Math.sin((t - A.follow) * 8) * .04;
  g.save(); g.translate(540, 410); g.scale(k * pulse, k * pulse);
  g.font = FONT(900, 64); const w = g.measureText("+ " + L.follow).width + 120;
  rr(-w / 2 + 8, -58 + 10, w, 116, 58); g.fillStyle = "rgba(0,0,0,.4)"; g.fill();
  rr(-w / 2, -58, w, 116, 58); g.fillStyle = RED; g.fill(); g.lineWidth = 8; g.strokeStyle = INK; g.stroke();
  text("+ " + L.follow, 0, 4, 64, "#fff", { align: "center" });
  const tap = (t - A.follow - .5) % 1.2;
  if (t > A.follow + .5) emoji("👆", w / 2 - 40, 96 - Math.max(0, Math.sin(tap / 1.2 * Math.PI * 2)) * 20, 90);
  g.restore();
}
function titleChip(t) {
  const tk = pop(t, .15, .5);
  g.save(); g.translate(540, 200); g.scale(tk, tk);
  g.font = FONT(900, 46); const tw = Math.min(g.measureText(L.title).width + 70, 980);
  rr(-tw / 2 + 6, -42 + 8, tw, 84, 42); g.fillStyle = "rgba(0,0,0,.35)"; g.fill();
  rr(-tw / 2, -42, tw, 84, 42); g.fillStyle = INK; g.fill(); g.lineWidth = 5; g.strokeStyle = GOLD; g.stroke();
  text(L.title, 0, 3, fitSize(L.title, 46, tw - 60), GOLD, { align: "center" });
  g.restore();
}

function calendar(x, y, label, num) {
  rr(x - 52, y - 54, 104, 112, 14); g.fillStyle = "#fff"; g.fill(); g.lineWidth = 6; g.strokeStyle = INK; g.stroke();
  g.save(); rr(x - 52, y - 54, 104, 112, 14); g.clip(); g.fillStyle = RED; g.fillRect(x - 52, y - 54, 104, 32); g.restore();
  rr(x - 52, y - 54, 104, 112, 14); g.lineWidth = 6; g.stroke();
  text(label, x, y - 37, fitSize(label, 22, 90), "#fff", { align: "center" }); text(num, x, y + 18, fitSize(num, 56, 90), INK, { align: "center" });
}
// a big round "?" badge
function qBadge(t, t0, t1, x, y, r = 80) {
  const k = pop(t, t0, .5) * (1 - prog(t, t1 - .3, .3)); if (k <= 0) return;
  g.save(); g.translate(x, y + Math.sin(t * 4) * 10); g.rotate(Math.sin(t * 3) * .12); g.scale(k, k);
  g.beginPath(); g.arc(0, 0, r, 0, 7); g.fillStyle = GOLD; g.fill(); g.lineWidth = 7; g.strokeStyle = INK; g.stroke();
  text("?", 0, r * .1, r * 1.5, INK, { align: "center" }); g.restore();
}
function stars(t, n = 90, yMax = H) {
  for (let i = 0; i < n; i++) { const x = hash(i) * W, y = hash(i + 500) * yMax, tw = .5 + .5 * Math.sin(t * 3 + i);
    g.globalAlpha = .35 + .65 * tw; g.fillStyle = "#fff"; g.beginPath(); g.arc(x, y, 1.5 + hash(i + 900) * 3, 0, 7); g.fill(); }
  g.globalAlpha = 1;
}

// ================================================================ camel narrator (from scene.html)
// o: hops [[t, n]], wows / sads / looks [[from, to]], hat "beret" | "mask" | "astro", gum (blows a bubble when quiet)
function camel(t, mouth, o = {}) {
  const bob = Math.sin(t * 2.4) * 5;
  let jump = 0;
  (o.hops || []).forEach(([t0, n = 1]) => { if (t0 == null) return; for (let i = 0; i < n; i++) { const d = t - t0 - i * .45; if (d > 0 && d < .45) jump = Math.max(jump, Math.sin(d / .45 * Math.PI) * 70); } });
  const inWin = list => (list || []).some(([a, b]) => a != null && b != null && t > a && t < b) ? 1 : 0;
  const wow = inWin(o.wows), sad = inWin(o.sads), look = inWin(o.looks);
  g.save(); g.translate(190, 1700 - jump + bob * .3); g.scale(.82, .82);
  const B = "#D9A05B", BD = "#B97F3E";
  g.lineWidth = 7; g.strokeStyle = INK; g.lineJoin = "round";
  [[-110, BD], [-60, BD], [55, B], [100, B]].forEach(([x, c], i) => { const sw = Math.sin(t * 2.4 + i) * (jump > 1 ? 10 : 2); rr(x - 17 + sw, 40, 34, 170, 16); g.fillStyle = c; g.fill(); g.stroke(); });
  g.beginPath(); g.ellipse(0, 20, 175, 95, 0, 0, 7); g.fillStyle = B; g.fill(); g.stroke();
  g.beginPath(); g.ellipse(-25, -55, 95, 75, 0, Math.PI, 0); g.fill(); g.stroke();
  g.beginPath(); g.ellipse(-25, -45, 80, 30, 0, Math.PI * 1.05, Math.PI * 1.95); g.strokeStyle = "rgba(255,255,255,.35)"; g.lineWidth = 6; g.stroke();
  g.strokeStyle = INK; g.lineWidth = 7;
  g.beginPath(); g.moveTo(-170, 10); g.quadraticCurveTo(-205, 50 + Math.sin(t * 4) * 12, -190, 100); g.stroke();
  g.save(); g.translate(130, -10); g.rotate(-.15 + Math.sin(t * 1.3) * .03);
  g.beginPath(); g.moveTo(-40, 30); g.quadraticCurveTo(-10, -120, 40, -200); g.lineTo(100, -185); g.quadraticCurveTo(50, -90, 55, 40); g.closePath(); g.fillStyle = B; g.fill(); g.stroke();
  g.beginPath(); g.moveTo(-28, -40); g.quadraticCurveTo(20, -10, 62, -40); g.lineTo(62, -10); g.quadraticCurveTo(20, 20, -30, -10); g.closePath(); g.fillStyle = "#E8414B"; g.fill(); g.stroke();
  g.beginPath(); g.moveTo(40, -20); g.lineTo(70, 60 + Math.sin(t * 5) * 6); g.lineTo(40, 64); g.closePath(); g.fill(); g.stroke();
  g.translate(70, -215); g.rotate(.15 + (look ? -.12 : 0) + Math.sin(t * 2.1) * .04);
  g.beginPath(); g.ellipse(-6, -30, 22, 14, -.5, 0, 7); g.fillStyle = BD; g.fill(); g.stroke();
  g.beginPath(); g.ellipse(25, 0, 82, 58, 0, 0, 7); g.fillStyle = B; g.fill(); g.stroke();
  if (o.hat === "beret") {
    g.save(); g.translate(14, -50); g.rotate(-.22);
    g.beginPath(); g.ellipse(0, 0, 70, 26, 0, 0, 7); g.fillStyle = "#1E1E2E"; g.fill(); g.stroke();
    g.beginPath(); g.moveTo(0, -24); g.lineTo(4, -40); g.lineWidth = 6; g.stroke(); g.restore();
  }
  if (o.hat === "beanie") {
    g.save(); g.translate(18, -44); g.rotate(-.12);
    g.beginPath(); g.moveTo(-70, 10); g.bezierCurveTo(-74, -80, 74, -80, 70, 10); g.closePath(); g.fillStyle = "#2A2A36"; g.fill(); g.stroke();
    rr(-76, -6, 152, 28, 12); g.fill(); g.stroke(); g.restore();
  }
  g.lineWidth = 7;
  g.beginPath(); g.ellipse(88, 18, 48, 42, 0, 0, 7); g.fillStyle = B; g.fill(); g.stroke();
  g.beginPath(); g.ellipse(112, 4, 7, 5, .6, 0, 7); g.fillStyle = INK; g.fill();
  const m = clamp(mouth);
  g.beginPath(); g.ellipse(92, 40, 26 + m * 4, 3 + m * 17, 0, 0, 7); g.fillStyle = "#5A1E2E"; g.fill(); g.lineWidth = 5; g.stroke();
  if (m > .3) { g.beginPath(); g.ellipse(92, 48 + m * 4, 14, 6 * m, 0, 0, 7); g.fillStyle = "#FF7A8A"; g.fill(); }
  const blink = (t % 3.3) < .12 || (t % 7.1) > 6.98, eh = blink ? 3 : 30 + wow * 8;
  g.beginPath(); g.ellipse(30, -8, 26 + wow * 5, eh, 0, 0, 7); g.fillStyle = "#fff"; g.fill(); g.lineWidth = 5; g.stroke();
  if (!blink) { g.beginPath(); g.arc(36 + look * 6, -10 - look * 10, 12, 0, 7); g.fillStyle = INK; g.fill(); g.beginPath(); g.arc(40 + look * 6, -15 - look * 10, 4, 0, 7); g.fillStyle = "#fff"; g.fill(); }
  if (o.hat === "mask") { // a burglar's eye mask
    g.beginPath(); g.moveTo(-14, -30); g.quadraticCurveTo(30, -48, 76, -30); g.lineTo(80, 8); g.quadraticCurveTo(30, 0, -14, 10); g.closePath();
    g.save(); g.clip(); g.fillStyle = "#15121E"; g.fillRect(-20, -50, 110, 64); g.restore();
    g.beginPath(); g.ellipse(30, -8, 20, 15, 0, 0, 7); g.fillStyle = "#fff"; g.fill();
    if (!blink) { g.beginPath(); g.arc(36 + look * 6, -8 - look * 6, 10, 0, 7); g.fillStyle = INK; g.fill(); }
    g.beginPath(); g.moveTo(-16, -12); g.lineTo(-40, -22); g.moveTo(-16, -4); g.lineTo(-38, 6); g.lineWidth = 8; g.strokeStyle = "#15121E"; g.stroke(); g.strokeStyle = INK;
  }
  g.beginPath(); g.lineWidth = 7; g.lineCap = "round"; g.moveTo(8, -48 - wow * 14 + sad * 4); g.lineTo(52, -50 - wow * 14 - sad * 14); g.stroke();
  g.beginPath(); g.ellipse(60, 16, 14, 8, 0, 0, 7); g.fillStyle = "rgba(255,110,110,.4)"; g.fill();
  if (o.gum) { // a pink bubble grows while the camel is quiet
    const q = TL.env.slice(Math.max(0, Math.floor((t - .5) * TL.fps)), Math.floor(t * TL.fps) + 1);
    const quiet = q.length && Math.max(...q) < .15, ph = (t * .9) % 1, r = quiet ? 14 + ph * 46 : 10;
    g.beginPath(); g.arc(126, 44, r, 0, 7); g.fillStyle = "#FF8FC8"; g.fill(); g.lineWidth = 5; g.stroke();
    g.beginPath(); g.arc(120 - r * .3, 38 - r * .3, r * .25, 0, 7); g.fillStyle = "rgba(255,255,255,.6)"; g.fill();
  }
  if (o.hat === "astro") { // a glass helmet
    g.beginPath(); g.arc(40, 0, 150, 0, 7); g.fillStyle = "rgba(190,230,255,.18)"; g.fill(); g.lineWidth = 8; g.strokeStyle = "#E8F4FF"; g.stroke();
    g.lineWidth = 4; g.strokeStyle = INK; g.stroke();
    g.beginPath(); g.arc(40, 0, 122, Math.PI * 1.1, Math.PI * 1.35); g.strokeStyle = "rgba(255,255,255,.8)"; g.lineWidth = 10; g.stroke();
  }
  g.restore();
  g.restore();
}

// ================================================================ frame
function draw(t) {
  g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; g.globalCompositeOperation = "source-over";
  g.fillStyle = "#000"; g.fillRect(0, 0, W, H);
  const si = sceneAt(t), z = 1 + .03 * prog(t, S[si].t0, S[si].t1 - S[si].t0);
  const mouth = TL.env[Math.min(TL.env.length - 1, Math.floor(t * TL.fps))] || 0;
  g.save(); g.translate(540, 960); g.scale(z, z); g.translate(-540, -960);
  world(t);
  g.restore();
  camel(t, mouth, camelOpts());
  if (typeof foreground === "function") foreground(t);
  if (typeof dimAt === "function") { const d = dimAt(t); if (d > 0) { g.fillStyle = `rgba(12,10,40,${d})`; g.fillRect(0, 760, W, H - 760); } }
  const fl = [...S.slice(1).map(s => s.t0), ...(typeof flashTimes === "function" ? flashTimes() : [])];
  fl.forEach(t0 => { const dd = t - t0; if (t0 != null && dd >= 0 && dd < .22) { g.fillStyle = `rgba(255,255,255,${.55 * (1 - dd / .22)})`; g.fillRect(0, 0, W, H); } });
  const vg = g.createRadialGradient(540, 900, 500, 540, 960, 1250); vg.addColorStop(0, "rgba(0,0,0,0)"); vg.addColorStop(1, "rgba(0,0,0,.3)"); g.fillStyle = vg; g.fillRect(0, 0, W, H);
  titleChip(t);
  cards(t);
  followButton(t);
  captions(t);
}
function sfxList(fn) { // sfxEvents helper: fn(add) adds {t, type}
  const ev = [], add = (t, type) => { if (t != null && t >= 0 && t < TL.duration) ev.push({ t: +t.toFixed(3), type }); };
  add(.1, "whoosh"); add(.2, "pop");
  S.forEach((s, i) => { if (i) add(s.t0, "whoosh"); });
  fn(add);
  return ev.sort((a, b) => a.t - b.t);
}

// ================================================================ preview in a browser: page.html?dir=out/...
function setupPage(defaultDir) {
  window.init = init; window.draw = draw; window.sfxEvents = sfxEvents;
  if (/render/.test(location.search)) { document.body.classList.add("render"); return; }
  const dir = new URLSearchParams(location.search).get("dir") || defaultDir;
  fetch(`${dir}/timeline.json`).then(r => r.json()).then(async tl => {
    await document.fonts.load(FONT(900, 40)); init(tl); draw(0);
    const btn = document.createElement("button"); btn.id = "play"; btn.textContent = "▶ PLAY"; document.body.append(btn);
    btn.onclick = () => { btn.remove(); const au = tl.voiced ? new Audio(`${dir}/${tl.voice_file}`) : null; const start = performance.now(); if (au) setTimeout(() => au.play(), tl.lead * 1000);
      (function loop() { const t = (performance.now() - start) / 1000; draw(Math.min(t, tl.duration)); if (t < tl.duration) requestAnimationFrame(loop); })(); };
  });
}
