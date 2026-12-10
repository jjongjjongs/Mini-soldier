class_name SkinEditor
extends Control
## 제작 · 스킨 (시안 3): pick a part of the character on the left, paint it on the right (colour, brightness,
## pattern + size + second colour), see it on the turning character in the middle. 저장 · 장착 keeps it in
## 제작 and wears it (the character must be owned).

const ACCENT := WorkshopScreen.ACCENT
const FG := WorkshopScreen.FG
const MUTED := WorkshopScreen.MUTED
const DIM := WorkshopScreen.DIM
const LINE := WorkshopScreen.LINE
const CARD := WorkshopScreen.CARD

const PALETTE := ["#5f6b3c", "#8a7a52", "#c2a26f", "#3b4250", "#e9ecee", "#e87aa0", "#e0543e", "#3c6fd8",
	"#2fb98a", "#f0c040", "#1d1f22", "#9a6cf0", "#6e4a2e", "#7d8a93", "#a8c8e8", "#ffffff"]

var ws_id := ""                      # editing this workshop item ("" = new)
var _body := "rookie"
var _parts := {}                     # material -> {"c", "c2", "p", "s"} (only parts changed from the original)
var _orig := {}                      # material -> the character's own colour
var _part := ""
var _bright := 1.0
var _base := Color.GRAY              # palette colour before brightness
var _name: LineEdit
var _parts_box: VBoxContainer
var _body_box: HBoxContainer
var _right: VBoxContainer
var _vp: SubViewport
var _soldier: Soldier
var _yaw := 0.0
var _sub: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new(); bg.color = Color(0.05, 0.06, 0.08)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var it := Workshop.get_item(ws_id)
	if not it.is_empty():
		_body = String(it["data"].get("body", "rookie"))
		_parts = (it["data"].get("parts", {}) as Dictionary).duplicate(true)
	else:
		_body = Profile.equipped("body").substr(5)
		if not _body in Soldier.CLASSES: _body = "rookie"
	var back := WorkshopScreen.button("‹ 제작", false, 22); back.position = Vector2(24, 18); back.size = Vector2(110, 46)
	back.pressed.connect(func() -> void: Sfx.play("ui"); queue_free())
	add_child(back)
	var s1 := WorkshopScreen.label("제작 · 스킨", 13, DIM); s1.position = Vector2(150, 12); add_child(s1)
	_name = LineEdit.new(); _name.text = String(it.get("name", Workshop.next_name("skin"))); _name.max_length = 24
	_name.position = Vector2(146, 28); _name.size = Vector2(280, 44); _name.add_theme_font_size_override("font_size", 24)
	_name.add_theme_stylebox_override("normal", WorkshopScreen.sb(Color(0, 0, 0, 0), LINE, 1, 8))
	add_child(_name)
	_sub = WorkshopScreen.label("", 15, MUTED); _sub.position = Vector2(440, 42); add_child(_sub)

	var left := WorkshopScreen.panel(Vector2(24, 84), Vector2(250, 610)); add_child(left)
	var lt := WorkshopScreen.label("부위  · 눌러서 고르기", 15, MUTED); lt.position = Vector2(14, 10); left.add_child(lt)
	var sc := ScrollContainer.new(); sc.position = Vector2(10, 36); sc.size = Vector2(230, 440)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; left.add_child(sc)
	_parts_box = VBoxContainer.new(); _parts_box.add_theme_constant_override("separation", 6)
	_parts_box.custom_minimum_size = Vector2(222, 0); sc.add_child(_parts_box)
	var ct := WorkshopScreen.label("캐릭터", 15, MUTED); ct.position = Vector2(14, 486); left.add_child(ct)
	var bsc := ScrollContainer.new(); bsc.position = Vector2(10, 512); bsc.size = Vector2(230, 86)
	bsc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; left.add_child(bsc)
	_body_box = HBoxContainer.new(); _body_box.add_theme_constant_override("separation", 6); bsc.add_child(_body_box)

	var mid := WorkshopScreen.panel(Vector2(286, 84), Vector2(470, 610)); add_child(mid)
	WorkshopScreen.fit(mid, Vector2(286, 84), Vector2(470, 610), "stretch")
	var svc := SubViewportContainer.new(); svc.stretch = true
	WorkshopScreen.fill(svc, 8, 8, 8, 42); mid.add_child(svc)
	_vp = SubViewport.new(); _vp.own_world_3d = true; _vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; svc.add_child(_vp)
	var cam := Camera3D.new(); cam.fov = 34.0; _vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.2, -4.4), Vector3(0, 0.9, 0))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, -150, 0); _vp.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-30, 30, 0); l2.light_energy = 0.6; _vp.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.8, 0.82, 0.86)
	we.environment = e; _vp.add_child(we)
	svc.gui_input.connect(_drag)
	var hint := WorkshopScreen.label("↻ 드래그해서 돌려보기", 14, DIM); mid.add_child(hint)
	WorkshopScreen.fit(hint, Vector2(0, 578), Vector2(470, 24), "stretch", 470.0); hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var right := WorkshopScreen.panel(Vector2(768, 84), Vector2(488, 610)); add_child(right)
	WorkshopScreen.fit(right, Vector2(768, 84), Vector2(488, 610), "right")
	_right = VBoxContainer.new(); _right.position = Vector2(16, 12); _right.size = Vector2(456, 520)
	_right.add_theme_constant_override("separation", 8); right.add_child(_right)
	var rv := WorkshopScreen.button("되돌리기", false, 18); rv.position = Vector2(16, 548); rv.size = Vector2(150, 50); right.add_child(rv)
	rv.pressed.connect(func() -> void: Sfx.play("ui"); _parts.erase(_part); _apply(_part); _pick(_part))
	var sv := WorkshopScreen.button("저장 · 장착", true, 20); sv.position = Vector2(178, 548); sv.size = Vector2(294, 50); right.add_child(sv)
	sv.pressed.connect(_save)
	_load_body()

func _load_body() -> void:
	if _soldier: _soldier.queue_free()
	_soldier = Soldier.new(); _soldier.cosmetic = true; _soldier.body = _body
	_soldier.gear = Profile.equipped("gear").substr(5)
	_soldier.skin = Workshop.skin_mats({"parts": _parts})
	_vp.add_child(_soldier)
	_soldier.setup(Profile.suit_color(), Profile.kit_color())
	_soldier.set_weapon(String(Controls.loadout[0]) if Controls.loadout.size() else "m4")
	_soldier.drive(0.0, true)
	_soldier.rotation.y = _yaw
	_orig = _soldier.part_colors()
	_sub.text = Lang.t("· %s 캐릭터%s") % [Lang.t(String(WorkshopScreen.CLASS_NAMES.get(_body, "?"))), "" if Profile.owns("body_" + _body) else Lang.t(" (상점에서 사야 입을 수 있어요)")]
	var names := []
	for p in Workshop.PARTS:
		if _orig.has(p[0]): names.append(p[0])
	if not _part in names: _part = names[0] if names.size() else ""
	for c in _parts_box.get_children(): c.queue_free()
	for p in Workshop.PARTS:
		if not _orig.has(p[0]): continue
		var mat: String = p[0]
		var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(222, 44)
		b.set_meta("part", mat)
		var sw := ColorRect.new(); sw.position = Vector2(10, 11); sw.size = Vector2(22, 22); sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sw.name = "Sw"; b.add_child(sw)
		var lb := WorkshopScreen.label(p[1], 17, FG); lb.position = Vector2(42, 9); b.add_child(lb)
		b.pressed.connect(func() -> void: Sfx.play("ui"); _pick(mat))
		_parts_box.add_child(b)
	for c in _body_box.get_children(): c.queue_free()
	for cls in Soldier.CLASSES:
		var on: bool = cls == _body
		var cb := WorkshopScreen.button(WorkshopScreen.CLASS_NAMES[cls], on, 15); cb.custom_minimum_size = Vector2(86, 40)
		cb.pressed.connect(func() -> void:
			if cls == _body: return
			Sfx.play("ui"); _body = cls; _parts = {}; _load_body())
		_body_box.add_child(cb)
	_pick(_part)

func _cur() -> Dictionary:
	var o: Color = _orig.get(_part, Color.GRAY)
	return _parts.get(_part, {"c": "#" + o.to_html(false), "c2": "#" + o.darkened(0.45).to_html(false), "p": 0, "s": 1.0})

func _pick(mat: String) -> void:
	_part = mat
	var d := _cur()
	_base = Color.from_string(String(d["c"]), Color.GRAY); _bright = 1.0
	for b in _parts_box.get_children():
		if not b.has_meta("part"): continue
		var on: bool = b.get_meta("part") == mat
		for s in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(s, WorkshopScreen.sb(Color(0.118, 0.086, 0.051) if on else CARD, ACCENT if on else LINE, 2 if on else 1, 8))
		var pd: Dictionary = _parts.get(b.get_meta("part"), {})
		var oc: Color = _orig.get(b.get_meta("part"), Color.GRAY)
		(b.get_node("Sw") as ColorRect).color = Color.from_string(String(pd.get("c", "")), oc)
	_build_right()

func _build_right() -> void:
	for c in _right.get_children(): c.queue_free()
	var d := _cur()
	var nm := ""
	for p in Workshop.PARTS: if p[0] == _part: nm = p[1]
	_right.add_child(WorkshopScreen.label(Lang.t("색  · ") + Lang.t(nm), 17, FG))
	_right.add_child(_palette(func(c: Color) -> void: _base = c; _bright = 1.0; _put("c", c); _build_right(), Color.from_string(String(d["c"]), Color.GRAY)))
	_right.add_child(WorkshopScreen.label("밝기", 15, MUTED))
	var br := _slider(0.35, 1.6, _bright, func(v: float) -> void:
		_bright = v
		_put("c", Color(clampf(_base.r * v, 0, 1), clampf(_base.g * v, 0, 1), clampf(_base.b * v, 0, 1))))
	_right.add_child(br)
	_right.add_child(WorkshopScreen.label("무늬", 15, MUTED))
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); _right.add_child(row)
	for i in Workshop.PATTERNS.size():
		var b := WorkshopScreen.button(Workshop.PATTERNS[i], i == int(d["p"]), 15); b.custom_minimum_size = Vector2(80, 44)
		b.pressed.connect(func() -> void: Sfx.play("ui"); _put("p", i); _build_right())
		row.add_child(b)
	if int(d["p"]) > 0:
		_right.add_child(WorkshopScreen.label("무늬 크기", 15, MUTED))
		_right.add_child(_slider(0.4, 2.5, 3.0 - float(d["s"]), func(v: float) -> void: _put("s", snappedf(3.0 - v, 0.01))))   # right = bigger blobs
		_right.add_child(WorkshopScreen.label("두 번째 색", 15, MUTED))
		_right.add_child(_palette(func(c: Color) -> void: _put("c2", c); _build_right(), Color.from_string(String(d["c2"]), Color.DIM_GRAY)))

func _palette(cb: Callable, cur: Color) -> GridContainer:
	var g := GridContainer.new(); g.columns = 8
	g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8)
	for h in PALETTE:
		var c := Color.from_string(h, Color.GRAY)
		var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(48, 40)
		var on := c.is_equal_approx(Color.from_string("#" + cur.to_html(false), cur))
		for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, WorkshopScreen.sb(c, FG if on else Color(0, 0, 0, 0.4), 3 if on else 1, 8))
		b.pressed.connect(func() -> void: Sfx.play("ui"); cb.call(c))
		g.add_child(b)
	return g

func _slider(lo: float, hi: float, v: float, cb: Callable) -> HSlider:
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = 0.01; s.value = v
	s.custom_minimum_size = Vector2(440, 36)
	var g := StyleBoxFlat.new(); g.bg_color = ACCENT; g.content_margin_top = 4; g.content_margin_bottom = 4; g.set_corner_radius_all(3)
	var tr := StyleBoxFlat.new(); tr.bg_color = LINE; tr.content_margin_top = 4; tr.content_margin_bottom = 4; tr.set_corner_radius_all(3)
	s.add_theme_stylebox_override("slider", tr); s.add_theme_stylebox_override("grabber_area", g); s.add_theme_stylebox_override("grabber_area_highlight", g)
	s.value_changed.connect(cb)
	return s

func _put(key: String, v) -> void:
	var d := _cur().duplicate()
	d[key] = "#" + (v as Color).to_html(false) if v is Color else v
	_parts[_part] = d
	_apply(_part)
	for b in _parts_box.get_children():
		if b.has_meta("part") and b.get_meta("part") == _part: (b.get_node("Sw") as ColorRect).color = Color.from_string(String(d["c"]), Color.GRAY)

func _apply(mat: String) -> void:
	if not is_instance_valid(_soldier): return
	if not _parts.has(mat): _soldier.repaint(mat, null); return
	_soldier.repaint(mat, Workshop.skin_mats({"parts": {mat: _parts[mat]}}).get(mat))

func _drag(ev: InputEvent) -> void:
	var dx := 0.0
	if ev is InputEventScreenDrag: dx = (ev as InputEventScreenDrag).relative.x
	elif ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT: dx = (ev as InputEventMouseMotion).relative.x
	if dx != 0.0 and is_instance_valid(_soldier):
		_yaw += dx * 0.012; _soldier.rotation.y = _yaw

func _save() -> void:
	Sfx.play("ui")
	ws_id = Workshop.save_item("skin", _name.text, {"body": _body, "parts": _parts}, ws_id)
	if Profile.equip_ws(ws_id): WorkshopScreen.toast(get_parent(), "저장하고 장착했어요")
	else: WorkshopScreen.toast(get_parent(), "저장했어요 · 이 캐릭터를 사면 입을 수 있어요")
	queue_free()
