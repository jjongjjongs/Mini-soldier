# 제작 · 맵 mockup: terrain pieces per ground (sand / grass / snow / rock) and jump-map pieces.
#   blender -b --python tools/blender/mapkit_terrain.py -- render [ids]     -> /tmp/terr/<id>.png
import bpy, math, os, random, sys
from mathutils import Vector as V

CAM = {}
def define(g):
    box, cyl, sph, mat = g["box"], g["cyl"], g["sph"], g["mat"]
    SAND = mat("t_sand", (0.86, 0.72, 0.5), 0.95, grime=0.12, scale=2); SANDD = mat("t_sandd", (0.74, 0.58, 0.38), 0.95, grime=0.1)
    ROCK = mat("t_rock", (0.48, 0.45, 0.42), 0.9, grime=0.35, scale=4); ROCKR = mat("t_rockr", (0.66, 0.42, 0.3), 0.9, grime=0.3, scale=4)
    GRASS = mat("t_grass", (0.33, 0.5, 0.22), 0.95, grime=0.25, scale=3); TUFT = mat("t_tuft", (0.42, 0.58, 0.25), 0.9, grime=0.1)
    SNOW = mat("t_snow", (0.92, 0.94, 0.97), 0.7, grime=0.06, scale=2); ICE = mat("t_ice", (0.7, 0.82, 0.9), 0.2, grime=0.05)
    BARK = mat("t_bark", (0.34, 0.24, 0.16), 0.95, grime=0.3); NEED = mat("t_need", (0.16, 0.3, 0.2), 0.9, grime=0.2)
    CACT = mat("t_cact", (0.3, 0.48, 0.28), 0.8, grime=0.15); WOODL = mat("t_logend", (0.7, 0.55, 0.36), 0.9, grime=0.2)
    DIRT = mat("t_dirt", (0.42, 0.33, 0.24), 0.95, grime=0.3)
    # jump pieces: bright, readable, one colour per kind
    JP = mat("j_plat", (0.95, 0.62, 0.15), 0.5, grime=0.05); JP2 = mat("j_plat2", (0.25, 0.62, 0.95), 0.5, grime=0.05)
    JW = mat("j_white", (0.92, 0.92, 0.9), 0.5, grime=0.05); JG = mat("j_green", (0.3, 0.8, 0.4), 0.5, grime=0.05)
    JR = mat("j_red", (0.9, 0.25, 0.2), 0.5, grime=0.05); JD = mat("j_dark", (0.2, 0.21, 0.23), 0.5, 0.4, grime=0.05)
    JCR = mat("j_crack", (0.8, 0.72, 0.55), 0.8, grime=0.25)
    def mesh(vs, fs, m, smooth=True):
        me = bpy.data.meshes.new("m"); me.from_pydata(vs, [], fs); me.validate()
        o = bpy.data.objects.new("m", me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(m)
        if smooth:
            for p in o.data.polygons: p.use_smooth = True
        return o
    def terrain(w, d, f, m, at=(0, 0), seed=1, rough=0.12, rings=24, segs=60, fxy=None):
        rnd = random.Random(seed); ph = [rnd.uniform(0, 6) for _ in range(4)]
        vs = [(at[0], at[1], f(0.0, 0.0, 0.0))]; fs = []
        for i in range(1, rings + 1):
            r = i / rings
            for k in range(segs):
                a = k / segs * math.tau; wob = 1.0 + rough * math.sin(a * 3 + ph[0]) + rough * 0.5 * math.sin(a * 5 + ph[1])
                x = math.cos(a) * r * wob * w / 2; y = math.sin(a) * r * wob * d / 2
                vs.append((x + at[0], y + at[1], f(r, x, y)))
        for k in range(segs): fs.append([0, 1 + k, 1 + (k + 1) % segs])
        for i in range(rings - 1):
            o0 = 1 + i * segs; o1 = o0 + segs
            for k in range(segs): fs.append([o0 + k, o1 + k, o1 + (k + 1) % segs, o0 + (k + 1) % segs])
        return mesh(vs, fs, m)
    def bell(h, p=1.2): return lambda r, x, y: h * (0.5 + 0.5 * math.cos(math.pi * min(r, 1.0))) ** p
    def rock(c, s, m=ROCK, seed=0):                                  # a lumpy boulder (displaced ico sphere)
        rnd = random.Random(seed)
        o = sph(c, 1.0, m, s, 2)
        for v in o.data.vertices:
            n = v.co.normalized(); v.co += n * rnd.uniform(-0.18, 0.12)
        for p in o.data.polygons: p.use_smooth = False
        return o
    O = {}
    # ================================================================ 모래 · 사막
    def dune():
        # asymmetric dune: long windward slope (walkable, ~15°), steeper lee side (~30°), wind ripples
        def f(r, x, y):
            s = 2.4 * (0.5 + 0.5 * math.cos(math.pi * min(r, 1.0))) ** 1.1
            lee = 1.0 + 0.35 * max(0.0, x / 7.0)
            return s * (1.0 + 0.25 * math.tanh(-x / 3.0)) / lee + 0.025 * math.sin(x * 4.0 + y * 0.6) * (1 - r)
        terrain(16, 11, f, SAND, seed=3, rough=0.1)
    O["sand_dune"] = ("모래 언덕", "16×11m · 높이 2.4m · 걸어서 오름 (완만한 쪽 15°)", "walk", dune)
    def mesa():
        # sandstone outcrop: layered, one side broken into steps you can jump up (0.6-1.0 m), flat top
        lv = [(0, 4.6, 3.4), (1.0, 4.0, 3.0), (2.0, 3.3, 2.6), (2.9, 2.7, 2.2)]
        for k, (z, rx, ry) in enumerate(lv):
            o = cyl(V((0, 0, z + 0.5)), 1.0, 1.0, ROCKR if k % 2 == 0 else SANDD, v=9); o.scale = (rx, ry, 1)
            for p in o.data.polygons: p.use_smooth = False
        for k in range(3):
            rock(V((-4.6 + k * 0.9, -2.6 + k * 0.5, 0.35 + k * 0.45)), (0.9, 0.8, 0.45 + k * 0.22), ROCKR, k)
    O["sandstone"] = ("사암 바위산", "9×7m · 높이 3.9m · 계단식 바위로 점프해서 오름", "jump", mesa)
    def cactus():
        def arm(base, side, h):
            cyl(base + V((side * 0.35, 0, 0)), 0.16, 0.7, CACT, rot=(0, math.pi / 2, 0), v=10)
            cyl(base + V((side * 0.68, 0, h / 2)), 0.16, h, CACT, v=10); sph(base + V((side * 0.68, 0, h)), 0.16, CACT)
        cyl(V((0, 0, 1.3)), 0.28, 2.6, CACT, v=12); sph(V((0, 0, 2.6)), 0.28, CACT)
        arm(V((0, 0, 1.1)), 1, 0.9); arm(V((0, 0, 1.5)), -1, 0.7)
        for k in range(6): rock(V((math.cos(k) * 1.1, math.sin(k * 1.7) * 0.9, 0.1)), (0.25, 0.2, 0.15), SANDD, k)
    O["cactus"] = ("선인장", "높이 2.9m · 얇아서 엄폐는 몸 일부만", "prop", cactus)
    # ================================================================ 풀 · 숲
    def grass_hill():
        terrain(18, 13, bell(2.8, 1.3), GRASS, seed=5, rough=0.14)
        random.seed(4)
        for k in range(70):
            a = random.uniform(0, math.tau); r = random.uniform(0, 0.92); x = math.cos(a) * 9 * r; y = math.sin(a) * 6.5 * r
            z = 2.8 * (0.5 + 0.5 * math.cos(math.pi * r)) ** 1.3
            for j in range(3): box(V((x + j * 0.05, y, z + 0.1)), (0.035, 0.035, 0.24), TUFT, rx=random.uniform(-.5, .5), ry=random.uniform(-.5, .5), b=0)
        rock(V((5.5, -2.5, 0.35)), (0.9, 0.7, 0.55), ROCK, 2); rock(V((-6.0, 2.8, 0.3)), (0.7, 0.6, 0.45), ROCK, 3)
    O["grass_hill"] = ("풀 언덕", "18×13m · 높이 2.8m · 걸어서 오름 (최대 25°)", "walk", grass_hill)
    def boulders():
        rock(V((0, 0, 0.9)), (1.6, 1.3, 1.1), ROCK, 1); rock(V((1.9, 0.6, 0.6)), (1.0, 0.9, 0.75), ROCK, 2)
        rock(V((-1.6, 0.9, 0.45)), (0.8, 0.7, 0.5), ROCK, 3); rock(V((0.8, -1.5, 0.35)), (0.6, 0.55, 0.4), ROCK, 4)
    O["boulders"] = ("바위 무더기", "5×4m · 높이 2m · 엄폐 · 작은 바위 밟고 점프", "cover", boulders)
    def log():
        o = cyl(V((0, 0, 0.42)), 0.42, 6.0, BARK, rot=(0, math.pi / 2, 0.15), v=14)
        for s in (-1, 1):
            e = cyl(V((s * 2.97 * math.cos(0.15), s * 2.97 * math.sin(0.15), 0.42)), 0.4, 0.04, WOODL, rot=(0, math.pi / 2, 0.15), v=14)
        cyl(V((1.2, 0.6, 0.55)), 0.1, 1.1, BARK, rot=(0.9, 0.4, 0.0), v=6)
        for k in range(5): box(V((-2 + k, 0.55 + (k % 2) * 0.1, 0.06)), (0.3, 0.3, 0.12), TUFT, rz=k, b=0)
    O["log"] = ("쓰러진 통나무", "6m · 높이 0.85m · 엎드리면 엄폐, 걸어 넘기 X(점프)", "cover", log)
    def stone_wall():
        random.seed(11)
        for row in range(4):
            x = -3.0 + (0.25 if row % 2 else 0.0)
            while x < 3.0:
                w = random.uniform(0.45, 0.8)
                rock(V((x + w / 2, random.uniform(-0.05, 0.05), 0.16 + row * 0.27)), (w / 2, 0.28, 0.15), ROCK, int(x * 10 + row))
                x += w + 0.03
    O["stone_wall"] = ("돌담", "6m · 높이 1.1m · 허리 높이 엄폐 · 점프로 넘음", "cover", stone_wall)
    # ================================================================ 눈
    def snow_drift():
        terrain(15, 10, bell(1.9, 1.0), SNOW, seed=7, rough=0.18)
        rock(V((3.5, 1.5, 0.5)), (0.9, 0.8, 0.6), ROCK, 5); o = sph(V((3.5, 1.5, 1.0)), 1.0, SNOW, (0.85, 0.7, 0.25), 2)
        rock(V((-4.5, -1.8, 0.3)), (0.6, 0.5, 0.4), ICE, 6)
    O["snow_drift"] = ("눈 언덕", "15×10m · 높이 1.9m · 걸어서 오름 · 발자국 소리 다름(선택)", "walk", snow_drift)
    def pine():
        cyl(V((0, 0, 0.9)), 0.2, 1.8, BARK, v=10)
        for k, (z, r) in enumerate([(1.3, 1.5), (2.3, 1.2), (3.2, 0.9), (4.0, 0.6)]):
            n = cyl(V((0, 0, z + 0.55)), r, 1.4, NEED, v=12, r2=0.05); n["vis"] = True
            o = cyl(V((0, 0, z + 0.72)), r * 0.85, 0.5, SNOW, v=12, r2=0.15); o["vis"] = True
        o = sph(V((0.6, 0.4, 0.05)), 0.6, SNOW, (1.2, 1, 0.2), 2); o["vis"] = True
    O["pine_snow"] = ("눈 쌓인 소나무", "높이 5m · 줄기만 충돌 · 가지는 시야 가림", "prop", pine)
    def ice_rock():
        for k, (x, y, s) in enumerate([(0, 0, 1.2), (1.4, 0.5, 0.8), (-1.2, 0.6, 0.7)]):
            rock(V((x, y, s * 0.7)), (s, s * 0.8, s * 0.75), ROCK, 10 + k)
            sph(V((x, y, s * 1.3)), s * 0.9, SNOW, (1.0, 0.9, 0.3), 2)
        o = cyl(V((0.6, -1.4, 0.04)), 1.2, 0.06, ICE, v=20); o.scale = (1.4, 0.8, 1)
    O["snow_rocks"] = ("눈 덮인 바위", "4×3m · 높이 2m · 엄폐 · 빙판(미끄럼 X, 보기용)", "cover", ice_rock)
    # ================================================================ 흙 · 절벽
    def cliff():
        # 8 m long rock wall, 5 m high, broken face; walkable top; not climbable (no ladder = no way up)
        rnd = random.Random(9); vs = []; fs = []; nx = 24; nz = 10
        for j in range(nz + 1):
            for i in range(nx + 1):
                x = -4 + 8 * i / nx; z = 5.0 * j / nz
                y = -0.6 * (1 - j / nz) + rnd.uniform(-0.25, 0.25) + 0.3 * math.sin(x * 1.3 + z)
                vs.append((x, y, z))
        for j in range(nz):
            for i in range(nx): a = j * (nx + 1) + i; fs.append([a, a + 1, a + nx + 2, a + nx + 1])
        o = mesh(vs, fs, ROCK, False)
        box(V((0, 1.6, 2.5)), (8.0, 3.2, 5.0), ROCK, b=0)                 # body behind the face
        box(V((0, 1.6, 5.05)), (8.2, 3.4, 0.12), GRASS, b=0)               # grassy top
        for k in range(5): rock(V((-3.5 + k * 1.7, -1.1, 0.3)), (0.5, 0.45, 0.35), ROCK, 20 + k)
    O["cliff"] = ("절벽", "8×3m · 높이 5m · 못 오름 (사다리·경사로와 같이)", "wall", cliff)
    def dirt_ramp():
        def f(r, x, y): return max(0.0, min(2.0, (x + 5.0) / 10.0 * 2.0)) * (1 - max(0, r - 0.85) / 0.15) if r < 1 else 0.0
        vs = []; fs = []
        for j in range(11):
            for i in range(21):
                x = -5 + 10 * i / 20; y = -2.0 + 4.0 * j / 10
                z = 2.0 * i / 20 * (1.0 - (abs(y) / 2.0) ** 6) + 0.03 * math.sin(x * 3 + y * 2)
                vs.append((x, y, max(z, 0.0)))
        for j in range(10):
            for i in range(20): a = j * 21 + i; fs.append([a, a + 1, a + 22, a + 21])
        mesh(vs, fs, DIRT)
        box(V((5.6, 0, 1.0)), (1.2, 4.2, 2.0), DIRT, b=0)
        for k in range(8): rock(V((random.uniform(-4, 4), random.choice((-2.2, 2.2)), 0.15)), (0.3, 0.25, 0.2), ROCK, 30 + k)
    O["dirt_ramp"] = ("흙 비탈", "10×4m · 높이 2m · 걸어서 오름 (11°) · 절벽 위로 잇기", "walk", dirt_ramp)
    # ================================================================ 점프맵
    def plats():
        for k, (x, z, s, m) in enumerate([(0, 0.3, 3.0, JP), (3.4, 1.2, 2.0, JP2), (6.0, 2.1, 1.4, JP), (8.2, 3.0, 1.0, JP2)]):
            box(V((x, 0, z)), (s, s, 0.3), m, b=0.05)
            box(V((x, 0, z - 0.2)), (s * 0.92, s * 0.92, 0.1), JD, b=0)
    O["jp_square"] = ("사각 발판 (3·2·1.4·1m)", "공중에 띄워 배치 · 간격 2m 이하 = 점프로 건넘", "jump", plats)
    def rounds():
        for k, (x, y, z, r) in enumerate([(0, 0, 0.6, 1.3), (2.8, 1.0, 1.4, 1.0), (4.8, -0.6, 2.2, 0.8), (6.6, 0.6, 3.0, 0.6)]):
            cyl(V((x, y, z)), r, 0.3, JG if k % 2 == 0 else JW, v=28)
            cyl(V((x, y, z - 0.22)), r * 0.9, 0.14, JD, v=28)
    O["jp_round"] = ("원형 발판 (지름 2.6·2·1.6·1.2m)", "작을수록 어려움", "jump", rounds)
    def pillars():
        for k in range(6):
            h = 1.0 + k * 0.9
            cyl(V((k * 1.9, 0, h / 2)), 0.45, h, JW if k % 2 == 0 else JP2, v=18)
            cyl(V((k * 1.9, 0, h + 0.05)), 0.5, 0.1, JR, v=18)
    O["jp_pillar"] = ("기둥 발판 (1~5.5m, 높이 조절)", "지름 0.9m · 사다리처럼 길이 조절", "jump", pillars)
    def beam():
        box(V((0, 0, 2.0)), (8.0, 0.35, 0.25), JP, b=0.03)
        for x in (-4.0, 4.0): box(V((x, 0, 1.0)), (1.6, 1.6, 2.0), JD, b=0.05)
    O["jp_beam"] = ("외나무 다리 (폭 0.35m)", "길이 4·8·12m · 떨어지면 아래로", "jump", beam)
    def sky_stairs():
        for k in range(7):
            box(V((k * 1.5, (k % 2) * 0.9 - 0.45, 0.4 + k * 0.6)), (1.1, 1.1, 0.25), JW if k % 2 else JP2, b=0.04)
    O["jp_steps"] = ("공중 계단", "한 칸 높이 0.6m · 간격 1.5m · 지그재그", "jump", sky_stairs)
    def bounce():
        cyl(V((0, 0, 0.15)), 1.0, 0.3, JD, v=24); cyl(V((0, 0, 0.32)), 0.85, 0.06, JG, v=24)
        for k in range(8):
            a = k / 8 * math.tau; cyl(V((math.cos(a) * 0.92, math.sin(a) * 0.92, 0.2)), 0.05, 0.3, JW, v=6)
        for k in range(3): cyl(V((0, 0, 0.9 + k * 0.45)), 0.5 - k * 0.12, 0.04, JG, v=24)    # (arrows of air, mockup only)
    O["jp_bounce"] = ("점프대 ★", "밟으면 높이 튀어오름 (4m) · 새 동작 코드 필요", "code", bounce)
    def mover():
        box(V((0, 0, 1.5)), (2.2, 2.2, 0.3), JP2, b=0.05)
        for x in (-3.5, 3.5): cyl(V((x, 0, 1.5)), 0.08, 0.08, JR, v=8); box(V((x, 0, 1.5)), (0.1, 0.1, 0.1), JR, b=0)
        box(V((0, 0, 1.5)), (7.0, 0.04, 0.04), JR, b=0)                     # its track (shown in the editor only)
        for x in (-2.2, 2.2): box(V((x, 0, 1.5)), (2.2, 2.2, 0.3), mat("j_ghost", (0.25, 0.62, 0.95), alpha=0.25), b=0)
    O["jp_move"] = ("움직이는 발판 ★", "좌우/상하 왕복 · 거리·속도 조절 · 새 동작 코드 필요", "code", mover)
    def crumble():
        box(V((0, 0, 1.0)), (2.0, 2.0, 0.3), JCR, b=0.04)
        for k in range(6): box(V((random.uniform(-0.8, 0.8), random.uniform(-0.8, 0.8), 1.16)), (0.6, 0.02, 0.01), JD, rz=random.uniform(0, 3), b=0)
        for k in range(5): box(V((3.0 + random.uniform(-0.6, 0.6), random.uniform(-0.6, 0.6), 0.2 + k * 0.15)), (0.4, 0.35, 0.2), JCR, rz=k, b=0)
    O["jp_crumble"] = ("부서지는 발판 ★", "밟고 1초 뒤 무너짐 · 5초 뒤 다시 생김 · 새 동작 코드 필요", "code", crumble)
    def flags():
        for k, (x, m, lab) in enumerate([(0, JG, 0), (3.0, JP, 1), (6.0, JR, 2)]):
            cyl(V((x, 0, 0.05)), 0.9, 0.1, m, v=24)
            cyl(V((x, 0, 1.3)), 0.04, 2.6, JW, v=8)
            box(V((x + 0.45, 0, 2.3)), (0.9, 0.03, 0.55), m, b=0)
    O["jp_flags"] = ("시작 · 체크포인트 · 골 ★", "떨어지면 마지막 체크포인트로 · 기록 측정 · 점프맵 모드 필요", "code", flags)
    # ================================================================ 모래 벽 (adobe / sandstone)
    def sand_wall(L=4.1, H=2.6, T=0.45):
        ADO = mat("t_adobe", (0.8, 0.64, 0.44), 0.95, grime=0.3, scale=2.5); BRK = mat("t_mudbrick", (0.7, 0.52, 0.34), 0.95, grime=0.25)
        box(V((0, 0, H / 2)), (L, T, H), ADO, b=0.06)
        rnd = random.Random(int(L * 10 + H))
        for k in range(6):                                                   # plaster fallen off: mud bricks show
            x = rnd.uniform(-L / 2 + 0.4, L / 2 - 0.4); z = rnd.uniform(0.3, H - 0.4)
            for j in range(3):
                for i in range(2):
                    b = box(V((x + i * 0.27 + (j % 2) * 0.13, -T / 2 - 0.012, z + j * 0.12)), (0.24, 0.03, 0.1), BRK, b=0); b["vis"] = True
        for k in range(int(L / 0.6)):                                         # worn, uneven top
            box(V((-L / 2 + 0.3 + k * 0.6, 0, H + rnd.uniform(0.0, 0.08))), (0.62, T + 0.04, 0.14), ADO, rz=rnd.uniform(-0.03, 0.03), b=0)
    O["sand_wall"] = ("모래 벽 (흙벽돌)", "4.1m · 높이 2.6m · 벽돌 벽과 같은 크기", "wall", sand_wall)
    O["sand_wall_low"] = ("낮은 모래 벽", "4m · 높이 1.1m · 허리 엄폐", "cover", lambda: sand_wall(4.0, 1.1, 0.4))
    # ---- single pieces for the catalogue (sizes / heights / lengths as separate pieces)
    def sq(s, m): box(V((0, 0, 0.15)), (s, s, 0.3), m, b=0.05); box(V((0, 0, -0.05)), (s * 0.92, s * 0.92, 0.1), JD, b=0)
    def rd(r, m): cyl(V((0, 0, 0.15)), r, 0.3, m, v=28); cyl(V((0, 0, -0.07)), r * 0.9, 0.14, JD, v=28)
    def pil(h): cyl(V((0, 0, h / 2)), 0.45, h, JW, v=18); cyl(V((0, 0, h + 0.05)), 0.5, 0.1, JR, v=18)
    def bm(L): box(V((0, 0, 0.125)), (L, 0.35, 0.25), JP, b=0.03)
    for s, m in ((3.0, JP), (2.0, JP2), (1.4, JP), (1.0, JP2)): O["jp_sq_%d" % round(s * 10)] = ("사각 발판 %gm" % s, "", "jump", (lambda s=s, m=m: sq(s, m)))
    for d, m in ((2.6, JG), (2.0, JW), (1.6, JG), (1.2, JW)): O["jp_rd_%d" % round(d * 10)] = ("원형 발판 지름 %gm" % d, "", "jump", (lambda d=d, m=m: rd(d / 2, m)))
    for h in (1.0, 2.0, 3.0, 4.0, 5.5): O["jp_pil_%d" % round(h * 10)] = ("기둥 발판 %gm" % h, "", "jump", (lambda h=h: pil(h)))
    for L in (4, 8, 12): O["jp_beam_%d" % L] = ("외나무 다리 %dm" % L, "", "jump", (lambda L=L: bm(L)))
    CAM.update({"cliff": (0.6, -1.2, 0.8), "dirt_ramp": (0.7, -1.1, 0.8), "jp_square": (0.5, -1.2, 0.8), "jp_round": (0.5, -1.2, 0.8),
                "jp_pillar": (0.45, -1.2, 0.75), "jp_beam": (0.6, -1.1, 0.8), "jp_steps": (0.5, -1.2, 0.8), "jp_flags": (0.5, -1.2, 0.8),
                "cactus": (0.8, -1.1, 0.9), "pine_snow": (0.8, -1.1, 0.8), "log": (0.6, -1.1, 0.9), "stone_wall": (0.6, -1.1, 0.9)})
    return O

if __name__ == "__main__" and "render" in sys.argv:
    HERE = os.path.dirname(os.path.abspath(__file__))
    SRC = open(os.path.join(HERE, "maps", "zcity_v2.py")).read()
    G = {"__name__": "terr"}
    exec(SRC[:SRC.index("# ---------------------------------------------------------------- ground")], G)
    O = define(G)
    os.makedirs("/tmp/terr", exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES" if os.environ.get("NOGL") else "BLENDER_EEVEE"; sc.render.resolution_x = 640; sc.render.resolution_y = 460
    if os.environ.get("NOGL"):                                   # (headless box without GL: CPU path tracing, few samples, denoised)
        sc.cycles.device = "CPU"; sc.cycles.samples = 48; sc.cycles.use_denoising = False; sc.cycles.max_bounces = 4
    sc.view_settings.view_transform = "Filmic"; sc.view_settings.look = "Medium High Contrast"
    sc.eevee.use_gtao = True; sc.eevee.taa_render_samples = 24; sc.eevee.use_soft_shadows = True
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.72, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    FIG = G["mat"]("fig", (0.95, 0.5, 0.15), grime=0)
    only = [a for a in sys.argv[sys.argv.index("--") + 1:] if a in O]
    for oid in (only or O):
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        name, sub, kind, fn = O[oid]
        random.seed(1); fn()
        vs = [o.matrix_world @ v.co for o in bpy.data.objects if o.type == "MESH" for v in o.data.vertices]
        mn = V((min(v.x for v in vs), min(v.y for v in vs), 0)); mx = V((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        G["box"](V(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, -0.06)), (mx.x - mn.x + 14, mx.y - mn.y + 14, 0.1), G["mat"]("floorp", (0.45, 0.44, 0.42), grime=0.3, scale=1), b=0)
        fp = V((mn.x - 0.9, mn.y - 0.6, 0))                                 # 1.55 m soldier-sized figure for scale
        G["cyl"](fp + V((0, 0, 0.6)), 0.22, 1.2, FIG, v=12); G["sph"](fp + V((0, 0, 1.38)), 0.22, FIG)
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.5; sc.collection.objects.link(sun)
        sun.data.angle = math.radians(3); sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
        ctr = (mn + mx) / 2; ctr.z = mx.z * 0.45; r = max((mx - mn).length * 1.05, 2.6)
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
        cam.data.lens = 35
        cc = CAM.get(oid, (0.75, -1.1, 0.85)); r *= cc[2] if len(cc) > 2 else 1.0
        cam.location = ctr + V((r * cc[0], r * cc[1], r * 0.55))
        cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = "/tmp/terr/%s.png" % oid
        bpy.ops.render.render(write_still=True)
        print("RENDER", oid)
