extends SceneTree
## mockup: the lanes Lanes.find() makes on MAP (team match), drawn as thick coloured routes on a top-down shot, the
## two teams' spawns, and the map-analysis spots (cover / choke / high) bots could roam to instead of spawns only.
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd"]: (load(sp) as GDScript).reload()
	var C = root.get_node("Controls")
	C.sel_map = OS.get_environment("MAP"); C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://TeamDeathmatch.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	var sc = current_scene
	for i in 60: await physics_frame
	for l in sc.find_children("*", "CanvasLayer", true, false): l.visible = false
	sc.player.visible = false
	var cen := func(arr: Array) -> Vector3:
		var s := Vector3.ZERO
		for p in arr: s += p
		return s / arr.size()
	var red: Vector3 = cen.call(sc._red_spawns); var blue: Vector3 = cen.call(sc._blue_spawns)
	var t0 := Time.get_ticks_msec()
	var lanes := Lanes.find(sc.get_world_3d().navigation_map, red, blue, MapIntel.points.map(func(q): return q["p"]))
	print("LANES %s: %d in %d ms, lengths %s" % [C.sel_map, lanes.size(), Time.get_ticks_msec() - t0, lanes.map(func(w): return roundi(Lanes._len(w)))])
	var map: RID = sc.get_world_3d().navigation_map
	var cols := [Color(0.2, 0.75, 1.0), Color(1.0, 0.85, 0.15), Color(0.85, 0.35, 1.0)]
	var seg := func(a: Vector3, b: Vector3, col: Color) -> void:
		var m := MeshInstance3D.new(); var bm := BoxMesh.new(); var L := a.distance_to(b)
		if L < 0.05: return
		bm.size = Vector3(1.1, 0.2, L); m.mesh = bm
		var mat := StandardMaterial3D.new(); mat.albedo_color = col; mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.no_depth_test = true
		m.material_override = mat; sc.add_child(m)
		m.global_position = (a + b) * 0.5 + Vector3(0, 0.4, 0); m.look_at(b + Vector3(0, 0.4, 0), Vector3.UP)
	var out := []
	for li in lanes.size():
		var wp: PackedVector3Array = lanes[li]
		var route := PackedVector3Array()
		for i in range(1, wp.size()): route.append_array(NavigationServer3D.map_get_path(map, wp[i - 1], wp[i], true, 1))
		for i in range(1, route.size()): seg.call(route[i - 1], route[i], cols[li])
		out.append(route)
	var dot := func(p: Vector3, col: Color, r: float) -> void:
		var m := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = r; s.height = r * 2; m.mesh = s
		var mat := StandardMaterial3D.new(); mat.albedo_color = col; mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.no_depth_test = true
		m.material_override = mat; sc.add_child(m); m.global_position = p + Vector3(0, 0.6, 0)
	for p in sc._red_spawns: dot.call(p, Color(0.95, 0.25, 0.2), 1.0)
	for p in sc._blue_spawns: dot.call(p, Color(0.2, 0.4, 1.0), 1.0)
	var pts := MapIntel.points.filter(func(q): return q["choke"] or q["high"] or q["peek"])
	var kept := []
	for q in pts:
		var far := true
		for k in kept: if (k as Vector3).distance_to(q["p"]) < 9.0: far = false; break
		if far: kept.append(q["p"])
	for p in kept: dot.call(p, Color(1, 1, 1), 0.55)
	print("ROAM spots from the map analysis (9 m apart): %d" % kept.size())
	var cam := Camera3D.new(); sc.add_child(cam); cam.current = true
	var b: Rect2 = sc._bounds if "_bounds" in sc else Rect2(-35, -35, 70, 70)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = maxf(b.size.x, b.size.y) * (0.6 if b.size.y > b.size.x * 1.3 else 1.05)
	cam.global_position = Vector3(b.get_center().x, 70, b.get_center().y); cam.rotation_degrees = Vector3(-90, 0, 0)
	if b.size.y > b.size.x * 1.3: cam.rotation_degrees = Vector3(-90, 90, 0)    # (long north-south map: turn it on its side)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ln_%s.png" % C.sel_map)
	quit()
