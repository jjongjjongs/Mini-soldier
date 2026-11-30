# 제작 · 맵 theme sets (mockup): military base, industrial, harbour, rural, lights for night, terrain, a ladder.
# Same materials / helpers as the ruined-downtown builders. Our own models (ideas only taken from other games' editors).
#   blender -b --python tools/blender/mapkit_themes.py -- render      -> /tmp/themes/<id>.png
import bpy, math, os, random, re, sys
from mathutils import Vector as V

CAM = {}; NIGHT = set(); GROUP = {}
def define(g):
    box, cyl, sph, mat = g["box"], g["cyl"], g["sph"], g["mat"]
    CONC, CONC2, STEEL, BLK, GLASS, YEL, RUST, WHITE = g["CONC"], g["CONC2"], g["STEEL"], g["BLK"], g["GLASS"], g["YELLOW"], g["RUST"], g["WHITE"]
    OLIVE, SAND, TYRE = g["OLIVE"], g["SAND"], g["TYRE"]
    DIRT = mat("dirt", (0.42, 0.33, 0.24), grime=0.5, scale=3); GRASS = mat("grassm", (0.32, 0.42, 0.2), grime=0.45, scale=4)
    WOODR = mat("barnred", (0.55, 0.16, 0.12), grime=0.45); WOOD = mat("plank", (0.5, 0.38, 0.24), grime=0.45); WOODD = mat("plankd", (0.36, 0.26, 0.16), grime=0.5)
    HAY = mat("hay", (0.82, 0.68, 0.32), grime=0.4, scale=6); TRAC = mat("tractor", (0.2, 0.5, 0.22), 0.45, 0.2)
    NET = mat("camonet", (0.3, 0.34, 0.2), grime=0.6, scale=5); NET2 = mat("camonet2", (0.42, 0.38, 0.26), grime=0.6, scale=5)
    TANKW = mat("tankw", (0.85, 0.86, 0.84), 0.4, 0.3, grime=0.3); BLUE = mat("indblue", (0.2, 0.35, 0.6), 0.5, 0.3)
    ORANGE = mat("indorange", (0.9, 0.45, 0.1), 0.5, 0.2); WATER = mat("water", (0.18, 0.32, 0.38), 0.05, 0.2, grime=0, alpha=0.7)
    HULL = mat("hull", (0.85, 0.85, 0.82), 0.4, 0.1, grime=0.35); HULL2 = mat("hull2", (0.15, 0.3, 0.55), 0.4, 0.1, grime=0.3)
    def prism(pts2, y0, y1, m):                     # outline in x-z, extruded along y
        me = bpy.data.meshes.new("p"); n = len(pts2)
        vs = [(x, y0, z) for x, z in pts2] + [(x, y1, z) for x, z in pts2]
        fs = [list(range(n))[::-1], [n + i for i in range(n)]] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
        me.from_pydata(vs, [], fs); o = bpy.data.objects.new("p", me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(m); return o
    def beam(a, b, r, m):                            # a strut from a to b
        d = b - a; o = cyl((a + b) / 2, r, d.length, m, v=6)
        o.rotation_euler = d.to_track_quat("Z", "Y").to_euler(); return o
    def light(at, col, energy, kind="POINT", rot=None):
        L = bpy.data.lights.new("l", kind); L.energy = energy; L.color = col
        if kind == "SPOT": L.spot_size = math.radians(60)
        o = bpy.data.objects.new("l", L); bpy.context.scene.collection.objects.link(o); o.location = at
        if rot: o.rotation_euler = rot
    def hill(w, d, h, m, n=24):                      # a smooth mound (cosine bump on a grid)
        me = bpy.data.meshes.new("hill"); vs = []; fs = []
        for j in range(n + 1):
            for i in range(n + 1):
                x = (i / n - 0.5) * w; y = (j / n - 0.5) * d
                r = min(1.0, math.hypot(x / (w / 2), y / (d / 2)))
                z = h * (0.5 + 0.5 * math.cos(math.pi * r)) if r < 1 else 0.0
                vs.append((x, y, z))
        for j in range(n):
            for i in range(n):
                a = j * (n + 1) + i; fs.append([a, a + 1, a + n + 2, a + n + 1])
        me.from_pydata(vs, [], fs); o = bpy.data.objects.new("hill", me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(m)
        for p in o.data.polygons: p.use_smooth = True
        return o
    O = {}
    # ---------------------------------------------------------------- 군사기지
    def bunker():
        box(V((0, 0, 1.2)), (6, 4.5, 2.4), CONC, b=0.08)
        box(V((0, -2.26, 1.5)), (3.6, 0.06, 0.25), BLK, b=0)                                 # firing slit
        box(V((2.0, 2.26, 1.0)), (1.1, 0.06, 2.0), BLK, b=0)                                 # rear door
        for sd in (-1, 1): prism([(sd * 3.0, 0), (sd * 5.2, 0), (sd * 3.0, 2.3)], -2.4, 2.4, DIRT)   # earth berms on the sides
        prism([(-3.2, 0), (3.2, 0), (3.2, 1.6), (-3.2, 1.6)], -2.25, -3.6, DIRT).scale = (1, 1, 1)
        for k in range(7): sph(V((-2.4 + k * 0.8, -0.8, 2.6)), 0.42, SAND, (1.0, 0.6, 0.32), 1)    # sandbags on the roof
    O["bunker"] = ("벙커", "군사기지", bunker)
    def camo_net():
        for x in (-3, 3):
            for y in (-2.5, 2.5): cyl(V((x, y, 1.4)), 0.06, 2.8, WOODD, v=6)
        random.seed(5)
        for i in range(8):
            for j in range(6):
                x = -3.5 + i; y = -3 + j * 1.2; z = 2.75 - 0.25 * math.sin(math.pi * (i + 0.5) / 8) * math.sin(math.pi * (j + 0.5) / 6)
                box(V((x, y, z)), (1.1, 1.3, 0.05), random.choice([NET, NET2]), rz=random.uniform(-.2, .2), rx=random.uniform(-.15, .15), b=0)
        for k in range(30): box(V((random.uniform(-3.8, 3.8), random.uniform(-3.2, 3.2), 2.6 + random.uniform(-.1, .1))), (0.35, 0.25, 0.12), random.choice([NET, NET2, OLIVE]), rz=random.uniform(0, 3), b=0)
        box(V((0, 0, 1.0)), (3.6, 2.0, 1.8), mat("hmv", (0.3, 0.33, 0.22)), b=0.12)        # something hidden under it
    O["camo_net"] = ("위장망", "군사기지", camo_net)
    def helipad():
        box(V((0, 0, 0.1)), (12, 12, 0.2), CONC2, b=0.04)
        bpy.ops.mesh.primitive_torus_add(major_radius=4.4, minor_radius=0.18, location=(0, 0, 0.21)); o = bpy.context.active_object; o.scale = (1, 1, 0.05); o.data.materials.append(YEL)
        for x in (-1.3, 1.3): box(V((x, 0, 0.21)), (0.5, 3.4, 0.02), WHITE, b=0)
        box(V((0, 0, 0.21)), (2.6, 0.5, 0.02), WHITE, b=0)
        for k in range(12):
            a = k / 12 * math.tau; cyl(V((math.cos(a) * 5.7, math.sin(a) * 5.7, 0.28)), 0.1, 0.16, mat("padlight", (0.2, 1.0, 0.4), emit=3.0, grime=0), v=8)
    O["helipad"] = ("헬기장", "군사기지", helipad)
    def radar():
        box(V((0, 0, 0.7)), (4.0, 2.2, 1.4), OLIVE, b=0.08)                                   # trailer
        for x in (-1.2, 1.2):
            for y in (-1.15, 1.15): cyl(V((x, y, 0.4)), 0.4, 0.3, TYRE, rot=(math.radians(90), 0, 0), v=14)
        cyl(V((0.8, 0, 2.6)), 0.15, 2.6, STEEL, v=10)                                          # mast
        DSH = mat("dish", (0.82, 0.83, 0.8), 0.4, 0.4)
        cyl(V((0.8, 0.1, 4.3)), 0.35, 0.5, DSH, rot=(math.radians(-80), 0, 0), v=24, r2=1.5)   # dish (cone, opening toward -y)
        for k in range(3): beam(V((0.8 + math.cos(k * 2.1) * 1.2, -0.2, 4.3 + math.sin(k * 2.1) * 1.2)), V((0.8, -1.2, 4.3)), 0.025, STEEL)
        box(V((-1.2, 0, 1.75)), (1.2, 1.6, 0.7), mat("hmv", (0.3, 0.33, 0.22)), b=0.05)       # equipment box
        cyl(V((0.8, -1.25, 4.3)), 0.1, 0.25, BLK, rot=(math.radians(90), 0, 0), v=8)
    O["radar"] = ("레이더", "군사기지", radar)
    def ammo_depot():
        box(V((0, 0, 1.3)), (5, 4, 2.6), CONC2, b=0.06); box(V((0, 0, 2.7)), (5.4, 4.4, 0.25), OLIVE, b=0)
        box(V((0, -2.01, 1.0)), (1.6, 0.06, 2.0), BLK, b=0)                                    # open door
        box(V((0, -2.05, 2.2)), (1.4, 0.04, 0.4), mat("warnsign", (0.95, 0.75, 0.1), grime=0.2), b=0)
        for (x, y, n) in [(-3.4, -0.5, 3), (3.4, 0.5, 2)]:                                      # crate stacks outside
            for k in range(n): box(V((x, y + (k % 2) * 0.1, 0.25 + k * 0.48)), (0.9, 0.6, 0.45), OLIVE, rz=random.uniform(-.1, .1), b=0.03)
        for k in range(5): sph(V((-2.0 + k * 0.85, -3.2, 0.2)), 0.42, SAND, (1.0, 0.6, 0.32), 1)
        for k in range(5): sph(V((-1.6 + k * 0.85, -3.2, 0.45)), 0.42, SAND, (1.0, 0.6, 0.32), 1)
    O["ammo_depot"] = ("탄약고", "군사기지", ammo_depot)
    # ---------------------------------------------------------------- 산업
    def crane():
        H = 16.0
        for x in (-0.8, 0.8):
            for y in (-0.8, 0.8): cyl(V((x, y, H / 2)), 0.08, H, YEL, v=6)
        for k in range(8):                                                                    # lattice braces
            z0 = k * H / 8; z1 = z0 + H / 8
            for (a, b_) in [((-0.8, -0.8), (0.8, -0.8)), ((0.8, -0.8), (0.8, 0.8)), ((0.8, 0.8), (-0.8, 0.8)), ((-0.8, 0.8), (-0.8, -0.8))]:
                beam(V((a[0], a[1], z0)), V((b_[0], b_[1], z1)), 0.04, YEL)
        box(V((0, 0, H + 0.5)), (2.0, 2.0, 1.0), YEL, b=0.05)                                 # slewing unit + cab
        box(V((1.3, -0.6, H + 0.4)), (1.0, 1.0, 1.0), GLASS, b=0.05)
        box(V((5.0, 0, H + 1.1)), (12.0, 0.9, 0.5), YEL, b=0)                                  # jib
        box(V((-3.5, 0, H + 1.1)), (5.0, 0.9, 0.5), YEL, b=0)                                  # counter-jib
        box(V((-5.3, 0, H + 0.6)), (1.4, 1.2, 1.2), CONC2, b=0.05)                             # counterweight
        box(V((7.0, 0, H + 0.7)), (0.8, 0.9, 0.3), STEEL, b=0)                                 # trolley
        box(V((7.0, 0, H - 4.0)), (0.02, 0.02, 9.2), BLK, b=0); box(V((7.0, 0, H - 8.8)), (0.4, 0.3, 0.5), YEL, b=0)   # hook
        box(V((0, 0, 0.5)), (3.2, 3.2, 1.0), CONC, b=0.05)                                     # footing
    O["crane"] = ("타워 크레인", "산업", crane)
    def pipes():
        for k, (y, r, m) in enumerate([(-1.4, 0.6, BLUE), (0, 0.45, mat("pipeg", (0.55, 0.57, 0.58), 0.4, 0.6)), (1.3, 0.6, ORANGE)]):
            cyl(V((0, y, 1.6)), r, 10.0, m, rot=(0, math.radians(90), 0), v=24)
            for x in (-4.95, 4.95): cyl(V((x, y, 1.6)), r + 0.08, 0.12, STEEL, rot=(0, math.radians(90), 0), v=24)   # flanges
        for x in (-3.5, 0, 3.5):                                                               # supports
            box(V((x, 0, 0.5)), (0.3, 4.0, 0.2), STEEL, b=0)
            for y in (-1.9, 1.9): box(V((x, y, 0.5)), (0.25, 0.25, 1.0), STEEL, b=0)
        cyl(V((5.4, 1.3, 2.8)), 0.6, 2.4, ORANGE, v=24)                                       # a riser
    O["pipes"] = ("대형 파이프", "산업", pipes)
    def tank():
        cyl(V((0, 0, 3.2)), 3.2, 6.4, TANKW, v=40); cyl(V((0, 0, 6.6)), 3.25, 0.4, TANKW, v=40, r2=0.5)
        box(V((0, -3.2, 3.0)), (6.5, 0.02, 0.5), BLUE, b=0)                                    # band
        for k in range(18):                                                                    # spiral stair rail posts
            a = k / 18 * math.pi + 0.3; cyl(V((math.cos(a) * 3.35, math.sin(a) * 3.35, 0.4 + k * 0.35)), 0.03, 1.0, STEEL, v=6)
        for k in range(17):
            a = k / 18 * math.pi + 0.3; box(V((math.cos(a) * 3.45, math.sin(a) * 3.45, 0.2 + k * 0.35)), (0.5, 0.3, 0.05), STEEL, rz=a, b=0)
        cyl(V((0, 0, 0.1)), 3.6, 0.2, CONC, v=40)
    O["tank"] = ("저장 탱크", "산업", tank)
    def conveyor():
        L, ang = 9.0, math.radians(14)
        box(V((0, 0, 1.0 + L / 2 * math.sin(ang))), (L, 1.2, 0.25), STEEL, ry=-ang, b=0)
        box(V((0, 0, 1.15 + L / 2 * math.sin(ang))), (L, 1.0, 0.06), BLK, ry=-ang, b=0)       # belt
        for k in range(5):
            x = -L / 2 + 0.5 + k * 2.0; z = 1.0 + (x + L / 2) * math.tan(ang)
            for y in (-0.55, 0.55): box(V((x, y, z / 2)), (0.12, 0.12, z), YEL, b=0)
        for k in range(4):
            x = -L / 2 + 1.5 + k * 2.2; z = 1.35 + (x + L / 2) * math.tan(ang)
            box(V((x, 0, z)), (0.6, 0.6, 0.45), mat("cardbox", (0.65, 0.5, 0.3), grime=0.3), ry=-ang, b=0.02)
        box(V((-L / 2 - 0.6, 0, 0.6)), (1.4, 1.6, 1.2), STEEL, b=0.04)                         # feeder hopper
    O["conveyor"] = ("컨베이어", "산업", conveyor)
    # ---------------------------------------------------------------- 항구
    def dock():
        for i in range(4):
            for j in range(2): cyl(V((-3 + i * 2, -1.5 + j * 3, 0.4)), 0.15, 0.8, WOODD, v=8)
        for k in range(16): box(V((-3.75 + k * 0.5, 0, 0.85)), (0.45, 4.0, 0.08), WOOD, b=0)
        box(V((0, -2.0, 0.75)), (8, 0.15, 0.15), WOODD, b=0); box(V((0, 2.0, 0.75)), (8, 0.15, 0.15), WOODD, b=0)
        for x in (-3.4, 3.4): cyl(V((x, -1.85, 1.3)), 0.12, 0.9, WOODD, v=8)
    O["dock"] = ("부두 판", "항구", dock)
    def boat():
        for k in range(9):                                                                     # a hull from stacked tapered slabs
            t = k / 8.0; w = 2.6 * (0.55 + 0.45 * math.sin(math.pi * min(1.0, t * 1.15)))
            box(V((-3.2 + k * 0.8, 0, 0.55)), (0.82, w, 1.1 - 0.35 * abs(t - 0.45)), HULL if k % 2 == 0 else HULL, b=0.08)
        box(V((0, 0, 0.98)), (7.0, 2.2, 0.08), HULL2, b=0)
        box(V((-1.2, 0, 1.6)), (2.0, 1.6, 1.3), HULL, b=0.08); box(V((-0.2, 0, 1.7)), (0.04, 1.4, 0.6), GLASS, b=0)
        box(V((-1.2, 0, 2.3)), (2.2, 1.8, 0.1), HULL2, b=0)
        cyl(V((-1.6, 0, 3.0)), 0.05, 1.4, STEEL, v=6)
        box(V((0, -1.32, 0.7)), (6.5, 0.04, 0.14), HULL2, b=0); box(V((0, 1.32, 0.7)), (6.5, 0.04, 0.14), HULL2, b=0)
        for k in range(3): sph(V((2.0 + k * 0.5, -0.4 + k * 0.3, 1.15)), 0.25, mat("buoy", (0.9, 0.35, 0.1)), (1, 1, 1), 1)
    O["boat"] = ("보트 (뭍에 올린)", "항구", boat)
    def bollard():
        cyl(V((0, 0, 0.4)), 0.22, 0.8, mat("bollard", (0.2, 0.22, 0.24), 0.5, 0.6), v=16); cyl(V((0, 0, 0.85)), 0.32, 0.12, mat("bollard", (0.2, 0.22, 0.24)), v=16)
        bpy.ops.mesh.primitive_torus_add(major_radius=0.45, minor_radius=0.05, location=(0.55, 0.3, 0.06)); bpy.context.active_object.data.materials.append(mat("rope", (0.75, 0.65, 0.45), grime=0.3))
        bpy.ops.mesh.primitive_torus_add(major_radius=0.35, minor_radius=0.05, location=(0.55, 0.3, 0.15)); bpy.context.active_object.data.materials.append(mat("rope", (0.75, 0.65, 0.45)))
    O["bollard"] = ("계류 기둥", "항구", bollard)
    # ---------------------------------------------------------------- 시골
    def barn():
        W, D = 8.0, 10.0
        box(V((0, 0, 1.75)), (W, D, 3.5), WOODR, b=0.04)
        prism([(-W / 2, 3.5), (W / 2, 3.5), (W / 2 - 1.0, 5.3), (0, 6.2), (-W / 2 + 1.0, 5.3)], -D / 2, D / 2, WOODR)   # gambrel gable
        RF = mat("barnroof", (0.3, 0.3, 0.32), 0.6, 0.3)
        pts = [(-W / 2 - 0.25, 3.35), (-W / 2 + 0.95, 5.35), (0, 6.3), (W / 2 - 0.95, 5.35), (W / 2 + 0.25, 3.35)]
        for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
            L = math.hypot(x1 - x0, z1 - z0); box(V(((x0 + x1) / 2, 0, (z0 + z1) / 2)), (L + 0.1, D + 0.4, 0.14), RF, ry=-math.atan2(z1 - z0, x1 - x0), b=0)
        box(V((0, -D / 2 - 0.03, 1.4)), (3.0, 0.06, 2.8), WOODD, b=0)                          # big doors with white X
        for sgn in (-1, 1):
            beam(V((-1.5, -D / 2 - 0.08, 0.1)), V((0, -D / 2 - 0.08, 2.7)), 0.05, WHITE) if sgn < 0 else beam(V((1.5, -D / 2 - 0.08, 0.1)), V((0, -D / 2 - 0.08, 2.7)), 0.05, WHITE)
        box(V((0, -D / 2 - 0.05, 4.6)), (1.0, 0.06, 0.9), WOODD, b=0)
    O["barn"] = ("헛간", "시골", barn)
    def hay():
        for (x, y) in [(0, 0), (1.6, 0.2)]: cyl(V((x, y, 0.7)), 0.7, 1.2, HAY, rot=(math.radians(90), 0, 0), v=20)
        for k in range(3): box(V((-2.0, -0.4 + k * 0.45, 0.25)), (1.0, 0.45, 0.5), HAY, b=0.05)
        for k in range(2): box(V((-2.0, -0.2 + k * 0.45, 0.75)), (1.0, 0.45, 0.5), HAY, b=0.05)
    O["haybales"] = ("건초더미", "시골", hay)
    def fence():
        for k in range(3): box(V((-2.0 + k * 2.0, 0, 0.6)), (0.12, 0.12, 1.2), WOODD, b=0.02)
        for z in (0.35, 0.75, 1.1): box(V((0, 0, z)), (4.1, 0.05, 0.12), WOOD, rx=random.uniform(-.03, .03), b=0)
    O["wood_fence"] = ("나무 울타리", "시골", fence)
    def tractor():
        box(V((0.3, 0, 1.0)), (2.4, 1.1, 0.9), TRAC, b=0.12)                                   # engine hood
        box(V((-0.9, 0, 1.6)), (1.4, 1.3, 1.0), TRAC, b=0.1)
        for x in (-1.5, -0.3):
            for y in (-0.62, 0.62): box(V((x, y, 2.5)), (0.06, 0.06, 1.2), BLK, b=0)
        box(V((-0.9, 0, 3.15)), (1.6, 1.5, 0.08), TRAC, b=0)                                    # cab roof
        for y in (-0.9, 0.9): cyl(V((-1.0, y, 0.85)), 0.85, 0.5, TYRE, rot=(math.radians(90), 0, 0), v=20); cyl(V((-1.0, y * 1.02, 0.85)), 0.4, 0.52, YEL, rot=(math.radians(90), 0, 0), v=14)
        for y in (-0.7, 0.7): cyl(V((1.3, y, 0.5)), 0.5, 0.35, TYRE, rot=(math.radians(90), 0, 0), v=16); cyl(V((1.3, y * 1.02, 0.5)), 0.22, 0.37, YEL, rot=(math.radians(90), 0, 0), v=12)
        cyl(V((0.9, 0.3, 2.0)), 0.06, 0.9, BLK, v=8)
    O["tractor"] = ("트랙터", "시골", tractor)
    # ---------------------------------------------------------------- 조명 · 분위기 (night)
    def lamp_lit():
        cyl(V((0, 0, 3.2)), 0.1, 6.4, STEEL, v=8); box(V((0.8, 0, 6.3)), (1.6, 0.25, 0.2), STEEL, b=0)
        box(V((1.4, 0, 6.15)), (0.6, 0.3, 0.08), mat("lampon", (1.0, 0.85, 0.55), emit=12.0, grime=0), b=0)
        light(V((1.4, 0, 5.9)), (1.0, 0.8, 0.5), 900)
    O["lamp_lit"] = ("켜진 가로등", "조명", lamp_lit)
    def floodlight():
        for a in range(3):
            t = a / 3 * math.tau; beam(V((math.cos(t) * 0.9, math.sin(t) * 0.9, 0)), V((0, 0, 2.6)), 0.05, BLK)
        cyl(V((0, 0, 3.0)), 0.06, 0.9, BLK, v=6)
        for y in (-0.35, 0.35):
            box(V((0.1, y, 3.45)), (0.25, 0.6, 0.45), BLK, ry=math.radians(-20), b=0.03)
            box(V((0.24, y, 3.42)), (0.02, 0.52, 0.37), mat("floodon", (1, 1, 0.95), emit=15.0, grime=0), ry=math.radians(-20), b=0)
        light(V((0.5, 0, 3.4)), (1, 0.97, 0.9), 2500, "SPOT", (0, math.radians(110), 0))
    O["floodlight"] = ("투광등", "조명", floodlight)
    def barrel_fire():
        cyl(V((0, 0, 0.45)), 0.32, 0.9, RUST, v=16)
        random.seed(3)
        for k in range(6):
            o = cyl(V((random.uniform(-.12, .12), random.uniform(-.12, .12), 1.0 + k * 0.08)), 0.22 - k * 0.025, 0.5, mat("flame%d" % (k % 2), (1.0, 0.45 + 0.2 * (k % 2), 0.1), emit=25.0, grime=0), v=8, r2=0.0)
        light(V((0, 0, 1.4)), (1.0, 0.5, 0.2), 500)
        for k in range(3): box(V((0.6 + k * 0.1, 0.4, 0.06)), (0.5, 0.08, 0.08), WOODD, rz=random.uniform(0, 3), b=0)
    O["barrel_fire"] = ("드럼통 불", "조명", barrel_fire)
    def smoke():
        SM = mat("smokeg", (0.6, 0.58, 0.56), grime=0.3, alpha=0.6, emit=0.15)
        random.seed(4)
        for k in range(9):
            sph(V((random.uniform(-.3, .3) + k * 0.25, random.uniform(-.3, .3), 0.4 + k * 1.0)), 0.6 + k * 0.18, SM, (1, 1, 0.8), 2)
        cyl(V((0, 0, 0.2)), 0.6, 0.3, mat("embers", (1.0, 0.35, 0.1), emit=6.0, grime=0), v=12)
        light(V((0, 0, 0.6)), (1.0, 0.4, 0.15), 200)
    O["smoke"] = ("연기 기둥", "조명", smoke)
    def neon():
        box(V((0, 0, 2.6)), (3.4, 0.15, 1.4), mat("neonbd", (0.08, 0.08, 0.1)), b=0.02)
        for x in (-1.4, 1.4): box(V((x, 0, 1.3)), (0.1, 0.1, 2.6), STEEL, b=0)
        P = mat("neonp", (1.0, 0.2, 0.6), emit=20.0, grime=0); B = mat("neonb", (0.2, 0.7, 1.0), emit=20.0, grime=0)
        bpy.ops.mesh.primitive_torus_add(major_radius=0.42, minor_radius=0.04, location=(-0.9, -0.1, 2.6), rotation=(math.radians(90), 0, 0)); bpy.context.active_object.data.materials.append(P)
        for k in range(3): box(V((0.1 + k * 0.45, -0.1, 2.6)), (0.06, 0.04, 0.8), B, b=0)       # abstract bars (no words)
        box(V((0.55, -0.1, 3.05)), (1.0, 0.04, 0.06), B, b=0); box(V((0.55, -0.1, 2.15)), (1.0, 0.04, 0.06), P, b=0)
        light(V((0, -1.0, 2.6)), (1.0, 0.4, 0.8), 300)
    O["neon"] = ("네온 간판", "조명", neon)
    # ---------------------------------------------------------------- 지형
    def mound(): hill(12, 10, 2.2, DIRT); hill(5, 4, 0.9, GRASS).location = (4.0, 3.0, 0)
    O["mound"] = ("흙 둔덕 (완만한 경사)", "지형", mound)
    def water():
        hill(10, 7, -0.3, DIRT)                                                                 # a shallow dip
        box(V((0, 0, -0.02)), (8.0, 5.4, 0.02), WATER, b=0)
        random.seed(6)
        for k in range(10): sph(V((random.uniform(-4.5, 4.5), random.choice([-3.2, 3.2]) + random.uniform(-.3, .3), 0.05)), random.uniform(0.15, 0.35), mat("rock", (0.46, 0.45, 0.42)), (1.3, 1, 0.5), 1)
    O["water"] = ("물웅덩이·얕은 물", "지형", water)
    # ---------------------------------------------------------------- 사다리
    def ladder():
        box(V((0, 0.8, 2.5)), (4.0, 1.0, 5.0), CONC2, b=0.04)                                   # a 5 m wall / roof to reach
        for x in (-0.25, 0.25): box(V((x, 0.22, 2.6)), (0.06, 0.06, 5.2), mat("ladder", (0.9, 0.55, 0.1), 0.5, 0.4), b=0)
        for k in range(16): cyl(V((0, 0.22, 0.3 + k * 0.3)), 0.025, 0.5, mat("ladder", (0.9, 0.55, 0.1)), rot=(0, math.radians(90), 0), v=8)
        for x in (-0.25, 0.25):
            box(V((x, 0.22, 5.55)), (0.06, 0.06, 0.9), mat("ladder", (0.9, 0.55, 0.1)), b=0)
            box(V((x, 0.5, 6.0)), (0.06, 0.62, 0.06), mat("ladder", (0.9, 0.55, 0.1)), b=0)
            box(V((x, 0.78, 5.5)), (0.06, 0.06, 1.0), mat("ladder", (0.9, 0.55, 0.1)), b=0)   # grab bars over the top
    O["ladder"] = ("사다리 (5m 벽)", "사다리", ladder)
    for k in ["lamp_lit", "floodlight", "barrel_fire", "smoke", "neon"]: NIGHT.add(k)
    CAM.update({"lamp_lit": (0.9, -1.1, 1.6), "smoke": (0.9, -1.1, 1.3), "crane": (0.8, -1.0, 0.75), "tank": (0.9, -1.0), "barn": (0.8, -1.1), "ladder": (0.9, -1.0), "water": (0.7, -1.1)})
    return O

if __name__ == "__main__" and "render" in sys.argv:
    HERE = os.path.dirname(os.path.abspath(__file__))
    SRC = open(os.path.join(HERE, "maps", "zcity_v2.py")).read()
    G = {"__name__": "themes"}
    exec(SRC[:SRC.index("# ---------------------------------------------------------------- ground")], G)
    O = define(G)
    os.makedirs("/tmp/themes", exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x = 640; sc.render.resolution_y = 460
    sc.view_settings.view_transform = "Filmic"; sc.view_settings.look = "Medium High Contrast"
    sc.eevee.use_gtao = True; sc.eevee.taa_render_samples = 24; sc.eevee.use_soft_shadows = True; sc.eevee.use_bloom = True
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    FIG = G["mat"]("fig", (0.95, 0.5, 0.15), grime=0)
    only = [a for a in sys.argv[sys.argv.index("--") + 1:] if a in O]
    for oid in (only or O):
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        name, cat, fn = O[oid]
        random.seed(1); fn()
        night = oid in NIGHT
        w.node_tree.nodes["Background"].inputs[0].default_value = (0.03, 0.04, 0.08, 1) if night else (0.55, 0.62, 0.72, 1)
        w.node_tree.nodes["Background"].inputs[1].default_value = 0.5 if night else 0.9
        vs = [o.matrix_world @ v.co for o in bpy.data.objects if o.type == "MESH" for v in o.data.vertices]
        mn = V((min(v.x for v in vs), min(v.y for v in vs), 0)); mx = V((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        G["box"](V((0, 0, -0.06)), (mx.x - mn.x + 16, mx.y - mn.y + 16, 0.1), G["ASPH"], b=0)
        G["cyl"](V((mn.x - 1.0, mn.y - 1.0, 0.9)), 0.25, 1.8, FIG, v=12); G["sph"](V((mn.x - 1.0, mn.y - 1.0, 1.95)), 0.2, FIG)
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 0.25 if night else 3.5; sc.collection.objects.link(sun)
        sun.data.color = (0.5, 0.6, 1.0) if night else (1, 1, 1)
        sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
        ctr = (mn + mx) / 2; ctr.z = mx.z * 0.4; r = max((mx - mn).length, 6.0)
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
        cam.data.lens = 35
        cc = CAM.get(oid, (0.85, -1.05)); cx, cy = cc[0], cc[1]; r *= cc[2] if len(cc) > 2 else 1.0
        cam.location = ctr + V((r * cx, r * cy, r * 0.55))
        cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = "/tmp/themes/%s.png" % oid
        bpy.ops.render.render(write_still=True)
        print("RENDER", oid)
