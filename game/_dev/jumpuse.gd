extends SceneTree
## how often do bots actually take jump / drop links in a normal match (6 v 6 team deathmatch, 60 s)? Each use is
## printed with how much walking it saved (walking route length vs the route over the link).
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd"]: (load(sp) as GDScript).reload()
	var C = root.get_node("Controls")
	C.sel_map = OS.get_environment("MAP"); C.reset(); C.view_fp = false; C.team_size = 6
	MapEditor.test_bots = 11
	change_scene_to_file("res://TeamDeathmatch.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	var sc = current_scene
	for f in 900:
		await physics_frame
		var jl = sc.get_node_or_null("JumpLinks")
		if jl and jl.done: break
	sc.player.global_position = Vector3(0, 60, 0); sc.player.set_physics_process(false); sc.player.remove_from_group("combatant")
	var map: RID = sc.get_world_3d().navigation_map
	var uses := {"up": 0, "down": 0, "crates": 0}; var saved := []
	var walked := {}
	for b in sc.find_children("*", "BotPlayer", true, false):
		var bb: BotPlayer = b
		bb._agent.link_reached.connect(func(d: Dictionary) -> void:
			var l = d.get("owner")
			if not (l is Node and (l as Node).has_meta("jump")): return
			var k: String = "crates" if not ((l as Node).get_meta("via", []) as Array).is_empty() else String((l as Node).get_meta("jump"))
			uses[k] += 1
			var tgt: Vector3 = bb._agent.target_position
			var w := NavigationServer3D.map_get_path(map, bb.global_position, tgt, true, 1)
			var j := NavigationServer3D.map_get_path(map, bb.global_position, tgt, true, 3)
			var L := func(p: PackedVector3Array) -> float:
				if p.is_empty() or p[p.size() - 1].distance_to(tgt) > 1.0: return INF
				var s := 0.0
				for i in range(1, p.size()): s += p[i - 1].distance_to(p[i])
				return s
			saved.append([k, L.call(w), L.call(j)]))
	var moved := 0.0; var prev := {}
	for f in int(OS.get_environment("FRAMES")) if OS.has_environment("FRAMES") else 3600:
		await physics_frame
		for b in sc.find_children("*", "BotPlayer", true, false):
			if prev.has(b) and b.alive and prev[b].distance_to(b.global_position) < 2.0: moved += prev[b].distance_to(b.global_position)
			prev[b] = b.global_position
	print("[%s] link uses %s over %.0f m walked by all bots" % [C.sel_map, uses, moved])
	for s in saved.slice(0, 40): print("   %s: walking route %.1f m, with the jump %.1f m" % s)
	quit()
