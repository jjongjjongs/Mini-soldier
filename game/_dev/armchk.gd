extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 160, 0); w.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-25, -20, 0); l2.light_energy = 0.6; w.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.12, 0.14, 0.17)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.8, 0.82, 0.86); we.environment = e; w.add_child(we)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 40
	var guns := ["rpk"]
	var ss := []
	for i in guns.size():
		var s := Soldier.new(); w.add_child(s); s.setup(Color(0.95, 0.62, 0.24)); s.set_weapon(guns[i])
		s.position = Vector3(i * 1.6, 0, 0); ss.append(s)
	var shots := [[Vector3(0.8, 2.0, 3.2), "back"], [Vector3(-1.4, 1.6, 2.0), "backleft"], [Vector3(-2.4, 1.5, 0.3), "left"]]
	for mode in [[1.0, false], [0.0, true]]:
		for f in 40:
			for s in ss: s.drive(mode[0], mode[1])
			await process_frame
		for sh in shots:
			cam.position = sh[0]; cam.look_at(Vector3(0, 1.25, 0), Vector3.UP)
			for f in 3: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/arm_%s_%s.png" % [sh[1], "run" if mode[0] > 0.5 else "aim"])
	quit()
