extends SceneTree
func _initialize() -> void:
	_run()
func _tap(p: Vector2) -> void:
	var e := InputEventScreenTouch.new(); e.index = 0; e.position = p; e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	var u := InputEventScreenTouch.new(); u.index = 0; u.position = p; u.pressed = false
	Input.parse_input_event(u)
	await process_frame
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "quarter"
	change_scene_to_file("res://BombMode.tscn")
	for i in 120: await process_frame
	var sc = current_scene
	sc.player.invuln_t = 9999.0
	while sc.state != "live": await process_frame
	for i in 300: await process_frame
	print("radar_rect=", C.radar_rect)
	await _tap(C.radar_rect.get_center())
	print("after tap open=", C.map_open)
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/bigmap.png")
	await _tap(Vector2(900, 400))
	print("after 2nd tap open=", C.map_open)
	quit()
