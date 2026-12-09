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

HEAD_SCALE = {"brute": 0.78, "scream": 0.98}.get(NAME, 0.86); HEAD_PIVOT = Vector((0, -0.01, 1.30))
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
    mirror_x(lambda s: hand2(s, "claw", claw=True))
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

def hand2(s, kind="relaxed", big=1.0, long_=1.0, xe=0.565, claw=False, m=None, soft="skin"):
    """T-pose hand (arm along +X*s, palm facing down -Z, thumb side = front -Y).
    Palm fuses with the arm; fingers + thumb are separate pieces (never fuse into a paddle), round tips.
    Thumb: root low on the palm by the wrist on the index side, angled ~45 deg toward the fingers and lying along /
    under the index finger; in a fist it wraps across the middle segments of index + middle. Never up (+Z) or back (+Y)."""
    m = m or SK
    x0 = (xe + 0.01) * s
    ell((x0 + 0.055 * s * big, 0.0, 1.14), (0.075 * big, 0.074 * big, 0.04 * big), m, soft)          # palm
    ell((x0 + 0.035 * s * big, -0.048 * big, 1.126), (0.045 * big, 0.032 * big, 0.032 * big), m, soft)  # thumb pad
    curl = {"relaxed": (24, 32, 24), "claw": (32, 44, 32), "fist": (88, 95, 80), "grip": (65, 75, 45)}[kind]
    seg = (0.046 * big * long_, 0.033 * big * long_, 0.027 * big * long_)
    r = 0.0165 * big
    for i, y in enumerate((-0.054, -0.018, 0.018, 0.052)):
        k_len = (0.95, 1.0, 0.95, 0.78)[i]
        p = Vector((x0 + 0.112 * s * big - (0.008 if i == 3 else 0.0) * s, y * big, 1.147)); pts = [p.copy()]; ang = 0.0
        for k in range(3):
            ang += math.radians(curl[k]); d = Vector((math.cos(ang) * s, 0, -math.sin(ang)))
            p = p + d * seg[k] * k_len; pts.append(p.copy())
        rr = r * (0.88 if i == 3 else 1.0)
        tube(pts, rr, m, taper=[1.05, 1.0, 0.95, 0.9])
        ell(p, (rr * 0.9, rr * 0.9, rr * 0.9), m)
        for q in pts[1:3]: ell(q, (rr * 1.08, rr * 1.08, rr * 1.08), m)                     # knuckles
        if claw: cap(p, p + d * 0.035 * long_ + Vector((0, 0, -0.01)), 0.009 * big, BLACK, None, 0.002)
    b = Vector((x0 + 0.025 * s * big, -0.052 * big, 1.128))
    if kind == "fist":       # across the front of the curled index + middle fingers
        pts = [b, b + Vector((0.040 * s, -0.024, -0.030)) * big, b + Vector((0.074 * s, -0.008, -0.050)) * big, b + Vector((0.084 * s, 0.030, -0.054)) * big]
    else:
        t = {"relaxed": 0.0, "claw": 0.3, "grip": 0.8}[kind]
        pts = [b, b + Vector((0.045 * s, -0.022, -0.022)) * big, b + Vector((0.088 * s, -0.020 + 0.02 * t, -0.036 - 0.02 * t)) * big,
               b + Vector((0.112 * s, -0.012 + 0.03 * t, -0.040 - 0.03 * t)) * big]
    tube(pts, 0.019 * big, m, taper=[1.15, 1.05, 0.95, 0.9])
    ell(pts[-1], (0.017 * big,) * 3, m)
    if claw: cap(pts[-1], pts[-1] + (pts[-1] - pts[-2]).normalized() * 0.03, 0.009 * big, BLACK, None, 0.002)

def fx_on(tree, at, size, m, out=0.004, spin=0.0, d=(0, 1, 0), far=2.0):
    """flat decal-ish blob on the surface (stains, patches) shot from -d"""
    dv = Vector(d).normalized(); loc, nrm = hit(tree, Vector(at) - dv * far, dv)
    if loc is None: return None
    return onto(ell((0, 0, 0), size, m), loc, nrm, out, spin=spin)

def band_ring(z, rx, ry, w, m, m2=None, sy=None, soft=None):
    """reflective band round a cylinder-ish part: yellow ring with a silver middle line"""
    torus((0, 0.0, z), rx, w, m, sx=1.0, sy=ry / rx)
    if m2: torus((0, 0.0, z), rx + w * 0.55, w * 0.35, m2, sx=1.0, sy=(ry + w * 0.55) / (rx + w * 0.55))

def stains(tree, n, m, zr=(0.6, 1.2), xr=0.25, size=(0.025, 0.05), seed=3, sides=(1, -1)):
    """irregular flat smears: a few overlapping thin blobs per stain"""
    rnd = random.Random(seed)
    for i in range(n):
        side = rnd.choice(sides); c = Vector((rnd.uniform(-xr, xr), 0, rnd.uniform(*zr)))
        for k in range(3):
            r = rnd.uniform(*size) * (1.0 - 0.25 * k)
            fx_on(tree, c + Vector((rnd.uniform(-0.03, 0.03), 0, rnd.uniform(-0.04, 0.02))), (r, 0.003, r * rnd.uniform(0.5, 0.9)), m, 0.0015, rnd.random() * 3, d=(0, side, 0))

# ------------------------------------------------------------------ 01 철근 거한
def build_brute():
    # owner sheet: huge hunched worker, yellow hard hat, orange hi-vis vest (silver bands) over a torn charcoal tee,
    # belt + buckle, ripped jeans, brown work boots, fists; concrete block with rebar in the LEFT hand;
    # back: vest torn open over a glowing spine (weak point).
    vest = mat("Z_HiVis", (0.98, 0.42, 0.08), 0.7); refl = mat("Z_Reflect", (0.86, 0.88, 0.86), 0.3, 0.3)
    jeans = mat("Z_Jeans", (0.24, 0.32, 0.52), 0.9); shirt = mat("Z_Tee", (0.30, 0.30, 0.31), 0.9)
    base_body(torso=1.38, arm_r=1.55, leg_r=1.28, neck=0.14, shirt=shirt, pants=jeans, sleeve="short", gut=0.07, hunch=-0.06)
    for s in (1, -1):                                                                          # traps, delts, Popeye forearms
        ell((0.29 * s, 0.0, 1.22), (0.19, 0.18, 0.16), SK, "skin")
        ell((0.12 * s, 0.03, 1.31), (0.14, 0.13, 0.09), SK, "skin")
        ell((0.48 * s, 0.0, 1.13), (0.13, 0.125, 0.125), SK, "skin")
        ell((0.31 * s, 0.0, 1.17), (0.13, 0.12, 0.12), shirt, "uni")                         # torn sleeve stub
        torn_hem(1.17, 0.12, 0.12, shirt, n=0)
    # vest: two front panels (open middle shows the tee) + back panel; silver bands; thick shoulder straps
    for s in (1, -1):
        box((0.16 * s, -0.215, 1.02), (0.20, 0.06, 0.42), vest, bev=0.045)
        for z in (0.93, 1.06): box((0.16 * s, -0.247, z), (0.20, 0.012, 0.035), refl, bev=0.006)
        box((0.15 * s, -0.247, 1.17), (0.035, 0.012, 0.14), refl, bev=0.006)
        box((0.15 * s, 0.0, 1.25), (0.13, 0.42, 0.06), vest, bev=0.025)
        box((0.15 * s, 0.0, 1.282), (0.035, 0.42, 0.012), refl, bev=0.005)
    for s in (1, -1): box((0.19 * s, 0.23, 1.02), (0.18, 0.06, 0.42), vest, bev=0.045)             # back panels, torn apart in the middle
    for s in (1, -1):
        for z in (0.93, 1.06): box((0.19 * s, 0.262, z), (0.18, 0.012, 0.035), refl, bev=0.006)
        for k in range(5):                                                                     # ragged tear edge
            box((0.10 * s, 0.25, 0.86 + k * 0.08), (0.035, 0.03, 0.05), vest, bev=0.012, rot=(0, 0.5 * s * (1 if k % 2 else -1), 0))
    box((0, 0.22, 1.04), (0.17, 0.03, 0.42), GORE, bev=0.03)                                       # raw back
    for k in range(6):                                                                         # glowing vertebrae
        box((0, 0.245, 0.88 + k * 0.064), (0.065, 0.035, 0.040), GLOW, bev=0.014)
    for k in range(5): ell((0.05 * (1 if k % 2 else -1), 0.24, 0.90 + k * 0.07), (0.025, 0.012, 0.02), FLESH)
    # belt, buckle, pouch
    torus((0.0, 0.0, 0.875), 0.31, 0.036, mat("Z_Belt", (0.32, 0.22, 0.14), 0.7), sx=1.0, sy=0.80)
    box((0, -0.265, 0.875), (0.09, 0.025, 0.065), mat("Z_Buckle", (0.75, 0.70, 0.55), 0.3, 0.8), bev=0.008)
    box((0.27, -0.10, 0.83), (0.11, 0.09, 0.13), mat("Z_ToolPouch", (0.45, 0.32, 0.18), 0.8), bev=0.03)
    # fists; the left holds a concrete block with rebar
    hand2(1, "grip", big=1.75, xe=0.60); hand2(-1, "fist", big=1.75, xe=0.60)
    conc = mat("Z_Concrete", (0.68, 0.67, 0.64), 0.95); rust = mat("Z_Rebar", (0.50, 0.28, 0.16), 0.6, 0.4)
    bc = Vector((0.82, 0.0, 0.93))
    box(bc, (0.30, 0.34, 0.34), conc, bev=0.04, rot=(0.15, 0.0, 0.1))
    for k in range(6): box(bc + Vector((random.uniform(-0.1, 0.1), -0.172, random.uniform(-0.12, 0.12))), (0.05, 0.01, 0.03), mat("Z_ConcDark", (0.52, 0.51, 0.49), 0.95), bev=0.006)
    for k in range(4):
        a = bc + Vector((random.uniform(-0.08, 0.08), random.uniform(-0.1, 0.1), random.uniform(-0.12, 0.05)))
        d = Vector((random.uniform(0.2, 1.0), random.uniform(-0.6, 0.6), random.uniform(-1, -0.2))).normalized()
        b2 = a + d * random.uniform(0.26, 0.36)
        cyl((a + b2) / 2, 0.011, (b2 - a).length, rust, rot=(b2 - a).to_track_quat("Z", "Y").to_euler())
    mirror_x(lambda s: work_boot(s, big=1.2))
    # jeans: ripped knees, blood
    tree = bvh_of([o for k, v in SOFT.items() if k.startswith("uni") for o in v] + SOFT["skin"])
    for s in (1, -1):
        fx_on(tree, (0.158 * s, 0, 0.50), (0.07, 0.01, 0.055), GORE, 0.004)
        fx_on(tree, (0.158 * s, 0, 0.50), (0.05, 0.01, 0.035), SK, 0.008)
    stains(tree, 5, mat("Z_Blood", (0.36, 0.09, 0.07), 0.6), zr=(0.3, 0.8), xr=0.28, seed=5)
    stains(tree, 5, mat("Z_Blood", (0.36, 0.09, 0.07), 0.6), zr=(0.85, 1.2), xr=0.06, seed=9, sides=(1,))
    for at in ((0.42, 1.14), (-0.40, 1.14)): wound(bvh_of(SOFT["skin"]), Vector((at[0], 0, at[1])), 0.03)
    def hp(tree):
        face(tree, jaw=1.15, eyes="mean", eye_z=1.515)
        hat = mat("Z_HardHat", (0.98, 0.78, 0.12), 0.4)
        sh_ = ell((0, -0.01, 1.70), (0.33, 0.35, 0.23), hat, seg=48, rings=24)
        cut(sh_, (0, 0, 1.665), (0, 0, -1))
        brim = ell((0, -0.06, 1.67), (0.36, 0.44, 0.022), hat); cut(brim, (0, 0.10, 0), (0, 1, 0))   # short front peak
        torus((0, -0.01, 1.668), 0.335, 0.02, hat, sx=1.0, sy=1.04)
        box((0, 0, 1.885), (0.07, 0.42, 0.05), hat, bev=0.022)                                       # ridge
        for k in range(4): box((0.12 - k * 0.03, -0.25 + k * 0.03, 1.80 - k * 0.02), (0.03, 0.01, 0.008), BLACK, bev=0.003, rot=(0, 0, 0.7))
        hair_tufts(tree, 2)
    head_parts(hp)

# ------------------------------------------------------------------ 02 소방관 좀비
def build_fire():
    # owner sheet: stocky firefighter. Red helmet + gold shield, black gas mask (round lenses, red glowing eyes, filter),
    # tan turnout coat with yellow/silver bands (chest, waist, hem, arms), black gloves, tan trousers with bands,
    # black boots, twin red tanks with hazard labels + glowing valve on the back. Nozzle + hose = prop.
    coat = mat("Z_Turnout", (0.74, 0.62, 0.40), 0.9); yel = mat("Z_Band", (0.98, 0.84, 0.18), 0.5); silv = mat("Z_Silver", (0.85, 0.87, 0.85), 0.3, 0.3)
    red = mat("Z_FireRed", (0.82, 0.12, 0.10), 0.45); char = mat("Z_Char", (0.16, 0.13, 0.11), 0.9)
    glove = mat("Z_Glove", (0.13, 0.12, 0.12), 0.6)
    base_body(torso=1.22, arm_r=1.22, leg_r=1.22, neck=0.11, shirt=coat, pants=coat, sleeve="long", gut=0.04)
    ell((0, 0.0, 0.76), (0.30, 0.23, 0.17), coat, "uni")                                        # coat skirt to mid-thigh
    torn_hem(0.62, 0.29, 0.22, coat, n=0)
    torus((0, -0.01, 1.25), 0.16, 0.06, coat, sx=1.0, sy=0.95, soft="cuff")                      # high collar
    for z, rx, ry in ((1.03, 0.295, 0.215), (0.86, 0.305, 0.225), (0.64, 0.31, 0.24)):
        band_ring(z, rx, ry, 0.024, yel, silv)
    for s in (1, -1):
        for x in (0.30, 0.50): torus((x * s, 0, 1.14), 0.118, 0.02, yel, rot=(0, math.pi / 2, 0)); torus((x * s, 0, 1.14), 0.13, 0.008, silv, rot=(0, math.pi / 2, 0))
        torus((0.158 * s, -0.008, 0.34), 0.14, 0.022, yel, rot=(0.12, 0, 0)); torus((0.158 * s, -0.008, 0.34), 0.153, 0.008, silv, rot=(0.12, 0, 0))
        torus((0.158 * s, -0.008, 0.42), 0.14, 0.018, yel, rot=(0.12, 0, 0))
    box((0, -0.235, 0.95), (0.05, 0.03, 0.46), DARK, bev=0.01)                                   # closure flap + clips
    for k in range(4): box((0.05, -0.25, 0.80 + k * 0.11), (0.045, 0.02, 0.022), silv, bev=0.006)
    tree = bvh_of([o for k, v in SOFT.items() if k.startswith("uni") for o in v])
    stains(tree, 7, char, zr=(0.55, 1.2), xr=0.3, size=(0.03, 0.06), seed=4)                       # soot
    # SCBA: black harness straps, backplate, twin tanks with hazard labels, brass valve with the glowing weak point
    for s in (1, -1): box((0.12 * s, -0.01, 1.12), (0.07, 0.46, 0.04), BLACK, bev=0.012, rot=(0.05, 0, 0))
    box((0, 0.255, 1.02), (0.42, 0.05, 0.44), BLACK, bev=0.03)
    for s in (1, -1):
        cyl((0.10 * s, 0.35, 1.03), 0.095, 0.50, red, bev=0.02)
        ell((0.10 * s, 0.35, 1.28), (0.095, 0.095, 0.05), red); ell((0.10 * s, 0.35, 0.78), (0.095, 0.095, 0.04), red)
        for z in (0.88, 1.18): torus((0.10 * s, 0.35, z), 0.098, 0.009, silv)
        box((0.10 * s, 0.445, 1.04), (0.09, 0.01, 0.10), yel, bev=0.004)
        box((0.10 * s, 0.452, 1.04), (0.03, 0.006, 0.05), BLACK, bev=0.002, rot=(0, 0.6, 0))
    cyl((0.0, 0.35, 1.33), 0.03, 0.22, mat("Z_Brass", (0.85, 0.65, 0.30), 0.3, 0.8), rot=(0, math.pi / 2, 0))
    torus((0.0, 0.35, 1.39), 0.045, 0.01, red)
    ell((0.0, 0.35, 1.36), (0.04, 0.04, 0.04), GLOW)
    tube([Vector((0.10, 0.35, 0.78)), Vector((0.22, 0.30, 0.74)), Vector((0.30, 0.10, 0.76))], 0.02, BLACK)   # hose stub to the nozzle
    mirror_x(lambda s: hand2(s, "grip", big=1.25, xe=0.585, m=glove, soft="uni"))
    for s in (1, -1): cyl((0.58 * s, 0, 1.14), 0.10, 0.08, glove, rot=(0, math.pi / 2, 0), bev=0.02)  # gauntlet cuffs
    mirror_x(lambda s: work_boot(s, m=mat("Z_RubberBoot", (0.12, 0.11, 0.11), 0.55), big=1.12))
    def hp(tree):
        face(tree, jaw=0.6, eyes="mean", mouth_z=1.38)
        mk = mat("Z_MaskRubber", (0.10, 0.10, 0.11), 0.5)
        m_ = ell((0, -0.05, 1.47), (0.275, 0.26, 0.23), mk, seg=48, rings=24)                      # full face mask
        cut(m_, (0, 0.02, 1.47), (0, 1, 0)); cut(m_, (0, 0, 1.63), (0, 0, 1))
        eyeglow = mat("Z_EyeRed", (1.0, 0.18, 0.08), 0.2, emit=6.0)
        for s in (1, -1):
            loc, nrm = hit(bvh_of([m_]), (0.105 * s, -2, 1.53), (0, 1, 0))
            if loc:
                onto(torus((0, 0, 0), 0.058, 0.016, BLACK, rot=(math.pi / 2, 0, 0)), loc, nrm, 0.004)
                onto(cyl((0, 0, 0), 0.05, 0.01, eyeglow, rot=(math.pi / 2, 0, 0)), loc, nrm, 0.0)
        cyl((0, -0.33, 1.40), 0.075, 0.10, DARK, rot=(math.pi / 2, 0, 0), bev=0.02)                   # filter
        cyl((0, -0.385, 1.40), 0.06, 0.015, mat("Z_Grille", (0.35, 0.35, 0.36), 0.4, 0.6), rot=(math.pi / 2, 0, 0))
        for s in (1, -1): box((0.20 * s, -0.20, 1.37), (0.06, 0.07, 0.05), mk, bev=0.02)
        tube([Vector((0.06, -0.36, 1.37)), Vector((0.18, -0.30, 1.30)), Vector((0.22, -0.05, 1.27))], 0.016, BLACK)
        sh_ = ell((0, 0.02, 1.68), (0.335, 0.35, 0.25), red, seg=48, rings=24)
        cut(sh_, (0, 0, 1.63), (0, 0, -1))
        brim = ell((0, 0.06, 1.635), (0.42, 0.47, 0.028), red)
        for k in range(5): box((0, (k - 2) * 0.06, 1.92 - abs(k - 2) * 0.014), (0.035, 0.055, 0.03), red, bev=0.012)
        box((0, -0.335, 1.79), (0.16, 0.025, 0.18), mat("Z_Shield", (0.96, 0.78, 0.25), 0.35, 0.6), bev=0.035, rot=(-0.3, 0, 0))
        box((0, -0.352, 1.79), (0.07, 0.01, 0.09), red, bev=0.01, rot=(-0.3, 0, 0))
        ell((0, -0.30, 1.92), (0.05, 0.03, 0.04), mat("Z_Shield", (0.96, 0.78, 0.25), 0.35, 0.6))
    head_parts(hp)

# ------------------------------------------------------------------ 03 검문소 군인
def build_armor():
    # owner sheet: stocky soldier. Olive helmet, glowing teal goggles over the eyes, olive fatigues, dark plate carrier
    # with pouches, big dark shoulder pads (rigid on the upper arm), knee pads, brown boots, back plate + pouches.
    # The riot shield is a separate prop (game: armor_boss.gd).
    olive = mat("Z_Olive", (0.38, 0.42, 0.26), 0.9); kit = mat("Z_Kit", (0.24, 0.25, 0.22), 0.8); kit2 = mat("Z_Kit2", (0.30, 0.31, 0.26), 0.8)
    pad = mat("R_Pauldron", (0.22, 0.23, 0.22), 0.6)
    base_body(torso=1.2, arm_r=1.2, leg_r=1.22, neck=0.11, shirt=olive, pants=olive, sleeve="long")
    box((0, -0.17, 1.04), (0.50, 0.10, 0.40), kit, bev=0.05); box((0, 0.18, 1.05), (0.50, 0.09, 0.40), kit, bev=0.05)
    mirror_x(lambda s: box((0.26 * s, 0.0, 0.98), (0.05, 0.33, 0.18), kit2, bev=0.02))
    mirror_x(lambda s: box((0.14 * s, 0.0, 1.25), (0.10, 0.36, 0.05), kit2, bev=0.02))
    for x in (-0.14, 0.0, 0.14):
        box((x, -0.235, 0.96), (0.12, 0.08, 0.15), kit2, bev=0.024); box((x, -0.235, 1.04), (0.125, 0.088, 0.035), kit, bev=0.014)
    box((0.0, -0.235, 1.15), (0.26, 0.05, 0.09), kit2, bev=0.02)
    box((0.15, -0.20, 1.22), (0.07, 0.05, 0.12), BLACK, bev=0.015); cyl((0.17, -0.20, 1.34), 0.008, 0.14, BLACK)  # radio
    for x in (-0.12, 0.12): box((x, 0.27, 0.92), (0.15, 0.08, 0.15), kit2, bev=0.03)          # back pouches
    box((0, 0.25, 1.10), (0.34, 0.05, 0.20), kit2, bev=0.03)
    torus((0, 0.0, 0.875), 0.27, 0.03, BLACK, sx=1.0, sy=0.76)
    mirror_x(lambda s: box((0.27 * s, -0.04, 0.80), (0.07, 0.15, 0.16), kit2, bev=0.03))       # thigh pockets
    for s in (1, -1):
        box((0.158 * s, -0.15, 0.49), (0.19, 0.09, 0.20), kit, bev=0.06)                        # knee pads
        p_ = ell((0.31 * s, 0.0, 1.23), (0.17, 0.19, 0.11), pad, seg=32, rings=16)                # shoulder pads
        cut(p_, (0.31 * s, 0, 1.17), (0, 0, -1))
        p2 = ell((0.36 * s, 0.0, 1.17), (0.12, 0.17, 0.08), pad, seg=32, rings=16); cut(p2, (0.36 * s, 0, 1.12), (0, 0, -1))
    mirror_x(lambda s: hand2(s, "grip" if s < 0 else "relaxed", big=1.2, xe=0.575))
    mirror_x(lambda s: work_boot(s, m=mat("Z_Combat", (0.40, 0.27, 0.17), 0.8), big=1.12))
    tree = bvh_of([o for k, v in SOFT.items() if k.startswith("uni") for o in v])
    stains(tree, 6, mat("Z_Blood", (0.36, 0.09, 0.07), 0.6), zr=(0.3, 0.8), xr=0.28, seed=7)
    def hp(tree):
        face(tree, jaw=0.95, eyes="mean")
        helm = mat("Z_Helmet", (0.36, 0.40, 0.24), 0.6)
        sh_ = ell((0, -0.005, 1.67), (0.36, 0.37, 0.32), helm, seg=48, rings=32)
        cut(sh_, (0, -0.10, 1.585), (0.0, -0.30, -1.0))
        sol = sh_.modifiers.new("s", "SOLIDIFY"); sol.thickness = 0.025
        bpy.context.view_layer.objects.active = sh_; bpy.ops.object.modifier_apply(modifier="s")
        torus((0, -0.005, 1.66), 0.365, 0.014, BLACK, sx=1.0, sy=1.02)
        teal = mat("Z_GogTeal", (0.20, 0.95, 0.95), 0.1, emit=5.0)
        gz = 1.535
        for s in (1, -1):                                                                        # goggles over the eyes
            loc, nrm = hit(tree, (0.105 * s, -2, gz), (0, 1, 0))
            if loc:
                onto(cyl((0, 0, 0), 0.068, 0.05, BLACK, rot=(math.pi / 2, 0, 0), bev=0.012), loc, nrm, 0.02)
                onto(cyl((0, 0, 0), 0.054, 0.012, teal, rot=(math.pi / 2, 0, 0)), loc, nrm, 0.046)
        box((0, -0.30, gz), (0.06, 0.04, 0.03), BLACK, bev=0.01)
        st = torus((0, -0.005, gz), 0.30, 0.016, BLACK, sx=1.0, sy=1.05); cut(st, (0, -0.2, 0), (0, -1, 0))
        box((0.34, 0.05, 1.63), (0.02, 0.10, 0.06), mat("Z_Patch", (0.55, 0.20, 0.18), 0.7), bev=0.008)
    head_parts(hp)

# ------------------------------------------------------------------ 04 비명꾼
def build_scream():
    # owner sheet: tall, emaciated, hunched. Big head, huge bulging eyes, enormous gaping mouth with teeth and a
    # glowing throat (weak point), a few long hairs; torn pale-blue hospital gown with brown/red stains, white
    # wristband, long bony fingers, bare feet.
    gown = mat("Z_Gown", (0.55, 0.70, 0.88), 0.9)
    base_body(torso=0.82, arm_r=0.72, leg_r=0.66, neck=0.06, shirt=gown, pants=gown, sleeve="short", shorts=True, arm_long=1.14, hunch=-0.06)
    cap((0, -0.03, 1.22), (0, -0.04, 1.40), 0.058, SK, "skin")
    ell((0, 0.0, 0.70), (0.24, 0.18, 0.17), gown, "uni")
    torn_hem(0.56, 0.24, 0.18, gown, n=18, depth=0.12, soft="uni")
    for s in (1, -1): torn_hem(1.14, 0.1, 0.1, gown, n=0)
    mirror_x(lambda s: hand2(s, "claw", long_=1.7, xe=0.565 * 1.14, big=0.95, claw=True))
    w = Vector((0.58, 0, 1.14))
    torus(w, 0.062, 0.014, WHITE_, rot=(0, math.pi / 2, 0))                                     # wristband (left)
    box(w + Vector((0, -0.065, 0)), (0.03, 0.01, 0.025), mat("Z_Tag", (0.9, 0.3, 0.3), 0.5), bev=0.004)
    sneaker(1, bare=True); sneaker(-1, bare=True)
    for s in (1, -1): ell((0.158 * s, -0.01, 0.46), (0.07, 0.07, 0.06), SKIN2)
    tree = bvh_of([o for k, v in SOFT.items() if k.startswith("uni") for o in v])
    stains(tree, 7, mat("Z_Stain", (0.50, 0.33, 0.20), 0.8), zr=(0.6, 1.2), xr=0.22, size=(0.04, 0.09), seed=2)
    stains(tree, 6, mat("Z_Blood", (0.36, 0.09, 0.07), 0.6), zr=(0.6, 1.1), xr=0.2, seed=8)
    def hp(tree):
        # bulging eyes: big white balls with tiny pupils, pushed out of the face
        for s in (1, -1):
            loc, nrm = hit(tree, (0.115 * s, -2, 1.58), (0, 1, 0))
            if loc:
                onto(ell((0, 0, 0), (0.085, 0.07, 0.085), SKIN2), loc, nrm, -0.01)
                onto(ell((0, 0, 0), (0.075, 0.065, 0.075), EYEW), loc, nrm, 0.02)
                onto(ell((0, 0, 0), (0.018, 0.01, 0.018), PUPIL), loc + Vector((-0.01 * s, 0, 0.005)), nrm, 0.083)
                for k in range(3):
                    a = -0.6 + k * 1.0
                    onto(box((0, 0, 0), (0.03, 0.004, 0.004), FLESH, bev=0.001), loc + Vector((0.05 * math.cos(a) * s, 0, 0.05 * math.sin(a))), nrm, 0.07, spin=a * s)
        # gaping mouth: dark oval down to the chin, rows of teeth, glowing throat
        mz = 1.36; w_, h_ = 0.16, 0.15
        feat("ell", tree, 0.0, mz, (w_ * 1.1, 0.03, h_ * 1.1), SKIN2, -0.008)
        feat("ell", tree, 0.0, mz, (w_, 0.03, h_), MOUTH, 0.0)
        loc, nrm = hit(tree, (0, -2, mz), (0, 1, 0))
        if loc: onto(ell((0, 0, 0), (0.08, 0.02, 0.08), GLOW), loc, nrm, -0.012)
        for k in range(8):
            t = (k + 0.5) / 8; fx = -w_ * 0.85 + 2 * w_ * 0.85 * t; dz = math.sqrt(max(0, 1 - (fx / w_) ** 2)) * h_ * 0.86
            feat("box", tree, fx, mz + dz, (0.026, 0.014, 0.05), TEETH, 0.006, spin=random.uniform(-0.2, 0.2))
            if k % 2 == 0 or k in (3, 4): feat("box", tree, fx, mz - dz, (0.024, 0.014, 0.042), TEETH, 0.006, spin=random.uniform(-0.2, 0.2))
        for i in range(9):                                                                         # long thin strands
            az = random.uniform(-2.6, 2.6); el = random.uniform(0.6, 1.3)
            d = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el) * 0.5 + 0.3, math.sin(el))).normalized()
            loc, nrm = hit(tree, H_HEAD + d * 2.0, -d)
            if loc is None: continue
            L = random.uniform(0.12, 0.26)
            p1 = loc + nrm * 0.05 + Vector((0, 0.02, 0.02)); p2 = p1 + Vector((random.uniform(-0.04, 0.04), 0.05, -L))
            tube([loc, p1, p2], 0.009, HAIR, taper=[1.0, 0.7, 0.2])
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
