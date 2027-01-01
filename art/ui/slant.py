"""Draws art/ui/slant.png, the leaning shape of the bars and the move list (Theme.slant)."""
from PIL import Image, ImageDraw
W, H, LEAN, K = 256, 128, 42, 4
mask = Image.new("L", (W * K, H * K), 0)
ImageDraw.Draw(mask).polygon([(LEAN * K, 0), (W * K - 1, 0), ((W - LEAN) * K, H * K - 1), (0, H * K - 1)], fill=255)
shade = Image.new("L", (1, H))
for y in range(H): shade.putpixel((0, y), round(255 - 80 * y / H))  # darker at the foot
shade = shade.resize((W, H))
Image.merge("RGBA", (shade, shade, shade, mask.resize((W, H), Image.LANCZOS))).save("art/ui/slant.png")
