"""One picture of a whole home with the models from sheets.py: options/home-scene.png, also the
backdrop of the UI mockups in art/ui.

  blender --background --factory-startup --python art/scene.py
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.argv += ["--", "home"]
source = open(os.path.join(HERE, "sheets.py"), encoding="utf8").read()
__file__ = os.path.join(HERE, "sheets.py")
exec(source.split("# --- picture")[0])  # the drawings, without the sheet

bpy.ops.wm.read_factory_settings(use_empty=True)


def once(draw):
    """Draws a model once, as one mesh. The result places copies that share it, which is fast."""
    before = set(bpy.data.objects)
    draw(Kit())
    made = [o for o in bpy.data.objects if o not in before]
    bpy.ops.object.select_all(action="DESELECT")
    for o in made:
        o.select_set(True)
    bpy.context.view_layer.objects.active = made[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    joined = bpy.context.object
    joined.data.transform(joined.matrix_world)
    mesh = joined.data
    bpy.data.objects.remove(joined)

    def place(k):
        o = bpy.data.objects.new("copy", mesh)
        o.matrix_world = k.m
        bpy.context.scene.collection.objects.link(o)

    return place


def fighter(k):
    person(k)
    sword(hand(k, -1, 25))


prop = {name: once(draw) for name, draw in home()[0]}
tube = once(dict(machines()[0])["BUBBLE TUBE"])
fighter = once(fighter)
worker = once(lambda k: person(k, pose=(70, 60)))
TEAM = "eb504a"
k = Kit()
k.box((0, 60, -0.6), (400, 400, 1), "70b054", bevel=0)
k.box((0, 0, -0.3), (66, 66, 1), "cec8bc", bevel=0)
k.box((0, -33, 0.25), (58, 4, 0.2), TEAM, bevel=0, glow=0.6)
for x in (-28, -18, -8, 2, 12, 22):  # back wall, each piece 10 wide before the sheet's 0.92
    prop["WALL"](k.sub((x + 3, 33, 0.2), scale=1.2))
for s in (-1, 1):
    for y in range(-24, 33, 10):
        prop["WALL"](k.sub((s * 33, y, 0.2), (0, 0, 90), 1.2))
    prop["TOWER"](k.sub((s * 33, 33, 0), scale=1.4))
tube(k.sub((0, 17, 0.2), scale=1.55))
k.box((0, 8.5, 0.5), (8, 5, 0.6), "343a4e", bevel=0.1)
k.box((0, 8.5, 0.85), (6.2, 3.4, 0.1), "6dff8a", bevel=0, glow=1.2)
for i, name in enumerate(("BIGGER ARMY", "MORE WORKERS", "STRONGER CLONES", "BETTER SWORD")):
    prop[name](k.sub((-24, 20 - i * 11, 0.2), (0, 0, 40)))
for i in range(6):
    x, y = 26 - (i // 3) * 9, 19 - (i % 3) * 11
    prop["WORKBENCH"](k.sub((x, y, 0.2), (0, 0, -35), 0.62))
    if i % 3 != 2:
        worker(k.sub((x - 1.4, y - 3, 0.2), (0, 0, 145)))
rng = random.Random(5)
for x in (-62, -47, -30, -14, 8, 24, 41, 58):
    prop["TREE"](k.sub((x + rng.uniform(-3, 3), 50 + rng.uniform(-5, 14), 0), (0, 0, rng.uniform(0, 360)), rng.uniform(1.7, 2.4)))
for x, y in ((0, -8), (-4.5, -4), (4.5, -4), (-7.5, -8.5)):
    fighter(k.sub((x, y, 0.2), (0, 0, 180)))

for turn, power, color, shadow in (((48, 12, -32), 3.6, (1, 0.96, 0.88), True), ((65, 0, 120), 0.9, (0.6, 0.75, 1), False)):
    bpy.ops.object.light_add(type="SUN", rotation=[R(a) for a in turn])
    light = bpy.context.object.data
    light.energy, light.color, light.use_shadow, light.angle = power, color, shadow, 0.05
world = bpy.data.worlds.new("w")
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (*lin("8fd0f5"), 1)
bg.inputs[1].default_value = 0.9
scene = bpy.context.scene
scene.world = world
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.lens = 24
cam.location = (0, -29, 15)
cam.rotation_euler = (Vector((0, 10, 3.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()
scene.render.resolution_x, scene.render.resolution_y = 1600, 900
for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = engine
        break
    except TypeError:
        pass
scene.eevee.taa_render_samples = 24
scene.view_settings.view_transform = "Standard"
scene.render.filepath = os.path.join(OUT, "home-scene.png")
bpy.ops.render.render(write_still=True)
print("DONE scene")
