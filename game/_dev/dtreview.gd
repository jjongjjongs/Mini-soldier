extends SceneTree
# downtown review: many eye-level views around the whole map (both halves)
func _initialize() -> void:
	_run()
func _run() -> void:
	var C = root.get_node("Controls")
	await process_frame; await process_frame
	C.sel_map = "downtown"; C.reset()
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 30: await process_frame
	var sc = current_scene
	for c in sc.get_children():
		if c is CanvasLayer: c.visible = false
		if c is BotPlayer: c.queue_free()
	sc.player.visible = false
	var cam = Camera3D.new(); sc.add_child(cam); cam.current = true; cam.fov = 70
	var views = [
		[Vector3(-22, 1.7, 4.5), Vector3(-10, 1.2, 10)], [Vector3(-14, 1.7, 3.5), Vector3(-7, 1.2, 9)],
		[Vector3(-7, 1.7, 2.5), Vector3(-7, 1.5, 9)], [Vector3(-9, 2.7, 13), Vector3(-2, 1.5, 5)],
		[Vector3(-4, 1.7, 21), Vector3(-4, 1.5, 15)], [Vector3(-14, 1.7, 18), Vector3(4, 1.5, 18.5)],
		[Vector3(0.5, 1.7, 9), Vector3(0.5, 1.5, 19)], [Vector3(8, 1.7, 4.5), Vector3(8, 1.6, 12)],
		[Vector3(5, 1.7, 9), Vector3(12, 1.4, 15)], [Vector3(15, 1.7, 6), Vector3(15, 2.5, 16)],
		[Vector3(18, 1.7, 5), Vector3(24, 1.2, 15)], [Vector3(26, 1.7, 18.5), Vector3(14, 1.2, 10)],
		[Vector3(12, 5.0, 9), Vector3(0, 1.5, -5)], [Vector3(-2, 1.7, 1.5), Vector3(-20, 1.2, -2)],
		[Vector3(2, 1.7, -1.5), Vector3(22, 1.2, 2)], [Vector3(14, 1.7, -4), Vector3(4, 1.5, -12)]]
	var k := 0
	for v in views:
		cam.position = v[0]; cam.look_at(v[1])
		for i in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/rv_%02d.png" % k); k += 1
	quit()
