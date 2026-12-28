#!/usr/bin/env python3
"""The menu's stencilled title and Korean banner. Run from the project root."""
import os, random
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

random.seed(1957)
os.makedirs("assets/menu", exist_ok=True)
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
HANGUL = "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc"

def condensed(text, size, squeeze, spacing, stencil=True):
    """A tall, narrow line of heavy capitals as a mask, cut like a stencil."""
    face = ImageFont.truetype(BOLD, size)
    widths = [face.getbbox(c)[2] + spacing for c in text]
    im = Image.new("L", (sum(widths) + 40, int(size * 1.25)), 0)
    d = ImageDraw.Draw(im)
    x = 20
    for c, w in zip(text, widths):
        d.text((x, 0), c, font=face, fill=255, stroke_width=2, stroke_fill=255)
        # the bridges a stencil leaves behind
        if stencil and c != " " and c not in "ILT":
            box = face.getbbox(c)
            mid = x + (box[0] + box[2]) // 2
            d.rectangle([mid - 3, 0, mid + 3, int(size * 0.44)], fill=0)
            d.rectangle([mid - 3, int(size * 0.80), mid + 3, im.height], fill=0)
        x += w
    return im.resize((int(im.width * squeeze), im.height), Image.LANCZOS)

def metal(mask, top, bottom):
    w, h = mask.size
    fill = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(fill)
    for y in range(h):
        k = y / h
        band = 1.18 if 0.30 < k < 0.36 else 1.0
        d.line([(0, y), (w, y)], fill=tuple(min(255, int((a + (b - a) * k) * band)) for a, b in zip(top, bottom)))
    # chips and scratches in the paint
    for _ in range(int(w * h / 420)):
        x, y = random.randrange(w), random.randrange(h)
        r = random.choice([1, 1, 2])
        d.ellipse([x, y, x + r, y + r], fill=(70, 30, 18))
    for _ in range(w // 14):
        x, y = random.randrange(w), random.randrange(h)
        d.line([(x, y), (x + random.randint(6, 30), y - random.randint(0, 5))], fill=(255, 240, 200))
    out = Image.new("RGBA", (w + 14, h + 14), (0, 0, 0, 0))
    shadow = mask.filter(ImageFilter.MaxFilter(5))
    out.paste((0, 0, 0, 170), (12, 12), shadow)
    out.paste((26, 10, 6, 255), (4, 4), shadow)
    edge = mask.filter(ImageFilter.MaxFilter(3))
    out.paste((120, 24, 14, 255), (3, 3), edge)
    out.paste(fill, (4, 4), mask)
    return out

small = metal(condensed("THE", 34, 0.9, 12, False), (246, 232, 196), (196, 170, 120))
big = metal(condensed("PLEIADIAN WARS", 92, 0.66, 5), (255, 222, 120), (184, 96, 30))
logo = Image.new("RGBA", (big.width, small.height + big.height - 22), (0, 0, 0, 0))
logo.alpha_composite(small, (6, 0))
logo.alpha_composite(big, (0, small.height - 22))
logo.crop(logo.getbbox()).save("assets/menu/logo.png")
print("logo", logo.getbbox())

# a red field banner reading "War of the Seven Stars"
face = ImageFont.truetype(HANGUL, 34)
text = "일곱 별 전쟁  ·  조선 전선"
w = int(ImageDraw.Draw(Image.new("L", (1, 1))).textlength(text, font=face)) + 60
strip = Image.new("RGBA", (w, 52), (0, 0, 0, 0))
d = ImageDraw.Draw(strip)
d.polygon([(0, 0), (w, 0), (w - 22, 26), (w, 52), (0, 52)], fill=(150, 22, 16, 255))
d.line([(0, 4), (w - 8, 4)], fill=(230, 180, 70, 255), width=2)
d.line([(0, 47), (w - 8, 47)], fill=(230, 180, 70, 255), width=2)
d.text((24, 6), text, font=face, fill=(250, 226, 160, 255))
strip.save("assets/menu/banner_kr.png")
