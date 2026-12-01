extends SceneTree
## spawns on a lower level with a 2.4 m ceiling (a hall under an 8 m block): in every mode each player / bot must
## appear in the hall (y near the floor), never pushed up through the ceiling onto the top
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var res := ModelLib.load_source(OS.get_environment("MS_IMPORT_DIR") + "/low_hall.glb")
	var mid := ModelLib.add(res, "낮은 홀", {"height": 0.0, "unit": 1.0, "rx": 0, "ry": 0, "col": "shape", "floor": true}, null)
	mid = String(Workshop.get_item(mid)["data"]["mid"])
	var m := MapKit.info(mid); var off: Array = m["off"]
	var ox := -float(off[0]); var oz := -float(off[1])
	var fy := 0.25                                   # hall floor (ground top) after the 5 cm lift
	var objs := [[mid, ox, 0.05, oz, 0.0, 1.0, "", 1]]
	for p in [[-8, -4, "sp_red"], [-8, 4, "sp_red"], [-4, -4, "sp_red"], [8, -4, "sp_blue"], [8, 4, "sp_blue"], [4, 4, "sp_blue"], [0, 0, "sp_ffa"], [0, 5, "sp_ffa"]]:
		objs.append([p[2], p[0] + ox, fy, p[1] + oz, 0.0, 1.0, "", 0])
	objs.append(["site_a", -20.0 + ox, fy, 20.0 + oz, 0.0, 1.0, "", 0]); objs.append(["site_b", 20.0 + ox, fy, 20.0 + oz, 0.0, 1.0, "", 0])
	var id := Workshop.save_item("map", "낮은 홀", {"size": 60, "w": 60, "h": 60, "theme": "city", "as_is": true, "models": {mid: m}, "objs": objs})
	var C = root.get_node("Controls")
	for sc_path in ["res://Deathmatch.tscn", "res://TeamDeathmatch.tscn", "res://BombMode.tscn"]:
		C.sel_map = id; C.reset(); C.view_fp = false
		MapEditor.test_bots = 5
		change_scene_to_file(sc_path)
		for i in 120: await process_frame
		var ys := []
		for c in current_scene.get_tree().get_nodes_in_group("combatant"):
			if c is PlayerBody or c is BotPlayer: ys.append(snappedf((c as Node3D).global_position.y, 0.01))
		var top := ys.filter(func(y) -> bool: return y > 2.0).size()
		print("%s: heights %s -> on top / in the ceiling: %d" % [sc_path.get_file(), ys, top])
	Workshop.remove(id)
	quit()
