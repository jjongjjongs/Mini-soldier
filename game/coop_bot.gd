class_name CoopBot
extends CharacterBody3D
## Co-op survival: an AI squad mate the host added in the room (runs on the host only; clients see a RemotePlayer
## puppet fed by NetGame). Sticks with the players, shoots the nearest zombie it can see, backs off from ones that
## get too close, goes down at 0 HP like a player (a teammate standing next to it for 2.5 s gets it back up).
## Zombies and bosses treat it like a player (take_damage / shove / net_floor).
## Upgrades: it shares the host's in-run 강화 상점 levels (공격력 / 이동속도 / 최대체력 / 무기레벨) - the squad levels up together.
## Revive: when a squad mate is down it runs over (covering itself from zombies right on top of it) and stands by them.

const SPEED := 4.2
const GRAVITY := 20.0
const SIGHT := 26.0
const SPREAD := {"rookie": 6.0, "reg": 4.0, "vet": 2.6, "elite": 1.6}
const REACT := {"rookie": 0.7, "reg": 0.45, "vet": 0.3, "elite": 0.2}

var ai_id := 1
var bot_name := "AI"
var diff := "reg"
var alive := true
var downed := false
var dead := false
var net_floor := true
var hp := 100
var shove := Vector3.ZERO
var wid := "m4"
var _body: Soldier
var _agent: NavigationAgent3D
var _target: Node3D
var _seek_t := 0.0
var _react := 0.0
var _shot_t := 0.0
var _ammo := 30
var _reload := 0.0
var _bleed := 0.0
var _revive := 0.0
var _path_t := 0.0
var _firing := false
var _muzzle: Node3D
var on_shot: Callable                 # NetGame: mirror the shot to clients
var _hp_max_seen := 100
var _rescue: Node3D                   # the downed squad mate it is going to
var _stuck_t := 0.0                   # rescuing but not getting closer (the mate lies where the paths don't go)
var _stuck_d := INF

func _ready() -> void:
	add_to_group("coop_ai")
	collision_layer = 0; collision_mask = 1
	set_collision_mask_value(2, true)
	StepUp.setup(self)
	_body = Soldier.new()
	_body.body = ["rookie", "scout", "tech", "sniper", "heavy"][(ai_id - 1) % 5]
	add_child(_body); _body.scale = Vector3.ONE * Soldier.WORLD
	_body.setup(Color(0.55, 0.6, 0.65))
	_body.set_weapon(wid)
	_muzzle = Node3D.new(); _muzzle.position = Vector3(0.22, 1.3, -0.6) * Soldier.WORLD; add_child(_muzzle)
	var col := CollisionShape3D.new(); var cs := CapsuleShape3D.new(); cs.radius = 0.35 * Soldier.WORLD; cs.height = 1.9 * Soldier.WORLD
	col.shape = cs; col.position = Vector3(0, 0.95 * Soldier.WORLD, 0); add_child(col)
	_agent = NavigationAgent3D.new(); _agent.path_desired_distance = 0.6; _agent.target_desired_distance = 1.0; add_child(_agent)
	_ammo = _mag()
	_hp_max_seen = Controls.hp_max; hp = Controls.hp_max
	if Profile.owns("zw_medic"):                  # the host bought the 메디 펄스: the AI mates carry one too (host's level)
		med_lv = Profile.wlevel("medic"); med_n = int(MediPulse.stats(med_lv)["mag"])

## the host's 강화 상점 levels, applied to this bot too
func _mag() -> int: return int(Weapons.get_w(wid)["mag"]) + Controls.mag_bonus
func _sync_upgrades() -> void:
	if Controls.hp_max != _hp_max_seen:           # 최대체력 bought: the bot gets the same +25
		if alive: hp += Controls.hp_max - _hp_max_seen
		_hp_max_seen = Controls.hp_max

func take_damage(dmg: int) -> void:
	if not alive: return
	hp -= MediPulse.guarded(self, dmg)
	if hp <= 0:
		hp = 0; alive = false; downed = true; _bleed = 30.0; _revive = 0.0
		_body.set_dead(true); _firing = false
		Sfx.play_at("die", global_position)

func hit(_dmg: int, _is_head := false, _attacker = null) -> void:
	pass                                            # no friendly fire

func _physics_process(dt: float) -> void:
	net_floor = is_on_floor()
	if not is_on_floor(): velocity.y -= GRAVITY * dt
	if dead:
		velocity.x = 0.0; velocity.z = 0.0; move_and_slide(); return
	if downed:
		_bleed -= dt
		var helper := false
		for p in _squad():
			if p != self and (p as Node3D).global_position.distance_to(global_position) < 2.5: helper = true
		_revive = _revive + dt if helper else maxf(0.0, _revive - dt * 2.0)
		if _revive >= 2.5:
			downed = false; alive = true; hp = Controls.hp_max / 2; _body.set_dead(false); Sfx.play_at("ui", global_position)
		elif _bleed <= 0.0:
			downed = false; dead = true
		velocity.x = 0.0; velocity.z = 0.0; move_and_slide(); return
	_sync_upgrades()
	_medic_ai(dt)
	if shove.length() > 0.01:
		velocity.x = shove.x; velocity.z = shove.z; shove = shove.move_toward(Vector3.ZERO, dt * 18.0)
		move_and_slide(); return
	_seek_t -= dt
	if _seek_t <= 0.0:
		_seek_t = 0.25
		var nt := _nearest_zombie()
		if nt != _target: _target = nt; _react = float(REACT.get(diff, 0.45))
	_fight(dt)
	_move(dt)

## 메디 펄스 (when the host owns it): charges come back like the player's; the bot pulses when two of the squad
## nearby are hurt (60 or less), anyone nearby is low (35 or less), or (Lv5) a downed mate is in range
var med_lv := -1
var med_n := 0
var _med_t := 0.0
var _med_look := 0.0
var _med_rev_wave := -1
func _medic_ai(dt: float) -> void:
	if med_lv < 0 or Net.game == null: return
	var w := MediPulse.stats(med_lv)
	if med_n < int(w["mag"]):
		_med_t += dt
		if _med_t >= float(w["recharge"]): _med_t = 0.0; med_n += 1
	_med_look -= dt
	if _med_look > 0.0 or med_n <= 0: return
	_med_look = 0.5
	var R := float(w["area"]) * 0.85
	var low := 0; var crit := false
	for t in Net.game.targets():
		if MediPulse._flat((t as Node3D).global_position, global_position) > R: continue
		var h := 100.0 * float(_hp_of(t)) / float(maxi(1, Controls.hp_max))
		if h <= 60.0: low += 1
		if h <= 35.0: crit = true
	var rev := int(w.get("revive", 0)) > 0 and _med_rev_wave != Controls.wave and not MediPulse._downed_near(global_position, w).is_empty()
	if low < 2 and not crit and not rev: return
	med_n -= 1
	if med_n < int(w["mag"]) and _med_t <= 0.0: _med_t = 0.0
	if rev: _med_rev_wave = Controls.wave
	Net.p_event.rpc("medic", [global_position, med_lv, rev])
	MediPulse.apply(get_tree().current_scene, global_position, med_lv, rev)
func _hp_of(t: Node) -> int:
	if t is PlayerBody: return Controls.hp
	if t is RemotePlayer: return (t as RemotePlayer).hp
	if t is CoopBot: return (t as CoopBot).hp
	return 100
## 메디 펄스 Lv5: back up where it lies
func get_up(h: int) -> void:
	if not downed: return
	downed = false; alive = true; hp = clampi(h, 1, Controls.hp_max); _revive = 0.0; _body.set_dead(false)

## the players / AI who are up (for following and reviving)
func _squad() -> Array:
	return Net.game.targets() if Net.game else []

func _nearest_zombie() -> Node3D:
	var best: Node3D = null; var bd := SIGHT
	var sp := get_world_3d().direct_space_state
	for z in get_tree().get_nodes_in_group("zombie"):
		if z._dead: continue
		var d: float = (z as Node3D).global_position.distance_to(global_position)
		if d >= bd: continue
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.5, 0), (z as Node3D).global_position + Vector3(0, 1.2, 0))
		q.collision_mask = 1; q.exclude = [get_rid(), (z as CollisionObject3D).get_rid()]
		if not Allies.ray(sp, q, self).is_empty(): continue   # (a teammate in the way doesn't hide it)
		bd = d; best = z
	return best

func _fight(dt: float) -> void:
	_firing = false
	if _reload > 0.0:
		_reload -= dt
		if _reload <= 0.0: _ammo = _mag()
		return
	if _target == null or not is_instance_valid(_target) or _target._dead: return
	var to := _target.global_position - global_position; to.y = 0.0
	if to.length() > 0.1: look_at(global_position + to, Vector3.UP)
	_react -= dt
	if _react > 0.0: return
	_firing = true
	_shot_t -= dt
	if _shot_t > 0.0: return
	var w := Weapons.get_w(wid)
	_shot_t = 60.0 / float(w["rpm"]) * (1.25 if diff in ["rookie", "reg"] else 1.0)
	_ammo -= 1
	if _ammo <= 0: _reload = float(w["reload"]) * Controls.reload_mult
	var from := global_position + Vector3(0, 1.5, 0)
	var aim: Vector3 = _target.global_position + Vector3(0, randf_range(1.0, 1.8), 0)
	var s := deg_to_rad(float(SPREAD.get(diff, 4.0)))
	var dir := (aim - from).normalized().rotated(Vector3.UP, randf_range(-s, s))
	dir = dir.rotated(global_transform.basis.x, randf_range(-s, s))
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 60.0); q.collision_mask = 1; q.exclude = [get_rid()]
	var h := Allies.ray(get_world_3d().direct_space_state, q, self)   # through the players in front of it
	var end := from + dir * 60.0
	if not h.is_empty():
		end = h.position
		var c = h.collider
		if c and c.is_in_group("zombie") and c.has_method("hit"):
			var head: bool = h.position.y > c.global_position.y + 1.55
			var dmg := int(round(randi_range(int(w["dmg"][0]), int(w["dmg"][1])) * (2 if head else 1) * Controls.dmg_mult))
			c.hit(dmg, head, self)
	FxCos.tracer("tr_basic", get_tree().current_scene, _muzzle.global_position, end)
	var snd := "shot_" + wid if Sfx.has("shot_" + wid) else "shot"
	Sfx.play_at(snd, global_position, -6.0)
	_body.shoot()
	if on_shot.is_valid(): on_shot.call(self, _muzzle.global_position, end)

## a squad mate who is down (the host's own soldier, a client's puppet, another AI), nearest first
func _downed_mate() -> Node3D:
	if Net.game == null: return null
	var best: Node3D = null; var bd := 45.0
	var cands := []
	if Net.game.downed and is_instance_valid(Net.game.player): cands.append(Net.game.player)
	for id in Net.game.puppets:
		var rp: RemotePlayer = Net.game.puppets[id]
		if is_instance_valid(rp) and rp.downed: cands.append(rp)
	for aid in Net.game.ais:
		var cb: CoopBot = Net.game.ais[aid]
		if is_instance_valid(cb) and cb != self and cb.downed: cands.append(cb)
	for c in cands:
		var d := (c as Node3D).global_position.distance_to(global_position)
		if d < bd: bd = d; best = c
	return best

## stay with the squad: walk to the nearest player when more than 7 m away, back off from zombies within 3.5 m;
## a downed mate comes first - run to them and stay at their side until they are up
func _move(dt: float) -> void:
	var was := _rescue
	_rescue = _downed_mate()
	if _rescue != was: _stuck_t = 0.0; _stuck_d = INF
	if _rescue:
		var dir2 := Vector3.ZERO
		var to_r := _rescue.global_position - global_position; to_r.y = 0.0
		var close: bool = _target != null and is_instance_valid(_target) and not _target._dead and _target.global_position.distance_to(global_position) < 1.6
		if close:                                       # one is chewing on it: a step back, still beside the mate
			var away := global_position - _target.global_position; away.y = 0.0
			if to_r.length() < 2.0: dir2 = away.normalized() * 0.6
		elif to_r.length() > 1.3:
			# not getting closer for 1.5 s (behind cars / on a ledge the walk paths don't reach): climb over to a free
			# spot right beside them
			if to_r.length() < _stuck_d - 0.3: _stuck_d = to_r.length(); _stuck_t = 0.0
			else: _stuck_t += dt
			if _stuck_t > 1.5 and to_r.length() < 12.0 and _hop_to(_rescue.global_position):
				_stuck_t = 0.0; _stuck_d = INF
			_path_t -= dt
			if _path_t <= 0.0: _path_t = 0.3; _agent.target_position = _rescue.global_position
			var nx := _agent.get_next_path_position() - global_position; nx.y = 0.0
			if nx.length() > 0.1: dir2 = nx.normalized()
			elif to_r.length() > 0.1: dir2 = to_r.normalized()
		var sp2 := SPEED * Controls.speed_mult * 1.15                 # hurrying
		velocity.x = dir2.x * sp2; velocity.z = dir2.z * sp2
		if dir2 != Vector3.ZERO and not _firing: look_at(global_position + dir2, Vector3.UP)
		_body.drive(clampf(dir2.length(), 0.0, 1.0) * 0.75, true)
		StepUp.step(self, dt)
		move_and_slide()
		return
	var lead: Node3D = null; var ld := INF
	for p in _squad():
		if p == self or p is CoopBot: continue
		var d := (p as Node3D).global_position.distance_to(global_position)
		if d < ld: ld = d; lead = p
	var dir := Vector3.ZERO
	if _target and is_instance_valid(_target) and not _target._dead:
		var away := global_position - _target.global_position; away.y = 0.0
		if away.length() < 3.5: dir = away.normalized()
	if dir == Vector3.ZERO and lead and ld > 7.0:
		_path_t -= dt
		if _path_t <= 0.0: _path_t = 0.4; _agent.target_position = lead.global_position
		var nxt := _agent.get_next_path_position() - global_position; nxt.y = 0.0
		if nxt.length() > 0.1: dir = nxt.normalized()
	velocity.x = dir.x * SPEED * Controls.speed_mult; velocity.z = dir.z * SPEED * Controls.speed_mult
	if dir != Vector3.ZERO and not _firing: look_at(global_position + dir, Vector3.UP)
	_body.drive(clampf(dir.length(), 0.0, 1.0) * 0.6, true)
	StepUp.step(self, dt)
	move_and_slide()

## put the bot on a free spot ~1 m from `at` (tries a ring of points, keeps clear of walls)
func _hop_to(at: Vector3) -> bool:
	for k in 8:
		var a := TAU * k / 8.0
		var p := at + Vector3(cos(a), 0.0, sin(a)) * 1.1 + Vector3(0, 0.15, 0)
		var t := Transform3D(global_transform.basis, p)
		if test_move(t, Vector3(0, 0.05, 0)): continue                  # inside something
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.8, 0), p + Vector3(0, 0.8, 0)); q.collision_mask = 1
		q.exclude = [get_rid()]
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty(): continue   # not through a wall
		global_position = p; velocity = Vector3.ZERO
		return true
	return false

## state for clients: same layout as a player's report
func report() -> PackedFloat32Array:
	var flags := (2 if _firing else 0) | (4 if downed else 0) | (8 if dead else 0) | (16 if is_on_floor() else 0)
	return PackedFloat32Array([global_position.x, global_position.y, global_position.z, rotation.y, 0.0,
		clampf(Vector2(velocity.x, velocity.z).length() / 5.0, 0.0, 1.0), flags, hp])
