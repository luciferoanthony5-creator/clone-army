"""Enemy camps, boss places and their signs. The front opens toward -Z, the back door toward +Z."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from people import *
from classes import hair
import enemies
import nature


def polar(r, deg, y=0.0):
    """0 degrees is the front, going round to the right."""
    a = math.radians(deg)
    return Vector((r * math.sin(a), y, -r * math.cos(a)))


def around(step, front=24, back=15, start=0.0):
    """Angles round the camp, leaving the front and the back door open."""
    d = start
    while d < 360:
        q = (d + 180) % 360 - 180
        if abs(q) > front and abs(abs(q) - 180) > back:
            yield d
        d += step


def floor(m, r, color, path, rim, inner=None):
    g = m["Ground"]
    g.lathe((0, 0, 0), [(r + 5, -1.4), (r + 5, -0.5), (r + 4.2, 0)], rim, 24)
    g.cyl((0, 0.02, 0), r + 1.0, 0.12, color, segs=24, bevel=0)
    pts = [(-4.4, -r - 4.0), (4.4, -r - 4.0), (3.6, -r * 0.5), (5.6, -r * 0.2), (5.2, r * 0.25), (3.0, r * 0.55), (3.6, r + 4.0), (-3.6, r + 4.0), (-3.2, r * 0.5), (-5.4, r * 0.25), (-5.8, -r * 0.2), (-3.4, -r * 0.55)]
    g.prism((0, 0.1, 0), [(x, -z) for x, z in pts], 0.14, path, (-90, 0, 0))


def cage(g, at, turn=0, k=1.0, bars="iron", top="wood"):
    """The prize: a caged clone, waiting."""
    c = Model("c")
    body(c, "skin", "blue", "green_d")
    f = Face(c["Head"])
    f.eyes(); f.brows(-0.35, v=0.95, w=0.05); f.frown(w=0.14)
    hair(c["Head"])
    c.pose = {"RArm": (150, 0, 12), "LArm": (150, 0, -12)}
    with g.at(at, (0, turn, 0), k):
        g.box((0, 0.35, 0), (5.4, 0.7, 5.4), top, bevel=0.12)
        for x in SIDES:
            for z in SIDES:
                g.box((x * 2.4, 3.8, z * 2.4), (0.45, 6.4, 0.45), top, bevel=0.06)
        for i in range(-2, 3):
            for z in SIDES:
                g.path([(i * 0.8, 0.6, z * 2.4), (i * 0.8, 7.0, z * 2.4)], 0.12, bars, 6)
                g.path([(z * 2.4, 0.6, i * 0.8), (z * 2.4, 7.0, i * 0.8)], 0.12, bars, 6)
        g.taper((0, 6.9, 0), (5.9, 5.9), (3.6, 3.6), 0.9, top, bevel=0.1)
        g.path([(-0.5, 7.8, 0), (-0.4, 8.5, 0), (0.4, 8.5, 0), (0.5, 7.8, 0)], 0.14, bars, 6)
        g.box((0, 3.6, -2.62), (0.9, 0.8, 0.3), "gold", bevel=0.08)
        g.box((0, 3.55, -2.8), (0.18, 0.34, 0.08), "ink", bevel=0)
        g.add(c, (0, 0.7, 0), 0)


def fire(g, at, k=1.0, hot=("!lava", "!lava_l"), logs="wood_d", stones="stone"):
    with g.at(at, (0, 0, 0), k):
        for i in range(9):
            p = polar(2.0, i * 40)
            g.rock(p + Vector((0, 0.3, 0)), (1.0, 0.8, 1.0), stones, i)
        for i in range(5):
            p = polar(1.4, i * 72 + 10)
            g.path([p + Vector((0, 0.2, 0)), (0, 1.5, 0)], 0.24, logs, 6)
        for i, (x, z, L, r) in enumerate(((0, 0, 3.6, 0.8), (0.6, -0.3, 2.4, 0.55), (-0.55, -0.2, 2.7, 0.55), (0.1, 0.6, 2.2, 0.5), (0, -0.55, 1.8, 0.45))):
            g.path([(x, 0.4, z), (x * 1.2, 0.4 + L * 0.4, z * 1.2), (x * 0.7 + 0.15, 0.4 + L, z * 0.7)], [r * 0.7, r, 0], hot[i % 2], 5)


def log(g, a, b, r, color="wood", end="wood_l"):
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    g.path([a, b], r, color, 8)
    for p, s in ((a, -1), (b, 1)):
        g.path([p + d * s * 0.02, p + d * s * 0.06], r * 0.8, end, 8)


def stake(g, p, h, r, color="wood", tip="wood_l", lean=0.0):
    out = Vector((p[0], 0, p[2])).normalized() * lean
    p = Vector(p)
    g.path([p, p + Vector((0, h, 0)) + out], r, color, 7)
    g.path([p + Vector((0, h, 0)) + out, p + Vector((0, h + r * 2.2, 0)) + out * 1.2], [r, 0], tip, 7)


def banner(g, at, h, color, mark, turn=0, pole="wood_d", w=2.2, L=4.4):
    with g.at(at, (0, turn, 0)):
        g.path([(0, 0, 0), (0, h, 0)], 0.2, pole, 6)
        g.crystal((0, h, 0), (0, h + 1.0, 0), 0.26, "gold", 4, 0.3)
        g.path([(-w * 0.62, h - 0.6, -0.25), (w * 0.62, h - 0.6, -0.25)], 0.12, pole, 6)
        g.prism((0, h - 0.6, -0.3), [(-w / 2, 0), (w / 2, 0), (w / 2, -L), (w / 4, -L + 0.7), (0, -L - 0.1), (-w / 4, -L + 0.7), (-w / 2, -L)], 0.14, color, bevel=0.02)
        mark(g, (0, h - 2.5, -0.42))


def skull(g, at, k=1.0, color="white"):
    x, y, z = at
    g.prism((x, y, z), [(p * k, q * k) for p, q in mirror([(0, 0.8), (0.6, 0.65), (0.75, 0.1), (0.45, -0.25), (0.42, -0.7), (0, -0.7)])], 0.12, color, bevel=0.02)
    for s in SIDES:
        g.box((x + s * 0.3 * k, y + 0.12 * k, z - 0.07), (0.3 * k, 0.32 * k, 0.05), "ink", bevel=0)


def barrel(g, at, k=1.0, c="wood"):
    with g.at(at, (0, 0, 0), k):
        g.lathe((0, 0, 0), [(0.85, 0), (1.08, 0.8), (1.08, 1.5), (0.85, 2.3)], c, 10)
        for y, r in ((0.4, 1.0), (1.9, 1.0)):
            g.lathe((0, y, 0), [(r, -0.12), (r + 0.06, 0), (r, 0.12)], "iron", 10)


def crate(g, at, k=2.0, turn=0, c="wood_l", band="wood_d"):
    with g.at(at, (0, turn, 0), k):
        g.box((0, 0.5, 0), (1, 1, 1), c, bevel=0.04)
        for y in (0.08, 0.92):
            g.box((0, y, 0), (1.07, 0.15, 1.07), band, bevel=0.02)
        g.beam((-0.42, 0.14, -0.51), (0.42, 0.86, -0.51), 0.05, band, 0.14, bevel=0)


def tent(g, at, turn, w=9.0, d=9.0, h=7.5, cols=("red", "cream"), pole="wood_d", tusks=None, floor_c="leather_d"):
    """An A-frame tent, its flaps tied open at the front."""
    with g.at(at, (0, turn, 0)):
        n = 6
        sw = d / n
        for s in SIDES:
            for i in range(n):
                z = -d / 2 + sw * (i + 0.5)
                g.beam((s * w / 2, 0, z), (s * 0.05, h, z), sw * 0.995, cols[i % len(cols)], 0.28, bevel=0.03)
            g.prism((0, 0, -d / 2 + 0.1), [(s * w * 0.48, 0.1), (s * 0.02, h - 0.2), (s * w * 0.16, h * 0.42), (s * w * 0.27, 0.1)], 0.18, cols[0], bevel=0.03)
            for z in (-d / 2 - 0.35, d / 2 + 0.35):
                b, t = Vector((s * w * 0.55, -0.1, z)), Vector((-s * w * 0.09, h * 1.17, z))
                if tusks and z < 0:
                    g.path([b + Vector((s * 0.3, 0, -0.4)), Vector((s * w * 0.62, h * 0.4, z - 0.5)), Vector((s * w * 0.3, h * 0.95, z - 0.4)), Vector((-s * w * 0.1, h * 1.32, z - 0.5))], [0.62, 0.6, 0.42, 0], tusks, 7)
                else:
                    g.path([b, t], 0.26, pole, 6)
        g.prism((0, 0, d / 2 - 0.1), [(-w * 0.48, 0), (w * 0.48, 0), (0, h - 0.1)], 0.2, cols[-1])
        g.prism((0, 0, d / 2 - 0.4), [(-w * 0.45, 0), (w * 0.45, 0), (0, h - 0.4)], 0.2, floor_c)
        g.path([(0, h * 1.0, -d / 2 - 0.6), (0, h * 1.0, d / 2 + 0.6)], 0.22, pole, 6)
        g.box((0, 0.12, 0), (w * 0.8, 0.2, d * 0.9), floor_c, bevel=0.04)


def guards(m, group, spots):
    for i, ((x, z, turn), fn) in enumerate(zip(spots, enemies.GROUPS[group])):
        m["Guards"].add(fn(), (x, 0.1, z), turn)


# -- signs ----------------------------------------------------------------------------------

THEMES = {"Raider Tents": (1, "meadow"), "Log Fort": (2, "wood"), "Rock Towers": (3, "canyon"), "Troll Tents": (4, "snow"), "Volcano Throne": (5, "lava"), "Jungle Ruin": (5, "jungle"), "Frozen Bowl": (5, "ice")}


def sign(m, name, at=(0, 0, 0), k=1.0):
    """Wood planks on two posts: the level in a badge, the name burnt below, one touch of the place itself."""
    level, theme = THEMES[name]
    g = m["Sign"]
    with g.at(at, (0, 0, 0), k):
        for s in SIDES:
            g.box((s * 3.4, 3.1, 0.25), (0.65, 6.6, 0.65), "wood_d", (0, 0, s * -2), 0.09)
        for i, (y, w, r) in enumerate(((5.1, 8.9, 0.6), (3.5, 8.6, -0.5))):
            g.prism((0, y, -0.2), [(-w / 2, -0.76), (-w / 2 + 0.35, 0.0), (-w / 2 - 0.05, 0.76), (w / 2 - 0.2, 0.76), (w / 2 + 0.15, 0.1), (w / 2 - 0.15, -0.76)], 0.4, ("wood", "wood_d")[i], (0, 0, r), 0.07)
            for s in SIDES:
                g.stud((s * 3.4, y, -0.44), 0.13, "iron")
        badge = {"meadow": "red", "wood": "orange", "canyon": "canyon", "snow": "ice_d", "lava": "red_d", "jungle": "green_d", "ice": "blue"}[theme]
        g.prism((0, 6.5, -0.5), [(-2.0, -0.62), (-2.3, 0), (-2.0, 0.62), (2.0, 0.62), (2.3, 0), (2.0, -0.62)], 0.4, badge, bevel=0.1)
        if theme == "meadow":
            g.prism((3.4, 6.3, 0.1), [(0, 0.9), (1.9, 0.5), (0, 0.0)], 0.12, "red", bevel=0.02)
            for x, z in ((-3.9, -0.6), (3.0, -0.7), (4.1, -0.3)):
                for q in range(3):
                    g.prism((x + 0.25 * q, 0, z), [(-0.12, 0), (0.12, 0), (0.05 * (q - 1), 0.9)], 0.08, "grass")
        elif theme == "wood":
            for x, y, c, r in ((-4.0, 5.9, "orange", 20), (-3.5, 6.1, "red", -30), (3.9, 2.5, "orange_l", 40), (4.2, 5.9, "orange", -20)):
                g.prism((x, y, -0.5), mirror([(0, 0.55), (0.18, 0.2), (0.42, 0.1), (0.2, -0.15), (0, -0.45)]), 0.1, c, (0, 0, r), 0.02)
        elif theme == "canyon":
            for x, q in ((-3.6, 1.7), (3.7, 1.4), (-2.6, 1.0)):
                g.rock((x, q * 0.35, -0.3), (q * 1.3, q, q), "canyon" if q > 1.2 else "sand", int(q * 10))
        elif theme in ("snow", "ice"):
            for i, x in enumerate((-3.6, -1.9, 0.0, 1.8, 3.5)):
                if abs(x) > 1 or theme == "ice":
                    g.box((x, 5.95, -0.2), (1.7, 0.35, 0.7), "snow", (0, 0, 0.8), 0.12) if abs(x) > 1 else None
            for x, L in ((-3.9, 0.9), (-3.0, 0.6), (-1.2, 0.8), (0.9, 0.55), (2.4, 0.95), (3.5, 0.7)):
                g.crystal((x, 2.5, -0.2), (x, 2.4 - L, -0.2), 0.17, "ice", 5, 0.1)
            if theme == "ice":
                for s in SIDES:
                    for x, L in ((3.4, 2.2), (4.2, 1.4), (2.7, 1.2)):
                        g.crystal((s * x, 0, -0.5), (s * (x + 0.3), L, -0.7), 0.36, "!sky" if L == 1.4 else "ice", 6)
        elif theme == "lava":
            for s in SIDES:
                g.path([(s * 3.3, 6.1, 0.2), (s * 4.2, 6.5, 0.2), (s * 4.5, 7.6, 0.1)], [0.36, 0.3, 0], "basalt", 6)
                g.rock((s * 3.4, 0.5, 0.1), (1.8, 1.2, 1.5), "basalt", 3 + s)
            g.path([(-4.2, 4.72, -0.44), (-3.0, 4.8, -0.44), (-2.6, 4.7, -0.44)], [0.05, 0.1, 0.02], "!lava", 4)
            g.path([(4.3, 3.5, -0.44), (3.2, 3.55, -0.44), (2.4, 3.6, -0.44)], [0.05, 0.1, 0.02], "!lava", 4)
        elif theme == "jungle":
            g.path([(-3.9, 0, -0.2), (-3.0, 1.6, -0.5), (-3.9, 3.2, -0.6), (-3.2, 4.8, -0.6), (-3.8, 6.2, -0.4)], 0.14, "green_d", 5)
            for x, y, r in ((-3.3, 1.2, 60), (-3.3, 2.3, -60), (-3.9, 3.4, 40), (-3.3, 4.6, -50), (-3.7, 5.9, 30), (3.7, 5.8, -30), (3.4, 2.6, 30)):
                g.prism((x, y, -0.66), mirror([(0, 0.62), (0.26, 0.1), (0, -0.3)]), 0.1, "green_l", (0, 0, r), 0.02)
            g.rock((3.6, 0.5, -0.1), (1.7, 1.2, 1.4), "stone", 5)
            g.rock((3.5, 1.05, -0.1), (1.3, 0.4, 1.1), "moss", 6)
    x, y, z = at
    m.texts += [(f"LEVEL {level}" if level < 5 else "BOSS", (x, y + 6.5 * k, z - 0.72 * k), 0.82 * k, (1, 1, 1))]
    for i, word in enumerate(name.upper().split()):
        m.texts.append((word, (x, y + (5.1 - i * 1.6) * k, z - 0.44 * k), 1.2 * k, (1, 0.9, 0.68)))


# -- camps ----------------------------------------------------------------------------------

def raider_tents():
    m = Model("Raider Tents")
    R_ = 23
    floor(m, R_, "grass", "sand", "green_d")
    t, p, w = m["Tents"], m["Props"], m["Fence"]
    tent(t, (-13.2, 0, -1.5), -68)
    tent(t, (13.4, 0, 1.0), 72, cols=("orange_l", "cream"))
    tent(t, (-10.6, 0, 12.6), -28, 8, 8, 6.6, ("cream", "red_d"))
    for i, d in enumerate(around(4.0, 25, 14)):
        if i % 9 != 8:  # gaps where stakes fell
            stake(w, polar(R_ - 0.4, d), 4.2 + 0.7 * math.sin(i * 2.3), 0.62, "wood" if i % 3 else "wood_d", lean=0.5)
    for a0, a1 in ((27, 62), (66, 98), (102, 134), (138, 164)):
        for s in SIDES:
            for y in (1.4, 3.2):
                w.beam(polar(R_ - 1.1, s * a0, y), polar(R_ - 1.1, s * (a0 + a1) / 2, y), 0.3, "wood_d", 0.4)
                w.beam(polar(R_ - 1.1, s * (a0 + a1) / 2, y), polar(R_ - 1.1, s * a1, y), 0.3, "wood_d", 0.4)
    fire(p, (0, 0.1, -3.5), 1.15)
    for a in (60, 180, 300):
        c = polar(5.2, a) + Vector((0, 0.6, -3.5))
        d = polar(1, a + 90) * 2.2
        log(p, c - d, c + d, 0.6)
    cage(p, (7.6, 0.1, 13.0), -24, 1.0)
    for s in SIDES:
        banner(p, polar(R_ - 0.4, s * 21), 11, "red", lambda g, a: skull(g, a, 1.0), 0)
        p.box(polar(R_ - 0.4, s * 21) + Vector((0, 0.5, 0)), (1.7, 1.0, 1.7), "stone", bevel=0.15)
    barrel(p, (17.2, 0, -7.6)); barrel(p, (18.6, 0, -5.4)); barrel(p, (17.6, 2.35, -6.6), 0.8, "wood_l")
    crate(p, (-16.4, 0, -9.4), 2.6, 20); crate(p, (-13.9, 0, -10.6), 2.0, -14); crate(p, (-16.0, 2.6, -9.5), 1.7, 44, "wood", "red_d")
    # look-out platform
    with p.at((15.2, 0, 13.2), (0, 35, 0)):
        for x in SIDES:
            for z in SIDES:
                p.path([(x * 2.6, 0, z * 2.6), (x * 1.9, 9.0, z * 1.9)], 0.34, "wood_d", 6)
            p.beam((x * 2.4, 1.2, -2.5), (x * 1.95, 7.6, 2.0), 0.22, "wood", 0.3)
        p.box((0, 9.0, 0), (5.6, 0.45, 5.6), "wood_l", bevel=0.08)
        for x in SIDES:
            p.box((x * 2.6, 10.2, 0), (0.3, 0.4, 5.4), "wood", bevel=0.05)
            p.box((0, 10.2, x * 2.6), (5.4, 0.4, 0.3), "wood", bevel=0.05)
            for z in SIDES:
                p.path([(x * 2.6, 9.0, z * 2.6), (x * 2.5, 13.2, z * 2.5)], 0.2, "wood_d", 6)
        p.taper((0, 13.0, 0), (6.8, 6.8), (0.6, 0.6), 2.6, "red", bevel=0.08)
        for i in range(8):
            p.box((0, 1.0 + i * 1.05, -2.9 + i * 0.09), (1.5, 0.2, 0.2), "wood_l", bevel=0.03)
        for x in SIDES:
            p.path([(x * 0.8, 0, -3.0), (x * 0.8, 9.4, -2.2)], 0.13, "wood_d", 5)
    sign(m, "Raider Tents", (-11.5, 0, -R_ - 1.8), 0.85)
    guards(m, "raiders", ((-5.6, -12, 14), (6.0, -9, -20), (3.2, 4.5, 0)))
    for x, z, k in ((-26, 12, 1.0), (26.5, -6, 0.9)):
        with m["Trees"].at((x, -0.4, z), (0, x * 3, 0), k):
            nature.old_oak(m["Trees"])
    return m


def log_fort():
    m = Model("Log Fort")
    R_ = 26
    floor(m, R_, "moss", "sand", "canyon_d")
    w, p = m["Walls"], m["Props"]
    n = 10
    cor = [polar(R_, 18 + 36 * i) for i in range(n)]  # corner posts; the front side lies between the first and the last
    for i in range(n):
        a, b = cor[i], cor[(i + 1) % n]
        front, back = i == n - 1, i == 4
        if not front and not back:
            d = (b - a)
            for k in range(6):
                log(w, a - d * 0.03 + Vector((0, 0.65 + 1.2 * k, 0)), b + d * 0.03 + Vector((0, 0.65 + 1.2 * k, 0)), 0.64, "wood" if k % 2 else "wood_d")
            inn = lambda v, y, q=0.9: Vector((v.x * q, y, v.z * q))
            w.beam(inn(a, 5.2), inn(b, 5.2), 2.4, "wood_l", 0.3)  # walkway
            for t in (0.2, 0.5, 0.8):
                c = a.lerp(b, t)
                w.path([inn(c, 0, 0.86), inn(c, 5.2, 0.86)], 0.26, "wood_d", 6)
            for k in range(7):  # pointed tops
                c = a.lerp(b, (k + 0.5) / 7) + Vector((0, 7.2, 0))
                stake(w, c, 1.1, 0.5, "wood_d" if k % 2 else "wood")
    for i, c in enumerate(cor):
        if i not in (0, n - 1, 4, 5):
            stake(w, c, 9.0, 0.95, "wood_d")
    for i in (0, n - 1):  # gate towers
        c = cor[i]
        with w.at(c, (0, 0, 0)):
            for x in SIDES:
                for z in SIDES:
                    log(w, (x * 2.3, 0, z * 2.3), (x * 2.3, 14.6, z * 2.3), 0.5, "wood_d")
            for k in range(8):
                for s in SIDES:
                    log(w, (-2.9, 0.6 + 1.1 * k, s * 2.3), (2.9, 0.6 + 1.1 * k, s * 2.3), 0.52, "wood" if k % 2 else "wood_l")
                    log(w, (s * 2.3, 1.1 + 1.1 * k, -2.9), (s * 2.3, 1.1 + 1.1 * k, 2.9), 0.52, "wood")
            w.box((0, 9.6, 0), (7.0, 0.5, 7.0), "wood_l", bevel=0.1)
            for s in SIDES:
                w.box((0, 11.1, s * 3.1), (6.6, 0.45, 0.35), "wood", bevel=0.06)
                w.box((s * 3.1, 11.1, 0), (0.35, 0.45, 6.6), "wood", bevel=0.06)
            w.taper((0, 14.4, 0), (8.2, 8.2), (5.2, 5.2), 1.7, "orange", bevel=0.12)
            w.taper((0, 16.0, 0), (5.8, 5.8), (0.6, 0.6), 2.8, "red", bevel=0.12)
            w.box((0, 6.2, -3.0), (1.6, 2.2, 0.3), "ink", bevel=0.05)
    a, b = cor[n - 1], cor[0]
    for y in (11.0, 12.3):
        log(w, a + Vector((2, y, 0)), b + Vector((-2, y, 0)), 0.6, "wood")
    w.prism((0, 9.6, a.z - 0.7), mirror([(0, 1.5), (2.8, 1.3), (2.4, -1.0), (0, -1.7)]), 0.4, "wood_d", bevel=0.1)
    skull(w, (0, 9.7, a.z - 1.0), 1.5)
    for s in SIDES:  # open gates folded back
        with w.at((s * 5.4, 0, a.z + 0.4), (0, s * 68, 0)):
            for k in range(4):
                w.box((-s * (0.7 + 1.1 * k), 4.0, 0), (1.05, 7.8, 0.4), "wood_l" if k % 2 else "wood", bevel=0.06)
            for y in (2, 6):
                w.box((-s * 2.35, y, -0.28), (4.5, 0.5, 0.2), "iron", bevel=0.04)
    # back door: a plain frame
    a, b = cor[4], cor[5]
    for c in (a, b):
        stake(w, c, 9.0, 0.95, "wood_d")
    log(w, a.lerp(b, -0.03) + Vector((0, 8.0, 0)), b.lerp(a, -0.03) + Vector((0, 8.0, 0)), 0.7, "wood")
    # longhouse
    h = m["House"]
    with h.at((-13.0, 0, 3.0), (0, -72, 0)):
        for k in range(5):
            for z in SIDES:
                log(h, (-6.6, 0.6 + 1.1 * k, z * 4), (6.6, 0.6 + 1.1 * k, z * 4), 0.55, "wood" if k % 2 else "wood_l")
            for x in SIDES:
                log(h, (x * 6, 1.1 + 1.1 * k, -4.5), (x * 6, 1.1 + 1.1 * k, 4.5), 0.55, "wood")
        h.prism((0, 5.6, 0), [(-4.4, 0), (4.4, 0), (0, 4.0)], 12.0, "wood_d", (0, 90, 0), 0.05)
        for s in SIDES:
            for r in range(4):  # shingle rows
                h.box((0, 5.75 + r * 1.12, s * (4.75 - r * 1.22)), (14.4, 0.4, 2.0), ("red", "orange", "red", "orange")[r], (s * 38, 0, 0), 0.08)
        log(h, (-7.6, 9.9, 0), (7.6, 9.9, 0), 0.5, "wood_d")
        h.box((0, 2.5, -4.55), (2.8, 5.0, 0.5), "wood_d", bevel=0.08)
        h.box((0, 2.4, -4.8), (2.1, 4.4, 0.2), "leather", bevel=0.05)
        for s in SIDES:
            h.box((s * 4, 3.2, -4.6), (1.8, 1.6, 0.4), "!sun", bevel=0.05)
            h.box((s * 4, 3.2, -4.75), (0.2, 1.7, 0.3), "wood_d", bevel=0)
    fire(p, (1.0, 0.1, -4.5), 1.1)
    cage(p, (9.5, 0.1, 10.0), -35, 1.0)
    for i, (x, y, z) in enumerate(((13, 0.8, -8), (14.6, 0.8, -8), (16.2, 0.8, -8), (13.8, 2.2, -8), (15.4, 2.2, -8), (14.6, 3.6, -8))):
        log(p, (x, y, z - 3.2), (x, y, z + 3.2), 0.8)
    barrel(p, (17.4, 0, 1.2)); barrel(p, (18.4, 0, 3.6)); crate(p, (16.4, 0, 6.0), 2.4, 30)
    for s in SIDES:
        p.prism((s * 8.05, 13.9, cor[0].z - 3.6), [(-1.3, 0), (1.3, 0), (1.3, -4.6), (0, -5.8), (-1.3, -4.6)], 0.16, "red", bevel=0.02)
        skull(p, (s * 8.05, 11.6, cor[0].z - 3.75), 1.1)
    sign(m, "Log Fort", (-15.5, 0, -R_ - 1.6), 0.85)
    guards(m, "raiders", ((-5.4, -16, 14), (5.6, -13, -20), (0.5, 6.0, 0)))
    for x, z, k in ((-29, 13, 1.0), (29, 8, 1.05), (28, -13, 0.8)):
        with m["Trees"].at((x, -0.5, z), (0, x * 5, 0), k):
            nature.autumn_oak(m["Trees"])
    with m["Trees"].at((-29.5, -0.5, -9), (0, 0, 0), 0.9):
        nature.gold_birch(m["Trees"])
    return m


def strata(g, at, r, h, seed, segs=7):
    """A canyon tower: bands of colour, each ledge a little different."""
    rr = random.Random(seed)
    y, i = 0.0, 0
    cols = ("canyon_d", "canyon", "sand", "canyon", "orange", "canyon_d", "sand")
    while y < h - 0.1:
        d = min(rr.uniform(1.6, 3.2), h - y)
        k = 1 - 0.35 * y / h
        q = r * k * rr.uniform(0.92, 1.08)
        g.lathe((at[0], y, at[2]), [(q * 0.95, 0), (q * 1.04, d * 0.3), (q * 1.0, d * 0.8), (q * 0.9, d)], cols[i % 7], segs, (0, rr.uniform(0, 50), 0))
        y += d
        i += 1
    return h


def rock_towers():
    m = Model("Rock Towers")
    R_ = 28
    floor(m, R_, "sand", "tan", "canyon_d")
    t, p = m["Towers"], m["Props"]
    spots = [(-34, 4.4, 15), (36, 4.6, 17), (84, 5.0, 14), (-86, 5.2, 18), (134, 4.8, 17), (-136, 4.6, 14)]
    tops = []
    for i, (a, r, h) in enumerate(spots):
        c = polar(R_ - 4.6, a)
        strata(t, c, r, h, i + 3)
        tops.append(c + Vector((0, h, 0)))
        t.cyl((c.x, h + 0.25, c.z), r * 0.92, 0.5, "wood_l", segs=8)  # deck
        for k in range(8):
            q = Vector((c.x, 0, c.z)) + polar(r * 0.86, 45 * k + 22)
            t.path([(q.x, h + 0.4, q.z), (q.x, h + 2.2, q.z)], 0.16, "wood_d", 5)
            q2 = Vector((c.x, 0, c.z)) + polar(r * 0.86, 45 * k + 67)
            t.path([(q.x, h + 2.0, q.z), (q2.x, h + 2.0, q2.z)], 0.1, "straw", 5)
        if i in (1, 3, 4):  # roofs on the high ones
            for k in range(4):
                q = polar(r * 0.62, 90 * k + 45)
                t.path([(c.x + q.x, h + 0.4, c.z + q.z), (c.x + q.x, h + 4.4, c.z + q.z)], 0.2, "wood_d", 6)
            t.lathe((c.x, h + 4.2, c.z), [(r * 1.0, 0), (r * 0.96, 0.3), (0, 2.8)], ("red", "orange_l", "red")[i // 2], 6)
    for i, j in ((0, 3), (3, 5), (1, 2), (2, 4)):  # plank bridges
        a, b = tops[i], tops[j]
        dv = Vector((b.x - a.x, 0, b.z - a.z)).normalized()
        a, b = a + dv * 3.8 + Vector((0, 0.4, 0)), b - dv * 3.8 + Vector((0, 0.4, 0))
        side = Vector((-dv.z, 0, dv.x))
        n = max(4, int((b - a).length / 1.1))
        pts = [a.lerp(b, k / n) - Vector((0, 1.5 * math.sin(math.pi * k / n), 0)) for k in range(n + 1)]
        for k in range(n):
            c = (pts[k] + pts[k + 1]) / 2
            t.beam(c - side * 1.3, c + side * 1.3, 0.85, "wood_l" if k % 2 else "wood", 0.22)
        for s in SIDES:
            t.path([q + side * s * 1.3 + Vector((0, 1.6, 0)) for q in pts], 0.09, "straw", 5)
            for q in pts[::2]:
                t.path([q + side * s * 1.3, q + side * s * 1.3 + Vector((0, 1.6, 0))], 0.07, "straw", 4)
    # stone arch over the entrance
    for s in SIDES:
        c = polar(R_ + 0.6, s * 17)
        strata(t, (c.x, 0, c.z), 2.3, 9.5, 20 + s, 6)
    c = polar(R_ + 0.6, 17)
    for x, w, col in ((-5.8, 5.6, "canyon"), (0, 6.4, "orange"), (5.8, 5.6, "canyon")):
        t.rock((x, 10.6 + (0.5 if x == 0 else 0), c.z), (w + 1.2, 2.8, 3.6), col, int(abs(x)) + 2, cut=0.18)
    skull(t, (0, 10.9, c.z - 2.0), 1.7, "bone")
    for i, d in enumerate(around(11, 30, 17, 4)):  # low boulders between the towers
        q = 2.2 + 1.1 * ((i * 5) % 3)
        c = polar(R_ - 1.0, d)
        t.rock((c.x, q * 0.35, c.z), (q * 1.5, q, q * 1.4), ("canyon", "canyon_d", "sand")[i % 3], i, (0, i * 40, 0))
    for i in (0, 1):  # ladders and banners on the front towers
        c = polar(R_ - 4.6, spots[i][0])
        h = spots[i][2]
        for s in SIDES:
            p.path([(c.x + s * 0.8, 0, c.z - 6.4 + 0.2), (c.x + s * 0.8, h + 1.4, c.z - 3.3)], 0.15, "wood_d", 5)
        for k in range(int(h)):
            f = (k + 0.7) / h
            p.box((c.x, f * h, c.z - 6.2 + 2.9 * f), (1.6, 0.2, 0.2), "wood_l", bevel=0.03)
    for i in (2, 3):
        c = polar(R_ - 4.6, spots[i][0])
        s = 1 if c.x > 0 else -1
        p.prism((c.x - s * 4.9, spots[i][2] - 0.4, c.z), [(-1.4, 0), (1.4, 0), (1.4, -6.0), (0, -7.4), (-1.4, -6.0)], 0.18, "red", (0, s * -90, 0), 0.02)
    fire(p, (0, 0.1, -5), 1.1, stones="canyon")
    cage(p, (0, 0.1, 6.5), 0, 1.1)
    barrel(p, (-9, 0, -8), c="wood_l"); barrel(p, (-10.8, 0, -6.4)); crate(p, (9.5, 0, -9), 2.5, 18); crate(p, (11.2, 0, -6.6), 1.9, -20)
    sign(m, "Rock Towers", (-15.8, 0, -R_ - 1.4), 0.85)
    guards(m, "raiders", ((-5.2, -15, 14), (5.6, -13, -20), (-6.6, 3.5, 10)))
    for x, z, k in ((-29.5, -11, 0.9), (30, 5, 1.0), (27, -16, 0.65), (-30, 9, 0.7)):
        with m["Trees"].at((x, -0.4, z), (0, x * 2, 0), k):
            nature.cactus(m["Trees"])
    return m


def troll_tents():
    m = Model("Troll Tents")
    R_ = 30
    floor(m, R_, "snow", "ice_l", "ice_d")
    t, w, p = m["Tents"], m["Walls"], m["Props"]
    for x, z, a, k in ((-17, -2, -72, 1.2), (17, -1, 72, 1.2), (-14.2, 14.6, -34, 1.05), (14.4, 14.6, 34, 1.05)):
        with t.at((x, 0, z), (0, a, 0), k):
            tent(t, (0, 0, 0), 0, 10.5, 10, 8.4, ("leather", "tan", "leather"), "wood_d", "bone", "brown_d")
            for s in SIDES:  # snow on the hides, fur at the hem
                for i in range(3):
                    t.beam((s * 2.6, 4.5, -3.3 + 3.3 * i), (s * 0.35, 8.1, -3.3 + 3.3 * i), 2.6 - 0.5 * (i % 2), "snow", 0.42, bevel=0.12)
                for i in range(6):
                    t.rock((s * 5.3, 0.4, -4.3 + 1.7 * i), (1.3, 1.1, 1.9), "snow", i + 7)
    for i, d in enumerate(around(6.4, 23, 13, 1)):  # wall of ice blocks with spikes
        c = polar(R_ - 0.6, d)
        h = 4.2 + 1.6 * ((i * 7) % 3) / 2
        w.box((c.x, h / 2, c.z), (3.5, h, 2.6), ("ice", "ice_l", "ice_d")[i % 3], (0, -d, 0), 0.28)
        w.box((c.x, h + 0.1, c.z), (3.4, 0.5, 2.5), "snow", (0, -d, 0), 0.16)
        if i % 3 == 1:
            o = polar(1, d)
            w.crystal(c + Vector((0, h * 0.5, 0)), c + o * 2.2 + Vector((0, h + 3.6, 0)), 0.9, "ice", 6)
    for s in SIDES:  # tusk gate with a lantern of blue fire
        c = polar(R_ - 0.3, s * 19)
        w.path([c, c + Vector((s * 1.6, 5.5, 0)), c + Vector((s * 0.4, 10.5, 0)), c + Vector((-s * 4.2, 14, 0)), c + Vector((-s * 7.2, 14.8, 0))], [1.5, 1.35, 1.05, 0.6, 0.0], "bone", 8)
        w.rock(c + Vector((0, 0.8, 0)), (4.6, 2.6, 4.2), "ice_d", 5 + s)
        for y in (2.4, 3.2):
            w.lathe(c + Vector((s * 0.9, y, 0)), [(1.62, -0.2), (1.7, 0), (1.6, 0.2)], "leather_d", 8, (0, 0, -s * 14))
    fire(p, (0, 0.1, -5), 1.4, ("!sky", "ice_l"), stones="ice_d")
    # totem: three grumpy troll faces
    with p.at((8.2, 0, 4.0), (0, -16, 0)):
        for i, (c, d) in enumerate((("troll", "troll_d"), ("ice_l", "ice"), ("ice_d", "blue_d"))):
            y = 0.3 + 3.5 * i
            p.box((0, y + 1.7, 0), (3.6 - 0.3 * i, 3.4, 3.2 - 0.3 * i), c, bevel=0.3)
            f = Face(p, y=y - 0.3, r=0, flat=-(1.6 - 0.15 * i), s=2.7)
            f.eyes(v=0.8, w=0.16, h=0.24, gap=0.28, cut=0.4); f.brows(0.4, v=1.0, w=0.09, gap=0.28)
            (f.clench if i % 2 == 0 else f.frown)(w=0.3, v=0.4)
            for s in SIDES:
                p.path([(s * 0.95, y + 0.7, -1.7), (s * 1.05, y + 1.0, -2.0), (s * 1.05, y + 1.9, -2.0)], [0.2, 0.2, 0], "bone", 5)
        for s in SIDES:
            p.path([(s * 1.4, 9.8, 0), (s * 2.6, 10.6, 0), (s * 2.8, 12.2, -0.4)], [0.5, 0.4, 0], "bone", 6)
            p.box((s * 2.7, 5.4, 0), (2.4, 0.9, 0.5), "troll_d", (0, 0, s * 18), 0.12)
        p.rock((0, 10.9, 0), (2.8, 0.7, 2.6), "snow", 4)
    cage(p, (-6.0, 0.1, 6.0), 14, 1.1, "ice_d", "wood_d")
    for x, z, k in ((-9.5, -14, 1.0), (10.5, -14.5, 1.2)):
        for i in range(3):
            p.path([polar(1.8 * k, 120 * i) + Vector((x, 0, z)), Vector((x, 4.6 * k, z))], 0.2, "wood_d", 5)
        p.taper((x, 1.0 * k, z), (1.6, 0.4), (2.0, 0.5), 2.0 * k, "ice", bevel=0.1)  # a hanging fish-steak of ice
    sign(m, "Troll Tents", (-17, 0, -R_ - 1.6), 0.85)
    guards(m, "frost-trolls", ((-5.8, -17, 14), (6.0, -15, -20), (0.6, 3.0, 0)))
    for x, z, fn, k in ((-32.5, 10, nature.snowy_pine, 1.0), (32, 14, nature.snowy_pine, 1.1), (32.5, -8, nature.frozen_dead, 1.0), (-33, -9, nature.ice_crystal, 0.7)):
        with m["Trees"].at((x, -0.4, z), (0, x * 4, 0), k):
            fn(m["Trees"])
    return m


# -- boss places ----------------------------------------------------------------------------

def volcano_throne():
    m = Model("Volcano Throne")
    R_ = 35
    g, w, th = m["Ground"], m["Walls"], m["Throne"]
    g.lathe((0, 0, 0), [(R_ + 6, -2.0), (R_ + 6, -0.8), (R_ + 5, 0)], "basalt_d", 24)
    g.cyl((0, 0.02, 0), R_ + 3, 0.16, "basalt_l", segs=24, bevel=0)
    # lava moat, bridged at the front and the back; the arena floor is cracked plates
    g.lathe((0, 0.06, 0), [(R_ - 9.5, 0), (R_ - 9.5, 0.1), (R_ - 4.6, 0.1), (R_ - 4.6, 0), (R_ - 9.5, 0)], "!lava", 24, cap=False)
    for r in (R_ - 9.7, R_ - 4.4):
        for i in range(36):
            c = polar(r, i * 10 + (3 if r > 28 else 0))
            if abs(c.x) > 5:
                g.rock((c.x, 0.35, c.z), (4.6 if r > 28 else 4.0, 1.0, 1.4), "basalt" if i % 2 else "basalt_d", i, (0, -(i * 10), 0), cut=0.16)
    for s in SIDES:
        g.box((0, 0.35, s * (R_ - 7)), (9.6, 0.6, 7.0), "basalt", bevel=0.15)
        for x in SIDES:
            g.rock((x * 4.9, 0.9, s * (R_ - 7)), (1.1, 1.3, 7.2), "basalt_d", 5)
    g.cyl((0, 0.1, 0), 13, 0.16, "!lava", segs=12, bevel=0)
    for ring, (r0, r1, n) in enumerate(((0.0, 4.6, 6), (5.0, 9.0, 9), (9.4, 13.2, 12))):
        for i in range(n):
            a0, a1 = 360 * (i + 0.03) / n + ring * 11, 360 * (i + 0.97) / n + ring * 11
            poly = [polar(r1, a0), polar(r1, (a0 + a1) / 2), polar(r1, a1)] + ([polar(r0, a1), polar(r0, a0)] if r0 else [polar(0.3, (a0 + a1) / 2)])
            g.prism((0, 0.22, 0), [(p.x, -p.z) for p in poly], 0.34, ("basalt", "basalt_l", "basalt_d")[(i + ring) % 3], (-90, 0, 0), 0.06)
    # basalt columns all round
    for i, d in enumerate(around(3.7, 17, 15, 1)):
        for k in range(2):
            c = polar(R_ - 1.4 + 2.9 * k, d + 1.8 * k)
            h = 5 + 4.5 * abs(math.sin(i * 1.7 + k)) + 4 * k + 5 * (abs((d + 180) % 360 - 180) / 180)
            w.cyl((c.x, h / 2, c.z), 1.75, h, ("basalt", "basalt_l", "basalt_d")[(i + k) % 3], segs=6, bevel=0.18)
        if i % 9 == 4 and abs(d - 180) > 32:  # lava falls
            c = polar(R_ - 3.4, d)
            w.path([polar(R_ - 1.2, d, 9.5), polar(R_ - 3.2, d, 9.2), polar(R_ - 3.5, d, 4), polar(R_ - 5.2, d, 0.3)], [0.9, 1.0, 0.9, 1.3], "!lava_l", 6, flat=0.6)
    for s in SIDES:  # gate horns
        c = polar(R_ + 1, s * 13)
        w.path([c, c + Vector((s * 2.6, 8, 0)), c + Vector((s * 1.2, 15, 0)), c + Vector((-s * 2.6, 20, -1))], [2.4, 2.0, 1.3, 0], "basalt_d", 6)
        w.path([c + Vector((s * 2.3, 6.8, 0)), c + Vector((s * 2.6, 8, 0)), c + Vector((s * 2.45, 9.0, 0))], [2.16, 2.1, 1.98], "!lava", 6)
    # the throne stands on an arch over the back door
    z = R_ - 1.5
    for s in SIDES:
        th.taper((s * 8.0, 0, z), (6.4, 9), (5.4, 7.6), 10.5, "basalt", bevel=0.35)
        th.taper((s * 8.0, 0, z - 4.6), (4.0, 2.6), (2.6, 1.2), 7, "basalt_l", bevel=0.25)
    th.box((0, 11.2, z), (22, 2.4, 9.6), "basalt_l", bevel=0.35)
    th.box((0, 12.6, z), (18, 0.9, 8.6), "basalt_d", bevel=0.2)
    th.box((0, 10.2, z - 4.9), (10, 0.7, 0.5), "!lava", bevel=0.1)
    th.box((0, 14.6, z - 0.8), (8.6, 3.2, 6.4), "basalt", bevel=0.35)
    th.box((0, 16.3, z - 1.0), (6.6, 0.5, 5.6), "red_d", bevel=0.2)
    th.prism((0, 16, z + 2.6), mirror([(0, 15.5), (1.6, 12.5), (3.2, 13.6), (4.0, 9), (4.8, 0)]), 2.2, "basalt_d", bevel=0.3)
    th.prism((0, 17.0, z + 1.4), mirror([(0, 11.5), (1.9, 8.8), (2.8, 0)]), 0.5, "red_d", bevel=0.1)
    th.prism((0, 21.5, z + 1.1), mirror([(0, 3.0), (1.1, 0), (0, -2.6)]), 0.6, "!lava", bevel=0.05)
    for s in SIDES:
        th.box((s * 4.4, 17.4, z - 1.0), (1.8, 3.0, 6.0), "basalt_l", bevel=0.3)
        th.crystal((s * 4.4, 18.6, z - 3.2), (s * 4.7, 21.4, z - 4.0), 0.75, "!lava", 5)
        for x, L in ((7.2, 9), (9.6, 6)):
            th.crystal((s * x, 12.6, z + 1), (s * (x + 1.8), 12.6 + L, z + 1.6), 1.3, "basalt", 5, 0.3)
    sign(m, "Volcano Throne", (-17, 0, -R_ - 2.6), 1.0)
    for x, zz in ((-38.5, 6), (38, 12)):
        with m["Trees"].at((x, -0.2, zz), (0, x, 0), 1.0):
            nature.burnt_tree(m["Trees"])
    return m


def palm(g, h=9.0, lean=1.6):
    g.path([(0, -0.1, 0), (lean * 0.2, h * 0.35, 0), (lean * 0.6, h * 0.7, 0), (lean, h, 0)], [0.8, 0.55, 0.5, 0.42], "wood", 7)
    for i in range(1, 6):
        t = i / 6
        g.lathe((lean * t * t, h * t, 0), [(0.66, 0), (0.56, 0.22)], "wood_d", 7)
    for i in range(8):
        with g.at((lean, h, 0), (0, 45 * i, 0)):
            q = 1.0 if i % 2 else 0.85
            top = [(0, 0.1, 0), (2.0 * q, 1.1, 0), (4.0 * q, 0.6, 0), (5.6 * q, -1.4, 0)]
            wd = [0.35, 1.05, 0.95, 0.0]
            v = []
            for (x, y, _), b in zip(top, wd):
                v += [(x, y - 0.3 * b, -b), (x, y + 0.12, 0), (x, y - 0.3 * b, b)]
            f = []
            for k in range(3):
                a = 3 * k
                f += [(a, a + 1, a + 4, a + 3), (a + 1, a + 2, a + 5, a + 4)]
            v += [(x, y - 0.16, z) for x, y, z in v]
            f += [tuple(k + 12 for k in ff[::-1]) for ff in f]
            g.mesh(v, f, "green" if i % 2 else "green_l")
    for a in (0, 130, 240):
        p = polar(0.6, a)
        g.rock((lean + p.x, h - 0.5, p.z), (0.8, 0.8, 0.8), "brown", a + 1)


def jungle_ruin():
    m = Model("Jungle Ruin")
    R_ = 35
    g, w, t = m["Ground"], m["Walls"], m["Temple"]
    floor(m, R_, "grass", "stone_l", "green_d")
    for i in range(46):  # broken paving
        r = random.Random(i)
        c = polar(r.uniform(3, 26), r.uniform(0, 360))
        g.box((c.x, 0.16, c.z), (r.uniform(2.4, 4), 0.3, r.uniform(2.2, 3.4)), ("stone", "stone_l", "moss")[i % 3], (0, r.uniform(0, 90), 0), 0.1)
    for x, z, q in ((-17, -10, 5.0), (18, -4, 5.6), (-15, 12, 4.2)):  # slime pools
        g.lathe((x, 0.05, z), [(q + 0.9, 0), (q + 0.8, 0.7), (q, 0.7), (q, 0.3)], "stone_d", 9, cap=False)
        g.cyl((x, 0.3, z), q + 0.1, 0.2, "lime", segs=9, bevel=0)
        for a in (20, 150, 260):
            c = polar(q * 0.5, a)
            g.lathe((x + c.x, 0.35, z + c.z), [(0.8, 0), (0.6, 0.45), (0, 0.65)], "green_l", 7)
    # ruined ring wall
    for i, d in enumerate(around(7.4, 19, 20, 2)):
        rows = 2 + (i * 5) % 4
        for k in range(rows):
            c = polar(R_ - 1.2, d + (1.8 if k % 2 else 0))
            w.box((c.x, 1.25 + 2.4 * k, c.z), (4.7, 2.35, 3.0), ("stone", "stone_d", "stone_l")[(i + k) % 3], (0, -d, 0), 0.22)
        c = polar(R_ - 1.2, d)
        if i % 2:
            w.rock((c.x, 2.4 * rows + 0.3, c.z), (4.4, 1.0, 3.3), "moss", i)
        if i % 3 == 0:
            for k in range(3):
                q = polar(R_ - 2.85, d - 2.4 + 2.4 * k)
                w.path([(q.x, 2.4 * rows + 0.3, q.z), (q.x, 2.4 * rows - 1.6 - k * 0.7, q.z)], [0.32, 0.12], "green", 4)
    for s in SIDES:  # great stone heads beside the entrance
        c = polar(R_ + 0.5, s * 18.5)
        with w.at((c.x, 0, c.z), (0, s * 8, 0)):
            w.box((0, 0.9, 0), (8.6, 1.8, 7.4), "stone_d", bevel=0.3)
            w.box((0, 6.6, 0), (7.4, 9.8, 6.2), "stone", bevel=0.7)
            f = Face(w, y=1.6, r=0, flat=-3.1, s=7.4)
            f.eyes("dark", v=0.72, w=0.17, h=0.26, gap=0.24, shine=False); f.brows(0.25, v=0.96, w=0.1, color="stone_d", gap=0.24, half=0.17)
            f.clench(w=0.26, v=0.3, h=0.17, n=4, color="stone_l", rim="dark")
            w.box((0, 12.0, 0), (8.2, 1.7, 7.0), "stone_d", bevel=0.3)
            for x in (-2.6, 0, 2.6):
                w.box((x, 13.4, 0), (1.7, 1.5, 5.4), "stone_l", bevel=0.25)
            w.rock((1.5, 14.0, 0.6), (4.6, 1.2, 5), "moss", 8)
            w.path([(-3.4, 12.6, -3.3), (-3.1, 9, -3.3), (-3.5, 6, -3.3), (-3.0, 3, -3.3)], [0.34, 0.3, 0.24, 0.05], "green", 5)
    # stepped temple over the back door, its tunnel left open
    z = R_ + 0.5
    for i, (wd, dp, y, h) in enumerate(((34, 12, 0, 5), (27, 10, 5, 4.4), (20, 8, 9.4, 4))):
        if i < 2:
            gap = 10
            for s in SIDES:
                t.box((s * (gap / 2 + (wd - gap) / 4), y + h / 2, z), ((wd - gap) / 2, h, dp), "stone_l" if i % 2 else "stone", bevel=0.3)
                t.box((s * (gap / 2 + (wd - gap) / 4), y + h + 0.05, z), ((wd - gap) / 2 + 0.4, 0.6, dp + 0.5), "stone_d", bevel=0.15)
        else:
            t.box((0, y + h / 2, z), (wd, h, dp), "stone", bevel=0.3)
            t.box((0, y + h, z), (wd + 0.8, 0.8, dp + 0.8), "stone_d", bevel=0.2)
    t.box((0, 9.6, z - 5.0), (12.6, 1.4, 1.8), "stone_d", bevel=0.2)
    t.box((0, 16.0, z), (11, 4.4, 6.4), "stone_l", bevel=0.35)
    t.box((0, 18.6, z), (13, 1.1, 7.6), "stone_d", bevel=0.25)
    t.taper((0, 19.1, z), (10, 5.6), (5, 3), 2.4, "stone", bevel=0.25)
    f = Face(t, y=12.6, r=0, flat=z - 3.25, s=5.4)
    f.eyes("!leaf", v=0.7, w=0.2, h=0.22, gap=0.36, shine=False)
    f.jagged(w=0.42, v=0.36, h=0.1, n=6, color="!leaf", bend=0.2)
    for x, y, zz, q in ((-12, 9.8, z - 2.5, 5.5), (11, 9.8, z - 2.5, 6), (4, 13.8, z - 3, 5), (-15.4, 5.4, z - 4, 4), (2.4, 19.2, z - 1, 4.4)):
        t.rock((x, y, zz), (q, 1.1, 3.4), "moss", int(q * 9))
        t.path([(x, y, zz - 1.6), (x + 0.3, y - 2.8, zz - 2.3)], [0.4, 0.06], "green", 4)
    for s in SIDES:  # broken pillars
        for a, h in ((48, 9), (118, 6)):
            c = polar(23, s * a)
            t.box((c.x, 0.5, c.z), (3.6, 1.0, 3.6), "stone_d", bevel=0.2)
            t.cyl((c.x, h / 2, c.z), 1.25, h, "stone_l", segs=8, bevel=0.15)
            t.rock((c.x, h + 0.2, c.z), (2.6, 1.0, 2.6), "moss" if h > 7 else "stone", a)
    sign(m, "Jungle Ruin", (-20.5, 0, -R_ - 3.2), 1.0)
    for x, zz, h in ((-39, -6, 11), (38, -12, 9), (39, 10, 12), (-38, 14, 10), (-32, 25, 13), (32, 26, 11)):
        with m["Trees"].at((x, -0.3, zz), (0, x * 7, 0), 1.0):
            palm(m["Trees"], h)
    return m


def frozen_bowl():
    m = Model("Frozen Bowl")
    R_ = 35
    g, w, b = m["Ground"], m["Walls"], m["Bones"]
    g.lathe((0, 0, 0), [(R_ + 6, -2.0), (R_ + 6, -0.8), (R_ + 5, 0)], "ice_d", 24)
    g.cyl((0, 0.02, 0), R_ + 3, 0.16, "snow", segs=24, bevel=0)
    g.cyl((0, 0.12, 0), 24, 0.12, "ice", segs=14, bevel=0)  # frozen lake
    g.cyl((0, 0.16, 0), 15, 0.12, "ice_l", segs=11, bevel=0)
    for i in range(7):  # cracks
        a = i * 51 + 12
        pts = [polar(1.2, a, 0.27), polar(6, a + 7, 0.27), polar(11, a - 5, 0.27), polar(18 + i % 3 * 2, a + 5, 0.24)]
        g.path(pts, [0.06, 0.22, 0.2, 0.03], "ice_d", 4, flat=1.0)
    for i in range(18):
        c = polar(24.4, i * 20 + 5)
        if abs(c.x) > 5.5:
            g.rock((c.x, 0.4, c.z), (7, 1.5, 3.2), "snow", i, (0, -(i * 20 + 5), 0), rough=0.08)
    # the bowl: two rising rings of ice cliffs
    for i, d in enumerate(around(7.2, 17, 17, 2)):
        for k in range(2):
            c = polar(R_ - 2.6 + 4.2 * k, d + 3.4 * k)
            h = (4.6 if k == 0 else 10) + 2.6 * abs(math.sin(i * 2.1 + k))
            w.taper((c.x, -0.4, c.z), (5.4, 4.8), (4.2, 3.0), h, ("ice", "ice_d", "ice_l")[(i + k) % 3], (0, -d, 0), 0.35, (0, 0.7))
            top = c + polar(-0.7, d)
            w.box((top.x if k else c.x, h - 0.3, top.z if k else c.z), (4.6, 0.8, 3.5), "snow", (0, -d, 0), 0.28)
        if i % 4 == 1:
            c, o = polar(R_ - 4.4, d), polar(1, d)
            for dx, L, q in ((0, 9, 1.4), (2.0, 5.5, 1.0), (-2.0, 6.2, 1.0)):
                e = c + polar(1, d + 90) * dx
                w.crystal(e, e - o * L * 0.34 + Vector((0, L, 0)), q, "!sky" if dx > 0 else "ice", 6)
    # ribs of a giant arch over the way in
    for z, h, k in ((-R_ - 0.5, 17, 1.0), (-R_ + 6, 15, 0.9), (-R_ + 12.5, 12.5, 0.8)):
        for s in SIDES:
            b.path([(s * 8.6 * k, -0.4, z), (s * 11.4 * k, h * 0.42, z + 0.6), (s * 8.4 * k, h * 0.86, z + 0.9), (s * 2.6, h * 1.04, z + 0.6)], [1.15 * k, 1.3 * k, 1.05 * k, 0.4], "bone", 7)
            b.rock((s * 8.6 * k, 0.4, z), (4, 1.6, 3.6), "snow", int(h) + s)
        b.rock((0, h * 1.04, z + 0.6), (6.2, 1.9, 2.6), "bone", int(h), cut=0.2)
        b.crystal((0, h * 1.04 + 0.6, z + 0.6), (0, h * 1.04 + 3.4, z + 1.8), 0.9, "bone_d", 5, 0.2)
        b.rock((0, h * 1.04 + 0.95, z + 0.5), (4.2, 0.5, 2.0), "snow", 3)
    # its skull at the back: the back door goes through the open mouth
    z = R_ + 0.5
    for s in SIDES:
        b.taper((s * 8.4, -0.3, z), (5.2, 9), (4.4, 8), 10.4, "bone", bevel=0.6)
        for q in (-3.2, 0, 3.2):  # teeth along the opening
            b.crystal((s * 6.5, 10.6, z - 2.6 + q * 0.7), (s * 6.0, 6.4, z - 2.8 + q * 0.7), 0.85, "white", 5, 0.2)
        b.box((s * 5.4, 15.6, z - 4.5), (4.6, 4.2, 1.6), "ink", (0, 0, s * 12), 0.4)
        b.box((s * 5.2, 15.3, z - 5.2), (1.7, 1.7, 0.6), "!sky", (0, 0, 45), 0.1)
        b.path([(s * 10, 17.5, z), (s * 15.5, 19, z), (s * 18.5, 24, z - 2), (s * 17, 30, z - 5)], [2.5, 2.3, 1.6, 0], "bone_d", 7)
    b.box((0, 15.2, z), (21, 9.6, 9), "bone", bevel=1.1)
    b.taper((0, 10.2, z - 5.2), (9.5, 5), (12, 3), 4.2, "bone", bevel=0.5, shift=(0, 0.8))
    b.box((0, 18.6, z - 4.6), (18, 1.7, 1.8), "bone_d", bevel=0.4)
    for x in (-1.0, 1.0):
        b.box((x, 12.6, z - 7.0), (0.9, 1.6, 0.8), "ink", (0, 0, x * 12), 0.1)
    for x in (-3.4, -1.2, 1.2, 3.4):
        b.crystal((x, 10.6, z - 6.9), (x, 7.6, z - 7.1), 0.75, "white", 5, 0.2)
    b.rock((0, 20.4, z), (17, 1.8, 8), "snow", 8, rough=0.08, cut=0.2)
    for x, L in ((-8, 2.6), (-6, 1.8), (6.6, 2.2), (8.4, 3.0)):
        b.crystal((x, 11.0, z - 4.7), (x, 11 - L, z - 4.8), 0.42, "ice", 5, 0.1)
    sign(m, "Frozen Bowl", (-19, 0, -R_ - 3.0), 1.0)
    for x, zz, fn, k in ((-40, 4, nature.snowy_pine, 1.1), (40, 10, nature.snowy_pine, 1.2), (39.5, -10, nature.frozen_dead, 1.0), (-38, -13, nature.ice_crystal, 0.8)):
        with m["Trees"].at((x, -0.3, zz), (0, x * 4, 0), k):
            fn(m["Trees"])
    return m


PLACES = {"raider-tents": (raider_tents, 18), "log-fort": (log_fort, 19), "rock-towers": (rock_towers, 20), "troll-tents": (troll_tents, 21),
          "volcano-throne": (volcano_throne, 22), "jungle-ruin": (jungle_ruin, 23), "frozen-bowl": (frozen_bowl, 24)}
BOSS = {"volcano-throne": "old_kaboom", "jungle-ruin": "king_gloop", "frozen-bowl": "bonejaw"}

if __name__ == "__main__":
    what = sys.argv[sys.argv.index("--") + 1]
    reset()
    if what == "signs":
        ms = []
        for n in THEMES:
            m = Model(n)
            sign(m, n)
            m.ground = {"canyon": "sand", "snow": "snow", "lava": "basalt_l", "ice": "snow", "wood": "moss"}.get(THEMES[n][1])
            ms.append(m)
        sheet("17-signs", ms, spacing=10.8, size=(2400, 700), wide=4.4, label=0, turn=0, view=(0, 0.14, 1))
    else:
        fn, num = PLACES[what]
        m = fn()
        if what in BOSS:
            import bosses
            m["Boss"].add(getattr(bosses, BOSS[what])(), (0, 0.3, 4), 0)
            guy = Model("Player")
            body(guy, shirt="blue", pants="green_d")
            m["Guards"].add(guy, (2.5, 0.3, -17), 160)
        obs = m.finish()
        shoot(f"{num}-{'boss-place' if what in BOSS else 'camp'}-{what}", [v.co.copy() for o in obs for v in o.data.vertices], view=(0.3, 0.74, 1), size=(1800, 1200), floor=-2.0 if what in BOSS else -1.4)
