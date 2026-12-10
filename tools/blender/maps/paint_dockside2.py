# 항만 창고 (remake, 120 x 104 m): quay street along the water, container yard in the middle, a warehouse with a
# mezzanine over site A, a harbour office over site B, a gate house over the yard, a drain tunnel past the yard.
# Written in metres (x east, y south); houses have 0.5 m walls.   python3 maps/paint_dockside2.py
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_house import Floor
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../game/assets/maps/dockside2.json")
W, H = 120.0, 104.0
F1, C1, F2, C2 = 0.0, 3.0, 3.4, 6.4
S = []
def sky(kind, x0, y0, x1, y1, z=0.0): S.append([kind, x0, y0, x1, y1, z, None])
def g(kind, *cells):                                    # rectangles in 2 m cells (the layout sketch)
    for (x0, y0, x1, y1) in cells: sky(kind, x0 * 2, y0 * 2, x1 * 2, y1 * 2)
sky("water", 0, 94, 120, 104, -0.8)
g("street", (10, 47, 13, 51), (35, 47, 38, 51))                                      # piers
g("att", (1, 35, 8, 43)); g("def", (26, 1, 38, 5))
g("siteA", (8, 7, 22, 17)); g("siteB", (42, 30, 56, 41))
g("street", (1, 43, 59, 47))                                                         # quay street (B long)
g("street", (1, 17, 4, 35), (1, 10, 4, 17), (4, 10, 8, 13))                          # west road -> A west gate (A long)
g("street", (4, 2, 26, 5), (38, 2, 57, 5), (12, 5, 15, 7))                           # north road, down into A
g("street", (54, 5, 57, 30))                                                         # east road -> B north-east gate
g("street", (30, 5, 34, 17)); g("plaza", (26, 17, 40, 29))                           # top mid -> container yard
g("street", (22, 10, 30, 13))                                                        # A east gate <-> top mid
g("street", (40, 22, 46, 25), (43, 25, 46, 30))                                      # yard -> B north-west gate
g("street", (4, 32, 42, 35), (31, 29, 35, 32))                                       # cross street -> B west gate; yard <-> cross street
g("street", (18, 35, 21, 43), (36, 35, 39, 43), (47, 41, 51, 43))                    # quay links, B south gate
sky("plaza", 16, 14, 22, 20, 1.2); sky("plaza", 106, 76, 112, 82, 1.2)               # raised corners in the sites
ramps = [[22, 16, 25, 18, 0.0, 1.2, "w", None], [103, 78, 106, 80, 0.0, 1.2, "e", None]]
openings = []; buildings = []; kit = []
# ---------------- drain tunnel: A east lane <-> cross street, past the yard (z -3)
S.append(["tunnel", 49, 30, 52, 66.5, -3.0, -0.5])
ramps += [[49, 23, 52, 30, -3.0, 0.0, "n", None], [52, 64, 59, 66.5, -3.0, 0.0, "e", None]]
# ---------------- warehouse (between the attackers and A): low under the mezzanine, double height in the hall
h1 = Floor(F1, C1).open(12.5, 34.5, 47.5, 44)
h1.open(8, 48, 12.5, 51)                                 # west passage from the west road
h1.open(47.5, 52, 52, 55)                                # east passage into the container yard
hh = Floor(F1, C2).open(12.5, 44, 47.5, 63.5).wall(45.5, 44, 47.5, 51)
h2 = Floor(F2, C2).open(12.5, 34.5, 47.5, 44)            # mezzanine (open edge over the hall)
ramps.append([45.5, 44, 47.5, 51, F1, F2, "n", 3.0])
openings += [[28, 34, 31, 34.5, 0, 2.6, "door"],                    # north door into the A yard
             [22, 63.5, 26, 64, 0, 2.6, "door"],                    # south door onto the cross street
             [38, 63.5, 40, 64, 0.9, 2.7, "vault"],                 # low window onto the cross street
             [18, 34, 21, 34.5, F2 + 1.0, F2 + 2.3, "window"],      # mezzanine: into the A site
             [36, 34, 39, 34.5, F2 + 1.0, F2 + 2.3, "window"]]
buildings.append([12, 34, 48, 64, C2 + 0.8, 3])
kit += [["pallet_rack", 20, 50, F1, 0], ["pallet_rack", 20, 56, F1, 0], ["pallet_rack", 32, 50, F1, 0], ["pallets", 34, 58, F1, 90], ["crate", 15, 61, F1, 0],
        ["drums", 42, 60, F1, 0], ["crate", 30, 40, F1, 0], ["shelf_long", 16, 35.2, F1, 0], ["lockers", 44, 35.2, F1, 0],
        ["desk_office", 26, 37, F2, 0], ["shelf_long", 42, 35.2, F2, 0], ["crate", 14, 42, F2, 0]]
# ---------------- harbour office (north of B)
o1 = Floor(F1, C1).open(92.5, 44.5, 107.5, 59.5).wall(92.5, 45.5, 94.5, 51.5)
o2 = Floor(F2, C2).open(92.5, 44.5, 107.5, 59.5)
ramps.append([92.5, 45.5, 94.5, 51.5, F1, F2, "s", 3.0])
openings += [[92, 54, 92.5, 56, 0, 2.3, "door"],                    # west door onto the lane
             [107.5, 46.5, 108, 48.5, 0, 2.3, "door"],              # east door onto the east road
             [107.5, 54.5, 108, 56.5, 0.9, 2.7, "vault"],           # low window onto the east road
             [98, 59.5, 101, 60, F2 + 1.0, F2 + 2.3, "window"],     # upstairs: into the B site
             [102, 59.5, 104, 60, 1.0, 2.3, "window"]]              # downstairs: into the B site
buildings.append([92, 44, 108, 60, C2 + 0.8, 4])
kit += [["desk_office", 100, 47, F1, 0], ["lockers", 106.8, 51, F1, 270], ["shelf_long", 99, 45.2, F1, 0],
        ["desk_office", 104, 50, F2, 90], ["shelf_long", 100, 45.2, F2, 0], ["crate", 96, 58, F2, 0]]
# ---------------- gate house (defenders, over the container yard)
w1 = Floor(F1, C1).open(68.5, 24.5, 79.5, 33.5).wall(70.5, 24.5, 76.5, 26.5)
w2 = Floor(F2, C2).open(68.5, 24.5, 79.5, 33.5)
ramps.append([70.5, 24.5, 76.5, 26.5, F1, F2, "e", 3.0])
openings += [[68, 29, 68.5, 31, 0, 2.3, "door"],                    # west door onto top mid
             [76.5, 33.5, 78.5, 34, 0.9, 2.7, "vault"],             # low window into the yard
             [70.5, 33.5, 73.5, 34, F2 + 1.0, F2 + 2.3, "window"]]  # upstairs: over the yard
buildings.append([68, 24, 80, 34, C2 + 0.8, 5])
kit += [["lockers", 79, 30, F1, 270], ["crate", 70, 32.5, F1, 0], ["desk_office", 74, 30, F2, 0], ["shelf_long", 75, 33, F2, 0]]
for fl in (h1, hh, h2, o1, o2, w1, w2): S += fl.rects()
# ---------------- cover in the open: [x, y, w, d, h, kind]
blocks = [
    [26, 18, 2.2, 1.1, 1.1, "crate"], [36, 28, 1.1, 2.2, 1.1, "crate"], [22, 26, 1.1, 1.1, 2.2, "crate"], [36, 16, 6.0, 2.6, 2.6, "cont1"], [40, 22, 1.1, 1.1, 1.1, "crate"],   # A
    [90, 64, 2.6, 6.0, 2.6, "cont0"], [100, 64, 1.1, 2.2, 1.1, "crate"], [104, 72, 2.2, 1.1, 1.1, "crate"], [92, 76, 1.1, 1.1, 2.2, "crate"], [86, 78, 6.0, 2.6, 2.6, "cont3"],  # B
    [56, 38, 6.0, 2.6, 2.6, "cont2"], [56, 40.6, 6.0, 2.6, 2.6, "cont0"], [66, 46, 2.6, 6.0, 2.6, "cont1"], [72, 40, 6.0, 2.6, 2.6, "cont3"], [60, 52, 6.0, 2.6, 2.6, "cont0"],    # yard
    [70, 54, 1.1, 2.2, 1.1, "crate"], [76, 48, 1.1, 1.1, 1.1, "crate"], [54, 46, 1.1, 1.1, 1.1, "crate"],
    [24, 88, 6.0, 2.6, 2.6, "cont2"], [46, 90, 2.2, 1.1, 1.1, "crate"], [60, 87, 6.0, 2.6, 2.6, "cont1"], [84, 90, 6.0, 2.6, 2.6, "cont3"], [106, 88, 1.1, 2.2, 1.1, "crate"],   # quay
    [4, 50, 1.1, 2.2, 1.1, "crate"], [5, 28, 2.2, 1.1, 1.1, "crate"], [30, 66, 1.1, 1.1, 1.1, "crate"], [62, 68, 2.2, 1.1, 1.1, "crate"],                                      # west road, cross street
    [62, 20, 1.1, 2.2, 1.1, "crate"], [110, 30, 2.2, 1.1, 1.1, "crate"], [88, 46, 1.1, 1.1, 1.1, "crate"], [40, 6, 2.2, 1.1, 1.1, "crate"], [90, 6, 2.2, 1.1, 1.1, "crate"],     # top mid, east road, north road
]
plan = {"name": "dockside2", "theme": "harbor", "mode": "bomb", "W": W, "H": H,
        "_note": "written by tools/blender/maps/paint_dockside2.py (metres; x east, y south). openings: [x0,y0,x1,y1,z_bottom,z_top,kind]; buildings: [x0,y0,x1,y1,top,look]; kit: [mapkit id, x, y, floor z, yaw]",
        "buildings": buildings, "spaces": S, "ramps": ramps, "blocks": blocks, "openings": openings, "kit": kit, "props": [], "auto_routes": False,
        "att_spawns": [[6, 74], [10, 76], [6, 78], [10, 80], [8, 83]], "def_spawns": [[58, 6], [62, 5], [66, 6], [70, 5], [64, 7.5]],
        "ffa_spawns": [[8, 78], [64, 6], [30, 24], [98, 70], [66, 44], [5, 40], [111, 30], [40, 90], [100, 90], [20, 6], [100, 6], [60, 67]],
        "siteA": [[16, 14], [44, 14], [44, 34], [16, 34]], "siteB": [[84, 60], [112, 60], [112, 82], [84, 82]],
        "posts": {"A": [[19.5, 35.6, F2, 30, 24]], "B": [[99.5, 58.5, F2, 98, 71]]},
        "plantA": [31, 24, 10, 9], "plantB": [98, 71, 10, 9], "mid": [66, 44]}
json.dump(plan, open(OUT, "w"))
print("wrote", OUT, len(S), "spaces")
