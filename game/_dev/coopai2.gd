extends SceneTree
## co-op + 2 AI: host buys upgrades in the 강화 상점 (bots get them); the client goes down far from everyone ->
## an AI runs over and revives it; the host goes down -> revived by an AI; the client dies -> spectates a mate
## (camera behind the mate, fire button cycles). args: host|client; shots /tmp/cai2_<role>_*.png
var role := "host"
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/cai2_%s_%s.png" % [role, n]); print(role.to_upper(), " SHOT ", n)
func _run() -> void:
	role = OS.get_cmdline_user_args()[0]
	await process_frame
	root.size = Vector2i(1600, 738)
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
	var shop = null
	for u in sc.find_children("*", "UpgradeShop", true, false): shop = u; u.visible = false; u.process_mode = Node.PROCESS_MODE_DISABLED
	for n in sc.find_children("*", "WaveManager", true, false): n.process_mode = Node.PROCESS_MODE_DISABLED   # no zombies: watch the squad
	for z in sc.get_tree().get_nodes_in_group("zombie"): z.queue_free()
	print(role.to_upper(), " puppets ", G.puppets.keys(), " ais ", G.ais.keys())
	if role == "host":
		var b1: CoopBot = G.ais[1]
		print("BOT before: hp ", b1.hp, " mag ", b1._mag())
		C.points = 5000
		for id in ["atk", "atk", "hp", "hp", "wp", "spd"]:
			for u in shop.UPG: if u["id"] == id: shop._buy(u)
		for i in 5: await physics_frame
		print("BOT after shop: hp ", b1.hp, " (host max ", C.hp_max, ") mag ", b1._mag(), " dmg x", C.dmg_mult, " reload x", snappedf(C.reload_mult, 0.01), " speed x", C.speed_mult)
	# the client walks 14 m away and goes down there
	if role == "client":
		for i in 60: await physics_frame
		pl.global_position = NavigationServer3D.map_get_closest_point(sc.get_world_3d().navigation_map, pl.global_position + Vector3(10, 0, 10)) + Vector3(0, 0.1, 0)
		for i in 30: await physics_frame
		G.player_fell()
		print("CLIENT down at ", pl.global_position, " client-nav ", NavigationServer3D.map_get_closest_point(sc.get_world_3d().navigation_map, pl.global_position))
		var f := 0
		while G.downed and f < 900:
			C.hp = 100; await physics_frame; f += 1
			if f == 90: await _shot("down_waiting")
		print("CLIENT revived=", not G.downed and not G.dead, " after ", snappedf(f / 60.0, 0.1), " s")
	else:
		var f := 0; var seen := false
		while f < 1200:
			await physics_frame; f += 1
			var rp: RemotePlayer = null
			for id in G.puppets: if id > 0: rp = G.puppets[id]
			if rp and rp.downed and not seen:
				seen = true; print("HOST sees client down; bots at ", [G.ais[1].global_position.distance_to(rp.global_position), G.ais[2].global_position.distance_to(rp.global_position)])
			if seen and f % 120 == 0 and rp:
				var bb: CoopBot = G.ais[1]
				print("  DBG bot1 ", bb.global_position, " mate ", rp.global_position, " navfin ", bb._agent.is_navigation_finished(), " reach ", bb._agent.is_target_reachable(), " final ", bb._agent.get_final_position(), " vel ", bb.velocity, " rescue ", bb._rescue, " host-nav-closest-to-mate ", NavigationServer3D.map_get_closest_point(sc.get_world_3d().navigation_map, rp.global_position), " path ", bb._agent.get_current_navigation_path().size())
			if seen and f % 60 == 0 and rp: print("HOST t ", f / 60, " bot dist ", snappedf(G.ais[1].global_position.distance_to(rp.global_position), 0.1), " / ", snappedf(G.ais[2].global_position.distance_to(rp.global_position), 0.1), " down ", rp.downed)
			if seen and rp and not rp.downed: print("HOST: client back up"); break
		await _shot("rescued")
		# the host goes down next to nobody
		pl.global_position = NavigationServer3D.map_get_closest_point(sc.get_world_3d().navigation_map, pl.global_position + Vector3(-9, 0, 6)) + Vector3(0, 0.1, 0)
		for i in 20: await physics_frame
		G.player_fell()
		var g := 0
		while G.downed and g < 900: await physics_frame; g += 1
		print("HOST revived=", not G.downed and not G.dead, " after ", snappedf(g / 60.0, 0.1), " s")
	for i in 60: await physics_frame
	# the client dies: spectate
	if role == "client":
		G.downed = false; G.dead = true; pl.alive = false
		for i in 60: await process_frame
		var cam := root.get_viewport().get_camera_3d()
		print("CLIENT spectating ", G._spec_name(), " cam->mate ", snappedf(cam.global_position.distance_to(G.spec.global_position), 0.1), " hud '", G._hud.text, "'")
		await _shot("spectate_1")
		C.fire_held = true; for i in 3: await process_frame
		C.fire_held = false; for i in 60: await process_frame
		print("CLIENT spectating ", G._spec_name(), " cam->mate ", snappedf(cam.global_position.distance_to(G.spec.global_position), 0.1))
		await _shot("spectate_2")
		for i in 900: await process_frame          # stay connected while the host is revived
	else:
		for i in 240: await physics_frame
	quit()
