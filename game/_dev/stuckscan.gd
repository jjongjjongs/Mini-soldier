extends SceneTree
## where can a body get wedged? Scan a plan rectangle: drop the player's own collider at each spot (from each start
## height) and test whether it can move 0.4 m in any of 8 directions (walking, with a 0.3 m step-up) or jump up 0.8 m.
## -- <map id> <W> <H> <x0> <y0> <x1> <y1> <start z,z,...> [scene]
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var C = root.get_node("Controls"); C.reset(); C.sel_map = a[0]; C.team_size = 1
	change_scene_to_file(a[8] if a.size() > 8 else "res://TeamDeathmatch.tscn")
	for i in 120: await physics_frame
	var sc = current_scene; var pl: CharacterBody3D = sc.player
	var hw := float(a[1]) * 0.5; var hh := float(a[2]) * 0.5
	pl.set_physics_process(false); pl.set_process(false)
	var bad := 0; var n := 0
	var x := float(a[3])
	while x <= float(a[5]) + 0.001:
		var y := float(a[4])
		while y <= float(a[6]) + 0.001:
			for zs in a[7].split(","):
				var t := Transform3D(pl.global_transform.basis, Vector3(x - hw, float(zs), y - hh))
				if pl.test_move(t, Vector3.ZERO): continue                       # starts inside something: not a place to be
				var kc := KinematicCollision3D.new()
				if not pl.test_move(t, Vector3(0, -6, 0), kc): continue           # nothing below
				t.origin += kc.get_travel() + Vector3(0, 0.02, 0)
				n += 1
				var free := 0
				for k in 8:
					var d := Vector3(cos(k * PI / 4.0), 0, sin(k * PI / 4.0)) * 0.4
					if not pl.test_move(t, d): free += 1; continue
					var up := t; up.origin.y += 0.3
					if not pl.test_move(t, Vector3(0, 0.3, 0)) and not pl.test_move(up, d): free += 1
				if free == 0:
					var jump := not pl.test_move(t, Vector3(0, 0.8, 0))
					var out := false
					if jump:
						var up2 := t; up2.origin.y += 0.8
						for k in 8:
							if not pl.test_move(up2, Vector3(cos(k * PI / 4.0), 0, sin(k * PI / 4.0)) * 0.4): out = true
					if not out:
						bad += 1; print("STUCK plan (%.2f, %.2f) z %.2f  (start z %s, jump room %s)" % [x, y, t.origin.y, zs, jump])
			y += 0.25
		x += 0.25
	print("SCAN %s: %d resting spots, %d stuck" % [a[0], n, bad])
	quit()
