"""Short films that prove the joints: a walk, then an attack. Run
blender --background --factory-startup --python art/models/films.py -- <film> <folder for the pictures> [which pictures, as start:stop:step]"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

FPS = 24
TAU = 2 * math.pi


def ease(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def blend(a, b, t):
    z = (0, 0, 0)
    return {k: tuple(x + (y - x) * t for x, y in zip(a.get(k, z), b.get(k, z))) for k in set(a) | set(b)}


def track(keys, t):
    """Pose at time t from [(time, pose), ...]."""
    for (t0, a), (t1, b) in zip(keys, keys[1:]):
        if t <= t1:
            return blend(a, b, ease((t - t0) / (t1 - t0)))
    return keys[-1][1]


def walk(p, arms, heavy=1.0):
    """One step cycle for p = 0..TAU. The knee folds while its leg swings forward."""
    out = {"Torso": (-7, 7 * math.sin(p), 3.5 * math.cos(p) * heavy), "Head": (5 + 2 * math.sin(2 * p), -6 * math.sin(p), -3 * math.cos(p) * heavy)}
    for s, q, side in (("R", p, 1), ("L", p + math.pi, -1)):
        hip = 10 + 27 * math.sin(q)
        knee = -(14 + 50 * max(0.0, math.cos(q)) ** 1.3)
        out[s + "Leg"], out[s + "Shin"] = (hip, 0, 4 * side), (knee, 0, 0)
        out[s + "Foot"] = (-(hip + knee) * 0.85 - 10 * max(0.0, math.cos(q)), 0, 0)
        a, f = arms[s + "Arm"], arms[s + "Fore"]
        out[s + "Arm"] = (a[0] - 20 * math.sin(q), a[1], a[2])
        out[s + "Fore"] = (f[0] - 12 * math.sin(q), f[1], f[2])
    return out


STAND = {"RLeg": (26, 0, 6), "RShin": (-34, 0, 0), "RFoot": (8, 0, 0), "LLeg": (0, 0, -6), "LShin": (-26, 0, 0), "LFoot": (26, 0, 0)}
LUNGE = {"RLeg": (-14, 0, 6), "RShin": (-22, 0, 0), "RFoot": (36, 0, 0), "LLeg": (48, 0, -6), "LShin": (-52, 0, 0), "LFoot": (4, 0, 0)}


def smash(arms, shield=False):
    """Weapon behind the head, then down with the whole body."""
    up = {**STAND, "Torso": (10, -22, 0), "Head": (-6, 16, 0), "RArm": (128, 0, 14), "RFore": (48, 0, 0), "LArm": (30, 0, -22), "LFore": (50, 0, 0)}
    down = {**LUNGE, "Torso": (-24, 24, 0), "Head": (18, -18, 0), "RArm": (20, 0, 4), "RFore": (4, 0, 0), "LArm": (-26, 0, -26), "LFore": (56, 0, 0)}
    if shield:  # the shield stays upright in front of the body
        up.update({"Torso": (8, -14, 0), "LArm": (-14, 0, -14), "LFore": (20, 0, 0)})
        down.update({"Torso": (-18, 16, 0), "LArm": (4, 0, -20), "LFore": (24, 0, 0)})
    return [(0.45, up), (0.6, up), (0.74, down), (1.0, down)]


def shoot_arrow(arms):
    draw = {**STAND, "Torso": (0, -34, 0), "Head": (0, 32, 0), "LArm": (84, 0, -8), "LFore": (4, 0, 0), "RArm": (72, 0, 30), "RFore": (96, 0, 0)}
    loose = {**draw, "RArm": (44, 0, 58), "RFore": (70, 0, 0), "Torso": (4, -38, 0)}
    return [(0.45, draw), (0.72, draw), (0.78, loose), (1.0, loose)]


def people(group, folder):
    import enemies
    ms = [f() for f in enemies.GROUPS[group]]
    for m in ms:
        m.feet = True
    arms = [{k: m.pose.get(k, (0, 0, 0)) for k in ("RArm", "RFore", "LArm", "LFore")} for m in ms]
    for a in arms:  # golems stand with straight arms in their picture
        for k in ("R", "L"):
            if a[k + "Fore"][0] < 5:
                a[k + "Fore"] = (34, 0, 0)
                a[k + "Arm"] = (a[k + "Arm"][0] - 24, 0, a[k + "Arm"][2])
    acts = [smash, shoot_arrow, lambda a: smash(a, True)]
    steps, W, A = 3, 1.0, 1.9  # three step cycles, seconds a cycle, seconds of attack

    def pose(i):
        t = i / FPS
        for k, m in enumerate(ms):
            speed = (1.0, 1.0, 0.96)[k]
            heavy = (1.0, 0.7, 1.7)[k]
            if t < steps * W:
                m.pose = walk(TAU * (t / W + (0, 0.35, 0.6)[k]), arms[k], heavy)
            else:
                u = (t - steps * W) / A
                end = walk(TAU * (steps + (0, 0.35, 0.6)[k]), arms[k], heavy)
                m.pose = track([(0, end)] + [(x * 0.8, p) for x, p in acts[k](arms[k])] + [(1.0, end)], u)
            m.plant()
            m.repose()
    sheet("film", ms, spacing=[6.6, 6.4, 8.2], size=(1440, 810), ground=enemies.GROUND[group], floor_color=(0.36, 0.30, 0.52) if group == "frost-trolls" else (0.10, 0.30, 0.58), turn=-28,
          film=(range(int((steps * W + A) * FPS))[PART], folder, pose))


def kaboom(folder):
    """The heavy walk. Every foot is put down on a fixed spot of a floor of loose stone blocks; the
    blocks sink under it, a wave runs outward, stones fly up and the camera shakes."""
    import bosses
    m = bosses.old_kaboom()
    W, cycles, A = 2.8, 2, 2.8          # seconds a stride, strides, seconds of roar
    STRIDE, SWING, LOW, SINK = 3.2, 0.22, 0.95, 0.62
    T = W * cycles
    LEGS = {"BR": (4.4, 3.6, 0.0), "FR": (4.4, -3.6, 0.25), "BL": (-4.4, 3.6, 0.5), "FL": (-4.4, -3.6, 0.75)}
    START = STRIDE * cycles / 2
    body_z = lambda t: START - STRIDE * min(max(t, -9), T) / W
    spot = lambda z0, land: z0 + START - STRIDE * (land / W + (1 - SWING) / 2)
    # every footfall: leg, place, moment it lands, moment it lifts again
    falls = {}
    for leg, (x, z0, off) in LEGS.items():
        falls[leg] = []
        for n in range(-1, cycles):
            land = (n + off + SWING) * W
            falls[leg].append((x, spot(z0, land), land, land + (1 - SWING) * W if n < cycles - 1 else 1e9))
    hits = [(h, 1.0 if leg[0] == "F" else 0.8) for leg in LEGS for h in falls[leg] if h[2] > 0]
    ring = lambda q, decay, speed: math.exp(-decay * q) * math.sin(speed * q) if q > 0 else 0.0

    def press(h, t):
        """How far the floor is pushed in by one footfall: slams in, bounces, and leaves a footprint."""
        x, z, land, lift = h
        if t < land:
            return 0.0
        q = t - land
        down = 1 - math.exp(-11 * q) * math.cos(19 * q) if land > 0 else 1.0
        return SINK * down * (1 - 0.3 * ease((t - lift) / 0.9))

    # -- the floor
    world = mat4((-9.2, 0, 0), (0, -38, 0))
    under = Geo(5)
    under.box((0, -1.75, 0), (21.6, 0.5, 23.6), "dark", bevel=0.1)
    under.box((0, -1.45, 0), (21.0, 0.2, 23.0), "!lava", bevel=0)
    build("under", under, world)
    tiles, size = [], 1.9
    for i in range(11):
        for j in range(12):
            g = Geo(i * 31 + j)
            g.box((0, -0.65, 0), (size - 0.1, 1.3, size - 0.1), ("stone_d", "grey", "stone_d", "basalt_l")[(i * 7 + j * 5 + i * j) % 4], bevel=0.09)
            tiles.append((build("tile", g, Matrix.Identity(4)), (i - 5) * size, (j - 5.5) * size))
    # -- stones thrown up by each footfall
    bits = []
    for n, (h, big) in enumerate(hits):
        for k in range(12):
            r = math.sin(n * 12.9 + k * 78.2) * 43758.5 % 1
            g = Geo(n * 20 + k)
            q = 0.36 + 0.5 * r
            g.rock((0, 0, 0), (q, q, q), ("stone_d", "stone_l", "grey")[k % 3], n * 13 + k)
            a = TAU * (k + r) / 12
            bits.append((build("bit", g, Matrix.Identity(4)), h, a, 3.0 + 3.2 * r, (4.2 + 4.0 * (1 - r)) * big))
    put = lambda ob, q: setattr(ob, "matrix_world", C @ world @ q @ C.inverted())
    cam0 = []

    def ground(t, tremble):
        for ob, x, z in tiles:
            y = rx = rz = 0.0
            for leg in LEGS:
                for h in falls[leg]:
                    if t < h[2]:
                        continue
                    dx, dz = x - h[0], z - h[1]
                    r = math.hypot(dx, dz) + 1e-6
                    p = press(h, t)
                    y = min(y, -p * max(0.0, min(1.0, (2.9 - r) / 0.9)))
                    if r < 4.6:  # blocks round the foot tip towards it
                        k = 21 * p / SINK * min(1.0, r / 1.8) * min(1.0, (4.6 - r) / 1.6)
                        rx, rz = rx - k * dz / r, rz + k * dx / r
                    if h[2] > 0:
                        y += 0.75 * math.exp(-r / 6) * ring(t - h[2] - r / 17, 5.5, 20) * min(1.0, r / 2.5)
            y += tremble * 0.07 * math.sin(t * 61 + x * 2.1 + z * 3.7)
            put(ob, mat4((x, y, z), (max(-22, min(22, rx)), 0, max(-22, min(22, rz)))))
        for ob, h, a, out, up in bits:
            q = t - h[2]
            y = 0.1 + up * q - 11 * q * q
            k = 0.0 if q <= 0 or y < -0.4 else min(1.0, 1.25 - q)
            put(ob, mat4((h[0] + math.cos(a) * (1.5 + out * q), y, h[1] + math.sin(a) * (1.5 + out * q)), (q * 400, a * 57, q * 260), max(k, 1e-4)))
        cam = bpy.context.scene.camera
        if not cam0:
            cam0.append(cam.location.copy())
        jolt = sum(big * ring(t - h[2], 7, 38) for h, big in hits)
        side = sum(big * ring(t - h[2], 7, 29) for h, big in hits)
        cam.location = cam0[0] + cam.matrix_world.to_3x3() @ Vector((0.13 * side + tremble * 0.07 * math.sin(t * 57), 0.36 * jolt + tremble * 0.09 * math.sin(t * 71), 0))

    def legs(t):
        """Bends hip and knee so that each foot is exactly where the footfall says."""
        shell = m.joint("Shell")
        back = shell.inverted()
        for leg, (x, z0, off) in LEGS.items():
            before = [h for h in falls[leg] if h[2] <= t]
            h = before[-1]
            z, y = h[1], -press(h, t)
            if t > h[3]:  # in the air: lifted slowly, held, then dropped hard
                nxt = falls[leg][falls[leg].index(h) + 1]
                u = (t - h[3]) / (nxt[2] - h[3])
                z = h[1] + (nxt[1] - h[1]) * ease(u / 0.82)
                y = -SINK * (1 - ease(u * 3)) + 1.05 * math.sin(math.pi * u ** 1.9)
            q = back @ Vector((x, 0.75 + y, z))
            dy, dz = q.y - 3.5, q.z - z0
            D = max(0.6, min(2.745, math.hypot(dy, dz)))
            al = math.acos(max(-1, min(1, (1.5 ** 2 + D * D - 1.25 ** 2) / (3 * D))))
            be = math.acos(max(-1, min(1, (1.25 ** 2 + D * D - 1.5 ** 2) / (2.5 * D))))
            hip, knee = math.degrees(math.atan2(-dz, -dy) + al), -math.degrees(al + be)
            m.pose["Thigh" + leg], m.pose["Shin" + leg] = (hip, 0, 0), (knee, 0, 0)
            m.pose["Foot" + leg] = (-hip - knee - m.pose["Shell"][0], 0, 0)

    CROUCH = {"Shell": (-1, 0, 0), "Neck": (-9, 0, 0), "Neck2": (-10, 0, 0), "Skull": (12, 0, 0), "Brows": (-6, 0, 0), "Tail1": (-8, 0, 0)}
    ROAR = {"Shell": (4, 0, 0), "Neck": (15, 0, 0), "Neck2": (14, 0, 0), "Skull": (6, 0, 0), "Jaw": (-34, 0, 0), "Brows": (10, 0, 0), "Tail1": (16, 0, 0), "Tail2": (10, 0, 0)}

    def stroll(t):
        p = TAU * t / W
        jolt = lambda late, decay=4.5, speed=11: sum(b * ring(t - h[2] - late, decay, speed) for h, b in hits)
        roll = sum(b * ring(t - h[2], 4, 9) * (1 if h[0] > 0 else -1) for h, b in hits)
        nod = jolt(0.07)
        out = {"Shell": (-1.6 * sum(b * ring(t - h[2], 4, 9) * (1 if h[1] < body_z(h[2]) else -1) for h, b in hits), 2.0 * math.sin(p), 2.4 * math.sin(p + 0.5) - 1.8 * roll),
               "Neck": (-9 * nod, 6 * math.sin(p - 0.4), 0), "Neck2": (-8 * jolt(0.13), 5 * math.sin(p - 0.9), 0), "Skull": (7 * jolt(0.2), -7 * math.sin(p - 1.0), 0),
               "Jaw": (-7 * max(0.0, jolt(0.05)), 0, 0), "Brows": (-5 * jolt(0.1), 0, 0)}
        for i in range(3):
            out[f"Tail{i + 1}"] = (-7 * jolt(0.1 + 0.08 * i), 9 * math.sin(p - 0.7 * i), 0)
        return out, 0.34 * jolt(0, 5, 11)

    def pose(i):
        t = i / FPS
        m.lift, tremble = 0, 0.0
        m.pose, dip = stroll(t)
        rocks = 0.5 * dip
        if t > T:
            u = (t - T) / A
            m.pose = track([(0, m.pose), (0.24, CROUCH), (0.38, ROAR), (0.76, ROAR), (1, stroll(T + 9)[0])], u)
            dip += 0.35 * ease(u / 0.24) * (1 - ease((u - 0.24) / 0.12)) - 0.12 * ease((u - 0.26) / 0.12) * (1 - ease((u - 0.76) / 0.24))
            tremble = ease((u - 0.32) / 0.08) * (1 - ease((u - 0.7) / 0.14))
            n, y, r = m.pose["Skull"]
            m.pose["Skull"] = (n, y + 3 * tremble * math.sin(t * 46), r)
            rocks = 3.2 * math.sin(math.pi * max(0, min(1, (u - 0.3) / 0.5)))
        m.shift = {"Shell": (0, -LOW - dip, body_z(t)), "Rocks": (0, rocks, 0)}
        legs(t)
        m.repose()
        ground(t, tremble)

    corners = [C @ (world @ Vector((x, y, z))) for x in (-8, 8) for y in (-1.4, 0) for z in (-11.8, 7)] + [C @ (world @ Vector((0, 15.6, 0)))]
    tmp = bpy.data.meshes.new("room")
    tmp.from_pydata([tuple(v) for v in corners], [], [])
    room = bpy.data.objects.new("room", tmp)
    pose_all = range(int((T + A) * FPS))
    sheet("film", [m], spacing=18.4, size=(1280, 900), plinth=False, floor=-2.0, turn=-38, label=0, view=(0.1, 0.46, 1), extra=[room], film=(pose_all[PART], folder, pose))


def run(p, armed=("R",), shield=False, heavy=1.0):
    """The modern Roblox run: body leaning in, elbows bent and pumping, heel folding up behind,
    toes pushing off, and a moment in the air at every step."""
    out = {"Torso": (-15 - 2 * math.cos(2 * p), 13 * math.sin(p), 3 * math.cos(p) * heavy), "Head": (12 + 2 * math.cos(2 * p + 0.5), -11 * math.sin(p), 0)}
    for s, q, side in (("R", p, 1), ("L", p + math.pi, -1)):
        hip = 14 + 46 * math.sin(q)
        fold = max(0.0, math.cos(q + 0.35))
        knee = -(16 + 88 * fold ** 1.25)
        push = max(0.0, -math.sin(q)) * max(0.0, math.sin(q + 2.2) + 0.6)
        out[s + "Leg"], out[s + "Shin"] = (hip, 0, 2 * side), (knee, 0, 0)
        out[s + "Foot"] = (-(hip + knee) * (0.55 if fold > 0 else 0.8) - 22 * min(1, push), 0, 0)
        swing = -math.sin(q) * (0.62 if s in armed else 1.0)
        if shield and s == "L":
            out["LArm"], out["LFore"] = (14 + 12 * swing, 0, -10), (46, 0, 0)
        else:
            hold = s in armed  # a hand with a weapon stays lower and further out, clear of the face
            out[s + "Arm"], out[s + "Fore"] = ((-6 if hold else 4) + 50 * swing, 0, (17 if hold else 9) * side), ((46 if hold else 74) + 22 * swing, 0, 0)
    return out


def runners(folder):
    """One stride that repeats: the picture count is exactly one run cycle at 60 a second."""
    import classes, enemies, clones
    from lean import slim
    pick = [(classes.knight, True), (classes.forest_hood, False), (enemies.raider_sword, False), (enemies.troll_sword, False), (enemies.dark_sword, False), (clones.ALL[4], False)]
    ms, N, FAR = [slim(f) for f, _ in pick], 36, 7.6
    gap, turn = 6.0, -48
    lanes, slabs = [], []
    for i, m in enumerate(ms):
        world = mat4((-(i + 0.5) * gap, 0, 0), (0, turn, 0))
        g = Geo(3)
        g.box((0, -0.55, 0), (3.5, 0.5, 9.0), "dark", bevel=0.12)
        slabs.append(build("lane", g, world))
        for k in range(6):
            g = Geo(k)
            g.box((0, -0.17, 0), (3.2, 0.34, FAR / 4 - 0.08), "grass" if k % 2 else "green_l", bevel=0.06)
            lanes.append((build("turf", g, Matrix.Identity(4)), world, k))

    def pose(i):
        for ob, world, k in lanes:  # the ground runs backwards under them
            w = FAR / 4
            z = (k * w + FAR * i / N) % (6 * w) - 3 * w
            inside = max(1e-3, min(1.0, (4.4 - abs(z)) / (w * 0.5)))
            ob.matrix_world = C @ world @ mat4((0, 0, z), (0, 0, 0), (1.0, 1.0, inside) if inside > 0.01 else (1e-3, 1e-3, 1e-3)) @ C.inverted()
        for k, (m, (_, shield)) in enumerate(zip(ms, pick)):
            p = TAU * (i / N + (0, 0.42, 0.15, 0.7, 0.3, 0.85)[k])
            m.pose = run(p, () if k == 5 else ("R", "L") if k == 1 else ("R",), shield)
            m.plant()
            m.lift += 0.34 * max(0.0, math.cos(2 * p + 0.5)) ** 1.5  # both feet off the ground
            m.repose()
    pose_all = range(N)
    for m in ms:
        m.pose = run(0.6)
        m.plant()
    sheet("film", ms, spacing=gap, size=(1920, 800), plinth=False, floor=-0.8, turn=turn, label=0, extra=slabs, film=(pose_all[PART], folder, pose))


if __name__ == "__main__":
    what, folder, *first = sys.argv[sys.argv.index("--") + 1:]
    PART = slice(*(int(k) if k else None for k in first[0].split(":"))) if first else slice(None)
    os.makedirs(folder, exist_ok=True)
    reset()
    films = {"old-kaboom": kaboom, "run": runners}
    films[what](folder) if what in films else people(what, folder)
