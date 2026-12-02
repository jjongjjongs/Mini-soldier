extends SceneTree
## mockups for finer moves: (A) tap a handle -> one-step nudge buttons, (B) grid step picker, (C) type a number
var me: Control
var WS
func _initialize() -> void: _run()
func shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/fm_%s.png" % n)
func box(at: Vector2, sz: Vector2, accent := true) -> PanelContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", WS.sb(Color(0.06, 0.07, 0.09, 1.0), Color(1, 0.55, 0.1) if accent else Color(1, 1, 1, 0.3), 2, 14))
	var st: StyleBoxFlat = p.get_theme_stylebox("panel"); st.content_margin_left = 12; st.content_margin_right = 12; st.content_margin_top = 10; st.content_margin_bottom = 10
	p.position = at; p.custom_minimum_size = sz; me.add_child(p); return p
func B(parent: Node, t: String, on := false, fs := 18, w := 64.0, h := 52.0) -> Button:
	var b: Button = WS.button(t, on, fs); b.custom_minimum_size = Vector2(w, h); parent.add_child(b); return b
func L(parent: Node, t: String, fs := 16, col := Color(1, 1, 1)) -> Label:
	var l: Label = WS.label(t, fs, col); parent.add_child(l); return l
func note(at: Vector2, t: String) -> void:
	var p := box(at, Vector2.ZERO, false); var l := L(p, t, 15, Color(1, 0.85, 0.5)); l.add_theme_constant_override("line_spacing", 4)
	p.add_theme_stylebox_override("panel", WS.sb(Color(0, 0, 0, 0.72), Color(1, 0.85, 0.5, 0.6), 1, 10))
	(p.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_left = 12; (p.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_right = 12
	(p.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_top = 8; (p.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_bottom = 8
func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	WS = load("res://workshop_screen.gd")
	var hub: Node = WS.new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("map", "")
	for i in 20: await process_frame
	for c in hub.get_children(): if c.has_method("_gz_geo"): me = c
	for p in [["wall_brick", Vector3(-6, 0, -4)], ["crate", Vector3(5, 0, 3)], ["container", Vector3(1, 0, -1)]]:
		me._target = p[1]; me.add_obj(p[0])
	me._target = Vector3(1, 1, -1); me._dist = 18; me._yaw = 0.7; me._pitch = -0.55; me._place_cam()
	me._drawer_open = false; me._right_open = false; me._layout()
	me._sel = 2; me._update_sel(); me._d["objs"][2][2] = 1.25; me._refresh_obj(2)
	for i in 6: await process_frame
	var g: Dictionary = me._gz_geo()
	var c2: Vector2 = me._G(g["c"]); var ye: Vector2 = me._G(g["y"]); var xe: Vector2 = me._G(g["x"])

	# ---- A: 높이 손잡이를 톡 -> ▲ ▼ (한 칸씩, 꾹 누르면 계속)
	me._gz_mode = "y"; me._process(0); me._gz.queue_redraw()
	var pa := box(ye + Vector2(40, -40), Vector2.ZERO); var va := VBoxContainer.new(); va.add_theme_constant_override("separation", 6); pa.add_child(va)
	B(va, "▲", false, 22, 120, 60); var ha := L(va, "높이 1.25m", 18); ha.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	L(va, "한 칸 5cm", 13, Color(0.7, 0.75, 0.8)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	B(va, "▼", false, 22, 120, 60)
	note(Vector2(40, 520), "높이 화살표(초록)를 끌지 않고 톡 누르면 ▲ ▼ 가 나와요\n누를 때마다 한 칸 · 꾹 누르고 있으면 계속 움직여요\n빨강·파랑 화살표를 톡 누르면 같은 모양으로 ◀ ▶ 가 나와요\n빈 곳을 누르면 닫혀요")
	await shot("A_height")
	for n in me.get_children().slice(-2): n.queue_free()
	me._gz_mode = "x"; me._gz.queue_redraw()
	var dx := (xe - c2).normalized()
	var pb := box(xe + Vector2(-10, 40), Vector2.ZERO); var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 8); pb.add_child(hb)
	B(hb, "◀", false, 22, 66, 60); var vb := VBoxContainer.new(); hb.add_child(vb)
	L(vb, "X +2.05m", 18).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; L(vb, "한 칸 5cm", 13, Color(0.7, 0.75, 0.8)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	B(hb, "▶", false, 22, 66, 60)
	note(Vector2(40, 540), "빨강(X) 화살표를 톡 → ◀ ▶ 로 한 칸씩\n버튼은 화살표 끝 근처에 떠요")
	await shot("A_x")
	for n in me.get_children().slice(-2): n.queue_free()
	me._gz_mode = ""; me._process(0)

	# ---- B: 격자 버튼 -> 단위 고르기
	var gb: Button = me._tool_btns["grid"]; gb.text = "격자 10cm"
	var gp: Vector2 = gb.position
	me._menu.visible = false; me.set_process(false)
	var pc := box(gp + Vector2(-40, 56), Vector2.ZERO); var vc := VBoxContainer.new(); vc.add_theme_constant_override("separation", 6); pc.add_child(vc)
	L(vc, "옮길 때 한 칸 크기", 15, Color(0.75, 0.8, 0.85))
	var hc := HBoxContainer.new(); hc.add_theme_constant_override("separation", 6); vc.add_child(hc)
	for t in [["1m", false], ["50cm", false], ["10cm", true], ["5cm", false], ["1cm", false], ["끔", false]]: B(hc, t[0], t[1], 17, 72, 50)
	L(vc, "높이는 같은 단위의 절반 (10cm → 5cm)", 13, Color(0.7, 0.75, 0.8))
	me._gz_tip = "X +0.30m"; me._gz.queue_redraw()
	note(Vector2(40, 540), "\"격자\" 버튼을 누르면 단위 고르기가 열려요\n끌기 · ▲▼◀▶ 한 칸 · 자세히의 +/- 가 모두 이 단위를 따라요\n바닥 격자 무늬도 고른 단위로 바뀌어요")
	await shot("B_grid")
	for n in me.get_children().slice(-2): n.queue_free()
	gb.text = "격자 1m"; me._gz_tip = ""; me._gz.queue_redraw()

	# ---- C: 자세히 -> 숫자를 눌러 키패드로 입력
	me._right_open = true; me._layout(); me._menu_cols.visible = false
	for i in 4: await process_frame
	var row: Control = null
	for h in me._right.get_children():
		if h is HBoxContainer and h.get_child_count() > 0 and h.get_child(0) is Label and (h.get_child(0) as Label).text == "높이": row = h
	var vl: Label = row.get_child(3); vl.text = "1.25"
	var hl := ColorRect.new(); hl.color = Color(1, 0.55, 0.1, 0.35); me.add_child(hl)
	var rg := vl.get_global_rect(); var inv := me.get_global_transform_with_canvas().affine_inverse()
	hl.position = inv * rg.position - Vector2(4, 4); hl.size = rg.size + Vector2(8, 8)
	var pd := box(Vector2(Vector2(inv * rg.position).x - 230 - 420, 80), Vector2(400, 0))
	var vd := VBoxContainer.new(); vd.add_theme_constant_override("separation", 8); pd.add_child(vd)
	L(vd, "높이 (m) 입력", 17)
	var disp := PanelContainer.new(); disp.add_theme_stylebox_override("panel", WS.sb(Color(1, 1, 1, 0.95), Color(1, 0.55, 0.1), 2, 8)); vd.add_child(disp)
	var dl := L(disp, "1.25|", 28, Color(0.1, 0.1, 0.1)); dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for r in [["7", "8", "9"], ["4", "5", "6"], ["1", "2", "3"], ["-", "0", "."]]:
		var hr := HBoxContainer.new(); hr.add_theme_constant_override("separation", 8); vd.add_child(hr)
		for k in r: B(hr, k, false, 22, 114, 54)
	var hz := HBoxContainer.new(); hz.add_theme_constant_override("separation", 8); vd.add_child(hz)
	B(hz, "지우기", false, 18, 114, 54); B(hz, "취소", false, 18, 114, 54); B(hz, "확인", true, 18, 114, 54)
	note(Vector2(40, 560), "자세히 패널에서 X · 높이 · Z · 회전 숫자를 누르면 키패드가 떠요\n값은 소수 둘째 자리까지 (1.25m) 보여요")
	await shot("C_type")
	quit()
