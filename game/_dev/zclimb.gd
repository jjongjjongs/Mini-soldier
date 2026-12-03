extends SceneTree
func _initialize() -> void:
	_run()
func _shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/zc_%s.png" % n)
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.reset(); C.view_fp = false
	change_scene_to_file("res://Main.tscn")
	for i in 40: await process_frame
	var sc = current_scene; var pl = sc.player; pl.invuln_t = 99999
	for l in sc.find_children("*", "CanvasLayer", true, false):
		if l.get_parent() == sc: l.visible = false
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 55; cam.current = true
	sc.set_process(false)
	# the route seen from the forecourt
	cam.position = Vector3(-13, 2.6, -11.0); cam.look_at(Vector3(-5, 2.4, -6), Vector3.UP)
	await _shot("route")
	# player on the shop roof
	pl.global_position = Vector3(-5, 4.6, -4.8)
	for i in 30: await physics_frame
	print("PLAYER on roof y ", pl.global_position.y)
	var map := root.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, Vector3(-20, 0, -20), pl.global_position, true)
	print("PATH end ", path[path.size() - 1] if path.size() else "none", " n ", path.size())
	Engine.time_scale = 1.0
	var wm: WaveManager = sc.find_children("*", "WaveManager", true, false)[0]
	while wm._state != "fighting": await process_frame
	var climbs := 0; var shot := false; var seen := {}
	for t in 1500:
		await physics_frame
		for z in get_nodes_in_group("zombie"):
			if z._climbing:
				seen[z.get_instance_id()] = true
				if not shot and (z as Node3D).global_position.x > -10:
					shot = true
					cam.position = Vector3(-11.5, 2.4, -11.5); cam.look_at(Vector3(-6.5, 2.0, -6.5), Vector3.UP)
					for k in 3:
						root.get_viewport().get_texture().get_image().save_png("/tmp/zc_climb%d.png" % k)
						for f in 30: await physics_frame
		if t % 300 == 299:
			var up := 0; var tot := 0
			for z in get_nodes_in_group("zombie"):
				tot += 1
				if (z as Node3D).global_position.y > 3.5: up += 1
			print("T ", t, " climbed ", seen.size(), " on roof ", up, "/", tot, " player y ", pl.global_position.y)
	cam.position = Vector3(-1, 7.5, 1); cam.look_at(Vector3(-5, 4, -5), Vector3.UP)
	await _shot("roof")
	quit()
