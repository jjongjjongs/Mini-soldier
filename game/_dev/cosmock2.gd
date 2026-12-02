extends SceneTree
## cosmetics mockups in the real game (phone size): crosshair, gun charm, animated finishes, kill counter, spray,
## kill sounds, victory pose, jump trail, knife / grenade finish, bundle, effect editor extras
var WS
var C
func _initialize() -> void: _run()
var rights: Array = []
func shot(n: String, wait := 8) -> void:
	for i in 3: await process_frame
	for p in rights: if is_instance_valid(p): (p as Control).position.x = 1560.0 - (p as Control).size.x - 22.0
	for i in wait: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/cm2/%s.png" % n)
func ui_layer() -> CanvasLayer:
	var l := CanvasLayer.new(); l.layer = 50; current_scene.add_child(l); return l
func panel(parent: Node, at: Vector2, accent := true) -> VBoxContainer:
	var p := PanelContainer.new(); var st: StyleBoxFlat = WS.sb(Color(0.06, 0.07, 0.09, 0.96), Color(1, 0.55, 0.1) if accent else Color(1, 1, 1, 0.25), 2, 14)
	st.content_margin_left = 16; st.content_margin_right = 16; st.content_margin_top = 12; st.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", st); p.position = at; parent.add_child(p)
	if at.x > 1000: rights.append(p)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); p.add_child(v); return v
func L(parent: Node, t: String, fs := 16, col := Color(1, 1, 1)) -> Label:
	var l: Label = WS.label(t, fs, col); parent.add_child(l); return l
func B(parent: Node, t: String, on := false, fs := 16, w := 70.0, h := 44.0) -> Button:
	var b: Button = WS.button(t, on, fs); b.custom_minimum_size = Vector2(w, h); parent.add_child(b); return b
func row(parent: Node) -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); parent.add_child(h); return h
func note(parent: Node, at: Vector2, t: String) -> void:
	var p := PanelContainer.new(); var st: StyleBoxFlat = WS.sb(Color(0, 0, 0, 0.78), Color(1, 0.85, 0.5, 0.6), 1, 10)
	st.content_margin_left = 12; st.content_margin_right = 12; st.content_margin_top = 8; st.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", st); p.position = at; parent.add_child(p)
	var l: Label = WS.label(t, 16, Color(1, 0.85, 0.5)); p.add_child(l)
func swatch(parent: Node, c: Color, on := false) -> void:
	var r := Panel.new(); r.custom_minimum_size = Vector2(40, 40); r.add_theme_stylebox_override("panel", WS.sb(c, Color(1, 1, 1) if on else Color(0, 0, 0, 0.4), 3 if on else 1, 8)); parent.add_child(r)
func vm_of(sc: Node) -> Node:
	for n in sc.find_children("*", "", true, false):
		var s = n.get_script()
		if s and s.get_global_name() == "ViewModel": return n
	return null
func meshes(n: Node) -> Array: return n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else [])
func mat_all(n: Node, m: Material) -> void:
	for mi in meshes(n): (mi as MeshInstance3D).material_override = m
func shader(code: String) -> ShaderMaterial:
	var sh := Shader.new(); sh.code = code; var m := ShaderMaterial.new(); m.shader = sh; return m
var _soft: Texture2D
func glow_mat(c: Color) -> StandardMaterial3D:
	if _soft == null:
		var g := Gradient.new(); g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)]); var gt := GradientTexture2D.new(); gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); gt.width = 64; gt.height = 64; _soft = gt
	var m := StandardMaterial3D.new(); m.albedo_texture = _soft; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return m
const NEON := "shader_type spatial; render_mode cull_disabled; varying vec3 lp; void vertex(){ lp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * 4.0; }
void fragment(){ float s = fract(lp.z * 5.0 + lp.y * 2.0 - TIME * 1.4); float band = smoothstep(0.0, 0.08, s) * (1.0 - smoothstep(0.12, 0.2, s));
 ALBEDO = vec3(0.04, 0.05, 0.08); ROUGHNESS = 0.35; METALLIC = 0.6; EMISSION = mix(vec3(0.1, 0.9, 1.0), vec3(1.0, 0.2, 0.8), fract(lp.z * 1.3 + TIME * 0.2)) * (band * 3.0 + 0.08); }"
const HOLO := "shader_type spatial; varying vec3 lp; void vertex(){ lp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * 1.5; }
vec3 hue(float h){ return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0); }
void fragment(){ float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0); vec3 c = hue(lp.x * 3.0 + lp.y * 4.0 + lp.z * 2.0 + TIME * 0.15);
 ALBEDO = mix(vec3(0.75), c, 0.55); METALLIC = 0.9; ROUGHNESS = 0.18; EMISSION = c * (0.15 + f * 0.9); }"
const GLITTER := "shader_type spatial; varying vec3 lp; void vertex(){ lp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * 2.0; }
float h(vec3 p){ return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void fragment(){ vec3 cell = floor(lp * 90.0); float r = h(cell); float tw = step(0.965, r) * (0.5 + 0.5 * sin(TIME * 6.0 + r * 40.0));
 ALBEDO = vec3(0.55, 0.08, 0.12); METALLIC = 0.7; ROUGHNESS = 0.3; EMISSION = vec3(1.0, 0.9, 0.7) * tw * 4.0; }"

## vertices of a node's meshes in `space`'s frame
func verts_in(space: Node3D, n: Node) -> PackedVector3Array:
	var out := PackedVector3Array()
	var inv := space.global_transform.affine_inverse()
	for mi in meshes(n):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null: continue
		var t := inv * (mi as MeshInstance3D).global_transform
		for si in m.get_surface_count():
			for v in (m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array): out.append(t * v)
	return out

func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	C = root.get_node("Controls")
	WS = load("res://workshop_screen.gd")
	change_scene_to_file("res://Menu.tscn")
	for i in 40: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	C.reset(); C.view_fp = true; C.loadout[0] = "m4"
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var sc: Node = current_scene; var pl: Node3D = sc.player
	pl.global_position = Vector3(-3, 0.5, 4); pl.face(Vector3(8, 1.4, -14))
	for i in 40: await process_frame
	var vm: Node = vm_of(sc); var gun: Node3D = vm._gun
	var hud := ui_layer()

	# ================= 4 처치 카운터: a little screen on the receiver's left side, found from the gun's own vertices
	var vs := verts_in(gun, gun)
	var lo := Vector3(INF, INF, INF); var hi := -lo
	for v in vs: lo = lo.min(v); hi = hi.max(v)
	print("GUN aabb ", lo, " .. ", hi)
	var camp := gun.to_local(root.get_viewport().get_camera_3d().global_position)
	var sg := 1.0 if camp.z > 0.0 else -1.0                      # the side of the gun the camera sees
	var x0 := lerpf(lo.x, hi.x, 0.42); var y0 := lerpf(lo.y, hi.y, 0.58)
	var side := 0.0
	for v in vs:
		if absf(v.x - x0) < 0.09 and absf(v.y - y0) < 0.04: side = maxf(side, v.z * sg)
	print("SIDE ", sg, " z ", side, " at x ", x0, " y ", y0, " cam ", camp)
	var ctr := Node3D.new(); gun.add_child(ctr)
	ctr.position = Vector3(x0, y0, sg * (side + 0.003)); ctr.rotation_degrees.y = 0.0 if sg > 0 else 180.0
	var z0 := 0.0
	var back := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.078, 0.03, 0.004); back.mesh = bm
	var bk := StandardMaterial3D.new(); bk.albedo_color = Color(0.03, 0.03, 0.04); bk.roughness = 0.3; back.material_override = bk; ctr.add_child(back)
	var rim := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(0.084, 0.036, 0.003); rim.mesh = rm; rim.position.z = -0.001
	var rk := StandardMaterial3D.new(); rk.albedo_color = Color(0.35, 0.36, 0.38); rk.metallic = 0.8; rk.roughness = 0.35; rim.material_override = rk; ctr.add_child(rim)
	var lab := Label3D.new(); lab.text = "0127"; lab.font_size = 96; lab.pixel_size = 0.00028; lab.modulate = Color(1, 0.6, 0.15); lab.outline_size = 0
	lab.position.z = 0.0025; lab.shaded = false; lab.double_sided = false; ctr.add_child(lab)
	var plus := Label3D.new(); plus.text = "+1"; plus.font_size = 96; plus.pixel_size = 0.00028; plus.modulate = Color(1, 0.9, 0.4); plus.outline_size = 12; plus.outline_modulate = Color(0, 0, 0, 0.7)
	plus.position = Vector3(0.03, 0.03, 0.004); ctr.add_child(plus)
	var v4 := panel(hud, Vector2(1100, 120))
	L(v4, "처치 카운터", 20)
	L(v4, "총 옆면 작은 화면에 그 총으로 처치한 수가 떠요\n처치하는 순간 '+1' 이 반짝", 14, Color(0.7, 0.75, 0.8))
	for t in [["AR-9R", "127", true], ["권총", "41", true], ["대검", "—", false]]:
		var rr := row(v4); var a := L(rr, t[0], 16); a.custom_minimum_size = Vector2(90, 0)
		L(rr, (t[1] + " 처치") if t[2] else "카운터 없음", 16, Color(1, 0.6, 0.2) if t[2] else Color(0.5, 0.52, 0.55))
	var r8 := row(v4); B(r8, "이 총에 달기", true, 15, 130); L(r8, "200 코인", 15, Color(1, 0.85, 0.4))
	L(v4, "· 금장·마감과 같이 써요\n· 상대도 3인칭에서 숫자판을 볼 수 있어요", 13, Color(0.7, 0.75, 0.8))
	note(hud, Vector2(40, 588), "1인칭: 총 왼쪽 옆면의 '0127' 숫자판 (처치 순간 '+1')")
	await shot("04_counter")
	# a close look at the same gun: a camera beside it
	var cam0: Camera3D = root.get_viewport().get_camera_3d()
	var cc := Camera3D.new(); gun.add_child(cc); cc.fov = 30
	cc.position = Vector3(x0 + 0.05, y0 + 0.06, sg * (side + 0.3)); cc.look_at(gun.to_global(Vector3(x0, y0, sg * side)), gun.global_basis.y); cc.current = true
	for n in hud.get_children(): n.queue_free()
	note(hud, Vector2(40, 588), "같은 총을 옆에서 가까이 본 모습 (상점 미리보기에서 이렇게 보여줘요)")
	await shot("04b_counter_close")
	cc.queue_free(); cam0.current = true
	for n in hud.get_children(): n.queue_free()
	ctr.queue_free()

	# ================= 8 점프 궤적: seen from the side (how others see you), mid-jump over the lane wall
	C.view_fp = false
	for i in 20: await process_frame
	pl.global_position = Vector3(-3, 0.5, 6); pl.face(Vector3(-3, 1.0, -20))
	for i in 20: await process_frame
	pl.set_physics_process(false)
	var top := Vector3(-3, 2.0, 2.2)
	pl.global_position = top
	for i in 5: await process_frame
	var trail := Node3D.new(); current_scene.add_child(trail)
	var start := Vector3(-3, 0.55, 6.0)
	var N := 40
	for k in N + 1:
		var t := float(k) / N                                   # 0 = take-off, 1 = now
		var p := start.lerp(top + Vector3(0, 0.45, 0), t); p.y = lerpf(start.y, top.y + 0.45, t) + sin(t * PI) * 0.6 * (1.0 - t) 
		p.y = start.y + (top.y + 0.45 - start.y) * (1.0 - pow(1.0 - t, 2.0))
		var q := MeshInstance3D.new(); var qm := QuadMesh.new(); var sz := lerpf(0.08, 0.5, t); qm.size = Vector2(sz, sz); q.mesh = qm
		var col := Color(0.8, 0.4, 1.0).lerp(Color(0.35, 0.9, 1.0), t); col.a = lerpf(0.15, 0.95, t)
		q.material_override = glow_mat(col); q.position = p; trail.add_child(q)
		if k % 2 == 0 and k > 4:
			for j in 2:
				var sp := MeshInstance3D.new(); var sq := QuadMesh.new(); sq.size = Vector2(0.07, 0.07); sp.mesh = sq
				sp.material_override = glow_mat(Color(1, 1, 1, 0.9 * t)); sp.position = p + Vector3(randf_range(-0.3, 0.3), randf_range(-0.25, 0.25), randf_range(-0.2, 0.2)); trail.add_child(sp)
	var dust := Node3D.new(); trail.add_child(dust)                 # take-off puff
	for k in 7:
		var a := TAU * k / 7.0
		var d := MeshInstance3D.new(); var dq := QuadMesh.new(); dq.size = Vector2(0.35, 0.35); d.mesh = dq
		d.material_override = glow_mat(Color(0.75, 0.85, 1.0, 0.45)); d.position = start + Vector3(cos(a) * 0.35, -0.35, sin(a) * 0.35); dust.add_child(d)
	var side_cam := Camera3D.new(); side_cam.fov = 50; current_scene.add_child(side_cam)
	side_cam.global_position = Vector3(3.2, 2.0, 4.6); side_cam.look_at(Vector3(-3, 1.3, 4.0), Vector3.UP); side_cam.current = true
	var v8 := panel(hud, Vector2(1100, 120))
	L(v8, "점프 궤적", 20)
	L(v8, "뛰어오른 자리에서 지금 위치까지 빛 꼬리가 남아요\n0.6초 뒤 사라짐 · 달릴 땐 발밑에 짧게", 14, Color(0.7, 0.75, 0.8))
	var g8 := GridContainer.new(); g8.columns = 2; g8.add_theme_constant_override("h_separation", 8); g8.add_theme_constant_override("v_separation", 8); v8.add_child(g8)
	for t in [["별빛 꼬리", true], ["흙먼지", false], ["불꽃", false], ["무지개", false], ["번개", false], ["낙엽", false]]: B(g8, t[0], t[1], 14, 150, 50)
	var r8b := row(v8); L(r8b, "250 코인", 16, Color(1, 0.85, 0.4)); B(r8b, "구매", true, 16, 110)
	note(hud, Vector2(40, 588), "다른 사람이 옆에서 보는 모습: 바닥(먼지 퍼짐) → 공중(캐릭터)까지 이어진 꼬리\n내 화면(3인칭)에서는 뒤쪽 아래로 짧게 보여요")
	await shot("08_trail", 12)
	side_cam.queue_free(); trail.queue_free(); pl.set_physics_process(true)
	for n in hud.get_children(): n.queue_free()

	# ================= menus
	change_scene_to_file("res://Menu.tscn")
	for i in 50: await process_frame
	var m: Node = current_scene
	# ---- 10 세트: a real category in the shop with its own cards and preview
	var shop: Node = load("res://shop_screen.gd").new(); m.add_child(shop)
	for i in 10: await process_frame
	shop._cat = "skin"; shop._sel = Profile.equipped("skin"); shop._refresh()
	for i in 8: await process_frame
	var cats: VBoxContainer = shop._cats_box
	for b in cats.get_children():
		if b is Button: for k in ["normal", "hover", "pressed"]: (b as Button).add_theme_stylebox_override(k, shop._sb(shop.CARD, shop.LINE, 1))
	var sb0 := Button.new(); sb0.text = "세트  NEW"; sb0.alignment = HORIZONTAL_ALIGNMENT_LEFT; sb0.custom_minimum_size = Vector2(150, 56); sb0.add_theme_font_size_override("font_size", 19)
	for k in ["normal", "hover", "pressed"]: sb0.add_theme_stylebox_override(k, shop._sb(Color(0.118, 0.086, 0.051), shop.ACCENT, 2))
	cats.add_child(sb0); cats.move_child(sb0, 0)
	var grid: GridContainer = shop._grid
	for c in grid.get_children(): c.queue_free()
	for bd in [["네온 사이버", 6, "2,050", "1,430", Color(0.1, 0.9, 1), Color(1, 0.2, 0.8), true], ["사막 특수부대", 5, "1,600", "1,180", Color(0.85, 0.7, 0.45), Color(0.5, 0.4, 0.25), false], ["좀비 사냥꾼", 5, "1,800", "1,290", Color(0.5, 0.85, 0.3), Color(0.8, 0.2, 0.15), false], ["황금 수집가", 4, "2,400", "1,800", Color(1, 0.8, 0.3), Color(0.6, 0.45, 0.15), false]]:
		var card := PanelContainer.new(); var cs: StyleBoxFlat = shop._sb(Color(0.118, 0.086, 0.051) if bd[6] else shop.CARD, shop.ACCENT if bd[6] else shop.LINE, 2 if bd[6] else 1)
		card.add_theme_stylebox_override("panel", cs); card.custom_minimum_size = Vector2(196, 0); grid.add_child(card)
		var cv := VBoxContainer.new(); cv.add_theme_constant_override("separation", 4); card.add_child(cv)
		var band := Control.new(); band.custom_minimum_size = Vector2(176, 60); cv.add_child(band)
		var c1: Color = bd[4]; var c2: Color = bd[5]
		band.draw.connect(func() -> void:
			band.draw_rect(Rect2(Vector2.ZERO, band.size), c2.darkened(0.5))
			for i in 6: band.draw_rect(Rect2(Vector2(8 + i * 28, 10), Vector2(20, 40)), c1 if i % 2 == 0 else c2))
		var mg := MarginContainer.new(); for k in ["left", "right", "bottom"]: mg.add_theme_constant_override("margin_" + k, 10)
		cv.add_child(mg); var iv := VBoxContainer.new(); mg.add_child(iv)
		var tl := row(iv); L(tl, bd[0], 17); L(tl, "-30%", 14, Color(0.3, 1, 0.5))
		L(iv, "%d개 묶음" % bd[1], 13, Color(0.6, 0.63, 0.68))
		var pr := row(iv); var old := L(pr, "◆" + bd[2], 13, Color(0.5, 0.5, 0.52)); L(pr, "◆" + bd[3], 16, Color(1, 0.8, 0.3))
	shop._name.text = "세트 · 네온 사이버"
	shop._btn.text = "◆ 1,430  세트 구매"
	var rp: Control = shop._name.get_parent()
	var lp := PanelContainer.new(); var ls: StyleBoxFlat = shop._sb(Color(0.05, 0.06, 0.08, 0.92), shop.LINE, 1)
	ls.content_margin_left = 12; ls.content_margin_right = 12; ls.content_margin_top = 8; ls.content_margin_bottom = 8
	lp.add_theme_stylebox_override("panel", ls); shop.add_child(lp); lp.position = Vector2(286, 470)
	var lst := VBoxContainer.new(); lst.add_theme_constant_override("separation", 2); lp.add_child(lst)
	L(lst, "세트에 든 것 (6)", 15, Color(1, 0.8, 0.4))
	for t in [["캐릭터 스킨", "네온 요원"], ["총 마감", "흐르는 네온"], ["총 장식", "LED 큐브"], ["처치 이펙트", "전기 폭발"], ["점프 궤적", "번개"], ["폭탄 스킨", "네온 사이버 · 보유 중(값에서 빠짐)"]]:
		var rr := row(lst); var a := L(rr, t[0], 13, Color(0.6, 0.63, 0.68)); a.custom_minimum_size = Vector2(88, 0); L(rr, t[1], 13, Color(0.55, 0.9, 1) if not "보유" in t[1] else Color(0.5, 0.5, 0.52))
	for k in ["normal", "hover", "pressed"]: (shop._btn as Button).add_theme_stylebox_override(k, shop._sb(shop.ACCENT, shop.ACCENT, 2))
	(shop._btn as Button).add_theme_color_override("font_color", Color(0.08, 0.06, 0.04))
	var sold: Node3D = shop._soldier
	if sold:
		var pcs: Dictionary = sold.part_colors(); print("PARTS ", pcs.keys())
		var plan := {"R_Uniform": Color(0.09, 0.1, 0.14), "R_Gear": Color(0.14, 0.15, 0.2), "R_Gear2": Color(0.95, 0.2, 0.75), "R_Helmet": Color(0.1, 0.11, 0.15),
			"R_Boot": Color(0.12, 0.12, 0.16), "Team": Color(0.1, 0.9, 1.0), "R_Lens": Color(0.1, 0.9, 1.0), "R_Bandage": Color(0.95, 0.2, 0.75)}
		for k2 in plan: if pcs.has(k2): sold.repaint(k2, plan[k2])
	if sold and sold.get("_wmodel"): mat_all(sold._wmodel, shader(NEON))
	note(m, Vector2(630, 470), "새 칸 '세트'\n오른쪽: 세트를 입은 미리보기\n이미 가진 품목은 값에서 빠져요")
	await shot("10_bundle", 14)
	print("SHOP right panel children: ", rp.get_children().map(func(x): return x.get_class()))
	shop.queue_free()
	for c in m.get_children(): if c is PanelContainer: c.queue_free()

	# ---- 11 이펙트 편집기: the new rows inside the editor's own panels
	var hub: Node = WS.new(); m.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("effect", "")
	for i in 30: await process_frame
	var ed: Node = null
	for c in hub.get_children(): if c.has_method("_build") and c.get("_left") != null: ed = c
	var left: VBoxContainer = ed._left; var right: VBoxContainer = ed._right
	left.add_child(WS.label("궤적 모양  (새)", 16, Color(1, 0.7, 0.35)))
	var gl := GridContainer.new(); gl.columns = 4; gl.add_theme_constant_override("h_separation", 6); gl.add_theme_constant_override("v_separation", 6); left.add_child(gl)
	for t in [["직선", false], ["나선", true], ["번개", false], ["물결", false]]: B(gl, t[0], t[1], 14, 58, 44)
	left.add_child(WS.label("소리  (새)", 16, Color(1, 0.7, 0.35)))
	var gs := GridContainer.new(); gs.columns = 4; gs.add_theme_constant_override("h_separation", 6); gs.add_theme_constant_override("v_separation", 6); left.add_child(gs)
	for t in [["없음", false], ["반짝", true], ["펑", false], ["지직", false], ["휘익", false], ["딩", false], ["▶ 듣기", false]]: B(gs, t[0], t[1], 14, 58, 44)
	# right: a middle colour + the gradient bar, put right under the two palettes
	var mid_lbl: Label = WS.label("가운데 색  (새 · 처음 → 가운데 → 끝)", 14, Color(1, 0.7, 0.35))
	right.add_child(mid_lbl); right.move_child(mid_lbl, 4)
	var mrow := row(right); right.move_child(mrow, 5)
	for c2 in [Color(1, 0.9, 0.3), Color(1, 0.45, 0.1), Color(0.9, 0.2, 0.3), Color(0.5, 0.1, 0.6), Color(0.2, 0.6, 1), Color(1, 1, 1)]: swatch(mrow, c2, c2 == Color(1, 0.45, 0.1))
	var gtr := TextureRect.new(); var gt := GradientTexture1D.new(); var gg := Gradient.new()
	gg.colors = PackedColorArray([Color(0.25, 0.9, 0.85), Color(1, 0.45, 0.1), Color(0.6, 0.8, 1)]); gg.offsets = PackedFloat32Array([0, 0.5, 1]); gt.gradient = gg
	gtr.texture = gt; gtr.custom_minimum_size = Vector2(440, 14); gtr.stretch_mode = TextureRect.STRETCH_SCALE; right.add_child(gtr); right.move_child(gtr, 6)
	# shrink the palettes a little so everything still fits above 되돌리기
	right.add_theme_constant_override("separation", 3)
	# middle: preview buttons where the drag hint was
	var hint: Label = null
	for n in ed.find_children("*", "Label", true, false): if (n as Label).text.begins_with("↻"): hint = n
	if hint:
		var pv := hint.get_parent(); hint.visible = false
		var hb2 := HBoxContainer.new(); hb2.add_theme_constant_override("separation", 6); pv.add_child(hb2); hb2.position = hint.position + Vector2(0, -12)
		for t in [["캐릭터", true], ["적 위에서", false], ["1인칭", false]]: B(hb2, t[0], t[1], 14, 84, 42)
	note(m, Vector2(330, 4), "주황 글씨 = 새로 들어가는 칸 (왼쪽: 궤적 모양 · 소리 / 오른쪽: 가운데 색 + 색 띠 / 가운데 아래: 미리보기 위치)")
	await shot("11_fxeditor", 14)
	quit()
