extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, -150, 0); l.shadow_enabled = true; w.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-30, 30, 0); l2.light_energy = 0.6; w.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.11, 0.13, 0.15)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.78, 0.8, 0.84); we.environment = e; w.add_child(we)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20, 8); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.22, 0.24, 0.26); fl.material_override = fm; w.add_child(fl)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 30
	cam.position = Vector3(3.0, 1.5, -7.6); cam.look_at(Vector3(3.0, 0.95, 0), Vector3.UP)
	var conf := [["swat", "helmet", Color(0.95, 0.62, 0.24), Color(0, 0, 0, 0), "m4", 0.0], ["mini", "helmet", Color(0.95, 0.62, 0.24), Color(0, 0, 0, 0), "m4", 0.0],
		["mini", "beret", Color(0.40, 0.50, 0.30), Color(0.30, 0.34, 0.22), "ak", 0.0], ["mini", "mask", Color(0.22, 0.27, 0.42), Color(0.10, 0.10, 0.11), "shotgun", 0.0],
		["mini", "helmet", Color(0.88, 0.90, 0.92), Color(0.80, 0.82, 0.84), "sniper", 1.0]]
	var sols := []
	for i in conf.size():
		var c: Array = conf[i]
		var s := Soldier.new(); s.body = c[0]; s.gear = c[1]; w.add_child(s); s.setup(c[2], c[3]); s.set_weapon(c[4])
		s.position = Vector3(6.0 - i * 1.5, 0, 0); s.rotation_degrees.y = 20
		sols.append([s, c[5]])
	for f in 60:
		for e2 in sols: e2[0].drive(e2[1], true)
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/mini_lineup.png")
	# side view of a running mini (joints bending)
	cam.fov = 34; cam.position = Vector3(-3.8, 1.0, 0.0); cam.look_at(Vector3(0.0, 0.95, 0), Vector3.UP)
	for e2 in sols: e2[0].visible = false
	sols[4][0].visible = true; sols[4][0].position = Vector3(0, 0, 0); sols[4][0].rotation_degrees.y = 0
	for f in 23:
		sols[4][0].drive(1.0, true); await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/mini_run1.png")
	for f in 9:
		sols[4][0].drive(1.0, true); await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/mini_run2.png")
	for e2 in sols: e2[0].visible = true
	sols[4][0].position = Vector3(0, 0, 0)
	# close-up: three minis (helmet / beret / mask), waist up
	cam.fov = 26; cam.position = Vector3(3.0, 1.45, -5.0); cam.look_at(Vector3(3.0, 1.25, 0), Vector3.UP)
	for f in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/mini_heads.png")
	quit()
