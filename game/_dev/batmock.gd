extends SceneTree
## 시안 (mockup only): the baseball bat's swing on the real soldier rig / IK, nothing wired into the game.
##   A = a new two-handed horizontal swing (both fists on the handle, right over left)
##   B = the fire axe's existing one-handed diagonal chop with the bat model swapped in
## Bat model: /tmp/wm/bat.glb (tools/blender/build_wpn_mock.py). Frames -> /tmp/batmock/<A|B>_<view>_<nn>.png
## args: body (default rookie)
class BatSoldier extends Soldier:
	var bat_s := 0.0                   # A: swing phase 0..1
	var two_hand := true
	# chibi build: the head (helmet) is a third of the height and sits right on the shoulders, so the bat stays
	# at chest / waist height and out to the sides - never over the shoulder or behind the head.
	# [s, hands' midpoint (soldier space, from the hips' height), barrel direction, torso twist]
	const KEYS := [
		[0.00, Vector3(0.24, 0.20, -0.30), Vector3(0.35, 0.60, -0.70), 0.0],      # ready: fists at the right hip, barrel up and forward
		[0.24, Vector3(0.40, 0.28, 0.02), Vector3(0.60, 0.45, 0.65), -18.0],     # load: fists back by the right side, barrel up behind to the right
		[0.40, Vector3(0.30, 0.22, -0.22), Vector3(0.85, 0.10, 0.50), -8.0],     # launch: barrel flat out behind to the right, fists lead
		[0.50, Vector3(0.06, 0.20, -0.42), Vector3(0.08, 0.04, -1.0), 10.0],     # contact: arms out, barrel level straight at the target
		[0.66, Vector3(-0.28, 0.22, -0.30), Vector3(-0.85, 0.12, -0.50), 20.0],  # follow-through: across to the left
		[0.84, Vector3(-0.40, 0.30, -0.02), Vector3(-0.60, 0.48, 0.62), 16.0],   # finish: up behind to the left
		[1.00, Vector3(0.24, 0.20, -0.30), Vector3(0.35, 0.60, -0.70), 0.0],
	]
	const TORSO_R := 0.27          # vest + pack round the spine (body units)
	const HEAD_R := 0.40
	var worst_pen := 0.0
	static func key_at(s: float) -> Array:
		var i := 0
		while i < KEYS.size() - 2 and s > float(KEYS[i + 1][0]): i += 1
		var a: Array = KEYS[i]; var b: Array = KEYS[i + 1]
		var t := clampf((s - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0)
		t = t * t * (3.0 - 2.0 * t)
		return [(a[1] as Vector3).lerp(b[1], t), (a[2] as Vector3).normalized().slerp((b[2] as Vector3).normalized(), t), lerpf(a[3], b[3], t)]
	func _seg_d(p: Vector3, a: Vector3, b: Vector3) -> Vector3:      # p - closest point on segment ab
		var ab := b - a; var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		return p - (a + ab * t)
	func _pose_weapon() -> void:
		if not two_hand: return super._pose_weapon()
		var k := key_at(bat_s)
		_turn_bone(_arm["Torso"], float(k[2])); _turn_bone(_arm["Neck"], -float(k[2]) * 0.7)
		var sh := {"R": _bone_s(_arm["UpperArm.R"]), "L": _bone_s(_arm["UpperArm.L"])}
		var hips := _bone_s(_tgt.find_bone("Hips")); var chest := _bone_s(_tgt.find_bone("Chest"))
		var hc := _bone_s(_tgt.find_bone("Head")) + Vector3(0, AXE_HEAD_UP, 0)
		var reach := _reach("R")
		var gp: Vector3 = Vector3(0, hips.y, 0) + (k[0] as Vector3) * (reach / 0.5)
		var fwd: Vector3 = k[1]
		var up := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.9 else Vector3.BACK
		var bas := Basis.looking_at(fwd, up)          # gun -Z = barrel end
		var pad := hand_back * 0.45
		var lo := _anchor("butt"); var hi := _anchor("fore")
		var hands := [["L", lo, Vector3(0, -1, 0), Vector3(1, 0, 0)], ["R", hi, Vector3(0, -1, 0), Vector3(-1, 0, 0)]]
		var L := _len()
		worst_pen = 0.0
		for it in 10:
			_gun_s = Transform3D(bas, gp - bas * _anchor("grip"))
			var moved := false
			for h in hands:                                  # both fists within reach of their shoulders
				var wv: Vector3 = _wrist_of(h[1], h[2], h[3], pad)
				var ex: float = (wv - sh[h[0]]).length() - _reach(h[0]) * 0.95
				if ex > 0.0: gp += (sh[h[0]] - wv).normalized() * (ex + 0.003); moved = true
			_gun_s = Transform3D(bas, gp - bas * _anchor("grip"))
			var worst := 0.0; var push := Vector3.ZERO
			for j in 11:                                     # along the bat (knob -> barrel end) and the fists
				var q: Vector3 = _gun_s * Vector3(0, 0, lerpf(0.5, -0.5, j / 10.0) * L)
				var dv := _seg_d(q, hips, chest); dv.y = 0.0 if dv.length() > 0.0 else dv.y
				var dd := dv.length()
				if TORSO_R - dd > worst: worst = TORSO_R - dd; push = dv / maxf(dd, 0.001)
				var dh := q - hc
				if HEAD_R - dh.length() > worst: worst = HEAD_R - dh.length(); push = dh.normalized()
			if it == 0: worst_pen = worst
			if worst > 0.0: gp += push * (worst + 0.005); moved = true
			if not moved: break
		_gun_s = Transform3D(bas, gp - bas * _anchor("grip"))
		_hand("L", lo, Vector3(0, -1, 0), Vector3(1, 0, 0), pad, 70.0, Vector3(-0.5, -1.0, 0.2))
		_hand("R", hi, Vector3(0, -1, 0), Vector3(-1, 0, 0), pad, 70.0, Vector3(0.5, -1.0, 0.2))
func _initialize() -> void: _run()
## after the pose: how deep the bat still goes into the torso capsule / head sphere (0 = clear)
func _bat_pen(s: BatSoldier) -> float:
	var hips: Vector3 = s._bone_s(s._tgt.find_bone("Hips")); var chest: Vector3 = s._bone_s(s._tgt.find_bone("Chest"))
	var hc: Vector3 = s._bone_s(s._tgt.find_bone("Head")) + Vector3(0, Soldier.AXE_HEAD_UP, 0)
	var w := 0.0
	for j in 11:
		var q: Vector3 = s._gun_s * Vector3(0, 0, lerpf(0.5, -0.5, j / 10.0) * s._len())
		var dv: Vector3 = s._seg_d(q, hips, chest); dv.y = 0.0
		w = maxf(w, maxf(BatSoldier.TORSO_R - 0.03 - dv.length(), BatSoldier.HEAD_R - 0.03 - (q - hc).length()))
	return maxf(w, 0.0)
func _bat_model() -> Node3D:
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	doc.append_from_file("/tmp/wm/bat.glb", st)
	return doc.generate_scene(st)
func _swap(s: BatSoldier, two: bool) -> void:
	s.set_weapon("axe")
	s.two_hand = two
	if two: s._wdef = {"len": 0.95, "kind": "bat", "grip": [0.10, 0.0], "butt": [0.05, 0.0], "fore": [0.15, 0.0]}
	else: s._wdef = {"len": 0.95, "kind": "axe", "grip": [0.10, 0.0], "swing": 0.7, "head": [0.85, 0.0]}
	s._wmodel.queue_free()
	var m := _bat_model(); var a: AABB = s._model_aabb(m); var sc: float = s._len() / maxf(a.size.x, 0.001)
	var rb := Basis(Vector3.UP, PI * 0.5)
	m.transform = Transform3D(rb * Basis.from_scale(Vector3.ONE * sc), -(rb * (a.get_center() * sc)))
	s._gun.add_child(m); s._wmodel = m
func _run() -> void:
	await process_frame
	root.size = Vector2i(720, 720)
	var body: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "rookie"
	DirAccess.make_dir_recursive_absolute("/tmp/batmock")
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-45, 150, 0); l.shadow_enabled = true; w.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-25, -30, 0); l2.light_energy = 0.5; w.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.78, 0.8, 0.84)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.9, 0.9, 0.9); e.ambient_light_energy = 0.6; we.environment = e; w.add_child(we)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(8, 8); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.55, 0.57, 0.6); fl.material_override = fm; w.add_child(fl)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 40
	var s := BatSoldier.new(); s.body = body; w.add_child(s); s.setup(Color(0.22, 0.36, 0.72))
	s.scale = Vector3.ONE * Soldier.WORLD
	for f in 10: s.drive(0.0, true); await process_frame
	# views: the match camera (behind, over the right shoulder), the right side, the front
	var views := {"back": [Vector3(0.55, 1.75, 2.6), Vector3(0.0, 0.9, -1.0)], "side": [Vector3(3.2, 1.1, -0.3), Vector3(0, 0.75, -0.3)], "front": [Vector3(-0.9, 1.3, -3.0), Vector3(0, 0.8, 0)]}
	const N := 16
	for mode in ["A", "B"]:
		_swap(s, mode == "A")
		for vk in views:
			var v: Array = views[vk]
			cam.position = v[0]; cam.look_at(v[1], Vector3.UP)
			for i in N:
				var t := float(i) / N
				if mode == "A": s.bat_s = t
				else: s._kick = (1.0 - t if t > 0.0 else 0.0) + 1.0 / 30.0 / 0.7 * 2.0
				s.drive(0.0, true)
				await process_frame; await process_frame
				root.get_viewport().get_texture().get_image().save_png("/tmp/batmock/%s_%s_%02d.png" % [mode, vk, i])
				if mode == "A" and vk == "side":
					var pr: Vector3 = (s._bone_s(s._arm["Hand.R"]) + s._bone_s(s._arm["Middle2.R"])) * 0.5
					var pl: Vector3 = (s._bone_s(s._arm["Hand.L"]) + s._bone_s(s._arm["Middle2.L"])) * 0.5
					var bt := _bat_pen(s)
					print("A s=%.2f R-hand %.3f L-hand %.3f bat-in-body %.3f" % [t, pr.distance_to(s._gun_s * s._anchor("fore")), pl.distance_to(s._gun_s * s._anchor("butt")), bt])
	print("BATMOCK done")
	quit()
