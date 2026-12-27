"""The Act II battlefields: the Taedong river, the harbour at Wonsan and
Vaelith's sanctuary. Imported by gen_maps.py, which lays out the other maps."""
import json, math, random


def builder(m):
    def o(t, x, z, r=0, **k):
        m["objects"].append(dict(type=t, pos=[x, z], rot=r, **k))
    return o


def wet(m, x, z, room=3.0):
    return any(x1 - room < x < x2 + room and z1 - room < z < z2 + room for x1, z1, x2, z2 in m.get("water", []))


def finish(m, scatter):
    random.seed(m["id"])
    for kind, count, keep in scatter:
        n = tries = 0
        while n < count and tries < 4000:
            tries += 1
            half = m["size"] * 0.46
            x, z = random.uniform(-half, half), random.uniform(-half, half)
            near_post = any(math.hypot(x - p["pos"][0], z - p["pos"][1]) < 20 for p in m["posts"])
            near_thing = any(math.hypot(x - o["pos"][0], z - o["pos"][1]) < 9 for o in m["objects"])
            if not near_post and not near_thing and not wet(m, x, z) and keep(x, z):
                m["objects"].append(dict(type=kind, pos=[round(x, 1), round(z, 1)], rot=random.randint(0, 359)))
                n += 1
    json.dump(m, open(f"maps/{m['id']}.json", "w"), ensure_ascii=False, indent=0)


def vehicles(extra):
    base = [("tank", -14, -4), ("walker", 14, -4), ("hover", -24, 4), ("saucer", 26, -8), ("turret", 8, 12)]
    out = [dict(kind=k, post=0, offset=[x, z]) for k, x, z in base]
    out += [dict(kind=k, post=4, offset=[-x, -z]) for k, x, z in base]
    return out + [dict(kind=k, post=p, offset=[x, z]) for k, p, x, z in extra]


# ---------------------------------------------------------- the Taedong river
m = {"id": "taedong", "name": "Taedong River — Battle of the Crimson Bridges", "size": 240,
     "description": "A wide river through the capital's works, crossed by three crimson bridges. Saucers and hovercraft cross the water; everything else needs a bridge.",
     "theme": {"sky_top": "#3c4c7c", "sky_horizon": "#f0b878", "ground": "#a89c88", "road": "#706c74",
               "high": "#6c7c64", "plain": "#686458", "fog": "#dcb088", "sun": "#ffdca8", "ambient": "#948a9c", "snow": False, "layers": ["paving", "dirt"]},
     # the river, broken where the bridges stand: x1, z1, x2, z2
     "water": [[-120, -11, -67, 11], [-53, -11, -10, 11], [10, -11, 53, 11], [67, -11, 120, 11]],
     "roads": [[0, -110, 0, 110, 8], [-60, -92, -60, 92, 5], [60, -92, 60, 92, 5], [-70, -30, 70, -30, 4], [-70, 30, 70, 30, 4]],
     "posts": [{"name": "Northern Embankment", "pos": [0, -92], "owner": 0},
               {"name": "West Bridgehead", "pos": [-60, -28], "owner": -1},
               {"name": "Great Crimson Bridge", "pos": [0, 0], "owner": -1},
               {"name": "East Works", "pos": [60, 28], "owner": -1},
               {"name": "Southern Rail Head", "pos": [0, 92], "owner": 1}],
     "vehicles": vehicles([("hover", 1, -12, -6), ("turret", 2, 6, -4), ("hover", 3, 12, 8)]), "objects": []}
o = builder(m)
o("bridge", -60, 0, 0, w=14, length=26); o("bridge", 0, 0, 0, w=20, length=26); o("bridge", 60, 0, 0, w=14, length=26)
for sx in (-1, 1):
    for x, z, h in [(30, -62, 18), (30, 62, 14), (90, -56, 12), (90, 56, 16)]:
        o("block", sx * x, z, 90 * -sx, w=18, h=h, d=10)
o("lab", -90, 30); o("lab", 90, -30); o("radar", -34, -100); o("radar", 34, 100)
for i, (x, z, r) in enumerate([(-15, -62, 90), (15, -44, -90), (-15, 44, 90), (15, 62, -90)]):
    o("poster", x, z, r, art=i + 1)
for x in (-12, 12):
    for z, side in [(-20, 0), (-48, 0), (20, 1), (48, 1)]:
        o("banner", x, z, side=side)
for x, z, r in [(-6, -22, 0), (7, -34, 0), (-7, 34, 0), (6, 22, 0), (-52, -20, 30), (-68, 20, 0), (52, 20, 30), (68, -20, 0),
                (-24, -26, 0), (24, 26, 0), (-24, 26, 0), (24, -26, 0), (-60, -56, 0), (60, 56, 0), (0, -68, 0), (0, 68, 0)]:
    o("cover", x, z, r)
for x, z in [(-42, -40), (44, 42), (-40, 46), (40, -46), (-76, -46), (76, 46)]:
    o("crates", x, z, 20); o("barrels", x + 4, z + 5, 0)
finish(m, [("tree", 30, lambda x, z: abs(z) > 16 and abs(x) > 18), ("pine", 24, lambda x, z: abs(x) > 96), ("bush", 40, lambda x, z: abs(z) > 16)])

# ------------------------------------------------------- Wonsan, the harbour
m = {"id": "wonsan", "name": "Wonsan — The Celestial Harbor", "size": 240,
     "description": "A northern port where Pleiadian craft put down: two long piers, moored ships, cranes and crystal defence pylons.",
     "theme": {"sky_top": "#27466e", "sky_horizon": "#8ea4b8", "ground": "#857e68", "road": "#605e66",
               "high": "#4c6040", "plain": "#4c5040", "fog": "#8c9cac", "sun": "#ffe4bc", "ambient": "#8490a0", "snow": False, "layers": ["grass", "paving"]},
     # sea to the east, with two piers reaching into it
     "water": [[40, -72, 120, -39], [40, -21, 120, 21], [40, 39, 120, 72], [92, -39, 120, -21], [92, 21, 120, 39]],
     "roads": [[0, -110, 0, 110, 8], [-70, 0, 36, 0, 6], [0, -30, 88, -30, 4], [0, 30, 88, 30, 4]],
     "posts": [{"name": "Northern Barracks", "pos": [0, -92], "owner": 0},
               {"name": "Fish Market", "pos": [-58, 0], "owner": -1},
               {"name": "Harbor Command", "pos": [8, 0], "owner": -1},
               {"name": "Celestial Pier", "pos": [66, -30], "owner": -1},
               {"name": "Southern Road", "pos": [0, 92], "owner": 1}],
     "vehicles": vehicles([("hover", 1, -12, 10), ("turret", 2, 10, 8), ("turret", 3, 14, 4)]), "objects": []}
o = builder(m)
o("ship", 70, 0, 0); o("ship", 76, 56, 90); o("ship", 78, -56, 90)
o("crane", 86, -36); o("crane", 86, 36)
for x, z, r in [(26, -52, 90), (26, 52, 90), (-30, -50, 0), (-30, 50, 0), (26, -16, 90), (26, 16, 90)]:
    o("block", x, z, r, w=16, h=7, d=9)
for x, z in [(-84, -22), (-84, 22), (-46, -26), (-46, 26)]:
    o("hanok", x, z, 90)
o("sanctuary", -88, 62); o("temple", -92, -62); o("radar", -28, -100); o("radar", 30, 100)
for i, (x, z, r) in enumerate([(-15, -60, 90), (15, -62, -90), (-15, 60, 90), (-30, 12, 0)]):
    o("poster", x, z, r, art=[5, 1, 0, 3][i])
for x in (-11, 11):
    for z, side in [(-70, 0), (-46, 0), (46, 1), (70, 1)]:
        o("banner", x, z, side=side)
for x, z, r in [(-8, -20, 0), (8, 22, 0), (-20, -6, 90), (22, 2, 90), (48, -26, 90), (48, 34, 90), (78, -26, 90), (78, 34, 90),
                (-40, 8, 90), (-70, -8, 0), (0, -50, 0), (0, 50, 0), (32, -30, 90), (32, 30, 90)]:
    o("cover", x, z, r)
for x, z in [(52, -34), (60, 34), (80, 26), (18, -40), (20, 42), (-20, -28), (-22, 30)]:
    o("crates", x, z, 15); o("barrels", x + 3, z + 2, 0)
finish(m, [("tree", 34, lambda x, z: x < -20), ("pine", 30, lambda x, z: x < -90 or abs(z) > 96), ("bush", 50, lambda x, z: x < 20)])

# --------------------------------------------- Vaelith's forgotten sanctuary
m = {"id": "sanctuary", "name": "The Forgotten Sanctuary — Open Horizon", "size": 170,
     "description": "A small battlefield for infantry and heroes: the crystal halls of an ancient Pleiadian sanctuary, deep in the rock.",
     "theme": {"sky_top": "#0c1024", "sky_horizon": "#283458", "ground": "#6c687c", "road": "#8c86a0",
               "high": "#48445c", "plain": "#34303e", "fog": "#303a5c", "sun": "#c8d0ff", "ambient": "#8c94c4", "snow": False, "cavern": True, "layers": ["paving", "dirt"]},
     "roads": [[0, -70, 0, 70, 5], [-44, 4, 0, 0, 4], [44, -4, 0, 0, 4]],
     "posts": [{"name": "Expedition Camp", "pos": [0, -60], "owner": 0},
               {"name": "West Chambers", "pos": [-42, 4], "owner": -1},
               {"name": "Heart of the Sanctuary", "pos": [0, 0], "owner": -1},
               {"name": "East Archive", "pos": [42, -4], "owner": -1},
               {"name": "Mantid Tunnels", "pos": [0, 60], "owner": 1}],
     "vehicles": [], "objects": []}
o = builder(m)
o("sanctuary", -14, -26); o("sanctuary", 14, 26)
o("temple", -60, 4); o("temple", 60, -4)
for x, z in [(-12, -10), (12, -10), (12, 10), (-12, 10)]:
    o("obelisk", x, z)
o("lab", -40, -34); o("lab", 40, 34); o("lab", 40, -38); o("lab", -40, 38)
# broken halls: wall stubs that divide the floor into chambers
for x, z, r in [(-24, -40, 90), (24, -40, 90), (-24, 40, 90), (24, 40, 90), (-24, -16, 90), (24, 16, 90),
                (-52, -18, 0), (52, 18, 0), (-26, 22, 0), (26, -22, 0)]:
    o("wall", x, z, r, length=14)
for x, z, r in [(-5, -44, 0), (6, -32, 0), (-6, 32, 0), (5, 44, 0), (-30, -2, 90), (30, 2, 90), (-50, 18, 0), (50, -18, 0), (-8, 16, 40), (8, -16, 40)]:
    o("cover", x, z, r)
for x, z in [(-12, -54), (14, 52), (-52, -30), (52, 30)]:
    o("crates", x, z, 10); o("barrels", x + 4, z - 3, 0)
finish(m, [("rock", 80, lambda x, z: math.hypot(x, z) > 56 and abs(x) + abs(z) > 70)])
