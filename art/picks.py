"""Everything that still needs a model, as numbered pictures for the owner to choose from:
options/picks/<job>.png. Shapes and helpers come from gear.py and sheets.py. Z up, fronts face -Y.

  blender --background --factory-startup --python art/picks.py -- heroes|looks|enemies|weapons|camps|lairs|signs|trees|shops|bosses
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
WANT = sys.argv[sys.argv.index("--") + 1]
sys.argv = [sys.argv[0], "--", "swords"]
__file__ = os.path.join(HERE, "gear.py")
exec(open(__file__, encoding="utf8").read().split("\n\nbpy.ops.wm.read_factory_settings")[0])
bpy.ops.wm.read_factory_settings(use_empty=True)
STEEL, RED, LEAF, STONE_, SNOW, NIGHT = "b9c6da", "ff4a4a", "5fae3f", "8d93a5", "f4fbff", "20242e"
G = dict(metal=0.6, rough=0.25)


def cape(k, color, long=3.4, wide=2.3):
    k.box((0, 0.68, 4.0 - long / 2), (wide, 0.14, long), color, rot=(9, 0, 0), bevel=0.05)


def pads(k, color, size=1.25, spike=None, **kw):
    for s in (-1, 1):
        k.box((s * 1.6, 0, 4.0), (size, size, 0.62), color, bevel=0.16, **kw)
        if spike:
            k.cyl((s * 1.75, 0, 4.6), 0.24, 0.8, spike, rot=(0, s * 22, 0), top=0.02, sides=6, bevel=0)


def plate(k, color, trim, **kw):
    k.box((0, 0, 3.15), (2.14, 1.16, 1.6), color, bevel=0.12, **kw)
    k.box((0, 0, 2.15), (2.18, 1.2, 0.34), trim, bevel=0.05, **G)


def helm(k, color, trim, **kw):
    k.cyl((0, 0, 4.85), 0.76, 1.0, color, bevel=0.2, **kw)
    k.box((0, -0.7, 4.7), (0.9, 0.2, 0.22), NIGHT, bevel=0.03)
    k.box((0, -0.74, 4.95), (0.16, 0.12, 1.0), trim, bevel=0.03, **G)


def hood(k, color):
    k.cyl((0, 0.12, 4.95), 0.84, 1.15, color, top=0.5, bevel=0.14, sides=12)
    k.cyl((0, 0.5, 5.6), 0.4, 0.9, color, top=0.04, rot=(-50, 0, 0), sides=8, bevel=0)


def bow(k, wood="8a5230", tip=GOLD, glow=0, size=1.0, string="ffffff"):
    k = k.sub(scale=size)
    for s in (-1, 1):
        for i in range(6):
            a = 12 + i * 11
            k.box((0, 1.6 * math.cos(R(a)) * -1 + 0.6, s * 2.1 * math.sin(R(a))), (0.24 - i * 0.02, 0.3 - i * 0.03, 0.62), wood, rot=(-s * math.degrees(math.atan2(1.6 * math.sin(R(a)), 2.1 * math.cos(R(a)))), 0, 0), bevel=0.05, glow=glow)
        k.ball((0, -0.05, s * 2.0), 0.34, tip, **G)
    k.box((0, -1.0, 0), (0.34, 0.36, 0.9), tip, bevel=0.06, **G)
    k.box((0, -0.03, 0), (0.05, 0.05, 3.9), string, bevel=0, glow=1)


def quiver(k, color, feather):
    q = k.sub((0.5, 0.85, 3.4), (0, 24, 0))
    q.cyl((0, 0, 0), 0.42, 2.0, color, bevel=0.06)
    for x, y in ((-0.18, 0), (0.16, 0.1), (0, -0.16)):
        q.cyl((x, y, 1.3), 0.05, 1.0, WOOD, bevel=0)
        q.box((x, y, 1.7), (0.28, 0.06, 0.4), feather, bevel=0.02)


def shield(k, face, trim, mark=None, tall=3.0, wide=2.2, **kw):
    flat(k, [(-wide / 2, tall * 0.42), (0, tall * 0.5), (wide / 2, tall * 0.42), (wide / 2, -tall * 0.1), (0, -tall * 0.55), (-wide / 2, -tall * 0.1)], 0.16, trim, 0.06, **G)
    flat(k.sub((0, -0.12, 0), scale=0.84), [(-wide / 2, tall * 0.42), (0, tall * 0.5), (wide / 2, tall * 0.42), (wide / 2, -tall * 0.1), (0, -tall * 0.55), (-wide / 2, -tall * 0.1)], 0.16, face, 0.05, **kw)
    if mark:
        flat(k.sub((0, -0.34, 0.15)), star(0.62, 0.28), 0.08, mark, 0.02, glow=0.6)


def staff(k, wood, gem, glow=2.5):
    k.cyl((0, 0, 0), 0.14, 5.4, wood, bevel=0.03)
    k.ball((0, 0, 3.05), 0.8, gem, glow=glow)
    for a in range(0, 360, 120):
        k.sub((0, 0, 2.6), (0, 0, a)).box((0.42, 0, 0.25), (0.14, 0.16, 0.9), GOLD, rot=(0, 24, 0), bevel=0.03, **G)


def low(k, side=-1, swing=25):
    return hand(k, side, swing)


def heroes():
    def sw1(k):
        person(k, shirt="2f6fd8", pants="28355e")
        plate(k, "dfe8f6", GOLD, **G); pads(k, "dfe8f6", spike=None, **G); cape(k, "d63a4e")
        k.box((0, -0.6, 3.2), (0.5, 0.1, 0.5), "2f9bff", rot=(0, 45, 0), bevel=0.04, glow=1)
        swords()[0][3][1](low(k).sub(rot=(75, 0, 0), scale=0.8))

    def sw2(k):
        person(k, shirt="3a2348", pants="23182e")
        k.box((0, 0, 2.2), (2.2, 1.2, 0.5), "e64a8a", bevel=0.05)
        for s in (-1, 1):
            k.box((s * 0.55, 0, 1.4), (1.05, 1.2, 1.5), "3a2348", rot=(0, s * -8, 0), bevel=0.08)
            k.box((s * 1.5, 0, 3.95), (1.2, 1.2, 0.3), "e64a8a", bevel=0.05)
        k.box((0, 0, 5.05), (1.36, 1.3, 0.2), "e64a8a", bevel=0.03)
        for x in (-0.2, 0.25):
            k.box((x, 1.2, 4.7), (0.24, 1.3, 0.08), "e64a8a", rot=(-22, 0, x * 60), bevel=0.02)
        swords()[0][1][1](low(k).sub(rot=(75, 0, 0), scale=0.8))

    def ta1(k):
        person(k, shirt="4d5a78", pants="333d58")
        plate(k, STEEL, GOLD, **G); pads(k, STEEL, 1.6, **G); helm(k, STEEL, GOLD, **G)
        for s in (-1, 1):
            k.box((s * 0.5, -0.1, 0.9), (1.08, 1.12, 1.3), STEEL, bevel=0.12, **G)
        k.box((0, 0.1, 5.7), (0.24, 1.3, 0.5), "3f8cff", bevel=0.1)
        shield(low(k, 1, 40).sub((0.1, -0.7, 0.5), (0, 0, 10), 1.15), "3f8cff", GOLD, "ffffff")

    def ta2(k):
        person(k, shirt="6a5a48", pants="4a3c30")
        plate(k, "9a8f82", "5fae3f"); pads(k, "8d857c", 1.8, spike="d9cdb8")
        k.cyl((0, 0, 4.95), 0.82, 0.9, "8d857c", bevel=0.2, sides=8)
        for s in (-1, 1):
            k.cyl((s * 0.95, 0, 5.3), 0.24, 1.1, "f0e4cc", rot=(0, s * 55, 0), top=0.02, sides=8, bevel=0)
        k.ball((-1.6, 0, 4.4), (1.3, 1.2, 0.5), LEAF, rough=0.9)
        sh = low(k, 1, 40).sub((0.1, -0.8, 0.5))
        sh.cyl((0, 0, 0), 1.55, 0.4, "9a8f82", rot=(90, 0, 0), sides=9, bevel=0.1)
        sh.ball((0, -0.25, 0), 0.9, LEAF, glow=0.4)

    def ar1(k):
        person(k, shirt="3f8a4a", pants="5a4630")
        hood(k, "2f6e3a"); cape(k, "2f6e3a", 2.4); quiver(k, WOOD, RED)
        k.box((0, -0.05, 3.1), (0.4, 1.1, 2.5), WOOD, rot=(0, 40, 0), bevel=0.04)
        bow(low(k, 1, 60).sub(rot=(-60, 0, 0)), size=1.05)

    def ar2(k):
        person(k, shirt="ffe9c2", pants="e0703a", hair="f4f0ff")
        pads(k, "ffb43a", 1.15); quiver(k, "e0703a", "7fe0ff")
        for s in (-1, 1):  # feather wings on the back
            for i in range(4):
                k.sub((s * 0.5, 0.75, 3.7 - i * 0.35), (0, s * (50 + i * 16), 0)).box((0, 0, 0.95), (0.42, 0.1, 1.9 - i * 0.25), ("ffffff", "ffd98a")[i % 2], bevel=0.05)
        k.box((0, -0.66, 5.0), (1.2, 0.12, 0.16), GOLD, bevel=0.03, **G)
        bow(low(k, 1, 60).sub(rot=(-60, 0, 0)), "ffd23f", "7fe0ff", 0.7, 1.05)

    def wi1(k):
        person(k, shirt="4b3bb8", pants="352a86")
        k.cyl((0, 0, 1.3), 1.55, 2.6, "4b3bb8", top=1.0, bevel=0.05, sides=16)
        k.ring((0, 0, 0.15), 1.52, 0.09, GOLD, **G); pads(k, "6a55e0", 1.2); cape(k, "2c2274", 3.6)
        for i, (x, z) in enumerate(((-0.7, 0.8), (0.4, 1.3), (0.9, 0.7), (-0.2, 1.9))):
            flat(k.sub((x, -1.35 + z * 0.12, z)), star(0.24, 0.1), 0.05, "ffe27a", 0.01, glow=2)
        k.ring((0, 0, 6.2), 0.8, 0.07, "ffe27a", glow=3)
        for a in (30, 150, 270):  # stars circle the head instead of a hat
            flat(k.sub((0.8 * math.cos(R(a)), 0.8 * math.sin(R(a)), 6.2)), star(0.34, 0.15), 0.08, "fff3b8", 0.02, glow=3)
        staff(low(k).sub((0, 0, 0.4)), "6b4a9a", "8fe4ff")

    def wi2(k):
        person(k, shirt="1f7f86", pants="155a60", hair="e8f7ff")
        hood(k, "155a60")
        k.cyl((0, 0, 1.3), 1.5, 2.6, "1f7f86", top=1.0, bevel=0.05, sides=8)
        for s in (-1, 1):
            k.box((s * 0.45, -1.15, 1.4), (0.5, 0.1, 2.5), "7ff0d8", rot=(-13, 0, 0), bevel=0.03, glow=0.6)
        for i, a in enumerate((20, 140, 260)):  # crystals float round
            crystal(k, (1.9 * math.cos(R(a)), 1.5 * math.sin(R(a)), 3.6 + i * 0.4), (0, 0, 0), 0.9, 0.24, "7ff0d8", glow=1.5)
        st = low(k).sub((0, 0, 0.4)); st.cyl((0, 0, 0), 0.15, 5.2, "e8f7ff", bevel=0.03); crystal(st, (0, 0, 2.4), (0, 0, 0), 1.6, 0.42, "7ff0d8", glow=1.5)

    def big(k, **kw):  # a larger, wider body: no gloves
        k = k.sub(scale=1.28)
        for s in (-1, 1):
            k.box((s * 0.65, 0, 0.8), (1.2, 1.2, 1.6), kw["pants"], bevel=0.12)
            a = k.sub((s * 2.0, 0, 3.7), (22, s * -8, 0))
            a.box((0, 0, -0.5), (1.35, 1.35, 1.7), kw["sleeve"], bevel=0.2)
            a.box((0, 0, -1.8), (1.2, 1.2, 1.1), SKIN, bevel=0.18)
            a.box((0, 0, -1.4), (1.36, 1.36, 0.3), kw["band"], bevel=0.05, **G)
        k.box((0, 0, 2.9), (3.0, 1.7, 2.6), kw["shirt"], bevel=0.35)
        k.sub((0, 0, 0.05), scale=1.0).cyl((0, -0.1, 4.7), 0.62, 1.1, SKIN, bevel=0.16)
        for s in (-1, 1):
            k.box((s * 0.22, -0.72, 4.85), (0.13, 0.06, 0.26), NIGHT, bevel=0.03)
        k.box((0, -0.72, 4.45), (0.5, 0.06, 0.09), NIGHT, bevel=0.02)
        return k

    def gi1(k):
        k = big(k, pants="4a3524", sleeve=SKIN, shirt="6fae4a", band=GOLD)
        k.box((0, 0, 1.7), (3.1, 1.8, 0.5), WOOD, bevel=0.08); k.ball((0, -0.95, 1.7), (0.9, 0.3, 0.9), GOLD, **G)
        k.box((0.3, 0, 3.0), (0.6, 1.8, 3.6), WOOD, rot=(0, 38, 0), bevel=0.05)
        k.cyl((0, 0.05, 5.15), 0.74, 0.5, HAIR, bevel=0.14); k.box((0, -0.5, 4.2), (1.0, 0.5, 0.6), HAIR, bevel=0.15)
        for s in (-1, 1):
            k.ball((s * 2.0, 0, 4.2), (1.7, 1.6, 0.8), "e9d3a8", rough=0.95)

    def gi2(k):
        k = big(k, pants="3c4256", sleeve="7a8296", shirt="6a7288", band="ffb43a")
        for x, z, s_ in ((-0.8, 3.4, 0.9), (0.7, 2.6, 1.0), (0.2, 3.7, 0.7)):
            k.box((x, -0.85, z), (s_, 0.24, s_), "8d96ac", rot=(0, x * 20, 0), bevel=0.1)
        for z in (2.3, 3.1):
            k.box((0, -0.92, z), (2.2, 0.1, 0.12), "ffb43a", rot=(0, 14, 0), bevel=0, glow=2)
        for s in (-1, 1):
            k.box((s * 2.0, 0, 4.4), (1.6, 1.6, 0.8), "8d96ac", rot=(0, s * 14, 10), bevel=0.2)
            k.ball((s * 1.9, 0.1, 4.85), (1.2, 1.2, 0.4), LEAF, rough=0.9)
        k.box((0, 0.05, 5.25), (1.4, 1.3, 0.5), "8d96ac", bevel=0.18)

    return [("SWORDSMAN: KNIGHT", sw1), ("TANK: STEEL GUARD", ta1), ("ARCHER: FOREST HOOD", ar1), ("WIZARD: STAR CROWN", wi1), ("GIANT: MOUNTAIN MAN", gi1),
            ("SWORDSMAN: RIBBON BLADE", sw2), ("TANK: STONE HORNS", ta2), ("ARCHER: SUN WINGS", ar2), ("WIZARD: CRYSTAL SAGE", wi2), ("GIANT: WALKING ROCK", gi2)], 5, 7.6, 8.2, 3.6, 10


def looks():
    def arm(k, c="dfe6ee"):
        sword(low(k), c)

    def slime(k):
        kw = dict(see=0.7, rough=0.1); person(k, "7dea5a", "5fd044", "48b534", None, kw=kw, bevel=0.3)
        k.ball((0, 0, 0.1), (3.6, 2.8, 0.4), "5fd044", see=0.8, rough=0.1); arm(k, "c8ffb0")
        for x, z in ((-1.5, 2.0), (0.6, 1.9), (1.5, 1.8)): k.ball((x, -0.5, z), (0.3, 0.3, 0.8), "7dea5a", rough=0.1)

    def shroom(k):
        person(k, "e9ffd0", "7bbf4a", "4f8a35", None); arm(k)
        k.ball((0, 0, 5.3), (2.9, 2.9, 1.7), "59c43a", rough=0.4)
        for a in range(0, 360, 60): k.ball((1.05 * math.cos(R(a)), 1.05 * math.sin(R(a)), 5.75), 0.5, "eaffd0")

    def gold(k):
        person(k, "ffd35a", "f2b21e", "c98a10", "fff0a0", kw=G); arm(k, "fff0a0"); pads(k, "fff0a0", **G)
        for x, z in ((-0.7, 3.6), (0.8, 2.5), (1.6, 3.2)): flat(k.sub((x, -0.75, z)), star(0.3, 0.08, 4), 0.04, "ffffff", 0, glow=3)

    def king(k):
        person(k, shirt="d9302f", pants="7a1f2a"); cape(k, "ffc531", 3.6); arm(k, "ffe27a"); plate(k, "ffc531", "fff0a0", **G)
        k.cyl((0, 0, 5.35), 0.74, 0.35, GOLD, **G)
        for a in range(0, 360, 60): k.cyl((0.64 * math.cos(R(a)), 0.64 * math.sin(R(a)), 5.75), 0.16, 0.55, GOLD, top=0.01, sides=5, bevel=0, **G)

    def ice(k):
        person(k, "cfefff", "8fd4ff", "5fb0f0", None, kw=dict(rough=0.1)); arm(k, "e8fbff")
        for x, a, l in ((-1.7, -35, 1.3), (-1.3, -8, 1.0), (1.7, 35, 1.3), (1.3, 8, 1.0), (0, 0, 0.9)): crystal(k, (x, 0.1, 4.2 if x else 5.0), (0, a, 0), l, 0.28, "d8f6ff", glow=0.4)

    def yeti(k):
        person(k, "9fd0e8", SNOW, "dcefff", None); arm(k, "bfe9ff")
        for x, z, s_ in ((-1.5, 3.9, 1.5), (1.5, 3.9, 1.5), (0, 5.3, 1.7), (0, 2.1, 2.2), (-0.5, 0.4, 1.3), (0.5, 0.4, 1.3)): k.ball((x, 0.05, z), (s_, s_ * 0.9, s_ * 0.62), SNOW, rough=1)
        for s in (-1, 1): k.cyl((s * 0.75, 0, 5.5), 0.2, 0.9, "9ab4d0", rot=(0, s * 40, 0), top=0.02, sides=6, bevel=0)

    def lava(k):
        person(k, "3a2a30", "2c2026", "2c2026", None, eyes="ffd23f"); arm(k, "ff7a24")
        for x, y, z, w, a in ((-0.5, -0.53, 3.4, 1.2, 35), (0.5, -0.53, 2.8, 1.1, -30), (0, -0.53, 2.4, 0.8, 10), (-0.5, -0.5, 1.1, 0.8, 50), (0.5, -0.5, 1.3, 0.8, -40), (-1.5, -0.5, 3.2, 0.8, 30), (1.5, -0.5, 3.3, 0.8, -30)): k.box((x, y, z), (w, 0.08, 0.14), "ff7a24", rot=(0, a, 0), bevel=0, glow=4)
        for x, h in ((-0.35, 0.9), (0, 1.4), (0.35, 0.8)): k.cyl((x, 0, 5.4 + h / 2), 0.32, h, ("ff4a2a", "ffb43a")[x == 0], top=0.02, sides=6, bevel=0, glow=3)

    def demon(k):
        person(k, "ff6a3a", "8c1f1f", "3a1420", None, eyes="fff3b8"); arm(k, "ffb43a"); pads(k, "3a1420", 1.3, "ffb43a")
        for s in (-1, 1): k.cyl((s * 0.6, -0.1, 5.5), 0.24, 1.0, "3a1420", rot=(0, s * 28, 0), top=0.02, sides=8, bevel=0)

    def galaxy(k):
        person(k, "5a35c8", "2a1670", "1c0f50", "b46bff", eyes="ffffff"); arm(k, "d79bff"); rng = random.Random(3)
        for _ in range(26): k.ball((rng.uniform(-1.9, 1.9), -0.56, rng.uniform(0.4, 4.0)), rng.uniform(0.06, 0.16), ("ffffff", "ff9ae8", "8fe4ff")[_ % 3], glow=4)
        k.ring((0, 0, 3.0), 2.3, 0.1, "ff9ae8", rot=(18, 14, 0), glow=2)

    def astro(k):
        person(k, SKIN, "f0f2ff", "c9cdf0", HAIR); arm(k, "b46bff"); k.ball((0, 0, 4.75), 2.0, "b8d8ff", see=0.3, rough=0.05)
        k.box((0, 0.8, 3.2), (1.6, 0.7, 1.7), "8a4df0", bevel=0.15); k.box((0, -0.55, 3.1), (1.0, 0.15, 0.6), "8a4df0", bevel=0.05, glow=0.7)
        for s in (-1, 1): k.cyl((s * 0.45, 0.85, 2.0), 0.3, 0.7, "ff9ae8", top=0.05, rot=(180, 0, 0), glow=3, bevel=0)

    return [("SLIMY: JELLY", slime), ("GOLDEN: STATUE", gold), ("FROZEN: ICE SPIKES", ice), ("LAVA: CRACKED ROCK", lava), ("GALAXY: STARLIGHT", galaxy),
            ("SLIMY: MUSHROOM", shroom), ("GOLDEN: KING", king), ("FROZEN: YETI", yeti), ("LAVA: FIRE IMP", demon), ("GALAXY: ASTRONAUT", astro)], 5, 7.2, 7.4, 3.2, 10


def enemies():
    def bandit(k, r):
        person(k, "e0a878", ("b5533c", "7a8a3a", "5a4632")[r], "4a3a2c", None, eyes=NIGHT, mouth="zig")
        k.box((0, -0.35, 4.35), (1.3, 0.75, 0.45), RED, bevel=0.08); k.cyl((0, 0, 5.2), 0.75, 0.35, RED, bevel=0.1); k.box((0.75, 0.3, 5.1), (0.5, 0.2, 0.3), RED, rot=(0, 30, 0), bevel=0.05)
        if r == 2: k.ball((0, -0.3, 2.9), (2.7, 2.2, 2.3), "8a6a48"); k.box((0, 0, 2.2), (2.9, 1.9, 0.35), NIGHT, bevel=0.05)

    def shroom(k, r):
        c = ("d8453c", "8a4fc4", "e08a2c")[r]; w = (1, 0.85, 1.35)[r]
        k.cyl((0, 0, 1.6), 0.95 * w, 3.2, "f4e6cc", top=0.7 * w, bevel=0.2)
        k.ball((0, 0, 3.6), (4.0 * w, 4.0 * w, (2.4, 3.2, 2.0)[r]), c, rough=0.4)
        for a in range(20, 380, 72): k.ball((1.35 * w * math.cos(R(a)), 1.35 * w * math.sin(R(a)), 4.35), 0.6, "fff6e2")
        for s in (-1, 1): k.ball((s * 0.35, -0.85 * w, 2.0), (0.24, 0.2, 0.42), NIGHT); k.box((s * 0.36, -0.9 * w, 2.36), (0.5, 0.12, 0.12), NIGHT, rot=(0, -s * 24, 0), bevel=0.02); k.ball((s * 1.15 * w, -0.2, 1.7), (0.6, 0.6, 1.1), "f4e6cc"); k.ball((s * 0.5, -0.2, 0.2), (0.9, 1.1, 0.5), "8a5230")

    def cactus(k, r):
        c = ("4f9a4a", "6fae3f", "3a7f58")[r]; w = (1, 0.8, 1.4)[r]
        k.cyl((0, 0, 2.3), 0.95 * w, 4.4, c, bevel=0.45, sides=12)
        for s in (-1, 1): k.cyl((s * 1.35 * w, 0, 2.4), 0.38, 1.3, c, rot=(0, 90, 0), bevel=0.12); k.cyl((s * 1.9 * w, 0, 3.0), 0.4, 1.7, c, bevel=0.18); k.box((s * 0.4, -0.95 * w, 3.3), (0.42, 0.12, 0.3), "ffe27a", rot=(0, s * 20, 0), bevel=0.02, glow=2)
        k.box((0, -0.95 * w, 2.6), (0.9, 0.12, 0.3), NIGHT, bevel=0.03)
        for a in range(0, 360, 40):
            for z in (1.0, 2.0, 3.8): k.cyl((0.98 * w * math.cos(R(a + z * 9)), 0.98 * w * math.sin(R(a + z * 9)), z), 0.05, 0.4, "fff6d8", rot=(0, 90, a + z * 9), top=0, sides=5, bevel=0)
        k.cyl((0, 0, 4.7), 1.5, 0.16, "c98a4a", bevel=0.05); k.cyl((0, 0, 5.1), 0.8, 0.8, "c98a4a", bevel=0.15)

    def frost(k, r):
        w = (1, 0.85, 1.4)[r]
        for z, s_ in ((0.95, 2.3), (2.6, 1.9), (4.1, 1.5)): k.ball((0, 0, z), (s_ * w, s_ * w, s_), SNOW, rough=1)
        for s in (-1, 1): k.box((s * 0.3, -0.7 * w, 4.3), (0.3, 0.14, 0.24), "2f9bff", rot=(0, s * 24, 0), bevel=0.02, glow=3); k.box((s * 1.3 * w, -0.1, 2.9), (1.5, 0.2, 0.2), WOOD, rot=(0, s * -24, 0), bevel=0.04)
        k.cyl((0, -1.0, 4.0), 0.16, 0.9, "ff8a3a", rot=(90, 0, 0), top=0.01, bevel=0)
        for i in range(5): crystal(k, ((i - 2) * 0.34, 0.1, 4.65), (0, (i - 2) * 16, 0), 1.0 if r != 2 else 1.4, 0.18, "8fd4ff", glow=0.5)
        k.box((0, -0.05, 3.4), (1.6 * w, 1.6 * w, 0.32), ("d8453c", "3f8cff", "6a4fc4")[r], bevel=0.1)

    def ember(k, r):
        w = (1, 0.8, 1.4)[r]
        k.ball((0, 0, 2.3), (2.8 * w, 2.4 * w, 3.0), "33262e", rough=0.9)
        for a, z in ((-40, 1.8), (10, 2.9), (50, 2.0), (-10, 1.4)): k.sub(rot=(0, 0, a)).box((0, -1.17 * w, z), (0.9, 0.16, 0.16), "ff7a24", rot=(0, a, 0), bevel=0, glow=4)
        for s in (-1, 1): k.ball((s * 0.45, -1.05 * w, 2.7), (0.45, 0.25, 0.4), "ffe27a", glow=4); k.ball((s * 1.6 * w, -0.2, 1.9), (0.8, 0.8, 1.5), "33262e"); k.ball((s * 0.6, 0, 0.35), (0.9, 1.1, 0.7), "33262e")
        for x, h in ((-0.6, 1.2), (0, 2.0), (0.6, 1.2)): k.cyl((x, 0, 3.5 + h / 2), 0.42, h, ("ff4a2a", "ffb43a")[x == 0], top=0.02, sides=6, bevel=0, glow=2.5)

    def ghost(k, r):
        c = ("cfe6ff", "d9c8ff", "bff0e0")[r]; w = (1, 0.85, 1.4)[r]; kw = dict(see=0.75, glow=0.25)
        k.ball((0, 0, 3.6), (2.6 * w, 2.2 * w, 2.8), c, **kw); k.cyl((0, 0, 2.3), 1.5 * w, 2.6, c, top=1.28 * w, bevel=0, **kw)
        for a in range(0, 360, 60): k.cyl((1.0 * w * math.cos(R(a)), 1.0 * w * math.sin(R(a)), 0.7), 0.05, 1.0, c, top=0.5 * w, bevel=0, **kw)
        for s in (-1, 1): k.ball((s * 0.42 * w, -1.1 * w, 3.9), (0.45, 0.25, 0.65), "3a2a6a"); k.ball((s * 1.6 * w, -0.5, 2.8), (0.8, 0.8, 1.2), c, rot=(-40, 0, 0), **kw)
        k.ball((0, -1.15 * w, 3.1), (0.5, 0.2, 0.5), "3a2a6a"); k.cyl((0, 0, 5.0), 0.8 * w, 0.3, "6a5a8a", bevel=0.05)

    def with_gear(body, r):
        def draw(k):
            body(k, r)
            if r == 0: sword(k.sub((-1.6, -0.7, 2.2)), "dfe6ee", RED)
            elif r == 1: bow(k.sub((1.6, -0.9, 2.6)), "6a4428", RED, size=0.95)
            else: shield(k.sub((0, -2.0, 1.9)), "4a3a55", "c9b8d8", RED, 2.7, 2.2)
        return draw
    kinds = (("BANDITS", bandit), ("MUSHROOMS", shroom), ("CACTUS GANG", cactus), ("SNOW TROOPS", frost), ("EMBERS", ember), ("GHOSTS", ghost))
    return [((f"{i + 1}. {n}" if r == 0 else ("", "archer", "tank")[r]), with_gear(b, r)) for r in range(3) for i, (n, b) in enumerate(kinds)], 6, 6.6, 6.6, 2.9, 10


def weapons():
    def b1(k): bow(k.sub((0, 0, 2.8), (0, 0, 70)), size=1.25)
    def b2(k):
        bow(k.sub((0, 0, 2.8), (0, 0, 70)), "ffd23f", "ff8a3a", 0.8, 1.25)
        for s in (-1, 1): flat(k.sub((1.1, 0, 2.8 + s * 1.2), (0, -s * 40, 0)), [(0, -0.3), (1.7, 0), (0, 0.3)], 0.1, "ffffff", 0.02)
    def b3(k):
        bow(k.sub((0, 0, 2.8), (0, 0, 70)), "9fe4ff", "4db4ff", 0.5, 1.25)
        for z in (0.9, 1.7, 3.9, 4.7): crystal(k, (1.35 - abs(z - 2.8) * 0.35, 0, z), (0, 70 if z > 2.8 else 110, 0), 0.9, 0.2, "d8f6ff", glow=0.8)
    def b4(k):
        bow(k.sub((0, 0, 2.8), (0, 0, 70)), "5fae3f", "ff6fae", 0, 1.25)
        for z in (1.2, 2.0, 3.6, 4.4): k.ball((1.35 - abs(z - 2.8) * 0.35, -0.2, z), (0.7, 0.4, 0.4), LEAF, rot=(0, 30, 0)); k.ball((1.5 - abs(z - 2.8) * 0.35, -0.4, z), 0.32, "ff9ac8")
    def s1(k): shield(k.sub((0, 0, 2.8), scale=1.45), "3f8cff", GOLD, "ffffff")
    def s2(k):
        k.cyl((0, 0, 2.7), 2.1, 0.5, "9a8f82", rot=(90, 0, 0), sides=9, bevel=0.12); k.cyl((0, -0.25, 2.7), 1.5, 0.3, "7f766b", rot=(90, 0, 0), sides=9, bevel=0.08); k.ball((0, -0.4, 2.7), 1.1, LEAF, glow=0.6)
        for a in range(0, 360, 60): k.ball((1.75 * math.cos(R(a)), -0.3, 2.7 + 1.75 * math.sin(R(a))), 0.4, "d9cdb8")
    def s3(k):
        shield(k.sub((0, 0, 2.8), scale=1.45), "ffcf4a", "fff0b0", None, **G)
        k.ball((0, -0.35, 3.2), (1.3, 0.6, 1.2), "ffb43a"); [k.ball((s * 0.32, -0.7, 3.4), 0.24, NIGHT) for s in (-1, 1)]
        for a in range(0, 360, 30): k.sub((0, -0.3, 3.2), (0, a, 0)).cyl((0, 0, 0.9), 0.24, 0.7, "e0703a", top=0.02, sides=5, bevel=0)
    def s4(k):
        k.box((0, 0, 2.7), (2.9, 0.35, 4.4), "8fe4ff", see=0.45, bevel=0.2, rough=0.05, glow=0.3)
        for s in (-1, 1): k.box((s * 1.5, 0, 2.7), (0.3, 0.5, 4.7), "eef3fb", bevel=0.1, **G)
        for z in (0.4, 5.0): k.box((0, 0, z), (3.2, 0.5, 0.3), "eef3fb", bevel=0.1, **G)
        k.box((0, -0.25, 2.7), (0.4, 0.1, 1.7), "ffffff", glow=2); k.box((0, -0.25, 2.7), (1.7, 0.1, 0.4), "ffffff", glow=2)
    def t1(k): staff(k.sub((0, 0, 2.7)), "6b4a9a", "8fe4ff")
    def t2(k):
        k.cyl((0, 0, 2.2), 0.16, 4.4, "e8f7ff", bevel=0.03); [crystal(k, (x, 0, 4.2), (0, a, 0), l, 0.3, "7ff0d8", glow=1.2) for x, a, l in ((0, 0, 1.8), (-0.3, -30, 1.1), (0.3, 30, 1.1))]
    def t3(k):
        k.cyl((0, 0, 2.3), 0.16, 4.6, WOOD, bevel=0.03); k.ring((0, 0, 5.0), 0.85, 0.12, GOLD, rot=(90, 0, 0), **G); flat(k.sub((0, 0, 5.0)), star(0.65, 0.3), 0.14, "fff3b8", 0.03, glow=2.5)
    def t4(k):
        for i in range(12): k.box((math.sin(i * 0.7) * 0.15, 0, i * 0.4 + 0.2), (0.3, 0.3, 0.5), WOOD, rot=(0, math.sin(i * 0.7 + 1.5) * 16, 0), bevel=0.06)
        for s in (-1, 1): k.box((s * 0.45, 0, 5.0), (0.22, 0.22, 1.1), WOOD, rot=(0, s * 24, 0), bevel=0.05)
        k.ball((0, 0, 5.3), 0.8, "ff9ae8", glow=2)
    return [("BOW: FOREST", b1), ("BOW: SUN WING", b2), ("BOW: ICE", b3), ("BOW: FLOWER VINE", b4), ("SHIELD: KNIGHT STAR", s1), ("SHIELD: MOSS STONE", s2), ("SHIELD: LION SUN", s3), ("SHIELD: LIGHT WALL", s4),
            ("STAFF: STAR ORB", t1), ("STAFF: CRYSTAL", t2), ("STAFF: STAR RING", t3), ("STAFF: TWISTED WOOD", t4)], 4, 6.4, 6.4, 2.9, 8


def prize(k):
    k.box((0, 2, 0.4), (3, 3, 0.8), "343a4e", bevel=0.1)
    for x in (-1.2, 1.2):
        for y in (0.8, 3.2): k.cyl((x, y, 2.4), 0.14, 3.4, GOLD, **G)
    k.box((0, 2, 4.2), (3, 3, 0.4), GOLD, bevel=0.1, **G); person(k.sub((0, 2, 0.8), scale=0.6), "aee8ff", "8fd4ff", "6fbcf0", None)


def pine(k, x, y, s, leaf="3f7f4a", snow=False, n=3):
    k = k.sub((x, y, 0), scale=s); k.cyl((0, 0, 1), 0.5, 2, WOOD, bevel=0.05, sides=8)
    for i in range(n):
        w, z = 2.6 - i * 0.65, 2.6 + i * 1.6
        k.cyl((0, 0, z), w, 2.2, leaf, top=0.15, sides=8, bevel=0.06)
        if snow: k.cyl((0, 0, z + 0.45), w * 0.72, 1.5, SNOW, top=0.12, sides=8, bevel=0.08)


def wallring(k, r, n, draw, gap=70):
    for i in range(n):
        a = -90 + gap / 2 + (360 - gap) * i / (n - 1)
        draw(k.sub((r * math.cos(R(a)), r * math.sin(R(a)), 0), (0, 0, a + 90)), i)


def camps():
    def ground(k, c, edge): k.cyl((0, 0, -0.2), 11, 0.6, edge, bevel=0.1, sides=14); k.cyl((0, 0, 0.05), 10.2, 0.4, c, bevel=0.1, sides=14)
    def pirate(k):
        ground(k, "e2c58a", "b9975c"); prize(k)
        wallring(k, 9.3, 15, lambda p, i: (p.cyl((0, 0, 1.7), 0.5, 3.4 + i % 2 * 0.7, "9a6a3e", top=0.08, sides=6, bevel=0)))
        for x, y, c in ((-5.5, 3, RED), (5.5, 3, "f0a83a")): k.cyl((x, y, 2.4), 3, 4.4, c, top=0.1, sides=6, bevel=0.05); k.box((x, y, 5.2), (0.1, 0.1, 1.6), WOOD); k.box((x + 0.7, y, 5.7), (1.3, 0.06, 0.7), NIGHT)
        k.cyl((0, -4.5, 0.5), 1.2, 0.5, STONE_, sides=8); k.cyl((0, -4.5, 1.4), 0.8, 1.7, "ff8a2b", top=0.02, sides=6, bevel=0, glow=4)
    def treehouse(k):
        ground(k, "7fc24a", "5a8f38"); prize(k)
        for x, y in ((-6.5, 3.5), (6.5, 3.5)):
            k.cyl((x, y, 4), 1.1, 8, WOOD, bevel=0.1, sides=8); k.cyl((x, y, 5.2), 2.8, 0.4, "b07a48", sides=8); k.box((x, y, 6.6), (3, 3, 2.4), "c98f58", bevel=0.1); k.cyl((x, y, 8.9), 3, 2.4, LEAF, top=0.1, sides=8, bevel=0.1)
        k.box((0, 3.5, 5.2), (8, 1.2, 0.2), "b07a48"); wallring(k, 9.4, 11, lambda p, i: p.ball((0, 0, 0.9), (2.6, 1.8, 2.4), (LEAF, "4a9636")[i % 2], rough=0.95))
    def mush(k):
        ground(k, "c98a4a", "8a5a30"); prize(k)
        for x, y, s, c in ((-6, 3, 1.2, "d8453c"), (6, 3.6, 1.0, "8a4fc4"), (0, 7.5, 1.3, "e08a2c")): m = k.sub((x, y, 0), scale=s); m.cyl((0, 0, 1.8), 1.7, 3.6, "f4e6cc", bevel=0.2); m.ball((0, 0, 4.2), (6, 6, 3.4), c, rough=0.4); m.box((0, -1.65, 1.2), (1.1, 0.2, 2.0), WOOD, bevel=0.2); [m.ball((2 * math.cos(R(a)), 2 * math.sin(R(a)), 5.2), 0.9, "fff6e2") for a in range(0, 360, 72)]
        wallring(k, 9.4, 13, lambda p, i: (p.cyl((0, 0, 0.8), 0.3, 1.6, "f4e6cc"), p.ball((0, 0, 1.7), (1.7, 1.7, 1.0), ("d8453c", "e08a2c")[i % 2])))
    def logs(k):
        ground(k, "b5763a", "7a4c26"); prize(k); wallring(k, 9.3, 12, lambda p, i: [p.cyl((0, 0, z), 0.6, 4.4, ("8a5230", "9c6238")[i % 2], rot=(0, 90, 0), sides=8, bevel=0.05) for z in (0.6, 1.7, 2.8)])
        for x in (-6, 6): k.box((x, 3.5, 2), (4, 4, 4), "9c6238", bevel=0.1); k.cyl((x, 3.5, 5.3), 3.6, 2.6, "d0662c", top=0.1, sides=4, rot=(0, 0, 45), bevel=0.05); pine(k, x * 1.25, 8, 0.9, "e08a2c")
    def desert(k):
        ground(k, "e8a86a", "b8683a"); prize(k)
        for x, y, h in ((-6.8, 4, 8), (6.8, 4, 6.5), (0, 8, 7)): k.cyl((x, y, h / 2), 2.4, h, "c9693e", top=1.6, sides=7, bevel=0.2); k.cyl((x, y, h * 0.6), 2.15, 0.8, "e08a56", sides=7); k.cyl((x, y, h + 0.4), 2.2, 0.8, WOOD, sides=7); k.box((x, y, h + 1.6), (0.12, 0.12, 2), WOOD); k.box((x + 0.8, y, h + 2.2), (1.5, 0.06, 0.8), "ffd23f")
        wallring(k, 9.4, 11, lambda p, i: p.box((0, 0, 1.2), (3.6, 1.2, 2.4 + i % 3 * 0.5), "d67f4e", rot=(0, i % 3 * 3 - 3, 0), bevel=0.25))
    def bones(k):
        ground(k, "dca066", "a65a34"); prize(k); wallring(k, 9.2, 9, lambda p, i: p.sub(rot=(16, 0, 0)).cyl((0, 0, 3), 0.55, 6, "f4ead2", top=0.12, bevel=0.1, sides=8))
        k.ball((0, 7.8, 2.6), (5.4, 5, 4.6), "f4ead2"); [k.ball((s * 1.2, 5.6, 3), (1.3, 0.8, 1.4), NIGHT) for s in (-1, 1)]; [k.cyl((s * 3, 7.5, 4.6), 0.7, 3.4, "e8d9b8", rot=(0, s * 60, 0), top=0.05, bevel=0) for s in (-1, 1)]
        for x in (-5.5, 5.5): k.cyl((x, 2, 1.8), 2.4, 3.4, "b5533c", top=0.1, sides=5, bevel=0.05)
    def igloo(k):
        ground(k, SNOW, "bcd8ee"); prize(k)
        for x, y, s in ((-6, 3, 1), (6, 3, 1), (0, 8, 1.3)): m = k.sub((x, y, 0), scale=s); m.ball((0, 0, 0.4), (6, 6, 6.4), "e6f5ff", rough=0.5); m.cyl((0, -2.8, 0.9), 1.2, 2, "cfe8fa", rot=(90, 0, 0)); m.cyl((0, -3.82, 0.9), 0.85, 0.1, "2a4668", rot=(90, 0, 0)); [m.ring((0, 0, z), math.sqrt(max(0.1, 9 - (z - .4) ** 2)), 0.05, "a8cfe8") for z in (1.2, 2.2, 3)]
        wallring(k, 9.4, 12, lambda p, i: p.box((0, 0, 0.9), (3.2, 1.4, 1.8 + i % 2 * 0.8), ("d8efff", "f4fbff")[i % 2], bevel=0.2))
    def icefort(k):
        ground(k, "e6f5ff", "9cc4e6"); prize(k); wallring(k, 9.2, 13, lambda p, i: crystal(p, (0, 0, 0), (6, i % 3 * 8 - 8, 0), 5 + i % 3 * 1.6, 1.0, ("8fd4ff", "bfe9ff", "6fbcf0")[i % 3], glow=0.25))
        for x in (-5.8, 5.8): k.cyl((x, 3, 3.4), 1.9, 6.8, "bfe0f6", bevel=0.2, sides=8); k.cyl((x, 3, 8.2), 2.4, 3.2, "3f7fd0", top=0.05, sides=8, bevel=0.05); k.ball((x, 3, 7), (4.4, 4.4, 0.9), SNOW, rough=1)
    return [("MEADOW: PIRATE TENTS", pirate), ("WOODS: MUSHROOM VILLAGE", mush), ("CANYON: ROCK TOWERS", desert), ("SNOW: IGLOOS", igloo),
            ("MEADOW: TREE HOUSES", treehouse), ("WOODS: LOG FORT", logs), ("CANYON: GIANT BONES", bones), ("SNOW: ICE CASTLE", icefort)], 4, 24, 20, 3.6, 32


def lairs():
    def base(k, c, edge): k.cyl((0, 0, -0.6), 13.5, 1.4, edge, bevel=0.2, sides=18); k.cyl((0, 0, 0.1), 12.4, 0.3, c, bevel=0.05, sides=18)
    def volcano(k):
        base(k, "4a3540", "2c2028"); wallring(k, 12, 13, lambda p, i: p.cyl((0, 0, 3), 2.6, 6 + i % 3 * 2, ("3a2a34", "4a3540")[i % 2], top=0.5, sides=6, bevel=0.1), 60)
        for a in range(0, 360, 45): k.sub(rot=(0, 0, a)).box((0, 7, 0.3), (0.7, 7, 0.12), "ff7a24", rot=(0, 0, 14), bevel=0, glow=3)
        k.cyl((0, 0, 0.32), 3.6, 0.2, "ffb43a", glow=2.5, sides=14); k.cyl((0, 9, 5), 5, 10, "3a2a34", top=2, sides=9, bevel=0.2); k.cyl((0, 9, 10.2), 1.9, 0.5, "ffb43a", glow=4, sides=9)
    def arena(k):
        base(k, "e8c88a", "8a93a8"); wallring(k, 12, 15, lambda p, i: (p.box((0, 0, 1.6), (4.6, 2.2, 3.2), "c9b8a0", bevel=0.1), p.box((0, 0.9, 4.2), (4.6, 1.2, 2.2), "b5a48c", bevel=0.1), p.box((0, -1.12, 1.8), (1.4, 0.1, 2.6), ("d8453c", "3f8cff")[i % 2], bevel=0.03)), 50)
        k.ring((0, 0, 0.35), 6, 0.2, "ffffff"); [(k.cyl((s * 6, -11, 4), 0.9, 8, "c9b8a0", bevel=0.1, sides=8), k.cyl((s * 6, -11, 8.6), 1.1, 1.2, "ff8a2b", top=0.1, sides=6, bevel=0, glow=4)) for s in (-1, 1)]
    def temple(k):
        base(k, "6a55a8", "3a2c70"); [k.cyl((0, 0, 0.3 + i * 0.5), 9 - i * 2, 0.6, ("7a64c0", "8f78d8")[i % 2], sides=8, bevel=0.1) for i in range(3)]
        for i, a in enumerate(range(0, 360, 45)): x, y = 11 * math.cos(R(a + 22)), 11 * math.sin(R(a + 22)); h = (10, 5, 8, 10, 3, 10, 7, 10)[i]; k.cyl((x, y, h / 2), 1.0, h, "c9bdf0", bevel=0.1, sides=8); crystal(k, (x, y, h + 0.8), (0, 0, 0), 2, 0.5, "ff9ae8", glow=1.5)
        k.ring((0, 6, 7), 4.2, 0.5, "c9bdf0", rot=(90, 0, 0)); k.cyl((0, 6, 7), 3.8, 0.2, "b46bff", rot=(90, 0, 0), glow=2)
    def jungle(k):
        base(k, "6f9a4a", "4a5a3a"); [k.box((0, 9.5 - i * 1.4, 1.2 + (2 - i) * 1.8), (12, 3.4, 2.4), ("8d9a7a", "7c8a6c")[i % 2], bevel=0.2) for i in range(3)]
        k.box((0, 9.8, 8), (7, 3, 6), "8d9a7a", bevel=0.4); [k.ball((s * 1.7, 8.2, 9), (1.4, 0.8, 1.4), "ffd23f", glow=2) for s in (-1, 1)]; k.box((0, 8.2, 6.6), (4, 0.6, 1.4), NIGHT, bevel=0.2)
        wallring(k, 11.8, 12, lambda p, i: (p.cyl((0, 0, 2.5 + i % 3), 1.0, 5 + i % 3 * 2, "9aa888", bevel=0.15, sides=8), p.ball((0, 0, 5.4 + i % 3 * 2), (3.2, 3.2, 1.6), LEAF, rough=0.95)), 80)
    def frozen(k):
        base(k, "cfefff", "7fb4dc"); wallring(k, 11.8, 14, lambda p, i: crystal(p, (0, 0, 0), (-14, i % 3 * 8 - 8, 0), 6 + i % 4 * 2, 1.5, ("8fd4ff", "bfe9ff", "6fbcf0")[i % 3], glow=0.2), 60)
        k.ring((0, 0, 0.3), 7, 0.15, "ffffff", glow=1); k.sub((0, 9, 0)).cyl((0, 0, 1.4), 4, 2.6, SNOW, bevel=0.4, sides=10); crystal(k, (0, 10.5, 2), (0, 0, 0), 9, 1.8, "d8f6ff", glow=0.4)
    return [("VOLCANO THRONE", volcano), ("OLD ARENA", arena), ("STAR TEMPLE", temple), ("JUNGLE RUIN", jungle), ("FROZEN BOWL", frozen)], 5, 30, 26, 4.2, 32


def signs():
    def post(k, h=4): k.cyl((0, 0.15, h / 2), 0.22, h, WOOD, bevel=0.04)
    def words(k, z, c="ffffff", y=-0.3): k.text((0, y, z + 0.4), "LEVEL 2", 0.75, c); k.text((0, y, z - 0.45), "Golden clone", 0.42, c)
    def a(k): post(k); [k.box((0, 0, 3.4 + d), (4.2, 0.35, 0.85), ("c98f58", "b57a45")[i % 2], rot=(0, i * 2 - 2, 0), bevel=0.08) for i, d in enumerate((-0.9, 0, 0.9))]; words(k, 3.4)
    def b(k): k.box((0, 0, 2.6), (3.8, 1.0, 5.0), STONE_, bevel=0.5); k.box((0, -0.5, 3.0), (3.0, 0.12, 2.6), "5a6078", bevel=0.1); k.ball((-1.2, 0, 5.0), (2, 1.3, 0.6), LEAF); words(k, 3.1, "ffe27a", -0.6)
    def c(k): [k.cyl((s * 2, 0, 3), 0.2, 6, WOOD) for s in (-1, 1)]; k.cyl((0, 0, 5.8), 0.16, 4.6, WOOD, rot=(0, 90, 0)); flat(k.sub((0, 0, 3.6)), [(-1.8, 2), (1.8, 2), (1.8, -1.2), (0, -2), (-1.8, -1.2)], 0.08, RED, 0.02); words(k, 3.9)
    def d(k): k.cyl((0, 0, 0.4), 1.2, 0.8, "343a4e", bevel=0.1); k.box((0, 0, 3.4), (4.2, 0.2, 2.8), "4db4ff", see=0.45, glow=0.5, bevel=0.1); k.ring((0, 0, 0.9), 0.9, 0.08, "7af0ff", glow=4); words(k, 3.4)
    def e(k): post(k, 3); shield(k.sub((0, 0, 3.8), scale=1.5), "3f8cff", GOLD); words(k, 4.0, "ffffff", -0.55)
    return [("WOOD PLANKS", a), ("CARVED STONE", b), ("HANGING BANNER", c), ("HOLOGRAM", d), ("SHIELD", e)], 5, 6.6, 6.8, 3.1, 10


def trees():
    def w1(k): pine(k, 0, 0, 1.0, "3f8a6a", True)
    def w2(k): pine(k, 0, 0, 0.95, "8fc8ec", True, 4)
    def w3(k):
        k.cyl((0, 0, 2.4), 0.5, 4.8, "dfe8f2", top=0.3, sides=8); [k.sub((0, 0, 3 + i * 0.5), (0, 0, i * 85)).cyl((1, 0, 0.8), 0.2, 2.8, "dfe8f2", rot=(0, 50, 0), top=0.08, sides=6) for i in range(5)]; rng = random.Random(1)
        for i in range(9): k.ball((rng.uniform(-2, 2), rng.uniform(-1.4, 1.4), rng.uniform(5, 7)), rng.uniform(1.3, 2.2), SNOW, rough=1)
    def w4(k): [crystal(k, (x, y, 0), (0, a, 0), l, w, c, glow=0.3) for x, y, a, l, w, c in ((0, 0, 0, 7.2, 1.0, "8fd4ff"), (-1, 0, -22, 4.4, 0.7, "bfe9ff"), (1, 0.3, 24, 4.8, 0.7, "6fbcf0"), (0.4, -0.8, 12, 2.6, 0.5, "d8f6ff"))]; k.ball((0, 0, 0), (5, 4, 1), SNOW, rough=1)
    def w5(k): k.cyl((0, 0, 1.2), 0.5, 2.4, WOOD, sides=8); [k.ball((0, 0, z), (s, s, s * 0.8), SNOW, rough=1) for z, s in ((3, 4.6), (4.9, 3.5), (6.4, 2.3))]; [k.ball((2 * math.cos(a), 2 * math.sin(a) - 0.2, 3), 0.4, RED, glow=0.6) for a in (3.6, 4.4, 5.2, 5.9)]
    def m1(k): k.cyl((0, 0, 1.6), 0.6, 3.2, WOOD, top=0.4, sides=8); [k.ball(p, s, c, rough=0.95) for p, s, c in (((0, 0, 4.9), 4.2, "6fc244"), ((-1.6, 0, 4.0), 2.8, "5fae3f"), ((1.6, 0.2, 4.2), 3.0, "7fd050"))]
    def m2(k): k.cyl((0, 0, 2.2), 0.45, 4.4, "f0ece2", sides=8); [k.box((0.1, -0.42, z), (0.4, 0.1, 0.12), NIGHT, bevel=0) for z in (1, 1.9, 2.9)]; [k.cyl((0, 0, 4.2 + i * 1.1), 2.0 - i * 0.45, 1.5, ("ffd23f", "f0a83a")[i % 2], sides=8, bevel=0.3) for i in range(3)]
    def a1(k): k.cyl((0, 0, 1.8), 0.7, 3.6, "6a3f24", top=0.4, sides=8); [k.ball(p, s, c, rough=0.95) for p, s, c in (((0, 0, 5.2), 4.0, "e0602c"), ((-1.7, 0, 4.2), 2.8, "f0a83a"), ((1.7, 0, 4.4), 2.8, "d8453c"))]
    def c1(k): k.cyl((0, 0, 3), 0.9, 6, "4f9a4a", bevel=0.4, sides=10); [(k.cyl((s * 1.3, 0, 2.6 + s * 0.5), 0.4, 1.4, "4f9a4a", rot=(0, 90, 0)), k.cyl((s * 1.9, 0, 3.6 + s * 0.5), 0.45, 2.2, "4f9a4a", bevel=0.2)) for s in (-1, 1)]; k.ball((0, 0, 6.1), 0.9, "ff6fae")
    def b1(k): k.cyl((0, 0, 1.8), 0.7, 3.6, "2c2028", top=0.4, sides=7); [k.sub((0, 0, 2.6), (0, 0, i * 72)).cyl((1.1, 0, 1.2), 0.25, 3.4, "2c2028", rot=(0, 45, 0), top=0.05, sides=6) for i in range(5)]; [k.ball((2.4 * math.cos(R(i * 72)), 2.4 * math.sin(R(i * 72)), 5.1), 0.8, "ff7a24", glow=3) for i in range(5)]
    return [("WINTER: SNOWY PINE", w1), ("WINTER: BLUE FIR", w2), ("WINTER: SNOW CLOUD", w3), ("WINTER: ICE CRYSTAL", w4), ("WINTER: SNOWBALL BERRY", w5),
            ("MEADOW: PUFFY", m1), ("MEADOW: GOLD BIRCH", m2), ("WOODS: AUTUMN", a1), ("CANYON: CACTUS", c1), ("CRATER: EMBER TREE", b1)], 5, 7.4, 8.4, 3.7, 12


def shops():
    def egg(k, z, s, c, spots):
        k.ball((0, 0, z), (s, s, s * 1.3), c, rough=0.25)
        for i in range(11): l = 1 - 2 * (i + .5) / 11; q = math.sqrt(1 - l * l); a = i * 2.4; k.ball((q * math.cos(a) * s * .47, q * math.sin(a) * s * .47, z + l * s * .61), s * .2, spots[i % len(spots)])
    def e1(k): [k.sub((0, 0, 0.7), (0, 0, i * 25)).box((0, -1.6, i % 3 * 0.2), (2.6, 0.3, 0.3), ("e2b254", "c48c3a")[i % 2], rot=(0, i % 3 * 8 - 8, 0)) for i in range(15)]; egg(k, 2.8, 3.2, "fff4dc", ("6ee65a", "ffc832", "78d7ff"))
    def e2(k): k.cyl((0, 0, 0.6), 1.9, 1.2, "343a4e", bevel=0.1); k.cyl((0, 0, 3.2), 1.7, 4.4, "8fe4ff", see=0.25, rough=0.05); k.cyl((0, 0, 5.6), 1.9, 0.6, GOLD, **G); egg(k, 3.0, 2.2, "b46bff", ("ffffff", "ff9ae8"))
    def e3(k): egg(k, 2.6, 3.4, "ffc531", ("fff3b8", "ff8a3a")); [k.sub((0, 0.6, 3), (0, s * 60, 0)).box((0, 0, 2.2), (1.0, 0.16, 2.8), "ffffff", bevel=0.1) for s in (-1, 1)]; k.cyl((0, 0, 0.3), 2.0, 0.6, "8d93a5", sides=8, bevel=0.1)
    def stall(k, a, b, top):
        k.box((0, 0.6, 1.0), (5.2, 2.2, 2.0), WOOD, bevel=0.1); [k.cyl((s * 2.5, 0.4, 2.8), 0.16, 5.6, WOOD) for s in (-1, 1)]
        for i in range(7): k.box((-2.4 + i * 0.8, -0.1, 5.4), (0.8, 3.4, 0.2), (a, b)[i % 2], rot=(20, 0, 0), bevel=0.04)
        k.box((0, -0.9, 6.6), (3.6, 0.3, 1.0), NIGHT, bevel=0.1); k.text((0, -1.1, 6.6), top, 0.72, "ffe27a", glow=2)
    def s1(k): stall(k, RED, "ffffff", "SHOP"); [k.ball((x, -0.2, 2.4), 0.8, c) for x, c in ((-1.6, GOLD), (0, "8fe4ff"), (1.6, "ff9ae8"))]
    def s2(k): stall(k, "6a55e0", "ffd23f", "EGGS"); [egg(k.sub((x, -0.2, 2.0), scale=0.45), 1.2, 2.0, c, ("ffffff",)) for x, c in ((-1.6, "6ee65a"), (0, "ffc832"), (1.6, "b46bff"))]
    def s3(k): egg(k, 3.4, 5.2, "fff4dc", ("ff9ac8", "8fe4ff", "ffd23f")); k.box((0, -2.4, 1.2), (1.6, 0.8, 2.4), WOOD, bevel=0.3); [k.box((s * 1.4, -2.1, 4), (0.8, 0.4, 0.8), "ffe27a", bevel=0.1, glow=1.5) for s in (-1, 1)]; k.box((0, -2.95, 5.6), (4.4, 0.3, 1.0), NIGHT, bevel=0.1); k.text((0, -3.2, 5.6), "EGG HOUSE", 0.62, "ffe27a", glow=2)
    def s4(k): k.box((0, 1, 2), (5, 3.4, 4), "f0dcc0", bevel=0.2); k.cyl((0, 1, 5.4), 4, 3, "3f8cff", top=0.2, sides=4, rot=(0, 0, 45), bevel=0.1); k.box((0, -0.8, 1.4), (1.5, 0.2, 2.8), WOOD, bevel=0.1); [k.box((s * 1.7, -0.75, 2.4), (1.0, 0.1, 1.1), "ffe27a", glow=1.2) for s in (-1, 1)]; k.ball((0, -1, 5.0), (1.5, 0.3, 1.5), GOLD, **G); k.text((0, -1.2, 5.0), "SHOP", 0.5, NIGHT, glow=0)
    return [("EGG: NEST", e1), ("EGG: GLASS TUBE", e2), ("EGG: WINGED GOLD", e3), ("SHOP: STRIPED STALL", s1), ("EGG SHOP: STAR STALL", s2), ("EGG SHOP: EGG HOUSE", s3), ("SHOP: LITTLE HOUSE", s4)], 7, 7.2, 8.2, 3.5, 12


def bosses():
    def legs(k, c, foot, spots, w=1.5, h=3.6):
        for x, y in spots: k.cyl((x, y, h / 2), w, h, c, top=w * 1.15, bevel=0.3, sides=9); k.ball((x, y - 0.3, 0.5), (w * 2.7, w * 3, 1.3), foot)
    def eyes(k, x, y, z, c, s_=0.8):
        for s in (-1, 1): k.ball((s * x, y, z), (s_, s_ * 0.6, s_ * 0.8), c, glow=3); k.box((s * x, y - 0.1, z + s_ * 0.6), (s_ * 1.5, 0.5, 0.35), NIGHT, rot=(0, -s * 24, 0), bevel=0.1)
    def mammoth(k):
        legs(k, "7a5238", "5a3a28", ((-2.4, -1.5), (2.4, -1.5), (-2.4, 3), (2.4, 3))); k.ball((0, 1.2, 5.6), (7.6, 9, 6.4), "8a5f42", rough=1); k.ball((0, 0, 8), (5, 4.4, 3), "6a4430", rough=1)
        k.ball((0, -3.4, 6.6), (4.6, 4.2, 4.8), "8a5f42", rough=1); [k.ball((0, -5.4 - i * 0.12, 5.4 - i * 0.75), (1.7 - i * 0.17,) * 3, "9a6d4c") for i in range(6)]; eyes(k, 1.2, -5.2, 7.1, "8fe4ff")
        for s in (-1, 1): [k.ball((s * (1.7 + math.sin(i * 0.12) * 0.9), -5 - i * 0.16, 5.0 - math.sin(i * 0.16) * 1.9), 1.0 - i * 0.034, "fff6e2") for i in range(24)]; k.ball((s * 2.9, -2.8, 6.8), (1.0, 2.4, 3.2), "6a4430"); crystal(k, (s * 1.6, 1.5, 8), (0, s * 24, 0), 3, 0.7, "8fd4ff", glow=0.4)
    def scorpion(k):
        k.ball((0, 0.5, 2.6), (6, 7, 2.8), "c9693e"); [k.ball((0, 3.2 + i * 0.6, 3.2 + i * 1.25), 2.6 - i * 0.22, ("b5533c", "d67f4e")[i % 2]) for i in range(5)]; [k.ball((0, 4.8 - i * 1.5, 9 + math.sin(i) * 0.7), 1.9 - i * 0.15, ("b5533c", "d67f4e")[i % 2]) for i in range(3)]
        k.cyl((0, 0.2, 8.6), 0.9, 2.6, "b46bff", rot=(130, 0, 0), top=0.03, sides=8, bevel=0, glow=1.5); eyes(k, 0.8, -2.8, 3.3, "ffe27a", 0.7)
        for s in (-1, 1):
            for i in range(3): k.cyl((s * 3.8, i * 1.7 - 0.6, 2.4), 0.36, 3.6, "8c3f2a", rot=(0, s * 60, 0), sides=7); k.cyl((s * 5.4, i * 1.7 - 0.6, 1.3), 0.36, 3.2, "8c3f2a", rot=(0, s * -20, 0), top=0.36, sides=7)
            k.cyl((s * 3.2, -3, 2.8), 0.6, 3.2, "b5533c", rot=(60, 0, s * 30), sides=8); k.ball((s * 4.2, -5, 3), (2.6, 3.2, 2.0), "d67f4e"); [k.cyl((s * 4.2 + d, -7, 3), 0.6, 2.6, "c9693e", rot=(90, 0, d * 20), top=0.05, sides=7, bevel=0) for d in (-0.7, 0.7)]
    def ape(k):
        legs(k, "4d5a4a", "3a4438", ((-1.7, 1), (1.7, 1)), 1.3, 3); k.ball((0, 0.6, 5.6), (7, 5.4, 6.6), "5c6b58", rough=1); k.ball((0, -1.6, 5.8), (4.6, 2.2, 3.8), "8d9a86"); k.ball((0, -1.8, 9), (3.4, 3.2, 3.4), "5c6b58", rough=1); k.ball((0, -3.0, 8.3), (2.2, 1.4, 1.6), "8d9a86"); eyes(k, 0.7, -3.2, 9.3, "ffb43a", 0.6)
        for s in (-1, 1): k.ball((s * 4, -0.4, 7.2), (3.2, 3.2, 3), "5c6b58", rough=1); k.cyl((s * 4.6, -1.3, 4.4), 1.0, 4.8, "4d5a4a", rot=(-18, 0, 0), top=1.25, sides=9, bevel=0.2); k.ball((s * 4.6, -2.2, 1.4), (2.8, 3, 2.6), STONE_); k.ball((s * 3.8, 0.4, 8.7), (3, 2.6, 1.0), LEAF, rough=1)
    def dragon(k):
        legs(k, "2f7f86", "1f5a60", ((-2.2, -0.8), (2.2, -0.8), (-2.4, 3.4), (2.4, 3.4)), 1.0, 3); k.ball((0, 1.3, 4.6), (5.4, 8, 4.6), "2fa39a"); k.ball((0, 0.6, 3.6), (4.2, 7, 3.4), "ffe2a0"); [k.ball((0, -2.4 - i * 0.5, 6 + i * 0.9), 2.7 - i * 0.2, "2fa39a") for i in range(4)]
        k.ball((0, -5.2, 9.2), (2.8, 3.8, 2.4), "2fa39a"); k.box((0, -6.6, 8.6), (1.9, 2.4, 0.9), "2fa39a", bevel=0.3); eyes(k, 0.95, -6.2, 9.9, "ffd23f", 0.6)
        for s in (-1, 1): k.cyl((s * 0.9, -4, 10.8), 0.35, 2.4, "fff6e2", rot=(-40, s * 14, 0), top=0.03, sides=7, bevel=0); flat(k.sub((s * 1.6, 1.4, 6.4), (0, 0, s * 18)), [(0, 0), (s * 2, 4.6), (s * 6, 3.6), (s * 4.8, 1.6), (s * 3.2, 1.2), (s * 2, -0.4)], 0.14, "ff8a3a", 0.03)
    def crab(k):
        k.ball((0, 0, 3.6), (9, 6.4, 4), "e0503c"); k.ball((0, 0.6, 5.2), (6.4, 5, 2.6), "7fc2c8", rough=1); [crystal(k, (x, 0.8, 5.8), (0, x * 12, 0), 3 - abs(x) * 0.5, 0.7, "ff9ac8", glow=0.5) for x in (-2, 0, 2)]
        for s in (-1, 1):
            k.cyl((s * 1.3, -2.8, 5.6), 0.24, 1.8, "e0503c"); k.ball((s * 1.3, -2.9, 6.7), 1.1, "ffffff"); k.ball((s * 1.3, -3.4, 6.7), 0.5, NIGHT); [k.cyl((s * (4.6 + i * 0.2), i * 1.5 - 0.6, 1.7), 0.4, 4, "b83a2c", rot=(0, s * -28, 0), top=0.45, sides=7) for i in range(3)]
            k.ball((s * 5.4, -2.6, 4), (2, 2, 2), "b83a2c"); k.ball((s * 5.6, -4.6, 5.2), (3.6, 3, 4.2), "ff6a4a"); [k.cyl((s * 5.6 + d, -4.8, 7.6), 0.9, 2.4, "ff6a4a", rot=(0, d * -14, 0), top=0.1, sides=7, bevel=0) for d in (-0.9, 0.9)]
    def wolf(k):
        legs(k, "3a4a78", "2b3860", ((-1.5, -2), (1.5, -2), (-1.5, 3.4), (1.5, 3.4)), 0.75, 4); k.ball((0, 0.8, 5.4), (4.2, 8, 4.2), "4a5c92", rough=1); k.ball((0, -2, 6.4), (4.8, 4, 4.8), "e8eeff", rough=1); k.ball((0, -4.2, 7.6), (3.2, 3.2, 3), "4a5c92", rough=1); k.cyl((0, -6, 7), 0.9, 2.4, "e8eeff", rot=(90, 0, 0), top=0.6, bevel=0.2); k.ball((0, -7.2, 7.3), 0.7, NIGHT); eyes(k, 0.8, -5.4, 8.1, "ffe27a", 0.6)
        for s in (-1, 1): k.cyl((s * 1.0, -3.8, 9.5), 0.7, 2, "3a4a78", rot=(0, s * 14, 0), top=0.03, sides=5, bevel=0)
        [k.ball((0.3 * i, 5 + i * 0.5, 6 + i * 0.7), 1.6 + (i % 4) * 0.25, "e8eeff", rough=1) for i in range(5)]; [k.box((x, y, 7.6), (0.24, 1.6, 0.24), "ffe27a", rot=(0, 0, a), bevel=0, glow=4) for x, y, a in ((-0.8, 0.5, 30), (0.5, 1.6, -30), (-0.3, 2.8, 30))]
    return [("FROST MAMMOTH", mammoth), ("SAND SCORPION", scorpion), ("MOSS GORILLA", ape), ("SKY DRAGON", dragon), ("CRYSTAL CRAB", crab), ("STORM WOLF", wolf)], 3, 17, 13, 5.6, 14


designs, columns, wide, tall, middle, tilt = globals()[WANT]()
rows = math.ceil(len(designs) / columns)
e = R(tilt)
step = tall + 1.5
CARDS = ("4aa8f0", "f06aa6", "ff9a3d", "4cc46a", "9a6cf0", "2fb8b0")
up, out = Vector((0, math.sin(e), math.cos(e))), Vector((0, -math.cos(e), math.sin(e)))
for i, (name, draw) in enumerate(designs):
    row, column = divmod(i, columns)
    spot = Vector(((column - (columns - 1) / 2) * wide, 0, 0)) + up * (((rows - 1) / 2 - row) * step)
    face = Kit(); face.m = Matrix.Translation(spot) @ Matrix.Rotation(-e, 4, "X")  # its card looks at the camera
    deep = wide * 0.9
    face.box((0, deep, 0), (wide * 0.96, 0.2, step * 0.95), CARDS[(column if WANT != "enemies" else column) % 6], bevel=0.1)
    draw(Kit(spot.x, spot.y - middle * math.sin(e) * 0, spot.z - middle * math.cos(e) + 0.35).sub(rot=(0, 0, 0 if WANT in ("camps", "lairs", "signs", "shops") else 20)))
    label = name if WANT == "enemies" else f"{i + 1}. {name}"
    face.text((0, -deep, -step * 0.43), label, min(tall * 0.085, wide * 1.45 / max(len(label), 1)), "ffffff", glow=1)
for turn, power, tint, shade in (((50, 8, -30), 3.2, (1, 0.97, 0.92), True), ((62, 0, 130), 1.8, (0.65, 0.8, 1), False), ((80, 0, 8), 0.9, (1, 1, 1), False)):
    bpy.ops.object.light_add(type="SUN", rotation=tuple(R(a) for a in turn))
    lamp = bpy.context.object.data
    lamp.energy, lamp.color, lamp.use_shadow, lamp.angle = power, tint, shade, 0.2
scene = bpy.context.scene
scene.world = bpy.data.worlds.new("w")
scene.world.use_nodes = True
bg = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value, bg.inputs[1].default_value = (*lin("9db4e8"), 1), 0.6
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.type, cam.data.clip_end = "ORTHO", 900
width, height = columns * wide, rows * step
cam.data.ortho_scale = max(width, height)
cam.location = out * 200
cam.rotation_euler = (R(90) - e, 0, 0)
scene.render.resolution_x, scene.render.resolution_y = 2000, int(2000 * height / width)
for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = engine
        break
    except TypeError:
        pass
scene.eevee.taa_render_samples = 32
scene.view_settings.view_transform = "Standard"
os.makedirs(os.path.join(OUT, "picks"), exist_ok=True)
scene.render.filepath = os.path.join(OUT, "picks", WANT + ".png")
bpy.ops.render.render(write_still=True)
print("DONE", WANT)
