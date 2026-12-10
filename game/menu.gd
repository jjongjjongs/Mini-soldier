extends Control
## Main menu — tactical HUD layout (시안 A). Player card + gold (상단),
## 로고 (좌), 모드 스택 (우), 하단 탭. Launches a mode with a clean run state.

const ACCENT := Color(1.0, 0.48, 0.10)
const PANEL := Color(0.10, 0.13, 0.16)
const PANEL2 := Color(0.12, 0.15, 0.18)
const LINE := Color(0.17, 0.20, 0.24)
const FG := Color(0.92, 0.95, 0.97)
const MUTED := Color(0.55, 0.62, 0.69)
const DIM := Color(0.38, 0.44, 0.50)

var _upd_btn: Button

func _on_update_checked(has_update: bool, latest: int) -> void:
	if _upd_btn == null:
		return
	if has_update:
		_upd_btn.text = Lang.t("● 업데이트 v%d") % latest
		_upd_btn.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	else:
		_upd_btn.text = "⟳ 최신"
		_upd_btn.add_theme_color_override("font_color", MUTED)

func _ready() -> void:
	if Net.solo: Net.leave()
	if Net.active(): call_deferred("add_child", CoopScreen.new())      # after a co-op match: back to the room
	if MapEditor.test_id != "":                                        # after a play test: back into the map editor
		var ws := WorkshopScreen.new(); var me := MapEditor.new(); me.ws_id = MapEditor.test_id
		MapEditor.test_id = ""; MapEditor.test_bots = -1
		ws.tree_exited.connect(func() -> void: if is_inside_tree(): get_tree().change_scene_to_file.call_deferred("res://Menu.tscn"))
		call_deferred("add_child", ws); ws.ready.connect(func() -> void: ws.add_child(me), CONNECT_ONE_SHOT)
	Controls.set_zmode(false)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_backdrop()
	_top_bar()
	_logo()
	_cards()
	_mode_stack()
	_bottom_nav()
	if not Updater.checked.is_connected(_on_update_checked):
		Updater.checked.connect(_on_update_checked)
	Updater.refresh()
	if Backup.is_old_app() and not _moved_seen: _moved_notice()

# ---- the app id changed: an install with the old id is told how to carry its data to the new app (once per launch)
static var _moved_seen := false
const SITE := "https://jjongjjongs.github.io/Mini-soldier/"
func _moved_notice() -> void:
	_moved_seen = true
	var dim := ColorRect.new(); dim.color = Color(0.02, 0.03, 0.04, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT); dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var box := PanelContainer.new()
	box.anchor_left = 0.5; box.anchor_right = 0.5; box.anchor_top = 0.5; box.anchor_bottom = 0.5
	box.offset_left = -330; box.offset_right = 330; box.offset_top = -115; box.offset_bottom = 115
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH; box.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sb := _sb(Color(0.09, 0.12, 0.15), ACCENT, 2, 16); sb.set_content_margin_all(24)
	box.add_theme_stylebox_override("panel", sb)
	dim.add_child(box)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 14); box.add_child(v)
	var t := Label.new(); t.text = "앱이 새로 바뀌었습니다"
	t.add_theme_font_size_override("font_size", 30); t.add_theme_color_override("font_color", ACCENT)
	v.add_child(t)
	var b := Label.new(); b.text = "이 앱은 더 이상 업데이트되지 않습니다.\n설정 › 데이터 › 내보내기를 누른 뒤, 새 미니 솔저를 설치해 불러오기를 누르세요."
	b.add_theme_font_size_override("font_size", 21); b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(600, 0)
	v.add_child(b)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); row.alignment = BoxContainer.ALIGNMENT_END
	for it in [["나중에", ""], ["내보내기", "exp"], ["새 앱 받기", "site"]]:
		var bt := Button.new(); bt.text = it[0]; bt.focus_mode = Control.FOCUS_NONE
		bt.custom_minimum_size = Vector2(150, 50); bt.add_theme_font_size_override("font_size", 22)
		bt.pressed.connect(func() -> void:
			Sfx.play("ui")
			if it[1] == "site": OS.shell_open(SITE); return
			dim.queue_free()
			if it[1] == "exp": Settings.open())
		row.add_child(bt)
	v.add_child(row)

# ---- top bar: avatar + name/level, gold ----
func _top_bar() -> void:
	var ava := _panel(Vector2(36, 26), Vector2(58, 58), PANEL2, ACCENT, 2, 10)
	add_child(ava)
	var ai := Label.new(); ai.text = Profile.nick().left(1).to_upper()
	ai.add_theme_font_size_override("font_size", 30)
	ai.add_theme_color_override("font_color", ACCENT)
	ai.set_anchors_preset(Control.PRESET_FULL_RECT)
	ai.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ai.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ava.add_child(ai)

	var nm := _label(Profile.nick() + "  ›", 26, FG, false); nm.position = Vector2(108, 26); add_child(nm)
	# tap the name (or the avatar) to change it
	for target in [nm, ava]:
		target.mouse_filter = Control.MOUSE_FILTER_STOP
		target.gui_input.connect(func(ev: InputEvent) -> void:
			if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and not ev.pressed:
				_nick_dialog(nm, ai))
	var lv := _label(Profile.title(), 18, ACCENT.lerp(FG, 0.3), false); lv.position = Vector2(110, 58); add_child(lv)

	# gold pill (상점 경제는 2단계 — 자리만)
	var pill := _panel(Vector2(0, 30), Vector2(168, 48), Color(0.08, 0.10, 0.12), LINE, 1, 24)
	pill.anchor_left = 1.0; pill.anchor_right = 1.0
	pill.offset_left = -204; pill.offset_right = -36
	add_child(pill)
	var coin := _panel(Vector2(16, 12), Vector2(24, 24), Color(0.90, 0.68, 0.18), Color(0.66, 0.47, 0.10), 1, 12)
	pill.add_child(coin)
	var gv := _label(str(Missions.coins()), 22, FG, true); gv.position = Vector2(52, 10); pill.add_child(gv)

	# update button (left of gold)
	_upd_btn = Button.new()
	_upd_btn.text = "⟳ 업데이트"; _upd_btn.flat = true; _upd_btn.focus_mode = Control.FOCUS_NONE
	_upd_btn.add_theme_font_size_override("font_size", 20)
	_upd_btn.add_theme_color_override("font_color", MUTED)
	_upd_btn.add_theme_color_override("font_hover_color", FG)
	_upd_btn.anchor_left = 1.0; _upd_btn.anchor_right = 1.0
	_upd_btn.offset_left = -400; _upd_btn.offset_right = -214
	_upd_btn.offset_top = 30; _upd_btn.offset_bottom = 78
	_upd_btn.pressed.connect(func() -> void: Updater.show_dialog())
	add_child(_upd_btn)

# ---- live backdrop: the old quarter with your soldier holding your primary ----
var _bd_cam: Camera3D
var _bd_t := 0.0
const BD_SOLDIER := Vector3(1.0, 0.0, 35.0)

func _backdrop() -> void:
	var svc := SubViewportContainer.new(); svc.stretch = true
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	var vp := SubViewport.new(); vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(vp)
	var w := Node3D.new(); vp.add_child(w)
	MapBuilder.backdrop = true
	MapBuilder.build("quarter", w)
	MapBuilder.backdrop = false
	var s := Soldier.new(); w.add_child(s); s.cosmetic = true; s.body = Profile.equipped("body").substr(5); s.gear = Profile.equipped("gear").substr(5); s.skin = Profile.skin_mats(Profile.equipped("skin")); s.wfx = Profile.equipped("wfx"); s.cfx = Profile.equipped("cfx"); s.fx_preview = true; s.setup(Profile.suit_color(), Profile.kit_color())
	s.position = BD_SOLDIER; s.rotation_degrees.y = 55.0
	s.set_weapon(Controls.loadout[0] if Controls.loadout[0] != "knife" else "m4"); s.drive(0.0, true)
	_bd_cam = Camera3D.new(); _bd_cam.fov = 36.0; w.add_child(_bd_cam); _bd_cam.current = true
	_place_cam()
	# shade the sides so the logo / cards (left) and the mode list (right) stay readable
	var g := Gradient.new(); g.set_color(0, Color(0.03, 0.04, 0.05, 0.62)); g.set_color(1, Color(0.03, 0.04, 0.05, 0.92))
	g.add_point(0.42, Color(0.03, 0.04, 0.05, 0.10))
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.width = 256; gt.height = 8
	var tr := TextureRect.new(); tr.texture = gt; tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)

func _place_cam() -> void:
	var a := sin(_bd_t * 0.18) * 0.35            # slow sway around the soldier
	var off := Vector3(-4.2 * cos(a), 1.35 + sin(_bd_t * 0.13) * 0.06, 0.3 - 4.2 * sin(a) * 0.5)
	_bd_cam.position = BD_SOLDIER + off
	_bd_cam.look_at(BD_SOLDIER + Vector3(0.0, 1.05, 0.55), Vector3.UP)

func _process(dt: float) -> void:
	if _bd_cam:
		_bd_t += dt
		_place_cam()

# ---- logo (left) ----
func _logo() -> void:
	var k1 := _label("MINI", 58, FG, true); k1.position = Vector2(72, 190); add_child(k1)
	var k2 := _label("SOLDIER", 58, ACCENT, true); k2.position = Vector2(72, 254); add_child(k2)
	var dog := _label("OFFLINE · SOLO OPS", 18, MUTED, true); dog.position = Vector2(78, 332); add_child(dog)
	var ver := _label("v%d · %s" % [int(ProjectSettings.get_setting("application/config/build_code", 0)), str(ProjectSettings.get_setting("application/config/version", ""))], 16, DIM, false)
	ver.position = Vector2(78, 360); add_child(ver)

# ---- cards (bottom left): today's missions + last match ----
func _cards() -> void:
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 10)
	box.position = Vector2(72, 396); box.custom_minimum_size = Vector2(400, 0); add_child(box)
	var ms := Missions.today()
	var done := 0
	for x in ms: if x["done"]: done += 1
	var p := _card_panel(); box.add_child(p)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 4); p.add_child(v)
	var h := HBoxContainer.new()
	var t := _label("오늘의 임무", 15, ACCENT, false); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(t)
	h.add_child(_label(Lang.t("%d / %d 완료") % [done, ms.size()], 14, MUTED, false)); v.add_child(h)
	for x in ms:
		var r := HBoxContainer.new(); r.add_theme_constant_override("separation", 8)
		var nm := _label(("✓ " if x["done"] else "") + String(x["text"]), 17, Color(0.45, 0.85, 0.6) if x["done"] else FG, false)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(nm)
		r.add_child(_label("%d/%d" % [int(x["have"]), int(x["goal"])], 15, MUTED, false))
		r.add_child(_label("◆%d" % int(x["coin"]), 15, Color(0.95, 0.75, 0.3), false))
		v.add_child(r)
		var pb := ProgressBar.new(); pb.max_value = float(x["goal"]); pb.value = float(x["have"]); pb.show_percentage = false
		pb.custom_minimum_size = Vector2(0, 4)
		pb.add_theme_stylebox_override("background", _sb(Color(0.15, 0.18, 0.21), Color(0, 0, 0, 0), 0, 2))
		pb.add_theme_stylebox_override("fill", _sb(Color(0.45, 0.85, 0.6) if x["done"] else ACCENT, Color(0, 0, 0, 0), 0, 2))
		v.add_child(pb)
	var last := Missions.last()
	var p2 := _card_panel(); box.add_child(p2)
	var v2 := VBoxContainer.new(); v2.add_theme_constant_override("separation", 2); p2.add_child(v2)
	var h2 := HBoxContainer.new()
	var t2 := _label("최근 기록", 15, ACCENT, false); t2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h2.add_child(t2)
	h2.add_child(_label(Lang.t("최고 웨이브 %d · 처치 %d") % [Controls.best_wave, Controls.best_kills], 14, MUTED, false)); v2.add_child(h2)
	if last.is_empty():
		v2.add_child(_label("아직 기록이 없습니다 — 첫 판을 시작해 보세요", 17, MUTED, false))
	else:
		v2.add_child(_label("%s · %s" % [Lang.t(String(last["mode"])), Lang.t(String(last["map"]))], 18, FG, false))
		v2.add_child(_label(String(last["result"]), 15, MUTED, false))

func _card_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := _sb(Color(0.07, 0.09, 0.11, 0.86), LINE, 1, 12); sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	return p

# ---- 싱글 / 멀티 (right): two cards, each opens its own screen ----
func _mode_stack() -> void:
	_side_card(-600, true, "SOLO", "싱글", "혼자서 · 봇과 함께 · 인터넷 없이",
		[["웨이브 서바이벌", "좀비"], ["데스매치 · 팀전 · 폭파", "봇"], ["훈련 · 미니게임", ""]], "싱글 플레이 ›",
		func() -> void: add_child(SingleScreen.new()))
	_side_card(-314, false, "MULTI", "멀티", "같은 와이파이 · 핫스팟 친구와",
		[["협동 서바이벌", "2~6명"], ["데스매치", "최대 12명"], ["팀 데스매치 · 폭파", "6 vs 6"]], "방 만들기 · 참가 ›",
		func() -> void: add_child(CoopScreen.new()))

func _side_card(x: float, primary: bool, kicker: String, title: String, sub: String, rows: Array, go: String, open: Callable) -> void:
	var p := Button.new(); p.focus_mode = Control.FOCUS_NONE
	p.anchor_left = 1.0; p.anchor_right = 1.0; p.offset_left = x; p.offset_right = x + 274
	p.anchor_bottom = 1.0; p.offset_top = 112; p.offset_bottom = -82
	var bg := Color(0.16, 0.11, 0.05, 0.96) if primary else Color(0.086, 0.11, 0.133, 0.95)
	for k in ["normal", "hover", "pressed"]: p.add_theme_stylebox_override(k, _sb(bg, ACCENT if primary else LINE, 2 if primary else 1, 16))
	add_child(p)
	var k1 := _label(kicker, 14, ACCENT, false); k1.position = Vector2(22, 18); p.add_child(k1)
	var t := _label(title, 38, FG, true); t.position = Vector2(20, 38); p.add_child(t)
	var s := _label(sub, 14, MUTED, false); s.position = Vector2(22, 94); p.add_child(s)
	for i in rows.size():
		var r: Array = rows[i]
		var y := 134 + i * 42
		var a := _label(String(r[0]), 18, FG, false); a.position = Vector2(22, y); p.add_child(a)
		if String(r[1]) != "":
			var b := _label(String(r[1]), 13, MUTED, false); b.position = Vector2(30 + a.get_minimum_size().x, y + 5); p.add_child(b)
		var ln := ColorRect.new(); ln.color = Color(1, 1, 1, 0.07); ln.position = Vector2(22, y + 34); ln.size = Vector2(230, 1)
		ln.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(ln)
	var gb := Panel.new(); gb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gb.anchor_top = 1.0; gb.anchor_bottom = 1.0; gb.anchor_right = 1.0; gb.offset_left = 20; gb.offset_right = -20; gb.offset_top = -78; gb.offset_bottom = -20
	gb.add_theme_stylebox_override("panel", _sb(ACCENT if primary else Color(0.15, 0.19, 0.23), ACCENT if primary else Color(0.15, 0.19, 0.23), 0, 12))
	p.add_child(gb)
	var gl := _label(go, 21, Color(0.1, 0.06, 0.02) if primary else FG, true)
	gl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; gb.add_child(gl)
	p.pressed.connect(func() -> void: Sfx.play("ui"); open.call())

# ---- bottom nav ----
func _bottom_nav() -> void:
	var bar := HBoxContainer.new()
	bar.anchor_left = 0.0; bar.anchor_right = 1.0; bar.anchor_top = 1.0; bar.anchor_bottom = 1.0
	bar.offset_left = 40; bar.offset_right = -40; bar.offset_top = -64; bar.offset_bottom = -12
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 10)
	add_child(bar)
	for i in ["출격", "상점", "장비", "제작", "기록", "설정"]:
		var b := Button.new(); b.text = i; b.flat = true; b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 22)
		b.add_theme_color_override("font_color", FG if i == "출격" else DIM)
		b.add_theme_color_override("font_hover_color", FG)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i == "설정":
			b.pressed.connect(func() -> void: Sfx.play("ui"); Settings.open())
		elif i == "장비":
			b.add_theme_color_override("font_color", ACCENT)
			b.pressed.connect(func() -> void: Sfx.play("ui"); add_child(LoadoutScreen.new()))
		elif i == "상점":
			b.add_theme_color_override("font_color", ACCENT)
			b.pressed.connect(func() -> void:
				Sfx.play("ui")
				var sh := ShopScreen.new()
				sh.tree_exited.connect(func() -> void:     # rebuild: coins + what the soldier wears
					if is_inside_tree(): get_tree().change_scene_to_file.call_deferred("res://Menu.tscn"))
				add_child(sh))
		elif i == "제작":
			b.add_theme_color_override("font_color", ACCENT)
			b.pressed.connect(func() -> void:
				Sfx.play("ui")
				var ws := WorkshopScreen.new()
				ws.tree_exited.connect(func() -> void:     # rebuild: the soldier may wear a new skin
					if is_inside_tree(): get_tree().change_scene_to_file.call_deferred("res://Menu.tscn"))
				add_child(ws))
		elif i == "기록":
			b.add_theme_color_override("font_color", ACCENT)
			b.pressed.connect(func() -> void: Sfx.play("ui"); add_child(RecordsScreen.new()))
		else:
			b.pressed.connect(func() -> void: Sfx.play("ui"))
		bar.add_child(b)

# ---- helpers ----
func _nick_dialog(nm: Label, ai: Label) -> void:
	Sfx.play("ui")
	var sheet := Control.new(); sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(sheet)
	var bg := ColorRect.new(); bg.color = Color(0, 0, 0, 0.6); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP; sheet.add_child(bg)
	var p := _panel(Vector2.ZERO, Vector2(520, 250), Color(0.09, 0.12, 0.15), LINE, 1, 16)
	p.anchor_left = 0.5; p.anchor_right = 0.5; p.anchor_top = 0.28; p.anchor_bottom = 0.28   # high: keyboard below
	p.offset_left = -260; p.offset_right = 260; p.offset_top = -40; p.offset_bottom = 210
	sheet.add_child(p)
	var t := _label("닉네임", 28, ACCENT, true); t.position = Vector2(24, 18); p.add_child(t)
	var hint := _label("2~12자", 16, DIM, false); hint.position = Vector2(130, 28); p.add_child(hint)
	var le := LineEdit.new(); le.text = Profile.nick(); le.max_length = 12
	le.position = Vector2(24, 76); le.size = Vector2(472, 58); le.add_theme_font_size_override("font_size", 26)
	le.select_all_on_focus = true
	p.add_child(le)
	var close := func() -> void: sheet.queue_free()
	var save := func(_x = null) -> void:
		if Profile.set_nick(le.text):
			nm.text = Profile.nick() + "  ›"; ai.text = Profile.nick().left(1).to_upper()
			Sfx.play("ui"); sheet.queue_free()
		else:
			hint.text = "2~12자로 입력하세요"; hint.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	le.text_submitted.connect(save)
	for b in [["취소", 24.0, close], ["확인", 264.0, save]]:
		var bt := Button.new(); bt.text = b[0]; bt.position = Vector2(b[1], 160); bt.size = Vector2(232, 62)
		bt.add_theme_font_size_override("font_size", 24); bt.focus_mode = Control.FOCUS_NONE
		bt.pressed.connect(b[2]); p.add_child(bt)
	le.grab_focus.call_deferred()

func _label(txt: String, size: int, col: Color, bold: bool) -> Label:
	var l := Label.new(); l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _panel(pos: Vector2, sz: Vector2, bg: Color, border: Color, bw: int, rad: int) -> Panel:
	var p := Panel.new()
	p.position = pos; p.size = sz
	p.add_theme_stylebox_override("panel", _sb(bg, border, bw, rad))
	return p

func _sb(bg: Color, border: Color, bw: int, rad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(bw); s.border_color = border
	s.set_corner_radius_all(rad)
	return s
