"""Short films that prove the joints: a walk, then an attack. Run
blender --background --factory-startup --python art/models/films.py -- <film> <folder for the pictures> [first picture]"""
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
          film=(range(FIRST, int((steps * W + A) * FPS)), folder, pose))


def kaboom(folder):
    import bosses
    m = bosses.old_kaboom()
    W, steps, A = 1.8, 2, 2.6
    soles = [("Foot" + a + b, (4.4 * (1 if b == "R" else -1), 0, (-3.6 if a == "F" else 3.6) + z)) for a in "FB" for b in "RL" for z in (-1.0, 1.0)]

    def stroll(p):
        out = {"Shell": (1.5 * math.sin(2 * p), 0, 3.0 * math.sin(p)), "Neck": (4 * math.sin(2 * p + 0.6), 9 * math.sin(p), 0), "Neck2": (-5 * math.sin(2 * p + 0.2), 7 * math.sin(p - 0.5), 0),
               "Skull": (3 * math.sin(2 * p), -8 * math.sin(p - 0.8), 0), "Jaw": (0, 0, 0), "Brows": (2 * math.sin(2 * p), 0, 0)}
        for i in range(3):
            out[f"Tail{i + 1}"] = (0, 15 * math.sin(p - 0.7 * i), 0)
        for leg, off in (("FR", 0), ("BL", 0.25), ("FL", math.pi), ("BR", math.pi + 0.25)):
            q = p + off
            hip, knee = 5 + 20 * math.sin(q), -(6 + 38 * max(0.0, math.cos(q)) ** 1.3)
            out["Thigh" + leg], out["Shin" + leg], out["Foot" + leg] = (hip, 0, 0), (knee, 0, 0), (-(hip + knee) * 0.92, 0, 0)
        return out
    base = stroll(0)
    legs = {}
    for leg in ("FR", "FL", "BR", "BL"):
        legs.update({"Thigh" + leg: (18, 0, 0), "Shin" + leg: (-36, 0, 0), "Foot" + leg: (18, 0, 0)})
    crouch = {**base, **legs, "Shell": (0, 0, 0), "Neck": (-7, 0, 0), "Neck2": (-9, 0, 0), "Skull": (10, 0, 0), "Brows": (-6, 0, 0), "Tail1": (-8, 0, 0)}
    front = {k + leg: v for leg in ("FR", "FL") for k, v in (("Thigh", (-4, 0, 0)), ("Shin", (0, 0, 0)), ("Foot", (0, 0, 0)))}
    front.update({k + leg: v for leg in ("BR", "BL") for k, v in (("Thigh", (34, 0, 0)), ("Shin", (-68, 0, 0)), ("Foot", (30, 0, 0)))})
    roar = {**crouch, **front, "Shell": (4, 0, 0), "Neck": (15, 0, 0), "Neck2": (14, 0, 0), "Skull": (6, 0, 0), "Jaw": (-34, 0, 0), "Brows": (10, 0, 0), "Tail1": (16, 0, 0), "Tail2": (10, 0, 0)}

    def pose(i):
        t = i / FPS
        m.shift = {}
        if t < W * steps:
            m.pose = stroll(TAU * t / W)
            hop = 0.12 * math.sin(TAU * 2 * t / W)
        else:
            u = (t - W * steps) / A
            m.pose = track([(0, base), (0.24, crouch), (0.4, roar), (0.74, roar), (1, base)], u)
            if 0.38 < u < 0.76:  # the roar shakes him
                n, y, r = m.pose["Skull"]
                m.pose["Skull"] = (n, y + 3 * math.sin(t * 46), r)
            hop = 3.2 * math.sin(math.pi * max(0, min(1, (u - 0.3) / 0.5)))
        m.shift["Rocks"] = (0, hop, 0)
        m.plant(soles)
        m.repose()
    guy = [C @ Vector((x, y, z)) for x in (-1, -17.4) for y in (-0.8, 16.8) for z in (-9, 6)]
    tmp = bpy.data.meshes.new("room")
    tmp.from_pydata([tuple(v) for v in guy], [], [])
    room = bpy.data.objects.new("room", tmp)
    sheet("film", [m], spacing=18.4, size=(1280, 900), ground="basalt_l", wide=9.2, turn=-38, label=0.6, view=(0.1, 0.24, 1), extra=[room], film=(range(FIRST, int((W * steps + A) * FPS)), folder, pose))


if __name__ == "__main__":
    what, folder, *first = sys.argv[sys.argv.index("--") + 1:]
    FIRST = int(first[0]) if first else 0
    os.makedirs(folder, exist_ok=True)
    reset()
    kaboom(folder) if what == "old-kaboom" else people(what, folder)
