"""Designs for what the player holds and for the upgrade stands, for the owner to choose from:
options/gear-<job>.png. Z up, fronts face -Y, 1 unit = 1 stud.

  blender --background --factory-startup --python art/gear.py -- swords|fists|staffs|stands
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
PICK = sys.argv[sys.argv.index("--") + 1]
sys.argv = [sys.argv[0], "--", "home"]
source = open(os.path.join(HERE, "sheets.py"), encoding="utf8").read()
__file__ = os.path.join(HERE, "sheets.py")
exec(source.split("# --- picture")[0])

GOLD, INK, WOOD = "ffc531", "2a2f45", "8a5230"


def mesh(k, verts, faces, colors, picks=None, **kw):
    """A mesh from points; picks gives each face its colour."""
    data = bpy.data.meshes.new("shape")
    data.from_pydata(verts, [], faces)
    o = bpy.data.objects.new("shape", data)
    bpy.context.scene.collection.objects.link(o)
    o.matrix_world = k.m
    for c in colors:
        data.materials.append(mat(c, **kw))
    for f, i in zip(data.polygons, picks or [0] * len(faces)):
        f.material_index = i
    import bmesh
    b = bmesh.new()
    b.from_mesh(data)
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    b.to_mesh(data)
    b.free()
    return o


def blade(k, line, thick, face, edge, flat=0.55, **kw):
    """line: (height, half width, sideways) from the hilt to the point. A flat middle with ground edges."""
    verts, faces, picks = [], [], []
    for h, w, x in line:
        verts += [(x - w, 0, h), (x - w * flat, -thick, h), (x + w * flat, -thick, h), (x + w, 0, h), (x + w * flat, thick, h), (x - w * flat, thick, h)]
    for i in range(len(line) - 1):
        for s in range(6):
            a, b = i * 6 + s, i * 6 + (s + 1) % 6
            faces.append((a, b, b + 6, a + 6))
            picks.append(0 if s in (1, 4) else 1)
    faces += [tuple(range(6)), tuple(range(len(verts) - 6, len(verts)))]
    picks += [0, 0]
    return mesh(k, verts, faces, (face, edge), picks, **kw)


def flat(k, points, thick, color, bevel=0.06, **kw):
    """Any outline in the X-Z plane, cut out of a board."""
    n = len(points)
    verts = [(x, -thick, z) for x, z in points] + [(x, thick, z) for x, z in points]
    faces = [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    o = mesh(k, verts, faces, (color,), **kw)
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method = bevel, 2, "ANGLE"
    return o


def star(big, small, count=5, turn=90):
    return [((big if i % 2 == 0 else small) * math.cos(R(turn + i * 180 / count)), (big if i % 2 == 0 else small) * math.sin(R(turn + i * 180 / count))) for i in range(count * 2)]


def crystal(k, pos, rot, long, wide, color, **kw):
    c = k.sub(pos, rot)
    c.cyl((0, 0, long * 0.35), wide * 0.7, long * 0.7, color, top=wide, sides=6, bevel=0, **{"rough": 0.12, **kw})
    c.cyl((0, 0, long * 0.85), wide, long * 0.3, color, top=0.01, sides=6, bevel=0, **{"rough": 0.12, **kw})


def grip(k, color, wrap, bottom=-1.5, thick=0.17):
    k.cyl((0, 0, bottom / 2), thick, -bottom, color, bevel=0.02)
    for i in range(5):
        k.ring((0, 0, bottom * (0.15 + i * 0.17)), thick + 0.02, 0.05, wrap, rot=(18, 0, 0))


def swords():
    def cloud(k):
        blade(k, [(0.3, 0.42, 0), (1, 0.5, 0), (3.6, 0.72, 0), (4.3, 0.6, 0), (5, 0.02, 0)], 0.13, "bfe6ff", "ffffff", 0.62, rough=0.2)
        blade(k, [(0.5, 0.1, 0), (3.3, 0.16, 0), (3.8, 0.02, 0)], 0.17, "4db4ff", "7fd0ff", glow=1.2)
        for x, z, s in ((-1, 0.12, 0.62), (-0.55, 0.3, 0.72), (0, 0.2, 0.85), (0.55, 0.3, 0.72), (1, 0.12, 0.62), (-1.35, 0, 0.42), (1.35, 0, 0.42)):
            k.ball((x, 0, z), (s, s * 0.8, s * 0.85), "ffffff", rough=0.9)
        flat(k.sub((0, -0.42, 0.2)), star(0.3, 0.14), 0.07, GOLD, 0.02, metal=0.6, rough=0.25)
        grip(k, "3c78d8", "ffffff")
        k.ball((0, 0, -1.65), 0.48, GOLD, metal=0.7, rough=0.25)

    def twin(k):
        for s in (-1, 1):
            blade(k, [(0.3, 0.2, s * 0.3), (2.4, 0.26, s * 0.42), (4.2, 0.24, s * 0.36), (5.1, 0.01, s * 0.08)], 0.12, "ff8cc6", "ffe3f1", 0.4, rough=0.2)
        for h in (1.2, 2.1, 3.0):
            k.box((0, 0, h), (0.4, 0.1, 0.12), GOLD, bevel=0.03, metal=0.6, rough=0.25)
        flat(k.sub((0, 0, 0.15)), star(1.05, 0.5), 0.2, GOLD, 0.06, metal=0.6, rough=0.25)
        flat(k.sub((0, -0.2, 0.15)), star(0.55, 0.26), 0.06, "ff4f9c", 0.02, glow=0.8)
        grip(k, "7a2a78", "ffb3dc")
        flat(k.sub((0, 0, -1.7)), star(0.36, 0.17, turn=-90), 0.12, GOLD, 0.03, metal=0.6, rough=0.25)

    def comet(k):
        line = [(0.2 + t * 4.9, 0.5 * (1 - t ** 3) * (0.75 + 0.5 * math.sin(t * 3)) + 0.01, 0.9 * t * t - 0.15 * math.sin(t * 6)) for t in (i / 14 for i in range(15))]
        blade(k, line, 0.13, "ff7a24", "ffe07a", 0.3, rough=0.25)
        blade(k, [(h, w * 0.3 + 0.005, x - w * 0.12) for h, w, x in line[1:-2]], 0.16, "fff3b8", "ffc531", glow=1.5)
        for i in range(5):
            flat(k.sub((-0.45 + i * 0.05, 0, 0.9 + i * 0.75), (0, -58 + i * 6, 0)), [(0, -0.16), (0.95 - i * 0.12, 0), (0, 0.16)], 0.07, ("ff4a2a", "ff7a24")[i % 2], 0.02)
        k.ring((0, 0, 0.1), 0.62, 0.15, "7a2230", rot=(90, 0, 0), rough=0.3)
        k.ball((0, 0, 0.1), 0.7, "ffe07a", glow=2)
        grip(k, "3a1d2c", "ff9a3d")
        k.ball((0, 0, -1.65), 0.42, "ff7a24", glow=0.8)

    def knight(k):
        blade(k, [(0.3, 0.36, 0), (3.9, 0.42, 0), (4.5, 0.36, 0), (5.1, 0.02, 0)], 0.14, "8fa3c4", "f2f7ff", 0.5, metal=0.6, rough=0.22)
        k.box((0, 0, 1.9), (0.16, 0.36, 2.7), "2f7fe0", bevel=0.05, glow=0.7)
        for s in (-1, 1):  # wings for a guard
            for i, (l, a) in enumerate(((1.5, 18), (1.15, 38), (0.8, 60))):
                flat(k.sub((s * 0.2, 0, 0.12 + i * 0.05), (0, -a if s > 0 else a, 0)), [(0, -0.17), (s * l * 0.8, -0.13), (s * l, 0.12), (s * l * 0.7, 0.2), (0, 0.17)], 0.13 - i * 0.02, GOLD if i % 2 == 0 else "fff0b0", 0.04, metal=0.6, rough=0.25)
        k.cyl((0, 0, 0.2), 0.36, 0.5, GOLD, rot=(90, 0, 0), metal=0.6, rough=0.25)
        k.ball((0, -0.24, 0.2), (0.42, 0.2, 0.42), "2f9bff", glow=1.2)
        grip(k, "24448a", GOLD)
        k.cyl((0, 0, -1.65), 0.3, 0.28, GOLD, rot=(90, 0, 0), metal=0.6, rough=0.25)

    def thorn(k):
        rng = random.Random(6)
        for x, z, a, l, w, c in ((0, 0.2, 0, 4.9, 0.44, "b46bff"), (-0.3, 0.3, -10, 3.2, 0.3, "8a3df0"), (0.32, 0.3, 11, 2.6, 0.28, "d79bff"), (-0.45, 0.2, -28, 1.5, 0.22, "d79bff"), (0.5, 0.2, 32, 1.3, 0.2, "8a3df0")):
            crystal(k, (x, rng.uniform(-0.12, 0.12), z), (0, a, 15), l, w, c, glow=0.35)
        for s in (-1, 1):
            flat(k.sub((s * 0.25, 0, 0.1), (0, -s * 12, 0)), [(0, -0.2), (s * 0.8, -0.25), (s * 1.35, 0.4), (s * 0.7, 0.12), (0, 0.24)], 0.16, INK, 0.05, rough=0.3)
        k.ball((0, -0.12, 0.1), 0.6, "ff8df0", glow=2)
        grip(k, "3a2560", "b46bff")
        crystal(k, (0, 0, -1.4), (180, 0, 0), 0.7, 0.2, "d79bff", glow=0.6)

    def copy(k):
        k.cyl((0, 0, 2.6), 0.46, 4.2, "c9fbff", bevel=0.1, see=0.32, rough=0.05)
        k.ball((0, 0, 4.7), 0.92, "c9fbff", see=0.32, rough=0.05)
        k.cyl((0, 0, 2.1), 0.34, 3.2, "59e35c", bevel=0.08, glow=0.8)
        rng = random.Random(2)
        for i in range(12):
            k.ball((rng.uniform(-0.22, 0.22), -0.33, 0.8 + i * 0.27), rng.uniform(0.09, 0.2), "eaffd0", glow=1.5)
        for h in (0.55, 2.5, 4.35):
            k.ring((0, 0, h), 0.47, 0.09, "eef3fb", rough=0.3)
        person(k.sub((0, 0, 3.2), (0, 0, 0), 0.2), "7be05a", "4fae36", "2f7d2a", None, pose=(150, 150))
        k.box((0, 0, 0.18), (1.7, 0.7, 0.42), "eef3fb", bevel=0.14, rough=0.3)
        for s in (-1, 1):
            k.cyl((s * 0.95, 0, 0.18), 0.32, 0.5, "ff5a4d", rot=(0, 90, 0), bevel=0.06)
        for i, c in enumerate(("58e06f", "ffd23f", "ff5a4d")):
            k.cyl((-0.3 + i * 0.3, -0.38, 0.2), 0.09, 0.12, c, rot=(90, 0, 0), glow=1.5, bevel=0.01)
        grip(k, "3b4664", "59e35c")
        k.cyl((0, 0, -1.6), 0.28, 0.25, "ff5a4d", bevel=0.05)

    def show(draw):
        return lambda k: draw(k.sub((0, 0, 2.1), (0, 14, 0), 0.92))
    return [(n, show(d)) for n, d in (("CLOUD CLEAVER", cloud), ("TWIN STAR", twin), ("COMET EDGE", comet), ("WING KNIGHT", knight), ("CRYSTAL THORN", thorn), ("CLONE TUBE", copy))], 6, 4.6, 6.9, 3.4


def fists():
    def pair(draw):
        def both(k):
            for s in (-1, 1):
                draw(k.sub((s * 1.5, 0, 1.5), (0, 0, -s * 14)), s)
        return both

    def knuckles(k, color, size=(0.5, 0.75, 0.62), z=0.3, **kw):
        for i in range(4):
            k.box((-0.87 + i * 0.58, -1.05, z), size, color, bevel=0.14, **kw)

    def boulder(k, s):
        SURFACES["8f9bb0"] = SURFACES["aab4c6"] = "stone"
        k.box((0, 0, 0), (2.5, 2.1, 2.1), "8f9bb0", bevel=0.35)
        knuckles(k, "aab4c6", (0.54, 0.8, 0.95), 0.35)
        k.box((-s * 1.1, -0.85, -0.45), (0.7, 1.1, 0.7), "aab4c6", rot=(0, 0, s * 20), bevel=0.2)
        k.box((0, 0.2, 1.05), (2.2, 1.5, 0.22), "79cf52", bevel=0.1)
        for x, y in ((-0.7, -0.35), (0.3, -0.5), (0.9, -0.2)):
            k.ball((x, y, 1.05), (0.6, 0.5, 0.3), "8fe065")
        crack = ((-1.0, -0.35), (-0.62, -0.62), (-0.35, -0.42), (0.05, -0.75), (0.4, -0.5), (0.95, -0.7))
        for (x1, z1), (x2, z2) in zip(crack, crack[1:]):
            k.box(((x1 + x2) / 2, -1.04, (z1 + z2) / 2), (math.hypot(x2 - x1, z2 - z1) + 0.05, 0.05, 0.1), "ffb020", rot=(0, -math.degrees(math.atan2(z2 - z1, x2 - x1)), 0), bevel=0, glow=3)
        k.cyl((0, 1.25, 0), 1.15, 0.6, GOLD, rot=(90, 0, 0), bevel=0.1, metal=0.6, rough=0.25)

    def boxing(k, s):
        k.ball((0, -0.25, 0.1), (2.7, 2.5, 2.4), "ff3b4e", rough=0.18)
        k.ball((-s * 1.05, -0.6, 0.35), (0.95, 1.5, 0.95), "ff5a68", rough=0.18)
        k.cyl((0, 1.15, 0), 0.95, 0.9, "ffffff", rot=(90, 0, 0), bevel=0.12)
        k.cyl((0, 1.5, 0), 1.0, 0.25, "ff3b4e", rot=(90, 0, 0), bevel=0.08)
        flat(k.sub((0, -1.42, 0.15), (-6, 0, 0)), star(0.72, 0.34), 0.1, GOLD, 0.03, metal=0.6, rough=0.25)
        for i in range(3):
            k.box((0, 0.35 + i * 0.32, 1.12 - i * 0.12), (0.7, 0.1, 0.1), "ffffff", rot=(0, 0, 25 if i % 2 else -25), bevel=0.03)

    def robo(k, s):
        k.box((0, 0.1, 0), (2.3, 1.9, 1.9), "e9eef7", bevel=0.28, rough=0.3)
        k.box((0, -0.2, 0.85), (1.9, 1.5, 0.35), "2f7fe0", bevel=0.12, rough=0.3)
        knuckles(k, "3b4664", (0.5, 0.7, 0.8), 0.3, metal=0.5, rough=0.3)
        for i in range(4):
            k.box((-0.87 + i * 0.58, -1.42, 0.3), (0.34, 0.08, 0.4), "5ff2ff", bevel=0.04, glow=3)
        k.box((-s * 1.15, -0.7, -0.4), (0.55, 1.1, 0.6), "3b4664", bevel=0.14)
        k.cyl((0, -0.2, 1.05), 0.5, 0.16, "5ff2ff", glow=2.5, bevel=0.03)
        k.ring((0, -0.2, 1.08), 0.56, 0.1, "ffffff")
        k.cyl((0, 1.25, 0), 0.8, 0.7, "3b4664", rot=(90, 0, 0))
        for a in range(4):
            k.cyl((0.85 * math.cos(R(45 + a * 90)), 1.15, 0.85 * math.sin(R(45 + a * 90))), 0.16, 0.9, GOLD, rot=(90, 0, 0), bevel=0.03, metal=0.6, rough=0.25)

    def lion(k, s):
        for i in range(14):
            a = i * 360 / 14
            flat(k.sub((0, -0.55, 0.1), (0, a, 0)), [(-0.36, 0.85), (0, 1.75), (0.36, 0.85)], 0.24, ("ff8a24", "e8621a")[i % 2], 0.06)
        k.ball((0, -0.45, 0.1), (2.3, 1.7, 2.2), GOLD, rough=0.3)
        k.ball((0, -1.2, -0.25), (1.15, 0.7, 0.8), "fff0c4")
        k.ball((0, -1.55, -0.02), (0.42, 0.25, 0.28), "5a2a1c")
        for e in (-1, 1):
            k.ball((e * 0.5, -1.13, 0.45), (0.3, 0.2, 0.42), INK, rough=0.1)
            k.ball((e * 0.46, -1.23, 0.55), 0.12, "ffffff", glow=1)
            k.ball((e * 0.85, -0.5, 1.05), 0.6, GOLD)
            k.cyl((e * 0.28, -1.42, -0.62), 0.1, 0.34, "ffffff", rot=(180, 0, 0), top=0.01, sides=8, bevel=0)
        k.cyl((0, 0.7, 0), 0.95, 1.1, "c8283c", rot=(90, 0, 0), bevel=0.1)
        k.cyl((0, 1.2, 0), 1.08, 0.3, GOLD, rot=(90, 0, 0), bevel=0.08, metal=0.6, rough=0.25)
    return [("MOSS BOULDERS", pair(boulder)), ("CHAMPION GLOVES", pair(boxing)), ("ROBO KNUCKLES", pair(robo)), ("LION PAWS", pair(lion))], 4, 6.9, 3.6, 1.7


def staffs():
    def hat(k, cloth, dark, band, tip):
        k.cyl((0, 0, 0.08), 1.6, 0.16, dark, bevel=0.06)
        x = z = 0
        for i in range(5):
            w = 0.95 - i * 0.19
            h = k.sub((x, 0, 0.45 + z), (0, i * 11, 0))
            h.cyl((0, 0, 0), w, 0.66, cloth, top=w - 0.17, bevel=0.03)
            x += 0.09 * i
            z += 0.5 - i * 0.03
        k.cyl((0, 0, 0.32), 1.0, 0.3, band, bevel=0.05, metal=0.5, rough=0.3)
        tip(k.sub((x + 0.12, 0, z + 0.45)))

    def pole(k, color, wrap, high=4.4):
        k.cyl((0, 0, high / 2), 0.15, high, color, bevel=0.02)
        for i in range(6):
            k.ring((0, 0, 1.2 + i * 0.2), 0.16, 0.05, wrap, rot=(16, 0, 0))
        k.cyl((0, 0, 0.12), 0.22, 0.24, wrap, bevel=0.04)

    def moon(k):
        pole(k, "4a2f9c", GOLD)
        moon_ = k.sub((-0.1, 0, 5.5), (0, -28, 0))
        out = [(1.25 * math.cos(R(54.4 + i * 251.2 / 24)), 1.25 * math.sin(R(54.4 + i * 251.2 / 24))) for i in range(25)]
        inn = [(0.543 + 1.033 * math.cos(R(280.3 - i * 200.6 / 24)), 1.033 * math.sin(R(280.3 - i * 200.6 / 24))) for i in range(1, 24)]
        n, shape_ = len(out), out + inn[::1]
        for i in range(24):  # wedge by wedge, so the hollow side stays clean
            a, b = out[i], out[i + 1]
            c, d = ([out[24]] + inn + [out[0]])[23 - i], ([out[24]] + inn + [out[0]])[24 - i]
            flat(moon_, [p for j, p in enumerate((a, b, c, d)) if p not in (a, b, c, d)[:j]], 0.2, "ffd95a", 0, glow=0.35)
        flat(k.sub((0.25, 0, 5.6)), star(0.52, 0.22), 0.16, "ffffff", 0.03, glow=1.6)
        for x, z in ((-1.15, 6.4), (0.9, 6.7), (-1.35, 5)):
            flat(k.sub((x, 0, z)), star(0.22, 0.09, 4), 0.06, "bfe6ff", 0, glow=2)

    def planet(k):
        pole(k, "e9eef7", "2f7fe0")
        for s in (-1, 1):
            flat(k.sub((0, 0, 4.3)), [(s * 0.1, 0), (s * 0.75, 0.35), (s * 1.0, 1.0), (s * 0.8, 0.9), (s * 0.55, 0.55), (s * 0.1, 0.3)], 0.12, "2f7fe0", 0.04)
        k.ball((0, 0, 5.5), 1.5, "ff9a4a", rough=0.4)
        for z, w in ((5.75, 0.71), (5.35, 0.735)):
            k.ring((0, 0, z), w, 0.06, "ffd08a")
        k.ring((0, 0, 5.5), 1.2, 0.09, "fff0c4", rot=(20, 18, 0), glow=0.8)
        k.ring((0, 0, 5.5), 1.42, 0.05, "7fd0ff", rot=(20, 18, 0), glow=1.5)
        k.ball((1.25, -0.5, 5.9), 0.36, "7fe0ff", glow=1)

    def bloom(k):
        pole(k, "3f9a52", "ffd3f0")
        for ring_, n, tilt, l, c in ((0, 7, 62, 1.3, "ff7ac8"), (1, 6, 34, 1.4, "ffb3e2"), (2, 4, 12, 1.4, "ffe3f6")):
            for i in range(n):
                crystal(k.sub((0, 0, 4.5), (0, 0, i * 360 / n + ring_ * 25)), (0, 0, 0), (0, tilt, 0), l, 0.28, c, glow=0.35)
        k.ball((0, -0.1, 5.3), 0.5, "fff3a0", glow=2.5)
        for z, s in ((2.9, -1), (3.6, 1)):
            flat(k.sub((s * 0.12, 0, z), (0, -s * 30, 0)), [(0, 0), (s * 0.5, 0.25), (s * 1.0, 0.05), (s * 0.5, -0.2)], 0.05, "6fd06a", 0.02)

    def lantern(k):
        pole(k, "6a3d26", "ff5a4d", 5.2)
        k.box((0.45, 0, 5.2), (1.3, 0.22, 0.24), "6a3d26", bevel=0.06)
        k.cyl((0.95, 0, 5.0), 0.03, 0.4, GOLD)
        k.cyl((0.95, 0, 4.85), 0.5, 0.18, GOLD, bevel=0.05, top=0.25, metal=0.6, rough=0.25)
        k.ball((0.95, 0, 4.3), (0.98, 0.98, 1.0), "8df3ff", see=0.4, rough=0.05)
        flat(k.sub((0.95, 0, 4.3)), star(0.42, 0.19), 0.12, "fff3a0", 0.03, glow=3)
        k.cyl((0.95, 0, 3.78), 0.36, 0.16, GOLD, bevel=0.04, metal=0.6, rough=0.25)
        for i in range(3):
            k.box((0.8 + i * 0.15, 0, 3.5), (0.07, 0.07, 0.42), "ff5a4d", bevel=0.01)

    def both(draw, *cloth):
        def show(k):
            draw(k.sub((-1.15, 0, 0), (0, -5, 0), 0.92))
            hat(k.sub((1.45, -0.4, 0.3), (0, 0, 0), 0.98), *cloth)
        return show
    def tipstar(k):
        flat(k, star(0.32, 0.14), 0.09, GOLD, 0.02, glow=0.8)
    def tipball(c):
        return lambda k: k.ball((0, 0, 0), 0.42, c, glow=0.8)
    return [
        ("MOON AND STAR", both(moon, "5b35d0", "3c2098", GOLD, tipstar)),
        ("LITTLE PLANET", both(planet, "2f6fe0", "1d469c", "ff9a4a", tipball("7fe0ff"))),
        ("CRYSTAL BLOOM", both(bloom, "ff7ac8", "c2408f", "ffffff", tipball("fff3a0"))),
        ("STAR LANTERN", both(lantern, "2a8f86", "17605a", "ff5a4d", tipstar)),
    ], 4, 6.2, 7.2, 3.5


def stands():
    def prize(k):
        blade(k, [(0.3, 0.3, 0), (2.4, 0.36, 0), (3.1, 0.02, 0)], 0.12, "ffe27a", "fff8d8", 0.5, glow=0.4)
        k.box((0, 0, 0.2), (1.3, 0.3, 0.26), GOLD, bevel=0.07, metal=0.6, rough=0.25)
        k.cyl((0, 0, -0.3), 0.13, 0.8, WOOD)

    def castle(k):
        SURFACES["98a2b8"] = SURFACES["b9c2d4"] = "stone"
        k.cyl((0, 0, 0.35), 2.6, 0.7, "98a2b8", sides=8, bevel=0.12)
        k.cyl((0, 0, 1.0), 2.05, 0.7, "b9c2d4", sides=8, bevel=0.12)
        k.cyl((0, 0, 1.42), 2.2, 0.2, GOLD, sides=8, bevel=0.06, metal=0.6, rough=0.25)
        for i in range(8):
            a = R(22.5 + i * 45)
            k.box((2.35 * math.cos(a), 2.35 * math.sin(a), 0.95), (0.55, 0.55, 0.65), "b9c2d4", rot=(0, 0, math.degrees(a)), bevel=0.08)
        flat(k.sub((0, -2.0, 0.75), (-8, 0, 0)), [(-0.7, 0.75), (0.7, 0.75), (0.7, -0.5), (0, -0.95), (-0.7, -0.5)], 0.07, "e0344a", 0.03)
        flat(k.sub((0, -2.12, 0.95), (-8, 0, 0)), star(0.4, 0.18), 0.05, GOLD, 0.02, glow=0.4)
        prize(k.sub((0, 0, 2.2)))

    def lab(k):
        k.cyl((0, 0, 0.25), 2.5, 0.5, "3b4664", bevel=0.12)
        k.cyl((0, 0, 0.75), 2.2, 0.6, "eef3fb", top=1.8, bevel=0.1, rough=0.3)
        k.ring((0, 0, 0.55), 2.32, 0.12, "5ff2ff", glow=3)
        k.cyl((0, 0, 1.12), 1.45, 0.16, "5ff2ff", glow=2, bevel=0.03)
        k.cyl((0, 0, 2.9), 1.3, 3.5, "8df3ff", top=1.7, bevel=0, see=0.16, glow=0.6)
        for i in range(4):
            a = R(45 + i * 90)
            k.box((2.05 * math.cos(a), 2.05 * math.sin(a), 0.85), (0.8, 0.5, 0.9), "2f7fe0", rot=(0, 0, math.degrees(a)), bevel=0.14)
        k.ring((0, 0, 4.4), 1.6, 0.07, "5ff2ff", glow=3)
        prize(k.sub((0, 0, 2.4)))

    def chest(k):
        SURFACES["9a5f34"] = "wood"
        k.box((0, 0, 0.8), (3.9, 2.9, 1.5), "9a5f34", bevel=0.15)
        for x in (-1.6, 0, 1.6):
            k.box((x, 0, 0.8), (0.4, 3.05, 1.62), GOLD, bevel=0.07, metal=0.6, rough=0.25)
        k.box((0, -1.55, 1.15), (0.85, 0.24, 0.9), "e0344a", bevel=0.1)
        k.cyl((0, -1.7, 1.2), 0.15, 0.1, INK, rot=(90, 0, 0), bevel=0)
        rng = random.Random(4)
        for i in range(46):
            a, d = rng.uniform(0, 6.28), rng.uniform(0, 1) ** 0.6
            k.cyl((1.65 * d * math.cos(a), 1.15 * d * math.sin(a), 1.7 + (1 - d) * 0.75), 0.3, 0.1, rng.choice((GOLD, "ffe27a", "ffb020")), rot=(rng.uniform(-40, 40), rng.uniform(-40, 40), 0), bevel=0.02, metal=0.6, rough=0.25)
        for x, y, c in ((-1.1, -0.8, "ff4f9c"), (1.1, -0.7, "4db4ff"), (0.6, -1.0, "59e35c")):
            crystal(k, (x, y, 1.65), (0, x * 15, 0), 0.7, 0.26, c, glow=0.5)
        prize(k.sub((0, 0, 2.7)))

    def island(k):
        for i, (r, z) in enumerate(((0.5, 0.35), (1.15, 0.85), (1.85, 1.4))):
            k.cyl((0, 0, z), r * 0.75, 0.62, ("7a5238", "8a5f40", "9a6c48")[i], top=r, sides=9, rot=(0, 0, i * 17), bevel=0.05)
        k.cyl((0, 0, 1.95), 2.3, 0.5, "79d65a", sides=11, bevel=0.15)
        for x, y, l, c in ((-1.6, -0.7, 1.3, "b46bff"), (-1.25, -1.1, 0.8, "d79bff"), (1.65, -0.5, 1.1, "5fd0ff"), (1.3, -1.1, 0.7, "a8ecff")):
            crystal(k, (x, y, 2.1), (0, x * 9, 0), l, 0.24, c, glow=0.5)
        for x, y, c in ((-0.5, -1.7, "ff7ac8"), (0.4, -1.8, "ffe27a"), (0.9, -1.55, "ffffff")):
            k.ball((x, y, 2.3), 0.28, c)
        for x, z, s in ((-2.3, 0.6, 0.9), (-1.8, 0.45, 1.2), (2.1, 0.7, 1.0), (1.6, 0.4, 1.2)):
            k.ball((x, -0.6, z), (s * 1.3, s, s * 0.7), "ffffff", rough=1)
        prize(k.sub((0, 0, 3.0)))
    return [("CASTLE STEP", castle), ("CLONE LAB", lab), ("TREASURE CHEST", chest), ("SKY ISLAND", island)], 4, 6.6, 6.4, 3.1


bpy.ops.wm.read_factory_settings(use_empty=True)
designs, columns, wide, tall, middle = {"swords": swords, "fists": fists, "staffs": staffs, "stands": stands}[PICK]()
CARDS = ("4aa8f0", "f06aa6", "ff9a3d", "4cc46a", "9a6cf0", "2fb8b0")
for i, (name, draw) in enumerate(designs):
    stage = Kit((i - (columns - 1) / 2) * wide, 0, 0)
    stage.box((0, 5, middle - 0.5), (wide - 0.3, 0.2, tall + 1.6), CARDS[i % 6], bevel=0.09)
    stage.cyl((0, 4.85, middle + 0.2), wide * 0.42, 0.1, "ffffff", rot=(90, 0, 0), see=0.22, bevel=0)
    draw(stage.sub((0, 0, 0), (0, 0, 22 if PICK != "staffs" else 12)))
    stage.text((0, 1.6 - 3, middle - 0.5 - tall / 2 - 0.42), f"{i + 1}. {name}", min(0.56, wide / len(name) * 1.25), "ffffff", glow=1)

for turn, power, tint, shade in (((50, 8, -30), 3.2, (1, 0.97, 0.92), True), ((62, 0, 130), 2.0, (0.65, 0.8, 1), False), ((80, 0, 8), 1.0, (1, 1, 1), False)):
    bpy.ops.object.light_add(type="SUN", rotation=tuple(R(a) for a in turn))
    lamp = bpy.context.object.data
    lamp.energy, lamp.color, lamp.use_shadow, lamp.angle = power, tint, shade, 0.2
scene = bpy.context.scene
scene.world = bpy.data.worlds.new("w")
scene.world.use_nodes = True
bg = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (*lin("9db4e8"), 1)
bg.inputs[1].default_value = 0.6
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.type = "ORTHO"
width, height = columns * wide, tall + 1.9
cam.data.ortho_scale = max(width, height)
cam.data.clip_end = 500
e = R(7)
cam.location = Vector((0, 0, middle - 0.5)) + Vector((0, -math.cos(e), math.sin(e))) * 60
cam.rotation_euler = (R(90) - e, 0, 0)
scene.render.resolution_x, scene.render.resolution_y = 2000, int(2000 * height / width)
for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = engine
        break
    except TypeError:
        pass
scene.eevee.taa_render_samples = 48
scene.view_settings.view_transform = "Standard"
scene.render.filepath = os.path.join(OUT, f"gear-{PICK}.png")
bpy.ops.render.render(write_still=True)
