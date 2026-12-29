"""Bodies, faces and hand-held things shared by the player classes, clones and enemies."""
import math

from kit import *

R = 0.605  # head radius


class Face:
    """Draws a Roblox-style face on the front of a head: flat black shapes, no nose.
    u runs across, v up from the chin; the head's own round front bends the shapes."""

    def __init__(self, g, y=4.0, r=R, flat=None, z=0.0, s=1.0):
        self.g, self.y, self.r, self.flat, self.z, self.s, self.k = g, y, r, flat, z, s, 0

    def at(self, u, v, lift):
        u, v = u * self.s, v * self.s
        if self.flat is not None:
            return (u, self.y + v, self.flat - lift)
        a = u / self.r
        return ((self.r + lift) * math.sin(a), self.y + v, self.z - (self.r + lift) * math.cos(a))

    def strip(self, top, bottom, color):
        """Fills between two lines with the same number of points, left to right."""
        self.k += 1
        lift = 0.008 + 0.005 * self.k
        n = len(top)
        v = [self.at(*p, lift) for p in top] + [self.at(*p, lift) for p in bottom] + [self.at(*p, -0.02) for p in top] + [self.at(*p, -0.02) for p in bottom]
        f = []
        for i in range(n - 1):
            f += [(i, i + 1, n + i + 1, n + i), (i, 2 * n + i, 2 * n + i + 1, i + 1), (n + i, n + i + 1, 3 * n + i + 1, 3 * n + i), (2 * n + i, 3 * n + i, 3 * n + i + 1, 2 * n + i + 1)]
        f += [(0, n, 3 * n, 2 * n), (n - 1, 3 * n - 1, 4 * n - 1, 2 * n - 1)]
        self.g.mesh(v, f, color)

    def stroke(self, fn, a, b, w, color="ink", n=14):
        """A brush line v = fn(u) from a to b with rounded ends."""
        top, bot = [], []
        for i in range(n + 1):
            t = i / n
            u = a + (b - a) * t
            e = 1e-3
            sl = (fn(u + e) - fn(u - e)) / (2 * e)
            k = math.sqrt(1 + sl * sl)
            h = w / 2 * math.sqrt(max(0.0, 1 - max(0, abs(2 * t - 1) - 0.82) ** 2 / 0.18 ** 2) + 0.02)
            top.append((u - sl / k * h, fn(u) + h / k))
            bot.append((u + sl / k * h, fn(u) - h / k))
        self.strip(top, bot, color)

    def pill(self, u, v, w, h, color="ink", cut=None):
        """Upright eye with round ends. cut slants its top like a frown: + lowers the inner side."""
        n = 10
        top, bot = [], []
        for i in range(n + 1):
            x = math.cos(math.pi * (1 - i / n)) * w / 2
            q = h / 2 - w / 2 + math.sqrt(max(0, w * w / 4 - x * x))
            t = v + q
            if cut is not None:
                t = min(t, v + h * 0.2 + (x if u > 0 else -x) * cut)
            top.append((u + x, t))
            bot.append((u + x, v - q))
        self.strip(top, bot, color)

    def eyes(self, color="ink", w=0.125, h=0.27, gap=0.2, v=0.68, cut=None, shine=True):
        for s in SIDES:
            self.pill(s * gap, v, w, h, color, cut)
        if shine:
            for s in SIDES:
                self.pill(s * gap + w * 0.14, v + (h * 0.2 if cut is None else -h * 0.02), w * 0.36, h * 0.26, "white")

    def brows(self, slant=0.0, v=0.93, w=0.07, color="ink", gap=0.21, half=0.13):
        """slant > 0 is angry."""
        for s in SIDES:
            self.stroke(lambda u, s=s: v + (u * s - gap) * slant, s * gap - half, s * gap + half, w, color, 8)

    # mouths
    def smile(self, w=0.23, v=0.33, bend=1.9, t=0.055, color="ink", skew=0.0):
        self.stroke(lambda u: v + bend * u * u + skew * u, -w, w, t, color)

    def frown(self, w=0.2, v=0.37, bend=1.8, t=0.06, color="ink", skew=0.0):
        self.stroke(lambda u: v - bend * u * u + skew * u, -w, w, t, color)

    def grin(self, w=0.27, v=0.42, h=0.24, teeth=True, tongue=True, skew=0.0):
        n = 14
        us = [-w + 2 * w * i / n for i in range(n + 1)]
        low = lambda u, k=1.0: v + skew * u - 0.02 - h * k * math.sqrt(max(0, 1 - (u / w) ** 2))
        self.strip([(u, v + skew * u + 0.02) for u in us], [(u, low(u)) for u in us], "ink")
        if tongue:
            u2 = [u * 0.55 for u in us]
            self.strip([(u, low(u) + 0.03 + 0.09 * math.sqrt(max(0, 1 - (u / (w * 0.55)) ** 2))) for u in u2], [(u, low(u) + 0.025) for u in u2], "tongue")
        if teeth:
            u2 = [u * 0.86 for u in us]
            self.strip([(u, v + skew * u - 0.005) for u in u2], [(u, max(v + skew * u - 0.085, low(u) + 0.02)) for u in u2], "white")

    def clench(self, w=0.24, v=0.33, h=0.15, n=4, color="white", rim="ink"):
        """Gritted teeth."""
        self.strip([(-w - 0.035, v + h / 2), (-w + 0.02, v + h / 2 + 0.035), (0, v + h / 2 + 0.035), (w - 0.02, v + h / 2 + 0.035), (w + 0.035, v + h / 2)],
                   [(-w - 0.035, v - h / 2), (-w + 0.02, v - h / 2 - 0.035), (0, v - h / 2 - 0.035), (w - 0.02, v - h / 2 - 0.035), (w + 0.035, v - h / 2)], rim)
        c = 2 * w / n
        k = self.k
        for i in range(n):
            for lo, hi in ((v + 0.008, v + h / 2), (v - h / 2, v - 0.008)):
                self.k = k
                a, b = -w + i * c + 0.008, -w + (i + 1) * c - 0.008
                self.strip([(a, hi), (b, hi)], [(a, lo), (b, lo)], color)

    def jagged(self, w=0.28, v=0.34, h=0.13, n=6, color="!lava", bend=0.6):
        """A zigzag monster mouth."""
        us = [-w + 2 * w * i / (n * 2) for i in range(n * 2 + 1)]
        mid = [(u, v + bend * u * u + (h * 0.32 if i % 2 else -h * 0.32)) for i, u in enumerate(us)]
        self.strip([(u, q + h / 2 * (1 - (abs(u) / w) ** 3)) for u, q in mid], [(u, q - h / 2 * (1 - (abs(u) / w) ** 3)) for u, q in mid], color)


# -- the body -------------------------------------------------------------------------------

HEAD = [(0.44, 0), (0.56, 0.05), (R, 0.17), (R, 1.03), (0.56, 1.15), (0.44, 1.2)]  # outline of the head; modern.py rounds it
EDGE = 0.07  # how soft the edges of the body are; lean.py raises it


def body(m, skin="skin", shirt="blue", pants="blue_d", sleeve=None, shoes=None, head=True):
    """The plain blocky avatar, five studs tall, before any gear."""
    if head:
        m["Head"].lathe((0, 4, 0), HEAD, skin, 24 if len(HEAD) < 8 else 40)
    m["Torso"].box((0, 3, 0), (2, 2, 1), shirt, bevel=EDGE)
    for s, a, l in ((1, "RArm", "RLeg"), (-1, "LArm", "LLeg")):
        m[a].box((s * 1.5, 3, 0), (0.98, 2, 0.98), skin, bevel=EDGE)
        if sleeve:
            m[a].box((s * 1.5, 3.42, 0), (1.03, 1.2, 1.03), sleeve, bevel=EDGE - 0.01)
        m[l].box((s * 0.5, 1, 0), (0.98, 2, 0.98), pants, bevel=EDGE)
        if shoes:
            boot(m[l], s, shoes)


def boot(g, s, color, sole="ink", top=0.75, cuff=None):
    g.tube([(0.02, 0.53, 0.66, -0.12, 0.25), (0.26, 0.53, 0.64, -0.1, 0.3), (0.42, 0.53, 0.55, -0.02, 0.25), (top, 0.55, 0.55, 0, 0.25)], color, (s * 0.5, 0, 0))
    g.tube([(0, 0.55, 0.7, -0.12, 0.25), (0.12, 0.55, 0.7, -0.12, 0.25)], sole, (s * 0.5, 0, 0))
    if cuff:
        g.tube([(top - 0.08, 0.6, 0.6, 0, 0.3), (top + 0.12, 0.62, 0.62, 0, 0.3)], cuff, (s * 0.5, 0, 0), bevel=0.03)


def greave(g, s, color, trim, knee=None):
    g.tube([(0.55, 0.55, 0.56, 0, 0.35), (1.1, 0.59, 0.6, -0.01, 0.35), (1.38, 0.6, 0.62, -0.02, 0.35)], color, (s * 0.5, 0, 0))
    g.prism((s * 0.5, 1.36, -0.66), mirror([(0, 0.36), (0.3, 0.16), (0.24, -0.16), (0, -0.34)]), 0.18, knee or trim, bevel=0.05)


def bracer(g, s, color, trim, lo=2.2, hi=2.95):
    g.tube([(lo, 0.54, 0.54, 0, 0.35), (hi, 0.62, 0.62, 0, 0.35)], color, (s * 1.5, 0, 0))
    for y, w in ((lo + 0.05, 0.575), (hi - 0.02, 0.65)):
        g.tube([(y - 0.06, w, w, 0, 0.35), (y + 0.06, w, w, 0, 0.35)], trim, (s * 1.5, 0, 0))


def pauldron(g, s, color, trim, w=0.78, tiers=2, y=3.6, tilt=10):
    """Stacked shoulder plates."""
    with g.at((s * 1.55, y, 0), (0, 0, -s * tilt)):
        for i in range(tiers - 1, -1, -1):
            k, d = w * (1 - 0.07 * i), -0.27 * i
            g.tube([(d - 0.12, k, k * 0.96, 0, 0.45), (d + 0.14, k, k * 0.96, 0, 0.45), (d + 0.4, k * 0.74, k * 0.72, 0, 0.45), (d + 0.52, k * 0.4, k * 0.4, 0, 0.45)], color)
            g.tube([(d - 0.19, k * 1.05, k * 1.01, 0, 0.45), (d - 0.06, k * 1.05, k * 1.01, 0, 0.45)], trim)


def belt(g, color="leather_d", buckle="gold", y=2.2, w=1.05):
    g.tube([(y - 0.15, w, 0.57, 0, 0.2), (y + 0.15, w, 0.57, 0, 0.2)], color)
    if buckle:
        g.box((0, y, -0.6), (0.46, 0.4, 0.14), buckle, bevel=0.05)
        g.box((0, y, -0.68), (0.2, 0.16, 0.06), color, bevel=0.0)


def cape(g, color, trim=None, w=0.95, low=0.5, y=3.9, flare=1.25, ragged=0, z=0.62):
    n = max(1, ragged)
    top = [(-w, 0), (w, 0)]
    L = y - low
    if ragged:
        bot = []
        for i in range(2 * n + 1):
            bot.append((w * flare - 2 * w * flare * i / (2 * n), -L + (0.55 if i % 2 else 0) + (0.12 if i % 4 == 0 else 0)))
    else:
        bot = [(w * flare, -L), (-w * flare, -L)]
    g.prism((0, y, z), top + bot, 0.12, color, (-9, 0, 0), 0.03 if not ragged else 0)
    if trim and not ragged:
        with g.at((0, y, z), (-9, 0, 0)):
            g.box((0, -L + 0.16, 0), (w * flare * 1.96, 0.2, 0.18), trim, bevel=0.04)


# -- hand-held things: the grip is the origin, the business end points up --------------------

def in_hand(m, side=1, tip=-55, lean=0):
    """A frame in the fist, turned so a raised arm carries the thing upright."""
    return m["RArm" if side > 0 else "LArm"].at((side * 1.5, 2.16, -0.08), (tip, 0, lean), held=True)


def sword(g, blade="steel_l", guard="gold", grip="leather_d", L=3.0, w=0.24, edge="steel", glow=None):
    g.cyl((0, -0.05, 0), 0.12, 0.95, grip, segs=8)
    g.cyl((0, -0.6, 0), 0.19, 0.2, guard, segs=8)
    g.box((0, 0.48, 0), (1.15, 0.2, 0.32), guard, bevel=0.06)
    for s in SIDES:
        g.box((s * 0.55, 0.58, 0), (0.2, 0.32, 0.36), guard, bevel=0.06)
    v = lambda y, a, b: [(a, y, 0), (0, y, b), (-a, y, 0), (0, y, -b)]
    g.rings([v(0.55, w, 0.09), v(L - 0.45, w * 0.92, 0.08), [(0, L, 0)]], blade)
    g.box((0, 0.55 + (L - 1.2) / 2, 0), (0.09, L - 1.2, 0.2), glow or edge, bevel=0.02)


def cutlass(g, blade="steel_l", guard="brass", grip="leather_d", L=2.7):
    g.cyl((0, -0.05, 0), 0.12, 0.9, grip, segs=8)
    g.box((0, 0.44, 0), (0.7, 0.14, 0.4), guard, bevel=0.04)
    g.path([(0.32, 0.42, 0), (0.42, 0, 0), (0.18, -0.48, 0)], 0.07, guard, 6)
    g.prism((0, 0, 0), [(-0.17, 0.5), (0.17, 0.5), (0.24, 1.3), (0.5, 2.1), (0.62, L), (0.12, 2.3), (-0.12, 1.5)], 0.13, blade, bevel=0.03)


def bow(g, wood="wood", tip="gold", string="white", H=1.75, grip="leather_d", glow=None):
    """Held at its middle; the string side faces +X, the arrow flies toward -X."""
    for s in SIDES:
        g.path([(0, s * 0.1, 0), (-0.12, s * 0.6, 0), (0.12, s * 1.2, 0), (0.55, s * H, 0)], [0.15, 0.17, 0.13, 0.07], wood, 6)
        g.path([(0.55, s * H, 0), (0.42, s * (H + 0.24), 0)], [0.1, 0.05], tip, 6)
        g.box((-0.1, s * 0.62, 0), (0.34, 0.14, 0.34), tip, bevel=0.03)
        g.path([(0.5, s * H, 0), (0.55, 0, 0)], 0.028, string, 4)
    g.cyl((0, 0, 0), 0.17, 0.62, grip, segs=8)


def arrow(g, a, b, shaft="wood_l", head="steel_l", fletch="red"):
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    g.path([a, b], 0.045, shaft, 5)
    g.path([b, b + d * 0.1, b + d * 0.34], [0.02, 0.12, 0], head, 4)
    g.path([a - d * 0.05, a + d * 0.12, a + d * 0.4], [0.1, 0.15, 0.03], fletch, 4, flat=0.3)


def quiver(g, color="leather", trim="gold", fletch=("red", "white", "red"), at=(0.35, 3.3, 0.78), lean=-24):
    with g.at(at, (0, 0, lean)):
        g.cyl((0, 0, 0), 0.32, 1.7, color, segs=8, r2=0.38)
        g.cyl((0, 0.8, 0), 0.43, 0.16, trim, segs=8)
        g.cyl((0, -0.72, 0), 0.37, 0.16, trim, segs=8)
        for i, f in enumerate(fletch):
            x, z = (-0.17, 0.17, 0.0)[i % 3], (0.1, 0.08, -0.14)[i % 3]
            arrow(g, (x * 1.2, 1.5 + 0.1 * (i % 2), z), (x, 0.4, z), fletch=f)


def heater(w=1.0, h=1.25):
    """Outline of a classic pointed shield."""
    return mirror([(0, h), (w * 0.55, h * 0.94), (w, h * 0.98), (w * 1.0, h * 0.1), (w * 0.78, -h * 0.45), (w * 0.4, -h * 0.85), (0, -h * 1.1)])


def grow(poly, k):
    return [(x * k, y * k) for x, y in poly]


def on_arm(m, side=-1, out=0.98, y=2.6):
    """A frame on the outside of the forearm facing forward, for a shield."""
    return m["LArm" if side < 0 else "RArm"].at((side * 1.72, y, -out), (0, 0, 0), held=True)


def fur(g, pts, color="cream", size=0.34, drop=0.42):
    """A chunky fur trim: overlapping blocks along points on a body's front, edge or rim."""
    for i, p in enumerate(pts):
        k = 1 + 0.16 * (i % 2)
        g.rock(p, (size * k, drop * k, size * k), color, i + 3, (0, i * 31, 0), rough=0.1, cut=0.2)


def ring(n, rx, rz, y, a0=0, a1=360):
    """Points round the body."""
    return [(rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)), y, rz * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n)]


def hold_bow(m, *a, **kw):
    """Bow upright in the left fist, arm half raised, and an arrow ready in the right."""
    fletch = kw.pop("fletch", "red")
    head = kw.pop("head", "steel_l")
    with in_hand(m, -1, -52):
        with m["LArm"].at((0, 0, -0.1), (0, 38, 0)):
            bow(m["LArm"], *a, **kw)
    if fletch:
        with in_hand(m, 1, -90, 28):
            arrow(m["RArm"], (0, -1.0, 0), (0, 1.5, 0), fletch=fletch, head=head)
    m.pose.update({"LArm": (52, 0, -20), "RArm": (12, 0, 10)})
