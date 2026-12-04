extends Soldier
## 시안 (mockup only): a soldier holding the baseball bat two-handed (swing A). Used by _dev/batmock.gd (third
## person) and _dev/batfp.gd (first person). Not part of the game.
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
## grip on the round handle for one hand, from the arm's own line so the wrist stays straight:
## knuckles point along the forearm (shoulder -> hand) squared off the handle, palm wrapped round it,
## index finger and thumb toward the barrel end (both hands, right over left; knuckles lined up). Returns [contact, f_g, n_g].
func _bat_grip(side: String) -> Array:
	var w := _palm_w()
	var c := _anchor("grip") + Vector3(0, 0, (0.55 * w) if side == "L" else (-0.55 * w))     # one palm-width apart, touching
	var gb := _gun_s.basis.orthonormalized()
	var axis := gb * Vector3(0, 0, 1)                         # handle axis, toward the knob
	var fa := (_gun_s * c) - _bone_s(_arm["UpperArm." + side])
	var f := (fa - axis * fa.dot(axis)).normalized()
	if not f.is_finite() or f.length() < 0.5: f = gb * Vector3(0, -1, 0)
	var n := axis.cross(f)       # both thumbs toward the barrel: top (right) hand palm up, bottom (left) palm down at contact
	return [c, gb.inverse() * f, gb.inverse() * n]
## palm width from the skeleton (index -> pinky knuckles), never a per-body constant
func _palm_w() -> float:
	var ii := _tgt.find_bone("Index2.R"); var pi := _tgt.find_bone("Pinky2.R")
	if ii < 0 or pi < 0: return hand_back * 1.6
	return maxf(_bone_s(ii).distance_to(_bone_s(pi)) * 1.25, hand_back)
func _grip_both(pad: float, poles: Array, fit: bool) -> void:
	var gl := _bat_grip("L"); var gr := _bat_grip("R")
	if fit: _fit_reach([["L", gl[0], gl[1], gl[2], pad], ["R", gr[0], gr[1], gr[2], pad]])
	gl = _bat_grip("L"); gr = _bat_grip("R")
	_hand("L", gl[0], gl[1], gl[2], pad, 78.0, poles[0])
	_hand("R", gr[0], gr[1], gr[2], pad, 78.0, poles[1])
func _pose_weapon() -> void:
	if not two_hand: return super._pose_weapon()
	if fp_gun:                                       # first person: the bat is held where the view model put it
		_gun_s = fp_gun_xf
		var pad0 := hand_back * 0.45
		_grip_both(pad0, [Vector3(-0.5, -1.0, 0.3), Vector3(0.5, -1.0, 0.3)], true)
		return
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
	var hands := ["L", "R"]
	var L := _len()
	worst_pen = 0.0
	for it in 10:
		_gun_s = Transform3D(bas, gp - bas * _anchor("grip"))
		var moved := false
		for side in hands:                               # both fists within reach of their shoulders
			var g: Array = _bat_grip(side)
			var wv: Vector3 = _wrist_of(g[0], g[1], g[2], pad)
			var ex: float = (wv - sh[side]).length() - _reach(side) * 0.95
			if ex > 0.0: gp += (sh[side] - wv).normalized() * (ex + 0.003); moved = true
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
	_grip_both(pad, [Vector3(-0.5, -1.0, 0.2), Vector3(0.5, -1.0, 0.2)], false)
