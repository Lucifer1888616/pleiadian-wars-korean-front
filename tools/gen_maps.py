#!/usr/bin/env python3
"""Lays out Mount Paektu and Pyongyang. Kaesong is hand-edited. Run from the project root."""
import json, math, random

def finish(m, scatter):
    random.seed(m["id"])
    O = m["objects"]
    def clear(x, z):
        for p in m["posts"]:
            if math.hypot(x - p["pos"][0], z - p["pos"][1]) < 22: return False
        for v in m["vehicles"]:
            p = m["posts"][v["post"]]["pos"]
            if math.hypot(x - p[0] - v["offset"][0], z - p[1] - v["offset"][1]) < 8: return False
        for o in O:
            if o["type"] != "lake" and math.hypot(x - o["pos"][0], z - o["pos"][1]) < 9: return False
        return True
    for kind, count, keep in scatter:
        n = tries = 0
        while n < count and tries < 4000:
            tries += 1
            x, z = random.uniform(-110, 110), random.uniform(-110, 110)
            if clear(x, z) and keep(x, z):
                O.append(dict(type=kind, pos=[round(x, 1), round(z, 1)], rot=random.randint(0, 359)))
                n += 1
    json.dump(m, open(f"maps/{m['id']}.json", "w"), ensure_ascii=False, indent=0)

def vehicles():
    base = [("tank", -14, -4), ("walker", 14, -4), ("hover", -24, 4), ("saucer", 26, -8), ("turret", 8, 12)]
    out = [dict(kind=k, post=0, offset=[x, z]) for k, x, z in base]
    out += [dict(kind=k, post=4, offset=[-x, -z]) for k, x, z in base]
    out += [dict(kind="hover", post=1, offset=[-12, 10]), dict(kind="turret", post=2, offset=[13, 2]),
            dict(kind="hover", post=3, offset=[12, -10])]
    return out

def builder(m):
    def o(t, x, z, r=0, **k): m["objects"].append(dict(type=t, pos=[x, z], rot=r, **k))
    return o

# ---------------------------------------------------------------- Mount Paektu
m = {"id": "paektu", "name": "Mount Paektu — Sanctuary of the Seven Stars", "size": 240,
     "description": "Snowfields below a frozen crater lake, crystalline temples and emerald monuments.",
     "theme": {"sky_top": "#1c3468", "sky_horizon": "#c8d8ec", "ground": "#aab8cc", "road": "#8890a4",
               "high": "#ccd6e6", "plain": "#909cb0", "fog": "#c4d0e4", "sun": "#fff0dc", "ambient": "#8894b4", "snow": True, "layers": ["snow", "dirt"]},
     "hills": [[-34, -40, 24, 5], [36, 42, 24, 5], [-70, 50, 34, 8], [72, -52, 34, 8], [28, -44, 20, 3], [-28, 44, 20, 3]],
     "roads": [[0, -92, 0, -40, 5], [0, -40, -58, 4, 4], [0, 40, 58, -4, 4], [0, 40, 0, 92, 5], [-58, 4, 58, -4, 3]],
     "posts": [{"name": "Northern Encampment", "pos": [0, -92], "owner": 0},
               {"name": "Seven Star Temple", "pos": [-58, 4], "owner": -1},
               {"name": "Crater Lake", "pos": [0, 0], "owner": -1},
               {"name": "Emerald Watch", "pos": [58, -4], "owner": -1},
               {"name": "Southern Encampment", "pos": [0, 92], "owner": 1}],
     "vehicles": vehicles(), "objects": []}
o = builder(m)
o("lake", 0, 0, r=0, radius=26)
for x, z in [(-74, 4), (-58, -14), (-58, 22)]: o("temple", x, z)
for x, z in [(72, -4), (58, 14), (58, -22)]: o("emerald", x, z)
o("sanctuary", -92, -44); o("shrine", 92, 34)
o("radar", -30, -84); o("radar", 34, 82)
for i, (x, z, r) in enumerate([(-14, -76, 0), (16, -76, 0), (-14, 76, 180), (16, 76, 180)]): o("poster", x, z, r, art=[1, 3, 0, 6][i])
for x, z in [(-10, -70), (10, -70), (-10, 70), (10, 70)]: o("banner", x, z, side=0 if z < 0 else 1)
for x, z, r in [(-12, -20, 20), (14, -18, 150), (-15, 18, 40), (13, 21, 100), (-38, -6, 90), (40, 6, 90),
                (0, -52, 0), (0, 52, 0), (-20, -62, 0), (20, 62, 0), (-44, 14, 60), (44, -16, 60)]: o("cover", x, z, r)
finish(m, [("pine", 90, lambda x, z: abs(x) > 34 or abs(z) > 100), ("rock", 55, lambda x, z: math.hypot(x, z) > 30)])

# ---------------------------------------------------------------- Pyongyang
m = {"id": "pyongyang", "name": "Pyongyang — City of the Atomic Dawn", "size": 240,
     "description": "A fictional monumental capital: broad avenues, atomic monuments, saucer pads and an elevated line.",
     "theme": {"sky_top": "#40548c", "sky_horizon": "#ffc870", "ground": "#b0a898", "road": "#76727a",
               "high": "#70806c", "plain": "#6c6860", "fog": "#e8b878", "sun": "#ffe0a8", "ambient": "#a0909c", "snow": False, "layers": ["paving", "dirt"]},
     "hills": [],
     "roads": [[0, -110, 0, 110, 9], [-110, 0, 110, 0, 8], [-60, -110, -60, 110, 4], [60, -110, 60, 110, 4]],
     "posts": [{"name": "People's Assembly Square", "pos": [0, -92], "owner": 0},
               {"name": "Chollima Plaza", "pos": [-60, 0], "owner": -1},
               {"name": "Atomic Dawn Monument", "pos": [0, 0], "owner": -1},
               {"name": "Saucer Terminus", "pos": [60, 0], "owner": -1},
               {"name": "Southern Rail Yard", "pos": [0, 92], "owner": 1}],
     "vehicles": vehicles(), "objects": []}
o = builder(m)
o("monument", 0, -18)
for sx in (-1, 1):
    for z, h in [(-64, 16), (-34, 22), (34, 20), (64, 14)]:
        o("block", sx * 30, z, 90 * -sx, w=20, h=h, d=10)
    for z, h in [(-52, 18), (52, 18)]:
        o("block", sx * 88, z, 90 * -sx, w=24, h=h, d=10)
    o("block", sx * 52, -96, 0, w=18, h=26, d=10); o("block", sx * 52, 96, 180, w=18, h=12, d=10)
o("rail", 0, 46, 0, length=230)
o("pad", 84, -22); o("pad", 84, 22)
o("radar", -32, -108); o("radar", 32, 108)
for i, (x, z, r) in enumerate([(-15, -70, 90), (15, -40, -90), (-15, 40, 90), (15, 70, -90), (-42, -18, 0), (42, 18, 180), (-78, 18, 45)]):
    o("poster", x, z, r, art=i)
for z in (-76, -56, -36, 36, 56, 76):
    for x in (-11, 11): o("banner", x, z, side=0 if z < 0 else 1)
for x, z, r in [(-8, -44, 0), (8, -30, 0), (-8, 24, 0), (8, 40, 0), (-24, -8, 90), (24, 8, 90), (-42, 6, 90), (42, -6, 90),
                (-60, -26, 0), (60, 26, 0), (-60, 30, 0), (60, -30, 0), (-18, 76, 0), (18, -76, 0), (0, 22, 0)]: o("cover", x, z, r)
finish(m, [("pine", 40, lambda x, z: abs(x) > 72 and abs(z) > 12)])
import sys
sys.path.insert(0, "tools")
import gen_maps_act2  # noqa: F401  writes the Act II maps
import gen_maps_act3  # noqa: F401  writes the Act III maps
import gen_maps_act4  # noqa: F401  writes the Act IV maps
print("maps written")
import runpy
runpy.run_path("tools/dress_maps.py")
