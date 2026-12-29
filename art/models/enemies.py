"""The four enemy groups: a sword fighter, an archer and a tank each."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from people import *


def bandana(h, color, dark, knot=1):
    h.tube([(4.86, 0.65, 0.65, 0, 0.5), (5.14, 0.65, 0.65, 0, 0.5), (5.3, 0.48, 0.48, 0, 0.5)], color)
    h.tube([(4.84, 0.68, 0.68, 0, 0.5), (4.98, 0.68, 0.68, 0, 0.5)], dark)
    for i, (r, L) in enumerate(((30, 0.8), (62, 0.62))):
        with h.at((knot * 0.45, 4.92, 0.56), (-20, 0, knot * r)):
            h.prism((0, 0, 0), [(-0.1, 0.08), (0.1, 0.08), (0.2, -L), (0, -L + 0.14), (-0.2, -L)], 0.08, color, bevel=0.01)
    h.box((knot * 0.45, 4.92, 0.6), (0.26, 0.24, 0.22), dark, bevel=0.05)
    for x in (-0.36, 0.0, 0.36):
        h.box((x, 5.1, -0.655), (0.13, 0.13, 0.03), "white", (0, 0, 45), 0)


# -- Raiders: red cloth, leather, stolen gear -----------------------------------------------

def raider_sword():
    m = Model("Raider_Sword", "Raider Sword")
    body(m, "skin_tan", "white", "brown_d", "white")
    f = Face(m["Head"])
    f.pill(0.2, 0.62, 0.125, 0.25, cut=0.5); f.pill(0.222, 0.6, 0.045, 0.07, "white")
    f.strip([(-0.42, 0.79), (-0.03, 0.75)], [(-0.4, 0.5), (-0.08, 0.5)], "ink")  # eye patch
    f.stroke(lambda u: 0.84 + 0.45 * (u - 0.21), 0.07, 0.36, 0.08)
    f.grin(w=0.24, v=0.35, h=0.17, tongue=False, skew=0.25)
    h = m["Head"]
    bandana(h, "red", "red_d")
    h.path([(-0.62, 4.5, 0), (-0.7, 4.4, 0), (-0.62, 4.3, 0)], 0.04, "gold", 5)
    t = m["Torso"]
    for s in SIDES:  # open leather waistcoat over a striped shirt
        t.tube([(2.25, 0.32, 0.58, 0, 0.2), (3.2, 0.3, 0.62, 0, 0.2), (4.03, 0.34, 0.56, 0, 0.2)], "leather", (s * 0.74, 0, 0))
        t.prism((s * 0.42, 3.62, -0.63), [(0, 0.42), (s * 0.3, 0.42), (s * 0.34, 0.0), (s * 0.04, -0.5)], 0.1, "leather_d", bevel=0.02)
        for y in (2.62, 2.95):
            t.stud((s * 0.56, y, -0.62), 0.06, "gold")
    for y in (2.55, 2.87, 3.19, 3.51):
        t.box((0, y, -0.505), (1.0, 0.15, 0.05), "red", bevel=0)
    t.tube([(2.02, 1.08, 0.6, 0, 0.25), (2.34, 1.08, 0.6, 0, 0.25)], "red", bevel=0.03)
    t.box((0.6, 2.18, -0.62), (0.32, 0.34, 0.2), "red_d", (0, 0, 20), 0.05)
    for r, L in ((8, 0.95), (-16, 0.75)):
        t.prism((0.62, 2.1, -0.66), [(-0.1, 0), (0.1, 0), (0.17, -L), (0, -L + 0.12), (-0.17, -L)], 0.07, "red", (6, 0, r))
    t.beam((-0.95, 3.98, -0.58), (0.7, 2.36, -0.7), 0.1, "leather_d", 0.26)
    for s, a, l in ((1, "RArm", "RLeg"), (-1, "LArm", "LLeg")):
        for y in (3.0, 3.32, 3.64):
            m[a].tube([(y - 0.075, 0.535, 0.535, 0, 0.14), (y + 0.075, 0.535, 0.535, 0, 0.14)], "red", (s * 1.5, 0, 0))
        bracer(m[a], s, "leather", "leather_d", 2.2, 2.7)
        boot(m[l], s, "leather_d", "ink", 0.95, "leather")
    pauldron(m["LArm"], -1, "steel", "brass", 0.72, 1)
    m["LArm"].crystal((-1.75, 3.95, 0), (-1.98, 4.6, 0), 0.16, "bone", 6, 0.2)
    with in_hand(m):
        cutlass(m["RArm"])
    m.pose = {"RArm": (38, 0, 14), "LArm": (-10, 0, -12), "RLeg": (-9, 0, 0), "LLeg": (9, 0, 0)}
    return m


def raider_archer():
    m = Model("Raider_Archer", "Raider Archer")
    body(m, "skin_brown", "leather_d", "brown", "tan")
    f = Face(m["Head"])
    f.eyes(cut=0.5, v=0.68); f.brows(0.45, v=0.86, w=0.075)
    h = m["Head"]
    # scarf over the mouth, sand-coloured hood with a red rim
    h.tube([(3.94, 0.7, 0.7, 0, 0.5), (4.2, 0.68, 0.7, -0.01, 0.5), (4.46, 0.64, 0.66, 0, 0.5)], "red")
    h.prism((0, 4.16, -0.72), mirror([(0, 0.24), (0.36, 0.28), (0.3, -0.12), (0, -0.52)]), 0.1, "red", (-4, 0, 0), 0.02)
    h.tube([(4.98, 0.8, 0.82, 0.02, 0.45), (5.22, 0.76, 0.8, 0.05, 0.45), (5.48, 0.5, 0.58, 0.16, 0.45), (5.72, 0.2, 0.26, 0.42, 0.45), (5.8, 0.06, 0.1, 0.62, 0.45)], "tan")
    h.tube([(3.98, 0.84, 0.46, 0.38, 0.45), (5.0, 0.8, 0.46, 0.38, 0.45)], "tan")
    h.prism((0, 5.06, -0.8), mirror([(0, 0.16), (0.44, 0.1), (0.74, -0.14), (0.64, -0.2), (0, -0.12)]), 0.14, "red_d", (6, 0, 0), 0.03)
    for s in SIDES:
        h.prism((s * 0.72, 4.5, -0.2), [(-0.42, 0.52), (0.4, 0.52), (0.36, -0.5), (-0.2, -0.5), (-0.5, 0.0)], 0.18, "tan", (0, 90, 0), 0.05)
    t = m["Torso"]
    t.tube([(2.3, 1.05, 0.56, 0, 0.2), (3.1, 1.06, 0.6, 0, 0.2), (4.03, 1.02, 0.56, 0, 0.2)], "leather")
    for y in (2.65, 3.0):
        t.box((0, y, -0.6), (1.5, 0.12, 0.08), "leather_d", bevel=0.02)
        t.box((0.3, y, -0.65), (0.22, 0.22, 0.06), "brass", bevel=0.02)
    t.beam((0.95, 3.95, -0.56), (-0.95, 2.4, -0.68), 0.1, "red_d", 0.26)
    belt(t, "leather_d", "brass")
    for s in SIDES:
        t.box((s * 0.56, 1.72, -0.58), (0.84, 0.74, 0.1), "leather", (3, 0, 0), 0.04)
        t.box((s * 0.56, 1.72, 0.58), (0.84, 0.74, 0.1), "leather", (-3, 0, 0), 0.04)
    t.box((-0.72, 1.92, -0.72), (0.44, 0.46, 0.26), "red_d", bevel=0.06)
    quiver(t, "leather_d", "red", ("red", "orange_l", "white"), (0.35, 3.3, 0.86))
    for s, a, l in ((1, "RArm", "RLeg"), (-1, "LArm", "LLeg")):
        bracer(m[a], s, "leather", "red", 2.2, 2.85)
        boot(m[l], s, "leather", "ink", 0.85, "tan")
    m.pose = {"RLeg": (8, 0, 0), "LLeg": (-8, 0, 0)}
    hold_bow(m, "wood_d", "red", grip="tan", fletch="orange_l")
    return m


def raider_tank():
    m = Model("Raider_Tank", "Raider Tank", scale=1.2)
    body(m, "skin_tan", "red_d", "brown_d", "red")
    f = Face(m["Head"])
    f.eyes(cut=0.4, v=0.68, h=0.22, w=0.115); f.brows(0.45, v=0.84, w=0.09)
    f.clench(w=0.2, v=0.3, h=0.15)
    h = m["Head"]
    # a dented cooking pot for a helmet, its long handle sticking out behind
    with h.at((0, 5.0, 0), (-7, 0, 5)):
        h.lathe((0, 0, 0), [(0.86, -0.08), (0.88, 0.02), (0.8, 0.06), (0.82, 0.34), (0.7, 0.52), (0.4, 0.58)], "iron", 14)
        h.lathe((0, 0, 0), [(0.83, 0.16), (0.845, 0.2), (0.83, 0.24)], "steel", 14)
        h.path([(0.7, 0.2, 0.25), (1.1, 0.3, 0.4), (1.75, 0.36, 0.62)], [0.1, 0.08, 0.1], "wood_d", 6)
        for x in (-0.3, 0.3):
            h.stud((x, 0.2, -0.82), 0.06, "steel_l")
    for s in SIDES:
        h.box((s * 0.6, 4.42, 0), (0.12, 1.0, 0.16), "leather_d", bevel=0.02)
    t = m["Torso"]
    # the barrel
    n = 14
    for i in range(n):
        a = 360 * i / n
        with t.at((0, 0, 0), (0, a, 0)):
            w0, w1 = 2 * 1.02 * math.tan(math.pi / n), 2 * 1.24 * math.tan(math.pi / n)
            c = ("wood", "wood_l", "wood")[i % 3]
            t.taper((0, 1.62, -1.0), (w0, 0.16), (w1, 0.16), 1.1, c, (0, 0, 0), 0.025, (0, -0.2))
            t.taper((0, 2.72, -1.2), (w1, 0.16), (w0, 0.16), 1.1, c, (0, 0, 0), 0.025, (0, 0.2))
    for y, r in ((1.78, 1.13), (2.45, 1.27), (3.05, 1.27), (3.66, 1.13)):
        t.lathe((0, y, 0), [(r, -0.09), (r + 0.03, 0), (r, 0.09)], "iron", n, turn=0.5 + n / 4 % 1)
    t.lathe((0, 0, 0), [(1.0, 1.7), (1.0, 1.74)], "wood_d", n)
    t.lathe((0, 0, 0), [(0.98, 3.68), (0.98, 3.74)], "brown_d", n)
    t.prism((0, 2.75, -1.33), mirror([(0, 0.34), (0.3, 0.26), (0.34, -0.02), (0.2, -0.16), (0.18, -0.36), (0, -0.36)]), 0.08, "white", bevel=0.02)  # skull
    for s in SIDES:
        t.box((s * 0.14, 2.8, -1.38), (0.15, 0.17, 0.04), "ink", bevel=0)
        t.beam((s * 0.62, 3.8, -0.96), (s * 0.68, 4.1, 0), 0.34, "leather_d", 0.1)
        t.beam((s * 0.68, 4.1, 0), (s * 0.62, 3.8, 0.96), 0.34, "leather_d", 0.1)
    for s, a, l in ((1, "RArm", "RLeg"), (-1, "LArm", "LLeg")):
        pauldron(m[a], s, "iron", "brass", 0.8, 1, 3.7)
        for z in (-0.35, 0.35):
            m[a].crystal((s * 1.8, 4.0, z), (s * 2.15, 4.5, z * 1.3), 0.15, "bone", 6, 0.15)
        bracer(m[a], s, "iron", "brass", 2.2, 2.85)
        boot(m[l], s, "leather_d", "ink", 0.8, "iron")
    g = m["LArm"]  # wagon wheel shield
    with g.at((-1.75, 2.5, -1.0), (90, 0, 0)):
        g.lathe((0, 0, 0), [(1.0, -0.13), (1.3, -0.13), (1.3, 0.13), (1.0, 0.13), (1.0, -0.13)], "wood_d", 12, cap=False)
        g.lathe((0, 0, 0), [(1.31, -0.1), (1.37, -0.1), (1.37, 0.1), (1.31, 0.1)], "iron", 12, cap=False)
        g.cyl((0, 0.06, 0), 1.02, 0.1, "wood_l", segs=12, bevel=0)
        for i in range(4):
            g.box((0, -0.04, 0), (2.1, 0.16, 0.2), "wood", (0, i * 45, 0), 0.04)
        g.cyl((0, -0.1, 0), 0.34, 0.3, "iron", segs=8)
        g.cyl((0, -0.28, 0), 0.17, 0.16, "brass", segs=8)
    with in_hand(m):  # spiked club
        g = m["RArm"]
        g.lathe((0, 0, 0), [(0.13, -0.7), (0.15, 0.4), (0.34, 1.3), (0.38, 2.3), (0.26, 2.5)], "wood_d", 8)
        g.lathe((0, 0, 0), [(0.36, 1.1), (0.4, 1.3)], "iron", 8)
        for y in (1.6, 2.1):
            for i in range(4):
                a = math.radians(i * 90 + (45 if y > 2 else 0))
                g.crystal((math.cos(a) * 0.3, y, math.sin(a) * 0.3), (math.cos(a) * 0.68, y + 0.08, math.sin(a) * 0.68), 0.1, "steel_l", 5, 0.1)
    m.pose = {"RArm": (34, 0, 18), "LArm": (10, 0, -10), "RLeg": (0, 0, 3), "LLeg": (0, 0, -3)}
    return m


# -- Frost Trolls: big-nosed, blue, wrapped in white fur ------------------------------------

def troll_body(m, cloth="navy", brow=0.35, mouth="grin", tusk=0.42):
    body(m, "troll", "troll", cloth, head=False)
    m.feet = True
    h, t = m["Head"], m["Torso"]
    h.tube([(3.94, 0.62, 0.5, -0.08, 0.3), (4.12, 0.78, 0.66, -0.06, 0.3), (4.62, 0.74, 0.64, -0.02, 0.3), (5.12, 0.62, 0.58, 0.02, 0.3), (5.24, 0.44, 0.42, 0.02, 0.3)], "troll")
    f = Face(h, r=0, flat=-0.655)
    f.eyes(v=0.72, w=0.13, h=0.22, gap=0.25, cut=0.45)
    f = Face(h, r=0, flat=-0.712)
    if mouth == "grin":
        f.grin(w=0.3, v=0.34, h=0.16, tongue=False)
    elif mouth == "clench":
        f.clench(w=0.3, v=0.26, h=0.14, n=5)
    else:
        f.frown(w=0.26, v=0.3, bend=1.2, t=0.07)
    h.prism((0, 4.98, -0.68), mirror([(0, 0.0), (0.34, 0.14), (0.6, 0.1), (0.56, -0.1), (0.2, -0.1), (0, -0.17)]), 0.18, "troll_d", (0, 0, 0), 0.04)
    h.taper((0, 4.42, -0.82), (0.34, 0.36), (0.2, 0.16), 0.46, "troll_d", (0, 0, 0), 0.06, (0, 0.1))
    for s in SIDES:
        h.path([(s * 0.42, 4.16, -0.7), (s * 0.5, 4.28, -0.84), (s * 0.5, 4.28 + tusk, -0.86)], [0.1, 0.1, 0], "bone", 6)
        h.prism((s * 0.72, 4.62, 0.05), [(0, 0.22), (s * 0.5, 0.42), (s * 0.78, 0.36), (s * 0.4, -0.06), (0, -0.2)], 0.14, "troll", (0, s * 18, 0), 0.03)
        h.prism((s * 0.8, 4.64, -0.03), [(0, 0.1), (s * 0.34, 0.24), (s * 0.5, 0.24), (s * 0.24, 0.0), (0, -0.08)], 0.06, "troll_d", (0, s * 18, 0))
    for s, a, l in ((1, "RArm", "RLeg"), (-1, "LArm", "LLeg")):
        m[l].tube([(0.55, 0.56, 0.57, 0, 0.3), (0.95, 0.6, 0.6, 0, 0.3)], "snow", (s * 0.5, 0, 0), bevel=0.04)
        m[l].box((s * 0.5, 0.24, -0.14), (1.06, 0.48, 1.24), "troll", bevel=0.08)
        for x in (-0.3, 0, 0.3):
            m[l].box((s * 0.5 + x, 0.14, -0.8), (0.22, 0.24, 0.16), "bone", bevel=0.04)


def shaggy(t, y=4.0, color="snow", w=1.0, L=0.7, n=12, rz=0.62):
    """A mantle of thick pointed fur locks in two rows."""
    for row, (r, yy, k) in enumerate(((1.06, y - 0.12, 1.0), (0.86, y + 0.1, 0.85))):
        for i in range(n):
            a = 2 * math.pi * (i + 0.5 * row) / n
            with t.at((math.cos(a) * r * w, yy, math.sin(a) * r * rz), (0, -math.degrees(a) - 90, 0)):
                t.taper((0, 0.14, 0), (0.62 * k, 0.26), (0.16, 0.08), L * k * (1 + 0.18 * (i % 2)), color if (i + row) % 3 else "ice_l", (160, 0, 0), 0.05)
    t.tube([(y + 0.02, 0.92 * w, 0.62, 0.02, 0.45), (y + 0.24, 0.72 * w, 0.52, 0.04, 0.45)], color, bevel=0.05)


def ice_edge(g, pts, r=0.16, L=0.4, d=(1, 0, 0), color="!sky"):
    for i, p in enumerate(pts):
        g.crystal(p, Vector(p) + Vector(d) * L * (1 + 0.3 * (i % 2)), r, color, 5, 0.3)


def troll_sword():
    m = Model("Troll_Sword", "Troll Sword", scale=1.08)
    troll_body(m)
    h, t = m["Head"], m["Torso"]
    for i, (z, L) in enumerate(((-0.42, 0.55), (-0.14, 0.8), (0.16, 0.85), (0.44, 0.62))):  # frozen mohawk
        h.crystal((0, 5.08, z), (0, 5.2 + L, z + 0.14), 0.24, ("ice_l", "ice", "ice_l", "ice")[i], 6, 0.4)
    shaggy(t)
    t.beam((0.9, 3.8, -0.56), (-0.9, 2.4, -0.58), 0.1, "leather_d", 0.3)
    t.stud((0, 3.1, -0.64), 0.24, "ice_d", h=0.12)
    belt(t, "leather_d", "bone")
    t.prism((0, 1.62, -0.6), mirror([(0, 0.42), (0.46, 0.42), (0.5, -0.4), (0.25, -0.3), (0, -0.6)]), 0.1, "ice_d", bevel=0.02)
    for s, a in ((1, "RArm"), (-1, "LArm")):
        bracer(m[a], s, "leather", "snow", 2.25, 2.85)
    m["RArm"].tube([(3.5, 0.62, 0.62, 0, 0.4), (3.9, 0.66, 0.66, 0, 0.4), (4.1, 0.44, 0.44, 0, 0.4)], "leather_d", (1.5, 0, 0))
    with in_hand(m):
        g = m["RArm"]
        g.cyl((0, -0.05, 0), 0.14, 1.0, "leather_d", segs=8)
        g.box((0, 0.5, 0), (1.0, 0.24, 0.36), "bone_d", bevel=0.06)
        g.prism((0, 0, 0), [(-0.26, 0.6), (0.26, 0.6), (0.36, 1.3), (0.26, 1.6), (0.44, 2.2), (0.3, 2.5), (0.0, 3.3), (-0.34, 2.6), (-0.22, 2.0), (-0.36, 1.5)], 0.18, "ice", bevel=0.05)
        g.prism((0, 0, 0), [(-0.08, 0.7), (0.08, 0.7), (0.1, 2.0), (0, 2.7), (-0.1, 2.0)], 0.24, "!sky")
    m.pose = {"Torso": (-7, 8, 0), "Head": (5, -6, 0), "RArm": (8, 0, 16), "RFore": (44, 0, 0), "LArm": (-14, 0, -18), "LFore": (42, 0, 0), "RLeg": (4, 0, 4), "RShin": (-30, 0, 0), "RFoot": (24, 0, 0), "LLeg": (30, 0, -4), "LShin": (-34, 0, 0), "LFoot": (4, 0, 0)}
    m.plant()
    return m


def troll_archer():
    m = Model("Troll_Archer", "Troll Archer", scale=1.04)
    troll_body(m, "ice_d", mouth="frown", tusk=0.3)
    h, t = m["Head"], m["Torso"]
    # fur-rimmed cap with ear flaps
    h.tube([(5.06, 0.76, 0.74, 0.02, 0.35), (5.36, 0.7, 0.68, 0.02, 0.35), (5.58, 0.44, 0.44, 0.04, 0.35)], "navy")
    h.tube([(4.98, 0.86, 0.84, 0.0, 0.35), (5.22, 0.86, 0.84, 0.0, 0.35)], "snow", bevel=0.05)
    h.rock((0, 5.7, 0.04), (0.44, 0.4, 0.44), "snow", 5)
    t.tube([(2.3, 1.05, 0.57, 0, 0.2), (3.2, 1.07, 0.62, 0, 0.2), (4.02, 1.02, 0.57, 0, 0.2)], "navy")
    for s in SIDES:
        t.box((s * 0.2, 3.15, -0.65), (0.3, 1.7, 0.16), "snow", bevel=0.05)
    for y in (2.7, 3.15, 3.6):
        t.path([(-0.22, y, -0.76), (0.22, y, -0.76)], 0.07, "bone", 6)
    t.tube([(3.86, 0.92, 0.7, 0.02, 0.45), (4.14, 0.78, 0.6, 0.04, 0.45)], "snow", bevel=0.06)
    belt(t, "leather_d", "bone")
    t.tube([(1.5, 1.14, 0.7, 0, 0.25), (2.1, 1.05, 0.58, 0, 0.25)], "navy")
    t.tube([(1.36, 1.2, 0.76, 0, 0.25), (1.6, 1.19, 0.75, 0, 0.25)], "snow", bevel=0.05)
    quiver(t, "ice_d", "snow", ("ice_l", "ice", "ice_l"), (0.35, 3.3, 0.88))
    for s, a in ((1, "RArm"), (-1, "LArm")):
        m[a].box((s * 1.5, 3.3, 0), (1.06, 1.44, 1.06), "navy", bevel=0.07)
        m[a].tube([(2.46, 0.6, 0.6, 0, 0.35), (2.76, 0.62, 0.62, 0, 0.35)], "snow", (s * 1.5, 0, 0), bevel=0.05)
    m.pose = {"Torso": (-3, -8, 0), "Head": (3, 8, 0), "RLeg": (28, 0, 4), "RShin": (-30, 0, 0), "RFoot": (2, 0, 0), "LLeg": (0, 0, -4), "LShin": (-22, 0, 0), "LFoot": (20, 0, 0)}
    m.plant()
    hold_bow(m, "ice", "!sky", string="snow", H=1.9, grip="snow", fletch="ice", head="!sky")
    m.pose.update({"LArm": (30, 0, -16), "LFore": (24, 0, 0), "RArm": (-8, 0, 12), "RFore": (40, 0, 0)})
    return m


def troll_tank():
    m = Model("Troll_Tank", "Troll Tank", scale=1.32)
    troll_body(m, "leather_d", mouth="clench", tusk=0.6)
    h, t = m["Head"], m["Torso"]
    # beast skull helmet with frosted antlers
    h.tube([(5.0, 0.82, 0.8, 0.0, 0.35), (5.3, 0.78, 0.76, 0.0, 0.35), (5.56, 0.5, 0.52, 0.04, 0.35)], "bone")
    h.taper((0, 5.0, -0.98), (0.56, 0.5), (0.8, 0.4), 0.42, "bone", (-10, 0, 0), 0.08, (0, 0.16))
    for s in SIDES:
        h.box((s * 0.27, 5.24, -1.05), (0.2, 0.16, 0.2), "ink", (0, 0, s * 16), 0.02)
        h.path([(s * 0.6, 5.32, 0.05), (s * 1.1, 5.6, 0.05), (s * 1.35, 6.1, 0.0), (s * 1.25, 6.6, -0.05)], [0.17, 0.15, 0.12, 0], "bone_d", 6)
        h.path([(s * 1.08, 5.58, 0.05), (s * 1.6, 5.74, -0.05), (s * 1.8, 6.05, -0.1)], [0.12, 0.1, 0], "bone_d", 6)
        h.path([(s * 1.32, 6.0, 0.0), (s * 1.62, 6.3, 0.05)], [0.1, 0], "bone_d", 6)
        h.path([(s * 0.85, 5.46, 0.05), (s * 0.86, 5.95, -0.1)], [0.1, 0], "bone_d", 6)
    t.tube([(2.3, 1.14, 0.76, -0.04, 0.35), (2.8, 1.18, 0.84, -0.08, 0.35), (3.6, 1.1, 0.7, -0.02, 0.35)], "troll")  # belly
    t.tube([(2.0, 1.17, 0.78, -0.04, 0.35), (2.4, 1.2, 0.82, -0.05, 0.35)], "leather", bevel=0.03)
    t.taper((0, 2.0, -0.92), (0.6, 0.12), (0.6, 0.12), 0.44, "bone", bevel=0.05)
    shaggy(t, 4.02, w=1.12, L=0.9, rz=0.74)
    for i, x in enumerate((-0.8, -0.28, 0.28, 0.8)):
        t.taper((x, 2.06, -0.72 if abs(x) < 0.5 else -0.6), (0.58, 0.2), (0.2, 0.1), 0.86 - 0.14 * (i in (0, 3)), "snow" if i % 2 else "ice_l", (178, 0, 0), 0.05)
    for s, a in ((1, "RArm"), (-1, "LArm")):
        m[a].box((s * 1.58, 2.7, 0), (1.18, 1.5, 1.16), "troll", bevel=0.12)
        for y in (2.5, 2.9):
            m[a].tube([(y - 0.12, 0.65, 0.64, 0, 0.3), (y + 0.12, 0.65, 0.64, 0, 0.3)], "leather", (s * 1.58, 0, 0), bevel=0.03)
        m[a].rock((s * 1.62, 3.85, 0), (1.4, 0.75, 1.4), "ice_d", 21 + s)
        for x, z, L in ((1.7, 0, 0.95), (1.35, 0.3, 0.6), (1.95, -0.3, 0.7), (1.5, -0.42, 0.5)):
            m[a].crystal((s * x, 4.0, z), (s * (x + 0.25), 4.15 + L, z * 1.3), 0.22, "ice" if L < 0.9 else "!sky", 6)
    g = m["LArm"]  # slab of ice for a shield
    with g.at((-1.6, 2.5, -1.05)):
        o = [(-0.95, 1.55), (-0.1, 1.95), (1.05, 1.35), (1.2, -0.95), (0.35, -1.95), (-1.05, -1.25)]
        g.prism((0, 0, 0), o, 0.36, "ice_d", bevel=0.09)
        g.prism((0, 0, -0.2), [(-0.8, 1.35), (-0.08, 1.7), (0.3, -0.1), (-0.9, -1.0)], 0.2, "ice_l", bevel=0.05)
        g.prism((0, 0, -0.18), [(0.04, 1.68), (0.88, 1.2), (1.0, -0.8), (0.4, -0.12)], 0.2, "ice", bevel=0.05)
        g.prism((0, 0, -0.17), [(-0.86, -1.12), (0.32, -0.22), (0.98, -0.92), (0.3, -1.7)], 0.2, "ice", bevel=0.05)
        g.beam((-1.1, 0.45, -0.3), (1.18, 0.6, -0.3), 0.22, "leather_d", 0.14)
        g.beam((-1.1, -0.72, -0.3), (1.2, -0.62, -0.3), 0.22, "leather_d", 0.14)
        for i, (x, y) in enumerate(((-0.5, 1.75), (0.2, 1.65), (0.75, 1.2))):
            g.crystal((x, y, 0), (x * 1.3, y + 0.6 + 0.12 * (i == 1), 0), 0.2, "!sky", 5, 0.3)
    with in_hand(m):  # stone hammer
        g = m["RArm"]
        g.cyl((0, 0.7, 0), 0.14, 2.8, "wood_d", segs=8)
        g.rock((0, 2.1, 0), (1.7, 0.95, 0.95), "stone", 8)
        g.box((0, 2.1, 0), (0.34, 1.02, 1.02), "leather_d", bevel=0.05)
        g.rock((0.1, 2.56, 0), (1.3, 0.3, 0.8), "snow", 9)
    m.pose = {"Torso": (-6, 0, 0), "Head": (4, 0, 0), "RArm": (4, 0, 20), "RFore": (38, 0, 0), "LArm": (-10, 0, -14), "LFore": (22, 0, 0), "RLeg": (24, 0, 6), "RShin": (-36, 0, 0), "RFoot": (12, 0, 0), "LLeg": (18, 0, -6), "LShin": (-34, 0, 0), "LFoot": (16, 0, 0)}
    m.plant()
    return m


# -- Magma Golems: blocks of basalt held together by the lava between them --------------------

def golem_body(m, k=1.0, mouth=True, horn=None):
    h, t = m["Head"], m["Torso"]
    t.rock((0, 3.45, 0), (2.3 * k, 1.3, 1.4 * k), "basalt", 2, cut=0.22)
    t.rock((0, 2.3, 0), (1.5, 0.8, 1.0), "basalt_d", 3, cut=0.22)
    t.box((0, 2.75, 0), (1.3, 0.5, 0.8), "!lava", bevel=0.1)
    t.lathe((0, 3.45, -0.62 * k), [(0.44, -0.1), (0.44, 0.1), (0.3, 0.16)], "basalt_d", 8, (-90, 0, 0), turn=0.5)
    t.lathe((0, 3.45, -0.72 * k), [(0.3, 0), (0.22, 0.12), (0, 0.16)], "!lava_l", 6, (-90, 0, 0))
    for s in SIDES:  # cracks running from the core
        for y0, x1, y1 in ((0.2, 0.86, 0.42), (-0.15, 0.8, -0.4)):
            t.path([(s * 0.4, 3.45 + y0, -0.7 * k), (s * 0.6, 3.45 + y0 + 0.02, -0.715 * k), (s * x1, 3.45 + y1, -0.68 * k)], [0.06, 0.05, 0.02], "!lava", 4)
    h.box((0, 4.14, 0), (0.7, 0.3, 0.6), "!lava", bevel=0.06)
    h.tube([(4.18, 0.62, 0.56, -0.05, 0.25), (4.45, 0.72, 0.62, -0.05, 0.25), (5.0, 0.7, 0.6, 0, 0.25), (5.22, 0.5, 0.46, 0.02, 0.25)], "basalt", bevel=0.05)
    f = Face(h, r=0, flat=-0.66)
    for s in SIDES:
        f.pill(s * 0.27, 0.72, 0.17, 0.26, "!lava_l", cut=0.55)
    f.jagged(w=0.34, v=0.38, h=0.12, n=5, color="!lava", bend=0.5 if mouth else -0.6)
    h.prism((0, 4.95, -0.66), mirror([(0, 0.0), (0.3, 0.14), (0.66, 0.16), (0.62, -0.02), (0.2, -0.08), (0, -0.16)]), 0.2, "basalt_l", bevel=0.04)
    for s, a, l in ((1, "RArm", "RLeg"), (-1, "LArm", "LLeg")):
        g = m[a]
        g.box((s * 1.55, 3.1, 0), (0.5, 1.7, 0.5), "!lava", bevel=0.08)
        g.rock((s * 1.6, 3.65, 0), (1.15 * k, 0.95, 1.15 * k), "basalt_l", 5 + s, cut=0.24)
        g.rock((s * 1.58, 2.5, 0), (1.15, 1.05, 1.15), "basalt", 8 + s, cut=0.22)
        g.path([(s * 1.3, 2.85, -0.59), (s * 1.5, 2.6, -0.61), (s * 1.42, 2.4, -0.61), (s * 1.62, 2.16, -0.57)], [0.03, 0.055, 0.05, 0.02], "!lava", 4)
        g = m[l]
        g.box((s * 0.55, 1.2, 0), (0.46, 1.3, 0.46), "!lava", bevel=0.08)
        g.rock((s * 0.55, 1.65, 0), (0.95, 0.66, 0.95), "basalt_l", 12 + s, cut=0.22)
        g.rock((s * 0.58, 0.52, -0.08), (1.1, 1.05, 1.25), "basalt", 15 + s, cut=0.2)


def golem_sword():
    m = Model("Golem_Sword", "Golem Sword", scale=1.1)
    golem_body(m)
    for i, (x, z, L) in enumerate(((-0.35, 0, 0.45), (0, 0.05, 0.7), (0.35, 0, 0.45))):
        m["Head"].crystal((x, 5.05, z), (x * 1.5, 5.2 + L, z + 0.1), 0.2, "basalt_l" if i != 1 else "!lava", 5, 0.3)
    with in_hand(m):  # cracked obsidian blade
        g = m["RArm"]
        g.cyl((0, -0.05, 0), 0.15, 1.0, "basalt_d", segs=6)
        g.rock((0, 0.55, 0), (1.2, 0.36, 0.5), "basalt_l", 3)
        o = [(-0.32, 0.65), (0.32, 0.65), (0.46, 1.5), (0.36, 2.5), (0.05, 3.4), (-0.42, 2.7), (-0.32, 1.6)]
        g.prism((0, 0, 0), o, 0.2, "basalt_d", bevel=0.06)
        for z in (-0.11, 0.11):
            g.path([(0, 0.8, z), (0.14, 1.3, z), (-0.1, 1.75, z), (0.12, 2.3, z), (-0.02, 2.9, z)], [0.09, 0.08, 0.09, 0.07, 0.01], "!lava", 4)
    m.pose = {"RArm": (34, 0, 14), "LArm": (-8, 0, -14), "RLeg": (-6, 0, 2), "LLeg": (6, 0, -2)}
    return m


def golem_archer():
    m = Model("Golem_Archer", "Golem Archer", scale=1.04)
    golem_body(m, 0.92, mouth=False)
    h, t = m["Head"], m["Torso"]
    for s in SIDES:
        h.path([(s * 0.55, 5.0, 0.05), (s * 0.95, 5.2, 0.1), (s * 1.05, 5.7, 0.0)], [0.2, 0.16, 0], "basalt_l", 5)
        h.path([(s * 1.0, 5.45, 0.05), (s * 1.06, 5.85, -0.05)], [0.1, 0], "!lava", 5)
    with t.at((0.35, 3.6, 0.95), (0, 0, -22)):  # a hollow rock full of burning bolts
        t.lathe((0, 0, 0), [(0.36, -0.8), (0.46, 0.0), (0.42, 0.7)], "basalt_l", 6)
        t.cyl((0, 0.7, 0), 0.32, 0.06, "!lava", segs=6, bevel=0)
        for x, z in ((-0.15, 0.1), (0.16, 0.08), (0.0, -0.14)):
            t.path([(x, 0.6, z), (x * 1.3, 1.35, z)], [0.06, 0.05], "basalt_d", 5)
            t.crystal((x * 1.3, 1.25, z), (x * 1.4, 1.65, z), 0.12, "!lava_l", 5, 0.4)
    m.pose = {"RLeg": (6, 0, 0), "LLeg": (-6, 0, 0)}
    hold_bow(m, "basalt_l", "!lava", string="!lava_l", H=1.9, grip="basalt_d", fletch="orange", head="!lava_l")
    return m


def golem_tank():
    m = Model("Golem_Tank", "Golem Tank", scale=1.35)
    golem_body(m, 1.12)
    h, t = m["Head"], m["Torso"]
    for s in SIDES:
        h.path([(s * 0.6, 4.95, 0.0), (s * 1.0, 5.05, -0.15), (s * 1.12, 5.5, -0.35)], [0.22, 0.18, 0], "basalt_l", 6)
    for s, a in ((1, "RArm"), (-1, "LArm")):  # a small volcano on each shoulder
        g = m[a]
        g.lathe((s * 1.72, 3.75, 0), [(0.98, -0.1), (0.8, 0.3), (0.42, 0.95), (0.34, 0.95), (0.3, 0.82)], "basalt", 7)
        g.cyl((s * 1.72, 4.62, 0), 0.34, 0.1, "!lava_l", segs=7, bevel=0)
        for i, ang in enumerate((-100, -40, 160)):
            r = math.radians(ang)
            d = Vector((math.cos(r), 0, math.sin(r)))
            c = Vector((s * 1.72, 0, 0))
            g.path([c + d * 0.4 + Vector((0, 4.7, 0)), c + d * 0.66 + Vector((0, 4.3, 0)), c + d * (0.9 - 0.04 * i) + Vector((0, 3.96, 0))], [0.1, 0.11, 0.07], "!lava", 5)
    for x, L in ((-0.6, 0.55), (0, 0.8), (0.6, 0.55)):
        t.crystal((x, 3.6, 0.6), (x * 1.3, 4.0 + L, 1.2), 0.32, "basalt_l", 5, 0.3)
    g = m["LArm"]  # slab of cooled crust
    with g.at((-1.75, 2.5, -1.15)):
        o = [(-0.8, 1.75), (0.7, 1.85), (1.15, 1.0), (1.05, -0.8), (0.5, -1.75), (-0.5, -1.8), (-1.1, -0.9), (-1.2, 0.8)]
        g.prism((0, 0, 0.08), grow(o, 0.95), 0.2, "!lava", bevel=0.04)
        for poly, c in ((((-0.8, 1.75), (0.0, 1.8), (0.08, 0.75), (-0.5, 0.3), (-1.18, 0.75)), "basalt"), (((0.12, 1.82), (0.7, 1.85), (1.15, 1.0), (1.1, 0.25), (0.2, 0.7)), "basalt_l"),
                        (((-1.16, 0.6), (-0.52, 0.16), (-0.3, -0.7), (-0.98, -1.05), (-1.12, -0.85)), "basalt_l"), (((-0.4, 0.18), (0.14, 0.58), (1.08, 0.1), (1.04, -0.6), (0.2, -0.9), (-0.18, -0.7)), "basalt"),
                        (((-0.92, -1.18), (-0.24, -0.84), (0.14, -1.02), (0.05, -1.78), (-0.5, -1.8)), "basalt"), (((0.26, -1.04), (1.0, -0.76), (0.5, -1.75), (0.18, -1.77)), "basalt_l")):
            g.prism((0, 0, -0.08), list(poly), 0.32, c, bevel=0.06)
    with in_hand(m):  # hammer of basalt columns
        g = m["RArm"]
        g.cyl((0, 0.6, 0), 0.17, 2.6, "basalt_l", segs=6)
        g.cyl((0, 2.1, 0), 0.62, 1.7, "basalt_d", (0, 0, 90), 6)
        g.cyl((0, 2.1, 0), 0.65, 0.22, "!lava", (0, 0, 90), 6, bevel=0)
        for s in SIDES:
            g.cyl((s * 0.72, 2.1, 0), 0.7, 0.34, "basalt", (0, 0, 90), 6)
    m.pose = {"RArm": (30, 0, 20), "LArm": (6, 0, -12), "RLeg": (0, 0, 4), "LLeg": (0, 0, -4)}
    return m


# -- Dark Knights: black plate, violet cloth, red eyes in the dark of the helmet --------------

def dark_body(m, plate="night_l"):
    body(m, "ink", "night", "night", "night")
    t = m["Torso"]
    t.tube([(2.4, 1.02, 0.6, 0, 0.3), (3.1, 1.1, 0.74, -0.05, 0.3), (3.72, 1.08, 0.68, -0.02, 0.3), (4.06, 0.8, 0.54, 0, 0.3)], plate)
    t.prism((0, 3.3, -0.76), mirror([(0, 0.62), (0.7, 0.56), (0.76, 0.1), (0.3, -0.2), (0, -0.72)]), 0.12, "night", bevel=0.04)
    t.prism((0, 3.36, -0.84), mirror([(0, 0.34), (0.16, 0.0), (0, -0.4)]), 0.1, "!crimson", bevel=0)
    belt(t, "ink", "steel_d", 2.22, 1.06)
    for s, l in ((1, "RLeg"), (-1, "LLeg")):
        greave(m[l], s, plate, "steel_d", "steel_d")
        boot(m[l], s, "night", "ink", 0.56)
        t.prism((s * 0.72, 1.76, -0.58), [(-0.34, 0.34), (0.34, 0.34), (0.38, -0.26), (0, -0.5), (-0.34, -0.26)], 0.14, plate, (6, s * -10, 0), 0.04)


def dark_eyes(h, flat=None, mouth=True):
    f = Face(h, r=0.635)
    for s in SIDES:
        f.pill(s * 0.21, 0.66, 0.17, 0.24, "!crimson", cut=0.6)
    if mouth:
        f.jagged(w=0.27, v=0.32, h=0.1, n=5, color="!crimson", bend=0.7)


def dark_sword():
    m = Model("Dark_Sword", "Dark Knight Sword", scale=1.08)
    dark_body(m)
    h, t = m["Head"], m["Torso"]
    dark_eyes(h)
    h.tube([(4.98, 0.76, 0.78, 0.02, 0.5), (5.22, 0.76, 0.78, 0.02, 0.5), (5.48, 0.54, 0.58, 0.04, 0.5), (5.6, 0.28, 0.3, 0.05, 0.5)], "night_l")
    h.tube([(4.1, 0.74, 0.38, 0.36, 0.45), (5.0, 0.76, 0.4, 0.36, 0.45)], "night_l")
    for s in SIDES:
        h.prism((s * 0.7, 4.56, -0.2), [(-0.4, 0.45), (0.4, 0.45), (0.56, -0.3), (0.3, -0.62), (-0.4, -0.4)], 0.15, "night", (0, 90, 0), 0.04)
        h.path([(s * 0.66, 5.2, 0), (s * 1.1, 5.3, 0), (s * 1.3, 5.75, -0.05), (s * 1.18, 6.25, -0.15)], [0.2, 0.18, 0.13, 0], "steel_d", 6)
    h.prism((0, 5.06, -0.84), mirror([(0, 0.44), (0.18, 0.1), (0.7, 0.12), (0.62, -0.08), (0, -0.24)]), 0.14, "steel_d", bevel=0.03)
    cape(t, "purple_d", ragged=5, low=0.7)
    for s, a in ((1, "RArm"), (-1, "LArm")):
        pauldron(m[a], s, "night_l", "purple", 0.82, 2)
        m[a].crystal((s * 1.85, 3.95, 0), (s * 2.35, 4.6, 0), 0.18, "steel_d", 5, 0.2)
        bracer(m[a], s, "night_l", "purple")
    with in_hand(m):
        g = m["RArm"]
        sword(g, "night_l", "steel_d", "purple_d", 3.5, 0.32, glow="!crimson")
        for s in SIDES:
            g.path([(s * 0.5, 0.5, 0), (s * 0.8, 0.7, 0), (s * 0.85, 1.15, 0)], [0.13, 0.11, 0], "steel_d", 5)
    m.pose = {"RArm": (32, 0, 14), "LArm": (-6, 0, -14), "RLeg": (-8, 0, 0), "LLeg": (8, 0, 0)}
    return m


def dark_archer():
    m = Model("Dark_Archer", "Dark Knight Archer")
    dark_body(m)
    h, t = m["Head"], m["Torso"]
    dark_eyes(h, mouth=False)
    # steel mask over the mouth, deep violet hood
    h.tube([(3.98, 0.64, 0.66, 0, 0.5), (4.4, 0.66, 0.7, -0.02, 0.5)], "steel_d")
    for x in (-0.2, 0, 0.2):
        h.box((x, 4.2, -0.72), (0.07, 0.24, 0.05), "ink", bevel=0)
    h.tube([(4.98, 0.82, 0.86, 0.0, 0.45), (5.22, 0.78, 0.82, 0.04, 0.45), (5.5, 0.52, 0.6, 0.14, 0.45), (5.74, 0.22, 0.3, 0.4, 0.45), (5.84, 0.05, 0.08, 0.62, 0.45)], "purple")
    h.tube([(3.9, 0.88, 0.5, 0.36, 0.45), (5.0, 0.82, 0.48, 0.38, 0.45)], "purple")
    for s in SIDES:
        h.prism((s * 0.74, 4.5, -0.26), [(-0.44, 0.52), (0.42, 0.52), (0.4, -0.56), (-0.2, -0.5), (-0.54, 0.0)], 0.2, "purple", (0, 90, 0), 0.05)
    h.prism((0, 5.12, -0.86), mirror([(0, 0.2), (0.5, 0.16), (0.78, -0.1), (0.68, -0.2), (0, -0.12)]), 0.16, "purple_l", (6, 0, 0), 0.03)
    cape(t, "purple", ragged=4, low=1.3, w=0.85, z=0.6)
    quiver(t, "night_l", "steel_d", ("purple_l", "crimson", "purple_l"), (0.35, 3.4, 1.0))
    for s, a in ((1, "RArm"), (-1, "LArm")):
        pauldron(m[a], s, "night_l", "purple", 0.68, 1)
        bracer(m[a], s, "night_l", "purple")
    m.pose = {"RLeg": (7, 0, 0), "LLeg": (-7, 0, 0)}
    hold_bow(m, "night_l", "steel_d", string="!crimson", H=1.9, grip="purple_d", fletch="purple_l", head="!crimson")
    return m


def dark_tank():
    m = Model("Dark_Tank", "Dark Knight Tank", scale=1.3)
    dark_body(m, "night_l")
    h, t = m["Head"], m["Torso"]
    # closed great helm, a crown of spikes, only the eyes and a grille show
    h.tube([(3.98, 0.7, 0.72, -0.02, 0.35), (4.4, 0.8, 0.82, -0.02, 0.35), (5.2, 0.8, 0.8, 0, 0.35), (5.42, 0.56, 0.58, 0.02, 0.35)], "night_l", bevel=0.03)
    h.box((0, 4.72, -0.82), (1.2, 0.34, 0.08), "ink", bevel=0.02)
    f = Face(h, r=0, flat=-0.87)
    for s in SIDES:
        f.pill(s * 0.28, 0.7, 0.2, 0.24, "!crimson", cut=0.5)
    h.prism((0, 4.6, -0.88), mirror([(0, 0.5), (0.1, 0.4), (0.09, -0.4), (0, -0.62)]), 0.12, "steel_d", bevel=0.03)
    for x in (-0.42, -0.25, 0.25, 0.42):
        h.box((x, 4.28, -0.83), (0.08, 0.3, 0.06), "ink", bevel=0)
    for i in range(8):
        a = 2 * math.pi * (i + 0.5) / 8
        h.crystal((math.cos(a) * 0.7, 5.2, math.sin(a) * 0.7), (math.cos(a) * 0.86, 5.78, math.sin(a) * 0.86), 0.15, "steel_d", 4, 0.25)
    h.tube([(5.08, 0.86, 0.86, 0, 0.35), (5.26, 0.86, 0.86, 0, 0.35)], "steel_d")
    t.tube([(2.4, 1.14, 0.76, 0, 0.3), (3.1, 1.26, 0.94, -0.06, 0.3), (3.8, 1.2, 0.84, -0.03, 0.3), (4.14, 0.86, 0.6, 0, 0.3)], "night_l")
    t.prism((0, 3.4, -1.0), mirror([(0, 0.5), (0.7, 0.54), (0.84, 0.0), (0.4, -0.5), (0, -0.7)]), 0.14, "night", bevel=0.05)
    t.prism((0, 3.42, -1.09), mirror([(0, 0.4), (0.18, 0.0), (0, -0.48)]), 0.1, "!crimson")
    cape(t, "purple_d", ragged=5, low=0.6, w=1.05, z=0.8)
    for s, a in ((1, "RArm"), (-1, "LArm")):
        pauldron(m[a], s, "night_l", "purple", 1.0, 3, 3.75)
        for z, L in ((-0.45, 0.55), (0, 0.8), (0.45, 0.55)):
            m[a].crystal((s * 1.95, 4.05, z), (s * 2.5, 4.3 + L, z * 1.3), 0.18, "steel_d", 5, 0.2)
        bracer(m[a], s, "night_l", "purple", 2.2, 3.0)
    g = m["LArm"]  # tower shield with a horned face
    with g.at((-1.75, 2.5, -1.1)):
        o = mirror([(0, 1.7), (0.5, 1.85), (1.1, 2.15), (1.15, -0.9), (0.6, -1.7), (0, -2.15)])
        g.prism((0, 0, 0), o, 0.26, "steel_d", bevel=0.07)
        g.prism((0, -0.02, -0.12), grow(o, 0.86), 0.16, "night", bevel=0.04)
        g.prism((0, 0.1, -0.22), mirror([(0, 0.6), (0.2, 0.5), (0.7, 1.15), (0.62, 0.2), (0.34, -0.5), (0, -1.0)]), 0.12, "purple", bevel=0.03)
        for s in SIDES:
            g.prism((s * 0.28, 0.12, -0.3), [(-0.16 * s, -0.1), (0.2 * s, 0.18), (0.16 * s, -0.08)], 0.08, "!crimson")
        for x in (-0.98, 0.98):
            for y in (1.6, 0.5, -0.6):
                g.stud((x, y, -0.15), 0.09, "steel_l")
    with in_hand(m):  # great axe
        g = m["RArm"]
        g.cyl((0, 0.8, 0), 0.14, 3.4, "purple_d", segs=8)
        for s in SIDES:
            g.prism((0, 2.0, 0), [(s * 0.1, 0.3), (s * 0.6, 0.5), (s * 1.0, 0.85), (s * 1.12, 0.0), (s * 0.95, -0.8), (s * 0.55, -0.4), (s * 0.1, -0.3)], 0.2, "night_l", bevel=0.05)
            g.prism((0, 2.0, 0), [(s * 0.98, 0.88), (s * 1.2, 0.02), (s * 0.93, -0.82), (s * 1.04, 0.0)], 0.12, "steel_l")
        g.crystal((0, 2.2, 0), (0, 3.0, 0), 0.18, "steel_d", 4, 0.3)
        g.stud((0, 2.0, 0), 0.22, "!crimson", h=0.32)
    m.pose = {"RArm": (28, 0, 20), "LArm": (6, 0, -12), "RLeg": (0, 0, 4), "LLeg": (0, 0, -4)}
    return m


GROUPS = {"raiders": (raider_sword, raider_archer, raider_tank), "frost-trolls": (troll_sword, troll_archer, troll_tank),
          "magma-golems": (golem_sword, golem_archer, golem_tank), "dark-knights": (dark_sword, dark_archer, dark_tank)}
GROUND = {"raiders": "grass", "frost-trolls": "snow", "magma-golems": "basalt_l", "dark-knights": "purple_d"}

if __name__ == "__main__":
    for i, name in enumerate(sys.argv[sys.argv.index("--") + 1:] or GROUPS):
        reset()
        sheet(f"{list(GROUPS).index(name) + 2:02d}-enemies-{name}", [f() for f in GROUPS[name]], spacing=[5.6, 5.6, 7.2], size=(1800, 1000), ground=GROUND[name], floor_color=(0.36, 0.30, 0.52) if name == "frost-trolls" else (0.10, 0.30, 0.58))
