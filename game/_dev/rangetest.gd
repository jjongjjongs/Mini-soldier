extends SceneTree
func _initialize() -> void:
	_run()
func _shot(name: String) -> void:
	for i in 30: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/rg_%s.png" % name)
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "range"
	for scene in ["res://TeamDeathmatch.tscn", "res://Deathmatch.tscn", "res://Main.tscn"]:
		paused = false
		change_scene_to_file(scene)
		for i in 60: await process_frame
		var sc = current_scene
		sc.player.invuln_t = 9999.0
		if scene.contains("Team"):
			await _shot("spawn")
			var bots = sc._bots
			for b in bots: b.set_physics_process(false); b.global_position = Vector3(0, -40, 0)
			for v in [[Vector3(-3, 1, 4), Vector3(8, 1, -6), "yard"], [Vector3(-26, 4.2, 9), Vector3(0, 1, 0), "tower"], [Vector3(14, 1, -2), Vector3(28, 1, -2), "range"], [Vector3(-10, 1, -17), Vector3(10, 1, -17), "killhouse"]]:
				sc.player.global_position = v[0]; sc.player.face(v[1])
				await _shot(v[2])
			C.map_open = true
			await _shot("map")
			C.map_open = false
			for b in bots: b.set_physics_process(true)
		Engine.time_scale = 4.0
		for f in 60 * 20: await physics_frame
		Engine.time_scale = 1.0
		var info := ""
		for k in ["_score", "kills", "_kills", "wave", "_wave"]:
			if k in sc: info += " %s=%s" % [k, str(sc.get(k))]
		print(scene, info, " player_y=", snappedf(sc.player.global_position.y, 0.1))
	quit()
