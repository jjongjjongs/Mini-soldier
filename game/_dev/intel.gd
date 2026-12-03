extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	for mp in ["downtown", "bazaar", "cell", "harbor"]:
		C.sel_map = mp; C.reset()
		change_scene_to_file("res://TeamDeathmatch.tscn")
		for i in 30: await process_frame
		MapIntel.finalize(root.get_world_3d(), current_scene._red_spawns[0])
		print("INTEL ", mp, " ", MapIntel.counts(), " ms ", MapIntel.ms)
		var s := ""
		for e in MapIntel.points:
			var p: Vector3 = e["p"]
			s += "%.1f,%.1f,%.1f,%d,%d,%d,%d;" % [p.x, p.z, p.y, e["cover"], 1 if e["peek"] else 0, 1 if e["choke"] else 0, 1 if e["high"] else 0]
		FileAccess.open("/tmp/intel_%s.txt" % mp, FileAccess.WRITE).store_string(s)
	quit()
