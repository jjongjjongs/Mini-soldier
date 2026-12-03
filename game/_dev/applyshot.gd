extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "downtown"; C.reset(); C.view_fp = false
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player; pl.invuln_t = 999
	var k := 0
	for b in sc._bots:
		b.set_physics_process(false)
		b.global_position = Vector3(1 + k * 2.2, 0.1, -1.5 + (k % 2) * 2.5) if k < 4 else Vector3(0, -40, 0)
		b.look_at(Vector3(-8, 0.1, -0.5), Vector3.UP); k += 1
	pl.global_position = Vector3(-8, 1, -0.5); pl.face(Vector3(10, 1.2, 0))
	for i in 40: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/apply_tdm.png")
	C.reset(); C.view_fp = false
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	sc = current_scene
	var p2 = sc.get("player"); if p2: p2.invuln_t = 999
	for i in 900:
		await process_frame
		if get_nodes_in_group("zombie").size() >= 5: break
	for i in 150: await process_frame
	var zs := get_nodes_in_group("zombie")
	print("zombies ", zs.size(), " fps ", Engine.get_frames_per_second())
	if p2 and zs.size() > 0: p2.face((zs[0] as Node3D).global_position + Vector3(0, 1, 0))
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/apply_surv.png")
	quit()
