extends SceneTree
## the real player walking into things: from every spot of a plan rectangle (0.5 m grid, each start height), standing and
## crouched, walk 1 s in each of 8 directions; wherever it ends, try to get away (8 directions, jump, stand up).
## A place it cannot leave is printed.   -- <map id> <W> <H> <x0> <y0> <x1> <y1> <start z,z,...> [scene]
func _initialize() -> void: _run()
var pl: CharacterBody3D; var C
func _walk(yaw: float, frames: int, jump := false) -> void:
	pl.aim_yaw = yaw; C.move = Vector2(0, -1)
	if jump: C._jump = true
	for i in frames: await physics_frame
	C.move = Vector2.ZERO
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	C = root.get_node("Controls"); C.reset(); C.sel_map = a[0]; C.team_size = 1
	change_scene_to_file(a[8] if a.size() > 8 else "res://TeamDeathmatch.tscn")
	for i in 120: await physics_frame
	var sc = current_scene; pl = sc.player
	for b in sc.get_tree().get_nodes_in_group("bots"): b.queue_free()
	var hw := float(a[1]) * 0.5; var hh := float(a[2]) * 0.5
	var bad := {}; var n := 0
	var x := float(a[3])
	while x <= float(a[5]) + 0.001:
		var y := float(a[4])
		while y <= float(a[6]) + 0.001:
			for zs in a[7].split(","):
				for cr in [false, true]:
					for k in 8:
						pl._set_crouch(false)
						var t := Transform3D(pl.global_transform.basis, Vector3(x - hw, float(zs), y - hh))
						if pl.test_move(t, Vector3.ZERO): continue
						pl.global_position = t.origin; pl.velocity = Vector3.ZERO; pl.invuln_t = 99.0
						for i in 25: await physics_frame
						pl._set_crouch(cr)
						await _walk(k * 45.0, 60)
						n += 1
						# stuck? try to leave
						var p0 := pl.global_position; var best := 0.0
						for e in 8:
							await _walk(e * 45.0, 30)
							best = maxf(best, pl.global_position.distance_to(p0))
							if best > 0.6: break
						if best <= 0.6:
							pl._set_crouch(false)
							for e in 8:
								await _walk(e * 45.0, 40, true)
								best = maxf(best, pl.global_position.distance_to(p0))
								if best > 0.6: break
						if best <= 0.6:
							var key := "%.1f,%.1f,%.1f" % [p0.x + hw, p0.z + hh, p0.y]
							if not bad.has(key):
								bad[key] = true
								print("STUCK at plan (%.2f, %.2f) z %.2f - came from (%.1f, %.1f) z %s heading %d crouch %s, moved %.2f" % [p0.x + hw, p0.z + hh, p0.y, x, y, zs, k * 45, cr, best])
			y += 0.5
		x += 0.5
	print("WALK %s: %d walks, %d stuck places" % [a[0], n, bad.size()])
	quit()
