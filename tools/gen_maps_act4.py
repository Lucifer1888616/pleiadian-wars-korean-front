"""The Act IV battlefields: the Obsidian Metropolis, the Harbor of the Abyss,
the enclosure facility, the Black Cube chapel and the Hollow Mountain.
Imported by gen_maps.py."""
import math
from gen_maps_act2 import builder, finish, vehicles


def posts(names, far, wide, step=6):
    spots = [(0, -far), (-wide, -step), (0, 0), (wide, step), (0, far)]
    return [{"name": n, "pos": list(p), "owner": o} for n, p, o in zip(names, spots, [0, -1, -1, -1, 1])]


def supplies(o, spots):
    for x, z in spots:
        o("crates", x, z, 15)
        o("barrels", x + 4, z + 3, 0)


def cover(o, spots):
    for x, z, r in spots:
        o("cover", x, z, r)


big_cover = [(-8, -46, 0), (9, -30, 0), (-9, -14, 90), (10, 16, 90), (-7, 34, 0), (8, 48, 0), (-42, -16, 40), (42, 18, 40),
             (-64, 10, 0), (64, -10, 0), (-24, -50, 30), (26, 48, -30), (-28, 8, 90), (28, -8, 90)]
small_cover = [(-6, -42, 0), (7, -28, 0), (-8, -13, 90), (8, 13, 90), (-7, 28, 0), (6, 44, 0), (-28, -10, 40), (28, 10, 40),
               (-22, 22, 0), (22, -22, 0)]

# ---------------------------------------------------- the Obsidian Metropolis
m = {"id": "metropolis", "name": "The Obsidian Metropolis", "size": 240,
     "description": "A southern capital remade with Martian engineering: black towers, violet pylons and broad wet avenues.",
     "theme": {"sky_top": "#140c2c", "sky_horizon": "#6c4488", "ground": "#585464", "road": "#3c3848", "high": "#343044",
               "plain": "#2c2838", "fog": "#4c3868", "sun": "#d8c0ff", "ambient": "#8878b0", "snow": False, "layers": ["paving", "dirt"],
               "block_color": "#4c4458", "flag": "#4c2c8c"},
     "roads": [[0, -110, 0, 110, 9], [-110, 0, 110, 0, 7], [-58, -100, -58, 100, 4], [58, -100, 58, 100, 4]],
     "posts": posts(["Northern Gate", "Ministry of Signals", "Violet Square", "Covenant Tower", "Southern Terminus"], 92, 58),
     "vehicles": vehicles([("hover", 1, -12, 10), ("turret", 2, 13, 4), ("hover", 3, 12, -10)]), "objects": []}
o = builder(m)
for sx in (-1, 1):
    for x, z, h in [(30, -62, 24), (30, -32, 18), (30, 36, 26), (30, 66, 16), (88, -46, 30), (88, 44, 22)]:
        o("block", sx * x, z, 90 * -sx, w=18, h=h, d=10)
for x, z in [(-90, -12), (90, 12), (-34, -92), (34, 92), (-44, 62), (44, -62)]:
    o("spire", x, z)
for z in (-70, -46, -22, 22, 46, 70):
    for x in (-13, 13):
        o("pylon", x, z)
for x, z, side in [(-10, -80, 0), (10, -80, 0), (-10, 80, 1), (10, 80, 1)]:
    o("banner", x, z, side=side)
o("radar", -38, -104); o("radar", 38, 104)
cover(o, big_cover)
supplies(o, [(-18, -56), (16, -40), (-20, 38), (18, 58), (-72, 18), (68, -20)])
finish(m, [("rock", 16, lambda x, z: abs(x) > 98)])

# ---------------------------------------------------- the Harbor of the Abyss
m = {"id": "abyss", "name": "Incheon — Harbor of the Abyss", "size": 240,
     "description": "Black docks on a night sea where the Empire's amphibious craft put ashore.",
     "theme": {"sky_top": "#08141c", "sky_horizon": "#28525c", "ground": "#585c58", "road": "#44484c", "high": "#34443c",
               "plain": "#28342c", "fog": "#1c3840", "sun": "#b8e0d8", "ambient": "#6c94a0", "snow": False, "layers": ["paving", "dirt"], "flag": ""},
     # the sea to the west, with two quays reaching into it
     "water": [[-120, -72, -40, -39], [-120, -21, -40, 21], [-120, 39, -40, 72], [-120, -39, -92, -21], [-120, 21, -92, 39]],
     "roads": [[0, -110, 0, 110, 8], [-88, -30, 40, -30, 4], [-88, 30, 40, 30, 4], [0, 0, 70, 0, 5]],
     "posts": [{"name": "North Depot", "pos": [0, -92], "owner": 0},
               {"name": "Black Quay", "pos": [-66, -30], "owner": -1},
               {"name": "Customs Hall", "pos": [-6, 0], "owner": -1},
               {"name": "Tank Farm", "pos": [58, 8], "owner": -1},
               {"name": "Southern Yards", "pos": [0, 92], "owner": 1}],
     "vehicles": vehicles([("hover", 1, -14, 4), ("turret", 2, 12, 6), ("hover", 3, 12, -10)]), "objects": []}
o = builder(m)
o("ship", -70, 0, 0); o("ship", -76, 56, 90); o("ship", -78, -56, 90)
o("crane", -86, -36); o("crane", -86, 36)
for x, z, r in [(-26, -54, 90), (-26, 54, 90), (30, -52, 0), (30, 52, 0), (-26, -16, 90), (-26, 16, 90), (84, -30, 90), (84, 40, 90)]:
    o("block", x, z, r, w=16, h=7, d=9)
for x, z in [(68, -16), (76, -8), (70, 28), (80, 22)]:
    o("lab", x, z)
for x, z in [(-48, -34), (-48, 34), (16, -18), (16, 18)]:
    o("pylon", x, z)
o("radar", 44, -104); o("radar", -30, 100)
cover(o, [(-8, -46, 0), (9, -30, 0), (-9, -16, 90), (10, 16, 90), (-7, 34, 0), (8, 48, 0), (-52, -26, 90), (-52, 34, 90),
          (-66, -23, 90), (-78, 34, 90), (30, 4, 90), (44, -8, 90), (0, -66, 0), (0, 66, 0)])
supplies(o, [(-52, -36), (-62, 33), (36, -20), (40, 20), (-16, 40), (18, -58)])
finish(m, [("rock", 30, lambda x, z: x > 92)])

# ------------------------------------------------------ the enclosure facility
m = {"id": "facility", "name": "The Enclosure Facility", "size": 170,
     "description": "An abandoned Mantid laboratory and the chamber of incarnation behind it: rows of vessels and patient machines. Infantry and heroes only.",
     "theme": {"sky_top": "#0a1418", "sky_horizon": "#1c3438", "ground": "#5c686c", "road": "#48707c", "high": "#2c3438",
               "plain": "#20282c", "fog": "#1c3438", "sun": "#d0f0e8", "ambient": "#88a8b0", "snow": False, "cavern": True, "layers": ["paving", "dirt"]},
     "roads": [[0, -70, 0, 70, 5], [-40, -6, 0, 0, 4], [40, 6, 0, 0, 4]],
     "posts": posts(["Entry Lock", "Specimen Hall", "Control Gallery", "Vessel Vault", "Warden's Door"], 62, 40),
     "vehicles": [], "objects": []}
o = builder(m)
for x in (-58, -24, 24, 58):
    for z in (-34, -18, 18, 34):
        o("vat", x, z, 90)
for x, z, r in [(-12, -20, 30), (12, 20, -150), (-50, 8, 90), (50, -8, -90), (-10, 38, 150), (10, -38, -30)]:
    o("console", x, z, r)
o("lab", -42, -46); o("lab", 42, 46); o("lab", 44, -44); o("lab", -44, 44)
for x, z, r in [(-24, -48, 0), (24, 48, 0), (-24, 48, 0), (24, -48, 0), (-58, -8, 90), (58, 8, 90), (-14, -4, 90), (14, 4, 90)]:
    o("wall", x, z, r)
for x, z in [(-36, 58), (36, -58), (-64, 30), (64, -30)]:
    o("spire", x, z)
cover(o, small_cover)
supplies(o, [(-18, -56), (14, 52), (-48, -28), (48, 26)])
finish(m, [("rock", 50, lambda x, z: math.hypot(x, z) > 64 and abs(x) + abs(z) > 84)])

# ------------------------------------------------------ the Black Cube chapel
m = {"id": "chapel", "name": "The Black Cube Chapel", "size": 170,
     "description": "An Obsidian sanctuary around a lesser cube that opens toward Mars. Infantry and heroes only.",
     "theme": {"sky_top": "#08040c", "sky_horizon": "#201028", "ground": "#443c4c", "road": "#642434", "high": "#1c1420",
               "plain": "#140c18", "fog": "#24102c", "sun": "#e0b0ff", "ambient": "#8c70a8", "snow": False, "cavern": True, "layers": ["paving", "dirt"]},
     "water": [[-60, 22, -34, 27], [-26, 22, -5, 27], [5, 22, 26, 27], [34, 22, 60, 27]],
     "roads": [[0, -70, 0, 70, 5], [-40, -6, 0, 0, 4], [40, 6, 0, 0, 4]],
     "posts": posts(["Pilgrim Stair", "Hall of Faces", "The Nave", "Archive of the Six", "Priests' Gate"], 62, 40),
     "vehicles": [], "objects": []}
o = builder(m)
o("bridge", -30, 24.5, 0, w=8, length=8); o("bridge", 0, 24.5, 0, w=10, length=8); o("bridge", 30, 24.5, 0, w=8, length=8)
o("cube", 0, 40)
for x in (-14, 14):
    for z in (-44, -30, -16, 14, 36, 50):
        o("spire", x, z, h=7)
for x in (-58, 58):
    for z in (-24, 0, 18, 40):
        o("spire", x, z, h=9)
for x, z, r in [(-28, -28, 90), (28, -28, 90), (-28, 44, 90), (28, 44, 90), (-46, -20, 0), (46, -20, 0), (-46, 34, 0), (46, 34, 0),
                (-42, -44, 0), (42, -44, 0)]:
    o("wall", x, z, r)
for x, z in [(-24, -2), (24, -2), (-9, 8), (9, -8)]:
    o("pylon", x, z)
cover(o, small_cover)
supplies(o, [(-20, -56), (20, -56), (-36, 38), (36, 38), (-20, 10), (20, 10)])
finish(m, [("rock", 50, lambda x, z: math.hypot(x, z) > 64 and abs(x) + abs(z) > 84)])

# ------------------------------------------------------- the Hollow Mountain
m = {"id": "hollow", "name": "The Hollow Mountain", "size": 240,
     "description": "A Martian city built inside a mountain: canals, black towers and engines that have not stopped in an age.",
     "theme": {"sky_top": "#0c0808", "sky_horizon": "#2c1c1c", "ground": "#584c4c", "road": "#6c342c", "high": "#2c2020",
               "plain": "#1c1414", "fog": "#30181c", "sun": "#ffc8a0", "ambient": "#a88c90", "snow": False, "cavern": True, "layers": ["paving", "dirt"],
               "block_color": "#54444c", "flag": ""},
     "water": [[-120, -35, -66, -27], [-50, -35, -8, -27], [8, -35, 50, -27], [66, -35, 120, -27],
               [-120, 27, -66, 35], [-50, 27, -8, 35], [8, 27, 50, 35], [66, 27, 120, 35]],
     "roads": [[0, -110, 0, 110, 8], [-58, -92, -58, 92, 5], [58, -92, 58, 92, 5], [-70, 0, 70, 0, 4]],
     "posts": posts(["Mountain Door", "Engine Ward", "The Great Cistern", "Legion Quarter", "Imperial Stair"], 92, 58, 8),
     "vehicles": vehicles([("hover", 1, -12, 8), ("turret", 2, 12, 4), ("hover", 3, 12, -8)]), "objects": []}
o = builder(m)
for x in (-58, 0, 58):
    for z in (-31, 31):
        o("bridge", x, z, 0, w=16 if x == 0 else 14, length=11)
for sx in (-1, 1):
    for x, z, h in [(30, -64, 18), (30, 64, 14), (90, -60, 22), (90, 62, 16), (30, -12, 12), (30, 16, 20)]:
        o("block", sx * x, z, 90 * -sx, w=16, h=h, d=10)
for x, z in [(-90, -10), (90, 10), (-34, -96), (34, 96), (-84, 52), (84, -52)]:
    o("spire", x, z, h=26)
for x, z in [(-16, -10), (16, 10), (-44, -52), (44, 52), (-44, 52), (44, -52)]:
    o("pylon", x, z)
o("cube", -90, 0); o("cube", 90, -2)
cover(o, big_cover)
supplies(o, [(-18, -56), (16, -44), (-20, 44), (18, 58), (-74, 14), (70, -16)])
finish(m, [("rock", 60, lambda x, z: abs(x) > 96 or abs(z) > 100)])
