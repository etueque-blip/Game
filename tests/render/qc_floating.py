"""Map QC: finds parts that float (touch neither the ground nor any other
part). Uses the scene exported by tests/scene_dump.luau.

Usage: python qc_floating.py scene.json
"""
import json
import math
import sys
from collections import defaultdict

import numpy as np

data = json.load(open(sys.argv[1]))

# terrain heightfield (same rules as the renderer, 4-stud cells)
cell = 4.0
x0, z0 = -3060.0, -1460.0
nx, nz = int(4920 / cell), int(2920 / cell)
xs = x0 + (np.arange(nx) + 0.5) * cell
zs = z0 + (np.arange(nz) + 0.5) * cell
X, Z = np.meshgrid(xs, zs)
ground = np.full(X.shape, -80.0)
water = np.full(X.shape, -1e9)
for t in data["terrain"]:
    if t["kind"] == "FillBlock":
        cf, size = t["cf"], t["size"]
        dx, dz = X - cf[0], Z - cf[2]
        lx = cf[3] * dx + cf[9] * dz
        lz = cf[5] * dx + cf[11] * dz
        inside = (np.abs(lx) <= size[0] / 2) & (np.abs(lz) <= size[2] / 2)
        top, bottom = cf[1] + size[1] / 2, cf[1] - size[1] / 2
        if t["material"] == "Air":
            ground[inside & (ground > bottom)] = bottom
        elif t["material"] == "Water":
            ground[inside & (ground > bottom)] = bottom
            water[inside] = np.maximum(water[inside], top)
        else:
            ground[inside] = np.maximum(ground[inside], top)
    elif t["kind"] == "FillBall":
        cx, cy, cz = t["center"]
        d2 = (X - cx) ** 2 + (Z - cz) ** 2
        inside = d2 < t["r"] ** 2
        ground[inside] = np.maximum(ground[inside], (cy + np.sqrt(np.maximum(0, t["r"] ** 2 - d2)))[inside])
    elif t["kind"] == "FillCylinder":
        cf = t["cf"]
        inside = (X - cf[0]) ** 2 + (Z - cf[2]) ** 2 < t["r"] ** 2
        ground[inside] = np.maximum(ground[inside], cf[1] + t["h"] / 2)
surface = np.maximum(ground, water)


def surface_at(x, z):
    i = int((x - x0) / cell)
    j = int((z - z0) / cell)
    if 0 <= i < nx and 0 <= j < nz:
        return surface[j, i]
    return -1e9


def aabb(p):
    cf, (sx, sy, sz) = p["cf"], p["size"]
    if p["shape"] == "Ball":
        sx = sy = sz = min(sx, sy, sz)
    x, y, z = cf[0], cf[1], cf[2]
    r = cf[3:]
    hx = abs(r[0]) * sx / 2 + abs(r[1]) * sy / 2 + abs(r[2]) * sz / 2
    hy = abs(r[3]) * sx / 2 + abs(r[4]) * sy / 2 + abs(r[5]) * sz / 2
    hz = abs(r[6]) * sx / 2 + abs(r[7]) * sy / 2 + abs(r[8]) * sz / 2
    return (x - hx, y - hy, z - hz, x + hx, y + hy, z + hz)


parts = [p for p in data["parts"] if p["t"] < 0.98 and "Boundaries" not in p["path"] and "BoatWater" not in p["path"]]
boxes = [aabb(p) for p in parts]
G = 24.0
grid = defaultdict(list)
for idx, b in enumerate(boxes):
    for gx in range(int(math.floor(b[0] / G)), int(math.floor(b[3] / G)) + 1):
        for gz in range(int(math.floor(b[2] / G)), int(math.floor(b[5] / G)) + 1):
            grid[(gx, gz)].append(idx)

EPS = 0.35
floating = []
for idx, b in enumerate(boxes):
    cx, cz = (b[0] + b[3]) / 2, (b[2] + b[5]) / 2
    if b[1] <= surface_at(cx, cz) + 0.8:
        continue
    touched = False
    seen = set()
    for gx in range(int(math.floor(b[0] / G)), int(math.floor(b[3] / G)) + 1):
        for gz in range(int(math.floor(b[2] / G)), int(math.floor(b[5] / G)) + 1):
            for j in grid[(gx, gz)]:
                if j == idx or j in seen:
                    continue
                seen.add(j)
                o = boxes[j]
                if (b[0] - EPS <= o[3] and o[0] - EPS <= b[3] and b[1] - EPS <= o[4] and o[1] - EPS <= b[4] and b[2] - EPS <= o[5] and o[2] - EPS <= b[5]):
                    touched = True
                    break
            if touched:
                break
        if touched:
            break
    if not touched:
        floating.append(idx)

# Group by model path (strip the part name)
groups = defaultdict(list)
for idx in floating:
    p = parts[idx]
    key = ".".join(p["path"].split(".")[:-1])
    groups[key].append(p)
print(f"{len(parts)} visible parts checked, {len(floating)} floating parts in {len(groups)} models")
for key, ps in sorted(groups.items(), key=lambda kv: -len(kv[1]))[:40]:
    p = ps[0]
    b = aabb(p)
    print(f"  {len(ps):3d}  {key}  e.g. {p['name']} {p['shape']} at ({p['cf'][0]:.0f},{p['cf'][1]:.0f},{p['cf'][2]:.0f}) bottom {b[1]:.1f} ground {surface_at(p['cf'][0], p['cf'][2]):.1f}")
