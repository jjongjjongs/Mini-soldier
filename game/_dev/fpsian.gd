extends SceneTree
func _initialize() -> void:
	_run()
func _sb(bg: Color, bd: Color, bw: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = bd; s.set_border_width_all(bw); s.set_corner_radius_all(10)
	s.set_content_margin_all(6); return s
func _snap(n: String) -> void:
	for i in 15: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/fp_%s.png" % n)
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	# ---- A: sortie with a view toggle in the bottom bar
	change_scene_to_file("res://Menu.tscn")
	for i in 10: await process_frame
	var so := SortieScreen.new().setup("팀 데스매치", "3 vs 3 · 봇", "res://TeamDeathmatch.tscn", "team")
	current_scene.add_child(so)
	for i in 5: await process_frame
	var box := HBoxContainer.new(); box.add_theme_constant_override("separation", 8)
	box.anchor_left = 0.5; box.anchor_right = 0.5; box.anchor_top = 1.0; box.anchor_bottom = 1.0
	box.offset_left = -250; box.offset_right = 200; box.offset_top = -84; box.offset_bottom = -24
	var lab := Label.new(); lab.text = "시점"; lab.add_theme_font_size_override("font_size", 20)
	lab.add_theme_color_override("font_color", Color(0.54, 0.6, 0.66)); lab.custom_minimum_size = Vector2(56, 0)
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; box.add_child(lab)
	for t in [["1인칭", false, "총구 시점 · 몰입"], ["3인칭", true, "어깨 너머 · 시야 넓음"]]:
		var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(180, 60)
		var on: bool = t[1]
		for k in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(k, _sb(Color(0.118, 0.086, 0.051) if on else Color(0.051, 0.071, 0.086), Color(1.0, 0.48, 0.1) if on else Color(0.133, 0.165, 0.196), 2 if on else 1))
		var l1 := Label.new(); l1.text = t[0]; l1.add_theme_font_size_override("font_size", 20); l1.position = Vector2(14, 4)
		l1.add_theme_color_override("font_color", Color(0.92, 0.95, 0.97)); b.add_child(l1)
		var l2 := Label.new(); l2.text = t[2]; l2.add_theme_font_size_override("font_size", 13); l2.position = Vector2(14, 32)
		l2.add_theme_color_override("font_color", Color(0.65, 0.71, 0.75)); b.add_child(l2)
		box.add_child(b)
	so.add_child(box)
	await _snap("sortie")
	# ---- B: in game, third person then first person
	C.sel_map = "downtown"; C.reset()
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 90: await process_frame
	var sc = current_scene
	var pl = sc.player
	pl.invuln_t = 9999.0
	pl.global_position = Vector3(-17, 1, -0.5); pl.face(Vector3(12, 1.2, -0.5))
	var bots: Array = sc._bots
	var k := 0
	for b in bots:
		b.set_physics_process(false)
		b.global_position = Vector3(4 + k * 4, 0.1, -0.5 + (k % 2) * 3.5) if k < 3 else Vector3(0, -40, 0)
		b.look_at(pl.global_position, Vector3.UP)
		k += 1
	await _snap("third")
	# first person: hide own body, camera at the eyes, weapon + arms on the camera
	sc.set_process(false)
	pl._soldier.visible = false
	var cam: Camera3D = sc.cam
	var vm := Node3D.new(); cam.add_child(vm)
	var g: Node3D = (load("res://assets/guns/m4.glb") as PackedScene).instantiate()
	var holder := Node3D.new(); vm.add_child(holder)
	holder.add_child(g)
	var ab := AABB(); var first := true
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		var bx: AABB = (mi as MeshInstance3D).get_aabb()
		bx = (g.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform) * bx
		ab = bx if first else ab.merge(bx); first = false
	var scl := 0.84 / maxf(ab.size.x, 0.001)
	g.rotation.y = PI * 0.5
	g.scale = Vector3.ONE * scl
	g.position = -(Basis(Vector3.UP, PI * 0.5) * (ab.get_center() * scl))
	holder.position = Vector3(0.17, -0.19, -0.48)
	holder.rotation_degrees = Vector3(1.5, 4.0, 0)
	var sleeve := StandardMaterial3D.new(); sleeve.albedo_color = Color(0.36, 0.30, 0.20)
	var glove := StandardMaterial3D.new(); glove.albedo_color = Color(0.14, 0.13, 0.12)
	for arm in [[Vector3(0.26, -0.33, -0.18), Vector3(0.21, -0.24, -0.38)], [Vector3(-0.05, -0.36, -0.30), Vector3(0.12, -0.23, -0.62)]]:
		var a: Vector3 = arm[0]; var bb: Vector3 = arm[1]
		var mi := MeshInstance3D.new(); var cm := CapsuleMesh.new(); cm.radius = 0.055; cm.height = a.distance_to(bb) + 0.1
		mi.mesh = cm; mi.material_override = sleeve; vm.add_child(mi)
		mi.position = (a + bb) * 0.5
		mi.look_at_from_position(mi.position, bb, Vector3.UP); mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		var h := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.08, 0.07, 0.11); h.mesh = bm
		h.material_override = glove; vm.add_child(h); h.position = bb
	for i in 20:
		var bs := Basis.from_euler(Vector3(deg_to_rad(pl.aim_pitch), deg_to_rad(pl.aim_yaw), 0))
		cam.global_position = pl.global_position + Vector3(0, 1.58, 0)
		cam.global_basis = bs
		cam.fov = 72.0
		pl._soldier.visible = false
		await process_frame
	for i in 15:
		pl._soldier.visible = false
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/fp_first.png")
	quit()
