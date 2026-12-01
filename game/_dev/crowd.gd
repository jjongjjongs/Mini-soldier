extends SceneTree
## 6 vs 6 with only 2 spawn points a side, red's inside a 12 x 10 m room on the 1st floor of a 2-storey building:
## nobody may share a spot, everyone on the floor of their spawn (no one pushed onto the 2nd floor / the roof)
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var res := ModelLib.load_source(OS.get_environment("MS_IMPORT_DIR") + "/two_storey.glb")
	var mid := String(Workshop.get_item(ModelLib.add(res, "2층 건물", {"height": 0.0, "unit": 1.0, "rx": 0, "ry": 0, "col": "shape", "floor": true}, null))["data"]["mid"])
	ModelLib.map_meta = {}
	var m := MapKit.info(mid); var off: Array = m["off"]
	var ox := -float(off[0]); var oz := -float(off[1])
	var objs := [[mid, ox, 0.05, oz, 0.0, 1.0, "", 1]]
	for p in [[-3.0, 0.45, 1.0, "sp_red"], [-1.0, 0.45, -1.0, "sp_red"], [-20.0, 0.25, -20.0, "sp_blue"], [-18.0, 0.25, -20.0, "sp_blue"]]:
		objs.append([p[3], p[0] + ox, p[1], p[2] + oz, 0.0, 1.0, "", 0])
	objs.append(["site_a", 20.0 + ox, 0.25, -20.0 + oz, 0.0, 1.0, "", 0]); objs.append(["site_b", 20.0 + ox, 0.25, 20.0 + oz, 0.0, 1.0, "", 0])
	var id := Workshop.save_item("map", "6대6", {"size": 60, "w": 60, "h": 60, "theme": "city", "as_is": true, "models": {mid: m}, "objs": objs})
	var C = root.get_node("Controls")
	for sc_path in ["res://TeamDeathmatch.tscn", "res://BombMode.tscn"]:
		C.sel_map = id; C.reset(); C.view_fp = false; C.team_size = 6
		MapEditor.test_bots = 11
		change_scene_to_file(sc_path)
		for i in (150 if OS.has_environment("LATE") else 0): await process_frame     # (team match: bots walk off at once - look right at the spawn)
		var t0 := 0
		while current_scene == null: await process_frame
		while t0 < 120 and current_scene.find_children("*", "BotPlayer", true, false).size() < 11: await physics_frame; t0 += 1
		await physics_frame
		var ps := []
		for c in current_scene.get_tree().get_nodes_in_group("combatant"):
			if c is PlayerBody or c is BotPlayer: ps.append((c as Node3D).global_position); print("  ", c.name, " ", c.get_class(), " ", (c as Node3D).global_position)
		var close := 0
		for i in ps.size():
			for j in range(i + 1, ps.size()):
				if Vector2(ps[i].x - ps[j].x, ps[i].z - ps[j].z).length() < 0.7 and absf(ps[i].y - ps[j].y) < 1.5: close += 1
		var high := ps.filter(func(v: Vector3) -> bool: return v.y > 2.0).size()
		print("%s: %d players, heights %s | on top of each other: %d | above the 1st floor: %d" % [sc_path.get_file(), ps.size(), ps.map(func(v: Vector3) -> float: return snappedf(v.y, 0.1)), close, high])
	Workshop.remove(id)
	quit()
