# Runs INSIDE Blender (blender-mcp). v3: all Mini Soldier characters (STYLE = soldier / swat / zombie): a chunky,
# big-headed toy soldier built from primitives around the SWAT armature (same
# bones, so the game's retargeted animations, hand IK and tinting work as is).
# Every part is rigidly weighted to one bone (low-poly toy look).
# Materials reuse the SWAT colours so Soldier._team_tint recolours them:
#   Swat (gear grey) = uniform -> team / suit colour, Swat_Black = vest + helmet -> kit colour.
# Head gear variants are separate meshes: Gear_Helmet, Gear_Beret, Gear_Mask.
import bpy, bmesh, math
from mathutils import Vector, Matrix

SWAT = "/home/user/Reborn/game/assets/soldier/Swat.glb"
STYLE = globals().get("STYLE", "soldier")      # soldier / swat / zombie / brute (boss: 철근 거한, scaled up in game)
OUT = "/home/user/Reborn/game/assets/soldier/%s.glb" % {"soldier": "MiniV3", "swat": "MiniSwat", "zombie": "MiniZombie", "brute": "MiniBrute", "fire": "MiniFire", "armor": "MiniArmor", "scream": "MiniScream"}[STYLE]

for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
for m in list(bpy.data.meshes): bpy.data.meshes.remove(m)
bpy.ops.import_scene.gltf(filepath=SWAT)
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
for o in list(bpy.data.objects):
    if o.type == "MESH": bpy.data.objects.remove(o, do_unlink=True)

def mat(name, col, rough=0.8):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = col; b.inputs["Roughness"].default_value = rough
    return m
UNIFORM = mat("Swat", (0.078, 0.087, 0.102, 1))        # -> suit colour in game
KIT = mat("Swat_Black", (0.031, 0.027, 0.024, 1))      # -> helmet / vest colour in game
SKIN = mat("Skin", (0.42, 0.25, 0.15, 1))
VISOR = mat("Visor", (0.008, 0.008, 0.008, 1), 0.2)
LENS = mat("Lens", (0.9, 0.35, 0.05, 1), 0.15)
BOOT = mat("Boot", (0.012, 0.012, 0.014, 1))
BADGE = mat("Badge", (0.9, 0.7, 0.1, 1), 0.4)

parts = {}   # mesh name -> list of (object)
soft = []    # (object, chain points, chain bones): weights blended along the chain (smooth joints)

def _smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a))); return t * t * (3 - 2 * t)

def tube(pts, radii, material, group="Mini_Body", segs=14, step=0.025, ell=None, caps=True, cap0=1.0, cap1=1.0):
    """a continuous rounded tube through pts (radius per point; ell = per-point (rx, ry) for oval
    cross sections, x = world X, y = world Y). Many rings -> bends smoothly when skinned."""
    pts = [Vector(p) for p in pts]
    samples = []   # (pos, dir, rx, ry)
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]; L = (b - a).length; n = max(2, int(L / step))
        for k in range(n + (1 if i == len(pts) - 2 else 0)):
            t = k / n
            ra = ell[i] if ell else (radii[i], radii[i]); rb = ell[i + 1] if ell else (radii[i + 1], radii[i + 1])
            samples.append((a.lerp(b, t), (b - a).normalized(), ra[0] + (rb[0] - ra[0]) * t, ra[1] + (rb[1] - ra[1]) * t))
    verts = []; faces = []
    def ring(pos, d, rx, ry):
        up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((0, -1, 0))
        x = d.cross(up).normalized(); y = d.cross(x).normalized()
        if abs(d.z) >= 0.9: x, y = Vector((1, 0, 0)), Vector((0, 1, 0))   # spine: keep oval axes on X / Y
        base = len(verts)
        for k in range(segs):
            a = 2 * math.pi * k / segs
            verts.append(pos + x * math.cos(a) * rx + y * math.sin(a) * ry)
        return base
    rings = []
    if caps:   # rounded start cap
        p0, d0, rx0, ry0 = samples[0]
        for k in (3, 2, 1):
            f = math.cos(k * math.pi / 8)
            rings.append(ring(p0 - d0 * rx0 * math.sin(k * math.pi / 8) * 0.9 * cap0, d0, rx0 * f, ry0 * f))
    for sp in samples: rings.append(ring(*sp))
    if caps:
        p1, d1, rx1, ry1 = samples[-1]
        for k in (1, 2, 3):
            f = math.cos(k * math.pi / 8)
            rings.append(ring(p1 + d1 * rx1 * math.sin(k * math.pi / 8) * 0.9 * cap1, d1, rx1 * f, ry1 * f))
    for r in range(len(rings) - 1):
        for k in range(segs):
            a = rings[r] + k; b = rings[r] + (k + 1) % segs
            c = rings[r + 1] + (k + 1) % segs; d = rings[r + 1] + k
            faces.append((a, b, c, d))
    me = bpy.data.meshes.new("tube"); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    o = bpy.data.objects.new("tube", me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(material)
    for poly in o.data.polygons: poly.use_smooth = True
    parts.setdefault(group, []).append(o)
    return o

def chain_weights(o, pts, bones, blend=0.07):
    """weight each vertex along a bone chain: segment i -> bones[i], blended across joints."""
    pts = [Vector(p) for p in pts]
    acc = [0.0]
    for i in range(len(pts) - 1): acc.append(acc[-1] + (pts[i + 1] - pts[i]).length)
    vgs = {b: (o.vertex_groups.get(b) or o.vertex_groups.new(name=b)) for b in bones}
    for v in o.data.vertices:
        p = o.matrix_world @ v.co
        best = (1e9, 0.0)
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]; ab = b - a
            t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
            d = (a + ab * t - p).length
            if d < best[0]: best = (d, acc[i] + t * ab.length)
        sv = best[1]
        w = [0.0] * len(bones)
        w[0] = 1.0
        for j in range(1, len(bones)):          # joint j sits at acc[j]
            k = _smoothstep(acc[j] - blend, acc[j] + blend, sv)
            for q in range(j): w[q] *= (1 - k)
            w[j] = k
        tot = sum(w) or 1.0
        for j, b in enumerate(bones):
            if w[j] / tot > 0.001: vgs[b].add([v.index], w[j] / tot, "REPLACE")
def _finish(o, material, bone, group, smooth=True):
    o.data.materials.clear(); o.data.materials.append(material)
    for p in o.data.polygons: p.use_smooth = smooth
    o.data.use_auto_smooth = True; o.data.auto_smooth_angle = math.radians(40)   # round surfaces smooth, box edges crisp
    vg = o.vertex_groups.new(name=bone); vg.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    parts.setdefault(group, []).append(o)
    return o

def ellipsoid(c, r, material, bone, group="Mini_Body", seg=18, rings=10, rot=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, location=c)
    o = bpy.context.active_object; o.scale = r
    if rot: o.rotation_euler = rot
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return _finish(o, material, bone, group)

def limb(a, b, r, material, bone, group="Mini_Body"):
    a, b = Vector(a), Vector(b)
    d = b - a; L = d.length
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, location=(a + b) / 2)
    o = bpy.context.active_object
    o.scale = (r, r, L / 2 + r * 0.55)
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return _finish(o, material, bone, group)

def rbox(c, s, material, bone, group="Mini_Body", bevel=0.03):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c)
    o = bpy.context.active_object; o.scale = s
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    md = o.modifiers.new("b", "BEVEL"); md.width = bevel; md.segments = 3
    bpy.ops.object.modifier_apply(modifier="b")
    return _finish(o, material, bone, group)

def cyl(c, r, depth, material, bone, group="Mini_Body", rot=(0, 0, 0), verts=20):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=c, rotation=rot)
    o = bpy.context.active_object
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return _finish(o, material, bone, group)

def dome(c, r, cut_z, material, bone, group):
    o = ellipsoid(c, r, material, bone, group, seg=24, rings=14)
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, cut_z - c[2]), plane_no=(0, 0, 1), clear_inner=True)
    bm.to_mesh(o.data); bm.free()
    return o


# ================================================================ v4 "mini": clean toy proportions
# a big round head (helmet ≈ a third of the height), smooth bean body with a fitted
# vest, mitts and chunky boots. Every part is placed by hand (no blanket scaling).
WHITE = mat("EyeWhite", (0.95, 0.95, 0.95, 1), 0.25)
EYE = mat("Eye", (0.012, 0.010, 0.012, 1), 0.08)
CHEEK = mat("Cheek", (0.62, 0.20, 0.15, 1))
BROW = mat("Brow", (0.06, 0.035, 0.02, 1))
MOUTH = mat("Mouth", (0.18, 0.04, 0.04, 1))
HC = 1.80                       # head centre
HR = (0.290, 0.278, 0.302)      # head radii
FY = -0.0135                    # head centre y
if STYLE in ("zombie", "brute", "fire", "armor", "scream"):
    SKIN = mat("ZSkin", (0.25, 0.42, 0.18, 1))
    UNIFORM = mat("ZShirt", (0.05, 0.20, 0.08, 1))
    PANTS = mat("ZPants", (0.20, 0.12, 0.06, 1))
    KIT = mat("ZRag", (0.30, 0.24, 0.16, 1))
    BANDAGE = mat("Bandage", (0.55, 0.50, 0.36, 1), 0.95)
    SHOE = mat("ZShoe", (0.45, 0.05, 0.04, 1), 0.7)
    STAIN = mat("ZStain", (0.02, 0.09, 0.03, 1))
    ROPE = mat("Rope", (0.33, 0.22, 0.09, 1), 0.95)
else:
    PANTS = UNIFORM

def ring(c, rx, ry, minor, material, bone, group="Mini_Body"):
    bpy.ops.mesh.primitive_torus_add(major_radius=1.0, minor_radius=minor / max(rx, ry), major_segments=36, minor_segments=10, location=c)
    o = bpy.context.active_object; o.scale = (rx, ry, max(rx, ry))
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _finish(o, material, bone, group)

def smile(c, w, material, bone, group="Mini_Body"):
    """a small curved mouth: the lower half of a thin torus facing forward."""
    bpy.ops.mesh.primitive_torus_add(major_radius=w, minor_radius=w * 0.22, major_segments=24, minor_segments=8, location=c, rotation=(math.pi / 2, 0, 0))
    o = bpy.context.active_object
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0.0), plane_no=(0, 0, 1), clear_outer=True)
    bm.to_mesh(o.data); bm.free()
    return _finish(o, material, bone, group)

def surf_y(x, z):
    """y of the head's front surface at (x, z) (so features sit on it, not inside)."""
    t = 1.0 - (x / HR[0]) ** 2 - ((z - HC) / HR[2]) ** 2
    return FY - HR[1] * math.sqrt(max(0.0, t))

def head(kind="cute", mouth=True, face=True):
    ellipsoid((0, FY, HC), HR, SKIN, "Head", seg=32, rings=18)
    for s in (1, -1):
        ellipsoid((0.283 * s, -0.005, HC - 0.02), (0.045, 0.04, 0.065), SKIN, "Head")
    cyl((0, -0.035, 1.555), 0.092, 0.12, SKIN, "Neck")
    if kind == "zombie":
        return zombie_face()
    if not face: return
    for s in (1, -1):
        x = 0.098 * s; z = HC - 0.01
        ellipsoid((x, surf_y(x, z) + 0.006, z), (0.042, 0.018, 0.058), EYE, "Head")                    # glossy eye
        ellipsoid((x + 0.014 * s, surf_y(x, z) - 0.009, z + 0.022), (0.013, 0.006, 0.013), WHITE, "Head")   # sparkle
        ellipsoid((x - 0.012 * s, surf_y(x, z) - 0.008, z - 0.024), (0.006, 0.004, 0.006), WHITE, "Head")
        xb = 0.102 * s; zb = HC + 0.078
        rbox((xb, surf_y(xb, zb) + 0.004, zb), (0.062, 0.016, 0.013), BROW, "Head", bevel=0.006)            # brow
        xc = 0.172 * s; zc = HC - 0.075
        ellipsoid((xc, surf_y(xc, zc) + 0.008, zc), (0.04, 0.012, 0.024), CHEEK, "Head")                     # cheek
    ellipsoid((0, surf_y(0, HC - 0.055) - 0.004, HC - 0.055), (0.021, 0.016, 0.017), SKIN, "Head")        # nose
    if mouth: smile((0, surf_y(0, HC - 0.112) - 0.002, HC - 0.112), 0.032, MOUTH, "Head")

def zombie_face():
    x, z = 0.10, HC + 0.005
    ellipsoid((x, surf_y(x, z) + 0.01, z), (0.062, 0.02, 0.07), WHITE, "Head")                              # big round eye
    ellipsoid((x + 0.006, surf_y(x, z) - 0.008, z - 0.008), (0.02, 0.008, 0.02), EYE, "Head")
    x2 = -0.10
    ellipsoid((x2, surf_y(x2, z) + 0.008, z - 0.01), (0.045, 0.016, 0.022), WHITE, "Head")                  # squint
    ellipsoid((x2, surf_y(x2, z) - 0.002, z - 0.012), (0.014, 0.008, 0.01), EYE, "Head")
    zm = HC - 0.12
    ellipsoid((0, surf_y(0, zm) + 0.01, zm), (0.085, 0.03, 0.055), MOUTH, "Head")                            # open mouth
    for xt in (-0.035, 0.0, 0.035):
        rbox((xt, surf_y(xt, zm + 0.035) - 0.004, zm + 0.03), (0.026, 0.012, 0.03), WHITE, "Head", bevel=0.005)
    for k in range(4):                                                                                       # stitched scar
        xs = -0.17 + k * 0.03
        rbox((xs, surf_y(xs, HC + 0.13) - 0.002, HC + 0.13), (0.008, 0.012, 0.05), BROW, "Head", bevel=0.003)
    rbox((-0.125, surf_y(-0.125, HC + 0.13) - 0.003, HC + 0.13), (0.11, 0.01, 0.008), BROW, "Head", bevel=0.003)
    PATCH = mat("ZPatch", (0.14, 0.28, 0.10, 1))
    for (px, pz, r) in ((0.17, HC - 0.06, 0.05), (-0.20, HC + 0.08, 0.04), (0.05, HC + 0.2, 0.035)):
        ellipsoid((px, surf_y(px, pz) + 0.012, pz), (r, 0.015, r * 0.8), PATCH, "Head")
    BRAIN = mat("Brain", (0.80, 0.32, 0.42, 1), 0.5)
    if STYLE in ("brute", "fire", "armor"): return  # under the helmet
    for (bx, by, bz, r) in ((0.06, 0.02, HC + 0.275, 0.085), (0.13, 0.04, HC + 0.25, 0.065), (0.02, 0.08, HC + 0.26, 0.06)):
        ellipsoid((bx, by, bz), (r, r * 0.9, r * 0.7), BRAIN, "Head")

def helmet(group, goggles=True):
    dome((0, 0.005, HC + 0.075), (0.33, 0.34, 0.30), HC + 0.055, KIT, "Head", group)
    ring((0, 0.005, HC + 0.057), 0.333, 0.343, 0.025, KIT, "Head", group)                                  # rolled rim
    if goggles:
        ring((0, 0.005, HC + 0.155), 0.312, 0.322, 0.012, BOOT, "Head", group)                             # strap
        for s in (1, -1):
            x = 0.085 * s
            cyl((x, -0.315, HC + 0.16), 0.055, 0.05, BOOT, "Head", group, rot=(math.pi / 2, 0, 0), verts=24)
            cyl((x, -0.342, HC + 0.16), 0.042, 0.012, LENS, "Head", group, rot=(math.pi / 2, 0, 0), verts=24)

def body(vest=True, backpack=True, pouches=2):
    SPINE = [(0, -0.05, 0.90), (0, -0.05, 0.98), (0, -0.045, 1.15), (0, -0.04, 1.36), (0, -0.04, 1.48)]
    o = tube(SPINE, None, UNIFORM, ell=[(0.205, 0.145), (0.215, 0.16), (0.22, 0.165), (0.212, 0.152), (0.15, 0.11)], segs=24, cap0=0.3)
    soft.append((o, [(0, -0.05, 0.894), (0, -0.045, 0.999), (0, -0.045, 1.161), (0, -0.04, 1.377), (0, -0.04, 1.511)], ["Hips", "Abdomen", "Torso", "Chest"]))
    if vest:   # fitted plate carrier: a short oval tube hugging the torso, bends with it
        o = tube([(0, -0.05, 1.07), (0, -0.045, 1.20), (0, -0.04, 1.36), (0, -0.04, 1.46)], None, KIT,
                 ell=[(0.232, 0.180), (0.240, 0.186), (0.234, 0.172), (0.20, 0.145)], segs=24)
        soft.append((o, [(0, -0.045, 0.999), (0, -0.045, 1.161), (0, -0.04, 1.377), (0, -0.04, 1.511)], ["Abdomen", "Torso", "Chest"]))
        for x in ((-0.075, 0.075) if pouches == 2 else (0.0,)):
            rbox((x, -0.225, 1.16), (0.11, 0.05, 0.10), KIT, "Torso", bevel=0.03)
        rbox((0.12, -0.212, 1.37), (0.075, 0.018, 0.045), BADGE, "Chest", bevel=0.01)
    if backpack:
        rbox((0, 0.185, 1.29), (0.30, 0.13, 0.30), KIT, "Chest", bevel=0.07)
    ring((0, -0.05, 0.935), 0.222, 0.168, 0.03, BOOT, "Hips")                                               # belt
    rbox((0.0, -0.222, 0.935), (0.07, 0.018, 0.05), BADGE, "Hips", bevel=0.012)                              # buckle

def limbs(boots=True, mitts=BOOT, pads=True, bare_arm="", bare_leg="", shoulder=None):
    SHOULDER = shoulder or KIT
    for s_ in (1, -1):
        L = "L" if s_ > 0 else "R"
        apts = [(0.0, -0.06, 1.42), (0.15 * s_, -0.06, 1.42), (0.334 * s_, -0.056, 1.432), (0.568 * s_, -0.086, 1.432)]
        o = tube([(0.13 * s_, -0.058, 1.43), (0.334 * s_, -0.056, 1.432), (0.54 * s_, -0.08, 1.432)], [0.088, 0.075, 0.068], SKIN if bare_arm == L else UNIFORM, segs=18)
        soft.append((o, apts, ["Chest", "UpperArm." + L, "LowerArm." + L]))
        # shoulder pad: rigid on the chest, hides the arm root when the arm swings across
        ellipsoid((0.165 * s_, -0.05, 1.44), (0.095, 0.115, 0.085), SHOULDER, "Chest")
        if bare_arm == L:   # torn short sleeve, bandaged forearm
            o = tube([(0.13 * s_, -0.058, 1.43), (0.37 * s_, -0.058, 1.432)], [0.098, 0.088], UNIFORM, segs=18, cap1=0.2)
            soft.append((o, apts, ["Chest", "UpperArm." + L, "LowerArm." + L]))
            for k, (xx, dz) in enumerate(((0.375, -0.02), (0.405, 0.015), (0.385, 0.03))):
                rbox((xx * s_, -0.06 - 0.03 * (k - 1), 1.432 - 0.078 + dz * 0.3), (0.035, 0.04, 0.03), UNIFORM, "UpperArm." + L, bevel=0.01)
            for xx in (0.45, 0.49):
                cyl((xx * s_, -0.068, 1.432), 0.074, 0.03, BANDAGE, "LowerArm." + L, rot=(0, math.pi / 2, 0.15 * s_), verts=20)
        ellipsoid((0.625 * s_, -0.095, 1.43), (0.088, 0.07, 0.066), mitts, "Hand." + L, seg=20, rings=12)      # mitt
        ellipsoid((0.598 * s_, -0.158, 1.422), (0.034, 0.038, 0.032), mitts, "Hand." + L)                       # thumb
        ring((0.548 * s_, -0.082, 1.432), 0.072, 0.072, 0.018, mitts, "LowerArm." + L) if False else None
        lpts = [(0.121 * s_, -0.045, 1.05), (0.121 * s_, -0.045, 0.964), (0.121 * s_, -0.087, 0.533), (0.121 * s_, -0.062, 0.023)]
        o = tube([(0.112 * s_, -0.05, 0.96), (0.121 * s_, -0.087, 0.533), (0.121 * s_, -0.07, 0.17)], [0.104, 0.09, 0.084], SKIN if bare_leg == L else PANTS, segs=18, cap0=0.5)
        soft.append((o, lpts, ["Hips", "UpperLeg." + L, "LowerLeg." + L]))
        if bare_leg == L:   # trouser leg torn off above the knee
            o = tube([(0.112 * s_, -0.05, 0.96), (0.119 * s_, -0.075, 0.66)], [0.112, 0.10], PANTS, segs=18, cap0=0.5, cap1=0.15)
            soft.append((o, lpts, ["Hips", "UpperLeg." + L, "LowerLeg." + L]))
            for k in range(4):
                a = k * math.pi / 2 + 0.4
                rbox((0.119 * s_ + math.cos(a) * 0.09, -0.075 + math.sin(a) * 0.085, 0.645 - (k % 2) * 0.025), (0.04, 0.04, 0.04), PANTS, "UpperLeg." + L, bevel=0.012)
        if pads: ellipsoid((0.121 * s_, -0.165, 0.535), (0.062, 0.022, 0.068), PANTS, "LowerLeg." + L)
        if boots:
            rbox((0.121 * s_, -0.11, 0.085), (0.19, 0.34, 0.17), BOOT, "Foot." + L, bevel=0.08)
            ring((0.121 * s_, -0.075, 0.195), 0.092, 0.092, 0.03, BOOT, "LowerLeg." + L)                       # boot cuff
        elif bare_leg == L:
            ellipsoid((0.121 * s_, -0.10, 0.06), (0.09, 0.15, 0.065), SKIN, "Foot." + L)
            for t in range(3):
                ellipsoid(((0.121 + (t - 1) * 0.04) * s_, -0.235, 0.05), (0.022, 0.025, 0.022), SKIN, "Foot." + L)   # toes
        else:   # one beaten-up sneaker
            rbox((0.121 * s_, -0.11, 0.075), (0.18, 0.32, 0.14), SHOE, "Foot." + L, bevel=0.06)
            rbox((0.121 * s_, -0.11, 0.022), (0.19, 0.33, 0.045), WHITE, "Foot." + L, bevel=0.02)
            rbox((0.121 * s_, -0.20, 0.13), (0.08, 0.10, 0.02), WHITE, "Foot." + L, bevel=0.008)

if STYLE == "soldier":
    head("cute"); body(); limbs()
    helmet("Gear_Helmet")
    ellipsoid((0.045, 0.0, HC + 0.255), (0.33, 0.33, 0.10), KIT, "Head", "Gear_Beret", seg=28, rings=10, rot=(0.0, -0.2, 0.0))
    ring((0, -0.005, HC + 0.195), 0.29, 0.28, 0.03, KIT, "Head", "Gear_Beret")
    rbox((-0.12, surf_y(-0.12, HC + 0.215) - 0.02, HC + 0.215), (0.06, 0.015, 0.07), BADGE, "Head", "Gear_Beret", 0.012)
    helmet("Gear_Mask", goggles=False)
    ellipsoid((0, -0.135, HC - 0.06), (0.25, 0.17, 0.19), VISOR, "Head", "Gear_Mask", seg=28, rings=14)
    cyl((0, -0.31, HC - 0.12), 0.07, 0.09, KIT, "Head", "Gear_Mask", rot=(math.pi / 2, 0, 0), verts=24)
    cyl((0, -0.36, HC - 0.12), 0.078, 0.025, mat("Filter", (0.25, 0.27, 0.25, 1)), "Head", "Gear_Mask", rot=(math.pi / 2, 0, 0), verts=24)
    for s in (1, -1):
        cyl((0.098 * s, -0.285, HC - 0.005), 0.052, 0.025, LENS, "Head", "Gear_Mask", rot=(math.pi / 2, 0, 0), verts=24)
elif STYLE == "swat":
    head("cute", face=False)
    # black balaclava over the head with an eye opening (skin patch), helmet with the visor flipped up
    BALA = mat("Balaclava", (0.012, 0.012, 0.014, 1), 0.9)
    ellipsoid((0, FY + 0.004, HC - 0.02), (0.296, 0.284, 0.30), BALA, "Head", "Gear_Helmet", seg=32, rings=18)
    BR = (0.268, 0.292, 0.062); BZ = HC - 0.025                                                               # eye slit (front half only)
    o = ellipsoid((0, FY - 0.002, BZ), BR, SKIN, "Head", "Gear_Helmet", seg=32, rings=12)
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, -0.10 - (FY - 0.002), 0), plane_no=(0, 1, 0), clear_outer=True)
    bm.to_mesh(o.data); bm.free()
    def slit_y(x): return FY - 0.002 - BR[1] * math.sqrt(max(0.0, 1 - (x / BR[0]) ** 2))
    for s in (1, -1):
        x = 0.092 * s
        ellipsoid((x, slit_y(x) + 0.004, BZ), (0.036, 0.014, 0.042), EYE, "Head", "Gear_Helmet")
        ellipsoid((x + 0.012 * s, slit_y(x) - 0.009, BZ + 0.016), (0.011, 0.005, 0.011), WHITE, "Head", "Gear_Helmet")
        xb = 0.10 * s
        rbox((xb, slit_y(xb) + 0.002, BZ + 0.05), (0.06, 0.014, 0.012), BROW, "Head", "Gear_Helmet", bevel=0.005)
    dome((0, 0.0, HC + 0.08), (0.34, 0.35, 0.31), HC + 0.06, KIT, "Head", "Gear_Helmet")
    ring((0, 0.0, HC + 0.062), 0.343, 0.353, 0.026, KIT, "Head", "Gear_Helmet")
    VIS = mat("Visor2", (0.04, 0.06, 0.08, 1), 0.05)
    ellipsoid((0, -0.19, HC + 0.27), (0.25, 0.09, 0.06), VIS, "Head", "Gear_Helmet", seg=28, rings=10, rot=(-0.55, 0, 0))   # visor up
    body(vest=True, backpack=False, pouches=1)
    rbox((0, 0.137, 1.22), (0.17, 0.012, 0.05), WHITE, "Torso", bevel=0.008)                                   # SWAT band (back)
    rbox((-0.12, -0.212, 1.37), (0.06, 0.03, 0.08), KIT, "Chest", bevel=0.015)                                  # radio
    limbs()
elif STYLE == "brute":
    # 철근 거한 (boss): hulking site worker - small head sunk under a shoulder hump, hard hat, hi-vis vest,
    # one huge bare fist, the other forearm cased in a concrete block with rebar; spine torn open on the back (weak point)
    VEST = mat("BVest", (0.95, 0.30, 0.03, 1), 0.6); REFL = mat("BReflect", (0.75, 0.78, 0.75, 1), 0.25)
    SHIRT = mat("BShirt", (0.20, 0.20, 0.19, 1)); JEANS = mat("BJeans", (0.06, 0.10, 0.20, 1)); WBOOT = mat("BBoot", (0.16, 0.08, 0.03, 1), 0.7)
    HAT = mat("BHat", (0.95, 0.58, 0.02, 1), 0.35); CONC = mat("BConcrete", (0.38, 0.36, 0.33, 1), 0.95); REBAR = mat("BRebar", (0.22, 0.08, 0.03, 1), 0.6)
    BONE = mat("BBone", (0.78, 0.72, 0.55, 1), 0.5); WOUND = mat("BWound", (0.32, 0.02, 0.03, 1), 0.4)
    WEAK = mat("BWeak", (1.0, 0.25, 0.08, 1), 0.4)
    WEAK.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1.0, 0.3, 0.08, 1)
    WEAK.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 3.0
    HC = 1.70; HR = (0.235, 0.225, 0.235); FY = -0.07          # smaller head, sunk and pushed forward
    head("zombie")
    SP = [(0, -0.05, 0.894), (0, -0.045, 0.999), (0, -0.045, 1.161), (0, -0.04, 1.377), (0, -0.04, 1.511)]
    o = tube([(0, -0.03, 0.88), (0, -0.02, 0.98), (0, -0.0, 1.15), (0, 0.01, 1.34), (0, 0.02, 1.5)], None, SHIRT,
             ell=[(0.25, 0.19), (0.30, 0.23), (0.33, 0.26), (0.34, 0.26), (0.24, 0.18)], segs=28, cap0=0.3)
    soft.append((o, SP, ["Hips", "Abdomen", "Torso", "Chest"]))
    o = tube([(0, -0.02, 1.0), (0, -0.0, 1.15), (0, 0.01, 1.34), (0, 0.02, 1.47)], None, VEST,
             ell=[(0.315, 0.245), (0.345, 0.272), (0.355, 0.272), (0.30, 0.22)], segs=28)
    soft.append((o, SP[1:], ["Abdomen", "Torso", "Chest"]))
    for (z, bn, rx, ry) in ((1.13, "Torso", 0.347, 0.274), (1.30, "Chest", 0.357, 0.276)):
        ring((0, 0.0, z), rx, ry, 0.028, REFL, bn)                                                           # reflective bands
    ellipsoid((0, 0.06, 1.52), (0.38, 0.27, 0.17), SHIRT, "Chest", seg=28, rings=14)                        # shoulder hump (head sits in front)
    ellipsoid((0, 0.05, 1.50), (0.36, 0.25, 0.14), VEST, "Chest", seg=28, rings=14)
    ring((0, -0.02, 0.93), 0.265, 0.205, 0.03, mat("BBelt", (0.08, 0.05, 0.03, 1)), "Hips")
    rbox((0, -0.235, 0.93), (0.08, 0.02, 0.06), BADGE, "Hips", bevel=0.012)
    o = tube([(0, -0.03, 0.86), (0, -0.03, 0.95)], None, JEANS, ell=[(0.25, 0.19), (0.26, 0.2)], segs=24, cap0=0.3, cap1=0.2)
    soft.append((o, [(0, -0.05, 0.85), (0, -0.05, 0.98)], ["Hips"]))
    # hard hat: dome + brim + ridge, a crack
    dome((0, FY + 0.01, HC + 0.07), (0.27, 0.275, 0.22), HC + 0.04, HAT, "Head", "Mini_Body")
    ring((0, FY - 0.01, HC + 0.045), 0.29, 0.30, 0.022, HAT, "Head")
    rbox((0, FY + 0.01, HC + 0.24), (0.05, 0.42, 0.06), HAT, "Head", bevel=0.02)
    rbox((0.09, FY - 0.26, HC + 0.15), (0.012, 0.01, 0.08), BROW, "Head", bevel=0.002)
    # back: vest + shirt torn open over the spine, glowing vertebrae = the weak point
    ellipsoid((0, 0.255, 1.25), (0.13, 0.04, 0.22), WOUND, "Torso", seg=20, rings=12)
    for k in range(5):
        z = 1.06 + k * 0.085
        ellipsoid((0, 0.285, z), (0.06, 0.03, 0.03), BONE, "Torso" if z < 1.3 else "Chest")
    ellipsoid((0, 0.275, 1.25), (0.05, 0.02, 0.15), WEAK, "Torso")
    for (x, z, r) in ((0.16, 1.18, 0.4), (-0.15, 1.33, -0.5)):                                                 # torn flaps
        rbox((x, 0.27, z), (0.09, 0.02, 0.05), VEST, "Torso", bevel=0.01)
    for s_ in (1, -1):
        L = "L" if s_ > 0 else "R"
        apts = [(0.0, -0.06, 1.42), (0.15 * s_, -0.06, 1.42), (0.334 * s_, -0.056, 1.432), (0.568 * s_, -0.086, 1.432)]
        o = tube([(0.14 * s_, -0.04, 1.43), (0.334 * s_, -0.056, 1.432), (0.56 * s_, -0.08, 1.432)], [0.18, 0.15, 0.15], SKIN, segs=20)
        soft.append((o, apts, ["Chest", "UpperArm." + L, "LowerArm." + L]))
        o = tube([(0.14 * s_, -0.04, 1.43), (0.31 * s_, -0.05, 1.432)], [0.2, 0.175], SHIRT, segs=20, cap1=0.25)   # short sleeve
        soft.append((o, apts, ["Chest", "UpperArm." + L, "LowerArm." + L]))
        ellipsoid((0.25 * s_, -0.05, 1.48), (0.15, 0.15, 0.13), SHIRT, "Chest")                                  # deltoid under the sleeve
        ellipsoid((0.46 * s_, -0.09, 1.432), (0.12, 0.155, 0.165), SKIN, "LowerArm." + L)                           # big forearm
        lpts = [(0.121 * s_, -0.045, 1.05), (0.121 * s_, -0.045, 0.964), (0.121 * s_, -0.087, 0.533), (0.121 * s_, -0.062, 0.023)]
        o = tube([(0.13 * s_, -0.04, 0.96), (0.13 * s_, -0.087, 0.533), (0.125 * s_, -0.07, 0.19)], [0.16, 0.145, 0.14], JEANS, segs=20, cap0=0.5)
        soft.append((o, lpts, ["Hips", "UpperLeg." + L, "LowerLeg." + L]))
        rbox((0.13 * s_, -0.12, 0.09), (0.23, 0.38, 0.18), WBOOT, "Foot." + L, bevel=0.08)
        ring((0.13 * s_, -0.075, 0.2), 0.11, 0.11, 0.03, WBOOT, "LowerLeg." + L)
        rbox((0.13 * s_, -0.22, 0.03), (0.24, 0.16, 0.05), mat("BSole", (0.05, 0.04, 0.03, 1)), "Foot." + L, bevel=0.02)
    # right (-x): huge bare fist with knuckles
    ellipsoid((-0.67, -0.10, 1.43), (0.16, 0.15, 0.15), SKIN, "Hand.R", seg=22, rings=14)
    for k in range(4): ellipsoid((-0.79, -0.19 + k * 0.06, 1.47 - k * 0.012), (0.04, 0.03, 0.035), mat("ZPatch", (0.14, 0.28, 0.10, 1)), "Hand.R")
    ellipsoid((-0.62, -0.21, 1.40), (0.045, 0.05, 0.04), SKIN, "Hand.R")
    # left (+x): concrete block cast over the fist, rebar sticking out
    rbox((0.68, -0.10, 1.43), (0.34, 0.32, 0.34), CONC, "Hand.L", bevel=0.05)
    for (dx, dy, dz) in ((0.1, -0.12, 0.13), (-0.12, 0.1, -0.12), (0.14, 0.12, -0.1)):
        ellipsoid((0.68 + dx, -0.10 + dy, 1.43 + dz), (0.08, 0.07, 0.07), CONC, "Hand.L")
    for (dz, dy, rx, rz, L_) in ((0.08, -0.05, 0.6, 0.3, 0.5), (-0.06, 0.05, -0.5, -0.5, 0.45), (0.0, -0.08, 1.2, 0.9, 0.42), (0.1, 0.08, 0.2, 1.3, 0.5)):
        cyl((0.72, -0.10 + dy, 1.43 + dz), 0.016, L_, REBAR, "Hand.L", rot=(rx, 0.4, rz), verts=8)
    for (px, pz, r) in ((0.40, 1.47, 0.04), (-0.47, 1.40, 0.035)):
        ellipsoid((px, -0.17, pz), (r, 0.015, r * 0.8), mat("ZPatch2", (0.14, 0.28, 0.10, 1)), "LowerArm.L" if px > 0 else "LowerArm.R")
elif STYLE in ("fire", "armor", "scream"):
    def emit(m, c, k):
        b_ = m.node_tree.nodes["Principled BSDF"]; b_.inputs["Emission Color"].default_value = c; b_.inputs["Emission Strength"].default_value = k; return m
    SP = [(0, -0.05, 0.894), (0, -0.045, 0.999), (0, -0.045, 1.161), (0, -0.04, 1.377), (0, -0.04, 1.511)]
    def torso(m, ell, z=(0.88, 0.98, 1.15, 1.34, 1.5)):
        o = tube([(0, -0.04, z[0]), (0, -0.04, z[1]), (0, -0.035, z[2]), (0, -0.03, z[3]), (0, -0.03, z[4])], None, m, ell=ell, segs=28, cap0=0.3)
        soft.append((o, SP, ["Hips", "Abdomen", "Torso", "Chest"]))
    def arms(sleeve, skin_from, radii, hand_m, hand_r=0.09, sleeve_r=None):
        for s_ in (1, -1):
            L = "L" if s_ > 0 else "R"
            apts = [(0.0, -0.06, 1.42), (0.15 * s_, -0.06, 1.42), (0.334 * s_, -0.056, 1.432), (0.568 * s_, -0.086, 1.432)]
            o = tube([(0.13 * s_, -0.05, 1.43), (0.334 * s_, -0.056, 1.432), (0.55 * s_, -0.08, 1.432)], radii, SKIN, segs=18)
            soft.append((o, apts, ["Chest", "UpperArm." + L, "LowerArm." + L]))
            if sleeve is not None:
                o = tube([(0.13 * s_, -0.05, 1.43), (skin_from * s_, -0.07, 1.432)], sleeve_r or [r + 0.025 for r in radii[:2]], sleeve, segs=18, cap1=0.25)
                soft.append((o, apts, ["Chest", "UpperArm." + L, "LowerArm." + L]))
            ellipsoid((0.625 * s_, -0.095, 1.43), (hand_r, hand_r * 0.8, hand_r * 0.75), hand_m, "Hand." + L, seg=18, rings=10)
            ellipsoid((0.598 * s_, -0.158, 1.422), (0.036, 0.04, 0.034), hand_m, "Hand." + L)
    def legs(m, radii, boot_m, boot=(0.2, 0.36, 0.17)):
        for s_ in (1, -1):
            L = "L" if s_ > 0 else "R"
            lpts = [(0.121 * s_, -0.045, 1.05), (0.121 * s_, -0.045, 0.964), (0.121 * s_, -0.087, 0.533), (0.121 * s_, -0.062, 0.023)]
            o = tube([(0.121 * s_, -0.045, 0.96), (0.121 * s_, -0.087, 0.533), (0.121 * s_, -0.07, 0.18)], radii, m, segs=18, cap0=0.5)
            soft.append((o, lpts, ["Hips", "UpperLeg." + L, "LowerLeg." + L]))
            if boot_m is not None:
                rbox((0.121 * s_, -0.11, 0.085), boot, boot_m, "Foot." + L, bevel=0.07)
                ring((0.121 * s_, -0.075, 0.2), radii[2] + 0.012, radii[2] + 0.012, 0.028, boot_m, "LowerLeg." + L)
    if STYLE == "fire":
        # 소방관 좀비: turnout coat with yellow / silver bands, red helmet (long back brim, badge), respirator,
        # twin O2 tanks on the back (valve = weak point), hose to the nozzle in the right hand
        COAT = mat("FCoat", (0.40, 0.30, 0.13, 1), 0.85); BAND = mat("FBand", (0.85, 0.65, 0.02, 1), 0.5); REFL = mat("BReflect", (0.75, 0.78, 0.75, 1), 0.25)
        HELM = mat("FHelm", (0.55, 0.03, 0.02, 1), 0.3); TANK = mat("FTank", (0.60, 0.03, 0.02, 1), 0.35); STEEL = mat("FSteel", (0.55, 0.56, 0.58, 1), 0.3)
        GLOVE = mat("FGlove", (0.05, 0.05, 0.05, 1), 0.7); MASK = mat("FMask", (0.06, 0.07, 0.08, 1), 0.5)
        VALVE = emit(mat("FValve", (1.0, 0.45, 0.05, 1), 0.3), (1.0, 0.5, 0.05, 1), 4.0)
        head("zombie")
        torso(COAT, [(0.25, 0.19), (0.27, 0.21), (0.27, 0.205), (0.255, 0.19), (0.17, 0.13)])
        o = tube([(0, -0.04, 0.72), (0, -0.04, 0.92)], None, COAT, ell=[(0.30, 0.235), (0.265, 0.2)], segs=24, cap0=0.05, cap1=0.2)   # coat skirt
        soft.append((o, [(0, -0.05, 0.6), (0, -0.05, 0.98)], ["Hips"]))
        for (z, bn, rx, ry) in ((0.78, "Hips", 0.302, 0.238), (1.12, "Torso", 0.274, 0.21), (1.3, "Chest", 0.262, 0.198)):
            ring((0, -0.04, z), rx, ry, 0.026, BAND, bn)
            ring((0, -0.04, z), rx + 0.004, ry + 0.004, 0.011, REFL, bn)
        rbox((0, -0.255, 1.2), (0.04, 0.03, 0.5), mat("FClasp", (0.2, 0.2, 0.2, 1)), "Torso", bevel=0.01)     # coat closure
        arms(COAT, 0.56, [0.1, 0.09, 0.088], GLOVE, 0.095, [0.11, 0.1])
        for s_ in (1, -1): cyl((0.45 * s_, -0.075, 1.432), 0.104, 0.05, BAND, "LowerArm." + ("L" if s_ > 0 else "R"), rot=(0, math.pi / 2, 0), verts=20)
        legs(COAT, [0.11, 0.1, 0.095], GLOVE, (0.2, 0.36, 0.2))
        for s_ in (1, -1): ring((0.121 * s_, -0.08, 0.42), 0.1, 0.1, 0.022, BAND, "LowerLeg." + ("L" if s_ > 0 else "R"))
        # helmet: dome + long back brim (a squashed disc shifted back) + badge; respirator under the chin
        dome((0, 0.0, HC + 0.06), (0.33, 0.35, 0.29), HC + 0.04, HELM, "Head", "Mini_Body")
        ellipsoid((0, 0.06, HC + 0.045), (0.40, 0.46, 0.025), HELM, "Head", seg=32, rings=8)
        rbox((0, -0.33, HC + 0.17), (0.12, 0.03, 0.14), mat("FBadge", (0.85, 0.6, 0.15, 1), 0.3), "Head", bevel=0.02)
        ellipsoid((0, -0.22, HC - 0.2), (0.12, 0.08, 0.08), MASK, "Head")
        cyl((0, -0.3, HC - 0.21), 0.05, 0.06, MASK, "Head", rot=(math.pi / 2, 0, 0), verts=16)
        # O2 tanks + harness + valve
        for s_ in (1, -1):
            cyl((0.09 * s_, 0.24, 1.22), 0.085, 0.5, TANK, "Torso", verts=20)
            ellipsoid((0.09 * s_, 0.24, 1.47), (0.085, 0.085, 0.05), TANK, "Chest")
            ellipsoid((0.09 * s_, 0.24, 0.97), (0.085, 0.085, 0.04), TANK, "Torso")
            rbox((0.13 * s_, -0.06, 1.28), (0.05, 0.5, 0.05), GLOVE, "Torso", bevel=0.015)        # harness straps
        cyl((0.09, 0.24, 1.53), 0.03, 0.06, STEEL, "Chest", verts=12)
        cyl((0.09, 0.24, 1.575), 0.045, 0.03, VALVE, "Chest", verts=16)
        # hose: tank -> hip -> right hand, nozzle
        HOSE = mat("FHose", (0.07, 0.07, 0.07, 1), 0.6)
        o = tube([(-0.09, 0.24, 1.0), (-0.2, 0.18, 0.92), (-0.28, 0.0, 1.0)], [0.03, 0.03, 0.03], HOSE, segs=10)
        soft.append((o, [(0, -0.045, 0.999), (0, -0.045, 1.161)], ["Torso"]))
        cyl((-0.66, -0.1, 1.43), 0.035, 0.32, STEEL, "Hand.R", rot=(0, math.pi / 2, 0), verts=12)
        cyl((-0.84, -0.1, 1.43), 0.05, 0.06, mat("FNozzle", (0.2, 0.2, 0.2, 1)), "Hand.R", rot=(0, math.pi / 2, 0), verts=14)
    elif STYLE == "armor":
        # 검문소 군인: olive fatigues, heavy plate carrier, pauldrons, helmet + goggles (one red eye), knee pads,
        # grenades on the belt (the riot shield is a separate node in game: ArmorBoss)
        OLIVE = mat("AOlive", (0.14, 0.16, 0.07, 1), 0.85); PLATE = mat("APlate", (0.07, 0.08, 0.05, 1), 0.5)
        HELM = mat("AHelm", (0.11, 0.13, 0.06, 1), 0.6); GOG = mat("AGoggle", (0.05, 0.3, 0.33, 1), 0.1); DARK = mat("ADark", (0.02, 0.02, 0.025, 1), 0.5)
        SHIELD = mat("AShield", (0.33, 0.45, 0.52, 1), 0.15); NADE = mat("ANade", (0.09, 0.12, 0.05, 1), 0.5)
        RED = emit(mat("ARedEye", (1.0, 0.1, 0.05, 1), 0.3), (1.0, 0.1, 0.05, 1), 5.0)
        head("zombie")
        torso(OLIVE, [(0.22, 0.165), (0.235, 0.175), (0.24, 0.18), (0.235, 0.17), (0.17, 0.12)])
        o = tube([(0, -0.04, 1.0), (0, -0.035, 1.16), (0, -0.03, 1.34), (0, -0.03, 1.47)], None, PLATE, ell=[(0.27, 0.21), (0.29, 0.235), (0.29, 0.235), (0.24, 0.19)], segs=8)
        soft.append((o, SP[1:], ["Abdomen", "Torso", "Chest"]))
        for (y, bn) in ((-0.27, "Torso"), (0.2, "Torso")): rbox((0, y, 1.22), (0.36, 0.06, 0.4), PLATE, bn, bevel=0.04)
        for s_ in (1, -1):
            rbox((0.24 * s_, -0.04, 1.5), (0.2, 0.3, 0.1), PLATE, "Chest", bevel=0.04)                            # pauldrons
            ellipsoid((0.3 * s_, -0.04, 1.47), (0.1, 0.15, 0.08), PLATE, "UpperArm." + ("L" if s_ > 0 else "R"))
        for k in range(4): cyl((-0.15 + k * 0.1, -0.29, 0.98), 0.04, 0.08, NADE, "Hips", verts=12)
        ring((0, -0.04, 0.95), 0.245, 0.19, 0.03, DARK, "Hips")
        arms(OLIVE, 0.5, [0.095, 0.085, 0.08], OLIVE, 0.09, [0.11, 0.1])
        legs(OLIVE, [0.11, 0.1, 0.095], mat("ABoot", (0.05, 0.04, 0.03, 1)), (0.2, 0.35, 0.18))
        for s_ in (1, -1): rbox((0.121 * s_, -0.19, 0.53), (0.13, 0.07, 0.15), PLATE, "LowerLeg." + ("L" if s_ > 0 else "R"), bevel=0.035)
        dome((0, 0.005, HC + 0.07), (0.34, 0.35, 0.3), HC + 0.04, HELM, "Head", "Mini_Body")
        ring((0, 0.005, HC + 0.045), 0.35, 0.36, 0.03, HELM, "Head")
        ring((0, 0.005, HC + 0.15), 0.322, 0.332, 0.014, DARK, "Head")
        for s_ in (1, -1):
            cyl((0.09 * s_, -0.32, HC + 0.155), 0.06, 0.05, DARK, "Head", rot=(math.pi / 2, 0, 0), verts=20)
            cyl((0.09 * s_, -0.346, HC + 0.155), 0.047, 0.012, GOG, "Head", rot=(math.pi / 2, 0, 0), verts=20)
        ellipsoid((0.10, surf_y(0.10, HC + 0.005) - 0.003, HC + 0.005), (0.03, 0.012, 0.03), RED, "Head")
    else:
        # 비명꾼: tall gaunt patient - hospital gown, pale grey-green skin, thin long limbs, jaw dropped open over a glowing throat
        PALE = mat("SPale", (0.32, 0.42, 0.28, 1), 0.6); GOWN = mat("SGown", (0.32, 0.5, 0.6, 1), 0.85); GOWND = mat("SGownD", (0.2, 0.33, 0.42, 1), 0.85)
        SKIN = PALE
        THROAT = emit(mat("SThroat", (1.0, 0.35, 0.25, 1), 0.4), (1.0, 0.3, 0.2, 1), 4.0)
        MOUTH2 = mat("SMouth", (0.12, 0.01, 0.02, 1), 0.5)
        ellipsoid((0, FY - 0.03, HC + 0.01), (HR[0] * 0.85, HR[1] * 0.95, HR[2] * 1.08), SKIN, "Head", seg=32, rings=18)    # narrow long skull
        cyl((0, -0.035, 1.555), 0.07, 0.14, SKIN, "Neck")
        zm = HC - 0.1
        ellipsoid((0, surf_y(0, zm) - 0.01, zm), (0.13, 0.05, 0.16), MOUTH2, "Head", seg=24, rings=12)               # gaping mouth
        ellipsoid((0, surf_y(0, zm) + 0.015, zm - 0.01), (0.08, 0.03, 0.1), THROAT, "Head")
        ellipsoid((0, surf_y(0, zm - 0.2) - 0.02, zm - 0.2), (0.15, 0.1, 0.07), SKIN, "Head")                          # dropped jaw
        for k in range(6):
            xt = -0.1 + k * 0.04
            rbox((xt, surf_y(xt, zm + 0.13) - 0.03, zm + 0.13), (0.022, 0.02, 0.05), WHITE, "Head", bevel=0.004)
            rbox((xt, surf_y(xt, zm - 0.14) - 0.035, zm - 0.14), (0.022, 0.02, 0.045), WHITE, "Head", bevel=0.004)
        for (x, r) in ((0.1, 0.05), (-0.1, 0.038)):
            ellipsoid((x, surf_y(x, HC + 0.1) + 0.006, HC + 0.1), (r, 0.018, r), WHITE, "Head")
            ellipsoid((x, surf_y(x, HC + 0.1) - 0.006, HC + 0.1), (r * 0.35, 0.01, r * 0.35), EYE, "Head")
        for k in range(6):
            cyl((-0.1 + k * 0.04, FY + 0.02 * k, HC + 0.29), 0.006, 0.16, BROW, "Head", rot=(0.5 + 0.12 * k, (k - 2.5) * 0.2, 0), verts=5)
        torso(GOWN, [(0.19, 0.14), (0.18, 0.135), (0.175, 0.13), (0.18, 0.13), (0.14, 0.1)])
        o = tube([(0, -0.04, 0.66), (0, -0.04, 0.92)], None, GOWN, ell=[(0.24, 0.19), (0.2, 0.15)], segs=24, cap0=0.05, cap1=0.2)    # gown skirt
        soft.append((o, [(0, -0.05, 0.6), (0, -0.05, 0.98)], ["Hips"]))
        for k in range(8):
            a_ = k * math.pi / 4
            rbox((math.cos(a_) * 0.22, -0.04 + math.sin(a_) * 0.17, 0.64 - (k % 2) * 0.04), (0.08, 0.06, 0.1), GOWND, "Hips", bevel=0.02)
        rbox((0, 0.13, 1.2), (0.02, 0.02, 0.5), GOWND, "Torso", bevel=0.003)                                         # gown ties at the back
        arms(GOWN, 0.27, [0.06, 0.05, 0.045], PALE, 0.06, [0.085, 0.075])
        for s_ in (1, -1):                                                                                         # long thin fingers
            for k in range(4):
                cyl(((0.70 + 0.03 * (k % 2)) * s_, -0.13 + k * 0.03, 1.42 - 0.008 * k), 0.012, 0.16, PALE, "Hand." + ("L" if s_ > 0 else "R"), rot=(0, math.pi / 2, 0), verts=6)
            ellipsoid((0.34 * s_, -0.056, 1.432), (0.05, 0.05, 0.05), PALE, "LowerArm." + ("L" if s_ > 0 else "R"))  # bony elbow
        rbox((-0.5, -0.08, 1.432), (0.04, 0.1, 0.1), WHITE, "LowerArm.R", bevel=0.01)                                # wristband
        legs(PALE, [0.07, 0.06, 0.055], None)
        for s_ in (1, -1):
            L = "L" if s_ > 0 else "R"
            ellipsoid((0.121 * s_, -0.095, 0.533), (0.07, 0.07, 0.07), PALE, "LowerLeg." + L)
            ellipsoid((0.121 * s_, -0.1, 0.05), (0.08, 0.15, 0.05), PALE, "Foot." + L)
else:
    head("zombie")
    body(vest=False, backpack=False)
    for k in range(6):   # ragged shirt hem
        rbox((-0.19 + k * 0.076, -0.17 + abs(k - 2.5) * 0.004, 0.865 - (k % 2) * 0.02), (0.07, 0.05, 0.07), UNIFORM, "Hips", bevel=0.015)
    o = tube([(0, -0.05, 0.875), (0, -0.05, 0.955)], None, PANTS, ell=[(0.205, 0.147), (0.214, 0.158)], segs=24, cap0=0.3, cap1=0.2)   # trouser seat
    soft.append((o, [(0, -0.05, 0.85), (0, -0.05, 0.98)], ["Hips"]))
    # torn hole with ribs showing
    ellipsoid((0.09, -0.198, 1.17), (0.065, 0.02, 0.055), mat("ZDark", (0.10, 0.20, 0.07, 1)), "Torso")
    for k in range(3):
        rbox((0.09, -0.214, 1.135 + k * 0.032), (0.085 - abs(k - 1) * 0.02, 0.012, 0.012), WHITE, "Torso", bevel=0.005)
    for (sx, sz, r) in ((-0.10, 1.05, 0.05), (-0.04, 1.27, 0.035), (0.15, 1.03, 0.03)):                     # stains
        ellipsoid((sx, -0.05 - 0.163 * math.sqrt(max(0.0, 1 - (sx / 0.218) ** 2)) - 0.004, sz), (r, 0.01, r * 0.8), STAIN, "Torso")
    ring((0, -0.045, 1.49), 0.155, 0.12, 0.028, UNIFORM, "Chest")                                               # stretched collar
    ring((0, -0.05, 0.94), 0.222, 0.168, 0.018, ROPE, "Hips")                                                   # rope belt
    rbox((-0.13, -0.215, 0.925), (0.035, 0.03, 0.06), ROPE, "Hips", bevel=0.012)                                # knot
    for (px, pz, r) in ((0.30, 1.505, 0.035), (-0.50, 1.497, 0.03)):                                              # rot patches on arms
        ellipsoid((px, -0.07, pz), (r, r * 0.8, 0.014), mat("ZPatch2", (0.14, 0.28, 0.10, 1)), "UpperArm.L" if px > 0 else "LowerArm.R")
    limbs(boots=False, mitts=SKIN, pads=False, bare_arm="L", bare_leg="R", shoulder=UNIFORM)

for o, pts, bones in soft:
    chain_weights(o, pts, bones)

# ---- join per group, skin to the armature ----
made = []
for name, objs in parts.items():
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name; o.data.name = name
    mw = o.matrix_world.copy()
    o.parent = arm
    o.matrix_world = mw                       # keep the world placement under the armature
    md = o.modifiers.new("Armature", "ARMATURE"); md.object = arm
    made.append(o)
bpy.ops.object.select_all(action="DESELECT")
arm.select_set(True)
for o in made: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_skins=True,
    export_animations=False, export_materials="EXPORT", export_cameras=False, export_lights=False)
print("mini", [(o.name, len(o.data.vertices)) for o in made], "arm", arm.matrix_world.to_scale(), arm.parent.name if arm.parent else "-")

