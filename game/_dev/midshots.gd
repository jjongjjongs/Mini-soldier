extends SceneTree
# one wider view per map from its middle (no HUD-relevant checks), for quality review
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var spots := {"downtown": [Vector3(-6, 1, 0), Vector3(10, 1, 0)], "bazaar": [Vector3(0, 1, -16), Vector3(0, 1, 0)],
		"cell": [Vector3(-12, 1, 0), Vector3(12, 1, -4)], "harbor": [Vector3(-20, 1, 14), Vector3(10, 1, 8)]}
	for m in spots:
		root.get_node("Controls").sel_map = m
		paused = false
		change_scene_to_file("res://TeamDeathmatch.tscn")
		for i in 60: await process_frame
		var sc = current_scene
		for b in sc._bots: b.global_position = Vector3(0, -40, 0); b.set_physics_process(false)
		sc.player.invuln_t = 9999.0
		var a: Vector3 = spots[m][0]; var b2: Vector3 = spots[m][1]
		sc.player.global_position = a; sc.player.face(b2)
		for i in 40: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/mid_%s.png" % m)
	quit()
