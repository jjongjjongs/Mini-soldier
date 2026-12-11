class_name MapZCity
extends MapPlan
## 폐허 도심 (ruined downtown) zombie map, modelled in Blender (tools/blender/maps/zcity_v2.py --build +
## export_zcity.py): subway plaza -> crossing -> mall -> military checkpoint / hospital, opened wave by wave.
## Here: load the model, collisions for every Col_* / Block_* mesh (Block = invisible walls), grime on the flat
## colours (triplanar noise, bricks on brick walls), the burning tanker + smoke columns, radar map, navmesh.

static var _grime: NoiseTexture2D
static var _brick: ImageTexture

func build_zcity() -> Dictionary:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/maps/zcity.json"))
	_hw = 38.0; _hh = 30.0; _bx = _hw; _bz = _hh
	# dusk: low orange sun, warm haze
	_env(Color(0.86, 0.6, 0.42), Color(0.58, 0.56, 0.6), 1.0, Vector3(-22, -60, 0), Color(1.0, 0.7, 0.5), 1.3, Color(0.72, 0.55, 0.45), 0.0035)
	for l in root.find_children("*", "DirectionalLight3D", false, false): (l as DirectionalLight3D).directional_shadow_max_distance = 30.0
	var model: Node3D = (load("res://assets/maps/zcity.gltf") as PackedScene).instantiate()
	nav.add_child(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var nm := String(m.name)
		if nm.begins_with("Col_") or nm.begins_with("Block_"):
			m.create_trimesh_collision()
		if nm.begins_with("Block_"):
			for sb in m.get_children():
				if sb is StaticBody3D: (sb as StaticBody3D).collision_layer = 2
		if nm.begins_with("Block_") or nm.begins_with("Vis_fire"): m.visible = false; continue   # flames: particles instead of the white Blender shells
		if nm.begins_with("Vis_"): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for si in m.mesh.get_surface_count():
			var sm := m.mesh.surface_get_material(si) as StandardMaterial3D
			if sm == null or sm.emission_enabled or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
			var dm := sm.duplicate() as StandardMaterial3D
			dm.albedo_texture = _brick_tex() if _is_brick(nm) else _grime_tex()
			dm.uv1_triplanar = true; dm.uv1_world_triplanar = true
			dm.uv1_scale = Vector3.ONE * (0.25 if _is_brick(nm) else 0.12)
			m.set_surface_override_material(si, dm)
	for f in d.get("fire", []): _fire(Vector3(f[0], f[1] + 1.3, f[2]))   # on top of the tank, not inside it
	for s in d.get("smoke", []): _smoke(Vector3(s[0], s[1], s[2]))
	Radar.overview = load("res://assets/maps/zcity_overview.png")
	_room_extras(d)
	nav.bake_finished.connect(MapZCity.drop_nav_islands.bind(nav))
	_bake_colliders()
	var b: Array = d["bounds"]
	var p: Array = d["player"]
	var z0: Array[Vector3] = []
	for s in d["zones"][0]["spawns"]: z0.append(Vector3(s[0], s[1], s[2]))
	return {"player": Vector3(p[0], p[1], p[2]), "zombie": z0, "ffa": z0, "red": z0, "blue": z0,
		"bounds": Rect2(b[0], b[1], b[2], b[3]), "zones": d["zones"]}

static func _is_brick(nm: String) -> bool:
	return nm.contains("brick")

## soft dirty variation: white-ish noise the flat colour is multiplied by
static func _grime_tex() -> NoiseTexture2D:
	if _grime == null:
		var n := FastNoiseLite.new(); n.frequency = 0.012; n.fractal_octaves = 5
		_grime = NoiseTexture2D.new(); _grime.width = 256; _grime.height = 256; _grime.seamless = true; _grime.noise = n
		var g := Gradient.new(); g.set_color(0, Color(0.6, 0.58, 0.55)); g.set_color(1, Color(1.0, 1.0, 1.0))
		_grime.color_ramp = g
	return _grime

## brick courses with mortar lines (a small tile repeated by the triplanar mapping)
static func _brick_tex() -> ImageTexture:
	if _brick == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
		for y in 64:
			for x in 64:
				var row := y / 16; var off := 16 if row % 2 else 0
				var mortar := y % 16 < 2 or (x + off) % 32 < 2
				var v := 0.72 if mortar else 0.9 + 0.1 * sin(float((x + off) / 32 * 7 + row * 3))
				img.set_pixel(x, y, Color(v, v, v))
		_brick = ImageTexture.create_from_image(img)
	return _brick

## Navmesh islands (car roofs, crate tops, ledges): a zombie that ends up on one takes it for "as close as I can get" and
## stands there for good. Pieces under `min_area` that no climb link leads to are cut out of the baked mesh; a zombie
## left on one is then off the mesh and its watchdog puts it back on the ground.
## Runs after every bake (the zone gates re-bake when an area opens).
static func drop_nav_islands(nav: NavigationRegion3D, min_area := 12.0) -> void:
	if not is_instance_valid(nav): return
	var nm := nav.navigation_mesh
	if nm == null or nm.get_polygon_count() == 0: return
	var vs := nm.get_vertices(); var par := PackedInt32Array(); par.resize(vs.size())
	var key := {}
	for i in vs.size():
		var k := Vector3i(vs[i] * 20.0)
		if key.has(k): par[i] = key[k]
		else: key[k] = i; par[i] = i
	var find := func(x: int) -> int:
		while par[x] != x: par[x] = par[par[x]]; x = par[x]
		return x
	for p in nm.get_polygon_count():
		var pl := nm.get_polygon(p)
		for j in range(1, pl.size()):
			var ra: int = find.call(pl[0]); var rb: int = find.call(pl[j])
			if ra != rb: par[ra] = rb
	var area := {}
	for p in nm.get_polygon_count():
		var pl := nm.get_polygon(p); var rt: int = find.call(pl[0]); var ar := 0.0
		for j in range(1, pl.size() - 1): ar += (vs[pl[j]] - vs[pl[0]]).cross(vs[pl[j + 1]] - vs[pl[0]]).length() * 0.5
		area[rt] = float(area.get(rt, 0.0)) + ar
	var keep := {}
	for rt in area:
		if area[rt] >= min_area: keep[rt] = true
	var ends: Array[Vector3] = []
	for l in nav.find_children("*", "NavigationLink3D", true, false):
		ends.append((l as NavigationLink3D).get_global_start_position()); ends.append((l as NavigationLink3D).get_global_end_position())
	if not ends.is_empty():
		for i in vs.size():
			var rt: int = find.call(i)
			if keep.has(rt): continue
			for e in ends:
				if absf(vs[i].y - e.y) < 1.0 and Vector2(vs[i].x - e.x, vs[i].z - e.z).length() < 1.5: keep[rt] = true; break
	if keep.size() == area.size(): return
	var out := nm.duplicate() as NavigationMesh
	out.clear_polygons()
	for p in nm.get_polygon_count():
		var pl := nm.get_polygon(p)
		if keep.has(find.call(pl[0])): out.add_polygon(pl)
	nav.navigation_mesh = out

## rooms carved into the hand-built maps: low windows the zombies climb in through ("vaults": [inside, outside, sill])
## and room lights ("lights": [x, y, z]), both written by the Blender export
func _room_extras(d: Dictionary) -> void:
	for v in d.get("vaults", []):
		_link(Vector3(v[0][0], v[0][1], v[0][2]), Vector3(v[1][0], v[1][1], v[1][2]), [Vector3(v[2][0], v[2][1], v[2][2])])
	var k := 0
	for q in d.get("lights", []):
		var l := OmniLight3D.new(); l.light_color = Color(0.92, 0.94, 1.0); l.light_energy = 1.3; l.omni_range = 7.0
		l.position = Vector3(q[0], q[1], q[2]); nav.add_child(l)
		if k % 3 == 1: l.set_script(preload("res://flicker_light.gd"))
		k += 1

## the burning tanker: rolling flames, embers, a flickering light
func _fire(at: Vector3) -> void:
	var f := FxCos.emitter({"n": 40, "life": 0.9, "size": 1.1, "mat": FxCos.glow_mat("glow"), "dir": Vector3.UP, "spread": 20.0,
		"vel": Vector2(1.5, 3.0), "grav": Vector3(0, 1.5, 0), "box": Vector3(3.0, 0.4, 1.2), "scale": Vector2(0.7, 1.4), "rot": true,
		"ramp": FxCos.ramp([Color(1, 0.85, 0.45, 0.9), Color(1, 0.5, 0.1, 0.8), Color(0.6, 0.12, 0.04, 0.4), Color(0.1, 0.08, 0.06, 0.0)])})
	nav.add_child(f); f.global_position = at
	var e := FxCos.emitter({"n": 16, "life": 1.6, "size": 0.08, "dir": Vector3.UP, "spread": 30.0, "vel": Vector2(2.0, 4.0), "grav": Vector3(0, 0.5, 0),
		"box": Vector3(3.0, 0.5, 1.2), "ramp": FxCos.ramp([Color(1, 0.8, 0.4, 1), Color(1, 0.4, 0.1, 0)])})
	nav.add_child(e); e.global_position = at + Vector3(0, 1.0, 0)
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.5, 0.2); l.light_energy = 3.0; l.omni_range = 14.0
	nav.add_child(l); l.global_position = at + Vector3(0, 2.5, 0)
	var t := l.create_tween().set_loops(); t.tween_property(l, "light_energy", 2.2, 0.13); t.tween_property(l, "light_energy", 3.3, 0.17)

## a column of dark smoke drifting up and away
func _smoke(at: Vector3) -> void:
	var s := FxCos.emitter({"n": 24, "life": 6.0, "size": 3.0, "mat": FxCos.glow_mat("glow", false), "dir": Vector3.UP, "spread": 12.0,
		"vel": Vector2(2.5, 3.5), "grav": Vector3(0.4, 0.2, 0.2), "scale": Vector2(0.8, 1.6), "rot": true,
		"curve": FxCos.shrink(0.6, 2.2), "ramp": FxCos.ramp([Color(0.18, 0.16, 0.15, 0.0), Color(0.16, 0.15, 0.14, 0.55), Color(0.3, 0.28, 0.27, 0.3), Color(0.4, 0.38, 0.36, 0.0)])})
	s.color = Color(0.2, 0.18, 0.17)
	(s.material_override as StandardMaterial3D).albedo_color = Color(0.25, 0.23, 0.22, 0.7)
	nav.add_child(s); s.global_position = at
