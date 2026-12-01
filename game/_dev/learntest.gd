extends SceneTree
## bots learn, the real path: matches on MAP where the player stands on one spot S and kills (through BotPlayer.hit,
## attacker = the player, as a shot does) every enemy bot that comes into view within 30 m. Leaving the match saves
## the map's record (MapMemory.commit). Then a match with learning ON and one with it OFF: how much of the time bots
## near S (in view, < 40 m) face it, grenades onto S, and how the routes were shared out against their danger.
func _initialize() -> void: _run()
var S := Vector3.INF
func _match(C, learn: bool, kill: bool, secs: int) -> Dictionary:
	C.bot_learn = learn
	C.reset(); C.view_fp = false; C.team_size = 6
	MapEditor.test_bots = 11
	paused = false
	change_scene_to_file("res://TeamDeathmatch.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	paused = false
	var sc = current_scene
	while not Lanes.sets.has("team"): await physics_frame
	for i in 10: await physics_frame
	if S == Vector3.INF:
		var wp: PackedVector3Array = Lanes.sets["team"][0]
		S = wp[int(wp.size() * 0.55)]
	var pl = sc.player
	pl.set_physics_process(false); pl.global_position = S
	if not kill: pl.global_position = Vector3(0, 80, 0); pl.remove_from_group("combatant")
	var space: PhysicsDirectSpaceState3D = sc.get_world_3d().direct_space_state
	var res := {"kills": 0, "near": 0, "facing": 0, "nades_on_S": 0}
	var cd := 0.0
	var nades0 := {}
	for b in sc.find_children("*", "BotPlayer", true, false): nades0[b] = b.nades
	for f in secs * 60:
		await physics_frame
		if sc.get("_over") == true or paused: break
		pl.global_position = S if kill else Vector3(0, 80, 0); pl.invuln_t = 1.0
		cd -= 1.0 / 60.0
		for b in sc.find_children("*", "BotPlayer", true, false):
			if not b.alive or b.team == pl.team: continue
			var d: float = b.global_position.distance_to(S)
			var q := PhysicsRayQueryParameters3D.create(S + Vector3(0, 1.3, 0), b.global_position + Vector3(0, 1.2, 0)); q.collision_mask = 1; q.exclude = [pl.get_rid(), b.get_rid()]
			var seen := space.intersect_ray(q).is_empty()
			if kill and cd <= 0.0 and d < 45.0 and seen:
				b.hit(999, false, pl); res["kills"] += 1; cd = 3.5; continue
			if not kill and d < 40.0 and seen and f % 6 == 0:
				res["near"] += 1
				var fw: Vector3 = -b.global_transform.basis.z; fw.y = 0
				var to: Vector3 = S - b.global_position; to.y = 0
				if fw.normalized().dot(to.normalized()) > 0.87: res["facing"] += 1
	for g in sc.find_children("*", "", true, false):
		if g.get_class() == "RigidBody3D" and (g as Node3D).global_position.distance_to(S) < 4.0: res["nades_on_S"] += 1
	var thrown := 0
	for b in nades0: if is_instance_valid(b): thrown += maxi(0, nades0[b] - b.nades)
	res["nades_thrown"] = thrown
	var ls: Array = Lanes.sets["team"]
	res["lanes"] = []
	for i in ls.size():
		res["lanes"].append([i, roundi(MapMemory.route_danger(ls[i])), sc.find_children("*", "BotPlayer", true, false).filter(func(b): return b.team == 1 and b.route_i == i).size()])
	res["hot"] = MapMemory.hot.size()
	paused = false
	change_scene_to_file("res://Menu.tscn")
	for i in 20: await process_frame
	return res
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd"]: (load(sp) as GDScript).reload()
	var C = root.get_node("Controls")
	C.sel_map = OS.get_environment("MAP"); C.bot_diff = "reg"
	if not OS.has_environment("SKIPTRAIN"): MapMemory.wipe(C.sel_map)
	for m in (0 if OS.has_environment("SKIPTRAIN") else 2):
		var r: Dictionary = await _match(C, true, true, 75)
		print("TRAIN match %d at S %s: player kills %d -> record %s" % [m + 1, S.snapped(Vector3.ONE * 0.1), r["kills"], MapMemory.summary(C.sel_map)])
	if OS.has_environment("SKIPTRAIN"): pass
	for learn in [false, true]:
		var r: Dictionary = await _match(C, learn, false, 90)
		print("LEARN %s: bots near S in view %d samples, facing S %d (%d%%) | grenades thrown %d | blue routes [i, danger, bots] %s | hot spots %d" % ["ON " if learn else "OFF", r["near"], r["facing"], roundi(100.0 * r["facing"] / maxf(r["near"], 1)), r["nades_thrown"], r["lanes"], r["hot"]])
	C.bot_learn = true
	quit()
