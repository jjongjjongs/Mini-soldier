extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.view_fp = true
	for s in ["res://Main.tscn", "res://BombMode.tscn", "res://Training.tscn", "res://Deathmatch.tscn"]:
		C.sel_map = "quarter" if s.contains("Bomb") else ("range" if s.contains("Training") else "bazaar")
		C.reset(); paused = false
		change_scene_to_file(s)
		for i in 300: await physics_frame
		print(s, " ok vm=", get_nodes_in_group("x").size())
	C.view_fp = false
	C.save_settings()
	quit()
