"""The same five player classes in different art styles, for the owner to choose from; nothing here is in the game.
Run: blender --background --factory-startup --python art/models/styles.py -- <style>     (anime chibi voxel lowpoly real blocks slim)
Gives options/models/57-style-<style>.png and .blend, one scene each; look.py opens them all at once."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
from modern import *
import modern
from people import Face

STYLE = sys.argv[sys.argv.index("--") + 1]
TITLE = {"anime": "A  ANIME", "chibi": "B  CHIBI TOY", "voxel": "C  VOXEL CUBES", "lowpoly": "D  LOW POLY", "real": "E  REALISTIC", "blocks": "F  CLASSIC ROBLOX BLOCKS", "slim": "G  SLIM ADVENTURERS, LONG WEAPONS"}[STYLE]
SHAPE = {  # legs, body, width, depth, head, hands
    "anime": (0.98, 0.94, 1.0, 1.02, 0.80, 1.1), "chibi": (0.50, 0.66, 1.16, 1.3, 1.5, 1.5), "voxel": (0.66, 0.84, 1.3, 1.45, 1.22, 1.6),
    "lowpoly": (0.9, 0.94, 1.14, 1.16, 0.80, 1.25), "real": (1.0, 1.0, 1.08, 1.08, 0.60, 1.05), "blocks": (0.78, 0.92, 1.2, 1.26, 0.94, 1.28), "slim": (1.0, 0.94, 0.97, 1.06, 0.66, 1.08)}
modern.LEGS_Y, modern.BODY_Y, modern.WIDE, modern.DEEP, modern.SKULL, modern.HAND = SHAPE[STYLE]
FLOOR = {"anime": (0.62, 0.42, 0.62), "chibi": (0.86, 0.50, 0.42), "voxel": (0.16, 0.42, 0.22), "lowpoly": (0.14, 0.42, 0.46), "real": (0.16, 0.17, 0.19), "blocks": (0.10, 0.30, 0.58), "slim": (0.30, 0.25, 0.18)}[STYLE]
EYES = {"Knight": (40, 130, 230), "Steel Guard": (230, 150, 30), "Forest Hood": (40, 170, 80), "Mountain Man": (150, 90, 40), "Crystal Sage": (140, 80, 230)}
now = [""]  # whose face is being drawn


# -- faces --------------------------------------------------------------------------------------------

def anime_eyes(f, *a, **k):
    kit.PAL["iris"] = EYES[now[0]]
    kit.PAL["iris_d"] = tuple(int(c * 0.45) for c in EYES[now[0]])
    for s in SIDES:
        u = s * 0.225
        f.pill(u, 0.60, 0.235, 0.36, "white")
    for s in SIDES:
        u = s * 0.215
        f.pill(u, 0.59, 0.175, 0.32, "iris_d")
    for s in SIDES:
        f.pill(s * 0.215, 0.55, 0.15, 0.22, "iris")
    for s in SIDES:
        f.pill(s * 0.215, 0.60, 0.075, 0.14, "ink")
    for s in SIDES:
        f.pill(s * 0.215 - 0.04, 0.68, 0.065, 0.1, "white")
        f.pill(s * 0.215 + 0.04, 0.50, 0.035, 0.05, "white")
        f.stroke(lambda u, s=s: 0.775 - 2.6 * (u - s * 0.23) ** 2 + 0.12 * (u * s - 0.23), s * 0.225 - 0.145, s * 0.225 + 0.145, 0.055, "ink", 10)


def toy_eyes(f, *a, **k):
    for s in SIDES:
        f.pill(s * 0.235, 0.52, 0.17, 0.27, "ink")
    for s in SIDES:
        f.pill(s * 0.235 - 0.03, 0.585, 0.07, 0.085, "white")
        f.pill(s * 0.235 + 0.035, 0.455, 0.032, 0.04, "white")
        f.pill(s * 0.40, 0.34, 0.13, 0.07, "blush")


def patch(f, u, v, w, h, color):
    """A flat rectangle that follows the round of the face."""
    us = [u - w / 2 + w * i / 6 for i in range(7)]
    f.strip([(q, v + h / 2) for q in us], [(q, v - h / 2) for q in us], color)


def cube_eyes(f, *a, **k):
    for s in SIDES:
        patch(f, s * 0.25, 0.62, 0.17, 0.27, "ink")


def real_eyes(f, *a, **k):
    n = 10
    for s in SIDES:
        us = [s * 0.235 - 0.105 + 0.21 * i / n for i in range(n + 1)]
        arch = lambda u, h: h * math.sqrt(max(0, 1 - ((u - s * 0.235) / 0.107) ** 2))
        f.strip([(u, 0.655 + arch(u, 0.05)) for u in us], [(u, 0.655 - arch(u, 0.035)) for u in us], "eyewhite")
    for s in SIDES:
        f.pill(s * 0.235, 0.662, 0.072, 0.076, "iris")
    for s in SIDES:
        f.pill(s * 0.235, 0.662, 0.034, 0.036, "ink")
        f.stroke(lambda u, s=s: 0.655 + 0.055 * math.sqrt(max(0, 1 - ((u - s * 0.235) / 0.125) ** 2)), s * 0.235 - 0.115, s * 0.235 + 0.115, 0.022, "brown_d", 10)
    # nose and lips
    f.g.rings([[(-0.035, 4.70, -0.58), (0.035, 4.70, -0.58), (0.02, 4.70, -0.625), (-0.02, 4.70, -0.625)],
               [(-0.055, 4.52, -0.58), (0.055, 4.52, -0.58), (0.03, 4.52, -0.68), (-0.03, 4.52, -0.68)],
               [(-0.095, 4.43, -0.57), (0.095, 4.43, -0.57), (0.05, 4.42, -0.72), (-0.05, 4.42, -0.72)],
               [(-0.07, 4.39, -0.58), (0.07, 4.39, -0.58), (0.03, 4.385, -0.66), (-0.03, 4.385, -0.66)]], kit.PAL.get("_skin", "skin"), bevel=0.012)
    f.stroke(lambda u: 0.262 - 0.15 * u * u, -0.14, 0.14, 0.05, "lip", 10)
    f.stroke(lambda u: 0.265, -0.15, 0.15, 0.014, "ink", 8)


def quiet(*a, **k):
    pass


OLD = {n: getattr(Face, n) for n in ("brows", "smile", "grin", "eyes")}
if STYLE == "anime":
    Face.eyes = anime_eyes
    Face.brows = lambda f, slant=0.0, **k: OLD["brows"](f, slant * 0.7, v=0.90, w=0.035, half=0.12, gap=0.235, color=k.get("color", "ink"))
    Face.smile = lambda f, w=0.2, **k: OLD["smile"](f, 0.09, 0.25, 2.6, 0.03, skew=k.get("skew", 0) * 0.5)
elif STYLE == "chibi":
    Face.eyes = toy_eyes
    Face.brows = lambda f, slant=0.0, **k: OLD["brows"](f, slant * 0.6, v=0.76, w=0.045, half=0.085, gap=0.24, color=k.get("color", "ink"))
    Face.smile = lambda f, **k: OLD["smile"](f, 0.10, 0.28, 4.0, 0.045)
elif STYLE == "voxel":
    Face.eyes, Face.brows = cube_eyes, quiet
    Face.smile = lambda f, **k: patch(f, 0, 0.26, 0.34, 0.115, "red_d")
elif STYLE == "lowpoly":
    Face.eyes = lambda f, *a, **k: [patch(f, s * 0.23, 0.62, 0.13, 0.13, "ink") for s in SIDES]
    Face.brows = lambda f, slant=0.0, **k: [f.strip([(s * 0.23 - s * 0.12, 0.84 - slant * 0.1), (s * 0.23 + s * 0.12, 0.84 + slant * 0.1)][::s], [(s * 0.23 - s * 0.12, 0.77 - slant * 0.1), (s * 0.23 + s * 0.12, 0.77 + slant * 0.1)][::s], k.get("color", "brown_d")) for s in SIDES]
    Face.smile = lambda f, **k: patch(f, 0, 0.29, 0.26, 0.05, "lip")
elif STYLE == "real":
    Face.eyes = real_eyes
    Face.brows = lambda f, slant=0.0, **k: OLD["brows"](f, slant * 0.35, v=0.80, w=0.05, half=0.13, gap=0.24, color=k.get("color", "brown_d"))
    Face.smile, Face.grin = quiet, quiet

# -- colours ---------------------------------------------------------------------------------------------

P = kit.PAL
P.update(iris=(70, 110, 130), iris_d=(20, 30, 40), blush=(255, 150, 130), lip=(176, 96, 84), eyewhite=(222, 216, 206))
if STYLE == "anime":
    P.update(skin=(255, 222, 196), skin_tan=(244, 200, 164), gold=(255, 206, 84), steel_l=(222, 230, 244), steel=(168, 182, 210), green=(64, 168, 96), red=(228, 52, 62), blue=(36, 112, 220), purple=(126, 76, 214), navy=(44, 54, 104))
elif STYLE == "chibi":
    P.update(skin=(255, 212, 176), red=(240, 92, 88), blue=(74, 150, 232), blue_d=(52, 104, 184), green=(104, 190, 112), green_d=(66, 146, 88), green_l=(170, 222, 128), purple=(158, 118, 232), purple_d=(108, 76, 178), navy=(70, 88, 150),
             steel_l=(224, 230, 240), steel=(178, 188, 208), steel_d=(126, 138, 164), iron=(98, 108, 132), gold=(255, 212, 96), leather=(168, 112, 74), leather_d=(122, 80, 56), brown=(150, 102, 70), brown_d=(108, 72, 54))
elif STYLE == "lowpoly":
    P.update(skin=(236, 178, 134), gold=(232, 176, 62), yellow=(232, 180, 58))
elif STYLE == "real":
    for n, c in list(P.items()):  # paint becomes cloth, leather and worn metal
        if n in ("iris", "iris_d", "lip", "eyewhite", "ink"):
            continue
        g = sum(c) / 3
        P[n] = tuple(max(0, min(255, int((g + (q - g) * 0.7) * 0.95))) for q in c)
    P.update(skin=(226, 176, 146), skin_tan=(206, 156, 124), gold=(176, 130, 62), gold_d=(136, 98, 46), yellow=(168, 124, 58), brass=(160, 116, 56), steel_l=(196, 200, 206), steel=(160, 165, 172), steel_d=(108, 113, 122), iron=(78, 82, 90),
             orange=(120, 62, 30), cream=(168, 152, 126), white=(190, 188, 182), red=(112, 24, 22), sky=(70, 170, 205), cyan=(54, 130, 165), snow=(190, 196, 202))
if STYLE == "slim":
    P.update(skin=(238, 200, 164), skin_tan=(206, 156, 118), navy=(24, 34, 66), blue_d=(30, 52, 98), red_d=(112, 18, 24), red=(160, 26, 30), green_d=(24, 66, 42), green=(38, 96, 58), purple_d=(48, 26, 84), purple=(82, 44, 138), black=(22, 22, 27), dark=(44, 45, 53),
             gold=(232, 178, 62), gold_d=(190, 136, 44), steel_l=(214, 222, 232), cream=(228, 216, 190), brown_d=(62, 38, 28), leather=(98, 58, 36), leather_d=(66, 40, 28))
kit.SHINY |= {"yellow"} if STYLE == "real" else set()


# -- hair and shapes ----------------------------------------------------------------------------------------

def spikes(g, color="brown"):
    """Anime hair: pointed locks swept up, back and over the brow."""
    g.tube([(4.86, 0.63, 0.62, 0.06, 0.5), (5.2, 0.66, 0.66, 0.03, 0.5), (5.38, 0.48, 0.48, 0.02, 0.5)], color)
    g.tube([(4.35, 0.62, 0.28, 0.42, 0.4), (5.0, 0.66, 0.36, 0.36, 0.4)], color)
    rng = random.Random(5)
    for row, (n, y, r, up) in enumerate(((11, 5.02, 0.52, 0.25), (8, 5.24, 0.38, 0.75), (5, 5.34, 0.16, 1.5))):
        for i in range(n):
            c = 2 * math.pi * (i + row * 0.5) / n
            d = Vector((math.cos(c), up, math.sin(c) + 0.25)).normalized()
            b = Vector((math.cos(c) * r, y, 0.04 + math.sin(c) * r))
            L = rng.uniform(0.5, 0.72)
            g.path([b, b + d * L * 0.5, b + d * L + Vector((0, 0.06, 0))], [0.2, 0.15, 0], color, 6)
    bangs(g, color)


def bangs(g, color):
    for x, L, lean in ((-0.44, 0.52, -0.1), (-0.25, 0.34, -0.09), (-0.06, 0.28, 0.05), (0.14, 0.38, 0.08), (0.34, 0.32, 0.06), (0.47, 0.56, 0.06)):
        z = lambda q: -math.sqrt(max(0.02, 0.64 ** 2 - min(abs(q), 0.6) ** 2)) - 0.03
        g.path([(x * 0.9, 5.12, z(x) + 0.08), (x, 5.12 - L * 0.5, z(x) - 0.02), (x + lean, 5.1 - L, z(x + lean))], [0.13, 0.11, 0], color, 5, flat=0.5)


if STYLE == "anime":
    classes.hair = spikes
if STYLE == "lowpoly":
    kit.LITE = True
    lathe = Geo.lathe
    Geo.lathe = lambda g, pos, profile, color, segs=12, *a, **k: lathe(g, pos, profile, color, 8 if segs >= 12 else min(segs, 6), *a, **k)


# -- slim adventurers: clothes instead of armour, long thin weapons -------------------------------------------

def locks(g, color, back=0.5):
    """Loose straight hair."""
    g.tube([(4.78, 0.62, 0.52, 0.12, 0.5), (5.14, 0.66, 0.66, 0.03, 0.5), (5.36, 0.5, 0.5, 0.03, 0.5), (5.44, 0.24, 0.26, 0.04, 0.5)], color)
    for i in range(11):
        c = math.radians(-10 + i * 20)
        x, z = math.cos(c) * 0.56, 0.06 + math.sin(c) * 0.56
        g.path([(x, 5.1, z), (x * 1.16, 4.74, z * 1.14), (x * 1.06, 4.74 - back * (1 + 0.25 * (i % 2)), z * 1.06)], [0.17, 0.15, 0], color, 6)
    bangs(g, color)


def head_of(skin, draw, brow=0.15, skew=0.15):
    def maker():
        m = Model("o")
        people.body(m, skin=skin)
        f = Face(m["Head"])
        f.eyes(w=0.11, h=0.235, gap=0.215, v=0.64)
        f.brows(brow, v=0.86, w=0.06)
        f.smile(w=0.17, v=0.31, bend=1.5, t=0.045, skew=skew)
        draw(m["Head"])
        return m
    return maker


def rigid(a, bone, draw, anchor=None):
    g = Geo(4)
    draw(g)
    return a.rigid(bone, g, anchor)


def coat(a, color, trim, shirt, hem=1.35, gap=26, collar=True):
    """An open coat: fitted to the body, loose below the belt, with an edge in the second colour."""
    a.paint(shirt, "UpperTorso")
    a.shell("UpperTorso", color, 0.05, [((0, 0, -0.02), (0, 0, 1)), above(3.02), below(4.44)], 0.04)
    for s in SIDES:
        edge = lambda x, d: ((s * x, 3.9, 0), (d * s, d * 0.2, 0))
        a.shell("UpperTorso", color, 0.05, [edge(0.13, 1), ((0, 0, 0.0), (0, 0, -1)), above(3.02), below(4.44)], 0.04)
        a.shell("UpperTorso", trim, 0.066, [edge(0.12, 1), edge(0.17, -1), ((0, 0, 0.0), (0, 0, -1)), above(3.02), below(4.42)], 0.04)
    n, rows, v, f = 28, 7, [], []
    for side_, grow_ in ((0, 0.0), (1, -0.035)):
        for j in range(rows + 1):
            t = j / rows
            y = 2.99 + (hem - 2.99) * t
            for i in range(n + 1):
                c = math.radians(270 + gap * (1 - 0.35 * t) + (360 - 2 * gap * (1 - 0.35 * t)) * i / n)
                w = 1 + grow_ + 0.05 * t * math.cos(7 * c)
                v.append((math.cos(c) * (0.50 + 0.30 * t + 0.12 * min(1, t * 4)) * w, y, -0.06 + math.sin(c) * (0.40 + 0.28 * t + 0.07 * min(1, t * 4)) * w))
    row, half = n + 1, (rows + 1) * (n + 1)
    for j in range(rows):
        for i in range(n):
            q = j * row + i
            f += [(q, q + 1, q + row + 1, q + row), (half + q, half + q + row, half + q + row + 1, half + q + 1)]
        for i in (0, n):
            q = j * row + i
            f.append((q, q + row, half + q + row, half + q))
    for i in range(n):
        for q in (i, rows * row + i):
            f.append((q, q + 1, half + q + 1, half + q))
    g = Geo(3)
    g.mesh(v, f, color)
    line = [v[rows * row + i] for i in range(n + 1)]
    g.path([(x, y + 0.03, z) for x, y, z in line], 0.035, trim, 5)
    for i in (0, n):
        g.path([v[j * row + i] for j in range(rows + 1)], 0.032, trim, 5)
    o = a.rigid("LowerTorso", g)
    back = C.to_3x3().inverted()
    for s, side in SIDE.items():
        leg = o.vertex_groups.new(name=side + "UpperLeg")
        for p in o.data.vertices:
            q = back @ p.co
            w = 0.75 * max(0.0, min(1.0, (2.9 - q.y) / 0.9)) * max(0.0, min(1.0, 0.5 + s * q.x * 1.3))
            if w > 0:
                leg.add([p.index], w, "REPLACE")
    if collar:
        def stand(g):
            pts = [(math.cos(math.radians(c)), math.sin(math.radians(c))) for c in range(-50, 231, 20)]
            vs = [(x * k * 0.27, y, 0.02 + z * k * 0.27) for k, y in ((1.0, 4.38), (1.28, 4.72), (1.14, 4.72), (0.88, 4.38)) for x, z in pts]
            m = len(pts)
            fs = [(r_ * m + i, r_ * m + i + 1, ((r_ + 1) % 4) * m + i + 1, ((r_ + 1) % 4) * m + i) for r_ in range(4) for i in range(m - 1)]
            g.mesh(vs, fs + [(0, m, 2 * m, 3 * m), (m - 1, 4 * m - 1, 3 * m - 1, 2 * m - 1)], color)
            g.path([(x * 0.33, 4.73, 0.02 + z * 0.33) for x, z in pts], 0.03, trim, 5)
        rigid(a, "Chest", stand)


def sleeve(a, color, trim, end=0.9):
    for s, side in SIDE.items():
        a.shell(side + "UpperArm", color, 0.045, along(s, -0.3, 0.6), 0.04)
        a.shell(side + "LowerArm", color, 0.055, along(s, 0.42, end), 0.04)
        a.shell(side + "LowerArm", trim, 0.085, along(s, end - 0.13, end + 0.01), 0.04)


def person(title, skin, draw, pants, arms, boots, cuff, scale=1.0, **k):
    a = Avatar(title, scale)
    a.fists = (1, -1)
    a.paint(skin, *HANDS, *FEET)
    a.paint(pants, "LowerTorso", *LEGS)
    a.paint(arms, *ARMS)
    a.joints(arms, pants)
    a.head(head_of(skin, draw, **k))
    high_boots(a, boots, cuff, 1.3, flare=0.03)
    return a


def long_sword(g, L=6.2):
    """A slim curved blade, as long as the one who carries it is tall."""
    bend = lambda y: 0.016 * y * y
    n = 12
    ys = [0.62 + (L - 0.62) * i / n for i in range(n + 1)]
    spine = [(bend(y) - 0.1, y) for y in ys[:-1]] + [(bend(L) + 0.05, L)]
    edge = [(bend(y) + 0.1 * (1 if i < n - 1 else 0.7), y) for i, y in enumerate(ys[:-1])]
    g.prism((0, 0, 0), spine + edge[::-1], 0.07, "steel_l", bevel=0.015)
    g.prism((0, 0, 0), [(x + 0.055, y) for x, y in edge] + [(x - 0.01, y) for x, y in edge[::-1]], 0.05, "white")
    g.cyl((0, 0.56, 0), 0.27, 0.09, "gold", segs=16)
    g.box((0, 0.68, 0), (0.24, 0.2, 0.13), "gold", bevel=0.03)
    g.cyl((0, -0.12, 0), 0.105, 1.3, "black", segs=10)
    for i in range(6):
        g.box((0, -0.6 + i * 0.2, 0), (0.17, 0.08, 0.23), "cream", (0, 0, 45 if i % 2 else -45), 0.01)
    g.cyl((0, -0.8, 0), 0.13, 0.12, "gold", segs=10)


def sheath(g, L=5.6):
    bend = lambda y: 0.016 * y * y
    g.path([(bend(0.6 + L * i / 9), 0.6 + L * i / 9, 0) for i in range(10)], [0.13] * 9 + [0.09], "black", 8)
    for y in (0.7, 1.7, 5.9):
        g.cyl((bend(y), y, 0), 0.155, 0.14, "gold", segs=10)


def belted(a, color="leather_d", buckle="gold"):
    a.belt(color, buckle, 3.06, 0.15, 0.475)


def slim_sword():
    def hair(h):
        locks(h, "black", 0.3)
        h.tube([(4.95, 0.75, 0.76, 0.02, 0.5), (5.09, 0.75, 0.76, 0.02, 0.5)], "red")
        for x, L in ((0.1, 0.95), (-0.12, 0.7)):
            h.prism((x, 4.98, 0.72), [(-0.07, 0.05), (0.07, 0.05), (0.13, -L), (0, -L + 0.12), (-0.09, -L)], 0.05, "red", (-24, 0, x * 60), 0.01)
    a = person("Knight", "skin", hair, "black", "navy", "black", "gold_d")
    a.ready = dict(READY, RArm=(2, 0, 30), RFore=(34, 0, 0), LArm=(2, 0, -16), LFore=(26, 0, 0))
    coat(a, "navy", "gold", "cream", 1.25)
    sleeve(a, "navy", "gold")
    a.belt("red", None, 3.08, 0.2, 0.475)
    rigid(a, "LowerTorso", lambda g: [g.prism((-0.3 - x, 3.0, -0.42), [(-0.09, 0.05), (0.09, 0.05), (0.14, -L), (0, -L + 0.1), (-0.11, -L)], 0.05, "red", (-5, 0, -x * 40), 0.01) for x, L in ((0.0, 1.1), (0.13, 0.8))])
    g = Geo(7)
    long_sword(g)
    carry(a, g, 1, "RightHand", FIST(1), (0, 0, 0), (0, 0, -38), 0.56)
    def back(g):
        with g.at((0.62, 4.95, 0.42), (0, 0, 148), 0.56):
            sheath(g)
        with g.at((0, 3.75, 0.52), (4, 180, 0), 0.62):
            g.prism((0, 0, 0), heater(0.8, 1.05), 0.14, "gold_d", bevel=0.04)
            g.prism((0, 0, -0.08), grow(heater(0.8, 1.05), 0.86), 0.1, "navy", bevel=0.02)
            g.prism((0, 0.12, -0.15), clones.star(0.42, 0.4, 4), 0.06, "gold", bevel=0.01)
    rigid(a, "Chest", back)
    return a


def slim_archer():
    def hair(h):
        locks(h, "brown", 0.42)
        h.lathe((0, 5.16, 0.05), [(0.72, -0.06), (0.8, 0.0), (0.62, 0.16), (0.42, 0.34), (0, 0.4)], "green_d", 20)
        h.prism((0, 5.2, -0.72), mirror([(0, 0.1), (0.4, 0.04), (0.5, -0.06), (0, -0.05)]), 0.5, "green_d", (-4, 0, 0), 0.03)
        h.lathe((0, 5.15, 0.05), [(0.76, 0), (0.77, 0.04), (0.7, 0.12)], "gold_d", 20)
        h.path([(0.6, 5.3, 0.1), (0.86, 5.72, 0.44), (0.8, 6.0, 1.0)], [0.05, 0.14, 0], "red", 5, flat=0.3)
    a = person("Forest Hood", "skin", hair, "brown_d", "cream", "leather_d", "leather")
    a.ready = dict(READY, **BOWMAN)
    coat(a, "green_d", "gold_d", "cream", 1.75, 30)
    belted(a)
    for s, side in SIDE.items():
        a.shell(side + "UpperArm", "green_d", 0.05, along(s, -0.3, 0.26), 0.04)
        a.shell(side + "UpperArm", "gold_d", 0.07, along(s, 0.22, 0.28), 0.04)
        a.shell(side + "LowerArm", "leather", 0.045, along(s, 0.58, 0.95))
    a.shell("UpperTorso", "leather_d", 0.085, [((0.0, 3.86, 0), (0.62, 0.78, 0)), ((0.1, 4.0, 0), (-0.62, -0.78, 0)), above(3.02)], 0.04)
    rigid(a, "Chest", lambda g: _quiver(g))
    g = Geo(4)
    people.bow(g, "leather", "gold", H=2.75)
    carry(a, g, -1, "LeftHand", FIST(-1), (0, 0, 0), (0, -58, 0), 0.58)
    g = Geo(4)
    people.arrow(g, (0, -1.3, 0), (0, 2.0, 0))
    carry(a, g, 1, "RightHand", FIST(1), (0, 0, 0), (-62, 24, 0), 0.52)
    return a


def _quiver(g):
    with g.at((0.16, 3.9, 0.5), (8, 0, 0), 0.55):
        people.quiver(g, "leather", "gold_d", ("red", "cream", "red"), (0, 0, 0))


def slim_giant():
    def hair(h):
        locks(h, "red_d", 0.2)
        h.path([(0, 5.36, 0.1), (0, 5.72, 0.2), (0, 5.9, 0.52), (0, 5.62, 0.9)], [0.2, 0.17, 0.2, 0], "red_d", 8)
        h.cyl((0, 5.56, 0.13), 0.2, 0.12, "gold", segs=10)
        for x, L in ((-0.3, 0.34), (-0.1, 0.56), (0.1, 0.56), (0.3, 0.34)):
            h.path([(x, 4.24, -0.5), (x * 1.05, 4.24 - L * 0.5, -0.62), (x * 0.5, 4.16 - L, -0.58)], [0.17, 0.16, 0], "red_d", 6)
        for s in SIDES:
            h.path([(0, 4.46, -0.63), (s * 0.24, 4.42, -0.64), (s * 0.5, 4.16, -0.5)], [0.07, 0.08, 0.02], "red_d", 6)
            h.path([(s * 0.58, 4.8, -0.18), (s * 0.56, 4.4, -0.26), (s * 0.4, 4.1, -0.42)], [0.11, 0.13, 0.1], "red_d", 6)
    a = person("Mountain Man", "skin_tan", hair, "black", "skin_tan", "leather_d", "gold_d", 1.36, brow=0.35)
    for part, o in a.body.items():  # broad and strong
        if part[-4:] not in ("Hand", "Foot"):
            for v, n in [(v, v.normal.copy()) for v in o.data.vertices]:
                v.co += n * (0.07 if "Arm" in part else 0.03)
    a.ready = dict(READY, RArm=(2, 0, 24), RFore=(40, 0, 0), LArm=(6, 0, -24), LFore=(36, 0, 0))
    coat(a, "red_d", "gold", "skin_tan", 1.6, 40, False)
    a.belt("gold_d", "gold", 3.06, 0.26, 0.49)
    rigid(a, "Chest", lambda g: people.fur(g, people.ring(13, 0.52, 0.36, 4.42), "cream", 0.24, 0.26))
    for s, side in SIDE.items():
        g = Geo(6)
        with arm_at(g, s, 0.84):  # iron gauntlets
            g.lathe((0, 0, 0), [(0.2, -0.3), (0.3, -0.26), (0.34, 0.1), (0.27, 0.42), (0.2, 0.44)], "iron", 12)
            for y in (-0.22, 0.34):
                g.lathe((0, y, 0), [(0.28, -0.05), (0.35, -0.03), (0.35, 0.03), (0.28, 0.05)], "gold_d", 12)
        a.rigid(side + "LowerArm", g)
        rigid(a, side + "Hand", lambda g, s=s: [g.box((s * 1.45, 2.74, z), (0.15, 0.2, 0.13), "iron", (0, 0, s * 20), 0.03) for z in (-0.16, 0.0, 0.16)], FIST(s))
    return a


def arm_at(g, s, t):
    return shoulder(g, s, t)


def slim_tank():
    def hair(h):
        h.tube([(4.95, 0.72, 0.74, 0.02, 0.5), (5.2, 0.71, 0.73, 0.02, 0.5), (5.45, 0.52, 0.54, 0.04, 0.5), (5.56, 0.26, 0.28, 0.05, 0.5)], "iron")
        h.tube([(4.1, 0.7, 0.36, 0.36, 0.45), (5.0, 0.72, 0.38, 0.36, 0.45)], "iron")
        h.tube([(4.92, 0.77, 0.79, 0.02, 0.5), (5.04, 0.77, 0.79, 0.02, 0.5)], "gold_d")
        h.prism((0, 4.86, -0.76), mirror([(0, 0.2), (0.07, 0.16), (0.06, -0.3), (0, -0.36)]), 0.1, "gold_d", bevel=0.02)
        for s in SIDES:
            h.prism((s * 0.66, 4.56, -0.1), [(-0.3, 0.4), (0.32, 0.4), (0.2, -0.4), (-0.3, -0.2)], 0.12, "iron", (0, 90, 0), 0.03)
    a = person("Steel Guard", "skin", hair, "black", "dark", "iron", "gold_d", 1.06, brow=0.35, skew=0.0)
    a.ready = dict(READY, RArm=(0, 0, 30), RFore=(40, 0, 0), LArm=(16, 0, -10), LFore=(58, 0, 0))
    coat(a, "dark", "gold_d", "steel_d", 1.5, 24, False)
    sleeve(a, "dark", "gold_d", 0.6)
    belted(a, "black")
    a.shell("UpperTorso", "steel", 0.085, [above(3.5), below(4.3), ((0, 0, -0.05), (0, 0, -1))], 0.05)
    a.shell("UpperTorso", "gold_d", 0.10, [above(3.46), below(3.53), ((0, 0, -0.05), (0, 0, -1))], 0.05)
    for s, side in SIDE.items():
        g = Geo(5)
        plate(g, s, "iron", "gold_d", 0.33, 2)
        a.rigid(side + "UpperArm", g)
        a.shell(side + "LowerArm", "iron", 0.06, along(s, 0.6, 0.94))

    def hammer(g):
        g.cyl((0, 1.0, 0), 0.1, 5.4, "leather_d", segs=10)
        g.cyl((0, 3.5, 0), 0.34, 1.3, "iron", (0, 0, 90), 8)
        for s in SIDES:
            g.cyl((s * 0.7, 3.5, 0), 0.42, 0.2, "gold_d", (0, 0, 90), 8)
        g.crystal((0, 3.8, 0), (0, 4.35, 0), 0.12, "steel_l", 6, 0.3)
        g.cyl((0, -1.7, 0), 0.15, 0.2, "gold_d", segs=8)
    g = Geo(7)
    hammer(g)
    carry(a, g, 1, "RightHand", FIST(1), (0, 0, 0), (0, 0, -12), 0.58)
    g = Geo(8)
    arm_, face = on_strap(g, 0.84)
    with arm_:
        with face:
            o = mirror([(0, 1.9), (0.62, 1.72), (0.86, 1.2), (0.86, -1.1), (0.5, -1.8), (0, -2.05)])
            g.prism((0, 0, 0), o, 0.2, "gold_d", bevel=0.05)
            g.prism((0, 0, -0.1), grow(o, 0.88), 0.12, "iron", bevel=0.03)
            g.prism((0, 0.1, -0.19), mirror([(0, 1.1), (0.12, 0.14), (0.5, 0.0), (0.12, -0.14), (0, -1.2)]), 0.08, "gold", bevel=0.01)
    a.rigid(a.hinge("LeftShield", "LeftLowerArm", STRAP), g, STRAP)
    return a


def slim_wizard():
    def hair(h):
        locks(h, "snow", 0.75)
        h.lathe((0, 5.08, 0.02), [(0.5, 0.0), (1.16, -0.06), (1.2, 0.02), (0.7, 0.12)], "purple_d", 24)
        h.rings([[(x + q * math.cos(2 * math.pi * i / 18), y, z + q * math.sin(2 * math.pi * i / 18)) for i in range(18)] if q else [(x, y, z)]
                 for x, y, z, q in ((0, 5.12, 0.02, 0.78), (0, 5.45, 0.06, 0.56), (0.03, 5.8, 0.2, 0.3), (0.1, 6.02, 0.5, 0.14), (0.14, 6.02, 0.8, 0))], "purple_d")
        h.lathe((0, 5.15, 0.02), [(0.80, 0), (0.81, 0.03), (0.77, 0.16), (0.70, 0.17)], "gold", 24)
        h.crystal((0, 5.1, -0.84), (0, 5.42, -0.78), 0.12, "!sky", 4)
    a = person("Crystal Sage", "skin", hair, "black", "purple_d", "black", "gold_d", brow=-0.05)
    a.ready = dict(READY, RArm=(6, 0, 26), RFore=(48, 0, 0), LArm=(4, 0, -20), LFore=(44, 0, 0))
    a.fists = (1,)
    coat(a, "purple_d", "gold", "dark", 0.75, 20)
    sleeve(a, "purple_d", "gold", 0.86)
    belted(a, "black")
    rigid(a, "Chest", lambda g: (g.box((0, 4.12, -0.42), (0.17, 0.17, 0.06), "gold", (0, 0, 45), 0.02), g.crystal((0, 4.03, -0.46), (0, 4.22, -0.46), 0.06, "!sky", 6, 0.5)))

    def staff(g):
        g.path([(0, -3.0, 0), (0.05, 0, 0), (0, 3.3, 0)], [0.06, 0.09, 0.1], "black", 8)
        for y in (-1.0, 2.6, 3.2):
            g.cyl((0.01, y, 0), 0.15, 0.14, "gold", segs=10)
        for i in range(3):
            c = 2 * math.pi * i / 3
            g.path([(0.1 * math.cos(c), 3.25, 0.1 * math.sin(c)), (0.42 * math.cos(c), 3.65, 0.42 * math.sin(c)), (0.3 * math.cos(c), 4.25, 0.3 * math.sin(c))], [0.07, 0.06, 0], "gold", 6)
        g.crystal((0, 3.35, 0), (0, 4.5, 0), 0.24, "!sky", 6, 0.55)
    g = Geo(7)
    staff(g)
    carry(a, g, 1, "RightHand", FIST(1), (0, 0, 0), (0, 0, -6), 0.6)
    return a


SLIM = dict(slim_sword="Knight", slim_archer="Forest Hood", slim_giant="Mountain Man", slim_tank="Steel Guard", slim_wizard="Crystal Sage")


def character(maker):
    """One class in this style, standing at the origin as plain points, faces, colours and materials."""
    title = {"knight": "Knight", "steel_guard": "Steel Guard", "forest_hood": "Forest Hood", "mountain_man": "Mountain Man", "crystal_sage": "Crystal Sage", **SLIM}[maker.__name__]
    now[0] = title
    if STYLE == "real":
        P["iris"] = tuple(int(c * 0.55) for c in EYES[title])
    if STYLE == "blocks":
        m = getattr(classes, maker.__name__)()
        obs = m.finish()
        parts, scale = obs, 1.0
        bpy.context.view_layer.update()
    else:
        was = {}
        if STYLE == "anime" and title in ("Knight", "Forest Hood", "Steel Guard"):  # a lock of hair shows under helmet and hood
            old = getattr(classes, maker.__name__)
            was[maker.__name__] = old

            def made():
                m = old()
                bangs(m["Head"], {"Knight": "orange_l", "Forest Hood": "brown", "Steel Guard": "black"}[title])
                return m
            made.__name__, made.__module__ = old.__name__, old.__module__
            setattr(classes, maker.__name__, made)
        a = maker()
        for n, q in was.items():
            setattr(classes, n, q)
        pose = dict(a.ready)
        if STYLE == "voxel":  # cubes want a straight body
            pose.update(Torso=(0, 0, 0), Head=(0, 0, 0), RLeg=(-4, 0, 3), LLeg=(4, 0, -3), RShin=(0, 0, 0), LShin=(0, 0, 0), RFoot=(0, 0, 0), LFoot=(0, 0, 0))
        if STYLE == "chibi":
            pose["RArm"], pose["LArm"] = (-6, 0, 52), (4, 0, -26)
        a.set(pose, (1, -1) if title == "Knight" else a.fists)
        bpy.context.view_layer.update()
        parts = [o for o in a.all if not o.hide_render]
        for o in parts:
            soft = o.name.startswith("piece")
            if STYLE == "chibi" and soft or STYLE == "real" and soft:
                o.modifiers.new("soft", "SUBSURF").levels = 1
                o.modifiers["soft"].render_levels = 1
            if STYLE == "lowpoly" and not soft:
                d = o.modifiers.new("few", "DECIMATE")
                d.ratio = 0.35 if "Hand" in o.name else 0.14
        bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    v, f, c, mt, sm = [], [], [], [], []
    back = C.inverted()
    for o in parts:
        e = o.evaluated_get(dg)
        me = e.to_mesh()
        col, base = me.color_attributes["Col"].data, len(v)
        w = back @ o.matrix_world
        v += [w @ p.co for p in me.vertices]
        for p in me.polygons:
            f.append([base + i for i in p.vertices])
            c.append(tuple(col[p.loop_start].color_srgb))
            mt.append(p.material_index)
        e.to_mesh_clear()
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    low = min(p.y for p in v)
    return title, [p - Vector((0, low, 0)) for p in v], f, c, mt


def cubes(v, f, c, mt, q):
    """Rebuilds a model out of cubes; each cube face takes the colour seen from its side."""
    tree = BVHTree.FromPolygons(v, f)
    full = set()
    cell = lambda p: (math.floor(p.x / q + 0.5), math.floor(p.y / q), math.floor(p.z / q + 0.5))
    for face in f:
        a = v[face[0]]
        for i in range(1, len(face) - 1):
            b, d = v[face[i]] - a, v[face[i + 1]] - a
            n = max(1, int(max(b.length, d.length, (b - d).length) / q * 1.7) + 1)
            for j in range(n + 1):
                for k in range(n + 1 - j):
                    full.add(cell(a + b * (j / n) + d * (k / n)))
    V, F, K, M = [], [], [], []
    for (x, y, z) in full:
        mid = Vector((x * q, (y + 0.5) * q, z * q))
        for ax in range(3):
            for s in SIDES:
                near = [x, y, z]
                near[ax] += s
                if tuple(near) in full:
                    continue
                d = Vector([s if i == ax else 0 for i in range(3)])
                hit = tree.ray_cast(mid + d * q * 1.2, -d, q * 2.2)
                i = hit[2] if hit[2] is not None else tree.find_nearest(mid)[2]
                u, w = Vector([1 if k == (ax + 1) % 3 else 0 for k in range(3)]), Vector([1 if k == (ax + 2) % 3 else 0 for k in range(3)])
                o, h, base = mid + d * q / 2, q / 2, len(V)
                V += [o - u * h - w * h, o + u * h - w * h, o + u * h + w * h, o - u * h + w * h]
                F.append([base, base + 1, base + 2, base + 3] if s > 0 else [base + 3, base + 2, base + 1, base])
                r = 1 + 0.07 * (((x * 7 + y * 13 + z * 5) % 5) / 4 - 0.5)
                K.append(tuple(min(1, e * r) for e in c[i][:3]) + (1,))
                M.append(mt[i])
    return V, F, K, M


# -- surfaces ------------------------------------------------------------------------------------------------

def surfaces():
    """Paint, metal, glow and jelly the way this style shows them."""
    out = []
    for name in ("Paint", "Metal", "Glow", "Jelly"):
        m = bpy.data.materials.new(f"{STYLE} {name}")
        m.use_nodes = True
        t = m.node_tree
        p = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")
        a = t.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Col"
        t.links.new(a.outputs["Color"], p.inputs["Base Color"])
        glow, metal = name == "Glow", name == "Metal"
        p.inputs["Roughness"].default_value = {"chibi": 0.22, "lowpoly": 0.9, "voxel": 0.8, "blocks": 0.35}.get(STYLE, 0.62) if not metal else {"real": 0.36, "slim": 0.3, "lowpoly": 0.7, "voxel": 0.6, "blocks": 0.25, "chibi": 0.15}.get(STYLE, 0.34)
        p.inputs["Metallic"].default_value = (0.92 if STYLE == "real" else 0.1) if metal else 0
        if STYLE == "chibi" and not glow:
            p.inputs["Coat Weight"].default_value = 0.6
            p.inputs["Coat Roughness"].default_value = 0.08
        if glow:
            t.links.new(a.outputs["Color"], p.inputs["Emission Color"])
            p.inputs["Emission Strength"].default_value = 2.2 if STYLE == "real" else 1.15
        if STYLE == "real" and not glow:  # wear: uneven colour, shine and a rough grain
            at = t.nodes.new("ShaderNodeTexCoord")
            big, fine = t.nodes.new("ShaderNodeTexNoise"), t.nodes.new("ShaderNodeTexNoise")
            big.inputs["Scale"].default_value, big.inputs["Detail"].default_value = 3.5, 6
            fine.inputs["Scale"].default_value, fine.inputs["Detail"].default_value = 26 if metal else 42, 4
            for n in (big, fine):
                t.links.new(at.outputs["Object"], n.inputs["Vector"])
            dirt = t.nodes.new("ShaderNodeMapRange")
            dirt.inputs["From Min"].default_value, dirt.inputs["From Max"].default_value = 0.35, 0.65
            dirt.inputs["To Min"].default_value, dirt.inputs["To Max"].default_value = 0.55, 1.12
            t.links.new(big.outputs[0], dirt.inputs["Value"])
            mul = t.nodes.new("ShaderNodeVectorMath")
            mul.operation = "SCALE"
            t.links.new(a.outputs["Color"], mul.inputs[0])
            t.links.new(dirt.outputs[0], mul.inputs["Scale"])
            t.links.new(mul.outputs[0], p.inputs["Base Color"])
            bump = t.nodes.new("ShaderNodeBump")
            bump.inputs["Strength"].default_value = 0.16 if metal else 0.34
            bump.inputs["Distance"].default_value = 0.03
            t.links.new(fine.outputs[0], bump.inputs["Height"])
            t.links.new(bump.outputs[0], p.inputs["Normal"])
        if STYLE == "anime" and not glow:  # two flat tones, light and shade
            white = t.nodes.new("ShaderNodeBsdfDiffuse")
            white.inputs["Color"].default_value = (1, 1, 1, 1)
            rgb, ramp = t.nodes.new("ShaderNodeShaderToRGB"), t.nodes.new("ShaderNodeValToRGB")
            t.links.new(white.outputs[0], rgb.inputs[0])
            t.links.new(rgb.outputs[0], ramp.inputs[0])
            ramp.color_ramp.interpolation = "CONSTANT"
            e = ramp.color_ramp.elements
            e[0].color, e[1].position, e[1].color = (0.50, 0.46, 0.72, 1), 0.42, (1, 1, 1, 1)
            if metal:
                q = e.new(0.86)
                q.color = (1.35, 1.35, 1.35, 1)
            mix = t.nodes.new("ShaderNodeVectorMath")
            mix.operation = "MULTIPLY"
            t.links.new(a.outputs["Color"], mix.inputs[0])
            t.links.new(ramp.outputs[0], mix.inputs[1])
            shine = t.nodes.new("ShaderNodeEmission")
            t.links.new(mix.outputs[0], shine.inputs["Color"])
            t.links.new(shine.outputs[0], next(n for n in t.nodes if n.type == "OUTPUT_MATERIAL").inputs["Surface"])
        out.append(m)
    if STYLE == "anime":
        m = bpy.data.materials.new("anime Line")
        m.use_nodes = True
        t = m.node_tree
        line = t.nodes.new("ShaderNodeEmission")
        line.inputs["Color"].default_value = (0.02, 0.012, 0.03, 1)
        t.links.new(line.outputs[0], next(n for n in t.nodes if n.type == "OUTPUT_MATERIAL").inputs["Surface"])
        m.use_backface_culling = m.use_backface_culling_shadow = True
        out.append(m)
    return out


def place(title, v, f, c, mt, at, turn, scale, mats):
    me = bpy.data.meshes.new(title)
    me.from_pydata([tuple(C @ p) for p in v], [], f)
    if STYLE == "lowpoly":
        rng = random.Random(2)
        c = [tuple(min(1, q * r) for q in k[:3]) + (1,) for k, r in ((k, rng.uniform(0.93, 1.07)) for k in c)]
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    for p, k, m in zip(me.polygons, c, mt):
        p.material_index = m
        p.use_smooth = STYLE not in ("voxel", "lowpoly")
        for i in p.loop_indices:
            col.data[i].color_srgb = k
    for m in mats:
        me.materials.append(m)
    if STYLE not in ("voxel", "lowpoly"):
        me.set_sharp_from_angle(angle=math.radians({"chibi": 70, "real": 60, "slim": 50, "anime": 50}.get(STYLE, 33)))
    me.validate()
    ob = bpy.data.objects.new(title, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.matrix_world = C @ mat4(at, (0, turn, 0), scale) @ C.inverted()
    if STYLE == "anime":
        s = ob.modifiers.new("line", "SOLIDIFY")
        s.thickness, s.offset, s.use_flip_normals, s.material_offset, s.use_rim = 0.022, 1, True, 4, False
    return ob


def main():
    reset()
    made = [character(m) for m in ((slim_sword, slim_archer, slim_giant, slim_tank, slim_wizard) if STYLE == "slim" else (modern.knight, modern.forest_hood, modern.mountain_man, modern.steel_guard, modern.crystal_sage))]
    reset()
    bpy.context.scene.name = TITLE
    mats, x, fit, k = surfaces(), 0, [], 1.0
    top = 0
    for title, v, f, c, mt in made:
        tall = {"chibi": 1.25, "real": 0.95, "anime": 0.97}.get(STYLE, 1.0)
        if STYLE == "voxel":
            v, f, c, mt = cubes(v, f, c, mt, 0.135)
        w = 2.35 * max(1.0, tall)
        x -= w
        g = Geo(3)
        r = 1.75 * max(1.0, tall * 0.92)
        g.lathe((x, -0.5, 0), [(r * 1.08, 0), (r * 1.08, 0.3), (r, 0.5)], "stone_d" if STYLE == "real" else "dark", 32 if STYLE not in ("lowpoly", "voxel") else 8, turn=0.5)
        build("plinth", g, Matrix.Identity(4))
        ob = place(title, v, f, c, mt, (x, 0, 0), -24, tall, mats)
        bpy.context.view_layer.update()
        pts = [ob.matrix_world @ p.co for p in ob.data.vertices]
        fit += pts[::3] + [C @ Vector((x + q * r * 1.1, -0.6, -r)) for q in SIDES]
        top = max(top, max(p.z for p in pts))
        text({"Knight": "SWORDSMAN", "Forest Hood": "ARCHER", "Mountain Man": "GIANT", "Steel Guard": "TANK", "Crystal Sage": "WIZARD"}[title], (x, -0.3, -r * 1.08 - 0.03), 0.3)
        x -= w
    text(TITLE, (x / 2, top + 0.9, 0), 0.95)
    fit += [C @ Vector((x / 2 + q * 7, top + 1.7, 0)) for q in SIDES]
    for light in (("SUN", 1.6),) if STYLE == "real" else ():  # metal and dark cloth need a light from the front
        d = bpy.data.lights.new("front", light[0])
        d.energy, d.angle = light[1], 0.6
        o = bpy.data.objects.new("front", d)
        o.rotation_euler = [math.radians(q) for q in (58, 0, 178)]
        bpy.context.scene.collection.objects.link(o)
    shoot(f"57-style-{STYLE}", fit, view=(0.0, 0.16, 1), size=(2400, 1150), floor=-0.5, floor_color=FLOOR)
    sc = bpy.context.scene
    sc.eevee.use_raytracing = False
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, f"57-style-{STYLE}.blend"), compress=True)


main()
