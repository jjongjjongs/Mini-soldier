extends SceneTree
## 시안: 전기톱 close-ups. /tmp/zfx/saw_<n>.png : a 3/4 front-left view (TP), a side view, first person.
func _initialize() -> void: _run()
var sc; var pl; var nav: RID
func C(): return root.get_node("Controls")
func _frames(n: int, each := Callable()) -> void:
	for i in n:
		pl.invuln_t = 99.0; C().prep_left = -1.0
		if each.is_valid(): each.call(i)
		await process_frame
func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/zfx/saw_%s.png" % name); print("SHOT ", name)
func _run() -> void:
	await process_frame
	root.size = Vector2i(2000, 923)
	DirAccess.make_dir_recursive_absolute("/tmp/zfx")
	var fp := OS.get_environment("FP") == "1"
	Profile._load(); Profile._d["equip"]["finish"] = "fin_none"; Profile._d["equip"]["wfx"] = "wfx_none"; Profile._d["equip"]["cfx"] = "cfx_none"; Profile._d["equip"]["trail"] = "trail_none"
	C().reset(); C().sel_map = "bridge"; C().wave_mode = 5; C().view_fp = fp
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	sc = current_scene; pl = sc.player; nav = sc.get_world_3d().navigation_map
	for n in sc.find_children("*", "WaveManager", true, false): n.process_mode = Node.PROCESS_MODE_DISABLED
	for u in sc.find_children("*", "UpgradeShop", true, false): u.visible = false; u.process_mode = Node.PROCESS_MODE_DISABLED
	for z in sc.get_tree().get_nodes_in_group("zombie"): z.queue_free()
	pl.set_physics_process(false)
	pl.global_position = Vector3(float(OS.get_environment("PX")) if OS.has_environment("PX") else -2.0, 0.25, float(OS.get_environment("PZ")) if OS.has_environment("PZ") else 17.0); pl.aim_yaw = 0.0; pl.aim_pitch = -4.0; pl.rotation.y = 0.0
	C().loadout = ["m4", "pistol", "chainsaw"]; pl._equip(2, true)
	await _frames(3)
	var gm: Node3D = pl._soldier._wmodel
	if fp:
		var vm = sc.get_viewport().get_camera_3d().get_node_or_null("ViewModel")
		if vm: gm = vm._gun
	var chain := ZFx.saw_chain(gm)
	print("weapon ", pl._soldier.weapon if "weapon" in pl._soldier else "?", " model ", pl._soldier._wmodel)
	await _frames(15)
	var z := Zombie.new(); z.player = pl; sc.add_child(z)
	z.global_position = NavigationServer3D.map_get_closest_point(nav, pl.global_position + Vector3(0.15, 0, -(float(OS.get_environment("ZD")) if OS.has_environment("ZD") else 0.95))) + Vector3(0, 0.05, 0)
	z.set_physics_process(false); z.look_at(Vector3(pl.global_position.x, z.global_position.y, pl.global_position.z), Vector3.UP)
	var tip := func() -> Vector3:
		var g: Node3D = pl._soldier._gun if not fp else pl._muzzle
		return pl._muzzle.global_position
	var bite := func(i):
		pl._soldier.drive(0.0, true); pl._soldier._kick = 1.0 if i % 2 == 0 else 0.4
		chain.transparency = randf_range(0.0, 0.5)
		if i % 2 == 0 and not OS.has_environment("NOFX"): ZFx.saw_bite(sc, (z.global_position + Vector3(0, 0.7, 0.28)) if fp else gm.global_transform * Vector3(0.47, 0, 0), Vector3(0, 0, -1))
		if i % 4 == 0 and not OS.has_environment("NOFX"): ZFx.saw_smoke(sc, pl.global_position + Vector3(0.2, 1.0, -0.2))
	if fp:
		await _frames(20, bite); await _shot("fp"); quit(); return
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 50.0; cam.current = true
	for v in [["front_left", Vector3(-1.9, 1.5, -1.6)], ["side", Vector3(2.2, 1.2, -0.6)], ["behind", Vector3(0.6, 1.7, 2.2)]]:
		cam.global_position = pl.global_position + v[1]
		cam.look_at(pl.global_position + Vector3(0.1, 0.85, -0.7), Vector3.UP)
		await _frames(20, bite); await _shot(v[0])
	quit()
