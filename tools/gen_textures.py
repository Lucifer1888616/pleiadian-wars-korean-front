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
# Everything is painted with soft light and shadow, so that folds, pockets and
# features read on very simple geometry. Coordinates are on a 512 x 1024 sheet
# and painted at twice that.
from PIL import ImageFilter

def noise_field(n, cells):
    a = (rng.random((cells, cells)) * 255).astype(np.uint8)
    return np.asarray(Image.fromarray(a).resize((n, n), Image.BICUBIC), float) / 255.0 - 0.5

class Cell:
    """A square of the atlas: `v` is brightness around 128, `tint` adds colour."""
    def __init__(self, size):
        self.n = size * 2
        self.s = self.n / 256.0        # painting units: a cell is 256 across
        self.v = np.full((self.n, self.n), 128.0)
        self.tint = np.zeros((self.n, self.n, 3))
        self.y, self.x = np.mgrid[0:self.n, 0:self.n] / self.s

    def blob(self, cx, cy, rx, ry, amount, hard=1.0, angle=0.0):
        """A soft patch of light (amount > 0) or shade."""
        c, s = np.cos(angle), np.sin(angle)
        dx, dy = self.x - cx, self.y - cy
        u, w = dx * c + dy * s, -dx * s + dy * c
        self.v += amount * np.exp(-((u / rx) ** 2 + (w / ry) ** 2) ** hard)

    def colour(self, cx, cy, rx, ry, rgb, hard=1.0):
        k = np.exp(-(((self.x - cx) / rx) ** 2 + ((self.y - cy) / ry) ** 2) ** hard)
        self.tint += k[:, :, None] * np.array(rgb, float)

    def stroke(self, pts, width, amount, blur=1.0, taper=False):
        m = Image.new("L", (self.n, self.n), 0)
        d = ImageDraw.Draw(m)
        q = [(x * self.s, y * self.s) for x, y in pts]
        for k in range(len(q) - 1):
            w = width
            if taper:
                w = width * (1.0 - abs((k + 0.5) / (len(q) - 1) - 0.5) * 1.5)
            d.line([q[k], q[k + 1]], fill=255, width=max(int(w * self.s), 1))
        m = m.filter(ImageFilter.GaussianBlur(blur * self.s))
        self.v += np.asarray(m, float) / 255.0 * amount

    def fold(self, x0, y0, x1, y1, width=7.0, depth=34.0, bend=8.0):
        """One crease: a shadow with a lit ridge above it."""
        width, depth = width * 1.2, depth * 1.75
        nx, ny = y0 - y1, x1 - x0
        length = max((nx * nx + ny * ny) ** 0.5, 1.0)
        nx, ny = nx / length, ny / length
        if ny < 0:
            nx, ny = -nx, -ny
        mid = ((x0 + x1) / 2 + nx * bend, (y0 + y1) / 2 + ny * bend)
        pts = [(x0, y0), ((x0 + mid[0]) / 2 + nx * bend * 0.3, (y0 + mid[1]) / 2 + ny * bend * 0.3), mid,
               ((x1 + mid[0]) / 2 + nx * bend * 0.3, (y1 + mid[1]) / 2 + ny * bend * 0.3), (x1, y1)]
        self.stroke(pts, width, -depth, width * 0.35, True)
        self.stroke([(x - nx * width, y - ny * width) for x, y in pts], width, depth * 0.75, width * 0.4, True)

    def seam(self, pts, stitch=True):
        self.stroke(pts, 2.2, -52, 0.5)
        self.stroke([(x + 2.6, y + 2.0) for x, y in pts], 1.6, 24, 0.5)
        if stitch:
            for k in range(len(pts) - 1):
                (x0, y0), (x1, y1) = pts[k], pts[k + 1]
                steps = int(((x1 - x0) ** 2 + (y1 - y0) ** 2) ** 0.5 // 7)
                for t in range(steps):
                    a, b = t / max(steps, 1), (t + 0.5) / max(steps, 1)
                    self.stroke([(x0 + (x1 - x0) * a - 3, y0 + (y1 - y0) * a), (x0 + (x1 - x0) * b - 3, y0 + (y1 - y0) * b)], 1.0, 34, 0.3)

    def pocket(self, x, y, w, h, button=True):
        """A flapped pocket standing proud of the cloth."""
        self.blob(x + w / 2 + 3, y + h + 4, w * 0.55, 7, -48, 2.0)          # its shadow below
        inside = (self.x > x) & (self.x < x + w) & (self.y > y) & (self.y < y + h)
        self.v[inside] += 9 - 18 * ((self.y[inside] - y) / h)
        self.seam([(x, y), (x, y + h), (x + w, y + h), (x + w, y)])
        self.stroke([(x - 2, y), (x + w + 2, y)], 3.0, 40, 0.6)             # lit flap edge
        flap = [(x - 2, y + 2), (x - 2, y + h * 0.28), (x + w / 2, y + h * 0.4), (x + w + 2, y + h * 0.28), (x + w + 2, y + 2)]
        self.stroke([(px, py + 4) for px, py in flap[1:4]], 6.0, -42, 2.0)
        self.stroke(flap, 2.0, -50, 0.4)
        if button:
            self.blob(x + w / 2, y + h * 0.27 + 2, 5, 5, -60, 2.0)
            self.blob(x + w / 2 - 1, y + h * 0.27, 3.4, 3.4, 70, 2.0)

    def wear(self, amount, grain=5.0, mud=0.0, mud_from=0.55):
        self.v *= 1.0 + noise_field(self.n, 7) * amount + noise_field(self.n, 23) * amount * 0.8 + noise_field(self.n, 70) * amount * 0.35
        self.v += (rng.random((self.n, self.n)) - 0.5) * grain
        rgb = np.clip(self.v[:, :, None] + self.tint, 0, 255)
        if mud:
            low = np.clip((self.y / 256.0 - mud_from) / (1.0 - mud_from), 0, 1)
            low = low * np.clip(noise_field(self.n, 14) * 2.2 + 0.75, 0, 1) * mud
            rgb = rgb * (1 - low[:, :, None]) + np.array([150.0, 116, 82]) * low[:, :, None]
        return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")

    def light(self, top=1.14, bottom=0.82, sides=0.12):
        self.v *= np.linspace(top, bottom, self.n)[:, None]
        self.v *= 1.0 - sides * (np.cos(self.x / 256.0 * 4 * np.pi) * 0.5 + 0.5)

ATLAS = Image.new("RGB", (1024, 2048), (128, 128, 128))

def put(img, x, y):
    ATLAS.paste(img, (x * 2, y * 2))

# torso: u = 0.75 (x 192) is the chest, u = 0.25 (x 64) the back
c = Cell(128)
for x, side in ((150, 1), (234, -1)):            # creases drawn from the armpits
    c.fold(x - side * 14, 56, x + side * 26, 112, 9, 30, -side * 8)
    c.fold(x - side * 18, 92, x + side * 30, 134, 7, 24, -side * 6)
for x0, y0, x1, y1 in ((150, 176, 196, 190), (196, 168, 244, 184), (160, 200, 232, 206), (20, 150, 92, 166), (48, 186, 128, 178), (8, 80, 50, 120), (84, 70, 120, 118)):
    c.fold(x0, y0, x1, y1, 8, 30, 7)
for x in (2, 66, 130, 254):
    c.seam([(x, 4), (x + 1, 216)])
c.seam([(10, 46), (64, 58), (120, 46)])          # back yoke
c.seam([(186, 6), (186, 216)]); c.seam([(201, 6), (201, 216)])
for y in range(40, 205, 34):
    c.blob(195, y + 2, 5, 5, -55, 2.0); c.blob(194, y, 3.4, 3.4, 62, 2.0)
c.pocket(140, 62, 36, 46); c.pocket(208, 62, 36, 46)
for side in (-1, 1):                             # collar points
    pts = [(192 + side * 3, 24), (192 + side * 34, 6), (192 + side * 30, 36), (192 + side * 6, 24)]
    c.stroke([(x, y + 7) for x, y in pts], 8, -46, 2.5); c.stroke(pts, 3, 46, 0.6); c.seam(pts, False)
c.stroke([(0, 218), (256, 218)], 22, -44, 1.0)   # belt
c.stroke([(0, 208), (256, 208)], 3, 44, 0.6); c.stroke([(0, 232), (256, 232)], 8, -40, 3)
for x in (20, 84, 150, 232):
    c.pocket(x, 206, 12, 28, False)
c.blob(64, 90, 34, 40, -20); c.blob(192, 30, 20, 16, -18)    # sweat
c.colour(60, 200, 60, 30, (10, 2, -10)); c.colour(200, 195, 50, 26, (10, 2, -10))
c.light()
put(c.wear(0.13, 4, mud=0.22, mud_from=0.7), 256, 0)

# trousers: hips at the top, boots at the bottom
c = Cell(128)
for x in (2, 130, 254):
    c.seam([(x, 2), (x, 254)])
c.seam([(196, 2), (190, 60), (198, 100)])
for k in range(4):                               # creases at the hip
    c.fold(150 + k * 8, 14 + k * 17, 236 - k * 6, 40 + k * 15, 7, 30, 8)
    c.fold(30 + k * 6, 22 + k * 15, 104 - k * 4, 30 + k * 18, 7, 22, 6)
for y, depth in ((108, 26), (124, 40), (137, 34), (150, 24)):     # behind and across the knee
    c.fold(30, y, 108, y + 5, 7, depth, 6)
    c.fold(160, y + 3, 232, y - 2, 6, depth * 0.7, 5)
c.blob(192, 130, 26, 26, 34); c.blob(192, 162, 26, 12, -30)
for k, y in enumerate((196, 210, 224)):          # cloth bunched over the boot
    c.fold(6, y, 122, y + (k % 2) * 10 - 4, 8, 40, 10)
    c.fold(134, y + 6, 250, y - (k % 2) * 6, 8, 40, 10)
c.pocket(14, 62, 46, 54); c.pocket(196, 76, 40, 44, False)
c.stroke([(0, 244), (256, 244)], 14, -30, 2)
c.colour(192, 134, 36, 30, (14, 4, -12))
c.light(1.1, 0.8, 0.1)
put(c.wear(0.14, 4, mud=0.55), 384, 0)

# sleeve: shoulder at the top, cuff at the bottom
c = Cell(128)
c.seam([(2, 2), (2, 214)]); c.seam([(66, 2), (66, 214)]); c.seam([(4, 26), (64, 34), (128, 26), (192, 34), (252, 26)])
for y, depth in ((100, 26), (116, 44), (130, 48), (145, 34), (158, 22)):
    a = random.randint(0, 40)
    c.fold(a, y + random.randint(-8, 8), a + random.randint(100, 150), y + random.randint(-8, 8), 7, depth, 7)
    c.fold(a + 130, y + random.randint(-8, 8), a + 210, y + random.randint(-8, 8), 6, depth * 0.8, 6)
for k in range(3):
    c.fold(20 + k * 70, 44 + k * 8, 90 + k * 70, 66 - k * 6, 8, 26, 8)
c.pocket(172, 44, 34, 40, False)                 # shoulder patch
c.colour(189, 62, 14, 16, (46, -20, -24), 3.0); c.blob(189, 62, 7, 7, 55, 3.0)
c.stroke([(0, 232), (256, 232)], 34, 8, 1); c.seam([(0, 214), (256, 214)]); c.seam([(0, 248), (256, 248)])
c.stroke([(0, 210), (256, 210)], 5, -46, 2)
c.blob(96, 232, 5, 5, -50, 2.0); c.blob(95, 230, 3.4, 3.4, 60, 2.0)
c.light(1.1, 0.86, 0.1)
put(c.wear(0.13, 4, mud=0.25, mud_from=0.7), 256, 128)

# boot leather: tongue, laces, welt, polish and scuffs
c = Cell(128)
c.stroke([(192, 8), (192, 190)], 50, -18, 4)
c.seam([(166, 4), (170, 196)]); c.seam([(218, 4), (214, 196)])
for y in range(24, 188, 22):
    c.stroke([(172, y), (212, y + 14)], 4, 58, 0.7); c.stroke([(212, y), (172, y + 14)], 4, 40, 0.7)
    for x in (170, 214):
        c.blob(x, y, 4, 4, -60, 2.0); c.blob(x - 1, y - 1, 2, 2, 80, 2.0)
c.fold(20, 130, 120, 138, 8, 38, 8); c.fold(30, 152, 110, 150, 6, 30, 6); c.fold(150, 196, 240, 196, 7, 34, 8)
c.seam([(0, 198), (256, 198)]); c.seam([(0, 232), (256, 232)])
c.blob(192, 214, 34, 18, 46); c.blob(64, 40, 30, 50, 22)
for _ in range(90):
    x, y = random.random() * 256, 180 + random.random() * 76
    c.stroke([(x, y), (x + random.uniform(3, 14), y + random.uniform(-3, 3))], 1.2, random.choice((40, 60, -30)), 0.3)
c.light(1.2, 0.8)
put(c.wear(0.24, 6, mud=0.65), 384, 128)

# gunmetal and plate: a broad highlight, worn bright edges, pitting
c = Cell(128)
c.blob(128, 80, 400, 34, 46); c.blob(128, 168, 400, 40, -30)
for y in (14, 236):
    c.seam([(0, y), (256, y)], False)
    for x in range(20, 256, 54):
        c.blob(x + 2, y + 2, 6, 6, -50, 2.0); c.blob(x, y, 4, 4, 68, 2.0)
for _ in range(110):
    x, y = random.random() * 256, random.random() * 256
    c.stroke([(x, y), (x + random.uniform(-22, 22), y + random.uniform(-4, 4))], 1.0, random.choice((-40, 50, 70)), 0.25)
put(c.wear(0.26, 9), 0, 256)

# canvas: deep soft creases
c = Cell(128)
for _ in range(16):
    x, y = random.random() * 200, random.random() * 240
    c.fold(x, y, x + random.uniform(40, 90), y + random.uniform(-18, 18), 9, random.uniform(22, 38), 8)
c.seam([(0, 40), (256, 40)]); c.seam([(0, 214), (256, 214)])
c.light()
put(c.wear(0.22, 7, mud=0.2), 128, 256)

# scales
c = Cell(128)
for row in range(0, 270, 20):
    for x in range((row // 20 % 2) * 11 - 11, 270, 23):
        t = random.uniform(-16, 16)
        c.blob(x, row + 8, 12, 11, -34, 3.0); c.blob(x, row, 10, 9, 30 + t, 3.0); c.blob(x - 2, row - 3, 5, 4, 26)
c.light(1.15, 0.85)
put(c.wear(0.24, 6), 256, 256)

# hair: strands with a band of shine
c = Cell(128)
for _ in range(420):
    x, y = random.random() * 256, random.random() * 250 - 30
    c.stroke([(x, y), (x + random.uniform(-7, 7), y + random.uniform(30, 74))], random.uniform(1.2, 2.6), random.choice((-38, -26, 22, 36)), 0.4)
c.blob(128, 66, 400, 24, 34)
c.light(1.18, 0.8)
put(c.wear(0.14, 4), 384, 256)

# pouch: a single big flapped pocket
c = Cell(128)
c.pocket(14, 18, 228, 214)
c.blob(128, 176, 90, 44, 26)
c.fold(40, 190, 216, 196, 9, 30, 8)
c.seam([(4, 4), (252, 4), (252, 252), (4, 252), (4, 4)], False)
c.light(1.15, 0.8, 0.0)
put(c.wear(0.22, 7, mud=0.25, mud_from=0.6), 0, 384)

# armour plate: raised panels, edge highlights, chipped paint
c = Cell(128)
for y in (58, 152, 216):
    c.stroke([(0, y), (256, y)], 5, -54, 0.6); c.stroke([(0, y + 6), (256, y + 6)], 3, 54, 0.6); c.blob(128, y - 16, 400, 10, -18)
for x in (16, 144, 192, 240):
    c.seam([(x, 58), (x, 152)], False)
for _ in range(80):
    x, y = random.random() * 256, random.choice((60, 154, 218)) + random.uniform(-6, 6)
    c.blob(x, y, random.uniform(1.5, 4), random.uniform(1, 2.5), 70, 2.0)
c.light(1.25, 0.8, 0.14)
put(c.wear(0.22, 6), 128, 384)

put(Cell(128).wear(0.06, 3), 256, 384)

# wood grain
c = Cell(128)
for _ in range(120):
    x, y = random.random() * 256, random.random() * 250 - 40
    c.stroke([(x, y), (x + random.uniform(-4, 4), y + random.uniform(60, 140))], random.uniform(1.5, 4), random.choice((-40, -26, 24, 34)), 0.7)
c.blob(84, 128, 30, 400, 26)
put(c.wear(0.16, 4), 384, 384)

# faces: front of the head is at u = 0.75 (x 192 of 256); v runs crown to chin
def face(brow=5.0, lips=1.0, stubble=14.0, age=0, moustache=False, scar=False, jaw=12.0, eye_h=10.0, lash=2.6):
    c = Cell(256)
    cx = 192.0
    c.blob(cx, 100, 30, 20, 16)                                   # forehead
    for side in (-1, 1):
        ex = cx + side * 17
        c.blob(ex, 119, 14, 9, -18, 1.5)                          # socket
        c.blob(ex, 111, 14, 3.2, 20)                              # brow bone
        c.stroke([(ex - side * 13, 111), (ex - side * 2, 107), (ex + side * 8, 107), (ex + side * 15, 111)], brow * 0.75, -62, 0.8, True)
        c.blob(ex, 120.5, 8.6, eye_h * 0.5, 62, 3.0)             # white of the eye, kept dim
        c.blob(ex, 120.5, 3.8, eye_h * 0.5, -128, 3.0)            # iris
        c.blob(ex - 1.3, 119.0, 1.1, 1.1, 90)
        c.stroke([(ex - 10, 120), (ex - 4, 115.5), (ex + 4, 115.5), (ex + 10, 119.5)], lash, -82, 0.5)   # upper lid
        c.stroke([(ex - 7, 115), (ex, 113), (ex + 7, 115)], 1.4, -22, 0.8)
        c.stroke([(ex - 6, 124.5), (ex, 125.5), (ex + 6, 124)], 1.3, 16, 0.7)
        c.blob(cx + side * 30, 141, 15, 9, 20)                    # cheekbone
        c.blob(cx + side * 34, 168, 12, 20, -jaw, 1.0, side * 0.5)
        c.blob(cx + side * 8.5, 152, 3.6, 3.0, -16)               # wing of the nose
        c.blob(cx + side * 4.5, 155, 1.8, 1.3, -34, 2.0)          # nostril
        c.blob(cx + side * 7, 133, 2.8, 16, -20)                  # sides of the nose
        c.stroke([(cx + side * 11, 153), (cx + side * 17, 176), (cx + side * 19, 192)], 2.4, -6 - age * 20, 1.4, True)
    c.blob(cx, 130, 3.0, 20, 18)                                  # bridge
    c.blob(cx, 148, 5.0, 4.5, 14)                                 # tip
    c.blob(cx, 159, 8, 2.8, -34)                                  # under the nose
    c.stroke([(cx - 2.5, 172), (cx - 3.5, 188)], 1.2, -12, 0.8); c.stroke([(cx + 2.5, 172), (cx + 3.5, 188)], 1.2, -12, 0.8)
    c.blob(cx, 192, 13, 2.6, -28 * min(lips, 1.4), 1.5)           # upper lip
    c.stroke([(cx - 15, 196.5), (cx - 6, 195.5), (cx, 196.5), (cx + 6, 195.5), (cx + 15, 196.5)], 1.6, -58, 0.6)
    c.blob(cx, 200, 10, 3.2, 18 + lips * 4)                       # lower lip
    c.blob(cx, 206, 10, 2.8, -26)
    c.blob(cx, 216, 13, 6, 18)                                    # chin
    c.blob(cx, 232, 40, 10, -44)                                  # under the jaw
    c.colour(cx, 196, 14, 6, (16 * lips, -10 * lips, -8 * lips), 1.5)
    for side in (-1, 1):
        c.colour(cx + side * 26, 146, 18, 14, (4, -2, -3))
    c.colour(cx, 147, 7, 7, (4, -2, -3))
    if stubble:
        k = np.exp(-(((c.x - cx) / 30.0) ** 4 + ((c.y - 204) / 28.0) ** 4)) * (1 - np.exp(-(((c.x - cx) / 14.0) ** 2 + ((c.y - 196) / 5.0) ** 2)))
        c.v -= k * stubble * (0.35 + rng.random((c.n, c.n)) * 1.0)
        c.tint += k[:, :, None] * np.array([-stubble * 0.12, -stubble * 0.04, stubble * 0.06])
    if age:
        for y in (88, 95):
            c.stroke([(cx - 24, y + 2), (cx - 8, y), (cx + 8, y), (cx + 24, y + 2)], 1.4, -22, 0.7)
        for side in (-1, 1):
            c.blob(cx + side * 17, 130, 9, 2.0, -22)
            for k in (-3, 1, 5):
                c.stroke([(cx + side * 28, 120 + k * 0.4), (cx + side * 37, 119 + k)], 1.0, -20, 0.5)
    if moustache:
        for _ in range(150):
            x = cx + random.uniform(-17, 17); y = 186 + abs(x - cx) * 0.3 + random.uniform(-1, 3)
            c.stroke([(x, y), (x + (x - cx) * 0.14, y + 5)], 1.2, random.choice((-62, -44, -26)), 0.35)
    if scar:
        c.stroke([(cx + 8, 98), (cx + 19, 130), (cx + 28, 164)], 2.6, 40, 0.6)
        c.stroke([(cx + 11, 98), (cx + 22, 130), (cx + 31, 164)], 1.6, -38, 0.5)
    for side in (-1, 1):                                          # the sides and back stay in shade
        c.blob(cx + side * 52, 140, 16, 90, -24)
    return c.wear(0.055, 5)

put(face(), 0, 0)
put(face(brow=6.5, stubble=34, age=1, moustache=True, jaw=18, eye_h=9.0), 0, 512)      # veteran sergeant
put(face(brow=3.4, lash=3.8, lips=2.0, stubble=0, jaw=6, eye_h=11.0), 256, 512)         # woman
put(face(brow=6.0, stubble=44, scar=True, jaw=22, eye_h=9.0), 0, 768)                   # scarred trooper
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

for name, grain, marks in (("stone", 22, 120), ("wood", 14, 220), ("roof", 14, 90), ("grime", 16, 160), ("hull", 12, 260), ("cloth", 12, 0),
                           ("grain", 10, 0), ("leaves", 10, 0), ("scales", 8, 0), ("ground_grass", 14, 0), ("ground_dirt", 16, 140),
                           ("ground_paving", 14, 100), ("ground_snow", 6, 0)):
    fine(name, grain, marks)
for name in ("stone_n", "wood_n", "roof_n", "scales_n", "cloth_n", "grain_n"):
    fine(name, 4)
print("fine detail added")

# tileable ripple heights for the water shader, spread over the full range
def ripples(n=256):
    total = np.zeros((n, n))
    for cells, weight in ((6, 0.55), (14, 0.3), (32, 0.15)):
        a = np.random.default_rng(cells).random((cells, cells))
        wrapped = np.pad(a, ((2, 2), (2, 2)), mode="wrap")
        big = Image.fromarray((wrapped * 255).astype(np.uint8)).resize((n * (cells + 4) // cells,) * 2, Image.BICUBIC)
        edge = n * 2 // cells
        total += weight * np.asarray(big.crop((edge, edge, edge + n, edge + n)), float) / 255.0
    total = (total - total.min()) / (total.max() - total.min())
    Image.fromarray((total * 255).astype(np.uint8)).save("assets/textures/water.png")

ripples()

# name board for the old gate: gold lettering on black lacquer
def gate_sign():
    im = Image.new("RGB", (384, 128), (20, 14, 12))
    d = ImageDraw.Draw(im)
    d.rectangle([4, 4, 379, 123], outline=(190, 150, 60), width=6)
    d.rectangle([14, 14, 369, 113], outline=(130, 40, 30), width=3)
    face = ImageFont.truetype("/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc", 74)
    text = "남대문"
    w = d.textlength(text, font=face)
    d.text(((384 - w) / 2, 24), text, font=face, fill=(226, 190, 90))
    im.save("assets/textures/sign_gate.png")

gate_sign()
