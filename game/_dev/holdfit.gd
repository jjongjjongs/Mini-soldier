extends SceneTree
## Find how a body can hold a gun, on the REAL posed body (the same CPU-skinned collision test as clipcheck.gd):
## for each torso twist and each butt position round the right shoulder the gun is moved forward until no gun point is
## inside the body (the butt pad may touch), then the hold that needs the least arm is written to
## assets/soldier/holds.json.    --headless -s _dev/holdfit.gd -- <body> <gun> [twists] [pitch: aim|ready]
const CC := preload("res://_dev/clipcheck.gd")
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var body: String = a[0]; var gun: String = a[1]
	var twists: Array = Array((a[2] if a.size() > 2 else "40,45,50").split(","))
	var w := Node3D.new(); root.add_child(w)
	var s := Soldier.new(); s.body = body; w.add_child(s); s.setup(Color(0.2, 0.3, 0.7))
	Soldier.hold_of(body, gun)
	var start: Dictionary = (Soldier._holds_db.get(body, {}) as Dictionary).get(gun, {"twist": 45.0, "off": [0.0, 0.08, -0.15], "arm": 1.0})
	s._hold = start.duplicate(true); s.set_weapon("pistol"); s.set_weapon(gun)
	var k0 := 1.0     # arms are lengthened in the model files (tools/blender/arm_len.py), never scaled in game
	for f in 30: s.drive(0.0, true); await process_frame
	var L: float = s._len()
	var poles := [[0.8, -1.0, 0.2], [1.0, -0.3, 0.2], [1.0, 0.5, 0.1]]
	var best := {}; var best_sc := INF; var cands := []; var tried := 0; var min_n := 9999
	var maxn := int(OS.get_environment("MAXN")) if OS.get_environment("MAXN") != "" else 2     # gun points allowed inside the body (optic rim under a hood brim etc.)
	for tw in twists:
		for xi in range(-4, 3):
			for yi in range(-3, 6):          # also below shoulder height: big heads / chin guards leave no room at the top
				for pr in poles:
					var found := false
					for zi in range(0, int(OS.get_environment("ZN")) if OS.get_environment("ZN") != "" else 9):
						var h := {"twist": float(tw), "off": [xi * 0.03, yi * 0.025, -0.04 - zi * 0.03], "pole_r": pr, "pole_l": [-0.8, -1.0, 0.2], "arm": k0}
						s._hold = h
						for f in 8: s.drive(0.0, true); await process_frame     # let the arms settle on this spot before testing (2 frames tested a half-moved arm)
						var r: Array = await _inside_n(s, w, L)
						tried += 1
						min_n = mini(min_n, r[0])
						if r[0] > maxn: continue
						if not r[1]: break                     # clear but nothing behind the butt: not on the shoulder, try another spot
						# arm needed: wrist targets vs the measured arm (unscaled)
						var need := 0.0
						for sd in ["R", "L"]:
							var sh: Vector3 = s._bone_s(s._arm["UpperArm." + sd]); var reach: float = s._reach(sd)
							var c: Vector3 = s._gun_s * s._anchor("grip" if sd == "R" else "fore")
							need = maxf(need, (sh.distance_to(c) - s.hand_back) / (reach * 0.97))
						var sc := maxf(need, 1.0) + zi * 0.01 + absf(yi) * 0.004 + (0.02 if pr != poles[0] else 0.0)
						var c2 := h.duplicate(true); c2["arm"] = snappedf(maxf(need, 1.0) + 0.005, 0.01)
						cands.append([sc, c2])
						found = true
						break
					if found: break
	# the search tests each spot a few frames after the previous one (the torso twist is still easing over): check the
	# best candidates again from a settled pose, exactly like clipcheck does, and keep the first that really is clean
	cands.sort_custom(func(p, q): return p[0] < q[0])
	for c in cands.slice(0, 25):
		s._hold = {"twist": 0.0, "off": [0.0, 0.3, -0.5], "pole_r": poles[0], "pole_l": [-0.8, -1.0, 0.2], "arm": 1.0}
		for f in 20: s.drive(0.0, true); await process_frame
		s._hold = c[1]
		for f in 70: s.drive(0.0, true); await process_frame
		var r2: Array = await _inside_n(s, w, L)
		print("  verify ", c[0], " ", c[1]["twist"], " ", c[1]["off"], " -> inside ", r2[0], " seated ", r2[1])
		if r2[0] <= maxn and r2[1]: best = c[1]; break
	print("HOLDFIT %s %s tried %d (fewest points inside %d) -> %s" % [body, gun, tried, min_n, best])
	if not best.is_empty():
		var path := ProjectSettings.globalize_path("res://assets/soldier/holds.json")
		var db: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
		if not db.has(body): db[body] = {}
		db[body][gun] = best
		var f := FileAccess.open(path + "." + body + "." + gun, FileAccess.WRITE); f.store_string(JSON.stringify(best)); f.close()      # one file per body: bodies are fitted in parallel
	quit()

## [gun points inside the body, is the butt backed by the body (a point 2-6 cm behind the pad is inside it)]
func _inside_n(s: Soldier, w: Node3D, L: float) -> Array:
	var faces := PackedVector3Array()
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if s._gun.is_ancestor_of(m) or not m.visible or m.skin == null or m.mesh == null: continue
		faces.append_array(CC._skinned_faces(m))
	var shape := ConcavePolygonShape3D.new(); shape.backface_collision = true; shape.set_faces(faces)
	var sb := StaticBody3D.new(); sb.collision_layer = 1 << 19; sb.collision_mask = 0; var cs := CollisionShape3D.new(); cs.shape = shape; sb.add_child(cs); w.add_child(sb)
	var pts := PackedVector3Array()
	var gx: Transform3D = s.global_transform * s._gun_s
	var ga: Vector3 = s._anchor("grip"); var fa: Vector3 = s._anchor("fore")
	for p in _pts(s):
		if p.z > 0.5 * L - 0.03: continue          # the butt pad rests on the body
		if p.distance_to(ga) < 0.09 or p.distance_to(fa) < 0.09: continue        # inside the fists (the cuffs count as arm)
		pts.append(gx * p)
	var back := PackedVector3Array()
	var bt: Vector3 = s._anchor("butt")
	for dz in [0.02, 0.04, 0.06, 0.08]:
		for dy in [-0.03, 0.0, 0.03]: back.append(gx * (bt + Vector3(0, dy, dz)))
	await physics_frame; await physics_frame
	var space := w.get_world_3d().direct_space_state
	var seated := false
	for p in back:                                      # ray parity along two directions
		var votes := 0
		for d in [Vector3.UP, Vector3(0.3, -1, 0.2).normalized(), Vector3(1, 0.1, 0.2).normalized()]:
			var o: Vector3 = p; var hits := 0
			for k in 24:
				var q := PhysicsRayQueryParameters3D.create(o, p + d * 2.0, 1 << 19); q.hit_back_faces = true
				var h := space.intersect_ray(q)
				if h.is_empty(): break
				hits += 1; o = (h["position"] as Vector3) + d * 0.0005
			if hits % 2 == 1: votes += 1
		if votes >= 2: seated = true; break
	return [CC._inside(sb, pts, w)[0], seated]

var _gp := PackedVector3Array()
func _pts(s: Soldier) -> PackedVector3Array:          # ~600 gun points in the holder's frame (denser than Soldier._gun_pts)
	if not _gp.is_empty(): return _gp
	var inv: Transform3D = s._gun.global_transform.affine_inverse()
	for mi in s._gun.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		for si in m.mesh.get_surface_count():
			var vs: PackedVector3Array = m.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			var step := maxi(1, vs.size() / 600)
			for i in range(0, vs.size(), step): _gp.append(inv * (m.global_transform * vs[i]))
	return _gp
