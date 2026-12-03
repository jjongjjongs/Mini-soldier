extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "downtown"
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 60: await process_frame
	var P = root.get_node("Pause"); var S = root.get_node("Settings")
	P._open()
	for i in 5: await process_frame
	S.open()
	for i in 5: await process_frame
	S._open_hud_editor()
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ph_editor.png")
	var ed = get_nodes_in_group("hud_editor")[0]
	print("overlay=", ed.overlay, " paused=", paused, " scene=", current_scene.scene_file_path)
	ed._layout["fire"]["x"] = 0.6
	ed._on_done()
	for i in 10: await process_frame
	print("after done: settings_open=", S.is_open(), " paused=", paused, " editors=", get_nodes_in_group("hud_editor").size(), " fire_x=", C.hud_layout["fire"]["x"])
	root.get_viewport().get_texture().get_image().save_png("/tmp/ph_back.png")
	quit()
