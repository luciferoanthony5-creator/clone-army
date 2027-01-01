"""New looks for the five player classes, for the owner to choose from; nothing here is in the game yet.
Run: blender --background --factory-startup --python art/models/options.py -- <class> ...   (swordsman archer giant tank wizard)
Each class gives options/models/56-options-<class>.png and .blend: today's look and three new ones."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from modern import *
import modern
from people import Face, body, belt, quiver, fur, ring

spin = lambda n, a0=0: [a0 + 360 * i / n for i in range(n)]


# -- pieces ---------------------------------------------------------------------------------------

def helmet(h, color, trim, cheeks=True):
    h.tube([(4.98, 0.74, 0.76, 0.02, 0.5), (5.2, 0.74, 0.76, 0.02, 0.5), (5.46, 0.56, 0.58, 0.04, 0.5), (5.6, 0.28, 0.3, 0.05, 0.5)], color)
    h.tube([(4.2, 0.72, 0.36, 0.38, 0.45), (5.0, 0.74, 0.38, 0.38, 0.45)], color)
    if cheeks:
        for s in SIDES:
            h.prism((s * 0.68, 4.6, -0.12), [(-0.36, 0.4), (0.3, 0.4), (0.3, -0.42), (-0.1, -0.5), (-0.36, -0.2)], 0.14, color, (0, 90, 0), 0.04)
    if trim:
        h.tube([(4.95, 0.79, 0.81, 0.02, 0.5), (5.1, 0.79, 0.81, 0.02, 0.5)], trim)


def wing(g, at, s, color, tip, k=1.0):
    """Three feathers sweeping up and back from the side of a helmet."""
    for i in range(3):
        a, L, w = math.radians(62 - 24 * i), k * (1.35 - 0.27 * i), 0.17 * k
        d, n = Vector((-math.cos(a), math.sin(a))), Vector((math.sin(a), math.cos(a)))
        p = lambda u, v: tuple(d * u + n * v)
        x = (at[0] + s * 0.05 * (3 - i), at[1], at[2])
        g.prism(x, [p(0, -w * 0.5), p(0, w * 0.5), p(L * 0.6, w), p(L, 0), p(L * 0.6, -w)], 0.1, color if i % 2 == 0 else tip, (0, 90, 0), 0.02)


def sunburst(g, z, r, ray, color, n=8, h=0.08):
    for a in spin(n):
        with g.at((0, 0, z), (0, 0, a)):
            g.prism((0, r, 0), mirror([(0, ray), (r * 0.36, 0)]), h, color, bevel=0.01)
    g.cyl((0, 0, z - 0.03), r, h + 0.06, color, (90, 0, 0), 20)


def gearwheel(g, at, r, n, color, rot=(0, 0, 0), h=0.14, hole=None):
    with g.at(at, rot):
        g.cyl((0, 0, 0), r, h, color, (90, 0, 0), 24)
        for a in spin(n):
            with g.at((0, 0, 0), (0, 0, a)):
                g.box((0, r * 1.06, 0), (r * 0.26, r * 0.3, h), color, bevel=0.02)
        if hole:
            g.cyl((0, 0, -0.03), r * 0.62, h, hole, (90, 0, 0), 20)


def round_shield(g, rim, field, r=1.05):
    g.cyl((0, 0, 0), r, 0.18, rim, (90, 0, 0), 28)
    g.cyl((0, 0, -0.08), r * 0.86, 0.14, field, (90, 0, 0), 28)


def strapped(a, draw, k):
    g = Geo(8)
    arm_, face = on_strap(g, k)
    with arm_:
        with face:
            draw(g)
    a.rigid(a.hinge("LeftShield", "LeftLowerArm", STRAP), g, STRAP)


def held(a, draw, k=0.56, tip=0):
    g = Geo(7)
    with g.at(FIST(1), (-90 + tip, 0, 0), k):
        draw(g)
    a.rigid("RightHand", g, FIST(1))


def on(a, bone, draw, anchor=None):
    g = Geo(5)
    draw(g)
    return a.rigid(bone, g, anchor)


def shoulders(a, draw, bone="UpperArm"):
    for s, side in SIDE.items():
        g = Geo(5)
        with shoulder(g, s, 0.02, 0.05):
            draw(g, s)
        a.rigid(side + bone, g)


# -- swordsman --------------------------------------------------------------------------------------

def sun_head():
    m = Model("o")
    body(m)
    h, f = m["Head"], Face(m["Head"])
    f.eyes(); f.brows(0.15); f.smile()
    helmet(h, "white", "gold")
    for s in SIDES:
        wing(h, (s * 0.74, 4.95, 0.0), s, "white", "ice_l")
        h.stud((s * 0.84, 4.95, -0.02), 0.19, "gold", (0, 0, 90), 0.14)
    with h.at((0, 5.14, -0.84)):
        sunburst(h, 0, 0.15, 0.17, "gold")
    h.box((0, 5.5, 0.05), (0.16, 0.3, 1.0), "gold", bevel=0.05)
    return m


def sun_paladin():
    a = Avatar("Sun Paladin")
    armour(a, "white", "gold", "ice_d", "leather", "white")
    a.head(sun_head)

    def chest(g):
        with g.at((0, 3.96, -0.45), (4, 0, 0)):
            sunburst(g, 0, 0.14, 0.15, "gold", h=0.05)
    on(a, "Chest", chest)
    on(a, "LowerTorso", lambda g: (g.prism((0, 2.46, -0.47), mirror([(0, 0.46), (0.2, 0.46), (0.24, -0.5), (0, -0.36)]), 0.05, "ice", (-3, 0, 0), 0.015), g.box((0, 2.3, -0.5), (0.12, 0.4, 0.05), "gold", bevel=0.01)))
    shoulders(a, lambda g, s: [g.lathe((0, -0.16 * i, 0), [(0.37, -0.12), (0.4, 0), (0.34, 0.15), (0.2, 0.26), (0, 0.31)], "white" if i == 0 else "gold", 20) for i in (1, 0)])
    cloak(a, "ice", "gold")
    held(a, lambda g: (people.sword(g, edge="gold", L=3.2, w=0.31), g.cyl((0, 0.5, 0), 0.24, 0.42, "gold", (90, 0, 0), 12)))

    def shield(g):
        round_shield(g, "gold", "white")
        sunburst(g, -0.17, 0.36, 0.38, "gold")
        g.cyl((0, 0, -0.27), 0.2, 0.08, "!sun", (90, 0, 0), 16)
    strapped(a, shield, 1.05)
    return a


def dragon_head():
    m = Model("o")
    body(m)
    h, f = m["Head"], Face(m["Head"])
    f.eyes(cut=0.4); f.brows(0.4, v=0.88); f.smile(skew=0.25)
    helmet(h, "red", None)
    # the dragon's upper jaw is the brim
    h.taper((0, 4.98, -0.62), (1.3, 0.7), (0.9, 0.5), 0.36, "red", (6, 0, 0), 0.08)
    h.taper((0, 4.98, -1.0), (0.84, 0.5), (0.56, 0.32), 0.24, "red", (8, 0, 0), 0.06)
    for s in SIDES:
        h.box((s * 0.16, 5.2, -1.12), (0.12, 0.08, 0.1), "ink", bevel=0.02)
        h.prism((s * 0.42, 5.26, -0.82), mirror([(0, 0.11), (0.17, 0.0), (0, -0.08)]), 0.12, "!lava_l", (0, s * -38, s * 16))
        h.path([(s * 0.5, 5.3, 0.0), (s * 0.78, 5.68, 0.32), (s * 0.74, 6.2, 0.62)], [0.17, 0.13, 0], "bone", 8)
        for x, z in ((0.22, -1.2), (0.38, -1.0), (0.54, -0.8)):
            h.crystal((s * x, 5.02, z), (s * x, 4.84, z), 0.06, "white", 4, 0.2)
        h.prism((s * 0.78, 4.8, 0.25), [(-0.1, 0.25), (-0.75, 0.45), (-0.45, 0.1), (-0.65, -0.1), (-0.3, -0.15), (-0.05, -0.3)], 0.08, "gold_d", (0, 90 - s * 14, 0), 0.01)
    for i, (y, z) in enumerate(((5.58, -0.35), (5.66, 0.0), (5.52, 0.4), (5.14, 0.72))):
        h.prism((0, y, z), [(-0.17, 0), (0.17, 0), (-0.14, 0.38)], 0.1, "gold_d", (-22 * i + 10, 90, 0), 0.01)
    return m


def scales(a, color, trim, rows=4):
    """Overlapping pointed scales over the front of the chest."""
    def draw(g):
        for r in range(rows):
            n = 5 - r % 2
            for i in range(n):
                x = (i - (n - 1) / 2) * 0.19
                g.prism((x, 4.18 - r * 0.17, -0.45 + 0.35 * x * x - 0.012 * (rows - r)), mirror([(0, 0.1), (0.1, 0.06), (0.08, -0.06), (0, -0.15)]), 0.05, trim if r == rows - 1 else color, (6, -40 * x, 0), 0.01)
    on(a, "Chest", draw)


def dragon_knight():
    a = Avatar("Dragon Knight")
    armour(a, "red", "gold_d", "black", "black", "red_d")
    a.head(dragon_head)
    scales(a, "red", "gold_d")

    def horn(g, s):
        for i in (1, 0):
            g.lathe((0, -0.17 * i, 0), [(0.38, -0.14), (0.41, 0), (0.35, 0.14), (0.2, 0.25), (0, 0.3)], "red" if i == 0 else "red_d", 20)
        g.lathe((0, 0, 0), [(0.38, -0.18), (0.42, -0.15), (0.42, -0.1), (0.38, -0.08)], "gold_d", 20)
        for z in (-0.16, 0.16):
            g.path([(0, 0.18, z), (s * 0.1, 0.42, z * 1.3), (s * 0.26, 0.64, z * 1.6)], [0.09, 0.07, 0], "bone", 8)
    shoulders(a, horn)
    cloak(a, "black", "gold_d", 2.1, True)

    def blade(g):
        people.cutlass(g, "steel_l", "gold_d", "ink", 3.0)
        g.prism((0, 0, 0), [(0.19, 0.7), (0.31, 1.3), (0.58, 2.1), (0.62, 3.0), (0.42, 2.1), (0.16, 1.3)], 0.17, "!lava")
    held(a, blade)

    def shield(g):
        o = mirror([(0, 1.05), (0.55, 0.85), (1.0, 1.1), (0.95, 0.1), (0.55, -0.75), (0, -1.3)])
        g.prism((0, 0, 0), o, 0.18, "gold_d", bevel=0.05)
        g.prism((0, 0, -0.09), grow(o, 0.85), 0.13, "red", bevel=0.03)
        eye = mirror([(0, 0.34), (0.4, 0.16), (0.66, 0.0), (0.4, -0.18), (0, -0.34)])
        g.prism((0, 0.12, -0.17), grow(eye, 1.2), 0.08, "ink", bevel=0.01)
        g.prism((0, 0.12, -0.21), eye, 0.08, "!lava_l")
        g.prism((0, 0.12, -0.26), mirror([(0, 0.3), (0.09, 0), (0, -0.3)]), 0.05, "ink")
        for s in SIDES:
            g.crystal((s * 0.95, 1.0, -0.02), (s * 1.16, 1.42, -0.05), 0.11, "bone", 8, 0.2)
    strapped(a, shield, 1.05)
    return a


def beast_hood(h, fur_, light, ear="point", nose="ink", teeth=True):
    """An animal's head worn as a hood: ears, eyes and muzzle above the wearer's brow."""
    h.tube([(4.9, 0.8, 0.8, 0.04, 0.45), (5.25, 0.78, 0.8, 0.05, 0.45), (5.55, 0.58, 0.62, 0.08, 0.45), (5.72, 0.3, 0.34, 0.1, 0.45)], fur_)
    h.tube([(3.95, 0.86, 0.48, 0.38, 0.45), (5.0, 0.8, 0.44, 0.38, 0.45)], fur_)
    for s in SIDES:
        h.prism((s * 0.72, 4.52, -0.2), [(-0.42, 0.52), (0.36, 0.52), (0.28, -0.3), (0.0, -0.62), (-0.52, -0.3)], 0.18, fur_, (0, 90, 0), 0.05)
        if ear == "point":
            h.prism((s * 0.46, 5.5, 0.0), [(-0.26, -0.05), (0.26, -0.05), (s * 0.08, 0.66)], 0.18, fur_, (-8, 0, -s * 12), 0.04)
            h.prism((s * 0.46, 5.5, -0.09), [(-0.14, 0.03), (0.14, 0.03), (s * 0.06, 0.44)], 0.08, light, (-8, 0, -s * 12), 0.02)
        else:
            h.cyl((s * 0.56, 5.62, 0.02), 0.27, 0.2, fur_, (90, 0, 0), 16)
            h.cyl((s * 0.56, 5.62, -0.08), 0.16, 0.08, light, (90, 0, 0), 14)
        h.stud((s * 0.3, 5.36, -0.76), 0.085, "ink", (80, 0, 0), 0.1)
    h.taper((0, 5.0, -0.84), (0.86, 0.62), (0.56, 0.46), 0.32, light, (4, 0, 0), 0.1)
    h.box((0, 5.27, -1.1), (0.26, 0.16, 0.16), nose, bevel=0.05)
    if teeth:
        for s in SIDES:
            h.crystal((s * 0.3, 5.03, -1.06), (s * 0.3, 4.78, -1.06), 0.07, "white", 5, 0.25)


def wolf_head():
    m = Model("o")
    body(m, skin="skin_tan")
    f = Face(m["Head"])
    f.eyes(); f.brows(0.3, v=0.9); f.smile(skew=0.2)
    f.stroke(lambda u: 0.62 + (u - 0.34) * 2.2, 0.27, 0.4, 0.035, "red_d", 6)
    beast_hood(m["Head"], "stone", "stone_l")
    return m


def wolf_captain():
    a = Avatar("Wolf Captain")
    armour(a, "steel_d", "stone_l", "navy", "leather", "leather_d")
    a.head(wolf_head)

    def straps(g):
        g.beam((0.42, 4.3, -0.38), (-0.36, 3.4, -0.46), 0.05, "leather", 0.13)
        g.beam((-0.42, 4.3, -0.38), (0.36, 3.4, -0.46), 0.05, "leather", 0.13)
        g.cyl((0, 3.87, -0.47), 0.15, 0.08, "brass", (94, 0, 0), 16)
        for s in SIDES:
            g.crystal((s * 0.2, 4.28, -0.46), (s * 0.17, 4.04, -0.52), 0.05, "bone", 6, 0.2)
    on(a, "Chest", straps)
    on(a, "Chest", lambda g: fur(g, [(x, 4.4 - 0.05 * abs(z), z) for x, _, z in ring(12, 0.56, 0.4, 0, 0, 360)], "stone", 0.27, 0.3))
    shoulders(a, lambda g, s: (g.lathe((0, 0, 0), [(0.36, -0.16), (0.39, 0), (0.32, 0.15), (0.18, 0.25), (0, 0.29)], "steel", 20), fur(g, ring(8, 0.34, 0.34, -0.14), "stone", 0.22, 0.26)))
    cloak(a, "stone", "stone_d", 2.15, True)
    held(a, lambda g: people.sword(g, "steel_l", "brass", "leather_d", 2.9, 0.36, "steel_d"))

    def shield(g):
        g.cyl((0, 0, 0), 1.05, 0.16, "iron", (90, 0, 0), 28)
        for i in range(5):
            x = (i - 2) * 0.37
            half = math.sqrt(0.93 ** 2 - (abs(x) + 0.1) ** 2)
            g.box((x, 0, -0.09), (0.35, 2 * half, 0.12), "wood" if i % 2 else "wood_d", bevel=0.03)
        g.cyl((0, 0, -0.2), 0.34, 0.2, "steel", (90, 0, 0), 20)
        g.cyl((0, 0, -0.32), 0.16, 0.12, "brass", (90, 0, 0), 16)
        for c in spin(8, 22):
            r = math.radians(c)
            g.stud((math.cos(r) * 0.97, math.sin(r) * 0.97, -0.1), 0.07, "steel_l")
    strapped(a, shield, 1.05)
    return a


# -- tank ---------------------------------------------------------------------------------------------

def tank_body(m, main, trim, light, dark, chest):
    """The Steel Guard's heavy build in other materials; chest(t) draws the front plate."""
    t = m["Torso"]
    t.tube([(2.3, 1.1, 0.68, 0, 0.3), (3.0, 1.24, 0.9, -0.06, 0.3), (3.7, 1.22, 0.86, -0.04, 0.3), (4.14, 0.9, 0.62, 0, 0.3)], main)
    t.tube([(2.42, 1.16, 0.77, -0.01, 0.3), (2.64, 1.2, 0.84, -0.03, 0.3)], trim)
    t.tube([(4.02, 0.98, 0.7, 0, 0.4), (4.24, 0.9, 0.66, 0, 0.4)], trim)
    chest(t)
    belt(t, "ink", trim, 2.12, 1.1)
    for s, arm in ((1, "RArm"), (-1, "LArm")):
        g = m[arm]
        g.tube([(2.02, 0.66, 0.66, 0, 0.3), (2.98, 0.72, 0.72, 0, 0.3)], dark, (s * 1.5, 0, 0), bevel=0.03)
        g.tube([(2.4, 0.74, 0.74, 0, 0.3), (2.62, 0.76, 0.76, 0, 0.3)], trim, (s * 1.5, 0, 0))


def tank(title, maker, main, trim, dark, cloth, shoulder_, weapon_, shield, knee=None):
    a, m = Avatar(title, 1.04), gear(maker)
    a.ready = dict(READY, LArm=(16, 0, -6), LFore=(58, 0, 0))
    a.fists = (1, -1)
    a.paint(cloth, "UpperTorso", "LowerTorso", *ARMS, *LEGS)
    a.paint("ink", *HANDS)
    a.joints(cloth, cloth)
    a.head(maker)
    suit(a, m, wide=0.49, deep=0.66)
    sleeves(a, m, k=0.44)
    for s, side in SIDE.items():
        a.shell(side + "UpperLeg", main, 0.05, [above(1.86), below(2.5)])
        a.shell(side + "LowerLeg", main, 0.07, [above(0.42), below(1.42)])
        on(a, side + "LowerLeg", lambda g: g.box((s * 0.32, 1.5, -0.27), (0.3, 0.3, 0.12), knee or trim, bevel=0.04))
    shoulders(a, shoulder_)
    a.boots(dark, "ink")
    held(a, weapon_, 0.6)
    strapped(a, shield, 0.9)
    return a


def lion_head():
    m = Model("o")
    body(m)
    h, f = m["Head"], Face(m["Head"])
    f.eyes(cut=0.4); f.brows(0.35, v=0.88); f.smile(w=0.18)
    # the mane: two rings of thick locks around the face
    for n, r, L, z, col in ((15, 0.66, 0.62, 0.22, "red_d"), (13, 0.62, 0.48, -0.12, "orange")):
        for c in spin(n, 90):
            with h.at((0, 4.66, z), (0, 0, c)):
                h.prism((0, r, 0), mirror([(0, L), (0.15, L * 0.5), (0.17, -0.1)]), 0.3, col, (14, 0, 0), 0.05)
    h.tube([(4.9, 0.74, 0.72, 0.06, 0.5), (5.2, 0.72, 0.7, 0.06, 0.5), (5.46, 0.5, 0.5, 0.06, 0.5)], "gold_d")
    h.tube([(4.1, 0.7, 0.34, 0.4, 0.45), (5.0, 0.72, 0.36, 0.4, 0.45)], "gold_d")
    h.taper((0, 4.99, -0.72), (0.6, 0.34), (0.42, 0.26), 0.22, "gold", (6, 0, 0), 0.06)
    h.prism((0, 5.16, -0.92), mirror([(0, -0.09), (0.12, 0.05), (0.06, 0.08)]), 0.08, "ink", bevel=0.01)
    for s in SIDES:
        h.stud((s * 0.36, 5.28, -0.62), 0.07, "ink", (80, 0, 0), 0.1)
        h.cyl((s * 0.5, 5.56, -0.1), 0.2, 0.16, "gold_d", (90, 0, 0), 14)
    tank_body(m, "gold_d", "red", "gold", "gold_d", lambda t: t.prism((0, 3.4, -0.98), mirror([(0, 0.44), (0.72, 0.52), (0.82, 0.06), (0.46, -0.42), (0, -0.5)]), 0.14, "gold", bevel=0.05))
    return m


def lion_guard():
    def paw(g, s):
        g.lathe((0, 0, 0), [(0.44, -0.2), (0.5, 0), (0.44, 0.2), (0.26, 0.33), (0, 0.38)], "gold_d", 20)
        g.lathe((0, 0, 0), [(0.46, -0.24), (0.53, -0.2), (0.53, -0.12), (0.46, -0.08)], "red", 20)

    def mace(g):
        g.cyl((0, 0.5, 0), 0.13, 2.2, "red_d", segs=10)
        g.lathe((0, 1.9, 0), [(0.2, -0.45), (0.5, -0.2), (0.54, 0.1), (0.3, 0.42), (0, 0.5)], "gold", 16)
        for c in spin(6):
            r = math.radians(c)
            g.crystal((math.cos(r) * 0.46, 1.92, math.sin(r) * 0.46), (math.cos(r) * 0.82, 2.0, math.sin(r) * 0.82), 0.13, "white", 6, 0.2)

    def shield(g):
        for c in spin(14):
            with g.at((0, 0, 0), (0, 0, c)):
                g.prism((0, 1.02, 0), mirror([(0, 0.48), (0.2, 0.18), (0.26, -0.2)]), 0.16, "orange" if c % 2 < 1 else "red_d", bevel=0.03)
        g.cyl((0, 0, -0.04), 1.1, 0.2, "red", (90, 0, 0), 28)
        g.cyl((0, 0, -0.1), 0.96, 0.2, "gold", (90, 0, 0), 28)
        for s in SIDES:
            g.prism((s * 0.38, 0.28, -0.22), mirror([(0, 0.12), (0.2, 0.02), (0, -0.12)]), 0.08, "ink", (0, 0, s * 18), 0.01)
            g.cyl((s * 0.22, -0.3, -0.24), 0.27, 0.14, "cream", (90, 0, 0), 16)
            g.crystal((s * 0.24, -0.48, -0.3), (s * 0.24, -0.78, -0.3), 0.08, "white", 6, 0.2)
        g.taper((0, -0.1, -0.24), (0.36, 0.14), (0.24, 0.1), 0.56, "gold_d", bevel=0.03)
        g.prism((0, -0.1, -0.35), mirror([(0, -0.16), (0.2, 0.08), (0.1, 0.14)]), 0.1, "ink", bevel=0.02)
    return tank("Lion Guard", lion_head, "gold_d", "red", "red_d", "red_d", paw, mace, shield, "gold")


def merlons(g, r, y, n, size, color, turn=0):
    for c in spin(n, turn):
        with g.at((0, y, 0), (0, c, 0)):
            g.box((0, size[1] / 2, -r), size, color, bevel=0.03)


def castle_head():
    m = Model("o")
    body(m)
    h, f = m["Head"], Face(m["Head"])
    f.eyes(); f.brows(0.1, v=0.9); f.smile(w=0.2)
    h.lathe((0, 0, 0), [(0.78, 4.96), (0.78, 5.44), (0.9, 5.52), (0.9, 5.7)], "stone", 16)
    merlons(h, 0.79, 5.66, 8, (0.34, 0.28, 0.2), "stone_l")
    h.tube([(4.0, 0.78, 0.4, 0.42, 0.4), (5.0, 0.78, 0.4, 0.42, 0.4)], "stone")
    for s in SIDES:
        h.box((s * 0.7, 4.5, -0.2), (0.24, 1.0, 0.8), "stone", bevel=0.05)
        for y, z in ((4.72, -0.3), (4.46, -0.05), (4.2, -0.34)):
            h.box((s * 0.82, y, z), (0.06, 0.16, 0.32), "stone_l", bevel=0.02)
    for x, y in ((-0.34, 5.1), (0.34, 5.1), (0.0, 5.28)):
        h.box((x, y, -0.76 + 0.12 * abs(x)), (0.32, 0.13, 0.08), "stone_l", (0, -x * 70, 0), 0.02)
    h.cyl((0, 6.1, 0.1), 0.045, 1.0, "wood_d", segs=8)
    h.prism((-0.34, 6.38, 0.1), [(0.32, 0.2), (-0.42, 0.1), (-0.2, 0.0), (-0.42, -0.14), (0.32, -0.2)], 0.05, "blue")

    def wall(t):
        for r in range(4):
            for i in range(4 - r % 2):
                t.box(((i - (3 - r % 2) / 2) * 0.5, 2.86 + r * 0.3, -0.93), (0.44, 0.24, 0.12), "stone_l" if (i + r) % 3 else "stone_d", bevel=0.03)
    tank_body(m, "stone", "blue", "stone_l", "stone_d", wall)
    return m


def castle_guard():
    def tower(g, s):
        g.lathe((0, -0.12, 0), [(0.34, -0.1), (0.36, 0.0), (0.34, 0.42), (0.41, 0.48), (0.41, 0.58)], "stone", 14)
        merlons(g, 0.36, 0.44, 7, (0.15, 0.13, 0.1), "stone_l")
        g.lathe((0, 0.46, 0), [(0.27, 0), (0.0, 0.52)], "blue", 12)
        g.box((0, 0.1, -0.35), (0.1, 0.2, 0.05), "ink", bevel=0.01)

    def hammer(g):
        g.cyl((0, 0.55, 0), 0.13, 2.4, "wood_d", segs=10)
        g.box((0, 1.9, 0), (1.5, 0.74, 0.74), "stone_l", bevel=0.1)
        for s in SIDES:
            g.box((s * 0.42, 1.9, 0), (0.16, 0.82, 0.82), "blue", bevel=0.03)

    def gate(g):
        arch = lambda w, top, low: mirror([(0, top), (w * 0.5, top - 0.12), (w * 0.86, top - 0.45), (w, top - 0.95), (w, low)])
        g.prism((0, 0, 0), arch(1.15, 1.75, -1.6), 0.3, "stone", bevel=0.06)
        g.prism((0, 0, -0.13), arch(0.86, 1.42, -1.6), 0.14, "wood_d", bevel=0.02)
        for i in range(5):
            x = (i - 2) * 0.33
            g.box((x, -0.16 - 0.1 * abs(i - 2), -0.23), (0.27, 2.75 - 0.2 * abs(i - 2), 0.08), "wood", bevel=0.02)
        for y in (0.55, -0.35, -1.2):
            g.box((0, y, -0.29), (1.72, 0.17, 0.08), "iron", bevel=0.02)
            for x in (-0.6, -0.2, 0.2, 0.6):
                g.stud((x, y, -0.34), 0.06, "steel_l")
        for c in range(-3, 4):
            r = math.radians(90 + c * 24)
            g.box((math.cos(r) * 1.0, 0.72 + math.sin(r) * 0.94, -0.16), (0.32, 0.22, 0.1), "stone_l" if c % 2 else "stone_d", (0, 0, c * 24 + 0), 0.03)
        g.prism((0, 0.12, -0.33), mirror([(0, 0.26), (0.24, 0.2), (0.2, -0.12), (0, -0.28)]), 0.08, "blue", bevel=0.02)
    return tank("Castle Guard", castle_head, "stone", "blue", "stone_d", "navy", tower, hammer, gate)


def curl(g, at, s, k, color, tip="bone_d", rot=(0, 0, 0)):
    """A ram's horn: one and a quarter turns, getting thinner and moving outward."""
    with g.at(at, rot):
        pts, radii = [], []
        for i in range(15):
            t = i / 14
            c, r = math.radians(100 + 440 * t), k * (0.52 - 0.3 * t)
            pts.append((s * k * (-0.32 + 0.75 * min(t * 2, 1) ** 0.7 + 0.18 * t), r * math.sin(c), -r * math.cos(c) * 1.0))
            radii.append(k * (0.24 * (1 - t) + 0.03))
        g.path(pts, radii, color, 8)
        for i in (2, 4, 6, 8):
            g.path([pts[i], tuple(Vector(pts[i]).lerp(Vector(pts[i + 1]), 0.35))], radii[i] * 1.1, tip, 8)


def ram_head():
    m = Model("o")
    body(m, skin="skin_brown")
    h, f = m["Head"], Face(m["Head"])
    f.eyes(cut=0.5); f.brows(0.45, v=0.86); f.smile(w=0.16, bend=0.6)
    helmet(h, "iron", "brass")
    h.prism((0, 5.2, -0.78), mirror([(0, 0.34), (0.3, 0.2), (0.2, -0.24), (0.1, -0.5), (0, -0.54)]), 0.16, "brass", (10, 0, 0), 0.04)
    for s in SIDES:
        curl(h, (s * 0.62, 4.98, 0.06), s, 1.0, "bone")
    tank_body(m, "iron", "brass", "steel_d", "iron", lambda t: (t.prism((0, 3.4, -0.98), mirror([(0, 0.5), (0.7, 0.46), (0.5, -0.1), (0.16, -0.5), (0, -0.54)]), 0.14, "steel_d", bevel=0.05), t.prism((0, 3.4, -1.07), mirror([(0, 0.34), (0.2, 0.2), (0, -0.34)]), 0.08, "!sky")))
    return m


def ram_guard():
    def plates_(g, s):
        for i in (1, 0):
            g.lathe((0, -0.2 * i, 0), [(0.46, -0.16), (0.5, 0), (0.43, 0.16), (0.25, 0.3), (0, 0.35)], "iron", 20)
            g.lathe((0, -0.2 * i, 0), [(0.47, -0.2), (0.53, -0.17), (0.53, -0.1), (0.47, -0.08)], "brass", 20)
        g.crystal((0, 0.28, 0), (0, 0.72, 0), 0.12, "bone", 8, 0.2)

    def hammer(g):
        g.cyl((0, 0.55, 0), 0.13, 2.4, "leather_d", segs=10)
        g.cyl((0, 1.9, 0), 0.42, 1.1, "iron", (0, 0, 90), 12)
        for s in SIDES:
            g.cyl((s * 0.66, 1.9, 0), 0.5, 0.3, "brass", (0, 0, 90), 12)
        g.crystal((0, 2.25, 0), (0, 2.75, 0), 0.16, "!sky", 6)

    def shield(g):
        o = mirror([(0, 1.35), (0.7, 1.25), (1.08, 0.85), (1.0, -0.5), (0.5, -1.35), (0, -1.6)])
        g.prism((0, 0, 0), o, 0.26, "brass", bevel=0.07)
        g.prism((0, 0, -0.12), grow(o, 0.87), 0.14, "iron", bevel=0.04)
        g.prism((0, -0.1, -0.24), mirror([(0, 0.62), (0.34, 0.5), (0.28, -0.1), (0.15, -0.7), (0, -0.76)]), 0.2, "bone", bevel=0.05)
        for s in SIDES:
            g.prism((s * 0.17, 0.12, -0.36), mirror([(0, 0.07), (0.11, 0), (0, -0.07)]), 0.05, "!sky", (0, 0, s * 20))
            curl(g, (s * 0.42, 0.34, -0.26), s, 0.72, "bone", rot=(0, s * 90, 0))
    return tank("Ram Guard", ram_head, "iron", "brass", "steel_d", "ice_d", plates_, hammer, shield)


# -- archer --------------------------------------------------------------------------------------------

def feathers(t, rows):
    """A mantle of pointed feathers around the shoulders: (how many, height, radius, length, colour)."""
    for row, (n, y, r, L, col) in enumerate(rows):
        for c in spin(n, 180 / n * row):
            q = math.radians(c)
            with t.at((math.cos(q) * r * 1.12, y, math.sin(q) * r * 0.72), (0, -c - 90, 0)):
                t.prism((0, 0, 0), mirror([(0, 0.12), (0.2, 0.0), (0.22, -L * 0.6), (0, -L)]), 0.09, col, (24, 0, 0), 0.02)
                t.box((0, -L * 0.4, -0.05), (0.04, L * 0.7, 0.05), "ink" if col == "cream" else "cream", (24, 0, 0), 0)


def archer(title, maker, skin, shirt, sleeve, pants, guard, trim, boot_, cuff, look, **more):
    a, m = Avatar(title), gear(maker)
    a.ready = dict(READY, **BOWMAN)
    dress(a, skin, shirt, pants, sleeve)
    a.head(maker)
    suit(a, m, wide=0.5, deep=0.78)
    for side in SIDE.values():
        s = 1 if side == "Right" else -1
        a.shell(side + "LowerArm", guard, 0.05, along(s, 0.62, 0.95))
        a.shell(side + "LowerArm", trim, 0.065, along(s, 0.74, 0.80))
    high_boots(a, boot_, cuff, 1.25)
    bow_and_arrow(a, *look, **more)
    return a


def falcon_block():
    m = Model("o")
    body(m, skin="skin_brown", shirt="tan")
    h, f = m["Head"], Face(m["Head"])
    f.eyes(); f.brows(0.1, v=0.92); f.smile(skew=0.3)
    # falcon helm: smooth cap, hooked beak over the brow, crest of feathers
    h.tube([(4.95, 0.76, 0.78, 0.03, 0.5), (5.2, 0.74, 0.77, 0.03, 0.5), (5.46, 0.54, 0.58, 0.06, 0.5), (5.58, 0.26, 0.3, 0.08, 0.5)], "brown")
    h.tube([(4.1, 0.76, 0.4, 0.4, 0.45), (5.0, 0.76, 0.4, 0.4, 0.45)], "brown")
    h.prism((0, 5.14, -0.72), [(-0.1, 0.24), (0.3, 0.16), (0.5, -0.02), (0.48, -0.2), (0.32, -0.06), (-0.1, -0.08)], 0.3, "gold", (0, 90, 0), 0.05)
    for s in SIDES:
        h.cyl((s * 0.42, 5.26, -0.62), 0.16, 0.1, "cream", (80, s * -34, 0), 14)
        h.cyl((s * 0.44, 5.26, -0.68), 0.09, 0.08, "ink", (80, s * -34, 0), 12)
        wing(h, (s * 0.7, 4.9, 0.1), s, "brown_d", "cream", 0.85)
    for i, x in enumerate((-0.2, 0.0, 0.2)):
        h.prism((x, 5.5, 0.15), mirror([(0, 0.62 if i == 1 else 0.48), (0.1, 0.25), (0.06, -0.05)]), 0.07, ("cream", "orange", "cream")[i], (-34, 0, -x * 70), 0.01)
    t = m["Torso"]
    t.tube([(2.3, 1.05, 0.56, 0, 0.2), (3.0, 1.06, 0.6, -0.01, 0.25), (3.7, 1.04, 0.57, 0, 0.25)], "leather")
    feathers(t, ((11, 3.78, 1.0, 0.95, "brown_d"), (10, 3.94, 0.84, 0.75, "cream"), (9, 4.08, 0.66, 0.6, "orange")))
    t.tube([(3.9, 0.72, 0.62, 0, 0.45), (4.16, 0.7, 0.62, 0, 0.45)], "cream", bevel=0.05)
    belt(t, "orange", "gold")
    for s in SIDES:
        for z in (-0.57, 0.57):
            t.prism((s * 0.5, 1.72, z), mirror([(0, 0.34), (0.46, 0.34), (0.4, -0.34), (0, -0.56)]), 0.1, "tan", (5 if z < 0 else -5, 0, 0), 0.03)
    quiver(t, "orange", "gold", ("cream", "brown", "cream"), (0.3, 3.3, 0.95))
    return m


def moon_block():
    m = Model("o")
    body(m, shirt="navy")
    h, f = m["Head"], Face(m["Head"])
    f.eyes(); f.brows(-0.05, v=0.94, w=0.05); f.smile(w=0.18, bend=1.4)
    h.tube([(4.98, 0.8, 0.8, 0.03, 0.45), (5.22, 0.76, 0.78, 0.06, 0.45), (5.5, 0.52, 0.56, 0.14, 0.45), (5.72, 0.2, 0.26, 0.3, 0.45)], "navy")
    h.tube([(3.95, 0.86, 0.5, 0.36, 0.45), (5.0, 0.8, 0.46, 0.38, 0.45)], "navy")
    for s in SIDES:
        h.prism((s * 0.7, 4.5, -0.24), [(-0.42, 0.52), (0.4, 0.52), (0.4, -0.56), (-0.2, -0.5), (-0.52, 0.0)], 0.2, "navy", (0, 90, 0), 0.05)
        h.box((s * 0.66, 4.5, -0.68), (0.14, 1.0, 0.07), "steel_l", bevel=0.02)
        h.path([(s * 0.6, 4.78, -0.7), (s * 0.9, 5.14, -0.4), (s * 1.2, 5.62, 0.1)], [0.1, 0.1, 0], "steel_l", 6, flat=0.4)
    h.prism((0, 5.04, -0.8), mirror([(0, 0.14), (0.42, 0.1), (0.72, -0.1), (0, -0.08)]), 0.14, "steel_l", (6, 0, 0), 0.03)
    with h.at((0, 5.42, -0.8), (-8, 0, 0)):
        h.prism((0, 0, 0), crescent(0.29), 0.1, "!sun", bevel=0)
    t = m["Torso"]
    t.tube([(2.3, 1.05, 0.56, 0, 0.2), (3.0, 1.06, 0.6, -0.01, 0.25), (3.7, 1.04, 0.57, 0, 0.25)], "blue_d")
    t.prism((0, 3.3, -0.62), mirror([(0, 0.7), (0.62, 0.62), (0.3, -0.2), (0, -0.66)]), 0.1, "steel_l", bevel=0.03)
    with t.at((0, 3.46, -0.72)):
        t.prism((0, 0, 0), crescent(0.24), 0.08, "!sun")
    t.lathe((0, 3.8, 0), [(1.04, 0), (0.92, 0.18), (0.62, 0.34)], "navy", 12)
    t.lathe((0, 3.76, 0), [(1.06, 0), (1.06, 0.1)], "steel_l", 12)
    belt(t, "navy", "steel_l")
    for s in SIDES:
        for z in (-0.57, 0.57):
            t.prism((s * 0.54, 1.5, z), mirror([(0, 0.56), (0.44, 0.56), (0.48, -0.5), (0, -0.74)]), 0.1, "navy", (5 if z < 0 else -5, 0, 0), 0.03)
            t.prism((s * 0.54, 0.98, z * 1.1), mirror([(0, -0.1), (0.48, 0.14), (0.48, 0.02), (0, -0.24)]), 0.1, "steel_l", (5 if z < 0 else -5, 0, 0))
    quiver(t, "blue_d", "steel_l", ("ice_l", "white", "ice_l"), (0.3, 3.3, 0.95))
    return m


def crescent(r):
    """A new moon standing on its back, open to the top right."""
    out = [(r * math.cos(math.radians(c)), r * math.sin(math.radians(c))) for c in range(100, 351, 10)]
    q = Vector((0.4 * r, 0.33 * r))
    inner = [(q.x + 0.74 * r * math.cos(math.radians(c)), q.y + 0.74 * r * math.sin(math.radians(c))) for c in range(325, 124, -10)]
    return out + inner


def fox_block():
    m = Model("o")
    body(m, shirt="cream")
    h, f = m["Head"], Face(m["Head"])
    f.eyes(); f.brows(-0.15, v=0.95, w=0.05); f.grin(w=0.2, v=0.42, h=0.16)
    beast_hood(h, "orange", "white", teeth=False)
    for s in SIDES:
        side = lambda x, t: x + (s * 0.08 - x) * t  # the top of the ear, a little thicker
        h.prism((s * 0.46, 5.5, 0.0), [(side(-0.28, 0.62), 0.39), (side(0.28, 0.62), 0.39), (s * 0.08, 0.69)], 0.21, "brown_d", (-8, 0, -s * 12), 0.02)
        h.prism((s * 0.83, 4.5, -0.3), [(-0.26, 0.2), (0.2, 0.24), (0.14, -0.2), (-0.1, -0.42)], 0.08, "white", (0, 90, 0), 0.02)
    t = m["Torso"]
    t.tube([(2.3, 1.05, 0.56, 0, 0.2), (3.0, 1.06, 0.6, -0.01, 0.25), (3.7, 1.04, 0.57, 0, 0.25)], "leather")
    t.beam((0.9, 3.95, -0.56), (-0.95, 2.4, -0.66), 0.14, "brown_d", 0.3)
    t.tube([(3.74, 0.9, 0.74, 0, 0.45), (3.98, 0.94, 0.78, -0.02, 0.45), (4.2, 0.74, 0.64, 0, 0.45)], "ice_d", bevel=0.05)
    for x, L, r in ((0.4, 1.2, 8), (0.64, 0.9, -4)):
        t.prism((x, 3.78, -0.8), [(-0.17, 0), (0.17, 0), (0.2, -L), (0, -L + 0.12), (-0.2, -L)], 0.1, "ice_d", (4, 0, r), 0.02)
    belt(t, "brown_d", "gold")
    for s in SIDES:
        t.box((s * 0.78, 1.96, -0.58), (0.44, 0.48, 0.3), "leather", bevel=0.07)
        t.box((s * 0.78, 2.08, -0.74), (0.46, 0.22, 0.06), "brown_d", bevel=0.02)
    t.tube([(1.62, 1.08, 0.64, 0, 0.25), (2.1, 1.03, 0.57, 0, 0.25)], "orange")
    quiver(t, "leather", "gold", ("orange_l", "white", "orange_l"), (0.3, 3.3, 0.95))
    return m


def desert_falcon():
    return archer("Desert Falcon", falcon_block, "skin_brown", "tan", "cream", "tan", "orange", "gold", "leather", "cream", ("wood_l", "gold"), fletch="cream")


def moon_ranger():
    a = archer("Moon Ranger", moon_block, "skin", "navy", "blue_d", "navy", "steel_l", "navy", "blue_d", "steel_l", ("steel_l", "gold"), fletch="ice_l", string="!sky", grip="navy", head="!sky")
    cloak(a, "navy", "steel_l", 2.2, True)
    return a


def fox_scout():
    a = archer("Fox Scout", fox_block, "skin", "cream", "cream", "brown_d", "leather", "orange", "leather", "orange", ("wood_d", "orange"), fletch="orange_l")
    on(a, "LowerTorso", lambda g: (g.path([(0, 2.75, 0.3), (0.05, 2.5, 0.75), (0.14, 2.5, 1.15), (0.22, 2.85, 1.45)], [0.09, 0.21, 0.3, 0.26], "orange", 10),
                                   g.path([(0.22, 2.85, 1.45), (0.25, 3.08, 1.5), (0.24, 3.42, 1.46)], [0.262, 0.2, 0], "white", 10)), (0, 2.8, 0.3))
    return a


# -- giant ------------------------------------------------------------------------------------------------

def giant(title, maker, skin, pants, guard, rings, boot_, cuff, shoulder_):
    a, m = Avatar(title, 1.36), gear(maker)
    a.ready = dict(READY, RArm=(-4, 0, 20), RFore=(34, 0, 0), LArm=(10, 0, -20), LFore=(30, 0, 0))
    a.fists = (1, -1)
    a.paint(skin, "UpperTorso", *ARMS, *HANDS)
    a.paint(pants, "LowerTorso", *LEGS)
    a.joints(skin, pants)
    a.head(maker)
    suit(a, m, wide=0.52, deep=0.78)
    for s, side in SIDE.items():
        g = Geo(11)
        with g.at((s * 0.62, 4.3, 0.04)):
            shoulder_(g, s)
        a.rigid(side + "Clavicle", g)
        a.shell(side + "LowerArm", guard, 0.05, along(s, 0.56, 0.95))
        for t in (0.60, 0.86):
            a.shell(side + "LowerArm", rings, 0.07, along(s, t, t + 0.07))
    high_boots(a, boot_, cuff, 1.15)
    return a


def clump(g, pts, colors, seed=3):
    for i, (p, r) in enumerate(pts):
        g.rock(p, (r * 2, r * 1.7, r * 2), colors[i % len(colors)], seed + i, (0, 40 * i, 0), 0.08, 0.34)


def vest(t, main, edge, strap):
    for s in SIDES:
        t.tube([(2.3, 0.4, 0.6, 0, 0.25), (3.1, 0.38, 0.64, 0, 0.25), (4.05, 0.42, 0.6, 0, 0.25)], main, (s * 0.68, 0, 0))
        if edge:
            t.box((s * 0.34, 3.12, -0.66), (0.26, 1.66, 0.2), edge, (0, 0, s * 3), 0.06)
    t.box((0, 3.2, 0.62), (1.7, 1.6, 0.14), main, bevel=0.05)
    t.tube([(2.02, 1.08, 0.62, 0, 0.3), (2.34, 1.08, 0.62, 0, 0.3)], strap, bevel=0.03)


def oak_block():
    m = Model("o")
    body(m, skin="wood_l")
    h, f = m["Head"], Face(m["Head"])
    f.eyes(v=0.72); f.brows(0.1, v=0.93, w=0.09, color="green_d")
    clump(h, [((0.0, 5.42, 0.1), 0.62), ((0.52, 5.28, 0.12), 0.42), ((-0.52, 5.28, 0.12), 0.42), ((0.3, 5.3, -0.38), 0.34), ((-0.28, 5.36, -0.36), 0.36), ((0.0, 5.1, 0.56), 0.5), ((0.1, 5.86, 0.1), 0.36)], ("green", "green_l", "moss"))
    for s in SIDES:
        h.path([(s * 0.5, 5.4, 0.1), (s * 0.95, 5.8, 0.15), (s * 1.02, 6.3, 0.1)], [0.1, 0.08, 0.03], "wood_d", 6)
        h.path([(s * 0.82, 5.68, 0.14), (s * 1.28, 5.9, 0.0)], [0.06, 0.02], "wood_d", 6)
        h.prism((s * 1.3, 5.98, 0.0), mirror([(0, 0.2), (0.11, 0.04), (0, -0.14)]), 0.05, "green_l", (0, 20, -s * 50))
    clump(h, [((0, 4.12, -0.5), 0.36), ((0.34, 4.28, -0.42), 0.26), ((-0.34, 4.28, -0.42), 0.26), ((0.14, 3.82, -0.56), 0.26), ((-0.12, 3.62, -0.56), 0.2)], ("moss", "green"), 9)
    Face(h, flat=-0.88).smile(w=0.15, v=0.2, bend=2.0)
    t = m["Torso"]
    for i in range(7):  # bark plates of uneven length
        x = (i - 3) * 0.31
        t.prism((x, 3.2 + 0.08 * (i % 2), -0.6), mirror([(0, 0.86), (0.13, 0.7), (0.15, -0.6), (0, -0.84 - 0.1 * (i % 3))]), 0.16, "wood_d" if i % 2 else "wood", bevel=0.03)
        t.prism((x, 3.2, 0.58), mirror([(0, 0.8), (0.14, 0.7), (0.15, -0.6), (0, -0.84)]), 0.14, "wood" if i % 2 else "wood_d", bevel=0.03)
    for y, k in ((2.2, 1.1), (2.36, 1.08)):
        t.tube([(y - 0.07, k, 0.68, 0, 0.3), (y + 0.07, k, 0.68, 0, 0.3)], "green_d", bevel=0.03)
    for c in spin(12):
        q = math.radians(c)
        with t.at((math.cos(q) * 1.05, 2.16, math.sin(q) * 0.66), (0, -c - 90, 0)):
            t.prism((0, 0, 0), mirror([(0, 0.1), (0.24, -0.15), (0.2, -0.5), (0, -0.85)]), 0.08, ("green", "moss", "green_l")[int(c / 30) % 3], (8, 0, 0), 0.02)
    return m


def oak_giant():
    def grove(g, s):
        g.rock((0, 0.06, 0), (0.8, 0.42, 0.74), "wood_d", 11 + s)
        clump(g, [((s * 0.08, 0.34, 0.1), 0.3), ((s * 0.3, 0.22, -0.16), 0.2), ((-s * 0.12, 0.28, -0.2), 0.19)], ("moss", "green"), 5)
        if s > 0:  # a nest with two eggs
            g.lathe((0.1, 0.56, 0.06), [(0.14, 0), (0.28, 0.06), (0.3, 0.17), (0.2, 0.14), (0, 0.08)], "straw", 10)
            for x in (0.02, 0.18):
                g.lathe((x, 0.62, 0.06), [(0.05, 0), (0.1, 0.08), (0.07, 0.18), (0, 0.23)], "ice", 10)
        else:  # a young tree
            g.path([(-0.06, 0.4, 0.05), (-0.1, 0.95, 0.06)], [0.07, 0.05], "wood_d", 6)
            clump(g, [((-0.1, 1.05, 0.06), 0.28), ((-0.2, 0.88, -0.1), 0.18), ((0.06, 0.9, 0.15), 0.18)], ("green", "green_l"), 7)
    return giant("Oak Giant", oak_block, "wood_l", "wood_d", "wood_d", "moss", "wood_d", "moss", grove)


def bolt(k):
    return [(x * k, y * k) for x, y in ((0.1, 0.6), (-0.28, -0.05), (-0.04, -0.05), (-0.16, -0.6), (0.28, 0.14), (0.04, 0.14), (0.3, 0.6))]


def storm_block():
    m = Model("o")
    body(m, skin="skin_tan")
    h, f = m["Head"], Face(m["Head"])
    f.eyes(v=0.7); f.brows(0.35, v=0.92, w=0.11, color="snow")
    clump(h, [((0.0, 5.36, 0.08), 0.6), ((0.46, 5.24, 0.0), 0.4), ((-0.46, 5.24, 0.0), 0.4), ((0.2, 5.32, -0.42), 0.3), ((-0.24, 5.3, -0.4), 0.32), ((0, 4.9, 0.52), 0.52)], ("snow", "ice_l"))
    clump(h, [((0, 4.1, -0.48), 0.42), ((0.38, 4.28, -0.4), 0.3), ((-0.38, 4.28, -0.4), 0.3), ((0.18, 3.74, -0.56), 0.32), ((-0.16, 3.6, -0.56), 0.3), ((0.02, 3.3, -0.56), 0.24)], ("snow", "ice_l"), 9)
    Face(h, flat=-0.92).grin(w=0.17, v=0.24, h=0.12, tongue=False)
    h.tube([(4.96, 0.69, 0.69, 0.0, 0.5), (5.1, 0.69, 0.69, 0.0, 0.5)], "gold")
    h.prism((0, 5.1, -0.76), bolt(0.36), 0.1, "!sun")
    t = m["Torso"]
    vest(t, "blue_d", "gold", "gold")
    t.cyl((0, 2.18, -0.68), 0.36, 0.14, "blue_d", (90, 0, 0), 16)
    t.prism((0, 2.18, -0.78), bolt(0.48), 0.08, "!sun")
    for s in SIDES:
        for z in (-0.6, 0.6):
            t.prism((s * 0.52, 1.66, z), mirror([(0, 0.4), (0.46, 0.4), (0.5, -0.4), (0, -0.62)]), 0.12, "blue_d", (5 if z < 0 else -5, 0, 0), 0.03)
            t.prism((s * 0.52, 1.24, z * 1.08), mirror([(0, -0.06), (0.5, 0.16), (0.5, 0.04), (0, -0.2)]), 0.12, "gold", (5 if z < 0 else -5, 0, 0))
    return m


def storm_giant():
    def cloud(g, s):
        clump(g, [((0, 0.16, 0), 0.4), ((s * 0.32, 0.14, 0.05), 0.3), ((-s * 0.2, 0.22, 0.2), 0.28), ((s * 0.1, 0.16, -0.32), 0.28), ((s * 0.06, 0.48, 0.06), 0.28)], ("snow", "stone_l", "ice_l"), 5)
        g.prism((s * 0.44, -0.18, -0.24), bolt(0.48), 0.09, "!sun", (0, s * 20, s * 14))
        g.prism((s * 0.16, 0.86, 0.0), bolt(0.36), 0.08, "!sky", (0, s * 20, -s * 10))
    return giant("Storm Giant", storm_block, "skin_tan", "navy", "gold", "blue_d", "blue_d", "gold", cloud)


def bear_block():
    m = Model("o")
    body(m, skin="skin_tan")
    h, f = m["Head"], Face(m["Head"])
    f.eyes(v=0.7); f.brows(0.4, v=0.9, w=0.09, color="brown_d")
    beast_hood(h, "brown", "wood_l", "round")
    h.tube([(3.98, 0.42, 0.24, -0.46, 0.4), (4.24, 0.62, 0.38, -0.32, 0.4), (4.48, 0.62, 0.32, -0.3, 0.4)], "brown_d")
    h.taper((0, 4.02, -0.5), (0.62, 0.3), (0.3, 0.2), 0.5, "brown_d", (180, 0, 0), 0.06)
    Face(h, flat=-0.7).grin(w=0.2, v=0.4, h=0.13, tongue=False)
    t = m["Torso"]
    vest(t, "brown", "wood_l", "leather_d")
    t.cyl((0, 2.18, -0.68), 0.3, 0.14, "bone", (90, 0, 0), 12)
    for i in range(7):  # necklace of claws
        c = math.radians(210 + i * 20)
        x, y = math.cos(c) * 0.72, 4.06 + math.sin(c) * 0.62
        t.crystal((x, y, -0.82), (x * 1.04, y - 0.34, -0.9), 0.09, "bone", 6, 0.25)
    for c in spin(10):
        q = math.radians(c)
        with t.at((math.cos(q) * 1.02, 2.06, math.sin(q) * 0.62), (0, -c - 90, 0)):
            t.prism((0, 0, 0), mirror([(0, 0.1), (0.34, 0.0), (0.3, -0.5), (0.1, -0.7), (0, -0.6)]), 0.12, "brown" if c % 72 else "brown_d", (7, 0, 0), 0.03)
    return m


def bear_giant():
    def paw(g, s):
        clump(g, [((0, 0.12, 0), 0.42), ((s * 0.26, 0.02, -0.2), 0.3), ((s * 0.26, 0.02, 0.22), 0.3), ((-s * 0.1, 0.26, 0.05), 0.3)], ("brown", "brown_d"), 5)
        for z in (-0.3, -0.06, 0.18):
            g.path([(s * 0.3, 0.16, z), (s * 0.56, 0.2, z), (s * 0.66, -0.06, z)], [0.09, 0.07, 0], "bone", 6)
    a = giant("Bear Giant", bear_block, "skin_tan", "leather_d", "brown", "bone", "brown", "wood_l", paw)
    for s, side in SIDE.items():  # claws over the knuckles
        def claws(g):
            for z in (-0.15, 0.0, 0.15):
                g.path([(s * 1.28, 2.86, z), (s * 1.50, 2.70, z), (s * 1.56, 2.40, z * 1.15)], [0.06, 0.065, 0], "steel_l", 6)
        on(a, side + "Hand", claws, FIST(s))
    return a


# -- wizard -------------------------------------------------------------------------------------------------

def robe(m, main, trim, inner, dark):
    t = m["Torso"]
    t.tube([(0.3, 1.12, 0.92, 0.04, 0.35), (1.3, 1.08, 0.74, 0.02, 0.35), (2.2, 1.03, 0.58, 0, 0.3)], main)
    t.tube([(0.18, 1.2, 1.0, 0.04, 0.35), (0.42, 1.18, 0.98, 0.04, 0.35)], trim)
    t.prism((0, 1.22, -0.78), mirror([(0, 0.95), (0.2, 0.95), (0.5, -0.98), (0, -0.98)]), 0.12, inner, (-10.5, 0, 0), 0.02)
    for s in SIDES:
        t.beam((s * 0.23, 2.12, -0.68), (s * 0.54, 0.34, -1.0), 0.12, trim, 0.1)
    t.tube([(2.3, 1.04, 0.56, 0, 0.25), (3.2, 1.05, 0.6, 0, 0.25), (3.95, 1.02, 0.56, 0, 0.25)], main)
    belt(t, dark, trim, 2.24, 1.08)
    for s, arm in ((1, "RArm"), (-1, "LArm")):
        g = m[arm]
        g.tube([(2.16, 0.72, 0.74, 0.04, 0.35), (2.9, 0.6, 0.6, 0.0, 0.35), (3.5, 0.55, 0.55, 0, 0.35)], main, (s * 1.5, 0, 0))
        g.tube([(2.1, 0.77, 0.79, 0.04, 0.35), (2.3, 0.75, 0.77, 0.04, 0.35)], trim, (s * 1.5, 0, 0))
    return t


def wizard(title, maker, main, dark, boot_, sole, staff):
    a, m = Avatar(title), gear(maker)
    a.ready = dict(READY, LArm=(6, 0, -16), LFore=(44, 0, 0), RLeg=(-1, 0, 2), RShin=(0, 0, 0), RFoot=(1, 0, 0), LLeg=(3, 0, -2), LShin=(-4, 0, 0), LFoot=(1, 0, 0))
    a.fists = (1,)
    dress(a, "skin", main, dark, main)
    a.head(maker)
    suit(a, m, wide=0.5, deep=0.74)
    sleeves(a, m, k=0.44)
    a.boots(boot_, sole)

    def whole(g):
        g.path([(0, -1.9, 0), (0.05, 0, 0), (0, 1.9, 0)], [0.09, 0.12, 0.13], "wood_d", 8)
        with g.at((0, 1.9, 0)):
            staff(g)
    held(a, whole, 0.66, 24)
    return a


def star_block():
    m = Model("o")
    body(m, shirt="blue_d")
    h, f = m["Head"], Face(m["Head"])
    f.eyes(); f.brows(-0.2, v=0.92, w=0.1, color="snow")
    # wide hat with a tip that leans over
    h.lathe((0, 4.98, 0.02), [(0.5, 0.0), (1.2, -0.04), (1.24, 0.05), (0.72, 0.16)], "blue_d", 24)
    h.rings([[(x + r * math.cos(2 * math.pi * i / 20), y, z + r * math.sin(2 * math.pi * i / 20)) for i in range(20)] if r else [(x, y, z)]
             for x, y, z, r in ((0, 5.05, 0.02, 0.72), (0, 5.5, 0.04, 0.56), (0.04, 5.95, 0.12, 0.38), (0.16, 6.34, 0.28, 0.22), (0.42, 6.56, 0.5, 0.0))], "blue_d")
    h.lathe((0, 5.08, 0.02), [(0.74, 0), (0.75, 0.03), (0.7, 0.2), (0.68, 0.22)], "gold", 24)
    for x, y, z, r, c in ((0.0, 5.56, -0.56, 0.2, "!sun"), (0.34, 5.36, -0.56, 0.1, "white"), (-0.36, 5.44, -0.48, 0.11, "white"), (0.14, 5.96, -0.28, 0.1, "white")):
        h.prism((x, y, z), clones.star(r), 0.09, c, (20, -x * 60, 0))
    h.tube([(4.05, 0.56, 0.3, -0.38, 0.4), (4.3, 0.64, 0.34, -0.34, 0.4), (4.5, 0.64, 0.3, -0.3, 0.4)], "snow")
    for x, L in ((-0.3, 0.55), (0.3, 0.55), (0.0, 0.95)):
        h.taper((x, 4.14, -0.5), (0.4, 0.26), (0.12, 0.1), L, "snow", (196, 0, x * 20), 0.05)
    for s in SIDES:
        h.path([(0, 4.44, -0.68), (s * 0.28, 4.4, -0.7), (s * 0.5, 4.24, -0.66)], [0.1, 0.1, 0.02], "white", 6)
    t = robe(m, "blue_d", "gold", "ice_l", "navy")
    t.lathe((0, 3.72, 0), [(1.12, 0), (1.0, 0.22), (0.62, 0.42)], "navy", 14)
    t.lathe((0, 3.68, 0), [(1.14, 0), (1.14, 0.1)], "gold", 14)
    for x, y, z, r in ((0.72, 2.9, -0.64, 0.15), (-0.66, 3.2, -0.64, 0.12), (0.84, 1.5, -0.8, 0.16), (-0.84, 1.0, -0.88, 0.18), (-0.74, 2.0, -0.68, 0.1), (0.6, 3.3, 0.62, 0.14), (-0.3, 1.6, 0.8, 0.2), (0.4, 0.9, 0.9, 0.15)):
        t.prism((x, y, z), clones.star(r), 0.06, "!sun" if r > 0.14 else "white", (-6 if y < 2 and z < 0 else 0, 0, 20 * x))
    return m


def star_wizard():
    def top(g):
        g.cyl((0, 0, 0), 0.2, 0.22, "gold", segs=10)
        g.prism((0, 0.62, 0), crescent(0.56), 0.16, "gold", (0, 0, -45), 0.03)
        g.prism((0, 0.72, 0), clones.star(0.34), 0.18, "!sun")
    return wizard("Star Wizard", star_block, "blue_d", "navy", "navy", "gold_d", top)


def flame(g, at, k, seed=1):
    """Tongues of fire: orange outside, yellow inside."""
    rng = random.Random(seed)
    for i, c in enumerate(spin(6)):
        q = math.radians(c)
        L = k * rng.uniform(0.75, 1.15)
        b = Vector(at) + Vector((math.cos(q), 0, math.sin(q))) * 0.3 * k
        g.path([b, b + Vector((math.cos(q) * 0.16 * k, L * 0.45, math.sin(q) * 0.16 * k)), b + Vector((-math.cos(q) * 0.1 * k, L, -math.sin(q) * 0.1 * k + 0.1 * k))], [0.2 * k, 0.2 * k, 0], "!lava" if i % 2 else "!crimson", 6)
    p = Vector(at)
    g.path([p, p + Vector((0, 0.7 * k, 0)), p + Vector((0.05 * k, 1.45 * k, 0.1 * k))], [0.3 * k, 0.28 * k, 0], "!lava_l", 6)


def fire_block():
    m = Model("o")
    body(m, skin="skin_tan", shirt="red_d")
    h, f = m["Head"], Face(m["Head"])
    f.eyes(cut=0.3); f.brows(0.35, v=0.9, color="red_d"); f.smile(skew=0.3)
    h.tube([(4.92, 0.66, 0.66, 0.03, 0.5), (5.2, 0.64, 0.64, 0.03, 0.5), (5.34, 0.46, 0.46, 0.03, 0.5)], "!lava")
    h.tube([(4.4, 0.64, 0.3, 0.4, 0.4), (5.0, 0.66, 0.36, 0.36, 0.4)], "!lava")
    flame(h, (0, 5.2, 0.05), 0.95)
    for x in (-0.4, -0.05, 0.32):
        h.path([(x, 5.24, -0.5), (x * 1.1, 5.44, -0.66), (x * 1.3 + 0.08, 5.78, -0.5)], [0.17, 0.15, 0], "!lava_l", 6)
    h.tube([(4.9, 0.69, 0.69, 0.01, 0.5), (5.02, 0.69, 0.69, 0.01, 0.5)], "black")
    h.crystal((0, 4.82, -0.72), (0, 5.12, -0.72), 0.1, "!lava_l", 4)
    t = robe(m, "red_d", "orange_l", "black", "black")
    for c in range(9):  # a high collar like a fire
        q = math.radians(-20 + c * 27.5)
        with t.at((math.cos(q) * 0.86, 3.86, 0.02 + math.sin(q) * 0.6), (0, 90 - math.degrees(q), 0)):
            t.prism((0, 0, 0), mirror([(0, 0.92 if c % 2 else 0.66), (0.17, 0.35), (0.2, 0)]), 0.1, "orange_l" if c % 2 else "red", (14, 0, 0), 0.02)
    t.prism((0, 3.42, -0.63), mirror([(0, 0.58), (0.5, 0.56), (0.2, -0.3), (0, -0.66)]), 0.1, "black", bevel=0.02)
    t.crystal((0, 3.1, -0.76), (0, 3.66, -0.76), 0.2, "!lava", 6, 0.35)
    for i in range(9):  # flames licking up from the hem
        x = (i - 4) * 0.27
        if 0.5 < abs(x) < 0.9:
            t.prism((x, 0.5, -0.98), mirror([(0, 0.62 if i % 2 else 0.4), (0.13, 0.1), (0.12, -0.06)]), 0.06, "!lava", (-9, 0, 0))
        if abs(x) < 0.9:
            t.prism((x, 0.5, 1.04), mirror([(0, 0.62 if i % 2 else 0.4), (0.13, 0.1), (0.12, -0.06)]), 0.06, "!lava", (9, 0, 0))
    return m


def ember_mage():
    def top(g):
        g.lathe((0, 0, 0), [(0.12, -0.1), (0.34, 0.14), (0.42, 0.34), (0.3, 0.3), (0, 0.24)], "black", 10)
        for c in spin(4, 45):
            q = math.radians(c)
            g.path([(0.3 * math.cos(q), 0.12, 0.3 * math.sin(q)), (0.52 * math.cos(q), 0.42, 0.52 * math.sin(q)), (0.44 * math.cos(q), 0.74, 0.44 * math.sin(q))], [0.08, 0.07, 0], "black", 6)
        flame(g, (0, 0.28, 0), 0.72, 4)
    return wizard("Ember Mage", fire_block, "red_d", "black", "black", "orange_l", top)


def clock_face(g, r, rim="brass"):
    g.cyl((0, 0, 0), r, 0.16, rim, (90, 0, 0), 24)
    g.cyl((0, 0, 0), r * 0.84, 0.2, "cream", (90, 0, 0), 24)
    for z in SIDES:
        for c in spin(12):
            with g.at((0, 0, z * 0.105), (0, 0, c)):
                g.box((0, r * 0.68, 0), (r * 0.08, r * (0.2 if c % 90 == 0 else 0.11), 0.03), "ink", bevel=0)
        for c, L in ((-60, 0.4), (30, 0.58)):
            with g.at((0, 0, z * 0.12), (0, 0, c)):
                g.box((0, r * L / 2, 0), (r * 0.1, r * L, 0.03), "ink", bevel=0)
        g.stud((0, 0, z * 0.13), r * 0.1, "brass")


def clock_block():
    m = Model("o")
    body(m, shirt="ice_d")
    h, f = m["Head"], Face(m["Head"])
    f.eyes(); f.brows(-0.1, v=0.93, w=0.06, color="brown_d"); f.smile(w=0.2)
    for s in SIDES:  # curled moustache
        h.path([(0, 4.5, -0.64), (s * 0.2, 4.46, -0.66), (s * 0.4, 4.54, -0.6), (s * 0.42, 4.68, -0.56)], [0.06, 0.07, 0.05, 0.01], "brown_d", 6)
    h.tube([(4.4, 0.64, 0.3, 0.4, 0.4), (5.0, 0.66, 0.36, 0.36, 0.4)], "brown_d")
    h.lathe((0, 5.0, 0.02), [(0.5, 0), (1.0, 0.02), (1.02, 0.1), (0.6, 0.13)], "leather_d", 24)
    h.lathe((0, 5.08, 0.02), [(0.68, 0), (0.64, 0.5), (0.74, 0.94), (0.68, 1.0)], "leather_d", 24)
    h.lathe((0, 5.1, 0.02), [(0.71, 0), (0.72, 0.03), (0.69, 0.22), (0.66, 0.24)], "ice_d", 24)
    gearwheel(h, (0.3, 5.52, -0.66), 0.25, 8, "brass", (4, -22, 0), 0.1, "gold_d")
    gearwheel(h, (-0.06, 5.72, -0.68), 0.16, 7, "gold", (4, 5, 12), 0.1, "gold_d")
    for s in SIDES:  # goggles pushed up on the brim
        h.cyl((s * 0.27, 5.14, -0.84), 0.22, 0.2, "brass", (80, 0, 0), 16)
        h.cyl((s * 0.27, 5.16, -0.93), 0.15, 0.08, "!sky", (80, 0, 0), 14)
    t = robe(m, "ice_d", "brass", "cream", "leather_d")
    t.prism((0, 3.4, -0.62), mirror([(0, 0.62), (0.56, 0.62), (0.28, -0.5), (0, -0.7)]), 0.1, "cream", bevel=0.02)
    for s in SIDES:
        t.beam((s * 0.6, 4.0, -0.64), (s * 0.28, 2.6, -0.7), 0.16, "leather_d", 0.1)
    with t.at((0, 3.26, -0.76), (0, 0, 0), 1.0):
        clock_face(t, 0.34)
    t.tube([(3.84, 0.94, 0.68, 0, 0.4), (4.08, 0.8, 0.62, 0, 0.4)], "leather_d", bevel=0.04)
    # the works turning behind the back
    gearwheel(t, (0, 3.9, 1.0), 1.28, 14, "brass", (0, 0, 0), 0.14, "gold_d")
    for c in spin(3, 30):
        with t.at((0, 3.9, 0.88), (0, 0, c)):
            t.box((0, 0, 0), (0.16, 1.7, 0.1), "brass", bevel=0.02)
    gearwheel(t, (1.42, 3.05, 0.92), 0.5, 9, "gold", (0, 0, 8), 0.14, "leather_d")
    gearwheel(t, (-1.4, 3.1, 0.92), 0.42, 8, "gold", (0, 0, 8), 0.14, "leather_d")
    return m


def clock_mage():
    def top(g):
        g.cyl((0, 0, 0), 0.2, 0.26, "brass", segs=10)
        with g.at((0, 0.6, 0), scale=0.82):
            clock_face(g, 0.56)
            for c in spin(4, 45):
                with g.at((0, 0, 0), (0, 0, c)):
                    g.crystal((0, 0.54, 0), (0, 0.84, 0), 0.1, "!sky", 6, 0.3)
    return wizard("Clock Mage", clock_block, "ice_d", "leather_d", "leather_d", "brass", top)


# -- pictures and files -------------------------------------------------------------------------------------

OPTIONS = {
    "swordsman": (knight, sun_paladin, dragon_knight, wolf_captain),
    "archer": (forest_hood, desert_falcon, moon_ranger, fox_scout),
    "giant": (mountain_man, oak_giant, storm_giant, bear_giant),
    "tank": (steel_guard, lion_guard, castle_guard, ram_guard),
    "wizard": (crystal_sage, star_wizard, ember_mage, clock_mage),
}


def show(name):
    reset()
    fit, x = [], 0
    for i, f in enumerate(OPTIONS[name]):
        a = f()
        k = a.scale if a.scale > 1.2 else 1.0
        w = 2.45 * k
        x -= w
        g = Geo(3)
        g.lathe((x, -0.7, 0), [(2.0 * k, 0), (2.0 * k, 0.42), (1.85 * k, 0.5), (1.85 * k, 0.7)], "dark", 8, turn=0.5)
        g.lathe((x, 0, 0), [(1.75 * k, 0), (1.75 * k, 0.1), (1.66 * k, 0.16)], "grass" if i else "stone", 8, turn=0.5)
        build("plinth", g, Matrix.Identity(4))
        a.at, a.turn = (x, 0.16, 0), -20
        a.set(a.ready, (1, -1) if name == "swordsman" else a.fists)
        front = -2.0 * k * math.cos(math.pi / 8) - 0.02
        text((f"{i}  " if i else "") + a.title.upper() + ("" if i else " (NOW)"), (x, -0.47, front), 0.38)
        fit += a.corners() + [C @ Vector((x + q * 2.05 * k, -0.8, -1.9 * k)) for q in SIDES]
        x -= w
    for o in bpy.data.objects:  # what the picture leaves out, the window leaves out too
        o.hide_viewport = o.hide_render
    shoot(f"56-options-{name}", fit, size=(2400, 1150))
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, f"56-options-{name}.blend"), compress=True)
    if os.environ.get("BACK"):  # for checking: the same row from behind
        shoot(os.path.join(os.environ["BACK"], name + "-back"), fit, (0.25, 0.2, -1), (1400, 670))


if __name__ == "__main__":
    for name in sys.argv[sys.argv.index("--") + 1:]:
        show(name)
