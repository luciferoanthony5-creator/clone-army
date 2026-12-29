"""The three bosses. A player is 5 studs tall, each boss 13 to 17."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from people import *
from classes import hair


def hexagon(r, turn=0.0):
    return [(r * math.cos(math.radians(60 * i + turn)), r * math.sin(math.radians(60 * i + turn))) for i in range(6)]


def old_kaboom():
    """An ancient tortoise that carries a volcano. Slow, grumpy, white eyebrows and beard."""
    m = Model("Boss_OldKaboom", "Old Kaboom")
    s0 = m["Shell"]
    neck = m.hinge("Neck", (0, 3.4, -4.4), "Shell")
    neck2 = m.hinge("Neck2", (0, 3.7, -6.2), "Neck")
    h = m.hinge("Skull", (0, 4.7, -7.5), "Neck2")
    jaw = m.hinge("Jaw", (0, 4.5, -8.4), "Skull")
    brows = m.hinge("Brows", (0, 6.2, -10.2), "Skull")
    m.hinge("Rocks", (0, 10, 0), "Shell")
    # belly plate and shell rim
    s0.lathe((0, 0, 0), [(4.6, 2.3), (5.4, 2.8), (5.6, 3.4)], "bone_d", 10, turn=0.5)
    s0.lathe((0, 0, 0), [(5.7, 3.1), (6.5, 3.3), (6.5, 3.9), (5.9, 4.3)], "canyon_d", 10, turn=0.5)
    for i in range(10):  # scutes along the rim
        a = 36 * i
        with s0.at((0, 0, 0), (0, a, 0)):
            s0.box((0, 3.6, -6.3), (2.9, 0.95, 0.9), "canyon" if i % 2 else "sand", (14, 0, 0), 0.18)
    # the mountain: stepped rings of rock plates with lava showing between
    s0.lathe((0, 0, 0), [(5.8, 4.0), (4.9, 6.0), (3.4, 8.4), (2.2, 10.4), (1.7, 10.4), (1.4, 9.6)], "!lava", 10, turn=0.5)
    for k, (y0, y1, r0, r1, n, cs) in enumerate(((4.1, 6.0, 6.0, 5.15, 10, ("basalt_l", "basalt")), (6.15, 8.3, 5.05, 3.7, 9, ("basalt", "basalt_l")), (8.45, 10.6, 3.6, 2.35, 7, ("basalt_l", "basalt")))):
        for i in range(n):
            if (k, i) in ((1, 0), (2, 0), (2, 3), (1, 4)):
                continue  # lava runs down here
            a0, a1 = 2 * math.pi * (i + 0.04 - 0.5) / n, 2 * math.pi * (i + 0.96 - 0.5) / n
            pt = lambda r, y, a: (r * math.sin(a), y, -r * math.cos(a))
            am = (a0 + a1) / 2
            v = [pt(r0, y0, a0), pt(r0 * 1.03, y0, am), pt(r0, y0, a1), pt(r1, y1, a1), pt(r1 * 1.05, y1 + 0.12, am), pt(r1, y1, a0)]
            v += [pt(r0 - 0.7, y0, a0), pt(r0 - 0.7, y0, am), pt(r0 - 0.7, y0, a1), pt(r1 - 0.6, y1, a1), pt(r1 - 0.6, y1, am), pt(r1 - 0.6, y1, a0)]
            s0.mesh(v, [(0, 1, 4, 5), (1, 2, 3, 4), (6, 7, 10, 11), (7, 8, 9, 10), (0, 1, 7, 6), (1, 2, 8, 7), (2, 3, 9, 8), (3, 4, 10, 9), (4, 5, 11, 10), (5, 0, 6, 11)], cs[i % 2], bevel=0.12)
    s0.cyl((0, 10.15, 0), 1.75, 0.3, "!lava_l", segs=10, bevel=0)
    # lava tongues over the rim
    for a, L in ((0, 3), (0, 0), (154, 2), (165, 0)):
        with s0.at((0, 0, 0), (0, -a, 0)):
            if L:
                s0.path([(0, 10.6, -2.0), (0, 10.3, -2.6), (0.1, 8.4, -3.75), (-0.05, 6.4, -4.95), (0.05, 5.2, -5.6)][:L + 2], [0.5, 0.62, 0.7, 0.55, 0.3][:L + 2], "!lava_l", 6, flat=0.5)
    # rocks thrown from the crater
    for x, y, z, q in ((0.6, 12.2, -0.4, 0.8), (-0.9, 11.7, 0.2, 0.6), (1.6, 11.6, 0.6, 0.5)):
        m["Rocks"].rock((x, y, z), (q, q, q), "basalt", int(y * 10))
        m["Rocks"].crystal((x, y - 0.15, z), (x * 0.5, y - 1.2, z * 0.5), q * 0.34, "!lava", 5, 0.2)
    # palm-tree-sized greenery on the old shell's lower ledge
    for a, y, r in ((62, 6.05, 5.05), (285, 6.05, 5.05)):
        ar = math.radians(a)
        p = Vector((r * math.sin(ar), y, -r * math.cos(ar)))
        s0.path([p, p + Vector((0, 0.7, 0))], [0.12, 0.1], "wood_d", 6)
        for j in range(3):
            s0.lathe(tuple(p + Vector((0, 0.5 + j * 0.5, 0))), [(0.62 - 0.15 * j, 0), (0, 0.8)], "green", 6)
    # legs like tree stumps: thigh under the shell, round knee, shin, flat foot
    for sx in SIDES:
        for z, part in ((-3.6, "F"), (3.6, "B")):
            n = part + ("R" if sx > 0 else "L")
            thigh, shin, foot = m.hinge("Thigh" + n, (sx * 4.4, 3.5, z), "Shell"), m.hinge("Shin" + n, (sx * 4.4, 2.0, z), "Thigh" + n), m.hinge("Foot" + n, (sx * 4.4, 0.75, z), "Shin" + n)
            at = dict(pos=(sx * 4.4, 0, z), rot=(0, -sx * (30 if z < 0 else 24), 0))
            with thigh.at(**at):
                thigh.tube([(1.7, 1.2, 1.22, 0, 0.3), (2.5, 1.32, 1.34, 0, 0.3), (3.3, 1.2, 1.2, 0, 0.3)], "moss", bevel=0.12)
                thigh.box((0, 2.55, -1.34), (1.5, 0.85, 0.3), "green_l", bevel=0.1)
            with shin.at(**at):
                shin.lathe((0, 2.0, 0), [(0, -1.2), (0.85, -0.85), (1.2, 0), (0.85, 0.85), (0, 1.2)], "moss", 12)
                shin.tube([(0.6, 1.24, 1.26, 0, 0.3), (1.9, 1.2, 1.22, 0, 0.3)], "moss", bevel=0.08)
                shin.box((0, 1.45, -1.3), (1.15, 0.7, 0.3), "green_l", bevel=0.1)
            with foot.at(**at):
                foot.lathe((0, 0.75, 0), [(0, -0.7), (0.9, -0.5), (1.22, 0), (0.9, 0.5), (0, 0.7)], "moss", 12)
                foot.tube([(0, 1.5, 1.6, -0.1, 0.3), (0.45, 1.46, 1.55, -0.1, 0.3), (0.85, 1.25, 1.28, 0, 0.3)], "moss", bevel=0.1)
                for x in (-0.85, 0, 0.85):
                    foot.box((x, 0.32, -1.72), (0.6, 0.6, 0.5), "bone", bevel=0.12)
    # tail in three links
    for i, (a, b, r0, r1) in enumerate((((0, 2.9, 5.0), (0.1, 2.5, 6.4), 0.95, 0.74), ((0.1, 2.5, 6.4), (0.3, 2.1, 7.5), 0.72, 0.5), ((0.3, 2.1, 7.5), (0.5, 1.8, 8.7), 0.5, 0.05))):
        t = m.hinge(f"Tail{i + 1}", a, f"Tail{i}" if i else "Shell")
        t.path([a, b], [r0, r1], "moss", 8)
        t.lathe(a, [(0, -r0), (r0 * 0.75, -r0 * 0.7), (r0, 0), (r0 * 0.75, r0 * 0.7), (0, r0)], "moss", 8)
        t.box(Vector(a).lerp(Vector(b), 0.5) + Vector((0, r0 * 0.8, 0)), (r0 * 0.8, 0.3, 0.7), "green_l", bevel=0.08)
    # neck in two links with folds of skin over the joints
    neck.path([(0, 3.3, -3.8), (0, 3.7, -6.2)], [1.45, 1.3], "moss", 10)
    neck2.lathe((0, 3.7, -6.2), [(0, -1.3), (0.95, -0.9), (1.32, 0), (0.95, 0.9), (0, 1.3)], "moss", 12)
    neck2.path([(0, 3.7, -6.2), (0, 4.9, -7.7)], [1.28, 1.15], "moss", 10)
    for g, a, b, r in ((neck, (0, 3.45, -4.9), (0, 3.52, -5.3), 1.5), (neck2, (0, 4.05, -6.65), (0, 4.3, -6.95), 1.36)):
        g.path([a, b], [r, r], "green_l", 10)
    # head; the lower jaw is its own piece with the beard on it, dark mouth inside
    with jaw.at((0, 5.2, -8.3)):
        jaw.tube([(-1.4, 1.25, 1.1, -0.95, 0.35), (-0.84, 1.38, 1.22, -0.95, 0.35)], "moss", bevel=0.1)
        jaw.box((0, -0.86, -0.95), (2.1, 0.12, 1.9), "red_d", bevel=0.03)
        jaw.box((0, -0.8, -1.1), (1.1, 0.14, 1.5), "tongue", bevel=0.05)
        for i, (x, L) in enumerate(((-0.75, 1.0), (-0.38, 1.5), (0, 1.9), (0.38, 1.5), (0.75, 1.0))):
            jaw.taper((x, -1.2, -1.55 + abs(x) * 0.25), (0.62, 0.6), (0.42, 0.4), L, "snow" if i % 2 == 0 else "ice_l", (180, 0, -x * 9), 0.1)
    with h.at((0, 5.2, -8.3)):
        h.tube([(-1.1, 1.3, 1.1, 0.1, 0.3), (-0.6, 1.65, 1.75, -0.3, 0.3), (0.6, 1.6, 1.6, -0.1, 0.3), (1.5, 1.1, 1.1, 0.1, 0.3)], "green_l", bevel=0.14)
        h.tube([(-0.82, 1.4, 1.24, -0.95, 0.35), (-0.45, 1.42, 1.25, -0.95, 0.35), (-0.05, 1.1, 0.95, -0.85, 0.35)], "moss", bevel=0.1)  # beak
        h.box((0, -0.8, -0.95), (2.1, 0.1, 1.9), "ink", bevel=0.02)
        f = Face(h, y=0, r=0, flat=-2.22, s=1.9)
        f.frown(w=0.42, v=-0.31, bend=0.5, t=0.07)
        f = Face(h, y=0, r=0, flat=-1.95, s=2.9)
        f.eyes(v=0.16, w=0.15, h=0.25, gap=0.3, cut=0.35)
        for x in SIDES:
            with brows.at((0, 5.2, -8.3)):
                brows.box((x * 0.88, 1.02, -1.98), (1.3, 0.42, 0.5), "snow", (0, 0, x * 16), 0.12)
                brows.taper((x * 1.42, 1.22, -1.95), (0.46, 0.44), (0.2, 0.18), 0.95, "snow", (0, 0, -x * 142), 0.08)
            h.box((x * 0.3, -0.3, -2.18), (0.14, 0.14, 0.06), "ink", bevel=0)
        for x, z, q in ((0, 0.5, 0.6), (-0.6, 0.2, 0.45), (0.6, 0.3, 0.45)):
            h.rock((x, 1.5, z), (q * 1.6, q, q * 1.6), "basalt_l", int(q * 100 + x * 10))
    return m


def swallowed(m, i, at, rot, shirt, face, k=0.95):
    """A clone caught inside the slime."""
    c = Model("c", seed=i)
    body(c, "skin", shirt, "blue_d")
    f = Face(c["Head"])
    f.eyes()
    face(f)
    hair(c["Head"], "brown")
    c.pose = [{"RArm": (150, 0, 30), "LArm": (150, 0, -30), "RLeg": (20, 0, 8), "LLeg": (-20, 0, -8)},
              {"RArm": (100, 0, 10), "LArm": (30, 0, -50), "RLeg": (-25, 0, 0), "LLeg": (25, 0, 0)},
              {"RArm": (20, 0, 60), "LArm": (160, 0, -20), "RLeg": (30, 0, 10), "LLeg": (0, 0, -16)}][i % 3]
    g = m["Swallowed"]
    with g.at(at, rot, k):
        g.add(c, (0, -3, 0))


def king_gloop():
    """A block of jelly wearing a crown, with last week's clones still inside."""
    m = Model("Boss_KingGloop", "King Gloop")
    b, g = m["Jelly"], m["Skin"]
    W = 5.4
    b.tube([(0.1, W * 1.1, W * 0.98, 0, 0.3), (0.9, W * 1.12, W, 0, 0.3), (2.6, W, W * 0.88, 0, 0.3), (7.4, W * 0.9, W * 0.78, 0, 0.3), (9.4, W * 0.8, W * 0.68, 0, 0.3), (10.4, W * 0.56, W * 0.48, 0, 0.3)], "~lime", bevel=0.35)
    # puddle, drips and a shiny edge
    m["Puddle"].lathe((0, 0, 0), [(8.0, 0), (7.7, 0.3), (6.6, 0.45)], "lime", 12, turn=0.5)
    for a, r, q in ((20, 8.6, 0.9), (75, 7.9, 0.6), (150, 8.8, 0.8), (210, 8.4, 0.65), (300, 8.7, 1.0), (262, 8.5, 0.5)):
        m["Puddle"].lathe((r * math.cos(math.radians(a)), 0, r * math.sin(math.radians(a))), [(q, 0), (q * 0.85, 0.22), (q * 0.4, 0.34)], "lime", 8)
    for x, y, L in ((-3.3, 0, 1.9), (-2.2, 0, 0.7), (3.2, 0, 2.3), (2.2, 0, 1.0), (0.2, 0, 0.6)):
        g.box((x, 9.75 - L / 2 - 0.2, -3.98 - L * 0.06), (0.85, L + 0.8, 0.5), "green_l", (7, 0, 0), 0.2)
    g.tube([(9.35, W * 0.815, W * 0.695, 0, 0.3), (10.3, W * 0.62, W * 0.53, 0, 0.3), (10.6, W * 0.5, W * 0.42, 0, 0.3)], "green_l", bevel=0.25)
    # face on the front, big and simple
    f = Face(g, y=4.6, r=0, flat=-4.72, s=5.2)
    f.eyes(v=0.5, w=0.17, h=0.36, gap=0.34)
    f.brows(0.35, v=0.8, w=0.09, gap=0.34, half=0.17)
    f.grin(w=0.42, v=0.17, h=0.36, teeth=False)
    for x in (-0.3, -0.1, 0.1, 0.3):
        f.strip([(x - 0.07, 0.185), (x + 0.07, 0.185)], [(x - 0.015, 0.05), (x + 0.015, 0.05)], "white")
    # crown
    g = m["Crown"]
    with g.at((0.5, 10.5, 0), (0, 0, -7)):
        g.lathe((0, 0, 0), [(2.35, 0), (2.5, 0.1), (2.5, 0.8), (2.35, 0.9)], "gold", 10, turn=0.5)
        g.lathe((0, 0, 0), [(2.2, 0.9), (1.6, 1.7), (0, 1.9)], "red", 10, turn=0.5)
        for i in range(10):
            with g.at((0, 0, 0), (0, 36 * i, 0)):
                g.prism((0, 0.85, -2.34), mirror([(0, 1.7), (0.34, 0.75), (0.74, 0)]), 0.3, "gold", (-6, 0, 0), 0.06)
                g.cyl((0, 2.6, -2.17), 0.26, 0.4, "cyan" if i % 2 else "red", segs=6)
                g.box((0, 0.45, -2.42), (0.5, 0.42, 0.16), "red" if i % 2 else "cyan", (0, 0, 45), 0.05)
    # arms of slime with fists of goo
    for s, p in ((1, "ArmR"), (-1, "ArmL")):
        g = m.hinge(p, (s * 4.4, 4.6, -0.6))
        g.path([(s * 4.6, 4.6, -0.8), (s * 6.8, 4.9, -1.8), (s * 7.8, 3.4, -3.0)], [1.0, 0.95, 1.05], "lime", 8)
        g.rock((s * 7.9, 2.5, -3.3), (2.5, 2.2, 2.5), "green_l", 4 + s, cut=0.24)
        for x in (-0.7, 0, 0.7):
            g.box((s * 7.9 + x, 1.6, -4.3), (0.6, 1.0, 0.7), "lime", bevel=0.18)
    swallowed(m, 0, (-3.4, 3.1, -3.0), (0, 14, 22), "red", lambda f: f.grin(w=0.13, v=0.4, h=0.2, teeth=False), 0.72)
    swallowed(m, 1, (3.4, 3.0, -3.0), (0, -12, -28), "blue", lambda f: f.frown(), 0.72)
    swallowed(m, 2, (0.2, 1.7, -3.7), (0, 0, 82), "orange", lambda f: f.grin(w=0.13, v=0.4, h=0.2, teeth=False), 0.72)
    b.rock((-3.6, 7.4, -2.6), (0.7, 0.7, 0.7), "green_l", 3)
    b.rock((3.7, 6.6, -2.8), (0.5, 0.5, 0.5), "green_l", 4)
    return m


def bonejaw():
    """A horned tyrant: black rock muscle in a cage of bone, all jaw."""
    m = Model("Boss_Bonejaw", "Bonejaw")
    hips = m.hinge("Hips", (0, 4.6, 0.5))
    t = m.hinge("Body", (0, 5.7, 0.5), "Hips")
    h = m.hinge("Skull", (0, 11.4, -0.8), "Body")
    jaw = m.hinge("Jaw", (0, 11.5, -1.0), "Skull")
    # hips, waist, great chest
    hips.rock((0, 4.6, 0.6), (4.2, 2.4, 3.2), "basalt_d", 3, cut=0.2)
    t.rock((0, 6.4, 0.4), (4.6, 2.2, 3.4), "basalt", 4, cut=0.2)
    t.rock((0, 9.0, 0.2), (8.4, 4.0, 4.8), "basalt", 5, cut=0.2)
    t.box((0, 7.4, 0), (3.4, 1.4, 2.8), "!crimson", bevel=0.3)
    # ribs over the chest, breastbone, spine blades
    for i, (y, w) in enumerate(((10.1, 3.4), (9.1, 3.5), (8.1, 3.1))):
        for s in SIDES:
            t.path([(s * 0.45, y - 0.3, -2.75), (s * w * 0.6, y, -2.95), (s * (w + 0.35), y + 0.2, -1.9), (s * (w + 0.75), y + 0.4, -0.4)], [0.3, 0.42, 0.38, 0.14], "bone", 6)
    t.prism((0, 9.1, -2.9), mirror([(0, 1.7), (0.6, 1.4), (0.45, -0.9), (0, -1.9)]), 0.6, "bone", bevel=0.14)
    t.prism((0, 9.3, -3.24), mirror([(0, 0.7), (0.3, 0), (0, -0.8)]), 0.2, "!crimson")
    for i, (y, z, L) in enumerate(((11.0, 1.6, 2.6), (9.8, 2.4, 2.4), (8.4, 2.5, 2.0), (6.9, 2.0, 1.5))):
        t.crystal((0, y, z), (0, y + L * 0.72, z + L * 0.8), 0.62 - 0.07 * i, "bone", 5, 0.25)
    # belt of skull and cloth
    hips.tube([(4.9, 2.4, 1.9, 0.5, 0.3), (5.6, 2.45, 1.95, 0.5, 0.3)], "leather_d", bevel=0.1)
    for x, L in ((-1.5, 1.9), (-0.5, 2.6), (0.5, 2.5), (1.5, 1.8)):
        hips.prism((x, 5.1, -1.5), [(-0.5, 0), (0.5, 0), (0.42, -L * 0.8), (0, -L), (-0.42, -L * 0.8)], 0.16, "red_d", (4, 0, 0), 0.03)
    hips.rock((0, 5.25, -1.72), (1.3, 1.2, 0.6), "bone", 6, cut=0.22)
    for s in SIDES:
        hips.box((s * 0.28, 5.35, -2.03), (0.3, 0.34, 0.1), "ink", bevel=0.03)
    # legs
    for s, p in ((1, "LegR"), (-1, "LegL")):
        g = m.hinge(p, (s * 1.9, 4.4, 0.3), "Hips")
        shin, foot = m.hinge("Shin" + p[-1], (s * 2.0, 2.5, 0.3), p), m.hinge("Foot" + p[-1], (s * 2.1, 0.9, 0.3), "Shin" + p[-1])
        g.rock((s * 1.9, 3.5, 0.3), (2.2, 2.6, 2.4), "basalt", 7 + s, cut=0.2)
        shin.rock((s * 2.1, 1.5, 0.3), (1.9, 2.4, 2.1), "basalt_l", 9 + s, cut=0.2)
        shin.prism((s * 2.05, 2.6, -1.1), mirror([(0, 0.9), (0.6, 0.5), (0.5, -0.4), (0, -0.9)]), 0.4, "bone", bevel=0.1)
        foot.rock((s * 2.15, 0.45, -0.5), (2.4, 0.95, 3.2), "basalt", 11 + s, cut=0.2)
        for x in (-0.75, 0, 0.75):
            foot.crystal((s * 2.15 + x, 0.45, -1.7), (s * 2.15 + x * 1.15, 0.12, -2.8), 0.34, "bone", 5, 0.2)
    # arms hang to the knees and end in claws
    for s, p in ((1, "ArmR"), (-1, "ArmL")):
        g = m.hinge(p, (s * 5.1, 9.9, 0), "Body")
        fore = m.hinge("Fore" + p[-1], (s * 6.0, 6.3, -0.6), p)
        g.rock((s * 5.1, 9.9, 0), (3.4, 3.0, 3.6), "basalt_l", 14 + s, cut=0.22)
        g.rock((s * 5.9, 7.4, -0.3), (2.2, 3.0, 2.2), "basalt", 16 + s, cut=0.2)
        fore.rock((s * 6.4, 4.8, -1.2), (2.7, 3.2, 2.7), "basalt_l", 18 + s, cut=0.2)
        fore.tube([(6.1, 1.5, 1.5, -0.9, 0.3), (6.5, 1.5, 1.5, -0.9, 0.3)], "!crimson", (s * 6.2, 0, 0))
        for i, (x, L) in enumerate(((4.3, 1.9), (5.3, 2.6), (6.3, 2.0))):
            g.crystal((s * x, 10.8 - i * 0.4, 0), (s * (x + 0.5 + i * 0.4), 10.9 + L - i * 0.5, 0.3), 0.55, "bone", 5, 0.25)
        fore.prism((s * 6.5, 4.9, -2.6), mirror([(0, 1.3), (0.75, 0.8), (0.6, -0.8), (0, -1.4)]), 0.4, "bone", bevel=0.1)
        fore.rock((s * 6.5, 2.9, -1.7), (2.3, 1.5, 2.3), "basalt", 20 + s, cut=0.2)
        for x, z in ((-0.8, -2.6), (0, -2.85), (0.8, -2.6)):
            fore.path([(s * 6.5 + x, 2.6, z), (s * 6.5 + x * 1.2, 1.7, z - 0.5), (s * 6.5 + x * 1.1, 0.7, z - 0.2)], [0.36, 0.34, 0], "bone", 6)
    # skull: brow, cheeks, horns, and an enormous lower jaw
    with h.at((0, 11.2, -2.2), (0, 0, 0), 1.0), jaw.at((0, 11.2, -2.2), (0, 0, 0), 1.0):
        h.tube([(0.2, 1.7, 1.5, -0.3, 0.3), (1.2, 2.0, 1.7, -0.2, 0.3), (2.4, 1.8, 1.6, 0.0, 0.3), (3.2, 1.2, 1.1, 0.2, 0.3)], "bone", bevel=0.18)
        h.box((0, 1.65, -1.72), (3.1, 0.85, 0.3), "ink", bevel=0.08)
        f = Face(h, y=0, r=0, flat=-1.9, s=4.2)
        for s in SIDES:
            f.pill(s * 0.2, 0.41, 0.17, 0.2, "!crimson", cut=0.7)
        h.prism((0, 2.3, -1.85), mirror([(0, -0.3), (0.5, 0.0), (2.1, 0.75), (2.0, 0.2), (0.7, -0.45), (0, -0.7)]), 0.7, "bone_d", bevel=0.12)
        h.prism((0, 1.0, -1.95), mirror([(0, 0.55), (0.28, -0.1), (0.1, -0.2), (0, 0.0)]), 0.2, "ink")
        for x in (-1.1, -0.55, 0, 0.55, 1.1):  # upper teeth
            h.crystal((x, 0.45, -1.72), (x, -0.35, -1.85), 0.26, "white", 4, 0.2)
        h.box((0, -0.35, -0.6), (3.0, 1.3, 1.8), "ink", bevel=0.1)
        jaw.prism((0, -1.15, -1.25), mirror([(0, 0.62), (1.55, 0.72), (2.25, 1.5), (2.4, 0.4), (1.7, -0.75), (0, -1.05)]), 2.3, "bone", bevel=0.2)
        jaw.prism((0, -1.3, -2.5), mirror([(0, 0.2), (0.7, 0.3), (0.5, -0.5), (0, -0.7)]), 0.3, "bone_d", bevel=0.08)
        for x, L in ((-1.75, 1.7), (-1.1, 0.8), (-0.4, 0.65), (0.4, 0.65), (1.1, 0.8), (1.75, 1.7)):  # lower tusks
            jaw.crystal((x, -0.6, -2.0), (x * 1.08, -0.45 + L, -2.25), 0.34 if L > 1 else 0.26, "white", 5, 0.2)
        for s in SIDES:
            h.path([(s * 1.5, 2.5, 0), (s * 3.1, 3.0, -0.1), (s * 4.2, 4.3, -0.6), (s * 4.0, 5.9, -1.5)], [0.75, 0.68, 0.48, 0], "basalt_d", 6)
            h.path([(s * 2.6, 2.85, -0.05), (s * 3.1, 3.0, -0.1), (s * 3.3, 3.2, -0.15)], [0.76, 0.74, 0.7], "!crimson", 6)
            h.path([(s * 1.0, 3.0, 0.3), (s * 1.5, 4.0, 0.5), (s * 1.5, 4.9, 0.3)], [0.42, 0.34, 0], "basalt_d", 6)
    return m


ALL = {"old-kaboom": (old_kaboom, "basalt_l", 9.2, 26), "king-gloop": (king_gloop, "green", 9.6, 0), "bonejaw": (bonejaw, "bone_d", 8.6, 16)}

# For the game: each piece of the model becomes a node of client/Beasts.luau, which moves it round its joint.
# piece: (node, what it hangs from). A piece without a joint of its own turns round the point given here.
GAME = {
    "Old Kaboom": (old_kaboom, 2.0, {"Shell": ("body", None, (0, 3.4, 0)), "Rocks": ("rocks", "body"), "Neck": ("neck1", "body"), "Neck2": ("neck2", "neck1"), "Skull": ("head1", "neck2"), "Jaw": ("jaw1", "head1"), "Brows": ("brows", "head1"),
                                     **{f"Tail{i}": (f"tail{i}", f"tail{i - 1}" if i > 1 else "body") for i in (1, 2, 3)},
                                     **{part + leg: (f"{node}{i}", f"{up}{i}" if up else "body") for i, leg in enumerate(("FR", "FL", "BR", "BL"), 1) for part, node, up in (("Thigh", "leg", ""), ("Shin", "shin", "leg"), ("Foot", "foot", "shin"))}}),
    "King Gloop": (king_gloop, 1.7, {"Jelly": ("body", None, (0, 0, 0)), "Puddle": ("puddle", None, (0, 0, 0)), "Skin": ("head1", "body", (0, 4.6, 0)), "Swallowed": ("inside", "body", (0, 3.4, -1.5)),
                                     "Crown": ("crown", "head1", (0.5, 10.3, 0)), "ArmR": ("arm1", "body"), "ArmL": ("arm2", "body")}),
    "Bonejaw": (bonejaw, 1.7, {"Hips": ("hips", "body"), "Body": ("body", None), "Skull": ("head1", "body"), "Jaw": ("jaw1", "head1"),
                               "ArmR": ("arm1", "body"), "ForeR": ("fore1", "arm1"), "ArmL": ("arm2", "body"), "ForeL": ("fore2", "arm2"),
                               "LegR": ("leg1", "body"), "ShinR": ("shin1", "leg1"), "FootR": ("foot1", "shin1"), "LegL": ("leg2", "body"), "ShinL": ("shin2", "leg2"), "FootL": ("foot2", "shin2")}),
}


def export(folder):
    """Writes bosses.fbx and bosses.json for scripts/import-models.js: one mesh for each node and surface."""
    import json, kit
    reset()
    kit.LITE = True
    info, obs = {}, []
    for boss, (make, k, nodes) in GAME.items():
        m = make()
        m.finish()
        for ob, piece, world, back in m.built:
            node, up, *own = nodes[piece]
            pivot = [round(q * k, 4) for q in (own[0] if own else m.joints[piece])]
            for kind, looks in (("plain", (0, 1)), ("neon", (2,)), ("jelly", (3,))):
                bm = bmesh.new()
                bm.from_mesh(ob.data)
                bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index not in looks], context="FACES")
                if not bm.faces:
                    bm.free()
                    continue
                bmesh.ops.triangulate(bm, faces=bm.faces[:], ngon_method="EAR_CLIP")
                pts = [C.inverted() @ v.co * k for v in bm.verts]
                lo, hi = ([f(p[i] for p in pts) for i in range(3)] for f in (min, max))
                bm.transform(Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Scale(k, 4))  # Roblox turns a mesh round on import
                me = ob.data.copy()
                bm.to_mesh(me)
                name = f"{boss.replace(' ', '')}_{node}__{kind}"
                info[name] = {"beast": boss, "node": node, "parent": up, "kind": kind, "triangles": len(bm.faces), "pivot": pivot,
                              "size": [round(b - a, 4) for a, b in zip(lo, hi)], "center": [round((a + b) / 2, 4) for a, b in zip(lo, hi)]}
                bm.free()
                obs.append(bpy.data.objects.new(name, me))
                me.name = name
        for ob, *_ in m.built:
            bpy.data.objects.remove(ob)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        bpy.context.scene.collection.objects.link(ob)
        ob.select_set(True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(folder, "bosses.fbx"), use_selection=True, object_types={"MESH"}, bake_anim=False, colors_type="SRGB",
                             mesh_smooth_type="FACE", apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y")
    with open(os.path.join(folder, "bosses.json"), "w") as f:
        json.dump(info, f, indent=1)
    for name, q in info.items():
        print("EXPORT", name, q["triangles"], "size", q["size"], "center", q["center"])


if __name__ == "__main__" and "export" in sys.argv:
    export(sys.argv[-1])
elif __name__ == "__main__":
    for name in sys.argv[sys.argv.index("--") + 1:] or ALL:
        fn, ground, wide, turn = ALL[name]
        reset()
        guy = Model("Player", "You")
        body(guy, shirt="blue", pants="green_d")
        f = Face(guy["Head"])
        f.eyes(); f.smile()
        hair(guy["Head"])
        extra = guy.finish((wide * 0.12 + 1.4, -0.7, -wide * 0.62), -24)
        sheet(f"{list(ALL).index(name) + 7:02d}-boss-{name}", [fn()], spacing=[2 * wide], size=(1500, 1200), ground=ground, wide=wide, turn=-turn, label=0.6, view=(0.1, 0.24, 1), extra=extra)
