class_name BossBase
extends Zombie
## Shared boss machinery (every 5th wave, WaveManager.BOSSES): big body on the zombie skeleton, a state
## machine (walk -> an attack state -> walk), navmesh chase that steps up kerbs and unsticks itself,
## an HP bar signal and a per-boss damage multiplier (weak points / armour).
## A boss subclass fills in: _init (body, size, hp), _pick (start an attack from "walk"), _act (run its
## attack states), optionally _damage_mul and _after_move.
## "Out of reach" (_unreach): the player is up on something it can't follow, or has no walkable path to it -
## every boss has a ranged answer after a few seconds of that, which cover can still block.

signal hp_changed(frac: float)

var state := "walk"
var _t := 0.0                    # time left in the current state
var cd := {}                     # attack name -> seconds until it can be used again
var _unreach := 0.0
var _max := 1.0
var _done := false               # one-shot flag inside an attack state (the blow / throw happened)
var walk_speed := 1.9
var alive := true                # (radar / kill feed read this on attackers)
var title := "보스"
var aim_pose := false            # arms held forward (shield / reaching) instead of swinging with the walk
var summon: Callable             # WaveManager: spawn a zombie at a point (counted in the wave)

func _ready() -> void:
	super._ready()
	if not reach_pose: _body.hold_ready = false      # arms swing with the walk (no weapon-ready pose)
	_max = hp
	add_to_group("boss")
	_agent.target_desired_distance = 1.6
	_voice.say(self, "roar", 4.0)

func hp_frac() -> float: return clampf(hp / _max, 0.0, 1.0)

func ready_cd(k: String) -> bool: return float(cd.get(k, 0.0)) <= 0.0

## weak points / armour: damage multiplier for a hit from `attacker`
func _damage_mul(_attacker, _is_head: bool) -> float: return 1.0

func hit(dmg: int, is_head: bool = false, attacker = null) -> void:
	if _dead: return
	var mul := _damage_mul(attacker, is_head)
	super.hit(maxi(1, int(dmg * mul)), false, attacker)
	hp_changed.emit(hp_frac())

## what a round sounds like on `z` (a Zombie, a boss or a co-op NetZombie): flesh / head / shield / weak / tank / ice
static func impact_mat(z: Node3D, attacker, is_head: bool) -> String:
	if z.get("_frozen_t") != null and float(z.get("_frozen_t")) > 0.0: return "ice"
	var bid := String(z.get("body_id")) if z.get("body_id") != null else ""
	var d := 0.0
	if attacker is Node3D:
		var to_a: Vector3 = (attacker as Node3D).global_position - z.global_position; to_a.y = 0.0
		var fwd := -z.global_transform.basis.z; fwd.y = 0.0
		if to_a.length() > 0.1 and fwd.length() > 0.01: d = fwd.normalized().dot(to_a.normalized())
	match bid:
		"armor": if d > 0.35: return "shield"
		"brute": if d < -0.35: return "weak"
		"fire": if d < -0.35 and z.get("_tanks_ok") != false: return "tank"
		"scream": if d > 0.35 and is_head: return "weak"
	return "head" if is_head else "flesh"

## the attacker's side relative to the facing: 1 = straight in front, -1 = straight behind
func _side_dot(attacker) -> float:
	if not (attacker is Node3D): return 0.0
	var to_a: Vector3 = (attacker as Node3D).global_position - global_position; to_a.y = 0.0
	var fwd := -global_transform.basis.z; fwd.y = 0.0
	if to_a.length() < 0.1: return 0.0
	return fwd.normalized().dot(to_a.normalized())

func _spark(at: Vector3, c := Color(1, 0.75, 0.3)) -> void:
	FxCos.burst(get_parent(), at, {"n": 8, "life": 0.35, "size": 0.14, "vel": Vector2(2, 5), "ramp": FxCos.ramp([Color(c.r, c.g, c.b, 1), Color(c.r, c.g * 0.4, 0.05, 0)])})

## burning / tesla / axe knock work on a boss, but weaker
func knock(push: Vector3, t := 0.35) -> void:
	super.knock(push * 0.2, t * 0.3)
func stun(t: float) -> void:
	super.stun(t * 0.4)

func _physics_process(delta: float) -> void:
	if _dead: return
	if _flash > 0.0: _flash = maxf(0.0, _flash - delta * 6.0)
	if _burn > 0.0: _burning(delta)
	if _dead: return
	if _slow_t > 0.0: _slow_t -= delta
	if _frozen_t > 0.0:                               # 냉동: stands frozen (half as long as a zombie)
		_frozen_t -= delta
		velocity.x = 0.0; velocity.z = 0.0
		if not is_on_floor(): velocity.y -= GRAVITY * delta
		move_and_slide()
		if _frozen_t <= 0.0: _thaw()
		return
	if _chill > 0.0:
		_chill_hold -= delta
		if _chill_hold <= 0.0: _chill = maxf(0.0, _chill - delta * 0.5); ZFx.chill(self, _chill * 0.7)
	for k in cd.keys(): cd[k] = maxf(0.0, float(cd[k]) - delta)
	_retarget(delta)
	if player == null: return
	_voice.tick(self, delta, Vector2(velocity.x, velocity.z).length(), global_position.distance_to(player.global_position))
	if global_position.y < -8.0 and not respawn_pts.is_empty():
		global_position = _free_spawn(); velocity = Vector3.ZERO
	var to_p: Vector3 = player.global_position - global_position
	var dy := to_p.y
	to_p.y = 0.0
	var dist := to_p.length()
	_t -= delta
	if state == "walk": _walk(delta, to_p, dist, dy)
	else: _act(delta, to_p, dist, dy)
	if state != "dead" and _moving_anim(): _body.drive(clampf(Vector2(velocity.x, velocity.z).length() / 4.0, 0.0, 0.55), aim_pose)
	if not is_on_floor(): velocity.y -= GRAVITY * delta
	var pre := Vector2(velocity.x, velocity.z).length()
	var want := Vector3(velocity.x, 0, velocity.z) * delta
	StepUp.step(self, delta)
	move_and_slide()
	if is_on_wall() and is_on_floor() and want.length() > 0.001 and _steps_up():     # step up kerbs / low ledges
		var up := Vector3(0, 0.32, 0)
		if not test_move(global_transform, up) and not test_move(global_transform.translated(up), want * 3.0):
			global_position += up + want
	if state == "walk": _unstick(delta)
	_after_move(pre)

## overridable hooks
func _pick(_to_p: Vector3, _dist: float, _dy: float, _clear: bool) -> bool: return false
func _act(_delta: float, _to_p: Vector3, _dist: float, _dy: float) -> void: state = "walk"
func _after_move(_pre: float) -> void: pass
func _moving_anim() -> bool: return true
func _steps_up() -> bool: return true

func _walk(delta: float, to_p: Vector3, dist: float, dy: float) -> void:
	_body.rotation.x = 0.0
	var clear := _reach_clear()
	var cut_off := dy > 0.8 or (not _agent.is_target_reachable() and dist < 26.0)
	_unreach = _unreach + delta if cut_off else maxf(0.0, _unreach - delta * 2.0)
	if _pick(to_p, dist, dy, clear): return
	_repath_t -= delta
	if _repath_t <= 0.0 or player.global_position.distance_squared_to(_agent.target_position) > 4.0:
		_agent.target_position = player.global_position; _repath_t = 0.35
	var next := _agent.get_next_path_position()
	var dir := next - global_position; dir.y = 0.0
	if dir.length() < 0.15 and _agent.is_navigation_finished(): dir = to_p if dist > _stop_dist() else Vector3.ZERO
	if dir.length() > 0.05:
		dir = dir.normalized()
		var slow := (0.6 if _burn > 0.0 else 1.0) * (1.0 - 0.4 * _chill) * (_slow_k if _slow_t > 0.0 else 1.0)
		velocity.x = dir.x * walk_speed * slow; velocity.z = dir.z * walk_speed * slow
		look_at(global_position + Vector3(dir.x, 0, dir.z), Vector3.UP)
	else:
		velocity.x = 0.0; velocity.z = 0.0
		_face(to_p)

func _stop_dist() -> float: return 1.6

## every player an area attack can reach (co-op: all who are up; solo: the player)
func _all_targets() -> Array:
	if Net.game: return Net.game.targets()
	return [player] if player else []

## on the ground at that spot (not jumping / standing on a car): local player or a teammate's report
static func grounded(p: Node) -> bool:
	if p is RemotePlayer: return (p as RemotePlayer).net_floor
	return (p as CharacterBody3D).is_on_floor() if p is CharacterBody3D else true

## an attack sound, at the boss, heard on every co-op phone
func _snd(name: String, db := 0.0) -> void:
	Sfx.play_at(name, global_position + Vector3(0, 1.5, 0), db)
	NetFx.send(self, ["snd", name, db])

## the attack wind-up animation, mirrored on co-op clients
func _anim_throw() -> void:
	_body.throw()
	if Net.game: Net.game.zombie_event(self, "throw")

func _face(to_p: Vector3) -> void:
	if Vector2(to_p.x, to_p.z).length() > 0.2: look_at(global_position + Vector3(to_p.x, 0, to_p.z), Vector3.UP)

func _hold() -> void:
	velocity.x = 0.0; velocity.z = 0.0

## straight line to the player: nothing solid at knee, waist and chest height
func _line_clear() -> bool:
	var sp := get_world_3d().direct_space_state
	for h in [0.3, 0.8, 1.6]:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, h, 0), player.global_position + Vector3(0, h, 0))
		q.exclude = [get_rid(), player.get_rid()]
		var r := sp.intersect_ray(q)
		if not r.is_empty() and r.collider is StaticBody3D: return false
	return true

## is there a solid wall between two points (shots / flames / blasts: layer 1 only, not the invisible zone walls)
func _blocked(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1
	q.exclude = [get_rid(), player.get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return not r.is_empty() and r.collider is StaticBody3D

func _hurt(dmg: int, push: Vector3) -> void:
	if not player.has_method("take_damage"): return
	player.take_damage(int(dmg * Difficulty.v("z_dmg")))
	if "shove" in player and push.length() > 0.01: player.shove = Vector3(push.x, 0, push.z)
	Controls.shake = maxf(Controls.shake, 0.6)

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
		if _st_n >= 2:                                  # still wedged: put it a little along its path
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
	alive = false
	state = "dead"
	hp_changed.emit(0.0)
	super._die()
