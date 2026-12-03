extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	var C = root.get_node("Controls")
	# 1) loadout screen
	change_scene_to_file("res://Menu.tscn")
	for i in 20: await process_frame
	var lo = load("res://loadout.gd").new()
	current_scene.add_child(lo)
	for i in 30: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ws_loadout.png")
	lo._tab = 0; lo._pick = "sniper"; lo._refresh()
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ws_loadout2.png")
	lo.queue_free()
	# 2) TDM with the sniper equipped
	C.loadout = ["sniper", "revolver", "knife"]
	C.reset()
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 150: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ws_tdm.png")
	C.request_scope()
	for i in 30: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ws_scope.png")
	C.request_scope()
	C.request_swap(2)
	for i in 60: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ws_knife.png")
	for i in 600: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ws_later.png")
	quit()
