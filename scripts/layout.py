"""Lays out the world: a continent of green home land, woods and canyon, a sea to sail, and a frozen
continent with the crater. Mountains and rivers lie across the way, crossed on trails and bridges.
Writes src/shared/Layout.luau and draws options/map/outline.png to judge it by (about 40 s).
  python scripts/layout.py [seed]
Shores, barriers, trails and homes are placed by hand; the seed only scatters the camps."""
import heapq
import math, random, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SEED = int(sys.argv[1]) if len(sys.argv) > 1 else 3
rnd = random.Random(SEED)
WIDE, DEEP = 3100, 1400  # the part of the plan that is looked at
WEST, EAST = -2030, 3110  # the border, out in the water

# The plan was drawn on a narrower world; this widens each land without touching the homes.
GROW = [(-470, 0), (-150, 75), (175, 165), (550, 400), (1320, 400), (1575, 500), (2230, 690)]
def wide(x):
    return round(x + float(np.interp(x, [g[0] for g in GROW], [g[1] for g in GROW])))

# line: x = at + sum of amp * cos(360 * z / length + shift). loop: radius and waves (bulges, depth, direction).
# A barrier covers `half` studs on both sides of its line or loop; a lake (no half) all of its loop.
# trails: ways across, from the west (or outside) to the east (or inside). isles: dry land in the water.
def spin(loop, turn, out):
    r, t = reach(loop, turn) + out, math.radians(turn)
    return round(loop['x'] + math.sin(t) * r), round(loop['z'] - math.cos(t) * r)

def reach(loop, angle):
    return loop['radius'] * (1 + sum(d * math.cos(math.radians(n * (angle - at))) for n, d, at in loop['waves']))

LAKE = dict(x=wide(-150), z=110, radius=172, waves=[(2, .16, 70), (3, .09, 20), (5, .04, 0)])
ISLET = dict(x=wide(-150), z=110, radius=72, waves=[])
JUNGLE = dict(x=655, z=840, radius=285, waves=[(2, .12, 100), (3, .08, 40)])
CRATER = dict(x=wide(2000), z=170, radius=190, waves=[(2, .12, 20), (3, .08, 100)])
ROUGH = [(-1760,-120),(-1735,-560),(-1650,-900),(-1420,-1090),(-1080,-1010),(-790,-1130),(-480,-1260),(-190,-1120),(60,-940),(300,-1010),(500,-1190),(640,-1090),(780,-880),(1360,-960),(1470,-1190),(1710,-1270),(1980,-1130),(2140,-820),(2310,-500),(2220,-150),(2360,190),(2200,560),(1960,690),(1840,960),(1590,1110),(1390,1010),(900,840),(690,1040),(500,1290),(190,1250),(-60,1060),(-330,940),(-600,1070),(-900,1200),(-1180,1060),(-1450,1100),(-1690,860),(-1810,480),(-1700,180)]
def smoothloop(p, n=8):
    out = []
    for i in range(len(p)):
        a, b, c, d = p[i - 1], p[i], p[(i + 1) % len(p)], p[(i + 2) % len(p)]
        for k in range(n):
            t = k / n
            out.append(tuple(.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t ** 3) for j in (0, 1)))
    return out
COAST = smoothloop([(wide(x), z) for x, z in ROUGH])
CA = np.array(COAST); CB = np.roll(CA, -1, 0)
def shore(x, z):  # to the coast, less than zero on land
    d = CB - CA; t = np.clip(((x - CA[:, 0]) * d[:, 0] + (z - CA[:, 1]) * d[:, 1]) / (d ** 2).sum(1), 0, 1)
    m = np.hypot(CA[:, 0] + d[:, 0] * t - x, CA[:, 1] + d[:, 1] * t - z).min()
    cross = ((CA[:, 1] > z) != (CB[:, 1] > z)) & (x < CA[:, 0] + (z - CA[:, 1]) / (CB[:, 1] - CA[:, 1] + 1e-9) * d[:, 0])
    return -m if cross.sum() % 2 else m
ISLANDS = [dict(x=-1830, z=-1120, radius=70, waves=[(2,.2,30),(3,.1,0)]), dict(x=-20, z=-1240, radius=56, waves=[(3,.15,60)]), dict(x=-240, z=1200, radius=80, waves=[(2,.22,70)]), dict(x=2260, z=930, radius=95, waves=[(2,.2,120),(5,.06,0)]), dict(x=2320, z=-960, radius=66, waves=[(2,.2,20)]), dict(x=-1240, z=1270, radius=50, waves=[(3,.12,0)])]
ISLANDS += [dict(x=860, z=-300, radius=62, waves=[(3,.16,10)]), dict(x=1090, z=-800, radius=74, waves=[(2,.2,50)]), dict(x=1010, z=270, radius=84, waves=[(3,.15,80),(5,.06,0)]), dict(x=1130, z=850, radius=58, waves=[(2,.2,120)]), dict(x=1190, z=-240, radius=44, waves=[(3,.12,0)])]
for i in ISLANDS: i['x'] = wide(i['x'])
def rel(l, pts): return [(round(line(l, z) + u), z) for u, z in pts]
def line(l, z): return l['at'] + sum(a * math.cos(math.radians(360 * z / n + s)) for a, n, s in l['waves'])
L1 = dict(at=-470, waves=[(100, 1250, 200), (45, 560, 60), (60, 4400, -90)])
L2 = dict(at=wide(175), waves=[(85, 1000, 330), (34, 430, 90), (120, 4400, 90)])
L3 = dict(at=wide(935), waves=[(80, 1500, 150), (26, 600, 40), (90, 4400, -90)])
L4 = dict(at=wide(1575), waves=[(70, 1250, 100), (34, 520, 300), (80, 4400, -90)])
ICE = dict(x=wide(1850), z=-230, radius=110, waves=[(2,.22,60),(3,.08,0)])
BARRIERS = [
    dict(name='Green Mountains', kind='mountain', line=L1, half=100, tall=88, trails=[
        rel(L1, [(-128, -610), (-60, -640), (-30, -770), (45, -775), (72, -650), (134, -620)]),
        rel(L1, [(-128, 0), (-45, 60), (40, -40), (130, 0)]),
        rel(L1, [(-128, 610), (-60, 590), (-20, 700), (50, 740), (126, 700)])]),
    dict(name='Mirror Lake', kind='water', loop=LAKE, isles=[ISLET], water=20,
         trails=[[spin(LAKE, 268, 10), spin(ISLET, 268, -8)], [spin(ISLET, 95, -8), spin(LAKE, 95, 10)]]),
    dict(name='Red River', kind='water', line=L2, half=26, water=20, trails=[-590, -60, 520]),
    dict(name='The Sea', kind='water', line=L3, half=385, isles=ISLANDS, water=2, trails=[-560, -20, 540]),
    dict(name='Frozen Wall', kind='mountain', line=L4, half=100, tall=100, trails=[
        rel(L4, [(-128, -640), (-65, -650), (-35, -770), (40, -780), (70, -650), (134, -630)]),
        rel(L4, [(-128, 20), (-45, -45), (45, 55), (130, 20)]),
        rel(L4, [(-128, 560), (-65, 550), (-35, 670), (40, 680), (66, 550), (134, 530)])]),
    dict(name='Ice Lake', kind='water', loop=ICE, water=56, trails=[]),
    dict(name='Crater Rim', kind='mountain', loop=CRATER, half=34, tall=66, trails=[[spin(CRATER, a, 66), spin(CRATER, a, -66)] for a in (262, 350, 130)]),
]
RIDGE, LAKES, RIVER, SEA, WALL, ICY, RIM = BARRIERS
LANDS = {1: 'Sunny Meadow', 2: 'Autumn Woods', 3: 'Red Canyon', 4: 'Frozen Peaks', 5: 'The Crater', 6: 'Gloop Jungle', 7: 'Cold Coast'}

TOWN = (-1400, 0)
# the first ones are filled first: near the town and the front
HOMES = [(-1140, -215), (-1140, 215), (-1450, -430), (-1450, 430), (-1140, -645), (-1140, 645), (-1450, -850), (-1450, 850)]
FIXED = [(2, ISLET['x'], ISLET['z'], 2, None), (5, JUNGLE['x'], JUNGLE['z'], 6, 'King Gloop'), (5, wide(1880), -760, 4, 'Bonejaw'), (5, CRATER['x'], CRATER['z'], 5, 'Old Kaboom')]
COUNTS = {1: 13, 2: 10, 3: 8, 4: 7}
RADIUS = {level: 20 + level * 3 for level in range(1, 6)}


def loopgap(loop, x, z):  # studs outside the loop, less than zero inside
    dx, dz = x - loop['x'], z - loop['z']
    angle = math.degrees(math.atan2(dx, -dz))
    r = reach(loop, angle)
    lean = loop['radius'] * sum(-d * n * math.sin(math.radians(n * (angle - at))) for n, d, at in loop['waves']) / r
    return (math.hypot(dx, dz) - r) / math.sqrt(1 + lean * lean)


def line(l, z):
    return l['at'] + sum(a * math.cos(math.radians(360 * z / n + s)) for a, n, s in l['waves'])


def side(b, x, z):  # less than zero: west of the line
    l = b['line']
    lean = sum(-a * 2 * math.pi / n * math.sin(math.radians(360 * z / n + s)) for a, n, s in l['waves'])
    return (x - line(l, z)) / math.sqrt(1 + lean * lean)


def gap(b, x, z):  # to the edge of a barrier, less than zero in it
    if 'line' in b: g = abs(side(b, x, z)) - b['half'] * (1 + (.2 * math.sin(z / 105 + b['line']['at']) if b['kind'] == 'mountain' else 0) + (.12 * (abs(z) / 900) ** 4 if b['name'] == 'The Sea' else 0))
    elif 'half' in b: g = abs(loopgap(b['loop'], x, z)) - b['half']
    else: g = loopgap(b['loop'], x, z)
    return max([g] + [-loopgap(i, x, z) for i in b.get('isles', [])])


# Bridges given by their z: from bank to bank, and over the island in between.
def edge(b, z, way):
    x = line(b['line'], z)
    while gap({k: v for k, v in b.items() if k != 'isles'}, x, z) < 12: x += way * 2
    return x
for b in (RIVER, SEA):
    out = []
    for z in b['trails']:
        west, east = edge(b, z, -1), edge(b, z, 1)
        isle = next((i for i in b.get('isles', []) if i['z'] == z), None)
        if isle:
            out += [[(round(west), z), spin(isle, 270, -8)], [spin(isle, 90, -8), (round(east), z)]]
        else: out.append([(round(west), z), (round(east), z)])
    b['trails'] = out


def land(x, z):
    w = 22 * math.sin(x / 61 + z / 97) + 14 * math.sin(z / 43 - x / 71); x, z = x + w * .6, z + w * .5
    if loopgap(JUNGLE, x, z) < 0: return 6
    if side(RIDGE, x, z) < 0: return 1
    if side(RIVER, x, z) < 0: return 2
    if side(SEA, x, z) < 0: return 3
    if side(WALL, x, z) < 0: return 7
    return 5 if loopgap(CRATER, x, z) < 0 else 4


def far(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def room(x, z):
    return min([-shore(x, z)] + [gap(b, x, z) for b in BARRIERS])


ends = [p for b in BARRIERS for t in b['trails'] for p in (t[0], t[-1])]
camps = list(FIXED)
for level, count in COUNTS.items():
    apart, clear = {1: (185, 66), 2: (215, 70), 3: (215, 70), 4: (230, 70)}[level]
    while sum(c[0] == level for c in camps) < count + (level == 2):
        for _ in range(20000):
            x, z = round(rnd.uniform(-WIDE, WIDE)), round(rnd.uniform(-DEEP, DEEP))
            if level == 1 and x < -960: continue  # the homes keep their quiet green land
            if land(x, z) != level or room(x, z) < clear + RADIUS[level] * .4 or -shore(x, z) < 95 or level == 1 and abs(z) > 960: continue
            if all(far((x, z), c[1:3]) > apart for c in camps) and all(far((x, z), p) > RADIUS[level] + 45 for p in ends) and all(far((x, z), h) > 190 for h in HOMES): break
        else: raise SystemExit(f'no room for a level {level} camp; try another seed')
        camps.append((level, x, z, level, None))
camps.sort(key=lambda c: (c[0], c[1]))

# Roads: inside each land the nearest places are joined until all hang together, plus a few loops,
# so there is more than one way. Trails and bridges join the lands.
nodes, group = {}, {}
def node(name, p, g): nodes[name] = p; group[name] = g
for i, h in enumerate(HOMES): node(f'H{i + 1}', (h[0] + 62, h[1]), 1)
node('Town', (TOWN[0] + 74, 0), 1)
for i, p in enumerate([(-290, -100), (-290, 330), (170, -120), (150, 340)]): node(f'Way{i + 1}', p, 2)  # round the lake
for i, z in enumerate(range(-640, 641, 160)): node(f'Coast{i + 1}', (round((line(SEA['line'], z) + 385 + line(WALL['line'], z) - 100) / 2), z), 7)
for i, c in enumerate(camps): node(i + 1, (c[1], c[2]), 'islet' if (c[1], c[2]) == (ISLET['x'], ISLET['z']) else 3 if c[3] == 6 else c[3])
roads, trails = [], []
def zone(p):
    if loopgap(ISLET, *p) < 0: return 'islet'
    return {6: 3}.get(land(*p), land(*p))
for i, b in enumerate(BARRIERS):
    for j, t in enumerate(b['trails']):
        for k, p in (('a', t[0]), ('b', t[-1])): node(f'T{i}-{j}{k}', p, zone(p))
        trails += [(p, q, 'boat' if b['name'] == 'The Sea' else b['kind']) for p, q in zip(t, t[1:])]
solid = [(h, 58, f'H{i + 1}') for i, h in enumerate(HOMES)] + [((c[1], c[2]), RADIUS[c[0]] + 24, i + 1) for i, c in enumerate(camps)] + [(TOWN, 70, 'Town')]


G = 18
NX, NZ = int(WIDE * 2 / G), int(DEEP * 2 / G)
def cell(p): return int((p[0] + WIDE) / G), int((p[1] + DEEP) / G)
def mid(c): return (c[0] + .5) * G - WIDE, (c[1] + .5) * G - DEEP
cost = {}
for a in range(NX):
    for b in range(NZ):
        p = mid((a, b))
        k = room(*p)
        if k < 14: continue
        if any(far(p, o) < q - 6 for o, q, _ in solid): continue
        cost[a, b] = 1 + 1.1 * (math.sin(p[0] / 83 + 2) * math.sin(p[1] / 71) + 1) + (1.5 if k < 40 else 0)
used = set()
def walk(a, b):
    s, e = cell(nodes[a]), cell(nodes[b])
    ok = lambda c: c in cost or far(mid(c), nodes[a]) < 85 or far(mid(c), nodes[b]) < 85
    todo, best, back = [(0, 0, s)], {s: 0}, {}
    while todo:
        _, d, c = heapq.heappop(todo)
        if c == e: break
        if d > best[c]: continue
        for u in (-1, 0, 1):
            for v in (-1, 0, 1):
                n = c[0] + u, c[1] + v
                if not (u or v) or not ok(n): continue
                w = d + math.hypot(u, v) * (cost.get(n, 2.5) * (.35 if n in used else 1))
                if w < best.get(n, 1e9): best[n] = w; back[n] = c; heapq.heappush(todo, (w + math.hypot(n[0] - e[0], n[1] - e[1]) * .35, w, n))
    if e not in best: return None
    out = [e]
    while out[-1] != s: out.append(back[out[-1]])
    used.update(out)
    return [nodes[a]] + [mid(c) for c in out[::-1][1:-1]] + [nodes[b]], best[e]
ways = []
for g in sorted(set(group.values()), key=str):
    names = [k for k in nodes if group[k] == g and str(k)[:3] not in ('Way', 'Coa')]
    if len(names) < 2: continue
    links = sorted((far(nodes[a], nodes[b]), str(a), str(b), a, b) for i, a in enumerate(names) for b in names[i + 1:])
    head = {k: k for k in names}; got = {k: [] for k in names}
    def top(k):
        while head[k] != k: k = head[k]
        return k
    for d, _, _, a, b in links:
        if top(a) != top(b) or (d < 420 and len(got[a]) < 2 and len(got[b]) < 3 and not set(got[a]) & set(got[b])):
            w = walk(a, b)
            if not w: continue
            head[top(a)] = top(b); got[a].append(b); got[b].append(a); ways.append(w[0]); roads.append((a, b))
    if len({top(k) for k in names}) > 1: raise SystemExit(f'land {g} falls apart: ' + str([(k, nodes[k]) for k in names if top(k) != top(names[0])]))

# Corners that lead nowhere are not roads.
while True:
    loose = [r for r in roads if any(str(k)[0] in 'WC' and sum(k in o for o in roads) < 2 for k in r)]
    if not loose: break
    roads = [r for r in roads if r not in loose]

# Camps look toward a road that reaches them, from the west if there is one.
faces = []
for i, c in enumerate(camps):
    p = (c[1], c[2])
    near = [(w if a == i + 1 else w[::-1])[min(5, len(w) - 1)] for (a, b), w in zip(roads, ways) if i + 1 in (a, b)]
    q = min(near, key=lambda n: (n[0] > p[0] - 10, far(n, p)))
    faces.append(round(math.degrees(math.atan2(q[0] - p[0], -(q[1] - p[1]))) % 360))


def soft(w):  # rounds the corners of a walked road
    w = [np.array(p, float) for p in w]
    for _ in range(3): w = [w[0]] + [(w[i - 1] + 2 * w[i] + w[i + 1]) / 4 for i in range(1, len(w) - 1)] + [w[-1]]
    return w


def few(w, off=5):  # the same line with as few points as possible
    if len(w) < 3: return w
    a, b = w[0], w[-1]; d = b - a; n = np.hypot(*d) or 1
    gaps = [abs(d[0] * (p[1] - a[1]) - d[1] * (p[0] - a[0])) / n for p in w[1:-1]]
    k = int(np.argmax(gaps)) + 1
    return [a, b] if gaps[k - 1] < off else few(w[:k + 1], off)[:-1] + few(w[k:], off)


# ---- the Luau file. There the middle of the world is x = 0.
MID, HALF = (WEST + EAST) // 2, (EAST - WEST) // 2
mx = lambda x: round(x - MID)
trio = lambda ws: '{ ' + ', '.join('{ %g, %g, %g }' % w for w in ws) + ' }'
def lualoop(l): return f"{{ x = {mx(l['x'])}, z = {l['z']}, radius = {l['radius']}, waves = {trio(l['waves'])} }}"
out = ['--!strict', '-- The layout of the world, written by scripts/layout.py: change it there, not here.', 'return {',
       f'\tWide = {HALF}, -- from the middle to the border in the east and west', f'\tDeep = {DEEP}, -- the same, north and south', '\tBarriers = {']
for b in BARRIERS:
    out.append(f"\t\t{{ name = \"{b['name']}\", kind = \"{b['kind']}\",")
    out.append('\t\t\t' + (f"line = {{ at = {mx(b['line']['at'])}, waves = {trio(b['line']['waves'])} }}" if 'line' in b else f"loop = {lualoop(b['loop'])}") + ',')
    out.append('\t\t\t' + ', '.join(f'{k} = {b[k]}' for k in ('half', 'tall', 'water') if k in b) + ',')
    if 'line' in b and b['kind'] == 'mountain': out.append(f"\t\t\tswell = {b['line']['at'] % 6.283185:.3f},")
    if b is SEA: out.append('\t\t\tocean = true,')
    if b.get('isles'): out.append(f"\t\t\tisles = {{ {', '.join(map(lualoop, b['isles']))} }},")
    out.append('\t\t\ttrails = {')
    out += [f"\t\t\t\t{{ {', '.join('{ %d, %d }' % (mx(p[0]), p[1]) for p in t)} }}," for t in b['trails']]
    out += ['\t\t\t},', '\t\t},']
out += ['\t} :: { any },', f'\tJungle = {lualoop(JUNGLE)},', f'\tTown = {{ x = {mx(TOWN[0])}, z = {TOWN[1]} }},', '\tHomes = {'] + [f'\t\t{{ x = {mx(x)}, z = {z} }},' for x, z in HOMES]
out += ['\t},', '\tPlaces = {']
for i, (level, x, z, place, beast) in enumerate(camps):
    more = (f', land = {place}' if place != level else '') + (f', beast = "{beast}"' if beast else '')
    out.append(f'\t\t{{ level = {level}, x = {mx(x)}, z = {z}, face = {faces[i]}{more} }},')
out += ['\t} :: { any },', '\tRoads = { -- from x, z to x, z, and on']
for w in ways: out.append('\t\t{ ' + ', '.join('%d, %d' % (mx(p[0]), round(p[1])) for p in few(soft(w))) + ' },')
# How far the coast is, every 32 studs, in half studs from -1024: two letters for each spot.
ABC = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+-'
STEP, PAST = 32, 288
cols, rows = 2 * math.ceil((HALF + PAST) / STEP) + 1, 2 * math.ceil((DEEP + PAST) / STEP) + 1
text_ = []
for j in range(rows):
    for i in range(cols):
        v = shore((i - cols // 2) * STEP + MID, (j - rows // 2) * STEP)
        k = int(round((max(-1023, min(1023, v)) + 1024) * 2)); text_.append(ABC[k // 64] + ABC[k % 64])
out += ['\t} :: { { number } },', f'\tShore = {{ step = {STEP}, cols = {cols}, rows = {rows}, data = "{"".join(text_)}" }},', '}', '']
(ROOT / 'src/shared/Layout.luau').write_text('\n'.join(out), newline='\n')

# ---- the drawing
S, SKIRT, TOP = .44, 20, 110
W, H = int((WIDE + SKIRT) * 2 * S), int((DEEP + SKIRT) * 2 * S)
img = Image.new('RGB', (W, H + TOP), (250, 246, 232)); draw = ImageDraw.Draw(img)
px = lambda p: ((p[0] + WIDE + SKIRT) * S, (p[1] + DEEP + SKIRT) * S + TOP)
font = lambda n: ImageFont.truetype('C:/Windows/Fonts/ariblk.ttf', n)
COLOR = {1: (124, 200, 90), 2: (226, 140, 60), 3: (236, 180, 120), 4: (236, 244, 255), 5: (84, 72, 92), 6: (60, 160, 80), 7: (214, 226, 236)}
for sy in range(0, H, 4):
    for sx in range(int((WEST - 60 + WIDE) * S), W, 4):
        x, z = sx / S - WIDE - SKIRT, sy / S - DEEP - SKIRT
        c = COLOR[land(x, z)]
        sh = shore(x, z); isle = min(loopgap(i, x, z) for i in ISLANDS); sh = min(sh, isle)
        if gap(BARRIERS[3], x, z) < 0 and sh > -60: sh = max(sh, 40)
        sh = min(sh, isle)
        if sh > 0:
            draw.rectangle((sx, sy + TOP, sx + 3, sy + TOP + 3), fill=(130, 205, 242) if sh < 26 else (66, 160, 226) if sh < 110 else (50, 140, 210)); continue
        if isle < 0 and gap(BARRIERS[3], x, z) < 0: c = COLOR[1]
        if sh > -14: c = (240, 220, 160)
        for b in BARRIERS:
            g = gap(b, x, z)
            if isle < 0 and b['name'] == 'The Sea': continue
            if 0 <= g < 13 and b['kind'] == 'water': c = (240, 220, 160)
            if g < 0:
                if b['kind'] == 'water': c = (66, 160, 226) if g < -8 else (130, 200, 240)
                else:
                    t = min(1, -g / 60); c = tuple(int(p + (q - p) * t) for p, q in zip((132, 138, 132), (92, 96, 104)))
        draw.rectangle((sx, sy + TOP, sx + 3, sy + TOP + 3), fill=c)
rnd2 = random.Random(1)
for b in (RIDGE, WALL, RIM):  # little peaks
    for _ in range(900):
        x, z = rnd2.uniform(-WIDE, WIDE), rnd2.uniform(-DEEP, DEEP)
        ways_ = min(math.hypot(x - (p[0] + (q[0] - p[0]) * t), z - (p[1] + (q[1] - p[1]) * t)) for tr in b['trails'] for p, q in zip(tr, tr[1:]) for t in (0, .25, .5, .75, 1))
        if gap(b, x, z) < -16 and ways_ > 34 and shore(x, z) < -25:
            a, c = px((x, z)); draw.polygon((a - 13, c + 9, a, c - 15, a + 13, c + 9), fill=(120, 126, 134), outline=(70, 74, 84)); draw.polygon((a - 5, c - 6, a, c - 15, a + 5, c - 6), fill='white')
def curve(w):
    w = [np.array(p, float) for p in w]
    for _ in range(3): w = [w[0]] + [(w[i - 1] + 2 * w[i] + w[i + 1]) / 4 for i in range(1, len(w) - 1)] + [w[-1]]
    return [px(p) for p in w]
for w in ways: draw.line(curve(w), fill=(214, 178, 110), width=10, joint='curve')
for w in ways: draw.line(curve(w), fill=(255, 236, 170), width=6, joint='curve')
for p, q, kind in trails:
    if kind == 'water': draw.line((px(p), px(q)), fill=(150, 92, 48) if kind == 'water' else (255, 214, 110), width=12 if kind == 'water' else 8)
for b in BARRIERS:
    if b['kind'] == 'mountain':
        for t in b['trails']:
            w = [(a[0] + (c[0] - a[0]) * k / 6, a[1] + (c[1] - a[1]) * k / 6) for a, c in zip(t, t[1:]) for k in range(6)] + [t[-1]]
            draw.line(curve(w), fill=(120, 84, 40), width=12, joint='curve'); draw.line(curve(w), fill=(255, 214, 110), width=8, joint='curve')
for p, q, kind in trails:
    if kind != 'boat': continue
    a, c = np.array(p, float), np.array(q, float); long = np.hypot(*(c - a)); u = (c - a) / long
    k = 44
    while k < long - 44: draw.line((px(a + u * k), px(a + u * min(k + 16, long - 44))), fill='white', width=5); k += 30
    for o, d in ((a, u), (c, -u)): draw.line((px(o - d * 14), px(o + d * 40)), fill=(120, 72, 36), width=16); draw.line((px(o + d * 32 + np.array([0, -17])), px(o + d * 32 + np.array([0, 17]))), fill=(120, 72, 36), width=12)
    x, y = px((a + c) / 2)
    draw.polygon((x - 21, y + 3, x + 21, y + 3, x + 13, y + 15, x - 13, y + 15), fill=(150, 88, 44), outline='white'); draw.line((x, y + 3, x, y - 24), fill=(90, 54, 30), width=4); draw.polygon((x + 3, y - 23, x + 3, y - 3, x + 19, y - 4), fill='white', outline=(40, 90, 200))
def text(p, words, size, fill='white', dy=0):
    x, y = px(p); draw.text((x, y + dy), words, font=font(size), fill=fill, anchor='mm', stroke_width=4, stroke_fill=(30, 32, 46), align='center')
for i, h in enumerate(HOMES):
    x, y = px(h); draw.rectangle((x - 19, y - 19, x + 19, y + 19), fill=(36, 100, 236), outline='white', width=3); text(h, str(i + 1), 17)
x, y = px(TOWN); draw.ellipse((x - 42, y - 42, x + 42, y + 42), fill=(255, 208, 70), outline='white', width=4)
text(TOWN, 'TOWN', 20); text(TOWN, 'shop + egg shop', 17, dy=60)
for level, cx, cz, _, beast in camps:
    x, y = px((cx, cz)); r = 24 if beast else 15
    draw.ellipse((x - r, y - r, x + r, y + r), fill=(150, 30, 190) if beast else (206, 44, 50), outline='white', width=3); text((cx, cz), str(level), 20 if beast else 16)
    if beast: text((cx, cz), {'King Gloop': 'Jungle Ruin', 'Bonejaw': 'Frozen Bowl', 'Old Kaboom': 'Volcano Throne'}[beast] + '\n' + beast, 16, dy=52)
for at, words in (((-1290, -950), 'GREEN HOME LAND'), ((-800, -1000), 'LEVEL 1'), ((line(L1, -950), -950), 'GREEN\nMOUNTAINS'), ((60, -960), 'AUTUMN\nWOODS'), ((700, -950), 'RED\nCANYON'), ((line(L3, 480), 420), 'THE GREAT SEA'), ((line(L4, -960), -960), 'FROZEN\nWALL'), ((2420, -1040), 'FROZEN PEAKS'), ((JUNGLE['x'], JUNGLE['z'] - 165), 'JUNGLE')): text(at, words, 20)
text((ICE['x'], ICE['z']), 'Ice Lake', 15)
text((LAKE['x'], LAKE['z'] + 125), 'Mirror Lake', 16); text((line(L2, 800), 800), 'Red River', 16)
img = img.crop((int((WEST - 60 + WIDE) * S), 0, W, H + TOP)); draw = ImageDraw.Draw(img)
draw.text((24, 16), 'Clone Army: one journey from west to east', font=font(34), fill=(36, 40, 56))
draw.text((26, 66), 'Blue: homes.  Red: camps with their level.  Purple: bosses.  Yellow: roads and mountain trails.  Brown: river and lake bridges.  Small ships: boat routes between docks.  The border lies out in the water.', font=font(17), fill=(80, 84, 100))
(ROOT / 'options/map').mkdir(parents=True, exist_ok=True)
img.save(ROOT / 'options/map/outline.png')
print(f'seed {SEED}: {len(HOMES)} homes, {len(camps)} camps, {len(roads)} roads, {len(trails)} trail pieces')
print('home to nearest level 1 camp:', [round(min(far(h, c[1:3]) for c in camps if c[0] == 1)) for h in HOMES])

# How long the journey takes without a fight: running on land, sailing at sea (Config.RunSpeed, BoatSpeed).
length = lambda w: sum(far(p, q) for p, q in zip(w, w[1:]))
links = [(a, b, length(w) / 34) for (a, b), w in zip(roads, ways)]
links += [(f'T{i}-{j}a', f'T{i}-{j}b', length(t) / (48 if b is SEA else 34)) for i, b in enumerate(BARRIERS) for j, t in enumerate(b['trails'])]
def seconds(home):
    best = {home: 0}
    for _ in range(len(nodes)):
        for a, b, t in links:
            for p, q in ((a, b), (b, a)):
                if p in best and best[p] + t < best.get(q, 1e9): best[q] = best[p] + t
    return best
for home in ('H1', 'H8'):
    t = seconds(home)
    print(home, 'seconds to the nearest camp of each level:', {level: round(min(t[i + 1] for i, c in enumerate(camps) if c[0] == level)) for level in range(1, 6)}, 'bosses:', {c[4]: round(t[i + 1]) for i, c in enumerate(camps) if c[4]})
