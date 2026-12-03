# 좀비 맵 「무너진 다리」 (C안: 아래에서 위로) - geometry for the mockup and the game.
#   blender -b --python tools/blender/bridge_mock.py      -> game/assets/maps/zombie_bridge.gltf (Quarter = solid, Props = looks only)
# Blender axes: X east, Y north, Z up (the game: x, height, -y). A river gorge runs north-south; a highway bridge crosses
# it east-west at 6 m; its middle span fell into the gorge.
#   zone 0  강바닥 캠프 (start)       gorge floor, z 0
#   zone 1  무너진 경사판 (wave 2)    the fallen span, up onto the west pier cap (z 2.3)
#   zone 2  강둑 검문소 (wave 3)      a steel stair up the gorge wall to the north-west bank top (z 6)
#   zone 3  다리 위 헬기장 (wave 4)   the west deck (z 6) through a gap in its parapet; heli pad at the broken end
import bpy, math, os, random, sys
from mathutils import Vector as V
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
MATS = {}
def mat(n, rgb, rough=0.85, metal=0.0, emit=0.0):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[c ** 2.2 for c in rgb], 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if emit: b.inputs["Emission Color"].default_value = (*[c ** 2.2 for c in rgb], 1); b.inputs["Emission Strength"].default_value = emit
    MATS[n] = m; return m
VIS = [False]
def _tag(o):
    if VIS[0]: o["vis"] = True
    return o
def box(c, s, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=rot); o = bpy.context.active_object
    o.scale = s; o.data.materials.append(m); return _tag(o)
def cyl(c, r, d, m, rot=(0, 0, 0), v=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=v, radius=r, depth=d, location=c, rotation=rot); o = bpy.context.active_object
    o.data.materials.append(m); return _tag(o)
random.seed(7)
CONC = mat("conc", (0.6, 0.59, 0.56)); CONC2 = mat("conc2", (0.48, 0.47, 0.45)); ASPH = mat("asph", (0.22, 0.22, 0.23), 0.9)
LINE = mat("line", (0.92, 0.88, 0.7), 0.7); LINEY = mat("liney", (0.9, 0.7, 0.15), 0.7)
GRAVEL = mat("gravel", (0.55, 0.5, 0.42), 0.95); SAND = mat("sand", (0.72, 0.64, 0.48), 0.95); DIRT = mat("dirt", (0.42, 0.34, 0.25), 0.95)
GRASS = mat("grass", (0.36, 0.42, 0.24), 0.95); ROCK = mat("rock", (0.45, 0.42, 0.38), 0.9)
WATER = mat("water", (0.16, 0.3, 0.34), 0.08, 0.0); REBAR = mat("rebar", (0.42, 0.24, 0.14), 0.6, 0.5)
STEEL = mat("steel", (0.36, 0.37, 0.4), 0.45, 0.7); RAIL = mat("rail", (0.7, 0.7, 0.72), 0.4, 0.8); RUST = mat("rust", (0.45, 0.28, 0.16), 0.8, 0.3)
OLIVE = mat("olive", (0.32, 0.36, 0.22)); TENT = mat("tent", (0.38, 0.42, 0.28), 0.95); CANVAS = mat("canvas", (0.62, 0.56, 0.42), 0.95)
SANDBAG = mat("sandbag", (0.6, 0.52, 0.36), 0.95); WOOD = mat("wood", (0.5, 0.36, 0.22)); CRATE = mat("crate", (0.55, 0.42, 0.26))
TIRE = mat("tire", (0.07, 0.07, 0.07)); GLASS = mat("glass", (0.15, 0.2, 0.24), 0.15, 0.4)
FIRE = mat("fire", (1.0, 0.55, 0.15), emit=6.0); LAMP = mat("lamp", (1.0, 0.92, 0.75), emit=5.0); FLARE = mat("flare", (1.0, 0.15, 0.1), emit=8.0)
BUS = mat("bus", (0.85, 0.62, 0.12), 0.5); CARS = [mat("car%d" % k, c, 0.4, 0.3) for k, c in enumerate([(0.55, 0.12, 0.1), (0.15, 0.25, 0.42), (0.72, 0.7, 0.64), (0.2, 0.22, 0.2), (0.6, 0.55, 0.3)])]
POLICE = mat("police", (0.9, 0.9, 0.92), 0.4, 0.2); HPAD = mat("hpad", (0.95, 0.95, 0.9), 0.6); CONT = [mat("cont0", (0.18, 0.36, 0.55)), mat("cont1", (0.6, 0.22, 0.15))]
def car(x, y, z, rz, m, roll=0.0, pitch=0.0):
    r = (pitch, roll, rz)
    box((x, y, z + 0.55), (4.3, 1.9, 0.8), m, r)
    box((x - 0.2 * math.cos(rz), y - 0.2 * math.sin(rz), z + 1.15), (2.3, 1.7, 0.6), GLASS, r)
    VIS[0] = True
    for sx in (-1.4, 1.4):
        for sy in (-0.95, 0.95):
            cyl((x + sx * math.cos(rz) - sy * math.sin(rz), y + sx * math.sin(rz) + sy * math.cos(rz), z + 0.35), 0.36, 0.25, TIRE, (math.pi / 2, 0, rz))
    VIS[0] = False
def sandbags(x0, y0, x1, y1, h=1.0, z=0.0):
    L = math.hypot(x1 - x0, y1 - y0); rz = math.atan2(y1 - y0, x1 - x0); n = max(1, int(L / 0.7))
    box(((x0 + x1) / 2, (y0 + y1) / 2, z + h / 2), (L, 0.8, h), SANDBAG, (0, 0, rz))
    VIS[0] = True
    for r in range(int(h / 0.25)):
        for k in range(n):
            t = (k + 0.5 + (0.5 if r % 2 else 0)) / n
            if t > 1: continue
            box((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, z + 0.12 + r * 0.25), (0.7, 0.86, 0.22), SANDBAG, (0, 0, rz))
    VIS[0] = False
def lift(objs, z):
    for o in objs: o.location.z += z
def tent(x, y, z, rz, m=TENT, L=4.0):
    o = cyl((x, y, z + 1.0), 1.55, L, m, (math.pi / 2, 0, rz), v=3); o.rotation_euler = (math.pi / 2, math.pi / 2, rz)
    o.scale = (1.0, 0.85, 1.0); return o
def crates(x, y, z, n=3):
    for k in range(n):
        box((x + (k % 2) * 1.1, y + (k // 2) * 1.1, z + 0.5 + (0.0 if k < 2 else 0.0)), (1.0, 1.0, 1.0), CRATE, (0, 0, random.uniform(-0.2, 0.2)))
def lamp_post(x, y, z, lean=0.0, lit=True):
    VIS[0] = True
    cyl((x, y, z + 3.5), 0.1, 7.0, STEEL, (lean, 0, 0)); box((x, y + 0.8 * math.cos(lean), z + 7.0 - 3.5 * (1 - math.cos(lean))), (0.4, 1.6, 0.15), STEEL)
    if lit: box((x, y + 1.4, z + 6.88), (0.35, 0.5, 0.08), LAMP)
    VIS[0] = False
def fence(x0, y0, x1, y1, z, h=3.0):           # chain-link: solid (bodies stop), looks see-through-ish
    L = math.hypot(x1 - x0, y1 - y0); rz = math.atan2(y1 - y0, x1 - x0)
    box(((x0 + x1) / 2, (y0 + y1) / 2, z + h / 2), (L, 0.08, h), mat("mesh", (0.5, 0.52, 0.5), 0.6, 0.6), (0, 0, rz))
    VIS[0] = True
    for k in range(int(L / 3) + 1):
        t = k / max(1, int(L / 3)); cyl((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, z + h / 2), 0.05, h, STEEL)
    VIS[0] = False
BANK = 6.0; FLOOR = 0.0; CAP = 2.3; X0, X1, Y0, Y1 = -48.0, 30.0, -34.0, 34.0
# ---------------------------------------------------------------- the gorge
box((0, 0, -0.5), (26, Y1 - Y0, 1.0), GRAVEL)                                             # floor x -13..13
for sx in (-1, 1):
    a = -48 if sx < 0 else 16; b = -16 if sx < 0 else 30
    box(((a + b) / 2, 0, BANK / 2 - 0.5), (b - a, Y1 - Y0, BANK + 1), DIRT)                # banks
    box((sx * 14.6, 0, BANK / 2 - 0.1), (3.4, Y1 - Y0, BANK + 0.2), ROCK, (0, sx * math.radians(-10), 0))   # rock faces
VIS[0] = True
for sx in (-1, 1):
    a = -48 if sx < 0 else 16; b = -16 if sx < 0 else 30
    box(((a + b) / 2, 0, BANK + 0.02), (b - a, Y1 - Y0, 0.04), GRASS)
    for k in range(26):                                                                    # boulders along the rock face
        y = random.uniform(Y0, Y1); s = random.uniform(0.6, 1.6)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=s, location=(sx * random.uniform(11.5, 12.8), y, s * 0.4)); bo = bpy.context.active_object; bo.data.materials.append(ROCK); _tag(bo)
box((7.5, 0, 0.03), (9, Y1 - Y0, 0.06), WATER)                                            # the shallow river, east half of the floor
box((7.5 - 4.6, 0, 0.02), (0.6, Y1 - Y0, 0.05), SAND); box((7.5 + 4.6, 0, 0.02), (0.6, Y1 - Y0, 0.05), SAND)
VIS[0] = False
for sy in (-1, 1):                                                                        # flood barriers at the ends of the floor
    box((0, sy * (Y1 - 0.4), 1.6), (26, 0.8, 3.2), CONC2)
    VIS[0] = True; box((0, sy * (Y1 - 0.4), 3.25), (26, 0.9, 0.1), LINEY); VIS[0] = False
# ---------------------------------------------------------------- the west deck (z 6), on the bank and over the gorge to x -8
DX0, DX1 = X0, -8.0
box(((DX0 + DX1) / 2, 0, BANK - 0.6), (DX1 - DX0, 12, 1.2), CONC)                         # deck slab (bottom 4.8 over the gorge)
VIS[0] = True
box(((DX0 + DX1) / 2, 0, BANK + 0.02), (DX1 - DX0, 9.4, 0.04), ASPH)
for k in range(int((DX1 - DX0) / 4)):                                                      # lane dashes + edge lines
    box((DX0 + 2 + k * 4, 0, BANK + 0.05), (2.2, 0.15, 0.01), LINE)
for sy in (-1, 1): box(((DX0 + DX1) / 2, sy * 4.4, BANK + 0.05), (DX1 - DX0, 0.12, 0.01), LINE)
for gx in (-15.5, -10.0):                                                                  # girders under the gorge part
    for sy in (-3.5, 3.5): box((-12, sy, 4.4), (8, 0.5, 0.8), CONC2)
VIS[0] = False
for sy in (-1, 1):                                                                        # parapets (gap on the north side for the wave-4 gate)
    for a, b in ((DX0, -32.0), (-28.0, DX1)) if sy > 0 else ((DX0, DX1),):
        box(((a + b) / 2, sy * 5.8, BANK + 0.55), (b - a, 0.4, 1.1), CONC2)
        fence(a, sy * 5.8, b, sy * 5.8, BANK + 1.1, 1.6) if b < -16 else None
VIS[0] = True
for sy in (-1, 1):
    for k in range(10): box((-15 + k * 0.7 - 2, sy * 5.8, BANK + 1.35), (0.06, 0.06, 0.5), RAIL)
    box((-12, sy * 5.8, BANK + 1.6), (8, 0.08, 0.08), RAIL)
VIS[0] = False
# the broken end: jagged concrete, dangling rebar
VIS[0] = True
for k in range(7):
    box((DX1 + random.uniform(0.1, 0.9), -5 + k * 1.6, BANK - 0.6 + random.uniform(-0.4, 0.2)), (random.uniform(0.6, 1.4), 1.4, random.uniform(0.6, 1.1)), CONC, (random.uniform(-0.3, 0.3), random.uniform(-0.4, 0.4), 0))
for k in range(12):
    cyl((DX1 + 0.6, -5.2 + k * 0.95, BANK - 1.3), 0.04, random.uniform(1.2, 2.6), REBAR, (random.uniform(-0.3, 0.3), random.uniform(0.5, 1.2), 0), v=5)
VIS[0] = False
# piers: a wide cap (the wave-2 platform, top 2.3) under the broken end, columns up to the deck
box((-10.0, 0, CAP / 2), (8.0, 10.0, CAP), CONC2)
for sy in (-3.6, 3.6): box((-12.5, sy, (CAP + 4.8) / 2), (1.3, 1.3, 4.8 - CAP), CONC)
VIS[0] = True
box((-10.0, 0, CAP + 0.02), (7.8, 9.8, 0.04), mat("capstain", (0.5, 0.48, 0.44)))
for k in range(6): box((-6.15, -4.5 + k * 1.8, CAP + 0.5), (0.06, 0.06, 1.0), RAIL)       # a guard rail along the cap's open edge
box((-6.15, 0, CAP + 1.0), (0.06, 9.6, 0.06), RAIL)
VIS[0] = False
# the fallen span: from the cap edge (x -6, z 2.3) down to the gravel (x 4.6, z 0) - the wave-2 way up
ang = math.atan2(CAP, 10.6); Ls = 10.6 / math.cos(ang)
box((-0.7, 0, CAP / 2 - 0.4 * math.cos(ang)), (Ls, 10, 0.8), CONC, (0, ang, 0))
VIS[0] = True
box((-0.7, 0, CAP / 2 + 0.02), (Ls, 7.8, 0.04), ASPH, (0, ang, 0))
for k in range(3): box((-5 + k * 3.6, 0, CAP * (1 - (k * 3.6 + 1) / 10.6) + 0.06), (2.0, 0.15, 0.01), LINE, (0, ang, 0))
for k in range(8): cyl((4.2, -4.6 + k * 1.3, 0.4), 0.04, 1.6, REBAR, (random.uniform(-0.5, 0.5), 1.3, 0), v=5)
VIS[0] = False
car(1.8, -2.6, 0.55, 0.15, CARS[1], 0.0, ang)                                              # a car slid down the span
box((-2.6, 3.4, 1.4), (0.4, 3.2, 1.1), CONC2, (0, ang, 0))                                  # a piece of parapet still on it
# the rest of the fallen span, broken in the river
box((9.0, -2.0, 0.6), (9, 9, 1.0), CONC, (math.radians(6), math.radians(-14), math.radians(12)))
VIS[0] = True; box((9.0, -2.0, 1.15), (8.6, 7, 0.04), ASPH, (math.radians(6), math.radians(-14), math.radians(12))); VIS[0] = False
car(10.5, 6.0, 0.0, 1.3, CARS[3], math.radians(70))                                         # a car on its side in the water
# the east deck (scenery: the far side), its broken end and an east pier
box(((8 + X1) / 2, 0, BANK - 0.6), (X1 - 8, 12, 1.2), CONC); VIS[0] = True; box(((8 + X1) / 2, 0, BANK + 0.02), (X1 - 8, 9.4, 0.04), ASPH); VIS[0] = False
for sy in (-1, 1): box(((8 + X1) / 2, sy * 5.8, BANK + 0.55), (X1 - 8, 0.4, 1.1), CONC2)
for sy in (-3.6, 3.6): box((11.0, sy, 2.4), (1.4, 1.4, 4.8), CONC)
box((15.5, 1.2, BANK + 1.6), (9, 2.6, 3.2), POLICE, (0, 0, math.radians(-18)))             # a truck trailer hanging off the east end
box((10.2, -0.5, BANK + 1.0), (2.6, 2.4, 2.2), CARS[0], (0, math.radians(-25), math.radians(-30)))
# ---------------------------------------------------------------- zone 0: the river camp on the gorge floor (start)
for (x, y, rz) in ((-9.5, 14, 0.1), (-5.5, 19, -0.3), (-10.5, 21, 0.4)): tent(x, y, 0.0, rz)
sandbags(-12, 9.5, -3, 9.5); sandbags(-3, 9.5, -1, 13); sandbags(-12, 26, -4, 26)
VIS[0] = True
cyl((-6.0, 14.0, 0.15), 0.6, 0.3, ROCK, v=8); cyl((-6.0, 14.0, 0.45), 0.35, 0.5, FIRE, v=6)         # campfire
for k in range(5): box((-6 + math.cos(k) * 1.2, 14 + math.sin(k) * 1.2, 0.25), (0.9, 0.3, 0.3), WOOD, (0, 0, k))
for k in range(9): box((-11 + k * 1.0, 12.5, 2.2 + 0.25 * math.sin(k)), (0.12, 0.12, 0.12), LAMP)   # string lights
VIS[0] = False
crates(-2.8, 16.0, 0.0, 4); car(-4.0, 23.0, 0.0, 1.6, OLIVE)
box((3.4, 18.0, 0.35), (4.4, 1.6, 0.7), WOOD, (0, 0, 0.25))                                 # a boat pulled up on the shore
box((-11.5, 17.5, 0.6), (1.4, 1.0, 1.2), STEEL)                                             # generator
VIS[0] = True
for (x, y) in ((-12.0, 10.5), (-2.0, 24.5)):
    cyl((x, y, 1.6), 0.07, 3.2, STEEL); box((x, y, 3.2), (0.7, 0.3, 0.5), STEEL); box((x, y + 0.18, 3.2), (0.6, 0.05, 0.4), LAMP)
VIS[0] = False
# rubble under the bridge on the south side of the floor
for k in range(14):
    box((random.uniform(-12, 2), random.uniform(-26, -7), random.uniform(0.2, 0.6)), (random.uniform(0.8, 2.4), random.uniform(0.8, 2.0), random.uniform(0.4, 1.2)), CONC2, (random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), random.uniform(0, 3)))
car(-7.0, -14.0, 0.0, 0.7, CARS[4], 0.0, math.radians(8))
# ---------------------------------------------------------------- zone 2: the steel stair up the gorge wall (wave 3) to the bank checkpoint
SY0, SY1 = 6.0, 17.0                                                                      # from the cap (y 6, z 2.3) north to y 17 at z 6
sang = math.atan2(BANK - CAP, SY1 - SY0); sl = (SY1 - SY0) / math.cos(sang)
box((-12.2, (SY0 + SY1) / 2, (CAP + BANK) / 2 - 0.1), (1.8, sl, 0.2), STEEL, (sang, 0, 0))
box((-12.2, 5.0, CAP - 0.1), (1.8, 2.0, 0.2), STEEL)                                         # landing off the cap
box((-14.2, 18.0, BANK - 0.1), (5.6, 2.2, 0.2), STEEL)                                       # landing over the rock face onto the bank
VIS[0] = True
for sx in (-1.1, 1.1):
    box((-12.2 + sx, (SY0 + SY1) / 2, (CAP + BANK) / 2 + 0.9), (0.06, sl, 0.06), RAIL, (sang, 0, 0))
    for k in range(8): cyl((-12.2 + sx, SY0 + k * 1.5, CAP + (BANK - CAP) * k * 1.5 / (SY1 - SY0) + 0.5), 0.03, 1.0, RAIL)
for k in range(int(sl / 0.32)):                                                            # treads
    t = (k + 0.5) / int(sl / 0.32); box((-12.2, SY0 + (SY1 - SY0) * t, CAP + (BANK - CAP) * t + 0.02), (1.7, 0.08, 0.04), RUST)
cyl((-12.2, 11.5, 2.0), 0.12, 4.0, STEEL)                                                   # a prop under the stair
VIS[0] = False
# the checkpoint on the north-west bank (x -46..-17, y 7..32)
sandbags(-26, 9.0, -18, 9.0, z=BANK); sandbags(-26, 9.0, -26, 13, z=BANK); sandbags(-36, 22, -28, 22, z=BANK); sandbags(-36, 22, -36, 27, z=BANK)
tent(-40, 14, BANK, 0.0, CANVAS, 6.0); tent(-40, 20.5, BANK, 0.0, CANVAS, 6.0)
box((-22.0, 26.0, BANK + 1.3), (6.0, 2.44, 2.6), CONT[0]); box((-22.0, 29.0, BANK + 1.3), (6.0, 2.44, 2.6), CONT[1], (0, 0, 0.05))
car(-31.0, 14.5, BANK, 0.0, OLIVE); box((-31.6, 14.5, BANK + 1.9), (2.6, 2.0, 1.6), CANVAS)  # army truck (bed cover)
crates(-28.0, 18.0, BANK, 4)
VIS[0] = True
for (x, y) in ((-44, 8), (-44, 12), (-40, 8), (-40, 12)): cyl((x, y, BANK + 2.5), 0.12, 5.0, WOOD)   # watchtower
box((-42, 10, BANK + 5.0), (5, 5, 0.2), WOOD); box((-42, 10, BANK + 6.6), (5.4, 5.4, 0.15), CANVAS)
for (x, y) in ((-19.0, 10.5), (-34.0, 24.0)):
    cyl((x, y, BANK + 2.0), 0.08, 4.0, STEEL); box((x, y, BANK + 4.0), (0.8, 0.4, 0.6), STEEL); box((x, y - 0.22, BANK + 4.0), (0.7, 0.05, 0.5), LAMP)
VIS[0] = False
fence(X0 + 0.2, Y1 - 0.3, -16.2, Y1 - 0.3, BANK); fence(X0 + 0.3, 6.2, X0 + 0.3, Y1, BANK)
VIS[0] = True
for k in range(10): box((-17.0, 8 + k * 2.6, BANK + 0.5), (0.2, 0.2, 1.0), STEEL)            # guard rail along the gorge edge
box((-17.0, 20, BANK + 0.9), (0.08, 26, 0.12), RAIL)
VIS[0] = False
box((-17.0, 24, BANK + 0.6), (0.3, 18, 1.2), CONC2)                                         # (a low wall there, so nobody walks off the edge)
# the south-west bank: trees, unreachable
VIS[0] = True
for k in range(14):
    x = random.uniform(-46, -19); y = random.uniform(-32, -9)
    cyl((x, y, BANK + 1.5), 0.25, 3.0, WOOD, v=6); bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=random.uniform(1.6, 2.4), location=(x, y, BANK + 4.0)); t = bpy.context.active_object; t.data.materials.append(mat("leaf", (0.25, 0.36, 0.18))); _tag(t)
VIS[0] = False
fence(X0 + 0.2, Y0 + 0.3, -16.2, Y0 + 0.3, BANK)
# ---------------------------------------------------------------- zone 3: the deck (wave 4) - wrecks, the bus, the heli pad at the broken end
box((-25.0, -2.0, BANK + 1.6), (11.5, 2.6, 3.0), BUS, (0, 0, math.radians(14)))
VIS[0] = True
for k in range(6): box((-25.0 + (k - 2.5) * 1.7 * math.cos(math.radians(14)), -2.0 + (k - 2.5) * 1.7 * math.sin(math.radians(14)) - 1.32, BANK + 2.3), (1.3, 0.05, 0.9), GLASS, (0, 0, math.radians(14)))
VIS[0] = False
for (x, y, rz, m) in ((-36, 2.5, 0.2, CARS[0]), (-40, -2.5, -0.15, CARS[2]), (-18.5, 3.0, 1.2, CARS[4]), (-31, -3.2, 2.9, CARS[1])): car(x, y, BANK, rz, m)
car(-44.5, 0.5, BANK, 1.5, POLICE)
box((-12.5, 0, BANK + 0.08), (7.5, 7.5, 0.16), mat("padbase", (0.2, 0.21, 0.22)))           # heli pad
VIS[0] = True
cyl((-12.5, 0, BANK + 0.17), 3.2, 0.02, HPAD, v=32); cyl((-12.5, 0, BANK + 0.18), 2.9, 0.02, mat("padbase", (0.2, 0.21, 0.22)), v=32)
for (dx, dy, sx, sy) in ((-0.9, 0, 0.35, 2.4), (0.9, 0, 0.35, 2.4), (0, 0, 1.5, 0.35)): box((-12.5 + dx, dy, BANK + 0.2), (sx, sy, 0.01), HPAD)
for (x, y) in ((-16.0, -3.4), (-16.0, 3.4), (-9.2, -3.4), (-9.2, 3.4)): cyl((x, y, BANK + 0.3), 0.12, 0.3, FLARE, v=8)
VIS[0] = False
crates(-17.5, -3.6, BANK, 3); sandbags(-20.5, -4.6, -20.5, -1.0, z=BANK)
for (x, y, lean) in ((-44, -5.4, 0.0), (-32, 5.4, 0.25), (-20, -5.4, -0.5), (-12, 5.4, 0.9)): lamp_post(x, y, BANK, lean, lean < 0.5)
# map edges: a wall where the deck runs off the map (west), the far banks fenced
box((X0 + 0.2, 0, BANK + 1.5), (0.4, 12, 3.0), CONC2)
VIS[0] = True; box((X0 + 0.5, 0, BANK + 1.2), (0.1, 10, 0.4), LINEY); VIS[0] = False
# ---------------------------------------------------------------- export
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
out = os.environ.get("OUT", "/home/user/Reborn/game/assets/maps/zombie_bridge.gltf")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLTF_SEPARATE", use_selection=True, export_apply=True, export_materials="EXPORT", export_cameras=False, export_lights=False)
print("EXPORTED", {k: len(v) for k, v in groups.items()})
