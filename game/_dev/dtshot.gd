extends SceneTree
# downtown review: cut-away top view + player-height views from key spots
func _initialize() -> void:
	_run()
func _run() -> void:
	var C = root.get_node("Controls")
	await process_frame; await process_frame
	C.sel_map = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "downtown"; C.reset()
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 30: await process_frame
	var sc = current_scene
	for c in sc.get_children():
		if c is CanvasLayer: c.visible = false
	var cam = Camera3D.new(); sc.add_child(cam); cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = 62.0 if C.sel_map != "oldtown" else 104.0; cam.near = 0.1; cam.far = 9.0 if C.sel_map != "oldtown" else 60.0
	cam.position = Vector3(0, 8.5 if C.sel_map != "oldtown" else 40.0, 0)
	if C.sel_map == "oldtown": cam.keep_aspect = Camera3D.KEEP_HEIGHT; cam.size = 84.0; cam.rotation_degrees = Vector3(-90, 0, 0)
	for i in 5: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/dt_top.png")
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 65; cam.far = 300; cam.near = 0.05
	# [pos, look] at eye height
	var views = [] if C.sel_map != "oldtown" else [[Vector3(0, 1.7, 33), Vector3(0, 1.4, 0)], [Vector3(-21, 1.7, 26), Vector3(-21, 1.4, -2)],
		[Vector3(-34, 1.7, 0), Vector3(-32, 1.4, -14)], [Vector3(-8, 1.7, -8), Vector3(-40, 1.4, -10)], [Vector3(17, 1.7, 28), Vector3(17.5, 1.4, -2)],
		[Vector3(16, 1.7, -12), Vector3(36, 1.4, -15)], [Vector3(0, 1.7, -26), Vector3(0, 1.4, 0)], [Vector3(-10, 1.7, 18), Vector3(-24, 1.4, 18)]]
	if C.sel_map != "oldtown": views = [[Vector3(-25, 1.7, 0.5), Vector3(0, 1.4, 0)], [Vector3(25, 1.7, -0.5), Vector3(0, 1.4, 0)],
		[Vector3(-7, 2.8, 9), Vector3(6, 1.0, -2)], [Vector3(10, 4.9, 8), Vector3(-6, 1.0, -2)],
		[Vector3(-14, 1.7, 3), Vector3(-14, 1.4, 18)], [Vector3(0, 1.7, 18.3), Vector3(20, 1.4, 18.3)],
		[Vector3(8, 1.7, 12), Vector3(3, 1.4, 8)], [Vector3(21, 1.7, 10), Vector3(15, 2.5, 14)]]
	var k := 0
	for v in views:
		cam.position = v[0]; cam.look_at(v[1])
		for i in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/dt_v%d.png" % k); k += 1
	quit()
