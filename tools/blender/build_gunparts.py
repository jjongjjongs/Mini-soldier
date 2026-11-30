# 제작 · 조립: gun parts in the concept-gun style (same helpers / bevels / materials as build_guns_v3.py).
#   blender -b --python tools/blender/build_gunparts.py
# Each part is modelled in its own frame with its mount point at the origin (x = toward the muzzle, z = up) and
# exported to game/assets/guns/parts/<id>.glb. parts.json gets every part's bounding box and its sockets
# (where the next part mounts, where the hands go) so the game can assemble a gun and measure its anchors
# without loading the meshes. Materials: G_Black / G_Dark / G_Tan (furniture colour) / G_Accent (point colour) / G_Lens.
import bpy, json, math, os, sys
from mathutils import Vector
SRC = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "build_guns_v3.py")).read()
sys.argv = [sys.argv[0], "--", "ar9"]
exec(SRC[:SRC.index("A = {}")])                     # helpers: mat, box, cyl, slots, rail, grip, trigger_guard, red_dot, stock_ar
ACC = mat("G_Accent", (0.92, 0.92, 0.92), 0.45)
OUTD = "/home/user/Reborn/game/assets/guns/parts"
os.makedirs(OUTD, exist_ok=True)
META = {}

def V(x, z): return [round(x, 4), round(z, 4)]

def export(pid, sockets):
    global OBJS
    for x in bpy.context.selected_objects: x.select_set(False)
    for o in OBJS: o.select_set(True)
    bpy.context.view_layer.objects.active = OBJS[0]
    bpy.ops.object.join()
    g = bpy.context.active_object; g.name = pid
    vs = [v.co for v in g.data.vertices]
    bb = [min(v.x for v in vs), max(v.x for v in vs), min(v.z for v in vs), max(v.z for v in vs), min(v.y for v in vs), max(v.y for v in vs)]
    META[pid] = {"bb": [round(b, 4) for b in bb], "tris": len(g.data.polygons)}
    META[pid].update({k: V(v[0], v[1]) for k, v in sockets.items()})
    bpy.ops.export_scene.gltf(filepath="%s/%s.glb" % (OUTD, pid), export_format="GLB", use_selection=True, export_materials="EXPORT")
    bpy.ops.object.delete()
    OBJS = []
    print("PART %s tris %d bb %s" % (pid, len(vs), META[pid]["bb"]))

# ---------------------------------------------------------------- receivers (grip + trigger built in)
# sockets: front (handguard), rear (stock), top (sight, rail top), mag, grip (strong-hand anchor)
OBJS = []
box((0.0, 0, 0.012), (0.20, 0.05, 0.045), BLK)
box((-0.01, 0, -0.024), (0.15, 0.044, 0.04), DGR)
box((0.02, -0.026, 0.014), (0.05, 0.004, 0.016), DGR, bev=0.002)
box((-0.03, 0.026, -0.022), (0.03, 0.004, 0.012), ACC, bev=0.002)
box((-0.085, 0, 0.034), (0.03, 0.02, 0.012), BLK, bev=0.004)
rail(-0.09, 0.09, 0.038, BLK)
g = grip(-0.06, -0.035, TAN); trigger_guard(-0.035, -0.038)
export("rc_ar", {"front": (0.10, 0.008), "rear": (-0.10, 0.008), "top": (0.0, 0.047), "mag": (0.035, -0.044), "grip": (g.x, g.z)})

box((0.0, 0, 0.0), (0.16, 0.05, 0.06), BLK)
box((0.02, -0.026, 0.0), (0.09, 0.004, 0.035), TAN, bev=0.002); box((0.02, 0.026, 0.0), (0.09, 0.004, 0.035), TAN, bev=0.002)
slots(-0.01, 0.06, 0.0, -0.029, 4, BLK)
box((0.03, 0.027, -0.018), (0.02, 0.004, 0.008), ACC, bev=0.002)
rail(-0.06, 0.07, 0.036, BLK)
g = grip(-0.05, -0.03, BLK, h=0.085); trigger_guard(-0.025, -0.034)
export("rc_smg", {"front": (0.08, 0.0), "rear": (-0.08, 0.0), "top": (0.0, 0.045), "mag": (0.0, -0.03), "grip": (g.x, g.z)})

box((0.0, 0, 0.0), (0.28, 0.055, 0.075), BLK)
box((0.02, 0, 0.045), (0.22, 0.05, 0.02), DGR)
box((0.10, -0.029, 0.0), (0.06, 0.004, 0.02), ACC, bev=0.002)
for xx in (-0.06, 0.0, 0.06): box((xx, 0.029, 0.01), (0.012, 0.004, 0.04), DGR, bev=0.002)
rail(-0.10, 0.10, 0.058, BLK)
g = grip(-0.10, -0.035, BLK, h=0.11); trigger_guard(-0.075, -0.04)
export("rc_heavy", {"front": (0.14, 0.0), "rear": (-0.14, 0.0), "top": (0.0, 0.067), "mag": (0.0, -0.037), "grip": (g.x, g.z)})

# ---------------------------------------------------------------- handguards (mount at their rear end)
# sockets: end (muzzle), fore (support hand under it), fg (foregrip mount)
box((0.05, 0, 0.0), (0.10, 0.05, 0.05), DGR)
slots(0.015, 0.085, 0.0, -0.026, 3, BLK); slots(0.015, 0.085, 0.0, 0.026, 3, BLK)
box((0.05, 0, 0.026), (0.09, 0.02, 0.006), BLK, bev=0.002)
export("hg_short", {"end": (0.10, 0.0), "fore": (0.06, -0.03), "fg": (0.06, -0.025)})

box((0.105, 0, 0.0), (0.21, 0.054, 0.054), BLK)
slots(0.02, 0.19, -0.008, -0.028, 6, DGR); slots(0.02, 0.19, -0.008, 0.028, 6, DGR)
for zz in (-0.02, 0.014):
    box((0.105, -0.029, zz), (0.19, 0.004, 0.006), DGR, bev=0.002); box((0.105, 0.029, zz), (0.19, 0.004, 0.006), DGR, bev=0.002)
rail(0.005, 0.205, 0.03, BLK)
box((0.19, -0.029, 0.0), (0.03, 0.004, 0.01), ACC, bev=0.002)
export("hg_rail", {"end": (0.21, 0.0), "fore": (0.12, -0.032), "fg": (0.13, -0.027)})

box((0.13, 0, -0.003), (0.26, 0.056, 0.058), TAN)
slots(0.04, 0.22, -0.003, -0.029, 7, DGR); slots(0.04, 0.22, -0.003, 0.029, 7, DGR)
box((0.21, -0.029, 0.013), (0.04, 0.003, 0.012), ACC, bev=0.002); box((0.21, 0.029, 0.013), (0.04, 0.003, 0.012), ACC, bev=0.002)
rail(0.01, 0.12, 0.028, BLK)
export("hg_long", {"end": (0.26, 0.0), "fore": (0.15, -0.034), "fg": (0.16, -0.031)})

# ---------------------------------------------------------------- muzzles (barrel + device, mount at the barrel root)
cyl((0.04, 0, 0.0), 0.011, 0.08, BLK); cyl((0.095, 0, 0.0), 0.016, 0.045, BLK)
for k in range(3): box((0.09 + k * 0.012, 0, 0.014), (0.005, 0.034, 0.006), DGR, bev=0.002)
export("mz_flash", {})
cyl((0.025, 0, 0.0), 0.011, 0.05, BLK); cyl((0.14, 0, 0.0), 0.022, 0.18, BLK, verts=40)
cyl((0.06, 0, 0.0), 0.0235, 0.01, ACC, verts=40)
export("mz_supp", {})
cyl((0.13, 0, 0.0), 0.012, 0.26, BLK); box((0.275, 0, 0.0), (0.04, 0.032, 0.03), DGR)
for k in range(3): box((0.265 + k * 0.011, 0, 0.0), (0.005, 0.036, 0.02), BLK, bev=0.002)
box((0.24, 0, 0.022), (0.01, 0.006, 0.028), BLK, bev=0.002)
export("mz_long", {})

# ---------------------------------------------------------------- stocks (mount at their front end, extend to -x)
b = stock_ar(0.0, 0.0, TAN, 0.19)
box((-0.12, -0.016, -0.02), (0.03, 0.004, 0.012), ACC, bev=0.002)
export("st_collapse", {"butt": (b.x, b.z)})
box((-0.09, 0, -0.012), (0.18, 0.04, 0.05), TAN)
box((-0.18, 0, -0.03), (0.025, 0.044, 0.11), TAN)
box((-0.192, 0, -0.03), (0.008, 0.046, 0.115), BLK, bev=0.003)
box((-0.11, 0, 0.028), (0.08, 0.03, 0.02), TAN)
box((-0.05, -0.021, -0.012), (0.04, 0.003, 0.012), ACC, bev=0.002)
export("st_skeleton", {"butt": (-0.19, -0.025)})
box((-0.06, 0, 0.0), (0.12, 0.014, 0.014), BLK)
box((-0.06, 0, -0.035), (0.12, 0.014, 0.014), BLK, rot=(0, -0.25, 0))
box((-0.125, 0, -0.022), (0.014, 0.03, 0.07), BLK)
box((-0.125, 0, -0.022), (0.016, 0.032, 0.02), ACC, bev=0.004)
export("st_fold", {"butt": (-0.13, -0.02)})

# ---------------------------------------------------------------- sights (mount on the rail top, z = 0)
box((-0.07, 0, 0.011), (0.016, 0.03, 0.022), BLK)
box((0.09, 0, 0.013), (0.012, 0.012, 0.026), BLK, bev=0.004)
export("sg_iron", {})
red_dot(0.0, -0.004, 1.1)
export("sg_dot", {})
box((0.0, 0, 0.006), (0.06, 0.03, 0.012), DGR, bev=0.003)
box((0.0, 0, 0.032), (0.07, 0.042, 0.05), BLK)
box((0.0, 0, 0.034), (0.06, 0.032, 0.034), GLASS, bev=0.006)
box((0.0, 0, 0.061), (0.02, 0.02, 0.008), ACC, bev=0.002)
export("sg_holo", {})
cyl((0.02, 0, 0.035), 0.017, 0.15, BLK, verts=40)
cyl((0.105, 0, 0.035), 0.025, 0.04, BLK, verts=40); cyl((0.126, 0, 0.035), 0.021, 0.004, GLASS, verts=40)
cyl((-0.065, 0, 0.035), 0.021, 0.04, BLK, verts=40)
cyl((0.025, 0, 0.06), 0.01, 0.018, BLK, axis="z"); cyl((0.025, 0.024, 0.035), 0.01, 0.016, BLK, axis="y")
cyl((0.025, 0, 0.07), 0.0105, 0.004, ACC, axis="z")
for x in (-0.025, 0.07): box((x, 0, 0.009), (0.02, 0.03, 0.022), BLK)
export("sg_scope", {})

# ---------------------------------------------------------------- magazines (top at z = 0)
box((0.0, 0, -0.05), (0.036, 0.026, 0.10), BLK, rot=(0, 0.20, 0))
box((-0.01, 0, -0.105), (0.042, 0.03, 0.012), ACC, bev=0.004, rot=(0, 0.20, 0))
export("mg_curve", {})
box((0.0, 0, -0.045), (0.034, 0.03, 0.09), DGR)
box((0.0, 0, -0.094), (0.04, 0.034, 0.012), ACC, bev=0.004)
export("mg_straight", {})
box((0.0, 0, -0.016), (0.034, 0.028, 0.034), BLK)
cyl((0.0, 0, -0.07), 0.05, 0.05, DGR, axis="y", verts=40)
cyl((0.0, 0.027, -0.07), 0.026, 0.006, ACC, axis="y", verts=32); cyl((0.0, -0.027, -0.07), 0.026, 0.006, ACC, axis="y", verts=32)
export("mg_drum", {})

# ---------------------------------------------------------------- foregrips (mount under the handguard, z = 0)
box((0.0, 0, -0.035), (0.026, 0.026, 0.07), BLK)
box((0.0, -0.0135, -0.025), (0.008, 0.002, 0.03), ACC, bev=0.001)
export("fg_vert", {"fore": (0.0, -0.04)})
box((0.0, 0, -0.012), (0.06, 0.03, 0.024), BLK, rot=(0, -0.35, 0))
export("fg_angle", {"fore": (0.0, -0.022)})

json.dump(META, open(OUTD + "/parts.json", "w"), indent=1)
print("WROTE", len(META), "parts")
