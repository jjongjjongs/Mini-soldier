extends SceneTree
## mockup: 구역 바리케이드 in 제작 · 맵 - a yard split in three by walls, barricades (the game's own) in the gaps,
## each opening at a wave; 좀비 출현 per area; the barricade's settings; the moment one opens
var WS
var me: Control
func _initialize() -> void: _run()
func shot(n: String, w := 8) -> void:
	for i in w: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/zg/%s.png" % n)
func note(parent: Node, at: Vector2, t: String) -> void:
	var p := PanelContainer.new(); var st: StyleBoxFlat = WS.sb(Color(0, 0, 0, 0.8), Color(1, 0.85, 0.5, 0.6), 1, 10)
	st.content_margin_left = 12; st.content_margin_right = 12; st.content_margin_top = 8; st.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", st); p.position = at; parent.add_child(p)
	p.add_child(WS.label(t, 16, Color(1, 0.85, 0.5)))
func label3(at: Vector3, t: String, c: Color) -> void:
	var lb := Label3D.new(); lb.text = t; lb.font_size = 96; lb.pixel_size = 0.016; lb.outline_size = 18; lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.modulate = c; lb.no_depth_test = true; lb.position = at; me._objs_root.add_child(lb)
func wall(x: float, z: float, len: float, yaw: float) -> void:
	me._target = Vector3(x, 0, z); me.add_obj("wall_brick")
	var o: Array = me._d["objs"][me._sel]; o[4] = yaw
	while o.size() < 17: o.append(1.0 if o.size() >= 14 else (false if o.size() == 13 else 0.0))
	o[14] = len / 4.1; o[1] = x; o[3] = z
	me._refresh_obj(me._sel, true)
func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	WS = load("res://workshop_screen.gd")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	var hub: Node = WS.new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("map", "")
	for i in 20: await process_frame
	for c in hub.get_children(): if c.has_method("_gz_geo"): me = c
	# walls: a long one across (z = -6) with two gaps, and one down the middle of the back half
	for seg in [[-24.0, 12.0], [-4.0, 16.0], [16.0, 8.0], [26.5, 7.0]]: wall(seg[0], -6.0, seg[1], 0.0)     # gaps at x -16..-12 and 4..12? (see below)
	wall(0.0, -18.5, 25.0, 90.0)
	me._target = Vector3(-8, 0, 4); me.add_obj("container"); me._target = Vector3(10, 0, 8); me.add_obj("crate"); me._target = Vector3(-18, 0, -16); me.add_obj("container"); me._target = Vector3(16, 0, -20); me.add_obj("sandbags")
	me._target = Vector3(0, 0, 14); me.add_obj("sp_survivor"); me._target = Vector3(0, 0, 22); me.add_obj("sp_zombie")
	me._target = Vector3(-18, 0, -26); me.add_obj("sp_zombie"); me._target = Vector3(18, 0, -26); me.add_obj("sp_zombie")
	me._sel = -1; me._update_sel()
	# the barricades: the game's own (ZoneGates), standing in the two gaps
	var ZG = load("res://zone_gates.gd"); var zg: Node = ZG.new(); zg.set("_world", true); zg.set("_nav", me._objs_root)
	for g in [[[-18.0, -6.0, -12.0, -5.99], 2, "웨이브 3 · 창고", Vector3(-15, 4.2, -6)], [[8.0, -6.0, 12.0, -5.99], 4, "웨이브 5 · 뒷마당", Vector3(10, 4.2, -6)]]:
		var n: Node3D = zg._gate(g[0], g[1])
		label3(g[3], g[2], Color(1, 0.8, 0.3))
	label3(Vector3(-18, 2.6, -26), "웨이브 3부터", Color(0.6, 1, 0.5)); label3(Vector3(18, 2.6, -26), "웨이브 5부터", Color(0.6, 1, 0.5))
	label3(Vector3(-20, 0.4, -20), "창고", Color(1, 1, 1, 0.8)); label3(Vector3(20, 0.4, -20), "뒷마당", Color(1, 1, 1, 0.8)); label3(Vector3(18, 0.4, 10), "시작 구역", Color(1, 1, 1, 0.8))
	me._target = Vector3(0, 0, -6); me._dist = 62; me._yaw = 0.0; me._pitch = -1.0; me._place_cam()
	me._drawer_open = false; me._right_open = false; me._layout()
	var lay := CanvasLayer.new(); lay.layer = 50; current_scene.add_child(lay)
	note(lay, Vector2(30, 560), "게임 카테고리에 '구역 바리케이드' (늘리기로 입구 폭에 맞춤)\n같은 웨이브의 바리케이드는 그 웨이브에 한꺼번에 내려가요\n그 안의 좀비 출현은 '시작 웨이브'를 같은 숫자로 → 구역이 열리면서 거기서 나와요")
	await shot("1layout", 12)
	lay.queue_free()
	# the barricade's settings
	lay = CanvasLayer.new(); lay.layer = 50; current_scene.add_child(lay)
	me._target = Vector3(-15, 0, -6); me._dist = 22; me._yaw = 0.35; me._pitch = -0.45; me._place_cam()
	var sp := PanelContainer.new(); var ss: StyleBoxFlat = WS.sb(Color(0.06, 0.07, 0.09, 1.0), Color(1, 0.55, 0.1), 2, 12)
	ss.content_margin_left = 14; ss.content_margin_right = 14; ss.content_margin_top = 10; ss.content_margin_bottom = 10
	sp.add_theme_stylebox_override("panel", ss); lay.add_child(sp); sp.position = Vector2(1170, 90)
	var sv := VBoxContainer.new(); sv.add_theme_constant_override("separation", 8); sp.add_child(sv)
	sv.add_child(WS.label("선택: 구역 바리케이드", 18, Color(1, 1, 1)))
	sv.add_child(WS.label("열리는 웨이브", 14, Color(0.6, 0.65, 0.7)))
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 5); sv.add_child(h)
	for t in [["2", false], ["3", true], ["4", false], ["5", false], ["7", false], ["10", false]]: var b: Button = WS.button(t[0], t[1], 15); b.custom_minimum_size = Vector2(50, 40); h.add_child(b)
	sv.add_child(WS.label("구역 이름 (열릴 때 안내)", 14, Color(0.6, 0.65, 0.7)))
	var le := LineEdit.new(); le.text = "창고"; le.custom_minimum_size = Vector2(320, 44); le.add_theme_font_size_override("font_size", 18); sv.add_child(le)
	sv.add_child(WS.label("폭 6.0m  (늘리기 · 흰 네모로 조절)", 14, Color(0.6, 0.65, 0.7)))
	sv.add_child(WS.label("✓ 이 구역 안 좀비 출현 1곳도 웨이브 3부터 (맞음)", 14, Color(0.45, 0.85, 0.6)))
	note(lay, Vector2(30, 620), "바리케이드를 고르면: 몇 웨이브에 열릴지 · 구역 이름\n편집기 점검: 닫힌 구역 안 출현이 먼저 열리면 알려줘요")
	await shot("2settings", 10)
	lay.queue_free()
	# the moment it opens (in a match): the barricade sinks, the notice
	lay = CanvasLayer.new(); lay.layer = 50; current_scene.add_child(lay)
	for n in me._objs_root.get_children(): if n is StaticBody3D and n.position.x < 0 and absf(n.position.z + 6.0) < 0.5: n.position.y = -1.5
	me._target = Vector3(-15, 1.0, -6); me._dist = 13; me._yaw = 0.15; me._pitch = -0.3; me._place_cam()
	for n in me._objs_root.get_children(): if n is Label3D and (n as Label3D).text.begins_with("웨이브 3"): n.visible = false
	var toast: Label = WS.label("새 구역 개방 · 창고", 44, Color(1, 0.82, 0.35)); toast.add_theme_color_override("font_outline_color", Color(0, 0, 0)); toast.add_theme_constant_override("outline_size", 12)
	lay.add_child(toast); toast.position = Vector2(560, 470)
	var sub: Label = WS.label("웨이브 3 · 바리케이드가 내려가고 좀비가 이쪽에서도 와요", 22, Color(1, 1, 1)); lay.add_child(sub); sub.position = Vector2(560, 535)
	note(lay, Vector2(30, 760), "게임 중: 웨이브 시작 직전에 바리케이드가 땅으로 꺼지며 열림 (기존 폐휴게소와 같은 연출)")
	await shot("3open", 10)
	quit()
