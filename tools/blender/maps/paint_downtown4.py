# 다운타운 (deathmatch remake, 84 x 68 m): an office lobby in the middle (two floors round an open hall), a two-storey shop and
# a garage on each side, see-through windows, low windows to climb through, an underpass below the lobby.
# West half is written, the east half is its mirror (fair for teams). Metres (x east, y south), 0.5 m walls.
#   python3 maps/paint_downtown4.py
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_house import Floor
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../game/assets/maps/downtown4.json")
W, H = 84.0, 68.0
F1, C1, F2, C2 = 0.0, 3.0, 3.4, 6.4
S = []; ramps = []; openings = []; buildings = []; kit = []; floors = []; blocks = []; props = []
def mx(x0, x1): return (W - x1, W - x0)
def sky(kind, x0, y0, x1, y1, both=True):
    S.append([kind, x0, y0, x1, y1, 0.0, None])
    if both: a, b = mx(x0, x1); S.append([kind, a, y0, b, y1, 0.0, None])
sky("street", 2, 28, 8, 40)                                  # spawn yards
sky("street", 8, 4, 16, 64)                                  # avenues
sky("street", 16, 4, 68, 12, False); sky("street", 16, 56, 68, 64, False)   # north / south streets
sky("street", 16, 31, 32, 37)                                # mid street up to the lobby doors
sky("street", 29.5, 12, 32, 31); sky("street", 29.5, 37, 32, 56)            # alleys beside the lobby
sky("plaza", 32, 12, 52, 18, False); sky("plaza", 32, 50, 52, 56, False)    # lobby forecourts
# ---------------- underpass below the lobby: north forecourt <-> south forecourt (z -3), open stair pits
S.append(["tunnel", 40.5, 18, 43.5, 50, -3.0, -0.5])
ramps += [[40.5, 12.5, 43.5, 18, -3.0, 0.0, "n", None], [40.5, 50, 43.5, 55.5, -3.0, 0.0, "s", None]]
# ---------------- office lobby: an open hall in the middle, a gallery round it upstairs, stairs at both side walls
void = (37, 27, 47, 41)
lob1 = Floor(F1, C1).open(32.5, 18.5, 51.5, 49.5).wall(*void).wall(32.5, 20, 34.5, 27).wall(49.5, 20, 51.5, 27)
hall = Floor(F1, C2).open(*void)
lob2 = Floor(F2, C2).open(32.5, 18.5, 51.5, 49.5).wall(*void)
floors += [lob1, hall, lob2]
ramps += [[32.5, 20, 34.5, 27, F1, F2, "s", 3.0], [49.5, 20, 51.5, 27, F1, F2, "s", 3.0]]
buildings.append([32, 18, 52, 50, C2 + 0.8, 2])
def op(x0, y0, x1, y1, zb, zt, k, both=True):
    openings.append([x0, y0, x1, y1, zb, zt, k])
    if both: a, b = mx(x0, x1); openings.append([a, y0, b, y1, zb, zt, k])
op(32, 32.5, 32.5, 35.5, 0, 2.6, "door")                                  # side doors on the mid street
op(34.5, 18, 37, 18.5, 0, 2.6, "door"); op(34.5, 49.5, 37, 50, 0, 2.6, "door")   # forecourt doors (beside the underpass stairs)
op(32, 42, 32.5, 44, 0.9, 2.7, "vault")                                   # low windows into the alleys
op(32, 33, 32.5, 35, F2 + 1.0, F2 + 2.3, "window")                        # upstairs: down the mid street
op(39, 18, 45, 18.5, F2 + 1.0, F2 + 2.3, "window", False); op(39, 49.5, 45, 50, F2 + 1.0, F2 + 2.3, "window", False)   # over the forecourts
def K(i, x, y, z, yaw, both=True):
    kit.append([i, x, y, z, yaw])
    if both: kit.append([i, W - x, y, z, (360 - yaw) % 360])
K("desk_office", 42, 30, F1, 0, False); K("sandbags", 42, 38, F1, 0, False); K("crate", 38.5, 34, F1, 0); K("lockers", 33.2, 46, F1, 90)
K("shelf_long", 36, 19.2, F1, 0); K("desk_office", 35, 44, F2, 0); K("crate", 36, 22, F2, 0); K("shelf_tall", 42, 48.8, F2, 0, False); K("crate", 42, 24, F2, 0, False)
# ---------------- shop (north of the mid street): ground floor + upper room, stairs at the back wall
sh1 = Floor(F1, C1).open(16.5, 12.5, 29, 30.5).wall(16.5, 20, 18.5, 27)
sh1.wall(18.5, 21, 29, 21.5).open(24, 21, 26, 21.5)                      # back room | shop floor
sh2 = Floor(F2, C2).open(16.5, 12.5, 29, 30.5)
for fl in (sh1, sh2):
    floors.append(fl)
    m = Floor(fl.fl, fl.ce); m.c = {(int(W * 2) - 1 - i, j) for i, j in fl.c}; floors.append(m)
ramps += [[16.5, 20, 18.5, 27, F1, F2, "s", 3.0], [W - 18.5, 20, W - 16.5, 27, F1, F2, "s", 3.0]]
buildings += [[16, 12, 29.5, 31, C2 + 0.8, 0], [W - 29.5, 12, W - 16, 31, C2 + 0.8, 1]]
op(21, 30.5, 23, 31, 0, 2.3, "door")                                      # shop door on the mid street
op(16, 15, 16.5, 17, 0, 2.3, "door")                                      # back door on the avenue
op(29, 24, 29.5, 26, 0.9, 2.7, "vault")                                   # low window into the alley
op(20, 12, 23, 12.5, 1.0, 2.3, "window")                                  # ground floor: north street
op(25, 30.5, 28, 31, F2 + 1.0, F2 + 2.3, "window")                        # upstairs: over the mid street
op(29, 15, 29.5, 18, F2 + 1.0, F2 + 2.3, "window")                        # upstairs: over the alley / forecourt
op(22, 12, 25, 12.5, F2 + 1.0, F2 + 2.3, "window")                        # upstairs: north street
K("shelf_long", 23, 29.8, F1, 0); K("shelf_tall", 28.3, 28, F1, 270); K("desk_office", 22, 25, F1, 0); K("crate", 27, 14, F1, 0); K("lockers", 20, 13.2, F1, 0)
K("desk_office", 22, 16, F2, 0); K("crate", 27.5, 22, F2, 0); K("shelf_long", 20, 29.8, F2, 0)
# ---------------- garage (south of the mid street): one tall room, doors north and south, low window on the avenue
ga = Floor(F1, C1 + 1.0).open(16.5, 37.5, 29, 55.5)
floors.append(ga); m = Floor(ga.fl, ga.ce); m.c = {(int(W * 2) - 1 - i, j) for i, j in ga.c}; floors.append(m)
buildings += [[16, 37, 29.5, 56, C1 + 1.8, 3], [W - 29.5, 37, W - 16, 56, C1 + 1.8, 4]]
op(21, 37, 23, 37.5, 0, 2.3, "door"); op(21.5, 55.5, 25.5, 56, 0, 2.8, "door")
op(16, 45, 16.5, 47, 0.9, 2.7, "vault"); op(29, 44, 29.5, 47, 1.0, 2.3, "window")
K("pallets", 19, 41, F1, 0); K("crate", 26, 40, F1, 0); K("crate", 27.2, 40, F1, 0); K("shelf_tall", 28.3, 52, F1, 270); K("conc_block", 22, 49, F1, 90)
for fl in floors: S += fl.rects()
# ---------------- cover in the open: [x, y, w, d, h, kind]
def B(x, y, w, d, h, k="crate", both=True):
    blocks.append([x, y, w, d, h, k])
    if both: blocks.append([W - x, y, w, d, h, k])
B(12, 20, 1.1, 2.2, 1.1); B(11, 48, 2.2, 1.1, 1.1); B(24, 34, 2.2, 1.1, 1.1); B(30.7, 22, 1.1, 1.1, 1.1); B(36, 14.5, 2.2, 1.1, 1.1); B(36, 53.5, 2.2, 1.1, 1.1)
B(22, 8, 6.0, 2.6, 2.6, "cont1"); B(24, 60, 6.0, 2.6, 2.6, "cont0"); B(42, 6, 1.1, 2.2, 1.1, "crate", False); B(42, 62, 1.1, 2.2, 1.1, "crate", False)
def P(k, x, y, yaw, both=True):
    props.append([k, x, y, yaw])
    if both: props.append([k, W - x, y, (360 - yaw) % 360])
P("car", 33, 7, 90); P("car", 34, 60, 90); P("car", 11, 34, 0); P("lamp", 17, 10, 0); P("lamp", 17, 58, 0); P("tree", 34, 16, 0); P("tree", 34, 52, 0)
plan = {"name": "downtown4", "theme": "city", "mode": "dm", "W": W, "H": H,
        "_note": "written by tools/blender/maps/paint_downtown4.py (metres; x east, y south). openings: [x0,y0,x1,y1,z_bottom,z_top,kind]; buildings: [x0,y0,x1,y1,top,look]; kit: [mapkit id, x, y, floor z, yaw]",
        "buildings": buildings, "spaces": S, "ramps": ramps, "blocks": blocks, "openings": openings, "kit": kit, "props": props, "auto_routes": False,
        "att_spawns": [[3.6, 30], [3.6, 34], [3.6, 38], [6, 32], [6, 36]], "def_spawns": [[W - 3.6, 30], [W - 3.6, 34], [W - 3.6, 38], [W - 6, 32], [W - 6, 36]],
        "ffa_spawns": [[12, 8], [72, 8], [12, 60], [72, 60], [42, 8], [42, 60], [5, 34], [79, 34], [22, 34], [62, 34], [42, 22], [42, 46], [22, 46], [62, 46], [22, 26], [62, 26]],
        "zombie_spawns": [], "mid": [42, 34]}
json.dump(plan, open(OUT, "w"))
print("wrote", OUT, len(S), "spaces")
