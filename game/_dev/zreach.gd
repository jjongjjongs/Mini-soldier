extends SceneTree
## remade zombie maps: do the zombies really get to a player holed up inside (upper room, behind low windows)?
## Main.tscn survival, player frozen + invulnerable at a plan spot, a late wave spawned by the WaveManager.
## -- <map id> <W> <H> <x> <y> <z> [wave] [seconds]     prints: reached (within 2.5 m), climbs seen, stuck zombies
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var C = root.get_node("Controls"); C.reset(); C.sel_map = a[0]; C.wave_mode = 0
	change_scene_to_file("res://Main.tscn")
	for i in 90: await process_frame
	var sc = current_scene; var wm = null
	for x in sc.find_children("*", "Node", true, false):
		if x is WaveManager: wm = x
	var spot := Vector3(float(a[3]) - float(a[1]) * 0.5, float(a[5]) + 0.1, float(a[4]) - float(a[2]) * 0.5)
	var wave := int(a[6]) if a.size() > 6 else 8
	if wm.zones:
		for wv in range(1, wave + 1): wm.zones.open_for_wave(wv)
	for i in 90: await physics_frame
	wm._wave = wave - 2; wm._prep = 0.05
	var secs := int(a[7]) if a.size() > 7 else 60
	var reached := {}; var climbed := {}; var seen := {}; var last := {}; var still := {}
	for s in secs:
		for i in 60:
			sc.player.invuln_t = 99.0; sc.player.global_position = spot; sc.player.velocity = Vector3.ZERO
			await physics_frame
			for z in sc.get_tree().get_nodes_in_group("zombie"):
				var id: int = z.get_instance_id(); seen[id] = true
				if z.global_position.distance_to(spot) < 2.5: reached[id] = true
				if z._climbing: climbed[id] = true
		for z in sc.get_tree().get_nodes_in_group("zombie"):
			var id2: int = z.get_instance_id()
			var moved: bool = not last.has(id2) or (last[id2] as Vector3).distance_to(z.global_position) > 0.3
			still[id2] = 0 if moved or reached.has(id2) else int(still.get(id2, 0)) + 1
			last[id2] = z.global_position
		if s % 10 == 9: print("  t=%ds seen %d reached %d climbed %d alive %d" % [s + 1, seen.size(), reached.size(), climbed.size(), sc.get_tree().get_nodes_in_group("zombie").size()])
	var near: Array = []
	for z in sc.get_tree().get_nodes_in_group("zombie"): near.append(snappedf(z.global_position.distance_to(spot), 1.0))
	near.sort(); print("  distances now: ", near)
	var samp: Array = sc.get_tree().get_nodes_in_group("zombie")
	for k in mini(6, samp.size()): print("  at plan (%.1f, %.1f, %.1f)" % [samp[k].global_position.x + float(a[1]) * 0.5, samp[k].global_position.z + float(a[2]) * 0.5, samp[k].global_position.y])
	var stuck := 0
	for z in sc.get_tree().get_nodes_in_group("zombie"):
		var id3: int = z.get_instance_id()
		if int(still.get(id3, 0)) >= 6 and not reached.has(id3) and z.global_position.distance_to(spot) > 6.0:
			stuck += 1
			print("  stuck at plan (%.1f, %.1f, %.1f)" % [z.global_position.x + float(a[1]) * 0.5, z.global_position.z + float(a[2]) * 0.5, z.global_position.y])
	print("RESULT %s spot (%s, %s, %s): seen %d, reached %d, climbed %d, stuck %d" % [a[0], a[3], a[4], a[5], seen.size(), reached.size(), climbed.size(), stuck])
	quit()
