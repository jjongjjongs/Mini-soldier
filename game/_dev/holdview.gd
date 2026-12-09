extends SceneTree
## how a body holds a gun, upper body close-ups: front-left, right side, behind-right (the game camera), left side, top.
##   -- <body> <weapon> <out.png> [aim|ready]      (run at --resolution 560x560)
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d = Viewport.MSAA_4X
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 150, 0); w.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-25, -30, 0); l2.light_energy = 0.6; w.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.9, 0.9, 0.9); e.ambient_light_energy = 0.6; we.environment = e; w.add_child(we)
	var s := Soldier.new(); s.body = a[0]; w.add_child(s); s.setup(Color(0.22, 0.36, 0.72)); s.set_weapon(a[1])
	var aim := a.size() < 4 or a[3] != "ready"
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 26
	for f in 40:
		s.drive(0.0, aim); await process_frame
	var c := Vector3(0, 1.22, 0.1)
	var zoom := OS.get_environment("ZOOM") != ""        # ZOOM=1: the same views tight on the two hands
	if zoom:
		c = s.global_transform * s._gun_s * ((s._anchor("grip") + s._anchor("fore")) * 0.5)
		cam.fov = 14
	var views := [Vector3(-0.75, 0.25, 1.0), Vector3(1, 0.1, 0.05), Vector3(0.55, 0.35, -1.0), Vector3(-1, 0.1, 0.05), Vector3(0.02, 1, 0.3), Vector3(0, 0.05, 1)]
	var sz := root.get_viewport().get_visible_rect().size
	var out := Image.create(int(sz.x) * 3, int(sz.y) * 2, false, Image.FORMAT_RGBA8)
	for i in views.size():
		# the soldier faces +Z here (yaw_offset): view vectors are given as (right, up, front) of the soldier
		var v: Vector3 = views[i]
		cam.position = c + s.global_transform.basis * Vector3(v.x, v.y, -v.z).normalized() * (3.3 if i < 5 or zoom else 5.6)
		cam.look_at(c if i < 5 or zoom else Vector3(0, 1.05, 0))
		for f in 2: s.drive(0.0, aim); await process_frame
		var im := root.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGBA8)
		out.blit_rect(im, Rect2i(0, 0, int(sz.x), int(sz.y)), Vector2i((i % 3) * int(sz.x), (i / 3) * int(sz.y)))
	out.save_png(a[2]); quit()
