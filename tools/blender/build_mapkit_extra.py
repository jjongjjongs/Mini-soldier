# Adds to the 제작 · 맵 catalogue the pieces the built-in maps are made of (so map makers can use them too):
#   산사 (temple): hanok halls / pavilion / gates / bell pavilion (build_hanok.py), stone pagoda, stone lantern, pine, bamboo
#   폐교 (school): blackboard, school bus, basketball hoop, pull-up bars, assembly stand, lab table, staff desk, canteen table, shoe rack
#   훈련장 (range): paper target, steel plate, weapon rack
#   다리 (무너진 다리): deck, broken deck end, pier cap, fallen span, steel stair, flood barrier, campfire, string lights,
#                     rock wall, trailer, heli pad, guard house, maintenance room, open container (bridge_parts.py - the same pieces build_bridge.py makes the map of)
# Same export() as build_mapkit.py, merged into mapkit.json (the rest untouched).
#   blender -b --python tools/blender/build_mapkit_extra.py [-- ids...]
import bpy, json, math, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "build_mapkit.py")).read()
exec(src[:src.index("X, Y = P0")], globals())
old = json.load(open(OUTD + "/mapkit.json"))
ONLY = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
STONE = mat("x_stone", (0.62, 0.6, 0.56), 0.85, grime=0.3); BRONZE = mat("x_bronze", (0.45, 0.36, 0.2), 0.5, 0.6, grime=0.2)
BARK = mat("x_bark", (0.36, 0.26, 0.18), 0.95, grime=0.3); PINE = mat("x_pine", (0.18, 0.32, 0.2), 0.9, grime=0.2); PINE2 = mat("x_pine2", (0.22, 0.38, 0.22), 0.9, grime=0.2)
BAMBOO = mat("x_bamboo", (0.45, 0.58, 0.3), 0.6, grime=0.1); BAMLEAF = mat("x_bamleaf", (0.3, 0.5, 0.22), 0.8, grime=0.1)
BOARD = mat("x_board", (0.14, 0.3, 0.22), 0.8, grime=0.1); WOOD = mat("x_wood", (0.6, 0.46, 0.3), 0.7, grime=0.15); CHALK = mat("x_chalk", (0.92, 0.92, 0.88), 0.9, grime=0)
STEEL = mat("x_steel", (0.4, 0.42, 0.44), 0.4, 0.7, grime=0.1); BUSY = mat("x_bus", (0.95, 0.72, 0.1), 0.5, grime=0.15); DARKG = mat("x_darkglass", (0.1, 0.12, 0.14), 0.2, 0.3, grime=0)
TIRE = mat("x_tire", (0.06, 0.06, 0.06), 0.9, grime=0); WHITE = mat("x_white", (0.9, 0.9, 0.88), 0.6, grime=0.05); ORANGE = mat("x_orange", (0.92, 0.36, 0.1), 0.5, grime=0)
LABTOP = mat("x_labtop", (0.12, 0.13, 0.14), 0.4, grime=0.05); TAN = mat("x_tan", (0.78, 0.72, 0.6), 0.8, grime=0.2); PAPER = mat("x_target", (0.92, 0.88, 0.78), 0.9, grime=0.05)
RED = mat("x_red", (0.75, 0.15, 0.12), 0.6, grime=0.05); PLATE = mat("x_plate", (0.3, 0.32, 0.34), 0.4, 0.8, grime=0.1)
V = Vector
def vis(o): o["vis"] = True; return o
P = {}
# ================================================================ 산사
HANOK = open(os.path.join(HERE, "build_hanok.py")).read()
def hanok(args, opt=None):
    def f():
        gg = {"EMBED": True, "LOW": True, "ARGS": ["/tmp/x.blend"] + [str(v) for v in args], "__name__": "hanok", "OPT": opt}
        exec(HANOK, gg)
    return f
P["hanok_hall"] = ("한옥 법당 (5칸)", "산사", "", hanok([5, 3]))
P["hanok_house"] = ("한옥 요사채 (3칸)", "산사", "", hanok([3, 2]))
P["hanok_room"] = ("한옥 승방 (3칸)", "산사", "", hanok([3, 1]))
P["hanok_pavilion"] = ("누각 (2층 마루)", "산사", "", hanok([4, 2, "pavilion", 5.6, 99, 0, 6.8]))
P["hanok_gate3"] = ("한옥 대문 (3칸)", "산사", "", hanok([3, 1, "gate"]))
P["hanok_gate1"] = ("일주문", "산사", "", hanok([1, 1, "gate"]))
# enterable halls (산사 remake): open doors, low windows to climb through, floor + ceiling, altar / chest inside
P["hanok_hall_in"] = ("한옥 법당 (들어감)", "산사", "", hanok([5, 3], {"door_f": [1, 2, 3], "door_b": [4], "win_l": [1], "win_r": [1], "altar": True,
    "props": [(-5.6, 2.6, 1.6, 0.9, 1.0), (5.2, -2.4, 0.9, 1.6, 1.0)]}))
P["hanok_house_in"] = ("한옥 요사채 (들어감)", "산사", "", hanok([3, 2], {"door_f": [1], "door_b": [1], "win_l": [0], "win_r": [1], "props": [(-3.2, 2.3, 1.4, 0.8, 0.95)]}))
PLASTER = mat("x_plaster", (0.66, 0.58, 0.46), 0.9, grime=0.2); DAMCAP = mat("x_damcap", (0.20, 0.21, 0.23), 0.6, grime=0.1)
def damjang(L, hh):
    def f():
        box(V((0, 0, 0.2)), (L, 0.62, 0.4), STONE); box(V((0, 0, (0.4 + hh - 0.2) / 2)), (L - 0.06, 0.46, hh - 0.6), PLASTER)
        box(V((0, 0, hh - 0.14)), (L + 0.16, 0.86, 0.12), DAMCAP); box(V((0, 0, hh - 0.03)), (L + 0.1, 0.5, 0.16), DAMCAP)
    return f
P["dam_wall"] = ("담장 (높음 5m)", "산사", "x_plaster", damjang(5.0, 1.8))
P["dam_wall_low"] = ("담장 (낮음 5m)", "산사", "x_plaster", damjang(5.0, 1.1))
def bell():
    hanok([1, 1, "gate"])()
    bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=0.75, radius2=0.5, depth=1.6, location=(0, 0, 2.8)); bpy.context.active_object.data.materials.append(BRONZE)
P["bell_pavilion"] = ("종각", "산사", "", bell)
def pagoda():
    box(V((0, 0, 0.35)), (3.6, 3.6, 0.7), STONE); box(V((0, 0, 1.2)), (2.4, 2.4, 1.0), STONE)
    zz = 1.7
    for k in range(3):
        w = 2.6 - k * 0.4
        box(V((0, 0, zz + 0.65)), (w * 0.55, w * 0.55, 1.3 - k * 0.2), STONE); zz += 1.3 - k * 0.2
        box(V((0, 0, zz + 0.1)), (w, w, 0.2), STONE); box(V((0, 0, zz + 0.28)), (w * 0.8, w * 0.8, 0.16), STONE); zz += 0.44
    cyl(V((0, 0, zz + 0.6)), 0.25, 1.2, BRONZE, r2=0.05, v=8)
P["stone_pagoda"] = ("삼층 석탑", "산사", "x_stone", pagoda)
def lantern():
    box(V((0, 0, 0.6)), (0.4, 0.4, 1.2), STONE); box(V((0, 0, 1.45)), (0.9, 0.9, 0.5), STONE); box(V((0, 0, 1.85)), (1.1, 1.1, 0.2), STONE)
P["stone_lantern"] = ("석등", "산사", "x_stone", lantern)
def pine():
    cyl(V((0, 0, 3.5)), 0.22, 7, BARK, v=8)
    for k in range(3):
        sph(V((random.uniform(-0.8, 0.8), random.uniform(-0.8, 0.8), 4.6 + k * 1.0)), 1.0, PINE if k % 2 else PINE2, (2.2 - k * 0.35, 2.0 - k * 0.3, 0.75), 1)["vis"] = True
P["pine"] = ("소나무", "자연", "x_pine", pine)
def bamboo():
    for k in range(9):
        a = random.uniform(0, 6.28); r = random.uniform(0, 1.2)
        cyl(V((math.cos(a) * r, math.sin(a) * r, 4)), 0.07, random.uniform(6, 9), BAMBOO, v=6)
    for k in range(4): vis(sph(V((random.uniform(-1, 1), random.uniform(-1, 1), 6.5 + k * 0.6)), 1.3, BAMLEAF, (1, 1, 1), 1))
P["bamboo"] = ("대나무 숲", "자연", "x_bamboo", bamboo)
# ================================================================ 폐교
def blackboard():
    box(V((0, 0, 1.5)), (3.0, 0.08, 1.2), BOARD); box(V((0, -0.06, 0.88)), (3.0, 0.12, 0.05), WOOD)
    for x in (-1.52, 1.52): box(V((x, 0, 1.5)), (0.06, 0.1, 1.3), WOOD)
    for z in (0.88, 2.12): box(V((0, 0, z)), (3.1, 0.1, 0.06), WOOD)
    vis(box(V((-0.6, -0.045, 1.7)), (0.9, 0.01, 0.04), CHALK)); vis(box(V((0.5, -0.045, 1.4)), (0.7, 0.01, 0.04), CHALK))
P["blackboard"] = ("칠판", "학교", "x_board", blackboard)
def bus():
    box(V((0, 0, 1.55)), (8.5, 2.4, 2.4), BUSY); box(V((0, 0, 2.35)), (8.2, 2.42, 0.75), DARKG); box(V((0, 0, 2.85)), (8.3, 2.3, 0.2), BUSY)
    box(V((4.24, 0, 2.2)), (0.04, 2.0, 0.9), DARKG)
    for x in (-2.8, 2.6):
        for y in (-1.12, 1.12): cyl(V((x, y, 0.48)), 0.48, 0.32, TIRE, rot=(math.pi / 2, 0, 0), v=14)
    box(V((0, 0, 0.42)), (8.4, 2.3, 0.3), STEEL)
P["school_bus"] = ("학교 버스", "학교", "x_bus", bus)
def hoop():
    cyl(V((0, 0.6, 1.6)), 0.08, 3.2, STEEL); box(V((0, 0.3, 3.15)), (0.1, 0.6, 0.1), STEEL)
    box(V((0, 0, 3.3)), (1.6, 0.06, 1.0), WHITE)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.25, minor_radius=0.02, location=(0, -0.3, 3.0)); o = bpy.context.active_object; o.data.materials.append(ORANGE); vis(o)
P["basket_hoop"] = ("농구대", "학교", "x_white", hoop)
def bars():
    for x in (-1.4, 0.0, 1.4): cyl(V((x, 0, 1.1)), 0.05, 2.2, STEEL)
    for x, h in ((-0.7, 2.0), (0.7, 1.6)): cyl(V((x, 0, h)), 0.035, 1.4, STEEL, rot=(0, math.pi / 2, 0))
P["pullup_bars"] = ("철봉", "학교", "x_steel", bars)
def stand():
    box(V((0, 0, 0.6)), (6.0, 4.0, 1.2), TAN); box(V((0, -2.3, 0.2)), (2.0, 0.6, 0.4), TAN); box(V((0, -2.15, 0.6)), (2.0, 0.3, 0.4), TAN)
    vis(box(V((0, 1.6, 1.8)), (2.4, 0.1, 1.2), RED))
P["assembly_stand"] = ("조회대", "학교", "x_tan", stand)
def labt():
    box(V((0, 0, 0.45)), (3.0, 1.1, 0.9), TAN); box(V((0, 0, 0.92)), (3.1, 1.2, 0.05), LABTOP)
    vis(box(V((1.0, 0, 0.94)), (0.4, 0.3, 0.02), STEEL)); cyl(V((1.0, 0.3, 1.15)), 0.02, 0.45, STEEL)
P["lab_table"] = ("실험대", "학교", "x_labtop", labt)
def sdesk():
    box(V((0, 0, 0.74)), (1.6, 0.8, 0.05), WOOD); box(V((0.55, 0, 0.36)), (0.45, 0.75, 0.72), STEEL); box(V((-0.75, 0, 0.36)), (0.05, 0.75, 0.72), STEEL)
P["staff_desk"] = ("교무실 책상", "학교", "x_wood", sdesk)
def canteen():
    box(V((0, 0, 0.74)), (3.2, 0.9, 0.05), STEEL); box(V((0, 0, 0.37)), (0.1, 0.6, 0.72), STEEL)
    for y in (-0.75, 0.75): box(V((0, y, 0.44)), (3.0, 0.3, 0.05), STEEL); box(V((0, y, 0.22)), (0.1, 0.25, 0.42), STEEL)
P["canteen_table"] = ("급식실 탁자", "학교", "x_steel", canteen)
def shoes():
    box(V((0, 0, 0.9)), (2.4, 0.4, 1.8), WOOD)
    for r in range(4):
        for c in range(6): vis(box(V((-1.0 + c * 0.4, -0.2, 0.3 + r * 0.42)), (0.34, 0.02, 0.34), mat("x_cub", (0.35, 0.27, 0.18), grime=0.1)))
P["shoe_rack"] = ("신발장", "학교", "x_wood", shoes)
# ================================================================ 훈련장
def ptarget():
    for x in (-0.45, 0.45): box(V((x, 0, 0.9)), (0.06, 0.06, 1.8), WOOD)
    box(V((0, 0, 1.35)), (0.9, 0.03, 1.1), PAPER)
    for k, r in enumerate((0.38, 0.26, 0.14)): vis(cyl(V((0, -0.02, 1.35)), r, 0.01, RED if k % 2 == 0 else PAPER, rot=(math.pi / 2, 0, 0), v=24))
P["paper_target"] = ("종이 표적", "훈련", "x_target", ptarget)
def plate():
    box(V((0, 0, 0.5)), (0.08, 0.08, 1.0), STEEL); cyl(V((0, -0.05, 1.25)), 0.25, 0.04, PLATE, rot=(math.pi / 2, 0, 0), v=20)
    box(V((0, 0.1, 0.05)), (0.6, 0.4, 0.1), STEEL)
P["steel_plate"] = ("철판 표적", "훈련", "x_plate", plate)
def rack():
    box(V((0, 0, 0.05)), (2.4, 0.6, 0.1), WOOD); box(V((0, 0.2, 0.9)), (2.4, 0.06, 1.8), WOOD)
    for x in (-1.15, 1.15): box(V((x, 0, 0.9)), (0.08, 0.6, 1.8), WOOD)
    for k in range(6): vis(box(V((-0.95 + k * 0.38, 0.05, 1.0)), (0.08, 0.08, 1.1), STEEL))
P["weapon_rack"] = ("무기 거치대", "훈련", "x_wood", rack)
# ================================================================ 다리
sys.path.insert(0, HERE); import bridge_parts as BP
BM = BP.palette(lambda n, rgb, rough=0.85, metal=0.0, emit=0.0: mat("b_" + n, rgb, rough, metal, emit, grime=0.25))
HB = {"box": lambda c, s, m, rot=(0, 0, 0): box(V(c), s, m, rz=rot[2], rx=rot[0], ry=rot[1]),
      "cyl": lambda c, r, d, m, rot=(0, 0, 0), v=12: cyl(V(c), r, d, m, rot=rot, v=v), "vis": vis, "M": BM}
P["bridge_deck"] = ("다리 상판", "다리", "b_conc", lambda: BP.deck(HB, L=8))
P["bridge_end"] = ("부서진 다리 끝", "다리", "b_conc", lambda: BP.deck(HB, L=8, broken=True))
P["bridge_pier"] = ("교각 받침", "다리", "b_conc2", lambda: BP.pier_cap(HB))
P["bridge_span"] = ("무너진 상판 (경사로)", "다리", "b_conc", lambda: BP.fallen_span(HB))
P["bridge_stair"] = ("철제 비상계단", "다리", "b_steel", lambda: BP.steel_stair(HB, top_side=2.6))
P["bridge_flood"] = ("홍수 방벽", "다리", "b_conc2", lambda: BP.flood_barrier(HB))
P["bridge_campfire"] = ("모닥불", "다리", "b_wood", lambda: BP.campfire(HB))
P["bridge_lights"] = ("줄 전구", "다리", "b_wood", lambda: BP.string_lights(HB))
P["bridge_rock"] = ("암벽", "다리", "b_rock", lambda: BP.rock_face(HB))
P["bridge_trailer"] = ("트레일러", "다리", "b_trailer", lambda: BP.trailer(HB))
P["bridge_helipad"] = ("헬기장 표시", "다리", "b_padbase", lambda: BP.heli_pad(HB))
P["bridge_guard"] = ("경비 초소 (들어감)", "다리", "b_guardwall", lambda: BP.guard_house(HB))
P["bridge_service"] = ("정비실 (들어감)", "다리", "b_conc", lambda: BP.service_room(HB))
P["bridge_container"] = ("열린 컨테이너 (통과)", "다리", "b_contopen", lambda: BP.open_container(HB))
ROOML = lambda h: {"lights": [{"k": "omni", "c": [0.92, 0.94, 1.0], "e": 500, "a": 60, "d": [0, -1, 0], "p": [0, h, 0]}]}
FXX = {"bridge_guard": ROOML(2.4), "bridge_service": ROOML(2.2), "bridge_campfire": {"fx": [["fire", 0, 0.3, 0, 0.35]], "lights": [{"k": "omni", "c": [1, 0.5, 0.2], "e": 700, "a": 60, "d": [0, -1, 0], "p": [0, 1.2, 0]}]},
       "bridge_lights": {"lights": [{"k": "omni", "c": [1, 0.85, 0.6], "e": 400, "a": 60, "d": [0, -1, 0], "p": [0, 2.0, 0]}]}}
for oid, (name, cat, main, fn) in P.items():
    if ONLY and oid not in ONLY: continue
    random.seed(4); fn()
    export(oid, name, cat, main)
for k, v in FXX.items():
    if k in META: META[k].update(v)
old.update(META)
json.dump(old, open(OUTD + "/mapkit.json", "w"), indent=1, ensure_ascii=False)
print("WROTE", len(old), "added", len(META))
