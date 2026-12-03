extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 150, 0); l.shadow_enabled = true; w.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-25, -30, 0); l2.light_energy = 0.55; w.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.13, 0.15, 0.18)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.85, 0.87, 0.9); we.environment = e; w.add_child(we)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 26
	var ss := []
	for i in 2:
		var s := Soldier.new(); s.body = ["rookie_t", "mini"][i]; w.add_child(s); s.setup(Color(0.22, 0.36, 0.72)); s.set_weapon("m4")
		s.position = Vector3(i * 1.6, 0, 0); s.rotation_degrees.y = 60; ss.append(s)
	for f in 50:
		for s in ss: s.drive(0.0, f > 25)
		await process_frame
	cam.position = Vector3(0.6, 1.5, -3.6); cam.look_at(Vector3(0.7, 1.2, 0), Vector3.UP)
	for f in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/gun_tp.png")
	cam.fov = 14
	for i in 2:
		var p: Vector3 = ss[i].global_position + Vector3(0, 1.25 if i == 1 else 1.35, 0)
		cam.position = p + Vector3(-0.9, 0.35, -1.6); cam.look_at(p, Vector3.UP)
		for f in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/hand_tp%d.png" % i)
	quit()
