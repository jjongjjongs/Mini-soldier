extends SceneTree
## bomb mode, 6 v 6 bots on MAP: every second, each live bot that is not fighting and barely moving is logged with
## why it stands (defender at its post / attacker at the site / waiting to regroup / none of those = stuck) and
## whether it faces a wall closer than 1.5 m (looking into a corner).
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd"]: (load(sp) as GDScript).reload()
	var C = root.get_node("Controls")
	C.sel_map = OS.get_environment("MAP"); C.reset(); C.view_fp = false; C.team_size = 6; C.bot_diff = "reg"; C.bot_learn = false
	MapEditor.test_bots = 11
	change_scene_to_file("res://BombMode.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	var sc = current_scene
	for i in 30: await physics_frame
	sc.player.global_position = Vector3(0, 80, 0); sc.player.set_physics_process(false); sc.player.remove_from_group("combatant")
	var space: PhysicsDirectSpaceState3D = sc.get_world_3d().direct_space_state
	var st := {"moving": 0, "fighting": 0, "post": 0, "site": 0, "regroup": 0, "stuck": 0}
	var wall := {"post": 0, "site": 0, "regroup": 0, "stuck": 0}
	var prev := {}
	var examples := []
	for s in int(OS.get_environment("SECS")) if OS.has_environment("SECS") else 240:
		for f in 60: await physics_frame
		if sc.state != "live": prev.clear(); continue
		for b in sc.find_children("*", "BotPlayer", true, false):
			if not b.alive: continue
			var p: Vector3 = b.global_position
			var moved: float = prev[b].distance_to(p) if prev.has(b) else 9.0
			prev[b] = p
			if b._engaged(): st["fighting"] += 1; continue
			if moved > 1.0: st["moving"] += 1; continue
			var why := "stuck"
			if b.holding: why = "regroup"
			elif b.objective != Vector3.INF and Vector2(b.objective.x - p.x, b.objective.z - p.z).length() < 3.0:
				why = "post" if b.team != sc.att_team or sc.bomb_state == "planted" else "site"
			st[why] += 1
			var fw: Vector3 = -b.global_transform.basis.z; fw.y = 0; fw = fw.normalized()
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), p + Vector3(0, 1.2, 0) + fw * 1.5); q.collision_mask = 1; q.exclude = [b.get_rid()]
			if not space.intersect_ray(q).is_empty():
				wall[why] += 1
				if examples.size() < 6: examples.append("%s %s at %s" % [why, "att" if b.team == sc.att_team else "def", p.snapped(Vector3.ONE * 0.1)])
			if why == "stuck" and examples.size() < 12: examples.append("STUCK %s at %s obj %s (%.1f m) route %d/%d nav_done %s carrier %s busy %s" % ["att" if b.team == sc.att_team else "def", p.snapped(Vector3.ONE * 0.1), b.objective.snapped(Vector3.ONE * 0.1), Vector2(b.objective.x - p.x, b.objective.z - p.z).length(), b._obj_i, b.obj_route.size(), b._agent.is_navigation_finished(), b == sc.carrier, b.busy])
	var tot := 0
	for k in st: tot += st[k]
	print("[%s] bot-seconds: %s" % [C.sel_map, st])
	print("  standing still, not fighting: %d%% of the time; of that facing a wall < 1.5 m: %s" % [roundi(100.0 * (st["post"] + st["site"] + st["regroup"] + st["stuck"]) / maxf(tot, 1)), wall])
	for e in examples: print("  e.g. ", e)
	quit()
