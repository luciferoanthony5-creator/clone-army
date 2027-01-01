"""Characters on Roblox's new kind of avatar: shaped limbs, a bending spine, hands with five fingers.
avatar.blend is Roblox's own reference body (Mannequin, create.roblox.com/docs/avatar/resources) with
its real joint names, scaled to our size. Clothes are cut from the body itself, so they bend with it.
Run: blender --background --factory-startup --python art/models/modern.py -- stand | hands | classes | raiders | dark-knights | clones | run <folder> | run-<group> <folder> [pictures]"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
from kit import *
import people, classes, enemies, clones
from people import SIDES, sword, cutlass, heater, grow, mirror

HERE_BLEND = os.path.join(os.path.dirname(os.path.abspath(__file__)), "avatar.blend")
HAND = 1.28  # hands a little larger than life, so fingers read from afar
TILT = 32.8  # the arms of the resting body point this far outward
SIDE = {1: "Right", -1: "Left"}
ROUND = [(0.0, -0.02), (0.2, -0.01), (0.38, 0.04), (0.5, 0.12), (0.575, 0.22), (people.R, 0.34), (people.R, 0.92), (0.58, 1.04), (0.5, 1.14), (0.36, 1.21), (0.18, 1.245), (0.0, 1.25)]


# The reference body is tall and thin; ours are sturdy: short legs, broad body and limbs, big head.
HIP, NECK, LEGS_Y, BODY_Y, WIDE, DEEP, SKULL = 2.76, 4.55, 0.78, 0.92, 1.2, 1.26, 0.94


def sturdy(p):
    y = p.y * LEGS_Y if p.y < HIP else HIP * LEGS_Y + (min(p.y, NECK) - HIP) * BODY_Y + max(0.0, p.y - NECK)
    return Vector((p.x * WIDE, y, p.z * DEEP))


def color_index(name):
    """Colour and material number the way the kit writes them: ! glows."""
    g = Geo(1)
    g.box((0, 0, 0), (1, 1, 1), name, bevel=0)
    return g.c[0], g.m[0]


class Avatar:
    def __init__(self, title, scale=1.0):
        self.title, self.scale = title, scale
        with bpy.data.libraries.load(HERE_BLEND) as (src, dst):
            dst.objects = list(src.objects)
        self.body = {}
        for o in dst.objects:
            bpy.context.scene.collection.objects.link(o)
            if o.type == "ARMATURE":
                self.arm = o
                o.hide_render = True
            else:
                self.body[o.name.split("_Geo")[0]] = o
        self.all = []
        for o in self.body.values():
            self.wear(o)
        self.at, self.turn, self.tilt = (0, 0, 0), 0, None
        self.ready, self.fists = READY, (1,)

    def reshape(self):
        """Moves joints, body and clothes to the sturdy proportions; head and held things keep their shape."""
        back = C.to_3x3().inverted()
        warp = lambda v: C.to_3x3() @ sturdy(back @ v)
        for o in self.all:
            if "anchor" in o:
                q = Vector(o["anchor"])
                move = C.to_3x3() @ (sturdy(q) - q)
                for v in o.data.vertices:
                    v.co += move
            else:
                for v in o.data.vertices:
                    v.co = warp(v.co)
            o.data.update()
        bpy.context.view_layer.objects.active = self.arm
        bpy.ops.object.mode_set(mode="EDIT")
        bones = self.arm.data.edit_bones
        for b in bones:
            b.use_connect = False
        for b in bones:
            b.head, b.tail = warp(b.head.copy()), warp(b.tail.copy())
        bpy.ops.object.mode_set(mode="OBJECT")
        a, b = (back @ self.arm.data.bones[n].head_local for n in ("RightUpperArm", "RightHand"))
        self.tilt = math.degrees(math.atan2(b.x - a.x, a.y - b.y))

    def wear(self, o):
        o.parent = self.arm
        o.matrix_parent_inverse = Matrix.Identity(4)
        o.matrix_local = Matrix.Identity(4)
        mod = next((m for m in o.modifiers if m.type == "ARMATURE"), None) or o.modifiers.new("a", "ARMATURE")
        mod.object = self.arm
        self.all.append(o)
        return o

    def color(self, me, name):
        rgb, mi = color_index(name)
        for a in list(me.color_attributes):
            me.color_attributes.remove(a)
        col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        for d in col.data:
            d.color_srgb = rgb
        me.materials.clear()
        for mt in materials():
            me.materials.append(mt)
        for p in me.polygons:
            p.material_index, p.use_smooth = mi, True

    def paint(self, name, *parts):
        for q in parts:
            self.color(self.body[q].data, name)

    def shell(self, part, name, out=0.05, cuts=(), thick=0.045, flare=None):
        """Clothing: a copy of a body part, grown outward and trimmed by planes (point, direction kept)."""
        src = self.body[part]
        o = src.copy()
        o.data = src.data.copy()
        bpy.context.scene.collection.objects.link(o)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        c3 = C.to_3x3()
        for p, d in cuts:
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=c3 @ Vector(p), plane_no=c3 @ Vector(d), clear_inner=True)
        bm.normal_update()
        for v, n in [(v, v.normal.copy()) for v in bm.verts]:
            k = out if flare is None else out + flare(c3.inverted() @ v.co)
            v.co += n * k
        bm.to_mesh(o.data)
        bm.free()
        self.color(o.data, name)
        so = o.modifiers.new("s", "SOLIDIFY")
        so.thickness, so.offset = thick, -1
        return self.wear(o)

    def rigid(self, bone, g, anchor=None):
        """A hard piece that follows one joint; drawn on the resting body. With an anchor it keeps its shape."""
        o = build("piece", g, Matrix.Identity(4))
        if anchor:
            o["anchor"] = anchor
        o.data.set_sharp_from_angle(angle=math.radians(52))  # rounder than the block models
        o.vertex_groups.new(name=bone).add(range(len(o.data.vertices)), 1.0, "REPLACE")
        return self.wear(o)

    def hinge(self, name, parent, at):
        """A joint of its own for a held thing, so the game can turn it without the arm. Before reshape."""
        bpy.context.view_layer.objects.active = self.arm
        bpy.ops.object.mode_set(mode="EDIT")
        b = self.arm.data.edit_bones.new(name)
        b.head, b.tail = C.to_3x3() @ Vector(at), C.to_3x3() @ (Vector(at) + Vector((0, 0.3, 0)))
        b.parent, b.use_connect = self.arm.data.edit_bones[parent], False
        bpy.ops.object.mode_set(mode="OBJECT")
        return name

    def split(self, o, second, weight):
        """Lets part of a hard piece follow a second joint; weight(point) is that joint's share."""
        first = o.vertex_groups[0]
        g = o.vertex_groups.new(name=second)
        for v in o.data.vertices:
            w = max(0.0, min(1.0, weight(C.to_3x3().inverted() @ v.co)))
            first.add([v.index], 1 - w, "REPLACE")
            g.add([v.index], w, "REPLACE")
        return o

    def joints(self, arms, legs):
        """Cloth over elbows and knees, so no doll joints show."""
        for s, side in SIDE.items():
            for a, b, at, r, color in ((side + "UpperArm", side + "LowerArm", (s * 0.885, 3.615, 0.045), 0.142, arms), (side + "UpperLeg", side + "LowerLeg", (s * 0.325, 1.56, -0.03), 0.182, legs)):
                if color:
                    g = Geo(4)
                    with g.at(at, (0, 0, s * TILT if "Arm" in a else 0)):
                        g.lathe((0, 0, 0), [(0, -r * 1.5), (r * 0.6, -r * 1.35), (r * 0.94, -r * 0.8), (r, 0), (r * 0.94, r * 0.8), (r * 0.6, r * 1.35), (0, r * 1.5)], color, 20)
                    self.split(self.rigid(a, g), b, lambda v: 0.5)

    def boots(self, color, sole, cuff=None):
        """A closed boot over the bare foot; its front bends with the toes."""
        for s, side in SIDE.items():
            self.body[side + "Foot"].hide_render = True
            g = Geo(5)
            rows = [(0.05, 0.60), (0.12, 0.61), (0.22, 0.56), (0.32, 0.42), (0.44, 0.24), (0.56, 0.215)]
            n, vs = 20, []
            for y, L in rows:  # rounded outline, long at the sole and narrow at the ankle
                ring = []
                for i in range(n):
                    a = 2 * math.pi * i / n
                    c, d = math.cos(a), math.sin(a)
                    wide = 0.20 if y > 0.3 else 0.215 - 0.03 * max(0, -d)
                    ring.append((s * 0.345 + wide * c, y, 0.03 + (d * 0.215 if d > 0 else d * L * (1 - 0.06 * c * c))))
                vs.append(ring)
            g.rings(vs, color)
            g.rings([[(s * 0.345 + (x - s * 0.345) * 1.05, y0, (z - 0.03) * 1.04 + 0.03) for x, _, z in vs[0]] for y0 in (0.0, 0.075)], sole)
            self.split(self.rigid(side + "Foot", g), side + "ToeBase", lambda v: (-0.24 - v.z) / 0.16)

    def belt(self, color, buckle, y=3.0, h=0.17, r=0.485):
        g = Geo(6)
        with g.at((0, y, -0.075), (0, 0, 0), (1, 1, 0.78)):
            g.lathe((0, 0, 0), [(r, -h / 2), (r + 0.045, -h / 2 + 0.02), (r + 0.045, h / 2 - 0.02), (r, h / 2)], color, 32)
        if buckle:
            g.box((0, y, -0.075 - (r + 0.05) * 0.78), (0.22, h + 0.05, 0.05), buckle, bevel=0.025)
            g.box((0, y, -0.09 - (r + 0.06) * 0.78), (0.11, h - 0.05, 0.04), color, bevel=0.01)
        return self.rigid("LowerTorso", g)

    def head(self, maker):
        """Head, face and hat of one of our characters, on a rounder skull with a real jaw."""
        old, people.HEAD = people.HEAD, ROUND
        m = maker()
        people.HEAD = old
        g, k = m["Head"], SKULL

        def shape(v):
            t = v.y - 4
            jaw = max(0.0, min(1.0, (0.62 - t) / 0.62)) ** 1.4
            return Vector((v.x * k * (1 - 0.24 * jaw), 4.58 + t * k * 1.04, (v.z * (1 - 0.10 * jaw)) * k - 0.02))
        g.v = [shape(v) for v in g.v]
        return self.rigid("Head", g, (0, NECK, 0))

    # -- moving
    def bend(self, bone, m3):
        pb = self.arm.pose.bones[bone]
        rest = pb.bone.matrix_local.to_3x3()
        c3 = C.to_3x3()
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (rest.inverted() @ c3 @ m3 @ c3.inverted() @ rest).to_quaternion()

    def set(self, pose, fists=(), hop=0.0):
        if self.tilt is None:
            self.reshape()
        r = lambda q, k=1.0: mat4((0, 0, 0), tuple(a * k for a in q)).to_3x3()
        get = lambda n: pose.get(n, (0, 0, 0))
        for b, k in (("UpperTorso", 0.4), ("Spine", 0.35), ("Chest", 0.25)):
            self.bend(b, r(get("Torso"), k))
        self.bend("LowerTorso", r(get("Hips")))
        self.bend("Head", r(get("Head")))
        for s, side in SIDE.items():
            q = side[0]
            down = r((0, 0, -s * (self.tilt - 7)))
            self.bend(side + "UpperArm", r(get(q + "Arm")) @ down)
            self.bend(side + "LowerArm", down.inverted() @ r(get(q + "Fore")) @ down)
            self.bend(side + "Hand", down.inverted() @ r(get(q + "Hand")) @ down)
            self.bend(side + "UpperLeg", r(get(q + "Leg")))
            self.bend(side + "LowerLeg", r(get(q + "Shin")))
            self.bend(side + "Foot", r(get(q + "Foot")))
            self.bend(side + "ToeBase", r(get(q + "Toe")))
            self.arm.pose.bones[side + "Hand"].scale = (HAND, HAND, HAND)
            fist = s in fists
            for f, w in (("Index", 0), ("Middle", 1), ("Ring", 2), ("Pinky", 3)):
                a = (78, 84, 58) if fist else (10 + 5 * w, 16 + 4 * w, 12)
                for i in range(3):
                    self.bend(f"{side}Hand{f}{i + 1}", r((0, 0, -s * a[i])))
            for i, a in enumerate(((0, 28, -34), (0, 10, -38), (0, 0, -34)) if fist else ((0, 0, -4), (0, 0, -8), (0, 0, -8))):
                self.bend(f"{side}HandThumb{i + 1}", r((a[0], -s * a[1], s * a[2])))
        world = mat4(self.at, (0, self.turn, 0), self.scale)
        self.arm.matrix_world = C @ world @ C.inverted()
        bpy.context.view_layer.update()
        low = 9
        for side in SIDE.values():
            for b, z in (("Foot", 0.2), ("Foot", -0.25), ("ToeBase", -0.52)):
                pb = self.arm.pose.bones[side + b]
                low = min(low, (pb.matrix @ pb.bone.matrix_local.inverted() @ (C @ Vector((0.3, 0, z)))).z)
        self.arm.matrix_world = C @ world @ Matrix.Translation((0, hop - low, 0)) @ C.inverted()
        bpy.context.view_layer.update()

    def corners(self):
        dg = bpy.context.evaluated_depsgraph_get()
        return [o.matrix_world @ v.co for o in self.all for v in o.evaluated_get(dg).data.vertices]


# -- cutting planes along the limbs -----------------------------------------------------------

UP, DOWN = (0, 1, 0), (0, -1, 0)
above = lambda y: ((0, y, 0), UP)
below = lambda y: ((0, y, 0), DOWN)


def along(s, y0, y1):
    """Keeps the arm between two heights measured along the arm: 0 is the shoulder, 1 the wrist."""
    a, b = Vector((s * 0.47, 4.26, 0.05)), Vector((s * 1.30, 2.97, 0.04))
    d = (b - a).normalized()
    return ((a.lerp(b, y0), tuple(d)), (a.lerp(b, y1), tuple(-d)))


def shoulder(g, s, t=0.0, out=0.0):
    """A frame on the arm at t (0 shoulder, 1 wrist), local -Y running down the arm."""
    a, b = Vector((s * 0.47, 4.26, 0.05)), Vector((s * 1.30, 2.97, 0.04))
    n = Vector((s * math.cos(math.radians(TILT)), math.sin(math.radians(TILT)), 0))
    return g.at(tuple(a.lerp(b, t) + n * out), (0, 0, s * TILT))


def grip(g, s=1, k=0.56):
    """In the fist, the blade pointing forward from a hanging arm and up from a raised one."""
    return g.at((s * 1.325, 2.70, -0.01), (-90, 0, 0), k)


STRAP = (-1.134, 3.228, 0.04)  # where a player's shield sits on the left forearm


def on_strap(g, k):
    """The frame of that shield, facing out and forward. Wear.luau turns it in front of the body for a block
    and knows this angle, so every class with a shield is drawn in it, on the joint LeftShield."""
    return g.at(tuple(Vector(STRAP) + 0.24 * Vector((-math.cos(math.radians(TILT)), math.sin(math.radians(TILT)), 0))), (0, 0, -TILT)), g.at((0, 0.05, -0.06), (0, 52, 0), k)


def plate(g, s, color, trim, w=0.36, tiers=2):
    """Round shoulder armour in layers."""
    with shoulder(g, s, 0.02, 0.05):
        for i in range(tiers - 1, -1, -1):
            d, q = -0.17 * i, w * (1 - 0.06 * i)
            g.lathe((0, d, 0), [(q * 1.0, -0.14), (q * 1.03, 0.0), (q * 0.93, 0.14), (q * 0.66, 0.26), (q * 0.3, 0.32), (0, 0.335)], color, 20)
            g.lathe((0, d, 0), [(q * 1.0, -0.19), (q * 1.07, -0.17), (q * 1.07, -0.11), (q * 1.0, -0.09)], trim, 20)


def cloak(a, color, trim, L=2.2, ragged=False):
    g = Geo(4)
    n, rows = 12, 9
    v, f = [], []
    for r in range(rows + 1):
        t = r / rows
        w = 0.40 + 0.30 * t
        for i in range(n + 1):
            u = 2 * i / n - 1
            y = 4.34 - L * t - (0.18 * (i % 2) if ragged and r == rows else 0)
            v.append((u * w, y, 0.27 + 0.32 * t - 0.16 * u * u + 0.035 * math.cos(u * 9) * t))
    m = len(v)
    v += [(x, y, z + 0.05) for x, y, z in v]
    row = n + 1
    for r in range(rows):
        for i in range(n):
            q = r * row + i
            f += [(q, q + 1, q + row + 1, q + row), (m + q, m + q + row, m + q + row + 1, m + q + 1)]
    for r in range(rows):
        for i in (0, n):
            q = r * row + i
            f.append((q, q + row, m + q + row, m + q))
    for i in range(n):
        for r in (0, rows):
            q = r * row + i
            f.append((q, q + 1, m + q + 1, m + q))
    g.mesh(v, f, color)
    o = a.rigid("Chest", g)
    # the hem hangs from the hips and swings less than the shoulders
    hips = o.vertex_groups.new(name="LowerTorso")
    chest = o.vertex_groups["Chest"]
    for vert in o.data.vertices:
        t = max(0.0, min(1.0, (4.3 - vert.co.z) / 1.5))
        chest.add([vert.index], 1 - t, "REPLACE")
        hips.add([vert.index], t, "REPLACE")
    return o


ARMS = [s + p for s in ("Right", "Left") for p in ("UpperArm", "LowerArm")]
HANDS = ["RightHand", "LeftHand"]
LEGS = [s + p for s in ("Right", "Left") for p in ("UpperLeg", "LowerLeg")]
FEET = ["RightFoot", "LeftFoot"]


def armour(a, plates, trim, under, glove, boot):
    """What both knights share: fitted plate over dark cloth."""
    a.paint(under, "UpperTorso", "LowerTorso", *ARMS, *LEGS)
    a.paint(glove, *HANDS)
    a.paint(boot, *FEET)
    a.shell("UpperTorso", plates, 0.07, [above(3.42), below(4.36)], 0.06)
    a.shell("UpperTorso", trim, 0.095, [above(3.40), below(3.47)], 0.05)
    a.shell("UpperTorso", trim, 0.075, [above(4.36), below(4.47)], 0.05)
    a.belt("leather_d" if trim == "gold" else "ink", "gold" if trim == "gold" else "steel_d")
    a.joints(under, under)
    a.boots(boot, "gold_d" if trim == "gold" else "ink")
    for s, side in SIDE.items():
        a.shell(side + "LowerArm", plates, 0.055, along(s, 0.58, 0.93))
        a.shell(side + "LowerArm", trim, 0.075, along(s, 0.90, 0.95))
        a.shell(side + "LowerArm", trim, 0.08, along(s, 0.56, 0.61))
        a.shell(side + "UpperLeg", plates, 0.05, [above(1.86), below(2.5), ((0, 0, -0.02), (0, 0, -1))])
        a.shell(side + "LowerLeg", plates, 0.055, [above(0.42), below(1.42)])
        a.shell(side + "LowerLeg", trim, 0.075, [above(1.37), below(1.45)])
        g = Geo(6)
        g.prism((s * 0.32, 1.58, -0.29), mirror([(0, 0.2), (0.15, 0.09), (0.12, -0.1), (0, -0.2)]), 0.12, trim, bevel=0.04)
        a.rigid(side + "LowerLeg", g)


def knight(bare=False):
    """bare: without sword and shield, for the worker (light.py puts a pick in the hand)."""
    a = Avatar("Knight")
    armour(a, "steel_l", "gold", "navy", "leather", "steel")
    a.head(classes.knight)
    g = Geo(2)
    g.prism((0, 3.98, -0.44), mirror([(0, 0.27), (0.23, 0.27), (0.23, -0.04), (0.13, -0.2), (0, -0.3)]), 0.09, "blue", (4, 0, 0), 0.025)
    g.prism((0, 4.02, -0.5), mirror([(0, 0.18), (0.045, 0.055), (0.15, 0.03), (0.055, -0.03), (0, -0.2)]), 0.06, "gold", (4, 0, 0), 0.012)
    a.rigid("Chest", g)
    g = Geo(3)
    g.prism((0, 2.5, -0.47), mirror([(0, 0.42), (0.19, 0.42), (0.21, -0.26), (0, -0.44)]), 0.05, "blue", (-3, 0, 0), 0.015)
    g.prism((0, 2.14, -0.49), mirror([(0, 0.02), (0.21, 0.18), (0.21, 0.1), (0, -0.07)]), 0.06, "gold", (-3, 0, 0), 0.01)
    a.rigid("LowerTorso", g)
    for s, side in SIDE.items():
        g = Geo(5)
        plate(g, s, "steel_l", "gold")
        a.rigid(side + "UpperArm", g)
        g = Geo(5)
        g.prism((s * 0.5, 2.68, -0.2), [(-0.17, 0.2), (0.17, 0.2), (0.2, -0.18), (0, -0.28), (-0.17, -0.18)], 0.07, "steel", (4, s * -38, 0), 0.025)
        a.rigid(side + "UpperLeg", g)
    cloak(a, "red", "gold")
    if not bare:
        g = Geo(7)
        with grip(g, 1):
            sword(g)
        a.rigid("RightHand", g, (1.325, 2.70, -0.01))
    if bare:
        return a
    g = Geo(8)
    arm_, face = on_strap(g, 1.08)
    with arm_:
        with face:
            g.prism((0, 0, 0), heater(0.98, 1.2), 0.18, "gold", bevel=0.05)
            g.prism((0, 0, -0.09), grow(heater(0.98, 1.2), 0.86), 0.12, "blue", bevel=0.03)
            g.box((0, 0.02, -0.17), (0.2, 2.02, 0.08), "white", bevel=0.02)
            g.box((0, 0.42, -0.17), (1.62, 0.2, 0.08), "white", bevel=0.02)
            g.cyl((0, 0.42, -0.22), 0.27, 0.16, "gold", (90, 0, 0), 16)
    a.rigid(a.hinge("LeftShield", "LeftLowerArm", STRAP), g, STRAP)
    return a


def raider():
    a = Avatar("Raider")
    a.paint("white", "UpperTorso", "RightUpperArm", "LeftUpperArm")
    a.paint("skin_tan", "RightLowerArm", "LeftLowerArm", *HANDS)
    a.paint("brown_d", "LowerTorso", *LEGS)
    a.paint("leather_d", *FEET)
    for i in range(6):  # striped shirt
        a.shell("UpperTorso", "red", 0.022, [above(3.2 + i * 0.2), below(3.3 + i * 0.2)], 0.02)
    for s, side in SIDE.items():
        for i in range(3):
            a.shell(side + "UpperArm", "red", 0.028, along(s, 0.08 + 0.11 * i, 0.135 + 0.11 * i), 0.02)
        g = Geo(4)
        with shoulder(g, s, 0.415):  # rolled-up sleeve
            g.lathe((0, 0, 0), [(0.1, -0.07), (0.17, -0.065), (0.195, 0), (0.18, 0.06), (0.1, 0.07)], "white", 20)
        a.rigid(side + "UpperArm", g)
        a.shell(side + "LowerArm", "leather", 0.045, along(s, 0.70, 0.95))
        a.shell(side + "LowerArm", "leather_d", 0.06, along(s, 0.79, 0.84))
        a.shell("UpperTorso", "leather", 0.065, [((s * 0.15, 3.9, 0), (s, 0.22, 0)), below(4.4), above(3.12)], 0.05)
        a.shell(side + "LowerLeg", "leather", 0.06, [below(1.18)], 0.05, lambda v: 0.05 * max(0, v.y - 0.8))
        a.shell(side + "LowerLeg", "leather_d", 0.11, [above(1.06), below(1.2)], 0.05)
    a.boots("leather", "ink")
    a.joints("skin_tan", "brown_d")
    a.belt("red", None, 3.0, 0.24, 0.49)
    a.shell("UpperTorso", "skin_tan", 0.012, [above(4.44)], 0.01)
    a.head(enemies.raider_sword)
    g = Geo(2)
    for x, L in ((0.62, 0.75), (0.69, 0.55)):
        g.prism((x, 2.95, -0.16), [(-0.07, 0.05), (0.07, 0.05), (0.12, -L), (0, -L + 0.1), (-0.1, -L)], 0.05, "red", (0, -70, 0), 0.01)
    g.rock((0.55, 2.98, -0.2), (0.2, 0.18, 0.16), "red_d", 2)
    a.rigid("LowerTorso", g)
    g = Geo(3)
    plate(g, -1, "steel", "brass", 0.37, 1)
    with shoulder(g, -1, 0, 0):
        g.crystal((0, 0.3, 0), (0, 0.72, 0), 0.1, "bone", 8, 0.2)
    a.rigid("LeftUpperArm", g)
    g = Geo(7)
    with grip(g, 1):
        cutlass(g)
    a.rigid("RightHand", g, (1.325, 2.70, -0.01))
    return a


def dark_trim(a, w=0.39, tiers=3, spikes=(0,), cape="purple_d"):
    """Emblem, shoulder and thigh plates and torn cloak of every Dark Knight."""
    g = Geo(2)
    g.prism((0, 3.96, -0.45), mirror([(0, 0.34), (0.3, 0.26), (0.2, -0.1), (0, -0.4)]), 0.08, "ink", (4, 0, 0), 0.025)
    g.prism((0, 4.0, -0.51), mirror([(0, 0.2), (0.075, 0), (0, -0.22)]), 0.05, "!crimson", (4, 0, 0), 0.0)
    a.rigid("Chest", g)
    for s, side in SIDE.items():
        g = Geo(5)
        plate(g, s, "night_l", "purple", w, tiers)
        with shoulder(g, s, 0, 0):
            for z in spikes:
                g.crystal((0, 0.3, 0.02 + z), (s * 0.06, 0.86 - abs(z), 0.02 + z * 1.4), 0.1, "steel_d", 8, 0.2)
        a.rigid(side + "UpperArm", g)
        g = Geo(5)
        g.prism((s * 0.47, 2.62, -0.22), [(-0.18, 0.24), (0.18, 0.24), (0.2, -0.2), (0, -0.36), (-0.18, -0.2)], 0.07, "night_l", (4, s * -36, 0), 0.025)
        a.rigid(side + "UpperLeg", g)
    cloak(a, cape, "purple", 2.0, True)


def dark_knight():
    a = Avatar("Dark Knight", 1.06)
    armour(a, "night_l", "purple", "night", "ink", "steel_d")
    a.head(enemies.dark_sword)
    dark_trim(a)
    m = enemies.dark_sword()  # borrow the sword as it is
    m.rig()
    src, g = m["RFore"], Geo(9)
    fist = Vector((1.5, 2.16, -0.08))
    turn = mat4((1.325, 2.70, -0.01), (-90 + 55, 0, 0), 0.5)
    for (v0, f0, held), (v1, f1, _) in zip(src.shapes, src.shapes[1:] + [(len(src.v), len(src.f), 0)]):
        if held:
            base = len(g.v)
            g.v += [turn @ (v - fist) for v in src.v[v0:v1]]
            g.f += [[base + i - v0 for i in f] for f in src.f[f0:f1]]
            g.c += src.c[f0:f1]
            g.m += src.m[f0:f1]
    a.rigid("RightHand", g, (1.325, 2.70, -0.01))
    return a


# -- the approved outfits, refitted from the block bodies ----------------------------------------

def gear(maker):
    """One of the block characters, remembering which shapes are the bare body and which are gear."""
    mod = sys.modules[maker.__module__]
    old = mod.body

    def body(m, *a, **k):
        old(m, *a, **k)
        m.bare = {p: len(g.shapes) for p, g in m.parts.items()}
    mod.body = body
    m = maker()
    mod.body = old
    m.bare = getattr(m, "bare", {})
    return m


def shapes(m, piece, held=False):
    """Every gear shape of a piece as (points, faces, colours, materials)."""
    g = m[piece]
    ends = g.shapes[1:] + [(len(g.v), len(g.f), 0)]
    for i, ((v0, f0, h), (v1, f1, _)) in enumerate(zip(g.shapes, ends)):
        if i >= m.bare.get(piece, 0) and bool(h) == held and v1 > v0:
            yield g.v[v0:v1], [[k - v0 for k in f] for f in g.f[f0:f1]], g.c[f0:f1], g.m[f0:f1]


def collect(parts, fn):
    g = Geo(3)
    for v, f, c, mt in parts:
        n = len(g.v)
        g.v += [fn(Vector(q)) for q in v]
        g.f += [[k + n for k in q] for q in f]
        g.c += c
        g.m += mt
    return g


def suit(a, m, keep=lambda v: True, wide=0.5, deep=0.8, stiff=False):
    """The torso gear: hangs on the chest, bends at the waist, and a skirt follows the legs."""
    def fit(p):
        y = 2.85 + (p.y - 2) * (0.785 if p.y > 2 else 1.4)
        return Vector((p.x * wide, y, -0.065 + p.z * deep))
    o = a.rigid("Chest", collect([q for q in shapes(m, "Torso") if keep(q[0])], fit))
    if stiff:
        return o
    hips = a.split(o, "LowerTorso", lambda v: (3.75 - v.y) / 0.7)
    for s, side in SIDE.items():
        leg = o.vertex_groups.new(name=side + "UpperLeg")
        for v in o.data.vertices:
            q = C.to_3x3().inverted() @ v.co
            w = 0.6 * max(0.0, min(1.0, (2.7 - q.y) / 1.2)) * max(0.0, min(1.0, 0.5 + s * q.x * 1.6))
            if w > 0:
                leg.add([v.index], w, "REPLACE")
    return o


def sleeves(a, m, keep=lambda v: True, k=0.46):
    """The arm gear, laid along the slanting arm and bending at the elbow."""
    for s, side in SIDE.items():
        frame = arm_frame(s)
        g = collect([q for q in shapes(m, side[0] + "Arm") if keep(q[0])], lambda p: frame @ Vector(((p.x - s * 1.5) * k, p.y - 3.72, p.z * k)))
        if g.f:
            back = frame.inverted()
            a.split(a.rigid(side + "UpperArm", g), side + "LowerArm", lambda v: (-0.70 - (back @ v).y) / 0.13)


def arm_frame(s):
    return mat4((s * 0.47, 4.26, 0.05), (0, 0, s * TILT))


def carry(a, g, s, bone, anchor, offset=(0, 0, 0), turn=(0, 0, 0), k=0.6):
    """Hangs a thing on hand or forearm so that it stands upright in the character's ready pose."""
    r = lambda q: mat4((0, 0, 0), q).to_3x3()
    side = SIDE[s][0]
    down = r((0, 0, -s * (math.degrees(math.atan2(0.83 * WIDE, 1.29 * BODY_Y)) - 7)))
    now = r(a.ready.get("Torso", (0, 0, 0))) @ r(a.ready.get(side + "Arm", (0, 0, 0))) @ r(a.ready.get(side + "Fore", (0, 0, 0))) @ down
    inv, spin, at = now.inverted(), r(turn), Vector(anchor)
    g.v = [at + inv @ (Vector(offset) + spin @ (Vector(v) * k)) for v in g.v]
    return a.rigid(bone, g, tuple(anchor))


FIST = lambda s: (s * 1.325, 2.70, -0.01)


def weapon(a, m, k=0.56, tip=0):
    """The approved weapon, out of the block hand and into the fist."""
    out = mat4((1.5, 2.16, -0.08), (-55, 0, 0)).inverted()
    into = mat4(FIST(1), (-90 + tip, 0, 0), k)
    a.rigid("RightHand", collect(shapes(m, "RArm", True), lambda p: into @ (out @ p)), FIST(1))


def high_boots(a, color, cuff, top, sole="ink", flare=0.05):
    for side in SIDE.values():
        a.shell(side + "LowerLeg", color, 0.06, [below(top)], 0.05, lambda v: flare * max(0, v.y - 0.7))
        a.shell(side + "LowerLeg", cuff, 0.115, [above(top - 0.13), below(top + 0.02)], 0.05)
    a.boots(color, sole)


def steel_guard():
    a, m = Avatar("Steel Guard", 1.04), gear(classes.steel_guard)
    a.ready = dict(READY, LArm=(16, 0, -6), LFore=(58, 0, 0))
    a.fists = (1, -1)
    a.paint("iron", "UpperTorso", "LowerTorso", *ARMS, *LEGS)
    a.paint("ink", *HANDS)
    a.joints("iron", "iron")
    a.head(classes.steel_guard)
    suit(a, m, wide=0.49, deep=0.66)
    shield = lambda v: sum(q.z for q in map(Vector, v)) / len(v) < -0.75
    sleeves(a, m, lambda v: not shield(v), 0.44)
    for s, side in SIDE.items():
        a.shell(side + "UpperLeg", "steel", 0.05, [above(1.86), below(2.5)])
        a.shell(side + "LowerLeg", "steel", 0.07, [above(0.42), below(1.42)])
        g = Geo(6)
        g.box((s * 0.32, 1.5, -0.27), (0.3, 0.3, 0.12), "yellow", bevel=0.04)
        a.rigid(side + "LowerLeg", g)
    a.boots("steel_d", "ink")
    weapon(a, m, 0.6)
    arm_, face = (f.m for f in on_strap(Geo(1), 0.84))
    place = arm_ @ face
    g = collect([q for q in shapes(m, "LArm") if shield(q[0])], lambda p: place @ (p - Vector((-1.35, 2.55, -0.95))))
    a.rigid(a.hinge("LeftShield", "LeftLowerArm", STRAP), g, STRAP)
    return a


def forest_hood():
    a, m = Avatar("Forest Hood"), gear(classes.forest_hood)
    a.ready = dict(READY, LArm=(38, 0, -16), LFore=(34, 0, 0), RArm=(-4, 0, 12), RFore=(40, 0, 0))
    a.fists = (1, -1)
    a.paint("green_d", "UpperTorso", "LowerTorso")
    a.paint("green_l", *ARMS)
    a.paint("brown_d", *LEGS)
    a.paint("skin", *HANDS)
    a.joints("green_l", "brown_d")
    a.head(classes.forest_hood)
    suit(a, m, wide=0.5, deep=0.78)
    for s, side in SIDE.items():
        a.shell(side + "LowerArm", "leather", 0.05, along(s, 0.62, 0.95))
        a.shell(side + "LowerArm", "leather_d", 0.065, along(s, 0.74, 0.80))
    high_boots(a, "leather", "green_l", 1.25)
    g = Geo(4)
    people.bow(g, "wood", "gold")
    carry(a, g, -1, "LeftHand", FIST(-1), (0, 0, 0), (0, -58, 0), 0.60)
    g = Geo(4)
    people.arrow(g, (0, -1.0, 0), (0, 1.5, 0))
    carry(a, g, 1, "RightHand", FIST(1), (0, 0, 0), (-62, 24, 0), 0.52)
    return a


def mountain_man():
    a, m = Avatar("Mountain Man", 1.36), gear(classes.mountain_man)
    a.ready = dict(READY, RArm=(-4, 0, 20), RFore=(34, 0, 0), LArm=(10, 0, -20), LFore=(30, 0, 0))
    a.fists = (1, -1)
    a.paint("skin", "UpperTorso", *ARMS, *HANDS)
    a.paint("brown", "LowerTorso", *LEGS)
    a.joints("skin", "brown")
    a.head(classes.mountain_man)
    suit(a, m, wide=0.52, deep=0.78)
    for s, side in SIDE.items():  # the peaks sit on the shoulders and stay level when the arms swing
        parts = [q for q in shapes(m, side[0] + "Arm") if max(v[1] for v in q[0]) > 3.3]
        a.rigid(side + "Clavicle", collect(parts, lambda p, s=s: Vector((s * 0.60 + (p.x - s * 1.62) * 0.56, 4.30 + (p.y - 3.86) * 0.66, 0.04 + p.z * 0.56))))
    for s, side in SIDE.items():
        a.shell(side + "LowerArm", "leather", 0.05, along(s, 0.56, 0.95))
        for t in (0.62, 0.75, 0.88):
            a.shell(side + "LowerArm", "cream", 0.07, along(s, t, t + 0.055))
    high_boots(a, "leather", "cream", 1.15)
    return a


def crystal_sage(bare=False):
    """bare: without the staff; it changes with the player's "Better sword" (Config.Staffs)."""
    a, m = Avatar("Crystal Sage"), gear(classes.crystal_sage)
    a.ready = dict(READY, LArm=(6, 0, -16), LFore=(44, 0, 0), RLeg=(-1, 0, 2), RShin=(0, 0, 0), RFoot=(1, 0, 0), LLeg=(3, 0, -2), LShin=(-4, 0, 0), LFoot=(1, 0, 0))
    a.fists = (1,)
    a.paint("purple", "UpperTorso", *ARMS)
    a.paint("purple_d", "LowerTorso", *LEGS)
    a.paint("skin", *HANDS)
    a.joints("purple", "purple_d")
    a.head(classes.crystal_sage)
    suit(a, m, wide=0.5, deep=0.74)
    sleeves(a, m, lambda v: min(q[1] for q in v) > 1.9, 0.44)
    a.boots("purple_d", "gold_d")
    if not bare:
        weapon(a, m, 0.66, 24)
    return a


size = lambda v, k: max(q[k] for q in v) - min(q[k] for q in v)
middle = lambda v, k: sum(q[k] for q in v) / len(v)


def leggings(a, m, keep=lambda v: True, k=0.44):
    """The leg gear, bending at knee and ankle."""
    for s, side in SIDE.items():
        g = collect([q for q in shapes(m, side[0] + "Leg") if keep(q[0])], lambda p: Vector((s * 0.33 + (p.x - s * 0.5) * k, 0.02 + p.y * 1.34, -0.05 + p.z * (k + 0.03))))
        if g.f:
            o = a.split(a.rigid(side + "LowerLeg", g), side + "UpperLeg", lambda v: (v.y - 1.5) / 0.15)
            shin, foot = o.vertex_groups[0], o.vertex_groups.new(name=side + "Foot")
            for v in o.data.vertices:
                if v.co.z < 0.42:
                    shin.remove([v.index])
                    foot.add([v.index], 1.0, "REPLACE")


def puff(a, k=0.05):
    """Fuller limbs and body for characters without thick clothes."""
    for part, o in a.body.items():
        if part[-4:] not in ("Hand", "Foot"):
            for v, n in [(v, v.normal.copy()) for v in o.data.vertices]:
                v.co += n * k * (0.6 if "Torso" in part else 1)


def band(a, limb, color, t0, t1, out=0.05):
    """A ring round both arms (t from shoulder 0 to wrist 1) or both legs (heights)."""
    for s, side in SIDE.items():
        a.shell(side + limb, color, out, along(s, t0, t1) if "Arm" in limb else [above(t0), below(t1)], 0.05)


def dress(a, skin, shirt, pants, sleeve, hands=None):
    a.paint(shirt, "UpperTorso")
    a.paint(pants, "LowerTorso", *LEGS)
    a.paint(sleeve, *ARMS)
    a.paint(hands or skin, *HANDS)
    a.paint(skin, *FEET)
    a.joints(sleeve, pants)


BOWMAN = dict(LArm=(38, 0, -16), LFore=(34, 0, 0), RArm=(-4, 0, 12), RFore=(40, 0, 0))


def bow_and_arrow(a, *look, head="steel_l", fletch="red", **more):
    a.fists = (1, -1)
    g = Geo(4)
    people.bow(g, *look, **more)
    carry(a, g, -1, "LeftHand", FIST(-1), (0, 0, 0), (0, -58, 0), 0.60)
    g = Geo(4)
    people.arrow(g, (0, -1.0, 0), (0, 1.5, 0), head=head, fletch=fletch)
    carry(a, g, 1, "RightHand", FIST(1), (0, 0, 0), (-62, 24, 0), 0.52)


def raider_archer():
    a, m = Avatar("Raider Archer"), gear(enemies.raider_archer)
    a.ready = dict(READY, **BOWMAN)
    dress(a, "skin_brown", "leather_d", "brown", "tan")
    a.head(enemies.raider_archer)
    suit(a, m, wide=0.5, deep=0.78)
    for s, side in SIDE.items():
        a.shell(side + "LowerArm", "leather", 0.05, along(s, 0.60, 0.95))
        a.shell(side + "LowerArm", "red", 0.065, along(s, 0.60, 0.66))
        a.shell(side + "LowerArm", "red", 0.065, along(s, 0.89, 0.95))
    high_boots(a, "leather", "tan", 1.2)
    bow_and_arrow(a, "wood_d", "red", grip="tan", fletch="orange_l")
    return a


def raider_tank():
    a, m = Avatar("Raider Tank", 1.18), gear(enemies.raider_tank)
    a.ready = dict(READY, RArm=(2, 0, 34), RFore=(50, 0, 0), LArm=(14, 0, -24), LFore=(56, 0, 0))
    a.fists = (1, -1)
    dress(a, "skin_tan", "red_d", "brown_d", "red")
    a.head(enemies.raider_tank)
    suit(a, m, wide=0.6, deep=0.55, stiff=True)
    wheel = lambda v: middle(v, 2) < -0.8
    sleeves(a, m, lambda v: not wheel(v) and max(q[1] for q in v) > 3.1, 0.48)
    band(a, "LowerArm", "iron", 0.55, 0.95)
    band(a, "LowerArm", "brass", 0.55, 0.62, 0.07)
    band(a, "LowerArm", "brass", 0.89, 0.95, 0.07)
    high_boots(a, "leather_d", "iron", 1.1)
    weapon(a, m, 0.6)
    g = collect([q for q in shapes(m, "LArm") if wheel(q[0])], lambda p: p - Vector((-1.75, 2.5, -1.0)))
    carry(a, g, -1, "LeftLowerArm", (-1.05, 3.36, 0.04), (-0.1, 0.0, -0.95), (0, 16, 0), 0.66)
    return a


def dark_archer():
    a, m = Avatar("Dark Archer"), gear(enemies.dark_archer)
    a.ready = dict(READY, **BOWMAN)
    armour(a, "night_l", "purple", "night", "ink", "steel_d")
    a.head(enemies.dark_archer)
    dark_trim(a, 0.33, 2, (), "purple")
    suit(a, m, lambda v: min(q[2] for q in v) > 0.35 and size(v, 0) < 1.1, 0.5, 0.78)
    bow_and_arrow(a, "night_l", "steel_d", "!crimson", 1.9, grip="purple_d", fletch="purple_l", head="!crimson")
    return a


def dark_tank():
    a, m = Avatar("Dark Tank", 1.27), gear(enemies.dark_tank)
    a.ready = dict(READY, RArm=(0, 0, 36), RFore=(44, 0, 0), LArm=(14, 0, -10), LFore=(58, 0, 0))
    a.fists = (1, -1)
    armour(a, "night_l", "purple", "night", "ink", "steel_d")
    a.head(enemies.dark_tank)
    dark_trim(a, 0.46, 3, (-0.2, 0, 0.2))
    weapon(a, m, 0.6)
    g = collect([q for q in shapes(m, "LArm") if middle(q[0], 2) < -0.85], lambda p: p - Vector((-1.75, 2.5, -1.1)))
    carry(a, g, -1, "LeftLowerArm", (-1.05, 3.36, 0.04), (0.0, -0.05, -1.0), (0, 12, 0), 0.6)
    return a


def toga(a, color, trim, top=3.2, hem=1.42, n=72, folds=18):
    """One soft cloth: folds fan out from the left shoulder, and a round skirt hangs close to hips and legs."""
    back = C.to_3x3().inverted()
    pts = [back @ v.co for q in ("UpperTorso", "LowerTorso", "RightUpperLeg", "LeftUpperLeg") for v in a.body[q].data.vertices]
    rows, wide, front, rear = [], 0, 0, 0
    steps = 9
    for i in range(steps + 1):
        y = top + (hem - top) * i / steps
        near = [p for p in pts if abs(p.y - y) < 0.16] if i else [back @ v.co for v in a.body["UpperTorso"].data.vertices if abs((back @ v.co).y - y) < 0.06]  # the waist is tight
        wide, front, rear = (max(was, now) for was, now in ((wide, max(abs(p.x) for p in near)), (front, max(-p.z for p in near)), (rear, max(p.z for p in near))))
        t = i / steps
        ring = []
        for k in range(n):
            u = 2 * math.pi * k / n
            f = (0.012 + 0.034 * t) * math.cos(folds * u + 0.5 * math.sin(3 * u))
            r = 0.065 + 0.05 * min(1.0, t * 5) + 0.1 * t + f
            c, q = math.cos(u), math.sin(u)
            ring.append((c * (wide + r), y, q * ((rear if q > 0 else front) + r)))
        rows.append(ring)
    inner = [[(x * 0.93, y, z * 0.93) for x, y, z in r] for r in reversed(rows)]
    g = Geo(3)
    g.rings(rows + inner, color, cap=False)
    waist = [[(x * k, y, z * k) for x, _, z in rows[0]] for k, y in ((0.97, top + 0.06), (1.04, top + 0.05), (1.05, top - 0.06), (0.97, top - 0.08))]
    g.rings(waist, trim, cap=False)
    o = a.rigid("LowerTorso", g)
    o.name = "skirt_Geo"  # cloth, so light.py may simplify it
    for s, side in SIDE.items():
        leg = o.vertex_groups.new(name=side + "UpperLeg")
        for v in o.data.vertices:
            q = back @ v.co
            w = max(0.0, min(1.0, (2.95 - q.y) / 0.7)) * max(0.0, min(1.0, 0.5 + s * q.x * 1.3))
            if w > 0:
                leg.add([v.index], min(1.0, w), "REPLACE")
    # the chest: rings wrapped around the body and smoothed, cut from the left shoulder to the right armpit
    body, pin = a.body["UpperTorso"], Vector((-0.42, 4.42, 0))
    tree = BVHTree.FromPolygons([back @ v.co for v in body.data.vertices], [tuple(p.vertices) for p in body.data.polygons])
    ys, reach = [3.12 + 0.115 * i for i in range(13)], []
    for y in ys:
        row = []
        for k in range(n):
            d = Vector((math.cos(2 * math.pi * k / n), 0, math.sin(2 * math.pi * k / n)))
            hit = tree.ray_cast(Vector((0, y, -0.07)) + d * 3, -d)[0]
            row.append((hit - Vector((0, y, -0.07))).length if hit else 0.3)
        reach.append(row)
    flat = reach
    for _ in range(12):
        flat = [[(flat[max(i - 1, 0)][k] + flat[min(i + 1, 12)][k] + flat[i][k - 1] + flat[i][(k + 1) % n]) / 4 for k in range(n)] for i in range(13)]
    rows = []
    for i, y in enumerate(ys):
        ring = []
        for k in range(n):
            u = 2 * math.pi * k / n
            r = max(flat[i][k], reach[i][k] - 0.03) + 0.06
            x = r * math.cos(u)
            low = min(1.0, (y - 3.1) / 0.5)
            r += 0.017 * low * math.cos(math.atan2(x - pin.x, pin.y + 0.1 - y) * 21) * min(1.0, math.hypot(x - pin.x, pin.y - y) / 0.4)
            ring.append((r * math.cos(u), y, -0.07 + r * math.sin(u)))
        rows.append(ring)
    for k, up in ((0.82, 0.06), (0.55, 0.08)):
        rows.append([(x * k, ys[-1] + up, -0.07 + (z + 0.07) * k) for x, _, z in rows[12]])
    g = Geo(3)
    g.rings(rows, color, cap=False)
    o = build("cloth_Geo", g, Matrix.Identity(4))
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    c3 = C.to_3x3()
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=c3 @ Vector((0.0, 4.5, 0)), plane_no=c3 @ Vector((-1.0, -0.72, 0)), clear_inner=True)
    bm.to_mesh(o.data)
    bm.free()
    o.data.set_sharp_from_angle(angle=math.radians(60))
    near = KDTree(len(body.data.vertices))
    for v in body.data.vertices:
        near.insert(v.co, v.index)
    near.balance()
    for q in body.vertex_groups:
        o.vertex_groups.new(name=q.name)
    for v in o.data.vertices:  # moves with the skin under it
        for q in body.data.vertices[near.find(v.co)[1]].groups:
            o.vertex_groups[body.vertex_groups[q.group].name].add([v.index], q.weight, "REPLACE")
    so = o.modifiers.new("s", "SOLIDIFY")
    so.thickness, so.offset = 0.045, -1
    a.wear(o)
    top = min((p for p in rows[10] if abs(p[0] + 0.3) < 0.06), key=lambda p: p[2])
    g = Geo(3)
    g.stud((top[0], top[1], top[2] - 0.01), 0.11, trim, h=0.07)
    a.rigid("Chest", g)


def statue():
    a, m = Avatar("Statue"), gear(clones.statue)
    puff(a, 0.05)
    a.ready = dict(READY, RArm=(150, 0, 10), RFore=(14, 0, 0), LArm=(-4, 0, -30), LFore=(24, 0, 0))
    a.fists = ()
    dress(a, "gold", "gold", "gold", "gold")
    a.head(clones.statue)
    toga(a, "cream", "gold_d")
    band(a, "LowerArm", "gold_d", 0.74, 0.88)
    for y in (0.5, 0.75, 1.0, 1.25):
        band(a, "LowerLeg", "gold_d", y, y + 0.08, 0.03)
    a.shell("RightFoot", "gold_d", 0.03, [below(0.09)], 0.05)
    a.shell("LeftFoot", "gold_d", 0.03, [below(0.09)], 0.05)
    return a


def cracked_rock():
    a, m = Avatar("Cracked Rock"), gear(clones.cracked_rock)
    puff(a, 0.05)
    a.fists = (1, -1)
    dress(a, "basalt", "!lava", "!lava", "!lava")
    a.head(clones.cracked_rock)
    suit(a, m, lambda v: size(v, 1) < 1.8, 0.49, 0.84)
    sleeves(a, m, lambda v: size(v, 1) < 1.5, 0.44)
    leggings(a, m, lambda v: size(v, 1) < 1.5 and max(q[1] for q in v) > 0.7, 0.60)
    a.boots("basalt_l", "basalt_d")
    return a


def starlight():
    a, m = Avatar("Starlight"), gear(clones.starlight)
    puff(a, 0.055)
    a.ready = dict(READY, RArm=(18, 0, 26), RFore=(30, 0, 0), LArm=(10, 0, -28), LFore=(26, 0, 0))
    a.fists = ()
    dress(a, "purple", "navy", "navy", "purple_d", "purple")
    a.head(clones.starlight)
    orbit = lambda v: max(math.hypot(q[0], q[2]) for q in v) > 1.7
    suit(a, m, lambda v: not orbit(v), 0.5, 0.86)
    a.rigid("LowerTorso", collect([q for q in shapes(m, "Torso") if orbit(q[0])], lambda p: Vector((p.x * 0.62, 3.1 + (p.y - 2.5) * 0.7, p.z * 0.58))), (0, 3.1, 0))
    small = lambda v: size(v, 0) < 0.35 and size(v, 1) < 0.35
    sleeves(a, m, small, 0.36)
    sleeves(a, m, lambda v: size(v, 1) > 0.6, 0.46)
    leggings(a, m, small, 0.44)
    band(a, "LowerArm", "!sky", 0.82, 0.93, 0.04)
    band(a, "LowerLeg", "!violet", 0.5, 0.64, 0.05)
    a.boots("navy", "!violet")
    return a


def mushroom():
    a, m = Avatar("Mushroom"), gear(clones.mushroom)
    puff(a, 0.05)
    a.ready = dict(READY, RArm=(6, 0, 20), RFore=(30, 0, 0), LFore=(30, 0, 0), LArm=(4, 0, -20))
    a.fists = ()
    dress(a, "green_l", "green", "green_d", "green_l")
    a.head(clones.mushroom)
    suit(a, m, wide=0.5, deep=0.82)
    slime = color_index("lime")[0]
    for s, side in SIDE.items():  # toadstools grow on the shoulders, not on the swinging arms
        parts = list(shapes(m, side[0] + "Arm"))
        a.rigid(side + "Clavicle", collect([q for q in parts if tuple(q[2][0]) != tuple(slime)], lambda p, s=s: Vector((s * 0.60 + (p.x - s * 1.66) * 0.56, 4.32 + (p.y - 4.0) * 0.6, 0.06 + p.z * 0.56))))
    keepers = lambda v: max(q[1] for q in v) > 2.4 and max(q[1] for q in v) < 4.2 and size(v, 0) > 0.9
    sleeves(a, m, keepers, 0.5)
    a.boots("green", "lime")
    return a


def yeti():
    a, m = Avatar("Yeti", 1.06), gear(clones.yeti)
    puff(a, 0.05)
    a.ready = dict(READY, RArm=(150, 0, 16), RFore=(18, 0, 0), LArm=(6, 0, -20), LFore=(26, 0, 0))
    a.fists = ()
    dress(a, "ice", "snow", "snow", "snow")
    a.head(clones.yeti)
    suit(a, m, wide=0.52, deep=0.86)
    sleeves(a, m, lambda v: min(q[1] for q in v) > 1.9, 0.5)
    leggings(a, m, k=0.46)
    return a


CLASSES = (knight, steel_guard, forest_hood, mountain_man, crystal_sage)
ALL = (knight, raider, dark_knight)
GROUPS = {"classes": (39, CLASSES, "grass"), "raiders": (41, (raider, raider_archer, raider_tank), "grass"), "dark-knights": (42, (dark_knight, dark_archer, dark_tank), "purple_d"),
          "clones": (43, (statue, cracked_rock, starlight, mushroom, yeti), "grass")}
READY = {"Torso": (-2, 8, 0), "Head": (0, -8, 0), "RArm": (4, 0, 20), "RFore": (62, 0, 0), "LArm": (2, 0, -12), "LFore": (38, 0, 0), "RLeg": (-6, -8, 5), "RShin": (-8, 0, 0), "RFoot": (12, 0, 0), "LLeg": (12, 8, -5), "LShin": (-14, 0, 0), "LFoot": (2, 0, 0)}


def stand(cast=ALL, ground=None):
    fit, x = [], 0
    for f in cast:
        a = f()
        x -= 2.3
        g = Geo(3)
        g.lathe((x, -0.7, 0), [(2.0, 0), (2.0, 0.42), (1.85, 0.5), (1.85, 0.7)], "dark", 8, turn=0.5)
        g.lathe((x, 0, 0), [(1.75, 0), (1.75, 0.1), (1.66, 0.16)], ground or ("purple_d" if f is dark_knight else "grass"), 8, turn=0.5)
        build("plinth", g, Matrix.Identity(4))
        a.at, a.turn = (x, 0.16, 0), -20
        a.set(a.ready, (1, -1) if f is knight else a.fists)
        text(a.title.upper(), (x, -0.47, -2.0 * math.cos(math.pi / 8) - 0.02), 0.42)
        fit += a.corners() + [C @ Vector((x + q * 2.05, -0.8, -1.9)) for q in SIDES]
        x -= 2.3
    return fit


def running(folder, part, cast=ALL):
    N, FAR, w = 36, 6.8, 1.7
    from films import run
    gap, turn = 4.9, -48
    ms, lanes, slabs = [f() for f in cast], [], []
    fit = []
    for i, a in enumerate(ms):
        a.at, a.turn = (-(i + 0.5) * gap, 0, 0), turn
        world = mat4(a.at, (0, turn, 0))
        g = Geo(3)
        g.box((0, -0.55, 0), (3.0, 0.5, 8.6), "dark", bevel=0.12)
        ob = build("lane", g, world)
        fit += [v.co.copy() for v in ob.data.vertices] + [C @ (world @ Vector((0, 6.2, 0)))]
        for k in range(8):
            g = Geo(k)
            g.box((0, -0.17, 0), (2.7, 0.34, w - 0.08), "grass" if k % 2 else "green_l", bevel=0.06)
            lanes.append((build("turf", g, Matrix.Identity(4)), world, k))

    def pose(i):
        for ob, world, k in lanes:
            z = (k * w + FAR * i / N) % (8 * w) - 4 * w
            inside = min(1.0, (4.2 - abs(z)) / (w * 0.5))
            ob.matrix_world = C @ world @ mat4((0, 0, z), (0, 0, 0), (1.0, 1.0, inside) if inside > 0.01 else (1e-3, 1e-3, 1e-3)) @ C.inverted()
        for k, a in enumerate(ms):
            p = 2 * math.pi * (i / N + (0, 0.37, 0.7, 0.2, 0.55)[k])
            hold = a.title in ("Knight", "Steel Guard", "Raider Tank", "Dark Tank")  # a shield arm stays up
            q = run(p, ("R", "L") if "Archer" in a.title or a.title == "Forest Hood" else () if a.title == "Mountain Man" or cast is GROUPS["clones"][1] else ("R",), hold)
            q["Hips"] = (-3, -8 * math.sin(p), 0)
            for s, e in (("R", p), ("L", p + math.pi)):
                push = max(0.0, -math.sin(e + 0.5)) ** 1.5
                q[s + "Toe"] = (38 * push, 0, 0)
                q[s + "Foot"] = (q[s + "Foot"][0] - 12 * push, 0, 0)
                q[s + "Hand"] = (6 * math.sin(e), 0, 0)
            if a.title in ("Crystal Sage", "Statue"):  # short steps, so the legs stay inside the skirt
                for part in ("Leg", "Shin", "Foot"):
                    for side in "RL":
                        q[side + part] = tuple(0.42 * v for v in q[side + part])
            a.set(q, (1, -1) if hold else a.fists, 0.3 * max(0.0, math.cos(2 * p + 0.5)) ** 1.5)
    pose(0)
    shoot("film", fit, size=(1920, 1080) if len(ms) < 4 else (2200, 1000), floor=-0.8, film=(range(N)[part], folder, pose))


if __name__ == "__main__":
    what, *rest = sys.argv[sys.argv.index("--") + 1:]
    reset()
    if what.startswith("run"):
        os.makedirs(rest[0], exist_ok=True)
        running(rest[0], slice(*(int(k) if k else None for k in rest[1].split(":"))) if len(rest) > 1 else slice(None), GROUPS[what[4:]][1] if what[4:] else ALL)
    else:
        number, cast, ground = GROUPS.get(what, (35, ALL, None))
        fit = stand(cast, ground)
        if what == "hands":  # a close look at the Raider's fist and open hand
            fit = [C @ Vector((x, y, z)) for x in (-5.6, -8.1) for y in (1.75, 3.25) for z in (-1, 0.0)]
        shoot(f"{number}-modern-{what}", fit, size=(2400, 1000) if len(cast) > 3 else (2000, 1100))
