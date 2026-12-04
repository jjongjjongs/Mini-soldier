extends SceneTree
## smoke can: frames 0.2 .. 6 s after it pops, from 8 m (training range) -> /tmp/nw/sm_<t>.png
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	root.size = Vector2i(1000, 560)
	var C = root.get_node("Controls"); C.reset(); C.view_fp = false
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var sc = current_scene
	for l in sc.find_children("*", "CanvasLayer", true, false): l.visible = false
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 60
	cam.global_position = Vector3(0, 1.7, 10.0); cam.look_at(Vector3(0, 1.0, 2.0)); cam.current = true
	var g := Grenade.spawn(sc, Vector3(0, 0.3, 2.0), Vector3.ZERO, null, "smoke")
	var t0 := -1.0; var shots := [0.1, 0.3, 0.6, 1.0, 2.0, 4.0]
	var t := 0.0
	while not shots.is_empty() and t < 12.0:
		await physics_frame; t += 1.0 / 60.0
		if t0 < 0.0 and not is_instance_valid(g): t0 = t
		if t0 >= 0.0 and t - t0 >= shots[0]:
			root.get_viewport().get_texture().get_image().save_png("/tmp/nw/sm_%02d.png" % int(shots[0] * 10)); shots.pop_front()
	quit()
