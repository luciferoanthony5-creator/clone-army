"""Puts the layers of art/store.py on a painted sky and meadow.
  python art/store_paint.py <thumbnail|icon> <folder with the layers> <out.png> [scale]"""
import glob, math, os, random, sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

what, folder, out, *more = sys.argv[1:]
K = float(more[0]) if more else 1.0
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


def place(name, size, middle, foot):
    """size: height of the drawn part; middle and foot: where its middle and lowest edge go (0 to 1)."""
    q = Image.open(os.path.join(folder, f"{what}-{name}.png")).convert("RGBA")
    box = q.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox()
    q = q.crop(box)
    k = size * H / q.height
    q = q.resize((int(q.width * k), int(q.height * k)), Image.LANCZOS)
    full = Image.new("RGBA", (W, H))
    full.paste(q, (int(middle * W - q.width / 2), int(foot * H - q.height)))
    return full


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


if what == "thumbnail":
    im = backdrop(0.58)
    boss = finish(place("boss", 0.62, 0.80, 0.66), 1.05).filter(ImageFilter.GaussianBlur(2.6 * K))
    im.alpha_composite(boss)
    army = finish(place("army", 0.72, 0.60, 1.10), 1.05)
    shadow(im, army, 0.62, 0.46, 0.6)
    ring(im, army, 3 * K, INK)
    im.alpha_composite(army)
    hero = finish(place("hero", 1.16, 0.25, 1.23), 1.06)
    ring(im, hero, 12 * K, (255, 255, 255), 14 * K)
    ring(im, hero, 5 * K, INK)
    im.alpha_composite(hero)
    words(im, "x100", 0.585, 0.17, 0.25, (255, 246, 96), (255, 150, 10), 5)
else:
    im = backdrop(0.60)
    rays(im, W * 0.5, H * 0.42, (255, 255, 255), 90)
    army = finish(place("army", 0.80, 0.5, 1.02), 1.05)
    shadow(im, army, 0.80, 0.24, 0.6)
    ring(im, army, 3 * K, INK)
    im.alpha_composite(army)
    hero = finish(place("hero", 1.06, 0.455, 1.09), 1.08)
    ring(im, hero, 10 * K, (255, 255, 255), 12 * K)
    ring(im, hero, 5 * K, INK)
    im.alpha_composite(hero)
im.convert("RGB").save(out)
print(out, im.size)
