class_name MapKit
## 제작 · 맵: the object catalogue (assets/mapkit, built by tools/blender/build_mapkit.py from the ruined-downtown
## map's own builders) + markers for spawns / bomb sites. A placed object is [id, x, y, z, yaw°, scale, "#colour" or "", solid].

const DIR := "res://assets/mapkit/"
const CATS := ["전체", "블록", "건물", "벽·담", "문", "차량", "엄폐물", "소품", "실내", "자연", "바닥·도로", "지형", "점프맵", "학교", "산사", "도시", "다리", "훈련", "군사기지", "산업", "항구", "시골", "조명", "내 모델", "게임"]
## markers (category 게임): not models - flat discs / letters in the editor, data in the game
const MARKERS := {
	"sp_red": {"name": "레드 스폰", "cat": "게임", "col": Color(0.95, 0.35, 0.3), "size": [1.2, 0.1, 1.2]},
	"sp_blue": {"name": "블루 스폰", "cat": "게임", "col": Color(0.3, 0.55, 1.0), "size": [1.2, 0.1, 1.2]},
	"sp_ffa": {"name": "개인전 스폰", "cat": "게임", "col": Color(0.95, 0.8, 0.3), "size": [1.2, 0.1, 1.2]},
	"sp_zombie": {"name": "좀비 출현", "cat": "게임", "col": Color(0.45, 0.9, 0.3), "size": [4.0, 0.1, 4.0]},
	"sp_survivor": {"name": "생존자 시작", "cat": "게임", "col": Color(0.3, 0.85, 1.0), "size": [1.2, 0.1, 1.2]},
	"zone_gate": {"name": "구역 바리케이드", "cat": "게임", "col": Color(0.95, 0.75, 0.1), "size": [4.0, 3.0, 0.35]},
	"site_a": {"name": "A 사이트", "cat": "게임", "col": Color(1.0, 0.55, 0.15), "size": [8.0, 0.1, 8.0]},
	"site_b": {"name": "B 사이트", "cat": "게임", "col": Color(0.98, 0.78, 0.25), "size": [8.0, 0.1, 8.0]},
	"ramp": {"name": "경사로", "cat": "바닥·도로", "col": Color(0.55, 0.54, 0.5), "size": [3.0, 1.6, 5.0]},
	"ladder": {"name": "사다리", "cat": "지형", "col": Color(0.88, 0.52, 0.1), "size": [0.7, 3.9, 0.6], "off": [0, 0.1]},
}
const LADDER_LEN := 12            # index of a ladder's length (m) in a placed object
const MAX_LIGHTS := 14            # real lights at night (each lamp / fire / sign; the rest only glow) - phone budget

static var lights_on := false     # '밤' map: lamps, fires and signs light their surroundings
static var _lights := 0
static var waters: Array = []     # [world -> local transform, half x, half z, surface y] of the shallow water in this match

## new match: forget the last one's water / ladders / light count
static func reset(night: bool) -> void:
	lights_on = night; _lights = 0; waters.clear(); Ladder.all.clear(); GlassPane.all.clear(); JumpPiece.reset()

static func ladder_len(o: Array) -> float: return float(o[LADDER_LEN]) if o.size() > LADDER_LEN else 3.0

## feet in shallow water? (players / bots wade at 60 % speed)
static func in_water(p: Vector3) -> bool:
	for w in waters:
		var l: Vector3 = (w[0] as Transform3D) * p
		if l.y > -0.6 and l.y < float(w[3]) + 0.4 and pow(l.x / float(w[1]), 2) + pow(l.z / float(w[2]), 2) < 1.0: return true
	return false
const MAX_OBJS := 300

static var _meta := {}
static var _grime: NoiseTexture2D

static func meta() -> Dictionary:
	if _meta.is_empty():
		_meta = JSON.parse_string(FileAccess.get_file_as_string(DIR + "mapkit.json"))
		for k in MARKERS: _meta[k] = MARKERS[k]
		for k in JumpPiece.CODE: _meta[k] = JumpPiece.CODE[k]
		for k in Block.CODE: _meta[k] = Block.CODE[k]
	return _meta

static func info(id: String) -> Dictionary:
	if ModelLib.is_model(id): return ModelLib.metas().get(id, {})
	return meta().get(id, {})
## size / off / ymin of a placed object's box: the catalogue's, or a 블록's own corners
static func box(o: Array) -> Dictionary:
	if Block.is_block(String(o[0])): return Block.box(o)
	return info(String(o[0]))
static func is_marker(id: String) -> bool: return id.begins_with("sp_") or id.begins_with("site_")

static func ids(cat: String) -> Array:
	var out := []
	if cat == "내 모델":                              # my imported models (newest first)
		for it in Workshop.items("model"):
			var mid := String(it["data"].get("mid", ""))
			if ModelLib.has(mid): out.append(mid)
		return out
	for k in meta():
		if cat == "전체" and meta()[k]["cat"] != "게임" or meta()[k]["cat"] == cat: out.append(k)
	return out

## 늘리기 (one-axis stretch): o[14..16] = how much longer along the piece's own x (가로) / y (높이) / z (두께), on top of o[5]
const STRETCH := 14
static func stretch_of(o: Array) -> Vector3:
	return Vector3(float(o[14]) if o.size() > 14 else 1.0, float(o[15]) if o.size() > 15 else 1.0, float(o[16]) if o.size() > 16 else 1.0)

## not the pieces with working parts (doors, panes, ladders, jump pads) or the spawn / site markers
static func can_stretch(id: String) -> bool:
	var inf := info(id)
	return not (is_marker(id) or JumpPiece.is_code(id) or Block.is_block(id) or id == "ladder" or inf.has("door") or inf.has("glass") or inf.has("ladders"))

## one placed object as a node: the model (+ colliders when solid) or a marker; a stretched piece is scaled inside a
## "Stretch" node and its colliders are rebuilt unscaled (physics shapes do not take a squashed scale)
static func make(o: Array, editor := false) -> Node3D:
	var root := _make(o, editor)
	var S := stretch_of(o)
	if S != Vector3.ONE and can_stretch(String(o[0])): _stretch(root, S, editor)
	return root

static func _stretch(root: Node3D, S: Vector3, editor := false) -> void:
	var st := Node3D.new(); st.name = "Stretch"
	for c in root.get_children(): root.remove_child(c); st.add_child(c)
	root.add_child(st); st.scale = S
	var sc := Transform3D(Basis.from_scale(S), Vector3.ZERO)
	for cs in st.find_children("*", "CollisionShape3D", true, false):
		var body := cs.get_parent()
		if not (body is StaticBody3D) or (cs as CollisionShape3D).shape == null: continue
		var t := (cs as Node3D).transform; var pn := body
		while pn != st: t = (pn as Node3D).transform * t; pn = pn.get_parent()
		var nb := StaticBody3D.new(); nb.collision_layer = (body as StaticBody3D).collision_layer; nb.collision_mask = (body as StaticBody3D).collision_mask
		var ncs := CollisionShape3D.new(); ncs.shape = bake_shape((cs as CollisionShape3D).shape, sc * t); nb.add_child(ncs); root.add_child(nb)
		body.remove_child(cs); cs.free()

## a collision shape with a transform (scale included) baked into its points
static func bake_shape(sh: Shape3D, t: Transform3D) -> Shape3D:
	if sh is ConcavePolygonShape3D:
		var f := (sh as ConcavePolygonShape3D).get_faces()
		for i in f.size(): f[i] = t * f[i]
		var c := ConcavePolygonShape3D.new(); c.set_faces(f); c.backface_collision = (sh as ConcavePolygonShape3D).backface_collision; return c
	var pts := PackedVector3Array()
	if sh is BoxShape3D:
		var h := (sh as BoxShape3D).size * 0.5
		for x in [-1, 1]: for y in [-1, 1]: for z in [-1, 1]: pts.append(t * Vector3(x * h.x, y * h.y, z * h.z))
	elif sh is ConvexPolygonShape3D:
		for v in (sh as ConvexPolygonShape3D).points: pts.append(t * v)
	else:
		var m := sh.get_debug_mesh()
		for si in m.get_surface_count():
			for v in (m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array): pts.append(t * v)
	var cv := ConvexPolygonShape3D.new(); cv.points = pts; return cv

static func _make(o: Array, editor := false) -> Node3D:
	var id := String(o[0])
	var root := Node3D.new(); root.name = "Obj"
	root.position = Vector3(float(o[1]), float(o[2]), float(o[3]))
	root.rotation_degrees = Vector3(float(o[10]) if o.size() > 10 else 0.0, float(o[4]), float(o[11]) if o.size() > 11 else 0.0)   # yaw, then tilt (앞뒤 / 좌우)
	root.scale = Vector3.ONE * float(o[5])
	var col := Color.from_string(String(o[6]), Color(0, 0, 0, 0)) if String(o[6]) != "" else Color(0, 0, 0, 0)
	var mode := int(o[7]) if o.size() > 7 else 1          # 0 decoration, 1 solid, 2 chain-link (stops bodies, not shots)
	var solid := mode != 0
	if id == "ramp":
		root.add_child(_ramp(col if col.a > 0 else Color(0.55, 0.54, 0.5), solid))
		return root
	if JumpPiece.is_code(id):
		root.add_child(JumpPiece.new().setup(o, editor))
		return root
	if Block.is_block(id):
		root.add_child(Block.build(o, solid, mode))
		return root
	if id == "zone_gate":
		root.add_child(_zone_gate(o, solid))
		return root
	if id == "ladder":
		root.scale = Vector3.ONE
		root.add_child(Ladder.new().setup(ladder_len(o), col))
		return root
	if is_marker(id):
		if editor: root.add_child(_marker(id))
		return root
	if ModelLib.is_model(id):                       # 내 모델: box / exact-shape / no collision as chosen at import
		var mn := ModelLib.instance(id); root.add_child(mn)
		var inf := info(id)
		if solid:
			if String(inf.get("col", "box")) == "shape" and ModelLib.has(id):
				# doors (문: 통과, the default): an open leaf left standing in the doorway closes it - at a smaller size
				# a doorway is barely a body wide, and neither the bots' navmesh nor the player gets through
				var door_pass := String((inf.get("set", {}) as Dictionary).get("door", "pass")) != "block"
				for g in ModelLib.meshes(mn):
					if door_pass and ModelLib.is_door(g): continue
					(g as MeshInstance3D).create_trimesh_collision()
					# imported maps are often single sheets (no thickness): solid from both sides, or a body that
					# touches the back face slips in and is wedged there
					for cs in (g as Node).find_children("*", "CollisionShape3D", true, false):
						if (cs as CollisionShape3D).shape is ConcavePolygonShape3D: ((cs as CollisionShape3D).shape as ConcavePolygonShape3D).backface_collision = true
			else:
				var s: Array = inf.get("size", [1, 1, 1]); var off: Array = inf.get("off", [0, 0])
				var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
				bs.size = Vector3(float(s[0]), float(s[1]), float(s[2])); cs.shape = bs
				cs.position = Vector3(float(off[0]), float(inf.get("ymin", 0.0)) + float(s[1]) * 0.5, float(off[1]))
				sb.add_child(cs); root.add_child(sb)
			if mode == 2:
				for sb in root.find_children("*", "StaticBody3D", true, false): (sb as StaticBody3D).collision_layer = 2
		return root
	var minf := info(id)
	if minf.has("path"):                            # a model the built-in maps use from elsewhere (assets/city ...)
		if not ResourceLoader.exists(String(minf["path"])): return root
		var cm: Node3D = (load(String(minf["path"])) as PackedScene).instantiate(); root.add_child(cm)
		cm.scale = Vector3.ONE * float(minf.get("pscale", 1.0))
		if solid:                                    # (the editor needs them too: its route check bakes a navmesh)
			match String(minf.get("colmode", "box")):
				"mesh":
					for mi in cm.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).create_trimesh_collision()
				"box":
					var s: Array = minf["size"]; var off: Array = minf.get("off", [0, 0])
					var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
					bs.size = Vector3(float(s[0]), float(s[1]), float(s[2])); cs.shape = bs
					cs.position = Vector3(float(off[0]), float(minf.get("ymin", 0.0)) + float(s[1]) * 0.5, float(off[1]))
					sb.add_child(cs); root.add_child(sb)
			if mode == 2:
				for sb in root.find_children("*", "StaticBody3D", true, false): (sb as StaticBody3D).collision_layer = 2
		return root
	if not ResourceLoader.exists(DIR + id + ".glb"): return root
	var m: Node3D = (load(DIR + id + ".glb") as PackedScene).instantiate()
	root.add_child(m)
	var main := String(info(id).get("main", ""))
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		var is_col := String(g.name).begins_with("Col")
		if not is_col: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in g.mesh.get_surface_count():
			var sm := g.mesh.surface_get_material(s) as StandardMaterial3D
			if sm == null or sm.emission_enabled or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
			var dm := sm.duplicate() as StandardMaterial3D
			if col.a > 0 and sm.resource_name.split(".")[0] == main: dm.albedo_color = col
			dm.albedo_texture = _grime_tex(); dm.uv1_triplanar = true; dm.uv1_world_triplanar = true; dm.uv1_scale = Vector3.ONE * 0.12
			g.set_surface_override_material(s, dm)
		if is_col and solid:
			g.create_trimesh_collision()
			if mode == 2:                                   # layer 2: bodies collide (mask), shots / sight rays (mask 1) pass
				for sb in g.get_children():
					if sb is StaticBody3D: (sb as StaticBody3D).collision_layer = 2
	if solid:
		for sl in info(id).get("slopes", []): root.add_child(_slope(sl))
	if info(id).has("door"): root.add_child(Door.new().setup(o, editor))     # the leaves that open / close
	_extras(root, id, solid, editor)
	return root

## theme-set extras from mapkit.json: invisible colliders (crane mast), climbable ladders (barn loft), shallow water,
## fire / smoke particles, and at night real lights (a budget for the phone; past it they only glow)
static func _extras(root: Node3D, id: String, solid: bool, editor: bool) -> void:
	var inf := info(id)
	if solid:
		for b in inf.get("blocks", []):
			var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
			bs.size = Vector3(float(b[3]), float(b[4]), float(b[5])); cs.shape = bs; cs.position = Vector3(float(b[0]), float(b[1]), float(b[2]))
			sb.add_child(cs); root.add_child(sb)
	for gp in inf.get("glass", []):                     # window panes: shatter on the first shot
		var p := GlassPane.new().setup(float(gp[3]), float(gp[4]))
		p.position = Vector3(float(gp[0]), float(gp[1]), float(gp[2])); root.add_child(p)
	for ld in inf.get("ladders", []):
		var l := Ladder.new().setup(float(ld[4]))
		l.position = Vector3(float(ld[0]), float(ld[1]), float(ld[2])); l.rotation_degrees.y = float(ld[3]); root.add_child(l)
	if inf.has("water") and not editor:
		var w: Array = inf["water"]
		var t := Transform3D(root.basis, root.position) * Transform3D(Basis(), Vector3(float(w[0]), 0, float(w[1])))
		waters.append([t.affine_inverse(), float(w[2]), float(w[3]), float(w[4])])
	for f in inf.get("fx", []):
		var p := Vector3(float(f[1]), float(f[2]), float(f[3])); var r := float(f[4])
		if String(f[0]) == "fire":
			root.add_child(FxCos.emitter({"n": 16, "life": 0.6, "size": 0.55, "mat": FxCos.glow_mat("glow"), "spread": 12.0, "vel": Vector2(0.6, 1.4),
				"grav": Vector3(0, 1.2, 0), "box": Vector3(r, 0.05, r), "rot": true, "pos": p,
				"ramp": FxCos.ramp([Color(1, 0.85, 0.4, 0.8), Color(1, 0.45, 0.1, 0.7), Color(0.3, 0.08, 0.03, 0.0)])}))
		else:
			root.add_child(FxCos.emitter({"n": 22, "life": 5.0, "size": 2.2, "tex": "smoke", "add": false, "spread": 10.0, "vel": Vector2(0.8, 1.4),
				"grav": Vector3(0.25, 0.5, 0), "box": Vector3(r, 0.1, r), "rot": true, "spin": 20.0, "pos": p, "scale": Vector2(0.6, 1.4),
				"curve": FxCos.shrink(0.4, 1.0), "ramp": FxCos.ramp([Color(0.3, 0.29, 0.28, 0.0), Color(0.32, 0.31, 0.3, 0.75), Color(0.45, 0.44, 0.43, 0.0)])}))
	if lights_on:
		for lt in inf.get("lights", []):
			if _lights >= MAX_LIGHTS: break
			_lights += 1
			var c: Array = lt["c"]; var e := float(lt["e"])
			var L: Light3D
			if String(lt["k"]) == "spot":
				var sp := SpotLight3D.new(); sp.spot_range = 22.0; sp.spot_angle = clampf(float(lt["a"]) * 0.5, 20.0, 70.0); sp.spot_attenuation = 0.8
				var d: Array = lt["d"]; var dv := Vector3(float(d[0]), float(d[1]), float(d[2])).normalized()
				sp.basis = Basis.looking_at(dv, Vector3.FORWARD if absf(dv.y) > 0.99 else Vector3.UP)
				sp.light_energy = clampf(e / 600.0, 1.5, 8.0); L = sp
			else:
				var om := OmniLight3D.new(); om.omni_range = clampf(sqrt(e) * 0.45, 6.0, 14.0); om.omni_attenuation = 1.2
				om.light_energy = clampf(e / 300.0, 1.0, 3.0); L = om
			L.light_color = Color(float(c[0]), float(c[1]), float(c[2])); L.shadow_enabled = false
			L.position = Vector3(float(lt["p"][0]), float(lt["p"][1]), float(lt["p"][2]))
			root.add_child(L)

## stairs walk as a smooth slope: an invisible wedge through the front edge of every step (from mapkit.json, Blender
## coords: start x, y, ground z, direction rz, run, rise, width) - no stepping jitter, and the navmesh goes over it
## can it lean over? (not stairs / doors / decks / ramps / markers: their walking slopes and hinges assume upright)
static func can_tilt(id: String) -> bool:
	var inf := info(id)
	return not (is_marker(id) or JumpPiece.is_code(id) or id == "ramp" or id == "ladder" or id == "zone_gate" or inf.has("terrain") or inf.has("water") or inf.has("slopes") or inf.has("door") or id.begins_with("deck_") or id.begins_with("floor"))

## the transform of a placed object (yaw, then tilt), and the lowest point of its box (to sit it on the ground)
static func basis_of(o: Array) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(float(o[10]) if o.size() > 10 else 0.0), deg_to_rad(float(o[4])), deg_to_rad(float(o[11]) if o.size() > 11 else 0.0)))

static func lowest(o: Array) -> float:
	var inf := box(o); var s: Array = inf.get("size", [1, 1, 1]); var off: Array = inf.get("off", [0, 0])
	var y0 := float(inf.get("ymin", 0.0)); var k := float(o[5]); var b := basis_of(o); var S := stretch_of(o) if can_stretch(String(o[0])) else Vector3.ONE
	var lo := 1e9
	for cx in [-0.5, 0.5]:
		for cy in [0.0, 1.0]:
			for cz in [-0.5, 0.5]:
				var p := Vector3(float(off[0]) + cx * float(s[0]), y0 + cy * float(s[1]), float(off[1]) + cz * float(s[2])) * k * S
				lo = minf(lo, (b * p).y)
	return lo

## the property a new object starts with (catalogue default: bushes are decoration, the chain-link fence is a fence)
static func default_mode(id: String) -> int:
	if is_marker(id): return 0
	if ModelLib.is_model(id): return int(info(id).get("solid", 1))
	return int(info(id).get("solid", 1))

# ---------------------------------------------------------------- power lines
const WIRE_REACH := 30.0
## wires between neighbouring poles: each pole joins its nearest pole (and the one after, along a street) within
## 30 m; the poles' cross arms turn across the line. Returns the wire mesh node; turns the poles' model (child 0)
static func wires(objs: Array, nodes: Array) -> Node3D:
	var poles := []
	for i in objs.size():
		var o: Array = objs[i]
		if String(o[0]) == "utility_pole" and (o.size() <= 10 or absf(float(o[10])) < 5.0) and (o.size() <= 11 or absf(float(o[11])) < 5.0): poles.append(i)   # (a fallen pole carries no wires)
	var root := Node3D.new(); root.name = "Wires"
	if poles.size() < 2: return root
	var P := func(i: int) -> Vector3: return Vector3(float(objs[i][1]), float(objs[i][2]), float(objs[i][3]))
	var pairs := {}
	for a in poles:
		var best := []
		for b in poles:
			if a == b: continue
			var d: float = (P.call(a) as Vector3).distance_to(P.call(b))
			if d <= WIRE_REACH: best.append([d, b])
		best.sort_custom(func(x, y) -> bool: return x[0] < y[0])
		for k in mini(2, best.size()):
			var b: int = best[k][1]
			if k == 1 and (P.call(b) - P.call(a)).normalized().dot((P.call(best[0][1]) - P.call(a)).normalized()) > 0.3: continue   # 2nd only the other way
			pairs[Vector2i(mini(a, b), maxi(a, b))] = true
	# cross arm across the (average) line direction
	var dirs := {}
	for pr in pairs:
		var d: Vector3 = P.call(pr.y) - P.call(pr.x); d.y = 0; d = d.normalized()
		for i in [pr.x, pr.y]:
			var prev: Vector3 = dirs.get(i, Vector3.ZERO)
			dirs[i] = prev + (d if prev.dot(d) >= 0 else -d)
	var yaw := {}
	for i in dirs:
		var d: Vector3 = (dirs[i] as Vector3).normalized()
		yaw[i] = atan2(-d.x, -d.z)
		if i < nodes.size() and is_instance_valid(nodes[i]) and (nodes[i] as Node3D).get_child_count() > 0:
			((nodes[i] as Node3D).get_child(0) as Node3D).rotation.y = yaw[i] - deg_to_rad(float(objs[i][4]))
	var ins: Array = info("utility_pole").get("wire", [[-1, 8.64, 0], [0, 8.64, 0], [1, 8.64, 0]])
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pr in pairs:
		for w in ins:
			var lp := Vector3(float(w[0]), float(w[1]), float(w[2]))
			var a: Vector3 = P.call(pr.x) + Basis(Vector3.UP, yaw[pr.x]) * (lp * float(objs[pr.x][5]))
			var b: Vector3 = P.call(pr.y) + Basis(Vector3.UP, yaw[pr.y]) * (lp * float(objs[pr.y][5]))
			if (a - P.call(pr.x)).dot(b - P.call(pr.y)) < 0 and absf(lp.x) > 0.1:   # arms face opposite ways: same side
				b = P.call(pr.y) + Basis(Vector3.UP, yaw[pr.y]) * (Vector3(-lp.x, lp.y, lp.z) * float(objs[pr.y][5]))
			_wire(st, a, b, a.distance_to(b) * 0.03)
	st.generate_normals()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.08, 0.08, 0.09); m.roughness = 0.6; mi.material_override = m
	root.add_child(mi)
	return root

## one sagging wire: a thin 4-sided tube along a parabola
static func _wire(st: SurfaceTool, a: Vector3, b: Vector3, sag: float, n := 12, r := 0.02) -> void:
	var pts := []
	for i in n + 1:
		var t := float(i) / n
		pts.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	var side := (b - a).cross(Vector3.UP).normalized() * r; var up := Vector3(0, r, 0)
	var ring := [side, up, -side, -up]
	for i in n:
		var p0: Vector3 = pts[i]; var p1: Vector3 = pts[i + 1]
		for k in 4:
			var o0: Vector3 = ring[k]; var o1: Vector3 = ring[(k + 1) % 4]
			for v in [p0 + o0, p1 + o0, p1 + o1, p0 + o0, p1 + o1, p0 + o1]: st.add_vertex(v)

static func _slope(sl: Array) -> StaticBody3D:
	var S := Vector3(float(sl[0]), float(sl[2]), -float(sl[1]))
	var rz := float(sl[3]); var run := float(sl[4]); var rise := float(sl[5]); var w := float(sl[6]) * 0.5 + 0.2   # (+20 cm a side: right out to the steps' ends, so their edges never catch a foot)
	var d := Vector3(cos(rz), 0, -sin(rz)); var sd := d.cross(Vector3.UP).normalized()
	# 6 cm above the step corners (a capsule never catches an edge), carried flat over the top tread onto what is above
	const LIFT := 0.06
	var E := S + d * run; var T := E + d * 0.3; var up := Vector3.UP
	var pts := PackedVector3Array()
	for side in [sd * w, -sd * w]:
		pts.append_array([S - d * 0.3 + side, S + side, S + side + up * LIFT, E + side + up * (rise + LIFT), T + side + up * (rise + LIFT), T + side + up * (rise - 0.3), E + side])   # (a 30 cm lead-in: no lip at the foot)
	var sh := ConvexPolygonShape3D.new(); sh.points = pts
	var cs := CollisionShape3D.new(); cs.shape = sh
	var sb := StaticBody3D.new(); sb.name = "StairSlope"; sb.add_child(cs)
	return sb

## a concrete ramp (wedge) rising toward local -Z: walkable slope, the way onto platforms / containers
static func _ramp(c: Color, solid: bool) -> Node3D:
	var n := Node3D.new()
	var s: Array = MARKERS["ramp"]["size"]
	var w := float(s[0]); var h := float(s[1]); var l := float(s[2])
	var pts := PackedVector3Array([Vector3(-w / 2, 0, l / 2), Vector3(w / 2, 0, l / 2), Vector3(-w / 2, 0, -l / 2), Vector3(w / 2, 0, -l / 2),
		Vector3(-w / 2, h, -l / 2), Vector3(w / 2, h, -l / 2)])
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in [[0, 1, 5], [0, 5, 4], [2, 4, 5], [2, 5, 3], [0, 4, 2], [1, 3, 5], [0, 2, 3], [0, 3, 1]]:
		for i in t: st.add_vertex(pts[i])
	st.generate_normals()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.9; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = _grime_tex(); m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE * 0.12
	mi.material_override = m; n.add_child(mi)
	if solid:
		var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var sh := ConvexPolygonShape3D.new(); sh.points = pts
		cs.shape = sh; sb.add_child(cs); n.add_child(sb)
	return n

static func _marker(id: String) -> Node3D:
	var d: Dictionary = MARKERS[id]
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var c: Color = d["col"]
	if id.begins_with("site_"):
		var bm := BoxMesh.new(); bm.size = Vector3(8, 0.06, 8); mi.mesh = bm
	elif id == "sp_zombie":                    # 좀비 출현: a 4 m circle (the 넓이 setting scales it); they come out anywhere in it
		var cm2 := CylinderMesh.new(); cm2.top_radius = 2.0; cm2.bottom_radius = 2.0; cm2.height = 0.08; mi.mesh = cm2
		var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 1.9; tm.outer_radius = 2.0; ring.mesh = tm
		var rm := StandardMaterial3D.new(); rm.albedo_color = c; rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; ring.material_override = rm; ring.position.y = 0.1; n.add_child(ring)
	else:
		var cm := CylinderMesh.new(); cm.top_radius = 0.6; cm.bottom_radius = 0.6; cm.height = 0.08; mi.mesh = cm
	var m := StandardMaterial3D.new(); m.albedo_color = Color(c.r, c.g, c.b, 0.55); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mi.material_override = m; mi.position.y = 0.04
	n.add_child(mi)
	var lb := Label3D.new(); lb.text = Lang.t(String(d["name"])); lb.font_size = 64; lb.pixel_size = 0.01; lb.outline_size = 12
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lb.modulate = c; lb.position = Vector3(0, 1.6, 0); lb.no_depth_test = true
	n.add_child(lb)
	if not id.begins_with("site_"):            # a standing soldier-height post so spawns read from far away
		var p := MeshInstance3D.new(); var pc := CylinderMesh.new(); pc.top_radius = 0.06; pc.bottom_radius = 0.06; pc.height = 1.4
		p.mesh = pc; p.position.y = 0.7; p.material_override = m; n.add_child(p)
	return n

## 구역 바리케이드: planks across a 4 m gap with posts and a hazard stripe; 좀비 서바이벌 drops it at its wave
## (o[8] the wave it opens, o[9] the area's name); solid until then for players and zombies alike
static func gate_wave(o: Array) -> int: return int(o[8]) if o.size() > 8 and float(o[8]) >= 2.0 else 3
static func gate_name(o: Array) -> String: return String(o[9]) if o.size() > 9 and o[9] is String else ""
static func _zone_gate(o: Array, solid: bool) -> Node3D:
	var n := Node3D.new(); n.name = "Gate"
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.42, 0.30, 0.18); wood.roughness = 0.95
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.24, 0.17, 0.10)
	var yel := StandardMaterial3D.new(); yel.albedo_color = Color(0.95, 0.75, 0.10)
	var box := func(c: Vector3, s: Vector3, m: Material) -> void:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s; mi.mesh = bm; mi.material_override = m; mi.position = c; n.add_child(mi)
	for i in 5: box.call(Vector3(0, 0.35 + i * 0.58, 0), Vector3(4.2, 0.46, 0.12), wood)
	for sx in [-1.9, 1.9]: box.call(Vector3(sx, 1.5, 0), Vector3(0.18, 3.0, 0.3), dark)
	for sz in [0.09, -0.09]: box.call(Vector3(0, 1.55, sz), Vector3(3.6, 0.22, 0.04), yel)
	for side in [1.0, -1.0]:
		var lb := Label3D.new(); var nm := gate_name(o)
		lb.text = Lang.t("웨이브 %d 개방%s") % [gate_wave(o), ("\n" + Lang.t(nm)) if nm != "" else ""]; lb.font_size = 44; lb.pixel_size = 0.01
		lb.modulate = Color(1, 0.95, 0.8); lb.outline_size = 8; lb.double_sided = false
		lb.position = Vector3(0, 2.35, 0.1 * side); lb.rotation_degrees.y = 0.0 if side > 0 else 180.0; n.add_child(lb)
	if solid:
		var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(4.0, 3.0, 0.35)
		cs.shape = bs; cs.position.y = 1.5; sb.add_child(cs); n.add_child(sb)
	return n

static func _grime_tex() -> NoiseTexture2D:
	if _grime == null: _grime = MapZCity._grime_tex()
	return _grime
