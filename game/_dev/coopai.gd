extends SceneTree
## co-op with 2 AI squad mates: nobody human shoots - the AI must clear wave 1; client must see the AI (puppets);
## then the client goes down and an AI should come and revive it? (AI follows players: it ends up next to them)
var role := "host"
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/cai_%s_%s.png" % [role, n])
func _run() -> void:
	role = OS.get_cmdline_user_args()[0]
	await process_frame
	var Net = root.get_node("Net"); var C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	C.view_fp = false; C.zloadout = ["m4", "pistol", "knife"]; C.loadout = ["m4", "pistol", "knife"]
	if role == "host":
		Net.host_room(); Net.set_opt("mode", "coop"); Net.set_opt("map", "ruins"); Net.set_opt("waves", 5)
		Net.add_bot(0); Net.add_bot(0)
		var t := 0
		while not (Net.lobby.size() >= 2 and Net.all_ready()) and t < 1800: await process_frame; t += 1
		Net.start_match()
	else:
		for i in 60: await process_frame
		Net.join("127.0.0.1")
		var t := 0
		while Net.lobby.size() < 2 and t < 900: await process_frame; t += 1
		Net.set_ready(true)
	var t2 := 0
	while not (current_scene and current_scene.name == "Main") and t2 < 900: await process_frame; t2 += 1
	for i in 90: await process_frame
	var sc = current_scene; var pl = sc.player; var G = Net.game
	for u in sc.find_children("*", "UpgradeShop", true, false): u.process_mode = Node.PROCESS_MODE_DISABLED; u.visible = false
	if role == "host":
		for n in sc.find_children("*", "Node", true, false):
			if n is WaveManager: n._prep = 0.3
	print(role.to_upper(), " puppets ", G.puppets.keys(), " ais ", G.ais.keys())
	for f in 1800:
		if not is_instance_valid(pl): break
		C.hp = 100; pl.invuln_t = 1.0
		await physics_frame
		if f % 300 == 0: print("%s t=%d wave %d left %d points %d" % [role.to_upper(), f / 60, C.wave, C.zombies_left, C.points])
		if f == 700: await _shot("ai")
	quit()
