extends SceneTree
## LAN, three instances: -- host <mode> | guest 1 | guest 2 (leaves 6 s into the match)
## host: room -> everyone ready -> start; after guest 2 drops, an AI must take its place on every phone
func _initialize() -> void:
	_run()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var role: String = a[0]
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 20: await process_frame
	var Net = root.get_node("Net")
	if role == "host":
		Net.host_room()
		if a[1] != "coop": Net.set_opt("mode", a[1])
		var t := 0
		while not (Net.lobby.size() >= 3 and Net.all_ready()) and t < 3000:
			await process_frame; t += 1
		print("HOST lobby=", Net.lobby.size())
		Net.start_match()
		t = 0
		var g = null
		while t < 3000:
			await process_frame; t += 1
			g = Net.game
			if g and g.puppets.size() < 2 and t > 200: break
		var t0 := Time.get_ticks_msec()
		print("HOST guest dropped, puppets=", g.puppets.keys())
		while Time.get_ticks_msec() - t0 < 8000: await process_frame
		var ai_names := []
		if a[1] == "coop":
			for k in g.ais: ai_names.append(g.ais[k].bot_name)
		else:
			for k in g.bots: ai_names.append(g.bots[k].bot_name)
		print("HOST after takeover: ai=", ai_names, " puppets=", g.puppets.keys())
		for i in 200: await process_frame
		Net.leave()
	else:
		for i in 60: await process_frame
		Net.join("127.0.0.1")
		var t := 0
		while Net.lobby.size() < 2 and t < 600:
			await process_frame; t += 1
		Net.set_ready(true)
		t = 0
		while not Net.playing and t < 3000:
			await process_frame; t += 1
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 6000: await process_frame
		if a[1] == "2":
			print("GUEST2 leaving")
			Net.leave(); quit(); return
		t0 = Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 11000: await process_frame
		var g = Net.game
		var names := []
		if g: for k in g.puppets: names.append("%d:%s" % [k, g.puppets[k].pname])
		print("GUEST1 puppets=", names)
		t = 0
		while Net.active() and t < 2000:
			await process_frame; t += 1
	quit()
