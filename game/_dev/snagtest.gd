extends SceneTree
## 걸림 찾기: the player walks straight lines (input held, real player physics) from many spots in many directions on
## several maps. A snag = it was moving at speed, then nearly stops for >= 2 frames although what it touches does not
## face the walk (a head-on wall is a real stop; a glancing wall / a corner / a small edge should let it slide).
var C
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	var maps: Array = OS.get_cmdline_user_args() if OS.get_cmdline_user_args().size() else ["quarter", "downtown", "oldtown", "harbor", "bazaar"]
	var allsn := {}
	for mp in maps:
		var zm: bool = mp in ["reststop", "school", "zcity", "lab"]
		C.reset(); C.set_zmode(zm); C.view_fp = false; C.sel_map = mp
		change_scene_to_file("res://Main.tscn" if zm else "res://Deathmatch.tscn")
		for i in 90: await process_frame
		var sc: Node = current_scene; var pl: CharacterBody3D = sc.player
		for b in sc.get("_bots") if sc.get("_bots") != null else []: (b as Node).set_physics_process(false); (b as Node).set_process(false); (b as Node3D).global_position = Vector3(0, -200, 0)
		var navs := sc.find_children("*", "NavigationRegion3D", true, false)
		var rid: RID = (navs[0] as NavigationRegion3D).get_navigation_map() if navs.size() else pl.get_world_3d().navigation_map
		var rng := RandomNumberGenerator.new(); rng.seed = 7
		var snags := []; var walks := 0; var frames := 0; var hitches := 0; var hitch_where := {}
		var b: Rect2 = sc.get("_bounds") if sc.get("_bounds") is Rect2 else Rect2(-35, -35, 70, 70)
		for w in 160:
			var p := NavigationServer3D.map_get_closest_point(rid, Vector3(rng.randf_range(b.position.x, b.end.x), 0, rng.randf_range(b.position.y, b.end.y)))
			pl.global_position = p + Vector3(0, 0.1, 0); pl.velocity = Vector3.ZERO
			pl.aim_yaw = rng.randf_range(0, 360); pl.rotation.y = deg_to_rad(pl.aim_yaw)
			pl.invuln_t = 99.0
			for zz in get_nodes_in_group("zombie"): (zz as Node3D).global_position = Vector3(0, -300, 0); (zz as Node).set_physics_process(false)
			for i in 6: await physics_frame
			var bad := not pl.is_on_floor() or Vector2(pl.global_position.x - p.x, pl.global_position.z - p.z).length() > 0.3 or absf(pl.global_position.y - p.y) > 0.6
			for i in pl.get_slide_collision_count():
				if pl.get_slide_collision(i).get_normal().y < 0.7: bad = true
			var up := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3(0, 0.3, 0), pl.global_position + Vector3(0, 2.4, 0)); up.exclude = [pl.get_rid()]; up.collision_mask = 1
			if not pl.get_world_3d().direct_space_state.intersect_ray(up).is_empty(): bad = true        # (under a roof / inside something)
			if bad: continue
			walks += 1
			var slow := 0; var prev := pl.global_position; var fast := false
			for f in 90:
				C.move = Vector2(0, -1)
				await physics_frame; frames += 1
				var hv := Vector2(pl.global_position.x - prev.x, pl.global_position.z - prev.z).length() / (1.0 / 60.0)
				prev = pl.global_position
				if f < 6: continue
				var fwd := -pl.global_basis.z; fwd.y = 0; fwd = fwd.normalized()
				var worst := 1.0; var what := ""; var at := Vector3.ZERO; var floor_only := true
				for i in pl.get_slide_collision_count():
					var c := pl.get_slide_collision(i)
					var n := c.get_normal(); var nh := Vector3(n.x, 0, n.z)
					if n.y > 0.7 or nh.length() < 0.1: continue
					floor_only = false
					var dd := nh.normalized().dot(fwd)
					if dd < worst: worst = dd; at = c.get_position(); var co := c.get_collider(); what = String((co as Node).name)
				var expect := 5.0 if floor_only else 5.0 * sqrt(maxf(0.0, 1.0 - worst * worst))
				if expect < 1.2: slow = 0; continue                            # head-on into a wall: a real stop
				if hv < expect * 0.7 and hv >= expect * 0.5:
					hitches += 1
					var cc := ""
					for i in pl.get_slide_collision_count():
						var c2 := pl.get_slide_collision(i)
						cc += "%s(n.y %.2f, h %.2f) " % [String((c2.get_collider() as Node).name), c2.get_normal().y, c2.get_position().y - pl.global_position.y]
					hitch_where[cc] = hitch_where.get(cc, 0) + 1
				if hv < expect * 0.5: slow += 1
				else: slow = 0
				if slow == 2 and snags.size() < 6 and OS.has_environment("SNAP"):
					var cam0 := root.get_viewport().get_camera_3d()
					root.get_viewport().get_texture().get_image().save_png("/tmp/sn/%s_%d.png" % [mp, snags.size()])
					print("      SHOT %s_%d at %s yaw %.0f contacts %s" % [mp, snags.size(), pl.global_position, pl.aim_yaw, range(pl.get_slide_collision_count()).map(func(i): return [pl.get_slide_collision(i).get_normal().snapped(Vector3(0.01,0.01,0.01)), (pl.get_slide_collision(i).get_position() - pl.global_position).snapped(Vector3(0.01,0.01,0.01))])])
				if slow == 2:
					var h := at.y - pl.global_position.y
					var ns := []
					for i in pl.get_slide_collision_count():
						var n2 := pl.get_slide_collision(i).get_normal()
						if n2.y < 0.7 and not ns.any(func(x): return (x as Vector3).dot(n2) > 0.95): ns.append(n2)
					var kind := "바닥만 닿음" if floor_only else ("구석(벽 2개)" if ns.size() >= 2 else ("천장" if ns[0].y < -0.3 else "벽 1개"))
					snags.append([kind, mp, pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)), "dot %.2f" % worst, what, "v %.1f/%.1f" % [hv, expect], "h %.2f" % h])
			C.move = Vector2.ZERO
		print("MAP %s: %d walks (%d frames), %d snags, %d one-frame hitches" % [mp, walks, frames, snags.size(), hitches])
		var hw := hitch_where.keys(); hw.sort_custom(func(a, b): return hitch_where[a] > hitch_where[b])
		for k in hw.slice(0, 6): print("   HITCH x%d  %s" % [hitch_where[k], k])
		var kinds := {}
		for s in snags: kinds[s[0]] = kinds.get(s[0], 0) + 1
		print("   KINDS ", kinds)
		for s in snags.slice(0, 10): print("   SNAG ", s)
		allsn[mp] = snags.size()
	print("TOTAL ", allsn)
	quit()
