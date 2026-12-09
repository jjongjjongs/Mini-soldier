class_name SingleScreen
extends Control
## 싱글 플레이 (로비 C안): the six solo modes as big cards (3 x 2) with what the player has done in each;
## a card opens that mode's 출격 준비 (SortieScreen) on top of this screen.

const ACCENT := Color(1.0, 0.48, 0.10)
const PANEL := Color(0.063, 0.082, 0.102)
const CARD := Color(0.07, 0.09, 0.11)
const LINE := Color(0.165, 0.196, 0.227)
const FG := Color(0.92, 0.95, 0.97)
const MUTED := Color(0.54, 0.60, 0.66)
const TAG_COL := {"좀비": [Color(0.23, 0.11, 0.08), Color(1.0, 0.61, 0.45)], "봇 대전": [Color(0.11, 0.17, 0.24), Color(0.49, 0.71, 1.0)],
	"연습": [Color(0.11, 0.23, 0.16), Color(0.44, 0.86, 0.6)], "기록": [Color(0.11, 0.23, 0.16), Color(0.44, 0.86, 0.6)]}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new(); bg.color = Color(0.043, 0.055, 0.071); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var back := Button.new(); back.text = "‹ 로비"; back.focus_mode = Control.FOCUS_NONE
	back.position = Vector2(28, 18); back.size = Vector2(110, 48); back.add_theme_font_size_override("font_size", 20)
	for k in ["normal", "hover", "pressed"]: back.add_theme_stylebox_override(k, SortieScreen._ssb(Color(0, 0, 0, 0), Color(0.17, 0.2, 0.235), 1, 10))
	back.pressed.connect(func() -> void: Sfx.play("ui"); queue_free())
	add_child(back)
	var e := SortieScreen._slabel("SOLO", 13, ACCENT); e.position = Vector2(158, 14); add_child(e)
	var t := SortieScreen._slabel("싱글 플레이", 28, FG); t.position = Vector2(156, 30); add_child(t)
	var s := SortieScreen._slabel("혼자 · 봇과 함께 · 인터넷 없이", 16, MUTED); s.position = Vector2(166 + t.get_minimum_size().x, 42); add_child(s)
	var coin := SortieScreen._slabel("◆ %d" % Missions.coins(), 20, Color(1.0, 0.8, 0.35))
	coin.anchor_left = 1.0; coin.anchor_right = 1.0; coin.offset_left = -220; coin.offset_right = -32; coin.offset_top = 30
	coin.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; add_child(coin)
	var g := GridContainer.new(); g.columns = 3
	g.add_theme_constant_override("h_separation", 14); g.add_theme_constant_override("v_separation", 14)
	g.anchor_right = 1.0; g.anchor_bottom = 1.0; g.offset_left = 28; g.offset_right = -28; g.offset_top = 92; g.offset_bottom = -24
	add_child(g)
	for i in SortieScreen.MODES.size(): g.add_child(_card(SortieScreen.MODES[i], i == 0))

func _card(m: Array, primary: bool) -> Button:
	var b := Button.new(); b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bgc := Color(0.16, 0.11, 0.05) if primary else CARD
	for k in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(k, SortieScreen._ssb(bgc, ACCENT if primary else LINE, 2 if primary else 1, 16))
	var ic := Panel.new(); ic.position = Vector2(20, 20); ic.size = Vector2(64, 64); ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.add_theme_stylebox_override("panel", SortieScreen._ssb(Color(0.055, 0.075, 0.09), ACCENT if primary else LINE, 1, 14)); b.add_child(ic)
	var icon := ModeIcon.new(); icon.kind = String(m[0]); icon.col = ACCENT if primary else Color(0.85, 0.90, 0.95)
	icon.set_anchors_preset(Control.PRESET_FULL_RECT); icon.mouse_filter = Control.MOUSE_FILTER_IGNORE; ic.add_child(icon)
	var n := SortieScreen._slabel(String(m[1]), 28, FG); n.position = Vector2(20, 96); b.add_child(n)
	var s := SortieScreen._slabel(String(m[2]), 15, MUTED); s.position = Vector2(22, 136); b.add_child(s)
	var tc: Array = TAG_COL[m[4]]
	var tg := PanelContainer.new(); var ts := SortieScreen._ssb(tc[0], Color(0, 0, 0, 0), 0, 8)
	ts.content_margin_left = 9; ts.content_margin_right = 9; ts.content_margin_top = 2; ts.content_margin_bottom = 2
	tg.add_theme_stylebox_override("panel", ts); tg.add_child(SortieScreen._slabel(String(m[4]), 12, tc[1]))
	tg.anchor_left = 1.0; tg.anchor_right = 1.0; tg.offset_top = 18; tg.offset_right = -18; tg.offset_left = -18
	tg.grow_horizontal = Control.GROW_DIRECTION_BEGIN; tg.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(tg)
	var rec := SortieScreen.record_txt(String(m[0]), "jump1" if m[0] == "minigame" else "")
	if rec != "":
		var rp := PanelContainer.new(); var rs := SortieScreen._ssb(Color(0.047, 0.063, 0.078), Color(0.137, 0.169, 0.2), 1, 9)
		rs.content_margin_left = 12; rs.content_margin_right = 12; rs.content_margin_top = 4; rs.content_margin_bottom = 4
		rp.add_theme_stylebox_override("panel", rs); rp.add_child(SortieScreen._slabel(rec, 14, Color(0.79, 0.82, 0.85)))
		rp.anchor_top = 1.0; rp.anchor_bottom = 1.0; rp.offset_left = 20; rp.offset_top = -50; rp.offset_bottom = -18
		rp.grow_vertical = Control.GROW_DIRECTION_BEGIN; rp.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(rp)
	var ar := SortieScreen._slabel("›", 36, ACCENT); ar.anchor_left = 1.0; ar.anchor_right = 1.0; ar.anchor_top = 1.0; ar.anchor_bottom = 1.0
	ar.offset_left = -40; ar.offset_top = -56; b.add_child(ar)
	var k: String = m[0]
	b.pressed.connect(func() -> void: Sfx.play("ui"); add_child(SortieScreen.for_kind(k)))
	return b
