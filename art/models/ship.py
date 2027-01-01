"""The map models for the game, one file for each mesh: few triangles, flat colours, hidden faces gone.
Run: blender --background --factory-startup --python art/models/ship.py -- <folder> <group or name> ...
Groups: trees, camps, bosses, eggs, shops, signs, gear; names as in GROUPS, for example raider_tents.
Writes <name>.fbx and <name>.json: triangles, size and middle in studs, for scripts/import-people.js.
The origin is the foot (a camp: the middle of its floor; gear: where it is held). With no turn at all the front looks to -Z in Roblox.
  <camp>         what one can bump into
  <camp>_floor   ground, path and rim
  <name>_glow    what shines, made neon by the game; trees stay one mesh, there are thousands of them
  <egg>_nest     the nest, so that the egg can shake
Left out, because the game has its own: guards, bosses, cages, the signs and trees of a camp, the shopkeeper."""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
from kit import *
import camps, nature, shops, light, gear

TREES = {n.lower().replace(" ", "_"): fn for n, (fn, _) in nature.TREES.items()}
TREES["palm"] = lambda g: camps.palm(g, 10.0)
RADIUS = {"raider_tents": 23, "log_fort": 26, "rock_towers": 28, "troll_tents": 30, "volcano_throne": 35, "jungle_ruin": 35, "frozen_bowl": 35}
SIGNS = {"sign_" + n.lower().replace(" ", "_"): n for n in camps.THEMES}
GEAR = ("hunter_bow", "bone_bow", "shield_knight", "shield_moss", "shield_iron_wood", "storm_claw", "raw_crystal", "horned_skull", "ember_root", "long_sword", "long_bow", "war_hammer", "tower_shield", "knight_shield")
GROUPS = {"gear": list(GEAR), "trees": list(TREES), "camps": list(RADIUS)[:4], "bosses": list(RADIUS)[4:], "eggs": ["egg_stripes", "egg_lava", "egg_star"], "shops": ["market_stall", "egg_house"], "signs": list(SIGNS)}


def words(m):
    """A sign's words as flat letters: triangles in studs and their colour."""
    out = []
    for body, pos, size, color in m.texts:
        t = text(body, pos, size, color)
        t.data.resolution_u = 1
        t.data.extrude = 0
        bpy.context.view_layer.update()
        me = bpy.data.meshes.new_from_object(t.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        me.transform(t.matrix_world)
        me.calc_loop_triangles()
        tris = []
        for q in me.loop_triangles:
            a, b, c = (C.inverted() @ me.vertices[i].co for i in q.vertices)
            tris.append((a, b, c) if (b - a).cross(c - a).z < 0 else (a, c, b))  # towards the reader, at -Z
        out.append((tris, (*color, 1)))
        bpy.data.objects.remove(t)
    return out


def drawn(name):
    """What a thing is made of: suffix -> Geo, and the words on it."""
    if name in TREES or name in GEAR:
        g = Geo(5)
        (TREES.get(name) or getattr(gear, name))(g)
        return {"": g}, []
    m = Model(name)
    if name in SIGNS:
        camps.sign(m, SIGNS[name])
        return {"": m["Sign"]}, words(m)
    if name in GROUPS["eggs"]:
        getattr(shops, name)(m)
        return {"": m["Egg"], "_nest": m["Nest"]}, []
    if name in GROUPS["shops"]:
        getattr(shops, name)(m)
        m.parts.pop("Keeper", None)
        out = {}
    else:
        old = camps.cage, camps.guards, camps.sign
        camps.cage = camps.guards = camps.sign = lambda *a, **k: None
        m = getattr(camps, name)()
        camps.cage, camps.guards, camps.sign = old
        m.parts.pop("Trees", None)
        out = {"_floor": m.parts.pop("Ground")}
    g = out[""] = Geo(1)
    for src in m.parts.values():
        n = len(g.v)
        g.v += src.v
        g.f += [[n + i for i in f] for f in src.f]
        g.c += src.c
        g.m += src.m
    return out, []


def in_the_way(bm, z):
    """Does anything stand on the spot of the game's cage, 8 x 8 studs at x = 0?"""
    for f in bm.faces:
        q = [C.inverted() @ v.co for v in f.verts]
        for i in range(66):  # points spread over the triangle
            p = q[0].lerp(q[1], (i % 11) / 10).lerp(q[2], (i // 11) / 5)
            if abs(p.x) < 4 and abs(p.z - z) < 4 and 0.4 < p.y < 9:
                return [round(v, 1) for v in p]


def ship(folder, name):
    reset()
    kit.LITE = True
    geos, letters = drawn(name)
    whole, out = bmesh.new(), {}
    for i, (suffix, g) in enumerate(geos.items()):
        ob = build("draft_" + name + suffix, g, Matrix.Identity(4))
        looks = ob.data
        for p in looks.polygons:
            assert p.material_index != 3, name + " has jelly"
            p.material_index += 4 * i
        whole.from_mesh(looks)
        out.setdefault(suffix, set()).update((4 * i, 4 * i + 1))
        out.setdefault("_glow" if name not in TREES else suffix, set()).add(4 * i + 2)
    light.unhide(whole, 40)
    for suffix, keep in out.items():
        bm = whole.copy()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index not in keep], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        if not bm.faces:
            continue
        for f in bm.faces:
            f.material_index = 0
        if suffix == "":
            layer = bm.loops.layers.float_color.active or bm.loops.layers.color.active
            for tris, color in letters:
                for t in tris:
                    for l in bm.faces.new([bm.verts.new(C @ v) for v in t]).loops:
                        l[layer] = color
            hit = name in RADIUS and in_the_way(bm, 0.45 * RADIUS[name])
            if hit:
                print("SHIP", name, "IS IN THE WAY of the cage at", hit, flush=True)
        pts = [C.inverted() @ v.co for v in bm.verts]
        lo, hi = ([f(p[i] for p in pts) for i in range(3)] for f in (min, max))
        info = {"triangles": len(bm.faces), "size": [round(b - a, 3) for a, b in zip(lo, hi)], "middle": [round((a + b) / 2, 3) for a, b in zip(lo, hi)]}
        assert info["triangles"] < 20000, name + " has too many triangles for Roblox"
        bm.transform(Matrix.Rotation(math.pi, 4, "Z"))  # Roblox turns a mesh round on import
        me = looks.copy()
        bm.to_mesh(me)
        bm.free()
        me.name = name + suffix
        assert me.name == name + suffix
        o = bpy.data.objects.new(me.name, me)
        bpy.context.scene.collection.objects.link(o)
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        light.fbx(folder, me.name, object_types={"MESH"})
        with open(os.path.join(folder, me.name + ".json"), "w", newline="\n") as f:
            json.dump(info, f)
        print("SHIP", me.name, info["triangles"], info["size"], info["middle"], flush=True)
    whole.free()


if __name__ == "__main__":
    folder, *names = sys.argv[sys.argv.index("--") + 1:]
    os.makedirs(folder, exist_ok=True)
    for n in names:
        for one in GROUPS.get(n, [n]):
            ship(folder, one)
