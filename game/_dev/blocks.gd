extends SceneTree
## 커스텀 블록 through the real path: 제작 hub -> map editor -> drawer 「블록」 -> 쐐기 card -> menu 모양 ->
## 모서리 drag, 빠른 모양, 숫자 +/-, 재질 (tap a face, pick a swatch), 점 8개 (pick a corner, drag its arrow), 완료,
## 되돌리기, save, then a Deathmatch on the map: the ramp is solid and walkable (rays + the player walked up it).
var me: MapEditor
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/bk_%s.png" % n)
func _tap(p: Vector2) -> void:
	me._press(p, true); await process_frame; me._press(p, false); await process_frame
func _drag(a: Vector2, b: Vector2) -> void:
	me._press(a, true); await process_frame
	for k in range(1, 11):
		var q := a.lerp(b, k / 10.0); me._drag(q, (b - a) / 10.0); await process_frame
	me._press(b, false); await process_frame
func _menu_btn(k: String) -> Button:
	for b in (me._menu.get_child(0).get_child(0) as HBoxContainer).get_children(): if b.get_meta("k") == k: return b
	return null
func _btn_in(host: Node, text: String) -> Button:
	for b in host.find_children("*", "Button", true, false): if (b as Button).text == text: return b
	return null
func _row_btn(row_label: String, text: String) -> Button:
	for l in me._bk_panel.find_children("*", "Label", true, false):
		if (l as Label).text == row_label: return _btn_in(l.get_parent(), text)
	return null
func _pts() -> Array: return Block.pts(me._d["objs"][me._bk_i if me._bk_i >= 0 else me._sel]).map(func(p): return snapped(p, Vector3.ONE * 0.01))
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	Profile._d["blk8"] = false
	var objs := [["container", 0.0, 0.0, -6.0, 0.0, 1.0, "", 1],
		["sp_red", -12.0, 0.0, 8.0, 0.0, 1.0, "", 0], ["sp_red", -12.0, 0.0, 10.0, 0.0, 1.0, "", 0], ["sp_blue", 12.0, 0.0, -8.0, 0.0, 1.0, "", 0], ["sp_blue", 12.0, 0.0, -10.0, 0.0, 1.0, "", 0]]
	var wid: String = Workshop.save_item("map", "블록 시험", {"size": 40, "w": 40, "h": 40, "shape": "rect", "floor": "conc", "theme": "city", "objs": objs}, "")
	var hub := WorkshopScreen.new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("map", wid)
	for i in 30: await process_frame
	for n in current_scene.find_children("*", "MapEditor", true, false): me = n
	me._right_open = false; me._layout(); me._target = Vector3(0, 0, 0); me._dist = 16.0; me._place_cam()
	for i in 5: await process_frame
	# 1 the drawer
	print("CATS has 블록 at %d" % MapKit.CATS.find("블록"))
	me._cat = "블록"; me._catalog(); await process_frame
	print("DRAWER 블록 cards ", me._card_ids)
	await _shot("1_drawer")
	me._card_pick(me._card_ids.find("blk_wedge")); await process_frame
	var i0: int = me._sel
	print("PLACED sel %d id %s pts %s mats %s" % [i0, me._d["objs"][i0][0], _pts(), Block.mats(me._d["objs"][i0])])
	await _shot("2_placed")
	# 2 모양 -> 모서리
	var sb := _menu_btn("shape")
	print("MENU 모양 visible ", sb.visible)
	sb.pressed.emit(); await process_frame
	print("SHAPE on %s tab %s bar %s panel %s drawer %s" % [me._bk_on, me._bk_tab, me._bk_bar.visible, me._bk_panel.visible, me._drawer.visible])
	await _shot("3_shape")
	var ps: Array = Block.pts(me._d["objs"][i0])
	var mid: Vector2 = me._G(me._bk_w(((ps[6] as Vector3) + (ps[7] as Vector3)) * 0.5))
	await _drag(mid, mid + Vector2(0, -90))
	print("EDGE drag back edge up: pts top ", _pts().slice(4, 8), " undo depth ", me._undo.size())
	await _shot("4_edge")
	_btn_in(me._bk_panel, "◿  반대 경사").pressed.emit(); await process_frame
	print("QUICK 반대 경사: top ", _pts().slice(4, 8))
	_btn_in(me._bk_panel, "◺  경사로").pressed.emit(); await process_frame
	print("QUICK 경사로: top ", _pts().slice(4, 8))
	# 3 숫자
	me._bk_tabs["num"].pressed.emit(); await process_frame
	for k in 2: _row_btn("세로", "+").pressed.emit(); await process_frame
	var bh := _row_btn("뒤 높이", "+")
	print("NUM before: ", _pts(), " slope %.1f" % Block.slope(me._d["objs"][i0]))
	for k in 4: _row_btn("뒤 높이", "−").pressed.emit(); await process_frame
	print("NUM 세로+2 뒤높이-2: ", _pts(), " slope %.1f" % Block.slope(me._d["objs"][i0]))
	await _shot("5_num")
	# 4 재질: tap the top face, pick 벽돌; then 옆면 -> 나무
	me._bk_tabs["mat"].pressed.emit(); await process_frame
	ps = Block.pts(me._d["objs"][i0])
	var topc := Vector3.ZERO
	for i in range(4, 8): topc += ps[i]
	await _tap(me._G(me._bk_w(topc / 4.0)))
	print("MAT tapped face -> group '%s' faces %s" % [me._bk_gname, me._bk_faces])
	var bw: Button = null
	for b in me._bk_panel.find_children("*", "Button", true, false):
		for l in b.find_children("*", "Label", true, false): if (l as Label).text == "아스팔트": bw = b
	bw.pressed.emit(); await process_frame
	_btn_in(me._bk_panel, "옆면").pressed.emit(); await process_frame
	for b in me._bk_panel.find_children("*", "Button", true, false):
		for l in b.find_children("*", "Label", true, false): if (l as Label).text == "벽돌": bw = b
	bw.pressed.emit(); await process_frame
	print("MAT now ", Block.mats(me._d["objs"][i0]))
	await _shot("6_mat")
	# 5 점 8개
	me._bk_tabs["vert"].pressed.emit(); await process_frame
	await _shot("7_vert4")
	me._bk8_btn.pressed.emit(); await process_frame
	print("8PT on %s btn '%s' nav %s pt %d" % [me._bk8(), me._bk8_btn.text, me._bk_nav.visible, me._bk_pt])
	ps = Block.pts(me._d["objs"][i0])
	await _tap(me._G(me._bk_w(ps[2])))
	print("  tap corner 3 -> pt %d" % me._bk_pt)
	var w: Vector3 = me._bk_w(ps[2])
	var xa: Vector2 = me._G(w + me._bk_axis("x") * me._bk_alen())
	await _drag(xa, xa + (xa - me._G(w)).normalized() * 60.0)
	print("  drag its X arrow: corner 3 %s -> %s" % [snapped(ps[2], Vector3.ONE * 0.01), _pts()[2]])
	await _shot("8_vert8")
	_btn_in(me._bk_bar, "▶").pressed.emit(); await process_frame
	print("  ▶ -> pt %d" % me._bk_pt)
	me._bk_tabs["num"].pressed.emit(); await process_frame
	print("  숫자 with a corner: has row '점 %d 좌우' %s" % [me._bk_pt + 1, _row_btn("점 %d 좌우" % (me._bk_pt + 1), "+") != null])
	await _shot("9_num8")
	# undo the arrow drag, back to 4 points, done
	me._undo_do(false); await process_frame
	print("UNDO -> corner 3 ", _pts()[2], " shape mode still ", me._bk_on)
	if not me._bk_on: me._sel = i0; me._update_sel(); _menu_btn("shape").pressed.emit(); await process_frame
	me._bk8_btn.pressed.emit(); await process_frame
	# the ramp up onto the container: back as high as its roof (rounded up), its back edge at the container's side
	var cob: Array = me._obb(0)
	var face_z: float = (cob[0] as Vector3).z + (cob[2] as Vector3).z
	var roof: float = (cob[0] as Vector3).y + (cob[2] as Vector3).y
	me._bk_tabs["num"].pressed.emit(); await process_frame
	while ((_pts()[6] as Vector3).y < roof): _row_btn("뒤 높이", "+").pressed.emit(); await process_frame
	_btn_in(me._bk_bar, "완료").pressed.emit(); await process_frame
	print("DONE shape %s drawer %s menu %s" % [me._bk_on, me._drawer.visible, me._menu.visible])
	# the ramp, up onto the container: make it 2.6 m high at the back, 5 m long, against the container's side
	var o: Array = me._d["objs"][i0]
	o[1] = 0.0; o[3] = face_z + 2.55; o[4] = 0.0; me._refresh_obj(i0, true)
	print("CONTAINER side z %.2f roof %.2f" % [face_z, roof])
	print("FINAL pts ", _pts(), " slope %.1f" % Block.slope(o))
	me._sel = -1; me._update_sel(); me._yaw = 2.2; me._place_cam()
	await _shot("10_final")
	me._save()
	var d: Dictionary = Workshop.get_item(wid)["data"]
	print("SAVED block o[17] %s o[18] %s" % [(d["objs"][i0] as Array)[17], (d["objs"][i0] as Array)[18]])
	var C = root.get_node("Controls")
	C.sel_map = wid; C.reset(); C.view_fp = false; MapEditor.test_bots = 0
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 120: await process_frame
	var sc = current_scene; var pl = sc.player
	var st: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var bo := Block.box(o)
	for z in [2.0, 1.0, 0.0, -1.0, -2.0, -3.0]:
		var at := Vector3(0, 0, float(o[3]) + z)
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 8, 0), at + Vector3(0, -1, 0)); q.collision_mask = 1
		var h: Dictionary = st.intersect_ray(q)
		print("MATCH ray down z=%.1f hits y=%s (%s)" % [at.z, snappedf(h["position"].y, 0.01) if h else "-", h["collider"].get_parent().name if h else "nothing"])
	var nmap: RID = pl.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(nmap, Vector3(0, 0, float(o[3]) + 5.0), Vector3(0, 2.6, -6.0), true)
	print("NAV path to the container roof: %d points, ends %s, highest y %.2f" % [path.size(), snapped(path[-1], Vector3.ONE * 0.01) if path.size() else "-", Array(path).map(func(v): return v.y).max() if path.size() else -1.0])
	# walk up: start in front, face the ramp, hold forward
	pl.global_position = Vector3(0, 0.3, float(o[3]) + 5.0); pl.face(Vector3(0, 1.5, -10))
	await _shot("11_match")
	var y0: float = pl.global_position.y
	var ymax := -9.0; var shot_done := false
	for i in 240:
		C.move = Vector2(0, -1)
		await physics_frame
		ymax = maxf(ymax, pl.global_position.y)
		if not shot_done and pl.global_position.z < float(o[3]) - 1.0:
			shot_done = true; C.move = Vector2.ZERO; await _shot("12_walk")
	C.move = Vector2.ZERO
	print("WALK from y %.2f, highest %.2f (roof 2.6), ends %s" % [y0, ymax, snapped(pl.global_position, Vector3.ONE * 0.01)])
	Workshop.remove(wid)
	quit()
