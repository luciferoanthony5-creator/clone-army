"""Numbered design sheets for the owner to choose from.

  blender --background --factory-startup --python art/sheets.py -- clones|mutations|machines|enemies|pods|home|camps

Each job draws one picture into options/<job>.png. Shapes are Roblox-like blocks, 1 unit = 1 stud,
Z up, characters face -Y (toward the camera).
"""
import bpy, math, os, random, sys
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "options")
JOB = sys.argv[sys.argv.index("--") + 1]
SKIN, SHIRT, PANTS, HAIR = "f2c08f", "2f7fe0", "2b3350", "6b3d1f"  # the example player
R = math.radians


def lin(c):
    c = tuple(int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)) if isinstance(c, str) else c
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


MATS = {}
INFO = {}  # material name -> how it was asked for, for export.py
GAME = False  # export.py asks for fewer triangles


def surface(m, b, c, kind):
    """Grain and bumps close to Roblox's own Wood, Slate, Metal and Grass materials."""
    t = m.node_tree
    where = t.nodes.new("ShaderNodeTexCoord")
    size = t.nodes.new("ShaderNodeMapping")
    size.inputs["Scale"].default_value = {"wood": (5, 5, 0.7), "stone": (1.1,) * 3, "metal": (0.8,) * 3, "grass": (0.6,) * 3}[kind]
    noise = t.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 1.6
    noise.inputs["Detail"].default_value = 6 if kind != "metal" else 2
    ramp = t.nodes.new("ShaderNodeValToRGB")
    low, high = {"wood": (0.55, 1.25), "stone": (0.72, 1.16), "metal": (0.85, 1.1), "grass": (0.7, 1.2)}[kind]
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.32, 0.68
    ramp.color_ramp.elements[0].color = (*(min(1, x * low) for x in c[:3]), 1)
    ramp.color_ramp.elements[1].color = (*(min(1, x * high) for x in c[:3]), 1)
    bump = t.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = {"wood": 0.35, "stone": 0.5, "metal": 0.06, "grass": 0.5}[kind]
    bump.inputs["Distance"].default_value = 0.12
    t.links.new(where.outputs["Object"], size.inputs["Vector"])
    t.links.new(size.outputs["Vector"], noise.inputs["Vector"])
    t.links.new(noise.outputs[0], ramp.inputs["Fac"])
    t.links.new(ramp.outputs["Color"], b.inputs["Base Color"])
    t.links.new(noise.outputs[0], bump.inputs["Height"])
    t.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    b.inputs["Roughness"].default_value = {"wood": 0.7, "stone": 0.9, "metal": 0.3, "grass": 0.95}[kind]
    if kind == "metal":
        b.inputs["Metallic"].default_value = 0.55


EXTRAS = {}  # home things that only the scene shows
SURFACES = {}  # colour -> surface, set by the drawings that want them


def mat(color, glow=0.0, see=1.0, metal=0.0, rough=0.55):
    kind = SURFACES.get(color) if not glow and see == 1 else None
    key = (color, glow, see, metal, rough, kind)
    if key not in MATS:
        m = bpy.data.materials.new("m")
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        c = (*lin(color), 1)
        b.inputs["Base Color"].default_value = c
        b.inputs["Metallic"].default_value = metal * 0.3  # nothing to reflect here, full metal goes brown
        b.inputs["Roughness"].default_value = rough
        if glow:
            b.inputs["Emission Color"].default_value = c
            b.inputs["Emission Strength"].default_value = glow
        if kind:
            surface(m, b, c, kind)
        if see < 1:
            b.inputs["Alpha"].default_value = see
            try:
                m.surface_render_method = "BLENDED"
            except (AttributeError, TypeError):
                pass
        MATS[key] = m
        INFO[m.name] = (color, glow, see, kind)
    return MATS[key]


class Kit:
    """Adds parts relative to an origin, so a design can be placed anywhere on the sheet."""

    def __init__(self, x=0, y=0, z=0, turn=0, scale=1.0):
        self.m = Matrix.Translation((x, y, z)) @ Matrix.Rotation(R(turn), 4, "Z") @ Matrix.Scale(scale, 4)

    def sub(self, pos=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
        k = Kit()
        k.m = self.m @ self._m(pos, rot) @ Matrix.Scale(scale, 4)
        return k

    @staticmethod
    def _m(pos, rot):
        return Matrix.Translation(pos) @ Matrix.Rotation(R(rot[2]), 4, "Z") @ Matrix.Rotation(R(rot[1]), 4, "Y") @ Matrix.Rotation(R(rot[0]), 4, "X")

    def _done(self, pos, rot, size, material, bevel, smooth=False):
        o = bpy.context.object
        o.matrix_world = self.m @ self._m(pos, rot) @ Matrix.Diagonal((*size, 1))
        o.data.materials.append(material)
        if smooth:
            for p in o.data.polygons:
                p.use_smooth = True
        if bevel:
            # bake the size in first so the rounding is even on every side
            s = o.matrix_world.to_scale()
            o.data.transform(Matrix.Diagonal((*s, 1)))
            o.matrix_world = o.matrix_world @ Matrix.Diagonal((1 / s.x, 1 / s.y, 1 / s.z, 1))
            b = o.modifiers.new("b", "BEVEL")
            b.width, b.segments = bevel, 1 if GAME else 2
            b.limit_method = "ANGLE"
        return o

    def box(self, pos, size, color, rot=(0, 0, 0), bevel=0.07, **kw):
        bpy.ops.mesh.primitive_cube_add(size=1)
        return self._done(pos, rot, size, mat(color, **kw), bevel)

    def cyl(self, pos, radius, height, color, rot=(0, 0, 0), bevel=0.05, sides=32, top=None, **kw):
        sides = min(sides, 24 if radius > 1.5 else 14 if radius > 0.4 else 8) if GAME else sides
        bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=radius, radius2=radius if top is None else top, depth=height)
        return self._done(pos, rot, (1, 1, 1), mat(color, **kw), bevel, sides > 12 and not bevel)

    def ball(self, pos, size, color, rot=(0, 0, 0), **kw):
        size = (size,) * 3 if isinstance(size, (int, float)) else size
        big = max(size)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32 if not GAME else 20 if big > 1 else 8, ring_count=20 if not GAME else 12 if big > 1 else 5, radius=0.5)
        return self._done(pos, rot, size, mat(color, **kw), 0, True)

    def ring(self, pos, radius, thick, color, rot=(0, 0, 0), **kw):
        bpy.ops.mesh.primitive_torus_add(major_radius=radius, minor_radius=thick, major_segments=20 if GAME else 48, minor_segments=5 if GAME else 12)
        return self._done(pos, rot, (1, 1, 1), mat(color, **kw), 0, True)

    def text(self, pos, value, size, color="ffffff", rot=(90, 0, 0), **kw):
        bpy.ops.object.text_add()
        o = bpy.context.object
        o.data.body, o.data.size, o.data.align_x, o.data.align_y = value, size, "CENTER", "CENTER"
        o.data.extrude = 0.03
        o.matrix_world = self.m @ self._m(pos, rot)
        o.data.materials.append(mat(color, **{"glow": 0.6, **kw}))
        return o


def person(k, skin=SKIN, shirt=SHIRT, pants=PANTS, hair=HAIR, face=True, pose=(25, -25), eyes="20242e", mouth="smile", kw=None, bevel=0.09):
    """A blocky five-stud character. pose = right and left arm swing in degrees."""
    kw = kw or {}
    for side in (-1, 1):
        k.sub((side * 0.5, 0, 2), (side * min(pose[0], 24) * 0.5, 0, 0)).box((0, 0, -1), (0.96, 0.96, 2), pants, bevel=bevel, **kw)
        a = k.sub((side * 1.5, 0, 3.7), (pose[0] if side < 0 else pose[1], 0, 0))
        a.box((0, 0, -0.35), (0.96, 0.96, 1.3), shirt, bevel=bevel, **kw)
        a.box((0, 0, -1.35), (0.94, 0.94, 0.7), skin, bevel=bevel, **kw)
    k.box((0, 0, 3), (2, 1, 2), shirt, bevel=bevel, **kw)
    k.cyl((0, 0, 4.6), 0.62, 1.2, skin, bevel=0.16, **kw)
    if hair:
        k.cyl((0, 0.06, 5.12), 0.7, 0.42, hair, bevel=0.14, **kw)
        k.box((0, 0.42, 4.75), (1.2, 0.5, 0.8), hair, bevel=0.14, **kw)
        for i in range(4):
            k.box((-0.45 + i * 0.3, -0.5, 5.02), (0.3, 0.32, 0.34), hair, rot=(0, 0, i * 9 - 14), bevel=0.05, **kw)
    if face:
        for side in (-1, 1):
            k.box((side * 0.22, -0.61, 4.72), (0.13, 0.06, 0.26), eyes, bevel=0.03)
        if mouth == "smile":
            for i in range(-2, 3):
                k.box((i * 0.11, -0.6 + abs(i) * 0.02, 4.36 + abs(i) * abs(i) * 0.018), (0.13, 0.06, 0.07), eyes, bevel=0.02)
        elif mouth == "flat":
            k.box((0, -0.61, 4.36), (0.45, 0.06, 0.08), eyes, bevel=0.02)
        elif mouth == "zig":
            for i in range(-2, 3):
                k.box((i * 0.13, -0.6, 4.36), (0.17, 0.06, 0.07), eyes, rot=(0, 45 if i % 2 else -45, 0), bevel=0.02)
    return k


def hand(k, side, swing):
    return k.sub((side * 1.5, 0, 3.7), (swing, 0, 0)).sub((0, -0.1, -1.4))


def sword(k, blade="dfe6ee", hilt="f5c238", **kw):
    k.box((0, -0.15, 0), (0.2, 0.7, 0.2), "6a4428", bevel=0.03)
    k.box((0, -0.5, 0), (0.3, 0.18, 1), hilt, bevel=0.04)
    k.box((0, -1.8, 0), (0.12, 2.5, 0.42), blade, bevel=0.05, metal=0.5, rough=0.3, **kw)


# --- the sheets ---------------------------------------------------------------------------

def clones():
    def exact(k):
        person(k)
        sword(hand(k, -1, 25))

    def soldier(k):
        person(k, pose=(25, -25), hair=None)
        k.cyl((0, 0, 5.2), 0.8, 0.5, "3f6b3a", bevel=0.14)
        k.cyl((0, 0, 4.98), 0.95, 0.12, "335a30", bevel=0.04)
        k.box((0, 0, 3.05), (2.12, 1.14, 1.5), "3f6b3a", bevel=0.09)
        for side in (-1, 1):
            k.box((side * 0.5, -0.62, 2.75), (0.6, 0.2, 0.55), "2f522c", bevel=0.05)
            k.box((side * 1.5, 0, 3.95), (1.15, 1.12, 0.3), "f5c238", bevel=0.06)
        k.box((0, 0, 2.1), (2.14, 1.16, 0.3), "5a3b22", bevel=0.05)
        k.text((0, -0.63, 3.4), "01", 0.55, "ffffff")
        sword(hand(k, -1, 25))

    def jelly(k):
        kw = dict(see=0.62, rough=0.12)
        person(k, "58c7ff", "39b1f7", "2b93e6", "2b93e6", kw=kw, eyes="ffffff", bevel=0.3)
        rng = random.Random(4)
        for _ in range(14):
            k.ball((rng.uniform(-0.8, 0.8), rng.uniform(-0.3, 0.3), rng.uniform(2.2, 4.8)), rng.uniform(0.1, 0.24), "ffffff", glow=0.5)
        k.ball((0, 0, 0.05), (3.4, 2.6, 0.22), "39b1f7", see=0.7, rough=0.1)
        sword(hand(k, -1, 25), "a8e6ff", "ffffff")

    def robot(k):
        person(k, "c9d1dc", SHIRT, "5b6577", None, face=False)
        k.box((0, 0, 4.65), (1.5, 1.25, 1.2), "c9d1dc", bevel=0.16, metal=0.4)
        k.box((0, -0.62, 4.7), (1.2, 0.1, 0.62), "131a28", bevel=0.05)
        for side in (-1, 1):
            k.box((side * 0.28, -0.69, 4.72), (0.22, 0.05, 0.3), "4df0ff", bevel=0.03, glow=4)
            k.cyl((side * 0.85, 0, 4.65), 0.24, 0.24, SHIRT, rot=(0, 90, 0))
            k.box((side * 1.5, 0, 4.0), (1.15, 1.15, 0.6), "9aa5b8", bevel=0.15)
        k.cyl((0, 0, 5.5), 0.06, 0.6, "8a94a6")
        k.ball((0, 0, 5.85), 0.3, "ff5a4d", glow=3)
        k.cyl((0, -0.52, 3.2), 0.36, 0.12, "4df0ff", rot=(90, 0, 0), glow=3)
        sword(hand(k, -1, 25), "7df3ff", "5b6577", glow=1.5)

    def cardboard(k):
        c, d = "c99a5f", "a87a45"
        person(k, c, c, d, None, face=False, bevel=0.02)
        k = k.sub((0, -0.7, 0))
        k.box((0, 0, 4.7), (1.7, 0.3, 1.5), "f7f3ea", bevel=0.02)  # a printed photo of your face
        k.box((0, 0.1, 4.7), (1.9, 0.24, 1.7), c, bevel=0.02)
        k.box((0, -0.17, 4.62), (1.1, 0.04, 1.0), SKIN, bevel=0.02)
        k.box((0, -0.18, 5.12), (1.2, 0.05, 0.36), HAIR, bevel=0.02)
        for side in (-1, 1):
            k.box((side * 0.24, -0.2, 4.7), (0.14, 0.04, 0.26), "20242e", bevel=0)
        k.box((0, -0.2, 4.36), (0.5, 0.04, 0.09), "20242e", bevel=0)
        k = k.sub((0, 0.7, 0))
        k.box((0, -0.52, 3.05), (0.42, 0.04, 2.0), "e8d7a8", bevel=0)
        k.text((0, -0.56, 3.1), "COPY", 0.62, "7a3b1f", glow=0)
        sword(hand(k, -1, 25), "d9b27a", "a87a45")

    def hologram(k):
        kw = dict(see=0.45, glow=1.1)
        person(k, "5fd8ff", "3aa8ff", "2f7be8", "2f7be8", kw=kw, eyes="ffffff", bevel=0.05)
        for i in range(12):
            k.box((0, 0, 0.35 + i * 0.42), (2.2, 1.2, 0.03), "c8f6ff", bevel=0, glow=0.8, see=0.18)
        k.cyl((0, 0, 0.08), 1.7, 0.16, "20304a")
        k.ring((0, 0, 0.18), 1.4, 0.07, "7af0ff", glow=4)
        sword(hand(k, -1, 25), "dffcff", "7af0ff", glow=1.5)

    return [("EXACT COPY", exact), ("ARMY UNIFORM", soldier), ("JELLY", jelly), ("ROBOT", robot), ("CARDBOARD", cardboard), ("HOLOGRAM", hologram)], 3, 7.2, 6.2


def mutations():
    def of(skin, dark, extra=None, eyes="20242e", **kw):
        def draw(k):
            person(k, skin, skin, dark, dark, kw=kw, eyes=eyes, bevel=0.12)
            sword(hand(k, -1, 25), skin, dark)
            if extra:
                extra(k)
        return draw

    def drips(k):
        for x, z, l in ((-0.7, 1.9, 0.7), (0.2, 1.95, 0.5), (0.8, 1.9, 0.8), (-1.5, 2.1, 0.5), (1.5, 2.1, 0.7), (0.4, 4.0, 0.3)):
            k.ball((x, -0.5, z), (0.3, 0.3, l), "8df06a", rough=0.1)
        k.ball((0, 0, 0.06), (3.8, 2.8, 0.25), "6fd84c", rough=0.1)

    def crown(k):
        k.cyl((0, 0, 5.45), 0.6, 0.3, "ffd84a", metal=0.9, rough=0.2, bevel=0.03)
        for i in range(6):
            k.cyl((0.52 * math.cos(i * R(60)), 0.52 * math.sin(i * R(60)), 5.75), 0.16, 0.4, "ffd84a", top=0.01, sides=6, bevel=0, metal=0.9, rough=0.2)

    def icicles(k):
        rng = random.Random(3)
        for _ in range(16):
            s = rng.choice((-1, 1))
            k.cyl((s * rng.uniform(0.6, 1.9), rng.uniform(0, 0.5), rng.uniform(3.6, 4.4)), 0.2, rng.uniform(0.6, 1.3), "e6faff", rot=(rng.uniform(-25, -5), s * rng.uniform(15, 50), 0), top=0.01, sides=6, bevel=0, rough=0.1)

    def cracks(k):
        rng = random.Random(8)
        for x, y, z, w in [(0, -0.53, 3, 1.7), (-0.5, -0.5, 1.1, 0.8), (0.5, -0.5, 1.2, 0.8), (0, -0.62, 4.9, 0.7)]:
            for _ in range(5):
                k.box((x + rng.uniform(-w / 2, w / 2), y, z + rng.uniform(-0.75, 0.75)), (0.1, 0.06, rng.uniform(0.5, 1)), "ffb02e", rot=(0, rng.uniform(-70, 70), 0), bevel=0, glow=6)
        for i in range(6):
            k.cyl((rng.uniform(-0.5, 0.5), rng.uniform(-0.3, 0.4), 5.6), 0.26, rng.uniform(0.7, 1.3), "ff7a1e", top=0.01, sides=6, bevel=0, glow=4)

    def stars(k):
        rng = random.Random(5)
        for _ in range(46):
            a, h = rng.uniform(0, 6.28), rng.uniform(0.4, 5.6)
            k.ball((1.5 * math.cos(a) * rng.uniform(0.7, 1.4), -0.62 - rng.uniform(0, 0.5), h), rng.uniform(0.05, 0.13), rng.choice(("ffffff", "ffd3ff", "9fe8ff")), glow=6)
        k.ring((0, 0, 3), 2.7, 0.08, "ff9bf5", rot=(18, 14, 0), glow=4)
        k.ball((2.5, -1, 3.2), 0.5, "ffcf5a", glow=1)

    return [
        ("SLIMY  x1.5", of("7be05a", "4fae36", drips, rough=0.12)),
        ("GOLDEN  x2", of("ffc93d", "d9971c", crown, metal=0.85, rough=0.22)),
        ("FROZEN  x3", of("a5e4ff", "6cbcec", icicles, rough=0.08, see=0.9)),
        ("LAVA  x4", of("3a2320", "2a1714", cracks, eyes="ffb02e")),
        ("GALAXY  x6", of("5a2fc4", "2c1674", stars, eyes="ffffff", glow=0.35)),
    ], 5, 7.4, 6.2


def machines():
    def copier(k):
        k.box((0, 1, 2), (8, 6, 4), "eef1f5", bevel=0.25)
        k.box((0, 1, 3.3), (8.1, 6.1, 0.5), "ea5048", bevel=0.1)
        k.box((0, 1, 4.1), (6.6, 4.6, 0.2), "8df4ff", bevel=0.05, glow=2.5)
        k.box((0, 4.2, 6.4), (8, 0.8, 5.2), "eef1f5", rot=(14, 0, 0), bevel=0.25)
        k.box((0, 3.7, 6.5), (6.6, 0.2, 4.2), "cfd6df", rot=(14, 0, 0), bevel=0.05)
        k.box((-5, 0, 3.6), (1.7, 2.6, 0.5), "2b3044", rot=(20, 0, 0), bevel=0.1)
        for i, c in enumerate(("58e06f", "ffd23f", "ff5a4d")):
            k.cyl((-5.4 + i * 0.4, -0.5, 3.75), 0.15, 0.2, c, rot=(20, 0, 0), glow=2)
        k.box((0, -2.1, 1.6), (6, 0.3, 1.2), "2b3044", bevel=0.05)
        k.box((0, -3.6, 0.7), (6, 3.4, 0.3), "2b3044", bevel=0.08)
        person(k.sub((2, -3.4, 1.2), (-90, 0, 90), 0.8), pose=(0, 0))

    def toaster(k):
        k.box((0, 0, 3), (9, 5.4, 5), "e95b4f", bevel=0.9)
        k.box((0, 0, 0.5), (9.2, 5.6, 0.7), "33384a", bevel=0.2)
        for y in (-1.1, 1.1):
            k.box((0, y, 5.46), (6.6, 1.3, 0.12), "1b1e2a", bevel=0.05)
            k.box((0, y, 5.5), (6.2, 0.9, 0.12), "ff8a2b", bevel=0.05, glow=3)
        k.box((4.8, 0, 3.4), (0.7, 1.4, 0.6), "33384a", bevel=0.12)
        k.cyl((-2.6, -2.8, 2.1), 0.7, 0.4, "f4f4f4", rot=(90, 0, 0))
        k.box((-2.6, -3.05, 2.35), (0.14, 0.1, 0.6), "33384a", bevel=0.02)
        person(k.sub((-1.5, -1.1, 5.0), scale=0.85), pose=(170, 170))
        person(k.sub((1.8, 1.1, 6.6), scale=0.85), pose=(160, 175))

    def tube(k):
        SURFACES.update({"39435c": "metal", "566382": "metal", "ffc93d": "metal"})
        k.cyl((0, 0, 0.6), 3.4, 1.2, "39435c", bevel=0.2)
        k.ring((0, 0, 1.2), 3.05, 0.16, "6dff8a", glow=1.6)
        k.cyl((0, 0, 4.6), 2.7, 6.6, "8dffb0", see=0.28, rough=0.05, bevel=0)
        k.cyl((0, 0, 8.4), 3.2, 1.1, "39435c", bevel=0.2)
        k.cyl((0, 0, 9.2), 1.6, 0.7, "566382", bevel=0.15)
        person(k.sub((0, 0, 1.9)), pose=(12, 12))
        rng = random.Random(2)
        for _ in range(18):
            k.ball((rng.uniform(-2, 2), rng.uniform(-1.6, 0.4), rng.uniform(1.6, 7.6)), rng.uniform(0.15, 0.4), "e6fff0", see=0.7)
        for s in (-1, 1):
            k.cyl((s * 4.2, 0.6, 2.2), 0.9, 4.4, "566382", bevel=0.2)
            k.cyl((s * 4.2, 0.6, 2.3), 0.93, 2.4, "3fe07a", glow=0.9)
            for z in (0.35, 1.05, 3.55, 4.1):
                k.ring((s * 4.2, 0.6, z), 0.92, 0.09, "ffc93d")
            # a pipe that bends from the tank up into the cap
            for x, z, turn, long in ((4.2, 5, 0, 1.4), (4.1, 6.1, -25, 1.1), (3.75, 6.95, -50, 1.1), (3.2, 7.6, -65, 1.1)):
                k.cyl((s * x, 0.6, z), 0.3, long, "566382", rot=(0, s * turn, 0), bevel=0.05, sides=14)
            k.ring((s * 4.2, 0.6, 4.6), 0.34, 0.1, "ffc93d")
        k.cyl((0, 0, 0.18), 3.9, 0.36, "39435c", bevel=0.1)
        for i in range(12):
            a = R(i * 30 + 15)
            k.ball((3.42 * math.cos(a), 3.42 * math.sin(a), 0.75), 0.34, "ffc93d")
            k.ball((3.22 * math.cos(a), 3.22 * math.sin(a), 8.4), 0.3, "ffc93d")
        k.ring((0, 0, 7.85), 2.95, 0.13, "6dff8a", glow=1.6)
        for i in range(4):  # ribs that hold the glass
            a = R(i * 90 + 45)
            k.cyl((2.82 * math.cos(a), 2.82 * math.sin(a), 4.6), 0.13, 6.6, "ffc93d", bevel=0, sides=10)
        k.ball((0, 0, 9.75), 0.9, "6dff8a", glow=1.4)
        k.box((0, -3.75, 0.95), (2.2, 0.8, 1.3), "566382", rot=(-24, 0, 0), bevel=0.12)  # the controls
        for x, c in ((-0.62, "ff5a5f"), (0, "ffd23f"), (0.62, "6dff8a")):
            k.cyl((x, -4.12, 1.22), 0.2, 0.16, c, rot=(66, 0, 0), bevel=0, glow=1.5)

    def gumball(k):
        k.box((0, 0, 2.2), (5.4, 5.2, 4.4), "e8463e", bevel=0.4)
        k.cyl((0, 0, 4.6), 2.6, 0.6, "c9302a", bevel=0.15)
        k.ball((0, 0, 7.6), 6.6, "d8f4ff", see=0.22, rough=0.05)
        k.cyl((0, 0, 11), 1.4, 0.7, "e8463e", bevel=0.2)
        k.ball((0, 0, 11.6), 0.7, "ffd23f")
        rng = random.Random(6)
        for i in range(11):
            a = rng.uniform(0, 6.28)
            p = (1.6 * math.cos(a), 1.3 * math.sin(a) - 0.3, 5.7 + (i % 4) * 0.95)
            c = rng.choice(("ffd23f", "5ad1ff", "7be05a", "ff7ac0", "ffa03c"))
            k.ball(p, 1.7, c, see=0.5, rough=0.1)
            k.cyl((p[0], p[1], p[2] + 0.2), 0.3, 0.55, SKIN, bevel=0.06)
            k.box((p[0], p[1], p[2] - 0.35), (0.7, 0.4, 0.55), SHIRT, bevel=0.05)
        k.cyl((0, -2.7, 3.2), 0.8, 0.3, "d5dae3", rot=(90, 0, 0), metal=0.6)
        k.box((0, -2.95, 3.2), (1.3, 0.2, 0.3), "8a94a6", rot=(0, 30, 0), metal=0.6)
        k.box((0, -2.6, 1.2), (2.3, 0.4, 1.7), "2b2030", bevel=0.1)
        person(k.sub((3.8, -2.6, 0), (0, 0, -15), 0.8), pose=(160, 160))

    return [("GIANT PHOTOCOPIER", copier), ("CLONE TOASTER", toaster), ("BUBBLE TUBE", tube), ("GUMBALL MACHINE", gumball)], 2, 15.5, 13


def enemies():
    red = "ff3b4a"

    def shadow(k):
        person(k, "6c5a86", "3d2f57", "2a1f40", None, eyes=red, mouth="zig")
        for s in (-1, 1):
            k.box((s * 0.23, -0.64, 4.76), (0.26, 0.06, 0.16), red, rot=(0, s * 22, 0), bevel=0.02, glow=5)
        sword(hand(k, -1, 25), "4a3a66", red)

    def misprint(k):
        for dx, c in ((-0.28, "ff2d6f"), (0.28, "20d8ff")):
            person(k.sub((dx, 0.3 + abs(dx), 0.05)), c, c, c, c, face=False, kw=dict(see=0.45, glow=0.4))
        person(k, "e7e7e7", "bdbdbd", "8b8b8b", "555555", mouth="flat")
        for i, z in enumerate((1.1, 2.5, 3.6, 4.5)):
            k.box((0.35 if i % 2 else -0.35, -0.2, z), (3.6, 1.1, 0.16), ("20d8ff", "ff2d6f", "ffe14a")[i % 3], bevel=0, glow=1.2)
        sword(hand(k, -1, 25), "d0d0d0", "555555")

    def melted(k):
        c, d = "e9a77a", "a35f8a"
        k.ball((0, 0, 0.3), (4.4, 3.4, 0.9), d, rough=0.2)
        k.ball((0, 0, 1.5), (2.7, 2.0, 2.8), d, rough=0.2)
        k.ball((0, 0, 2.9), (2.5, 1.6, 2.2), "5a78c9", rough=0.2)
        k.ball((0.25, -0.1, 4.3), (1.6, 1.4, 1.6), c, rot=(0, 14, 0), rough=0.2)
        for s, z in ((-1, 2.3), (1, 2.6)):
            k.ball((s * 1.5, -0.3, z), (0.8, 0.8, 2.6), c, rot=(-25, s * -16, 0), rough=0.2)
        k.ball((-0.02, -0.72, 4.5), 0.42, "ffffff")
        k.ball((0.55, -0.66, 4.25), 0.3, "ffffff")
        k.ball((-0.02, -0.92, 4.5), 0.18, "20242e")
        k.ball((0.55, -0.8, 4.25), 0.14, "20242e")
        k.ball((0.28, -0.75, 3.85), (0.6, 0.2, 0.3), "5a2438")
        for x, z in ((-0.8, 1.2), (0.7, 1), (0.1, 2.0)):
            k.ball((x, -0.9, z), (0.35, 0.3, 0.9), d, rough=0.2)

    def mannequin(k):
        w = "e9dfcf"
        for s in (-1, 1):
            k.cyl((s * 0.45, 0, 0.6), 0.27, 1.1, w, bevel=0.08)
            k.cyl((s * 0.45, 0, 1.65), 0.33, 1.0, w, bevel=0.08)
            k.ball((s * 0.45, 0, 1.13), 0.55, "b08a5a")
            a = k.sub((s * 1.15, 0, 3.7), (70 if s < 0 else 15, s * -8, 0))
            a.cyl((0, 0, -0.5), 0.25, 0.9, w, bevel=0.07)
            a.ball((0, 0, -1), 0.46, "b08a5a")
            a.cyl((0, 0, -1.5), 0.22, 0.9, w, bevel=0.07)
            a.ball((0, 0, 0), 0.62, "b08a5a")
        k.box((0, 0, 3.15), (1.8, 0.95, 1.5), w, bevel=0.3)
        k.box((0, 0, 2.25), (1.4, 0.85, 0.5), "b08a5a", bevel=0.18)
        k.ball((0, 0, 4.75), (1.15, 1.15, 1.45), w)
        for rot in (45, -45):
            k.box((0, -0.56, 4.8), (0.75, 0.1, 0.14), red, rot=(0, rot, 0), bevel=0.02)
        sword(k.sub((-1.3, -1.9, 3.1)), "dfe6ee", red)

    def evil(k):
        person(k, SKIN, "20242e", "20242e", HAIR, eyes="c01c2c", mouth="smile")
        k.box((0, 0, 3), (2.06, 1.06, 0.3), red, bevel=0.03)
        for s in (-1, 1):
            k.box((s * 0.25, -0.65, 5.0), (0.4, 0.07, 0.1), "3a1f10", rot=(0, s * 24, 0), bevel=0.02)
            k.box((s * 0.2, -0.66, 4.45), (0.36, 0.08, 0.1), "3a1f10", rot=(0, s * -16, 0), bevel=0.02)
        k.box((0, 0.62, 2.7), (2.4, 0.12, 3.6), "8c1626", rot=(8, 0, 0), bevel=0.04)
        sword(hand(k, -1, 25), "ff6b76", "20242e", glow=0.6)

    def boss(k):
        b = k.sub(scale=1.0)
        person(b, "5a3a7e", "33204f", "1f1335", None, eyes=red, mouth="zig", pose=(35, -20))
        for s in (-1, 1):
            b.box((s * 0.25, -0.65, 4.76), (0.3, 0.07, 0.18), red, rot=(0, s * 24, 0), bevel=0.02, glow=6)
            b.box((s * 1.6, 0, 4.05), (1.4, 1.4, 0.6), "ffc93d", bevel=0.12, metal=0.8, rough=0.25)
            b.cyl((s * 1.9, 0, 4.6), 0.28, 0.9, "ffc93d", rot=(0, s * 20, 0), top=0.02, sides=6, bevel=0, metal=0.8)
        b.cyl((0, 0, 5.4), 0.72, 0.35, "ffc93d", metal=0.9, rough=0.2)
        for i in range(7):
            a = i * R(360 / 7)
            b.cyl((0.62 * math.cos(a), 0.62 * math.sin(a), 5.85), 0.18, 0.7, "ffc93d", top=0.01, sides=6, bevel=0, metal=0.9, rough=0.2)
        b.box((0, 0.7, 2.6), (3, 0.14, 4.4), "8c1626", rot=(7, 0, 0), bevel=0.05)
        sword(hand(b, -1, 35).sub(scale=1.35), "ff5a68", "ffc93d", glow=0.8)

    return [("SHADOW COPIES (in game now)", shadow), ("MISPRINTS", misprint), ("MELTED COPIES", melted), ("BLANK DUMMIES", mannequin), ("EVIL TWINS", evil), ("BOSS: THE FIRST COPY", boss)], 3, 8, 6.6


def pods():
    def frozen(k, **kw):
        person(k.sub((0, 0, 1.1), scale=0.72), "ffc93d", "ffc93d", "d9971c", "d9971c", pose=(12, 12))

    def capsule(k):
        k.box((0, 0, 0.5), (4, 4, 1), "343a4e", bevel=0.2)
        frozen(k)
        k.box((0, 0, 3.1), (3.4, 3.4, 4.4), "aee8ff", bevel=0.1, see=0.35, rough=0.05)
        k.box((0, 0, 5.6), (4, 4, 0.8), "343a4e", bevel=0.2)

    def iceblock(k):
        frozen(k)
        o = k.box((0, 0, 2.9), (3.6, 3, 5.4), "9adfff", rot=(3, -4, 8), bevel=0.35, see=0.42, rough=0.05)
        for x, h in ((-1.7, 1.6), (1.7, 1.2), (-0.6, 0.9), (0.9, 1.4)):
            k.cyl((x, -1.3, h / 2), 0.55, h, "dff6ff", top=0.05, sides=6, bevel=0)

    def crate(k):
        for z in (0.35, 5.4):
            k.box((0, 0, z), (4, 4, 0.6), "9a6a3c", bevel=0.08)
        for x in (-1.75, 1.75):
            for y in (-1.75, 1.75):
                k.box((x, y, 2.9), (0.5, 0.5, 5), "7d522c", bevel=0.06)
        for i in range(-2, 3):
            k.cyl((i * 0.62, -1.8, 2.9), 0.1, 4.6, "8a94a6", metal=0.6)
        frozen(k)
        k.box((0, -2.05, 3), (0.9, 0.3, 1), "ffc93d", bevel=0.1, metal=0.7)

    def egg(k):
        k.cyl((0, 0, 0.3), 1.9, 0.6, "566382", bevel=0.12)
        k.ball((0, 0, 3.2), (4, 4, 5.6), "ffe39a", see=0.4, rough=0.1, glow=0.2)
        frozen(k)
        for i in range(7):
            a = i * 0.9
            k.ball((1.75 * math.cos(a), -abs(1.75 * math.sin(a)) * 0.9, 1.6 + (i % 4)), 0.6, "ffb02e")

    return [("TUBE (in game now)", capsule), ("ICE BLOCK", iceblock), ("CAGE", crate), ("GLOWING EGG", egg)], 4, 7.4, 7


def home():
    """The things that stand in a home, at the sizes they have in the game. TEAM is the home's colour."""
    TEAM, WOOD, DARK, STONE, IRON, GOLD = "eb504a", "a8703f", "7a4c2a", "a9acb8", "566382", "ffc93d"
    SURFACES.update({WOOD: "wood", DARK: "wood", STONE: "stone", "9a9eac": "stone", "b9bcc7": "stone", "8f93a1": "stone", "3a4056": "stone", IRON: "metal", "3f465c": "metal", GOLD: "metal"})

    def plinth(k, top=1.2):
        for x in (-2.6, 2.6):
            for y in (-2.6, 2.6):
                k.box((x, y, 0.55), (0.75, 0.75, 1.15), IRON, bevel=0.1)
                k.ball((x, y, 1.2), 0.42, GOLD)
        k.box((0, 0, 0.35), (5.6, 5.6, 0.7), "3a4056", bevel=0.14)
        k.box((0, 0, 0.7 + (top - 0.7) / 2), (5, 5, top - 0.7), "8f93a1", bevel=0.1)
        k.box((0, 0, 0.72), (5.72, 5.72, 0.2), TEAM, bevel=0.06)

    def army(k):  # three clones in a wedge under a banner
        plinth(k)
        for x, y, tint in ((-1.35, 0.7, "2f7fe0"), (1.35, 0.7, "2f7fe0"), (0, -0.9, "4aa3ff")):
            p = k.sub((x, y, 1.2), scale=0.56 if y > 0 else 0.68)
            person(p, shirt=tint, pose=(20, -20))
            sword(hand(p, -1, 20), "dfe6ee", GOLD)
        k.cyl((0, 2, 3.8), 0.14, 5.6, DARK, bevel=0)
        k.box((0, 2, 6.3), (3, 0.2, 0.2), DARK, bevel=0.04)
        k.box((0, 1.9, 5.3), (2.5, 0.12, 1.9), TEAM, bevel=0.04)
        k.box((0, 1.8, 5.05), (0.36, 0.1, 0.8), "ffffff", bevel=0.02)
        for s in (-1, 1):
            k.box((s * 0.27, 1.8, 5.55), (0.9, 0.1, 0.32), "ffffff", rot=(0, s * 45, 0), bevel=0.02)

    def work(k):  # a hard hat as big as a crate
        plinth(k)
        for z in (1.45, 2.05, 2.65):
            k.box((0, 0, z), (3.5, 3.5, 0.54), WOOD, bevel=0.06)
        for x in (-1.6, 1.6):
            for y in (-1.6, 1.6):
                k.box((x, y, 2.05), (0.55, 0.55, 1.9), DARK, bevel=0.06)
        k.cyl((0, -0.1, 3.15), 1.85, 0.25, "ffb51f", bevel=0.09)
        k.ball((0, 0, 3.2), (3.1, 3.1, 3), "ffc93d", rough=0.3)
        k.box((0, 0, 3.75), (0.55, 3.3, 2), "ffb51f", bevel=0.25)
        h = k.sub((2.25, -2.1, 1.25), (0, 14, 20))
        h.cyl((0, 0, 1.3), 0.17, 2.6, WOOD, bevel=0.03, sides=12)
        h.box((0, 0, 2.6), (1.5, 0.72, 0.72), IRON, bevel=0.12, metal=0.6)

    def training(k):  # a straw dummy with a target, and weights
        plinth(k)
        k.cyl((0, 0.3, 2.6), 0.24, 3, DARK, bevel=0.04)
        k.cyl((0, 0.3, 3.7), 1.15, 2.2, "e8c26a", bevel=0.25)
        for z in (3.05, 4.35):
            k.ring((0, 0.3, z), 1.15, 0.1, "b0642e")
        k.cyl((0, 0.3, 4.05), 0.32, 4.2, "e8c26a", rot=(0, 90, 0), bevel=0.1)
        for s in (-1, 1):
            k.ring((s * 1.8, 0.3, 4.05), 0.32, 0.08, "b0642e", rot=(0, 90, 0))
        k.ball((0, 0.3, 5.65), 1.6, "f0d28a")
        for s in (-1, 1):
            for r in (45, -45):
                k.box((s * 0.3, -0.5, 5.75), (0.4, 0.08, 0.1), "3a2a1c", rot=(0, r, 0), bevel=0.02)
        for i, (r, c) in enumerate(((0.95, "ffffff"), (0.66, TEAM), (0.38, "ffffff"), (0.16, TEAM))):
            k.cyl((0, -0.92 - i * 0.05, 3.65), r, 0.12, c, rot=(90, 0, 0), bevel=0)
        k.cyl((0.2, -2, 1.75), 0.13, 2.6, "c4cad6", rot=(0, 90, 0), bevel=0, sides=12)
        for x in (-1.1, -0.8, 1.2, 1.5):
            k.cyl((x, -2, 1.75), 0.55, 0.26, IRON, rot=(0, 90, 0), bevel=0.06)

    def swordsmith(k):  # an anvil with a glowing blade
        plinth(k)
        k.cyl((0, 0, 1.75), 1.4, 1.1, WOOD, bevel=0.1, sides=12)
        k.ring((0, 0, 1.75), 1.36, 0.1, IRON)
        k.box((0, 0, 2.5), (2, 1.2, 0.4), "3f465c", bevel=0.1, metal=0.5)
        k.box((0, 0, 2.95), (1.2, 0.8, 0.6), "3f465c", bevel=0.08, metal=0.5)
        k.box((0.1, 0, 3.55), (2.8, 1.4, 0.7), IRON, bevel=0.1, metal=0.5)
        k.cyl((-1.9, 0, 3.62), 0.5, 1.3, IRON, rot=(0, -90, 0), top=0.06, bevel=0, metal=0.5)
        b = k.sub((0.3, 0, 3.6), (0, 6, 0))
        b.box((0, 0, 2.35), (0.62, 0.2, 3), "ffb347", bevel=0.05, glow=1.1)
        b.cyl((0, 0, 4.15), 0.31, 0.6, "ffd98a", top=0.01, sides=4, bevel=0, glow=1.1)
        b.box((0, 0, 0.85), (1.7, 0.4, 0.34), GOLD, bevel=0.08, metal=0.6)
        b.cyl((0, 0, 0.5), 0.17, 0.5, DARK, bevel=0.03)
        rng = random.Random(3)
        for _ in range(9):
            k.box((rng.uniform(-1.6, 1.6), rng.uniform(-1, -0.4), rng.uniform(4.2, 6)), (0.13, 0.13, 0.13), "ffd23f", rot=(40, 40, 0), bevel=0, glow=3)

    def bench(k):  # where a working clone makes coins
        k = k.sub(scale=2)
        for i in range(4):
            k.box((0, -0.76 + i * 0.505, 2.05), (3.2 + (i % 2) * 0.1, 0.48, 0.28), WOOD, bevel=0.05)
        for x in (-1.45, 1.45):
            k.box((x, 0, 1.8), (0.2, 1.9, 0.22), DARK, bevel=0.04)
        k.cyl((1.45, 0.75, 2.75), 0.05, 1.2, IRON, bevel=0, sides=8)
        k.cyl((1.2, 0.6, 3.35), 0.34, 0.34, IRON, top=0.12, bevel=0, sides=16)
        k.ball((1.2, 0.6, 3.16), 0.3, "ffc25a", glow=1.6)
        for x in (-1.3, 1.3):
            for y in (-0.7, 0.7):
                k.box((x, y, 0.95), (0.34, 0.34, 1.9), DARK, bevel=0.05)
        k.box((0, 0, 0.6), (2.7, 1.5, 0.16), DARK, bevel=0.04)
        k.box((0.75, 0.1, 0.95), (0.9, 0.9, 0.55), IRON, bevel=0.06)
        k.box((-0.75, 0.2, 2.45), (0.9, 0.8, 0.5), "3f465c", bevel=0.08, metal=0.5)
        k.cyl((-0.75, 0.2, 2.75), 0.32, 0.12, GOLD, bevel=0.03, glow=0.4)
        for i in range(5):
            k.cyl((0.95 + (i % 2) * 0.05, 0.25, 2.27 + i * 0.13), 0.33, 0.11, GOLD, bevel=0.03, metal=0.5)
        k.cyl((0.35, -0.3, 2.26), 0.33, 0.11, GOLD, bevel=0.03, metal=0.5)
        h = k.sub((-0.25, -0.62, 2.32), (0, 90, 18))
        h.cyl((0, 0, 0), 0.08, 1.1, WOOD, bevel=0, sides=12)
        h.box((0, 0, 0.5), (0.3, 0.62, 0.3), TEAM, bevel=0.05)

    def tower(k):
        k = k.sub(scale=0.62)
        k.box((0, 0, 0.6), (7.8, 7.8, 1.2), "8f93a1", bevel=0.2)
        k.box((0, 0, 6), (6.6, 6.6, 10), STONE, bevel=0.2)
        rng = random.Random(4)
        for turn in range(4):
            f = k.sub((0, 0, 0), (0, 0, turn * 90))
            for row, z in enumerate((1.9, 3.1, 4.3, 5.5, 6.7, 7.9, 9.1)):
                for x in (-2.2, -0.75, 0.75, 2.2):
                    if rng.random() < 0.72 and not (abs(x) < 1 and 4 < z < 8):
                        f.box((x + (0.2 if row % 2 else -0.2), -3.3, z), (1.35, 0.26, 1.05), rng.choice(("9a9eac", "b9bcc7", STONE)), bevel=0.1)
                f.box((-3.2, -3.2, z), (1.1 if row % 2 else 0.8, 0.8 if row % 2 else 1.1, 1.12), "8f93a1", bevel=0.1)
            f.box((0, -3.35, 6.1), (1.7, 0.4, 2.9), DARK, bevel=0.1)
            f.box((0, -3.5, 6.1), (1.15, 0.2, 2.3), "ffcf6b", bevel=0.05, glow=1.6)
            f.box((0, -3.62, 6.1), (0.16, 0.1, 2.3), DARK, bevel=0)
            f.box((0, -3.62, 6.3), (1.15, 0.1, 0.16), DARK, bevel=0)
            f.box((0, -3.6, 4.55), (2.3, 0.8, 0.36), "8f93a1", bevel=0.08)
            for x in (-2.6, 0, 2.6):
                f.box((x, -3.55, 10.45), (0.6, 0.9, 0.8), DARK, bevel=0.08)
        k.box((0, 0, 11.3), (8, 8, 1), TEAM, bevel=0.15)
        for x in (-3, 0, 3):
            for y in (-3, 0, 3):
                if x or y:
                    k.box((x, y, 12.4), (1.7, 1.7, 1.4), STONE, bevel=0.14)
        k.cyl((0, 0, 14.6), 0.16, 6, DARK, bevel=0)
        k.box((1.65, 0, 16.5), (3, 0.16, 1.9), TEAM, bevel=0.04)
        k.ball((0, 0, 17.7), 0.55, GOLD)

    def tree(k):
        k = k.sub(scale=0.72)
        SURFACES.update({"5e9c48": "grass", "6fb054": "grass", "549040": "grass", "86c863": "grass", "467d38": "grass"})
        k.cyl((0, 0, 3), 1.05, 6, WOOD, top=0.66, sides=10, bevel=0)
        for x, y, turn, lean in ((-1.3, -0.4, 0, -38), (1.4, -0.2, 0, 40), (0.2, 1, 90, -35)):
            k.cyl((x, y, 6), 0.42, 3.4, WOOD, rot=(0, lean, turn), top=0.26, sides=8, bevel=0)
        for a in (20, 95, 160, 235, 310):
            k.sub((0, 0, 0), (0, 0, a)).box((1.05, 0, 0.3), (1.6, 0.55, 0.6), WOOD, rot=(0, 26, 0), bevel=0.14)
        leaves = [(0, 0, 9, 7, "549040"), (-2.9, -0.9, 7.5, 4.6, "5e9c48"), (3, -0.4, 7.8, 4.4, "467d38"), (0.4, -1.4, 11.3, 4.9, "6fb054"), (0.4, 2.4, 7.8, 4.6, "467d38"),
                  (-1.7, -2.4, 9.6, 3.4, "6fb054"), (2, -2.3, 9.9, 3.2, "5e9c48"), (-0.4, -0.6, 13, 3.2, "86c863"), (-3.2, 1.3, 9.4, 3.2, "5e9c48"), (3, 1.4, 10, 3, "6fb054"), (0.2, -3, 7.6, 3, "5e9c48")]
        for x, y, z, d, c in leaves:
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.5)
            k._done((x, y, z), (x * 20, y * 30, z * 10), (d, d, d * 0.86), mat(c), 0)
        for x, y, z in ((-1.5, -3.6, 8.6), (2.2, -2.9, 9.6), (-3.2, -2.9, 6.8)):
            k.ball((x, y, z), 0.8, "eb504a", rough=0.3)

    def wall(k):
        k = k.sub(scale=0.92)
        k.box((0, 0, 0.4), (9, 2.6, 0.8), "8f93a1", bevel=0.12)
        rng = random.Random(8)
        for row in range(4):
            z = 1.4 + row * 1.2
            for i in range(6 if row % 2 else 5):
                left = max(-4.5, -4.5 + i * 1.8 - (0.9 if row % 2 else 0))
                right = min(4.5, -4.5 + (i + 1) * 1.8 - (0.9 if row % 2 else 0))
                k.box(((left + right) / 2, 0, z), (right - left - 0.04, 2 + rng.uniform(-0.08, 0.12), 1.16), rng.choice((STONE, "9a9eac", "b9bcc7")), bevel=0.1)
        k.box((0, 0, 5.9), (9.2, 2.7, 0.7), TEAM, bevel=0.12)
        for x in (-4.3, 4.3):
            k.box((x, 0, 3), (0.9, 2.7, 5.2), "8f93a1", bevel=0.12)
        for _ in range(26):  # ivy hanging down from one side, thinner lower down
            z = rng.uniform(1.2, 5.6)
            k.box((2.6 + rng.uniform(-0.5, 0.5) * z / 2.4, -1.12, z), (0.62, 0.16, 0.62), rng.choice(("4f9440", "63a84c", "417f36")), rot=(rng.uniform(-20, 20), 45 + rng.uniform(-15, 15), 0), bevel=0.05)
        for x in (-3.4, 0, 3.4):
            k.box((x, 0, 6.8), (1.7, 2, 1.2), STONE, bevel=0.12)

    def lantern(k):  # 1 stud wide, 7 tall
        k.cyl((0, 0, 0.3), 0.6, 0.6, "8f93a1", bevel=0.1, sides=8)
        k.cyl((0, 0, 3.2), 0.17, 5.6, DARK, bevel=0, sides=8)
        k.box((0, -0.55, 5.9), (0.16, 1.3, 0.16), DARK, bevel=0.03)
        k.box((0, -1.05, 5.7), (0.8, 0.8, 0.14), IRON, bevel=0.04)
        k.cyl((0, -1.05, 5.9), 0.62, 0.4, IRON, top=0.1, sides=4, rot=(0, 0, 45), bevel=0)
        k.box((0, -1.05, 5.15), (0.52, 0.52, 0.9), "ffb84a", bevel=0.05, glow=1.5)
        for x in (-0.32, 0.32):
            for y in (-1.37, -0.73):
                k.box((x, y, 5.15), (0.1, 0.1, 1), IRON, bevel=0)
        k.box((0, -1.05, 4.62), (0.8, 0.8, 0.14), IRON, bevel=0.04)

    def stores(k):  # crates, a barrel and a sack of coins
        for x, y, z, w, t in ((0, 0, 1.1, 2.2, 8), (2.4, 0.3, 0.9, 1.8, -14), (0.3, 0.1, 2.95, 1.5, 25)):
            c = k.sub((x, y, z), (0, 0, t))
            c.box((0, 0, 0), (w * 0.92,) * 3, WOOD, bevel=0.03)
            for side in (-1, 1):
                for edge in (-1, 1):
                    c.box((side * w * 0.42, edge * w * 0.47, 0), (w * 0.16, w * 0.1, w), DARK, bevel=0.03)
                    c.box((0, edge * w * 0.47, side * w * 0.42), (w, w * 0.1, w * 0.16), DARK, bevel=0.03)
            c.box((0, -w * 0.47, 0), (w * 1.05, w * 0.06, w * 0.14), DARK, rot=(0, 45, 0), bevel=0.02)
        k.cyl((-2.2, 0.2, 1.2), 0.95, 2.4, WOOD, bevel=0.12, sides=14)
        for z in (0.5, 1.2, 1.9):
            k.ring((-2.2, 0.2, z), 0.95, 0.09, IRON)
        k.ball((-0.9, -1.7, 0.55), (1.5, 1.3, 1.3), "d9b77c")
        k.ring((-0.9, -1.7, 1.1), 0.32, 0.1, "b0642e")
        for i in range(6):
            k.cyl((-0.1 + i * 0.32, -2 + (i % 3) * 0.3, 0.08), 0.26, 0.1, GOLD, bevel=0.02)

    def bush(k):
        rng = random.Random(2)
        for x, y, d, c in ((0, 0, 2.4, "549040"), (-1.2, -0.3, 1.8, "5e9c48"), (1.2, -0.2, 1.9, "6fb054"), (0.3, -0.9, 1.6, "86c863")):
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.5)
            k._done((x, y, d * 0.32), (x * 30, 0, y * 50), (d, d, d * 0.85), mat(c), 0)
        for _ in range(7):
            a = rng.uniform(3.4, 6)
            k.ball((1.5 * math.cos(a), -0.4 + 1.1 * math.sin(a), rng.uniform(0.7, 1.3)), 0.3, rng.choice(("ffffff", "ffd23f", "ff8fb8")))

    def banner(k):  # hangs on the back wall
        k.box((0, 0, 4.4), (3.2, 0.24, 0.24), DARK, bevel=0.05)
        k.box((0, 0, 2.4), (2.6, 0.14, 3.8), TEAM, bevel=0.03)
        k.box((0, -0.02, 0.35), (1.84, 0.14, 1.84), TEAM, rot=(0, 45, 0), bevel=0.03)
        for x in (-1.15, 1.15):
            k.box((x, -0.09, 2.4), (0.14, 0.06, 3.8), GOLD, bevel=0)
        for s in (-1, 1):  # two heads: the clone mark
            k.cyl((s * 0.42, -0.1 - s * 0.03, 3), 0.42, 0.1, "ffffff" if s > 0 else "ffd7d2", rot=(90, 0, 0), bevel=0)
            k.box((s * 0.42, -0.1 - s * 0.03, 1.95), (0.95, 0.1, 1), "ffffff" if s > 0 else "ffd7d2", bevel=0.04)

    EXTRAS.update(lantern=lantern, stores=stores, bush=bush, banner=banner)
    return [("BIGGER ARMY", army), ("MORE WORKERS", work), ("STRONGER CLONES", training), ("BETTER SWORD", swordsmith), ("WORKBENCH", bench), ("TOWER", tower), ("TREE", tree), ("WALL", wall)], 4, 11.5, 11.2


def camps():
    def tents(k):
        k.cyl((0, 0, 0.05), 9, 0.2, "d4ad74", bevel=0)
        for x, y, c in ((-5, 3, "c9473e"), (5, 3.4, "d9873a"), (0, 5.8, "c9473e")):
            k.cyl((x, y, 1.9), 2.7, 3.8, c, top=0.05, sides=4, bevel=0, rot=(0, 0, 45))
        for i in range(13):
            a = R(-20 + i * 18.4)
            k.cyl((8.6 * math.cos(a), 8.6 * math.sin(a), 1.6), 0.4, 3.4, "8a5c34", top=0.03, sides=6, bevel=0)
        k.cyl((0, -2, 0.4), 1.2, 0.5, "6d6f78", sides=10)
        k.cyl((0, -2, 1.3), 0.7, 1.7, "ff8a2b", top=0.02, sides=6, bevel=0, glow=5)
        k.box((0, 2.4, 0.5), (2, 2, 1), "343a4e")
        k.box((0, 2.4, 2.2), (1.7, 1.7, 2.6), "aee8ff", see=0.6)

    def castle(k):
        s = "a6a9b4"
        for x, y, w, d in ((0, 6.5, 14, 1.4), (-7, 0.5, 1.4, 12), (7, 0.5, 1.4, 12), (-4.7, -5.5, 4.6, 1.4), (4.7, -5.5, 4.6, 1.4)):
            k.box((x, y, 1.9), (w, d, 3.8), s, bevel=0.1)
            n = int(max(w, d) // 1.6)
            for i in range(n):
                o = (i - (n - 1) / 2) * 1.6
                k.box((x + (o if w > d else 0), y + (0 if w > d else o), 4.2), (0.8, 0.8, 0.8) if False else ((0.8, 1.4, 0.8) if w > d else (1.4, 0.8, 0.8)), s, bevel=0.05)
        for x in (-7, 7):
            for y in (-5.5, 6.5):
                k.cyl((x, y, 3.1), 1.6, 6.2, "8f93a1", bevel=0.1)
                k.cyl((x, y, 7.4), 2, 2.4, "8c1626", top=0.03, bevel=0)
        k.box((0, 1, 0.5), (2.4, 2.4, 1), "343a4e")
        k.box((0, 1, 2.4), (2, 2, 3), "aee8ff", see=0.6)

    def factory(k):
        k.box((0, 0, 0.15), (17, 14, 0.3), "5b6072", bevel=0.05)
        k.box((0, 4.2, 3), (13, 4.6, 6), "747b90", bevel=0.15)
        for i in range(4):
            k.box((-4.8 + i * 3.2, 4.2, 6.5), (2.8, 4.6, 1), "5b6072", rot=(0, 18, 0), bevel=0.05)
        for x in (-4.5, -1.5):
            k.cyl((x, 5.2, 7.2), 0.8, 2.8, "a34a3c", bevel=0.1)
            k.cyl((x, 5.2, 8.6), 0.85, 0.5, "f0f0f0")
            for j in range(3):
                k.ball((x + j * 0.7, 5.2, 9.5 + j * 0.8), 1.1 + j * 0.3, "c9a8e6", see=0.8)
        k.box((3.4, 1.85, 1.9), (3.6, 0.2, 3.4), "20242e")
        k.box((3.4, -1.6, 0.8), (3, 7, 0.6), "2b3044", bevel=0.1)
        for y in (0.3, -1.8, -3.9):
            person(k.sub((3.4, y, 1.1), scale=0.5), "6c5a86", "3d2f57", "2a1f40", None, eyes="ff3b4a", mouth="flat")
        k.box((-4, -2.6, 0.7), (2.4, 2.4, 1), "343a4e")
        k.box((-4, -2.6, 2.6), (2, 2, 3), "aee8ff", see=0.6)
        k.text((-2.6, 1.8, 4.6), "COPY WORKS", 1.3, "ffd23f", glow=2)

    return [("WAR CAMP", tents), ("STONE FORT", castle), ("COPY FACTORY", factory)], 3, 20, 18


# --- picture ------------------------------------------------------------------------------

bpy.ops.wm.read_factory_settings(use_empty=True)
designs, columns, wide, tall = {"clones": clones, "mutations": mutations, "machines": machines, "enemies": enemies, "pods": pods, "home": home, "camps": camps}[JOB]()
rows = math.ceil(len(designs) / columns)
UP = {"machines": 5.6, "camps": 3.6, "pods": 2.9, "home": 4.6}.get(JOB, 2.8)
ELEV = 32 if JOB == "camps" else 12
gap = tall + 2.6
for i, (name, draw) in enumerate(designs):
    col, row = i % columns, i // columns
    x = (col - (columns - 1) / 2) * wide
    z = ((rows - 1) / 2 - row) * gap
    stage = Kit(x, 0, z)
    # each design stands on its own disc in its own cell; the camera is orthographic
    stage.cyl((0, 0.4, -0.2), wide * 0.44, 0.36, "4a5475", bevel=0.08)
    draw(stage.sub((0, 0, 0), (0, 0, {"camps": 0}.get(JOB, 24))))
    label = stage.sub((0, -wide * 0.46, -1.15 if JOB != "camps" else -2.4), (-ELEV, 0, 0))
    size = {"machines": 1.0, "home": 0.8, "camps": 1.25}.get(JOB, 0.6)
    label.text((0, 0, 0), f"{i + 1}. {name}", size, "ffffff")

bpy.ops.object.light_add(type="SUN", rotation=(R(48), R(12), R(-32)))
bpy.context.object.data.energy = 3.4
bpy.context.object.data.angle = 0.15
bpy.ops.object.light_add(type="SUN", rotation=(R(65), 0, R(120)))
bpy.context.object.data.energy = 1.1
bpy.context.object.data.color = (0.6, 0.75, 1)
bpy.ops.object.light_add(type="SUN", rotation=(R(80), 0, R(8)))
bpy.context.object.data.energy = 1.3
bpy.context.object.data.use_shadow = False
world = bpy.data.worlds.new("w")
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (*lin("2c3558"), 1)
bg.inputs[1].default_value = 1.0
scene = bpy.context.scene
scene.world = world
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.type = "ORTHO"
width, height = columns * wide + 1, rows * gap + 0.6
cam.data.ortho_scale = max(width, height)
cam.data.clip_end = 500
e = R(ELEV)
centre = Vector((0, 0, UP - 0.9))
cam.location = centre + Vector((0, -math.cos(e), math.sin(e))) * 90
cam.rotation_euler = (R(90) - e, 0, 0)
scene.render.resolution_x = 1800
scene.render.resolution_y = int(1800 * height / width)
if scene.render.resolution_y > 1300:
    scene.render.resolution_x = int(1300 * width / height)
    scene.render.resolution_y = 1300
for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = engine
        break
    except TypeError:
        pass
scene.eevee.taa_render_samples = 32
scene.view_settings.view_transform = "Standard"
os.makedirs(OUT, exist_ok=True)
scene.render.filepath = os.path.join(OUT, JOB + ".png")
bpy.ops.render.render(write_still=True)
print("DONE", JOB)
