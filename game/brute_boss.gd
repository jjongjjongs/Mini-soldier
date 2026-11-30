class_name BruteBoss
extends BossBase
## Boss: 철근 거한 (rebar brute). Slow, huge, three attacks plus a ranged answer to camping:
##  - swing:  close range concrete fist; walls / fences in between block it, and so does standing up high
##  - charge: from mid range, locked direction; slamming into a wall / car / pillar stuns him for 2 s
##  - slam:   leaps and pounds the ground - a shock wave along the floor: jump, or stand on something, and it misses
##  - debris: the player out of reach for 6 s (up on a roof, no path) -> lobs a chunk of concrete;
##            it is a physical rock, so cover still stops it
## Weak point: the torn back (spine) - hits from behind do double damage, with an orange spark.

const SWING_DIST := 2.9
const SWING_DMG := 25
const CHARGE_DMG := 30
const SLAM_DMG := 35
const SLAM_R := 6.5
const DEBRIS_DMG := 20

var _charge_dir := Vector3.ZERO
var _stars: CPUParticles3D

func _init() -> void:
	body_id = "brute"; body_scale = 1.45; cap_r = 0.45; cap_h = 2.5     # collider narrower / lower than the body: fits the navmesh (0.5 m agents) and under awnings
	max_hp = 3600.0; kill_points = 100; reach_pose = false
	walk_speed = 1.9; title = "철근 거한"
	cd = {"swing": 0.0, "charge": 4.0, "slam": 6.0, "debris": 0.0}

func _damage_mul(attacker, _is_head: bool) -> float:
	if _side_dot(attacker) < -0.35:
		_spark(global_position + Vector3(0, 2.2, 0) + global_transform.basis.z * 0.5)
		return 2.0
	return 1.0

func _pick(to_p: Vector3, dist: float, dy: float, clear: bool) -> bool:
	if dist <= SWING_DIST and dy < 0.8 and dy > -1.6 and ready_cd("swing") and clear:
		state = "swing"; _t = 0.75; cd["swing"] = 2.2; _done = false; _anim_throw(); return true
	if dist < 5.5 and dist > 1.5 and ready_cd("slam") and absf(dy) < 0.5:
		state = "slam_wind"; _t = 0.8; Sfx.play_at("roar", global_position, -2.0); return true
	if dist > 6.5 and dist < 20.0 and ready_cd("charge") and absf(dy) < 0.8 and _line_clear():
		state = "charge_wind"; _t = 0.9; cd["charge"] = 3.0; Sfx.play_at("roar", global_position, 2.0); return true
	if _unreach > 6.0 and ready_cd("debris") and dist < 26.0:
		state = "throw"; _t = 0.7; cd["debris"] = 4.5; _done = false; _anim_throw(); return true
	return false

func _act(_delta: float, to_p: Vector3, dist: float, dy: float) -> void:
	match state:
		"swing":
			_hold()
			if _t <= 0.25 and not _done:                # the blow lands near the end of the wind-up
				_done = true
				if dist <= SWING_DIST + 0.4 and dy < 0.8 and dy > -1.6 and _reach_clear():
					_hurt(SWING_DMG, to_p.normalized() * 6.0); _unreach = 0.0
				Sfx.play_at("axe_swing", global_position)
			if _t <= 0.0: state = "walk"
		"charge_wind":                                  # roar, face the player, lock the direction
			_hold(); _face(to_p)
			_body.rotation.x = 0.25
			if _t <= 0.0:
				_charge_dir = to_p.normalized(); state = "charge"; _t = 1.7; _done = false; _body.rotation.x = 0.0
				NetFx.send(self, ["roar"])
		"charge":
			velocity.x = _charge_dir.x * 9.5; velocity.z = _charge_dir.z * 9.5
			_body.drive(0.9, false)
			if not _done and dist < 1.9 and absf(dy) < 1.4:
				_done = true; _unreach = 0.0
				_hurt(CHARGE_DMG, _charge_dir * 14.0)
			if _t <= 0.0: state = "walk"; cd["charge"] = 7.0
		"stunned":
			_hold()
			_body.rotation.x = -0.25 + sin(_t * 9.0) * 0.06
			if _t <= 0.0:
				state = "walk"; _body.rotation.x = 0.0
				if _stars: _stars.emitting = false
		"slam_wind":                                    # crouch, then a short hop
			_hold(); _face(to_p)
			_body.rotation.x = 0.35 * (1.0 - _t / 0.8)
			if _t <= 0.0:
				state = "slam_air"; _t = 0.55; velocity.y = 6.0; _body.rotation.x = -0.2
		"slam_air":
			_hold()
			if is_on_floor() and _t < 0.4:
				_slam(); state = "walk"; cd["slam"] = 9.0; _body.rotation.x = 0.0
			if _t <= -0.6: state = "walk"; _body.rotation.x = 0.0
		"throw":
			_hold(); _face(to_p)
			if _t <= 0.2 and not _done:
				_done = true; _throw_debris()
			if _t <= 0.0: state = "walk"
		_: state = "walk"

func _moving_anim() -> bool: return state != "charge"
func _steps_up() -> bool: return state != "charge"

func _after_move(pre: float) -> void:
	if state == "charge" and _t < 1.55:                  # ran into something solid: stunned
		var post := Vector2(get_real_velocity().x, get_real_velocity().z).length()
		if is_on_wall() and post < pre * 0.45:
			for i in get_slide_collision_count():
				var c := get_slide_collision(i)
				if c.get_collider() is StaticBody3D or c.get_collider() is CSGShape3D:
					_crash(); break

func _crash() -> void:
	state = "stunned"; _t = 2.2; cd["charge"] = 7.0
	velocity = Vector3.ZERO
	NetFx.send(self, ["crash"])
	Sfx.play_at("slam", global_position, -4.0); Controls.shake = maxf(Controls.shake, 0.4)
	FxCos.burst(get_parent(), global_position + Vector3(0, 1.4, 0) + _charge_dir * 0.8,
		{"n": 18, "life": 0.7, "size": 0.35, "vel": Vector2(1.5, 4), "grav": Vector3(0, -6, 0), "mat": FxCos.glow_mat("glow", false),
		 "ramp": FxCos.ramp([Color(0.6, 0.57, 0.52, 0.9), Color(0.45, 0.42, 0.4, 0.0)])})
	if _stars == null:
		_stars = FxCos.emitter({"n": 6, "life": 0.9, "size": 0.18, "dir": Vector3.UP, "spread": 10.0, "vel": Vector2(0.1, 0.3), "grav": Vector3.ZERO,
			"box": Vector3(0.45, 0.05, 0.45), "ramp": FxCos.ramp([Color(1, 0.95, 0.4, 1), Color(1, 0.9, 0.3, 0)])})
		add_child(_stars); _stars.position = Vector3(0, 3.2, 0)
	_stars.emitting = true

## ground pound: a ring along the floor. Misses a player in the air or standing up on something.
func _slam() -> void:
	Sfx.play_at("slam", global_position, 2.0)
	Controls.shake = maxf(Controls.shake, 0.9)
	FxCos.shock(get_parent(), global_position + Vector3(0, 0.12, 0), Color(0.85, 0.7, 0.5), SLAM_R, 0.5)
	FxCos.burst(get_parent(), global_position + Vector3(0, 0.3, 0),
		{"n": 26, "life": 0.9, "size": 0.6, "vel": Vector2(3, 7), "dir": Vector3.UP, "spread": 80.0, "grav": Vector3(0, -3, 0),
		 "mat": FxCos.glow_mat("glow", false), "ramp": FxCos.ramp([Color(0.62, 0.55, 0.45, 0.8), Color(0.5, 0.45, 0.4, 0.0)])})
	NetFx.world(["slam", global_position, SLAM_R])
	var keep := player
	for t in _all_targets():
		var to_p: Vector3 = (t as Node3D).global_position - global_position
		var flat := Vector2(to_p.x, to_p.z).length()
		if flat <= SLAM_R and grounded(t) and absf(to_p.y) < 0.5:
			var k := clampf(1.0 - flat / SLAM_R, 0.35, 1.0)
			player = t; _hurt(int(SLAM_DMG * k), Vector3(to_p.x, 0, to_p.z).normalized() * 9.0)
			_unreach = 0.0
	player = keep

## a chunk of concrete lobbed at a player out of reach - a real rock, cover stops it
func _throw_debris() -> void:
	var rock := BruteDebris.new()
	rock.target = player; rock.dmg = int(DEBRIS_DMG * Difficulty.v("z_dmg"))
	get_parent().add_child(rock)
	var from := global_position + Vector3(0, 3.2, 0) - global_transform.basis.z * 0.6
	rock.launch(from, player.global_position + Vector3(0, 0.9, 0), [get_rid()])
	NetFx.world(["rock", from, player.global_position + Vector3(0, 0.9, 0)])
	Sfx.play_at("throw", global_position)

func _die() -> void:
	if _stars: _stars.emitting = false
	super._die()
