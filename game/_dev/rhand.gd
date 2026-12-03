extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 150, 0); l.shadow_enabled = true; w.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-25, -30, 0); l2.light_energy = 0.55; w.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.5, 0.55, 0.6)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.85, 0.87, 0.9); we.environment = e; w.add_child(we)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 22
	var s := Soldier.new(); s.body = "rookie_t"; w.add_child(s); s.setup(Color(0.22, 0.36, 0.72)); s.set_weapon("m4")
	var k := 0
	for aim in [false, true]:
		for f in 40:
			s.drive(0.0, aim); await process_frame
		var hr: Vector3 = s.global_transform * s._bone_s(s._arm["Hand.R"])
		var gp: Vector3 = s.global_transform * (s._gun_s * s._anchor("grip"))
		var sh: Vector3 = s.global_transform * s._bone_s(s._arm["UpperArm.R"])
		var el: Vector3 = s.global_transform * s._bone_s(s._arm["LowerArm.R"])
		print("AIM ", aim, " shoulder ", sh, " elbow ", el, " hand ", hr, " grip ", gp, " dist hand-grip ", hr.distance_to(gp), " reach ", sh.distance_to(el) + el.distance_to(hr), " sh-grip ", sh.distance_to(gp))
		for v in [Vector3(1.4, 0.3, -0.6), Vector3(0.2, 0.2, -1.6), Vector3(1.6, 0.2, 0.6)]:
			cam.position = hr + v; cam.look_at(hr, Vector3.UP)
			for f in 4: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/rh_%d.png" % k); k += 1
	quit()
