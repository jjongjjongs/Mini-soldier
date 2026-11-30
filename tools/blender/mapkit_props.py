# 제작 · 맵 props (mockup): single drum, steel shelving with boxes, breakable window, lockers, desks, chairs.
#   blender -b --python tools/blender/mapkit_props.py -- render [ids]     -> /tmp/props/<id>.png
import bpy, math, os, random, sys
from mathutils import Vector as V, Matrix

CAM = {}
def define(g):
    box, cyl, sph, mat = g["box"], g["cyl"], g["sph"], g["mat"]
    GLASS, BLK = g["GLASS"], g["BLK"]
    STEEL = mat("steel_p", (0.55, 0.56, 0.58), 0.4, 0.7, grime=0.1, scale=6); DST = mat("dsteel_p", (0.22, 0.23, 0.24), 0.5, 0.6, grime=0.1)
    DRUMG = mat("drum", (0.25, 0.3, 0.2), 0.6, 0.3, grime=0.25)          # same material as the 3-drum set (recolourable)
    RACKB = mat("rackb", (0.16, 0.3, 0.55), 0.5, 0.3, grime=0.08); RACKO = mat("racko", (0.9, 0.45, 0.1), 0.5, 0.3, grime=0.08)
    GALV = mat("galv", (0.62, 0.63, 0.64), 0.45, 0.6, grime=0.08)
    CARD = mat("cardbox", (0.62, 0.46, 0.27), grime=0.15); CARD2 = mat("cardbox2", (0.55, 0.4, 0.24), grime=0.15)
    TAPE = mat("tape", (0.75, 0.62, 0.4), 0.4, grime=0); PLAS = mat("plbox", (0.2, 0.35, 0.6), 0.5, grime=0.05)
    LOCK = mat("locker", (0.42, 0.5, 0.56), 0.45, 0.4, grime=0.1); LOCK2 = mat("locker2", (0.3, 0.38, 0.44), 0.45, 0.4, grime=0.1)
    WOODT = mat("desktop", (0.6, 0.47, 0.32), 0.6, grime=0.12); LAM = mat("laminate", (0.82, 0.8, 0.76), 0.5, grime=0.06)
    FAB = mat("fabric", (0.15, 0.16, 0.18), 0.9, grime=0.05); RED = mat("chairred", (0.7, 0.15, 0.12), 0.5, grime=0.05)
    WALL = mat("wallp", (0.72, 0.7, 0.65), grime=0.25); FRAMEW = mat("winframe", (0.85, 0.85, 0.83), 0.5, grime=0.05)
    WGLASS = mat("winglass", (0.6, 0.75, 0.8), 0.05, 0.3, grime=0, alpha=0.35); SHARD = mat("shard", (0.7, 0.85, 0.9), 0.05, 0.3, grime=0, alpha=0.6)
    def sbox(a, b, w, h, m):
        d = b - a; o = box((a + b) / 2, (d.length, w, h), m, b=0)
        o.rotation_euler = (0, -math.atan2(d.z, math.hypot(d.x, d.y)), math.atan2(d.y, d.x)); return o
    def mesh(vs, fs, m):
        me = bpy.data.meshes.new("m"); me.from_pydata(vs, [], fs); me.validate()
        o = bpy.data.objects.new("m", me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(m); return o
    def lathe(prof, m, at, v=24):
        vs = []; fs = []; n = len(prof)
        for k in range(v):
            a = k / v * math.tau
            for r, z in prof: vs.append((at.x + r * math.cos(a), at.y + r * math.sin(a), at.z + z))
        for k in range(v):
            k2 = (k + 1) % v
            for i in range(n - 1): fs.append([k * n + i, k2 * n + i, k2 * n + i + 1, k * n + i + 1])
        o = mesh(vs, fs, m)
        for p in o.data.polygons: p.use_smooth = True
        return o
    O = {}
    # ---------------------------------------------------------------- 드럼통 1개 (the 3-drum set's drum)
    def drum(at=V((0, 0, 0)), m=None, tilt=0.0):
        m = m or DRUMG
        o = lathe([(0, 0), (0.29, 0), (0.3, 0.03), (0.3, 0.87), (0.29, 0.9), (0.27, 0.9), (0.27, 0.88), (0, 0.88)], m, at)
        for z in (0.3, 0.6): lathe([(0.305, z - 0.025), (0.312, z), (0.305, z + 0.025)], m, at)       # rolling hoops
        cyl(at + V((0.14, 0.05, 0.9)), 0.035, 0.03, DST, v=8); cyl(at + V((-0.15, 0.0, 0.9)), 0.02, 0.03, DST, v=8)   # bungs
        return o
    O["drum1"] = ("드럼통 (1개)", "엄폐물", "drum", lambda: drum())
    def drum_set():                                                                         # how it sits with the old 3-drum set + colour picks
        drum(V((0, 0, 0))); drum(V((1.0, 0.2, 0)), mat("drumb", (0.15, 0.3, 0.6), 0.6, 0.3, grime=0.25)); drum(V((2.0, -0.1, 0)), mat("drumr", (0.6, 0.15, 0.1), 0.6, 0.3, grime=0.25))
        drum(V((3.1, 0.1, 0)), mat("drumy", (0.85, 0.65, 0.1), 0.6, 0.3, grime=0.25))
    O["drum_colors"] = ("드럼통 1개 · 색 바꾸기 예", "", "", drum_set)
    # ---------------------------------------------------------------- 철제 랙 + 상자
    def col(o): o["col"] = True; return o                                              # thin but solid (shelf boards, panels, desk tops)
    def carton(c, s, m=None, rz=0.0):
        box(c, s, m or random.choice([CARD, CARD2]), rz=rz, b=0)
        box(c + V((0, 0, s[2] / 2 + 0.003)), (s[0] * 1.01, 0.06, 0.006), TAPE, rz=rz, b=0)
    def shelf(W=2.0, D=0.6, H=2.2, n=4, seed=3, closed=False):
        random.seed(seed)
        if closed:                                                                          # rectangular steel box: sides, back, top (open front)
            for sd in (-1, 1): box(V((sd * W / 2, 0, H / 2)), (0.03, D + 0.04, H), RACKB if False else mat("shelfgrey", (0.5, 0.53, 0.56), 0.45, 0.5, grime=0.08), b=0)
            box(V((0, D / 2 + 0.01, H / 2)), (W + 0.03, 0.02, H), mat("shelfgrey", (0.5, 0.53, 0.56)), b=0)
            box(V((0, 0, H + 0.015)), (W + 0.06, D + 0.06, 0.03), mat("shelfgrey", (0.5, 0.53, 0.56)), b=0)
            box(V((0, -D / 2 + 0.02, 0.05)), (W, 0.03, 0.1), mat("shelfgrey", (0.5, 0.53, 0.56)), b=0)
        for x in (-W / 2, W / 2):
            for y in (-D / 2, D / 2): box(V((x, y, H / 2)), (0.04, 0.04, H), GALV, b=0)
        zs = [0.1 + k * (H - 0.2) / (n - 1) for k in range(n)]
        for z in zs:
            col(box(V((0, 0, z)), (W + 0.04, D + 0.04, 0.03), GALV, b=0))
            for y in (-D / 2, D / 2): box(V((0, y, z - 0.03)), (W + 0.04, 0.03, 0.06), GALV, b=0)
        if not closed:
            sbox(V((-W / 2, D / 2 + 0.01, 0.15)), V((W / 2, D / 2 + 0.01, H - 0.15)), 0.015, 0.015, GALV)   # back X brace
            sbox(V((W / 2, D / 2 + 0.01, 0.15)), V((-W / 2, D / 2 + 0.01, H - 0.15)), 0.015, 0.015, GALV)
        for z in zs[:-1] + ([zs[-1]] if random.random() < 0.6 else []):                    # a few boxes per shelf, some gaps
            x = -W / 2 + 0.1
            gap = (zs[1] - zs[0]) - 0.08
            while x < W / 2 - 0.3:
                if random.random() < 0.25: x += random.uniform(0.3, 0.6); continue
                w = random.uniform(0.3, 0.6); d = random.uniform(0.35, D - 0.05); h = random.uniform(0.2, min(0.45, gap))
                if x + w > W / 2 - 0.05: break
                carton(V((x + w / 2, random.uniform(-0.03, 0.03), z + 0.015 + h / 2)), (w, d, h), PLAS if random.random() < 0.15 else None, random.uniform(-.08, .08))
                if h < gap * 0.5 and random.random() < 0.5: carton(V((x + w / 2, 0, z + 0.015 + h + 0.12)), (w * 0.8, d * 0.8, 0.22), None, random.uniform(-.15, .15))
                x += w + random.uniform(0.02, 0.1)
    O["shelf_boxes"] = ("철제 선반 + 상자", "소품", "galv", lambda: shelf())
    O["shelf_closed"] = ("철제 선반 (옆·뒤 막힘, 직사각형)", "소품", "shelfgrey", lambda: shelf(2.0, 0.6, 2.0, 4, 5, True))
    O["shelf_long"] = ("낮고 긴 철제 선반 (가로 3m)", "소품", "shelfgrey", lambda: shelf(3.0, 0.5, 1.2, 3, 6, True))
    O["shelf_tall_frame"] = ("철제 선반 · 뼈대 (2×0.6×2m)", "소품", "galv", lambda: shelf(2.0, 0.6, 2.0, 4, 5))
    O["shelf_long_frame"] = ("낮고 긴 철제 선반 · 뼈대 (3×0.5×1.2m)", "소품", "galv", lambda: shelf(3.0, 0.5, 1.2, 3, 6))
    def pallet_rack(W=2.8, D=1.1, H=3.6, seed=4):
        random.seed(seed)
        for x in (-W / 2, W / 2):                                                           # blue uprights with bracing
            for y in (-D / 2, D / 2): box(V((x, y, H / 2)), (0.08, 0.08, H), RACKB, b=0)
            for k in range(5): sbox(V((x, -D / 2, 0.2 + k * 0.68)), V((x, D / 2, 0.54 + k * 0.68)), 0.03, 0.03, RACKB)
        for z in (0.15, 1.8, 3.45):                                                          # orange beams
            for y in (-D / 2, D / 2): col(box(V((0, y, z)), (W, 0.06, 0.12), RACKO, b=0))
        PAL = mat("pallet", (0.55, 0.42, 0.26), grime=0.3)
        for z in (0.21, 1.86):
            for k in range(2):
                x = -0.7 + k * 1.4
                for j in range(5): box(V((x, -0.45 + j * 0.225, z + 0.11)), (1.2, 0.1, 0.02), PAL, b=0)
                for j in range(3): box(V((x - 0.55 + j * 0.55, 0, z + 0.05)), (0.1, 1.0, 0.1), PAL, b=0)
                if random.random() < 0.85:
                    nz = random.randint(2, 3)
                    for a in range(nz):
                        for b_ in range(2):
                            for c in range(2):
                                if random.random() < 0.85: carton(V((x - 0.28 + b_ * 0.56, -0.24 + c * 0.48, z + 0.12 + 0.2 + a * 0.4)), (0.54, 0.46, 0.38))
        carton(V((-0.7, 0, 3.51 + 0.2)), (1.1, 0.9, 0.4), PLAS)
    O["pallet_rack"] = ("창고 팔레트 랙", "소품", "rackb", lambda: pallet_rack())
    # ---------------------------------------------------------------- 깨지는 창문 (wall with a window; the glass breaks)
    def window_wall(broken=False):
        W, H, T = 3.0, 3.0, 0.2; ww, wh, sill = 1.6, 1.3, 0.9
        box(V((0, 0, sill / 2)), (W, T, sill), WALL, b=0)
        box(V((0, 0, (sill + wh + H) / 2)), (W, T, H - sill - wh), WALL, b=0)
        for sd in (-1, 1): box(V((sd * (ww / 2 + (W - ww) / 4), 0, sill + wh / 2)), ((W - ww) / 2, T, wh), WALL, b=0)
        for sd in (-1, 1):
            box(V((sd * (ww / 2 - 0.03), 0, sill + wh / 2)), (0.06, 0.12, wh), FRAMEW, b=0)
        for z in (sill + 0.03, sill + wh - 0.03): box(V((0, 0, z)), (ww, 0.12, 0.06), FRAMEW, b=0)
        box(V((0, 0, sill + wh / 2)), (0.05, 0.1, wh - 0.1), FRAMEW, b=0)                    # mullion
        box(V((0, -0.16, sill - 0.02)), (ww + 0.2, 0.14, 0.05), FRAMEW, b=0)                  # sill
        if g.get("EXPORT"):                                                              # the game makes the panes (they shatter)
            g["GLASS"] = [[round(sd * ww / 4, 3), round(sill + wh / 2, 3), 0.0, round(ww / 2 - 0.08, 3), round(wh - 0.1, 3)] for sd in (-1, 1)]
        elif not broken:
            for sd in (-1, 1): box(V((sd * ww / 4, 0, sill + wh / 2)), (ww / 2 - 0.08, 0.01, wh - 0.1), WGLASS, b=0)
        else:
            random.seed(7)
            for sd in (-1, 1):                                                               # jagged shards left in the frame
                cx = sd * ww / 4; hw = ww / 4 - 0.04; z0 = sill + 0.06; z1 = sill + wh - 0.06
                for edge in range(4):
                    for k in range(3):
                        t = random.uniform(0.1, 0.9); L = random.uniform(0.12, 0.35)
                        if edge == 0: a = V((cx - hw + t * 2 * hw, 0, z0)); tip = a + V((random.uniform(-.1, .1), 0, L))
                        elif edge == 1: a = V((cx - hw + t * 2 * hw, 0, z1)); tip = a + V((random.uniform(-.1, .1), 0, -L))
                        elif edge == 2: a = V((cx - hw, 0, z0 + t * (z1 - z0))); tip = a + V((L, 0, random.uniform(-.1, .1)))
                        else: a = V((cx + hw, 0, z0 + t * (z1 - z0))); tip = a + V((-L, 0, random.uniform(-.1, .1)))
                        s = (V((0, 0, 0.09)) if edge >= 2 else V((0.09, 0, 0)))
                        mesh([tuple(a - s), tuple(a + s), tuple(tip)], [[0, 1, 2]], SHARD)
            for k in range(26):                                                              # glass on the floor (inside)
                sz = random.uniform(0.04, 0.14)
                box(V((random.uniform(-1.0, 1.0), random.uniform(0.2, 1.4), 0.005)), (sz, sz * 0.7, 0.008), SHARD, rz=random.uniform(0, 3), b=0)
    O["window"] = ("창문 벽 (유리 깨짐)", "벽·담", "wallp", lambda: window_wall(False))
    O["window_broken"] = ("창문 벽 · 깨진 뒤", "", "", lambda: window_wall(True))
    # ---------------------------------------------------------------- 사물함
    def locker_bank(n=3, open_k=-1):
        w, d, h = 0.45, 0.5, 1.85
        for k in range(n):
            x = (k - (n - 1) / 2) * w
            box(V((x, 0, 0.05)), (w, d, 0.1), DST, b=0)
            for sd in (-1, 1): col(box(V((x + sd * (w / 2 - 0.01), 0, h / 2 + 0.05)), (0.02, d, h), LOCK, b=0))
            col(box(V((x, d / 2 - 0.01, h / 2 + 0.05)), (w, 0.02, h), LOCK, b=0))
            col(box(V((x, 0, h + 0.05)), (w, d, 0.02), LOCK, b=0))
            if k == open_k:                                                                   # open: a door swung out, things inside
                box(V((x, 0.05, 1.45)), (w - 0.04, d - 0.1, 0.02), LOCK2, b=0)
                box(V((x - w / 2 - 0.16 * 0 + 0.0, -d / 2 - 0.2, h / 2 + 0.05)), (0.02, 0.42, h - 0.02), LOCK, rz=0.0, b=0).location = V((x - w / 2 + 0.01 - 0.0, -d / 2 - 0.21, h / 2 + 0.05))
                box(V((x - 0.05, 0.0, 1.62)), (0.25, 0.25, 0.15), mat("bag2", (0.25, 0.28, 0.2)), b=0)
                cyl(V((x, 0.05, 1.75)), 0.008, 0.25, DST, rot=(0, math.radians(90), 0), v=6)
                box(V((x + 0.05, 0.05, 1.15)), (0.2, 0.1, 0.55), mat("jacket", (0.18, 0.22, 0.32)), b=0)
                box(V((x, 0.0, 0.3)), (0.3, 0.3, 0.25), mat("boots", (0.15, 0.12, 0.1)), b=0)
            else:
                col(box(V((x, -d / 2 + 0.01, h / 2 + 0.05)), (w - 0.02, 0.02, h - 0.02), LOCK, b=0))
                for v in range(5): box(V((x, -d / 2, 1.55 + v * 0.04)), (0.25, 0.01, 0.012), DST, b=0)   # vents
                box(V((x + w / 2 - 0.08, -d / 2 - 0.02, 1.05)), (0.03, 0.03, 0.15), DST, b=0)        # handle
                box(V((x, -d / 2 - 0.005, 1.35)), (0.12, 0.005, 0.07), mat("tag", (0.92, 0.92, 0.9), grime=0), b=0)
    O["lockers"] = ("사물함 3칸", "소품", "locker", lambda: locker_bank())
    # ---------------------------------------------------------------- 책상
    def office_desk():
        W, D, H = 1.6, 0.8, 0.75
        col(box(V((0, 0, H - 0.02)), (W, D, 0.04), LAM, b=0))
        box(V((-W / 2 + 0.25, 0, (H - 0.04) / 2)), (0.45, D - 0.05, H - 0.04), DST, b=0)          # drawer pedestal
        for k in range(3): box(V((-W / 2 + 0.25, -D / 2 + 0.02, 0.12 + k * 0.22)), (0.42, 0.01, 0.19), STEEL, b=0); box(V((-W / 2 + 0.25, -D / 2, 0.2 + k * 0.22)), (0.12, 0.02, 0.02), BLK, b=0)
        col(box(V((W / 2 - 0.03, 0, (H - 0.04) / 2)), (0.04, D - 0.05, H - 0.04), DST, b=0))
        box(V((0.2, D / 2 - 0.04, 0.45)), (W - 0.6, 0.02, 0.5), DST, b=0)                         # modesty panel
    O["desk_office"] = ("사무용 책상", "소품", "laminate", office_desk)
    def school_desk(at=V((0, 0, 0))):
        col(box(at + V((0, 0, 0.72)), (0.65, 0.48, 0.025), WOODT, b=0))
        box(at + V((0, 0.02, 0.6)), (0.6, 0.4, 0.015), DST, b=0)                                    # book tray
        for sx in (-0.29, 0.29):
            for sy in (-0.2, 0.2): box(at + V((sx, sy, 0.36)), (0.03, 0.03, 0.72), DST, b=0)
    O["desk_school"] = ("학교 책상", "소품", "desktop", lambda: school_desk())
    # ---------------------------------------------------------------- 의자
    def office_chair(at=V((0, 0, 0)), rz=0.0):
        for k in range(5):
            a = k / 5 * math.tau + rz
            sbox(at + V((0, 0, 0.1)), at + V((math.cos(a) * 0.32, math.sin(a) * 0.32, 0.06)), 0.04, 0.03, BLK)
            sph(at + V((math.cos(a) * 0.32, math.sin(a) * 0.32, 0.03)), 0.03, BLK, (1, 1, 1), 1)
        cyl(at + V((0, 0, 0.3)), 0.03, 0.4, STEEL, v=10)
        box(at + V((0, 0, 0.5)), (0.48, 0.46, 0.08), FAB, rz=rz, b=0)
        bk = box(at + V((-math.sin(rz) * 0, 0, 0)) + V((math.cos(rz + math.pi / 2) * 0.24, math.sin(rz + math.pi / 2) * 0.24, 0.85)), (0.46, 0.06, 0.55), FAB, rz=rz, b=0)
        for sd in (-1, 1): box(at + V((math.cos(rz) * sd * 0.26, math.sin(rz) * sd * 0.26, 0.66)), (0.05, 0.3, 0.04), BLK, rz=rz, b=0)
    O["chair_office"] = ("사무용 의자", "소품", "fabric", lambda: office_chair())
    def folding_chair(at=V((0, 0, 0))):
        box(at + V((0, 0, 0.45)), (0.42, 0.4, 0.03), RED, b=0)
        box(at + V((0, 0.21, 0.78)), (0.4, 0.03, 0.25), RED, rx=-0.12, b=0)
        for sx in (-0.2, 0.2):
            sbox(at + V((sx, -0.2, 0.0)), at + V((sx, 0.22, 0.92)), 0.025, 0.025, STEEL)
            sbox(at + V((sx, 0.2, 0.0)), at + V((sx, -0.15, 0.45)), 0.025, 0.025, STEEL)
    O["chair_fold"] = ("접이식 의자", "소품", "chairred", lambda: folding_chair())
    def classroom():                                                                            # how they sit together
        for i in range(2):
            for j in range(2):
                school_desk(V((i * 1.1, j * 1.1, 0))); folding_chair(V((i * 1.1, j * 1.1 - 0.45, 0)))
        o_before = set(bpy.data.objects); office_desk()
        for o in set(bpy.data.objects) - o_before: o.location += V((-2.4, 0.6, 0))
        office_chair(V((-2.25, -0.15, 0)), 0.3)
        o_before = set(bpy.data.objects); locker_bank(3)
        for o in set(bpy.data.objects) - o_before: o.location += V((-2.2, 2.2, 0)); o.rotation_euler.z += math.pi
    O["room_demo"] = ("배치 예: 사무실·교실", "", "", classroom)
    CAM.update({"drum1": (0.9, -1.1, 0.8), "shelf_boxes": (0.6, -1.2, 0.9), "pallet_rack": (0.6, -1.2, 0.9), "window": (0.4, -1.2, 0.85),
                "window_broken": (-0.4, 1.2, 0.85), "lockers": (0.6, -1.1, 0.85), "desk_office": (0.7, -1.1, 0.75), "desk_school": (0.8, -1.1, 0.8), "shelf_closed": (0.6, -1.2, 0.9), "shelf_long": (0.5, -1.2, 0.9), "shelf_tall_frame": (0.6, -1.2, 0.9), "shelf_long_frame": (0.5, -1.2, 0.9),
                "chair_office": (0.8, -1.1, 0.8), "chair_fold": (0.8, -1.0, 0.8), "room_demo": (0.5, -1.1, 0.75), "drum_colors": (0.4, -1.1, 0.8)})
    return O

if __name__ == "__main__" and "render" in sys.argv:
    HERE = os.path.dirname(os.path.abspath(__file__))
    SRC = open(os.path.join(HERE, "maps", "zcity_v2.py")).read()
    G = {"__name__": "props"}
    exec(SRC[:SRC.index("# ---------------------------------------------------------------- ground")], G)
    O = define(G)
    os.makedirs("/tmp/props", exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x = 800; sc.render.resolution_y = 575
    sc.view_settings.view_transform = "Filmic"; sc.view_settings.look = "Medium High Contrast"
    sc.eevee.use_gtao = True; sc.eevee.taa_render_samples = 32; sc.eevee.use_soft_shadows = True; sc.eevee.use_ssr = True
    sc.eevee.shadow_cube_size = "1024"; sc.eevee.shadow_cascade_size = "2048"
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.72, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    FIG = G["mat"]("fig", (0.95, 0.5, 0.15), grime=0)
    only = [a for a in sys.argv[sys.argv.index("--") + 1:] if a in O]
    for oid in (only or O):
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        name, cat, main, fn = O[oid]
        random.seed(1); fn()
        vs = [o.matrix_world @ v.co for o in bpy.data.objects if o.type == "MESH" for v in o.data.vertices]
        mn = V((min(v.x for v in vs), min(v.y for v in vs), 0)); mx = V((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        G["box"](V((0, 0, -0.06)), (mx.x - mn.x + 12, mx.y - mn.y + 12, 0.1), G["mat"]("floorp", (0.4, 0.4, 0.4), grime=0.3, scale=1), b=0)
        fp = V((mx.x + 0.6, mx.y + 0.6, 0)) if (mx - mn).length < 3.0 else V((mn.x - 0.7, mn.y - 0.7, 0))   # (small props: the figure stands behind)
        G["cyl"](fp + V((0, 0, 0.9)), 0.25, 1.8, FIG, v=12); G["sph"](fp + V((0, 0, 1.95)), 0.2, FIG)
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.5; sc.collection.objects.link(sun)
        sun.data.angle = math.radians(3); sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
        ctr = (mn + mx) / 2; ctr.z = mx.z * 0.45; r = max((mx - mn).length * 1.1, 2.6)
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
        cam.data.lens = 35
        cc = CAM.get(oid, (0.85, -1.05)); r *= cc[2] if len(cc) > 2 else 1.0
        cam.location = ctr + V((r * cc[0], r * cc[1], r * 0.55))
        cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = "/tmp/props/%s.png" % oid
        bpy.ops.render.render(write_still=True)
        print("RENDER", oid)
