extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	root.get_node("Controls").sel_map = "facility"
	change_scene_to_file("res://BombMode.tscn")
	for i in 30: await process_frame
	var sc = current_scene
	for f in 60 * 30:
		await physics_frame
		if f % 30 == 0:
			var ln := "%d %s" % [f, sc.state]
			for b in sc.bots:
				if b.global_position.y > 2.5: ln += " HIGH %s (%.1f,%.1f,%.1f)" % [b.bot_name, b.global_position.x, b.global_position.y, b.global_position.z]
			if ln.contains("HIGH"): print(ln)
	quit()
