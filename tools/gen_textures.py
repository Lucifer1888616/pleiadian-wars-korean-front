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

# ------------------------------------------------------------- tileable surfaces
import numpy as np
rng = np.random.default_rng(1957)
N = 256

def value_noise(cells_x, cells_y=None):
    """Periodic value noise in [0, 1]."""
    cells_y = cells_y or cells_x
    g = rng.random((cells_y, cells_x))
    y = np.arange(N) * cells_y / N
    x = np.arange(N) * cells_x / N
    x0, y0 = x.astype(int), y.astype(int)
    fx, fy = x - x0, y - y0
    fx, fy = fx * fx * (3 - 2 * fx), (fy * fy * (3 - 2 * fy))[:, None]
    x1, y1 = (x0 + 1) % cells_x, (y0 + 1) % cells_y
    top = g[y0][:, x0] * (1 - fx) + g[y0][:, x1] * fx
    bot = g[y1][:, x0] * (1 - fx) + g[y1][:, x1] * fx
    return top * (1 - fy) + bot * fy

def fbm(base, octaves=4):
    out, amp, total = 0, 1.0, 0
    for o in range(octaves):
        out = out + value_noise(base * 2 ** o) * amp
        total += amp
        amp *= 0.55
    return out / total

def stretch(a, lo, hi):
    a = (a - a.min()) / max(a.max() - a.min(), 1e-6)
    return lo + a * (hi - lo)

def save(name, rgb):
    if rgb.ndim == 2:
        rgb = np.repeat(rgb[:, :, None], 3, axis=2)
    Image.fromarray(np.clip(rgb * 255, 0, 255).astype(np.uint8)).save(f"assets/textures/{name}.png")

def normal(name, height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.stack([-dx, dy, np.ones_like(dx)], axis=2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    save(name, n * 0.5 + 0.5)

yy, xx = np.mgrid[0:N, 0:N]

h = fbm(16)
save("grain", stretch(h, 0.82, 1.0)); normal("grain_n", h, 3.0)

weave = 0.5 + 0.25 * np.sin(xx * np.pi / 2) + 0.25 * np.sin(yy * np.pi / 2)
folds = fbm(5)
save("cloth", stretch(folds, 0.78, 1.0) * (0.9 + 0.1 * weave)); normal("cloth_n", folds * 6 + weave * 0.6, 1.0)

h = fbm(6, 5)
streak = value_noise(48, 4)
save("grime", stretch(h * 0.75 + streak * 0.25, 0.7, 1.0))

# scales: offset rows of domes
row = yy // 16
sx = (xx + (row % 2) * 10) % 20 - 10
sy = yy % 16 - 8
dome = np.clip(1 - (sx / 11.0) ** 2 - (sy / 9.0) ** 2, 0, 1)
save("scales", stretch(dome, 0.6, 1.0)); normal("scales_n", dome, 4.0)

# stone courses
bh, bw = 32, 64
row = yy // bh
off = (xx + (row % 2) * bw // 2) % bw
mortar = ((yy % bh) < 3) | (off < 3)
tone = rng.random((N // bh, N // bw + 1))[row, ((xx + (row % 2) * bw // 2) // bw) % (N // bw)]
rough = fbm(16)
height = np.where(mortar, 0.0, 1.0 + rough * 0.6)
save("stone", np.where(mortar, 0.55, 0.72 + tone * 0.2 + (rough - 0.5) * 0.3)); normal("stone_n", height, 2.5)

grain = value_noise(96, 3) * 0.6 + value_noise(32, 2) * 0.4
plank = (xx % 64) < 2
save("wood", np.where(plank, 0.45, stretch(grain, 0.65, 1.0))); normal("wood_n", np.where(plank, 0, grain), 4.0)

clump = fbm(20, 3)
save("leaves", stretch(clump, 0.45, 1.0)); normal("leaves_n", clump, 14.0)

# roof tiles: rounded ridges with overlapping courses
ridge = np.abs(np.sin(xx * np.pi / 32))
course = (yy % 42) / 42.0
save("roof", 0.35 + ridge * 0.45 + course * 0.2); normal("roof_n", ridge * 3 + course, 3.0)

# ground layers (grey-ish detail that the terrain shader tints)
tuft = fbm(48, 3); patch = fbm(5, 4)
save("ground_grass", np.stack([stretch(tuft, .7, 1.0) * stretch(patch, .85, 1.05), stretch(tuft, .72, 1.0), stretch(tuft, .66, .95) * stretch(patch, 1.0, .8)], 2))
normal("ground_grass_n", tuft, 4.0)
pebble = np.clip((value_noise(40) - 0.62) * 4, 0, 1)
dirt = fbm(10, 5)
save("ground_dirt", stretch(dirt, 0.82, 0.98) + pebble * 0.08); normal("ground_dirt_n", dirt * 2.5 + pebble, 1.4)
drift = fbm(6, 4); sparkle = (value_noise(128) > 0.82) * 0.06
save("ground_snow", stretch(drift, 0.86, 0.98) + sparkle); normal("ground_snow_n", drift, 14.0)
slab = ((xx % 64) < 2) | ((yy % 64) < 2)
aggregate = fbm(64, 2)
save("ground_paving", np.where(slab, 0.6, stretch(aggregate, 0.8, 1.0) * stretch(fbm(4), 0.9, 1.05))); normal("ground_paving_n", np.where(slab, -0.5, aggregate * 0.3), 2.0)

# clouds for the sky cover, seamless left to right
cloud = fbm(4, 6)
mask = np.clip((cloud - 0.5) * 3.2, 0, 1)
fade = np.clip(np.sin(np.linspace(0, np.pi, N)), 0, 1)[:, None]
sky = np.zeros((N, N, 4))
sky[:, :, :3] = 1.0
sky[:, :, 3] = mask * fade
Image.fromarray((sky * 255).astype(np.uint8), "RGBA").resize((1024, 512)).save("assets/textures/clouds.png")

# grass blades on transparency
blade = Image.new("RGBA", (128, 128), (255, 255, 255, 0))
d = ImageDraw.Draw(blade)
for _ in range(46):
    x = random.uniform(14, 114); top = random.uniform(10, 80); lean = random.uniform(-22, 22); v = random.randint(170, 255)
    d.polygon([(x - 4, 128), (x + 4, 128), (x + lean, top)], fill=(v, v, v, 255))
blade.save("assets/textures/blades.png")
print("textures written")
