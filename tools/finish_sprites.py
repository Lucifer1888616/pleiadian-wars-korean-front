#!/usr/bin/env python3
"""Turns raw renders into pixel art: hard edges, a limited palette and a dark
outline. Usage: finish_sprites.py <raw folder>  (writes assets/sprites)."""
import pathlib, sys
from PIL import Image, ImageChops, ImageEnhance, ImageFilter

raw = pathlib.Path(sys.argv[1])
out = pathlib.Path("assets/sprites")
out.mkdir(parents=True, exist_ok=True)
for path in sorted(raw.glob("*.png")):
    im = Image.open(path).convert("RGBA")
    alpha = im.getchannel("A").point(lambda a: 255 if a > 110 else 0)
    rgb = ImageEnhance.Contrast(im.convert("RGB")).enhance(1.18)
    rgb = ImageEnhance.Color(rgb).enhance(1.12)
    # a wide but still banded palette: enough shades for a face or a fold
    rgb = rgb.point(lambda v: min(255, int(round(v / 17.0)) * 17))
    edge = ImageChops.subtract(alpha.filter(ImageFilter.MaxFilter(3)), alpha)
    body = Image.new("RGBA", im.size, (0, 0, 0, 0))
    # the outline takes a dark shade of what it borders, not flat black
    solid = Image.composite(rgb, Image.new("RGB", im.size, (0, 0, 0)), alpha)
    rim = ImageEnhance.Brightness(solid.filter(ImageFilter.MaxFilter(3))).enhance(0.3)
    body.paste(rim, mask=edge)
    body.paste(rgb, mask=alpha)
    # soldier sheets: nothing belongs at the very top of a cell, only the tip of
    # whatever dipped below the ground in the cell above
    if body.width == 768:
        for top in range(0, body.height, 112):
            body.paste((0, 0, 0, 0), (0, top, body.width, top + 5))
    body.save(out / path.name, optimize=True)
print(len(list(out.glob("*.png"))), "sprites")
