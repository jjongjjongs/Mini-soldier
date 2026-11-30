# 제작 · 맵 objects, 3rd batch: the rest of the list - cover pieces, a bus stop / fuel canopy, chain-link fence,
# broken wall, wide ramp / road marks / manhole, street props, trees / bushes / rocks. Same style as the zcity builders.
#   mockup: blender -b --python tools/blender/mapkit_v2.py -- render v3 [ids]   (-> /tmp/mk2/<id>.png)
import bpy, math, random
from mathutils import Vector as V

CAM = {}
SKIP = {"pole_demo"}               # mockup only (the game draws the wires itself)
SOLID = {"bush": 0, "road_marks": 0, "manhole": 0, "chain_fence": 2}   # default property: 0 decoration, 1 solid, 2 fence (stops bodies, not shots)
def define(g):
    box, cyl, sph, mat = g["box"], g["cyl"], g["sph"], g["mat"]
    CONC, CONC2, STEEL, BLK, GLASS, BRICK, YEL = g["CONC"], g["CONC2"], g["STEEL"], g["BLK"], g["GLASS"], g["BRICK"], g["YELLOW"]
    SAND, OLIVE, TYRE, WHITE, AWN, SIGN, RUST = g["SAND"], g["OLIVE"], g["TYRE"], g["WHITE"], g["AWN"], g["SIGN"], g["RUST"]
    RED = mat("redw", (0.75, 0.12, 0.1), 0.5, grime=0.3)
    WOOD = mat("pallet", (0.62, 0.48, 0.3), grime=0.45)
    LEAF = mat("leaf", (0.24, 0.42, 0.16), grime=0.35, scale=5); LEAF2 = mat("leaf2", (0.32, 0.5, 0.2), grime=0.35, scale=5)
    BARK = mat("bark", (0.22, 0.18, 0.14)); ROCK = mat("rock", (0.46, 0.45, 0.42), grime=0.5, scale=2)
    FENCE = mat("chain", (0.6, 0.62, 0.65), 0.4, 0.7, grime=0, alpha=0.35)
    O = {}

    def sandbag_run(a, b_, rows=4, lines=2):
        """a dense sandbag wall from a to b: bags 0.84 x 0.5 x 0.27 m overlapping 25 %, two lines thick, each row
        staggered by half a bag, the top row a little narrower - about 1.05 m high, no gaps to see through"""
        d = b_ - a; L = d.length; yaw = math.atan2(d.y, d.x); f = d.normalized(); sd = V((-f.y, f.x, 0)); step = 0.62
        for r in range(rows):
            nl = lines if r < rows - 1 else 1
            for li in range(nl):
                off = (li - (nl - 1) / 2) * 0.44
                n = int(L / step) + 1
                for k in range(n):
                    t = k * step + (step / 2 if (r + li) % 2 else 0.0)
                    if t > L: continue
                    p = a + f * t + sd * off + V((0, 0, 0.14 + r * 0.25))
                    o = sph(p, 0.42, SAND, (1.0, 0.6, 0.32), 1)                          # (low poly: a ring has ~140 bags)
                    o.rotation_euler = (random.uniform(-0.05, 0.05), random.uniform(-0.06, 0.06), yaw + random.uniform(-0.08, 0.08))
    def rail(a, b_, h=1.0, post=1.5):
        m = mat("rail", (0.55, 0.56, 0.58), 0.35, 0.8, grime=0.3); d = b_ - a; L = d.length; yaw = math.atan2(d.y, d.x)
        box((a + b_) / 2 + V((0, 0, h)), (L, 0.05, 0.05), m, rz=yaw, b=0)
        n = max(1, int(L / post))
        for k in range(n + 1): box(a + d * (k / n) + V((0, 0, h / 2)), (0.05, 0.05, h), m, b=0)

    # ---------------------------------------------------------------- 엄폐물
    def sandbag_corner(): sandbag_run(V((-2.0, 0, 0)), V((1.6, 0, 0))); sandbag_run(V((1.8, 0.2, 0)), V((1.8, 3.2, 0)))
    O["sandbag_corner"] = ("모래주머니 ㄱ자", "엄폐물", "sand", sandbag_corner)
    def sandbag_ring():
        n = 12
        for k in range(n):
            if k in (0, 1): continue                                                          # an opening to get in
            a0 = k / n * math.tau; a1 = (k + 1) / n * math.tau
            sandbag_run(V((math.cos(a0) * 2.2, math.sin(a0) * 2.2, 0)), V((math.cos(a1) * 2.2, math.sin(a1) * 2.2, 0)))
    O["sandbag_ring"] = ("모래주머니 원형 진지", "엄폐물", "sand", sandbag_ring)
    def sandbag_line(): sandbag_run(V((-2.0, 0, 0)), V((2.0, 0, 0)))
    O["sandbags"] = ("모래주머니 (일자)", "엄폐물", "sand", sandbag_line)          # replaces the sparse 1st-batch one (same id)
    def barrier_arm():
        box(V((-2.6, 0, 0.5)), (0.5, 0.5, 1.0), CONC, b=0.05); box(V((-2.6, 0, 1.05)), (0.3, 0.3, 0.1), BLK, b=0)
        for k in range(10): box(V((-2.2 + k * 0.45 + 0.22, 0, 0.95)), (0.45, 0.1, 0.1), RED if k % 2 else WHITE, b=0)   # the striped arm
        box(V((2.4, 0, 0.45)), (0.12, 0.12, 0.9), STEEL, b=0)
        box(V((-2.6, 0.45, 0.6)), (0.6, 0.4, 1.2), mat("booth", (0.3, 0.33, 0.22)), b=0.03)
    O["barrier_arm"] = ("차단봉", "엄폐물", "conc", barrier_arm)
    def hedgehog():
        for k in range(3):
            o = box(V((0, 0, 0.62)), (1.8, 0.14, 0.14), RUST, b=0)
            o.rotation_euler = (0, math.radians(35), k * math.tau / 3)
    O["hedgehog"] = ("철제 X자 장애물", "엄폐물", "rust", hedgehog)
    def pallets():
        for i, (x, y, h) in enumerate([(0, 0, 6), (1.25, 0.1, 4), (0.4, 1.1, 2)]):
            for k in range(h):
                z = 0.075 + k * 0.15
                box(V((x, y, z)), (1.2, 0.8, 0.03), WOOD, rz=0.05 * (k % 3), b=0)
                for s in (-0.35, 0, 0.35): box(V((x, y + s, z - 0.05)), (1.2, 0.1, 0.07), WOOD, rz=0.05 * (k % 3), b=0)
    O["pallets"] = ("팔레트 더미", "엄폐물", "pallet", pallets)
    def dumpster():
        G2 = mat("dump", (0.18, 0.36, 0.26), 0.6, 0.3)
        box(V((0, 0, 0.7)), (2.0, 1.2, 1.1), G2, b=0.05)
        box(V((0, 0.1, 1.3)), (2.04, 1.3, 0.08), G2, rx=-0.12, b=0)
        for x in (-0.7, 0.7): cyl(V((x, -0.5, 0.12)), 0.12, 0.08, TYRE, rot=(math.radians(90), 0, 0), v=12); cyl(V((x, 0.5, 0.12)), 0.12, 0.08, TYRE, rot=(math.radians(90), 0, 0), v=12)
        box(V((0, -0.61, 0.75)), (1.8, 0.04, 0.08), YEL, b=0)
    O["dumpster"] = ("대형 쓰레기통", "엄폐물", "dump", dumpster)
    # ---------------------------------------------------------------- 건물
    def bus_stop():
        for x in (-1.9, 1.9): box(V((x, 0.6, 1.3)), (0.1, 0.1, 2.6), STEEL, b=0)
        box(V((0, 0.9, 1.4)), (4.0, 0.06, 2.4), GLASS, b=0)                                   # glass back
        box(V((-2.0, 0.2, 1.4)), (0.06, 1.4, 2.4), GLASS, b=0)
        box(V((0, 0.2, 2.65)), (4.4, 1.8, 0.12), mat("bsroof", (0.2, 0.3, 0.45), 0.4, 0.5), b=0)
        box(V((0.2, 0.55, 0.45)), (2.6, 0.45, 0.08), mat("wood", (0.4, 0.3, 0.2)), b=0)
        box(V((1.6, 0.86, 1.6)), (1.1, 0.05, 1.6), SIGN[1], b=0)                              # lit ad panel
        box(V((-2.5, -0.5, 1.4)), (0.08, 0.08, 2.8), STEEL, b=0); box(V((-2.5, -0.5, 2.6)), (0.5, 0.05, 0.5), YEL, b=0)
    O["bus_stop"] = ("버스 정류장", "건물", "bsroof", bus_stop)
    def fuel_canopy():
        for x in (-4, 4):
            for y in (-2.5, 2.5): box(V((x, y, 2.4)), (0.4, 0.4, 4.8), WHITE, b=0.03)
        box(V((0, 0, 5.0)), (11, 7, 0.5), WHITE, b=0.06)
        box(V((0, -3.52, 5.0)), (11, 0.06, 0.35), RED, b=0); box(V((0, 3.52, 5.0)), (11, 0.06, 0.35), RED, b=0)
        for x in (-2, 2):                                                                      # pump islands
            box(V((x, 0, 0.1)), (1.2, 3.6, 0.2), CONC, b=0.03)
            for y in (-0.9, 0.9): box(V((x, y, 0.9)), (0.6, 0.45, 1.4), mat("pump", (0.85, 0.85, 0.82)), b=0.04); box(V((x, y - 0.23, 1.2)), (0.4, 0.02, 0.3), BLK, b=0)
    O["fuel_canopy"] = ("주유소 지붕", "건물", "white", fuel_canopy)
    CAM["fuel_canopy"] = (0.9, -1.0)
    # ---------------------------------------------------------------- 벽 · 담
    def chain_fence():
        for k in range(3): box(V((-2.0 + k * 2.0, 0, 1.2)), (0.06, 0.06, 2.4), STEEL, b=0)
        box(V((0, 0, 1.2)), (4.0, 0.02, 2.3), FENCE, b=0)
        box(V((0, 0, 2.38)), (4.0, 0.05, 0.05), STEEL, b=0)
        for k in range(10):                                                                    # razor wire on top
            bpy.ops.mesh.primitive_torus_add(major_radius=0.2, minor_radius=0.012, major_segments=12, minor_segments=4, location=(-1.8 + k * 0.4, 0, 2.6), rotation=(0, math.radians(90), 0))
            bpy.context.active_object.data.materials.append(STEEL)
    O["chain_fence"] = ("철망 펜스", "벽·담", "chain", chain_fence)
    def wall_broken():
        random.seed(12)
        heights = [3.0, 2.9, 2.6, 2.0, 1.3, 0.9, 1.1, 1.6]
        for k, h in enumerate(heights): box(V((-1.75 + k * 0.5, 0, h / 2)), (0.5, 0.3, h), BRICK, b=0)
        for k in range(10):
            s = random.uniform(0.15, 0.4)
            box(V((random.uniform(0.0, 2.4), random.uniform(-0.8, 0.8), s * 0.3)), (s, s * 0.8, s * 0.5), random.choice([BRICK, CONC2]), rz=random.uniform(0, 3), b=0)
        for k in range(3): box(V((0.6 + k * 0.4, 0, 1.6)), (0.04, 0.04, 1.4), RUST, rx=random.uniform(-.4, .4), b=0)
    O["wall_broken"] = ("무너진 벽", "벽·담", "brick", wall_broken)
    # ---------------------------------------------------------------- 바닥 · 도로
    def ramp_wide():
        me = bpy.data.meshes.new("rw"); W, L, H = 6.0, 7.0, 1.6
        vs = [(-L / 2, -W / 2, 0), (L / 2, -W / 2, 0), (L / 2, W / 2, 0), (-L / 2, W / 2, 0), (L / 2, -W / 2, H), (L / 2, W / 2, H)]
        fs = [(0, 3, 2, 1), (0, 1, 4), (3, 5, 2), (1, 2, 5, 4), (0, 4, 5, 3)]
        me.from_pydata(vs, [], fs); o = bpy.data.objects.new("rw", me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(CONC)
        for k in range(8): box(V((-L / 2 + 0.5 + k * 0.85, 0, (0.5 + k * 0.85) / L * H + 0.01)), (0.08, W - 0.4, 0.02), YEL, ry=-math.atan2(H, L), b=0)
    O["ramp_wide"] = ("넓은 경사로", "바닥·도로", "conc", ramp_wide)
    def road_marks():
        box(V((0, 0, -0.04)), (10, 8, 0.08), g["ASPH"], b=0)
        for k in range(4): box(V((-3.75 + k * 2.5, 0, 0.005)), (1.5, 0.15, 0.01), YEL, b=0)
        for y in (-3.6, 3.6): box(V((0, y, 0.005)), (10, 0.12, 0.01), mat("whl", (0.9, 0.9, 0.88), grime=0.4), b=0)
        for k in range(6): box(V((3.8, -2.5 + k * 1.0, 0.005)), (1.6, 0.5, 0.01), mat("zebra", (0.8, 0.8, 0.78), grime=0.5), b=0)
    O["road_marks"] = ("도로 (차선·횡단보도)", "바닥·도로", "asph", road_marks)
    def manhole():
        cyl(V((0, 0, 0.01)), 0.45, 0.02, mat("mh", (0.25, 0.25, 0.26), 0.5, 0.7), v=24)
        for k in range(4): box(V((-0.24 + k * 0.16, 0, 0.022)), (0.04, 0.6, 0.006), BLK, b=0)
    O["manhole"] = ("맨홀", "바닥·도로", "mh", manhole)
    # ---------------------------------------------------------------- 소품
    def vending():
        box(V((0, 0, 0.95)), (1.0, 0.8, 1.9), RED, b=0.04)
        box(V((-0.15, -0.41, 1.15)), (0.6, 0.02, 1.2), mat("vglass", (0.7, 0.85, 1.0), 0.1, 0, 2.0, grime=0), b=0)
        for r in range(4):
            for c in range(4): box(V((-0.37 + c * 0.15, -0.42, 0.7 + r * 0.28)), (0.08, 0.02, 0.18), random.choice(AWN + [WHITE]), b=0)
        box(V((0.33, -0.41, 1.1)), (0.2, 0.02, 0.4), BLK, b=0)
    O["vending"] = ("자판기", "소품", "redw", vending)
    def utility_pole():
        cyl(V((0, 0, 4.5)), 0.14, 9.0, mat("pole", (0.42, 0.4, 0.38), grime=0.4), v=10)
        box(V((0, 0, 8.4)), (2.4, 0.12, 0.12), mat("pole", (0.42, 0.4, 0.38)), b=0)
        for x in (-1.0, 0, 1.0): cyl(V((x, 0, 8.55)), 0.04, 0.18, WHITE, v=8)
        cyl(V((0.35, 0, 7.4)), 0.3, 0.7, mat("trafo", (0.5, 0.52, 0.54), 0.5, 0.6), v=14)
    O["utility_pole"] = ("전봇대", "소품", "pole", utility_pole)
    def pole_at(p, yaw=0.0):
        PM = mat("pole", (0.42, 0.4, 0.38), grime=0.4)
        cyl(p + V((0, 0, 4.5)), 0.14, 9.0, PM, v=10)
        box(p + V((0, 0, 8.4)), (2.4, 0.12, 0.12), PM, rz=yaw, b=0)
        for x in (-1.0, 0, 1.0): cyl(p + V((math.cos(yaw) * x, math.sin(yaw) * x, 8.55)), 0.04, 0.18, WHITE, v=8)
    def wire(a, b_, sag=0.6, n=14):
        """the game draws these itself: a sagging line between the same insulator on two neighbouring poles"""
        pts = [a.lerp(b_, i / n) - V((0, 0, sag * 4 * (i / n) * (1 - i / n))) for i in range(n + 1)]
        for i in range(n):
            d = pts[i + 1] - pts[i]
            o = box((pts[i] + pts[i + 1]) / 2, (d.length, 0.025, 0.025), BLK, b=0)
            o.rotation_euler = (0, -math.atan2(d.z, math.hypot(d.x, d.y)), math.atan2(d.y, d.x))
    def pole_demo():
        P = [V((0, 0, 0)), V((14, 3, 0)), V((26, -4, 0))]
        for i, p in enumerate(P):
            nb = P[i + 1] if i + 1 < len(P) else P[i - 1]
            pole_at(p, math.atan2((nb - p).y, (nb - p).x) + math.pi / 2)
        for i in range(len(P) - 1):
            a, b_ = P[i], P[i + 1]
            for x in (-1.0, 0, 1.0):
                ya = math.atan2((b_ - a).y, (b_ - a).x) + math.pi / 2
                wire(a + V((math.cos(ya) * x, math.sin(ya) * x, 8.62)), b_ + V((math.cos(ya) * x, math.sin(ya) * x, 8.62)))
    O["pole_demo"] = ("전봇대 3개 · 전선 자동 연결", "소품", "pole", pole_demo)
    CAM["pole_demo"] = (0.2, -1.0)
    def traffic_light():
        cyl(V((0, 0, 2.2)), 0.09, 4.4, mat("tl", (0.15, 0.15, 0.15)), v=8)
        box(V((1.2, 0, 4.4)), (2.4, 0.1, 0.1), mat("tl", (0.15, 0.15, 0.15)), b=0)
        box(V((2.2, 0, 4.0)), (0.35, 0.3, 1.0), BLK, b=0.04)
        for k, col in enumerate([(0.9, 0.1, 0.08), (0.3, 0.25, 0.05), (0.05, 0.25, 0.08)]):
            cyl(V((2.2, -0.16, 4.32 - k * 0.32)), 0.1, 0.04, mat("tl%d" % k, col, emit=(4.0 if k == 0 else 0.0), grime=0), rot=(math.radians(90), 0, 0), v=12)
    O["traffic_light"] = ("신호등", "소품", "tl", traffic_light)
    def billboard():
        for x in (-1.6, 1.6): box(V((x, 0, 2.0)), (0.15, 0.15, 4.0), STEEL, b=0)
        box(V((0, 0, 4.4)), (4.4, 0.15, 2.0), mat("billb", (0.95, 0.75, 0.2), 0.4, 0, 1.5, grime=0.2), b=0)
        box(V((0, -0.09, 4.4)), (3.8, 0.02, 1.4), mat("billc", (0.2, 0.5, 0.9), 0.4, 0, 1.0, grime=0.2), b=0)
    O["billboard"] = ("간판", "소품", "billb", billboard)
    def mailbox():
        box(V((0, 0, 0.55)), (0.5, 0.45, 1.1), RED, b=0.05); cyl(V((0, 0, 1.1)), 0.25, 0.45, RED, rot=(math.radians(90), 0, 0), v=16)
        box(V((0, -0.23, 0.85)), (0.3, 0.02, 0.05), BLK, b=0)
    O["mailbox"] = ("우체통", "소품", "redw", mailbox)
    def scaffold():
        P = mat("scaf", (0.6, 0.62, 0.64), 0.4, 0.7, grime=0.2)
        for x in (-2, 0, 2):
            for y in (-0.6, 0.6): cyl(V((x, y, 3.0)), 0.04, 6.0, P, v=8)
        for z in (0.1, 3.0, 6.0):
            box(V((0, 0, z)), (4.2, 1.3, 0.06), WOOD, b=0)                                       # plank floors (walk on at 3 m and 6 m)
            for y in (-0.6, 0.6): box(V((0, y, z + 1.0)), (4.1, 0.04, 0.04), YEL, b=0)
        for x in (-1, 1): box(V((x, 0.63, 1.5)), (2.0, 0.03, 0.03), P, ry=0.95, b=0)        # diagonal braces
        box(V((0, -0.66, 1.5)), (4.0, 0.02, 3.0), mat("mesh", (0.2, 0.6, 0.3), alpha=0.4, grime=0), b=0)   # green safety net
    O["scaffold"] = ("공사장 비계", "소품", "scaf", scaffold)
    def steel_flight(x0, y, rise, z0=0.0, width=1.4, run=0.28, step=0.2):
        """an open steel flight along +x from (x0, y) rising `rise` from z0 (treads, yellow stringers + hand rails)"""
        n = int(round(rise / step)); L = n * run
        for k in range(n): box(V((x0 + k * run + run / 2, y, z0 + (k + 1) * step - 0.03)), (run + 0.02, width, 0.05), STEEL, b=0)
        ang = math.atan2(rise, L)
        for sd in (-1, 1):
            mid = V((x0 + L / 2, y + sd * (width / 2 + 0.03), z0 + rise / 2))
            box(mid, (math.hypot(L, rise), 0.04, 0.18), YEL, ry=-ang, b=0)
            box(mid + V((0, 0, 0.95)), (math.hypot(L, rise), 0.04, 0.04), YEL, ry=-ang, b=0)
        g.setdefault("SLOPES", []).append([round(x0 - run, 3), round(y, 3), round(z0, 3), 0.0, round(L, 3), round(rise, 3), round(width, 3)])
        return L
    def scaffold_stairs():
        """a 8.4 x 2 m scaffold, decks at 3 m and 6 m, a two-flight steel stair along its side (landings onto each deck)"""
        P = mat("scaf", (0.6, 0.62, 0.64), 0.4, 0.7, grime=0.2)
        for x in (-4.2, -1.4, 1.4, 4.2):
            for y in (-1.0, 1.0): cyl(V((x, y, 3.1)), 0.05, 6.2, P, v=8)
        for z in (3.0, 6.0):
            box(V((0, 0, z - 0.04)), (8.5, 2.1, 0.08), WOOD, b=0)
            rail(V((-4.2, -1.05, z)), V((4.2, -1.05, z)))
            for x in (-4.2, 4.2): rail(V((x, -1.05, z)), V((x, 1.05, z)))
        rail(V((-3.0, 1.05, 6.0)), V((1.2, 1.05, 6.0)))                                    # stair side of the top deck: rail where no landing
        for x in (-2.8, 0, 2.8): box(V((x, -1.02, 1.5)), (2.8, 0.03, 0.03), P, ry=0.82, b=0)   # braces
        box(V((0, -1.08, 4.5)), (8.4, 0.02, 3.0), mat("mesh", (0.2, 0.6, 0.3), alpha=0.4, grime=0), b=0)   # safety net on the street side
        y = 2.25                                                                            # clear of the scaffold posts (bots' path width)
        steel_flight(-9.4, y, 3.0)                                                          # ground -> 3 m
        box(V((-4.1, 2.0, 2.97)), (2.2, 1.9, 0.06), STEEL, b=0)                             # landing 1, touching the 3 m deck
        steel_flight(-3.0, y, 3.0, z0=3.0)                                                  # 3 m -> 6 m
        box(V((2.3, 2.0, 5.97)), (2.2, 1.9, 0.06), STEEL, b=0)                              # landing 2, touching the 6 m deck
        for (xa, xb, z) in [(-5.2, -3.0, 3.0), (1.2, 3.4, 6.0)]: rail(V((xa, 2.97, z)), V((xb, 2.97, z)))
        rail(V((3.4, 1.05, 6.0)), V((3.4, 2.97, 6.0)))
        for x in (-5.2, -3.0, 1.2, 3.4): cyl(V((x, 2.95, (3.0 if x < 0 else 6.0) / 2)), 0.05, 3.0 if x < 0 else 6.0, P, v=8)   # landing legs
    O["scaffold_stairs"] = ("공사장 비계 + 계단", "소품", "scaf", scaffold_stairs)
    CAM["scaffold_stairs"] = (-0.35, 1.25)
    # ---------------------------------------------------------------- 개구 (concrete box passage on the ground: 2.4 m wide, 2.6 m high inside)
    TC = mat("tunnel", (0.5, 0.49, 0.46), grime=0.5); TIN = mat("tunin", (0.36, 0.35, 0.33), grime=0.5)
    W_, H_, T_ = 2.4, 2.6, 0.3                                                             # inside width / height, wall
    def tube(x0, x1, y0=None, y1=None, axis="x", walls=(True, True), roof=True):
        """a straight run of passage along x (or y) from x0 to x1: floor, two walls, roof, a lamp strip"""
        if axis == "x":
            L = x1 - x0; c = (x0 + x1) / 2
            box(V((c, 0, 0.05)), (L, W_ + 2 * T_, 0.1), TIN, b=0)
            for sd, w in zip((-1, 1), walls):
                if w: box(V((c, sd * (W_ / 2 + T_ / 2), H_ / 2)), (L, T_, H_), TC, b=0)
            if roof: box(V((c, 0, H_ + T_ / 2)), (L, W_ + 2 * T_, T_), TC, b=0.04)
            box(V((c, 0, H_ - 0.03)), (L - 0.4, 0.12, 0.05), mat("tlamp", (1, 0.85, 0.6), emit=2.0, grime=0), b=0)
        else:
            L = x1 - x0; c = (x0 + x1) / 2
            box(V((0, c, 0.05)), (W_ + 2 * T_, L, 0.1), TIN, b=0)
            for sd, w in zip((-1, 1), walls):
                if w: box(V((sd * (W_ / 2 + T_ / 2), c, H_ / 2)), (T_, L, H_), TC, b=0)
            if roof: box(V((0, c, H_ + T_ / 2)), (W_ + 2 * T_, L, T_), TC, b=0.04)
            box(V((0, c, H_ - 0.03)), (0.12, L - 0.4, 0.05), mat("tlamp", (1, 0.85, 0.6), emit=2.0, grime=0), b=0)
    def tunnel_straight(roof=True): tube(-3.0, 3.0, roof=roof)
    O["tunnel_straight"] = ("개구 · 직선 6m", "바닥·도로", "tunnel", tunnel_straight)
    CAM["tunnel_straight"] = (1.25, -0.45)
    def tunnel_corner(roof=True):
        """a 3 x 3 m corner cell: open to -x and +y, closed on +x and -y"""
        S = W_ + 2 * T_
        box(V((0, 0, 0.05)), (S, S, 0.1), TIN, b=0)
        box(V((S / 2 - T_ / 2, 0, H_ / 2)), (T_, S, H_), TC, b=0)
        box(V((0, -S / 2 + T_ / 2, H_ / 2)), (S, T_, H_), TC, b=0)
        box(V((-S / 2 + T_ / 2, S / 2 - T_ / 2, H_ / 2)), (T_, T_, H_), TC, b=0)              # inner corner post
        if roof: box(V((0, 0, H_ + T_ / 2)), (S, S, T_), TC, b=0.04)
        box(V((0, 0, H_ - 0.03)), (0.5, 0.5, 0.05), mat("tlamp", (1, 0.85, 0.6), emit=2.0, grime=0), b=0)
    O["tunnel_corner"] = ("개구 · ㄱ자", "바닥·도로", "tunnel", tunnel_corner)
    CAM["tunnel_corner"] = (-0.95, 0.95)
    def tunnel_entrance(roof=True):
        """a 3 m end piece: the passage (open to -x) and a portal at +x: thick header and jambs, hazard stripes, exit sign"""
        tube(-1.5, 1.5, roof=roof)
        S = W_ + 2 * T_
        box(V((1.6, 0, H_ + 0.35)), (0.5, S + 0.6, 0.7), TC, b=0.05)                        # header
        for sd in (-1, 1):
            box(V((1.6, sd * (W_ / 2 + 0.3), H_ / 2)), (0.5, 0.6, H_), TC, b=0.04)          # portal jambs
        for k in range(8): box(V((1.86, -1.05 + k * 0.3, H_ + 0.35)), (0.02, 0.15, 0.6), YEL if k % 2 else BLK, b=0)
        box(V((1.86, 0, H_ + 0.85)), (0.02, 1.4, 0.3), mat("tsign", (0.1, 0.6, 0.3), emit=1.5, grime=0), b=0)   # green exit sign
    O["tunnel_entrance"] = ("개구 · 입·출구", "바닥·도로", "tunnel", tunnel_entrance)
    def tunnel_demo(roof=True):
        """entrance -> 6 m -> corner -> 6 m -> exit (the pieces snapped together on the 1.5 m module)"""
        import mathutils
        def place(fn, loc, rz):
            before = set(bpy.data.objects); fn(roof)
            for o in set(bpy.data.objects) - before:
                o.matrix_world = mathutils.Matrix.Translation(loc) @ mathutils.Matrix.Rotation(rz, 4, "Z") @ o.matrix_world
        place(tunnel_entrance, V((-6.0, 0, 0)), math.pi)                                    # portal facing -x
        place(tunnel_straight, V((-1.5, 0, 0)), 0.0)
        place(tunnel_corner, V((3.0, 0, 0)), 0.0)
        place(tunnel_straight, V((3.0, 4.5, 0)), math.pi / 2)
        place(tunnel_entrance, V((3.0, 9.0, 0)), math.pi / 2)                               # portal facing +y
    O["tunnel_demo"] = ("개구 조립 예: 입구 → 직선 → ㄱ자 → 직선 → 출구", "바닥·도로", "tunnel", tunnel_demo)
    O["tunnel_demo_cut"] = ("같은 조립 · 지붕 빼고 본 안쪽", "바닥·도로", "tunnel", lambda: tunnel_demo(False))
    CAM["tunnel_demo"] = (-1.0, -0.6); CAM["tunnel_demo_cut"] = (-1.0, -0.6)
    SKIP.update({"tunnel_demo", "tunnel_demo_cut"})
    # ---------------------------------------------------------------- 자연
    def tree_leafy():
        random.seed(21)
        cyl(V((0, 0, 1.6)), 0.22, 3.2, BARK, v=8)
        for k in range(9):
            a = random.uniform(0, math.tau); r = random.uniform(0.3, 1.3)
            sph(V((math.cos(a) * r, math.sin(a) * r, random.uniform(3.2, 4.8))), random.uniform(0.9, 1.4), random.choice([LEAF, LEAF2]), (1, 1, 0.8), 2)
    O["tree_leafy"] = ("잎 있는 나무", "자연", "leaf", tree_leafy)
    def bush():
        random.seed(22)
        for k in range(7): sph(V((random.uniform(-0.9, 0.9), random.uniform(-0.6, 0.6), random.uniform(0.35, 0.7))), random.uniform(0.45, 0.7), random.choice([LEAF, LEAF2]), (1, 1, 0.75), 2)
    O["bush"] = ("덤불", "자연", "leaf", bush)
    def rocks():
        random.seed(23)
        for (x, y, s) in [(0, 0, 1.0), (1.2, 0.4, 0.6), (-0.9, 0.6, 0.45)]:
            o = sph(V((x, y, s * 0.55)), s, ROCK, (1.2, 1.0, 0.75), 2)
            for v in o.data.vertices: v.co *= random.uniform(0.85, 1.12)
            for p in o.data.polygons: p.use_smooth = False
    O["rocks"] = ("바위", "자연", "rock", rocks)
    return O
