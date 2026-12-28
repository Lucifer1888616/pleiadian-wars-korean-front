"""The Act III battlefields: the Emerald Valley of Mount Kumgang and the
Temple of the Seven Arms. Imported by gen_maps.py."""
import math
from gen_maps_act2 import builder, finish, vehicles

# ------------------------------------------------- Kumgang, the Emerald Valley
m = {"id": "kumgang", "name": "Mount Kumgang — The Emerald Valley", "size": 240,
     "description": "A forested mountain valley of temples and waterfalls, crossed by a swift stream with three footbridges.",
     "theme": {"sky_top": "#2c5484", "sky_horizon": "#c4d8cc", "ground": "#708048", "road": "#94805c",
               "high": "#546850", "plain": "#485838", "fog": "#acc4b4", "sun": "#ffe8c0", "ambient": "#809088", "snow": False, "layers": ["grass", "dirt"]},
     "water": [[-120, -34, -51, -27], [-39, -34, -7, -27], [7, -34, 49, -27], [61, -34, 120, -27]],
     "hills": [[-74, 34, 36, 9], [78, -50, 36, 9], [-70, -64, 30, 7], [74, 60, 30, 7], [-30, 46, 20, 3], [32, -58, 20, 3]],
     "roads": [[0, -110, 0, 110, 5], [0, -56, -45, -31, 3], [-45, -31, -56, -8, 3], [0, -52, 55, -31, 3], [55, -31, 56, 14, 3], [-56, -8, 0, 4, 3], [0, 4, 56, 14, 3]],
     "posts": [{"name": "Valley Mouth", "pos": [0, -92], "owner": 0},
               {"name": "Lotus Pools", "pos": [-56, -8], "owner": -1},
               {"name": "Sevenfold Shrine", "pos": [0, 4], "owner": -1},
               {"name": "Waterfall Temple", "pos": [56, 14], "owner": -1},
               {"name": "Southern Pass", "pos": [0, 92], "owner": 1}],
     "vehicles": vehicles([("hover", 1, -12, 8), ("turret", 2, 12, 4), ("hover", 3, 12, -10)]), "objects": []}
o = builder(m)
o("bridge", -45, -30.5, 0, w=12, length=11); o("bridge", 0, -30.5, 0, w=14, length=11); o("bridge", 55, -30.5, 0, w=12, length=11)
o("waterfall", -106, -30, 90); o("waterfall", 106, -30, -90)
o("shrine", 0, 30, 180)
for x, z, r in [(-74, -8, 90), (76, 14, -90), (-28, 18, 30), (30, -8, -30)]:
    o("hanok", x, z, r)
for x, z in [(-18, 4), (18, 4), (-56, 14), (56, -8)]:
    o("emerald", x, z)
o("radar", -34, -96); o("radar", 34, 96)
for x, z, side in [(-9, -72, 0), (9, -72, 0), (-9, 72, 1), (9, 72, 1), (-8, -16, 0), (8, -16, 0)]:
    o("banner", x, z, side=side)
for x, z, r in [(-7, -42, 0), (8, -20, 0), (-12, -8, 90), (13, 15, 90), (-44, -20, 40), (44, -18, -40), (-44, 6, 0), (44, 26, 0),
                (-62, -46, 0), (62, -46, 0), (-6, 50, 0), (7, 64, 0), (-24, -48, 30), (26, 44, -30)]:
    o("cover", x, z, r)
for x, z in [(-20, -60), (22, -40), (-36, -12), (38, 20), (-14, 48), (16, 58)]:
    o("crates", x, z, 25); o("barrels", x + 4, z + 3, 0)
finish(m, [("rock", 45, lambda x, z: abs(x) > 24), ("pine", 120, lambda x, z: abs(x) > 34 or abs(z) > 100),
           ("tree", 40, lambda x, z: abs(x) > 14 and (z < -40 or z > 40)), ("bush", 80, lambda x, z: abs(x) > 9)])

# ------------------------------------------------- the Temple of the Seven Arms
m = {"id": "temple", "name": "The Temple of the Seven Arms", "size": 170,
     "description": "An underground sanctuary of painted columns and still channels beneath a remote mountain. Infantry and heroes only.",
     "theme": {"sky_top": "#08140f", "sky_horizon": "#183024", "ground": "#7c6c4c", "road": "#94804c",
               "high": "#38302c", "plain": "#28221e", "fog": "#24382c", "sun": "#ffe0a0", "ambient": "#98a488", "snow": False, "cavern": True, "layers": ["paving", "dirt"]},
     # the sacred river, crossed at three places
     "water": [[-64, 17, -36, 23], [-28, 17, -5, 23], [5, 17, 28, 23], [36, 17, 64, 23]],
     "roads": [[0, -70, 0, 70, 5], [-40, -6, 0, 0, 4], [40, -6, 0, 0, 4]],
     "posts": [{"name": "Temple Mouth", "pos": [0, -62], "owner": 0},
               {"name": "Hall of the Lotus", "pos": [-40, -6], "owner": -1},
               {"name": "Chamber of Seven Arms", "pos": [0, 2], "owner": -1},
               {"name": "Hall of the Sun", "pos": [40, -6], "owner": -1},
               {"name": "Lower Galleries", "pos": [0, 62], "owner": 1}],
     "vehicles": [], "objects": []}
o = builder(m)
o("bridge", -32, 20, 0, w=8, length=9); o("bridge", 0, 20, 0, w=10, length=9); o("bridge", 32, 20, 0, w=8, length=9)
o("shrine", 0, 40, 180)
for x in (-14, 14):
    for z in (-46, -34, -22, -10, 8, 32, 46):
        o("column", x, z)
for x in (-52, 52):
    for z in (-30, -6, 12, 34):
        o("column", x, z)
for x, z in [(-9, 36), (9, 36), (-40, 8), (40, 8)]:
    o("emerald", x, z)
for x, z, r in [(-26, -30, 90), (26, -30, 90), (-26, 42, 90), (26, 42, 90), (-44, -22, 0), (44, -22, 0), (-44, 32, 0), (44, 32, 0)]:
    o("wall", x, z, r)
for x, z, r in [(-6, -40, 0), (6, -26, 0), (-7, -14, 0), (7, 11, 0), (-30, 4, 90), (30, 4, 90), (-6, 52, 0), (6, 30, 0), (-22, -2, 40), (22, -2, -40)]:
    o("cover", x, z, r)
for x, z in [(-20, -56), (20, -56), (-34, 36), (34, 36), (-20, 8), (20, 8)]:
    o("crates", x, z, 10); o("barrels", x + 4, z - 3, 0)
finish(m, [("rock", 70, lambda x, z: math.hypot(x, z) > 62 and abs(x) + abs(z) > 80)])
