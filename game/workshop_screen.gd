class_name WorkshopScreen
extends Control
## Menu '제작' tab (시안 2): everything the player made, by kind on the left, cards in the middle,
## the picked card's actions + share codes on the right. + 새로 만들기 opens an editor.

const ACCENT := Color(1.0, 0.48, 0.10)
const PANEL := Color(0.10, 0.13, 0.16)
const CARD := Color(0.075, 0.09, 0.11)
const LINE := Color(0.17, 0.20, 0.24)
const FG := Color(0.92, 0.95, 0.97)
const MUTED := Color(0.55, 0.62, 0.69)
const DIM := Color(0.38, 0.44, 0.50)
const OK := Color(0.21, 0.83, 0.61)
const BAD := Color(0.94, 0.36, 0.32)

const TABS := [["", "전체"], ["skin", "스킨"], ["effect", "이펙트"], ["gun", "조립"], ["map", "맵"], ["model", "모델"]]
const READY := ["skin", "effect", "gun", "map", "model"]                 # kinds whose editor is in this build

var _kind := ""
var _sel := ""
var _tabs_box: VBoxContainer
var _grid: GridContainer
var _side: VBoxContainer
var _code := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new(); bg.color = Color(0.05, 0.06, 0.08)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var back := WorkshopScreen.button("‹ 메뉴", false, 22); back.position = Vector2(24, 18); back.size = Vector2(110, 46)
	back.pressed.connect(func() -> void: Sfx.play("ui"); queue_free())
	add_child(back)
	var sub := WorkshopScreen.label("WORKSHOP · 제작", 13, DIM); sub.position = Vector2(150, 14); add_child(sub)
	var tt := WorkshopScreen.label("제작", 30, FG); tt.position = Vector2(150, 30); add_child(tt)
	var t2 := WorkshopScreen.label("내가 만든 스킨 · 이펙트 · 총 · 맵", 15, MUTED); t2.position = Vector2(maxf(222.0, 150.0 + tt.get_minimum_size().x + 14.0), 44); add_child(t2)

	var bd := WorkshopScreen.button("공유 게시판 ›", false, 19); add_child(bd)
	WorkshopScreen.fit(bd, Vector2(1066, 18), Vector2(190, 46), "right")
	bd.pressed.connect(func() -> void: Sfx.play("ui"); _open_board(""))

	var left := WorkshopScreen.panel(Vector2(24, 84), Vector2(212, 610)); add_child(left)
	_tabs_box = VBoxContainer.new(); _tabs_box.position = Vector2(12, 12); _tabs_box.size = Vector2(188, 480)
	_tabs_box.add_theme_constant_override("separation", 8); left.add_child(_tabs_box)
	var nb := WorkshopScreen.button("+ 새로 만들기", true, 20); nb.position = Vector2(12, 548); nb.size = Vector2(188, 50)
	nb.pressed.connect(func() -> void: Sfx.play("ui"); _new())
	left.add_child(nb)

	var mid := WorkshopScreen.panel(Vector2(248, 84), Vector2(700, 610)); add_child(mid)
	WorkshopScreen.fit(mid, Vector2(248, 84), Vector2(700, 610), "stretch")
	var hint := WorkshopScreen.label("눌러서 고르기 · 오른쪽에서 편집 / 장착 / 공유", 14, DIM); hint.position = Vector2(16, 10); mid.add_child(hint)
	var sc := ScrollContainer.new(); WorkshopScreen.fill(sc, 12, 38, 12, 12)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; mid.add_child(sc)
	_grid = GridContainer.new(); _grid.columns = 4
	mid.resized.connect(func() -> void: _grid.columns = maxi(4, int((mid.size.x - 12.0) / 172.0)))
	_grid.add_theme_constant_override("h_separation", 12); _grid.add_theme_constant_override("v_separation", 12)
	sc.add_child(_grid)

	var right := WorkshopScreen.panel(Vector2(960, 84), Vector2(296, 610)); add_child(right)
	WorkshopScreen.fit(right, Vector2(960, 84), Vector2(296, 610), "right")
	_side = VBoxContainer.new(); _side.position = Vector2(14, 12); _side.size = Vector2(268, 586)
	_side.add_theme_constant_override("separation", 10); right.add_child(_side)
	_refresh()

func _refresh() -> void:
	for c in _tabs_box.get_children(): c.queue_free()
	for t in TABS:
		var k: String = t[0]
		var n := Workshop.items(k).size()
		var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(188, 66)
		var on := k == _kind
		for s in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(s, WorkshopScreen.sb(Color(0.118, 0.086, 0.051) if on else CARD, ACCENT if on else LINE, 2 if on else 1, 10))
		var l1 := WorkshopScreen.label(t[1], 21, FG); l1.position = Vector2(14, 8); b.add_child(l1)
		var soon := k != "" and not k in READY
		var l2 := WorkshopScreen.label(Lang.t("%d개") % n + (Lang.t("  · 다음 업데이트") if soon else ""), 13, MUTED); l2.position = Vector2(14, 38); b.add_child(l2)
		b.pressed.connect(func() -> void: Sfx.play("ui"); _kind = k; _refresh())
		_tabs_box.add_child(b)
	for c in _grid.get_children(): c.queue_free()
	var mw := (_grid.get_parent() as Control).size.x if _grid.get_parent() else 676.0
	_grid.columns = maxi(4, int((mw + 12.0) / 172.0))           # wide phones: more cards per row
	var list := Workshop.items(_kind)
	if _sel != "" and Workshop.get_item(_sel).is_empty(): _sel = ""
	if list.is_empty():
		var e := WorkshopScreen.label("아직 만든 게 없어요.\n왼쪽 아래 + 새로 만들기 또는\n오른쪽 '코드로 불러오기'로 시작하세요.", 17, MUTED)
		e.custom_minimum_size = Vector2(660, 200); e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; e.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_grid.add_child(e)
	for it in list: _grid.add_child(_card(it))
	_side_panel()

func _card(it: Dictionary) -> Control:
	var id: String = it["id"]
	var worn: bool = (it["kind"] == "skin" and Profile.skin_id("body_" + String(it["data"].get("body", ""))) == id) \
		or (it["kind"] == "effect" and Profile.equipped(String(it["data"].get("type", "wfx"))) == id) \
		or (it["kind"] == "gun" and Controls.loadout[0] == id)
	var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(160, 172)
	var bd := ACCENT if id == _sel else LINE
	for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, WorkshopScreen.sb(CARD, bd, 2 if id == _sel else 1, 10))
	var th := WorkshopScreen.thumb(it, Vector2(144, 96)); th.position = Vector2(8, 8); b.add_child(th)
	var tag := WorkshopScreen.label(("사용 중" if worn else Workshop.KINDS.get(it["kind"], "")), 12, FG)
	var tp := Panel.new(); tp.add_theme_stylebox_override("panel", WorkshopScreen.sb(ACCENT if worn else Color(0, 0, 0, 0.55), Color(0, 0, 0, 0), 0, 6))
	tp.position = Vector2(14, 14); tp.size = Vector2(60 if worn else 46, 22); tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.position = Vector2(8, 2); tp.add_child(tag); b.add_child(tp)
	var nm := WorkshopScreen.label(String(it["name"]), 17, FG); nm.position = Vector2(10, 110); nm.size = Vector2(140, 24)
	nm.clip_text = true; b.add_child(nm)
	if String(it["kind"]) == "map":                 # mode badges (what the sortie lists it under)
		var x := 10.0
		var names := MapCustom.mode_names(it["data"])
		if names.is_empty():
			var nl := WorkshopScreen.label("스폰 없음", 12, BAD); nl.position = Vector2(10, 140); b.add_child(nl)
		for n in names:
			var cols := {"데스매치": Color(0.98, 0.78, 0.25), "팀전": Color(0.3, 0.55, 1.0), "폭파": Color(1.0, 0.55, 0.15), "점프맵": Color(0.3, 0.85, 0.45), "좀비 서바이벌": Color(0.55, 0.9, 0.3)}
			var col := Color(0.8, 0.8, 0.8)
			for ck in cols: if Lang.t(ck) == n: col = cols[ck]      # mode_names() are already translated
			var bp := Panel.new(); bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bp.add_theme_stylebox_override("panel", WorkshopScreen.sb(Color(0, 0, 0, 0), col, 1, 6))
			if n == Lang.t("좀비 서바이벌"): n = Lang.t("좀비")
			if Lang.code == "en" and n == "Deathmatch": n = "DM"
			var bl := WorkshopScreen.label(n, 11, col); bl.position = Vector2(6, 1); bp.add_child(bl)
			bp.size = Vector2(12 + n.length() * (7 if Lang.code == "en" else 11), 20); bp.position = Vector2(x, 140); b.add_child(bp); x += bp.size.x + 4
	else:
		var info := WorkshopScreen.label(WorkshopScreen.describe(it), 12, MUTED); info.position = Vector2(10, 138); b.add_child(info)
	b.pressed.connect(func() -> void: Sfx.play("ui"); _sel = id; _code = ""; _refresh())
	return b

func _side_panel() -> void:
	for c in _side.get_children(): c.queue_free()
	var it := Workshop.get_item(_sel)
	_side.add_child(WorkshopScreen.label("선택한 작품", 18, FG))
	if it.is_empty():
		_side.add_child(WorkshopScreen.label("가운데에서 카드를 눌러 고르세요", 14, MUTED))
	else:
		_side.add_child(WorkshopScreen.label(String(it["name"]), 20, ACCENT))
		_side.add_child(WorkshopScreen.label(WorkshopScreen.describe(it), 13, MUTED))
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); _side.add_child(row)
		var ed := WorkshopScreen.button("편집", false, 17); ed.custom_minimum_size = Vector2(84, 44); row.add_child(ed)
		ed.pressed.connect(func() -> void: Sfx.play("ui"); _open_editor(String(it["kind"]), _sel))
		var eq := WorkshopScreen.button("장착", true, 17); eq.custom_minimum_size = Vector2(84, 44); row.add_child(eq)
		eq.pressed.connect(func() -> void: Sfx.play("ui"); _equip(it))
		var dl := WorkshopScreen.button("삭제", false, 17); dl.custom_minimum_size = Vector2(84, 44); row.add_child(dl)
		dl.add_theme_color_override("font_color", BAD)
		dl.pressed.connect(func() -> void: Sfx.play("ui"); _confirm_delete(it))
	_side.add_child(HSeparator.new())
	_side.add_child(WorkshopScreen.label("공유", 18, FG))
	var up := WorkshopScreen.button("게시판에 올리기", true, 17); up.custom_minimum_size = Vector2(268, 46); _side.add_child(up)
	up.disabled = it.is_empty() or String(it.get("kind", "")) == "model"
	up.pressed.connect(func() -> void:
		Sfx.play("ui")
		var why := Board.cannot(it)
		if why != "": WorkshopScreen.toast(self, why); return
		_open_board(_sel))
	var mk := WorkshopScreen.button("공유 코드 만들기 (복사)", false, 16); mk.custom_minimum_size = Vector2(268, 44)
	mk.disabled = it.is_empty() or String(it.get("kind", "")) == "model"; _side.add_child(mk)
	if String(it.get("kind", "")) == "model":
		var mn := WorkshopScreen.label("· 모델은 파일이라 코드에 안 담겨요.\n  같은 방(LAN) 경기에서는 자동으로 보내져요", 13, MUTED); _side.add_child(mn)
	mk.pressed.connect(func() -> void:
		Sfx.play("ui"); _code = Workshop.share_code(_sel)
		DisplayServer.clipboard_set(_code); _side_panel())
	if _code != "":
		var box := WorkshopScreen.panel(Vector2.ZERO, Vector2(268, 62)); box.custom_minimum_size = Vector2(268, 62); _side.add_child(box)
		var cl := WorkshopScreen.label(_code.left(26) + "…", 15, FG); cl.position = Vector2(10, 6); box.add_child(cl)
		var cl2 := WorkshopScreen.label(Lang.t("복사됨 · %d자 · 메신저에 붙여넣어 보내세요") % _code.length(), 12, OK); cl2.position = Vector2(10, 34); box.add_child(cl2)
	var ld := WorkshopScreen.button("코드로 불러오기", false, 16); ld.custom_minimum_size = Vector2(268, 44); _side.add_child(ld)
	ld.pressed.connect(func() -> void: Sfx.play("ui"); _import_dialog())
	_side.add_child(HSeparator.new())
	_side.add_child(WorkshopScreen.label("협동 · 대전 방", 16, FG))
	_side.add_child(WorkshopScreen.label("· 내가 쓰는 제작 스킨·이펙트는 같은 방\n  친구 화면에도 그대로 보여요", 13, MUTED))

## the share board (upload_id: straight into the upload dialog for that item)
func _open_board(upload_id: String) -> void:
	var bs := BoardScreen.new(); bs.upload_id = upload_id
	bs.picked.connect(func(id: String) -> void: _sel = id; _kind = ""; _code = "")
	bs.tree_exited.connect(func() -> void: if is_inside_tree(): _refresh())
	add_child(bs)

func _equip(it: Dictionary) -> void:
	match String(it["kind"]):
		"model":
			WorkshopScreen.toast(self, "맵 만들기 › 오브젝트 › '내 모델'에서 놓을 수 있어요")
			return
		"map":
			Controls.sel_map = String(it["id"]); Controls.save_settings()
			WorkshopScreen.toast(self, "출격 화면 맵 목록에 들어 있어요 (스폰에 맞는 모드)")
		"gun":
			Controls.loadout[0] = String(it["id"]); Controls.save_settings()
			WorkshopScreen.toast(self, "주무기에 장착했어요")
		"effect":
			Profile.equip_ws(String(it["id"]))
			WorkshopScreen.toast(self, "장착했어요")
		"skin":
			if not Profile.equip_ws(String(it["id"])):
				WorkshopScreen.toast(self, "이 캐릭터를 먼저 상점에서 사야 해요")
				return
			WorkshopScreen.toast(self, "장착했어요")
	_refresh()

func _new() -> void:
	if _kind in READY: _open_editor(_kind, ""); return
	if _kind != "" and not _kind in READY:
		WorkshopScreen.toast(self, Lang.t("%s 편집기는 다음 업데이트에 들어가요") % Lang.t(Workshop.KINDS[_kind])); return
	# 전체: what to make
	var dim := _modal(Vector2(586, 260))
	var p: Control = dim.get_child(0)
	var t := WorkshopScreen.label("무엇을 만들까요?", 22, FG); t.position = Vector2(24, 18); p.add_child(t)
	var x := 24.0
	for k in ["skin", "effect", "gun", "map", "model"]:
		var ok: bool = k in READY
		var b := WorkshopScreen.button(Lang.t("모델\n불러오기" if k == "model" else Workshop.KINDS[k]) + ("" if ok else Lang.t("\n준비 중")), ok, 18)
		b.position = Vector2(x, 70); b.size = Vector2(100, 110); x += 108.0
		b.disabled = not ok
		b.pressed.connect(func() -> void: Sfx.play("ui"); dim.queue_free(); _open_editor(k, ""))
		p.add_child(b)
	var c := WorkshopScreen.button("닫기", false, 16); c.position = Vector2(456, 196); c.size = Vector2(106, 44); p.add_child(c)
	c.pressed.connect(func() -> void: dim.queue_free())

func _open_editor(kind: String, id: String) -> void:
	match kind:
		"model":
			var mi := ModelImportScreen.new()
			mi.tree_exited.connect(func() -> void: if is_inside_tree(): _refresh())
			add_child(mi)
		"skin":
			var ed := SkinEditor.new(); ed.ws_id = id
			ed.tree_exited.connect(func() -> void: if is_inside_tree(): _sel = ed.ws_id if ed.ws_id != "" else _sel; _refresh())
			add_child(ed)
		"map":
			var me := MapEditor.new(); me.ws_id = id
			me.tree_exited.connect(func() -> void: if is_inside_tree(): _sel = me.ws_id if me.ws_id != "" else _sel; _refresh())
			add_child(me)
		"gun":
			var ge := GunEditor.new(); ge.ws_id = id
			ge.tree_exited.connect(func() -> void: if is_inside_tree(): _sel = ge.ws_id if ge.ws_id != "" else _sel; _refresh())
			add_child(ge)
		"effect":
			var ef := EffectEditor.new(); ef.ws_id = id
			ef.tree_exited.connect(func() -> void: if is_inside_tree(): _sel = ef.ws_id if ef.ws_id != "" else _sel; _refresh())
			add_child(ef)
		_:
			WorkshopScreen.toast(self, Lang.t("%s 편집기는 다음 업데이트에 들어가요") % Lang.t(Workshop.KINDS.get(kind, "")))

func _confirm_delete(it: Dictionary) -> void:
	var dim := _modal(Vector2(440, 200))
	var p: Control = dim.get_child(0)
	var t := WorkshopScreen.label(Lang.t("'%s' 를 지울까요?") % it["name"], 20, FG); t.position = Vector2(24, 24); p.add_child(t)
	var t2 := WorkshopScreen.label("지운 작품은 되돌릴 수 없어요 (공유 코드가 있으면 다시 불러올 수 있어요)", 13, MUTED)
	t2.position = Vector2(24, 64); t2.size = Vector2(392, 40); t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; p.add_child(t2)
	var n := WorkshopScreen.button("취소", false, 17); n.position = Vector2(200, 130); n.size = Vector2(100, 46); p.add_child(n)
	n.pressed.connect(func() -> void: dim.queue_free())
	var y := WorkshopScreen.button("삭제", true, 17); y.position = Vector2(314, 130); y.size = Vector2(100, 46); p.add_child(y)
	y.pressed.connect(func() -> void:
		Sfx.play("ui"); Workshop.remove(String(it["id"])); _sel = ""
		if String(it["kind"]) == "model": ModelLib.remove(String(it["data"].get("mid", "")))
		if Controls.loadout[0] == String(it["id"]):
			Controls.loadout[0] = "m4"; Controls.save_settings()
		dim.queue_free(); _refresh())

func _import_dialog() -> void:
	var dim := _modal(Vector2(620, 270))
	var p: Control = dim.get_child(0)
	var t := WorkshopScreen.label("공유 코드 불러오기", 22, FG); t.position = Vector2(24, 18); p.add_child(t)
	var le := LineEdit.new(); le.placeholder_text = "MS1-… 코드를 붙여넣으세요"; le.position = Vector2(24, 66); le.size = Vector2(572, 52)
	le.add_theme_font_size_override("font_size", 18)
	var clip := DisplayServer.clipboard_get().strip_edges()
	if clip.begins_with(Workshop.PREFIX): le.text = clip          # copied from a messenger: already in
	p.add_child(le)
	var msg := WorkshopScreen.label("", 14, BAD); msg.position = Vector2(24, 128); p.add_child(msg)
	var pb := WorkshopScreen.button("붙여넣기", false, 16); pb.position = Vector2(24, 196); pb.size = Vector2(130, 48); p.add_child(pb)
	pb.pressed.connect(func() -> void: le.text = DisplayServer.clipboard_get().strip_edges())
	var n := WorkshopScreen.button("닫기", false, 16); n.position = Vector2(352, 196); n.size = Vector2(110, 48); p.add_child(n)
	n.pressed.connect(func() -> void: dim.queue_free())
	var y := WorkshopScreen.button("불러오기", true, 16); y.position = Vector2(474, 196); y.size = Vector2(122, 48); p.add_child(y)
	y.pressed.connect(func() -> void:
		var id := Workshop.import_code(le.text)
		if id == "": msg.text = "코드가 올바르지 않아요 (전부 복사됐는지 확인해 주세요)"; return
		Sfx.play("ui"); _sel = id; _kind = ""; dim.queue_free(); _refresh()
		WorkshopScreen.toast(self, Lang.t("'%s' 를 불러왔어요") % Workshop.get_item(id).get("name", "")))

func _modal(sz: Vector2) -> ColorRect:
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.6); dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(dim)
	var p := WorkshopScreen.panel(Vector2.ZERO, sz)
	p.anchor_left = 0.5; p.anchor_right = 0.5; p.anchor_top = 0.5; p.anchor_bottom = 0.5
	p.offset_left = -sz.x / 2; p.offset_right = sz.x / 2; p.offset_top = -sz.y / 2; p.offset_bottom = sz.y / 2
	dim.add_child(p)
	return dim

# ---------------------------------------------------------------- shared look (editors use these too)
static func sb(bg: Color, border: Color, bw: int, rad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = border
	s.set_border_width_all(bw); s.set_corner_radius_all(rad)
	return s

## lay a control out for any phone width (the screens are drawn for 1280 x 720; wide phones are ~1560 wide):
## "stretch" keeps both edges' distances (grows), "right" sticks to the right edge, anything else stays put
static func fit(c: Control, pos: Vector2, sz: Vector2, mode: String, W := 1280.0) -> Control:
	match mode:
		"stretch":
			c.anchor_left = 0; c.anchor_right = 1; c.offset_left = pos.x; c.offset_right = pos.x + sz.x - W
		"right":
			c.anchor_left = 1; c.anchor_right = 1; c.offset_left = pos.x - W; c.offset_right = pos.x + sz.x - W
		_:
			c.anchor_left = 0; c.anchor_right = 0; c.offset_left = pos.x; c.offset_right = pos.x + sz.x
	c.anchor_top = 0; c.anchor_bottom = 0; c.offset_top = pos.y; c.offset_bottom = pos.y + sz.y
	return c

## a full-size child of a panel with margins (the 3D views inside the middle panels)
static func fill(c: Control, l: float, t: float, r: float, b: float) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = l; c.offset_top = t; c.offset_right = -r; c.offset_bottom = -b
	return c

static func panel(pos: Vector2, sz: Vector2) -> Panel:
	var p := Panel.new(); p.position = pos; p.size = sz
	p.add_theme_stylebox_override("panel", sb(PANEL, LINE, 1, 14))
	return p

static func label(t: String, size: int, col: Color) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func button(t: String, primary: bool, size := 18) -> Button:
	var b := Button.new(); b.text = t; b.focus_mode = Control.FOCUS_NONE
	if Lang.code == "en" and size >= 14 and size <= 17 and Lang.t(t).length() >= 7: size -= 3      # English words are wider than the Korean the chips were sized for
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color(0.08, 0.06, 0.04) if primary else ACCENT)
	b.add_theme_color_override("font_hover_color", Color(0.08, 0.06, 0.04) if primary else ACCENT)
	b.add_theme_color_override("font_pressed_color", Color(0.08, 0.06, 0.04) if primary else FG)
	b.add_theme_color_override("font_disabled_color", DIM)
	var bg := ACCENT if primary else Color(0, 0, 0, 0)
	b.add_theme_stylebox_override("normal", sb(bg, ACCENT, 2, 10))
	b.add_theme_stylebox_override("hover", sb(bg, ACCENT, 2, 10))
	b.add_theme_stylebox_override("pressed", sb(bg.darkened(0.2) if primary else Color(1, 0.48, 0.1, 0.18), ACCENT, 2, 10))
	b.add_theme_stylebox_override("disabled", sb(Color(0, 0, 0, 0), LINE, 1, 10))
	return b

static func toast(host: Node, t: String) -> void:
	var l := label(t, 18, FG)
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", sb(Color(0.05, 0.06, 0.08, 0.95), ACCENT, 1, 10))
	var m := MarginContainer.new()
	for k in ["left", "right", "top", "bottom"]: m.add_theme_constant_override("margin_" + k, 14)
	m.add_child(l); p.add_child(m)
	p.anchor_left = 0.5; p.anchor_right = 0.5; p.anchor_top = 1.0; p.anchor_bottom = 1.0
	p.offset_top = -120; p.offset_bottom = -40; p.grow_vertical = Control.GROW_DIRECTION_BEGIN      # a tall (many-line) toast grows upward, not off the screen
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH; p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(p)
	host.get_tree().create_timer(2.0 + 1.3 * t.count("\n")).timeout.connect(func() -> void: if is_instance_valid(p): p.queue_free())

const CLASS_NAMES := {"rookie": "루키", "scout": "스카우트", "tech": "테크", "sniper": "스나이퍼", "heavy": "헤비"}

static func describe(it: Dictionary) -> String:
	match String(it["kind"]):
		"skin":
			var d: Dictionary = it["data"]
			var pats := {}
			for k in d.get("parts", {}):
				var pi := int(d["parts"][k].get("p", 0))
				if pi > 0: pats[Workshop.PATTERNS[pi]] = true
			return "%s · %s" % [Lang.t(CLASS_NAMES.get(String(d.get("body", "")), "?")), " ".join(pats.keys().map(func(x): return Lang.t(String(x)))) if pats.size() else Lang.t("단색")]
		"model":
			var m := ModelLib.metas().get(String(it["data"].get("mid", "")), {}) as Dictionary
			var sz: Array = m.get("size", [0, 0, 0])
			return Lang.t("%.1f×%.1f×%.1fm · 삼각형 %s") % [float(sz[0]), float(sz[1]), float(sz[2]), _num(int(m.get("tris", 0)))] + (Lang.t(" · 받은 것") if it["data"].get("got", false) else "")
		"effect":
			var d: Dictionary = it["data"]
			var sh := ""
			for x in FxCos.SHAPES: if x[0] == d.get("shape", ""): sh = x[1]
			return "%s · %s" % [Lang.t({"wfx": "무기 이펙트", "cfx": "캐릭터 이펙트", "killfx": "처치 이펙트"}.get(String(d.get("type", "")), "? 이펙트")), Lang.t(String(sh))]
		"map":
			var md := MapCustom.modes(it["data"])
			var ms := []
			ms = MapCustom.mode_names(it["data"])
			if String(it["data"].get("rule", "")) in ["sniper", "melee"]: ms.append(Controls.rule_name(String(it["data"]["rule"])))
			return "%d×%dm · %s" % [MapGround.dims(it["data"]).x, MapGround.dims(it["data"]).y, " · ".join(ms.map(func(x): return Lang.t(String(x)))) if ms.size() else Lang.t("스폰 없음 · 출격 목록에 안 나와요")]
		"gun":
			var b := String(it["data"].get("base", "m4"))
			return Lang.t("%s 성능") % Lang.t(String(Weapons.W.get(b, Weapons.W["m4"])["name"]))
	return Workshop.KINDS.get(String(it["kind"]), "")

## a card picture without 3D: a skin's colours in bands (patterned parts striped)
static func _num(n: int) -> String:
	var s := str(n); var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0: out += ","
		out += s[i]
	return out

static func thumb(it: Dictionary, sz: Vector2) -> Control:
	var c := Control.new(); c.size = sz; c.custom_minimum_size = sz; c.clip_contents = true; c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new(); bg.color = Color(0.14, 0.16, 0.19); bg.size = sz; bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(bg)
	if String(it["kind"]) == "model":            # the card picture saved at import
		var tex := ModelLib.card(String(it["data"].get("mid", "")))
		if tex:
			var tr := TextureRect.new(); tr.texture = tex; tr.size = sz; tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; tr.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(tr)
	if String(it["kind"]) == "effect":           # a glow in the two colours
		var d: Dictionary = it["data"]
		bg.color = Color(0.03, 0.05, 0.07)
		var c1 := Color.from_string(String(d.get("c1", "#ffffff")), Color.WHITE); var c2 := Color.from_string(String(d.get("c2", "#ffffff")), Color.WHITE)
		var tr := TextureRect.new(); tr.texture = FxCos.tex("glow"); tr.modulate = c2; tr.size = Vector2(sz.y * 1.3, sz.y * 1.3)
		tr.position = Vector2(sz.x * 0.5 - sz.y * 0.65, -sz.y * 0.15); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(tr)
		var tr2 := TextureRect.new(); tr2.texture = FxCos.tex("core" if d.get("shape") != "star" else "star"); tr2.modulate = c1; tr2.size = Vector2(sz.y * 0.7, sz.y * 0.7)
		tr2.position = Vector2(sz.x * 0.5 - sz.y * 0.35, sz.y * 0.15); tr2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr2.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(tr2)
	if String(it["kind"]) == "map":              # footprints from above
		bg.color = Color(0.36, 0.36, 0.35)
		for r in MapCustom.card_rects(it["data"]):
			var rr := ColorRect.new(); rr.color = Color(String(r[4])); rr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rr.position = Vector2(float(r[0]) * sz.x / 100.0, float(r[1]) * sz.y / 100.0); rr.size = Vector2(maxf(2, float(r[2]) * sz.x / 100.0), maxf(2, float(r[3]) * sz.y / 100.0))
			c.add_child(rr)
	if String(it["kind"]) == "gun":              # the gun itself, rendered once into a small viewport
		var svc := SubViewportContainer.new(); svc.stretch = true; svc.size = sz; svc.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(svc)
		var vp := SubViewport.new(); vp.own_world_3d = true; vp.transparent_bg = true; vp.render_target_update_mode = SubViewport.UPDATE_ONCE; svc.add_child(vp)
		var cam := Camera3D.new(); cam.fov = 30.0; vp.add_child(cam); cam.look_at_from_position(Vector3(0, 0.05, 1.5), Vector3.ZERO)
		var lt := DirectionalLight3D.new(); lt.rotation_degrees = Vector3(-40, -30, 0); vp.add_child(lt)
		var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.72, 0.76); we.environment = e; vp.add_child(we)
		var g := GunKit.build(it["data"]); var bb: Rect2 = GunKit.layout(it["data"])["bb"]
		g.position = -Vector3(bb.get_center().x, bb.get_center().y, 0); vp.add_child(g)
	if String(it["kind"]) == "skin":
		var parts: Dictionary = it["data"].get("parts", {})
		var keys := parts.keys()
		if keys.is_empty(): return c
		var w := sz.x / keys.size()
		for i in keys.size():
			var p: Dictionary = parts[keys[i]]
			var r := ColorRect.new(); r.color = Color.from_string(String(p.get("c", "#808080")), Color.GRAY)
			r.position = Vector2(i * w, 0); r.size = Vector2(ceil(w), sz.y); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(r)
			if int(p.get("p", 0)) > 0:
				for j in 4:
					var s2 := ColorRect.new(); s2.color = Color.from_string(String(p.get("c2", "#303030")), Color.DIM_GRAY)
					s2.position = Vector2(i * w, j * sz.y / 4.0 + 6); s2.size = Vector2(ceil(w), sz.y / 10.0); s2.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(s2)
	return c
