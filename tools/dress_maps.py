#!/usr/bin/env python3
"""Adds scenery (trees, bushes, trucks, barrels, crates, telegraph poles) to every map,
keeping clear of posts, vehicle bays, roads, structures and mission locations.
Safe to run again: earlier scenery is replaced."""
import glob, json, math, random

mission_spots = {}
for m in [m for act in sorted(glob.glob("campaigns/act*.json")) for m in json.load(open(act))["missions"]]:
    s = mission_spots.setdefault(m["map"], [])
    for o in m["objectives"]:
        s += o.get("points", []) + ([o["at"]] if "at" in o else []) + [t["at"] for t in o.get("targets", [])]

def on_road(m, x, z):
    if "roads" not in m:
        return abs(x) < 7 or (abs(z - x * 0.32) < 6 and abs(x) < 80)
    for x1, z1, x2, z2, w in m["roads"]:
        dx, dz = x2 - x1, z2 - z1
        t = max(0, min(1, ((x - x1) * dx + (z - z1) * dz) / (dx * dx + dz * dz)))
        if math.hypot(x - x1 - t * dx, z - z1 - t * dz) < w + 1.5:
            return True
    return False

def clear(m, x, z, room):
    if on_road(m, x, z):
        return False
    for p in m["posts"]:
        if math.hypot(x - p["pos"][0], z - p["pos"][1]) < 15: return False
    for v in m["vehicles"]:
        p = m["posts"][v["post"]]["pos"]
        if math.hypot(x - p[0] - v["offset"][0], z - p[1] - v["offset"][1]) < 8: return False
    for s in mission_spots.get(m["id"], []):
        if math.hypot(x - s[0], z - s[1]) < 7: return False
    for o in m["objects"]:
        big = {"block": 15, "rail": 0, "lake": o.get("radius", 20), "shrine": 9, "sanctuary": 8, "temple": 8, "hanok": 8, "gate": 14, "pad": 7, "colossus": 5, "obelisk": 3}
        need = big.get(o["type"], 2.0)
        if o["type"] == "rail":
            if abs(z - o["pos"][1]) < 6: return False
        elif math.hypot(x - o["pos"][0], z - o["pos"][1]) < need + room:
            return False
    return True

for name in ("kaesong", "paektu", "pyongyang"):
    m = json.load(open(f"maps/{name}.json"))
    m["objects"] = [o for o in m["objects"] if not o.get("dress")]
    random.seed(name)
    def add(kind, x, z, **k):
        m["objects"].append(dict(type=kind, pos=[round(x, 1), round(z, 1)], rot=k.pop("rot", random.randint(0, 359)), dress=True, **k))
    def scatter(kind, count, room, where=lambda x, z: True):
        n = tries = 0
        while n < count and tries < 5000:
            tries += 1
            x, z = random.uniform(-106, 106), random.uniform(-106, 106)
            if where(x, z) and clear(m, x, z, room):
                add(kind, x, z); n += 1
    snow = name == "paektu"
    city = name == "pyongyang"
    scatter("truck", 4, 4, lambda x, z: abs(x) < 70)
    scatter("barrels", 9, 2)
    scatter("crates", 9, 2)
    scatter("tree", 0 if snow else (22 if city else 34), 3)
    scatter("bush", 30 if snow else (30 if city else 90), 1, lambda x, z: not city or abs(x) > 40)
    # a telegraph line beside the main road, wired pole to pole
    x = 10.5 if not city else 11.5
    last = None
    for z in range(-70, 71, 20):
        if name == "paektu" and abs(z) < 30:
            last = None
            continue
        if all(math.hypot(x - o["pos"][0], z - o["pos"][1]) > 4 for o in m["objects"] if o["type"] in ("cover", "gate", "banner", "poster")) \
                and all(math.hypot(x - s[0], z - s[1]) > 6 for s in mission_spots.get(name, [])):
            extra = {"wire_to": last} if last else {}
            add("pole", x, z, rot=0, **extra)
            last = [x, z]
        else:
            last = None
    json.dump(m, open(f"maps/{name}.json", "w"), ensure_ascii=False, indent=0)
    print(name, sum(1 for o in m["objects"] if o.get("dress")), "scenery objects")
