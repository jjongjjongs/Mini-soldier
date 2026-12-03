extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.reset()
	change_scene_to_file("res://Main.tscn")
	for i in 30: await process_frame
	var sc = current_scene; var pl = sc.player; pl.invuln_t = 9999
	Engine.time_scale = 3.0
	var wm: WaveManager = sc.find_children("*", "WaveManager", true, false)[0]
	var z = null
	while z == null:
		await process_frame
		for q in get_nodes_in_group("zombie"):
			if q.global_position.x < 0: z = q
	var map := root.get_world_3d().navigation_map
	print("SPAWN ", z.global_position, " navclosest ", NavigationServer3D.map_get_closest_point(map, z.global_position), " player ", pl.global_position)
	for i in 40:
		for f in 3: await physics_frame
		print("Z ", z.global_position.snapped(Vector3.ONE * 0.1), " v ", z.velocity.snapped(Vector3.ONE * 0.1), " floor ", z.is_on_floor(), " next ", z._agent.get_next_path_position().snapped(Vector3.ONE*0.1), " fin ", z._agent.is_navigation_finished(), " hits ", z._stuck_hits)
	quit()
