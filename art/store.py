"""The store pictures in the painted style of ForgeGUI's drawing (options/battle-screen/a.png), made of
the approved models: a glad knight in front, clones of every kind behind, thick dark outlines, a
cyan sky with big soft clouds.
Each layer is one see-through picture; art/store_paint.py puts them on the sky.
  blender --background --factory-startup --python art/store.py -- <thumbnail|icon> <layer> <folder> [scale]
Layers: thumbnail: boss, army, hero; icon: army, hero. scale 0.5 is a quick draft."""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "models"))
from modern import *
import bosses

WHAT, LAYER, FOLDER, *more = sys.argv[sys.argv.index("--") + 1:]
SCALE = float(more[0]) if more else 1.0
SIZE = {"thumbnail": (1920, 1080), "icon": (1024, 1024)}[WHAT]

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
    smile = people.Face.smile
    if maker is knight:  # cheers with an open mouth
        people.Face.smile = lambda f, **_: f.grin()
    a = maker()
    people.Face.smile = smile
    a.at, a.turn = (0, 0, 0), turn
    a.set(pose, fists)
    return freeze(a.all, thick)


def put(ob, at, turn=0.0, scale=1.0):
    c = bpy.data.objects.new("copy", ob.data)
    sc.collection.objects.link(c)
    for m in ob.modifiers:
        q = c.modifiers.new(m.name, m.type)
        q.thickness, q.offset, q.use_flip_normals, q.use_rim, q.material_offset = m.thickness, m.offset, m.use_flip_normals, m.use_rim, m.material_offset
    c.matrix_world = C @ mat4(at, (0, turn, 0), scale) @ C.inverted()
    ob.hide_render = True
    return c


CHEER = dict(READY, RArm=(118, 0, 34), RFore=(24, 0, 0), RHand=(-62, 0, 0), LArm=(6, 0, -20), LFore=(52, 0, 0), Head=(4, 2, 4), Torso=(4, -4, 0))
RUSH = dict(READY, RArm=(112, 0, 26), RFore=(34, 0, 0), RHand=(-60, 0, 0), LArm=(8, 0, -16), LFore=(48, 0, 0), RLeg=(-26, 0, 4), RShin=(-34, 0, 0), LLeg=(38, 0, -4), LShin=(-30, 0, 0), Torso=(-6, 8, 0), Head=(6, -8, 0))
YAY = dict(READY, RArm=(160, 0, 22), RFore=(14, 0, 0), LArm=(158, 0, -24), LFore=(14, 0, 0), Head=(8, 0, 0))
GO = dict(READY, RArm=(150, 0, 14), RFore=(20, 0, 0), LArm=(20, 0, -26), LFore=(66, 0, 0), RLeg=(30, 0, 4), RShin=(-36, 0, 0), LLeg=(-20, 0, -4), LShin=(-20, 0, 0), Head=(4, 6, 0))


if LAYER == "hero":
    put(person(knight, CHEER, (1, -1), 0.05), (0, 0, 0), 14 if WHAT == "thumbnail" else 8)
elif LAYER == "army":
    cast = [person(m, p, f) for m, p, f in ((knight, RUSH, (1, -1)), (statue, YAY, ()), (cracked_rock, GO, (1, -1)), (starlight, YAY, ()), (mushroom, YAY, ()), (yeti, GO, (1,)), (knight, CHEER, (1, -1)))]
    rng = random.Random(4)
    if WHAT == "thumbnail":
        rows = [(0, 4), (4.2, 5), (8.6, 6), (13.2, 7), (18.0, 8), (23.0, 9)]
        order = [3, 0, 1, 4, 2, 6, 5, 0, 1, 3, 6, 2, 4, 0, 5]
        n = 0
        for z, count in rows:
            for i in range(count):
                x = -((i - (count - 1) / 2) * 3.5 + rng.uniform(-0.3, 0.3)) * (1 + z * 0.004)
                put(cast[order[n % len(order)]], (x, z * 0.20, z + rng.uniform(-0.4, 0.4)), 10 + rng.uniform(-10, 10), rng.uniform(0.97, 1.06))
                n += 1
    else:
        for i, (x, y, z, who) in enumerate(((4.3, 0, 0, 1), (-4.3, 0, 0, 2), (7.4, 0.5, 3, 4), (-7.4, 0.5, 3, 3), (2.9, 1.5, 5, 0), (-2.9, 1.5, 5, 5), (0, 2.2, 7, 6), (5.8, 2.6, 8, 3), (-5.8, 2.6, 8, 0))):
            put(cast[who], (x, y, z), (12 if x < 0 else -12))
elif LAYER == "boss":
    m = bosses.old_kaboom()
    m.pose.update(Neck=(14, -10, 0), Skull=(-6, -8, 0), Jaw=(-16, 0, 0))
    freeze(m.finish((0, 0, 0), 42), 0.11)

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

# (where the camera stands, what it looks at, lens): the front of a model looks to -Z
VIEW = {("thumbnail", "hero"): ((0.9, 2.4, -15.5), (0.35, 4.1, 0), 52), ("thumbnail", "army"): ((0, 5.4, -19), (0, 4.6, 6), 42), ("thumbnail", "boss"): ((0, 5, -46), (0, 7.5, 0), 60),
        ("icon", "hero"): ((0.3, 3.6, -11.5), (-0.15, 4.75, 0), 60), ("icon", "army"): ((0, 5.6, -19), (0, 4.8, 3), 50)}
at, look, lens = VIEW[WHAT, LAYER]
cd = bpy.data.cameras.new("cam")
cd.lens, cd.clip_end = lens, 5000
cam = bpy.data.objects.new("cam", cd)
sc.collection.objects.link(cam)
cam.location = C @ Vector(at)
cam.rotation_euler = (C.to_3x3() @ (Vector(look) - Vector(at))).to_track_quat("-Z", "Y").to_euler()
sc.camera = cam
sc.render.resolution_x, sc.render.resolution_y = (int(v * SCALE) for v in SIZE)
sc.render.film_transparent = True
sc.render.image_settings.file_format, sc.render.image_settings.color_mode = "PNG", "RGBA"
try:
    sc.render.engine = "BLENDER_EEVEE"
except TypeError:
    sc.render.engine = "BLENDER_EEVEE_NEXT"
sc.eevee.taa_render_samples = 32 if SCALE < 1 else 96
sc.view_settings.view_transform = "Standard"
sc.view_settings.look = "None"
sc.render.filepath = os.path.join(FOLDER, f"{WHAT}-{LAYER}.png")
bpy.ops.render.render(write_still=True)
print("LAYER", sc.render.filepath)
