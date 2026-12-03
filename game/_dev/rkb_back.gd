extends SceneTree
func _initialize() -> void:
	_run()
func _shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/rkbk_%s.png" % n)
func _run() -> void:
	await process_frame
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 150, 0); l.shadow_enabled = true; w.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-25, -30, 0); l2.light_energy = 0.5; w.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.85, 0.86, 0.88)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.85, 0.87, 0.9); e.ambient_light_energy = 0.7; we.environment = e; w.add_child(we)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 22
	var ss := []
	for i in 2:
		var s := Soldier.new(); s.body = ["rookie_b", "rookie"][i]; w.add_child(s); s.setup(Color(0.22, 0.36, 0.72)); s.set_weapon("m4")
		s.position = Vector3(i * 1.7, 0, 0); s.rotation_degrees.y = 180 + 20; ss.append(s)
	for f in 50:
		for s in ss: s.drive(0.0, false)
		await process_frame
	cam.position = Vector3(0.85, 1.2, -6.4); cam.look_at(Vector3(0.85, 1.0, 0), Vector3.UP)
	await _shot("both")
	cam.fov = 14; cam.position = Vector3(-0.2, 1.62, -2.6); cam.look_at(Vector3(0.0, 1.5, 0), Vector3.UP)
	await _shot("face")
	quit()
