class_name MapGround
## 제작 · 맵: the ground a map is built on - width x length (30-120 m), a shape (직사각형 / ㄱ자 / ㄷ자 / 십자 / 원형) and a floor
## (콘크리트 / 아스팔트 / 흙 / 모래 / 잔디 / 눈). Worked out on a 1 m grid: the walkable floor is one mesh with its own
## collider, the edge is a low kerb you can see plus an invisible 30 m wall just outside it (shots stop there too),
## and outside the shape a dark apron so the world does not end in the sky. Used by the editor and by the match.

const SHAPES := [["rect", "직사각형"], ["L", "ㄱ자"], ["U", "ㄷ자"], ["cross", "십자"], ["round", "원형"], ["draw", "직접 그리기"]]
const CELL := 2.0                  # 직접 그리기: the ground is painted in 2 x 2 m cells
static var _cache := {}            # encoded cells -> bytes
const FLOORS := {"conc": ["콘크리트", Color(0.40, 0.40, 0.39)], "asph": ["아스팔트", Color(0.17, 0.17, 0.18)],
	"dirt": ["흙", Color(0.42, 0.33, 0.24)], "sand": ["모래", Color(0.74, 0.65, 0.47)],
	"grass": ["잔디", Color(0.30, 0.44, 0.20)], "snow": ["눈", Color(0.88, 0.90, 0.93)]}
const MIN := 30
const MAX := 250                  # (big imported map models; the editor's ＋ goes past 120 m too)

static func dims(d: Dictionary) -> Vector2i:
	var s := int(d.get("size", 60))
	return Vector2i(clampi(int(d.get("w", s)), MIN, MAX), clampi(int(d.get("h", s)), MIN, MAX))

## is world point (x, z) on the ground (the map is centred on 0, 0; -z = the top of the top view)
static func inside(d: Dictionary, x: float, z: float) -> bool:
	var D := dims(d); var hw := D.x * 0.5; var hh := D.y * 0.5
	if absf(x) > hw or absf(z) > hh: return false
	if String(d.get("shape", "rect")) == "draw":
		var g := grid(d); var c := cells_of(d)
		var i := clampi(int((x + hw) / CELL), 0, g.x - 1); var j := clampi(int((z + hh) / CELL), 0, g.y - 1)
		return c.size() == g.x * g.y and c[j * g.x + i] == 1
	var u := (x + hw) / D.x; var v := (z + hh) / D.y          # 0..1 across / down
	match int(d.get("rot", 0)) % 360:                          # 모양 회전: turn the pattern a quarter at a time (inside the same W x H)
		90: var t := u; u = v; v = 1.0 - t
		180: u = 1.0 - u; v = 1.0 - v
		270: var t := u; u = 1.0 - v; v = t
	match String(d.get("shape", "rect")):
		"L": return not (u < 0.5 and v > 0.5)                 # ㄱ: the top row and the right column
		"U": return not (u > 0.4 and v > 0.34 and v < 0.66)   # ㄷ: open to the right
		"cross": return not ((u < 0.3 or u > 0.7) and (v < 0.3 or v > 0.7))
		"round": return pow((u - 0.5) * 2.0, 2) + pow((v - 0.5) * 2.0, 2) <= 1.0
	return true

# ---------------------------------------------------------------- 직접 그리기 (painted ground)
static func grid(d: Dictionary) -> Vector2i:
	var D := dims(d)
	return Vector2i(int(ceil(D.x / CELL)), int(ceil(D.y / CELL)))

## the painted cells (1 byte each, row by row) from the map data ("cells": gzip + base64, small in share codes)
static func cells_of(d: Dictionary) -> PackedByteArray:
	var key := String(d.get("cells", ""))
	if key == "": return PackedByteArray()
	if not _cache.has(key):
		var g := grid(d)
		var raw := Marshalls.base64_to_raw(key)
		_cache[key] = raw.decompress(g.x * g.y, FileAccess.COMPRESSION_GZIP) if raw.size() else PackedByteArray()
		if _cache.size() > 64: _cache.clear()
	return _cache[key]

static func encode(cells: PackedByteArray) -> String:
	var key := Marshalls.raw_to_base64(cells.compress(FileAccess.COMPRESSION_GZIP))
	_cache[key] = cells
	return key

## cells sampled from what the ground is now (a preset shape, or painted cells at another size): painting starts from it
static func cells_from(d: Dictionary, into: Dictionary) -> PackedByteArray:
	var g := grid(into); var D := dims(into); var out := PackedByteArray(); out.resize(g.x * g.y)
	for j in g.y:
		for i in g.x:
			out[j * g.x + i] = 1 if inside(d, -D.x * 0.5 + (i + 0.5) * CELL, -D.y * 0.5 + (j + 0.5) * CELL) else 0
	return out

static func floor_color(d: Dictionary) -> Color:
	return (FLOORS.get(String(d.get("floor", "conc")), FLOORS["conc"]) as Array)[1]

## the ground for `d`: {"floor": StaticBody3D (mesh + collider), "edge": Node3D (kerb + walls), "apron": MeshInstance3D}
static func build(d: Dictionary, editor := false, grid_lines := true) -> Node3D:
	var D := dims(d); var hw := D.x * 0.5; var hh := D.y * 0.5
	var nx := D.x + 2; var nz := D.y + 2                       # 1 m cells, one cell of padding round the outside
	var cell := func(i: int, j: int) -> bool: return inside(d, -hw - 1.0 + i + 0.5, -hh - 1.0 + j + 0.5)
	var ins := PackedByteArray(); ins.resize(nx * nz)
	for j in nz:
		for i in nx: ins[j * nx + i] = 1 if cell.call(i, j) else 0
	var at := func(i: int, j: int) -> int: return ins[j * nx + i] if i >= 0 and j >= 0 and i < nx and j < nz else 0
	var root := Node3D.new(); root.name = "Ground"
	# --- floor: per row, runs of inside cells -> top quads (+ a 0.2 m side where it ends)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := PackedVector3Array()
	var quad := func(a: Vector3, b: Vector3, c: Vector3, e: Vector3) -> void:
		for v in [a, b, c, a, c, e]: st.add_vertex(v); tris.append(v)
	for j in nz:
		var i := 0
		while i < nx:
			if at.call(i, j) == 0: i += 1; continue
			var i0 := i
			while i < nx and at.call(i, j) == 1: i += 1
			var x0 := -hw - 1.0 + i0; var x1 := -hw - 1.0 + i; var z0 := -hh - 1.0 + j; var z1 := z0 + 1.0
			quad.call(Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1))
	st.generate_normals()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.name = "Floor"
	var m := StandardMaterial3D.new(); m.roughness = 0.95
	var fc := floor_color(d)
	if editor and grid_lines:                                  # editor: the 1 m grid on the floor colour
		var img := Image.create(64, 64, false, Image.FORMAT_RGB8); img.fill(fc)
		for k in 64: img.set_pixel(k, 0, fc.darkened(0.25)); img.set_pixel(0, k, fc.darkened(0.25))
		m.albedo_texture = ImageTexture.create_from_image(img); m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.uv1_scale = Vector3.ONE
	else:
		m.albedo_color = fc; m.albedo_texture = MapKit._grime_tex(); m.uv1_scale = Vector3.ONE * 0.08
	m.uv1_triplanar = true; m.uv1_world_triplanar = true
	mi.material_override = m
	var body := StaticBody3D.new(); body.name = "FloorBody"
	var sh := ConcavePolygonShape3D.new(); sh.set_faces(tris)
	var cs := CollisionShape3D.new(); cs.shape = sh; body.add_child(cs); body.add_child(mi)
	root.add_child(body)
	# --- edge: outside cells touching the floor -> a kerb (seen) and a tall wall (felt), merged per row
	var edge := Node3D.new(); edge.name = "Edge"; root.add_child(edge)
	var km := StandardMaterial3D.new()
	if editor: km.albedo_color = Color(1.0, 0.48, 0.1); km.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else: km.albedo_color = Color(0.5, 0.49, 0.46); km.albedo_texture = MapKit._grime_tex(); km.uv1_triplanar = true; km.uv1_world_triplanar = true; km.uv1_scale = Vector3.ONE * 0.12
	var walls := StaticBody3D.new(); walls.name = "EdgeWalls"; edge.add_child(walls)
	for j in nz:
		var i := 0
		while i < nx:
			var is_edge := func(a: int, b: int) -> bool:
				return at.call(a, b) == 0 and (at.call(a + 1, b) == 1 or at.call(a - 1, b) == 1 or at.call(a, b + 1) == 1 or at.call(a, b - 1) == 1)
			if not is_edge.call(i, j): i += 1; continue
			var i0 := i
			while i < nx and is_edge.call(i, j): i += 1
			var c := Vector3(-hw - 1.0 + (i0 + i) * 0.5, 0, -hh - 1.0 + j + 0.5); var w := float(i - i0)
			var kb := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(w, 0.35 if not editor else 0.3, 1.0); kb.mesh = bm
			kb.material_override = km; kb.position = c + Vector3(0, bm.size.y * 0.5, 0); kb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			edge.add_child(kb)
			var col := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(w, 30.0, 1.0); col.shape = bs
			col.position = c + Vector3(0, 15.0 - 0.5, 0); walls.add_child(col)
	# --- apron: a dark plain round it all (below the floor, never walked on)
	var ap := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(D.x + 80, D.y + 80); ap.mesh = pm; ap.name = "Apron"
	var am := StandardMaterial3D.new(); am.albedo_color = fc.darkened(0.55) if not editor else Color(0.12, 0.13, 0.15); am.roughness = 1.0
	ap.material_override = am; ap.position.y = -0.06; ap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ap)
	return root
