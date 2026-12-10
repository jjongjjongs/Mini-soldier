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

# ------------------------------------------------------------------ home (멀티 플레이)
var _new_mode := "coop"
const MODE_ICON := {"coop": "survival", "dm": "dm", "tdm": "team", "bomb": "bomb"}

func _show_home() -> void:
	_page = "home"
	_clear()
	_top("‹ 로비", "MULTI", "멀티 플레이", "같은 와이파이 · 핫스팟 · Tailscale", func() -> void: Sfx.play("ui"); queue_free())
	var vs := get_viewport_rect().size
	var h := vs.y - 92 - 24
	var lw := roundf((vs.x - 72) * 0.42)
	var c1 := _panel(Vector2(28, 92), Vector2(lw, h)); _body.add_child(c1)
	var hd := _label("방 만들기", 20, FG); hd.position = Vector2(18, 14); c1.add_child(hd)
	var hs := _label("모드를 고르고 만들면 내 폰이 방장", 13, MUTED); hs.position = Vector2(112, 20); c1.add_child(hs)
	var bw := (lw - 36 - 10) / 2.0
	var i := 0
	for k in ["coop", "dm", "tdm", "bomb"]:
		var md: Dictionary = Net.MODES[k]
		var on: bool = k == _new_mode
		var b := _card_btn(Vector2(18 + (i % 2) * (bw + 10), 52 + (i / 2) * 100), Vector2(bw, 90), on)
		if on: for kk in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(kk, _sb(SEL_BG, ACCENT, 2, 12))
		var ic := ModeIcon.new(); ic.kind = MODE_ICON[k]; ic.col = ACCENT if on else Color(0.85, 0.9, 0.95)
		ic.position = Vector2(10, 8); ic.size = Vector2(34, 34); ic.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(ic)
		var nl := _label(String(md["name"]), 19, FG); nl.position = Vector2(14, 42); b.add_child(nl)
		var sl := _label(String(md["sub"]), 12, MUTED); sl.position = Vector2(14, 66); b.add_child(sl)
		if on:
			var ck := _label("✓", 18, ACCENT); ck.position = Vector2(bw - 30, 8); b.add_child(ck)
		var kk2: String = k
		b.pressed.connect(func() -> void: Sfx.play("ui"); _new_mode = kk2; _show_home())
		c1.add_child(b); i += 1
	var mk := Button.new(); mk.focus_mode = Control.FOCUS_NONE; mk.position = Vector2(18, 262); mk.size = Vector2(lw - 36, 62)
	mk.text = Lang.t("+ %s 방 만들기") % Lang.t(String(Net.MODES[_new_mode]["name"])); mk.add_theme_font_size_override("font_size", 22)
	for kk in ["font_color", "font_hover_color", "font_pressed_color"]: mk.add_theme_color_override(kk, Color(0.1, 0.06, 0.02))
	for kk in ["normal", "hover", "pressed"]: mk.add_theme_stylebox_override(kk, _sb(ACCENT, ACCENT, 0, 12))
	mk.pressed.connect(func() -> void:
		Sfx.play("ui")
		if Net.host_room():
			if _new_mode != "coop": Net.set_opt("mode", _new_mode)
			var ms := SortieScreen.maps_for(Net.mode_kind(_new_mode))
			for m in ms:
				if m["id"] == Controls.sel_map: Net.set_opt("map", Controls.sel_map)
			_show_room())
	c1.add_child(mk)
	var info := _label("• 친구 폰이 같은 와이파이에 있거나, 내 폰 핫스팟에 연결되어 있으면 돼요 (인터넷 데이터 안 씀)\n• 멀리 있는 친구는 둘 다 Tailscale을 켜고 방 코드(5글자)로 · 이때는 데이터를 써요\n• 맵 · 난이도는 대기실에서 · 빈 자리는 AI로 채울 수 있어요\n• 방 안에서 모드를 바꿀 수도 있어요", 13, MUTED)
	info.position = Vector2(20, 340); c1.add_child(info)
	var ip := Net.lan_ip(); var ts := Net.ts_ip()
	var net := _label(Lang.t("내 네트워크: %s%s") % [ip if ip != "" else Lang.t("없음" if ts != "" else "연결 안 됨 (와이파이 / 핫스팟 확인)"), ("  · Tailscale %s" % ts) if ts != "" else ""], 13, MUTED if ip != "" or ts != "" else Color(1, 0.55, 0.45))
	net.position = Vector2(20, h - 34); c1.add_child(net)

	var rw := vs.x - 28 - (28 + lw + 16)
	var c2 := _panel(Vector2(28 + lw + 16, 92), Vector2(rw, h)); _body.add_child(c2)
	var h2 := _label("근처 방", 20, FG); h2.position = Vector2(18, 14); c2.add_child(h2)
	var h2s := _label("● 자동으로 찾는 중…", 13, GREEN); h2s.position = Vector2(100, 20); c2.add_child(h2s)
	var sc := ScrollContainer.new(); sc.position = Vector2(18, 52); sc.size = Vector2(rw - 26, h - 52 - 90)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; ShopScreen.fat_scrollbar(sc); c2.add_child(sc)
	_rooms_box = VBoxContainer.new(); _rooms_box.custom_minimum_size = Vector2(rw - 26 - 40, 0); _rooms_box.add_theme_constant_override("separation", 8)
	sc.add_child(_rooms_box)
	var sep := ColorRect.new(); sep.color = LINE; sep.position = Vector2(18, h - 82); sep.size = Vector2(rw - 36, 1); c2.add_child(sep)
	var cl := _label("목록에 없으면\n방 코드로 참가", 13, MUTED); cl.position = Vector2(18, h - 70); c2.add_child(cl)
	_code_edit = LineEdit.new(); _code_edit.placeholder_text = "코드 / 100.x.x.x"; _code_edit.max_length = 40
	_code_edit.position = Vector2(130, h - 70); _code_edit.size = Vector2(rw - 130 - 18 - 120, 50)
	_code_edit.add_theme_font_size_override("font_size", 22)
	_code_edit.add_theme_stylebox_override("normal", _sb(CARD, LINE, 1, 10))
	_code_edit.add_theme_stylebox_override("focus", _sb(CARD, ACCENT, 1, 10))
	c2.add_child(_code_edit)
	var jb := _small_btn("참가", Vector2(rw - 18 - 110, h - 70), Vector2(110, 50)); c2.add_child(jb)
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
	var w := _rooms_box.custom_minimum_size.x
	for ip in Net.rooms:
		var r: Dictionary = Net.rooms[ip]
		var md := String(r.get("mode", "coop"))
		var row := Panel.new(); row.custom_minimum_size = Vector2(w, 72)
		row.add_theme_stylebox_override("panel", _sb(CARD, LINE, 1, 12)); _rooms_box.add_child(row)
		var full := int(r.get("count", 1)) >= Net.MAX_PLAYERS or bool(r.get("playing", false))
		row.add_child(_avatar(String(r.get("name", "?")).substr(0, 1), MUTED if full else AV_COLS[i % 6], Vector2(14, 14), 44.0))
		var n := _label(String(r.get("name", "방")), 18, FG); n.position = Vector2(72, 10); row.add_child(n)
		var pill := PanelContainer.new(); var ps := _sb(Color(0.23, 0.11, 0.08) if md == "coop" else Color(0.11, 0.17, 0.24), Color(0, 0, 0, 0), 0, 8)
		ps.content_margin_left = 8; ps.content_margin_right = 8; pill.add_theme_stylebox_override("panel", ps)
		pill.add_child(_label(String(Net.MODES.get(md, Net.MODES["coop"])["name"]), 12, Color(1.0, 0.61, 0.45) if md == "coop" else Color(0.49, 0.71, 1.0)))
		pill.position = Vector2(82 + n.get_minimum_size().x, 13); row.add_child(pill)
		var sub := _label("%s · %s" % [Lang.t(SortieScreen.map_name(String(r.get("map", "")))), (_wave_name(int(r.get("waves", 10))) if md == "coop" else "AI " + _diff_name(String(r.get("diff", "reg"))))] + (Lang.t(" · 게임 중") if r.get("playing", false) else ""), 13, MUTED)
		sub.position = Vector2(72, 40); row.add_child(sub)
		var cnt := _label(Lang.t("%d명") % int(r.get("count", 1)), 16, Color(0.79, 0.82, 0.85)); cnt.position = Vector2(w - 200, 24); row.add_child(cnt)
		if full:
			var fl := _label("가득 참" if not r.get("playing", false) else "게임 중", 15, MUTED); fl.position = Vector2(w - 112, 25); row.add_child(fl)
		else:
			var b := _small_btn("참가", Vector2(w - 124, 14), Vector2(108, 44)); row.add_child(b)
			var to_ip: String = ip
			b.pressed.connect(func() -> void: Sfx.play("ui"); _msg.text = "연결 중…"; Net.join(to_ip))
		i += 1

# ------------------------------------------------------------------ room (대기실)
func _show_room() -> void:
	_page = "room"
	Net.browse_stop()
	_clear()
	var host := Net.is_host()
	var st: Dictionary = Net.settings
	var m: String = st.get("mode", "coop")
	var kind := Net.mode_kind(m)
	var hname := String(Net.lobby.get(1, {}).get("name", "방장")) if Net.lobby.has(1) else "방장"
	var code := (Lang.t("방 코드 %s%s") % [Net.room_code(), ("  · Tailscale %s" % Net.ts_code()) if Net.ts_ip() != "" else ""]) if host else Lang.t("방장 %s") % hname
	_top("‹ 나가기", "MULTI · 대기실", Lang.t("%s 의 방") % hname, code + (Lang.t("   ● 근처에 보임") if host else ""), func() -> void: Sfx.play("ui"); Net.leave(); _show_home())
	var vs := get_viewport_rect().size
	var W := SortieScreen.cols(vs.x)
	var top := 92.0
	var h := vs.y - top - 24.0
	# --- maps (host picks)
	var c1 := _panel(Vector2(28, top), Vector2(W.x, h)); _body.add_child(c1)
	SortieScreen.build_map_col(c1, W.x, h, SortieScreen.maps_for(kind), String(st.get("map", "")), "방장이 고름" if host else "방장이 골랐어요",
		func(id: String) -> void: Net.set_opt("map", id), host)
	# --- settings (host) / what the host chose + my loadout (guest)
	var c2 := _panel(Vector2(28 + W.x + 16, top), Vector2(W.y, h)); _body.add_child(c2)
	var mid := VBoxContainer.new(); mid.position = Vector2(18, 14); mid.size = Vector2(W.y - 36, h - 28); mid.add_theme_constant_override("separation", 8)
	c2.add_child(mid)
	var diff := String(st.get("diff", "reg"))
	if host:
		mid.add_child(SortieScreen.sec("모드", "방장이 바꿀 수 있어요"))
		var ks := ["coop", "dm", "tdm", "bomb"]
		mid.add_child(SortieScreen.chips([["협동", "서바이벌"], ["데스", "매치"], ["팀전", "6 vs 6"], ["폭파", "미션"]], ks.find(m),
			func(i: int) -> void: Net.set_opt("mode", ks[i]), true, 52))
		if m == "coop":
			mid.add_child(SortieScreen.sec("웨이브"))
			var wi := 0
			var items := []
			for j in WAVES.size():
				items.append([str(WAVES[j][0]) if int(WAVES[j][0]) > 0 else "무한", WAVES[j][2]])
				if int(st.get("waves", 10)) == int(WAVES[j][0]): wi = j
			mid.add_child(SortieScreen.chips(items, wi, func(j: int) -> void: Net.set_opt("waves", int(WAVES[j][0])), true, 52))
			mid.add_child(SortieScreen.sec("좀비 강도"))
			mid.add_child(SortieScreen.diff_grid(diff, true, func(d: String) -> void: Net.set_opt("diff", d)))
		else:
			mid.add_child(SortieScreen.sec("인원" if m == "dm" else "팀 인원", "빈 자리를 AI로 채울 때의 목표"))
			var opts := [6, 8, 10, 12] if m == "dm" else [3, 4, 5, 6]
			var cur := int(st.get("tsize", 6 if m == "dm" else 4))
			var its := []
			for n in opts: its.append([(Lang.t("%d명") % n) if m == "dm" else ("%d vs %d" % [n, n])])
			mid.add_child(SortieScreen.chips(its, opts.find(cur), func(j: int) -> void: Net.set_opt("tsize", opts[j]), true, 44))
			mid.add_child(SortieScreen.sec("AI 난이도", "빈 자리를 채우는 봇"))
			mid.add_child(SortieScreen.diff_grid(diff, false, func(d: String) -> void: Net.set_opt("diff", d)))
			var fill := bool(st.get("fill", true))
			var fb := Button.new(); fb.focus_mode = Control.FOCUS_NONE; fb.custom_minimum_size = Vector2(0, 42)
			fb.text = Lang.t("빈 자리 AI로 채우고 시작 · %s") % Lang.t("켜짐" if fill else "꺼짐"); fb.add_theme_font_size_override("font_size", 15)
			fb.add_theme_color_override("font_color", FG)
			for kk in ["normal", "hover", "pressed"]: fb.add_theme_stylebox_override(kk, _sb(SEL_BG if fill else CARD, ACCENT if fill else LINE, 2 if fill else 1, 10))
			fb.pressed.connect(func() -> void: Sfx.play("ui"); Net.set_opt("fill", not fill))
			mid.add_child(fb)
	else:
		mid.add_child(SortieScreen.sec("작전", "방장이 정해요"))
		mid.add_child(SortieScreen.kv("모드", String(Net.MODES[m]["name"])))
		if m == "coop":
			mid.add_child(SortieScreen.kv("웨이브", _wave_name(int(st.get("waves", 10)))))
			mid.add_child(SortieScreen.kv("좀비 강도", _diff_name(diff)))
		else:
			var ts2 := int(st.get("tsize", 6 if m == "dm" else 4))
			mid.add_child(SortieScreen.kv("인원" if m == "dm" else "팀 인원", (Lang.t("%d명") % ts2) if m == "dm" else ("%d vs %d" % [ts2, ts2])))
			mid.add_child(SortieScreen.kv("AI 난이도", _diff_name(diff)))
			mid.add_child(SortieScreen.kv("빈 자리", "AI로 채움" if bool(st.get("fill", true)) else "비워 둠"))
	if m == "coop":
		var n := Net.count()
		var sc: Array = SCALE[clampi(n, 1, 6)]
		var box := SortieScreen.info(Lang.t("인원 자동 보정 · 지금 %d명 (AI 포함)") % n, Lang.t("좀비 수 ×%.1f · 체력 ×%.2f · 쓰러진 동료는 2.5초 옆에 있으면 부활") % [sc[0], sc[1]])
		mid.add_child(box)
	# my loadout (everyone): the four slots + change
	mid.add_child(SortieScreen.sec("내 장비"))
	Controls.set_zmode(m == "coop")
	var lo_txt := []
	for j in 3: lo_txt.append(Lang.t(String(Weapons.get_w(Controls.loadout[j])["name"])))
	var lb := Button.new(); lb.focus_mode = Control.FOCUS_NONE; lb.custom_minimum_size = Vector2(0, 44)
	lb.text = "%s ›" % " · ".join(lo_txt); lb.add_theme_font_size_override("font_size", 15); lb.add_theme_color_override("font_color", Color(1.0, 0.6, 0.3))
	lb.clip_text = true
	for kk in ["normal", "hover", "pressed"]: lb.add_theme_stylebox_override(kk, _sb(Color(0, 0, 0, 0), ACCENT, 1, 10))
	lb.pressed.connect(func() -> void:
		Sfx.play("ui")
		Controls.set_zmode(m == "coop")
		var lo := LoadoutScreen.new()
		lo.tree_exited.connect(func() -> void:
			if Net.is_host(): Net.set_opt("diff", String(Net.settings["diff"]))
			else: Net.set_ready(_ready_me))
		add_child(lo))
	mid.add_child(lb)
	# --- players + start
	var c3 := _panel(Vector2(28 + W.x + 16 + W.y + 16, top), Vector2(W.z, h)); _body.add_child(c3)
	var ids := Net.lobby.keys(); ids.sort()
	var ph := h - 18 - 86
	if Net.teams() == 2:
		var each := (ph - 10) / 2.0
		for t in 2: _team_box(c3, t, Vector2(14, 14 + t * (each + 10)), Vector2(W.z - 28, each), ids)
	else:
		_team_box(c3, 0, Vector2(14, 14), Vector2(W.z - 28, ph), ids)
	var go := Button.new(); go.focus_mode = Control.FOCUS_NONE
	go.position = Vector2(14, h - 76); go.size = Vector2(W.z - 28, 62)
	go.add_theme_font_size_override("font_size", 22)
	if host:
		var waiting: Array = []
		for id in ids:
			if not Net.lobby[id]["ready"]: waiting.append(String(Net.lobby[id]["name"]))
		go.text = "출격 ›" if waiting.is_empty() else Lang.t("출격 대기 · %s 준비 중") % ", ".join(waiting)
		go.disabled = not waiting.is_empty()
		go.pressed.connect(func() -> void: Sfx.play("ui"); _fill_ai(); Net.start_match())
	else:
		go.text = "준비 취소" if _ready_me else "준비 완료 ✓"
		go.pressed.connect(func() -> void: Sfx.play("ui"); _ready_me = not _ready_me; Net.set_ready(_ready_me))
	var on := not go.disabled
	for k in ["normal", "hover", "pressed", "disabled"]:
		go.add_theme_stylebox_override(k, _sb(ACCENT if on else Color(0.15, 0.19, 0.23), ACCENT if on else Color(0.15, 0.19, 0.23), 0, 12))
	go.add_theme_color_override("font_color", Color(0.1, 0.06, 0.02) if on else MUTED)
	go.add_theme_color_override("font_hover_color", Color(0.1, 0.06, 0.02) if on else MUTED)
	go.add_theme_color_override("font_disabled_color", MUTED)
	c3.add_child(go)

## host, at 출격: fill every team up to the chosen size with AI ("빈 자리 AI로 채우고 시작")
func _fill_ai() -> void:
	var st: Dictionary = Net.settings
	var m: String = st.get("mode", "coop")
	if m == "coop" or not bool(st.get("fill", true)): return
	var want := mini(int(st.get("tsize", 6 if m == "dm" else 4)), Net.cap())
	for t in Net.teams():
		var guard := 0
		while Net.team_count(t) < want and guard < 16:
			Net.add_bot(t); guard += 1

## one team (or the whole squad / free-for-all list): people, AI (host: ✕), free slots (host: + AI), "이 팀으로"
func _team_box(parent: Control, t: int, pos: Vector2, size: Vector2, ids: Array) -> void:
	var host := Net.is_host()
	var two := Net.teams() == 2
	var p := Panel.new(); p.position = pos; p.size = size
	p.add_theme_stylebox_override("panel", _sb(Color(0.059, 0.078, 0.094), LINE, 1, 12)); parent.add_child(p)
	var tcol: Color = [Color(0.29, 0.55, 1.0), Color(1.0, 0.35, 0.35)][t] if two else FG
	var humans: Array = ids.filter(func(id) -> bool: return int(Net.lobby[id].get("team", 0)) == t)
	var nb := 0
	for b in Net.bots(): if int(b["team"]) == t: nb += 1
	var m: String = Net.settings.get("mode", "coop")
	var head := ("블루" if t == 0 else "레드") if two else ("참가자" if m == "dm" else "대원")
	if two:
		var sq := ColorRect.new(); sq.color = tcol; sq.position = Vector2(12, 16); sq.size = Vector2(11, 11); p.add_child(sq)
	var hl := _label(head, 16, FG); hl.position = Vector2(30 if two else 12, 9); p.add_child(hl)
	var cap := Net.cap()
	var slots := cap if m == "coop" else maxi(mini(int(Net.settings.get("tsize", 6 if m == "dm" else 4)), cap), humans.size() + nb)
	var hs := _label("%d / %d" % [humans.size() + nb, slots], 12, MUTED); hs.position = Vector2((30 if two else 12) + hl.get_minimum_size().x + 8, 13); p.add_child(hs)
	if two and int(Net.lobby.get(Net.me(), {}).get("team", 0)) != t:
		var jb := _small_btn("이 팀으로 ⇄", Vector2(size.x - 120, 7), Vector2(108, 28)); jb.add_theme_font_size_override("font_size", 12); p.add_child(jb)
		jb.pressed.connect(func() -> void: Sfx.play("ui"); Net.join_team(t))
	var sc := ScrollContainer.new(); sc.position = Vector2(8, 46); sc.size = Vector2(size.x - 16, size.y - 52)   # (below the header + "이 팀으로")
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; p.add_child(sc)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 4); v.custom_minimum_size = Vector2(size.x - 16, 0); sc.add_child(v)
	var rw := size.x - 16
	for k in slots:
		var row := Panel.new(); row.custom_minimum_size = Vector2(rw, 32); v.add_child(row)
		if k < humans.size():
			var e: Dictionary = Net.lobby[humans[k]]
			row.add_theme_stylebox_override("panel", _sb(CARD, LINE, 1, 8))
			row.add_child(_avatar(String(e["name"]).substr(0, 1), AV_COLS[ids.find(humans[k]) % 6], Vector2(6, 4), 24.0))
			var n := _label(String(e["name"]) + (Lang.t("  (나)") if humans[k] == Net.me() else ""), 14, FG); n.position = Vector2(38, 6); row.add_child(n)
			var rd: bool = e.get("ready", false)
			var tg := _label("방장" if humans[k] == 1 else ("준비 완료" if rd else "준비 중"), 12, GREEN if rd or humans[k] == 1 else Color(0.88, 0.66, 0.41))
			tg.position = Vector2(rw - 74, 8); row.add_child(tg)
		elif k < humans.size() + nb:
			row.add_theme_stylebox_override("panel", _sb(CARD, LINE, 1, 8))
			row.add_child(_avatar("AI", Color(0.49, 0.71, 1.0), Vector2(6, 4), 24.0))
			var n2 := _label("AI · %s" % _diff_name(String(Net.settings.get("diff", "reg"))), 14, Color(0.75, 0.8, 0.85)); n2.position = Vector2(38, 6); row.add_child(n2)
			if host:
				var x := _small_btn("✕ 빼기", Vector2(rw - 76, 4), Vector2(70, 24)); x.add_theme_font_size_override("font_size", 12)
				x.add_theme_color_override("font_color", MUTED)
				for kk in ["normal", "hover", "pressed"]: x.add_theme_stylebox_override(kk, _sb(Color(0, 0, 0, 0), LINE, 1, 7))
				x.pressed.connect(func() -> void: Sfx.play("ui"); Net.remove_bot(t)); row.add_child(x)
			else:
				var r2 := _label("준비 완료", 12, GREEN); r2.position = Vector2(rw - 74, 8); row.add_child(r2)
		else:
			row.add_theme_stylebox_override("panel", _sb(Color(0, 0, 0, 0), LINE, 1, 8))
			var e2 := _label("빈 자리", 13, Color(0.4, 0.44, 0.48)); e2.position = Vector2(12, 7); row.add_child(e2)
			if host:
				var ai := _small_btn("+ AI", Vector2(rw - 76, 4), Vector2(70, 24)); ai.add_theme_font_size_override("font_size", 12)
				ai.pressed.connect(func() -> void: Sfx.play("ui"); Net.add_bot(t)); row.add_child(ai)

static func _diff_name(d: String) -> String:
	for x in DIFFS: if x[0] == d: return Lang.t(x[1])
	return d
static func _wave_name(w: int) -> String:
	return Lang.t("무한") if w == 0 else Lang.t("%d 웨이브") % w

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
