extends SceneTree
## spawns / sites can be picked and deleted in the spawn editor even while a card is armed
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var me := MapEditor.new(); me.markers_only = true; current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"size": 40, "w": 40, "h": 40, "theme": "city", "objs": [["container", 0.0, 0.0, 0.0, 0.0, 1.0, "", 1]]}; me._rebuild()
	me._view("3d"); me._target = Vector3(0, 0, 0); me._dist = 30.0; me._place_cam()
	for i in 6: await process_frame
	var sp := func(w: Vector3) -> Vector2: return me._cam.unproject_position(w) * me.size / Vector2(me._vp.size)
	var tap := func(p: Vector2) -> void: me._press(p, true); me._press(p, false)
	me._arm = "sp_red"
	tap.call(sp.call(Vector3(-6, 0, 4))); tap.call(sp.call(Vector3(6, 0, 4)))
	me._arm = "site_a"; tap.call(sp.call(Vector3(0, 0, -8)))
	print("PLACED ", me._d["objs"].map(func(o): return o[0]))
	# still armed with site_a: tap the first red spawn -> selected, not a new site
	me._arm = "site_a"
	tap.call(sp.call(Vector3(-6, 0.1, 4)))
	print("TAP on a spawn while armed -> selected ", me._d["objs"][me._sel][0] if me._sel >= 0 else "none", " armed '", me._arm, "' objs ", me._d["objs"].size())
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/markdel.png")
	var del_btn: Button = null
	for c in me._right.get_children(): if c is Button and (c as Button).text == "이 표시 삭제": del_btn = c
	del_btn.pressed.emit()
	print("AFTER 삭제 ", me._d["objs"].map(func(o): return o[0]))
	var n0: int = me._d["objs"].size()
	var card: Button = null
	for c in me._cards.get_children(): if c is Button and c.get_child_count() > 0 and (c.get_child(c.get_child_count() - 1) as Label).text == "레드 스폰": card = c
	card.pressed.emit(); card = null
	for c in me._cards.get_children(): if c is Button and c.get_child_count() > 0 and (c.get_child(c.get_child_count() - 1) as Label).text == "레드 스폰": card = c
	card.pressed.emit()
	print("CARD twice (arm, then stop): objects %d -> %d, armed '%s'" % [n0, me._d["objs"].size(), me._arm])
	me._d["objs"].append(["sp_blue", 0.0, 2.6, 0.0, 0.0, 1.0, "", 0]); me._rebuild()        # a stray one on the container top
	me._sel = -1; me._update_sel()
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/marklist.png")
	var rows := []
	for c in me._right.find_children("*", "Button", true, false): if (c as Button).text.contains("· ") and (c as Button).text.ends_with("m"): rows.append((c as Button).text)
	print("LIST ", rows)
	for c in me._right.find_children("*", "Button", true, false):
		if (c as Button).text == "✕": (c as Button).pressed.emit(); break
	print("AFTER ✕ ", me._d["objs"].map(func(o): return o[0]))
	quit()
