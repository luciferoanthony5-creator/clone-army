"""Puts the store pictures together: a painted sky and meadow, the boss, an army of copies of the player's avatar
mixed with the special clones, and the avatar in front.
  python art/store_paint.py <thumbnail|icon> <folder> <out.png>
The folder holds the photos cut out by art/booth_cut.py (hero, rush, yay, hammer, bow) and the figures of art/store.py."""
import glob, math, os, random, sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

what, folder, out = sys.argv[1:]
K = 1.0
W, H = (int(v * K) for v in {"thumbnail": (1920, 1080), "icon": (1024, 1024)}[what])
rng = random.Random(11)
INK = (26, 18, 52)


def ramp(size, top, bottom):
    t = np.linspace(0, 1, size[1])[:, None, None]
    a = np.asarray(top) * (1 - t) + np.asarray(bottom) * t
    return Image.fromarray(np.broadcast_to(a, (size[1], size[0], 3)).astype("uint8"), "RGB").convert("RGBA")


def cloud(im, x, y, w, h, flat):
    """A heap of round puffs with a flat foot, white above and pale blue below."""
    m = Image.new("L", im.size)
    d = ImageDraw.Draw(m)
    n = 7
    for i in range(n):
        u = i / (n - 1)
        r = h * (0.32 + 0.5 * math.sin(math.pi * (0.1 + 0.8 * u)) * rng.uniform(0.75, 1.1))
        cx = x + (u - 0.5) * (w - r)
        d.ellipse((cx - r, y - r * 1.05, cx + r, y + r * 0.95), fill=255)
    if flat:
        d.rectangle((0, y + h * 0.12, im.width, im.height), fill=0)
    else:
        d.rectangle((x - w / 2 + h * 0.3, y, x + w / 2 - h * 0.3, im.height), fill=255)
    m = m.filter(ImageFilter.GaussianBlur(5 * K)).point(lambda v: max(0, min(255, (v - 96) * 4)))
    m = m.filter(ImageFilter.GaussianBlur(1.6 * K))
    im.paste(Image.new("RGBA", im.size, (196, 229, 255, 255)), (0, 0), m)
    light = ImageChops.multiply(m, ImageChops.offset(m, int(-6 * K), int(-h * 0.22)).filter(ImageFilter.GaussianBlur(8 * K)))
    im.paste(Image.new("RGBA", im.size, (255, 255, 255, 255)), (0, 0), light)


def backdrop(horizon):
    im = ramp((W, H), (0, 150, 255), (150, 230, 255))
    for x, y, w, h in ((0.27, 0.12, 0.26, 0.09), (0.86, 0.10, 0.34, 0.09), (0.06, 0.30, 0.16, 0.05), (0.02, 0.60, 0.42, 0.30), (0.98, 0.58, 0.46, 0.34), (0.5, 0.64, 0.5, 0.16)):
        cloud(im, x * W, y * H, w * W, h * H, y < 0.4)
    ground = ramp((W, int(H * (1 - horizon))), (112, 232, 34), (40, 170, 30))
    d = ImageDraw.Draw(ground)
    for _ in range(90):  # light and dark strokes of grass, larger towards the eye
        v = rng.random() ** 1.6
        x, y, s = rng.random() * W, v * ground.height, (8 + 60 * v) * K
        d.ellipse((x - s * 2.4, y - s * 0.16, x + s * 2.4, y + s * 0.16), fill=(140, 244, 60, 255) if rng.random() < 0.55 else (44, 178, 32, 255))
    im.paste(ground.filter(ImageFilter.GaussianBlur(3 * K)), (0, int(H * horizon)))
    return im


def finish(layer, bright=1.0, rich=1.15):
    """Clearer colours and a soft light along the upper left edge."""
    a = layer.getchannel("A")
    rgb = ImageEnhance.Color(ImageEnhance.Brightness(layer.convert("RGB")).enhance(bright)).enhance(rich)
    im = rgb.convert("RGBA")
    im.putalpha(a)
    return im


def ring(im, layer, px, color, soft=0.0):
    a = layer.getchannel("A").filter(ImageFilter.GaussianBlur(px)).point(lambda v: min(255, max(0, v - 10) * 9))
    if soft:
        a = a.filter(ImageFilter.GaussianBlur(soft)).point(lambda v: int(v * 0.8))
    im.paste(Image.new("RGBA", im.size, (*color, 255)), (0, 0), a)


def cut(name):
    q = Image.open(os.path.join(folder, name + ".png")).convert("RGBA")
    return q.crop(q.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox())


def photo(name, lift=1.25):
    """A photo of the avatar with its dark clothes lifted, so that the folds are seen in a small picture too."""
    q = cut(name)
    v = np.asarray(q).astype(float)
    v[..., :3] = 255 * (v[..., :3] / 255) ** (1 / lift)
    q = Image.fromarray(v.astype("uint8"), "RGBA")
    a = q.getchannel("A")
    q = ImageEnhance.Contrast(ImageEnhance.Color(q.convert("RGB")).enhance(1.35)).enhance(1.08).convert("RGBA")
    q.putalpha(a)
    return q


def stand(im, q, x, foot, tall, ink, glow=0.0, whole=None):
    """Puts a figure down: x is the middle of its body and foot the ground (0 to 1), tall its height (1 is the picture).
    whole: where the body's middle lies in the cut-out (a raised sword pushes it aside)."""
    k = tall * H / q.height
    q = q.resize((max(1, int(q.width * k)), int(q.height * k)), Image.LANCZOS)
    full = Image.new("RGBA", (W, H))
    full.paste(q, (int(x * W - q.width * (whole or 0.5)), int(foot * H - q.height)))
    if glow:
        ring(im, full, (ink + 7) * K, (255, 255, 255), glow * K)
    ring(im, full, ink * K, INK)
    im.alpha_composite(full)


# name: height of the cut-out against the body without the weapon, where the body's middle is
PHOTOS = {"rush": (1.50, 0.70), "yay": (1.0, 0.5), "hammer": (1.36, 0.64), "bow": (1.24, 0.42)}
DRAWN = ("statue", "cracked_rock", "starlight", "mushroom", "yeti")


def crowd(im, rows, order):
    """Rows from the back to the front: (ground, height, how many, from x, to x, haze)."""
    figures = {n: photo(n) for n in PHOTOS} | {n: finish(cut(n), 1.05, 1.2) for n in DRAWN}
    n = 0
    for foot, tall, count, left, right, haze in rows:
        row = Image.new("RGBA", (W, H))
        names = [(i, order[(n + i) % len(order)]) for i in range(count)]
        n += count
        for i, name in sorted(names, key=lambda v: v[1] in DRAWN):  # the special ones last: no arm or sword covers their faces
            more, middle = PHOTOS.get(name, (1.0, 0.5))
            x = left + (right - left) * (i + 0.5) / count + rng.uniform(-0.006, 0.006)
            stand(row, figures[name], x, foot + rng.uniform(-0.008, 0.008), tall * more * rng.uniform(0.97, 1.04), 3 if tall > 0.3 else 2, whole=middle)
        a = row.getchannel("A")
        row = Image.blend(row, Image.new("RGBA", (W, H), (150, 215, 255, 255)), haze)
        row.putalpha(a)
        shadow(im, row, foot - 0.03, 0.06, 0.5)
        im.alpha_composite(row)


def shadow(im, layer, down, tall, alpha):
    """A soft pool of shade on the grass where a layer stands."""
    a = layer.getchannel("A")
    q = Image.new("L", im.size)
    q.paste(a.resize((W, int(H * tall))), (0, int(H * down)))
    q = q.filter(ImageFilter.GaussianBlur(16 * K)).point(lambda v: int(v * alpha))
    im.paste(Image.new("RGBA", im.size, (16, 92, 44, 255)), (0, 0), q)


def rays(im, x, y, color, alpha):
    r = Image.new("L", im.size)
    d = ImageDraw.Draw(r)
    for i in range(18):
        a = i * math.tau / 18
        d.polygon([(x, y)] + [(x + 2 * W * math.cos(a + s), y + 2 * W * math.sin(a + s)) for s in (-0.085, 0.085)], fill=alpha)
    fade = Image.radial_gradient("L").resize((int(W * 1.5), int(W * 1.5)))
    f = Image.new("L", im.size)
    f.paste(ImageChops.invert(fade), (int(x - W * 0.75), int(y - W * 0.75)))
    im.paste(Image.new("RGBA", im.size, (*color, 255)), (0, 0), ImageChops.multiply(r, f))


def words(im, value, x, y, size, top, bottom, tilt):
    font = ImageFont.truetype(glob.glob(os.path.expandvars("$LOCALAPPDATA/Roblox/Versions/*/content/fonts/FredokaOne-Regular.ttf"))[0], int(size * H))
    box = font.getbbox(value)
    pad = int(size * H * 0.4)
    s = (box[2] + pad * 2, box[3] + pad * 2)
    edge, face = Image.new("L", s), Image.new("L", s)
    ImageDraw.Draw(edge).text((pad, pad), value, 255, font, stroke_width=int(size * H * 0.085))
    ImageDraw.Draw(face).text((pad, pad), value, 255, font)
    drop = int(size * H * 0.07)
    t = Image.new("RGBA", s)
    for dy in range(drop, -1, -1):
        t.paste((*INK, 255), (0, dy), edge)
    t.paste(ramp(s, top, bottom), (0, 0), face)
    shine = ImageChops.subtract(face, ImageChops.offset(face, 0, int(size * H * 0.045)))
    t.paste(Image.new("RGBA", s, (255, 255, 255, 255)), (0, 0), shine.point(lambda v: int(v * 0.85)))
    t = t.rotate(tilt, Image.BICUBIC, expand=True)
    im.alpha_composite(t, (int(x * W - t.width / 2), int(y * H - t.height / 2)))


ORDER = ("rush", "statue", "yay", "cracked_rock", "hammer", "yay", "mushroom", "bow", "rush", "yeti", "yay", "starlight")
if what == "thumbnail":
    im = backdrop(0.58)
    boss = finish(cut("boss"), 1.05)
    boss = boss.resize((int(boss.width * 0.62 * H / boss.height), int(0.62 * H)), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.6 * K))
    im.alpha_composite(boss, (int(0.80 * W - boss.width / 2), int(0.05 * H)))
    crowd(im, [(0.67, 0.17, 15, 0.34, 1.02, 0.28), (0.73, 0.21, 12, 0.36, 1.03, 0.18), (0.80, 0.27, 10, 0.37, 1.03, 0.10), (0.89, 0.34, 7, 0.40, 1.02, 0.04), (1.03, 0.45, 4, 0.47, 1.0, 0)], ORDER)
    stand(im, photo("hero"), 0.305, 1.24, 1.21, 6, 14, whole=0.63)
    words(im, "x100", 0.56, 0.18, 0.27, (255, 246, 96), (255, 150, 10), 5)
else:
    im = backdrop(0.60)
    rays(im, W * 0.5, H * 0.42, (255, 255, 255), 90)
    crowd(im, [(0.72, 0.26, 8, -0.04, 1.04, 0.16), (0.82, 0.34, 6, -0.04, 1.04, 0.08), (0.98, 0.46, 4, -0.06, 1.06, 0)], ("yeti", "yay", "starlight", "hammer", "yay", "mushroom", "bow", "statue", "rush", "cracked_rock", "yay"))
    stand(im, photo("hero"), 0.62, 1.42, 1.44, 6, 14, whole=0.63)
im.convert("RGB").save(out)
print(out, im.size)
