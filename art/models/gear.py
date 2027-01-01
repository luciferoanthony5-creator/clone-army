"""Bows, shields and staffs, shown large."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from people import *


def hunter_bow(g):
    for s in SIDES:
        g.path([(0, s * 0.15, 0), (-0.22, s * 0.7, 0), (-0.16, s * 1.3, 0), (0.3, s * 1.95, 0), (0.85, s * 2.35, 0), (0.75, s * 2.7, 0)], [0.17, 0.2, 0.17, 0.13, 0.1, 0.05], "wood", 6)
        for y in (0.72, 1.28):
            g.box((-0.19, s * y, 0), (0.42, 0.13, 0.42), "gold", (0, 0, s * (6 if y < 1 else -18)), 0.04)
        g.prism((-0.4, s * 1.0, 0), [(0.1, -s * 0.22), (-0.42, s * 0.12), (-0.1, s * 0.3), (0.14, s * 0.22)], 0.1, "green", bevel=0.02)
        g.prism((-0.3, s * 1.62, 0), [(0.2, -s * 0.2), (-0.3, s * 0.12), (0.0, s * 0.28), (0.3, s * 0.14)], 0.1, "green_l", bevel=0.02)
        g.path([(0.82, s * 2.38, 0), (0.92, 0, 0)], 0.03, "white", 4)
    g.cyl((0, 0, 0), 0.22, 0.8, "leather", segs=8)
    for y in (-0.24, 0, 0.24):
        g.cyl((0, y, 0), 0.24, 0.08, "leather_d", segs=8, bevel=0)


def bone_bow(g):
    for s in SIDES:
        g.path([(0, s * 0.2, 0), (-0.4, s * 0.85, 0), (-0.3, s * 1.6, 0), (0.25, s * 2.2, 0), (0.95, s * 2.75, 0)], [0.2, 0.26, 0.22, 0.17, 0], "bone", 6)
        for y, x, L in ((0.75, -0.55, 0.6), (1.2, -0.58, 0.7), (1.65, -0.44, 0.55)):
            g.crystal((x + 0.2, s * y, 0), (x - L * 0.75, s * (y + L * 0.55), 0), 0.16, "bone_d", 5, 0.15)
        g.box((-0.12, s * 0.42, 0), (0.5, 0.2, 0.5), "red_d", (0, 0, s * 26), 0.05)
        g.path([(0.62, s * 2.5, 0), (0.85, 0, 0)], 0.035, "!crimson", 4)
    g.cyl((0, 0, 0), 0.22, 0.66, "leather_d", segs=8)
    g.rock((-0.34, 0, 0), (0.62, 0.62, 0.62), "bone", 5, cut=0.2)  # small skull
    for z in SIDES:
        g.box((-0.6, 0.06, z * 0.15), (0.12, 0.17, 0.15), "ink", bevel=0.02)
        g.box((-0.42, 0.06, -0.31 * 1), (0.17, 0.17, 0.06), "ink", bevel=0.02)


def shield_knight(g):
    o = heater(1.5, 1.8)
    g.prism((0, 0, 0), o, 0.3, "steel", bevel=0.09)
    g.prism((0, 0.02, -0.14), grow(o, 0.88), 0.18, "blue", bevel=0.04)
    g.prism((0, 0.02, -0.2), [(0, 1.56), (1.3, 1.5), (1.3, 0.2), (0, 0.2)], 0.14, "white", bevel=0.02)
    g.prism((0, 0.02, -0.2), [(0, 0.2), (-1.31, 0.2), (-1.02, -0.72), (-0.52, -1.35), (0, -1.7)], 0.14, "white", bevel=0.02)
    g.prism((0, 0.3, -0.32), mirror([(0, 0.95), (0.2, 0.3), (0.8, 0.1), (0.2, -0.12), (0, -1.1)]), 0.16, "gold", bevel=0.04)
    for x, y in ((1.28, 1.52), (-1.28, 1.52), (0, -1.78), (1.3, 0.1), (-1.3, 0.1)):
        g.stud((x, y, -0.18), 0.11, "gold", h=0.14)


def shield_moss(g):
    o = [(-0.9, 1.65), (0.5, 1.8), (1.4, 1.1), (1.55, -0.3), (0.9, -1.5), (-0.3, -1.85), (-1.35, -1.1), (-1.6, 0.4)]
    g.prism((0, 0, 0), o, 0.55, "stone_d", bevel=0.16)
    g.prism((0, 0, -0.3), [(-0.8, 1.4), (0.35, 1.5), (0.1, 0.3), (-1.3, 0.35)], 0.2, "stone", bevel=0.07)
    g.prism((0, 0, -0.3), [(0.5, 1.45), (1.2, 0.95), (1.3, -0.25), (0.28, 0.25)], 0.2, "stone_l", bevel=0.07)
    g.prism((0, 0, -0.3), [(-1.28, 0.2), (0.1, 0.12), (-0.2, -1.55), (-1.1, -0.98)], 0.2, "stone_l", bevel=0.07)
    g.prism((0, 0, -0.3), [(0.26, 0.08), (1.26, -0.42), (0.75, -1.28), (-0.04, -1.54)], 0.2, "stone", bevel=0.07)
    # moss lies over the top edge and in the cracks; one little flower
    g.prism((0, 0, -0.22), [(-1.35, 1.0), (-0.95, 1.8), (0.5, 1.95), (1.05, 1.5), (0.8, 1.15), (0.5, 1.4), (0.2, 1.0), (-0.1, 1.35), (-0.5, 0.85), (-0.8, 1.2), (-1.1, 0.7)], 0.55, "moss", bevel=0.08)
    g.prism((0, 0, -0.38), [(0.5, -1.7), (1.0, -1.45), (1.45, -0.5), (1.1, -0.7), (0.9, -1.1), (0.65, -1.05)], 0.3, "moss", bevel=0.06)
    for i in range(5):
        with g.at((-0.62, 1.28, -0.56), (0, 0, i * 72)):
            g.box((0, 0.17, 0), (0.17, 0.22, 0.07), "white", bevel=0.03)
    g.stud((-0.62, 1.28, -0.6), 0.1, "yellow")


def shield_iron_wood(g):
    n = 6
    for i in range(n):
        x = -1.25 + 0.5 * i
        h = math.sqrt(max(0, 1.6 ** 2 - x * x))
        g.box((x, 0, 0), (0.48, 2 * h - 0.05, 0.24), ("wood", "wood_l", "wood")[i % 3], bevel=0.04)
    with g.at((0, 0, 0), (90, 0, 0)):
        g.lathe((0, 0, 0), [(1.55, -0.2), (1.85, -0.2), (1.85, 0.2), (1.55, 0.2), (1.55, -0.2)], "iron", 12, cap=False, turn=0.5)
        for i in range(12):
            a = 2 * math.pi * i / 12
            g.cyl((1.7 * math.cos(a), -0.22, 1.7 * math.sin(a)), 0.08, 0.1, "steel_l", segs=6, bevel=0)
        g.lathe((0, 0, 0), [(0.62, -0.12), (0.62, -0.24), (0.42, -0.42), (0, -0.5)], "steel", 8, turn=0.5)
    for r in (45, -45):
        g.box((0, 0, -0.15), (0.3, 3.2, 0.12), "iron", (0, 0, r), 0.03)
    g.crystal((0, 0, -0.44), (0, 0, -0.95), 0.16, "steel_l", 4, 0.1)


# -- the long weapons of the player classes (server/Dress.luau); the player stays their own avatar ------------

def long_sword(g, L=6.2):
    """A knight's long sword: straight, two edges, a cross guard, a grip for two hands. Held at the origin."""
    v = lambda y, a, b: [(a, y, 0), (a * 0.36, y, b), (-a * 0.36, y, b), (-a, y, 0), (-a * 0.36, y, -b), (a * 0.36, y, -b)]
    g.rings([v(0.66, 0.27, 0.075), v(L - 0.75, 0.2, 0.06), [(0, L, 0)]], "steel_l")
    for s in (-1, 1):  # the groove
        g.prism((0, 0, s * 0.072), [(-0.055, 0.7), (0.055, 0.7), (0.035, L * 0.66), (0, L * 0.7), (-0.035, L * 0.66)], 0.03, "steel_d")
    g.box((0, 0.58, 0), (0.64, 0.34, 0.42), "gold", bevel=0.06)
    for s in (-1, 1):  # the guard, a little up at the ends
        g.path([(0, 0.55, 0), (s * 0.52, 0.55, 0), (s * 0.95, 0.68, 0)], [0.16, 0.145, 0.12], "gold", 8)
        g.cyl((s * 0.98, 0.69, 0), 0.19, 0.24, "gold", (90, 0, 0), 10)
    # a thick grip, fuller in the middle, with raised bands (owner, 2026-12-31: a sturdier handle)
    g.lathe((0, 0, 0), [(0.17, -0.92), (0.215, -0.5), (0.22, 0.05), (0.19, 0.48)], "leather", 12)
    for y in (-0.8, -0.47, -0.14, 0.19):
        g.cyl((0, y, 0), 0.24, 0.1, "leather_d", segs=12)
    g.cyl((0, 0.4, 0), 0.25, 0.12, "gold", segs=12)
    g.cyl((0, -0.95, 0), 0.24, 0.12, "gold", segs=12)
    g.cyl((0, -1.2, 0), 0.33, 0.3, "gold", (90, 0, 0), 14)
    g.cyl((0, -1.2, 0), 0.19, 0.37, "navy", (90, 0, 0), 12)


def long_bow(g, H=3.1):
    """Held at its middle: the string side faces +X, the arrow flies toward -X."""
    for s in (-1, 1):
        g.path([(0, s * 0.1, 0), (-0.16, s * 0.9, 0), (0.06, s * 1.9, 0), (0.5, s * (H - 0.35), 0), (0.66, s * H, 0), (0.52, s * (H + 0.32), 0)], [0.13, 0.17, 0.15, 0.11, 0.09, 0.03], "leather_d", 8)
        for x, y, r in ((-0.1, 0.5, 0.2), (-0.1, 1.15, 0.2), (0.5, H - 0.35, 0.15)):
            g.cyl((x, s * y, 0), r, 0.14, "gold", segs=8)
        g.path([(0.62, s * (H - 0.06), 0), (0.66, 0, 0)], 0.026, "white", 4)
    g.cyl((-0.03, 0, 0), 0.17, 0.8, "black", segs=10)


def war_hammer(g):
    """Held at the origin, the head up at +Y and its faces to both sides."""
    g.cyl((0, 1.3, 0), 0.12, 6.2, "leather_d", segs=10)
    for y in (-0.5, 0.5):
        g.cyl((0, y, 0), 0.16, 0.14, "gold_d", segs=10)
    g.cyl((0, 4.3, 0), 0.5, 1.5, "iron", (0, 0, 90), 8)
    for s in (-1, 1):
        g.cyl((s * 0.84, 4.3, 0), 0.62, 0.3, "gold_d", (0, 0, 90), 8)
        g.cyl((s * 1.02, 4.3, 0), 0.5, 0.1, "steel", (0, 0, 90), 8)
    g.crystal((0, 4.7, 0), (0, 5.4, 0), 0.16, "steel_l", 6, 0.3)
    g.cyl((0, -1.8, 0), 0.2, 0.24, "gold_d", segs=8)


def tower_shield(g):
    """The Tank's. Its middle at the origin, the front to -Z."""
    o = mirror([(0, 2.0), (0.8, 1.8), (1.15, 1.25), (1.15, -1.1), (0.7, -1.8), (0, -2.1)])
    k = lambda q: [(x * q, y * q) for x, y in o]
    g.prism((0, 0, 0), o, 0.22, "gold_d", bevel=0.05)
    g.prism((0, 0, -0.1), k(0.9), 0.14, "iron", bevel=0.03)
    g.prism((0, 0, -0.17), k(0.66), 0.08, "steel", bevel=0.02)
    g.prism((0, 0.1, -0.23), mirror([(0, 1.1), (0.14, 0.16), (0.6, 0.0), (0.14, -0.16), (0, -1.15)]), 0.1, "gold", bevel=0.01)


def knight_shield(g):
    """The Swordsman's, seen only in a block. Its middle at the origin, the front to -Z."""
    o = mirror([(0, 1.5), (0.66, 1.42), (1.2, 1.5), (1.2, 0.15), (0.94, -0.7), (0.48, -1.3), (0, -1.65)])
    k = lambda q: [(x * q, y * q) for x, y in o]
    g.prism((0, 0, 0), o, 0.2, "gold", bevel=0.05)
    g.prism((0, 0, -0.1), k(0.88), 0.13, "navy", bevel=0.03)
    g.prism((0, 0.05, -0.18), mirror([(0, 0.95), (0.13, 0.16), (0.72, 0.03), (0.13, -0.1), (0, -1.1)]), 0.08, "gold", bevel=0.01)


def storm_claw(g):
    g.path([(0, -3.0, 0), (0.06, -1, 0), (-0.05, 1.0, 0), (0, 2.2, 0)], [0.12, 0.15, 0.15, 0.18], "navy", 8)
    for y in (-2.6, -0.4, 0.4, 1.9):
        g.cyl((0, y, 0), 0.23, 0.16, "steel_l", segs=8)
    for i in range(4):
        a = math.radians(45 + 90 * i)
        c, s = math.cos(a), math.sin(a)
        g.path([(0.12 * c, 2.1, 0.12 * s), (0.7 * c, 2.6, 0.7 * s), (0.85 * c, 3.3, 0.85 * s), (0.35 * c, 4.0, 0.35 * s)], [0.17, 0.17, 0.13, 0], "steel_d", 5)
    g.lathe((0, 3.05, 0), [(0, -0.5), (0.36, -0.32), (0.5, 0), (0.36, 0.32), (0, 0.5)], "!sky", 8)
    for a, k in ((14, 1), (194, 0.9)):  # small bolts
        with g.at((0, 3.05, 0), (0, a, 0)):
            g.prism((1.15 * k, 0.1, 0), [(0.0, 0.62), (0.22, 0.62), (0.08, 0.16), (0.28, 0.16), (-0.12, -0.6), (0.0, -0.06), (-0.18, -0.06)], 0.09, "!sun")
    g.crystal((0, -2.95, 0), (0, -3.6, 0), 0.17, "steel_l", 5, 0.2)


def raw_crystal(g):
    g.path([(0.08, -3.4, 0), (-0.06, -1.2, 0), (0.1, 0.6, 0), (0, 2.1, 0)], [0.13, 0.17, 0.15, 0.2], "wood_d", 7)
    g.path([(0.05, 0.9, 0), (0.5, 1.7, 0.1), (0.45, 2.5, 0.2)], [0.12, 0.12, 0.05], "wood_d", 6)
    g.path([(0.02, 1.2, 0), (-0.5, 1.8, -0.1), (-0.5, 2.6, -0.1)], [0.12, 0.12, 0.05], "wood_d", 6)
    for y in (1.75, 1.95, 2.15):
        g.cyl((0, y, 0), 0.27, 0.12, "straw", (0, 0, 8 * (y - 1.95) * 5), 8, bevel=0.03)
    for x, z, dx, dz, L, r, c in ((0, 0, 0.1, 0, 2.4, 0.42, "purple_l"), (0.25, 0, 0.75, -0.1, 1.5, 0.27, "!violet"), (-0.25, 0, -0.75, -0.2, 1.7, 0.28, "purple"), (0, -0.2, 0.15, -0.7, 1.1, 0.22, "!violet"), (0, 0.2, -0.2, 0.7, 1.3, 0.24, "purple_l")):
        g.crystal((x, 2.05, z), (x + dx, 2.1 + L, z + dz), r, c, 6, 0.7)


def horned_skull(g):
    g.path([(0, -3.4, 0), (0, 2.2, 0)], [0.14, 0.17], "basalt_d", 6)
    for y in (-2.4, -0.9, 0.6):
        g.path([(-0.16, y, -0.1), (0.0, y + 0.16, -0.2), (0.16, y + 0.3, -0.1)], 0.07, "red_d", 5)
    g.tube([(2.2, 0.32, 0.36, -0.1, 0.3), (2.6, 0.5, 0.52, -0.12, 0.3), (3.1, 0.64, 0.62, 0, 0.3), (3.55, 0.56, 0.56, 0.04, 0.3), (3.75, 0.36, 0.36, 0.04, 0.3)], "bone", bevel=0.05)
    for s in SIDES:
        g.prism((s * 0.28, 3.02, -0.6), [(-0.17, 0.12 - s * 0.09), (0.17, 0.12 + s * 0.09), (0.13, -0.14), (-0.13, -0.14)], 0.12, "ink")
        g.box((s * 0.28, 3.02, -0.65), (0.13, 0.13, 0.06), "!leaf", (0, 0, 45), 0)
        g.path([(s * 0.5, 3.35, 0), (s * 1.0, 3.5, 0), (s * 1.35, 4.0, -0.1), (s * 1.2, 4.7, -0.3)], [0.22, 0.2, 0.15, 0], "basalt_l", 6)
    g.prism((0, 2.7, -0.66), mirror([(0, 0.1), (0.1, -0.08), (0, -0.04)]), 0.06, "ink")
    for x in (-0.2, -0.07, 0.07, 0.2):
        g.box((x, 2.32, -0.5), (0.1, 0.22, 0.09), "white", bevel=0.02)
    for x, L in ((-0.3, 1.0), (0, 1.3), (0.3, 0.9)):
        g.prism((x, 2.15, -0.14), [(-0.13, 0), (0.13, 0), (0.09, -L), (0, -L - 0.15), (-0.09, -L)], 0.07, "red" if x else "red_d", (4, 0, x * 20), 0)


def ember_root(g):
    for k, (r, c) in enumerate(((0.15, "wood_d"), (0.13, "brown_d"))):  # two roots twisted together
        pts = [(0.16 * math.cos(k * math.pi + i * 0.95), -3.4 + i * 0.66, 0.16 * math.sin(k * math.pi + i * 0.95)) for i in range(9)]
        g.path(pts, r, c, 6)
    for i in range(5):
        a = math.radians(72 * i + 10)
        c, s = math.cos(a), math.sin(a)
        g.path([(0.12 * c, 1.7, 0.12 * s), (0.62 * c, 2.3, 0.62 * s), (0.72 * c, 3.1, 0.72 * s), (0.4 * c, 3.7 + 0.2 * (i % 2), 0.4 * s)], [0.17, 0.14, 0.1, 0], "wood_d" if i % 2 else "brown_d", 5)
    g.rock((0, 2.75, 0), (0.78, 0.95, 0.78), "!lava", 6, cut=0.3)
    for i in range(8):  # coal lumps over a burning heart
        a = math.radians(45 * i + 20)
        g.rock((0.3 * math.cos(a), 2.5 + 0.44 * (i % 2), 0.3 * math.sin(a)), (0.36, 0.4, 0.36), "basalt_d" if i % 3 else "basalt_l", i, (0, 45 * i, 0), cut=0.24)
    for x, y, L in ((0, 3.3, 0.9), (0.2, 3.2, 0.6), (-0.2, 3.2, 0.65)):
        g.path([(x, y, 0), (x * 1.3, y + L * 0.4, 0), (x * 1.1, y + L, 0)], [0.12, 0.15, 0], "!lava_l", 5)
    for y, a in ((0.4, 40), (-0.9, 200)):
        r = math.radians(a)
        g.prism((0.3 * math.cos(r), y, -0.3), mirror([(0, 0.34), (0.15, 0.05), (0, -0.2)]), 0.06, "orange", (0, 0, 50 if a < 90 else -50), 0.01)


SHEETS = {"12-bows-shields": (("Hunter Bow", hunter_bow, 3.9, 0), ("Bone Bow", bone_bow, 3.9, 0), ("Knight Shield", shield_knight, 3.1, -16), ("Moss Rock Shield", shield_moss, 3.1, -16), ("Iron and Wood", shield_iron_wood, 3.1, -16)),
          "13-staffs": (("Storm Claw", storm_claw, 4.4, 10), ("Raw Crystal", raw_crystal, 4.2, 10), ("Horned Skull", horned_skull, 4.2, -14), ("Ember Root", ember_root, 4.2, 10))}

if __name__ == "__main__":
    name = sys.argv[sys.argv.index("--") + 1]
    reset()
    ms = []
    for t, fn, y, turn in SHEETS[name]:
        m = Model(t)
        with m["Item"].at((0, y, 0), (0, turn, 0)):
            fn(m["Item"])
        m["Stand"].cyl((0, 0.25, 0.1), 0.5, 0.5, "iron", segs=8)
        if "Staff" not in name and "staffs" not in name:
            m["Stand"].path([(0, 0.3, 0.45), (0, y, 0.45)], 0.12, "iron", 6)
        ms.append(m)
    sheet(name, ms, spacing=6.0 if "bows" in name else 5.2, size=(2200, 1000) if "bows" in name else (1900, 1100), ground="blue_d", wide=1.8, label=0.36 if "bows" in name else 0.42, turn=0)
