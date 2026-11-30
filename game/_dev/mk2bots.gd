extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls")
	var id := ""
	for it in Workshop.items("map"): if it["name"] == "2차 오브젝트 시험": id = it["id"]
	C.sel_map = id; C.reset(); C.view_fp = false
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 30: await process_frame
	var sc = current_scene
	sc.player.global_position = Vector3(0, 30, 0)                # (out of the way: bots fight each other)
	var high := {}
	for f in 3600:
		await physics_frame
		if f % 30 == 0:
			for b in sc.find_children("*", "BotPlayer", true, false):
				var y: float = (b as Node3D).global_position.y
				if y > 2.5: high[b.name] = maxf(high.get(b.name, 0.0), y)
		if f == 1800: root.get_viewport().get_texture().get_image().save_png("/tmp/mk2_bots.png")
	print("BOTS up high: ", high.size(), " ", high.values().map(func(v): return snappedf(v, 0.1)))
	quit()
