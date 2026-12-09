extends SceneTree
## close-ups of both hands on each weapon (side, top-front, under)  -- <body> <weapons> <out prefix>
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 150, 0); w.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-25, -30, 0); l2.light_energy = 0.6; w.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.9, 0.9, 0.9); e.ambient_light_energy = 0.6; we.environment = e; w.add_child(we)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 24
	for id in a[1].split(","):
		var s := Soldier.new(); s.body = a[0]; w.add_child(s); s.setup(Color(0.22, 0.36, 0.72)); s.set_weapon(id)
		for f in 40:
			s.drive(0.0, true); await process_frame
		if OS.get_environment("NOBODY") != "":
			for mi in s.find_children("*", "MeshInstance3D", true, false):
				var m3 := mi as MeshInstance3D
				if m3.skin != null: m3.visible = false
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 0.9
		var gx: Transform3D = s.global_transform * s._gun_s
		var mid := gx * ((s._anchor("grip") + s._anchor("fore" if s._wdef.has("fore") else "grip")) * 0.5)
		var gb := gx.basis.orthonormalized()
		var shots := []
		# gun's right side, left side, from below-front, from above (camera in the gun's own frame)
		for v in [Vector3(1, 0.05, -0.25), Vector3(-1, 0.05, -0.25), Vector3(0.35, -0.6, -0.75), Vector3(-0.35, -0.6, -0.75)]:
			cam.position = mid + gb * (v.normalized() * float(OS.get_environment("CD") if OS.get_environment("CD") != "" else "0.75"))
			cam.look_at(mid, gb * Vector3(0, 1, 0) if absf(v.y) < 0.7 else gb * Vector3(0, 0, -1))
			for f in 3: await process_frame
			var im := root.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); shots.append(im)
		var W: int = shots[0].get_width(); var H: int = shots[0].get_height()
		var out := Image.create(W * 4, H, false, Image.FORMAT_RGBA8)
		for i in 4: out.blit_rect(shots[i], Rect2i(0, 0, W, H), Vector2i(W * i, 0))
		out.save_png("%s_%s.png" % [a[2], id])
		s.queue_free(); await process_frame
	quit()
