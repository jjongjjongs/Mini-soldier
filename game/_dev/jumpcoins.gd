extends SceneTree
## coins for a 제작 · 맵 course: a too-short course pays nothing; a 30 m course run 5 times pays first-finish +30,
## then full, then a fifth from the 4th finish of the day; the coins really land in the wallet (Missions).
func _initialize() -> void: _run()
func _course(len_z: float) -> String:
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"w": 30, "h": 60, "size": 60, "shape": "rect", "floor": "grass", "theme": "city", "objs": []}
	me._rebuild()
	for pc in [["jp_start", 0.0], ["jp_check", -len_z * 0.5], ["jp_goal", -len_z]]:
		me._target = Vector3(0, 0, len_z * 0.5 + pc[1]); me.add_obj(pc[0])
	var id := me._save(); me.queue_free()
	return id
func _play(id: String, wait: float) -> Array:
	paused = false
	root.get_node("Controls").sel_map = id
	change_scene_to_file("res://JumpMap.tscn")
	while current_scene == null or current_scene.name == "Menu" or not ("_custom" in current_scene): await process_frame
	for i in 60: await physics_frame
	var sc = current_scene; var pl = sc.player
	var coins0 := int(Missions._data.get("coins", 0))
	pl.global_position = (sc._cps[0][0] as Vector3) + Vector3(0, 0.5, -2.5)          # off the start: the clock runs
	for i in int(wait * 60): await physics_frame
	pl.global_position = (sc._cps[1][0] as Vector3) + Vector3(0, 0.6, 0)
	for i in 10: await physics_frame
	pl.global_position = sc._goal + Vector3(0, 0.6, 0)
	for i in 10: await physics_frame
	var got := int(Missions._data.get("coins", 0)) - coins0
	var r := [sc._done, snappedf(sc._t, 0.1), roundi(sc._course_len), got, Missions.last_reward]
	paused = false
	change_scene_to_file("res://Menu.tscn")
	for i in 20: await process_frame
	return r
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	Profile._d["jc_day"] = ""                                 # (a fresh day for the test)
	var short := await _course(8.0)
	var r: Array = await _play(short, 9.0)
	print("SHORT 8 m course, 9 s: done %s time %s len %d -> coins in wallet +%d" % r.slice(0, 4))
	var long := await _course(30.0)
	for k in 5:
		r = await _play(long, 9.0 + k)
		print("30 m course run %d: done %s time %s len %d -> wallet +%d" % [k + 1, r[0], r[1], r[2], r[3]])
	r = await _play(long, 2.0)
	print("30 m course, finished in 2 s: wallet +%d" % r[3])
	Workshop.remove(short); Workshop.remove(long)
	quit()
