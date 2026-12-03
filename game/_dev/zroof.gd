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
	pl.global_position = Vector3(-10, 3.6, -15)
	Engine.time_scale = 2.0
	var wm: WaveManager = sc.find_children("*", "WaveManager", true, false)[0]
	while wm._state != "fighting": await process_frame
	for t in 1800:
		await process_frame
		if t % 300 == 299:
			var up := 0; var tot := 0; var ps := []
			for z in get_nodes_in_group("zombie"):
				tot += 1
				if z.global_position.y > 2.5: up += 1
				else: ps.append(Vector3(z.global_position).snapped(Vector3.ONE))
			print("T ", t, " on roof ", up, "/", tot, " player ", pl.global_position.snapped(Vector3.ONE * 0.1), " others ", ps)
	quit()
