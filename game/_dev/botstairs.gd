extends SceneTree
## bots on every stair piece of the map kit (제작 · 맵): one piece per map, a bot starts 5 m off on each side at ground
## level and walks to the highest navmesh spot on the piece. Prints reached / time / where it stood still.
var C
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 20: await process_frame
	var ids: Array = OS.get_cmdline_user_args() if OS.get_cmdline_user_args().size() else ["steps_04", "steps_10", "steps_16", "steps_16w", "steps_32", "stairs", "city_stairs_entrance_concrete", "container_stack", "scaffold_stairs", "bridge_stair", "footbridge", "watchtower"]
	var total := 0; var ok := 0
	for id in ids:
		var objs := [[id, 0.0, 0.0, 0.0, 0.0, 1.0, "", 1], ["sp_ffa", 20.0, 0.0, 20.0, 0.0, 1.0, "", 0], ["sp_ffa", 20.0, 0.0, 18.0, 0.0, 1.0, "", 0]]
		var mid := Workshop.save_item("map", "stair test", {"size": 50, "w": 50, "h": 50, "theme": "city", "objs": objs})
		C.reset(); C.set_zmode(false); C.view_fp = false; C.sel_map = mid
		MapEditor.test_bots = 1
		change_scene_to_file("res://Deathmatch.tscn")
		for i in 40: await process_frame
		var sc = current_scene; var pl = sc.player
		pl.set_physics_process(false); pl.global_position = Vector3(24, 0.1, 24); pl.visible = false
		if OS.has_environment("SHOT"):                       # watch it from beside the piece (third person)
			pl.visible = true; pl.global_position = Vector3(7, 0.05, 6); pl.face(Vector3(-1, 1.0, 0)); pl.invuln_t = 999.0
		var b = sc._bots[0]
		var map: RID = b.get_world_3d().navigation_map
		# the top: the highest navmesh point over the piece
		var top := Vector3(0, -1, 0)
		for x in range(-8, 9):
			for z in range(-8, 9):
				for qy in [12.0, 6.0, 3.5]:      # (under a roof too: the deck below it)
					var q := Vector3(x * 0.5, qy, z * 0.5)
					var p := NavigationServer3D.map_get_closest_point(map, q)
					var inf: Dictionary = MapKit.info(id); var sz: Array = inf.get("size", [8, 1, 8]); var of: Array = inf.get("off", [0, 0])
					var on_piece := absf(q.x - float(of[0])) < float(sz[0]) * 0.5 and absf(q.z - float(of[1])) < float(sz[2]) * 0.5
					if on_piece and Vector2(p.x - q.x, p.z - q.z).length() < 0.5 and p.y > top.y:     # (on the piece, not the nearest edge elsewhere)
						var g0 := NavigationServer3D.map_get_closest_point(map, Vector3(6, 0, 0))
						var pth := NavigationServer3D.map_get_path(map, g0, p, true)
						if pth.size() and pth[pth.size() - 1].distance_to(p) < 0.6: top = p            # (one you can walk to: not a roof)
						elif OS.has_environment("DBG") and p.y > 3.0 and x % 4 == 0 and z % 4 == 0: print("   unreachable ", p.snapped(Vector3.ONE * 0.1), " path ends ", (pth[pth.size() - 1] if pth.size() else Vector3.INF).snapped(Vector3.ONE * 0.1))
		var res := []
		for s in 4:
			var a := TAU * s / 4.0
			var st := NavigationServer3D.map_get_closest_point(map, Vector3(sin(a) * 6.0, 0.0, cos(a) * 6.0))
			b.global_position = st + Vector3(0, 0.2, 0); b.velocity = Vector3.ZERO; b.objective = top; b._target = null
			b._agent.target_position = top
			var t := 0.0; var still := 0.0; var still_at := []; var last: Vector3 = b.global_position
			while t < 14.0:
				await physics_frame; t += 1.0 / 60.0
				b._target = null
				if OS.has_environment("SHOT") and s == 0 and int(t * 60) in [90, 200, 330]:
					root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT").path_join("stair_%s_%d.png" % [id, int(t * 60)]))
				if _there(b, top): break
				if int(t * 60) % 30 == 0:
					if b.global_position.distance_to(last) < 0.3: still += 0.5
					else: still = 0.0
					if still == 1.5:
						still_at.append(b.global_position.snapped(Vector3.ONE * 0.1))
						if OS.has_environment("DBG"):
							var cols := []
							for i in b.get_slide_collision_count():
								var kc: KinematicCollision3D = b.get_slide_collision(i)
								cols.append([kc.get_normal().snapped(Vector3.ONE * 0.01), kc.get_position().snapped(Vector3.ONE * 0.01), (kc.get_collider() as Node).name])
							print("   STILL at %s vel %s floor %s next %s jump %s side %.2f cols %s" % [b.global_position.snapped(Vector3.ONE * 0.01), b.velocity.snapped(Vector3.ONE * 0.01), b.is_on_floor(), b._agent.get_next_path_position().snapped(Vector3.ONE * 0.1), not b._jump.is_empty(), b._side_t, cols])
					last = b.global_position
			if OS.has_environment("DBG") and not _there(b, top):
				var path := NavigationServer3D.map_get_path(map, b.global_position, top, true)
				print("   side %d at %s path %s end %s next %s" % [s, b.global_position.snapped(Vector3.ONE * 0.1), path.size(), (path[path.size() - 1] if path.size() else Vector3.INF).snapped(Vector3.ONE * 0.1), b._agent.get_next_path_position().snapped(Vector3.ONE * 0.1)])
				for pp in path: print("      ", pp.snapped(Vector3.ONE * 0.1))
			total += 1
			var got: bool = _there(b, top)
			if got: ok += 1
			res.append("%s %.1fs%s%s" % ["OK" if got else "FAIL", t, "" if got else " end" + str(b.global_position.snapped(Vector3.ONE * 0.1)), (" stuck@" + str(still_at)) if not still_at.is_empty() else ""])
		print("%-30s top %s | %s" % [id, top.snapped(Vector3.ONE * 0.1), " | ".join(res)])
		Workshop.remove(mid)
	print("TOTAL %d/%d reached" % [ok, total])
	quit()

## where the bot itself counts as arrived (within 1.4 m across, on the same level)
func _there(b, top: Vector3) -> bool:
	var p: Vector3 = b.global_position
	return Vector2(p.x - top.x, p.z - top.z).length() < 1.45 and absf(p.y - top.y) < 0.9
