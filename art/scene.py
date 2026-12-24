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
extra = {name: once(draw) for name, draw in EXTRAS.items()}
TEAM = "eb504a"
SURFACES.update({"70b054": "grass", "d8cdb4": "stone", "cbbfa4": "stone", "c2b69c": "stone", "a89d86": "stone"})
rng = random.Random(5)
k = Kit()


def ground(k):
    k.box((0, 60, -0.6), (400, 400, 1), "70b054", bevel=0)
    k.box((0, 0, -0.35), (66, 66, 1), "a89d86", bevel=0)
    for row in range(17):  # paving in broken rows
        x = -33
        while x < 33:
            wide = min(rng.choice((3.2, 4.4, 5.4)), 33 - x)
            if wide > 0.8:
                k.box((x + wide / 2, -31 + row * 3.88, 0.12), (wide - 0.22, 3.66, 0.3 + rng.uniform(0, 0.06)), rng.choice(("d8cdb4", "cbbfa4", "c2b69c", "d8cdb4")), bevel=0.1)
            x += wide
    k.box((0, -10, 0.34), (9.4, 32, 0.1), "f2c14e", bevel=0.03)  # a carpet from the gate to the machine
    k.box((0, -10, 0.38), (8.2, 32, 0.12), "c63a3f", bevel=0.03)


once(ground)(k)
for x in (-25, -15, -5, 5, 15, 25):
    prop["WALL"](k.sub((x, 33, 0.2), scale=1.2))
for s in (-1, 1):
    for y in range(-24, 33, 10):
        prop["WALL"](k.sub((s * 33, y, 0.2), (0, 0, 90 * -s), 1.2))
    prop["TOWER"](k.sub((s * 33, 33, 0), scale=1.4))
    extra["banner"](k.sub((s * 14.5, 31.2, 1.4), scale=1.15))
    for y in (-7, 11):
        extra["lantern"](k.sub((s * 7, y, 0.3), (0, 0, s * -60), 1.05))
    for x, y in ((20, 29.5), (26, 28.5), (9.5, 29.8), (29.6, 23), (29.8, 3)):
        extra["bush"](k.sub((s * x, y, 0.2), (0, 0, rng.uniform(-30, 30)), rng.uniform(0.9, 1.3)))
extra["stores"](k.sub((-13.5, 27, 0.3), (0, 0, 14), 1.1))
extra["stores"](k.sub((13.5, 25, 0.3), (0, 0, -18), 1.1))
tube(k.sub((0, 17, 0.2), scale=1.55))
k.box((0, 7.4, 0.55), (8, 4.6, 0.6), "39435c", bevel=0.1)
k.box((0, 7.4, 0.9), (6.2, 3.2, 0.1), "6dff8a", bevel=0, glow=1.2)
for i, name in enumerate(("BIGGER ARMY", "MORE WORKERS", "STRONGER CLONES", "BETTER SWORD")):
    x, y = ((-24, 24), (-25, 12.5), (-20, 1), (-13.5, 13.5))[i]
    prop[name](k.sub((x, y, 0.3), (0, 0, 28)))
for i in range(6):
    x, y = 26 - (i // 3) * 9, 19 - (i % 3) * 9
    prop["WORKBENCH"](k.sub((x, y, 0.3), (0, 0, -35), 0.62))
    if i % 3 != 2:
        worker(k.sub((x - 1.4, y - 3, 0.3), (0, 0, 145)))
for x in (-74, -62, -47, -34, -21, -7, 8, 22, 36, 48, 62, 75):
    for deep in (0, 24):
        prop["TREE"](k.sub((x + deep / 3 + rng.uniform(-3, 3), 48 + deep + rng.uniform(-3, 8), 0), (0, 0, rng.uniform(0, 360)), rng.uniform(1.5, 2.3)))
for x, y in ((0, -9), (-4.8, -4.5), (4.8, -4.5), (-8, -10)):
    fighter(k.sub((x, y, 0.3), (0, 0, 180)))


def light(kind, at, power, color, size, turn=(0, 0, 0)):
    data = bpy.data.lights.new("light", kind)
    data.energy, data.color = power, color
    if kind == "SUN":
        data.angle = size
    else:
        data.shadow_soft_size = size
    o = bpy.data.objects.new("light", data)
    o.location, o.rotation_euler = at, [R(a) for a in turn]
    bpy.context.scene.collection.objects.link(o)


light("SUN", (0, 0, 0), 3.9, (1, 0.86, 0.66), 0.06, (52, 10, -48))
light("SUN", (0, 0, 0), 0.5, (0.55, 0.7, 1), 0.5, (60, 0, 130))
light("POINT", (0, 9, 4), 900, (0.35, 1, 0.6), 2)
for s in (-1, 1):
    for y in (-7, 11):
        light("POINT", (s * 6.2, y - 0.6, 5.2), 260, (1, 0.72, 0.36), 0.4)
world = bpy.data.worlds.new("w")
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (*lin("86cbff"), 1)
bg.inputs[1].default_value = 0.8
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
scene.eevee.taa_render_samples = 32
scene.eevee.use_raytracing = True  # darker where things meet, as Roblox's own lighting does
scene.view_settings.view_transform = "Standard"
picture = os.path.join(OUT, "home-scene.png")
scene.render.filepath = picture
bpy.ops.render.render(write_still=True)

# Bloom and a little colour, what Roblox's Bloom and ColorCorrection effects do in the game.
import numpy as np
image = bpy.data.images.load(picture)
wide, tall = image.size
px = np.empty(wide * tall * 4, dtype=np.float32)
image.pixels.foreach_get(px)
rgb = px.reshape(tall, wide, 4)[..., :3]
bright = rgb * np.clip((rgb.max(axis=2, keepdims=True) - 0.86) / 0.14, 0, 1)
fy, fx = np.fft.fftfreq(tall)[:, None], np.fft.rfftfreq(wide)[None]
glow = np.zeros_like(rgb)
for spread, share in ((5, 0.35), (22, 0.3)):
    keep = np.exp(-2 * (np.pi * spread) ** 2 * (fx**2 + fy**2))
    for c in range(3):
        glow[..., c] += share * np.fft.irfft2(np.fft.rfft2(bright[..., c]) * keep, s=(tall, wide))
rgb = 1 - (1 - np.clip(rgb, 0, 1)) * (1 - np.clip(glow, 0, 1))
grey = rgb.mean(axis=2, keepdims=True)
rgb = np.clip((grey + (rgb - grey) * 1.12 - 0.5) * 1.05 + 0.5, 0, 1)
px = np.concatenate([rgb, np.ones((tall, wide, 1))], axis=2).astype(np.float32)
image.pixels.foreach_set(px.ravel())
image.filepath_raw, image.file_format = picture, "PNG"
image.save()
print("DONE scene")
