extends SceneTree
## LAN team deathmatch on one machine: host (블루) + client (레드) + 1 AI on 레드. Both shoot the nearest enemy
## they can see; the client walks over to the host first. Prints score / kills / deaths on both sides.
var role := "host"
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/mnet_%s_%s.png" % [role, n])
func _run() -> void:
	role = OS.get_cmdline_user_args()[0]
	await process_frame
	var Net = root.get_node("Net"); var C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	C.view_fp = false; C.loadout = ["m4", "pistol", "knife"]; C.zloadout = ["m4", "pistol", "knife"]; C.set_zmode(false)
	if role == "host":
		Net.host_room(); Net.set_opt("mode", "tdm"); Net.set_opt("map", Workshop.items("map")[0]["id"])
		if not ("noai" in OS.get_cmdline_user_args()): Net.add_bot(1)
		var t := 0
		while not (Net.lobby.size() >= 2 and Net.all_ready()) and t < 1800: await process_frame; t += 1
		print("HOST lobby teams ", Net.lobby.values().map(func(e): return [e["name"], e["team"]]), " bots ", Net.bots())
		Net.start_match()
	else:
		Workshop._loaded = true; Workshop._items = []          # this phone never had the map
		for i in 60: await process_frame
		Net.join("127.0.0.1")
		var t := 0
		while Net.lobby.size() < 2 and t < 900: await process_frame; t += 1
		Net.join_team(1)
		for i in 30: await process_frame
		Net.set_ready(true)
	var t2 := 0
	while not (current_scene and current_scene.name == "TeamDeathmatch") and t2 < 900: await process_frame; t2 += 1
	for i in 120: await process_frame
	var sc = current_scene; var pl = sc.player; var G = Net.game
	print(role.to_upper(), " MAP ", C.sel_map, " custom defs ", MapCustom.defs.keys(), " objs in scene ", sc.find_children("Obj", "", true, false).size())
	await _shot("start")
	print(role.to_upper(), " team ", pl.team, " puppets ", G.puppets.keys().map(func(k): return [k, G.puppets[k].team]), " bots ", G.bots.keys())
	var deaths := 0; var was_alive := true
	for f in 2400:
		if not is_instance_valid(pl) or sc._over: break
		if role == "client" and f == 60 and G.puppets.has(1):
			pl.global_position = G.puppets[1].global_position + Vector3(-8, 0.5, 0)
		var best = null; var bd := 1e9
		for c in sc.get_tree().get_nodes_in_group("combatant"):
			if c == pl or not c.alive or c.team == pl.team: continue
			var d: float = c.global_position.distance_to(pl.global_position)
			if d < bd: bd = d; best = c
		var only_client := "noai" in OS.get_cmdline_user_args()
		if role == "host" and only_client: C.fire_held = false; best = null
		if best and bd < 25.0 and pl.alive:
			pl.face(best.global_position); pl.aim_pitch = 0.0; C.fire_held = true
		else: C.fire_held = false
		if was_alive and not pl.alive: deaths += 1
		was_alive = pl.alive
		await physics_frame
		if f % 300 == 0: print("%s t=%d score %s kills %d deaths %d hp %d pos %s target %s d=%.1f shots %d" % [role.to_upper(), f / 60, str(sc._score), C.kills, deaths, C.hp, pl.global_position.snapped(Vector3.ONE * 0.1), best.name if best else "-", bd, C.shots])
		if f == 300: await _shot("fight")
	print(role.to_upper(), " END score ", sc._score, " kills ", C.kills, " deaths ", deaths, " over ", sc._over)
	quit()
