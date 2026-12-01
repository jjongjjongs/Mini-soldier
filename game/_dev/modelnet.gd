extends SceneTree
## LAN: the host's map uses 3 of its own models; the client phone has none (own MS_MODEL_DIR) -> before the match the
## host sends the files (progress on both), the client stores them, both build the same map with the real models.
var role := "host"
func _initialize() -> void: _run()
func _run() -> void:
	role = OS.get_cmdline_user_args()[0]
	await process_frame
	var Net = root.get_node("Net"); var C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	C.view_fp = false; C.set_zmode(false)
	var t0 := Time.get_ticks_msec()
	if role == "host":
		var map_id := ""
		for it in Workshop.items("map"): if (it["data"] as Dictionary).has("models"): map_id = it["id"]; break
		print("HOST map ", map_id, " models ", ModelLib.used_by(Workshop.get_item(map_id)["data"]))
		Net.host_room(); Net.set_opt("mode", "dm"); Net.set_opt("map", map_id)
		var t := 0
		while not (Net.lobby.size() >= 2 and Net.all_ready()) and t < 1800: await process_frame; t += 1
		t0 = Time.get_ticks_msec()
		Net.start_match()
	else:
		print("CLIENT has models before: ", DirAccess.get_files_at(ModelLib.dir()) if DirAccess.dir_exists_absolute(ModelLib.dir()) else [])
		pass                                              # (same PC: one workshop.json; the model files are what differs)
		for i in 60: await process_frame
		Net.join("127.0.0.1")
		var t := 0
		while Net.lobby.size() < 2 and t < 900: await process_frame; t += 1
		for i in 30: await process_frame
		Net.set_ready(true)
	var t2 := 0; var saw_bar := false
	while not (current_scene and current_scene.name == "Deathmatch") and t2 < 3000:
		if is_instance_valid(Net._bar): saw_bar = true
		if t2 % 30 == 0 and is_instance_valid(Net._bar): print(role.to_upper(), " BAR ", Net._bar.text)
		await process_frame; t2 += 1
	print(role.to_upper(), " in match after %.1f s (progress shown: %s)" % [(Time.get_ticks_msec() - t0) / 1000.0, saw_bar])
	for i in 90: await process_frame
	var mids: Array = ModelLib.used_by(MapCustom.def_of(String(C.sel_map)))
	var real := 0; var grey := 0
	for n in current_scene.find_children("Model", "Node3D", true, false):
		if n.find_children("Col_missing", "", true, false).size() > 0: grey += 1
		else: real += 1
	print(role.to_upper(), " models used ", mids, " on disk ", mids.map(func(m) -> bool: return ModelLib.has(m)), " placed real ", real, " grey ", grey)
	if role == "client": print("CLIENT workshop models ", Workshop.items("model").map(func(it): return it["name"]))
	root.get_viewport().get_texture().get_image().save_png("/tmp/mnet2_%s.png" % role)
	if role == "host":
		for i in 400: await process_frame          # (the client is still building its map)
	quit()
