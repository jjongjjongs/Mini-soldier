class_name Block
## 커스텀 블록 (제작 · 맵, category 블록): a box whose 8 corners can be moved - a wedge is a box with its front top edge
## brought down. A placed block is a normal map object [id, x, y, z, yaw, scale, "#col", mode, ...] plus
##   o[17] PTS: the 8 corners in the piece's own space (24 numbers: x, y, z each), before o[5]
##   o[18] MATS: the material of each of the 6 faces (bottom, top, front +z, back -z, left -x, right +x)
## Corner order: bottom 0..3 = (-x,+z) (+x,+z) (+x,-z) (-x,-z), top 4..7 the same above them.
## The collider is the convex hull of the corners (exact for every shape the 4-point mode can make; an 8-point shape
## that is dented inward is filled in - the editor says so).

const CODE := {
	"blk_box": {"name": "상자 블록", "cat": "블록", "col": Color(0.74, 0.72, 0.69), "size": [2.0, 1.0, 2.0]},
	"blk_wedge": {"name": "쐐기 블록", "cat": "블록", "col": Color(0.74, 0.72, 0.69), "size": [2.0, 1.5, 3.0]},
}
const PTS := 17
const MATS := 18
const FACES := [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [2, 3, 7, 6], [3, 0, 4, 7], [1, 2, 6, 5]]   # (outward, counter-clockwise)
const FACE_NAMES := ["바닥", "윗면", "앞", "뒤", "왼쪽", "오른쪽"]
## face groups for the material row: [name, faces]
const GROUPS := [["전체", [0, 1, 2, 3, 4, 5]], ["윗면", [1]], ["옆면", [4, 5]], ["앞·뒤", [2, 3]], ["바닥", [0]]]
## materials: [key, name, texture (city kit, tiling), tint, metres per tile]
const MAT_LIST := [
	["conc", "콘크리트", "res://assets/maps/tex/T_Concrete_BaseColor.png", Color(1, 1, 1), 3.0],
	["brick", "벽돌", "res://assets/maps/tex/T_RedBrick_BaseColor.png", Color(1, 1, 1), 2.0],
	["wood", "나무", "res://assets/maps/tex/crate.png", Color(1, 1, 1), 1.5],
	["metal", "금속", "res://assets/maps/tex/T_MetalConcrete_BaseColor.png", Color(1, 1, 1), 3.0],
	["dirt", "흙", "res://assets/maps/tex/T_Dirt_BaseColor.png", Color(1, 1, 1), 3.0],
	["marble", "타일", "res://assets/maps/tex/T_MarbleFloor_BaseColor.png", Color(1, 1, 1), 2.0],
	["asphalt", "아스팔트", "res://assets/maps/tex/T_Concrete_Asphalt_BaseColor.png", Color(1, 1, 1), 4.0],
	["container", "컨테이너", "res://assets/maps/tex/container.png", Color(1, 1, 1), 2.5],
	["plain", "단색", "", Color(0.78, 0.76, 0.72), 3.0],
]

static func is_block(id: String) -> bool: return CODE.has(id)

static func default_pts(id: String) -> Array:
	var s: Array = CODE.get(id, CODE["blk_box"])["size"]
	var w := float(s[0]) * 0.5; var h := float(s[1]); var l := float(s[2]) * 0.5
	var front := 0.0 if id == "blk_wedge" else h          # 쐐기: the front top edge is down on the ground
	return [-w, 0, l, w, 0, l, w, 0, -l, -w, 0, -l, -w, front, l, w, front, l, w, h, -l, -w, h, -l]

static func default_mats(_id: String) -> Array: return ["conc", "conc", "conc", "conc", "conc", "conc"]

## what a new block is placed with (o[8..18])
static func extra(id: String) -> Array:
	if not is_block(id): return []
	return [0.0, 0.0, 0.0, 0.0, 0.0, false, 1.0, 1.0, 1.0, default_pts(id), default_mats(id)]

static func pts(o: Array) -> Array:
	var a: Array = o[PTS] if o.size() > PTS and o[PTS] is Array and (o[PTS] as Array).size() == 24 else default_pts(String(o[0]))
	var out := []
	for i in 8: out.append(Vector3(float(a[i * 3]), float(a[i * 3 + 1]), float(a[i * 3 + 2])))
	return out

static func flat(ps: Array) -> Array:
	var a := []
	for p in ps: a.append_array([snappedf((p as Vector3).x, 0.001), snappedf((p as Vector3).y, 0.001), snappedf((p as Vector3).z, 0.001)])
	return a

static func mats(o: Array) -> Array:
	var m: Array = o[MATS] if o.size() > MATS and o[MATS] is Array and (o[MATS] as Array).size() == 6 else default_mats(String(o[0]))
	return m.duplicate()

## the box around the corners in the catalogue's terms (size, off, ymin) - selection box, overlap check, minimap
static func box(o: Array) -> Dictionary:
	var ps := pts(o); var lo := Vector3(1e9, 1e9, 1e9); var hi := -lo
	for p in ps: lo = lo.min(p); hi = hi.max(p)
	var s := hi - lo
	return {"name": CODE[String(o[0])]["name"], "cat": "블록", "size": [maxf(s.x, 0.05), maxf(s.y, 0.05), maxf(s.z, 0.05)], "off": [(lo.x + hi.x) * 0.5, (lo.z + hi.z) * 0.5], "ymin": lo.y}

static var _mat_cache := {}
static func material(key: String, tint: Color) -> StandardMaterial3D:
	var ck := key + tint.to_html()
	if _mat_cache.has(ck): return _mat_cache[ck]
	var row: Array = MAT_LIST[0]
	for r in MAT_LIST: if r[0] == key: row = r
	var m := StandardMaterial3D.new(); m.roughness = 0.9
	m.albedo_color = (row[3] as Color) * (tint if tint.a > 0 else Color.WHITE)
	if String(row[2]) != "" and ResourceLoader.exists(String(row[2])):
		m.albedo_texture = load(String(row[2]))
	else:
		m.albedo_texture = MapKit._grime_tex()
		if tint.a > 0: m.albedo_color = tint
	m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE / float(row[4])
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mat_cache[ck] = m
	return m

## the block's mesh (one surface per face, so each can have its own material) and, when solid, its collider
static func build(o: Array, solid: bool, mode: int) -> Node3D:
	var n := Node3D.new(); n.name = "Block"
	var ps := pts(o); var ms := mats(o)
	var col := Color.from_string(String(o[6]), Color(0, 0, 0, 0)) if String(o[6]) != "" else Color(0, 0, 0, 0)
	var am := ArrayMesh.new()
	var c := Vector3.ZERO
	for p in ps: c += p
	c /= 8.0
	for f in 6:
		var q: Array = FACES[f]
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var any := false
		var tris := [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
		if _valley(ps, q, c): tris = [[q[0], q[1], q[3]], [q[1], q[2], q[3]]]   # (fold along the other diagonal: matches the hull)
		for t in tris:
			var a: Vector3 = ps[t[0]]; var b: Vector3 = ps[t[1]]; var d: Vector3 = ps[t[2]]
			var nr: Vector3 = (b - a).cross(d - a)
			if nr.length() < 1e-5: continue               # (a corner brought onto another: no triangle there)
			nr = nr.normalized()
			if nr.dot((a + b + d) / 3.0 - c) < 0.0: nr = -nr     # (a corner pulled through: still faces outward)
			st.set_normal(nr); st.add_vertex(a)
			if nr.dot((b - a).cross(d - a)) > 0.0: st.add_vertex(d); st.add_vertex(b)   # (Godot: clockwise is the front)
			else: st.add_vertex(b); st.add_vertex(d)
			any = true
		if not any: continue
		st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, material(String(ms[f]), col))
	var mi := MeshInstance3D.new(); mi.name = "Mesh"; mi.mesh = am; n.add_child(mi)
	if solid:
		var hull := PackedVector3Array()
		for p in ps:
			var dup := false
			for h in hull: if (h as Vector3).distance_to(p) < 0.005: dup = true
			if not dup: hull.append(p)
		if hull.size() >= 4:
			var sh := ConvexPolygonShape3D.new(); sh.points = hull
			var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); cs.shape = sh; sb.add_child(cs); n.add_child(sb)
			if mode == 2: sb.collision_layer = 2
	return n

## a bent face split along 0-2 would fold inward (the collider, a hull, folds outward): split it along 1-3 instead
static func _valley(ps: Array, q: Array, c: Vector3) -> bool:
	var a: Vector3 = ps[q[0]]; var nr: Vector3 = ((ps[q[1]] as Vector3) - a).cross((ps[q[2]] as Vector3) - a)
	if nr.length() < 1e-5: return false
	nr = nr.normalized()
	if nr.dot(c - a) > 0: nr = -nr
	return nr.dot((ps[q[3]] as Vector3) - a) > 0.01

## the slope of the top face (degrees, steepest of its two triangles) - the editor warns past 45° (not walkable)
static func slope(o: Array) -> float:
	var ps := pts(o); var worst := 0.0
	for t in [[4, 5, 6], [4, 6, 7]]:
		var nr: Vector3 = ((ps[t[1]] as Vector3) - ps[t[0]]).cross((ps[t[2]] as Vector3) - ps[t[0]])
		if nr.length() < 1e-5: continue
		worst = maxf(worst, rad_to_deg(acos(clampf(absf(nr.normalized().y), 0.0, 1.0))))
	return worst

## is the shape dented inward (its collider, the hull, would fill the dent)?
static func concave(o: Array) -> bool:
	var ps := pts(o)
	for f in FACES:
		var a: Vector3 = ps[f[0]]; var nr: Vector3 = ((ps[f[1]] as Vector3) - a).cross((ps[f[2]] as Vector3) - a)
		if nr.length() < 1e-5: nr = ((ps[f[2]] as Vector3) - a).cross((ps[f[3]] as Vector3) - a)
		if nr.length() < 1e-5: continue
		nr = nr.normalized()
		var c := Vector3.ZERO
		for p in ps: c += p
		if nr.dot(c / 8.0 - a) > 0: nr = -nr
		for p in ps:
			if nr.dot((p as Vector3) - a) > 0.02: return true
	return false
