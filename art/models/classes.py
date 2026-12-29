"""The five player classes: gear worn over the player's own avatar."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from people import *


def hair(g, color="brown"):
    """The sample avatar's own hair, blocky and swept."""
    g.tube([(4.92, 0.66, 0.66, 0.03, 0.5), (5.2, 0.66, 0.66, 0.02, 0.5), (5.38, 0.48, 0.48, 0.02, 0.5)], color)
    g.tube([(4.5, 0.64, 0.3, 0.4, 0.4), (5.0, 0.66, 0.36, 0.36, 0.4)], color)
    for x, r, w in ((-0.36, 18, 0.42), (0.02, 10, 0.44), (0.38, -14, 0.4)):
        g.taper((x, 5.32, -0.5), (w, 0.36), (w * 0.35, 0.14), 0.42, color, (180, 0, r), 0.04)


def knight():
    m = Model("Class_Knight", "Knight")
    body(m, shirt="navy", pants="navy", sleeve="navy")
    f = Face(m["Head"])
    f.eyes(); f.brows(0.25); f.smile(skew=0.18)
    h = m["Head"]
    # open helmet: dome, cheek plates, brow band, red crest
    h.tube([(4.98, 0.74, 0.76, 0.02, 0.5), (5.2, 0.74, 0.76, 0.02, 0.5), (5.46, 0.56, 0.58, 0.04, 0.5), (5.58, 0.3, 0.32, 0.05, 0.5)], "steel_l")
    h.tube([(4.2, 0.72, 0.36, 0.38, 0.45), (5.0, 0.74, 0.38, 0.38, 0.45)], "steel_l")
    for s in SIDES:
        h.prism((s * 0.68, 4.6, -0.12), [(-0.36, 0.4), (0.3, 0.4), (0.3, -0.42), (-0.1, -0.5), (-0.36, -0.2)], 0.14, "steel", (0, 90, 0), 0.04)
        h.stud((s * 0.77, 4.86, -0.1), 0.11, "gold", (0, 0, 90))
    h.tube([(4.95, 0.79, 0.81, 0.02, 0.5), (5.1, 0.79, 0.81, 0.02, 0.5)], "gold")
    h.prism((0, 5.06, -0.82), mirror([(0, 0.26), (0.16, 0.06), (0, -0.16)]), 0.12, "gold", bevel=0.03)
    h.prism((0, 5.42, 0.1), [(-0.78, 0.1), (-0.62, 0.5), (-0.1, 0.72), (0.52, 0.56), (0.92, 0.0), (1.02, -0.62), (0.7, -0.4), (0.4, 0.0), (0, 0.1)], 0.26, "red", (0, -90, 0), 0.06)
    t = m["Torso"]
    t.tube([(2.45, 1.02, 0.58, 0, 0.25), (3.1, 1.08, 0.68, -0.03, 0.3), (3.7, 1.06, 0.64, -0.01, 0.3), (4.06, 0.8, 0.52, 0, 0.3)], "steel_l")
    t.prism((0, 3.25, -0.71), mirror([(0, 0.62), (0.52, 0.62), (0.52, -0.1), (0.3, -0.46), (0, -0.7)]), 0.12, "blue", bevel=0.03)
    t.prism((0, 3.34, -0.79), mirror([(0, 0.4), (0.1, 0.12), (0.34, 0.06), (0.12, -0.06), (0, -0.44)]), 0.1, "gold", bevel=0.02)
    t.tube([(3.98, 0.7, 0.62, 0, 0.45), (4.16, 0.66, 0.6, 0, 0.45)], "gold")
    belt(t)
    # tabard in front, tassets at the hips
    t.prism((0, 1.62, -0.78), mirror([(0, 0.5), (0.36, 0.5), (0.38, -0.22), (0, -0.46)]), 0.1, "blue", (0, 0, 0), 0.02)
    t.prism((0, 1.24, -0.82), mirror([(0, 0.02), (0.385, 0.26), (0.385, 0.12), (0, -0.12)]), 0.1, "gold")
    for s in SIDES:
        t.prism((s * 0.78, 1.78, -0.54), [(-0.3, 0.32), (0.32, 0.32), (0.36, -0.28), (0, -0.42), (-0.3, -0.28)], 0.14, "steel", (6, s * -14, 0), 0.04)
    cape(t, "red", "gold")
    for s, a, l in ((1, "RArm", "RLeg"), (-1, "LArm", "LLeg")):
        pauldron(m[a], s, "steel_l", "gold")
        bracer(m[a], s, "steel_l", "gold")
        greave(m[l], s, "steel_l", "gold")
        boot(m[l], s, "steel", "gold_d", 0.56)
    with in_hand(m):
        sword(m["RArm"])
    with on_arm(m):
        g = m["LArm"]
        g.prism((0, 0, 0), heater(0.98, 1.2), 0.18, "gold", bevel=0.05)
        g.prism((0, 0, -0.09), grow(heater(0.98, 1.2), 0.86), 0.12, "blue", bevel=0.03)
        g.box((0, 0.02, -0.17), (0.2, 2.02, 0.08), "white", bevel=0.02)
        g.box((0, 0.42, -0.17), (1.62, 0.2, 0.08), "white", bevel=0.02)
        g.cyl((0, 0.42, -0.22), 0.27, 0.16, "gold", (90, 0, 0), 8)
    m.pose = {"RArm": (30, 0, 10), "LArm": (14, 0, -20), "RLeg": (-7, 0, 0), "LLeg": (9, 0, 0)}
    return m


def steel_guard():
    m = Model("Class_SteelGuard", "Steel Guard")
    body(m, shirt="iron", pants="iron", sleeve="iron")
    f = Face(m["Head"])
    f.eyes(cut=0.5, shine=True); f.brows(0.4, v=0.86); f.smile(w=0.16, bend=0.6)
    h = m["Head"]
    # square bucket helmet with a wide window for the face
    h.tube([(4.98, 0.84, 0.82, 0.02, 0.3), (5.42, 0.84, 0.82, 0.02, 0.3), (5.6, 0.62, 0.62, 0.02, 0.3)], "steel", bevel=0.02)
    h.tube([(4.02, 0.84, 0.44, 0.4, 0.4), (5.0, 0.84, 0.44, 0.4, 0.4)], "steel")
    for s in SIDES:
        h.box((s * 0.71, 4.5, -0.36), (0.28, 1.0, 0.94), "steel", bevel=0.07)
        h.box((s * 0.68, 4.5, -0.84), (0.2, 0.96, 0.08), "yellow", bevel=0.02)
        h.stud((s * 0.86, 4.5, -0.2), 0.16, "yellow", (0, 0, 90))
    h.box((0, 4.1, -0.76), (1.5, 0.3, 0.26), "steel_d", bevel=0.05)
    for x in (-0.36, -0.12, 0.12, 0.36):
        h.box((x, 4.1, -0.9), (0.09, 0.17, 0.05), "ink", bevel=0)
    h.box((0, 5.1, -0.82), (1.66, 0.24, 0.14), "yellow", bevel=0.04)
    h.box((0, 5.46, 0.02), (0.24, 0.42, 1.5), "yellow", bevel=0.06)
    t = m["Torso"]
    t.tube([(2.3, 1.1, 0.68, 0, 0.3), (3.0, 1.24, 0.9, -0.06, 0.3), (3.7, 1.22, 0.86, -0.04, 0.3), (4.14, 0.9, 0.62, 0, 0.3)], "steel")
    t.tube([(2.42, 1.16, 0.77, -0.01, 0.3), (2.64, 1.2, 0.84, -0.03, 0.3)], "yellow")
    t.prism((0, 3.4, -0.98), mirror([(0, 0.44), (0.72, 0.52), (0.82, 0.06), (0.46, -0.42), (0, -0.5)]), 0.14, "steel_l", bevel=0.05)
    t.prism((0, 3.42, -1.07), mirror([(0, 0.02), (0.46, 0.3), (0.46, 0.06), (0, -0.24)]), 0.08, "yellow", bevel=0.02)
    for x, y in ((0.98, 2.95), (-0.98, 2.95), (0.98, 3.6), (-0.98, 3.6)):
        t.stud((x, y, -0.9), 0.09, "steel_l", (90, 0, 0), 0.14)
    t.box((0, 3.4, 0.98), (1.5, 1.4, 0.34), "steel_d", bevel=0.1)
    for y in (3.05, 3.4, 3.75):
        t.box((0, y, 1.16), (1.1, 0.14, 0.08), "yellow", bevel=0.02)
    belt(t, "ink", "yellow", 2.12, 1.1)
    for s, a, l in ((1, "RArm", "RLeg"), (-1, "LArm", "LLeg")):
        g = m[a]
        with g.at((s * 1.68, 3.72, 0), (0, 0, -s * 8)):
            g.box((0, 0, 0), (1.44, 0.96, 1.56), "steel", bevel=0.2)
            g.box((0, -0.42, 0), (1.54, 0.2, 1.66), "yellow", bevel=0.06)
            g.box((0, 0.52, 0), (0.92, 0.16, 1.0), "steel_l", bevel=0.05)
            for z in (-0.5, 0.5):
                g.stud((s * 0.74, 0.1, z), 0.11, "steel_l", (0, 0, 90))
        g.tube([(2.02, 0.66, 0.66, 0, 0.3), (2.98, 0.72, 0.72, 0, 0.3)], "steel_d", (s * 1.5, 0, 0), bevel=0.03)
        g.tube([(2.4, 0.74, 0.74, 0, 0.3), (2.62, 0.76, 0.76, 0, 0.3)], "yellow", (s * 1.5, 0, 0))
        g = m[l]
        g.tube([(0.5, 0.6, 0.62, 0, 0.3), (1.42, 0.62, 0.66, -0.02, 0.3)], "steel", (s * 0.54, 0, 0))
        g.box((s * 0.54, 1.3, -0.7), (0.66, 0.5, 0.2), "yellow", bevel=0.07)
        boot(g, s, "steel_d", "ink", 0.6)
    g = m["LArm"]  # tower shield with a window to look through
    with g.at((-1.35, 2.55, -0.95)):
        o = mirror([(0, 1.95), (0.9, 1.8), (1.12, 1.4), (1.12, -1.5), (0.8, -1.85), (0, -1.95)])
        g.prism((0, 0, 0), o, 0.26, "steel_d", bevel=0.07)
        g.prism((0, 0, -0.13), grow(o, 0.86), 0.14, "steel_l", bevel=0.04)
        g.box((0, 1.05, -0.2), (1.2, 0.26, 0.1), "ink", bevel=0.02)
        for y in (0.2, -0.45, -1.1):
            g.prism((0, y, -0.22), mirror([(0, 0.0), (0.82, 0.42), (0.82, 0.12), (0, -0.3)]), 0.1, "yellow", bevel=0.02)
        for x in (-0.98, 0.98):
            for y in (1.3, 0.4, -0.5, -1.4):
                g.stud((x, y, -0.15), 0.08, "steel_l")
    with in_hand(m):  # mace
        g = m["RArm"]
        g.cyl((0, 0.5, 0), 0.13, 2.2, "ink", segs=8)
        g.cyl((0, 1.9, 0), 0.4, 0.8, "steel", segs=8)
        for i in range(4):
            g.box((0, 1.9, 0), (1.24, 0.6, 0.16), "yellow", (0, i * 45, 0), 0.05)
        g.cyl((0, 2.38, 0), 0.18, 0.22, "steel_l", segs=8)
    m.pose = {"RArm": (30, 0, 12), "LArm": (6, 0, 0), "RLeg": (0, 0, 3), "LLeg": (0, 0, -3)}
    return m


def forest_hood():
    m = Model("Class_ForestHood", "Forest Hood")
    body(m, shirt="green_d", pants="brown_d", sleeve="green_l")
    f = Face(m["Head"])
    f.eyes(); f.brows(-0.1, v=0.94, w=0.05); f.smile(w=0.2, skew=0.3, bend=1.4)
    h = m["Head"]
    # hood: a pointed cowl open at the front
    h.tube([(4.98, 0.8, 0.8, 0.03, 0.45), (5.22, 0.76, 0.78, 0.06, 0.45), (5.5, 0.5, 0.56, 0.16, 0.45), (5.8, 0.2, 0.26, 0.42, 0.45), (6.0, 0.05, 0.08, 0.72, 0.45)], "green")
    h.tube([(3.95, 0.86, 0.5, 0.36, 0.45), (5.0, 0.8, 0.46, 0.38, 0.45)], "green")
    for s in SIDES:
        h.prism((s * 0.7, 4.5, -0.24), [(-0.42, 0.52), (0.4, 0.52), (0.4, -0.56), (-0.2, -0.5), (-0.52, 0.0)], 0.2, "green", (0, 90, 0), 0.05)
    h.prism((0, 5.06, -0.78), mirror([(0, 0.2), (0.4, 0.14), (0.72, -0.12), (0.62, -0.18), (0, -0.14)]), 0.16, "green_l", (8, 0, 0), 0.04)
    h.path([(0.62, 5.22, 0.0), (0.82, 5.7, 0.2), (0.8, 6.3, 0.55)], [0.05, 0.16, 0], "red", 4, flat=0.3)
    t = m["Torso"]
    t.tube([(2.3, 1.05, 0.56, 0, 0.2), (3.0, 1.06, 0.6, -0.01, 0.25), (3.7, 1.04, 0.57, 0, 0.25)], "leather")
    t.beam((0.9, 3.95, -0.56), (-0.95, 2.4, -0.66), 0.14, "leather_d", 0.32)
    t.box((-0.02, 3.17, -0.68), (0.36, 0.36, 0.1), "gold", (0, 0, 40), 0.04)
    for y in (2.6, 2.85):
        t.box((0.4, y, -0.62), (0.5, 0.07, 0.06), "tan", (0, 0, 0), 0)
    # leaf mantle: two rows of big pointed leaves
    for row, (n, y, r, L, col) in enumerate(((11, 3.86, 0.98, 0.85, "green_d"), (9, 4.04, 0.72, 0.8, "green"))):
        for i in range(n):
            a = 2 * math.pi * (i + 0.5 * row) / n
            with t.at((math.cos(a) * r * 1.12, y, math.sin(a) * r * 0.72), (0, -math.degrees(a) - 90, 0)):
                t.prism((0, 0, 0), mirror([(0, 0.12), (0.26, 0.0), (0.3, -L * 0.45), (0, -L)]), 0.09, col, (24, 0, 0), 0.02)
    t.lathe((0, 3.94, 0), [(0.92, 0), (0.8, 0.16), (0.6, 0.24)], "green", 10)
    t.prism((0, 3.94, -0.74), mirror([(0, 0.2), (0.17, 0.02), (0, -0.24)]), 0.12, "gold", bevel=0.03)
    belt(t, "leather_d", "gold")
    t.box((-0.8, 1.98, -0.6), (0.46, 0.5, 0.3), "leather", bevel=0.07)
    t.box((-0.8, 2.1, -0.76), (0.48, 0.24, 0.06), "leather_d", bevel=0.02)
    for s in SIDES:
        t.prism((s * 0.55, 1.7, -0.56), mirror([(0, 0.34), (0.42, 0.34), (0.36, -0.2), (0, -0.44)]), 0.1, "green", (5, 0, 0), 0.03)
        t.prism((s * 0.55, 1.7, 0.56), mirror([(0, 0.34), (0.42, 0.34), (0.36, -0.2), (0, -0.44)]), 0.1, "green", (-5, 0, 0), 0.03)
    quiver(t, "leather", "gold", ("red", "yellow", "white"), (0.3, 3.3, 0.95))
    for s, a, l in ((1, "RArm", "RLeg"), (-1, "LArm", "LLeg")):
        bracer(m[a], s, "leather", "leather_d", 2.25, 2.85)
        boot(m[l], s, "leather", "leather_d", 1.05, "green_l")
    m.pose = {"RLeg": (-8, 0, 0), "LLeg": (8, 0, 0)}
    hold_bow(m, "wood", "gold")
    return m


def mountain_man():
    m = Model("Class_MountainMan", "Mountain Man", scale=1.45)
    body(m, shirt="skin", pants="brown")
    f = Face(m["Head"])
    f.eyes(v=0.7, h=0.22); f.brows(0.2, v=0.89, w=0.08, color="red_d")
    h = m["Head"]
    # flat-cut ginger hair and a braided block beard with a grin in it
    hair(h, "orange")
    h.tube([(4.0, 0.44, 0.24, -0.5, 0.4), (4.26, 0.64, 0.4, -0.36, 0.4), (4.52, 0.66, 0.34, -0.34, 0.4)], "orange")
    h.taper((0, 4.06, -0.56), (0.7, 0.32), (0.36, 0.22), 0.62, "orange", (180, 0, 0), 0.06)
    h.box((0, 3.52, -0.56), (0.42, 0.14, 0.3), "gold", bevel=0.03)
    for s in SIDES:
        h.box((s * 0.65, 4.62, -0.04), (0.14, 0.6, 0.4), "orange", bevel=0.04)
        h.path([(s * 0.42, 4.12, -0.62), (s * 0.5, 3.72, -0.72), (s * 0.44, 3.4, -0.72)], [0.12, 0.12, 0.08], "orange", 6)
        h.cyl((s * 0.46, 3.5, -0.72), 0.13, 0.1, "gold", segs=8)
    f2 = Face(h, r=0.0, flat=-0.715)
    f2.grin(w=0.2, v=0.42, h=0.13, tongue=False)
    t = m["Torso"]
    # fur vest left open, rope belt
    for s in SIDES:
        t.tube([(2.3, 0.4, 0.6, 0, 0.25), (3.1, 0.38, 0.64, 0, 0.25), (4.05, 0.42, 0.6, 0, 0.25)], "leather", (s * 0.68, 0, 0))
        t.box((s * 0.34, 3.12, -0.66), (0.34, 1.66, 0.24), "cream", (0, 0, s * 3), 0.08)
    t.box((0, 3.2, 0.62), (1.7, 1.6, 0.14), "leather", bevel=0.05)
    t.tube([(3.84, 0.98, 0.74, 0.03, 0.4), (4.0, 1.02, 0.78, 0.03, 0.4), (4.2, 0.84, 0.64, 0.06, 0.4)], "cream", bevel=0.04)
    for y in (2.1, 2.26):
        t.tube([(y - 0.08, 1.08, 0.6, 0, 0.3), (y + 0.08, 1.08, 0.6, 0, 0.3)], "straw", bevel=0.03)
    t.rock((0.28, 2.16, -0.68), (0.42, 0.42, 0.24), "stone", 4)
    for i, x in enumerate((-0.7, -0.24, 0.24, 0.7)):
        for z, r in ((-0.6, 176), (0.6, 184)):
            t.taper((x, 2.04, z), (0.5, 0.18), (0.22, 0.1), 0.62 + 0.1 * (i % 2), "leather_d" if i % 2 else "leather", (r, 0, 0), 0.04)
    for s, a, l in ((1, "RArm", "RLeg"), (-1, "LArm", "LLeg")):
        g = m[a]
        # a mountain on each shoulder: rock foot, peak, snow cap, tiny firs
        g.rock((s * 1.62, 3.86, 0), (1.55, 0.8, 1.5), "stone_d", 11 + s)
        for px, pz, w, ht in ((1.7, 0.0, 0.95, 1.25), (1.32, 0.3, 0.7, 0.8), (1.95, -0.34, 0.62, 0.7)):
            g.lathe((s * px, 4.05, pz), [(w * 0.62, 0), (w * 0.36, ht * 0.55), (0, ht)], "stone", 6)
            g.lathe((s * px, 4.05, pz), [(w * 0.4, ht * 0.5), (w * 0.34, ht * 0.62), (0, ht * 1.06)], "snow", 6, turn=0.5)
        for px, pz in ((1.25, -0.5), (1.55, -0.66)):
            for k in range(2):
                g.lathe((s * px, 4.1 + k * 0.2, pz), [(0.17 - 0.04 * k, 0), (0, 0.3)], "green_d", 6)
        g.tube([(2.28, 0.55, 0.55, 0, 0.3), (2.95, 0.57, 0.57, 0, 0.3)], "leather", (s * 1.5, 0, 0))
        for y in (2.42, 2.62, 2.82):
            g.tube([(y - 0.04, 0.6, 0.6, 0, 0.3), (y + 0.04, 0.6, 0.6, 0, 0.3)], "cream", (s * 1.5, 0, 0))
        boot(m[l], s, "leather", "leather_d", 0.95, "cream")
    m.pose = {"RArm": (-10, 0, 14), "LArm": (14, 0, -14), "RLeg": (4, 0, 4), "LLeg": (-4, 0, -4)}
    return m


def crystal_sage():
    m = Model("Class_CrystalSage", "Crystal Sage")
    body(m, shirt="purple", pants="purple_d", sleeve="purple")
    f = Face(m["Head"])
    f.eyes(); f.brows(-0.15, v=0.94, w=0.05); f.smile(w=0.18, bend=1.6)
    h = m["Head"]
    hair(h, "white")
    h.crystal((0, 4.98, -0.66), (0, 5.3, -0.74), 0.11, "!sky", 4)
    t = m["Torso"]
    # robe: long bell skirt split at the front over a pale underskirt
    t.tube([(0.3, 1.12, 0.92, 0.04, 0.35), (1.3, 1.08, 0.74, 0.02, 0.35), (2.2, 1.03, 0.58, 0, 0.3)], "purple")
    t.tube([(0.18, 1.2, 1.0, 0.04, 0.35), (0.42, 1.18, 0.98, 0.04, 0.35)], "gold")
    t.prism((0, 1.22, -0.78), mirror([(0, 0.95), (0.2, 0.95), (0.5, -0.98), (0, -0.98)]), 0.12, "ice_l", (-10.5, 0, 0), 0.02)
    for s in SIDES:
        t.beam((s * 0.23, 2.12, -0.68), (s * 0.54, 0.34, -1.0), 0.12, "gold", 0.1)
    t.tube([(2.3, 1.04, 0.56, 0, 0.25), (3.2, 1.05, 0.6, 0, 0.25), (3.95, 1.02, 0.56, 0, 0.25)], "purple")
    t.prism((0, 3.4, -0.62), mirror([(0, 0.62), (0.62, 0.62), (0.2, -0.3), (0, -0.7)]), 0.1, "ice_l", bevel=0.02)
    t.box((0, 3.25, -0.7), (0.5, 0.5, 0.12), "gold", (0, 0, 45), 0.04)
    t.crystal((0, 3.02, -0.8), (0, 3.52, -0.8), 0.17, "!sky", 6, 0.5)
    belt(t, "purple_d", "gold", 2.24, 1.08)
    # stand-up collar and a fan of crystals floating behind the shoulders
    for i in range(7):
        a = math.radians(20 + i * 23.3)
        with t.at((math.cos(a) * 0.86, 3.9, 0.02 + math.sin(a) * 0.6), (0, 90 - math.degrees(a), 0)):
            t.prism((0, 0, 0), mirror([(0, 0.78), (0.24, 0.55), (0.2, 0)]), 0.1, "purple_d", (14, 0, 0), 0.02)
    for i, a in enumerate((-64, -34, 0, 34, 64)):
        L = (1.0, 1.25, 1.5, 1.25, 1.0)[i]
        r = math.radians(a)
        d = Vector((math.sin(r), math.cos(r), 0))
        c = Vector((0, 3.7, 1.05))
        t.crystal(c + d * 1.2, c + d * (1.2 + L), 0.24, "!sky" if i % 2 == 0 else "cyan", 6, 0.6)
        t.crystal(c + d * 1.2, c + d * 0.85, 0.22, "ice_d", 6, 0.2)
    for s, a, l in ((1, "RArm", "RLeg"), (-1, "LArm", "LLeg")):
        g = m[a]
        g.tube([(2.16, 0.68, 0.7, 0.04, 0.35), (2.9, 0.6, 0.6, 0.0, 0.35), (3.5, 0.55, 0.55, 0, 0.35)], "purple", (s * 1.5, 0, 0))
        g.tube([(2.12, 0.72, 0.74, 0.04, 0.35), (2.3, 0.71, 0.73, 0.04, 0.35)], "gold", (s * 1.5, 0, 0))
        g.tube([(2.09, 0.62, 0.64, 0.04, 0.35), (2.14, 0.62, 0.64, 0.04, 0.35)], "purple_d", (s * 1.5, 0, 0))
        g.box((s * 1.5, 2.0, 0), (0.9, 0.3, 0.9), "skin", bevel=0.05)
        g.tube([(3.62, 0.72, 0.68, 0, 0.45), (3.9, 0.66, 0.62, 0, 0.45), (4.08, 0.4, 0.4, 0, 0.45)], "purple_d", (s * 1.5, 0, 0))
        g.tube([(3.55, 0.76, 0.72, 0, 0.45), (3.67, 0.76, 0.72, 0, 0.45)], "gold", (s * 1.5, 0, 0))
        for px, pz, L in ((1.62, 0.0, 0.8), (1.36, 0.22, 0.55), (1.78, -0.28, 0.5)):
            g.crystal((s * px, 3.9, pz), (s * (px + 0.22), 3.95 + L, pz), 0.17, "!sky" if L > 0.7 else "cyan", 6)
        boot(m[l], s, "purple_d", "gold_d", 0.5)
    with in_hand(m):
        g = m["RArm"]
        g.path([(0, -1.9, 0), (0.05, 0, 0), (0, 1.9, 0)], [0.09, 0.12, 0.13], "wood_d", 8)
        g.cyl((0, 1.86, 0), 0.24, 0.24, "gold", segs=8)
        for i in range(3):
            a = 2 * math.pi * i / 3
            g.path([(0.12 * math.cos(a), 1.95, 0.12 * math.sin(a)), (0.44 * math.cos(a), 2.3, 0.44 * math.sin(a)), (0.3 * math.cos(a), 2.75, 0.3 * math.sin(a))], [0.1, 0.09, 0.03], "gold", 6)
        g.crystal((0, 1.98, 0), (0, 3.2, 0), 0.29, "!sky", 6, 0.55)
    m.pose = {"RArm": (28, 0, 14), "LArm": (12, 0, -14)}
    return m


ALL = (knight, steel_guard, forest_hood, mountain_man, crystal_sage)

if __name__ == "__main__":
    reset()
    sheet("01-player-classes", [f() for f in ALL], spacing=[5.4, 5.6, 5.2, 7.0, 5.6], size=(2200, 1000))
