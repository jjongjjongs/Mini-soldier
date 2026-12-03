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
	while sc.state != "live": await process_frame
	sc.player.hit(999, false, null)
	for i in 10: await process_frame
	var seen := []
	for k in 4:
		C.fire_held = true
		for i in 3: await process_frame
		C.fire_held = false
		for i in 3: await process_frame
		seen.append(sc._spec.bot_name if sc._spec else "none")
	print("SPEC ", seen, " label ", sc._carry_lbl.text)
	Engine.time_scale = 3.0
	for i in 1800: await physics_frame
	print("BOMB ", sc.state, " ", sc.bomb_state, " score ", sc.score)
	quit()
