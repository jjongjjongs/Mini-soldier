extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 160, 0); l.shadow_enabled = true; w.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-25, -20, 0); l2.light_energy = 0.55; w.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.12, 0.14, 0.17)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.8, 0.82, 0.86); we.environment = e; w.add_child(we)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(24, 10); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.24, 0.26, 0.28); fl.material_override = fm; w.add_child(fl)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 28
	cam.position = Vector3(4.0, 1.5, -9.0); cam.look_at(Vector3(4.0, 1.05, 0), Vector3.UP)
	var conf := [["mini", "helmet", Color(0.95, 0.62, 0.24), "m4"], ["mini_v3", "helmet", Color(0.95, 0.62, 0.24), "m4"], ["mini_v3", "beret", Color(0.40, 0.50, 0.30), "ak"],
		["mini_v3", "mask", Color(0.55, 0.58, 0.62), "shotgun"], ["mini_swat", "helmet", Color(0.18, 0.22, 0.32), "mp5"], ["mini_zombie", "helmet", Color(0.8, 0.3, 0.3), ""]]
	for i in conf.size():
		var c: Array = conf[i]
		var s := Soldier.new(); s.body = c[0]; s.gear = c[1]; w.add_child(s); s.setup(c[2])
		s.set_weapon(c[3] if c[3] != "" else "pistol")
		s.position = Vector3(8.2 - i * 1.6, 0, 0); s.rotation_degrees.y = 15
		if c[3] == "" and s._wmodel: s._wmodel.visible = false      # zombie: empty reaching hands
		for f in 2: await process_frame
	for f in 60:
		for s in w.get_children():
			if s is Soldier: s.drive(0.0, true)
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/m3_lineup.png")
	cam.fov = 24; cam.position = Vector3(3.7, 1.75, -4.4); cam.look_at(Vector3(3.7, 1.55, 0), Vector3.UP)
	for f in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/m3_close1.png")
	cam.position = Vector3(0.6, 1.7, -4.4); cam.look_at(Vector3(0.6, 1.5, 0), Vector3.UP)
	for f in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/m3_close2.png")
	cam.position = Vector3(1.0, 1.15, -6.6); cam.look_at(Vector3(1.0, 1.0, 0), Vector3.UP)
	for f in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/m3_full.png")
	for s in w.get_children():
		if s is Soldier: s.rotation_degrees.y = 160
	for f in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/m3_back.png")
	quit()
