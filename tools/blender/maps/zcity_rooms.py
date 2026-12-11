# 폐허 도심: real interiors for two buildings that were solid blocks (run on the scene built by zcity_v2.py, Blender world
# coords: x east, y north, z up; plan px -> x = px / 10 - 38, y = 30 - py / 10).
#   pharmacy (subway plaza): shop floor + stair + upper room;  hospital (checkpoint): ER lobby + two treatment rooms.
# Each step is its own function so it can be run and looked at one at a time in the opened Blender; zcity_v2.py --build
# calls build_all(). VAULTS / LIGHTS go to zcity.json (export_zcity.py) for the jump links and the room lights.
import bpy, math
F0 = 0.2                                                            # room floors sit just above the pavement
T = 0.3                                                             # wall thickness
VAULTS = []                                                         # [inside xyz, outside xyz, sill xyz] (Blender coords)
LIGHTS = []                                                         # [x, y, z]
def M(n): return bpy.data.materials[n]
def newmat(n, rgb, rough=0.8):
    if n in bpy.data.materials: return bpy.data.materials[n]
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[c ** 2.2 for c in rgb], 1); b.inputs["Roughness"].default_value = rough; return m
def box(x0, y0, z0, x1, y1, z1, mat, name="Rm"):
    bpy.ops.mesh.primitive_cube_add(size=1, location=((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)); o = bpy.context.active_object
    o.scale = (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)); bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(mat if not isinstance(mat, str) else M(mat)); o.name = name; return o
def wall(axis, at, a0, a1, z0, z1, mat, gaps=(), t=T, name="Rm_wall"):
    """a wall in the plane `axis` = at (axis "x": runs along y from a0 to a1), cut round the openings (b0, b1, g0, g1)"""
    def piece(b0, b1, g0, g1):
        if b1 - b0 < 0.02 or g1 - g0 < 0.02: return
        if axis == "x": box(at - t / 2, b0, g0, at + t / 2, b1, g1, mat, name)
        else: box(b0, at - t / 2, g0, b1, at + t / 2, g1, mat, name)
    cur = a0
    for (b0, b1, g0, g1) in sorted(gaps):
        piece(cur, b0, z0, z1); piece(b0, b1, z0, g0); piece(b0, b1, g1, z1); cur = b1
    piece(cur, a1, z0, z1)
def ramp(x0, y0, z0, x1, y1, z1, width, mat, along="x", name="Rm_stair"):
    """a step-free stair: a slab from the low end to the high end (top surface exactly z0 -> z1)"""
    run = (x1 - x0) if along == "x" else (y1 - y0); L = math.hypot(run, z1 - z0); a = math.atan2(z1 - z0, abs(run)); th = 0.3
    cx, cy, cz = (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2 - th / 2 / math.cos(a)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(cx, cy, cz)); o = bpy.context.active_object
    if along == "x": o.scale = (L, width, th); o.rotation_euler = (0, -a if run > 0 else a, 0)
    else: o.scale = (width, L, th); o.rotation_euler = (a if run > 0 else -a, 0, 0)
    bpy.ops.object.transform_apply(scale=True, rotation=True); o.data.materials.append(M(mat) if isinstance(mat, str) else mat); o.name = name; return o
def kill(names):
    for n in names:
        o = bpy.data.objects.get(n)
        if o: bpy.data.objects.remove(o)
def kill_at(pred):
    for o in list(bpy.data.objects):
        if o.type == "MESH" and pred(o.matrix_world.translation, o.dimensions, o.data.materials[0].name.split(".")[0] if o.data.materials else ""): bpy.data.objects.remove(o)
def clear():
    for o in list(bpy.data.objects):
        if o.name.startswith("Rm"): bpy.data.objects.remove(o)
    VAULTS.clear(); LIGHTS.clear()
def mats():
    return {"in": newmat("rm_wall", (0.62, 0.66, 0.60)), "floor": newmat("rm_floor", (0.52, 0.47, 0.40)), "ceil": newmat("rm_ceil", (0.55, 0.55, 0.53)),
            "wood": M("wood"), "white": M("white"), "steel": M("steel"), "bed": newmat("rm_bed", (0.70, 0.76, 0.78)), "tile": newmat("rm_tile", (0.66, 0.70, 0.70), 0.4)}

# ---------------------------------------------------------------- pharmacy: x -17..-5, y -20..-13, z 0..6.4 (shop front on -y)
PX0, PX1, PY0, PY1, PF2 = -17.0, -5.0, -20.0, -13.0, 3.2
SW, ST0, ST1 = 2.2, -7.5, -13.9                                       # stair: width, foot x, top x
def pharmacy_shell():
    m = mats()
    kill(["Cube.4840", "Cube.4841", "Cube.4879"])                                   # the solid block, the through-slab ledge, the black shop-front panel
    kill_at(lambda c, d, mn: mn == "shutter" and abs(c.x + 11) < 0.5 and abs(c.y + 20.1) < 0.3)
    kill_at(lambda c, d, mn: mn in ("glass", "frame") and abs(c.y + 20.05) < 0.2 and -17 < c.x < -5 and 4 < c.z < 6)      # upstairs front windows: real openings
    kill_at(lambda c, d, mn: mn == "glass" and abs(c.x + 4.95) < 0.25 and -20 < c.y < -13 and 4 < c.z < 6 and False)
    W2 = [(x - 0.65, x + 0.65, 4.05, 5.75) for x in (-15.5, -12.5, -9.5, -6.5)]
    wall("y", PY0 + T / 2, PX0, PX1, 0, 3.2, "brick", [(-16.4, -13.8, 1.0, 2.5), (-13.0, -9.0, 0.0, 2.6), (-8.2, -5.6, 1.0, 2.5)])   # front: door + two shop windows
    wall("y", PY0 + T / 2, PX0, PX1, 3.2, 6.4, "brick", W2)                         # upstairs front windows
    kill_at(lambda c, d, mn: mn == "ivy" and abs(c.y + 20.1) < 0.3 and -13.5 < c.x < -8.5)      # ivy hanging over the door
    wall("y", PY1 - T / 2, PX0, PX1, 0, 6.4, "brick")                                # back
    wall("x", PX0 + T / 2, PY0 + T, PY1 - T, 0, 6.4, "brick")                        # west
    wall("x", PX1 - T / 2, PY0 + T, PY1 - T, 0, 6.4, "brick", [(-18.6, -16.6, 0.9, 2.5)])    # east: low window to climb through
    box(PX0 - 0.1, PY0 - 0.1, 3.1, PX1 + 0.1, PY0, 3.3, "conc", "Rm_ledge"); box(PX0 - 0.1, PY1, 3.1, PX1 + 0.1, PY1 + 0.1, 3.3, "conc", "Rm_ledge")
    box(PX0 - 0.1, PY0, 3.1, PX0, PY1, 3.3, "conc", "Rm_ledge"); box(PX1, PY0, 3.1, PX1 + 0.1, PY1, 3.3, "conc", "Rm_ledge")
    box(PX0 + T, PY0 + T, -0.02, PX1 - T, PY1 - T, F0, m["floor"], "Rm_floor")
    box(PX0 + T, PY0 + T, 6.3, PX1 - T, PY1 - T, 6.42, m["ceil"], "Rm_ceil")
    box(-11.2, PY0 - 0.12, 2.6, -10.8, PY0 + 0.02, 3.0, "shutter", "Rm_shutterbox")   # rolled-up shutter over the door
    VAULTS.append([(-5.9, -17.6, F0), (-3.9, -17.6, 0.17), (-5.15, -17.6, 0.9)])
def pharmacy_floor2():
    m = mats(); sy = PY1 - T - SW                                                    # stair SW wide along the back wall (zombies jam on narrow stairs)
    box(PX0 + T, PY0 + T, PF2 - 0.22, PX1 - T, sy, PF2, m["floor"], "Rm_floor2")     # upper floor, open over the stair
    box(PX0 + T, sy, PF2 - 0.22, ST1, PY1 - T, PF2, m["floor"], "Rm_floor2")         # landing at the top (2.8 m)
    ramp(ST0, (sy + PY1 - T) / 2, F0, ST1, (sy + PY1 - T) / 2, PF2, SW, "conc2")     # bottom landing ST0 .. east wall = 2.2 m, open to the shop
    box(ST1, sy - 0.15, PF2, PX1 - T, sy, PF2 + 1.0, m["in"], "Rm_rail")             # low wall round the stair opening upstairs
def pharmacy_inside():
    m = mats()
    box(-13.5, -17.6, F0, -8.5, -16.9, 1.1, m["wood"], "Rm_counter"); box(-13.5, -17.7, 1.1, -8.5, -16.8, 1.16, m["white"], "Rm_counter")
    for x in (-16.2, -14.9): box(x, -19.2, F0, x + 0.5, -17.2, 1.9, m["steel"], "Rm_shelf")
    box(-16.6, -16.4, F0, -16.1, -14.0, 2.0, m["steel"], "Rm_shelf")                 # west wall, under the top landing
    for k in range(4): box(-16.55, -16.3 + k * 0.58, 0.5 + (k % 3) * 0.5, -16.15, -15.85 + k * 0.58, 0.75 + (k % 3) * 0.5, m["white"], "Rm_boxes")
    box(-16.4, -19.3, PF2, -14.4, -18.3, PF2 + 0.45, m["bed"], "Rm_bed"); box(-10.5, -19.4, PF2, -9.3, -18.6, PF2 + 0.8, m["wood"], "Rm_crate")
    box(-8.0, -17.4, PF2, -6.0, -16.7, PF2 + 0.75, m["wood"], "Rm_desk"); box(-5.85, -19.3, PF2, -5.35, -17.6, PF2 + 1.8, m["steel"], "Rm_shelf")
    LIGHTS.extend([(-11, -17.5, 2.8), (-11, -17.5, 6.0)])

# ---------------------------------------------------------------- hospital ER: x 22..34, y 6..26, ground floor z 0..3.1 (doors on -x)
HX0, HX1, HY0, HY1, HC = 22.0, 34.0, 6.0, 26.0, 3.1
def hospital_shell():
    m = mats()
    o = bpy.data.objects["Cube.5670"]                                                # the tower: keep it from the first ledge up
    o.scale = (1, 1, 16.0 / 19.2); o.location.z = 3.2 + 8.0; bpy.context.view_layer.update()
    kill(["Cube.6015"])                                                              # the closed ER glass doors
    kill_at(lambda c, d, mn: mn in ("glass", "frame") and abs(c.x - 21.95) < 0.2 and c.z < 3 and (abs(c.y - 10.3) < 0.3 or abs(c.y - 21.7) < 0.3))
    kill_at(lambda c, d, mn: mn in ("glass", "frame", "conc") and abs(c.x - 21.92) < 0.2 and c.z < 3 and 12.2 < c.y < 19.8 and max(d) < 2.0)   # windows where the ER doors are
    W1 = ("glass", "frame", "conc", "lit")                                             # facade windows standing in the side door / the low window
    kill_at(lambda c, d, mn: mn in W1 and abs(c.y - 5.95) < 0.25 and c.z < 3 and 22.5 < c.x < 27.5 and max(d) < 2.0)
    kill_at(lambda c, d, mn: mn in W1 and abs(c.y - 26.05) < 0.25 and c.z < 3 and 25.5 < c.x < 27.5 and max(d) < 2.0)
    wall("x", HX0 + T / 2, HY0, HY1, 0, 3.2, "white", [(9.65, 10.95, 0.85, 2.55), (13.0, 19.0, 0.0, 2.9), (21.05, 22.35, 0.85, 2.55)])   # front: ER doors + two open windows
    wall("x", HX1 - T / 2, HY0, HY1, 0, 3.2, "white")
    wall("y", HY0 + T / 2, HX0 + T, HX1 - T, 0, 3.2, "white", [(24.0, 25.6, 0.0, 2.4)])                   # south: side door
    wall("y", HY1 - T / 2, HX0 + T, HX1 - T, 0, 3.2, "white", [(26.0, 28.0, 0.9, 2.5)])                   # north: low window to climb through
    box(HX0 + T, HY0 + T, -0.02, HX1 - T, HY1 - T, F0, m["tile"], "Rm_floor")
    box(HX0 + T, HY0 + T, HC, HX1 - T, HY1 - T, 3.2, m["ceil"], "Rm_ceil")
    VAULTS.append([(27.0, 25.0, F0), (27.0, 27.3, 0.17), (27.0, 25.85, 0.9)])
def hospital_rooms():
    m = mats()
    wall("x", 29.0, HY0 + T, HY1 - T, F0, HC, m["in"], [(9.0, 10.6, F0, 2.4), (21.0, 22.6, F0, 2.4)], 0.2)      # lobby | treatment rooms
    wall("y", 16.0, 29.1, HX1 - T, F0, HC, m["in"], [(31.0, 32.4, F0, 2.4)], 0.2)                              # between the two rooms (door)
def hospital_inside():
    m = mats()
    box(26.2, 13.5, F0, 27.0, 18.5, 1.1, m["wood"], "Rm_counter"); box(26.1, 13.4, 1.1, 27.1, 18.6, 1.16, m["white"], "Rm_counter")       # reception
    for y in (7.2, 8.6, 22.6, 24.0): box(22.6, y, F0, 23.1, y + 1.0, 0.5, m["bed"], "Rm_bench")
    for (x, y) in ((31.0, 7.5), (31.0, 12.5), (31.0, 18.0), (31.0, 23.0)):
        box(x, y, F0, x + 2.1, y + 0.95, 0.6, m["bed"], "Rm_bed"); box(x + 1.7, y, 0.6, x + 2.1, y + 0.95, 0.72, m["white"], "Rm_bed")
    box(29.4, 14.4, F0, 30.0, 15.6, 1.8, m["steel"], "Rm_cabinet"); box(29.4, 16.4, F0, 30.0, 17.6, 1.8, m["steel"], "Rm_cabinet")
    box(24.2, 20.5, F0, 26.2, 21.3, 0.85, m["bed"], "Rm_gurney")
    LIGHTS.extend([(25.5, 10, 2.8), (25.5, 16, 2.8), (25.5, 22, 2.8), (31.5, 11, 2.8), (31.5, 21, 2.8)])

def build_all():
    pharmacy_shell(); pharmacy_floor2(); pharmacy_inside(); hospital_shell(); hospital_rooms(); hospital_inside()
    import json; json.dump({"vaults": VAULTS, "lights": LIGHTS}, open("/tmp/zcity/rooms.json", "w"))
