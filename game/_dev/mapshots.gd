extends SceneTree
# loads every plan map in team deathmatch: 1 screenshot from the player's spawn,
# then 60 s (x4 speed) of bots fighting -> kills tell whether they find each other
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	for m in ["downtown", "bazaar", "cell", "harbor", "dockside", "facility", "quarter"]:
		root.get_node("Controls").sel_map = m
		paused = false
		change_scene_to_file("res://TeamDeathmatch.tscn")
		for i in 60: await process_frame
		var sc = current_scene
		sc.player.invuln_t = 9999.0
		root.get_viewport().get_texture().get_image().save_png("/tmp/ms_%s.png" % m)
		Engine.time_scale = 4.0
		for f in 60 * 30: await physics_frame
		Engine.time_scale = 1.0
		print(m, " score=", sc._score, " player_y=", snappedf(sc.player.global_position.y, 0.1))
	quit()
