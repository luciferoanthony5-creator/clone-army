"""The five special clones: the player's own shape, turned into something else."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from people import *
from classes import hair


def star(r, k=0.45, n=5):
    return [(r * (1 if i % 2 == 0 else k) * math.sin(math.pi * i / n), r * (1 if i % 2 == 0 else k) * math.cos(math.pi * i / n)) for i in range(2 * n)]


def statue():
    m = Model("Clone_Statue", "Statue")
    body(m, "gold", "gold", "gold_d", "gold")
    h, t = m["Head"], m["Torso"]
    f = Face(h)
    f.eyes("gold_d", shine=False); f.brows(0.1, color="gold_d"); f.smile(color="gold_d")
    hair(h, "gold")
    for s in SIDES:  # laurel leaves
        for i in range(6):
            a = math.radians(-78 + i * 27)
            with h.at((s * 0.72 * math.cos(a), 5.02 + i * 0.03, 0.72 * math.sin(a)), (0, -s * math.degrees(a) + (0 if s > 0 else 180), 0)):
                h.prism((0.03, 0, 0), mirror([(0, 0.3), (0.11, 0.08), (0, -0.14)]), 0.07, "cream", (s * -38, 90, 0), 0.01)
    # a toga in broad folds
    t.prism((0, 0, -0.6), [(-1.02, 4.04), (-0.35, 4.08), (1.04, 2.5), (1.04, 1.7), (0.4, 1.5)], 0.16, "cream", bevel=0.04)
    for i in range(3):
        t.beam((-0.92 + i * 0.24, 4.0 - i * 0.1, -0.7), (0.72 + i * 0.12, 1.85 + i * 0.28, -0.7), 0.09, "tan", 0.1)
    t.tube([(0.9, 1.12, 0.68, 0, 0.25), (1.6, 1.08, 0.6, 0, 0.25), (2.25, 1.04, 0.57, 0, 0.25)], "cream")
    for x in (-0.75, -0.4, -0.05, 0.3, 0.65):
        t.beam((x, 2.1, -0.6), (x * 1.1, 0.92, -0.71), 0.1, "tan", 0.1)
    t.tube([(2.08, 1.08, 0.61, 0, 0.25), (2.3, 1.08, 0.61, 0, 0.25)], "gold_d", bevel=0.03)
    t.box((-0.62, 4.02, 0), (0.86, 0.2, 1.3), "cream", (0, 0, 4), 0.06)
    t.stud((-0.6, 3.82, -0.7), 0.19, "gold_d", h=0.12)
    for s, a, l in ((1, "RArm", "RLeg"), (-1, "LArm", "LLeg")):
        m[a].tube([(2.5, 0.54, 0.54, 0, 0.3), (2.72, 0.54, 0.54, 0, 0.3)], "gold_d", (s * 1.5, 0, 0), bevel=0.02)
        for y in (0.1, 0.42, 0.7):
            m[l].box((s * 0.5, y, 0), (1.04, 0.1, 1.04), "gold_d", bevel=0.02)
    g = m["LLeg"]
    m.pose = {"RArm": (142, 0, 14), "LArm": (-4, 0, -34), "RLeg": (-6, 0, 0), "LLeg": (10, 0, 0)}
    return m


def cracked_rock():
    m = Model("Clone_CrackedRock", "Cracked Rock")
    h, t = m["Head"], m["Torso"]
    h.lathe((0, 4, 0), [(0.44, 0), (0.56, 0.05), (R, 0.17), (R, 1.03), (0.56, 1.15), (0.44, 1.2)], "basalt_l", 24)
    f = Face(h)
    f.eyes("!lava_l", shine=False); f.brows(0.25, color="!lava"); f.smile(color="!lava_l", skew=0.15)
    # flames for hair
    for i, (x, z, L, lean) in enumerate(((0, 0, 1.15, 0.1), (-0.34, 0.02, 0.8, -0.16), (0.34, 0.05, 0.85, 0.22), (-0.1, -0.34, 0.6, -0.05), (0.18, 0.34, 0.8, 0.12), (-0.28, 0.34, 0.65, -0.1), (0.3, -0.3, 0.5, 0.16))):
        h.path([(x, 5.08, z), (x + lean * 0.3, 5.12 + L * 0.4, z), (x + lean, 5.12 + L, z + 0.12)], [0.2, 0.25, 0], ("!lava", "!lava_l", "!lava")[i % 3], 5)
    # lava body with cool plates over it, a seam of light between each
    t.box((0, 3, 0), (1.9, 1.94, 0.9), "!lava", bevel=0.05)
    front = [[(-1.02, 4.0), (-0.12, 4.0), (0.08, 3.3), (-0.42, 2.95), (-1.02, 3.2)], [(0.02, 4.0), (1.02, 4.0), (1.02, 3.42), (0.24, 3.24)],
             [(-1.02, 3.05), (-0.46, 2.82), (-0.3, 2.0), (-1.02, 2.0)], [(0.17, 3.16), (1.02, 3.28), (1.02, 2.62), (0.3, 2.4), (-0.24, 2.7), (-0.3, 2.86)], [(0.3, 2.26), (1.02, 2.48), (1.02, 2.0), (-0.16, 2.0), (-0.2, 2.52)]]
    for i, p in enumerate(front):
        for z in (-0.46, 0.46):
            t.prism((0, 0, z), p, 0.2, ("basalt", "basalt_l", "basalt")[i % 3], bevel=0.05)
    for s in SIDES:
        t.box((s * 0.93, 3.5, 0), (0.2, 0.92, 0.76), "basalt", bevel=0.05)
        t.box((s * 0.93, 2.42, 0), (0.2, 0.8, 0.76), "basalt_l", bevel=0.05)
    for s, a, l in ((1, "RArm", "RLeg"), (-1, "LArm", "LLeg")):
        for g, x, ys in ((m[a], 1.5, ((3.98, 3.32), (3.2, 2.62), (2.5, 1.98))), (m[l], 0.5, ((1.98, 1.4), (1.28, 0.72), (0.6, 0.0)))):
            g.box((s * x, (ys[0][0] + ys[2][1]) / 2, 0), (0.8, 1.9, 0.8), "!lava", bevel=0.04)
            for i, (hi, lo) in enumerate(ys):
                g.box((s * x, (hi + lo) / 2, 0), (1.0 if g is m[a] else 0.96, hi - lo, 1.0), ("basalt_l", "basalt", "basalt_l")[i], (0, (i - 1) * 3, (i - 1) * 3), 0.07)
        m[a].crystal((s * 1.7, 3.8, 0.1), (s * 2.05, 4.55, 0.1), 0.24, "basalt", 5, 0.3)
        m[a].crystal((s * 1.4, 3.85, -0.2), (s * 1.5, 4.4, -0.3), 0.18, "!lava", 5, 0.3)
    m.pose = {"RArm": (28, 0, 14), "LArm": (-14, 0, -14), "RLeg": (-9, 0, 0), "LLeg": (9, 0, 0)}
    return m


def starlight():
    m = Model("Clone_Starlight", "Starlight")
    body(m, "purple", "navy", "navy", "purple_d")
    h, t = m["Head"], m["Torso"]
    f = Face(h)
    f.eyes("white", shine=False); f.brows(0.05, color="white", w=0.05); f.smile(color="white")
    # hair of night sky with a comet tail
    hair(h, "navy")
    for x, y, z, q, c in ((0.1, 5.75, 0.1, 0.2, "white"), (0.5, 6.05, 0.3, 0.3, "!sun"), (-0.15, 6.2, 0.4, 0.14, "white"), (-0.6, 5.85, 0.3, 0.17, "!violet")):
        h.prism((x, y, z), star(q, 0.4, 4 if c == "white" else 5), 0.1, c, (0, 0, 14))
    h.prism((-0.42, 5.42, -0.52), star(0.26), 0.12, "!sun", (-18, 28, 12))
    # galaxy bands across the body
    t.prism((0, 0, -0.5), [(-1.0, 3.1), (-0.3, 3.35), (0.4, 3.75), (1.0, 3.98), (1.0, 3.45), (0.45, 3.2), (-0.25, 2.8), (-1.0, 2.55)], 0.06, "purple")
    t.prism((0, 0, -0.52), [(-1.0, 2.95), (-0.3, 3.18), (0.4, 3.58), (1.0, 3.8), (1.0, 3.62), (0.4, 3.36), (-0.25, 2.98), (-1.0, 2.76)], 0.06, "!violet")
    r = random.Random(5)
    for i in range(16):
        x, y = r.uniform(-0.9, 0.9), r.uniform(2.1, 3.9)
        t.prism((x, y, -0.56), star(r.choice((0.06, 0.08, 0.13)), 0.4, 4), 0.03, "!sun" if i % 4 == 0 else "white")
    for g, x0 in ((m["RArm"], 1.5), (m["LArm"], -1.5), (m["RLeg"], 0.5), (m["LLeg"], -0.5)):
        lo, hi = (2.1, 3.9) if abs(x0) > 1 else (0.2, 1.8)
        for i in range(7):
            g.prism((x0 + r.uniform(-0.38, 0.38), r.uniform(lo, hi), -0.53), star(r.choice((0.06, 0.09, 0.12)), 0.4, 4), 0.05, "!sun" if i % 3 == 0 else "white")
        s = 1 if x0 > 0 else -1
        y = lo + 0.02
        g.tube([(y, 0.53, 0.53, 0, 0.25), (y + 0.16, 0.53, 0.53, 0, 0.25)], "!sky" if abs(x0) > 1 else "!violet", (x0, 0, 0))
        if abs(x0) > 1:
            g.prism((x0 + s * 0.1, 4.22, 0), star(0.52), 0.26, "!sun", (0, 0, s * -12), 0.05)
    # planets on a ring round the waist
    with t.at((0, 2.5, 0), (14, 0, -9)):
        t.lathe((0, 0, 0), [(2.2, -0.035), (2.34, -0.035), (2.34, 0.035), (2.2, 0.035), (2.2, -0.035)], "!sky", 32, cap=False)
        for a, q, c in ((205, 0.32, "orange"), (318, 0.24, "cyan"), (80, 0.28, "pink")):
            p = (2.27 * math.cos(math.radians(a)), 0, 2.27 * math.sin(math.radians(a)))
            t.lathe(p, [(0, -q), (q * 0.75, -q * 0.7), (q, 0), (q * 0.75, q * 0.7), (0, q)], c, 8)
            if c == "orange":
                t.lathe(p, [(q * 1.3, -0.02), (q * 1.75, -0.02), (q * 1.75, 0.02), (q * 1.3, 0.02), (q * 1.3, -0.02)], "sand", 12, (20, 0, 14), cap=False)
    m.pose = {"RArm": (24, 0, 26), "LArm": (16, 0, -26), "RLeg": (6, 0, 0), "LLeg": (-10, 0, 0)}
    m.lift = 0.25
    return m


def toadstool(g, at, k, cap="red", rot=(0, 0, 0), stem="cream", spots=True):
    with g.at(at, rot, k):
        g.lathe((0, 0, 0), [(0.2, 0), (0.15, 0.4), (0.17, 0.7)], stem, 8)
        g.lathe((0, 0, 0), [(0.14, 0.58), (0.62, 0.54), (0.66, 0.68), (0.5, 0.96), (0.22, 1.12), (0, 1.15)], cap, 8)
        if spots:
            for a in (20, 110, 200, 290):
                g.cyl((0.46 * math.cos(math.radians(a)), 0.9, 0.46 * math.sin(math.radians(a))), 0.12, 0.08, "white", (0, -a, -52), 6, bevel=0)


def mushroom():
    m = Model("Clone_Mushroom", "Mushroom")
    body(m, "green_l", "green", "green_d", "green_l")
    h, t = m["Head"], m["Torso"]
    f = Face(h)
    f.eyes(w=0.14, h=0.28); f.grin(w=0.2, v=0.4, h=0.2, teeth=False)
    for s in SIDES:
        f.pill(s * 0.37, 0.47, 0.12, 0.13, "pink")
    # a big cap with gills and white spots, tipped back so the face shows
    with h.at((0, 0.3, 0.1), (9, 0, 0)):
        h.lathe((0, 0, 0), [(0.5, 5.0), (1.36, 4.86), (1.46, 5.04), (1.36, 5.4), (1.02, 5.8), (0.55, 6.04), (0, 6.1)], "red", 12)
        h.lathe((0, 0, 0), [(0.55, 4.96), (1.3, 4.83), (1.3, 4.87)], "cream", 12)
        for i in range(12):
            with h.at((0, 0, 0), (0, i * 30, 0)):
                h.beam((0.62, 4.94, 0), (1.26, 4.82, 0), 0.05, "tan", 0.08, bevel=0)
        for a, y, q, tilt in ((250, 5.45, 0.28, 38), (300, 5.3, 0.2, 56), (205, 5.28, 0.2, 58), (278, 5.88, 0.22, 24), (340, 5.6, 0.25, 42), (160, 5.6, 0.25, 42), (90, 5.5, 0.28, 42), (40, 5.35, 0.18, 54), (125, 5.3, 0.17, 56)):
            rr = {5.45: 1.31, 5.3: 1.4, 5.28: 1.4, 5.88: 0.88, 5.6: 1.19, 5.5: 1.27, 5.35: 1.38}[y]
            r = math.radians(a)
            h.cyl((rr * math.cos(r) * 0.97, y, rr * math.sin(r) * 0.97), q, 0.14, "white", (0, -a, -tilt), 8, bevel=0.03)
    # slime running off the shoulders and hands
    drip = lambda n, w, L, se: [(-w, 0.12)] + [(w, 0.12)] + [p for i in range(n) for p in ((w - 2 * w * (i + 0.12) / n, -L * (0.5 + 0.5 * ((i * 7 + se) % 3) / 2)), (w - 2 * w * (i + 0.62) / n, -L * (0.5 + 0.5 * ((i * 7 + se) % 3) / 2)), (w - 2 * w * (i + 0.82) / n, -0.08))]
    t.tube([(3.86, 1.05, 0.55, 0, 0.2), (4.05, 1.0, 0.52, 0, 0.2)], "lime", bevel=0.03)
    t.prism((0, 3.88, -0.54), drip(5, 1.0, 0.75, 0), 0.12, "lime", bevel=0.02)
    t.prism((0, 3.88, 0.54), drip(5, 1.0, 0.75, 1), 0.12, "lime", bevel=0.02)
    t.tube([(2.0, 1.05, 0.56, 0, 0.2), (2.2, 1.05, 0.56, 0, 0.2)], "brown", bevel=0.03)
    toadstool(t, (0.62, 2.1, -0.62), 0.6, "orange_l", (-30, 0, -14))
    toadstool(t, (0.95, 2.1, -0.4), 0.42, "red", (-24, 0, -34))
    for s, a, l in ((1, "RArm", "RLeg"), (-1, "LArm", "LLeg")):
        g = m[a]
        g.tube([(3.8, 0.56, 0.56, 0, 0.3), (4.08, 0.5, 0.5, 0, 0.3)], "lime", (s * 1.5, 0, 0), bevel=0.03)
        g.prism((s * 1.5, 3.82, -0.54), drip(3, 0.5, 0.6, s + 1), 0.1, "lime", bevel=0.02)
        toadstool(g, (s * 1.6, 4.0, 0), 0.85, "pink" if s > 0 else "orange_l", (0, 0, -s * 14))
        toadstool(g, (s * 1.95, 3.7, -0.2), 0.5, "red", (0, 0, -s * 52))
        g.prism((s * 1.5, 2.02, -0.48), drip(3, 0.46, 0.4, 2), 0.1, "lime", bevel=0.02)
        m[l].tube([(0.0, 0.62, 0.7, -0.06, 0.4), (0.22, 0.56, 0.58, -0.02, 0.4)], "lime", (s * 0.5, 0, 0), bevel=0.04)
    m.pose = {"RArm": (10, 0, 16), "LArm": (10, 0, -16), "RLeg": (0, 0, 2), "LLeg": (0, 0, -2)}
    return m


def yeti():
    m = Model("Clone_Yeti", "Yeti", scale=1.08)
    body(m, "ice", "snow", "snow", "snow")
    h, t = m["Head"], m["Torso"]
    f = Face(h)
    f.eyes(); f.grin(w=0.23, v=0.4, h=0.17, tongue=False)
    for s in SIDES:
        f.strip([(s * 0.13 - 0.04, 0.41), (s * 0.13 + 0.04, 0.41)], [(s * 0.13 - 0.005, 0.27), (s * 0.13 + 0.005, 0.27)], "white")

    def locks(g, c, n, r, rz, L, w=0.42, tilt=164, a0=0, a1=360, col=("snow", "ice_l", "snow")):
        for i in range(n):
            a = math.radians(a0 + (a1 - a0) * (i + 0.5) / n)
            with g.at((c[0] + math.cos(a) * r, c[1], c[2] + math.sin(a) * rz), (0, -math.degrees(a) - 90, 0)):
                g.taper((0, 0.1, 0), (w, 0.2), (w * 0.28, 0.07), L * (1 + 0.2 * (i % 2)), col[i % 3], (tilt, 0, 0), 0.04)
    # shaggy head with the ice-blue face showing
    h.tube([(4.9, 0.76, 0.76, 0.04, 0.45), (5.24, 0.74, 0.74, 0.04, 0.45), (5.5, 0.48, 0.5, 0.04, 0.45)], "snow", bevel=0.04)
    h.tube([(3.98, 0.78, 0.44, 0.36, 0.45), (5.0, 0.78, 0.44, 0.36, 0.45)], "snow", bevel=0.04)
    for x, r, L in ((-0.44, 22, 0.36), (-0.14, 8, 0.42), (0.16, -8, 0.4), (0.46, -22, 0.36)):
        h.taper((x, 5.12, -0.66), (0.4, 0.26), (0.1, 0.08), L, "snow", (176, 0, r), 0.03)
    for i, y in enumerate((4.85, 4.5, 4.15)):
        for s in SIDES:
            h.taper((s * 0.68, y + 0.1, -0.12), (0.42, 0.24), (0.12, 0.08), 0.44, "ice_l" if i == 1 else "snow", (180, s * 70, s * -18), 0.03)
    h.taper((0, 5.4, 0), (0.6, 0.5), (0.1, 0.1), 0.42, "snow", bevel=0.05, shift=(0.12, 0.1))
    for s in SIDES:
        h.path([(s * 0.6, 5.28, 0), (s * 0.95, 5.4, -0.05), (s * 1.02, 5.8, -0.15)], [0.17, 0.14, 0], "ice_d", 6)
    # belly patch and rings of fur
    t.prism((0, 2.85, -0.54), mirror([(0, 0.66), (0.5, 0.66), (0.64, 0.5), (0.64, -0.5), (0.5, -0.64), (0, -0.64)]), 0.12, "ice", bevel=0.04)
    for y in (2.72, 2.42):
        t.path([(-0.3, y, -0.62), (0, y - 0.05, -0.62), (0.3, y, -0.62)], 0.03, "ice_d", 4)
    locks(t, (0, 4.0, 0), 13, 0.98, 0.56, 0.6, 0.52)
    locks(t, (0, 2.3, 0), 12, 1.0, 0.54, 0.62, 0.52)
    for s, a, l in ((1, "RArm", "RLeg"), (-1, "LArm", "LLeg")):
        locks(m[a], (s * 1.5, 3.95, 0), 8, 0.5, 0.5, 0.55, 0.42)
        locks(m[a], (s * 1.5, 3.4, 0), 8, 0.53, 0.53, 0.55, 0.42)
        locks(m[a], (s * 1.5, 2.85, 0), 8, 0.56, 0.56, 0.5, 0.44)
        m[a].box((s * 1.5, 2.1, 0), (1.12, 0.5, 1.12), "ice", bevel=0.1)
        locks(m[l], (s * 0.52, 1.2, 0), 8, 0.52, 0.52, 0.6, 0.42)
        m[l].box((s * 0.6, 0.22, -0.2), (1.16, 0.44, 1.46), "ice", bevel=0.09)
        for x in (-0.36, 0, 0.36):
            m[l].box((s * 0.6 + x, 0.16, -0.95), (0.28, 0.26, 0.22), "ice_d", bevel=0.05)
    m["RArm"].crystal((1.75, 3.9, 0.1), (2.05, 4.55, 0.1), 0.2, "!sky", 6)
    m["RArm"].crystal((1.45, 3.95, 0.2), (1.5, 4.4, 0.3), 0.16, "ice", 6)
    m.pose = {"RArm": (150, 0, 22), "LArm": (10, 0, -18), "RLeg": (0, 0, 3), "LLeg": (0, 0, -3)}
    return m


ALL = (statue, cracked_rock, starlight, mushroom, yeti)

if __name__ == "__main__":
    reset()
    sheet("06-clones", [f() for f in ALL], spacing=[5.6, 5.2, 6.4, 5.8, 5.8], size=(2200, 1000), floor_color=(0.36, 0.30, 0.52))
