extends SceneTree
## 직접 그리기 the real way: editor -> 모양 '직접 그리기' -> erase everything -> paint an island + a bridge + a second island
## with the finger functions (press / drag on the top view) -> erase a pond -> 점검 -> match (bots stay on it)
func _initialize() -> void: _run()
func _btn(host: Node, txt: String) -> Button:
	for b in host.find_children("*", "Button", true, false):
		if (b as Button).text == txt and (b as Button).is_visible_in_tree(): return b
	return null
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 15: await process_frame
	me._d["w"] = 90; me._d["h"] = 70; me._d["size"] = 90; me._d["floor"] = "grass"; me._rebuild()
	_btn(me, "직접 그리기").pressed.emit()
	for i in 5: await process_frame
	await _shot("draw_start")
	_btn(me, "모두 지우기").pressed.emit()
	for i in 3: await process_frame
	var cam: Camera3D = me._cam
	var sp := func(w: Vector3) -> Vector2: return cam.unproject_position(w) * me.size / Vector2(me._vp.size)
	var stroke := func(pts: Array, brush: int, mode: String) -> void:
		me._brush = brush; me._paint = mode
		me._press(sp.call(pts[0]), true)
		for k in range(1, pts.size()):
			var a: Vector3 = pts[k - 1]; var b: Vector3 = pts[k]
			for t in 12: me._drag(sp.call(a.lerp(b, (t + 1) / 12.0)), Vector2.ZERO)
		me._press(sp.call(pts[pts.size() - 1]), false)
	# west island (wide brush, zig-zag fill), a bridge, an east island, a pond
	for z in range(-24, 25, 8): await stroke.call([Vector3(-40, 0, z), Vector3(-12, 0, z)], 5, "add")
	await stroke.call([Vector3(-12, 0, 0), Vector3(14, 0, 0)], 3, "add")
	for z in range(-18, 19, 8): await stroke.call([Vector3(14, 0, z), Vector3(40, 0, z + 4)], 5, "add")
	await stroke.call([Vector3(-30, 0, -6), Vector3(-22, 0, 6)], 3, "erase")
	for i in 5: await process_frame
	me._d["objs"] = [["sp_red", -34, 0, -18, 0, 1.0, "", 0], ["sp_red", -34, 0, 18, 0, 1.0, "", 0], ["sp_blue", 34, 0, -14, 0, 1.0, "", 0], ["sp_blue", 34, 0, 18, 0, 1.0, "", 0],
		["container", -18, 0, -14, 0, 1.0, "", 1], ["bus_side", 26, 0, 4, 90, 1.0, "", 1], ["sandbags", 0, 0, 0, 0, 1.0, "", 1]]
	me._rebuild(); me._sel = -1; me._update_sel()
	print("CHECK ", me.check(), " cells chars ", String(me._d["cells"]).length())
	await _shot("draw_top")
	me._view("3d"); me._yaw = 0.4; me._dist = 75; me._place_cam()
	await _shot("draw_3d")
	var id := me._save()
	print("CODE ", Workshop.share_code(id).length(), " decode ok ", not Workshop.decode(Workshop.share_code(id)).is_empty())
	var d: Dictionary = me._d.duplicate(true)
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 30: await process_frame
	var sc = current_scene
	var bots := sc.find_children("*", "BotPlayer", true, false)
	var outside := 0
	for f in 900:
		await physics_frame
		if f % 30 == 0:
			for b in bots: if is_instance_valid(b) and not MapGround.inside(d, (b as Node3D).global_position.x, (b as Node3D).global_position.z): outside += 1
	var crossed := 0
	for b in bots: if is_instance_valid(b) and (b as Node3D).global_position.x * (1 if b.team == 1 else -1) > 0: crossed += 1
	print("MATCH bots ", bots.size(), " samples off the painted ground ", outside, " on the other island ", crossed)
	await _shot("draw_game")
	quit()
func _shot(n: String) -> void:
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/gd_%s.png" % n)
