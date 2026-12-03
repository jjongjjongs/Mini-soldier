extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame
	for cfg in [[0.0, 0.0], [1.0, 0.0], [0.0, 0.45], [1.0, 0.45]]:
		var w := Node3D.new(); root.add_child(w)
		var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-55, -30, 0); sun.light_energy = cfg[0]; w.add_child(sun)
		var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.3, 0.3, 0.3)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1, 1, 1); e.ambient_light_energy = cfg[1]
		we.environment = e; w.add_child(we)
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(40, 0.2, 40); mi.mesh = bm
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.56, 0.56, 0.56); mi.material_override = m; w.add_child(mi)
		var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.position = Vector3(0, 5, 0); cam.rotation_degrees = Vector3(-90, 0, 0)
		for i in 6: await process_frame
		var img := root.get_viewport().get_texture().get_image()
		print("CFG ", cfg, " -> ", img.get_pixel(img.get_width() / 2, img.get_height() / 2))
		w.queue_free(); await process_frame
	quit()
