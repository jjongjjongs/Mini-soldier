# Posed concept renders of a rigged zombie / boss (the glb rig_tripo.py made from build_zombie_v3.py), like the
# owner's boss sheet: dark studio, front / 3/4 / back, plus hand close-ups (thumb check).
# blender -b --python pose_boss.py -- <name> <in.glb> <outdir>
import bpy, sys, os, math
from mathutils import Vector, Matrix, Quaternion
A = sys.argv[sys.argv.index("--") + 1:]
NAME, GLB, OUT = A[0], A[1], A[2]
SAMPLES = int(os.environ.get("SAMPLES", 48))
bpy.ops.wm.read_factory_settings(use_empty=True); SC = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=GLB)
arm = next(o for o in SC.objects if o.type == "ARMATURE"); body = next(o for o in SC.objects if o.type == "MESH")
bpy.context.view_layer.update()
MW = arm.matrix_world

def lin(c): return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
def mat(name, rgb, rough=0.6, metal=0.0, emit=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    col = (lin(rgb[0]), lin(rgb[1]), lin(rgb[2]), 1)
    b.inputs["Base Color"].default_value = col; b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if emit: b.inputs["Emission Color"].default_value = col; b.inputs["Emission Strength"].default_value = emit
    return m

# vertex-colour AO into every imported material (the game multiplies it too)
for m in body.data.materials:
    if not m or not m.use_nodes: continue
    nt = m.node_tree; b = nt.nodes.get("Principled BSDF")
    if b is None or b.inputs["Base Color"].links: continue
    ca = nt.nodes.new("ShaderNodeVertexColor"); ca.layer_name = body.data.color_attributes[0].name if body.data.color_attributes else "Col"
    mx = nt.nodes.new("ShaderNodeMixRGB"); mx.blend_type = "MULTIPLY"; mx.inputs[0].default_value = 1.0
    mx.inputs[1].default_value = b.inputs["Base Color"].default_value
    nt.links.new(ca.outputs["Color"], mx.inputs[2]); nt.links.new(mx.outputs[0], b.inputs["Base Color"])

# ------------------------------------------------------------------ posing in world space
def wb(n):
    pb = arm.pose.bones[n]; return MW @ pb.head, MW @ pb.tail, pb
def rot(n, axis, deg):
    pb = arm.pose.bones[n]; w = MW @ pb.matrix; h = w.translation.copy()
    R = Quaternion(Vector(axis).normalized(), math.radians(deg)).to_matrix().to_4x4()
    pb.matrix = MW.inverted() @ (Matrix.Translation(h) @ R @ Matrix.Translation(-h) @ w)
    bpy.context.view_layer.update()
def aim(n, d):
    h, t, _ = wb(n); cur = (t - h).normalized(); d = Vector(d).normalized(); ax = cur.cross(d)
    if ax.length > 1e-6: rot(n, ax, math.degrees(cur.angle(d)))
def sides(): return ((1, "L"), (-1, "R"))
def legs(spread=0.10, bend=0.0):
    for s, S in sides():
        aim("UpperLeg." + S, (spread * s, 0, -1))
        if bend: rot("UpperLeg." + S, (1, 0, 0), -bend); rot("LowerLeg." + S, (1, 0, 0), bend * 1.7); rot("Foot." + S, (1, 0, 0), -bend * 0.7)
def arms_down(spread=0.3, fwd=0.1, elbow=0.3):
    for s, S in sides():
        aim("UpperArm." + S, (spread * s, -fwd, -1)); aim("LowerArm." + S, (spread * 0.35 * s, -elbow, -1))
def spine(fwd):
    for n, k in (("Abdomen", 0.3), ("Torso", 0.35), ("Chest", 0.35)): rot(n, (1, 0, 0), fwd * k)

PROPS = []
def link(o): SC.collection.objects.link(o); return o
def hold(o, bone):
    bpy.context.view_layer.update(); mw = o.matrix_world.copy(); o.parent = arm; o.parent_type = "BONE"; o.parent_bone = bone
    bpy.context.view_layer.update(); o.matrix_world = mw; return o
def prim(kind, loc, scale=(1, 1, 1), rot_q=None, m=None, bev=0.0, **kw):
    getattr(bpy.ops.mesh, "primitive_%s_add" % kind)(location=loc, **kw); o = bpy.context.active_object
    if rot_q is not None: o.rotation_mode = "QUATERNION"; o.rotation_quaternion = rot_q
    o.scale = scale
    if m: o.data.materials.append(m)
    if bev:
        b = o.modifiers.new("b", "BEVEL"); b.width = bev; b.segments = 3
    for p in o.data.polygons: p.use_smooth = True
    return o
def tube(pts, r, m):
    cu = bpy.data.curves.new("t", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = r; cu.bevel_resolution = 4; cu.use_fill_caps = True
    sp = cu.splines.new("NURBS"); sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts): sp.points[i].co = (*p, 1)
    sp.use_endpoint_u = True; sp.order_u = min(4, len(pts)); cu.resolution_u = 24
    o = link(bpy.data.objects.new("hose", cu)); o.data.materials.append(m); return o
def palm(S):
    h, t, _ = wb("Hand." + S); return h + (t - h) * 0.9

def pose_brute():
    legs(0.16, 6); spine(22); rot("Neck", (1, 0, 0), -14); rot("Head", (1, 0, 0), -8)
    for s, S in sides():
        aim("UpperArm." + S, (0.42 * s, -0.10, -1)); aim("LowerArm." + S, (0.18 * s, -0.40, -1)); aim("Hand." + S, (0.10 * s, -0.25, -1))

def pose_fire():
    legs(0.13, 6); spine(10); rot("Neck", (1, 0, 0), -8)
    aim("UpperArm.R", (-0.28, -0.35, -1)); aim("LowerArm.R", (0.55, -1.0, -0.10)); aim("Hand.R", (0.45, -1, -0.05))
    aim("UpperArm.L", (0.30, -0.55, -1)); aim("LowerArm.L", (-0.05, -1.0, 0.05)); aim("Hand.L", (-0.1, -1, 0.0))
    red = mat("NozRed", (0.80, 0.12, 0.10), 0.4); blk = mat("NozBlk", (0.12, 0.12, 0.12), 0.5); br = mat("Brass", (0.85, 0.65, 0.30), 0.3, 0.8)
    a = palm("R"); b = palm("L"); ax = (b - a); ax.y -= 0.15; ax = ax.normalized()
    q = Vector((0, 0, 1)).rotation_difference(ax)
    p0 = a - ax * 0.10; p1 = b + ax * 0.22; L = (p1 - p0).length
    PROPS.append(hold(prim("cylinder", (p0 + p1) / 2, (0.045, 0.045, L / 2), q, blk, 0.01, vertices=32), "Hand.R"))
    PROPS.append(hold(prim("cone", p1 + ax * 0.06, (0.06, 0.06, 0.06), q, br, 0.0, vertices=32, radius1=1, radius2=0.65, depth=2), "Hand.R"))
    PROPS.append(hold(prim("torus", p1, (1, 1, 1), q, red, 0.0, major_radius=0.06, minor_radius=0.015), "Hand.R"))
    PROPS.append(hold(prim("cube", a + ax * 0.12 + Vector((0, 0, -0.07)), (0.02, 0.03, 0.06), q, red, 0.01), "Hand.R"))
    h0, h1, _ = wb("Chest")
    PROPS.append(tube([p0, p0 - ax * 0.12 + Vector((0, 0, -0.2)), Vector((p0.x - 0.05, p0.y + 0.05, 0.15)), Vector((-0.45, 0.10, 0.12)),
                       Vector((-0.45, 0.45, 0.45)), Vector((-0.15, 0.48, 0.75)), Vector((-0.10, 0.42, 0.95))], 0.03, blk))

def pose_armor():
    legs(0.13, 6); spine(8); rot("Neck", (1, 0, 0), -6)
    aim("UpperArm.R", (-0.22, -0.50, -1)); aim("LowerArm.R", (0.30, -1.0, 0.12)); aim("Hand.R", (0.3, -1, 0.1))
    aim("UpperArm.L", (0.30, 0.0, -1)); aim("LowerArm.L", (0.14, -0.25, -1)); aim("Hand.L", (0.08, -0.2, -1))
    sh = mat("Shield", (0.62, 0.66, 0.72), 0.45, 0.4); rim = mat("Rim", (0.15, 0.15, 0.16), 0.5)
    win = mat("Win", (0.18, 0.22, 0.26), 0.1, 0.3); wht = mat("Wht", (0.92, 0.92, 0.92), 0.5)
    p = palm("R"); H, W = 1.05, 0.72
    c = Vector((p.x + 0.08, p.y - 0.12, p.z + 0.12))
    q = Quaternion((0, 0, 1), -0.10)
    parts = [prim("cube", c, (W / 2, 0.02, H / 2), q, sh, 0.02),
             prim("cube", c + q @ Vector((0, -0.022, H * 0.30)), (W * 0.30, 0.006, 0.035), q, win, 0.005),
             prim("cube", c + q @ Vector((0, 0.0, 0)), (W / 2 + 0.015, 0.012, H / 2 + 0.015), q, rim, 0.02)]
    for k in range(2):
        parts.append(prim("cube", c + q @ Vector((W * 0.18 + k * 0.09, -0.024, -H * 0.30)), (0.022, 0.004, 0.11), q @ Quaternion((0, 1, 0), 0.75), wht, 0.002))
    for o in parts: PROPS.append(hold(o, "Hand.R"))

def pose_scream():
    legs(0.10, 14); spine(30); rot("Neck", (1, 0, 0), 14); rot("Head", (1, 0, 0), -30)
    for s, S in sides():
        aim("UpperArm." + S, (0.30 * s, -0.30, -1)); aim("LowerArm." + S, (0.10 * s, -0.45, -1)); aim("Hand." + S, (0.05 * s, -0.3, -1))

{"brute": pose_brute, "fire": pose_fire, "armor": pose_armor, "scream": pose_scream}.get(NAME, lambda: arms_down())()

if os.environ.get("DBG"): exec(open(os.environ["DBG"]).read()); raise SystemExit
# ------------------------------------------------------------------ studio like the sheet
SC.render.engine = "CYCLES"; SC.cycles.device = "CPU"; SC.cycles.samples = SAMPLES; SC.cycles.use_denoising = False
SC.render.resolution_x = 600; SC.render.resolution_y = 800; SC.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("w"); SC.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.012, 0.018, 0.032, 1)
bpy.ops.mesh.primitive_circle_add(vertices=64, radius=1.4, fill_type="NGON"); fl = bpy.context.active_object
fl.data.materials.append(mat("Floor", (0.10, 0.12, 0.16), 0.5))
dg = bpy.context.evaluated_depsgraph_get(); pts = []
for o in SC.objects:
    if o.type in ("MESH", "CURVE") and o != fl:
        e = o.evaluated_get(dg); pts += [e.matrix_world @ Vector(c) for c in e.bound_box]
lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))); hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
ctr = (lo + hi) / 2; H = hi.z
print("BBOX", NAME, tuple(round(x, 2) for x in lo), tuple(round(x, 2) for x in hi))
def light(n, loc, en, size, col):
    L = bpy.data.lights.new(n, "AREA"); L.energy = en; L.size = size; L.color = col
    o = link(bpy.data.objects.new(n, L)); o.location = loc; o.rotation_euler = (ctr - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
k = H
light("key", (-2.0 * k, -2.6 * k, 2.4 * k), 230 * k * k, 2.2 * k, (1.0, 0.95, 0.88))
light("fill", (2.6 * k, -1.8 * k, 1.2 * k), 80 * k * k, 2.5 * k, (0.80, 0.85, 1.0))
light("rim", (1.4 * k, 2.6 * k, 2.2 * k), 300 * k * k, 1.5 * k, (0.55, 0.72, 1.0))
light("rim2", (-1.6 * k, 2.2 * k, 1.6 * k), 180 * k * k, 1.5 * k, (0.6, 0.75, 1.0))
cam = bpy.data.cameras.new("c"); cam.lens = 70; co = link(bpy.data.objects.new("c", cam)); SC.camera = co
fov = 2 * math.atan(18 / cam.lens); dist = (H * 1.15) / 2 / math.tan(fov / 2) + 0.4
tgt = Vector((ctr.x, ctr.y, H * 0.5))
for tag, ang in (("front", 0), ("q", -38), ("back", 180)):
    a = math.radians(ang); d = Vector((math.sin(a), -math.cos(a), 0.10)).normalized() * dist
    co.location = tgt + d; co.rotation_euler = (tgt - co.location).to_track_quat("-Z", "Y").to_euler()
    SC.render.filepath = "%s/%s_p_%s.png" % (OUT, NAME, tag); bpy.ops.render.render(write_still=True)
# hand close-ups: front and outside of each hand (thumb check)
SC.render.resolution_x = 400; SC.render.resolution_y = 400; cam.lens = 85
for S, s in (("L", 1), ("R", -1)):
    p = palm(S)
    for tag, d in (("f", Vector((0, -1, 0.15))), ("o", Vector((s, -0.2, 0.15)))):
        co.location = p + d.normalized() * 0.9; co.rotation_euler = (p - co.location).to_track_quat("-Z", "Y").to_euler()
        SC.render.filepath = "%s/%s_hand%s_%s.png" % (OUT, NAME, S, tag); bpy.ops.render.render(write_still=True)
print("POSED", NAME)
