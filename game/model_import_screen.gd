class_name ModelImportScreen
extends Control
## 제작 › 모델 불러오기 (시안 import_mock2): ① the files in Download/MiniSoldier ② size / turn / collision with a
## preview next to a 1.8 m figure ③ "내 모델에 추가" -> the map editor's 내 모델 category. No size limits; warnings only.

const ACCENT := WorkshopScreen.ACCENT
const FG := WorkshopScreen.FG
const MUTED := WorkshopScreen.MUTED
const LINE := WorkshopScreen.LINE
const CARD := WorkshopScreen.CARD
const OK := WorkshopScreen.OK
const BAD := WorkshopScreen.BAD
const WARN := Color(0.98, 0.78, 0.3)

var _body: Control
var _src := {}                      # the scanned file being set up
var _res := {}                      # ModelLib.load_source result
var _set := {"height": 0.0, "unit": 1.0, "rx": 0, "ry": 0, "col": "box", "floor": true, "light": false}
var _name: LineEdit
var _vp: SubViewport
var _cam: Camera3D
var _pivot: Node3D
var _yaw := 0.6
var _pitch := -0.35
var _dist := 8.0
var _right: VBoxContainer
var _busy: Label
var _raw_big := 0.0                 # the file's longest side in its own units (m in glTF)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new(); bg.color = Color(0.05, 0.06, 0.08); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var top := ColorRect.new(); top.color = Color(0.035, 0.043, 0.06); top.position = Vector2.ZERO; top.size = Vector2(4000, 64); add_child(top)
	var back := WorkshopScreen.button("‹ 제작", false, 20); back.position = Vector2(16, 10); back.size = Vector2(110, 44); add_child(back)
	back.pressed.connect(func() -> void:
		Sfx.play("ui")
		if _res.is_empty(): queue_free()
		else: _list())
	var tt := WorkshopScreen.label("모델 불러오기", 26, FG); tt.position = Vector2(144, 14); tt.name = "Title"; add_child(tt)
	ModelLib.ask_permission()
	ModelLib.map_meta = {}
	_list()

func _clear() -> void:
	if is_instance_valid(_body): _body.queue_free()
	_body = Control.new(); _body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _body.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_body)

static func _mb(b: int) -> String:
	return ("%.1f MB" % (b / 1048576.0)) if b >= 104858 else ("%d KB" % maxi(1, b / 1024))

# ---------------------------------------------------------------- ① the files
func _list() -> void:
	_res = {}; _src = {}
	(get_node("Title") as Label).text = "모델 불러오기"
	_clear()
	var left := WorkshopScreen.panel(Vector2(16, 78), Vector2(390, 626)); _body.add_child(left)
	var y := 14.0
	var l0 := WorkshopScreen.label("파일 넣는 곳", 20, FG); l0.position = Vector2(18, y); left.add_child(l0)
	var pth := WorkshopScreen.panel(Vector2(18, 48), Vector2(354, 56)); left.add_child(pth)
	var pl := WorkshopScreen.label("내 파일 › Download › MiniSoldier", 17, ACCENT); pl.position = Vector2(12, 14); pth.add_child(pl)
	var info := WorkshopScreen.label("PC·메일·메신저로 받은 파일을 이 폴더에\n옮겨 두면 여기 목록에 나와요.\n\n되는 형식:  .glb  .gltf  .fbx  .zip\n           .unitypackage (유니티 패키지)\n안 되는 형식:  .usdz  (대화로 변환 요청)\n\n용량 제한 없음 · 아주 무거운 모델은\n불러올 때 '가볍게 줄이기'를 고를 수 있어요", 16, MUTED)
	info.position = Vector2(18, 120); left.add_child(info)
	var rf := WorkshopScreen.button("↻ 새로 고침", false, 18); rf.position = Vector2(18, 470); rf.size = Vector2(170, 50); left.add_child(rf)
	rf.pressed.connect(func() -> void: Sfx.play("ui"); _list())
	var hw := WorkshopScreen.button("폴더 여는 법", false, 18); hw.position = Vector2(200, 470); hw.size = Vector2(172, 50); left.add_child(hw)
	hw.pressed.connect(func() -> void: Sfx.play("ui"); _how())
	var perm := "파일 접근 허용됨" if ModelLib.can_read() else "처음 한 번: 파일 접근 권한을 허용해 주세요"
	var pm := WorkshopScreen.label(perm, 14, OK if ModelLib.can_read() else WARN); pm.position = Vector2(18, 534); left.add_child(pm)
	var nmod := WorkshopScreen.label(Lang.t("내 모델 %d개 · 제작 › 모델 / 맵 만들기 › 내 모델") % Workshop.items("model").size(), 13, MUTED); nmod.position = Vector2(18, 566); left.add_child(nmod)

	var mid := WorkshopScreen.panel(Vector2(418, 78), Vector2(846, 626)); _body.add_child(mid)
	WorkshopScreen.fit(mid, Vector2(418, 78), Vector2(846, 626), "stretch")
	var files := ModelLib.scan()
	var hd := WorkshopScreen.label(Lang.t("찾은 파일 %d개") % files.size(), 20, FG); hd.position = Vector2(18, 12); mid.add_child(hd)
	var sc := ScrollContainer.new(); WorkshopScreen.fill(sc, 14, 46, 14, 14); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; mid.add_child(sc)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(vb)
	if files.is_empty():
		var e := WorkshopScreen.label("아직 파일이 없어요.\n폰의 Download › MiniSoldier 폴더에 .glb / .gltf / .fbx / .zip / .unitypackage 를 넣고\n↻ 새로 고침을 눌러 주세요.", 17, MUTED)
		e.custom_minimum_size = Vector2(780, 220); e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; e.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; vb.add_child(e)
	for f in files:
		var row := Panel.new(); row.custom_minimum_size = Vector2(0, 84); row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_stylebox_override("panel", WorkshopScreen.sb(Color(0.095, 0.115, 0.14), LINE, 1, 10)); vb.add_child(row)
		var st: String = f["status"]
		var heavy: bool = st == "ok" and int(f["bytes"]) > 60 * 1048576
		var col: Color = (ACCENT if st == "pkg" else BAD) if st != "ok" else (WARN if heavy else OK)
		var mk := WorkshopScreen.label(("▣" if st == "pkg" else "✕") if st != "ok" else ("!" if heavy else "✓"), 24, col); mk.position = Vector2(20, 24); row.add_child(mk)
		var nm := WorkshopScreen.label(String(f["name"]), 21, FG); nm.position = Vector2(58, 12); nm.size = Vector2(560, 28); nm.clip_text = true; row.add_child(nm)
		var note := "%s · %s" % [String(f["ext"]).to_upper(), _mb(int(f["bytes"]))]
		if String(f["note"]) != "": note += " · " + Lang.t(String(f["note"]))
		if heavy: note += Lang.t(" · 무거움 (폰이 느려질 수 있어요)")
		var nt := WorkshopScreen.label(note, 15, col if st != "ok" or heavy else MUTED); nt.position = Vector2(58, 46); nt.size = Vector2(600, 24); nt.clip_text = true; row.add_child(nt)
		if st == "pkg":
			var b := WorkshopScreen.button("패키지 열기", true, 18); b.size = Vector2(150, 50); row.add_child(b)
			b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT); b.offset_left = -166; b.offset_right = -16; b.offset_top = -25; b.offset_bottom = 25
			var pv: String = f["path"]
			b.pressed.connect(func() -> void: Sfx.play("ui"); _unpack(pv))
		if st == "ok":
			var b := WorkshopScreen.button("불러오기", true, 18); b.size = Vector2(130, 50); row.add_child(b)
			b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT); b.offset_left = -146; b.offset_right = -16; b.offset_top = -25; b.offset_bottom = 25
			var fv: Dictionary = f
			b.pressed.connect(func() -> void: Sfx.play("ui"); _open(fv))

## 유니티 패키지: unpack it once (the rows then list the models inside)
func _unpack(path: String) -> void:
	_clear()
	_busy = WorkshopScreen.label("유니티 패키지 푸는 중… (큰 패키지는 잠시 걸려요)", 22, ACCENT); _busy.position = Vector2(360, 330); _body.add_child(_busy)
	for i in 2: await get_tree().process_frame
	var r := UnityPkg.unpack(path)
	_list()
	if r.has("err"): WorkshopScreen.toast(self, String(r["err"]))
	else: WorkshopScreen.toast(self, Lang.t("모델 %d개를 찾았어요 · 목록에서 골라 불러오기") % (r.get("models", []) as Array).size())

func _how() -> void:
	var t := "1) PC에서: 폰을 USB로 연결 › 내 PC › 폰 › Download › MiniSoldier 에 파일 복사\n2) 폰에서: 메신저·메일로 받은 파일을 '내 파일' 앱에서\n    Download › MiniSoldier 폴더로 이동\n3) 이 화면에서 ↻ 새로 고침"
	WorkshopScreen.toast(self, t)

# ---------------------------------------------------------------- ② set it up
func _open(f: Dictionary) -> void:
	_clear()
	_busy = WorkshopScreen.label("불러오는 중… (큰 파일은 잠시 걸려요)", 22, ACCENT); _busy.position = Vector2(420, 330); _body.add_child(_busy)
	for i in 2: await get_tree().process_frame
	var r := ModelLib.load_source(String(f["path"]), String(f.get("pkg", "")))
	if not r.get("ok", false):
		_list(); WorkshopScreen.toast(self, String(r.get("err", "불러오지 못했어요"))); return
	_src = f; _res = r
	_set = {"height": 0.0, "unit": 1.0, "rx": 0, "ry": 0, "col": "box", "floor": true, "light": false, "clip": "wall"}
	ModelLib.apply_clips(r["node"], "wall")
	var raw := ModelLib.aabb(r["node"])
	_raw_big = maxf(raw.size.x, maxf(raw.size.y, raw.size.z))          # (never resized on its own: a map can be 100 m tall)
	_setup()

func _setup() -> void:
	(get_node("Title") as Label).text = Lang.t("모델 불러오기 · ") + String(_src.get("name", ""))
	_clear()
	var svc := SubViewportContainer.new(); svc.stretch = true; svc.position = Vector2(16, 76); svc.size = Vector2(840, 628)
	WorkshopScreen.fit(svc, Vector2(16, 76), Vector2(840, 628), "stretch")
	_body.add_child(svc); svc.mouse_filter = Control.MOUSE_FILTER_STOP
	svc.gui_input.connect(_view_input)
	_vp = SubViewport.new(); _vp.own_world_3d = true; _vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; svc.add_child(_vp)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -35, 0); sun.shadow_enabled = true; _vp.add_child(sun)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.06, 0.07, 0.09)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.72, 0.76); we.environment = e; _vp.add_child(we)
	var gr := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); gr.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.11, 0.12, 0.14); gr.material_override = gm; _vp.add_child(gr)
	var lines := MeshInstance3D.new(); var im := ImmediateMesh.new(); lines.mesh = im
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in range(-15, 16):
		im.surface_add_vertex(Vector3(i, 0.005, -15)); im.surface_add_vertex(Vector3(i, 0.005, 15))
		im.surface_add_vertex(Vector3(-15, 0.005, i)); im.surface_add_vertex(Vector3(15, 0.005, i))
	im.surface_end()
	var lm := StandardMaterial3D.new(); lm.albedo_color = Color(0.22, 0.25, 0.3); lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; lines.material_override = lm; _vp.add_child(lines)
	var fig := MeshInstance3D.new(); var cm := CapsuleMesh.new(); cm.radius = 0.25; cm.height = 1.8; fig.mesh = cm; fig.name = "Figure"
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.95, 0.5, 0.15); fig.material_override = fm; _vp.add_child(fig)
	_pivot = Node3D.new(); _vp.add_child(_pivot)
	if (_res["node"] as Node).get_parent(): (_res["node"] as Node).get_parent().remove_child(_res["node"])
	_pivot.add_child(_res["node"])
	_cam = Camera3D.new(); _cam.fov = 45.0; _cam.far = 600.0; _vp.add_child(_cam)
	var hint := WorkshopScreen.label("미리보기 · 끌어서 돌리기 · 두 손가락 확대", 15, FG); hint.position = Vector2(14, 10); svc.add_child(hint)
	var fl := WorkshopScreen.label("주황 기둥 = 사람 키 1.8m", 15, ACCENT); fl.position = Vector2(14, 596); fl.name = "FigLbl"; svc.add_child(fl)
	var vb := HBoxContainer.new(); vb.add_theme_constant_override("separation", 6); vb.position = Vector2(640, 580); svc.add_child(vb)
	for v in [["앞", 0.0, -0.2], ["옆", 1.5708, -0.2], ["위", 0.0, -1.5]]:
		var b := WorkshopScreen.button(v[0], false, 16); b.custom_minimum_size = Vector2(56, 40); vb.add_child(b)
		var yv: float = v[1]; var pv: float = v[2]
		b.pressed.connect(func() -> void: _yaw = yv; _pitch = pv; _place_cam())
	var right := WorkshopScreen.panel(Vector2(868, 76), Vector2(396, 628)); _body.add_child(right)
	WorkshopScreen.fit(right, Vector2(868, 76), Vector2(396, 628), "right")
	_right = VBoxContainer.new(); _right.position = Vector2(14, 10); _right.size = Vector2(368, 608); _right.add_theme_constant_override("separation", 7); right.add_child(_right)
	_apply(); _panel()
	_frame()

## the camera back far enough to see the whole model (and the 1.8 m figure)
func _frame() -> void:
	var s := (_pivot.transform * ModelLib.aabb(_res["node"])).size
	_dist = clampf(maxf(s.length(), 2.5) * 1.5 + 2.0, 4.0, 600.0); _place_cam()

func _apply() -> void:
	var raw := ModelLib.aabb(_res["node"])
	var fx := ModelLib.fit(raw, _set)
	_pivot.transform = fx
	var b: AABB = fx * raw
	var fig := _vp.get_node("Figure") as Node3D
	fig.position = Vector3(b.position.x - 0.9, 0.9, b.end.z + 0.2)

func _place_cam() -> void:
	if _cam == null: return
	_pitch = clampf(_pitch, -1.55, 0.2)
	var b: AABB = _pivot.transform * ModelLib.aabb(_res["node"])
	var c := b.get_center()
	_cam.look_at_from_position(c + Vector3(sin(_yaw) * cos(_pitch), -sin(_pitch), cos(_yaw) * cos(_pitch)) * _dist, c, Vector3.UP if _pitch > -1.5 else Vector3.FORWARD)

var _touches := {}
func _view_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed: _touches[ev.index] = ev.position
		else: _touches.erase(ev.index)
	elif ev is InputEventScreenDrag:
		if _touches.size() >= 2:
			var other: Vector2 = Vector2.ZERO
			for k in _touches: if k != ev.index: other = _touches[k]
			var before: float = (_touches[ev.index] as Vector2).distance_to(other); _touches[ev.index] = ev.position
			var after: float = (ev.position as Vector2).distance_to(other)
			if before > 1.0: _dist = clampf(_dist * before / maxf(after, 1.0), 1.5, 600.0)
		else:
			_touches[ev.index] = ev.position
			_yaw -= ev.relative.x * 0.008; _pitch -= ev.relative.y * 0.006
		_place_cam()
	elif ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_yaw -= ev.relative.x * 0.008; _pitch -= ev.relative.y * 0.006; _place_cam()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_dist = clampf(_dist * (0.9 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 1.5, 600.0); _place_cam()

func _row() -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); _right.add_child(h); return h

func _btn(h: Container, t: String, on: bool, w: float, cb: Callable, fs := 16) -> Button:
	var b := WorkshopScreen.button(t, on, fs); b.custom_minimum_size = Vector2(w, 42); h.add_child(b)
	b.pressed.connect(func() -> void: Sfx.play("ui"); cb.call()); return b

func _panel() -> void:
	var keep := _name.text if is_instance_valid(_name) else String(_src.get("name", "")).get_basename().left(24)
	for c in _right.get_children(): c.queue_free()
	_right.add_child(WorkshopScreen.label("이름", 15, MUTED))
	_name = LineEdit.new(); _name.text = keep; _name.max_length = 24; _name.custom_minimum_size = Vector2(368, 44)
	_name.add_theme_font_size_override("font_size", 19); _name.add_theme_stylebox_override("normal", WorkshopScreen.sb(Color(0.11, 0.13, 0.16), LINE, 1, 8)); _right.add_child(_name)
	var b: AABB = _pivot.transform * ModelLib.aabb(_res["node"])
	_right.add_child(WorkshopScreen.label(Lang.t("크기 (높이를 맞춤) · 지금 %.1f × %.1f × %.1f m") % [b.size.x, b.size.y, b.size.z], 15, MUTED))
	var h1 := _row()
	var cur := b.size.y
	_btn(h1, "-", false, 48, func() -> void: _set["height"] = maxf(0.1, snappedf(cur - (maxf(0.5, snappedf(cur * 0.05, 0.5)) if cur > 2.0 else 0.1), 0.1)); _apply(); _panel(); _place_cam(), 20)
	var hv := WorkshopScreen.label(Lang.t("높이 %.1f m") % cur, 19, FG); hv.custom_minimum_size = Vector2(120, 0); hv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; h1.add_child(hv)
	_btn(h1, "+", false, 48, func() -> void: _set["height"] = snappedf(cur + (maxf(0.5, snappedf(cur * 0.05, 0.5)) if cur >= 2.0 else 0.1), 0.1); _apply(); _panel(); _place_cam(), 20)
	_btn(h1, "원본 크기", float(_set["height"]) == 0.0, 124, func() -> void: _set["height"] = 0.0; _apply(); _panel(); _place_cam())
	# 단위: glTF is metres, but files made in centimetres / millimetres / inches come in 100x too big or too small
	var hu := _row()
	var ul := WorkshopScreen.label("단위", 15, MUTED); ul.custom_minimum_size = Vector2(40, 0); hu.add_child(ul)
	for u in [[0.01, "÷100"], [0.1, "÷10"], [0.5, "÷2"], [1.0, "원본(m)"], [10.0, "×10"], [100.0, "×100"]]:
		var uv: float = u[0]
		_btn(hu, u[1], is_equal_approx(float(_set["unit"]), uv) and float(_set["height"]) == 0.0, 46 if uv != 1.0 else 66, func() -> void: _set["unit"] = uv; _set["height"] = 0.0; _apply(); _panel(); _frame(), 14)
	var big := _raw_big * float(_set["unit"])
	if float(_set["height"]) == 0.0 and (big > 300.0 or big < 0.3):
		_right.add_child(WorkshopScreen.label(("너무 커요: 센티미터로 만든 파일이면 ÷100" if big > 300.0 else "너무 작아요: 다른 단위로 만든 파일이면 ×10 / ×100"), 14, WARN))
	_right.add_child(WorkshopScreen.label("방향 · 바닥", 15, MUTED))
	var h2 := _row()
	_btn(h2, "↻ 세우기 90°", false, 118, func() -> void: _set["rx"] = (int(_set["rx"]) + 90) % 360; _apply(); _panel(); _place_cam())
	_btn(h2, "↺ 앞 돌리기", false, 118, func() -> void: _set["ry"] = (int(_set["ry"]) + 90) % 360; _apply(); _panel(); _place_cam())
	_btn(h2, "바닥에 붙이기", bool(_set["floor"]), 120, func() -> void: _set["floor"] = not bool(_set["floor"]); _apply(); _panel(), 15)
	_right.add_child(WorkshopScreen.label("충돌 (부딪힘·총알)", 15, MUTED))
	var h3 := _row()
	for c in [["box", "상자로"], ["shape", "모양대로"], ["deco", "장식만"]]:
		var cv: String = c[0]
		_btn(h3, c[1], String(_set["col"]) == cv, 118, func() -> void: _set["col"] = cv; _panel())
	var cn := {"box": "상자로: 가볍고 확실 (작은 소품·차량)", "shape": "모양대로: 건물처럼 안에 들어갈 때 (무거움)", "deco": "장식만: 통과 (풀·작은 장식)"}
	_right.add_child(WorkshopScreen.label(cn[String(_set["col"])], 14, MUTED))
	if int(_res.get("clips", 0)) > 0:             # a game map's collision-only boxes
		var hc := _row()
		var cl := WorkshopScreen.label(Lang.t("투명 벽 %d개") % int(_res["clips"]), 15, MUTED); cl.custom_minimum_size = Vector2(86, 0); hc.add_child(cl)
		for c in [["wall", "안 보이게 막기"], ["off", "없애기"], ["show", "보이게"]]:
			var cv: String = c[0]
			_btn(hc, c[1], String(_set["clip"]) == cv, 92 if cv == "wall" else 80, func() -> void: _set["clip"] = cv; _clip_preview(); _panel(), 14)
	var nd := ModelLib.doors(_res["node"]) if _res.has("node") else 0
	if nd > 0:                                       # doors of a building / map (모양대로 · 맵으로 쓰기): walk through them or not
		var hd := _row()
		var dl := WorkshopScreen.label(Lang.t("문 %d개") % nd, 15, MUTED); dl.custom_minimum_size = Vector2(86, 0); hd.add_child(dl)
		for c in [["pass", "통과 (열린 문)"], ["block", "막기"]]:
			var cv: String = c[0]
			_btn(hd, c[1], String(_set.get("door", "pass")) == cv, 130 if cv == "pass" else 80, func() -> void: _set["door"] = cv; _panel(), 14)
	var t := int(_res.get("tris", 0))
	var heavy := t > ModelLib.HEAVY_TRIS
	var h4 := _row()
	_btn(h4, Lang.t("가볍게 줄이기 ") + Lang.t("켬" if bool(_set["light"]) else "끔"), bool(_set["light"]), 180, _toggle_light, 15)
	var ln := WorkshopScreen.label("무거운 모델만 권장" if not heavy else "권장: 무거워요", 14, WARN if heavy else MUTED); h4.add_child(ln)
	var inf := WorkshopScreen.label(Lang.t("삼각형 %s · 텍스처 %d장 · %s") % [WorkshopScreen._num(t), int(_res.get("tex", 0)), _mb(int(_src.get("bytes", 0)))], 15, WARN if heavy else OK)
	_right.add_child(inf)
	if heavy: _right.add_child(WorkshopScreen.label("폰이 느려질 수 있어요 (여러 개 놓으면 더)", 14, WARN))
	var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; _right.add_child(sp)
	var h5 := _row()
	_btn(h5, "취소", false, 76, _list, 17)
	var add := _btn(h5, "내 모델에 추가", false, 134, _add, 17); add.custom_minimum_size.y = 58
	var asmap := _btn(h5, "맵으로 쓰기", true, 146, _as_map, 20); asmap.custom_minimum_size.y = 58
	_right.add_child(WorkshopScreen.label("맵으로 쓰기: 이 모델 그대로 새 맵 → 스폰·폭탄 구역만 정해요", 13, ACCENT))

## the preview follows the 투명 벽 choice ("off" only hides here: the file keeps them until it is saved)
func _clip_preview() -> void:
	for mi in ModelLib.meshes(_res["node"]):
		if ModelLib.is_clip(mi): (mi as Node3D).visible = String(_set["clip"]) == "show"

func _toggle_light() -> void:
	_set["light"] = not bool(_set["light"])
	_busy = WorkshopScreen.label("처리 중…", 20, ACCENT); _busy.position = Vector2(300, 300); _body.add_child(_busy)
	await get_tree().process_frame; await get_tree().process_frame
	var old: Node = _res["node"]
	if bool(_set["light"]): ModelLib.lighten(old, 0.35)
	else:
		var r := ModelLib.load_source(String(_src["path"]), String(_src.get("pkg", "")))
		if r.get("ok", false): old.get_parent().remove_child(old); old.queue_free(); _res["node"] = r["node"]; _pivot.add_child(r["node"]); _clip_preview()
	_res["tris"] = ModelLib.tris(_res["node"])
	_busy.queue_free(); _panel()

func _add() -> void:
	var mid := await _keep()
	WorkshopScreen.toast(self, "내 모델에 추가했어요 · 맵 만들기 › 오브젝트 › 내 모델")
	added.emit(mid)
	_list()

## 맵으로 쓰기: the model as it is becomes a new map (exact-shape collision, ground sized to it, nothing added);
## empties named spawn_red / spawn_blue / spawn_ffa / site_a / site_b in the file become those markers; then the
## editor opens on "스폰·폭탄 구역 정하기"
const MARK_NAMES := {"spawn_red": "sp_red", "spawn_blue": "sp_blue", "spawn_ffa": "sp_ffa", "site_a": "site_a", "site_b": "site_b"}
func _as_map() -> void:
	_set["col"] = "shape"; _set["floor"] = true         # (a map: its lowest floor sits on the ground - nothing is buried)
	_apply()
	var marks := []
	for n in (_res["node"] as Node).find_children("*", "Node3D", true, false):
		var low := String(n.name).to_lower()
		for k in MARK_NAMES:
			if low.begins_with(k): marks.append([MARK_NAMES[k], _pivot.transform * ModelLib._rel(n as Node3D, _res["node"]).origin])
	var nm := _name.text.strip_edges() if _name.text.strip_edges() != "" else String(_src["name"]).get_basename()
	var mid := await _keep()
	var m: Dictionary = ModelLib.metas().get(mid, {})
	var sz: Array = m.get("size", [40, 5, 40]); var off: Array = m.get("off", [0, 0])
	var w := clampi(int(ceil(float(sz[0]) + 2.0)), MapGround.MIN, MapGround.MAX)   # (1 m margin: no wide strip below the map's own ground)
	var h := clampi(int(ceil(float(sz[2]) + 2.0)), MapGround.MIN, MapGround.MAX)
	var ox := -float(off[0]); var oz := -float(off[1])
	var objs := [[mid, ox, 0.05, oz, 0.0, 1.0, "", 1]]            # 5 cm up: the lowest faces never fight the game floor
	for mk in marks:
		var p: Vector3 = mk[1]
		objs.append([mk[0], snappedf(p.x + ox, 0.1), snappedf(p.y + 0.05, 0.01), snappedf(p.z + oz, 0.1), 0.0, 1.0, "", 0])
	var d := {"size": maxi(w, h), "w": w, "h": h, "shape": "rect", "floor": "conc", "theme": "city", "objs": objs, "models": {mid: m}, "as_is": true}
	var id := Workshop.save_item("map", nm, d)
	var me := MapEditor.new(); me.ws_id = id; me.markers_only = true
	get_parent().add_child(me)
	if marks.size() > 0: WorkshopScreen.toast(me, Lang.t("파일 안의 표시 %d개를 그대로 놓았어요") % marks.size())
	if float(sz[0]) + 2.0 > MapGround.MAX or float(sz[2]) + 2.0 > MapGround.MAX: WorkshopScreen.toast(me, Lang.t("맵이 %dm보다 커서 가장자리가 잘려요") % MapGround.MAX)
	queue_free()

## keep the model (card picture from the preview) -> its id
func _keep() -> String:
	# the card: the preview from 3/4, without the figure
	(_vp.get_node("Figure") as Node3D).visible = false
	_yaw = 0.7; _pitch = -0.35; _place_cam()
	await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	var sz := img.get_size(); var side := mini(sz.x, int(sz.y * 4.0 / 3.0))
	img = img.get_region(Rect2i((sz.x - side) / 2, 0, side, mini(sz.y, side * 3 / 4))); img.resize(240, 180)
	(_vp.get_node("Figure") as Node3D).visible = true
	var s := _set.duplicate()
	var node: Node3D = _res["node"]
	_pivot.remove_child(node)
	var mid: String = _res["mid"]
	ModelLib.add(_res, _name.text.strip_edges() if _name.text.strip_edges() != "" else String(_src["name"]).get_basename(), s, img)
	return mid

signal added(mid: String)
