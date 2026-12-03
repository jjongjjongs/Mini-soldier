# 구조 헬기 (rescue helicopter), original design: a medium utility helicopter - lofted rounded fuselage with a
# wrap-around canopy, olive body with an orange rescue band, top engine fairing with twin exhausts, tapered tail
# boom with a swept fin and a left-side tail rotor, skids with curved cross tubes, a right-side sliding door and
# a rescue hoist arm over it (the rope ladder hangs from the "Winch" point; the ladder itself is built in game).
# Parts the game animates are separate nodes: Rotor (main rotor, origin on the mast), TailRotor, Door, Winch.
#   blender -b --python build_heli.py   -> game/assets/heli/heli.glb (+ /tmp/heli_b/heli.blend, previews)
import bpy, bmesh, math, os
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
OUT = "/home/user/Reborn/game/assets/heli"; TMP = "/tmp/heli_b"
os.makedirs(OUT, exist_ok=True); os.makedirs(TMP, exist_ok=True)

def lin(c): return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
def mat(name, rgb, rough=0.6, metal=0.0, emit=0.0, alpha=1.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (lin(rgb[0]), lin(rgb[1]), lin(rgb[2]), 1)
    b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (lin(rgb[0]), lin(rgb[1]), lin(rgb[2]), 1); b.inputs["Emission Strength"].default_value = emit
    return m
BODY = mat("H_Body", (0.31, 0.35, 0.23), 0.55, 0.15)
BELLY = mat("H_Belly", (0.24, 0.26, 0.20), 0.6, 0.15)
BAND = mat("H_Band", (0.88, 0.47, 0.10), 0.45)
GLASS = mat("H_Glass", (0.16, 0.24, 0.28), 0.06, 0.6)
DARK = mat("H_Dark", (0.10, 0.11, 0.10), 0.7)
METAL = mat("H_Metal", (0.45, 0.47, 0.48), 0.35, 0.85)
BLADE = mat("H_Blade", (0.14, 0.15, 0.14), 0.55, 0.2)
TIP = mat("H_Tip", (0.95, 0.78, 0.15), 0.5)
WHITE = mat("H_White", (0.92, 0.92, 0.88), 0.5)
RED = mat("H_Red", (1.0, 0.12, 0.08), 0.3, 0.0, 3.0)
GREEN = mat("H_Green", (0.1, 1.0, 0.3), 0.3, 0.0, 3.0)
LAMP = mat("H_Lamp", (1.0, 0.97, 0.85), 0.2, 0.0, 4.0)

def fin(o, m=None, smooth=True):
    if m is not None:
        o.data.materials.clear(); o.data.materials.append(m)
    for p in o.data.polygons: p.use_smooth = smooth
    return o
def sel(objs):
    for x in bpy.context.selected_objects: x.select_set(False)
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
def join(objs, name):
    sel(objs); bpy.ops.object.join(); o = bpy.context.active_object; o.name = name; return o
def box(c, s, m, bev=0.03, seg=3, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=rot); o = bpy.context.active_object; o.scale = s
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    if bev:
        md = o.modifiers.new("b", "BEVEL"); md.width = min(bev, min(s) * 0.45); md.segments = seg; md.limit_method = "NONE"
        bpy.ops.object.modifier_apply(modifier="b")
    return fin(o, m)
def cyl(c, r, h, m, rot=(0, 0, 0), v=20, bev=0.01, r2=None):
    bpy.ops.mesh.primitive_cone_add(vertices=v, radius1=r, radius2=r if r2 is None else r2, depth=h, location=c, rotation=rot)
    o = bpy.context.active_object; bpy.ops.object.transform_apply(rotation=True)
    if bev:
        md = o.modifiers.new("b", "BEVEL"); md.width = bev; md.segments = 2; md.limit_method = "ANGLE"; bpy.ops.object.modifier_apply(modifier="b")
    return fin(o, m)
def sph(c, r, m, sc=(1, 1, 1), seg=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=seg // 2, radius=r, location=c); o = bpy.context.active_object
    o.scale = sc; bpy.ops.object.transform_apply(scale=True); return fin(o, m)
def tube(pts, r, m, order=3):
    cu = bpy.data.curves.new("c", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = r; cu.bevel_resolution = 2; cu.resolution_u = 8
    sp = cu.splines.new("NURBS"); sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts): sp.points[i].co = (p[0], p[1], p[2], 1)
    sp.use_endpoint_u = True; sp.order_u = min(order, len(pts)); cu.use_fill_caps = True
    o = bpy.data.objects.new("c", cu); bpy.context.scene.collection.objects.link(o)
    sel([o]); bpy.ops.object.convert(target="MESH"); return fin(bpy.context.active_object, m)

def crspline(keys, y):
    """Catmull-Rom through (y, value) keys sorted by descending y"""
    ys = [k[0] for k in keys]
    for i in range(len(keys) - 1):
        if ys[i] >= y >= ys[i + 1]:
            p0 = keys[max(0, i - 1)][1]; p1 = keys[i][1]; p2 = keys[i + 1][1]; p3 = keys[min(len(keys) - 1, i + 2)][1]
            t = (ys[i] - y) / (ys[i] - ys[i + 1])
            return [0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t ** 3)
                    for a, b, c, d in zip(p0, p1, p2, p3)]
    return list(keys[0][1] if y > ys[0] else keys[-1][1])

N = 40
def ring(w, h, zc, y, ex=2.6, flat=0.0):
    """superellipse cross-section; `flat` flattens the belly"""
    pts = []
    for i in range(N):
        a = 2 * math.pi * i / N
        ca, sa = math.cos(a), math.sin(a)
        x = w / 2 * math.copysign(abs(ca) ** (2 / ex), ca)
        z = h / 2 * math.copysign(abs(sa) ** (2 / ex), sa)
        if z < 0: z *= (1 - flat)
        pts.append(Vector((x, y, zc + z)))
    return pts

def loft(keys, y0, y1, step, name, ex=2.6, flat=0.0, cap0=True, cap1=True):
    """keys: [(y, (w, h, zc))] nose first. Returns object + per-face (y, z-rel, x) lookups via face centres."""
    me = bpy.data.meshes.new(name); bm = bmesh.new()
    rings = []
    n = max(2, int(round((y0 - y1) / step)) + 1)
    for k in range(n):
        y = y0 + (y1 - y0) * k / (n - 1)
        w, h, zc = crspline(keys, y)
        rings.append([bm.verts.new(p) for p in ring(max(w, 0.01), max(h, 0.01), zc, y, ex, flat)])
    for a, b in zip(rings, rings[1:]):
        for i in range(N):
            bm.faces.new((a[i], a[(i + 1) % N], b[(i + 1) % N], b[i]))
    if cap0: bm.faces.new(list(reversed(rings[0])))
    if cap1: bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    return o

# ------------------------------------------------------------------ fuselage (nose at +Y)
FUS = [(3.45, (0.25, 0.35, 1.55)), (3.15, (1.25, 1.25, 1.60)), (2.6, (1.95, 1.75, 1.75)), (1.8, (2.3, 2.02, 1.86)),
       (0.6, (2.38, 2.08, 1.88)), (-1.0, (2.36, 2.06, 1.9)), (-2.0, (2.1, 1.85, 2.0)), (-2.9, (1.3, 1.25, 2.2)),
       (-3.4, (0.85, 0.85, 2.3))]
fus = loft(FUS, 3.45, -3.4, 0.12, "Fuselage", ex=2.8, flat=0.12)
fus.data.materials.append(BODY)      # 0
for m in (BAND, GLASS, BELLY, DARK): fus.data.materials.append(m)   # 1 band, 2 glass, 3 belly, 4 doorway
def zc_at(y): return crspline(FUS, y)[2]
def hh_at(y): return crspline(FUS, y)[1] / 2
DOOR_Y = (-1.25, 0.75); DOOR_Z = (1.05, 2.55)
door_faces = []
for p in fus.data.polygons:
    c = p.center; zr = (c.z - zc_at(c.y)) / max(0.05, hh_at(c.y))      # -1 belly .. +1 roof
    m = 0
    if zr < -0.55: m = 3
    if -0.42 < zr < -0.18 and c.y < 2.4: m = 1                             # the band
    # canopy: the upper front wrap plus chin windows
    if c.y > 1.75 and zr > 0.08 and not (abs(c.x) < 0.06 and zr > 0.2): m = 2
    if c.y > 2.75 and -0.45 < zr < -0.12 and abs(c.x) > 0.22: m = 2
    if c.y > 3.3: m = 0 if zr < 0.4 else m
    # cabin side windows (left side whole; right side the door window is on the door)
    if -0.8 < c.y < 0.5 and 0.0 < zr < 0.45 and c.x < -1.0: m = 2
    if c.y < -1.4 and c.y > -2.0 and 0.05 < zr < 0.4 and abs(c.x) > 0.95: m = 2
    if c.x > 0.9 and DOOR_Y[0] < c.y < DOOR_Y[1] and DOOR_Z[0] < c.z < DOOR_Z[1]:
        m = 4; door_faces.append(p.index)
    p.material_index = m
    p.use_smooth = True
fus.data.update()

# sliding door: copy of the doorway faces pushed out 3 cm, its own window
sel([fus]); bpy.ops.object.duplicate(); door = bpy.context.active_object; door.name = "Door"
bm = bmesh.new(); bm.from_mesh(door.data); bm.faces.ensure_lookup_table()
keep = set(door_faces)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context="FACES")
for v in bm.verts: v.co += v.normal * 0.035
res = bmesh.ops.extrude_face_region(bm, geom=list(bm.faces))
vs = [e for e in res["geom"] if isinstance(e, bmesh.types.BMVert)]
for v in vs: v.co.x -= 0.03
for f in bm.faces:
    c = f.calc_center_median()
    f.material_index = 2 if (-0.6 < c.y < 0.45 and 1.85 < c.z < 2.35) else (1 if 1.42 < c.z < 1.62 else 0)
bm.to_mesh(door.data); bm.free()
door.data.materials.clear()
for m in (BODY, BAND, GLASS): door.data.materials.append(m)
fin(door)
# door rails and handle (on the door)
dparts = [door]
dparts.append(box((1.23, -0.95, 1.8), (0.04, 0.1, 0.05), METAL, 0.01))
door = join(dparts, "Door")

# ------------------------------------------------------------------ tail boom, fin, stabiliser
BOOM = [(-3.2, (0.82, 0.82, 2.32)), (-5.5, (0.5, 0.55, 2.45)), (-8.2, (0.3, 0.36, 2.55))]
boom = loft(BOOM, -3.2, -8.2, 0.25, "Boom", ex=2.2)
boom.data.materials.append(BODY); boom.data.materials.append(BAND); boom.data.materials.append(WHITE)
for p in boom.data.polygons:
    c = p.center
    if -7.6 < c.y < -7.0: p.material_index = 1          # orange tail band
    p.use_smooth = True
parts = [fus, boom]
# swept fin: a profile polygon extruded and bevelled
def plate(pts2d, thick, plane, m, at=(0, 0, 0), bev=0.04):
    me = bpy.data.meshes.new("plate"); bm = bmesh.new()
    vs = []
    for (u, v) in pts2d:
        if plane == "yz": vs.append(bm.verts.new((at[0] - thick / 2, at[1] + u, at[2] + v)))
        else: vs.append(bm.verts.new((at[0] + u, at[1] + v, at[2] - thick / 2)))
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    d = Vector((thick, 0, 0)) if plane == "yz" else Vector((0, 0, thick))
    bmesh.ops.translate(bm, vec=d, verts=[e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("plate", me); bpy.context.scene.collection.objects.link(o)
    sel([o]); md = o.modifiers.new("b", "BEVEL"); md.width = bev; md.segments = 3; md.limit_method = "ANGLE"
    bpy.ops.object.modifier_apply(modifier="b")
    return fin(o, m)
parts.append(plate([(0.5, 0.0), (-0.05, 1.75), (-0.75, 1.85), (-0.55, 0.0), (-0.2, -0.35), (0.3, -0.25)], 0.12, "yz", BODY, (0, -7.75, 2.55)))
parts.append(plate([(-1.25, 0.3), (1.25, 0.3), (1.05, -0.25), (-1.05, -0.25)], 0.08, "xy", BODY, (0, -6.6, 2.45)))
for sx in (-1, 1): parts.append(plate([(0, 0.35), (0.08, 0.35), (0.08, -0.25), (0, -0.25)], 0.4, "xy", BODY, (sx * 1.25 - 0.04, -6.6, 2.45), 0.02))
parts.append(box((0, -7.95, 4.25), (0.14, 0.4, 0.06), WHITE, 0.02))                     # fin tip light
parts.append(sph((0, -8.15, 4.27), 0.05, LAMP))
# tail skid
parts.append(tube([(0, -7.4, 2.25), (0, -7.9, 1.4), (0, -8.2, 1.35)], 0.035, METAL))

# ------------------------------------------------------------------ engine fairing, intakes, exhausts, mast
ENG = [(1.1, (0.2, 0.2, 2.85)), (0.8, (1.25, 0.62, 2.95)), (-1.4, (1.45, 0.75, 3.0)), (-2.6, (1.0, 0.6, 2.85)), (-3.1, (0.4, 0.3, 2.65))]
eng = loft(ENG, 1.1, -3.1, 0.12, "Engine", ex=2.6, flat=0.6)
eng.data.materials.append(BODY); fin(eng)
parts.append(eng)
for sx in (-1, 1):
    parts.append(sph((sx * 0.62, 0.35, 3.0), 0.2, DARK, (0.5, 1.4, 1.0)))                # intakes
    ex = cyl((sx * 0.45, -2.55, 3.05), 0.17, 0.7, DARK, (math.radians(75), 0, math.radians(sx * -28)), 16, 0.01, 0.2)
    parts.append(ex)
    parts.append(cyl((sx * 0.6, -2.85, 3.0), 0.12, 0.08, METAL, (math.radians(75), 0, math.radians(sx * -28)), 16, 0))
for k in range(5): parts.append(box((0.0, -0.5 - 0.3 * k, 3.4), (0.9, 0.04, 0.03), DARK, 0.008))   # grille slats
parts.append(cyl((0, -0.1, 3.55), 0.14, 0.5, METAL, v=16))                                         # mast
parts.append(cyl((0, -0.1, 3.38), 0.32, 0.12, DARK, v=20))                                         # swashplate

# ------------------------------------------------------------------ skids + steps
for sx in (-1, 1):
    x = sx * 1.32
    parts.append(tube([(x, -2.3, 0.12), (x, 0.0, 0.08), (x, 2.2, 0.08), (x, 2.75, 0.2), (x, 2.9, 0.42)], 0.065, METAL, 3))
    for yy in (-1.3, 1.25):
        parts.append(tube([(sx * 0.75, yy, 1.05), (sx * 1.15, yy, 0.85), (sx * 1.3, yy, 0.45), (x, yy, 0.12)], 0.06, METAL, 3))
# ------------------------------------------------------------------ hoist arm over the door (right side), its pulley
parts.append(box((1.05, -0.25, 2.95), (0.28, 0.32, 0.3), BODY, 0.05))
parts.append(tube([(1.15, -0.25, 3.0), (1.55, -0.25, 3.0), (1.85, -0.25, 2.88)], 0.07, METAL, 3))
parts.append(cyl((1.9, -0.25, 2.78), 0.11, 0.12, DARK, (0, math.radians(90), 0), 16))
parts.append(box((1.9, -0.25, 2.88), (0.08, 0.2, 0.14), METAL, 0.02))
# ------------------------------------------------------------------ lights, antennas, pitot, nose details
parts.append(sph((0, -1.6, 3.42), 0.1, RED))                                                       # beacon on the fairing
parts.append(sph((0, 0.2, 0.93), 0.09, RED))                                                       # belly beacon
parts.append(sph((-1.18, 1.0, 1.5), 0.06, RED)); parts.append(sph((1.18, 1.0, 1.5), 0.06, GREEN))
parts.append(cyl((0, 2.9, 0.95), 0.16, 0.12, METAL, (math.radians(-40), 0, 0), 16))                # landing light
parts.append(cyl((0, 2.94, 0.91), 0.13, 0.02, LAMP, (math.radians(-40), 0, 0), 16, 0))
parts.append(cyl((0.35, 3.25, 1.4), 0.02, 0.6, METAL, (math.radians(-90), 0, 0), 8, 0))            # pitot
parts.append(cyl((0, -2.2, 3.4), 0.015, 0.55, DARK, (math.radians(-20), 0, 0), 6, 0))             # whip antenna
parts.append(box((0, -2.2, 1.12), (0.05, 0.4, 0.12), DARK, 0.01, rot=(0, 0, 0)))                   # blade antenna (belly)
parts.append(box((0, 1.25, 2.95), (0.06, 0.25, 0.05), DARK, 0.01))                                  # wiper base
# "RESCUE" on both sides of the boom
for sx in (-1, 1):
    bpy.ops.object.text_add(location=(sx * 0.37, -4.5, 2.4), rotation=(math.radians(90), 0, math.radians(90 if sx > 0 else -90)))
    t = bpy.context.active_object; t.data.body = "RESCUE"; t.data.size = 0.27; t.data.extrude = 0.06; t.data.align_y = "CENTER"; t.data.align_x = "CENTER"
    sel([t]); bpy.ops.object.convert(target="MESH"); fin(bpy.context.active_object, WHITE, False); parts.append(bpy.context.active_object)
body = join(parts, "Body")

# ------------------------------------------------------------------ main rotor (origin at the hub)
HUB = Vector((0, -0.1, 3.85))
rp = [cyl(HUB, 0.26, 0.2, DARK, v=20), cyl(HUB + Vector((0, 0, 0.16)), 0.12, 0.18, METAL, v=12)]
for k in range(4):
    a = math.pi / 2 * k + math.radians(20)
    # a long tapered, slightly twisted blade along +X, then rotated
    me = bpy.data.meshes.new("blade"); bm = bmesh.new()
    secs = []
    L = 5.6; nS = 8
    for s in range(nS + 1):
        u = s / nS; x = 0.35 + (L - 0.35) * u; chord = 0.36 - 0.06 * u; tw = math.radians(8 * (1 - u)); th = 0.06 - 0.025 * u
        sec = []
        for (cy, cz) in ((-0.5, 0), (-0.15, 0.5), (0.5, 0.15), (0.5, -0.1), (-0.15, -0.4)):
            yy = cy * chord; zz = cz * th
            sec.append(bm.verts.new((x, yy * math.cos(tw) - zz * math.sin(tw), yy * math.sin(tw) + zz * math.cos(tw) - 0.006 * x * u)))
        secs.append(sec)
    for a_, b_ in zip(secs, secs[1:]):
        for i in range(5): bm.faces.new((a_[i], a_[(i + 1) % 5], b_[(i + 1) % 5], b_[i]))
    bm.faces.new(list(reversed(secs[0]))); bm.faces.new(secs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces: f.material_index = 1 if f.calc_center_median().x > L - 0.35 else 0
    bm.to_mesh(me); bm.free()
    b = bpy.data.objects.new("blade", me); bpy.context.scene.collection.objects.link(b)
    b.data.materials.append(BLADE); b.data.materials.append(TIP); fin(b)
    b.rotation_euler = (0, 0, a); b.location = HUB; sel([b]); bpy.ops.object.transform_apply(rotation=True, location=True)
    rp.append(b)
    rp.append(box(HUB + Vector((0.3 * math.cos(a), 0.3 * math.sin(a), 0)), (0.42, 0.14, 0.1), METAL, 0.02, rot=(0, 0, a)))
rotor = join(rp, "Rotor")
# blur disc: a thin translucent ring the game fades in at speed
bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=5.95, depth=0.01, location=HUB + Vector((0, 0, -0.02)))
blur = bpy.context.active_object; blur.name = "RotorBlur"
BLUR = mat("H_Blur", (0.12, 0.13, 0.12), 1.0); blur.data.materials.append(BLUR)
# ------------------------------------------------------------------ tail rotor (left side, origin at the hub)
TH = Vector((-0.3, -7.85, 2.62))
tp = [cyl(TH, 0.1, 0.16, DARK, (0, math.radians(90), 0), 12)]
for k in range(2):
    ang = math.pi / 2 * k
    tp.append(box(TH, (0.03, 0.16, 1.7), BLADE, 0.01, rot=(ang, 0, 0)))
    for s_ in (-1, 1):
        d = Vector((0, -math.sin(ang), math.cos(ang))) * 0.76 * s_
        tp.append(box(TH + d, (0.036, 0.17, 0.18), TIP, 0.005, rot=(ang, 0, 0)))
tail = join(tp, "TailRotor")

# set origins: Rotor at the hub, TailRotor at its hub, Door at its centre
def origin(o, p):
    bpy.context.scene.cursor.location = p; sel([o]); bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
origin(rotor, HUB); origin(blur, HUB); origin(tail, TH); origin(door, Vector((1.2, -0.25, 1.8)))
blur.parent = rotor; blur.location = (0, 0, -0.02)
winch = bpy.data.objects.new("Winch", None); bpy.context.scene.collection.objects.link(winch); winch.location = (1.9, -0.25, 2.66)

# report
for o in (body, rotor, tail, door):
    print("HELI", o.name, "faces", len(o.data.polygons))
bpy.ops.wm.save_as_mainfile(filepath=TMP + "/heli.blend")
sel([body, rotor, tail, door, blur]); winch.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT + "/heli.glb", export_format="GLB", use_selection=True, export_materials="EXPORT", export_extras=True)
print("HELI exported")
