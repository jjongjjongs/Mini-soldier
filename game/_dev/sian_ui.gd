extends SceneTree
func _initialize() -> void:
	_run()
func _snap(n: String) -> void:
	for i in 20: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/sian_%s.png" % n)
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	# 1) survival shop during prep
	C.sel_map = "downtown"; C.reset()
	change_scene_to_file("res://Main.tscn")
	for i in 90: await process_frame
	C.points = 140
	while C.prep_left < 0.0: await process_frame
	await _snap("shop")
	# 2) menu
	change_scene_to_file("res://Menu.tscn")
	await _snap("menu")
	# 3) sortie for training
	var menu = current_scene
	menu.add_child(SortieScreen.new().setup("훈련", "훈련장 · 표적 사격", "res://Training.tscn", "training"))
	await _snap("sortie")
	# 4) training in play
	C.reset()
	change_scene_to_file("res://Training.tscn")
	for i in 90: await process_frame
	var sc = current_scene
	var b: Rect2 = sc._info["bounds"]
	sc.player.global_position = Vector3(b.position.x + 45, 1, b.position.y + 26)
	sc.player.face(Vector3(b.position.x + 56, 1.4, b.position.y + 26))
	await _snap("training")
	# knock one target down
	for t in get_nodes_in_group("target"):
		if t.global_position.distance_to(sc.player.global_position) < 20: t.hit(120, true)
	for i in 10: await process_frame
	await _snap("training_hit")
	quit()
