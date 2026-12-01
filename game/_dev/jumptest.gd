extends SceneTree
## bots jump, the real way: a match on MAP; the map's jump links are made by the rule (JumpLinks); then one bot is sent
## (objective, as the modes do) to the top of an "up" link, the bottom of a "down" link and up / down a crate stair
## route; prints whether it got there, how long, how many jumps, and whether it ever warped / fell back.
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd"]: (load(sp) as GDScript).reload()
	var C = root.get_node("Controls")
	C.sel_map = OS.get_environment("MAP"); C.reset(); C.view_fp = false
	MapEditor.test_bots = 1
	change_scene_to_file("res://Deathmatch.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	var sc = current_scene
	var jl: Node = null
	for f in 900:
		await physics_frame
		jl = sc.get_node_or_null("JumpLinks")
		if jl and jl.done: break
	print("LINKS built: ", jl != null and jl.done, " ", jl.count if jl else {})
	sc.player.global_position = Vector3(0, 60, 0); sc.player.set_physics_process(false); sc.player.remove_from_group("combatant")
	var bot: BotPlayer = sc.find_children("*", "BotPlayer", true, false)[0]
	var links: Array = sc.find_children("*", "NavigationLink3D", true, false).filter(func(l): return l.has_meta("jump"))
	var pick := {"up": null, "down": null, "crates": null}
	for l in links:
		var via: Array = l.get_meta("via", [])
		var kk: String = "crates" if not via.is_empty() else String(l.get_meta("jump"))
		if pick[kk] == null and (kk != "up" or OS.get_environment("NTH") == "" or randf() < 0.3): pick[kk] = l
	var todo: Array = ["up", "down", "crates", "crates_back"]
	if OS.has_environment("ALL"): todo = links.map(func(l): return l)
	var ok_n := {"up": [0, 0], "down": [0, 0], "crates": [0, 0]}
	for k in todo:
		var l: NavigationLink3D = (k if k is NavigationLink3D else pick[k if k != "crates_back" else "crates"])
		if k is NavigationLink3D: k = "crates" if not (l.get_meta("via", []) as Array).is_empty() else String(l.get_meta("jump"))
		if l == null: print(k, ": none on this map"); continue
		var a := l.global_transform * l.start_position; var b := l.global_transform * l.end_position
		if k == "crates_back": var tmp := a; a = b; b = tmp
		var away := (a - b); away.y = 0; away = away.normalized()
		bot.global_position = a + away * 2.5 + Vector3(0, 0.3, 0); bot.velocity = Vector3.ZERO; bot._jump = {}
		var goal := b - away * 1.2
		bot.objective = goal
		var jumps := 0; var warps := 0; var prev := bot.global_position; var t := -1.0
		for f in (480 if OS.has_environment("ALL") else 900):
			await physics_frame
			if f % 20 == 0 and OS.has_environment("TRACE"): print("   t%.1f %s jump %s" % [f / 60.0, bot.global_position.snapped(Vector3.ONE * 0.1), bot._jump.get("i", "-")])
			if bot.velocity.y >= BotPlayer.JUMP_V - 0.5: jumps += 1
			if prev.distance_to(bot.global_position) > 1.0: warps += 1
			prev = bot.global_position
			if Vector2(goal.x - bot.global_position.x, goal.z - bot.global_position.z).length() < 1.5 and absf(goal.y - bot.global_position.y) < 0.8: t = f / 60.0; break
		if ok_n.has(k): ok_n[k][1] += 1; ok_n[k][0] += (1 if t >= 0 else 0)
		if OS.has_environment("ALL") and t >= 0: continue
		print("%s: link %s -> %s | reached %s | jump frames %d | warps %d | link on %s fails %d" % [k, a.snapped(Vector3.ONE * 0.1), b.snapped(Vector3.ONE * 0.1), ("in %.1f s" % t) if t >= 0 else "NO (at %s)" % bot.global_position.snapped(Vector3.ONE * 0.1), jumps, warps, l.enabled, int(l.get_meta("fails", 0))])
		if OS.has_environment("SHOT"):
			var cam := Camera3D.new(); sc.add_child(cam); cam.current = true
			cam.global_position = bot.global_position + Vector3(4, 3, 4); cam.look_at(bot.global_position + Vector3(0, 1, 0))
			for i in 4: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/jt_%s_%s.png" % [C.sel_map, k]); cam.queue_free()
	print("SUCCESS ", ok_n)
	quit()
