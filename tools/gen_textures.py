#!/usr/bin/env python3
"""Generates the original in-world poster and surface textures. Run from the project root."""
import math, random
from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc"  # Hangul-capable; used only to rasterise
random.seed(1957)

def star(d, cx, cy, r, fill, points=5):
    pts = []
    for i in range(points * 2):
        a = -math.pi / 2 + i * math.pi / points
        rr = r if i % 2 == 0 else r * 0.42
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    d.polygon(pts, fill=fill)

def saucer(d, cx, cy, w, body="#c9c4b0", glow="#ffe9a0"):
    d.polygon([(cx - w * .25, cy + 6), (cx + w * .25, cy + 6), (cx + w * .5, cy + w), (cx - w * .5, cy + w)], fill=glow)
    d.ellipse([cx - w * .22, cy - w * .22, cx + w * .22, cy + w * .08], fill="#7fd0d8")
    d.ellipse([cx - w * .5, cy - w * .08, cx + w * .5, cy + w * .14], fill=body, outline="#222222", width=3)

def soldier(d, x, y, s, col):
    d.polygon([(x - 46*s, y + 150*s), (x - 30*s, y + 30*s), (x + 30*s, y + 30*s), (x + 52*s, y + 150*s)], fill=col)
    d.ellipse([x - 19*s, y - 10*s, x + 19*s, y + 32*s], fill="#e3b285")
    d.pieslice([x - 26*s, y - 22*s, x + 26*s, y + 28*s], 180, 360, fill=col)
    star(d, x, y - 6*s, 8*s, "#e8b830")
    d.line([(x + 18*s, y + 70*s), (x + 76*s, y - 46*s)], fill=col, width=int(20*s))
    d.line([(x + 46*s, y + 30*s), (x + 96*s, y - 92*s)], fill="#201410", width=int(9*s))

def poster(i, ko, en, bg, ray, motif):
    W, H = 384, 512
    im = Image.new("RGB", (W, H), bg)
    d = ImageDraw.Draw(im)
    for k in range(18):
        a0 = k * 20
        d.pieslice([-300, -180, W + 300, H + 300], a0, a0 + 10, fill=ray)
    if motif == "atom":
        for ang in (0, 60, 120):
            layer = Image.new("RGBA", (W, H))
            ImageDraw.Draw(layer).ellipse([52, 140, 332, 232], outline="#fff0c0", width=6)
            im.paste(layer.rotate(ang, center=(192, 186)), (0, 0), layer.rotate(ang, center=(192, 186)))
        d = ImageDraw.Draw(im)
        star(d, 192, 186, 34, "#c01818")
        soldier(d, 120, 260, 1.1, "#4b512e")
    elif motif == "seven":
        for k in range(7):
            a = math.pi + (k + .5) * math.pi / 7
            star(d, 192 + 140*math.cos(a), 220 + 130*math.sin(a), 20, "#fff4c8", 7)
        soldier(d, 130, 220, 1.3, "#7c1d1d")
        soldier(d, 260, 250, 1.1, "#dfe6f2")
    elif motif == "saucer":
        saucer(d, 192, 120, 250)
        saucer(d, 300, 250, 90)
        soldier(d, 110, 260, 1.15, "#4b512e")
    elif motif == "emerald":
        d.ellipse([92, 60, 292, 260], fill="#f2c94c")
        for k in range(7):
            a = math.pi * (0.05 + 0.9 * k / 6) + math.pi
            d.line([(192, 230), (192 + 150*math.cos(a), 230 + 150*math.sin(a))], fill="#0f7a50", width=14)
        d.ellipse([150, 122, 234, 214], fill="#0c0c0c")
        d.polygon([(150, 168), (140, 300), (170, 300), (180, 190)], fill="#0c0c0c")
        d.polygon([(234, 168), (244, 300), (214, 300), (204, 190)], fill="#0c0c0c")
        d.ellipse([163, 136, 221, 204], fill="#1b8a60")
        for ex in (178, 206):
            d.line([(ex - 11, 165), (ex + 11, 165)], fill="#0c0c0c", width=3)
            d.ellipse([ex - 4, 161, ex + 4, 169], fill="#ffd040")
        d.arc([156, 190, 228, 232], 20, 160, fill="#e8b830", width=9)
        d.polygon([(166, 140), (192, 70), (218, 140)], fill="#e8b830")
        d.polygon([(130, 380), (160, 200), (224, 200), (254, 380)], fill="#f4efe0")
    elif motif == "horse":
        d.polygon([(70,300),(120,200),(210,190),(260,120),(300,135),(280,160),(300,185),(262,190),(240,250),(285,330),(255,335),(215,265),(150,262),(120,345),(96,340),(118,262)], fill="#f4e2b0")
        d.polygon([(130,205),(230,90),(200,200)], fill="#c01818")
    elif motif == "river":
        for k in range(9):
            pts = [(x, 230 + k*18 + 14*math.sin(x/34 + k)) for x in range(0, W + 8, 8)]
            d.line(pts, fill="#2fb7a0" if k % 2 else "#e8d890", width=9)
        d.ellipse([132, 70, 252, 190], fill="#ffd860")
    else:
        d.polygon([(0, 370), (110, 190), (180, 290), (260, 150), (384, 370)], fill="#3a4a5a")
        d.polygon([(232, 196), (260, 150), (292, 200)], fill="#f0f4f8")
        saucer(d, 130, 90, 120)
    d.rectangle([0, 392, W, H], fill="#f0dfae")
    d.rectangle([0, 392, W, 400], fill="#8c1414")
    for text, y, size in ((ko, 430, 40), (en.upper(), 478, 25)):
        f = ImageFont.truetype(FONT, size)
        while f.getlength(text) > W - 24:
            size -= 1
            f = ImageFont.truetype(FONT, size)
        d.text((W / 2, y), text, font=f, fill="#6a0e0e", anchor="mm")
    d.rectangle([0, 0, W - 1, H - 1], outline="#2a1a10", width=8)
    im.save(f"assets/textures/poster_{i}.png")

posters = [
    ("원자의 새벽", "The Atomic Dawn", "#b81c1c", "#d8481c", "atom"),
    ("일곱 별 아래", "Beneath the Seven Stars", "#1c2c66", "#28408c", "seven"),
    ("인민과 천상련방", "The People and the Celestial Commonwealth", "#c0301c", "#e8a02c", "saucer"),
    ("에메랄드 지평선의 수호자", "Guardians of the Emerald Horizon", "#0b4a38", "#136a4e", "emerald"),
    ("천리마 시대", "The Age of the Chollima", "#a01818", "#c83418", "horse"),
    ("성스러운 흐름", "The Sacred Current", "#14505a", "#1b6c74", "river"),
    ("장막 너머의 반도", "The Peninsula Beyond the Veil", "#d8782c", "#e89c40", "mountain"),
]
for i, p in enumerate(posters):
    poster(i, *p)

def noise(name, base, amp, size=128):
    im = Image.new("RGB", (size, size))
    px = im.load()
    for y in range(size):
        for x in range(size):
            v = random.randint(-amp, amp)
            px[x, y] = tuple(max(0, min(255, c + v)) for c in base)
    im.save(f"assets/textures/{name}.png")

noise("ground", (225, 225, 225), 30)
tile = Image.new("RGB", (128, 128), (70, 76, 84))
d = ImageDraw.Draw(tile)
for x in range(0, 128, 16):
    d.line([(x, 0), (x, 128)], fill=(34, 38, 44), width=5)
    d.line([(x + 8, 0), (x + 8, 128)], fill=(110, 116, 124), width=3)
tile.save("assets/textures/roof.png")
print("textures written")
