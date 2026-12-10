class_name BoardScreen
extends Control
## 제작 › 공유 게시판: the site's share board inside the game. Cards with pictures, 받기 puts a post straight
## into 제작 (no code copying), 게시판에 올리기 posts one of my items with a picture the game takes (or one from the phone).

signal picked(ws_id: String)          # "제작에서 보기": the workshop screen selects it

const ACCENT := WorkshopScreen.ACCENT
const CARD := WorkshopScreen.CARD
const LINE := WorkshopScreen.LINE
const FG := WorkshopScreen.FG
const MUTED := WorkshopScreen.MUTED
const DIM := WorkshopScreen.DIM
const OK_C := WorkshopScreen.OK
const BAD := WorkshopScreen.BAD
const PAGE := 24
const CW := 228.0
const TABS := [["", "전체"], ["map", "맵"], ["skin", "스킨"], ["gun", "총"], ["effect", "이펙트"]]

var upload_id := ""                   # open with the upload dialog for this 제작 item

var _kind := ""
var _q := ""
var _sort := "new"
var _mine := false
var _sort_ok := true                  # false: the server has no board_list2 yet (newest first only)
var _gen := 0
var _count := 0
var _last := 0
var _chips: HBoxContainer
var _grid: GridContainer
var _state: Label
var _more: Button
var _retry: Button
var _search: LineEdit
var _mine_btn: Button
var _q_timer: SceneTreeTimer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new(); bg.color = Color(0.05, 0.06, 0.08)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var back := WorkshopScreen.button("‹ 제작", false, 22); back.position = Vector2(24, 18); back.size = Vector2(110, 46)
	back.pressed.connect(func() -> void: Sfx.play("ui"); queue_free())
	add_child(back)
	var sub := WorkshopScreen.label("SHARE BOARD", 13, DIM); sub.position = Vector2(150, 14); add_child(sub)
	var tt := WorkshopScreen.label("공유 게시판", 30, FG); tt.position = Vector2(150, 30); add_child(tt)
	var t2 := WorkshopScreen.label("다른 사람이 만든 맵 · 스킨 · 총 · 이펙트", 15, MUTED)
	t2.position = Vector2(150.0 + tt.get_minimum_size().x + 14.0, 44); add_child(t2)
	t2.visible = t2.position.x + t2.get_minimum_size().x < get_viewport_rect().size.x - 440.0

	_mine_btn = WorkshopScreen.button("내 글", false, 18); add_child(_mine_btn)
	WorkshopScreen.fit(_mine_btn, Vector2(1146, 18), Vector2(110, 46), "right")
	_mine_btn.pressed.connect(func() -> void: Sfx.play("ui"); _mine = not _mine; _load(true))
	_search = LineEdit.new(); _search.placeholder_text = "제목 · 닉네임 검색"; _search.add_theme_font_size_override("font_size", 17)
	_search.clear_button_enabled = true; add_child(_search)
	WorkshopScreen.fit(_search, Vector2(876, 18), Vector2(258, 46), "right")
	_search.text_submitted.connect(func(_t: String) -> void: _set_q())
	_search.text_changed.connect(func(_t: String) -> void:
		var tm := get_tree().create_timer(0.6); _q_timer = tm
		tm.timeout.connect(func() -> void: if _q_timer == tm and is_inside_tree(): _set_q()))

	_chips = HBoxContainer.new(); _chips.position = Vector2(24, 80); _chips.add_theme_constant_override("separation", 8); add_child(_chips)

	var pn := WorkshopScreen.panel(Vector2(24, 134), Vector2(1232, 562)); add_child(pn)
	WorkshopScreen.fit(pn, Vector2(24, 134), Vector2(1232, 562), "stretch")
	var sc := ScrollContainer.new(); WorkshopScreen.fill(sc, 12, 12, 12, 12)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; pn.add_child(sc)
	var vb := VBoxContainer.new(); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; vb.add_theme_constant_override("separation", 12); sc.add_child(vb)
	_grid = GridContainer.new(); _grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 12); _grid.add_theme_constant_override("v_separation", 12); vb.add_child(_grid)
	pn.resized.connect(func() -> void: _grid.columns = maxi(4, int((pn.size.x - 24.0 + 12.0) / (CW + 12.0))))
	_grid.columns = maxi(4, int((get_viewport_rect().size.x - 48.0 - 24.0 + 12.0) / (CW + 12.0)))
	_state = WorkshopScreen.label("", 17, MUTED); _state.custom_minimum_size = Vector2(600, 120)
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_state.size_flags_horizontal = Control.SIZE_EXPAND_FILL; vb.add_child(_state)
	var hb := HBoxContainer.new(); hb.alignment = BoxContainer.ALIGNMENT_CENTER; vb.add_child(hb)
	_retry = WorkshopScreen.button("다시 시도", false, 17); _retry.custom_minimum_size = Vector2(160, 46); hb.add_child(_retry)
	_retry.pressed.connect(func() -> void: Sfx.play("ui"); _load(true))
	_more = WorkshopScreen.button("더 보기", false, 17); _more.custom_minimum_size = Vector2(220, 46); hb.add_child(_more)
	_more.pressed.connect(func() -> void: Sfx.play("ui"); _load(false))
	_load(true)
	if upload_id != "": _upload_dialog(Workshop.get_item(upload_id))

func _set_q() -> void:
	var q := _search.text.strip_edges()
	if q == _q: return
	_q = q; _load(true)

func _draw_chips() -> void:
	for c in _chips.get_children(): c.queue_free()
	for t in TABS:
		var k: String = t[0]
		var b := _chip(t[1], k == _kind and not _mine)
		b.pressed.connect(func() -> void: Sfx.play("ui"); _kind = k; _mine = false; _load(true))
		_chips.add_child(b)
	var gap := Control.new(); gap.custom_minimum_size = Vector2(10, 1); _chips.add_child(gap)
	var sb := _chip(Lang.t("받은 순") + " ▾" if _sort == "top" else Lang.t("최신순") + " ▾", false)
	sb.disabled = _mine
	sb.pressed.connect(func() -> void:
		Sfx.play("ui")
		if not _sort_ok: WorkshopScreen.toast(self, "받은 순 정렬은 아직 준비 중이에요"); return
		_sort = "new" if _sort == "top" else "top"; _load(true))
	_chips.add_child(sb)
	for s in ["normal", "hover", "pressed"]:
		_mine_btn.add_theme_stylebox_override(s, WorkshopScreen.sb(Color(0.118, 0.086, 0.051) if _mine else Color(0, 0, 0, 0), ACCENT, 2, 10))

func _chip(t: String, on: bool) -> Button:
	var b := Button.new(); b.text = t; b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(74, 42)
	b.add_theme_font_size_override("font_size", 16)
	for s in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(s, ACCENT if on else FG)
	b.add_theme_color_override("font_disabled_color", DIM)
	for s in ["normal", "hover", "pressed", "disabled"]:
		var st := WorkshopScreen.sb(Color(0.118, 0.086, 0.051) if on else CARD, ACCENT if on else LINE, 1, 21)
		st.content_margin_left = 16; st.content_margin_right = 16
		b.add_theme_stylebox_override(s, st)
	return b

# ---------------------------------------------------------------- list
func _load(reset: bool) -> void:
	_gen += 1
	var gen := _gen
	if reset:
		_count = 0; _last = 0
		for c in _grid.get_children(): c.queue_free()
	_draw_chips()
	_more.visible = false; _retry.visible = false
	_state.visible = true; _state.text = "불러오는 중…"
	var rows: Array = []
	var full := false
	if _mine:
		for m in Board.mine():
			var r: Dictionary = await Board.rpc(self, "board_get", {"p_id": int(m["id"])})
			if gen != _gen: return
			if not r["ok"]: _fail(); return
			if r["data"] is Array and not (r["data"] as Array).is_empty(): rows.append(r["data"][0])
	else:
		var r := {}
		if _sort_ok:
			r = await Board.rpc(self, "board_list2", {"p_kind": _kind, "p_q": _q, "p_sort": _sort, "p_offset": _count, "p_limit": PAGE})
			if gen != _gen: return
			if not r["ok"] and r["err"] == "missing":
				_sort_ok = false; _sort = "new"; _draw_chips()
		if not _sort_ok:
			r = await Board.rpc(self, "board_list", {"p_kind": _kind, "p_q": _q, "p_before": _last, "p_limit": PAGE})
			if gen != _gen: return
		if not r["ok"] or not (r["data"] is Array): _fail(); return
		rows = r["data"]
		full = rows.size() >= PAGE
	for p in rows:
		if not (p is Dictionary): continue
		_grid.add_child(_card(p)); _count += 1; _last = int(p.get("id", 0))
	_more.visible = full
	_state.visible = _count == 0
	if _count == 0:
		_state.text = "아직 올린 글이 없어요.\n제작에서 작품을 고르고 '게시판에 올리기'를 눌러 보세요." if _mine else ("찾는 글이 없어요." if _q != "" else "아직 글이 없어요. 첫 글을 올려 보세요!")

func _fail() -> void:
	_state.visible = true; _state.text = "게시판을 불러오지 못했어요.\n인터넷 연결을 확인해 주세요."
	_retry.visible = true; _more.visible = false

func _pic(p: Dictionary, sz: Vector2) -> Control:
	var c := Control.new(); c.custom_minimum_size = sz; c.size = sz; c.clip_contents = true; c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new(); bg.color = Color(0.14, 0.16, 0.19); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(bg)
	var none := WorkshopScreen.label("사진 없음", 14, DIM); none.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; c.add_child(none)
	var tr := TextureRect.new(); tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; tr.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(tr)
	var name := String(p.get("img", "")) if p.get("img") != null else ""
	if name != "":
		none.text = ""
		_fill_pic(tr, name)
	return c

func _fill_pic(tr: TextureRect, name: String) -> void:
	var tex: ImageTexture = await Board.picture(self, name)
	if is_instance_valid(tr) and tex: tr.texture = tex

func _card(p: Dictionary) -> Control:
	var id := int(p.get("id", 0))
	var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(CW, 244)
	for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, WorkshopScreen.sb(CARD, LINE, 1, 10))
	var pic := _pic(p, Vector2(CW - 2, 128)); pic.position = Vector2(1, 1); b.add_child(pic)
	var tag := WorkshopScreen.label(Board.tag_of(p), 12, Color(1.0, 0.72, 0.45))
	var tp := PanelContainer.new(); tp.add_theme_stylebox_override("panel", _pad(WorkshopScreen.sb(Color(0, 0, 0, 0.62), Color(0, 0, 0, 0), 0, 6), 7, 1))
	tp.position = Vector2(8, 8); tp.mouse_filter = Control.MOUSE_FILTER_IGNORE; tp.add_child(tag); b.add_child(tp)
	var nm := Label.new(); nm.text = String(p.get("title", "")); nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nm.add_theme_font_size_override("font_size", 16); nm.add_theme_color_override("font_color", FG); nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nm.position = Vector2(10, 134); nm.size = Vector2(CW - 20, 24); nm.clip_text = true; b.add_child(nm)
	var meta := Label.new(); meta.text = "%s · %s · %s" % [String(p.get("nick", "")), Lang.t("받음 %d") % int(p.get("copies", 0)), Board.ago(String(p.get("created_at", "")))]
	meta.add_theme_font_size_override("font_size", 12); meta.add_theme_color_override("font_color", MUTED); meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta.position = Vector2(10, 160); meta.size = Vector2(CW - 20, 20); meta.clip_text = true; b.add_child(meta)
	var g := WorkshopScreen.button("받기", true, 16); g.position = Vector2(10, 190); g.size = Vector2(CW - 20, 42); b.add_child(g)
	_got_look(g, id)
	g.pressed.connect(func() -> void:
		Sfx.play("ui")
		var have := Board.got(id)
		if have != "": picked.emit(have); queue_free(); return
		_receive(p, g))
	b.pressed.connect(func() -> void: Sfx.play("ui"); _post_dialog(p, g))
	return b

static func _pad(s: StyleBoxFlat, x: float, y: float) -> StyleBoxFlat:
	s.content_margin_left = x; s.content_margin_right = x; s.content_margin_top = y; s.content_margin_bottom = y
	return s

## 받기 (orange) or ✓ 받음 · 열기 (green outline)
func _got_look(g: Button, id: int) -> void:
	var have := Board.got(id) != ""
	g.text = "✓ 받음 · 열기" if have else "받기"
	var col := OK_C if have else Color(0.08, 0.06, 0.04)
	for s in ["font_color", "font_hover_color", "font_pressed_color"]: g.add_theme_color_override(s, col)
	for s in ["normal", "hover", "pressed"]:
		g.add_theme_stylebox_override(s, WorkshopScreen.sb(Color(0, 0, 0, 0) if have else ACCENT, OK_C if have else ACCENT, 2, 10))

## -> the 제작 id ("" = failed; a toast says why)
func _receive(p: Dictionary, g: Button) -> String:
	if is_instance_valid(g): g.disabled = true
	var r: Dictionary = await Board.receive(self, int(p.get("id", 0)))
	if is_instance_valid(g): g.disabled = false; _got_look(g, int(p.get("id", 0)))
	if not r["ok"]:
		WorkshopScreen.toast(self, {"net": "받지 못했어요. 인터넷 연결을 확인해 주세요", "gone": "지워진 글이에요", "bad": "이 버전에서는 열 수 없는 작품이에요 (게임을 업데이트해 주세요)"}[r["err"]])
		return ""
	WorkshopScreen.toast(self, Lang.t("'%s' 를 받았어요 · 제작에 들어갔어요") % String(Workshop.get_item(String(r["ws"])).get("name", "")))
	return String(r["ws"])

# ---------------------------------------------------------------- one post
func _modal(sz: Vector2) -> ColorRect:
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.7); dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(dim)
	var p := WorkshopScreen.panel(Vector2.ZERO, sz)
	p.anchor_left = 0.5; p.anchor_right = 0.5; p.anchor_top = 0.5; p.anchor_bottom = 0.5
	p.offset_left = -sz.x / 2; p.offset_right = sz.x / 2; p.offset_top = -sz.y / 2; p.offset_bottom = sz.y / 2
	dim.add_child(p)
	return dim

func _post_dialog(p: Dictionary, card_btn: Button) -> void:
	var id := int(p.get("id", 0))
	var dim := _modal(Vector2(1060, 560))
	var pn: Control = dim.get_child(0)
	var pic := _pic(p, Vector2(590, 400)); pic.position = Vector2(20, 20); pn.add_child(pic)
	(pic.get_child(2) as TextureRect).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var note := WorkshopScreen.label("사진은 올린 사람이 넣은 것이에요", 13, DIM); note.position = Vector2(20, 428); pn.add_child(note)
	var x := 634.0; var w := 406.0
	var tag := WorkshopScreen.label(Board.tag_of(p), 14, Color(1.0, 0.72, 0.45)); tag.position = Vector2(x, 20); pn.add_child(tag)
	var tt := Label.new(); tt.text = String(p.get("title", "")); tt.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tt.add_theme_font_size_override("font_size", 26); tt.add_theme_color_override("font_color", FG)
	tt.position = Vector2(x, 42); tt.size = Vector2(w, 36); tt.clip_text = true; pn.add_child(tt)
	var meta := WorkshopScreen.label("%s · %s · %s" % [String(p.get("nick", "")), Board.ago(String(p.get("created_at", ""))), Lang.t("받음 %d") % int(p.get("copies", 0))], 15, MUTED)
	meta.position = Vector2(x, 84); pn.add_child(meta)
	var g := WorkshopScreen.button("받기", true, 22); g.position = Vector2(x, 126); g.size = Vector2(w, 58); pn.add_child(g)
	var hint := WorkshopScreen.label("", 14, MUTED); hint.position = Vector2(x, 194); hint.size = Vector2(w, 44); hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; pn.add_child(hint)
	var act := WorkshopScreen.button("", true, 18); act.position = Vector2(x, 250); act.size = Vector2(w, 50); pn.add_child(act)
	var see := WorkshopScreen.button("제작에서 보기", false, 17); see.position = Vector2(x, 310); see.size = Vector2(w, 46); pn.add_child(see)
	var kind := String(p.get("kind", ""))
	var look := func() -> void:
		var have := Board.got(id)
		g.visible = have == ""; act.visible = have != ""; see.visible = have != ""
		act.text = "바로 플레이" if kind == "map" else "바로 장착"
		hint.text = Lang.t("✓ 받았어요 · 제작 › %s에 들어 있어요") % Lang.t(String(Board.KINDS.get(kind, ""))) if have != "" \
			else Lang.t("받으면 코드 복사 없이 제작 › %s에 바로 들어가요") % Lang.t(String(Board.KINDS.get(kind, "")))
		hint.add_theme_color_override("font_color", OK_C if have != "" else MUTED)
		if have != "": hint.position.y = 126; act.position.y = 176; see.position.y = 236
	look.call()
	g.pressed.connect(func() -> void:
		Sfx.play("ui")
		await _receive(p, g)
		if is_instance_valid(card_btn): _got_look(card_btn, id)
		if is_instance_valid(dim): look.call())
	act.pressed.connect(func() -> void: Sfx.play("ui"); _use(Board.got(id)))
	see.pressed.connect(func() -> void: Sfx.play("ui"); picked.emit(Board.got(id)); queue_free())
	var bw := (w - 20.0) / 3.0
	var cp := WorkshopScreen.button("코드 복사", false, 15); cp.position = Vector2(x, 494); cp.size = Vector2(bw, 46); pn.add_child(cp)
	cp.pressed.connect(func() -> void:
		Sfx.play("ui")
		var r: Dictionary = await Board.rpc(self, "board_get", {"p_id": id})
		if not r["ok"] or not (r["data"] is Array) or (r["data"] as Array).is_empty(): WorkshopScreen.toast(self, "복사하지 못했어요"); return
		DisplayServer.clipboard_set(String(r["data"][0].get("code", "")))
		WorkshopScreen.toast(self, "코드를 복사했어요"))
	var pw := Board.my_pw(id)
	var rp := WorkshopScreen.button("내 글 삭제" if pw != "" else "신고", false, 15); rp.position = Vector2(x + bw + 10, 494); rp.size = Vector2(bw, 46); pn.add_child(rp)
	rp.add_theme_color_override("font_color", BAD)
	var armed := [false]
	rp.pressed.connect(func() -> void:
		Sfx.play("ui")
		if not armed[0]:
			armed[0] = true; rp.text = "한 번 더 누르기"; return
		rp.disabled = true
		if pw != "":
			var r: Dictionary = await Board.rpc(self, "board_delete", {"p_id": id, "p_pw": pw})
			if not r["ok"] or r["data"] != true:
				WorkshopScreen.toast(self, "지우지 못했어요"); if is_instance_valid(rp): rp.disabled = false
				return
			Board.drop_mine(id); WorkshopScreen.toast(self, "글을 지웠어요")
			if is_instance_valid(dim): dim.queue_free()
			_load(true)
		else:
			var r: Dictionary = await Board.rpc(self, "board_report", {"p_id": id})
			WorkshopScreen.toast(self, "신고했어요. 운영자가 확인할게요" if r["ok"] else "신고하지 못했어요")
			if is_instance_valid(rp): rp.text = "신고함")
	var cl := WorkshopScreen.button("닫기", false, 15); cl.position = Vector2(x + (bw + 10) * 2, 494); cl.size = Vector2(bw, 46); pn.add_child(cl)
	cl.pressed.connect(func() -> void: Sfx.play("ui"); dim.queue_free())

## 바로 플레이 (a map: the sortie screen of a mode it has, this map picked) / 바로 장착
func _use(ws: String) -> void:
	var it := Workshop.get_item(ws)
	if it.is_empty(): return
	match String(it["kind"]):
		"map":
			var md := MapCustom.modes(it["data"])
			var k := ""
			for c in [["bomb", "bomb"], ["tdm", "team"], ["dm", "dm"], ["jump", "minigame"], ["zombie", "survival"]]:
				if md.get(c[0], false): k = c[1]; break
			if k == "": WorkshopScreen.toast(self, "스폰이 없는 맵이라 플레이할 수 없어요"); return
			Controls.sel_map = ws; Controls.save_settings()
			var s := SortieScreen.for_kind(k)
			if s: get_tree().current_scene.add_child(s)
		"gun":
			Controls.loadout[0] = ws; Controls.save_settings()
			WorkshopScreen.toast(self, "주무기에 장착했어요")
		"effect":
			Profile.equip_ws(ws); WorkshopScreen.toast(self, "장착했어요")
		"skin":
			WorkshopScreen.toast(self, "장착했어요" if Profile.equip_ws(ws) else "이 캐릭터를 먼저 상점에서 사야 해요")

# ---------------------------------------------------------------- upload
func _upload_dialog(it: Dictionary) -> void:
	if Board.cannot(it) != "": WorkshopScreen.toast(self, Board.cannot(it)); return
	var dim := _modal(Vector2(1000, 600))
	var pn: Control = dim.get_child(0)
	var t := WorkshopScreen.label("게시판에 올리기", 22, FG); t.position = Vector2(20, 14); pn.add_child(t)
	var box := Control.new(); box.position = Vector2(20, 56); box.size = Vector2(440, 248); box.clip_contents = true; pn.add_child(box)
	var bg := ColorRect.new(); bg.color = Color(0.14, 0.16, 0.19); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); box.add_child(bg)
	var tr := TextureRect.new(); tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; box.add_child(tr)
	var src := WorkshopScreen.label("사진 찍는 중…", 12, FG)
	var sp := PanelContainer.new(); sp.add_theme_stylebox_override("panel", _pad(WorkshopScreen.sb(Color(0, 0, 0, 0.62), Color(0, 0, 0, 0), 0, 6), 7, 1))
	sp.position = Vector2(8, 8); sp.add_child(src); box.add_child(sp)
	var st := {"img": null, "n": 0, "busy": false}
	var kind := String(it["kind"])
	var shoot := func() -> void:
		src.text = "사진 찍는 중…"
		var img: Image = await BoardShot.shoot(self, it, int(st["n"]))
		if not is_instance_valid(dim): return
		st["img"] = img; tr.texture = ImageTexture.create_from_image(img); src.text = "자동으로 찍은 사진"
	var again := WorkshopScreen.button("다시 찍기", false, 15); again.position = Vector2(20, 314); again.size = Vector2(215, 44); pn.add_child(again)
	again.disabled = BoardShot.angles(kind) <= 1
	again.pressed.connect(func() -> void: Sfx.play("ui"); st["n"] = int(st["n"]) + 1; shoot.call())
	var gal := WorkshopScreen.button("갤러리에서 고르기", false, 15); gal.position = Vector2(245, 314); gal.size = Vector2(215, 44); pn.add_child(gal)
	gal.pressed.connect(func() -> void:
		Sfx.play("ui")
		_gallery(func(img: Image) -> void:
			if not is_instance_valid(dim): return
			st["img"] = img; tr.texture = ImageTexture.create_from_image(img); src.text = "갤러리에서 고른 사진"))
	var notes := "· 한 시간에 5개까지 올릴 수 있어요\n· 링크가 들어간 제목은 올라가지 않아요\n· 올린 글은 사이트 게시판에도 보여요"
	if Board.post_of(String(it["id"])) != 0: notes = "· 이미 올린 작품이에요 (다시 올리면 글이 하나 더 생겨요)\n" + notes
	var nl := WorkshopScreen.label(notes, 13, MUTED); nl.position = Vector2(20, 372); pn.add_child(nl)

	var x := 484.0; var w := 496.0
	var l1 := WorkshopScreen.label("종류", 13, MUTED); l1.position = Vector2(x, 52); pn.add_child(l1)
	var kd := WorkshopScreen.label(Board.tag_of({"kind": kind, "sub": Board.sub_of(it)}) + Lang.t(" (자동)"), 17, Color(1.0, 0.72, 0.45)); kd.position = Vector2(x, 72); pn.add_child(kd)
	var l2 := WorkshopScreen.label("제목 (2~30자)", 13, MUTED); l2.position = Vector2(x, 112); pn.add_child(l2)
	var title := LineEdit.new(); title.text = String(it.get("name", "")); title.max_length = 30; title.position = Vector2(x, 134); title.size = Vector2(w, 48)
	title.add_theme_font_size_override("font_size", 18); pn.add_child(title)
	var l3 := WorkshopScreen.label("닉네임 (2~12자) · 한 번 정하면 기억해요", 13, MUTED); l3.position = Vector2(x, 196); pn.add_child(l3)
	var nick := LineEdit.new(); nick.text = Board.nick(); nick.max_length = 12; nick.position = Vector2(x, 218); nick.size = Vector2(w, 48)
	nick.add_theme_font_size_override("font_size", 18); pn.add_child(nick)
	var l4 := WorkshopScreen.label("삭제 비밀번호는 게임이 만들어 이 기기에 저장해요 (입력 안 해도 돼요)\n올린 글은 게시판 › 내 글에서 지울 수 있어요", 13, MUTED); l4.position = Vector2(x, 280); pn.add_child(l4)
	var msg := WorkshopScreen.label("", 15, BAD); msg.position = Vector2(x, 470); msg.size = Vector2(w, 44); msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; pn.add_child(msg)
	var no := WorkshopScreen.button("취소", false, 18); no.position = Vector2(x, 526); no.size = Vector2(150, 54); pn.add_child(no)
	no.pressed.connect(func() -> void: Sfx.play("ui"); dim.queue_free())
	var go := WorkshopScreen.button("올리기", true, 21); go.position = Vector2(x + 162, 526); go.size = Vector2(w - 162, 54); pn.add_child(go)
	go.pressed.connect(func() -> void:
		if st["busy"]: return
		Sfx.play("ui")
		msg.add_theme_color_override("font_color", BAD)
		if nick.text.strip_edges().length() < 2: msg.text = Board.err_text("nick"); return
		if title.text.strip_edges().length() < 2: msg.text = Board.err_text("title"); return
		st["busy"] = true; go.disabled = true; no.disabled = true
		msg.add_theme_color_override("font_color", MUTED); msg.text = "올리는 중…"
		var r: Dictionary = await Board.upload(self, it, title.text, nick.text, st["img"])
		if not is_instance_valid(dim): return
		st["busy"] = false; go.disabled = false; no.disabled = false
		if not r["ok"]:
			msg.add_theme_color_override("font_color", BAD); msg.text = Board.err_text(String(r["err"])); return
		dim.queue_free()
		WorkshopScreen.toast(self, "게시판에 올렸어요")
		_kind = ""; _q = ""; _search.text = ""; _sort = "new"; _mine = false; _load(true))
	shoot.call()

# ---------------------------------------------------------------- pictures on the phone
## newest pictures of the phone's camera / screenshot / download folders: [path]
static func gallery_files(limit := 60) -> Array:
	var dirs := []
	var env := OS.get_environment("MS_GALLERY_DIR")
	if env != "": dirs = [env]
	else:
		var dc := OS.get_system_dir(OS.SYSTEM_DIR_DCIM); var pi := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
		dirs = [dc + "/Camera", dc + "/Screenshots", dc, pi, pi + "/Screenshots", OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)]
	var found := []
	for d in dirs:
		var da := DirAccess.open(d)
		if da == null: continue
		var names := Array(da.get_files()).filter(func(f): return String(f).get_extension().to_lower() in ["jpg", "jpeg", "png", "webp"])
		names.sort(); names.reverse()                       # camera / screenshot names carry the date: newest first
		for f in names.slice(0, 120):
			var p := String(d) + "/" + String(f)
			found.append([FileAccess.get_modified_time(p), p])
	found.sort_custom(func(a, b): return a[0] > b[0])
	return found.slice(0, limit).map(func(e): return e[1])

func _gallery(on_pick: Callable) -> void:
	var dim := _modal(Vector2(1040, 600))
	var pn: Control = dim.get_child(0)
	var t := WorkshopScreen.label("사진 고르기", 22, FG); t.position = Vector2(20, 14); pn.add_child(t)
	var t2 := WorkshopScreen.label("최근 사진 · 카메라 / 스크린샷 / 다운로드", 14, MUTED); t2.position = Vector2(20 + t.get_minimum_size().x + 14, 22); pn.add_child(t2)
	var stop := [false]
	var cl := WorkshopScreen.button("닫기", false, 16); cl.position = Vector2(910, 12); cl.size = Vector2(110, 44); pn.add_child(cl)
	cl.pressed.connect(func() -> void: Sfx.play("ui"); stop[0] = true; dim.queue_free())
	var sc := ScrollContainer.new(); sc.position = Vector2(16, 66); sc.size = Vector2(1008, 518)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; pn.add_child(sc)
	var grid := GridContainer.new(); grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8); sc.add_child(grid)
	if not ModelLib.can_read():
		var m := WorkshopScreen.label("사진을 보려면 '모든 파일 접근' 권한이 필요해요.\n아래 버튼을 눌러 허용한 뒤 돌아와서 '다시 보기'를 눌러 주세요.", 16, MUTED)
		m.position = Vector2(40, 160); pn.add_child(m)
		var a := WorkshopScreen.button("권한 허용", true, 18); a.position = Vector2(40, 240); a.size = Vector2(200, 52); pn.add_child(a)
		a.pressed.connect(func() -> void: Sfx.play("ui"); ModelLib.ask_permission())
		var r := WorkshopScreen.button("다시 보기", false, 18); r.position = Vector2(252, 240); r.size = Vector2(200, 52); pn.add_child(r)
		r.pressed.connect(func() -> void: Sfx.play("ui"); dim.queue_free(); _gallery(on_pick))
		return
	var files := BoardScreen.gallery_files()
	if files.is_empty():
		var m := WorkshopScreen.label("사진이 없어요.\n게임 화면을 스크린샷으로 찍은 뒤 다시 열어 보세요.", 16, MUTED); m.position = Vector2(40, 160); pn.add_child(m)
		return
	var btns := []
	for f in files:
		var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(192, 120); b.clip_contents = true
		for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, WorkshopScreen.sb(Color(0.14, 0.16, 0.19), LINE, 1, 8))
		var tr := TextureRect.new(); tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; tr.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(tr)
		var path := String(f)
		b.pressed.connect(func() -> void:
			Sfx.play("ui")
			var img := Image.load_from_file(path)
			if img == null or img.is_empty(): WorkshopScreen.toast(self, "이 사진은 열 수 없어요"); return
			var k := minf(1.0, float(Board.PIC.x) / float(maxi(img.get_width(), img.get_height())))
			if k < 1.0: img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
			stop[0] = true; dim.queue_free(); on_pick.call(img))
		grid.add_child(b); btns.append(tr)
	WorkerThreadPool.add_task(func() -> void:                 # small pictures, decoded off the main thread
		for i in files.size():
			if stop[0]: return
			var img := Image.load_from_file(String(files[i]))
			if img == null or img.is_empty(): continue
			var k := 240.0 / float(maxi(1, mini(img.get_width(), img.get_height())))
			if k < 1.0: img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_BILINEAR)
			BoardScreen._thumb_set.call_deferred(btns[i], img, stop))

static func _thumb_set(tr: Variant, img: Image, stop: Array) -> void:
	if stop[0] or not is_instance_valid(tr): return
	(tr as TextureRect).texture = ImageTexture.create_from_image(img)
