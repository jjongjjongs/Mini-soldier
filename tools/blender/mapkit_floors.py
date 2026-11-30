# 제작 · 맵: raised floors (단상) you can tile / stack, and stairs that fit each height exactly.
# Heights are multiples of the 0.2 m step: 0.4 / 1.0 / 1.6 / 3.2 m (1.6 + 1.6 stacked = 3.2 = a container / 2F deck).
#   mockup: blender -b --python tools/blender/mapkit_floors.py -- render     -> /tmp/floors/<id>.png
import bpy, math, os, random, re, sys
from mathutils import Vector as V

HEIGHTS = [0.4, 1.0, 1.6, 3.2]
CAM = {}
def define(g):
    box, mat = g["box"], g["mat"]
    CONC, CONC2, STEEL = g["CONC"], g["CONC2"], g["STEEL"]
    PAVE = mat("pave", (0.6, 0.58, 0.54), grime=0.35, scale=2); EDGE = mat("edge", (0.72, 0.7, 0.66), grime=0.3)
    NOSE = mat("nosing", (0.2, 0.2, 0.21), 0.6, 0.3, grime=0.2)
    def slope(start, rz, run, rise, width):
        g.setdefault("SLOPES", []).append([round(start.x, 3), round(start.y, 3), 0.0, round(rz, 4), round(run, 3), round(rise, 3), round(width, 3)])
    def slab(h, S=4.0):
        """a 4 x 4 m block h high: concrete sides, paving on top with a light edge band (tiles side by side without a seam)"""
        box(V((0, 0, h / 2)), (S, S, h), CONC2, b=0)
        box(V((0, 0, h + 0.01)), (S - 0.3, S - 0.3, 0.02), PAVE, b=0)
        for sd in (-1, 1):
            box(V((0, sd * (S / 2 - 0.08), h + 0.01)), (S, 0.16, 0.02), EDGE, b=0)
            box(V((sd * (S / 2 - 0.08), 0, h + 0.01)), (0.16, S, 0.02), EDGE, b=0)
    def stairs(h, width=2.0, walls=True):
        """steps up toward +x ending at x = 0 at height h (put it against a 단상's side), 0.2 m rise / 0.3 m tread"""
        n = int(round(h / 0.2)); L = n * 0.3; x0 = -L
        for k in range(n):
            hk = (k + 1) * 0.2
            box(V((x0 + k * 0.3 + 0.15, 0, hk / 2)), (0.3, width, hk), CONC, b=0)
            box(V((x0 + k * 0.3 + 0.03, 0, hk + 0.005)), (0.06, width, 0.02), NOSE, b=0)
        if walls and h > 0.5:
            for sd in (-1, 1):                                                                # low cheek walls with a rail
                y = sd * (width / 2 + 0.1)
                me = bpy.data.meshes.new("cheek"); t = 0.1
                pts = [(x0, 0), (0, 0), (0, h + 0.5), (x0, 0.5)]
                vs = [(x, y - t, z) for x, z in pts] + [(x, y + t, z) for x, z in pts]
                fs = [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
                me.from_pydata(vs, [], fs); o = bpy.data.objects.new("cheek", me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(CONC2)
                ang = math.atan2(h, L); box(V((x0 / 2, y, h / 2 + 1.0)), (math.hypot(L, h), 0.05, 0.05), mat("rail", (0.55, 0.56, 0.58), 0.35, 0.8, grime=0.3), ry=-ang, b=0)
        slope(V((x0 - 0.3, 0, 0)), 0.0, L, h, width)
    O = {}
    for h in HEIGHTS:
        tag = ("%.1f" % h).replace(".", "")
        O["deck_" + tag] = ("단상 %.1fm (4×4)" % h, "바닥·도로", "conc2", (lambda hh: (lambda: slab(hh)))(h))
        O["steps_" + tag] = ("계단 %.1fm" % h, "바닥·도로", "conc", (lambda hh: (lambda: stairs(hh)))(h))
    O["steps_16w"] = ("넓은 계단 1.6m (4m 폭)", "바닥·도로", "conc", lambda: stairs(1.6, 4.0))
    def demo():
        """an example terrace: two 1.6 m decks side by side, a 1.6 m deck stacked on one (3.2 m), stairs up each level"""
        import mathutils
        def place(fn, loc, rz=0.0):
            before = set(bpy.data.objects); fn()
            for o in set(bpy.data.objects) - before:
                o.matrix_world = mathutils.Matrix.Translation(loc) @ mathutils.Matrix.Rotation(rz, 4, "Z") @ o.matrix_world
        place(lambda: slab(1.6), V((0, 0, 0))); place(lambda: slab(1.6), V((4, 0, 0))); place(lambda: slab(1.6), V((0, 4, 0)))
        place(lambda: stairs(1.6), V((-2, 0, 0)))                                             # ground -> 1.6 on the left
        place(lambda: slab(1.6), V((4, 0, 1.6)))                                              # stacked: 3.2
        place(lambda: stairs(1.6, 2.0), V((2, -1.0, 1.6)))                                     # 1.6 -> 3.2 on top
        place(lambda: slab(0.4), V((-2, -5, 0))); place(lambda: stairs(0.4, 2.0, False), V((-4, -5, 0)))
        place(lambda: slab(1.0), V((4, -5, 0))); place(lambda: stairs(1.0), V((2, -5, 0)))
    O["floors_demo"] = ("조합 예", "", "", demo)
    CAM["floors_demo"] = (-0.75, -1.0)
    return O

if __name__ == "__main__" and "render" in sys.argv:
    HERE = os.path.dirname(os.path.abspath(__file__))
    SRC = open(os.path.join(HERE, "maps", "zcity_v2.py")).read()
    G = {"__name__": "floors"}
    exec(SRC[:SRC.index("# ---------------------------------------------------------------- ground")], G)
    O = define(G)
    os.makedirs("/tmp/floors", exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x = 700; sc.render.resolution_y = 500
    sc.view_settings.view_transform = "Filmic"; sc.view_settings.look = "Medium High Contrast"
    sc.eevee.use_gtao = True; sc.eevee.taa_render_samples = 24; sc.eevee.use_soft_shadows = True
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.72, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    FIG = G["mat"]("fig", (0.95, 0.5, 0.15), grime=0)
    for oid, (name, cat, main, fn) in O.items():
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        fn()
        vs = [o.matrix_world @ v.co for o in bpy.data.objects if o.type == "MESH" for v in o.data.vertices]
        mn = V((min(v.x for v in vs), min(v.y for v in vs), 0)); mx = V((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        G["box"](V((0, 0, -0.05)), (mx.x - mn.x + 14, mx.y - mn.y + 14, 0.1), G["ASPH"], b=0)
        G["cyl"](V((mn.x - 1.0, mn.y - 1.0, 0.9)), 0.25, 1.8, FIG, v=12); G["sph"](V((mn.x - 1.0, mn.y - 1.0, 1.95)), 0.2, FIG)
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.5; sc.collection.objects.link(sun)
        sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
        ctr = (mn + mx) / 2; ctr.z = mx.z * 0.4; r = max((mx - mn).length, 6.0)
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
        cam.data.lens = 35
        cx, cy = CAM.get(oid, (-0.85, -1.05))
        cam.location = ctr + V((r * cx, r * cy, r * 0.6))
        cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = "/tmp/floors/%s.png" % oid
        bpy.ops.render.render(write_still=True)
        print("RENDER", oid)
