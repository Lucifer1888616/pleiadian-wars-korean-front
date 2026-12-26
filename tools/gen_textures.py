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

# ------------------------------------------------------ PS2-style painted maps
# Character atlas: mid grey (128) leaves the vertex colour unchanged, darker
# paint shades it and lighter paint highlights it (a 2x modulate, as on PS2).
from PIL import ImageFilter
ATLAS = Image.new("RGB", (512, 512), (128, 128, 128))

def region(x, y, size, base=128, grain=7):
    a = np.full((size, size), base, float) + (rng.random((size, size)) - 0.5) * grain * 2
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "L")

def shade(img, top=1.14, bottom=0.82, sides=0.12):
    """Baked light: brighter above, darker below and under the arms."""
    a = np.asarray(img, float)
    h, w = a.shape
    a *= np.linspace(top, bottom, h)[:, None]
    u = np.arange(w) / w
    a *= 1.0 - sides * (np.cos(u * 4 * np.pi) * 0.5 + 0.5)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "L")

def folds(d, size, count, vertical=False):
    for _ in range(count):
        x, y = random.randrange(size), random.randrange(size)
        length = random.randint(size // 8, size // 3)
        for off, tone in ((0, 88), (3, 172)):
            if vertical:
                d.line([(x + off, y), (x + off + random.randint(-6, 6), y + length)], fill=tone, width=3)
            else:
                d.line([(x, y + off), (x + length, y + off + random.randint(-6, 6))], fill=tone, width=3)

def soften(img, r=1.0):
    return img.filter(ImageFilter.GaussianBlur(r))

def put(img, x, y):
    ATLAS.paste(img.convert("RGB"), (x, y))

# torso: u = 0.75 is the chest, u = 0.25 the back
t = region(0, 0, 128); d = ImageDraw.Draw(t)
folds(d, 128, 16)
t = soften(t, 1.6); d = ImageDraw.Draw(t)
for x in (0, 32, 64, 127):
    d.line([(x, 0), (x, 128)], fill=80, width=2)
d.line([(96, 0), (96, 128)], fill=76, width=2); d.line([(99, 0), (99, 128)], fill=168, width=2)
for y in range(16, 110, 18):
    d.ellipse([93, y, 99, y + 6], fill=164, outline=70)
for x in (70, 106):
    d.rectangle([x, 34, x + 18, 60], outline=72, width=2)
    d.polygon([(x - 1, 34), (x + 19, 34), (x + 9, 44)], fill=104, outline=64)
    d.ellipse([x + 7, 38, x + 11, 42], fill=196)
d.line([(86, 0), (96, 11), (106, 0)], fill=92, width=2)
d.rectangle([0, 112, 128, 120], fill=92)
put(shade(t), 256, 0)

# trousers
t = region(0, 0, 128); d = ImageDraw.Draw(t)
folds(d, 128, 14); folds(d, 128, 8, True)
t = soften(t, 1.4); d = ImageDraw.Draw(t)
for x in (0, 64, 127):
    d.line([(x, 0), (x, 128)], fill=82, width=2)
for y in (58, 66, 74):
    d.arc([84, y - 5, 108, y + 5], 20, 160, fill=104, width=2)
d.rectangle([4, 26, 24, 54], outline=70, width=2); d.line([(4, 34), (24, 34)], fill=66, width=2)
d.rectangle([0, 110, 128, 128], fill=100)
put(shade(t, 1.1, 0.8, 0.1), 384, 0)

# sleeve with elbow creases and a cuff
t = region(0, 0, 128); d = ImageDraw.Draw(t)
folds(d, 128, 9)
for y in (56, 63, 70, 77):
    d.line([(random.randint(0, 30), y), (random.randint(80, 128), y + random.randint(-7, 7))], fill=82, width=3)
    d.line([(random.randint(0, 30), y + 3), (random.randint(80, 128), y + 3)], fill=170, width=2)
t = soften(t, 1.3); d = ImageDraw.Draw(t)
d.line([(32, 0), (32, 128)], fill=78, width=2)
d.rectangle([0, 106, 128, 128], fill=108); d.line([(0, 106), (128, 106)], fill=58, width=3)
d.ellipse([60, 114, 68, 122], fill=190, outline=60)
put(shade(t, 1.1, 0.86), 256, 128)

# boot leather: laces, stitching, scuffs
t = region(0, 0, 128, 124, 12); d = ImageDraw.Draw(t)
for y in range(12, 96, 11):
    d.line([(84, y), (108, y + 8)], fill=196, width=3); d.line([(108, y), (84, y + 8)], fill=60, width=3)
for y in (6, 98, 116):
    for x in range(0, 128, 8):
        d.line([(x, y), (x + 4, y)], fill=185, width=2)
for _ in range(60):
    x, y = random.randrange(128), random.randrange(80, 128)
    d.line([(x, y), (x + random.randint(2, 8), y + random.randint(-2, 2))], fill=178)
put(shade(soften(t, 0.6), 1.2, 0.8), 384, 128)

# metal: scratches, rivets, a painted highlight
t = region(0, 0, 128, 128, 9); d = ImageDraw.Draw(t)
for _ in range(70):
    x, y = random.randrange(128), random.randrange(128)
    d.line([(x, y), (x + random.randint(-14, 14), y + random.randint(-3, 3))], fill=random.choice((88, 190)))
for x in range(10, 128, 27):
    for y in (8, 118):
        d.ellipse([x, y, x + 6, y + 6], fill=200, outline=70)
a = np.asarray(t, float) * (0.82 + 0.45 * np.exp(-((np.arange(128) - 40) / 26.0) ** 2))[:, None]
put(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "L"), 0, 256)

t = region(0, 0, 128, 128, 16); d = ImageDraw.Draw(t); folds(d, 128, 14)
put(shade(soften(t, 1.2)), 128, 256)

t = region(0, 0, 128, 118, 10); d = ImageDraw.Draw(t)
for row in range(0, 136, 12):
    for x in range((row // 12 % 2) * 7 - 7, 135, 14):
        d.ellipse([x, row, x + 14, row + 14], fill=random.randint(124, 160), outline=66)
        d.arc([x + 3, row + 2, x + 11, row + 9], 200, 340, fill=196)
put(shade(soften(t, 0.6), 1.15, 0.85), 256, 256)

t = region(0, 0, 128, 128, 8); d = ImageDraw.Draw(t)
for _ in range(240):
    x = random.randrange(128); y = random.randrange(128)
    d.line([(x, y), (x + random.randint(-5, 5), y + random.randint(12, 34))], fill=random.choice((84, 100, 165, 196)))
put(shade(soften(t, 0.5), 1.18, 0.8), 384, 256)

# pouch with flap and stud
t = region(0, 0, 128, 128, 10); d = ImageDraw.Draw(t)
d.rectangle([4, 4, 123, 123], outline=70, width=5)
d.polygon([(4, 4), (123, 4), (123, 48), (64, 62), (4, 48)], fill=146, outline=60)
d.line([(8, 52), (64, 67), (120, 52)], fill=80, width=4)
d.ellipse([54, 40, 74, 60], fill=205, outline=58, width=3)
put(shade(soften(t, 0.8), 1.15, 0.8, 0.0), 0, 384)

# armour plate: panel lines, edge highlights, wear
t = region(0, 0, 128, 128, 7); d = ImageDraw.Draw(t)
for y in (30, 76, 108):
    d.line([(0, y), (128, y)], fill=68, width=3); d.line([(0, y + 3), (128, y + 3)], fill=188, width=2)
for x in (8, 72, 96, 120):
    d.line([(x, 30), (x, 76)], fill=76, width=2)
for _ in range(50):
    x, y = random.randrange(128), random.randrange(128)
    d.point((x, y), fill=210); d.point((x + 1, y), fill=190)
put(shade(soften(t, 0.5), 1.25, 0.8, 0.14), 128, 384)

t = region(0, 0, 128, 128, 3)
put(t, 256, 384)
t = region(0, 0, 128, 128, 6); d = ImageDraw.Draw(t)
for _ in range(90):
    x = random.randrange(128); y = random.randrange(128)
    d.line([(x, y), (x + random.randint(-2, 2), y + random.randint(20, 60))], fill=random.choice((90, 104, 158, 172)), width=2)
put(soften(t, 0.7), 384, 384)

# faces: front of the head is at u = 0.75; v runs from the crown (0) to the chin (1)
def face(brow=5, lash=3, lips=1.0, stubble=14, age=0, moustache=False, scar=False, jaw=22, eye_h=11):
    t = region(0, 0, 256, 128, 5); d = ImageDraw.Draw(t)
    cx = 192
    for ex in (cx - 17, cx + 17):
        d.ellipse([ex - 15, 104, ex + 15, 140], fill=108)                 # socket
    t = soften(t, 5); d = ImageDraw.Draw(t)
    for ex in (cx - 17, cx + 17):
        top = 122 - eye_h // 2
        d.line([(ex - 13, 108), (ex, 102 + (brow < 4) * -2), (ex + 12, 107)], fill=44, width=brow)
        d.ellipse([ex - 9, top, ex + 9, top + eye_h], fill=188)
        d.line([(ex - 10, top + 2), (ex, top - 2), (ex + 10, top + 2)], fill=40, width=lash)
        d.ellipse([ex - 4, top, ex + 4, top + eye_h - 1], fill=34)
        d.point((ex - 1, top + 3), fill=235)
        d.arc([ex - 11, top - 5, ex + 11, top + eye_h + 6], 30, 150, fill=100, width=2)
    d.line([(cx - 3, 112), (cx - 4, 148)], fill=104, width=3)
    d.line([(cx + 3, 112), (cx + 3, 146)], fill=162, width=3)
    d.arc([cx - 11, 140, cx + 11, 158], 20, 160, fill=86, width=3)
    if age:
        for y in (84, 92):
            d.arc([cx - 34, y, cx + 34, y + 14], 200, 340, fill=96, width=2)
        for side in (-1, 1):
            d.line([(cx + side * 12, 152), (cx + side * 24, 180)], fill=88, width=3)     # smile lines
            for k in (-4, 2, 8):
                d.line([(cx + side * 30, 122 + k // 2), (cx + side * 40, 121 + k)], fill=92, width=1)
    t = soften(t, 0.9); d = ImageDraw.Draw(t)
    for ex in (cx - 6, cx + 6):
        d.ellipse([ex - 2, 154, ex + 2, 157], fill=54)
    for y, w, tone in ((180, 16, 62), (176, 13, 104), (185, 12, 118), (192, 10, 160), (201, 14, 100)):
        d.line([(cx - w, y), (cx + w, y)], fill=tone, width=3)
    if moustache:
        for k in range(90):
            x = cx + random.randint(-20, 20); y = 169 + abs(x - cx) // 4 + random.randint(-2, 3)
            d.line([(x, y), (x + (x - cx) // 8, y + 5)], fill=52, width=2)
    if scar:
        d.line([(cx + 8, 96), (cx + 20, 130), (cx + 30, 166)], fill=196, width=3)
        d.line([(cx + 11, 96), (cx + 23, 130), (cx + 33, 166)], fill=78, width=2)
    a = np.asarray(soften(t, 0.7), float)
    yy2, xx2 = np.mgrid[0:256, 0:256]
    for ex in (cx - 30, cx + 30):
        a -= jaw * np.exp(-(((xx2 - ex) / 13.0) ** 2 + ((yy2 - 170) / 30.0) ** 2))
    a[190:, :] -= np.linspace(0, 14, 66)[:, None]
    beard = np.exp(-(((xx2 - cx) / 34.0) ** 2 + ((yy2 - 190) / 24.0) ** 2))
    a -= beard * stubble * (0.5 + rng.random((256, 256)))
    a += (rng.random((256, 256)) - 0.5) * 6
    a = np.stack([a, a, a], 2)
    mouth = np.exp(-(((xx2 - cx) / 15.0) ** 2 + ((yy2 - 181) / 6.0) ** 2))[:, :, None]
    blush = np.exp(-(((xx2 - cx) / 45.0) ** 2 + ((yy2 - 148) / 28.0) ** 2))[:, :, None]
    a += mouth * np.array([10, -16, -16]) * lips + blush * np.array([5, -4, -5])
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB")

tall = Image.new("RGB", (512, 1024), (128, 128, 128))
tall.paste(ATLAS, (0, 0))
ATLAS = tall
ATLAS.paste(face(), (0, 0))
ATLAS.paste(face(brow=6, stubble=34, age=1, moustache=True, jaw=28, eye_h=9), (0, 512))     # veteran sergeant
ATLAS.paste(face(brow=3, lash=5, lips=2.2, stubble=0, jaw=10, eye_h=12), (256, 512))         # woman
ATLAS.paste(face(brow=6, stubble=40, scar=True, jaw=32, eye_h=9), (0, 768))                  # scarred trooper
# field wear: broad mottling, sweat and mud on clothing and kit
def mottle(cells):
    a = (rng.random((cells, cells)) * 255).astype(np.uint8)
    return np.asarray(Image.fromarray(a).resize((128, 128), Image.BICUBIC), float) / 255.0 - 0.5

def weather(x, y, amount, mud=0.0, speck=10.0):
    a = np.asarray(ATLAS.crop((x, y, x + 128, y + 128)), float)
    a *= (1.0 + mottle(6) * amount + mottle(22) * amount * 0.7)[:, :, None]
    a += (rng.random((128, 128)) - 0.5)[:, :, None] * speck * 2
    if mud:
        low = np.clip((np.linspace(0, 1, 128) - 0.55) / 0.45, 0, 1)[:, None] * np.clip(mottle(10) * 2 + 0.7, 0, 1) * mud
        a = a * (1 - low[:, :, None]) + np.array([142, 112, 84]) * low[:, :, None]
    ATLAS.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)), (x, y))

weather(256, 0, 0.22)                 # jacket
weather(384, 0, 0.22, mud=0.45)        # trousers
weather(256, 128, 0.22, mud=0.18)     # sleeves
weather(384, 128, 0.3, mud=0.55)      # boots
weather(128, 256, 0.24, speck=14)      # canvas
weather(0, 384, 0.2)                  # pouches
weather(128, 384, 0.25)               # armour
weather(0, 256, 0.25, speck=6)        # gunmetal
ATLAS.save("assets/textures/atlas.png")

# vehicle paintwork: plates, rivets, rust runs
h = 0.86 + (fbm(10, 5) - 0.5) * 0.34
panel = ((xx % 128) < 3) | ((yy % 96) < 3)
lit = ((xx % 128) == 3) | ((yy % 96) == 3) | ((xx % 128) == 4) | ((yy % 96) == 4)
hull = np.stack([h, h, h], 2)
hull[panel] *= 0.45
hull[lit] *= 1.22
for px in range(10, N, 24):
    for py in (10, 86, 106, 182, 202):
        r = (xx - px) ** 2 + (yy - py) ** 2
        hull[r < 10] *= 1.25
        hull[(r >= 10) & (r < 18) & (yy > py)] *= 0.6
rust = np.clip((value_noise(24, 3) - 0.62) * 3, 0, 1) * np.clip(fbm(6) * 1.6 - 0.4, 0, 1)
hull = hull * (1 - rust[:, :, None]) + np.array([0.56, 0.38, 0.22]) * rust[:, :, None]
save("hull", hull)

# effect sprites
def radial(size=64):
    y, x = np.mgrid[0:size, 0:size]
    return np.sqrt((x - size / 2 + .5) ** 2 + (y - size / 2 + .5) ** 2) / (size / 2)

def sprite(name, rgb, alpha):
    a = np.dstack([np.clip(rgb, 0, 1), np.clip(alpha, 0, 1)])
    Image.fromarray((a * 255).astype(np.uint8), "RGBA").save(f"assets/textures/{name}.png")

N = 64
r = radial(); y, x = np.mgrid[0:64, 0:64]; ang = np.arctan2(y - 31.5, x - 31.5)
one = np.ones((64, 64, 3))
spikes = np.clip(1 - r / (0.42 + 0.55 * np.abs(np.cos(ang * 2.5)) ** 8), 0, 1)
sprite("fx_flash", one, spikes * 1.6 + np.clip(1 - r * 2.2, 0, 1))
sprite("fx_glow", one, np.clip(1 - r, 0, 1) ** 2)
puff = fbm(5, 4)
sprite("fx_smoke", one * (0.55 + puff[:, :, None] * 0.6), np.clip((1 - r) * 1.7, 0, 1) * np.clip(puff * 2.2 - 0.45, 0, 1))
heat = np.clip((1 - r) * 1.5 + (puff - 0.5), 0, 1)
sprite("fx_fire", np.dstack([np.clip(heat * 2.2, 0, 1), np.clip(heat * 1.6 - 0.25, 0, 1), np.clip(heat * 2.0 - 1.25, 0, 1)]), np.clip(heat * 1.9 - 0.15, 0, 1))
sprite("fx_blob", one * 0, np.clip((1 - r) * 1.6, 0, 1) * 0.55)
print("painted maps written")

# ------------------------------------------------------- foliage and flag cards
def card(size=128):
    return Image.new("RGBA", (size, size), (255, 255, 255, 0))

# a pine bough: a twig with many needle sprays, stem at the left edge
im = card(); d = ImageDraw.Draw(im)
d.line([(0, 64), (112, 66)], fill=(120, 92, 70, 255), width=4)
for k in range(230):
    x = random.uniform(2, 116)
    spread = 46 * (1 - x / 140.0)
    side = random.choice((-1, 1))
    end = (x + random.uniform(8, 22), 65 + side * random.uniform(4, spread))
    v = random.randint(150, 255)
    d.line([(x, 65), end], fill=(v, v, v, 255), width=3)
im.save("assets/textures/needles.png")

# a clump of broad leaves
im = card(); d = ImageDraw.Draw(im)
for k in range(150):
    a = random.uniform(0, 6.283); r = 56 * math.sqrt(random.random())
    x, y = 64 + r * math.cos(a), 64 + r * math.sin(a)
    t = random.uniform(0, 6.283); v = int(random.uniform(150, 255) * (1.0 - 0.25 * (y / 128.0)))
    tip = (x + 11 * math.cos(t), y + 11 * math.sin(t)); tail = (x - 11 * math.cos(t), y - 11 * math.sin(t))
    l = (x + 5 * math.cos(t + 1.57), y + 5 * math.sin(t + 1.57)); rr = (x - 5 * math.cos(t + 1.57), y - 5 * math.sin(t + 1.57))
    d.polygon([tip, l, tail, rr], fill=(v, v, v, 255))
    d.line([tail, tip], fill=(int(v * 0.75),) * 3 + (255,), width=1)
im.save("assets/textures/leafcard.png")
print("cards written")

# ------------------------------------------------------------------ fine detail
# Every surface texture is doubled and given grain, so models hold up close to.
def fine(name, grain, scratches=0, sharpen=1.6):
    path = f"assets/textures/{name}.png"
    im = Image.open(path).convert("RGB")
    im = im.resize((im.width * 2, im.height * 2), Image.BICUBIC).filter(ImageFilter.UnsharpMask(radius=2, percent=int(sharpen * 50)))
    a = np.asarray(im, float)
    h, w = a.shape[:2]
    a += (rng.random((h, w)) - 0.5)[:, :, None] * grain
    img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    for _ in range(scratches):
        x, y = random.randrange(w), random.randrange(h)
        tone = img.getpixel((x, y))
        k = random.choice((0.72, 1.22))
        d.line([(x, y), (x + random.randint(-18, 18), y + random.randint(-6, 6))], fill=tuple(min(255, int(c * k)) for c in tone))
    img.save(path)

# the character atlas: weave on cloth, pores on faces, nicks on metal and leather
atlas = Image.open("assets/textures/atlas.png").convert("RGB").resize((1024, 2048), Image.BICUBIC).filter(ImageFilter.UnsharpMask(radius=2, percent=90))
a = np.asarray(atlas, float)
gy, gx = np.mgrid[0:2048, 0:1024]
weave = (((gx // 2) + (gy // 2)) % 2) * 2.0 - 1.0
noise_ = (rng.random((2048, 1024)) - 0.5)

def over(cell_x, cell_y, size, weave_amp, noise_amp):
    x0, y0, s = cell_x * 2, cell_y * 2, size * 2
    a[y0:y0 + s, x0:x0 + s] += (weave[y0:y0 + s, x0:x0 + s] * weave_amp + noise_[y0:y0 + s, x0:x0 + s] * noise_amp)[:, :, None]

for cell in ((256, 0), (384, 0), (256, 128), (128, 256), (0, 384), (128, 384)):
    over(cell[0], cell[1], 128, 5.0, 9.0)
for cell in ((384, 128), (0, 256), (384, 384), (384, 256)):
    over(cell[0], cell[1], 128, 0.0, 14.0)
for cell in ((0, 0), (0, 512), (256, 512), (0, 768)):
    over(cell[0], cell[1], 256, 0.0, 8.0)
Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save("assets/textures/atlas.png")
for name, grain, marks in (("stone", 22, 120), ("wood", 14, 220), ("roof", 14, 90), ("grime", 16, 160), ("hull", 12, 260), ("cloth", 12, 0),
                           ("grain", 10, 0), ("leaves", 10, 0), ("scales", 8, 0), ("ground_grass", 14, 0), ("ground_dirt", 16, 140),
                           ("ground_paving", 14, 100), ("ground_snow", 6, 0)):
    fine(name, grain, marks)
for name in ("stone_n", "wood_n", "roof_n", "scales_n", "cloth_n", "grain_n"):
    fine(name, 4)
print("fine detail added")
