class_name BruteBoss
extends Zombie
## Boss: 철근 거한 (rebar brute). Slow, huge, three attacks plus a ranged answer to camping:
##  - swing:  close range concrete fist; walls / fences in between block it (same check as zombies)
##  - charge: from mid range, locked direction; slamming into a wall / car / pillar stuns him for 2 s
##  - slam:   leaps and pounds the ground - a shock wave along the floor: jump, or stand on something, and it misses
##  - debris: the player out of reach for 6 s (up on a roof, behind cover) -> lobs a chunk of concrete;
##            it is a physical rock, so cover still stops it
## Weak point: the torn back (spine) - hits from behind do double damage, with an orange spark.

const B_SPEED := 1.9
const SWING_DIST := 2.9
const SWING_DMG := 25
const CHARGE_DMG := 30
const SLAM_DMG := 35
const SLAM_R := 6.5
const DEBRIS_DMG := 20

signal hp_changed(frac: float)

var state := "walk"
var _t := 0.0                    # time left in the current state
var _cd_swing := 0.0
var _cd_charge := 4.0
var _cd_slam := 6.0
var _cd_debris := 0.0
var _unreach := 0.0              # seconds the player has been out of reach
var _charge_dir := Vector3.ZERO
var _charge_hit := false
var _max := 1.0
var _stars: CPUParticles3D

func _init() -> void:
	body_id = "brute"; body_scale = 1.45; cap_r = 0.45; cap_h = 2.5     # collider narrower / lower than the body: fits the navmesh (0.5 m agents) and under awnings
	max_hp = 3600.0; kill_points = 100; reach_pose = false

func _ready() -> void:
	super._ready()
	_body.hold_ready = false                         # arms swing with the walk (no weapon-ready pose)
	_max = hp
	add_to_group("boss")
	_agent.target_desired_distance = 1.6
	_agent.radius = 0.6
	Sfx.play_at("roar", global_position, 4.0)

func hp_frac() -> float: return clampf(hp / _max, 0.0, 1.0)

## the back is the weak point: hit from behind (attacker behind his facing) = double damage
func hit(dmg: int, is_head: bool = false, attacker = null) -> void:
	if _dead: return
	var mul := 1.0
	if attacker is Node3D:
		var to_a: Vector3 = (attacker as Node3D).global_position - global_position; to_a.y = 0.0
		var fwd := -global_transform.basis.z; fwd.y = 0.0
		if to_a.length() > 0.1 and fwd.normalized().dot(to_a.normalized()) < -0.35:
			mul = 2.0
			FxCos.burst(get_parent(), global_position + Vector3(0, 2.2, 0) + global_transform.basis.z * 0.5,
				{"n": 8, "life": 0.35, "size": 0.14, "vel": Vector2(2, 5), "ramp": FxCos.ramp([Color(1, 0.75, 0.3, 1), Color(1, 0.3, 0.05, 0)])})
	super.hit(int(dmg * mul), false, attacker)
	hp_changed.emit(hp_frac())

## burning / tesla / axe knock work on him, but weaker (he is huge)
func knock(push: Vector3, t := 0.35) -> void:
	super.knock(push * 0.2, t * 0.3)
func stun(t: float) -> void:
	super.stun(t * 0.4)

func _physics_process(delta: float) -> void:
	if _dead: return
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 6.0)
	if _burn > 0.0: _burning(delta)
	if _dead: return
	for k in ["_cd_swing", "_cd_charge", "_cd_slam", "_cd_debris"]: set(k, maxf(0.0, float(get(k)) - delta))
	if player == null: return
	if global_position.y < -8.0 and not respawn_pts.is_empty():
		global_position = _free_spawn(); velocity = Vector3.ZERO
	var to_p: Vector3 = player.global_position - global_position
	var dy := to_p.y
	to_p.y = 0.0
	var dist := to_p.length()
	_t -= delta
	match state:
		"walk": _walk(delta, to_p, dist, dy)
		"swing":
			velocity.x = 0.0; velocity.z = 0.0
			if _t <= 0.25 and not _charge_hit:           # the blow lands near the end of the wind-up
				_charge_hit = true
				if dist <= SWING_DIST + 0.4 and dy < 0.8 and dy > -1.6 and _reach_clear():
					_hurt(SWING_DMG, to_p.normalized() * 6.0)
					_unreach = 0.0
				Sfx.play_at("axe_swing", global_position)
			if _t <= 0.0: state = "walk"
		"charge_wind":                                    # roar, face the player, lock the direction
			velocity.x = 0.0; velocity.z = 0.0
			if dist > 0.2: look_at(global_position + to_p, Vector3.UP)
			_body.rotation.x = 0.25
			if _t <= 0.0:
				_charge_dir = to_p.normalized(); state = "charge"; _t = 1.7; _charge_hit = false; _body.rotation.x = 0.0
		"charge":
			velocity.x = _charge_dir.x * 9.5; velocity.z = _charge_dir.z * 9.5
			_body.drive(0.9, false)
			if not _charge_hit and dist < 1.9 and absf(dy) < 1.4:
				_charge_hit = true; _unreach = 0.0
				_hurt(CHARGE_DMG, _charge_dir * 14.0 + Vector3(0, 0, 0))
			if _t <= 0.0: state = "walk"; _cd_charge = 7.0
		"stunned":
			velocity.x = 0.0; velocity.z = 0.0
			_body.rotation.x = -0.25 + sin(_t * 9.0) * 0.06
			if _t <= 0.0:
				state = "walk"; _body.rotation.x = 0.0
				if _stars: _stars.emitting = false
		"slam_wind":                                      # crouch, then a short hop
			velocity.x = 0.0; velocity.z = 0.0
			if dist > 0.2: look_at(global_position + to_p, Vector3.UP)
			_body.rotation.x = 0.35 * (1.0 - _t / 0.8)
			if _t <= 0.0:
				state = "slam_air"; _t = 0.55; velocity.y = 6.0; _body.rotation.x = -0.2
		"slam_air":
			velocity.x = 0.0; velocity.z = 0.0
			if is_on_floor() and _t < 0.4:
				_slam(); state = "walk"; _cd_slam = 9.0; _body.rotation.x = 0.0
			if _t <= -0.6: state = "walk"; _body.rotation.x = 0.0
		"throw":
			velocity.x = 0.0; velocity.z = 0.0
			if dist > 0.2: look_at(global_position + to_p, Vector3.UP)
			if _t <= 0.2 and not _charge_hit:
				_charge_hit = true; _throw_debris()
			if _t <= 0.0: state = "walk"
	if state != "charge": _body.drive(clampf(Vector2(velocity.x, velocity.z).length() / 4.0, 0.0, 0.55), false)
	if not is_on_floor(): velocity.y -= GRAVITY * delta
	var pre := Vector2(velocity.x, velocity.z).length()
	var want := Vector3(velocity.x, 0, velocity.z) * delta
	move_and_slide()
	if is_on_wall() and is_on_floor() and want.length() > 0.001 and state != "charge":     # step up kerbs / low ledges
		var up := Vector3(0, 0.32, 0)
		if not test_move(global_transform, up) and not test_move(global_transform.translated(up), want * 3.0):
			global_position += up + want
	if state == "walk": _unstick(delta)
	if state == "charge" and _t < 1.55:                  # ran into something solid: stunned
		var post := Vector2(get_real_velocity().x, get_real_velocity().z).length()
		if is_on_wall() and post < pre * 0.45:
			for i in get_slide_collision_count():
				var c := get_slide_collision(i)
				if c.get_collider() is StaticBody3D or c.get_collider() is CSGShape3D:
					_crash(); break

func _walk(delta: float, to_p: Vector3, dist: float, dy: float) -> void:
	_body.rotation.x = 0.0
	var clear := _reach_clear()
	# out of reach = up on something he can't follow, or no walkable path to the player (not merely far away)
	var cut_off := dy > 0.8 or (not _agent.is_target_reachable() and dist < 26.0)
	_unreach = _unreach + delta if cut_off else maxf(0.0, _unreach - delta * 2.0)
	# pick an attack
	if dist <= SWING_DIST and dy < 0.8 and dy > -1.6 and _cd_swing <= 0.0 and clear:
		state = "swing"; _t = 0.75; _cd_swing = 2.2; _charge_hit = false; _body.throw(); return
	if dist < 5.5 and dist > 1.5 and _cd_slam <= 0.0 and absf(dy) < 0.5:
		state = "slam_wind"; _t = 0.8; Sfx.play_at("roar", global_position, -2.0); return
	if dist > 6.5 and dist < 20.0 and _cd_charge <= 0.0 and absf(dy) < 0.8 and _line_clear():
		state = "charge_wind"; _t = 0.9; _cd_charge = 3.0; Sfx.play_at("roar", global_position, 2.0); return
	if _unreach > 6.0 and _cd_debris <= 0.0 and dist < 26.0:
		state = "throw"; _t = 0.7; _cd_debris = 4.5; _charge_hit = false; _body.throw(); return
	# chase along the navmesh
	_repath_t -= delta
	if _repath_t <= 0.0 or player.global_position.distance_squared_to(_agent.target_position) > 4.0:
		_agent.target_position = player.global_position; _repath_t = 0.35
	var next := _agent.get_next_path_position()
	var dir := next - global_position; dir.y = 0.0
	if dir.length() < 0.15 and _agent.is_navigation_finished(): dir = to_p if dist > 1.6 else Vector3.ZERO
	if dir.length() > 0.05:
		dir = dir.normalized()
		var slow := 0.6 if _burn > 0.0 else 1.0
		velocity.x = dir.x * B_SPEED * slow; velocity.z = dir.z * B_SPEED * slow
		look_at(global_position + Vector3(dir.x, 0, dir.z), Vector3.UP)
	else:
		velocity.x = 0.0; velocity.z = 0.0
		if dist > 0.2: look_at(global_position + to_p, Vector3.UP)

## straight run line to the player: nothing solid at knee and chest height
func _line_clear() -> bool:
	var sp := get_world_3d().direct_space_state
	for h in [0.3, 0.8, 1.6]:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, h, 0), player.global_position + Vector3(0, h, 0))
		q.exclude = [get_rid(), player.get_rid()]
		var r := sp.intersect_ray(q)
		if not r.is_empty() and r.collider is StaticBody3D: return false
	return true

func _hurt(dmg: int, push: Vector3) -> void:
	if not player.has_method("take_damage"): return
	player.take_damage(int(dmg * Difficulty.v("z_dmg")))
	if "shove" in player: player.shove = Vector3(push.x, 0, push.z)
	Controls.shake = maxf(Controls.shake, 0.6)

func _crash() -> void:
	state = "stunned"; _t = 2.2; _cd_charge = 7.0
	velocity = Vector3.ZERO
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
	var to_p: Vector3 = player.global_position - global_position
	var flat := Vector2(to_p.x, to_p.z).length()
	var grounded: bool = player.is_on_floor() if player is CharacterBody3D else true
	if flat <= SLAM_R and grounded and absf(to_p.y) < 0.5:
		var k := clampf(1.0 - flat / SLAM_R, 0.35, 1.0)
		_hurt(int(SLAM_DMG * k), Vector3(to_p.x, 0, to_p.z).normalized() * 9.0)
		_unreach = 0.0

## a chunk of concrete lobbed at a player out of reach - a real rock, cover stops it
func _throw_debris() -> void:
	var rock := BruteDebris.new()
	rock.target = player; rock.dmg = int(DEBRIS_DMG * Difficulty.v("z_dmg"))
	get_parent().add_child(rock)
	var from := global_position + Vector3(0, 3.2, 0) - global_transform.basis.z * 0.6
	rock.launch(from, player.global_position + Vector3(0, 0.9, 0), [get_rid()])
	Sfx.play_at("throw", global_position)

## barely moved for 2 s while chasing (not next to the player): sidestep, then hop along the path
var _st_t := 0.0
var _st_from := Vector3.ZERO
var _st_n := 0
func _unstick(delta: float) -> void:
	_st_t += delta
	if _st_t < 2.0: return
	var moved := global_position.distance_to(_st_from)
	var near := global_position.distance_to(player.global_position) < 4.0
	if moved < 0.4 and not near and not _agent.is_navigation_finished():
		_st_n += 1
		var nxt := _agent.get_next_path_position()
		if _st_n >= 2:                                  # still wedged: put him a little along his path
			var d := nxt - global_position; d.y = 0.0
			var to := global_position + d.limit_length(1.5)
			var map := get_world_3d().navigation_map
			global_position = NavigationServer3D.map_get_closest_point(map, to) + Vector3(0, 0.2, 0); _st_n = 0
		else:
			var side := Vector3(-(nxt - global_position).z, 0, (nxt - global_position).x).normalized() * 0.4 * (1.0 if randf() < 0.5 else -1.0)
			if not test_move(global_transform, side): global_position += side
		_agent.target_position = player.global_position
	else:
		_st_n = 0
	_st_t = 0.0; _st_from = global_position

func _die() -> void:
	if _stars: _stars.emitting = false
	state = "dead"
	hp_changed.emit(0.0)
	super._die()
