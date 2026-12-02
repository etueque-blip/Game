import json, math, sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon, Circle
raw = open(sys.argv[1]).read()
d = json.loads(raw[raw.index('{'):])
out = sys.argv[2]
region = [float(v) for v in sys.argv[3].split(',')] if len(sys.argv) > 3 else None
fig, ax = plt.subplots(figsize=(16, 16), dpi=90)
ax.set_facecolor((0.15, 0.15, 0.15))
def rect(x, z, sx, sz, ry, **kw):
    c, s = math.cos(ry), math.sin(ry)
    pts = []
    for dx, dz in [(-sx/2,-sz/2),(sx/2,-sz/2),(sx/2,sz/2),(-sx/2,sz/2)]:
        # Roblox yaw: rotating around Y; x' = x cos + z sin, z' = -x sin + z cos
        pts.append((x + dx*c + dz*s, z - dx*s + dz*c))
    ax.add_patch(Polygon(pts, closed=True, **kw))
mat_color = {'Sand': (0.86, 0.76, 0.55), 'Water': (0.15, 0.55, 0.7), 'Air': (0.3, 0.3, 0.3)}
for t in d['terrain']:
    m = t['material'].split('.')[-1].rstrip(')>')
    col = mat_color.get(m, (1, 0, 1))
    if t['kind'] == 'FillBlock':
        rect(t['x'], t['z'], t['sx'], t['sz'], t.get('ry', 0), facecolor=col, edgecolor='none', alpha=0.9)
    elif t['kind'] in ('FillBall', 'FillCylinder'):
        ax.add_patch(Circle((t['x'], t['z']), t['r'], facecolor=col, edgecolor='none', alpha=0.9))
parts = sorted(d['parts'], key=lambda p: p['y'] + p['sy']/2)
for p in parts:
    if p['shape'] == 'Terrain' or p['t'] >= 0.99 or 'Boundaries' in p['path'] or 'BoatWater' in p['path']:
        continue
    sx, sz = p['sx'], p['sz']
    if p['shape'] == 'Cylinder':
        # vertical cylinder if rotated 90deg around Z
        if abs(abs(p['rz']) - math.pi/2) < 0.1:
            ax.add_patch(Circle((p['x'], p['z']), p['sy']/2, facecolor=(p['r'], p['g'], p['b']), edgecolor='none'))
            continue
    rect(p['x'], p['z'], sx, sz, p['ry'], facecolor=(p['r'], p['g'], p['b']), edgecolor='none')
if region:
    ax.set_xlim(region[0], region[1]); ax.set_ylim(region[3], region[2])
else:
    ax.set_xlim(-3050, 1850); ax.set_ylim(1450, -1450)
ax.set_aspect('equal')
ax.set_xlabel('X (east →)'); ax.set_ylabel('Z (south ↓)')
plt.tight_layout(); plt.savefig(out)
print('saved', out)
