# Adds the terrain pieces (sand / grass / snow / rock), the sand walls and the jump-map pieces of mapkit_terrain.py
# to the 제작 · 맵 catalogue WITHOUT rebuilding the rest: same export() as build_mapkit.py, merged into mapkit.json.
#   blender -b --python tools/blender/build_mapkit_terrain.py
import bpy, json, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "build_mapkit.py")).read()
exec(src[:src.index("X, Y = P0")], globals())                 # helpers, materials, export(), META, OUTD
old = json.load(open(OUTD + "/mapkit.json"))
sys.path.insert(0, HERE)
import mapkit_terrain
T = mapkit_terrain.define(g)
PIECES = [  # id, catalogue name, category, main (recolour) material
    ("sand_dune", "모래 언덕", "지형", "t_sand"), ("sandstone", "사암 바위산", "지형", "t_rockr"), ("cactus", "선인장", "자연", "t_cact"),
    ("grass_hill", "풀 언덕", "지형", "t_grass"), ("boulders", "바위 무더기", "자연", "t_rock"), ("log", "쓰러진 통나무", "자연", "t_bark"),
    ("stone_wall", "돌담", "벽·담", "t_rock"), ("snow_drift", "눈 언덕", "지형", "t_snow"), ("pine_snow", "눈 쌓인 소나무", "자연", "t_need"),
    ("snow_rocks", "눈 덮인 바위", "자연", "t_rock"), ("cliff", "절벽", "지형", "t_rock"), ("dirt_ramp", "흙 비탈", "지형", "t_dirt"),
    ("sand_wall", "모래 벽", "벽·담", "t_adobe"), ("sand_wall_low", "낮은 모래 벽", "벽·담", "t_adobe"),
    ("jp_steps", "공중 계단", "점프맵", "j_white")]
for k in T:
    if k.startswith(("jp_sq_", "jp_rd_", "jp_pil_", "jp_beam_")): PIECES.append((k, T[k][0], "점프맵", ""))
TERRAIN = {"sand_dune", "grass_hill", "snow_drift", "dirt_ramp"}
for oid, name, cat, main in PIECES:
    random.seed(4); T[oid][3]()
    export(oid, name, cat, main)
    if oid in TERRAIN: META[oid]["terrain"] = True
old.update(META)
json.dump(old, open(OUTD + "/mapkit.json", "w"), indent=1, ensure_ascii=False)
print("WROTE", len(old), "added", len(META))
