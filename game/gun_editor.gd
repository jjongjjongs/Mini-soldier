class_name GunEditor
extends Control
## 제작 · 조립 (시안 6): pick a part for each slot on the left (parts mount on fixed sockets so the hands
## always land on the grip / foregrip), colours + the base weapon (its numbers) on the right. The middle shows
## the gun turning; '손 보기' shows the soldier holding it. 저장 · 장비에 추가 puts it in the primary slot.

const ACCENT := WorkshopScreen.ACCENT
const FG := WorkshopScreen.FG
const MUTED := WorkshopScreen.MUTED
const DIM := WorkshopScreen.DIM
const LINE := WorkshopScreen.LINE
const CARD := WorkshopScreen.CARD
const COLS := ["#1d1f22", "#3b4250", "#c2a26f", "#5f6b3c", "#e9ecee", "#3c6fd8", "#e0543e", "#d9a82a", "#9a6cf0", "#2fb98a", "#e87aa0", "#6e4a2e"]
const BASES := ["ak", "m4", "mp5", "shotgun", "sniper", "rpk"]

var ws_id := ""
var _d := {}
var _slot := "sg"
var _name: LineEdit
var _left: VBoxContainer
var _right: VBoxContainer
var _vp: SubViewport
var _cam: Camera3D
var _pivot: Node3D
var _gun: Node3D
var _soldier: Soldier
var _hands := false
var _yaw := 0.35
var _zoom := 1.0
var _hand_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new(); bg.color = Color(0.05, 0.06, 0.08)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var it := Workshop.get_item(ws_id)
	_d = GunKit.DEFAULT.duplicate(true)
	if not it.is_empty(): _d.merge((it["data"] as Dictionary).duplicate(true), true)
	var back := WorkshopScreen.button("‹ 제작", false, 22); back.position = Vector2(24, 18); back.size = Vector2(110, 46)
	back.pressed.connect(func() -> void: Sfx.play("ui"); queue_free())
	add_child(back)
	var s1 := WorkshopScreen.label("제작 · 조립", 13, DIM); s1.position = Vector2(150, 12); add_child(s1)
	_name = LineEdit.new(); _name.text = String(it.get("name", Lang.t("나만의 총") + " %d" % (Workshop.items("gun").size() + 1))); _name.max_length = 24
	_name.position = Vector2(146, 28); _name.size = Vector2(280, 44); _name.add_theme_font_size_override("font_size", 24)
	_name.add_theme_stylebox_override("normal", WorkshopScreen.sb(Color(0, 0, 0, 0), LINE, 1, 8))
	add_child(_name)

	var left := WorkshopScreen.panel(Vector2(24, 84), Vector2(300, 610)); add_child(left)
	_left = VBoxContainer.new(); _left.position = Vector2(14, 10); _left.size = Vector2(272, 590)
	_left.add_theme_constant_override("separation", 8); left.add_child(_left)

	var mid := WorkshopScreen.panel(Vector2(336, 84), Vector2(548, 610)); add_child(mid)
	WorkshopScreen.fit(mid, Vector2(336, 84), Vector2(548, 610), "stretch")
	var svc := SubViewportContainer.new(); svc.stretch = true
	WorkshopScreen.fill(svc, 8, 8, 8, 82); mid.add_child(svc)
	_vp = SubViewport.new(); _vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; svc.add_child(_vp)
	_cam = Camera3D.new(); _cam.fov = 30.0; _vp.add_child(_cam)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, -150, 0); _vp.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-25, 40, 0); l2.light_energy = 0.55; _vp.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.07, 0.09, 0.11)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.78, 0.82)
	we.environment = e; _vp.add_child(we)
	_pivot = Node3D.new(); _vp.add_child(_pivot)
	svc.gui_input.connect(_drag)
	var hint := WorkshopScreen.label("드래그: 돌려보기", 14, DIM); hint.position = Vector2(16, 544); mid.add_child(hint)
	var zi := WorkshopScreen.button("+", false, 20); mid.add_child(zi); WorkshopScreen.fit(zi, Vector2(232, 538), Vector2(52, 44), "right", 548.0)
	zi.pressed.connect(func() -> void: _zoom = clampf(_zoom * 0.8, 0.45, 1.6); _frame())
	var zo := WorkshopScreen.button("-", false, 20); mid.add_child(zo); WorkshopScreen.fit(zo, Vector2(292, 538), Vector2(52, 44), "right", 548.0)
	zo.pressed.connect(func() -> void: _zoom = clampf(_zoom * 1.25, 0.45, 1.6); _frame())
	_hand_btn = WorkshopScreen.button("손 보기", false, 16); mid.add_child(_hand_btn); WorkshopScreen.fit(_hand_btn, Vector2(372, 538), Vector2(160, 44), "right", 548.0)
	_hand_btn.pressed.connect(func() -> void: Sfx.play("ui"); _hands = not _hands; _rebuild())

	var right := WorkshopScreen.panel(Vector2(896, 84), Vector2(360, 610)); add_child(right)
	WorkshopScreen.fit(right, Vector2(896, 84), Vector2(360, 610), "right")
	_right = VBoxContainer.new(); _right.position = Vector2(14, 10); _right.size = Vector2(332, 520)
	_right.add_theme_constant_override("separation", 7); right.add_child(_right)
	var sv := WorkshopScreen.button("저장 · 장비에 추가", true, 20); sv.position = Vector2(14, 548); sv.size = Vector2(332, 50); right.add_child(sv)
	sv.pressed.connect(_save)
	_build()
	_rebuild()

func _build() -> void:
	for c in _left.get_children(): c.queue_free()
	_left.add_child(WorkshopScreen.label("부품  · 눌러서 끼우기", 16, FG))
	var tabs := GridContainer.new(); tabs.columns = 3
	tabs.add_theme_constant_override("h_separation", 6); tabs.add_theme_constant_override("v_separation", 6); _left.add_child(tabs)
	for s in GunKit.SLOTS:
		var b := WorkshopScreen.button(s[1], s[0] == _slot, 15); b.custom_minimum_size = Vector2(86, 42)
		b.pressed.connect(func() -> void: Sfx.play("ui"); _slot = s[0]; _build())
		tabs.add_child(b)
	_left.add_child(HSeparator.new())
	var g := GridContainer.new(); g.columns = 2
	g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); _left.add_child(g)
	var cur := GunKit.part(_d, _slot)
	for o in GunKit.OPTIONS[_slot]:
		var on: bool = o[0] == cur
		var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(132, 64); b.text = o[1]
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_color_override("font_color", FG)
		for k in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(k, WorkshopScreen.sb(Color(0.118, 0.086, 0.051) if on else CARD, ACCENT if on else LINE, 2 if on else 1, 10))
		b.pressed.connect(func() -> void: Sfx.play("ui"); _d["parts"][_slot] = o[0]; _build(); _rebuild())
		g.add_child(b)
	var note := WorkshopScreen.label("부품은 기존 총과 같은 스타일로 블렌더에서 만든 것.\n정해진 자리에 끼워져서 오른손(손잡이) ·\n왼손(앞손잡이 / 총열덮개) 위치가 자동으로 맞아요.", 13, MUTED)
	_left.add_child(note)

	for c in _right.get_children(): c.queue_free()
	_right.add_child(WorkshopScreen.label("색 · 몸체/개머리판", 16, FG))
	_right.add_child(_palette("c_main"))
	_right.add_child(WorkshopScreen.label("포인트 색", 15, MUTED))
	_right.add_child(_palette("c_acc"))
	_right.add_child(WorkshopScreen.label("성능 기준  · 이 총의 수치를 그대로 써요", 16, FG))
	var bg := GridContainer.new(); bg.columns = 3
	bg.add_theme_constant_override("h_separation", 6); bg.add_theme_constant_override("v_separation", 6); _right.add_child(bg)
	for w in BASES:
		var on: bool = w == _d["base"]
		var b := WorkshopScreen.button(String(Weapons.W[w]["cls"]) if w != "m4" and w != "ak" else String(Weapons.W[w]["name"]), on, 14)
		b.custom_minimum_size = Vector2(104, 40)
		b.pressed.connect(func() -> void: Sfx.play("ui"); _d["base"] = w; _build())
		bg.add_child(b)
	var W: Dictionary = Weapons.W[_d["base"]]
	var st := Lang.t("%s (%s) · 피해 %d~%d · 연사 %d · 탄창 %d") % [Lang.t(String(W["name"])), Lang.t(String(W["cls"])), W["dmg"][0], W["dmg"][1], W["rpm"], W["mag"]]
	if W.has("scope"): st += Lang.t(" · 조준경 %.1f배") % W["scope"]
	var sl := WorkshopScreen.label(st, 13, MUTED); sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; sl.custom_minimum_size = Vector2(330, 0)
	_right.add_child(sl)

func _palette(key: String) -> GridContainer:
	var g := GridContainer.new(); g.columns = 6
	g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 6)
	for h in COLS:
		var c := Color.from_string(h, Color.GRAY)
		var on: bool = String(_d[key]).to_lower() == h
		var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(46, 36)
		for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, WorkshopScreen.sb(c, FG if on else Color(0, 0, 0, 0.4), 3 if on else 1, 8))
		b.pressed.connect(func() -> void: Sfx.play("ui"); _d[key] = h; _build(); _rebuild())
		g.add_child(b)
	return g

## the gun alone (centred, turning), or the soldier holding it
func _rebuild() -> void:
	if is_instance_valid(_gun): _gun.queue_free()
	if is_instance_valid(_soldier): _soldier.queue_free()
	_hand_btn.text = "총만 보기" if _hands else "손 보기"
	GunKit.defs["ws_editing"] = _d.duplicate(true)
	GunKit._spec_cache.clear()
	if _hands:
		_soldier = Soldier.new(); _soldier.cosmetic = true
		_soldier.body = Profile.equipped("body").substr(5); _soldier.gear = Profile.equipped("gear").substr(5)
		_soldier.skin = Profile.skin_mats(Profile.equipped("skin"))
		_pivot.add_child(_soldier)
		_soldier.setup(Profile.suit_color(), Profile.kit_color())
		_soldier.set_weapon("ws_editing")
		_soldier.position = Vector3(0, -1.1, 0)
		_pivot.rotation.y = 0.0; _yaw = 0.0
	else:
		_gun = GunKit.build(_d)
		var lo := GunKit.layout(_d)
		var bb: Rect2 = lo["bb"]
		var c := bb.get_center()
		_gun.position = -Vector3(c.x, c.y, 0)
		var holder := Node3D.new(); holder.add_child(_gun); _pivot.add_child(holder)
		_gun = holder
	_frame()

func _frame() -> void:
	_pivot.rotation.y = _yaw
	if _hands: _cam.look_at_from_position(Vector3(3.3, 0.5, -1.0) * _zoom, Vector3(0, 0.15, -0.3))     # the trigger-hand side
	else: _cam.look_at_from_position(Vector3(0, 0.12, 1.75) * _zoom, Vector3.ZERO)

func _drag(ev: InputEvent) -> void:
	var dx := 0.0
	if ev is InputEventScreenDrag: dx = (ev as InputEventScreenDrag).relative.x
	elif ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT: dx = (ev as InputEventMouseMotion).relative.x
	if dx != 0.0:
		_yaw += dx * 0.012; _pivot.rotation.y = _yaw

func _process(_dt: float) -> void:
	if _hands and is_instance_valid(_soldier): _soldier.drive(0.0, true)

func _save() -> void:
	Sfx.play("ui")
	var data := _d.duplicate(true); data.erase("name")
	ws_id = Workshop.save_item("gun", _name.text, data, ws_id)
	Controls.loadout[0] = ws_id
	Controls.save_settings()
	WorkshopScreen.toast(get_parent(), "저장하고 주무기에 장착했어요")
	queue_free()

func _exit_tree() -> void:
	GunKit.defs.erase("ws_editing")
