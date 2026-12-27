"""Six fighting styles to pick three from, each with its own hero, camera, place and kind of attack:
options/.map/style-<name>.png, shown on options/plan/index.html.

  blender --background --factory-startup --python art/styles.py -- sword|giant|wizard|army|robot|dragon
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
STYLE = sys.argv[sys.argv.index("--") + 1]
sys.argv = [sys.argv[0], "--", "home"]
source = open(os.path.join(HERE, "sheets.py"), encoding="utf8").read()
__file__ = os.path.join(HERE, "sheets.py")
exec(source.split("# --- picture")[0])
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(11)
k = Kit()
scene = bpy.context.scene


def once(draw):
    """Draws something one time as a single mesh; returns stamp(x, y, z, rot, scale) to place copies."""
    before = set(bpy.data.objects)
    draw(Kit())
    parts = [o for o in bpy.data.objects if o not in before]
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    done = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    mesh = done.data
    bpy.data.objects.remove(done)

    def stamp(x, y, z=0, rot=(0, 0, 0), scale=1):
        o = bpy.data.objects.new("copy", mesh)
        o.matrix_world = Matrix.Translation((x, y, z)) @ Kit._m((0, 0, 0), rot) @ Matrix.Scale(scale, 4)
        scene.collection.objects.link(o)
    return stamp


def foe(p, shirt="3d2a5e"):
    person(p, "6a4a98", shirt, "2c1f45", None, face=False, pose=(110, 80))
    for s in (-1, 1):
        p.box((s * 0.25, -0.63, 4.7), (0.3, 0.06, 0.2), "ff3c46", glow=4)


def spike(at, rot, length, wide, color, glow=3):
    k.sub(at, rot).cyl((0, 0, length / 2), wide, length, color, top=0.01, sides=6, bevel=0, glow=glow)


def arc(at, rot, radius, degrees, wide, color, glow):
    s = k.sub(at, rot)
    for i in range(40):
        t = (i + 0.5) / 40
        a = math.radians((t - 0.5) * degrees)
        s.box((math.sin(a) * radius, math.cos(a) * radius, 0), (radius * math.radians(degrees) / 40 * 1.3, wide * math.sin(math.pi * t) ** 0.7 + 0.03, 0.1), color, rot=(0, 0, -math.degrees(a)), bevel=0, glow=glow)


def rocks(x, y, spread, color, count, high=5):
    for _ in range(count):
        a, d, s = rng.uniform(0, 6.28), rng.uniform(0.3, 1) * spread, rng.uniform(0.4, 1.8)
        k.box((x + math.cos(a) * d, y + math.sin(a) * d, rng.uniform(0, high)), (s, s * 0.8, s * 0.7), color, rot=(rng.uniform(0, 90), rng.uniform(0, 90), 0), bevel=0.05)


def puffs(x, y, z, spread, color, count, size, flat=0.5):
    for _ in range(count):
        s = rng.uniform(0.5, 1) * size
        k.ball((x + rng.uniform(-1, 1) * spread, y + rng.uniform(-1, 1) * spread, z + rng.uniform(0, 1) * spread * flat), s, color, rough=1)


if STYLE == "sword":  # seen from the side, in falling blossom: one cut goes across the whole picture
    sky, eye, aim, lens, sun = ("ff9cc4", "fff2f7"), (0, -34, 5), (0, 0, 7.5), 34, (55, 20)
    k.box((0, 40, -0.5), (300, 200, 1), "8fd46a", bevel=0)
    tree = once(lambda p: (p.cyl((0, 0, 5), 1.1, 10, "6a4630"), [p.ball(q, r, "ffa6cd") for q, r in (((0, 0, 13), 11), ((5, 1, 11), 8), ((-5, -1, 11), 8), ((1, 2, 17), 7))]))
    for x, y, s in ((-34, 26, 1.5), (-17, 34, 1.7), (3, 38, 1.5), (22, 32, 1.8), (38, 24, 1.5)):
        tree(x, y, 0, (0, 0, x * 7), s)
    h = k.sub((-9.5, 0, 3.6), (0, 22, 78), 1.25)
    person(h, shirt="f7f7fb", pants="c8283c", pose=(-120, 50))
    h.box((0, 0, 4.0), (2.2, 1.2, 0.5), "e0283c", bevel=0.1)
    for i in range(7):
        h.box((0.4, 1 + i * 0.85, 4.1 + math.sin(i * 1.1) * 0.35), (0.9 - i * 0.07, 0.95, 0.16), "e0283c", rot=(math.cos(i * 1.1) * 22, 0, 0), bevel=0.02)
    sword(hand(h, -1, 120).sub(scale=1.9), "ffffff", glow=2)
    arc((2, -1, -5), (90, 0, 0), 15, 128, 3.8, "ff5c9d", 2)
    arc((2, -1.4, -5), (90, 0, 0), 15.6, 122, 1.4, "ffffff", 6)
    man = once(foe)
    for x, z, r in ((6, 0.4, 35), (10.5, 2.4, 65), (14, 0.3, 95), (8.6, 6.4, 120)):
        man(x, 2, z, (r * 0.3, r, -70), 1.1)
    for _ in range(170):
        s = rng.uniform(0.2, 0.5)
        k.box((rng.uniform(-22, 22), rng.uniform(-12, 14), rng.uniform(0, 19)), (s, s * 0.7, 0.05), rng.choice(("ff8fbd", "ffd0e4", "ffffff")), rot=(rng.uniform(0, 180), rng.uniform(0, 180), 0), bevel=0)
elif STYLE == "giant":  # you grow as tall as a castle; seen from the ground, by the enemies
    sky, eye, aim, lens, sun = ("2f8fff", "d6f2ff"), (6, -27, 1.6), (-1, 4, 13), 20, (40, 40)
    k.box((0, 60, -0.5), (400, 300, 1), "caa06a", bevel=0)
    for x, y, s in ((-50, 90, 34), (-20, 110, 26), (35, 95, 40), (65, 80, 24)):
        k.cyl((x, y, s / 2), s * 0.8, s, "d08a5a", top=s * 0.5, sides=7, bevel=0)
    g = k.sub((0, 14, -0.5), (0, 0, 8), 5.6)
    person(g, pose=(24, 118), mouth="flat")
    for s in (-1, 1):
        g.box((s * 1.5, 0, 4.05), (1.2, 1.2, 0.5), "ffc53a", bevel=0.12)
    g.box((0, -0.55, 2.15), (2.1, 0.12, 0.4), "ffc53a", bevel=0.05)
    man = once(foe)
    for x, y, z in ((-11, -7, 6), (-6, -11, 2.5), (9, -8, 7), (13, -3, 11), (-15, 0, 11), (3, -14, 0.8), (12, -13, 2)):
        man(x, y, z, (rng.uniform(-90, 90), rng.uniform(-90, 90), rng.uniform(0, 360)), 1)
    for r, w in ((9, 0.5), (14, 0.35)):
        k.ring((2.8, 0, 0.3), r, w, "fff0b0", glow=2)
    puffs(3, 0, 0, 9, "f2dcb4", 60, 4.4, 0.25)
    rocks(2, -3, 14, "9a6e44", 60, 12)
    puffs(-30, 80, 60, 40, "ffffff", 16, 20, 0.2)
elif STYLE == "wizard":  # seen from above: you float over a drawn circle and stars fall round you
    sky, eye, aim, lens, sun = ("140a34", "3a1c74"), (0, -21, 33), (0, 1, 0), 26, (20, 10)
    k.box((0, 0, -0.5), (300, 300, 1), "2a1a58", bevel=0)
    for r, t in ((16, 0.28), (14.6, 0.14), (8, 0.2)):
        k.ring((0, 0, 0.15), r, t, "8df3ff", glow=5)
    for i in range(6):
        a = i * math.pi / 3
        k.box((math.cos(a + 1.047) * 7.3, math.sin(a + 1.047) * 7.3, 0.12), (25.2, 0.22, 0.1), "c58bff", rot=(0, 0, math.degrees(a) + 150), bevel=0, glow=5)
        k.ring((math.cos(a) * 11.4, math.sin(a) * 11.4, 0.15), 1.9, 0.14, "ffd9ff", glow=5)
    h = k.sub((0, 0, 5), (12, 0, 0), 1.7)
    person(h, shirt="5a35d6", pants="5a35d6", pose=(150, 150))
    h.cyl((0, 0.1, 1.2), 2.1, 2.8, "5a35d6", top=1, bevel=0.05)
    h.cyl((0, 0, 5.2), 1.7, 0.16, "4322b8", bevel=0.04)
    h.cyl((0, 0.1, 6.4), 0.95, 2.5, "4322b8", top=0.05, bevel=0)
    h.cyl((0, 0, 5.4), 0.98, 0.3, "ffd24a", bevel=0.02, glow=1)
    h.box((-1.5, -1.6, 6.3), (0.22, 0.22, 4.6), "c99a5f", bevel=0.03)
    h.ball((-1.5, -1.6, 8.9), 0.95, "8df3ff", glow=7)
    man = once(foe)
    for i in range(11):
        a = i * 0.571 + 0.2
        d = rng.uniform(16, 21)
        x, y = math.cos(a) * d, math.sin(a) * d * 0.8
        man(x, y, 0, (0, 0, math.degrees(a) - 90 + 180), 1.25)
        if i % 2 == 0:  # a falling star over it
            c = rng.choice(("ffd24a", "ff8df0", "8df3ff"))
            k.ball((x, y, 4.5), 2.3, c, glow=5)
            spike((x, y, 4.5), (0, 24, 60), 13, 1.05, c, 3)
            k.ring((x, y, 0.2), 3.2, 0.2, c, glow=5)
    for _ in range(120):
        k.ball((rng.uniform(-34, 34), rng.uniform(-22, 30), rng.uniform(0.2, 9)), rng.uniform(0.1, 0.28), rng.choice(("ffffff", "ffd9ff", "8df3ff")), glow=6)
elif STYLE == "army":  # facing you: the hero points, and a wave made of hundreds of clones breaks over them
    sky, eye, aim, lens, sun = ("14b8a6", "eafff0"), (0, -25, 5), (0, 6, 11.5), 24, (50, -25)
    k.box((0, 60, -0.5), (400, 300, 1), "4fbf6a", bevel=0)
    clone = once(lambda p: person(p, pose=(150, 60)))
    clone2 = once(lambda p: person(p, "7dffb0", "38d98a", "1f9e74", "1f9e74", pose=(60, 160), eyes="ffffff"))
    for _ in range(620):
        u, v = rng.uniform(-1, 1), rng.random()
        a = v * 2.55  # the wave's back rises, its lip curls to the front
        r = 11 + 2.2 * math.sin(u * 5)
        y, z = 24 - math.sin(a) * r * 0.75 - v * 9, (1 - math.cos(a)) * r * 1.02
        (clone2 if rng.random() < 0.16 else clone)(u * 33, y + rng.uniform(-1, 1), z + rng.uniform(-1, 1), (rng.uniform(-40, 70) + math.degrees(a) * 0.45, rng.uniform(-50, 50), rng.uniform(-60, 60)), 1.15)
    h = k.sub((0, -9, 0), (0, 0, 0), 1.25)
    person(h, shirt="1d4fd8", pose=(98, -20))
    h.box((0, 0.75, 2.6), (2.5, 0.16, 4.2), "ffc53a", rot=(-14, 0, 0), bevel=0.04)
    h.box((0, 0, 4.12), (2.7, 1.3, 0.3), "ffc53a", bevel=0.08)
    for i in range(6):
        h.cyl((0.56 * math.cos(i * 1.047), 0.56 * math.sin(i * 1.047), 5.7), 0.17, 0.55, "ffd84a", top=0.01, sides=6, bevel=0, glow=0.5)
    h.cyl((0, 0, 5.4), 0.66, 0.3, "ffd84a", bevel=0.03, glow=0.4)
    puffs(0, 13, 0, 26, "ffffff", 46, 4.5, 0.1)
elif STYLE == "robot":  # a big suit from the front in a night city, rockets everywhere
    sky, eye, aim, lens, sun = ("06122a", "0f5a78"), (9, -26, 4), (0, 4, 8.6), 24, (50, -40)
    k.box((0, 60, -0.5), (400, 300, 1), "16283c", bevel=0)
    for i in range(-10, 11):
        k.box((i * 6, 40, 0.05), (0.16, 160, 0.1), "24d8e8", bevel=0, glow=2)
        k.box((0, i * 6 + 30, 0.05), (160, 0.16, 0.1), "24d8e8", bevel=0, glow=2)
    for x in range(-60, 61, 12):
        t = rng.uniform(18, 46)
        k.box((x, 62, t / 2), (9, 9, t), "10203a", bevel=0)
        for _ in range(9):
            k.box((x + rng.uniform(-3.4, 3.4), 57.4, rng.uniform(3, t - 2)), (1.1, 0.2, 1.1), rng.choice(("ffd35a", "24d8e8")), bevel=0, glow=2)
    m = k.sub((0, 4, 0), (0, 0, -14), 1.05)
    Y, D = "ffc21a", "2a2f3d"
    for s in (-1, 1):
        m.box((s * 2.6, 0, 3.4), (2.3, 2.6, 5), D, bevel=0.3)
        m.box((s * 2.6, -0.5, 1), (3.2, 4.4, 2), Y, bevel=0.35)
        m.box((s * 6.1, 0, 12), (3.6, 4, 3.6), Y, bevel=0.5)
        m.box((s * 6.3, -1.6, 8.4), (2.3, 2.5, 5), D, rot=(-30, 0, 0), bevel=0.3)
        m.box((s * 6.3, -4.4, 6.6), (3.2, 4.2, 3.2), Y, bevel=0.4)
        for a in range(4):
            m.cyl((s * 6.3 + (a % 2 - 0.5) * 1.3, -6.6, 6.6 + (a // 2 - 0.5) * 1.3), 0.45, 0.5, "24f0ff", rot=(90, 0, 0), glow=5)
        m.box((s * 4.3, 1.4, 16.2), (2.8, 3.2, 2.6), D, bevel=0.2)
        for a in range(3):
            m.cyl((s * 4.3 + (a - 1) * 0.85, -0.3, 16.2), 0.34, 0.3, "ff5a2a", rot=(90, 0, 0), glow=4)
    m.box((0, 0, 9.8), (7.4, 4.6, 6.8), Y, bevel=0.7)
    m.box((0, 0, 5.9), (4, 3, 1.8), D, bevel=0.3)
    m.box((0, -2.3, 10.4), (4.6, 0.5, 4.2), "123a4a", bevel=0.3)
    person(m.sub((0, -2.5, 7.4), scale=0.86), pose=(20, -20))  # you, in the seat
    m.box((0, -2.9, 8), (5, 0.6, 1.2), D, bevel=0.2)
    for i in range(9):
        a = -70 + i * 17.5
        x, z = math.sin(math.radians(a)) * 15, 12 + math.cos(math.radians(a)) * 7
        c = k.sub((x * 1.12, 9, z + 2.5), (0, a, 0))
        c.cyl((0, 0, 0), 0.5, 2.6, "f4f4f4", bevel=0.05)
        c.cyl((0, 0, 1.8), 0.5, 1.1, "ff3c3c", top=0.02, bevel=0)
        c.cyl((0, 0, -2.4), 0.02, 2.4, "ffb02e", top=0.5, bevel=0, glow=6)
        for j in range(5):
            c.ball((0, 0, -4.2 - j * 1.1), 0.9 + j * 0.22, "dfe8f2", rough=1)
    for x, y, s in ((-15, 14, 7), (17, 16, 8), (-20, 26, 9)):
        for _ in range(9):
            k.ball((x + rng.uniform(-1, 1) * s * 0.5, y, rng.uniform(0, s)), rng.uniform(0.3, 0.7) * s, rng.choice(("ff7a1e", "ffd23a", "ff4a1e")), glow=2)
    man = once(foe)
    for x, y, z in ((-12, 3, 6), (13, 2, 8), (-9, -8, 0.4), (12, -7, 1)):
        man(x, y, z, (rng.uniform(-90, 90), rng.uniform(-90, 90), 0))
else:  # up in the sky, riding: seen flying past
    sky, eye, aim, lens, sun = ("1f7be0", "ffe6b8"), (8, -40, 10), (4.5, 0, 10), 25, (50, 30)
    puffs(0, 48, -14, 42, "ffffff", 70, 17, 0.06)
    puffs(0, 120, -10, 70, "ffe9d0", 60, 26, 0.08)
    pts = [(-24 + i * 0.36, math.sin(i * 0.07) * 3, 8 + math.sin(i * 0.085) * 4.2) for i in range(118)]
    for i, p in enumerate(pts):
        t = i / 117
        w = 1 + 3.8 * math.sin(math.pi * min(1, 0.05 + t * 0.72))
        k.ball(p, w, "19b38a" if i % 4 < 2 else "2fd3a2", rough=0.35)
        k.ball((p[0], p[1] - 0.15, p[2] - w * 0.22), w * 0.86, "ffe9a6", rough=0.5)
        if i % 5 == 0:
            k.cyl((p[0], p[1], p[2] + w * 0.6), w * 0.22, w * 0.8, "ff8a2a", top=0.01, sides=5, bevel=0)
    hx, hy, hz = pts[-1]
    d = k.sub((hx + 1.6, hy, hz + 0.6), (0, 0, 90), 1.5)  # its front (-Y) turned to +X
    d.box((0, 0, 0.3), (2.8, 3.2, 2), "19b38a", bevel=0.5)
    d.box((0, -2.4, 0.3), (2, 2.8, 1.1), "2fd3a2", bevel=0.35)
    d.box((0, -2, -0.9), (1.7, 2.7, 0.5), "19b38a", rot=(20, 0, 0), bevel=0.1)
    for s in (-1, 1):
        d.box((s * 1.3, -0.9, 0.9), (0.3, 0.8, 0.8), "ffffff", bevel=0.1)
        d.box((s * 1.42, -1.1, 0.9), (0.2, 0.36, 0.5), "20242e", bevel=0.04)
        d.cyl((s * 0.9, 1.5, 2.2), 0.36, 3.2, "ffc53a", rot=(-50, s * 16, 0), top=0.03, bevel=0)
        for y in (-3.4, -2.6, -1.8):
            d.cyl((s * 0.85, y, -0.4), 0.16, 0.6, "ffffff", rot=(180, 0, 0), top=0.01, bevel=0)
    for s, lift in ((-1, 58), (1, 40)):  # wings
        for f in range(4):
            wing = k.sub((1, s * 1.3, 11.5), (0, 0, 0)).sub(rot=(s * lift, 0, 0)).sub(rot=(0, 0, -s * (f * 16 - 14)))
            wing.box((0, s * 6.4, 0), (4.4, 12.5 - f * 1.6, 0.25), "ff9a3a" if f % 2 else "ffb84a", bevel=0.1)
            wing.box((2, s * 6.4, 0), (0.5, 12.8 - f * 1.6, 0.6), "19b38a", bevel=0.1)
    h = k.sub((8.5, 0, 12.6), (0, 0, 90), 1.15)
    person(h, shirt="8a4a2a", pants="4a3426", pose=(80, 160))
    h.box((0, -0.55, 4.78), (1.3, 0.3, 0.4), "ffc53a", bevel=0.06)
    for i in range(16):  # breath
        s = 1 + i * 0.32
        k.ball((hx + 8.5 + i * 1.0, hy - 0.5, hz - 0.4 - i * 0.42), s, ("ffffff", "9ff4ff", "3ac8ff")[i % 3], glow=2.5)
    for x, z in ((-3, 17), (15, 17), (-17, 16)):
        a = (x, 6, z + 3)
        for _ in range(6):
            b = (a[0] + rng.uniform(-2, 2.4), 6, a[2] - rng.uniform(1.6, 3))
            v = Vector(b) - Vector(a)
            k.sub(a, (0, math.degrees(math.atan2(v.x, v.z)), 0)).box((0, 0, v.length / 2), (0.35, 0.2, v.length + 0.2), "fff6b0", bevel=0, glow=7)
            a = b

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
cam.location, cam.data.lens = eye, lens
cam.rotation_euler = (Vector(aim) - cam.location).to_track_quat("-Z", "Y").to_euler()
scene.camera = cam
lamp = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
lamp.data.energy, lamp.data.angle = 3, 0.05
lamp.rotation_euler = (math.radians(sun[0]), 0, math.radians(sun[1]))
scene.collection.objects.link(lamp)
world = scene.world = bpy.data.worlds.new("w")
world.use_nodes = True
t = world.node_tree
bg = next(n for n in t.nodes if n.type == "BACKGROUND")
coord, split, ramp = t.nodes.new("ShaderNodeTexCoord"), t.nodes.new("ShaderNodeSeparateXYZ"), t.nodes.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[0].position = (*lin(sky[1]), 1), 0.02
ramp.color_ramp.elements[1].color, ramp.color_ramp.elements[1].position = (*lin(sky[0]), 1), 0.5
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
scene.render.filepath = os.path.join(os.path.dirname(HERE), "options", ".map", "style-" + STYLE + ".png")
bpy.ops.render.render(write_still=True)
