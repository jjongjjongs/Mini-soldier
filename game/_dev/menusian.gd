extends SceneTree
# 시안: main menu with a live 3D backdrop (A) + info cards (B); soldier bust for the app icon
const ACCENT := Color(1.0, 0.48, 0.10)
const FG := Color(0.92, 0.95, 0.97)
const MUTED := Color(0.55, 0.62, 0.69)
func _initialize() -> void:
	_run()
func _sb(bg: Color, bd: Color, bw: int, r := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = bd; s.set_border_width_all(bw); s.set_corner_radius_all(r)
	s.set_content_margin_all(12); return s
func _lbl(t: String, fs: int, c: Color) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", fs); l.add_theme_color_override("font_color", c); return l
func _backdrop(menu: Control) -> SubViewport:
	var svc := SubViewportContainer.new(); svc.stretch = true
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new(); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(vp)
	menu.add_child(svc); menu.move_child(svc, 1)        # right above the plain background
	var w := Node3D.new(); vp.add_child(w)
	MapBuilder.build("quarter", w)
	var s := Soldier.new(); w.add_child(s); s.setup(Color(0.95, 0.62, 0.24))
	s.position = Vector3(1.0, 0.0, 35.0); s.rotation_degrees.y = 55.0
	s.set_weapon("m4"); s.drive(0.0, true)
	var cam := Camera3D.new(); cam.fov = 36.0; w.add_child(cam); cam.current = true
	cam.position = s.position + Vector3(-4.2, 1.35, 0.3)
	cam.look_at(s.position + Vector3(0.0, 1.05, 0.55), Vector3.UP)
	# darken behind the mode list (right) and the logo (left) so text stays readable
	var g := Gradient.new(); g.set_color(0, Color(0.03, 0.04, 0.05, 0.55)); g.set_color(1, Color(0.03, 0.04, 0.05, 0.92))
	g.add_point(0.45, Color(0.03, 0.04, 0.05, 0.10))
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.width = 256; gt.height = 8
	var tr := TextureRect.new(); tr.texture = gt; tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(tr); menu.move_child(tr, 2)
	return vp
func _cards(menu: Control) -> void:
	for c in menu.get_children():
		if c is Label and (c.text.begins_with("최고") or c.text.begins_with("v6")): c.visible = false
		if c is Label and c.text == "OFFLINE · SOLO OPS": c.position.y = 410
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 10)
	box.position = Vector2(72, 450); box.size = Vector2(380, 160); menu.add_child(box)
	for c in [["오늘의 임무", "헤드샷 10회", 0.4, "4 / 10 · 보상 ◆ 50"], ["최근 기록", "팀 데스매치 · 다운타운", 1.0, "승리 30 : 24 · 처치 9"]]:
		var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.09, 0.11, 0.85), Color(0.17, 0.2, 0.24), 1))
		var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 3); p.add_child(v)
		var h := HBoxContainer.new(); var a := _lbl(c[0], 14, ACCENT); a.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(a)
		h.add_child(_lbl(c[3], 14, MUTED)); v.add_child(h)
		v.add_child(_lbl(c[1], 20, FG))
		if c[0] == "오늘의 임무":
			var pb := ProgressBar.new(); pb.max_value = 1; pb.value = c[2]; pb.show_percentage = false; pb.custom_minimum_size = Vector2(0, 6)
			pb.add_theme_stylebox_override("background", _sb(Color(0.15, 0.18, 0.21), Color(0, 0, 0, 0), 0, 3))
			pb.add_theme_stylebox_override("fill", _sb(ACCENT, ACCENT, 0, 3)); v.add_child(pb)
		box.add_child(p)
	var tag := PanelContainer.new(); tag.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.09, 0.11, 0.8), ACCENT, 1, 18))
	var t := _lbl("M4A1 · 권총 · 대검   장비 ›", 16, FG); tag.add_child(t)
	tag.position = Vector2(560, 640); menu.add_child(tag)
func _run() -> void:
	await process_frame; await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 5: await process_frame
	var menu: Control = current_scene
	_backdrop(menu)
	for i in 60: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/menu_A.png")
	_cards(menu)
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/menu_B.png")
	# soldier bust for the icon (transparent background)
	var vp := SubViewport.new(); vp.size = Vector2i(1024, 1024); vp.own_world_3d = true; vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var s := Soldier.new(); vp.add_child(s); s.setup(Color(0.95, 0.62, 0.24)); s.set_weapon("m4"); s.drive(0.0, true); s.rotation_degrees.y = -15.0
	var cam := Camera3D.new(); cam.fov = 14.0; vp.add_child(cam); cam.current = true
	cam.position = Vector3(0.75, 1.82, -2.7); cam.look_at(Vector3(0.0, 1.62, 0), Vector3.UP)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-35, -160, 0); l.light_energy = 1.3; vp.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-20, -30, 0); l2.light_energy = 0.5; l2.light_color = Color(1.0, 0.7, 0.4); vp.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.78, 0.82); e.ambient_light_energy = 0.8
	we.environment = e; vp.add_child(we)
	for i in 20: await process_frame
	vp.get_texture().get_image().save_png("/tmp/icon_bust.png")
	quit()
