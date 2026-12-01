extends SceneTree
## spawns left in the air come down onto the floor under them in every mode; a map keeps the model size it was made
## with when the same file is imported again at another size
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var path := OS.get_environment("MS_IMPORT_DIR") + "/low_hall.glb"
	var res := ModelLib.load_source(path)
	var mid := String(Workshop.get_item(ModelLib.add(res, "낮은 홀", {"height": 0.0, "unit": 1.0, "rx": 0, "ry": 0, "col": "shape", "floor": true}, null))["data"]["mid"])
	ModelLib.map_meta = {}
	var m := MapKit.info(mid); var off: Array = m["off"]
	var ox := -float(off[0]); var oz := -float(off[1])
	var objs := [[mid, ox, 0.05, oz, 0.0, 1.0, "", 1]]
	# red: two in the hall + one 30 m up in the sky over open ground; blue: on the ground + 12 m over the 10.4 m block top
	for p in [[-8, 0.25, -4, "sp_red"], [-8, 0.25, 4, "sp_red"], [-20, 30.0, -20, "sp_red"], [20, 0.25, -20, "sp_blue"], [22, 0.25, -20, "sp_blue"], [0, 22.0, 0, "sp_blue"]]:
		objs.append([p[3], p[0] + ox, p[1], p[2] + oz, 0.0, 1.0, "", 0])
	objs.append(["site_a", -20.0 + ox, 0.25, 20.0 + oz, 0.0, 1.0, "", 0]); objs.append(["site_b", 20.0 + ox, 0.25, 20.0 + oz, 0.0, 1.0, "", 0])
	var id := Workshop.save_item("map", "하늘 스폰", {"size": 60, "w": 60, "h": 60, "theme": "city", "as_is": true, "models": {mid: m}, "objs": objs})
	# the same file imported again at half size: the map must keep its own size
	ModelLib.add(ModelLib.load_source(path), "낮은 홀", {"height": 0.0, "unit": 0.5, "rx": 0, "ry": 0, "col": "shape", "floor": true}, null)
	print("GLOBAL size now ", ModelLib.metas()[mid]["size"], " map copy ", m["size"])
	var C = root.get_node("Controls")
	for sc_path in ["res://Deathmatch.tscn", "res://TeamDeathmatch.tscn", "res://BombMode.tscn"]:
		C.sel_map = id; C.reset(); C.view_fp = false
		MapEditor.test_bots = 5
		change_scene_to_file(sc_path)
		for i in 150: await process_frame
		var mdl: Node3D = null
		for n in current_scene.find_children("Model", "Node3D", true, false): mdl = n
		var top := -9.0
		for mi in ModelLib.meshes(mdl): top = maxf(top, ((mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).mesh.get_aabb()).end.y)
		var ys := []
		for c in current_scene.get_tree().get_nodes_in_group("combatant"):
			if c is PlayerBody or c is BotPlayer: ys.append(snappedf((c as Node3D).global_position.y, 0.1))
		print("%s: model top %.1f (made 10.65) | everyone's height %s" % [sc_path.get_file(), top, ys])
	Workshop.remove(id)
	quit()
