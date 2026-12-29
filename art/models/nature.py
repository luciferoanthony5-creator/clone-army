"""Trees and plants. Each function builds onto a mesh with its foot at the origin."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
from kit import *


def tier(g, y, r, h, color, n=7, turn=0.0, droop=0.28, x=0, z=0):
    """One skirt of a fir: a cone whose lower edge zigzags."""
    ring = []
    for i in range(2 * n):
        a = math.pi * (i + turn) / n
        q = r if i % 2 == 0 else r * 0.8
        ring.append((x + q * math.cos(a), y - (droop if i % 2 == 0 else 0) * r * 0.5, z + q * math.sin(a)))
    inner = [(x + (p[0] - x) * 0.45, y + 0.12 * h, z + (p[2] - z) * 0.45) for p in ring]
    top = [(x + (p[0] - x) * 0.12, y + h, z + (p[2] - z) * 0.12) for p in ring]
    g.rings([inner, ring, top], color)


def flare(g, h, r, color, n=6, roots=True):
    g.lathe((0, 0, 0), [(r * 1.5, 0), (r * 1.1, h * 0.1), (r, h * 0.4), (r * 0.7, h)], color, n)
    if roots:
        for i in range(4):
            a = math.radians(i * 90 + 25)
            g.path([(r * 0.6 * math.cos(a), h * 0.14, r * 0.6 * math.sin(a)), (r * 1.5 * math.cos(a), 0.22, r * 1.5 * math.sin(a)), (r * 2.2 * math.cos(a), -0.05, r * 2.2 * math.sin(a))], [r * 0.5, r * 0.38, r * 0.12], color, 5)


def snowy_pine(g):
    flare(g, 4, 0.75, "wood_d")
    for i, (y, r, h) in enumerate(((2.6, 4.2, 4.4), (5.2, 3.5, 4.0), (7.7, 2.7, 3.6), (10.0, 1.9, 3.4))):
        tier(g, y, r, h, "green_d", 7, i * 0.6)
        tier(g, y + h * 0.3, r * 0.76, h * 0.74, "snow", 7, i * 0.6, 0.55)
    g.lathe((0, 0, 0), [(2.4, 0), (2.0, 0.35), (1.0, 0.55)], "snow", 9)


def tall_fir(g):
    flare(g, 5.5, 0.7, "brown")
    for i in range(7):
        r = 3.3 - i * 0.42
        tier(g, 3.6 + i * 2.0, r, 3.3, ("green_d", "green")[i % 2], 6, i * 0.5)


def branch(g, a, b, r, color, twigs=2, seed=1, snow=None):
    rr = random.Random(seed)
    a, b = Vector(a), Vector(b)
    mid = (a + b) / 2 + Vector((rr.uniform(-0.3, 0.3), 0.35, rr.uniform(-0.3, 0.3)))
    g.path([a, mid, b], [r, r * 0.72, r * 0.12], color, 5)
    for i in range(twigs):
        p = mid.lerp(b, 0.15 + 0.4 * i)
        d = (b - a).normalized()
        side = Vector((-d.z, 0.7, d.x)) * (1 if i % 2 else -1)
        side.y = 0.8
        g.path([p, p + side * (b - a).length * 0.2 + d * 0.3, p + side * (b - a).length * 0.32 + d * 0.8], [r * 0.45, r * 0.3, 0], color, 4)
    if snow:
        g.path([a.lerp(mid, 0.3) + Vector((0, r * 0.85, 0)), mid + Vector((0, r * 0.7, 0)), mid.lerp(b, 0.6) + Vector((0, r * 0.4, 0))], [r * 0.4, r * 0.55, r * 0.1], snow, 5)


def frozen_dead(g):
    c = "stone_d"
    g.path([(0, -0.1, 0), (0.1, 2.2, 0), (-0.25, 5.0, 0.1), (0.3, 7.6, 0), (0.1, 9.8, -0.2)], [1.15, 0.78, 0.64, 0.42, 0.05], c, 6)
    for i in range(4):
        a = math.radians(i * 90 + 30)
        g.path([(0.4 * math.cos(a), 0.7, 0.4 * math.sin(a)), (1.4 * math.cos(a), 0.25, 1.4 * math.sin(a)), (2.0 * math.cos(a), -0.05, 2.0 * math.sin(a))], [0.45, 0.32, 0.08], c, 5)
    for i, (a, b) in enumerate((((0, 3.6, 0), (3.2, 5.8, -0.5)), ((-0.2, 4.8, 0), (-3.4, 7.0, 0.3)), ((0.1, 6.2, 0), (2.4, 8.6, 0.8)), ((0, 6.8, 0), (-1.9, 9.0, -0.9)))):
        branch(g, a, b, 0.4 - 0.04 * i, c, 2, i, "snow")
        for k in (0.45, 0.62, 0.78):  # icicles
            p = Vector(a).lerp(Vector(b), k)
            g.crystal(p + Vector((0, 0.1, 0)), p - Vector((0, 1.0 + 0.5 * (i % 2) - k * 0.5, 0)), 0.16, "ice", 5, 0.1)
    for x, z, L, l in ((0.9, -0.9, 2.0, 0.5), (1.4, -0.4, 1.3, 0.8), (-0.9, -0.8, 1.5, -0.5)):
        g.crystal((x, 0, z), (x + l, L, z * 1.3), 0.42, "ice", 6)
    g.lathe((0, 0, 0), [(2.3, 0), (1.9, 0.3), (0.9, 0.5)], "snow", 9)


def ice_crystal(g, tall=1.0):
    for x, z, lx, lz, L, r, c in ((0, 0, 0.3, 0, 8.6, 1.25, "ice"), (1.3, -0.5, 2.0, -0.9, 5.6, 0.95, "ice_l"), (-1.3, -0.3, -2.3, -0.8, 6.2, 0.95, "ice_d"), (0.4, 1.1, 0.9, 2.2, 4.8, 0.85, "ice_d"),
                                  (-0.4, -1.4, -0.6, -2.3, 3.4, 0.7, "!sky"), (2.0, 0.6, 3.6, 1.1, 3.0, 0.6, "ice"), (-2.0, 0.7, -3.4, 1.2, 2.8, 0.55, "ice_l"), (1.0, -1.7, 1.7, -2.9, 2.0, 0.45, "ice")):
        g.crystal((x, -0.2, z), (x + lx, L * tall, z + lz), r, c, 6, 0.74)
    g.lathe((0, 0, 0), [(3.0, 0), (2.5, 0.4), (1.2, 0.6)], "snow", 9)


def crown(g, blobs, colors, seed=2):
    """Leafy masses: big faceted blocks, lighter on top."""
    for i, (x, y, z, q) in enumerate(blobs):
        g.rock((x, y, z), (q, q * 0.82, q), colors[i % len(colors)], seed + i, (0, i * 37, 0), rough=0.1, cut=0.27, bevel=0.1)


def old_oak(g):
    flare(g, 5.4, 1.15, "brown", 7)
    for a, b in (((0, 4.0, 0), (3.4, 6.8, -0.4)), ((0, 4.4, 0), (-3.2, 7.2, 0.3)), ((0, 4.8, 0), (0.4, 8.0, 1.8))):
        g.path([a, (Vector(a) + Vector(b)) / 2 + Vector((0, -0.2, 0)), b], [0.75, 0.55, 0.4], "brown", 6)
    crown(g, ((0, 9.0, 0, 5.6), (3.5, 7.8, -0.4, 4.2), (-3.4, 8.1, 0.2, 4.4), (0.6, 7.6, 2.8, 4.0), (-0.6, 7.4, -2.6, 3.8), (0.8, 11.2, -0.2, 3.8), (-2.0, 10.5, 0.8, 3.0)), ("green", "green_d", "green", "green_d", "green", "green_l", "green_l"))
    g.cyl((0, 3.1, -1.02), 0.42, 0.24, "brown_d", (82, 0, 0), 8)  # knot hole
    for x, y in ((3.0, 5.9), (-2.7, 6.1)):  # hanging moss
        g.taper((x, y, -1.2), (0.6, 0.2), (0.2, 0.1), 1.5, "moss", (180, 0, 0), 0.04)


def gold_birch(g):
    g.path([(0, -0.1, 0), (0.15, 3, 0), (-0.1, 6, 0), (0.15, 9.4, 0)], [0.72, 0.52, 0.44, 0.2], "white", 7)
    g.path([(0, 4.6, 0), (1.3, 6.2, 0.2), (1.9, 7.2, 0.2)], [0.3, 0.24, 0.16], "white", 6)
    g.path([(0, 5.6, 0), (-1.3, 7.0, -0.2), (-1.7, 7.8, -0.2)], [0.28, 0.22, 0.14], "white", 6)
    for i, y in enumerate((0.8, 1.7, 2.3, 3.3, 4.0, 5.1)):
        g.box(((0.12, -0.14, 0.2, 0.0, 0.18, -0.12)[i] + 0.05, y, -0.5 + y * 0.015), (0.46 - 0.05 * (i % 3), 0.13, 0.2), "dark", (0, (-14, 12, -20, 0, -16, 14)[i], 0), 0.02)
    crown(g, ((0, 10.2, 0, 3.8), (1.9, 8.4, 0.2, 3.1), (-1.8, 8.9, -0.2, 3.0), (0.1, 8.0, -1.4, 2.7), (0.1, 8.2, 1.4, 2.8), (0.3, 12.3, 0, 2.4)), ("yellow", "orange_l", "yellow", "orange_l", "gold_d", "yellow"))


def autumn_oak(g):
    flare(g, 5.0, 1.0, "wood_d", 7)
    for a, b in (((0, 3.8, 0), (3.0, 6.2, -0.4)), ((0, 4.2, 0), (-2.9, 6.6, 0.3))):
        g.path([a, (Vector(a) + Vector(b)) / 2 + Vector((0, -0.2, 0)), b], [0.65, 0.5, 0.36], "wood_d", 6)
    crown(g, ((0, 8.6, 0, 5.2), (3.1, 7.2, -0.3, 3.9), (-3.0, 7.6, 0.3, 4.0), (0.4, 6.9, 2.5, 3.6), (-0.5, 6.8, -2.4, 3.4), (0.7, 10.6, 0, 3.4)), ("orange", "red", "orange", "red", "orange_l", "orange_l"))
    r = random.Random(4)
    for i in range(12):
        a, d = r.uniform(0, 6.28), r.uniform(1.8, 4.0)
        g.box((d * math.cos(a), 0.06, d * math.sin(a)), (0.45, 0.07, 0.36), ("orange", "red", "orange_l")[i % 3], (0, r.uniform(0, 90), 0), 0.02)


def cactus(g):
    def arm(pts, r):
        g.path(pts, [r * 0.95] + [r] * (len(pts) - 2) + [r * 0.62], "green", 6 if kit.LITE else 8)
        top = Vector(pts[-1])
        g.lathe(tuple(top), [(r * 0.55, -0.1), (r * 0.5, 0.18), (0, 0.32)], "green", 8)
        for i in range(0, 8, 4 if kit.LITE else 1):  # pale ribs
            a = 2 * math.pi * i / 8
            lo, hi = Vector(pts[-2]), top
            d = Vector((math.cos(a), 0, math.sin(a))) * r * 0.97
            g.path([lo + d * 1.02 + Vector((0, 0.3, 0)), (lo + hi) / 2 + d * 0.84, hi + d * 0.62], [0.05, 0.08, 0.04], "green_l", 3 if kit.LITE else 4)
    arm([(0, -0.1, 0), (0, 0.4, 0), (0, 8.4, 0)], 1.05)
    arm([(0.8, 3.4, 0), (2.1, 3.5, 0), (2.6, 4.2, 0), (2.6, 7.0, 0)], 0.66)
    arm([(-0.8, 2.5, 0), (-1.9, 2.6, 0), (-2.35, 3.2, 0), (-2.35, 5.2, 0)], 0.6)
    for x, y, q in ((0, 8.8, 0.62), (2.6, 7.3, 0.42), (-2.35, 5.5, 0.4)):
        petals = 3 if kit.LITE else 5
        for i in range(petals):
            with g.at((x, y, 0), (0, i * 360 / petals, 0)):
                g.taper((0, 0, -q * 0.3), (q * 0.6, 0.14), (q * 0.3, 0.08), q, "pink", (-48, 0, 0), 0.03)
        g.cyl((x, y + 0.14, 0), q * 0.3, 0.26, "yellow", segs=6)
    for x, z, q in ((1.6, -1.0, 0.9), (-1.4, -0.9, 0.7), (0.4, 1.6, 0.8)):
        g.rock((x, q * 0.25, z), (q * 1.4, q, q * 1.2), "canyon", int(q * 20))


def burnt_tree(g):
    c = "basalt_d"
    g.path([(0, -0.1, 0), (0.2, 2.4, 0), (-0.2, 5.2, 0), (0.25, 7.4, 0)], [1.2, 0.86, 0.7, 0.55], c, 6)
    for i in range(5):  # splintered top
        a = 2 * math.pi * i / 5
        g.crystal((0.25 + 0.28 * math.cos(a), 7.1, 0.28 * math.sin(a)), (0.25 + 0.5 * math.cos(a), 8.2 + 0.7 * (i % 2), 0.5 * math.sin(a)), 0.3, c, 4, 0.2)
    g.cyl((0.25, 7.42, 0), 0.34, 0.1, "!lava", segs=6, bevel=0)
    for i, (a, b) in enumerate((((0, 4.2, 0), (2.9, 6.8, -0.4)), ((-0.1, 5.2, 0), (-3.0, 7.4, 0.3)), ((0.1, 3.0, 0), (-2.0, 4.4, -0.7)))):
        branch(g, a, b, 0.42 - 0.05 * i, c, 2, i + 9)
        g.crystal(Vector(b) - (Vector(b) - Vector(a)).normalized() * 0.55, Vector(b) + (Vector(b) - Vector(a)).normalized() * 0.2, 0.13, "!lava", 4, 0.3)
    for pts in ([(-0.4, 0.6, -0.98), (0.1, 1.5, -0.93), (-0.15, 2.5, -0.86), (0.2, 3.4, -0.78)], [(0.0, 4.0, -0.76), (-0.25, 4.9, -0.7), (0.0, 5.8, -0.66)]):
        g.path(pts, [0.05, 0.13, 0.12, 0.03][:len(pts)], "!lava", 4)
    for i in range(4):
        a = math.radians(i * 90 + 20)
        g.path([(0.5 * math.cos(a), 0.7, 0.5 * math.sin(a)), (1.6 * math.cos(a), 0.2, 1.6 * math.sin(a)), (2.3 * math.cos(a), -0.05, 2.3 * math.sin(a))], [0.45, 0.32, 0.08], c, 5)
    g.lathe((0, 0, 0), [(2.4, 0), (1.9, 0.2), (0.9, 0.3)], "basalt_l", 9)


TREES = {"Snowy Pine": (snowy_pine, "snow"), "Tall Fir": (tall_fir, "grass"), "Frozen Dead Tree": (frozen_dead, "snow"), "Ice Crystal": (ice_crystal, "snow"), "Old Oak": (old_oak, "grass"),
         "Gold Birch": (gold_birch, "grass"), "Autumn Oak": (autumn_oak, "grass"), "Cactus": (cactus, "sand"), "Burnt Tree": (burnt_tree, "basalt")}

if __name__ == "__main__":
    names = list(TREES)
    part = int(sys.argv[sys.argv.index("--") + 1])
    group = names[:5] if part == 1 else names[5:]
    reset()
    ms = []
    for i, n in enumerate(group):
        m = Model(n)
        TREES[n][0](m["Tree"])
        m.ground = TREES[n][1]
        ms.append(m)
    sheet(f"{9 + part}-trees-{part}", ms, spacing=12.6, size=(2200, 1000), wide=5.2, label=0.6, turn=0)
