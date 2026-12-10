extends Node3D
## 미니게임 · 점프맵 "구름 계단" (original course). Structure taken from how obby / KZ climb maps
## are built: a safe start pad + timer, five stages that each teach one thing before testing it,
## a green checkpoint after every stage (falling = back to the last checkpoint, never further),
## colour-coded blocks (orange normal / teal narrow / purple moving / blue bounce / yellow
## crumbling / gold finish), rest pads between hard parts, and the next goal always in sight.
## Player jump: 8 m/s up, 20 m/s² -> 1.6 m high, ~4 m far at full speed; gaps here are 1–2.5 m.

const KILL_Y := -9.0
const BOUNCE_V := 14.0
const STAGES := ["기초 점프", "좁은 길", "움직이는 발판", "사라지는 발판", "정상 탑"]
const COL := {"start": Color("e9e4d8"), "s1": Color("ff9a3c"), "s2": Color("3cc6c0"), "move": Color("9b6cf0"),
	"bounce": Color("3a8dff"), "crumb": Color("ffd23c"), "cp": Color("2fbf5b"), "s5": Color("f4efe6"), "gold": Color("ffc83a")}

var player: PlayerBody
var cam: Camera3D
var _cp := 0                       # last checkpoint reached (0 = start)
var _cps: Array = []               # [centre Vector3 (top), half size Vector2, name]
var _movers: Array = []            # [body, a, b, period, phase]
var _bounce: Array = []            # [centre top, half size]
var _crumbs: Array = []            # [body, mesh, state, t]
var _goal := Vector3.ZERO
var _t := -1.0                     # run time (-1 = not started)
var _falls := 0
var _done := false
var _hud: Label
var _sub: Label
var _toast: Label
var _toast_t := 0.0
var _time := 0.0
var _touch: TouchInput

var _custom := ""                  # a course made in 제작 · 맵 (시작 · 체크포인트 · 골 pads), or "" = 구름 계단
var _reached := {}                 # custom: checkpoints already reached (index -> true)
var _ground_fall := false          # custom: the course is up in the air -> touching the ground counts as a fall
var _start_r := 4.0
var _tower := false                # 점프맵 2 「시계탑」: built from the 제작 pieces, played like a made course, paid like a built-in one
var _kill_y := KILL_Y
var _kill_cd := 0.0

func _ready() -> void:
	var d := MapCustom.def_of(Controls.sel_map)
	if not d.is_empty() and MapCustom.modes(d).get("jump", false):
		_custom = Controls.sel_map
		MapBuilder.build(_custom, self)
		_from_pieces()
	elif Controls.sel_map == "jump2":
		_tower = true
		JumpPiece.reset()
		_env2()
		_course2()
		_from_pieces()
		_kill_y = -2.0
	else:
		Controls.sel_map = "jump1"
		_env()
		_course()
	player = PlayerBody.new()
	player.position = (_cps[0][0] as Vector3) + Vector3(0, 1.0, 0) if (_custom != "" or _tower) else Vector3(0, 1.0, 2.0)
	add_child(player)
	cam = Camera3D.new(); cam.fov = 65.0; cam.current = true
	add_child(cam)
	_build_hud()
	Pause.arm()
	await get_tree().physics_frame
	await get_tree().physics_frame
	if player.has_method("_equip"): player._equip(2, true)     # knife out: hands free, full speed

# ---------------------------------------------------------------- world
func _env() -> void:
	var we := WorldEnvironment.new(); var e := Environment.new()
	var sky := Sky.new(); var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("4f8fe0"); sm.sky_horizon_color = Color("bcd8f5")
	sm.ground_horizon_color = Color("d9e8f7"); sm.ground_bottom_color = Color("eaf2fb")
	sky.sky_material = sm; e.sky = sky; e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("aab8cc"); e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true; e.fog_light_color = Color("cfe0f2"); e.fog_density = 0.0016; e.fog_sky_affect = 0.0
	we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.0; sun.shadow_enabled = true; add_child(sun)
	# sea of clouds far below (the fall zone)
	var cl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(600, 600); cl.mesh = pm
	var cm := StandardMaterial3D.new(); cm.albedo_color = Color("dfeaf6"); cm.roughness = 1.0
	cl.material_override = cm; cl.position = Vector3(0, -28, -60); add_child(cl)
	for i in 40:                                  # puffy cloud lumps
		var m := MeshInstance3D.new(); var s := SphereMesh.new()
		var r := randf_range(4.0, 9.0); s.radius = r; s.height = r * 1.1; m.mesh = s; m.material_override = cm
		m.position = Vector3(randf_range(-80, 80), -28.5, randf_range(-180, 50)); add_child(m)

func _mat(c: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.55
	if glow > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = glow
	return m

## a block whose TOP is at `top` (centre x/z), size (x, h, z); returns [body, mesh]
func _block(top: Vector3, size: Vector3, c: Color, body: PhysicsBody3D = null, glow := 0.0) -> Array:
	var b: PhysicsBody3D = body if body else StaticBody3D.new()
	b.position = top - Vector3(0, size.y * 0.5, 0)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm
	mi.material_override = _mat(c, glow); b.add_child(mi)
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh; b.add_child(cs)
	# darker rim so the edge reads against the sky
	var rim := MeshInstance3D.new(); var rb := BoxMesh.new(); rb.size = Vector3(size.x + 0.04, 0.08, size.z + 0.04); rim.mesh = rb
	rim.material_override = _mat(c.darkened(0.35)); rim.position = Vector3(0, size.y * 0.5 - 0.04, 0); b.add_child(rim)
	add_child(b)
	return [b, mi]

func _sign(p: Vector3, text: String, c := Color.WHITE, size := 54) -> Label3D:
	var l := Label3D.new(); l.text = Lang.t(text); l.font_size = size; l.pixel_size = 0.012; l.modulate = c
	l.outline_size = 14; l.outline_modulate = Color(0, 0, 0, 0.7); l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position = p; add_child(l); return l

func _checkpoint(top: Vector3, hx: float, hz: float, name: String) -> void:
	_block(top, Vector3(hx * 2, 0.6, hz * 2), COL["cp"].darkened(0.15))
	var pole := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 0.06; cy.bottom_radius = 0.06; cy.height = 2.6
	pole.mesh = cy; pole.material_override = _mat(Color("e8e8e8")); pole.position = top + Vector3(hx - 0.4, 1.3, -hz + 0.4); add_child(pole)
	var flag := MeshInstance3D.new(); var fb := BoxMesh.new(); fb.size = Vector3(0.9, 0.55, 0.04); flag.mesh = fb
	flag.material_override = _mat(COL["cp"], 0.4); flag.position = top + Vector3(hx - 0.4 - 0.47, 2.3, -hz + 0.4); add_child(flag)
	_cps.append([top, Vector2(hx, hz), name, _sign(top + Vector3(0, 3.0, -hz + 0.3), name, Color("bff5d0"), 44)])

func _course() -> void:
	# ---- start pad (timer starts when you leave it) ----
	_block(Vector3(0, 0, 0), Vector3(8, 1.0, 8), COL["start"])
	_cps.append([Vector3(0, 0, 0), Vector2(4, 4), "출발"])
	_sign(Vector3(0, 3.0, -3.6), "구름 계단 · START", Color("ffe2b8"), 60)
	# ---- stage 1: plain jumps, small gaps and steps up (teach the jump) ----
	for b in [[0, 0.0, -7.0, 3.0], [0, 0.5, -11.0, 3.0], [2.5, 1.0, -15.0, 2.6], [0.2, 1.5, -19.5, 3.0]]:
		_block(Vector3(b[0], b[1], b[2]), Vector3(b[3], 1.0, b[3]), COL["s1"])
	_checkpoint(Vector3(0, 1.5, -25.0), 2.5, 2.0, "체크포인트 1 · 좁은 길")
	# ---- stage 2: narrow beams (zig-zag), then rising posts ----
	_block(Vector3(0, 1.5, -30.0), Vector3(0.7, 0.6, 6.0), COL["s2"])
	_block(Vector3(2.75, 1.5, -33.35), Vector3(6.2, 0.6, 0.7), COL["s2"])
	_block(Vector3(5.5, 1.5, -36.7), Vector3(0.7, 0.6, 6.0), COL["s2"])
	for b in [[5.5, 2.0, -42.0], [3.5, 2.6, -44.6], [1.5, 3.2, -47.2], [-0.5, 3.8, -49.8]]:
		_block(Vector3(b[0], b[1], b[2]), Vector3(1.3, 1.0, 1.3), COL["s2"])
	_checkpoint(Vector3(-0.5, 3.8, -54.5), 2.5, 2.0, "체크포인트 2 · 움직이는 발판")
	# ---- stage 3: moving platforms, then a bounce pad up to a high ledge ----
	_mover(Vector3(-3.5, 3.8, -59.5), Vector3(3.5, 3.8, -59.5), 3.2, 0.0)
	_mover(Vector3(0.0, 3.8, -63.0), Vector3(0.0, 3.8, -67.5), 2.8, 1.4)
	_block(Vector3(0, 3.8, -71.5), Vector3(3.2, 1.0, 3.2), COL["s1"])
	_block(Vector3(0, 3.82, -71.5), Vector3(2.2, 0.06, 2.2), COL["bounce"], null, 0.5)
	_bounce.append([Vector3(0, 3.8, -71.5), Vector2(1.6, 1.6)])
	_sign(Vector3(0, 5.6, -71.5), "점프대 ↑", Color("bcd9ff"), 40)
	_block(Vector3(0, 7.8, -75.8), Vector3(4.0, 1.0, 3.0), COL["s1"])
	_checkpoint(Vector3(0, 7.8, -80.2), 2.5, 2.0, "체크포인트 3 · 사라지는 발판")
	# ---- stage 4: crumbling tiles (shake, fall, come back) ----
	for b in [[1.2, -84.6], [-1.2, -88.4], [1.0, -92.2], [-0.8, -96.0], [0.6, -99.8]]:
		_crumb(Vector3(b[0], 7.8, b[1]))
	_checkpoint(Vector3(0, 7.8, -104.4), 2.5, 2.0, "체크포인트 4 · 정상 탑")
	# ---- stage 5: spiral pads round the summit tower ----
	var c := Vector3(0, 0, -113.0)
	var pil := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 2.2; cy.bottom_radius = 2.6; cy.height = 30.0
	pil.mesh = cy; pil.material_override = _mat(Color("a89c88")); pil.position = c + Vector3(0, 15.6 - 15.0, 0); add_child(pil)
	var pb := StaticBody3D.new(); var pcs := CollisionShape3D.new(); var psh := CylinderShape3D.new(); psh.radius = 2.2; psh.height = 30.0
	pcs.shape = psh; pb.add_child(pcs); pb.position = pil.position; add_child(pb)
	for i in 11:
		var a := deg_to_rad(-45.0 * i)
		var p := c + Vector3(sin(a) * 4.6, 8.4 + 0.62 * i, cos(a) * 4.6)
		_block(p, Vector3(1.8, 0.5, 1.8), COL["s5"] if i % 2 == 0 else COL["s1"])
	# finish: the top of the tower
	_goal = c + Vector3(0, 15.6, 0)
	var gm := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 1.5; tm.outer_radius = 1.75
	gm.mesh = tm; gm.material_override = _mat(COL["gold"], 0.8); gm.rotation_degrees = Vector3(90, 0, 0)
	gm.position = _goal + Vector3(0, 2.0, 0); add_child(gm)
	var top := MeshInstance3D.new(); var tc := CylinderMesh.new(); tc.top_radius = 2.25; tc.bottom_radius = 2.25; tc.height = 0.12
	top.mesh = tc; top.material_override = _mat(COL["gold"], 0.3); top.position = _goal + Vector3(0, 0.06, 0); add_child(top)
	_sign(_goal + Vector3(0, 4.2, 0), "FINISH", Color("ffe08a"), 70)

# ---------------------------------------------------------------- 점프맵 2 「시계탑」
## round a clock tower over a lava sea, then up its wall to the bell. Every gimmick is a 제작 · 맵 piece (JumpPiece),
## so the same things work in courses people make. Stages: 톱니바퀴 · 빨간 바닥 · 회전 막대 · 깜빡이 · 거꾸로 컨베이어 +
## 진자 · 탑 벽 오르기; a checkpoint after each.
const T2 := {"pad": Color("ff9a3c"), "pad2": Color("f4efe6"), "tower": Color("b49a84"), "roof": Color("6b4a3a")}
const T2_R := 17.0                 # the ring the first five stages run round
const T2_TOWER := 6.0
var _t2_ang := 0.0                 # cursor round the ring (radians) and the half length of the last thing placed
var _t2_half := 0.0
var _t2_path: Array = []           # (checks) every surface to land on, in order: [centre top, half reach]

func _env2() -> void:
	var we := WorldEnvironment.new(); var e := Environment.new()
	var sky := Sky.new(); var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("3a5fa8"); sm.sky_horizon_color = Color("f0b07a")
	sm.ground_horizon_color = Color("f0b07a"); sm.ground_bottom_color = Color("5a1a08")
	sky.sky_material = sm; e.sky = sky; e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("c8b0a0"); e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true; e.fog_light_color = Color("e8a070"); e.fog_density = 0.004; e.fog_sky_affect = 0.0
	we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, -60, 0); sun.light_color = Color("ffe2c0")
	sun.light_energy = 1.05; sun.shadow_enabled = true; add_child(sun)
	var lava := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(400, 400); lava.mesh = pm
	var lm := _mat(Color("c8360c"), 0.9); lm.roughness = 0.3; lava.material_override = lm; lava.position = Vector3(0, -3.5, 0); add_child(lava)
	for i in 30:                                   # cooled crust floating on it
		var m := MeshInstance3D.new(); var cb := CylinderMesh.new(); var r := randf_range(1.5, 4.5); cb.top_radius = r; cb.bottom_radius = r * 1.1; cb.height = 0.3
		m.mesh = cb; m.material_override = _mat(Color("3a2420")); var a := randf() * TAU; var d := randf_range(26.0, 90.0)
		m.position = Vector3(cos(a) * d, -3.4, sin(a) * d); add_child(m)

func _t2_at(ang: float, r: float, y: float) -> Vector3: return Vector3(cos(ang) * r, y, sin(ang) * r)
## the next thing round the ring: half its length along the way and the gap before it -> its angle
func _t2_next(half: float, gap: float) -> float:
	_t2_ang += (_t2_half + gap + half) / T2_R; _t2_half = half
	return _t2_ang
func _t2_yaw(ang: float) -> float: return -(rad_to_deg(ang) + 90.0)      # a piece's local x along the way round
func _t2_piece(id: String, at: Vector3, yaw: float, extra := {}) -> Node3D:
	var o := [id, at.x, at.y, at.z, yaw, 1.0, "", 1] + JumpPiece.extra(id)
	for k in extra: o[int(k)] = extra[k]
	var n := MapKit.make(o); add_child(n)
	var tops := {"jp_gear": [0.45, 1.75], "jp_spin": [0.0, 3.2], "jp_blink": [0.4, 1.0], "jp_conv": [0.4, 3.0], "jp_check": [0.3, 1.5], "jp_start": [0.3, 1.5], "jp_goal": [0.3, 1.5]}
	if tops.has(id): _t2_path.append([at + Vector3(0, tops[id][0], 0), float(tops[id][1]), id])
	return n
func _t2_pad(top: Vector3, size: Vector3, c: Color, ang: float) -> void:
	var r := _block(top, size, c); (r[0] as Node3D).rotation.y = deg_to_rad(_t2_yaw(ang))
	_t2_path.append([top, maxf(size.x, size.z) * 0.5 if size.x > 2.0 else size.x * 0.5, "pad"])

func _course2() -> void:
	# the tower: solid, windows, a clock face toward the start, a roof with the bell on top
	var top_y := 17.3
	var tw := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = T2_TOWER; cy.bottom_radius = T2_TOWER + 0.4; cy.height = top_y + 4.0
	tw.mesh = cy; tw.material_override = _mat(T2["tower"]); tw.position = Vector3(0, (top_y - 4.0) * 0.5, 0); add_child(tw)
	var tb := StaticBody3D.new(); var tcs := CollisionShape3D.new(); var tsh := CylinderShape3D.new(); tsh.radius = T2_TOWER; tsh.height = top_y + 4.0
	tcs.shape = tsh; tb.add_child(tcs); tb.position = tw.position; add_child(tb)
	for k in 16:
		var a := TAU * k / 16.0; var w := MeshInstance3D.new(); var wb := BoxMesh.new(); wb.size = Vector3(0.7, 1.3, 0.2); w.mesh = wb
		w.material_override = _mat(Color("2a1c18")); w.position = _t2_at(a, T2_TOWER + 0.05, 3.0 + (k % 4) * 3.5); w.rotation.y = -a + PI * 0.5; add_child(w)
	var face := MeshInstance3D.new(); var fc := CylinderMesh.new(); fc.top_radius = 3.0; fc.bottom_radius = 3.0; fc.height = 0.25; face.mesh = fc
	face.material_override = _mat(Color("f3ead8")); face.rotation_degrees = Vector3(90, 0, 0); face.position = Vector3(0, top_y - 4.0, T2_TOWER + 0.1); add_child(face)
	for hand in [[0.18, 2.2, 0.0], [0.14, 1.6, 1.9]]:
		var h := MeshInstance3D.new(); var hb := BoxMesh.new(); hb.size = Vector3(hand[0], hand[1], 0.08); h.mesh = hb; h.material_override = _mat(Color("221a16"))
		h.position = face.position + Vector3(0, 0, 0.18); h.rotation.z = hand[2]; h.translate_object_local(Vector3(0, hand[1] * 0.45, 0)); add_child(h)
	var roof := MeshInstance3D.new(); var rc := CylinderMesh.new(); rc.top_radius = T2_TOWER + 0.5; rc.bottom_radius = T2_TOWER + 0.5; rc.height = 0.5
	roof.mesh = rc; roof.material_override = _mat(T2["roof"]); roof.position = Vector3(0, top_y - 0.25, 0); add_child(roof)
	# ---- start
	_t2_ang = 0.0; _t2_half = 3.5
	_t2_pad(_t2_at(0.0, T2_R, 0.0), Vector3(7.0, 1.0, 7.0), Color("e9e4d8"), 0.0)
	_t2_piece("jp_start", _t2_at(0.0, T2_R, 0.0), _t2_yaw(0.0))
	_sign(_t2_at(0.0, T2_R + 2.5, 3.2), "시계탑 · START", Color("ffe2b8"), 60)
	var top := 0.0
	# ---- ① 톱니바퀴: four turning cogs, a little higher each
	for k in 4:
		var a := _t2_next(1.8, 1.25); top += 0.35
		_t2_piece("jp_gear", _t2_at(a, T2_R, top - 0.45), 0.0, {8: k % 2, 9: 7.0 - k})
	_sign(_t2_at(_t2_ang - 0.25, T2_R, top + 3.0), "① 톱니바퀴", Color("ffd27a"), 48)
	top += 0.3; var a1 := _t2_next(1.5, 1.3); _t2_piece("jp_check", _t2_at(a1, T2_R, top - 0.3), _t2_yaw(a1))
	# ---- ② 빨간 바닥: strips across the pads - land before / after them
	for pd in [[3.8, [0.0]], [2.2, []], [4.6, [-1.1, 1.1]], [2.2, []], [3.8, [0.0]]]:
		var L: float = pd[0]; var a := _t2_next(L * 0.5, 1.45); top += 0.35
		_t2_pad(_t2_at(a, T2_R, top), Vector3(L, 0.6, 2.4), T2["pad"], a)
		for off in pd[1]:
			var ak := a + float(off) / T2_R
			_t2_piece("jp_kill", _t2_at(ak, T2_R, top), -rad_to_deg(ak), {})
	_sign(_t2_at(_t2_ang - 0.35, T2_R, top + 3.0), "② 빨간 바닥 (닿으면 체크포인트로)", Color("ff9a80"), 44)
	top += 0.3; var a2 := _t2_next(1.5, 1.4); _t2_piece("jp_check", _t2_at(a2, T2_R, top - 0.3), _t2_yaw(a2))
	# ---- ③ 회전 막대: two decks, a bar sweeping round each
	for k in 2:
		var a := _t2_next(3.2, 1.35); top += 0.4
		_t2_piece("jp_spin", _t2_at(a, T2_R, top), 0.0, {8: k % 2, 9: 3.2 - k * 0.4})
	_sign(_t2_at(_t2_ang - 0.2, T2_R, top + 3.2), "③ 회전 막대 (뛰어넘기)", Color("8ff6ef"), 44)
	top += 0.3; var a3 := _t2_next(1.5, 1.35); _t2_piece("jp_check", _t2_at(a3, T2_R, top - 0.3), _t2_yaw(a3))
	# ---- ④ 깜빡이: pink and blue swap every 1.4 s
	for k in 6:
		var a := _t2_next(1.0, 1.45); top += 0.2
		_t2_piece("jp_blink", _t2_at(a, T2_R, top - 0.4), _t2_yaw(a), {8: k % 2, 9: 1.4})
	_sign(_t2_at(_t2_ang - 0.3, T2_R, top + 3.0), "④ 깜빡이 발판 (분홍 ↔ 파랑)", Color("ffa6d2"), 44)
	top += 0.3; var a4 := _t2_next(1.5, 1.4); _t2_piece("jp_check", _t2_at(a4, T2_R, top - 0.3), _t2_yaw(a4))
	# ---- ⑤ 거꾸로 컨베이어 + 진자: two belts pushing back, a weight swinging along each
	for k in 2:
		var a := _t2_next(3.0, 0.9 if k == 0 else 0.02)
		_t2_piece("jp_conv", _t2_at(a, T2_R, top - 0.4), _t2_yaw(a), {8: 1, 9: 2.0})
		_t2_piece("jp_pend", _t2_at(a, T2_R, top), _t2_yaw(a), {9: 2.4 + k * 0.5, 12: 50.0})
	_sign(_t2_at(_t2_ang - 0.2, T2_R, top + 7.2), "⑤ 거꾸로 컨베이어 + 진자", Color("d0d4ff"), 44)
	top += 0.3; var a5 := _t2_next(1.5, 0.9); _t2_piece("jp_check", _t2_at(a5, T2_R, top - 0.3), _t2_yaw(a5))
	# ---- ⑥ 탑 벽 오르기: in toward the tower, then ledges round its wall up to the roof
	var cur := _t2_at(a5, T2_R, top); var ang := a5
	for r in [14.6, 12.2, 9.8]:
		ang += 0.12; top += 0.45
		var p := _t2_at(ang, r, top); _t2_pad(p, Vector3(1.8, 0.5, 1.8), T2["pad2"], ang); cur = p
	var lr := T2_TOWER + 1.1
	var first_ledge := true
	while top < top_y - 0.9:
		ang += 0.16 if first_ledge else (1.5 + 1.35) / lr; top += 0.72; first_ledge = false
		_t2_pad(_t2_at(ang, lr, top), Vector3(1.5, 0.4, 2.0), T2["pad2"] if int(top * 10) % 2 == 0 else T2["pad"], ang)
	_sign(_t2_at(ang - 0.6, lr + 1.5, top + 2.6), "⑥ 탑 벽 오르기", Color.WHITE, 44)
	# ---- the goal on the roof, by the bell
	var ga := ang + 0.7
	_t2_piece("jp_goal", _t2_at(ga, 2.8, top_y), _t2_yaw(ga))
	var bell := MeshInstance3D.new(); var bm := CylinderMesh.new(); bm.top_radius = 0.6; bm.bottom_radius = 1.2; bm.height = 1.6; bell.mesh = bm
	bell.material_override = _mat(COL["gold"], 0.6); bell.position = Vector3(0, top_y + 3.4, 0); add_child(bell)
	for k in 4:
		var po := MeshInstance3D.new(); var pb := BoxMesh.new(); pb.size = Vector3(0.25, 4.4, 0.25); po.mesh = pb; po.material_override = _mat(T2["roof"])
		po.position = _t2_at(TAU * k / 4.0 + PI * 0.25, 2.0, top_y + 2.2); add_child(po)
	var cap := MeshInstance3D.new(); var cb := BoxMesh.new(); cb.size = Vector3(3.4, 0.3, 3.4); cap.mesh = cb; cap.material_override = _mat(T2["roof"]); cap.position = Vector3(0, top_y + 4.5, 0); add_child(cap)
	_sign(Vector3(0, top_y + 6.0, 0), "FINISH · 종", Color("ffe08a"), 66)

## a 제작 · 맵 course: start / checkpoints / goal from its pads (the moving, bouncing and crumbling pads run themselves)
func _from_pieces() -> void:
	var start: JumpPiece = null; var checks := []; var goal: JumpPiece = null
	for p in JumpPiece.all:
		if not is_instance_valid(p): continue
		match p.id:
			"jp_start": if start == null: start = p
			"jp_check": checks.append(p)
			"jp_goal": if goal == null: goal = p
	var top := func(p: JumpPiece) -> Vector3: return p.global_position + Vector3(0, 0.3 * p.global_transform.basis.get_scale().y, 0)
	var half := func(p: JumpPiece) -> Vector2: return Vector2.ONE * 1.5 * p.global_transform.basis.get_scale().x
	_cps.append([top.call(start), half.call(start), "출발"])
	_start_r = (half.call(start) as Vector2).x + 0.5
	for i in checks.size(): _cps.append([top.call(checks[i]), half.call(checks[i]), Lang.t("체크포인트 %d") % (i + 1)])
	_goal = top.call(goal)
	_ground_fall = (_cps[0][0] as Vector3).y >= 1.0
	# how long the course is: start -> each checkpoint (nearest next) -> goal
	var left := _cps.slice(1); var at: Vector3 = _cps[0][0]; _course_len = 0.0
	while not left.is_empty():
		left.sort_custom(func(a, b): return at.distance_to(a[0]) < at.distance_to(b[0]))
		_course_len += at.distance_to(left[0][0]); at = left[0][0]; left.pop_front()
	_course_len += at.distance_to(_goal)

## coins for a 제작 · 맵 course: worth it to build and to run, not to farm
##   too short (< 20 m start -> checkpoints -> goal) or too quick (< 8 s): nothing
##   a run: 8 + 0.25 per metre + 4 per checkpoint (10 .. 45), first finish of the course +30, a new best +10
##   the same course: the first 3 finishes a day pay in full, after that a fifth
##   all courses together: at most 400 a day
const JC_MIN_LEN := 20.0
const JC_MIN_TIME := 8.0
const JC_DAY_CAP := 400
var _course_len := 0.0
func _custom_reward(first: bool, new_best: bool) -> Array:
	if _course_len < JC_MIN_LEN or _t < JC_MIN_TIME:
		return [0, Lang.t("코스가 짧아서 코인 없음 (%dm 이상 · %d초 이상 걸리는 코스부터)") % [int(JC_MIN_LEN), int(JC_MIN_TIME)]]
	var day := Time.get_date_string_from_system()
	if String(Profile._d.get("jc_day", "")) != day: Profile._d["jc_day"] = day; Profile._d["jc_coins"] = 0; Profile._d["jc_runs"] = {}
	var runs: Dictionary = Profile._d["jc_runs"]
	var n := int(runs.get(_custom, 0)) + 1; runs[_custom] = n
	var r := clampi(roundi(8.0 + _course_len * 0.25 + 4.0 * (_cps.size() - 1)), 10, 45)
	var why := Lang.t("코스 %dm · 체크포인트 %d") % [roundi(_course_len), _cps.size() - 1]
	# 골 보상 등급: what the maker chose, as far as the course's difficulty backs it (and a real run: 20 s or more)
	var tier := 0
	var objs: Array = MapCustom.def_of(_custom).get("objs", [])
	for o in objs:
		if String(o[0]) == "jp_goal": tier = int(JumpPiece.pv(o, 8, 0))
	var dif := JumpPiece.difficulty(objs)
	tier = mini(tier, int(dif["max"]))
	if _t < 20.0: tier = 0
	var mult: float = JumpPiece.TIERS[tier][1]
	if tier > 0: r = roundi(r * mult); why += " · %s ×%s" % [Lang.t(JumpPiece.TIERS[tier][0]), str(mult)]
	if n > 3: r = maxi(1, r / 5); why += Lang.t(" · 오늘 %d번째 완주 (4번째부터 1/5)") % n
	if first: r += roundi(30 * mult); why += Lang.t(" · 첫 완주 +%d") % roundi(30 * mult)
	elif new_best: r += 10; why += Lang.t(" · 기록 경신 +10")
	var room := JC_DAY_CAP - int(Profile._d.get("jc_coins", 0))
	if r > room: r = maxi(0, room); why += Lang.t(" · 오늘 만든 코스 코인 한도(%d) 도달") % JC_DAY_CAP
	Profile._d["jc_coins"] = int(Profile._d.get("jc_coins", 0)) + r
	return [r, why]

func _mover(a: Vector3, b: Vector3, period: float, phase: float) -> void:
	var body := AnimatableBody3D.new(); body.sync_to_physics = true
	_block(a, Vector3(3.0, 0.8, 3.0), COL["move"], body)
	_movers.append([body, a - Vector3(0, 0.4, 0), b - Vector3(0, 0.4, 0), period, phase])

func _crumb(top: Vector3) -> void:
	var r := _block(top, Vector3(2.2, 0.5, 2.2), COL["crumb"])
	_crumbs.append([r[0], r[1], 0, 0.0, top])     # state 0 solid / 1 shaking / 2 gone

# ---------------------------------------------------------------- play
func _physics_process(dt: float) -> void:
	_time += dt
	for m in _movers:
		var k := 0.5 - 0.5 * cos(TAU * (_time + float(m[4])) / float(m[3]))
		(m[0] as Node3D).global_position = (m[1] as Vector3).lerp(m[2], k)
	if player == null: return
	var p := player.global_position
	var on_floor := player.is_on_floor()
	# bounce pads
	for b in _bounce:
		if on_floor and absf(p.x - b[0].x) < b[1].x and absf(p.z - b[0].z) < b[1].y and absf(p.y - b[0].y) < 0.3:
			player.velocity.y = BOUNCE_V
			Sfx.play("ui")
	# crumbling tiles: shake 0.6 s after you land, gone for 2.5 s
	for c in _crumbs:
		var top: Vector3 = c[4]
		if c[2] == 0 and on_floor and absf(p.x - top.x) < 1.15 and absf(p.z - top.z) < 1.15 and absf(p.y - top.y) < 0.3:
			c[2] = 1; c[3] = 0.6
		elif c[2] == 1:
			c[3] -= dt
			(c[1] as Node3D).position = Vector3(randf_range(-0.04, 0.04), 0, randf_range(-0.04, 0.04))
			if c[3] <= 0.0:
				c[2] = 2; c[3] = 2.5; (c[0] as Node3D).visible = false
				((c[0] as Node).get_child(1) as CollisionShape3D).set_deferred("disabled", true)
		elif c[2] == 2:
			c[3] -= dt
			if c[3] <= 0.0:
				c[2] = 0; (c[0] as Node3D).visible = true; (c[1] as Node3D).position = Vector3.ZERO
				((c[0] as Node).get_child(1) as CollisionShape3D).set_deferred("disabled", false)
	if _done: return
	# timer: starts the moment you leave the start pad
	var s0: Vector3 = _cps[0][0]
	if _t < 0.0 and (absf(p.x - s0.x) > _start_r or absf(p.z - s0.z) > _start_r): _t = 0.0
	if _t >= 0.0: _t += dt
	# custom course: any checkpoint not reached yet (in whatever order it was built)
	if _custom != "" or _tower:
		for i in range(1, _cps.size()):
			if _reached.has(i): continue
			var cp: Array = _cps[i]; var ct: Vector3 = cp[0]
			if absf(p.x - ct.x) <= cp[1].x and absf(p.z - ct.z) <= cp[1].y and p.y > ct.y - 0.3 and p.y < ct.y + 2.0:
				_reached[i] = true; _cp = i; _show_toast("✓ " + Lang.t(String(cp[2]))); Sfx.play("reload")
		if _ground_fall and on_floor and p.y < 0.4 and _t >= 0.0:      # (course in the air: the ground is "fallen")
			_falls += 1; _respawn()
	# checkpoints (checked by position every frame, so a fast run can't skip one)
	for i in (range(_cp + 1, _cps.size()) if (_custom == "" and not _tower) else []):
		var cp: Array = _cps[i]
		var ct: Vector3 = cp[0]
		if absf(p.x - ct.x) <= cp[1].x and absf(p.z - ct.z) <= cp[1].y and p.y > ct.y - 0.3 and p.y < ct.y + 2.0:
			_cp = i; _show_toast("✓ " + Lang.t(String(cp[2])).split(" · ")[0]); Sfx.play("reload")
			for j in range(1, i + 1):           # signs of reached checkpoints go away (no overlap with the next)
				if (_cps[j] as Array).size() > 3: (_cps[j][3] as Node3D).visible = false
	# 빨간 바닥 / fall -> last checkpoint
	_kill_cd = maxf(0.0, _kill_cd - dt)
	if JumpPiece.killed:
		JumpPiece.killed = false
		if not _done and _kill_cd <= 0.0: _falls += 1; _kill_cd = 0.5; _show_toast("빨간 바닥!"); _respawn()
	if p.y < _kill_y:
		_falls += 1
		_respawn()
	# finish
	if Vector2(p.x - _goal.x, p.z - _goal.z).length() < (2.2 if (_custom == "" and not _tower) else 1.6) and p.y > _goal.y - 0.3 and p.y < _goal.y + 2.5:
		_finish()

func _respawn() -> void:
	var cp: Array = _cps[_cp]
	player.velocity = Vector3.ZERO
	player.global_position = (cp[0] as Vector3) + Vector3(0, 1.0, 0)
	if _cp == 0: _t = -1.0; _reached.clear()

func _process(_dt: float) -> void:
	if player: CamRig.follow(cam, player)
	var stage := clampi(_cp + 1, 1, 5)
	var best := float(Profile._d.get(_best_key(), 0.0))
	if _hud and (_custom != "" or _tower):
		_hud.text = Lang.t("%s  ·  체크포인트 %d / %d  ·  낙하 %d") % [_fmt(maxf(_t, 0.0)), _reached.size(), _cps.size() - 1, _falls]
		_sub.text = Lang.t("최고 기록 %s  ·  떨어지면 마지막 체크포인트에서 다시 시작") % (_fmt(best) if best > 0.0 else "-")
	elif _hud:
		_hud.text = Lang.t("%s  ·  %d / 5 %s  ·  낙하 %d") % [_fmt(maxf(_t, 0.0)), stage, Lang.t(STAGES[stage - 1]), _falls]
		_sub.text = Lang.t("최고 기록 %s  ·  떨어지면 마지막 체크포인트에서 다시 시작") % (_fmt(best) if best > 0.0 else "-")
	if _toast_t > 0.0:
		_toast_t -= _dt
		_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)

func _best_key() -> String:
	if _tower: return "best_jump2"
	return "best_jump1" if _custom == "" else "best_jump_" + _custom

func _fmt(s: float) -> String:
	return "%d:%04.1f" % [int(s) / 60, fmod(s, 60.0)]

func _show_toast(t: String) -> void:
	_toast.text = t; _toast_t = 1.8

func _finish() -> void:
	_done = true
	var best := float(Profile._d.get(_best_key(), 0.0))
	var first := best <= 0.0
	var new_best := first or _t < best
	if new_best: Profile._d[_best_key()] = _t; Profile.save()
	# coins: 30 for a finish, +50 the first time, +20 for beating your best (시계탑: 60 / +150 / +40, +100 once with no fall)
	var reward := 30 + (50 if first else 0) + (20 if new_best and not first else 0)
	var why := ""
	var bonus_txt := Lang.t("  (첫 완주 +50)" if first else ("  (기록 경신 +20)" if new_best else ""))
	if _tower:
		reward = 60 + (150 if first else 0) + (40 if new_best and not first else 0)
		bonus_txt = Lang.t("  (첫 완주 +150)" if first else ("  (기록 경신 +40)" if new_best else ""))
		if _falls == 0 and not bool(Profile._d.get("jump2_clean", false)):
			Profile._d["jump2_clean"] = true; reward += 100; why = "한 번도 안 떨어지고 완주 +100"
		Profile.save()
	if _custom != "":
		var cr := _custom_reward(first, new_best); reward = int(cr[0]); why = String(cr[1]); Profile.save()
	Missions.record("미니게임 · 점프맵", ("시계탑" if _tower else "구름 계단") if _custom == "" else String(Workshop.get_item(_custom).get("name", "내 코스")), Lang.t("완주 %s · 낙하 %d") % [_fmt(_t), _falls], true, "", reward)
	Sfx.play("reload")
	var layer := CanvasLayer.new(); layer.layer = 40; add_child(layer)
	var bg := ColorRect.new(); bg.color = Color(0.02, 0.03, 0.05, 0.72); bg.set_anchors_preset(Control.PRESET_FULL_RECT); layer.add_child(bg)
	var v := VBoxContainer.new(); v.set_anchors_preset(Control.PRESET_CENTER); v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.position = Vector2(-260, -170); v.size = Vector2(520, 340); v.add_theme_constant_override("separation", 14); layer.add_child(v)
	for row in [["완주!", 56, Color("ffd36b")], [Lang.t("기록 %s%s") % [_fmt(_t), Lang.t("  · 최고 기록!") if new_best else ""], 32, Color.WHITE],
			[Lang.t("낙하 %d회 · 최고 %s") % [_falls, _fmt(minf(_t, best) if best > 0.0 else _t)], 24, Color(1, 1, 1, 0.7)],
			[Lang.t("획득 코인 ◆%d%s") % [reward, "" if _custom != "" else bonus_txt], 28, Color("ffd36b")],
			[why, 18, Color(1, 1, 1, 0.6)]]:
		var l := Label.new(); l.text = row[0]; l.add_theme_font_size_override("font_size", row[1]); l.add_theme_color_override("font_color", row[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	var hb := HBoxContainer.new(); hb.alignment = BoxContainer.ALIGNMENT_CENTER; hb.add_theme_constant_override("separation", 16); v.add_child(hb)
	for b in [["다시 하기", "again"], ["메뉴로", "menu"]]:
		var bt := Button.new(); bt.text = b[0]; bt.custom_minimum_size = Vector2(200, 64); bt.add_theme_font_size_override("font_size", 26)
		bt.focus_mode = Control.FOCUS_NONE
		var what: String = b[1]
		bt.pressed.connect(func() -> void:
			Sfx.play("ui")
			if what == "again": get_tree().reload_current_scene()
			else: get_tree().change_scene_to_file("res://Menu.tscn"))
		hb.add_child(bt)
	if _touch: _touch.off = true               # result window: no control buttons over it

func _build_hud() -> void:
	var layer := CanvasLayer.new(); add_child(layer)
	var touch := TouchInput.new(); touch.set_anchors_preset(Control.PRESET_FULL_RECT); touch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch.move_only = true                     # no weapons here: stick + a big jump button
	layer.add_child(touch); _touch = touch
	_hud = Label.new(); _hud.add_theme_font_size_override("font_size", 32)
	_hud.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	_hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75)); _hud.add_theme_constant_override("outline_size", 8)
	_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _hud.anchor_right = 1.0; _hud.offset_top = 18
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(_hud)
	_sub = Label.new(); _sub.add_theme_font_size_override("font_size", 17); _sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6)); _sub.add_theme_constant_override("outline_size", 6)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _sub.anchor_right = 1.0; _sub.offset_top = 60
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(_sub)
	_toast = Label.new(); _toast.add_theme_font_size_override("font_size", 40); _toast.add_theme_color_override("font_color", Color("7dffa8"))
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8)); _toast.add_theme_constant_override("outline_size", 10)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _toast.anchor_right = 1.0; _toast.offset_top = 150
	_toast.modulate.a = 0.0; _toast.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(_toast)
	# back to the last checkpoint (stuck / want a retry)
	var rb := Button.new(); rb.text = "↺ 체크포인트"; rb.focus_mode = Control.FOCUS_NONE
	rb.add_theme_font_size_override("font_size", 20); rb.anchor_left = 1.0; rb.anchor_right = 1.0
	rb.offset_left = -360; rb.offset_right = -200; rb.offset_top = 16; rb.offset_bottom = 64
	rb.pressed.connect(func() -> void: Sfx.play("ui"); _respawn()); layer.add_child(rb)
