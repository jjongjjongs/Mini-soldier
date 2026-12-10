extends SceneTree
## bomb mode, bots only (the player is taken out each round): how rounds end + how the defenders behave while waiting.
## -- <map> <rounds> [diff]     prints one line per round and a summary (plants, defuses, wins, still %, turn deg/s, moves)
func _initialize() -> void: _run()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var map: String = a[0] if a.size() > 0 else "quarter"
	var want := int(a[1]) if a.size() > 1 else 12
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = map; C.bot_diff = a[2] if a.size() > 2 else "vet"; C.team_size = 5
	var sum := {"rounds": 0, "plant": 0, "att": 0, "def": 0, "why": {}, "still": 0.0, "alive": 0.0, "turn": 0.0, "moved": 0.0, "find": [], "defuse_try": 0}
	Engine.time_scale = 4.0
	while sum["rounds"] < want:
		change_scene_to_file("res://BombMode.tscn")
		paused = false                                   # (the result screen of the match before pauses the game)
		for i in 20: await process_frame
		var sc = current_scene
		var last := ""; var planted_at := -1.0; var seen_r := 0; var yaw := {}; var pos := {}; var tplant := 0.0; var found := false
		while sc.state != "over" and sum["rounds"] < want:
			await physics_frame
			var dt := 1.0 / 60.0
			if sc.state == "live" and sc.player.alive:
				sc.player.invuln_t = 0.0; sc.player.hit(999, false, null)
			if sc.state == "live":
				if sc.bomb_state == "carried":
					for b in sc.bots:
						if not b.alive or b.team == sc.att_team: continue
						var k: int = b.get_instance_id()
						sum["alive"] += dt
						var v := Vector2(b.velocity.x, b.velocity.z).length()
						if v < 0.1: sum["still"] += dt
						else: sum["moved"] += v * dt
						if yaw.has(k) and v < 0.1: sum["turn"] += absf(rad_to_deg(angle_difference(yaw[k], b.rotation.y)))
						yaw[k] = b.rotation.y
				elif sc.bomb_state == "planted":
					tplant += dt
					if not found and sc.defuser != null: found = true; sum["find"].append(tplant); sum["defuse_try"] += 1
			if sc.state != last:
				if sc.state == "live": tplant = 0.0; found = false; yaw = {}
				if sc.state == "end":
					sum["rounds"] += 1
					var why: String = sc._banner.text
					sum["why"][why] = int(sum["why"].get(why, 0)) + 1
					if sc.bomb_state != "carried" or "폭발" in why or "해체" in why: sum["plant"] += 1
					if "해체" in why or "공격 전멸" in why or "시간" in why: sum["def"] += 1
					else: sum["att"] += 1
					print("R%d %s%s" % [sum["rounds"], why, (" (defuser at %.1fs)" % tplant) if found else ""])
					var f0: Array = sum["find"]
					print("  SUM %s %s rounds=%d att %d def %d planted %d | still %.0f%% turn %.1f deg/s walked %.1f m/min | defuser n=%d avg %.1fs" % [map, C.bot_diff, sum["rounds"], sum["att"], sum["def"], sum["plant"],
						100.0 * sum["still"] / maxf(1.0, sum["alive"]), sum["turn"] / maxf(1.0, sum["still"]), sum["moved"] / maxf(1.0, sum["alive"]) * 60.0, f0.size(), (f0.reduce(func(x, y): return x + y, 0.0) / f0.size()) if f0.size() else 0.0])
				last = sc.state
	var f: Array = sum["find"]
	print("SUMMARY map=%s diff=%s rounds=%d | att wins %d def wins %d | planted %d | %s" % [map, C.bot_diff, sum["rounds"], sum["att"], sum["def"], sum["plant"], str(sum["why"])])
	print("  defenders waiting: still %.0f%% of the time, turn %.1f deg/s while still, walked %.1f m per bot-minute | first defuser after plant: n=%d avg %.1fs" % [
		100.0 * sum["still"] / maxf(1.0, sum["alive"]), sum["turn"] / maxf(1.0, sum["still"]), sum["moved"] / maxf(1.0, sum["alive"]) * 60.0, f.size(), (f.reduce(func(x, y): return x + y, 0.0) / f.size()) if f.size() else 0.0])
	quit()
