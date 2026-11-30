extends SceneTree
## co-op scenarios on one machine (run `-- host <scn>` and `-- client <scn>`):
##  revive: the client lets zombies take it down, the host walks over and stands next to it -> back up with 50 HP
##  boss:   wave 5 starts at once; the client sees the boss (bar + body) and shoots it; host reports the boss hp
##  wipe:   both get taken down -> defeat on both phones
var role := "host"
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/coop3_%s_%s.png" % [role, n])
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[0]; var scn: String = args[1]
	await process_frame
	var Net = root.get_node("Net"); var C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	C.view_fp = role == "client"; C.zloadout = ["m4", "pistol", "knife"]; C.loadout = ["m4", "pistol", "knife"]
	if role == "host":
		C.sel_map = "ruins"; C.wave_mode = 10
		Net.host_room()
		var t := 0
		while not (Net.lobby.size() >= 2 and Net.all_ready()) and t < 1800: await process_frame; t += 1
		Net.set_settings("ruins", "reg", 10)
		for i in 10: await process_frame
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
	var wm = null
	if role == "host":
		for n in sc.find_children("*", "Node", true, false):
			if n is WaveManager: wm = n
		if scn == "boss": wm._wave = 3
		wm._prep = 0.3
	var last_state := ""
	var was_down := false
	for f in 2400:
		if not is_instance_valid(pl): break
		var st := "downed" if G.downed else ("dead" if G.dead else ("up" if pl.alive else "?"))
		if st != last_state: print("%s t=%.1f state %s hp %d" % [role.to_upper(), f / 60.0, st, C.hp]); last_state = st
		if scn == "revive":
			if role == "host":
				C.hp = 100; pl.invuln_t = 1.0
				var rp = G.puppets.values()[0] if G.puppets.size() else null
				if rp and rp.downed and f % 30 == 0:
					pl.global_position = rp.global_position + Vector3(1.0, 0.3, 0); print("HOST moved next to the downed teammate")
				elif rp and not rp.downed and rp.alive and f % 60 == 0: pl.global_position = Vector3(-12, 0.3, 18)   # away from the action
			if role == "client":
				if f < 5: pl.global_position = Vector3(-30, 0.3, 24)      # next to a zombie spawn
				if was_down and pl.alive: C.hp = maxi(C.hp, 30)          # once revived, stay up
				if G.downed: was_down = true
		elif scn == "boss":
			C.hp = 100; pl.invuln_t = 1.0
			if role == "client":
				var boss = null
				for z in sc.get_tree().get_nodes_in_group("boss"): boss = z
				if boss:
					if f % 600 == 0: print("CLIENT sees boss %s frac %.2f at dist %.1f" % [boss.title, boss.hp, boss.global_position.distance_to(pl.global_position)])
					pl.face(boss.global_position); C.fire_held = true
				if f == 900: await _shot("boss")
			else:
				for z in sc.get_tree().get_nodes_in_group("zombie"):
					if not z.is_in_group("boss") and not z._dead: z.hit(9999, false, null)
				if f % 600 == 0:
					for b in sc.get_tree().get_nodes_in_group("boss"): print("HOST boss %s hp %d / %d targets %d" % [b.title, b.hp, b._max, G.targets().size()])
				if f == 900: await _shot("boss")
		elif scn == "wipe":
			pl.invuln_t = 0.0
		await physics_frame
		if C.game_over: print(role.to_upper(), " GAME OVER victory ", C.victory, " at t=%.1f" % (f / 60.0)); await _shot("end"); break
	print(role.to_upper(), " END state ", last_state, " hp ", C.hp, " points ", C.points)
	quit()
