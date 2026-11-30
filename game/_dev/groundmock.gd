extends SceneTree
## 시안: ground size / shape / floor in the real editor + one match view
const SETS := [["rect", "asph", 100, 40], ["L", "grass", 80, 80], ["U", "sand", 80, 60], ["cross", "snow", 70, 70], ["round", "dirt", 80, 80]]
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 15: await process_frame
	var k := 0
	for s in SETS:
		me._d["objs"] = [["container", 0, 0, 0, 20, 1.0, "", 1], ["bld_shop", -10, 0, -8, 0, 1.0, "", 1], ["sandbags", 8, 0, 6, 0, 1.0, "", 1], ["sp_ffa", -14, 0, 10, 0, 1.0, "", 0], ["sp_ffa", 14, 0, -10, 0, 1.0, "", 0]]
		me._d["w"] = s[2]; me._d["h"] = s[3]; me._d["size"] = maxi(s[2], s[3]); me._d["shape"] = s[0]; me._d["floor"] = s[1]
		me._sel = -1; me._rebuild()
		me._view("3d" if k == 0 else "top")
		if k == 0: me._yaw = 0.5; me._pitch = -0.6; me._dist = 70; me._place_cam()
		for i in 12: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/gm_%d.png" % k); k += 1
	var id := me._save()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var pl = current_scene.player
	pl.global_position = Vector3(20, 1, 22); pl.face(Vector3(32, 1.4, 34))
	for i in 20: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/gm_game.png")
	MapEditor.test_bots = -1
	quit()
