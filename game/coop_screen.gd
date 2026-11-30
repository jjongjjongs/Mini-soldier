class_name CoopScreen
extends Control
## 협동 서바이벌 lobby (시안: 방 만들기 / 근처 방 / 방 코드 -> 대기실).
## Home page: create a room (this phone hosts) or join one found on the LAN, or type the 4-letter code.
## Room page: up to 6 players with their loadouts and ready flags; the host picks map / zombie strength / waves;
## everyone can change their own loadout; the host starts when everyone is ready.

const ACCENT := Color(1.0, 0.48, 0.10)
const PANEL := Color(0.063, 0.082, 0.102)
const CARD := Color(0.051, 0.071, 0.086)
const LINE := Color(0.122, 0.149, 0.176)
const SEL_BG := Color(0.118, 0.086, 0.051)
const FG := Color(0.92, 0.95, 0.97)
const MUTED := Color(0.54, 0.60, 0.66)
const GREEN := Color(0.45, 0.85, 0.6)
const AV_COLS := [Color(1.0, 0.55, 0.2), Color(0.35, 0.65, 1.0), Color(0.45, 0.85, 0.6), Color(0.84, 0.55, 1.0), Color(1.0, 0.82, 0.3), Color(1.0, 0.45, 0.5)]
const DIFFS := [["rookie", "신병"], ["reg", "정규"], ["vet", "베테랑"], ["elite", "엘리트"]]
const WAVES := [[5, "5 웨이브", "◆160"], [10, "10 웨이브", "◆350"], [15, "15 웨이브", "◆600"], [0, "무한", "15 이후 +40↑"]]
## head-count scaling shown in the room (WaveManager applies the same table)
const SCALE := {1: [1.0, 1.0], 2: [1.5, 1.1], 3: [2.0, 1.2], 4: [2.4, 1.35], 5: [2.8, 1.45], 6: [3.2, 1.55]}

var _page := ""
var _body: Control
var _msg: Label
var _rooms_box: VBoxContainer
var _code_edit: LineEdit
var _ready_me := false

func _ready() -> void:
	Controls.set_zmode(true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new(); bg.color = Color(0.043, 0.055, 0.071)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)
	_msg = _label("", 16, Color(1.0, 0.55, 0.45)); _msg.anchor_top = 1.0; _msg.anchor_bottom = 1.0
	_msg.offset_left = 30; _msg.offset_top = -60; add_child(_msg)
	Net.lobby_changed.connect(func() -> void: if _page == "room": _show_room() elif Net.active() and _page == "home": _show_room())
	Net.rooms_changed.connect(func() -> void: if _page == "home": _fill_rooms())
	Net.failed.connect(func(m: String) -> void: _msg.text = m; _show_home())
	Net.left.connect(func(m: String) -> void: _msg.text = m; if _page == "room": _show_home())
	if Net.active(): _show_room()
	else: _show_home()

func _exit_tree() -> void:
	Net.browse_stop()

# ------------------------------------------------------------------ home
func _show_home() -> void:
	_page = "home"
	_clear()
	_top("‹ 메뉴", "CO-OP · 협동", "협동 서바이벌", "2~6명 · 근거리", func() -> void: Sfx.play("ui"); queue_free())
	var c1 := _panel(Vector2(28, 84), Vector2(420, 480)); _body.add_child(c1)
	var h := _label("방 만들기", 20, FG); h.position = Vector2(16, 12); c1.add_child(h)
	var hs := _label("내 폰이 방장", 13, MUTED); hs.position = Vector2(112, 18); c1.add_child(hs)
	var mk := _card_btn(Vector2(16, 50), Vector2(388, 170), true)
	c1.add_child(mk)
	var plus := _label("＋", 52, ACCENT); plus.position = Vector2(170, 22); mk.add_child(plus)
	var mt := _label("새 방 만들기", 22, FG); mt.position = Vector2(130, 96); mk.add_child(mt)
	var ms := _label("맵 · 좀비 강도 · 웨이브는 방장이 정해요", 13, MUTED); ms.position = Vector2(84, 132); mk.add_child(ms)
	mk.pressed.connect(func() -> void:
		Sfx.play("ui")
		if Net.host_room(): _show_room())
	var info := _label("• 친구 폰이 같은 와이파이에 있거나\n• 내 폰의 핫스팟에 연결되어 있으면 돼요\n• 인터넷 데이터는 쓰지 않아요\n• 최대 6명 · 인원에 맞춰 좀비가 강해져요", 15, MUTED)
	info.position = Vector2(18, 240); c1.add_child(info)
	var ip := Net.lan_ip()
	var net := _label("내 네트워크: %s" % (ip if ip != "" else "연결 안 됨 (와이파이 / 핫스팟 확인)"), 13, MUTED if ip != "" else Color(1, 0.55, 0.45))
	net.position = Vector2(18, 440); c1.add_child(net)

	var c2 := _panel(Vector2(464, 84), Vector2(788, 480)); _body.add_child(c2)
	var h2 := _label("근처 방", 20, FG); h2.position = Vector2(16, 12); c2.add_child(h2)
	var h2s := _label("자동으로 찾는 중… ●", 13, GREEN); h2s.position = Vector2(92, 18); c2.add_child(h2s)
	var sc := ScrollContainer.new(); sc.position = Vector2(16, 50); sc.size = Vector2(756, 300); c2.add_child(sc)
	_rooms_box = VBoxContainer.new(); _rooms_box.custom_minimum_size = Vector2(740, 0); _rooms_box.add_theme_constant_override("separation", 8)
	sc.add_child(_rooms_box)
	var sep := ColorRect.new(); sep.color = LINE; sep.position = Vector2(16, 368); sep.size = Vector2(756, 1); c2.add_child(sep)
	var cl := _label("목록에 안 보이면 방 코드 입력", 15, MUTED); cl.position = Vector2(16, 396); c2.add_child(cl)
	_code_edit = LineEdit.new(); _code_edit.placeholder_text = "_ _ _ _"; _code_edit.max_length = 4
	_code_edit.position = Vector2(250, 384); _code_edit.size = Vector2(200, 48)
	_code_edit.add_theme_font_size_override("font_size", 24)
	_code_edit.add_theme_stylebox_override("normal", _sb(CARD, LINE, 1, 8))
	_code_edit.add_theme_stylebox_override("focus", _sb(CARD, ACCENT, 1, 8))
	c2.add_child(_code_edit)
	var jb := _small_btn("참가", Vector2(466, 384), Vector2(100, 48)); c2.add_child(jb)
	jb.pressed.connect(func() -> void:
		Sfx.play("ui")
		if Net.join_code(_code_edit.text): _msg.text = "연결 중…"
		else: _msg.text = "방 코드를 확인해 주세요 (4글자)")
	Net.browse_start()
	_fill_rooms()

func _fill_rooms() -> void:
	if _rooms_box == null or not is_instance_valid(_rooms_box): return
	for c in _rooms_box.get_children(): c.queue_free()
	if Net.rooms.is_empty():
		var e := _label("아직 찾은 방이 없어요. 친구가 방을 만들면 여기에 떠요.", 15, MUTED); _rooms_box.add_child(e)
		return
	var i := 0
	for ip in Net.rooms:
		var r: Dictionary = Net.rooms[ip]
		var row := Panel.new(); row.custom_minimum_size = Vector2(740, 62)
		row.add_theme_stylebox_override("panel", _sb(CARD, LINE, 1, 10)); _rooms_box.add_child(row)
		row.add_child(_avatar(String(r.get("name", "?")).substr(0, 1), AV_COLS[i % 6], Vector2(12, 11)))
		var n := _label(String(r.get("name", "방")), 18, FG); n.position = Vector2(66, 8); row.add_child(n)
		var sub := _label("%s · %s · %s" % [SortieScreen.map_name(String(r.get("map", ""))), _diff_name(String(r.get("diff", "reg"))), _wave_name(int(r.get("waves", 10)))], 13, MUTED)
		sub.position = Vector2(66, 34); row.add_child(sub)
		var full := int(r.get("count", 1)) >= Net.MAX_PLAYERS or bool(r.get("playing", false))
		var cnt := _label("%d / %d명%s" % [int(r.get("count", 1)), Net.MAX_PLAYERS, " · 진행 중" if r.get("playing", false) else ""], 14, MUTED if full else Color(0.88, 0.66, 0.41))
		cnt.position = Vector2(470, 20); row.add_child(cnt)
		if not full:
			var b := _small_btn("참가 ›", Vector2(624, 10), Vector2(100, 42)); row.add_child(b)
			var to_ip: String = ip
			b.pressed.connect(func() -> void: Sfx.play("ui"); _msg.text = "연결 중…"; Net.join(to_ip))
		i += 1

# ------------------------------------------------------------------ room
func _show_room() -> void:
	_page = "room"
	Net.browse_stop()
	_clear()
	var host := Net.is_host()
	var title := "%s 의 방" % String(Net.lobby.get(1, {}).get("name", "방장")) if Net.lobby.has(1) else "방"
	_top("‹ 나가기", "CO-OP · 대기실", title, "방 코드 %s" % (Net.room_code() if host else ""), func() -> void: Sfx.play("ui"); Net.leave(); _show_home())
	# players
	var c1 := _panel(Vector2(28, 84), Vector2(470, 480)); _body.add_child(c1)
	var h := _label("대원", 20, FG); h.position = Vector2(16, 12); c1.add_child(h)
	var hc := _label("%d / %d명" % [Net.lobby.size(), Net.MAX_PLAYERS], 13, MUTED); hc.position = Vector2(66, 18); c1.add_child(hc)
	var ids := Net.lobby.keys(); ids.sort()
	for k in Net.MAX_PLAYERS:
		var row := Panel.new(); row.position = Vector2(16, 48 + k * 70); row.size = Vector2(438, 62)
		c1.add_child(row)
		if k >= ids.size():
			row.add_theme_stylebox_override("panel", _sb(Color(0, 0, 0, 0), LINE, 1, 10))
			var e := _label("＋ 빈 자리", 15, Color(0.35, 0.39, 0.42)); e.position = Vector2(176, 18); row.add_child(e)
			continue
		var p: Dictionary = Net.lobby[ids[k]]
		row.add_theme_stylebox_override("panel", _sb(CARD, LINE, 1, 10))
		row.add_child(_avatar(String(p["name"]).substr(0, 1), AV_COLS[k % 6], Vector2(12, 11)))
		var n := _label(String(p["name"]) + ("  (나)" if ids[k] == Net.me() else ""), 18, FG); n.position = Vector2(66, 6); row.add_child(n)
		if ids[k] == 1:
			var hb := _label("방장", 11, Color(1, 0.7, 0.36)); hb.position = Vector2(66 + n.get_minimum_size().x + 8, 12); row.add_child(hb)
		var load: Array = p.get("load", [])
		var lt := " · ".join(load.slice(0, 3).map(func(w): return String(Weapons.get_w(String(w)).get("name", w)) if String(w) != "" else "-"))
		var sub := _label(lt, 13, MUTED); sub.position = Vector2(66, 34); row.add_child(sub)
		var rd: bool = p.get("ready", false)
		var tag := _label("준비" if rd else "대기", 14, GREEN if rd else Color(0.88, 0.66, 0.41)); tag.position = Vector2(386, 20); row.add_child(tag)
	# settings
	var c2 := _panel(Vector2(514, 84), Vector2(738, 480)); _body.add_child(c2)
	var h2 := _label("작전 설정", 20, FG); h2.position = Vector2(16, 12); c2.add_child(h2)
	var h2s := _label("방장만 바꿀 수 있어요" if not host else "탭해서 바꾸기", 13, MUTED); h2s.position = Vector2(112, 18); c2.add_child(h2s)
	var s: Dictionary = Net.settings
	var cols := [["맵", [["ruins", "폐허 도심"], ["reststop", "폐휴게소"]], "map"], ["좀비 강도 · 기준", DIFFS, "diff"], ["웨이브", WAVES, "waves"]]
	for ci in cols.size():
		var col: Array = cols[ci]
		var x := 16 + ci * 238
		var cl := _label(col[0], 13, MUTED); cl.position = Vector2(x, 48); c2.add_child(cl)
		var opts: Array = col[1]
		for oi in opts.size():
			var o: Array = opts[oi]
			var sel: bool = str(s.get(col[2], "")) == str(o[0])
			var b := _card_btn(Vector2(x, 70 + oi * 50), Vector2(226, 44), sel)
			var bl := _label(String(o[1]), 16, FG); bl.position = Vector2(12, 10); b.add_child(bl)
			if o.size() > 2:
				var rl := _label(String(o[2]), 12, Color(1, 0.6, 0.3)); rl.position = Vector2(150, 14); b.add_child(rl)
			b.disabled = not host
			var key: String = col[2]; var val = o[0]
			b.pressed.connect(func() -> void:
				Sfx.play("ui")
				var ns := Net.settings.duplicate(); ns[key] = val
				Net.set_settings(String(ns["map"]), String(ns["diff"]), int(ns["waves"])))
			c2.add_child(b)
	var n := Net.lobby.size()
	var sc: Array = SCALE[clampi(n, 1, 6)]
	var box := Panel.new(); box.position = Vector2(16, 290); box.size = Vector2(440, 96); box.add_theme_stylebox_override("panel", _sb(CARD, Color(0.35, 0.25, 0.12), 1, 10)); c2.add_child(box)
	var bt := _label("인원 자동 보정 · 지금 %d명" % n, 16, Color(1, 0.65, 0.35)); bt.position = Vector2(12, 8); box.add_child(bt)
	var bd := _label("좀비 수 ×%.1f · 체력 ×%.2f · 보스 체력도 함께 증가\n참가·이탈하면 다음 웨이브부터 바로 다시 계산" % [sc[0], sc[1]], 13, MUTED); bd.position = Vector2(12, 36); box.add_child(bd)
	var box2 := Panel.new(); box2.position = Vector2(470, 290); box2.size = Vector2(252, 96); box2.add_theme_stylebox_override("panel", _sb(CARD, LINE, 1, 10)); c2.add_child(box2)
	var rt := _label("쓰러지면", 16, FG); rt.position = Vector2(12, 8); box2.add_child(rt)
	var rd2 := _label("동료가 2.5초 옆에 있으면 부활\n모두 쓰러지면 패배 · 포인트는 전원 똑같이", 12, MUTED); rd2.position = Vector2(12, 36); box2.add_child(rd2)
	var chg := _small_btn("내 장비 변경 ›", Vector2(16, 404), Vector2(706, 56)); c2.add_child(chg)
	chg.pressed.connect(func() -> void:
		Sfx.play("ui")
		var lo := LoadoutScreen.new()
		lo.tree_exited.connect(func() -> void:
			if Net.is_host(): Net.set_settings(String(Net.settings["map"]), String(Net.settings["diff"]), int(Net.settings["waves"]))
			else: Net.set_ready(_ready_me))
		add_child(lo))
	# bottom: ready / start
	var note := _label("대원은 각자 자기 장비로 출전 · 방장이 \"출격\"을 누르면 전원 동시에 시작", 14, MUTED)
	note.anchor_top = 1.0; note.anchor_bottom = 1.0; note.offset_left = 30; note.offset_top = -92; _body.add_child(note)
	var go := Button.new(); go.focus_mode = Control.FOCUS_NONE
	go.anchor_left = 1.0; go.anchor_right = 1.0; go.anchor_top = 1.0; go.anchor_bottom = 1.0
	go.offset_left = -330; go.offset_right = -28; go.offset_top = -110; go.offset_bottom = -50
	go.add_theme_font_size_override("font_size", 24)
	if host:
		var waiting: Array = []
		for id in ids:
			if not Net.lobby[id]["ready"]: waiting.append(String(Net.lobby[id]["name"]))
		go.text = "출격 ›" if waiting.is_empty() else "출격 · %s 대기 중" % ", ".join(waiting)
		go.disabled = not waiting.is_empty()
		go.pressed.connect(func() -> void: Sfx.play("ui"); Net.start_match())
	else:
		go.text = "준비 취소" if _ready_me else "준비 완료"
		go.pressed.connect(func() -> void: Sfx.play("ui"); _ready_me = not _ready_me; Net.set_ready(_ready_me))
	var on := not go.disabled
	for k in ["normal", "hover", "pressed", "disabled"]:
		go.add_theme_stylebox_override(k, _sb(ACCENT if on else Color(0.23, 0.17, 0.1), ACCENT if on else Color(0.3, 0.22, 0.13), 1, 10))
	go.add_theme_color_override("font_color", Color(0.1, 0.06, 0.02) if on else Color(0.62, 0.48, 0.35))
	go.add_theme_color_override("font_disabled_color", Color(0.62, 0.48, 0.35))
	_body.add_child(go)

static func _diff_name(d: String) -> String:
	for x in DIFFS: if x[0] == d: return x[1]
	return d
static func _wave_name(w: int) -> String:
	return "무한" if w == 0 else "%d 웨이브" % w

# ------------------------------------------------------------------ widgets
func _clear() -> void:
	if _body: _body.queue_free()
	_body = Control.new(); _body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body); move_child(_msg, -1)

func _top(back_txt: String, eyebrow: String, title: String, sub: String, on_back: Callable) -> void:
	var back := Button.new(); back.text = back_txt; back.focus_mode = Control.FOCUS_NONE
	back.position = Vector2(28, 18); back.size = Vector2(118, 48); back.add_theme_font_size_override("font_size", 20)
	for k in ["normal", "hover", "pressed"]: back.add_theme_stylebox_override(k, _sb(Color(0, 0, 0, 0), Color(0.17, 0.2, 0.235), 1, 10))
	back.pressed.connect(on_back); _body.add_child(back)
	var e := _label(eyebrow, 13, MUTED); e.position = Vector2(166, 16); _body.add_child(e)
	var t := _label(title, 28, FG); t.position = Vector2(164, 34); _body.add_child(t)
	var s := _label(sub, 16, MUTED); s.position = Vector2(176 + t.get_minimum_size().x, 46); _body.add_child(s)

func _label(t: String, size: int, c: Color) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _sb(bg: Color, border: Color, bw: int, r: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = border
	s.set_border_width_all(bw); s.set_corner_radius_all(r); return s

func _panel(pos: Vector2, size: Vector2) -> Panel:
	var p := Panel.new(); p.position = pos; p.size = size
	p.add_theme_stylebox_override("panel", _sb(PANEL, LINE, 1, 12)); return p

func _card_btn(pos: Vector2, size: Vector2, sel: bool) -> Button:
	var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.position = pos; b.size = size
	for k in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(k, _sb(SEL_BG if sel else CARD, ACCENT if sel else LINE, 1, 10))
	return b

func _small_btn(t: String, pos: Vector2, size: Vector2) -> Button:
	var b := Button.new(); b.text = t; b.focus_mode = Control.FOCUS_NONE; b.position = pos; b.size = size
	b.add_theme_font_size_override("font_size", 18); b.add_theme_color_override("font_color", Color(1.0, 0.6, 0.3))
	for k in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(k, _sb(Color(0, 0, 0, 0), ACCENT, 1, 8))
	return b

func _avatar(ch: String, c: Color, pos: Vector2) -> Control:
	var p := Panel.new(); p.position = pos; p.size = Vector2(40, 40)
	p.add_theme_stylebox_override("panel", _sb(Color(0, 0, 0, 0), c, 2, 8))
	var l := _label(ch.to_upper(), 18, c); l.position = Vector2(12, 6); p.add_child(l)
	return p
