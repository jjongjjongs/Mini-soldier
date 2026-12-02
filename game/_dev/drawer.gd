extends SceneTree
## the editor's bottom drawer, the real way at a phone shape (2000 x 923): categories and cards are moved by dragging
## (a drag scrolls, a tap picks), a card puts a piece on the map, 최근 lists it, 찾기 filters by name, the drawer and
## the settings panel fold away. Screenshots of each state.
func _initialize() -> void: _run()
func shot(n: String) -> void:
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/dr_%s.png" % n)
func drag(c: Control, from: Vector2, dx0: float) -> void:
	var ft := root.get_final_transform()                       # (canvas -> window pixels: the phone's real touch positions)
	var p := ft * (c.get_global_transform_with_canvas() * from); var dx := dx0 * ft.get_scale().x
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = p; e.global_position = p; root.push_input(e)
	for k in 10:
		var m := InputEventMouseMotion.new(); m.position = p + Vector2(dx * (k + 1) / 10.0, 0); m.global_position = m.position; m.relative = Vector2(dx / 10.0, 0); m.button_mask = MOUSE_BUTTON_MASK_LEFT; root.push_input(m)
		await process_frame
	var u := InputEventMouseButton.new(); u.button_index = MOUSE_BUTTON_LEFT; u.pressed = false; u.position = p + Vector2(dx, 0); u.global_position = u.position; root.push_input(u)
	await process_frame
func tap(c: Control, at: Vector2) -> void:
	var p := root.get_final_transform() * (c.get_global_transform_with_canvas() * at)
	for pr in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pr; e.position = p; e.global_position = p; root.push_input(e)
		await process_frame
func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	Profile._d["mk_recent"] = []
	var hub := WorkshopScreen.new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("map", "")
	for i in 20: await process_frame
	var me: MapEditor = null
	for c in hub.get_children(): if c is MapEditor: me = c
	await shot("open")
	var x0: float = me._cat_box._x
	await drag(me._cat_box, Vector2(600, 22), -500.0)
	print("DRAG categories: scroll %.0f -> %.0f" % [x0, me._cat_box._x])
	await shot("dragged")
	# tap the 학교 chip
	var idx: int = me._cat_ids.find("학교")
	var chip: Control = me._cat_box.row.get_child(idx)
	await tap(me._cat_box, chip.position + chip.size * 0.5 - Vector2(me._cat_box._x, 0))
	print("TAP 학교 -> category ", me._cat, " cards ", me._card_ids.size())
	var c0: Control = me._cards.row.get_child(1)
	var n0: int = me._d["objs"].size()
	await tap(me._cards, c0.position + c0.size * 0.5 - Vector2(me._cards._x, 0))
	print("TAP card '%s' -> objects %d -> %d" % [MapKit.info(me._card_ids[1])["name"], n0, me._d["objs"].size()])
	await drag(me._cards, Vector2(700, 60), -400.0)
	print("DRAG cards (no piece added by a drag): objects %d" % me._d["objs"].size())
	me._cat = "최근"; me._catalog()
	print("최근: ", me._card_ids.map(func(i): return MapKit.info(i).get("name", i) if i != "" else ""))
	await shot("school")
	me._search.text = "버스"; me._search.text_changed.emit("버스")
	print("찾기 '버스': ", me._card_ids.map(func(i): return MapKit.info(i).get("name", i)))
	await shot("search")
	me._search.text = ""; me._catalog()
	me._drawer_tab.pressed.emit()
	for b in me.find_children("*", "Button", true, false): if (b as Button).text == "설정 ▶": (b as Button).pressed.emit(); break
	await shot("folded")
	print("FOLDED drawer visible %s, settings visible %s" % [me._drawer.visible, me._right_panel.visible])
	quit()
