extends SceneTree
func _initialize() -> void:
	_run()
func _shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/rk_%s.png" % n)
func _run() -> void:
	await process_frame
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 150, 0); l.shadow_enabled = true; w.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-25, -30, 0); l2.light_energy = 0.55; w.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.13, 0.15, 0.18)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.85, 0.87, 0.9); we.environment = e; w.add_child(we)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 12); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.26, 0.28, 0.30); fl.material_override = fm; w.add_child(fl)
	# height ruler 1.5 m
	var rul := MeshInstance3D.new(); var rb := BoxMesh.new(); rb.size = Vector3(0.03, 1.5, 0.03); rul.mesh = rb; rul.position = Vector3(-1.0, 0.75, 0); w.add_child(rul)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 30
	var conf := [["mini", 1.0, "m4", 15.0], ["rookie_t", 1.0, "m4", 15.0], ["rookie_t", 1.0, "m4", 90.0], ["rookie_t", 1.0, "m4", 195.0], ["rookie", 1.0, "m4", 15.0]]
	var ss := []
	for i in conf.size():
		var c: Array = conf[i]
		var s := Soldier.new(); s.body = c[0]; w.add_child(s); s.setup(Color(0.22, 0.36, 0.72) if String(c[0]).begins_with("rookie") else Color(0.36, 0.42, 0.26), Color(0.60, 0.50, 0.34))
		s.set_weapon(c[2]); s.position = Vector3(i * 1.5, 0, 0); s.rotation_degrees.y = c[3]; s.scale = Vector3.ONE * c[1]
		ss.append(s)
		for f in 2: await process_frame
	for f in 50:
		for s in ss: s.drive(0.0, true)
		await process_frame
	cam.position = Vector3(3.0, 1.4, -10.5); cam.look_at(Vector3(3.0, 1.0, 0), Vector3.UP)
	await _shot("lineup")
	cam.fov = 22
	cam.position = Vector3(1.5, 1.95, -3.4); cam.look_at(Vector3(1.5, 1.7, 0), Vector3.UP)
	await _shot("face")
	cam.position = Vector3(2.2, 1.4, -3.0); cam.look_at(Vector3(1.6, 1.35, -0.3), Vector3.UP)
	await _shot("hands")
	cam.fov = 26
	cam.position = Vector3(4.5, 1.0, -4.6); cam.look_at(Vector3(4.9, 0.85, 0), Vector3.UP)
	await _shot("side_back")
	# walking
	for f in 40:
		ss[1].drive(0.5, true); await process_frame
	cam.position = Vector3(1.5, 1.3, -5.0); cam.look_at(Vector3(1.5, 1.0, 0), Vector3.UP)
	await _shot("walk")
	quit()
