# Test building for real interiors (plan written in metres, 0.5 m walls): a two-storey house in a yard with a door,
# see-through windows, a low window to climb through, indoor stairs and furniture.
#   python3 maps/paint_house.py  -> game/assets/maps/testhouse.json
import json, os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../game/assets/maps/testhouse.json")
W, H = 40.0, 36.0
T = 0.5                                   # wall thickness
bx0, by0, bx1, by1 = 12.0, 8.0, 28.0, 20.0   # house outline
F1, C1, F2, C2 = 0.0, 3.0, 3.4, 6.4         # floor / ceiling of the two storeys
sx0, sx1, sy0, sy1 = 19.5, 26.5, by0 + T, by0 + T + 1.5   # the stair run (rises east)
spaces = [["plaza", 2, 2, 38, by0, 0, None], ["plaza", 2, by1, 38, 34, 0, None], ["plaza", 2, by0, bx0, by1, 0, None], ["plaza", bx1, by0, 38, by1, 0, None]]
class Floor:
    """one storey painted on a 0.5 m grid: open() rooms, wall() partitions back in, then rects() for the plan"""
    def __init__(s, fl, ce): s.fl, s.ce, s.c = fl, ce, set()
    def _cells(s, x0, y0, x1, y1): return [(i, j) for j in range(round(y0 * 2), round(y1 * 2)) for i in range(round(x0 * 2), round(x1 * 2))]
    def open(s, x0, y0, x1, y1): s.c |= set(s._cells(x0, y0, x1, y1)); return s
    def wall(s, x0, y0, x1, y1): s.c -= set(s._cells(x0, y0, x1, y1)); return s
    def rects(s):
        out = []; rows = {}
        for i, j in s.c: rows.setdefault(j, []).append(i)
        runs = {}                                   # (i0, i1) -> [j...]: merge equal runs of neighbouring rows
        for j in sorted(rows):
            xs = sorted(rows[j]); i0 = xs[0]; prev = i0
            for i in xs[1:] + [None]:
                if i is None or i != prev + 1:
                    runs.setdefault((i0, prev + 1), []).append(j); i0 = i
                prev = i
        for (i0, i1), js in runs.items():
            j0 = js[0]; pj = j0
            for j in js[1:] + [None]:
                if j is None or j != pj + 1:
                    out.append(["room", i0 / 2, j0 / 2, i1 / 2, (pj + 1) / 2, s.fl, s.ce]); j0 = j
                pj = j
        return out
g1 = Floor(F1, C1).open(bx0 + T, by0 + T, bx1 - T, by1 - T)
g1.wall(sx0, sy0, sx1, sy1)                                   # the stairs stand on solid ground
g1.wall(18.5, sy1 + 1.5, 19.0, by1 - T).open(18.5, 15.0, 19.0, 16.5)   # partition with a doorway: front room | back room
g2 = Floor(F2, C2).open(bx0 + T, by0 + T, bx1 - T, by1 - T)   # upper floor (open over the stairwell)
g2.wall(19.0, 12.0, 19.5, by1 - T).open(19.0, 14.0, 19.5, 15.5)        # partition with a doorway upstairs
spaces += g1.rects() + g2.rects()
ramps = [[sx0, sy0, sx1, sy1, F1, F2, "e", 3.0]]
openings = [
    [15.0, by1 - T, 17.0, by1, 0.0, 2.3, "door"],            # front door (south)
    [bx1 - T, 13.0, bx1, 15.0, 0.9, 2.7, "vault"],           # low window to climb through (east)
    [16.0, by0, 18.0, by0 + T, 1.0, 2.3, "window"],          # ground floor window (north)
    [20.0, by1 - T, 22.5, by1, F2 + 1.0, F2 + 2.3, "window"],  # upper window over the yard (south)
    [bx0, 12.5, bx0 + T, 14.5, F2 + 1.0, F2 + 2.3, "window"],  # upper window (west)
]
blocks = [[20.0, 27.0, 2.2, 1.1, 1.1, "crate"], [8.0, 24.0, 1.1, 1.1, 2.2, "crate"], [32.0, 26.0, 1.1, 2.2, 1.1, "crate"], [32.0, 11.0, 1.1, 1.1, 1.1, "crate"]]
# furniture: [mapkit id, x, y, floor z, yaw] (plan metres)
kit = [["shelf_tall", 13.0, 12.0, F1, 90], ["desk_office", 22.0, 17.5, F1, 0], ["chair_office", 22.0, 16.6, F1, 180], ["crate", 25.5, 18.2, F1, 0],
       ["lockers", 14.0, 9.0, F1, 0], ["shelf_long", 24.5, 12.5, F1, 0],
       ["desk_office", 17.0, 18.8, F2, 180], ["chair_fold", 17.0, 17.9, F2, 0], ["lockers", 26.5, 17.0, F2, 270], ["shelf_long", 15.0, 9.1, F2, 0], ["crate", 13.5, 17.5, F2, 0]]
plan = {"name": "testhouse", "theme": "old", "mode": "dm", "W": W, "H": H,
        "_note": "written by tools/blender/maps/paint_house.py (metres; x east, y south). openings: [x0,y0,x1,y1,z_bottom,z_top,kind]; kit: [mapkit id, x, y, floor z, yaw]",
        "buildings": [[bx0, by0, bx1, by1, C2 + 0.8, 0]],
        "spaces": spaces, "ramps": ramps, "blocks": blocks, "openings": openings, "kit": kit, "props": [], "auto_routes": False,
        "att_spawns": [[6, 30], [8, 31], [10, 30], [12, 31], [14, 30]], "def_spawns": [[34, 5], [32, 4], [30, 5], [28, 4], [26, 5]],
        "ffa_spawns": [[6, 30], [34, 5], [34, 30], [6, 5], [20, 30], [20, 4]], "mid": [20, 26]}
if __name__ == "__main__": json.dump(plan, open(OUT, "w"))
if __name__ == "__main__": print("wrote", OUT)
