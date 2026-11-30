extends SceneTree
## co-op: the client (gold tracer + firework kill effect, in memory) shoots zombies; the host counts the shots / kill
## effects it shows for the teammate, and both take screenshots while the client fires.
var role := "host"
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/cfx_%s_%s.png" % [role, n])
func _run() -> void:
	role = OS.get_cmdline_user_args()[0]
	await process_frame
	var Net = root.get_node("Net"); var C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	C.view_fp = role == "client"; C.zloadout = ["m4", "pistol", "knife"]; C.loadout = ["m4", "pistol", "knife"]
	var trs := Profile.items("tracer").map(func(it): return it["id"]); var kfs := Profile.items("killfx").map(func(it): return it["id"])
	if role == "client":
		Profile._d["equip"]["tracer"] = trs[trs.size() - 1]; Profile._d["equip"]["killfx"] = kfs[kfs.size() - 1]
		print("CLIENT wears ", Profile.equipped("tracer"), " / ", Profile.equipped("killfx"))
	if role == "host":
		Net.host_room()
		var t := 0
		while not (Net.lobby.size() >= 2 and Net.all_ready()) and t < 1800: await process_frame; t += 1
		Net.start_match()
	else:
		for i in 60: await process_frame
		Net.join("127.0.0.1")
		var t := 0
		while Net.lobby.size() < 2 and t < 900: await process_frame; t += 1
		Net.set_ready(true)
	var t2 := 0
	while not (current_scene and current_scene.name == "Main") and t2 < 900: await process_frame; t2 += 1
	for i in 90: await process_frame
	var sc = current_scene; var pl = sc.player
	for u in sc.find_children("*", "UpgradeShop", true, false): u.process_mode = Node.PROCESS_MODE_DISABLED; u.visible = false
	if role == "host":
		for n in sc.find_children("*", "Node", true, false):
			if n is WaveManager: n._prep = 0.3
		var rp = Net.game.puppets.values()[0]
		print("HOST sees teammate tracer ", rp.tracer_id, " killfx ", rp.killfx_id)
	var shots_seen := 0
	for f in (1500 if role == "client" else 1400):
		C.hp = 100; pl.invuln_t = 1.0
		if role == "client" and f > 300:
			var best = null; var bd := 1e9
			for z in sc.get_tree().get_nodes_in_group("zombie"):
				var d: float = z.global_position.distance_to(pl.global_position)
				if d < bd: bd = d; best = z
			if best and bd < 30.0: pl.face(best.global_position); pl.aim_pitch = -8.0 if bd < 3.0 else 0.0; C.fire_held = true
			else: C.fire_held = false
		if role == "host" and f > 300 and f % 20 == 0:
			# look at the teammate from behind-right so its tracers are on screen
			var rp = Net.game.puppets.values()[0]
			var cam: Camera3D = sc.cam
			cam.global_position = rp.global_position + rp.global_transform.basis.z * 3.0 + rp.global_transform.basis.x * 1.5 + Vector3(0, 2.2, 0)
			cam.look_at(rp.global_position - rp.global_transform.basis.z * 6.0 + Vector3(0, 1.0, 0))
		await physics_frame
		if f in [600, 640, 900]: await _shot("t%d" % f)
	print(role.to_upper(), " kills ", C.kills, " points ", C.points)
	quit()
