# 3D mockup of the school zombie map from its ASCII plan (maps/zombie_school.txt), 2 m per character.
#   NOGL=1 blender -b --python tools/blender/school_mock.py -- <out_dir>
# Renders: aerial (roofs on), cutaway (roofs off: classrooms with desks), ground views.
import bpy, math, os, random, sys
from mathutils import Vector as V
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/school"
os.makedirs(OUT, exist_ok=True)
rows = [r for r in open(os.path.join(HERE, "maps", "zombie_school.txt"), encoding="utf-8").read().split("---\n")[1].splitlines() if r.strip()]
NC = max(len(r) for r in rows); NR = len(rows); rows = [r.ljust(NC, "#") for r in rows]
C = 2.0
def ch(i, j): return rows[j][i] if 0 <= i < NC and 0 <= j < NR else "#"
def P(i, j, z=0.0): return V((i * C - NC, -(j * C - NR), z))      # cell corner -> world (centre of the map at 0)
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
MATS = {}
def mat(n, rgb, rough=0.8, metal=0.0, emit=0.0):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[c ** 2.2 for c in rgb], 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if emit: b.inputs["Emission Color"].default_value = (*[c ** 2.2 for c in rgb], 1); b.inputs["Emission Strength"].default_value = emit
    MATS[n] = m; return m
ROOF_OBJS = []
EXPORT = os.environ.get("EXPORT", "") != ""          # build for the game: join into Quarter (collides) + Props (looks only)
VIS = [False]                                          # while True, what is made only looks (no collider in the game)
def _tag(o):
    if VIS[0]: o["vis"] = True
    return o
def box(c, s, m, rz=0.0, roof=False):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=(0, 0, rz)); o = bpy.context.active_object
    o.scale = s; o.data.materials.append(m)
    if roof: ROOF_OBJS.append(o)
    return _tag(o)
def cyl(c, r, d, m, rot=(0, 0, 0), v=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=v, radius=r, depth=d, location=c, rotation=rot); o = bpy.context.active_object
    o.data.materials.append(m); return _tag(o)
WALL = mat("wall", (0.86, 0.82, 0.72)); WALL2 = mat("wall2", (0.78, 0.74, 0.64)); STRIPE = mat("stripe", (0.35, 0.55, 0.42))
GLASS = mat("glass", (0.22, 0.28, 0.32), 0.15, 0.3); GLASSB = mat("glassb", (0.12, 0.13, 0.14), 0.4)
FLOOR = mat("floor", (0.72, 0.62, 0.48), 0.6); CORR = mat("corr", (0.62, 0.64, 0.6), 0.5)
ASPH = mat("asph", (0.25, 0.25, 0.26), 0.9); FIELD = mat("field", (0.74, 0.58, 0.42), 0.95); TRACK = mat("track", (0.68, 0.36, 0.28), 0.9)
ROOF = mat("roof", (0.5, 0.52, 0.5), 0.8); ROOFG = mat("roofg", (0.36, 0.5, 0.44), 0.8)
FENCE = mat("fence", (0.62, 0.6, 0.56)); GREENF = mat("greenf", (0.2, 0.42, 0.3), 0.6, 0.3)
DESK = mat("desk", (0.72, 0.56, 0.36), 0.6); STEEL = mat("steel", (0.35, 0.36, 0.38), 0.4, 0.7); BOARD = mat("board", (0.12, 0.3, 0.22), 0.7)
LOCK = mat("lock", (0.5, 0.6, 0.66), 0.5, 0.4); BOOK = [mat("b%d" % k, c) for k, c in enumerate([(0.6, 0.2, 0.2), (0.2, 0.35, 0.6), (0.75, 0.62, 0.25), (0.25, 0.5, 0.3)])]
BUS = mat("bus", (0.95, 0.72, 0.1), 0.5); TIRE = mat("tire", (0.08, 0.08, 0.08)); LEAF = mat("leaf", (0.25, 0.42, 0.2)); BARK = mat("bark", (0.36, 0.26, 0.18))
LAMP = mat("lamp", (1.0, 0.9, 0.7), emit=3.0); BLOOD = mat("blood", (0.35, 0.05, 0.04), 0.4); PAPER = mat("paper", (0.9, 0.9, 0.85))
OUTSIDE = ".,zTLVbxXk3p"
def bld(i, j):                    # part of the school building (room / wall next to a room / rooftop / stair)?
    return ch(i, j) in "o8^"
# ---------------------------------------------------------------- ground
for j in range(NR):
    for i in range(NC):
        c = ch(i, j); p = P(i + 0.5, j + 0.5)
        if c in ".zLVb": box(p + V((0, 0, -0.05)), (C, C, 0.1), ASPH)
        elif c in ",Txk3p": box(p + V((0, 0, -0.05)), (C, C, 0.1), FIELD)
        elif c == "o": box(p + V((0, 0, -0.04)), (C, C, 0.08), CORR if 7 <= j <= 9 else FLOOR)
if not EXPORT: box(V((0, 0, -0.2)), (NC * C + 120, NR * C + 120, 0.2), mat("outside", (0.3, 0.29, 0.27)))   # the town around
# track ring painted round the field
VIS[0] = True
for t in range(64):
    a = t / 64 * math.tau; cx, cy = P(19, 22).x, P(19, 22).y
    box(V((cx + math.cos(a) * 15, cy + math.sin(a) * 6.5, 0.012)), (1.6, 0.14, 0.02), PAPER, rz=a + math.pi / 2)
VIS[0] = False
# ---------------------------------------------------------------- walls
for j in range(NR):
    for i in range(NC):
        if ch(i, j) != "#": continue
        nb = [ch(i + di, j + dj) for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1))]
        p = P(i + 0.5, j + 0.5)
        if i in (0, NC - 1) or j in (0, NR - 1) or (not any(n in "o8^" for n in nb) and not any(bld(i + di, j + dj) for di in (-1, 0, 1) for dj in (-1, 0, 1))):
            if any(n in OUTSIDE for n in nb) or i in (0, NC - 1) or j in (0, NR - 1):
                box(p + V((0, 0, 0.6)), (C, C if i in (0, NC - 1) else 0.4, 1.2), FENCE) if j in (0, NR - 1) else box(p + V((0, 0, 0.6)), (0.4 if i in (0, NC - 1) else C, C, 1.2), FENCE)
                box(p + V((0, 0, 1.9)), (C if j in (0, NR - 1) else 0.08, C if i in (0, NC - 1) else 0.08, 1.4), GREENF)
            else:
                box(p + V((0, 0, 3.4)), (C, C, 6.8), WALL2, roof=False)          # solid building mass (2nd storey look)
            continue
        outer = any(n in OUTSIDE for n in nb)
        h = 6.8 if outer else 3.2
        box(p + V((0, 0, h / 2)), (C, C, h), WALL)
        if outer:
            VIS[0] = True
            box(p + V((0, 0, 3.4)), (C + 0.02, C + 0.02, 0.35), STRIPE)        # green band between the storeys
            for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if ch(i + di, j + dj) in OUTSIDE:                               # window panes on the outer face, both storeys
                    n = V((di, -dj, 0))
                    for z in (1.9, 5.2):
                        w = box(p + n * (C / 2 + 0.01) + V((0, 0, z)), (1.3 if dj else 0.04, 0.04 if dj else 1.3, 1.3), GLASS if random.random() > 0.2 else GLASSB)
            VIS[0] = False
# roofs over the rooms (taken off for the cutaway) and a 2nd storey slab over the main block
for j in range(NR):
    for i in range(NC):
        if ch(i, j) == "o": box(P(i + 0.5, j + 0.5, 3.35), (C, C, 0.3), ROOF, roof=True)
        inner_wall = ch(i, j) == "#" and not any(ch(i + di, j + dj) in OUTSIDE for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        if (ch(i, j) == "o" or inner_wall) and 3 <= j <= 14 and 6 <= i <= 31:      # 2nd storey (outside look) over the main block
            box(P(i + 0.5, j + 0.5, 5.1), (C, C, 3.2), WALL, roof=True); box(P(i + 0.5, j + 0.5, 6.85), (C, C, 0.15), ROOFG, roof=True)
# rooftop terrace (8) with railing, stairs (^)
for j in range(NR):
    for i in range(NC):
        if ch(i, j) == "8":
            box(P(i + 0.5, j + 0.5, 1.6), (C, C, 3.2), WALL2); box(P(i + 0.5, j + 0.5, 3.22), (C, C, 0.06), ROOFG)
            for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if ch(i + di, j + dj) not in "8^>":
                    box(P(i + 0.5 + di * 0.48, j + 0.5 + dj * 0.48, 3.75), (C if dj else 0.06, 0.06 if dj else C, 1.0), STEEL)
        if ch(i, j) == ">":
            i0 = i
            while ch(i0 - 1, j) == ">": i0 -= 1
            run = 0
            while ch(i0 + run, j) == ">": run += 1
            rise = 3.2 / run; base = (i - i0) * rise
            VIS[0] = True
            for k in range(4):
                box(P(i + (k + 0.5) / 4, j + 0.5, (base + rise * (k + 1) / 4) / 2), (C / 4, C, base + rise * (k + 1) / 4), CORR)
            VIS[0] = False
# ---------------------------------------------------------------- rooms: what is in them
def classroom(i0, j0, i1, j1, board_side="n"):
    x0 = P(i0, j0); x1 = P(i1, j1)
    for r in range(3):                                  # 3 rows 1.7 m apart: a zombie (1 m wide) gets between them
        for c in range(5):
            x = x0.x + 1.6 + c * ((x1.x - x0.x - 3.2) / 4); y = x0.y - 2.4 - r * 1.7
            if random.random() < 0.15: box(V((x, y, 0.2)), (0.6, 0.45, 0.06), DESK, rz=random.uniform(0, 3)); continue   # knocked over
            box(V((x, y, 0.72)), (0.6, 0.45, 0.04), DESK, rz=random.uniform(-.1, .1))
            for dx in (-0.26, 0.26): box(V((x + dx, y, 0.36)), (0.04, 0.4, 0.7), STEEL)
            VIS[0] = True; box(V((x, y - 0.4, 0.44)), (0.4, 0.36, 0.04), DESK); VIS[0] = False
    VIS[0] = True; box(V(((x0.x + x1.x) / 2, x0.y - 0.15, 1.5)), ((x1.x - x0.x) * 0.6, 0.06, 1.1), BOARD); VIS[0] = False
    for k in range(6): box(V((x1.x - 0.4, x0.y - 1.0 - k * 0.5, 0.9)), (0.45, 0.45, 1.8), LOCK)
for i0 in (7, 14, 21): classroom(i0, 4, i0 + 6, 7)
def library(i0, j0, i1, j1):
    x0 = P(i0, j0); x1 = P(i1, j1)
    for r in range(3):
        for k in range(5):
            x = x0.x + 1.4 + k * 1.9; y = x0.y - 1.4 - r * 1.8
            box(V((x, y, 1.0)), (1.5, 0.35, 2.0), DESK)
            VIS[0] = True
            for b in range(8): box(V((x - 0.65 + b * 0.18, y - 0.18, 0.5 + (b % 3) * 0.6)), (0.12, 0.02, 0.3), BOOK[b % 4])
            VIS[0] = False
library(16, 11, 22, 14)
def lab(i0, j0, i1, j1):
    x0 = P(i0, j0)
    for r in range(2):
        for k in range(2): box(V((x0.x + 2.4 + k * 4.2, x0.y - 1.8 - r * 2.6, 0.45)), (3.0, 1.1, 0.9), mat("labt", (0.2, 0.22, 0.24)))
lab(9, 11, 15, 14)
for k in range(3):                                                    # 교무실 desks
    box(V((P(23, 11).x + 1.6 + k * 2.2, P(23, 11).y - 2.0, 0.72)), (1.6, 0.8, 0.05), DESK)
for r in range(2):                                                    # 급식실 tables
    for k in range(2):
        box(V((P(4, 17).x + 2.4 + k * 4.0, P(4, 17).y - 2.4 - r * 3.0, 0.72)), (3.2, 0.9, 0.06), STEEL)
# ---------------------------------------------------------------- yard
for j in range(NR):
    for i in range(NC):
        c = ch(i, j); p = P(i + 0.5, j + 0.5)
        if c == "3": box(p + V((0, 0, 0.6)), (C, C, 1.2), WALL2)
        if EXPORT and c in "TLb": continue                            # (the game puts lamps, trees and barrels itself)
        if c == "T": cyl(p + V((0, 0, 1.5)), 0.2, 3.0, BARK); bpy.ops.mesh.primitive_ico_sphere_add(radius=1.6, location=p + V((0, 0, 3.6))); bpy.context.active_object.data.materials.append(LEAF)
        if c == "L": cyl(p + V((0, 0, 2.5)), 0.08, 5.0, STEEL); box(p + V((0.4, 0, 5.0)), (0.9, 0.25, 0.12), LAMP)
        if c == "b": cyl(p + V((0, 0, 0.45)), 0.3, 0.9, mat("drum", (0.35, 0.4, 0.25)))
        if c in "xX": box(p + V((0, 0, 0.55 if c == "x" else 1.1)), (1.4, 1.4, 1.1 if c == "x" else 2.2), DESK)
        VIS[0] = c == "k"
        if c == "k" and ch(i - 1, j) != "k":                          # 철봉 / 농구대 (2 cells)
            if i < 20:
                for dx in (0, 1.4, 2.8): cyl(p + V((dx - 0.6, 0, 1.0)), 0.05, 2.0, STEEL)
                cyl(p + V((0.8, 0, 2.0)), 0.035, 3.4, STEEL, rot=(0, math.pi / 2, 0))
            else:
                cyl(p + V((0.9, 0.6, 1.6)), 0.08, 3.2, STEEL); box(p + V((0.9, 0.2, 3.3)), (1.6, 0.06, 1.0), PAPER); cyl(p + V((0.9, -0.05, 2.95)), 0.25, 0.03, mat("hoop", (0.9, 0.3, 0.1)), rot=(0, 0, 0), v=16)
        if c == "V" and ch(i - 1, j) != "V":                          # school bus
            box(p + V((2.0, 0, 1.6)), (8.5, 2.4, 2.6), BUS); box(p + V((2.0, 0, 2.2)), (8.4, 2.42, 0.8), GLASSB)
            for dx in (-1.0, 5.0):
                for dy in (-1.15, 1.15): cyl(p + V((dx, dy, 0.45)), 0.45, 0.3, TIRE, rot=(math.pi / 2, 0, 0))
VIS[0] = False
# the school bus by the gate (solid: climb its roof)
bp = P(11, 28.5)
box(bp + V((2.0, 0, 1.6)), (8.5, 2.4, 2.6), BUS)
VIS[0] = True
box(bp + V((2.0, 0, 2.2)), (8.4, 2.42, 0.8), GLASSB)
for dx in (-1.0, 5.0):
    for dy in (-1.15, 1.15): cyl(bp + V((dx, dy, 0.45)), 0.45, 0.3, TIRE, rot=(math.pi / 2, 0, 0))
VIS[0] = False
# the gate: two pillars at the gap in the south wall
for i in (6, 10):
    box(P(i, 27.5, 1.6), (0.8, 0.8, 3.2), WALL2)
# a little mess: papers, blood
VIS[0] = True
random.seed(3)
for k in range(60):
    j = random.randrange(NR); i = random.randrange(NC)
    if ch(i, j) in "o,.": box(P(i + random.random(), j + random.random(), 0.02), (0.3, 0.22, 0.01), PAPER if k % 4 else BLOOD, rz=random.random() * 3)
# fluorescent lights on the corridor / room ceilings (some dead: the game flickers them)
for j in range(NR):
    for i in range(NC):
        if ch(i, j) == "o" and (i + j) % 3 == 0:
            if random.random() < 0.3: continue
            L = bpy.data.lights.new("fl", "AREA"); L.energy = 90; L.size = 1.2; L.color = (0.95, 0.98, 1.0)
            lo = bpy.data.objects.new("fl", L); sc0 = bpy.context.scene; sc0.collection.objects.link(lo); lo.location = P(i + 0.5, j + 0.5, 3.05); lo.rotation_euler = (math.pi, 0, 0)
            box(P(i + 0.5, j + 0.5, 3.17), (1.2, 0.2, 0.04), LAMP)
            if EXPORT: lo.hide_render = True
VIS[0] = False
if EXPORT:                                            # join: Quarter (the game makes it solid) + Props (looks only), then glTF
    for o in list(bpy.data.objects):
        if o.type != "MESH": bpy.data.objects.remove(o)
    groups = {"Quarter": [o for o in bpy.data.objects if not o.get("vis")], "Props": [o for o in bpy.data.objects if o.get("vis")]}
    for name, objs in groups.items():
        for x in bpy.context.selected_objects: x.select_set(False)
        for o in objs: o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join(); j = bpy.context.active_object; j.name = name
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in bpy.data.objects: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath="/home/user/Reborn/game/assets/maps/zombie_school.gltf", export_format="GLTF_SEPARATE",
        use_selection=True, export_apply=True, export_materials="EXPORT", export_cameras=False, export_lights=False)
    print("EXPORTED", {k: len(v) for k, v in groups.items()})
    sys.exit(0)
# figure for scale (1.55 m)
FIG = mat("fig", (0.95, 0.5, 0.15))
cyl(P(19, 16.5, 0.6), 0.22, 1.2, FIG); bpy.ops.mesh.primitive_uv_sphere_add(radius=0.22, location=P(19, 16.5, 1.38)); bpy.context.active_object.data.materials.append(FIG)
# ---------------------------------------------------------------- render
sc = bpy.context.scene
sc.render.engine = "CYCLES" if os.environ.get("NOGL") else "BLENDER_EEVEE"
if os.environ.get("NOGL"): sc.cycles.device = "CPU"; sc.cycles.samples = int(os.environ.get("SAMPLES", "40")); sc.cycles.use_denoising = False; sc.cycles.max_bounces = 3
sc.render.resolution_x = 1280; sc.render.resolution_y = 720
sc.view_settings.view_transform = "Filmic"; sc.view_settings.look = "Medium High Contrast"
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.95, 0.62, 0.42, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.2; sun.data.color = (1.0, 0.78, 0.55); sc.collection.objects.link(sun)
sun.data.angle = math.radians(4); sun.rotation_euler = (math.radians(62), 0, math.radians(-50))
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
def shot(name, loc, tgt, lens=28, roofs=True):
    for o in ROOF_OBJS: o.hide_render = not roofs
    cam.location = loc; cam.data.lens = lens
    cam.rotation_euler = (V(tgt) - V(loc)).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(OUT, name + ".png"); bpy.ops.render.render(write_still=True); print("RENDER", name)
only = os.environ.get("SHOTS", "aerial,cutaway,yard,hall").split(",")
if "aerial" in only: shot("aerial", (-30, -78, 46), (0, -2, 0), 26)
if "cutaway" in only: shot("cutaway", (8, -10, 52), (0, 12, 0), 26, roofs=False)
if "yard" in only: shot("yard", (P(30, 25).x, P(30, 25).y, 2.2), (P(12, 12).x, P(12, 12).y, 3.0), 22)
if "hall" in only: shot("hall", (P(29, 8.6).x, P(29, 8.6).y, 1.5), (P(8, 8.6).x, P(8, 8.6).y, 1.3), 20)
