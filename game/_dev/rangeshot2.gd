extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	root.get_node("Controls").sel_map = "range"
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene
	sc.player.invuln_t = 9999.0
	for b in sc._bots: b.set_physics_process(false); b.global_position = Vector3(0, -40, 0)
	for v in [[Vector3(-12, 1, -15), Vector3(10, 1, -15), "killhouse"], [Vector3(16, 1, -1), Vector3(29, 1, -1), "lanes"], [Vector3(0, 1, 17), Vector3(-15, 1, 17), "depot"]]:
		sc.player.global_position = v[0]; sc.player.velocity = Vector3.ZERO; sc.player.face(v[1])
		for i in 30: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/rg_%s.png" % v[2])
		print(v[2], " y=", snappedf(sc.player.global_position.y, 0.1))
	quit()
