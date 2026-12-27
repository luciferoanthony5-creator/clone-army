"""Pictures of the three finishing moves to pick from: options/.map/move-<name>.png, shown on the
plan page (options/plan/index.html).

  blender --background --factory-startup --python art/finishers.py -- blade|titan|mage|battle
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
MOVE = sys.argv[sys.argv.index("--") + 1]
sys.argv = [sys.argv[0], "--", "home"]
source = open(os.path.join(HERE, "sheets.py"), encoding="utf8").read()
__file__ = os.path.join(HERE, "sheets.py")
exec(source.split("# --- picture")[0])
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(6)
k = Kit()
LOOK = {
    "blade": dict(sky="ff7a3a", low="ffd08a", ground="7a4a3c", light="ffb070"),
    "titan": dict(sky="1d2f8f", low="5fb4ff", ground="34508a", light="8fc4ff"),
    "battle": dict(sky="2f9bff", low="c8efff", ground="6cc04a", light="fff0d0"),
    "mage": dict(sky="2a1458", low="e07ad8", ground="4a2f78", light="d3a0ff"),
}[MOVE]


def spikes(at, colors, count, short, long, wide, up=False, glow=3.0):
    """A burst: thin cones flying out of one point."""
    for i in range(count):
        a, b = rng.uniform(0, 360), rng.uniform(-10, 70 if up else 50)
        length = rng.uniform(short, long)
        s = k.sub(at, (0, 0, a)).sub(rot=(0, 90 - b, 0))
        s.cyl((0, 0, length * 0.62), rng.uniform(0.5, 1) * wide, length, rng.choice(colors), top=0.01, sides=6, bevel=0, glow=glow)


def rocks(at, spread, color, count):
    for _ in range(count):
        a, d = rng.uniform(0, 6.28), rng.uniform(0.3, 1) * spread
        s = rng.uniform(0.5, 1.9)
        k.box((at[0] + math.cos(a) * d, at[1] + math.sin(a) * d, abs(rng.gauss(0, 3.2)) + 0.3), (s, s * 0.8, s * 0.7), color, rot=(rng.uniform(0, 90), rng.uniform(0, 90), 0), bevel=0.05)


def crescent(at, rot, radius, arc, wide, color, glow):
    s = k.sub(at, rot)
    n = 26
    for i in range(n):
        t = (i + 0.5) / n
        a = math.radians((t - 0.5) * arc)
        w = wide * math.sin(math.pi * t) ** 0.8 + 0.03
        s.box((math.sin(a) * radius, math.cos(a) * radius, 0), (radius * math.radians(arc) / n * 1.25, w, 0.08), color, rot=(0, 0, -math.degrees(a)), bevel=0, glow=glow)


k.box((0, 60, -0.5), (400, 300, 1), LOOK["ground"], bevel=0)
for _ in range(70):  # low hills and cracks far off
    x, y = rng.uniform(-90, 90), rng.uniform(55, 130)
    s = rng.uniform(5, 15)
    k.ball((x, y, -1), (s * 2, s * 1.4, s * rng.uniform(0.4, 1.1)), LOOK["ground"])
hero = k.sub((-3.2, 0, 0), (0, 0, 172))
victims = [] if MOVE == "battle" else [(-6, 24), (-1.5, 27), (3, 24.5), (7, 28), (0.5, 21), (10, 23)]
for x, y in victims:
    v = k.sub((x, y, rng.uniform(0, 3.4)), (rng.uniform(-40, 25), rng.uniform(-30, 30), rng.uniform(-40, 40)))
    person(v, "5b3f86", "3d2a5e", "2c1f45", None, face=False, pose=(rng.uniform(60, 150), rng.uniform(60, 150)))
    for s in (-1, 1):
        v.box((s * 0.25, -0.63, 4.7), (0.3, 0.06, 0.2), "ff3c46", glow=4)

if MOVE == "battle":  # an ordinary fight, the picture behind the buttons
    person(hero, pose=(120, 30))
    sword(hand(hero, -1, 120).sub(scale=1.3), "ffffff", glow=1)
    for x, y in ((-12, 9), (-8.5, 13), (-14, 15), (5, 10), (9, 13), (12, 9)):
        c = k.sub((x, y, 0), (0, 0, rng.uniform(160, 195)))
        person(c, pose=(rng.uniform(40, 110), -25))
        sword(hand(c, -1, 80))
    for i in range(9):
        x = -14 + i * 3.6
        v = k.sub((x, 23 + (i % 3) * 3, 0), (0, 0, rng.uniform(-20, 20)), 1.7 if i == 4 else 1)
        person(v, "5b3f86", "c8324a" if i == 4 else "3d2a5e", "2c1f45", None, face=False, pose=(rng.uniform(40, 100), 20))
        sword(hand(v, -1, 80), "8a90a0", "3a3a48")
        for s in (-1, 1):
            v.box((s * 0.25, -0.63, 4.7), (0.3, 0.06, 0.2), "ff3c46", glow=4)
    spikes((-3, 18, 4), ("ffffff", "7fe0ff", "ffe066"), 20, 2, 6, 0.3)
    crescent((-3, 13, 4), (20, 14, 0), 6, 150, 1.6, "7fe0ff", 3)
    for i in range(16):
        x, y = rng.uniform(-60, 60), rng.uniform(42, 60)
        k.cyl((x, y, 3), 0.8, 6, "7a5232", sides=8)
        k.ball((x, y, 8.5), rng.uniform(7, 10), rng.choice(("4fae3c", "63c24a")))
    for x in (-13, 0, 13):  # the camp
        k.cyl((x, 38, 5), 1.8, 10, "7a5232", sides=10)
        k.cyl((x, 38, 11.5), 2.6, 4, "58c86e", top=0.02, sides=10)
    k.box((-6.5, 38, 3), (11, 1, 6), "8e623c")
    k.box((6.5, 38, 3), (11, 1, 6), "8e623c")
elif MOVE == "blade":
    person(hero, pose=(-150, 30))
    sword(hand(hero, -1, 150).sub(scale=1.5), "ffb066", glow=2.5)
    # the sky sword comes down among them
    big = k.sub((2, 26, 3), (-8, 24, 0))
    big.cyl((0, 0, 12), 0.2, 24, "3a0d08", top=3.4, sides=4, bevel=0)
    for s in (-1, 1):
        big.box((s * 1.4, -0.2, 14), (0.5, 3.6, 20), "ffcf5a", rot=(0, s * 7.5, 0), bevel=0, glow=5)
    big.box((0, -0.3, 15), (1.3, 4.2, 19), "ff4a14", bevel=0, glow=3)
    big.box((0, 0, 25), (11, 3, 1.8), "ffd35a", bevel=0.3, glow=1.5)
    big.box((0, 0, 30), (1.7, 1.7, 9), "5a1c14", bevel=0.2)
    spikes((2, 26, 1), ("ffffff", "ffd35a", "ff5a1e", "ff2a5e"), 54, 9, 26, 0.75, True)
    crescent((-1, 12, 5), (38, 14, 0), 13, 150, 3.2, "ff7ab0", 3)
    crescent((-1, 12, 5), (38, 14, 0), 13.2, 146, 1.1, "ffffff", 6)
    crescent((1, 14, 7), (30, -38, 10), 14, 140, 2.6, "ffb04a", 3)
    crescent((1, 14, 7), (30, -38, 10), 14.2, 136, 0.9, "ffffff", 6)
    rocks((2, 26), 15, "5a3a34", 46)
elif MOVE == "titan":
    person(hero, pose=(100, -30))
    kw = dict(see=0.62, glow=0.9, rough=0.1)
    giant = k.sub((-10, 17, -3), (0, 0, 150), 4.3)
    person(giant, "9fe4ff", "2f6bff", "2443d8", "5fb8ff", face=False, pose=(96, -40), kw=kw, bevel=0.05)
    for s in (-1, 1):
        giant.box((s * 0.24, -0.66, 4.72), (0.3, 0.06, 0.16), "ffffff", glow=8)
    spikes((3, 26, 6), ("ffffff", "8fe0ff", "3a7bff", "ff9a4a"), 56, 9, 27, 0.7)
    for r, t in ((7, 0.35), (12, 0.25), (17, 0.16)):
        k.ring((2, 24, 0.4), r, t, "bff0ff", glow=5)
    for _ in range(34):  # power rising from the ground
        x, y = rng.uniform(-24, 20), rng.uniform(6, 40)
        k.cyl((x, y, rng.uniform(2, 14)), 0.1, rng.uniform(3, 10), "6fc8ff", sides=6, bevel=0, glow=4)
    rocks((3, 25), 16, "4a5f94", 50)
else:
    person(hero, pose=(120, 125))
    hero.ball((0, -1.9, 5.6), 1.3, "ffffff", glow=6)
    hero.ring((0, -1.9, 5.6), 1.4, 0.09, "ff9bf5", rot=(60, 20, 0), glow=5)
    # a black sun with a bright ring
    k.ball((9, 62, 30), 21, "05030a")
    for r, t, c in ((11.2, 0.55, "fff0c0"), (12.8, 0.3, "ff9a5a"), (15, 0.2, "b06aff")):
        k.ring((9, 60, 30), r, t, c, rot=(90, 0, 0), glow=6)
    # the dragon: a long body winding out of the sun and round the enemies
    pts = []
    for i in range(150):
        t = i / 149
        a = t * 2.5 * math.pi + 2.6
        rad = 19 - 7 * t
        pts.append((math.cos(a) * rad + 3 - 6 * t, 27 + math.sin(a) * rad * 0.75, 21 - 15 * t + 3.5 * math.sin(t * 14)))
    for i, p in enumerate(pts):
        t = i / 149
        w = 1.0 + 3.0 * math.sin(math.pi * min(1, 0.06 + t * 0.62))
        k.ball(p, w, "1a1030" if i % 2 else "2c1a52", rough=0.25)
        if i % 3 == 0 and i < 147:
            k.cyl((p[0], p[1], p[2] + w * 0.55), w * 0.2, w * 0.9, "c06aff", top=0.01, sides=5, bevel=0, glow=3)
    hx, hy, hz = pts[-1]
    d = k.sub((hx, hy - 1, hz + 0.6), (0, 0, 35), 1.75)
    d.box((0, 0, 0.3), (2.6, 3, 1.7), "1a1030", bevel=0.4)
    d.box((0, -2.3, 0.2), (1.7, 2.7, 1), "2c1a52", bevel=0.3)
    d.box((0, -2, -0.85), (1.5, 2.6, 0.45), "1a1030", rot=(16, 0, 0), bevel=0.1)
    for s in (-1, 1):
        d.box((s * 0.95, -1.35, 0.85), (0.6, 0.5, 0.36), "6fe8ff", rot=(0, s * 20, 0), glow=9)
        d.cyl((s * 0.9, 1.6, 1.9), 0.32, 3.6, "e8c8ff", rot=(-50, s * 18, 0), top=0.02, bevel=0, glow=1)
        d.cyl((s * 1.6, 0.9, 0.4), 0.45, 2.6, "c06aff", rot=(-80, 0, s * 35), top=0.02, bevel=0, glow=3)
        for y in (-3.3, -2.6, -1.9):
            d.cyl((s * 0.65, y, -0.45), 0.13, 0.6, "ffffff", rot=(180, 0, 0), top=0.01, bevel=0)
    spikes((1, 25, 1), ("ffffff", "ff9bf5", "9a5aff", "6fe8ff"), 34, 6, 18, 0.5, True)
    rocks((2, 25), 15, "5a3c8a", 40)
    for _ in range(90):
        k.ball((rng.uniform(-45, 45), rng.uniform(35, 90), rng.uniform(8, 60)), rng.uniform(0.15, 0.4), "ffffff", glow=6)

scene = bpy.context.scene
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
cam.location = (-8.5, -15, 5.2)
cam.data.lens = {"blade": 19, "titan": 20, "mage": 25, "battle": 27}[MOVE]
cam.rotation_euler = (Vector({"blade": (0.5, 20, 15), "titan": (-1.5, 20, 11), "mage": (0.5, 20, 9.4), "battle": (-1, 20, 5.5)}[MOVE]) - cam.location).to_track_quat("-Z", "Y").to_euler()
scene.camera = cam


def light(kind, at, energy, color, **kw):
    o = bpy.data.objects.new("l", bpy.data.lights.new("l", kind))
    o.location, o.data.energy, o.data.color = at, energy, lin(color)
    for key, value in kw.items():
        setattr(o.data, key, value)
    scene.collection.objects.link(o)
    return o


sun = light("SUN", (0, 0, 0), 2.6, "ffffff", angle=0.05)
sun.rotation_euler = (math.radians(48), math.radians(-22), 0)
light("POINT", (2, 22, 9), 900 if MOVE == "battle" else 9000, LOOK["light"], shadow_soft_size=2)
light("POINT", (-7, 6, 9), 1800, LOOK["light"], shadow_soft_size=2)
world = scene.world = bpy.data.worlds.new("w")
world.use_nodes = True
t = world.node_tree
bg = next(n for n in t.nodes if n.type == "BACKGROUND")
coord, split, ramp = t.nodes.new("ShaderNodeTexCoord"), t.nodes.new("ShaderNodeSeparateXYZ"), t.nodes.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[0].position = (*lin(LOOK["low"]), 1), 0.02
ramp.color_ramp.elements[1].color, ramp.color_ramp.elements[1].position = (*lin(LOOK["sky"]), 1), 0.45
t.links.new(coord.outputs["Generated"], split.inputs["Vector"])
t.links.new(split.outputs["Z"], ramp.inputs["Fac"])
t.links.new(ramp.outputs["Color"], bg.inputs["Color"])
for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = engine
        break
    except TypeError:
        pass
scene.eevee.taa_render_samples = 24
scene.render.resolution_x, scene.render.resolution_y = 1280, 720
scene.view_settings.view_transform = "Standard"
scene.render.filepath = os.path.join(os.path.dirname(HERE), "options", ".map", "move-" + MOVE + ".png")
bpy.ops.render.render(write_still=True)
