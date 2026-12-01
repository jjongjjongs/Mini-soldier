extends SceneTree
## 캐릭터 크기 시안: the same soldier at 100 / 90 / 85 / 80 % next to a door (2.4 m frame), a crate (1.2 m),
## a container (2.6 m) and a 1.0 m deck - side view; then the third-person view at 100 % and 85 %
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var objs := [["door_steel", 0.0, 0.0, -1.5, 0.0], ["crate", 5.0, 0.0, -1.0, 0.0], ["container", 10.0, 0.0, -1.6, 0.0], ["deck_10", -6.0, 0.0, -1.6, 0.0]]
	var o2 := []
	for o in objs: o2.append([o[0], o[1], o[2], o[3], o[4], 1.0, "", 1])
	o2.append(["sp_ffa", 0, 0, 12, 0, 1.0, "", 0]); o2.append(["sp_ffa", 0, 0, 16, 0, 1.0, "", 0])
	var id := Workshop.save_item("map", "크기 시안", {"size": 40, "w": 40, "h": 40, "theme": "city", "objs": o2})
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	pl.global_position = Vector3(0, 0.1, 30)
	var xs := [-1.6, 1.6, 3.4, 7.0]
	var ks := [1.0, 0.9, 0.85, 0.8]
	var hs := []
	for i in 4:
		var s := Soldier.new(); sc.add_child(s); s.cosmetic = true; s.body = "rookie"; s.setup(Profile.suit_color(), Profile.kit_color())
		s.global_position = Vector3(xs[i], 0, 0.3); s.scale = Vector3.ONE * ks[i]; s.rotation.y = PI
		var lb := Label3D.new(); lb.text = "%d%%" % int(ks[i] * 100); lb.font_size = 72; lb.pixel_size = 0.006; lb.outline_size = 14
		lb.modulate = Color(1, 0.6, 0.2); sc.add_child(lb); lb.global_position = Vector3(xs[i], 2.6, 0.6)
	for i in 10: await process_frame
	for c in sc.get_children():
		if c is Soldier:
			var top := 0.0
			for mi in c.find_children("*", "MeshInstance3D", true, false):
				var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
				top = maxf(top, b.end.y)
			hs.append(snappedf(top, 0.01))
	print("SOLDIER heights (top of the model) ", hs)
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 34
	cam.look_at_from_position(Vector3(3.0, 1.6, 12.0), Vector3(3.0, 1.1, -0.5)); cam.current = true
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/size_side.png")
	cam.current = false; cam.queue_free()
	for c in sc.get_children(): if c is Soldier or c is Label3D: c.queue_free()
	# third person, 100 % then 85 % (the model and the camera height together)
	for k in [1.0, 0.85]:
		pl.global_position = Vector3(1.5, 0.1, 5.5); pl.velocity = Vector3.ZERO
		pl._soldier.scale = Vector3.ONE * k; pl.eye_h = 1.4 * k
		for i in 30:
			pl.face(Vector3(0, 1.4 * k, -1.5)); pl.eye_h = 1.4 * k
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/size_tp_%d.png" % int(k * 100))
	Workshop.remove(id)
	quit()
