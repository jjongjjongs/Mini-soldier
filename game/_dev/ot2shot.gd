extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	root.get_node("Controls").sel_map = "oldtown2"
	change_scene_to_file("res://BombMode.tscn")
	for i in 60: await process_frame
	var sc = current_scene
	root.get_viewport().get_texture().get_image().save_png("/tmp/ot2_hud.png")
	for c in sc.get_children():
		if c is CanvasLayer: c.visible = false
	var cam = Camera3D.new(); sc.add_child(cam); cam.current = true; cam.fov = 70
	var M = func(x, y, h): return Vector3(x - 100, h, y - 75)
	var views = [[M.call(100, 143, 1.7), M.call(98, 110, 1.6)], [M.call(40, 124, 1.7), M.call(28, 92, 3.5)],
		[M.call(66, 114, 1.8), M.call(57, 84, 5.5)], [M.call(68, 66, 6.0), M.call(46, 50, 4.5)],
		[M.call(104, 100, 1.7), M.call(100, 74, 1.6)], [M.call(134, 136, 1.7), M.call(166, 112, 1.6)],
		[M.call(150, 92, 1.7), M.call(165, 62, 1.6)], [M.call(100, 10, 1.7), M.call(100, 40, 1.6)]]
	var k := 0
	for v in views:
		cam.position = v[0]; cam.look_at(v[1])
		for i in 5: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/ot2_%d.png" % k); k += 1
	print("draw calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
