# Pieces of the zombie map 「무너진 다리」, shared by the map builder (build_bridge.py) and the 제작 · 맵 catalogue
# (build_mapkit_extra.py) so the map is made of exactly what map makers can place.
# Each builder works at the origin (Blender: X along the piece, Y across, Z up, ground at z 0) through the host's own
# helpers:  H = {"box": f(centre, size, mat, rot=(rx, ry, rz)) -> obj, "cyl": f(centre, r, depth, mat, rot, v) -> obj,
#                "vis": f(obj) -> obj  (looks only, no collision), "M": {role: material}}
import bpy, math, random
from mathutils import Vector as V

def _b(H, c, s, m, rot=(0, 0, 0)): return H["box"](c, s, H["M"][m], rot)
def _c(H, c, r, d, m, rot=(0, 0, 0), v=12): return H["cyl"](c, r, d, H["M"][m], rot, v)
def _v(H, o): return H["vis"](o)

def deck(H, L=8.0, top=6.0, broken=False, columns=True, south_fence=True, north_fence=True, gap=None):
    """a highway deck segment: slab (1.2 thick, 12 wide) at `top`, asphalt, lane lines, parapets; optional broken +X end"""
    x0, x1 = -L / 2, L / 2
    _b(H, (0, 0, top - 0.6), (L, 12, 1.2), "conc")
    _v(H, _b(H, (0, 0, top + 0.02), (L, 9.4, 0.04), "asph"))
    for k in range(int(L / 4)):
        _v(H, _b(H, (x0 + 2 + k * 4, 0, top + 0.05), (2.2, 0.15, 0.01), "line"))
    for sy in (-1, 1): _v(H, _b(H, (0, sy * 4.4, top + 0.05), (L, 0.12, 0.01), "line"))
    for sy in (-1, 1):
        spans = [(x0, x1)]
        if gap and sy > 0: spans = [(x0, gap[0]), (gap[1], x1)]
        for a, b in spans:
            if b - a < 0.2: continue
            _b(H, ((a + b) / 2, sy * 5.8, top + 0.55), (b - a, 0.4, 1.1), "conc2")
            if (north_fence if sy > 0 else south_fence):            # chain-link on the parapet
                _b(H, ((a + b) / 2, sy * 5.8, top + 1.9), (b - a, 0.06, 1.6), "mesh")
                for k in range(int((b - a) / 3) + 1):
                    _v(H, _c(H, (a + (b - a) * k / max(1, int((b - a) / 3)), sy * 5.8, top + 1.9), 0.05, 1.6, "steel"))
    if columns:
        for sy in (-3.6, 3.6): _b(H, (0, sy, (top - 1.2) / 2), (1.3, 1.3, top - 1.2), "conc")
    if broken:                                                                          # jagged concrete, dangling rebar
        rnd = random.Random(11)
        for k in range(7):
            _v(H, _b(H, (x1 + rnd.uniform(0.1, 0.9), -5 + k * 1.6, top - 0.6 + rnd.uniform(-0.4, 0.2)),
                     (rnd.uniform(0.6, 1.4), 1.4, rnd.uniform(0.6, 1.1)), "conc", (rnd.uniform(-0.3, 0.3), rnd.uniform(-0.4, 0.4), 0)))
        for k in range(12):
            _v(H, _c(H, (x1 + 0.6, -5.2 + k * 0.95, top - 1.3), 0.04, rnd.uniform(1.2, 2.6), "rebar", (rnd.uniform(-0.3, 0.3), rnd.uniform(0.5, 1.2), 0), 5))

def pier_cap(H, cap=2.3, deck_under=4.8, columns=True):
    """the wide pier cap (8 x 10, top `cap`) with a guard rail along its +X edge and two columns up to the deck"""
    _b(H, (0, 0, cap / 2), (8.0, 10.0, cap), "conc2")
    _v(H, _b(H, (0, 0, cap + 0.02), (7.8, 9.8, 0.04), "stain"))
    for k in range(6): _v(H, _b(H, (3.85, -4.5 + k * 1.8, cap + 0.5), (0.06, 0.06, 1.0), "rail"))
    _v(H, _b(H, (3.85, 0, cap + 1.0), (0.06, 9.6, 0.06), "rail"))
    if columns:
        for sy in (-3.6, 3.6): _b(H, (-2.5, sy, (cap + deck_under) / 2), (1.3, 1.3, deck_under - cap), "conc")

def fallen_span(H, rise=2.3, run=10.6, width=10.0):
    """a fallen deck slab lying as a ramp: from (-run/2, rise) down to (+run/2, 0); asphalt, lane dashes, rebar at the foot"""
    ang = math.atan2(rise, run); Ls = run / math.cos(ang)
    _b(H, (0, 0, rise / 2 - 0.4 * math.cos(ang)), (Ls, width, 0.8), "conc", (0, ang, 0))
    _v(H, _b(H, (0, 0, rise / 2 + 0.02), (Ls, width * 0.78, 0.04), "asph", (0, ang, 0)))
    for k in range(3):
        xk = -run / 2 + 1 + k * 3.6
        _v(H, _b(H, (xk + 1.0, 0, rise * (0.5 - (xk + 1.0) / run) + 0.06), (2.0, 0.15, 0.01), "line", (0, ang, 0)))
    rnd = random.Random(5)
    for k in range(8):
        _v(H, _c(H, (run / 2 - 0.4, -width / 2 + 0.4 + k * (width - 0.8) / 7, 0.4), 0.04, 1.6, "rebar", (rnd.uniform(-0.5, 0.5), 1.3, 0), 5))
    _b(H, (-run / 2 + 3.4, width / 2 - 1.6, rise * (0.5 - (-run / 2 + 3.4) / run) + 0.55), (3.2, 0.4, 1.1), "conc2", (0, ang, 0))   # a piece of parapet still on it

def steel_stair(H, rise=3.7, run=11.0, width=1.8, top_side=0.0):
    """an emergency steel stair: landings at both ends, a sloped tread run, hand rails, a prop under its middle.
    Runs along +X from z 0 (landing at x < 0) up to z `rise` (landing at x > run); `top_side` adds a walkway off the top
    landing towards +Y."""
    sang = math.atan2(rise, run); sl = run / math.cos(sang)
    _b(H, (run / 2, 0, rise / 2 - 0.1), (sl, width, 0.2), "steel", (0, -sang, 0))
    _b(H, (-1.0, 0, -0.1), (2.0, width, 0.2), "steel")
    _b(H, (run + 1.4, 0, rise - 0.1), (2.8, width + 0.4, 0.2), "steel")
    if top_side > 0: _b(H, (run + 1.4, width / 2 + 0.2 + top_side / 2, rise - 0.1), (2.2, top_side, 0.2), "steel")   # a walkway off the top landing
    for sy in (-width / 2 - 0.2, width / 2 + 0.2):
        _v(H, _b(H, (run / 2, sy, rise / 2 + 0.9), (sl, 0.06, 0.06), "rail", (0, -sang, 0)))
        for k in range(8): _v(H, _c(H, (k * run / 7, sy, rise * k / 7 + 0.45), 0.03, 0.9, "rail"))
    n = int(sl / 0.32)
    for k in range(n):
        t = (k + 0.5) / n
        _v(H, _b(H, (run * t, 0, rise * t + 0.02), (0.08, width - 0.1, 0.04), "rust"))
    _v(H, _c(H, (run / 2, 0, rise / 4), 0.12, rise / 2, "steel"))

def flood_barrier(H, L=8.0):
    _b(H, (0, 0, 1.6), (L, 0.8, 3.2), "conc2")
    _v(H, _b(H, (0, 0, 3.25), (L, 0.9, 0.1), "liney"))
    for k in range(int(L / 2)):
        _v(H, _b(H, (-L / 2 + 1 + k * 2, -0.41, 0.4), (0.9, 0.02, 0.5), "liney", (0, 0, 0)))

def campfire(H):
    """stones round a fire, logs to sit on (the flames are the game's fire effect)"""
    _c(H, (0, 0, 0.12), 0.6, 0.24, "rock", (0, 0, 0), 8)
    _v(H, _c(H, (0, 0, 0.35), 0.32, 0.3, "fire", (0, 0, 0), 6))
    for k in range(5):
        _v(H, _b(H, (math.cos(k * 1.3) * 0.45, math.sin(k * 1.3) * 0.45, 0.3), (0.7, 0.12, 0.12), "wood", (0.4, 0, k * 1.3)))
    for a in (0.6, 2.4, 4.3): _b(H, (math.cos(a) * 1.6, math.sin(a) * 1.6, 0.2), (1.4, 0.32, 0.32), "wood", (0, 0, a + math.pi / 2))

def string_lights(H, L=9.0, h=2.4):
    for x in (-L / 2, L / 2): _c(H, (x, 0, h / 2), 0.05, h, "wood", (0, 0, 0), 6)
    for k in range(int(L) + 1):
        t = k / int(L); x = -L / 2 + L * t; z = h - 0.1 - 0.5 * math.sin(math.pi * t)
        _v(H, _c(H, (x, 0, z), 0.07, 0.12, "lamp", (0, 0, 0), 6))
    for k in range(int(L)):
        t0 = k / int(L); t1 = (k + 1) / int(L)
        xa = -L / 2 + L * t0; xb = -L / 2 + L * t1
        za = h - 0.05 - 0.5 * math.sin(math.pi * t0); zb = h - 0.05 - 0.5 * math.sin(math.pi * t1)
        _v(H, _c(H, ((xa + xb) / 2, 0, (za + zb) / 2), 0.01, math.hypot(xb - xa, zb - za), "dark", (0, math.pi / 2 - math.atan2(zb - za, xb - xa), 0), 4))

def rock_face(H, L=8.0, h=6.0, depth=3.0, seed=3):
    """a rough gorge wall: a slab of rock (solid box) with a lumpy skin (looks) on its -Y face"""
    _b(H, (0, 0, h / 2), (L, depth, h), "rock")
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=int(L * 3), y_subdivisions=int(h * 3), size=1, location=(0, -depth / 2 - 0.05, h / 2), rotation=(math.pi / 2, 0, 0))
    o = bpy.context.active_object; o.scale = (L, h, 1); bpy.ops.object.transform_apply(scale=True)
    tex = bpy.data.textures.new("rockn%d" % seed, "CLOUDS"); tex.noise_scale = 0.9; tex.noise_depth = 2
    md = o.modifiers.new("d", "DISPLACE"); md.texture = tex; md.strength = 0.9; md.mid_level = 0.3; md.direction = "NORMAL"
    bpy.ops.object.modifier_apply(modifier="d")
    for v in o.data.vertices:                                                         # keep the rim flush with the top / ends
        e = min(abs(v.co.z - 0) , abs(v.co.z - h), abs(v.co.x + L / 2), abs(v.co.x - L / 2))
        if e < 0.4: v.co.y = -depth / 2 - 0.02
    for p in o.data.polygons: p.use_smooth = True
    o.data.materials.append(H["M"]["rock"]); _v(H, o)
    return o

def trailer(H):
    """a white box trailer on a twin axle"""
    _b(H, (0, 0, 1.9), (9.0, 2.6, 2.9), "police")
    _v(H, _b(H, (0, -1.31, 2.4), (8.4, 0.02, 0.4), "line"))
    for x in (2.6, 3.9):
        for sy in (-1.0, 1.0): _c(H, (x, sy, 0.48), 0.48, 0.3, "tire", (math.pi / 2, 0, 0), 14)
    _b(H, (-3.6, 0, 0.6), (0.2, 2.2, 1.0), "steel")

def heli_pad(H, r=3.2):
    """a painted landing pad on a dark slab, a red flare at each corner"""
    a = r * 1.17
    _b(H, (0, 0, 0.08), (2 * a, 2 * a, 0.16), "padbase")
    _v(H, _c(H, (0, 0, 0.17), r, 0.02, "hpad", (0, 0, 0), 32)); _v(H, _c(H, (0, 0, 0.18), r - 0.3, 0.02, "padbase", (0, 0, 0), 32))
    for (dx, dy, sx, sy) in ((-0.9, 0, 0.35, 2.4), (0.9, 0, 0.35, 2.4), (0, 0, 1.5, 0.35)): _v(H, _b(H, (dx, dy, 0.2), (sx, sy, 0.01), "hpad"))
    for sx in (-1, 1):
        for sy in (-1, 1): _v(H, _c(H, (sx * (a - 0.35), sy * (a - 0.35), 0.3), 0.12, 0.3, "flare", (0, 0, 0), 8))

def _wall(H, axis, at, a0, a1, z0, z1, m, gaps=(), t=0.25):
    """a wall on the line `axis` = at (x: runs along y, y: runs along x) from a0 to a1 with openings [(g0, g1, sill, top)]"""
    cuts = sorted(gaps); pos = a0
    def seg(b0, b1, c0, c1):
        if b1 - b0 < 0.01 or c1 - c0 < 0.01: return
        if axis == "x": _b(H, (at, (b0 + b1) / 2, (c0 + c1) / 2), (t, b1 - b0, c1 - c0), m)
        else: _b(H, ((b0 + b1) / 2, at, (c0 + c1) / 2), (b1 - b0, t, c1 - c0), m)
    for (g0, g1, sill, top) in cuts:
        seg(pos, g0, z0, z1); seg(g0, g1, z0, sill); seg(g0, g1, top, z1); pos = g1
    seg(pos, a1, z0, z1)

def guard_house(H, w=6.0, d=5.0, h=2.8):
    """a checkpoint guard house you can go into: door on -Y, a low window to climb through on +X, a look-out window on -X"""
    t = 0.25; x0, x1, y0, y1 = -w / 2, w / 2, -d / 2, d / 2
    _b(H, (0, 0, 0.06), (w - 0.1, d - 0.1, 0.12), "conc2")                                  # floor
    _wall(H, "y", y0 + t / 2, x0, x1, 0, h, "guard", [(-1.0, 1.0, 0.0, 2.5)])               # front: door 2 m wide, 2.5 high (smaller and the navmesh does not pass: 0.25 m cells, 1.8 m agent)
    _wall(H, "y", y1 - t / 2, x0, x1, 0, h, "guard")
    _wall(H, "x", x1 - t / 2, y0 + t, y1 - t, 0, h, "guard", [(-1.0, 1.0, 0.9, 2.2)])       # low window (zombies climb in)
    _wall(H, "x", x0 + t / 2, y0 + t, y1 - t, 0, h, "guard", [(-0.7, 0.7, 1.0, 2.1)])       # look-out window
    _b(H, (0, 0, h + 0.09), (w + 0.5, d + 0.5, 0.18), "conc2")                              # roof
    _v(H, _b(H, (0, y0 - 0.02, 2.66), (2.2, 0.04, 0.2), "liney"))                           # sign board over the door
    _b(H, (x0 + 1.1, y1 - 0.75, 0.5), (1.5, 0.7, 0.76), "wood"); _v(H, _b(H, (x0 + 1.1, y1 - 0.75, 0.9), (0.5, 0.35, 0.04), "dark"))   # desk + radio
    _b(H, (x1 - 0.8, y1 - 0.6, 0.95), (0.9, 0.45, 1.7), "steel")                            # locker
    _b(H, (x0 + 0.75, y0 + 1.5, 0.32), (0.8, 1.9, 0.4), "tarp")                             # cot
    _v(H, _b(H, (0, 0, h - 0.03), (1.0, 0.16, 0.05), "lamp"))

def service_room(H, w=5.6, d=4.7, h=2.8):
    """a pier maintenance room at ground level: door on -Y, a low window on +X; pipes, a valve cabinet, a work bench"""
    t = 0.25; x0, x1, y0, y1 = -w / 2, w / 2, -d / 2, d / 2
    _b(H, (0, 0, 0.06), (w - 0.1, d - 0.1, 0.12), "conc2")
    _wall(H, "y", y0 + t / 2, x0, x1, 0, h, "conc", [(-1.0, 1.0, 0.0, 2.5)])
    _wall(H, "y", y1 - t / 2, x0, x1, 0, h, "conc")
    _wall(H, "x", x1 - t / 2, y0 + t, y1 - t, 0, h, "conc", [(-1.0, 1.0, 0.9, 2.1)])
    _wall(H, "x", x0 + t / 2, y0 + t, y1 - t, 0, h, "conc")
    _b(H, (0, 0, h + 0.1), (w, d, 0.2), "conc2")
    _v(H, _b(H, (0, y0 - 0.02, 2.66), (2.2, 0.04, 0.2), "liney"))
    for k in range(3): _v(H, _c(H, (0, y1 - 0.42 - k * 0.02, 1.5 + k * 0.32), 0.09, w - 0.6, "rust", (0, math.pi / 2, 0), 8))      # pipes along the back wall
    _v(H, _c(H, (x0 + 1.2, y1 - 0.42, 1.0), 0.09, 1.8, "rust", (0, 0, 0), 8)); _v(H, _c(H, (x0 + 1.2, y1 - 0.55, 1.5), 0.2, 0.05, "flare", (math.pi / 2, 0, 0), 10))
    _b(H, (x0 + 0.6, y0 + 1.3, 0.95), (0.6, 1.3, 1.7), "steel")                             # valve / fuse cabinet
    _b(H, (x1 - 1.6, y1 - 0.85, 0.5), (1.8, 0.7, 0.78), "wood")                             # work bench (under the pipes)
    _v(H, _b(H, (0, 0, h - 0.03), (1.0, 0.16, 0.05), "lamp"))

def open_container(H, L=6.0, w=2.5, h=2.6):
    """a shipping container with both ends open: walk (or run) through it; the door leaves stand open at each end"""
    t = 0.1
    _b(H, (0, 0, 0.07), (L, w, 0.14), "wood")                                               # plank floor
    for sy in (-1, 1):
        _b(H, (0, sy * (w / 2 - t / 2), h / 2), (L, t, h), "cont")
        for k in range(int(L / 0.5)): _v(H, _b(H, (-L / 2 + 0.25 + k * 0.5, sy * (w / 2 + 0.02), h / 2), (0.12, 0.04, h - 0.3), "cont"))     # corrugation
    _b(H, (0, 0, h - t / 2), (L, w, t), "cont")
    for sx in (-1, 1):
        for sy in (-1, 1):                                                                  # door leaves swung right back along the sides
            _b(H, (sx * (L / 2 - 0.62), sy * (w / 2 + 0.1), h / 2), (1.2, 0.06, h - 0.2), "cont")
            _v(H, _c(H, (sx * (L / 2 - 0.62), sy * (w / 2 + 0.15), h / 2), 0.025, h - 0.4, "rail", (0, 0, 0), 6))

def palette(mat):
    """the colours of the pieces; `mat(name, rgb, rough, metal, emit)` from the host"""
    return {"conc": mat("conc", (0.6, 0.59, 0.56), 0.85), "conc2": mat("conc2", (0.48, 0.47, 0.45), 0.85),
            "asph": mat("asph", (0.22, 0.22, 0.23), 0.9), "line": mat("line", (0.92, 0.88, 0.7), 0.7), "liney": mat("liney", (0.9, 0.7, 0.15), 0.7),
            "rebar": mat("rebar", (0.42, 0.24, 0.14), 0.6, 0.5), "steel": mat("steel", (0.36, 0.37, 0.4), 0.45, 0.7),
            "rail": mat("rail", (0.7, 0.7, 0.72), 0.4, 0.8), "rust": mat("rust", (0.45, 0.28, 0.16), 0.8, 0.3),
            "rock": mat("rock", (0.45, 0.42, 0.38), 0.9), "stain": mat("capstain", (0.5, 0.48, 0.44), 0.9),
            "mesh": mat("mesh", (0.5, 0.52, 0.5), 0.6, 0.6), "wood": mat("wood", (0.5, 0.36, 0.22), 0.85),
            "fire": mat("fire", (1.0, 0.55, 0.15), 0.5, 0.0, 6.0), "lamp": mat("lamp", (1.0, 0.92, 0.75), 0.5, 0.0, 5.0),
            "dark": mat("darkwire", (0.1, 0.1, 0.1), 0.8), "police": mat("trailer", (0.9, 0.9, 0.92), 0.4, 0.2),
            "tire": mat("tire", (0.07, 0.07, 0.07), 0.9), "padbase": mat("padbase", (0.2, 0.21, 0.22), 0.8),
            "guard": mat("guardwall", (0.62, 0.6, 0.5), 0.85), "tarp": mat("tarp", (0.34, 0.4, 0.3), 0.9),
            "cont": mat("contopen", (0.2, 0.36, 0.42), 0.6, 0.4),
            "hpad": mat("hpad", (0.95, 0.95, 0.9), 0.6), "flare": mat("flare", (1.0, 0.15, 0.1), 0.5, 0.0, 8.0)}
