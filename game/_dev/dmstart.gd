extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls")
	var a := OS.get_cmdline_user_args()
	C.sel_map = a[0] if a.size() else "downtown"
	if C.sel_map == "custom": C.sel_map = Workshop.items("map")[0]["id"]
	C.reset()
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 3: await process_frame
	var sc = current_scene
	for i in 20:
		await process_frame
		print("F", i, " hp ", C.hp, " alive ", sc.player.alive, " bots near ", sc.find_children("*", "BotPlayer", true, false).filter(func(b): return b.global_position.distance_to(sc.player.global_position) < 6).size())
	print("START ", sc.player.global_position)
	for f in 240:
		await physics_frame
		if not sc.player.alive:
			print("DIED at frame ", f, " pos ", sc.player.global_position); break
	print("END alive ", sc.player.alive)
	quit()
