// Draws the PlayerGui trees exported by tests/ui_dump.luau in Chromium and
// screenshots them over the offline scene renders. This is a faithful
// re-layout of the real Roblox GUI (UDim2 sizes/positions, anchor points,
// UIListLayout/UIGridLayout, UIPadding, AutomaticSize, UIScale, UICorner,
// UIStroke, UIGradient, RichText, TextScaled) - not a mock-up.
//
// Usage: node ui_render.js ui.json previews_dir backgrounds_dir out_dir
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const [uiJson, previewDir, bgDir, outDir] = process.argv.slice(2);
const data = JSON.parse(fs.readFileSync(uiJson, "utf8"));
fs.mkdirSync(outDir, { recursive: true });

const SHOTS = {
  hud: "downtown_sunset",
  panel_oil: "oilfield_day",
  panel_shop_cars: "carmeet_day",
  panel_shop_properties: "palm_mansion",
  panel_business: "skyline_day",
  panel_clicker: "oilfield_night",
  panel_market: "marina_day",
  panel_dashboard: "downtown_night",
  panel_settings: "palm_aerial",
  panel_goals: "island_estate",
  hud_phone: "supercar_closeup",
  panel_phone: "oilfield_day",
};

// Builder Sans is Roblox-only; Figtree is the closest Google font.
const FONTS = {
  BuilderSans: ["Figtree", 500],
  BuilderSansMedium: ["Figtree", 500],
  BuilderSansBold: ["Figtree", 700],
  BuilderSansExtraBold: ["Figtree", 800],
  Bodoni: ["Bodoni Moda", 700],
  Michroma: ["Michroma", 400],
  GothamBold: ["Figtree", 700],
  GothamMedium: ["Figtree", 500],
};

const ENGINE = String.raw`
const TOPBAR = 58; // Roblox top bar inset for ScreenGuis that respect it
const FONTS = __FONTS__;
const measurer = document.createElement('div');
measurer.style.cssText = 'position:absolute;left:-99999px;top:0;visibility:hidden;';
document.body.appendChild(measurer);

const rgb = (c, a = 1) => 'rgba(' + Math.round(c[0]*255) + ',' + Math.round(c[1]*255) + ',' + Math.round(c[2]*255) + ',' + a + ')';
const mods = (n) => {
  const m = {};
  for (const ch of n.children) if (!ch.size && ch.class !== 'ScreenGui') m[ch.class] = ch;
  return m;
};
const guiKids = (n) => n.children.filter((c) => c.size && c.visible !== false);

function esc(s) { return s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;'); }
function rich(s) {
  // Roblox RichText -> HTML (font color/size/weight, b, i, u, s, br)
  let out = s.replace(/<br\s*\/?>/g, '\n');
  out = out.replace(/<font([^>]*)>/g, (m, attrs) => {
    let style = '';
    const col = attrs.match(/color\s*=\s*["']([^"']+)["']/);
    if (col) {
      const v = col[1];
      const r = v.match(/rgb\((\d+),\s*(\d+),\s*(\d+)\)/);
      style += 'color:' + (r ? 'rgb(' + r[1] + ',' + r[2] + ',' + r[3] + ')' : v) + ';';
    }
    const size = attrs.match(/size\s*=\s*["']?(\d+)/);
    if (size) style += 'font-size:' + (Number(size[1]) * 0.9) + 'px;';
    const w = attrs.match(/weight\s*=\s*["']?(\w+)/);
    if (w) style += 'font-weight:' + ({ bold: 700, heavy: 800, medium: 500, regular: 400 }[w[1].toLowerCase()] || w[1]) + ';';
    const face = attrs.match(/face\s*=\s*["']?(\w+)/);
    if (face && FONTS[face[1]]) style += "font-family:'" + FONTS[face[1]][0] + "';";
    return '<span style="' + style + '">';
  });
  out = out.replace(/<\/font>/g, '</span>').replace(/<\/?stroke[^>]*>/g, '').replace(/<\/?uppercase>/g, '').replace(/<\/?smallcaps>/g, '');
  return out;
}

function fontCss(n, size) {
  const f = FONTS[n.font] || FONTS.BuilderSansMedium;
  return "font-family:'" + f[0] + "','Noto Color Emoji',sans-serif;font-weight:" + f[1] + ';font-size:' + (size * 0.9) + 'px;line-height:' + size + 'px;';
}

function textHtml(n) {
  let t = n.text;
  if ((!t || t === '') && n.placeholder) t = n.placeholder;
  return n.rich ? rich(t) : esc(t);
}

function measureText(n, size, maxW) {
  measurer.style.cssText = 'position:absolute;left:-99999px;top:0;visibility:hidden;white-space:' + (maxW ? 'pre-wrap' : 'pre') + ';' + (maxW ? 'width:' + maxW + 'px;' : '') + fontCss(n, size);
  measurer.innerHTML = textHtml(n);
  const r = measurer.getBoundingClientRect();
  return { w: Math.ceil(r.width), h: Math.ceil(r.height) };
}

function paddingOf(m) {
  const p = m.UIPadding ? m.UIPadding.pad : [0, 0, 0, 0];
  return { l: p[0], t: p[1], r: p[2], b: p[3] };
}

// size of a GuiObject given its parent's content box
function sizeOf(n, cw, ch) {
  let w = n.size[0] * cw + n.size[1];
  let h = n.size[2] * ch + n.size[3];
  if (n.auto && n.auto !== 'None') {
    const ax = n.auto === 'X' || n.auto === 'XY';
    const ay = n.auto === 'Y' || n.auto === 'XY';
    const m = mods(n);
    const pad = paddingOf(m);
    let ew = 0, eh = 0;
    if (n.text !== undefined && (n.text || n.placeholder)) {
      const t = measureText(n, n.textSize, ax ? 0 : Math.max(1, w - pad.l - pad.r));
      ew = t.w; eh = t.h;
    }
    const iw = w - pad.l - pad.r, ih = h - pad.t - pad.b;
    const kids = guiKids(n);
    if (m.UIListLayout) {
      const vertical = m.UIListLayout.dir === 'Vertical';
      const gap = m.UIListLayout.padding[0] * (vertical ? ih : iw) + m.UIListLayout.padding[1];
      let main = 0, cross = 0;
      kids.forEach((k, i) => {
        const s = sizeOf(k, iw, ih);
        main += (vertical ? s.h : s.w) + (i > 0 ? gap : 0);
        cross = Math.max(cross, vertical ? s.w : s.h);
      });
      if (vertical) { eh = Math.max(eh, main); ew = Math.max(ew, cross); } else { ew = Math.max(ew, main); eh = Math.max(eh, cross); }
    } else if (m.UIGridLayout) {
      const g = m.UIGridLayout;
      const cwid = g.cell[0] * iw + g.cell[1], chei = g.cell[2] * ih + g.cell[3];
      const gx = g.cellPad[0] * iw + g.cellPad[1], gy = g.cellPad[2] * ih + g.cellPad[3];
      const perRow = Math.max(1, Math.floor((iw + gx) / (cwid + gx)));
      const rows = Math.ceil(kids.length / perRow);
      eh = Math.max(eh, rows * chei + Math.max(0, rows - 1) * gy);
      ew = Math.max(ew, Math.min(kids.length, perRow) * (cwid + gx) - gx);
    } else {
      for (const k of kids) {
        const s = sizeOf(k, iw, ih);
        const x = k.pos[0] * iw + k.pos[1] - k.anchor[0] * s.w;
        const y = k.pos[2] * ih + k.pos[3] - k.anchor[1] * s.h;
        ew = Math.max(ew, x + s.w); eh = Math.max(eh, y + s.h);
      }
    }
    if (ax) w = Math.max(w, ew + pad.l + pad.r);
    if (ay) h = Math.max(h, eh + pad.t + pad.b);
  }
  return { w, h };
}

function gradientCss(g, base, alpha) {
  const stops = g.keys.map((k) => {
    // gradient colour multiplies the base colour; transparency multiplies alpha
    let tr = 0;
    const tk = g.tkeys;
    for (let i = 0; i < tk.length - 1; i++) {
      if (k[0] >= tk[i][0] && k[0] <= tk[i + 1][0]) {
        const f = (k[0] - tk[i][0]) / Math.max(1e-6, tk[i + 1][0] - tk[i][0]);
        tr = tk[i][1] + (tk[i + 1][1] - tk[i][1]) * f;
      }
    }
    return rgb([base[0] * k[1], base[1] * k[2], base[2] * k[3]], alpha * (1 - tr)) + ' ' + (k[0] * 100) + '%';
  });
  return 'linear-gradient(' + (g.rotation + 90) + 'deg,' + stops.join(',') + ')';
}

function draw(n, parentEl, cw, ch, x, y, w, h) {
  const m = mods(n);
  const el = document.createElement('div');
  el.className = n.class;
  let css = 'position:absolute;box-sizing:border-box;left:' + x + 'px;top:' + y + 'px;width:' + w + 'px;height:' + h + 'px;z-index:' + (n.z || 1) + ';';
  const alpha = 1 - n.bgT;
  const grad = m.UIGradient && m.UIGradient.enabled !== false ? m.UIGradient : null;
  if (alpha > 0.001 && n.class !== 'ScrollingFrame' || (n.class === 'ScrollingFrame' && alpha > 0.001)) {
    css += 'background:' + (grad ? gradientCss(grad, n.bg, alpha) : rgb(n.bg, alpha)) + ';';
  }
  if (m.UICorner) css += 'border-radius:' + Math.min(m.UICorner.radius, w / 2, h / 2) + 'px;';
  const isText = n.text !== undefined;
  const stroke = m.UIStroke;
  if (stroke && (stroke.mode === 'Border' || !isText)) {
    css += 'box-shadow:0 0 0 ' + stroke.thickness + 'px ' + rgb(stroke.strokeColor, 1 - stroke.transparency) + ';';
  }
  if (n.clip || n.class === 'ScrollingFrame') css += 'overflow:hidden;';
  const scale = m.UIScale ? m.UIScale.scale : 1;
  const tf = [];
  if (scale !== 1) tf.push('scale(' + scale + ')');
  if (n.rot) tf.push('rotate(' + n.rot + 'deg)');
  if (tf.length) css += 'transform:' + tf.join(' ') + ';transform-origin:' + (n.anchor[0] * 100) + '% ' + (n.anchor[1] * 100) + '%;';
  el.style.cssText = css;
  parentEl.appendChild(el);

  if (n.class === 'ViewportFrame' && n.model) {
    const img = document.createElement('img');
    img.src = 'previews/' + n.model + '.png';
    img.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;object-fit:cover;';
    el.appendChild(img);
  }
  const pad = paddingOf(m);
  if (isText && (n.text || n.placeholder)) {
    const iw = w - pad.l - pad.r, ih = h - pad.t - pad.b;
    let size = n.textSize;
    if (n.scaled) {
      const max = m.UITextSizeConstraint ? m.UITextSizeConstraint.maxText : 100;
      let lo = 1, hi = Math.min(max, 100);
      while (lo < hi) {
        const mid = Math.ceil((lo + hi) / 2);
        const t = measureText(n, mid, n.wrapped ? iw : 0);
        if (t.w <= iw + 0.5 && t.h <= ih + 0.5) lo = mid; else hi = mid - 1;
      }
      size = lo;
    }
    const t = document.createElement('div');
    const jc = { Left: 'flex-start', Center: 'center', Right: 'flex-end' }[n.xAlign] || 'center';
    const ai = { Top: 'flex-start', Center: 'center', Bottom: 'flex-end' }[n.yAlign] || 'center';
    const ta = { Left: 'left', Center: 'center', Right: 'right' }[n.xAlign] || 'center';
    const empty = !n.text && n.placeholder;
    const tcol = empty ? [0.55, 0.53, 0.5] : n.textColor;
    let tcss = 'position:absolute;left:' + pad.l + 'px;top:' + pad.t + 'px;right:' + pad.r + 'px;bottom:' + pad.b + 'px;display:flex;justify-content:' + jc + ';align-items:' + ai + ';text-align:' + ta + ';' + fontCss(n, size) +
      'color:' + rgb(tcol, 1 - n.textT) + ';white-space:' + (n.wrapped ? 'pre-wrap' : 'pre') + ';';
    if (n.truncate === 'AtEnd') tcss += 'overflow:hidden;';
    if (n.strokeT < 1) tcss += 'text-shadow:0 0 2px ' + rgb([0, 0, 0], 1 - n.strokeT) + ';';
    t.style.cssText = tcss;
    const inner = document.createElement('span');
    inner.innerHTML = textHtml(n);
    let icss = n.truncate === 'AtEnd' ? 'overflow:hidden;text-overflow:ellipsis;white-space:nowrap;max-width:100%;' : '';
    if (grad && alpha < 0.001) {
      icss += 'background:' + gradientCss(grad, tcol, 1 - n.textT) + ';-webkit-background-clip:text;background-clip:text;color:transparent;';
    }
    if (stroke && stroke.mode !== 'Border') {
      icss += '-webkit-text-stroke:' + (stroke.thickness * 2) + 'px ' + rgb(stroke.strokeColor, 1 - stroke.transparency) + ';paint-order:stroke fill;';
    }
    inner.style.cssText = icss;
    t.appendChild(inner);
    el.appendChild(t);
  }
  layoutChildren(n, el, w, h);
  return el;
}

function layoutChildren(n, el, w, h) {
  const m = mods(n);
  const pad = paddingOf(m);
  const iw = w - pad.l - pad.r, ih = h - pad.t - pad.b;
  const kids = guiKids(n);
  if (m.UIListLayout) {
    const L = m.UIListLayout;
    const vertical = L.dir === 'Vertical';
    const gap = L.padding[0] * (vertical ? ih : iw) + L.padding[1];
    const sorted = kids.map((k, i) => [k, i]).sort((a, b) => (a[0].order - b[0].order) || (a[1] - b[1])).map((a) => a[0]);
    const sizes = sorted.map((k) => sizeOf(k, iw, ih));
    const total = sizes.reduce((s, z, i) => s + (vertical ? z.h : z.w) + (i > 0 ? gap : 0), 0);
    let cursor;
    if (vertical) cursor = { Top: 0, Center: (ih - total) / 2, Bottom: ih - total }[L.vAlign] || 0;
    else cursor = { Left: 0, Center: (iw - total) / 2, Right: iw - total }[L.hAlign] || 0;
    sorted.forEach((k, i) => {
      const s = sizes[i];
      let x, y;
      if (vertical) {
        y = cursor;
        x = { Left: 0, Center: (iw - s.w) / 2, Right: iw - s.w }[L.hAlign] || 0;
        cursor += s.h + gap;
      } else {
        x = cursor;
        y = { Top: 0, Center: (ih - s.h) / 2, Bottom: ih - s.h }[L.vAlign] || 0;
        cursor += s.w + gap;
      }
      draw(k, el, iw, ih, pad.l + x, pad.t + y, s.w, s.h);
    });
  } else if (m.UIGridLayout) {
    const g = m.UIGridLayout;
    const cwid = g.cell[0] * iw + g.cell[1], chei = g.cell[2] * ih + g.cell[3];
    const gx = g.cellPad[0] * iw + g.cellPad[1], gy = g.cellPad[2] * ih + g.cellPad[3];
    const perRow = Math.max(1, Math.floor((iw + gx) / (cwid + gx)));
    const sorted = kids.map((k, i) => [k, i]).sort((a, b) => (a[0].order - b[0].order) || (a[1] - b[1])).map((a) => a[0]);
    sorted.forEach((k, i) => {
      draw(k, el, iw, ih, pad.l + (i % perRow) * (cwid + gx), pad.t + Math.floor(i / perRow) * (chei + gy), cwid, chei);
    });
  } else {
    for (const k of kids) {
      const s = sizeOf(k, iw, ih);
      const x = k.pos[0] * iw + k.pos[1] - k.anchor[0] * s.w;
      const y = k.pos[2] * ih + k.pos[3] - k.anchor[1] * s.h;
      draw(k, el, iw, ih, pad.l + x, pad.t + y, s.w, s.h);
    }
  }
}

function normalize(n) {
  // Lune encodes empty tables as {} rather than []
  if (!Array.isArray(n.children)) n.children = [];
  n.children.forEach(normalize);
}

function renderShot(shot) {
  shot.guis.forEach(normalize);
  const [vw, vh] = shot.viewport;
  const root = document.getElementById('root');
  root.style.width = vw + 'px';
  root.style.height = vh + 'px';
  const guis = shot.guis.filter((g) => g.enabled !== false).sort((a, b) => a.order - b.order);
  guis.forEach((g, i) => {
    const layer = document.createElement('div');
    const top = g.ignoreInset ? 0 : TOPBAR;
    layer.style.cssText = 'position:absolute;left:0;top:' + top + 'px;width:' + vw + 'px;height:' + (vh - top) + 'px;z-index:' + (10 + i) + ';';
    layer.dataset.gui = g.name;
    root.appendChild(layer);
    layoutChildren(g, layer, vw, vh - top);
  });
}
`;

function page(shotName, shot, bg) {
  return `<!doctype html><html><head><meta charset="utf-8">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link href="https://fonts.googleapis.com/css2?family=Figtree:wght@400;500;700;800&family=Bodoni+Moda:wght@600;700&family=Michroma&display=block" rel="stylesheet">
<style>
html,body{margin:0;padding:0;background:#000;overflow:hidden}
#root{position:relative;overflow:hidden;background:#111 url('bg/${bg}.png') center/cover no-repeat}
</style></head><body><div id="root"></div>
<script>${ENGINE.replace("__FONTS__", JSON.stringify(FONTS))}
window.SHOT = ${JSON.stringify(shot)};
document.fonts.ready.then(() => { renderShot(window.SHOT); window.DONE = true; });
</script></body></html>`;
}

(async () => {
  const work = path.join(outDir, "_html");
  fs.mkdirSync(work, { recursive: true });
  for (const [link, dir] of [["previews", previewDir], ["bg", bgDir]]) {
    const p = path.join(work, link);
    if (!fs.existsSync(p)) fs.symlinkSync(path.resolve(dir), p);
  }
  const browser = await chromium.launch();
  const only = process.env.SHOT_ONLY ? process.env.SHOT_ONLY.split(",") : null;
  for (const [name, bg] of Object.entries(SHOTS)) {
    if (only && !only.includes(name)) continue;
    const shot = data[name];
    if (!shot) continue;
    const file = path.join(work, name + ".html");
    fs.writeFileSync(file, page(name, shot, bg));
    const [vw, vh] = shot.viewport;
    const pg = await browser.newPage({ viewport: { width: vw, height: vh }, deviceScaleFactor: 2 });
    await pg.goto("file://" + path.resolve(file));
    await pg.waitForFunction(() => window.DONE === true, null, { timeout: 30000 });
    await pg.waitForTimeout(300);
    await pg.locator("#root").screenshot({ path: path.join(outDir, name + ".png") });
    await pg.close();
    console.log("ui", name);
  }
  await browser.close();
})();
