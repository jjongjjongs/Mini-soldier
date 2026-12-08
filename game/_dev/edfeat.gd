extends SceneTree
## 제작 · 맵 new tools, driven through the editor's own touch path (_press / _drag) and its buttons:
## ⚠ 겹침, 숨기기 / 모두 보이기, 보통·투시·선만, 여러 개 선택 + handles, 복사 → 붙여넣기, 템플릿 save / place / delete,
## then save and play the map (the pasted pieces are solid in a match).
var me: MapEditor
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ef_%s.png" % n)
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
func _scr(i: int) -> Vector2: return me._G(me._obb(i)[0])
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	Profile._d["mk_tpls"] = []
	var objs := [
		["container", -6.0, 0.0, -3.0, 0.0, 1.0, "", 1], ["container", -4.6, 0.0, -1.6, 0.0, 1.0, "", 1],
		["container", 6.0, 0.0, 2.0, 90.0, 1.0, "", 1],
		["wall_jersey", -1.5, 0.0, 4.0, 0.0, 1.0, "", 1], ["wall_jersey", 1.5, 0.0, 4.0, 0.0, 1.0, "", 1], ["wall_jersey", 4.5, 0.0, 4.0, 0.0, 1.0, "", 1],
		["crate", 0.0, 0.0, -2.0, 15.0, 1.0, "", 1], ["crate", 1.6, 0.0, -2.3, 0.0, 1.0, "", 1], ["crate", 0.7, 0.0, -0.5, 40.0, 1.0, "", 1],
		["sp_red", -12.0, 0.0, 8.0, 0.0, 1.0, "", 0], ["sp_red", -12.0, 0.0, 10.0, 0.0, 1.0, "", 0], ["sp_blue", 12.0, 0.0, -8.0, 0.0, 1.0, "", 0], ["sp_blue", 12.0, 0.0, -10.0, 0.0, 1.0, "", 0]]
	var wid: String = Workshop.save_item("map", "도구 시험", {"size": 40, "w": 40, "h": 40, "shape": "rect", "floor": "conc", "theme": "city", "objs": objs}, "")
	var hub := WorkshopScreen.new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("map", wid)
	for i in 30: await process_frame
	for n in current_scene.find_children("*", "MapEditor", true, false): me = n
	me._right_open = false; me._layout(); me._target = Vector3(0, 0, 0); me._place_cam()
	for i in 5: await process_frame
	# 1 겹침
	print("OVERLAP pairs %s button '%s' visible %s" % [me._ovl, me._ovl_btn.text, me._ovl_btn.visible])
	me._ovl_btn.pressed.emit(); await process_frame
	print("  after tap: sel %d target %s" % [me._sel, me._target])
	me._target = Vector3.ZERO; me._dist = 30.0; me._place_cam(); me._sel = -1; me._update_sel()
	await _shot("1_overlap")
	# 1 숨기기: select the back container by tapping it, 숨기기 in its menu
	await _tap(_scr(0)); print("  tap container -> sel ", me._sel)
	_menu_btn("hide").pressed.emit(); await process_frame
	print("HIDE node0 visible %s chip '%s' %s ; pick there now -> %d" % [me._nodes[0].visible, me._hid_btn.text, me._hid_btn.visible, me._pick(_scr(1))])
	await _shot("1_hidden")
	me._hid_btn.pressed.emit(); await process_frame
	print("  show all -> node0 visible %s chip %s" % [me._nodes[0].visible, me._hid_btn.visible])
	# 4 보기
	me._vm_btns["xray"].pressed.emit(); await _shot("4_xray")
	me._vm_btns["line"].pressed.emit(); await _shot("4_line")
	var lines := 0
	for n in me._nodes: lines += (n as Node).find_children("__line", "MeshInstance3D", true, false).size()
	print("VIEW line meshes %d" % lines)
	# tap again on the same spot: the piece behind (in 선만 you can see it)
	me._sel = -1; me._update_sel()
	var spot := _scr(1)
	await _tap(spot); var first := me._sel; await _tap(spot)
	print("  tap twice same spot: %d then %d" % [first, me._sel])
	me._vm_btns["normal"].pressed.emit(); await process_frame
	var lines2 := 0
	for n in me._nodes: lines2 += (n as Node).find_children("__line", "MeshInstance3D", true, false).size()
	print("  back to normal: line meshes %d" % lines2)
	# 2 여러 개 선택
	me._sel = -1; me._update_sel()
	me._multi_btn.pressed.emit(); await process_frame
	for i in [6, 3, 4]: await _tap(_scr(i))
	print("MULTI grp %s sel %d label '%s' menu cnt '%s'" % [me._grp, me._sel, me._sel_lbl.text, _menu_btn("cnt").text])
	await _shot("2_multi")
	var before := [6, 3, 4].map(func(i): return Vector2(float(me._d["objs"][i][1]), float(me._d["objs"][i][3])))
	var g := me._gz_geo()
	await _drag(me._G(g["x"]), me._G(g["x"]) + (me._G(g["x"]) - me._G(g["c"])).normalized() * 120.0)
	var after := [6, 3, 4].map(func(i): return Vector2(float(me._d["objs"][i][1]), float(me._d["objs"][i][3])))
	print("  X handle drag: ", range(3).map(func(k): return snappedf((after[k] - before[k]).x, 0.01)), " z same: ", range(3).map(func(k): return snappedf((after[k] - before[k]).y, 0.01)))
	g = me._gz_geo()
	var ring0: Vector2 = me._G(g["ring"][5]); var ring10: Vector2 = me._G(g["ring"][13])
	var yaw0 := [6, 3, 4].map(func(i): return float(me._d["objs"][i][4]))
	await _drag(ring0, ring10)
	print("  ring turn yaw %s -> %s" % [yaw0, [6, 3, 4].map(func(i): return float(me._d["objs"][i][4]))])
	# 복사 -> 붙여넣기
	var n0: int = me._d["objs"].size()
	_menu_btn("copy").pressed.emit(); await process_frame
	print("COPY clip %d paste btn '%s' %s" % [MapEditor.clip.size(), me._paste_btn.text, me._paste_btn.visible])
	me._paste_btn.pressed.emit(); await process_frame
	print("  armed '%s' hint: %s" % [me._arm, me._hint.text.split("\n")[0]])
	var floor_pt: Vector2 = me._G(Vector3(-8, 0, 8))
	await _tap(floor_pt)
	print("  pasted: objs %d -> %d, new set %s at %s" % [n0, me._d["objs"].size(), me._grp, me._grp.map(func(i): return [me._d["objs"][i][0], snappedf(float(me._d["objs"][i][1]), 0.1), snappedf(float(me._d["objs"][i][3]), 0.1)])])
	await _shot("2_pasted")
	# 3 템플릿: from the set just pasted
	_menu_btn("tpl").pressed.emit(); await process_frame
	var le: LineEdit = null
	for x in me.find_children("*", "LineEdit", true, false): if x != me._name and x != me._search: le = x
	le.text = "검문소 세트"
	await _shot("3_save")
	for b in le.get_parent().find_children("*", "Button", true, false): if (b as Button).text == "저장": (b as Button).pressed.emit()
	for i in 5: await process_frame
	print("TEMPLATE saved %s ; drawer cat '%s' cards %s" % [MapEditor.tpls().map(func(t): return [t["n"], (t["o"] as Array).size()]), me._cat, me._card_ids])
	await _shot("3_drawer")
	me._multi_btn.pressed.emit(); await process_frame
	me._card_pick(me._card_ids.find("@tpl:0")); await process_frame
	var n1: int = me._d["objs"].size()
	await _tap(me._G(Vector3(8, 0, -8)))
	var tpl_at: Array = range(n1, me._d["objs"].size()).map(func(i): return Vector3(float(me._d["objs"][i][1]), 0, float(me._d["objs"][i][3])))
	print("  template placed: objs %d -> %d" % [n1, me._d["objs"].size()])
	await _shot("3_placed")
	me._card_pick(me._card_ids.find("@tpl_del")); me._card_pick(me._card_ids.find("@tpl:0"))
	print("  delete mode -> templates left %d" % MapEditor.tpls().size())
	# save + play: the map with the pasted / template pieces
	me._save()
	var d: Dictionary = Workshop.get_item(wid)["data"]
	print("SAVED objs %d" % d["objs"].size())
	var C = root.get_node("Controls")
	C.sel_map = wid; C.reset(); C.view_fp = false; MapEditor.test_bots = 2
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 120: await process_frame
	var sc = current_scene; var pl = sc.player
	var st: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	for at in tpl_at:
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 6, 0), at + Vector3(0, -1, 0)); q.collision_mask = 1
		var h: Dictionary = st.intersect_ray(q)
		print("MATCH ray down on template piece at %s hits y=%s (%s)" % [at, snappedf(h["position"].y, 0.01) if h else "-", h["collider"].name if h else "nothing"])
	pl.global_position = Vector3(-8, 0.5, 14); pl.face(Vector3(-8, 1, 6))
	await _shot("match")
	Workshop.remove(wid)
	quit()
