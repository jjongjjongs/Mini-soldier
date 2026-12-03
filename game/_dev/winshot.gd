extends SceneTree
func _initialize() -> void:
	_run()
func _shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/win_%s.png" % n)
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	var shots := {"downtown": [[Vector3(0, 2, 0), Vector3(10, 4, 4)]], "quarter": [[Vector3(0, 2, 0), Vector3(8, 5, 6)]]}
	for mp in ["downtown", "quarter", "bazaar"]:
		C.sel_map = mp; C.reset(); C.view_fp = false
		change_scene_to_file("res://TeamDeathmatch.tscn" if mp != "quarter" else "res://BombMode.tscn")
		for i in 60: await process_frame
		var sc = current_scene
		for l in sc.find_children("*", "CanvasLayer", true, false): l.visible = false
		sc.set_process(false)
		var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 55; cam.current = true
		# find a wall with windows: look around from spawn
		var pl = sc.player
		var base: Vector3 = pl.global_position
		var k := 0
		for yaw in [0, 90, 180, 270]:
			cam.global_position = base + Vector3(0, 2.2, 0)
			cam.rotation_degrees = Vector3(12, yaw, 0)
			await _shot("%s_%d" % [mp, k]); k += 1
	quit()
