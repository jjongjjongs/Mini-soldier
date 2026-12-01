extends SceneTree
## 출격 준비 for 팀 데스매치 on MAP (the real screen, as the menu opens it): the 봇 학습 row with this map's record
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var C = root.get_node("Controls")
	C.sel_map = OS.get_environment("MAP"); C.bot_diff = "reg"; C.bot_learn = true
	var s = SortieScreen.new().setup("폭탄 해체", "", "res://BombMode.tscn", "bomb")
	current_scene.add_child(s)
	for i in 10: await process_frame
	print("ROW: ", s._learn_box.get_children().map(func(b): return b.text))
	root.get_viewport().get_texture().get_image().save_png("/tmp/learn_ui.png")
	C.bot_diff = "rook"; s._refresh()
	for i in 4: await process_frame
	print("ROW rookie: ", s._learn_box.get_children().filter(func(b): return not b.is_queued_for_deletion()).map(func(b): return b.text))
	quit()
