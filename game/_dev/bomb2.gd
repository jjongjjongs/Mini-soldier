extends SceneTree
## LAN bomb defusal on one machine: host on 블루 (defends first), client on 레드 (attacks first). Nobody shoots.
## Client walks onto site A and holds 설치 -> planted on both phones -> 40 s -> explodes -> 레드 round; next round starts.
var role := "host"
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/bomb_%s_%s.png" % [role, n])
func _run() -> void:
	role = OS.get_cmdline_user_args()[0]
	await process_frame
	var Net = root.get_node("Net"); var C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	C.view_fp = false; C.loadout = ["m4", "pistol", "knife"]; C.set_zmode(false)
	if role == "host":
		Net.host_room(); Net.set_opt("mode", "bomb")
		if "defuse" in OS.get_cmdline_user_args(): Net.join_team(1)
		var t := 0
		while not (Net.lobby.size() >= 2 and Net.all_ready()) and t < 1800: await process_frame; t += 1
		Net.start_match()
	else:
		for i in 60: await process_frame
		Net.join("127.0.0.1")
		var t := 0
		while Net.lobby.size() < 2 and t < 900: await process_frame; t += 1
		if not ("defuse" in OS.get_cmdline_user_args()): Net.join_team(1)
		for i in 20: await process_frame
		Net.set_ready(true)
	var t2 := 0
	while not (current_scene and current_scene.name == "BombMode") and t2 < 900: await process_frame; t2 += 1
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	print(role.to_upper(), " team ", pl.team, " att ", sc.att_team, " map ", C.sel_map)
	var last := ""
	for f in 4200:
		if not is_instance_valid(pl) or sc.state == "over": break
		var st := "%s/%s r%d %s" % [sc.state, sc.bomb_state, sc.round_no, str(sc.score)]
		if st != last: print("%s t=%.1f %s act '%s'" % [role.to_upper(), f / 60.0, st, C.act_label]); last = st
		var planter: bool = sc.state == "live" and sc.bomb_state == "carried" and pl.team == sc.att_team
		var defuser: bool = sc.state == "live" and sc.bomb_state == "planted" and pl.team != sc.att_team
		if planter:
			if sc._site_at(pl.global_position) == "": pl.global_position = sc._site_center("A")
			C.act_held = true
		elif defuser:
			if pl.global_position.distance_to(sc.bomb_pos) > 1.2: pl.global_position = sc.bomb_pos + Vector3(0.6, 0.3, 0)
			C.act_held = true
		else: C.act_held = false
		await physics_frame
		if sc.bomb_state == "planted" and f % 600 == 0: await _shot("planted")
	print(role.to_upper(), " END ", sc.state, " score ", sc.score)
	quit()
