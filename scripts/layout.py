"""Lays out the island: irregular loops of mountains, scattered homes and camps, and the roads
between them. Writes src/shared/Island.luau and draws options/.map/island.png to judge it by.
  python scripts/layout.py [seed]
The loops below are drawn by hand; the seed only decides where homes and camps land inside them."""
import math, random, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SEED = int(sys.argv[1]) if len(sys.argv) > 1 else 4
rnd = random.Random(SEED)

# waves: (how many bulges, how deep as a share of the radius, the direction of one bulge in degrees)
COAST = dict(x=0, z=0, radius=1310, waves=[(2, .10, 62), (3, .07, 200), (5, .045, 20), (7, .025, 100)])
WALLS = [
    dict(x=95, z=-70, radius=760, tall=66, waves=[(2, .17, 75), (3, .08, 190), (5, .035, 40)], passes=[12, 66, 118, 171, 222, 268, 322]),
    dict(x=130, z=-120, radius=430, tall=76, waves=[(2, .15, 105), (3, .09, 20), (4, .04, 60)], passes=[48, 150, 212, 300]),
    dict(x=215, z=-75, radius=160, tall=62, waves=[(2, .14, 20), (3, .07, 100)], passes=[70, 195, 310]),
]
CANYONS = [(-360, 200, 260), (600, 360, 230), (330, -640, 260), (640, -260, 170)]
HOMES, CAMPS = 8, {1: 17, 2: 10, 3: 7, 4: 5}
RADIUS = {level: 20 + level * 3 for level in range(1, 6)}


def reach(loop, angle):
    return loop['radius'] * (1 + sum(d * math.cos(math.radians(n * (angle - at))) for n, d, at in loop['waves']))


def gap(loop, x, z):  # studs outside the loop, less than zero inside
    dx, dz = x - loop['x'], z - loop['z']
    angle = math.degrees(math.atan2(dx, -dz))
    r = reach(loop, angle)
    lean = loop['radius'] * sum(-d * n * math.sin(math.radians(n * (angle - at))) for n, d, at in loop['waves']) / r
    return (math.hypot(dx, dz) - r) / math.sqrt(1 + lean * lean)


def on(loop, angle, out=0):
    r = reach(loop, angle) + out
    t = math.radians(angle)
    return loop['x'] + math.sin(t) * r, loop['z'] - math.cos(t) * r


def land(x, z):
    if gap(WALLS[0], x, z) > 0: return 1
    if gap(WALLS[1], x, z) > 0:
        return 3 if any(math.hypot(x - a, z - b) < r for a, b, r in CANYONS) else 2
    return 4 if gap(WALLS[2], x, z) > 0 else 5


def room(x, z):  # to the nearest mountain or the shore
    return min([-gap(COAST, x, z)] + [abs(gap(w, x, z)) for w in WALLS])


def far(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def spot(wanted, taken, clear, apart, tries=20000):
    for _ in range(tries):
        x, z = rnd.uniform(-1500, 1500), rnd.uniform(-1500, 1500)
        if land(x, z) == wanted and room(x, z) > clear and all(far((x, z), t) > apart for t in taken):
            if wanted in (2, 3) and any(abs(math.hypot(x - a, z - b) - r) < 34 for a, b, r in CANYONS): continue
            return round(x), round(z)
    raise SystemExit(f'no room for a level {wanted} place; try another seed')


passes = [on(w, a) for w in WALLS for a in w['passes']]
homes, camps = [], []
while len(homes) < HOMES:
    homes.append(spot(1, homes + passes, 135, 430 if len(homes) < 6 else 370))
for h in homes:  # every home has an easy camp close by
    for _ in range(9000):
        t, r = rnd.uniform(0, math.tau), rnd.uniform(140, 195)
        p = round(h[0] + math.cos(t) * r), round(h[1] + math.sin(t) * r)
        if land(*p) == 1 and room(*p) > 95 and all(far(p, o) > 138 for o in homes + passes) and all(far(p, c[1]) > 170 for c in camps):
            camps.append((1, p)); break
    else: raise SystemExit('a home without an easy camp; try another seed')
for level, count in CAMPS.items():
    while sum(c[0] == level for c in camps) < count:
        apart, clear = {1: (185, 95), 2: (140, 78), 3: (132, 80), 4: (125, 80)}[level]
        camps.append((level, spot(level, homes + passes + [c[1] for c in camps], clear, apart)))
camps.sort(key=lambda c: c[0])
crater = WALLS[2]
camps.append((5, (crater['x'], crater['z'])))

# Roads: every pass is a short straight road through the mountains; inside each land the nearest
# places are joined until all hang together, plus a few loops so there is more than one way.
nodes = {f'H{i + 1}': (h, 1) for i, h in enumerate(homes)}
nodes.update({i + 1: (p, level) for i, (level, p) in enumerate(camps)})
zone = lambda level: {1: 'a', 2: 'b', 3: 'b', 4: 'c', 5: 'd'}[level]
roads = []
group = {k: zone(v[1]) for k, v in nodes.items()}
for w, wall in enumerate(WALLS):
    for p, a in enumerate(wall['passes']):
        for side, out in (('o', 62), ('i', -62)):
            name = f'P{w + 1}-{p + 1}{side}'
            nodes[name] = (on(wall, a, out), 0)
            group[name] = 'abcd'[w + (side == 'i')]
        roads.append((f'P{w + 1}-{p + 1}o', f'P{w + 1}-{p + 1}i'))


def free(a, b):
    p, q = nodes[a][0], nodes[b][0]
    steps = max(2, int(far(p, q) / 12))
    for i in range(steps + 1):
        x, z = p[0] + (q[0] - p[0]) * i / steps, p[1] + (q[1] - p[1]) * i / steps
        if room(x, z) < 50: return False
        for k, (o, level) in nodes.items():
            if k not in (a, b) and level and far((x, z), o) < (62 if isinstance(k, str) else RADIUS[level] + 24): return False
    return True


for g in 'abcd':
    names = [k for k in nodes if group[k] == g]
    links = sorted((far(nodes[a][0], nodes[b][0]), str(a), str(b), a, b) for i, a in enumerate(names) for b in names[i + 1:])
    links = [l for l in links if l[0] < 900 and free(l[3], l[4])]
    head = {k: k for k in names}
    def top(k):
        while head[k] != k: k = head[k]
        return k
    path = {k: {} for k in names}
    def way(a, b):  # shortest by the roads there are
        cost, todo = {a: 0}, [(0, str(a), a)]
        while todo:
            todo.sort(key=lambda t: t[0]); c, _, k = todo.pop(0)
            if k == b: return c
            for o, d in path[k].items():
                if c + d < cost.get(o, 1e9): cost[o] = c + d; todo.append((c + d, str(o), o))
        return 1e9
    for d, _, _, a, b in links:
        if top(a) != top(b) or way(a, b) > d * 2.6:
            head[top(a)] = top(b); path[a][b] = path[b][a] = d; roads.append((a, b))
    if len({top(k) for k in names}) > 1: raise SystemExit(f'land {g} falls apart: ' + str([k for k in names if top(k) != top(names[0])]))

# Camps look toward where a road reaches them; everything else is flattened by Land.luau.
faces = {}
for i, (level, p) in enumerate(camps):
    ends = [b if a == i + 1 else a for a, b in roads if i + 1 in (a, b)]
    ends.sort(key=lambda k: (not str(k).startswith('H'), not str(k).startswith('P'), far(nodes[k][0], p)))
    q = nodes[ends[0]][0]
    faces[i] = round(math.degrees(math.atan2(q[0] - p[0], -(q[1] - p[1]))) % 360)


def loop(l, more=''):
    waves = ', '.join(f'{{ {n}, {d}, {a} }}' for n, d, a in l['waves'])
    return f"{{ x = {l['x']}, z = {l['z']}, radius = {l['radius']}, waves = {{ {waves} }}{more} }}"


REACH = math.ceil(max(max(map(abs, on(COAST, a))) for a in range(360)) / 10) * 10 + 40
q = lambda k: f'"{k}"' if isinstance(k, str) else str(k)
out = ['--!strict', '-- The layout of the island, written by scripts/layout.py: change it there, not here.', 'return {',
       f'\tReach = {REACH}, -- from the middle of the map to its edges', f'\tCoast = {loop(COAST)},', '\tWalls = {']
out += [f"\t\t{loop(w, f', tall = {w['tall']}, passes = {{ {', '.join(map(str, w['passes']))} }}')}," for w in WALLS]
out += ['\t},', '\tCanyons = {'] + [f'\t\t{{ x = {a}, z = {b}, r = {r} }},' for a, b, r in CANYONS]
out += ['\t},', '\tHomes = {'] + [f'\t\t{{ x = {x}, z = {z} }},' for x, z in homes]
out += ['\t},', '\tPlaces = {'] + [f'\t\t{{ level = {l}, x = {p[0]}, z = {p[1]}, face = {faces[i]} }},' for i, (l, p) in enumerate(camps)]
out += ['\t} :: { any },', '\tRoads = {'] + [f'\t\t{{ {q(a)}, {q(b)} }},' for a, b in roads] + ['\t} :: { { any } },', '}', '']
(ROOT / 'src/shared/Island.luau').write_text('\n'.join(out), newline='\n')

SIZE, SPAN = 1000, 3200
ys, xs = np.mgrid[0:SIZE:4, 0:SIZE:4]
colors = {0: (70, 170, 235), 1: (124, 200, 90), 2: (226, 140, 60), 3: (236, 180, 120), 4: (236, 244, 255), 5: (80, 66, 88)}
img = Image.new('RGB', (SIZE, SIZE)); draw = ImageDraw.Draw(img)
px = lambda p: ((p[0] / SPAN + .5) * SIZE, (p[1] / SPAN + .5) * SIZE)
for sy in range(0, SIZE, 4):
    for sx in range(0, SIZE, 4):
        x, z = (sx / SIZE - .5) * SPAN, (sy / SIZE - .5) * SPAN
        c = colors[0 if gap(COAST, x, z) > 0 else land(x, z)]
        if gap(COAST, x, z) < 0 and any(abs(gap(w, x, z)) < 20 for w in WALLS): c = (120, 112, 120)
        draw.rectangle((sx, sy, sx + 3, sy + 3), fill=c)
for a, b in roads: draw.line((px(nodes[a][0]), px(nodes[b][0])), fill=(255, 236, 170), width=4)
for h in homes: x, y = px(h); draw.rectangle((x - 11, y - 11, x + 11, y + 11), fill=(40, 90, 230), outline='white', width=2)
for l, p in camps: x, y = px(p); draw.ellipse((x - 10, y - 10, x + 10, y + 10), fill=(200, 40, 50), outline='white'); draw.text((x - 3, y - 6), str(l), fill='white')
(ROOT / 'options/.map').mkdir(parents=True, exist_ok=True)
img.save(ROOT / 'options/.map/island.png')
print(f'seed {SEED}: {len(homes)} homes, {len(camps)} camps, {len(roads)} roads')
print('home to boss, straight:', [round(far(h, camps[-1][1])) for h in homes])
