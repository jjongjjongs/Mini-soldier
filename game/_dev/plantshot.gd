extends SceneTree
## (plantshot) bomb mode: each plant zone from above (40 m across) + how much of it is walkable. -- <map> <out prefix>
func _initialize() -> void: _run()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = a[0]; C.team_size = 5
	change_scene_to_file("res://BombMode.tscn")
	for i in 200: await physics_frame
	var sc = current_scene
	for c in sc.get_children() + root.get_children():
		if c is CanvasLayer: c.visible = false
	for w in sc.find_children("*", "WorldEnvironment", true, false):
		if w.environment: w.environment.fog_enabled = false; w.environment.volumetric_fog_enabled = false
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 40.0; cam.far = 400.0; sc.add_child(cam)
	var m: RID = sc.get_world_3d().navigation_map
	for s in ["A", "B"]:
		var r: Rect2 = sc.info["site_" + s.to_lower()]
		var ctr: Vector3 = sc._site_center(s)
		var ok := 0; var n := 0
		var x := r.position.x + 0.5
		while x < r.end.x:
			var z := r.position.y + 0.5
			while z < r.end.y:
				n += 1
				var q := Vector3(x, ctr.y, z)
				var cp := NavigationServer3D.map_get_closest_point(m, q)
				if Vector2(cp.x - x, cp.z - z).length() < 0.4 and absf(cp.y - ctr.y) < 1.5: ok += 1
				z += 1.0
			x += 1.0
		print(a[0], " ", s, " centre ", ctr.snapped(Vector3.ONE * 0.1), " walkable ", ok, "/", n)
		cam.global_position = Vector3(r.get_center().x, ctr.y + 150.0, r.get_center().y); cam.rotation_degrees = Vector3(-90, 0, 0); cam.current = true
		for i in 6: await process_frame
		root.get_texture().get_image().save_png("%s_%s_%s.png" % [a[1], a[0], s])
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 70.0                 # as a player standing next to it sees it
		cam.global_position = ctr + Vector3(7.0, 1.5, 9.0); cam.look_at(ctr + Vector3(0, 0.3, 0))
		for i in 6: await process_frame
		root.get_texture().get_image().save_png("%s_%s_%s_eye.png" % [a[1], a[0], s])
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	quit()
