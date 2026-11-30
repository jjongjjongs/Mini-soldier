extends SceneTree
## 철근 거한 next to a zombie and the player, from the front / side / back (in game, animated idle-walk)
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/bview_%s.png" % n)
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); C.reset(); C.sel_map = "ruins"; C.wave_mode = 10
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene
	for u in sc.find_children("*", "UpgradeShop", true, false): u.process_mode = Node.PROCESS_MODE_DISABLED; u.visible = false
	for n in sc.find_children("*", "Node", true, false):
		if n is WaveManager: n.process_mode = Node.PROCESS_MODE_DISABLED
	var pl = sc.player; pl.global_position = Vector3(-17.5, 0.3, 24); pl.process_mode = Node.PROCESS_MODE_DISABLED
	var b := BruteBoss.new(); b.player = pl; b.position = Vector3(-21, 0.3, 24); sc.add_child(b); b.set_physics_process(false)
	var z := Zombie.new(); z.player = pl; z.position = Vector3(-24.5, 0.3, 24); sc.add_child(z); z.set_physics_process(false)
	for i in 20: await process_frame
	for n in [b, z, pl]: n.rotation.y = 0.0     # all face -z
	b._body.drive(0.3, false); z._body.drive(0.0, true)
	for i in 30: await process_frame
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 40; cam.current = true
	for v in [["front", Vector3(-21, 2.2, 15.5), Vector3(-21, 1.8, 24)], ["back", Vector3(-21, 2.4, 31.5), Vector3(-21, 1.8, 24)], ["side", Vector3(-12.5, 2.0, 22), Vector3(-21, 1.6, 24)], ["q", Vector3(-26, 3.0, 18.5), Vector3(-21, 1.8, 24)]]:
		cam.global_position = v[1]; cam.look_at(v[2]); await _shot(v[0])
	quit()
