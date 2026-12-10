class_name SortieScreen
extends Control
## 출격 준비 (시안 A안): after picking a mode — map list | bot difficulty | loadout,
## then 출격. Choices persist (Controls.sel_map / bot_diff / loadout).

const ACCENT := Color(1.0, 0.48, 0.10)
const PANEL := Color(0.063, 0.082, 0.102)
const CARD := Color(0.051, 0.071, 0.086)
const LINE := Color(0.122, 0.149, 0.176)
const LINE2 := Color(0.133, 0.165, 0.196)
const SEL_BG := Color(0.118, 0.086, 0.051)
const FG := Color(0.92, 0.95, 0.97)
const MUTED := Color(0.54, 0.60, 0.66)
const SOFT := Color(0.65, 0.71, 0.75)

# maps drawn from their plan (assets/maps/<plan>.json) — see MapPlan
const BOMB_MAPS := [
	{"id": "quarter", "plan": "quarter2", "name": "구도심", "en": "OLD QUARTER", "size": "112×100m", "tag": "실내 2층 · 낮은 창 · 지하 통로", "ready": true, "ground": Color("2a2d31")},
	{"id": "dockside", "plan": "dockside2", "name": "항만 창고", "en": "DOCKSIDE", "size": "120×104m", "tag": "창고 2층 A · 부두 B · 배수 터널", "ready": true, "ground": Color("2a2d31")},
	{"id": "temple", "name": "산사", "en": "MOUNTAIN TEMPLE", "size": "140×120m", "tag": "대웅전 실내 A · 경회루 B · 만세루 2층 · 석굴",
		"rects": [[20, 4, 40, 36, "1d4a63"], [45, 18, 45, 36, "d6cfbf"], [18, 52, 70, 26, "b5ab92"], [36, 76, 34, 16, "8c8678"], [58, 30, 10, 8, "ff7a1a"], [16, 18, 18, 14, "f2c14e"]],
		"ready": true, "ground": Color("31402c")},
	{"id": "facility", "plan": "facility2", "name": "연구 시설", "en": "FACILITY", "size": "120×104m", "tag": "아트리움 2층 다리 · 연구동 실내 · 낮은 창", "ready": true, "ground": Color("2a2d31")},
]
const MAPS := [
	{"id": "downtown", "plan": "downtown4", "name": "다운타운", "en": "DOWNTOWN", "size": "84×68m · 6–12명", "tag": "로비 2층 회랑 · 상점 2층 · 낮은 창 · 지하도", "ready": true, "ground": Color("2a2d31")},
	{"id": "bazaar", "plan": "bazaar4", "name": "사막 시장", "en": "BAZAAR", "size": "84×68m · 6–12명", "tag": "시장 홀 실내 · 찻집 2층 · 낮은 창 · 수로 다리", "ready": true, "ground": Color("3a3226")},
	{"id": "cell", "plan": "cell4", "name": "교도소", "en": "CELLBLOCK", "size": "84×68m · 6–12명", "tag": "감방동 2단 · 감시탑 2층 · 식당 · 탈옥 터널", "ready": true, "ground": Color("2a2e33")},
	{"id": "snipe", "plan": "snipe2", "name": "협곡 전초기지", "en": "CANYON OUTPOST · 스나전", "size": "108×72m", "tag": "스나전 · 저격총만 · 저격 집 2층 · 능선 · 참호 터널", "ready": true, "ground": Color("3a3226")},
	{"id": "harbor", "plan": "harbor4", "name": "컨테이너 항구", "en": "HARBOR", "size": "84×68m · 6–12명", "tag": "창고 중2층 · 사무동 2층 · 야적장 · 부두", "ready": true, "ground": Color("263038")},
]
const ZOMBIE_MAPS := [
	{"id": "ruins", "name": "폐허 도심", "en": "RUINED DOWNTOWN", "size": "76×60m · 좀비 전용", "tag": "지하철 광장 · 약국 2층 · 쇼핑몰 · 군 검문소 · 병원 응급실",
		"rects": [[3, 63, 42, 33, "4a4540"], [47, 50, 50, 46, "2c2d30"], [3, 3, 42, 58, "5b6068"], [47, 3, 50, 45, "4a5a4a"], [60, 85, 12, 8, "ff7a1a"], [9, 6, 38, 40, "6b7280"]],
		"ready": true, "ground": Color("2b2a2e")},
	{"id": "bridge", "name": "무너진 다리", "en": "COLLAPSED BRIDGE", "size": "78×68m · 좀비 전용", "tag": "강바닥 캠프 · 교각 정비실 · 경사판 · 검문소 초소 · 다리 위 헬기장",
		"rects": [[0, 0, 41, 41, "4a5a4a"], [0, 59, 41, 41, "31402c"], [82, 0, 18, 100, "31402c"], [45, 0, 33, 100, "8c8678"], [65, 0, 12, 100, "1d4a63"],
			[0, 41, 51, 18, "6b7280"], [44, 43, 10, 14, "5f5a52"], [54, 43, 13, 14, "a09a8c"], [46, 12, 16, 25, "b5ab92"], [56, 29, 3, 3, "ff7a1a"], [5, 43, 9, 12, "e9e4d8"]],
		"ready": true, "ground": Color("2b2a2e")},
	{"id": "school", "plan": "school4", "name": "폐교", "en": "ABANDONED SCHOOL", "size": "76×60m · 좀비 전용", "tag": "교실 2층 · 긴 복도 · 체육관 · 낮은 창으로 좀비 침입", "ready": true, "ground": Color("2b2a2e")},
	{"id": "reststop", "plan": "reststop4", "name": "폐휴게소", "en": "REST STOP", "size": "64×56m · 좀비 전용", "tag": "편의점 2층 · 주유소 지붕 · 식당 · 모텔 2층 · 구역 개방", "ready": true, "ground": Color("2b2a2e")},
]
const TRAIN_MAPS := [
	{"id": "range", "name": "훈련장", "en": "TRAINING", "size": "64×54m · 혼자", "tag": "사격장 · 더미 · 무기 보관대 · 킬하우스 · 이동 코스",
		"rects": [[27, 2, 46, 48, "8c8678"], [27, 54, 46, 17, "5f5a52"], [2, 22, 26, 34, "b9b2a6"], [74, 20, 22, 30, "b9b2a6"], [74, 60, 22, 22, "a09a8c"], [32, 88, 36, 8, "f05a52"]], "ready": true, "ground": Color("2a2d31")},
]
const MINI_MAPS := [
	{"id": "jump1", "name": "구름 계단", "en": "CLOUD STEPS", "size": "5 스테이지 · 혼자", "tag": "기초 점프 · 좁은 길 · 움직이는 발판 · 사라지는 발판 · 정상 탑",
		"rects": [[44, 88, 12, 12, "e9e4d8"], [42, 64, 16, 22, "ff9a3c"], [40, 44, 22, 18, "3cc6c0"], [38, 26, 24, 16, "9b6cf0"], [40, 10, 20, 14, "ffd23c"], [44, 0, 12, 9, "ffc83a"]], "ready": true, "ground": Color("9cc4ee")},
	{"id": "jump2", "name": "시계탑", "en": "CLOCK TOWER", "size": "6 구간 · 혼자 · 어려움", "tag": "톱니바퀴 · 빨간 바닥 · 회전 막대 · 깜빡이 · 컨베이어 + 진자 · 탑 벽",
		"rects": [[38, 38, 24, 24, "b49a84"], [82, 44, 12, 12, "e9e4d8"], [70, 72, 14, 14, "e0a040"], [40, 84, 18, 12, "ff9a3c"], [8, 66, 16, 16, "3cc6c0"], [6, 30, 14, 18, "ff5fa8"], [24, 6, 22, 12, "2c2d33"], [62, 8, 14, 14, "2fbf5b"]], "ready": true, "ground": Color("5a1a08")},
]
const KIND_COL := {"street": "8c8678", "plaza": "b9b2a6", "siteA": "ff7a1a", "siteB": "f2c14e", "att": "f05a52", "def": "56a8ff",
	"room": "5f5a52", "tunnel": "1d4a63", "water": "1d4a63"}

static func map_name(id: String) -> String:
	if Workshop.is_ws(id): return String(Workshop.get_item(id).get("name", "제작 맵"))
	if BuiltinMaps.has(id): return String(BuiltinMaps.LIST[id]["name"])
	for m in BOMB_MAPS + MAPS + TRAIN_MAPS + ZOMBIE_MAPS + MINI_MAPS:
		if m["id"] == id: return m["name"]
	return id

static func _thumb_rects(m: Dictionary) -> Array:
	if not m.has("plan"): return m["rects"]
	var p = JSON.parse_string(FileAccess.get_file_as_string("res://assets/maps/%s.json" % m["plan"]))
	if p == null: return []
	var sx := 100.0 / float(p["W"]); var sy := 100.0 / float(p["H"])
	var out := []
	for sp in p["spaces"]:
		if sp[6] != null and sp[0] == "street": continue   # passages under bridges
		var k := String(sp[0])
		if not KIND_COL.has(k): continue
		out.append([float(sp[1]) * sx, float(sp[2]) * sy, (float(sp[3]) - float(sp[1])) * sx, (float(sp[4]) - float(sp[2])) * sy, KIND_COL[k]])
	for r in p["ramps"]:
		out.append([float(r[0]) * sx, float(r[1]) * sy, (float(r[2]) - float(r[0])) * sx, (float(r[3]) - float(r[1])) * sy, "a09a8c"])
	return out

var title := ""
var subtitle := ""
var scene := ""
var kind := ""          # survival / dm / team / bomb / training / minigame

var _map_col: Panel
var _mid: VBoxContainer
var _right: VBoxContainer
var _summary: Label
var _view_btns: Array = []   # [1인칭, 3인칭]
var _W := Vector3.ZERO       # column widths (left, middle, right)

func setup(t: String, sub: String, sc: String, k: String) -> SortieScreen:
	title = t; subtitle = sub; scene = sc; kind = k
	return self

## the six single-player modes: [kind, title, subtitle, scene, tag]
const MODES := [
	["survival", "웨이브 서바이벌", "PvE · 좀비 방어 · 보스 웨이브", "res://Main.tscn", "좀비"],
	["dm", "데스매치", "개인전 · 봇 최대 11명", "res://Deathmatch.tscn", "봇 대전"],
	["team", "팀 데스매치", "최대 6 vs 6 · 봇 팀원", "res://TeamDeathmatch.tscn", "봇 대전"],
	["bomb", "폭파미션", "최대 6 vs 6 · 폭탄 설치/해체", "res://BombMode.tscn", "봇 대전"],
	["training", "훈련", "훈련장 · 표적 사격 · 무기 시험", "res://Training.tscn", "연습"],
	["minigame", "미니게임", "점프맵 · 시계탑 · 기록 도전", "res://JumpMap.tscn", "기록"],
]
const TAB_NAMES := {"survival": "서바이벌", "dm": "데스매치", "team": "팀 데스매치", "bomb": "폭파미션", "training": "훈련", "minigame": "미니게임"}

static func for_kind(k: String) -> SortieScreen:
	for m in MODES:
		if m[0] == k: return SortieScreen.new().setup(m[1], m[2], m[3], m[0])
	return null

## the three column widths for this screen width (phones are 1280..1600 wide here)
static func cols(w: float) -> Vector3:
	var av := w - 28.0 * 2.0 - 16.0 * 2.0
	return Vector3(roundf(av * 0.41), roundf(av * 0.27), av - roundf(av * 0.41) - roundf(av * 0.27))

func _ready() -> void:
	Controls.set_zmode(kind == "survival")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new(); bg.color = Color(0.043, 0.055, 0.071)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)
	if not _map_ready(Controls.sel_map): Controls.sel_map = {"bomb": "quarter", "training": "range", "survival": "reststop", "minigame": "jump1"}.get(kind, "downtown")
	var vs := get_viewport_rect().size
	_W = cols(vs.x)

	# --- top bar: back, title, mode tabs (switch without going back) ---
	var back := _btn("‹ 싱글", 20, Vector2(28, 18), Vector2(110, 48))
	for k in ["normal", "hover", "pressed"]: back.add_theme_stylebox_override(k, _sb(Color(0, 0, 0, 0), Color(0.17, 0.2, 0.235), 1, 10))
	back.pressed.connect(func() -> void: Sfx.play("ui"); queue_free())
	add_child(back)
	var eyebrow := _label("SOLO · 출격 준비", 13, ACCENT); eyebrow.position = Vector2(158, 14); add_child(eyebrow)
	var tl := _label(Lang.t(title), 28, FG); tl.position = Vector2(156, 30); add_child(tl)
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 6)
	var tab_w := 0.0
	for m in MODES:
		var on: bool = m[0] == kind
		var tb := Button.new(); tb.text = TAB_NAMES[m[0]]; tb.focus_mode = Control.FOCUS_NONE
		tb.add_theme_font_size_override("font_size", 16)
		tb.add_theme_color_override("font_color", Color(0.1, 0.06, 0.02) if on else MUTED)
		tb.add_theme_color_override("font_hover_color", Color(0.1, 0.06, 0.02) if on else FG)
		var st := _sb(ACCENT if on else CARD, ACCENT if on else LINE2, 1, 20); st.content_margin_left = 14; st.content_margin_right = 14
		for k in ["normal", "hover", "pressed"]: tb.add_theme_stylebox_override(k, st)
		tb.custom_minimum_size = Vector2(0, 42)
		var mk: String = m[0]
		tb.pressed.connect(func() -> void: if mk != kind: Sfx.play("ui"); _switch(mk))
		tabs.add_child(tb)
	tabs.anchor_left = 1.0; tabs.anchor_right = 1.0; tabs.offset_right = -28; tabs.offset_left = -28; tabs.offset_top = 22
	tabs.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(tabs)
	tab_w = tabs.get_combined_minimum_size().x
	var sl := _label(Lang.t(subtitle), 16, MUTED); sl.position = Vector2(166 + tl.get_minimum_size().x, 42)
	sl.visible = 166 + tl.get_minimum_size().x + sl.get_minimum_size().x + 20 < vs.x - 28 - tab_w
	add_child(sl)

	# --- columns: maps | settings | loadout + start ---
	var top := 92.0
	var h := vs.y - top - 24.0
	_map_col = _panel(Vector2(28, top), Vector2(_W.x, h)); add_child(_map_col)
	var c2 := _panel(Vector2(28 + _W.x + 16, top), Vector2(_W.y, h)); add_child(c2)
	_mid = VBoxContainer.new(); _mid.position = Vector2(18, 14); _mid.size = Vector2(_W.y - 36, h - 28)
	_mid.add_theme_constant_override("separation", 8); c2.add_child(_mid)
	var c3 := _panel(Vector2(28 + _W.x + 16 + _W.y + 16, top), Vector2(_W.z, h)); add_child(c3)
	_right = VBoxContainer.new(); _right.position = Vector2(18, 14); _right.size = Vector2(_W.z - 36, h - 200)
	_right.add_theme_constant_override("separation", 7); c3.add_child(_right)
	# bottom of the right column: 이번 판 · view · 출격
	var sep := ColorRect.new(); sep.color = LINE2; sep.position = Vector2(18, h - 186); sep.size = Vector2(_W.z - 36, 1); c3.add_child(sep)
	var cap := _label("이번 판", 12, MUTED); cap.position = Vector2(18, h - 176); c3.add_child(cap)
	_summary = _label("", 18, FG); _summary.position = Vector2(18, h - 158); _summary.size = Vector2(_W.z - 36, 26)
	_summary.clip_text = true; c3.add_child(_summary)
	var vbox := HBoxContainer.new(); vbox.add_theme_constant_override("separation", 8)
	vbox.position = Vector2(18, h - 124); vbox.size = Vector2(_W.z - 36, 38); c3.add_child(vbox)
	for t in [["1인칭", true], ["3인칭", false]]:
		var b := Button.new(); b.text = t[0]; b.focus_mode = Control.FOCUS_NONE; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 38); b.add_theme_font_size_override("font_size", 16); b.add_theme_color_override("font_color", FG)
		var fp: bool = t[1]
		b.pressed.connect(func() -> void: Sfx.play("ui"); Controls.view_fp = fp; _refresh())
		vbox.add_child(b); _view_btns.append(b)
	var go := Button.new(); go.text = "출격 ›"; go.focus_mode = Control.FOCUS_NONE
	go.add_theme_font_size_override("font_size", 26)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]: go.add_theme_color_override(k, Color(0.08, 0.05, 0.02))
	for k in ["normal", "hover", "pressed"]: go.add_theme_stylebox_override(k, _sb(ACCENT, ACCENT, 0, 12))
	go.position = Vector2(18, h - 78); go.size = Vector2(_W.z - 36, 62)
	go.pressed.connect(_launch)
	c3.add_child(go)
	_refresh()

## another mode from the tabs: a fresh screen in this one's place
func _switch(k: String) -> void:
	var s := for_kind(k)
	if s == null: return
	get_parent().add_child(s)
	queue_free()

func _launch() -> void:
	Sfx.play("ui")
	Controls.save_settings()
	Controls.reset()
	if kind == "survival" and Controls.ai_mates > 0:
		Net.solo_start(Controls.ai_mates, Controls.ai_diff); return    # AI squad: the co-op match code, offline
	get_tree().change_scene_to_file(scene)

func _maps() -> Array:
	return maps_for(kind)

static func maps_for(k: String) -> Array:
	if k == "training": return TRAIN_MAPS
	if k == "minigame": return MINI_MAPS + custom_maps("minigame")
	if k == "survival": return ZOMBIE_MAPS + custom_maps("survival")
	return (BOMB_MAPS if k == "bomb" else MAPS + BuiltinMaps.cards()) + custom_maps(k)

## maps made in 제작 · 맵 that have the markers this mode needs
static func custom_maps(k: String) -> Array:
	var out := []
	var key := "bomb" if k == "bomb" else ("tdm" if k in ["tdm", "team"] else ("jump" if k == "minigame" else ("zombie" if k == "survival" else "dm")))
	for it in Workshop.items("map"):
		var d: Dictionary = it["data"]
		if not MapCustom.modes(d).get(key, false): continue
		out.append({"id": it["id"], "name": it["name"], "en": "제작 맵", "size": Lang.t("%d×%dm · 내 맵") % [MapGround.dims(d).x, MapGround.dims(d).y],
			"tag": " · ".join((MapCustom.mode_names(d) + ([Controls.rule_name(String(d.get("rule", "")))] if k not in ["minigame", "survival"] and String(d.get("rule", "")) in ["sniper", "melee"] else [])).map(func(x): return Lang.t(String(x)))), "ready": true, "ground": Color("3a3b3d"), "rects": MapCustom.card_rects(d)})
	return out

## the same map card the sortie screen shows (for the multiplayer room): `on_pick` gets the map id
static func card(k: String, m: Dictionary, on_pick: Callable) -> Button:
	var s := SortieScreen.new(); s.kind = k
	var b := s._map_card(m)
	for c in b.pressed.get_connections(): b.pressed.disconnect(c["callable"])     # (its own handler refreshes the sortie screen)
	b.pressed.connect(func() -> void: Sfx.play("ui"); on_pick.call(String(m["id"])))
	s.free()
	return b

func _map_ready(id: String) -> bool:
	for m in _maps():
		if m["id"] == id: return bool(m["ready"])
	return false

## what this mode's player has done so far (shown on the map preview and the single-player cards)
static func record_txt(k: String, map_id := "") -> String:
	match k:
		"survival":
			return (Lang.t("최고 웨이브 %d · 처치 %d") % [Controls.best_wave, Controls.best_kills]) if Controls.best_wave > 0 else ""
		"dm":
			var n := int(Profile.stat("m_데스매치"))
			return (Lang.t("%d판 · 1위 %d") % [n, int(Profile.stat("w_데스매치"))]) if n > 0 else ""
		"team":
			var n2 := int(Profile.stat("m_팀 데스매치")); var w2 := int(Profile.stat("w_팀 데스매치"))
			return (Lang.t("승 %d · 패 %d") % [w2, n2 - w2]) if n2 > 0 else ""
		"bomb":
			var d := int(Profile.stat("defuse")); var p := int(Profile.stat("plant"))
			return (Lang.t("해체 %d · 설치 %d") % [d, p]) if d + p > 0 else ""
		"training":
			var t := int(Profile.stat("target"))
			return (Lang.t("표적 %d개 맞힘") % t) if t > 0 else ""
		"minigame":
			Profile.stat("matches")                        # (loads the profile)
			var key := "best_jump2" if map_id == "jump2" else ("best_jump1" if map_id in ["", "jump1"] else "best_jump_" + map_id)
			var b := float(Profile._d.get(key, 0.0))
			return (Lang.t("최고 %d:%04.1f") % [int(b) / 60, fmod(b, 60.0)]) if b > 0.0 else ""
	return ""

## a map thumbnail drawn from its plan, any size
static func thumb(m: Dictionary, sz: Vector2, label := true) -> ColorRect:
	var th := ColorRect.new(); th.color = m["ground"]; th.size = sz; th.custom_minimum_size = sz
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE; th.clip_contents = true
	for r in _thumb_rects(m):
		var rr := ColorRect.new(); rr.color = Color(str(r[4])); rr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rr.position = Vector2(float(r[0]) * sz.x / 100.0, float(r[1]) * sz.y / 100.0)
		rr.size = Vector2(float(r[2]) * sz.x / 100.0, float(r[3]) * sz.y / 100.0)
		th.add_child(rr)
	if label:
		var en := Label.new(); en.text = String(m["en"]); en.add_theme_font_size_override("font_size", 11)
		en.add_theme_color_override("font_color", Color(1, 1, 1, 0.8)); en.position = Vector2(8, 4); en.mouse_filter = Control.MOUSE_FILTER_IGNORE
		th.add_child(en)
	return th

## the map column (sortie + multiplayer room): a preview of the chosen map on top, every map below in a
## 3-wide grid that scrolls (fat bar). `on_pick(id)`; `enabled` false = look only (a guest in a room)
static func build_map_col(p: Control, w: float, h: float, maps: Array, sel: String, badge: String, on_pick: Callable, enabled := true) -> void:
	for c in p.get_children(): c.queue_free()
	var cur: Dictionary = maps[0] if not maps.is_empty() else {}
	for m in maps:
		if m["id"] == sel: cur = m
	var hl := _slabel(Lang.t("맵"), 18, FG); hl.position = Vector2(18, 12); p.add_child(hl)
	var hc := _slabel(Lang.t("%d개") % maps.size(), 12, MUTED); hc.position = Vector2(26 + hl.get_minimum_size().x, 17); p.add_child(hc)
	if cur.is_empty(): return
	var hero_h := clampf(h * 0.32, 150.0, 200.0)
	var hero := Panel.new(); hero.position = Vector2(18, 44); hero.size = Vector2(w - 36, hero_h); hero.clip_contents = true
	hero.add_theme_stylebox_override("panel", _ssb(CARD, ACCENT, 2, 12)); p.add_child(hero)
	var th := thumb(cur, Vector2(w - 40, hero_h - 4), false); th.position = Vector2(2, 2); hero.add_child(th)
	var gr := TextureRect.new(); var gt := GradientTexture2D.new(); var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.04, 0.05, 0.0)); g.set_color(1, Color(0.03, 0.04, 0.05, 0.95))
	gt.gradient = g; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1); gt.width = 8; gt.height = 64
	gr.texture = gt; gr.stretch_mode = TextureRect.STRETCH_SCALE; gr.position = Vector2(2, hero_h - 90); gr.size = Vector2(w - 40, 88)
	gr.mouse_filter = Control.MOUSE_FILTER_IGNORE; hero.add_child(gr)
	var nm := _slabel(Lang.t(String(cur["name"])), 24, FG); nm.position = Vector2(16, hero_h - 64); hero.add_child(nm)
	var sz := _slabel(String(cur["size"]), 13, SOFT); sz.position = Vector2(26 + nm.get_minimum_size().x, hero_h - 54); hero.add_child(sz)
	var tg := _slabel(String(cur["tag"]), 13, Color(0.8, 0.84, 0.88)); tg.position = Vector2(16, hero_h - 30); hero.add_child(tg)
	if badge != "":
		var bp := PanelContainer.new(); var bs := _ssb(Color(0, 0, 0, 0.62), Color(0, 0, 0, 0), 0, 8)
		bs.content_margin_left = 10; bs.content_margin_right = 10; bs.content_margin_top = 3; bs.content_margin_bottom = 3
		bp.add_theme_stylebox_override("panel", bs); bp.add_child(_slabel(badge, 13, Color("ffcc59")))
		bp.anchor_left = 1.0; bp.anchor_right = 1.0; bp.offset_left = -220; bp.offset_right = -10; bp.offset_top = 10
		bp.grow_horizontal = Control.GROW_DIRECTION_BEGIN; bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hero.add_child(bp)
		bp.offset_left = -10 - bp.get_combined_minimum_size().x
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.position = Vector2(18, 44 + hero_h + 12); sc.size = Vector2(w - 26, h - (44 + hero_h + 12) - 16)
	ShopScreen.fat_scrollbar(sc); p.add_child(sc)
	var grid := GridContainer.new(); grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(grid)
	var cw := floorf((w - 36 - 34 - 20) / 3.0)
	for m in maps:
		var on: bool = m["id"] == sel
		var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(cw, 118)
		for k in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(k, _ssb(SEL_BG if on else CARD, ACCENT if on else LINE2, 2 if on else 1, 10))
		var t2 := thumb(m, Vector2(cw - 4, 70)); t2.position = Vector2(2, 2); b.add_child(t2)
		var n2 := _slabel(String(m["name"]), 15, FG if m["ready"] else MUTED); n2.position = Vector2(9, 74); b.add_child(n2)
		var s2 := _slabel(String(m["size"]), 11, MUTED); s2.position = Vector2(9, 96); b.add_child(s2)
		b.disabled = not enabled or not m["ready"]
		var mid: String = m["id"]
		b.pressed.connect(func() -> void: Sfx.play("ui"); on_pick.call(mid))
		grid.add_child(b)

static func _slabel(t: String, sz: int, c: Color) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func _ssb(bg: Color, border: Color, bw: int, rad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.set_border_width_all(bw); s.border_color = border; s.set_corner_radius_all(rad)
	return s

## section header in a column: "웨이브  길수록 좀비가 …"
static func sec(t: String, hint := "") -> Control:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8)
	h.add_child(_slabel(t, 16, Color(0.79, 0.82, 0.85)))
	if hint != "":
		var s := _slabel(hint, 12, Color(0.42, 0.47, 0.51)); s.size_flags_vertical = Control.SIZE_SHRINK_END; h.add_child(s)
	return h

## a row of equal choice chips (top text + optional small line); `on` is the chosen index
static func chips(items: Array, on: int, pick: Callable, enabled := true, hh := 52.0) -> HBoxContainer:
	var r := HBoxContainer.new(); r.add_theme_constant_override("separation", 8)
	for i in items.size():
		var it: Array = items[i]
		var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, hh)
		var sel := i == on
		for k in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(k, _ssb(SEL_BG if sel else CARD, ACCENT if sel else LINE2, 2 if sel else 1, 10))
		var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(v)
		var a := _slabel(String(it[0]), 17, FG if enabled or sel else MUTED); a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(a)
		if it.size() > 1 and String(it[1]) != "":
			var c := _slabel(String(it[1]), 11, Color("ffcc59") if sel else MUTED); c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(c)
		b.disabled = not enabled
		var ii := i
		b.pressed.connect(func() -> void: Sfx.play("ui"); pick.call(ii))
		r.add_child(b)
	return r

## difficulty as a 2x2 grid (colour pip, name, one line)
static func diff_grid(cur: String, zombies: bool, pick: Callable, enabled := true) -> GridContainer:
	var g := GridContainer.new(); g.columns = 2
	g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8)
	for id in Difficulty.IDS:
		var d: Dictionary = Difficulty.L[id]
		var on: bool = id == cur
		var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 58)
		for k in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(k, _ssb(SEL_BG if on else CARD, ACCENT if on else LINE2, 2 if on else 1, 10))
		var pip := ColorRect.new(); pip.color = d["color"]; pip.size = Vector2(10, 10); pip.position = Vector2(12, 15)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(pip)
		var n := _slabel(String(d["name"]), 17, FG); n.position = Vector2(30, 5); b.add_child(n)
		var sh := _slabel(String(d["z_short"] if zombies else d["short"]).split(" · ")[0], 11, SOFT); sh.position = Vector2(12, 33); sh.clip_text = true
		sh.size = Vector2(160, 18); b.add_child(sh)
		b.disabled = not enabled
		var did: String = id
		b.pressed.connect(func() -> void: Sfx.play("ui"); pick.call(did))
		g.add_child(b)
	return g

## "name ........ value" line
static func kv(a: String, b: String, bc := FG) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := _slabel(a, 13, MUTED); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(l)
	h.add_child(_slabel(b, 13, bc))
	return h

## a small info card: title + one line
static func info(a: String, b: String) -> PanelContainer:
	var p := PanelContainer.new(); var st := _ssb(CARD, LINE2, 1, 10); st.content_margin_left = 12; st.content_margin_right = 12
	st.content_margin_top = 6; st.content_margin_bottom = 6; p.add_theme_stylebox_override("panel", st)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); p.add_child(v)
	v.add_child(_slabel(a, 15, FG)); v.add_child(_slabel(b, 11, SOFT))
	return p

func _refresh() -> void:
	if not is_inside_tree(): return
	var surv := kind == "survival"
	# maps
	var h := _map_col.size.y
	build_map_col(_map_col, _W.x, h, _maps(), Controls.sel_map, record_txt(kind, Controls.sel_map), func(id: String) -> void: Controls.sel_map = id; _refresh())
	# middle: this mode's settings
	for c in _mid.get_children(): c.queue_free()
	if surv:
		_mid.add_child(sec("웨이브", "길수록 좀비가 많고 강해져요"))
		var ws := []
		var on := 0
		for i in Controls.WAVE_MODES.size():
			var wm: int = Controls.WAVE_MODES[i]
			ws.append(["무한" if wm == 0 else str(wm), "15 이후 +40↑" if wm == 0 else "◆%d" % Controls.wave_reward(wm, wm, 9999, true)])
			if wm == Controls.wave_mode: on = i
		_mid.add_child(chips(ws, on, func(i: int) -> void: Controls.wave_mode = Controls.WAVE_MODES[i]; _refresh(), true, 56))
		_mid.add_child(sec("좀비 강도"))
		_mid.add_child(diff_grid(Controls.bot_diff, true, func(d: String) -> void: Controls.bot_diff = d; _refresh()))
		_mid.add_child(sec("AI 대원", "쓰러지면 살려주고 같이 싸워요 · 좀비도 그만큼 늘어요"))
		var ms := []
		for n in 6: ms.append(["없음" if n == 0 else Lang.t("%d명") % n])
		_mid.add_child(chips(ms, Controls.ai_mates, func(i: int) -> void: Controls.ai_mates = i; _refresh(), true, 44))
		var ad: Dictionary = Difficulty.L[Controls.ai_diff]
		_mid.add_child(sec("AI 난이도", String(ad["short"]).split(" · ")[0] if Controls.ai_mates > 0 else "AI 대원을 넣으면 고를 수 있어요"))
		var ds := []
		for id in Difficulty.IDS: ds.append([String(Difficulty.L[id]["name"])])
		_mid.add_child(chips(ds, Difficulty.IDS.find(Controls.ai_diff), func(i: int) -> void: Controls.ai_diff = Difficulty.IDS[i]; _refresh(), Controls.ai_mates > 0, 44))
		var wm2: int = Controls.wave_mode
		_mid.add_child(sec("보상", "끝까지 버티기" if wm2 == 0 else "중간에 쓰러지면 완주 보너스 없음"))
		if wm2 == 0:
			_mid.add_child(kv("1–15 웨이브", Lang.t("최대 ◆%d · 16부터 +40↑") % Controls.wave_reward(15, 15, 9999, true)))
		else:
			_mid.add_child(kv(Lang.t("클리어 +12 · 처치 +1 · 완주 +%d") % int(Controls.WAVE_CLEAR_BONUS[wm2]), "◆%d" % Controls.wave_reward(wm2, wm2, 9999, true), GOLD))
	elif kind in ["dm", "team", "bomb"]:
		_mid.add_child(sec("봇 난이도"))
		_mid.add_child(diff_grid(Controls.bot_diff, false, func(d: String) -> void: Controls.bot_diff = d; _refresh()))
		_mid.add_child(sec("인원", "많으면 폰이 무거워질 수 있어요"))
		var opts := [6, 8, 10, 12] if kind == "dm" else [3, 4, 5, 6]
		var cur: int = Controls.dm_count if kind == "dm" else Controls.team_size
		var items := []
		for n in opts: items.append([(Lang.t("%d명") % n) if kind == "dm" else ("%d vs %d" % [n, n])])
		_mid.add_child(chips(items, opts.find(cur), func(i: int) -> void:
			if kind == "dm": Controls.dm_count = opts[i]
			else: Controls.team_size = opts[i]
			_refresh(), true, 46))
		# bots learn this map (MapMemory)
		var sm := MapMemory.summary(Controls.sel_map)
		var lr := HBoxContainer.new(); lr.add_theme_constant_override("separation", 8)
		var tb := Button.new(); tb.focus_mode = Control.FOCUS_NONE; tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tb.custom_minimum_size = Vector2(0, 40)
		tb.text = (Lang.t("봇 학습 켜짐 · %d판 기억") % sm[0]) if Controls.bot_learn else "봇 학습 꺼짐"
		if Controls.bot_learn and sm[0] > 0 and Controls.bot_diff == "rook": tb.text = "봇 학습 · 신병은 안 씀"
		tb.add_theme_font_size_override("font_size", 14); tb.add_theme_color_override("font_color", FG)
		for k in ["normal", "hover", "pressed"]: tb.add_theme_stylebox_override(k, _sb(SEL_BG if Controls.bot_learn else CARD, ACCENT if Controls.bot_learn else LINE2, 2 if Controls.bot_learn else 1, 10))
		tb.pressed.connect(func() -> void: Sfx.play("ui"); Controls.bot_learn = not Controls.bot_learn; Controls.save_settings(); _refresh())
		lr.add_child(tb)
		var wb := Button.new(); wb.focus_mode = Control.FOCUS_NONE; wb.custom_minimum_size = Vector2(108, 40)
		wb.text = "기억 지우기"; wb.disabled = sm[0] == 0
		wb.add_theme_font_size_override("font_size", 14); wb.add_theme_color_override("font_color", Color(1.0, 0.75, 0.72))
		for k in ["normal", "hover", "pressed", "disabled"]: wb.add_theme_stylebox_override(k, _sb(CARD, LINE2, 1, 10))
		wb.pressed.connect(func() -> void: Sfx.play("ui"); MapMemory.wipe(Controls.sel_map); _refresh())
		lr.add_child(wb)
		_mid.add_child(lr)
		var cd := Difficulty.cur()
		_mid.add_child(kv("반응 속도", Lang.t("%.2f초") % cd["react"]))
		_mid.add_child(kv("명중 퍼짐", "%.1f°" % cd["spread"]))
		_mid.add_child(kv("봇 화력", "%d%%" % roundi(cd["dmg"] * 100.0)))
		_mid.add_child(kv("수류탄·칼", String(cd["tactics_txt"])))
	elif kind == "training":
		_mid.add_child(sec("훈련 안내"))
		for r in [["사격장", "10–30m 종이 표적 · 철판 · 이동 표적"], ["더미 구역", "피해 숫자 · 정지 / 좌우 이동 / 앉음"], ["무기 보관대", "다가가서 버튼으로 바로 교체"],
				["킬하우스 · 이동 코스", "START 발판부터 기록 측정"]]:
			_mid.add_child(info(r[0], r[1]))
		for r in [["표적 체력", "100"], ["헤드샷", "머리 부분"], ["민간인 사격", "+3초"], ["나가기", "일시정지 메뉴"]]:
			_mid.add_child(kv(r[0], r[1]))
	else:   # minigame
		_mid.add_child(sec("코스 안내"))
		var rows := [["5 스테이지", "기초 → 좁은 길 → 이동 → 사라짐 → 탑"], ["체크포인트", "초록 발판 · 떨어지면 여기서 다시"], ["발판 색", "보라 이동 · 파랑 점프대 · 노랑 사라짐"],
				["기록", "출발 발판을 떠나면 시작 · 최고 기록 저장"], ["완주 보상", "◆30 · 첫 완주 +50 · 최고 기록 경신 +20"]]
		if Controls.sel_map == "jump2":
			rows = [["6 구간 · 어려움", "톱니 → 빨간 바닥 → 회전 막대 → 깜빡이 → 컨베이어 → 탑 벽"], ["빨간 바닥 · 용암", "닿거나 떨어지면 마지막 체크포인트로"],
				["막대 · 진자", "맞으면 튕겨나가요 · 뛰어넘거나 타이밍 맞추기"], ["완주 보상", "◆60 · 첫 완주 +150 · 기록 경신 +40"], ["노 낙하 완주", "한 번도 안 떨어지고 완주 +100 (1회)"]]
		elif MapCustom.def_of(Controls.sel_map).size() > 0:
			rows = [["직접 만든 코스", "시작 · 체크포인트 · 골"], ["완주 보상", "코스 길이 · 체크포인트 · 골에 정한 보상 등급"]]
		for r in rows: _mid.add_child(info(r[0], r[1]))
	# right: loadout (minigame: my records instead - no weapons there)
	for c in _right.get_children(): c.queue_free()
	var pr := "" if surv or kind in ["training", "minigame"] else MapCustom.rule_of(Controls.sel_map)    # 저격전 / 칼전 map
	var rn := Lang.t(Controls.rule_name(pr))
	if kind == "minigame":
		_right.add_child(sec("내 기록"))
		for m in _maps():
			var r := record_txt("minigame", String(m["id"]))
			_right.add_child(kv(String(m["name"]), r.substr(r.find(" ") + 1) if r != "" else "—", GOLD if r != "" else MUTED))
		var nt := _slabel("미니게임은 총 없이 달리고 점프만 해요", 12, MUTED); _right.add_child(nt)
	else:
		_right.add_child(sec("장비", "지금 들고 나가는 것"))
		var names := ["주무기", "보조", "근접", "투척"]
		for i in 4:
			var nm := ""
			var sub := ""
			var off := pr != "" and (i == 3 or (pr == "sniper" and i == 1) or (pr == "melee" and i < 2))
			if off:
				nm = "사용 불가"; sub = Lang.t("%s 맵") % rn
			elif pr == "sniper" and i == 0:
				nm = Weapons.get_w("sniper")["name"]; sub = Lang.t("%s 맵 · 고정") % rn
			elif i == 2 and pr != "" and not (Controls.loadout[2] in Weapons.ORDER_MELEE):
				nm = Weapons.get_w("knife")["name"]; sub = Lang.t("%s 맵") % rn
			elif i == 3:
				var nk := Controls.nade_kind()
				nm = "%s ×%d" % [Lang.t(Grenade.kind_name(nk)), Controls.NADE_MAX]; sub = "반경 4m" if nk == "frag" else ("대전 투척" if nk in Grenade.PVP_ONLY else "좀비 투척")
			else:
				var w := Weapons.get_w(Controls.loadout[i])
				nm = w["name"]
				sub = "뒤에서 한 방" if w.get("melee", false) else Lang.t("%s · %d발") % [Lang.t(String(w["cls"])), w["mag"]]
			var row := Panel.new(); row.custom_minimum_size = Vector2(0, 46)
			row.add_theme_stylebox_override("panel", _sb(CARD, LINE2, 1, 10))
			var k := _label(Lang.t(names[i]), 12, MUTED); k.position = Vector2(12, 14); row.add_child(k)
			var vx := maxf(64.0, 20.0 + k.get_minimum_size().x)     # (longer slot names in English)
			var v1 := _label(Lang.t(String(nm)), 17, MUTED if off else FG); v1.position = Vector2(vx, 11); row.add_child(v1)
			var v2 := _label(sub, 11, ACCENT if pr != "" and (off or (pr == "sniper" and i == 0)) else MUTED)
			v2.position = Vector2(vx + 10 + v1.get_minimum_size().x, 16); row.add_child(v2)
			_right.add_child(row)
		var chg := Button.new(); chg.text = "장비 변경 ›"; chg.focus_mode = Control.FOCUS_NONE; chg.custom_minimum_size = Vector2(0, 42)
		chg.add_theme_font_size_override("font_size", 16); chg.add_theme_color_override("font_color", Color(1.0, 0.6, 0.3))
		for k in ["normal", "hover", "pressed"]: chg.add_theme_stylebox_override(k, _sb(Color(0, 0, 0, 0), ACCENT, 1, 10))
		chg.pressed.connect(func() -> void:
			Sfx.play("ui")
			var lo := LoadoutScreen.new()
			lo.tree_exited.connect(_refresh)
			add_child(lo))
		_right.add_child(chg)
	# view toggle
	for i in _view_btns.size():
		var on2: bool = (i == 0) == Controls.view_fp
		for k in ["normal", "hover", "pressed"]:
			(_view_btns[i] as Button).add_theme_stylebox_override(k, _sb(SEL_BG if on2 else CARD, ACCENT if on2 else LINE2, 2 if on2 else 1, 10))
	# summary
	var mname := ""
	for m in _maps():
		if m["id"] == Controls.sel_map: mname = m["name"]
	var who := (Lang.t("혼자 · %s") % Lang.t("직접 만든 코스" if MapCustom.def_of(Controls.sel_map).size() > 0 else ("6 구간" if Controls.sel_map == "jump2" else "5 스테이지"))) if kind == "minigame" else Lang.t("혼자 · 기록 측정") if kind == "training" else ((Lang.t("무한 웨이브") if Controls.wave_mode == 0 else Lang.t("%d 웨이브") % Controls.wave_mode) + (Lang.t(" · AI %d명(%s)") % [Controls.ai_mates, Lang.t(String(Difficulty.L[Controls.ai_diff]["name"]))] if Controls.ai_mates > 0 else "")) if surv else ("%d vs %d" % [Controls.team_size, Controls.team_size] if kind == "team" else (Lang.t("%d vs %d · 7승") % [Controls.team_size, Controls.team_size] if kind == "bomb" else Lang.t("개인전 %d명") % Controls.dm_count))
	_summary.text = ("%s · %s" % [Lang.t(mname), who]) if kind in ["training", "minigame"] else ("%s · %s · %s" % [Lang.t(mname), Lang.t(String(Difficulty.cur()["name"])), who]) + (" · %s" % rn if pr != "" else "")

const GOLD := Color("ffd166")

func _map_card(m: Dictionary) -> Button:
	var on: bool = m["id"] == Controls.sel_map
	var ready: bool = m["ready"]
	var b := Button.new(); b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(240, 162)
	for k in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(k, _sb(SEL_BG if on else CARD, ACCENT if on else LINE2, 2 if on else 1, 12))
	var th := ColorRect.new(); th.color = m["ground"]
	th.position = Vector2(2, 2); th.size = Vector2(236, 92); th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	th.clip_contents = true
	b.add_child(th)
	for r in _thumb_rects(m):
		var rr := ColorRect.new(); rr.color = Color(str(r[4])); rr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rr.position = Vector2(float(r[0]) * 2.36, float(r[1]) * 0.92)
		rr.size = Vector2(float(r[2]) * 2.36, float(r[3]) * 0.92)
		th.add_child(rr)
	var en := _label(m["en"], 11, Color(1, 1, 1, 0.8)); en.position = Vector2(8, 4); th.add_child(en)
	if not ready:
		var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.55); dim.size = th.size
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE; th.add_child(dim)
		var soon := _label("제작 예정", 18, FG); soon.position = Vector2(84, 34); th.add_child(soon)
	var nm := _label(m["name"], 17, FG if ready else MUTED); nm.position = Vector2(12, 98); b.add_child(nm)
	var sz := _label(m["size"], 12 if String(m["size"]).length() <= 12 else 11, MUTED); sz.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sz.custom_minimum_size = Vector2(120, 0); b.add_child(sz); sz.position = Vector2(110, 102)
	# tag line: wraps to a second line inside the card (it used to run past the card's edge)
	var tg := _label(_wrap_dots(Lang.t(String(m["tag"])), 12, 216.0), 12, SOFT if ready else MUTED)
	b.add_child(tg); tg.position = Vector2(12, 121)
	var mid: String = m["id"]
	b.disabled = not ready
	b.pressed.connect(func() -> void: Sfx.play("ui"); Controls.sel_map = mid; _refresh())
	return b

# ---- helpers ----
func _panel(pos: Vector2, sz: Vector2) -> Panel:
	var p := Panel.new(); p.position = pos; p.size = sz
	p.add_theme_stylebox_override("panel", _sb(PANEL, LINE, 1, 14))
	return p

func _btn(t: String, fs: int, pos: Vector2, sz: Vector2) -> Button:
	var b := Button.new(); b.text = t; b.focus_mode = Control.FOCUS_NONE
	b.position = pos; b.size = sz
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", FG)
	return b

## too long for one line: break at the last " · " that still fits (Godot would split a Korean word mid-syllable)
func _wrap_dots(t: String, sz: int, w: float) -> String:
	var f: Font = ThemeDB.fallback_font
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x <= w: return t
	var parts := t.split(" · "); var line := ""
	for i in parts.size():
		var nxt := parts[i] if line == "" else line + " · " + parts[i]
		if line != "" and f.get_string_size(nxt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w:
			return line + " ·\n" + " · ".join(parts.slice(i))
		line = nxt
	return t

func _label(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new(); l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _sb(bg: Color, border: Color, bw: int, rad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg; s.set_border_width_all(bw); s.border_color = border
	s.set_corner_radius_all(rad)
	return s
