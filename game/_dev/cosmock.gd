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
	root.get_viewport().get_texture().get_image().save_png("/tmp/cm/%s.png" % n)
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

func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	C = root.get_node("Controls")
	WS = load("res://workshop_screen.gd")
	change_scene_to_file("res://Menu.tscn")
	for i in 40: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()

	# =========================================================== in a match: training ground
	C.reset(); C.view_fp = true; C.loadout[0] = "m4"
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var sc: Node = current_scene; var pl: Node3D = sc.player
	pl.global_position = Vector3(-3, 0.5, 4); pl.face(Vector3(-3, 1.4, -20))
	for i in 40: await process_frame
	var vm: Node = vm_of(sc)
	var gun: Node3D = vm._gun
	var hud := ui_layer()

	# ---- 1 조준점
	for n in sc.find_children("*", "", true, false):
		if n.get_script() and n.get_script().get_global_name() == "CrossHair": (n as CanvasItem).visible = false; n.set_process(false)
	var ch := Control.new(); ch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ch.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(ch)
	ch.draw.connect(func() -> void:
		var c := ch.size * 0.5; var col := Color(0.3, 1.0, 0.45)
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
			ch.draw_line(c + d * 7.0, c + d * 19.0, Color(0, 0, 0, 0.8), 5.0); ch.draw_line(c + d * 7.0, c + d * 19.0, col, 2.5)
		ch.draw_circle(c, 3.0, Color(0, 0, 0, 0.8)); ch.draw_circle(c, 2.0, col))
	var v1 := panel(hud, Vector2(1290, 130))
	L(v1, "조준점 꾸미기 (설정 · 조작)", 20)
	var r1 := row(v1); L(r1, "모양", 15, Color(0.7, 0.75, 0.8)).custom_minimum_size = Vector2(60, 0)
	for t in [["십자", false], ["T자", true], ["점", false], ["원", false], ["원+점", false]]: B(r1, t[0], t[1], 15, 76)
	var r2 := row(v1); L(r2, "색", 15, Color(0.7, 0.75, 0.8)).custom_minimum_size = Vector2(60, 0)
	for c2 in [Color(1, 0.7, 0.35), Color(0.3, 1, 0.45), Color(0.2, 0.9, 1), Color(1, 0.3, 0.6), Color(1, 1, 1), Color(1, 0.95, 0.3)]: swatch(r2, c2, c2 == Color(0.3, 1, 0.45))
	for kv in [["길이", "12"], ["두께", "2.5"], ["간격", "7"], ["테두리", "켬"]]:
		var rr := row(v1); L(rr, kv[0], 15, Color(0.7, 0.75, 0.8)).custom_minimum_size = Vector2(60, 0)
		B(rr, "-", false, 18, 44); var vl := L(rr, kv[1], 17); vl.custom_minimum_size = Vector2(56, 0); vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; B(rr, "+", false, 18, 44)
	var r3 := row(v1); L(r3, "쏠 때 벌어짐", 15, Color(0.7, 0.75, 0.8)); B(r3, "켬", true, 15, 60); B(r3, "끔", false, 15, 60)
	var r4 := row(v1); B(r4, "코드 복사", false, 15, 120); B(r4, "코드 붙여넣기", false, 15, 150)
	L(v1, "CH-T3K7Q2", 15, Color(1, 0.85, 0.5))
	note(hud, Vector2(40, 588), "가운데: 지금 고른 조준점 (초록 T자 + 점)\n친구 조준점은 코드 한 줄로 그대로 가져와요")
	await shot("01_crosshair")
	for n in hud.get_children(): n.queue_free()
	ch = null

	# ---- 2 총 장식 (키링)
	var charm := Node3D.new(); gun.add_child(charm)
	var L0: float = vm._len
	charm.position = Vector3(-0.036, -0.012, -L0 * 0.42); charm.scale = Vector3.ONE * 1.15
	var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.004; tm.outer_radius = 0.008; ring.mesh = tm; ring.rotation_degrees.z = 90; charm.add_child(ring)
	var metal := StandardMaterial3D.new(); metal.albedo_color = Color(0.8, 0.8, 0.82); metal.metallic = 1.0; metal.roughness = 0.25
	ring.material_override = metal
	for k in 3:
		var lk := MeshInstance3D.new(); var t2 := TorusMesh.new(); t2.inner_radius = 0.003; t2.outer_radius = 0.0055; lk.mesh = t2; lk.material_override = metal
		lk.position = Vector3(0.002 * k, -0.011 - k * 0.009, 0); lk.rotation_degrees = Vector3(0, 90 * (k % 2), 90); charm.add_child(lk)
	var pend := Node3D.new(); pend.position = Vector3(0.006, -0.052, 0.0); pend.rotation_degrees = Vector3(0, 20, 12); charm.add_child(pend)
	var body := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.016; sm.height = 0.034; body.mesh = sm; pend.add_child(body)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.95, 0.55, 0.12); gm.roughness = 0.4; body.material_override = gm
	var cap := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 0.006; cy.bottom_radius = 0.007; cy.height = 0.012; cap.mesh = cy; cap.position.y = 0.019; cap.material_override = metal; pend.add_child(cap)
	var eye_m := StandardMaterial3D.new(); eye_m.albedo_color = Color(0.08, 0.08, 0.1)
	for ex in [-0.006, 0.006]:
		var e := MeshInstance3D.new(); var es := SphereMesh.new(); es.radius = 0.0028; es.height = 0.0056; e.mesh = es; e.material_override = eye_m; e.position = Vector3(ex, 0.002, 0.0145); pend.add_child(e)
	var v2 := panel(hud, Vector2(1330, 120))
	L(v2, "총 장식 · 미니 수류탄 군", 20)
	L(v2, "총 옆에 달려서 움직이면 달랑거려요", 14, Color(0.7, 0.75, 0.8))
	var g2 := GridContainer.new(); g2.columns = 3; g2.add_theme_constant_override("h_separation", 8); g2.add_theme_constant_override("v_separation", 8); v2.add_child(g2)
	for t in [["미니 수류탄 군", true], ["작은 헬멧", false], ["황금 탄피", false], ["별 배지", false], ["좀비 손가락", false], ["주사위", false]]: B(g2, t[0], t[1], 14, 150, 56)
	var r5 := row(v2); L(r5, "300 코인", 18, Color(1, 0.85, 0.4)); B(r5, "구매", true, 16, 110)
	note(hud, Vector2(40, 588), "1인칭: 총 왼쪽 아래에 달린 주황 장식 (실제 모델을 총에 붙여서 찍은 화면)\n3인칭에서도 같은 자리에 보여요")
	await shot("02_charm")
	for n in hud.get_children(): n.queue_free()
	charm.queue_free()

	# ---- 3 움직이는 마감 (3 variants, cropped side by side afterwards)
	var i3 := 0
	for code in [NEON, HOLO, GLITTER]:
		mat_all(gun, shader(code))
		for k in 20: await process_frame
		await shot("03_finish_%d" % i3); i3 += 1
	mat_all(gun, null)

	# ---- 4 처치 카운터
	var ctr := Node3D.new(); gun.add_child(ctr); ctr.position = Vector3(-0.034, 0.016, -L0 * 0.02); ctr.rotation_degrees.y = -90
	var back := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.07, 0.024, 0.004); back.mesh = bm
	var bk := StandardMaterial3D.new(); bk.albedo_color = Color(0.05, 0.05, 0.06); back.material_override = bk; ctr.add_child(back)
	var lab := Label3D.new(); lab.text = "0127"; lab.font_size = 64; lab.pixel_size = 0.0004; lab.modulate = Color(1, 0.55, 0.15); lab.outline_size = 0
	lab.position.z = 0.0025; lab.no_depth_test = false; lab.shaded = false; ctr.add_child(lab)
	pl.face(Vector3(8, 1.4, -14))
	var v4 := panel(hud, Vector2(1330, 140))
	L(v4, "처치 카운터 (총마다)", 20)
	L(v4, "그 총으로 처치하면 숫자가 올라가요\n총 마감·장식과 같이 쓸 수 있어요", 14, Color(0.7, 0.75, 0.8))
	var r6 := row(v4); L(r6, "AR-9R", 16); L(r6, "127 처치", 16, Color(1, 0.6, 0.2))
	var r7 := row(v4); L(r7, "권총", 16); L(r7, "41 처치", 16, Color(1, 0.6, 0.2))
	var r8 := row(v4); B(r8, "카운터 켜기", true, 15, 130); L(r8, "200 코인 / 총 1자루", 15, Color(1, 0.85, 0.4))
	note(hud, Vector2(40, 588), "총 옆면의 주황 숫자판 '0127'")
	await shot("04_counter")
	for n in hud.get_children(): n.queue_free()
	ctr.queue_free()

	# ---- 9 칼 / 수류탄 마감 (gold knife in first person)
	pl._equip(2, true)
	for i in 50: await process_frame
	var gold := StandardMaterial3D.new(); gold.albedo_color = Color(0.95, 0.74, 0.28); gold.metallic = 1.0; gold.roughness = 0.22
	mat_all(vm._gun, gold)
	var v9 := panel(hud, Vector2(1330, 140))
	L(v9, "근접 무기 · 수류탄 마감", 20)
	var r9 := row(v9); for t in [["대검", true], ["수류탄", false]]: B(r9, t[0], t[1], 15, 100)
	var g9 := GridContainer.new(); g9.columns = 3; g9.add_theme_constant_override("h_separation", 8); g9.add_theme_constant_override("v_separation", 8); v9.add_child(g9)
	for t in [["황금", true], ["다마스커스", false], ["네온", false], ["사막 위장", false], ["얼음", false], ["용암", false]]: B(g9, t[0], t[1], 14, 120, 52)
	note(hud, Vector2(40, 588), "1인칭 대검에 황금 마감 · 수류탄은 던질 때와 손에 들 때 보여요\n총 마감과 같은 방식이라 지금 총 마감들을 그대로 쓸 수도 있어요")
	await shot("09_melee")
	for n in hud.get_children(): n.queue_free()
	pl._equip(0, true); for i in 40: await process_frame

	# =========================================================== third person
	C.view_fp = false
	for i in 30: await process_frame
	# ---- 5 스프레이: a decal where the camera looks
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	var vp2 := SubViewport.new(); vp2.size = Vector2i(256, 256); vp2.transparent_bg = true; vp2.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp2)
	var art := Control.new(); art.size = Vector2(256, 256); vp2.add_child(art)
	art.draw.connect(func() -> void:
		art.draw_circle(Vector2(128, 120), 96, Color(1, 0.55, 0.12, 0.92))
		art.draw_circle(Vector2(128, 120), 80, Color(0.1, 0.1, 0.12, 0.92))
		art.draw_colored_polygon(PackedVector2Array([Vector2(60, 110), Vector2(196, 110), Vector2(184, 70), Vector2(128, 48), Vector2(72, 70)]), Color(0.42, 0.5, 0.3))
		art.draw_rect(Rect2(76, 112, 104, 50), Color(1, 0.85, 0.65))
		art.draw_circle(Vector2(108, 134), 8, Color(0.1, 0.1, 0.1)); art.draw_circle(Vector2(148, 134), 8, Color(0.1, 0.1, 0.1))
		art.draw_string(ThemeDB.fallback_font, Vector2(64, 236), "GG!", HORIZONTAL_ALIGNMENT_CENTER, 128, 54, Color(1, 0.9, 0.3)))
	for i in 4: await process_frame
	var tex := ImageTexture.create_from_image(vp2.get_texture().get_image())
	pl.global_position = Vector3(-3, 0.5, 4); pl.face(Vector3(-3, 1.0, -20))
	for i in 20: await process_frame
	var from := pl.global_position + Vector3(0, 0.9, 0); var to := from + Vector3(0, -0.05, -30)
	var hit := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF, [pl.get_rid()]))
	var v5 := panel(hud, Vector2(1360, 140))
	L(v5, "스프레이", 20)
	L(v5, "스프레이 버튼 → 보고 있는 벽에 찍혀요\n(한 판에 3번 · 30초 뒤 사라짐)", 14, Color(0.7, 0.75, 0.8))
	var g5 := GridContainer.new(); g5.columns = 3; g5.add_theme_constant_override("h_separation", 8); g5.add_theme_constant_override("v_separation", 8); v5.add_child(g5)
	for t in [["GG 헬멧", true], ["엄지 척", false], ["좀비 조심", false], ["하트", false], ["별", false], ["+ 내가 그리기", false]]: B(g5, t[0], t[1], 14, 120, 52)
	if not hit.is_empty():
		var n0: Vector3 = hit["normal"]
		var dc := MeshInstance3D.new(); var qm0 := QuadMesh.new(); qm0.size = Vector2(1.7, 1.7); dc.mesh = qm0      # (a flat sticker: the phone renderer has no decals)
		var dm := StandardMaterial3D.new(); dm.albedo_texture = tex; dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; dm.roughness = 1.0; dc.material_override = dm
		current_scene.add_child(dc)
		dc.global_position = (hit["position"] as Vector3) + n0 * 0.01 + Vector3(-2.2, -0.05, 0)
		dc.look_at(dc.global_position - n0, Vector3.UP); dm.cull_mode = BaseMaterial3D.CULL_DISABLED
		print("SPRAY on ", hit["collider"], " at ", hit["position"], " n ", n0)
	else: print("SPRAY: no wall ahead")
	var sb: Button = WS.button("스프레이", true, 18); sb.size = Vector2(110, 110); sb.position = Vector2(1060, 470); hud.add_child(sb)
	note(hud, Vector2(40, 588), "새 버튼 '스프레이' (점프·앉기 근처) · 그림은 제작 탭에서 직접 그릴 수도 있어요")
	await shot("05_spray")
	for n in hud.get_children(): n.queue_free()

	# ---- 8 점프 궤적
	pl.global_position = Vector3(-3, 0.5, 4); pl.face(Vector3(-3, 1.0, -20))
	for i in 15: await process_frame
	pl.set_physics_process(false)
	pl.global_position = Vector3(-3, 1.4, 4)
	for i in 4: await process_frame
	var trail := Node3D.new(); current_scene.add_child(trail)
	var fwd := -pl.global_basis.z
	for k in 26:
		var t := k / 25.0
		var rt := fwd.cross(Vector3.UP).normalized()
		var p := pl.global_position + Vector3(0, 0.6, 0) - fwd * (t * 2.6) - rt * (t * 2.4) + Vector3(0, -1.3 * t * t, 0)
		var q := MeshInstance3D.new(); var qm := QuadMesh.new(); var s := lerpf(0.42, 0.08, t); qm.size = Vector2(s, s); q.mesh = qm
		var col := Color(0.35, 0.85, 1.0).lerp(Color(0.8, 0.4, 1.0), t); col.a = lerpf(0.9, 0.1, t)
		q.material_override = glow_mat(col); q.position = p; trail.add_child(q)
		if k % 3 == 0:
			var sp := MeshInstance3D.new(); var sq := QuadMesh.new(); sq.size = Vector2(0.09, 0.09); sp.mesh = sq; sp.material_override = glow_mat(Color(1, 1, 1, 0.9 - t * 0.6))
			sp.position = p + Vector3(randf_range(-0.25, 0.25), randf_range(-0.2, 0.2), randf_range(-0.25, 0.25)); trail.add_child(sp)
	var v8 := panel(hud, Vector2(1360, 140))
	L(v8, "점프 · 달리기 궤적", 20)
	L(v8, "점프하거나 높은 곳에서 떨어질 때 뒤에 남아요", 14, Color(0.7, 0.75, 0.8))
	var g8 := GridContainer.new(); g8.columns = 2; g8.add_theme_constant_override("h_separation", 8); g8.add_theme_constant_override("v_separation", 8); v8.add_child(g8)
	for t in [["별빛 꼬리", true], ["흙먼지", false], ["불꽃", false], ["무지개", false], ["번개", false], ["낙엽", false]]: B(g8, t[0], t[1], 14, 150, 52)
	note(hud, Vector2(40, 588), "공중에 뜬 캐릭터 뒤의 하늘색 → 보라 빛줄기")
	await shot("08_trail")
	for n in hud.get_children(): n.queue_free()
	trail.queue_free(); pl.set_physics_process(true)

	# =========================================================== menus
	change_scene_to_file("res://Menu.tscn")
	for i in 50: await process_frame
	var m: Node = current_scene
	# ---- 6 처치 효과음 (in the shop's kill effect page)
	var shop: Node = load("res://shop_screen.gd").new(); m.add_child(shop)
	for i in 10: await process_frame
	shop._cat = "killfx"; shop._refresh()
	for i in 6: await process_frame
	var hud2 := CanvasLayer.new(); hud2.layer = 60; m.add_child(hud2)
	var v6 := panel(hud2, Vector2(560, 150))
	L(v6, "처치 효과음 (새 칸)", 22)
	L(v6, "처치하는 순간 나는 소리 · ▶ 로 미리 듣기", 14, Color(0.7, 0.75, 0.8))
	for t in [["기본 '틱'", "보유", true], ["유리 종", "150", false], ["8비트 코인", "150", false], ["북 두 번", "200", false], ["레이저 '퓽'", "200", false], ["좀비 신음", "250", false]]:
		var rr := row(v6); B(rr, "▶", false, 16, 50)
		var nl := L(rr, t[0], 18); nl.custom_minimum_size = Vector2(220, 0)
		L(rr, t[1] + ("" if t[1] == "보유" else " 코인"), 16, Color(1, 0.85, 0.4)).custom_minimum_size = Vector2(110, 0)
		B(rr, "장착됨" if t[2] else "장착", t[2], 15, 90)
	note(hud2, Vector2(560, 588), "처치 이펙트(눈)와 효과음(귀)을 따로 고를 수 있어요 · 효과음은 게임 안에서 만든 소리라 용량 거의 없음")
	await shot("06_killsound")
	hud2.queue_free()
	# ---- 10 세트 묶음
	shop._cat = "today"; shop._refresh()
	for i in 6: await process_frame
	hud2 = CanvasLayer.new(); hud2.layer = 60; m.add_child(hud2)
	var v10 := panel(hud2, Vector2(520, 120))
	var hb := row(v10); L(hb, "세트 · 네온 사이버", 24); L(hb, "  -30%", 22, Color(0.3, 1, 0.5))
	L(v10, "따로 사면 2,050 → 세트 1,430 코인 · 이미 가진 건 빼고 계산", 14, Color(0.7, 0.75, 0.8))
	var g10 := GridContainer.new(); g10.columns = 3; g10.add_theme_constant_override("h_separation", 10); g10.add_theme_constant_override("v_separation", 10); v10.add_child(g10)
	for t in [["캐릭터 색", "네온 요원", Color(0.1, 0.9, 1)], ["총 마감", "흐르는 네온", Color(1, 0.2, 0.8)], ["총 장식", "LED 큐브", Color(0.2, 1, 0.6)], ["처치 이펙트", "전기 폭발", Color(0.5, 0.7, 1)], ["궤적", "번개", Color(1, 0.95, 0.4)], ["폭탄", "네온 사이버", Color(0.1, 0.9, 1)]]:
		var card := PanelContainer.new(); var cs: StyleBoxFlat = WS.sb(Color(0.1, 0.11, 0.14), t[2], 2, 10); cs.content_margin_left = 12; cs.content_margin_top = 8; cs.content_margin_bottom = 8; cs.content_margin_right = 12
		card.add_theme_stylebox_override("panel", cs); card.custom_minimum_size = Vector2(200, 90); g10.add_child(card)
		var cv := VBoxContainer.new(); card.add_child(cv); L(cv, t[0], 13, Color(0.7, 0.75, 0.8)); L(cv, t[1], 18, t[2])
	var rb := row(v10); B(rb, "세트 구매 · 1,430", true, 18, 260, 52); B(rb, "하나씩 보기", false, 16, 160, 52)
	note(hud2, Vector2(520, 588), "'오늘의 상점' 맨 위에 세트 카드 · 주마다 바뀜")
	await shot("10_bundle")
	hud2.queue_free(); shop.queue_free()
	# ---- 11 이펙트 편집기 보강
	var hub: Node = WS.new(); m.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("effect", "")
	for i in 30: await process_frame
	hud2 = CanvasLayer.new(); hud2.layer = 60; m.add_child(hud2)
	var v11 := panel(hud2, Vector2(470, 110))
	L(v11, "이펙트 편집기에 새로 들어갈 칸", 20)
	var a1 := row(v11); L(a1, "색 3단", 15, Color(0.7, 0.75, 0.8)).custom_minimum_size = Vector2(90, 0)
	swatch(a1, Color(1, 0.9, 0.3), true); L(a1, "→", 18); swatch(a1, Color(1, 0.4, 0.1)); L(a1, "→", 18); swatch(a1, Color(0.5, 0.1, 0.6))
	var grad := ColorRect.new(); grad.custom_minimum_size = Vector2(150, 16); a1.add_child(grad)
	var gt := GradientTexture1D.new(); var gg := Gradient.new(); gg.colors = PackedColorArray([Color(1, 0.9, 0.3), Color(1, 0.4, 0.1), Color(0.5, 0.1, 0.6)]); gg.offsets = PackedFloat32Array([0, 0.5, 1]); gt.gradient = gg
	var gtr := TextureRect.new(); gtr.texture = gt; gtr.custom_minimum_size = Vector2(150, 16); gtr.stretch_mode = TextureRect.STRETCH_SCALE; a1.remove_child(grad); a1.add_child(gtr)
	var a2 := row(v11); L(a2, "소리", 15, Color(0.7, 0.75, 0.8)).custom_minimum_size = Vector2(90, 0)
	for t in [["없음", false], ["반짝", true], ["펑", false], ["지직", false], ["휘익", false]]: B(a2, t[0], t[1], 14, 70)
	var a3 := row(v11); L(a3, "궤적 모양", 15, Color(0.7, 0.75, 0.8)).custom_minimum_size = Vector2(90, 0)
	for t in [["직선", false], ["나선", true], ["번개", false], ["물결", false]]: B(a3, t[0], t[1], 14, 70)
	var a4 := row(v11); L(a4, "미리보기", 15, Color(0.7, 0.75, 0.8)).custom_minimum_size = Vector2(90, 0)
	for t in [["캐릭터", true], ["적 위에서", false], ["1인칭", false]]: B(a4, t[0], t[1], 14, 100)
	note(hud2, Vector2(470, 588), "뒤: 지금 이펙트 편집기 · 위 상자: 추가될 칸들")
	await shot("11_fxeditor")
	hud2.queue_free(); hub.queue_free()

	# ---- 7 승리 포즈: a result card over a staged soldier
	var svc := SubViewportContainer.new(); svc.stretch = true; svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var lay := CanvasLayer.new(); lay.layer = 70; m.add_child(lay); lay.add_child(svc)
	var vp := SubViewport.new(); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; svc.add_child(vp)
	var w := Node3D.new(); vp.add_child(w)
	var MB = load("res://map_builder.gd"); MB.backdrop = true; MB.build("quarter", w); MB.backdrop = false
	var S = load("res://soldier.gd")
	var spots := [Vector3(0, 0, 0), Vector3(0.7, 0, -1.4), Vector3(0.7, 0, 1.4)]
	var base: Vector3 = load("res://menu.gd").BD_SOLDIER
	for k in 3:
		var s = S.new(); w.add_child(s); s.cosmetic = true; s.setup(Color(0.95, 0.62, 0.24) if k == 0 else Color(0.45, 0.5, 0.55), Color(0, 0, 0, 0))
		s.position = base + spots[k]; s.rotation_degrees.y = 90.0 + (0 if k == 0 else (-20 if k == 1 else 20))
		s.set_weapon("m4" if k != 0 else "grenade" if false else "m4"); s.drive(0.0, k != 0)
		if k == 0: s.windup(true)
	var cam2 := Camera3D.new(); cam2.fov = 38; w.add_child(cam2); cam2.current = true
	cam2.position = base + Vector3(-5.6, 1.4, 0.0); cam2.look_at(base + Vector3(0, 0.95, 0.0), Vector3.UP)
	var conf := CPUParticles2D.new(); conf.position = Vector2(780, -20); conf.amount = 160; conf.lifetime = 3.0; conf.preprocess = 2.0; conf.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE; conf.emission_rect_extents = Vector2(800, 10)
	conf.gravity = Vector2(0, 240); conf.initial_velocity_min = 40; conf.initial_velocity_max = 120; conf.scale_amount_min = 6; conf.scale_amount_max = 11; conf.angular_velocity_min = -200; conf.angular_velocity_max = 200
	var cr := Gradient.new(); cr.colors = PackedColorArray([Color(1, 0.8, 0.2), Color(1, 0.4, 0.5), Color(0.3, 0.8, 1), Color(0.5, 1, 0.5)]); cr.offsets = PackedFloat32Array([0, 0.33, 0.66, 1]); conf.color_initial_ramp = cr
	lay.add_child(conf)
	var v7 := panel(lay, Vector2(40, 40))
	L(v7, "1위  ·  나", 34, Color(1, 0.8, 0.3)); L(v7, "처치 21 · 데스 6 · 정확도 38%", 16, Color(0.8, 0.85, 0.9))
	var v7b := panel(lay, Vector2(1220, 120), false)
	L(v7b, "승리 포즈 고르기", 18)
	for t in [["주먹 번쩍", true], ["총 어깨에 메기", false], ["거수경례", false], ["춤 (두 박자)", false]]: B(v7b, t[0], t[1], 15, 230, 48)
	note(lay, Vector2(40, 588), "결과 화면: 1등 캐릭터가 가운데서 포즈 (지금 그림은 수류탄 던지기 준비 자세를 빌려 쓴 것)\n실제로는 동작을 새로 만들어야 해서 가장 큰 작업이에요")
	await shot("07_victory", 30)
	quit()
