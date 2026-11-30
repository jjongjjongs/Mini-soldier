extends SceneTree
## all four bosses + a zombie + the player in a line on the 폐허 도심 plaza (in game, idle-walk animation): front / back / 3/4
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/bline_%s.png" % n)
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); C.reset(); C.sel_map = "ruins"; C.wave_mode = 10
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene
	for u in sc.find_children("*", "UpgradeShop", true, false): u.process_mode = Node.PROCESS_MODE_DISABLED; u.visible = false
	for n in sc.find_children("*", "Node", true, false):
		if n is WaveManager: n.process_mode = Node.PROCESS_MODE_DISABLED
	var pl = sc.player; pl.process_mode = Node.PROCESS_MODE_DISABLED
	var xs := [-31.0, -27.0, -23.0, -19.0, -15.5, -13.0]
	var ids := ["brute", "fire", "armor", "scream"]
	var all := []
	for i in 4:
		var b: BossBase = WaveManager.make_boss(ids[i]); b.player = pl; b.position = Vector3(xs[i], 0.3, 25.0); sc.add_child(b); b.set_physics_process(false); all.append(b)
	var z := Zombie.new(); z.player = pl; z.position = Vector3(xs[4], 0.3, 25.0); sc.add_child(z); z.set_physics_process(false); all.append(z)
	pl.global_position = Vector3(xs[5], 0.3, 25.0); all.append(pl)
	for i in 20: await process_frame
	for n in all: n.rotation.y = 0.0
	for b in all.slice(0, 4): b._body.drive(0.25, b.aim_pose)
	z._body.drive(0.0, true)
	for i in 40: await process_frame
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 50; cam.current = true
	for v in [["front", Vector3(-22, 2.4, 15.5), Vector3(-22, 1.7, 25)], ["back", Vector3(-22, 2.6, 33.0), Vector3(-22, 1.7, 25)], ["q", Vector3(-34, 3.0, 18.0), Vector3(-22, 1.5, 25)]]:
		cam.global_position = v[1]; cam.look_at(v[2]); await _shot(v[0])
	quit()
