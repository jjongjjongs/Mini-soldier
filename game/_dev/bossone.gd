extends SceneTree
## each boss alone on the open crossing next to a normal zombie: front / back / 3/4 (in game, idle-walk animation)
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/bone_%s.png" % n)
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); C.reset(); C.sel_map = "ruins"; C.wave_mode = 10
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene
	for u in sc.find_children("*", "UpgradeShop", true, false): u.process_mode = Node.PROCESS_MODE_DISABLED; u.visible = false
	for n in sc.find_children("*", "Node", true, false):
		if n is WaveManager: n.process_mode = Node.PROCESS_MODE_DISABLED
	var pl = sc.player; pl.process_mode = Node.PROCESS_MODE_DISABLED; pl.global_position = Vector3(0, -30, 0); pl.visible = false
	var at := Vector3(14, 0.2, 22)
	var z := Zombie.new(); z.player = pl; z.position = at + Vector3(2.2, 0, 0); sc.add_child(z); z.set_physics_process(false)
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 42; cam.current = true
	for id in ["brute", "fire", "armor", "scream"]:
		var b: BossBase = WaveManager.make_boss(id); b.player = pl; b.position = at; sc.add_child(b); b.set_physics_process(false)
		for i in 20: await process_frame
		b.rotation.y = 0.0; z.rotation.y = 0.0
		b._body.drive(0.0, b.aim_pose); z._body.drive(0.0, true)
		for i in 40: await process_frame
		for v in [["f", Vector3(15, 2.2, 14.5), Vector3(15, 1.6, 22)], ["b", Vector3(15, 2.4, 29.5), Vector3(15, 1.6, 22)], ["q", Vector3(9.5, 2.6, 17), Vector3(14, 1.6, 22)]]:
			cam.global_position = v[1]; cam.look_at(v[2]); await _shot(id + "_" + v[0])
		b.queue_free()
	quit()
