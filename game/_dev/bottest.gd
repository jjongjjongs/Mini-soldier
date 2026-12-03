extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame
	root.get_node("Controls").sel_map = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "range"
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 10: await process_frame
	var knife_frames := 0
	var stabs := 0
	var seen := {}
	var hp_before := {}
	for f in 3600:
		await physics_frame
		for b in current_scene.find_children("*", "", true, false):
			if b is BotPlayer:
				seen[b.loadout[0]] = true
				if b.wid == "knife": knife_frames += 1
				if b._target != null and is_instance_valid(b._target):
					var d = b.global_position.distance_to(b._target.global_position)
					if not hp_before.has(b.name) or d < hp_before[b.name]: hp_before[b.name] = d
	var kills := 0
	for b in current_scene.find_children("*", "", true, false):
		if b is BotPlayer: kills += b.kills
	for b in current_scene.find_children("*", "", true, false):
		if b is BotPlayer: print(b.name, " rusher=", b.rusher, " w=", b.loadout[0], " mind=", hp_before.get(b.name, -1))
	print("primaries=", seen.keys(), " knife_frames=", knife_frames, " bot_kills=", kills)
	quit()
