extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 160, 0); l.shadow_enabled = true; w.add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.12, 0.14, 0.17)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.8, 0.82, 0.86); we.environment = e; w.add_child(we)
	var fl := StaticBody3D.new(); var fc := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(30, 1, 30); fc.shape = bs; fc.position.y = -0.5; fl.add_child(fc)
	var fm := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); fm.mesh = pm; fl.add_child(fm); w.add_child(fl)
	var tgt := Node3D.new(); tgt.position = Vector3(0, 0, 3); w.add_child(tgt)
	var Z = load("res://zombie.gd")
	var zs := []
	for i in 4:
		var z = Z.new(); z.player = tgt; z.position = Vector3(-3 + i * 2, 0, -3 + (i % 2) * 3.5); w.add_child(z); zs.append(z)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 45
	cam.position = Vector3(5, 3, 7); cam.look_at(Vector3(0, 1, 0), Vector3.UP)
	for f in 90: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/zt1.png"); print("POS ", zs[2].position, " ", zs[2].velocity, " ", Difficulty.v("z_spd"))
	zs[0].hit(500, true)
	zs[1].hit(5)
	for f in 20: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/zt2.png")
	quit()
