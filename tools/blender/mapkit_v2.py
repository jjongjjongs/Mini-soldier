# 제작 · 맵 objects, 2nd batch (open / climbable): containers with doors open + stacked with steel stairs, a shop you can
# walk into, an empty warehouse, a watchtower, walls with a door / window, concrete stairs, a footbridge.
# Same materials / bevels as the ruined-downtown builders. Used by build_mapkit.py (export) and, for the mockup:
#   blender -b --python tools/blender/mapkit_v2.py -- render     -> /tmp/mk2/<id>.png (3/4 view, a 1.8 m figure for scale)
import bpy, math, os, random, re, sys
from mathutils import Vector as V

CAM2 = {}                          # a second mockup angle (-- render alt)
CAM = {}                           # id -> camera direction (x, y) for the mockup render (default: from -y / +x)
def define(g):
    box, cyl, mat = g["box"], g["cyl"], g["mat"]
    g.setdefault("SLOPES", [])
    def slope(start, rz, run, rise, width, z0=0.0):
        """the game puts an invisible wedge here, through the front edge of every step: smooth to walk, bots path over it"""
        g["SLOPES"].append([round(start.x, 3), round(start.y, 3), round(z0, 3), round(rz, 4), round(run, 3), round(rise, 3), round(width, 3)])
    CONC, CONC2, STEEL, BLK, HOLE, GLASS, FRAME, WOOD = g["CONC"], g["CONC2"], g["STEEL"], g["BLK"], g["HOLE"], g["GLASS"], g["FRAME"], mat("wood", (0.4, 0.3, 0.2))
    CONT = g["CONT"]; YEL = g["YELLOW"]; BRICK = g["BRICK"]; PL = g["PLAST"]; AWN = g["AWN"]; WHITE = g["WHITE"]
    RUSTR = mat("rustroof", (0.45, 0.42, 0.38), 0.7, 0.4, grime=0.5)

    def container_shell(c, m, rz=0.0, door_open=True, ribs=True, both=False):
        """a 6 x 2.4 x 2.6 m box container, walls 8 cm: floor, roof, sides, closed back, doors at +x
        (both: doors at both ends, swung open - a tunnel you can run through)"""
        L, W, H, t = 6.0, 2.4, 2.6, 0.08
        f = V((math.cos(rz), math.sin(rz), 0)); s = V((-math.sin(rz), math.cos(rz), 0))
        box(c + V((0, 0, t / 2)), (L, W, t), m, rz=rz, b=0)                                   # floor
        box(c + V((0, 0, H - t / 2)), (L, W, t), m, rz=rz, b=0)                               # roof
        for sd in (-1, 1): box(c + s * sd * (W / 2 - t / 2) + V((0, 0, H / 2)), (L, t, H), m, rz=rz, b=0)   # side walls
        if not both: box(c - f * (L / 2 - t / 2) + V((0, 0, H / 2)), (t, W, H), m, rz=rz, b=0)            # back
        box(c + V((0, 0, 0.09)), (L - 0.2, W - 0.2, 0.02), mat("cfloor", (0.32, 0.26, 0.2)), rz=rz, b=0)   # plank floor
        if ribs:
            for k in range(10):
                for sd in (-1, 1): box(c + f * (-2.7 + k * 0.6) + s * sd * (W / 2 + 0.02) + V((0, 0, H / 2)), (0.18, 0.04, H - 0.2), m, rz=rz, b=0)
        dw = W / 2 - 0.02
        for e, sd in [(e, sd) for e in ((1, -1) if both else (1,)) for sd in (-1, 1)]:   # the door leaves (each end)
            f = V((math.cos(rz), math.sin(rz), 0)) * e
            hinge = c + f * (L / 2) + s * sd * (W / 2)
            if door_open:                                                                     # swung right round against the side
                p = hinge + s * sd * 0.06 - f * (dw / 2) + V((0, 0, H / 2)) + f * 0.0
                box(p + s * sd * 0.02, (dw, 0.05, H - 0.1), m, rz=rz, b=0)
                for k in range(3): box(p + s * sd * 0.05 + f * (-dw / 2 + 0.2 + k * 0.45), (0.04, 0.04, H - 0.3), STEEL, rz=rz, b=0)   # lock bars
            else:
                box(hinge - s * sd * (dw / 2) + V((0, 0, H / 2)), (0.05, dw, H - 0.1), m, rz=rz, b=0)

    def steel_stairs(base, rise, rz=0.0, width=1.0, run_per=0.28, step=0.2):
        """open steel stair along +x (local), from base up `rise` m, with stringers and a hand rail"""
        n = int(round(rise / step)); f = V((math.cos(rz), math.sin(rz), 0)); s = V((-math.sin(rz), math.cos(rz), 0))
        for k in range(n):
            box(base + f * (k * run_per + run_per / 2) + V((0, 0, (k + 1) * step - 0.03)), (run_per + 0.02, width, 0.05), STEEL, rz=rz, b=0)
        L = n * run_per; ang = math.atan2(rise, L); Ls = math.hypot(rise, L)
        slope(base - f * run_per + V((0, 0, 0)), rz, L, n * step, width, base.z)
        for sd in (-1, 1):
            mid = base + f * (L / 2) + s * sd * (width / 2 + 0.03) + V((0, 0, rise / 2))
            box(mid, (Ls, 0.04, 0.18), YEL, rz=rz, ry=-ang, b=0)                              # stringer
            box(mid + V((0, 0, 0.95)), (Ls, 0.04, 0.04), YEL, rz=rz, ry=-ang, b=0)            # hand rail
            for k in range(0, n, 4): box(base + f * (k * run_per) + s * sd * (width / 2 + 0.03) + V((0, 0, k * step + 0.5)), (0.04, 0.04, 1.0), YEL, rz=rz, b=0)

    def stair_block(base, rise, width, rz=0.0, m=None, walls=True):
        """solid concrete stairs along +x rising `rise` (0.2 m steps, 0.3 m tread) with low side walls"""
        m = m or CONC; n = int(round(rise / 0.2)); f = V((math.cos(rz), math.sin(rz), 0)); s = V((-math.sin(rz), math.cos(rz), 0))
        for k in range(n):
            h = (k + 1) * 0.2
            box(base + f * (k * 0.3 + 0.15) + V((0, 0, h / 2)), (0.3, width, h), m, rz=rz, b=0)
        if walls:
            L = n * 0.3
            for sd in (-1, 1):
                for k in range(n):
                    h = (k + 1) * 0.2 + 0.9
                    box(base + f * (k * 0.3 + 0.15) + s * sd * (width / 2 + 0.1) + V((0, 0, h / 2)), (0.3, 0.2, h), CONC2, rz=rz, b=0)
        return n * 0.3

    def prism(pts2, y0, y1, m, name="prism"):
        """a solid from an outline in the x-z plane (pts2 [(x, z)...] counter-clockwise), between y0 and y1"""
        me = bpy.data.meshes.new(name); n = len(pts2)
        vs = [(x, y0, z) for x, z in pts2] + [(x, y1, z) for x, z in pts2]
        fs = [list(range(n))[::-1], [n + i for i in range(n)]] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
        me.from_pydata(vs, [], fs); me.update()
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(m)
        return o

    def stair_v2(x0, rise, width, top_len=2.2):
        """concrete stairs along +x: treads with a dark nosing, smooth sloped side walls with a steel hand rail on top,
        a landing slab on columns (open underneath) with rails on its far sides"""
        n = int(round(rise / 0.2)); tr = 0.3; L = n * tr
        slope(V((x0 - tr, 0, 0)), 0.0, L, n * 0.2, width)
        NOSE = mat("nosing", (0.2, 0.2, 0.21), 0.6, 0.3, grime=0.2)
        for k in range(n):
            h = (k + 1) * 0.2
            box(V((x0 + k * tr + tr / 2, 0, h / 2)), (tr, width, h), CONC, b=0)
            box(V((x0 + k * tr + 0.03, 0, h + 0.005)), (0.06, width, 0.02), NOSE, b=0)
        wt = 0.18
        for sd in (-1, 1):
            y = sd * (width / 2 + wt / 2)
            prism([(x0, 0), (x0 + L, 0), (x0 + L, rise + 0.9), (x0, 0.9)], y - wt / 2, y + wt / 2, CONC2)
            box(V((x0, y, 0.45)), (0.25, wt + 0.04, 0.9), CONC2, b=0)                          # end cap
            ang = math.atan2(rise, L); mid = V((x0 + L / 2, y, rise / 2 + 1.0))
            box(mid, (math.hypot(L, rise), 0.05, 0.05), STEEL, ry=-ang, b=0)                   # hand rail
            for k in range(0, n + 1, 5): box(V((x0 + k * tr, y, k * 0.2 + 0.95)), (0.04, 0.04, 0.12), STEEL, b=0)
        lx = x0 + L + top_len / 2                                                              # landing
        box(V((lx, 0, rise - 0.15)), (top_len, width + 2 * wt, 0.3), CONC, b=0.03)
        for cx in (lx - top_len / 2 + 0.2, lx + top_len / 2 - 0.2):
            for cy in (-1, 1): box(V((cx, cy * (width / 2 + wt / 2), (rise - 0.3) / 2)), (0.3, 0.3, rise - 0.3), CONC2, b=0)
        for sd in (-1, 1): rail(V((x0 + L, sd * (width / 2 + wt / 2), rise)), V((lx + top_len / 2, sd * (width / 2 + wt / 2), rise)), 1.0)
        return L

    def rail(a, b_, h=1.0, m=None, post=1.5):
        # "rail": thin but solid in the game (the export keeps rails colliding)
        m = m or mat("rail", (0.55, 0.56, 0.58), 0.35, 0.8, grime=0.3); d = b_ - a; L = d.length; yaw = math.atan2(d.y, d.x)
        box((a + b_) / 2 + V((0, 0, h)), (L, 0.05, 0.05), m, rz=yaw, b=0)
        box((a + b_) / 2 + V((0, 0, h * 0.5)), (L, 0.03, 0.03), m, rz=yaw, b=0)
        n = max(1, int(L / post))
        for k in range(n + 1): box(a + d * (k / n) + V((0, 0, h / 2)), (0.05, 0.05, h), m, b=0)

    O = {}
    # ---------------------------------------------------------------- containers
    def container_open(): container_shell(V((0, 0, 0)), CONT[1])
    O["container_open"] = ("컨테이너 (문 열림)", "엄폐물", "k2", container_open)
    def container_through(): container_shell(V((0, 0, 0)), CONT[0], both=True)
    O["container_through"] = ("컨테이너 (앞뒤 열림)", "엄폐물", "k1", container_through)
    CAM["container_through"] = (1.1, 0.75)
    CAM["container_open"] = (1.1, 0.75)
    def container_stack():
        container_shell(V((0, 0, 0)), CONT[0], door_open=False)
        container_shell(V((0, 0, 2.6)), CONT[2], door_open=True)
        for x in (-2.9, 2.9):                                                                # corner castings
            for y in (-1.15, 1.15): box(V((x, y, 2.6)), (0.2, 0.2, 0.16), BLK, b=0)
        steel_stairs(V((6.48, 1.95, 0)), 5.2, rz=math.pi, width=1.4)                           # along the long side (1.4 m: bots path up it)
        box(V((-1.9, 1.95, 5.17)), (2.2, 1.4, 0.06), STEEL, b=0)                              # landing beside the roof, step across
        rail(V((-3.0, 2.65, 5.2)), V((-0.8, 2.65, 5.2))); rail(V((-3.0, 1.25, 5.2)), V((-3.0, 2.65, 5.2)))
        rail(V((-3.0, -1.2, 5.2)), V((3.0, -1.2, 5.2)))                                       # rail round the roof (stair corner open)
        rail(V((3.0, -1.2, 5.2)), V((3.0, 1.2, 5.2))); rail(V((3.0, 1.2, 5.2)), V((-0.8, 1.2, 5.2)))
    CAM["container_stack"] = (0.6, 1.0)
    O["container_stack"] = ("컨테이너 2단 + 계단", "엄폐물", "k1", container_stack)
    # ---------------------------------------------------------------- buildings you can enter
    def shop_open():
        W, D, H1, H = 9.0, 8.0, 3.4, 6.8; t = 0.25
        box(V((0, 0, 0.02)), (W, D, 0.04), mat("tile", (0.62, 0.6, 0.55), grime=0.3), b=0)               # floor (flush: no lip to trip on)
        box(V((0, -D / 2 + t / 2, H1 / 2)), (W, t, H1), BRICK, b=0)                             # back wall (y-)
        for sx in (-1, 1): box(V((sx * (W / 2 - t / 2), 0, H1 / 2)), (t, D, H1), BRICK, b=0)    # side walls
        for x in (-W / 2 + 0.3, -1.4, 1.4, W / 2 - 0.3): box(V((x, D / 2 - 0.25, H1 / 2)), (0.5, 0.5, H1), CONC, b=0)   # front pillars, open shopfront
        box(V((0, 0, H1 + (H - H1) / 2)), (W, D, H - H1), BRICK, b=0.05)                      # 2F (solid, windows)
        box(V((0, 0, H + 0.3)), (W + 0.1, D + 0.1, 0.6), CONC2, b=0.04)
        for x in (-3, 0, 3):
            box(V((x, D / 2 + 0.02, H1 + 1.7)), (1.5, 0.14, 1.9), FRAME, b=0); box(V((x, D / 2 + 0.05, H1 + 1.7)), (1.3, 0.1, 1.7), GLASS, b=0)
        aw = box(V((0, D / 2 + 0.9, H1 - 0.2)), (W * 0.9, 1.8, 0.1), AWN[1], rx=0.35, b=0)    # awning
        box(V((0, D / 2 + 0.1, H1 + 0.2)), (W * 0.6, 0.15, 0.6), g["SIGND"], b=0)
        box(V((-2.0, 0.8, 0.6)), (3.0, 0.8, 1.0), WOOD, b=0.03)                               # counter
        for k in range(3):                                                                    # shelves on the back wall
            box(V((0, -D / 2 + 0.6, 0.5 + k * 0.7)), (W * 0.8, 0.6, 0.06), STEEL, b=0)
            for j in range(10):
                if random.random() < 0.7: box(V((-3.4 + j * 0.75, -D / 2 + 0.6, 0.7 + k * 0.7)), (0.3, 0.3, 0.35), random.choice(AWN + [WHITE]), b=0)
        for x in (-W / 2 + 0.3 + 0.4, W / 2 - 0.3 - 0.4): box(V((x, 2.4, 0.55)), (0.6, 2.6, 0.9), STEEL, b=0)   # side racks (cover inside)
    CAM["shop_open"] = (0.55, 1.15)
    O["shop_open"] = ("들어가는 상가", "건물", "brick", shop_open)
    def warehouse():
        W, D, H = 16.0, 11.0, 6.0; t = 0.3; dw, dh = 4.5, 4.2
        box(V((0, 0, 0.05)), (W, D, 0.1), CONC2, b=0)
        for sy in (-1, 1):                                                                    # long walls with a row of high windows
            box(V((0, sy * (D / 2 - t / 2), H / 2)), (W, t, H), PL[1], b=0)
            for k in range(6): box(V((-6.25 + k * 2.5, sy * (D / 2 + 0.01), H - 1.0)), (1.6, 0.06, 0.7), GLASS, b=0)
        # end walls with a big door opening each (walk / drive straight through)
        for sx in (-1, 1):
            x = sx * (W / 2 - t / 2)
            side = (D - dw) / 2
            for sy in (-1, 1): box(V((x, sy * (dw / 2 + side / 2), H / 2)), (t, side, H), PL[1], b=0)
            box(V((x, 0, dh + (H - dh) / 2)), (t, dw, H - dh), PL[1], b=0)
            box(V((x + sx * 0.05, 0, dh + 0.15)), (0.12, dw + 0.4, 0.3), YEL, b=0)            # door header stripe
            box(V((x + sx * 0.2, dw / 2 + 0.6, dh - 0.4)), (0.1, 1.0, 0.8), mat("shutter", (0.55, 0.56, 0.57), 0.5, 0.6, grime=0.5), b=0)   # rolled-up shutter box
        for k in range(9):                                                                   # pitched corrugated roof
            for sy in (-1, 1): box(V((-W / 2 + 0.9 + k * 1.78, sy * D / 4, H + 0.55)), (1.8, D / 2 + 0.3, 0.06), RUSTR, rx=-sy * 0.2, b=0)
        for k in range(4): box(V((-W / 2 + 3 + k * 3.3, 0, H - 0.2)), (0.25, D, 0.35), STEEL, b=0)   # roof trusses
        for (x, y) in [(-4.5, -3.5), (-3.3, -3.5), (5, 3.2)]: box(V((x, y, 0.6)), (1.2, 1.2, 1.2), mat("crate", (0.55, 0.40, 0.24), grime=0.4), b=0.05)
        box(V((3.0, -3.6, 0.55)), (3.0, 1.2, 1.0), STEEL, b=0)
    CAM["warehouse"] = (1.15, 0.5)
    O["warehouse"] = ("빈 창고", "건물", "pl2", warehouse)
    def watchtower():
        h = 4.0; s_ = 3.2
        for x in (-1, 1):
            for y in (-1, 1): box(V((x * s_ / 2, y * s_ / 2, h / 2)), (0.25, 0.25, h), WOOD, b=0)   # legs
        for y in (-1, 1): box(V((0, y * s_ / 2, h * 0.45)), (s_ * 1.3, 0.08, 0.15), WOOD, ry=0.9, b=0)   # cross braces
        box(V((0, 0, h)), (s_ + 0.4, s_ + 0.4, 0.2), WOOD, b=0)                               # platform
        for (a, b_) in [((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-0.25, 1))]:       # waist-high walls (stair gap at the back left)
            pa = V((a[0] * (s_ / 2 + 0.2), a[1] * (s_ / 2 + 0.2), h + 0.55)); pb = V((b_[0] * (s_ / 2 + 0.2), b_[1] * (s_ / 2 + 0.2), h + 0.55))
            d = pb - pa; box((pa + pb) / 2, (d.length + 0.1, 0.1, 1.0), WOOD, rz=math.atan2(d.y, d.x), b=0)
        for x in (-1, 1):
            for y in (-1, 1): box(V((x * s_ / 2, y * s_ / 2, h + 1.6)), (0.12, 0.12, 2.2), WOOD, b=0)   # roof posts
        box(V((0, 0, h + 2.75)), (s_ + 1.0, s_ + 1.0, 0.12), RUSTR, b=0)                       # roof
        box(V((1.0, -1.0, h + 2.4)), (0.6, 0.3, 0.4), BLK, b=0)                                # searchlight
        steel_stairs(V((-s_ / 2 - 0.2 - 5.6, s_ / 2 - 0.75, 0)), h, rz=0.0, width=1.4, run_per=0.28, step=0.2)   # up to the open side
    O["watchtower"] = ("감시탑", "건물", "wood", watchtower)
    # ---------------------------------------------------------------- walls with openings
    def wall_door():
        L, H, t = 4.0, 3.0, 0.3; dw, dh = 1.5, 2.3                                           # 1.5 m: wide enough for the bots' navmesh
        side = (L - dw) / 2
        for sx in (-1, 1): box(V((sx * (dw / 2 + side / 2), 0, H / 2)), (side, t, H), CONC2, b=0)
        box(V((0, 0, dh + (H - dh) / 2)), (dw, t, H - dh), CONC2, b=0)
        box(V((0, 0, H + 0.06)), (L + 0.1, t + 0.1, 0.12), CONC, b=0)
        for sx in (-1, 1): box(V((sx * (dw / 2 + 0.04), 0, dh / 2)), (0.08, t + 0.04, dh), FRAME, b=0)
    O["wall_door"] = ("문 뚫린 벽", "벽·담", "conc2", wall_door)
    def wall_window():
        L, H, t = 4.0, 3.0, 0.3; ww, wh, wz = 1.6, 1.1, 1.0
        side = (L - ww) / 2
        for sx in (-1, 1): box(V((sx * (ww / 2 + side / 2), 0, H / 2)), (side, t, H), BRICK, b=0)
        box(V((0, 0, wz / 2)), (ww, t, wz), BRICK, b=0)
        box(V((0, 0, wz + wh + (H - wz - wh) / 2)), (ww, t, H - wz - wh), BRICK, b=0)
        box(V((0, 0, wz - 0.04)), (ww + 0.2, t + 0.12, 0.08), CONC, b=0)                      # sill
        box(V((0, 0, H + 0.05)), (L + 0.1, t + 0.08, 0.1), CONC, b=0)
    O["wall_window"] = ("창문 뚫린 벽", "벽·담", "brick", wall_window)
    # ---------------------------------------------------------------- stairs / footbridge
    def stairs(): stair_v2(-3.5, 3.2, 1.8)                                                 # 3.2 m = a 2F floor / container top
    CAM["stairs"] = (-1.05, -0.75); CAM2["stairs"] = (0.9, 0.9)
    CAM2["container_through"] = (1.3, 0.12)
    O["stairs"] = ("계단", "바닥·도로", "conc", stairs)
    def footbridge():
        h, span, w = 4.2, 10.0, 3.0
        box(V((0, 0, h - 0.2)), (span, w, 0.4), CONC, b=0.04)                                  # deck
        for sy in (-1, 1): rail(V((-span / 2, sy * (w / 2 - 0.05), h)), V((span / 2, sy * (w / 2 - 0.05), h)), 1.1)
        for sx in (-1, 1):
            for sy in (-1, 1): box(V((sx * (span / 2 - 0.5), sy * (w / 2 - 0.4), (h - 0.4) / 2)), (0.5, 0.5, h - 0.4), CONC2, b=0)   # pillars
            # stairs down both ends (along x, away from the deck)
            n = int(round(h / 0.2)); L = n * 0.3
            slope(V((sx * (span / 2 + L + 0.3), 0, 0)), math.pi if sx > 0 else 0.0, L, h, w * 0.8)
            for k in range(n):
                hk = h - (k + 1) * 0.2 + 0.2
                cx = sx * (span / 2 + k * 0.3 + 0.15)
                box(V((cx, 0, hk - 0.1)), (0.3, w * 0.8, 0.2), CONC, b=0)
            for sy in (-1, 1): rail(V((sx * span / 2, sy * (w * 0.4), h)), V((sx * (span / 2 + L), sy * (w * 0.4), 0.2)), 1.0, post=1.2)
            box(V((sx * (span / 2 + L / 2), 0, h / 2 - 0.3)), (L, w * 0.5, 0.25), CONC2, ry=sx * math.atan2(h, L), b=0)   # stringer under the steps
        box(V((0, -w / 2 - 0.01, h - 0.2)), (span, 0.04, 0.4), YEL, b=0); box(V((0, w / 2 + 0.01, h - 0.2)), (span, 0.04, 0.4), YEL, b=0)
    O["footbridge"] = ("육교", "바닥·도로", "conc", footbridge)
    return O

if __name__ == "__main__" and "render" in sys.argv:
    HERE = os.path.dirname(os.path.abspath(__file__))
    SRC = open(os.path.join(HERE, "maps", "zcity_v2.py")).read()
    G = {"__name__": "mk2"}
    exec(SRC[:SRC.index("# ---------------------------------------------------------------- ground")], G)
    for fn in ("sandbags",):
        m = re.search(r"^def %s\(.*?(?=^\S)" % fn, SRC, re.S | re.M); exec(m.group(0), G)
    random.seed(4)
    O = define(G)
    if "v3" in sys.argv:                                  # the 3rd batch's mockup
        sys.path.insert(0, HERE); import mapkit_v3
        O = mapkit_v3.define(G); CAM.update(mapkit_v3.CAM)
    os.makedirs("/tmp/mk2", exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x = 900; sc.render.resolution_y = 640
    sc.view_settings.view_transform = "Filmic"; sc.view_settings.look = "Medium High Contrast"
    sc.eevee.use_gtao = True; sc.eevee.taa_render_samples = 32; sc.eevee.use_soft_shadows = True
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.72, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    which = [a for a in sys.argv[sys.argv.index("--") + 1:] if a not in ("render", "alt", "v3")] or list(O.keys())
    FIG = G["mat"]("fig", (0.95, 0.5, 0.15), grime=0)
    for oid in which:
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        name, cat, main, fn = O[oid]
        fn()
        vs = [o.matrix_world @ v.co for o in bpy.data.objects if o.type == "MESH" for v in o.data.vertices]
        mn = V((min(v.x for v in vs), min(v.y for v in vs), 0)); mx = V((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        G["box"](V((0, 0, -0.05)), (mx.x - mn.x + 14, mx.y - mn.y + 14, 0.1), G["ASPH"], b=0)
        G["cyl"](V((mn.x - 1.0, mn.y - 1.0, 0.9)), 0.25, 1.8, FIG, v=12)                    # 1.8 m figure for scale
        G["sph"](V((mn.x - 1.0, mn.y - 1.0, 1.95)), 0.2, FIG)
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.5; sc.collection.objects.link(sun)
        sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
        ctr = (mn + mx) / 2; ctr.z = mx.z * 0.35
        r = max((mx - mn).length, 6.0)
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
        cam.data.lens = 35
        cx, cy = (CAM2 if "alt" in sys.argv else CAM).get(oid, (0.85, -1.05))
        cam.location = ctr + V((r * cx, r * cy, r * 0.65))
        cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = "/tmp/mk2/%s%s.png" % (oid, "_2" if "alt" in sys.argv else "")
        bpy.ops.render.render(write_still=True)
        print("RENDER", oid)
