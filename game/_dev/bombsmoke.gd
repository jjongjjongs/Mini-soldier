extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "quarter"; C.reset()
	change_scene_to_file("res://BombMode.tscn")
	for i in 30: await process_frame
	var sc = current_scene
	sc.player.invuln_t = 9999
	Engine.time_scale = 3.0
	for i in 2400: await physics_frame
	print("BOMB state ", sc.state, " score ", sc.score, " intel ", MapIntel.counts())
	quit()
