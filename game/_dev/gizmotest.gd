extends SceneTree
## real path at phone size: Menu -> 제작 -> 맵 editor; tap a piece, drag its handles, use the little menu, lock it
var me: Control
func _initialize() -> void: _run()
func W(p: Vector2) -> Vector2: return root.get_final_transform() * (me.get_global_transform_with_canvas() * p)
func btn(e: InputEvent) -> void: Input.parse_input_event(e)
func press(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = 0; e.pressed = down; e.position = W(p); btn(e)
func drag(a: Vector2, b: Vector2) -> void:
	press(a, true); await process_frame
	var last := W(a)
	for k in 12:
		var q := W(a.lerp(b, (k + 1) / 12.0))
		var m := InputEventScreenDrag.new(); m.index = 0; m.position = q; m.relative = q - last; btn(m); last = q
		await process_frame
	await process_frame
	press(b, false); for i in 3: await process_frame
func tap(p: Vector2) -> void:
	press(p, true); await process_frame; press(p, false); for i in 4: await process_frame
func tapc(c: Control) -> void:
	await tap(me.get_global_transform_with_canvas().affine_inverse() * (c.get_global_transform_with_canvas() * (c.size * 0.5)))
func mbtn(k: String) -> Button:
	for b in (me._menu.get_child(0).get_child(0) as HBoxContainer).get_children(): if b.get_meta("k") == k: return b
	return null
func shot(n: String) -> void: root.get_viewport().get_texture().get_image().save_png("/tmp/gz_%s.png" % n)
func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	var hub: Node = load("res://workshop_screen.gd").new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("map", "")
	for i in 20: await process_frame
	for c in hub.get_children(): if c.has_method("_gz_geo"): me = c
	for p in [["wall_brick", Vector3(-6, 0, -4)], ["crate", Vector3(5, 0, 3)], ["container", Vector3(1, 0, -1)]]:
		me._target = p[1]; me.add_obj(p[0])
	me._sel = -1; me._update_sel()
	me._target = Vector3(1, 1, -1); me._dist = 18; me._yaw = 0.7; me._pitch = -0.55; me._place_cam()
	me._drawer_open = false; me._right_open = false; me._layout()
	for i in 10: await process_frame
	var ci := 2
	var o: Array = me._d["objs"][ci]
	print("pick ", me._pick(me._G(me._obb(ci)[0])), " touch ", DisplayServer.is_touchscreen_available(), " paint ", me._painting())
	await tap(me._G(me._obb(ci)[0] + Vector3(1.5, 0.8, 0)))
	print("sel ", me._sel, " menu ", me._menu.visible, " me.size ", me.size, " tapat ", me._G(me._obb(ci)[0])); for i in 3: await process_frame
	shot("1sel")
	var g: Dictionary = me._gz_geo()
	var x0 := float(o[1]); var c2: Vector2 = me._G(g["c"]); var xe: Vector2 = me._G(g["x"])
	await drag(xe, xe + (xe - c2).normalized() * 120.0)
	o = me._d["objs"][ci]; print("X: ", x0, " -> ", o[1], " z ", o[3], " y ", o[2])
	g = me._gz_geo(); var ye: Vector2 = me._G(g["y"])
	await drag(ye, ye + Vector2(0, -90)); o = me._d["objs"][ci]; print("Y: -> ", o[2], " x ", o[1])
	g = me._gz_geo(); var r0: Vector2 = me._G(g["ring"][0])
	press(r0, true); await process_frame
	for k in range(1, 8):
		var m := InputEventScreenDrag.new(); m.index = 0; m.position = W(me._G(g["ring"][k])); m.relative = Vector2(1, 1); btn(m); await process_frame
	for i in 3: await process_frame
	shot("2ring"); print("tip ", me._gz_tip)
	press(me._G(g["ring"][7]), false); for i in 3: await process_frame
	o = me._d["objs"][ci]; print("ring yaw -> ", o[4])
	g = me._gz_geo(); var se: Vector2 = me._G(g["s"]); c2 = me._G(g["c"])
	await drag(se, se + (se - c2) * 0.4); o = me._d["objs"][ci]; print("scale -> ", o[5])
	await tapc(mbtn("bg")); print("크게 -> ", me._d["objs"][ci][5])
	await tapc(mbtn("r90")); print("90 -> ", me._d["objs"][ci][4])
	await tapc(mbtn("col")); print("cols ", me._menu_cols.visible); for i in 3: await process_frame
	shot("3menu")
	await tapc(me._menu_cols.get_child(4)); print("colour ", me._d["objs"][ci][6])
	await tapc(mbtn("lock")); o = me._d["objs"][ci]; print("locked ", me._locked(ci), " btns ", (me._menu.get_child(0).get_child(0) as HBoxContainer).get_children().filter(func(b): return b.visible).map(func(b): return b.text))
	for i in 3: await process_frame
	shot("4lock")
	var before := float(o[1]); g = me._gz_geo(); xe = me._G(g["x"]); c2 = me._G(g["c"])
	await drag(c2, c2 + Vector2(200, 60)); print("locked drag x ", before, " -> ", me._d["objs"][ci][1], " sel ", me._sel)
	await tapc(mbtn("lock")); print("unlocked ", not me._locked(ci))
	var n := (me._d["objs"] as Array).size(); await tapc(mbtn("dup")); print("dup ", n, " -> ", (me._d["objs"] as Array).size())
	await tapc(mbtn("del")); print("del -> ", (me._d["objs"] as Array).size(), " sel ", me._sel, " menu ", me._menu.visible)
	me._undo_do(false); for i in 4: await process_frame; print("undo -> ", (me._d["objs"] as Array).size())
	await tap(Vector2(me.size.x * 0.5, 120)); print("tap empty sel ", me._sel, " menu ", me._menu.visible)
	me._target = Vector3(-3, 0, 4); me.add_obj("ladder"); var li := (me._d["objs"] as Array).size() - 1
	me._sel = li; me._update_sel(); me._setv(12, 5.0); me._sel = li; me._update_sel()
	me._d["objs"][li].resize(9); me._d["objs"][li][8] = 0.0       # (an old map's ladder: length not stored yet)
	var L0: float = MapKit.ladder_len(me._d["objs"][li])
	for i in 3: await process_frame
	await tapc(mbtn("lock")); print("ladder lock len ", L0, " -> ", MapKit.ladder_len(me._d["objs"][li]), " label ", me._sel_lbl.text)
	me._target = Vector3(6, 0, 6); me.add_obj("jp_move"); var ji := (me._d["objs"] as Array).size() - 1
	for i in 3: await process_frame
	await tapc(mbtn("lock")); print("jp_move lock dist ", JumpPiece.move_dist(me._d["objs"][ji]), " period ", JumpPiece.move_period(me._d["objs"][ji]))
	for i in 3: await process_frame
	shot("5ladder")
	quit()
