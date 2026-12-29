"""The same characters on a slimmer Roblox body: narrow limbs and waist, longer legs, smaller head.
Run: blender --background --factory-startup --python art/models/lean.py -- <group or compare>"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import people

LEG, HIP = 1.3, 2.6  # legs are this much longer, so the hips sit here


def up(y):
    """Height on the slim body for a height on the blocky one."""
    return y * LEG if y < 2 else HIP + (y - 2) * 1.04


def lean(m, bulk=1.0):
    """Reshapes a finished model. bulk: 1 is slim, more keeps a heavy character broad."""
    m.rig()
    limb, waist, chest = 0.70 * bulk, 0.66 * bulk, 0.80 * bulk
    neck, hips = up(4), 0.5 * limb + 0.02
    arm = chest + 0.5 * limb  # middle of the arm, beside the chest

    def body(v):
        t = max(0.0, min(1.0, (v.y - 2) / 1.6))
        return Vector((v.x * (waist + (chest - waist) * t), up(v.y), v.z * (0.74 + 0.10 * t) * bulk ** 0.5))

    def arms(s):
        return lambda v: Vector((s * arm + (v.x - s * 1.5) * limb, neck + (v.y - 4) * 1.12, v.z * limb))

    def legs(s):
        return lambda v: Vector((s * hips + (v.x - s * 0.5) * limb, up(v.y), v.z * limb))

    def head(v):
        k = 0.92
        return Vector((v.x * k, neck + (v.y - 4) * k, v.z * k))
    where = {"Torso": body, "Head": head}
    for s, side in ((1, "R"), (-1, "L")):
        where.update({side + p: arms(s) for p in ("Arm", "Fore")})
        where.update({side + p: legs(s) for p in ("Leg", "Shin", "Foot")})
    for piece, g in m.parts.items():
        f = where.get(piece, body)
        for (v0, _, held), (v1, *_) in zip(g.shapes, g.shapes[1:] + [(len(g.v), 0, 0)]):
            if held:  # weapons and shields keep their size and stay in the hand
                s = 1 if piece[0] == "R" else -1
                fist = Vector((s * 1.5, 2.16, -0.08))
                move, k = f(fist), 0.94
                g.v[v0:v1] = [move + (v - fist) * k for v in g.v[v0:v1]]
            else:
                g.v[v0:v1] = [f(v) for v in g.v[v0:v1]]
    m.joints = {p: tuple(where.get(p, body)(Vector(j))) for p, j in m.joints.items()}
    if any(p in m.pose for p in ("RShin", "LShin")):
        for p in ("RLeg", "LLeg", "RShin", "LShin", "RFoot", "LFoot"):  # long legs need less of a crouch
            m.pose[p] = tuple(a * 0.5 for a in m.pose.get(p, (0, 0, 0)))
        m.plant()
    return m


BROAD = {"Mountain Man": 1.18, "Raider Tank": 1.15, "Troll Tank": 1.18, "Golem Tank": 1.18, "Dark Knight Tank": 1.12, "Steel Guard": 1.06}


def slim(f):
    people.EDGE = 0.17
    m = f()
    people.EDGE = 0.07
    m.feet = True
    return lean(m, BROAD.get(m.title, 1.0))


if __name__ == "__main__":
    import classes, enemies, clones
    groups = {"classes": classes.ALL, **enemies.GROUPS, "clones": clones.ALL}
    for i, what in enumerate(sys.argv[sys.argv.index("--") + 1:]):
        reset()
        if what == "compare":
            pick = [classes.knight, enemies.dark_sword, enemies.troll_sword]
            ms = []
            for f in pick:
                a, b = f(), slim(f)
                a.title, b.title = "Blocky", "Lean"
                ms += [a, b]
            sheet("31-blocky-or-lean", ms, spacing=[5.0, 5.0, 5.6, 5.0, 5.6, 5.0], size=(2400, 900))
            continue
        ms = [slim(f) for f in groups[what]]
        sheet(f"32-lean-{what}", ms, spacing=[4.0 + 1.6 * m.scale ** 2 if m.scale > 1.15 else 5.0 for m in ms], size=(2200 if len(ms) > 3 else 1800, 1000), ground=enemies.GROUND.get(what, "grass"))
