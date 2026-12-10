# 연구 시설 (remake, 120 x 104 m): reactor yard A / loading dock B, a roofed atrium in the middle with a bridge on the upper
# floor, two lab wings (ground + upper rooms) between the attackers and the sites, outer roads west and east.
# Written in metres (x east, y south); houses have 0.5 m walls.   python3 maps/paint_facility2.py
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_house import Floor
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../game/assets/maps/facility2.json")
W, H = 120.0, 104.0
F1, C1, F2, C2 = 0.0, 3.0, 3.4, 6.4
S = []
def sky(kind, x0, y0, x1, y1, z=0.0): S.append([kind, x0, y0, x1, y1, z, None])
sky("att", 44, 86, 76, 100); sky("def", 48, 2, 72, 10)
sky("siteA", 12, 20, 40, 44); sky("siteB", 80, 20, 108, 44)
sky("street", 4, 10, 116, 16)                                                # north road
sky("street", 20, 16, 24, 20); sky("street", 96, 16, 100, 20)                # down into the sites
sky("street", 58, 16, 62, 30)                                                # top mid -> atrium north door
sky("street", 4, 16, 9, 86); sky("street", 9, 30, 12, 34)                    # west road -> A west gate
sky("street", 111, 16, 116, 86); sky("street", 108, 30, 111, 34)             # east road -> B east gate
sky("street", 4, 80, 116, 86)                                                # south cross street (attackers' side)
sky("street", 57, 62, 63, 80)                                                # mid approach -> atrium south door
sky("street", 40, 36, 44, 40); sky("street", 76, 36, 80, 40)                 # A / B <-> atrium side doors
sky("plaza", 14, 22, 22, 30, 1.2); sky("plaza", 98, 22, 106, 30, 1.2)        # reactor platform, dock platform
ramps = [[22, 25, 25, 27, 0.0, 1.2, "w", None], [95, 25, 98, 27, 0.0, 1.2, "e", None]]
openings = []; buildings = []; kit = []; floors = []
# ---------------- atrium: double height, a bridge across on the upper floor (reached from the lab wings)
floors += [Floor(F1, C2).open(44.5, 30.5, 75.5, 44), Floor(F1, C2).open(44.5, 48, 75.5, 61.5),
           Floor(F1, C1).open(44.5, 44, 75.5, 48), Floor(F2, C2).open(44.5, 44, 75.5, 48)]
openings += [[58, 30, 62, 30.5, 0, 2.6, "door"], [58, 61.5, 62, 62, 0, 2.6, "door"],
             [44, 36.5, 44.5, 39.5, 0, 2.6, "door"], [75.5, 36.5, 76, 39.5, 0, 2.6, "door"]]
buildings.append([44, 30, 76, 62, C2 + 0.8, 2])
kit += [["conc_block", 54, 37, F1, 0], ["conc_block", 66, 40, F1, 90], ["crate", 60, 52, F1, 0], ["crate", 61.2, 52, F1, 0], ["pallets", 50, 56, F1, 0],
        ["sandbags", 68, 55, F1, 0], ["desk_office", 48, 33, F1, 0], ["lockers", 74.8, 52, F1, 270], ["crate", 60, 46, F2, 0]]
# ---------------- lab wings (mirror images): ground floor + upper floor, stairs at the outer wall
def wing(x0, x1, mirror, look):
    def X(a, b):                                          # a span measured from the outer (west) wall, mirrored for the east wing
        return (x0 + a, x0 + b) if not mirror else (x1 - b, x1 - a)
    def R(a0, y0, a1, y1): xa, xb = X(a0, a1); return (xa, y0, xb, y1)
    l1 = Floor(F1, C1).open(*R(0.5, 44.5, 27.5, 75.5)).wall(*R(0.5, 50, 2.5, 56))
    l1.wall(*R(2.5, 58, 27.5, 58.5)).open(*R(14, 58, 16, 58.5))            # partition + doorway
    l1.open(*R(12, 75.5, 15, 80))                                          # south passage onto the cross street
    l2 = Floor(F2, C2).open(*R(0.5, 44.5, 27.5, 75.5))
    l2.wall(*R(4, 52, 27.5, 52.5)).open(*R(14, 52, 16, 52.5))
    ramps.append(list(R(0.5, 50, 2.5, 56)) + [F1, F2, "s", 3.0])
    def O(a0, y0, a1, y1, zb, zt, k): xa, xb = X(a0, a1); openings.append([xa, y0, xb, y1, zb, zt, k])
    O(4, 44, 6, 44.5, 0, 2.3, "door")                                      # north door into the site
    O(20, 44, 22, 44.5, 0.9, 2.7, "vault")                                 # low window into the site
    O(10, 44, 13, 44.5, F2 + 1.0, F2 + 2.3, "window")                      # upstairs: over the site
    O(27.5, 45, 28.5, 47, F2, F2 + 2.3, "door")                            # upstairs: onto the atrium bridge
    O(27.5, 54, 28.5, 56, 0, 2.3, "door")                                  # ground floor: into the atrium
    buildings.append([x0, 44, x1, 76, C2 + 0.8, look])
    def K(i, a, y, z, yaw): kit.append([i, X(a, a)[0], y, z, yaw])
    K("shelf_long", 10, 45.2, F1, 0); K("desk_office", 20, 50, F1, 0); K("lockers", 26.8, 54, F1, 270 if not mirror else 90); K("crate", 8, 70, F1, 0)
    K("shelf_tall", 22, 74.8, F1, 0); K("desk_school", 8, 64, F1, 0); K("desk_office", 20, 48, F2, 0); K("shelf_long", 18, 74.8, F2, 0); K("crate", 24, 62, F2, 0)
    floors.extend([l1, l2])
wing(16, 44, False, 0); wing(76, 104, True, 1)
for fl in floors: S += fl.rects()
# ---------------- cover in the open: [x, y, w, d, h, kind]
blocks = [
    [26, 36, 2.2, 1.1, 1.1, "crate"], [34, 26, 1.1, 2.2, 1.1, "crate"], [18, 38, 1.1, 1.1, 2.2, "crate"], [30, 22, 6.0, 2.6, 2.6, "cont1"], [36, 40, 1.1, 1.1, 1.1, "crate"],     # A
    [92, 36, 2.2, 1.1, 1.1, "crate"], [85, 26, 1.1, 2.2, 1.1, "crate"], [101, 38, 1.1, 1.1, 2.2, "crate"], [84, 22, 6.0, 2.6, 2.6, "cont0"], [83, 40, 1.1, 1.1, 1.1, "crate"],   # B
    [30, 12, 2.2, 1.1, 1.1, "crate"], [88, 12, 2.2, 1.1, 1.1, "crate"], [59.5, 22, 1.1, 2.2, 1.1, "crate"],                                                                     # north road, top mid
    [6, 44, 1.1, 2.2, 1.1, "crate"], [5, 66, 2.2, 1.1, 1.1, "crate"], [113, 44, 1.1, 2.2, 1.1, "crate"], [112, 66, 2.2, 1.1, 1.1, "crate"],                                     # outer roads
    [22, 82, 2.2, 1.1, 1.1, "crate"], [38, 83, 1.1, 2.2, 1.1, "crate"], [80, 83, 1.1, 2.2, 1.1, "crate"], [96, 82, 2.2, 1.1, 1.1, "crate"], [59.5, 70, 1.1, 2.2, 1.1, "crate"],   # cross street, mid approach
]
plan = {"name": "facility2", "theme": "lab", "mode": "bomb", "W": W, "H": H,
        "_note": "written by tools/blender/maps/paint_facility2.py (metres; x east, y south). openings: [x0,y0,x1,y1,z_bottom,z_top,kind]; buildings: [x0,y0,x1,y1,top,look]; kit: [mapkit id, x, y, floor z, yaw]",
        "buildings": buildings, "spaces": S, "ramps": ramps, "blocks": blocks, "openings": openings, "kit": kit, "props": [], "auto_routes": False,
        "att_spawns": [[52, 92], [56, 94], [60, 92], [64, 94], [68, 92]], "def_spawns": [[52, 6], [56, 5], [60, 6], [64, 5], [68, 6]],
        "ffa_spawns": [[60, 94], [60, 6], [28, 34], [92, 34], [60, 40], [6, 50], [113, 50], [20, 83], [100, 83], [20, 12], [100, 12], [60, 56]],
        "siteA": [[12, 20], [40, 20], [40, 44], [12, 44]], "siteB": [[80, 20], [108, 20], [108, 44], [80, 44]],
        "posts": {"A": [[27.5, 45.6, F2, 28, 33]], "B": [[92.5, 45.6, F2, 92, 33]]},
        "plantA": [29, 33, 10, 9], "plantB": [91, 33, 10, 9], "mid": [60, 40]}
json.dump(plan, open(OUT, "w"))
print("wrote", OUT, len(S), "spaces")
