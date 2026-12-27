"""Three designs for the world map, seen from above: options/.map/<name>.png, shown with
labels on options/plan/index.html. Label positions are written beside each picture.

  blender --background --factory-startup --python art/maps.py -- rings|steps|islands
"""
import bpy, bmesh, sys, os, math, random, json
import numpy as np
from mathutils import Matrix, Vector
from bpy_extras.object_utils import world_to_camera_view

NAME = sys.argv[sys.argv.index("--") + 1]
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "options", ".map")
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(4)
SIZE, N = (1900, 530) if NAME == "rings" else (1500, 420)
axis = np.linspace(-SIZE / 2, SIZE / 2, N)
X, Y = np.meshgrid(axis, axis, indexing="ij")  # +Y is away from the camera


def noise(size, seed, octaves=3):
    total, amp, out = 0, 1, np.zeros((N, N))
    for o in range(octaves):
        cells = int(SIZE / size * 2 ** o) + 3
        g = np.random.default_rng(seed * 10 + o).uniform(-1, 1, (cells, cells))
        u, v = (X / SIZE + 0.5) * (cells - 2), (Y / SIZE + 0.5) * (cells - 2)
        i, j = np.floor(u).astype(int), np.floor(v).astype(int)
        a, b = u - i, v - j
        a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
        out += amp * ((g[i, j] * (1 - a) + g[i + 1, j] * a) * (1 - b) + (g[i, j + 1] * (1 - a) + g[i + 1, j + 1] * a) * b)
        total += amp
        amp *= 0.5
    return out / total


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# land: 0 meadow, 1 autumn, 2 canyon, 3 snow, 4 lava, 5 blossom
TOP = ["6cc04a", "e8963c", "eab676", "f0f6ff", "4a4250", "f3a6cf"]
SIDE = ["8d8a92", "9a7a62", "c96a45", "8fc0e6", "3a323e", "a08aa8"]
LEVEL = ["58c86e", "ffd23e", "ff8a1f", "4fb4ff", "e8323f"]


def lin(h):
    return [((int(h[i:i + 2], 16) / 255 + 0.055) / 1.055) ** 2.4 if int(h[i:i + 2], 16) > 10 else 0 for i in (0, 2, 4)]


h = np.zeros((N, N))
land = np.zeros((N, N), int)
bridges, homes, camps, boss, zones = [], [], [], None, []
R = np.hypot(X, Y)
T = np.degrees(np.arctan2(Y, X)) % 360
if NAME == "rings":
    r = R + noise(260, 1) * 70
    land[:] = 0
    land[r < 455] = np.where((T[r < 455] > 200) | (T[r < 455] < 20), 2, 1)
    land[r < 285] = 3
    land[r < 145] = 4
    h = 8 + noise(170, 2) * 16 + (land == 2) * smooth(0, 0.12, noise(110, 3)) * 26 + (land == 3) * (12 + np.abs(noise(90, 4)) * 60)
    for ring, tall, gaps in ((455, 62, (20, 95, 160, 235, 300)), (285, 88, (55, 190, 280)), (148, 62, (265,))):
        wall = np.exp(-((r - ring) / 20) ** 2) * (tall + noise(50, 5) * 26)
        for gap in gaps:  # the passes
            off = np.abs((T - gap + 180) % 360 - 180) * math.pi / 180 * ring
            wall *= smooth(16, 44, off)
        h += wall
    h = np.where(r < 128, 14, h)
    edge = smooth(810, 885, R + noise(200, 6) * 60)  # a wide outer meadow: homes need room
    homes = [(-690, -190), (-400, -590), (130, -700), (600, -400), (710, 130), (-620, 330)]
    camps = [(1, -530, -370), (1, -130, -600), (1, 370, -540), (1, 640, -130), (1, -700, 70), (1, 500, 480), (1, -400, 580), (1, 70, 660),
             (2, -330, -170), (2, 100, -370), (2, 380, -60), (2, -360, 130), (3, -110, -350), (3, 290, -240), (3, 220, 300), (3, -160, 350),
             (4, -190, -60), (4, 170, 110), (4, 60, -215)]
    boss = (0, 0)
    zones = [(1, -300, -640), (2, 420, 160), (3, 330, -160), (4, -60, 215)]
elif NAME == "steps":
    n = noise(300, 11) * 0.10 + noise(110, 12) * 0.035
    up = (Y + 640) / 1280 + n - np.abs(X) / 4200
    height, ramps = np.zeros((N, N)), np.zeros((N, N))
    for step, (at, rise) in enumerate(((0.27, 62), (0.47, 70), (0.66, 78), (0.84, 95))):
        ramp = np.ones((N, N)) * 0.012
        for x in ((-330, 210), (-60, 400), (-280, 170), (40,))[step]:  # wide ramps up
            near = np.exp(-((X - x) / 40) ** 4)
            ramp = np.maximum(ramp, 0.15 * near)
            ramps = np.maximum(ramps, near * (np.abs(up - at) < 0.085))
        height += smooth(0, 1, (up - at) / ramp + 0.5) * rise
        land[up > at] = (1, 2, 3, 4)[step]
    h = 7 + height + noise(150, 13) * 8
    edge = smooth(600, 690, np.maximum(R * 0.98, np.abs(X)) + noise(180, 14) * 50)
    homes = [(-470, -330), (-210, -460), (70, -350), (330, -480), (520, -290), (-560, -170)]
    camps = [(1, -330, -400), (1, -90, -540), (1, 200, -400), (1, 440, -400), (1, -60, -330), (1, 610, -190),
             (2, -400, -120), (2, -120, -170), (2, 130, -120), (2, 420, -90), (2, 560, 0), (3, -440, 90), (3, -160, 100), (3, 150, 90), (3, 380, 130),
             (4, -290, 320), (4, 20, 300), (4, 270, 330)]
    boss = (0, 530)
    zones = [(1, -640, -330), (2, -560, -60), (3, 560, 170), (4, -430, 310)]
else:
    ISLES = [(-190, -390, 300, 0, 1), (430, -330, 215, 5, 1), (-520, 20, 165, 1, 2), (150, -20, 205, 2, 3), (560, 110, 150, 1, 2), (-250, 330, 205, 3, 4), (290, 400, 180, 4, 5)]
    h[:] = -20
    wob = noise(150, 21) * 46
    for x, y, rad, kind, level in ISLES:
        d = np.hypot(X - x, Y - y) + wob
        body = (1 - smooth(rad - 34, rad + 4, d)) * 48
        tall = {0: 6, 1: 14, 2: 24, 3: 46, 4: 20, 5: 9}[kind]
        body += (1 - smooth(rad * 0.45, rad * 0.95, d)) * tall * (0.6 + noise(90, 22 + kind))
        if kind == 4:
            body += np.exp(-((d - 92) / 24) ** 2) * 78 * smooth(18, 46, np.where(Y < y, np.abs(X - x + 20), 99))
        up = body - 20 > h
        h = np.where(up, body - 20, h)
        land = np.where(up & (d < rad + 10), kind, land)
    edge = np.zeros((N, N))
    homes = [(-330, -300), (-110, -500), (-60, -260), (-330, -490), (370, -240), (500, -430)]
    camps = [(1, -220, -390), (1, 20, -400), (1, -430, -390), (1, 360, -370), (1, 530, -300), (2, -560, 70), (2, -480, -50), (2, 600, 150), (2, 520, 70),
             (3, 70, 40), (3, 240, 20), (3, 150, -110), (4, -330, 340), (4, -180, 270), (4, -210, 410)]
    boss = (290, 400)
    bridges = [((60, -330), (250, -330)), ((-400, -190), (-470, -90)), ((-20, -190), (60, -140)), ((330, 20), (430, 70)), ((-390, 100), (-330, 190)), ((40, 130), (-90, 230)), ((230, 160), (270, 240))]
    zones = [(1, -190, -640), (1, 520, -520), (2, -660, 30), (3, 240, -160), (2, 670, 60), (4, -330, 490)]
h = h * (1 - edge) - 22 * edge
used = np.zeros((N, N))
spots = {}


def at(x, y):
    i, j = [int(np.clip((v / SIZE + 0.5) * (N - 1), 0, N - 1)) for v in (x, y)]
    return i, j


for kind, list_, rad in (("home", homes, 38), ("camp", [c[1:] for c in camps], 30), ("boss", [boss], 46)):
    for x, y in list_:
        i, j = at(x, y)
        z = max(6, float(np.median(h[max(0, i - 5):i + 6, max(0, j - 5):j + 6])))
        w = 1 - smooth(rad, rad + 26, np.hypot(X - x, Y - y))
        h = h + (z - h) * w
        used = np.maximum(used, w)
        spots[(x, y)] = z
# paths: every camp to its nearest lower neighbour, drawn as colour only
path = np.zeros((N, N))
nodes = [(0, *p) for p in homes] + camps + [(5, *boss)]
wx, wy = X + noise(90, 31) * 16, Y + noise(90, 32) * 16
for n_, x, y in nodes[1:]:
    near = sorted((abs(n_ - m) * 90 + math.hypot(x - a, y - b), a, b) for m, a, b in nodes if (a, b) != (x, y) and m <= n_)
    for _, a, b in near[:1]:
        dx, dy = a - x, b - y
        t = np.clip(((wx - x) * dx + (wy - y) * dy) / (dx * dx + dy * dy), 0, 1)
        path = np.maximum(path, 1 - smooth(5, 9, np.hypot(wx - x - dx * t, wy - y - dy * t)))

if NAME == "steps":
    path = np.maximum(path, ramps)

gx, gy = np.gradient(h, SIZE / N)
slope = np.hypot(gx, gy)
top, side = np.array([lin(c) for c in TOP]), np.array([lin(c) for c in SIDE])
steep = smooth(0.75, 1.15, slope)[..., None]
tint = 1 + noise(40, 33)[..., None] * 0.14
color = top[land] * tint * (1 - steep) + side[land] * steep
dirt = np.array(lin("d9b98a"))
flat = (path * (1 - steep[..., 0]))[..., None]
color = color * (1 - flat * 0.85) + dirt * flat * 0.85
sand = (1 - smooth(1, 5, h))[..., None]
color = color * (1 - sand) + np.array(lin("f1dca4")) * sand
glow = np.zeros((N, N))
lava = (land == 4) & (noise(60, 34) > 0.3) & (used < 0.2) & (slope < 0.8)
color[lava] = lin("ff6a1c")
glow[lava] = 1


def material(name, rough=0.85, glass=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nodes_, links = m.node_tree.nodes, m.node_tree.links
    bsdf = next(n for n in nodes_ if n.type == "BSDF_PRINCIPLED")
    a = nodes_.new("ShaderNodeVertexColor")
    a.layer_name = "Col"
    links.new(a.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(a.outputs["Color"], bsdf.inputs["Emission Color"])
    links.new(a.outputs["Alpha"], bsdf.inputs["Emission Strength"])
    bsdf.inputs["Roughness"].default_value = rough
    return m


MAT = material("paint")


def mesh(name, verts, faces, colors):  # colors: rgba for each vertex; a is how much it glows
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    layer = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    layer.data.foreach_set("color", np.asarray(colors, dtype=np.float32).ravel())
    me.materials.append(MAT)
    return me


def show(me, matrix=Matrix()):
    o = bpy.data.objects.new(me.name, me)
    o.matrix_world = matrix
    bpy.context.scene.collection.objects.link(o)
    return o


idx = np.arange(N * N).reshape(N, N)
faces = np.stack([idx[:-1, :-1], idx[1:, :-1], idx[1:, 1:], idx[:-1, 1:]], -1).reshape(-1, 4)
ground = mesh("ground", np.stack([X, Y, h], -1).reshape(-1, 3).tolist(), faces.tolist(), np.concatenate([color, glow[..., None] * 2.2], -1).reshape(-1, 4))
ground.shade_smooth()
show(ground)


class Build:
    """Boxes, cones and balls put into one mesh."""
    def __init__(self):
        self.v, self.f, self.c = [], [], []

    def add(self, make, matrix, tone, glow=0):
        bm = bmesh.new()
        make(bm)
        bm.transform(matrix)
        base = len(self.v)
        bm.verts.index_update()
        self.v += [tuple(v.co) for v in bm.verts]
        self.f += [[base + v.index for v in f.verts] for f in bm.faces]
        self.c += [(*lin(tone), glow)] * len(bm.verts)
        bm.free()
        return self

    def box(self, at_, size, tone, glow=0, turn=0):
        return self.add(lambda b: bmesh.ops.create_cube(b, size=1), Matrix.Translation(at_) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Diagonal((*size, 1)), tone, glow)

    def cone(self, at_, r1, r2, tall, tone, glow=0, sides=10):
        return self.add(lambda b: bmesh.ops.create_cone(b, cap_ends=True, segments=sides, radius1=r1, radius2=r2, depth=tall), Matrix.Translation((at_[0], at_[1], at_[2] + tall / 2)), tone, glow)

    def ball(self, at_, r, tone, glow=0):
        return self.add(lambda b: bmesh.ops.create_icosphere(b, subdivisions=2, radius=r), Matrix.Translation(at_), tone, glow)

    def done(self, name):
        return mesh(name, self.v, self.f, self.c)


def base(team):
    b = Build().box((0, 0, 1), (62, 62, 3), "d8cdb4")
    for s in (-1, 1):
        b.box((s * 31, 0, 8), (5, 62, 14), "a9aab6").box((s * 31, 0, 16), (7, 64, 3), team)
        for t in (-1, 1):
            b.cone((s * 31, t * 31, 0), 8, 8, 27, "b9bac6").cone((s * 31, t * 31, 27), 11, 0, 15, team)
    b.box((0, 31, 8), (62, 5, 14), "a9aab6").box((0, 31, 16), (64, 7, 3), team)
    for s in (-1, 1):
        b.box((s * 21, -31, 8), (20, 5, 14), "a9aab6").box((s * 21, -31, 16), (21, 7, 3), team)
    b.cone((0, 6, 2), 13, 13, 5, "2c3044").cone((0, 6, 7), 10, 10, 22, "7dffb0", 1.6).cone((0, 6, 29), 13, 11, 5, "2c3044").ball((0, 6, 38), 5, "7dffb0", 2)
    for x, y in ((-18, -6), (18, -6), (-18, 14), (18, 14)):
        b.box((x, y, 5), (8, 8, 7), "8e623c").box((x, y, 9.5), (10, 10, 2), team)
    return b.done("base")


def camp(level):
    tone = LEVEL[level - 1]
    b = Build().cone((0, 0, 0), 25, 25, 1.5, "b98f62", sides=20)
    if level < 3:
        for i in range(18):
            a = 0.7 + i * 5 / 17 - math.pi / 2
            b.cone((math.cos(a) * 25, math.sin(a) * 25, 0), 2.2, 0.4, 13, "7a5232", sides=6)
        for x, y in ((-10, 6), (10, 7), (0, 14))[: level + 1]:
            b.cone((x, y, 1), 8, 0, 13, tone, sides=4)
    else:
        dark = "6d6f80" if level == 3 else "565a78"
        for s in (-1, 1):
            b.box((s * 24, 0, 8), (5, 48, 16), dark)
            for t in (-1, 1):
                b.cone((s * 24, t * 24, 0), 7, 7, 24 + level * 2, dark).cone((s * 24, t * 24, 24 + level * 2), 9.5, 0, 13, tone)
        b.box((0, 24, 8), (48, 5, 16), dark).box((0, 6, 9), (18, 16, 18), dark).cone((0, 6, 18), 14, 0, 14, tone, sides=4)
    b.box((0, -4, 14), (1.4, 1.4, 28), "5a3c28").box((6, -4, 24), (11, 0.8, 7), tone, 0.3)
    return b.done("camp")


def lair():
    b = Build().cone((0, 0, 0), 42, 42, 2, "2c2632", sides=24)
    for i in range(8):
        a = i * math.pi / 4 + 0.39
        b.cone((math.cos(a) * 38, math.sin(a) * 38, 0), 7, 0, 38 + i % 3 * 12, "2c2632", sides=5)
    b.box((0, 10, 20), (36, 26, 40), "3c3448").cone((0, 10, 40), 26, 0, 32, "e8323f", 0.4, 4).box((0, -4, 12), (13, 3, 22), "ff7a2a", 3)
    for s in (-1, 1):
        b.cone((s * 24, 10, 0), 8, 8, 52, "3c3448").cone((s * 24, 10, 52), 11, 0, 20, "e8323f", 0.4)
    return b.done("lair")


TREES = [
    [Build().cone((0, 0, 0), 1.6, 1.3, 8, "7a5232", sides=6).ball((0, 0, 13), 7.5, "4fae3c").ball((4, 1, 10), 5, "63c24a").ball((-4, -1, 10.5), 5, "44a036")],
    [Build().cone((0, 0, 0), 1.6, 1.3, 9, "6a4630", sides=6).ball((0, 0, 14), 7.5, c).ball((4, 1, 11), 5, "f0a83c") for c in ("e2682c", "d2452f", "eda02e")],
    [Build().box((0, 0, 6), (3, 3, 13), "5fa05a").box((3.5, 0, 7), (5, 2.2, 2.2), "5fa05a").box((5, 0, 10), (2.2, 2.2, 6), "5fa05a"), Build().ball((0, 0, 1), 7, "cf7a4e")],
    [Build().cone((0, 0, 0), 1.5, 1.3, 4, "6a4630", sides=6).cone((0, 0, 4), 7.5, 1, 9, "3c8a78", sides=8).cone((0, 0, 10), 5.6, 0, 9, "f4f8ff", sides=8), Build().cone((0, 0, 0), 4, 0, 19, "9fdcff", 0.35, 5)],
    [Build().cone((0, 0, 0), 5, 0, 24, "332c38", sides=5), Build().cone((0, 0, 0), 4, 1, 12, "332c38", sides=5).ball((0, 0, 12), 2.4, "ff7a2a", 3)],
    [Build().cone((0, 0, 0), 1.8, 1.4, 10, "6a4630", sides=6).ball((0, 0, 16), 8.5, "ff9ccb").ball((5, 1, 12), 5.5, "ffc3e0").ball((-5, -1, 12.5), 5.5, "f884ba")],
]
TREES = [[b.done("tree") for b in group] for group in TREES]
wood = noise(120, 40)
placed = tries = 0
while placed < (1250 if NAME == "rings" else 950) and tries < 12000:
    tries += 1
    x, y = rng.uniform(-SIZE * 0.46, SIZE * 0.46), rng.uniform(-SIZE * 0.46, SIZE * 0.46)
    i, j = at(x, y)
    if h[i, j] > 5 and used[i, j] < 0.1 and path[i, j] < 0.05 and slope[i, j] < 0.7 and wood[i, j] > rng.uniform(-0.5, 0.35):
        placed += 1
        show(rng.choice(TREES[land[i, j]]), Matrix.Translation((x, y, h[i, j] - 0.6)) @ Matrix.Rotation(rng.uniform(0, 6), 4, "Z") @ Matrix.Scale(rng.uniform(1.1, 1.9), 4))
TEAMS = ["eb504a", "ffa032", "fad746", "50c86e", "4696f5", "af69f0"]
for (x, y), team in zip(homes, TEAMS):
    show(base(team), Matrix.Translation((x, y, spots[(x, y)])) @ Matrix.Rotation(rng.uniform(-0.5, 0.5), 4, "Z") @ Matrix.Scale(1.15, 4))
made = {}
for level, x, y in camps:
    made.setdefault(level, camp(level))
    show(made[level], Matrix.Translation((x, y, spots[(x, y)])) @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, "Z") @ Matrix.Scale(1 + level * 0.07, 4))
show(lair(), Matrix.Translation((*boss, spots[boss])) @ Matrix.Scale(1.25, 4))
for a, b in bridges:
    za, zb = [max(12, float(h[at(*p)])) for p in (a, b)]
    p, q = Vector((*a, za)), Vector((*b, zb))
    d = q - p
    plank = Build().box((0, 0, 0), (d.length + 30, 24, 3), "a8733f")
    for s in (-1, 1):
        plank.box((0, s * 12, 5), (d.length + 30, 2, 3), "7a5232")
        for t in range(-3, 4):
            plank.box((t * d.length / 6, s * 12, -4), (3, 3, 22), "7a5232")
    show(plank.done("bridge"), Matrix.Translation((p + q) / 2) @ d.to_track_quat("X", "Z").to_matrix().to_4x4())
sea = show(Build().box((0, 0, -4), (9000, 9000, 6), "2fa6d8").done("sea"))

scene = bpy.context.scene
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
cam.data.lens, cam.data.clip_end = {"rings": 36, "steps": 33.5, "islands": 35}[NAME], 6000
cam.location = {"rings": (0, -1640, 1400), "steps": (0, -1500, 1000), "islands": (0, -1330, 1130)}[NAME]
aim = {"rings": Vector((0, -95, 0)), "steps": Vector((0, 0, 100)), "islands": Vector((0, -90, 0))}[NAME]
cam.rotation_euler = (aim - cam.location).to_track_quat("-Z", "Y").to_euler()
scene.camera = cam
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy, sun.data.angle, sun.data.color = 3.6, 0.03, (1, 0.95, 0.85)
sun.rotation_euler = (math.radians(42), math.radians(18), math.radians(35))
scene.collection.objects.link(sun)
world = scene.world = bpy.data.worlds.new("w")
world.use_nodes = True
back = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
back.inputs["Color"].default_value, back.inputs["Strength"].default_value = (0.42, 0.68, 1, 1), 0.75
for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = engine
        break
    except TypeError:
        pass
scene.render.resolution_x, scene.render.resolution_y = 1600, 900
scene.view_settings.view_transform = "Standard"
scene.render.filepath = os.path.join(OUT, NAME + ".png")
bpy.context.view_layer.update()


def seen(x, y, up):
    v = world_to_camera_view(scene, cam, Vector((x, y, float(h[at(x, y)]) + up)))
    return [round(v.x * 100, 2), round((1 - v.y) * 100, 2)]


json.dump({
    "homes": [seen(x, y, 60) for x, y in homes],
    "camps": [[level, *seen(x, y, 52)] for level, x, y in camps],
    "boss": seen(*boss, 120),
    "zones": [[level, *seen(x, y, 10)] for level, x, y in zones],
}, open(os.path.join(OUT, NAME + ".json"), "w"))
bpy.ops.render.render(write_still=True)
