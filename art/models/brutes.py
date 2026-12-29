"""Frost Trolls and Magma Golems for the game: the approved models of enemies.py as one mesh each, every solid
piece on one joint. The joints are named and laid out like those of the other bodies, so src/client/Bodies.luau
moves them the same way.
Run: blender --background --factory-startup --python art/models/brutes.py -- <folder> [<name> ...]"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
from kit import *
import enemies, light, modern

BRUTES = {"troll": enemies.troll_sword, "troll_archer": enemies.troll_archer, "troll_tank": enemies.troll_tank,
          "golem": enemies.golem_sword, "golem_archer": enemies.golem_archer, "golem_tank": enemies.golem_tank}
# joint: (what it hangs from, the piece it turns, a height that differs from the piece's own joint)
BONES = {"LowerTorso": (None, None, 2.0), "UpperTorso": ("LowerTorso", None, 2.05), "Spine": ("UpperTorso", None, 2.1), "Chest": ("Spine", "Torso", 2.15), "Head": ("Chest", "Head", None)}
for side, s in (("Right", "R"), ("Left", "L")):
    BONES.update({side + "UpperArm": ("Chest", s + "Arm", None), side + "LowerArm": (side + "UpperArm", s + "Fore", None), side + "UpperLeg": ("LowerTorso", s + "Leg", None),
                  side + "LowerLeg": (side + "UpperLeg", s + "Shin", None), side + "Foot": (side + "LowerLeg", s + "Foot", None)})


def feet(m):
    """A golem's lowest rock is its foot; the glow above it stays with the shin."""
    for s in "RL":
        shin, foot, rest = m.parts[s + "Shin"], Geo(), Geo()
        ends = shin.shapes[1:] + [(len(shin.v), len(shin.f), False)]
        for (v0, f0, held), (v1, f1, _) in zip(shin.shapes, ends):
            to = foot if min(v.y for v in shin.v[v0:v1]) < 0.2 else rest
            n = len(to.v)
            to.shapes.append((n, len(to.f), held))
            to.v += shin.v[v0:v1]
            to.f += [[i - v0 + n for i in f] for f in shin.f[f0:f1]]
            to.c += shin.c[f0:f1]
            to.m += shin.m[f0:f1]
        assert foot.f and rest.f, "no foot"
        m.parts[s + "Shin"], m.parts[s + "Foot"] = rest, foot


def ship(folder, name):
    reset()
    kit.LITE = True
    m = BRUTES[name]()
    print("POSE", name, m.pose, flush=True)
    m.rig()
    if name.startswith("golem"):
        feet(m)
    # like the other bodies it rests with its arms a little out
    m.pose, m.lift = {"RArm": (0, 0, modern.TILT), "LArm": (0, 0, -modern.TILT)}, 0
    rig = bpy.data.objects.new(name + "_rig", bpy.data.armatures.new(name + "_rig"))
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for bone, (up, piece, high) in BONES.items():
        at = Vector((0, high, 0)) if high else m.joint(piece) @ Vector(m.joints[piece])
        b = rig.data.edit_bones.new(bone)
        b.head, b.tail = C @ at, C @ (at + Vector((0, 0.3, 0)))
        if up:
            b.parent = rig.data.edit_bones[up]
    bpy.ops.object.mode_set(mode="OBJECT")
    owner = {piece: bone for bone, (_, piece, _) in BONES.items() if piece}
    obs = []
    for piece, g in m.parts.items():
        if not g.f:
            continue
        o = build(piece, g, m.joint(piece))
        bm = bmesh.new()
        bm.from_mesh(o.data)
        assert all(f.material_index != 3 for f in bm.faces)
        light.unhide(bm, 40)  # each piece alone: what a bent joint shows must stay
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        for f in bm.faces:
            f.material_index = 0
        bm.to_mesh(o.data)
        bm.free()
        o.vertex_groups.new(name=owner[piece]).add(range(len(o.data.vertices)), 1.0, "REPLACE")
        obs.append(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    o = obs[0]
    o.name = o.data.name = name
    o.parent = rig
    o.modifiers.new("rig", "ARMATURE").object = rig
    rig.select_set(True)
    light.fbx(folder, name, object_types={"ARMATURE", "MESH"})
    light.note(folder, o, scale=m.scale)
    print("BRUTE", name, sum(len(p.vertices) - 2 for p in o.data.polygons), "triangles", flush=True)


if __name__ == "__main__":
    folder, *names = sys.argv[sys.argv.index("--") + 1:]
    for n in names or BRUTES:
        ship(folder, n)
