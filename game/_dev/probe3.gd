extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	root.get_node("Controls").sel_map = "quarter"
	change_scene_to_file("res://BombMode.tscn")
	for f in 40:
		await physics_frame
		var sc = current_scene
		if sc and "bots" in sc and sc.bots.size() > 0:
			var b = sc.bots[0]
			print(f, " ", sc.state, " y=", snappedf(b.global_position.y, 0.01), " vy=", snappedf(b.velocity.y, 0.01), " floor=", b.is_on_floor(), " pos=", b.global_position)
	quit()
