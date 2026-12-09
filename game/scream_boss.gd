class_name ScreamBoss
extends BossBase
## Boss: 비명꾼 (screamer). Tall gaunt hospital patient with a jaw hanging open over a glowing throat.
##  - scream (every ~9 s, from anywhere within 30 m - also when the player is out of reach): every zombie within 18 m
##    runs 50% faster for 6 s and three more crawl out around it - kill it first or the wave snowballs
##  - claws: a weak scratch at close range
## Weak point: the open mouth - head hits from the front do 2.5x; while it screams anything hitting it from the front does 2x.
## It has the least health of the bosses and keeps a little distance (it lets the horde do the work).

const CLAW_DMG := 12
const HASTE_R := 18.0

var _called: Array = []

func _init() -> void:
	body_id = "scream"; body_scale = 1.35; cap_r = 0.4; cap_h = 2.5
	max_hp = 2200.0; kill_points = 100; reach_pose = true; aim_pose = true
	walk_speed = 2.3; title = "비명꾼"
	cd = {"claw": 0.0, "scream": 3.0}

func _damage_mul(attacker, is_head: bool) -> float:
	var d := _side_dot(attacker)
	if d > 0.35 and (is_head or state == "scream" or state == "scream_wind"):
		_spark(global_position + Vector3(0, 2.4, 0) - global_transform.basis.z * 0.35, Color(1, 0.4, 0.3))
		return 2.5 if is_head else 2.0
	return 1.0

func _pick(to_p: Vector3, dist: float, dy: float, clear: bool) -> bool:
	if dist < 2.2 and dy < 0.8 and dy > -1.6 and ready_cd("claw") and clear:
		state = "claw"; _t = 0.5; cd["claw"] = 1.2; _done = false; _anim_throw(); _snd("sc_claw"); return true
	if dist < 30.0 and ready_cd("scream"):
		state = "scream_wind"; _t = 0.9; _snd("sc_wind"); return true
	return false

func _stop_dist() -> float: return 1.6

func _act(_delta: float, to_p: Vector3, dist: float, dy: float) -> void:
	match state:
		"claw":
			_hold(); _face(to_p)
			if _t <= 0.25 and not _done:
				_done = true
				if dist < 2.6 and dy < 0.8 and _reach_clear(): _hurt(CLAW_DMG, Vector3.ZERO)
			if _t <= 0.0: state = "walk"
		"scream_wind":                                  # head thrown back, then forward
			_hold(); _face(to_p)
			_body.rotation.x = -0.35 * (1.0 - _t / 0.9)
			if _t <= 0.0: state = "scream"; _t = 1.3; _done = false; _body.rotation.x = 0.15
		"scream":
			_hold(); _face(to_p)
			if not _done:
				_done = true; _scream()
			if _t <= 0.0: state = "walk"; cd["scream"] = 9.0; _body.rotation.x = 0.0
		_: state = "walk"

func _scream() -> void:
	_snd("sc_scream", 4.0)
	NetFx.send(self, ["scream"])
	Controls.shake = maxf(Controls.shake, 0.35)
	var head := global_position + Vector3(0, 2.4, 0) - global_transform.basis.z * 0.3
	FxCos.shock(get_parent(), head, Color(1.0, 0.45, 0.35), 5.0, 0.6, true)
	FxCos.shock(get_parent(), global_position + Vector3(0, 0.1, 0), Color(1.0, 0.4, 0.3), HASTE_R, 0.9)
	for z in get_tree().get_nodes_in_group("zombie"):
		if z == self or z.is_in_group("boss"): continue
		if (z as Node3D).global_position.distance_to(global_position) < HASTE_R:
			z.haste = 6.0
			FxCos.pop(get_parent(), (z as Node3D).global_position + Vector3(0, 2.2, 0), Color(1, 0.4, 0.3), 0.8, 0.4)
	if summon.is_valid():                          # three more, but never more than 6 of its own alive at once
		_called = _called.filter(func(z) -> bool: return is_instance_valid(z) and not z._dead)
		for k in mini(3, 6 - _called.size()):
			var a := TAU * k / 3.0 + randf() * 0.6
			var z = summon.call(global_position + Vector3(cos(a), 0, sin(a)) * 2.5)
			if z: _called.append(z)
