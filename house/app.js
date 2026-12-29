// Дом с патио — 3D по эскизному проекту (планы 1–2 этажа, фасады, разрезы).
// Всё в метрах. Координаты плана: x — вдоль осей 1→7 (вправо), z — от оси Ж вниз по листу.
// Север — вверх листа (−z), двор смотрит на запад, улица — на восток.
import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { GTAOPass } from 'three/addons/postprocessing/GTAOPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { MeshoptDecoder } from 'three/addons/libs/meshopt_decoder.module.js';
import { SimplexNoise } from 'three/addons/math/SimplexNoise.js';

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
const SC = 1.1;                // дом увеличен на 10% относительно эскиза (мебель остаётся в натуральную величину)
const P = (x, y, z) => new THREE.Vector3((x - OX) * SC, y * SC, (z - OZ) * SC);

let seed = 11;
const rnd = () => { seed |= 0; seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
const R = (a, b) => a + (b - a) * rnd();

// ---------- Рендер: MSAA + мягкие тени + GTAO + bloom ----------
const canvas = $('#c');
const mobile = matchMedia('(max-width: 760px)').matches || /iPhone|iPad|Android/i.test(navigator.userAgent);
const params = new URLSearchParams(location.search);
const forceHigh = params.get('q') === 'high';
// По умолчанию — как в экстерьерном проекте: глухой южный торец, без дополнительных окон.
const planOpenings = params.get('openings') !== 'photo';
const lite = mobile && !forceHigh;
const renderer = new THREE.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance' });
let PR = Math.min(devicePixelRatio, lite ? 1.15 : 1.6);
renderer.setPixelRatio(PR);
renderer.toneMapping = THREE.NeutralToneMapping;
renderer.toneMappingExposure = 0.95;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
const ANISO = Math.min(lite ? 2 : 8, renderer.capabilities.getMaxAnisotropy());

const scene = new THREE.Scene();
// ---------- Атмосферное рассеяние: дымка гуще у земли, свет солнца рассеивается к наблюдателю ----------
const FOG_D = 0.00088;
scene.fog = new THREE.FogExp2(0xd9dfe6, FOG_D);
const ATM = { atmSun: { value: new THREE.Vector3(0, 1, 0) }, atmSunCol: { value: new THREE.Color(0, 0, 0) }, atmSky: { value: new THREE.Color(0xbfd0e2) }, atmH: { value: 450 } };
Object.assign(THREE.ShaderChunk, {
  fog_pars_vertex: '#ifdef USE_FOG\n varying float vFogDepth; varying vec3 vFogRay;\n#endif',
  fog_vertex: '#ifdef USE_FOG\n vFogDepth = - mvPosition.z; vFogRay = mvPosition.xyz * mat3( viewMatrix );\n#endif',
  fog_pars_fragment: '#ifdef USE_FOG\n uniform vec3 fogColor, atmSun, atmSunCol, atmSky; uniform float fogDensity, atmH; varying float vFogDepth; varying vec3 vFogRay;\n#endif',
  // Оптическая толща экспоненциальной атмосферы вдоль луча + рассеяние Ми вокруг солнца
  fog_fragment: `#ifdef USE_FOG
  { float fd = length( vFogRay ); vec3 rd = vFogRay / max( fd, 1e-4 );
    float fk = rd.y * fd / atmH;
    float tau = fogDensity * fd * exp( - max( cameraPosition.y, 0. ) / atmH ) * ( abs( fk ) < 1e-3 ? 1. - .5 * fk : ( 1. - exp( - fk ) ) / fk );
    float mu = max( dot( rd, atmSun ), 0. );
    vec3 ins = mix( atmSky, fogColor, ( .4 + .6 * mu * mu ) * ( 1. - clamp( rd.y * 2.2, 0., 1. ) ) ) + atmSunCol * ( pow( mu, 8. ) * .36 + mu * mu * .07 );
    #ifdef TONE_MAPPING
    ins = toneMapping( ins );
    #endif
    ins = linearToOutputTexel( vec4( ins, 1. ) ).rgb;
    gl_FragColor.rgb = mix( ins, gl_FragColor.rgb, exp( - tau ) ); }
#endif`,
});
// Общие параметры атмосферы подключаются к каждому материалу сцены
THREE.Material.prototype.onBeforeCompile = function (sh) { Object.assign(sh.uniforms, ATM); };
const camera = new THREE.PerspectiveCamera(40, 1, 0.1, 2600);
const controls = new OrbitControls(camera, canvas);
controls.enableDamping = true; controls.dampingFactor = 0.08; controls.screenSpacePanning = true;

// На телефоне сразу выводим цвет в экранный буфер, без цепочки
// полноэкранных буферов и повторного рендера сцены для GTAO.
const composer = lite ? {
  render: () => renderer.render(scene,camera),
  setSize() {}, setPixelRatio() {}, addPass() {}
} : new EffectComposer(renderer, new THREE.WebGLRenderTarget(1, 1, { type: THREE.HalfFloatType, samples: 4 }));
if (!lite) composer.addPass(new RenderPass(scene, camera));
const gtao = lite ? { enabled:false } : new GTAOPass(scene, camera, 1, 1);
if(!lite) gtao.updateGtaoMaterial({ radius: 0.9, distanceExponent: 1.4, thickness: 1.2, scale: 1.0, samples: mobile ? 12 : 16, distanceFallOff: 1 });
if(!lite) gtao.updatePdMaterial({ lumaPhi: 10, depthPhi: 2, normalPhi: 3, radius: 6, rings: 2, samples: mobile ? 8 : 16 });
gtao.blendIntensity = 0.95;
// стекло, свечение и небо не участвуют в затенении углов
gtao.overrideVisibility = function () {
  const cache = this._visibilityCache;
  this.scene.traverse(o => { cache.set(o, o.visible); if (o.isPoints || o.isLine || o.userData.noAO || (o.isMesh && o.material && o.material.transparent)) o.visible = false; });
};
gtao.enabled = !lite;
composer.addPass(gtao);
const bloom = lite ? { enabled:false } : new UnrealBloomPass(new THREE.Vector2(256, 256), 0.15, 0.55, 0.88);
bloom.enabled = !lite;
composer.addPass(bloom);
if (!lite) composer.addPass(new OutputPass());

// ---------- Небо с облаками ----------
const skyU = {
  top: { value: new THREE.Color() }, hor: { value: new THREE.Color() }, gnd: { value: new THREE.Color() },
  sunDir: { value: new THREE.Vector3(0, 1, 0) }, sunCol: { value: new THREE.Color() }, sunAmt: { value: 1 },
  cLit: { value: new THREE.Color(1, 1, 1) }, cShade: { value: new THREE.Color(0.7, 0.74, 0.8) }, cAmt: { value: 1 },
};
const skyMat = new THREE.ShaderMaterial({
  uniforms: skyU, side: THREE.BackSide, depthWrite: false, fog: false,
  vertexShader: 'varying vec3 vD; void main(){ vD = normalize(position); gl_Position = projectionMatrix*modelViewMatrix*vec4(position,1.); }',
  fragmentShader: `uniform vec3 top,hor,gnd,sunCol,sunDir,cLit,cShade; uniform float sunAmt,cAmt; varying vec3 vD;
    float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7)))*43758.5453); }
    float noise(vec2 p){ vec2 i=floor(p), f=fract(p); vec2 u=f*f*(3.-2.*f);
      return mix(mix(hash(i),hash(i+vec2(1.,0.)),u.x), mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),u.x), u.y); }
    float fbm(vec2 p){ float v=0., a=.5; for(int i=0;i<6;i++){ v+=a*noise(p); p=p*2.02+vec2(1.7,9.2); a*=.5; } return v; }
    void main(){ vec3 d=normalize(vD); float h=d.y;
      vec3 c = h>0. ? mix(hor, top, pow(clamp(h,0.,1.),0.55)) : mix(hor, gnd, clamp(-h*10.,0.,1.));
      float s=max(dot(d,normalize(sunDir)),0.);
      c += sunCol*(pow(s,1200.)*8.*sunAmt + pow(s,12.)*0.25*sunAmt);
      if (h > 0.) {
        vec2 uv = d.xz/(h+0.1)*1.15;
        float n = fbm(uv + vec2(3.1,1.7));
        float n2 = fbm(uv*2.3 + vec2(7.3,2.1));
        float m = smoothstep(0.50, 0.74, n*0.8 + n2*0.25) * smoothstep(0.02, 0.2, h);
        float lit = 0.8 + 0.45*pow(s, 3.);
        vec3 cc = mix(cShade, cLit*lit, smoothstep(0.35, 0.95, n2 + 0.25*h));
        c = mix(c, cc, m*cAmt);
      }
      gl_FragColor=vec4(c,1.);
      #include <tonemapping_fragment>
      #include <colorspace_fragment>
    }`
});
const sky = new THREE.Mesh(new THREE.SphereGeometry(1200, 48, 24), skyMat);
sky.userData.noAO = true; sky.renderOrder = -1;
scene.add(sky);
const envScene = new THREE.Scene();
envScene.add(new THREE.Mesh(new THREE.SphereGeometry(100, 48, 24), skyMat));
const pmrem = new THREE.PMREMGenerator(renderer);
let envRT = null;

// ---------- Свет ----------
const hemi = new THREE.HemisphereLight(0xdfe8f5, 0x8a7d6a, 0.4);
const sun = new THREE.DirectionalLight(0xffffff, 3);
sun.castShadow = true;
const SH = Math.min(renderer.capabilities.maxTextureSize, lite ? 1024 : 4096);
// Солнце и геометрия статичны во время вращения камеры.
renderer.shadowMap.autoUpdate = false;
renderer.shadowMap.needsUpdate = true;
sun.shadow.mapSize.set(SH, SH);
sun.shadow.bias = -0.00025; sun.shadow.normalBias = 0.025;
Object.assign(sun.shadow.camera, { left: -30, right: 30, top: 30, bottom: -30, near: 20, far: 260 });
scene.add(hemi, sun, sun.target);
const fill = new THREE.AmbientLight(0xfff3e4, 0);
scene.add(fill);
const lamps = Array.from({ length: 6 }, () => { const l = new THREE.PointLight(0xffd3a0, 0, 16, 2); scene.add(l); return l; });

// ---------- Текстуры: цвет + рельеф (карта нормалей из карты высот) ----------
function cnv(size, draw, h = size) { const c = document.createElement('canvas'); c.width = size; c.height = h; draw(c.getContext('2d'), size, h); return c; }
function texOf(c, cover, srgb = true) {
  const t = new THREE.CanvasTexture(c);
  t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(1 / cover, 1 / cover);
  if (srgb) t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = ANISO;
  return t;
}
function normalOf(hc, k, cover) {
  const s = hc.width, src = hc.getContext('2d').getImageData(0, 0, s, s).data;
  const out = document.createElement('canvas'); out.width = out.height = s;
  const og = out.getContext('2d'), img = og.createImageData(s, s), d = img.data;
  const H = (x, y) => src[((((y + s) % s) * s) + ((x + s) % s)) * 4];
  for (let y = 0; y < s; y++) for (let x = 0; x < s; x++) {
    const dx = (H(x + 1, y) - H(x - 1, y)) / 255 * k, dy = (H(x, y + 1) - H(x, y - 1)) / 255 * k;
    const l = Math.hypot(dx, dy, 1), i = (y * s + x) * 4;
    d[i] = (-dx / l * 0.5 + 0.5) * 255; d[i + 1] = (dy / l * 0.5 + 0.5) * 255; d[i + 2] = (0.5 / l + 0.5) * 255; d[i + 3] = 255;
  }
  og.putImageData(img, 0, 0);
  return texOf(out, cover, false);
}
function dots(g, s, n, cols, r0, r1, a0, a1) {
  for (let i = 0; i < n; i++) { g.fillStyle = cols[(rnd() * cols.length) | 0]; g.globalAlpha = R(a0, a1); g.beginPath(); g.arc(rnd() * s, rnd() * s, R(r0, r1), 0, 7); g.fill(); }
  g.globalAlpha = 1;
}
function blobs(g, s, n, col, r0, r1, a) {
  for (let i = 0; i < n; i++) {
    const x = rnd() * s, y = rnd() * s, r = R(r0, r1);
    for (const [ox, oy] of [[0, 0], [s, 0], [-s, 0], [0, s], [0, -s]]) {
      const gr = g.createRadialGradient(x + ox, y + oy, 0, x + ox, y + oy, r); gr.addColorStop(0, col.replace('A', a)); gr.addColorStop(1, col.replace('A', 0));
      g.fillStyle = gr; g.fillRect(x + ox - r, y + oy - r, 2 * r, 2 * r);
    }
  }
}
// Прожилки мрамора: почти параллельные диагональные жилы с плавным меандром, мягким ореолом и ответвлениями
function veins(g, s, n, col, w0, w1) {
  g.lineCap = 'round'; g.lineJoin = 'round';
  const base = R(0.75, 1.05);
  const draw = (x, y, a, len, w, al, depth) => {
    const pts = [[x, y]], p1 = rnd() * 6, p2 = rnd() * 6, f1 = R(0.003, 0.008), f2 = R(0.02, 0.05);
    for (let t = 0; t < len; t += 5) { const da = Math.sin(t * f1 + p1) * 0.45 + Math.sin(t * f2 + p2) * 0.12; x += Math.cos(a + da) * 5; y += Math.sin(a + da) * 5; pts.push([x, y]); }
    for (const [lw, k] of [[w * 6, 0.07], [w * 2.4, 0.22], [w, 0.85]]) {
      g.strokeStyle = col.replace('A', (al * k).toFixed(3)); g.lineWidth = lw;
      g.beginPath(); g.moveTo(pts[0][0], pts[0][1]); for (const p of pts) g.lineTo(p[0], p[1]); g.stroke();
    }
    if (depth < 2) for (let b = 0; b < 2; b++) if (rnd() < 0.55) { const [bx, by] = pts[(rnd() * pts.length) | 0]; draw(bx, by, a + R(-0.8, 0.8), len * R(0.15, 0.4), w * 0.55, al * 0.8, depth + 1); }
  };
  for (let i = 0; i < n; i++) {
    const a = base + R(-0.22, 0.22), len = s * R(0.8, 1.6), cx = rnd() * s, cy = rnd() * s;
    draw(cx - Math.cos(a) * len / 2, cy - Math.sin(a) * len / 2, a, len, R(w0, w1), R(0.35, 0.8), 0);
  }
}
function grid(g, s, cols, rows, w, col, bond = false) {
  g.fillStyle = col; const cw = s / cols, rh = s / rows;
  for (let r = 0; r <= rows; r++) g.fillRect(0, r * rh - w / 2, s, w);
  for (let r = 0; r < rows; r++) for (let c = 0; c <= cols; c++) { const x = c * cw + (bond && r % 2 ? cw / 2 : 0); g.fillRect(x - w / 2, r * rh, w, rh); }
}
function mk(colorDraw, heightDraw, size, cover, k) {
  if (lite) size = Math.min(512, size);
  const color = texOf(cnv(size, colorDraw), cover);
  return heightDraw ? { map: color, normalMap: normalOf(cnv(size, heightDraw), k, cover) } : { map: color };
}
// Периодическое поле без швов. Ширина, плотность и цвет жилы зависят
// от двух независимых слоёв шума, края переходят в полупрозрачную дымку.
function mineral(s, plaster) {
  const size = s * s, noise = new Float32Array(size), detail = new Float32Array(size);
  const smooth = x => x * x * (3 - 2 * x);
  function layer(dst, n, gain) {
    const field = Float32Array.from({ length: n * n }, () => R(-gain, gain));
    for (let y = 0; y < s; y++) {
      const fy = y * n / s, a = Math.floor(fy) * n, b = (a + n) % field.length, v = smooth(fy % 1);
      for (let x = 0; x < s; x++) {
        const fx = x * n / s, i = Math.floor(fx), j = (i + 1) % n, u = smooth(fx % 1);
        dst[y*s+x] += ((1-u)*field[a+i] + u*field[a+j])*(1-v) + ((1-u)*field[b+i] + u*field[b+j])*v;
      }
    }
  }
  for (let n = 4, k = 1; n <= 256; n *= 2, k *= .58) {
    layer(noise, n, k); layer(detail, n * 2, k);
  }
  const c = cnv(s, g => {
    const img = g.createImageData(s,s), rgba = img.data;
    for (let i=0; i<size; i++) {
      const v = noise[i], q = detail[i], x=(i%s)/s, y=Math.floor(i/s)/s;
      const t = x-y + .102*v + .027*q + .07*Math.sin(2*PI*y);
      const width = .024 + .012*q, dist = Math.abs(t-Math.round(t));
      const seam = Math.max(0, 1-dist/Math.max(.009,width));
      const cloud = Math.max(0, 1 - dist/.145);
      const gold = Math.max(0,1-Math.abs(dist-.048-.014*q)/.019);
      const band = (cloud*cloud*19 + seam*32 + gold*12)*Math.max(0,Math.min(1.2,.64+v*.45-q*.28));
      const grit = ((i*16807%211)/211-.5)*3;
      const l = plaster ? 6*v + 3*q + grit - .10*band : 4*v + 3*q - band + grit;
      rgba[4*i] = (plaster ? 223 : 241)+l;
      rgba[4*i+1] = (plaster ? 206 : 233)+l - gold*2;
      rgba[4*i+2] = (plaster ? 183 : 221)+l - gold*4;
      rgba[4*i+3] = 255;
    }
    g.putImageData(img,0,0);
  });
  return { map: texOf(c, plaster ? 10.8 : 4.7) };
}

const T = {};
function buildTextures() {
  T.stucco = mk((g, s) => { g.fillStyle = '#efebe4'; g.fillRect(0, 0, s, s); blobs(g, s, 22, 'rgba(160,150,135,A)', 30, 120, 0.05); dots(g, s, 2600, ['#d9d2c6', '#fbf8f2'], 0.5, 1.4, 0.15, 0.4); },
    (g, s) => { g.fillStyle = '#808080'; g.fillRect(0, 0, s, s); dots(g, s, 7000, ['#000', '#fff'], 0.5, 1.8, 0.08, 0.3); }, 512, 1.6, 1.6);
  // Известняк: тёплый бежевый камень, кладка 1,2 × 0,6 м с едва заметными швами
  T.stone = mk((g, s) => {
    const rows = 4, rh = s / rows, bw = s / 2;
    for (let r = 0; r < rows; r++) for (let c = -1; c < 3; c++) {
      const x = c * bw + (r % 2) * bw / 2;
      g.fillStyle = `hsl(${R(35, 39)},${R(30, 37)}%,${R(76, 80)}%)`; g.fillRect(x, r * rh, bw, rh);
    }
    blobs(g, s, 40, 'rgba(180,160,128,A)', 30, 140, 0.1); blobs(g, s, 30, 'rgba(250,240,222,A)', 20, 90, 0.1);
    dots(g, s, 9000, ['#c9b89a', '#ece0ca', '#b8a588'], 0.5, 1.6, 0.15, 0.45);
    g.strokeStyle = 'rgba(150,128,98,.5)'; g.lineWidth = 2;
    for (let r = 0; r <= rows; r++) { g.beginPath(); g.moveTo(0, r * rh); g.lineTo(s, r * rh); g.stroke(); }
    for (let r = 0; r < rows; r++) for (let c = 0; c < 3; c++) { const x = c * bw + (r % 2) * bw / 2; g.beginPath(); g.moveTo(x, r * rh); g.lineTo(x, r * rh + rh); g.stroke(); }
  }, (g, s) => {
    g.fillStyle = '#808080'; g.fillRect(0, 0, s, s); dots(g, s, 14000, ['#000', '#fff'], 0.5, 1.8, 0.06, 0.25);
    const rows = 4, rh = s / rows, bw = s / 2; g.strokeStyle = '#222'; g.lineWidth = 4;
    for (let r = 0; r <= rows; r++) { g.beginPath(); g.moveTo(0, r * rh); g.lineTo(s, r * rh); g.stroke(); }
    for (let r = 0; r < rows; r++) for (let c = 0; c < 3; c++) { const x = c * bw + (r % 2) * bw / 2; g.beginPath(); g.moveTo(x, r * rh); g.lineTo(x, r * rh + rh); g.stroke(); }
  }, 1024, 2.4, 2.2);
  T.parquet = mk((g, s) => {
    const cw = s / 8, ph = cw / 3.2;
    for (let c = 0; c < 8; c++) {
      const x0 = c * cw, dir = c % 2 ? 1 : -1;
      for (let y = -cw - ph; y < s + cw; y += ph) {
        const l = R(35, 45), h = R(26, 32), sat = R(22, 30);
        g.save(); g.beginPath(); g.moveTo(x0, y); g.lineTo(x0 + cw, y + dir * cw); g.lineTo(x0 + cw, y + dir * cw + ph); g.lineTo(x0, y + ph); g.closePath(); g.clip();
        g.fillStyle = `hsl(${h},${sat}%,${l}%)`; g.fillRect(x0, Math.min(y, y + dir * cw) - 2, cw, cw + ph + 4);
        for (let k = 0; k < 9; k++) { const o = R(0, ph); g.strokeStyle = `hsla(${h - 4},${sat}%,${l - R(8, 18)}%,${R(0.15, 0.4)})`; g.lineWidth = R(0.5, 1.6); g.beginPath(); g.moveTo(x0, y + o); g.lineTo(x0 + cw, y + o + dir * cw); g.stroke(); }
        g.restore();
      }
    }
  }, (g, s) => {
    g.fillStyle = '#fff'; g.fillRect(0, 0, s, s); const cw = s / 8, ph = cw / 3.2; g.strokeStyle = '#000'; g.lineWidth = 2.2;
    for (let c = 0; c < 8; c++) { const x0 = c * cw, dir = c % 2 ? 1 : -1; for (let y = -cw - ph; y < s + cw; y += ph) { g.beginPath(); g.moveTo(x0, y); g.lineTo(x0 + cw, y + dir * cw); g.stroke(); } g.beginPath(); g.moveTo(x0, 0); g.lineTo(x0, s); g.stroke(); }
  }, 1024, 2.4, 3);
  T.marbleW = mk((g, s) => {
    g.fillStyle = '#f1eee8'; g.fillRect(0, 0, s, s); blobs(g, s, 16, 'rgba(205,196,184,A)', 60, 200, 0.35);
    veins(g, s, 9, 'rgba(150,140,128,A)', 0.5, 1.4); veins(g, s, 4, 'rgba(196,186,174,A)', 2, 4);
    grid(g, s, 2, 2, 2, 'rgba(170,160,150,.8)');
  }, (g, s) => { g.fillStyle = '#fff'; g.fillRect(0, 0, s, s); grid(g, s, 2, 2, 3, '#000'); }, 1024, 2.4, 2.5);
  T.venetian = mineral(lite ? 512 : 1024, true);
  T.venetian.normalMap = T.stucco.normalMap;
  // Пол: бежевый мрамор крема-марфиль, плиты 1,2 × 1,2 м
  T.crema = mk((g, s) => {
    const n = 2, c = s / n;
    for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) { g.fillStyle = `hsl(${R(35, 38)},${R(40, 46)}%,${R(79, 82)}%)`; g.fillRect(i * c, j * c, c, c); }
    blobs(g, s, 40, 'rgba(196,166,124,A)', 40, 180, 0.2); blobs(g, s, 30, 'rgba(250,242,228,A)', 30, 150, 0.35);
    veins(g, s, 2, 'rgba(204,180,144,A)', 2.8, 5); veins(g, s, 3, 'rgba(247,237,221,A)', 3, 5);
    dots(g, s, 5000, ['#cdb796', '#f4ead8', '#bba27e'], 0.4, 1.2, 0.12, 0.35);
    grid(g, s, n, n, 2, 'rgba(150,128,100,.55)');
  }, (g, s) => { g.fillStyle = '#fff'; g.fillRect(0, 0, s, s); grid(g, s, 2, 2, 3, '#000'); }, 1024, 2.4, 2.5);
  // Тёплый калакатта: светлый камень с золотисто-серыми жилами — столешницы, ванные, камины, акцентные стены
  T.calacatta = mineral(lite ? 512 : 1024, false);
  T.paving = mk((g, s) => {
    const cols = 4, rows = 6, cw = s / cols, rh = s / rows;
    for (let r = 0; r < rows; r++) for (let c = -1; c <= cols; c++) {
      const x = c * cw + (r % 2) * cw / 2, y = r * rh;
      g.fillStyle = `hsl(${R(34, 40)},${R(14, 22)}%,${R(78, 85)}%)`; g.fillRect(x, y, cw, rh);
    }
    blobs(g, s, 30, 'rgba(170,150,120,A)', 20, 80, 0.12); dots(g, s, 1400, ['#b9ab95', '#a8987f'], 0.6, 2.2, 0.2, 0.55);
    grid(g, s, cols, rows, 3, '#b0a491', true);
  }, (g, s) => { g.fillStyle = '#fff'; g.fillRect(0, 0, s, s); dots(g, s, 1400, ['#555'], 0.6, 2.2, 0.3, 0.7); grid(g, s, 4, 6, 5, '#000', true); }, 1024, 3.6, 3);
  T.roof = mk((g, s) => {
    const n = 10, w = s / n, h = s / n;
    for (let r = 0; r < n; r++) for (let c = -1; c <= n; c++) {
      const x = c * w + (r % 2) * w / 2, y = r * h, l = R(28, 35);
      const gr = g.createLinearGradient(0, y, 0, y + h); gr.addColorStop(0, `hsl(30,3%,${l + 3}%)`); gr.addColorStop(1, `hsl(30,3%,${l - 3}%)`);
      g.fillStyle = gr; g.fillRect(x, y, w, h); g.fillStyle = 'rgba(0,0,0,.35)'; g.fillRect(x, y, 1.5, h); g.fillRect(x,y+h-4,w,4);
    }
  }, (g, s) => {
    const n = 10, w = s / n, h = s / n;
    for (let r = 0; r < n; r++) { const gr = g.createLinearGradient(0, r * h, 0, r * h + h); gr.addColorStop(0, '#606060'); gr.addColorStop(0.92, '#ffffff'); gr.addColorStop(1, '#202020'); g.fillStyle = gr; g.fillRect(0, r * h, s, h); }
    g.fillStyle = '#000'; for (let r = 0; r < n; r++) for (let c = 0; c <= n; c++) g.fillRect(c * w + (r % 2) * w / 2, r * h, 1.5, h);
  }, 512, 2.6, 4);
  T.lawn = mk((g, s) => {
    g.fillStyle = '#536139'; g.fillRect(0, 0, s, s);
    for (let i = 0; i < 16000; i++) { const x = rnd() * s, y = rnd() * s, l = R(0.6, 2.2); g.strokeStyle = `hsla(${R(78, 95)},${R(22, 38)}%,${R(24, 44)}%,.8)`; g.lineWidth = R(0.6, 1.2); g.beginPath(); g.moveTo(x, y); g.lineTo(x + R(-1, 1), y - l * 2); g.stroke(); }
  }, (g, s) => { g.fillStyle = '#808080'; g.fillRect(0, 0, s, s); dots(g, s, 9000, ['#000', '#fff'], 0.5, 1.5, 0.2, 0.5); }, 512, 1.4, 2);
  T.ground = mk((g, s) => { g.fillStyle = '#d9d2c4'; g.fillRect(0, 0, s, s); blobs(g, s, 26, 'rgba(160,146,120,A)', 40, 160, 0.021); dots(g, s, 5000, ['#c3b9a7', '#ece6da', '#b2a690'], 0.5, 1.6, 0.2, 0.5); },
    (g, s) => { g.fillStyle = '#808080'; g.fillRect(0, 0, s, s); dots(g, s, 6000, ['#000', '#fff'], 0.5, 1.6, 0.15, 0.4); }, 512, 7, 1.5);
  T.marble = mk((g, s) => {
    const gr = g.createLinearGradient(0, 0, s, s); gr.addColorStop(0, '#8f8a84'); gr.addColorStop(1, '#a7a29b');
    g.fillStyle = gr; g.fillRect(0, 0, s, s); blobs(g, s, 20, 'rgba(120,114,108,A)', 40, 140, 0.35); dots(g, s, 1500, ['#77726c', '#bdb8b1'], 0.5, 2, 0.1, 0.35);
    veins(g, s, 11, 'rgba(240,238,233,A)', 0.6, 2.0); grid(g, s, 2, 4, 2, 'rgba(70,66,62,.7)', true);
  }, (g, s) => { g.fillStyle = '#fff'; g.fillRect(0, 0, s, s); grid(g, s, 2, 4, 3, '#000', true); }, 1024, 3, 2);
  T.weave = { normalMap: normalOf(cnv(256, (g, s) => { for (let y = 0; y < s; y += 4) for (let x = 0; x < s; x += 4) { const v = ((x + y) / 4) % 2 ? 200 : 70; g.fillStyle = `rgb(${v},${v},${v})`; g.fillRect(x, y, 4, 4); } dots(g, s, 900, ['#000', '#fff'], 0.5, 1.2, 0.2, 0.4); }), 2.2, 0.25) };
  T.walnut = mk((g, s) => { g.fillStyle = '#705340'; g.fillRect(0, 0, s, s); for (let i = 0; i < 160; i++) { g.strokeStyle = `rgba(${R(30, 60)},${R(18, 36)},${R(10, 22)},${R(0.15, 0.5)})`; g.lineWidth = R(0.5, 3); const y = rnd() * s; g.beginPath(); g.moveTo(0, y); for (let x = 0; x <= s; x += 32) g.lineTo(x, y + Math.sin(x / R(40, 90) + i) * R(1, 4)); g.stroke(); } }, null, 512, 1.2);
  T.oak = mk((g, s) => { g.fillStyle = '#c9a982'; g.fillRect(0, 0, s, s); for (let i = 0; i < 160; i++) { g.strokeStyle = `rgba(${R(120, 160)},${R(85, 115)},${R(50, 75)},${R(0.12, 0.4)})`; g.lineWidth = R(0.5, 3); const y = rnd() * s; g.beginPath(); g.moveTo(0, y); for (let x = 0; x <= s; x += 32) g.lineTo(x, y + Math.sin(x / R(40, 90) + i) * R(1, 4)); g.stroke(); } }, null, 512, 1.2);
  T.concrete = mk((g, s) => { g.fillStyle = '#c4bfb7'; g.fillRect(0, 0, s, s); blobs(g, s, 24, 'rgba(120,115,108,A)', 30, 120, 0.12); dots(g, s, 2500, ['#aaa59d', '#d3cec6'], 0.5, 1.5, 0.15, 0.4); }, null, 512, 3);
  T.leafBroad = texOf(cnv(128, (g, w, h) => {
    g.clearRect(0, 0, w, h); g.beginPath(); g.moveTo(w / 2, h - 4); g.bezierCurveTo(w * 1.05, h * 0.7, w * 0.98, h * 0.18, w / 2, 3); g.bezierCurveTo(w * 0.02, h * 0.18, -w * 0.05, h * 0.7, w / 2, h - 4); g.closePath();
    const gr = g.createLinearGradient(0, h, w, 0); gr.addColorStop(0, '#2f4a1f'); gr.addColorStop(1, '#5c7a34'); g.fillStyle = gr; g.fill();
    g.strokeStyle = 'rgba(190,210,140,.55)'; g.lineWidth = 2.5; g.beginPath(); g.moveTo(w / 2, h - 4); g.lineTo(w / 2, 8); g.stroke();
    g.lineWidth = 1; for (let k = 0.2; k < 0.9; k += 0.12) { g.beginPath(); g.moveTo(w / 2, h * (1 - k)); g.lineTo(w * 0.15, h * (1 - k) - 20); g.moveTo(w / 2, h * (1 - k)); g.lineTo(w * 0.85, h * (1 - k) - 20); g.stroke(); }
  }, 192), 1);
  T.leafOlive = texOf(cnv(32, (g, w, h) => {
    g.clearRect(0, 0, w, h); g.beginPath(); g.ellipse(w / 2, h / 2, w * 0.3, h * 0.47, 0, 0, 7);
    const gr = g.createLinearGradient(0, 0, w, 0); gr.addColorStop(0, '#5f6f4a'); gr.addColorStop(1, '#8a9a70'); g.fillStyle = gr; g.fill();
  }, 128), 1);
  for (const t of [T.leafBroad, T.leafOlive]) { t.wrapS = t.wrapT = THREE.ClampToEdgeWrapping; t.repeat.set(1, 1); }
  T.art = [0, 1, 2, 3].map(i => texOf(cnv(256, (g, s, h) => {
    const pal = [['#e9e1d4', '#c8a27a', '#5d6b63', '#2f3436'], ['#efe9df', '#a9b6b0', '#d7c3a5', '#45413d'], ['#e5dccd', '#b5583f', '#e0b77c', '#33302c'], ['#f0ece4', '#8d9aa6', '#c9b79c', '#1f2326']][i];
    g.fillStyle = pal[0]; g.fillRect(0, 0, s, h);
    for (let k = 0; k < 5; k++) { g.fillStyle = pal[1 + (k % 3)]; g.globalAlpha = R(0.55, 0.9); g.beginPath(); if (k % 2) g.arc(R(40, 216), R(60, 300), R(30, 110), 0, 7); else g.fillRect(R(0, 160), R(0, 260), R(60, 180), R(40, 160)); g.fill(); }
    g.globalAlpha = 1; dots(g, s, 3000, ['#000', '#fff'], 0.4, 1, 0.03, 0.08);
  }, 360), 1));
  T.art.forEach(t => { t.wrapS = t.wrapT = THREE.ClampToEdgeWrapping; t.repeat.set(1, 1); });
  // Ковры: шерсть с каймой, абстракция, геометрия
  const rugTex = (base, draw) => { const t = texOf(cnv(512, (g, s) => { g.fillStyle = base; g.fillRect(0, 0, s, s); draw(g, s); dots(g, s, 12000, ['#000', '#fff'], 0.4, 1.1, 0.03, 0.08); }), 1); t.wrapS = t.wrapT = THREE.ClampToEdgeWrapping; return t; };
  T.rugA = rugTex('#e9e1d3', (g, s) => { blobs(g, s, 10, 'rgba(210,198,180,A)', 40, 120, 0.25); g.strokeStyle = '#cdbda4'; g.lineWidth = 12; g.strokeRect(34, 34, s - 68, s - 68); g.lineWidth = 3; g.strokeRect(58, 58, s - 116, s - 116); });
  T.rugB = rugTex('#b8a993', (g, s) => { blobs(g, s, 14, 'rgba(236,226,210,A)', 40, 150, 0.45); blobs(g, s, 10, 'rgba(118,102,86,A)', 30, 110, 0.3); g.strokeStyle = '#8f7f6b'; g.lineWidth = 14; g.strokeRect(7, 7, s - 14, s - 14); });
  T.rugC = rugTex('#dcd4c7', (g, s) => { g.strokeStyle = 'rgba(150,136,116,.65)'; g.lineWidth = 3; const n = 7, c = (s - 60) / n; for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) { g.beginPath(); g.ellipse(30 + i * c + c / 2, 30 + j * c + c / 2, c * 0.44, c * 0.44, PI / 4, 0, 7); g.stroke(); } g.lineWidth = 16; g.strokeStyle = '#a3957f'; g.strokeRect(8, 8, s - 16, s - 16); });
  // Самшит и кипарисы: мелкая листва
  T.hedge = mk((g, s) => { g.fillStyle = '#2c4220'; g.fillRect(0, 0, s, s); dots(g, s, 16000, ['#3d5a2a', '#4d6c31', '#24381a', '#5f7f3c', '#6b8a45'], 1, 3.4, 0.5, 0.95); },
    (g, s) => { g.fillStyle = '#707070'; g.fillRect(0, 0, s, s); dots(g, s, 14000, ['#000', '#fff'], 1, 3.4, 0.35, 0.8); }, 512, 0.9, 5);
  // Свечение скрытой подсветки потолка: ярче у краёв ниши
  T.coveGlow = (() => { const c = cnv(128, (g, s) => { const d = g.createImageData(s, s); for (let y = 0; y < s; y++) for (let x = 0; x < s; x++) { const e = Math.min(x, y, s - 1 - x, s - 1 - y) / s, v = Math.exp(-e * 12) * 255, i = (y * s + x) * 4; d.data[i] = d.data[i + 1] = d.data[i + 2] = v; d.data[i + 3] = 255; } g.putImageData(d, 0, 0); }); return new THREE.CanvasTexture(c); })();
  buildExteriorTextures();
  buildNatureTextures();
}
// Фасад и сад по экстерьерному проекту: чешуйчатый сланец, фальцевый цинк,
// рваный камень, мощение с ромбами, гранит, асфальт, цветущие кусты, листва.
const hash2 = (a, b) => { const v = Math.sin(a * 127.1 + b * 311.7) * 43758.5453; return v - Math.floor(v); };
// Скальный известняк для склонов: слои с уступами, трещины, лишайник (рисунок и рельеф совпадают)
function buildNatureTextures() {
  const strata = (g, s, hgt) => {
    seed = 515; const k = s / 512;
    g.fillStyle = hgt ? '#7a7a7a' : '#a09684'; g.fillRect(0, 0, s, s);
    for (let y = 0; y < s;) {
      const h = Math.min(s - y, R(6, 40) * k);
      g.globalAlpha = R(.45, .9);
      g.fillStyle = hgt ? `hsl(0,0%,${R(35, 62)}%)` : `hsl(${R(26, 40)},${R(9, 20)}%,${R(46, 70)}%)`; g.fillRect(0, y, s, h);
      g.globalAlpha = 1;
      g.fillStyle = hgt ? '#d8d8d8' : 'rgba(236,228,208,.45)'; g.fillRect(0, y, s, Math.max(1, h * .12));
      g.fillStyle = hgt ? '#202020' : 'rgba(60,52,42,.35)'; g.fillRect(0, y + h - Math.max(1, h * .1), s, Math.max(1, h * .1));
      y += h;
    }
    for (let i = 0; i < 80; i++) {
      const x0 = rnd() * s, y0 = rnd() * s, len = R(30, 200) * k, w = R(.8, 2.6) * k, pts = [];
      let x = x0, y = y0; for (let t = 0; t < len; t += 5 * k) { x += R(-2.5, 2.5) * k; y += 5 * k; pts.push([x, y]); }
      g.strokeStyle = hgt ? 'rgba(0,0,0,.85)' : 'rgba(48,40,32,.62)'; g.lineWidth = w;
      for (const oy of [0, -s]) { g.beginPath(); g.moveTo(x0, y0 + oy); for (const [px, py] of pts) g.lineTo(px, py + oy); g.stroke(); }
    }
    if (!hgt) {
      blobs(g, s, 30, 'rgba(84,96,52,A)', 12 * k, 56 * k, .26);
      blobs(g, s, 34, 'rgba(70,62,52,A)', 20 * k, 90 * k, .14);
      dots(g, s, 9000, ['#7d7466', '#cbc2b0', '#5f574c', '#8d8a62'], .5, 1.8 * k, .2, .5);
    } else dots(g, s, 7000, ['#000', '#fff'], .5, 1.8 * k, .15, .4);
  };
  T.rock = mk((g, s) => strata(g, s, false), (g, s) => strata(g, s, true), 1024, 22, 3);
}
function buildExteriorTextures() {
  // Рыбья чешуя: ряды скруглённых плиток, верхний ряд перекрывает нижний
  const scale = (g, s, height) => {
    const cols = 8, rows = 10, w = s / cols, h = s / rows;
    g.fillStyle = height ? '#000' : '#26282b'; g.fillRect(0, 0, s, s);
    for (let r = rows; r >= -1; r--) for (let c = -1; c <= cols; c++) {
      const x = c * w + (r & 1) * w / 2, y = r * h, k = hash2((r + rows) % rows, (c + cols) % cols);
      const top = y - h * 0.7, bot = y + h - w / 2;
      g.beginPath(); g.moveTo(x + 1, top); g.lineTo(x + w - 1, top); g.lineTo(x + w - 1, bot); g.arc(x + w / 2, bot, w / 2 - 1, 0, PI); g.closePath();
      if (height) {
        const gr = g.createLinearGradient(0, top, 0, bot + w / 2); gr.addColorStop(0, '#303030'); gr.addColorStop(1, '#e0e0e0'); g.fillStyle = gr; g.fill();
      } else {
        const l = 24 + k * 13, warm = hash2(c * 3 + 1, r * 7 + 2) > 0.8;
        const gr = g.createLinearGradient(0, top, 0, bot + w / 2); gr.addColorStop(0, `hsl(${warm ? 28 : 212},${warm ? 7 : 6}%,${l - 6}%)`); gr.addColorStop(1, `hsl(${warm ? 28 : 212},${warm ? 7 : 6}%,${l + 4}%)`);
        g.fillStyle = gr; g.fill();
      }
      g.strokeStyle = height ? '#000' : 'rgba(8,9,10,.7)'; g.lineWidth = height ? 3 : 2;
      g.beginPath(); g.arc(x + w / 2, bot, w / 2 - 1, 0, PI); g.stroke();
    }
    if (!height) dots(g, s, 5000, ['#555a60', '#1a1b1d', '#6d7177'], 0.5, 1.3, 0.15, 0.4);
  };
  T.scale = mk((g, s) => scale(g, s, false), (g, s) => scale(g, s, true), 512, 1.9, 3.2);
  // Фальцевый цинк: панели 0,5 м с поднятыми гребнями
  T.zinc = mk((g, s) => {
    g.fillStyle = '#8c98a4'; g.fillRect(0, 0, s, s);
    for (let i = 0; i < 4; i++) { g.fillStyle = `hsl(208,${R(8, 12)}%,${R(56, 62)}%)`; g.fillRect(i * s / 4, 0, s / 4, s); }
    blobs(g, s, 18, 'rgba(70,80,92,A)', 30, 120, 0.08); blobs(g, s, 14, 'rgba(210,218,226,A)', 30, 110, 0.08);
    for (let i = 0; i < 4; i++) { const x = i * s / 4; g.fillStyle = '#c4ccd3'; g.fillRect(x - 2, 0, 3, s); g.fillStyle = 'rgba(40,48,56,.55)'; g.fillRect(x + 1, 0, 3, s); }
  }, (g, s) => { g.fillStyle = '#808080'; g.fillRect(0, 0, s, s); for (let i = 0; i < 4; i++) { g.fillStyle = '#fff'; g.fillRect(i * s / 4 - 3, 0, 6, s); } }, 512, 2.0, 2.4);
  // Рваный камень в ленточной кладке
  const ledger = (g, s, height) => {
    g.fillStyle = height ? '#000' : '#7c7064'; g.fillRect(0, 0, s, s);
    let y = 0, row = 0; const px = s / 1024;
    while (y < s) {
      const h = Math.min(s - y, Math.round(R(18, 58) * px)); let x = -R(0, 200) * px;
      while (x < s) {
        const w = R(140, 520) * px, k = hash2(row, Math.round(x));
        if (height) { const v = 120 + k * 120 | 0; g.fillStyle = `rgb(${v},${v},${v})`; }
        else g.fillStyle = `hsl(${34 + k * 9},${14 + k * 10}%,${70 + hash2(x, row) * 17}%)`;
        g.fillRect(x + 1.5, y + 1.5, w - 3, h - 3);
        if (x + w > s) { g.fillRect(x - s + 1.5, y + 1.5, w - 3, h - 3); }
        x += w;
      }
      y += h; row++;
    }
    if (!height) { blobs(g, s, 20, 'rgba(120,100,80,A)', 30, 120, 0.1); dots(g, s, 7000, ['#8f8473', '#e8dfcf', '#6e6558'], 0.5, 1.4, 0.15, 0.45); }
    else dots(g, s, 7000, ['#000', '#fff'], 0.5, 1.6, 0.1, 0.3);
  };
  T.ledger = mk((g, s) => ledger(g, s, false), (g, s) => { seed = 4242; ledger(g, s, true); }, 1024, 1.5, 6);
  { // одинаковый рисунок кладки на цвете и рельефе
    seed = 4242; T.ledger.map = texOf(cnv(lite ? 512 : 1024, (g, s) => ledger(g, s, false)), 1.5);
  }
  // Травертин с ромбами и тёмными шнурами — плиты 1,2 × 1,2 м
  const diamond = (g, s, height) => {
    const n = 2, c = s / n;
    for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) {
      const x0 = i * c, y0 = j * c, cx = x0 + c / 2, cy = y0 + c / 2;
      g.fillStyle = height ? '#c8c8c8' : `hsl(${R(36, 40)},${R(22, 28)}%,${R(84, 88)}%)`; g.fillRect(x0, y0, c, c);
      g.strokeStyle = height ? '#9a9a9a' : '#6f6b66'; g.lineWidth = c * 0.045;
      const m = c * 0.13; g.beginPath(); g.moveTo(cx, y0 + m); g.lineTo(x0 + c - m, cy); g.lineTo(cx, y0 + c - m); g.lineTo(x0 + m, cy); g.closePath(); g.stroke();
      const q = c * 0.075; g.fillStyle = height ? '#9a9a9a' : '#66625d'; g.beginPath(); g.moveTo(cx, cy - q); g.lineTo(cx + q, cy); g.lineTo(cx, cy + q); g.lineTo(cx - q, cy); g.closePath(); g.fill();
    }
    if (!height) { blobs(g, s, 40, 'rgba(190,168,130,A)', 20, 90, 0.12); dots(g, s, 9000, ['#cbbda5', '#f4ecdd', '#b8a98f'], 0.4, 1.4, 0.15, 0.45); }
    g.fillStyle = height ? '#000' : '#8d877e'; for (let k = 0; k <= n; k++) { g.fillRect(k * c - 2, 0, 4, s); g.fillRect(0, k * c - 2, s, 4); }
  };
  T.diamond = mk((g, s) => diamond(g, s, false), (g, s) => diamond(g, s, true), 1024, 2.4, 1.6);
  T.granite = mk((g, s) => { g.fillStyle = '#b9b5ae'; g.fillRect(0, 0, s, s); dots(g, s, 16000, ['#e9e6e0', '#77736d', '#3c3a37', '#c9b9a5'], 0.5, 1.6, 0.35, 0.8); },
    (g, s) => { g.fillStyle = '#808080'; g.fillRect(0, 0, s, s); dots(g, s, 6000, ['#000', '#fff'], 0.5, 1.4, 0.1, 0.3); }, 512, 0.8, 1.2);
  T.asphalt = mk((g, s) => { g.fillStyle = '#545456'; g.fillRect(0, 0, s, s); blobs(g, s, 20, 'rgba(30,30,32,A)', 40, 160, 0.12); dots(g, s, 16000, ['#7a7a7c', '#3a3a3c', '#8a8680'], 0.5, 1.3, 0.25, 0.6); },
    (g, s) => { g.fillStyle = '#808080'; g.fillRect(0, 0, s, s); dots(g, s, 16000, ['#000', '#fff'], 0.5, 1.3, 0.15, 0.4); }, 512, 4, 1.2);
  // Метельчатые гортензии и белые розы: кремовые соцветия по тёмной листве
  T.bloom = mk((g, s) => {
    g.fillStyle = '#2f4a22'; g.fillRect(0, 0, s, s); dots(g, s, 6000, ['#3d5a2a', '#4d6c31', '#24381a'], 1, 3, 0.5, 0.9);
    for (let i = 0; i < 260; i++) { const x = rnd() * s, y = rnd() * s, r = R(5, 13);
      for (let k = 0; k < 22; k++) { const a = rnd() * 7, d = rnd() * r; g.fillStyle = ['#fbf7ea', '#efe8d2', '#e3dcc0', '#fffdf6'][k & 3]; g.globalAlpha = 0.95; g.beginPath(); g.arc(x + Math.cos(a) * d, y + Math.sin(a) * d, R(1.2, 2.6), 0, 7); g.fill(); }
    }
    g.globalAlpha = 1;
  }, (g, s) => { g.fillStyle = '#606060'; g.fillRect(0, 0, s, s); dots(g, s, 9000, ['#000', '#fff'], 1, 3, 0.3, 0.7); }, 512, 0.8, 4);
  // Карточка кроны: мелкие светло-зелёные листья на прозрачном фоне
  const foliage = (hue, light) => texOf(cnv(256, (g, w, h) => {
    g.clearRect(0, 0, w, h);
    for (let i = 0; i < 230; i++) {
      const a = rnd() * 7, d = Math.sqrt(rnd()) * w * 0.44, x = w / 2 + Math.cos(a) * d, y = h / 2 + Math.sin(a) * d * 0.9;
      g.save(); g.translate(x, y); g.rotate(rnd() * 7); g.beginPath(); g.ellipse(0, 0, R(3, 5.5), R(6, 10), 0, 0, 7);
      g.fillStyle = `hsl(${hue + R(-8, 8)},${R(38, 58)}%,${light + R(-12, 10)}%)`; g.fill(); g.restore();
    }
    g.strokeStyle = 'rgba(70,60,45,.6)'; g.lineWidth = 1.2;
    for (let i = 0; i < 9; i++) { const a = rnd() * 7; g.beginPath(); g.moveTo(w / 2, h / 2); g.lineTo(w / 2 + Math.cos(a) * w * 0.38, h / 2 + Math.sin(a) * h * 0.38); g.stroke(); }
  }), 1);
  T.foliage = foliage(72, 44); T.foliageY = foliage(64, 52);
  for (const t of [T.foliage, T.foliageY]) { t.wrapS = t.wrapT = THREE.ClampToEdgeWrapping; t.repeat.set(1, 1); }
  T.birch = texOf(cnv(256, (g, s) => {
    g.fillStyle = '#ece8df'; g.fillRect(0, 0, s, s); dots(g, s, 1500, ['#d8d2c6', '#f8f6f1'], 0.5, 1.5, 0.3, 0.6);
    for (let i = 0; i < 40; i++) { g.fillStyle = `rgba(35,32,30,${R(0.5, 0.9)})`; g.fillRect(rnd() * s, rnd() * s, R(8, 40), R(1.5, 4)); }
  }), 1);
  T.birch.repeat.set(2, 3);
}
const gradTex = (() => {
  const c = document.createElement('canvas'); c.width = 4; c.height = 128; const g = c.getContext('2d');
  const gr = g.createLinearGradient(0, 128, 0, 0); gr.addColorStop(0, '#fff'); gr.addColorStop(1, '#000');
  g.fillStyle = gr; g.fillRect(0, 0, 4, 128); return new THREE.CanvasTexture(c);
})();

// ---------- Материалы ----------
const std = o => new THREE.MeshStandardMaterial(o);
const M = {};
// Небольшая тёплая студия для непрямого света и бликов в интерьерах.
// Используем один PMREM для всех комнат, без перерисовки на каждом кадре.
function interiorProbe() {
  const box = new THREE.Scene();
  box.background = new THREE.Color(0xa59486);
  function panel(w,h,x,y,z,ry,rx,c,energy) {
    const m = new THREE.MeshBasicMaterial({color:new THREE.Color(c).multiplyScalar(energy),side:THREE.DoubleSide});
    const p = new THREE.Mesh(new THREE.PlaneGeometry(w,h),m);
    p.position.set(x,y,z);p.rotation.set(rx,ry,0);box.add(p);
  }
  for(const sign of [-1,1]) {
    panel(14,14,0,sign*3.4,0,0,PI/2,sign>0?0xffefdc:0xb69b82,.6);
    panel(14,8,0,0,sign*6,0,0,0xe6cfb2,.47);
    for(const x of [-4,0,4]) {
      panel(1.7,5.9,x,-.36,sign*5.7,0,0,0x6a4832,.7);
      panel(.12,3.8,x+1,.32,sign*5.68,0,0,0xffd69a,2.1);
    }
    for(const z of [-3.6,-1.2,1.2,3.6]) panel(2.18,5,sign*5,.35,z,PI/2,0,0xfff8ef,1.1);
    panel(11,.13,0,3.25,sign*2,0,PI/2,0xffe6c6,3);
  }
  const rt=pmrem.fromScene(box,0,.1,30);
  box.traverse(o=>{ if(o.isMesh){o.geometry.dispose();o.material.dispose();} });
  return rt;
}
let roomRT;
function reflectRoom() {
  const indoor=['room','walkIn','plan'].includes(state.mode);
  if(indoor && !roomRT) roomRT=interiorProbe();
  scene.environment=indoor?roomRT.texture:envRT?.texture || null;
}

// Небольшие пятна подсветки и контактные тени без индивидуального источника на каждый светильник.
function halo(color,opacity,mode) {
  const tex=new THREE.CanvasTexture(cnv(128,(g,s)=>{
    const data=g.createImageData(s,s);
    for(let i=0;i<s*s;i++){
      const x=(i%s+.5)/s*2-1, y=1-(Math.floor(i/s)+.5)/s;
      let v=Math.max(0,1-x*x-(2*y-1)**2)**2.4;
      if(mode==='beam') v=(1-y)**2.6*Math.max(0,1-(x/(.19+1.23*y))**2)**2;
      if(mode==='ground') v=Math.max(0,1-x*x-(2*y-1)**2)**1.5;
      const j=i*4;
      data.data[j]=data.data[j+1]=data.data[j+2]=v*255; data.data[j+3]=255;
    }
    g.putImageData(data,0,0);
  }));
  return new THREE.MeshBasicMaterial({alphaMap:tex,color,opacity,transparent:true,side:THREE.DoubleSide,
    blending:mode==='ground'?THREE.NormalBlending:THREE.AdditiveBlending,depthWrite:false, fog:false});
}

function buildMaterials() {
  const n = (t, s) => ({ ...t, normalScale: new THREE.Vector2(s, s) });
  Object.assign(M, {
    poolLight: halo(0xffc47d,.36,'pool'),
    gardenLamp: halo(0xffb96c,.38,'pool'),
    uplight: halo(0xffc785,.94,'beam'),
    contact: halo(0x261506,.54,'ground'),
    // Бежевый известняк: стены — кладка с тонкими швами, тяги и пилястры — гладкий камень того же тона, цоколь чуть темнее
    stucco: std({ ...n(T.stone, 0.3), color: 0xf0e8dc, roughness: 0.86 }),
    trim: std({ color: 0xdfd0b6, normalMap: T.stucco.normalMap, normalScale: new THREE.Vector2(0.25, 0.25), roughness: 0.74 }),
    plinth: std({ ...n(T.granite, 0.5), color: 0xcdbb9d, roughness: 0.6 }),
    scale: std({ ...n(T.scale, 1.15), roughness: 0.58, envMapIntensity: 0.7 }),
    zinc: std({ ...n(T.zinc, 0.9), metalness: 0.45, roughness: 0.42, envMapIntensity: 1.0 }),
    zincRib: std({ color: 0xc4cbd1, metalness: 0.7, roughness: 0.3 }),
    membrane: std({ color: 0x4a4d51, roughness: 0.85 }),
    ledger: std({ ...n(T.ledger, 1.1), color: 0xf3dfbf, roughness: 0.92 }),   // рваный камень в тон известняку
    diamond: std({ ...n(T.diamond, 0.45), roughness: 0.55, envMapIntensity: 0.6 }),
    granite: std({ ...n(T.granite, 0.5), roughness: 0.5 }),
    graniteD: std({ ...n(T.granite, 0.5), color: 0x7a7672, roughness: 0.5 }),
    bronze: std({ color: 0x4a3a2c, metalness: 0.75, roughness: 0.36 }),
    asphalt: std({ ...n(T.asphalt, 0.8), color: 0x8c8c8e, roughness: 0.95 }),
    bloom: std({ ...n(T.bloom, 1.2), roughness: 0.9, envMapIntensity: 0.6 }),
    foliage: std({ map: T.foliage, alphaTest: 0.45, side: THREE.DoubleSide, roughness: 0.7, envMapIntensity: 0.6 }),
    foliageY: std({ map: T.foliageY, alphaTest: 0.45, side: THREE.DoubleSide, roughness: 0.7, envMapIntensity: 0.6 }),
    birch: std({ map: T.birch, roughness: 0.8 }),
    marble: std({ ...n(T.marble, 0.6), roughness: 0.2, envMapIntensity: 1.2 }),
    ridge: std({color:0x393635,roughness:.65,emissive:0x131318}),
    roof: std({ ...n(T.roof, 1.12), emissiveMap:T.roof.map, emissive:0x879dbc, color: 0x9caab5, roughness: 0.65, envMapIntensity: 0.55 }),
    frame: std({ color: 0x2a2623, metalness: 0.65, roughness: 0.32 }),
    glass: std({ color: 0xc9d6dc, metalness: 0.9, roughness: 0.03, transparent: true, opacity: 0.3, depthWrite: false, side: THREE.DoubleSide, envMapIntensity: 1.8 }),
    glassIn: std({ color: 0xe4eef0, metalness: 0.3, roughness: 0.04, transparent: true, opacity: 0.2, depthWrite: false, side: THREE.DoubleSide }),
    panel: std({ color: 0x4f4b47, roughness: 0.5, metalness: 0.2 }),
    wallIn: std({ ...n(T.venetian, 0.14), roughness: 0.5, envMapIntensity: 0.55 }),
    ceil: std({ color: 0xf4ece0, normalMap: T.stucco.normalMap, normalScale: new THREE.Vector2(0.1, 0.1), roughness: 0.95 }),
    cap: std({ color: 0x2e2926, roughness: 0.9 }),
    parquet: std({ ...n(T.parquet, 0.6), roughness: 0.42 }),
    floorStone: std({ ...n(T.crema, 0.21), color: 0xfff1dc, roughness: 0.205, envMapIntensity: 0.34 }),
    concrete: std({ ...T.concrete, roughness: 0.85 }),
    paving: std({ ...n(T.paving, 0.8), roughness: 0.82 }),
    lawn: std({ ...n(T.lawn, 1.0), roughness: 1, envMapIntensity: 0.6 }),
    ground: std({ ...n(T.ground, 0.6), emissive:0xffefdc, emissiveMap:T.ground.map, roughness: 1, envMapIntensity: 0.7 }),
    fabric: std({ color: 0xeee8de, normalMap: T.weave.normalMap, normalScale: new THREE.Vector2(0.5, 0.5), roughness: 1 }),
    fabric2: std({ color: 0xc2ae94, normalMap: T.weave.normalMap, normalScale: new THREE.Vector2(0.5, 0.5), roughness: 1 }),
    linen: std({ color: 0xf7f4ef, normalMap: T.weave.normalMap, normalScale: new THREE.Vector2(0.3, 0.3), roughness: 1 }),
    velvet: std({ color: 0x886e55, normalMap: T.weave.normalMap, normalScale: new THREE.Vector2(0.25, 0.25), roughness: 0.75 }),
    walnut: std({ ...T.walnut, roughness: 0.5 }),
    oak: std({ ...T.oak, roughness: 0.55 }),
    stone: std({ ...T.marbleW, color: 0xe6ddd0, roughness: 0.3 }),
    stoneW: std({ ...T.calacatta, roughness: 0.22, envMapIntensity: 0.55 }),
    black: std({ color: 0x1d1c1b, roughness: 0.35, metalness: 0.3 }),
    brass: std({ color: 0xc8a065, metalness: 1, roughness: 0.25 }),
    ceramic: std({ color: 0xfbfaf8, roughness: 0.08 }),
    water: std({ color: 0x416065, roughness: 0.1, metalness: 0.4, transparent: true, opacity: 0.72, envMapIntensity: 0.62 }),
    mirror: std({ color: 0xded7cd, metalness: 0.92, roughness: 0.12, envMapIntensity: 0.8 }),
    tv: std({ color: 0x080809, roughness: 0.08, metalness: 0.4 }),
    leaf: std({ map: T.leafBroad, alphaTest: 0.5, side: THREE.DoubleSide, roughness: 0.55 }),
    olive: std({ map: T.leafOlive, alphaTest: 0.5, side: THREE.DoubleSide, roughness: 0.7 }),
    trunk: std({ color: 0x7a6a58, roughness: 1, normalMap: T.stucco.normalMap, normalScale: new THREE.Vector2(2, 2) }),
    pot: std({ color: 0xdcd4c8, roughness: 0.85, normalMap: T.stucco.normalMap, normalScale: new THREE.Vector2(0.6, 0.6) }),
    soil: std({ color: 0x3b3027, roughness: 1 }),
    rug: std({ color: 0xd9cdbb, normalMap: T.weave.normalMap, normalScale: new THREE.Vector2(1, 1), roughness: 1 }),
    car1: std({ color: 0x15171a, metalness: 0.7, roughness: 0.18 }),
    car2: std({ color: 0xe9e9e5, metalness: 0.5, roughness: 0.22 }),
    rubber: std({ color: 0x151515, roughness: 0.9 }),
    brick: std({ color: 0x9a5c45, roughness: 0.95 }),
    garageDoor: std({ color: 0x3a3835, metalness: 0.35, roughness: 0.45 }),
    lamp: std({ color: 0xfff4e2, emissive: 0xffd49a, emissiveIntensity: 0.5 }),
    fire: std({ color: 0x110804, emissive: 0xff7a2e, emissiveIntensity: 2.5 }),
    art0: std({ map: T.art[0], roughness: 0.9 }), art1: std({ map: T.art[1], roughness: 0.9 }),
    art2: std({ map: T.art[2], roughness: 0.9 }), art3: std({ map: T.art[3], roughness: 0.9 }),
    glow: new THREE.MeshBasicMaterial({ color: 0xffc98a, transparent: true, opacity: 0, depthWrite: false, side: THREE.DoubleSide, fog: false }),
    wash: new THREE.MeshBasicMaterial({ color: 0xffc58a, alphaMap: gradTex, transparent: true, opacity: 0, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide }),
    boucle: std({ color: 0xece4d6, normalMap: T.weave.normalMap, normalScale: new THREE.Vector2(1.1, 1.1), roughness: 1 }),
    duvet: std({ color: 0xf6f2eb, normalMap: T.weave.normalMap, normalScale: new THREE.Vector2(0.35, 0.35), roughness: 0.95 }),
    throw: std({ side: THREE.DoubleSide, color: 0xb49573, normalMap: T.weave.normalMap, normalScale: new THREE.Vector2(0.9, 0.9), roughness: 1 }),
    walnutD: std({ ...T.walnut, color: 0xe7dcd1, roughness: 0.44, envMapIntensity: 0.65 }),
    ceramic2: std({ color: 0xe6ddcf, roughness: 0.22 }),
    shade: std({ color: 0xf3ead9, emissive: 0xffd7a0, emissiveIntensity: 0.25, roughness: 0.9, side: THREE.DoubleSide }),
    brassD: std({ color: 0xa8824e, metalness: 1, roughness: 0.3 }),
    opal: std({ color: 0xfffaf0, emissive: 0xffe2b8, emissiveIntensity: 0.6, roughness: 0.3 }),
    felt: std({ color: 0x1d4b3b, normalMap: T.weave.normalMap, normalScale: new THREE.Vector2(0.4, 0.4), roughness: 1 }),
    ballR: std({ color: 0x9f1d17, roughness: 0.08 }), ballY: std({ color: 0xdcae1e, roughness: 0.08 }), ballB: std({ color: 0x1d3787, roughness: 0.08 }),
    cove: std({ color: 0xfff1da, emissive: 0xffd29a, emissiveIntensity: 1.2 }),
    coveGlow: new THREE.MeshBasicMaterial({ color: 0xffc98e, alphaMap: T.coveGlow, transparent: true, opacity: 0.3, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide, fog: false }),
    downlight: std({ color: 0xffffff, emissive: 0xfff0d8, emissiveIntensity: 1.5 }),
    sheer: std({ color: 0xf7f2e9, roughness: 1, transparent: true, opacity: 0.27, side: THREE.DoubleSide, depthWrite: false }),
    drape: std({ color: 0x9a836c, normalMap: T.weave.normalMap, normalScale: new THREE.Vector2(0.5, 0.5), roughness: 1, side: THREE.DoubleSide }),
    pot2: std({ color: 0xd9ccb9, roughness: 0.8, normalMap: T.stucco.normalMap, normalScale: new THREE.Vector2(0.8, 0.8) }),
    rugA: std({ map: T.rugA, roughness: 1, normalMap: T.weave.normalMap, normalScale: new THREE.Vector2(0.5, 0.5) }),
    rugB: std({ map: T.rugB, roughness: 1, normalMap: T.weave.normalMap, normalScale: new THREE.Vector2(0.5, 0.5) }),
    rugC: std({ map: T.rugC, roughness: 1, normalMap: T.weave.normalMap, normalScale: new THREE.Vector2(0.5, 0.5) }),
    sage: std({ ...n(T.hedge,1.3),color:0xc9d8b8, roughness:1, envMapIntensity:.65 }),
    boxwood: std({ ...n(T.hedge,1.0),color:0xffe3af, roughness:.92, envMapIntensity:.52 }),
    hedge: std({ ...n(T.hedge, 1.3), roughness: 0.85, envMapIntensity: 0.6 }),
    cypress: std({ ...n(T.hedge, 1.5), color: 0xa3ab92, roughness: 0.92, envMapIntensity: 0.55 }),
    poolB: std({ color: 0x2b4246, roughness: 0.6 }),
    foam: std({ color: 0xffffff, roughness: 0.2, transparent: true, opacity: 0.55, emissive: 0xffffff, emissiveIntensity: 0.15, depthWrite: false }),
    gravel: std({ ...T.ground, color: 0xc9bfae, roughness: 1 }),
    pick: new THREE.MeshBasicMaterial({ visible: false }),
  });
}
const NO_SHADOW = new Set(['diamond', 'asphalt', 'poolLight','gardenLamp','uplight','contact','glass', 'glassIn', 'glow', 'wash', 'water', 'lamp', 'lawn', 'ground', 'paving', 'sheer', 'cove', 'coveGlow', 'downlight', 'opal', 'foam', 'poolB', 'gravel', 'rugA', 'rugB', 'rugC']);

buildTextures(); buildMaterials();
// Стекло по Френелю: прозрачное, когда смотришь прямо, и зеркальное под скользящим углом
M.glass.onBeforeCompile = sh => {
  Object.assign(sh.uniforms, ATM);
  sh.fragmentShader = sh.fragmentShader.replace('#include <opaque_fragment>',
    'diffuseColor.a = mix(diffuseColor.a, .96, pow(1. - clamp(abs(dot(normalize(vViewPosition), normal)), 0., 1.), 4.));\n#include <opaque_fragment>');
};
M.glass.customProgramCacheKey = () => 'glass-fresnel';

// ---------- Группы сцены ----------
const root = new THREE.Group(); root.name = 'Участок'; root.position.set(-OX * SC, 0, -OZ * SC); root.scale.setScalar(SC); scene.add(root);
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
const BOX_UV = new Set(['ground','garageDoor', 'floorStone', 'ledger', 'diamond', 'granite', 'graniteD', 'asphalt', 'bloom', 'membrane', 'stucco', 'trim', 'plinth', 'marble', 'stoneW', 'wallIn', 'walnut', 'walnutD', 'oak', 'hedge', 'sage', 'boxwood', 'cypress']);
function boxUV(g, mat) {
  const p = g.attributes.position, n = g.attributes.normal, uv = g.attributes.uv;
  for (let i = 0; i < p.count; i++) {
    const ax = Math.abs(n.getX(i)), ay = Math.abs(n.getY(i)), az = Math.abs(n.getZ(i)), x = p.getX(i), y = p.getY(i), z = p.getZ(i);
    // Сдвиг зависит от плоскости стены. Соседние участки сохраняют один рисунок.
    if ((mat === 'wallIn' || mat === 'stoneW') && ay < 0.5) {
      const onX = ax >= az, offset = (onX ? x : z) * 1.361;
      uv.setXY(i, (onX ? z : -x) + offset, y + offset * .53); continue;
    }
    if ((mat === 'walnutD' || mat === 'garageDoor') && ay < 0.5) {
      uv.setXY(i, .72*y, ax >= az ? z : x); continue;
    }
    if (ay >= ax && ay >= az) uv.setXY(i, x, -z); else if (ax >= az) uv.setXY(i, z * Math.sign(n.getX(i) || 1), y); else uv.setXY(i, -x * Math.sign(n.getZ(i) || 1), y);
  }
}
function flush() {
  for (const b of buckets.values()) {
    const geo = mergeGeometries(b.geos); if (BOX_UV.has(b.mat)) boxUV(geo, b.mat);
    const m = new THREE.Mesh(geo, M[b.mat]);
    m.name = `${b.group.name} · ${b.mat}`;
    m.castShadow = !NO_SHADOW.has(b.mat); m.receiveShadow = !['glass', 'glow', 'wash', 'coveGlow', 'sheer','ground','poolLight','gardenLamp','uplight','contact'].includes(b.mat);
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
  const v = pts.map(([x, z]) => new THREE.Vector2(x, -z)), cw = THREE.ShapeUtils.isClockWise(v), sh = new THREE.Shape(v);
  // Отверстие должно идти в обратную сторону от контура, иначе его стенки вывернуты и не видны
  for (const h of holes) { const hv = h.map(([x, z]) => new THREE.Vector2(x, -z)); if (THREE.ShapeUtils.isClockWise(hv) === cw) hv.reverse(); sh.holes.push(new THREE.Path(hv)); }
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
function splitBy(g, test) {
  const p = g.attributes.position, n = g.attributes.normal, uv = g.attributes.uv, A = [], B = [];
  for (let i = 0; i < p.count; i += 3) (test(n.getX(i), n.getY(i), n.getZ(i)) ? A : B).push(i);
  const make = list => {
    if (!list.length) return null;
    const q = new THREE.BufferGeometry(), P_ = new Float32Array(list.length * 9), N_ = new Float32Array(list.length * 9), U_ = new Float32Array(list.length * 6);
    list.forEach((i, k) => { for (let j = 0; j < 3; j++) { P_.set([p.getX(i + j), p.getY(i + j), p.getZ(i + j)], k * 9 + j * 3); N_.set([n.getX(i + j), n.getY(i + j), n.getZ(i + j)], k * 9 + j * 3); U_.set([uv.getX(i + j), uv.getY(i + j)], k * 6 + j * 2); } });
    q.setAttribute('position', new THREE.BufferAttribute(P_, 3)); q.setAttribute('normal', new THREE.BufferAttribute(N_, 3)); q.setAttribute('uv', new THREE.BufferAttribute(U_, 2));
    return q;
  };
  return [make(A), make(B)];
}
function facade(def) {
  const { t = 0.45, bands, mat = 'stucco', glass = true } = def, inner = def.inner ?? (mat === 'stucco' ? 'wallIn' : mat);
  const W = wallFrame(def.a, def.b, def.inside, def.openings);
  for (const [y0, y1, group, capMat = 'cap'] of bands) {
    for (const poly of piecesFor(W.L, W.openings, y0, y1)) {
      const g0 = prep(new THREE.ExtrudeGeometry(new THREE.Shape(poly.map(p => new THREE.Vector2(p[0], p[1]))), { depth: t, bevelEnabled: false, curveSegments: 1 }));
      const [inn, out] = inner === mat ? [null, g0] : splitBy(g0, (x, y, z) => z > 0.5);
      for (const [gg, mm] of [[out, mat], [inn, inner]]) {
        if (!gg) continue; gg.applyMatrix4(W.m);
        const [side, top] = splitCap(gg, y1);
        add(group, mm, side); if (top) add(group, capMat, top);
      }
    }
    if (glass) for (const o of W.openings) openingParts(o, y0, y1, group, W.m, t);
  }
  if (glass) for (const o of W.openings) if (!o.kind || o.kind === 'win') glowPlane(o, W.m, t);
  return W;
}
// Облицовка рваным камнем по наружной грани a→b с вырезами под проёмы (с запасом под наличник).
// Делится по поясам этажей, чтобы прятаться вместе с этажом в разрезе.
function clad(a, b, inside, y0, y1, ops = [], bands = MAIN_BANDS, d = 0.035) {
  const grow = o => o.sur || o.frameW ? { ...o, s0: o.s0 - (o.frameW || .14), s1: o.s1 + (o.frameW || .14), yt: o.yt + (o.frameW || .14) } : o;
  const W = wallFrame(a, b, inside, ops.map(grow));
  for (const [b0, b1, group] of bands) {
    const lo = Math.max(y0, b0), hi = Math.min(y1, b1); if (hi - lo < 0.01) continue;
    for (const poly of piecesFor(W.L, W.openings, lo, hi)) {
      const g = prep(new THREE.ExtrudeGeometry(new THREE.Shape(poly.map(p => new THREE.Vector2(p[0], p[1]))), { depth: d, bevelEnabled: false, curveSegments: 1 }));
      g.translate(0, 0, -d); g.applyMatrix4(W.m); add(group, 'ledger', g);
    }
  }
}
// Пилястра на наружной грани: ствол, база и капитель; s — середина вдоль a→b
function pilaster(a, b, inside, s, w, y0, y1, d = 0.11, bands = MAIN_BANDS) {
  const W = wallFrame(a, b, inside), u = W.a === a ? s : W.L - s;
  const at = grp => new Asm(grp, W.m.clone()).at(u, 0, -d / 2);
  const band = y => bands.find(([b0, b1]) => y >= b0 && y < b1)[2];
  for (const [b0, b1, grp] of bands) { const lo = Math.max(y0, b0), hi = Math.min(y1, b1); if (hi > lo) at(grp).box('stucco', w, hi - lo, d, 0, lo); }
  const k0 = at(band(y0)), k1 = at(band(y1 - .01));
  k0.box('trim', w + .14, .16, d + .08, 0, y0); k0.box('trim', w + .08, .07, d + .05, 0, y0 + .16);
  k1.box('trim', w + .1, .1, d + .06, 0, y1 - .26); k1.box('trim', w + .18, .16, d + .1, 0, y1 - .16);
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
    if (o.privacy) {
      const fl=o.yb-.68;
      const dress=new Asm(group,m);
      for(const sign of [-1,1]) {
        const d=curtainG(.32,3.49,3,.04);
        d.translate(c+sign*(r+.09),fl+.01,t+.135); dress.put('drape',d);
      }
      const veil=curtainG(w,3.47,6,.02);
      veil.translate(c,fl+.015,t+.08); dress.put('sheer',veil);
    }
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
    const nv = Math.max(2, Math.round(w / 0.72));
    for (let k = 1; k < nv; k++) B('frame', 0.02, top - lo, 0.075, o.s0 + k * w / nv, lo, t * 0.4);
    for (let k = 0; k < nv; k++) { const g = new THREE.PlaneGeometry(w / nv - 0.16, 0.26); g.rotateY(PI); g.translate(o.s0 + (k + 0.5) * w / nv, top - 0.38, t * 0.4 - 0.032); parts.push(['tv', g]); }
  } else if (kind === 'door') {
    const top = Math.min(o.yt, y1);
    B('bronze', w, top - lo, 0.06, c, lo, t * 0.5);
    for (let u = o.s0 + .15; u < o.s1 - .1; u += .15) for (const z of [t * .5 - .035, t * .5 + .035]) B('frame', .012, top - lo - .1, .01, u, lo + .05, z);
    for (const z of [t * .5 - .05, t * .5 + .05]) B('brassD', .03, .55, .03, c + .12, lo + .85, z);
  } else if (kind === 'grille' || kind === 'gate') {
    const top = Math.min(o.yt, y1);
    if (kind === 'gate') B('frame', w, top - lo, 0.05, c, lo, t * 0.5);
    for (let u = o.s0 + 0.09; u < o.s1; u += 0.13) B('frame', 0.025, top - lo, 0.03, u, lo, t * 0.5 - 0.04);
    B('frame', w, 0.05, 0.06, c, lo + (top - lo) * 0.5, t * 0.5 - 0.04);
  }
  if (o.sur) {
    const sw = 0.136, sd = 0.084;
    if(archHere) {
      for (const x of [o.s0-sw/2,o.s1+sw/2]) {
        B('trim',sw+.069,.086,sd+.076,x,ys-.094,-sd*.6);
        B('trim',sw+.027,.042,sd+.033,x,ys-.136,-sd*.55);
      }
      const rim=new THREE.TorusGeometry(r+sw-.017,.022,6,36,PI);
      rim.translate(c,ys,-.058); parts.push(['trim',rim]);
    }
    B('trim', sw, hi - lo, sd, o.s0 - sw / 2, lo, -sd / 2); B('trim', sw, hi - lo, sd, o.s1 + sw / 2, lo, -sd / 2);
    if (archHere) { const g = new THREE.TorusGeometry(r + sw / 2, sw / 2, 8, 30, PI); g.translate(c, ys, 0); parts.push(['trim', g]); }
    else if (!arch && o.yt >= y0 && o.yt < y1) B('trim', w + 2 * sw, sw, sd, c, o.yt, -sd / 2);
  }
  for (const [mat, g] of parts) { const q = prep(g); q.applyMatrix4(m); add(group, mat, q); }
  // шторы: тюль и портьеры от пола до потолка в жилых комнатах
  if (o.cur && kind === 'win') {
    const fl = y0 === 0 ? FL1 : y0 === FL2 ? FL2 : null, ce = y1 === FL2 ? C1 : y1 === C2 ? C2 : y1 === WING ? WING - 0.12 : null;
    if (fl != null && ce != null && Math.min(o.yt, ce) - Math.max(o.yb, fl) > 1.2) curtains(o, m, t, fl, ce - 0.2, group);
  }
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
const CORNICE = [[8.70,8.79,.1],[8.79,8.86,.16],[8.86,9.52,.083,'stucco'],[9.52,9.68,.22],[9.68,9.76,.29],[9.76,9.9,.38],[9.9,10.05,.51],[10.05,EAVE,.56,'frame']];
const WING_CORNICE = [[WING - 0.3, WING, 0.12], [WING, WING + 0.2, 0.3], [WING+.2,WING+.27,.45],[WING+.27,WING+.35,.46,"frame"]];

// Вальмовая кровля по прямоугольнику
function hipRoof(x0, z0, x1, z1, yb, rise, group, mat = 'roof', soffit = true) {
  const W = x1 - x0, D = z1 - z0, top = yb + rise;
  const A = [x0, yb, z0], B = [x1, yb, z0], C = [x1, yb, z1], Dd = [x0, yb, z1];
  let tris;
  if (W >= D) { const h = D / 2, r1 = [x0 + h, top, (z0 + z1) / 2], r2 = [x1 - h, top, (z0 + z1) / 2]; tris = [[A, B, r2], [A, r2, r1], [B, C, r2], [C, Dd, r1], [C, r1, r2], [Dd, A, r1]]; }
  else { const h = W / 2, r1 = [(x0 + x1) / 2, top, z0 + h], r2 = [(x0 + x1) / 2, top, z1 - h]; tris = [[A, B, r1], [B, C, r2], [B, r2, r1], [C, Dd, r2], [Dd, A, r1], [Dd, r1, r2]]; }
  if(mat==='roof' || mat==='zinc'){
    // Накрывные элементы идут по коньку и четырём диагональным рёбрам.
    const ribMat = mat === 'zinc' ? 'zincRib' : 'ridge';
    const rib=new Asm(group), r1=tris[0][2], r2=W>=D?tris[0][2]:tris[1][2];
    const left=W>=D?tris[1][2]:r1;
    // У стены дома конец накрывной планки отступает на свой радиус.
    const raised=p=>[(group===G.wingRoof && p[0]===16.4) ? 16.345 : p[0],p[1]+.015,p[2]];
    const ends = W>=D ? [left,r2,r2,left] : [r1,r1,r2,r2];
    const rr = mat === 'zinc' ? .045 : .065;
    [A,B,C,Dd].forEach((p,i)=>rib.seg(ribMat,raised(p),raised(ends[i]),rr,rr,8));
    rib.seg(ribMat,raised(left),raised(r2),rr*1.25,rr*1.25,8);
    if (mat === 'zinc') for (const p of [left, r2]) finial(group, p[0], p[1] + .03, p[2], .8);
  }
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
// Мансарда: нижний скат с выкружкой у карниза по контуру плана.
// poly — контур по свесу карниза, skip — индексы рёбер, примыкающих к стене (без ската).
// Возвращает верхний контур, на который ложится цинковая вальма или плоская кровля.
function mansard(poly, yb, h, inset, group, { mat = 'scale', skip = [], rings = 7, finials = true, curb = 'zincRib' } = {}) {
  const n = poly.length, sk = new Set(skip);
  let area = 0; for (let i = 0; i < n; i++) { const [x0, z0] = poly[i], [x1, z1] = poly[(i + 1) % n]; area += x0 * z1 - x1 * z0; }
  const sgn = area > 0 ? 1 : -1;
  const E = poly.map((p, i) => { const q = poly[(i + 1) % n], L = Math.hypot(q[0] - p[0], q[1] - p[1]), dx = (q[0] - p[0]) / L, dz = (q[1] - p[1]) / L; return { p, dx, dz, L, nx: -dz * sgn, nz: dx * sgn }; });
  const f = t => 1.6 * t - 0.6 * t * t;           // выкружка: полого у карниза, круто вверху
  const T_ = Array.from({ length: rings }, (_, k) => { const u = k / (rings - 1); return u * u * 0.35 + u * 0.65; });
  const ring = T_.map(t => E.map((e, i) => {
    const a = E[(i - 1 + n) % n], b = e, da = sk.has((i - 1 + n) % n) ? 0 : inset * f(t), db = sk.has(i) ? 0 : inset * f(t);
    const ca = a.nx * a.p[0] + a.nz * a.p[1] + da, cb = b.nx * b.p[0] + b.nz * b.p[1] + db, det = a.nx * b.nz - a.nz * b.nx;
    if (Math.abs(det) < 1e-6) return [b.p[0] + b.nx * db, b.p[1] + b.nz * db];
    return [(ca * b.nz - a.nz * cb) / det, (a.nx * cb - ca * b.nx) / det];
  }));
  const Y = T_.map(t => yb + h * t), pos = [], nor = [], uv = [];
  const slope = [0]; for (let k = 1; k < rings; k++) slope.push(slope[k - 1] + Math.hypot(inset * (f(T_[k]) - f(T_[k - 1])), Y[k] - Y[k - 1]));
  for (let i = 0; i < n; i++) {
    if (sk.has(i)) continue;
    const e = E[i], j = (i + 1) % n;
    const N = k => { const a = Math.max(0, k - 1), b = Math.min(rings - 1, k + 1), dI = inset * (f(T_[b]) - f(T_[a])), dY = Y[b] - Y[a], l = Math.hypot(dI, dY); return [-e.nx * dY / l, dI / l, -e.nz * dY / l]; };
    const U = q => (q[0] - e.p[0]) * e.dx + (q[1] - e.p[1]) * e.dz;
    for (let k = 0; k < rings - 1; k++) {
      const A = [ring[k][i], k], B = [ring[k][j], k], C = [ring[k + 1][j], k + 1], D = [ring[k + 1][i], k + 1];
      const tri = sgn > 0 ? [[A, C, B], [A, D, C]] : [[A, B, C], [A, C, D]];
      for (const t of tri) for (const [q, kk] of t) { pos.push(q[0], Y[kk], q[1]); nor.push(...N(kk)); uv.push(U(q), slope[kk]); }
    }
  }
  // треугольники повёрнуты наружу: сверяем обход с нормалью ската
  if (pos.length) {
    const v = i => new THREE.Vector3(pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2]);
    const c = new THREE.Vector3().subVectors(v(1), v(0)).cross(new THREE.Vector3().subVectors(v(2), v(0)));
    if (c.x * nor[0] + c.y * nor[1] + c.z * nor[2] < 0) for (let t = 0; t < pos.length / 9; t++) {
      for (const [arr, w] of [[pos, 3], [nor, 3], [uv, 2]]) for (let q = 0; q < w; q++) { const i1 = (t * 3 + 1) * w + q, i2 = (t * 3 + 2) * w + q; [arr[i1], arr[i2]] = [arr[i2], arr[i1]]; }
    }
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(nor, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  add(group, mat, g);
  const a = new Asm(group), top = ring[rings - 1], yt = Y[rings - 1];
  for (let i = 0; i < n; i++) {
    const pi = (i - 1 + n) % n;
    if (!sk.has(i)) a.seg(curb, [top[i][0], yt + .02, top[i][1]], [top[(i + 1) % n][0], yt + .02, top[(i + 1) % n][1]], .045, .045, 6);
    if (sk.has(i) || sk.has(pi)) continue;
    // накрывной элемент по ребру мансарды
    for (let k = 0; k < rings - 1; k++) a.seg('zincRib', [ring[k][i][0], Y[k] + .02, ring[k][i][1]], [ring[k + 1][i][0], Y[k + 1] + .02, ring[k + 1][i][1]], .035, .035, 6);
    const convex = (E[pi].dx * E[i].dz - E[pi].dz * E[i].dx) * sgn > 0;
    if (finials && convex) finial(group, top[i][0], yt + .03, top[i][1], 1);
  }
  return { top, yt };
}
// Шар на постаменте по углам мансарды и на концах коньков
function finial(group, x, y, z, k = 1) {
  const a = new Asm(group).at(x, y, z);
  a.box('trim', .26 * k, .2 * k, .26 * k); a.box('trim', .32 * k, .05 * k, .32 * k, 0, .2 * k);
  a.cyl('trim', .06 * k, .09 * k, .1 * k, 0, .25 * k, 0, 12); a.ball('trim', .14 * k, 0, .49 * k, 0, 2);
}
function flipDown(g) { const p = g.attributes.position; for (let i = 0; i < p.count; i += 3) { const x = p.getX(i + 1), y = p.getY(i + 1), z = p.getZ(i + 1); p.setXYZ(i + 1, p.getX(i + 2), p.getY(i + 2), p.getZ(i + 2)); p.setXYZ(i + 2, x, y, z); } g.computeVertexNormals(); }

// Внутренние стены: [x1,z1,x2,z2, толщина]; верхний срез — тёмный, как в архитектурном разрезе
function walls(group, list, y0, h, mat = 'wallIn', capMat = 'cap') {
  for (const [x1, z1, x2, z2, t = 0.2] of list) {
    const L = Math.hypot(x2 - x1, z2 - z1), g = prep(boxG(L + t, h, t, 0, 0, 0));
    g.rotateY(-Math.atan2(z2 - z1, x2 - x1)); g.translate((x1 + x2) / 2, y0, (z1 + z2) / 2);
    const [side, top] = splitCap(g, y0 + h); add(group, mat, side); if (top) add(group, capMat, top);
    if (h > 2) { const k = prep(boxG(L + t, 0.09, t + 0.024, 0, 0, 0)); k.rotateY(-Math.atan2(z2 - z1, x2 - x1)); k.translate((x1 + x2) / 2, y0, (z1 + z2) / 2); add(group, 'trim', k); }
  }
}

// ---------- Мебель: всё из простых форм, лицом к +z ----------
const RB = {};
function rboxG(w, h, d, r) { const k = [w, h, d, r].map(v => v.toFixed(3)).join(); if (!RB[k]) { RB[k] = new RoundedBoxGeometry(w, h, d, lite ? 1 : 2, Math.max(0.002, Math.min(r, w / 2 - 0.002, h / 2 - 0.002, d / 2 - 0.002))); } return RB[k].clone(); }
class Asm {
  constructor(group, m = new THREE.Matrix4(), real = false) { this.group = group; this.m = m; this.real = real; }
  at(x, y, z, ry = 0, rx = 0, rz = 0) {
    const k = new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(rx, ry, rz, 'YXZ')).setPosition(x, y, z);
    if (this.real) k.multiply(new THREE.Matrix4().makeScale(1 / SC, 1 / SC, 1 / SC));
    return new Asm(this.group, this.m.clone().multiply(k));
  }
  seg(mat, a, b, r0, r1, n = 7) { const d = new THREE.Vector3(...b).sub(new THREE.Vector3(...a)), L = d.length(); const g = new THREE.CylinderGeometry(r1, r0, L, n, 1, true); g.translate(0, L / 2, 0); g.applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), d.normalize())); g.translate(...a); this.put(mat, g); }
  leaf(mat, x, y, z, yaw, pitch, roll, w, h) { const g = new THREE.PlaneGeometry(w, h); g.translate(0, h / 2, 0); g.rotateX(pitch); g.rotateZ(roll); g.rotateY(yaw); g.translate(x, y, z); this.put(mat, g); }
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
    const pm = mat === 'fabric' ? 'fabric2' : 'linen';
    F.pillow(a.at(-len / 2 + 0.5, 0.56, -dep / 2 + 0.47, 0.25, -0.3, 0.1), 0.46, pm); F.pillow(a.at(len / 2 - 0.5, 0.56, -dep / 2 + 0.47, -0.25, -0.3, -0.1), 0.46, pm);
    F.pillow(a.at(-len / 2 + 0.82, 0.55, -dep / 2 + 0.5, 0.1, -0.28, 0.05), 0.4, 'velvet');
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
  plant(a, s = 1) {
    a.cyl('pot', 0.25 * s, 0.19 * s, 0.48 * s, 0, 0, 0, 28); a.cyl('pot', 0.265 * s, 0.265 * s, 0.035 * s, 0, 0.46 * s, 0, 28); a.cyl('soil', 0.235 * s, 0.235 * s, 0.01, 0, 0.455 * s, 0, 24);
    for (let k = 0; k < 4; k++) {
      const ang = k / 4 * PI * 2 + R(0, 1.2), lean = R(0.06, 0.24) * s, top = R(0.95, 1.55) * s, tx = Math.cos(ang) * lean, tz = Math.sin(ang) * lean;
      a.seg('trunk', [0, 0.46 * s, 0], [tx, top, tz], 0.014 * s, 0.009 * s, 5);
      for (let j = 0; j < 12; j++) { const t = R(0.3, 1), yaw = R(0, PI * 2); a.leaf('leaf', tx * t, 0.46 * s + (top - 0.46 * s) * t, tz * t, yaw, R(0.35, 1.15), R(-0.3, 0.3), 0.2 * s * R(0.8, 1.2), 0.3 * s * R(0.8, 1.25)); }
    }
  },
  olive(a, s = 1, pot = true) {
    let base = 0;
    if (pot) { a.cyl('pot', 0.42 * s, 0.33 * s, 0.62 * s, 0, 0, 0, 28); a.cyl('soil', 0.39 * s, 0.39 * s, 0.01, 0, 0.6 * s, 0, 24); base = 0.6 * s; }
    const p1 = [R(-0.1, 0.1) * s, base + 0.9 * s, R(-0.1, 0.1) * s], p2 = [p1[0] + R(-0.15, 0.15) * s, base + 1.55 * s, p1[2] + R(-0.15, 0.15) * s];
    a.seg('trunk', [0, base, 0], p1, 0.085 * s, 0.065 * s, 9); a.seg('trunk', p1, p2, 0.065 * s, 0.045 * s, 9);
    for (let c = 0; c < 6; c++) {
      const ang = c / 6 * PI * 2 + R(0, 0.8), rr = R(0.3, 0.62) * s, cc = [p2[0] + Math.cos(ang) * rr, p2[1] + R(0.2, 0.75) * s, p2[2] + Math.sin(ang) * rr];
      a.seg('trunk', c % 2 ? p1 : p2, cc, 0.035 * s, 0.015 * s, 6);
      for (let j = 0; j < 210; j++) {
        const u = R(0, PI * 2), v = Math.acos(R(-1, 1)), r = Math.cbrt(rnd()) * 0.5 * s;
        a.leaf('olive', cc[0] + Math.sin(v) * Math.cos(u) * r, cc[1] + Math.cos(v) * r * 0.75, cc[2] + Math.sin(v) * Math.sin(u) * r, R(0, PI * 2), R(0.2, 2.4), R(-0.6, 0.6), 0.045 * s, 0.13 * s);
      }
    }
  },
  art(a, w, h, k) { a.box('black', w + 0.05, h + 0.05, 0.03); const g = new THREE.PlaneGeometry(w, h); g.translate(0, h / 2 + 0.025, 0.032); a.put('art' + k, g); },
  pillow(a, w = 0.48, mat = 'fabric2') { a.rbox(mat, w, w, 0.15, 0, 0, 0, 0.07); },
  rug(a, w, d, mat = 'rug') { a.box(mat, w, 0.012, d); },
  desk(a, w = 1.8, d = 0.75) { a.box('walnut', w, 0.05, d, 0, 0.7, 0); a.box('walnut', 0.06, 0.7, d - 0.1, -w / 2 + 0.05, 0, 0); a.box('walnut', 0.06, 0.7, d - 0.1, w / 2 - 0.05, 0, 0); a.cyl('brass', 0.01, 0.01, 0.4, w / 2 - 0.25, 0.75, -0.15, 6); a.cyl('lamp', 0.1, 0.12, 0.14, w / 2 - 0.25, 1.12, -0.15); },
  shelves(a, len, h = 2.5, d = 0.35) {
    a.box('walnut', len, h, 0.04, 0, 0, -d / 2 + 0.02);
    for (let y = 0; y <= h; y += h / 5) a.box('walnut', len, 0.03, d, 0, y, 0);
    for (let y = 0; y < h - 0.2; y += h / 5) for (let x = -len / 2 + 0.06; x < len / 2 - 0.1;) { const bw = R(0.03, 0.06), bh = R(0.22, 0.34); if (rnd() > 0.2) a.box(rnd() > 0.5 ? 'fabric2' : (rnd() > 0.5 ? 'velvet' : 'linen'), bw, bh, d * 0.75, x, y + 0.03, 0); x += bw + 0.005; }
  },
  pendant(a, len, y, top) {
    a.box('black', len, 0.07, 0.1, 0, y + 0.02, 0); a.box('lamp', len - 0.04, 0.02, 0.07, 0, y, 0);
    for (const x of [-len / 2 + 0.15, len / 2 - 0.15]) { a.box('black', 0.008, top - y - 0.09, 0.008, x, y + 0.09, 0); a.box('black', 0.12, 0.02, 0.12, x, top - 0.02, 0); }
  },
  chandelier(a, r, y, n = 18) { const g = new THREE.TorusGeometry(r, 0.025, 6, 48); g.rotateX(PI / 2); g.translate(0, y, 0); a.put('brass', g); for (let i = 0; i < n; i++) { const t = i / n * PI * 2; a.ball('lamp', 0.07, Math.cos(t) * r, y - 0.08, Math.sin(t) * r, 1); } a.box('brass', 0.015, 1.4, 0.015, 0, y, 0); },
  bench(a, len) { a.rbox('fabric2', len, 0.45, 0.45, 0, 0, 0, 0.04); },
  washer(a) { a.box('ceramic', 0.6, 0.85, 0.6); const g = new THREE.CylinderGeometry(0.2, 0.2, 0.03, 24); g.rotateX(PI / 2); g.translate(0, 0.5, 0.31); a.put('tv', g); },
  kazan(a) { a.cyl('plinth', 0.5, 0.54, 0.72, 0, 0, 0, 28); a.cyl('stoneW', 0.53, 0.53, 0.04, 0, 0.72, 0, 28); const g = new THREE.SphereGeometry(0.4, 20, 10, 0, PI * 2, PI / 2, PI / 2); g.translate(0, 0.78, 0); a.put('black', g); a.cyl('black', 0.42, 0.42, 0.04, 0, 0.74, 0, 24); },
  fireWall(a) { a.box('stoneW', 0.5, 3.0, 2.4); a.box('fire', 0.03, 0.35, 1.3, -0.26, 0.55, 0); a.box('black', 0.04, 0.6, 1.5, -0.26, 0.4, 0); a.box('tv', 0.04, 0.9, 1.6, 0.27, 1.45, 0); },
};

// ======================= НАСТОЯЩИЕ 3D-МОДЕЛИ =======================
// Мебель, люстры, растения и декор — сканы и модели Poly Haven (CC0) и Wayfair / Khronos (CC BY 4.0).
// Модели грузятся один раз и расставляются инстансами: десятки стульев — один вызов отрисовки.
const gltfLoader = new GLTFLoader().setMeshoptDecoder(MeshoptDecoder);
const PLACED = [];
// x, y, z — координаты плана; s — масштаб к натуральной величине; tint — цвет обивки; variant — вариант ткани
function put3d(group, name, x, y, z, ry = 0, o = {}) {
  if (lite && /^(ceramic_vase|brass_candle|tea_set|book_|horse_|potted_plant_04|wine_bottles|marble_bust)/.test(name)) return;
  const sv = new THREE.Vector3().setScalar((o.s ?? 1) / SC);
  if (o.sy) sv.y *= o.sy;
  const m = new THREE.Matrix4().compose(new THREE.Vector3(x, y, z), new THREE.Quaternion().setFromEuler(new THREE.Euler(o.rx ?? 0, ry, 0, 'YXZ')), sv);
  PLACED.push({ group, name, m, o });
}
// На опубликованной странице модели лежат как ассеты: models.json даёт их адреса; локально — папка models/
const MODEL_URLS = fetch('models.json').then(r => r.ok ? r.json() : {}).catch(() => ({}));
const LITE_MODELS = new Set(["ArmChair_01", "Chandelier_01", "Chandelier_02", "Chandelier_03", "SheenChair", "SpecularSilkPouf", "black-luxury-car", "champagne-luxury-sedan", "island_tree_02", "potted_plant_01", "potted_plant_02", "street_lamp_02"]);
async function loadModel(name, variant) {
  const path = (lite && LITE_MODELS.has(name) ? 'lite/' : '') + name;
  const url = (await MODEL_URLS)[path];
  const local = () => gltfLoader.loadAsync('models/' + path + '.glb');
  const g = await (url ? gltfLoader.loadAsync(url).catch(local) : local())
    .catch(e => path === name ? Promise.reject(e) : gltfLoader.loadAsync('models/' + name + '.glb'));
  g.scene.updateMatrixWorld(true);
  const vext = g.parser.json.extensions?.KHR_materials_variants;
  const vi = variant && vext ? vext.variants.findIndex(v => v.name === variant) : -1;
  const meshes = []; g.scene.traverse(o => { if (o.isMesh) meshes.push(o); });
  const parts = [];
  for (const o of meshes) {
    let mat = o.material;
    if (vi >= 0) {
      const mp = o.userData.gltfExtensions?.KHR_materials_variants?.mappings?.find(q => q.variants.includes(vi));
      if (mp) mat = await g.parser.getDependency('material', mp.material);
    }
    o.geometry.morphAttributes = {}; // морфинг не нужен для инстансов
    parts.push({ geo: o.geometry, mat, m: o.matrixWorld.clone(), name: o.name + ' ' + (mat.name || '') });
  }
  return parts;
}
// Общий кэш исходных GLB и отдельные инстансы для каждого этажа.
const modelCache = new Map(), floorJobs = new Map();
function modelFloor(p) {
  if (p.group === G.site) return 0;
  if (p.name === 'Chandelier_01' || (p.group === G.L1 && p.m.elements[12] > 16.8 && p.m.elements[12] < 24 && p.m.elements[14] > 7.3 && p.m.elements[14] < 21.1)) return 3;
  if (p.group === G.L2) return 2;
  return 1;
}
let furnishingsReady=false;
function buildFurnishings() {
  if(furnishingsReady)return;
  furnishingsReady=true;
  buildFurniture();
  flush();
}
function ensureModels(floor, onProgress) {
  if(floor)buildFurnishings();
  if (!floorJobs.has(floor)) floorJobs.set(floor, buildModels(floor, onProgress));
  return floor === 1 || floor === 2 ? Promise.all([floorJobs.get(floor), ensureModels(3)]) : floorJobs.get(floor);
}
async function buildModels(floor, onProgress) {
  const keyOf = p => p.name + '|' + (p.o.variant || '') + '|' + (p.o.tint ?? '') + '|' + (p.o.tintRe || '');
  const byModel = new Map();
  for (const p of PLACED) { if (modelFloor(p) !== floor) continue; const k = keyOf(p); if (!byModel.has(k)) byModel.set(k, []); byModel.get(k).push(p); }
  const cache = modelCache;
  let done = 0;
  await Promise.all([...byModel.entries()].map(async ([k, list]) => {
    const { name, o } = list[0], ck = name + '|' + (o.variant || '');
    if (!cache.has(ck)) cache.set(ck, loadModel(name, o.variant));
    let parts;
    try { parts = await cache.get(ck); } catch (e) { console.warn('model', name, e); return; }
    const byGroup = new Map();
    for (const p of list) { if (!byGroup.has(p.group)) byGroup.set(p.group, []); byGroup.get(p.group).push(p); }
    for (const part of parts) {
      if (/label/i.test(part.name)) continue;
      let mat = part.mat;
      if (mat.transparent && /leaves|leaf/i.test(part.name)) { mat.transparent = false; mat.alphaTest = 0.45; mat.depthWrite = true; mat.side = THREE.DoubleSide; }
      if (o.tint != null && (!o.tintRe || new RegExp(o.tintRe, 'i').test(part.name))) { mat = mat.clone(); mat.color = new THREE.Color(o.tint); }
      if (o.emissive && new RegExp(o.emissive, 'i').test(part.name)) { mat = mat.clone(); mat.emissive = new THREE.Color(0xffd6a0); if (name === 'street_lamp_02') {
        mat.emissiveMap=null; mat.transparent=false; mat.opacity=1; mat.userData.e0=2.4;
      } else {
        if (!mat.emissiveMap && mat.map) mat.emissiveMap=mat.map;
        mat.userData.e0=1;
      }
      mat.emissiveIntensity = lampK*mat.userData.e0; LAMP_MATS.push(mat); }
      mat.envMapIntensity = o.env ?? 0.9;
      for (const [grp, pl] of byGroup) {
        const im = new THREE.InstancedMesh(part.geo, mat, pl.length);
        pl.forEach((p, i) => im.setMatrixAt(i, p.m.clone().multiply(part.m)));
        im.instanceMatrix.needsUpdate = true; im.computeBoundingSphere();
        im.castShadow = !o.noShadow && !/book|vase|candle|tea_set|wine|potted_plant_04|horse|bust|picture/.test(name); im.receiveShadow = true; im.name = name;
        im.userData.level = floor;
        if(lite && floor) {
          interiorInstances.push(im);
          im.visible=instanceVisible(floor);
        }
        grp.add(im); renderer.shadowMap.needsUpdate = true;
      }
    }
    done++; onProgress && onProgress(done / byModel.size);
  }));
}
const LAMP_MATS = []; let lampK = 0.6;

// ---------- Премиальная мебель, которую собираем сами (кровати, ванные, кухня, бильярд) ----------
function pillowG(w, h, t) {
  const g = new THREE.BoxGeometry(1, 1, 1, 10, 10, 2), p = g.attributes.position;
  for (let i = 0; i < p.count; i++) {
    const x = p.getX(i) * 2, y = p.getY(i) * 2, z = p.getZ(i), k = (1 - 0.75 * x ** 4) * (1 - 0.75 * y ** 4);
    p.setXYZ(i, x * w / 2 * (1 - 0.06 * (1 - y * y)), y * h / 2 * (1 - 0.06 * (1 - x * x)), z * t * k);
  }
  g.computeVertexNormals(); return g;
}
function lathe(pts, seg = 32) { return new THREE.LatheGeometry(pts.map(([r, y]) => new THREE.Vector2(r, y)), seg); }
const P2 = {
  // кровать с высоким изголовьем в каретной стяжке, одеяло, пледом и подушками
  bed(a, w = 2.0, l = 2.2, head = 'boucle') {
    lightPatch(a,'contact',0,.022,.1,w+1.08,l+.92,-PI/2);
    a.box('black', w - 0.1, 0.08, l - 0.2, 0, 0, 0.05);
    a.rbox(head, w + 0.1, 0.3, l + 0.04, 0, 0.08, 0.02, 0.04);
    const n = Math.round((w + 0.5) / 0.22), cw = (w + 0.5) / n;
    for (let i = 0; i < n; i++) a.rbox(head, cw - 0.012, 1.32, 0.14, -(w + 0.5) / 2 + cw * (i + 0.5), 0.08, -l / 2 - 0.05, 0.05);
    a.rbox('linen', w - 0.04, 0.24, l - 0.1, 0, 0.36, 0.02, 0.07);
    a.rbox('duvet', w + 0.06, 0.3, l * 0.72, 0, 0.32, l * 0.14 + 0.02, 0.06);
    // Мягкие складки и спуск шерстяного пледа по обеим сторонам.
    const cloth=new THREE.PlaneGeometry(1,1, lite?24:60, lite?10:24), cp=cloth.attributes.position;
    for(let i=0;i<cp.count;i++){
      const u=cp.getX(i)*2, v=cp.getY(i), drape=Math.max(0,Math.abs(u)-.74)/.26;
      const x=u*w*.71 - Math.sign(u)*drape*.33;
      const z=l*.32+v*.63+.04*Math.sin(5*u);
      cp.setXYZ(i,x,.656-Math.pow(drape,1.45)*.43+.012*Math.sin(44*v+u*5)+.011*Math.cos(23*u),-z+2*l*.32);
    }
    cloth.computeVertexNormals(); a.put('throw',cloth);
    for (const sx of [-w / 4, w / 4]) { const g = pillowG(w / 2 - 0.1, 0.62, 0.2); g.rotateX(-0.25); g.translate(sx, 0.95, -l / 2 + 0.2); a.put('linen', g); }
    for (const sx of [-w / 4, w / 4]) { const g = pillowG(w / 2 - 0.18, 0.48, 0.17); g.rotateX(-0.32); g.translate(sx, 0.88, -l / 2 + 0.38); a.put('linen', g); }
    for (const [sx, m] of [[-0.3, 'throw'], [0.3, 'throw'], [0, 'velvet']]) { const g = pillowG(0.42, 0.36, 0.14); g.rotateX(-0.4); g.translate(sx, 0.83, -l / 2 + 0.55 + (m === 'velvet' ? 0.04 : 0)); a.put(m, g); }
  },
  night(a, lampOn = true) {
    a.rbox('walnutD', 0.6, 0.5, 0.45, 0, 0.1, 0, 0.015); a.box('black', 0.5, 0.1, 0.38, 0, 0, -0.02);
    a.box('walnut', 0.56, 0.005, 0.01, 0, 0.35, 0.226); a.box('brass', 0.16, 0.015, 0.02, 0, 0.42, 0.235);
    if (lampOn) P2.lamp(a.at(0.05, 0.6, -0.04));
  },
  lamp(a, h = 0.62) {
    a.put('ceramic2', lathe([[0, 0], [0.07, 0], [0.1, 0.05], [0.12, 0.16], [0.1, 0.28], [0.04, 0.34], [0.02, 0.36], [0, 0.36]]));
    a.cyl('brass', 0.008, 0.008, h - 0.36, 0, 0.36, 0, 6);
    const g = new THREE.CylinderGeometry(0.15, 0.19, 0.26, 32, 1, true); g.translate(0, h - 0.1, 0); a.put('shade', g);
  },
  bench(a, len = 1.5) {
    a.rbox('boucle', len, 0.16, 0.45, 0, 0.3, 0, 0.06); a.rbox('walnutD', len - 0.04, 0.06, 0.41, 0, 0.26, 0, 0.01);
    for (const sx of [-len / 2 + 0.08, len / 2 - 0.08]) for (const sz of [-0.16, 0.16]) a.cyl('brass', 0.016, 0.012, 0.26, sx, 0, sz, 8);
  },
  wardrobe(a, len, h = 2.7, d = 0.62) {
    a.box('walnutD', len, h, d); const n = Math.max(2, Math.round(len / 0.6)), dw = len / n;
    for (let i = 1; i < n; i++) a.box('black', 0.006, h - 0.04, 0.01, -len / 2 + i * dw, 0.02, d / 2 + 0.003);
    for (let i = 0; i < n; i++) a.box('brass', 0.018, 0.5, 0.025, -len / 2 + i * dw + (i % 2 ? 0.05 : dw - 0.05), 0.95, d / 2 + 0.015);
  },
  tub(a, len = 1.75, w = 0.82) {
    const g = lathe([[0, 0.04], [0.7, 0.04], [0.88, 0.12], [0.97, 0.4], [1, 0.6], [0.93, 0.62], [0.9, 0.58], [0.85, 0.2], [0, 0.16]], 48);
    g.scale(len / 2, 1, w / 2); a.put('ceramic', g);
    const q = new THREE.CircleGeometry(1, 40); q.rotateX(-PI / 2); q.scale(len / 2 * 0.86, 1, w / 2 * 0.84); q.translate(0, 0.45, 0); a.put('water', q);
    a.cyl('brass', 0.02, 0.02, 0.95, len / 2 + 0.18, 0, 0, 10); const s = new THREE.TorusGeometry(0.12, 0.02, 8, 16, PI); s.rotateY(PI / 2); s.translate(len / 2 + 0.18, 0.95, -0.12); a.put('brass', s);
  },
  vanity(a, len, sinks = 2) {
    a.rbox('walnutD', len, 0.48, 0.52, 0, 0.32, 0, 0.01); a.box('stoneW', len + 0.02, 0.05, 0.55, 0, 0.8, 0);
    a.box('black', len - 0.1, 0.005, 0.01, 0, 0.56, 0.262);
    for (let i = 0; i < sinks; i++) {
      const x = -len / 2 + len * (i + 0.5) / sinks;
      a.put('ceramic', (() => { const g = lathe([[0.03, 0], [0.17, 0.01], [0.21, 0.08], [0.22, 0.15], [0.2, 0.15], [0.18, 0.08], [0.03, 0.03]], 36); g.translate(x, 0.85, 0.04); return g; })());
      a.cyl('brass', 0.012, 0.012, 0.3, x, 0.85, -0.2, 8); a.box('brass', 0.024, 0.024, 0.16, x, 1.13, -0.13);
      a.box('brassD',len/sinks-.095,1.46,.045,x,1.18,-.226);
      a.box('mirror',len/sinks-.135,1.42,.022,x,1.20,-.192);
      for (const sign of [-1,1]) a.box('opal',.018,1.38,.014,x+sign*(len/sinks-.095)*.5,1.22,-.194);
    }
    a.box('cove',len,.016,.02,0,2.65,-.226);
    a.box('walnut',len,.047,.51,0,.105,0);
    for(const x of [-.23,0,.23]) a.rbox('linen',.205,.125,.32,x,.152,0,.057);
  },
  wc(a) { a.rbox('ceramic', 0.37, 0.36, 0.55, 0, 0.18, 0.05, 0.14); a.rbox('stoneW', 0.6, 1.1, 0.16, 0, 0, -0.26, 0.01); a.box('brass', 0.2, 0.12, 0.01, 0, 0.95, -0.17); },
  shower(a, w, d) {
    a.box('stoneW', w, 0.03, d); a.box('glassIn', 0.012, 2.05, d, w / 2, 0.03, 0); a.box('glassIn', w * 0.55, 2.05, 0.012, w * 0.22, 0.03, d / 2);
    a.box('brass', 0.02, 2.05, 0.02, w / 2, 0.03, d / 2); a.cyl('brass', 0.15, 0.15, 0.012, 0, 2.2, -d / 4, 24); a.cyl('brass',.015,.015,1.36,0,1.0,-d/2+.055,12);
    a.box('brass',.033,.036,d/4,0,2.31,-.375*d+.055);
    a.cyl('brass',.014,.014,.124,0,2.2,-d/4,10);
    a.box('brassD',.29,.12,.065,0,.995,-d/2+.06);
    a.box('brass',.022,.51,.025,w*.02,.85,d/2+.024);
  },
  // мраморная или ореховая панель на стену (облицовка)
  panel(a, mat, w, h, d = 0.03) { a.box(mat, w, h, d, 0, 0, d / 2); },
  art(a, w, h, k) { a.box('brassD', w + 0.08, h + 0.08, 0.035); const g = new THREE.PlaneGeometry(w, h); g.translate(0, h / 2 + 0.04, 0.037); a.put('art' + k, g); },
  rug(a, w, d, k = 'rugA') { a.box(k, w, 0.014, d); },
  // ТВ-стена: орех с полками и подсветкой, тонкий телевизор
  tvWall(a, w = 4.2, h = 2.9, tv = 2.1) {
    a.box('walnutD', w, h, 0.05); a.box('cove', w - 0.2, 0.015, 0.02, 0, h - 0.06, 0.05);
    a.box('tv', tv, tv * 0.565, 0.035, 0, 1.0, 0.07); a.box('black', tv + 0.02, tv * 0.565 + 0.02, 0.02, 0, 0.99, 0.055);
    a.rbox('walnutD', w * 0.75, 0.42, 0.45, 0, 0.12, 0.27, 0.01); a.box('black', w * 0.75 - 0.08, 0.12, 0.4, 0, 0, 0.27);
    for(const side of [-1,1]) {
      const col=side*(w/2-.42);
      for(const x of [col-.357,col+.357]) a.box('walnutD',.038,h-.08,.31,x,0,.159);
      for(let k=0;k<4;k++){
        const level=.79+k*.57;
        a.box('walnut',.703,.035,.317,col,level,.163);
        a.box('cove',.64,.008,.018,col,level-.012,.216);
        lightPatch(a,'poolLight',col,level-.16,.033,.69,.43);
        if(k===3 || lite)continue;
        if((k+side+1)%2===0) {
          const vase=a.at(col+.08*side,level+.036,.157);
          vase.put('ceramic2',lathe([[0,0],[.056,0],[.083,.095],[.057,.18],[.038,.232],[.038,.275],[.03,.275],[.025,.24]],18));
          vase.cyl('brassD',.036,.036,.014,0,.263,0,16);
        } else {
          for(let j=0;j<4;j++) a.box(j%2?'oak':'fabric2',.34-.022*j,.042,.198,col-.065*side,level+.036+j*.044,.175);
        }
      }
    }
  },
  cabinet(a, w, h, d, handles = true) {
    a.box('walnutD', w, h, d); const n = Math.max(1, Math.round(w / 0.6)), dw = w / n;
    for (let i = 1; i < n; i++) a.box('black', 0.005, h - 0.02, 0.01, -w / 2 + i * dw, 0.01, d / 2 + 0.002);
    if (handles) for (let i = 0; i < n; i++) a.box('brass', Math.min(0.3, dw * 0.5), 0.015, 0.02, -w / 2 + (i + 0.5) * dw, h - 0.09, d / 2 + 0.012);
  },
  pendantGlobe(a, top, drop, r = 0.17) {
    a.cyl('black', 0.004, 0.004, drop, 0, top - drop, 0, 6); a.cyl('brass', 0.05, 0.05, 0.03, 0, top - 0.03, 0, 16);
    a.cyl('brass', 0.035, 0.05, 0.05, 0, top - drop - 0.02, 0, 16); a.ball('opal', r, 0, top - drop - r - 0.02, 0, 3);
  },
  linear(a, len, top, drop) {
    for (const sx of [-len / 2 + 0.2, len / 2 - 0.2]) a.cyl('black', 0.004, 0.004, drop, sx, top - drop, 0, 6);
    a.rbox('brass', len, 0.05, 0.08, 0, top - drop - 0.05, 0, 0.02); a.box('opal', len - 0.06, 0.01, 0.05, 0, top - drop - 0.055, 0);
  },
  rod(a, top, len) { a.cyl('brass', 0.012, 0.012, len, 0, top - len, 0, 8); a.cyl('brass', 0.07, 0.07, 0.03, 0, top - 0.03, 0, 20); },
  planter(a, r = 0.38, h = 0.6) { a.put('pot2', lathe([[0, 0], [r * 0.78, 0], [r * 0.9, h * 0.15], [r, h * 0.9], [r * 1.04, h], [r * 0.94, h], [0, h - 0.04]], 36)); a.cyl('soil', r * 0.92, r * 0.92, 0.01, 0, h - 0.05, 0, 24); },
  // бильярд 9 футов: ореховая рама, зелёное сукно, лузы
  billiard(a) {
    const L = 2.84, W = 1.6;
    a.rbox('walnutD', L + 0.12, 0.2, W + 0.12, 0, 0.62, 0, 0.03); a.box('felt', L - 0.2, 0.02, W - 0.2, 0, 0.8, 0);
    for (const sx of [-1, 1]) { a.rbox('felt', L - 0.3, 0.05, 0.06, 0, 0.8, sx * (W / 2 - 0.13), 0.02); a.rbox('felt', 0.06, 0.05, W - 0.3, sx * (L / 2 - 0.13), 0.8, 0, 0.02); }
    for (const [sx, sz] of [[-1, -1], [-1, 1], [1, -1], [1, 1], [0, -1], [0, 1]]) a.cyl('black', 0.06, 0.06, 0.03, sx * (L / 2 - 0.1), 0.8, sz * (W / 2 - 0.1), 16);
    for (const [sx, sz] of [[-1, -1], [-1, 1], [1, -1], [1, 1]]) { a.put('walnutD', (() => { const g = lathe([[0.09, 0], [0.11, 0.05], [0.07, 0.2], [0.1, 0.38], [0.08, 0.55], [0.1, 0.62], [0, 0.62]], 16); g.translate(sx * (L / 2 - 0.25), 0, sz * (W / 2 - 0.2)); return g; })()); }
    a.rbox('walnutD', L - 0.6, 0.12, W - 0.5, 0, 0.5, 0, 0.02);
    const cols = ['ballR', 'ballY', 'ballB', 'black', 'ballR', 'ballY', 'ballB'];
    for (let i = 0; i < 7; i++) a.ball(cols[i], 0.028, 0.55 + (i % 3) * 0.05, 0.85, -0.06 + Math.floor(i / 3) * 0.055 + (i % 3) * 0.02, 2);
    a.ball('ceramic', 0.028, -0.7, 0.85, 0.1, 2);
  },
  // барная стойка: орех, мраморная столешница, подсветка
  bar(a, len) {
    a.rbox('walnutD', len, 1.05, 0.6, 0, 0.0, 0, 0.01); a.box('stoneW', len + 0.1, 0.05, 0.75, 0, 1.05, 0.06);
    for (let x = -len / 2 + 0.05; x <= len / 2 - 0.04; x += 0.12) a.box('walnut', 0.06, 0.92, 0.02, x, 0.08, 0.31);
    a.box('black', len - 0.05, 0.08, 0.55, 0, 0, -0.02); a.box('cove', len - 0.1, 0.01, 0.01, 0, 1.0, 0.33);
  },
  backBar(a, len, h = 2.6) {
    a.box('walnutD', len, h, 0.05); a.box('mirror', len - 0.6, 1.2, 0.02, 0, 1.15, 0.05);
    a.rbox('walnutD', len, 0.9, 0.5, 0, 0.0, 0.25, 0.01); a.box('stoneW', len, 0.04, 0.52, 0, 0.9, 0.25);
    for (let k = 0; k < 3; k++) { a.box('glassIn', len - 0.7, 0.02, 0.26, 0, 1.25 + k * 0.4, 0.18); a.box('cove', len - 0.7, 0.008, 0.01, 0, 1.24 + k * 0.4, 0.06); }
  },
};
// Шторы: тяжёлые портьеры по краям и тюль, складки — синусоида
function curtainG(w, h, folds, amp) {
  const g = new THREE.PlaneGeometry(w, h, Math.max(8, folds * (lite ? 5 : 10)), 1), p = g.attributes.position;
  for (let i = 0; i < p.count; i++) p.setZ(i, Math.sin((p.getX(i) / w + 0.5) * folds * PI * 2) * amp);
  g.computeVertexNormals(); g.translate(0, h / 2, 0); return g;
}
function curtains(o, m, t, floorY, railY, group) {
  const w = o.s1 - o.s0, c = (o.s0 + o.s1) / 2, h = railY - floorY - 0.02, zc = t + 0.16, add_ = (mat, g, u) => { g.translate(u, floorY + 0.01, zc); const q = prep(g); q.applyMatrix4(m); add(group, mat, q); };
  add_('sheer', curtainG(w + 0.3, h, Math.round(w * 3), 0.03), c);
  for (const sx of [-1, 1]) add_('drape', curtainG(0.5, h, 3, 0.05), c + sx * (w / 2 + 0.2));
  const r = new THREE.CylinderGeometry(0.014, 0.014, w + 1.2, 8); r.rotateZ(PI / 2); r.translate(c, railY - 0.02, zc); const q = prep(r); q.applyMatrix4(m); add(group, 'brassD', q);
}
// Скрытая подсветка потолка: гипсовый короб по периметру + светодиодная лента + точечные светильники
function cove(group, x0, z0, x1, z1, top, inset = 0.38) {
  const y = top - 0.2, b = 0.12;
  for (const [ax, az, bx, bz] of [[x0, z0, x1, z0 + inset], [x0, z1 - inset, x1, z1], [x0, z0 + inset, x0 + inset, z1 - inset], [x1 - inset, z0 + inset, x1, z1 - inset]]) add(group, 'ceil', slab(rect(ax, az, bx, bz), y, b));
  const e = 0.02, yi = y + b + 0.01;
  for (const [ax, az, bx, bz] of [[x0 + inset, z0 + inset, x1 - inset, z0 + inset + e], [x0 + inset, z1 - inset - e, x1 - inset, z1 - inset], [x0 + inset, z0 + inset, x0 + inset + e, z1 - inset], [x1 - inset - e, z0 + inset, x1 - inset, z1 - inset]]) add(group, 'cove', slab(rect(ax, az, bx, bz), yi, 0.01));
  const glow = new THREE.PlaneGeometry(x1 - x0 - 2 * inset, z1 - z0 - 2 * inset); glow.rotateX(PI / 2); glow.translate((x0 + x1) / 2, top - 0.01, (z0 + z1) / 2); add(group, 'coveGlow', glow);
  for (let x = x0 + inset / 2; x <= x1; x += Math.max(1.1, (x1 - x0) / 6)) for (const zz of [z0 + inset / 2, z1 - inset / 2]) { const d = new THREE.CircleGeometry(0.04, 16); d.rotateX(PI / 2); d.translate(x, y - 0.002, zz); add(group, 'downlight', d); }
}

// ---------- Данные проекта: этажи и помещения (из спецификаций) ----------
const FLOORS = [
  null,
  { n: 1, title: '1 этаж', area: '537,78 м²', ceil: '3,8 м · холл 8 м', rooms: 'Холл, кухня, 2 спальни, терраса, лаунж-бар', y: FL1 },
  { n: 2, title: '2 этаж', area: '246,00 м²', ceil: '3,8 м', rooms: '3 спальни, кабинет, прачечная', y: FL2 },
];
const ROOMS = {
  1: [
    { n: '01', name: 'Холл-гостиная', area: '122,80 м²', text: 'Двусветный зал высотой 8 м: мягкая группа, телевизионная зона и выход к парадной лестнице.', pos: [20.8, 11.5], eye: [22.57,19.65,1.62], look: [20.24,2.77,9.1], lamps:'hall' },
    { n: '02', name: 'Кухня', area: '37,34 м²', text: 'Остров 3,0 × 1,0 м с барной стойкой на четверых, кухонный фронт 5,7 м, открыта в холл.', pos: [20.5, 4.0], eye: [22.9, 7.55], look: [19.4, 0.9, 1.4] },
    { n: '03', name: 'Мягкая зона', area: '53,33 м²', text: 'Вторая гостиная за стеклянной перегородкой: два дивана, кресла, телевизор.', pos: [20.8, 26.0], eye: [20.06, 21.79], look: [21.54, 1.04, 26.85] },
    { n: '04', name: 'Мастер-спальня', area: '40,93 м² + санузел 10,80 м²', text: 'Кровать 2,0 × 2,4 м, гардероб во всю стену, выход на террасу вдоль улицы.', pos: [28.6, 9.6], eye: [25.32, 12.13,1.42], look: [29.09, 1.27, 7.51] },
    { n: '05', name: 'Родительская спальня', area: '36,31 м² + санузел 10,80 м²', text: 'Кровать у ореховой стены, пара кресел у окон на улицу, гардероб во всю стену.', pos: [28.6, 26.6], eye: [30.45, 28.95], look: [25.58, 1.25, 26.21] },
    { n: '06', name: 'Парадная лестница', area: 'Марш 2,4 м', text: 'Центральный марш к площадке у арочного окна 7,6 м, дальше два марша на галерею.', pos: [28.0, 18.2], eye: [22.9,18.19,1.68], look: [29.8,3.54,18.2], lamps:'hall' },
    { n: '07', name: 'Гараж', area: '47,37 м²', text: 'Два автомобиля, ворота шириной 5 м и встроенные шкафы для хранения.', pos: [30.0, 3.5], eye: [33.23, 6.36, 1.82], look: [29.9, 0.87, 3.07], lamps: 'garage', fov: 66 },
    { n: '08', name: 'Крытая терраса', area: '90,88 м²', text: 'Лаунж у камина и обеденный стол на 14 персон под двумя зенитными фонарями.', pos: [8.0, 3.0], eye: [15.6, 5.4], look: [2.0, 1.4, 1.6] },
    { n: '09', name: 'Летняя кухня', area: 'Открыта во двор', text: 'Столешница и два казана под крышей крыла, за стеной — второй гараж 32,48 м².', pos: [1.0, 25.5], eye: [3.69, 27.43,1.32], look: [0.4, 1, 26.75] },
    { n: '10', name: 'Лаунж-бар', area: '≈ 115 м²', text: 'Левое крыло: бар с винной стенкой на четыре стула, бильярд 9 футов и мягкая зона с телевизором.', pos: [-2.4, 10.5], eye: [0.53, 19.87], look: [-3.2, 0.9, 5.0], lamps: 'lounge' },
    { n: '11', name: 'Ванная мастер-спальни', area: '10,80 м²', text: planOpenings ? 'Отдельно стоящая ванна, двойная раковина и душевая за стеклом.' : 'Ванна у арочного окна, двойная раковина и душевая за стеклом.', pos: [28.85,13.96], eye: [25.84,13.9,1.45], look: [29.5,1.17,13.83], lamps:'bath1', fov:63 },
    { n: '12', name: 'Ванная родителей', area: '10,80 м²', text: 'Калакатта, орех и матовая латунь.', pos: [28.85,22.55], eye: [25.94,22.34,1.51], look: [29.85,1.19,22.45], lamps:'bath2', fov:66 },
  ],
  2: [
    { n: '01', name: 'Спальня 2', area: '44,08 м²', text: 'Кровать у отдельно стоящей стенки-изголовья, гардероб, кресло у окна.', pos: [30.0, 3.6], eye: [27.14, 6.64], look: [31.02, 1.15, 2.45] },
    { n: '02', name: 'Спальня 1', area: '38,70 м²', text: 'Кровать у ореховой стены, гардероб вдоль стены, кресло у арочных окон во двор.', pos: [19.8, 3.0], eye: [21.25, 1.19], look: [19.25, 1.17, 6.3] },
    { n: '03', name: 'Прачечная', area: '35,94 м²', text: 'Стиральные и сушильные машины, стол для глажки и шкафы хранения.', pos: [28.6, 11.2], eye: [30.74, 7.88,1.56], look: [28.58, 1.2, 13.79] },
    { n: '04', name: 'Галерея', area: 'Над холлом', text: 'Обходная галерея над двусветным холлом, отсюда видна гостиная и кухня.', pos: [25.0, 11.0], eye: [24.96, 8.97, 1.56], look: [23.84, 1.21, 14.82], lamps:"hall" },
    { n: '05', name: 'Мастер-спальня', area: '36,31 м² + санузел 10,80 м²', text: 'Кровать с видом на окна, два кресла у окна, санузел с отдельно стоящей ванной.', pos: [28.5, 26.4], eye: [30.45, 28.95], look: [25.58, 1.25, 26.21] },
    { n: '06', name: 'Кабинет', area: '58,23 м²', text: 'Письменный стол у окон, ореховая библиотека во всю стену, честерфилд и два кресла.', pos: [20.5, 25.4], eye: [18.49, 21.88], look: [21.69, 1.2, 27.8] },
    { n: '07', name: 'Ванная мастер-спальни', area: '10,80 м²', text: 'Отдельно стоящая ванна и умывальники с подсветкой зеркал.', pos: [29.1,22.75], eye: [26.91,23.82,1.48], look: [29.74,1.14,22.34], lamps:'bath3', fov:68 },
  ],
};
const YARD = [
  { n: '1', name: 'Двор', sub: 'Аллея, партеры и фонтаны', eye: [2.9, 2.4, 29.2], look: [13.5, 3.4, 13.5], pin: [7.0, 1.0, 24.0] },
  { n: '2', name: 'Парадный вход', sub: 'Портал и два фонтана', eye: [8.0, 1.7, 18.2], look: [16.6, 4.3, 18.2], pin: [16.0, 2.5, 18.2] },
  { n: '3', name: 'Крытая терраса', sub: 'Вид по аллее', eye: [12.0, 1.7, 20.6], look: [12.0, 2.7, 5.5], pin: [12.0, 2.4, 6.9] },
  { n: '4', name: 'Фасад с улицы', sub: 'Восточная сторона', eye: [44.5, 1.7, 25.0], look: [31.5, 6.4, 12.5], pin: [34.5, 5.0, 16.0] },
  { n: '5', name: 'Ворота', sub: 'Павильон с бронзовыми створками', eye: [12.0, 1.7, 41.0], look: [12.0, 3.4, 29.9], pin: [12.0, 4.6, 29.9] },
  { n: '6', name: 'Портик гаража', sub: 'Южная сторона крыла', eye: [-1.0, 1.7, 41.5], look: [-3.6, 3.0, 31.0], pin: [-3.0, 4.6, 33.0] },
];

// ======================= ПОСТРОЕНИЕ =======================
const HOUSE_IN = [24, 15];
const B3 = (g1, g2, g3) => [[0, FL2, g1], [FL2, C2, g2], [C2, EAVE, g3]];
const MAIN_BANDS = B3(G.L1, G.L2, G.L3);
const tall = (s0, s1, extra = {}) => ({ s0, s1, yb: FL1, yt: 8.06, arch: true, mull: 2, tr: [3.3], sur: true, ...extra });
const small = (s0, s1) => ({ s0, s1, yb: 5.1, yt: 8.22, arch: true, mull: 2, tr: [7.0], sur: true, cur: true });
const twoLevel = (s0, s1, yb = FL1, yt = 8.06) => ({ s0, s1, yb, yt, arch: true, mull: 2, tr: [3.3, 6.0], panels: [[4.2, 4.9]], sur: true, cur: true });

function buildHouse() {
  // Цоколь и перекрытия
  add(G.L1, 'plinth', slab([[16.4, -0.25], [33.95, -0.25], [33.95, 7.15], [31.75, 7.15], [31.75, 29.95], [16.4, 29.95]], 0, FL1));
  add(G.L1, 'plinth', slab(rect(-6.15, -0.25, 16.4, 6.45), 0, FL1));
  add(G.L1, 'plinth', slab(rect(-6.15, 6.45, 2.15, 29.95), 0, FL1 - 0.02));
  const slabOuter = [[16.45, -0.2], [33.9, -0.2], [33.9, 7.1], [31.7, 7.1], [31.7, 29.9], [16.45, 29.9]];
  const voidHall = rect(16.85, 7.3, 24.0, 21.1), stairHole = rect(26.0, 15.3, 31.3, 21.1);
  const s2 = slab(slabOuter, C1, FL2 - C1, [voidHall, stairHole]);
  add(G.L2, 'ceil', s2);
  add(G.L3, 'ceil', slab(slabOuter, C2, 0.4));

  // Полы 1 этажа
  const y1 = FL1 + 0.003;
  add(G.L1, 'floorStone', flat(rect(16.85, 0.2, 24.0, 29.5), y1));
  add(G.L1, 'parquet', flat(rect(24.0, 6.9, 31.3, 12.6), y1));
  add(G.L1, 'parquet', flat(rect(24.0, 23.8, 31.3, 29.5), y1));
  add(G.L1, 'floorStone', flat(rect(24.0, 12.6, 25.6, 23.8), y1));
  add(G.L1, 'floorStone', flat(rect(16.85, 16.7, 19.4, 22.5), y1 + 0.002));
  add(G.L1, 'floorStone', flat(rect(25.6, 12.6, 31.3, 23.8), y1));
  add(G.L1, 'floorStone', flat(rect(24.0, 0.2, 25.9, 6.9), y1));
  add(G.L1, 'concrete', flat(rect(25.9, 0.2, 33.5, 6.9), y1));
  // Полы 2 этажа
  const y2 = FL2 + 0.003;
  for (const r of [[16.85, 0.2, 22.86, 7.3], [22.86, 4.68, 26.7, 7.3], [26.7, 0.2, 33.5, 6.7], [26.7, 6.7, 31.3, 7.3], [16.85, 21.1, 26.5, 29.5], [26.5, 24.14, 31.3, 29.5]])
    add(G.L2, 'parquet', flat(rect(...r), y2));
  add(G.L2, 'floorStone', flat(rect(22.86, 0.2, 26.7, 4.68), y2));
  add(G.L2, 'floorStone', flat(rect(24.0, 7.3, 26.1, 15.3), y2)); add(G.L2, 'floorStone', flat(rect(24.0, 15.3, 26.0, 21.1), y2));
  add(G.L2, 'floorStone', flat(rect(26.1, 7.3, 31.3, 15.3), y2));
  add(G.L2, 'floorStone', flat(rect(26.5, 21.1, 31.3, 24.14), y2));

  // Фасад во двор (запад)
  const zs = z => z + 0.25;
  facade({ a: [16.4, -0.25], b: [16.4, 29.95], inside: HOUSE_IN, bands: MAIN_BANDS, openings: [
    small(zs(0.25), zs(2.0)), small(zs(2.48), zs(4.23)), small(zs(4.71), zs(6.46)),
    { s0: zs(4.8), s1: zs(5.9), yb: FL1, yt: 2.85, mull: 1 },
    tall(zs(8.01), zs(10.01)), tall(zs(10.36), zs(12.36)),
    { s0: zs(16.51), s1: zs(19.91), yb: FL1, yt: 8.06, arch: true, mull: 3, tr: [3.4, 5.6, 6.9] },
    twoLevel(zs(24.06), zs(26.06)), twoLevel(zs(26.41), zs(28.41)),
  ] });
  // Портал из бежевого известняка
  facade({ a: [16.05, 15.11], b: [16.05, 21.31], t: 0.35, inside: HOUSE_IN, mat: 'stucco', inner: 'stucco', glass: true, bands: MAIN_BANDS, openings: [
    { s0: 1.4, s1: 4.8, yb: FL1, yt: 8.06, arch: true, kind: 'open', sur: true },
  ] });
  // Север (торец над гаражом и кухней)
  facade({ a: [16.4, -0.25], b: [33.95, -0.25], inside: HOUSE_IN, bands: MAIN_BANDS, openings: planOpenings ? [] : [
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
    ...(planOpenings?[]:[[13.9,FL1],[22.46,FL1],[22.46,FL2]]).map(([z,y])=>({
      s0:zs2(z-.74), s1:zs2(z+.74), yb:y+.68, yt:y+3.36, arch:true, sur:true, mull:2, tr:[y+2.62], privacy:true
    })),
    twoLevel(zs2(7.36), zs2(9.36), 0.6, 8.1), twoLevel(zs2(9.86), zs2(11.86), 0.6, 8.1),
    { s0: zs2(16.01), s1: zs2(19.41), yb: 0.6, yt: 8.2, arch: true, mull: 4, tr: [2.6, 4.8], sur: true },
    twoLevel(zs2(23.57), zs2(25.57), 0.6, 8.1), twoLevel(zs2(26.07), zs2(28.07), 0.6, 8.1),
  ] });
  // Южный торец
  const xs = x => 31.75 - x;
  facade({ a: [31.75, 29.95], b: [16.4, 29.95], inside: HOUSE_IN, bands: MAIN_BANDS, openings: planOpenings ? [] : [
    twoLevel(xs(31.0), xs(29.7)), twoLevel(xs(26.7), xs(25.1)), twoLevel(xs(23.0), xs(21.0)), twoLevel(xs(20.0), xs(18.0)),
  ] });
  // Пилястры двора, тяги и карнизы
  for (const [z0, z1] of [[12.71, 14.21], [22.21, 23.71]]) add(G.L3, 'trim', boxG(0.06, FL1+8.5-C2, z1 - z0, 16.37, C2, (z0 + z1) / 2));
  for (const [z0, z1] of [[12.71, 14.21], [22.21, 23.71]]) { add(G.L1, 'trim', boxG(0.06, FL2 - FL1, z1 - z0, 16.37, FL1, (z0 + z1) / 2)); add(G.L2, 'trim', boxG(0.06, C2 - FL2, z1 - z0, 16.37, FL2, (z0 + z1) / 2)); }
  cornice([33.95, -0.25], [33.95, 7.15], HOUSE_IN, G.L2, [[4.55, 4.95, 0.12]]);
  cornice([16.4, -0.25], [33.95, -0.25], HOUSE_IN, G.L2, [[4.55, 4.95, 0.12]]);
  for (const [a, b] of [[[16.4, -0.25], [16.4, 29.95]], [[16.4, -0.25], [33.95, -0.25]], [[33.95, -0.25], [33.95, 7.15]], [[33.95, 7.15], [31.75, 7.15]], [[31.75, 7.15], [31.75, 29.95]], [[31.75, 29.95], [16.4, 29.95]], [[16.05, 15.11], [16.05, 21.31]]])
    cornice(a, b, HOUSE_IN, G.L3, CORNICE);
  // Рваный камень и пилястры по экстерьерному проекту.
  // Южный торец глухой: четыре каменных поля между пилястрами.
  // (в варианте с дополнительными окнами торец и уличная ось остаются гладкими)
  const SOUTH = [[31.75, 29.95], [16.4, 29.95]], STREET = [[31.75, 7.15], [31.75, 29.95]];
  if (planOpenings) {
    for (const [x0, x1] of [[17.3, 20.2], [20.85, 23.75], [24.4, 27.3], [27.95, 30.85]]) clad([x1, 29.95], [x0, 29.95], HOUSE_IN, 0.62, 8.62);
    for (const [x, w] of [[16.85, 0.9], [20.525, 0.65], [24.075, 0.65], [27.625, 0.65], [31.3, 0.9]]) pilaster(...SOUTH, HOUSE_IN, 31.75 - x, w, 0.62, 8.7);
    // Улица: центральная ось с большой аркой облицована камнем
    clad([31.75, 12.95], [31.75, 22.45], HOUSE_IN, 0.62, 8.62, [{ s0: 16.01 - 12.95, s1: 19.41 - 12.95, yb: 0.6, yt: 8.2, arch: true, sur: true }]);
    for (const z of [12.625, 22.775]) pilaster(...STREET, HOUSE_IN, z - 7.15, 0.65, 0.62, 8.7);
  }
  pilaster(...STREET, HOUSE_IN, 29.5 - 7.15, 0.9, 0.62, 8.7);
  // Гаражный блок: камень, кремовая рама ворот и три арочных окна
  clad([33.95, -0.25], [33.95, 7.15], HOUSE_IN, 0.62, 8.62, [
    { s0: 1.2, s1: 6.2, yb: 0, yt: 3.5, frameW: .34 },
    ...[[0.325, 2.075], [2.575, 4.325], [4.825, 6.575]].map(([a, b]) => ({ s0: a, s1: b, yb: 5.1, yt: 8.22, arch: true, sur: true })),
  ]);
  { const gf = new Asm(G.L1).at(34.0, 0, 3.45, PI / 2);
    for (const sx of [-1, 1]) gf.box('trim', .3, 3.84, .12, sx * 2.67, 0); gf.box('trim', 5.64, .34, .12, 0, 3.5); gf.box('trim', 5.84, .1, .2, 0, 3.84); }
  // Узкие каменные полосы по сторонам портала
  for (const [z0, z1] of [[14.21, 15.11], [21.31, 22.21]]) clad([16.4, z0], [16.4, z1], HOUSE_IN, FL1, 8.62);
  // Гранитный цоколь по уличным и глухим фасадам
  for (const [a, b] of [[[31.75, 7.15], [31.75, 29.95]], [[31.75, 29.95], [16.4, 29.95]], [[16.4, -0.25], [33.95, -0.25]], [[33.95, 7.15], [31.75, 7.15]]]) {
    const W = wallFrame(a, b, HOUSE_IN), g = prep(boxG(W.L + 0.1, 0.62, 0.06, W.L / 2, 0, -0.03)); g.applyMatrix4(W.m); add(G.L1, 'plinth', g);
  }
  for (const [s0, s1] of [[-0.05, 1.05], [6.35, 7.45]]) { const W = wallFrame([33.95, -0.25], [33.95, 7.15], HOUSE_IN), g = prep(boxG(s1 - s0, 0.62, 0.06, (s0 + s1) / 2, 0, -0.03)); g.applyMatrix4(W.m); add(G.L1, 'plinth', g); }
  // Кровля: мансарда из чешуйчатого сланца по всему контуру, выше — фальцевый цинк:
  // продольная вальма, поперечная по оси портала и вальма над гаражным блоком.
  const MI = 0.78, MAIN_ROOF = [[15.85, -0.8], [34.5, -0.8], [34.5, 7.7], [32.3, 7.7], [32.3, 30.5], [15.85, 30.5], [15.85, 21.86], [15.5, 21.86], [15.5, 14.56], [15.85, 14.56]];
  const { yt } = mansard(MAIN_ROOF, EAVE, 2.1, MI, G.L3);
  hipRoof(15.85 + MI, -0.8 + MI, 32.3 - MI, 30.5 - MI, yt, RISE + 0.25, G.L3, 'zinc', false);
  hipRoof(15.85 + MI, -0.8 + MI, 34.5 - MI, 7.7 - MI, yt + .004, 1.55, G.L3, 'zinc', false);
  hipRoof(15.5 + MI, 14.56 + MI, 32.3 - MI, 21.86 - MI, yt + .008, RISE + 0.25, G.L3, 'zinc', false);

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
  // Ажурные ограждения галереи собраны в boiserie().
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
  // Наклонные поручни и вставки под латунь повторяют уклоны маршей.
  function handrail(group,z,x1,x2,y1,y2) {
    const a=new Asm(group);
    for(const [dy,r,m] of [[.944,.034,'brassD'],[.993,.052,'walnutD']]) a.seg(m,[x1,y1+dy,z],[x2,y2+dy,z],r,r,10);
  }
  for(const z of [16.93,19.47]) {
    handrail(g,z,25.9,29.61,FL1,land);
    const a=new Asm(g);
    a.cyl('walnut',.275,.275,.055,25.9,FL1+1,z,24);
    a.cyl('brassD',.239,.249,.035,25.9,FL1+1.055,z,24);
  }
  for(const z of [16.87,19.53]) handrail(G.L2,z,26,29.61,FL2,land);
  for(const z of [15.3,21.1]) add(G.L2,'wallIn',boxG(5.3,.4,.18,28.65,C1,z));
  put3d(G.L2,'Chandelier_01',28.34,C2-.78,18.2,0,{s:1.75,...CHAND1});
  P2.rod(new Asm(G.L2,undefined,true).at(28.34,C2,18.2),0,.78*SC);
  for (const z of [16.93, 19.47]) { cheek(z, 26.0, 29.6, FL1, land, () => FL1, g); add(g, 'wallIn', (() => { const q = new THREE.CylinderGeometry(0.26, 0.26, 1.0, 20); q.translate(25.9, FL1 + 0.5, z); return q; })()); }
  // верхние марши к галерее — консольные, с наклонным потолком
  for (const zc of [16.15, 20.25]) {
    for (let i = 0; i < n; i++) add(G.L2, 'floorStone', boxG(run + 0.01, rise + 0.04, 1.3, 29.6 - run * (i + 0.5), land + rise * i, zc));
    const sh = new THREE.Shape([new THREE.Vector2(29.6, land - 0.3), new THREE.Vector2(26.0, FL2 - 0.3), new THREE.Vector2(26.0, FL2), new THREE.Vector2(29.6, land)]);
    const q = new THREE.ExtrudeGeometry(sh, { depth: 1.3, bevelEnabled: false }); q.translate(0, 0, zc - 0.65); add(G.L2, 'ceil', q);
    const zin = zc < 18 ? 16.87 : 19.53;
    cheek(zin, 26.0, 29.6, FL2, land, (x, y) => y - 0.3, G.L2);
  }
}

function buildWings() {
  const CT_IN = [8, 3], LW_IN = [-3, 15];
  const WB = [[0, WING, G.L1]];
  // Крытая терраса: северная стена, фасад во двор с пятью раздвижными витражами
  facade({ a: [-0.2, -0.25], b: [16.4, -0.25], inside: CT_IN, bands: WB });
  const cs = x => x - 2.15, slide = (x0, x1) => ({ s0: cs(x0), s1: cs(x1), yb: FL1, yt: 4.12, arch:true, sur:true, mull: 3, tr: [3.04] });
  facade({ a: [2.15, 6.45], b: [16.4, 6.45], inside: CT_IN, bands: WB, openings: [slide(3.0, 5.0), slide(5.6, 7.8), slide(8.6, 10.6), slide(11.2, 13.3), slide(14.1, 16.0)] });
  // Левое крыло: свободная зона, гараж и летняя кухня
  // Узкие арочные окна в свободных простенках западного крыла.
  const westWindows=[1.96,5.86,14.18,19.92,25.15,28.7].map(z=>({
    s0:z+.25-.34,s1:z+.25+.34,yb:1.55,yt:3.37,arch:true,sur:true,mull:2,tr:[2.98]
  }));
  facade({ a: [-6.15, -0.25], b: [-6.15, 29.95], inside: LW_IN, bands: WB, openings:planOpenings?[]:westWindows });
  facade({ a: [-6.15, -0.25], b: [-0.2, -0.25], inside: LW_IN, bands: WB });
  const ls = z => z - 6.45, big = (z0, z1) => ({ s0: ls(z0), s1: ls(z1), yb: FL1, yt: 4.06, arch:true, sur:true, mull: 3, tr: [2.96], cur: true });
  facade({ a: [2.15, 6.45], b: [2.15, 29.95], inside: LW_IN, bands: WB, openings: [
    big(8.44, 10.64), big(12.14, 14.34), big(15.84, 18.04), { s0: ls(21.05), s1: ls(21.95), yb: FL1, yt: 2.6, mull: 1 },
    { s0: ls(22.6), s1: ls(25.0), yb: FL1, yt: 3.3, kind: 'open' }, { s0: ls(26.0), s1: ls(28.4), yb: FL1, yt: 3.3, kind: 'open' },
  ] });
  facade({ a: [2.15, 29.95], b: [-6.15, 29.95], inside: LW_IN, bands: WB, openings: [{ s0: 3.15, s1: 7.15, yb: 0.05, yt: 2.7, kind: 'garage' }] });
  walls(G.L1, [[-0.2, -0.25, -0.2, 6.45, 0.45], [-0.2, 6.45, 2.15, 6.45, 0.45], [-6.15, 20.6, 1.9, 20.6], [-6.15, 23.2, -0.1, 23.2], [-0.1, 21.3, -0.1, 29.5], [-6.15, 21.3, -0.6, 21.3]], FL1, WING - FL1);
  add(G.L1, 'floorStone', flat(rect(0.25, 0.2, 16.4, 6.0), FL1 + 0.003));
  add(G.L1, 'plinth', flat(rect(-5.7, 0.2, 1.7, 29.5), FL1 + 0.001));
  add(G.L1, 'parquet', flat(rect(-5.7, 0.2, -0.42, 6.7), FL1 + 0.004)); add(G.L1, 'parquet', flat(rect(-5.7, 6.67, 1.7, 20.5), FL1 + 0.004));
  add(G.L1, 'floorStone', flat(rect(-0.1, 21.3, 1.7, 29.5), FL1 + 0.003));
  // Карнизы, кровли, зенитные фонари, потолок с проёмами света
  for (const [a, b, ins] of [[[-0.2, -0.25], [16.4, -0.25], CT_IN], [[2.15, 6.45], [16.4, 6.45], CT_IN], [[-6.15, -0.25], [-6.15, 29.95], LW_IN], [[-6.15, -0.25], [-0.2, -0.25], LW_IN], [[2.15, 6.45], [2.15, 29.95], LW_IN], [[2.15, 29.95], [-6.15, 29.95], LW_IN]])
    cornice(a, b, ins, G.wingRoof, WING_CORNICE);
  const sky1 = rect(2.45, 1.7, 6.05, 4.1), sky2 = rect(10.6, 1.7, 14.2, 4.1);
  add(G.wingRoof, 'ceil', slab(rect(-0.2, -0.25, 16.4, 6.45), WING - 0.12, 0.42, [sky1, sky2]));
  add(G.wingRoof, 'ceil', slab(rect(-6.15, -0.25, 2.15, 29.95), WING - 0.12, 0.42));
  // Мансардный пояс крыльев из того же сланца, за ним — плоская кровля с фонарями
  const wr = mansard([[-6.65, -0.7], [16.4, -0.7], [16.4, 6.95], [2.65, 6.95], [2.65, 30.45], [-6.65, 30.45]], WING + 0.35, 1.3, 0.5, G.wingRoof, { skip: [1], curb: 'ridge' });
  const SKYL = [[2.45, 1.7, 6.05, 4.1], [10.6, 1.7, 14.2, 4.1]], skyTop = wr.yt + 0.3;
  add(G.wingRoof, 'membrane', flat(wr.top, wr.yt - 0.03, SKYL.map(([x0, z0, x1, z1]) => rect(x0 - 0.15, z0 - 0.15, x1 + 0.15, z1 + 0.15))));
  for (const [x0, z0, x1, z1] of SKYL) {
    add(G.wingRoof, 'trim', slab(rect(x0 - 0.15, z0 - 0.15, x1 + 0.15, z1 + 0.15), WING + 0.3, skyTop - WING - 0.3, [rect(x0, z0, x1, z1)]));
    hipRoof(x0 - 0.1, z0 - 0.1, x1 + 0.1, z1 + 0.1, skyTop, 0.6, G.wingRoof, 'glass', false);
    for (const x of [x0 + (x1 - x0) / 3, x0 + 2 * (x1 - x0) / 3]) add(G.wingRoof, 'frame', boxG(0.05, 0.05, z1 - z0, x, skyTop, (z0 + z1) / 2));
  }
  // вентиляционная шахта над летней кухней
  const vent = new Asm(G.wingRoof).at(-2.0, wr.yt - 0.03, 25.6);
  vent.box('trim', 1.3, 0.62, 0.8); vent.box('trim', 1.46, 0.08, 0.96, 0, 0.62); vent.box('membrane', 1.36, 0.05, 0.86, 0, 0.7);
  for (const s of [-1, 1]) vent.box('frame', 0.9, 0.3, 0.02, 0, 0.18, s * 0.405);
  // Летняя кухня с двумя казанами
  const sk = new Asm(G.L1, undefined, true);
  // тёмные шкафы с гранитной столешницей
  const ctr = sk.at(0.45, FL1, 24.25, PI / 2);
  ctr.box('panel', 4.5, .82, .62, 0, .08, 0); ctr.box('black', 4.4, .08, .56, 0, 0, -.02);
  ctr.box('graniteD', 4.54, .05, .68, 0, .9, .015);
  for (let i = 1; i < 6; i++) ctr.box('frame', .012, .7, .01, -2.25 + i * .75, .13, .315);
  for (let i = 0; i < 6; i++) ctr.box('brassD', .16, .015, .02, -2.25 + (i + .5) * .75, .78, .33);
  const summer=sk.at(.006,FL1,25.55,PI/2);
  P2.panel(summer,'ledger',7.9,3.45);
  for(const h of [1.6,2.18]){
    summer.box('walnutD',3.1,.065,.37,2.1,h,.21);
    summer.box('cove',2.96,.012,.02,2.1,h-.01,.33);
  }
  for(const z of [23.38,24.34]) put3d(G.L1,'ceramic_vase_03',.19,FL1+1.665/SC,z,0,{s:.83});
  // кремовый колпак-«колокол» над казанами
  const bell = new THREE.Shape([[0, 0], [.95, 0], [.95, .07], [.84, .16], [.66, .36], [.5, .62], [.42, .92], [.4, 1.25], [0, 1.25]].map(([x, y]) => new THREE.Vector2(x, y)));
  const hood = new THREE.ExtrudeGeometry(bell, { depth: 2.9, bevelEnabled: false, curveSegments: 1 });
  hood.translate(0, 0, -1.45); hood.rotateY(-PI / 2); hood.translate(-2.62, 2.2, .02); summer.put('trim', hood);
  summer.box('trim', 3.0, .08, .48, -2.62, 3.45, .24);
  summer.box('opal', 2.7, .015, .6, -2.62, 2.185, .62);
  F.kazan(sk.at(0.75, FL1, 27.5)); F.kazan(sk.at(0.75, FL1, 28.75));
}

const CREAM = { tint: 0xcfc0a8, tintRe: 'fabric' }, SOFA = { variant: 'Champagne', tint: 0xcdbca3, tintRe: 'fabric' };
const CHAND1 = { emissive: 'lamps' }, CHAND2 = { emissive: 'bulb' }, CHAND3 = { emissive: 'glass' };
// стол на тумбах: мраморная столешница на двух ореховых опорах
function diningTable(a, len, w, h = 0.75) {
  a.rbox('stoneW', len, 0.06, w, 0, h - 0.06, 0, 0.012);
  for (const sx of [-len * 0.3, len * 0.3]) { a.rbox('walnutD', 0.34, h - 0.08, w * 0.55, sx, 0.02, 0, 0.02); a.box('brassD', 0.4, 0.02, w * 0.6, sx, 0, 0); }
}
// письменный стол: две тумбы, кожаная вставка, латунная лампа
function desk(a, len = 2.0, d = 0.9) {
  a.rbox('walnutD', len, 0.05, d, 0, 0.71, 0, 0.01); a.box('black', len * 0.55, 0.004, d * 0.5, 0, 0.76, 0.05);
  for (const sx of [-len / 2 + 0.26, len / 2 - 0.26]) { a.box('walnutD', 0.48, 0.7, d - 0.08, sx, 0.01, 0); for (let k = 0; k < 3; k++) a.box('brass', 0.14, 0.012, 0.015, sx, 0.15 + k * 0.22, d / 2 - 0.035); }
  a.box('walnutD', len - 1.0, 0.36, 0.03, 0, 0.35, -d / 2 + 0.06);
  P2.lamp(a.at(len / 2 - 0.3, 0.76, -0.22), 0.55);
}
// библиотека во всю стену: ореховый каркас, нижние шкафы, полки с подсветкой
function library(a, len, h, bays, g, x, z, ry, y0) {
  const d = 0.4, bw = len / bays;
  a.box('walnutD', len, h, 0.03, 0, 0, 0.015);
  P2.cabinet(a.at(0, 0, d / 2 + 0.03), len, 0.8, d, true); a.box('stoneW', len, 0.03, d + 0.02, 0, 0.8, d / 2 + 0.03);
  for (let i = 0; i <= bays; i++) a.box('walnutD', 0.04, h - 0.83, d, -len / 2 + i * bw, 0.83, d / 2 + 0.03);
  const lv = [1.4, 1.95, 2.5, 3.05].filter(v => v < h - 0.3);
  for (const v of [...lv, h - 0.04]) a.box('walnutD', len, 0.035, d, 0, v - 0.035, d / 2 + 0.03);
  for (const v of lv) a.box('cove', len - 0.1, 0.006, 0.012, 0, v - 0.04, d - 0.02);
  // книги и предметы на полках (настоящие модели)
  const c = Math.cos(ry), s = Math.sin(ry), W = (u, v, w) => [x + (u * c + w * s) / SC, y0 + v / SC, z + (-u * s + w * c) / SC];
  const deco = ['marble_bust_01', 'ceramic_vase_02', 'horse_statue_01', 'ceramic_vase_04', 'brass_candleholders', 'potted_plant_04'];
  let n = 0;
  for (const v of [0.83, ...lv]) for (let i = 0; i < bays; i++) {
    const u0 = -len / 2 + i * bw + 0.08, k = (i * 3 + Math.round(v * 10)) % 5;
    if (k === 0 || k === 3) { const [px, py, pz] = W(u0 + 0.02, v + 0.002, 0.22); put3d(g, 'book_encyclopedia_set_01', px, py, pz, ry); const [qx, qy, qz] = W(u0 + 0.58, v + 0.002, 0.22); put3d(g, 'book_encyclopedia_set_01', qx, qy, qz, ry + (k ? 0 : 0.02)); }
    else if (k === 1) { const [px, py, pz] = W(u0 + 0.02, v + 0.002, 0.22); put3d(g, 'book_encyclopedia_set_01', px, py, pz, ry); const nm = deco[n++ % deco.length], [qx, qy, qz] = W(u0 + bw - 0.32, v + 0.002, 0.25); put3d(g, nm, qx, qy, qz, ry, { s: nm === 'brass_candleholders' ? 0.32 : nm === 'marble_bust_01' ? 0.75 : 1 }); }
    else { const nm = deco[n++ % deco.length], [qx, qy, qz] = W(u0 + bw / 2 - 0.08, v + 0.002, 0.25); put3d(g, nm, qx, qy, qz, ry, { s: nm === 'brass_candleholders' ? 0.32 : nm === 'marble_bust_01' ? 0.75 : 1.2 }); }
  }
}
// кухня у северной стены: пеналы, нижний ряд, мраморный фартук и полка с подсветкой
function kitchen(a) {
  P2.cabinet(a.at(17.55, FL1, 0.525), 1.25, 2.7, 0.65); P2.cabinet(a.at(23.18, FL1, 0.525), 1.25, 2.7, 0.65);
  const k = a.at(20.36, FL1, 0.525), L = 4.95;
  P2.cabinet(k, L, 0.86, 0.65); k.box('black', L, 0.08, 0.58, 0, 0, -0.02); k.box('stoneW', L + 0.02, 0.04, 0.68, 0, 0.86, 0.015);
  k.box('stoneW', L, 1.84, 0.02, 0, 0.9, -0.315); k.box('walnutD', L, 0.05, 0.3, 0, 1.78, -0.16); k.box('cove', L - 0.15, 0.006, 0.02, 0, 1.774, -0.06);
  k.box('black', 0.86, 0.006, 0.52, -1.1, 0.9, 0.02); for (const [dx, dz] of [[-0.2, -0.12], [0.2, -0.12], [-0.2, 0.14], [0.2, 0.14]]) k.cyl('tv', 0.09, 0.09, 0.002, -1.1 + dx, 0.906, 0.02 + dz, 20);
  k.box('mirror', 0.76, 0.004, 0.44, 1.15, 0.901, 0.03); k.cyl('brass', 0.013, 0.013, 0.36, 1.15, 0.9, -0.22, 8); k.box('brass', 0.026, 0.026, 0.22, 1.15, 1.24, -0.12);
  for (const [nm, ox, oz] of [['ceramic_vase_03', 2.0, -0.12], ['ceramic_vase_01', 1.85, -0.17]]) put3d(G.L1, nm, 20.36 + ox / SC, FL1 + 1.83 / SC, 0.525 + oz / SC, 0, { s: 0.6 });
  put3d(G.L1, 'tea_set_01', 20.36 + 0.1 / SC, FL1 + 0.9 / SC, 0.525 + 0.05 / SC, 0, { s: 0.7 });
  // остров: мрамор «водопадом», ореховый корпус, свес для барной стойки
  const i = a.at(20.45, FL1, 3.95);
  i.box('stoneW', 3.2, 0.06, 1.15, 0, 0.88, 0.05); for (const sx of [-1.57, 1.57]) i.box('stoneW', 0.06, 0.88, 1.15, sx, 0, 0.05);
  i.box('walnutD', 3.06, 0.82, 0.72, 0, 0.06, -0.15); i.box('black', 3.0, 0.06, 0.66, 0, 0, -0.17);
  for (let x = -1.45; x <= 1.45; x += 0.1) i.box('walnut', 0.05, 0.8, 0.02, x, 0.06, 0.215);
  put3d(G.L1, 'ceramic_vase_01', 20.45 - 0.9 / SC, FL1 + 0.94 / SC, 3.95, 0, { s: 0.9 }); put3d(G.L1, 'brass_candleholders', 20.45 + 0.6 / SC, FL1 + 0.94 / SC, 3.95 - 0.1 / SC, 0, { s: 0.35 });
  for (const x of [19.45, 20.12, 20.79, 21.46]) put3d(G.L1, 'bar_chair_round_01', x, FL1, 4.98, PI);
  for (const x of [19.4, 20.45, 21.5]) P2.pendantGlobe(a.at(x, C1, 3.95), 0, 2.0, 0.17);
}

// Профиль с запилом на ус, вылет 18 мм. Локальная ось +Z направлена в комнату.
function pictureRail(a, w, y0, y1, mat = 'trim', depth = .018) {
  const pos = [];
  const edge = (d, z) => [[-w/2+d,y0+d,z],[w/2-d,y0+d,z],[w/2-d,y1-d,z],[-w/2+d,y1-d,z]];
  let last = edge(0,0);
  for (const [d,z] of [[.003,.009],[.011,depth],[.017,.014],[.028,.01],[.034,.002]]) {
    const next = edge(d,z);
    for (let j=0;j<4;j++) {
      const k=(j+1)%4;
      pos.push(...last[j],...last[k],...next[k],...last[j],...next[k],...next[j]);
    }
    last=next;
  }
  const geo=new THREE.BufferGeometry();
  geo.setAttribute('position',new THREE.Float32BufferAttribute(pos,3));
  a.put(mat,geo);
}

// Только глухие простенки между откосами, мебелью и порталами.
// Нижняя и верхняя части сквозной рамы двусвета уходят в свои группы разреза.
function boiserie() {
  const N=0, S=PI, E=-PI/2, W=PI/2;
  const layout = (group,y,rot,wall,start,end,count=1,height=3.8) => {
    const axisX = rot===N || rot===S, pitch=(end-start)/count;
    for (let i=0;i<count;i++) {
      const u=start+(i+.5)*pitch, x=axisX?u:wall, z=axisX?wall:u;
      const a=new Asm(group).at(x,y,z,rot), width=pitch-.16;
      pictureRail(a,width,.25,.85);
      if (height<5) pictureRail(a,width,1,height-.5);
      else {
        // Горизонтальные перекладины только внизу и наверху высокой панели.
        const w=.033;
        a.box('trim',width,w,.018,0,1,.009);
        const b=new Asm(G.L2).at(x,FL2,z,rot);
        b.box('trim',width,w,.018,0,C2-FL2-.5-w,.009);
        for (const sign of [-1,1]) {
          a.box('trim',w,FL2-y-1-w,.018,sign*(width-w)/2,1+w,.009);
          b.box('trim',w,C2-FL2-.5-w,.018,sign*(width-w)/2,0,.009);
        }
      }
    }
  };
  const lower=(...a)=>layout(G.L1,FL1,...a), upper=(...a)=>layout(G.L2,FL2,...a);
  lower(W,16.85,7.36,7.94,1,8);
  lower(W,16.85,12.46,13.50,1,8);
  lower(W,16.85,15.72,16.45,1,8);
  lower(N,15.3,24.38,25.89);
  lower(E,23.8,1.08,6.65,3);
  lower(W,16.85,1.02,4.58,2);
  lower(N,22.6,17.05,19.22);
  upper(N,7.4,17.05,23.83,4);
  upper(S,21,17.04,22.62,3);
  upper(E,26,7.56,10.64,2);
  // Спальни. На стенах за кроватями рамок нет.
  lower(S,12.5,25.79,26.61); lower(S,12.5,28.96,31.02,2);
  lower(N,7.1,24.96,25.56); lower(N,7.1,29.94,31.04);
  lower(S,29.5,27.15,29.21);
  lower(E,31.3,28.59,29.4);
  upper(S,29.5,27.15,29.21);
  upper(N,24.24,28.14,31.03,2);
  upper(N,21.2,17.03,22.56,3);
  upper(S,7.2,26.94,31.04,3);
  upper(W,26.8,2.38,4.78,2);
  upper(N,.2,21.99,22.68);
  upper(W,16.85,6.66,7.14);
  upper(S,7.2,21.64,22.59);
  // Толщина перекрытия и фриз над витражом.
  for (const [x0,x1,z] of [[16.85,24,7.3],[16.85,24,21.1]]) {
    add(G.L2,'wallIn',boxG(x1-x0,FL2-C1,.2,(x1+x0)/2,C1,z));
    add(G.L2,'trim',boxG(x1-x0,.095,.34,(x1+x0)/2,C1+.16,z));
    add(G.L2,'walnutD',boxG(x1-x0,.105,.3,(x1+x0)/2,C1,z));
  }
  add(G.L2,'trim',boxG(.2,.14,13.8,23.99,FL2-.15,14.2));
  add(G.L2,'walnutD',boxG(.17,.14,13.8,24,C1,14.2));
  // Порталы с откосами и филёнками над проёмом.
  function portal(group,x,y,z,rot,w,t) {
    const a=new Asm(group).at(x,y,z,rot);
    const h=2.74;
    for (const side of [-1,1]) {
      a.box('walnutD',.11,h,t+.085,side*(w/2+.011));
      a.box('walnut',.036,h,t+.12,side*(w/2+.066));
    }
    a.box('walnutD',w+.2,.13,t+.09,0,h,0);
    a.box('wallIn',w,3.8-h-.13,t,0,h+.13,0);
  }
  portal(G.L1,24.78,FL1,12.6,0,1.14,.2);
  portal(G.L1,24.78,FL1,23.8,0,1.14,.2);
  for(const z of [13.85,22.45]) portal(G.L1,25.6,FL1,z,PI/2,.7,.2);
  for(const x of [23.3,24.8]) portal(G.L2,x,FL2,21.1,0,.8,.2);
  portal(G.L2,27.45,FL2,24.14,0,.7,.2);
  portal(G.L2,26.1,FL2,11.45,PI/2,.9,.2);
  portal(G.L2,22.86,FL2,5.7,PI/2,.8,.2);
  portal(G.L2,26.7,FL2,5.5,PI/2,.8,.2);
  // Двойная латунная жилка в полированной тёмной кайме пола.
  function border(g,y,x0,z0,x1,z1) {
    for(const [inset,w,mat] of [[0,.047,'walnutD'],[.065,.009,'brassD']]) {
      const outer=d=>rect(x0+d,z0+d,x1-d,z1-d);
      add(g,mat,flat(outer(inset),y+.008,[outer(inset+w)]));
    }
  }
  border(G.L1,FL1,19.82,13.63,23.48,20.56);
  border(G.L2,FL2,24.28,7.56,25.79,20.84);
  border(G.L1,FL1,17.3,1.1,23.36,6.76);
  // Кованая галерея с ореховым поручнем.
  function railing(x,za,zb) {
    const a=new Asm(G.L2).at(x,FL2,(za+zb)/2,PI/2), len=zb-za;
    a.box('trim',len,.11,.15);
    a.box('walnutD',len,.066,.103,0,1.033,0);
    for(const h of [.14,.89,1.005]) a.box('frame',len,.028,.046,0,h,0);
    const n=Math.ceil(len/.145);
    for(let i=0;i<=n;i++) {
      const u=len*(i/n-.5), thick=i%8===0?.047:.018;
      a.box('frame',thick,.91,thick,u,.11,0);
      if(i%4===0) {
        for(const y of [.23,.77]) a.box('brassD',.053,.052,.054,u,y,0);
        a.box('brassD',.029,.13,.029,u,.905,0);
      }
    }
  }
  railing(24,7.4,21); railing(26,16.8,19.6);
}

function lightPatch(a,mat,x,y,z,w,h,rx=0) {
  const g=new THREE.PlaneGeometry(w,h); g.rotateX(rx); g.translate(x,y,z); a.put(mat,g);
}
function headboard(a, h, style) {
  const marble=style===1, mid=2.35;
  a.box('walnutD',4.38,h,.04,0,0,.02);
  a.box(marble?'stoneW':'walnut',mid,h-.02,.022,0,0,.051);
  if(style===2) for(let i=-16;i<=16;i++) a.box('walnutD',.042,h-.03,.021,i*.068,0,.073);
  if(!marble && style!==2) for(const sign of [-1,1]) pictureRail(a.at(sign*.56,0,.064),1.04,1.52,h-.31,'walnutD');
  for(const sign of [-1,1]) {
    const sx=sign*1.605;
    a.box(marble?'walnut':'stoneW',.83,h-.02,.035,sx,0,.059);
    for(const u of [1.18,2.04]) a.box('brassD',.018,h-.02,.02,sign*u,0,.076);
    a.box('cove',.012,h-.15,.012,sign*1.161,.04,.067);
    lightPatch(a,'poolLight',sx,1.28,.083,.82,1.82);
    lightPatch(a,'poolLight',sx,h-.82,.082,.82,1.55);
  }
}


function buildFurniture() {
  const a = new Asm(G.L1, undefined, true), y = FL1, up = new Asm(G.L2, undefined, true), b = up;
  kitchen(a);
  // Мягкий свет над фартуком и два ряда витрин в кухне.
  for(const sx of [-1,1]) {
    const k=a.at(20.36,FL1,.525);
    for(let i=0;i<3;i++) {
      const door=k.at(sx*(.96+i*.583),1.88,-.169);
      door.box('walnutD',.575,.835,.26,0,0,.015);
      pictureRail(door.at(0,0,.145),.505,.05,.79,'walnut');
      door.box('brassD',.135,.018,.028,0,.078,.164);
    }
    lightPatch(k,'poolLight',sx*1.16,1.46,-.294,2.3,.74);
  }
  // ===== Холл-гостиная: диван напротив ТВ-стены, второй диван, пара кресел, люстры в двусвете =====
  P2.rug(a.at(21.0, y, 10.0), 5.0, 5.3, 'rugB');
  put3d(G.L1, 'GlamVelvetSofa', 19.2, y, 10.0, PI / 2, { ...SOFA, s: 1.15 });
  put3d(G.L1, 'GlamVelvetSofa', 21.3, y, 8.2, 0, { ...SOFA, s: 1.05 });
  put3d(G.L1, 'ArmChair_01', 20.4, y, 11.72, PI); put3d(G.L1, 'ArmChair_01', 21.9, y, 11.72, PI);
  put3d(G.L1, 'coffee_table_round_01', 21.0, y, 10.0, 0);
  put3d(G.L1, 'tea_set_01', 20.85, y + 0.49 / SC, 10.1, 0.4, { s: 0.6 }); put3d(G.L1, 'ceramic_vase_02', 21.3, y + 0.49 / SC, 9.75, 0, { s: 0.9 });
  put3d(G.L1, 'ClassicConsole_01', 18.18, y, 10.0, -PI / 2);
  put3d(G.L1, 'ceramic_vase_01', 18.2, y + 0.95 / SC, 9.4, 0); put3d(G.L1, 'ceramic_vase_03', 18.2, y + 0.95 / SC, 9.62, 0); P2.lamp(a.at(18.2, y + 0.95 / SC, 10.6));
  for (const zz of [8.6, 11.4]) put3d(G.L1, 'side_table_tall_01', 19.3, y, zz, 0);
  put3d(G.L1, 'ceramic_vase_04', 19.3, y + 0.76 / SC, 8.6, 0); P2.lamp(a.at(19.3, y + 0.76 / SC, 11.4), 0.55);
  P2.tvWall(a.at(23.765, y, 10.0, -PI / 2), 4.6, 3.1, 2.3);
  put3d(G.L1, 'potted_plant_04', 23.55, y + 0.42 / SC, 8.75, 0, { s: 1.3 });
  // вход: консоль с бюстом, картина, большое растение
  put3d(G.L1, 'ClassicConsole_01', 17.18, y, 14.6, PI / 2);
  put3d(G.L1, 'marble_bust_01', 17.16, y + 0.95 / SC, 14.2, PI / 2); put3d(G.L1, 'ceramic_vase_03', 17.16, y + 0.95 / SC, 15.05, 0); put3d(G.L1, 'brass_candleholders', 17.2, y + 0.95 / SC, 14.75, PI / 2, { s: 0.35 });
  put3d(G.L1, 'fancy_picture_frame_01', 16.87, y + 2.0, 14.6, PI / 2, { s: 2.3 });
  put3d(G.L1, 'potted_plant_01', 17.45, y, 16.05, 0, { s: 1.6 }); put3d(G.L1, 'potted_plant_01', 23.3, y, 13.35, 2, { s: 1.4 });
  P2.rod(up.at(21.0, C2, 10.0), 0, 1.6 * SC); put3d(G.L2, 'Chandelier_01', 21.0, C2 - 1.6, 10.0, 0, { s: 2.4, ...CHAND1 });
  P2.rod(up.at(20.6, C2, 16.8), 0, 1.3 * SC); put3d(G.L2, 'Chandelier_01', 20.6, C2 - 1.3, 16.8, 0, { s: 2.0, ...CHAND1 });
  // ===== Тамбур и гостевой санузел =====
  P2.wardrobe(a.at(18.14, y, 17.105), 2.34, 2.7, 0.62); P2.bench(a.at(19.05, y, 19.55, -PI / 2), 1.2);
  P2.wc(a.at(18.95, y, 21.6, -PI / 2)); P2.vanity(a.at(17.18, y, 21.45, PI / 2), 0.95, 1);
  P2.panel(a.at(16.86, y, 21.45, PI / 2), 'stoneW', 1.9, 2.6);
  // ===== Мягкая зона за стеклянной перегородкой =====
  P2.rug(a.at(21.1, y, 26.4), 4.2, 4.6, 'rugC');
  put3d(G.L1, 'GlamVelvetSofa', 19.65, y, 26.4, PI / 2, { ...SOFA, s: 1.1 });
  put3d(G.L1, 'modern_coffee_table_01', 21.05, y, 26.4, 0, { s: 1.05 });
  put3d(G.L1, 'ceramic_vase_02', 21.05, y + 0.39 / SC, 26.0, 0); put3d(G.L1, 'potted_plant_04', 21.05, y + 0.39 / SC, 26.8, 0);
  put3d(G.L1, 'SheenChair', 21.3, y, 24.35, 0.25, CREAM); put3d(G.L1, 'SheenChair', 21.3, y, 28.45, PI - 0.25, CREAM);
  put3d(G.L1, 'SpecularSilkPouf', 22.4, y, 27.6, 0, { tint: 0xd3c1a6 });
  P2.tvWall(a.at(23.765, y, 26.4, -PI / 2), 4.2, 3.0, 2.1);
  put3d(G.L1, 'ArmChair_01', 17.6, y, 24.9, PI / 2 + 0.45); put3d(G.L1, 'ArmChair_01', 17.6, y, 27.9, PI / 2 - 0.45);
  put3d(G.L1, 'side_table_tall_01', 17.35, y, 26.4, 0); P2.lamp(a.at(17.35, y + 0.76 / SC, 26.4), 0.55);
  put3d(G.L1, 'potted_plant_01', 23.3, y, 29.0, 1, { s: 1.35 }); put3d(G.L1, 'potted_plant_02', 19.95, y, 23.1, 0, { s: 1.3 });
  put3d(G.L1, 'Chandelier_02', 21.0, C1 - 1.02, 26.4, 0, { s: 1.15, ...CHAND2 }); P2.rod(a.at(21.0, C1, 26.4), 0, 0.12);
  // ===== Мастер-спальня 1 этажа =====
  headboard(a.at(27.75,y,7.101),3.94,1);
  P2.bed(a.at(27.75, y, 8.33), 2.0, 2.2); P2.night(a.at(26.32, y, 7.43)); P2.night(a.at(29.18, y, 7.43));
  P2.bench(a.at(27.75, y, 9.65), 1.6); P2.rug(a.at(27.75, y, 9.0), 3.3, 3.6, 'rugA');
  P2.wardrobe(a.at(24.51, y, 9.3, PI / 2), 4.35, 2.8, 0.62);
  put3d(G.L1, 'mid_century_lounge_chair', 30.3, y, 11.45, -2.45); put3d(G.L1, 'side_table_tall_01', 30.78, y, 10.75, 0); put3d(G.L1, 'ceramic_vase_04', 30.78, y + 0.76 / SC, 10.75, 0);
  put3d(G.L1, 'ClassicConsole_01', 27.75, y, 12.125, PI); put3d(G.L1, 'fancy_picture_frame_01', 27.75, y + 2.0, 12.49, PI, { s: 2.0 });
  put3d(G.L1, 'ceramic_vase_01', 27.2, y + 0.95 / SC, 12.25, 0); put3d(G.L1, 'brass_candleholders', 28.3, y + 0.95 / SC, 12.25, PI, { s: 0.35 });
  put3d(G.L1, 'Chandelier_03', 27.75, C1 - 0.02, 9.6, 0, { s: 0.9, ...CHAND3 });
  // санузел мастер-спальни
  P2.tub(a.at(30.3, y, 13.9, PI / 2), 1.75, 0.82);
  P2.vanity(a.at(27.6, y, 13.025), 1.9, 2);
  P2.shower(a.at(28.45, y, 14.54,PI), 1.2, 1.15); P2.wc(a.at(26.6, y, 14.74, PI));
  for(const [asm,fl,back,front,left] of [[a,FL1,12.7,15.10,25.7],[a,FL1,21.4,23.70,25.7],[b,FL2,21.2,24.04,26.6]]) {
    const center=(left+31.3)/2, w=(31.3-left-.02)*SC;
    P2.panel(asm.at(center,fl,back+.002),'stoneW',w,4.16,.024);
    if(fl===FL1) P2.panel(asm.at(center,fl,front-.002,PI),'stoneW',w,4.16,.024);
    if(planOpenings){
      const end=asm.at(31.295,fl,(front+back)*.5,-PI/2);
      P2.panel(end,'stoneW',(front-back-.05)*SC,4.16,.024);
      for(const sign of [-1,1]){
        const edge=end.at(sign*(front-back)*.395*SC,0,.03);
        edge.box('brassD',.046,4.07,.02);
        edge.box('opal',.012,3.98,.024,sign*.028,.02);
        if(!lite)lightPatch(edge,'coveGlow',0,2.1,.018,.49,4.37);
      }
    }
    P2.rug(asm.at(28.14,fl,back+.864),1.85,.55,'rugA');
    const stool=asm.at(30.42,fl,front-.33);
    stool.cyl('walnut',.19,.18,.045,0,.49);
    for(let i=0;i<3;i++) stool.cyl('brassD',.012,.012,.49,.14*Math.cos(i*2*PI/3),0,.14*Math.sin(i*2*PI/3),8);
    put3d(fl===FL1?G.L1:G.L2,'potted_plant_04',30.42,fl+.536/SC,front-.33,0,{s:.8});
  }
  // ===== Родительская спальня =====
  headboard(a.at(24.201,y,26.9,PI/2),3.94,2);
  P2.bed(a.at(25.43, y, 26.9, PI / 2), 2.0, 2.2); P2.night(a.at(24.53, y, 25.45, PI / 2)); P2.night(a.at(24.53, y, 28.35, PI / 2));
  P2.bench(a.at(26.76, y, 26.9, PI / 2), 1.6); P2.rug(a.at(26.1, y, 26.9, PI / 2), 3.3, 3.6, 'rugA');
  P2.wardrobe(a.at(28.6, y, 24.23), 5.0, 2.8, 0.62);
  put3d(G.L1, 'ArmChair_01', 30.15, y, 25.6, 0.35); put3d(G.L1, 'ArmChair_01', 30.15, y, 28.35, PI - 0.35);
  put3d(G.L1, 'coffee_table_round_01', 30.25, y, 26.95, 0, { s: 0.55 }); put3d(G.L1, 'ceramic_vase_02', 30.25, y + 0.27 / SC, 26.95, 0);
  put3d(G.L1, 'Chandelier_03', 27.4, C1 - 0.02, 26.9, 0, { s: 0.9, ...CHAND3 });
  // санузел родительской спальни
  P2.tub(a.at(30.3, y, 22.55, PI / 2), 1.75, 0.82);
  P2.vanity(a.at(28.2, y, 21.738), 1.9, 2);
  P2.shower(a.at(26.95, y, 23.15,PI), 1.15, 1.1); P2.wc(a.at(28.9, y, 23.33, PI));
  // ===== Гараж: шкафы хранения, разметка двух машино-мест =====
  P2.cabinet(a.at(26.31, y, 3.48, PI / 2), 6.6, 2.4, 0.6);
  for(const zWall of [.21,6.69]){
    const wall=new Asm(G.L1).at(30,y,zWall,zWall>.3?PI:0);
    wall.box('plinth',6.82,.33,.017,0,0,.012);
    for(const x of [-2.4,-.8,.8,2.4]) pictureRail(wall.at(x,0,0),1.39,.55,3.35);
  }
  // Координаты центра GLB подняты на расстояние до плоскости колёс.
  put3d(G.L1,'black-luxury-car',29.66,y+.004+.277329*2.66/SC,1.92,PI/2,{s:2.66});
  put3d(G.L1,'champagne-luxury-sedan',29.35,y+.004+.280624*2.58/SC,5.02,PI/2,{s:2.58});
  for (const zz of [1.92, 5.02]) {
    const shadow=new Asm(G.L1).at(29.5,y+.012,zz);
    lightPatch(shadow,'contact',0,0,0,6.1,2.86,-PI/2);
    const light = new Asm(G.L2).at(29.72,C1-.06,zz);
    light.box('frame',4.9,.05,.22); light.box('opal',4.85,.012,.16,0,-.006);
  }
  for (const zz of [0.35, 3.55, 6.60]) add(G.L1, 'trim', flat(rect(27.6, zz - 0.05, 33.3, zz + 0.05), y + 0.006));
  // ===== Лестница: растения на площадке =====
  put3d(G.L1, 'potted_plant_01', 30.75, FL1 + 2.1, 15.95, 0.5, { s: 1.5 }); put3d(G.L1, 'potted_plant_01', 30.75, FL1 + 2.1, 20.45, 2.4, { s: 1.5 });
  for(let i=0;i<5;i++){
    const wall=a.at(3.2+i*2.7,y,.206);
    pictureRail(wall,2.6,.25,.85);
    pictureRail(wall,2.6,1,3.92);
    if(i!==2) {
      P2.art(wall.at(0,1.36,.018),1.27,1.77,i%4);
      wall.box('brassD',1.09,.046,.16,0,3.31,.11);
      wall.box('cove',1.04,.02,.067,0,3.29,.156);
      lightPatch(wall,'poolLight',0,2.93,.08,1.5,1.42);
    }
  }
  // ===== Крытая терраса: лаунж у камина и стол на 14 персон =====
  P2.rug(a.at(3.6, y, 3.0), 4.6, 3.9, 'rugB');
  put3d(G.L1, 'GlamVelvetSofa', 3.6, y, 0.92, 0, { ...SOFA, s: 1.15 }); put3d(G.L1, 'GlamVelvetSofa', 3.6, y, 5.1, PI, { ...SOFA, s: 1.15 });
  put3d(G.L1, 'ArmChair_01', 0.85, y, 2.2, PI / 2); put3d(G.L1, 'ArmChair_01', 0.85, y, 3.8, PI / 2);
  put3d(G.L1, 'coffee_table_round_01', 3.6, y, 3.0, 0); put3d(G.L1, 'brass_candleholders', 3.5, y + 0.49 / SC, 3.0, 0, { s: 0.35 });
  F.fireWall(a.at(8.1, y, 2.9));
  diningTable(a.at(12.45, y, 2.92), 4.6, 1.25);
  for (let i = 0; i < 6; i++) { const x = 10.75 + i * 0.68; put3d(G.L1, 'dining_chair_02', x, y, 2.18, 0); put3d(G.L1, 'dining_chair_02', x, y, 3.66, PI); }
  put3d(G.L1, 'dining_chair_02', 10.1, y, 2.92, PI / 2); put3d(G.L1, 'dining_chair_02', 14.8, y, 2.92, -PI / 2);
  for (const x of [11.6, 13.3]) put3d(G.L1, 'ceramic_vase_01', x, y + 0.75 / SC, 2.92, 0, { s: 0.8 });
  put3d(G.L1, 'brass_candleholders', 12.45, y + 0.75 / SC, 2.92, 0, { s: 0.4 });
  const wr = new Asm(G.wingRoof, undefined, true);
  for (const x of [11.4, 13.5]) { P2.rod(wr.at(x, WING + 1.3, 2.92), 0, 2.85 * SC); put3d(G.wingRoof, 'Chandelier_02', x, WING + 1.3 - 2.85 - 0.9 * 0.91 / SC, 2.92, 0, { s: 0.9, ...CHAND2 }); }
  put3d(G.L1, 'potted_plant_01', 15.75, y, 0.75, 0.3, { s: 1.4 }); put3d(G.L1, 'potted_plant_01', 0.75, y, 0.75, 2.2, { s: 1.4 }); put3d(G.L1, 'potted_plant_02', 7.3, y, 5.55, 0, { s: 1.2 });
  // ===== Лаунж-бар в левом крыле =====
  buildLounge(a, wr);

  // ======== 2 этаж ========
  const z = FL2;
  // Спальня 2: отдельно стоящая ореховая стенка-изголовье, за ней гардеробная
  headboard(b.at(30,z,2.38),2.95,0);
  P2.bed(b.at(30.0, z, 3.66), 2.0, 2.2); P2.night(b.at(28.55, z, 2.76)); P2.night(b.at(31.45, z, 2.76));
  P2.bench(b.at(30.0, z, 5.01), 1.6); P2.rug(b.at(30.0, z, 4.5), 3.4, 3.2, 'rugC');
  P2.wardrobe(b.at(27.13,z,1.42,PI/2),2.42,2.7,.62);
  P2.wardrobe(b.at(30.0,z,2.05,PI),4.3,2.68,.56); put3d(G.L2, 'Ottoman_01', 30.0, z, 1.07, 0);
  put3d(G.L2, 'modern_arm_chair_01', 32.8, z, 5.6, -PI / 2 - 0.55); put3d(G.L2, 'side_table_tall_01', 33.1, z, 4.75, 0); put3d(G.L2, 'ceramic_vase_04', 33.1, z + 0.76 / SC, 4.75, 0);
  put3d(G.L2, 'Chandelier_03', 30.0, C2 - 0.02, 4.4, 0, { s: 0.85, ...CHAND3 });
  // Спальня 1: изголовье у глухой стены, гардероб вдоль восточной стены
  headboard(b.at(19.6,z,7.199,PI),3.94,1);
  P2.bed(b.at(19.6, z, 5.97, PI), 2.0, 2.2); P2.night(b.at(18.15, z, 6.87, PI)); P2.night(b.at(21.05, z, 6.87, PI));
  P2.bench(b.at(19.6, z, 4.63, PI), 1.5); P2.rug(b.at(19.6, z, 5.0), 3.2, 3.4, 'rugA');
  P2.wardrobe(b.at(22.43, z, 2.6, -PI / 2), 4.6, 2.7, 0.62);
  put3d(G.L2, 'SheenChair', 17.7, z, 1.1, 0.7, CREAM); put3d(G.L2, 'side_table_tall_01', 18.55, z, 0.62, 0); put3d(G.L2, 'potted_plant_04', 18.55, z + 0.76 / SC, 0.62, 0);
  put3d(G.L2, 'Chandelier_03', 19.6, C2 - 0.02, 4.4, 0, { s: 0.8, ...CHAND3 });
  // Санузлы у лестничного тамбура
  for (const [zz, w] of [[0.2, 2.2], [2.555, 2.05]]) {
    P2.vanity(b.at(24.8, z, zz + 0.34), 1.5, 1); P2.panel(b.at(24.8, z, zz + 0.01), 'stoneW', 2.0, 4.1);
    P2.wc(b.at(26.22, z, zz + w * 0.62, -PI / 2)); P2.shower(b.at(23.52, z, zz + w - 0.55), 1.05, 1.05);
  }
  // Прачечная: шкафы, колонна стиральной и сушильной машин, остров для глажки
  P2.cabinet(b.at(26.53, z, 9.1, PI / 2), 3.6, 2.5, 0.6); P2.cabinet(b.at(26.53, z, 13.65, PI / 2), 3.4, 2.5, 0.6);
  const ln = b.at(28.7, z, 14.88, PI); P2.cabinet(ln, 3.6, 0.88, 0.62); ln.box('stoneW', 3.62, 0.04, 0.65, 0, 0.88, 0);
  for (const yy of [0, 0.86]) F.washer(b.at(30.85, z + yy / SC, 14.85, PI));
  const isl = b.at(28.6, z, 11.4); isl.box('walnutD', 2.2, 0.86, 0.9); isl.box('stoneW', 2.3, 0.04, 1.0, 0, 0.86, 0);
  P2.linear(b.at(28.6, C2, 11.4), 1.8, 0, 2.2);
  // Галерея над холлом
  put3d(G.L2, 'ClassicConsole_01', 25.68, z, 13.6, -PI / 2); put3d(G.L2, 'marble_bust_01', 25.7, z + 0.95 / SC, 13.25, -PI / 2);
  put3d(G.L2, 'ceramic_vase_03', 25.7, z + 0.95 / SC, 14.0, 0); put3d(G.L2, 'fancy_picture_frame_01', 25.99, z + 2.0, 13.6, -PI / 2, { s: 2.0 });
  put3d(G.L2, 'potted_plant_01', 25.55, z, 8.15, 1.3, { s: 1.3 });
  // Мастер-спальня 2 этажа
  headboard(b.at(24.201,z,26.9,PI/2),3.94,0);
  P2.bed(b.at(25.43, z, 26.9, PI / 2), 2.0, 2.2); P2.night(b.at(24.53, z, 25.45, PI / 2)); P2.night(b.at(24.53, z, 28.35, PI / 2));
  P2.bench(b.at(26.76, z, 26.9, PI / 2), 1.6); P2.rug(b.at(26.1, z, 26.9, PI / 2), 3.3, 3.6, 'rugB');
  P2.wardrobe(b.at(26.12, z, 22.6, -PI / 2), 2.7, 2.7, 0.62);
  put3d(G.L2, 'SheenChair', 30.2, z, 25.55, 0.3, CREAM); put3d(G.L2, 'SheenChair', 30.2, z, 28.3, PI - 0.3, CREAM);
  put3d(G.L2, 'coffee_table_round_01', 30.25, z, 26.92, 0, { s: 0.55 }); put3d(G.L2, 'potted_plant_04', 30.25, z + 0.27 / SC, 26.92, 0);
  put3d(G.L2, 'Chandelier_03', 27.5, C2 - 0.02, 26.9, 0, { s: 0.9, ...CHAND3 });
  P2.tub(b.at(30.3, z, 22.6, PI / 2), 1.7, 0.8);
  P2.vanity(b.at(28.3, z, 21.55), 1.8, 2);
  // Кабинет: стол у окон, библиотека во всю стену, честерфилд и кресла
  library(b.at(23.8, z, 25.4, -PI / 2), 6.6, 3.6, 6, G.L2, 23.8, 25.4, -PI / 2, z);
  desk(b.at(20.0, z, 27.75), 2.2, 0.95); put3d(G.L2, 'modern_arm_chair_01', 20.0, z, 28.65, PI);
  put3d(G.L2, 'book_encyclopedia_set_01', 19.3, z + 0.76 / SC, 27.6, PI + 0.1, { s: 0.6 });
  P2.rug(b.at(19.6, z, 24.4), 4.2, 3.6, 'rugB');
  put3d(G.L2, 'sofa_02', 17.6, z, 24.4, PI / 2, { s: 1.2 });
  put3d(G.L2, 'modern_coffee_table_01', 19.3, z, 24.4, 0, { s: 1.05 }); put3d(G.L2, 'horse_statue_01', 19.3, z + 0.39 / SC, 24.15, 0.6, { s: 1.4 });
  put3d(G.L2, 'mid_century_lounge_chair', 21.15, z, 23.45, -PI / 2 - 0.45); put3d(G.L2, 'mid_century_lounge_chair', 21.15, z, 25.35, -PI / 2 + 0.45);
  put3d(G.L2, 'Ottoman_01', 21.4, z, 22.0, 0.2);
  put3d(G.L2, 'potted_plant_01', 17.35, z, 21.75, 0.4, { s: 1.4 }); put3d(G.L2, 'potted_plant_02', 17.57, z, 28.77, 0, { s: 1.3 });
  for (const zz of [23.3, 27.1]) put3d(G.L2, 'modern_ceiling_lamp_01', 20.0, C2 - 1.17 * 1.1 / SC, zz, 0, { s: 1.1, emissive: 'globe' });
}

// Левое крыло: бар с винной стенкой, бильярд, мягкая зона с ТВ
function buildLounge(a, wr) {
  const y = FL1;
  // бар
  P2.backBar(a.at(-3.06, y, 0.23), 4.2, 2.9);
  for (let k = 0; k < 3; k++) for (const ox of [-1.55, -0.35, 0.85]) put3d(G.L1, 'wine_bottles_01', -3.06 + ox / SC, y + (1.27 + k * 0.4) / SC, 0.23 + 0.17 / SC, 0, { s: 1 });
  for (const ox of [-1.2, -0.9, 1.4]) put3d(G.L1, 'ceramic_vase_04', -3.06 + ox / SC, y + 0.94 / SC, 0.23 + 0.3 / SC, 0, { s: 0.7 });
  P2.bar(a.at(-3.06, y, 2.55), 3.6);
  put3d(G.L1, 'wine_bottles_01', -2.4, y + 1.1 / SC, 2.6, 0.3, { s: 1 }); put3d(G.L1, 'brass_candleholders', -3.9, y + 1.1 / SC, 2.62, 0, { s: 0.3 });
  for (const x of [-4.45, -3.6, -2.75, -1.9]) put3d(G.L1, 'bar_chair_round_01', x, y, 3.45, PI);
  for (const x of [-4.25, -3.06, -1.87]) P2.pendantGlobe(wr.at(x, WING - 0.12, 2.62), 0, 2.15, 0.15);
  put3d(G.L1, 'potted_plant_01', -5.15, y, 5.9, 0.6, { s: 1.4 });
  put3d(G.L1, 'fancy_picture_frame_01', -5.69, y + 2.0, 4.4, PI / 2, { s: 2.2 });
  // ореховые панели: стена у бильярда и торец бара
  for (const [zc, w] of [[10.1, 7.2]]) { const pw = a.at(-5.7, y, zc, PI / 2); P2.panel(pw, 'walnutD', w, 4.4); for (let k = -3; k <= 3; k++) pw.box('brass', 0.012, 4.4, 0.012, k * w / 7, 0, 0.032); }
  // бильярд
  P2.rug(a.at(-2.2, y, 10.4, PI / 2), 5.0, 3.6, 'rugC');
  P2.billiard(a.at(-2.2, y, 10.4, PI / 2));
  P2.linear(wr.at(-2.2, WING - 0.12, 10.4, PI / 2), 2.3, 0, 2.75);
  const cue = a.at(-5.665, y, 10.4, PI / 2); cue.box('walnutD', 1.1, 1.7, 0.04, 0, 0.55, 0.02);
  for (let i = 0; i < 7; i++) { const x = -0.42 + i * 0.14; cue.seg('walnut', [x, 0.6, 0.07], [x, 2.05, 0.07], 0.015, 0.007, 6); }
  for (const zz of [7.6, 13.2]) put3d(G.L1, 'SheenChair', -5.1, y, zz, PI / 2, CREAM);
  put3d(G.L1, 'side_table_tall_01', -5.25, y, 12.4, 0); put3d(G.L1, 'wine_bottles_01', -5.32, y + 0.76 / SC, 12.4, -0.3, { s: 0.6 });
  // мягкая зона
  P2.rug(a.at(-3.1, y, 16.9), 4.6, 5.0, 'rugB');
  P2.tvWall(a.at(-5.67, y, 16.9, PI / 2), 4.6, 3.2, 2.3);
  put3d(G.L1, 'GlamVelvetSofa', -1.25, y, 16.9, -PI / 2, { ...SOFA, s: 1.2 });
  put3d(G.L1, 'modern_arm_chair_01', -3.3, y, 14.45, 0); put3d(G.L1, 'modern_arm_chair_01', -3.3, y, 19.35, PI);
  put3d(G.L1, 'coffee_table_round_01', -3.1, y, 16.9, 0); put3d(G.L1, 'tea_set_01', -3.2, y + 0.49 / SC, 17.0, 1.2, { s: 0.6 });
  put3d(G.L1, 'potted_plant_01', 1.15, y, 20.0, 2.8, { s: 1.4 }); put3d(G.L1, 'potted_plant_02', 1.2, y, 7.2, 0, { s: 1.3 });
  put3d(G.L1, 'fancy_picture_frame_01', -2.6, y + 2.0, 20.49, PI, { s: 2.4 });
  for (const zz of [15.4, 18.4]) put3d(G.wingRoof, 'modern_ceiling_lamp_01', -3.1, WING - 0.12 - 1.17 / SC, zz, 0, { emissive: 'globe' });
}

// Скрытая подсветка потолков в комнатах
function buildCeilings() {
  for (const [g,y,x0,z0,z1] of [[G.L2,C1,25.7,12.7,15.1],[G.L2,C1,25.7,21.4,23.7],[G.L3,C2,26.6,21.2,24.04]]) cove(g,x0,z0,31.3,z1,y,.26);
  cove(G.L3,24.12,7.4,26,15.2,C2,.23);
  for (const r of [[24.2, 7.1, 31.3, 12.5], [24.2, 23.9, 31.3, 29.5], [16.85, 0.2, 23.8, 7.2], [19.5, 21.1, 23.8, 29.5]]) cove(G.L2, ...r, C1);
  for (const r of [[26.8, 0.2, 33.5, 6.6], [16.85, 0.2, 22.76, 7.2], [24.2, 24.24, 31.3, 29.5], [16.85, 21.2, 23.8, 29.5], [16.85, 7.3, 23.9, 21.0]]) cove(G.L3, ...r, C2);
  cove(G.wingRoof, -5.7, 0.2, -0.43, 6.45, WING - 0.12); cove(G.wingRoof, -5.7, 6.68, 1.7, 20.5, WING - 0.12);
}

// Самшит: подстриженная живая изгородь и шары
function hedgeG(x0, z0, x1, z1, h) { const w = x1 - x0, d = z1 - z0, g = rboxG(w, h, d, Math.min(0.14, w / 2 - 0.01, d / 2 - 0.01)); g.translate((x0 + x1) / 2, h / 2, (z0 + z1) / 2); return g; }
function bushG(r, x, y, z, k = 0.12) {
  const g = new THREE.IcosahedronGeometry(r, lite ? 1 : 2), p = g.attributes.position, v = new THREE.Vector3();
  for (let i = 0; i < p.count; i++) { v.fromBufferAttribute(p, i); const n = 1 + k * (Math.sin(v.x * 9.1 + v.y * 4.3) * Math.sin(v.z * 7.7 - v.y * 5.1)); v.multiplyScalar(n); v.y *= 0.92; p.setXYZ(i, v.x + x, v.y + y, v.z + z); }
  g.computeVertexNormals(); return g;
}
// Кипарис: узкий колонновидный силуэт с неровной кромкой
function cypressG(h, r, x, z) {
  const pts = []; for (let i = 0; i <= 16; i++) { const t = i / 16, up = Math.sin(Math.min(1, t / 0.2) * PI / 2), dn = 1 - Math.pow(Math.max(0, t - 0.2) / 0.8, 2.45); pts.push(new THREE.Vector2(r * (0.05 + 0.95 * up * Math.sqrt(dn)), 0.35 + (h - 0.35) * t)); }
  const g = new THREE.LatheGeometry(pts, lite ? 8 : 14), p = g.attributes.position, v = new THREE.Vector3(), ph = R(0, 6);
  for (let i = 0; i < p.count; i++) { v.fromBufferAttribute(p, i); const a = Math.atan2(v.z, v.x), k = 1 + 0.13 * Math.sin(a * 5 + v.y * 2.1 + ph) + 0.09 * Math.sin(a * 11 - v.y * 4.3) + .08*Math.sin(16*a+v.y*17); p.setXYZ(i, v.x * k + x, v.y, v.z * k + z); }
  g.computeVertexNormals(); return g;
}
// Парадная группа. Внешняя нормаль дворового фасада направлена к -X.
function exteriorDetail() {
  const door=new Asm(G.L1).at(16.48,FL1,18.21,-PI/2);
  for (const sign of [-1,1]) {
    // Остеклённая стальная створка с мелкой расстекловкой
    const d=door.at(sign*.555,0,0);
    d.box('frame',1.1,.16,.09); d.box('frame',1.1,.11,.09,0,2.78);
    for (const sx of [-1,1]) d.box('frame',.09,2.89,.09,sx*.505);
    for (const y of [.62,1.16,1.7,2.24]) d.box('frame',.94,.035,.05,0,y);
    d.box('frame',.035,2.62,.05,0,.16);
    const gl=new THREE.PlaneGeometry(.94,2.62); gl.translate(0,1.47,0); d.put('glass',gl);
    d.box('brassD',.03,1.05,.04,-sign*.41,.9,.075); d.box('brassD',.03,1.05,.04,-sign*.41,.9,-.075);
    const base=door.at(sign*2.15,0,.49);
    base.box('stucco',.52,3.54,.18);
    base.box('trim',.68,.22,.33);
    base.box('trim',.6,.105,.26,0,.22);
    base.box('trim',.62,.12,.28,0,3.29);
    base.box('trim',.71,.105,.32,0,3.41);
    // каменная рама двери
    door.box('trim',.2,3.06,.34,sign*1.21,0,.08);
    door.box('trim',.215,3.31,.45,sign*1.75,0,.28);
    // Парные квадратные кашпо с шарами самшита у входа
    const tub=new Asm(G.site).at(15.06,FL1,18.21+sign*2.63);
    tub.rbox('black',.62,.6,.62,0,0,0,.03); tub.box('soil',.54,.02,.54,0,.57);
    add(G.site,'hedge',bushG(.36,15.06,FL1+.95,18.21+sign*2.63));
  }
  door.box('trim',2.62,.22,.36,0,2.9,.08);
  for(const [w,h,d,y] of [[4.92,.17,.43,3.53],[5.16,.1,.54,3.70],[5.3,.09,.63,3.80]]) door.box('trim',w,h,d,0,y,.49);
  // Тонкие импосты в арочной фрамуге, архивольт и замковый камень.
  const crown=new Asm(G.L2).at(16.03,6.36,18.21,-PI/2);
  for(const t of [PI/4,PI/2,PI*.75]) crown.seg('frame',[.33*Math.cos(t),.33*Math.sin(t),-.565],[1.68*Math.cos(t),1.68*Math.sin(t),-.565],.022,.022);
  const fan=new THREE.TorusGeometry(.33,.031,6,24,PI); fan.translate(0,0,-.565);crown.put('frame',fan);
  crown.box('trim',.32,.42,.24,0,1.58,.04);
  for (const [a,b] of [[6.51,7.88],[12.52,15.05],[21.38,23.89],[28.57,29.88]]) {
    cornice([16.4,a],[16.4,b],HOUSE_IN,G.L2,[[4.28,4.52,.118],[4.52,4.62,.16],[4.62,4.68,.1]]);
  }
  // Наличники с базами, капителью и узкой теневой кромкой под карнизом.
  for(const z of [7.03,13.46,22.96,29.36]) {
    for(const [g,f,h] of [[G.L1,FL1,3.77],[G.L2,4.7,4.06]]) {
      const a=new Asm(g).at(16.29,f,z,-PI/2);
      a.box('stucco',.62,h,.11);
      a.box('trim',.78,.145,.22);
      a.box('trim',.71,.08,.2,0,.15);
      a.box('trim',.74,.135,.18,0,h-.23);
      a.box('trim',.82,.095,.24,0,h-.095);
    }
  }
  for(const z of [3.15,7.15,11.15,15.15,19.15,23.15,27.15]) {
    const a=new Asm(G.L1).at(-6.15,0,z,-PI/2);
    a.box('stucco',.46,4.39,.18); a.box('trim',.56,.18,.27,0,4.16); a.box('plinth',.54,.41,.26);
  }
  for(const z of [7.03,13.46,22.96,29.36]) graze(16.17,z,-PI/2,.7,1.34,3.27);
  for(const z of [15.52,20.9]) graze(15.96,z,-PI/2,.49,1.24,2.84);
  for(const x of [2.62,5.3,8.2,10.9,13.7,16.18]) graze(x,6.47,0,FL1+.03,.87,3.36);
  for(const z of [7.47,11.39,15.09,19.01,21.99,25.5,29.05]) graze(2.17,z,PI/2,FL1+.03,1.2,3.5);
  for (const z of [3.15,7.15,11.15,15.15,19.15,23.15,27.15]) graze(-6.29,z,-PI/2,.12,1.45,3.34);
  // южный глухой торец и уличная ось: свет на пилястры
  if (planOpenings) {
    for (const x of [16.85,20.525,24.075,27.625,31.3]) graze(x,30.07,0,.4,1.3,4.6);
    for (const z of [12.625,22.775]) graze(31.87,z,PI/2,FL1+.03,1.3,4.6);
  }
  graze(31.87,29.5,PI/2,FL1+.03,1.3,4.6);
}
// Веерные пятна света на камне. Смещение на миллиметры сохраняет
// окклюзию простенками и исключает пересечения с подоконниками.
function graze(x,z,ry,y=0.07,w=1.6,h=3.1) {
  const a=new Asm(G.glow).at(x,y,z,ry);
  lightPatch(a,'uplight',0,h*.5,.014,w,h);
  lightPatch(a,'gardenLamp',0,.02,.22,.77,.94,-PI/2);
  a.cyl('lamp',.055,.065,.028,0,0,.12,8);
}

// ======================= САД И УЛИЦА ПО ЭКСТЕРЬЕРНОМУ ПРОЕКТУ =======================
const PATH_X0 = 10.8, PATH_X1 = 13.2;          // аллея от крытой террасы к воротам-павильону
const WALL_H = 2.7;                            // ограда: 2,7 м, столбы 3,15 м с шарами
const cyp = (x, z, h = R(3.35, 4.9), y = 0) => { const q = cypressG(h, R(.42, .58), x, z); q.translate(0, y, 0); add(G.site, 'cypress', q); add(G.site, 'trunk', boxG(0.14, 0.6, 0.14, x, y, z)); };
const ballBush = (x, z, r, y = .012, mat = 'hedge') => { add(G.site, mat, bushG(r, x, y + r * .82, z, mat === 'bloom' ? .2 : .08)); lightPatch(new Asm(G.site), 'contact', x, y + .006, z, 3.1 * r, 3.1 * r, -PI / 2); };
const hydrangea = (x, z, r = R(.4, .58), y = .012) => add(G.site, 'bloom', bushG(r, x, y + r * .62, z, .24));
// Чёрный садовый фонарь-столбик
function lanternPost(x, z, y = .035) {
  const a = new Asm(G.site).at(x, y, z), l = new Asm(G.glow).at(x, y, z);
  a.box('black', .16, .07, .16); a.cyl('black', .028, .036, .72, 0, .07, 0, 8);
  a.box('black', .17, .025, .17, 0, .79); l.box('lamp', .1, .16, .1, 0, .815);
  for (const dx of [-1, 1]) for (const dz of [-1, 1]) a.box('black', .014, .18, .014, dx * .066, .81, dz * .066);
  a.cyl('black', .012, .11, .07, 0, .99, 0, 4); a.ball('black', .022, 0, 1.08, 0, 0);
  lightPatch(l, 'gardenLamp', 0, .006, 0, 1.7, 1.6, -PI / 2);
}
// Кованый стул с кремовой подушкой (ориентирован лицом к +z)
function ironChair(a, lounge = false) {
  const w = lounge ? .7 : .5, d = lounge ? .74 : .5, sh = lounge ? .36 : .44, bk = lounge ? .48 : .5;
  for (const sx of [-1, 1]) {
    const x = sx * w / 2;
    a.seg('black', [x, 0, d / 2 - .02], [x, sh, d / 2 - .02], .013, .013, 6);
    a.seg('black', [x, 0, -d / 2], [x, sh, -d / 2 + .04], .013, .013, 6);
    a.seg('black', [x, sh, -d / 2 + .04], [x, sh + bk, -d / 2 - .08], .013, .013, 6);
    a.seg('black', [x, sh, d / 2 - .02], [x, sh + .22, d / 2 - .02], .012, .012, 6);
    a.seg('black', [x, sh + .22, d / 2 - .02], [x, sh + .24, -d / 2 - .02], .014, .014, 6);
  }
  a.seg('black', [-w / 2, sh, d / 2 - .02], [w / 2, sh, d / 2 - .02], .012, .012, 6);
  a.seg('black', [-w / 2, sh + bk, -d / 2 - .08], [w / 2, sh + bk, -d / 2 - .08], .014, .014, 6);
  a.seg('black', [-w / 2, sh + .04, -d / 2 + .03], [w / 2, sh + bk - .04, -d / 2 - .07], .009, .009, 5);
  a.seg('black', [w / 2, sh + .04, -d / 2 + .03], [-w / 2, sh + bk - .04, -d / 2 - .07], .009, .009, 5);
  a.rbox('linen', w - .05, .1, d - .06, 0, sh, .01, .04);
  a.at(0, sh + .1, -d / 2 + .03, 0, -.2).rbox('linen', w - .07, bk - .1, .09, 0, 0, 0, .04);
}
// Круглый столик с белой скатертью и пара кованых стульев
function bistro(x, z, y, ry = 0) {
  const a = new Asm(G.site).at(x, y, z, ry);
  a.cyl('linen', .44, .5, .7, 0, .02, 0, 28); a.cyl('linen', .45, .45, .035, 0, .7, 0, 28);
  a.cyl('ceramic', .045, .035, .13, 0, .735, 0, 12); a.ball('bloom', .09, 0, .9, 0, 1);
  for (const sx of [-1, 1]) ironChair(a.at(sx * .82, 0, 0, -sx * PI / 2));
}
// Берёза в несколько стволов или лёгкое дерево с мелкой светлой листвой
function airyTree(x, z, h = 6.5, stems = 3, leaf = 'foliageY', bark = 'birch', y = .012) {
  const a = new Asm(G.site);
  for (let k = 0; k < stems; k++) {
    const ang = k / stems * PI * 2 + R(-.5, .5), lean = stems > 1 ? R(.07, .13) : R(0, .03), hh = h * R(.84, 1);
    const b0 = [x + Math.cos(ang) * .09, y, z + Math.sin(ang) * .09];
    const b1 = [x + Math.cos(ang) * hh * lean * .45, y + hh * .45, z + Math.sin(ang) * hh * lean * .45];
    const b2 = [x + Math.cos(ang) * hh * lean, y + hh, z + Math.sin(ang) * hh * lean];
    const r0 = stems > 1 ? .075 : .11;
    a.seg(bark, b0, b1, r0, r0 * .8, 8); a.seg(bark, b1, b2, r0 * .8, .018, 7);
    const n = (lite ? 16 : 30) * (stems > 1 ? 1 : 1.6);
    for (let i = 0; i < n; i++) {
      const t = R(.38, 1), cy = y + hh * t, spread = (1 - Math.abs(t - .7) * 1.7) * h * (stems > 1 ? .17 : .26) + .3;
      const cx = b0[0] + (b2[0] - b0[0]) * t, cz = b0[2] + (b2[2] - b0[2]) * t;
      const aa = rnd() * PI * 2, rr = spread * Math.sqrt(rnd()), px = cx + Math.cos(aa) * rr, pz = cz + Math.sin(aa) * rr;
      if (i % 3 === 0) a.seg(bark, [cx, cy - .35, cz], [px, cy, pz], .02, .007, 4);
      const sz = R(.85, 1.3);
      a.leaf(leaf, px, cy - sz * .5, pz, rnd() * PI * 2, R(-.6, .6), R(-.45, .45), sz, sz);
    }
  }
}
// Приподнятый прямоугольный фонтан из светлого камня
function basin(x0, z0, x1, z1, y = .035, h = .48) {
  add(G.site, 'trim', slab(rect(x0, z0, x1, z1), y, h, [rect(x0 + .16, z0 + .16, x1 - .16, z1 - .16)]));
  add(G.site, 'trim', slab(rect(x0 - .06, z0 - .06, x1 + .06, z1 + .06), y + h, .07, [rect(x0 + .13, z0 + .13, x1 - .13, z1 - .13)]));
  add(G.site, 'poolB', flat(rect(x0 + .16, z0 + .16, x1 - .16, z1 - .16), y + .04));
  // гладь, струи и пена — в блок воды (Френель, отражение, частицы)
  WATER.y = y + h - .08; WATER.rects.push(rect(x0 + .16, z0 + .16, x1 - .16, z1 - .16));
  const a = new Asm(G.site), cx = (x0 + x1) / 2, cz = (z0 + z1) / 2, along = x1 - x0 > z1 - z0;
  for (const d of [-.6, 0, .6]) {
    const jx = cx + (along ? d : 0), jz = cz + (along ? 0 : d);
    a.cyl('bronze', .02, .03, .05, jx, WATER.y - .04, jz, 10); WATER.jets.push([jx, jz, d ? .3 : .62]);
  }
  lightPatch(new Asm(G.glow), 'poolLight', cx, y + h - .07, cz, (x1 - x0) * .9, (z1 - z0) * .9, -PI / 2);
}
// Арка с плетистыми розами поперёк дорожки (дорожка идёт вдоль x)
function roseArch(x, z, span = 1.8) {
  const a = new Asm(G.site).at(x, 0, z), r = span / 2, leg = 1.7;
  for (const dx of [-.32, .32]) {
    for (const s of [-1, 1]) a.seg('black', [dx, 0, s * r], [dx, leg, s * r], .022, .022, 6);
    const hoop = new THREE.TorusGeometry(r, .022, 6, 26, PI); hoop.rotateY(PI / 2); hoop.translate(dx, leg, 0); a.put('black', hoop);
  }
  for (let i = 0; i <= 10; i++) { const t = i / 10 * PI, yy = leg + Math.sin(t) * r, zz = Math.cos(t) * r; a.seg('black', [-.32, yy, zz], [.32, yy, zz], .011, .011, 5); }
  for (let i = 0; i < (lite ? 18 : 34); i++) {
    const u = rnd(), side = rnd() < .5 ? -1 : 1;
    let yy, zz; if (u < .55) { yy = R(.2, leg); zz = side * r; } else { const t = R(0, PI); yy = leg + Math.sin(t) * r; zz = Math.cos(t) * r; }
    add(G.site, rnd() < .55 ? 'bloom' : 'hedge', bushG(R(.13, .24), x + R(-.38, .38), yy, z + zz + R(-.08, .08), .25));
  }
}
// Каменная клумба вдоль улицы: кипарисы, шары самшита, белые розы, подсветка
function planterBed(x0, z0, x1, z1, opts = {}) {
  const H = .38, T = .14, along = x1 - x0 > z1 - z0, L = along ? x1 - x0 : z1 - z0, depth = along ? z1 - z0 : x1 - x0;
  add(G.site, 'granite', slab(rect(x0, z0, x1, z1), 0, H, [rect(x0 + T, z0 + T, x1 - T, z1 - T)]));
  add(G.site, 'soil', flat(rect(x0 + T, z0 + T, x1 - T, z1 - T), H - .05));
  const at = (u, v) => along ? [x0 + u, opts.flip ? z1 - v : z0 + v] : [opts.flip ? x1 - v : x0 + v, z0 + u];
  const n = Math.max(1, Math.round(L / (opts.step || 2.8)));
  for (let i = 0; i < n; i++) {
    const u = (i + .5) * L / n, [cx, cz] = at(u, depth * .42);
    if (!opts.noCypress) cyp(cx, cz, R(3.3, 4.2), H - .05);
    const [lx, lz] = at(u, depth * .8);
    const sp = new Asm(G.glow).at(lx, H - .04, lz); sp.cyl('lamp', .045, .055, .04, 0, 0, 0, 8); lightPatch(sp, 'gardenLamp', 0, .012, 0, .9, .9, -PI / 2);
    for (const du of [-.3, .3]) { const [bx, bz] = at(u + du * L / n, depth * R(.38, .5)); ballBush(bx, bz, R(.26, .34), H - .05); }
    for (let k = 0; k < 3; k++) { const [rx, rz] = at(u + R(-.45, .45) * L / n, depth * R(.66, .78)); ballBush(rx, rz, R(.2, .27), H - .05, 'bloom'); }
  }
}
// Каменный столб ограды с шаром
function pier(x, z, h = 3.15) {
  const a = new Asm(G.site).at(x, 0, z);
  a.box('plinth', .74, .38, .52); a.box('stucco', .62, h - .38, .44, 0, .38);
  a.box('trim', .7, .08, .52, 0, h - .32); a.box('trim', .76, .14, .58, 0, h - .24); a.box('trim', .7, .1, .52, 0, h - .1);
  a.cyl('trim', .07, .11, .12, 0, h, 0, 12); a.ball('trim', .16, 0, h + .27, 0, 2);
}
// Оштукатуренная ограда с карнизом, цоколем и филёнками на уличной стороне
function fenceWall(a, b, inside, t, ops = [], piers = []) {
  const W = facade({ a, b, t, inside, bands: [[0, WALL_H, G.site, 'trim']], mat: 'stucco', inner: 'stucco', glass: true, openings: ops });
  const cap = prep(boxG(W.L + .1, .1, t + .14, W.L / 2, WALL_H, t / 2)); cap.applyMatrix4(W.m); add(G.site, 'trim', cap);
  const cap2 = prep(boxG(W.L + .1, .06, t + .06, W.L / 2, WALL_H + .1, t / 2)); cap2.applyMatrix4(W.m); add(G.site, 'trim', cap2);
  const cuts = [0, ...W.openings.flatMap(o => [o.s0, o.s1]), W.L];
  for (let i = 0; i < cuts.length; i += 2) if (cuts[i + 1] - cuts[i] > .05) for (const side of [-.03, t + .03]) {
    const g = prep(boxG(cuts[i + 1] - cuts[i], .36, .06, (cuts[i] + cuts[i + 1]) / 2, 0, side)); g.applyMatrix4(W.m); add(G.site, 'plinth', g);
  }
  // филёнки между столбами на внешней стороне
  const stops = [0, ...piers, W.L].sort((p, q) => p - q);
  for (let i = 0; i + 1 < stops.length; i++) {
    let s0 = stops[i] + .55, s1 = stops[i + 1] - .55;
    if (W.openings.some(o => o.s1 > s0 - .3 && o.s0 < s1 + .3) || s1 - s0 < .8) continue;
    const k = new Asm(G.site, W.m.clone());
    for (const y of [.62, 2.25]) k.box('trim', s1 - s0, .045, .04, (s0 + s1) / 2, y, -.02);
    for (const u of [s0, s1]) k.box('trim', .045, 1.675, .04, u, .62, -.02);
  }
  return W;
}

// Двор: аллея с ромбами, площадка с двумя фонтанами у портала,
// поперечная ось к террасе левого крыла, партеры с самшитом и гортензиями.
function courtyard() {
  const g = G.site;
  add(g, 'lawn', flat(rect(2.15, 6.45, 16.4, 29.95), .012));
  // Подиум вдоль крытой террасы, дома и левого крыла: гранит, сверху — мощение с ромбами
  const POD = [[2.15, 6.45], [16.4, 6.45], [16.4, 29.5], [14.4, 29.5], [14.4, 9.3], [4.15, 9.3], [4.15, 29.65], [2.15, 29.65]];
  add(g, 'granite', slab(POD, 0, FL1 - .012)); add(g, 'diamond', flat(POD, FL1 - .01));
  for (let i = 0; i < 3; i++) {
    add(g, 'granite', slab(rect(13.5 + i * .3, 15.0, 14.4, 21.4), 0, .15 * (i + 1)));
    add(g, 'granite', slab(rect(PATH_X0, 9.3 + .3 * (2 - i), PATH_X1, 9.3 + .3 * (3 - i)), 0, .15 * (i + 1)));
    add(g, 'granite', slab(rect(4.15 + .3 * (2 - i), 17.2, 4.15 + .3 * (3 - i), 19.2), 0, .15 * (i + 1)));
  }
  // Аллея и площадка у портала
  const pave = (x0, z0, x1, z1) => add(g, 'diamond', slab(rect(x0, z0, x1, z1), 0, .035));
  pave(PATH_X0, 10.2, PATH_X1, 29.65); pave(8.2, 14.6, PATH_X0, 21.8); pave(PATH_X1, 14.6, 13.5, 21.8);
  for (const [x0, x1] of [[PATH_X0 - .12, PATH_X0], [PATH_X1, PATH_X1 + .12]]) for (const [z0, z1] of [[10.2, 14.6], [21.8, 29.65]]) add(g, 'graniteD', boxG(x1 - x0, .045, z1 - z0, (x0 + x1) / 2, 0, (z0 + z1) / 2));
  for (const z of [14.6, 21.8]) add(g, 'graniteD', boxG(5.42, .045, .12, 10.85, 0, z + (z < 18 ? -.06 : .06)));
  add(g, 'graniteD', boxG(.12, .045, 7.32, 8.14, 0, 18.2));
  basin(8.55, 14.95, 10.65, 15.95); basin(8.55, 20.45, 10.65, 21.45);
  // Поперечная ось: газон, шаги-камни и арка с розами
  for (const [x, r] of [[7.75, .36], [7.0, .33], [6.25, .37], [5.5, .34]]) { const st = new THREE.CylinderGeometry(r, r * 1.05, .05, 9); st.scale(1.25, 1, .85); st.rotateY(R(-.4, .4)); st.translate(x, .03, 18.2 + R(-.08, .08)); add(g, 'plinth', st); }
  roseArch(6.6, 18.2);
  // Партеры: низкий бордюр из самшита, гортензии вдоль аллеи, деревья
  const ring = (x0, z0, x1, z1) => { const t = .3, h = .38; for (const r of [[x0, z0, x1, z0 + t], [x0, z1 - t, x1, z1], [x0, z0 + t, x0 + t, z1 - t], [x1 - t, z0 + t, x1, z1 - t]]) add(g, 'hedge', hedgeG(...r, h)); };
  ring(4.3, 9.45, 10.3, 14.35); ring(4.3, 22.05, 10.3, 29.45);
  for (let z = 10.0; z < 14.0; z += .78) hydrangea(9.72, z);
  for (let z = 22.6; z < 29.0; z += .78) hydrangea(9.72, z);
  for (let x = 5.0; x < 9.3; x += .8) { hydrangea(x, 28.85); hydrangea(x, 10.0, R(.36, .48)); }
  for (const [x, z, r] of [[5.0, 13.6, .5], [6.7, 13.7, .42], [8.6, 11.4, .55], [5.1, 22.8, .52], [8.5, 23.0, .46], [6.6, 27.4, .4]]) ballBush(x, z, r);
  airyTree(6.3, 11.6, 7.2, 3); airyTree(8.5, 27.7, 6.6, 3); airyTree(9.0, 10.7, 4.4, 1, 'foliage', 'trunk');
  put3d(g, 'island_tree_02', 7.1, 0, 24.6, .6, { s: 1.05, env: 0.6 });
  // Узкие грядки вдоль фасада: кипарисы у пилястр, гортензии, шары
  for (const z of [13.46, 22.96, 29.0]) cyp(13.85, z, R(4.2, 4.9));
  for (const [z0, z1] of [[10.4, 13.0], [23.5, 28.6]]) for (let z = z0; z < z1; z += .75) hydrangea(13.8, z, R(.34, .44));
  for (const z of [14.15, 22.25]) ballBush(13.85, z, .3);
  // Кромка поперечного газона: гортензии по углам, белые розы
  for (const [x, z] of [[5.4, 15.0], [7.8, 15.1], [5.4, 21.4], [7.8, 21.3]]) hydrangea(x, z, .5);
  for (const [x, z] of [[4.7, 16.3], [4.7, 20.1], [8.0, 16.5], [8.0, 19.9]]) ballBush(x, z, .28, .012, 'bloom');
  // Фонари вдоль аллеи и по углам площадки
  for (const z of [10.9, 13.9, 22.5, 25.5, 28.5]) { lanternPost(PATH_X0 - .3, z); lanternPost(PATH_X1 + .3, z); }
  for (const [x, z] of [[8.35, 14.45], [8.35, 21.95]]) lanternPost(x, z, .012);
  // Шары самшита в чёрных кашпо у ступеней
  for (const [x, y, z] of [[PATH_X0 - .45, FL1, 8.85], [PATH_X1 + .45, FL1, 8.85], [13.95, .035, 14.85], [13.95, .035, 21.55]]) {
    const t = new Asm(g).at(x, y, z); t.rbox('black', .56, .52, .56, 0, 0, 0, .03); t.box('soil', .48, .02, .48, 0, .5);
    add(g, 'hedge', bushG(.32, x, y + .82, z));
  }
  // Мебель: стол со скатертью на террасе и шезлонги у левого крыла
  bistro(5.6, 7.9, FL1, .15);
  for (const z of [12.1, 13.7]) ironChair(new Asm(G.site).at(3.15, FL1, z, PI / 2), true);
  { const t = new Asm(G.site).at(3.15, FL1, 12.9); t.cyl('black', .2, .2, .03, 0, .5, 0, 20); t.cyl('black', .015, .015, .5, 0, 0, 0, 6); t.cyl('black', .14, .14, .02, 0, 0, 0, 16); }
}

function buildGarden() {
  const g = G.site;
  courtyard();
  // Кипарисы вдоль глухих наружных стен (гравийная полоса) — запад и север
  add(g, 'gravel', flat(rect(-8.2, -2.3, -6.4, 29.9), 0.035)); for (const z of [0.4, 4.2, 8.0, 11.8, 15.88, 18.18, 23.2, 27.0]) cyp(-7.3, z);
  add(g, 'gravel', flat(rect(-6.4, -2.3, 33.95, -0.5), 0.035)); for (let x = -4.0; x < 33.5; x += 4.2) cyp(x, -1.4);
  // Настенные фонари: двор, портал, терраса, крыло, гараж
  const L = (x, yy, z, ry) => put3d(g, 'street_lamp_02', x, yy, z, ry, { s: 0.7, emissive: 'glass' });
  for (const z of [13.46, 22.96]) L(16.22, FL1 + 2.6, z, -PI / 2);
  for (const z of [15.75, 20.67]) L(15.86, FL1 + 2.3, z, -PI / 2);
  for (const x of [5.3, 8.2, 10.9, 13.7]) L(x, FL1 + 2.55, 6.47, 0);
  for (const z of [7.45, 11.39, 15.09, 19.0]) L(2.17, FL1 + 2.5, z, PI / 2);
  for (const z of [0.55, 6.55]) L(33.97, 2.6, z, PI / 2);
  // павильон ворот: фонари снаружи и со стороны двора
  for (const x of [10.86, 13.14]) { L(x, 2.3, 30.37, 0); L(x, 2.3, 29.43, PI); }
  for (const z of [11.95, 13.95]) L(34.25, 2.1, z, PI / 2);
  // Уличная терраса вдоль восточного фасада
  for (const zz of [8.7, 26.15]) { put3d(g, 'ArmChair_01', 32.95, FL1, zz - 0.75, -PI / 2); put3d(g, 'ArmChair_01', 32.95, FL1, zz + 0.75, -PI / 2); put3d(g, 'side_table_tall_01', 33.25, FL1, zz, 0); }
}

// Ворота-павильон в южной ограде: арка с бронзовыми створками, карниз, парапет
function gatePavilion() {
  const X0 = 10.55, X1 = 13.45, Z0 = 29.45, Z1 = 30.35, H = 4.05, cx = (X0 + X1) / 2, cz = (Z0 + Z1) / 2;
  const IN = [cx, Z0 - 2];
  facade({ a: [X0, Z1], b: [X1, Z1], t: Z1 - Z0, inside: IN, bands: [[0, H, G.site, 'trim']], mat: 'stucco', inner: 'stucco', glass: true, openings: [{ s0: .6, s1: 2.3, yb: 0, yt: 3.05, arch: true, kind: 'open', sur: true }] });
  const steps = [[.38, .42, .05, 'plinth'], [H - .46, H - .34, .07], [H - .34, H - .16, .15], [H - .16, H, .24]];
  for (const [a, b, ins] of [[[X0, Z1], [X1, Z1], IN], [[X0, Z0], [X1, Z0], [cx, Z1 + 2]], [[X0, Z0], [X0, Z1], [X1 + 2, cz]], [[X1, Z0], [X1, Z1], [X0 - 2, cz]]]) cornice(a, b, ins, G.site, steps);
  const k = new Asm(G.site);
  for (const z of [Z0 - .03, Z1 + .03]) for (const [x0, x1] of [[X0 - .05, 11.15], [12.85, X1 + .05]]) k.box('plinth', x1 - x0, .38, .06, (x0 + x1) / 2, 0, z);
  add(G.site, 'trim', slab(rect(X0 - .24, Z0 - .24, X1 + .24, Z1 + .24), H, .06));
  add(G.site, 'stucco', slab(rect(X0 - .05, Z0 - .05, X1 + .05, Z1 + .05), H + .06, .3, [rect(X0 + .17, Z0 + .17, X1 - .17, Z1 - .17)]));
  add(G.site, 'trim', slab(rect(X0 - .1, Z0 - .1, X1 + .1, Z1 + .1), H + .36, .06, [rect(X0 + .12, Z0 + .12, X1 - .12, Z1 - .12)]));
  add(G.site, 'membrane', flat(rect(X0 + .17, Z0 + .17, X1 - .17, Z1 - .17), H + .1));
  for (const z of [Z1 + .05, Z0 - .05]) k.box('trim', .34, .44, .1, cx, 2.9, z);
  // бронзовые арочные створки
  const sh = new THREE.Shape(); sh.moveTo(-.85, 0); sh.lineTo(.85, 0); sh.lineTo(.85, 2.2); sh.absarc(0, 2.2, .85, 0, PI, false); sh.lineTo(-.85, 0);
  const dg = new THREE.ExtrudeGeometry(sh, { depth: .07, bevelEnabled: false, curveSegments: 20 }); dg.translate(cx, 0, cz - .035); add(G.site, 'bronze', prep(dg));
  for (let x = -.68; x < .7; x += .17) { const top = 2.2 + Math.sqrt(Math.max(0, .85 * .85 - x * x)) - .1; for (const z of [cz - .04, cz + .04]) k.box('frame', .012, top - .1, .012, cx + x, .08, z); }
  for (const z of [cz - .04, cz + .04]) { k.box('frame', .02, 3.0, .015, cx, .02, z); for (const s of [-1, 1]) k.box('brassD', .03, .7, .03, cx + s * .1, .85, z + Math.sign(z - cz) * .02); }
  add(G.site, 'graniteD', boxG(1.7, .04, Z1 - Z0 + .9, cx, 0, cz + .2));
  // кашпо с самшитом по сторонам ворот на улице
  for (const x of [X0 + .1, X1 - .1]) { const t = new Asm(G.site).at(x, .03, Z1 + .62); t.rbox('black', .56, .56, .56, 0, 0, 0, .03); t.box('soil', .48, .02, .48, 0, .54); add(G.site, 'hedge', bushG(.34, x, .03 + .86, Z1 + .62)); }
}

// Навес-портик над южным гаражом левого крыла: квадратные колонны, антаблемент, мансарда
function portico() {
  const X0 = -6.15, X1 = 0.15, Z0 = 29.95, Z1 = 33.15, EH = 3.3, TOP = 4.05, a = new Asm(G.L1);
  for (const x of [X0 + .3, X1 - .3]) {
    const c = a.at(x, 0, Z1 - .3);
    c.box('plinth', .68, .32, .68); c.box('trim', .6, .1, .6, 0, .32); c.box('stucco', .5, EH - .62, .5, 0, .42);
    c.box('trim', .58, .1, .58, 0, EH - .2); c.box('trim', .66, .1, .66, 0, EH - .1);
    const p = a.at(x, 0, Z0 + .09); p.box('plinth', .6, .32, .2); p.box('stucco', .5, EH - .32, .18, 0, .32); p.box('trim', .6, .12, .22, 0, EH - .12);
  }
  a.box('trim', X1 - X0, TOP - EH, .5, (X0 + X1) / 2, EH, Z1 - .3);
  for (const x of [X0 + .3, X1 - .3]) a.box('trim', .5, TOP - EH, Z1 - Z0 - .3, x, EH, (Z0 + Z1 - .3) / 2);
  a.box('stucco', X1 - X0 + .02, .22, .52, (X0 + X1) / 2, EH + .2, Z1 - .3);
  const sf = flat(rect(X0 + .05, Z0, X1 - .05, Z1 - .05), EH); flipDown(sf); add(G.L1, 'trim', sf);
  const steps = [[TOP - .2, TOP - .1, .1], [TOP - .1, TOP, .2]];
  for (const [p, q, ins] of [[[X0 + .05, Z1 - .05], [X1 - .05, Z1 - .05], [-3, 31]], [[X0 + .05, Z0], [X0 + .05, Z1 - .05], [-3, 31]], [[X1 - .05, Z0], [X1 - .05, Z1 - .05], [-3, 31]]]) cornice(p, q, ins, G.L1, steps);
  const pr = mansard([[X0 - .15, Z0], [X1 + .15, Z0], [X1 + .15, Z1 + .15], [X0 - .15, Z1 + .15]], TOP, .9, .42, G.wingRoof, { skip: [0], curb: 'ridge' });
  add(G.wingRoof, 'membrane', flat(pr.top, pr.yt - .03));
}

// ======================= ПРИРОДА: ПРОЦЕДУРНЫЙ РЕЛЬЕФ, ТРИПЛАНАРНЫЕ ТЕКСТУРЫ, ЛЕС =======================
const NOISE = new SimplexNoise({ random: (() => { let s = 20231; return () => (s = s * 16807 % 2147483647) / 2147483647; })() });
const fbm2 = (x, z, o = 5) => { let v = 0, a = .5, f = 1; for (let i = 0; i < o; i++) { v += a * NOISE.noise(x * f + i * 17.3, z * f - i * 9.1); f *= 2.03; a *= .5; } return v; };
// Гребни: 1 − |шум|, каждая октава усиливается там, где уже есть гребень
const ridged = (x, z, o = 6) => { let v = 0, a = .55, f = 1, w = 1; for (let i = 0; i < o; i++) { let s = 1 - Math.abs(NOISE.noise(x * f + i * 3.7, z * f - i * 5.3)); s *= s * w; w = Math.min(1, s * 1.8); v += a * s; f *= 2.07; a *= .5; } return v; };
const TERR_R = 1000;
// Расстояние до двух улиц, уходящих к горизонту: на запад по z = 38 и на север по x = 41.9
function roadDist(x, z) {
  const dA = x <= 41.9 ? Math.abs(z - 38) : Math.hypot(x - 41.9, z - 38);
  const dB = z <= 38 ? Math.abs(x - 41.9) : Math.hypot(x - 41.9, z - 38);
  return Math.min(dA, dB);
}
// Высота рельефа (метры плана): ровная площадка квартала, луга, предгорья и горная гряда на севере
function terrainH(x, z) {
  const dx = x - 14, dz = z - 15, r = Math.hypot(dx, dz);
  if (r < 88) return -.02;
  const north = .5 + .5 * Math.cos(Math.atan2(dz, dx) + PI / 2);
  let h = ss(88, 330, r) * (fbm2(x * .0047, z * .0047, 4) * .5 + .55) * 18;
  h += ss(260, 720, r) * Math.max(0, fbm2(x * .0021 + 7, z * .0021 - 3, 5) * .5 + .5) * 85;
  h += ss(600, 960, r) * Math.pow(ridged(x * .0013 + 3.3, z * .0013 + 1.1, 4), 1.5) * 290 * (.3 + .7 * north);
  h += ss(800, 990, r) * 70;
  return -.02 + h * ss(9, 34 + r * .35, roadDist(x, z));
}
const TERRAIN_PARS = `uniform sampler2D tGrass, tGrassN, tRock, tRockN; varying vec3 vTP; varying vec3 vTN;
float tHash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float tNoise(vec2 p) { vec2 i = floor(p), f = fract(p); vec2 u = f * f * (3. - 2. * f);
  return mix(mix(tHash(i), tHash(i + vec2(1., 0.)), u.x), mix(tHash(i + vec2(0., 1.)), tHash(i + vec2(1., 1.)), u.x), u.y); }
vec3 triTex(sampler2D t, vec3 p, vec3 w, float s) { return texture2D(t, p.zy * s).rgb * w.x + texture2D(t, p.xz * s).rgb * w.y + texture2D(t, p.xy * s).rgb * w.z; }`;
// Цвет: трава на пологих участках, камень (три проекции) на крутых, снег на вершинах
const TERRAIN_COLOR = `vec3 tN0 = normalize(vTN);
vec3 tW = pow(abs(tN0), vec3(5.)); tW /= tW.x + tW.y + tW.z;
float tD = length(vViewPosition);
float tMac = tNoise(vTP.xz * .011) * .62 + tNoise(vTP.xz * .057) * .38;
vec3 tG = mix(texture2D(tGrass, vTP.xz * .45).rgb, texture2D(tGrass, vTP.xz * .055).rgb, smoothstep(18., 120., tD));
tG *= mix(vec3(.9, 1.4, .7), vec3(1.5, 2.0, .95), tMac);
float tDry = smoothstep(.42, .7, tNoise(vTP.xz * .0065 + 11.) * .7 + tNoise(vTP.xz * .034) * .3);
tG = mix(tG, dot(tG, vec3(.33)) * vec3(2.1, 1.8, 1.05), tDry * .25);
float tSl = 1. - tN0.y;
float tRk = smoothstep(.42, .64, tSl + (tMac - .5) * .25);
vec3 tR = mix(triTex(tRock, vTP, tW, .045), triTex(tRock, vTP, tW, .013), .3) * .62;
float tSn = smoothstep(300., 360., vTP.y + tMac * 60.) * (1. - smoothstep(.5, .75, tSl));
vec3 tC = mix(tG, tR, tRk);
tC = mix(tC, tR * vec3(.9, .82, .7), (1. - tRk) * smoothstep(.15, .3, tSl) * .55);
tC = mix(tC, vec3(.95, .96, .98), tSn);
diffuseColor.rgb *= tC;`;
// Рельеф поверхности: смешение карт нормалей трёх проекций (whiteout), в видовые координаты
const TERRAIN_NORMAL = `{
  float ks = mix(1.1, .35, smoothstep(80., 700., tD));
  vec3 rx = (texture2D(tRockN, vTP.zy * .045).xyz * 2. - 1.) * ks;
  vec3 ry = (texture2D(tRockN, vTP.xz * .045).xyz * 2. - 1.) * ks;
  vec3 rz = (texture2D(tRockN, vTP.xy * .045).xyz * 2. - 1.) * ks;
  vec3 gy = (texture2D(tGrassN, vTP.xz * .45).xyz * 2. - 1.) * ks * .6;
  ry = mix(gy, ry, tRk);
  vec3 wn = normalize(vec3(tN0.x, rx.y + tN0.y, rx.x + tN0.z) * tW.x + vec3(ry.x + tN0.x, tN0.y, ry.y + tN0.z) * tW.y + vec3(rz.x + tN0.x, rz.y + tN0.y, tN0.z) * tW.z);
  normal = normalize(mat3(viewMatrix) * wn);
}`;
function terrainMaterial() {
  // рельеф чуть отодвинут по глубине: дорога и мощение лежат на нём без мерцания даже у горизонта
  const m = new THREE.MeshStandardMaterial({ roughness: .96, envMapIntensity: .45, polygonOffset: true, polygonOffsetFactor: 2, polygonOffsetUnits: 4 });
  m.onBeforeCompile = sh => {
    Object.assign(sh.uniforms, ATM, { tGrass: { value: T.lawn.map }, tGrassN: { value: T.lawn.normalMap }, tRock: { value: T.rock.map }, tRockN: { value: T.rock.normalMap } });
    sh.vertexShader = sh.vertexShader
      .replace('#include <common>', '#include <common>\nvarying vec3 vTP; varying vec3 vTN;')
      .replace('#include <begin_vertex>', '#include <begin_vertex>\nvTP = transformed; vTN = objectNormal;');
    sh.fragmentShader = sh.fragmentShader
      .replace('#include <common>', '#include <common>\n' + TERRAIN_PARS)
      .replace('#include <map_fragment>', TERRAIN_COLOR)
      .replace('#include <normal_fragment_maps>', TERRAIN_NORMAL);
  };
  m.customProgramCacheKey = () => 'terrain-triplanar';
  return m;
}
// Полярная сетка: густо у дома, реже к горизонту
function buildTerrain() {
  const NR = lite ? 90 : 150, NA = lite ? 180 : 320, pos = new Float32Array(((NR + 1) * NA) * 3), idx = [];
  for (let i = 0; i <= NR; i++) {
    const r = i === 0 ? 0 : 60 + (TERR_R - 60) * Math.pow((i - 1) / (NR - 1), 1.35);
    for (let j = 0; j < NA; j++) {
      const a = j / NA * 2 * PI, x = 14 + r * Math.cos(a), z = 15 + r * Math.sin(a), k = (i * NA + j) * 3;
      pos[k] = x; pos[k + 1] = terrainH(x, z); pos[k + 2] = z;
    }
  }
  for (let i = 0; i < NR; i++) for (let j = 0; j < NA; j++) {
    const a = i * NA + j, b = i * NA + (j + 1) % NA, c = (i + 1) * NA + j, d = (i + 1) * NA + (j + 1) % NA;
    idx.push(a, d, c, a, b, d);
  }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(pos, 3)); g.setIndex(idx); g.computeVertexNormals();
  // треугольники должны смотреть вверх
  if (g.attributes.normal.getY(NA * 40) < 0) { for (let t = 0; t < idx.length; t += 3) [idx[t + 1], idx[t + 2]] = [idx[t + 2], idx[t + 1]]; g.setIndex(idx); g.computeVertexNormals(); }
  const m = new THREE.Mesh(g, terrainMaterial()); m.name = 'Рельеф'; m.receiveShadow = true; G.site.add(m);
}
// Лес на склонах: два вида деревьев, тысячи экземпляров за один вызов отрисовки
function buildForest() {
  // вершинные цвета: низ кроны в тени, верх на свету — мягкий объём без лишних источников света
  const shade = (g, y0, y1, dark, light, j = .08) => { const p = g.attributes.position, c = new Float32Array(p.count * 3);
    for (let i = 0; i < p.count; i++) { const k = THREE.MathUtils.clamp((p.getY(i) - y0) / (y1 - y0), 0, 1), v = dark + (light - dark) * k + R(-j, j); c[i * 3] = c[i * 3 + 1] = c[i * 3 + 2] = v; }
    g.setAttribute('color', new THREE.BufferAttribute(c, 3)); return g; };
  const ni = g => g.index ? g.toNonIndexed() : g;
  const trunk = () => { const g = ni(new THREE.CylinderGeometry(.025, .04, .34, 5)); g.translate(0, .17, 0); return shade(g, 0, 1, .32, .32, 0); };
  const tier = (r, h, y) => { const g = ni(new THREE.ConeGeometry(r, h, 9, 1)), p = g.attributes.position;
    for (let i = 0; i < p.count; i++) if (p.getY(i) < 0) { const k = 1 + R(-.16, .16); p.setXYZ(i, p.getX(i) * k, p.getY(i) - R(0, .05), p.getZ(i) * k); }
    g.translate(0, y + h / 2, 0); return shade(g, y, y + h, .5, 1.12); };
  const conifer = mergeGeometries([trunk(), tier(.3, .42, .14), tier(.26, .38, .3), tier(.2, .34, .47), tier(.14, .3, .63), tier(.08, .24, .78)]);
  const blob = (r, x, y, z) => { const g = new THREE.IcosahedronGeometry(r, 1), p = g.attributes.position, ph = R(0, 9);
    for (let i = 0; i < p.count; i++) { const k = 1 + .14 * Math.sin(p.getX(i) / r * 3.1 + ph) * Math.cos(p.getZ(i) / r * 2.7 - ph) + R(-.05, .05); p.setXYZ(i, p.getX(i) * k, p.getY(i) * k * .85, p.getZ(i) * k); }
    g.translate(x, y, z); return shade(g, y - r, y + r, .48, 1.15); };
  seed = 4711;
  const leafy = mergeGeometries([trunk(), blob(.3, 0, .62, 0), blob(.22, .17, .52, .06), blob(.21, -.13, .55, -.12), blob(.2, .02, .48, .19), blob(.18, -.06, .8, .04)]);
  const mat = new THREE.MeshStandardMaterial({ roughness: .95, envMapIntensity: .45, vertexColors: true });
  const nC = lite ? 700 : 2000, nL = lite ? 500 : 1400;
  const C = new THREE.InstancedMesh(conifer, mat, nC), L = new THREE.InstancedMesh(leafy, mat, nL);
  const q = new THREE.Quaternion(), m4 = new THREE.Matrix4(), v = new THREE.Vector3(), s = new THREE.Vector3(), col = new THREE.Color(), up = new THREE.Vector3(0, 1, 0);
  let ic = 0, il = 0; seed = 9001;
  for (let k = 0; k < 60000 && (ic < nC || il < nL); k++) {
    const r = Math.sqrt(100 * 100 + rnd() * (960 * 960 - 100 * 100)), a = rnd() * 2 * PI, x = 14 + r * Math.cos(a), z = 15 + r * Math.sin(a);
    if (roadDist(x, z) < 24) continue;
    if (fbm2(x * .0065 + 40, z * .0065 - 20, 3) < .04 + rnd() * .14) continue;   // рощи и опушки
    const h = terrainH(x, z), sl = Math.hypot(terrainH(x + 2, z) - h, terrainH(x, z + 2) - h) / 2;
    if (sl > .8 || h > 300) continue;
    const isC = h > 50 + rnd() * 80 || rnd() < .3;
    if (isC ? ic >= nC : il >= nL) continue;
    const H = isC ? R(9, 20) : R(7, 13);
    q.setFromAxisAngle(up, rnd() * 2 * PI); v.set(x, h - .4, z); s.set(H * R(.8, 1.2), H, H * R(.8, 1.2));
    m4.compose(v, q, s);
    col.setHSL(isC ? R(.27, .34) : R(.19, .29), R(.25, .45), isC ? R(.1, .17) : R(.17, .28));
    if (isC) { C.setMatrixAt(ic, m4); C.setColorAt(ic++, col); } else { L.setMatrixAt(il, m4); L.setColorAt(il++, col); }
  }
  C.count = ic; L.count = il;
  for (const im of [C, L]) { im.name = 'Лес'; im.castShadow = im.receiveShadow = false; G.site.add(im); }
}

// ======================= ВОДА: ФРЕНЕЛЬ, ЗЕРКАЛЬНОЕ ОТРАЖЕНИЕ, GPU-БРЫЗГИ И ПЕНА =======================
const WATER = { rects: [], jets: [], y: .435, mesh: null, box: new THREE.Box3(), c: new THREE.Vector3() };
const fxU = { uT: { value: 0 } };
const waterU = {
  uT: fxU.uT, uRefl: { value: null }, uTexM: { value: new THREE.Matrix4() }, uUseR: { value: 0 },
  uJets: { value: Array.from({ length: 6 }, () => new THREE.Vector4()) },
  uSunDir: skyU.sunDir, uSunCol: skyU.sunCol, uSunAmt: skyU.sunAmt, uTop: skyU.top, uHor: skyU.hor,
  uAmb: { value: new THREE.Color(1, 1, 1) }, uGlow: { value: 0 },
};
const sprayU = { uT: fxU.uT, uScale: { value: 800 }, uLight: { value: new THREE.Color(1, 1, 1) }, uGlowC: { value: new THREE.Color(0, 0, 0) } };
const WATER_VS = `uniform mat4 uTexM; varying vec3 vP; varying vec3 vW; varying vec4 vR;
void main() { vP = position; vec4 w = modelMatrix * vec4(position, 1.); vW = w.xyz; vR = uTexM * w; gl_Position = projectionMatrix * viewMatrix * w; }`;
const WATER_FS = `uniform float uT, uUseR, uSunAmt, uGlow; uniform sampler2D uRefl; uniform vec4 uJets[6];
uniform vec3 uSunDir, uSunCol, uTop, uHor, uAmb; varying vec3 vP; varying vec3 vW; varying vec4 vR;
float wHash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float wNoise(vec2 p) { vec2 i = floor(p), f = fract(p); vec2 u = f * f * (3. - 2. * f);
  return mix(mix(wHash(i), wHash(i + vec2(1., 0.)), u.x), mix(wHash(i + vec2(0., 1.)), wHash(i + vec2(1., 1.)), u.x), u.y); }
void main() {
  vec2 p = vP.xz, g = vec2(0.);
  // мелкая рябь от ветра: наклон поверхности как сумма бегущих волн
  g += vec2(.8, .6) * cos(dot(p, vec2(.8, .6)) * 21. - uT * 3.1) * .05;
  g += vec2(-.5, .87) * cos(dot(p, vec2(-.5, .87)) * 33. - uT * 4.3) * .035;
  g += vec2(.95, -.3) * cos(dot(p, vec2(.95, -.3)) * 57. - uT * 6.2) * .02;
  float foam = 0.;
  for (int i = 0; i < 6; i++) {
    vec4 J = uJets[i]; if (J.z <= 0.) continue;
    vec2 d = p - J.xy; float r = length(d) + 1e-4;
    g += d / r * cos(r * 46. - uT * 11. + float(i)) * .16 * J.z * exp(-r * 3.2);     // кольца от падающих капель
    float ring = exp(-pow((r - J.w) / (J.w * .7 + .02), 2.)) + exp(-r * r * 900.);
    float n = wNoise(p * 31. + vec2(uT * 2.1, -uT * 1.6) + float(i) * 7.) * .7 + wNoise(p * 77. - uT * 3.) * .5;
    foam += J.z * ring * smoothstep(.45, .9, n);                                       // пена в месте падения струи
  }
  vec3 N = normalize(vec3(-g.x, 1., -g.y));
  vec3 V = normalize(cameraPosition - vW);
  float F = .02 + .98 * pow(1. - clamp(dot(N, V), 0., 1.), 5.);                        // Френель (Шлик), F0 воды = 0.02
  vec3 Rd = reflect(-V, N);
  vec3 refl = mix(uHor, uTop, pow(clamp(Rd.y, 0., 1.), .55));
  if (uUseR > .5) refl = texture2D(uRefl, vR.xy / vR.w + N.xz * .05).rgb;
  float glint = pow(max(dot(Rd, normalize(uSunDir)), 0.), 700.) * 9. * uSunAmt;
  vec3 body = vec3(.05, .16, .17) * uAmb + vec3(1., .72, .42) * uGlow * .22;
  vec3 col = mix(body, refl, F) + uSunCol * glint;
  foam = clamp(foam, 0., 1.);
  col = mix(col, uAmb * .95 + vec3(1., .78, .5) * uGlow * .35, foam * .8);
  gl_FragColor = vec4(col, clamp(mix(.55, 1., F) + foam * .6, 0., 1.));
  #include <tonemapping_fragment>
  #include <colorspace_fragment>
}`;
// Частицы: положение каждой капли считается в шейдере по баллистике от времени — без пересчёта на процессоре
const SPRAY_VS = `uniform float uT, uScale; attribute vec4 aRand; attribute vec2 aK; varying float vA; varying float vKind;
void main() {
  float kind = aK.x, H = aK.y, v = sqrt(19.62 * H), fl = 2. * v / 9.81;
  vec3 p = position; float a = 0., size = .02;
  float ang = aRand.y * 6.2832, sp = (.04 + .55 * aRand.z * aRand.z) * .32 * (H > .5 ? 1. : .7);
  if (kind < .5) {                                     // струя: подъём и падение обратно в чашу
    float t = fract(uT / fl + aRand.x) * fl;
    p += vec3(cos(ang) * sp * t, v * (.94 + .06 * aRand.w) * t - 4.905 * t * t, sin(ang) * sp * t);
    a = step(position.y - .005, p.y) * (.55 + .45 * smoothstep(0., .2, t));
    size = mix(.016, .03, aRand.z);
  } else if (kind < 1.5) {                             // брызги в месте падения
    float life = .42, t = fract(uT / life + aRand.x) * life, rr = sp * fl + aRand.w * .04;
    p += vec3(cos(ang) * (rr + .25 * aRand.w * t), (.6 + .9 * aRand.z) * t - 4.905 * t * t, sin(ang) * (rr + .25 * aRand.w * t));
    a = step(position.y, p.y) * (1. - t / life);
    size = .01 + .012 * aRand.w;
  } else {                                             // водяная пыль у верха струи
    float life = 2.6, t = fract(uT / life + aRand.x) * life, k = t / life, rr = .04 + .3 * aRand.z * k;
    p += vec3(cos(ang) * rr, H * (.3 + .7 * aRand.w) + .22 * k, sin(ang) * rr);
    a = sin(3.1416 * k) * .2;
    size = .08 + .12 * k;
  }
  vec4 mv = modelViewMatrix * vec4(p, 1.);
  gl_Position = projectionMatrix * mv;
  float px = size * uScale / -mv.z, cap = kind > 1.5 ? 90. : 9.;
  gl_PointSize = clamp(px, 1., cap);
  a *= kind > 1.5 ? 1. : min(1., cap / max(px, 1.)) * .6 + .4;   // вблизи капли мельче и прозрачнее, струя читается потоком
  vA = a; vKind = kind;
}`;
const SPRAY_FS = `uniform vec3 uLight, uGlowC; varying float vA; varying float vKind;
void main() {
  float d = length(gl_PointCoord - .5); if (d > .5 || vA < .01) discard;
  float s = vKind > 1.5 ? 1. - smoothstep(0., .5, d) : smoothstep(.5, .12, d);
  gl_FragColor = vec4(uLight * (.82 + .4 * (1. - 2. * d)) + uGlowC, s * vA);
  #include <tonemapping_fragment>
  #include <colorspace_fragment>
}`;
function buildWater() {
  if (!WATER.rects.length) return;
  const geo = mergeGeometries(WATER.rects.map(r => flat(r, WATER.y)));
  WATER.mesh = new THREE.Mesh(geo, new THREE.ShaderMaterial({ uniforms: waterU, vertexShader: WATER_VS, fragmentShader: WATER_FS, transparent: true, depthWrite: false }));
  WATER.mesh.name = 'Вода фонтанов'; WATER.mesh.renderOrder = 2; G.site.add(WATER.mesh);
  WATER.jets.slice(0, 6).forEach(([x, z, H], i) => waterU.uJets.value[i].set(x, z, H > .5 ? 1 : .6, H > .5 ? .11 : .07));
  const pos = [], rand = [], kk = [], k = lite ? .5 : 1;
  for (const [x, z, H] of WATER.jets) {
    const big = H > .5;
    for (const [kind, n] of [[0, big ? 480 : 240], [1, big ? 160 : 70], [2, big ? 26 : 10]])
      for (let i = 0; i < Math.round(n * k); i++) { pos.push(x, WATER.y, z); rand.push(rnd(), rnd(), rnd(), rnd()); kk.push(kind, H); }
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('aRand', new THREE.Float32BufferAttribute(rand, 4));
  g.setAttribute('aK', new THREE.Float32BufferAttribute(kk, 2));
  const pts = new THREE.Points(g, new THREE.ShaderMaterial({ uniforms: sprayU, vertexShader: SPRAY_VS, fragmentShader: SPRAY_FS, transparent: true, depthWrite: false }));
  pts.name = 'Брызги фонтанов'; pts.frustumCulled = false; pts.renderOrder = 3; G.site.add(pts);
  const corners = WATER.rects.flat();
  WATER.box.setFromPoints([...corners.map(([x, z]) => P(x, 0, z)), ...corners.map(([x, z]) => P(x, 1.4, z))]); WATER.box.getCenter(WATER.c);
}
// Зеркальное отражение для воды: сцена из камеры, отражённой относительно глади, с косой плоскостью отсечения
const RF = lite ? null : {
  rt: new THREE.WebGLRenderTarget(2, 2, { type: THREE.HalfFloatType }), cam: new THREE.PerspectiveCamera(),
  n: new THREE.Vector3(0, 1, 0), p: new THREE.Vector3(), c: new THREE.Vector3(), v: new THREE.Vector3(), t: new THREE.Vector3(), look: new THREE.Vector3(),
  rot: new THREE.Matrix4(), plane: new THREE.Plane(), clip: new THREE.Vector4(), q: new THREE.Vector4(),
};
if (RF) waterU.uRefl.value = RF.rt.texture;
function renderReflection() {
  const { cam, n, p, c, v, t, look, rot, plane, clip, q } = RF;
  c.setFromMatrixPosition(camera.matrixWorld);
  const Y = WATER.y * SC; if (c.y <= Y + .02) return false;
  p.set(c.x, Y, c.z);
  v.subVectors(p, c).reflect(n).negate().add(p);
  rot.extractRotation(camera.matrixWorld);
  look.set(0, 0, -1).applyMatrix4(rot).add(c);
  t.subVectors(p, look).reflect(n).negate().add(p);
  cam.position.copy(v); cam.up.set(0, 1, 0).applyMatrix4(rot).reflect(n); cam.lookAt(t);
  cam.near = camera.near; cam.far = camera.far; cam.updateMatrixWorld(); cam.projectionMatrix.copy(camera.projectionMatrix);
  waterU.uTexM.value.set(.5, 0, 0, .5, 0, .5, 0, .5, 0, 0, .5, .5, 0, 0, 0, 1).multiply(cam.projectionMatrix).multiply(cam.matrixWorldInverse);
  plane.setFromNormalAndCoplanarPoint(n, p).applyMatrix4(cam.matrixWorldInverse);
  clip.set(plane.normal.x, plane.normal.y, plane.normal.z, plane.constant);
  const e = cam.projectionMatrix.elements;
  q.set((Math.sign(clip.x) + e[8]) / e[0], (Math.sign(clip.y) + e[9]) / e[5], -1, (1 + e[10]) / e[14]);
  clip.multiplyScalar(2 / clip.dot(q));
  e[2] = clip.x; e[6] = clip.y; e[10] = clip.z + 1 - .003; e[14] = clip.w;
  WATER.mesh.visible = false; sky.position.copy(cam.position);
  const prev = renderer.getRenderTarget();
  renderer.setRenderTarget(RF.rt); renderer.clear(); renderer.render(scene, cam);
  renderer.setRenderTarget(prev); WATER.mesh.visible = true; sky.position.copy(camera.position);
  return true;
}
const _fr = new THREE.Frustum(), _pm = new THREE.Matrix4();
// Анимация воды идёт, только когда фонтаны в кадре
function fxActive() {
  if (!WATER.mesh || !G.site.visible || state.mode === 'room' || state.mode === 'walkIn') return false;
  if (camera.position.distanceTo(WATER.c) > 48) return false;   // с общего плана струи — пара пикселей
  _fr.setFromProjectionMatrix(_pm.multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse));
  return _fr.intersectsBox(WATER.box);
}

function buildSite() {
  // Процедурный рельеф вокруг квартала: луга, предгорья, горная гряда; лес на склонах
  buildTerrain(); buildForest();
  // Тротуар вокруг участка, гранитный бордюр и асфальт на углу двух улиц
  add(G.site, 'paving', slab(rect(-8.4, -2.5, 37.6, 33.8), 0, 0.03, [rect(-6.15, -0.25, 33.95, 29.95)]));
  add(G.site, 'graniteD', slab(rect(-8.55, -2.65, 37.75, 33.95), 0, 0.14, [rect(-8.4, -2.5, 37.6, 33.8)]));
  add(G.site, 'asphalt', flat([[-1000, 33.95], [37.75, 33.95], [37.75, -1000], [46, -1000], [46, 42], [-1000, 42]], 0.004));
  for (let x = -980; x < 34; x += 4) add(G.site, 'trim', boxG(2, .006, .12, x, .004, 38.0));
  for (let z = -980; z < 31; z += 4) add(G.site, 'trim', boxG(.12, .006, 2, 41.9, .004, z));
  for (const [x, z, len, angle] of [[14.6, -2.61, 46, 0], [-8.51, 15.6, 36, PI / 2]]) {
    const strip = new Asm(G.site).at(x, .003, z, angle);
    for (let i = 0; i < Math.floor(len / 2); i++) lightPatch(strip, 'contact', -len / 2 + 1 + 2 * i, 0, 0, 4.2, 2.1, -PI / 2);
  }
  // Терраса вдоль улицы (между домом и оградой)
  add(G.site, 'paving', slab(rect(31.75, 7.15, 33.7, 29.95), 0, FL1));
  add(G.site, 'lawn', slab(rect(32.2, 15.2, 33.6, 21.0), FL1, 0.04));
  // Ограды: южная во двор с воротами-павильоном и уличная вдоль дома
  const southPiers = [2.55, 6.45, 15.95];
  fenceWall([2.15, 29.95], [16.4, 29.95], [9, 20], .3, [{ s0: 8.4, s1: 11.3, yb: 0, yt: WALL_H, kind: 'open' }], southPiers.map(x => x - 2.15));
  for (const x of southPiers) pier(x, 29.8);
  gatePavilion();
  const eastPiers = [7.5, 10.4, 11.95, 13.95, 17.25, 20.55, 23.85, 27.15];
  fenceWall([33.95, 7.15], [33.95, 29.95], [32, 15], .25, [{ s0: 5.2, s1: 6.4, yb: .02, yt: 2.45, kind: 'door' }], eastPiers.map(z => z - 7.15));
  fenceWall([31.75, 29.95], [33.95, 29.95], [32, 15], .25);
  for (const z of eastPiers) pier(33.825, z);
  pier(33.825, 29.83);
  for (const x of southPiers) graze(x, 30.08, 0, .34, 1.1, 2.6);
  for (const z of eastPiers) graze(34.08, z, PI / 2, z > 11.7 && z < 14.2 ? .04 : .34, 1.1, 2.6);
  // Клумбы вдоль улиц
  planterBed(0.45, 30.12, 10.25, 31.5); planterBed(13.75, 30.12, 34.0, 31.5);
  planterBed(34.12, 7.4, 35.5, 11.7); planterBed(34.12, 14.2, 35.5, 30.12);
  portico();
  exteriorDetail(); buildGarden(); buildWater();
}

// Объёмы этажей для наведения
const PICK = { 1: [[16.4, 0, -0.25, 33.95, FL2, 29.95], [-6.15, 0, -0.25, 16.4, WING + 0.4, 6.45], [-6.15, 0, 6.45, 2.15, WING + 0.4, 20.6]], 2: [[16.4, FL2, -0.25, 33.95, EAVE, 29.95]] };
const pickers = [];
const hl = new THREE.Group(); hl.name = 'Подсветка этажа'; root.add(hl); hl.visible = false;
const hlMat = new THREE.MeshBasicMaterial({ color: 0xffd9a0, transparent: true, opacity: 0.14, depthWrite: false, blending: THREE.AdditiveBlending });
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
  [-14, '#0b1428', '#1b2642'], [-6, '#16275a', '#3b4f86'], [-1.5, '#2a3f72', '#c98a62'],
  [4, '#4a6ea6', '#f0b07a'], [12, '#3f78c8', '#e9d6bb'], [30, '#2f6cc9', '#cbdcec'], [70, '#2a66c4', '#d3e2ef'],
];
const cA = new THREE.Color(), cB = new THREE.Color();
function skyAt(e, i) { let k = 0; while (k < SKY.length - 2 && e > SKY[k + 1][0]) k++; const [e0] = SKY[k], [e1] = SKY[k + 1]; const t = THREE.MathUtils.clamp((e - e0) / (e1 - e0), 0, 1); return cA.set(SKY[k][i]).lerp(cB.set(SKY[k + 1][i]), t).clone(); }
const ss = (a, b, x) => { const t = THREE.MathUtils.clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const sunDir = new THREE.Vector3();
let night = 0, dayK = 1, envTimer = 0, envDirty = true;
function setTime(min) {
  state.time = min; renderer.shadowMap.needsUpdate = true;
  // летняя дуга солнца: восход на северо-востоке, полдень на юге, закат на северо-западе
  const h = min / 60, t = (h - 5.6) / 14.6;
  const elev = Math.sin(PI * t) * 60, e = elev * PI / 180, A = (70 + 220 * t) * PI / 180;
  sunDir.set(Math.sin(A) * Math.cos(e), Math.sin(e), -Math.cos(A) * Math.cos(e)).normalize();
  const top = skyAt(elev, 1), hor = skyAt(elev, 2);
  skyU.top.value.copy(top); skyU.hor.value.copy(hor); skyU.sunDir.value.copy(sunDir);
  const sc = new THREE.Color().setHSL(0.075 + 0.045 * ss(0, 25, elev), 0.85 - 0.6 * ss(5, 40, elev), 0.62 + 0.26 * ss(0, 30, elev));
  skyU.sunCol.value.copy(sc); skyU.sunAmt.value = ss(-3, 2, elev);
  // облака: белые днём, розово-оранжевые на закате, тёмные ночью
  const day = ss(-4, 10, elev);
  skyU.cLit.value.set(0x2a3150).lerp(new THREE.Color(0xffc9a0), ss(-6, 2, elev)).lerp(new THREE.Color(0xffffff), ss(4, 20, elev));
  skyU.cShade.value.set(0x161b2e).lerp(new THREE.Color(0x9a8da0), ss(-6, 3, elev)).lerp(new THREE.Color(0xb9c3d2), ss(6, 25, elev));
  skyU.cAmt.value = 0.55 + 0.45 * day;
  const nt = 1 - ss(-5, 9, elev), fogC = hor.clone().lerp(top, 0.12 + 0.38 * nt); scene.fog.color.copy(fogC); skyU.gnd.value.copy(fogC.clone().multiplyScalar(0.95));
  // рассеяние: золотая дымка к солнцу, сильнее у горизонта
  ATM.atmSun.value.copy(sunDir); ATM.atmSky.value.copy(top).lerp(hor, .55);
  ATM.atmSunCol.value.copy(sc).multiplyScalar(ss(-5, 2, elev) * (.35 + .65 * (1 - ss(6, 35, elev))));
  sun.color.copy(sc); sun.intensity = 3.75 * ss(-1.5, 15, elev);
  sun.position.copy(sunDir).multiplyScalar(140); sun.target.position.set(0, 0, 0);
  dayK = ss(-8, 20, elev);
  night = 1 - ss(-5, 9, elev);
  const win = 1 - ss(-2, 16, elev);
  M.glow.opacity = .265*win; M.wash.opacity = 0;
  M.roof.emissiveIntensity=.84*win+.04;
  M.ground.emissiveIntensity=.52*win*(1-.88*night);
  M.glass.opacity=.45+.075*win;
  M.glass.envMapIntensity=1.26-.6*win;
  M.uplight.opacity=1.33*win; M.gardenLamp.opacity=.69*win;
  M.poolLight.opacity=.21+.10*win;
  // вода и брызги: свет неба днём, тёплая подсветка чаш вечером
  const amb = hor.clone().lerp(top, .35).multiplyScalar(.5 + .5 * day).add(sc.clone().multiplyScalar(.35 * ss(-2, 20, elev)));
  waterU.uAmb.value.copy(amb); waterU.uGlow.value = win;
  sprayU.uLight.value.copy(amb).multiplyScalar(1.05); sprayU.uGlowC.value.setRGB(1, .72, .42).multiplyScalar(.55 * win);
  M.lamp.emissiveIntensity = 0.4 + 3 * win; M.fire.emissiveIntensity = 2 + 2 * night;
  lampK = 0.35 + 1.6 * win; for (const lm of LAMP_MATS) lm.emissiveIntensity = lampK*lm.userData.e0;
  M.shade.emissiveIntensity = .76 + .78 * win; M.opal.emissiveIntensity = 0.45 + 1.6 * win; M.cove.emissiveIntensity = 0.9 + 1.8 * win;
  M.downlight.emissiveIntensity = 1 + 2.2 * win; M.coveGlow.opacity = .42 + .19 * win;
  renderer.toneMappingExposure = .96 + .24 * night;
  bloom.strength = .10 + .09 * night;
  updateLamps(); envDirty = true;
  const hh = Math.floor(Math.round(min) / 60) % 24, mm = Math.round(min) % 60;
  $('#tlabel').textContent = `${String(hh).padStart(2, '0')}:${String(mm % 60).padStart(2, '0')}`;
  $('#time').value = min;
}
function updateEnv() {
  if (envRT) envRT.dispose();
  envRT = pmrem.fromScene(envScene, 0, 0.1, 1000); reflectRoom();
  envDirty = false; dirty=true;
}
const LAMP_SPOTS = {
  ext: [[14.6, 0.5, 13.4], [14.6, 0.5, 23.0], [14.2, 0.5, 16.6], [14.2, 0.5, 19.8], [9.0, 3.6, 3.0], [20.5, 3.6, 11.5]],
  bath1: [[27.7,3.55,13.4],[30.1,3.78,13.9],[26.1,3.95,14.4],[28.5,3.85,14.7],[29.8,3.85,12.95],[26,3.95,12]],
  bath2: [[27.9,3.55,22],[30.1,3.78,22.55],[26.1,3.95,23.2],[28.5,3.85,23.3],[29.8,3.85,21.8],[26,3.95,21]],
  bath3: [[28.1,7.85,22],[30.1,8,22.55],[27,8.05,23.2],[28.5,8,23.3],[29.8,8,21.8],[26,7.85,21]],
  garage: [[28,3.8,2], [31,3.8,2], [28,3.8,5], [31,3.8,5], [32.5,3.3,3.5],[27,3,3.5]],
  1: [[20.5, 3.4, 11.5], [20.5, 3.4, 3.8], [20.8, 3.4, 26.0], [28.4, 3.4, 9.6], [28.4, 3.4, 26.4], [8.0, 3.6, 3.0]],
  2: [[30.0, 7.6, 3.6], [19.9, 7.6, 3.2], [28.6, 7.6, 11.2], [28.4, 7.6, 26.4], [20.6, 7.6, 25.2], [21.0, 7.0, 14.0]],
  hall: [[20.5, 6.6, 12.5], [20.5, 3.4, 4.0], [18.2, 3.6, 18.6], [28.0, 3.6, 18.2], [30.4, 7.4, 18.2], [25.0, 7.6, 11.5]],
  lounge: [[-3.0, 3.9, 2.8], [-2.2, 3.9, 10.4], [-3.0, 3.9, 17.0], [4.0, 3.6, 3.0], [8.0, 3.6, 3.0], [12.4, 3.6, 3.0]],
};
const WARM = new THREE.Color(0xfff0dc);
function updateLamps() {
  const m = state.mode, inside = m === 'room' || m === 'walkIn', plan = m === 'plan';
  const key = state.lampKey || (plan || m === 'room' ? state.floor : 'ext');
  reflectRoom();
  const set = LAMP_SPOTS[key] || LAMP_SPOTS.ext;
  const k = (plan ? 4 + 19 * night : inside ? 7 + 10 * night : 13 * night) *
    (key === 'lounge' ? .74 : key === 'garage' ? .52 : String(key).startsWith('bath') ? .32 : 1);
  lamps.forEach((l, i) => { const p = set[i]; l.position.copy(P(p[0], p[1], p[2])); l.intensity = k; l.distance = inside || plan ? 16 : 12; });
  fill.intensity = inside ? .37 - .16*night : plan ? .3 : .14 + .14*night;
  scene.environmentIntensity = inside ? .52-.28*night : plan ? .56 : .48;
  hemi.intensity = (inside ? 0.38 : plan ? 0.3 : 0.2) * dayK + 0.24 * (1 - dayK);
  hemi.groundColor.set(inside ? 0xa08b70 : 0x8a7d6a);
  hemi.color.copy(skyU.top.value).lerp(WARM, inside || plan ? 0.75 : 0.5);
}

// ======================= КАМЕРА И РЕЖИМЫ =======================
const DEFAULT_TIME = 1195;
let timePicked = false;
const state = { mode: 'ext', floor: 0, room: -1, stop: -1, hover: 0, time: DEFAULT_TIME, lampKey: null };
let flight = null, idleT = 0, navId = 0;
const ease = t => t < 0.5 ? 4 * t * t * t : 1 - (-2 * t + 2) ** 3 / 2;
const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;
function flyTo(pos, tgt, dur = 1.8, fov = 40, arc = 0.12) {
  return new Promise(res => {
    const p0 = camera.position.clone(), t0 = controls.target.clone();
    if (flight) flight.res();
    flight = { p0, t0, p1: pos.clone(), t1: tgt.clone(), f0: camera.fov, f1: fov, s: performance.now(), d: (reduced ? 0.35 : dur) * 1000, arc: p0.distanceTo(pos) * arc, res };
    controls.enabled = false;
  });
}
// затемнение кадра для монтажных склеек (никаких пролётов сквозь стены)
const fadeEl = $('#fade');
function fadeTo(v, ms = 300) {
  return new Promise(r => { fadeEl.style.transitionDuration = ms + 'ms'; fadeEl.style.opacity = v; setTimeout(r, ms + 20); });
}
function placeCam(eye, look, fov) {
  if (flight) { flight.res(); flight = null; }
  camera.position.copy(eye); camera.fov = fov; camera.updateProjectionMatrix();
  controls.target.copy(look); camera.lookAt(look); controls.enabled = true;
}
function setLook(lookAround) {
  controls.enableZoom = !lookAround; controls.enablePan = !lookAround;
  controls.rotateSpeed = lookAround ? -0.35 : 0.8;
  controls.minDistance = lookAround ? 0.04 : 8; controls.maxDistance = lookAround ? 0.06 : 220;
  controls.minPolarAngle = lookAround ? 0.55 : 0.05; controls.maxPolarAngle = lookAround ? 2.3 : 1.48;
}
function lookAround(eye, look) {
  camera.position.copy(eye); controls.target.copy(eye).addScaledVector(look.clone().sub(eye).normalize(), 0.05);
  setLook(true); controls.enabled = true; controls.update();
}
function aspect() { return innerWidth / Math.max(1, innerHeight); }
// на вертикальном экране расширяем угол обзора, чтобы кадр не был «узким»
const wfov = f => { const a = aspect(); return a < 1 ? Math.min(80, f * (1 + (1 - a) * 0.65)) : f; };
const _v = new THREE.Vector3();
const fitCam = new THREE.PerspectiveCamera();
function boxPts(x0, y0, z0, x1, y1, z1) { const o = []; for (const x of [x0, x1]) for (const y of [y0, y1]) for (const z of [z0, z1]) o.push(P(x, y, z)); return o; }
// Подбираем дистанцию так, чтобы весь объём поместился в кадр между верхней и нижней панелями
function fitView(dir, tgt, pts, fov = 40) {
  dir = dir.clone().normalize(); tgt = tgt.clone();
  fitCam.fov = fov; fitCam.aspect = aspect(); fitCam.near = 0.1; fitCam.far = 5000; fitCam.updateProjectionMatrix();
  const outside=state.mode==='ext' && !mobile;
  const top = 1 - 2 * Math.min(innerHeight * (mobile ? .16 : outside ? .067 : .105), mobile ? 136 : 78) / innerHeight;
  const bot = -1 + 2 * Math.min(innerHeight * (mobile ? .16 : outside ? .14 : .118), mobile ? 138 : 91) / innerHeight, side = mobile && state.mode==='ext' ? .877 : .95;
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
    let x0 = 9, x1 = -9, y0 = 9, y1 = -9;
    for (const p of pts) { _v.copy(p).project(fitCam); x0 = Math.min(x0, _v.x); x1 = Math.max(x1, _v.x); y0 = Math.min(y0, _v.y); y1 = Math.max(y1, _v.y); }
    const hh = d * Math.tan(fov * PI / 360), hw = hh * fitCam.aspect;
    const right = new THREE.Vector3().setFromMatrixColumn(fitCam.matrixWorld, 0), up = new THREE.Vector3().setFromMatrixColumn(fitCam.matrixWorld, 1);
    tgt.addScaledVector(right, (x0 + x1) / 2 * hw * 0.9).addScaledVector(up, ((y0 + y1) / 2 - (top + bot) / 2) * hh * 0.9);
  }
  return { pos: tgt.clone().addScaledVector(dir, d), tgt };
}
function exteriorFov() { return aspect()>=1 ? 22 : 40; }
function extView() {
  const dir = aspect() >= 1 ? new THREE.Vector3(-.93,.941,.627) : new THREE.Vector3(-.73,.66,.54);
  return fitView(dir, P(14.5, 3.0, 14.8), [...boxPts(-6.15,0,-.25,16.4,5.9,29.95), ...boxPts(16.4,0,-.25,33.95,12.3,29.95)],exteriorFov());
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
// Видимость: cut — разрез этажа (верх снят), иначе дом целиком
const interiorInstances=[];
function instanceVisible(floor) {
  if(state.mode==='ext' || state.mode==='walkExt')return false;
  if(state.mode==='yard')return floor!==2;
  if(state.mode==='walkIn')return floor===3 || state.lampKey==='hall' || floor===(state.lampKey===2?2:1);
  return floor===3 || state.floor===floor;
}
function setVis(cut = state.mode === 'plan' ? state.floor : 0) {
  const m = state.mode;
  for(const instance of interiorInstances) instance.visible=instanceVisible(instance.userData.level);
  G.L2.visible = cut !== 1;
  G.L3.visible = !cut;
  G.wingRoof.visible = cut !== 1;
  G.glow.visible = !cut && (m === 'ext' || m === 'yard' || m === 'walkExt');
  scene.fog.density = m === 'room' || m === 'walkIn' ? FOG_D * .15 : FOG_D;
  hl.visible = false;
  renderer.shadowMap.needsUpdate = true;
  updateLamps();
}

// ----- Метки -----
const hsEl = $('#hs');
let pins = [];
function setPins(list) {
  dirty=true;
  hsEl.innerHTML = '';
  pins = list.map(h => {
    const b = document.createElement('button'); b.className = 'hot'; b.type = 'button';
    b.title=h.name;
    const i = document.createElement('i'); i.textContent = h.n; const s = document.createElement('span'); s.textContent = h.name;
    b.append(i, s); b.setAttribute('aria-label', h.name);
    b.addEventListener('click', e => { e.stopPropagation(); stopWalk(); h.click(); });
    hsEl.appendChild(b); return { ...h, el: b };
  });
}
function placePins() {
  const anchors=[];
  for(const p of pins) {
    _v.copy(p.pos).project(camera);
    const on=_v.z<1 && Math.abs(_v.x)<1.02 && Math.abs(_v.y)<1.02;
    p.el.style.display=on?'':'none';
    if(!on)continue;
    let x=(_v.x*.5+.5)*innerWidth, y=(-_v.y*.5+.5)*innerHeight;
    const top=mobile?Math.min(innerHeight*.21,152):50;
    const bottom=Math.max(top+40,innerHeight-(mobile?146:90));
    const clamp=THREE.MathUtils.clamp;
    x=clamp(x,22,innerWidth-22);y=clamp(y,top,bottom);
    // Сдвигаем метки на минимальное расстояние, чтобы кнопки не перекрывались.
    const available=(u,v)=>u>18 && u<innerWidth-18 && v>=top && v<=bottom &&
        anchors.every(([a,b])=>(a-u)**2+(b-v)**2>=37**2);
    if(!available(x,y)){
      search: for(let r=5;r<=115;r+=5) for(let j=0;j<20;j++){
        const a=j*PI/10, u=x+r*Math.cos(a), v=y+r*Math.sin(a);
        if(available(u,v)){x=u;y=v;break search}
      }
    }
    anchors.push([x,y]);
    p.el.style.transform='translate('+x+'px,'+y+'px)';
    p.el.classList.toggle('flip',x>innerWidth-184);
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
  dirty=true;
  state.hover = k;
  hl.visible = !!k; for (const kk of [1, 2]) hlBoxes[kk].forEach(b => b.visible = kk === k);
  if (k) showFloorCard(k); else if (!mobile) ui.fcard.hidden = true;
  canvas.style.cursor = k ? 'pointer' : '';
}
function resetUI() { setPins([]); ui.rcard.hidden = true; ui.arr.hidden = true; ui.fcard.hidden = true; setHover(0); }

async function goExterior(dur = 1.8) {
  const id = ++navId, wasInside = state.mode === 'room' || (state.mode === 'yard' && state.stop >= 0) || state.mode.startsWith('walk');
  if (wasInside) await fadeTo(1, 260);
  if (id !== navId) return;
  state.mode = 'ext'; state.floor = 0; state.room = -1; state.stop = -1; state.lampKey = null; setVis(); resetUI();
  setTab('ext'); ui.back.hidden = true;
  ui.ctx.textContent = 'Эскизный проект · 983,81 м²';
  hint(mobile ? 'Нажмите на этаж, чтобы заглянуть внутрь' : 'Наведите на этаж и нажмите, чтобы заглянуть внутрь');
  setLook(false);
  const v = extView();
  if (wasInside) { placeCam(v.pos.clone().lerp(v.tgt, 0.25).add(new THREE.Vector3(0, 4, 0)), v.tgt, exteriorFov()); fadeTo(0, 400); }
  await flyTo(v.pos, v.tgt, dur, exteriorFov());
}
async function openFloor(k, dur = 2.0) {
  const id = ++navId, fromRoom = state.mode === 'room' || (state.mode === 'yard' && state.stop >= 0) || state.mode.startsWith('walk');
  hint('Загружаем обстановку…');
  await Promise.all([ensureModels(k), fromRoom ? fadeTo(1, 220) : null]);
  if (id !== navId) return;
  state.mode = 'plan'; state.floor = k; state.room = -1; state.stop = -1; state.lampKey = null; setVis(); resetUI();
  setTab(k === 1 ? 'f1' : 'f2'); ui.back.hidden = false;
  ui.ctx.textContent = `${FLOORS[k].title} · ${FLOORS[k].area}`;
  hint('Нажмите на номер, чтобы войти в помещение');
  setLook(false);
  const v = planView(k);
  if (fromRoom) { placeCam(v.pos, v.tgt, 40); fadeTo(0, 380); }
  else await flyTo(v.pos, v.tgt, dur, 40, 0.05);
  if (id !== navId) return;
  setPins(ROOMS[k].map((r, i) => ({ n: r.n, name: r.name, pos: P(r.pos[0], FLOORS[k].y + 1.2, r.pos[1]), click: () => openRoom(i) })));
  controls.update();
}
function roomCam(k, r) {
  const y = FLOORS[k].y;
  return { eye: P(r.eye[0], y + (r.eye[2] ?? 1.5), r.eye[1]), look: P(r.look[0], y + r.look[1], r.look[2]) };
}
async function openRoom(i, dur = 1.9) {
  const id = ++navId, k = state.floor, r = ROOMS[k][i], fromPlan = state.mode === 'plan';
  await ensureModels(k); if (id !== navId) return;
  state.mode = 'room'; state.room = i; state.lampKey = r.lamps || null;
  setPins([]); hint('Потяните, чтобы осмотреться');
  $('#rcTitle').textContent = ''; const em = document.createElement('i'); em.textContent = r.n; $('#rcTitle').append(em, document.createTextNode(r.name));
  $('#rcText').textContent = `${r.area} · ${r.text}`;
  ui.rcard.hidden = false; ui.back.hidden = false;
  const { eye, look } = roomCam(k, r);
  setLook(false);
  if (fromPlan && !reduced) {
    // спускаемся в разрез этажа, потом «закрываем» потолок короткой склейкой
    await flyTo(eye, look, dur, wfov(r.fov || 62), 0.04);
    if (id !== navId) return;
    await fadeTo(1, 140); if (id !== navId) return;
    setVis(0); lookAround(eye, look); await fadeTo(0, 320);
  } else {
    await fadeTo(1, 240); if (id !== navId) return;
    setVis(0); placeCam(eye, look, wfov(r.fov || 62)); lookAround(eye, look); await fadeTo(0, 380);
  }
}
async function openYard(stop = -1, dur = 2.0) {
  const id = ++navId, wasEye = state.mode === 'room' || (state.mode === 'yard' && state.stop >= 0) || state.mode.startsWith('walk');
  state.mode = 'yard'; state.floor = 0; state.room = -1; state.stop = stop; state.lampKey = null; resetUI();
  setTab('yard'); ui.arr.hidden = false; ui.back.hidden = false;
  ui.ctx.textContent = stop < 0 ? 'Двор · 14 × 23 м' : YARD[stop].name;
  [...$('#arrRow').children].forEach((b, i) => b.classList.toggle('on', i === stop));
  setLook(false);
  if (stop < 0) {
    if (wasEye) { await fadeTo(1, 240); if (id !== navId) return; setVis(); placeCam(P(-20, 26, 48), P(12, 1.5, 15.5), 40); fadeTo(0, 380); }
    else setVis();
    hint('Выберите точку обзора');
    setPins(YARD.map((s, i) => ({ n: s.n, name: s.name, pos: P(...s.pin), click: () => openYard(i) })));
    const v=fitView(new THREE.Vector3(-.84,.85,.59), P(10.3,2.7,16), boxPts(1.7,0,5.55,17.1,9.3,29.5));
    await flyTo(v.pos,v.tgt,dur);
  } else {
    hint('Потяните, чтобы осмотреться');
    const s = YARD[stop], eye = P(...s.eye), look = P(...s.look);
    if (wasEye) { await fadeTo(1, 240); if (id !== navId) return; setVis(); placeCam(eye, look, wfov(60)); lookAround(eye, look); await fadeTo(0, 380); return; }
    setVis();
    await flyTo(eye, look, dur, wfov(60));
    if (id !== navId) return;
    lookAround(eye, look);
  }
}
function back() {
  if (walkOn) { stopWalk(); goExterior(); return; }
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
canvas.addEventListener('pointerdown', e => { downAt = [e.clientX, e.clientY]; idleT = 0; });
canvas.addEventListener('pointermove', e => { if (state.mode === 'ext' && e.pointerType === 'mouse' && !flight && !e.buttons) setHover(pickFloor(e)); });
canvas.addEventListener('pointerleave', () => { if (state.mode === 'ext') setHover(0); });
canvas.addEventListener('pointerup', e => {
  if (!downAt || Math.hypot(e.clientX - downAt[0], e.clientY - downAt[1]) > 6) return;
  if (state.mode !== 'ext' || walkOn) return;
  const k = pickFloor(e);
  if (!k) { setHover(0); ui.fcard.hidden = true; return; }
  if (e.pointerType === 'mouse' || state.hover === k) openFloor(k); else setHover(k);
});
$('#fcGo').addEventListener('click', () => { const k = +ui.fcard.dataset.k; if (k) openFloor(k); });
ui.tabs.forEach(b => b.addEventListener('click', () => { stopWalk(); const t = b.dataset.tab; if (t === 'ext') goExterior(); else if (t === 'f1') openFloor(1); else if (t === 'f2') openFloor(2); else openYard(-1); }));
ui.back.addEventListener('click', back);
$('#rcClose').addEventListener('click', () => openFloor(state.floor, 1.6));
const stepRoom = d => { const L = ROOMS[state.floor].length; openRoom((state.room + d + L) % L); };
$('#rcPrev').addEventListener('click', () => stepRoom(-1));
$('#rcNext').addEventListener('click', () => stepRoom(1));
$('#arrRow').textContent = '';
YARD.forEach((s, i) => { const b = document.createElement('button'); b.type = 'button'; const t = document.createElement('b'); t.textContent = `${s.n} · ${s.name}`; const sm = document.createElement('small'); sm.textContent = s.sub; b.append(t, sm); b.addEventListener('click', () => openYard(i)); $('#arrRow').appendChild(b); });
$('#time').addEventListener('input', e => { timePicked = true; timeAnim = null; setTime(+e.target.value); });
const toggleClean = () => document.body.classList.toggle('clean');
$('#cleanBtn').addEventListener('click', toggleClean);
canvas.addEventListener('dblclick', () => { if (document.body.classList.contains('clean')) toggleClean(); });
addEventListener('keydown', e => {
  if (e.target.closest && e.target.closest('input,select,textarea')) return;
  if (e.key === 'Escape') { if (document.body.classList.contains('clean')) toggleClean(); else back(); }
  else if (e.key === 'h' || e.key === 'H' || e.key === 'р' || e.key === 'Р') toggleClean();
  else if (e.key === 't' || e.key === 'T' || e.key === 'е' || e.key === 'Е') walkOn ? (stopWalk(), goExterior()) : walk();
  else if (state.mode === 'room' && e.key === 'ArrowRight') stepRoom(1);
  else if (state.mode === 'room' && e.key === 'ArrowLeft') stepRoom(-1);
});

// ======================= ПРОГУЛКА: кинематографичный проход по дому =======================
// Каждый кадр — плавная траектория камеры (Catmull-Rom) по реальным проходам: двери, лестница, галерея.
// Координаты плана, высота абсолютная (глаз 1,6 м над полом: 2,05 на 1 этаже, 6,25 на 2 этаже).
const SHOTS = [
  { vis: 'walkExt', fov: 38, dur: 9, lamps: 'ext', cap: [[0, 'Дом с патио', '983,81 м² · 2 этажа + подвал']],
    path: [[-20, 27, 62], [-7, 22, 59], [7, 18, 56], [19, 15, 53]], look: [[12, 3, 15], [12, 3.4, 15.5], [13, 3.8, 16], [14.5, 4, 16]] },
  { vis: 'walkExt', fov: 50, dur: 8, lamps: 'ext', cap: [[0, 'Въезд', 'Ворота-павильон, ограда с вазами, кипарисы']],
    path: [[3.5, 1.7, 41.5], [7.6, 1.7, 39.6], [11.0, 1.7, 37.2], [12.0, 1.7, 35.2]], look: [[9.5, 3.2, 30.0], [11.2, 3.1, 30.0], [12.0, 2.9, 30.0], [12.0, 2.7, 30.0]] },
  { vis: 'walkExt', fov: 54, dur: 9, lamps: 'ext', cap: [[0, 'Двор', 'Аллея с фонарями, гортензии и берёзы']],
    path: [[12.0, 1.7, 28.9], [12.0, 1.7, 25.8], [11.7, 1.7, 22.8], [10.8, 1.7, 20.4]], look: [[12.2, 3.0, 14.0], [13.4, 3.4, 14.6], [15.6, 3.9, 16.6], [16.4, 4.0, 18.0]] },
  { vis: 'walkExt', fov: 56, dur: 7, lamps: 'ext', cap: [[0, 'Парадный вход', 'Портал, остеклённая дверь, арка 3,4 × 7,6 м']],
    path: [[9.8, 1.65, 18.2], [11.2, 1.65, 18.2], [12.5, 1.65, 18.2]], look: [[17.4, 3.7, 18.2], [17.8, 3.5, 18.2], [18.3, 3.3, 18.2]] },
  { vis: 'walkIn', fov: 60, dur: 10, lamps: 'hall', cap: [[0, 'Холл-гостиная', '122,80 м² · двусветный зал 8 м']],
    path: [[20.0, 1.9, 18.0], [20.7, 2.0, 17.5], [21.8, 2.1, 16.6], [22.6, 2.2, 15.2]],
    look: [[22.4, 3.0, 13.6], [21.4, 3.6, 12.4], [19.6, 4.5, 9.6], [18.8, 4.2, 6.5]] },
  { vis: 'walkIn', fov: 58, dur: 6, lamps: 1, cap: [[0, 'Кухня', '37,34 м² · остров с барной стойкой']],
    path: [[22.95, 2.05, 10.2], [22.95, 2.05, 8.6], [22.85, 2.05, 7.2]], look: [[19.8, 1.3, 3.2], [20.0, 1.2, 2.8], [20.3, 1.2, 2.4]] },
  { vis: 'walkIn', fov: 60, dur: 10, lamps: 'hall', cap: [[0, 'Парадная лестница', 'Марш 2,4 м к арочному окну']],
    path: [[21.8, 2.05, 18.2], [24.6, 2.05, 18.2], [26.8, 2.55, 18.2], [28.6, 3.6, 18.2], [29.5, 4.05, 18.2]],
    look: [[31.7, 4.6, 18.2], [31.7, 5.0, 18.2], [31.7, 5.3, 18.2], [31.8, 5.8, 18.2], [32.0, 6.1, 18.2]] },
  { vis: 'walkIn', fov: 60, dur: 11, lamps: 'hall', cap: [[0, 'Галерея', '2 этаж · вид в двусветный холл']],
    path: [[24.5, 6.35, 20.3], [24.45, 6.35, 16.4], [24.5, 6.35, 12.4], [24.6, 6.35, 9.4]],
    look: [[17.2, 5.0, 18.0], [17.2, 4.8, 15.2], [17.2, 4.7, 12.0], [17.2, 4.8, 9.2]] },
  { vis: 'walkIn', fov: 60, dur: 7, lamps: 2, cap: [[0, 'Спальня', '44,08 м² · 2 этаж']],
    path: [[27.2, 6.3, 6.15], [27.55, 6.28, 5.6], [28.1, 6.25, 5.05]], look: [[30.9, 5.5, 2.3], [30.6, 5.35, 2.45], [30.3, 5.2, 2.6]] },
  { vis: 'walkIn', fov: 60, dur: 8, lamps: 1, cap: [[0, 'Крытая терраса', '90,88 м² · камин и стол на 14 персон']],
    path: [[15.6, 2.05, 5.6], [13.2, 2.05, 5.4], [11.0, 2.1, 5.3]], look: [[6.0, 1.8, 2.6], [5.0, 2.1, 2.4], [4.0, 2.8, 2.2]] },
  { vis: 'walkIn', fov: 60, dur: 9, lamps: 'lounge', cap: [[0, 'Лаунж-бар', 'Левое крыло · бар, бильярд, кинозона']],
    path: [[1.15, 2.05, 19.9], [0.75, 2.05, 16.2], [0.45, 2.05, 12.6], [0.2, 2.1, 9.4]], look: [[-4.6, 1.4, 16.4], [-4.2, 1.3, 12.6], [-3.6, 1.4, 7.0], [-3.0, 1.6, 2.2]] },
  { vis: 'walkExt', fov: 42, dur: 11, lamps: 'ext', time: 1235, cap: [[0, 'Панорама двора', 'Фасад и сад']],
    path: [[8.85, 3.15, 22.55], [2, 11.6, 32], [-16, 23, 45], [-32, 32, 50]], look: [[16, 5.4, 17], [16, 5, 16], [15, 4.2, 15], [14.5, 3.5, 14.8]] },
];
let walkOn = false, walkId = 0, shot = null, timeAnim = null;
const walkCap = $('#walkCap'), walkBar = $('#walkBar');
const totalWalk = SHOTS.reduce((a, s) => a + s.dur, 0);
const walkEase = u => { const s = u * u * (3 - 2 * u); return u * 0.35 + s * 0.65; };
function setCap(t, sub) { walkCap.querySelector('b').textContent = t; walkCap.querySelector('span').textContent = sub; walkCap.classList.remove('show'); void walkCap.offsetWidth; walkCap.classList.add('show'); }
function stopWalk() {
  if (!walkOn) return;
  walkOn = false; walkId++; shot?.done?.(); shot = null; timeAnim = null;
  document.body.classList.remove('walking'); fadeTo(0, 200);
  $('#tourBtn').classList.remove('rec');
}
async function walk() {
  walkOn = true; const id = ++walkId; navId++; const ok = () => walkOn && id === walkId;
  $('#tourBtn').classList.add('rec'); document.body.classList.add('walking');
  resetUI(); setTab(''); ui.back.hidden = false; hint('');
  if (flight) { flight.res(); flight = null; }
  const selectedTime = state.time;
  ensureModels(1);
  let done = 0;
  for (const s of SHOTS) {
    if (!ok()) return;
    if (s.vis === 'walkIn') {
      await ensureModels(s.lamps === 2 ? 2 : 1);
      if (s.lamps === 'hall') ensureModels(2);
      if (!ok()) return;
    }
    await fadeTo(1, 420); if (!ok()) return;
    state.mode = s.vis; state.lampKey = s.lamps; state.floor = 0; setVis(0);
    const pts = s.path.map(p => P(...p)), looks = s.look.map(p => P(...p));
    shot = { s, t0: performance.now(), path: new THREE.CatmullRomCurve3(pts, false, 'centripetal'), look: new THREE.CatmullRomCurve3(looks, false, 'centripetal'), base: done, capI: 0 };
    setLook(false); controls.enabled = false;
    camera.fov = wfov(s.fov); camera.updateProjectionMatrix();
    camera.position.copy(pts[0]); camera.lookAt(looks[0]);
    setCap(...s.cap[0].slice(1));
    if (s.time && !timePicked && selectedTime === DEFAULT_TIME) animTime(s.time, s.dur * 1000 * 0.85);
    fadeTo(0, 520);
    await new Promise(r => { shot.done = r; });
    if (!ok()) return;
    done += s.dur;
  }
  await fadeTo(1, 500); if (!ok()) return;
  walkOn = false; shot = null; document.body.classList.remove('walking'); $('#tourBtn').classList.remove('rec');
  await goExterior(2.2);
  fadeTo(0, 400);
}
function animTime(to, dur) { return new Promise(res => { timeAnim = { from: state.time, to, s: performance.now(), d: dur, res }; }); }
function updateShot(now) {
  const s = shot.s, u = shot.freeze ?? THREE.MathUtils.clamp((now - shot.t0) / (s.dur * 1000), 0, 1), e = walkEase(u);
  camera.position.copy(shot.path.getPointAt(e));
  const lk = shot.look.getPoint(e);
  camera.lookAt(lk); controls.target.copy(lk);
  while (shot.capI + 1 < s.cap.length && u >= s.cap[shot.capI + 1][0]) { shot.capI++; setCap(s.cap[shot.capI][1], s.cap[shot.capI][2]); }
  walkBar.style.transform = `scaleX(${(shot.base + u * s.dur) / totalWalk})`;
  if (u >= 1) { const d = shot.done; d && d(); shot.done = null; }
}
$('#tourBtn').addEventListener('click', () => { if (walkOn) { stopWalk(); goExterior(); } else walk(); });
// кадр прогулки без анимации (для проверки ракурсов)
function peekShot(i, u) {
  const s = SHOTS[i]; navId++; state.mode = s.vis; state.lampKey = s.lamps; setVis(0); resetUI();
  shot = { s, t0: 0, freeze: u, path: new THREE.CatmullRomCurve3(s.path.map(p => P(...p)), false, 'centripetal'), look: new THREE.CatmullRomCurve3(s.look.map(p => P(...p)), false, 'centripetal'), base: 0, capI: 0 };
  camera.fov = wfov(s.fov); camera.updateProjectionMatrix(); setCap(...s.cap[0].slice(1));
}
$('#walkStop').addEventListener('click', () => { stopWalk(); goExterior(); });

// ======================= ЦИКЛ =======================
let dirty=true, lastFov=-1;
const lastView=new THREE.Matrix4();
function resize() {
  dirty=true;
  const w = innerWidth, h = innerHeight;
  renderer.setPixelRatio(PR); renderer.setSize(w, h, false);
  composer.setPixelRatio(PR); composer.setSize(w, h);
  if (RF) RF.rt.setSize(Math.max(2, Math.round(w * PR * .5)), Math.max(2, Math.round(h * PR * .5)));
  camera.aspect = aspect();
  if (state.mode==='room' && !flight) camera.fov=wfov(ROOMS[state.floor][state.room].fov||62);
  camera.updateProjectionMatrix();
}
addEventListener('resize', resize);
let last = performance.now(), slow = 0, fast = 0, fxLast = 0;
function loop(now) {
  const dt = Math.min(0.05, (now - last) / 1000); last = now;
  if (shot) updateShot(now);
  else if (flight) {
    const k = THREE.MathUtils.clamp((now - flight.s) / flight.d, 0, 1), e = ease(k);
    camera.position.lerpVectors(flight.p0, flight.p1, e); camera.position.y += Math.sin(PI * e) * flight.arc;
    controls.target.lerpVectors(flight.t0, flight.t1, e);
    camera.fov = flight.f0 + (flight.f1 - flight.f0) * e; camera.updateProjectionMatrix();
    camera.lookAt(controls.target);
    if (k >= 1) { const r = flight.res; flight = null; controls.enabled = true; r(); }
  } else controls.update();
  if (timeAnim) { const k = THREE.MathUtils.clamp((now - timeAnim.s) / timeAnim.d, 0, 1); setTime(timeAnim.from + (timeAnim.to - timeAnim.from) * ease(k)); if (k >= 1) { const r = timeAnim.res; timeAnim = null; r(); } }
  idleT += dt;
  controls.autoRotate = state.mode === 'ext' && !flight && !walkOn && idleT > 9 && !reduced; controls.autoRotateSpeed = 0.3;
  if (envDirty && now - envTimer > (lite ? 340 : 160)) { envTimer = now; updateEnv(); }
  sky.position.copy(camera.position);
  camera.updateMatrixWorld();
  // При неподвижной камере WebGL оставляет предыдущий кадр на экране.
  const changed = !lastView.equals(camera.matrixWorld) || camera.fov!==lastFov;
  if (pins.length && (changed || dirty || flight || camera.fov!==lastFov)) placePins();
  // вода и брызги живые, пока фонтаны в кадре (без движения камеры — 30 кадров/с)
  const fx = fxActive();
  if (fx && !reduced) fxU.uT.value = now / 1000;
  const fxDue = fx && !reduced && now - fxLast > 33;
  if (changed || dirty || envDirty || renderer.shadowMap.needsUpdate || shot || flight || fxDue) {
    if (fx) { fxLast = now; sprayU.uScale.value = renderer.domElement.height / (2 * Math.tan(camera.fov * PI / 360)); waterU.uUseR.value = RF && camera.position.distanceTo(WATER.c) < 32 && renderReflection() ? 1 : 0; }
    else waterU.uUseR.value = 0;
    composer.render(dt);
    lastView.copy(camera.matrixWorld); lastFov=camera.fov; dirty=false;
  }
  
  // автоподстройка качества на слабых устройствах
  if (!forceHigh && changed) {
    if (dt > 0.045) slow++; else slow = Math.max(0, slow - 0.5);
    if (slow > 90) { slow = 0; if (PR > 1.01) { PR = Math.max(1, PR - 0.35); resize(); } else if (gtao.enabled) gtao.enabled = false; }
  }
  requestAnimationFrame(loop);
}

// ======================= СТАРТ =======================
(async () => {
  resize();
  progress(15, 'Фасады, арочные окна и карнизы…'); await frame();
  buildHouse(); progress(40, 'Парадная лестница и крылья…'); await frame();
  buildStair(); buildWings(); progress(52, 'Интерьеры по планировкам…'); await frame();
  if (!lite) buildFurnishings();
  boiserie(); buildCeilings(); progress(62, 'Двор, бассейн и сад…'); await frame();
  buildSite(); flush(); progress(70, 'Мебель и декор: 3D-модели…'); await frame();
  await ensureModels(0, p => progress(70 + 20 * p));
  progress(92, 'Солнце, небо и отражения…'); await frame();
  setTime(state.time); updateEnv();
  const v = extView(); camera.fov=exteriorFov();camera.updateProjectionMatrix();camera.position.copy(v.pos).add(new THREE.Vector3(-6, 7, 9)); controls.target.copy(v.tgt); camera.lookAt(v.tgt);
  setLook(false);
  if (!lite && renderer.extensions.has('KHR_parallel_shader_compile')) await renderer.compileAsync(scene, camera);
  requestAnimationFrame(loop);
  progress(100); setTimeout(() => $('#load').classList.add('out'), 250);
  goExterior(lite ? 1.15 : 2.6);
  window.__house = { THREE, extView, sun, hemi, bloom, scene, camera, controls, state, openFloor, openRoom, openYard, goExterior, setTime, renderer, walk, stopWalk, SHOTS, peekShot, gtao, composer, RF, WATER, waterU, sprayU, ATM, get shot() { return shot; } };
})();
