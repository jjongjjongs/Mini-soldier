#!/usr/bin/env python3
"""Where can a body hold a long gun?  python3 tools/hold_solve.py <gun> [twists] [pitch]
Bodies: tools/holds/body_<class>.json (game/_dev/bodymeasure.gd: arm lengths, front surface of trunk / head).
Guns:   tools/holds/<gun>.json (tools/blender/sd_gun.py pts=: sample points + butt / grip / fore anchors).
For each torso twist (bladed stance, left shoulder forward) every butt position is tried: the gun is slid back along
the aim line until the first contact with the body (never inside it), the two fists are boxes round their grips,
and the answer is how much arm each hand needs (x of the measured reach) and how far the butt stands off the body."""
import json, sys, math, os
import numpy as np
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "holds")
GUN = sys.argv[1]; TH = [float(v) for v in (sys.argv[2] if len(sys.argv) > 2 else "30,40,45,50").split(",")]
PITCH = math.radians(float(sys.argv[3])) if len(sys.argv) > 3 else 0.0
ONLY = sys.argv[4].split(",") if len(sys.argv) > 4 and not sys.argv[4].startswith("--") else ["rookie", "scout", "tech", "sniper", "heavy"]
g = json.load(open("%s/%s.json" % (D, GUN))); P = np.array(g["pts"]); AN = g["anchors"]
FIST = 0.11
def fist(a, n=3):          # the hand round a vertical grip: a box below the receiver
    x, z = a
    r = np.linspace(0, 1, n + 1)
    return np.array([(x - 0.045 + 0.10 * i, -0.055 + 0.11 * j, z - FIST * 0.5 + FIST * k) for i in r for j in r for k in r])
BODYPTS = np.concatenate([P[P[:, 0] > 0.035], fist(AN["grip"]), fist(AN["fore"])])
def to_world(L, b, pitch):          # gun local (x fwd, y left, z up) -> soldier (x right, y up, -z fwd), butt anchor at b
    lx, lz = L[:, 0], L[:, 2] - AN["butt"][1]
    c, s = math.cos(pitch), math.sin(pitch)
    fx, uz = lx * c - lz * s, lx * s + lz * c
    return np.stack([b[0] - L[:, 1], b[1] + uz, b[2] - fx], 1)
class Grid:
    def __init__(self, cells):
        k = np.array([tuple(map(int, c.split(","))) for c in cells]); v = np.array(list(cells.values()))
        self.x0, self.y0 = k[:, 0].min() - 2, k[:, 1].min() - 2
        self.g = np.full((k[:, 0].max() - self.x0 + 3, k[:, 1].max() - self.y0 + 3), np.inf)
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                ix, iy = k[:, 0] - self.x0 + dx, k[:, 1] - self.y0 + dy
                np.minimum.at(self.g, (ix, iy), v)
    def depth(self, q, gap):          # how far each point is inside (>0), 0 if clear
        ix = np.clip(np.round(q[:, 0] * 100).astype(int) - self.x0, 0, self.g.shape[0] - 1)
        iy = np.clip(np.round(q[:, 1] * 100).astype(int) - self.y0, 0, self.g.shape[1] - 1)
        f = self.g[ix, iy]
        d = q[:, 2] - (f - gap)
        return np.where((d > 0) & (q[:, 2] < f + 0.30), d, 0.0)
def rot(p, A, th):          # +th: left shoulder forward
    c, s = math.cos(th), math.sin(th); x, z = p[:, 0] - A[0], p[:, 2] - A[1]
    return np.stack([A[0] + x * c - z * s, p[:, 1], A[1] + x * s + z * c], 1)
out = {}
for b in ONLY:
    d = json.load(open("%s/body_%s.json" % (D, b))); B = {k: np.array(v) for k, v in d["bones"].items()}
    T = Grid(d["trunk"]); H = Grid(d["head"]); A = (B["Torso"][0], B["Torso"][2])
    reach = np.linalg.norm(B["UpperArm.R"] - B["LowerArm.R"]) + np.linalg.norm(B["LowerArm.R"] - B["Hand.R"]) + 0.5 * np.linalg.norm(B["Hand.R"] - B["Middle2.R"])
    sy = B["UpperArm.R"][1]
    print("== %s  arm reach to the palm %.3f" % (b, reach))
    def pen(pts, th, gap=0.006):
        return max(T.depth(rot(pts, A, -th), gap).max(), H.depth(rot(pts, A, -0.2 * th), max(gap, 0.035 if gap > 0 else 0.0)).max())
    UA = np.linalg.norm(B["UpperArm.R"] - B["LowerArm.R"]); LA = np.linalg.norm(B["LowerArm.R"] - B["Hand.R"]); RU = d.get("upper_r", 0.09)
    def elbow(sh, wrist, pole, k):          # the game's two-bone solve (Soldier._ik_hand)
        a, bl = UA * k, LA * k; to = wrist - sh; dd = min(max(np.linalg.norm(to), abs(a - bl) + 0.01), a + bl - 0.005); n = to / np.linalg.norm(to)
        x = (a * a - bl * bl + dd * dd) / (2 * dd); hh = math.sqrt(max(a * a - x * x, 0.0))
        p = pole - n * pole.dot(n); p = p / max(np.linalg.norm(p), 1e-6)
        return sh + n * x + p * hh
    def arm_hit(sh, el, pts):               # deepest gun point inside the upper arm (a capsule shoulder -> elbow)
        ab = el - sh; t = np.clip(((pts - sh) @ ab) / (ab @ ab), 0.0, 1.0)
        return max(0.0, RU - np.linalg.norm(pts - (sh + t[:, None] * ab), axis=1).min())
    POLES = {"R": [np.array(v, dtype=float) for v in ((0.8, -1.0, 0.2), (1.0, -0.3, 0.2), (1.0, 0.5, 0.1))],
             "L": [np.array(v, dtype=float) for v in ((-0.8, -1.0, 0.2), (-1.0, -0.3, 0.2), (-1.0, 0.5, 0.1))]}
    for thd in TH:
        th = math.radians(thd); cands = []
        shR = rot(B["UpperArm.R"][None], A, th)[0]; shL = rot(B["UpperArm.L"][None], A, th)[0]
        for x in np.arange(0.0, 0.36, 0.01):
            for yb in np.arange(sy - 0.04, sy + 0.15, 0.01):
                zb = None
                for z in np.arange(0.15, -0.55, -0.01):
                    if pen(to_world(BODYPTS, (x, yb, z), PITCH), th) <= 0: zb = z; break
                if zb is None: continue
                seat = 0.3
                for k in range(0, 30):
                    if pen(np.array([[x, yb, zb + k * 0.01]]), th, 0.0) > 0: seat = k * 0.01; break
                gp = to_world(np.array([[AN["grip"][0], -0.03, AN["grip"][1]]]), (x, yb, zb), PITCH)[0]
                fp = to_world(np.array([[AN["fore"][0], 0.03, AN["fore"][1]]]), (x, yb, zb), PITCH)[0]
                rr = np.linalg.norm(gp - shR) / reach; rl = np.linalg.norm(fp - shL) / reach
                k = max(max(rr, rl) / 0.97, 1.0)
                gw = to_world(P[P[:, 0] > 0.05], (x, yb, zb), PITCH); poles = {}
                for sd, shp, hp in (("R", shR, gp), ("L", shL, fp)):          # first elbow direction whose upper arm misses the gun
                    for pl in POLES[sd]:
                        if arm_hit(shp, elbow(shp, hp, pl, k), gw) <= 0.01: poles[sd] = pl; break
                if len(poles) < 2: continue
                cands.append((k, seat, x, yb - sy, zb, rr, rl, poles))
        ok = [c for c in cands if c[1] <= 0.05]
        if not ok: print("   twist %2d: the butt cannot get within 5 cm of the body" % thd); continue
        c = min(ok, key=lambda c: c[0] + c[1] * 1.0)
        off = np.array([c[2], sy + c[3], c[4]]) - shR
        print("   twist %2d: arms x%.2f (right %.2f left %.2f)  butt off body %.2f  gun x %.2f bore sh%+.2f z %.2f" % (thd, c[0], c[5], c[6], c[1], c[2], c[3], c[4]))
        sc = c[0] + c[1] * 1.0
        if b not in out or sc < out[b][0]: out[b] = (sc, {"twist": thd, "off": [round(float(v), 3) for v in off], "arm": round(float(max(c[0], 1.0)), 2), "seat": round(float(c[1]), 2), "pole_r": c[7]["R"].tolist(), "pole_l": c[7]["L"].tolist()})
if "--write" in sys.argv:
    path = os.path.join(D, "..", "..", "game", "assets", "soldier", "holds.json")
    cur = json.load(open(path)) if os.path.exists(path) else {}
    key = GUN if PITCH == 0.0 else GUN + "@ready"
    for b, v in out.items(): cur.setdefault(b + "_tripo", {})[key] = v[1]
    json.dump(cur, open(path, "w"), indent=1, sort_keys=True)
    print("wrote", os.path.normpath(path))
