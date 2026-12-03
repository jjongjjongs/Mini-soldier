extends SceneTree
## all bosses + a zombie in a row, in game (merged crowd mesh + capsule shadow): /tmp/zp/bosses.png
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); C.reset(); C.sel_map = "ruins"; C.wave_mode = 10
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene
	for u in sc.find_children("*", "UpgradeShop", true, false): u.process_mode = Node.PROCESS_MODE_DISABLED; u.visible = false
	for n in sc.find_children("*", "Node", true, false):
		if n is WaveManager: n.process_mode = Node.PROCESS_MODE_DISABLED
	var pl = sc.player; pl.global_position = Vector3(-17.5, 0.3, 34); pl.process_mode = Node.PROCESS_MODE_DISABLED
	var x := -28.0; var all := []
	for id in ["brute", "fire", "armor", "scream"]:
		var b = WaveManager.make_boss(id); b.player = pl; b.position = Vector3(x, 0.3, 24); sc.add_child(b); b.set_physics_process(false); all.append(b); x += 3.6
	var z := Zombie.new(); z.player = pl; z.position = Vector3(x, 0.3, 24); sc.add_child(z); z.set_physics_process(false); all.append(z)
	for i in 20: await process_frame
	for n in all: n.rotation.y = 0.0; n._body.drive(0.3, true)
	for i in 30: await process_frame
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 50; cam.current = true
	cam.global_position = Vector3(-21, 2.6, 14.5); cam.look_at(Vector3(-21, 1.5, 24))
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/zp/bosses_%s.png" % OS.get_environment("TAG"))
	quit()
