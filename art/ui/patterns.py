"""White patterns the battle buttons and boxes tint and move: sunburst, stripes, dots, crosshatch.
Writes art/ui/patterns.png, four 512 px cells in that order (two a row). python art/ui/patterns.py"""
import numpy as np
from PIL import Image

N, S = 512, 3
y, x = np.mgrid[0:N * S, 0:N * S] / S + .5 / S
cx, cy = x - N / 2, y - N / 2
turn = np.degrees(np.arctan2(cy, cx)) % 30
burst = turn < 14
stripes = (x + y * .45) % 64 < 30
dots = np.hypot((x + 32 * (np.floor(y / 56) % 2)) % 64 - 32, y % 56 - 28) < 11
hatch = ((x + y) % 32 < 5) | ((x - y) % 32 < 5)
sheet = Image.new('LA', (N * 2, N * 2))
for i, on in enumerate((burst, stripes, dots, hatch)):
    alpha = Image.fromarray((on * 255).astype('uint8')).resize((N, N), Image.LANCZOS)
    sheet.paste(Image.merge('LA', (Image.new('L', (N, N), 255), alpha)), (i % 2 * N, i // 2 * N))
sheet.convert('RGBA').save(__file__.replace('patterns.py', 'patterns.png'))
