# Zombie + boss CONCEPT models in the v3 character style (blender -b --python this.py -- <zombie|brute|fire|armor|scream> [render]).
# Same method as build_mini_v3.py (the five player classes): soft cloth / skin = primitives fused by voxel remesh +
# smoothing, hard gear = bevelled blocks placed on the surface by ray casts, a layered face, baked AO / cavity in
# vertex colours. T-pose facing -Y, ~2.1 m (arms along X at z 1.14, like the Rookie) so rig_tripo.py OWN can rig it.
# Out: /tmp/zv3/<NAME>.blend (+ renders front / 3/4 / back with "render").
import bpy, bmesh, math, sys, os, random
from mathutils import Vector, Matrix, Quaternion, noise
from mathutils.bvhtree import BVHTree
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["zombie"]
NAME = ARGS[0]; RENDER = "render" in ARGS
OUTDIR = "/tmp/zv3"; os.makedirs(OUTDIR, exist_ok=True)
random.seed(11)
bpy.ops.wm.read_factory_settings(use_empty=True)
SC = bpy.context.scene
SOFT = {}; HARD = []; MATS = {}

# helpers shared with the player builder (primitives + surface placement), read from build_mini_v3.py
_src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "build_mini_v3.py")).read()
exec(_src[_src.index("# ------------------------------------------------------------------ primitives"):_src.index("# ================================================================== class gear")])
exec(_src[_src.index("def fuse(group"):_src.index("build_rookie()\n")])

def _fin(o, m, soft):                 # cloth groups split per material (shirt / jeans fuse apart, keep their colours)
    o.data.materials.clear(); o.data.materials.append(m)
    for p in o.data.polygons: p.use_smooth = True
    if soft:
        key = soft if soft == "skin" else soft + ":" + m.name
        SOFT.setdefault(key, []).append(o)
    else: HARD.append(o)
    return o

def lin(c): return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
def mat(name, rgb, rough=0.8, metal=0.0, emit=0.0):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    col = (lin(rgb[0]), lin(rgb[1]), lin(rgb[2]), 1)
    b.inputs["Base Color"].default_value = col; b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = col; b.inputs["Emission Strength"].default_value = emit
    MATS[name] = m; return m

# ------------------------------------------------------------------ shared zombie palette
SKIN = mat("Z_Skin", (0.55, 0.66, 0.42), 0.7)            # sickly green
SKIN2 = mat("Z_Bruise", (0.42, 0.50, 0.38), 0.7)         # darker blotches / sunken eyes
SKINP = {"scream": mat("Z_SkinPale", (0.70, 0.74, 0.60), 0.7)}
FLESH = mat("Z_Flesh", (0.62, 0.22, 0.22), 0.6)          # wounds
GORE = mat("Z_Gore", (0.40, 0.08, 0.08), 0.5)
BONE = mat("Z_Bone", (0.90, 0.86, 0.74), 0.5)
TEETH = mat("Z_Teeth", (0.93, 0.89, 0.72), 0.4)
MOUTH = mat("Z_Mouth", (0.20, 0.04, 0.05), 0.6)
EYEW = mat("Z_EyeWhite", (0.96, 0.94, 0.84), 0.25); EYEY = mat("Z_EyeYellow", (0.93, 0.86, 0.45), 0.25)
PUPIL = mat("Z_Pupil", (0.06, 0.05, 0.04), 0.2); MILK = mat("Z_Milky", (0.78, 0.84, 0.86), 0.2)
SHINE = mat("Z_Shine", (1, 1, 1), 0.05)
STITCH = mat("Z_Stitch", (0.12, 0.10, 0.08), 0.6)
HAIR = mat("Z_Hair", (0.20, 0.15, 0.10), 0.7)
BLACK = mat("Z_Black", (0.10, 0.10, 0.11), 0.5); DARK = mat("Z_Dark", (0.22, 0.22, 0.23), 0.6)
BAND = mat("Z_Bandage", (0.86, 0.80, 0.66), 0.85)
GLOW = mat("Z_Glow", (1.0, 0.55, 0.25), 0.3, emit=4.0)   # weak points
TEAM = mat("Team", (0.5, 0.5, 0.5), 0.6)                 # (no team colour on zombies; keeps the material list the same)
SK = SKINP.get(NAME, SKIN)

H_HEAD = Vector((0.0, -0.01, 1.56)); HR = (0.30, 0.28, 0.29)

# ------------------------------------------------------------------ zombie face: odd eyes, sunken sockets, open jaw, stitches
def face(tree, jaw=1.0, eyes="odd", brow=True, scale=1.0, mouth_z=1.40, eye_z=1.525):
    def eye(s, kind):
        x = 0.105 * s; z = eye_z
        feat("ell", tree, x, z, (0.07, 0.012, 0.068), SKIN2, 0.0)                               # sunken socket
        if kind == "big":
            feat("ell", tree, x, z, (0.062, 0.01, 0.07), EYEY, 0.004)
            feat("ell", tree, x + 0.012 * s, z + 0.01, (0.017, 0.01, 0.017), PUPIL, 0.009)          # pin-prick pupil, off-centre
            feat("ell", tree, x + 0.03 * s, z + 0.03, (0.01, 0.005, 0.01), SHINE, 0.011)
            for k in range(3):                                                                    # red veins
                a = -0.5 + k * 0.9
                feat("box", tree, x + 0.04 * math.cos(a) * s, z + 0.04 * math.sin(a), (0.022, 0.004, 0.004), FLESH, 0.009, spin=a * s)
        elif kind == "milky":
            feat("ell", tree, x, z - 0.004, (0.05, 0.01, 0.052), MILK, 0.004)
            feat("ell", tree, x, z - 0.004, (0.02, 0.008, 0.02), mat("Z_MilkPupil", (0.55, 0.62, 0.66), 0.2), 0.007)
            feat("ell", tree, x + 0.012 * s, z + 0.016, (0.008, 0.004, 0.008), SHINE, 0.009)
        else:                                                                                     # small, mean
            feat("ell", tree, x, z, (0.05, 0.01, 0.04), EYEY, 0.004)
            feat("ell", tree, x, z, (0.016, 0.01, 0.026), PUPIL, 0.008)
        if brow:
            bp = []
            for k in range(5):
                t = k / 4.0; fx = x + (-0.07 + 0.13 * t) * s; fz = z + 0.085 - 0.03 * t + 0.01 * math.sin(math.pi * t)
                loc, nrm = hit(tree, (fx, -2, fz), (0, 1, 0))
                if loc: bp.append(loc + nrm * 0.008)
            if len(bp) > 2: tube(bp, 0.016, SKIN2, taper=[0.6, 1.0, 1.1, 1.0, 0.6])                  # heavy brow ridge
    if eyes == "odd": eye(1, "big"); eye(-1, "milky")
    elif eyes == "mean": eye(1, "mean"); eye(-1, "mean")
    elif eyes == "milky": eye(1, "milky"); eye(-1, "milky")
    # open mouth: dark hole, ragged teeth top and bottom, a lip ring of bruise
    w = 0.10 * jaw; h = 0.055 * jaw
    feat("ell", tree, 0.0, mouth_z, (w * 1.08, 0.02, h * 1.15), SKIN2, -0.004)
    feat("ell", tree, 0.0, mouth_z, (w, 0.02, h), MOUTH, 0.0)
    for k in range(7):
        t = (k + 0.5) / 7.0; fx = -w * 0.85 + 2 * w * 0.85 * t
        top = feat("box", tree, fx, mouth_z + h * 0.72, (0.022, 0.012, 0.03 + 0.012 * random.random()), TEETH, 0.004, spin=random.uniform(-0.25, 0.25))
        if k % 2 == 0 or jaw > 1.3:
            feat("box", tree, fx + 0.008, mouth_z - h * 0.72, (0.02, 0.012, 0.025 + 0.01 * random.random()), TEETH, 0.004, spin=random.uniform(-0.25, 0.25))
    feat("ell", tree, 0.03, mouth_z - h * 0.2, (0.04, 0.012, 0.02), FLESH, 0.004)              # tongue
    # stitches across the cheek
    pts = []
    for k in range(6):
        fx = -0.17 + 0.012 * k; fz = 1.48 - 0.024 * k
        loc, nrm = hit(tree, (fx, -2, fz), (0, 1, 0))
        if loc: pts.append((loc, nrm))
    if len(pts) > 2:
        tube([p[0] + p[1] * 0.004 for p in pts], 0.006, FLESH)
        for loc, nrm in pts[::1]:
            onto(box((0, 0, 0), (0.045, 0.006, 0.008), STITCH, bev=0.002), loc, nrm, 0.007, spin=0.6)
    feat("ell", tree, 0.0, 1.462, (0.02, 0.016, 0.014), SKIN2, 0.0)                              # nose (two nostril slits)
    for s in (1, -1): feat("ell", tree, 0.012 * s, 1.455, (0.006, 0.006, 0.004), MOUTH, 0.012)

def hair_tufts(tree, n=9, top=True):
    """sparse dead hair: thin clumps growing from the crown, some patches bald"""
    for i in range(n):
        az = random.uniform(-2.6, 2.6); el = random.uniform(0.5, 1.25)
        d = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el) * 0.6 + 0.2, math.sin(el))).normalized()
        loc, nrm = hit(tree, H_HEAD + d * 2.0, -d)
        if loc is None: continue
        L = random.uniform(0.06, 0.13)
        p1 = loc + nrm * L * 0.6 + Vector((random.uniform(-0.03, 0.03), 0.02, 0)); p2 = p1 + nrm * L * 0.5 + Vector((0, 0.04, -0.02))
        tube([loc - nrm * 0.01, p1, p2], 0.014, HAIR, taper=[1.0, 0.7, 0.15])

def exposed_brain(tree):
    d = Vector((0.35, 0.1, 1.0)).normalized(); loc, nrm = hit(tree, H_HEAD + d * 2.0, -d)
    if loc is None: return
    onto(ell((0, 0, 0), (0.09, 0.03, 0.075), FLESH), loc, nrm, 0.0)
    for k in range(5):
        onto(ell((0, 0, 0), (0.03, 0.02, 0.012), mat("Z_Brain", (0.86, 0.55, 0.58), 0.5)), loc + Vector((random.uniform(-0.05, 0.05), 0, random.uniform(-0.04, 0.04))), nrm, 0.02, spin=random.random() * 3)

def wound(tree, at, size=0.05, bone=False):
    loc, nrm = hit(tree, at + Vector((0, -2, 0)), (0, 1, 0))
    if loc is None: return
    onto(ell((0, 0, 0), (size, 0.012, size * 0.7), FLESH), loc, nrm, 0.0, spin=random.random() * 3)
    onto(ell((0, 0, 0), (size * 0.6, 0.01, size * 0.4), GORE), loc, nrm, 0.006, spin=random.random() * 3)
    if bone:
        for k in range(3): onto(box((0, 0, 0), (size * 1.1, 0.012, 0.012), BONE, bev=0.005), loc + Vector((0, 0, (k - 1) * size * 0.45)), nrm, 0.01)

def torn_hem(z, rx, ry, m, n=14, depth=0.06, soft=None):
    """jagged strips hanging below a hem line (shirt / gown / coat)"""
    for i in range(n):
        a = i / n * 2 * math.pi + random.uniform(-0.1, 0.1)
        L = random.uniform(0.3, 1.0) * depth
        p = Vector((math.sin(a) * rx, -math.cos(a) * ry, z))
        w = 2 * math.pi * rx / n * 0.55
        o = box((0, 0, 0), (w, 0.02, L), m, bev=0.006, soft=soft)
        q = Vector((0, -1, 0)).rotation_difference(Vector((math.sin(a), -math.cos(a), 0)))
        o.data.transform(q.to_matrix().to_4x4()); o.data.transform(Matrix.Translation(p - Vector((0, 0, L / 2))))

def sneaker(s, x0=0.158, m=None, bare=False):
    x = x0 * s
    if bare:
        ell((x, -0.07, 0.06), (0.10, 0.20, 0.065), SK, "skin")
        for k in range(4): ell((x + (k - 1.5) * 0.035, -0.255, 0.045), (0.022, 0.03, 0.022), SK, "skin")
        cap((x, 0.0, 0.08), (x, 0.0, 0.30), 0.075, SK, "skin", 0.08)
        return
    m = m or mat("Z_Shoe", (0.80, 0.24, 0.22), 0.6)
    box((x, -0.06, 0.03), (0.21, 0.40, 0.06), mat("Z_ShoeSole", (0.92, 0.90, 0.85), 0.7), bev=0.025)
    box((x, -0.06, 0.11), (0.20, 0.37, 0.12), m, bev=0.055)
    ell((x, -0.16, 0.09), (0.10, 0.11, 0.07), m)
    for k in range(3): box((x, -0.13 + k * 0.04, 0.16 + k * 0.02), (0.08, 0.01, 0.01), WHITE_, bev=0.004, rot=(-0.6, 0, 0))
    cap((x, 0.0, 0.08), (x, 0.0, 0.30), 0.075, SK, "skin", 0.08)                                 # ankle / shin

def work_boot(s, x0=0.158, m=None, big=1.0):
    x = x0 * s; m = m or mat("Z_Boot", (0.36, 0.25, 0.16), 0.8)
    box((x, -0.06, 0.035), (0.235 * big, 0.43 * big, 0.07), mat("Z_Sole", (0.16, 0.13, 0.11), 0.9), bev=0.03)
    box((x, -0.06, 0.13), (0.22 * big, 0.40 * big, 0.13), m, bev=0.06)
    ell((x, -0.17 * big, 0.10), (0.11 * big, 0.12 * big, 0.085), m)
    cap((x, 0.0, 0.09), (x, 0.0, 0.30), 0.122 * big, m, None, 0.118 * big)
    torus((x, 0.0, 0.26), 0.125 * big, 0.016, BLACK)

WHITE_ = mat("Z_White", (0.93, 0.93, 0.9), 0.5)

def base_body(torso=1.0, arm_r=1.0, leg_r=1.0, neck=0.085, shirt=None, pants=None, sleeve="short", shorts=False, gut=0.0,
              arm_long=1.0, hunch=0.0, leg_len=1.0):
    """skin + cloth core in the Rookie's layout (so the rig finds the same joints). Cloth groups fuse soft."""
    S = SK
    ell(H_HEAD, HR, S, "skin", seg=48, rings=32)
    ell((0, -0.045, 1.44), (0.235, 0.21, 0.155), S, "skin")
    cap((0, -0.01 + hunch, 1.20), (0, -0.01, 1.34), neck, S, "skin")
    xe = 0.565 * arm_long
    # arms: shirt sleeve to the elbow-ish, skin beyond
    def arm(s):
        if sleeve == "none":
            cap((0.18 * s, 0, 1.15), (0.40 * s, 0, 1.14), 0.095 * arm_r, S, "skin", 0.085 * arm_r)
        else:
            L = {"short": 0.33, "long": xe - 0.02, "rolled": 0.40}[sleeve]
            cap((0.18 * s, 0, 1.15), (L * s, 0, 1.14), 0.10 * arm_r, shirt, "uni", 0.094 * arm_r)
            ell((0.25 * s, 0, 1.17), (0.11 * arm_r, 0.115 * arm_r, 0.10 * arm_r), shirt, "uni")
            torus((L * s, 0, 1.14), 0.09 * arm_r, 0.022, shirt, rot=(0, math.pi / 2, 0), soft="cuff")
        cap((0.30 * s, 0, 1.14), (xe * s, 0, 1.14), 0.075 * arm_r, S, "skin", 0.066 * arm_r)
    mirror_x(arm)
    # torso
    ell((0, 0.0, 1.02), (0.235 * torso, 0.165 * torso + gut * 0.5, 0.22), shirt, "uni")
    ell((0, 0.0, 1.13), (0.27 * torso, 0.17 * torso, 0.12), shirt, "uni")
    if gut: ell((0, -0.06, 0.95), (0.21 * torso, 0.15 + gut, 0.16), shirt, "uni")
    ell((0, 0.0, 0.84), (0.225 * torso, 0.165 * torso, 0.11), pants, "uni")
    # legs
    def leg(s):
        if shorts:
            cap((0.15 * s, 0.0, 0.82), (0.158 * s, -0.015, 0.56), 0.145 * leg_r, pants, "uni", 0.135 * leg_r)
            cap((0.158 * s, -0.015, 0.58), (0.158 * s, 0.0, 0.29), 0.095 * leg_r, S, "skin", 0.08)
        else:
            cap((0.15 * s, 0.0, 0.82), (0.158 * s, -0.015, 0.49), 0.145 * leg_r, pants, "uni", 0.128 * leg_r)
            cap((0.158 * s, -0.015, 0.49), (0.158 * s, 0.0, 0.29), 0.128 * leg_r, pants, "uni", 0.122 * leg_r)
            for z, tx in ((0.38, 0.25), (0.62, 0.15)):
                torus((0.158 * s, -0.008, z), 0.115 * leg_r, 0.016, pants, rot=(tx, 0.15 * s, 0), soft="uni")
    mirror_x(leg)

def hands(s, claw=False, big=1.0, long_=1.0, xe=0.565):
    """bare zombie hand: palm + crooked fingers (claws = dark long nails)"""
    x0 = (xe + 0.01) * s
    ell((x0 + 0.06 * s * big, 0.0, 1.14), (0.07 * big, 0.075 * big, 0.045 * big), SK, "skin")
    for i, y in enumerate((-0.042, -0.014, 0.014, 0.042)):
        y *= 1.2 * big
        a = Vector((x0 + 0.11 * s * big, y, 1.15)); b = a + Vector((0.05 * s * big * long_, 0, -0.012)); c = b + Vector((0.02 * s * long_, 0, -0.045 * long_))
        tube([a, b, c], 0.02 * big, SK, soft="skin")
        if claw: cap(c, c + Vector((0.008 * s, 0, -0.04 * long_)), 0.01, BLACK, None, 0.003)
    tube([Vector((x0 + 0.04 * s * big, -0.06 * big, 1.13)), Vector((x0 + 0.08 * s * big, -0.085 * big, 1.115)), Vector((x0 + 0.11 * s * big, -0.08 * big, 1.10))], 0.022 * big, SK, soft="skin")

HEAD_SCALE = 0.86; HEAD_PIVOT = Vector((0, -0.01, 1.30))
def scale_head(objs):
    M = Matrix.Translation(HEAD_PIVOT) @ Matrix.Scale(HEAD_SCALE, 4) @ Matrix.Translation(-HEAD_PIVOT)
    for o in objs: o.data.transform(M); o.data.update()

def head_parts(fn):
    """run fn(tree) to add face / hair / headgear, then scale the head (+ everything fn added) like the players"""
    n0 = len(HARD); skin = SOFT["skin"][:2]
    tree = bvh_of(skin)
    fn(tree)
    scale_head(HARD[n0:] + skin)

# ================================================================== the characters
def build_zombie():
    shirt = mat("Z_Shirt", (0.42, 0.55, 0.62), 0.9); pants = mat("Z_Jeans", (0.30, 0.36, 0.52), 0.9)
    base_body(shirt=shirt, pants=pants, sleeve="short", hunch=-0.02)
    mirror_x(lambda s: hands(s, claw=True))
    sneaker(1); sneaker(-1, bare=True)
    torn_hem(0.83, 0.24, 0.17, shirt, n=16, depth=0.08, soft="uni")                           # ragged shirt hem
    # torn chest: hole in the shirt showing ribs
    loc_tree = bvh_of([o for k, v in SOFT.items() if k.startswith("uni") for o in v])
    wound(loc_tree, Vector((0.09, 0, 1.04)), 0.10, bone=True)
    wound(loc_tree, Vector((-0.12, 0, 0.62)), 0.045)
    box((0.44, -0.0, 1.14), (0.06, 0.16, 0.16), BAND, bev=0.04)                                 # bandaged forearm
    for k in range(3): torus((0.40 + k * 0.04, 0, 1.14), 0.078, 0.012, BAND, rot=(0, math.pi / 2, 0))
    torus((0.0, 0.0, 0.875), 0.235, 0.028, mat("Z_Belt", (0.28, 0.20, 0.14), 0.7), sx=1.0, sy=0.74)
    box((-0.30, 0.0, 0.66), (0.05, 0.12, 0.10), pants, bev=0.03)                               # torn knee flap
    def hp(tree):
        face(tree, jaw=1.1, eyes="odd")
        hair_tufts(tree, 10)
        exposed_brain(tree)
        # a missing ear on the right, a torn one on the left
        ell((-0.30, -0.02, 1.53), (0.03, 0.05, 0.06), SK)
        ell((0.30, -0.02, 1.55), (0.02, 0.03, 0.03), FLESH)
    head_parts(hp)

def build_brute():
    # 철근 거한: construction worker grown huge. Hi-vis vest, hard hat, concrete-crusted right fist with rebar,
    # rebar rods stuck through the back with the glowing spine between them (the weak point).
    vest = mat("Z_HiVis", (0.95, 0.45, 0.10), 0.7); refl = mat("Z_Reflect", (0.88, 0.90, 0.86), 0.3, 0.3)
    jeans = mat("Z_Jeans", (0.26, 0.32, 0.50), 0.9); shirt = mat("Z_Tee", (0.45, 0.45, 0.44), 0.9)
    base_body(torso=1.25, arm_r=1.45, leg_r=1.2, neck=0.12, shirt=shirt, pants=jeans, sleeve="short", gut=0.05, hunch=-0.05)
    for s in (1, -1):                                                                           # huge shoulders / traps / forearms
        ell((0.27 * s, 0.0, 1.21), (0.17, 0.16, 0.14), SK, "skin")
        ell((0.10 * s, 0.02, 1.28), (0.12, 0.12, 0.08), SK, "skin")
        ell((0.48 * s, 0.0, 1.14), (0.12, 0.11, 0.11), SK, "skin")
    # vest: front panels + back, two reflective bands, open in the middle
    for s in (1, -1):
        box((0.13 * s, -0.20, 1.04), (0.19, 0.05, 0.40), vest, bev=0.04, soft=None)
        for z in (0.95, 1.08): box((0.13 * s, -0.228, z), (0.19, 0.012, 0.035), refl, bev=0.006)
        box((0.12 * s, 0.0, 1.235), (0.11, 0.34, 0.05), vest, bev=0.02)
    box((0, 0.21, 1.04), (0.50, 0.05, 0.40), vest, bev=0.04)
    for z in (0.95, 1.08): box((0, 0.238, z), (0.50, 0.012, 0.035), refl, bev=0.006)
    # torn back: a ragged hole over the spine, glowing vertebrae, rebar rods sticking out
    box((0, 0.236, 1.10), (0.14, 0.02, 0.26), GORE, bev=0.02)
    for k in range(4): ell((0, 0.25, 1.00 + k * 0.065), (0.035, 0.025, 0.024), GLOW)
    rust = mat("Z_Rebar", (0.42, 0.24, 0.14), 0.6, 0.4)
    for (x, z, ax, az) in ((0.12, 1.12, 0.5, 0.3), (-0.10, 1.02, -0.4, 0.6), (0.05, 0.92, 0.2, -0.3), (-0.16, 1.16, -0.6, 0.2)):
        a = Vector((x, 0.20, z)); b = a + Vector((ax * 0.25, 0.42, az * 0.3))
        cyl((a + b) / 2, 0.016, (b - a).length, rust, rot=(b - a).to_track_quat("Z", "Y").to_euler())
        for k in range(5): torus(a + (b - a) * (0.2 + k * 0.15), 0.018, 0.005, rust, rot=(b - a).to_track_quat("Z", "Y").to_euler())
    # concrete fist (right = -X) with rebar poking out, the left a big bare hand
    conc = mat("Z_Concrete", (0.66, 0.65, 0.62), 0.95)
    box((-0.70, 0.0, 1.14), (0.30, 0.30, 0.28), conc, bev=0.06, rot=(0.2, 0.1, 0.15))
    for k in range(5):
        a = Vector((-0.70 + random.uniform(-0.1, 0.1), random.uniform(-0.1, 0.1), 1.14 + random.uniform(-0.08, 0.08)))
        d = Vector((random.uniform(-0.6, 0.6), random.uniform(-1, 1), random.uniform(-0.6, 1))).normalized()
        b = a + d * random.uniform(0.22, 0.34)
        cyl((a + b) / 2, 0.012, (b - a).length, rust, rot=(b - a).to_track_quat("Z", "Y").to_euler())
    for k in range(6):                                                                           # crumbs on the arm
        ell((-0.55 + random.uniform(-0.05, 0.05), random.uniform(-0.07, 0.07), 1.14 + random.uniform(-0.07, 0.07)), (0.04, 0.035, 0.03), conc)
    hands(1, big=1.5, xe=0.60)
    torus((0.0, 0.0, 0.875), 0.29, 0.035, mat("Z_Belt", (0.28, 0.20, 0.14), 0.7), sx=1.0, sy=0.78)
    box((0.22, -0.12, 0.84), (0.10, 0.08, 0.12), mat("Z_ToolPouch", (0.45, 0.32, 0.18), 0.8), bev=0.03)   # tool pouch + hammer
    cyl((0.24, -0.12, 0.93), 0.012, 0.16, mat("Z_Wood", (0.55, 0.38, 0.22), 0.7))
    box((0.24, -0.12, 1.01), (0.08, 0.025, 0.03), DARK, bev=0.008)
    mirror_x(lambda s: work_boot(s, big=1.15))
    for s in (1, -1): box((0.158 * s, -0.15, 0.50), (0.12, 0.03, 0.10), GORE, bev=0.03)            # torn knees
    def hp(tree):
        face(tree, jaw=0.9, eyes="mean", eye_z=1.515)
        # hard hat (cracked, dented) with a headlamp
        hat = mat("Z_HardHat", (0.98, 0.78, 0.12), 0.4)
        shell = ell((0, -0.0, 1.69), (0.33, 0.34, 0.22), hat, seg=48, rings=24)
        cut(shell, (0, 0, 1.66), (0, 0, -1))
        ell((0, -0.02, 1.665), (0.40, 0.42, 0.02), hat)                                       # brim
        box((0, 0, 1.86), (0.06, 0.40, 0.05), hat, bev=0.02)                                    # ridge
        for k in range(4): box((0.12 - k * 0.03, -0.25 + k * 0.03, 1.80 - k * 0.02), (0.03, 0.01, 0.008), BLACK, bev=0.003, rot=(0, 0, 0.7))   # crack
        cyl((0, -0.33, 1.75), 0.04, 0.05, DARK, rot=(math.pi / 2, 0, 0)); cyl((0, -0.36, 1.75), 0.032, 0.01, mat("Z_Lamp", (1, 0.95, 0.7), 0.2, emit=2.0), rot=(math.pi / 2, 0, 0))
        hair_tufts(tree, 3)
    head_parts(hp)

def build_fire():
    # 소방관: turnout coat (tan, yellow/silver bands), red helmet with front shield, SCBA mask + hose, two red tanks
    # on the back with a glowing valve (weak point), flame nozzle in the right hand, scorch marks.
    coat = mat("Z_Turnout", (0.70, 0.60, 0.40), 0.9); band = mat("Z_Band", (0.95, 0.85, 0.20), 0.5); silv = mat("Z_Silver", (0.85, 0.87, 0.85), 0.3, 0.3)
    red = mat("Z_FireRed", (0.80, 0.12, 0.10), 0.45); char = mat("Z_Char", (0.12, 0.10, 0.09), 0.9)
    base_body(torso=1.12, arm_r=1.12, leg_r=1.12, shirt=coat, pants=coat, sleeve="long", gut=0.02)
    ell((0, 0.0, 0.80), (0.27, 0.20, 0.14), coat, "uni")                                        # coat skirt over the hips
    for z in (0.80, 0.97): torus((0, 0.0, z), 0.272, 0.022, band, sx=1.0, sy=0.76)               # bands round the coat
    for s in (1, -1):
        for x in (0.30, 0.48): torus((x * s, 0, 1.14), 0.11, 0.018, band, rot=(0, math.pi / 2, 0))
        torus((0.158 * s, -0.008, 0.36), 0.135, 0.02, band, rot=(0.15, 0, 0))
        torus((0.158 * s, -0.008, 0.40), 0.135, 0.008, silv, rot=(0.15, 0, 0))
    box((0, -0.205, 1.02), (0.05, 0.03, 0.40), DARK, bev=0.01)                                  # zip flap + clips
    for k in range(4): box((0.05, -0.22, 0.88 + k * 0.1), (0.04, 0.02, 0.02), silv, bev=0.006)
    torus((0, -0.01, 1.25), 0.15, 0.05, coat, sx=1.0, sy=0.95, soft="cuff")                     # high collar
    # SCBA: harness straps, two tanks, valve, hose to the mask
    for s in (1, -1): box((0.13 * s, 0.0, 1.10), (0.06, 0.40, 0.04), BLACK, bev=0.01, rot=(0.05, 0, 0))
    box((0, 0.22, 1.02), (0.40, 0.05, 0.40), DARK, bev=0.03)                                     # backplate
    for s in (1, -1):
        cyl((0.09 * s, 0.30, 1.03), 0.085, 0.46, red, bev=0.02)
        ell((0.09 * s, 0.30, 1.26), (0.085, 0.085, 0.05), red)
        torus((0.09 * s, 0.30, 0.94), 0.088, 0.01, silv)
    cyl((0.0, 0.33, 1.30), 0.025, 0.08, silv, rot=(0, math.pi / 2, 0))
    ell((0.0, 0.36, 1.31), (0.045, 0.03, 0.045), GLOW)                                           # glowing valve (weak point)
    tube([Vector((0.12, 0.30, 1.30)), Vector((0.24, 0.10, 1.30)), Vector((0.20, -0.15, 1.33)), Vector((0.08, -0.30, 1.40))], 0.018, BLACK)
    # gloves + nozzle (right hand = -X)
    glove = mat("Z_Glove", (0.45, 0.36, 0.24), 0.8)
    for s in (1, -1):
        cyl((0.57 * s, 0, 1.14), 0.085, 0.08, glove, rot=(0, math.pi / 2, 0), bev=0.015)
        box((0.64 * s, 0.0, 1.14), (0.13, 0.15, 0.10), glove, bev=0.045)
    cyl((-0.72, -0.10, 1.12), 0.03, 0.30, silv, rot=(math.pi / 2, 0, 0), bev=0.005)             # nozzle pipe forward
    cyl((-0.72, -0.27, 1.12), 0.045, 0.06, DARK, rot=(math.pi / 2, 0, 0), bev=0.008)
    tube([Vector((-0.72, 0.05, 1.12)), Vector((-0.50, 0.25, 1.0)), Vector((-0.12, 0.30, 0.90))], 0.022, BLACK)   # hose to the tanks
    mirror_x(lambda s: work_boot(s, m=mat("Z_RubberBoot", (0.14, 0.13, 0.12), 0.6)))
    for s in (1, -1): torus((0.158 * s, 0, 0.27), 0.125, 0.02, band)
    def hp(tree):
        face(tree, jaw=0.6, eyes="odd", mouth_z=1.38)
        # SCBA mask over the lower face: rubber edge, visor glass band, round regulator in front
        mk = mat("Z_MaskRubber", (0.12, 0.12, 0.13), 0.5); glass = mat("Z_Visor", (0.55, 0.65, 0.62), 0.1)
        m = ell((0, -0.07, 1.42), (0.25, 0.24, 0.17), mk, seg=48, rings=24)
        cut(m, (0, 0, 1.49), (0, 0.15, 1.0))
        sol = m.modifiers.new("s", "SOLIDIFY"); sol.thickness = 0.02
        bpy.context.view_layer.objects.active = m; bpy.ops.object.modifier_apply(modifier="s")
        cyl((0, -0.30, 1.40), 0.07, 0.08, DARK, rot=(math.pi / 2, 0, 0), bev=0.015)
        for k in range(6): box((0, -0.345, 1.37 + k * 0.012), (0.08, 0.008, 0.004), BLACK, bev=0.002)
        for s in (1, -1): box((0.22 * s, -0.12, 1.46), (0.03, 0.06, 0.03), mk, bev=0.01)
        # fire helmet: tall dome, long tail at the back, front shield with a number
        shell = ell((0, 0.01, 1.68), (0.335, 0.345, 0.27), red, seg=48, rings=24)
        cut(shell, (0, 0, 1.62), (0, 0, -1))
        brim = ell((0, 0.06, 1.625), (0.42, 0.48, 0.03), red); cut(brim, (0, -0.30, 0), (0, -1, 0))
        for k in range(5): box((0, 0.0 + (k - 2) * 0.06, 1.95 - abs(k - 2) * 0.012), (0.03, 0.05, 0.03), red, bev=0.01)   # comb ridge
        sh = box((0, -0.33, 1.80), (0.15, 0.02, 0.17), mat("Z_Shield", (0.95, 0.85, 0.40), 0.4, 0.4), bev=0.03, rot=(-0.3, 0, 0))
        box((0, -0.345, 1.80), (0.06, 0.01, 0.08), red, bev=0.008, rot=(-0.3, 0, 0))
        for s in (1, -1): box((0.25 * s, 0.05, 1.64), (0.10, 0.06, 0.02), silv, bev=0.006)
    head_parts(hp)

def build_armor():
    # 검문소 군인: olive fatigues, plate carrier + pouches, helmet with cracked goggles, shoulder radio, knee pads,
    # torn left sleeve showing the arm, dog tags. (The riot shield stays a separate game prop.)
    olive = mat("Z_Olive", (0.36, 0.40, 0.26), 0.9); olive2 = mat("Z_Olive2", (0.30, 0.33, 0.22), 0.9); tan = mat("Z_Kit", (0.45, 0.42, 0.30), 0.85)
    base_body(torso=1.1, arm_r=1.1, leg_r=1.1, shirt=olive, pants=olive, sleeve="long")
    torus((0.30, 0, 1.14), 0.105, 0.03, olive2, rot=(0, math.pi / 2, 0))                         # left sleeve ripped at the elbow
    box((0, -0.15, 1.05), (0.46, 0.09, 0.36), tan, bev=0.045); box((0, 0.16, 1.06), (0.46, 0.08, 0.36), tan, bev=0.045)
    mirror_x(lambda s: box((0.235 * s, 0.0, 0.98), (0.05, 0.29, 0.16), olive2, bev=0.02))
    mirror_x(lambda s: box((0.13 * s, 0.0, 1.235), (0.09, 0.32, 0.045), olive2, bev=0.018))
    for x in (-0.13, 0.0, 0.13):
        box((x, -0.21, 0.98), (0.11, 0.075, 0.15), olive2, bev=0.022); box((x, -0.21, 1.055), (0.115, 0.082, 0.035), tan, bev=0.014)
    box((0.0, -0.215, 0.98), (0.11, 0.076, 0.15), GORE, bev=0.022)                              # a torn pouch, bloodied
    # radio on the left shoulder strap, antenna, cord
    box((0.15, -0.16, 1.20), (0.07, 0.05, 0.13), DARK, bev=0.015)
    cyl((0.17, -0.16, 1.32), 0.008, 0.12, BLACK)
    box((0.15, -0.19, 1.22), (0.04, 0.01, 0.03), mat("Z_RadioLed", (0.3, 1.0, 0.4), 0.2, emit=2.0), bev=0.004)
    tube([Vector((0.15, -0.14, 1.14)), Vector((0.10, -0.20, 1.05)), Vector((0.05, -0.20, 0.95))], 0.007, BLACK)
    for s in (1, -1):                                                                           # knee + elbow pads
        box((0.158 * s, -0.14, 0.49), (0.18, 0.08, 0.19), DARK, bev=0.05)
        cyl((-0.44, 0, 1.14), 0.10, 0.09, DARK, rot=(0, math.pi / 2, 0), bev=0.02) if s < 0 else None
    tube([Vector((0.06, -0.20, 1.24)), Vector((0.0, -0.22, 1.15)), Vector((-0.06, -0.20, 1.24))], 0.004, mat("Z_Chain", (0.75, 0.75, 0.72), 0.3, 0.8))   # dog tags
    box((0.0, -0.225, 1.13), (0.03, 0.005, 0.045), mat("Z_Chain", (0.75, 0.75, 0.72), 0.3, 0.8), bev=0.003)
    torus((0, 0.0, 0.875), 0.25, 0.03, BLACK, sx=1.0, sy=0.74)
    mirror_x(lambda s: box((0.25 * s, -0.04, 0.82), (0.07, 0.14, 0.15), tan, bev=0.03))
    box((0, 0.24, 1.02), (0.34, 0.12, 0.30), olive2, bev=0.05)                                   # small pack
    wound(bvh_of(SOFT["skin"]), Vector((0.40, 0, 1.14)), 0.03)
    glove = mat("Z_TacGlove", (0.18, 0.18, 0.17), 0.7)
    cyl((-0.575, 0, 1.14), 0.085, 0.07, glove, rot=(0, math.pi / 2, 0), bev=0.015)
    box((-0.645, 0.0, 1.14), (0.13, 0.15, 0.09), glove, bev=0.04)                                # gloved shield hand
    hands(1, claw=True)                                                                           # bare clawed left hand
    mirror_x(lambda s: work_boot(s, m=mat("Z_Combat", (0.22, 0.19, 0.15), 0.8)))
    def hp(tree):
        face(tree, jaw=1.0, eyes="mean")
        helm = mat("Z_Helmet", (0.34, 0.38, 0.25), 0.6)
        shell = ell((0, -0.005, 1.66), (0.355, 0.365, 0.33), helm, seg=48, rings=32)
        cut(shell, (0, -0.12, 1.60), (0.0, -0.35, -1.0))
        sol = shell.modifiers.new("s", "SOLIDIFY"); sol.thickness = 0.025
        bpy.context.view_layer.objects.active = shell; bpy.ops.object.modifier_apply(modifier="s")
        torus((0, -0.005, 1.62), 0.36, 0.012, BLACK, sx=1.0, sy=1.02)                         # helmet band
        # goggles pushed up, one lens cracked
        gz = 1.73; lens = mat("Z_GogLens", (0.35, 0.70, 0.72), 0.1)
        for s in (1, -1):
            cyl((0.10 * s, -0.33, gz), 0.065, 0.05, BLACK, rot=(math.pi / 2 - 0.4, 0, 0), bev=0.01)
            cyl((0.10 * s, -0.355, gz + 0.008), 0.05, 0.01, lens if s > 0 else mat("Z_GogCrack", (0.80, 0.85, 0.85), 0.3), rot=(math.pi / 2 - 0.4, 0, 0))
        for k in range(3): box((-0.10 + (k - 1) * 0.015, -0.365, gz + 0.01 + (k - 1) * 0.012), (0.05, 0.004, 0.004), BLACK, bev=0.001, rot=(0, k * 1.0, 0))
        strap = torus((0, -0.005, gz - 0.01), 0.358, 0.01, BLACK); cut(strap, (0, -0.25, 0), (0, -1, 0))
        box((0.33, 0.05, 1.62), (0.02, 0.10, 0.06), mat("Z_Patch", (0.55, 0.20, 0.18), 0.7), bev=0.008)
    head_parts(hp)

def build_scream():
    # 비명꾼: tall and thin, long neck, huge unhinged jaw with a glowing throat (the weak point), hospital gown tied at
    # the back, IV tape on the arm, hospital wristband, bare feet, long clawed fingers, sparse long hair.
    gown = mat("Z_Gown", (0.62, 0.74, 0.82), 0.9); dots = mat("Z_GownDot", (0.45, 0.58, 0.70), 0.9)
    base_body(torso=0.85, arm_r=0.8, leg_r=0.72, neck=0.06, shirt=gown, pants=gown, sleeve="short", shorts=True, arm_long=1.12, hunch=-0.06)
    cap((0, -0.03, 1.22), (0, -0.04, 1.40), 0.058, SK, "skin")                                    # long neck
    ell((0, 0.0, 0.70), (0.25, 0.19, 0.16), gown, "uni")                                          # gown flares to the knee
    torn_hem(0.58, 0.25, 0.19, gown, n=18, depth=0.10, soft="uni")
    for z in (0.95, 1.08, 1.20):                                                                  # ties at the open back
        for s in (1, -1): tube([Vector((0, 0.17, z)), Vector((0.05 * s, 0.21, z - 0.03)), Vector((0.07 * s, 0.21, z - 0.09))], 0.008, gown)
    ell((0, 0.17, 1.0), (0.06, 0.02, 0.20), SK)                                                    # skin showing through the gap
    for k in range(6): ell((0, 0.185, 0.92 + k * 0.05), (0.02, 0.012, 0.014), SKIN2)              # spine bumps
    mirror_x(lambda s: hands(s, claw=True, long_=1.6, xe=0.565 * 1.12, big=0.9))
    box((0.48, -0.05, 1.14), (0.05, 0.03, 0.05), WHITE_, bev=0.01)                                # IV tape + cannula
    cyl((0.48, -0.09, 1.15), 0.006, 0.05, mat("Z_IV", (0.6, 0.8, 0.9), 0.2), rot=(math.pi / 2, 0, 0))
    torus((-0.55, 0, 1.14), 0.07, 0.012, WHITE_, rot=(0, math.pi / 2, 0))                         # wristband
    box((-0.55, -0.07, 1.14), (0.03, 0.01, 0.025), mat("Z_Tag", (0.9, 0.3, 0.3), 0.5), bev=0.004)
    sneaker(1, bare=True); sneaker(-1, bare=True)
    for s in (1, -1): ell((0.158 * s, -0.01, 0.46), (0.07, 0.07, 0.06), SKIN2)                   # knobbly knees
    def hp(tree):
        # stretched face: eyes small and milky high up, jaw hanging open to the chest, glowing throat
        face(tree, jaw=1.9, eyes="milky", eye_z=1.56, mouth_z=1.38, brow=False)
        loc, nrm = hit(tree, (0, -2, 1.38), (0, 1, 0))
        if loc: onto(ell((0, 0, 0), (0.07, 0.02, 0.06), GLOW), loc, nrm, -0.006)
        ell((0, -0.10, 1.25), (0.13, 0.11, 0.09), SK)                                              # dropped lower jaw
        for k in range(6): box((-0.08 + k * 0.032, -0.20, 1.29), (0.018, 0.012, 0.04), TEETH, bev=0.006, rot=(0.3, 0, random.uniform(-0.3, 0.3)))
        for i in range(14):                                                                        # long thin strands
            az = random.uniform(-2.8, 2.8); el = random.uniform(0.3, 1.2)
            d = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el) * 0.5 + 0.3, math.sin(el))).normalized()
            loc, nrm = hit(tree, H_HEAD + d * 2.0, -d)
            if loc is None: continue
            L = random.uniform(0.15, 0.32)
            p1 = loc + nrm * 0.04 + Vector((0, 0.03, -L * 0.4)); p2 = p1 + Vector((random.uniform(-0.03, 0.03), 0.04, -L * 0.6))
            tube([loc, p1, p2], 0.008, HAIR, taper=[1.0, 0.7, 0.2])
    head_parts(hp)

{"zombie": build_zombie, "brute": build_brute, "fire": build_fire, "armor": build_armor, "scream": build_scream}[NAME]()

# ================================================================== assemble (as the players)
groups = [fuse("skin", 0.006, 4, 30000)]
for k in list(SOFT):
    if k.startswith("uni"): groups.append(fuse(k, 0.008, 6, 30000))
    elif k.startswith("cuff"): groups.append(fuse(k, 0.006, 3, 8000))
allo = groups + HARD
for x in bpy.context.selected_objects: x.select_set(False)
for o in allo: o.select_set(True)
bpy.context.view_layer.objects.active = allo[0]
bpy.ops.object.join()
body = bpy.context.active_object; body.name = "Z_" + NAME
me = body.data
if NAME == "scream":
    NECK = 1.30; T = 1.28
    for v in me.vertices:
        v.co.z = v.co.z * T if v.co.z < NECK else v.co.z + NECK * (T - 1)
        if v.co.z < NECK * T and abs(v.co.x) < 0.32: v.co.x *= 0.90; v.co.y *= 0.92
BELT = 0.86; K = 0.88
for v in me.vertices: v.co.z = v.co.z * K if v.co.z < BELT else v.co.z - BELT * (1 - K)
me.update()
print("faces", len(me.polygons))

# baked AO + cavity + cloth noise into vertex colours (same recipe as the players)
tree = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
dirs = []
for i in range(14):
    z = 1 - (i + 0.5) / 14; r = math.sqrt(max(0, 1 - z * z)); a = i * 2.39996
    dirs.append(Vector((r * math.cos(a), r * math.sin(a), z)))
ao = [0.0] * len(me.vertices)
for v in me.vertices:
    n = v.normal; q = Vector((0, 0, 1)).rotation_difference(n); o0 = v.co + n * 0.003; occ = 0.0
    for d in dirs:
        h = tree.ray_cast(o0, q @ d, 0.12)
        if h[0] is not None: occ += (1.0 - h[3] / 0.12) * d.z
    ao[v.index] = occ / sum(d.z for d in dirs)
cav = [0.0] * len(me.vertices); cnt = [0] * len(me.vertices)
for e in me.edges:
    a, b = e.vertices; va, vb = me.vertices[a], me.vertices[b]; d = vb.co - va.co; L = d.length
    if L < 1e-6: continue
    d /= L; cav[a] += va.normal.dot(d); cav[b] += vb.normal.dot(-d); cnt[a] += 1; cnt[b] += 1
mat_of = {}
for p in me.polygons:
    for vi in p.vertices: mat_of[vi] = me.materials[p.material_index].name
col = me.color_attributes.new("Col", "BYTE_COLOR", "POINT")
fac = [1.0] * len(me.vertices)
for v in me.vertices:
    a = ao[v.index]; c = cav[v.index] / max(cnt[v.index], 1)
    f = (1.0 - 0.75 * min(1.0, a)) * (1.0 - 0.9 * max(0.0, c)) * (1.0 + 0.35 * max(0.0, -c))
    mn = mat_of.get(v.index, "")
    if mn.startswith("Z_Skin"):                                    # rotting skin: blotchy, darker low down
        f *= 0.86 + 0.16 * noise.noise(v.co * 7.0) + 0.06 * noise.noise(v.co * 40.0)
    elif mn == "Z_Turnout":                                        # soot: smudges, heavier low down / at the cuffs
        f *= 0.88 + 0.12 * noise.noise(v.co * 9.0)
        sm = noise.noise(v.co * 3.2 + Vector((7, 1, 3)))
        if sm > 0.18: f *= max(0.35, 1.0 - (sm - 0.18) * 2.4)
    elif mn == "Z_Gown":                                           # faded print + grime stains
        f *= 0.90 + 0.08 * noise.noise(v.co * 9.0)
        if (math.floor(v.co.x * 22) + math.floor(v.co.z * 22)) % 4 == 0 and noise.noise(v.co * 60) > 0.0: f *= 0.82
        st = noise.noise(v.co * 4.0 + Vector((2, 5, 1)))
        if st > 0.25: f *= 0.78
    elif mn not in ("Z_Glow", "Z_EyeWhite", "Z_EyeYellow", "Z_Pupil", "Z_Shine", "Z_Milky", "Z_Lamp", "Z_RadioLed"):
        f *= 0.88 + 0.12 * noise.noise(v.co * 9.0) + 0.05 * noise.noise(v.co * 90.0)
        if v.co.z < 0.45: f *= 0.80 + 0.20 * min(1.0, v.co.z / 0.45)                           # grime low down
    else:
        f = max(f, 0.92)
    fac[v.index] = max(0.12, min(1.0, f))
for i, f in enumerate(fac): col.data[i].color = (f, f, f, 1.0)
me.color_attributes.active_color = col
bpy.ops.wm.save_as_mainfile(filepath="%s/%s.blend" % (OUTDIR, NAME))
print("SAVED", NAME, len(me.polygons))

if RENDER:
    for m in bpy.data.materials:                                    # show the baked shading in the render
        if not m.use_nodes: continue
        nt = m.node_tree; b = nt.nodes.get("Principled BSDF")
        if b is None: continue
        ca = nt.nodes.new("ShaderNodeVertexColor"); ca.layer_name = "Col"
        mix_ = nt.nodes.new("ShaderNodeMixRGB"); mix_.blend_type = "MULTIPLY"; mix_.inputs[0].default_value = 1.0
        mix_.inputs[1].default_value = b.inputs["Base Color"].default_value
        nt.links.new(ca.outputs["Color"], mix_.inputs[2]); nt.links.new(mix_.outputs[0], b.inputs["Base Color"])
    SC.render.engine = "CYCLES"; SC.cycles.samples = 96; SC.cycles.use_denoising = False; SC.cycles.device = "CPU"
    SC.render.resolution_x = 560; SC.render.resolution_y = 760
    w = bpy.data.worlds.new("w"); SC.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.44, 0.47, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    bpy.ops.mesh.primitive_plane_add(size=20); fl = bpy.context.active_object; fl.data.materials.append(mat("Floor", (0.36, 0.36, 0.37), 0.9))
    for (loc, en, sz) in (((-3, -4, 5), 900, 3), ((4, -2, 3), 300, 3), ((0, 5, 4), 500, 3)):
        L = bpy.data.lights.new("l", "AREA"); L.energy = en; L.size = sz; lo = bpy.data.objects.new("l", L); SC.collection.objects.link(lo); lo.location = loc
        lo.rotation_euler = (Vector((0, 0, 1.0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam = bpy.data.cameras.new("c"); cam.lens = 85; co = bpy.data.objects.new("c", cam); SC.collection.objects.link(co); SC.camera = co
    for tag, pos in (("front", (0, -6.0, 1.2)), ("q", (-3.9, -4.5, 1.5)), ("back", (0.3, 6.0, 1.35))):
        co.location = pos; co.rotation_euler = (Vector((0, 0, 0.98)) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        SC.render.filepath = "%s/%s_%s.png" % (OUTDIR, NAME, tag); bpy.ops.render.render(write_still=True)
