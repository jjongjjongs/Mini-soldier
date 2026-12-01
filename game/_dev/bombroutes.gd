extends SceneTree
## bomb mode with routes: 6 v 6 bots on MAP; per round, which route each attacker was given, where attackers walked
## (8 m columns across the attack direction) until the plant, and whether / how fast the bomb got planted.
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd"]: (load(sp) as GDScript).reload()
	var C = root.get_node("Controls")
	C.sel_map = OS.get_environment("MAP"); C.reset(); C.view_fp = false; C.team_size = 6
	MapEditor.test_bots = 11
	change_scene_to_file("res://BombMode.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	var sc = current_scene
	for i in 30: await physics_frame
	sc.player.global_position = Vector3(0, 80, 0); sc.player.set_physics_process(false); sc.player.remove_from_group("combatant")
	var cols := {}; var plants := []; var rnd := -1; var t := 0.0
	for f in int(OS.get_environment("FRAMES")) if OS.has_environment("FRAMES") else 10800:
		await physics_frame
		if sc.round_no != rnd:
			rnd = sc.round_no; t = 0.0
			await physics_frame
			var ab: Array = sc._members(sc.att_team).filter(func(n): return n is BotPlayer)
			print("ROUND %d plan %s routes %s: attackers' routes %s" % [rnd, sc.plan_site, Lanes.sets.get(sc.plan_site, []).size(), ab.map(func(b): return (b.obj_route.size() if b.get("obj_route") != null else -1))])
		t += 1.0 / 60.0
		if sc.bomb_state == "carried" and sc.state == "live":
			for b in sc._members(sc.att_team):
				if b is BotPlayer and b.alive and f % 30 == 0:
					var k := floori(b.global_position.x / 8.0) if OS.get_environment("AX") != "z" else floori(b.global_position.z / 8.0)
					cols[k] = int(cols.get(k, 0)) + 1
		if sc.bomb_state == "planted" and (plants.is_empty() or plants[-1][0] != rnd): plants.append([rnd, snappedf(t, 0.1), sc.plan_site])
	var ks := cols.keys(); ks.sort(); var tot := 0
	for k in ks: tot += cols[k]
	print("ATTACKERS walking, 8 m columns: ", ks.map(func(k): return "%d:%d%%" % [k * 8 + 4, roundi(100.0 * cols[k] / maxf(tot, 1))]))
	print("PLANTS: %d of %d rounds " % [plants.size(), rnd], plants, " SCORE ", sc.score, " att first ", "red")
	quit()
