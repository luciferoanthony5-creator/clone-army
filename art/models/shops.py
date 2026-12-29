"""Eggs and the two shops: the most colourful things on the map."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from people import *
from clones import star
from classes import hair


def egg_r(t, w=1.5):
    """Radius of the egg at height t, 0 at the foot to 1 at the top."""
    return w * math.sin(math.pi * min(1, max(0, t)) ** 0.8) ** 0.62


def egg_band(g, t0, t1, color, H=4.2, w=1.5, segs=12, out=0.0, steps=3, zig=0.0):
    rs = []
    for k in range(steps + 1):
        t = t0 + (t1 - t0) * k / steps
        ring = []
        for i in range(segs):
            a = 2 * math.pi * (i + 0.5) / segs
            tt = t + (zig if i % 2 else -zig)
            r = egg_r(tt, w) + out
            ring.append((r * math.cos(a), tt * H, r * math.sin(a)))
        rs.append(ring if egg_r(t, w) > 0.02 else [(0, t * H, 0)])
    g.rings(rs, color)


def nest(g, a, b, r=1.7):
    g.lathe((0, 0, 0), [(r, 0), (r * 1.12, 0.3), (r * 1.0, 0.62), (r * 0.7, 0.5)], a, 10)
    for i in range(10):
        q = math.radians(36 * i)
        g.beam((r * 1.05 * math.cos(q), 0.25, r * 1.05 * math.sin(q)), (r * 1.05 * math.cos(q + 0.75), 0.5, r * 1.05 * math.sin(q + 0.75)), 0.2, b)


def egg_stripes(m):
    g = m["Egg"]
    cols = ("red", "orange_l", "yellow", "green_l", "cyan", "purple_l", "pink")
    egg_band(g, 0.0, 0.1, "red", steps=2)
    for i in range(7):
        egg_band(g, 0.1 + i * 0.125, 0.1 + (i + 1) * 0.125, cols[i], zig=0.022 if 0 < i else 0.0, out=0.0)
    egg_band(g, 0.94, 1.0, "pink", steps=2, out=0.012)
    nest(m["Nest"], "straw", "wood_l")


def egg_lava(m):
    g = m["Egg"]
    egg_band(g, 0.0, 1.0, "!lava", steps=9, out=-0.07)
    r = random.Random(3)
    rows = ((0.03, 0.2, 7), (0.23, 0.42, 7), (0.45, 0.63, 7), (0.66, 0.82, 6), (0.85, 0.97, 4))
    for k, (t0, t1, n) in enumerate(rows):  # scales of cooled rock
        for i in range(n):
            a0, a1 = 2 * math.pi * (i + 0.07 + k * 0.5) / n, 2 * math.pi * (i + 0.93 + k * 0.5) / n
            j = r.uniform(-0.012, 0.012)
            pt = lambda t, a, o: ((egg_r(t) + o) * math.cos(a), t * 4.2, (egg_r(t) + o) * math.sin(a))
            am, tm = (a0 + a1) / 2, (t0 + t1) / 2
            v = [pt(t0 + j, a0, 0.03), pt(t0 - 0.012, am, 0.09), pt(t0 + j, a1, 0.03), pt(tm, a1, 0.05), pt(t1 + j, a1, 0.03), pt(t1 + 0.012, am, 0.09), pt(t1 + j, a0, 0.03), pt(tm, a0, 0.05)]
            v += [pt(t0, a0, -0.2), pt(t0, am, -0.2), pt(t0, a1, -0.2), pt(tm, a1, -0.2), pt(t1, a1, -0.2), pt(t1, am, -0.2), pt(t1, a0, -0.2), pt(tm, a0, -0.2), pt(tm, am, 0.14)]
            g.mesh(v, [(x, (x + 1) % 8, 16) for x in range(8)] + [(x, (x + 1) % 8, 8 + (x + 1) % 8, 8 + x) for x in range(8)], ("red_d", "basalt", "red")[(i + k) % 3])
    for i in range(3):
        a = math.radians(120 * i + 30)
        g.path([(0.15 * math.cos(a), 4.05, 0.15 * math.sin(a)), (0.3 * math.cos(a), 4.6, 0.3 * math.sin(a)), (0.12 * math.cos(a), 5.1 + 0.2 * i, 0.12 * math.sin(a))], [0.16, 0.2, 0], "!lava_l", 5)
    n = m["Nest"]
    for i in range(8):
        a = math.radians(45 * i)
        n.rock((1.75 * math.cos(a), 0.32, 1.75 * math.sin(a)), (1.2, 0.95, 1.2), "basalt" if i % 2 else "basalt_l", i)
    n.cyl((0, 0.2, 0), 1.6, 0.36, "!lava_l", segs=10, bevel=0)


def egg_star(m):
    g = m["Egg"]
    for i, c in enumerate(("navy", "blue_d", "purple_d", "purple", "purple_l")):
        egg_band(g, i * 0.2, (i + 1) * 0.2, c, segs=16)
    egg_band(g, 0.36, 0.42, "gold", segs=16, out=0.07, steps=1)
    egg_band(g, 0.68, 0.73, "gold", segs=16, out=0.07, steps=1)
    for a, t, q, n in ((-90, 0.55, 0.5, 5), (-30, 0.56, 0.32, 5), (-150, 0.56, 0.32, 5), (90, 0.55, 0.5, 5), (30, 0.56, 0.32, 5), (150, 0.56, 0.32, 5), (-60, 0.2, 0.2, 4), (-120, 0.26, 0.24, 4), (-90, 0.17, 0.16, 4), (-75, 0.86, 0.17, 4), (-115, 0.84, 0.14, 4), (0, 0.24, 0.2, 4)):
        r = egg_r(t) + 0.05
        ar = math.radians(a)
        with g.at((r * math.cos(ar), t * 4.2, r * math.sin(ar)), (0, -a - 90, 0)):
            g.prism((0, 0, 0), star(q, 0.45 if n == 5 else 0.35, n), 0.16, "!sun" if n == 5 else "white", (-8 if t > 0.5 else 8, 0, 0), 0.02)
    with g.at((0, 2.2, 0), (16, 0, -12)):
        g.lathe((0, 0, 0), [(2.3, -0.05), (2.5, -0.05), (2.5, 0.05), (2.3, 0.05), (2.3, -0.05)], "!sky", 28, cap=False)
        for a in (215, 330, 100):
            q = math.radians(a)
            g.prism((2.4 * math.cos(q), 0, 2.4 * math.sin(q)), star(0.36), 0.18, "!sun", bevel=0.03)
    n = m["Nest"]
    n.lathe((0, 0, 0), [(1.8, 0), (1.9, 0.25), (1.6, 0.5), (1.1, 0.4)], "gold", 8, turn=0.5)
    for i in range(8):
        a = math.radians(45 * i)
        n.crystal((1.6 * math.cos(a), 0.3, 1.6 * math.sin(a)), (2.1 * math.cos(a), 1.1 + 0.3 * (i % 2), 2.1 * math.sin(a)), 0.22, "purple_l" if i % 2 else "cyan", 5)


def lantern(g, at, c="!sun"):
    x, y, z = at
    g.path([(x, y + 0.9, z), (x, y + 0.45, z)], 0.04, "ink", 4)
    g.box((x, y, z), (0.5, 0.6, 0.5), c, bevel=0.06)
    for q in (0.36, -0.36):
        g.box((x, y + q, z), (0.66, 0.16, 0.66), "wood_d", bevel=0.04)


def awning(g, x0, x1, y, z, cols, depth=3.2, drop=1.4):
    """Striped cloth roof with a scalloped front edge."""
    n = len(cols)
    w = (x1 - x0) / n
    for i, c in enumerate(cols):
        x = x0 + w * (i + 0.5)
        g.beam((x, y, z), (x, y - drop, z - depth), w * 0.995, c, 0.2, bevel=0.02)
        g.prism((x, y - drop, z - depth - 0.02), [(-w / 2, 0.1), (w / 2, 0.1), (w / 2, -0.5), (w * 0.25, -0.78), (-w * 0.25, -0.78), (-w / 2, -0.5)], 0.16, c, bevel=0.02)


def market_stall(m):
    g, d = m["Stall"], m["Goods"]
    # floor, posts, counter
    for i in range(8):
        g.box((-5.25 + 1.5 * i, 0.2, 0), (1.44, 0.4, 7.4), ("wood", "wood_l")[i % 2], bevel=0.06)
    for x in (-5.4, 5.4):
        for z in (-3.0, 3.0):
            g.box((x, 4.4, z), (0.62, 8.2, 0.62), "wood_d", bevel=0.09)
            g.box((x, 0.75, z), (0.95, 0.8, 0.95), "blue", bevel=0.1)
    g.box((0, 1.7, -2.4), (9.6, 2.6, 1.7), "blue", bevel=0.12)
    for i in range(5):
        g.box((-3.8 + 1.9 * i, 1.6, -3.3), (1.55, 1.9, 0.16), "cyan" if i % 2 else "white", bevel=0.05)
        g.prism((-3.8 + 1.9 * i, 1.6, -3.42), star(0.5), 0.12, "yellow", bevel=0.02)
    g.box((0, 3.15, -2.5), (10.4, 0.4, 2.3), "wood_l", bevel=0.1)
    # back wall with shelves
    g.box((0, 4.3, 3.0), (10.4, 7.6, 0.4), "blue_d", bevel=0.06)
    for y in (3.6, 5.6):
        g.box((0, y, 2.4), (9.8, 0.25, 1.3), "wood_l", bevel=0.05)
    # roof: two striped slopes and a ridge
    cols = ["red", "white"] * 4 + ["red"]
    awning(g, -6.5, 6.5, 10.1, 0.3, cols, 4.8, 2.1)
    with g.at((0, 0, 0.6), (0, 180, 0)):
        awning(g, -6.5, 6.5, 10.1, 0.3, cols, 3.9, 1.7)
    g.box((0, 10.15, 0.3), (13.4, 0.5, 0.7), "yellow", bevel=0.12)
    for x in (-6.7, 6.7):
        g.lathe((x, 10.1, 0.3), [(0, -0.55), (0.5, 0), (0, 0.55)], "cyan", 6)
    # sign: a gold coin between two swords
    g.box((0, 11.7, -0.2), (6.2, 2.6, 0.5), "wood_d", bevel=0.14)
    g.box((0, 11.7, -0.45), (5.6, 2.0, 0.2), "blue", bevel=0.05)
    g.cyl((0, 11.7, -0.65), 0.85, 0.3, "gold", (90, 0, 0), 12)
    g.prism((0, 11.7, -0.85), star(0.5), 0.14, "gold_d")
    for s in SIDES:
        with g.at((s * 1.9, 11.7, -0.62), (0, 0, s * 38), 0.55):
            with g.at((0, -1.2, 0)):
                sword(g)
        g.box((s * 2.2, 10.35, 0), (0.4, 0.8, 0.4), "wood_d", bevel=0.05)
    # goods
    for x, c in ((-4.0, "red"), (-3.1, "green_l"), (-2.2, "purple_l")):
        d.lathe((x, 3.35, -2.6), [(0.34, 0), (0.42, 0.3), (0.3, 0.62), (0.14, 0.72), (0.14, 0.95)], "!" + {"red": "crimson", "green_l": "leaf", "purple_l": "violet"}[c], 8)
        d.cyl((x, 4.38, -2.6), 0.18, 0.2, "wood_l", segs=6)
    d.box((0.1, 3.75, -2.5), (1.9, 0.85, 1.2), "wood", bevel=0.08)
    d.lathe((0.1, 4.18, -2.5), [(0.85, 0), (0.6, 0.3), (0, 0.42)], "gold", 8)
    for i in range(6):
        d.cyl((-0.4 + 0.2 * i, 4.4 + 0.06 * (i % 3), -2.85 + 0.14 * (i % 2)), 0.2, 0.08, "gold", (20 * i, 0, 30), 8, bevel=0)
    for i, x in enumerate((2.2, 3.1, 4.0)):
        d.rock((x, 3.8, -2.6), (0.75, 0.8, 0.75), ("cyan", "orange_l", "pink")[i], i, cut=0.3)
    with d.at((-3.2, 3.75, 2.3), (0, 0, 0), 0.62):
        with d.at((0, 1.7, 0)):
            d.prism((0, 0, 0), heater(1.2, 1.4), 0.3, "gold", bevel=0.07)
            d.prism((0, 0, -0.15), grow(heater(1.2, 1.4), 0.84), 0.16, "red", bevel=0.03)
    with d.at((0, 5.9, 2.4), (0, 0, 90), 0.8):
        sword(d)
    for x, c in ((2.4, "green"), (3.4, "orange"), (-1.0, "purple")):
        d.box((x, 4.3, 2.3), (0.75, 1.1, 0.6), c, bevel=0.08)
        d.box((x, 4.3, 1.98), (0.4, 0.4, 0.06), "yellow", (0, 0, 45), 0.02)
    lantern(d, (-4.6, 5.9, -3.4))
    lantern(d, (4.6, 5.9, -3.4))
    for x, z, k in ((6.9, -2.2, 1.7), (7.0, -0.2, 1.3), (-6.9, -1.8, 1.6)):
        d.box((x, k / 2, z), (k, k, k), "wood_l", (0, 14, 0), 0.08)
        for q in (-0.42, 0.42):
            d.box((x, k / 2 + q * k, z), (k * 1.06, k * 0.14, k * 1.06), "red" if k > 1.4 else "yellow", (0, 14, 0), 0.03)
    # shopkeeper
    c = Model("keeper")
    body(c, "skin", "green", "blue_d", "white")
    f = Face(c["Head"])
    f.eyes(); f.grin()
    c["Head"].tube([(5.0, 0.68, 0.68, 0, 0.5), (5.2, 0.68, 0.68, 0, 0.5), (5.36, 0.45, 0.45, 0, 0.5)], "red")
    c["Head"].box((0, 5.02, -0.8), (0.9, 0.12, 0.6), "red", (10, 0, 0), 0.04)
    m["Keeper"].add(c, (1.2, 0.4, 0.2))


def egg_house(m):
    g, d = m["House"], m["Trim"]
    # an egg-shaped cottage: cream shell with bright spots, cracked open at the top like a lid
    H, w = 13.0, 5.6
    g.cyl((0, 0.35, 0), 6.9, 0.7, "purple", segs=12)
    g.cyl((0, 0.8, 0), 6.3, 0.3, "pink", segs=12)
    with g.at((0, 0.6, 0)):
        rs = []
        cols = 16
        for t in (0.02, 0.12, 0.25, 0.4, 0.55, 0.66):
            rs.append([(egg_r(t, w) * math.cos(2 * math.pi * (i + 0.5) / cols), (t + (0.045 * (1 if i % 2 else -1) if t == 0.66 else 0)) * H, egg_r(t, w) * math.sin(2 * math.pi * (i + 0.5) / cols)) for i in range(cols)])
        g.rings(rs, "cream")
        with g.at((0, 0.75, 0.2), (-5, 0, 6)):  # the lid is the roof
            top = []
            for t in (0.64, 0.74, 0.84, 0.92, 1.0):
                top.append([(0, H, 0)] if t == 1 else [((egg_r(t, w) + 0.35) * math.cos(2 * math.pi * (i + 0.5) / cols), (t + (0.045 * (1 if i % 2 else -1) if t == 0.64 else 0)) * H, (egg_r(t, w) + 0.35) * math.sin(2 * math.pi * (i + 0.5) / cols)) for i in range(cols)])
            g.rings(top, "pink")
            for a, t, q, c in ((-90, 0.78, 0.8, "white"), (-45, 0.74, 0.6, "yellow"), (-135, 0.75, 0.65, "cyan"), (0, 0.78, 0.7, "white"), (180, 0.78, 0.7, "yellow"), (-70, 0.92, 0.5, "cyan"), (90, 0.8, 0.8, "white")):
                r = egg_r(t, w) + 0.42
                ar = math.radians(a)
                g.cyl((r * math.cos(ar), t * H, r * math.sin(ar)), q, 0.3, c, (0, -a, -90 + 62 * (t - 0.5) * 2), 8, bevel=0.06)
        g.cyl((0, 0.68 * H, 0), egg_r(0.68, w) - 0.4, 0.4, "!sun", segs=16, bevel=0)
        for a, t, q, c in ((-30, 0.42, 0.75, "cyan"), (-150, 0.42, 0.75, "green_l"), (10, 0.25, 0.6, "orange_l"), (170, 0.25, 0.6, "pink"), (60, 0.4, 0.8, "yellow"), (120, 0.4, 0.8, "cyan"), (-14, 0.56, 0.5, "pink"), (-166, 0.56, 0.5, "orange_l")):
            r = egg_r(t, w) + 0.04
            ar = math.radians(a)
            g.cyl((r * math.cos(ar), t * H, r * math.sin(ar)), q, 0.25, c, (0, -a, -90), 8, bevel=0.06)
    # door and round-topped frame
    arch = mirror([(0, 4.9), (0.9, 4.6), (1.5, 3.9), (1.7, 3.0), (1.7, 0)])
    d.prism((0, 0.95, -5.35), [(x * 1.28, y * 1.09) for x, y in arch], 1.1, "purple", bevel=0.12)
    d.prism((0, 0.95, -5.75), arch, 0.5, "orange_l", bevel=0.06)
    for x in (-0.85, 0, 0.85):
        d.box((x, 3.0, -6.03), (0.1, 3.6, 0.08), "gold_d", bevel=0)
    d.lathe((1.1, 3.2, -6.15), [(0, -0.2), (0.2, 0), (0, 0.2)], "gold", 8)
    for i in range(3):
        d.box((0, 0.6 - 0.25 * i + 0.1, -6.6 - 0.9 * i), (4.4 - 0.2 * i, 0.5, 1.2), ("cyan", "white", "cyan")[i], bevel=0.08)
    # flat window boxes, each with an egg in the light
    for s in SIDES:
        with d.at((s * 3.75, 5.0, -4.0), (0, -s * 43, 0)):
            d.box((0, 0, 0), (2.2, 2.4, 0.6), "purple", bevel=0.12)
            d.box((0, 0, -0.26), (1.7, 1.9, 0.2), "!sun", bevel=0.03)
            for i, c in enumerate(("red", "white", "red", "white")):
                d.box((-0.9 + 0.6 * i, 1.45, -0.6), (0.6, 0.2, 1.1), c, (-28, 0, 0), 0.03)
            d.box((0, -1.35, -0.5), (2.5, 0.35, 0.9), "wood_l", bevel=0.07)
            with d.at((0, -1.2, -0.55), scale=0.4):
                for j, c in enumerate(("cyan", "yellow", "pink") if s > 0 else ("green_l", "orange_l", "red")):
                    egg_band(d, j / 3, (j + 1) / 3, c)
    # sign with a spotted egg, hung over the door
    d.box((0, 7.35, -5.8), (4.4, 1.9, 0.45), "wood_d", (-4, 0, 0), 0.12)
    d.box((0, 7.35, -6.04), (3.9, 1.45, 0.14), "yellow", (-4, 0, 0), 0.04)
    for x, cs in ((-1.15, ("cyan", "white", "cyan")), (0, ("pink", "white", "pink")), (1.15, ("green_l", "white", "green_l"))):
        with d.at((x, 6.75, -6.25), scale=(0.27, 0.27, 0.12)):
            for j, c in enumerate(cs):
                egg_band(d, j / 3, (j + 1) / 3, c)
    # giant eggs in nests on both sides
    for s, fn in ((1, egg_stripes), (-1, egg_star)):
        q = Model("q")
        fn(q)
        d.add(q, (s * 6.6, 0, -5.0), 0, 0.72)
    for i in range(9):  # bunting from lid to posts
        t = i / 8
        for s in SIDES:
            x, y = s * (2.6 + 4.4 * t), 9.2 - 3.4 * t - 1.6 * math.sin(math.pi * t) * 0.5
            d.prism((x, y, -5.6 + t * -0.6), [(-0.28, 0), (0.28, 0), (0, -0.62)], 0.07, ("red", "yellow", "cyan", "green_l", "pink")[i % 5])
    for s in SIDES:
        d.path([(s * 7.0, 0, -6.2), (s * 7.0, 6.0, -6.2)], 0.16, "white", 6)
        d.lathe((s * 7.0, 6.2, -6.2), [(0, -0.35), (0.35, 0), (0, 0.35)], "gold", 6)


if __name__ == "__main__":
    what = sys.argv[sys.argv.index("--") + 1]
    reset()
    if what == "eggs":
        ms = []
        for t, fn in (("Stripes", egg_stripes), ("Lava Hatcher", egg_lava), ("Star (rare)", egg_star)):
            m = Model(t)
            fn(m)
            m.ground = {"Lava Hatcher": "basalt_l", "Star (rare)": "purple_d"}.get(t)
            ms.append(m)
        sheet("14-eggs", ms, spacing=6.2, size=(1700, 1000), wide=2.4, label=0.5, turn=0)
    else:
        guy = Model("Player")
        body(guy, shirt="blue", pants="green_d")
        f = Face(guy["Head"])
        f.eyes(); f.smile()
        hair(guy["Head"])
        extra = guy.finish((-3.4 if what == "stall" else -2.6, 0.16, -7.6), 150)
        m = Model("Market Stall" if what == "stall" else "Egg House")
        (market_stall if what == "stall" else egg_house)(m)
        wide = 9.4 if what == "stall" else 9.4
        sheet("15-shop-market-stall" if what == "stall" else "16-shop-egg-house", [m], spacing=19, size=(1500, 1200), wide=wide + 2.4, label=0.6, turn=-18, extra=extra, view=(0.05, 0.22, 1))
