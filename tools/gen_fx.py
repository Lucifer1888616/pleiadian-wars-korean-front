#!/usr/bin/env python3
"""Draws the retro effect animations as strips of square frames. Run from the
project root; writes assets/sprites/fx_*.png."""
import math, random
from PIL import Image, ImageDraw

def strip(name, size, frames, paint):
    out = Image.new("RGBA", (size * frames, size), (0, 0, 0, 0))
    for f in range(frames):
        cell = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        paint(ImageDraw.Draw(cell), size, f / max(frames - 1, 1), random.Random(name + str(f)))
        out.paste(cell, (f * size, 0))
    out.save("assets/sprites/fx_%s.png" % name)

def blob(d, x, y, r, colour):
    d.ellipse([x - r, y - r, x + r, y + r], fill=colour)

def boom(d, s, t, rng):
    """A fireball that swells, breaks up and turns to smoke."""
    mid = s / 2
    seeds = random.Random(11)
    lumps = [(seeds.uniform(0, math.tau), seeds.uniform(0.2, 1.0), seeds.uniform(0.6, 1.2)) for _ in range(16)]
    layers = [((60, 48, 44, 255), 1.0), ((190, 56, 18, 255), 0.82), ((244, 134, 24, 255), 0.62),
              ((255, 208, 70, 255), 0.42), ((255, 250, 210, 255), 0.22)]
    heat = 1.0 - t
    for i, (colour, share) in enumerate(layers):
        if i > 0 and heat < (i - 1) * 0.2:
            continue
        for a, far, big in lumps:
            reach = s * 0.34 * far * min(1.0, 0.25 + t * 1.8)
            r = s * 0.17 * big * share * (0.55 + 0.45 * math.sin(min(t * 1.4, 1.0) * math.pi * 0.62 + 0.4))
            if t > 0.75:
                r *= 1.0 - (t - 0.75) * 2.2
            if r > 0.6:
                blob(d, mid + math.cos(a) * reach * share, mid + math.sin(a) * reach * share * 0.8 - t * s * 0.14, r, colour)
    # flying embers
    for a, far, big in lumps[:9]:
        reach = s * 0.5 * t ** 0.6
        x, y = mid + math.cos(a * 1.7) * reach, mid + math.sin(a * 1.7) * reach + t * t * s * 0.2
        if t < 0.85:
            d.rectangle([x, y, x + 1, y + 1], fill=(255, 190, 60, 255))

def puff(d, s, t, rng):
    """Dust kicked off the ground."""
    mid = s / 2
    for i in range(9):
        a = i * math.tau / 9 + 0.3
        reach = s * 0.3 * math.sqrt(t + 0.05)
        r = s * 0.16 * (1.0 - t * 0.75) * (0.8 + (i % 3) * 0.2)
        x, y = mid + math.cos(a) * reach, mid + math.sin(a) * reach * 0.45 - t * s * 0.16
        blob(d, x, y, r, (132, 112, 84, 255))
        blob(d, x - r * 0.2, y - r * 0.25, r * 0.6, (180, 160, 124, 255))

def spark(d, s, t, rng):
    """A shot striking: a white core and streaks thrown outward."""
    mid = s / 2
    if t < 0.4:
        blob(d, mid, mid, s * 0.16 * (1.0 - t * 2.0), (255, 252, 220, 255))
    seeds = random.Random(5)
    for i in range(11):
        a = seeds.uniform(0, math.tau)
        far = s * 0.46 * (t + 0.2) * seeds.uniform(0.6, 1.0)
        near = far * (0.35 + t * 0.55)
        d.line([mid + math.cos(a) * near, mid + math.sin(a) * near, mid + math.cos(a) * far, mid + math.sin(a) * far],
               fill=(255, 220, 90, 255) if t < 0.5 else (240, 120, 30, 255), width=1)

def muzzle(d, s, t, rng):
    mid = s / 2
    for points, r0, r1, colour in [(8, 0.48, 0.14, (255, 148, 30, 255)), (6, 0.32, 0.12, (255, 224, 90, 255)), (4, 0.18, 0.09, (255, 252, 224, 255))]:
        k = 1.0 - t * 0.5
        turn = rng.uniform(0, 1.0)
        d.polygon([(mid + math.cos(turn + i * math.pi / points) * s * (r0 if i % 2 == 0 else r1) * k,
                    mid + math.sin(turn + i * math.pi / points) * s * (r0 if i % 2 == 0 else r1) * k) for i in range(points * 2)], fill=colour)

def fire(d, s, t, rng):
    """A loop of flames licking upward."""
    f = int(round(t * 5))
    for colour, wide, tall in [((180, 44, 14, 255), 0.34, 0.92), ((244, 128, 22, 255), 0.25, 0.7), ((255, 214, 80, 255), 0.15, 0.46)]:
        pts = [(s * (0.5 - wide), s - 2)]
        for k in range(1, 8):
            x = s * (0.5 - wide + 2 * wide * k / 8)
            lick = 0.55 + 0.45 * math.sin(f * math.tau / 6 + k * 2.1) * math.sin(k * 1.3 + 0.4)
            peak = math.sin(math.pi * k / 8)
            pts.append((x, s - 2 - s * tall * peak * (0.55 + 0.45 * abs(lick)) * (1.0 if k % 2 else 0.6)))
        pts.append((s * (0.5 + wide), s - 2))
        d.polygon(pts, fill=colour)
    for k in range(4):
        y = s * (0.75 - ((f / 6 + k * 0.27) % 1.0) * 0.7)
        x = s * (0.3 + 0.14 * k) + math.sin(f + k) * 2
        d.rectangle([x, y, x + 1, y + 1], fill=(255, 200, 70, 255))

def grenade(d, s, t, rng):
    """A thrown grenade turning over, its fuse lamp lit."""
    a = int(round(t * 3)) * math.pi / 2
    mid = s / 2
    blob(d, mid, mid, s * 0.3, (20, 22, 12, 255))
    blob(d, mid, mid, s * 0.24, (76, 96, 48, 255))
    blob(d, mid - 1, mid - 1, s * 0.1, (128, 152, 84, 255))
    blob(d, mid + math.cos(a) * s * 0.3, mid + math.sin(a) * s * 0.3, s * 0.11, (255, 70, 40, 255))
    blob(d, mid - math.cos(a) * s * 0.27, mid - math.sin(a) * s * 0.27, s * 0.09, (190, 170, 110, 255))

def warp(d, s, t, rng):
    """A shaft of light that marks someone arriving."""
    wide = s * 0.2 * math.sin(math.pi * min(0.15 + t * 0.85, 1.0))
    mid = s / 2
    if wide > 0.6:
        d.rectangle([mid - wide, 0, mid + wide, s - 3], fill=(96, 176, 255, 255))
        d.rectangle([mid - wide * 0.45, 0, mid + wide * 0.45, s - 3], fill=(224, 244, 255, 255))
    for k in range(3):
        y = s * (1.0 - ((t * 1.4 + k * 0.33) % 1.0))
        r = s * 0.32 * (1.0 - t * 0.5)
        d.ellipse([mid - r, y - 3, mid + r, y + 3], outline=(150, 220, 255, 255), width=1)

def bird(d, s, t, rng):
    """A crow beating its wings."""
    f = int(round(t * 3))
    lift = [-0.3, -0.05, 0.24, -0.05][f] * s
    mid = s / 2
    dark = (22, 18, 20, 255)
    d.polygon([(mid - 2, mid - 1), (mid - s * 0.46, mid + lift), (mid - s * 0.2, mid + lift * 0.4 + 3), (mid - 2, mid + 2)], fill=dark)
    d.polygon([(mid + 2, mid - 1), (mid + s * 0.46, mid + lift), (mid + s * 0.2, mid + lift * 0.4 + 3), (mid + 2, mid + 2)], fill=dark)
    d.ellipse([mid - 2, mid - 3, mid + 2, mid + 4], fill=dark)

def hit(d, s, t, rng):
    """A shot finding a soldier: a short hot burst."""
    mid = s / 2
    blob(d, mid, mid, s * 0.2 * (1.0 - t), (255, 240, 200, 255))
    seeds = random.Random(3)
    for i in range(9):
        a = seeds.uniform(0, math.tau)
        far = s * 0.42 * (t + 0.15) * seeds.uniform(0.5, 1.0)
        x, y = mid + math.cos(a) * far, mid + math.sin(a) * far + t * t * s * 0.25
        blob(d, x, y, max(2.2 * (1.0 - t), 0.6), (214, 60, 24, 255) if i % 2 else (255, 160, 50, 255))

def chips(d, s, t, rng):
    """Splinters and flakes knocked off what was struck (tinted by the game)."""
    mid = s / 2
    seeds = random.Random(8)
    for i in range(12):
        a = seeds.uniform(math.pi * 0.9, math.pi * 2.1)
        reach = s * 0.48 * t * seeds.uniform(0.4, 1.0) + 1
        x, y = mid + math.cos(a) * reach, mid + math.sin(a) * reach + t * t * s * 0.45
        big = 3 if i % 3 == 0 else 2
        d.polygon([(x, y), (x + big, y + 1), (x + 1, y + big)], fill=(255, 255, 255, 255) if i % 2 else (190, 190, 190, 255))

def leaves(d, s, t, rng):
    """Leaves and needles shaken loose."""
    mid = s / 2
    seeds = random.Random(21)
    for i in range(11):
        x = mid + seeds.uniform(-0.3, 0.3) * s + math.sin(t * 9 + i) * 3
        y = mid + seeds.uniform(-0.3, 0.2) * s + t * s * 0.42 * seeds.uniform(0.6, 1.2)
        w = 3 if int(t * 8 + i) % 2 else 1
        d.ellipse([x, y, x + w, y + 4 - w], fill=(96, 128, 52, 255) if i % 3 else (176, 146, 44, 255))

def splash(d, s, t, rng):
    """A column of water thrown up, falling back into rings."""
    mid = s / 2
    tall = math.sin(math.pi * min(t * 1.15, 1.0)) * s * 0.8
    base = s - 4
    if tall > 2:
        d.polygon([(mid - 4, base), (mid - 1.5, base - tall), (mid + 1.5, base - tall * 0.9), (mid + 4, base)], fill=(186, 214, 226, 255))
    seeds = random.Random(4)
    for i in range(9):
        x = mid + seeds.uniform(-1, 1) * s * 0.4 * (t + 0.1)
        y = base - tall * seeds.uniform(0.3, 1.1)
        d.rectangle([x, y, x + 1, y + 1], fill=(232, 244, 250, 255))
    r = s * 0.46 * t + 3
    d.ellipse([mid - r, base - 3, mid + r, base + 2], outline=(214, 232, 240, 255), width=1)

def mark(d, s, t, rng):
    """The pock a bullet leaves."""
    mid = s / 2
    blob(d, mid, mid, s * 0.36, (44, 38, 32, 255))
    blob(d, mid, mid, s * 0.18, (8, 6, 6, 255))
    for k in range(5):
        a = k * 1.3
        d.line([mid, mid, mid + math.cos(a) * s * 0.5, mid + math.sin(a) * s * 0.5], fill=(36, 30, 26, 255))

strip("hit", 24, 4, hit)
strip("chips", 32, 5, chips)
strip("leaves", 32, 6, leaves)
strip("splash", 40, 7, splash)
strip("mark", 10, 1, mark)
def halo(d, s, t, rng):
    """The soft ring of light round a bolt."""
    mid = s / 2
    blob(d, mid, mid, s * 0.48, (110, 110, 110, 255))
    blob(d, mid, mid, s * 0.3, (185, 185, 185, 255))
    blob(d, mid, mid, s * 0.16, (255, 255, 255, 255))

strip("halo", 12, 1, halo)
strip("bird", 24, 4, bird)
strip("fire", 32, 6, fire)
strip("grenade", 16, 4, grenade)
strip("warp", 48, 7, warp)
strip("boom", 64, 9, boom)
strip("puff", 32, 6, puff)
strip("spark", 24, 5, spark)
strip("muzzle", 24, 3, muzzle)
print("effects drawn")
