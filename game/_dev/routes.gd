extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	for mp in ["downtown", "bazaar", "cell", "harbor", "quarter", "dockside", "facility", "range"]:
		C.sel_map = mp; C.reset()
		var sc_path := "res://BombMode.tscn" if mp in ["quarter", "dockside", "facility"] else ("res://Training.tscn" if mp == "range" else "res://TeamDeathmatch.tscn")
		change_scene_to_file(sc_path)
		for i in 40: await process_frame
	quit()
