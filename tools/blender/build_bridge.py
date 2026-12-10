# 좀비 맵 「무너진 다리」 (C안: 아래에서 위로)
#   blender -b --python tools/blender/build_bridge.py
#     -> game/assets/maps/zombie_bridge.gltf (Quarter = solid, Props = looks only) + zombie_bridge.json
# Blender axes: X east, Y north, Z up (the game: x, height, -y). A river gorge runs north-south; a highway bridge crosses
# it east-west at 6 m; its middle span fell into the gorge.
#   zone 0  강바닥 캠프 (start)       gorge floor, z 0
#   zone 1  무너진 경사판 (wave 2)    the fallen span, up onto the west pier cap (z 2.3)
#   zone 2  강둑 검문소 (wave 3)      a steel stair up from the cap to the north-west bank top (z 6)
#   zone 3  다리 위 헬기장 (wave 4)   the west deck (z 6) through a gap in its north parapet; heli pad at the broken end
# The structure is made of the pieces in bridge_parts.py (also in the 제작 · 맵 catalogue, 다리); the props (tents,
# sandbags, cars, containers, lamps ...) are catalogue pieces placed by the game from the json "props" list.
import bpy, json, math, os, random, sys
from mathutils import Matrix
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bridge_parts as BP
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
MATS = {}
def mat(n, rgb, rough=0.85, metal=0.0, emit=0.0):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[c ** 2.2 for c in rgb], 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if emit: b.inputs["Emission Color"].default_value = (*[c ** 2.2 for c in rgb], 1); b.inputs["Emission Strength"].default_value = emit
    MATS[n] = m; return m
def box(c, s, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=rot); o = bpy.context.active_object
    o.scale = s; o.data.materials.append(m); return o
def cyl(c, r, d, m, rot=(0, 0, 0), v=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=v, radius=r, depth=d, location=c, rotation=rot); o = bpy.context.active_object
    o.data.materials.append(m); return o
def vis(o): o["vis"] = True; return o
M = BP.palette(mat)
H = {"box": box, "cyl": cyl, "vis": vis, "M": M}
def place(fn, loc, rz=0.0, **kw):
    """build a piece at the origin, then move it to `loc` turned `rz` degrees"""
    before = set(bpy.data.objects)
    fn(H, **kw)
    T = Matrix.Translation(loc) @ Matrix.Rotation(math.radians(rz), 4, "Z")
    for o in set(bpy.data.objects) - before: o.matrix_world = T @ o.matrix_world
random.seed(7)
GRAVEL = mat("gravel", (0.55, 0.5, 0.42), 0.95); SAND = mat("sand", (0.72, 0.64, 0.48), 0.95); DIRT = mat("dirt", (0.42, 0.34, 0.25), 0.95)
GRASS = mat("grass", (0.36, 0.42, 0.24), 0.95); WATER = mat("water", (0.16, 0.3, 0.34), 0.08); CONC2 = M["conc2"]
BANK = 6.0; CAP = 2.3; X0, X1, Y0, Y1 = -48.0, 30.0, -34.0, 34.0
# ---------------------------------------------------------------- the gorge: floor, banks, rock walls, river
box((0, 0, -0.5), (26, Y1 - Y0, 1.0), GRAVEL)                                             # floor x -13..13
box(((X0 - 16) / 2, 0, BANK / 2 - 0.5), (-16 - X0, Y1 - Y0, BANK + 1), DIRT)              # west bank x -48..-16
box(((16 + X1) / 2, 0, BANK / 2 - 0.5), (X1 - 16, Y1 - Y0, BANK + 1), DIRT)               # east bank x 16..30
for (a, b) in ((X0, -16.0), (16.0, X1)):
    for (c, d) in ((Y0, -6.0), (6.0, Y1)): vis(box(((a + b) / 2, (c + d) / 2, BANK + 0.02), (b - a, d - c, 0.04), GRASS))
for k in range(9):                                                                         # rock walls, 8 m pieces facing the river
    y = Y0 + 4 + k * 8 - (2 if k == 8 else 0)
    place(BP.rock_face, (-14.5, y, 0), 90, seed=k); place(BP.rock_face, (14.5, y, 0), -90, seed=k + 20)
vis(box((7.5, 0, 0.03), (9, Y1 - Y0, 0.06), WATER))                                        # the shallow river, east half of the floor
vis(box((2.9, 0, 0.02), (0.6, Y1 - Y0, 0.05), SAND)); vis(box((12.1, 0, 0.02), (0.6, Y1 - Y0, 0.05), SAND))
for sy in (-1, 1):                                                                        # flood barriers closing the ends of the floor
    for k in range(3): place(BP.flood_barrier, (-13 + 26 / 6 * (2 * k + 1), sy * (Y1 - 0.4), 0), 0 if sy > 0 else 180, L=26 / 3)
# ---------------------------------------------------------------- the west deck (z 6): on the bank and over the gorge to x -8
place(BP.deck, ((X0 - 8) / 2, 0, 0), 0, L=-8 - X0, top=BANK, broken=True, columns=False, gap=(-32 + 28, -28 + 28))
place(BP.pier_cap, (-10.0, 0, 0), 0, cap=CAP, deck_under=BANK - 1.2)                         # the wave-2 platform under the broken end
for sy in (-3.5, 3.5): box((-12, sy, 4.4), (8, 0.5, 0.8), CONC2)                           # girders under the gorge part
place(BP.fallen_span, (-0.7, 0, 0), 0, rise=CAP, run=10.6, width=10)                       # cap edge (x -6) down to the gravel (x 4.6)
RR = (math.radians(4), math.radians(-12), math.radians(6))                                 # the rest of it, broken in the river
box((10.6, -1.5, 0.5), (4.6, 9, 1.0), M["conc"], RR)                                        # (x 8.3..13: a 3 m way past it along the river)
vis(box((10.6, -1.5, 1.03), (4.3, 7, 0.04), M["asph"], RR))
# the east deck (scenery: the far side) with its broken end towards the gorge, an east pier, a trailer hanging off
place(BP.deck, ((8 + X1) / 2, 0, 0), 180, L=X1 - 8, top=BANK, broken=True, columns=False, south_fence=False, north_fence=False)
for sy in (-3.6, 3.6): box((11.0, sy, 2.4), (1.4, 1.4, 4.8), M["conc"])
place(BP.trailer, (15.5, 1.2, BANK - 0.3), -18)
# ---------------------------------------------------------------- the steel stair (wave 3): cap (y 4) north up to z 6, a walkway west onto the bank
SX = -11.4
place(BP.steel_stair, (SX, 6.0, CAP), 90, rise=BANK - CAP, run=11.0, width=1.8, top_side=2.6)
# the bank edge: a low wall (gap where the walkway comes in), a rail on it
for (a, b) in ((6.2, 16.8), (20.0, Y1 - 0.2)):
    box((-17.0, (a + b) / 2, BANK + 0.65), (0.3, b - a, 1.3), CONC2)
    for k in range(int((b - a) / 2.6) + 1): vis(box((-17.0, a + k * (b - a) / max(1, int((b - a) / 2.6)), BANK + 1.4), (0.12, 0.12, 0.2), M["steel"]))
    vis(box((-17.0, (a + b) / 2, BANK + 1.5), (0.08, b - a, 0.1), M["rail"]))
# ---------------------------------------------------------------- the deck's heli pad at the broken end, the map's west edge
place(BP.heli_pad, (-12.5, 0, BANK), 0)
box((X0 + 0.2, 0, BANK + 1.5), (0.4, 12, 3.0), CONC2)
vis(box((X0 + 0.5, 0, BANK + 1.2), (0.1, 10, 0.4), M["liney"]))
# ---------------------------------------------------------------- rooms: a guard house on the bank, a maintenance room by the pier, an open container
GH = (-31.0, 30.6); SR = (-9.4, -7.35); OC = (-4.5, -20.5)
place(BP.guard_house, (GH[0], GH[1], BANK), 0)
place(BP.service_room, (SR[0], SR[1], 0), 0)
place(BP.open_container, (OC[0], OC[1], 0), 90)
# low windows (east faces): [inside, outside, sill] and the room lights (Blender coords)
VAULTS = [[(GH[0] + 2.0, GH[1], BANK + 0.12), (GH[0] + 4.0, GH[1], BANK), (GH[0] + 2.9, GH[1], BANK + 0.9)],
          [(SR[0] + 1.8, SR[1], 0.12), (SR[0] + 3.8, SR[1], 0.0), (SR[0] + 2.7, SR[1], 0.9)]]
LIGHTS = [(GH[0], GH[1], BANK + 2.5), (SR[0], SR[1], 2.3), (OC[0], OC[1], 2.2)]
if os.environ.get("BRIDGE_VIEW"): raise RuntimeError("BRIDGE_VIEW: scene built, not exported")       # opened Blender: look first
# ---------------------------------------------------------------- props: catalogue pieces the game places (Blender coords here)
# (id, x, y, z, rz, scale, colour, mode, tilt x, tilt z)   mode 0 looks only, 1 solid, 2 chain-link
F, B = 0.0, BANK
PROPS = [
    # zone 0: the river camp
    ("tent", -9.8, 14.0, F, 6, 1, "", 1), ("tent", -5.0, 19.8, F, -17, 1, "", 1), ("tent", -10.0, 21.6, F, 23, 1, "", 1),
    ("bridge_campfire", -4.6, 13.4, F, 0, 1, "", 1), ("bridge_lights", -7.6, 11.4, F, 0, 1, "", 0),
    ("sandbags", -9.6, 9.3, F, 0, 1, "", 1), ("sandbags", -5.2, 9.3, F, 0, 1, "", 1), ("sandbags", -2.2, 11.4, F, 62, 1, "", 1),
    ("sandbags", -9.8, 26.2, F, 0, 1, "", 1), ("sandbags", -5.4, 26.2, F, 0, 1, "", 1),
    ("crate", -2.6, 16.0, F, 8, 1, "", 1), ("crate", -1.4, 16.2, F, -6, 1, "", 1), ("ammo_crates", -2.2, 17.4, F, 80, 1, "", 1),
    ("car", -3.6, 23.2, F, 92, 1, "#55603a", 1), ("boat", 3.6, 18.4, F, 14, 1, "", 1), ("drums", -11.6, 17.6, F, 90, 1, "", 1),
    ("floodlight", -12.2, 25.4, F, 30, 1, "", 1), ("floodlight", -1.6, 25.0, F, -150, 1, "", 1), ("barrel_fire", 0.4, 21.6, F, 0, 1, "", 1),
    # under the bridge, the south side of the floor
    ("rubble", -11.2, -15.5, F, 20, 1, "", 1), ("rubble", 1.5, -19.0, F, 140, 1.2, "", 1), ("rubble", -10.0, -22.0, F, 70, 1, "", 1),
    ("car_burnt", -6.8, -14.2, F, 40, 1, "", 1), ("car_flip", -0.6, -24.6, F, 110, 1, "", 1), ("boulders", -11.0, -26.6, F, 0, 0.8, "", 1),
    ("boulders", 9.6, -24.0, F, 60, 0.8, "", 1), ("boulders", 10.0, 27.0, F, 200, 0.7, "", 1), ("drums", 1.0, -12.4, F, 30, 1, "", 1),
    ("car", 1.8, -2.6, 0.6, 9, 1, "#2a4a72", 1, 0, -12),                 # slid down the fallen span
    ("car_flip", 10.4, 6.2, F, 74, 1, "", 1),                             # upside down in the river
    # zone 2: the checkpoint on the north-west bank
    ("sandbags", -22.0, 9.2, B, 0, 1, "", 1), ("sandbags", -26.2, 11.4, B, 90, 1, "", 1),
    ("sandbags", -31.8, 22.2, B, 0, 1, "", 1), ("sandbags", -36.0, 24.6, B, 90, 1, "", 1),
    ("tent", -40.0, 16.2, B, 0, 1, "#8a7e5c", 1), ("tent", -40.0, 22.2, B, 0, 1, "#8a7e5c", 1),
    ("container", -22.0, 26.2, B, 0, 1, "", 1), ("container", -22.0, 29.0, B, 3, 1, "#8c3a26", 1),
    ("truck", -31.0, 14.8, B, 0, 1, "", 1), ("crate", -27.6, 18.2, B, 12, 1, "", 1), ("ammo_crates", -26.4, 18.6, B, 0, 1, "", 1),
    ("watchtower", -42.0, 10.0, B, 180, 1, "", 1),
    ("lamp_lit", -19.2, 10.6, B, 90, 1, "", 1), ("lamp_lit", -35.8, 27.2, B, -90, 1, "", 1),
] + [("chain_fence", X0 + 2.3 + k * 4.06, Y1 - 0.4, B, 0, 1, "", 2) for k in range(8)] \
  + [("chain_fence", X0 + 0.4, 8.3 + k * 4.06, B, 90, 1, "", 2) for k in range(7)] + [
    # the south-west bank (out of reach) and the east bank: trees
] + [("pine" if k % 3 else "tree_leafy", -45 + (k % 5) * 6.2 + random.uniform(-1.5, 1.5), -31 + (k // 5) * 7.5 + random.uniform(-1.5, 1.5), B,
      random.uniform(0, 360), random.uniform(0.85, 1.15), "", 0) for k in range(15)] \
  + [("pine", 19 + (k % 3) * 4 + random.uniform(-1, 1), -30 + (k // 3) * 9.5 + random.uniform(-1, 1), B, random.uniform(0, 360), 1, "", 0)
     for k in range(21) if abs(-30 + (k // 3) * 9.5) > 9] + [
    # zone 3: the deck - wrecks, a bus, the heli pad at the broken end
    ("school_bus", -25.0, -2.0, B, 14, 1, "#c99a2e", 1),
    ("car", -36.0, 2.5, B, 11, 1, "#8c2a22", 1), ("car", -40.0, -2.6, B, -9, 1, "#b8b4a8", 1), ("car", -31.0, -3.3, B, 166, 1, "#324032", 1),
    ("car_burnt", -18.8, 3.0, B, 69, 1, "", 1), ("city_car_cop", -43.0, 0.2, B, 86, 1, "", 1),
    ("ammo_crates", -17.4, -3.8, B, 0, 1, "", 1), ("crate", -16.0, -4.0, B, 10, 1, "", 1),
    ("sandbags", -20.6, -2.8, B, 90, 1, "", 1), ("wall_jersey", -28.5, 1.6, B, 30, 1, "", 1),
    ("lamp_lit", -44.0, -5.3, B, 90, 1, "", 1), ("streetlamp", -32.0, 5.3, B, -90, 1, "", 1, 14, 0),
    ("streetlamp", -20.0, -5.3, B, 90, 1, "", 1, -26, 0), ("lamp_lit", -10.5, 5.3, B, -90, 1, "", 1),
    # the far (east) deck: scenery
    ("car", 10.0, -0.6, B - 0.9, -25, 1, "#8c2a22", 0, 0, 30), ("car_burnt", 22.0, 2.4, B, 170, 1, "", 0), ("car", 26.5, -2.6, B, 4, 1, "#b8b4a8", 0),
]
def gp(x, y, z): return [round(x, 2), round(z, 2), round(-y, 2)]          # Blender -> game
props = []
for p in PROPS:
    tx, tz = (p[8], p[9]) if len(p) > 8 else (0, 0)
    props.append([p[0], *gp(p[1], p[2], p[3]), round(p[4], 1), round(p[5], 2), p[6], p[7], 0, 0, tx, tz])
# ---------------------------------------------------------------- zones (game metres: spawns [x, y, z], gates [x0, z0, x1, z1, base y])
G = lambda x, y, z: gp(x, y, z)
zones = [
    {"name": "강바닥 캠프", "spawns": [G(-8, 31, 1), G(6, 31, 1), G(-8, -30.5, 1), G(5, -30.5, 1)], "gates": []},
    {"name": "무너진 경사판", "spawns": [G(-10, 2, CAP + 1), G(-8, -3, CAP + 1)],
     "gates": [[4.7, -5.1, 4.7, 5.1, 0.0], [1.4, -5.15, 4.7, -5.15, 0.0], [1.4, 5.15, 4.7, 5.15, 0.0]]},
    {"name": "강둑 검문소", "spawns": [G(-45, 31, B + 1), G(-24, 32, B + 1), G(-46, 19, B + 1), G(-20, 14, B + 1)],
     "gates": [[SX - 1.4, -5.4, SX + 1.4, -5.4, CAP - 0.1]]},
    {"name": "다리 위 헬기장", "spawns": [G(-46.5, -3, B + 1), G(-46.5, 3, B + 1), G(-34, 0, B + 1)],
     "gates": [[-32.0, -5.8, -28.0, -5.8, B]]},
]
data = {"player": G(0.5, 8.0, 0.6), "bounds": [X0, -Y1, X1 - X0, Y1 - Y0], "zones": zones, "props": props,
        "vaults": [[gp(*q) for q in v] for v in VAULTS], "lights": [gp(*q) for q in LIGHTS]}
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
OUTD = "/home/user/Reborn/game/assets/maps"
out = os.environ.get("OUT", OUTD + "/zombie_bridge.gltf")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLTF_SEPARATE", use_selection=True, export_apply=True, export_materials="EXPORT", export_cameras=False, export_lights=False)
json.dump(data, open(out.replace(".gltf", ".json"), "w"), ensure_ascii=False, indent=1)
print("EXPORTED", {k: len(v) for k, v in groups.items()}, "props", len(props))
