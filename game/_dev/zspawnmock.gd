extends SceneTree
## mockups: 좀비 출현 / 생존자 시작 markers in 제작 · 맵, the editor's mode check, and the 웨이브 서바이벌 sortie listing my map
var WS
var me: Control
func _initialize() -> void: _run()
func shot(n: String, w := 8) -> void:
	for i in w: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/zm/%s.png" % n)
func note(parent: Node, at: Vector2, t: String) -> void:
	var p := PanelContainer.new(); var st: StyleBoxFlat = WS.sb(Color(0, 0, 0, 0.8), Color(1, 0.85, 0.5, 0.6), 1, 10)
	st.content_margin_left = 12; st.content_margin_right = 12; st.content_margin_top = 8; st.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", st); p.position = at; parent.add_child(p)
	p.add_child(WS.label(t, 16, Color(1, 0.85, 0.5)))
## a marker like the game's, in the zombie colours: a ring of 3 m (they come out anywhere in it) and a hand sign
func zmark(at: Vector3, label: String, c: Color, r := 1.5) -> Node3D:
	var n := Node3D.new(); n.position = at
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = 0.08; mi.mesh = cm
	var m := StandardMaterial3D.new(); m.albedo_color = Color(c.r, c.g, c.b, 0.5); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m; mi.position.y = 0.04; n.add_child(mi)
	var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = r - 0.08; tm.outer_radius = r; ring.mesh = tm
	var rm := m.duplicate(); rm.albedo_color = Color(c.r, c.g, c.b, 0.95); ring.material_override = rm; ring.position.y = 0.1; n.add_child(ring)
	var p := MeshInstance3D.new(); var pc := CylinderMesh.new(); pc.top_radius = 0.06; pc.bottom_radius = 0.06; pc.height = 1.4; p.mesh = pc; p.position.y = 0.7; p.material_override = rm; n.add_child(p)
	var lb := Label3D.new(); lb.text = label; lb.font_size = 96; lb.pixel_size = 0.02; lb.outline_size = 16; lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.modulate = c.lightened(0.3); lb.position = Vector3(0, 1.8, 0); lb.no_depth_test = true; n.add_child(lb)
	me._objs_root.add_child(n); return n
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
	# a small yard: walls, containers, crates
	for p in [["container", Vector3(-6, 0, -8)], ["container", Vector3(8, 0, 4)], ["wall_brick", Vector3(0, 0, -2)], ["wall_brick", Vector3(-10, 0, 6)], ["crate", Vector3(4, 0, -4)], ["crate", Vector3(-3, 0, 9)], ["sandbags", Vector3(2, 0, 10)]]:
		me._target = p[1]; me.add_obj(p[0])
	me._sel = -1; me._update_sel()
	zmark(Vector3(-22, 0, -20), "좀비 출현", Color(0.45, 0.9, 0.3), 2.0)
	zmark(Vector3(22, 0, -22), "좀비 출현", Color(0.45, 0.9, 0.3), 2.0)
	zmark(Vector3(0, 0, -26), "좀비 출현 · 보스", Color(0.85, 0.3, 0.9), 2.4)
	zmark(Vector3(0, 0, 18), "생존자 시작", Color(0.3, 0.85, 1.0), 1.2)
	me._target = Vector3(0, 0, -4); me._dist = 40; me._yaw = 0.25; me._pitch = -0.75; me._place_cam()
	# the drawer: 게임 category with the two new cards (drawn over the strip)
	me._drawer_open = true; me._right_open = true; me._layout()
	var gi: int = me._cat_ids.find("게임"); if gi >= 0: me._cat_box.picked.emit(gi)
	for i in 6: await process_frame
	var lay := CanvasLayer.new(); lay.layer = 50; current_scene.add_child(lay)
	var cards: Control = me._cards
	var r: Rect2 = cards.get_global_rect()
	var strip := HBoxContainer.new(); strip.add_theme_constant_override("separation", 10); lay.add_child(strip)
	strip.position = Vector2(r.position.x + r.size.x - 2 * 200 - 30, r.position.y + 4)
	for c in [["좀비 출현", Color(0.45, 0.9, 0.3), "NEW"], ["생존자 시작", Color(0.3, 0.85, 1.0), "NEW"]]:
		var card := PanelContainer.new(); var cs: StyleBoxFlat = WS.sb(Color(0.08, 0.1, 0.12), c[1], 2, 10); card.add_theme_stylebox_override("panel", cs)
		card.custom_minimum_size = Vector2(190, r.size.y - 10); strip.add_child(card)
		var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; card.add_child(v)
		var ic := Control.new(); ic.custom_minimum_size = Vector2(180, 90); v.add_child(ic)
		var col: Color = c[1]
		ic.draw.connect(func() -> void:
			ic.draw_circle(Vector2(90, 60), 34, Color(col.r, col.g, col.b, 0.35)); ic.draw_arc(Vector2(90, 60), 34, 0, TAU, 32, col, 3.0)
			ic.draw_line(Vector2(90, 60), Vector2(90, 12), col, 4.0))
		var l: Label = WS.label(c[0], 17, Color(1, 1, 1)); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
		var tg: Label = WS.label(c[2], 12, col); tg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(tg)
	# the right panel: modes - a new line for 좀비 서바이벌
	var mp := PanelContainer.new(); var ms: StyleBoxFlat = WS.sb(Color(0.06, 0.07, 0.09, 1.0), Color(1, 0.55, 0.1), 2, 12)
	ms.content_margin_left = 14; ms.content_margin_right = 14; ms.content_margin_top = 10; ms.content_margin_bottom = 10
	mp.add_theme_stylebox_override("panel", ms); lay.add_child(mp); mp.position = Vector2(1080, 380)
	var mv := VBoxContainer.new(); mv.add_theme_constant_override("separation", 3); mp.add_child(mv)
	mv.add_child(WS.label("쓸 수 있는 모드", 17, Color(1, 1, 1)))
	for m in [["✓ 좀비 서바이벌 (NEW)", true, "좀비 출현 3곳 (보스 1) · 생존자 시작 1곳"], ["✓ 좀비 길 확인", true, "출현 3곳 모두 시작 위치까지 걸어올 수 있어요"], ["✕ 데스매치", false, "스폰 2곳 이상 필요"]]:
		mv.add_child(WS.label(m[0], 15, Color(0.45, 0.85, 0.6) if m[1] else Color(1, 0.45, 0.4)))
		mv.add_child(WS.label("   " + m[2], 13, Color(0.6, 0.65, 0.7)))
	note(lay, Vector2(30, 150), "게임 카테고리에 '좀비 출현' · '생존자 시작' 추가\n초록 원 = 좀비가 나오는 곳 (원 안 아무 데나) · 보라 = 보스가 나오는 곳\n하늘색 = 생존자 시작 · 오른쪽에서 이 맵을 좀비 모드로 쓸 수 있는지 바로 확인")
	await shot("1editor", 12)
	lay.queue_free()
	# selected 좀비 출현: its settings (what comes out)
	lay = CanvasLayer.new(); lay.layer = 50; current_scene.add_child(lay)
	me._drawer_open = false; me._layout()
	var sp := PanelContainer.new(); var ss: StyleBoxFlat = WS.sb(Color(0.06, 0.07, 0.09, 1.0), Color(1, 0.55, 0.1), 2, 12)
	ss.content_margin_left = 14; ss.content_margin_right = 14; ss.content_margin_top = 10; ss.content_margin_bottom = 10
	sp.add_theme_stylebox_override("panel", ss); lay.add_child(sp); sp.position = Vector2(1180, 100)
	var sv := VBoxContainer.new(); sv.add_theme_constant_override("separation", 8); sp.add_child(sv)
	sv.add_child(WS.label("선택: 좀비 출현", 18, Color(1, 1, 1)))
	for row in [["나오는 것", [["일반", true], ["보스도", false], ["보스만", false]]], ["넓이", [["작게 2m", false], ["보통 4m", true], ["넓게 8m", false]]], ["시작 웨이브", [["1부터", true], ["3부터", false], ["5부터", false]]]]:
		sv.add_child(WS.label(row[0], 14, Color(0.6, 0.65, 0.7)))
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); sv.add_child(h)
		for b in row[1]:
			var bt: Button = WS.button(b[0], b[1], 14); bt.custom_minimum_size = Vector2(96, 40); h.add_child(bt)
	sv.add_child(WS.label("'시작 웨이브': 뒤쪽 출현 구역은 나중에 열려서\n점점 사방에서 몰려오게 만들 수 있어요", 12, Color(0.6, 0.65, 0.7)))
	note(lay, Vector2(30, 600), "좀비 출현을 고르면: 무엇이 나올지 · 원 크기 · 몇 웨이브부터 열릴지")
	await shot("2settings", 10)
	lay.queue_free()
	# survival sortie: my map in the list
	var it_id: String = me._save()
	change_scene_to_file("res://Menu.tscn")
	for i in 40: await process_frame
	var so: Node = load("res://sortie.gd").new().setup("웨이브 서바이벌", "PvE · 좀비 방어 · 혼자", "res://Main.tscn", "survival")
	current_scene.add_child(so)
	for i in 12: await process_frame
	var grid: Node = null
	for n in so.find_children("*", "Container", true, false):
		if n.get_child_count() >= 2 and n.get_child(0) is Button and (n.get_child(0) as Button).custom_minimum_size == Vector2(240, 162): grid = n
	if grid:
		var mcard: Button = so._map_card({"id": it_id, "name": "내 맵 · 좀비 마당", "en": "제작 맵", "size": "60×60m · 내 맵", "tag": "좀비 서바이벌 · 출현 3곳", "ready": true, "ground": Color("3a3b3d"),
			"rects": [[10, 10, 8, 8, "73e64d"], [82, 8, 8, 8, "73e64d"], [46, 4, 9, 9, "d94de6"], [46, 80, 8, 8, "4dd9ff"], [28, 30, 20, 8, "40444a"], [62, 54, 20, 8, "40444a"]]})
		grid.add_child(mcard); grid.move_child(mcard, 0)
	print("GRID ", grid, " children ", grid.get_child_count() if grid else -1)
	var lay2 := CanvasLayer.new(); lay2.layer = 50; current_scene.add_child(lay2)
	note(lay2, Vector2(760, 30), "웨이브 서바이벌 출격 화면: 좀비 출현 + 생존자 시작이 있는 내 맵이 기본 맵 옆에 떠요 (협동 방에서도 같이)")
	await shot("3sortie", 12)
	quit()
