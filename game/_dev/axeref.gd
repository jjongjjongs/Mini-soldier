extends SceneTree
## fire axe swing review, the real game path: first person in a zombie match on the bridge (the game's own view
## model) -> /tmp/axeref/fp_<s*100>.png, then third person on the rig from behind / the side / the front ->
## /tmp/axeref/tp_<view>_<nn>.png.   args: body (default: the equipped one) [weapon: axe / machete]
func _initialize() -> void: _run()
func C(): return root.get_node("Controls")
func _run() -> void:
	await process_frame
	root.size = Vector2i(1600, 738)
	DirAccess.make_dir_recursive_absolute("/tmp/axeref")
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: Profile.equip("body_" + args[0])
	C().reset(); C().sel_map = "bridge"; C().wave_mode = 5; C().view_fp = true
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	for n in sc.find_children("*", "WaveManager", true, false): n.process_mode = Node.PROCESS_MODE_DISABLED
	for u in sc.find_children("*", "UpgradeShop", true, false): u.visible = false; u.process_mode = Node.PROCESS_MODE_DISABLED
	for z in sc.get_tree().get_nodes_in_group("zombie"): z.queue_free()
	pl.set_physics_process(false)
	pl.global_position = Vector3(-2, 0.25, 17); pl.aim_yaw = 0.0; pl.aim_pitch = -3.0; pl.rotation.y = 0.0
	C().loadout = ["m4", "pistol", args[1] if args.size() > 1 else "axe"]; pl._equip(2, true)
	for f in 30: pl.invuln_t = 99.0; await process_frame
	for sv in [0.0, 0.1, 0.22, 0.3, 0.36, 0.45, 0.56, 0.75]:
		for f in 2:
			pl._soldier._kick = 1.0 - sv if sv > 0.0 else 0.0
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/axeref/fp_%02d.png" % int(sv * 100))
	C().view_fp = false; C().loadout = ["m4", "pistol", "knife"]
	# third person: the rig alone, on a plain floor
	sc.queue_free(); await process_frame; await process_frame
	var w := Node3D.new(); root.add_child(w)
	root.size = Vector2i(720, 720)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(8, 8); fl.mesh = pm; w.add_child(fl)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-45, 150, 0); l.shadow_enabled = true; w.add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.78, 0.8, 0.84)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.9, 0.9, 0.9); e.ambient_light_energy = 0.6; we.environment = e; w.add_child(we)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 40
	var s := Soldier.new(); s.body = args[0] if args.size() > 0 else Profile.equipped("body").substr(5); w.add_child(s); s.setup(Color(0.22, 0.36, 0.72))
	s.scale = Vector3.ONE * Soldier.WORLD; s.set_weapon(args[1] if args.size() > 1 else "axe")
	for f in 10: s.drive(0.0, true); await process_frame
	cam.current = true
	var views := {"back": [Vector3(0.55, 1.75, 2.6), Vector3(0.0, 0.9, -1.0)], "side": [Vector3(3.2, 1.1, -0.3), Vector3(0, 0.75, -0.3)], "front": [Vector3(-0.9, 1.3, -3.0), Vector3(0, 0.8, 0)]}
	for vk in views:
		var v: Array = views[vk]
		cam.position = v[0]; cam.look_at(v[1], Vector3.UP)
		for i in 16:
			var t := float(i) / 16.0
			s._kick = (1.0 - t if t > 0.0 else 0.0) + 1.0 / 30.0 / 0.7 * 2.0
			s.drive(0.0, true)
			await process_frame; await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/axeref/tp_%s_%02d.png" % [vk, i])
	print("AXEREF done")
	quit()
