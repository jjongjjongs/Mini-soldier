extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "facility"
	change_scene_to_file("res://BombMode.tscn")
	for i in 20: await process_frame
	Engine.time_scale = 4.0
	var sc = current_scene
	var last_round := 0
	var last_state := ""
	var log := []
	for f in 60 * 60 * 4:
		await physics_frame
		if sc.state == "live" and sc.player.alive:
			sc.player.invuln_t = 0.0; sc.player.hit(999, false, null)
			for b in sc.bots:   # fair 4 v 4: also remove one defender
				if b.team != sc.att_team and b.alive:
					b.invuln_t = 0.0; b.hit(999, false, null); break
		if sc.state == "live" and f % 240 == 0 and sc.bomb_state == "carried" and sc.carrier:
			var c = sc.carrier
			var tgt = sc._site_center(sc.plan_site)
			log.append("   t=%d carrier=%s pos=(%.0f,%.0f) site=%s d=%.1f engaged=%s busy=%s" % [int(sc.t), c.name, c.global_position.x, c.global_position.z, sc.plan_site, c.global_position.distance_to(tgt), c._engaged() if c is BotPlayer else "-", c.busy if c is BotPlayer else "-"])
		if sc.state == "live" and f % 600 == 0 and sc.round_no <= 2:
			var ln := "  t=%d" % int(sc.t)
			for b in sc.bots:
				if b.team == sc.att_team and b.alive: ln += " (%.0f,%.1f,%.0f)->(%.0f,%.0f)" % [b.global_position.x, b.global_position.y, b.global_position.z, b.objective.x, b.objective.z]
			log.append(ln)
		if sc.state != last_state:
			if sc.state == "end":
				log.append("R%d att=%s -> %s | bomb=%s score=%s" % [sc.round_no, "red" if sc.att_team == 0 else "blue", sc._banner.text, sc.bomb_state, sc.score])
			last_state = sc.state
		if sc.state == "over": break
		if sc.round_no >= 3: break
	for l in log: print(l)
	print("final ", sc.score, " state=", sc.state, " round=", sc.round_no)
	quit()
