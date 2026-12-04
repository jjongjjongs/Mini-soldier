# 시안 (mockup only): blockouts of the proposed new weapons, in the build_zguns.py style.
#   blender -b --python build_wpn_mock.py -- [ids...]      -> /tmp/wm/<id>.png (3/4 beauty) + /tmp/wm/<id>.glb
# ids: dmr burst smg mpistol hpistol machete bat harpoon flash smoke turret claymore
# Not exported into the game: these are looks for the owner to choose from.
import bpy, math, sys, os
from mathutils import Vector
IDS = sys.argv[sys.argv.index("--") + 1:]
SRC = open(os.path.join(os.path.dirname(__file__), "build_zguns.py")).read().split("\nA = {}")[0]
sys.argv = sys.argv[:sys.argv.index("--") + 1] + ["mock"]
exec(SRC)
ALL = ["dmr", "burst", "smg", "mpistol", "hpistol", "machete", "bat", "harpoon", "flash", "smoke", "turret", "claymore"]
TAN = mat("M_Tan", (0.72, 0.62, 0.44), 0.6)
SAND = mat("M_Sand", (0.58, 0.52, 0.38), 0.6)
GRN = mat("M_Green", (0.30, 0.38, 0.26), 0.6)
GREY = mat("M_Grey", (0.55, 0.56, 0.58), 0.5, 0.3)
ALU = mat("M_Alu", (0.80, 0.81, 0.83), 0.3, 0.9)
TAPE = mat("M_Tape", (0.20, 0.20, 0.22), 0.9)
CAMO = mat("M_Camo", (0.42, 0.45, 0.30), 0.7)
def scope(x, z, L=0.16, r=0.018, m=BLK):
    cyl((x, 0, z), r, L, m, verts=32)
    cyl((x + L / 2, 0, z), r * 1.35, 0.04, m, verts=32, r2=r)
    cyl((x - L / 2, 0, z), r * 1.2, 0.035, m, verts=32, r2=r)
    cyl((x + L / 2 + 0.021, 0, z), r * 1.2, 0.002, GLASS, verts=32, bev=0)
    cyl((x, 0, z + r + 0.008), 0.009, 0.016, m, axis="z", verts=16)
    for s in (-0.04, 0.04): box((x + s, 0, z - r - 0.008), (0.012, 0.02, 0.016), DGR, bev=0.003)
def rail(x0, x1, z, m=BLK):
    box(((x0 + x1) / 2, 0, z), (x1 - x0, 0.022, 0.008), m, bev=0.002)
    n = int((x1 - x0) / 0.012)
    for k in range(n): box((x0 + (k + 0.5) * (x1 - x0) / n, 0, z + 0.006), (0.006, 0.022, 0.004), m, bev=0.001)
def mag(x, z, h, w=0.03, curve=0.0, m=BLK):
    box((x, 0, z - h / 2), (w, 0.022, h), m, rot=(0, curve, 0))
def build(i):
    if i == "dmr":        # 지정사수 소총: long free-float barrel, 6x scope, 20-rd box mag, adjustable cheek stock, bipod-less
        cyl((0.33, 0, 0.012), 0.009, 0.30, GUN, verts=24)
        box((0.48, 0, 0.012), (0.04, 0.02, 0.022), BLK)                                 # brake
        for k in range(3): box((0.475 + k * 0.012, 0, 0.012), (0.004, 0.024, 0.012), DGR, bev=0.001)
        box((0.22, 0, 0.012), (0.24, 0.036, 0.04), TAN)                                 # handguard
        for k in range(6): box((0.13 + k * 0.036, 0.0185, 0.012), (0.018, 0.002, 0.01), BLK, bev=0.001)
        box((0.0, 0, 0.012), (0.2, 0.04, 0.05), TAN)                                   # receiver
        rail(-0.08, 0.34, 0.041)
        scope(0.02, 0.07, 0.2, 0.019)
        mag(0.02, -0.012, 0.075, 0.034, 0.12)
        g = grip(-0.06, -0.012, BLK); trigger_guard(-0.035, -0.016)
        box((-0.2, 0, 0.0), (0.18, 0.03, 0.05), TAN)                                   # stock
        box((-0.2, 0, 0.034), (0.11, 0.026, 0.016), BLK)                               # cheek riser
        box((-0.295, 0, -0.005), (0.016, 0.036, 0.075), RUB)
        return {"grip": g, "fore": Vector((0.2, 0, -0.01)), "butt": Vector((-0.303, 0, -0.005))}
    if i == "burst":      # 점사 소총: bullpup-ish compact rifle, 3-dot burst selector, short barrel, red-dot
        cyl((0.29, 0, 0.02), 0.009, 0.12, GUN, verts=24)
        cyl((0.355, 0, 0.02), 0.014, 0.03, BLK, verts=24)
        box((0.1, 0, 0.012), (0.36, 0.044, 0.07), GRN)                                 # one-piece shell
        box((0.18, 0, 0.04), (0.16, 0.04, 0.02), DGR)
        box((0.12, 0, 0.06), (0.2, 0.03, 0.014), BLK, bev=0.004)                       # carry rail
        cyl((0.1, 0, 0.086), 0.016, 0.04, BLK, verts=24)                               # red dot
        cyl((0.121, 0, 0.086), 0.012, 0.002, mat("M_Red", (1, 0.1, 0.1), 0.2, 0, 4.0), verts=20, bev=0)
        mag(-0.04, -0.02, 0.07, 0.03, 0.1)
        g = grip(0.08, -0.022, BLK); trigger_guard(0.105, -0.026)
        for k in range(3): cyl((0.03 + k * 0.012, 0.0235, 0.03), 0.0035, 0.003, YEL, axis="y", verts=12, bev=0)   # burst dots
        box((-0.11, 0, -0.005), (0.04, 0.042, 0.08), RUB, bev=0.006)
        return {"grip": g, "fore": Vector((0.24, 0, -0.025)), "butt": Vector((-0.13, 0, -0.005))}
    if i == "smg":        # 소형 기관단총: stubby boxy-but-bevelled body, long stick mag, folded wire stock, short barrel
        cyl((0.17, 0, 0.018), 0.009, 0.06, GUN, verts=24)
        cyl((0.205, 0, 0.018), 0.013, 0.025, BLK, verts=24)
        box((0.05, 0, 0.012), (0.22, 0.04, 0.06), DGR)
        box((0.06, 0, 0.046), (0.14, 0.02, 0.01), BLK, bev=0.003)
        box((0.1, 0, 0.056), (0.012, 0.012, 0.014), BLK, bev=0.002); box((-0.03, 0, 0.056), (0.014, 0.018, 0.012), BLK, bev=0.002)
        mag(0.05, -0.018, 0.13, 0.026, 0.0)
        g = grip(-0.03, -0.018, RUB); trigger_guard(-0.005, -0.022)
        box((0.13, 0, -0.03), (0.024, 0.024, 0.05), RUB)                               # stub foregrip
        tube([(-0.06, 0.016, 0.03), (-0.17, 0.016, 0.02), (-0.17, 0.016, -0.03)], 0.004, STEEL)
        tube([(-0.06, -0.016, 0.03), (-0.17, -0.016, 0.02), (-0.17, -0.016, -0.03)], 0.004, STEEL)
        box((-0.175, 0, -0.005), (0.012, 0.04, 0.06), RUB, bev=0.004)
        return {"grip": g, "fore": Vector((0.13, 0, -0.055)), "butt": Vector((-0.18, 0, -0.005))}
    if i == "mpistol":    # 기관 권총: pistol frame with extended mag, front strap grip, compensator, fire selector
        box((0.03, 0, 0.03), (0.17, 0.028, 0.032), GREY)                                # slide
        for k in range(5): box((-0.035 + k * 0.007, 0.0145, 0.03), (0.003, 0.002, 0.022), BLK, bev=0.0005)
        box((0.13, 0, 0.03), (0.04, 0.03, 0.03), BLK)                                  # compensator
        for k in range(2): box((0.125 + k * 0.014, 0, 0.047), (0.006, 0.016, 0.006), DGR, bev=0.001)
        box((0.04, 0, 0.004), (0.15, 0.026, 0.02), BLK)
        g = grip(-0.02, 0.0, BLK, rake=0.25, h=0.095, w=0.026); trigger_guard(0.01, -0.004)
        box((-0.035, 0, -0.13), (0.026, 0.024, 0.07), BLK, rot=(0, 0.25, 0))          # extended mag
        box((0.08, 0, -0.03), (0.022, 0.022, 0.055), RUB)                              # front strap grip
        box((-0.06, 0.016, 0.022), (0.012, 0.004, 0.008), RED, bev=0.001)
        return {"grip": g, "fore": Vector((0.08, 0, -0.05)), "butt": Vector((-0.07, 0, 0.0))}
    if i == "hpistol":    # 대구경 권총: massive slab-sided hand cannon, ported barrel, big hammer
        box((0.05, 0, 0.032), (0.22, 0.036, 0.042), ALU)                                # slide
        for k in range(3): box((0.11 + k * 0.022, 0, 0.055), (0.012, 0.018, 0.006), BLK, bev=0.001)   # ports
        for k in range(7): box((-0.04 + k * 0.008, 0.0185, 0.032), (0.003, 0.002, 0.03), DGR, bev=0.0005)
        cyl((0.165, 0, 0.032), 0.012, 0.004, BLK, verts=24, bev=0)
        box((0.06, 0, 0.0), (0.18, 0.032, 0.024), GUN)
        box((-0.065, 0, 0.05), (0.014, 0.014, 0.02), DGR, rot=(0, -0.4, 0))           # hammer
        g = grip(-0.025, -0.01, WOOD2, rake=0.22, h=0.11, w=0.034); trigger_guard(0.01, -0.012, 1.1)
        box((0.13, 0, 0.06), (0.008, 0.008, 0.01), BLK, bev=0.002)
        return {"grip": g, "fore": Vector((-0.03, 0, -0.07)), "butt": Vector((-0.07, 0, 0.0))}
    if i == "machete":    # 마체테: wide curved blade, wrapped grip, lanyard hole
        slab([(0.0, 0.012), (0.36, 0.028), (0.43, 0.04), (0.46, 0.02), (0.44, -0.012), (0.3, -0.03), (0.0, -0.02)], 0.004, STEEL, bev=0.0015)
        slab([(0.02, 0.024), (0.36, 0.034), (0.36, 0.028), (0.02, 0.016)], 0.0055, GUN, bev=0.001)
        box((-0.01, 0, 0.0), (0.016, 0.03, 0.06), BLK, bev=0.004)                       # guard
        cyl((-0.08, 0, 0.0), 0.016, 0.13, TAPE, verts=20)
        for k in range(6): ring((-0.13 + k * 0.02, 0, 0.0), 0.0165, 0.002, OLIVE, segs=20)
        cyl((-0.148, 0, 0.0), 0.019, 0.012, BLK, verts=20)
        return {"grip": Vector((-0.08, 0, 0)), "fore": Vector((-0.05, 0, 0)), "butt": Vector((-0.15, 0, 0))}
    if i == "bat":        # 야구방망이 (+ nails as the zombie-flavoured skin option)
        cyl((0.12, 0, 0.0), 0.032, 0.34, WOOD, verts=32, r2=0.018)
        cyl((0.32, 0, 0.0), 0.034, 0.06, WOOD, verts=32)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.034, segments=24, ring_count=12, location=(0.35, 0, 0)); o = bpy.context.active_object
        o.scale = (0.35, 1, 1); bpy.ops.object.transform_apply(scale=True); fin(o, WOOD)
        cyl((-0.12, 0, 0.0), 0.016, 0.16, TAPE, verts=20)
        cyl((-0.205, 0, 0.0), 0.024, 0.014, WOOD2, verts=24)
        for k in range(8):
            th = k * 2.4; x = 0.22 + (k % 4) * 0.035
            cyl((0, 0, 0), 0.003, 0.05, STEEL, axis="z", verts=8, bev=0)
            o = OBJS[-1]; o.rotation_euler = (th, 0, 0); o.location = (x, -math.sin(th) * 0.036, math.cos(th) * 0.036)
        return {"grip": Vector((-0.12, 0, 0)), "fore": Vector((-0.08, 0, 0)), "butt": Vector((-0.21, 0, 0))}
    if i == "harpoon":    # 작살총: spear-gun body, rubber bands, barbed harpoon with a cable reel
        box((0.12, 0, 0.0), (0.42, 0.024, 0.032), OLIVE)
        cyl((0.21, 0, 0.032), 0.006, 0.6, STEEL, verts=16)                             # spear shaft
        cyl((0.53, 0, 0.032), 0.012, 0.05, STEEL, verts=16, r2=0.0)
        for s in (1, -1): box((0.49, 0.008 * s, 0.032), (0.03, 0.002, 0.024), STEEL, bev=0.001, rot=(0, 0.5 * s, 0))   # barbs
        for s in (1, -1): tube([(0.31, 0.014 * s, 0.01), (0.2, 0.02 * s, 0.03), (0.06, 0.012 * s, 0.04)], 0.006, mat("M_Band", (0.15, 0.25, 0.45), 0.7))
        cyl((0.32, 0, 0.01), 0.022, 0.03, BLK, axis="y", verts=24)                      # band anchor
        cyl((-0.02, 0, -0.035), 0.03, 0.03, YEL, axis="y", verts=32)                    # reel
        cyl((-0.02, 0, -0.035), 0.033, 0.012, BLK, axis="y", verts=32)
        g = grip(-0.06, -0.016, RUB); trigger_guard(-0.035, -0.02)
        box((-0.15, 0, -0.005), (0.1, 0.03, 0.04), OLIVE); box((-0.2, 0, -0.01), (0.014, 0.036, 0.06), RUB, bev=0.004)
        return {"grip": g, "fore": Vector((0.2, 0, -0.02)), "butt": Vector((-0.207, 0, -0.01))}
    if i == "flash":      # 섬광탄: white-band canister with holes, pin ring
        cyl((0, 0, 0), 0.03, 0.11, GREY, axis="z", verts=32, bev=0.006)
        for z in (-0.03, 0.03): cyl((0, 0, z), 0.0305, 0.012, WHITE, axis="z", verts=32, bev=0)
        for a in range(8):
            for z in (-0.012, 0.012):
                th = a / 8 * math.tau; cyl((math.cos(th) * 0.03, math.sin(th) * 0.03, z), 0.0045, 0.004, BLK, axis="z", verts=12, bev=0, rot=(0, math.pi / 2, th))
        cyl((0, 0, 0.064), 0.018, 0.02, DGR, axis="z", verts=24)
        box((0.02, 0, 0.035), (0.008, 0.016, 0.07), DGR, bev=0.002, rot=(0, -0.12, 0))
        ring((-0.018, 0, 0.074), 0.011, 0.002, STEEL, axis="y", segs=20)
        return {}
    if i == "smoke":      # 연막탄: green canister, stencil band, vent top
        cyl((0, 0, 0), 0.032, 0.13, GRN, axis="z", verts=32, bev=0.006)
        cyl((0, 0, 0.02), 0.0325, 0.025, WHITE, axis="z", verts=32, bev=0)
        for k in range(4): box((-0.012 + k * 0.008, 0.033, 0.02), (0.004, 0.002, 0.014), GRN, bev=0.0005)
        cyl((0, 0, 0.072), 0.026, 0.014, BLK, axis="z", verts=24)
        for a in range(6):
            th = a / 6 * math.tau; cyl((math.cos(th) * 0.014, math.sin(th) * 0.014, 0.08), 0.004, 0.004, DGR, axis="z", verts=10, bev=0)
        box((0.025, 0, 0.04), (0.008, 0.016, 0.07), DGR, bev=0.002, rot=(0, -0.12, 0))
        ring((-0.02, 0, 0.083), 0.011, 0.002, STEEL, axis="y", segs=20)
        return {}
    if i == "turret":     # 자동 터렛: folding tripod, ammo box, twin-barrel head, sensor eye
        for a in range(3):
            th = a / 3 * math.tau + 0.5
            tube([(0, 0, 0.14), (math.cos(th) * 0.12, math.sin(th) * 0.12, 0.05), (math.cos(th) * 0.2, math.sin(th) * 0.2, 0.0)], 0.009, BLK)
            box((math.cos(th) * 0.2, math.sin(th) * 0.2, 0.004), (0.03, 0.03, 0.008), RUB, bev=0.003)
        cyl((0, 0, 0.16), 0.03, 0.06, DGR, axis="z", verts=24)
        box((0, 0, 0.23), (0.17, 0.12, 0.09), OLIVE)                                    # head
        stripes(-0.07, 0.07, 0.2, 0.061, 0.02, 7)
        for s in (1, -1):
            cyl((0.17, 0.028 * s, 0.24), 0.011, 0.18, GUN, verts=20)
            cyl((0.262, 0.028 * s, 0.24), 0.015, 0.02, BLK, verts=20)
        cyl((0.088, 0, 0.27), 0.02, 0.01, BLK, verts=24); cyl((0.094, 0, 0.27), 0.012, 0.004, REDLED, verts=20, bev=0)   # sensor
        box((-0.06, -0.09, 0.2), (0.08, 0.06, 0.07), GRN)                               # ammo box
        tube([(-0.03, -0.065, 0.22), (0.0, -0.06, 0.25), (0.03, -0.05, 0.25)], 0.006, BRASS)
        box((-0.085, 0, 0.29), (0.004, 0.004, 0.06), BLK, bev=0.001)                   # antenna
        return {}
    if i == "claymore":   # 클레이모어: curved olive box on scissor legs, "FRONT" face, detonator lead
        me_pts = []
        for k in range(9):
            t = k / 8; x = -0.11 + 0.22 * t; y = 0.018 * (1 - (2 * t - 1) ** 2)
            box((x, y, 0.06), (0.03, 0.03, 0.08), CAMO, bev=0.004)
        box((0, 0.034, 0.08), (0.12, 0.002, 0.016), mat("M_Stencil", (0.85, 0.82, 0.62), 0.7), bev=0.0005)   # "FRONT" stencil band
        for s in (1, -1):
            tube([(0.08 * s, 0.0, 0.03), (0.09 * s, 0.02, 0.0)], 0.0035, BLK)
            tube([(0.08 * s, 0.0, 0.03), (0.09 * s, -0.02, 0.0)], 0.0035, BLK)
        cyl((0.05, 0, 0.104), 0.006, 0.012, BLK, axis="z", verts=12)
        tube([(0.05, 0, 0.11), (0.08, -0.02, 0.13), (0.14, -0.06, 0.04), (0.2, -0.08, 0.0)], 0.0025, BLK)
        cyl((0.2, -0.08, 0.005), 0.008, 0.01, REDLED, axis="z", verts=12, bev=0)
        return {}
def clear():
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH": bpy.data.objects.remove(o, do_unlink=True)
    OBJS.clear()
sc = bpy.context.scene
sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x = 700; sc.render.resolution_y = 420
sc.eevee.use_gtao = True; sc.eevee.gtao_distance = 0.05; sc.eevee.use_soft_shadows = True; sc.eevee.use_bloom = True
sc.eevee.taa_render_samples = 48
sc.render.film_transparent = True; sc.view_settings.view_transform = "Filmic"; sc.view_settings.look = "Medium High Contrast"
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.58, 0.62, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
for rot, e, col in (((55, 10, 35), 4.0, (1.0, 0.96, 0.9)), ((65, 0, 215), 2.5, (0.75, 0.85, 1.0)), ((-20, 0, 120), 1.2, (1, 1, 1))):
    l = bpy.data.objects.new("l", bpy.data.lights.new("l", "SUN")); sc.collection.objects.link(l)
    l.rotation_euler = [math.radians(a) for a in rot]; l.data.energy = e; l.data.color = col; l.data.angle = math.radians(8)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 70
os.makedirs("/tmp/wm", exist_ok=True)
for i in (IDS or ALL):
    clear(); A = build(i)
    for x in bpy.context.selected_objects: x.select_set(False)
    for o in OBJS: o.select_set(True)
    bpy.context.view_layer.objects.active = OBJS[0]; bpy.ops.object.join()
    g = bpy.context.active_object; g.name = i
    vs = [v.co for v in g.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs))); hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    L = hi.x - lo.x; zc = (lo.z + hi.z) / 2
    for k, p in A.items(): print("ANCHOR %s %s [%.2f, %.2f]" % (i, k, (p.x - lo.x) / L, (p.z - zc) / L))
    print("LEN %s %.3f tris %d" % (i, L, sum(len(p.vertices) - 2 for p in g.data.polygons)))
    bpy.ops.export_scene.gltf(filepath="/tmp/wm/%s.glb" % i, export_format="GLB", use_selection=True, export_materials="EXPORT")
    tgt = (lo + hi) / 2; ext = max(hi - lo)
    small = i in ("flash", "smoke", "claymore", "turret")
    d = Vector((0.33, -1.0, 0.3 if not small else 0.55)).normalized()
    cam.location = tgt + d * ext * (3.4 if small else 4.2 if i in ("mpistol", "hpistol") else 2.15 if ext > 0.7 else 2.5)
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = "/tmp/wm/%s.png" % i
    bpy.ops.render.render(write_still=True); print("RENDERED", i)
