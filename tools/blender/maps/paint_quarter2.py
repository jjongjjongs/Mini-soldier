# 쿼터 (remake, 112 x 100 m): three lanes (A long / mid / B long) with cross links, a well yard + bent lane + underpass
# between the sites, and three houses with real rooms (apartments, market hall, watch house).
# Written in metres (x east, y south); houses have 0.5 m walls.   python3 maps/paint_quarter2.py
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_house import Floor
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../game/assets/maps/quarter2.json")
W, H = 112.0, 100.0
F1, C1, F2, C2 = 0.0, 3.0, 3.4, 6.4
S = []            # spaces
def sky(kind, x0, y0, x1, y1, z=0.0): S.append([kind, x0, y0, x1, y1, z, None])
def g(kind, *cells):                                    # rectangles given in 2 m cells (the layout sketch)
    for (x0, y0, x1, y1) in cells: sky(kind, x0 * 2, y0 * 2, x1 * 2, y1 * 2)
g("att", (21, 44, 35, 48)); g("def", (22, 1, 34, 5))
g("siteA", (5, 8, 17, 18)); g("siteB", (39, 9, 51, 19))
g("street", (2, 44, 21, 47), (35, 44, 54, 47))                                                   # south street
g("street", (2, 32, 5, 44), (2, 29, 8, 32), (5, 21, 8, 32), (2, 21, 8, 24), (2, 11, 4, 24), (4, 12, 5, 15))   # A long -> west gate
g("street", (51, 33, 54, 44), (46, 30, 54, 33), (46, 19, 49, 30))                                # B long -> south gate
g("street", (26, 36, 30, 44), (23, 28, 27, 37))                                                  # mid street
g("plaza", (23, 20, 33, 28))                                                                     # mid square
g("street", (5, 37, 26, 40), (30, 37, 51, 40))                                                   # lower cross street
g("street", (12, 18, 15, 37))                                                                    # A alley -> south gate
g("street", (15, 27, 23, 30))                                                                    # side lane: alley <-> square
g("street", (7, 2, 22, 5), (34, 2, 49, 5), (8, 5, 11, 8), (45, 5, 48, 9))                        # north street, down into the sites
g("street", (29, 5, 33, 20))                                                                     # top mid
g("street", (17, 13, 22, 16), (28, 14, 29, 16)); g("plaza", (22, 12, 28, 18))                    # A door -> well yard -> gate onto top mid
g("street", (33, 8, 38, 11), (35, 11, 38, 16), (38, 13, 39, 16))                                 # bent lane -> B door
# raised corners in the sites (1.2 m: a jump up)
sky("plaza", 28, 16, 34, 22, 1.2); sky("plaza", 78, 18, 84, 24, 1.2)
ramps = [[25, 18, 28, 20, 0.0, 1.2, "e", None], [84, 20, 87, 22, 0.0, 1.2, "w", None]]; openings = []; buildings = []; kit = []
# ---------------- underpass: well yard <-> top mid <-> bent lane (z -3), open stair pits at the three ends
S.append(["tunnel", 46, 36, 73, 39, -3.0, -0.5])
ramps += [[46, 29, 49, 36, -3.0, 0.0, "n", None], [60, 29, 63, 36, -3.0, 0.0, "n", None], [70, 29, 73, 36, -3.0, 0.0, "n", None]]
# ---------------- apartments (between A and the square)
a1 = Floor(F1, C1).open(36.5, 32.5, 43.5, 49.5)
a1.open(43.5, 45, 46, 48)                               # passage out onto the square
a1.open(36.5, 49.5, 40, 53.5)                           # back room with the low window onto the side lane
a1.wall(36.5, 38, 38.5, 45)                               # stairs (rise south)
a1.wall(38.5, 37, 43.5, 37.5).open(40, 37, 41.5, 37.5)    # partition + doorway
a2 = Floor(F2, C2).open(36.5, 32.5, 43.5, 49.5)
a2.open(43.5, 41, 45.5, 48)                             # bay over the passage: window on the square
a2.open(34.5, 32.5, 36.5, 35.5)                         # corner room: window into the A yard
a2.wall(38, 40, 43.5, 40.5).open(40, 40, 41.5, 40.5)
ramps.append([36.5, 38, 38.5, 45, F1, F2, "s", 3.0])
openings += [[39, 32, 41, 32.5, 0, 2.3, "door"],                   # north door (to the A connector street)
             [37.5, 53.5, 39.5, 54, 0.9, 2.7, "vault"],            # low window onto the side lane
             [45.5, 43, 46, 45.5, F2 + 1.0, F2 + 2.3, "window"],   # upstairs: over the square
             [34, 33, 34.5, 35, F2 + 1.0, F2 + 2.3, "window"],     # upstairs: into the A site
             [42, 32, 43.5, 32.5, 1.0, 2.3, "window"]]             # downstairs: onto the connector street
buildings.append([34, 32, 46, 54, C2 + 0.8, 0])
kit += [["shelf_tall", 43.0, 35.0, F1, 90], ["desk_office", 42.0, 39.5, F1, 0], ["crate", 42.5, 48.5, F1, 0], ["lockers", 39.0, 49.0, F1, 0],
        ["shelf_long", 41.5, 33.5, F2, 0], ["desk_office", 42.5, 47.5, F2, 90], ["crate", 37.5, 48.5, F2, 0], ["lockers", 43.0, 38.0, F2, 270]]
# ---------------- market hall (between B and the square): low under the gallery, double height in the hall
m1 = Floor(F1, C1).open(68.5, 46.5, 87.5, 54)                      # under the gallery
m1.open(80.5, 38, 85.5, 46.5)                                      # north arch into the B yard
m1.open(54, 60.5, 68.5, 63.5)                                      # west passage from the mid street
m1.open(80.5, 63.5, 85.5, 74)                                      # south arch onto the lower cross street
m1.open(87.5, 52.5, 91.5, 55.5)                                    # nook with the low window onto B long
mh = Floor(F1, C2).open(68.5, 54, 87.5, 63.5).wall(85.5, 54, 87.5, 61)   # the hall (stairs stand at its east wall)
m1.wall(85.5, 54, 87.5, 61)
m2 = Floor(F2, C2).open(66.5, 46.5, 87.5, 54)                      # gallery (open edge over the hall)
m2.open(80.5, 38.5, 85.5, 46.5)                                    # room over the north arch: window into the B site
ramps.append([85.5, 54, 87.5, 61, F1, F2, "n", 3.0])
openings += [[91.5, 53, 92, 55, 0.9, 2.7, "vault"],                # low window onto B long
             [81.5, 38, 84.5, 38.5, F2 + 1.0, F2 + 2.3, "window"], # upstairs: into the B site
             [66, 48, 66.5, 50.5, F2 + 1.0, F2 + 2.3, "window"]]   # upstairs: over the square
buildings.append([66, 38, 92, 64, C2 + 0.8, 2])
kit += [["shelf_long", 72.0, 57.0, F1, 0], ["shelf_long", 72.0, 60.5, F1, 0], ["pallets", 78.0, 58.5, F1, 90], ["crate", 83.5, 61.5, F1, 0],
        ["shelf_tall", 70.0, 47.2, F1, 0], ["crate", 76.0, 51.0, F1, 0], ["crate", 77.2, 51.0, F1, 0], ["shelf_tall", 86.8, 49.0, F1, 90],
        ["crate", 72.0, 47.5, F2, 0], ["shelf_long", 78.0, 47.2, F2, 0], ["desk_office", 83.0, 44.0, F2, 0]]
# ---------------- watch house (defenders, on top mid, over the well yard)
w1 = Floor(F1, C1).open(46.5, 14.5, 57.5, 23.5).wall(48.5, 14.5, 54.5, 16.5)
w2 = Floor(F2, C2).open(46.5, 14.5, 57.5, 23.5)
ramps.append([48.5, 14.5, 54.5, 16.5, F1, F2, "e", 3.0])
openings += [[50, 23.5, 52, 24, 0, 2.3, "door"],                   # south door into the well yard
             [57.5, 19.5, 58, 21.5, 0, 2.3, "door"],               # east door onto top mid
             [52.5, 23.5, 55, 24, F2 + 1.0, F2 + 2.3, "window"],   # upstairs: over the well yard
             [57.5, 16.5, 58, 18.5, F2 + 1.0, F2 + 2.3, "window"]] # upstairs: onto top mid
buildings.append([46, 14, 58, 24, C2 + 0.8, 1])
kit += [["lockers", 47.2, 22.5, F1, 90], ["crate", 56.5, 22.5, F1, 0], ["desk_office", 52.0, 20.0, F2, 0], ["shelf_long", 49.5, 22.9, F2, 0]]
for fl in (a1, a2, m1, mh, m2, w1, w2): S += fl.rects()
# ---------------- cover in the open: [x, y, w, d, h, kind]
blocks = [
    [14, 20, 2.2, 1.1, 1.1, "crate"], [20, 31, 1.1, 2.2, 1.1, "crate"], [28, 28, 1.1, 1.1, 2.2, "crate"], [12, 32, 2.6, 6.0, 2.6, "cont1"], [22, 22, 1.1, 1.1, 1.1, "crate"],     # A
    [88, 22, 1.1, 2.2, 1.1, "crate"], [96, 32, 2.2, 1.1, 1.1, "crate"], [82, 33, 1.1, 1.1, 2.2, "crate"], [94, 20, 6.0, 2.6, 2.6, "cont0"], [86, 27, 1.1, 1.1, 1.1, "crate"],   # B
    [52, 44, 1.1, 2.2, 1.1, "crate"], [60, 50, 2.2, 1.1, 1.1, "crate"], [55, 51, 1.1, 1.1, 2.2, "crate"],          # square
    [51, 27, 1.1, 1.1, 1.1, "crate"], [53, 32, 2.2, 1.1, 1.1, "crate"],                                           # well yard
    [61, 14, 1.1, 2.2, 1.1, "crate"], [72, 24, 1.1, 1.1, 1.1, "crate"],                                           # top mid, bent lane
    [6, 60, 1.1, 1.1, 1.1, "crate"], [12, 50, 2.2, 1.1, 1.1, "crate"], [26, 56, 1.1, 2.2, 1.1, "crate"],           # A long, alley
    [104, 70, 1.1, 2.2, 1.1, "crate"], [94, 50, 2.2, 1.1, 1.1, "crate"], [96, 62, 1.1, 1.1, 2.2, "crate"],        # B long
    [48, 64, 1.1, 1.1, 1.1, "crate"], [56, 80, 2.2, 1.1, 1.1, "crate"], [30, 76, 1.1, 2.2, 1.1, "crate"], [80, 77, 2.2, 1.1, 1.1, "crate"],   # mid, cross street
]
plan = {"name": "quarter2", "theme": "old", "mode": "bomb", "W": W, "H": H,
        "_note": "written by tools/blender/maps/paint_quarter2.py (metres; x east, y south). openings: [x0,y0,x1,y1,z_bottom,z_top,kind]; buildings: [x0,y0,x1,y1,top,look]; kit: [mapkit id, x, y, floor z, yaw]",
        "buildings": buildings, "spaces": S, "ramps": ramps, "blocks": blocks, "openings": openings, "kit": kit, "props": [], "auto_routes": False,
        "att_spawns": [[50, 92], [54, 93], [58, 92], [62, 93], [66, 92]], "def_spawns": [[50, 6], [54, 5], [58, 6], [62, 5], [66, 6]],
        "ffa_spawns": [[50, 92], [58, 6], [22, 26], [90, 28], [56, 48], [8, 70], [104, 76], [28, 78], [84, 78], [30, 6], [90, 6], [52, 30]],
        "siteA": [[10, 16], [34, 16], [34, 36], [10, 36]], "siteB": [[78, 18], [102, 18], [102, 38], [78, 38]],
        "posts": {"A": [[35.7, 34.0, F2, 21, 27.5]], "B": [[83.0, 39.7, F2, 91, 29.5]]},
        "plantA": [21, 27.5, 10, 9], "plantB": [91, 29.5, 10, 9], "mid": [56, 48]}
json.dump(plan, open(OUT, "w"))
print("wrote", OUT, len(S), "spaces")
