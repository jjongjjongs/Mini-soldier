extends SceneTree
func _initialize() -> void:
	_run()
func _shot(n: String) -> void:
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/zm_%s.png" % n)
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.reset(); C.view_fp = false
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player; pl.invuln_t = 999
	# free overview camera
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 55
	cam.position = Vector3(0, 46, 34); cam.look_at(Vector3(0, 0, 2), Vector3.UP); cam.current = true
	sc.set_process(false)
	for l in sc.find_children("*", "CanvasLayer", true, false): l.visible = false
	await _shot("over")
	cam.position = Vector3(-26, 14, -30); cam.look_at(Vector3(0, 2, -10), Vector3.UP)
	await _shot("forecourt")
	cam.position = Vector3(14, 3.5, 21); cam.look_at(Vector3(-6, 1.2, 8), Vector3.UP)
	await _shot("parking")
	cam.position = Vector3(-8, 1.7, 4.5); cam.look_at(Vector3(4, 1.0, -2), Vector3.UP)
	await _shot("shop")
	cam.position = Vector3(-2, 2.0, -23.5); cam.look_at(Vector3(-8, 1.6, -14), Vector3.UP)
	await _shot("canopy")
	cam.position = Vector3(14, 1.8, -24); cam.look_at(Vector3(14, 1.5, 20), Vector3.UP)
	await _shot("motel")
	for l in sc.find_children("*", "CanvasLayer", true, false): l.visible = true
	sc.set_process(true); cam.current = false; sc.cam.current = true
	for i in 900:
		await process_frame
		if get_nodes_in_group("zombie").size() >= 5: break
	for i in 200: await process_frame
	var zs := get_nodes_in_group("zombie")
	print("zombies ", zs.size())
	if zs.size() > 0: pl.face((zs[0] as Node3D).global_position + Vector3(0, 1, 0))
	await _shot("play")
	quit()
