extends SceneTree
## body check while moving: run (aiming) captured from back / left / front / right at a few frames.  -- <body> <out.png> [weapon]
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 150, 0); w.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-25, -30, 0); l2.light_energy = 0.6; w.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.9, 0.9, 0.9); e.ambient_light_energy = 0.6; we.environment = e; w.add_child(we)
	var s := Soldier.new(); s.body = a[0]; w.add_child(s); s.setup(Color(0.22, 0.36, 0.72)); s.set_weapon(a[2] if a.size() > 2 else "m4")
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 30
	var out := Image.create(4 * 400, 3 * 520, false, Image.FORMAT_RGBA8)
	var c := Vector3(0, 0.95, 0)
	for row in 3:
		for f in 9 + row * 7: s.drive(float(a[3]) if a.size() > 3 else 1.0, true); await process_frame
		for col in 4:
			var ang := deg_to_rad(col * 90.0)
			cam.position = c + Vector3(sin(ang), 0.1, cos(ang)) * 4.6; cam.look_at(c)
			await process_frame
			var im := root.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGBA8)
			var cx := im.get_width() / 2
			out.blit_rect(im, Rect2i(cx - 200, im.get_height() / 2 - 260, 400, 520), Vector2i(col * 400, row * 520))
	out.save_png(a[1]); quit()
