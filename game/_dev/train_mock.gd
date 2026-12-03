extends SceneTree
## 훈련장 v2 시안 (primitive mock): bright grid facility. Zones:
##   south: lobby + armory wall (weapon stands)   centre: dummy arena (damage numbers)
##   north: shooting range hall (lanes 10/20/30/45 m, steel plates, rail target)
##   west: kill house (rooms, pop-up targets, civilian cards)   east: movement course + grenade pit
func _initialize() -> void:
	_run()

var w: Node3D
var grid_shader := Shader.new()

func _mat(base: Color, line := Color(0, 0, 0, 0.0)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = base; m.roughness = 0.9
	return m

func _box(c: Vector3, s: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s; mi.mesh = bm
	mi.material_override = m; mi.position = c; w.add_child(mi); return mi

func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.7; return m

func _text(t: String, p: Vector3, size := 64, col := Color(1, 1, 1), flat := false, yaw := 0.0) -> Label3D:
	var l := Label3D.new(); l.text = t; l.font_size = size; l.pixel_size = 0.01; l.modulate = col
	l.outline_size = 10; l.outline_modulate = Color(0, 0, 0, 0.6); l.position = p
	if flat: l.rotation_degrees = Vector3(-90, yaw, 0)
	else: l.rotation_degrees.y = yaw
	w.add_child(l); return l

func _target(p: Vector3, col := Color(0.92, 0.30, 0.24)) -> void:
	var m := _flat(col); var wm := _flat(Color(0.95, 0.95, 0.92))
	_box(p + Vector3(0, 0.45, 0), Vector3(0.08, 0.9, 0.08), _flat(Color(0.25, 0.25, 0.25)))
	_box(p + Vector3(0, 1.25, 0), Vector3(0.62, 0.9, 0.05), m)
	_box(p + Vector3(0, 1.25, 0.03), Vector3(0.28, 0.38, 0.02), wm)
	var hd := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.19; sm.height = 0.38; hd.mesh = sm
	hd.material_override = m; hd.position = p + Vector3(0, 1.92, 0); w.add_child(hd)

func _run() -> void:
	await process_frame
	grid_shader.code = """
shader_type spatial;
uniform vec4 base : source_color; uniform vec4 line : source_color;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float gl(float v, float w) { float f = abs(fract(v - 0.5) - 0.5); return 1.0 - smoothstep(w * 0.5, w, f); }
void fragment() {
	vec3 n = abs(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz));
	vec2 uv = n.y > 0.5 ? wp.xz : (n.x > 0.5 ? wp.zy : wp.xy);
	float g1 = max(gl(uv.x, 0.03), gl(uv.y, 0.03));
	float g5 = max(gl(uv.x / 5.0, 0.012), gl(uv.y / 5.0, 0.012));
	ALBEDO = mix(base.rgb, line.rgb, max(g1 * 0.5, g5));
	ROUGHNESS = 0.8;
}"""
	w = Node3D.new(); root.add_child(w)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-55, -30, 0); sun.shadow_enabled = true; sun.light_energy = 1.0; w.add_child(sun)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.62, 0.74, 0.88)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.92, 0.94, 1.0); e.ambient_light_energy = 0.45
	we.environment = e; w.add_child(we)
	var floor_m := _mat(Color(0.56, 0.58, 0.60), Color(0.42, 0.44, 0.47))
	var wall_m := _mat(Color(0.72, 0.73, 0.74), Color(0.55, 0.56, 0.58))
	var accent := _flat(Color(1.0, 0.50, 0.12))
	var dark := _flat(Color(0.20, 0.22, 0.25))
	var teal := _flat(Color(0.20, 0.62, 0.66))
	# ground 64 x 54, outer wall
	_box(Vector3(0, -0.5, 0), Vector3(64, 1, 54), floor_m)
	for wl in [[Vector3(0, 3, -27), Vector3(64, 6, 0.6)], [Vector3(0, 3, 27), Vector3(64, 6, 0.6)], [Vector3(-32, 3, 0), Vector3(0.6, 6, 54)], [Vector3(32, 3, 0), Vector3(0.6, 6, 54)]]:
		_box(wl[0], wl[1], wall_m)
	# 5 m floor grid lines
	var gl := _flat(Color(0.40, 0.42, 0.45))
	for gx in range(-30, 31, 5): _box(Vector3(gx, 0.012, 0), Vector3(0.06, 0.02, 54), gl)
	for gz in range(-25, 26, 5): _box(Vector3(0, 0.012, gz), Vector3(64, 0.02, 0.06), gl)
	# ---------------- south: lobby + armory wall
	_box(Vector3(0, 0.02, 20), Vector3(26, 0.04, 10), _flat(Color(0.30, 0.33, 0.37)))
	_box(Vector3(0, 2.5, 26.2), Vector3(26, 5, 1.0), _mat(Color(0.26, 0.29, 0.33), Color(0.36, 0.40, 0.45)))
	_box(Vector3(0, 4.3, 25.6), Vector3(26, 0.25, 0.2), accent)
	_text("ARMORY · 무기 선택", Vector3(0, 4.7, 25.5), 90, Color(1, 0.8, 0.5), false, 180)
	var guns := ["m4", "ak", "mp5", "shotgun", "sniper", "rpk", "pistol", "revolver", "knife"]
	var names := ["M4", "AK", "MP5", "산탄총", "저격총", "RPK", "권총", "리볼버", "대검"]
	for i in guns.size():
		var x := -10.0 + i * 2.5
		_box(Vector3(x, 0.55, 24.9), Vector3(1.6, 1.1, 1.0), dark)
		_box(Vector3(x, 1.12, 24.9), Vector3(1.6, 0.04, 1.0), teal)
		var gp := "res://assets/guns/%s.glb" % guns[i]
		if ResourceLoader.exists(gp):
			var g: Node3D = (load(gp) as PackedScene).instantiate(); w.add_child(g)
			g.position = Vector3(x, 1.6, 24.8); g.rotation_degrees = Vector3(0, 90, 12); g.scale = Vector3.ONE * 0.9
		_text(names[i], Vector3(x, 2.5, 24.6), 44, Color(1, 1, 1), false, 180)
	# ---------------- centre: dummy arena with damage numbers
	_box(Vector3(0, 0.03, 6), Vector3(18, 0.06, 10), _mat(Color(0.86, 0.72, 0.40), Color(0.70, 0.55, 0.28)))
	_text("더미 구역 · 피해량 확인", Vector3(0, 0.08, 10.5), 70, Color(0.2, 0.2, 0.2), true, 180)
	var looks := [["정지", 0], ["좌우 이동", 1], ["앉음", 2]]
	for i in 3:
		var s := Soldier.new(); w.add_child(s); s.setup(Color(0.55, 0.58, 0.62), Color(0.25, 0.27, 0.30))
		s.set_weapon("m4"); s.position = Vector3(-6 + i * 6, 0, 3); s.rotation_degrees.y = 180
		if i == 2: s.set_crouch(true)
		_text(looks[i][0], Vector3(-6 + i * 6, 3.3, 3), 48, Color(1, 1, 1))
		var hpbg := _box(Vector3(-6 + i * 6, 2.95, 3), Vector3(1.2, 0.12, 0.02), dark)
		_box(Vector3(-6 + i * 6 - 0.6 * [0.35, 0.0, 0.62][i], 2.95, 3.02), Vector3(1.2 * [0.65, 1.0, 0.38][i], 0.12, 0.02), _flat(Color(0.95, 0.30, 0.25)))
		for k in 3:
			var dmg: Array = [["-34", "-34"], ["-28"], ["-87 HEAD", "-34"]][i]
			if k < dmg.size():
				_text(dmg[k], Vector3(-5.4 + i * 6 + k * 0.4, 2.3 + k * 0.45, 3.2), 56, Color(1.0, 0.9, 0.3) if dmg[k].contains("HEAD") else Color(1, 1, 1))
	# ---------------- north: shooting range hall
	_box(Vector3(0, 0.02, -13), Vector3(30, 0.04, 26), _flat(Color(0.34, 0.36, 0.38)))
	_box(Vector3(0, 0.6, -0.4), Vector3(30, 1.2, 0.5), dark)                       # firing line bench
	_box(Vector3(0, 1.22, -0.4), Vector3(30, 0.05, 0.6), accent)
	_text("사격장 · SHOOTING RANGE", Vector3(0, 5.2, -26.4), 110, Color(1, 0.8, 0.5))
	for lane in 6:
		var x := -12.5 + lane * 5.0
		if lane > 0: _box(Vector3(x - 2.5, 0.75, -6), Vector3(0.15, 1.5, 10), wall_m)
		_text(str(lane + 1), Vector3(x, 0.06, -1.6), 90, Color(1, 0.55, 0.15), true, 180)
		for dz in [10, 20, 30]:
			_text("%dm" % dz, Vector3(x, 0.06, -dz - 0.5), 60, Color(1, 1, 1, 0.85), true, 180)
	for i in 6:
		var x := -12.5 + i * 5.0
		var d: float = [10.0, 20.0, 30.0, 20.0, 45.0, 30.0][i]
		_target(Vector3(x, 0, -d))
	for i in 4:                                              # steel plates far away
		_box(Vector3(-9 + i * 6, 1.2 + (i % 2) * 0.6, -25.6), Vector3(0.7, 0.7, 0.06), _flat(Color(0.85, 0.85, 0.82)))
	_box(Vector3(0, 2.4, -18), Vector3(30, 0.08, 0.08), dark)                   # moving target rail
	_box(Vector3(4, 1.6, -18), Vector3(0.6, 1.4, 0.08), _flat(Color(0.95, 0.35, 0.25)))
	_text("◀ 이동 표적 ▶", Vector3(4, 2.75, -18), 40, Color(1, 1, 1))
	# ---------------- west: kill house
	for r in [[Vector3(-23, 1.6, -14), Vector3(14, 3.2, 0.4)], [Vector3(-23, 1.6, 2), Vector3(14, 3.2, 0.4)], [Vector3(-16.2, 1.6, -11), Vector3(0.4, 3.2, 6)],
			[Vector3(-16.2, 1.6, -1), Vector3(0.4, 3.2, 6)], [Vector3(-23, 1.6, -6), Vector3(0.4, 3.2, 7)], [Vector3(-27, 1.6, -6), Vector3(8, 3.2, 0.4)]]:
		_box(r[0], r[1], _mat(Color(0.58, 0.52, 0.44), Color(0.46, 0.41, 0.35)))
	_text("킬하우스 · CQB", Vector3(-23, 4.0, 2.4), 80, Color(1, 0.8, 0.5), false, 0)
	_text("START ▶", Vector3(-17, 0.06, 4.5), 70, Color(0.3, 1.0, 0.5), true, 180)
	for p in [Vector3(-20, 0, -9), Vector3(-26, 0, -3), Vector3(-29, 0, -11)]:
		_target(p)
	_box(Vector3(-24, 1.0, -10), Vector3(0.5, 1.6, 0.05), _flat(Color(0.3, 0.75, 1.0)))
	_text("민간인 (쏘면 감점)", Vector3(-24, 2.1, -10), 34, Color(0.5, 0.85, 1.0))
	# ---------------- east: movement course + grenade pit
	var steps := [[Vector3(18, 0.55, 4), 1.1], [Vector3(20.5, 1.1, 4), 2.2], [Vector3(23, 1.65, 4), 3.3], [Vector3(25.5, 1.65, 1), 3.3], [Vector3(25.5, 2.2, -2), 4.4]]
	for st in steps:
		_box(Vector3(st[0].x, st[1] * 0.5, st[0].z), Vector3(2.0, st[1], 2.0), wall_m)
		_box(Vector3(st[0].x, st[1] + 0.03, st[0].z), Vector3(2.04, 0.06, 2.04), accent)
	_box(Vector3(25.5, 4.4, -7), Vector3(2.0, 0.3, 6), teal)                         # high walkway
	_text("이동 코스 · 기록 0:14.2", Vector3(22, 6.0, -3), 70, Color(1, 0.8, 0.5), false, 0)
	_box(Vector3(22, 0.02, -18), Vector3(14, 0.04, 12), _flat(Color(0.55, 0.47, 0.36)))
	for r in [2.0, 4.0, 6.0]:
		var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = r - 0.12; tm.outer_radius = r
		ring.mesh = tm; ring.material_override = _flat(Color(1, 1, 1)); ring.position = Vector3(22, 0.05, -19); ring.scale = Vector3(1, 0.1, 1); w.add_child(ring)
	_text("수류탄 연습장", Vector3(22, 0.08, -12.6), 70, Color(1, 1, 1), true, 180)
	# ---------------- stats board in the lobby
	_box(Vector3(-11, 2.2, 15.2), Vector3(6, 3.2, 0.2), dark)
	_text("오늘의 기록\n명중률 64%\n헤드샷 12\n평균 처치 시간 0.42초", Vector3(-11, 2.3, 15.05), 44, Color(0.85, 0.95, 1.0), false, 180)
	# ---------------- cameras
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 55
	var shots := [[Vector3(0, 40, 30), Vector3(0, 0, 0), "over"], [Vector3(-2.5, 1.9, 1.6), Vector3(-1, 1.1, -22), "range"],
		[Vector3(0, 2.4, 13), Vector3(0, 1.6, 26), "armory"], [Vector3(2.5, 2.2, 11), Vector3(0, 1.6, 3), "dummies"],
		[Vector3(11, 3.2, 12), Vector3(22, 1.8, 0), "course"], [Vector3(-14, 2.0, 7), Vector3(-24, 1.4, -8), "killhouse"]]
	for i in 30: await process_frame
	for sh in shots:
		cam.position = sh[0]; cam.look_at(sh[1], Vector3.UP)
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/tm_%s.png" % sh[2])
	quit()
