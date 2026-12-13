// Дом с патио — 3D по эскизному проекту (планы 1–2 этажа, фасады, разрезы).
// Всё в метрах. Координаты плана: x — вдоль осей 1→7 (вправо), z — от оси Ж вниз по листу.
// Север — вверх листа (−z), двор смотрит на запад, улица — на восток.
import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';

const $ = s => document.querySelector(s);
const PI = Math.PI;
const progress = (p, msg) => { $('#loadBar').style.setProperty('--p', p + '%'); if (msg) $('#loadMsg').textContent = msg; };
const frame = () => new Promise(r => requestAnimationFrame(() => r()));

// ---------- Отметки из разрезов ----------
const FL1 = 0.45;              // чистый пол 1 этажа над двором (цоколь 450)
const C1 = FL1 + 3.8;          // потолок 1 этажа (4.25)
const FL2 = C1 + 0.4;          // пол 2 этажа (4.65)
const C2 = FL2 + 3.8;          // потолок 2 этажа (8.45)
const EAVE = 10.25;            // верх карниза
const RISE = 2.05;             // высота вальмовой кровли
const WING = 4.65;             // одноэтажные крылья
const OX = 14, OZ = 15;        // сдвиг плана к центру сцены
const P = (x, y, z) => new THREE.Vector3(x - OX, y, z - OZ);

let seed = 11;
const rnd = () => { seed |= 0; seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
const R = (a, b) => a + (b - a) * rnd();

// ---------- Рендер ----------
const canvas = $('#c');
const mobile = matchMedia('(max-width: 760px)').matches || /iPhone|iPad|Android/i.test(navigator.userAgent);
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance', preserveDrawingBuffer: false });
renderer.setPixelRatio(Math.min(devicePixelRatio, mobile ? 1.6 : 1.75));
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
const ANISO = Math.min(8, renderer.capabilities.getMaxAnisotropy());

const scene = new THREE.Scene();
scene.fog = new THREE.FogExp2(0xcfd8e2, 0.0018);
const camera = new THREE.PerspectiveCamera(40, 1, 0.08, 6000);
const controls = new OrbitControls(camera, canvas);
controls.enableDamping = true; controls.dampingFactor = 0.08; controls.screenSpacePanning = true;

// ---------- Небо ----------
const skyU = {
  top: { value: new THREE.Color() }, hor: { value: new THREE.Color() }, gnd: { value: new THREE.Color() },
  sunDir: { value: new THREE.Vector3(0, 1, 0) }, sunCol: { value: new THREE.Color() }, sunAmt: { value: 1 }
};
const skyMat = new THREE.ShaderMaterial({
  uniforms: skyU, side: THREE.BackSide, depthWrite: false, fog: false,
  vertexShader: 'varying vec3 vD; void main(){ vD = normalize(position); gl_Position = projectionMatrix*modelViewMatrix*vec4(position,1.); }',
  fragmentShader: `uniform vec3 top,hor,gnd,sunCol,sunDir; uniform float sunAmt; varying vec3 vD;
    void main(){ vec3 d=normalize(vD); float h=d.y;
      vec3 c = h>0. ? mix(hor, top, pow(clamp(h,0.,1.),0.5)) : mix(hor, gnd, clamp(-h*8.,0.,1.));
      float s=max(dot(d,normalize(sunDir)),0.);
      c += sunCol*(pow(s,900.)*6.*sunAmt + pow(s,10.)*0.28*sunAmt);
      gl_FragColor=vec4(c,1.);
      #include <tonemapping_fragment>
      #include <colorspace_fragment>
    }`
});
const sky = new THREE.Mesh(new THREE.SphereGeometry(4000, 32, 16), skyMat);
scene.add(sky);
const envScene = new THREE.Scene();
envScene.add(new THREE.Mesh(new THREE.SphereGeometry(100, 32, 16), skyMat));
const pmrem = new THREE.PMREMGenerator(renderer);
let envRT = null;

// ---------- Свет ----------
const hemi = new THREE.HemisphereLight(0xdfe8f5, 0x5a5444, 0.4);
const sun = new THREE.DirectionalLight(0xffffff, 3);
sun.castShadow = true;
sun.shadow.mapSize.set(mobile ? 1024 : 2048, mobile ? 1024 : 2048);
sun.shadow.bias = -0.0004; sun.shadow.normalBias = 0.03;
Object.assign(sun.shadow.camera, { left: -46, right: 46, top: 46, bottom: -46, near: 1, far: 400 });
scene.add(hemi, sun, sun.target);
const fill = new THREE.AmbientLight(0xfff3e4, 0);
scene.add(fill);
const lamps = Array.from({ length: 6 }, () => { const l = new THREE.PointLight(0xffd3a0, 0, 16, 2); scene.add(l); return l; });

// ---------- Текстуры (рисуются кодом) ----------
function tex(size, draw, cover) {
  const c = document.createElement('canvas'); c.width = c.height = size;
  draw(c.getContext('2d'), size);
  const t = new THREE.CanvasTexture(c);
  t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(1 / cover, 1 / cover);
  t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = ANISO;
  return t;
}
function speckle(g, s, n, cols, rmax, a0 = 0.08, a1 = 0.35) {
  for (let i = 0; i < n; i++) {
    g.fillStyle = cols[(rnd() * cols.length) | 0]; g.globalAlpha = R(a0, a1);
    g.beginPath(); g.arc(rnd() * s, rnd() * s, R(0.4, rmax), 0, 7); g.fill();
  }
  g.globalAlpha = 1;
}
function veins(g, s, n, col, w0, w1) {
  g.lineCap = 'round';
  for (let i = 0; i < n; i++) {
    g.strokeStyle = col.replace('A', R(0.2, 0.7).toFixed(2)); g.lineWidth = R(w0, w1);
    let x = rnd() * s, y = -30; g.beginPath(); g.moveTo(x, y);
    while (y < s + 30) { const nx = x + R(-70, 70), ny = y + R(40, 120); g.quadraticCurveTo(x + R(-50, 50), (y + ny) / 2, nx, ny); x = nx; y = ny; }
    g.stroke();
  }
}
const T = {
  stucco: tex(256, (g, s) => { g.fillStyle = '#e9e0d2'; g.fillRect(0, 0, s, s); speckle(g, s, 2600, ['#cbbfae', '#f8f2e8', '#b8ab98'], 1.3); }, 2.5),
  marble: tex(512, (g, s) => {
    const gr = g.createLinearGradient(0, 0, s, s); gr.addColorStop(0, '#8b8681'); gr.addColorStop(1, '#a29d97');
    g.fillStyle = gr; g.fillRect(0, 0, s, s); speckle(g, s, 1500, ['#736e69', '#b9b4ad'], 2);
    veins(g, s, 26, 'rgba(246,244,239,A)', 0.6, 2.8);
  }, 3),
  marbleW: tex(512, (g, s) => {
    g.fillStyle = '#eeebe5'; g.fillRect(0, 0, s, s); speckle(g, s, 900, ['#d9d4cc', '#ffffff'], 2, 0.1, 0.4);
    veins(g, s, 14, 'rgba(150,145,138,A)', 0.4, 1.4);
    g.strokeStyle = 'rgba(160,150,140,.55)'; g.lineWidth = 1.2;
    for (let i = 0; i <= 2; i++) { g.beginPath(); g.moveTo(i * s / 2, 0); g.lineTo(i * s / 2, s); g.stroke(); g.beginPath(); g.moveTo(0, i * s / 2); g.lineTo(s, i * s / 2); g.stroke(); }
  }, 1.6),
  parquet: tex(512, (g, s) => {
    const cw = 64, ph = 21;
    for (let c = 0; c < s / cw; c++) {
      const x0 = c * cw, dir = c % 2 ? 1 : -1;
      for (let y = -cw - ph; y < s + cw; y += ph) {
        g.fillStyle = `hsl(${R(26, 33)},${R(30, 42)}%,${R(48, 60)}%)`;
        g.beginPath(); g.moveTo(x0, y); g.lineTo(x0 + cw, y + dir * cw); g.lineTo(x0 + cw, y + dir * cw + ph); g.lineTo(x0, y + ph); g.closePath(); g.fill();
        g.strokeStyle = 'rgba(70,45,25,.35)'; g.lineWidth = 1; g.stroke();
      }
    }
  }, 2.2),
  paving: tex(512, (g, s) => {
    const w = 128, h = 85.33;
    for (let r = 0; r < 6; r++) for (let c = -1; c < 5; c++) {
      const x = c * w + (r % 2) * w / 2, y = r * h, l = R(80, 88);
      g.fillStyle = `hsl(38,${R(10, 16)}%,${l}%)`; g.fillRect(x, y, w, h);
      g.strokeStyle = '#b8ae9f'; g.lineWidth = 2; g.strokeRect(x + 1, y + 1, w - 2, h - 2);
    }
    speckle(g, s, 900, ['#c9c0b2', '#f2ede4'], 1.2);
  }, 3),
  grass: tex(256, (g, s) => { g.fillStyle = '#76804f'; g.fillRect(0, 0, s, s); speckle(g, s, 5000, ['#677245', '#87905c', '#9a9a68', '#6e7848'], 1.6, 0.25, 0.7); }, 4),
  lawn: tex(256, (g, s) => { g.fillStyle = '#5f7f3a'; g.fillRect(0, 0, s, s); speckle(g, s, 6000, ['#527234', '#71924a', '#7c9b50'], 1.2, 0.3, 0.8); }, 2),
  roof: tex(256, (g, s) => {
    const n = 8, w = s / n;
    for (let r = 0; r < n; r++) for (let c = -1; c <= n; c++) {
      const x = c * w + (r % 2) * w / 2, y = r * w, l = R(28, 34);
      g.fillStyle = `hsl(28,4%,${l}%)`; g.fillRect(x, y, w, w);
      g.fillStyle = 'rgba(0,0,0,.35)'; g.fillRect(x, y + w - 3, w, 3);
      g.fillStyle = 'rgba(0,0,0,.25)'; g.fillRect(x, y, 2, w);
      g.fillStyle = 'rgba(255,255,255,.06)'; g.fillRect(x, y, w, 3);
    }
  }, 2),
  asphalt: tex(256, (g, s) => { g.fillStyle = '#3b3c3f'; g.fillRect(0, 0, s, s); speckle(g, s, 4000, ['#2e2f31', '#4c4d50', '#58595c'], 1.2, 0.2, 0.6); }, 6),
  concrete: tex(256, (g, s) => { g.fillStyle = '#bdb8b0'; g.fillRect(0, 0, s, s); speckle(g, s, 2500, ['#a9a49c', '#cfcac2'], 1.5); }, 3),
};
const gradTex = (() => {
  const c = document.createElement('canvas'); c.width = 4; c.height = 128; const g = c.getContext('2d');
  const gr = g.createLinearGradient(0, 128, 0, 0); gr.addColorStop(0, '#fff'); gr.addColorStop(1, '#000');
  g.fillStyle = gr; g.fillRect(0, 0, 4, 128); return new THREE.CanvasTexture(c);
})();

// ---------- Материалы ----------
const std = o => new THREE.MeshStandardMaterial(o);
const M = {
  stucco: std({ map: T.stucco, roughness: 0.92 }),
  trim: std({ color: 0xf3eee5, roughness: 0.8 }),
  plinth: std({ color: 0xcdc4b6, roughness: 0.9 }),
  marble: std({ map: T.marble, roughness: 0.3 }),
  roof: std({ map: T.roof, roughness: 0.75 }),
  frame: std({ color: 0x2d2826, metalness: 0.55, roughness: 0.4 }),
  glass: std({ color: 0xaabdc7, metalness: 0.9, roughness: 0.04, transparent: true, opacity: 0.28, depthWrite: false, side: THREE.DoubleSide, envMapIntensity: 1.5 }),
  glassIn: std({ color: 0xd9e6ea, metalness: 0.2, roughness: 0.05, transparent: true, opacity: 0.25, depthWrite: false, side: THREE.DoubleSide }),
  panel: std({ color: 0x5a5753, roughness: 0.6 }),
  wallIn: std({ color: 0xf3f0ea, roughness: 0.95 }),
  cap: std({ color: 0x3b3430, roughness: 0.9 }),
  parquet: std({ map: T.parquet, roughness: 0.55 }),
  floorStone: std({ map: T.marbleW, roughness: 0.25 }),
  concrete: std({ map: T.concrete, roughness: 0.9 }),
  paving: std({ map: T.paving, roughness: 0.85 }),
  grass: std({ map: T.grass, roughness: 1 }),
  lawn: std({ map: T.lawn, roughness: 1 }),
  asphalt: std({ map: T.asphalt, roughness: 0.95 }),
  fabric: std({ color: 0xe9e2d6, roughness: 1 }),
  fabric2: std({ color: 0xc9b9a2, roughness: 1 }),
  linen: std({ color: 0xf6f3ee, roughness: 1 }),
  velvet: std({ color: 0x2f4a42, roughness: 0.85 }),
  walnut: std({ color: 0x5a3f2c, roughness: 0.55 }),
  oak: std({ color: 0xc09a70, roughness: 0.6 }),
  stone: std({ color: 0xd9cfc0, roughness: 0.4 }),
  stoneW: std({ map: T.marbleW, roughness: 0.2 }),
  black: std({ color: 0x1c1b1a, roughness: 0.4 }),
  brass: std({ color: 0xc39b5c, metalness: 1, roughness: 0.3 }),
  ceramic: std({ color: 0xfbfaf8, roughness: 0.12 }),
  water: std({ color: 0x7fc3d3, roughness: 0.05, metalness: 0.1 }),
  mirror: std({ color: 0xc8d2d6, metalness: 1, roughness: 0.05 }),
  tv: std({ color: 0x0b0b0c, roughness: 0.12, metalness: 0.3 }),
  leaf: std({ color: 0x4f6e35, roughness: 0.85, flatShading: true }),
  trunk: std({ color: 0x6e5a46, roughness: 1 }),
  pot: std({ color: 0xd8d0c4, roughness: 0.9 }),
  rug: std({ color: 0xd5c9b6, roughness: 1 }),
  car1: std({ color: 0x15171a, metalness: 0.6, roughness: 0.22 }),
  car2: std({ color: 0xe8e8e4, metalness: 0.4, roughness: 0.28 }),
  rubber: std({ color: 0x151515, roughness: 0.9 }),
  brick: std({ color: 0xa0624a, roughness: 0.95 }),
  garageDoor: std({ color: 0xe7e1d6, roughness: 0.6 }),
  neighbour: std({ map: T.stucco, color: 0xf1ebe3, roughness: 0.95 }),
  neighbour2: std({ map: T.stucco, color: 0xe2d7c8, roughness: 0.95 }),
  lamp: std({ color: 0xfff4e2, emissive: 0xffd49a, emissiveIntensity: 0.5 }),
  fire: std({ color: 0x110804, emissive: 0xff7a2e, emissiveIntensity: 2.5 }),
  glow: new THREE.MeshBasicMaterial({ color: 0xffc98a, transparent: true, opacity: 0, depthWrite: false, side: THREE.DoubleSide, fog: false }),
  wash: new THREE.MeshBasicMaterial({ color: 0xffc58a, alphaMap: gradTex, transparent: true, opacity: 0, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide }),
  pick: new THREE.MeshBasicMaterial({ visible: false }),
};
const NO_SHADOW = new Set(['glass', 'glassIn', 'glow', 'wash', 'water', 'lamp', 'grass', 'lawn', 'asphalt', 'paving']);

// ---------- Группы сцены ----------
const root = new THREE.Group(); root.name = 'Участок'; root.position.set(-OX, 0, -OZ); scene.add(root);
const grp = name => { const g = new THREE.Group(); g.name = name; root.add(g); return g; };
const G = {
  site: grp('Двор, улица и соседи'),
  L1: grp('1 этаж'),
  L2: grp('2 этаж'),
  L3: grp('Аттик и кровля'),
  wingRoof: grp('Кровля крыльев'),
  glow: grp('Свет в окнах'),
};

// ---------- Сборка: геометрия копится по материалам и сливается ----------
const buckets = new Map();
function prep(g) {
  if (g.index) g = g.toNonIndexed();
  for (const k of Object.keys(g.attributes)) if (k !== 'position' && k !== 'normal' && k !== 'uv') g.deleteAttribute(k);
  if (!g.attributes.normal) g.computeVertexNormals();
  if (!g.attributes.uv) g.setAttribute('uv', new THREE.Float32BufferAttribute(new Float32Array(g.attributes.position.count * 2), 2));
  g.clearGroups();
  return g;
}
function add(group, mat, geo) {
  const k = group.uuid + '|' + mat;
  let b = buckets.get(k); if (!b) { b = { group, mat, geos: [] }; buckets.set(k, b); }
  b.geos.push(prep(geo));
}
function flush() {
  for (const b of buckets.values()) {
    const m = new THREE.Mesh(mergeGeometries(b.geos), M[b.mat]);
    m.name = `${b.group.name} · ${b.mat}`;
    m.castShadow = !NO_SHADOW.has(b.mat); m.receiveShadow = !['glass', 'glow', 'wash'].includes(b.mat);
    b.group.add(m);
  }
  buckets.clear();
}
// Плоская фигура плана → горизонтальная поверхность на высоте y (UV в метрах)
function flat(pts, y, holes = []) {
  const sh = new THREE.Shape(pts.map(([x, z]) => new THREE.Vector2(x, -z)));
  for (const h of holes) sh.holes.push(new THREE.Path(h.map(([x, z]) => new THREE.Vector2(x, -z))));
  const g = new THREE.ShapeGeometry(sh); g.rotateX(-PI / 2); g.translate(0, y, 0); return g;
}
function slab(pts, y0, depth, holes = []) {
  const sh = new THREE.Shape(pts.map(([x, z]) => new THREE.Vector2(x, -z)));
  for (const h of holes) sh.holes.push(new THREE.Path(h.map(([x, z]) => new THREE.Vector2(x, -z))));
  const g = new THREE.ExtrudeGeometry(sh, { depth, bevelEnabled: false, curveSegments: 6 }); g.rotateX(-PI / 2); g.translate(0, y0, 0); return g;
}
const rect = (x0, z0, x1, z1) => [[x0, z0], [x1, z0], [x1, z1], [x0, z1]];
function boxG(w, h, d, x, y, z, ry = 0) { const g = new THREE.BoxGeometry(w, h, d); g.translate(0, h / 2, 0); if (ry) g.rotateY(ry); g.translate(x, y, z); return g; }
// Разделить верхние грани (срез стены) и остальное
function splitCap(g, yTop) {
  const p = g.attributes.position, n = g.attributes.normal, uv = g.attributes.uv;
  const A = [[], [], []], B = [[], [], []];
  for (let i = 0; i < p.count; i += 3) {
    let top = n.getY(i) > 0.9;
    for (let k = 0; k < 3 && top; k++) if (Math.abs(p.getY(i + k) - yTop) > 0.005) top = false;
    const D = top ? B : A;
    for (let k = 0; k < 3; k++) { D[0].push(p.getX(i + k), p.getY(i + k), p.getZ(i + k)); D[1].push(n.getX(i + k), n.getY(i + k), n.getZ(i + k)); D[2].push(uv.getX(i + k), uv.getY(i + k)); }
  }
  const mk = D => { const q = new THREE.BufferGeometry(); q.setAttribute('position', new THREE.Float32BufferAttribute(D[0], 3)); q.setAttribute('normal', new THREE.Float32BufferAttribute(D[1], 3)); q.setAttribute('uv', new THREE.Float32BufferAttribute(D[2], 2)); return q; };
  return [mk(A), B[0].length ? mk(B) : null];
}

// ---------- Фасадные стены с проёмами (арки, импосты, филёнки) ----------
// Стена задаётся наружной гранью a→b; inside — любая точка внутри помещения.
// Проём: s0..s1 вдоль стены, yb..yt по высоте, arch — полуциркульный верх.
function wallFrame(a, b, inside, openings = []) {
  let dx = b[0] - a[0], dz = b[1] - a[1]; const L = Math.hypot(dx, dz); dx /= L; dz /= L;
  if ((inside[0] - a[0]) * -dz + (inside[1] - a[1]) * dx < 0) {
    [a, b] = [b, a]; dx = -dx; dz = -dz;
    openings = openings.map(o => ({ ...o, s0: L - o.s1, s1: L - o.s0 }));
  }
  const m = new THREE.Matrix4().makeBasis(new THREE.Vector3(dx, 0, dz), new THREE.Vector3(0, 1, 0), new THREE.Vector3(-dz, 0, dx)).setPosition(a[0], 0, a[1]);
  return { m, L, openings, a, dx, dz };
}
function piecesFor(L, ops, y0, y1) {
  const out = [], q = (u0, v0, u1, v1) => { if (u1 - u0 > 0.002 && v1 - v0 > 0.002) out.push([[u0, v0], [u1, v0], [u1, v1], [u0, v1]]); };
  const list = ops.filter(o => o.yb < y1 && o.yt > y0).sort((p, r) => p.s0 - r.s0);
  let u = 0;
  for (const o of list) {
    q(u, y0, o.s0, y1);
    if (o.yb > y0) q(o.s0, y0, o.s1, Math.min(o.yb, y1));
    if (o.arch) {
      const r = (o.s1 - o.s0) / 2, c = o.s0 + r, ys = o.yt - r;
      if (ys < y1) {
        const poly = [[o.s0, y1], [o.s0, ys]];
        for (let i = 1; i < 24; i++) { const t = PI - PI * i / 24; poly.push([c + r * Math.cos(t), ys + r * Math.sin(t)]); }
        poly.push([o.s1, ys], [o.s1, y1]);
        out.push(poly);
      }
    } else if (o.yt < y1) q(o.s0, Math.max(o.yt, y0), o.s1, y1);
    u = Math.max(u, o.s1);
  }
  q(u, y0, L, y1);
  return out;
}
function facade(def) {
  const { t = 0.45, bands, mat = 'stucco', glass = true } = def;
  const W = wallFrame(def.a, def.b, def.inside, def.openings);
  for (const [y0, y1, group, capMat = 'cap'] of bands) {
    for (const poly of piecesFor(W.L, W.openings, y0, y1)) {
      const g = prep(new THREE.ExtrudeGeometry(new THREE.Shape(poly.map(p => new THREE.Vector2(p[0], p[1]))), { depth: t, bevelEnabled: false, curveSegments: 1 }));
      g.applyMatrix4(W.m);
      const [side, top] = splitCap(g, y1);
      add(group, mat, side); if (top) add(group, capMat, top);
    }
    if (glass) for (const o of W.openings) openingParts(o, y0, y1, group, W.m, t);
  }
  if (glass) for (const o of W.openings) if (!o.kind || o.kind === 'win') glowPlane(o, W.m, t);
  return W;
}
function openingParts(o, y0, y1, group, m, t) {
  if (o.yt <= y0 || o.yb >= y1) return;
  const w = o.s1 - o.s0, c = (o.s0 + o.s1) / 2, r = w / 2, arch = !!o.arch, ys = arch ? o.yt - r : o.yt;
  const lo = Math.max(o.yb, y0), hi = Math.min(ys, y1), wg = t * 0.55, kind = o.kind || 'win';
  const parts = [];
  const B = (mat, bw, bh, bd, u, v, w_) => { if (bh > 0.002 && bw > 0.002) { const g = new THREE.BoxGeometry(bw, bh, bd); g.translate(u, v + bh / 2, w_); parts.push([mat, g]); } };
  const archHere = arch && ys >= y0 && ys < y1;
  if (kind === 'win') {
    if (hi > lo) { const g = new THREE.PlaneGeometry(w, hi - lo); g.translate(c, (lo + hi) / 2, wg); parts.push(['glass', g]); }
    if (archHere) { const g = new THREE.CircleGeometry(r, 28, 0, PI); g.translate(c, ys, wg); parts.push(['glass', g]); }
    const fw = 0.07, fd = 0.14;
    B('frame', fw, hi - lo, fd, o.s0 + fw / 2, lo, wg); B('frame', fw, hi - lo, fd, o.s1 - fw / 2, lo, wg);
    if (archHere) { const g = new THREE.TorusGeometry(r - fw / 2, fw * 0.6, 6, 30, PI); g.translate(c, ys, wg); parts.push(['frame', g]); }
    else if (!arch && o.yt > y0 && o.yt <= y1) B('frame', w, fw, fd, c, o.yt - fw, wg);
    if (o.yb >= y0 && o.yb < y1) { B('frame', w, fw, fd, c, o.yb, wg); if (o.yb > 0.3) B('trim', w + 0.18, 0.06, wg + 0.08, c, o.yb - 0.06, (wg - 0.08) / 2); }
    const n = o.mull || 1;
    for (let k = 1; k < n; k++) {
      const u = o.s0 + k * w / n, top = arch ? ys + Math.sqrt(Math.max(0, r * r - (u - c) ** 2)) : o.yt;
      const vb = Math.max(o.yb, y0), vt = Math.min(top, y1); B('frame', 0.05, vt - vb, 0.08, u, vb, wg);
    }
    for (const ty of o.tr || []) if (ty >= y0 && ty < y1) {
      const half = arch && ty > ys ? Math.sqrt(Math.max(0, r * r - (ty - ys) ** 2)) : r;
      B('frame', 2 * half, 0.05, 0.08, c, ty - 0.025, wg);
    }
    for (const [p0, p1] of o.panels || []) { const a = Math.max(p0, y0), b = Math.min(p1, y1); if (b > a) B('panel', w - 0.1, b - a, 0.1, c, a, wg); }
  } else if (kind === 'garage') {
    const top = Math.min(o.yt, y1);
    B('garageDoor', w, top - lo, 0.06, c, lo, t * 0.4);
    for (let y = lo + 0.5; y < top; y += 0.5) B('frame', w, 0.02, 0.075, c, y, t * 0.4);
  } else if (kind === 'grille' || kind === 'gate') {
    const top = Math.min(o.yt, y1);
    if (kind === 'gate') B('frame', w, top - lo, 0.05, c, lo, t * 0.5);
    for (let u = o.s0 + 0.09; u < o.s1; u += 0.13) B('frame', 0.025, top - lo, 0.03, u, lo, t * 0.5 - 0.04);
    B('frame', w, 0.05, 0.06, c, lo + (top - lo) * 0.5, t * 0.5 - 0.04);
  }
  if (o.sur) {
    const sw = 0.16, sd = 0.06;
    B('trim', sw, hi - lo, sd, o.s0 - sw / 2, lo, -sd / 2); B('trim', sw, hi - lo, sd, o.s1 + sw / 2, lo, -sd / 2);
    if (archHere) { const g = new THREE.TorusGeometry(r + sw / 2, sw / 2, 8, 30, PI); g.translate(c, ys, 0); parts.push(['trim', g]); }
    else if (!arch && o.yt >= y0 && o.yt < y1) B('trim', w + 2 * sw, sw, sd, c, o.yt, -sd / 2);
  }
  for (const [mat, g] of parts) { const q = prep(g); q.applyMatrix4(m); add(group, mat, q); }
}
function glowPlane(o, m, t) {
  const w = o.s1 - o.s0, c = (o.s0 + o.s1) / 2, r = w / 2, ys = o.arch ? o.yt - r : o.yt;
  const sh = new THREE.Shape(); sh.moveTo(o.s0, o.yb); sh.lineTo(o.s1, o.yb); sh.lineTo(o.s1, ys);
  if (o.arch) sh.absarc(c, ys, r, 0, PI, false); else sh.lineTo(o.s0, ys);
  sh.lineTo(o.s0, o.yb);
  const g = prep(new THREE.ShapeGeometry(sh, 12)); g.translate(0, 0, t * 0.55 + 0.15); g.applyMatrix4(m);
  add(G.glow, 'glow', g);
}
// Карниз: ступенчатый профиль вдоль наружной грани
function cornice(a, b, inside, group, steps) {
  const W = wallFrame(a, b, inside);
  for (const [y0, y1, p, mat = 'trim'] of steps) {
    const g = prep(new THREE.BoxGeometry(W.L + 2 * p, y1 - y0, p + 0.03));
    g.translate(W.L / 2, (y0 + y1) / 2, -p / 2 + 0.015); g.applyMatrix4(W.m); add(group, mat, g);
  }
}
const CORNICE = [[8.95, 9.5, 0.05], [9.5, 9.75, 0.2], [9.75, 10.0, 0.38], [10.0, EAVE, 0.55]];
const WING_CORNICE = [[WING - 0.3, WING, 0.12], [WING, WING + 0.2, 0.3], [WING + 0.2, WING + 0.35, 0.45]];

// Вальмовая кровля по прямоугольнику
function hipRoof(x0, z0, x1, z1, yb, rise, group, mat = 'roof', soffit = true) {
  const W = x1 - x0, D = z1 - z0, top = yb + rise;
  const A = [x0, yb, z0], B = [x1, yb, z0], C = [x1, yb, z1], Dd = [x0, yb, z1];
  let tris;
  if (W >= D) { const h = D / 2, r1 = [x0 + h, top, (z0 + z1) / 2], r2 = [x1 - h, top, (z0 + z1) / 2]; tris = [[A, B, r2], [A, r2, r1], [B, C, r2], [C, Dd, r1], [C, r1, r2], [Dd, A, r1]]; }
  else { const h = W / 2, r1 = [(x0 + x1) / 2, top, z0 + h], r2 = [(x0 + x1) / 2, top, z1 - h]; tris = [[A, B, r1], [B, C, r2], [B, r2, r1], [C, Dd, r2], [Dd, A, r1], [Dd, r1, r2]]; }
  const pos = [], uv = [], v3 = a => new THREE.Vector3(...a);
  for (let [p, q, s] of tris) {
    let P0 = v3(p), P1 = v3(q), P2 = v3(s);
    let n = new THREE.Vector3().subVectors(P1, P0).cross(new THREE.Vector3().subVectors(P2, P0));
    if (n.y < 0) { [P1, P2] = [P2, P1]; n.negate(); }
    n.normalize();
    const e = new THREE.Vector3(n.x, 0, n.z); if (e.lengthSq() < 1e-6) e.set(1, 0, 0); e.normalize();
    const along = new THREE.Vector3(-e.z, 0, e.x), up = new THREE.Vector3().crossVectors(n, along).normalize(); if (up.y < 0) up.negate();
    for (const V of [P0, P1, P2]) { pos.push(V.x, V.y, V.z); uv.push(V.dot(along), V.dot(up)); }
  }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2)); g.computeVertexNormals();
  add(group, mat, g);
  if (soffit) { const s = flat(rect(x0, z0, x1, z1), yb - 0.02); s.rotateX(0); const f = s.clone(); f.scale(1, 1, 1); flipDown(f); add(group, 'trim', f); }
}
function flipDown(g) { const p = g.attributes.position; for (let i = 0; i < p.count; i += 3) { const x = p.getX(i + 1), y = p.getY(i + 1), z = p.getZ(i + 1); p.setXYZ(i + 1, p.getX(i + 2), p.getY(i + 2), p.getZ(i + 2)); p.setXYZ(i + 2, x, y, z); } g.computeVertexNormals(); }

// Внутренние стены: [x1,z1,x2,z2, толщина]; верхний срез — тёмный, как в архитектурном разрезе
function walls(group, list, y0, h, mat = 'wallIn', capMat = 'cap') {
  for (const [x1, z1, x2, z2, t = 0.2] of list) {
    const L = Math.hypot(x2 - x1, z2 - z1), g = prep(boxG(L + t, h, t, 0, 0, 0));
    g.rotateY(-Math.atan2(z2 - z1, x2 - x1)); g.translate((x1 + x2) / 2, y0, (z1 + z2) / 2);
    const [side, top] = splitCap(g, y0 + h); add(group, mat, side); if (top) add(group, capMat, top);
  }
}

// ---------- Мебель: всё из простых форм, лицом к +z ----------
const RB = {};
function rboxG(w, h, d, r) { const k = [w, h, d, r].map(v => v.toFixed(3)).join(); if (!RB[k]) { RB[k] = new RoundedBoxGeometry(w, h, d, 2, Math.max(0.002, Math.min(r, w / 2 - 0.002, h / 2 - 0.002, d / 2 - 0.002))); } return RB[k].clone(); }
class Asm {
  constructor(group, m = new THREE.Matrix4()) { this.group = group; this.m = m; }
  at(x, y, z, ry = 0) { return new Asm(this.group, this.m.clone().multiply(new THREE.Matrix4().makeRotationY(ry).setPosition(x, y, z))); }
  put(mat, g) { g = prep(g); g.applyMatrix4(this.m); add(this.group, mat, g); }
  box(mat, w, h, d, x = 0, y = 0, z = 0, ry = 0) { this.put(mat, boxG(w, h, d, x, y, z, ry)); }
  rbox(mat, w, h, d, x = 0, y = 0, z = 0, r = 0.05) { const g = rboxG(w, h, d, r); g.translate(x, y + h / 2, z); this.put(mat, g); }
  cyl(mat, rt, rb, h, x = 0, y = 0, z = 0, seg = 20) { const g = new THREE.CylinderGeometry(rt, rb, h, seg); g.translate(x, y + h / 2, z); this.put(mat, g); }
  ball(mat, r, x, y, z, det = 1) { const g = new THREE.IcosahedronGeometry(r, det); g.translate(x, y, z); this.put(mat, g); }
}
const F = {
  sofa(a, len = 2.8, dep = 1.0, mat = 'fabric') {
    a.rbox(mat, len, 0.42, dep); a.rbox(mat, len, 0.8, 0.24, 0, 0, -dep / 2 + 0.12, 0.06);
    a.rbox(mat, 0.22, 0.62, dep, -len / 2 + 0.11, 0, 0); a.rbox(mat, 0.22, 0.62, dep, len / 2 - 0.11, 0, 0);
    const n = Math.max(2, Math.round((len - 0.44) / 0.95)), cw = (len - 0.44) / n;
    for (let i = 0; i < n; i++) { const x = -len / 2 + 0.22 + cw * (i + 0.5); a.rbox(mat, cw - 0.03, 0.14, dep - 0.28, x, 0.42, 0.1, 0.05); a.rbox(mat, cw - 0.06, 0.42, 0.18, x, 0.5, -dep / 2 + 0.33, 0.07); }
  },
  arm(a, mat = 'fabric') {
    a.rbox(mat, 0.8, 0.28, 0.78, 0, 0.16, 0); a.rbox(mat, 0.8, 0.5, 0.16, 0, 0.38, -0.31, 0.06);
    a.rbox(mat, 0.13, 0.3, 0.78, -0.335, 0.38, 0); a.rbox(mat, 0.13, 0.3, 0.78, 0.335, 0.38, 0);
    for (const sx of [-0.3, 0.3]) for (const sz of [-0.28, 0.28]) a.cyl('walnut', 0.02, 0.015, 0.16, sx, 0, sz, 6);
  },
  bed(a, w = 2.0, l = 2.2) {
    a.rbox('walnut', w + 0.1, 0.3, l, 0, 0.06, 0, 0.03); a.rbox('linen', w, 0.26, l - 0.1, 0, 0.34, 0.02, 0.07);
    a.rbox('fabric2', w + 0.06, 0.07, l * 0.5, 0, 0.58, l * 0.22, 0.03);
    for (const sx of [-w / 4, w / 4]) a.rbox('linen', w / 2 - 0.14, 0.16, 0.45, sx, 0.6, -l / 2 + 0.36, 0.07);
    a.rbox('fabric2', w + 0.5, 1.25, 0.14, 0, 0, -l / 2 - 0.06, 0.05);
  },
  night(a) { a.rbox('walnut', 0.55, 0.5, 0.42); a.cyl('brass', 0.07, 0.09, 0.04, 0, 0.5, 0); a.cyl('brass', 0.01, 0.01, 0.24, 0, 0.54, 0, 6); a.cyl('lamp', 0.12, 0.16, 0.22, 0, 0.74, 0); },
  slabTable(a, w, d, h = 0.38, mat = 'stone') { a.rbox(mat, w, h, d, 0, 0, 0, 0.03); },
  round(a, r = 0.45, h = 0.55, mat = 'walnut') { a.cyl(mat, r, r, 0.04, 0, h - 0.04, 0, 28); a.cyl(mat, 0.06, 0.06, h - 0.04, 0, 0, 0, 10); a.cyl(mat, r * 0.55, r * 0.6, 0.03, 0, 0, 0, 20); },
  table(a, w, d, h = 0.75, top = 'stone', legs = 'walnut') { a.box(top, w, 0.05, d, 0, h - 0.05, 0); a.box(legs, 0.12, h - 0.05, d * 0.5, -w / 2 + 0.6, 0, 0); a.box(legs, 0.12, h - 0.05, d * 0.5, w / 2 - 0.6, 0, 0); },
  chair(a, mat = 'fabric2') { a.rbox(mat, 0.5, 0.09, 0.5, 0, 0.42, 0, 0.03); a.rbox(mat, 0.5, 0.52, 0.08, 0, 0.47, -0.22, 0.03); for (const sx of [-0.21, 0.21]) for (const sz of [-0.2, 0.2]) a.cyl('walnut', 0.017, 0.014, 0.42, sx, 0, sz, 6); },
  stool(a) { a.cyl('fabric2', 0.19, 0.19, 0.07, 0, 0.7, 0); a.cyl('brass', 0.018, 0.018, 0.7, 0, 0, 0, 6); a.cyl('brass', 0.17, 0.18, 0.02, 0, 0, 0, 18); },
  tv(a, w = 1.9, y = 1.05) { a.box('tv', w, w * 0.56, 0.05, 0, y, 0); },
  console(a, len, d = 0.45, h = 0.5) { a.box('walnut', len, h - 0.06, d, 0, 0.06, 0); a.box('black', len - 0.12, 0.06, d - 0.08, 0, 0, 0); },
  wardrobe(a, len, h = 2.6, d = 0.6) { a.box('oak', len, h, d); for (let x = -len / 2 + 0.6; x < len / 2 - 0.1; x += 0.6) a.box('walnut', 0.015, h - 0.1, 0.01, x, 0.05, d / 2 + 0.006); },
  counter(a, len) { a.box('walnut', len, 0.86, 0.65, 0, 0.04, 0); a.box('stoneW', len, 0.04, 0.68, 0, 0.9, 0.015); a.box('black', len - 0.1, 0.04, 0.58, 0, 0, -0.02); },
  tall(a, len, h = 2.4) { a.box('walnut', len, h, 0.65); for (let x = -len / 2 + 0.6; x < len / 2 - 0.1; x += 0.6) a.box('black', 0.012, h - 0.1, 0.01, x, 0.05, 0.33); },
  tub(a, len = 1.8, w = 0.85) { const g = new THREE.CylinderGeometry(1, 0.9, 0.58, 40); g.scale(len / 2, 1, w / 2); g.translate(0, 0.29, 0); a.put('ceramic', g); const q = new THREE.CylinderGeometry(1, 1, 0.02, 40); q.scale(len / 2 - 0.07, 1, w / 2 - 0.07); q.translate(0, 0.5, 0); a.put('water', q); },
  vanity(a, len, sinks = 2) { a.box('walnut', len, 0.42, 0.5, 0, 0.42, 0); a.box('stoneW', len, 0.04, 0.52, 0, 0.84, 0); for (let i = 0; i < sinks; i++) a.cyl('ceramic', 0.2, 0.16, 0.12, -len / 2 + len * (i + 0.5) / sinks, 0.88, 0.02, 24); a.box('mirror', len * 0.9, 0.95, 0.02, 0, 1.15, -0.24); },
  wc(a) { a.rbox('ceramic', 0.38, 0.4, 0.55, 0, 0, 0.05, 0.12); a.rbox('ceramic', 0.4, 0.45, 0.14, 0, 0.32, -0.22, 0.04); },
  shower(a, w, d) { a.box('stoneW', w, 0.04, d); a.box('glassIn', w, 2.0, 0.02, 0, 0.04, d / 2); a.box('glassIn', 0.02, 2.0, d, w / 2, 0.04, 0); a.cyl('brass', 0.14, 0.14, 0.02, 0, 2.15, -d / 4, 20); },
  car(a, mat) {
    a.rbox(mat, 1.92, 0.7, 4.85, 0, 0.3, 0, 0.18); a.rbox(mat, 1.7, 0.55, 2.6, 0, 0.92, -0.25, 0.22); a.rbox('tv', 1.72, 0.42, 2.45, 0, 0.98, -0.25, 0.18);
    for (const sx of [-0.86, 0.86]) for (const sz of [-1.5, 1.5]) { const g = new THREE.CylinderGeometry(0.36, 0.36, 0.26, 20); g.rotateZ(PI / 2); g.translate(sx, 0.36, sz); a.put('rubber', g); }
    a.box('lamp', 1.5, 0.06, 0.03, 0, 0.78, 2.42); a.box('fire', 1.5, 0.05, 0.03, 0, 0.82, -2.42);
  },
  plant(a, s = 1) { a.cyl('pot', 0.26 * s, 0.2 * s, 0.5 * s, 0, 0, 0, 16); a.ball('leaf', 0.42 * s, 0, 0.95 * s, 0); a.ball('leaf', 0.32 * s, 0.18 * s, 1.3 * s, 0.08 * s); a.ball('leaf', 0.3 * s, -0.16 * s, 1.22 * s, -0.1 * s); },
  olive(a, s = 1) { a.cyl('pot', 0.42 * s, 0.34 * s, 0.7 * s, 0, 0, 0, 18); a.cyl('trunk', 0.05 * s, 0.08 * s, 1.4 * s, 0, 0.7 * s, 0, 8); for (let i = 0; i < 5; i++) a.ball('leaf', R(0.35, 0.55) * s, R(-0.4, 0.4) * s, R(2.0, 2.6) * s, R(-0.4, 0.4) * s); },
  rug(a, w, d, mat = 'rug') { a.box(mat, w, 0.012, d); },
  desk(a, w = 1.8, d = 0.75) { a.box('walnut', w, 0.05, d, 0, 0.7, 0); a.box('walnut', 0.06, 0.7, d - 0.1, -w / 2 + 0.05, 0, 0); a.box('walnut', 0.06, 0.7, d - 0.1, w / 2 - 0.05, 0, 0); a.cyl('brass', 0.01, 0.01, 0.4, w / 2 - 0.25, 0.75, -0.15, 6); a.cyl('lamp', 0.1, 0.12, 0.14, w / 2 - 0.25, 1.12, -0.15); },
  shelves(a, len, h = 2.5, d = 0.35) {
    a.box('walnut', len, h, 0.04, 0, 0, -d / 2 + 0.02);
    for (let y = 0; y <= h; y += h / 5) a.box('walnut', len, 0.03, d, 0, y, 0);
    for (let y = 0; y < h - 0.2; y += h / 5) for (let x = -len / 2 + 0.06; x < len / 2 - 0.1;) { const bw = R(0.03, 0.06), bh = R(0.22, 0.34); if (rnd() > 0.2) a.box(rnd() > 0.5 ? 'fabric2' : (rnd() > 0.5 ? 'velvet' : 'linen'), bw, bh, d * 0.75, x, y + 0.03, 0); x += bw + 0.005; }
  },
  pendant(a, len, y) { a.box('lamp', len, 0.05, 0.08, 0, y, 0); a.box('black', 0.01, 0.6, 0.01, -len / 2 + 0.1, y + 0.05, 0); a.box('black', 0.01, 0.6, 0.01, len / 2 - 0.1, y + 0.05, 0); },
  chandelier(a, r, y, n = 18) { const g = new THREE.TorusGeometry(r, 0.025, 6, 48); g.rotateX(PI / 2); g.translate(0, y, 0); a.put('brass', g); for (let i = 0; i < n; i++) { const t = i / n * PI * 2; a.ball('lamp', 0.07, Math.cos(t) * r, y - 0.08, Math.sin(t) * r, 1); } a.box('brass', 0.015, 1.4, 0.015, 0, y, 0); },
  bench(a, len) { a.rbox('fabric2', len, 0.45, 0.45, 0, 0, 0, 0.04); },
  washer(a) { a.box('ceramic', 0.6, 0.85, 0.6); const g = new THREE.CylinderGeometry(0.2, 0.2, 0.03, 24); g.rotateX(PI / 2); g.translate(0, 0.5, 0.31); a.put('tv', g); },
  kazan(a) { a.cyl('brick', 0.48, 0.52, 0.75, 0, 0, 0, 20); const g = new THREE.SphereGeometry(0.4, 20, 10, 0, PI * 2, PI / 2, PI / 2); g.translate(0, 0.78, 0); a.put('black', g); a.cyl('black', 0.42, 0.42, 0.04, 0, 0.74, 0, 24); },
  fireWall(a) { a.box('stoneW', 0.5, 3.0, 2.4); a.box('fire', 0.03, 0.35, 1.3, -0.26, 0.55, 0); a.box('black', 0.04, 0.6, 1.5, -0.26, 0.4, 0); a.box('tv', 0.04, 0.9, 1.6, 0.27, 1.45, 0); },
};

// ---------- Данные проекта: этажи и помещения (из спецификаций) ----------
const FLOORS = [
  null,
  { n: 1, title: '1 этаж', area: '537,78 м²', ceil: '3,8 м · холл 8 м', rooms: 'Холл, кухня, 2 спальни, терраса', y: FL1 },
  { n: 2, title: '2 этаж', area: '246,00 м²', ceil: '3,8 м', rooms: '3 спальни, кабинет, прачечная', y: FL2 },
];
const ROOMS = {
  1: [
    { n: '01', name: 'Холл-гостиная', area: '122,80 м²', text: 'Двусветный зал высотой 8 м: мягкая группа, телевизионная зона и выход к парадной лестнице.', pos: [20.8, 11.5], eye: [23.4, 20.6], look: [18.6, 3.2, 8.6] },
    { n: '02', name: 'Кухня', area: '37,34 м²', text: 'Остров 3,0 × 1,0 м с барной стойкой на четверых, кухонный фронт 5,7 м, открыта в холл.', pos: [20.5, 4.0], eye: [22.9, 9.6], look: [19.4, 1.0, 1.6] },
    { n: '03', name: 'Мягкая зона', area: '53,33 м²', text: 'Вторая гостиная за стеклянной перегородкой: два дивана, кресла, телевизор.', pos: [20.8, 26.0], eye: [23.3, 21.8], look: [18.2, 1.0, 28.6] },
    { n: '04', name: 'Мастер-спальня', area: '40,93 м² + санузел 10,80 м²', text: 'Кровать 2,0 × 2,4 м, гардероб во всю стену, выход на террасу вдоль улицы.', pos: [28.6, 9.6], eye: [25.0, 12.1], look: [30.6, 1.0, 7.4] },
    { n: '05', name: 'Родительская спальня', area: '36,31 м² + санузел 10,80 м²', text: 'Кровать у глухой стены, кресла у окна, рабочее место и гардероб.', pos: [28.6, 26.6], eye: [25.2, 24.3], look: [30.6, 1.0, 29.0] },
    { n: '06', name: 'Парадная лестница', area: 'Марш 2,4 м', text: 'Центральный марш к площадке у арочного окна 7,6 м, дальше два марша на галерею.', pos: [28.0, 18.2], eye: [30.4, 18.2, 3.75], look: [20.0, 3.2, 14.8] },
    { n: '07', name: 'Гараж', area: '47,37 м²', text: 'Два машино-места, ворота 5,0 м на улицу, лестница в подвал.', pos: [30.0, 3.5], eye: [26.6, 6.2], look: [33.2, 1.0, 1.4] },
    { n: '08', name: 'Крытая терраса', area: '90,88 м²', text: 'Лаунж у камина и обеденный стол на 14 персон под двумя зенитными фонарями.', pos: [8.0, 3.0], eye: [15.6, 5.4], look: [2.0, 1.4, 1.6] },
    { n: '09', name: 'Летняя кухня', area: 'Открыта во двор', text: 'Столешница и два казана под крышей крыла, за стеной — второй гараж 32,48 м².', pos: [1.0, 25.5], eye: [4.4, 27.2], look: [0.4, 0.7, 26.0] },
  ],
  2: [
    { n: '01', name: 'Спальня 2', area: '44,08 м²', text: 'Кровать у отдельно стоящей стенки-изголовья, гардероб, кресло у окна.', pos: [30.0, 3.6], eye: [27.3, 6.6], look: [32.6, 1.0, 1.0] },
    { n: '02', name: 'Спальня 1', area: '38,70 м²', text: 'Кровать, рабочее место и гардероб, два арочных окна во двор.', pos: [19.8, 3.0], eye: [22.3, 6.7], look: [17.4, 1.0, 0.8] },
    { n: '03', name: 'Прачечная', area: '35,94 м²', text: 'Стиральные и сушильные машины, стол для глажки и шкафы хранения.', pos: [28.6, 11.2], eye: [26.6, 14.8], look: [31.0, 1.0, 8.0] },
    { n: '04', name: 'Галерея', area: 'Над холлом', text: 'Обходная галерея над двусветным холлом, отсюда видна гостиная и кухня.', pos: [25.0, 11.0], eye: [24.3, 8.4], look: [19.8, -3.4, 12.4] },
    { n: '05', name: 'Мастер-спальня', area: '36,31 м² + санузел 10,80 м²', text: 'Кровать с видом на окна, зона с креслами, санузел с ванной у окна.', pos: [28.5, 26.4], eye: [25.2, 24.7], look: [30.4, 0.8, 28.0] },
    { n: '06', name: 'Кабинет', area: '58,23 м²', text: 'Рабочий стол, библиотека во всю стену и мягкая зона для гостей.', pos: [20.5, 25.4], eye: [23.3, 21.8], look: [17.4, 1.2, 28.8] },
  ],
};
const YARD = [
  { n: '1', name: 'Двор', sub: 'Газоны и мощение', eye: [4.0, 1.7, 28.8], look: [13.5, 4.2, 9.0], pin: [8.0, 1.0, 22.0] },
  { n: '2', name: 'Парадный вход', sub: 'Арка 3,4 × 7,6 м', eye: [9.6, 1.7, 18.2], look: [16.6, 5.2, 18.2], pin: [16.0, 2.5, 18.2] },
  { n: '3', name: 'Крытая терраса', sub: 'Вид из двора', eye: [9.2, 1.7, 12.6], look: [9.0, 2.4, 2.0], pin: [9.0, 2.4, 6.4] },
  { n: '4', name: 'Фасад с улицы', sub: 'Восточная сторона', eye: [44.5, 1.7, 25.0], look: [31.5, 6.4, 12.5], pin: [34.5, 5.0, 16.0] },
];

// ======================= ПОСТРОЕНИЕ =======================
const HOUSE_IN = [24, 15];
const B3 = (g1, g2, g3) => [[0, FL2, g1], [FL2, C2, g2], [C2, EAVE, g3]];
const MAIN_BANDS = B3(G.L1, G.L2, G.L3);
const tall = (s0, s1, extra = {}) => ({ s0, s1, yb: FL1, yt: 8.06, arch: true, mull: 2, tr: [3.3], sur: true, ...extra });
const small = (s0, s1) => ({ s0, s1, yb: 5.1, yt: 8.22, arch: true, mull: 2, tr: [7.0], sur: true });
const twoLevel = (s0, s1, yb = FL1, yt = 8.06) => ({ s0, s1, yb, yt, arch: true, mull: 2, tr: [3.3, 6.0], panels: [[4.2, 4.9]], sur: true });

function buildHouse() {
  // Цоколь и перекрытия
  add(G.L1, 'plinth', slab([[16.4, -0.25], [33.95, -0.25], [33.95, 7.15], [31.75, 7.15], [31.75, 29.95], [16.4, 29.95]], 0, FL1));
  add(G.L1, 'plinth', slab(rect(-6.15, -0.25, 16.4, 6.45), 0, FL1));
  add(G.L1, 'plinth', slab(rect(-6.15, 6.45, 2.15, 29.95), 0, FL1 - 0.02));
  const slabOuter = [[16.45, -0.2], [33.9, -0.2], [33.9, 7.1], [31.7, 7.1], [31.7, 29.9], [16.45, 29.9]];
  const voidHall = rect(16.85, 7.3, 24.0, 21.1), stairHole = rect(26.0, 15.3, 31.3, 21.1);
  const s2 = slab(slabOuter, C1, FL2 - C1, [voidHall, stairHole]);
  add(G.L2, 'wallIn', s2);
  add(G.L3, 'wallIn', slab(slabOuter, C2, 0.4));

  // Полы 1 этажа
  const y1 = FL1 + 0.003;
  add(G.L1, 'parquet', flat(rect(16.85, 0.2, 24.0, 29.5), y1));
  add(G.L1, 'parquet', flat(rect(24.0, 6.9, 31.3, 12.6), y1));
  add(G.L1, 'parquet', flat(rect(24.0, 23.8, 31.3, 29.5), y1));
  add(G.L1, 'parquet', flat(rect(24.0, 12.6, 25.6, 23.8), y1));
  add(G.L1, 'floorStone', flat(rect(16.85, 16.7, 19.4, 22.5), y1 + 0.002));
  add(G.L1, 'floorStone', flat(rect(25.6, 12.6, 31.3, 23.8), y1));
  add(G.L1, 'floorStone', flat(rect(24.0, 0.2, 25.9, 6.9), y1));
  add(G.L1, 'concrete', flat(rect(25.9, 0.2, 33.5, 6.9), y1));
  // Полы 2 этажа
  const y2 = FL2 + 0.003;
  for (const r of [[16.85, 0.2, 22.86, 7.3], [22.86, 4.68, 26.7, 7.3], [26.7, 0.2, 33.5, 6.7], [26.7, 6.7, 31.3, 7.3], [24.0, 7.3, 26.1, 15.3], [24.0, 15.3, 26.0, 21.1], [16.85, 21.1, 26.5, 29.5], [26.5, 24.14, 31.3, 29.5]])
    add(G.L2, 'parquet', flat(rect(...r), y2));
  add(G.L2, 'floorStone', flat(rect(22.86, 0.2, 26.7, 4.68), y2));
  add(G.L2, 'floorStone', flat(rect(26.1, 7.3, 31.3, 15.3), y2));
  add(G.L2, 'floorStone', flat(rect(26.5, 21.1, 31.3, 24.14), y2));

  // Фасад во двор (запад)
  const zs = z => z + 0.25;
  facade({ a: [16.4, -0.25], b: [16.4, 29.95], inside: HOUSE_IN, bands: MAIN_BANDS, openings: [
    small(zs(0.25), zs(2.0)), small(zs(2.48), zs(4.23)), small(zs(4.71), zs(6.46)),
    { s0: zs(4.8), s1: zs(5.9), yb: FL1, yt: 2.85, mull: 1 },
    tall(zs(8.01), zs(10.01)), tall(zs(10.36), zs(12.36)),
    { s0: zs(16.51), s1: zs(19.91), yb: FL1, yt: 8.06, arch: true, mull: 4, tr: [3.25, 5.2] },
    twoLevel(zs(24.06), zs(26.06)), twoLevel(zs(26.41), zs(28.41)),
  ] });
  // Портал из серого мрамора
  facade({ a: [16.05, 15.11], b: [16.05, 21.31], t: 0.35, inside: HOUSE_IN, mat: 'marble', glass: true, bands: MAIN_BANDS, openings: [
    { s0: 1.4, s1: 4.8, yb: FL1, yt: 8.06, arch: true, kind: 'open', sur: true },
  ] });
  // Север (торец над гаражом и кухней)
  facade({ a: [16.4, -0.25], b: [33.95, -0.25], inside: HOUSE_IN, bands: MAIN_BANDS, openings: [
    small(1.8, 3.55), small(4.2, 5.95), small(11.6, 13.35), small(14.5, 16.25),
  ] });
  // Гаражный блок на линии улицы
  facade({ a: [33.95, -0.25], b: [33.95, 7.15], inside: HOUSE_IN, bands: MAIN_BANDS, openings: [
    { s0: 1.2, s1: 6.2, yb: 0.05, yt: 3.5, kind: 'garage' },
    small(0.325, 2.075), small(2.575, 4.325), small(4.825, 6.575),
  ] });
  facade({ a: [33.95, 7.15], b: [31.75, 7.15], inside: HOUSE_IN, bands: MAIN_BANDS });
  // Уличный фасад основного объёма
  const zs2 = z => z - 7.15;
  facade({ a: [31.75, 7.15], b: [31.75, 29.95], inside: HOUSE_IN, bands: MAIN_BANDS, openings: [
    twoLevel(zs2(7.36), zs2(9.36), 0.6, 8.1), twoLevel(zs2(9.86), zs2(11.86), 0.6, 8.1),
    { s0: zs2(16.01), s1: zs2(19.41), yb: 0.6, yt: 8.2, arch: true, mull: 4, tr: [2.6, 4.8], sur: true },
    twoLevel(zs2(23.57), zs2(25.57), 0.6, 8.1), twoLevel(zs2(26.07), zs2(28.07), 0.6, 8.1),
  ] });
  // Южный торец
  const xs = x => 31.75 - x;
  facade({ a: [31.75, 29.95], b: [16.4, 29.95], inside: HOUSE_IN, bands: MAIN_BANDS, openings: [
    twoLevel(xs(31.0), xs(29.7)), twoLevel(xs(26.7), xs(25.1)), twoLevel(xs(23.0), xs(21.0)), twoLevel(xs(20.0), xs(18.0)),
  ] });
  // Пилястры двора, тяги и карнизы
  for (const [z0, z1] of [[12.71, 14.21], [22.21, 23.71]]) add(G.L3, 'trim', boxG(0.06, 8.5, z1 - z0, 16.37, FL1, (z0 + z1) / 2));
  for (const [z0, z1] of [[12.71, 14.21], [22.21, 23.71]]) { add(G.L1, 'trim', boxG(0.06, FL2 - FL1, z1 - z0, 16.37, FL1, (z0 + z1) / 2)); add(G.L2, 'trim', boxG(0.06, C2 - FL2, z1 - z0, 16.37, FL2, (z0 + z1) / 2)); }
  G.L3.children.length; // (пилястры аттика)
  cornice([33.95, -0.25], [33.95, 7.15], HOUSE_IN, G.L2, [[4.55, 4.95, 0.12]]);
  cornice([16.4, -0.25], [33.95, -0.25], HOUSE_IN, G.L2, [[4.55, 4.95, 0.12]]);
  for (const [a, b] of [[[16.4, -0.25], [16.4, 29.95]], [[16.4, -0.25], [33.95, -0.25]], [[33.95, -0.25], [33.95, 7.15]], [[33.95, 7.15], [31.75, 7.15]], [[31.75, 7.15], [31.75, 29.95]], [[31.75, 29.95], [16.4, 29.95]], [[16.05, 15.11], [16.05, 21.31]]])
    cornice(a, b, HOUSE_IN, G.L3, CORNICE);
  // Кровля: основная вальма, вальма над гаражным блоком, вальма над порталом
  hipRoof(15.85, -0.8, 32.3, 30.5, EAVE, RISE, G.L3);
  hipRoof(15.85, -0.8, 34.5, 7.7, EAVE, 1.06, G.L3);
  hipRoof(15.5, 14.56, 20.0, 21.86, EAVE, 2.25, G.L3);

  // ----- Внутренние стены 1 этажа -----
  walls(G.L1, [
    [24.0, 0.2, 24.0, 6.9, 0.4], [24.0, 6.9, 24.0, 12.6, 0.4], [24.0, 23.8, 24.0, 29.5, 0.4],
    [24.0, 6.9, 31.3, 6.9, 0.4], [25.9, 0.2, 25.9, 6.9], [24.0, 4.6, 25.9, 4.6, 0.15],
    [25.45, 12.6, 31.3, 12.6], [25.6, 12.6, 25.6, 13.4], [25.6, 14.3, 25.6, 15.2], [24.2, 15.2, 31.3, 15.2],
    [25.6, 21.3, 31.3, 21.3], [25.6, 21.3, 25.6, 22.0], [25.6, 22.9, 25.6, 23.8], [25.45, 23.8, 31.3, 23.8],
    [19.4, 21.0, 20.0, 21.0], [23.25, 21.0, 24.0, 21.0],
    [16.85, 16.7, 19.4, 16.7], [19.4, 16.7, 19.4, 17.6], [19.4, 18.6, 19.4, 22.5], [16.85, 20.4, 17.0, 20.4], [17.8, 20.4, 19.4, 20.4], [16.85, 22.5, 19.4, 22.5],
  ], FL1, C1 - FL1);
  // стеклянная раздвижная перегородка холл / мягкая зона
  add(G.L1, 'glassIn', boxG(3.25, C1 - FL1 - 0.6, 0.03, 21.625, FL1, 21.0));
  for (const x of [20.0, 21.6, 23.25]) add(G.L1, 'frame', boxG(0.05, C1 - FL1 - 0.6, 0.06, x, FL1, 21.0));
  add(G.L1, 'wallIn', boxG(3.25, 0.6, 0.2, 21.625, C1 - 0.6, 21.0));
  // ----- Внутренние стены 2 этажа -----
  walls(G.L2, [
    [16.85, 7.3, 24.2, 7.3], [25.8, 7.3, 31.3, 7.3],
    [26.7, 0.2, 26.7, 5.0], [26.7, 6.0, 26.7, 7.3], [22.86, 0.2, 22.86, 5.2], [22.86, 6.2, 22.86, 7.3],
    [22.86, 2.48, 26.7, 2.48, 0.15], [22.86, 4.68, 24.0, 4.68, 0.15], [24.8, 4.68, 26.7, 4.68, 0.15],
    [26.1, 7.3, 26.1, 10.9], [26.1, 12.0, 26.1, 15.3], [26.1, 15.3, 31.3, 15.3],
    [16.85, 21.1, 22.8, 21.1], [23.8, 21.1, 24.3, 21.1], [25.3, 21.1, 31.3, 21.1],
    [24.0, 21.1, 24.0, 29.5, 0.4], [26.5, 21.1, 26.5, 24.14], [26.5, 24.14, 27.0, 24.14], [27.9, 24.14, 31.3, 24.14],
  ], FL2, C2 - FL2);
  // Парапет галереи и проёма лестницы (сплошной, как на рендере)
  walls(G.L2, [[24.0, 7.3, 24.0, 21.1, 0.14], [26.0, 16.8, 26.0, 19.6, 0.14]], FL2, 1.05, 'wallIn', 'trim');
}

function buildStair() {
  const g = G.L1, land = FL1 + 2.1, n = 12, rise = 2.1 / n, run = 3.6 / n;
  for (let i = 0; i < n; i++) add(g, 'floorStone', boxG(run + 0.01, FL1 + rise * (i + 1) - FL1, 2.4, 26.0 + run * (i + 0.5), FL1, 18.2));
  // нижние ступени-подиумы со скруглёнными концами
  for (const [ext, h, x0] of [[0.9, 0.12, 25.35], [0.5, 0.06, 25.65]]) {
    const sh = new THREE.Shape(); const w = 2.4 + ext, r = 0.32;
    sh.moveTo(x0, -(18.2 - w / 2)); sh.lineTo(26.0, -(18.2 - w / 2)); sh.lineTo(26.0, -(18.2 + w / 2)); sh.lineTo(x0, -(18.2 + w / 2));
    sh.absarc(x0, -(18.2 + w / 2) + r, r, -PI / 2, -PI, true); sh.lineTo(x0 - r, -(18.2 - w / 2) - r); sh.absarc(x0, -(18.2 - w / 2) - r, r, PI, PI / 2, true);
    const q = new THREE.ExtrudeGeometry(sh, { depth: h, bevelEnabled: false, curveSegments: 8 }); q.rotateX(-PI / 2); q.translate(0, FL1, 0); add(g, 'floorStone', q);
  }
  // площадка и сплошные ограждения-«щёки» с волютами
  add(g, 'floorStone', boxG(1.7, 0.25, 5.5, 30.45, land - 0.25, 18.2));
  add(g, 'wallIn', boxG(1.7, land - 0.25 - FL1, 0.2, 30.45, FL1, 15.55));
  const cheek = (z, x0, x1, ya, yb, bottom, group) => {
    const sh = new THREE.Shape([new THREE.Vector2(x0, bottom(x0, ya)), new THREE.Vector2(x1, bottom(x1, yb)), new THREE.Vector2(x1, yb + 0.95), new THREE.Vector2(x0, ya + 0.95)]);
    const q = new THREE.ExtrudeGeometry(sh, { depth: 0.14, bevelEnabled: false }); q.translate(0, 0, z - 0.07); add(group, 'wallIn', q);
  };
  for (const z of [16.93, 19.47]) { cheek(z, 26.0, 29.6, FL1, land, () => FL1, g); add(g, 'wallIn', (() => { const q = new THREE.CylinderGeometry(0.26, 0.26, 1.0, 20); q.translate(25.9, FL1 + 0.5, z); return q; })()); }
  // верхние марши к галерее — консольные, с наклонным потолком
  for (const zc of [16.15, 20.25]) {
    for (let i = 0; i < n; i++) add(G.L2, 'floorStone', boxG(run + 0.01, rise + 0.04, 1.3, 29.6 - run * (i + 0.5), land + rise * i, zc));
    const sh = new THREE.Shape([new THREE.Vector2(29.6, land - 0.3), new THREE.Vector2(26.0, FL2 - 0.3), new THREE.Vector2(26.0, FL2), new THREE.Vector2(29.6, land)]);
    const q = new THREE.ExtrudeGeometry(sh, { depth: 1.3, bevelEnabled: false }); q.translate(0, 0, zc - 0.65); add(G.L2, 'wallIn', q);
    const zin = zc < 18 ? 16.87 : 19.53;
    cheek(zin, 26.0, 29.6, FL2, land, (x, y) => y - 0.3, G.L2);
  }
}

function buildWings() {
  const CT_IN = [8, 3], LW_IN = [-3, 15];
  const WB = [[0, WING, G.L1]];
  // Крытая терраса: северная стена, фасад во двор с пятью раздвижными витражами
  facade({ a: [-0.2, -0.25], b: [16.4, -0.25], inside: CT_IN, bands: WB });
  const cs = x => x - 2.15, slide = (x0, x1) => ({ s0: cs(x0), s1: cs(x1), yb: FL1, yt: 3.75, mull: 2, tr: [3.15] });
  facade({ a: [2.15, 6.45], b: [16.4, 6.45], inside: CT_IN, bands: WB, openings: [slide(3.0, 5.0), slide(5.6, 7.8), slide(8.6, 10.6), slide(11.2, 13.3), slide(14.1, 16.0)] });
  // Левое крыло: свободная зона, гараж и летняя кухня
  facade({ a: [-6.15, -0.25], b: [-6.15, 29.95], inside: LW_IN, bands: WB });
  facade({ a: [-6.15, -0.25], b: [-0.2, -0.25], inside: LW_IN, bands: WB });
  const ls = z => z - 6.45, big = (z0, z1) => ({ s0: ls(z0), s1: ls(z1), yb: FL1, yt: 3.6, mull: 2, tr: [2.9] });
  facade({ a: [2.15, 6.45], b: [2.15, 29.95], inside: LW_IN, bands: WB, openings: [
    big(8.44, 10.64), big(12.14, 14.34), big(15.84, 18.04), { s0: ls(21.05), s1: ls(21.95), yb: FL1, yt: 2.6, mull: 1 },
    { s0: ls(22.6), s1: ls(25.0), yb: FL1, yt: 3.3, kind: 'open' }, { s0: ls(26.0), s1: ls(28.4), yb: FL1, yt: 3.3, kind: 'open' },
  ] });
  facade({ a: [2.15, 29.95], b: [-6.15, 29.95], inside: LW_IN, bands: WB, openings: [{ s0: 3.15, s1: 7.15, yb: 0.05, yt: 2.7, kind: 'garage' }] });
  walls(G.L1, [[-0.2, -0.25, -0.2, 6.45, 0.45], [-0.2, 6.45, 2.15, 6.45, 0.45], [-6.15, 20.6, 1.9, 20.6], [-6.15, 23.2, -0.1, 23.2], [-0.1, 21.3, -0.1, 29.5], [-6.15, 21.3, -0.6, 21.3]], FL1, WING - FL1);
  add(G.L1, 'floorStone', flat(rect(0.25, 0.2, 16.4, 6.0), FL1 + 0.003));
  add(G.L1, 'plinth', flat(rect(-5.7, 0.2, 1.7, 29.5), FL1 + 0.001));
  add(G.L1, 'floorStone', flat(rect(-0.1, 21.3, 1.7, 29.5), FL1 + 0.003));
  // Карнизы, кровли, зенитные фонари, потолок с проёмами света
  for (const [a, b, ins] of [[[-0.2, -0.25], [16.4, -0.25], CT_IN], [[2.15, 6.45], [16.4, 6.45], CT_IN], [[-6.15, -0.25], [-6.15, 29.95], LW_IN], [[-6.15, -0.25], [-0.2, -0.25], LW_IN], [[2.15, 6.45], [2.15, 29.95], LW_IN], [[2.15, 29.95], [-6.15, 29.95], LW_IN]])
    cornice(a, b, ins, G.wingRoof, WING_CORNICE);
  const sky1 = rect(2.45, 1.7, 6.05, 4.1), sky2 = rect(10.6, 1.7, 14.2, 4.1);
  add(G.wingRoof, 'wallIn', slab(rect(-0.2, -0.25, 16.4, 6.45), WING, 0.3, [sky1, sky2]));
  add(G.wingRoof, 'wallIn', slab(rect(-6.15, -0.25, 2.15, 29.95), WING, 0.3));
  hipRoof(-0.6, -0.7, 16.4, 6.95, WING + 0.3, 0.75, G.wingRoof);
  hipRoof(-6.65, -0.7, 2.65, 30.45, WING + 0.3, 1.1, G.wingRoof);
  for (const [x0, z0, x1, z1] of [[2.45, 1.7, 6.05, 4.1], [10.6, 1.7, 14.2, 4.1]]) {
    add(G.wingRoof, 'trim', slab(rect(x0 - 0.15, z0 - 0.15, x1 + 0.15, z1 + 0.15), WING + 0.3, 1.0, [rect(x0, z0, x1, z1)]));
    hipRoof(x0 - 0.1, z0 - 0.1, x1 + 0.1, z1 + 0.1, WING + 1.3, 0.75, G.wingRoof, 'glass', false);
    for (const x of [x0 + (x1 - x0) / 3, x0 + 2 * (x1 - x0) / 3]) add(G.wingRoof, 'frame', boxG(0.05, 0.05, z1 - z0, x, WING + 1.3, (z0 + z1) / 2));
  }
  // Летняя кухня с двумя казанами
  const sk = new Asm(G.L1);
  F.counter(sk.at(0.45, FL1, 24.25, PI / 2), 4.5);
  F.kazan(sk.at(0.75, FL1, 27.5)); F.kazan(sk.at(0.75, FL1, 28.75));
}

function buildFurniture() {
  const a = new Asm(G.L1), y = FL1;
  // Кухня
  F.tall(a.at(20.4, y, 0.75), 6.5, 2.6);
  F.counter(a.at(20.0, y, 1.7), 5.8); F.tall(a.at(23.35, y, 1.7), 1.2, 2.3);
  a.box('black', 0.8, 0.01, 0.5, 19.2, y + 0.94, 1.7); a.box('ceramic', 0.6, 0.01, 0.42, 21.3, y + 0.94, 1.7);
  a.box('stoneW', 3.0, 0.92, 1.0, 20.45, y, 3.95); a.box('stoneW', 3.0, 0.04, 0.6, 20.45, y + 0.88, 4.75);
  for (const x of [19.4, 20.1, 20.8, 21.5]) F.stool(a.at(x, y, 5.35));
  F.pendant(a.at(20.45, 0, 3.95), 2.4, C1 - 0.9);
  // Холл-гостиная
  F.rug(a.at(21.0, y, 11.2), 4.8, 6.2); F.sofa(a.at(21.2, y, 8.7), 2.8); F.sofa(a.at(19.2, y, 11.2, PI / 2), 2.8);
  F.slabTable(a.at(21.0, y, 10.9), 1.5, 1.5); F.slabTable(a.at(21.9, y, 11.7), 1.2, 1.2, 0.3, 'walnut');
  F.arm(a.at(20.9, y, 13.8, PI)); F.arm(a.at(22.5, y, 13.8, PI)); F.round(a.at(19.3, y, 13.8), 0.45);
  F.console(a.at(23.5, y, 11.0, -PI / 2), 2.6); F.tv(a.at(23.75, y + 0.2, 11.0, -PI / 2), 2.2);
  F.chandelier(a.at(20.4, 0, 12.5), 1.3, C2 - 1.6); F.chandelier(a.at(20.4, 0, 12.5), 0.8, C2 - 2.0);
  F.olive(a.at(17.5, y, 8.0)); F.plant(a.at(23.4, y, 14.4));
  // Тамбур и санузел
  F.wardrobe(a.at(18.1, y, 17.1), 2.4); F.bench(a.at(18.9, y, 19.9, -PI / 2), 1.2);
  F.wc(a.at(18.9, y, 21.2, -PI / 2)); F.vanity(a.at(17.2, y, 21.5, PI / 2), 0.8, 1);
  // Мягкая зона
  F.rug(a.at(20.6, y, 26.4), 5.0, 5.0, 'fabric2'); F.sofa(a.at(18.6, y, 26.7, PI / 2), 2.8); F.sofa(a.at(20.5, y, 23.9), 2.8);
  F.slabTable(a.at(20.6, y, 26.3), 1.6, 1.6); F.slabTable(a.at(21.4, y, 27.3), 1.2, 1.2, 0.3, 'walnut');
  F.arm(a.at(23.0, y, 25.6, -PI / 2)); F.arm(a.at(23.0, y, 27.2, -PI / 2)); F.round(a.at(17.9, y, 23.9), 0.45);
  F.console(a.at(20.8, y, 29.2, PI), 2.8); F.tv(a.at(20.8, y + 0.2, 29.4, PI), 2.0);
  // Мастер-спальня 1 этажа + санузел
  F.bed(a.at(28.6, y, 8.35), 2.0, 2.4); F.night(a.at(27.15, y, 7.4)); F.night(a.at(30.05, y, 7.4));
  F.bench(a.at(28.6, y, 10.0), 1.6); F.arm(a.at(30.4, y, 11.3, -2.4)); F.console(a.at(28.6, y, 12.25, PI), 2.0);
  F.wardrobe(a.at(24.55, y, 9.7, PI / 2), 5.2); F.rug(a.at(28.6, y, 9.4), 3.4, 3.6);
  F.tub(a.at(30.65, y, 13.9, PI / 2)); F.vanity(a.at(27.3, y, 12.95), 1.8); F.shower(a.at(26.4, y, 14.45), 1.2, 1.2);
  // Родительская спальня + санузел
  F.bed(a.at(28.7, y, 28.2, PI), 2.0, 2.4); F.night(a.at(27.25, y, 29.15, PI)); F.night(a.at(30.15, y, 29.15, PI));
  F.arm(a.at(28.6, y, 25.9, PI / 2 + 0.3)); F.arm(a.at(30.5, y, 25.9, -PI / 2 - 0.3)); F.round(a.at(29.55, y, 25.7), 0.35);
  F.desk(a.at(25.6, y, 29.1, PI), 1.25, 0.6); F.chair(a.at(25.6, y, 28.5, PI)); F.wardrobe(a.at(24.55, y, 26.7, PI / 2), 5.4);
  F.tub(a.at(30.65, y, 22.55, PI / 2)); F.vanity(a.at(27.4, y, 23.5, PI), 1.8); F.shower(a.at(26.4, y, 21.95), 1.2, 1.1);
  // Гараж
  F.car(a.at(30.2, y, 1.75, PI / 2), 'car1'); F.car(a.at(30.2, y, 5.1, PI / 2), 'car2');
  // Крытая терраса
  F.rug(a.at(3.8, y, 3.0), 4.6, 3.6, 'fabric2');
  F.sofa(a.at(3.55, y, 0.95), 3.0); F.sofa(a.at(3.55, y, 5.0, PI), 3.0); F.sofa(a.at(1.6, y, 3.0, PI / 2), 2.6);
  F.slabTable(a.at(3.7, y, 2.7), 1.3, 0.8); F.slabTable(a.at(4.4, y, 3.3), 1.6, 1.0, 0.32, 'walnut');
  F.arm(a.at(5.9, y, 1.1, -PI / 2 - 0.5)); F.arm(a.at(5.9, y, 4.9, -PI / 2 + 0.5));
  F.fireWall(a.at(8.1, y, 2.9));
  F.table(a.at(12.45, y, 2.92), 4.2, 1.15, 0.75, 'stoneW');
  for (let i = 0; i < 6; i++) { const x = 10.75 + i * 0.68; F.chair(a.at(x, y, 2.15)); F.chair(a.at(x, y, 3.7, PI)); }
  F.chair(a.at(10.05, y, 2.92, PI / 2)); F.chair(a.at(14.85, y, 2.92, -PI / 2));
  F.pendant(a.at(12.45, 0, 2.92), 3.4, WING - 1.4);
  F.olive(a.at(15.6, y, 0.8), 0.9); F.olive(a.at(0.9, y, 0.8), 0.9);

  // ---- 2 этаж ----
  const b = new Asm(G.L2), z = FL2;
  // Спальня 2
  b.box('walnut', 3.6, 1.4, 0.18, 29.9, z, 2.45);
  F.bed(b.at(29.9, z, 3.75), 2.0, 2.3); F.night(b.at(28.45, z, 2.85)); F.night(b.at(31.35, z, 2.85));
  F.wardrobe(b.at(30.1, z, 0.55), 5.4); F.desk(b.at(29.9, z, 6.85, PI), 1.4, 0.6); F.chair(b.at(29.9, z, 6.3, PI));
  F.arm(b.at(32.7, z, 5.9, -PI / 2 - 0.4)); F.round(b.at(32.9, z, 6.8), 0.3); F.rug(b.at(29.9, z, 4.4), 3.6, 3.0);
  // Спальня 1
  F.bed(b.at(19.9, z, 1.55), 2.0, 2.3); F.night(b.at(18.45, z, 0.65)); F.night(b.at(21.35, z, 0.65));
  F.wardrobe(b.at(22.45, z, 3.0, -PI / 2), 3.6); F.desk(b.at(17.35, z, 4.6, PI / 2), 1.4, 0.6); F.chair(b.at(17.9, z, 4.6, PI / 2));
  F.arm(b.at(21.6, z, 6.4, PI + 0.4)); F.rug(b.at(19.9, z, 3.6), 3.4, 3.0);
  // Санузлы и тамбур
  F.vanity(b.at(24.8, z, 0.5), 1.4, 1); F.wc(b.at(26.2, z, 1.6, -PI / 2)); F.shower(b.at(23.5, z, 1.7), 1.1, 1.3);
  F.vanity(b.at(24.8, z, 2.85), 1.4, 1); F.wc(b.at(26.2, z, 3.9, -PI / 2)); F.shower(b.at(23.5, z, 4.0), 1.1, 1.1);
  // Прачечная
  for (const zz of [8.2, 8.9, 9.6]) F.washer(b.at(30.85, z, zz, -PI / 2));
  F.tall(b.at(26.5, z, 11.2, PI / 2), 6.8, 2.3); F.table(b.at(28.6, z, 11.6, PI / 2), 1.9, 1.0, 0.9, 'stoneW');
  b.box('fabric2', 0.4, 0.9, 1.4, 30.4, z, 13.4); F.counter(b.at(30.85, z, 12.0, -PI / 2), 1.8);
  // Галерея
  F.bench(b.at(25.55, z, 11.4, -PI / 2), 1.8); F.plant(b.at(25.0, z, 14.6));
  // Мастер-спальня + санузел
  F.bed(b.at(28.6, z, 28.25, PI), 2.0, 2.3); F.night(b.at(27.15, z, 29.15, PI)); F.night(b.at(30.05, z, 29.15, PI));
  F.arm(b.at(28.5, z, 25.6, PI / 2 + 0.3)); F.arm(b.at(30.5, z, 25.6, -PI / 2 - 0.3)); F.round(b.at(29.5, z, 25.45), 0.32);
  F.wardrobe(b.at(24.55, z, 26.8, PI / 2), 5.2); F.console(b.at(28.6, z, 24.45), 2.0); F.rug(b.at(28.6, z, 27.2), 3.4, 3.4);
  F.tub(b.at(30.6, z, 22.65, PI / 2), 1.7, 0.8); F.vanity(b.at(28.6, z, 23.85, PI), 1.6); F.wc(b.at(27.0, z, 21.6));
  // Кабинет
  F.rug(b.at(20.4, z, 24.6), 4.6, 4.0); F.sofa(b.at(18.4, z, 24.6, PI / 2), 2.8); F.slabTable(b.at(20.4, z, 24.6), 1.3, 1.3);
  F.arm(b.at(22.4, z, 23.8, -PI / 2)); F.arm(b.at(22.4, z, 25.4, -PI / 2));
  F.desk(b.at(20.8, z, 27.4), 2.2, 0.9); F.chair(b.at(20.8, z, 28.25, PI), 'velvet'); F.shelves(b.at(20.4, z, 29.25, PI), 6.4);
  F.plant(b.at(17.4, z, 22.0)); F.plant(b.at(23.4, z, 28.8));
}

function buildSite() {
  const s = new Asm(G.site);
  // Земля и окружение
  add(G.site, 'grass', flat(rect(-400, -400, 430, 430), 0));
  add(G.site, 'asphalt', flat(rect(36.5, -400, 46.5, 430), 0.02));
  add(G.site, 'paving', slab(rect(33.95, -400, 36.5, 430), 0, 0.12));
  add(G.site, 'paving', slab(rect(46.5, -400, 49.0, 430), 0, 0.12));
  for (let zz = -390; zz < 420; zz += 9) add(G.site, 'trim', flat(rect(41.4, zz, 41.6, zz + 4.5), 0.03));
  // Двор: мощение, газоны, подиум вдоль дома и ступени к порталу
  add(G.site, 'paving', flat(rect(2.15, 6.45, 16.4, 29.5), 0.01));
  for (const [x0, z0, x1, z1] of [[4.1, 10.2, 8.4, 21.4], [4.1, 22.3, 8.4, 29.2], [10.45, 10.2, 13.3, 14.6], [10.45, 22.3, 13.3, 29.2]]) {
    add(G.site, 'lawn', slab(rect(x0, z0, x1, z1), 0, 0.04)); add(G.site, 'trim', slab(rect(x0 - 0.08, z0 - 0.08, x1 + 0.08, z1 + 0.08), 0, 0.03, [rect(x0, z0, x1, z1)]));
  }
  add(G.site, 'floorStone', slab([[2.15, 6.45], [16.4, 6.45], [16.4, 29.5], [14.4, 29.5], [14.4, 9.3], [2.15, 9.3]], 0, FL1));
  for (let i = 0; i < 3; i++) add(G.site, 'floorStone', slab(rect(13.5 + i * 0.3, 15.0, 14.4, 21.4), 0, 0.15 * (i + 1)));
  for (let i = 0; i < 3; i++) add(G.site, 'floorStone', slab(rect(8.4, 9.3 + 0.3 * (2 - i), 10.45, 9.3 + 0.3 * (3 - i)), 0, 0.15 * (i + 1)));
  F.arm(s.at(5.1, FL1, 8.0, 0.4)); F.arm(s.at(7.2, FL1, 8.0, -0.4)); F.round(s.at(6.15, FL1, 7.6), 0.35, 0.5, 'stone');
  F.olive(s.at(13.1, 0, 14.3), 1.1); F.olive(s.at(13.1, 0, 22.1), 1.1);
  // Терраса вдоль улицы (между домом и оградой)
  add(G.site, 'paving', slab(rect(31.75, 7.15, 33.7, 29.95), 0, FL1));
  add(G.site, 'lawn', slab(rect(32.2, 15.2, 33.6, 21.0), FL1, 0.04));
  F.arm(s.at(32.9, FL1, 8.0, -PI / 2)); F.arm(s.at(32.9, FL1, 9.4, -PI / 2)); F.round(s.at(33.1, FL1, 8.7), 0.3);
  F.arm(s.at(32.9, FL1, 25.4, -PI / 2)); F.arm(s.at(32.9, FL1, 26.9, -PI / 2)); F.round(s.at(33.1, FL1, 26.15), 0.3);
  // Ограды: южная во двор (решётки и калитка) и уличная 3,5 м
  const FENCE = [[0, 3.5, G.site, 'trim']];
  facade({ a: [2.15, 29.95], b: [16.4, 29.95], inside: [9, 20], bands: FENCE, openings: [
    { s0: 1.2, s1: 4.4, yb: 0.6, yt: 2.9, kind: 'grille' }, { s0: 5.8, s1: 8.4, yb: 0.6, yt: 2.9, kind: 'grille' }, { s0: 9.6, s1: 11.6, yb: 0.02, yt: 2.8, kind: 'gate' },
  ] });
  facade({ a: [33.95, 7.15], b: [33.95, 29.95], t: 0.25, inside: [32, 15], bands: FENCE, openings: [{ s0: 5.2, s1: 6.4, yb: 0.02, yt: 2.6, kind: 'gate' }] });
  facade({ a: [31.75, 29.95], b: [33.95, 29.95], t: 0.25, inside: [32, 15], bands: FENCE });
  for (const [a, b, ins] of [[[2.15, 29.95], [16.4, 29.95], [9, 20]], [[33.95, 7.15], [33.95, 29.95], [32, 15]]]) cornice(a, b, ins, G.site, [[3.5, 3.65, 0.08]]);
  // Соседние участки, деревья, горы
  const NB = [[-28, -30, 14, 12, 7.5], [-6, -32, 16, 11, 8], [16, -31, 13, 12, 7], [34, -32, 12, 13, 7.8], [60, -12, 14, 12, 8.2], [60, 12, 13, 15, 7.6], [60, 38, 15, 13, 8], [60, 64, 14, 12, 7.2], [-70, 70, 14, 12, 7], [-75, 20, 12, 14, 7.6], [12, 80, 16, 12, 7.4]];
  for (const [x, zz, w, d, h] of NB) {
    add(G.site, rnd() > 0.5 ? 'neighbour' : 'neighbour2', boxG(w, h, d, x, 0, zz));
    hipRoof(x - w / 2 - 0.4, zz - d / 2 - 0.4, x + w / 2 + 0.4, zz + d / 2 + 0.4, h, 1.6, G.site, 'roof', false);
  }
  const trees = [];
  for (let zz = -60; zz < 110; zz += 9) { if (zz < -4 || zz > 34) trees.push([35.3, zz + R(-1, 1)]); trees.push([47.7, zz + R(-1, 1)]); }
  for (let i = 0; i < 70; i++) { const x = R(-90, 100), zz = R(-90, 120); if (x > -12 && x < 52 && zz > -8 && zz < 38) continue; if (x > 33 && x < 50) continue; if (x < 20 && zz > 30 && x - zz > -110 && x + zz < 90) continue; trees.push([x, zz]); }
  const trunk = new THREE.CylinderGeometry(0.18, 0.28, 1, 7); trunk.translate(0, 0.5, 0);
  const crown = new THREE.IcosahedronGeometry(1, 1);
  const tI = new THREE.InstancedMesh(trunk, M.trunk, trees.length), cI = new THREE.InstancedMesh(crown, M.leaf, trees.length * 2);
  const m4 = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Euler();
  trees.forEach(([x, zz], i) => {
    const h = R(4, 7), r = R(2.4, 3.6);
    tI.setMatrixAt(i, m4.compose(new THREE.Vector3(x, 0, zz), q.identity(), new THREE.Vector3(1, h, 1)));
    cI.setMatrixAt(i * 2, m4.compose(new THREE.Vector3(x, h + r * 0.4, zz), q.setFromEuler(e.set(0, R(0, 6), 0)), new THREE.Vector3(r, r * 0.85, r)));
    cI.setMatrixAt(i * 2 + 1, m4.compose(new THREE.Vector3(x + R(-1, 1), h + r * 0.9, zz + R(-1, 1)), q, new THREE.Vector3(r * 0.7, r * 0.6, r * 0.7)));
    cI.setColorAt(i * 2, new THREE.Color().setHSL(R(0.22, 0.28), 0.35, R(0.28, 0.36))); cI.setColorAt(i * 2 + 1, new THREE.Color().setHSL(R(0.22, 0.28), 0.35, R(0.3, 0.4)));
  });
  for (const im of [tI, cI]) { im.castShadow = true; im.receiveShadow = true; im.name = 'Деревья (InstancedMesh)'; G.site.add(im); TREES.push(im); }
  // Мягкая подсветка фасада во двор (ночь)
  for (const zz of [8.0, 10.4, 12.5, 14.6, 16.2, 20.2, 22.4, 24.4, 26.7, 28.7]) {
    const g = new THREE.PlaneGeometry(1.4, 7.5); g.rotateY(-PI / 2); g.translate(16.0 - (zz > 15 && zz < 21.4 ? 0.37 : 0), FL1 + 3.75, zz); add(G.glow, 'wash', g);
  }
}

// Горы на горизонте
const mountainMat = new THREE.MeshBasicMaterial({ color: 0x9aa7b8, fog: false });
(function mountains() {
  const N = 220, pos = [], idx = [];
  for (let i = 0; i <= N; i++) {
    const t = i / N * PI * 2, d = 2300;
    const north = Math.max(0, -Math.sin(t)) * 0.8 + 0.2;
    const h = (60 + 150 * Math.abs(Math.sin(t * 3.1 + 1.3)) + 90 * Math.abs(Math.sin(t * 7.7)) + 40 * Math.sin(t * 17.3)) * north;
    pos.push(Math.cos(t) * d, -40, Math.sin(t) * d, Math.cos(t) * d, Math.max(10, h), Math.sin(t) * d);
    if (i < N) { const k = i * 2; idx.push(k, k + 1, k + 2, k + 1, k + 3, k + 2); }
  }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setIndex(idx);
  const m = new THREE.Mesh(g, mountainMat); m.material.side = THREE.DoubleSide; m.name = 'Горы'; scene.add(m);
})();

// Объёмы этажей для наведения
const TREES = [];
const PICK = { 1: [[16.4, 0, -0.25, 33.95, FL2, 29.95], [-6.15, 0, -0.25, 16.4, WING + 0.4, 6.45]], 2: [[16.4, FL2, -0.25, 33.95, EAVE, 29.95]] };
const pickers = [];
const hl = new THREE.Group(); hl.name = 'Подсветка этажа'; root.add(hl); hl.visible = false;
const hlMat = new THREE.MeshBasicMaterial({ color: 0xffd9a0, transparent: true, opacity: 0.16, depthWrite: false, blending: THREE.AdditiveBlending });
const hlLine = new THREE.LineBasicMaterial({ color: 0xffe2b8, transparent: true, opacity: 0.95 });
const hlBoxes = { 1: [], 2: [] };
for (const k of [1, 2]) for (const [x0, y0, z0, x1, y1, z1] of PICK[k]) {
  const g = new THREE.BoxGeometry(x1 - x0 + 0.3, y1 - y0, z1 - z0 + 0.3); g.translate((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2);
  const pm = new THREE.Mesh(g, M.pick); pm.userData.floor = k; pm.visible = false; root.add(pm); pickers.push(pm);
  const hm = new THREE.Mesh(g, hlMat), hlL = new THREE.LineSegments(new THREE.EdgesGeometry(g), hlLine);
  const box = new THREE.Group(); box.add(hm, hlL); box.userData.floor = k; hl.add(box); hlBoxes[k].push(box);
}

// ======================= ВРЕМЯ СУТОК =======================
const SKY = [ // высота солнца, зенит, горизонт
  [-14, '#0b1428', '#1b2642'], [-6, '#142352', '#3a3c62'], [-1.5, '#24335a', '#d0774a'],
  [4, '#45679c', '#f2a462'], [12, '#4b7cc2', '#f1cfa4'], [30, '#3d76cf', '#c3d8ec'], [70, '#3370d0', '#c8dcef'],
];
const cA = new THREE.Color(), cB = new THREE.Color();
function skyAt(e, i) { let k = 0; while (k < SKY.length - 2 && e > SKY[k + 1][0]) k++; const [e0] = SKY[k], [e1] = SKY[k + 1]; const t = THREE.MathUtils.clamp((e - e0) / (e1 - e0), 0, 1); return cA.set(SKY[k][i]).lerp(cB.set(SKY[k + 1][i]), t).clone(); }
const ss = (a, b, x) => { const t = THREE.MathUtils.clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const sunDir = new THREE.Vector3();
let night = 0, envTimer = 0, envDirty = true;
function setTime(min) {
  state.time = min;
  const h = min / 60, t = (h - 5.9) / 13.9;
  const elev = Math.sin(PI * t) * 64, e = elev * PI / 180, phi = t * PI;
  sunDir.set(Math.cos(phi) * Math.cos(e), Math.sin(e), Math.sin(phi) * Math.cos(e) * 0.9 + 0.25 * Math.cos(e)).normalize();
  const top = skyAt(elev, 1), hor = skyAt(elev, 2);
  skyU.top.value.copy(top); skyU.hor.value.copy(hor); skyU.sunDir.value.copy(sunDir);
  const sc = new THREE.Color().setHSL(0.07 + 0.05 * ss(0, 25, elev), 0.9 - 0.6 * ss(5, 40, elev), 0.62 + 0.25 * ss(0, 30, elev));
  skyU.sunCol.value.copy(sc); skyU.sunAmt.value = ss(-3, 2, elev);
  const fogC = hor.clone().lerp(top, 0.15); scene.fog.color.copy(fogC); skyU.gnd.value.copy(fogC.clone().multiplyScalar(0.7));
  sun.color.copy(sc); sun.intensity = 3.2 * ss(-1.5, 8, elev);
  sun.position.copy(sunDir).multiplyScalar(160); sun.target.position.set(0, 0, 0);
  hemi.intensity = 0.32 + 0.3 * ss(-8, 20, elev);
  night = 1 - ss(-5, 9, elev);
  const win = 1 - ss(-2, 16, elev);
  M.glow.opacity = 0.82 * win; M.wash.opacity = 0.55 * night;
  M.lamp.emissiveIntensity = 0.4 + 2.6 * win; M.fire.emissiveIntensity = 2 + 2 * night;
  renderer.toneMappingExposure = 1.0 + 0.45 * night;
  mountainMat.color.copy(hor).lerp(top, 0.35).multiplyScalar(0.82);
  updateLamps(); envDirty = true;
  const hh = Math.floor(min / 60), mm = Math.round(min % 60);
  $('#tlabel').textContent = `${String(hh).padStart(2, '0')}:${String(mm).padStart(2, '0')}`;
  $('#time').value = min;
}
function updateEnv() {
  if (envRT) envRT.dispose();
  envRT = pmrem.fromScene(envScene, 0, 0.1, 1000); scene.environment = envRT.texture;
  envDirty = false;
}
const LAMP_SPOTS = {
  ext: [[15.4, 0.6, 13.4], [15.4, 0.6, 23.0], [15.2, 0.6, 17.0], [15.2, 0.6, 19.4], [9.0, 3.6, 3.0], [20.5, 3.6, 11.5]],
  1: [[20.5, 3.4, 11.5], [20.5, 3.4, 3.8], [20.8, 3.4, 26.0], [28.4, 3.4, 9.6], [28.4, 3.4, 26.4], [8.0, 3.6, 3.0]],
  2: [[30.0, 7.6, 3.6], [19.9, 7.6, 3.2], [28.6, 7.6, 11.2], [28.4, 7.6, 26.4], [20.6, 7.6, 25.2], [21.0, 7.0, 14.0]],
};
function updateLamps() {
  const set = state.mode === 'plan' || state.mode === 'room' ? LAMP_SPOTS[state.floor] : LAMP_SPOTS.ext;
  const k = state.mode === 'plan' ? 6 + 40 * night : state.mode === 'room' ? 8 + 30 * night : 30 * night;
  lamps.forEach((l, i) => { const p = set[i]; l.position.copy(P(p[0], p[1], p[2])); l.intensity = k; l.distance = state.mode === 'ext' || state.mode === 'yard' ? 12 : 16; });
  const inside = state.mode === 'room', plan = state.mode === 'plan';
  fill.intensity = inside ? 0.45 : plan ? 0.35 : 0;
  scene.environmentIntensity = inside ? 0.45 : plan ? 0.7 : 1;
  hemi.groundColor.set(inside ? 0x9a8468 : 0x5a5444);
  hemiWarm = inside || plan ? 0.75 : 0.5;
  hemi.color.copy(skyU.top.value).lerp(WARM, hemiWarm);
}
const WARM = new THREE.Color(0xfff0dc);
let hemiWarm = 0.5;

// ======================= КАМЕРА И РЕЖИМЫ =======================
const state = { mode: 'ext', floor: 0, room: -1, stop: -1, hover: 0, time: 1050 };
let flight = null, idleT = 0;
const ease = t => t < 0.5 ? 4 * t * t * t : 1 - (-2 * t + 2) ** 3 / 2;
const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;
function flyTo(pos, tgt, dur = 1.8, fov = 40) {
  return new Promise(res => {
    const p0 = camera.position.clone(), t0 = controls.target.clone();
    flight = { p0, t0, p1: pos.clone(), t1: tgt.clone(), f0: camera.fov, f1: fov, s: performance.now(), d: (reduced ? 0.35 : dur) * 1000, arc: p0.distanceTo(pos) * 0.12, res };
    controls.enabled = false;
  });
}
function setLook(lookAround) {
  controls.enableZoom = !lookAround; controls.enablePan = !lookAround;
  controls.rotateSpeed = lookAround ? -0.35 : 0.8;
  controls.minDistance = lookAround ? 0.04 : 8; controls.maxDistance = lookAround ? 0.06 : 260;
  controls.minPolarAngle = lookAround ? 0.55 : 0.05; controls.maxPolarAngle = lookAround ? 2.3 : 1.48;
}
function aspect() { return innerWidth / Math.max(1, innerHeight); }
const fitCam = new THREE.PerspectiveCamera();
function boxPts(x0, y0, z0, x1, y1, z1) { const o = []; for (const x of [x0, x1]) for (const y of [y0, y1]) for (const z of [z0, z1]) o.push(P(x, y, z)); return o; }
// Подбираем дистанцию так, чтобы весь объём поместился в кадр между верхней и нижней панелями
function fitView(dir, tgt, pts, fov = 40) {
  dir = dir.clone().normalize(); tgt = tgt.clone();
  fitCam.fov = fov; fitCam.aspect = aspect(); fitCam.near = 0.1; fitCam.far = 5000; fitCam.updateProjectionMatrix();
  const top = 1 - 2 * 92 / innerHeight, bot = -1 + 2 * (innerWidth < 760 ? 150 : 112) / innerHeight, side = 0.94;
  const place = d => { fitCam.position.copy(tgt).addScaledVector(dir, d); fitCam.lookAt(tgt); fitCam.updateMatrixWorld(); };
  let d = 100;
  for (let pass = 0; pass < 3; pass++) {
    let lo = 5, hi = 600;
    for (let i = 0; i < 26; i++) {
      const m = (lo + hi) / 2; place(m);
      let ok = true;
      for (const p of pts) { _v.copy(p).project(fitCam); if (_v.z > 1 || Math.abs(_v.x) > side || _v.y > top || _v.y < bot) { ok = false; break; } }
      if (ok) hi = m; else lo = m;
    }
    d = hi; place(d);
    // центрируем объём между верхней и нижней панелями
    let x0 = 9, x1 = -9, y0 = 9, y1 = -9;
    for (const p of pts) { _v.copy(p).project(fitCam); x0 = Math.min(x0, _v.x); x1 = Math.max(x1, _v.x); y0 = Math.min(y0, _v.y); y1 = Math.max(y1, _v.y); }
    const hh = d * Math.tan(fov * PI / 360), hw = hh * fitCam.aspect;
    const right = new THREE.Vector3().setFromMatrixColumn(fitCam.matrixWorld, 0), up = new THREE.Vector3().setFromMatrixColumn(fitCam.matrixWorld, 1);
    tgt.addScaledVector(right, (x0 + x1) / 2 * hw * 0.9).addScaledVector(up, ((y0 + y1) / 2 - (top + bot) / 2) * hh * 0.9);
  }
  return { pos: tgt.clone().addScaledVector(dir, d), tgt };
}
function extView() {
  const asp = aspect();
  const dir = asp >= 1 ? new THREE.Vector3(-0.62, 0.42, 0.62) : new THREE.Vector3(-0.75, 0.5, 0.45);
  return fitView(dir, P(14.5, 3.0, 14.8), boxPts(-6.15, 0, -0.25, 33.95, 12.3, 29.95));
}
function planView(k) {
  const asp = aspect();
  if (k === 1) {
    const dir = asp >= 1 ? new THREE.Vector3(-0.16, 0.9, 0.42) : new THREE.Vector3(-0.42, 0.88, 0.12);
    return fitView(dir, P(13.9, FL1, 14.85), boxPts(-6.15, FL1, -0.25, 33.95, FL1 + 2.2, 29.95));
  }
  const dir = asp >= 1 ? new THREE.Vector3(-0.5, 0.86, 0.1) : new THREE.Vector3(-0.12, 0.88, 0.45);
  return fitView(dir, P(25.2, FL2, 14.85), boxPts(16.4, FL2, -0.25, 33.95, FL2 + 2.2, 29.95));
}
function setVis() {
  const m = state.mode, k = state.floor;
  G.L2.visible = !(m === 'plan' && k === 1);
  G.L3.visible = m !== 'plan';
  G.wingRoof.visible = !(m === 'plan' && k === 1);
  G.glow.visible = m === 'ext' || m === 'yard';
  TREES.forEach(t => t.visible = m !== 'plan');
  hl.visible = false;
  updateLamps();
}

// ----- Метки -----
const hsEl = $('#hs');
let pins = [];
function setPins(list) {
  hsEl.innerHTML = '';
  pins = list.map(h => {
    const b = document.createElement('button'); b.className = 'hot'; b.type = 'button';
    const i = document.createElement('i'); i.textContent = h.n; const s = document.createElement('span'); s.textContent = h.name;
    b.append(i, s); b.setAttribute('aria-label', h.name);
    b.addEventListener('click', e => { e.stopPropagation(); stopTour(); h.click(); });
    hsEl.appendChild(b); return { ...h, el: b };
  });
}
const _v = new THREE.Vector3();
function placePins() {
  for (const p of pins) {
    _v.copy(p.pos).project(camera);
    const on = _v.z < 1 && Math.abs(_v.x) < 1.1 && Math.abs(_v.y) < 1.1;
    p.el.style.display = on ? '' : 'none';
    if (on) p.el.style.transform = `translate(${(_v.x * 0.5 + 0.5) * innerWidth}px,${(-_v.y * 0.5 + 0.5) * innerHeight}px)`;
  }
}

// ----- Интерфейс -----
const ui = {
  tabs: [...document.querySelectorAll('#tabs button')], fcard: $('#fcard'), rcard: $('#rcard'), arr: $('#arr'), hint: $('#hint'), back: $('#backBtn'), ctx: $('#ctx'),
};
function setTab(t) { ui.tabs.forEach(b => b.classList.toggle('on', b.dataset.tab === t)); }
function hint(text) { ui.hint.textContent = text; ui.hint.style.opacity = text ? 1 : 0; }
function showFloorCard(k) {
  const f = FLOORS[k]; if (!f) { ui.fcard.hidden = true; return; }
  $('#fcNum').textContent = f.n; $('#fcName').textContent = 'этаж';
  $('#fcArea').textContent = f.area; $('#fcH').textContent = f.ceil; $('#fcView').textContent = f.rooms;
  ui.fcard.hidden = false; ui.fcard.dataset.k = k;
}
function setHover(k) {
  if (state.hover === k) return;
  state.hover = k;
  hl.visible = !!k; for (const kk of [1, 2]) hlBoxes[kk].forEach(b => b.visible = kk === k);
  if (k) showFloorCard(k); else if (!mobile) ui.fcard.hidden = true;
  canvas.style.cursor = k ? 'pointer' : '';
}

async function goExterior(dur = 1.8) {
  state.mode = 'ext'; state.floor = 0; state.room = -1; state.stop = -1; setVis(); setHover(0);
  setTab('ext'); setPins([]); ui.rcard.hidden = true; ui.arr.hidden = true; ui.back.hidden = true; ui.fcard.hidden = true;
  ui.ctx.textContent = 'Эскизный проект · 983,81 м²';
  hint(mobile ? 'Нажмите на этаж, чтобы заглянуть внутрь' : 'Наведите на этаж и нажмите, чтобы заглянуть внутрь');
  setLook(false);
  const v = extView(); await flyTo(v.pos, v.tgt, dur);
}
async function openFloor(k, dur = 2.0) {
  state.mode = 'plan'; state.floor = k; state.room = -1; state.stop = -1; setVis(); setHover(0);
  setTab(k === 1 ? 'f1' : 'f2'); ui.rcard.hidden = true; ui.arr.hidden = true; ui.fcard.hidden = true; ui.back.hidden = false;
  ui.ctx.textContent = `${FLOORS[k].title} · ${FLOORS[k].area}`;
  hint('Нажмите на номер, чтобы войти в помещение');
  setPins(ROOMS[k].map((r, i) => ({ n: r.n, name: r.name, pos: P(r.pos[0], FLOORS[k].y + 1.2, r.pos[1]), click: () => openRoom(i) })));
  setLook(false);
  const v = planView(k); await flyTo(v.pos, v.tgt, dur);
  if (state.mode === 'plan') controls.update();
}
async function openRoom(i, dur = 1.9) {
  const k = state.floor, r = ROOMS[k][i];
  state.mode = 'room'; state.room = i; setVis();
  setPins([]); hint('Потяните, чтобы осмотреться');
  $('#rcTitle').innerHTML = ''; const em = document.createElement('i'); em.textContent = r.n; $('#rcTitle').append(em, document.createTextNode(r.name));
  $('#rcText').textContent = `${r.area} · ${r.text}`;
  ui.rcard.hidden = false; ui.back.hidden = false;
  const y = FLOORS[k].y, eye = P(r.eye[0], y + (r.eye[2] ?? 1.6), r.eye[1]), look = P(r.look[0], y + r.look[1], r.look[2]);
  setLook(false);
  await flyTo(eye, look, dur, 62);
  if (state.mode !== 'room' || state.room !== i) return;
  const dir = look.clone().sub(eye).normalize();
  camera.position.copy(eye); controls.target.copy(eye).addScaledVector(dir, 0.05); setLook(true); controls.update();
}
async function openYard(stop = -1, dur = 2.0) {
  state.mode = 'yard'; state.floor = 0; state.room = -1; state.stop = stop; setVis(); setHover(0);
  setTab('yard'); ui.rcard.hidden = true; ui.fcard.hidden = true; ui.arr.hidden = false; ui.back.hidden = false;
  ui.ctx.textContent = stop < 0 ? 'Двор · 14 × 23 м' : YARD[stop].name;
  [...$('#arrRow').children].forEach((b, i) => b.classList.toggle('on', i === stop));
  setLook(false);
  if (stop < 0) {
    hint('Выберите точку обзора');
    setPins(YARD.map((s, i) => ({ n: s.n, name: s.name, pos: P(...s.pin), click: () => openYard(i) })));
    await flyTo(P(-14, 21, 44), P(12, 1.5, 15.5), dur);
  } else {
    setPins([]); hint('Потяните, чтобы осмотреться');
    const s = YARD[stop], eye = P(...s.eye), look = P(...s.look);
    await flyTo(eye, look, dur, 60);
    if (state.mode !== 'yard' || state.stop !== stop) return;
    camera.position.copy(eye); controls.target.copy(eye).addScaledVector(look.clone().sub(eye).normalize(), 0.05); setLook(true); controls.update();
  }
}
function back() {
  stopTour();
  if (state.mode === 'room') openFloor(state.floor, 1.6);
  else if (state.mode === 'yard' && state.stop >= 0) openYard(-1, 1.6);
  else goExterior();
}

// ----- Наведение и клики по 3D -----
const ray = new THREE.Raycaster(), ndc = new THREE.Vector2();
let downAt = null;
function pickFloor(e) {
  const r = canvas.getBoundingClientRect(); ndc.set((e.clientX - r.left) / r.width * 2 - 1, -(e.clientY - r.top) / r.height * 2 + 1);
  ray.setFromCamera(ndc, camera); const hit = ray.intersectObjects(pickers, false)[0];
  return hit ? hit.object.userData.floor : 0;
}
canvas.addEventListener('pointerdown', e => { downAt = [e.clientX, e.clientY]; idleT = 0; if (tourOn) stopTour(); });
canvas.addEventListener('pointermove', e => { if (state.mode === 'ext' && e.pointerType === 'mouse' && !flight && !e.buttons) setHover(pickFloor(e)); });
canvas.addEventListener('pointerleave', () => { if (state.mode === 'ext') setHover(0); });
canvas.addEventListener('pointerup', e => {
  if (!downAt || Math.hypot(e.clientX - downAt[0], e.clientY - downAt[1]) > 6) return;
  if (state.mode !== 'ext') return;
  const k = pickFloor(e);
  if (!k) { setHover(0); ui.fcard.hidden = true; return; }
  if (e.pointerType === 'mouse' || state.hover === k) openFloor(k); else setHover(k);
});
$('#fcGo').addEventListener('click', () => { stopTour(); const k = +ui.fcard.dataset.k; if (k) openFloor(k); });
ui.tabs.forEach(b => b.addEventListener('click', () => { stopTour(); const t = b.dataset.tab; if (t === 'ext') goExterior(); else if (t === 'f1') openFloor(1); else if (t === 'f2') openFloor(2); else openYard(-1); }));
ui.back.addEventListener('click', back);
$('#rcClose').addEventListener('click', () => { stopTour(); openFloor(state.floor, 1.6); });
const stepRoom = d => { stopTour(); const L = ROOMS[state.floor].length; openRoom((state.room + d + L) % L, 1.5); };
$('#rcPrev').addEventListener('click', () => stepRoom(-1));
$('#rcNext').addEventListener('click', () => stepRoom(1));
$('#arrRow').innerHTML = '';
YARD.forEach((s, i) => { const b = document.createElement('button'); b.type = 'button'; const t = document.createElement('b'); t.textContent = `${s.n} · ${s.name}`; const sm = document.createElement('small'); sm.textContent = s.sub; b.append(t, sm); b.addEventListener('click', () => { stopTour(); openYard(i); }); $('#arrRow').appendChild(b); });
$('#time').addEventListener('input', e => { stopTour(); setTime(+e.target.value); });
const toggleClean = () => document.body.classList.toggle('clean');
canvas.addEventListener('dblclick', () => { if (document.body.classList.contains('clean')) toggleClean(); });
$('#cleanBtn').addEventListener('click', toggleClean);
addEventListener('keydown', e => {
  if (e.target.closest && e.target.closest('input,select,textarea')) return;
  if (e.key === 'Escape') { if (document.body.classList.contains('clean')) toggleClean(); else back(); }
  else if (e.key === 'h' || e.key === 'H' || e.key === 'р' || e.key === 'Р') toggleClean();
  else if (e.key === 't' || e.key === 'T' || e.key === 'е' || e.key === 'Е') tourOn ? stopTour() : tour();
  else if (state.mode === 'room' && e.key === 'ArrowRight') stepRoom(1);
  else if (state.mode === 'room' && e.key === 'ArrowLeft') stepRoom(-1);
});

// ----- Авто-тур для записи рилса -----
let tourOn = false, tourId = 0, timeAnim = null;
const wait = ms => new Promise(r => setTimeout(r, ms));
function animTime(to, dur) { return new Promise(res => { timeAnim = { from: state.time, to, s: performance.now(), d: dur, res }; }); }
function stopTour() { if (!tourOn) return; tourOn = false; tourId++; timeAnim = null; $('#tourBtn').classList.remove('rec'); }
async function tour() {
  tourOn = true; const id = ++tourId, ok = () => tourOn && id === tourId; $('#tourBtn').classList.add('rec');
  while (ok()) {
    setTime(1035); await goExterior(1.6); if (!ok()) return;
    await flyTo(P(14, 0, 15).add(new THREE.Vector3(-0.85, 0.42, 0.2).normalize().multiplyScalar(80)), P(15, 4, 14), 3.2); if (!ok()) return;
    setHover(1); await wait(1300); if (!ok()) return; setHover(2); await wait(1300); if (!ok()) return; setHover(1); await wait(700); if (!ok()) return;
    await openFloor(1); if (!ok()) return; await wait(1400); if (!ok()) return;
    for (const i of [0, 7, 1]) { await openRoom(i); if (!ok()) return; await wait(2200); if (!ok()) return; }
    await openFloor(1, 1.6); if (!ok()) return;
    await animTime(1250, 3200); if (!ok()) return;
    await openFloor(2); if (!ok()) return; await wait(1200); if (!ok()) return;
    for (const i of [3, 4]) { await openRoom(i); if (!ok()) return; await wait(2200); if (!ok()) return; }
    await openYard(-1); if (!ok()) return; await wait(900); if (!ok()) return;
    await animTime(1080, 2500); if (!ok()) return;
    for (const i of [0, 1, 3]) { await openYard(i, 2.2); if (!ok()) return; await wait(1800); if (!ok()) return; }
    await goExterior(2.4); if (!ok()) return; await animTime(1290, 3500); if (!ok()) return; await wait(1500);
  }
}
$('#tourBtn').addEventListener('click', () => tourOn ? stopTour() : tour());

// ======================= ЦИКЛ =======================
function resize() { renderer.setSize(innerWidth, innerHeight, false); camera.aspect = aspect(); camera.updateProjectionMatrix(); }
addEventListener('resize', resize);
let last = performance.now();
function loop(now) {
  const dt = Math.min(0.05, (now - last) / 1000); last = now;
  if (flight) {
    const k = Math.min(1, (now - flight.s) / flight.d), e = ease(k);
    camera.position.lerpVectors(flight.p0, flight.p1, e); camera.position.y += Math.sin(PI * e) * flight.arc;
    controls.target.lerpVectors(flight.t0, flight.t1, e);
    camera.fov = flight.f0 + (flight.f1 - flight.f0) * e; camera.updateProjectionMatrix();
    camera.lookAt(controls.target);
    if (k >= 1) { const r = flight.res; flight = null; controls.enabled = true; r(); }
  } else controls.update();
  if (timeAnim) { const k = Math.min(1, (now - timeAnim.s) / timeAnim.d); setTime(timeAnim.from + (timeAnim.to - timeAnim.from) * ease(k)); if (k >= 1) { const r = timeAnim.res; timeAnim = null; r(); } }
  idleT += dt;
  controls.autoRotate = state.mode === 'ext' && !flight && idleT > 9 && !reduced; controls.autoRotateSpeed = 0.35;
  if (envDirty && now - envTimer > 140) { envTimer = now; updateEnv(); }
  sky.position.copy(camera.position);
  placePins();
  renderer.render(scene, camera);
  requestAnimationFrame(loop);
}

// ======================= СТАРТ =======================
(async () => {
  resize();
  progress(10, 'Стены и арочные окна по фасадам…'); await frame();
  buildHouse(); progress(35, 'Парадная лестница и крылья…'); await frame();
  buildStair(); buildWings(); progress(55, 'Мебель по планировкам…'); await frame();
  buildFurniture(); progress(72, 'Двор, ограды и соседние участки…'); await frame();
  buildSite(); flush(); progress(88, 'Свет и небо…'); await frame();
  setTime(state.time); updateEnv();
  const v = extView(); camera.position.copy(v.pos).add(new THREE.Vector3(-20, 25, 30)); controls.target.copy(v.tgt); camera.lookAt(v.tgt);
  setLook(false);
  if (renderer.compileAsync) { try { await renderer.compileAsync(scene, camera); } catch (e) { /* компиляция по ходу */ } }
  requestAnimationFrame(loop);
  progress(100); setTimeout(() => $('#load').classList.add('out'), 250);
  goExterior(2.6);
  window.__house = { scene, camera, controls, state, openFloor, openRoom, openYard, goExterior, setTime, renderer };
})();
