extends SceneTree
func _initialize() -> void:
	var d := Node.new(); d.name = "Driver"; d.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(d)
	_run()
func _wait(n: int) -> void:
	for i in n: await process_frame
func _run() -> void:
	change_scene_to_file("res://Menu.tscn"); await _wait(6)
	var P = root.get_node("Pause"); var S = root.get_node("Settings")
	P._on_back(); print("menu back -> quit_box:", P._quit_box.visible)
	P._quit_box.visible = false
	S.open(); P._on_back(); print("settings back -> closed:", not S.is_open())
	change_scene_to_file("res://Deathmatch.tscn"); await _wait(12)
	P._on_back(); print("match back -> paused:", paused, " overlay:", P._overlay.visible)
	P._on_back(); print("match back again -> resumed:", not paused)
	quit()
