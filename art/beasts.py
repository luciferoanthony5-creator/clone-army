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

# --- Wind-Up Rex: a tin toy dinosaur the size of a house ----------------------------------------
beast, BROW = "Wind-Up Rex", "8e2333"
TIN, TIN2, CREAM = rgb("e2453f"), rgb("a92a38"), rgb("ffe7b8")
STEEL, GOLD, INK = "9aa6bd", "ffc83d", "2b2438"


def tin(p, n):
    if noise.noise(Vector((p.x * 0.9 + 7, p.y * 0.5, p.z * 0.5))) > 0.33 and n.y > -0.45:
        return rgb("ffb63d")  # painted spots
    return mix(TIN2, TIN, 0.55 + n.z * 0.6)


node("body", None, (0, 1, 10))
sculpt("body", [ball((0, 1.6, 11), (6.2, 6.4, 7), (18, 0, 0), 3), ball((0, -1.4, 14.5), (4.9, 4.6, 5.2), detail=3), ball((0, 4, 8.6), (5.6, 5.4, 4.8), detail=3)], tin, 1100, 0.5)
sculpt("body", [ball((0, -2.3, 10.6), (4.3, 4.6, 5.9), (16, 0, 0), 3)], lambda p, n: CREAM if int(p.z * 0.8) % 2 else rgb("f3cf92"), 420, 0.45)
for z, wide in ((6.6, 2.6), (9.6, 3.7), (12.8, 3.8)):  # rivets down the belly plate
    for s in (-1, 1):
        keep(ball((s * wide, -5.4 + abs(z - 10.6) * 0.32, z), (0.42, 0.42, 0.42), detail=1), "body", "plain", STEEL)
keep(cone((0, -6.6, 10.8), (0, -7.3, 10.8), 1.9, 1.7, 8), "body", "plain", GOLD)  # a glass gauge: the weak spot
keep(cone((0, -7.2, 10.8), (0, -7.5, 10.8), 1.45, 1.4, 8), "body", "neon", "5ff2ff")
for i in range(7):  # tin plates down the back
    t = i / 6
    y, z = 3.4 + t * 5.6, 18.4 - t * 9
    keep(block((0, y + 1.1, z + 0.6), (0.7, 2.7 - abs(t - 0.4), 2.7 - abs(t - 0.4)), (45 + t * 20, 0, 0), 0.12), "body", "plain", ("ffc83d", "3fb6c9")[i % 2])
node("key", "body", (4.6, 5.4, 13))
keep(cone((4.2, 5, 12.9), (9.4, 8.2, 13.7), 0.8, 0.8, 8), "key", "plain", STEEL)
way = Vector((5.2, 3.2, 0.8)).normalized()
for s in (-1, 1):  # two loops of a great brass key
    middle = Vector((10.2, 8.7, 13.8)) + Vector((0, 0, s * 2.5))
    m = Matrix.Translation(middle) @ way.to_track_quat("Z", "Y").to_matrix().to_4x4()
    bpy.ops.mesh.primitive_torus_add(major_segments=12, minor_segments=6, major_radius=2.0, minor_radius=0.62)
    o = bpy.context.object
    o.matrix_world = m
    keep(o, "key", "plain", lambda p, n: mix(rgb("c98518"), rgb("ffd65a"), n.z + 0.6))
keep(ball((10.2, 8.7, 13.8), (0.95, 0.95, 0.95), detail=1), "key", "plain", GOLD)
node("neck1", "body", (0, -2.4, 17.4))
for i in range(5):  # a spring for a neck
    bpy.ops.mesh.primitive_torus_add(major_segments=12, minor_segments=5, major_radius=2.5, minor_radius=0.5, location=(0, -2.6 - i * 0.42, 17.6 + i * 0.95), rotation=(math.radians(18), 0, 0))
    keep(bpy.context.object, "neck1", "plain", STEEL if i % 2 else "c4cde0")
keep(cone((0, -2.4, 17), (0, -4.4, 22), 1.6, 1.6, 8), "neck1", "plain", INK)
node("head1", "neck1", (0, -4.4, 22))
sculpt("head1", [ball((0, -5, 24), (4.6, 4.7, 3.9), detail=3), block((0, -10, 23.6), (6.2, 8.4, 3.8), bevel=0.8), ball((0, -13.4, 24), (3, 1.8, 2))], tin, 760, 0.42)
for s in (-1, 1):
    eye("head1", (s * 3.5, -7.8, 26.4), 1.25, 26, "ffe95a")
    keep(cone((s * 4.5, -5.4, 23), (s * 5.1, -5.4, 23), 1.35, 1.2, 8), "head1", "plain", GOLD)  # jaw bolts
    keep(cone((s * 5.0, -5.4, 23), (s * 5.4, -5.4, 23), 0.6, 0.5, 6), "head1", "plain", INK)
    keep(ball((s * 1.4, -14.8, 25), (0.55, 0.4, 0.45), detail=1), "head1", "plain", INK)
    for i in range(5):  # saw teeth cut from tin
        keep(cone((s * 2.8, -14 + i * 1.7, 22.4), (s * 2.8, -14 + i * 1.7, 20.7), 0.85, 0, 4), "head1", "plain", "f7f3e6")
for x in (-1.5, 0, 1.5):
    keep(cone((x, -14.3, 22.4), (x, -14.4, 20.7), 0.8, 0, 4), "head1", "plain", "f7f3e6")
for i in range(3):
    keep(block((0, -5.6 + i * 2, 28 - i * 0.9), (0.7, 2, 2), (45 + i * 14, 0, 0), 0.12), "head1", "plain", ("3fb6c9", "ffc83d")[i % 2])
node("jaw1", "head1", (0, -5.6, 22.6))
sculpt("jaw1", [block((0, -9.4, 20.4), (5.6, 8.6, 1.9), bevel=0.6), ball((0, -5.6, 21), (3.6, 2, 2))], lambda p, n: mix(TIN2, TIN, n.z), 260, 0.4)
keep(block((0, -9.2, 21.4), (4, 7, 0.3), bevel=0), "jaw1", "neon", "ff8a2a")
for s in (-1, 1):
    for i in range(4):
        keep(cone((s * 2.4, -12.4 + i * 1.8, 21.1), (s * 2.4, -12.4 + i * 1.8, 22.5), 0.65, 0, 4), "jaw1", "plain", "f7f3e6")
for i, s in enumerate((-1, 1), 1):
    node(f"arm{i}", "body", (s * 4.6, -3.6, 14.6))
    keep(cone((s * 4.2, -3.4, 14.8), (s * 5.4, -3.8, 14.6), 1.4, 1.4, 8), f"arm{i}", "plain", GOLD)
    sculpt(f"arm{i}", [cone((s * 5.2, -3.8, 14.6), (s * 5.2, -7, 12.8), 1.1, 0.9, 8), ball((s * 5.2, -7.4, 12.6), (1.2, 1.2, 1.2))], tin, 120, 0.35)
    for t in (-1, 1):
        keep(cone((s * 5.2 + t * 0.6, -8, 12.5), (s * 5.2 + t * 0.9, -9.7, 12), 0.45, 0, 5), f"arm{i}", "plain", "f7f3e6")
    node(f"leg{i}", "body", (s * 4.8, 2.6, 9))
    sculpt(f"leg{i}", [ball((s * 5.6, 2.4, 7.6), (2.9, 4, 4.4), (-14, 0, 0), 3)], tin, 300, 0.42)
    keep(cone((s * 8.1, 2.4, 8), (s * 8.8, 2.4, 8), 1.6, 1.4, 8), f"leg{i}", "plain", GOLD)
    node(f"shin{i}", f"leg{i}", (s * 5.6, 3.2, 4.6))
    keep(cone((s * 5.6, 3.6, 5.4), (s * 5.6, 2.6, 1.4), 1.3, 1.6, 8), f"shin{i}", "plain", STEEL)
    sculpt(f"shin{i}", [block((s * 5.8, 0.8, 1), (4.8, 7, 1.9), bevel=0.6)], lambda p, n: mix(TIN2, TIN, n.z), 140, 0.4)
    for t in (-1, 0, 1):
        keep(cone((s * 5.8 + t * 1.5, -2.2, 1), (s * 5.8 + t * 1.6, -4.2, 0.4), 0.75, 0.1, 5), f"shin{i}", "plain", "f7f3e6")
before = "body"
for i in range(1, 5):  # a jointed tail
    y, z, r = 6.8 + (i - 1) * 3.6, 8.2 - (i - 1) * 0.9, 3.7 - (i - 1) * 0.85
    node(f"tail{i}", before, (0, y, z))
    keep(cone((0, y, z), (0, y + 3.5, z - 0.85), r, r * 0.76, 10), f"tail{i}", "plain", tin)
    keep(cone((0, y - 0.2, z + 0.05), (0, y + 0.5, z - 0.12), r * 1.07, r * 1.07, 10), f"tail{i}", "plain", GOLD if i % 2 else STEEL)
    keep(block((0, y + 1.8, z + r * 0.8), (0.6, 1.8, 1.8), (45, 0, 0), 0.1), f"tail{i}", "plain", ("3fb6c9", "ffc83d")[i % 2])
    before = f"tail{i}"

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
        o.rotation_euler = (0, 0, math.radians(-24))
    scene = bpy.context.scene
    floor = block((0, 0, -0.5), (400, 400, 1), bevel=0)
    m = bpy.data.materials.new("floor")
    m.use_nodes = True
    next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.1, 0.09, 0.14, 1)
    floor.data.materials.append(m)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.angle, sun.rotation_euler = 3.4, 0.1, (math.radians(48), 0, math.radians(-32))
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.location = (0, -112, 26)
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
    scene.cycles.samples, scene.cycles.use_denoising = 24, True
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x, scene.render.resolution_y = 1800, 760
    scene.render.filepath = os.path.join(HERE, "..", "options", "bosses.png")
    bpy.ops.render.render(write_still=True)
