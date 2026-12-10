extends SceneTree
## a remade bomb map, bots only: do the bots use the houses, the upper floors, the low windows and the tunnel?
## -- <map id> <spec.json> <rounds> [diff]   spec: {"W","H","zones": {name: [x0,y0,x1,y1]}, "vaults": {name: [x, y]}}
func _initialize() -> void: _run()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var sp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1]))
	var hw := float(sp["W"]) * 0.5; var hh := float(sp["H"]) * 0.5
	var want := int(a[2]) if a.size() > 2 else 6
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = a[0]; C.bot_diff = a[3] if a.size() > 3 else "vet"; C.team_size = 5
	Engine.time_scale = 4.0
	var secs := {}; var rounds := {}; var n := 0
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
					var p := Vector2(b.global_position.x + hw, b.global_position.z + hh); var h: float = b.global_position.y
					var side := "att" if b.team == sc.att_team else "def"
					var where := []
					if h < -1.0: where.append("tunnel")
					for k in sp["zones"]:
						var r: Array = sp["zones"][k]
						if p.x > r[0] and p.x < r[2] and p.y > r[1] and p.y < r[3]: where.append(k + (" 2F" if h > 2.5 else " 1F"))
					for k in sp.get("vaults", {}):
						if p.distance_to(Vector2(sp["vaults"][k][0], sp["vaults"][k][1])) < 0.7: where.append(k)
					for w in where:
						var key: String = side + " " + w
						secs[key] = secs.get(key, 0.0) + 4.0 / 60.0; seen[key] = true
			if sc.state != last:
				if last == "live":
					n += 1
					for k in seen: rounds[k] = rounds.get(k, 0) + 1
					seen = {}
				last = sc.state
	var keys := secs.keys(); keys.sort()
	print("USE ", a[0], " over ", n, " rounds")
	for k in keys: print("  ", k, ": ", snappedf(secs[k], 0.1), " s, in ", rounds.get(k, 0), " of ", n, " rounds")
	quit()
