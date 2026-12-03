extends SceneTree
# 시안: bomb-mode prep loadout panel (mock UI built here only)
const ACCENT := Color(1.0, 0.48, 0.10)
const FG := Color(0.92, 0.95, 0.97)
const MUTED := Color(0.54, 0.60, 0.66)
func _initialize() -> void:
	_run()
func _sb(bg: Color, bd: Color, bw: int, r := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = bd; s.set_border_width_all(bw); s.set_corner_radius_all(r)
	s.set_content_margin_all(8); return s
func _lbl(t: String, fs: int, c: Color) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", fs); l.add_theme_color_override("font_color", c); return l
func _card(id: String, on: bool) -> Control:
	var w: Dictionary = Weapons.get_w(id)
	var p := PanelContainer.new(); p.custom_minimum_size = Vector2(150, 92)
	p.add_theme_stylebox_override("panel", _sb(Color(0.118, 0.086, 0.051) if on else Color(0.07, 0.09, 0.11), ACCENT if on else Color(0.17, 0.2, 0.24), 2 if on else 1))
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 2); p.add_child(v)
	v.add_child(_lbl(w["name"], 18, FG))
	v.add_child(_lbl(w["cls"] + (" · %d발" % int(w["mag"]) if int(w.get("mag", 0)) > 0 else ""), 12, MUTED))
	var bars: Array = w.get("bars", [5, 5])
	for k in 2:
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 4)
		row.add_child(_lbl(["위력", "연사"][k], 11, MUTED))
		var bg := ColorRect.new(); bg.color = Color(0.15, 0.18, 0.21); bg.custom_minimum_size = Vector2(90, 5)
		bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fg := ColorRect.new(); fg.color = ACCENT if on else Color(0.7, 0.75, 0.8); fg.size = Vector2(9.0 * float(bars[k]), 5); bg.add_child(fg)
		row.add_child(bg); v.add_child(row)
	return p
func _panel(t_left: float) -> Control:
	var root_c := Control.new(); root_c.set_anchors_preset(Control.PRESET_FULL_RECT); root_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pan := PanelContainer.new()
	pan.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.08, 0.10, 0.94), Color(0.18, 0.22, 0.26), 1, 16))
	pan.anchor_left = 0.5; pan.anchor_right = 0.5; pan.anchor_top = 1.0; pan.anchor_bottom = 1.0
	pan.offset_left = -545; pan.offset_right = 545; pan.offset_top = -350; pan.offset_bottom = -18
	root_c.add_child(pan)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); pan.add_child(v)
	var head := HBoxContainer.new()
	var tt := _lbl("장비 교체", 28, FG); tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; head.add_child(tt)
	head.add_child(_lbl("라운드 시작까지 %d초" % int(t_left), 20, Color(1.0, 0.72, 0.38)))
	var ok := Button.new(); ok.text = "  확인  "; ok.add_theme_font_size_override("font_size", 20)
	for k in ["normal", "hover", "pressed"]: ok.add_theme_stylebox_override(k, _sb(ACCENT, ACCENT, 0))
	ok.add_theme_color_override("font_color", Color(0.08, 0.05, 0.02)); head.add_child(ok)
	v.add_child(head)
	var bar := ProgressBar.new(); bar.max_value = 12; bar.value = t_left; bar.show_percentage = false; bar.custom_minimum_size = Vector2(0, 8)
	bar.add_theme_stylebox_override("background", _sb(Color(0.04, 0.06, 0.08), Color(0.17, 0.2, 0.24), 1, 4))
	bar.add_theme_stylebox_override("fill", _sb(ACCENT, ACCENT, 0, 4)); v.add_child(bar)
	for rowset in [[["주무기", Weapons.ORDER_PRIMARY, "m4"]], [["보조", Weapons.ORDER_SECONDARY, "pistol"], ["근접", Weapons.ORDER_MELEE, "knife"]]]:
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8)
		for row in rowset:
			var l := _lbl(row[0], 18, MUTED); l.custom_minimum_size = Vector2(70, 0); l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; h.add_child(l)
			for id in row[1]: h.add_child(_card(id, id == row[2]))
		v.add_child(h)
	var hint := _lbl("고른 무기는 이번 라운드부터 적용 · 탄창은 가득 찬 상태로 시작 · 출격 장비에도 저장", 14, MUTED); v.add_child(hint)
	return root_c
func _chip() -> Control:
	var b := Button.new(); b.text = "  🔧 장비 교체 · 9초  "
	b.text = "  장비 교체  9초  "; b.add_theme_font_size_override("font_size", 22)
	for k in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(k, _sb(Color(0.118, 0.086, 0.051, 0.92), ACCENT, 2, 22))
	b.add_theme_color_override("font_color", FG)
	b.anchor_left = 0.5; b.anchor_right = 0.5; b.anchor_top = 0.0
	b.offset_left = -120; b.offset_right = 120; b.offset_top = 150; b.offset_bottom = 200
	return b
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "quarter"; C.reset()
	change_scene_to_file("res://BombMode.tscn")
	for i in 40: await process_frame
	var sc = current_scene
	sc.t = 9.0
	C.shop_open = true      # the real panel hides the fight HUD like the upgrade shop
	var cl := CanvasLayer.new(); cl.layer = 60; root.add_child(cl)
	cl.add_child(_panel(9.0))
	for i in 10: await process_frame
	sc.t = 9.0
	root.get_viewport().get_texture().get_image().save_png("/tmp/arm_open.png")
	cl.get_child(0).queue_free()
	C.shop_open = false
	cl.add_child(_chip())
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/arm_closed.png")
	quit()
