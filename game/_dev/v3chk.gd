extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	var k := 0
	for mp in ["downtown", "bazaar", "cell", "harbor"]:
		C.sel_map = mp; C.reset(); C.view_fp = false
		change_scene_to_file("res://TeamDeathmatch.tscn")
		for i in 60: await process_frame
		var sc = current_scene
		var map := root.get_world_3d().navigation_map
		var r: Array = sc._red_spawns; var b: Array = sc._blue_spawns
		var path := NavigationServer3D.map_get_path(map, r[0], b[0], true)
		var plen := 0.0
		for i in range(1, path.size()): plen += path[i].distance_to(path[i - 1])
		print("V3 ", mp, " red ", r.size(), " blue ", b.size(), " path pts ", path.size(), " len ", snappedf(plen, 0.1), " end ", path[path.size() - 1].distance_to(b[0]) if path.size() else -1)
		for l in sc.find_children("*", "CanvasLayer", true, false): l.visible = false
		sc.set_process(false)
		var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 55; cam.current = true
		cam.position = Vector3(0, 52, 40); cam.look_at(Vector3(0, 0, 2), Vector3.UP)
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/v3_%d.png" % k)
		cam.position = Vector3(-24, 2.2, -2); cam.look_at(Vector3(0, 1.8, 0), Vector3.UP)
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/v3e_%d.png" % k); k += 1
	quit()
