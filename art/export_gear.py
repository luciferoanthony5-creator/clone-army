"""The weapons, fists, staffs and hats of art/gear.py for the game: art/export/gear.fbx and gear.json,
which `node scripts/import-models.js gear` uploads. All designs go up together, so another one can be
worn by changing Config.Gear alone.

  blender --background --factory-startup --python art/export_gear.py

Every piece has its origin where it is held (a hat: under the brim), 1 unit = 1 stud.
"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.argv = [sys.argv[0], "--", "swords"]
source = open(os.path.join(HERE, "gear.py"), encoding="utf8").read()
__file__ = os.path.join(HERE, "gear.py")
exec(source.split("bpy.ops.wm.read_factory_settings")[0])  # the drawings, without the pictures
GAME = True
FOLDER = os.path.join(HERE, "export")
bpy.ops.wm.read_factory_settings(use_empty=True)


def inside(function):
    """The drawing functions that live inside swords(), fists() or staffs()."""
    import types
    found = {}
    def spy(frame, event, arg):
        if event == "return" and frame.f_code is function.__code__:
            found.update({n: v for n, v in frame.f_locals.items() if isinstance(v, types.FunctionType)})
    sys.setprofile(spy)
    function()
    sys.setprofile(None)
    return found


S, F, T = inside(swords), inside(fists), inside(staffs)
models = {}
for i, name in enumerate(("cloud", "twin", "comet", "knight", "thorn", "copy")):
    models[f"Sword{i + 1}"] = S[name]
for i, name in enumerate(("boulder", "boxing", "robo", "lion")):
    for side, s in (("L", -1), ("R", 1)):
        models[f"Fist{i + 1}{side}"] = lambda k, draw=F[name], s=s: draw(k, s)
hats = (("5b35d0", "3c2098", GOLD, T["tipstar"]), ("2f6fe0", "1d469c", "ff9a4a", T["tipball"]("7fe0ff")), ("ff7ac8", "c2408f", "ffffff", T["tipball"]("fff3a0")), ("2a8f86", "17605a", "ff5a4d", T["tipstar"]))
for i, name in enumerate(("moon", "planet", "bloom", "lantern")):
    models[f"Staff{i + 1}"] = lambda k, draw=T[name]: draw(k.sub((0, 0, -1.7)))  # held at the wrapping
    models[f"Hat{i + 1}"] = lambda k, cloth=hats[i]: T["hat"](k, *cloth)


def kind_of(material):
    color, glow, see, surface = INFO[material.name]
    return "glass" if see < 0.5 else "neon" if glow >= 0.7 else surface or "plain"


manifest, pieces = {}, []
for model, draw in models.items():
    before = set(bpy.data.objects)
    draw(Kit())
    groups = {}
    for o in [o for o in bpy.data.objects if o not in before]:
        if len(o.data.materials) > 1:  # a blade: its colours go in face by face, below
            groups.setdefault(kind_of(o.data.materials[0]), []).append(o)
        else:
            groups.setdefault(kind_of(o.data.materials[0]), []).append(o)
    for kind, objects in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in objects:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.convert(target="MESH")
        for o in bpy.context.selected_objects:
            tints = [tuple(int(INFO[m.name][0][i:i + 2], 16) / 255 for i in (0, 2, 4)) for m in o.data.materials]
            for old in list(o.data.color_attributes):
                o.data.color_attributes.remove(old)
            layer = o.data.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
            for face in o.data.polygons:
                for corner in face.loop_indices:
                    layer.data[corner].color_srgb = (*tints[face.material_index], 1)
            o.data.materials.clear()
        if len(objects) > 1:
            bpy.ops.object.join()
        o = bpy.context.object
        o.data.transform(o.matrix_world)
        o.matrix_world = Matrix.Identity(4)
        o.name = o.data.name = f"{model}__{kind}"
        o.data.color_attributes.active_color_index = o.data.color_attributes.render_color_index = 0
        o.data.materials.append(bpy.data.materials.get("VC") or bpy.data.materials.new("VC"))
        points = [v.co for v in o.data.vertices]
        low = [min(p[i] for p in points) for i in range(3)]
        high = [max(p[i] for p in points) for i in range(3)]
        size, mid = [high[i] - low[i] for i in range(3)], [(high[i] + low[i]) / 2 for i in range(3)]
        faces = sum(len(p.vertices) - 2 for p in o.data.polygons)
        assert faces < 20000, f"{o.name}: {faces} triangles, Roblox takes at most 20000"
        manifest[o.name] = {"model": model, "kind": kind, "size": [round(size[0], 4), round(size[2], 4), round(size[1], 4)], "center": [round(mid[0], 4), round(mid[2], 4), round(-mid[1], 4)], "triangles": faces}
        pieces.append(o)

for o in bpy.data.objects:
    o.select_set(o in pieces)
bpy.ops.export_scene.fbx(filepath=os.path.join(FOLDER, "gear.fbx"), use_selection=True, global_scale=0.01, apply_unit_scale=True, colors_type="SRGB", mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False, object_types={"MESH"})
with open(os.path.join(FOLDER, "gear.json"), "w") as out:
    json.dump(manifest, out)
for name, piece in manifest.items():
    print("PIECE", name, piece["triangles"], piece["size"])
