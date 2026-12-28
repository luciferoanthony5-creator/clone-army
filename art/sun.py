"""Paints the Black Sun's crown: python art/sun.py  ->  art/ui/sun-crown.png and art/ui/sun-rays.png
White on clear, so the game picks the colour. The dark disc is 0.4 of the picture's width."""
import os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SIZE, RIM = 1024, 0.4
y, x = np.mgrid[-1:1:SIZE * 1j, -1:1:SIZE * 1j]
far, turn = np.hypot(x, y), np.arctan2(y, x)
out = np.maximum(far - RIM, 0) / (1 - RIM)  # 0 on the rim, 1 at the edge of the picture


def waves(seed, low, high, count, bend):
    """Smooth noise round the circle that bends as it goes out, about -1 to 1."""
    rng = np.random.default_rng(seed)
    total = np.zeros_like(far)
    for _ in range(count):
        beat = rng.integers(low, high)
        total += np.sin(beat * (turn + bend * out * rng.uniform(0.6, 1.4)) + rng.uniform(0, 6.3))
    return total / np.sqrt(count / 2) / 1.6


def save(name, light):
    edge = np.clip((1 - far) / 0.25, 0, 1) ** 1.5  # nothing is cut off by the picture's edge
    alpha = np.clip(light * edge, 0, 1)
    alpha[far < RIM * 0.9] = 0
    rgba = np.full((SIZE, SIZE, 4), 255, np.uint8)
    rgba[..., 3] = (alpha * 255).astype(np.uint8)
    path = os.path.join(HERE, "ui", name)
    Image.fromarray(rgba).save(path, optimize=True)
    print(path)


threads = 0.5 + 0.5 * waves(3, 30, 110, 14, 0.5)
tongues = np.clip(0.55 + 0.45 * waves(8, 3, 14, 7, 0.7), 0.08, 1)
glow = np.exp(-out * 26) * 1.2 + np.exp(-out * (3.4 / tongues)) * (0.25 + 0.75 * threads) * 0.85
save("sun-crown.png", glow)

wide = np.clip(waves(21, 4, 17, 9, 0.25), 0, 1) ** 1.6
fine = np.clip(0.5 + 0.5 * waves(5, 40, 90, 10, 0.25), 0, 1)
save("sun-rays.png", wide * (0.35 + 0.65 * fine) * np.exp(-out * 2.1) * 1.1)
