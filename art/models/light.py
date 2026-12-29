"""Light copies of the modern characters for the game: one skinned mesh each, hidden faces gone.
Run: blender --background --factory-startup --python art/models/light.py -- <triangles> <name> [<name> ...]
     ... light.py -- export <folder> <triangles> <name> [<name> ...]   writes <name>.fbx, skinned, for Roblox"""
import sys, os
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
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    o.data.set_sharp_from_angle(angle=math.radians(50))
    print("LIGHT", a.title, "drawn", full, "seen", seen, "of which exact", hard, "light", sum(len(p.vertices) - 2 for p in o.data.polygons), "points", len(o.data.vertices), flush=True)
    return o


def export(folder, target, names):
    for n in names:
        reset()
        kit.LITE = True
        a = getattr(modern, n)()
        o = light(a, target)
        for q in a.all:
            bpy.data.objects.remove(q)
        o.name = o.data.name = n
        a.arm.name = n + "_rig"
        a.all = []
        a.wear(o)
        bpy.ops.object.select_all(action="DESELECT")
        for q in (o, a.arm):
            q.select_set(True)
        a.arm.hide_render = False
        bpy.ops.export_scene.fbx(filepath=os.path.join(folder, n + ".fbx"), use_selection=True, object_types={"ARMATURE", "MESH"}, add_leaf_bones=False,
                                 bake_anim=False, colors_type="SRGB", mesh_smooth_type="FACE", apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y")
        print("EXPORT", n, os.path.getsize(os.path.join(folder, n + ".fbx")), "bones", len(a.arm.data.bones), "size", [round(k, 2) for k in o.dimensions])


if __name__ == "__main__" and "export" in sys.argv:
    _, folder, target, *names = sys.argv[sys.argv.index("--") + 1:]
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
