"""Everything that still needs a model, as numbered pictures for the owner to choose from:
options/picks/<job>.png. Shapes and helpers come from gear.py and sheets.py. Z up, fronts face -Y.

  blender --background --factory-startup --python art/picks.py -- heroes|looks|enemies|weapons|camps|lairs|signs|trees|shops
"""
import os, sys, time
BEGUN = time.perf_counter()
HERE = os.path.dirname(os.path.abspath(__file__))
WANT = sys.argv[sys.argv.index("--") + 1]
sys.argv = [sys.argv[0], "--", "swords"]
__file__ = os.path.join(HERE, "gear.py")
exec(open(__file__, encoding="utf8").read().split("\n\nbpy.ops.wm.read_factory_settings")[0])
bpy.ops.wm.read_factory_settings(use_empty=True)
STEEL, RED, LEAF, STONE_, SNOW, NIGHT = "b9c6da", "ff4a4a", "5fae3f", "8d93a5", "f4fbff", "20242e"
G = dict(metal=0.6, rough=0.25)

# The owner wants rugged, not toy-like: earthy colours, grain, dirt in the corners, worn edges.
import colorsys
person.__defaults__ = tuple("flat" if v == "smile" else v for v in person.__defaults__)


def earthy(c):
    r, g, b = (int(c[i:i + 2], 16) / 255 for i in (0, 2, 4))
    h, l, s_ = colorsys.rgb_to_hls(r, g, b)
    return "".join(f"{round(v * 255):02x}" for v in colorsys.hls_to_rgb(h, 0.04 + l * 0.72, s_ * (0.62 if l < 0.88 else 0.14)))


def mat(color, glow=0.0, see=1.0, metal=0.0, rough=0.55):
    key = ("rugged", color, glow, see, metal, rough)
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new("m")
    m.use_nodes = True
    t = m.node_tree
    b = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")
    c = (*lin(color if glow else earthy(color)), 1)
    b.inputs["Base Color"].default_value = c
    b.inputs["Roughness"].default_value = 0.45 if metal else max(rough, 0.75)
    b.inputs["Metallic"].default_value = 0.75 if metal else 0
    MATS[key] = m
    m["glow"], m["see"], m["leafy"] = glow, see, rough >= 0.9
    if glow:
        b.inputs["Emission Color"].default_value = c
        b.inputs["Emission Strength"].default_value = min(glow, 2.2)
    if see < 1:
        b.inputs["Alpha"].default_value = see
        return m
    if glow:
        return m

    def node(kind, **values):
        n = t.nodes.new(kind)
        for name, value in values.items():
            n.inputs[name].default_value = value
        return n

    def ramp(source, stops):
        n = t.nodes.new("ShaderNodeValToRGB")
        n.color_ramp.elements[0].position, n.color_ramp.elements[1].position = stops[0][0], stops[1][0]
        for e, (_, v) in zip(n.color_ramp.elements, stops):
            e.color = (v, v, v, 1)
        t.links.new(source, n.inputs["Fac"])
        return n.outputs["Color"]

    def times(a, b_):
        n = t.nodes.new("ShaderNodeVectorMath")
        n.operation = "MULTIPLY"
        t.links.new(a, n.inputs[0])
        t.links.new(b_, n.inputs[1])
        return n.outputs[0]
    where = t.nodes.new("ShaderNodeNewGeometry")
    big = node("ShaderNodeTexNoise", Scale=0.9, Detail=8, Roughness=0.65)
    fine = node("ShaderNodeTexNoise", Scale=7.0, Detail=8, Roughness=0.7)
    cells = node("ShaderNodeTexVoronoi", Scale=1.7)
    for n in (big, fine, cells):
        t.links.new(where.outputs["Position"], n.inputs["Vector"])
    base = t.nodes.new("ShaderNodeRGB")
    base.outputs[0].default_value = c
    worn = times(base.outputs[0], ramp(big.outputs[0], ((0.3, 0.45), (0.7, 1.35))))
    worn = times(worn, ramp(fine.outputs[0], ((0.3, 0.6), (0.65, 1.25))))
    dirt = node("ShaderNodeAmbientOcclusion", Distance=0.7)
    worn = times(worn, ramp(dirt.outputs["AO"], ((0.35, 0.22), (0.9, 1.0))))
    edge = ramp(where.outputs["Pointiness"], ((0.5, 1.0), (0.58, 2.1 if metal else 1.6)))
    t.links.new(times(worn, edge), b.inputs["Base Color"])
    high = t.nodes.new("ShaderNodeMath")
    high.operation = "ADD"
    t.links.new(fine.outputs[0], high.inputs[0])
    t.links.new(cells.outputs[0], high.inputs[1])
    bump = node("ShaderNodeBump", Strength=0.35 if metal else 0.75, Distance=0.14)
    t.links.new(high.outputs[0], bump.inputs["Height"])
    t.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    return m


def weather(objects):
    """Beats the clean shapes: dents, chips and lumps instead of perfect balls and boxes."""
    lumps = bpy.data.textures.new("lumps", "CLOUDS")
    lumps.noise_scale, lumps.noise_depth = 0.9, 4
    leaves = bpy.data.textures.new("leaves", "VORONOI")
    leaves.noise_scale = 0.55
    for o in objects:
        m = o.data.materials[0] if o.type == "MESH" and o.data.materials else None
        if not m or m.get("glow", 1) or m.get("see", 1) < 1:
            continue
        size = o.matrix_world.to_scale()
        o.data.transform(Matrix.Diagonal((*size, 1)))
        o.matrix_world = o.matrix_world @ Matrix.Diagonal((1 / size.x, 1 / size.y, 1 / size.z, 1))
        thin = min(o.dimensions)
        if thin < 0.12:
            continue
        cut = o.modifiers.new("cut", "SUBSURF")
        cut.subdivision_type = "SIMPLE"
        leafy = m["leafy"] and thin > 0.7
        cut.levels = cut.render_levels = (2 if len(o.data.polygons) > 100 else 4) if thin > 0.7 else 1
        beat = o.modifiers.new("beat", "DISPLACE")
        beat.texture, beat.texture_coords = leaves if leafy else lumps, "GLOBAL"
        beat.mid_level = 0.45
        beat.strength = min(1.5, thin * 0.34) if leafy else min(0.55, thin * 0.2)
        for p in o.data.polygons:
            p.use_smooth = False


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
    """Fighters, not mascots: every group is a body with worn gear, so clones have worthy enemies."""
    def slit(k, c, wide=0.3, z=4.74, tilt=20):
        for s in (-1, 1): k.box((s * 0.26, -0.66, z), (wide, 0.08, 0.13), c, rot=(0, s * tilt, 0), bevel=0.01, glow=2.2)

    def fur(k, c, z=3.95, n=9, size=0.95):
        for i in range(n): a = R(i * 360 / n); k.cyl((1.35 * math.cos(a), 0.75 * math.sin(a), z), size * 0.5, size, c, rot=(18 * math.sin(a), 18 * math.cos(a), 0), top=0.12, sides=6, bevel=0, rough=1)

    def straps(k, c="5a3a24"):
        for a in (38, -38): k.box((0, 0, 3.05), (0.34, 1.12, 2.5), c, rot=(0, a, 0), bevel=0.03)
        k.box((0, 0, 2.05), (2.12, 1.14, 0.34), c, bevel=0.04); k.box((0, -0.6, 2.05), (0.5, 0.12, 0.46), "c9a24a", bevel=0.03, **G)

    def raider(k, r):
        person(k, "c08a60", ("7a3a2c", "56603a", "4a3a30")[r], "3a2f28", None, face=False); straps(k); slit(k, "ffe0a0", 0.2, 4.8, 8)
        k.box((0, -0.36, 4.34), (1.34, 0.8, 0.56), "8c2a24", bevel=0.08); k.cyl((0, 0.1, 5.15), 0.78, 0.6, "8c2a24", top=0.55, bevel=0.1); k.box((0.75, 0.55, 4.8), (0.2, 0.3, 1.1), "8c2a24", rot=(20, 14, 0), bevel=0.03)
        fur(k, "6a5038", n=7, size=0.8) if r != 1 else hood(k, "56603a")

    def bark(k, r):
        c = ("6a4a32", "7a5a3a", "523a28")[r]; person(k, c, c, "4a3424", None, face=False); slit(k, "b8ff5a")
        for i in range(9): k.box((((i * 7) % 9 - 4) * 0.24, -0.56, 2.3 + (i % 3) * 0.55), (0.24, 0.14, 1.0), "3e2a1c", rot=(0, (i % 5 - 2) * 7, 0), bevel=0.03)
        for s in (-1, 1):
            k.cyl((s * 0.7, 0, 5.7), 0.17, 1.5, c, rot=(0, s * 34, 0), top=0.07, sides=6, bevel=0); k.cyl((s * 1.35, 0, 6.2), 0.1, 0.9, c, rot=(0, s * -12, 0), top=0.03, sides=6, bevel=0); k.cyl((s * 1.3, 0, 5.9), 0.1, 0.8, c, rot=(0, s * 75, 0), top=0.03, sides=6, bevel=0)
            k.ball((s * 1.6, 0.05, 4.05), (1.5, 1.4, 0.7), LEAF, rough=1)
            for t in (-0.25, 0.25): k.cyl((s * 1.5 + t, -0.2, 1.75), 0.1, 0.8, c, rot=(170, 0, 0), top=0.02, sides=5, bevel=0)
        k.ball((0, 0.2, 5.25), (1.4, 1.4, 0.7), LEAF, rough=1); k.box((0, -0.62, 4.36), (0.8, 0.1, 0.2), "20140c", bevel=0.02)

    def bones(k, r):
        b = "d9c9a4"
        for s in (-1, 1):
            k.cyl((s * 0.45, 0, 1.45), 0.2, 1.2, b, sides=8); k.ball((s * 0.45, -0.05, 0.95), 0.52, b); k.cyl((s * 0.45, 0, 0.5), 0.17, 0.9, b, sides=8); k.box((s * 0.45, -0.25, 0.12), (0.5, 1.0, 0.24), b, bevel=0.06)
            a = k.sub((s * 1.3, 0, 3.7), (20, s * -6, 0)); a.ball((0, 0, 0), 0.66, b); a.cyl((0, 0, -0.55), 0.17, 1.1, b, sides=8); a.ball((0, 0, -1.05), 0.44, b); a.cyl((0, 0, -1.5), 0.15, 0.9, b, sides=8); a.box((0, 0, -2.0), (0.42, 0.36, 0.4), b, bevel=0.08)
        k.cyl((0, 0.15, 2.9), 0.2, 2.2, b, sides=8); k.box((0, 0, 2.05), (1.3, 0.8, 0.5), b, bevel=0.14); k.box((0, 0, 3.75), (2.1, 0.5, 0.3), b, bevel=0.1)
        for i in range(4): k.ring((0, 0, 3.45 - i * 0.36), 0.82 - i * 0.07, 0.11, b)
        k.box((0, 0, 4.85), (1.2, 1.2, 1.0), b, bevel=0.3); k.box((0, -0.2, 4.25), (0.85, 0.8, 0.36), b, bevel=0.08)
        for s in (-1, 1): k.ball((s * 0.28, -0.56, 4.85), (0.38, 0.24, 0.38), "15100c"); k.ball((s * 0.28, -0.66, 4.85), 0.15, "ffa030", glow=2)
        for x in (-0.3, -0.1, 0.1, 0.3): k.box((x, -0.6, 4.4), (0.12, 0.08, 0.24), b, bevel=0.02)
        k.box((0.1, 0, 1.6), (1.3, 0.9, 1.0), "7a4a34", rot=(0, 6, 0), bevel=0.05)
        if r == 2:
            k.cyl((0, 0, 5.25), 0.82, 0.55, "8a8478", bevel=0.1, **G); [k.cyl((s * 0.95, 0, 5.6), 0.22, 1.1, b, rot=(0, s * 40, 0), top=0.02, sides=7, bevel=0) for s in (-1, 1)]; pads(k, "8a8478", 1.2, b, **G)
        elif r == 1: hood(k, "7a4a34"); quiver(k, "5a3a24", "d9c9a4")
        else: k.box((0, 0, 5.2), (1.3, 1.3, 0.24), "8c2a24", bevel=0.04)

    def troll(k, r):
        person(k, "7fa6bc", "5f8298", "4a5a68", None, face=False); slit(k, "9fe8ff"); fur(k, "e4ecf2", n=11, size=1.15); fur(k, "e4ecf2", z=2.05, n=9, size=0.9)
        for i in range(5): k.cyl(((i - 2) * 0.24, -0.62, 4.0 - (i % 2) * 0.1), 0.14, 1.0 - abs(i - 2) * 0.2, "d8f0ff", rot=(180, 0, 0), top=0.01, sides=6, bevel=0)
        for s in (-1, 1): k.cyl((s * 0.85, 0, 5.2), 0.28, 0.9, "c9bca0", rot=(0, s * 70, 0), top=0.2, sides=7, bevel=0); k.cyl((s * 1.35, 0, 5.65), 0.2, 0.9, "c9bca0", rot=(0, s * 8, 0), top=0.02, sides=7, bevel=0); k.cyl((s * 0.3, -0.66, 4.5), 0.09, 0.4, "f4ead2", top=0.01, sides=5, bevel=0)
        for s in (-1, 1):
            for i in range(2 if r != 2 else 4): crystal(k, (s * (1.4 + i * 0.25), 0.25, 4.2), (0, s * (14 + i * 14), 0), 1.0 + (r == 2) * 0.5, 0.24, "9fd8ff")
        k.ball((0, 0.05, 5.25), (1.35, 1.35, 0.7), "e4ecf2", rough=1)

    def magma(k, r):
        c = "2f282c"; person(k, c, c, c, None, face=False); slit(k, "ffc040", 0.34)
        for x, y, z, w, a in ((-0.5, -0.55, 3.4, 1.1, 35), (0.45, -0.55, 2.8, 1.1, -30), (0, -0.55, 2.35, 0.8, 12), (-0.5, -0.52, 1.2, 0.8, 50), (0.5, -0.52, 1.3, 0.8, -44), (0, -0.62, 4.35, 0.7, 0)): k.box((x, y, z), (w, 0.1, 0.12), "ff6a1c", rot=(0, a, 0), bevel=0, glow=2.2)
        for s in (-1, 1):
            for i, (x, z, q) in enumerate(((1.45, 4.1, 1.1), (1.9, 3.7, 0.8), (1.2, 4.5, 0.7))): k.box((s * x, 0.05 * i, z), (q, q * 1.1, q), "453a40", rot=(20 * i, s * (20 + 30 * i), 15), bevel=0.12)
            k.box((s * 1.5, -0.45, 2.3), (1.2, 1.2, 1.1), "453a40", rot=(10, 0, s * 12), bevel=0.14)
        for i in range(5 if r != 1 else 3): k.box(((i - 2) * 0.32 if r != 1 else (i - 1) * 0.35, 0.1, 5.35), (0.42, 0.5, 0.9 + (i % 2) * 0.5), "453a40", rot=(-10, (i - 2) * 14, 0), bevel=0.08)

    def knight(k, r):
        c = ("3a3f4c", "33302f", "2c303a")[r]; person(k, c, "23252d", "23252d", None, face=False); plate(k, c, "6a2028", **G); k.cyl((0, 0, 4.85), 0.78, 1.1, c, bevel=0.2, **G)
        k.box((0, -0.72, 4.76), (0.95, 0.2, 0.2), "0c0c10", bevel=0.02); slit(k.sub((0, -0.18, 0)), "ff3a2a", 0.24, 4.76, 0); k.box((0, -0.76, 4.45), (0.16, 0.14, 0.7), c, bevel=0.03, **G); pads(k, c, 1.45, c if r != 1 else None, **G)
        for i in range(5): k.box(((i - 2) * 0.46, 0.75, 2.4 - (i % 2) * 0.35), (0.48, 0.1, 3.2 - (i % 3) * 0.4), "6a2028", rot=(8, 0, 0), bevel=0.02)
        for s in (-1, 1): k.box((s * 0.5, -0.1, 0.8), (1.06, 1.1, 1.2), c, bevel=0.12, **G)
        if r == 2: [k.cyl((s * 0.75, 0, 5.7), 0.24, 1.3, c, rot=(0, s * 30, 0), top=0.02, sides=6, bevel=0, **G) for s in (-1, 1)]
        elif r == 0: k.box((0, 0.1, 5.75), (0.2, 1.4, 0.7), "6a2028", bevel=0.06)

    def with_gear(body, r):
        def draw(k):
            k = k.sub(scale=(1, 0.97, 1.14)[r])
            body(k, r)
            if r == 0: sword(low(k).sub((0, -0.1, 0), scale=1.15), "aab2bc", "6a5238")
            elif r == 1: bow(low(k, 1, 60).sub(rot=(-60, 0, 0)), "5a3a24", "8a7a5a", size=0.95)
            else: shield(low(k, 1, 40).sub((-0.2, -0.75, 0.5), (0, 0, 8), 1.05), "4a4650", "8a7a5a", None, 2.9, 2.2); k.cyl((-1.5, -1.9, 2.3), 0.14, 2.2, "5a3a24", rot=(90, 0, 0)); k.box((-1.5, -2.9, 2.3), (0.9, 0.9, 1.3), "7a8088", bevel=0.12, **G)
        return draw
    kinds = (("RAIDERS", raider), ("BARK BRUTES", bark), ("BONE LEGION", bones), ("FROST TROLLS", troll), ("MAGMA GOLEMS", magma), ("DARK KNIGHTS", knight))
    return [((f"{i + 1}. {n}" if r == 0 else ("", "archer", "tank")[r]), with_gear(b, r)) for r in range(3) for i, (n, b) in enumerate(kinds)], 6, 6.4, 7.4, 3.2, 10


def weapons():
    IRON, DARK, HIDE_, BONE = "8b939c", "3a3d44", "5a3a24", "d9c9a4"
    def limb(k, spots, wide, c, **kw):  # a tapering bar bent through some spots
        for i, (a, b) in enumerate(zip(spots, spots[1:])):
            v = Vector(b) - Vector(a); w = lambda n: wide * (1 - 0.7 * n / (len(spots) - 1))
            k.cyl(tuple((Vector(a) + Vector(b)) / 2), w(i), v.length * 1.1, c, rot=(0, math.degrees(math.atan2(v.x, v.z)), 0), top=w(i + 1), sides=7, bevel=0, **kw)
    def bow_(k, c, grip, tips, bend=1.5, **kw):
        k = k.sub((-0.3, 0, 2.8))
        for s in (-1, 1):
            limb(k, [(bend, 0, 0), (bend * 0.95, 0, s * 0.9), (bend * 0.6, 0, s * 1.7), (0, 0, s * 2.3), (-0.1, 0, s * 2.6), (0.25, 0, s * 2.9)], 0.24, c, **kw)
            k.box((0.0, 0, s * 2.3), (0.34, 0.34, 0.2), tips, bevel=0.03)
        for i in range(5): k.box((bend, 0, (i - 2) * 0.2), (0.44, 0.44, 0.17), grip, rot=(0, 7, 0), bevel=0.05)
        k.cyl((-0.02, 0, 0), 0.03, 4.6, "d8d0c0", bevel=0)
        return k
    def b1(k): bow_(k, "5e4029", HIDE_, IRON)
    def b2(k):
        q = bow_(k, BONE, "6a2a22", "6a2a22", 1.6)
        for s in (-1, 1):
            for z in (0.8, 1.35, 1.85): q.cyl((1.85 - z * 0.38, 0, s * z), 0.14, 0.7, BONE, rot=(0, 90 - s * 30, 0), top=0.01, sides=5, bevel=0)
    def b3(k):
        q = bow_(k, DARK, HIDE_, "c9a24a", 1.5, **G)
        for s in (-1, 1): flat(q.sub((1.55, 0, s * 0.75), (0, -s * 55, 0)), [(0, -0.28), (1.5, 0.05), (0, 0.28)], 0.12, IRON, 0.02, **G); flat(q.sub((1.1, 0, s * 1.45), (0, -s * 40, 0)), [(0, -0.2), (1.0, 0.05), (0, 0.2)], 0.12, IRON, 0.02, **G)
    def b4(k):
        q = bow_(k, "4a3a30", "49602f", "5a3a24")
        for s in (-1, 1):
            for z in (0.7, 1.2, 1.7, 2.1): crystal(q, (1.65 - z * 0.42, -0.05, s * z), (0, 90 - s * 40, 0), 0.75, 0.14, "9fe8ff", glow=0.6)
    def s1(k):  # a knight's kite shield, dented and riveted
        q = k.sub((0, 0, 2.8), scale=1.45); shield(q, "3b4f74", IRON, None, **G); q.box((0, -0.25, 0.1), (0.26, 0.16, 2.5), IRON, bevel=0.03, **G); q.box((0, -0.25, 0.45), (1.8, 0.16, 0.26), IRON, bevel=0.03, **G)
        for x, z in ((-0.85, 1.05), (0.85, 1.05), (-0.85, 0), (0.85, 0), (0, -1.2)): q.ball((x, -0.26, z), 0.17, "c9a24a")
    def s2(k):  # a slab of rock with moss in its cracks
        k.cyl((0, 0, 2.7), 2.15, 0.7, "77716a", rot=(90, 0, 0), sides=7, bevel=0.2); k.cyl((0, -0.35, 2.75), 1.4, 0.3, "5f5a55", rot=(90, 0, 0), sides=6, bevel=0.1)
        for x, z, a in ((-0.5, 3.3, 30), (0.6, 2.4, -40), (0.2, 3.7, 80)): k.box((x, -0.52, z), (1.3, 0.08, 0.12), "7dff9a", rot=(0, a, 0), bevel=0, glow=1.4)
        for x, z in ((-1.3, 1.6), (1.3, 3.9), (0.3, 0.9)): k.box((x, -0.35, z), (0.9, 0.4, 0.5), "5d7f3a", rot=(0, x * 30, 0), bevel=0.15)
    def s3(k):  # round, of planks with an iron rim
        for i in range(6): x = (i - 2.5) * 0.7; k.box((x, 0, 2.75), (0.67, 0.3, 2 * math.sqrt(2.15 ** 2 - x * x)), ("6b4a30", "7c5838")[i % 2], bevel=0.04)
        k.ring((0, -0.05, 2.75), 2.12, 0.17, IRON, rot=(90, 0, 0), **G); k.cyl((0, -0.3, 2.75), 0.75, 0.5, IRON, rot=(90, 0, 0), top=0.35, sides=9, bevel=0.04, **G)
        for a in range(0, 360, 45): k.cyl((2.12 * math.cos(R(a)), -0.28, 2.75 + 2.12 * math.sin(R(a))), 0.13, 0.2, DARK, rot=(90, 0, 0), sides=6, bevel=0)
    def s4(k):  # a wall of iron with horns
        k.box((0, 0, 2.7), (2.9, 0.4, 4.5), DARK, bevel=0.15, **G)
        for z in (0.7, 2.7, 4.7): k.box((0, -0.24, z), (3.1, 0.2, 0.4), IRON, bevel=0.05, **G)
        for s in (-1, 1): k.box((s * 1.4, -0.2, 2.7), (0.3, 0.26, 4.6), IRON, bevel=0.05, **G); limb(k, [(s * 0.7, -0.3, 3.5), (s * 1.6, -0.6, 3.9), (s * 2.1, -0.8, 4.9)], 0.3, BONE)
        k.box((0, -0.4, 3.5), (1.1, 0.4, 1.0), IRON, bevel=0.15, **G)
    def pole(k, c, h=4.5):
        for i in range(10): k.box((math.sin(i * 0.8) * 0.08, 0, (i + 0.5) * h / 10), (0.3, 0.3, h / 9), c, rot=(0, math.sin(i * 0.8 + 1.5) * 8, i * 20), bevel=0.05)
        for i in range(4): k.box((0.02, 0, 1.7 + i * 0.2), (0.42, 0.42, 0.16), HIDE_, rot=(0, 9, 0), bevel=0.05)
    def t1(k):  # an iron claw round a storm stone
        pole(k, "4a3a4e"); crystal(k, (0, 0, 4.4), (0, 0, 0), 1.3, 0.36, "8fb4ff", glow=1.6); [limb(k, [(0, 0, 4.2), (s * 0.7, -0.1, 4.7), (s * 0.65, -0.1, 5.3), (s * 0.2, -0.1, 5.8)], 0.17, IRON, **G) for s in (-1, 1)]
    def t2(k):  # raw crystal that burst out of rock
        pole(k, "6a7078"); k.box((0, 0, 4.4), (0.9, 0.8, 0.7), "55595f", rot=(0, 12, 0), bevel=0.14); [crystal(k, (x, 0, 4.5), (0, a, 0), l, w, "6fd0e8", glow=0.8) for x, a, l, w in ((0, 4, 1.8, 0.3), (-0.3, -34, 1.2, 0.22), (0.3, 38, 1.3, 0.22), (0.1, 70, 0.8, 0.15))]
    def t3(k):  # a horned skull
        pole(k, "4a3424"); k.box((0, -0.05, 4.95), (0.95, 0.85, 0.8), BONE, bevel=0.2); k.box((0, -0.2, 4.45), (0.55, 0.6, 0.5), BONE, bevel=0.1)
        for s in (-1, 1): k.box((s * 0.24, -0.48, 4.95), (0.26, 0.12, 0.26), "c04aff", rot=(0, s * 20, 0), bevel=0.03, glow=2.5); limb(k, [(s * 0.4, 0, 5.1), (s * 1.0, 0, 5.2), (s * 1.3, 0, 5.8), (s * 1.0, 0, 6.3)], 0.2, "8d7552")
    def t4(k):  # roots grown round an ember
        pole(k, "5a4230"); crystal(k, (0, 0, 4.5), (0, 0, 0), 1.2, 0.4, "ffa040", glow=2)
        for s in (-1, 1): limb(k, [(0, 0, 4.1), (s * 0.75, -0.15, 4.6), (s * 0.7, -0.1, 5.3), (s * 0.15, 0, 5.9), (s * -0.3, 0, 6.1)], 0.2, "5a4230"); limb(k, [(0, 0, 3.9), (s * 0.8, 0, 4.1), (s * 1.2, 0, 4.7)], 0.14, "5a4230")
    return [("BOW: HUNTER", b1), ("BOW: BONE", b2), ("BOW: IRON WING", b3), ("BOW: ICE THORN", b4), ("SHIELD: KNIGHT", s1), ("SHIELD: MOSS ROCK", s2), ("SHIELD: IRON AND WOOD", s3), ("SHIELD: HORNED WALL", s4),
            ("STAFF: STORM CLAW", t1), ("STAFF: RAW CRYSTAL", t2), ("STAFF: HORNED SKULL", t3), ("STAFF: EMBER ROOT", t4)], 4, 6.4, 6.6, 3.0, 8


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
    def hut(k, x, y, w, h, wall, roof, lean=0):  # rough posts, plank walls, a ragged roof
        q = k.sub((x, y, 0), (0, 0, lean)); q.box((0, 0, h / 2), (w, w, h), wall, bevel=0.12); [q.box((a * w / 2, b * w / 2, h / 2), (0.5, 0.5, h + 0.5), "4a3424", bevel=0.05) for a in (-1, 1) for b in (-1, 1)]
        for r in range(4):
            for s in (-1, 1): [q.box((s * (w * 0.62 - r * w * 0.17), (i - 2) * w * 0.27, h + 0.1 + r * w * 0.16), (w * 0.3, w * 0.29, 0.22), roof[(i + r) % len(roof)], rot=(0, s * 40, i * 3 - 6), bevel=0.04) for i in range(5)]
        q.box((0, -w / 2 - 0.05, h * 0.36), (w * 0.34, 0.2, h * 0.72), "17130f", bevel=0.05)
    def treehouse(k):
        ground(k, "5f7f3c", "4a4a34"); prize(k)
        for x, y in ((-6.5, 3.5), (6.5, 3.5)):
            k.cyl((x, y, 2.6), 1.2, 5.6, "4f3a28", top=0.8, sides=8, bevel=0, rough=1); [k.sub((x, y, 0), (0, 0, a)).cyl((1.4, 0, 0.5), 0.5, 2.4, "4f3a28", rot=(0, -58, 0), top=0.08, sides=5, bevel=0) for a in range(0, 360, 60)]
            [k.box((x + (i - 3) * 0.95, y, 5.4), (0.9, 6, 0.3), ("6b4a30", "5a3d28")[i % 2], bevel=0.04) for i in range(7)]; hut(k, x, y, 3.6, 0.1, "6b4a30", ("5f6f34", "4d5c2c")); hut(k.sub((0, 0, 5.5)), x, y, 3.6, 2.6, "6b4a30", ("5f6f34", "4d5c2c"))
        [k.box((x * 0.8, 3.5, 5.3 - 0.5 * math.cos(x * 0.35)), (0.6, 1.4, 0.16), "7c5838", rot=(0, x * 3, 0), bevel=0.03) for x in range(-4, 5)]
        wallring(k, 9.4, 21, lambda p, i: p.cyl((0, 0, 1.0 + i % 3 * 0.2), 0.36, 2.6 + i % 3 * 0.5, ("5a4230", "4a3626")[i % 2], rot=(i % 4 * 4 - 6, i % 3 * 5 - 5, 0), top=0.05, sides=6, bevel=0))
    def mush(k):  # home of the bark brutes: huts grown out of old roots
        ground(k, "7a5534", "4a3424"); prize(k)
        for x, y, s in ((-6, 3.4, 1.0), (6, 3.6, 0.95), (0, 8, 1.25)):
            m = k.sub((x, y, 0), scale=s); m.cyl((0, 0, 2.2), 2.5, 4.4, "4f3a28", top=1.7, sides=9, bevel=0, rough=1); m.box((0, -2.1, 1.3), (1.3, 0.6, 2.4), "17130f", bevel=0.2)
            for a in range(0, 360, 40): m.sub(rot=(0, 0, a + 12)).cyl((2.8, 0, 0.7), 0.6, 3.2, "4f3a28", rot=(0, -56, 0), top=0.06, sides=6, bevel=0)
            for a in range(0, 360, 60): q = m.sub((0, 0, 4.2), (0, 0, a)); q.cyl((1.5, 0, 1.0), 0.32, 3.4, "4f3a28", rot=(0, 52, 0), top=0.04, sides=5, bevel=0); q.box((1.3, 0, 0.6), (2.0, 1.6, 0.35), ("9a4a24", "b0622c")[a // 60 % 2], rot=(12, 24, 0), bevel=0.08)
            [m.box((t * 0.9, -2.15, 3.3), (0.45, 0.3, 0.3), "ffb050", glow=1.6, rot=(0, t * 20, 0)) for t in (-1, 1)]
        wallring(k, 9.4, 15, lambda p, i: [p.cyl((d * 0.5, 0, 1.4), 0.24, 3.4 + (i + d) % 3 * 0.6, "3e2e20", rot=(0, d * 24, 0), top=0.02, sides=5, bevel=0) for d in (-1, 0, 1)])
    def logs(k):
        ground(k, "b5763a", "7a4c26"); prize(k); wallring(k, 9.3, 12, lambda p, i: [p.cyl((0, 0, z), 0.6, 4.4, ("8a5230", "9c6238")[i % 2], rot=(0, 90, 0), sides=8, bevel=0.05) for z in (0.6, 1.7, 2.8)])
        for x in (-6, 6): k.box((x, 3.5, 2), (4, 4, 4), "9c6238", bevel=0.1); k.cyl((x, 3.5, 5.3), 3.6, 2.6, "d0662c", top=0.1, sides=4, rot=(0, 0, 45), bevel=0.05); pine(k, x * 1.25, 8, 0.9, "e08a2c")
    def desert(k):
        ground(k, "e8a86a", "b8683a"); prize(k)
        for x, y, h in ((-6.8, 4, 8), (6.8, 4, 6.5), (0, 8, 7)): k.cyl((x, y, h / 2), 2.4, h, "c9693e", top=1.6, sides=7, bevel=0.2); k.cyl((x, y, h * 0.6), 2.15, 0.8, "e08a56", sides=7); k.cyl((x, y, h + 0.4), 2.2, 0.8, WOOD, sides=7); k.box((x, y, h + 1.6), (0.12, 0.12, 2), WOOD); k.box((x + 0.8, y, h + 2.2), (1.5, 0.06, 0.8), "ffd23f")
        wallring(k, 9.4, 11, lambda p, i: p.box((0, 0, 1.2), (3.6, 1.2, 2.4 + i % 3 * 0.5), "d67f4e", rot=(0, i % 3 * 3 - 3, 0), bevel=0.25))
    def bones(k):
        ground(k, "a87a4c", "7a4a30"); prize(k); B = "cdbd98"
        wallring(k, 9.2, 9, lambda p, i: [p.sub((0, 0, z), (t, 0, 0)).cyl((0, 0, l / 2), w, l * 1.1, B, top=w * 0.72, sides=7, bevel=0) for z, t, l, w in ((0, -14, 2.4, 0.55), (2.3, 6, 2.2, 0.42), (4.4, 32, 2.2, 0.3))])
        k.box((0, 8, 3.6), (5, 4.4, 3.4), B, bevel=0.9); k.box((0, 5.4, 2.0), (3.2, 3.4, 1.8), B, bevel=0.4); k.box((0, 5.6, 0.5), (2.8, 3.0, 0.6), B, bevel=0.2)  # a dragon's skull
        for s in (-1, 1): k.box((s * 1.35, 5.75, 3.7), (1.3, 0.5, 1.1), "17120f", rot=(0, s * 24, 0), bevel=0.2); k.box((s * 1.35, 5.45, 4.5), (2.0, 0.8, 0.5), B, rot=(0, s * 24, 0), bevel=0.1); k.box((s * 0.5, 3.65, 2.3), (0.4, 0.2, 0.5), "17120f", bevel=0.05); k.cyl((s * 3.1, 8.3, 5.2), 0.75, 3, "8d7552", rot=(0, s * 58, 0), top=0.5, sides=7, bevel=0); k.cyl((s * 4.8, 8.3, 6.9), 0.5, 2.8, "8d7552", rot=(0, s * 14, 0), top=0.03, sides=7, bevel=0); [k.cyl((s * 1.4, 4.0 + i * 0.75, 1.0), 0.22, 0.9, B, rot=(180, 0, 0), top=0.02, sides=5, bevel=0) for i in range(4)]
        for x in (-5.5, 5.5): [k.sub((x, 2, 0), (0, 0, a)).cyl((0.9, 0, 1.9), 0.13, 4.8, "4a3424", rot=(0, -24, 0), sides=5, bevel=0) for a in range(0, 360, 60)]; k.cyl((x, 2, 1.7), 2.2, 3.4, "6a3a2a", top=0.35, sides=7, bevel=0.05, rough=1); k.box((x, 0.2, 0.9), (1.0, 0.6, 1.8), "17130f", rot=(-24, 0, 0), bevel=0.1)
    def igloo(k):  # home of the frost trolls: hides stretched over tusks
        ground(k, SNOW, "8a96a4"); prize(k)
        for x, y, s in ((-6, 3.2, 1), (6, 3.2, 1), (0, 8, 1.35)):
            m = k.sub((x, y, 0), scale=s); [m.sub(rot=(0, 0, a)).box((1.3, 0, 1.9), (0.22, 1.75, 4.6), ("6a5644", "57483a", "7c6852")[a // 45 % 3], rot=(0, -32, 0), bevel=0.05, rough=1) for a in range(0, 360, 45)]
            [m.sub(rot=(0, 0, a + 22)).cyl((1.0, 0, 2.7), 0.2, 6.2, "cdbd98", rot=(0, -26, 0), top=0.05, sides=6, bevel=0) for a in range(0, 360, 90)]; m.box((0, -2.2, 1.0), (1.2, 0.8, 2.0), "17130f", rot=(-30, 0, 0), bevel=0.1); [m.sub(rot=(0, 0, a)).box((2.6, 0, 0.25), (1.0, 1.9, 0.7), SNOW, bevel=0.2) for a in range(0, 360, 45) if a != 270]
        wallring(k, 9.4, 13, lambda p, i: (p.box((0, 0, 0.7), (2.4, 1.6, 1.4 + i % 3 * 0.6), ("5d646e", "6c737c")[i % 2], rot=(i * 7 % 12 - 6, i * 11 % 18 - 9, i * 13 % 20), bevel=0.25), p.box((0, 0, 1.55 + i % 3 * 0.3), (2.2, 1.5, 0.3), SNOW, rot=(0, i * 11 % 18 - 9, 0), bevel=0.1), crystal(p, (0.9, 0, 0), (0, 14, 0), 2.6 + i % 2, 0.35, "8cc4d8", glow=0.15)))
    def icefort(k):
        ground(k, "e6f5ff", "9cc4e6"); prize(k); wallring(k, 9.2, 13, lambda p, i: crystal(p, (0, 0, 0), (6, i % 3 * 8 - 8, 0), 5 + i % 3 * 1.6, 1.0, ("8fd4ff", "bfe9ff", "6fbcf0")[i % 3], glow=0.25))
        for x in (-5.8, 5.8): k.cyl((x, 3, 3.4), 1.9, 6.8, "bfe0f6", bevel=0.2, sides=8); k.cyl((x, 3, 8.2), 2.4, 3.2, "3f7fd0", top=0.05, sides=8, bevel=0.05); k.ball((x, 3, 7), (4.4, 4.4, 0.9), SNOW, rough=1)
    return [("MEADOW: RAIDER TENTS", pirate), ("WOODS: ROOT HUTS", mush), ("CANYON: ROCK TOWERS", desert), ("SNOW: TROLL TENTS", igloo),
            ("MEADOW: TREE FORT", treehouse), ("WOODS: LOG FORT", logs), ("CANYON: DRAGON BONES", bones), ("SNOW: ICE CASTLE", icefort)], 4, 24, 20, 3.6, 32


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
    """Trunks with roots and boughs, and leaves as many ragged tufts instead of one ball."""
    def trunk(k, c, h, wide=0.5, lean=0):
        k.cyl((lean / 2, 0, h / 2), wide, h, c, rot=(0, math.degrees(math.atan2(lean, h)), 0), top=wide * 0.5, sides=7, bevel=0, rough=1)
        for i in range(5): k.sub(rot=(0, 0, i * 72 + 20)).cyl((wide * 1.2, 0, 0.3), wide * 0.42, 1.5, c, rot=(0, -58, 0), top=0.05, sides=5, bevel=0)
    def bough(k, z, turn, length, up, c, wide=0.16): q = k.sub((0, 0, z), (0, 0, turn)); q.cyl((math.cos(R(up)) * length / 2, 0, math.sin(R(up)) * length / 2), wide, length, c, rot=(0, 90 - up, 0), top=0.04, sides=5, bevel=0); return q.sub((math.cos(R(up)) * length, 0, math.sin(R(up)) * length))
    def tuft(k, at, size, colors, seed, n=13):
        r = random.Random(seed)
        for i in range(n):  # flat, torn leaf slabs lying every way
            l = 1 - 2 * (i + 0.5) / n; q = math.sqrt(1 - l * l); a = i * 2.4
            k.box((at[0] + q * math.cos(a) * size * 0.55, at[1] + q * math.sin(a) * size * 0.5, at[2] + l * size * 0.36), (size * r.uniform(0.55, 0.85), size * r.uniform(0.45, 0.7), size * 0.2), r.choice(colors), rot=(r.uniform(-32, 32), r.uniform(-32, 32), r.uniform(0, 90)), bevel=0.03, rough=1)
    def fir(k, leaf, snow, n, wide, c="4a3526"):
        r = random.Random(n); trunk(k, c, 7.2, 0.42)
        for i in range(n):
            z, w = 1.7 + i * 5.2 / n, wide * (1 - i / (n + 0.6)); m = 9 if i < n - 2 else 6
            for j in range(m):  # drooping boughs, each with its load of snow
                q = k.sub((0, 0, z), (0, 0, j * 360 / m + i * 23 + r.uniform(-8, 8))); l = w * r.uniform(0.82, 1.12)
                q.cyl((l * 0.48, 0, 0), l * 0.27, l, leaf[(i + j) % len(leaf)], rot=(0, 104, 0), top=0.03, sides=4, bevel=0, rough=1)
                if snow and (j + i) % 3: q.box((l * 0.5, 0, l * 0.1), (l * 0.62, l * 0.3, 0.13), SNOW, rot=(0, 15, 0), bevel=0.04)
        k.cyl((0, 0, 7.2), 0.32, 1.3, SNOW if snow else leaf[0], top=0.02, sides=5, bevel=0)
    def w1(k): fir(k, ("2f5a42", "3a6a4a"), True, 7, 2.6)
    def w2(k): fir(k, ("47707e", "3a5f70"), True, 9, 2.0)
    def w3(k):  # dead and frozen
        trunk(k, "5a5450", 5.2, 0.55, 0.4)
        for i, (z, t, l, u) in enumerate(((2.4, 200, 2.4, 40), (3.0, 330, 2.7, 45), (3.7, 150, 2.2, 55), (4.2, 20, 2.3, 50), (4.6, 250, 2.0, 70), (4.9, 80, 1.8, 65))):
            q = bough(k, z, t, l, u, "5a5450", 0.2); q.cyl((0.35, 0, 0.3), 0.07, 1.1, "5a5450", rot=(0, 50, 0), top=0.01, sides=4, bevel=0); q.cyl((-0.1, 0.2, 0.4), 0.06, 0.9, "5a5450", rot=(-30, 0, 0), top=0.01, sides=4, bevel=0)
            for d in (0.1, 0.45, 0.8): q.cyl((-d * l * 0.8, 0, -d * l * 0.62 - 0.35), 0.08, 0.7 - d * 0.3, "bfe6f8", rot=(180, 0, 0), top=0.01, sides=5, bevel=0, glow=0.3)
            q.box((-0.5, 0, -0.32), (1.1, 0.22, 0.13), SNOW, rot=(0, -u, 0), bevel=0.04)
    def w4(k):
        [crystal(k, (x, y, 0), (0, a, 0), l, w, c, glow=0.15) for x, y, a, l, w, c in ((0, 0, 3, 6.6, 0.9, "78b4cc"), (-1, 0, -24, 4.4, 0.6, "9cd0e0"), (1, 0.3, 22, 5.0, 0.65, "6aa4c0"), (0.4, -0.8, 14, 2.6, 0.45, "b4dcea"), (-0.5, -0.7, -40, 2.4, 0.4, "8cc4d8"))]
        [k.box((1.7 * math.cos(R(a)), 1.3 * math.sin(R(a)), 0.2), (1.3, 1.1, 0.9), "565c64", rot=(a % 40, a % 30, a), bevel=0.12) for a in range(0, 360, 45)]
    def oak(k, c, leaf, seed, at):
        trunk(k, c, 4.2, 0.62, 0.25)
        for i, (t, l, u) in enumerate(((190, 2.2, 42), (350, 2.3, 40), (100, 2.0, 60), (270, 1.8, 52))): bough(k, 2.6 + i * 0.35, t, l, u, c, 0.24)
        for i, (x, y, z, q) in enumerate(at): tuft(k, (x, y, z), q, leaf, seed + i)
    def m1(k): oak(k, "4f3a28", ("4c7030", "5c8238", "3e5f2a"), 3, ((-1.7, 0, 4.5, 1.9), (1.8, 0.1, 4.4, 1.9), (0.1, 0.4, 5.9, 2.3), (-0.6, -0.9, 4.9, 1.7), (1.0, -0.8, 5.3, 1.6)))
    def m2(k):
        trunk(k, "cfc8ba", 6.4, 0.36, -0.3); [k.box((-z * 0.045, -0.3 + z * 0.02, z), (0.5, 0.12, 0.13), "2c2826", rot=(0, z * 40 % 20 - 10, 0), bevel=0) for z in (0.9, 1.4, 2.1, 2.7, 3.4)]
        for i, (z, t, l) in enumerate(((3.1, 190, 1.5), (3.7, 340, 1.6), (4.4, 210, 1.4), (5.0, 20, 1.3), (5.6, 180, 1.0))): q = bough(k, z, t, l, 38, "b8b0a2", 0.12); tuft(q, (0, 0, 0.1), 1.35 - i * 0.08, ("b8923a", "a87a2c", "c8a850"), i, 11)
        tuft(k, (-0.3, 0, 6.6), 1.3, ("b8923a", "c8a850"), 9, 11)
    def a1(k): oak(k, "41301f", ("9a4a24", "b0622c", "7f3520"), 20, ((-1.8, 0, 4.3, 1.8), (1.8, 0.1, 4.7, 1.8), (0, 0.3, 5.9, 2.1), (-0.5, -0.9, 5.0, 1.5)))
    def c1(k):  # ribbed, spined, scarred
        def col(at, h, w):
            for i in range(9): a = R(i * 40); k.cyl((at[0] + math.cos(a) * w * 0.72, at[1] + math.sin(a) * w * 0.72, at[2]), w * 0.34, h, ("56703a", "4a6233")[i % 2], top=w * 0.24, sides=6, bevel=0.06)
            for i in range(int(h * 5)): a = i * 2.4; k.cyl((at[0] + math.cos(a) * w * 1.08, at[1] + math.sin(a) * w * 1.08, at[2] - h / 2 + 0.3 + i * (h - 0.5) / (h * 5)), 0.035, 0.4, "d8cba0", rot=(0, 90, math.degrees(a)), top=0.005, sides=4, bevel=0)
        col((0, 0, 3), 6, 0.95)
        for s in (-1, 1): k.cyl((s * 1.3, 0, 2.6 + s * 0.5), 0.42, 1.3, "4a6233", rot=(0, 90, 0), sides=8); col((s * 1.95, 0, 3.7 + s * 0.5), 2.5, 0.52)
        [k.box((1.2 * math.cos(R(a)), 1.2 * math.sin(R(a)), 0.15), (0.8, 0.7, 0.5), "8a6a4a", rot=(a % 25, 0, a), bevel=0.1) for a in range(0, 360, 60)]
    def b1(k):  # burnt through, still glowing inside
        trunk(k, "241e20", 4.4, 0.7, -0.3)
        for i, (z, t, l, u) in enumerate(((2.4, 195, 2.5, 48), (2.9, 345, 2.7, 42), (3.6, 160, 2.2, 62), (3.9, 40, 2.4, 55), (4.2, 270, 2.0, 72))): q = bough(k, z, t, l, u, "241e20", 0.24); q.cyl((0.25, 0, 0.35), 0.09, 1.0, "241e20", rot=(0, 35, 0), top=0.01, sides=4, bevel=0); crystal(q, (-0.1, 0, -0.1), (0, 90 - u, 0), 0.6, 0.12, "ff7a24", glow=3)
        [k.box((x, -0.55 + z * 0.06, z), (0.13, 0.2, l), "ff6a1c", rot=(0, a, 0), bevel=0, glow=3) for x, z, l, a in ((0.1, 1.0, 1.1, 12), (-0.2, 2.0, 1.0, -18), (0.0, 2.9, 0.7, 15))]
    return [("WINTER: SNOWY PINE", w1), ("WINTER: TALL FIR", w2), ("WINTER: FROZEN DEAD TREE", w3), ("WINTER: ICE CRYSTAL", w4), ("MEADOW: OLD OAK", m1),
            ("MEADOW: GOLD BIRCH", m2), ("WOODS: AUTUMN OAK", a1), ("CANYON: CACTUS", c1), ("CRATER: BURNT TREE", b1)], 5, 7.4, 8.4, 3.7, 12


def shops():
    IRON, HIDE_ = "7a828c", "8a6a48"
    def egg(k, z, s, shell, scale_):  # a beast's egg in scales, not an easter egg
        k.ball((0, 0, z), (s, s, s * 1.3), shell, rough=0.9)
        for row in range(6):
            l = -0.72 + row * 0.29; q = math.sqrt(1 - l * l); m = max(5, int(11 * q))
            for j in range(m): a = (j + row % 2 / 2) * 2 * math.pi / m; k.sub((q * math.cos(a) * s * 0.49, q * math.sin(a) * s * 0.49, z + l * s * 0.65), (0, 0, math.degrees(a))).box((0, 0, 0), (s * 0.1, s * 0.27, s * 0.25), scale_[(row + j) % len(scale_)], rot=(45, l * -50 - 14, 0), bevel=s * 0.02)
    def crack(k, z, s, c): [k.box((x * s, -s * 0.52, z + y * s), (s * 0.3, s * 0.12, s * 0.05), c, rot=(0, a, 0), bevel=0, glow=3) for x, y, a in ((-0.12, 0.1, 50), (0.03, 0.05, -45), (0.16, 0.12, 40), (0.1, -0.16, 70))]
    def rocks(k, r, n=9, c="5d5f66"): [k.box((r * math.cos(R(i * 360 / n)), r * math.sin(R(i * 360 / n)), 0.35), (1.2, 1.0, 0.9 + i % 3 * 0.25), c, rot=(i * 17 % 25, i * 11 % 20, i * 40), bevel=0.14) for i in range(n)]
    def e1(k): [k.sub((0, 0, 0.5 + i % 4 * 0.2), (0, 0, i * 21)).cyl((0, -1.75, 0), 0.13, 3.0, ("6a5038", "4f3a28")[i % 2], rot=(0, 90 + i % 5 * 7 - 14, 0), top=0.05, sides=5, bevel=0) for i in range(26)]; egg(k, 2.9, 3.0, "8a7a60", ("a8946e", "93805c"))
    def e2(k):  # held in an iron cage
        k.cyl((0, 0, 0.5), 2.0, 1.0, "3a3d44", sides=8, bevel=0.1, **G); k.cyl((0, 0, 5.7), 1.9, 0.5, "3a3d44", top=1.2, sides=8, bevel=0.06, **G); [k.cyl((1.75 * math.cos(R(a)), 1.75 * math.sin(R(a)), 3.2), 0.1, 4.8, IRON, sides=6, bevel=0, **G) for a in range(22, 360, 45)]; k.ring((0, 0, 3.4), 1.8, 0.11, IRON, **G); egg(k, 3.1, 2.4, "3a2a4a", ("5a4478", "4a3866")); crack(k, 3.1, 2.4, "c070ff")
    def e3(k): rocks(k, 1.8, 9, "3a3238"); k.cyl((0, 0, 0.4), 1.6, 0.4, "ff7a24", glow=2.5, sides=9); egg(k, 3.0, 3.0, "3a2a28", ("5a3a30", "4a3030")); crack(k, 3.0, 3.0, "ff8a2a")
    def board(k, z, text, y=-1.2, wide=3.8): k.box((0, y, z), (wide, 0.25, 1.05), "4a3424", rot=(0, 2, 0), bevel=0.05); [k.box((s * wide * 0.45, y - 0.12, z), (0.18, 0.14, 1.15), IRON, bevel=0.02, **G) for s in (-1, 1)]; k.text((0, y - 0.2, z), text, 0.62, "f0dcb0", glow=0.6)
    def stall(k, cloth, text):  # timber, crates and a patched hide roof
        for i in range(6): k.box((-2.2 + i * 0.88, -0.4, 1.0), (0.84, 0.25, 2.0 + i % 2 * 0.1), ("6b4a30", "5a3d28")[i % 2], rot=(0, i % 3 - 1, 0), bevel=0.04)
        k.box((0, 0.5, 2.1), (5.6, 2.2, 0.25), "7c5838", bevel=0.05); [k.box((s * 2.6, 0.3 + d, 2.7), (0.36, 0.36, 5.4), "4a3424", rot=(0, s * 2, 0), bevel=0.05) for s in (-1, 1) for d in (-0.6, 1.2)]
        for i in range(6): k.box((-2.5 + i, -0.2, 5.4 - i % 2 * 0.08), (1.08, 3.9, 0.14), cloth[i % len(cloth)], rot=(20, i % 3 * 3 - 3, 0), bevel=0.03); k.box((-2.5 + i, -2.0, 4.55 - i % 2 * 0.2), (0.8, 0.1, 0.6), cloth[i % len(cloth)], rot=(8, i * 5 % 12 - 6, 0), bevel=0.02)
        board(k, 6.5, text); k.box((2.1, -1.6, 0.6), (1.2, 1.2, 1.2), "7c5838", rot=(0, 0, 14), bevel=0.05); k.cyl((-2.1, -1.7, 0.7), 0.6, 1.4, "5a3d28", sides=9, bevel=0.1)
    def s1(k): stall(k, ("7a3028", "6a2822", HIDE_), "SHOP"); sword(k.sub((-0.9, -0.1, 2.4), (0, 80, 0), 0.6), IRON, "8a6a48"); shield(k.sub((1.3, -0.2, 3.1), scale=0.55), "3b4f74", IRON, None, **G)
    def s2(k): stall(k, ("4a3a62", "5a4a72", HIDE_), "EGGS"); [egg(k.sub((x, -0.1, 2.1), scale=0.42), 1.5, 2.2, a, (b, a)) for x, a, b in ((-1.6, "4f6a38", "6a8848"), (0, "8a6a2c", "b08a3c"), (1.6, "4a3866", "6a5490"))]
    def s3(k):  # a cave where eggs hatch
        for i, (x, y, z, w, h) in enumerate(((-2.2, 0.4, 2, 2, 4.4), (2.2, 0.4, 1.9, 2.1, 4.2), (0, 1.2, 4.4, 5, 2.2), (-1.4, 0.8, 5.2, 2.4, 1.8), (1.3, 1, 5.0, 2.6, 1.6), (0, 2.6, 2.4, 5, 5))): k.box((x, y, z), (w, 2.6, h), ("63656c", "55575e", "70706f")[i % 3], rot=(i * 7 % 12 - 6, i * 11 % 16 - 8, i * 9), bevel=0.3)
        k.box((0, 1.0, 1.8), (2.8, 0.6, 3.4), "17130f", bevel=0.1); k.cyl((0, 0.2, 0.2), 1.3, 0.3, "ff8a2a", glow=2, sides=9); egg(k.sub((0, 0, 0.2), scale=0.6), 1.7, 2.4, "8a6a2c", ("b08a3c", "8a6a2c")); [k.cyl((x, -0.9, 3.5), 0.22, 1.1, "d9c9a4", rot=(180, 0, 0), top=0.01, sides=5, bevel=0) for x in (-1.0, -0.4, 0.3, 0.9)]; board(k, 5.4, "EGG CAVE", -1.5, 4.4)
    def s4(k):  # a smith's house of stone and timber
        k.box((0, 1, 1.9), (5, 3.4, 3.8), "77736c", bevel=0.12); [k.box((s * 2.45, -0.7, 1.9), (0.4, 0.4, 4), "4a3424", bevel=0.04) for s in (-1, 1)]; k.box((0, -0.75, 3.7), (5.4, 0.4, 0.4), "4a3424", bevel=0.04)
        for r in range(4):
            for i in range(7): k.box((-2.7 + i * 0.9, -1.1 + r * 0.6, 4.0 + r * 0.6), (0.86, 1.0, 0.18), ("4a4550", "3d3944", "57505a")[(i + r) % 3], rot=(42, i * 3 % 5 - 2, 0), bevel=0.03)
        k.box((0, -0.8, 1.3), (1.5, 0.25, 2.6), "5a3d28", bevel=0.05); [k.box((0, -0.95, z), (1.5, 0.1, 0.2), IRON, bevel=0.02, **G) for z in (0.6, 2.0)]; [k.box((s * 1.65, -0.75, 2.2), (0.9, 0.1, 0.9), "ffb050", glow=1.3) for s in (-1, 1)]; k.box((1.8, 1.8, 6.0), (0.9, 0.9, 2.4), "5d5f66", bevel=0.08); board(k, 4.7, "SHOP", -1.6, 2.6)
    return [("EGG: NEST", e1), ("EGG: IRON CAGE", e2), ("EGG: EMBER ROCK", e3), ("SHOP: TRADER STALL", s1), ("EGG SHOP: STALL", s2), ("EGG SHOP: CAVE", s3), ("SHOP: SMITH HOUSE", s4)], 4, 7.4, 8.6, 3.6, 12


designs, columns, wide, tall, middle, tilt = globals()[WANT]()
rows = math.ceil(len(designs) / columns)
e = R(tilt)
step = tall + 1.5
up, out = Vector((0, math.sin(e), math.cos(e))), Vector((0, -math.cos(e), math.sin(e)))
for i, (name, draw) in enumerate(designs):
    row, column = divmod(i, columns)
    spot = Vector(((column - (columns - 1) / 2) * wide, 0, 0)) + up * (((rows - 1) / 2 - row) * step)
    face = Kit(); face.m = Matrix.Translation(spot) @ Matrix.Rotation(-e, 4, "X")  # its card looks at the camera
    deep = wide * 0.9
    face.box((0, deep, 0), (wide * 0.96, 0.2, step * 0.95), ("3b4650", "4a3f3a", "46503c", "3a4454", "54483a", "444049")[column % 6], glow=0.35, bevel=0.1)
    before = set(bpy.data.objects)
    draw(Kit(spot.x, spot.y - middle * math.sin(e) * 0, spot.z - middle * math.cos(e) + 0.35).sub(rot=(0, 0, 0 if WANT in ("camps", "lairs", "signs", "shops") else 20)))
    print("drawn", i, round(time.perf_counter() - BEGUN, 1), flush=True)
    weather([o for o in bpy.data.objects if o not in before and o.type == "MESH"])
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
bg.inputs[0].default_value, bg.inputs[1].default_value = (*lin("a9b6c4"), 1), 0.55
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.type, cam.data.clip_end = "ORTHO", 900
width, height = columns * wide, rows * step
cam.data.ortho_scale = max(width, height)
cam.location = out * 200
cam.rotation_euler = (R(90) - e, 0, 0)
scene.render.resolution_x, scene.render.resolution_y = 1500, int(1500 * height / width)
scene.render.engine = "CYCLES"
scene.cycles.samples, scene.cycles.use_denoising = 20, True
scene.cycles.max_bounces = 3
scene.cycles.device = "CPU"  # the graphics card hung on these surfaces
scene.render.threads_mode, scene.render.threads = "FIXED", 7
print("RENDER ON", scene.cycles.device, "built in", round(time.perf_counter() - BEGUN), flush=True)
scene.view_settings.view_transform = "Standard"
os.makedirs(os.path.join(OUT, "picks"), exist_ok=True)
scene.render.filepath = os.path.join(OUT, "picks", WANT + ".png")
bpy.ops.render.render(write_still=True)
print("DONE", WANT, round(time.perf_counter() - BEGUN), "s")
