"""The free boat and the dock it lies at, in the sizes the game uses (Config.Boat, Config.Dock).
Boat: the middle of the deck block is 0, its top 0.5, the water -2.1; the bow points to -Z.
Dock: the walkway is 0, the water -4.3; the tip points to -Z.
Run: blender --background --factory-startup --python art/models/boats.py -- boat | dock | both | helm"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from people import *
from clones import star

WIDE, LONG, STEM = 8.2, 19.0, 27.5
ZS = [19, 13, 6, -1, -8, -14, -17, -19.5, -22, -24, -25.6, -26.7, -27.5]


def half(z, q):
    """Half the width of the hull at z; q is 0 at the keel and 1 at the rail."""
    end = STEM - (1 - q) * 5
    bow = max(0.0, (-z - 15) / (end - 15))
    return max(0.12, WIDE * (0.5 + 0.5 * q ** 0.55) * max(0.0, 1 - bow ** 2.1) ** 0.62)


def sheer(z):
    """How much the rail rises towards bow and stern."""
    return 2.3 * max(0.0, (-z - 12) / 15) ** 2 + 0.7 * max(0.0, (z - 8) / 11) ** 2


def strake(g, s, y0, y1, color, thick=0.34, out=0.0):
    """One plank of the hull, from stern to stem."""
    q = lambda y: (y + 4.6) / 7.2
    rs = []
    for z in ZS:
        r = []
        for y, o in ((y0, out), (y1, out), (y1, out - thick), (y0, out - thick)):
            k = max(0.02, min(1, q(y)))
            zz = max(z, -(STEM - (1 - k) * 5))
            r.append((s * max(0.05, half(zz, k) + o), y + sheer(z) * k, zz))
        rs.append(r)
    g.rings(rs, color, bevel=0.0)


def rope(g, a, b, sag=0.0, r=0.12, color="tan", n=8):
    a, b = Vector(a), Vector(b)
    g.path([tuple(a.lerp(b, i / n) - Vector((0, sag * 4 * (i / n) * (1 - i / n), 0))) for i in range(n + 1)], [r] * (n + 1), color, 6)


def lantern(g, x, y, z, k=1.0):
    g.box((x, y - 0.55 * k, z), (0.9 * k, 0.2 * k, 0.9 * k), "brown_d", bevel=0.03)
    g.box((x, y, z), (0.66 * k, 0.9 * k, 0.66 * k), "sun", bevel=0.05)
    g.taper((x, y + 0.45 * k, z), (1.0 * k, 1.0 * k), (0.3 * k, 0.3 * k), 0.4 * k, "brown_d", bevel=0.03)


def shield(g, s, y, z, color):
    with g.at((s * (WIDE + 0.12), y, z), (0, 0, -s * 90)):
        g.lathe((0, 0, 0), [(0, 0), (1.35, 0), (1.35, 0.14), (1.1, 0.2), (0, 0.24)], "gold", 14)
        g.lathe((0, 0, 0), [(1.1, 0.18), (1.08, 0.27), (0, 0.38)], color, 14)
        g.lathe((0, 0, 0), [(0.42, 0.3), (0.36, 0.52), (0, 0.6)], "gold", 8)


def boat(m):
    h = m["Hull"]
    for s in SIDES:
        for y0, y1, c in ((-4.6, -3.5, "red_d"), (-3.55, -2.3, "red"), (-2.35, -1.75, "white"), (-1.8, -0.75, "wood_d"), (-0.8, 0.25, "wood"), (0.2, 1.3, "wood_l"), (1.25, 2.6, "red")):
            strake(h, s, y0, y1, c, out=0.05 * (y0 + 4.6) / 7)
        cap = [(s * max(0.0, half(z, 1) - 0.12), 2.72 + sheer(z), z) for z in ZS]
        h.path(cap, [0.42] * len(cap), "white", 6)
        line = [(s * (half(max(z, -26.7), 0.8) + 0.1), 1.28 + sheer(z) * 0.82, max(z, -26.7)) for z in ZS]
        h.path(line, [0.15] * len(line), "gold", 6)
        for i, z in enumerate((14.4, 8.8, 3.2, -2.4, -8.0, -13.4)):
            shield(h, s, 1.9 + sheer(z) * 0.8, z, ("blue", "yellow", "cyan")[i % 3])
        for z in (16, 10, 4, -2, -8, -14):  # ribs inside
            h.box((s * 7.55, 1.5, z), (0.5, 2.2, 0.6), "wood_d", bevel=0.06)
    # stern
    for y0, y1, c in ((-4.4, -2.3, "red_d"), (-2.35, -1.75, "white"), (-1.8, 0.25, "wood"), (0.2, 3.3, "red")):
        w0, w1 = half(19, (y0 + 4.6) / 7.2 + 0.02), half(19, min(1, (y1 + 4.6) / 7.2))
        h.taper((0, y0, 18.95), (w0 * 2, 0.5), (w1 * 2, 0.5), y1 - y0, c, bevel=0.04)
    h.box((0, 3.45, 18.95), (16.6, 0.6, 0.95), "white", bevel=0.1)
    with h.at((0, 1.75, 19.3), (0, 180, 0)):
        h.prism((0, 0, 0), star(1.05), 0.35, "gold")
    h.box((0, -1.9, 19.9), (0.5, 5.4, 1.7), "wood_d", bevel=0.08)  # rudder
    h.box((0, -4.9, -1.5), (0.8, 0.9, 40), "brown_d", bevel=0.1)
    # stem, with a gilded star in front
    h.path([(0, -4.9, -21.2), (0, -2, -24.4), (0, 1.5, -26.8), (0, 5.2, -28.2), (0, 7.4, -28.2), (0, 8.5, -27.2)], [0.55, 0.6, 0.62, 0.6, 0.5, 0.4], "brown_d", 8)
    with h.at((0, 6.6, -28.85), (0, 0, 0)):
        h.prism((0, 0, 0), star(1.35), 0.35, "gold")
    # deck
    d = m["Deck"]
    n = 8
    for i in range(n):
        x = -6.8 + 13.6 * (i + 0.5) / n
        # the outer boards end where the hull turns in
        bow = next(z for z in (-18.8 + 0.2 * k for k in range(100)) if half(z, 0.62) - 0.2 >= abs(x) + 6.8 / n)
        d.box((x, 0.2, (18.8 + bow) / 2), (13.6 / n - 0.07, 0.6, 18.8 - bow), ("wood_l", "wood")[i % 2], bevel=0.04)
    front = [(half(z, 0.72) - 0.25, z) for z in ZS if z <= -17 and z > -26]
    edge = [(x, z) for x, z in front] + [(-x, z) for x, z in reversed(front)]
    d.mesh([(x, y, z) for y in (0.1, 0.95) for x, z in edge], [tuple(range(len(edge))), tuple(range(len(edge), 2 * len(edge)))] + [(i, (i + 1) % len(edge), len(edge) + (i + 1) % len(edge), len(edge) + i) for i in range(len(edge))], "wood", bevel=0.05)
    # mast and sail
    t = m["Mast"]
    t.cyl((0, 11.6, -17), 0.62, 23.5, "brown", segs=10, r2=0.42)
    t.lathe((0, 0.5, -17), [(1.15, 0), (1.15, 0.7), (0.75, 1.0)], "brown_d", 10)
    for y in (3.2, 9.4, 22.6):
        t.lathe((0, y, -17), [(0.74, 0), (0.78, 0.2), (0.74, 0.4)], "gold", 10)
    t.lathe((0, 23.3, -17), [(0.6, 0), (0.75, 0.4), (0.0, 1.1)], "gold", 8)
    for y, w in ((21.6, 6.4), (10.6, 7.2)):
        t.path([(-w, y, -17.6), (0, y + 0.12, -17.6), (w, y, -17.6)], [0.24, 0.36, 0.24], "brown", 8)
        for s in SIDES:
            t.lathe((s * w, y, -17.6), [(0, -0.4), (0.4, 0), (0, 0.4)], "gold", 6)
    cloth, cols, rows = m["Sail"], 7, 8
    spot = lambda u, v: Vector(((5.9 + 0.9 * (1 - v)) * u * (1 - 0.07 * math.sin(math.pi * v)), 10.7 + 10.8 * v, -17.75 - 2.9 * math.sin(math.pi * v) ** 0.8 * (1 - 0.45 * u * u)))
    for c in range(cols):
        rs = []
        for r in range(rows + 1):
            v = r / rows
            a, b = spot(-1 + 2 * c / cols, v), spot(-1 + 2 * (c + 1) / cols, v)
            z = Vector((0, 0, 0.16))
            rs.append([tuple(a), tuple(b), tuple(b + z), tuple(a + z)])
        cloth.rings(rs, "red" if c % 2 == 0 else "white")
    for turn, z in ((0, -0.12), (180, 0.3)):
        with cloth.at(tuple(spot(0, 0.52) + Vector((0, 0, z))), (0, turn, 0)):
            cloth.lathe((0, 0, 0), [(0, -0.12), (2.5, -0.12), (2.5, 0.12), (0, 0.12)], "blue", 16, (90, 0, 0))
            cloth.prism((0, 0, -0.2), star(1.95), 0.35, "gold")
    f = m["Flag"]
    f.mesh([(x, y + dy, z) for x in (-0.09, 0.09) for z, y, dy in ((-16.8, 26.4, 0), (-15.0, 26.7, 0), (-12.6, 26.0, 0), (-13.6, 25.4, 0), (-12.6, 24.7, 0), (-15.0, 25.0, 0), (-16.8, 24.7, 0))],
           [tuple(range(7)), tuple(range(7, 14))] + [(i, (i + 1) % 7, 7 + (i + 1) % 7, 7 + i) for i in range(7)], "gold")
    t.cyl((0, 25.2, -17), 0.13, 3.0, "brown_d", segs=6, bevel=0)
    for s in SIDES:
        rope(t, (0, 21.9, -17), (s * 8.0, 3.0, -12.5), 0.2)
        rope(t, (s * 7.1, 10.6, -17.5), (s * 8.0, 3.0, -14.5), 0.1)
    # helm: wheel at z 8.6, seat at 12.5
    w = m["Wheel"]
    w.taper((0, 0.5, 9.2), (1.5, 1.3), (0.8, 0.8), 2.9, "wood_d", bevel=0.08)
    w.cyl((0, 3.4, 8.9), 0.24, 1.2, "gold_d", (90, 0, 0), 8)
    with w.at((0, 3.4, 8.45), (90, 0, 0)):
        w.lathe((0, 0, 0), [(1.2, -0.17), (1.55, -0.17), (1.55, 0.17), (1.2, 0.17), (1.2, -0.17)], "gold", 16, cap=False)
        w.lathe((0, 0, 0), [(0, -0.24), (0.42, -0.24), (0.42, 0.24), (0, 0.24)], "red", 8)
    for i in range(8):
        a = math.pi * i / 4
        w.beam((0.3 * math.cos(a), 3.4 + 0.3 * math.sin(a), 8.45), (2.05 * math.cos(a), 3.4 + 2.05 * math.sin(a), 8.45), 0.2, "wood_d")
    b = m["Bench"]
    b.box((0, 1.35, 12.5), (3.2, 0.5, 2.6), "wood", bevel=0.08)
    b.box((0, 1.68, 12.5), (2.8, 0.3, 2.2), "blue", bevel=0.1)
    b.box((0, 2.9, 13.85), (3.4, 2.6, 0.4), "wood", (-6, 0, 0), 0.08)
    b.box((0, 3.0, 13.6), (2.6, 1.7, 0.25), "blue", (-6, 0, 0), 0.08)
    for s in SIDES:
        b.box((s * 1.3, 0.8, 12.5), (0.4, 0.8, 2.2), "wood_d", bevel=0.05)
        b.cyl((s * 7.4, 4.6, 18.4), 0.17, 3.6, "brown_d", segs=8, bevel=0)
        lantern(b, s * 7.4, 6.9, 18.4, 1.35)
    # things in front of the mast, out of the crew's way
    c = m["Cargo"]
    c.lathe((3.4, 0.95, -20.2), [(0.8, 0), (1.02, 0.9), (0.8, 1.8), (0.65, 1.7)], "wood", 12)
    for y in (0.35, 1.35):
        c.lathe((3.4, 0.95 + y, -20.2), [(0.93, 0), (0.97, 0.1), (0.93, 0.2)], "iron", 12)
    c.box((-3.4, 1.75, -20.3), (1.8, 1.6, 1.8), "wood_l", (0, 14, 0), 0.08)
    c.box((-3.4, 2.5, -20.3), (1.95, 0.25, 1.95), "red", (0, 14, 0), 0.05)
    for i in range(3):
        c.lathe((0, 1.0 + i * 0.26, -22.2), [(0.65, 0), (0.95, 0.0), (0.95, 0.26), (0.65, 0.26), (0.65, 0)], "tan", 12, cap=False)


def dock(m, long=46.0, wide=16.0):
    d, z0 = m["Dock"], long / 2
    n = 20
    for i in range(n):
        z = z0 - long * (i + 0.5) / n
        jut = (0.0, 0.25, 0.1, 0.35)[i % 4]
        d.box((0.12 * (i % 3 - 1), -0.3, z), (2 * wide + 0.6 + jut, 0.6, long / n - 0.1), ("wood_l", "wood", "wood_l", "wood")[i % 4], bevel=0.05)
    for x in (-13, -4.5, 4.5, 13):
        d.box((x, -1.05, 0), (1.0, 0.95, long - 0.6), "wood_d", bevel=0.06)
    posts = [z0 - 1.4, z0 - 15.8, -z0 + 15.8, -z0 + 1.4]
    p = m["Posts"]
    for s in SIDES:
        for i, z in enumerate(posts):
            end = i in (0, 3)
            top = 4.6 if end else 3.4
            p.cyl((s * 16.6, (top - 8.5) / 2, z), 0.85 if end else 0.7, top + 8.5, "brown", segs=8, bevel=0.08)
            p.lathe((s * 16.6, top - 0.05, z), [(1.02, 0), (1.02, 0.35), (0.5, 0.8), (0, 0.9)], "red" if end else "white", 8)
            for k in range(3):
                p.lathe((s * 16.6, 1.9 + k * 0.26, z), [(0.9, 0), (1.0, 0.13), (0.9, 0.26)], "tan", 10)
            if end:
                p.beam((s * 16.6, 4.0, z), (s * 14.6, 4.0, z), 0.34, "brown_d")
                lantern(p, s * 14.7, 2.9, z, 1.3)
        for a, b in zip(posts, posts[1:]):
            rope(p, (s * 16.6, 2.9, a), (s * 16.6, 2.9, b), 0.7, 0.2)
            rope(p, (s * 16.6, 1.6, a), (s * 16.6, 1.6, b), 0.5, 0.15)
        for x in (5.2, 10.4):  # to tie a boat to
            p.cyl((s * x, 0.55, -z0 + 1.1), 0.5, 1.2, "iron", segs=8)
            p.lathe((s * x, 1.1, -z0 + 1.1), [(0.75, 0), (0.75, 0.3), (0.4, 0.5)], "red", 8)
        for z in (-z0 - 0.35,):  # soft bumpers for the boat
            for x in (3, 8.5):
                p.cyl((s * x, -1.5, z), 0.55, 2.2, "white", segs=10)
                rope(p, (s * x, -0.5, z), (s * x, 0.2, z), 0, 0.12)
                p.beam((s * x, 0.12, z - 0.05), (s * x, 0.12, z + 1.2), 0.3, "tan")
                p.lathe((s * x, -1.8, z), [(0.58, 0), (0.6, 0.3), (0.58, 0.6)], "red", 10)
    # the bell that calls a boat: post at x -11, 7 behind the tip; the bell hangs at x -7.8
    b, z = m["Bell"], -z0 + 7
    b.box((-11, 0.35, z), (2.6, 0.7, 2.6), "stone", bevel=0.12)
    b.box((-11, 4.4, z), (1.1, 8.2, 1.1), "wood_d", bevel=0.1)
    b.box((-9.2, 8.2, z), (5.6, 0.9, 0.9), "wood_d", bevel=0.1)
    b.beam((-10.8, 5.6, z), (-8.9, 7.9, z), 0.5, "wood_d")
    for s in SIDES:
        b.box((-9.2, 9.2, z + s * 0.75), (6.4, 0.3, 2.0), "red" if s > 0 else "red", (s * 32, 0, 0), 0.05)
    b.box((-9.2, 9.75, z), (6.6, 0.35, 0.4), "gold", bevel=0.06)
    b.cyl((-7.8, 7.45, z), 0.16, 0.9, "iron", segs=6, bevel=0)
    b.lathe((-7.8, 5.0, z), [(1.35, 0), (1.3, 0.25), (0.95, 0.6), (0.82, 1.5), (0.55, 2.05), (0.0, 2.2)], "gold", 14)
    b.lathe((-7.8, 5.0, z), [(1.38, 0.0), (1.42, 0.16), (1.36, 0.32)], "gold_d", 14)
    b.lathe((-7.8, 4.55, z), [(0, 0), (0.34, 0.3), (0, 0.7)], "iron", 8)
    rope(b, (-7.8, 4.7, z), (-7.8, 2.6, z), 0, 0.1)
    # a little sign with a boat on it
    b.box((-11, 6.0, z - 0.75), (3.6, 2.9, 0.3), "blue", bevel=0.08)
    b.box((-11, 6.0, z - 0.65), (4.0, 3.3, 0.3), "brown_d", bevel=0.08)
    b.prism((-11, 6.0, z - 0.95), [(-1.3, -0.35), (1.3, -0.35), (0.85, -1.0), (-0.85, -1.0)], 0.16, "gold")
    b.prism((-11, 6.0, z - 0.95), [(-0.1, -0.2), (-0.1, 1.15), (-1.05, -0.2)], 0.16, "white")
    b.prism((-11, 6.0, z - 0.95), [(0.1, -0.2), (0.1, 1.15), (0.8, -0.2)], 0.16, "red")
    c = m["Cargo"]
    for x, z, k in ((12.2, 6.5, 1.0), (12.5, 3.9, 0.85)):
        c.lathe((x, 0, z), [(0.95 * k, 0), (1.25 * k, 1.1 * k), (0.95 * k, 2.2 * k), (0.8 * k, 2.1 * k)], "wood", 12)
        for y in (0.4, 1.6):
            c.lathe((x, y * k, z), [(1.12 * k, 0), (1.17 * k, 0.12), (1.12 * k, 0.24)], "iron", 12)
    c.box((12.2, 1.1, 10), (2.3, 2.2, 2.3), "wood_l", (0, 10, 0), 0.1)
    c.box((12.2, 2.2, 10), (2.45, 0.3, 2.45), "cyan", (0, 10, 0), 0.06)


if __name__ == "__main__":
    what = sys.argv[sys.argv.index("--") + 1]
    reset()
    fit, WATER = [], 0.0
    def put(m, at, turn):
        for o in m.finish(at, turn):
            fit.extend(o.matrix_world @ v.co for v in o.data.vertices if (o.matrix_world @ v.co).z > -0.3)
    import modern
    def person(maker, at, turn):
        a = getattr(modern, maker)()
        a.at, a.turn = (at[0], 0, at[2]), turn
        a.set(a.ready, a.fists)
        a.arm.matrix_world = C @ Matrix.Translation((0, at[1], 0)) @ C.inverted() @ a.arm.matrix_world
    turn = -52
    world = mat4((0, 0, 0), (0, turn, 0))
    spot = lambda x, y, z: tuple(world @ Vector((x, y, z)))
    if what in ("boat", "both", "helm"):
        b = Model("Boat")
        boat(b)
        put(b, spot(0, 2.1, 0), turn)
        for maker, x, z in (("knight", -3.6, -4), ("starlight", 3.6, 0), ("statue", -3.4, 4.5)):
            person(maker, spot(x, 2.6, z), turn - 20)
    if what in ("dock", "both"):
        d = Model("Dock")
        dock(d)
        shift = 0 if what == "dock" else 19 + 5 + 23
        put(d, spot(0, 4.3, shift), turn)
        person("forest_hood", spot(-5.6, 4.3, shift - 14), turn - 20)
    if what == "helm":  # as the player at the wheel sees it: the camera of client/Boat.luau
        spot = lambda x, y, z: Vector((world @ Vector((x, y + 2.1, z))))
        fit = [C @ spot(x, y, z) for x in (-9, 9) for y in (0, 25) for z in (-20, 19)]
        d = spot(0, 22, 40) - spot(0, 6, 0)
        shoot("50-boat-from-the-helm", fit, view=(d.x, d.y, -d.z), size=(1600, 900), lens=32, floor=0.0, floor_color=(0.05, 0.36, 0.62))
        sys.exit()
    shoot({"boat": "47-boat", "dock": "48-dock", "both": "49-boat-at-the-dock"}[what], fit, view=(0.0, 0.42, 1), size=(2000, 1300), lens=60, floor=0.0, floor_color=(0.05, 0.36, 0.62))
