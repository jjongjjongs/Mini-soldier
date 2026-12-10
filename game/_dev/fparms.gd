extends SceneTree
## the first-person arm mesh on its own (Soldier.arms_only), from 4 sides: cut edges / material borders up close
## -- <body> <out.png>
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.35, 0.4, 0.5); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1, 1, 1); env.environment.ambient_light_energy = 0.7; w.add_child(env)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 30, 0); w.add_child(l)
	var s := Soldier.new(); s.cosmetic = true; s.body = a[0]
	w.add_child(s); s.setup(Color(0.9, 0.3, 0.2))
	if OS.get_environment("FULL") != "1": s.arms_only()
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 30
	var sheet := Image.create(1600, 900, false, Image.FORMAT_RGBA8); var k := 0
	if OS.get_environment('REST') == '1':
		for sk in s.find_children('*', 'Skeleton3D', true, false): (sk as Skeleton3D).reset_bone_poses()
		s.set_process(false); s.set_physics_process(false)
	for v in ([Vector3(0.55, 1.21, 0.7), Vector3(0.55, 1.21, -0.7), Vector3(0.55, 1.9, 0.0), Vector3(0.1, 1.3, 0.5)] if OS.get_environment('REST') == '1' else [Vector3(0, 1.0, 2.2), Vector3(0, 1.0, -2.2), Vector3(1.2, 1.6, 0.9), Vector3(-0.2, 0.6, 1.2)]):
		cam.position = v
		if OS.get_environment('REST') == '1': cam.look_at(Vector3(0.55, 1.21, 0.001), Vector3.UP if k != 2 else Vector3.FORWARD)
		else: cam.look_at(Vector3(0.0 if k < 2 else 0.3, 1.0 if k < 2 else 0.95, 0))
		if k >= 2 and OS.get_environment('REST') != '1': cam.fov = 18
		for i in 6: await process_frame
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); im.resize(800, 450)
		sheet.blit_rect(im, Rect2i(0, 0, 800, 450), Vector2i((k % 2) * 800, (k / 2) * 450)); k += 1
	sheet.save_png(a[1]); quit()
