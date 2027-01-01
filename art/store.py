"""The drawn figures of the store pictures: the special clones, each alone, and the boss behind them, with
thick dark outlines. The player's avatar is a photo from the game (art/booth.luau); art/store_paint.py puts
them all on the sky.
  blender --background --factory-startup --python art/store.py -- <folder> <layer> [<layer> ...]
Layers: boss, statue, cracked_rock, starlight, mushroom, yeti."""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "models"))
from modern import *
import bosses

FOLDER, *LAYERS = sys.argv[sys.argv.index("--") + 1:]

reset()
sc = bpy.context.scene


def outline_paint():
    m = bpy.data.materials.new("Outline")
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    e = t.nodes.new("ShaderNodeEmission")
    e.inputs["Color"].default_value = (0.012, 0.008, 0.035, 1)
    path, clear, mix = (t.nodes.new("ShaderNode" + n) for n in ("LightPath", "BsdfTransparent", "MixShader"))
    t.links.new(path.outputs["Is Shadow Ray"], mix.inputs[0])  # the shell keeps no light out
    t.links.new(e.outputs[0], mix.inputs[1])
    t.links.new(clear.outputs[0], mix.inputs[2])
    t.links.new(mix.outputs[0], t.nodes.new("ShaderNodeOutputMaterial").inputs["Surface"])
    m.use_backface_culling, m.use_backface_culling_shadow, m.use_transparent_shadow = True, True, True
    return m


INK = outline_paint()


def freeze(obs, thick):
    """One mesh of the posed pieces, with a dark shell round it that is only seen from inside."""
    dg = bpy.context.evaluated_depsgraph_get()
    bm = bmesh.new()
    for o in obs:
        if o.hide_render:
            continue
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        me.transform(o.matrix_world)
        bm.from_mesh(me)
    me = bpy.data.meshes.new("frozen")
    bm.to_mesh(me)
    bm.free()
    for m in materials():
        me.materials.append(m)
    me.materials.append(INK)
    ob = bpy.data.objects.new("frozen", me)
    sc.collection.objects.link(ob)
    so = ob.modifiers.new("ink", "SOLIDIFY")
    so.thickness, so.offset, so.use_flip_normals, so.use_rim = thick, 1, True, False
    so.material_offset = 9  # the last one
    for o in obs:
        o.hide_render = True
    return ob


def person(maker, pose, fists, thick=0.035, turn=0):
    a = maker()
    a.at, a.turn = (0, 0, 0), turn
    a.set(pose, fists)
    return freeze(a.all, thick)


YAY = dict(READY, RArm=(160, 0, 22), RFore=(14, 0, 0), LArm=(158, 0, -24), LFore=(14, 0, 0), Head=(8, 0, 0))
GO = dict(READY, RArm=(150, 0, 14), RFore=(20, 0, 0), LArm=(20, 0, -26), LFore=(66, 0, 0), RLeg=(30, 0, 4), RShin=(-36, 0, 0), LLeg=(-20, 0, -4), LShin=(-20, 0, 0), Head=(4, 6, 0))


CAST = {"statue": (statue, YAY, ()), "cracked_rock": (cracked_rock, GO, (1, -1)), "starlight": (starlight, YAY, ()), "mushroom": (mushroom, YAY, ()), "yeti": (yeti, GO, (1,))}


def build(layer):
    if layer in CAST:
        return person(*CAST[layer], turn=8)
    m = bosses.old_kaboom()
    m.pose.update(Neck=(14, -10, 0), Skull=(-6, -8, 0), Jaw=(-16, 0, 0))
    return freeze(m.finish((0, 0, 0), 42), 0.11)


# light: a warm sun from the left, cool rims from behind, no floor: the shadows are painted
def lamp(energy, color, towards, soft=0.1):
    d = bpy.data.lights.new("sun", "SUN")
    d.energy, d.color, d.angle = energy, color, soft
    o = bpy.data.objects.new("sun", d)
    o.rotation_euler = (C.to_3x3() @ Vector(towards)).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(o)


for o in [o for o in sc.objects if o.type == "LIGHT"]:
    bpy.data.objects.remove(o)
lamp(3.4, (1.0, 0.94, 0.84), (-0.55, -0.9, 0.75))
lamp(3.0, (0.62, 0.86, 1.0), (0.9, -0.35, -0.8))
lamp(2.2, (1.0, 0.9, 0.7), (-0.9, -0.3, -0.8))
world = bpy.data.worlds.new("w")
world.use_nodes = True
back = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
back.inputs[0].default_value, back.inputs[1].default_value = (0.62, 0.80, 1.0, 1), 0.75
sc.world = world

cd = bpy.data.cameras.new("cam")
cd.clip_end = 5000
cam = bpy.data.objects.new("cam", cd)
sc.collection.objects.link(cam)
sc.camera = cam
sc.render.film_transparent = True
sc.render.image_settings.file_format, sc.render.image_settings.color_mode = "PNG", "RGBA"
try:
    sc.render.engine = "BLENDER_EEVEE"
except TypeError:
    sc.render.engine = "BLENDER_EEVEE_NEXT"
sc.eevee.taa_render_samples = 64
sc.view_settings.view_transform = "Standard"
sc.view_settings.look = "None"
for layer in LAYERS:
    ob = build(layer)
    # the front of a model looks to -Z
    at, look, cd.lens, size = ((0, 5, -46), (0, 7.5, 0), 60, (1920, 1080)) if layer == "boss" else ((0.5, 5, -19), (0, 4.4, 0), 50, (1000, 1000))
    cam.location = C @ Vector(at)
    cam.rotation_euler = (C.to_3x3() @ (Vector(look) - Vector(at))).to_track_quat("-Z", "Y").to_euler()
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.render.filepath = os.path.join(FOLDER, layer + ".png")
    bpy.ops.render.render(write_still=True)
    ob.hide_render = True
    print("LAYER", sc.render.filepath)
