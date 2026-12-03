extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.reset()
	change_scene_to_file("res://Main.tscn")
	for i in 30: await process_frame
	var sc = current_scene; var pl = sc.player
	Engine.time_scale = 2.0
	var wm: WaveManager = sc.find_children("*", "WaveManager", true, false)[0]
	var sp := root.get_world_3d().direct_space_state
	for c in [Vector3(-29, 6, -25), Vector3(29, 6, -23), Vector3(29, 6, -1), Vector3(-29, 6, 25), Vector3(1, 6, 25), Vector3(-29, 6, 9), Vector3(-25, 6, 21), Vector3(15, 6, 21)]:
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + Vector3(0, -20, 0)))
		print("FLOOR ", c, " -> ", h.get("position", "NONE"), " ", h.get("collider", null))
	for wave in 4:
		pl.invuln_t = 9999; C.hp = C.hp_max
		# wait for the wave to finish spawning
		var t := 0
		while wm._state != "fighting" and t < 4000:
			await process_frame; t += 1
		# wait until all alive zombies are close to the player (or time out)
		var t2 := 0; var far := 0
		while t2 < 2400:
			await process_frame; t2 += 1
			far = 0
			for z in get_nodes_in_group("zombie"):
				if not z._dead and (z as Node3D).global_position.distance_to(pl.global_position) > 3.5: far += 1
			if far == 0: break
		var stuck_info := []
		for z in get_nodes_in_group("zombie"):
			if not z._dead and (z as Node3D).global_position.distance_to(pl.global_position) > 3.5: stuck_info.append((z as Node3D).global_position.snapped(Vector3.ONE))
		print("WAVE ", wave + 1, " zones_open ", wm.zones.opened, " spawns ", wm.spawn_points.size(), " alive ", get_nodes_in_group("zombie").size(), " far ", far, " frames ", t2, " ", stuck_info)
		for z in get_nodes_in_group("zombie"): z.hit(99999)
		while wm._state != "prep": await process_frame
	quit()
