extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "downtown"; C.reset()
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 40: await process_frame
	var sc = current_scene
	for c in sc.get_children():
		if c is BotPlayer: c.queue_free()
	var p = sc.player
	var k := 0
	for setup in [[Vector3(0, 0.2, 0), 0.0], [Vector3(0, 0.2, 0), -90.0], [Vector3(-20, 0.2, 0), -90.0], [Vector3(10, 0.2, 10), 180.0]]:
		p.global_position = setup[0]; p.aim_yaw = setup[1]; p.rotation.y = deg_to_rad(setup[1])
		for i in 6: await process_frame
		var img = root.get_viewport().get_texture().get_image()
		img.get_region(Rect2i(0, 0, 260, 260)).save_png("/tmp/rt_%d.png" % k); k += 1
	quit()
