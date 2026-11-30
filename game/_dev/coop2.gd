extends SceneTree
## co-op on one machine: run twice - `-- host` and `-- client` (joins 127.0.0.1).
## host waits for the client to be ready, starts a 5-wave match on 폐허 도심; both log what they see,
## the client shoots at the nearest zombie for a while; screenshots from both sides.
var role := "host"
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/coop_%s_%s.png" % [role, n])
func _run() -> void:
	role = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "host"
	await process_frame
	var Net = root.get_node("Net"); var C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	C.view_fp = OS.get_cmdline_user_args()[0] == "client"
	C.zloadout = ["m4", "pistol", "knife"]; C.loadout = ["m4", "pistol", "knife"]
	if role == "host":
		C.sel_map = "ruins"; C.wave_mode = 5
		current_scene.add_child(CoopScreen.new())
		for i in 10: await process_frame
		Net.host_room()
		var t := 0
		while not (Net.lobby.size() >= 2 and Net.all_ready()) and t < 1800: await process_frame; t += 1
		print("HOST lobby ", Net.lobby.size(), " ready ", Net.all_ready(), " code ", Net.room_code())
		await _shot("room")
		Net.start_match()
	else:
		current_scene.add_child(CoopScreen.new())
		for i in 90: await process_frame
		Net.join("127.0.0.1")
		var t := 0
		while Net.lobby.size() < 2 and t < 900: await process_frame; t += 1
		print("CLIENT joined, lobby ", Net.lobby.size(), " me ", Net.me())
		Net.set_ready(true)
		for i in 30: await process_frame
		await _shot("room")
	var t2 := 0
	while not (current_scene and current_scene.name == "Main") and t2 < 900: await process_frame; t2 += 1
	for i in 120: await process_frame
	var sc = current_scene; var pl = sc.player
	for u in sc.find_children("*", "UpgradeShop", true, false): u.process_mode = Node.PROCESS_MODE_DISABLED; u.visible = false
	print(role.to_upper(), " in match: puppets ", Net.game.puppets.size(), " pos ", pl.global_position)
	if role == "host":
		var wm = null
		for n in sc.find_children("*", "Node", true, false):
			if n is WaveManager: wm = n
		wm._prep = 0.5
	for f in 1800:
		if not is_instance_valid(pl): print(role, " player gone at ", f); break
		C.hp = maxi(C.hp, 40); pl.invuln_t = 0.0
		if role == "client" and f > 400:
			# aim at the nearest mirrored zombie and hold fire
			var best = null; var bd := 1e9
			for z in sc.get_tree().get_nodes_in_group("zombie"):
				var d: float = z.global_position.distance_to(pl.global_position)
				if d < bd: bd = d; best = z
			if best and bd < 30.0:
				pl.face(best.global_position)
				pl.aim_pitch = -8.0 if bd < 3.0 else 0.0
				C.fire_held = true
			else: C.fire_held = false
		await physics_frame
		if role == "client" and f % 150 == 0 and f > 400:
			var cam: Camera3D = sc.cam
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_transform.basis.z * 200.0); q.collision_mask = 1; q.exclude = [pl]
			var h = pl.get_world_3d().direct_space_state.intersect_ray(q)
			var zs := []
			for z in sc.get_tree().get_nodes_in_group("zombie"): zs.append([z.get_class(), z.global_position.snapped(Vector3.ONE * 0.1)])
			print("RAY hits ", h.get("collider"), " at ", h.get("position"), " player ", pl.global_position.snapped(Vector3.ONE * 0.1), " zs ", zs.slice(0, 3))
		if f % 300 == 0:
			var nz := 0
			for z in sc.get_tree().get_nodes_in_group("zombie"): nz += 1
			print("%s t=%d wave %d left %d zombies-here %d points %d kills %d hp %d shots %d alive %s | hits sent %d recv %d" % [role.to_upper(), f / 60, C.wave, C.zombies_left, nz, C.points, C.kills, C.hp, C.shots, pl.alive, NetZombie.dbg_hits, Net.game.dbg_hits if Net.game else -1])
		if f == 900 or f == 1500: await _shot("t%d" % (f / 60))
	C.fire_held = false
	print(role.to_upper(), " DONE points ", C.points, " kills ", C.kills)
	quit()
