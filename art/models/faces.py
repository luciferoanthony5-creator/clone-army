"""All faces side by side on bare heads."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from people import *
import enemies


def head(name, skin, draw):
    m = Model(name)
    m["Head"].lathe((0, 4, 0), [(0.44, 0), (0.56, 0.05), (R, 0.17), (R, 1.03), (0.56, 1.15), (0.44, 1.2)], skin, 24)
    draw(Face(m["Head"]))
    m.lift = -3.98
    return m


def classic(f): f.eyes(); f.smile()
def brave(f): f.eyes(); f.brows(0.25); f.smile(skew=0.18)
def cheer(f): f.eyes(); f.brows(-0.1, v=0.97, w=0.05); f.grin()
def cool(f): f.eyes(); f.brows(-0.1, v=0.94, w=0.05); f.smile(w=0.2, skew=0.3, bend=1.4)
def worried(f): f.eyes(); f.brows(-0.35, v=0.95, w=0.05); f.frown(w=0.14)
def mean(f): f.eyes(cut=0.5); f.brows(0.45, v=0.86, w=0.075); f.frown(w=0.16)
def gritted(f): f.eyes(cut=0.4, h=0.22, w=0.115); f.brows(0.45, v=0.84, w=0.09); f.clench(w=0.2, v=0.3, h=0.15)
def dark(f):
    for s in SIDES:
        f.pill(s * 0.21, 0.66, 0.17, 0.24, "!crimson", cut=0.6)
    f.jagged(w=0.27, v=0.32, h=0.1, n=5, color="!crimson", bend=0.7)


if __name__ == "__main__":
    reset()
    ms = [head("Classic", "skin", classic), head("Brave", "skin_tan", brave), head("Cheerful", "skin_brown", cheer), head("Cool", "skin", cool),
          head("Caged", "skin_tan", worried), head("Mean", "skin_brown", mean), head("Gritted", "skin_tan", gritted), head("Dark", "ink", dark)]
    t = Model("Troll")
    enemies.troll_body(t)
    g = Model("Golem")
    enemies.golem_body(g)
    for m in (t, g):
        m.parts = {"Head": m.parts["Head"]}
        m.lift = -3.9
    sheet("25-faces", ms + [t, g], spacing=1.95, size=(2400, 640), wide=0.72, label=0.2, turn=-8, ground="blue_d", view=(0, 0.08, 1))
