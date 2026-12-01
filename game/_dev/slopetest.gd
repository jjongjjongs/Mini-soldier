extends SceneTree
## going up / down slopes, the real way: a custom map (제작 · 맵) with the 경사로 (ramp), the wide ramp, the mound and a
## floor slab tilted 30°; the player walks over each with the move stick (Controls.move, as a thumb does), then a bot
## (objective, as the modes do). Per frame: speed along the ground vs on the flat, frames off the ground while on the
## slope, and bumps (sudden changes in vertical speed). Up and down.
const PIECES := [["ramp", Vector3(-24, 0, 0), 0.0], ["ramp_wide", Vector3(-8, 0, 0), 0.0], ["mound", Vector3(10, 0, 0), 0.0], ["floor_side", Vector3(28, 0, 0), 30.0]]
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd"]: (load(sp) as GDScript).reload()
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"w": 90, "h": 40, "size": 90, "shape": "rect", "floor": "conc", "theme": "city", "objs": []}
	me._rebuild()
	for pc in PIECES:
		me._target = pc[1]; me.add_obj(pc[0])
		if pc[2] != 0.0: me._setv(10, pc[2], true)
	me._target = Vector3(-40, 0, -15); me.add_obj("sp_ffa"); me._target = Vector3(40, 0, 15); me.add_obj("sp_ffa")
	var id := me._save(); me.queue_free()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 1
	change_scene_to_file("res://Deathmatch.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	for i in 240: await physics_frame
	var sc = current_scene; var pl = sc.player
	var bot: BotPlayer = sc.find_children("*", "BotPlayer", true, false)[0]
	var space: PhysicsDirectSpaceState3D = sc.get_world_3d().direct_space_state
	var ground_y := func(x: float, z: float) -> float:
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 20, z), Vector3(x, -5, z)))
		return (h["position"] as Vector3).y if h else 0.0
	for pc in PIECES:
		var c: Vector3 = pc[1]
		# which way does it rise? (sample the ground along x and z through it)
		var ax := Vector3.RIGHT; var best := 0.0
		for a in [Vector3.RIGHT, Vector3.BACK]:
			var lo := 99.0; var hi := -99.0
			for t in range(-8, 9): var y: float = ground_y.call(c.x + a.x * t, c.z + a.z * t); lo = minf(lo, y); hi = maxf(hi, y)
			if hi - lo > best: best = hi - lo; ax = a
		var top := 0.0; var tops := -9.0
		for t in range(-8, 9):
			var y: float = ground_y.call(c.x + ax.x * t, c.z + ax.z * t)
			if y > tops: tops = y; top = t
		var low := c + ax * (-signf(top) * 9.0 if top != 0.0 else -9.0)
		var high := c + ax * top
		for who in ["player", "bot"]:
			for dirn in ["up", "down"]:
				var a: Vector3 = low if dirn == "up" else high + Vector3(0, tops, 0)
				var b: Vector3 = high if dirn == "up" else low
				var body: CharacterBody3D = pl if who == "player" else bot
				body.global_position = a + Vector3(0, 0.3, 0); body.velocity = Vector3.ZERO
				if who == "bot":
					bot.frozen = false; bot.objective = b; pl.global_position = Vector3(0, 60, -18); pl.set_physics_process(false)
					if pl.is_in_group("combatant"): pl.remove_from_group("combatant")
				else:
					bot.frozen = true; bot.global_position = Vector3(-40, 0.3, -15); pl.set_physics_process(true); pl.invuln_t = 99.0
				for i in 10: await physics_frame
				var prev_vy := 0.0; var air := 0; var bumps := 0; var spd := []; var n := 0; var prevp := body.global_position
				var on_slope_frames := 0
				for f in 240:
					if who == "player":
						pl.face(Vector3(b.x, pl.global_position.y + 1.4, b.z)); C.move = Vector2(0, -1)
					await physics_frame
					var p := body.global_position
					if OS.has_environment("TRACE") and f % 20 == 0 and who == OS.get_environment("TRACE") and dirn == "up" and pc[0] == OS.get_environment("PIECE"): print("   t%d %s floor %s v %s" % [f, p.snapped(Vector3.ONE * 0.01), body.is_on_floor(), body.velocity.snapped(Vector3.ONE * 0.1)])
					var gy: float = ground_y.call(p.x, p.z)
					var sloped := absf(gy - c.y) > 0.05 and Vector2(p.x - c.x, p.z - c.z).length() < 9.0 and gy > 0.05
					var vy := (p.y - prevp.y) * 60.0
					if sloped and Vector2(p.x - b.x, p.z - b.z).length() > 1.6:
						on_slope_frames += 1
						if not body.is_on_floor(): air += 1
						if absf(vy - prev_vy) > 2.5: bumps += 1
						spd.append(Vector3(p.x - prevp.x, p.y - prevp.y, p.z - prevp.z).length() * 60.0)
					prev_vy = vy; prevp = p
					if Vector2(p.x - b.x, p.z - b.z).length() < 1.0: break
				C.move = Vector2.ZERO
				var avg := 0.0
				for v in spd: avg += v
				avg /= maxf(spd.size(), 1)
				var reached := Vector2(body.global_position.x - b.x, body.global_position.z - b.z).length() < 1.5
				var flat: float = PlayerBody.SPEED if who == "player" and "SPEED" in PlayerBody else 0.0
				print("%-10s rise %.1f m  %-6s %-4s: frames on slope %3d | speed %.2f m/s | off the ground %d | bumps %d | got there %s" % [pc[0], tops, who, dirn, on_slope_frames, avg, air, bumps, reached])
	print("FLAT speeds: player ", pl.get("SPEED"), " bot ", BotPlayer.SPEED)
	Workshop.remove(id)
	quit()
