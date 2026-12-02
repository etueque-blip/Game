"""Renders the dealership / property-shop ViewportFrame previews exported by
tests/ui_dump.luau (the exact models the UI cards hold), with the same
orbit-camera framing as src/client/UI/Preview.lua, on a transparent
background so tests/render/ui_render.js can drop them into the cards.

Usage: python blender_previews.py ui.json out_dir
"""
import json
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_render as br  # noqa: E402

UI_JSON, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
models = json.load(open(UI_JSON))["models"]

# 3/4 front views (Preview.lua orbits; a still needs a flattering angle)
ANGLE = {"vehicle": math.radians(-50), "estate": math.radians(-62)}


def render_model(key, m):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    br._mat_cache.clear()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 396
    scene.render.resolution_y = 270
    scene.render.film_transparent = True
    try:
        scene.view_settings.view_transform = "AgX"
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    br.build_parts(False, m["parts"])
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.55, 0.52, 0.47, 1)
    bg.inputs["Strength"].default_value = 0.9
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 4.0
    sun.angle = math.radians(6)
    sun.color = (1.0, 0.95, 0.88)
    so = bpy.data.objects.new("Sun", sun)
    so.rotation_euler = (math.radians(50), 0, math.radians(35))
    scene.collection.objects.link(so)
    cx, cy, cz = m["center"]
    r = m["radius"]
    estate = key.startswith(("Mansion", "Island"))
    a = ANGLE["estate" if estate else "vehicle"]
    eye = (cx + math.cos(a) * r, cy + r * (0.55 if estate else 0.38), cz + math.sin(a) * r)
    br.camera(eye, (cx, cy, cz))
    cam = scene.camera.data
    cam.sensor_fit = "VERTICAL"
    cam.angle_y = math.radians(m.get("fov", 38))
    scene.render.filepath = os.path.join(OUT, key + ".png")
    bpy.ops.render.render(write_still=True)
    print("preview", key, flush=True)


for key, m in models.items():
    render_model(key, m)
