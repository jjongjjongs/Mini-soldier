# Shared painter for the deathmatch remakes: a map is written as its west half in metres (x east, y south) and mirrored
# to the east (fair for teams). Houses use paint_house.Floor (0.5 m grid, 0.5 m walls).
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_house import Floor
F1, C1, F2, C2 = 0.0, 3.0, 3.4, 6.4
SWAP = {"e": "w", "w": "e", "n": "n", "s": "s"}
class Map:
    def __init__(s, name, theme, W, H):
        s.name, s.theme, s.W, s.H = name, theme, float(W), float(H)
        s.S = []; s.ramps = []; s.openings = []; s.buildings = []; s.kit = []; s.floors = []; s.blocks = []; s.props = []
    def sky(s, kind, x0, y0, x1, y1, both=True, z=0.0):
        s.S.append([kind, x0, y0, x1, y1, z, None])
        if both: s.S.append([kind, s.W - x1, y0, s.W - x0, y1, z, None])
    def tunnel(s, x0, y0, x1, y1): s.S.append(["tunnel", x0, y0, x1, y1, -3.0, -0.5])
    def ramp(s, x0, y0, x1, y1, z0, z1, d, head=None, both=True):
        s.ramps.append([x0, y0, x1, y1, z0, z1, d, head])
        if both: s.ramps.append([s.W - x1, y0, s.W - x0, y1, z0, z1, SWAP[d], head])
    def floor(s, fl, both=True):
        s.floors.append(fl)
        if both:
            m = Floor(fl.fl, fl.ce); m.c = {(int(s.W * 2) - 1 - i, j) for i, j in fl.c}; s.floors.append(m)
        return fl
    def bld(s, x0, y0, x1, y1, top, look, look2=None):
        s.buildings.append([x0, y0, x1, y1, top, look])
        if look2 is not None: s.buildings.append([s.W - x1, y0, s.W - x0, y1, top, look2])
    def op(s, x0, y0, x1, y1, zb, zt, k, both=True):
        s.openings.append([x0, y0, x1, y1, zb, zt, k])
        if both: s.openings.append([s.W - x1, y0, s.W - x0, y1, zb, zt, k])
    def door(s, x0, y0, x1, y1, both=True, fz=0.0, h=2.4): s.op(x0, y0, x1, y1, fz, fz + h, "door", both)
    def vault(s, x0, y0, x1, y1, both=True): s.op(x0, y0, x1, y1, 0.9, 2.7, "vault", both)
    def win(s, x0, y0, x1, y1, fz=0.0, both=True): s.op(x0, y0, x1, y1, fz + 1.0, fz + 2.3, "window", both)
    def K(s, i, x, y, z=0.0, yaw=0, both=True):
        s.kit.append([i, x, y, z, yaw])
        if both: s.kit.append([i, s.W - x, y, z, (360 - yaw) % 360])
    def B(s, x, y, w, d, h, k="crate", both=True):
        s.blocks.append([x, y, w, d, h, k])
        if both: s.blocks.append([s.W - x, y, w, d, h, k])
    def P(s, k, x, y, yaw=0, both=True):
        s.props.append([k, x, y, yaw])
        if both: s.props.append([k, s.W - x, y, (360 - yaw) % 360])
    def check_stairs(s):
        """a door / low window must never open into the SIDE of a stair (mirroring a door did that once: the body is
        let in at stair mid-height and wedged between the steps and the wall)"""
        for o in s.openings:
            x0, y0, x1, y1, zb, zt, k = o[:7]
            if k not in ("door", "vault"): continue
            for r in s.ramps:
                a0, b0, a1, b1, zl, zh, dr = r[:7]
                if x1 + 0.3 < a0 or x0 - 0.3 > a1 or y1 + 0.3 < b0 or y0 - 0.3 > b1: continue
                cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
                t = {"s": (cy - b0) / (b1 - b0), "n": (b1 - cy) / (b1 - b0), "e": (cx - a0) / (a1 - a0), "w": (a1 - cx) / (a1 - a0)}[dr]
                h = zl + (zh - zl) * max(0.0, min(1.0, t))
                side = (dr in "ns" and (x1 <= a0 + 0.01 or x0 >= a1 - 0.01)) or (dr in "ew" and (y1 <= b0 + 0.01 or y0 >= b1 - 0.01))
                if side and h - zb > 0.45: raise SystemExit("%s: %s %s opens into the side of stair %s (%.2f m up)" % (s.name, k, o[:4], r[:4], h - zb))
    def save(s, spawns, ffa, mid):
        s.check_stairs()
        for fl in s.floors: s.S += fl.rects()
        plan = {"name": s.name, "theme": s.theme, "mode": "dm", "W": s.W, "H": s.H,
                "_note": "written by tools/blender/maps/paint_dm4.py + dmkit.py (metres; x east, y south; east half mirrored)",
                "buildings": s.buildings, "spaces": s.S, "ramps": s.ramps, "blocks": s.blocks, "openings": s.openings, "kit": s.kit, "props": s.props,
                "auto_routes": False, "att_spawns": spawns, "def_spawns": [[s.W - x, y] for x, y in spawns],
                "ffa_spawns": ffa + [[s.W - x, y] for x, y in ffa if abs(s.W - 2 * x) > 1], "zombie_spawns": [], "mid": mid}
        out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../game/assets/maps/%s.json" % s.name)
        json.dump(plan, open(out, "w")); print("wrote", s.name, len(s.S), "spaces", len(s.openings), "openings")
