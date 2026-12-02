extends SceneTree
## mockup: stretch one side (가로 / 높이 / 두께) - menu button 늘리기 -> face handles; real non-uniform scale on the model
var me: Control
var WS
var ov: Control
var draw_fn: Callable = func() -> void: pass
func _initialize() -> void: _run()
func shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/sm_%s.png" % n)
func note(at: Vector2, t: String) -> void:
	var p := PanelContainer.new(); var st: StyleBoxFlat = WS.sb(Color(0, 0, 0, 0.75), Color(1, 0.85, 0.5, 0.6), 1, 10)
	st.content_margin_left = 12; st.content_margin_right = 12; st.content_margin_top = 8; st.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", st); p.position = at; me.add_child(p)
	var l: Label = WS.label(t, 15, Color(1, 0.85, 0.5)); p.add_child(l)
func corners(c: Vector3, b: Basis, h: Vector3) -> Array:
	var out := []
	for sx in [-1, 1]: for sy in [-1, 1]: for sz in [-1, 1]: out.append(me._G(c + b * Vector3(sx * h.x, sy * h.y, sz * h.z)))
	return out
func box_lines(cs: Array, col: Color, w: float, dash := false) -> void:
	for e in [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]:
		if dash: ov.draw_dashed_line(cs[e[0]], cs[e[1]], col, w, 10.0)
		else: ov.draw_line(cs[e[0]], cs[e[1]], col, w, true)
func sq(p: Vector2, col: Color, big := false) -> void:
	var r := 22.0 if big else 17.0
	ov.draw_rect(Rect2(p - Vector2(r, r), Vector2(r, r) * 2), col); ov.draw_rect(Rect2(p - Vector2(r, r), Vector2(r, r) * 2), Color(1, 1, 1), false, 3.0)
func tag(p: Vector2, t: String, col := Color(1, 1, 1)) -> void:
	var f := ThemeDB.fallback_font; var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	ov.draw_rect(Rect2(p + Vector2(-tw * 0.5 - 8, -40), Vector2(tw + 16, 30)), Color(0, 0, 0, 0.7))
	ov.draw_string(f, p + Vector2(-tw * 0.5, -18), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
func stretch(i: int, k: Vector3) -> void:            # the look in game: scale per axis, the -x / bottom / -z side stays put
	var o: Array = me._d["objs"][i]; var n: Node3D = me._nodes[i]
	var ob: Array = me._obb(i); var b: Basis = ob[1]; var h: Vector3 = ob[2]
	n.scale = Vector3(k.x, k.y, k.z) * float(o[5])
	n.position = Vector3(float(o[1]), float(o[2]), float(o[3])) + b * Vector3(h.x * (k.x - 1.0), 0, h.z * (k.z - 1.0))
func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	WS = load("res://workshop_screen.gd")
	var hub: Node = WS.new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("map", "")
	for i in 20: await process_frame
	for c in hub.get_children(): if c.has_method("_gz_geo"): me = c
	for p in [["wall_brick", Vector3(-1, 0, 0)], ["container", Vector3(5, 0, 7)], ["crate", Vector3(-6, 0, 6)]]:
		me._target = p[1]; me.add_obj(p[0])
	me._target = Vector3(2, 1, 1); me._dist = 17; me._yaw = 0.35; me._pitch = -0.45; me._place_cam()
	me._drawer_open = false; me._right_open = false; me._layout()
	ov = Control.new(); ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ov.mouse_filter = Control.MOUSE_FILTER_IGNORE; me.add_child(ov)
	ov.draw.connect(func() -> void: draw_fn.call())
	me._sel = 0; me._update_sel()
	for i in 6: await process_frame
	# ---- 1: the menu gets 늘리기
	var row: HBoxContainer = me._menu.get_child(0).get_child(0)
	var nb: Button = WS.button("늘리기", true, 16); nb.custom_minimum_size = Vector2(72, 44); row.add_child(nb); row.move_child(nb, 5)
	for i in 3: await process_frame
	note(Vector2(30, 560), "메뉴에 \"늘리기\" 가 생겨요\n누르면 손잡이가 늘리기용으로 바뀌어요 (다시 누르면 원래대로)")
	await shot("1menu")
	me.get_child(me.get_child_count() - 1).queue_free()
	# ---- 2: stretch handles (squares on the faces), dragging the right face
	me._gz.visible = false; me._menu.visible = false; me.set_process(false); me._sel_lbl.visible = false; me._selbox.visible = false
	var ob: Array = me._obb(0); var c0: Vector3 = ob[0]; var b: Basis = ob[1]; var h: Vector3 = ob[2]
	var orig := corners(c0, b, h)
	var k := Vector3(2.4, 1.0, 1.0)
	stretch(0, k)
	draw_fn = func() -> void:
		var c := c0 + b * Vector3(h.x * (k.x - 1.0), 0, 0); var hh := h * k
		box_lines(orig, Color(1, 1, 1, 0.8), 2.0, true)
		box_lines(corners(c, b, hh), Color(1, 0.55, 0.1), 3.0)
		var px: Vector2 = me._G(c + b * Vector3(hh.x, 0, 0)); var nx: Vector2 = me._G(c - b * Vector3(hh.x, 0, 0))
		var top: Vector2 = me._G(c + b * Vector3(0, hh.y, 0)); var pz: Vector2 = me._G(c + b * Vector3(0, 0, hh.z)); var nz: Vector2 = me._G(c - b * Vector3(0, 0, hh.z))
		sq(nx, Color(0.92, 0.27, 0.23)); sq(top, Color(0.27, 0.82, 0.35)); sq(pz, Color(0.27, 0.51, 1.0)); sq(nz, Color(0.27, 0.51, 1.0))
		sq(px, Color(0.92, 0.27, 0.23), true); ov.draw_circle(px, 34.0, Color(1, 1, 1, 0.25))
		tag(px + Vector2(0, -30), "가로 4.1m → 9.8m", Color(1, 0.9, 0.6))
		tag(top + Vector2(0, -10), "높이", Color(0.6, 1, 0.65)); tag(pz + Vector2(50, 50), "두께", Color(0.65, 0.8, 1))
	ov.queue_redraw()
	note(Vector2(30, 520), "각 면 가운데 네모를 끌면 그 방향으로만 쭉 늘어나요\n빨강 = 가로 · 초록 = 높이 · 파랑 = 두께\n반대쪽 면은 제자리 (점선 = 원래 크기)\n격자 단위로 맞춰지고, 최소 0.25배 ~ 최대 10배")
	await shot("2drag")
	me.get_child(me.get_child_count() - 1).queue_free()
	# ---- 3: what it looks like: a long wall, a tall wall, a long container, a crate turned into a pillar
	draw_fn = func() -> void: pass
	ov.queue_redraw()
	stretch(0, Vector3(2.4, 1.6, 1.0)); stretch(1, Vector3(1.8, 1.0, 1.0)); stretch(2, Vector3(1.0, 3.5, 1.0))
	me._sel = -1; me._update_sel()
	note(Vector2(30, 600), "늘린 결과 (게임 모델 그대로): 벽 가로 2.4배·높이 1.6배 · 컨테이너 가로 1.8배 · 상자 높이 3.5배\n벽·상자처럼 단순한 모양은 자연스럽고, 골판·문짝처럼 무늬가 있는 모델은 무늬도 같이 늘어나요")
	await shot("3result")
	quit()
