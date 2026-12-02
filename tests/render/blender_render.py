"""Offline preview renderer for DUBAI SHEIKH TYCOON.

Renders the game's real generated geometry (exported by tests/scene_dump.luau)
with Blender Cycles. These are previews of the generated world, not Roblox
engine screenshots: materials and lighting approximate Roblox's look.

Usage:
  python blender_render.py scene.json out_dir [shot ...]
"""
import json
import math
import os
import sys

import bpy
import numpy as np

data = None  # loaded in main (the module is also imported by blender_previews.py)
OUT_DIR = "."


# Roblox (x right, y up, z back) -> Blender (x right, y forward, z up)
def to_b(v):
    return (v[0], -v[2], v[1])


# --------------------------------------------------------------------------------------
# Geometry helpers (local Roblox space)
def block_geo(sx, sy, sz):
    x, y, z = sx / 2, sy / 2, sz / 2
    v = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (0, 4, 7, 3)]
    return v, f


def wedge_geo(sx, sy, sz):
    x, y, z = sx / 2, sy / 2, sz / 2
    # full height at the back (+z), slope down to the front (-z)
    v = [(-x, -y, -z), (x, -y, -z), (x, -y, z), (-x, -y, z), (-x, y, z), (x, y, z)]
    f = [(0, 1, 2, 3), (3, 2, 5, 4), (0, 4, 5, 1), (0, 3, 4), (1, 5, 2)]
    return v, f


def cyl_geo(sx, sy, sz, seg=18):
    r = min(sy, sz) / 2
    h = sx / 2
    v = []
    for side in (-h, h):
        for i in range(seg):
            a = 2 * math.pi * i / seg
            v.append((side, math.cos(a) * r, math.sin(a) * r))
    f = []
    for i in range(seg):
        j = (i + 1) % seg
        f.append((i, j, seg + j, seg + i))
    f.append(tuple(reversed(range(seg))))
    f.append(tuple(range(seg, 2 * seg)))
    return v, f


def ball_geo(sx, sy, sz, rings=8, seg=14):
    r = min(sx, sy, sz) / 2
    v = [(0, -r, 0)]
    for i in range(1, rings):
        phi = -math.pi / 2 + math.pi * i / rings
        for j in range(seg):
            th = 2 * math.pi * j / seg
            v.append((math.cos(phi) * math.cos(th) * r, math.sin(phi) * r, math.cos(phi) * math.sin(th) * r))
    v.append((0, r, 0))
    f = []
    for j in range(seg):
        f.append((0, 1 + (j + 1) % seg, 1 + j))
    for i in range(rings - 2):
        for j in range(seg):
            a = 1 + i * seg + j
            b = 1 + i * seg + (j + 1) % seg
            f.append((a, b, b + seg, a + seg))
    top = len(v) - 1
    base = 1 + (rings - 2) * seg
    for j in range(seg):
        f.append((base + j, base + (j + 1) % seg, top))
    return v, f


GEO = {"Block": block_geo, "Wedge": wedge_geo, "Cylinder": cyl_geo, "Ball": ball_geo}


def transform(cf, verts):
    x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf
    out = []
    for (a, b, c) in verts:
        wx = x + r00 * a + r01 * b + r02 * c
        wy = y + r10 * a + r11 * b + r12 * c
        wz = z + r20 * a + r21 * b + r22 * c
        out.append((wx, -wz, wy))
    return out


# --------------------------------------------------------------------------------------
# Materials
_mat_cache = {}


def material(key, color, kind, transparency, refl, emissive=0.0):
    name = f"{kind}_{key}"
    if name in _mat_cache:
        return _mat_cache[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    rough, metal = 0.45, 0.0
    if kind in ("Metal", "DiamondPlate", "CorrodedMetal"):
        rough, metal = 0.35, 0.85
    elif kind == "Foil":
        rough, metal = 0.18, 1.0
    elif kind == "Glass":
        rough, metal = 0.03, 0.6
        color = tuple(c * 0.55 for c in color)
    elif kind in ("Marble",):
        rough = 0.18
    elif kind in ("SmoothPlastic", "Plastic"):
        rough = 0.32
    elif kind in ("Grass", "Fabric", "Sand", "Ground", "Concrete", "Pavement", "Asphalt", "Sandstone", "Limestone", "Brick"):
        rough = 0.85
    elif kind in ("Wood", "WoodPlanks"):
        rough = 0.6
    metal = max(metal, min(1.0, refl * 1.4))
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if kind == "Glass":
        bsdf.inputs["Coat Weight"].default_value = 0.6
        bsdf.inputs["Coat Roughness"].default_value = 0.03
    if transparency > 0.02:
        bsdf.inputs["Alpha"].default_value = max(0.05, 1 - transparency)
        if kind == "Glass":
            bsdf.inputs["Transmission Weight"].default_value = min(1.0, transparency + 0.2)
            bsdf.inputs["Alpha"].default_value = 1.0
    if emissive > 0:
        bsdf.inputs["Emission Color"].default_value = (*color, 1)
        bsdf.inputs["Emission Strength"].default_value = emissive
    _mat_cache[name] = m
    return m


def srgb_to_linear(c):
    return tuple(((x / 12.92) if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c)


# --------------------------------------------------------------------------------------
# Terrain heightfield
def build_terrain(night):
    cell = 4.0
    x0, x1, z0, z1 = -3060.0, 1860.0, -1460.0, 1460.0
    nx, nz = int((x1 - x0) / cell), int((z1 - z0) / cell)
    xs = x0 + (np.arange(nx) + 0.5) * cell
    zs = z0 + (np.arange(nz) + 0.5) * cell
    X, Z = np.meshgrid(xs, zs)
    ground = np.full(X.shape, -80.0)
    water = np.full(X.shape, -1e9)
    for t in data["terrain"]:
        kind, mat = t["kind"], t["material"]
        if kind == "FillBlock":
            cf, size = t["cf"], t["size"]
            px, py, pz = cf[0], cf[1], cf[2]
            r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf[3:]
            dx, dz = X - px, Z - pz
            # local coords (inverse rotation = transpose); assume rotation about Y only
            lx = r00 * dx + r20 * dz
            lz = r02 * dx + r22 * dz
            inside = (np.abs(lx) <= size[0] / 2) & (np.abs(lz) <= size[2] / 2)
            top, bottom = py + size[1] / 2, py - size[1] / 2
            if mat == "Air":
                cut = inside & (ground > bottom)
                ground[cut] = bottom
                water[inside & (water > bottom)] = -1e9
            elif mat == "Water":
                ground[inside & (ground > bottom)] = bottom
                water[inside] = np.maximum(water[inside], top)
            else:
                ground[inside] = np.maximum(ground[inside], top)
                water[inside & (water <= top)] = -1e9
        elif kind == "FillBall":
            cx, cy, cz = t["center"]
            r = t["r"]
            d2 = (X - cx) ** 2 + (Z - cz) ** 2
            inside = d2 < r * r
            h = cy + np.sqrt(np.maximum(0, r * r - d2))
            ground[inside] = np.maximum(ground[inside], h[inside])
        elif kind == "FillCylinder":
            cf = t["cf"]
            d2 = (X - cf[0]) ** 2 + (Z - cf[2]) ** 2
            inside = d2 < t["r"] ** 2
            top = cf[1] + t["h"] / 2
            ground[inside] = np.maximum(ground[inside], top)
            water[inside & (water <= top)] = -1e9
    # smooth like Roblox smooth terrain
    g = ground.copy()
    for _ in range(2):
        g = (g + np.roll(g, 1, 0) + np.roll(g, -1, 0) + np.roll(g, 1, 1) + np.roll(g, -1, 1)) / 5
    ground = np.where(ground > -79, g, ground)

    def grid_mesh(name, heights, mask, mat):
        idx = -np.ones(heights.shape, dtype=np.int64)
        verts = []
        ny, nxx = heights.shape
        for j in range(ny):
            for i in range(nxx):
                if mask[j, i]:
                    idx[j, i] = len(verts)
                    verts.append((xs[i], -zs[j], heights[j, i]))
        faces = []
        a = idx[:-1, :-1]
        b = idx[:-1, 1:]
        c = idx[1:, 1:]
        d = idx[1:, :-1]
        ok = (a >= 0) & (b >= 0) & (c >= 0) & (d >= 0)
        for aa, bb, cc, dd in zip(a[ok], b[ok], c[ok], d[ok]):
            faces.append((int(aa), int(dd), int(cc), int(bb)))
        me = bpy.data.meshes.new(name)
        me.from_pydata(verts, [], faces)
        me.update()
        for p in me.polygons:
            p.use_smooth = True
        ob = bpy.data.objects.new(name, me)
        ob.data.materials.append(mat)
        bpy.context.scene.collection.objects.link(ob)
        return ob

    sand = bpy.data.materials.new("TerrainSand")
    sand.use_nodes = True
    nt = sand.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 0.08
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (*srgb_to_linear((0.74, 0.58, 0.38)), 1)
    ramp.color_ramp.elements[1].color = (*srgb_to_linear((0.86, 0.71, 0.49)), 1)
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.95
    grid_mesh("Terrain", ground, ground > -79, sand)

    wmat = bpy.data.materials.new("TerrainWater")
    wmat.use_nodes = True
    nt = wmat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*srgb_to_linear((0.10, 0.45, 0.55)), 1)
    bsdf.inputs["Roughness"].default_value = 0.04
    bsdf.inputs["Transmission Weight"].default_value = 0.85
    bsdf.inputs["IOR"].default_value = 1.33
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.inputs["Scale"].default_value = 0.6
    wave.inputs["Distortion"].default_value = 6
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.08
    nt.links.new(wave.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    wmask = water > ground + 0.2
    grid_mesh("Water", np.where(wmask, water, 0), wmask, wmat)


# --------------------------------------------------------------------------------------
# Parts
def build_parts(night, parts=None):
    groups = {}
    lights = []
    for i, p in enumerate(parts if parts is not None else data["parts"]):
        t = p["t"]
        path = p["path"]
        if t >= 0.98 or "Boundaries" in path or "BoatWater" in path or p["material"] == "ForceField":
            continue
        tags = p.get("tags") or ""
        color = srgb_to_linear(tuple(p["color"]))
        kind = p["material"]
        emissive = 0.0
        if kind == "Neon":
            emissive = 3.0
        if night:
            if "WindowBand" in tags and (i * 2654435761 % 1000) / 1000 < 0.7:
                color = srgb_to_linear((1.0, 0.84, 0.59))
                kind, emissive = "Neon", 2.2
            elif "NightGlow" in tags:
                kind, emissive = "Neon", 3.0
            elif "StreetLight" in tags:
                kind, emissive = "Neon", 8.0
                lights.append(p)
        else:
            if "NightGlow" in tags:
                kind, emissive = "SmoothPlastic", 0.0
            if "StreetLight" in tags:
                kind, emissive = "SmoothPlastic", 0.0
        if kind == "Neon" and not night:
            emissive = 1.6
        q = tuple(round(c * 24) / 24 for c in color)
        tb = round(t * 5) / 5
        key = (kind, q, tb, round(p["refl"], 1), emissive)
        geo = GEO.get(p["shape"], block_geo)
        v, f = geo(*p["size"])
        g = groups.setdefault(key, ([], []))
        base = len(g[0])
        g[0].extend(transform(p["cf"], v))
        g[1].extend(tuple(base + k for k in face) for face in f)
    for n, (key, (verts, faces)) in enumerate(groups.items()):
        kind, q, tb, refl, emissive = key
        me = bpy.data.meshes.new(f"g{n}")
        me.from_pydata(verts, [], faces)
        me.update()
        ob = bpy.data.objects.new(f"g{n}", me)
        ob.data.materials.append(material(n, q, kind, tb, refl, emissive))
        bpy.context.scene.collection.objects.link(ob)
    return lights


# --------------------------------------------------------------------------------------
# Lighting & cameras
def setup_world(time):
    scene = bpy.context.scene
    world = bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes.get("Background")
    sun_elev = {"day": 52, "sunset": 6, "night": -12}[time]
    sun_rot = {"day": 125, "sunset": 255, "night": 255}[time]
    if time == "night":
        bg.inputs["Color"].default_value = (0.006, 0.009, 0.025, 1)
        bg.inputs["Strength"].default_value = 1.0
    else:
        sky = nt.nodes.new("ShaderNodeTexSky")
        sky.sky_type = "MULTIPLE_SCATTERING" if hasattr(sky, "sky_type") else sky.sky_type
        try:
            sky.sun_elevation = math.radians(sun_elev)
            sky.sun_rotation = math.radians(sun_rot)
            sky.altitude = 200
            sky.air_density = 1.4 if time == "sunset" else 1.0
            sky.aerosol_density = 2.0 if time == "sunset" else 1.2
        except Exception:
            pass
        nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
        bg.inputs["Strength"].default_value = 0.22 if time == "day" else 0.4
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.angle = math.radians(1.2)
    if time == "night":
        sun.energy = 0.08
        sun.color = (0.6, 0.7, 1.0)
        elev = 40
    else:
        sun.energy = 3.2 if time == "day" else 2.6
        sun.color = (1.0, 0.96, 0.9) if time == "day" else (1.0, 0.62, 0.36)
        elev = sun_elev
    ob = bpy.data.objects.new("Sun", sun)
    ob.rotation_euler = (math.radians(90 - elev), 0, math.radians(sun_rot))
    scene.collection.objects.link(ob)


def add_street_lights(lights, cam_pos, limit=70):
    cam = np.array(cam_pos)
    scored = []
    for p in lights:
        pos = np.array(to_b(p["cf"][:3]))
        scored.append((np.linalg.norm(pos - cam), pos))
    scored.sort(key=lambda s: s[0])
    for _, pos in scored[:limit]:
        light = bpy.data.lights.new("Lamp", "POINT")
        light.energy = 9000
        light.color = (1.0, 0.8, 0.55)
        light.shadow_soft_size = 1.5
        ob = bpy.data.objects.new("Lamp", light)
        ob.location = (pos[0], pos[1], pos[2] - 1.5)
        bpy.context.scene.collection.objects.link(ob)


def camera(pos, target, lens=28):
    cam = bpy.data.cameras.new("Cam")
    cam.lens = lens
    cam.clip_end = 20000
    ob = bpy.data.objects.new("Cam", cam)
    p = np.array(to_b(pos))
    t = np.array(to_b(target))
    ob.location = p
    d = t - p
    yaw = math.atan2(d[1], d[0]) - math.pi / 2
    pitch = math.atan2(d[2], math.hypot(d[0], d[1]))
    ob.rotation_euler = (math.pi / 2 + pitch, 0, yaw)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.scene.camera = ob
    return p


SHOTS = {
    "downtown_sunset": dict(pos=(-150, 200, 430), target=(-500, 150, -60), time="sunset", lens=24),
    "downtown_night": dict(pos=(-140, 160, 420), target=(-500, 120, -80), time="night", lens=24),
    "skyline_day": dict(pos=(120, 260, 620), target=(-520, 140, -80), time="day", lens=30),
    "oilfield_day": dict(pos=(470, 95, -60), target=(400, 12, -330), time="day", lens=26),
    "oilfield_night": dict(pos=(470, 95, -60), target=(400, 12, -330), time="night", lens=26),
    "carmeet_day": dict(pos=(-300, 10, 350), target=(-336, 4, 311), time="day", lens=32),
    "supercar_closeup": dict(pos=(-336, 10, 342), target=(-352, 3, 312), time="sunset", lens=34),
    "palm_mansion": dict(pos=(-1050, 75, -110), target=(-1146, 8, -201), time="day", lens=30),
    "palm_aerial": dict(pos=(-700, 520, 520), target=(-1300, 0, 0), time="sunset", lens=26),
    "marina_day": dict(pos=(-520, 140, -540), target=(-720, 10, -720), time="day", lens=26),
    "island_estate": dict(pos=(-1955, 70, -190), target=(-2050, 6, -280), time="sunset", lens=30),
    "sail_hotel": dict(pos=(-1400, 110, 640), target=(-1010, 135, 330), time="sunset", lens=28),
    "sail_hotel_night": dict(pos=(-1400, 110, 640), target=(-1010, 135, 330), time="night", lens=28),
    "golden_frame": dict(pos=(-560, 30, 560), target=(-630, 85, 350), time="day", lens=26),
    "future_museum": dict(pos=(-290, 28, 330), target=(-340, 38, 210), time="sunset", lens=28),
    "future_museum_night": dict(pos=(-290, 28, 330), target=(-340, 38, 210), time="night", lens=28),
}


def render(name, shot):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mat_cache.clear()
    try:
        bpy.ops.preferences.addon_enable(module="cycles")
    except Exception:
        pass
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = int(os.environ.get("DST_SAMPLES", "48"))
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.film_transparent = False
    try:
        scene.view_settings.view_transform = "AgX"
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    night = shot["time"] == "night"
    build_terrain(night)
    lights = build_parts(night)
    setup_world(shot["time"])
    cam = camera(shot["pos"], shot["target"], shot.get("lens", 28))
    if night:
        add_street_lights(lights, cam)
        scene.view_settings.exposure = 0.6
    else:
        scene.view_settings.exposure = -0.35
    scene.render.filepath = os.path.join(OUT_DIR, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("rendered", name, flush=True)


if __name__ == "__main__":
    SCENE_JSON, OUT_DIR = sys.argv[1], sys.argv[2]
    ONLY = set(sys.argv[3:])
    os.makedirs(OUT_DIR, exist_ok=True)
    data = json.load(open(SCENE_JSON))
    for name, shot in SHOTS.items():
        if ONLY and name not in ONLY:
            continue
        render(name, shot)
