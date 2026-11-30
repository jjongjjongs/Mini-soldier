extends SceneTree
## bomb site size / turn from the editor -> the planting area in 폭파미션
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var it: Dictionary = Workshop.items("map")[0]
	var me := MapEditor.new(); me.ws_id = it["id"]; current_scene.add_child(me)
	for i in 20: await process_frame
	var ia := -1
	for i in me._d["objs"].size(): if me._d["objs"][i][0] == "site_a": ia = i
	me._sel = ia; me._update_sel()
	me._setv(5, 1.5)
	me._setv(4, 30.0)
	me._view("top")
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/site_editor.png")
	me._save()
	print("SITE_A obj ", me._d["objs"][ia])
	var C = root.get_node("Controls")
	var so: Array = me._d["objs"][ia]
	C.sel_map = me.ws_id; C.reset(); C.view_fp = false
	change_scene_to_file("res://BombMode.tscn")
	for i in 30: await process_frame
	var sc = current_scene
	var c: Vector3 = Vector3(so[1], 0, so[3])
	print("POLY ", sc.info["site_a_poly"])
	for p in [c, c + Vector3(6.5, 0, 0), c + Vector3(7.5, 0, 0), c + Vector3(5, 0, 5), c + Vector3(-7, 0, 0.0)]:
		print("at ", p - c, " -> '", sc._site_at(p), "'")
	sc.player.global_position = c + Vector3(0, 12, 14); sc.player.face(c)
	for i in 30: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/site_game.png")
	quit()
