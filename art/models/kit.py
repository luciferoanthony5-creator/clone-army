"""Modelling kit for the clone game's characters, bosses, camps and props.

Units are studs in Roblox axes: X right, Y up, a character faces -Z. Every model is a set of
named pieces (a body part, a weapon), each piece one mesh coloured per face, no textures.
A colour is a name from PAL; "!name" makes it glow, "~name" see-through. Steel names get a slight shine.
Pictures: blender --background --factory-startup --python art/models/<file>.py -- <sheet> ...
"""
import math
import os
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.environ.get("KIT_OUT") or os.path.join(os.path.dirname(os.path.dirname(HERE)), "options", "models")
os.makedirs(OUT, exist_ok=True)
LITE = False  # light.py: no rounded edges, fewer sides
C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # Roblox axes to Blender axes

PAL = {
    # classic Roblox brick colours
    "red": (196, 40, 28), "red_d": (128, 28, 24), "blue": (13, 105, 172), "blue_d": (16, 58, 112), "yellow": (245, 205, 48),
    "green": (75, 151, 75), "green_d": (40, 98, 56), "green_l": (128, 196, 88), "lime": (120, 206, 60), "orange": (226, 130, 48),
    "orange_l": (255, 176, 40), "white": (242, 243, 243), "cream": (240, 226, 190), "tan": (215, 197, 154), "black": (30, 33, 40),
    "dark": (52, 55, 64), "grey": (99, 95, 98), "grey_l": (163, 162, 165), "brown": (105, 64, 40), "brown_d": (70, 44, 32),
    "wood": (160, 105, 62), "wood_l": (196, 142, 88), "wood_d": (116, 72, 44), "gold": (255, 208, 64), "gold_d": (222, 154, 34),
    "purple": (108, 58, 190), "purple_d": (64, 34, 112), "purple_l": (166, 112, 232), "pink": (238, 110, 170), "cyan": (40, 190, 236),
    "ice": (128, 206, 240), "ice_l": (204, 238, 252), "ice_d": (58, 134, 196), "snow": (240, 246, 252), "navy": (26, 44, 84),
    "skin": (250, 208, 92), "skin_tan": (224, 166, 120), "skin_brown": (150, 98, 68), "troll": (108, 172, 214), "troll_d": (70, 126, 176),
    "bone": (234, 222, 190), "bone_d": (190, 172, 134), "basalt": (58, 52, 58), "basalt_l": (88, 78, 84), "basalt_d": (38, 34, 40),
    "sand": (222, 174, 110), "canyon": (196, 106, 62), "canyon_d": (150, 74, 48), "moss": (98, 152, 58), "stone": (140, 142, 148),
    "stone_l": (176, 178, 184), "stone_d": (98, 100, 108), "grass": (92, 172, 74), "leather": (126, 78, 46), "leather_d": (84, 52, 34),
    "straw": (232, 196, 104), "ink": (24, 22, 28), "tongue": (222, 84, 84),
    # shiny
    "steel": (150, 160, 176), "steel_l": (204, 212, 224), "steel_d": (86, 96, 114), "iron": (62, 68, 80), "brass": (240, 178, 46),
    "night": (38, 36, 50), "night_l": (66, 62, 86),
    # glow
    "lava": (255, 110, 10), "lava_l": (255, 190, 50), "sky": (60, 210, 255), "violet": (176, 84, 255), "crimson": (255, 40, 50),
    "leaf": (120, 255, 90), "sun": (255, 220, 90), "rose": (255, 90, 190),
}
SHINY = {"steel", "steel_l", "steel_d", "iron", "brass", "night", "night_l", "gold", "gold_d"}
SIDES = (1, -1)


def mat4(pos=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    rx, ry, rz = (math.radians(a) for a in rot)
    return (Matrix.Translation(Vector(pos)) @ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(ry, 4, "Y")
            @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Diagonal((scale, scale, scale, 1)) if not isinstance(scale, tuple) else
            Matrix.Translation(Vector(pos)) @ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(ry, 4, "Y")
            @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Diagonal((*scale, 1)))


def mirror(poly):
    """Closes half an outline (x >= 0, top to bottom) into a whole one."""
    return list(poly) + [(-x, y) for x, y in reversed(poly) if x > 1e-6]


class Geo:
    """One mesh under construction."""

    def __init__(self, seed=1):
        self.v, self.f, self.c, self.m = [], [], [], []
        self.shapes = []  # where each shape starts: (first corner, first face, in the hand)
        self.held = 0
        self.rng = random.Random(seed)
        self.stack = [Matrix.Identity(4)]

    # -- placing a group of shapes: with g.at(pos, rot): ... --
    def at(self, pos=(0, 0, 0), rot=(0, 0, 0), scale=1.0, held=False):
        """A frame to draw in. held: what is drawn sits in the hand and is never cut at a joint."""
        geo, m = self, mat4(pos, rot, scale)

        class Frame:
            def __enter__(s):
                geo.stack.append(geo.stack[-1] @ s.m)
                geo.held += held

            def __exit__(s, *_):
                geo.stack.pop()
                geo.held -= held
        f = Frame()
        f.m = m
        return f

    def _bm(self, bm, color, pos=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, jitter=0.03):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel > 0 and not LITE:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
        m = self.stack[-1] @ mat4(pos, rot)
        flip = m.determinant() < 0
        glow = color.startswith("!")
        name = color.lstrip("!~")
        k = 1 if glow else self.rng.uniform(1 - jitter, 1 + jitter)
        col = tuple(min(x / 255 * k, 1) for x in PAL[name]) + (1,)
        base = len(self.v)
        self.shapes.append((base, len(self.f), self.held > 0))
        bm.verts.ensure_lookup_table()
        for i, v in enumerate(bm.verts):
            v.index = i
            self.v.append(m @ v.co)
        for f in bm.faces:
            idx = [base + v.index for v in f.verts]
            self.f.append(idx[::-1] if flip else idx)
            self.c.append(col)
            self.m.append(3 if color[0] == "~" else 2 if glow else 1 if name in SHINY else 0)
        bm.free()

    def mesh(self, verts, faces, color, pos=(0, 0, 0), rot=(0, 0, 0), bevel=0.0):
        bm = bmesh.new()
        bv = [bm.verts.new(v) for v in verts]
        for f in faces:
            try:
                bm.faces.new([bv[i] for i in f])
            except ValueError:
                pass
        self._bm(bm, color, pos, rot, bevel)

    def add(self, model, at=(0, 0, 0), turn=0.0, k=1.0):
        """Puts a whole posed model into this mesh."""
        model.rig()
        w = self.stack[-1] @ mat4(at, (0, turn, 0), k * model.scale)
        for piece, src in model.parts.items():
            m = w @ model.joint(piece)
            base = len(self.v)
            self.shapes.append((base, len(self.f), self.held > 0))
            self.v += [m @ v for v in src.v]
            self.f += [[base + i for i in f] for f in src.f]
            self.c += src.c
            self.m += src.m

    # -- shapes --
    def box(self, pos, size, color, rot=(0, 0, 0), bevel=None):
        self.taper((0, 0, 0), (size[0], size[2]), (size[0], size[2]), size[1], color, bevel=min(0.18, min(size) * 0.16) if bevel is None else bevel,
                   mid=True, frame=(pos, rot))

    def taper(self, pos, bottom, top, h, color, rot=(0, 0, 0), bevel=0.06, shift=(0, 0), mid=False, frame=None):
        """Four-sided block; pos is the middle of its underside, bottom and top are (x, z)."""
        bx, bz, tx, tz = bottom[0] / 2, bottom[1] / 2, top[0] / 2, top[1] / 2
        lo, hi = (-h / 2, h / 2) if mid else (0, h)
        sx, sz = shift
        v = [(-bx, lo, -bz), (bx, lo, -bz), (bx, lo, bz), (-bx, lo, bz),
             (-tx + sx, hi, -tz + sz), (tx + sx, hi, -tz + sz), (tx + sx, hi, tz + sz), (-tx + sx, hi, tz + sz)]
        f = [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (0, 3, 7, 4)]
        p, r = frame or (pos, rot)
        self.mesh(v, f, color, p, r, bevel)

    def rings(self, rings, color, pos=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, cap=True):
        """Skin over a list of point rings of equal length; a one-point ring closes to a tip."""
        v, f, idx = [], [], []
        for r in rings:
            idx.append(list(range(len(v), len(v) + len(r))))
            v += r
        for a, b in zip(idx, idx[1:]):
            n = max(len(a), len(b))
            for i in range(n):
                j = (i + 1) % n
                if len(a) == 1 and len(b) == 1:
                    continue
                f.append((a[0], b[i], b[j]) if len(a) == 1 else (a[i], a[j], b[0]) if len(b) == 1 else (a[i], a[j], b[j], b[i]))
        for e in (idx[0], idx[-1]):
            if cap and len(e) > 2:
                f.append(tuple(e))
        self.mesh(v, f, color, pos, rot, bevel)

    def lathe(self, pos, profile, color, segs=12, rot=(0, 0, 0), bevel=0.0, turn=0.0, cap=True):
        """Turns [(radius, y), ...] around Y."""
        if LITE:
            segs = 20 if segs >= 40 else min(segs, 14)
        self.rings([[(0, y, 0)] if r < 1e-6 else [(r * math.cos(2 * math.pi * (i + turn) / segs), y, r * math.sin(2 * math.pi * (i + turn) / segs)) for i in range(segs)]
                    for r, y in profile], color, pos, rot, bevel, cap)

    def cyl(self, pos, r, h, color, rot=(0, 0, 0), segs=12, r2=None, bevel=None):
        r2 = r if r2 is None else r2
        b = min(0.12, min(r, r2, h) * 0.2) if bevel is None else bevel
        self.lathe(pos, [(r - b, -h / 2), (r, -h / 2 + b), (r2, h / 2 - b), (r2 - b, h / 2)] if b > 0 else [(r, -h / 2), (r2, h / 2)], color, segs, rot)

    def tube(self, sections, color, pos=(0, 0, 0), rot=(0, 0, 0), bevel=0.0):
        """Eight-sided skin round a body part: (y, half width, half depth, z middle, corner cut)."""
        rs = []
        for y, w, d, z, c in sections:
            k = min(w, d) * c
            rs.append([(x, y, z + q) for x, q in ((w, -d + k), (w, d - k), (w - k, d), (-w + k, d), (-w, d - k), (-w, -d + k), (-w + k, -d), (w - k, -d))])
        self.rings(rs, color, pos, rot, bevel)

    def prism(self, pos, poly, depth, color, rot=(0, 0, 0), bevel=0.0):
        """An outline [(x, y), ...] with thickness along Z."""
        n = len(poly)
        self.mesh([(x, y, -depth / 2) for x, y in poly] + [(x, y, depth / 2) for x, y in poly],
                  [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], color, pos, rot, bevel)

    def path(self, pts, radii, color, segs=6, flat=1.0, bevel=0.0, turn=0.5):
        """A bar through points whose thickness follows radii: horns, branches, bows, ropes."""
        pts = [Vector(p) for p in pts]
        if not isinstance(radii, (list, tuple)):
            radii = [radii] * len(pts)
        rs, side = [], None
        for i, p in enumerate(pts):
            d = ((pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)])).normalized()
            ref = side if side is not None else (Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0)))
            side = (ref - d * ref.dot(d)).normalized()
            up = d.cross(side)
            r = radii[i]
            rs.append([tuple(p)] if r < 1e-6 else [tuple(p + side * (r * flat * math.cos(2 * math.pi * (k + turn) / segs)) + up * (r * math.sin(2 * math.pi * (k + turn) / segs))) for k in range(segs)])
        self.rings(rs, color, bevel=bevel)

    def beam(self, a, b, t, color, t2=None, bevel=0.03):
        """Square bar between two points: t wide, t2 high."""
        a, b = Vector(a), Vector(b)
        z = (b - a).normalized()
        up = Vector((1, 0, 0)) if abs(z.y) > 0.99 else Vector((0, 1, 0))
        x = up.cross(z).normalized()
        y = z.cross(x)
        w, h = t / 2, (t2 or t) / 2
        self.rings([[tuple(e + x * p + y * q) for p, q in ((-w, -h), (w, -h), (w, h), (-w, h))] for e in (a, b)], color, bevel=bevel)

    def crystal(self, a, b, r, color, segs=6, waist=0.68):
        """A cut gem from its foot a to its point b."""
        a, b = Vector(a), Vector(b)
        self.path([a, a + (b - a) * waist, b], [r * 0.72, r, 0], color, segs)

    def rock(self, pos, size, color, seed=None, rot=(0, 0, 0), rough=0.16, cut=0.3, bevel=0.0):
        """A chunky boulder: a block with cut corners, each corner a little off."""
        r = random.Random(seed) if seed is not None else self.rng
        pts = []
        for sx in SIDES:
            for sy in SIDES:
                for sz in SIDES:
                    for ax in range(3):
                        p = [sx, sy, sz]
                        p[ax] *= 1 - cut * 2 * r.uniform(0.6, 1.2)
                        pts.append([p[i] * size[i] / 2 * (1 + r.uniform(-rough, rough * 0.3)) for i in range(3)])
        bm = bmesh.new()
        for p in pts:
            bm.verts.new(p)
        out = bmesh.ops.convex_hull(bm, input=bm.verts)
        bmesh.ops.delete(bm, geom=[g for g in set(out["geom_interior"]) | set(out["geom_unused"]) if isinstance(g, bmesh.types.BMVert)], context="VERTS")
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(14), verts=bm.verts, edges=bm.edges)
        self._bm(bm, color, pos, rot, bevel)

    def stud(self, pos, r, color, rot=(90, 0, 0), h=0.08):
        self.cyl(pos, r, h, color, rot, 8, bevel=0)


class Model:
    """Named pieces, each turned round its own joint. A piece hangs from its parent, so a bent
    knee carries the foot along. Arms and legs are drawn whole and cut at elbow and knee."""
    JOINT = {"RArm": (1.5, 3.6, 0), "LArm": (-1.5, 3.6, 0), "RLeg": (0.5, 2, 0), "LLeg": (-0.5, 2, 0), "Head": (0, 4, 0), "Torso": (0, 2, 0),
             "RFore": (1.5, 3.0, 0), "LFore": (-1.5, 3.0, 0), "RShin": (0.5, 1.1, 0), "LShin": (-0.5, 1.1, 0), "RFoot": (0.5, 0.42, 0), "LFoot": (-0.5, 0.42, 0)}
    PARENT = {"RArm": "Torso", "LArm": "Torso", "Head": "Torso", "RFore": "RArm", "LFore": "LArm", "RShin": "RLeg", "LShin": "LLeg", "RFoot": "RShin", "LFoot": "LShin"}
    CUTS = (("RArm", "RFore", 3.0), ("LArm", "LFore", 3.0), ("RLeg", "RShin", 1.1), ("LLeg", "LShin", 1.1))

    def __init__(self, name, title=None, scale=1.0, seed=1):
        self.name, self.title, self.scale, self.seed = name, title or name, scale, seed
        self.parts, self.pose, self.lift, self.ground, self.texts = {}, {}, 0, None, []
        self.joints, self.parents, self.shift = dict(self.JOINT), dict(self.PARENT), {}
        self.feet, self.rigged, self.built = False, False, []

    def hinge(self, piece, at, parent=None):
        """Gives a piece its turning point and what it hangs from."""
        self.joints[piece] = at
        if parent:
            self.parents[piece] = parent
        return self[piece]

    def rig(self):
        """Cuts arms at the elbow and legs at the knee (and ankle, for bare feet)."""
        if self.rigged:
            return
        self.rigged = True
        for upper, lower, y in self.CUTS + ((("RShin", "RFoot", 0.5), ("LShin", "LFoot", 0.5)) if self.feet else ()):
            if upper in self.parts and lower not in self.parts:
                self.parts[upper], self.parts[lower] = split(self.parts[upper], y, "Arm" in upper)

    def __getitem__(self, piece):
        if piece not in self.parts:
            self.parts[piece] = Geo(self.seed + len(self.parts))
        return self.parts[piece]

    def joint(self, piece):
        """Where a posed piece goes, from its place on the standing body."""
        j = Vector(self.joints.get(piece, (0, 0, 0)))
        own = Matrix.Translation(Vector(self.shift.get(piece, (0, 0, 0)))) @ Matrix.Translation(j) @ mat4((0, 0, 0), self.pose.get(piece, (0, 0, 0))) @ Matrix.Translation(-j)
        up = self.parents.get(piece)
        return (self.joint(up) if up else Matrix.Translation((0, self.lift, 0))) @ own

    def plant(self, soles=None):
        """Raises or lowers the body until its lowest foot stands on the ground."""
        self.lift = 0
        soles = soles or [(p, (s * 0.5, 0, z)) for s, p in ((1, "RFoot"), (-1, "LFoot")) for z in (-0.75, 0.45)]
        self.lift = -min((self.joint(p) @ Vector(q)).y for p, q in soles)

    def repose(self):
        """Moves the finished pieces to the present pose, for one picture of a film."""
        for ob, piece, world, back in self.built:
            ob.matrix_world = C @ world @ self.joint(piece) @ back @ C.inverted()

    def finish(self, at=(0, 0, 0), turn=0.0, scale=1.0):
        self.rig()
        world = mat4(at, (0, turn, 0), self.scale * scale)
        obs = []
        for piece, g in self.parts.items():
            if not g.f:
                continue
            m = world @ self.joint(piece)
            obs.append(build(f"{self.name}__{piece}", g, m))
            self.built.append((obs[-1], piece, world, m.inverted()))
        for body, pos, size, color in self.texts:
            t = text(body, pos, size, color)
            t.matrix_world = C @ world @ C.inverted() @ t.matrix_basis
        return obs


def split(g, y, arm):
    """Parts a limb at height y. Whole shapes go to the side they sit on; long ones are cut and
    get a round joint inside, so a bent limb shows no gap. Things held in front go with the hand."""
    up, low = Geo(), Geo()
    ends = [n for n in g.shapes[1:]] + [(len(g.v), len(g.f), False)]
    for (v0, f0, hand), (v1, f1, _) in zip(g.shapes, ends):
        vs, fs = g.v[v0:v1], [[i - v0 for i in f] for f in g.f[f0:f1]]
        lo, hi = Vector([min(v[k] for v in vs) for k in range(3)]), Vector([max(v[k] for v in vs) for k in range(3)])
        mid = (lo + hi) / 2
        held = hand or arm and (mid.z < -0.7 or lo.z < -0.95 and lo.y < y)

        def put(to, bm):
            base = len(to.v)
            to.shapes.append((base, len(to.f), held))
            bm.verts.index_update()
            to.v += [v.co.copy() for v in bm.verts]
            for f in bm.faces:
                to.f.append([base + v.index for v in f.verts])
                to.c.append(g.c[f0])
                to.m.append(g.m[f0])
            bm.free()

        def mesh():
            bm = bmesh.new()
            bv = [bm.verts.new(v) for v in vs]
            for f in fs:
                bm.faces.new([bv[i] for i in f])
            return bm
        if held or min(y - lo.y, hi.y - y) < 0.3:
            put(low if held or mid.y < y else up, mesh())
            continue
        for to, inner in ((up, True), (low, False)):
            bm = mesh()
            cut = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, y, 0), plane_no=(0, 1, 0), clear_inner=inner, clear_outer=not inner)
            bmesh.ops.contextual_create(bm, geom=[e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)])
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            put(to, bm)
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=(hi.z - lo.z) * 0.48, radius2=(hi.z - lo.z) * 0.48, depth=(hi.x - lo.x) * 0.96,
                              matrix=Matrix.Translation((mid.x, y, mid.z)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
        put(up, bm)
    return up, low


def materials():
    if "Paint" in bpy.data.materials:
        return [bpy.data.materials[n] for n in ("Paint", "Metal", "Glow", "Jelly")]
    out = []
    for name, rough, metal in (("Paint", 0.62, 0), ("Metal", 0.34, 0.18), ("Glow", 0.5, 0), ("Jelly", 0.12, 0)):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        t = m.node_tree
        p = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")
        a = t.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Col"
        t.links.new(a.outputs["Color"], p.inputs["Base Color"])
        p.inputs["Roughness"].default_value = rough
        p.inputs["Metallic"].default_value = metal
        if name == "Glow":
            t.links.new(a.outputs["Color"], p.inputs["Emission Color"])
            p.inputs["Emission Strength"].default_value = 1.15
        if name == "Jelly":
            p.inputs["Alpha"].default_value = 0.62
            m.surface_render_method = "BLENDED"
            m.use_transparency_overlap = False
        out.append(m)
    return out


def build(name, g, m):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(C @ (m @ v)) for v in g.v], [], g.f)
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    k = 0
    for p, c, mi in zip(me.polygons, g.c, g.m):
        p.material_index = mi
        p.use_smooth = True
        for _ in p.vertices:
            col.data[k].color_srgb = c
            k += 1
    for mt in materials():
        me.materials.append(mt)
    me.set_sharp_from_angle(angle=math.radians(33))
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


# -- pictures ------------------------------------------------------------------------------

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def text(body, at, size, color=(1, 1, 1), rot=(90, 0, 180)):
    cu = bpy.data.curves.new("t", "FONT")
    cu.body, cu.size, cu.align_x, cu.align_y, cu.extrude = body, size, "CENTER", "CENTER", 0.015
    for f in ("C:/Windows/Fonts/ariblk.ttf", "C:/Windows/Fonts/arialbd.ttf"):
        if os.path.exists(f):
            cu.font = bpy.data.fonts.load(f, check_existing=True)
            break
    ob = bpy.data.objects.new("t", cu)
    ob.location = C @ Vector(at)
    ob.rotation_euler = [math.radians(a) for a in rot]
    m = bpy.data.materials.new("text")
    m.use_nodes = True
    p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = (*color, 1)
    p.inputs["Emission Color"].default_value = (*color, 1)
    p.inputs["Emission Strength"].default_value = 0.6
    cu.materials.append(m)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def sheet(name, models, spacing=5.2, view=(0.0, 0.2, 1), size=(2000, 1000), ground="grass", plinth=True, turn=-20, label=0.42, wide=1.9, lens=70, floor_color=(0.10, 0.30, 0.58), extra=(), film=None, floor=None):
    """Stands the models in a row, left to right, and saves options/models/<name>.png."""
    sc = bpy.context.scene
    fit = [v.co.copy() for ob in extra for v in ob.data.vertices]
    n = len(models)
    sp = spacing if isinstance(spacing, (list, tuple)) else [spacing] * n
    x = 0
    for i, mo in enumerate(models):
        x -= sp[i] / 2
        top = 0.0
        if plinth:
            w = wide * mo.scale
            g = Geo(3)
            g.lathe((x, -0.7, 0), [(w * 1.12, 0), (w * 1.12, 0.42), (w * 1.02, 0.5), (w * 1.02, 0.7)], "dark", 8, turn=0.5)
            g.lathe((x, 0, 0), [(w * 0.98, 0), (w * 0.98, 0.1), (w * 0.93, 0.16)], mo.ground or ground, 8, turn=0.5)
            build("plinth", g, Matrix.Identity(4))
            top = 0.16
            fit += [C @ Vector((x + q * w * 1.2, -0.8, z * w * 1.12)) for q in SIDES for z in (-1, 0.5)]
        obs = mo.finish((x, top, 0), turn)
        for ob in obs:
            fit += [v.co.copy() for v in ob.data.vertices]
        if label:
            zf = -(wide * mo.scale * 1.12 * math.cos(math.pi / 8) + 0.02) if plinth else -(sp[i] * 0.5)
            text(mo.title.upper(), (x, -0.47 if plinth else 0.05, zf - (0.0 if plinth else 0)), label if plinth else label, rot=(90, 0, 180) if plinth else (0, 0, 180))
            fit.append(C @ Vector((x, -0.8, zf)))
        x -= sp[i] / 2
    shoot(name, fit, view, size, lens, floor if floor is not None else -0.7 if plinth else 0, floor_color, film)


def shoot(name, fit, view=(0.0, 0.2, 1), size=(2000, 1000), lens=70, floor=-0.7, floor_color=(0.10, 0.30, 0.58), film=None):
    sc = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=6000, location=(0, 0, floor))
    m = bpy.data.materials.new("floor")
    m.use_nodes = True
    p = next(k for k in m.node_tree.nodes if k.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = (*floor_color, 1)
    p.inputs["Roughness"].default_value = 1
    p.inputs["Specular IOR Level"].default_value = 0
    bpy.context.object.data.materials.append(m)
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    b = next(k for k in w.node_tree.nodes if k.type == "BACKGROUND")
    b.inputs[0].default_value = (0.74, 0.86, 1, 1)
    b.inputs[1].default_value = 0.45
    for rot, e, c, ang in (((48, 0, 145), 2.5, (1, 0.95, 0.86), 3), ((62, 0, 235), 0.45, (0.75, 0.86, 1), 20), ((60, 0, 0), 0.7, (0.8, 0.9, 1), 10)):
        l = bpy.data.lights.new("sun", "SUN")
        l.energy, l.color, l.angle = e, c, math.radians(ang)
        o = bpy.data.objects.new("sun", l)
        o.rotation_euler = [math.radians(a) for a in rot]
        sc.collection.objects.link(o)
    cd = bpy.data.cameras.new("cam")
    cd.lens, cd.clip_end = lens, 5000
    cam = bpy.data.objects.new("cam", cd)
    sc.collection.objects.link(cam)
    d = (C.to_3x3() @ Vector((view[0], view[1], -view[2]))).normalized()
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    sc.render.resolution_x, sc.render.resolution_y = size
    bpy.context.view_layer.update()
    loc, _ = cam.camera_fit_coords(bpy.context.evaluated_depsgraph_get(), [q for v in fit for q in v])
    cam.location = loc + d * (loc - Vector(fit[0])).length * 0.05
    try:
        sc.render.engine = "BLENDER_EEVEE"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.eevee.taa_render_samples = 48
    try:
        sc.eevee.use_raytracing = True
    except AttributeError:
        pass
    sc.view_settings.view_transform = "Standard"
    if film:  # (picture numbers, folder, function that poses the models for picture i)
        count, folder, pose = film
        sc.eevee.taa_render_samples = 16
        for i in count:
            pose(i)
            sc.render.filepath = os.path.join(folder, f"{i:03d}.png")
            bpy.ops.render.render(write_still=True)
        print("FILM", name, len(count))
        return
    path = os.path.join(OUT, name + ".png")
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("SHEET", path)
