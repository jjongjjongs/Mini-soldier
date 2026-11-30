# Boss zombie CONCEPT renders (not game models): blender -b --python boss_concepts.py -- <brute|fire|armor|scream|all>
# Same toy look as MiniZombie (soft fused shapes, green skin, odd eyes, stitches), each boss 1.5-1.8x a normal zombie.
# Soft bodies = metaballs per material (they fuse into one smooth surface); hard gear = bevelled mesh primitives.
# Out: /tmp/boss/<name>_{front,q,back}.png and /tmp/boss/lineup.png
import bpy, math, sys, os
from mathutils import Vector, Quaternion
OUT = "/tmp/boss"; os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
ARG = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "all"

def lin(c): return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
MATS = {}
def mat(name, rgb, rough=0.7, metal=0.0, emit=0.0):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    col = (lin(rgb[0]), lin(rgb[1]), lin(rgb[2]), 1)
    b.inputs["Base Color"].default_value = col; b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if emit: b.inputs["Emission Color"].default_value = col; b.inputs["Emission Strength"].default_value = emit
    MATS[name] = m; return m

class Fig:
    """one boss: metaball groups per material + mesh parts, all parented to a root (moved for the lineup)"""
    def __init__(s, name):
        s.name = name; s.root = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(s.root); s.mb = {}
    def _mb(s, m):
        if m.name not in s.mb:
            d = bpy.data.metaballs.new(s.name + m.name); d.resolution = 0.025; d.render_resolution = 0.018; d.threshold = 0.6
            o = bpy.data.objects.new(s.name + "_" + m.name, d); bpy.context.scene.collection.objects.link(o); o.parent = s.root
            d.materials.append(m); s.mb[m.name] = d
        return s.mb[m.name]
    # metaball radii: a lone element of radius R renders ~0.63 R with threshold 0.6 -> scale so r is the visible radius
    def ball(s, m, c, r, stiff=2.0):
        e = s._mb(m).elements.new(type="BALL"); e.co = c; e.radius = r / 0.63; e.stiffness = stiff
    def ell(s, m, c, rx, ry, rz, stiff=2.0, rot=(0, 0, 0)):
        e = s._mb(m).elements.new(type="ELLIPSOID"); e.co = c; r = max(rx, ry, rz); e.radius = r / 0.63
        e.size_x, e.size_y, e.size_z = rx / r, ry / r, rz / r; e.stiffness = stiff
        from mathutils import Euler; e.rotation = Euler(rot).to_quaternion()
    def cap(s, m, a, b, r, stiff=2.0):
        a = Vector(a); b = Vector(b); d = b - a
        e = s._mb(m).elements.new(type="CAPSULE"); e.co = (a + b) / 2; e.radius = r / 0.63; e.size_x = d.length / 2
        e.rotation = Vector((1, 0, 0)).rotation_difference(d.normalized()); e.stiffness = stiff
    def box(s, m, c, size, rot=(0, 0, 0), bev=0.04):
        bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=rot); o = bpy.context.active_object
        o.scale = size; bpy.ops.object.transform_apply(scale=True)
        if bev: md = o.modifiers.new("b", "BEVEL"); md.width = bev; md.segments = 3
        o.data.materials.append(m); o.parent = s.root; [setattr(p, "use_smooth", True) for p in o.data.polygons]; return o
    def cyl(s, m, c, r, depth, rot=(0, 0, 0), v=24, bev=0.02):
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=depth, location=c, rotation=rot, vertices=v); o = bpy.context.active_object
        if bev: md = o.modifiers.new("b", "BEVEL"); md.width = bev; md.segments = 2; md.limit_method = "ANGLE"
        o.data.materials.append(m); o.parent = s.root; [setattr(p, "use_smooth", True) for p in o.data.polygons]; return o
    def sph(s, m, c, r, scale=(1, 1, 1)):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=c, segments=24, ring_count=12); o = bpy.context.active_object
        o.scale = scale; o.data.materials.append(m); o.parent = s.root; [setattr(p, "use_smooth", True) for p in o.data.polygons]; return o
    def stitch(s, c, length, rot=0.0, n=4):
        """dark stitch line with cross ticks, laid flat-ish on the surface facing -Y"""
        k = mat("stitch", (0.15, 0.1, 0.08))
        s.box(k, c, (length, 0.015, 0.018), rot=(0, rot, 0), bev=0)
        for i in range(n):
            t = (i - (n - 1) / 2) * length / n
            s.box(k, (c[0] + t * math.cos(rot), c[1], c[2] - t * math.sin(rot)), (0.015, 0.015, 0.09), rot=(0, rot, 0), bev=0)
    def face(s, c, r, big_eye=True, mouth=(0.0, -0.32), mouth_w=0.35, mouth_h=0.16, teeth=4, glow=None):
        """MiniZombie face on a head centred at c, radius r, looking -Y"""
        W = mat("eyewhite", (0.95, 0.95, 0.9), 0.3); B = mat("pupil", (0.05, 0.05, 0.06), 0.2); M = mat("mouth", (0.45, 0.08, 0.1), 0.5)
        T = mat("tooth", (0.95, 0.93, 0.85), 0.4)
        cx, cy, cz = c
        if big_eye:
            s.sph(W, (cx + 0.36 * r, cy - 0.86 * r, cz + 0.08 * r), 0.24 * r, (1, 0.45, 1.15)); s.sph(B, (cx + 0.38 * r, cy - 0.97 * r, cz + 0.06 * r), 0.07 * r)
            s.sph(W, (cx - 0.34 * r, cy - 0.9 * r, cz + 0.05 * r), 0.13 * r, (1, 0.45, 0.8)); s.sph(B, (cx - 0.33 * r, cy - 0.98 * r, cz + 0.05 * r), 0.06 * r)
        if glow: s.sph(mat("glow_" + str(glow), glow, emit=6), (cx + 0.36 * r, cy - 0.95 * r, cz + 0.08 * r), 0.08 * r)
        mx, mz = mouth
        s.sph(M, (cx + mx * r, cy - 0.9 * r, cz + mz * r), mouth_w * r, (1, 0.35, mouth_h / mouth_w))
        for i in range(teeth):
            s.box(T, (cx + (mx + (i - (teeth - 1) / 2) * mouth_w * 0.42) * r, cy - 1.0 * r, cz + (mz + mouth_h * 0.55) * r), (0.08 * r, 0.04 * r, 0.1 * r), bev=0.005)

SKIN = mat("zskin", (0.47, 0.66, 0.42), 0.6)
SKIN_D = mat("zskin_d", (0.36, 0.52, 0.32), 0.6)
SPOT = mat("zspot", (0.33, 0.48, 0.3), 0.6)
BRAIN = mat("brain", (0.92, 0.55, 0.62), 0.5)
BONE = mat("bone", (0.9, 0.86, 0.74), 0.5)
WOUND = mat("wound", (0.6, 0.12, 0.14), 0.4)

def legs(f, hip_z, foot_z, sx, r_thigh, r_shin, pants, shoe, knee_fwd=0.06):
    for sd in (-1, 1):
        x = sd * sx
        f.cap(pants, (x, 0, hip_z), (x, -knee_fwd, (hip_z + foot_z) / 2 + 0.05), r_thigh)
        f.cap(pants, (x, -knee_fwd, (hip_z + foot_z) / 2 + 0.05), (x, 0, foot_z + r_shin * 0.8), r_shin)
        f.ell(shoe, (x * 1.05, -0.08, foot_z + 0.1), r_shin * 1.25, r_shin * 1.9, 0.14)

# ------------------------------------------------------------------ 1. 철근 거한 (rebar brute): hulking site worker, concrete-and-rebar fist
def brute():
    f = Fig("brute")
    VEST = mat("hivis", (1.0, 0.45, 0.08), 0.6); REF = mat("reflect", (0.85, 0.88, 0.85), 0.25, 0.3)
    SHIRT = mat("shirt_g", (0.42, 0.42, 0.4), 0.8); JEANS = mat("jeans", (0.22, 0.3, 0.45), 0.8); BOOT = mat("wboot", (0.35, 0.22, 0.12), 0.7)
    HAT = mat("hardhat", (0.98, 0.78, 0.1), 0.35); CONC = mat("concrete", (0.62, 0.6, 0.56), 0.95); REBAR = mat("rebar", (0.45, 0.25, 0.15), 0.6, 0.6)
    legs(f, 1.15, 0.0, 0.33, 0.27, 0.24, JEANS, BOOT)
    f.ell(JEANS, (0, 0, 1.2), 0.55, 0.42, 0.28)                       # hips
    BELT = mat("belt", (0.18, 0.13, 0.1), 0.6)
    f.box(BELT, (0, -0.02, 1.36), (1.08, 0.86, 0.1), bev=0.04); f.box(mat("buckle", (0.8, 0.7, 0.3), 0.3, 0.8), (0, -0.45, 1.36), (0.16, 0.04, 0.12), bev=0.02)
    f.ell(SHIRT, (0, 0.05, 1.85), 0.68, 0.5, 0.55, rot=(0.25, 0, 0))   # barrel chest, hunched forward
    f.ell(SHIRT, (0, 0.14, 2.3), 0.74, 0.48, 0.32, rot=(0.35, 0, 0))   # shoulder hump
    V = Fig.__new__(Fig); V.name = "brute_vest"; V.root = f.root; V.mb = {}
    V.ell(VEST, (0, 0.02, 1.82), 0.76, 0.6, 0.55, rot=(0.25, 0, 0))    # hi-vis vest over the shirt (own blob: no fusing)
    V.ell(VEST, (0, 0.14, 2.22), 0.78, 0.5, 0.26, rot=(0.35, 0, 0))
    for z in (1.6, 1.92):                                             # reflective bands
        for sd in (-1, 1): f.box(REF, (sd * 0.38, -0.55 + (z - 1.6) * 0.12, z), (0.42, 0.04, 0.09), rot=(0.25, 0, sd * 0.35), bev=0.01)
    f.ell(SKIN, (0, -0.22, 2.55), 0.42, 0.4, 0.4)                      # head sunk between the shoulders
    f.ball(SKIN, (0, 0.05, 2.35), 0.3)
    f.face((0, -0.22, 2.55), 0.42, mouth=(0.05, -0.38), mouth_w=0.42, mouth_h=0.14, teeth=5)
    f.stitch((-0.22, -0.6, 2.5), 0.16, 0.5, 3)
    f.sph(HAT, (0, -0.2, 2.8), 0.44, (1, 1.05, 0.62)); f.cyl(HAT, (0, -0.25, 2.72), 0.53, 0.05, rot=(0.15, 0, 0), v=32)
    f.box(HAT, (0, -0.22, 2.98), (0.12, 0.8, 0.06), bev=0.02)
    f.box(mat("crack", (0.2, 0.15, 0.05)), (0.18, -0.62, 2.88), (0.025, 0.02, 0.14), rot=(0, 0.4, 0), bev=0)
    # right arm: short sleeve, then a huge bare arm hanging low, fist near the knees (own blob, not fused to the torso)
    A = Fig.__new__(Fig); A.name = "brute_arm"; A.root = f.root; A.mb = {}
    SLV = mat("shirt_g2", (0.42, 0.42, 0.4), 0.8)
    A.cap(SLV, (-0.78, 0.12, 2.3), (-0.98, 0.02, 1.95), 0.3)
    A.cap(SKIN, (-0.95, 0.03, 2.05), (-1.08, -0.05, 1.5), 0.25); A.ball(SKIN, (-1.06, -0.03, 1.45), 0.2)
    A.cap(SKIN, (-1.08, -0.05, 1.45), (-1.05, -0.18, 0.95), 0.27)
    A.ell(SKIN, (-1.03, -0.24, 0.75), 0.27, 0.27, 0.24)
    for i in range(4): f.sph(SKIN_D, (-0.92 - i * 0.075, -0.49, 0.78), 0.075, (1, 0.8, 1))
    f.sph(SKIN_D, (-0.8, -0.36, 0.82), 0.08)
    f.ball(SPOT, (-1.15, -0.25, 1.25), 0.07); f.ball(SPOT, (-0.98, -0.3, 1.6), 0.05)
    # left arm: sleeve, short forearm, then a concrete block fused over the fist with rebar sticking out
    A.cap(SLV, (0.78, 0.12, 2.3), (1.0, 0.02, 1.95), 0.3)
    B = Fig.__new__(Fig); B.name = "brute_arm2"; B.root = f.root; B.mb = {}
    B.cap(SKIN, (0.97, 0.03, 2.05), (1.12, -0.05, 1.45), 0.25); B.cap(SKIN, (1.12, -0.05, 1.45), (1.15, -0.12, 1.15), 0.24)
    f.box(CONC, (1.18, -0.15, 0.82), (0.8, 0.75, 0.85), rot=(0.1, 0.15, 0.2), bev=0.1)
    for (dx, dz, rx, ry, L) in [(-0.25, 0.25, 0.6, 0.4, 1.3), (0.2, 0.2, -0.5, -0.6, 1.2), (0.05, -0.35, 1.3, 0.2, 1.1), (0.35, 0.0, 0.2, 1.2, 1.2), (-0.3, -0.2, 0.9, -1.0, 1.0)]:
        f.cyl(REBAR, (1.18 + dx, -0.15, 0.82 + dz), 0.035, L, rot=(rx, ry, 0), v=8, bev=0)
    for (dx, dz) in [(-0.32, 0.4), (0.34, -0.36), (0.12, 0.45), (-0.36, -0.3)]: f.sph(CONC, (1.18 + dx, -0.18, 0.82 + dz), 0.14, (1, 0.9, 0.8))
    # back: shirt + vest torn open over the spine (the weak point, glowing)
    GLOWW = mat("weak", (1.0, 0.35, 0.2), 0.4, emit=2.5)
    f.ell(WOUND, (0, 0.7, 1.92), 0.26, 0.1, 0.5, rot=(0.25, 0, 0))
    for i in range(6): f.sph(BONE, (0, 0.82 - i * 0.04, 1.6 + i * 0.13), 0.085, (1.4, 0.9, 0.7))
    f.sph(GLOWW, (0, 0.76, 1.92), 0.12, (1, 0.35, 1.9))
    for z in (1.6, 1.95): f.box(mat("rag", (0.32, 0.32, 0.3), 0.8), (0.3, 0.72, z), (0.25, 0.05, 0.08), rot=(0.2, 0, 0.5), bev=0.01)
    f.ball(SPOT, (0.45, -0.52, 1.55), 0.08)
    return f, 3.0

# ------------------------------------------------------------------ 2. 소방관 좀비 (firefighter): turnout coat, helmet, O2 tank, hose nozzle
def fire():
    f = Fig("fire")
    COAT = mat("turnout", (0.62, 0.52, 0.32), 0.8); BAND = mat("band", (0.95, 0.85, 0.15), 0.4); REF = mat("reflect", (0.85, 0.88, 0.85), 0.25, 0.3)
    HELM = mat("firehelm", (0.75, 0.12, 0.08), 0.3); TANK = mat("tank", (0.8, 0.1, 0.08), 0.35, 0.3); STEEL = mat("steel", (0.7, 0.72, 0.74), 0.3, 0.9)
    BOOT = mat("fboot", (0.12, 0.12, 0.13), 0.6); HOSE = mat("hose", (0.15, 0.15, 0.16), 0.6); MASK = mat("mask", (0.2, 0.22, 0.24), 0.5)
    legs(f, 1.0, 0.0, 0.26, 0.23, 0.21, COAT, BOOT)
    for sd in (-1, 1): f.box(BAND, (sd * 0.26, -0.2, 0.55), (0.42, 0.04, 0.08), bev=0.01)
    f.ell(COAT, (0, 0, 1.55), 0.58, 0.45, 0.65)                       # coat body
    f.ell(COAT, (0, 0, 1.08), 0.6, 0.47, 0.25)                        # coat hem
    for z in (1.15, 1.6): f.box(BAND, (0, -0.44, z), (1.0, 0.04, 0.1), bev=0.01)
    f.box(REF, (0, -0.45, 1.15), (1.0, 0.045, 0.035), bev=0)
    f.ell(SKIN, (0, -0.08, 2.42), 0.5, 0.47, 0.48)                    # big head
    f.face((0, -0.08, 2.42), 0.5, mouth=(0.08, -0.4), mouth_w=0.3, teeth=3)
    f.ball(BRAIN, (-0.18, -0.05, 2.86), 0.12)
    # helmet: dome + long back brim + front shield badge
    f.sph(HELM, (0, 0.0, 2.65), 0.53, (1, 1.05, 0.72))
    brim = f.cyl(HELM, (0, 0.12, 2.5), 0.68, 0.05, rot=(0.12, 0, 0), v=40); brim.scale = (0.92, 1.12, 1)
    f.box(mat("badge", (0.95, 0.8, 0.3), 0.3, 0.7), (0, -0.52, 2.86), (0.2, 0.04, 0.22), bev=0.03)
    # respirator hanging under the chin
    f.ell(MASK, (0.0, -0.42, 2.0), 0.22, 0.15, 0.16); f.cyl(MASK, (0.0, -0.58, 1.96), 0.08, 0.1, rot=(math.radians(90), 0, 0))
    # O2 tanks on the back with harness + valve (the weak point)
    for sd in (-1, 1): f.cyl(TANK, (sd * 0.17, 0.52, 1.62), 0.17, 0.95, v=24, bev=0.06)
    f.cyl(STEEL, (0.17, 0.52, 2.14), 0.07, 0.12); f.cyl(mat("valve", (1.0, 0.6, 0.1), 0.3, emit=3), (0.17, 0.52, 2.24), 0.09, 0.05)
    for z in (1.35, 1.85): f.box(HOSE, (0, 0.1, z), (1.05, 0.95, 0.05), bev=0.02)
    # arms: right holds the nozzle, hose loops from the tank
    f.cap(COAT, (-0.55, 0.0, 2.0), (-0.72, -0.25, 1.5), 0.19); f.cap(COAT, (-0.72, -0.25, 1.5), (-0.5, -0.6, 1.3), 0.17)
    f.ball(SKIN, (-0.45, -0.72, 1.28), 0.13)
    f.cyl(STEEL, (-0.4, -0.95, 1.3), 0.06, 0.45, rot=(math.radians(90), 0, 0.2), v=16)
    f.cyl(mat("flame", (1.0, 0.45, 0.05), emit=2.5), (-0.35, -1.25, 1.3), 0.09, 0.2, rot=(math.radians(90), 0, 0.2), v=16)
    for t in range(14):                                               # hose: tank -> round the hip -> nozzle
        a = t / 13
        p = Vector((0.17, 0.52, 2.0)).lerp(Vector((-0.6, 0.1, 1.0)), a) if a < 0.6 else Vector((-0.6, 0.1, 1.0)).lerp(Vector((-0.45, -0.9, 1.3)), (a - 0.6) / 0.4)
        f.ball(HOSE, tuple(p), 0.06)
    f.cap(COAT, (0.55, 0.0, 2.0), (0.8, -0.1, 1.45), 0.19); f.cap(SKIN, (0.8, -0.1, 1.45), (0.78, -0.15, 1.1), 0.15)
    f.ball(SKIN, (0.78, -0.15, 1.0), 0.14)
    f.stitch((0.2, -0.55, 2.2), 0.18, -0.2, 3)
    return f, 2.55

# ------------------------------------------------------------------ 3. 검문소 군인 (armored soldier): plates, helmet + goggles, riot shield, grenades
def armor():
    f = Fig("armor")
    OLIVE = mat("olive", (0.36, 0.38, 0.24), 0.8); PLATE = mat("plate", (0.25, 0.27, 0.22), 0.5, 0.2); DARK = mat("darkg", (0.13, 0.13, 0.14), 0.5)
    HELM = mat("helm", (0.32, 0.34, 0.25), 0.6); GOG = mat("goggle", (0.2, 0.55, 0.6), 0.1, 0.3); SHIELD = mat("shield", (0.55, 0.65, 0.7), 0.15, 0.1)
    BOOT = mat("aboot", (0.16, 0.13, 0.1), 0.6); NADE = mat("nade", (0.3, 0.36, 0.2), 0.5)
    legs(f, 1.05, 0.0, 0.3, 0.26, 0.23, OLIVE, BOOT)
    for sd in (-1, 1): f.box(PLATE, (sd * 0.3, -0.25, 0.62), (0.3, 0.12, 0.3), bev=0.06)       # knee pads
    f.ell(OLIVE, (0, 0, 1.15), 0.5, 0.4, 0.25)
    f.ell(OLIVE, (0, 0, 1.7), 0.65, 0.48, 0.6)
    f.box(PLATE, (0, -0.42, 1.68), (0.95, 0.22, 0.78), bev=0.1)                                 # front plate carrier
    f.box(PLATE, (0, 0.42, 1.7), (0.9, 0.2, 0.75), bev=0.1)
    for sd in (-1, 1): f.box(PLATE, (sd * 0.68, 0, 2.1), (0.42, 0.62, 0.22), rot=(0, sd * 0.35, 0), bev=0.08)   # pauldrons
    for i in range(4): f.cyl(NADE, (-0.33 + i * 0.22, -0.56, 1.32), 0.08, 0.16, v=14, bev=0.02)  # grenades on the belt
    f.box(DARK, (0, -0.48, 1.22), (1.0, 0.1, 0.12), bev=0.02)
    f.ell(SKIN, (0, -0.06, 2.48), 0.46, 0.44, 0.45)
    f.face((0, -0.06, 2.48), 0.46, big_eye=False, mouth=(0.0, -0.42), mouth_w=0.36, teeth=5)
    f.sph(HELM, (0, -0.02, 2.66), 0.5, (1, 1.02, 0.78)); f.box(HELM, (0, 0.02, 2.5), (1.04, 0.98, 0.08), bev=0.03)
    for sd in (-1, 1): f.sph(GOG, (sd * 0.18, -0.48, 2.58), 0.13, (1, 0.5, 0.85))
    f.box(DARK, (0, -0.47, 2.58), (0.62, 0.05, 0.07), bev=0.01)
    f.sph(mat("redeye", (1.0, 0.15, 0.1), emit=5), (0.18, -0.54, 2.58), 0.05)
    # right arm forward with the riot shield; left arm hanging with a grenade
    f.cap(OLIVE, (-0.65, 0, 2.05), (-0.85, -0.3, 1.6), 0.2); f.cap(OLIVE, (-0.85, -0.3, 1.6), (-0.6, -0.65, 1.55), 0.18)
    sh = f.box(SHIELD, (-0.45, -0.85, 1.4), (0.9, 0.07, 1.5), rot=(0, 0, 0.25), bev=0.06)
    f.box(DARK, (-0.45, -0.89, 1.85), (0.7, 0.02, 0.12), rot=(0, 0, 0.25), bev=0)
    f.box(mat("shieldtxt", (0.95, 0.95, 0.95), 0.4), (-0.45, -0.9, 1.55), (0.5, 0.01, 0.1), rot=(0, 0, 0.25), bev=0)
    f.cap(OLIVE, (0.65, 0, 2.05), (0.85, 0.05, 1.5), 0.2); f.cap(SKIN, (0.85, 0.05, 1.5), (0.82, -0.05, 1.12), 0.16)
    f.ball(SKIN, (0.82, -0.08, 1.02), 0.14); f.cyl(NADE, (0.82, -0.2, 0.98), 0.09, 0.18, v=14)
    f.ball(WOUND, (0.3, -0.4, 2.2), 0.08)
    return f, 2.75

# ------------------------------------------------------------------ 4. 비명꾼 (screamer): tall, gaunt, huge jaw, hospital gown
def scream():
    f = Fig("scream")
    PALE = mat("pale", (0.66, 0.74, 0.6), 0.6); GOWN = mat("gown", (0.6, 0.75, 0.82), 0.8); GOWND = mat("gownd", (0.45, 0.58, 0.65), 0.8)
    TAG = mat("tag", (0.95, 0.95, 0.9), 0.5)
    for sd in (-1, 1):                                                # long thin legs, knobbly knees
        x = sd * 0.2
        f.cap(PALE, (x, 0, 1.35), (x, -0.06, 0.72), 0.12); f.ball(PALE, (x, -0.08, 0.72), 0.13); f.cap(PALE, (x, -0.06, 0.72), (x, 0, 0.1), 0.1)
        f.ell(PALE, (x * 1.1, -0.1, 0.06), 0.11, 0.2, 0.06)
    f.ell(GOWN, (0, 0, 1.55), 0.38, 0.3, 0.45)                         # gown body
    f.ell(GOWN, (0, 0, 1.12), 0.42, 0.33, 0.25)
    for k in range(6): f.ell(GOWND, (-0.35 + k * 0.14, -0.02, 0.92 + (k % 2) * 0.05), 0.08, 0.3, 0.12)   # ragged hem
    f.ell(GOWN, (0, 0.1, 2.0), 0.42, 0.32, 0.25, rot=(0.6, 0, 0))     # hunched upper back
    f.ell(PALE, (0, -0.35, 2.35), 0.36, 0.38, 0.4, rot=(0.5, 0, 0))    # head thrust forward
    f.ball(PALE, (0, -0.15, 2.15), 0.13)
    # the jaw: dropped wide open, glowing throat (scream)
    M = mat("mouth2", (0.3, 0.04, 0.06), 0.5)
    f.sph(M, (0, -0.68, 2.2), 0.24, (1, 0.5, 1.25))
    f.sph(mat("throat", (1.0, 0.45, 0.35), emit=6), (0, -0.62, 2.18), 0.12, (1, 0.4, 1.0))
    f.ell(PALE, (0, -0.55, 1.95), 0.26, 0.22, 0.12)                    # dropped lower jaw
    T = mat("tooth", (0.95, 0.93, 0.85), 0.4)
    for i in range(7):
        x = (i - 3) * 0.06
        f.box(T, (x, -0.82, 2.43), (0.035, 0.03, 0.08), bev=0.005); f.box(T, (x, -0.76, 1.99), (0.035, 0.03, 0.07), bev=0.005)
    W = mat("eyewhite", (0.95, 0.95, 0.9), 0.3); B = mat("pupil", (0.05, 0.05, 0.06), 0.2)
    for sd, r in ((-1, 0.075), (1, 0.1)): f.sph(W, (sd * 0.16, -0.66, 2.55), r, (1, 0.5, 1)); f.sph(B, (sd * 0.16, -0.71, 2.55), r * 0.35)
    for k in range(5): f.cyl(mat("hair", (0.2, 0.2, 0.18), 0.8), (-0.15 + k * 0.08, -0.25, 2.72), 0.012, 0.25, rot=(0.8 + k * 0.1, (k - 2) * 0.2, 0), v=5, bev=0)
    # long arms dragging, very long fingers
    for sd in (-1, 1):
        f.cap(GOWN, (sd * 0.38, 0.05, 1.95), (sd * 0.5, -0.05, 1.7), 0.12)
        f.cap(PALE, (sd * 0.5, -0.05, 1.7), (sd * 0.62, -0.2, 1.1), 0.08); f.cap(PALE, (sd * 0.62, -0.2, 1.1), (sd * 0.66, -0.35, 0.6), 0.07)
        for k in range(4): f.cap(PALE, (sd * 0.66, -0.35, 0.6), (sd * (0.6 + k * 0.04), -0.42 - k * 0.03, 0.3), 0.025)
    f.box(TAG, (-0.7, -0.22, 0.98), (0.1, 0.02, 0.05), rot=(0, 0.3, 0), bev=0)          # hospital wristband
    f.stitch((0.0, -0.42, 1.6), 0.3, 0.0, 5)
    f.ball(SPOT, (0.2, -0.3, 1.4), 0.06)
    return f, 2.8

# ------------------------------------------------------------------ normal zombie for scale
def ref_zombie():
    bpy.ops.import_scene.gltf(filepath="/home/user/Reborn/game/assets/soldier/MiniZombie.glb")
    objs = [o for o in bpy.context.selected_objects]
    root = bpy.data.objects.new("zref", None); bpy.context.scene.collection.objects.link(root)
    for o in objs:
        if o.parent is None: o.parent = root
    for o in objs:
        if o.type == "MESH" and not o.data.materials: o.hide_render = True
    # T-pose -> arms down a bit: rotate the arm bones if an armature is there
    arm = next((o for o in objs if o.type == "ARMATURE"), None)
    if arm:
        for b in arm.pose.bones:
            n = b.name.lower()
            if "upperarm" in n or "upper_arm" in n or "shoulder" in n and "l" in n[:2]:
                pass
    return root

# ------------------------------------------------------------------ scene / renders
def scene_setup():
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    try: sc.eevee.use_gtao = True; sc.eevee.gtao_distance = 0.6; sc.eevee.use_soft_shadows = True
    except Exception: pass
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.36, 0.37, 0.4, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
    for (rot, e, col) in [((0.9, 0.15, -0.6), 3.2, (1, 0.96, 0.9)), ((1.1, -0.2, 2.4), 1.2, (0.75, 0.85, 1.0)), ((0.3, 0, 3.14), 1.5, (1, 1, 1))]:
        l = bpy.data.objects.new("l", bpy.data.lights.new("l", "SUN")); sc.collection.objects.link(l); l.data.energy = e; l.data.color = col; l.rotation_euler = rot
        l.data.angle = 0.2
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0)); g = bpy.context.active_object; g.data.materials.append(mat("ground", (0.3, 0.29, 0.28), 0.9))
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
    sc.view_settings.view_transform = "Filmic" if "Filmic" in [i.identifier for i in sc.view_settings.bl_rna.properties["view_transform"].enum_items] else sc.view_settings.view_transform
    return sc, cam

def shoot(sc, cam, name, target, dist, yaw_deg, h, res=(700, 900), lens=50):
    cam.data.lens = lens
    a = math.radians(yaw_deg)
    cam.location = Vector(target) + Vector((math.sin(a) * dist, -math.cos(a) * dist, h))
    d = Vector(target) - cam.location; cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.filepath = "%s/%s.png" % (OUT, name); bpy.ops.render.render(write_still=True)

BUILD = {"brute": brute, "fire": fire, "armor": armor, "scream": scream}
sc, cam = scene_setup()
if ARG in BUILD:
    f, top = BUILD[ARG]()
    z = ref_zombie(); z.location = (-2.1 if ARG != "brute" else -2.4, 0.6, 0)
    t = (-0.6, 0, top * 0.5)
    shoot(sc, cam, ARG + "_front", t, 9.0, 0, 0.3)
    f.root.rotation_euler.z = 0
    shoot(sc, cam, ARG + "_q", (0, 0, top * 0.5), 7.0, -35, 0.6, res=(600, 900))
    shoot(sc, cam, ARG + "_back", (0, 0, top * 0.5), 7.0, 180, 0.6, res=(600, 900))
else:
    xs = {"brute": -4.5, "fire": -1.3, "armor": 1.6, "scream": 4.4}
    for k, fn in BUILD.items():
        f, top = fn(); f.root.location.x = xs[k]
    z = ref_zombie(); z.location = (7.0, 0.3, 0)
    shoot(sc, cam, "lineup", (1.2, 0, 1.6), 19.0, 0, 0.6, res=(1600, 800), lens=50)
print("DONE", ARG)
