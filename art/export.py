"""The home models for the game: art/export/home.fbx and home.json, which scripts/import-models.js
uploads. Each model becomes one mesh for each Roblox material it needs, with its colours in the
mesh, plus a "team" mesh that the game paints in the colour of the home.

  blender --background --factory-startup --python art/export.py
"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.argv += ["--", "home"]
source = open(os.path.join(HERE, "sheets.py"), encoding="utf8").read()
__file__ = os.path.join(HERE, "sheets.py")
exec(source.split("# --- picture")[0])  # the drawings, without the sheet
GAME = True
FOLDER = os.path.join(HERE, "export")
os.makedirs(FOLDER, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

TEAM = "eb504a"
NAMES = {"BIGGER ARMY": "Army", "MORE WORKERS": "Work", "STRONGER CLONES": "Training", "BETTER SWORD": "Sword", "WORKBENCH": "Bench", "TOWER": "Tower", "TREE": "Tree", "WALL": "Wall"}
models = {NAMES[name]: draw for name, draw in home()[0]}
models["Tube"] = dict(machines()[0])["BUBBLE TUBE"]
models.update({name.capitalize(): draw for name, draw in EXTRAS.items()})
manifest, pieces = {}, []


def kind_of(model, material):
    color, glow, see, surface = INFO[material.name]
    if see < 1:
        return "glass" if see < 0.5 else "plain"
    if glow:
        return "neon"
    return "team" if color == TEAM and model != "Tree" else surface or "plain"


for model, draw in models.items():
    before = set(bpy.data.objects)
    draw(Kit())
    groups = {}
    for o in [o for o in bpy.data.objects if o not in before]:
        groups.setdefault(kind_of(model, o.data.materials[0]), []).append(o)
    for kind, objects in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in objects:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.convert(target="MESH")
        for o in bpy.context.selected_objects:  # the colour goes into the mesh
            color = INFO[o.data.materials[0].name][0]
            color = "ffffff" if kind == "team" else color
            for old in list(o.data.color_attributes):
                o.data.color_attributes.remove(old)
            layer = o.data.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
            value = (*(int(color[i:i + 2], 16) / 255 for i in (0, 2, 4)), 1)
            layer.data.foreach_set("color_srgb", value * len(layer.data))
            o.data.materials.clear()
        if len(objects) > 1:
            bpy.ops.object.join()
        o = bpy.context.object
        o.data.transform(o.matrix_world)
        o.matrix_world = Matrix.Identity(4)
        o.name = o.data.name = f"{model}__{kind}"
        o.data.color_attributes.active_color_index = 0
        o.data.color_attributes.render_color_index = 0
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
bpy.ops.export_scene.fbx(filepath=os.path.join(FOLDER, "home.fbx"), use_selection=True, global_scale=0.01, apply_unit_scale=True, colors_type="SRGB", mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False, object_types={"MESH"})
with open(os.path.join(FOLDER, "home.json"), "w") as out:
    json.dump(manifest, out)
totals = {}
for piece in manifest.values():
    totals.setdefault(piece["model"], []).append((piece["kind"], piece["triangles"]))
for model, parts in totals.items():
    print("MODEL", model, sum(n for _, n in parts), parts)
