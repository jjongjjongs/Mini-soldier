extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "downtown"; C.reset(); C.view_fp = false
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 60: await process_frame
	current_scene._end_match(0)
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/endshot.png")
	quit()
