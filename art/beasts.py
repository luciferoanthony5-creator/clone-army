"""The crater bosses, our own designs: art/export/beasts.fbx and beasts.json, which
scripts/import-models.js uploads, and a picture of them in options/bosses.png.

  blender --background --factory-startup --python art/beasts.py [-- picture]

Every body part that moves is a "node" with a pivot; a node has one mesh for each kind of surface.
Studs; x is right, -y is the front, z is up. client/Beasts.luau moves the nodes.
"""
import bpy, bmesh, json, math, os, random, sys
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
FOLDER = os.path.join(HERE, "export")
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(4)
pieces, nodes = {}, {}
beast = ""


def rgb(text):
    return tuple(int(text[i:i + 2], 16) / 255 for i in (0, 2, 4))


def mix(a, b, t):
    t = max(0, min(1, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def node(name, parent, at):
    nodes.setdefault(beast, {})[name] = {"parent": parent, "at": at}


def keep(o, on, kind, paint):
    """Colours each face with paint(middle, normal) and files the mesh under its node."""
    mesh = o.data
    mesh.transform(o.matrix_world)
    o.matrix_world = Matrix.Identity(4)
    mesh.materials.clear()
    for old in list(mesh.color_attributes):
        mesh.color_attributes.remove(old)
    layer = mesh.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    for face in mesh.polygons:
        face.use_smooth = False
        color = paint(face.center, face.normal) if callable(paint) else rgb(paint)
        shade = 1 + rng.uniform(-0.05, 0.05)
        for corner in face.loop_indices:
            layer.data[corner].color_srgb = (*(min(1, c * shade) for c in color), 1)
    pieces.setdefault((beast, on, kind), []).append(o)
    return o


def new(build):
    mesh = bpy.data.meshes.new("m")
    b = bmesh.new()
    build(b)
    b.to_mesh(mesh)
    b.free()
    o = bpy.data.objects.new("o", mesh)
    bpy.context.scene.collection.objects.link(o)
    return o


def turn(x=0, y=0, z=0):
    return Matrix.Rotation(math.radians(z), 4, "Z") @ Matrix.Rotation(math.radians(y), 4, "Y") @ Matrix.Rotation(math.radians(x), 4, "X")


def ball(at, size, rot=(0, 0, 0), detail=2):
    m = Matrix.Translation(at) @ turn(*rot) @ Matrix.Diagonal((*size, 1))
    return new(lambda b: bmesh.ops.create_icosphere(b, subdivisions=detail, radius=1, matrix=m))


def block(at, size, rot=(0, 0, 0), bevel=0.15):
    m = Matrix.Translation(at) @ turn(*rot) @ Matrix.Diagonal((*size, 1))
    def build(b):
        bmesh.ops.create_cube(b, size=1, matrix=m)
        if bevel:
            bmesh.ops.bevel(b, geom=b.edges[:], offset=bevel, segments=1, affect="EDGES")
    return new(build)


def cone(a, b_, wide, tip=0, sides=6):
    """A tapered bar from one spot to another."""
    a, b_ = Vector(a), Vector(b_)
    way = b_ - a
    m = Matrix.Translation((a + b_) / 2) @ way.to_track_quat("Z", "Y").to_matrix().to_4x4()
    return new(lambda b: bmesh.ops.create_cone(b, cap_ends=True, segments=sides, radius1=wide, radius2=max(tip, 0.02), depth=way.length, matrix=m))


def horn(on, spots, wide, paint, kind="plain", sides=6):
    for i in range(len(spots) - 1):
        a, b = wide * (1 - i / (len(spots) - 1)), wide * (1 - (i + 1) / (len(spots) - 1))
        keep(cone(spots[i], spots[i + 1], a, b, sides), on, kind, paint)


def sculpt(on, shapes, paint, faces=900, voxel=0.45, rough=0.0, grain=2.5, kind="plain"):
    """Melts shapes into one body, roughens it and cuts it down to big facets, like carved stone."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in shapes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = shapes[0]
    if len(shapes) > 1:
        bpy.ops.object.join()
    o = bpy.context.object
    melt = o.modifiers.new("r", "REMESH")
    melt.mode, melt.voxel_size = "VOXEL", voxel
    soft = o.modifiers.new("s", "SMOOTH")
    soft.factor, soft.iterations = 0.6, 5
    bpy.ops.object.convert(target="MESH")
    if rough:
        for v in o.data.vertices:
            v.co += v.normal * noise.noise(v.co / grain) * rough
    cut = o.modifiers.new("d", "DECIMATE")
    cut.ratio = min(1, faces / max(1, sum(len(p.vertices) - 2 for p in o.data.polygons)))
    bpy.ops.object.convert(target="MESH")
    return keep(o, on, kind, paint)


def eye(on, at, size, tilt, color):
    """A glowing eye in a dark socket, with its heavy lid."""
    s = 1 if at[0] > 0 else -1
    keep(ball(at, (size * 1.25, size * 0.5, size * 1.05), (0, 0, s * 24), 2), on, "plain", "17141f")
    keep(ball((at[0] + s * 0.02, at[1] - size * 0.28, at[2]), (size * 0.95, size * 0.42, size * 0.72), (0, 0, s * 24), 2), on, "neon", color)
    return keep(block((at[0], at[1] - size * 0.35, at[2] + size * 0.75), (size * 2.7, size * 1.1, size * 0.6), (0, s * -tilt, s * 22), 0.1), on, "plain", BROW)


# --- Old Kaboom: a tortoise that carries a live volcano ----------------------------------------
beast, BROW = "Old Kaboom", "4d6a45"
ROCK, ROCK2, ASH = rgb("6b5a5e"), rgb("8c7672"), rgb("41373f")
HIDE, HIDE2, MOSS = rgb("7f9c63"), rgb("5a7a50"), rgb("8fce52")


def hide(p, n):
    return mix(HIDE2, HIDE, 0.5 + n.z * 0.6 + noise.noise(p / 2) * 0.4)


def rock(p, n):
    if p.z < 12.5 and n.z > 0.35 + noise.noise(p / 3) * 0.3:
        return mix(MOSS, rgb("5fa83c"), 0.5 + noise.noise(p))
    return mix(ASH, mix(ROCK, ROCK2, n.z + 0.4), (24 - p.z) / 9 + noise.noise(p / 2) * 0.5)


node("body", None, (0, 0, 7))
sculpt("body", [ball((0, 0, 6.6), (9.5, 11.5, 3.6))], lambda p, n: mix(rgb("d9b873"), HIDE2, n.z + 0.7), 500)
node("shell", "body", (0, 0, 8))
hill = [ball((0, 0.5, 8), (12.2, 13.6, 3.2), detail=3)]
for i in range(9):
    z = 8 + i * 1.6
    r = 11 * (1 - i / 9) ** 1.35 + 3.2
    hill.append(ball((rng.uniform(-0.5, 0.5), 0.5, z), (r, r * 1.08, 1.7), (0, 0, i * 31), 2))
for i in range(11):  # ridges that run down the sides
    a = i / 11 * math.tau
    hill.append(cone((math.cos(a) * 11.6, 0.5 + math.sin(a) * 12.8, 7.6), (math.cos(a) * 3, 0.5 + math.sin(a) * 3.2, 21.5), 2.1, 0.9))
sculpt("shell", hill, rock, 2600, 0.5, 1.1, 2.2)
crater = keep(ball((0, 0.5, 22.2), (3.1, 3.2, 1.2)), "shell", "neon", "ffb52e")
for i in range(12):  # broken teeth round the crater
    a = i / 12 * math.tau
    r = 3.9 + rng.uniform(-0.2, 0.3)
    keep(cone((math.cos(a) * r, 0.5 + math.sin(a) * r, 20.6), (math.cos(a) * r * 0.96, 0.5 + math.sin(a) * r * 0.96, 23.4 + rng.uniform(-0.5, 1.6)), 1.35, 0.4, 5), "shell", "plain", "4a3f47")
for i in range(8):  # lava that has run down between the ridges
    a = (i + 0.5) / 8 * math.tau + rng.uniform(-0.1, 0.1)
    spots, r, end = [], 3.2, rng.choice((9.5, 12, 14))
    z = 22.6
    while z > end:
        r = 3.6 + 9.6 * ((22.6 - z) / 14.2) ** 1.55
        spots.append(Vector((math.cos(a) * r, 0.5 + math.sin(a) * r * 1.06, z)))
        a += rng.uniform(-0.09, 0.09)
        z -= 1.7
    for j in range(len(spots) - 1):
        keep(cone(spots[j], spots[j + 1] + (spots[j + 1] - spots[j]) * 0.1, 1.0 - j * 0.07, 0.95 - j * 0.07, 5), "shell", "neon", "ff6a1c" if j % 3 else "ff9a2a")
for x, y, s in ((-8.5, -7.5, 1), (9.4, -4.5, 1.2), (-10.4, 4, 1.25), (7.6, 8.8, 1), (-5.6, 11.4, 0.9), (10.6, 3.4, 0.8)):  # little pines
    z = 9.6
    keep(cone((x, y, z - 0.8), (x, y, z + 1.4 * s), 0.35, 0.25, 5), "shell", "plain", "6b4a34")
    for j in range(3):
        keep(cone((x, y, z + (0.8 + j) * s), (x, y, z + (2.6 + j) * s), (1.5 - j * 0.36) * s, 0, 6), "shell", "plain", ("2f7a48", "38904f", "46a659")[j])
for i in range(16):  # the scalloped rim
    a = i / 16 * math.tau
    keep(ball((math.cos(a) * 11.9, 0.5 + math.sin(a) * 13.4, 7.4), (2.5, 2.0, 1.3), (0, 0, math.degrees(a) + 90), 1), "shell", "plain", ("5b4c55", "6d5b60")[i % 2])
for i, (x, y) in enumerate(((-7.6, -8), (7.6, -8), (-7.6, 8.4), (7.6, 8.4)), 1):
    node(f"leg{i}", "body", (x, y, 6.4))
    s = 1 if x > 0 else -1
    sculpt(f"leg{i}", [ball((x, y, 5), (2.9, 3, 3.6)), cone((x + s * 0.5, y, 4.5), (x + s * 0.9, y - 0.5, 0.5), 2.6, 3.2, 9), ball((x + s * 0.9, y - 0.6, 0.9), (3.3, 3.6, 1.1))], hide, 420, 0.4, 0.5, 1.6)
    for t in (-1, 0, 1):
        keep(cone((x + s * 0.9 + t * 1.7, y - 3.1 + abs(t) * 0.5, 0.95), (x + s * 0.9 + t * 1.9, y - 4.9 + abs(t) * 0.6, 0.25), 0.85, 0.2, 5), f"leg{i}", "plain", "efe3c4")
node("neck1", "body", (0, -9, 7.2))
sculpt("neck1", [cone((0, -8, 7), (0, -14, 9), 3.3, 2.7, 10)], hide, 260, 0.45, 0.6, 1.4)
node("head1", "neck1", (0, -13.6, 9.4))
sculpt("head1", [ball((0, -15.4, 10.4), (3.9, 3.9, 3.2)), ball((0, -18.2, 9.9), (2.9, 2.6, 2.1)), cone((0, -18.6, 10.2), (0, -21, 8.4), 1.9, 0.7, 8), ball((-2.6, -15.6, 9.4), (1.7, 2, 1.7)), ball((2.6, -15.6, 9.4), (1.7, 2, 1.7))],
       lambda p, n: mix(rgb("e6c878"), hide(p, n), (p.y + 20.2) / 1.6) if p.z < 11 else hide(p, n), 900, 0.32, 0.35, 1.3)
for s in (-1, 1):
    eye("head1", (s * 2.75, -17.5, 11.7), 0.95, 24, "ffcf3a")
    keep(cone((s * 1.0, -20.2, 10.6), (s * 1.05, -20.45, 10.55), 0.28, 0.2, 6), "head1", "plain", "2a2430")
    horn("head1", [(s * 2.8, -13.6, 12.6), (s * 4.2, -12.4, 13.8), (s * 4.9, -12.6, 15.6)], 0.95, "4a3f47")
for i in range(3):
    keep(cone((0, -16.6 + i * 1.7, 13), (0, -16.1 + i * 1.7, 14.9 - i * 0.2), 0.85, 0, 5), "head1", "plain", "4a3f47")
node("jaw1", "head1", (0, -14.6, 8.6))
sculpt("jaw1", [ball((0, -16.4, 7.7), (2.8, 3.4, 1.15))], lambda p, n: mix(rgb("d9b873"), HIDE2, n.z), 160, 0.35)
keep(ball((0, -16.6, 8.55), (1.9, 2.5, 0.4)), "jaw1", "neon", "ff7a22")
node("tail1", "body", (0, 11, 6.6))
sculpt("tail1", [cone((0, 10.5, 6.6), (0, 17, 3.6), 2.3, 0.6, 8)], hide, 160, 0.4, 0.4)
for i in range(3):
    keep(cone((0, 12.6 + i * 1.5, 7 - i * 0.75), (0, 13.6 + i * 1.5, 8.8 - i * 0.9), 0.75, 0, 5), "tail1", "plain", "4a3f47")

# --- King Gloop: a crowned slime with the clones he swallowed ----------------------------------
beast, BROW = "King Gloop", "1f9c6c"
JELLY, JELLY2, SHINE = rgb("38c98a"), rgb("1a8f78"), rgb("a8ffce")


def jelly(p, n):
    return mix(JELLY2, mix(JELLY, SHINE, n.z * 0.9 - 0.45), p.z / 9 + 0.1)


node("body", None, (0, 0, 0))
drops = [ball((0, 0, 7.6), (9.4, 8.8, 8.8), detail=3), ball((0, 0, 3.4), (11.2, 10.6, 3.6), detail=3)]
for i in range(13):  # the skirt of drips on the ground
    a = i / 13 * math.tau
    r = 10.6 + rng.uniform(-0.6, 1.2)
    drops.append(ball((math.cos(a) * r, math.sin(a) * r * 0.95, 1.2), (2.6, 2.6, rng.uniform(1.3, 2.2))))
for x, y, z, r in ((-5.6, -4, 13, 2.4), (6.2, 2, 12.4, 2.8), (1, 6, 13.4, 2.6)):
    drops.append(ball((x, y, z), (r, r, r)))
sculpt("body", drops, jelly, 2200, 0.5, 0.5, 3, "jelly")


def swallowed(x, y, z, rot, color):
    """A clone adrift in the jelly: block body, like the ones players make."""
    m = Matrix.Translation((x, y, z)) @ turn(*rot)
    for at, size, shade in (((0, 0, 0), (2, 1, 2), 1), ((0, 0, 1.7), (1.2, 1.2, 1.2), 1.2), ((-1.5, -0.3, 0.6), (0.9, 0.9, 2), 0.9), ((1.5, 0.2, 0.2), (0.9, 0.9, 2), 0.9), ((-0.5, 0, -1.9), (0.9, 0.9, 2), 0.75), ((0.5, -0.4, -1.8), (0.9, 0.9, 2), 0.75)):
        o = block(at, size, bevel=0.12)
        o.matrix_world = m
        keep(o, "inside", "plain", lambda p, n, c=rgb(color), s=shade: tuple(min(1, v * s) for v in c))


node("inside", "body", (0, 0, 7))
swallowed(-4.6, -3.6, 5.4, (20, 35, 30), "5b8cff")
swallowed(4.8, -3.2, 5, (-30, -50, -20), "ff7a5c")
swallowed(0.4, 3.4, 9.6, (70, 10, 40), "ffd257")
swallowed(5.2, 2.4, 9.4, (10, 160, 10), "c58bff")
keep(ball((0, -4.6, 3.9), (2, 2, 2)), "inside", "neon", "eaff6a")  # his heart: the weak spot
node("head1", "body", (0, 0, 8))
for s in (-1, 1):  # frog-like eyes that stand out of the top
    keep(ball((s * 4.1, -6.4, 12.9), (2.5, 2.2, 2.7), detail=3), "head1", "plain", "f6fff4")
    keep(ball((s * 3.8, -8.2, 12.7), (1.25, 0.7, 1.6), detail=2), "head1", "plain", "17141f")
    keep(ball((s * 3.8 - 0.4, -8.8, 13.4), (0.4, 0.3, 0.5), detail=1), "head1", "neon", "ffffff")
    keep(ball((s * 4.0, -6.8, 14.3), (2.9, 2.6, 1.7), (0, s * -24, 0), 2), "head1", "plain", "23a674")
node("jaw1", "head1", (0, -7.6, 8.6))
keep(ball((0, -8.7, 7.7), (4.5, 1.1, 1.9), (-14, 0, 0), 3), "jaw1", "plain", "12403f")
keep(ball((0, -9.3, 6.9), (2.5, 0.9, 0.9), (-14, 0, 0), 2), "jaw1", "plain", "ff6f91")
for x in (-3.1, -1.7, 1.7, 3.1):
    keep(cone((x, -9.5, 9.2 - abs(x) * 0.12), (x * 0.96, -9.8, 7.7), 0.6, 0.1, 5), "jaw1", "plain", "fffbe8")
node("crown", "head1", (0, 0.4, 15.8))
keep(cone((0, 0.4, 15.4), (0, 0.4, 17.6), 4.2, 4.6, 14), "crown", "plain", lambda p, n: mix(rgb("d8901c"), rgb("ffd23f"), n.z + 0.6 - n.y * 0.4))
keep(cone((0, 0.4, 15), (0, 0.4, 15.9), 4.9, 4.9, 14), "crown", "plain", "c63a5f")
for i in range(7):
    a = i / 7 * math.tau - math.pi / 2
    x, y = math.cos(a), math.sin(a)
    keep(cone((x * 4.0, 0.4 + y * 4.0, 17), (x * 5, 0.4 + y * 5, 21), 1.5, 0.15, 4), "crown", "plain", "ffc832")
    keep(ball((x * 5, 0.4 + y * 5, 21.2), (0.6, 0.6, 0.6), detail=1), "crown", "neon", ("ff4f7d", "5fd0ff")[i % 2])
    keep(ball((x * 4.55, 0.4 + y * 4.55, 16.8), (0.75, 0.75, 0.9), detail=1), "crown", "neon", ("5fd0ff", "ff4f7d")[i % 2])
for i, s in enumerate((-1, 1), 1):  # arms that end in heavy fists
    node(f"arm{i}", "body", (s * 8.4, -2, 8.2))
    sculpt(f"arm{i}", [cone((s * 7.6, -1.6, 8.4), (s * 12.6, -5.2, 5.6), 2.0, 1.7, 10), ball((s * 13.4, -6.2, 4.8), (3, 3, 2.7)), ball((s * 12.2, -8.6, 4.4), (1.2, 1.4, 1.2)), ball((s * 14, -8.8, 4.4), (1.2, 1.4, 1.2)), ball((s * 15.6, -8, 4.6), (1.1, 1.3, 1.2))], jelly, 420, 0.42, 0.3, 2, "jelly")

# --- Bonejaw: an old tyrant in armour of bone and basalt ------------------------------------------
beast, BROW = "Bonejaw", "3b2f2c"
SKIN, SKIN2, PALE = rgb("6a5444"), rgb("3a3030"), rgb("a58a68")
BONE, BONE2, SLAB = rgb("d8c7a2"), rgb("8d7552"), rgb("393540")


def scales(p, n):
    if n.z < -0.35:
        return mix(PALE, SKIN, 0.3 + noise.noise(p / 1.5) * 0.6)  # a lighter belly
    band = noise.noise(Vector((p.x * 0.25, p.y * 0.55, p.z * 0.2 + 3)))
    dark = mix(SKIN, SKIN2, 0.35 + n.z * 0.4 + band * 1.1)
    return mix(dark, rgb("7d3f30"), 0.8) if noise.noise(p * 0.8 + Vector((9, 0, 0))) > 0.52 else dark  # old scars


def bone(p, n):
    return mix(BONE2, BONE, 0.55 + n.z * 0.4 + noise.noise(p * 1.4) * 0.7)


def slab(p, n):
    return mix(SLAB, rgb("6b6470"), 0.25 + n.z * 0.5 + noise.noise(p) * 0.6)


def plate(on, at, way, wide, tall):
    """A broken slab of basalt that has grown out of the hide, with a rim of bone."""
    a, w = Vector(at), Vector(way).normalized()
    keep(cone(a - w * 0.5, a + w * tall * 0.6, wide, wide * 0.72, 5), on, "plain", slab)
    keep(cone(a + w * tall * 0.5, a + w * tall + Vector((rng.uniform(-0.3, 0.3), 0.5, 0)), wide * 0.74, wide * 0.12, 5), on, "plain", slab)
    keep(cone(a - w * 0.5, a + w * 0.35, wide * 1.22, wide * 1.02, 6), on, "plain", bone)


node("body", None, (0, 2.6, 11))
sculpt("body", [ball((0, 3.4, 11.4), (4.7, 5.6, 4.9), detail=3), ball((0, -2.6, 12.4), (5.2, 5.8, 5.5), (10, 0, 0), 3), ball((0, -6.4, 14.2), (4.0, 3.6, 4.2), detail=3), ball((0, 0, 9), (3.8, 6, 3), detail=3),
                ball((-4.2, -5, 12.6), (2, 2.4, 2.6)), ball((4.2, -5, 12.6), (2, 2.4, 2.6))], scales, 2400, 0.42, 0.9, 1.5)
for i in range(6):  # great slabs down the spine, two rows of small ones beside them
    y = -6.6 + i * 2.7
    z = 17.6 - abs(i - 1.2) * 0.75
    plate("body", (0, y, z - 0.7), (0, 0.35, 1), 1.35 - abs(i - 2) * 0.12, 3.6 - abs(i - 2) * 0.5)
    for s in (-1, 1):
        plate("body", (s * 2.7, y + 1.1, z - 1.7), (s * 0.55, 0.3, 1), 0.85, 1.9 - abs(i - 2) * 0.2)
for s in (-1, 1):  # ribs of older kills, worn as armour
    for i in range(5):
        y = -5.2 + i * 1.75
        spots = [Vector((s * (2.4 + math.sin(t * 0.62) * 3.3), y + t * 0.28, 15.9 - t * 1.75)) for t in range(5)]
        for a, b in zip(spots, spots[1:]):
            k = spots.index(a)
            keep(cone(a, b + (b - a) * 0.12, 0.52 - k * 0.07, 0.45 - k * 0.07, 6), "body", "plain", bone)
for x, y, z in ((-3.6, -7.6, 14.8), (3.4, -7.8, 14.2), (1.2, -9.2, 12.8)):  # cracks in the chest that glow
    keep(cone((x, y, z), (x * 0.6, y - 0.5, z - 1.9), 0.3, 0.05, 4), "body", "neon", "ff5a2a")
node("neck1", "body", (0, -7, 15))
sculpt("neck1", [cone((0, -5.6, 14.4), (0, -10.6, 18.6), 3.5, 2.7, 12), ball((0, -8.6, 15.4), (2.6, 2.4, 2.4))], scales, 700, 0.4, 0.7, 1.2)
for i in range(3):
    plate("neck1", (0, -7.4 - i * 1.5, 18.2 + i * 0.95), (0, 0.5, 1), 0.8, 1.7)
    for s in (-1, 1):
        plate("neck1", (s * 1.8, -7.4 - i * 1.4, 17.3 + i * 0.9), (s * 0.7, 0.4, 0.9), 0.5, 1.1)
node("head1", "neck1", (0, -10.8, 19))
sculpt("head1", [ball((0, -12.4, 20.2), (3.1, 3.3, 2.9), detail=3), cone((0, -12, 20.2), (0, -20.4, 19.2), 2.9, 1.75, 12), ball((0, -20, 19.3), (1.9, 1.5, 1.5)), ball((-2.3, -13, 19), (1.4, 2.2, 1.9)), ball((2.3, -13, 19), (1.4, 2.2, 1.9)),
                 ball((-1.7, -14.8, 21.9), (0.9, 2, 0.8)), ball((1.7, -14.8, 21.9), (0.9, 2, 0.8))], scales, 1500, 0.3, 0.5, 0.9)
sculpt("head1", [block((0, -16.6, 21.5), (2.3, 6.6, 1.0), (-7, 0, 0), 0.3), ball((0, -12.6, 22.6), (2.3, 2.2, 0.9)), cone((0, -19.6, 20.5), (0, -20.3, 22.4), 0.95, 0.1, 6)], bone, 420, 0.24, 0.35, 0.8)  # his own skull shows
for s in (-1, 1):
    eye("head1", (s * 2.35, -14.9, 21.0), 0.72, 30, "ffb030")
    horn("head1", [(s * 2.3, -12.2, 22.2), (s * 3.7, -10.8, 23.4), (s * 4.3, -9.0, 25.2)], 0.95, bone)
    horn("head1", [(s * 2.7, -11.6, 19.8), (s * 4.1, -10.2, 20), (s * 4.7, -8.8, 21)], 0.7, bone)
    keep(ball((s * 0.85, -21.3, 19.8), (0.35, 0.3, 0.3), detail=1), "head1", "plain", "17120f")
    for i in range(7):  # teeth of every length
        y = -20.4 + i * 1.05
        x = 1.35 + i * 0.13
        keep(cone((s * x, y, 18.3), (s * (x + 0.05), y - 0.15, 18.3 - (1.7, 1.1, 1.9, 0.9, 1.4, 1.0, 0.7)[i]), 0.42, 0, 5), "head1", "plain", bone)
for x in (-0.7, 0, 0.7):
    keep(cone((x, -21, 18.4), (x, -21.2, 17.2), 0.36, 0, 5), "head1", "plain", bone)
node("jaw1", "head1", (0, -12.4, 18.2))
sculpt("jaw1", [cone((0, -12.2, 17.4), (0, -19.8, 16.5), 2.3, 1.35, 10), ball((0, -19.6, 16.4), (1.5, 1.2, 0.9)), ball((0, -12.4, 17.4), (2.6, 1.8, 1.6))], scales, 520, 0.3, 0.4, 0.9)
keep(ball((0, -16, 17.55), (1.25, 3.4, 0.45)), "jaw1", "plain", "8a3a34")
keep(ball((0, -12.7, 18), (1.5, 0.8, 0.9)), "jaw1", "neon", "ff6a2a")
for s in (-1, 1):
    for i in range(6):
        keep(cone((s * (1.15 + i * 0.14), -19.8 + i * 1.1, 17.3), (s * (1.25 + i * 0.14), -19.9 + i * 1.1, 17.3 + (1.3, 0.9, 1.5, 0.8, 1.1, 0.7)[i]), 0.36, 0, 5), "jaw1", "plain", bone)
    keep(cone((s * 1.6, -17.5, 16), (s * 1.9, -17, 14.8), 0.5, 0.05, 5), "jaw1", "plain", bone)
for i, s in enumerate((-1, 1), 1):
    node(f"arm{i}", "body", (s * 4.2, -6.6, 12.4))
    sculpt(f"arm{i}", [cone((s * 4.2, -6.4, 12.6), (s * 5, -7.4, 10), 1.25, 0.8, 8), cone((s * 5, -7.4, 10), (s * 4.6, -10, 9.4), 0.85, 0.6, 8), ball((s * 4.6, -10.2, 9.4), (0.8, 0.9, 0.7))], scales, 300, 0.26, 0.3, 0.8)
    for t in (-0.45, 0.45):
        horn(f"arm{i}", [(s * 4.6 + t, -10.6, 9.3), (s * 4.6 + t * 1.3, -11.7, 8.9), (s * 4.6 + t * 1.3, -12.2, 7.9)], 0.38, bone, sides=5)
    node(f"leg{i}", "body", (s * 4.6, 2.8, 11.4))
    sculpt(f"leg{i}", [ball((s * 5.1, 2.4, 10.2), (2.8, 3.9, 4.3), (24, 0, 0), 3), cone((s * 5.3, 1.6, 9), (s * 5.6, -1, 6.4), 2.6, 1.7, 10)], scales, 800, 0.36, 0.7, 1.2)
    plate(f"leg{i}", (s * 7.2, 2, 11.4), (s, 0, 0.5), 1.2, 1.5)
    plate(f"leg{i}", (s * 7.1, 0.2, 9), (s, -0.3, 0.3), 0.8, 1.1)
    node(f"shin{i}", f"leg{i}", (s * 5.6, -1, 6.4))
    sculpt(f"shin{i}", [ball((s * 5.6, -0.9, 6.3), (1.6, 1.7, 1.7)), cone((s * 5.6, -0.6, 6.4), (s * 5.7, 3.6, 3.4), 1.6, 1.0, 9), cone((s * 5.7, 3.6, 3.5), (s * 5.7, 1.4, 1), 1.05, 1.1, 9), ball((s * 5.7, 0.4, 0.8), (1.9, 2.4, 0.95))], scales, 620, 0.3, 0.5, 1.0)
    horn(f"shin{i}", [(s * 5.6, -2, 6.6), (s * 5.6, -3.1, 7.4)], 0.8, bone)
    for t in (-1, 0, 1):
        sculpt(f"shin{i}", [cone((s * 5.7 + t * 0.9, -0.6, 0.8), (s * 5.7 + t * 1.6, -2.9 + abs(t) * 0.5, 0.6), 0.85, 0.6, 7)], scales, 60, 0.3)
        horn(f"shin{i}", [(s * 5.7 + t * 1.6, -2.7 + abs(t) * 0.5, 0.75), (s * 5.7 + t * 1.75, -4.0 + abs(t) * 0.5, 0.6), (s * 5.7 + t * 1.8, -4.7 + abs(t) * 0.5, 0.05)], 0.55, bone)
before = "body"
for i in range(1, 5):  # a tail that ends in a club of bone
    y, z, r = 7.4 + (i - 1) * 4.2, 11.6 - (i - 1) * 1.2, 3.3 - (i - 1) * 0.68
    node(f"tail{i}", before, (0, y, z))
    sculpt(f"tail{i}", [cone((0, y - 0.8, z + 0.15), (0, y + 4.6, z - 1.3), r, r * 0.74, 12)], scales, 420, 0.32, 0.5, 1.1)
    for k in range(2):
        plate(f"tail{i}", (0, y + 0.8 + k * 2.1, z + r * 0.8 - k * 0.8), (0, 0.4, 1), 0.85 - i * 0.1, 2.1 - i * 0.28)
    before = f"tail{i}"
sculpt("tail4", [ball((0, 25, 6.4), (1.9, 2.5, 1.7))], bone, 260, 0.32, 0.6, 0.8)
for a in range(0, 360, 60):
    x, z = math.cos(math.radians(a)), math.sin(math.radians(a))
    keep(cone((x * 1.3, 25.2, 6.4 + z * 1.2), (x * 3.3, 26, 6.4 + z * 2.9), 0.65, 0, 5), "tail4", "plain", bone)

BIGGER = 1.32  # he was drawn too small beside the others
for on, info in nodes[beast].items():
    info["at"] = tuple(v * BIGGER for v in info["at"])
for (name, _, _), list_ in pieces.items():
    if name == beast:
        for o in list_:
            o.data.transform(Matrix.Scale(BIGGER, 4))

# --- export ---------------------------------------------------------------------------------------
manifest, made = {}, []
look = bpy.data.materials.new("VC")
for (name, on, kind), list_ in pieces.items():
    bpy.ops.object.select_all(action="DESELECT")
    for o in list_:
        o.select_set(True)
    bpy.context.view_layer.objects.active = list_[0]
    if len(list_) > 1:
        bpy.ops.object.join()
    o = bpy.context.object
    o.name = o.data.name = f"{name.replace(' ', '').replace('-', '')}_{on}__{kind}"
    o.data.color_attributes.active_color_index = o.data.color_attributes.render_color_index = 0
    o.data.materials.clear()
    o.data.materials.append(look)
    points = [v.co for v in o.data.vertices]
    low = [min(p[i] for p in points) for i in range(3)]
    high = [max(p[i] for p in points) for i in range(3)]
    size, mid = [high[i] - low[i] for i in range(3)], [(high[i] + low[i]) / 2 for i in range(3)]
    faces = sum(len(p.vertices) - 2 for p in o.data.polygons)
    assert faces < 20000, f"{o.name}: {faces} triangles"
    at, parent = nodes[name][on]["at"], nodes[name][on]["parent"]
    manifest[o.name] = {"beast": name, "node": on, "parent": parent, "kind": kind, "triangles": faces,
                        "pivot": [round(-at[0], 3), round(at[2], 3), round(at[1], 3)],
                        "size": [round(size[0], 4), round(size[2], 4), round(size[1], 4)],
                        "center": [round(-mid[0], 4), round(mid[2], 4), round(mid[1], 4)]}
    made.append((name, kind, o))
os.makedirs(FOLDER, exist_ok=True)
for _, _, o in made:
    o.select_set(True)
bpy.ops.export_scene.fbx(filepath=os.path.join(FOLDER, "beasts.fbx"), use_selection=True, global_scale=0.01, apply_unit_scale=True, colors_type="SRGB", mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False, object_types={"MESH"})
with open(os.path.join(FOLDER, "beasts.json"), "w") as out:
    json.dump(manifest, out)
for name in nodes:
    mine = [v for v in manifest.values() if v["beast"] == name]
    print("BEAST", name, len(mine), "meshes", sum(v["triangles"] for v in mine), "triangles")

# --- picture --------------------------------------------------------------------------------------
if "picture" in sys.argv:
    def material(kind):
        m = bpy.data.materials.new(kind)
        m.use_nodes = True
        tree = m.node_tree
        shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
        color = tree.nodes.new("ShaderNodeVertexColor")
        color.layer_name = "Col"
        tree.links.new(color.outputs[0], shader.inputs["Base Color"])
        shader.inputs["Roughness"].default_value = 0.6
        if kind == "neon":
            tree.links.new(color.outputs[0], shader.inputs["Emission Color"])
            shader.inputs["Emission Strength"].default_value = 2.5
        if kind == "jelly":
            shader.inputs["Alpha"].default_value = 0.55
            shader.inputs["Roughness"].default_value = 0.15
        return m
    looks = {kind: material(kind) for kind in ("plain", "neon", "jelly")}
    for name, kind, o in made:
        o.data.materials[0] = looks[kind]
        i = list(nodes).index(name)
        o.location = ((i - 1) * 38, 0, 0)
        o.rotation_euler = (0, 0, math.radians((-24, -24, -52)[i]))
    scene = bpy.context.scene
    floor = block((0, 0, -0.5), (400, 400, 1), bevel=0)
    m = bpy.data.materials.new("floor")
    m.use_nodes = True
    next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.1, 0.09, 0.14, 1)
    floor.data.materials.append(m)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.angle, sun.rotation_euler = 3.4, 0.1, (math.radians(48), 0, math.radians(-32))
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.location = (3, -124, 28)
    cam.rotation_euler = (math.radians(82.5), 0, 0)
    cam.data.lens = 31
    for o in (sun, cam):
        scene.collection.objects.link(o)
    scene.camera = cam
    scene.world = bpy.data.worlds.new("w")
    scene.world.use_nodes = True
    back = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    back.inputs[0].default_value, back.inputs[1].default_value = (0.45, 0.62, 0.95, 1), 0.8
    scene.render.engine = "CYCLES"
    scene.cycles.samples, scene.cycles.use_denoising = 12, True
    scene.render.threads_mode, scene.render.threads = "FIXED", 6
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x, scene.render.resolution_y = 1800, 760
    scene.render.filepath = os.path.join(HERE, "..", "options", "bosses.png")
    bpy.ops.render.render(write_still=True)
