# Export the ruined-downtown zombie map built by zcity_v2.py --build (/tmp/zcity/zcity.blend) for the game:
#   blender -b /tmp/zcity/zcity.blend --python export_zcity.py
# - visual-only: decals / glass / signs / fire / small debris / thin poles (no collision, no bot snags)
# - everything else collides; "Block" boxes = invisible walls
# - meshes joined per (group, material); materials flattened to their base colour (the game adds grime)
# - game/assets/maps/zcity.gltf + zcity.json (spawns, zones, gates) + zcity_overview.png (radar)
import bpy, json, math, os
from mathutils import Vector
OUT = "/home/user/Reborn/game/assets/maps"
VIS_MATS = {"paper", "blood", "hole", "glass", "frame", "lit", "grass", "ivy", "line", "zebra", "pud", "signd", "fire", "fire2", "shards",
            "clamp", "scorch", "metro", "cross", "er", "hy", "heli", "flood", "head", "shopglass", "manq", "crk", "fwater", "fence", "tile2", "tilef", "mallfloor"}
VIS_PREFIX = ("sg", "tlc")                # awnings ("aw*") are solid: you can jump onto them
KEEP_THIN = {"rail", "steel"}            # glass balcony rails / fence posts: thin but solid where it matters (rails only)

def is_vis(o):
    if not o.data.materials: return True
    mn = o.data.materials[0].name.split(".")[0]
    if o.name.startswith("Block"): return False
    if mn in VIS_MATS or mn.startswith(VIS_PREFIX): return True
    d = sorted(o.dimensions)
    if d[2] < 0.35 or d[0] < 0.05: return True                   # small debris, papers, decals (anything bigger is solid: you can stand on it)
    if d[1] < 0.15 and mn != "rail": return True                 # thin poles, rebar, posts
    return False

# flatten materials: base colour from the grime ramp's light end (or the brick colour)
for m in bpy.data.materials:
    if not m.use_nodes: continue
    nt = m.node_tree; b = nt.nodes.get("Principled BSDF")
    if b is None: continue
    col = None
    for n in nt.nodes:
        if n.type == "VALTORGB": col = tuple(n.color_ramp.elements[1].color)
        if n.type == "TEX_BRICK": col = tuple(n.inputs["Color1"].default_value)
    for l in list(nt.links):
        if l.to_node == b and l.to_socket.name in ("Base Color", "Normal"): nt.links.remove(l)
    if col: b.inputs["Base Color"].default_value = col
    m["brick"] = any(n.type == "TEX_BRICK" for n in nt.nodes)

for o in list(bpy.data.objects):                               # no volumes / lights / cameras in the game file
    if o.type != "MESH": bpy.data.objects.remove(o); continue
    if o.data.materials and o.data.materials[0].name.startswith("smk"): bpy.data.objects.remove(o)

# apply modifiers (bevels) and group
deps = bpy.context.evaluated_depsgraph_get()
groups = {}
for o in list(bpy.data.objects):
    vis = is_vis(o)
    c = o.matrix_world.translation                                   # 2 x 2 quadrants + the city outside: off-screen parts get culled
    inside = abs(c.x) < 38.5 and abs(c.y) < 30.5
    cell = ("q%d%d" % (int(c.x > 0), int(c.y > 0))) if inside else "out"
    key = ("Block" if o.name.startswith("Block") else ("Vis" if vis else "Col")) + "_" + (o.data.materials[0].name.split(".")[0] if o.data.materials else "none") + "_" + cell
    groups.setdefault(key, []).append(o)
tris = 0
for key, objs in groups.items():
    for x in bpy.context.selected_objects: x.select_set(False)
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    for o in objs:
        bpy.context.view_layer.objects.active = o
        for md in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=md.name)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1: bpy.ops.object.join()
    j = bpy.context.active_object; j.name = key
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    tris += sum(len(p.vertices) - 2 for p in j.data.polygons)
print("GROUPS", len(groups), "TRIS", tris)

for o in bpy.data.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT + "/zcity.gltf", export_format="GLTF_SEPARATE", use_selection=True, export_apply=True,
    export_materials="EXPORT", export_cameras=False, export_lights=False)

# game data (Godot: x = px / 10 - 38, z = py / 10 - 30)
def G(px, py, y=1.0): return [round(px / 10.0 - 38.0, 2), y, round(py / 10.0 - 30.0, 2)]
gates = json.load(open("/tmp/zcity/gates.json"))["gates"]
zones = [
    {"name": "지하철역 광장", "spawns": [G(60, 555), G(45, 410), G(320, 560), G(150, 400)], "gates": []},
    {"name": "교차로", "spawns": [G(720, 565), G(725, 320), G(470, 570), G(700, 360)], "gates": []},
    {"name": "쇼핑몰", "spawns": [G(120, 200), G(250, 200), G(100, 87, 5.2), G(270, 87, 5.2), G(55, 345), G(300, 345)], "gates": []},
    {"name": "군 검문소 · 병원", "spawns": [G(720, 50), G(395, 50), G(720, 275), G(580, 60)], "gates": []},
]
for zi, (nm, segs) in enumerate(gates):
    for (x0, y0, x1, y1) in segs:
        a = G(x0, y0, 0.0); b = G(x1, y1, 0.0)
        zones[zi + 1]["gates"].append([a[0], a[2], b[0], b[2]])
data = {"player": G(270, 525, 0.6), "bounds": [-38.0, -30.0, 76.0, 60.0], "zones": zones, "fire": [G(674, 528, 1.4)],
        "smoke": [G(674, 528, 3.0), G(170, 70, 9.5)]}
rooms = json.load(open("/tmp/zcity/rooms.json")) if os.path.exists("/tmp/zcity/rooms.json") else {}
B = lambda p: [round(p[0], 2), round(p[2], 2), round(-p[1], 2)]                                   # Blender -> Godot
data["vaults"] = [[B(q) for q in v] for v in rooms.get("vaults", [])]                             # low windows: [inside, outside, sill]
data["lights"] = [B(q) for q in rooms.get("lights", [])]
json.dump(data, open(OUT + "/zcity.json", "w"), ensure_ascii=False, indent=1)

# radar overview: orthographic top-down of the play area
sc = bpy.context.scene
for o in bpy.data.objects:
    if o.name.startswith("Block"): o.hide_render = True
cam = bpy.data.objects.new("rc", bpy.data.cameras.new("rc")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = 76.0; cam.location = (0, 0, 80); cam.rotation_euler = (0, 0, 0)
sc.render.resolution_x = 760; sc.render.resolution_y = 600; sc.render.engine = "BLENDER_EEVEE"
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[1].default_value = 1.0
sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sc.collection.objects.link(sun); sun.data.energy = 3.0; sun.rotation_euler = (0.3, 0.2, 0)
sc.render.filepath = OUT + "/zcity_overview.png"
try: bpy.ops.render.render(write_still=True)
except Exception as e: print("NO RENDER (keeps the old overview):", e)
print("EXPORTED")
