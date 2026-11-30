# 제작 · 맵: doors that open / close in the game. Each door comes with its own wall piece and a leaf (or leaves / curtain /
# panels) that the game moves; `open` is 0 (shut) .. 1 (fully open). Same materials as the ruined-downtown builders.
#   mockup: blender -b --python tools/blender/mapkit_doors.py -- render      -> /tmp/doors/<id>_<state>.png
import bpy, math, os, random, re, sys
from mathutils import Vector as V

def define(g):
    box, cyl, mat = g["box"], g["cyl"], g["mat"]
    CONC, CONC2, STEEL, BLK, GLASS, FRAME, YEL, BRICK = g["CONC"], g["CONC2"], g["STEEL"], g["BLK"], g["GLASS"], g["FRAME"], g["YELLOW"], g["BRICK"]
    WOOD = mat("doorwood", (0.52, 0.36, 0.22), 0.7, grime=0.4); WOOD2 = mat("doorwood2", (0.42, 0.28, 0.17), 0.7, grime=0.45)
    STEELD = mat("doorsteel", (0.36, 0.40, 0.42), 0.45, 0.6, grime=0.35); RUSTY = mat("shutter", (0.55, 0.56, 0.57), 0.5, 0.6, grime=0.5)
    BARS = mat("bars", (0.25, 0.26, 0.27), 0.4, 0.8, grime=0.3); GLS = mat("autoglass", (0.55, 0.7, 0.78), 0.05, 0.2, grime=0, alpha=0.35)
    def wall_with_hole(L, H, t, ow, oh, m):
        side = (L - ow) / 2
        for sx in (-1, 1): box(V((sx * (ow / 2 + side / 2), 0, H / 2)), (side, t, H), m, b=0)
        if H - oh > 0.01: box(V((0, 0, oh + (H - oh) / 2)), (ow, t, H - oh), m, b=0)
        box(V((0, 0, H + 0.05)), (L + 0.1, t + 0.08, 0.1), CONC, b=0)
    def frame(ow, oh, t, m=FRAME):
        for sx in (-1, 1): box(V((sx * (ow / 2 + 0.04), 0, oh / 2)), (0.08, t + 0.04, oh), m, b=0)
        box(V((0, 0, oh + 0.04)), (ow + 0.16, t + 0.04, 0.08), m, b=0)
    def swing_leaf(hinge, w, h, ang, build):
        """a leaf hinged at `hinge` (its left edge), opening `ang` rad toward -y; build(c) draws it centred on c, unrotated"""
        before = set(bpy.data.objects)
        build(V((w / 2, 0, h / 2)))
        import mathutils
        M = mathutils.Matrix.Translation(hinge) @ mathutils.Matrix.Rotation(-ang, 4, "Z")
        for o in set(bpy.data.objects) - before: o.matrix_world = M @ o.matrix_world
    O = {}
    # ---------------------------------------------------------------- 나무문 (breaks)
    def wood_leaf(c, w=0.95, h=2.1):
        box(c, (w, 0.05, h), WOOD, b=0)
        for z in (0.55, 1.5): box(c + V((0, -0.03, z - h / 2)), (w - 0.2, 0.012, 0.7), WOOD2, b=0)   # panels
        cyl(c + V((w / 2 - 0.1, -0.06, -0.05)), 0.03, 0.08, STEEL, rot=(math.radians(90), 0, 0), v=10)   # knob
    def door_wood(open_=0.0, broken=False):
        wall_with_hole(4.0, 3.0, 0.3, 1.0, 2.15, BRICK); frame(1.0, 2.15, 0.3)
        if not broken:
            swing_leaf(V((-0.5, -0.17, 0.0)), 0.97, 2.12, open_ * math.pi / 2, lambda c: wood_leaf(c, 0.97, 2.12))
            return
        random.seed(3)                                                                       # shot to pieces: a stump on the hinge, splinters on the floor
        box(V((-0.43, -0.17, 0.4)), (0.14, 0.05, 0.8), WOOD, rx=0.05, b=0)
        box(V((-0.38, -0.17, 1.75)), (0.24, 0.05, 0.6), WOOD, ry=0.2, b=0)
        for k in range(14):
            s = random.uniform(0.1, 0.5)
            box(V((random.uniform(-0.6, 1.2), random.uniform(-1.4, -0.2), 0.03)), (s, random.uniform(0.04, 0.12), 0.03), random.choice([WOOD, WOOD2]), rz=random.uniform(0, 3), b=0)
    O["door_wood"] = ("나무문 (부서짐)", door_wood)
    # ---------------------------------------------------------------- 철문
    def steel_leaf(c, w=0.97, h=2.12):
        box(c, (w, 0.07, h), STEELD, b=0)
        box(c + V((0, -0.04, 0.35)), (0.25, 0.01, 0.45), GLASS, b=0)                            # wired window
        box(c + V((0.05, -0.08, -0.1)), (0.7, 0.04, 0.05), STEEL, b=0)                          # push bar
        for z in (-0.95, 0.95): box(c + V((-w / 2 + 0.02, -0.04, z)), (0.04, 0.02, 0.15), BLK, b=0)   # hinges
        box(c + V((0, -0.04, -h / 2 + 0.15)), (w - 0.1, 0.01, 0.25), mat("kick", (0.25, 0.26, 0.27), 0.4, 0.7), b=0)
    def door_steel(open_=0.0):
        wall_with_hole(4.0, 3.0, 0.3, 1.0, 2.15, CONC2); frame(1.0, 2.15, 0.3, STEEL)
        swing_leaf(V((-0.5, -0.17, 0.0)), 0.97, 2.12, open_ * math.pi / 2, lambda c: steel_leaf(c))
        box(V((0, -0.16, 2.45)), (0.4, 0.04, 0.16), mat("exitg", (0.1, 0.7, 0.3), emit=2.0, grime=0), b=0)
    O["door_steel"] = ("철문", door_steel)
    # ---------------------------------------------------------------- 양문 (창고 · 차고)
    def door_double(open_=0.0, open2=None):
        o2 = open_ if open2 is None else open2
        W = 3.0; H = 3.0
        wall_with_hole(6.0, 4.0, 0.3, W, H, mat("pl2", (0.62, 0.66, 0.68), grime=0.35)); frame(W, H, 0.3, STEEL)
        def leaf(c):
            box(c, (1.48, 0.07, 2.95), STEELD, b=0)
            for f in (-1, 1):                                                                   # ribs + stripe on both faces
                for k in range(6): box(c + V((-0.6 + k * 0.24, f * 0.04, 0)), (0.06, 0.02, 2.8), STEEL, b=0)
                box(c + V((0, f * 0.045, 0.6)), (1.3, 0.01, 0.12), YEL, b=0)
        swing_leaf(V((-W / 2, -0.17, 0)), 1.49, 2.95, open_ * math.pi / 2, leaf)
        before = set(bpy.data.objects)                                                         # right leaf: hinged on the right, mirrored
        swing_leaf(V((W / 2, -0.17, 0)), 1.49, 2.95, -o2 * math.pi / 2 + math.pi, leaf)
    O["door_double"] = ("양문 (창고·차고)", door_double)
    # ---------------------------------------------------------------- 셔터 (rolls up)
    def door_shutter(open_=0.0):
        W, H = 3.0, 3.0
        wall_with_hole(5.0, 4.0, 0.3, W, H, BRICK); frame(W, H, 0.3, STEEL)
        cyl(V((0, -0.3, H + 0.3)), 0.3, W + 0.2, RUSTY, rot=(0, math.radians(90), 0), v=20)    # the roll box
        hcur = H * (1.0 - open_)
        for k in range(int(hcur / 0.12)):                                                    # slats from the bottom of the box down
            box(V((0, -0.2, H - 0.06 - k * 0.12)), (W - 0.06, 0.04, 0.1), RUSTY, b=0)
        if hcur > 0.05: box(V((0, -0.2, H - hcur + 0.04)), (W - 0.04, 0.08, 0.08), BLK, b=0)  # bottom bar
        for sx in (-1, 1): box(V((sx * (W / 2 - 0.03), -0.2, H / 2)), (0.06, 0.1, H), STEEL, b=0)   # guides
    O["door_shutter"] = ("셔터", door_shutter)
    # ---------------------------------------------------------------- 철창문 (sliding gate: shots / sight pass)
    def door_gate(open_=0.0):
        W, H = 3.0, 2.4
        for sx in (-1, 1): box(V((sx * (W / 2 + 0.15), 0, H / 2 + 0.1)), (0.3, 0.3, H + 0.2), CONC, b=0.03)   # posts
        box(V((W / 2 + 1.6, 0, 0.03)), (6.2, 0.12, 0.06), STEEL, b=0)                           # floor rail
        off = open_ * (W + 0.2)
        x0 = -W / 2 + off
        box(V((x0 + W / 2, -0.15, 0.12)), (W, 0.06, 0.08), BARS, b=0); box(V((x0 + W / 2, -0.15, H)), (W, 0.06, 0.08), BARS, b=0)
        box(V((x0 + W / 2, -0.15, H / 2)), (W, 0.05, 0.06), BARS, b=0)
        for k in range(16): box(V((x0 + 0.1 + k * (W - 0.2) / 15, -0.15, H / 2 + 0.06)), (0.03, 0.03, H - 0.1), BARS, b=0)
        for k in range(2): cyl(V((x0 + 0.3 + k * (W - 0.6), -0.15, 0.08)), 0.07, 0.05, BLK, rot=(math.radians(90), 0, 0), v=12)   # wheels
    O["door_gate"] = ("철창문 (미닫이)", door_gate)
    # ---------------------------------------------------------------- 유리 자동문 (opens by itself)
    def door_auto(open_=0.0):
        W, H = 2.4, 2.4
        wall_with_hole(5.0, 3.2, 0.3, W, H, mat("white", (0.86, 0.86, 0.84), grime=0.25)); frame(W, H, 0.3, STEEL)
        box(V((0, -0.2, H + 0.12)), (W + 0.3, 0.2, 0.24), STEEL, b=0)                          # the motor box
        box(V((0, -0.31, H + 0.12)), (0.5, 0.02, 0.1), mat("sensor", (0.2, 0.9, 0.4), emit=2.0, grime=0), b=0)
        for sx in (-1, 1):                                                                    # two panels slide apart
            x = sx * (W / 4 + open_ * (W / 2 - 0.05))
            box(V((x, -0.18, H / 2)), (W / 2 - 0.02, 0.03, H - 0.04), GLS, b=0)
            box(V((x, -0.18, H / 2)), (W / 2 - 0.02, 0.05, 0.06), STEEL, b=0)
            for e in (-1, 1): box(V((x + e * (W / 4 - 0.02), -0.18, H / 2)), (0.04, 0.05, H - 0.04), STEEL, b=0)
    O["door_auto"] = ("유리 자동문", door_auto)
    # ---------------------------------------------------------------- the game's pieces: a fixed frame (+ wall) and the moving leaf,
    # the leaf modelled shut with its pivot at the origin. "door" metadata (game axes: x, up, z = -Blender y) tells the game
    # how to move it: swing (rotate about up at each pivot), roll (curtain shrinks up to its top), slide (along x)
    SL = lambda: g["SLAT"]
    def shutter_frame():
        W, H = 3.0, 3.0
        wall_with_hole(5.0, 4.0, 0.3, W, H, BRICK); frame(W, H, 0.3, STEEL)
        cyl(V((0, -0.3, H + 0.3)), 0.3, W + 0.2, RUSTY, rot=(0, math.radians(90), 0), v=20)
        for sx in (-1, 1): box(V((sx * (W / 2 - 0.03), -0.2, H / 2)), (0.06, 0.1, H), STEEL, b=0)
    def shutter_leaf():
        W, H = 3.0, 3.0
        for k in range(int(H / 0.12)): box(V((0, 0, -0.06 - k * 0.12)), (W - 0.06, 0.04, 0.1), RUSTY, b=0)
        box(V((0, 0, -H + 0.04)), (W - 0.04, 0.08, 0.08), BLK, b=0)
    def gate_frame():
        W, H = 3.0, 2.4
        for sx in (-1, 1): box(V((sx * (W / 2 + 0.15), 0, H / 2 + 0.1)), (0.3, 0.3, H + 0.2), CONC, b=0.03)
        box(V((W / 2 + 1.6, 0, 0.03)), (6.2, 0.12, 0.06), STEEL, b=0)
    def gate_leaf():
        W, H = 3.0, 2.4
        box(V((W / 2, 0, 0.12)), (W, 0.06, 0.08), BARS, b=0); box(V((W / 2, 0, H)), (W, 0.06, 0.08), BARS, b=0)
        box(V((W / 2, 0, H / 2)), (W, 0.05, 0.06), BARS, b=0)
        for k in range(16): box(V((0.1 + k * (W - 0.2) / 15, 0, H / 2 + 0.06)), (0.03, 0.03, H - 0.1), BARS, b=0)
        for k in range(2): cyl(V((0.3 + k * (W - 0.6), 0, 0.08)), 0.07, 0.05, BLK, rot=(math.radians(90), 0, 0), v=12)
    def auto_frame():
        W, H = 2.4, 2.4
        wall_with_hole(5.0, 3.2, 0.3, W, H, mat("white", (0.86, 0.86, 0.84), grime=0.25)); frame(W, H, 0.3, STEEL)
        box(V((0, -0.2, H + 0.12)), (W + 0.3, 0.2, 0.24), STEEL, b=0)
        box(V((0, -0.31, H + 0.12)), (0.5, 0.02, 0.1), mat("sensor", (0.2, 0.9, 0.4), emit=2.0, grime=0), b=0)
    def auto_leaf():
        W, H = 2.4, 2.4
        box(V((0, 0, H / 2)), (W / 2 - 0.02, 0.03, H - 0.04), GLS, b=0)
        box(V((0, 0, H / 2)), (W / 2 - 0.02, 0.05, 0.06), STEEL, b=0)
        for e in (-1, 1): box(V((e * (W / 4 - 0.02), 0, H / 2)), (0.04, 0.05, H - 0.04), STEEL, b=0)
    def double_leaf():
        box(V((0.745, 0, 1.475)), (1.48, 0.07, 2.95), STEELD, b=0)
        for f in (-1, 1):
            for k in range(6): box(V((0.745 - 0.6 + k * 0.24, f * 0.04, 1.475)), (0.06, 0.02, 2.8), STEEL, b=0)
            box(V((0.745, f * 0.045, 1.475 + 0.6)), (1.3, 0.01, 0.12), YEL, b=0)
    g["DOOR_PARTS"] = {
        "door_wood": (lambda: (wall_with_hole(4.0, 3.0, 0.3, 1.0, 2.15, BRICK), frame(1.0, 2.15, 0.3)), lambda: wood_leaf(V((0.485, 0, 1.06)), 0.97, 2.12),
            {"kind": "swing", "leaves": [[-0.5, 0.0, 0.17, 0.0]], "hp": 260, "speed": 2.5}),
        "door_steel": (lambda: (wall_with_hole(4.0, 3.0, 0.3, 1.0, 2.15, CONC2), frame(1.0, 2.15, 0.3, STEEL), box(V((0, -0.16, 2.45)), (0.4, 0.04, 0.16), mat("exitg", (0.1, 0.7, 0.3), emit=2.0, grime=0), b=0)),
            lambda: steel_leaf(V((0.485, 0, 1.06))), {"kind": "swing", "leaves": [[-0.5, 0.0, 0.17, 0.0]], "speed": 1.4}),
        "door_double": (lambda: (wall_with_hole(6.0, 4.0, 0.3, 3.0, 3.0, mat("pl2", (0.62, 0.66, 0.68), grime=0.35)), frame(3.0, 3.0, 0.3, STEEL)), double_leaf,
            {"kind": "swing", "leaves": [[-1.5, 0.0, 0.17, 0.0], [1.5, 0.0, 0.17, 180.0]], "speed": 1.2}),
        "door_shutter": (shutter_frame, shutter_leaf, {"kind": "roll", "leaves": [[0.0, 3.0, 0.2, 0.0]], "h": 3.0, "speed": 0.6}),
        "door_gate": (gate_frame, gate_leaf, {"kind": "slide", "leaves": [[-1.5, 0.0, 0.15, 0.0]], "travel": 3.2, "speed": 0.8, "pass_shots": True}),
        "door_auto": (auto_frame, auto_leaf, {"kind": "auto", "leaves": [[-0.6, 0.0, 0.18, 0.0], [0.6, 0.0, 0.18, 0.0]], "travel": 1.15, "speed": 1.6}),
    }
    return O

if __name__ == "__main__" and "render" in sys.argv:
    HERE = os.path.dirname(os.path.abspath(__file__))
    SRC = open(os.path.join(HERE, "maps", "zcity_v2.py")).read()
    G = {"__name__": "doors"}
    exec(SRC[:SRC.index("# ---------------------------------------------------------------- ground")], G)
    O = define(G)
    os.makedirs("/tmp/doors", exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x = 640; sc.render.resolution_y = 520
    sc.view_settings.view_transform = "Filmic"; sc.view_settings.look = "Medium High Contrast"
    sc.eevee.use_gtao = True; sc.eevee.taa_render_samples = 24; sc.eevee.use_soft_shadows = True
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.72, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    FIG = G["mat"]("fig", (0.95, 0.5, 0.15), grime=0)
    jobs = []
    only = [a for a in sys.argv[sys.argv.index("--") + 1:] if a in O]
    for oid in (only or O):
        for st in (0.0, 0.5, 1.0): jobs.append((oid, st, {}))
    if not only or "door_wood" in only: jobs.append(("door_wood", 0.0, {"broken": True}))
    if not only or "door_double" in only: jobs.append(("door_double", 0.5, {"open2": 0.0}))
    for oid, st, kw in jobs:
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        name, fn = O[oid]
        fn(st, **kw)
        G["box"](V((0, 0, -0.05)), (16, 16, 0.1), G["ASPH"], b=0)
        G["cyl"](V((-2.6, -1.2, 0.9)), 0.25, 1.8, FIG, v=12); G["sph"](V((-2.6, -1.2, 1.95)), 0.2, FIG)
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.5; sc.collection.objects.link(sun)
        sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
        cam.data.lens = 32
        wide = oid in ("door_double", "door_shutter", "door_gate", "door_auto")
        cam.location = V((2.6, -7.2 if wide else -6.0, 3.2)) ; ctr = V((0.6 if oid == "door_gate" else 0.0, 0, 1.3))
        cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
        tag = "broken" if kw.get("broken") else ("one" if "open2" in kw else "%d" % int(st * 100))
        sc.render.filepath = "/tmp/doors/%s_%s.png" % (oid, tag)
        bpy.ops.render.render(write_still=True)
        print("RENDER", oid, tag)
