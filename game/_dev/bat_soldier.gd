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
func _pose_weapon() -> void:
	if not two_hand: return super._pose_weapon()
	if fp_gun:                                       # first person: the bat is held where the view model put it
		_gun_s = fp_gun_xf
		var pad0 := hand_back * 0.45
		_fit_reach([["L", _anchor("butt"), Vector3(0, -1, 0), Vector3(1, 0, 0), pad0], ["R", _anchor("fore"), Vector3(0, -1, 0), Vector3(-1, 0, 0), pad0]])
		_hand("L", _anchor("butt"), Vector3(0, -1, 0), Vector3(1, 0, 0), pad0, 70.0, Vector3(-0.5, -1.0, 0.3))
		_hand("R", _anchor("fore"), Vector3(0, -1, 0), Vector3(-1, 0, 0), pad0, 70.0, Vector3(0.5, -1.0, 0.3))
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
