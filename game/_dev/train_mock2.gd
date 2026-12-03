extends SceneTree
## 훈련장 v2 시안 2: realistic pass (map textures, berm, baffles, paper targets, plywood kill house,
## tyres, sandbags, flood lights) + a long weapon shelf with the centre "교체" prompt.
func _initialize() -> void:
	_run()

var w: Node3D
const T := "res://assets/maps/tex/%s.png"

func _tex(name: String, tint := Color(1, 1, 1), scale := 0.25) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_texture = load(T % name); m.albedo_color = tint
	m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE * scale; m.roughness = 0.92
	return m
func _flat(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal; return m
func _box(c: Vector3, s: Vector3, m: Material, yaw := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s; mi.mesh = bm
	mi.material_override = m; mi.position = c; mi.rotation_degrees.y = yaw; w.add_child(mi); return mi
func _cyl(c: Vector3, r: float, h: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = h
	mi.mesh = cm; mi.material_override = m; mi.position = c; w.add_child(mi); return mi
func _text(t: String, p: Vector3, size := 64, col := Color(1, 1, 1), flat := false, yaw := 0.0, outline := true) -> Label3D:
	var l := Label3D.new(); l.text = t; l.font_size = size; l.pixel_size = 0.01; l.modulate = col
	l.outline_size = 8 if outline else 0; l.outline_modulate = Color(0, 0, 0, 0.5); l.position = p
	if flat: l.rotation_degrees = Vector3(-90, yaw, 0)
	else: l.rotation_degrees.y = yaw
	w.add_child(l); return l

var _paper: StandardMaterial3D
func _paper_tex() -> StandardMaterial3D:
	if _paper: return _paper
	var img := Image.create(128, 192, false, Image.FORMAT_RGB8); img.fill(Color(0.92, 0.90, 0.84))
	var c := Vector2(64, 112)
	for y in 192:
		for x in 128:
			var d := Vector2(x, y).distance_to(c)
			if int(d) % 14 < 2 and d < 60: img.set_pixel(x, y, Color(0.1, 0.1, 0.1))
			if d < 8: img.set_pixel(x, y, Color(0.75, 0.1, 0.08))
			if Vector2(x, y).distance_to(Vector2(64, 30)) < 22 and int(Vector2(x, y).distance_to(Vector2(64, 30))) % 10 < 2: img.set_pixel(x, y, Color(0.1, 0.1, 0.1))
	_paper = StandardMaterial3D.new(); _paper.albedo_texture = ImageTexture.create_from_image(img); _paper.roughness = 1.0
	return _paper
func _target(p: Vector3, yaw := 0.0) -> void:            # wooden stand + paper silhouette target
	var wood := _tex("crate", Color(0.9, 0.85, 0.78), 1.0)
	for s in [-0.38, 0.38]: _box(p + Vector3(s, 0.85, 0), Vector3(0.07, 1.7, 0.07), wood, yaw)
	_box(p + Vector3(0, 0.05, 0), Vector3(1.0, 0.1, 0.5), wood, yaw)
	var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(0.7, 1.05); q.mesh = qm
	q.material_override = _paper_tex(); q.position = p + Vector3(0, 1.3, 0.04); q.rotation_degrees.y = yaw; w.add_child(q)
func _sandbags(a: Vector3, n: int, axis := Vector3(1, 0, 0), rows := 2) -> void:
	var m := _tex("T_Dirt_BaseColor", Color(0.80, 0.74, 0.56), 1.5)
	for r in rows:
		for i in n:
			var b := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.5; sm.height = 1.0; b.mesh = sm
			b.material_override = m
			b.position = a + axis * (i * 0.56 + (r % 2) * 0.28) + Vector3(0, 0.12 + r * 0.22, 0)
			b.scale = Vector3(0.62, 0.26, 0.40) if axis.x > 0.5 else Vector3(0.40, 0.26, 0.62)
			w.add_child(b)

func _tyres(p: Vector3, n: int) -> void:
	var m := _flat(Color(0.08, 0.08, 0.09), 0.95)
	for i in n:
		var t := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.22; tm.outer_radius = 0.42; t.mesh = tm
		t.material_override = m; t.position = p + Vector3(0, 0.1 + i * 0.2, 0); w.add_child(t)
func _flood(p: Vector3, yaw: float) -> void:
	var metal := _flat(Color(0.35, 0.37, 0.40), 0.5, 0.6)
	_cyl(p + Vector3(0, 4, 0), 0.1, 8.0, metal)
	var head := _box(p + Vector3(0, 8.1, 0), Vector3(1.2, 0.4, 0.3), metal, yaw)
	var lamp := _box(p + Vector3(0, 8.0, 0) + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0, 0, 0.17), Vector3(1.0, 0.25, 0.04), _flat(Color(1, 0.97, 0.85)), yaw)
	(lamp.material_override as StandardMaterial3D).emission_enabled = true
	(lamp.material_override as StandardMaterial3D).emission = Color(1, 0.95, 0.8)

func _run() -> void:
	await process_frame
	w = Node3D.new(); root.add_child(w)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -35, 0); sun.shadow_enabled = true; sun.light_energy = 1.0
	sun.light_color = Color(1.0, 0.96, 0.9); w.add_child(sun)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.60, 0.72, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.9, 0.93, 1.0); e.ambient_light_energy = 0.42
	e.fog_enabled = true; e.fog_light_color = Color(0.72, 0.78, 0.86); e.fog_density = 0.004
	we.environment = e; w.add_child(we)
	var concrete := _tex("T_Concrete_BaseColor", Color(0.82, 0.82, 0.80))
	var asphalt := _tex("T_Concrete_Asphalt_BaseColor", Color(0.75, 0.75, 0.75))
	var dirt := _tex("T_Dirt_BaseColor", Color(0.85, 0.78, 0.66))
	var mconc := _tex("T_MetalConcrete_BaseColor", Color(0.80, 0.82, 0.84))
	var trim := _tex("T_Trim_BaseColor", Color(0.9, 0.9, 0.9))
	var ply := _tex("T_Concrete_BaseColor", Color(0.86, 0.70, 0.50), 0.6)        # plywood: warm, fine grain
	var dark := _flat(Color(0.18, 0.19, 0.21))
	var yellow := _flat(Color(0.95, 0.72, 0.10))
	var steel := _flat(Color(0.55, 0.57, 0.60), 0.35, 0.7)
	# ground + perimeter (concrete walls, metal cap)
	_box(Vector3(0, -0.5, 0), Vector3(64, 1, 54), concrete)
	for wl in [[Vector3(0, 2.5, -27), Vector3(64, 5, 0.6)], [Vector3(0, 2.5, 27), Vector3(64, 5, 0.6)], [Vector3(-32, 2.5, 0), Vector3(0.6, 5, 54)], [Vector3(32, 2.5, 0), Vector3(0.6, 5, 54)]]:
		_box(wl[0], wl[1], mconc)
		_box(wl[0] + Vector3(0, 2.55, 0), wl[1] * Vector3(1, 0, 1) + Vector3(0.1, 0.12, 0.1), steel)
	for p in [Vector3(-30, 0, 24), Vector3(30, 0, 24), Vector3(-30, 0, -10), Vector3(30, 0, -10)]: _flood(p, 0.0 if p.z > 0 else 180.0)
	# ---------------- shooting range: asphalt lanes, concrete dividers, overhead baffles, dirt berm
	_box(Vector3(0, 0.01, -13), Vector3(30, 0.02, 26), asphalt)
	for lane in 6:
		var x := -12.5 + lane * 5.0
		if lane > 0: _box(Vector3(x - 2.5, 0.6, -5), Vector3(0.25, 1.2, 8), concrete)
		_box(Vector3(x, 0.55, -0.4), Vector3(4.6, 1.1, 0.8), ply)                       # shooting bench
		_box(Vector3(x, 1.12, -0.4), Vector3(4.6, 0.04, 0.8), dark)
		_text(str(lane + 1), Vector3(x, 1.6, -0.05), 80, Color(1, 0.85, 0.3))
		for dz in [10, 20, 30]: _text("%dm" % dz, Vector3(x, 0.03, -dz), 54, Color(1, 1, 1, 0.8), true, 0, false)
	for bz in [-6, -12, -18]:                                                          # baffles
		_box(Vector3(0, 3.4, bz), Vector3(30, 0.9, 0.35), _flat(Color(0.36, 0.27, 0.19), 0.9))
		for bx in [-15.2, 15.2]: _box(Vector3(bx, 1.7, bz), Vector3(0.3, 3.4, 0.3), steel)
	var berm := _box(Vector3(0, 1.6, -25.0), Vector3(30, 3.2, 3.0), dirt)              # earth backstop
	berm.rotation_degrees.x = -18
	for i in 6:
		var x := -12.5 + i * 5.0
		var d: float = [10.0, 20.0, 30.0, 20.0, 30.0, 10.0][i]
		_target(Vector3(x, 0, -d))
	for i in 5:                                                                      # steel plates on posts
		var x := -10.0 + i * 5.0
		_box(Vector3(x, 0.6, -22.5), Vector3(0.06, 1.2, 0.06), steel)
		var pl := _cyl(Vector3(x, 1.35, -22.5), 0.22 + (i % 2) * 0.08, 0.03, _flat(Color(0.82, 0.80, 0.74), 0.5, 0.4))
		pl.rotation_degrees.x = 90
	_box(Vector3(0, 2.2, -15), Vector3(30, 0.06, 0.06), steel)                       # moving target rail
	_target(Vector3(3, 0.45, -15)); _box(Vector3(3, 2.0, -15), Vector3(0.1, 0.4, 0.1), steel)
	_text("사격장", Vector3(0, 4.3, -5.8), 90, Color(1, 0.85, 0.4))
	# ---------------- armory: long wooden shelf against the wall, guns in one row
	_box(Vector3(0, 2.5, 26.2), Vector3(24, 5, 1.0), trim)
	_box(Vector3(0, 0.5, 25.2), Vector3(22, 1.0, 1.2), _tex("crate", Color(0.75, 0.62, 0.48), 0.5))   # cabinet
	_box(Vector3(0, 1.02, 25.2), Vector3(22.2, 0.06, 1.3), _flat(Color(0.62, 0.48, 0.32), 0.6))      # shelf top
	_box(Vector3(0, 0.03, 23.2), Vector3(22, 0.04, 2.6), yellow)                    # standing zone line
	_box(Vector3(0, 0.035, 23.2), Vector3(21.6, 0.045, 2.2), concrete)
	_text("무기 보관대", Vector3(0, 2.6, 25.6), 80, Color(0.95, 0.95, 0.9), false, 180)
	var guns := ["m4", "ak", "mp5", "shotgun", "sniper", "rpk", "pistol", "revolver", "knife"]
	var names := ["M4", "AK", "MP5", "산탄총", "저격총", "RPK", "권총", "리볼버", "대검"]
	for i in guns.size():
		var x := -9.6 + i * 2.4
		var g: Node3D = (load("res://assets/guns/%s.glb" % guns[i]) as PackedScene).instantiate(); w.add_child(g)
		g.position = Vector3(x, 1.12, 25.1); g.rotation_degrees = Vector3(90, 0, 0)   # lying flat on its side
		var ab := AABB(); var first := true
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			var bx: AABB = (mi as MeshInstance3D).get_aabb(); ab = bx if first else ab.merge(bx); first = false
		var want_len: float = 1.45 if guns[i] in ["sniper", "rpk"] else (0.55 if guns[i] in ["pistol", "revolver", "knife"] else 1.15)
		g.scale = Vector3.ONE * want_len / maxf(maxf(ab.size.x, ab.size.z), 0.01)
		_box(Vector3(x, 1.065, 25.1), Vector3(2.0, 0.03, 0.9), _flat(Color(0.70, 0.71, 0.72), 1.0))   # foam pad
		var plate := _box(Vector3(x, 0.8, 24.58), Vector3(1.4, 0.3, 0.04), _flat(Color(0.12, 0.13, 0.14)))
		_text(names[i], Vector3(x, 0.8, 24.55), 40, Color(1, 0.9, 0.6), false, 180, false)
	for k in 3: _box(Vector3(13.5 + k * 1.1, 1.0, 25.6), Vector3(1.0, 2.0, 0.6), _flat(Color(0.26, 0.36, 0.30), 0.5, 0.3))   # lockers
	# ---------------- dummy area: rubber mat, sandbag horseshoe, dummies with damage numbers
	_box(Vector3(0, 0.02, 6), Vector3(18, 0.04, 9), _flat(Color(0.16, 0.17, 0.18), 1.0))
	_sandbags(Vector3(-8.6, 0, 1.4), 28)
	var looks := ["정지", "좌우 이동", "앉음"]
	for i in 3:
		var s := Soldier.new(); w.add_child(s); s.setup(Color(0.55, 0.58, 0.62), Color(0.25, 0.27, 0.30))
		s.set_weapon("m4"); s.position = Vector3(-6 + i * 6, 0, 3.2); s.rotation_degrees.y = 180
		if i == 2: s.set_crouch(true)
		_text(looks[i], Vector3(-6 + i * 6, 3.25, 3.2), 44)
		_box(Vector3(-6 + i * 6, 2.95, 3.2), Vector3(1.2, 0.1, 0.02), dark)
		var f: float = [0.65, 1.0, 0.38][i]
		_box(Vector3(-6 + i * 6 - 0.6 * (1.0 - f), 2.95, 3.22), Vector3(1.2 * f, 0.1, 0.02), _flat(Color(0.9, 0.25, 0.2)))
		var dmg: Array = [["-34", "-34"], ["-28"], ["-87", "-34"]][i]
		for k in dmg.size():
			_text(dmg[k], Vector3(-5.4 + i * 6 + k * 0.35, 2.3 + k * 0.4, 3.3), 52, Color(1.0, 0.85, 0.2) if dmg[k] == "-87" else Color(1, 1, 1))
	# ---------------- kill house: plywood walls with door gaps
	for r in [[Vector3(-23, 1.4, -14), Vector3(14, 2.8, 0.15)], [Vector3(-26.5, 1.4, 2), Vector3(7, 2.8, 0.15)], [Vector3(-18.2, 1.4, 2), Vector3(3.6, 2.8, 0.15)],
			[Vector3(-16.1, 1.4, -11), Vector3(0.15, 2.8, 6)], [Vector3(-16.1, 1.4, -1.5), Vector3(0.15, 2.8, 7)], [Vector3(-23, 1.4, -8.5), Vector3(0.15, 2.8, 5)],
			[Vector3(-23, 1.4, 0), Vector3(0.15, 2.8, 4)], [Vector3(-27.5, 1.4, -6), Vector3(9, 2.8, 0.15)]]:
		_box(r[0], r[1], ply)
		_box(r[0] + Vector3(0, 1.42, 0), r[1] * Vector3(1, 0, 1) + Vector3(0.06, 0.06, 0.06), _flat(Color(0.35, 0.27, 0.2)))
	_target(Vector3(-20, 0, -10), 30); _target(Vector3(-26, 0, -3), -20); _target(Vector3(-29, 0, -11), 10)
	_box(Vector3(-24.5, 1.2, -11), Vector3(0.6, 0.9, 0.03), _flat(Color(0.25, 0.55, 0.95)))
	_text("민간인", Vector3(-24.5, 1.8, -10.95), 30, Color(0.8, 0.9, 1.0))
	_box(Vector3(-20.2, 0.03, 4.0), Vector3(2.2, 0.04, 1.2), _flat(Color(0.2, 0.75, 0.35)))
	_text("START", Vector3(-20.2, 0.07, 4.0), 60, Color(1, 1, 1), true, 180, false)
	# ---------------- movement course: wooden boxes, tyres, high beam
	for st in [[Vector3(18, 0, 6), 1.1], [Vector3(20.2, 0, 6), 2.2], [Vector3(22.4, 0, 6), 3.3], [Vector3(24.6, 0, 3.6), 3.3], [Vector3(24.6, 0, 1.2), 4.4]]:
		_box(Vector3(st[0].x, st[1] * 0.5, st[0].z), Vector3(2.0, st[1], 2.0), ply)
	_box(Vector3(24.6, 4.3, -3.0), Vector3(0.9, 0.2, 6.5), _tex("crate", Color(0.8, 0.7, 0.55), 0.5))
	for p in [Vector3(16, 0, 1), Vector3(17, 0, -1.5), Vector3(19.2, 0, 0.5)]: _tyres(p, 3)
	# ---------------- grenade pit: dirt + sandbag rim
	_box(Vector3(22, 0.02, -18), Vector3(13, 0.04, 11), dirt)
	_sandbags(Vector3(15.6, 0, -12.6), 21)
	# ---------------- cameras
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 55
	var shots := [[Vector3(0, 36, 30), Vector3(0, 0, -1), "over"], [Vector3(-2.5, 1.85, 2.2), Vector3(-1, 1.0, -22), "range"],
		[Vector3(2.5, 2.2, 6), Vector3(0, 1.6, 2.5), "dummies"], [Vector3(10.5, 3.0, 13), Vector3(22, 1.6, 1), "course"],
		[Vector3(-13.5, 2.0, 8), Vector3(-23, 1.3, -6), "killhouse"]]
	for i in 30: await process_frame
	for sh in shots:
		cam.position = sh[0]; cam.look_at(sh[1], Vector3.UP)
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/t2_%s.png" % sh[2])
	# armory with the player and the centre prompt (third person)
	var me := Soldier.new(); w.add_child(me); me.setup(Color(0.95, 0.62, 0.24)); me.set_weapon("m4")
	me.position = Vector3(-5.6, 0, 23.1); me.rotation_degrees.y = 200
	cam.position = Vector3(-4.0, 3.4, 19.4); cam.look_at(Vector3(-5.2, 1.0, 25), Vector3.UP); cam.fov = 62
	var ui := CanvasLayer.new(); w.add_child(ui)
	var vp := root.get_viewport().get_visible_rect().size
	var btn := Panel.new(); var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.06, 0.08, 0.10, 0.82); sb.set_corner_radius_all(18)
	sb.border_color = Color(1.0, 0.55, 0.15); sb.set_border_width_all(3); btn.add_theme_stylebox_override("panel", sb)
	btn.size = Vector2(300, 96); btn.position = Vector2(vp.x * 0.5 - 150, vp.y * 0.58); ui.add_child(btn)
	var l1 := Label.new(); l1.text = "AK로 교체"; l1.add_theme_font_size_override("font_size", 34); l1.position = Vector2(0, 10); l1.size = Vector2(300, 44)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; btn.add_child(l1)
	var l2 := Label.new(); l2.text = "주무기 · 탄창 30발"; l2.add_theme_font_size_override("font_size", 18); l2.position = Vector2(0, 56); l2.size = Vector2(300, 28)
	l2.add_theme_color_override("font_color", Color(0.75, 0.78, 0.82)); l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; btn.add_child(l2)
	# highlight the gun in reach
	var glow := _box(Vector3(-2.4 - 4.8, 1.06, 25.1), Vector3(2.1, 0.015, 1.0), _flat(Color(1.0, 0.55, 0.15)))
	(glow.material_override as StandardMaterial3D).emission_enabled = true
	(glow.material_override as StandardMaterial3D).emission = Color(1.0, 0.5, 0.1)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/t2_armory.png")
	quit()
