extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	root.get_node("Controls").sel_map = "downtown"
	change_scene_to_file("res://JumpMap.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	for i in 60: await physics_frame
	var sc = current_scene
	print("BUILTIN custom '%s' sel %s cps %d movers %d bounce %d crumbs %d player %s" % [sc._custom, root.get_node("Controls").sel_map, sc._cps.size(), sc._movers.size(), sc._bounce.size(), sc._crumbs.size(), sc.player.global_position.snapped(Vector3.ONE * 0.1)])
	sc.player.global_position = Vector3(3, 1, -4); for i in 30: await physics_frame
	print("BUILTIN timer after leaving start %.2f" % sc._t)
	quit()
