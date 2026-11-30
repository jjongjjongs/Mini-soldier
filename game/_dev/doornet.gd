extends SceneTree
## LAN: the host opens a door and breaks the wooden one; the client (who never had the map) sees both
var role := "host"
func _initialize() -> void: _run()
func _run() -> void:
	role = OS.get_cmdline_user_args()[0]
	await process_frame
	var Net = root.get_node("Net"); var C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	C.view_fp = false; C.loadout = ["m4", "pistol", "knife"]; C.set_zmode(false)
	var mid := ""
	for it in Workshop.items("map"): if (it["data"].get("objs", []) as Array).any(func(o): return String(o[0]) == "door_wood"): mid = it["id"]
	if role == "host":
		Net.host_room(); Net.set_opt("mode", "tdm"); Net.set_opt("map", mid)
		var t := 0
		while not (Net.lobby.size() >= 2 and Net.all_ready()) and t < 1800: await process_frame; t += 1
		Net.start_match()
	else:
		Workshop._loaded = true; Workshop._items = []
		for i in 60: await process_frame
		Net.join("127.0.0.1")
		var t := 0
		while Net.lobby.size() < 2 and t < 900: await process_frame; t += 1
		Net.set_ready(true)
	var t2 := 0
	while not (current_scene and current_scene.name == "TeamDeathmatch") and t2 < 900: await process_frame; t2 += 1
	for i in 120: await process_frame
	print(role.to_upper(), " doors ", Door.all.size())
	if role == "host":
		Door.all[0].set_target(1.0, true)           # steel open
		Door.all[1].damage(999)                     # wooden door shot down
	for i in 180: await physics_frame
	print(role.to_upper(), " steel target ", Door.all[0].target, " open ", snappedf(Door.all[0].open, 0.01), " wood broken ", Door.all[1].broken)
	quit()
