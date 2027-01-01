"""Lays the photos of scripts/palette.sh side by side, one column a recipe, and measures them.
  python scripts/palette_sheet.py <folder of the photos> <out.png> <recipe>[=<title>] ..."""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
folder, out, *names = sys.argv[1:]
places = ['arena', 'town', 'woods', 'canyon', 'snow', 'crater']
font = ImageFont.truetype('georgiab.ttf', 30)
w = 2560 // len(names)
sheet = None
for i, each in enumerate(names):
    name, _, title = each.partition('=')
    seen = []
    for j, place in enumerate(places):
        im = Image.open(f'{folder}/look-{name}-{place}.png').convert('RGB')
        im = im.resize((w, w * im.height // im.width))
        sheet = sheet or Image.new('RGB', (w * len(names), 56 + im.height * len(places)), (26, 13, 19))
        sheet.paste(im, (i * w, 56 + j * im.height))
        seen.append(np.asarray(im.convert('HSV')).reshape(-1, 3).mean(0) / 2.55)
    ImageDraw.Draw(sheet).text((i * w + 14, 10), title or name, font=font, fill=(255, 216, 115))
    mean = np.mean(seen, 0)
    print(f'{name}: brightness {mean[2]:.0f} %, saturation {mean[1]:.0f} %')
sheet.save(out)
