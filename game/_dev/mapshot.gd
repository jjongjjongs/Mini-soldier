extends SceneTree
# overview + ground shots of each map, spawn sanity (no overlap with geometry)
func _initialize() -> void:
	_run()
func _run() -> void:
	var C = root.get_node("Controls")
	await process_frame
	await process_frame
	var ids = OS.get_cmdline_user_args() if OS.get_cmdline_user_args().size() > 0 else ["bazaar", "cell", "harbor"]
	for id in ids:
		C.sel_map = id; C.reset()
		change_scene_to_file("res://TeamDeathmatch.tscn")
		for i in 30: await process_frame
		var sc = current_scene
		# spawn overlap check
		var space = sc.get_world_3d().direct_space_state
		var bad := []
		var info_pts = sc._red_spawns + sc._blue_spawns
		for p in info_pts:
			var q := PhysicsShapeQueryParameters3D.new()
			var cs := CapsuleShape3D.new(); cs.radius = 0.4; cs.height = 1.6
			q.shape = cs; q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, 1.0, p.z))
			var hits = space.intersect_shape(q, 4)
			for h in hits:
				if not (h["collider"] is CharacterBody3D): bad.append(p)
		print(id, " spawn overlaps: ", bad)
		# nav check: path from red[0] to blue[0]
		var nmap = sc.get_world_3d().navigation_map
		var path = NavigationServer3D.map_get_path(nmap, sc._red_spawns[0], sc._blue_spawns[0], true)
		print(id, " nav path points: ", path.size(), " end=", path[path.size()-1] if path.size() > 0 else "none")
		var cam = Camera3D.new(); sc.add_child(cam); cam.current = true; cam.fov = 55
		var shots = [[Vector3(0, 48, 30), Vector3(0, 0, 2)], [Vector3(-26, 30, 26), Vector3(0, 0, 0)]]
		var k := 0
		for s in shots:
			cam.position = s[0]; cam.look_at(s[1])
			for i in 5: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/map_%s_%d.png" % [id, k]); k += 1
		# ground view from the player
		cam.current = false
		for i in 40: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/map_%s_%d.png" % [id, k])
	quit()
