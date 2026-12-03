extends SceneTree
# 시안: 상점 (cosmetics bought with mission coins) and 기록 (career stats)
const ACCENT := Color(1.0, 0.48, 0.10)
const FG := Color(0.92, 0.95, 0.97)
const MUTED := Color(0.55, 0.62, 0.69)
const PANEL := Color(0.063, 0.082, 0.102)
const CARD := Color(0.051, 0.071, 0.086)
const LINE := Color(0.133, 0.165, 0.196)
func _initialize() -> void:
	_run()
func _sb(bg: Color, bd: Color, bw: int, r := 12, m := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = bd; s.set_border_width_all(bw); s.set_corner_radius_all(r)
	s.set_content_margin_all(m); return s
func _lbl(t: String, fs: int, c: Color) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", fs); l.add_theme_color_override("font_color", c); return l
func _panel(pos: Vector2, sz: Vector2, parent: Control) -> PanelContainer:
	var p := PanelContainer.new(); p.position = pos; p.size = sz; p.add_theme_stylebox_override("panel", _sb(PANEL, LINE, 1, 14, 14)); parent.add_child(p); return p
func _screen(title: String, sub: String) -> Control:
	var c := Control.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new(); bg.color = Color(0.043, 0.055, 0.071); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); c.add_child(bg)
	var back := Button.new(); back.text = "‹ 메뉴"; back.add_theme_font_size_override("font_size", 20); back.position = Vector2(28, 18); back.size = Vector2(110, 48)
	back.add_theme_stylebox_override("normal", _sb(Color(0, 0, 0, 0), LINE, 1)); c.add_child(back)
	var t := _lbl(title, 28, FG); t.position = Vector2(156, 14); c.add_child(t)
	var s := _lbl(sub, 15, MUTED); s.position = Vector2(158, 60); c.add_child(s)
	var pill := PanelContainer.new(); pill.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.10, 0.12), LINE, 1, 22, 10))
	pill.add_child(_lbl("◆ 340", 22, Color(1.0, 0.8, 0.35))); pill.position = Vector2(1400, 20); c.add_child(pill)
	return c
func _preview(parent: Control, pos: Vector2, sz: Vector2, tint: Color, gun_tint: Color) -> void:
	var svc := SubViewportContainer.new(); svc.stretch = true; svc.position = pos; svc.size = sz; parent.add_child(svc)
	var vp := SubViewport.new(); vp.own_world_3d = true; vp.transparent_bg = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; svc.add_child(vp)
	var cam := Camera3D.new(); cam.fov = 34.0; vp.add_child(cam)
	cam.position = Vector3(-1.5, 1.25, -2.6); cam.look_at_from_position(cam.position, Vector3(0.0, 0.95, -0.1))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, -150, 0); vp.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-30, 30, 0); l2.light_energy = 0.6; vp.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.8, 0.82, 0.86); we.environment = e; vp.add_child(we)
	var s := Soldier.new(); vp.add_child(s); s.setup(tint); s.set_weapon("ak"); s.drive(0.0, true)
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		if (mi as Node).get_path().get_concatenated_names().contains("ak") or String(mi.get_parent().name).begins_with("Sketchfab") : pass
	await_gun(s, gun_tint)
func await_gun(s: Soldier, c: Color) -> void:
	# tint the weapon model (gold finish) once it exists
	await process_frame
	if s._wmodel:
		for mi in s._wmodel.find_children("*", "MeshInstance3D", true, false):
			var m := StandardMaterial3D.new(); m.albedo_color = c; m.metallic = 0.8; m.roughness = 0.3
			(mi as MeshInstance3D).material_override = m
func _item(name: String, price: String, col: Color, state: String) -> Control:
	var b := PanelContainer.new(); b.custom_minimum_size = Vector2(196, 150)
	var on := state == "equipped"
	var pv := state == "preview"
	b.add_theme_stylebox_override("panel", _sb(Color(0.118, 0.086, 0.051) if on else CARD, ACCENT if on else (Color(1, 1, 1, 0.85) if pv else LINE), 2 if (on or pv) else 1, 12, 10))
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 6); b.add_child(v)
	var sw := ColorRect.new(); sw.color = col; sw.custom_minimum_size = Vector2(0, 62); v.add_child(sw)
	if name.contains("타이거") or name.contains("디지털"):
		for k in 6:
			var st := ColorRect.new(); st.color = col.darkened(0.45); st.size = Vector2(14, 62); st.position = Vector2(12 + k * 30, 0); sw.add_child(st)
	v.add_child(_lbl(name, 17, FG))
	var tag: String = {"equipped": "장착 중", "owned": "보유 · 누르면 장착", "buy": price, "preview": price + " · 미리보기"}[state]
	v.add_child(_lbl(tag, 15, Color(0.45, 0.85, 0.6) if state in ["equipped", "owned"] else Color(1.0, 0.8, 0.35)))
	return b
func _run() -> void:
	await process_frame; await process_frame
	# ---------------- 상점
	var sh := _screen("상점", "임무로 모은 ◆ 코인으로 외형을 꾸밉니다 · 능력치에는 영향 없음")
	root.add_child(sh)
	var cats := _panel(Vector2(28, 96), Vector2(220, 600), sh)
	var cv := VBoxContainer.new(); cv.add_theme_constant_override("separation", 8); cats.add_child(cv)
	for i in 4:
		var t: String = ["병사 위장복", "무기 도색", "헬멧·고글", "칭호"][i]
		var b := Button.new(); b.text = t; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(190, 56)
		b.add_theme_font_size_override("font_size", 19)
		b.add_theme_stylebox_override("normal", _sb(Color(0.118, 0.086, 0.051) if i == 0 else CARD, ACCENT if i == 0 else LINE, 2 if i == 0 else 1))
		cv.add_child(b)
	cv.add_child(_lbl("\n오늘의 임무 3개를 모두 깨면\n하루 ◆ 120~180", 14, MUTED))
	var grid_p := _panel(Vector2(264, 96), Vector2(840, 600), sh)
	var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10); grid_p.add_child(g)
	for it in [["기본 주황", "", Color(0.95, 0.62, 0.24), "equipped"], ["사막", "◆ 120", Color(0.78, 0.68, 0.48), "owned"], ["숲 위장", "◆ 150", Color(0.36, 0.45, 0.28), "preview"],
			["도시 회색", "◆ 150", Color(0.52, 0.55, 0.58), "buy"], ["야간 남색", "◆ 200", Color(0.18, 0.22, 0.34), "buy"], ["타이거 줄무늬", "◆ 300", Color(0.95, 0.55, 0.18), "buy"],
			["디지털 블루", "◆ 300", Color(0.30, 0.45, 0.68), "buy"], ["설원 흰색", "◆ 250", Color(0.86, 0.88, 0.90), "buy"]]:
		g.add_child(_item(it[0], it[1], it[2], it[3]))
	var pv := _panel(Vector2(1120, 96), Vector2(412, 600), sh)
	var pvv := Control.new(); pv.add_child(pvv)
	_preview(sh, Vector2(1140, 120), Vector2(372, 420), Color(0.36, 0.45, 0.28), Color(0.85, 0.66, 0.20))
	var nm := _lbl("숲 위장  +  AK 금장", 22, FG); nm.position = Vector2(1140, 548); sh.add_child(nm)
	var buy := Button.new(); buy.text = "◆ 150  구매"; buy.add_theme_font_size_override("font_size", 24)
	for k in ["normal", "hover", "pressed"]: buy.add_theme_stylebox_override(k, _sb(ACCENT, ACCENT, 0))
	buy.add_theme_color_override("font_color", Color(0.08, 0.05, 0.02)); buy.position = Vector2(1140, 600); buy.size = Vector2(372, 64); sh.add_child(buy)
	for i in 40: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/sian_shop_tab.png")
	sh.queue_free()
	# ---------------- 기록
	var rc := _screen("기록", "이 기기에 저장된 전적 · 오프라인")
	root.add_child(rc)
	var top := HBoxContainer.new(); top.position = Vector2(28, 96); top.add_theme_constant_override("separation", 12); rc.add_child(top)
	for st in [["총 판수", "86"], ["승률", "57%"], ["처치", "1,204"], ["K/D", "1.42"], ["헤드샷 비율", "31%"], ["플레이 시간", "11시간 40분"]]:
		var p := PanelContainer.new(); p.custom_minimum_size = Vector2(240, 96); p.add_theme_stylebox_override("panel", _sb(PANEL, LINE, 1, 14, 14))
		var v := VBoxContainer.new(); p.add_child(v); v.add_child(_lbl(st[0], 15, MUTED)); v.add_child(_lbl(st[1], 32, FG)); top.add_child(p)
	var modes := _panel(Vector2(28, 208), Vector2(560, 488), rc)
	var mv := VBoxContainer.new(); mv.add_theme_constant_override("separation", 10); modes.add_child(mv)
	mv.add_child(_lbl("모드별", 20, FG))
	for r in [["웨이브 서바이벌", "최고 웨이브 5 · 클리어 3회", 0.6], ["데스매치", "22판 · 1위 9회 · 처치 412", 0.41], ["팀 데스매치", "31판 · 승리 19 · 처치 498", 0.61], ["폭파미션", "14판 · 승리 8 · 설치 11 · 해체 6", 0.57], ["훈련", "쓰러뜨린 표적 640 · 헤드샷 38%", 0.0]]:
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10)
		var a := _lbl(r[0], 18, FG); a.custom_minimum_size = Vector2(170, 0); h.add_child(a)
		var b := _lbl(r[1], 15, MUTED); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
		if r[2] > 0.0:
			var bar := ProgressBar.new(); bar.max_value = 1; bar.value = r[2]; bar.show_percentage = false; bar.custom_minimum_size = Vector2(80, 8)
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bar.add_theme_stylebox_override("background", _sb(Color(0.15, 0.18, 0.21), Color(0, 0, 0, 0), 0, 4, 0))
			bar.add_theme_stylebox_override("fill", _sb(ACCENT, ACCENT, 0, 4, 0)); h.add_child(bar)
		mv.add_child(h)
	var weap := _panel(Vector2(604, 208), Vector2(420, 488), rc)
	var wv := VBoxContainer.new(); wv.add_theme_constant_override("separation", 8); weap.add_child(wv)
	wv.add_child(_lbl("무기별 처치", 20, FG))
	for r in [["AK-47", 402], ["M4A1", 311], ["볼트 저격총", 188], ["MP5", 120], ["권총", 96], ["펌프 샷건", 54], ["대검", 33]]:
		var h := HBoxContainer.new(); var a := _lbl(r[0], 16, FG); a.custom_minimum_size = Vector2(120, 0); h.add_child(a)
		var bar := ColorRect.new(); bar.color = ACCENT; bar.custom_minimum_size = Vector2(220.0 * r[1] / 402.0, 12); bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(bar)
		h.add_child(_lbl("  %d" % r[1], 15, MUTED)); wv.add_child(h)
	var rec := _panel(Vector2(1040, 208), Vector2(492, 488), rc)
	var rv := VBoxContainer.new(); rv.add_theme_constant_override("separation", 6); rec.add_child(rv)
	rv.add_child(_lbl("최근 경기", 20, FG))
	for r in [["승리", "팀 데스매치 · 다운타운", "30 : 24 · 처치 9", true], ["패배", "폭파미션 · 구도심", "5 : 7 · 처치 14", false], ["1위", "데스매치 · 사막 시장", "처치 20", true], ["클리어", "웨이브 · 교도소", "웨이브 5 · 처치 66", true], ["패배", "팀 데스매치 · 항구", "22 : 30 · 처치 7", false], ["승리", "폭파미션 · 항만 창고", "7 : 4 · 처치 18", true]]:
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10)
		var tag := PanelContainer.new(); tag.add_theme_stylebox_override("panel", _sb(Color(0.13, 0.30, 0.20) if r[3] else Color(0.32, 0.13, 0.12), Color(0, 0, 0, 0), 0, 6, 4))
		var tl := _lbl(r[0], 14, FG); tl.custom_minimum_size = Vector2(46, 0); tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tag.add_child(tl); h.add_child(tag)
		var a := _lbl(r[1], 16, FG); a.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(a)
		h.add_child(_lbl(r[2], 14, MUTED)); rv.add_child(h)
	for i in 20: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/sian_records_tab.png")
	quit()
