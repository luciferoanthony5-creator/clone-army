"""Light copies of the modern characters for the game: one skinned mesh each, hidden faces gone.
Run: blender --background --factory-startup --python art/models/light.py -- <triangles> <name> [<name> ...]
     ... light.py -- export <folder> <triangles> <name> [<name> ...]   writes <name>.fbx, skinned, for Roblox
     ... light.py -- export <folder> still   writes boat.fbx and dock.fbx"""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import random
from mathutils.bvhtree import BVHTree
import kit
from kit import *
import modern


def plain(a):
    """All visible pieces in the resting pose, without the inner side of the clothes, joined in one bmesh."""
    if a.tilt is None:
        a.reshape()
    names = [b.name for b in a.arm.data.bones]
    bm = bmesh.new()
    dl, col, soft = bm.verts.layers.deform.verify(), bm.loops.layers.color.new("Col"), bm.faces.layers.int.new("soft")
    for o in a.all:
        if o.hide_render:
            continue
        me, base = o.data, len(bm.verts)
        for v in me.vertices:
            n = bm.verts.new(v.co)
            for g in v.groups:
                name = o.vertex_groups[g.group].name
                if name in names and g.weight > 0:
                    n[dl][names.index(name)] = g.weight
        bm.verts.ensure_lookup_table()
        src = me.color_attributes["Col"].data
        for p in me.polygons:
            try:
                f = bm.faces.new([bm.verts[base + i] for i in p.vertices])
            except ValueError:
                continue
            f.material_index, f.smooth, f[soft] = p.material_index, True, int("_Geo" in o.name)
            for l, i in zip(f.loops, p.loop_indices):
                l[col] = src[i].color_srgb
    return bm, names


def unhide(bm, rays=60):
    """Deletes the faces nobody can see: every ray leaving them hits something else."""
    bm.normal_update()  # notched shapes are cut wrongly without it
    bmesh.ops.triangulate(bm, faces=bm.faces[:], ngon_method="EAR_CLIP")
    bm.normal_update()
    tree, r, dead = BVHTree.FromBMesh(bm), random.Random(1), []
    ways = [Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))).normalized() for _ in range(rays)]
    for f in bm.faces:
        n, mid = f.normal, f.calc_center_median()
        spots = [mid] + [v.co.lerp(mid, 0.12) for v in f.verts]  # a big face may show only at a corner
        if not any(tree.ray_cast(p + n * 0.004, d)[0] is None for p in spots for d in ways if d.dot(n) > 0.08):
            dead.append(f)
    bmesh.ops.delete(bm, geom=dead, context="FACES")


def light(a, target):
    bm, names = plain(a)
    full = sum(len(f.verts) - 2 for f in bm.faces)
    unhide(bm)
    seen, soft = len(bm.faces), bm.faces.layers.int["soft"]
    hard = seen - sum(f[soft] for f in bm.faces)
    halves = []
    for want in (1, 0):  # body and clothes are simplified; faces, weapons and emblems stay exact
        half = bm.copy()
        layer = half.faces.layers.int["soft"]
        bmesh.ops.delete(half, geom=[f for f in half.faces if f[layer] != want], context="FACES")
        me = bpy.data.meshes.new(a.title + " light")
        half.to_mesh(me)
        half.free()
        for mt in materials():
            me.materials.append(mt)
        o = bpy.data.objects.new(me.name, me)
        bpy.context.scene.collection.objects.link(o)
        for n in names:
            o.vertex_groups.new(name=n)
        halves.append(o)
    bm.free()
    bpy.ops.object.select_all(action="DESELECT")
    o = halves[0]
    bpy.context.view_layer.objects.active = o
    d = o.modifiers.new("d", "DECIMATE")
    d.ratio = max(0.12, min(1.0, (target - hard) / max(1, seen - hard)))
    bpy.ops.object.modifier_apply(modifier="d")
    for q in halves:
        q.select_set(True)
    bpy.ops.object.join()
    rest = bmesh.new()
    rest.from_mesh(o.data)
    bmesh.ops.delete(rest, geom=[v for v in rest.verts if not v.link_faces], context="VERTS")  # stray points
    rest.to_mesh(o.data)
    rest.free()
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    o.data.set_sharp_from_angle(angle=math.radians(50))
    print("LIGHT", a.title, "drawn", full, "seen", seen, "of which exact", hard, "light", sum(len(p.vertices) - 2 for p in o.data.polygons), "points", len(o.data.vertices), flush=True)
    return o


# blade or head, guard, grip, light side of the shield
LOOKS = {"statue": ("gold", "gold_d", "cream", "cream"), "cracked_rock": ("!lava", "basalt_l", "basalt", "basalt_l"), "starlight": ("!sky", "purple_l", "navy", "purple"),
         "mushroom": ("green_l", "red", "brown", "red"), "yeti": ("ice_l", "ice_d", "steel_d", "ice"), "knight": ("steel_l", "gold", "leather", "blue")}


def arm(a, who, kind):
    """What a special clone of this kind holds; the same stance as the enemies of that kind."""
    blade, guard, handle, face = LOOKS[who]
    a.ready = {"Archer": dict(modern.READY, **modern.BOWMAN), "Tank": dict(modern.READY, RArm=(2, 0, 34), RFore=(50, 0, 0), LArm=(14, 0, -24), LFore=(56, 0, 0))}.get(kind, dict(modern.READY))
    a.fists = (1,)
    g = Geo(4)
    if kind == "Archer":
        modern.bow_and_arrow(a, handle if handle != "cream" else "gold_d", guard, head=blade.lstrip("!"), fletch=face)
    elif kind == "Brawler":
        with modern.grip(g, 1):
            modern.sword(g, blade, guard, handle, edge=guard)
        a.rigid("RightHand", g, modern.FIST(1))
    elif kind == "Worker":
        with modern.grip(g, 1, 0.62):
            g.cyl((0, 0.7, 0), 0.13, 3.0, "wood_d", segs=8)
            g.path([(0, 1.7, -1.25), (0, 2.12, -0.6), (0, 2.22, 0), (0, 2.12, 0.6), (0, 1.7, 1.25)], [0.04, 0.2, 0.24, 0.2, 0.04], blade, 6)
            g.box((0, 2.2, 0), (0.42, 0.5, 0.5), guard, bevel=0.05)
        a.rigid("RightHand", g, modern.FIST(1))
    else:
        a.fists = (1, -1)
        with modern.grip(g, 1, 0.6):
            g.cyl((0, 0.7, 0), 0.14, 2.8, handle, segs=8)
            g.box((0, 2.2, 0), (0.95, 0.95, 1.5), blade, bevel=0.1)
            for s in SIDES:
                g.box((0, 2.2, s * 0.62), (1.1, 1.1, 0.24), guard, bevel=0.06)
        a.rigid("RightHand", g, modern.FIST(1))
        g = Geo(5)
        g.prism((0, 0, 0), modern.heater(1.0, 1.25), 0.2, guard, bevel=0.05)
        g.prism((0, 0, -0.1), modern.grow(modern.heater(1.0, 1.25), 0.84), 0.12, face, bevel=0.03)
        g.prism((0, 0.15, -0.2), [(0, 0.55), (0.4, 0), (0, -0.55), (-0.4, 0)], 0.12, blade, bevel=0.03)
        modern.carry(a, g, -1, "LeftLowerArm", (-1.05, 3.36, 0.04), (-0.1, 0.0, -0.6), (0, 16, 0), 0.8)


def hands(a, o):
    """Roblox joints cannot be scaled, so the larger hands (and what they hold) go into the mesh."""
    bones, back = a.arm.data.bones, {}
    for side in modern.SIDE.values():
        mine = [b.name for b in bones if b.name.startswith(side + "Hand")]
        at = bones[side + "Hand"].head_local.copy()
        ids = {o.vertex_groups[n].index for n in mine if n in o.vertex_groups}
        for v in o.data.vertices:
            w = sum(g.weight for g in v.groups if g.group in ids)
            v.co += (v.co - at) * (modern.HAND - 1) * min(1, w)
        back.update({n: at for n in mine if n != side + "Hand"})
    bpy.context.view_layer.objects.active = a.arm
    bpy.ops.object.mode_set(mode="EDIT")
    for n, at in back.items():
        b = a.arm.data.edit_bones[n]
        b.head, b.tail = at + (b.head - at) * modern.HAND, at + (b.tail - at) * modern.HAND
    bpy.ops.object.mode_set(mode="OBJECT")


def fbx(folder, name, **more):
    bpy.ops.export_scene.fbx(filepath=os.path.join(folder, name + ".fbx"), use_selection=True, add_leaf_bones=False, bake_anim=False, colors_type="SRGB",
                             mesh_smooth_type="FACE", apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y", **more)


def note(folder, o, **more):
    """Size and middle in game directions, for scripts/import-people.js."""
    pts = [C.inverted() @ v.co for v in o.data.vertices]
    lo, hi = ([f(p[k] for p in pts) for k in range(3)] for f in (min, max))
    info = dict(more, size=[round(r - q, 3) for q, r in zip(lo, hi)], middle=[round((q + r) / 2, 3) for q, r in zip(lo, hi)])
    with open(os.path.join(folder, o.name + ".json"), "w") as f:
        json.dump(info, f)
    print("EXPORT", o.name, info, flush=True)


def export(folder, target, names):
    """A name is a character, a special clone with its kind (statue.Archer), or a class without its weapon: knight.bare"""
    for full in names:
        reset()
        kit.LITE = True
        n, _, kind = full.partition(".")
        a = getattr(modern, n)(bare=True) if kind == "bare" or n == "knight" and kind else getattr(modern, n)()
        if kind and kind != "bare":
            arm(a, n, kind)
        o = light(a, target)
        for q in a.all:
            bpy.data.objects.remove(q)
        o.name = o.data.name = n if kind == "bare" else full.replace(".", "_")
        a.arm.name = o.name + "_rig"
        a.all = []
        hands(a, o)
        a.wear(o)
        bpy.ops.object.select_all(action="DESELECT")
        for q in (o, a.arm):
            q.select_set(True)
        a.arm.hide_render = False
        fbx(folder, o.name, object_types={"ARMATURE", "MESH"})
        note(folder, o, scale=a.scale)


def still(folder):
    """The boat and the dock, one mesh each; prints where the middle of each lies."""
    import boats
    for n in ("boat", "dock"):
        reset()
        kit.LITE = True
        m = Model(n)
        getattr(boats, n)(m)
        obs = m.finish()
        bpy.ops.object.select_all(action="DESELECT")
        for q in obs:
            q.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        bpy.ops.object.join()
        o = obs[0]
        o.data.transform(o.matrix_world)
        o.matrix_world = Matrix.Identity(4)
        o.name = o.data.name = n
        fbx(folder, n, object_types={"MESH"})
        note(folder, o)


if __name__ == "__main__" and "export" in sys.argv:
    _, folder, target, *names = sys.argv[sys.argv.index("--") + 1:]
    if target == "still":
        still(folder)
    else:
        export(folder, int(target), names)
elif __name__ == "__main__":
    target, *names = sys.argv[sys.argv.index("--") + 1:]
    reset()
    fit, x = [], 0
    stride = modern.READY
    for n in names:
        for small in (False, True):
            kit.LITE = small
            a = getattr(modern, n)()
            kit.LITE = False
            if small:
                o = light(a, int(target))
                for q in a.all:
                    q.hide_render = True
                a.wear(o)
            x -= 2.1
            a.at, a.turn = (x, 0, 0), -24
            a.set(a.ready, a.fists)
            text("LIGHT" if small else "FULL", (x, -0.75, -1.6), 0.4)
            fit += [o.matrix_world @ v.co for o in a.all if not o.hide_render for v in o.data.vertices] + [C @ Vector((x + q * 1.9, -0.9, -1.6)) for q in (-1, 1)]
            x -= 2.1
    shoot(f"45-light-{names[0]}", fit, size=(2400, 950), floor=0)
