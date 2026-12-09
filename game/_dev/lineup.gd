extends SceneTree
## the five classes side by side in a real map (Training), rifles up, seen from behind-left and front.  -- <suffix e.g. _tripo or ""> <out.png>
func _initialize() -> void: _run()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	var C = root.get_node("Controls"); C.reset(); C.view_fp = false
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var sc = current_scene; sc.player.visible = false
	for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	var base: Vector3 = sc.player.global_position
	var guns := ["m4", "mp5", "ak", "sniper", "rpk"]
	var ss := []
	for i in 5:
		var s := Soldier.new(); s.body = Soldier.CLASSES[i] + a[0]; sc.add_child(s); s.setup(Color(0.22, 0.36, 0.72)); s.set_weapon(guns[i])
		s.scale = Vector3.ONE * Soldier.WORLD
		s.global_position = base + Vector3((i - 2) * 1.25, 0, -3.0); ss.append(s)
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 45; cam.current = true
	var imgs := []
	for v in [Vector3(0, 1.6, 2.2), Vector3(0, 1.4, -8.2)]:
		cam.global_position = base + v; cam.look_at(base + Vector3(0, 0.75, -3.0))
		for s in ss: s.rotation.y = 0.0 if v.z > 0 else PI
		for f in 40:
			for s in ss: s.drive(0.0, true)
			await process_frame
		var im := root.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); imgs.append(im)
	var w: int = imgs[0].get_width(); var h: int = imgs[0].get_height()
	var out := Image.create(w, h * 2, false, Image.FORMAT_RGBA8)
	out.blit_rect(imgs[1], Rect2i(0, 0, w, h), Vector2i(0, 0)); out.blit_rect(imgs[0], Rect2i(0, 0, w, h), Vector2i(0, h))
	out.save_png(a[1]); quit()
