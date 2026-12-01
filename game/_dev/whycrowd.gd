extends SceneTree
## why do bots bunch up? A real 6 v 6 team match on MAP: the spawns / roam points, each bot's lane + push direction,
## what it is heading for (roam point / remembered enemy / flank) every second, and a grid of where they walked.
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
	for i in 20: await physics_frame
	sc.player.global_position = Vector3(0, 80, 0); sc.player.set_physics_process(false); sc.player.remove_from_group("combatant")
	var r := func(v: Vector3) -> String: return "(%d,%d)" % [roundi(v.x), roundi(v.z)]
	print("RED spawns ", sc._red_spawns.map(r), "\nBLUE spawns ", sc._blue_spawns.map(r))
	print("ROAM pts (%d) " % BotPlayer.roam_pts.size(), BotPlayer.roam_pts.map(r))
	var bots: Array = sc.find_children("*", "BotPlayer", true, false)
	print("LANE band %.1f" % bots[0]._lane_band())
	for i in 90: await physics_frame
	for b in bots: print("  %s team %d at %s lane %d route %d dir %+d" % [b.name, b.team, r.call(b.global_position), b.lane, b.get("route_i") if b.get("route_i") != null else -9, b.get("_rdir") if b.get("_rdir") != null else 0])
	var kinds := {"roam": 0, "enemy memory": 0, "flank": 0, "fight": 0}
	var grid := {}
	for s in 120:                     # 120 s, sample every second
		for f in 60: await physics_frame
		for b in bots:
			if not b.alive: continue
			var k := "fight" if b._engaged() else ("flank" if b._via != Vector3.INF else ("enemy memory" if b._goal_mem != -1 else "roam"))
			kinds[k] += 1
			var kk: String = "roam" if k == "roam" else "busy"
			if not grid.has(kk): grid[kk] = {}
			var zr: int = floori(b.global_position.z / 8.0) if OS.get_environment("AX") != "x" else floori(b.global_position.x / 8.0)
			grid[kk][zr] = int(grid[kk].get(zr, 0)) + 1
			if not grid.has("lane%d" % (b.get("route_i") if b.get("route_i") != null else -9)): grid["lane%d" % (b.get("route_i") if b.get("route_i") != null else -9)] = {}
			grid["lane%d" % (b.get("route_i") if b.get("route_i") != null else -9)][zr] = int(grid["lane%d" % (b.get("route_i") if b.get("route_i") != null else -9)].get(zr, 0)) + 1
			var cell := Vector2i(floori(b.global_position.x / 8.0), floori(b.global_position.z / 8.0))
			grid[cell] = int(grid.get(cell, 0)) + 1
		if s in [5, 30, 60]:
			print("t=%ds goals: " % s, bots.filter(func(b): return b.alive).map(func(b): return "%s%s->%s" % ["R" if b.team == 0 else "B", r.call(b.global_position), r.call(b._via if b._via != Vector3.INF else b._goal) if b._goal != Vector3.INF else "-"]))
	print("WHAT THEY WERE DOING (bot-seconds): ", kinds)
	for kk in grid.keys().filter(func(x): return x is String):
		var d: Dictionary = grid[kk]; var ks := d.keys(); ks.sort(); var t := 0
		for x in ks: t += d[x]
		print("ROWS %s (%d): " % [kk, t], ks.map(func(x): return "%d:%d%%" % [x * 8 + 4, roundi(100.0 * d[x] / t)]))
		grid.erase(kk)
	var keys := grid.keys(); keys.sort_custom(func(a, b): return grid[a] > grid[b])
	var tot := 0
	for k in keys: tot += grid[k]
	var acc := 0; var n80 := 0
	for k in keys:
		acc += grid[k]; n80 += 1
		if acc >= tot * 0.8: break
	print("SPREAD: 80%% of bot time in %d cells (of %d used); top cell %d%%" % [n80, keys.size(), roundi(100.0 * grid[keys[0]] / tot)])
	print("CELLS used %d; busiest 8 m cells: " % keys.size(), keys.slice(0, 8).map(func(k): return "(%d,%d) %d%%" % [k.x * 8 + 4, k.y * 8 + 4, roundi(100.0 * grid[k] / tot)]))
	var xs := {}; for k in keys: xs[k.x] = int(xs.get(k.x, 0)) + grid[k]
	var xk := xs.keys(); xk.sort()
	print("BY x (8 m columns): ", xk.map(func(k): return "%d:%d%%" % [k * 8 + 4, roundi(100.0 * xs[k] / tot)]))
	var zs := {}; for k in keys: zs[k.y] = int(zs.get(k.y, 0)) + grid[k]
	var zk := zs.keys(); zk.sort()
	print("BY z (8 m rows): ", zk.map(func(k): return "%d:%d%%" % [k * 8 + 4, roundi(100.0 * zs[k] / tot)]))
	quit()
