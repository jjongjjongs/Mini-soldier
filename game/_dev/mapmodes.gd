extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls")
	var id: String = Workshop.items("map")[0]["id"]
	for sc_path in ["res://TeamDeathmatch.tscn", "res://BombMode.tscn"]:
		C.sel_map = id; C.reset(); C.view_fp = false
		change_scene_to_file(sc_path)
		for i in 30: await process_frame
		var sc = current_scene
		var bots := sc.find_children("*", "BotPlayer", true, false)
		var p0 := bots.map(func(b): return (b as Node3D).global_position)
		for i in 300: await physics_frame
		var moved := 0
		for k in bots.size(): if is_instance_valid(bots[k]) and (bots[k] as Node3D).global_position.distance_to(p0[k]) > 3.0: moved += 1
		print("MODE ", sc_path, " map ", C.sel_map == id, " bots ", bots.size(), " moved ", moved)
		root.get_viewport().get_texture().get_image().save_png("/tmp/mm_%s.png" % sc_path.get_file().get_basename())
	quit()
