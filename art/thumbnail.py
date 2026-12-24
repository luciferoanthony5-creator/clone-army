"""The store pictures: options/thumbnail.png (1920x1080) and options/icon.png (1024x1024).

  blender --background --factory-startup --python art/thumbnail.py -- thumbnail|icon [<width>]

You, shouting at the camera, with a crowd of yourself and the clone tube behind. The home, the
tube and the people are the game's own models from sheets.py.
"""
import glob, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
WHAT, *more = sys.argv[sys.argv.index("--") + 1:]
WIDTH = int(more[0]) if more else {"thumbnail": 1920, "icon": 1024}[WHAT]
sys.argv = ["", "--", "home"]
source = open(os.path.join(HERE, "sheets.py"), encoding="utf8").read()
__file__ = os.path.join(HERE, "sheets.py")
exec(source.split("# --- picture")[0])  # the drawings, without the sheet
source = open(os.path.join(HERE, "scene.py"), encoding="utf8").read()
exec("def once" + source.split("def once")[1].split("def fighter")[0])

bpy.ops.wm.read_factory_settings(use_empty=True)
ICON = WHAT == "icon"
rng = random.Random(7)
SKIN_, SHIRT_, PANTS_, HAIR_ = "ffcd96", "146eff", "1e2446", "623418"


def star(k, shirt=SHIRT_, skin=SKIN_, hair=HAIR_, pants=PANTS_, arms=((0, 0), (0, 0)), legs=(0, 0), look=(0, 0), head=(0, 0, 0), mood="shout", held=None, glow=0.0):
    """A big-headed blocky person who faces the camera (-Y). arms: (forward swing, out), left and right."""
    kw = {"glow": glow} if glow else {}
    k.box((0, 0, 3.05), (2.1, 1.1, 2.1), shirt, bevel=0.14, **kw)
    k.box((0, 0, 2.1), (2.14, 1.14, 0.3), "181622", bevel=0.06)
    for side, (swing, out) in zip((-1, 1), arms):
        a = k.sub((side * 1.45, 0, 3.85), (swing, side * -out, 0))
        a.box((side * 0.1, 0, -0.3), (0.95, 1, 1.15), shirt, bevel=0.14, **kw)
        a.box((side * 0.1, 0, -1.3), (0.9, 0.95, 1.2), skin, bevel=0.16, **kw)
        if held and side == held[0]:
            held[1](a.sub((side * 0.1, 0, -1.75)))
    for side, swing in zip((-1, 1), legs):
        leg = k.sub((side * 0.54, 0, 2), (swing, 0, 0))
        leg.box((0, 0, -0.8), (1, 1.02, 1.7), pants, bevel=0.12)
        leg.box((0, -0.12, -1.75), (1.06, 1.3, 0.5), "ffffff", bevel=0.12)
    h = k.sub((0, 0, 4.15), head)
    h.box((0, 0, 1.1), (2.3, 2.1, 2.2), skin, bevel=0.42, **kw)
    h.box((0, 0.08, 2.15), (2.5, 2.3, 0.75), hair, bevel=0.3)
    h.box((0, 0.95, 1.5), (2.5, 0.7, 1.7), hair, bevel=0.3)
    for i in range(6):
        h.box((-1 + i * 0.4, -0.98, 2.1 - 0.12 * (i % 2)), (0.62, 0.6, 0.72), hair, rot=(18, (i - 2.5) * 9, 0), bevel=0.16)
    lx, lz = look
    for s in (-1, 1):
        h.ball((s * 0.5, -1.0, 1.28), (0.78, 0.34, 0.9), "ffffff", glow=0.15)
        h.ball((s * 0.5 + lx, -1.14, 1.27 + lz), (0.38, 0.2, 0.42), "2a78e8" if mood != "evil" else "ff3030", rough=0.2)
        h.ball((s * 0.5 + lx, -1.22, 1.27 + lz), (0.21, 0.14, 0.24), "181622", rough=0.2)
        h.ball((s * 0.5 + lx + 0.07, -1.29, 1.36 + lz), (0.1, 0.08, 0.1), "ffffff", glow=1)
        h.box((s * 0.52, -1.12, 1.96), (0.72, 0.2, 0.18), hair, rot=(0, s * (12 if mood == "shout" else -20), 0), bevel=0.06)
    if mood == "shout":
        h.ball((0, -0.98, 0.45), (1.2, 0.3, 0.92), "5c1422")
        h.box((0, -1.1, 0.77), (0.86, 0.16, 0.2), "ffffff", bevel=0.06)
        h.ball((0, -1.05, 0.24), (0.66, 0.2, 0.34), "f0606e")
    else:  # a wide grin
        h.ball((0, -0.98, 0.5), (1.2, 0.28, 0.6), "5c1422")
        h.box((0, -1.1, 0.62), (0.92, 0.16, 0.24), "ffffff", bevel=0.06)


def blade(k):
    k = k.sub((0, 0, 0), (0, 0, 0), 1.5)
    k.box((0, -0.15, 0), (0.22, 0.9, 0.22), "6a4428", bevel=0.03)
    k.box((0, -0.62, 0), (0.34, 0.2, 1.15), "ffc93d", bevel=0.05)
    k.box((0, -2.2, 0), (0.16, 3.0, 0.52), "7fe9ff", bevel=0.06, glow=0.5)


def words(value, at, size, color, edge="181622", turn=(90, 0, 0), thick=0.07):
    font = glob.glob(os.path.expandvars("$LOCALAPPDATA/Roblox/Versions/*/content/fonts/FredokaOne-Regular.ttf"))[0]
    for deep, grow, c in ((0, 0, color), (0.25, size * thick, edge)):
        bpy.ops.object.text_add()
        o = bpy.context.object
        o.data.body, o.data.size, o.data.align_x, o.data.align_y = value, size, "CENTER", "CENTER"
        o.data.extrude, o.data.offset = 0.12, grow
        o.data.font = bpy.data.fonts.load(font, check_existing=True)
        o.matrix_world = Kit._m(at, turn) @ Matrix.Translation((0, 0, -deep))
        o.data.materials.append(mat(c, glow=0.9 if not deep else 0.0))


k = Kit()
SURFACES.update({"70b054": "grass"})
k.box((0, 60, -0.6), (500, 500, 1), "62c43a", bevel=0)
k.box((0, 0, -0.3), (90, 66, 1), "e2d6b8", bevel=0)
prop = {name: once(draw) for name, draw in home()[0]}
for x in range(-45, 46, 10):
    prop["WALL"](k.sub((x, 33, 0.2), scale=1.2))
for s in (-1, 1):
    prop["TOWER"](k.sub((s * 27, 32, 0), scale=1.9))
for x in range(-90, 91, 13):
    prop["TREE"](k.sub((x + rng.uniform(-3, 3), 52 + rng.uniform(0, 14), 0), (0, 0, rng.uniform(0, 360)), rng.uniform(1.8, 2.7)))
once(dict(machines()[0])["BUBBLE TUBE"])(k.sub((-1.5, 21, 0.2) if not ICON else (0, 15, 0.2), scale=1.75 if not ICON else 2.2))

# the crowd: the same person again and again, with a few mutations among them
UP = ((-160, 24), (-20, 14))
MOVES = [((-165, 20), (25, 14)), ((30, 12), (-160, 22)), ((-150, 34), (-155, 34)), ((-40, 12), (40, 12))]
def one(i, **kw):
    return once(lambda k: star(k, arms=MOVES[i], legs=((22, -22), (-22, 22))[i % 2], mood=("shout", "grin")[i % 2], held=(-1 if i in (0, 2) else 1, blade), **kw))
crowd = [one(i) for i in range(4)]
gold = one(0, shirt="ffc21f", skin="ffd84a", hair="d99a10", pants="c98a10", glow=0.12)
slime = one(1, shirt="35d84e", skin="7dff7a", hair="1f9a38", pants="1f9a38", glow=0.12)
lava = one(2, shirt="ff5a1e", skin="ff8a2b", hair="4a1a14", pants="4a1a14", glow=0.2)
galaxy = one(3, shirt="8b3dff", skin="b77bff", hair="3b1a80", pants="3b1a80", glow=0.12)
special = {(0, 1): gold, (0, 3): slime, (1, 2): lava, (1, 5): galaxy, (2, 1): slime, (2, 4): gold, (3, 3): galaxy, (3, 6): lava}


def stand(row, i, x, y, z, scale):
    special.get((row, i), crowd[(i * 3 + row) % 4])(k.sub((x, y, z), (0, 0, -x * 0.9), scale))


if ICON:
    for row in range(3):
        for i in range(6):
            x = (i - 2.5) * 5.4 + (row % 2) * 2.7
            if abs(x) > 3.4:
                stand(row, i, x, 4 + row * 5, 0.2 + row * 1.6, 1.3)
    star(k.sub((0, -6.4, -6.5), (0, 0, 7), 2.1), arms=((-150, 22), (-158, 24)), look=(0.05, 0), head=(5, -6, 0))
else:
    # the army fills the right side; each row stands a step higher, so that every face shows
    for row in range(9):
        for i in range(7 + row):
            x = 1.6 + row * 0.35 + i * 3.7 + (row % 2) * 1.8 + rng.uniform(-0.25, 0.25)
            stand(row, i, x, 0.5 + row * 4.4, -1.2 + row * 1.75, 1.0)
        k.box((40, 0.5 + row * 4.4, -1.4 + row * 1.75 - 8), (80, 4.4, 16), ("e2d6b8", "d3c5a2")[row % 2], bevel=0)
    star(k.sub((-5.3, -4.6, -3.1), (0, 3, 14), 1.72), arms=((-150, 22), (-156, 24)), look=(0.16, 0.02), head=(4, -6, 0))
    words("x1", (-7.6, 2, 13.0), 4.2, "ffffff", turn=(84, 0, 6))
    words("x100", (6.2, 0, 12.2), 4.4, "ffe02e", turn=(84, 0, -4))


def light(kind, at, power, color, size, turn=(0, 0, 0)):
    data = bpy.data.lights.new("light", kind)
    data.energy, data.color = power, color
    if kind == "SUN":
        data.angle = size
    elif kind == "AREA":
        data.size = size
    else:
        data.shadow_soft_size = size
    o = bpy.data.objects.new("light", data)
    o.location, o.rotation_euler = at, [R(a) for a in turn]
    bpy.context.scene.collection.objects.link(o)
    return o


light("SUN", (0, 0, 0), 4.2, (1, 0.95, 0.86), 0.03, (48, 10, -34))
fill = light("AREA", (0, -18, 9), 600, (1, 1, 1), 9)
fill.rotation_euler = (Vector((0, 0, 4)) - fill.location).to_track_quat("-Z", "Y").to_euler()
light("POINT", (-1.5, 12, 8), 1500, (0.3, 1, 0.55), 3)
scene = bpy.context.scene
world = bpy.data.worlds.new("w")
scene.world = world
world.use_nodes = True
t = world.node_tree
bg = next(n for n in t.nodes if n.type == "BACKGROUND")
coord, sep, ramp = t.nodes.new("ShaderNodeTexCoord"), t.nodes.new("ShaderNodeSeparateXYZ"), t.nodes.new("ShaderNodeValToRGB")
t.links.new(coord.outputs["Generated"], sep.inputs[0])
t.links.new(sep.outputs["Z"], ramp.inputs[0])
t.links.new(ramp.outputs[0], bg.inputs[0])
ramp.color_ramp.elements[0].color = (*lin("baecff"), 1)
ramp.color_ramp.elements[1].color = (*lin("0070f6"), 1)
ramp.color_ramp.elements[1].position = 0.42
bg.inputs[1].default_value = 0.95
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.lens, cam.data.clip_end = (30, 2000) if ICON else (24, 2000)
cam.location = (0, -17, 6.6) if ICON else (0, -15.5, 7)
aim = Vector((0, 8, 7.2)) if ICON else Vector((0, 10, 7.9))
cam.rotation_euler = (aim - cam.location).to_track_quat("-Z", "Y").to_euler()
scene.render.engine = "CYCLES"
scene.cycles.samples = 24 if WIDTH < 1000 else 64
scene.cycles.use_denoising = True
import addon_utils
addon_utils.enable("cycles")
prefs = bpy.context.preferences.addons["cycles"].preferences
for kind in ("OPTIX", "CUDA"):
    try:
        prefs.compute_device_type = kind
        prefs.get_devices()
        for d in prefs.devices:
            d.use = d.type == kind
        scene.cycles.device = "GPU"
        break
    except Exception:
        pass
scene.view_settings.view_transform = "Standard"
scene.render.resolution_x, scene.render.resolution_y = WIDTH, WIDTH if ICON else WIDTH * 9 // 16
scene.render.filepath = os.path.join(OUT, WHAT + ("" if WIDTH >= 1000 else "-draft") + ".png")
bpy.ops.render.render(write_still=True)
print("RENDERED", WHAT, scene.cycles.device)
