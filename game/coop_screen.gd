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
	var ip := Net.lan_ip(); var ts := Net.ts_ip()
	var net := _label("내 네트워크: %s%s" % [ip if ip != "" else ("없음" if ts != "" else "연결 안 됨 (와이파이 / 핫스팟 확인)"), ("  · Tailscale %s" % ts) if ts != "" else ""], 13, MUTED if ip != "" or ts != "" else Color(1, 0.55, 0.45))
	net.position = Vector2(18, 440); c1.add_child(net)

	var c2 := _panel(Vector2(464, 84), Vector2(788, 480)); _body.add_child(c2)
	var h2 := _label("근처 방", 20, FG); h2.position = Vector2(16, 12); c2.add_child(h2)
	var h2s := _label("자동으로 찾는 중… ●", 13, GREEN); h2s.position = Vector2(92, 18); c2.add_child(h2s)
	var sc := ScrollContainer.new(); sc.position = Vector2(16, 50); sc.size = Vector2(756, 300); c2.add_child(sc)
	_rooms_box = VBoxContainer.new(); _rooms_box.custom_minimum_size = Vector2(740, 0); _rooms_box.add_theme_constant_override("separation", 8)
	sc.add_child(_rooms_box)
	var sep := ColorRect.new(); sep.color = LINE; sep.position = Vector2(16, 368); sep.size = Vector2(756, 1); c2.add_child(sep)
	var cl := _label("목록에 없으면 방 코드\n(Tailscale: 5글자 · 주소)", 15, MUTED); cl.position = Vector2(16, 384); c2.add_child(cl)
	_code_edit = LineEdit.new(); _code_edit.placeholder_text = "코드 / 100.x.x.x"; _code_edit.max_length = 40
	_code_edit.position = Vector2(250, 384); _code_edit.size = Vector2(200, 48)
	_code_edit.add_theme_font_size_override("font_size", 24)
	_code_edit.add_theme_stylebox_override("normal", _sb(CARD, LINE, 1, 8))
	_code_edit.add_theme_stylebox_override("focus", _sb(CARD, ACCENT, 1, 8))
	c2.add_child(_code_edit)
	var jb := _small_btn("참가", Vector2(466, 384), Vector2(100, 48)); c2.add_child(jb)
	jb.pressed.connect(func() -> void:
		Sfx.play("ui")
		if Net.join_code(_code_edit.text): _msg.text = "연결 중…"
		else: _msg.text = "방 코드를 확인해 주세요 (와이파이 4글자 · Tailscale 5글자 또는 100.x 주소)")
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
	var st: Dictionary = Net.settings
	var m: String = st.get("mode", "coop")
	var title := "%s 의 방" % String(Net.lobby.get(1, {}).get("name", "방장")) if Net.lobby.has(1) else "방"
	_top("‹ 나가기", "협동 모드 · 대기실", title, ("방 코드 %s%s" % [Net.room_code(), ("  · Tailscale %s (%s)" % [Net.ts_code(), Net.ts_ip()]) if Net.ts_ip() != "" else ""]) if host else "방 코드 -", func() -> void: Sfx.play("ui"); Net.leave(); _show_home())
	# bot difficulty (top right): host opens the picker, others see it
	var db := _small_btn("봇 난이도 · %s ▾" % _diff_name(String(st.get("diff", "reg"))), Vector2(0, 0), Vector2(250, 48))
	db.anchor_left = 1.0; db.anchor_right = 1.0; db.offset_left = -278; db.offset_right = -28; db.offset_top = 18; db.offset_bottom = 66
	db.disabled = not host
	db.pressed.connect(_diff_popup)
	_body.add_child(db)
	# --- modes
	var cm := _panel(Vector2(28, 84), Vector2(236, 330)); _body.add_child(cm)
	var mh := _label("모드", 18, FG); mh.position = Vector2(14, 10); cm.add_child(mh)
	var mhs := _label("방장이 선택", 12, MUTED); mhs.position = Vector2(62, 16); cm.add_child(mhs)
	var mi := 0
	for k in ["coop", "dm", "tdm", "bomb"]:
		var md: Dictionary = Net.MODES[k]
		var b := _card_btn(Vector2(12, 42 + mi * 58), Vector2(212, 52), k == m)
		var nl := _label(String(md["name"]), 16, FG if md["ready"] else MUTED); nl.position = Vector2(12, 4); b.add_child(nl)
		var sl := _label(String(md["sub"]) if md["ready"] else "준비 중 · 곧 추가", 11, MUTED); sl.position = Vector2(12, 28); b.add_child(sl)
		b.disabled = not host or not md["ready"]
		var kk: String = k
		b.pressed.connect(func() -> void: Sfx.play("ui"); Net.set_opt("mode", kk))
		cm.add_child(b); mi += 1
	var chg := _small_btn("내 장비 변경 ›", Vector2(12, 278), Vector2(212, 40)); cm.add_child(chg)
	chg.pressed.connect(func() -> void:
		Sfx.play("ui")
		Controls.set_zmode(m == "coop")
		var lo := LoadoutScreen.new()
		lo.tree_exited.connect(func() -> void:
			if Net.is_host(): Net.set_opt("diff", String(Net.settings["diff"]))
			else: Net.set_ready(_ready_me))
		add_child(lo))
	# --- players: two teams, or the co-op squad + its settings
	var ids := Net.lobby.keys(); ids.sort()
	if Net.teams() == 2:
		for t in 2:
			_team_panel(t, Vector2(276 + t * 494, 84), Vector2(482, 330), ids)
	elif m == "dm":                                   # free for all: up to 12, two columns of 6
		for c in 2: _ffa_panel(c * 6, Vector2(276 + c * 494, 84), Vector2(482, 330), ids)
	else:
		_team_panel(0, Vector2(276, 84), Vector2(482, 330), ids)
		var c2 := _panel(Vector2(770, 84), Vector2(482, 330)); _body.add_child(c2)
		var h2 := _label("작전 설정", 18, FG); h2.position = Vector2(14, 10); c2.add_child(h2)
		var wl := _label("웨이브", 13, MUTED); wl.position = Vector2(14, 44); c2.add_child(wl)
		for wi in WAVES.size():
			var w: Array = WAVES[wi]
			var b := _card_btn(Vector2(14 + (wi % 2) * 230, 66 + (wi / 2) * 50), Vector2(220, 44), int(st.get("waves", 10)) == int(w[0]))
			var bl := _label(String(w[1]), 16, FG); bl.position = Vector2(12, 10); b.add_child(bl)
			var rl := _label(String(w[2]), 12, Color(1, 0.6, 0.3)); rl.position = Vector2(130, 14); b.add_child(rl)
			b.disabled = not host
			var wv: int = w[0]
			b.pressed.connect(func() -> void: Sfx.play("ui"); Net.set_opt("waves", wv))
			c2.add_child(b)
		var n := Net.count()
		var sc: Array = SCALE[clampi(n, 1, 6)]
		var box := Panel.new(); box.position = Vector2(14, 176); box.size = Vector2(454, 70); box.add_theme_stylebox_override("panel", _sb(CARD, Color(0.35, 0.25, 0.12), 1, 10)); c2.add_child(box)
		var bt := _label("인원 자동 보정 · 지금 %d명 (AI 포함)" % n, 15, Color(1, 0.65, 0.35)); bt.position = Vector2(12, 6); box.add_child(bt)
		var bd := _label("좀비 수 ×%.1f · 체력 ×%.2f · 보스 체력도 함께 증가" % [sc[0], sc[1]], 12, MUTED); bd.position = Vector2(12, 36); box.add_child(bd)
		var box2 := Panel.new(); box2.position = Vector2(14, 254); box2.size = Vector2(454, 62); box2.add_theme_stylebox_override("panel", _sb(CARD, LINE, 1, 10)); c2.add_child(box2)
		var rd2 := _label("쓰러지면 동료(AI 포함)가 2.5초 옆에 있으면 부활 · 모두 쓰러지면 패배\n포인트는 전원 똑같이 · 강화 상점은 각자", 12, MUTED); rd2.position = Vector2(12, 8); box2.add_child(rd2)
	# --- maps: one row along the bottom, scrolls sideways
	var strip := _panel(Vector2(28, 424), Vector2(1224, 210)); _body.add_child(strip)
	var maps := SortieScreen.maps_for(Net.mode_kind(m))
	var sh := _label("맵", 18, FG); sh.position = Vector2(14, 8); strip.add_child(sh)
	var shs := _label("%d개 · 옆으로 밀어서 더 보기" % maps.size(), 12, MUTED); shs.position = Vector2(44, 14); strip.add_child(shs)
	var sc2 := ScrollContainer.new(); sc2.position = Vector2(12, 38); sc2.size = Vector2(1200, 168)
	sc2.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip.add_child(sc2)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12); sc2.add_child(row)
	var keep_sel := Controls.sel_map
	Controls.sel_map = String(st.get("map", ""))          # (the card highlights Controls.sel_map)
	for mp in maps:
		var b := SortieScreen.card(Net.mode_kind(m), mp, func(id: String) -> void: Net.set_opt("map", id))
		if not host: b.disabled = true
		row.add_child(b)
	Controls.sel_map = keep_sel
	# --- bottom: ready / start
	var note := _label("\"이 팀으로\"로 팀 이동 · 빈 자리의 AI 버튼으로 봇 추가 (방장) · 봇 난이도는 우측 상단", 13, MUTED)
	note.anchor_top = 1.0; note.anchor_bottom = 1.0; note.offset_left = 30; note.offset_top = -62; _body.add_child(note)
	var go := Button.new(); go.focus_mode = Control.FOCUS_NONE
	go.anchor_left = 1.0; go.anchor_right = 1.0; go.anchor_top = 1.0; go.anchor_bottom = 1.0
	go.offset_left = -330; go.offset_right = -28; go.offset_top = -78; go.offset_bottom = -26
	go.add_theme_font_size_override("font_size", 22)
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

## one team's column: its players, its AI (host: ✕ 빼기), empty slots (host: ＋ AI), and "이 팀으로"
func _team_panel(t: int, pos: Vector2, size: Vector2, ids: Array) -> void:
	var host := Net.is_host()
	var two := Net.teams() == 2
	var p := _panel(pos, size); _body.add_child(p)
	var names := ["블루", "레드"]
	var tcol: Color = [Color(0.35, 0.65, 1.0), Color(1.0, 0.42, 0.35)][t] if two else FG
	var humans: Array = ids.filter(func(id) -> bool: return int(Net.lobby[id].get("team", 0)) == t)
	var nb := 0
	for b in Net.bots(): if int(b["team"]) == t: nb += 1
	var h := _label(("■ " + names[t]) if two else "대원", 18, tcol); h.position = Vector2(14, 10); p.add_child(h)
	var hs := _label("사람 %d · AI %d · 최대 %d" % [humans.size(), nb, Net.cap()], 12, MUTED); hs.position = Vector2(14 + h.get_minimum_size().x + 10, 16); p.add_child(hs)
	if two and int(Net.lobby.get(Net.me(), {}).get("team", 0)) != t:
		var jb := _small_btn("이 팀으로 ⇄", Vector2(size.x - 134, 8), Vector2(120, 32)); jb.add_theme_font_size_override("font_size", 14); p.add_child(jb)
		jb.pressed.connect(func() -> void: Sfx.play("ui"); Net.join_team(t))
	var rows := Net.cap()
	var rh := minf(42.0, (size.y - 50.0) / float(rows))
	for k in rows:
		var row := Panel.new(); row.position = Vector2(12, 44 + k * rh); row.size = Vector2(size.x - 24, rh - 6); p.add_child(row)
		var y := (rh - 6 - 18) * 0.5
		if k < humans.size():
			var e: Dictionary = Net.lobby[humans[k]]
			row.add_theme_stylebox_override("panel", _sb(CARD, LINE, 1, 8))
			var av := _avatar(String(e["name"]).substr(0, 1), AV_COLS[ids.find(humans[k]) % 6], Vector2(8, (rh - 6 - 26) * 0.5), 26.0); row.add_child(av)
			var n := _label(String(e["name"]) + ("  (나)" if humans[k] == Net.me() else "") + ("  방장" if humans[k] == 1 else ""), 15, FG); n.position = Vector2(44, y - 1); row.add_child(n)
			var rd: bool = e.get("ready", false)
			var tg := _label("준비" if rd else "대기", 13, GREEN if rd else Color(0.88, 0.66, 0.41)); tg.position = Vector2(row.size.x - 50, y); row.add_child(tg)
		elif k < humans.size() + nb:
			row.add_theme_stylebox_override("panel", _sb(CARD, LINE, 1, 8))
			var av2 := _avatar("AI", MUTED, Vector2(8, (rh - 6 - 26) * 0.5), 26.0); row.add_child(av2)
			var n2 := _label("봇 · %s" % _diff_name(String(Net.settings.get("diff", "reg"))), 15, Color(0.75, 0.8, 0.85)); n2.position = Vector2(44, y - 1); row.add_child(n2)
			if host:
				var x := _small_btn("✕ 빼기", Vector2(row.size.x - 86, (rh - 6 - 26) * 0.5), Vector2(78, 26)); x.add_theme_font_size_override("font_size", 12)
				x.add_theme_color_override("font_color", MUTED)
				for kk in ["normal", "hover", "pressed"]: x.add_theme_stylebox_override(kk, _sb(Color(0, 0, 0, 0), LINE, 1, 7))
				x.pressed.connect(func() -> void: Sfx.play("ui"); Net.remove_bot(t)); row.add_child(x)
		else:
			row.add_theme_stylebox_override("panel", _sb(Color(0, 0, 0, 0), LINE, 1, 8))
			var e2 := _label("빈 자리", 14, Color(0.4, 0.44, 0.48)); e2.position = Vector2(14, y); row.add_child(e2)
			if host:
				var ai := _small_btn("＋ AI", Vector2(row.size.x - 86, (rh - 6 - 26) * 0.5), Vector2(78, 26)); ai.add_theme_font_size_override("font_size", 13)
				ai.pressed.connect(func() -> void: Sfx.play("ui"); Net.add_bot(t)); row.add_child(ai)

## 데스매치: everyone in one list (people first, then AI, then free slots), shown as two columns of 6
func _ffa_panel(first: int, pos: Vector2, size: Vector2, ids: Array) -> void:
	var host := Net.is_host()
	var p := _panel(pos, size); _body.add_child(p)
	var nb := Net.bots().size()
	var h := _label("참가자 %d~%d" % [first + 1, first + 6], 18, FG); h.position = Vector2(14, 10); p.add_child(h)
	if first == 0:
		var hs := _label("사람 %d · AI %d · 최대 %d" % [ids.size(), nb, Net.cap()], 12, MUTED); hs.position = Vector2(14 + h.get_minimum_size().x + 10, 16); p.add_child(hs)
	var rh := 46.0
	for k in 6:
		var i := first + k
		var row := Panel.new(); row.position = Vector2(12, 44 + k * rh); row.size = Vector2(size.x - 24, rh - 6); p.add_child(row)
		var y := (rh - 6 - 18) * 0.5
		if i < ids.size():
			var e: Dictionary = Net.lobby[ids[i]]
			row.add_theme_stylebox_override("panel", _sb(CARD, LINE, 1, 8))
			row.add_child(_avatar(String(e["name"]).substr(0, 1), AV_COLS[i % 6], Vector2(8, (rh - 6 - 26) * 0.5), 26.0))
			var n := _label(String(e["name"]) + ("  (나)" if ids[i] == Net.me() else "") + ("  방장" if ids[i] == 1 else ""), 15, FG); n.position = Vector2(44, y - 1); row.add_child(n)
			var rd: bool = e.get("ready", false)
			var tg := _label("준비" if rd else "대기", 13, GREEN if rd else Color(0.88, 0.66, 0.41)); tg.position = Vector2(row.size.x - 50, y); row.add_child(tg)
		elif i < ids.size() + nb:
			row.add_theme_stylebox_override("panel", _sb(CARD, LINE, 1, 8))
			row.add_child(_avatar("AI", MUTED, Vector2(8, (rh - 6 - 26) * 0.5), 26.0))
			var n2 := _label("봇 · %s" % _diff_name(String(Net.settings.get("diff", "reg"))), 15, Color(0.75, 0.8, 0.85)); n2.position = Vector2(44, y - 1); row.add_child(n2)
			if host:
				var x := _small_btn("✕ 빼기", Vector2(row.size.x - 86, (rh - 6 - 26) * 0.5), Vector2(78, 26)); x.add_theme_font_size_override("font_size", 12)
				x.add_theme_color_override("font_color", MUTED)
				for kk in ["normal", "hover", "pressed"]: x.add_theme_stylebox_override(kk, _sb(Color(0, 0, 0, 0), LINE, 1, 7))
				x.pressed.connect(func() -> void: Sfx.play("ui"); Net.remove_bot(0)); row.add_child(x)
		else:
			row.add_theme_stylebox_override("panel", _sb(Color(0, 0, 0, 0), LINE, 1, 8))
			var e2 := _label("빈 자리", 14, Color(0.4, 0.44, 0.48)); e2.position = Vector2(14, y); row.add_child(e2)
			if host:
				var ai := _small_btn("＋ AI", Vector2(row.size.x - 86, (rh - 6 - 26) * 0.5), Vector2(78, 26)); ai.add_theme_font_size_override("font_size", 13)
				ai.pressed.connect(func() -> void: Sfx.play("ui"); Net.add_bot(0)); row.add_child(ai)

## bot difficulty picker (host)
func _diff_popup() -> void:
	Sfx.play("ui")
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.55); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _body.add_child(dim)
	var pop := _panel(Vector2(0, 0), Vector2(380, 330)); pop.anchor_left = 1.0; pop.anchor_right = 1.0
	pop.offset_left = -408; pop.offset_right = -28; pop.offset_top = 74; pop.offset_bottom = 404
	pop.add_theme_stylebox_override("panel", _sb(PANEL, ACCENT, 1, 12)); _body.add_child(pop)
	var h := _label("봇 난이도", 18, FG); h.position = Vector2(14, 10); pop.add_child(h)
	var hs := _label("방에 있는 모든 AI에 적용", 12, MUTED); hs.position = Vector2(104, 16); pop.add_child(hs)
	var desc := {"rookie": "느리게 반응 · 길게 갈기고 반동 못 잡음", "reg": "엄폐물에서 싸움 · 끊어 쏨", "vet": "내밀어 쏘고 숨어서 장전 · 소리를 들음", "elite": "머리를 노림 · 자리를 바꾸고 우회함"}
	var cols := {"rookie": Color(0.18, 0.82, 0.54), "reg": Color(0.35, 0.65, 1.0), "vet": Color(1.0, 0.6, 0.24), "elite": Color(1.0, 0.35, 0.29)}
	var close := func() -> void: dim.queue_free(); pop.queue_free()
	dim.gui_input.connect(func(ev: InputEvent) -> void: if ev is InputEventMouseButton and ev.pressed: close.call())
	for i in DIFFS.size():
		var d: Array = DIFFS[i]
		var b := _card_btn(Vector2(14, 44 + i * 68), Vector2(352, 60), String(Net.settings.get("diff", "reg")) == d[0])
		var sq := ColorRect.new(); sq.color = cols[d[0]]; sq.position = Vector2(12, 12); sq.size = Vector2(12, 12); sq.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(sq)
		var nl := _label(String(d[1]), 17, FG); nl.position = Vector2(32, 4); b.add_child(nl)
		var dl := _label(String(desc[d[0]]), 12, MUTED); dl.position = Vector2(14, 34); b.add_child(dl)
		var dv: String = d[0]
		b.pressed.connect(func() -> void: Sfx.play("ui"); Net.set_opt("diff", dv); close.call())
		pop.add_child(b)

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

func _avatar(ch: String, c: Color, pos: Vector2, sz := 40.0) -> Control:
	var p := Panel.new(); p.position = pos; p.size = Vector2(sz, sz)
	p.add_theme_stylebox_override("panel", _sb(Color(0, 0, 0, 0), c, 2, 8 if sz > 30 else 6))
	var l := _label(ch.to_upper(), int(sz * 0.45) if ch.length() == 1 else int(sz * 0.38), c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(sz, sz); p.add_child(l)
	return p
