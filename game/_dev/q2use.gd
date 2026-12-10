extends SceneTree
## quarter remake, bots only: do the bots use the houses, the upper floors, the low windows and the underpass?
## -- <rounds> [diff]   prints bot-seconds per place and how many rounds saw at least one bot there
const Z := {"apt": [34, 32, 46, 54], "market": [66, 38, 92, 64], "watch": [46, 14, 58, 24]}
const VAULT := {"apt window": Vector2(38.5, 53.75), "market window": Vector2(91.75, 54)}
func _initialize() -> void: _run()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var want := int(a[0]) if a.size() > 0 else 6
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "quarter"; C.bot_diff = a[1] if a.size() > 1 else "vet"; C.team_size = 5
	Engine.time_scale = 4.0
	var secs := {}; var rounds := {}; var n := 0; var total := 0.0
	while n < want:
		change_scene_to_file("res://BombMode.tscn")
		paused = false
		for i in 20: await process_frame
		var sc = current_scene
		var last := ""; var seen := {}
		while sc.state != "over" and n < want:
			await physics_frame
			if sc.state == "live" and sc.player.alive:
				sc.player.invuln_t = 0.0; sc.player.hit(999, false, null)
			if sc.state == "live":
				for b in sc.bots:
					if not b.alive: continue
					total += 1.0 / 60.0
					var p := Vector2(b.global_position.x + 56.0, b.global_position.z + 50.0); var h: float = b.global_position.y
					var side := "att" if b.team == sc.att_team else "def"
					var where := []
					if h < -1.0: where.append("underpass")
					for k in Z:
						var r: Array = Z[k]
						if p.x > r[0] and p.x < r[2] and p.y > r[1] and p.y < r[3]: where.append(k + (" 2F" if h > 2.5 else " 1F"))
					for k in VAULT:
						if p.distance_to(VAULT[k]) < 0.7: where.append(k)
					for w in where:
						var key: String = side + " " + w
						secs[key] = secs.get(key, 0.0) + 1.0 / 60.0; seen[key] = true
			if sc.state != last:
				if last == "live":
					n += 1
					for k in seen: rounds[k] = rounds.get(k, 0) + 1
					seen = {}
					print("round ", n, " done")
				last = sc.state
	var keys := secs.keys(); keys.sort()
	print("USE over ", n, " rounds, ", snappedf(total, 1.0), " bot-seconds alive")
	for k in keys: print("  ", k, ": ", snappedf(secs[k], 0.1), " s, in ", rounds.get(k, 0), " of ", n, " rounds")
	quit()
