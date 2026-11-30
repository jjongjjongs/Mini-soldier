# 제작 · 맵 theme sets (mockup v2): military base, industrial, harbour, rural, lights for night, terrain, a ladder.
# Same helpers as the ruined-downtown builders. Our own models (ideas only taken from other games' editors).
#   blender -b --python tools/blender/mapkit_themes.py -- render [ids]     -> /tmp/themes/<id>.png
import bpy, math, os, random, re, sys
from mathutils import Vector as V, Matrix, Euler

CAM = {}; NIGHT = set(); EXTRA = {}; NOGROUND = set()
def define(g):
    box, cyl, sph, mat, L3 = g["box"], g["cyl"], g["sph"], g["mat"], g["L3"]
    CONC, CONC2, GLASS, YEL, RUST, BLK = g["CONC"], g["CONC2"], g["GLASS"], g["YELLOW"], g["RUST"], g["BLK"]
    TYRE, SAND = g["TYRE"], g["SAND"]
    # ------------------------------------------------------------ materials: painted metal keeps a light grime only
    STEEL = mat("steel_t", (0.52, 0.53, 0.55), 0.4, 0.75, grime=0.12, scale=6)
    DSTEEL = mat("dsteel", (0.22, 0.23, 0.24), 0.5, 0.6, grime=0.12, scale=6)
    WHITE = mat("paintw", (0.86, 0.86, 0.83), 0.45, 0.1, grime=0.1, scale=2)
    OLIVE = mat("olive_t", (0.28, 0.31, 0.19), 0.6, 0.1, grime=0.15, scale=3); OLIVE2 = mat("olive2", (0.22, 0.25, 0.15), 0.6, 0.1, grime=0.15, scale=3)
    TAN = mat("tan_t", (0.55, 0.48, 0.34), 0.7, grime=0.15)
    CYEL = mat("cyel", (0.92, 0.7, 0.08), 0.45, 0.2, grime=0.12, scale=4); BLUE = mat("indblue", (0.17, 0.32, 0.58), 0.45, 0.3, grime=0.1)
    ORANGE = mat("indorange", (0.88, 0.42, 0.1), 0.45, 0.2, grime=0.1); GREY = mat("pipeg", (0.6, 0.62, 0.62), 0.45, 0.5, grime=0.1)
    RED = mat("redp", (0.7, 0.1, 0.08), 0.5, grime=0.12); TANKW = mat("tankw", (0.88, 0.88, 0.86), 0.4, 0.2, grime=0.06, scale=1)
    TRAC = mat("tractor", (0.16, 0.45, 0.18), 0.35, 0.2, grime=0.08); HULL = mat("hull", (0.9, 0.9, 0.88), 0.3, 0.1, grime=0.06, scale=1)
    HULL2 = mat("hull2", (0.12, 0.26, 0.5), 0.35, 0.1, grime=0.06); RUBR = mat("rubber", (0.06, 0.06, 0.06), 0.9, grime=0)
    ROPE = mat("rope", (0.72, 0.62, 0.42), 0.9, grime=0.25, scale=20); EMB = mat("emb", (1.0, 0.35, 0.08), emit=8.0, grime=0)
    def node_mat(n, rgb_a, rgb_b, rough, vec_scale=(1, 1, 1), scale=4.0, kind="noise", by_z=None, alpha=1.0, bump=0.2):
        """two-colour procedural: noise / wave (planks) / mixed by height (grass cap)"""
        if n in g["MATS"]: return g["MATS"][n]
        m = bpy.data.materials.new(n); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]
        b.inputs["Roughness"].default_value = rough
        tc = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = vec_scale
        nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
        if kind == "wave":
            tx = nt.nodes.new("ShaderNodeTexWave"); tx.inputs["Scale"].default_value = scale; tx.inputs["Distortion"].default_value = 3.0
            tx.inputs["Detail"].default_value = 4.0; tx.bands_direction = "X"
        else:
            tx = nt.nodes.new("ShaderNodeTexNoise"); tx.inputs["Scale"].default_value = scale; tx.inputs["Detail"].default_value = 8.0
        nt.links.new(mp.outputs["Vector"], tx.inputs["Vector"])
        fac = tx.outputs["Fac"]
        if by_z:                                                                              # grass on top, dirt on the slopes
            sp = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(tc.outputs["Object"], sp.inputs[0])
            ad = nt.nodes.new("ShaderNodeMath"); ad.operation = "MULTIPLY_ADD"; ad.inputs[1].default_value = 0.35
            nt.links.new(tx.outputs["Fac"], ad.inputs[0]); nt.links.new(sp.outputs["Z"], ad.inputs[2])
            mr = nt.nodes.new("ShaderNodeMapRange"); mr.inputs[1].default_value = by_z[0]; mr.inputs[2].default_value = by_z[1]
            nt.links.new(ad.outputs[0], mr.inputs[0]); fac = mr.outputs[0]
        cr = nt.nodes.new("ShaderNodeValToRGB"); cr.color_ramp.elements[0].color = L3(rgb_a); cr.color_ramp.elements[1].color = L3(rgb_b)
        if not by_z: cr.color_ramp.elements[0].position = 0.3; cr.color_ramp.elements[1].position = 0.7
        nt.links.new(fac, cr.inputs["Fac"]); nt.links.new(cr.outputs["Color"], b.inputs["Base Color"])
        bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump
        nt.links.new(tx.outputs["Fac"], bp.inputs["Height"]); nt.links.new(bp.outputs["Normal"], b.inputs["Normal"])
        if alpha < 1.0: b.inputs["Alpha"].default_value = alpha; m.blend_method = "BLEND"; m.shadow_method = "NONE"
        g["MATS"][n] = m; return m
    PLANK = node_mat("plank_w", (0.34, 0.24, 0.15), (0.55, 0.41, 0.26), 0.85, (1, 1, 1), 6, "wave")
    PLANKD = node_mat("plank_d", (0.25, 0.18, 0.12), (0.4, 0.3, 0.2), 0.9, (1, 1, 1), 6, "wave")
    BARNR = node_mat("barnred", (0.38, 0.09, 0.07), (0.6, 0.17, 0.12), 0.85, (1, 1, 1), 5, "wave")
    ROOF = node_mat("roofm", (0.22, 0.23, 0.25), (0.35, 0.36, 0.38), 0.55, (1, 1, 1), 9, "wave", bump=0.4)
    HAY = node_mat("hay", (0.62, 0.48, 0.2), (0.88, 0.74, 0.38), 0.95, (1, 1, 14), 5, bump=0.5)
    HAYR = node_mat("hayr", (0.6, 0.47, 0.2), (0.86, 0.72, 0.37), 0.95, (14, 14, 1), 5, bump=0.5)
    CAMO = node_mat("camo", (0.2, 0.25, 0.13), (0.45, 0.42, 0.28), 0.95, (1, 1, 1), 1.4, bump=0.1)
    TERR = node_mat("terr", (0.42, 0.32, 0.22), (0.3, 0.42, 0.17), 0.95, (1, 1, 1), 3, by_z=(0.5, 1.5), bump=0.4)
    MUD = node_mat("mud", (0.22, 0.17, 0.12), (0.38, 0.3, 0.2), 0.6, (1, 1, 1), 4, bump=0.3)
    WATER = node_mat("water", (0.08, 0.17, 0.2), (0.14, 0.26, 0.28), 0.04, (1, 1, 1), 2.5, alpha=0.78, bump=0.15)
    STRIPE = node_mat("hazard", (0.92, 0.7, 0.08), (0.05, 0.05, 0.05), 0.6, (1, 1, 1), 3, "wave")
    TWINE = mat("twine", (0.85, 0.85, 0.8), grime=0); TUFT = mat("tuft", (0.3, 0.4, 0.15)); CHAR = mat("charred", (0.05, 0.04, 0.03))
    ROCK = mat("rock", (0.45, 0.44, 0.41), grime=0.35)
    def emis(n, rgb, s): return mat(n, rgb, 0.4, 0, s, grime=0)
    def fx(kind, at, r=0.3): g.setdefault("FX", []).append([kind, round(at.x, 2), round(at.z, 2), round(-at.y, 2), r])   # game axes
    def block(c, sz): g.setdefault("BLOCKS", []).append([round(c.x, 2), round(c.z, 2), round(-c.y, 2), round(sz[0], 2), round(sz[2], 2), round(sz[1], 2)])   # invisible collider
    def vis(o): o["vis"] = True; return o
    # ------------------------------------------------------------ mesh helpers
    def mesh(vs, fs, m, smooth=False, name="m"):
        me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.validate()
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(m)
        if smooth:
            for p in o.data.polygons: p.use_smooth = True
        return o
    def prism(pts2, y0, y1, m):                     # outline in x-z, extruded along y
        n = len(pts2); vs = [(x, y0, z) for x, z in pts2] + [(x, y1, z) for x, z in pts2]
        fs = [list(range(n))[::-1], [n + i for i in range(n)]] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
        return mesh(vs, fs, m)
    def lathe(prof, m, at=V((0, 0, 0)), v=32, smooth=True):
        """revolve (r, z) profile points around z"""
        vs = []; fs = []; n = len(prof)
        for k in range(v):
            a = k / v * math.tau
            for r, z in prof: vs.append((at.x + r * math.cos(a), at.y + r * math.sin(a), at.z + z))
        for k in range(v):
            k2 = (k + 1) % v
            for i in range(n - 1): fs.append([k * n + i, k2 * n + i, k2 * n + i + 1, k * n + i + 1])
        return mesh(vs, fs, m, smooth)
    def beam(a, b, r, m, v=6):
        d = b - a; o = cyl((a + b) / 2, r, d.length, m, v=v)
        o.rotation_euler = d.to_track_quat("Z", "Y").to_euler(); return o
    def sbox(a, b, w, h, m):                         # a rectangular bar from a to b (w across, h up)
        d = b - a; o = box((a + b) / 2, (d.length, w, h), m, b=0)
        o.rotation_euler = (0, -math.atan2(d.z, math.hypot(d.x, d.y)), math.atan2(d.y, d.x)); return o
    def light(at, col, energy, kind="POINT", rot=None, size=0.1, spot=60):
        if g.get("EXPORT"):
            d = V((0, 0, -1))
            if rot: d = Euler(rot).to_matrix() @ d
            g.setdefault("LIGHTS", []).append({"p": [round(at.x, 2), round(at.z, 2), round(-at.y, 2)], "c": [round(c, 2) for c in col],
                "e": energy, "k": "spot" if kind == "SPOT" else "omni", "d": [round(d.x, 3), round(d.z, 3), round(-d.y, 3)], "a": spot})
            return
        L = bpy.data.lights.new("l", kind); L.energy = energy; L.color = col; L.shadow_soft_size = size
        if kind == "SPOT": L.spot_size = math.radians(spot); L.spot_blend = 0.4
        o = bpy.data.objects.new("l", L); bpy.context.scene.collection.objects.link(o); o.location = at
        if rot: o.rotation_euler = rot
    def terrain(w, d, f, m, at=(0, 0), seed=1, rough=0.12, rings=22, segs=56, rmax=1.0):
        """polar-grid ground patch: z = f(r) with r = 0 centre .. 1 edge (ellipse w x d), wobbly outline, smooth rim"""
        rnd = random.Random(seed); ph = [rnd.uniform(0, 6) for _ in range(4)]
        vs = [(at[0], at[1], f(0.0))]; fs = []
        for i in range(1, rings + 1):
            r = rmax * i / rings
            for k in range(segs):
                a = k / segs * math.tau; wob = 1.0 + rough * math.sin(a * 3 + ph[0]) + rough * 0.5 * math.sin(a * 5 + ph[1])
                x = math.cos(a) * r * wob * w / 2; y = math.sin(a) * r * wob * d / 2
                z = f(r) + 0.04 * abs(f(0.0) or 0.5) * math.sin(x * 1.7 + ph[2]) * math.sin(y * 1.3 + ph[3]) * (1 - min(r, 1.0))
                vs.append((x + at[0], y + at[1], z))
        for k in range(segs): fs.append([0, 1 + k, 1 + (k + 1) % segs])
        for i in range(rings - 1):
            o0 = 1 + i * segs; o1 = o0 + segs
            for k in range(segs): fs.append([o0 + k, o1 + k, o1 + (k + 1) % segs, o0 + (k + 1) % segs])
        return mesh(vs, fs, m, True, "terrain")
    def hill(w, d, h, m, at=(0, 0), seed=1, rough=0.12):
        return terrain(w, d, lambda r: h * (0.5 + 0.5 * math.cos(math.pi * min(r, 1.0))) ** 1.2, m, at, seed, rough)
    def bag(c, rz=0.0):                               # one sandbag (0.6 x 0.35 x 0.18), slightly pillowed
        o = sph(c, 0.3, SAND, (1.0, 0.58, 0.3), 2); o.rotation_euler = (0, 0, rz + random.uniform(-.06, .06)); return o
    def bagwall(x0, y0, length, rows, rz=0.0, z0=0.0):
        n = int(length / 0.56)
        for r in range(rows):
            off = 0.28 if r % 2 else 0.0
            for k in range(n - (r % 2)):
                t = -length / 2 + 0.3 + off + k * 0.56
                bag(V((x0 + math.cos(rz) * t, y0 + math.sin(rz) * t, z0 + 0.09 + r * 0.16)), rz)
    def crate(c, s, m=None, rz=0.0):
        box(c, s, m or OLIVE, rz=rz, b=0)
        for sd in (-1, 1): box(c + V((0, 0, sd * s[2] * 0.32)), (s[0] + 0.02, s[1] + 0.02, 0.04), DSTEEL, rz=rz, b=0)
    def wheel(c, r, w, hub=None, ribs=14):
        rot = (math.radians(90), 0, 0)
        cyl(c, r, w, TYRE, rot=rot, v=24); cyl(c, r * 0.55, w + 0.02, hub or DSTEEL, rot=rot, v=16)
        for k in range(ribs):                                                                 # tread lugs
            a = k / ribs * math.tau
            box(c + V((math.cos(a) * r, 0, math.sin(a) * r)), (0.07, w * 0.9, 0.05), RUBR, ry=-a, b=0)
    O = {}
    # ================================================================ 군사기지
    def bunker():
        prism([(-3.0, 0), (3.0, 0), (2.5, 2.3), (-2.5, 2.3)], -2.2, 2.2, CONC)                 # sloped concrete body
        box(V((0, -2.25, 1.55)), (3.6, 0.12, 0.3), g["HOLE"], b=0)                            # firing slit
        box(V((0, -2.45, 1.82)), (4.0, 0.5, 0.12), CONC2, b=0)                                 # rain lip over it
        box(V((0, -2.35, 1.3)), (3.8, 0.3, 0.08), CONC2, b=0)                                  # sill
        hill(12.0, 10.0, 3.0, TERR, at=(0, 2.4), seed=3)                                        # earth heaped on sides / back
        box(V((3.3, 0.2, 1.0)), (1.2, 1.2, 2.0), CONC2, b=0.04); box(V((3.92, 0.2, 0.95)), (0.04, 0.9, 1.9), DSTEEL, b=0)   # side entrance
        bagwall(4.6, -0.6, 2.2, 4, math.radians(90))
        for k in range(3): box(V((-1.5 + k * 1.5, -1.6, 2.36)), (0.9, 0.5, 0.12), CONC2, b=0)  # roof vents
        cyl(V((1.6, 0.6, 2.7)), 0.1, 0.8, DSTEEL, v=10); cyl(V((1.6, 0.6, 3.12)), 0.18, 0.06, DSTEEL, v=10)
        bagwall(0, -2.0, 4.4, 2, 0.0, 2.3)                                                     # sandbags on the roof edge
    O["bunker"] = ("벙커", "군사기지", bunker)
    def camo_net():
        W, D, n = 9.0, 7.0, 36
        posts = [(-4, -3, 2.6), (4, -3, 2.6), (-4, 3, 2.6), (4, 3, 2.6), (0, 0, 3.2)]
        for x, y, h in posts: cyl(V((x, y, h / 2)), 0.05, h, PLANKD, v=8)
        vs = []; fs = []
        for j in range(n + 1):
            for i in range(n + 1):
                x = (i / n - 0.5) * W; y = (j / n - 0.5) * D
                hgt = max(h * math.exp(-((x - px) ** 2 + (y - py) ** 2) / (2.2 if h > 3 else 1.6)) for px, py, h in posts)
                z = max(hgt, 1.9 + 0.1 * math.sin(x * 2.1) * math.cos(y * 1.7))
                edge = max(abs(x) / (W / 2), abs(y) / (D / 2))
                if edge > 0.92: z -= (edge - 0.92) * 9                                          # skirt droops at the edge
                vs.append((x, y, z))
        for j in range(n):
            for i in range(n):
                a = j * (n + 1) + i; fs.append([a, a + 1, a + n + 2, a + n + 1])
        o = vis(mesh(vs, fs, CAMO, True, "net")); sol = o.modifiers.new("s", "SOLIDIFY"); sol.thickness = 0.04
        random.seed(5)
        for k in range(70):                                                                    # leaf scraps on the net
            x = random.uniform(-4.4, 4.4); y = random.uniform(-3.4, 3.4)
            box(V((x, y, 2.0 + 1.2 * math.exp(-(x * x + y * y) / 2.2) + 0.04)), (0.45, 0.3, 0.02), random.choice([OLIVE, OLIVE2, TAN]), rz=random.uniform(0, 3), rx=random.uniform(-.3, .3), b=0)
        for x, y in [(-4, -3), (4, -3), (-4, 3), (4, 3)]:                                       # guy ropes
            beam(V((x, y, 2.5)), V((x * 1.3, y * 1.35, 0)), 0.012, ROPE, 4)
        for k in range(3): crate(V((-1.6 + k * 0.95, 0.8, 0.3)), (0.9, 0.6, 0.6))
        crate(V((-1.1, 0.8, 0.9)), (0.9, 0.6, 0.6)); crate(V((1.6, -0.5, 0.35)), (1.2, 0.8, 0.7), OLIVE2)
        box(V((1.6, 0.9, 0.45)), (0.9, 0.6, 0.9), DSTEEL, b=0.03); cyl(V((1.9, 0.9, 1.05)), 0.04, 0.3, BLK, v=6)   # generator
    O["camo_net"] = ("위장망", "군사기지", camo_net)
    def helipad():
        o = lathe([(0, 0.32), (6.2, 0.32), (6.35, 0.25), (6.45, 0.0)], CONC, v=8, smooth=False); o.rotation_euler = (0, 0, math.radians(22.5))
        bpy.ops.mesh.primitive_torus_add(major_radius=4.6, minor_radius=0.16, minor_segments=6, major_segments=64, location=(0, 0, 0.32)); o = bpy.context.active_object; o.scale = (1, 1, 0.08); o.data.materials.append(CYEL)
        for x in (-1.3, 1.3): box(V((x, 0, 0.33)), (0.55, 3.6, 0.02), WHITE, b=0)
        box(V((0, 0, 0.33)), (2.6, 0.55, 0.02), WHITE, b=0)
        for k in range(32):                                                                     # dashed edge
            a = k / 32 * math.tau; box(V((math.cos(a) * 5.6, math.sin(a) * 5.6, 0.33)), (0.25, 0.7, 0.02), WHITE, rz=a, b=0)
        for k in range(8):
            a = k / 8 * math.tau + 0.39
            cyl(V((math.cos(a) * 5.95, math.sin(a) * 5.95, 0.37)), 0.12, 0.1, DSTEEL, v=10); cyl(V((math.cos(a) * 5.95, math.sin(a) * 5.95, 0.45)), 0.08, 0.08, emis("padlight", (0.2, 1.0, 0.4), 4), v=10)
        cyl(V((7.4, 2.0, 2.0)), 0.05, 4.0, WHITE, v=8)                                          # wind sock
        o = cyl(V((8.05, 2.0, 3.8)), 0.25, 1.2, ORANGE, v=12, r2=0.12); o.rotation_euler = (0, math.radians(80), 0)
    O["helipad"] = ("헬기장", "군사기지", helipad)
    def radar():
        for y in (-0.55, 0.55): box(V((0, y, 0.75)), (4.6, 0.14, 0.2), DSTEEL, b=0)           # trailer chassis
        box(V((0, 0, 0.9)), (4.4, 2.1, 0.12), OLIVE, b=0)
        sbox(V((2.3, 0.5, 0.75)), V((3.6, 0, 0.6)), 0.1, 0.12, DSTEEL); sbox(V((2.3, -0.5, 0.75)), V((3.6, 0, 0.6)), 0.1, 0.12, DSTEEL)
        cyl(V((3.65, 0, 0.35)), 0.05, 0.6, DSTEEL, v=8)                                          # jack stand
        for x in (-1.4, -0.5):
            for y in (-1.0, 1.0): wheel(V((x, y, 0.45)), 0.42, 0.28, OLIVE)
        for y in (-1.07, 1.07): box(V((-0.95, y, 0.98)), (1.9, 0.3, 0.06), OLIVE2, b=0)          # mudguards
        box(V((-1.0, 0, 1.75)), (2.2, 1.9, 1.6), OLIVE, b=0.06)                                   # operator shelter
        box(V((-1.0, -0.96, 1.6)), (0.8, 0.03, 1.3), OLIVE2, b=0); box(V((-0.7, -0.99, 1.6)), (0.06, 0.04, 0.12), DSTEEL, b=0)
        for k in range(4): box(V((-2.12, -0.5 + k * 0.33, 2.1)), (0.03, 0.25, 0.5), DSTEEL, b=0)   # vents
        cyl(V((1.2, 0, 1.2)), 0.45, 0.5, DSTEEL, v=20); cyl(V((1.2, 0, 2.4)), 0.14, 2.0, STEEL, v=12)   # turntable + mast
        dish = lathe([(0.0, 0.0), (0.4, 0.04), (0.8, 0.16), (1.2, 0.36), (1.5, 0.56), (1.5, 0.6), (1.2, 0.41), (0.8, 0.21), (0.4, 0.09), (0.0, 0.05)], mat("dish", (0.82, 0.83, 0.8), 0.4, 0.3, grime=0.08), V((0, 0, 0)), 40)
        dish.location = (1.2, 0, 3.8); dish.rotation_euler = (math.radians(70), 0, 0)
        for k in range(4):
            a = k / 4 * math.tau + 0.78
            beam(V((1.2 + math.cos(a) * 1.3, -0.3, 3.8 + math.sin(a) * 1.25)), V((1.2, -1.35, 3.95)), 0.02, DSTEEL)
        cyl(V((1.2, -1.42, 3.95)), 0.1, 0.25, DSTEEL, rot=(math.radians(-75), 0, 0), v=10)
        sbox(V((1.2, 0, 3.4)), V((1.2, 0.3, 3.8)), 0.25, 0.25, DSTEEL)
    O["radar"] = ("레이더", "군사기지", radar)
    def ammo_depot():
        prism([(-3, 0), (3, 0), (3, 2.6), (2.6, 3.0), (-2.6, 3.0), (-3, 2.6)], -2.5, 2.5, CONC)   # chamfered roof
        hill(9, 7, 1.6, TERR, at=(0, 1.8), seed=7, rough=0.08)                                   # earth cover on the back
        box(V((0, -2.52, 1.25)), (2.6, 0.06, 2.5), g["HOLE"], b=0)
        box(V((0, -2.6, 2.6)), (3.0, 0.2, 0.2), DSTEEL, b=0)                                      # door rail
        box(V((-0.65, -2.62, 1.2)), (1.3, 0.1, 2.4), OLIVE2, b=0)                                 # half-open steel door
        box(V((1.2, -2.72, 1.2)), (1.3, 0.1, 2.4), OLIVE2, b=0)
        for x in (-1.55, 1.55): box(V((x, -2.58, 1.3)), (0.16, 0.16, 2.6), STRIPE, b=0)            # hazard posts
        box(V((0, -2.56, 2.85)), (1.2, 0.04, 0.22), mat("warnsign", (0.95, 0.72, 0.1), grime=0.1), b=0)
        box(V((0, -2.85, 2.9)), (0.3, 0.3, 0.12), DSTEEL, b=0); cyl(V((0, -2.85, 2.82)), 0.08, 0.04, emis("lampo", (1, 0.75, 0.3), 3), v=10)
        bagwall(-2.8, -3.6, 2.4, 4, 0.0); bagwall(2.8, -3.6, 2.4, 4, 0.0)
        for (x, y, n) in [(-3.8, -1.2, 3), (3.9, -1.0, 2)]:
            for k in range(n): crate(V((x, y, 0.3 + k * 0.58)), (1.0, 0.7, 0.56), OLIVE if k % 2 else OLIVE2, random.uniform(-.1, .1))
        for k in range(4): box(V((-0.9 + k * 0.5, -3.2, 0.18)), (0.42, 0.22, 0.3), OLIVE2, rz=random.uniform(-.2, .2), b=0)   # ammo cans
    O["ammo_depot"] = ("탄약고", "군사기지", ammo_depot)
    # ================================================================ 산업
    def lattice(p0, p1, half, segs, m, r=0.05):
        """square lattice tower / boom between p0 and p1"""
        d = (p1 - p0); u = d.normalized()
        s = V((0, 0, 1)) if abs(u.z) < 0.9 else V((1, 0, 0)); a1 = u.cross(s).normalized(); a2 = u.cross(a1).normalized()
        cs = [a1 * half + a2 * half, a1 * half - a2 * half, -a1 * half - a2 * half, -a1 * half + a2 * half]
        for c in cs: beam(p0 + c, p1 + c, r * 1.4, m)
        for k in range(segs):
            q0 = p0 + d * (k / segs); q1 = p0 + d * ((k + 1) / segs)
            for i in range(4):
                beam(q0 + cs[i], q1 + cs[(i + 1) % 4], r, m); beam(q0 + cs[i], q0 + cs[(i + 1) % 4], r, m)
    def crane():
        H = 16.0
        box(V((0, 0, 0.45)), (3.4, 3.4, 0.9), CONC, b=0.05)
        lattice(V((0, 0, 0.9)), V((0, 0, H)), 0.75, 10, CYEL); block(V((0, 0, (H + 0.9) / 2)), (1.6, 1.6, H - 0.9))
        box(V((0, 0, H + 0.3)), (2.0, 2.0, 0.6), CYEL, b=0.03); cyl(V((0, 0, H + 0.75)), 1.0, 0.3, DSTEEL, v=24)   # slewing ring
        box(V((0.2, -1.25, H + 1.6)), (1.4, 1.1, 1.4), CYEL, b=0.08); box(V((0.2, -1.81, H + 1.7)), (1.2, 0.03, 0.9), GLASS, b=0)   # cab
        lattice(V((0.8, 0, H + 1.4)), V((14.0, 0, H + 1.4)), 0.45, 14, CYEL, 0.035)               # jib
        lattice(V((-0.8, 0, H + 1.4)), V((-6.5, 0, H + 1.4)), 0.45, 5, CYEL, 0.035)              # counter-jib
        for k in range(3): box(V((-5.8, 0, H + 0.5 - k * 0.55)), (1.3, 1.4, 0.5), CONC2, b=0.02)  # counterweights
        for sd in (-1, 1): beam(V((0, sd * 0.4, H + 1.0)), V((0, 0, H + 5.0)), 0.06, CYEL)      # A-frame apex
        beam(V((0, 0, H + 5.0)), V((9.0, 0, H + 1.85)), 0.025, DSTEEL, 4); beam(V((0, 0, H + 5.0)), V((-6.0, 0, H + 1.85)), 0.025, DSTEEL, 4)
        box(V((8.0, 0, H + 0.75)), (0.9, 1.1, 0.35), DSTEEL, b=0)                                 # trolley
        for y in (-0.15, 0.15): beam(V((8.0, y, H + 0.6)), V((8.0, y, H - 6.0)), 0.012, BLK, 4)
        box(V((8.0, 0, H - 6.3)), (0.5, 0.35, 0.6), CYEL, b=0); cyl(V((8.0, 0, H - 6.8)), 0.12, 0.3, DSTEEL, v=10)   # hook block
    O["crane"] = ("타워 크레인 (약 21m)", "산업", crane)
    def pipes():
        L = 12.0
        for x in (-5, -1.7, 1.7, 5):                                                              # 2-tier steel pipe rack
            for y in (-1.6, 1.6): box(V((x, y, 1.75)), (0.22, 0.22, 3.5), DSTEEL, b=0)
            for z in (1.4, 3.3): box(V((x, 0, z)), (0.24, 3.6, 0.2), DSTEEL, b=0)
            sbox(V((x, -1.6, 0.3)), V((x, 1.6, 1.3)), 0.06, 0.06, DSTEEL)
        for y in (-1.6, 1.6): box(V((0, y, 3.42)), (L, 0.16, 0.14), DSTEEL, b=0)
        BAND = mat("band", (0.9, 0.9, 0.85), grime=0.05)
        def run(y, z, r, m):
            cyl(V((0, y, z + r)), r, L, m, rot=(0, math.radians(90), 0), v=24)
            for x in (-6, -3, 0, 3, 6): cyl(V((x, y, z + r)), r + 0.06, 0.1, m, rot=(0, math.radians(90), 0), v=24)   # flanges
            for x in (-4.4, 2.2): cyl(V((x, y, z + r)), r + 0.01, 0.25, BAND, rot=(0, math.radians(90), 0), v=24)
        run(-1.0, 1.5, 0.45, BLUE); run(0.15, 1.5, 0.3, GREY); run(1.1, 1.5, 0.45, ORANGE)
        run(-0.9, 3.4, 0.25, GREY); run(0.0, 3.4, 0.2, RED); run(0.9, 3.4, 0.3, BLUE)
        bpy.ops.mesh.primitive_torus_add(major_radius=0.9, minor_radius=0.45, major_segments=24, minor_segments=16, location=(6.0, 1.1, 1.05), rotation=(math.radians(90), 0, 0))
        o = bpy.context.active_object; o.data.materials.append(ORANGE)                            # elbow turning down (half hidden in the run)
        for p in o.data.polygons: p.use_smooth = True
        cyl(V((6.9, 1.1, 0.55)), 0.45, 1.1, ORANGE, v=24)
        cyl(V((-2.0, 0.15, 2.6)), 0.05, 0.6, DSTEEL, v=8)                                          # valve + handwheel
        bpy.ops.mesh.primitive_torus_add(major_segments=20, minor_segments=5, major_radius=0.28, minor_radius=0.03, location=(-2.0, 0.15, 2.95)); bpy.context.active_object.data.materials.append(RED)
    O["pipes"] = ("대형 파이프 랙", "산업", pipes)
    def tank():
        R, Hh = 3.2, 6.4
        lathe([(0, Hh + 0.75), (1.2, Hh + 0.6), (2.6, Hh + 0.25), (R, Hh), (R, 0.3), (R + 0.02, 0.3), (R + 0.02, 0)], TANKW, v=48)
        lathe([(0, 0.3), (R + 0.6, 0.3), (R + 0.6, 0), (0, 0)], CONC, v=48, smooth=False)
        for z in (1.6, 3.2, 4.8): lathe([(R + 0.04, z - 0.06), (R + 0.04, z + 0.06)], DSTEEL, v=48)   # stiffener rings
        lathe([(R + 0.02, 2.2), (R + 0.02, 2.8)], BLUE, v=48)                                       # blue band
        n = 32; a0 = -math.pi * 0.85; span = math.pi * 1.1
        for k in range(n):                                                                         # spiral stair: treads + rail posts
            a = a0 + k / n * span; z = 0.3 + (k + 1) * (Hh - 0.3) / n
            box(V((math.cos(a) * (R + 0.4), math.sin(a) * (R + 0.4), z)), (0.25, 0.7, 0.05), DSTEEL, rz=a, b=0)
            if k % 2 == 0: beam(V((math.cos(a) * (R + 0.75), math.sin(a) * (R + 0.75), z)), V((math.cos(a) * (R + 0.75), math.sin(a) * (R + 0.75), z + 1.0)), 0.025, CYEL)
        pts = [V((math.cos(a0 + k / n * span) * (R + 0.75), math.sin(a0 + k / n * span) * (R + 0.75), 1.3 + (k + 1) * (Hh - 0.3) / n)) for k in range(0, n, 2)]
        for a_, b_ in zip(pts, pts[1:]): beam(a_, b_, 0.03, CYEL)
        for k in range(20):                                                                        # roof rail
            a = 0.8 + k / 20 * 1.6; a2 = 0.8 + (k + 1) / 20 * 1.6
            p = V((math.cos(a) * (R - 0.15), math.sin(a) * (R - 0.15), Hh + 1.05)); q = V((math.cos(a2) * (R - 0.15), math.sin(a2) * (R - 0.15), Hh + 1.05))
            beam(p, q, 0.025, CYEL); beam(p, p - V((0, 0, 1.0)), 0.02, CYEL)
        cyl(V((0, 0, Hh + 0.85)), 0.4, 0.25, DSTEEL, v=16)
        cyl(V((R + 0.6, -1.5, 0.8)), 0.25, 1.4, GREY, rot=(0, math.radians(90), 0), v=16); cyl(V((R + 1.4, -1.5, 0.8)), 0.33, 0.2, RED, rot=(0, math.radians(90), 0), v=16)
    O["tank"] = ("저장 탱크", "산업", tank)
    def conveyor():
        L, ang = 9.0, math.radians(14); u = V((math.cos(ang), 0, math.sin(ang))); p0 = V((-L / 2, 0, 0.9))
        for y in (-0.6, 0.6): sbox(p0 + V((0, y, 0)), p0 + u * L + V((0, y, 0)), 0.08, 0.3, CYEL)       # side channels
        sbox(p0 + V((0, 0, 0.12)), p0 + u * L + V((0, 0, 0.12)), 1.05, 0.05, RUBR)                     # belt
        for k in range(int(L / 0.6)):
            cyl(p0 + u * (0.3 + k * 0.6) + V((0, 0, -0.03)), 0.06, 1.1, STEEL, rot=(math.radians(90), 0, 0), v=10)
        for k in range(5):                                                                          # legs
            c = p0 + u * (0.6 + k * (L - 1.2) / 4)
            for y in (-0.62, 0.62): box(V((c.x, y, c.z / 2 - 0.05)), (0.1, 0.1, c.z - 0.1), DSTEEL, b=0)
            sbox(V((c.x, -0.62, 0.25)), V((c.x, 0.62, c.z - 0.3)), 0.05, 0.05, DSTEEL)
        top = p0 + u * L
        cyl(top + V((0, 0, 0.05)), 0.22, 1.25, DSTEEL, rot=(math.radians(90), 0, 0), v=16)           # head pulley + motor
        box(top + V((-0.3, 0.85, 0.0)), (0.5, 0.4, 0.4), BLUE, b=0)
        sbox(top + V((0.1, 0, -0.1)), top + V((0.9, 0, -1.2)), 1.0, 0.05, STEEL)                     # discharge chute
        box(V((-L / 2 - 0.5, 0, 0.75)), (1.4, 1.6, 0.3), DSTEEL, b=0)                               # feed hopper
        prism([(-L / 2 - 1.2, 1.0), (-L / 2 + 0.2, 1.0), (-L / 2 + 0.4, 1.8), (-L / 2 - 1.4, 1.8)], -0.8, 0.8, STEEL)
        for k in range(4):
            c = p0 + u * (1.4 + k * 2.1) + V((0, 0, 0.42)); o = box(c, (0.6, 0.55, 0.55), mat("cardbox", (0.62, 0.46, 0.27), grime=0.15), b=0)
            o.rotation_euler = (0, -ang, random.uniform(-.15, .15))
    O["conveyor"] = ("컨베이어", "산업", conveyor)
    # ================================================================ 항구
    def dock():
        W, D, Z = 9.0, 4.0, 0.9
        for i in range(5):
            for j in range(2):
                x = -4 + i * 2; y = -1.7 + j * 3.4; cyl(V((x, y, (Z - 1.2) / 2)), 0.17, Z + 1.2, PLANKD, v=10)
                cyl(V((x, y, Z + 0.1)), 0.18, 0.06, DSTEEL, v=10)
        for y in (-1.7, 1.7): box(V((0, y, Z - 0.2)), (W, 0.2, 0.25), PLANKD, b=0)                    # stringers
        for k in range(int(W / 0.32)):
            box(V((-W / 2 + 0.16 + k * 0.32, 0, Z - 0.03)), (0.28, D, 0.07), PLANK, rz=random.uniform(-.005, .005), b=0)
        box(V((0, -D / 2 - 0.08, Z - 0.05)), (W, 0.16, 0.2), PLANKD, b=0)
        for x in (-3, 0, 3):                                                                         # tyre fenders
            bpy.ops.mesh.primitive_torus_add(major_segments=20, minor_segments=5, major_radius=0.32, minor_radius=0.12, location=(x, -D / 2 - 0.25, Z - 0.55), rotation=(math.radians(90), 0, 0)); bpy.context.active_object.data.materials.append(RUBR)
            beam(V((x, -D / 2 - 0.25, Z - 0.25)), V((x, -D / 2 + 0.1, Z)), 0.015, ROPE, 4)
        for x in (-3.8, 3.8):                                                                        # cleats
            box(V((x, -1.5, Z + 0.06)), (0.45, 0.1, 0.06), DSTEEL, b=0); box(V((x, -1.5, Z + 0.03)), (0.1, 0.1, 0.06), DSTEEL, b=0)
        for k in range(4): box(V((4.6, -0.6, Z - 0.3 - k * 0.3)), (0.06, 0.5, 0.04), DSTEEL, b=0)       # ladder down
        for y in (-0.85, -0.35): box(V((4.6, y, Z - 0.5)), (0.05, 0.05, 1.3), DSTEEL, b=0)
        crate(V((2.0, 0.9, Z + 0.3)), (0.8, 0.8, 0.6), PLANKD); cyl(V((-2.4, 1.0, Z + 0.35)), 0.3, 0.7, BLUE, v=16)
    O["dock"] = ("부두 판", "항구", dock)
    EXTRA["dock"] = lambda: box(V((0, -6.5, 0.0)), (20, 9, 0.02), WATER, b=0)
    def boat():
        """a small motor boat on land, lofted hull, on cradle blocks"""
        st = []; N = 14
        for k in range(N + 1):
            t = k / N; x = -3.4 + t * 6.8
            w = 1.25 * (1 - (t - 0.55) ** 1.6 * 2.4) if t > 0.55 else 1.25 * (0.94 + 0.06 * t / 0.55)
            w = max(w, 0.02); keel = max(0, t - 0.7) ** 2 * 3.0; sheer = 1.25 + max(0, t - 0.6) ** 2 * 1.2
            st.append((x, w, keel, sheer))
        vs = []; fs = []
        for x, w, k, s in st:                                                                       # per station: 5 points port -> starboard
            vs += [(x, -w, s), (x, -w * 0.82, k + (s - k) * 0.35), (x, 0, k), (x, w * 0.82, k + (s - k) * 0.35), (x, w, s)]
        for i in range(N):
            for j in range(4): fs.append([i * 5 + j, i * 5 + j + 1, (i + 1) * 5 + j + 1, (i + 1) * 5 + j])
        fs.append([4, 3, 2, 1, 0])                                                                   # transom
        o = mesh(vs, fs, HULL, True, "hull"); o.location.z = 0.55
        sol = o.modifiers.new("s", "SOLIDIFY"); sol.thickness = 0.05
        dv = [(x, -w + 0.04, s - 0.06 + 0.55) for x, w, k, s in st] + [(x, w - 0.04, s - 0.06 + 0.55) for x, w, k, s in st]
        mesh(dv, [[i, i + 1, N + 2 + i, N + 1 + i] for i in range(N)], node_mat("deckw", (0.5, 0.38, 0.24), (0.66, 0.52, 0.34), 0.7, (1, 1, 1), 10, "wave"))
        for sd in (-1, 1):                                                                            # blue sheer stripe
            pv = [(x, sd * (w + 0.01), s - 0.28 + 0.55) for x, w, k, s in st] + [(x, sd * (w * 0.97 + 0.01), s - 0.42 + 0.55) for x, w, k, s in st]
            mesh(pv, [[i, i + 1, N + 2 + i, N + 1 + i] for i in range(N)], HULL2)
        box(V((-0.6, 0, 2.25)), (1.8, 1.7, 1.1), HULL, b=0.08)                                        # cabin
        for sd in (-1, 1): box(V((-0.6, sd * 0.86, 2.35)), (1.3, 0.02, 0.45), GLASS, b=0)
        prism([(0.3, 1.75), (0.75, 1.75), (0.3, 2.75)], -0.8, 0.8, GLASS)                            # raked windscreen
        box(V((-0.6, 0, 2.85)), (2.0, 1.8, 0.08), HULL2, b=0); cyl(V((-1.0, 0, 3.3)), 0.03, 0.9, STEEL, v=6)
        for sd in (-1, 1):                                                                            # low bow rail along the sheer
            rp = [V((x, sd * (w - 0.08), s_ + 0.55 + 0.35)) for x, w, k, s_ in st[8:]]
            for a_, b_ in zip(rp, rp[1:]): beam(a_, b_, 0.018, STEEL)
            for q in rp[::2]: beam(q, q - V((0, 0, 0.35)), 0.015, STEEL)
        box(V((-3.6, 0, 1.9)), (0.35, 0.4, 0.7), BLK, b=0.03); cyl(V((-3.6, 0, 1.2)), 0.05, 0.8, BLK, v=8)   # outboard
        for x in (-2.0, 0.4, 2.2): box(V((x, 0, 0.27)), (0.5, 1.6, 0.55), PLANKD, b=0)                # cradle blocks
    O["boat"] = ("보트 (뭍에 올린)", "항구", boat)
    def bollard():
        box(V((0, 0.6, 0.45)), (5.0, 2.0, 0.9), CONC, b=0.05)                                        # quay edge
        box(V((0, -0.38, 0.88)), (5.0, 0.12, 0.06), CYEL, b=0)
        BM = mat("bollard", (0.16, 0.17, 0.19), 0.5, 0.6, grime=0.15)
        for x in (-1.4, 1.4):
            lathe([(0.0, 0.9), (0.42, 0.9), (0.42, 0.98), (0.24, 1.02), (0.22, 1.35), (0.34, 1.45), (0.36, 1.55), (0.0, 1.58)], BM, V((x, 0.4, 0)), 24)
        for k in range(3):                                                                           # rope loops
            bpy.ops.mesh.primitive_torus_add(major_segments=20, minor_segments=5, major_radius=0.3 + k * 0.02, minor_radius=0.04, location=(-1.4, 0.4, 1.12 + k * 0.07), rotation=(math.radians(8), 0, 0)); bpy.context.active_object.data.materials.append(ROPE)
        beam(V((-1.4, 0.1, 1.15)), V((-1.8, -1.0, 0.95)), 0.04, ROPE, 8); beam(V((-1.8, -1.0, 0.95)), V((-2.4, -3.0, 0.0)), 0.04, ROPE, 8)
        box(V((2.3, 0.2, 0.95)), (0.5, 0.12, 0.08), BM, b=0)
    O["bollard"] = ("계류 기둥 (안벽)", "항구", bollard)
    EXTRA["bollard"] = lambda: box(V((0, -3.5, 0.0)), (16, 6, 0.02), WATER, b=0)
    # ================================================================ 시골
    def barn():
        W, D = 8.0, 10.0
        box(V((0, 0, 0.15)), (W + 0.2, D + 0.2, 0.3), CONC2, b=0)
        box(V((0, 0, 1.9)), (W, D, 3.2), BARNR, b=0)
        prism([(-W / 2, 3.5), (W / 2, 3.5), (W / 2 - 1.0, 5.3), (0, 6.2), (-W / 2 + 1.0, 5.3)], -D / 2, D / 2, BARNR)
        pts = [(-W / 2 - 0.3, 3.35), (-W / 2 + 0.95, 5.35), (0, 6.3), (W / 2 - 0.95, 5.35), (W / 2 + 0.3, 3.35)]
        for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
            L = math.hypot(x1 - x0, z1 - z0); box(V(((x0 + x1) / 2, 0, (z0 + z1) / 2)), (L + 0.1, D + 0.5, 0.14), ROOF, ry=-math.atan2(z1 - z0, x1 - x0), b=0)
        gp = [(-W / 2, 3.45), (-W / 2 + 1.0, 5.25), (0, 6.15), (W / 2 - 1.0, 5.25), (W / 2, 3.45)]
        for (x0, z0), (x1, z1) in zip(gp, gp[1:]):                                                   # white gable trim
            for sd in (-1, 1): sbox(V((x0, sd * (D / 2 + 0.05), z0)), V((x1, sd * (D / 2 + 0.05), z1)), 0.06, 0.2, WHITE)
        for x in (-W / 2, W / 2):
            for y in (-D / 2, D / 2): box(V((x, y, 1.9)), (0.22, 0.22, 3.3), WHITE, b=0)             # corner trim
        F = -D / 2 - 0.05
        box(V((0, F, 1.55)), (3.6, 0.08, 2.9), PLANKD, b=0)                                         # big doors: frame + X braces
        for x in (-1.8, 0, 1.8): box(V((x, F - 0.05, 1.55)), (0.14, 0.06, 2.9), WHITE, b=0)
        for z in (0.12, 1.55, 3.0): box(V((0, F - 0.05, z)), (3.7, 0.06, 0.14), WHITE, b=0)
        for x0 in (-1.8, 0):
            for z0, z1 in ((0.15, 1.5), (1.6, 2.95)):
                sbox(V((x0, F - 0.07, z0)), V((x0 + 1.8, F - 0.07, z1)), 0.06, 0.12, WHITE); sbox(V((x0 + 1.8, F - 0.07, z0)), V((x0, F - 0.07, z1)), 0.06, 0.12, WHITE)
        box(V((0, F - 0.02, 4.6)), (1.6, 0.06, 1.4), WHITE, b=0); box(V((0, F - 0.05, 4.6)), (1.4, 0.06, 1.2), PLANKD, b=0)   # hayloft door
        box(V((0, F - 0.6, 5.4)), (0.12, 1.2, 0.12), DSTEEL, b=0)                                    # hay hoist beam
        for y in (-2.5, 2.5):
            box(V((W / 2 + 0.02, y, 2.2)), (0.04, 1.15, 0.95), WHITE, b=0); box(V((W / 2 + 0.05, y, 2.2)), (0.04, 0.95, 0.75), GLASS, b=0)
        box(V((0, 0, 6.55)), (1.0, 1.0, 0.7), WHITE, b=0)                                            # cupola
        prism([(-0.7, 6.9), (0.7, 6.9), (0, 7.4)], -0.7, 0.7, ROOF)
    O["barn"] = ("헛간", "시골", barn)
    def hay():
        for (x, y, rz) in [(0.6, 0.4, 0.2), (2.1, 0.9, -0.3), (1.3, -1.2, 0.5)]:                    # round bales with net wrap
            o = lathe([(0, -0.6), (0.62, -0.6), (0.72, -0.5), (0.74, 0.0), (0.72, 0.5), (0.62, 0.6), (0, 0.6)], HAYR, V((0, 0, 0)), 28)
            o.location = (x, y, 0.72); o.rotation_euler = (math.radians(90), 0, rz)
            for k in (-0.35, 0.0, 0.35):
                bpy.ops.mesh.primitive_torus_add(major_segments=20, minor_segments=5, major_radius=0.74, minor_radius=0.012, location=(x - math.sin(rz) * k, y + math.cos(rz) * k, 0.72), rotation=(math.radians(90), 0, rz))
                bpy.context.active_object.data.materials.append(TWINE)
        for r, n in enumerate([3, 2, 1]):                                                            # small square bales, stacked
            for k in range(n):
                c = V((-2.6 + k * 0.5 + r * 0.25, -0.2, 0.22 + r * 0.42)); box(c, (0.48, 1.0, 0.42), HAY, b=0)
                for yy in (-0.25, 0.25): box(c + V((0, yy, 0)), (0.5, 0.025, 0.44), TWINE, b=0)
        for k in range(30):
            box(V((random.uniform(-3.5, 3), random.uniform(-2, 2), 0.01)), (0.3, 0.02, 0.01), HAY, rz=random.uniform(0, 3), b=0)
    O["haybales"] = ("건초더미", "시골", hay)
    def fence():
        for k in range(3):
            x = -2.0 + k * 2.0; box(V((x, 0, 0.6)), (0.14, 0.14, 1.2), PLANKD, rz=random.uniform(-.1, .1), b=0)
            o = cyl(V((x, 0, 1.25)), 0.1, 0.12, PLANKD, v=4, r2=0.0); o.rotation_euler.z = 0.78
        for z in (0.35, 0.75, 1.08):
            for k in range(2):
                box(V((-1.0 + k * 2.0, 0.09, z + random.uniform(-.03, .03))), (2.15, 0.045, 0.14), PLANK, ry=random.uniform(-.03, .03), b=0)
        for k in range(8): box(V((random.uniform(-2.2, 2.2), random.uniform(-.2, .2), 0.06)), (0.06, 0.06, 0.12), TUFT, b=0)
    O["wood_fence"] = ("나무 울타리", "시골", fence)
    def tractor():
        prism([(0.0, 0.7), (1.9, 0.75), (2.0, 1.25), (1.8, 1.45), (0.0, 1.55)], -0.42, 0.42, TRAC)  # tapered hood
        box(V((2.02, 0, 1.05)), (0.06, 0.7, 0.5), DSTEEL, b=0)                                         # grille
        for y in (-0.25, 0.25): cyl(V((2.05, y, 1.35)), 0.08, 0.05, emis("hl", (1, 0.95, 0.8), 2), rot=(0, math.radians(90), 0), v=12)
        box(V((0.9, 0, 0.6)), (2.4, 0.5, 0.3), DSTEEL, b=0)                                            # frame
        box(V((-0.8, 0, 1.15)), (1.5, 1.2, 0.9), TRAC, b=0.05)                                          # cab base
        for x in (-1.5, -0.1):
            for y in (-0.58, 0.58): box(V((x, y, 2.2)), (0.07, 0.07, 1.3), BLK, b=0)
        box(V((-0.8, 0, 2.9)), (1.7, 1.4, 0.12), TRAC, b=0.03)
        GT = mat("glass_t", (0.3, 0.4, 0.45), 0.05, 0.2, grime=0, alpha=0.35)
        for y in (-0.6, 0.6): box(V((-0.8, y, 2.2)), (1.35, 0.02, 1.2), GT, b=0)
        box(V((-0.1, 0, 2.2)), (0.02, 1.1, 1.2), GT, b=0)
        box(V((-1.0, 0, 1.75)), (0.4, 0.45, 0.12), BLK, b=0); cyl(V((-0.4, 0, 1.95)), 0.17, 0.04, BLK, rot=(0, math.radians(-50), 0), v=16)
        for y in (-0.95, 0.95):
            wheel(V((-0.9, y, 0.85)), 0.85, 0.45, CYEL, 18)
            prism([(-1.85, 1.75), (0.05, 1.75), (0.05, 1.65), (-1.85, 1.65)], y - 0.25, y + 0.25, TRAC)  # fender
            wheel(V((1.5, y * 0.8, 0.48)), 0.48, 0.3, CYEL, 12)
        cyl(V((1.3, 0.3, 2.0)), 0.06, 1.0, BLK, v=10); cyl(V((1.3, 0.3, 2.52)), 0.08, 0.06, DSTEEL, v=10)   # exhaust
        box(V((-1.75, 0, 0.6)), (0.3, 0.4, 0.2), DSTEEL, b=0)                                            # hitch
    O["tractor"] = ("트랙터", "시골", tractor)
    # ================================================================ 조명 · 분위기 (night)
    def lamp_lit():
        lathe([(0, 0), (0.25, 0), (0.25, 0.5), (0.12, 0.6), (0.09, 6.2), (0, 6.2)], DSTEEL, V((0, 0, 0)), 16)
        pts = [V((0, 0, 6.1)), V((0.4, 0, 6.5)), V((1.0, 0, 6.6)), V((1.6, 0, 6.5))]
        for a, b_ in zip(pts, pts[1:]): beam(a, b_, 0.06, DSTEEL, 8)
        lathe([(0, 0.25), (0.35, 0.1), (0.4, 0.0), (0.0, 0.0)], DSTEEL, V((1.75, 0, 6.3)), 20, False)
        cyl(V((1.75, 0, 6.29)), 0.3, 0.03, emis("lampon", (1.0, 0.84, 0.55), 14), v=20)
        light(V((1.75, 0, 6.1)), (1.0, 0.78, 0.48), 1400, "SPOT", None, 0.2, 110)
        cyl(V((0, 0, 0.02)), 0.6, 0.04, CONC2, v=16)
        box(V((1.5, -1.6, 0.45)), (2.0, 0.5, 0.08), PLANK, b=0); box(V((1.5, -1.38, 0.75)), (2.0, 0.06, 0.45), PLANK, b=0)   # a bench in the light pool
        for x in (0.7, 2.3): box(V((x, -1.55, 0.22)), (0.06, 0.5, 0.45), DSTEEL, b=0)
    O["lamp_lit"] = ("켜진 가로등", "조명", lamp_lit)
    def floodlight():
        box(V((0, 0, 0.75)), (2.4, 1.4, 1.0), CYEL, b=0.05)                                             # light-tower trailer with a generator
        for y in (-0.75, 0.75): wheel(V((0, y, 0.35)), 0.33, 0.2, DSTEEL, 10)
        sbox(V((1.2, 0, 0.6)), V((2.2, 0, 0.45)), 0.1, 0.1, DSTEEL)
        for x in (-1.1, 1.1):
            for sd in (-1, 1): box(V((x, sd * 1.1, 0.3)), (0.1, 0.1, 0.6), DSTEEL, b=0); sbox(V((x, sd * 0.6, 0.5)), V((x, sd * 1.1, 0.5)), 0.08, 0.08, DSTEEL)   # outriggers
        for k, r in enumerate([0.14, 0.11, 0.08]): cyl(V((-0.6, 0, 1.25 + k * 1.6 + 0.8)), r, 1.7, STEEL, v=12)   # telescoping mast
        box(V((-0.6, 0, 6.1)), (0.1, 1.9, 0.1), DSTEEL, b=0)
        for y in (-0.7, -0.25, 0.25, 0.7):
            box(V((-0.45, y, 6.1)), (0.18, 0.42, 0.4), BLK, ry=math.radians(-25), b=0)
            box(V((-0.35, y, 6.06)), (0.02, 0.36, 0.33), emis("floodon", (1, 1, 0.95), 18), ry=math.radians(-25), b=0)
        light(V((-0.2, 0, 5.95)), (1, 0.97, 0.9), 9000, "SPOT", (0, math.radians(-45), 0), 0.3, 70)
        box(V((0.4, -0.71, 0.8)), (0.6, 0.02, 0.4), DSTEEL, b=0)
        for k in range(3): crate(V((4.0 + (k % 2) * 0.2, -0.9 + k * 0.9, 0.35)), (0.9, 0.7, 0.7))   # something to light up
    O["floodlight"] = ("투광등 (조명탑)", "조명", floodlight)
    def barrel_fire():
        lathe([(0, 0), (0.3, 0), (0.3, 0.88), (0.29, 0.9), (0.27, 0.9), (0.27, 0.1), (0, 0.1)], RUST, V((0, 0, 0)), 24)
        for z in (0.3, 0.6): lathe([(0.305, z - 0.02), (0.305, z + 0.02)], RUST, V((0, 0, 0)), 24)
        HG = emis("holeglow", (1, 0.45, 0.1), 15)
        for k in range(8):
            a = k / 8 * math.tau; o = cyl(V((math.cos(a) * 0.3, math.sin(a) * 0.3, 0.2)), 0.04, 0.02, HG, v=8); o.rotation_euler = (math.radians(90), 0, a + math.pi / 2)
        random.seed(3)
        FL = [emis("fl0", (1.0, 0.35, 0.05), 30), emis("fl1", (1.0, 0.6, 0.15), 40), emis("fl2", (1.0, 0.85, 0.4), 50)]
        for k in range(12):                                                                              # tongues of flame
            a = random.uniform(0, math.tau); r = random.uniform(0, 0.18); h = random.uniform(0.35, 0.8)
            o = cyl(V((math.cos(a) * r, math.sin(a) * r, 0.9 + h / 2)), random.uniform(0.06, 0.12), h, FL[k % 3], v=6, r2=0.0)
            o.rotation_euler = (random.uniform(-.2, .2), random.uniform(-.2, .2), 0)
        for k in range(6): box(V((random.uniform(-.15, .15), random.uniform(-.15, .15), 0.88)), (0.35, 0.06, 0.06), CHAR, rz=random.uniform(0, 3), ry=random.uniform(-.4, .4), b=0)
        light(V((0, 0, 1.4)), (1.0, 0.45, 0.15), 700, size=0.3); fx("fire", V((0, 0, 0.95)), 0.2)
        for k in range(4): box(V((0.8 + random.uniform(-.2, .2), 0.5 + k * 0.15, 0.04)), (0.6, 0.07, 0.07), PLANKD, rz=random.uniform(0, 3), b=0)
        crate(V((-1.0, 0.6, 0.3)), (0.8, 0.6, 0.6), PLANKD); cyl(V((0.9, -0.7, 0.25)), 0.22, 0.5, BLUE, v=12)
    O["barrel_fire"] = ("드럼통 불", "조명", barrel_fire)
    def smoke():
        SM = g["smoke_mat"]("smk_t", 22.0, (0.55, 0.54, 0.52))
        random.seed(4)
        fx("smoke", V((0, 0, 0.4)), 0.8)
        for k in range(0 if g.get("EXPORT") else 12):
            t = k / 11; r = 0.7 + t * 1.6
            sph(V((math.sin(t * 2.5) * 0.6 + t * 1.6, random.uniform(-.3, .3), 0.6 + t * 9.0)), r, SM, (1, 1, 1.3), 2)
        lathe([(0, 0.0), (1.2, 0.0), (1.0, 0.25), (0.6, 0.35), (0.0, 0.3)], mat("rubble", (0.22, 0.2, 0.19), grime=0.4), V((0, 0, 0)), 16, False)
        for k in range(10):
            box(V((random.uniform(-1, 1), random.uniform(-1, 1), 0.3)), (random.uniform(0.2, 0.5), 0.15, 0.12), CHAR, rz=random.uniform(0, 3), ry=random.uniform(-.5, .5), b=0)
        cyl(V((0, 0, 0.32)), 0.55, 0.06, EMB, v=12)
        light(V((0, 0, 0.8)), (1.0, 0.4, 0.12), 500, size=0.5)
    O["smoke"] = ("연기 기둥", "조명", smoke)
    def neon():
        box(V((0, 0.35, 2.2)), (6, 0.5, 4.4), g["BRICK"], b=0)                                         # a wall to hang it on
        box(V((0, 0.05, 0.9)), (2.4, 0.1, 1.8), DSTEEL, b=0); box(V((0, 0.0, 0.9)), (2.2, 0.04, 1.6), mat("shutter", (0.35, 0.36, 0.38), 0.5, 0.5), b=0)
        box(V((0, -0.05, 2.9)), (3.4, 0.2, 1.3), mat("neonbd", (0.06, 0.06, 0.08), 0.4, grime=0), b=0)
        P = emis("neonp", (1.0, 0.15, 0.55), 22); B = emis("neonb", (0.15, 0.75, 1.0), 22); Y = emis("neony", (1.0, 0.8, 0.2), 18)
        def tube(pts, m):
            for a, b_ in zip(pts, pts[1:]): beam(V((a[0], -0.18, a[1])), V((b_[0], -0.18, b_[1])), 0.025, m, 6)
        bpy.ops.mesh.primitive_torus_add(major_segments=20, minor_segments=5, major_radius=0.42, minor_radius=0.03, location=(-1.0, -0.18, 2.9), rotation=(math.radians(90), 0, 0)); bpy.context.active_object.data.materials.append(P)
        tube([(-1.25, 2.9), (-1.0, 3.12), (-0.75, 2.9), (-1.0, 2.68), (-1.25, 2.9)], Y)                 # diamond inside the ring
        tube([(-0.35, 2.55), (0.0, 2.9), (-0.35, 3.25)], B); tube([(0.0, 2.55), (0.35, 2.9), (0.0, 3.25)], B)   # chevrons + star (shapes, no words)
        st5 = [(1.1 + math.sin(k * math.pi / 5) * (0.38 if k % 2 == 0 else 0.16), 2.9 + math.cos(k * math.pi / 5) * (0.38 if k % 2 == 0 else 0.16)) for k in range(11)]
        tube(st5, Y)
        tube([(-1.6, 2.32), (1.6, 2.32)], P); tube([(-1.6, 3.48), (1.6, 3.48)], P)
        for x in (-1.5, 1.5): sbox(V((x, 0.1, 3.6)), V((x, -0.05, 3.5)), 0.04, 0.04, DSTEEL)
        light(V((0, -1.2, 2.9)), (1.0, 0.35, 0.75), 500, size=0.5); light(V((0.6, -1.0, 2.9)), (0.3, 0.7, 1.0), 300, size=0.5)
    O["neon"] = ("네온 간판", "조명", neon)
    # ================================================================ 지형
    def mound():
        hill(14, 11, 2.0, TERR, seed=2, rough=0.15)
        random.seed(8)
        for k in range(9):
            a = random.uniform(0, math.tau); r = random.uniform(0.75, 0.95)
            sph(V((math.cos(a) * 6.5 * r, math.sin(a) * 5 * r, 0.1)), random.uniform(0.2, 0.45), ROCK, (1.3, 1, 0.6), 1)
        for k in range(40):
            a = random.uniform(0, math.tau); r = random.uniform(0, 0.5); x = math.cos(a) * 6.5 * r; y = math.sin(a) * 5 * r
            box(V((x, y, 2.4 * (0.5 + 0.5 * math.cos(math.pi * r)) ** 1.2 + 0.05)), (0.04, 0.04, 0.2), TUFT, rx=random.uniform(-.4, .4), b=0)
    O["mound"] = ("흙 둔덕 (완만한 경사)", "지형", mound)
    def water():
        def f(r):                                                      # basin below 0.8, a low earth bank around it
            if r < 0.8: return 0.02 if g.get("EXPORT") else -0.35 * (1 - (r / 0.8) ** 2) + 0.05
            return 0.05 + 0.25 * math.sin(math.pi * min(1.0, (r - 0.8) / 0.5)) * (1 if r < 1.3 else 0)
        terrain(11, 8, f, MUD, seed=6, rough=0.08, rings=30, rmax=1.3)
        o = vis(cyl(V((0, 0, 0.1)), 1.0, 0.02, WATER, v=48)); o.scale = (11 / 2 * 0.84, 8 / 2 * 0.84, 1)
        g["WATER"] = [0.0, 0.0, 11 / 2 * 0.84, 8 / 2 * 0.84, 0.1]       # centre x z, half axes, surface height (game axes)
        random.seed(6)
        for k in range(14):
            a = random.uniform(0, math.tau); sph(V((math.cos(a) * 4.9, math.sin(a) * 3.55, 0.2)), random.uniform(0.15, 0.35), ROCK, (1.3, 1, 0.5), 1)
        REED = mat("reed", (0.4, 0.45, 0.2))
        for k in range(30):                                                                              # reeds on one side
            a = random.uniform(0.3, 1.6); x = math.cos(a) * 4.5 + random.uniform(-.3, .3); y = math.sin(a) * 3.2 + random.uniform(-.3, .3)
            o = cyl(V((x, y, 0.55)), 0.015, 1.0, REED, v=4); o.rotation_euler = (random.uniform(-.2, .2), random.uniform(-.2, .2), 0)
    O["water"] = ("물웅덩이·얕은 물", "지형", water)
        # ================================================================ 사다리
    def ladder():
        box(V((0, 1.5, 2.5)), (5.0, 3.0, 5.0), CONC, b=0.04)                                             # a 5 m building corner
        box(V((0, 1.5, 5.3)), (5.0, 3.0, 0.6), CONC2, b=0)                                               # parapet
        for k in range(2): box(V((-1.6 + k * 3.2, -0.01, 2.6)), (1.0, 0.04, 1.3), GLASS, b=0)
        LM = mat("ladder", (0.88, 0.52, 0.1), 0.5, 0.4, grime=0.1)
        for x in (-0.25, 0.25):
            box(V((x, -0.22, 2.9)), (0.06, 0.06, 5.8), LM, b=0)                                          # stringers run past the parapet
            box(V((x, 0.05, 5.8)), (0.06, 0.6, 0.06), LM, b=0)                                           # and bend over it
            for z in (1.0, 2.8, 4.6): box(V((x, -0.1, z)), (0.05, 0.22, 0.05), DSTEEL, b=0)              # wall brackets
        for k in range(18): cyl(V((0, -0.22, 0.3 + k * 0.3)), 0.022, 0.5, LM, rot=(0, math.radians(90), 0), v=8)
    O["ladder"] = ("사다리 (5m 벽)", "사다리", ladder)
    # ================================================================ 사다리 길이 조절 + 들어갈 수 있는 헛간
    LM = mat("ladder", (0.88, 0.52, 0.1), 0.5, 0.4, grime=0.1)
    def place(fn, M):
        before = set(bpy.data.objects); fn()
        for o in set(bpy.data.objects) - before: o.matrix_world = M @ o.matrix_world
    def ladder_len(L):
        """ladder against a ledge L m high (ledge face at y = 0, ledge toward +y); rails go 0.9 m past the top and bend over it"""
        for x in (-0.25, 0.25):
            box(V((x, -0.22, (L + 0.9) / 2)), (0.06, 0.06, L + 0.9), LM, b=0)
            box(V((x, 0.05, L + 0.87)), (0.06, 0.6, 0.06), LM, b=0)
            for z in [1.0 + k * 1.8 for k in range(int(max(L - 0.4, 0) / 1.8) + 1) if 1.0 + k * 1.8 < L]: box(V((x, -0.1, z)), (0.05, 0.22, 0.05), DSTEEL, b=0)
        n = int(round(L / 0.3))
        for k in range(n): cyl(V((0, -0.22, 0.3 + k * 0.3)), 0.022, 0.5, LM, rot=(0, math.radians(90), 0), v=8)
    def ladders():
        for i, L in enumerate([1.0, 2.0, 3.0, 5.0, 8.0]):
            x = -6 + i * 3.0
            box(V((x, 1.2, L / 2)), (2.4, 2.4, L), CONC if i % 2 == 0 else CONC2, b=0.03)
            place(lambda LL=L: ladder_len(LL), Matrix.Translation(V((x, 0, 0))))
    O["ladders"] = ("사다리 길이 1 / 2 / 3 / 5 / 8 m", "사다리", ladders)
    CAM["ladders"] = (0.55, -1.1, 0.85)
    def barn_open(cut=False):
        W, D, T, Hw = 8.0, 10.0, 0.2, 3.5
        box(V((0, 0, 0.025)), (W, D, 0.05), CONC2, b=0)                                              # floor flush with the ground
        box(V((-W / 2 + T / 2, 0, Hw / 2)), (T, D, Hw), BARNR, b=0)                                  # left wall
        if not cut: box(V((W / 2 - T / 2, 0, Hw / 2)), (T, D, Hw), BARNR, b=0)
        F, B = -D / 2 + T / 2, D / 2 - T / 2
        for sd in (-1, 1): box(V((sd * 2.9, F, Hw / 2)), (2.2, T, Hw), BARNR, b=0)                   # front wall around a 3.6 x 3.0 door
        box(V((0, F, 3.25)), (3.6, T, 0.5), BARNR, b=0)
        box(V((-1.6, B, Hw / 2)), (4.8, T, Hw), BARNR, b=0); box(V((3.25, B, Hw / 2)), (1.5, T, Hw), BARNR, b=0)   # back wall + 1.4 m door
        box(V((1.8, B, 2.85)), (1.4, T, 1.3), BARNR, b=0)
        gp = [(-W / 2, Hw), (W / 2, Hw), (W / 2 - 1.0, 5.3), (0, 6.2), (-W / 2 + 1.0, 5.3)]
        prism(gp, -D / 2, -D / 2 + T, BARNR); prism(gp, D / 2 - T, D / 2, BARNR)                     # gables only (hollow inside)
        if not cut:
            pts = [(-W / 2 - 0.3, 3.35), (-W / 2 + 0.95, 5.35), (0, 6.3), (W / 2 - 0.95, 5.35), (W / 2 + 0.3, 3.35)]
            for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
                L = math.hypot(x1 - x0, z1 - z0); box(V(((x0 + x1) / 2, 0, (z0 + z1) / 2)), (L + 0.1, D + 0.5, 0.14), ROOF, ry=-math.atan2(z1 - z0, x1 - x0), b=0)
            box(V((0, 0, 6.55)), (1.0, 1.0, 0.7), WHITE, b=0); prism([(-0.7, 6.9), (0.7, 6.9), (0, 7.4)], -0.7, 0.7, ROOF)
        else:
            for k in range(6): box(V((0, -4 + k * 1.6, 5.0)), (W - 0.4, 0.15, 0.15), PLANKD, b=0)    # tie beams (roof lifted off)
        for x in (-W / 2, W / 2):
            for y in (-D / 2, D / 2):
                if not (cut and x > 0): box(V((x, y, 1.75)), (0.22, 0.22, 3.5), WHITE, b=0)
        Fo = -D / 2 - 0.05
        box(V((0, Fo - 0.1, 3.1)), (8.0, 0.12, 0.12), DSTEEL, b=0)                                    # door rail; both doors slid open
        for sd in (-1, 1):
            c = V((sd * 2.9, Fo - 0.2, 1.55)); box(c, (1.8, 0.08, 2.9), PLANKD, b=0)
            box(c + V((0, -0.05, 0)), (1.85, 0.04, 0.12), WHITE, b=0); sbox(c + V((-0.9, -0.06, -1.4)), c + V((0.9, -0.06, 1.4)), 0.04, 0.12, WHITE)
        # loft over the back half, reached by a 3.5 m ladder
        box(V((0, 2.4, Hw)), (W - 0.4, 4.8, 0.15), PLANK, b=0)
        for x in (-2.0, 2.0): box(V((x, 0.1, Hw / 2)), (0.2, 0.2, Hw), PLANKD, b=0)
        box(V((0, 0.1, Hw - 0.15)), (W - 0.4, 0.2, 0.2), PLANKD, b=0)
        for x0, x1 in ((-3.8, -1.8), (-0.6, 3.8)):                                                 # loft rail, open over the ladder
            box(V(((x0 + x1) / 2, 0.05, Hw + 1.0)), (x1 - x0, 0.08, 0.08), PLANKD, b=0); box(V(((x0 + x1) / 2, 0.05, Hw + 0.5)), (x1 - x0, 0.06, 0.06), PLANKD, b=0)
            for x in (x0, x1): box(V((x, 0.05, Hw + 0.5)), (0.08, 0.08, 1.0), PLANKD, b=0)
        if g.get("EXPORT"): g.setdefault("LADDERS", []).append([-1.2, 0.05, 0.0, 0.0, Hw])   # game builds a climbable one (x, y, z, yaw, length)
        else: place(lambda: ladder_len(Hw), Matrix.Translation(V((-1.2, 0.0, 0.05))))
        for r, n in enumerate([3, 2]):                                                               # hay up in the loft
            for k in range(n): box(V((1.5 + k * 1.05 + r * 0.5, 3.9, Hw + 0.3 + r * 0.45)), (1.0, 0.5, 0.45), HAY, rz=1.57, b=0)
        for k in range(2):                                                                           # two stalls on the left (clear of the ladder)
            y = -3.8 + k * 1.6; box(V((-3.1, y + 0.8, 0.7)), (1.6, 0.1, 1.3), PLANKD, b=0)
        box(V((-3.1, -4.6 + 0.0, 0.7)), (1.6, 0.1, 1.3), PLANKD, b=0)
        for k in range(2): box(V((-2.3, -3.8 + k * 1.6, 0.6)), (0.08, 1.4, 0.08), PLANKD, b=0)       # stall bars
        lathe([(0, -0.6), (0.62, -0.6), (0.72, -0.5), (0.74, 0.0), (0.72, 0.5), (0.62, 0.6), (0, 0.6)], HAYR, V((0, 0, 0)), 28).location = (2.6, -2.8, 0.75)
        bpy.context.scene.objects[-1].rotation_euler = (math.radians(90), 0, 0.4) if False else bpy.context.scene.objects[-1].rotation_euler
        for k in range(2): box(V((2.8, -1.0 + k * 0.0, 0.25 + k * 0.45)), (1.0, 0.5, 0.45), HAY, b=0)
        box(V((2.9, 2.0, 0.45)), (1.6, 0.7, 0.9), PLANKD, b=0)                                         # work bench + barrel
        cyl(V((2.2, 4.2, 0.45)), 0.3, 0.9, RUST, v=16)
        light(V((0, -1.0, 5.2)), (1.0, 0.85, 0.6), 600, size=0.3)
        cyl(V((0, -1.0, 5.2)), 0.08, 0.15, emis("bulb", (1, 0.85, 0.6), 10), v=10)
    O["barn_in"] = ("헛간 (문 열림)", "시골", lambda: barn_open(False))
    O["barn_cut"] = ("헛간 내부 (지붕·벽 걷은 단면)", "시골", lambda: barn_open(True))
    CAM["barn_in"] = (0.35, -1.25, 0.75); CAM["barn_cut"] = (1.0, -0.55, 0.75)
    for k in ["lamp_lit", "floodlight", "barrel_fire", "smoke", "neon"]: NIGHT.add(k)
    CAM.update({"lamp_lit": (0.9, -1.1, 0.95), "floodlight": (1.0, -0.9, 0.9), "smoke": (0.9, -1.1, 0.9), "crane": (0.75, -1.0, 0.75),
                "tank": (0.9, -1.0), "barn": (0.8, -1.1), "ladder": (0.9, -1.0), "water": (0.7, -1.1), "neon": (0.4, -1.2, 0.75),
                "barrel_fire": (0.9, -1.1, 0.8), "boat": (0.9, -1.0, 0.9), "bollard": (0.7, -1.1, 0.8), "haybales": (0.8, -1.1, 0.85)})
    return O

if __name__ == "__main__" and "render" in sys.argv:
    HERE = os.path.dirname(os.path.abspath(__file__))
    SRC = open(os.path.join(HERE, "maps", "zcity_v2.py")).read()
    G = {"__name__": "themes"}
    exec(SRC[:SRC.index("# ---------------------------------------------------------------- ground")], G)
    O = define(G)
    os.makedirs("/tmp/themes", exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x = 800; sc.render.resolution_y = 575
    sc.view_settings.view_transform = "Filmic"; sc.view_settings.look = "Medium High Contrast"
    sc.eevee.use_gtao = True; sc.eevee.taa_render_samples = 32; sc.eevee.use_soft_shadows = True; sc.eevee.use_bloom = True
    sc.eevee.shadow_cube_size = "1024"; sc.eevee.shadow_cascade_size = "2048"; sc.eevee.volumetric_tile_size = "4"
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    FIG = G["mat"]("fig", (0.95, 0.5, 0.15), grime=0)
    only = [a for a in sys.argv[sys.argv.index("--") + 1:] if a in O]
    for oid in (only or O):
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        name, cat, fn = O[oid]
        random.seed(1); fn()
        night = oid in NIGHT
        w.node_tree.nodes["Background"].inputs[0].default_value = (0.02, 0.025, 0.05, 1) if night else (0.55, 0.62, 0.72, 1)
        w.node_tree.nodes["Background"].inputs[1].default_value = 0.6 if night else 0.9
        vs = [o.matrix_world @ v.co for o in bpy.data.objects if o.type == "MESH" for v in o.data.vertices]
        mn = V((min(v.x for v in vs), min(v.y for v in vs), 0)); mx = V((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        if oid in EXTRA: EXTRA[oid]()
        if oid not in NOGROUND: G["box"](V((0, 0, -0.06)), (mx.x - mn.x + 18, mx.y - mn.y + 18, 0.1), G["ASPH"], b=0)
        G["cyl"](V((mn.x - 1.0, mn.y - 1.0, 0.9)), 0.25, 1.8, FIG, v=12); G["sph"](V((mn.x - 1.0, mn.y - 1.0, 1.95)), 0.2, FIG)
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 0.3 if night else 3.5; sc.collection.objects.link(sun)
        sun.data.color = (0.5, 0.6, 1.0) if night else (1, 0.97, 0.92); sun.data.angle = math.radians(3)
        sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
        ctr = (mn + mx) / 2; ctr.z = mx.z * 0.4; r = max((mx - mn).length, 6.0)
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
        cam.data.lens = 35
        cc = CAM.get(oid, (0.85, -1.05)); cx, cy = cc[0], cc[1]; r *= cc[2] if len(cc) > 2 else 1.0
        cam.location = ctr + V((r * cx, r * cy, r * 0.55))
        cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = "/tmp/themes/%s.png" % oid
        bpy.ops.render.render(write_still=True)
        print("RENDER", oid)
