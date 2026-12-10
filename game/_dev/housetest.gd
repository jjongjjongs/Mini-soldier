extends SceneTree
## test building (map "testhouse"): real match scene, pictures + checks of the door / windows / stairs / low window.
## -- <out prefix>
var sc: Node
var cam: Camera3D
func _initialize() -> void: _run()
func W(px: float, py: float, z: float) -> Vector3: return Vector3(px - 20.0, z, py - 18.0)     # plan metres -> world
func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1
	return sc.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _shot(path: String, from: Vector3, to: Vector3, fov := 75.0) -> void:
	cam.global_position = from; cam.look_at(to); cam.fov = fov; cam.current = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png(path)
func _walk(b: Node, from: Vector3, to: Vector3, limit: float) -> Array:
	b.respawn_at(from); b.objective = to; b.post_look = Vector3.INF
	var t := 0.0; var best := 1e9; var trail := PackedVector3Array()
	while t < limit:
		await physics_frame; t += 1.0 / 60.0
		var d: float = b.global_position.distance_to(to)
		best = minf(best, d)
		if int(t * 60.0) % 30 == 0: trail.append(b.global_position)
		if d < 1.6: return [true, t, trail]
	return [false, best, trail]
func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.reset(); C.set_zmode(false); C.sel_map = "testhouse"; C.bot_diff = "vet"; C.team_size = 3
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 240: await physics_frame
	sc = current_scene
	for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	cam = Camera3D.new(); sc.add_child(cam)
	var bots: Array = sc.get("_bots")
	print("map ", C.sel_map, " bots ", bots.size(), " player at ", sc.player.global_position.snapped(Vector3.ONE * 0.1))
	# everyone but one bot out of the way
	var b: Node = bots[0]
	for o in bots:
		if o != b: o.process_mode = Node.PROCESS_MODE_DISABLED; o.global_position = Vector3(500, 50, 500)
	sc.player.process_mode = Node.PROCESS_MODE_DISABLED; sc.player.global_position = Vector3(-500, 50, 500)
	# ---- sight / bullets through the openings (physics rays, the same mask shots use)
	print("upper window south: clear ", _clear(W(21.25, 18.5, 5.0), W(21.25, 30.0, 3.6)), " | wall beside it blocked ", not _clear(W(24.5, 18.5, 5.0), W(24.5, 30.0, 3.6)))
	print("upper window west: clear ", _clear(W(13.5, 13.5, 5.0), W(4.0, 13.5, 3.6)), " | wall beside it blocked ", not _clear(W(13.5, 16.5, 5.0), W(4.0, 16.5, 3.6)))
	print("ground window north: clear ", _clear(W(17.0, 9.5, 1.6), W(17.0, 4.0, 1.4)), " | below the sill blocked ", not _clear(W(17.0, 9.5, 0.5), W(17.0, 4.0, 0.5)))
	print("low window east: clear ", _clear(W(26.5, 14.0, 1.6), W(32.0, 14.0, 1.4)), " | sill blocks at 0.5 m ", not _clear(W(26.5, 14.0, 0.5), W(32.0, 14.0, 0.5)))
	print("door: clear ", _clear(W(16.0, 18.5, 1.0), W(16.0, 24.0, 1.0)), " | floor between storeys blocked ", not _clear(W(15.0, 14.0, 1.0), W(15.0, 14.0, 5.0)))
	# ---- navigation: yard -> upstairs
	var m: RID = sc.get_world_3d().navigation_map
	var p := NavigationServer3D.map_get_path(m, W(16.0, 26.0, 0.0), W(15.0, 17.0, 3.4), true)
	print("nav path yard -> upstairs: points ", p.size(), " ends at ", (p[p.size() - 1] if p.size() else Vector3.ZERO).snapped(Vector3.ONE * 0.1), " (want ", W(15.0, 17.0, 3.4), ")")
	# ---- a bot really walks it (real bot code, real colliders)
	Engine.time_scale = 2.0
	var r: Array = await _walk(b, W(16.0, 26.0, 0.3), W(15.0, 17.0, 3.4), 40.0)
	print("bot yard -> upstairs room: ", r[0], " ", snappedf(r[1], 0.1), (" s" if r[0] else " m short"), " at y ", snappedf(b.global_position.y, 0.1))
	r = await _walk(b, W(33.0, 14.0, 0.3), W(24.0, 14.0, 0.0), 30.0)
	var near_win := 1e9
	for q in r[2]: near_win = minf(near_win, Vector2(q.x - W(27.75, 14.0, 0).x, q.z - W(27.75, 14.0, 0).z).length())
	var tr := ""
	for q in r[2]: tr += "(%.1f,%.1f,%.1f) " % [q.x + 20.0, q.z + 18.0, q.y]
	print("  trail (plan x, y, height): ", tr)
	print("bot outside east -> inside by the low window: ", r[0], " ", snappedf(r[1], 0.1), (" s" if r[0] else " m short"), " | passed ", snappedf(near_win, 0.1), " m from the low window")
	Engine.time_scale = 1.0
	b.process_mode = Node.PROCESS_MODE_DISABLED; b.global_position = Vector3(500, 50, -500)
	# ---- pictures
	await _shot(out + "_1_front.png", W(24.0, 31.0, 4.5), W(18.0, 19.0, 2.5))
	await _shot(out + "_2_ground.png", W(13.2, 18.8, 1.5), W(22.0, 11.0, 1.4), 85.0)
	await _shot(out + "_3_stairs.png", W(16.3, 9.6, 1.5), W(23.0, 9.25, 2.4), 75.0)
	await _shot(out + "_4_upstairs.png", W(26.6, 12.5, 4.9), W(17.0, 16.5, 4.5), 85.0)
	await _shot(out + "_5_window_out.png", W(21.25, 19.0, 5.15), W(21.25, 27.5, 0.6), 75.0)
	await _shot(out + "_6_window_up.png", W(21.0, 28.0, 1.4), W(21.25, 19.6, 5.0), 60.0)
	await _shot(out + "_7_lowwin.png", W(33.0, 16.5, 1.5), W(27.0, 14.0, 1.4), 70.0)
	quit()
