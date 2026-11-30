# 제작 · 맵: the object catalogue for the 3D map editor, built by the SAME functions that build the ruined-downtown
# map (tools/blender/maps/zcity_v2.py: materials with grime, building(), car(), sandbags(), rubble() ...).
#   blender -b --python tools/blender/build_mapkit.py
# Each object is built at the origin, its materials flattened like export_zcity.py, split into "Col" (solid) and
# "Vis" (decals / glass / thin bits, no collision) and exported to game/assets/mapkit/<id>.glb.
# mapkit.json: id -> {name, cat, size [x, y(up), z], main (the material the editor recolours)}.
import bpy, json, math, os, random, re, sys
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = open(os.path.join(HERE, "maps", "zcity_v2.py")).read()
G = {"__name__": "mapkit"}
exec(SRC[:SRC.index("# ---------------------------------------------------------------- ground")], G)
for fn in ("weeds", "rubble", "building", "car", "sandbags", "mannequin"):        # the object builders, without the map placement code
    m = re.search(r"^def %s\(.*?(?=^\S)" % fn, SRC, re.S | re.M)
    exec(m.group(0), G)
exec(open(os.path.join(HERE, "maps", "export_zcity.py")).read().split("# flatten materials")[0].split("OUT =")[0], G)   # (imports only)
EXP = open(os.path.join(HERE, "maps", "export_zcity.py")).read()
exec(EXP[EXP.index("VIS_MATS"):EXP.index("# flatten materials")], G)            # VIS_MATS / is_vis: what does not collide
OUTD = "/home/user/Reborn/game/assets/mapkit"
os.makedirs(OUTD, exist_ok=True)
g = G
P0 = (380, 300)                                    # plan point that is the world origin (P() = 0, 0)
box, cyl, sph, mat = g["box"], g["cyl"], g["sph"], g["mat"]
V = Vector
META = {}

def flatten():
    for m in bpy.data.materials:
        if not m.use_nodes or m.get("flat"): continue
        nt = m.node_tree; b = nt.nodes.get("Principled BSDF")
        if b is None: continue
        col = None
        for n in nt.nodes:
            if n.type == "VALTORGB": col = tuple(n.color_ramp.elements[1].color)
            if n.type == "TEX_BRICK": col = tuple(n.inputs["Color1"].default_value)
        for l in list(nt.links):
            if l.to_node == b and l.to_socket.name in ("Base Color", "Normal"): nt.links.remove(l)
        if col: b.inputs["Base Color"].default_value = col
        m["flat"] = True

def export(oid, name, cat, main):
    random.seed(5)
    for o in list(bpy.data.objects):
        if o.type != "MESH": bpy.data.objects.remove(o)
    flatten()
    objs = [o for o in bpy.data.objects if o.type == "MESH"]
    groups = {"Col": [], "Vis": []}
    for o in objs: groups["Vis" if (o.get("vis") or g["is_vis"](o)) and not o.get("col") else "Col"].append(o)
    if not groups["Col"]: groups["Col"], groups["Vis"] = groups["Vis"], []
    outs = []
    for k, os_ in groups.items():
        if not os_: continue
        for x in bpy.context.selected_objects: x.select_set(False)
        for o in os_:
            o.select_set(True); bpy.context.view_layer.objects.active = o
            for md in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=md.name)
        bpy.context.view_layer.objects.active = os_[0]
        if len(os_) > 1: bpy.ops.object.join()
        j = bpy.context.active_object; j.name = k
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        outs.append(j)
    vs = [j.matrix_world @ v.co for j in outs for v in j.data.vertices]
    mn = V((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs))); mx = V((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    for x in bpy.context.selected_objects: x.select_set(False)
    for j in outs: j.select_set(True)
    bpy.ops.export_scene.gltf(filepath="%s/%s.glb" % (OUTD, oid), export_format="GLB", use_selection=True, export_apply=True, export_materials="EXPORT")
    tris = sum(len(p.vertices) - 2 for j in outs for p in j.data.polygons)
    # size in game axes (x, up, z); offset of the box centre from the origin (x, z) so the editor can centre the selection box
    META[oid] = {"name": name, "cat": cat, "size": [round(mx.x - mn.x, 2), round(mx.z - mn.z, 2), round(mx.y - mn.y, 2)],
                 "off": [round((mx.x + mn.x) / 2, 2), round(-(mx.y + mn.y) / 2, 2)], "ymin": round(mn.z, 3), "main": main, "tris": tris}
    print("OBJ %s %s tris %d size %s" % (oid, name, tris, META[oid]["size"]))
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)

X, Y = P0
B = lambda **k: g["building"](X, Y, **k)
# ---------------------------------------------------------------- 건물
random.seed(3); g["building"](X, Y, 8, 7, 6.4, g["BRICK"], face=-1, shop=True, tank=False); export("bld_shop", "2층 가게", "건물", "brick")
random.seed(4); g["building"](X, Y, 10, 9, 9.6, g["PLAST"][0], face=-1, shop=True, tank=False); export("bld_3f", "3층 건물", "건물", "pl1")
random.seed(5); g["building"](X, Y, 10, 10, 16.0, g["CONC"], face=-1, shop=True, tank=True); export("bld_tower", "5층 빌딩", "건물", "conc")
random.seed(6); g["building"](X, Y, 9, 8, 6.4, g["BRICK2"], face=-1, shop=False, broken=True, tank=False); export("bld_ruin", "부서진 건물", "건물", "brick2")
random.seed(7); g["building"](X, Y, 12, 8, 9.6, g["WHITE"], face=-1, shop=False, tank=False, lit=0.12); export("bld_white", "흰 건물", "건물", "white")
# ---------------------------------------------------------------- 벽 · 담
def jersey(n=1, fence=False):
    for k in range(n):
        p = V((k * 2.0 - (n - 1), 0, 0.55))
        box(p, (1.95, 0.7, 1.1), g["CONC"], b=0.12)
        box(p + V((0, 0, 0.3)), (1.56, 0.72, 0.18), g["YELLOW"] if k % 2 else g["BLK"], b=0)
        if fence:
            box(p + V((0, 0, 1.25)), (2.0, 0.04, 1.4), g["FENCE"] if "FENCE" in g else mat("fence", (0.55, 0.57, 0.6), 0.4, 0.7, grime=0, alpha=0.35), b=0)
            cyl(p + V((-1.0, 0, 1.45)), 0.04, 2.9, g["STEEL"], v=6)
jersey(1); export("wall_jersey", "방호벽", "벽·담", "conc")
jersey(2, True); export("wall_fence", "철망 방호벽", "벽·담", "conc")
box(V((0, 0, 1.5)), (4.0, 0.3, 3.0), g["CONC2"], b=0.05); box(V((0, 0, 3.05)), (4.1, 0.4, 0.12), g["CONC"], b=0); export("wall_conc", "콘크리트 벽", "벽·담", "conc2")
box(V((0, 0, 1.25)), (4.0, 0.3, 2.5), g["BRICK"], b=0.04); box(V((0, 0, 2.55)), (4.1, 0.38, 0.1), g["CONC"], b=0); export("wall_brick", "벽돌 담", "벽·담", "brick")
box(V((0, 0, 0.5)), (4.0, 0.3, 1.0), g["CONC"], b=0.05); export("wall_low", "낮은 담", "벽·담", "conc")
# ---------------------------------------------------------------- 차량
random.seed(1); g["car"](X, Y, 0, g["CARC"][0]); export("car", "승용차", "차량", "cc0")
random.seed(1); g["car"](X, Y, 0, g["CARC"][1], burnt=True); export("car_burnt", "불탄 차", "차량", "burnt")
random.seed(1); g["car"](X, Y, 0, g["CARC"][2], flip=True); export("car_flip", "뒤집힌 차", "차량", "cc2")
bc = V((0, 0, 1.35))
box(bc, (11.5, 2.7, 2.6), g["BUS"], b=0.15)
for k in range(6): box(bc + V((k * 1.7 - 4.2, 0, 1.31)), (1.4, 1.6, 0.06), g["GLASS"] if k % 3 else g["HOLE"], b=0)
for fx in (-3.6, 3.6):
    for fz in (-0.9, 0.9): cyl(bc + V((fx, 1.0, fz)), 0.55, 0.35, g["TYRE"], rot=(math.radians(90), 0, 0), v=16)
export("bus_side", "쓰러진 버스", "차량", "bus")
HMV = mat("hmv", (0.3, 0.33, 0.22), 0.6, 0.2)
box(V((-1.1, 0, 1.0)), (2.0, 3.6, 1.8), HMV, b=0.15); box(V((1.1, 0, 1.4)), (2.4, 3.6, 2.6), HMV, b=0.15)
for fx in (-1.5, 1.5, 3.5):
    for sy in (-1.8, 1.8): cyl(V((fx - 1.0, sy, 0.5)), 0.5, 0.35, g["TYRE"], rot=(math.radians(90), 0, 0), v=14)
export("truck", "군용 트럭", "차량", "hmv")
# ---------------------------------------------------------------- 엄폐물
random.seed(2); g["sandbags"](X, Y, 4.0, 0); export("sandbags", "모래주머니", "엄폐물", "sand")
cb = box(V((0, 0, 1.3)), (6.0, 2.4, 2.6), g["CONT"][0], b=0.04)
for k in range(10): box(V((-2.7 + k * 0.6, 1.22, 1.3)), (0.18, 0.04, 2.4), g["CONT"][0], b=0); box(V((-2.7 + k * 0.6, -1.22, 1.3)), (0.18, 0.04, 2.4), g["CONT"][0], b=0)
export("container", "컨테이너", "엄폐물", "k1")
for k in range(3): box(V((0, (k - 1) * 0.55, 0.3)), (0.9, 0.5, 0.45), g["OLIVE"], b=0.04)
box(V((0, -0.27, 0.75)), (0.9, 0.5, 0.45), g["OLIVE"], b=0.04)
export("ammo_crates", "탄약 상자", "엄폐물", "olive")
WOOD = mat("crate", (0.55, 0.40, 0.24), grime=0.4)
box(V((0, 0, 0.6)), (1.2, 1.2, 1.2), WOOD, b=0.05)
for zz in (0.12, 1.08): box(V((0, 0, zz)), (1.24, 1.24, 0.1), mat("band", (0.30, 0.21, 0.12)), b=0)
export("crate", "나무 상자", "엄폐물", "crate")
box(V((0, 0, 0.45)), (2.0, 1.0, 0.9), g["CONC"], b=0.1); export("conc_block", "콘크리트 블록", "엄폐물", "conc")
for k in range(3): cyl(V(((k - 1) * 0.75, 0, 0.5)), 0.35, 1.0, mat("drum", (0.25, 0.3, 0.2), 0.6, 0.3), v=14)
export("drums", "드럼통 3개", "엄폐물", "drum")
# ---------------------------------------------------------------- 소품
cyl(V((0, 0, 0.45)), 0.32, 0.9, mat("barrel", (0.55, 0.2, 0.1), 0.6, 0.3), v=14); export("barrel", "드럼통", "소품", "barrel")
cyl(V((0, 0, 0.55)), 0.35, 1.1, mat("bin", (0.25, 0.35, 0.3), 0.6, 0.3), v=12); export("bin", "쓰레기통", "소품", "bin")
for k in range(3): cyl(V((0, 0, 0.15 + k * 0.28)), 0.4, 0.28, g["TYRE"], v=14)
export("tyres", "타이어 더미", "소품", "tyre")
cyl(V((0, 0, 0.4)), 0.18, 0.8, mat("hyd", (0.75, 0.1, 0.08), grime=0.3), v=10); export("hydrant", "소화전", "소품", "hyd")
box(V((0, 0, 0.6)), (2.2, 0.6, 0.12), mat("wood", (0.4, 0.3, 0.2)), b=0)
for e in (-0.9, 0.9): box(V((e, 0, 0.35)), (0.1, 0.5, 0.5), g["STEEL"], b=0)
export("bench", "벤치", "소품", "wood")
AW = g["AWN"][0]
box(V((0, 0, 0.6)), (2.0, 1.2, 1.0), AW, b=0.04); box(V((0, 0, 2.3)), (2.4, 1.6, 0.12), AW, b=0)
for e in (-1, 1): cyl(V((e * 1.0, 0, 1.6)), 0.04, 1.4, g["STEEL"], v=6)
export("kiosk", "노점", "소품", "aw0")
for sd in (-1, 1): box(V((0, sd * 1.15, 1.2)), (5.0, 0.08, 2.9), g["OLIVE"], rx=sd * math.radians(35), b=0)
box(V((-2.5, 0, 1.0)), (0.06, 3.0, 2.0), mat("olive2", (0.22, 0.25, 0.16)), b=0)
export("tent", "군용 천막", "소품", "olive")
cyl(V((0, 0, 3.0)), 0.08, 6.0, g["STEEL"], v=6); box(V((0, 0, 6.2)), (1.2, 0.4, 0.6), g["BLK"], b=0.03)
box(V((0, -0.21, 6.2)), (1.0, 0.02, 0.45), mat("flood", (1, 1, 0.9), emit=8, grime=0), b=0)
export("floodlight", "조명탑", "소품", "steel")
cyl(V((0, 0, 3.2)), 0.1, 6.4, g["STEEL"], v=8); box(V((0.8, 0, 6.3)), (1.6, 0.25, 0.2), g["STEEL"], b=0)
export("streetlamp", "가로등", "소품", "steel")
# ---------------------------------------------------------------- 자연
random.seed(8)
BARK = mat("bark", (0.22, 0.18, 0.14))
cyl(V((0, 0, 2.0)), 0.18, 4.0, BARK, v=7)
for k in range(5):
    br = cyl(V((0, 0, 2.6 + k * 0.4)), 0.06, 2.0, BARK, v=5); br.rotation_euler = (random.uniform(.6, 1.2), 0, random.uniform(0, 6))
export("tree_dead", "마른 나무", "자연", "bark")
random.seed(9); g["rubble"](X, Y, 2.0, 14); export("rubble", "잔해 더미", "자연", "conc")
random.seed(10); g["weeds"](X, Y, 8, 1.0); box(V((0, 0, 0.05)), (2.4, 2.4, 0.1), mat("dirt", (0.35, 0.3, 0.22), grime=0.5), b=0); export("weeds", "풀숲", "자연", "dirt")
# ---------------------------------------------------------------- 바닥 · 도로 (walkable slabs; the game adds ramps)
box(V((0, 0, -0.05)), (8.0, 8.0, 0.1), g["ASPH"], b=0); export("floor_asph", "아스팔트 바닥", "바닥·도로", "asph")
box(V((0, 0, 0.08)), (4.0, 4.0, 0.16), g["SIDE"], b=0.03); box(V((0, 0, 0.07)), (4.3, 4.3, 0.14), g["CURB"], b=0.03); export("floor_side", "인도 블록", "바닥·도로", "side")
box(V((0, 0, 1.5)), (4.0, 4.0, 0.3), g["CONC"], b=0.03)
for sx in (-1.8, 1.8):
    for sy in (-1.8, 1.8): box(V((sx, sy, 0.7)), (0.3, 0.3, 1.4), g["CONC2"], b=0)
export("platform", "2층 발판", "바닥·도로", "conc")
# ---------------------------------------------------------------- 2nd batch: open / climbable (tools/blender/mapkit_v2.py)
sys.path.insert(0, HERE)
import mapkit_v2
for oid, (name, cat, main, fn) in mapkit_v2.define(g).items():
    random.seed(4); g["SLOPES"] = []
    fn()
    sl = list(g["SLOPES"])
    export(oid, name, cat, main)
    if sl: META[oid]["slopes"] = sl
# ---------------------------------------------------------------- 3rd batch (tools/blender/mapkit_v3.py)
import mapkit_v3
for oid, (name, cat, main, fn) in mapkit_v3.define(g).items():
    if oid in mapkit_v3.SKIP: continue
    random.seed(4); g["SLOPES"] = []
    fn()
    sl = list(g["SLOPES"])
    export(oid, name, cat, main)
    if sl: META[oid]["slopes"] = sl
    if oid in mapkit_v3.SOLID: META[oid]["solid"] = mapkit_v3.SOLID[oid]
    if oid == "utility_pole": META[oid]["wire"] = [[-1.0, 8.64, 0.0], [0.0, 8.64, 0.0], [1.0, 8.64, 0.0]]   # insulators (game axes)
# ---------------------------------------------------------------- raised floors + stairs per height (tools/blender/mapkit_floors.py)
import mapkit_floors
for oid, (name, cat, main, fn) in mapkit_floors.define(g).items():
    if oid in mapkit_floors.SKIP: continue
    random.seed(4); g["SLOPES"] = []
    fn()
    sl = list(g["SLOPES"])
    export(oid, name, cat, main)
    if sl: META[oid]["slopes"] = sl
# ---------------------------------------------------------------- doors: a frame object + a leaf model the game moves (tools/blender/mapkit_doors.py)
import mapkit_doors
DN = mapkit_doors.define(g)
for oid, (frame_fn, leaf_fn, door) in g["DOOR_PARTS"].items():
    random.seed(4)
    leaf_fn()
    export(oid + "_leaf", DN[oid][0] + " 문짝", "문", "")
    leaf_meta = META.pop(oid + "_leaf")
    frame_fn()
    export(oid, DN[oid][0].replace(" (부서짐)", ""), "문", "")
    door["leaf_size"] = leaf_meta["size"]; door["leaf_off"] = leaf_meta["off"]; door["leaf_ymin"] = leaf_meta["ymin"]
    META[oid]["door"] = door
# ---------------------------------------------------------------- theme sets: military / industrial / harbour / rural / lights / terrain (tools/blender/mapkit_themes.py)
import mapkit_themes
TH = mapkit_themes.define(g)
g["EXPORT"] = True
THEMES = [("bunker", "conc"), ("camo_net", "camo"), ("helipad", "conc"), ("radar", "olive_t"), ("ammo_depot", "conc"),
          ("crane", "cyel"), ("pipes", "indblue"), ("tank", "tankw"), ("conveyor", "cyel"),
          ("dock", "plank_w"), ("boat", "hull"), ("bollard", "conc"),
          ("barn_in", "barnred"), ("haybales", "hay"), ("wood_fence", "plank_w"), ("tractor", "tractor"),
          ("lamp_lit", "dsteel"), ("floodlight", "cyel"), ("barrel_fire", "rust"), ("smoke", "rubble"), ("neon", "brick"),
          ("mound", "terr"), ("water", "mud")]
RENAME = {"barn_in": "barn", "floodlight": "floodtower"}
CAT = {"조명": "조명", "사다리": "지형"}
for oid, main in THEMES:
    name, cat, fn = TH[oid]
    for k in ("LIGHTS", "FX", "BLOCKS", "WATER", "LADDERS"): g.pop(k, None)
    random.seed(4); fn()
    gid = RENAME.get(oid, oid)
    export(gid, name.replace(" (문 열림)", ""), CAT.get(cat, cat), main)
    for k, mk in (("LIGHTS", "lights"), ("FX", "fx"), ("BLOCKS", "blocks"), ("WATER", "water"), ("LADDERS", "ladders")):
        if g.get(k): META[gid][mk] = g[k]
    if oid == "mound": META[gid]["terrain"] = True
# ---------------------------------------------------------------- indoor props (tools/blender/mapkit_props.py)
import mapkit_props
PR = mapkit_props.define(g)
PROPS = [("drum1", "drum1", "엄폐물", 1), ("window", "window_wall", "벽·담", 1), ("shelf_tall_frame", "shelf_tall", "실내", 1), ("shelf_long_frame", "shelf_long", "실내", 1),
         ("pallet_rack", "pallet_rack", "실내", 1), ("lockers", "lockers", "실내", 1), ("desk_office", "desk_office", "실내", 1), ("desk_school", "desk_school", "실내", 1),
         ("chair_office", "chair_office", "실내", 0), ("chair_fold", "chair_fold", "실내", 0)]
for oid, gid, cat, solid in PROPS:
    name, _c, main, fn = PR[oid]
    g.pop("GLASS", None)
    random.seed(4); fn()
    export(gid, name.split(" (")[0].replace(" · 뼈대", "") if gid != "drum1" else "드럼통 (1개)", cat, main)
    if g.get("GLASS"): META[gid]["glass"] = g["GLASS"]
    if not solid: META[gid]["solid"] = 0
json.dump(META, open(OUTD + "/mapkit.json", "w"), indent=1, ensure_ascii=False)
print("WROTE", len(META))
