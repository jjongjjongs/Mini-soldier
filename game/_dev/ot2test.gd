extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "oldtown2"
	var t0 := Time.get_ticks_msec()
	change_scene_to_file("res://BombMode.tscn")
	await process_frame; await process_frame
	print("scene ready ms=", Time.get_ticks_msec() - t0)
	for i in 30: await physics_frame
	var sc = current_scene
	var nmap = sc.get_world_3d().navigation_map
	var a: Array = sc.info["att"]; var d: Array = sc.info["def"]
	for tgt in [["A", sc._site_center("A")], ["B", sc._site_center("B")], ["def", d[0]]]:
		var path = NavigationServer3D.map_get_path(nmap, a[0], tgt[1], true)
		var L := 0.0
		for i in range(1, path.size()): L += path[i].distance_to(path[i-1])
		print("att->", tgt[0], " pts=", path.size(), " len=", snapped(L, 0.1), " end=", path[path.size()-1] if path.size() else "none", " target=", tgt[1])
	for tgt in [["A", sc._site_center("A")], ["B", sc._site_center("B")]]:
		var path = NavigationServer3D.map_get_path(nmap, d[0], tgt[1], true)
		var L := 0.0
		for i in range(1, path.size()): L += path[i].distance_to(path[i-1])
		print("def->", tgt[0], " len=", snapped(L, 0.1))
	print("player y=", sc.player.global_position.y, " alive=", sc.player.alive)
	quit()
