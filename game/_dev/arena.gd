extends SceneTree
## 철망 투기장 (built-in 칼전 map) through the real path: 출격 screen (팀 데스매치 / 데스매치) -> its card -> launch ->
## the 칼전 rule (melee only), the map's pieces solid (ramp, ring), bots fighting with knives.
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ar_%s.png" % n)
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var C = root.get_node("Controls")
	for mode in ["team", "dm"]:
		var scene: String = {"team": "res://TeamDeathmatch.tscn", "dm": "res://Deathmatch.tscn"}[mode]
		C.bot_diff = "reg"; C.team_size = 4; C.dm_count = 6; C.view_fp = false
		var so := SortieScreen.new().setup("팀 데스매치" if mode == "team" else "데스매치", "", scene, mode)
		current_scene.add_child(so)
		for i in 10: await process_frame
		var ids: Array = SortieScreen.maps_for(mode).map(func(m): return m["id"])
		var card: Dictionary = SortieScreen.maps_for(mode).filter(func(m): return m["id"] == "arena")[0]
		print("SORTIE %s lists arena: %s (%s · %s · rects %d)" % [mode, "arena" in ids, card["name"], card["tag"], (card["rects"] as Array).size()])
		C.sel_map = "arena"; so._refresh()
		for i in 5: await process_frame
		if mode == "team": await _shot("sortie")
		so._launch()
		for i in 120: await process_frame
		var sc = current_scene; var pl = sc.player
		print("MATCH %s map=%s name=%s rule=%s weapon=%s slot_ok=%s" % [mode, C.sel_map, SortieScreen.map_name(C.sel_map), C.rule, C.weapon_id, [C.slot_ok(0), C.slot_ok(1), C.slot_ok(2)]])
		var st: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
		for at in [Vector3(0, 0, 0), Vector3(0, 0, 5.0), Vector3(0, 0, 6.6), Vector3(0, 0, -13)]:
			var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 8, 0), at + Vector3(0, -1, 0)); q.collision_mask = 1
			var h: Dictionary = st.intersect_ray(q)
			print("  ray at %s hits y=%s (%s)" % [at, snappedf(h["position"].y, 0.01) if h else "-", h["collider"].get_parent().name if h else "nothing"])
		if mode == "team":
			pl.global_position = Vector3(-14.5, 0.3, 0); pl.face(Vector3(0, 1, 0))
			await _shot("team")
		for i in 900: await physics_frame
		var bots: Array = sc.get_tree().get_nodes_in_group("bots")
		var kills := 0
		for b in bots: kills += int(b.kills) if "kills" in b else 0
		print("  after 15 s: bots %d weapons %s kills %d" % [bots.size(), bots.map(func(b): return b.loadout[2] if "loadout" in b else "?"), kills])
		if mode == "dm": await _shot("dm")
		change_scene_to_file("res://Menu.tscn")
		for i in 30: await process_frame
	quit()
