class_name EffectEditor
extends Control
## 제작 · 이펙트 (시안 4): kind (무기 / 캐릭터 / 처치), a base shape, where it comes from, then colours and
## sliders (크기, 개수, 속도, 퍼짐, 지속 시간, 빛 세기). The middle shows it live on the soldier (처치: on a
## target that falls over and over). 저장 · 장착 keeps it in 제작 and equips it in that slot.

const ACCENT := WorkshopScreen.ACCENT
const FG := WorkshopScreen.FG
const MUTED := WorkshopScreen.MUTED
const DIM := WorkshopScreen.DIM
const LINE := WorkshopScreen.LINE
const PALETTE := ["#3ff0e0", "#ff6a1a", "#ffd27a", "#9ad8ff", "#b46bff", "#ff5fa8", "#7dff6a", "#ffffff",
	"#ff3b3b", "#ffe14d", "#3c7dff", "#5a2a8a", "#1d1f22", "#ff9ad0", "#c8ffef", "#ffb347"]
const TYPES := [["wfx", "무기"], ["cfx", "캐릭터"], ["killfx", "처치"]]
const AT := {"wfx": [["gun", "총 전체"], ["muzzle", "총구"]], "cfx": [["feet", "발"], ["body", "몸 전체"], ["head", "머리 위"]], "killfx": [["", "처치한 자리"]]}
const SLIDERS := [["size", "크기"], ["n", "개수"], ["speed", "속도"], ["spread", "퍼짐"], ["life", "지속 시간"], ["glow", "빛 세기"]]
const DEFAULT := {"type": "wfx", "shape": "fire", "at": "gun", "c1": "#3ff0e0", "c2": "#9ad8ff", "size": 1.0, "n": 1.0, "speed": 1.0, "spread": 0.3, "life": 1.0, "glow": 0.7, "move": false, "c3": "", "path": "line", "snd": ""}
const PATHS := [["line", "직선"], ["spiral", "나선"], ["zigzag", "번개"], ["wave", "물결"]]
const SOUNDS := [["", "없음"], ["fx_sparkle", "반짝"], ["fx_pop", "펑"], ["fx_zap", "지직"], ["fx_whoosh", "휘익"], ["fx_ding", "딩"]]
const VIEWS := [["char", "캐릭터"], ["far", "멀리서"], ["fp", "1인칭"]]
var _view := "char"
var _view_btns := {}

var ws_id := ""
var _d := {}
var _name: LineEdit
var _left: VBoxContainer
var _right: VBoxContainer
var _vp: SubViewport
var _cam: Camera3D
var _soldier: Soldier
var _stage: Node3D
var _dirty := 0.0
var _kill_t := 0.0
var _walk := 0.0
var _oyaw := 0.0                  # preview camera orbit around the soldier (drag to turn it)
var _opitch := 0.05
var _ozoom := 1.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new(); bg.color = Color(0.05, 0.06, 0.08)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var it := Workshop.get_item(ws_id)
	_d = DEFAULT.duplicate()
	if not it.is_empty(): _d.merge(it["data"], true)
	var back := WorkshopScreen.button("‹ 제작", false, 22); back.position = Vector2(24, 18); back.size = Vector2(110, 46)
	back.pressed.connect(func() -> void: Sfx.play("ui"); queue_free())
	add_child(back)
	var s1 := WorkshopScreen.label("제작 · 이펙트", 13, DIM); s1.position = Vector2(150, 12); add_child(s1)
	_name = LineEdit.new(); _name.text = String(it.get("name", Workshop.next_name("effect"))); _name.max_length = 24
	_name.position = Vector2(146, 28); _name.size = Vector2(280, 44); _name.add_theme_font_size_override("font_size", 24)
	_name.add_theme_stylebox_override("normal", WorkshopScreen.sb(Color(0, 0, 0, 0), LINE, 1, 8))
	add_child(_name)

	var left := WorkshopScreen.panel(Vector2(24, 84), Vector2(280, 610)); add_child(left)
	_left = VBoxContainer.new(); _left.position = Vector2(14, 10); _left.size = Vector2(252, 590)
	_left.add_theme_constant_override("separation", 8); left.add_child(_left)

	var mid := WorkshopScreen.panel(Vector2(316, 84), Vector2(440, 610)); add_child(mid)
	WorkshopScreen.fit(mid, Vector2(316, 84), Vector2(440, 610), "stretch")
	var svc := SubViewportContainer.new(); svc.stretch = true
	WorkshopScreen.fill(svc, 8, 8, 8, 56); mid.add_child(svc)
	svc.gui_input.connect(_drag)
	_vp = SubViewport.new(); _vp.own_world_3d = true; _vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; svc.add_child(_vp)
	_cam = Camera3D.new(); _cam.fov = 34.0; _vp.add_child(_cam)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, -150, 0); l.light_energy = 0.7; _vp.add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.03, 0.05, 0.07)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.5, 0.55, 0.6)
	we.environment = e; _vp.add_child(we)
	_stage = Node3D.new(); _vp.add_child(_stage)
	var vx := 10.0                                         # where to look from: around the soldier / far (how others see it) / first person
	for vw in VIEWS:
		var b := WorkshopScreen.button(vw[1], vw[0] == _view, 14); mid.add_child(b)
		WorkshopScreen.fit(b, Vector2(vx, 560), Vector2(74, 42), "left", 440.0); vx += 80.0
		_view_btns[vw[0]] = b
		var k: String = vw[0]
		b.pressed.connect(func() -> void: Sfx.play("ui"); _view = k; _views(); _dirty = 0.01)
	var x := 440.0 - 8.0
	for v in [["위", 0.0, 1.2], ["뒤", PI, 0.15], ["옆", PI * 0.5, 0.05], ["앞", 0.0, 0.05]]:   # quick views, right to left
		x -= 58.0
		var b := WorkshopScreen.button(v[0], false, 15); mid.add_child(b)
		WorkshopScreen.fit(b, Vector2(x, 560), Vector2(52, 42), "right", 440.0)
		var yv: float = v[1]; var pv: float = v[2]
		b.pressed.connect(func() -> void:                     # relative to where the soldier faces (무기: turned side on)
			Sfx.play("ui"); _oyaw = yv + (_soldier.rotation.y if is_instance_valid(_soldier) and _d["type"] == "wfx" else 0.0); _opitch = pv; _orbit())

	var right := WorkshopScreen.panel(Vector2(768, 84), Vector2(488, 610)); add_child(right)
	WorkshopScreen.fit(right, Vector2(768, 84), Vector2(488, 610), "right")
	_right = VBoxContainer.new(); _right.position = Vector2(16, 10); _right.size = Vector2(456, 530)
	_right.add_theme_constant_override("separation", 5); right.add_child(_right)
	var rv := WorkshopScreen.button("되돌리기", false, 18); rv.position = Vector2(16, 548); rv.size = Vector2(150, 50); right.add_child(rv)
	rv.pressed.connect(func() -> void:
		Sfx.play("ui"); var t: String = _d["type"]; _d = DEFAULT.duplicate(); _d["type"] = t; _d["at"] = AT[t][0][0]; _build(); _dirty = 0.01)
	var sv := WorkshopScreen.button("저장 · 장착", true, 20); sv.position = Vector2(178, 548); sv.size = Vector2(294, 50); right.add_child(sv)
	sv.pressed.connect(_save)
	_build()
	_dirty = 0.01

func _build() -> void:
	for c in _left.get_children(): c.queue_free()
	_views()
	_left.add_child(WorkshopScreen.label("종류", 16, FG))
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 6); _left.add_child(row)
	for t in TYPES:
		var b := WorkshopScreen.button(t[1], t[0] == _d["type"], 16); b.custom_minimum_size = Vector2(78, 42)
		b.pressed.connect(func() -> void:
			Sfx.play("ui"); _d["type"] = t[0]; _d["at"] = AT[t[0]][0][0]; _build(); _dirty = 0.01)
		row.add_child(b)
	_left.add_child(WorkshopScreen.label("기본 형태", 16, FG))
	var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 6); g.add_theme_constant_override("v_separation", 6)
	_left.add_child(g)
	for s in FxCos.SHAPES:
		var b := WorkshopScreen.button(s[1], s[0] == _d["shape"], 14); b.custom_minimum_size = Vector2(58, 52)
		b.pressed.connect(func() -> void: Sfx.play("ui"); _d["shape"] = s[0]; _build(); _dirty = 0.01)
		g.add_child(b)
	_left.add_child(WorkshopScreen.label("어디에", 16, FG))
	var g2 := GridContainer.new(); g2.columns = 3; g2.add_theme_constant_override("h_separation", 6); g2.add_theme_constant_override("v_separation", 6)
	_left.add_child(g2)
	for a in AT[_d["type"]]:
		var b := WorkshopScreen.button(a[1], a[0] == _d["at"], 15); b.custom_minimum_size = Vector2(80, 42)
		b.pressed.connect(func() -> void: Sfx.play("ui"); _d["at"] = a[0]; _build(); _dirty = 0.01)
		g2.add_child(b)
	if _d["type"] == "cfx":
		var mv := WorkshopScreen.button(Lang.t("움직일 때만  ") + ("ON" if _d["move"] else "OFF"), bool(_d["move"]), 15); mv.custom_minimum_size = Vector2(252, 42)
		mv.pressed.connect(func() -> void: Sfx.play("ui"); _d["move"] = not bool(_d["move"]); _build(); _dirty = 0.01)
		_left.add_child(mv)
	_left.add_child(WorkshopScreen.label("움직임 모양", 16, FG))
	var gp := GridContainer.new(); gp.columns = 4; gp.add_theme_constant_override("h_separation", 6); gp.add_theme_constant_override("v_separation", 6)
	_left.add_child(gp)
	for pth in PATHS:
		var b := WorkshopScreen.button(pth[1], pth[0] == String(_d.get("path", "line")), 14); b.custom_minimum_size = Vector2(58, 42)
		b.pressed.connect(func() -> void: Sfx.play("ui"); _d["path"] = pth[0]; _build(); _dirty = 0.01)
		gp.add_child(b)
	if _d["type"] == "killfx":                        # 처치: a sound with the burst (tapping one plays it)
		_left.add_child(WorkshopScreen.label("소리", 16, FG))
		var gs := GridContainer.new(); gs.columns = 3; gs.add_theme_constant_override("h_separation", 6); gs.add_theme_constant_override("v_separation", 6)
		_left.add_child(gs)
		for sn in SOUNDS:
			var b := WorkshopScreen.button(sn[1], sn[0] == String(_d.get("snd", "")), 14); b.custom_minimum_size = Vector2(80, 40)
			b.pressed.connect(func() -> void: _d["snd"] = sn[0]; Sfx.play(sn[0] if sn[0] != "" else "ui"); _build(); _dirty = 0.01)
			gs.add_child(b)
	var tip := WorkshopScreen.label({"wfx": "총에 붙어 다니는 효과 (1인칭에선 작게)", "cfx": "캐릭터를 따라다니는 효과", "killfx": "적을 처치한 자리에서 한 번 터지는 효과"}[_d["type"]], 13, MUTED)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tip.custom_minimum_size = Vector2(252, 0); _left.add_child(tip)

	for c in _right.get_children(): c.queue_free()
	_right.add_child(WorkshopScreen.label("색", 16, FG))
	_right.add_child(_palette("c1"))
	_right.add_child(WorkshopScreen.label("끝 색  (시간이 지나며 바뀌는 색)", 14, MUTED))
	_right.add_child(_palette("c2"))
	var mh := HBoxContainer.new(); mh.add_theme_constant_override("separation", 6); _right.add_child(mh)
	var ml := WorkshopScreen.label("가운데 색", 14, MUTED); ml.custom_minimum_size = Vector2(72, 0); mh.add_child(ml)
	for h in [""] + PALETTE.slice(0, 7):               # (none = straight from the first colour to the last)
		var on: bool = String(_d.get("c3", "")).to_lower() == h
		var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(40, 30)
		var c := Color.from_string(h, Color(0.16, 0.18, 0.2)) if h != "" else Color(0.16, 0.18, 0.2)
		for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, WorkshopScreen.sb(c, FG if on else Color(0, 0, 0, 0.4), 3 if on else 1, 8))
		if h == "": b.text = "없음"; b.add_theme_font_size_override("font_size", 12)
		var hv: String = h
		b.pressed.connect(func() -> void: Sfx.play("ui"); _d["c3"] = hv; _build(); _dirty = 0.01)
		mh.add_child(b)
	var gr := TextureRect.new(); var gt := GradientTexture1D.new(); var gg := Gradient.new()      # the colours over the effect's life
	var c1 := Color.from_string(String(_d["c1"]), Color.WHITE); var c2 := Color.from_string(String(_d["c2"]), Color.WHITE)
	if String(_d.get("c3", "")) != "": gg.colors = PackedColorArray([c1, Color.from_string(String(_d["c3"]), c1), c2]); gg.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	else: gg.colors = PackedColorArray([c1, c2]); gg.offsets = PackedFloat32Array([0.0, 1.0])
	gt.gradient = gg; gr.texture = gt; gr.custom_minimum_size = Vector2(440, 12); gr.stretch_mode = TextureRect.STRETCH_SCALE; _right.add_child(gr)
	for s in SLIDERS:
		var hb := HBoxContainer.new(); _right.add_child(hb)
		var lb := WorkshopScreen.label(s[1], 15, MUTED); lb.custom_minimum_size = Vector2(90, 0); hb.add_child(lb)
		var lo := 0.0 if s[0] in ["spread", "glow"] else 0.3
		var hi := 1.0 if s[0] in ["spread", "glow"] else 2.5
		var sl := HSlider.new(); sl.min_value = lo; sl.max_value = hi; sl.step = 0.01; sl.value = float(_d[s[0]])
		sl.custom_minimum_size = Vector2(350, 34)
		var gs := StyleBoxFlat.new(); gs.bg_color = ACCENT; gs.content_margin_top = 4; gs.content_margin_bottom = 4; gs.set_corner_radius_all(3)
		var tr := StyleBoxFlat.new(); tr.bg_color = LINE; tr.content_margin_top = 4; tr.content_margin_bottom = 4; tr.set_corner_radius_all(3)
		sl.add_theme_stylebox_override("slider", tr); sl.add_theme_stylebox_override("grabber_area", gs); sl.add_theme_stylebox_override("grabber_area_highlight", gs)
		var key: String = s[0]
		sl.value_changed.connect(func(v: float) -> void: _d[key] = snappedf(v, 0.01); _dirty = 0.25)
		hb.add_child(sl)

func _palette(key: String) -> GridContainer:
	var g := GridContainer.new(); g.columns = 8
	g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 6)
	for h in PALETTE:
		var c := Color.from_string(h, Color.GRAY)
		var on: bool = String(_d[key]).to_lower() == h
		var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(48, 34)
		for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, WorkshopScreen.sb(c, FG if on else Color(0, 0, 0, 0.4), 3 if on else 1, 8))
		b.pressed.connect(func() -> void: Sfx.play("ui"); _d[key] = h; _build(); _dirty = 0.01)
		g.add_child(b)
	return g

## rebuild the preview soldier with the effect as it is now
func _rebuild() -> void:
	FxCos.defs["ws_preview"] = _d.duplicate()
	if _soldier: _soldier.queue_free()
	_soldier = Soldier.new(); _soldier.cosmetic = true
	_soldier.body = Profile.equipped("body").substr(5); _soldier.gear = Profile.equipped("gear").substr(5)
	_soldier.skin = Profile.skin_mats(Profile.equipped("skin"))
	_soldier.wfx = "ws_preview" if _d["type"] == "wfx" else ""
	_soldier.cfx = "ws_preview" if _d["type"] == "cfx" else ""
	_soldier.fx_preview = not bool(_d["move"])
	_stage.add_child(_soldier)
	_soldier.setup(Profile.suit_color(), Profile.kit_color())
	_soldier.set_weapon(String(Controls.loadout[0]) if Controls.loadout.size() else "m4")
	_soldier.rotation.y = 1.35 if _d["type"] == "wfx" else 0.0     # 무기: side on, the gun across the picture
	_soldier.position = Vector3.ZERO
	if _view == "fp" and _d["type"] == "wfx":           # 1인칭: just the gun and its effect, from where your eyes are
		for mi in _soldier.find_children("*", "MeshInstance3D", true, false):
			if not _soldier._gun.is_ancestor_of(mi): (mi as MeshInstance3D).visible = false
	_walk = 0.0
	_orbit()
	_kill_t = 0.3

func _process(dt: float) -> void:
	if _dirty > 0.0:
		_dirty -= dt
		if _dirty <= 0.0: _rebuild()
	if not is_instance_valid(_soldier): return
	if _view == "fp" and _d["type"] == "wfx": _orbit()            # (the gun is posed after the soldier is built: follow it)
	match String(_d["type"]):
		"wfx":
			_soldier.drive(0.0, true)
		"cfx":                    # walks left and right so trails / "while moving" effects show
			_walk += dt
			var x := sin(_walk * 0.9) * 0.9
			var vx := cos(_walk * 0.9)
			_soldier.position.x = x; _soldier.rotation.y = -PI * 0.5 if vx > 0 else PI * 0.5
			_soldier.drive(0.5, false)
		"killfx":                  # the soldier falls, the effect pops, it stands up again
			_kill_t -= dt
			if _kill_t <= 0.0:
				_kill_t = 2.2
				_soldier.set_dead(true)
				FxCos.kill("ws_preview", _stage, _soldier.global_position, Color(0.35, 0.55, 0.9))
				get_tree().create_timer(1.6).timeout.connect(func() -> void: if is_instance_valid(_soldier): _soldier.set_dead(false))

func _save() -> void:
	Sfx.play("ui")
	ws_id = Workshop.save_item("effect", _name.text, _d.duplicate(), ws_id)
	Profile.equip_ws(ws_id)
	WorkshopScreen.toast(get_parent(), Lang.t({"wfx": "저장하고 무기 효과로 장착했어요", "cfx": "저장하고 캐릭터 효과로 장착했어요", "killfx": "저장하고 처치 효과로 장착했어요"}[_d["type"]]))
	queue_free()

func _exit_tree() -> void:
	FxCos.defs.erase("ws_preview")

## the preview camera: on a sphere around the soldier (yaw 0 = in front, pitch up to looking down from above)
func _views() -> void:
	for k in _view_btns:
		var b: Button = _view_btns[k]
		b.visible = k != "fp" or _d["type"] == "wfx"
		var on: bool = k == _view
		for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, WorkshopScreen.sb(ACCENT if on else Color(0.05, 0.06, 0.08, 0.7), ACCENT, 2, 10))
		b.add_theme_color_override("font_color", Color(0.08, 0.06, 0.04) if on else ACCENT)
	if _view == "fp" and _d["type"] != "wfx": _view = "char"

func _orbit() -> void:
	if _view == "fp" and is_instance_valid(_soldier) and _soldier._gun:      # 1인칭: just behind the gun, as you hold it
		var g: Node3D = _soldier._gun
		var at := g.global_position; var fw := -g.global_basis.z; var up := Vector3.UP
		_cam.fov = 60.0; _cam.look_at_from_position(at - fw * 0.5 + up * 0.13 - g.global_basis.x * 0.1, at + fw * 1.5, up)
		return
	_cam.fov = 34.0
	_opitch = clampf(_opitch, -0.25, 1.35)
	var wfx: bool = _d["type"] == "wfx"
	var t := Vector3(-0.25, 1.05, 0) if wfx else Vector3(0, 0.95, 0)
	var dist := (4.3 if wfx else 4.6) * _ozoom * (2.6 if _view == "far" else 1.0)
	var dir := Vector3(-sin(_oyaw) * cos(_opitch), sin(_opitch), -cos(_oyaw) * cos(_opitch))
	_cam.look_at_from_position(t + dir * dist, t)

var _touch := {}
func _drag(ev: InputEvent) -> void:
	var rel := Vector2.ZERO
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed: _touch[t.index] = t.position
		else: _touch.erase(t.index)
	elif ev is InputEventScreenDrag and _touch.size() >= 2:          # two fingers: pinch = zoom
		var d := ev as InputEventScreenDrag
		var other: Vector2 = _touch[_touch.keys()[1] if _touch.keys()[0] == d.index else _touch.keys()[0]]
		var before := (_touch.get(d.index, d.position) as Vector2).distance_to(other)
		_touch[d.index] = d.position
		_ozoom = clampf(_ozoom * before / maxf(d.position.distance_to(other), 1.0), 0.45, 1.6); _orbit()
		return
	if ev is InputEventScreenDrag: rel = (ev as InputEventScreenDrag).relative
	elif ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT: rel = (ev as InputEventMouseMotion).relative
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP: _ozoom = clampf(_ozoom * 0.9, 0.45, 1.6); _orbit()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN: _ozoom = clampf(_ozoom * 1.1, 0.45, 1.6); _orbit()
	elif ev is InputEventMagnifyGesture:
		_ozoom = clampf(_ozoom / (ev as InputEventMagnifyGesture).factor, 0.45, 1.6); _orbit()
	if rel != Vector2.ZERO:
		_oyaw -= rel.x * 0.012; _opitch += rel.y * 0.008
		_orbit()
