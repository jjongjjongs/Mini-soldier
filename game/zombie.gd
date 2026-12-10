class_name Zombie
extends CharacterBody3D
## M2 enemy (mini zombie body on the soldier rig): NavMesh chase -> swipe attack. Headshot aware.

const SPEED := 2.4
const GRAVITY := 20.0
const ATTACK_DIST := 1.8
const ATTACK_COOL := 1.1
const ATTACK_DMG := 10
const MAX_HP := 60.0

signal died

var hp_scale := 1.0
var body_id := "zombie"             # Soldier.BODIES key (bosses: their own body)
var body_scale := 1.0
var cap_r := 0.4
var cap_h := 2.1
var max_hp := MAX_HP
var kill_points := 10
var net_id := 0                   # co-op: id in the host's zombie list
var _last_by: Node = null          # who landed the last hit (kill credit)
var _tgt_t := 0.0
var haste := 0.0                   # screamer buff: seconds left at +50% speed
var reach_pose := true             # arms reaching forward (zombie); bosses swing their arms
var spd_scale := 1.0
var hp := MAX_HP
var _atk_cd := 0.0
var _warmup := 0.6   # idle until the nav map is synced
var _dead := false
var _last_head := false
var _repath_t := 0.0
var _agent: NavigationAgent3D
var _voice: ZVoice                    # groans / snarls / attack / hurt / death / feet (bosses: their own set)
var _body: Soldier
var _flash := 0.0
var _knock := Vector3.ZERO           # heavy hits (axe): shoved back, no walking for a moment
var _stagger := 0.0
var _burn := 0.0                     # flamethrower: seconds left on fire
var _burn_dps := 0.0
var _burn_by: Node = null
var _burn_tick := 0.0
var _fire: CPUParticles3D
var _slow_t := 0.0                   # 전기톱 5강 etc.: slowed for a while (speed x _slow_k)
var _slow_k := 1.0
var _chill := 0.0                    # 냉동총: 0..1 building up (slower and slower), 1 = frozen solid
var _chill_hold := 0.0
var _frozen_t := 0.0                 # frozen: can't move / attack, every hit does x _frozen_mult
var _frozen_mult := 2.0
var _crust: Node3D
var lure_pos := Vector3.ZERO         # 미끼 폭탄: walk to this instead of the player while lure_t > 0
var lure_t := 0.0
var player: Node3D
var practice := false               # 훈련장 좀비 표적: stands still, its kills give no missions / points
var respawn_pts: Array = []      # where a hopelessly stuck zombie is put back (wave spawns)
var _stuck_t := 0.0
var _stuck_hits := 0
var _climbing := false
static var use_jump_links := false   # 제작 · 맵 survival: also take the auto ledge links (up a ledge = haul up; down = walk off)
var _climb_tw: Tween
var _stuck_from := Vector3.ZERO

func _ready() -> void:
	# never inherit a 'platform' velocity from a body we stood on (e.g. another character that respawned far away)
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	set_collision_mask_value(2, true)   # invisible zone walls (layer 2) stop bodies, not shots
	add_to_group("zombie")
	StepUp.setup(self)                  # the same walking rules as the players: slopes at full speed, steps, edges
	hp = max_hp * hp_scale * Difficulty.v("z_hp")
	_voice = ZVoice.new(body_id)
	# body: the soldier rig with the zombie mesh, arms reaching forward (the pistol-ready pose, gun hidden)
	_body = Soldier.new(); _body.body = body_id; _body.cheap = true
	add_child(_body); _body.scale = Vector3.ONE * body_scale
	_body.setup(Color(0.35, 0.55, 0.28))
	if reach_pose:
		_body.set_weapon("pistol")
		if _body._wmodel: _body._wmodel.visible = false
	_body.drive(0.0, true)
	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new(); cs.radius = cap_r; cs.height = cap_h
	col.shape = cs; col.position = Vector3(0, cap_h * 0.5, 0)
	add_child(col)
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.5
	_agent.target_desired_distance = ATTACK_DIST * 0.8
	_agent.link_reached.connect(_on_link)
	if use_jump_links: _agent.navigation_layers = 1 | JumpLinks.LAYER      # made maps: the ledges found for the bots, climbed
	add_child(_agent)
	if Net.is_host() and Net.game: Net.game.reg_zombie(self)

func _physics_process(delta: float) -> void:
	if _dead:
		return
	if _flash > 0.0:   # hit: a quick flinch backwards
		_flash = maxf(0.0, _flash - delta * 6.0)
		_body.rotation.x = -0.18 * _flash
	if _climbing:
		velocity = Vector3.ZERO
		return
	if _burn > 0.0: _burning(delta)
	if _dead: return
	if _slow_t > 0.0: _slow_t -= delta
	lure_t = maxf(0.0, lure_t - delta)
	if _frozen_t > 0.0:
		_frozen_t -= delta
		velocity.x = 0.0; velocity.z = 0.0
		if not is_on_floor(): velocity.y -= GRAVITY * delta
		move_and_slide()
		if _frozen_t <= 0.0: _thaw()
		return
	if _chill > 0.0:
		_chill_hold -= delta
		if _chill_hold <= 0.0:
			_chill = maxf(0.0, _chill - delta * 0.5); ZFx.chill(self, _chill * 0.7)
	if _stagger > 0.0:
		_stagger -= delta
		velocity.x = _knock.x; velocity.z = _knock.z
		_knock = _knock.move_toward(Vector3.ZERO, delta * 14.0)
		if not is_on_floor(): velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	_atk_cd = maxf(0.0, _atk_cd - delta)
	haste = maxf(0.0, haste - delta)
	_retarget(delta)
	_warmup = maxf(0.0, _warmup - delta)
	if player == null:
		return
	if not practice and _warmup <= 0.0:
		_voice.tick(self, delta, Vector2(velocity.x, velocity.z).length(), global_position.distance_to(player.global_position))
	if global_position.y < -8.0 and not respawn_pts.is_empty():   # fell out of the world: back to a spawn
		global_position = _free_spawn(); velocity = Vector3.ZERO
	var to_player := player.global_position - global_position
	var dy := absf(to_player.y)
	to_player.y = 0.0
	var dist := to_player.length()
	if dist <= ATTACK_DIST and dy < 1.6 and _reach_clear():     # not through a roof / a wall / a fence
		# attack
		if _atk_cd <= 0.0:
			_atk_cd = ATTACK_COOL
			_body.throw()                  # overhead swipe
			_voice.say(self, "attack")
			if Net.game: Net.game.zombie_event(self, "throw")
			if player.has_method("take_damage"):
				player.take_damage(int(ATTACK_DMG * Difficulty.v("z_dmg")))
		velocity.x = 0.0; velocity.z = 0.0
		if dist > 0.1: look_at(global_position + to_player, Vector3.UP)
	elif _warmup <= 0.0:
		var goal: Vector3 = lure_pos if lure_t > 0.0 else player.global_position     # 미끼 폭탄: the beeping thing first
		_repath_t -= delta
		if _repath_t <= 0.0 or goal.distance_squared_to(_agent.target_position) > 4.0:   # re-plan ~3x a second, not every frame
			_agent.target_position = goal; _repath_t = 0.3 + randf() * 0.1
		var next := _agent.get_next_path_position()
		var dir := next - global_position
		dir.y = 0.0
		# no path (target unreachable / we are off the mesh): head straight at the player
		if dir.length() < 0.15 and _agent.is_navigation_finished():
			dir = (goal - global_position) * Vector3(1, 0, 1)
		if lure_t > 0.0 and Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < 1.1:
			dir = Vector3.ZERO                      # crowding round the decoy
		if dir.length() > 0.05:
			dir = dir.normalized()
			var slow := (0.6 if _burn > 0.0 else 1.0) * (1.5 if haste > 0.0 else 1.0) * (1.0 - 0.6 * _chill) * (_slow_k if _slow_t > 0.0 else 1.0)
			velocity.x = dir.x * SPEED * spd_scale * Difficulty.v("z_spd") * slow
			velocity.z = dir.z * SPEED * spd_scale * Difficulty.v("z_spd") * slow
			look_at(global_position + Vector3(dir.x, 0, dir.z), Vector3.UP)
		# wedged into geometry / up on a sill (off the walkable mesh) for a while: back onto the nearest walkable spot
		_offnav_chk -= delta
		if _offnav_chk <= 0.0:
			_offnav_chk = 0.5
			var map := get_world_3d().navigation_map
			var np := NavigationServer3D.map_get_closest_point(map, global_position)
			if NavigationServer3D.map_get_iteration_id(map) > 0 and np.distance_to(global_position) > 0.9 and not _climbing:
				_offnav_t += 0.5
				if _offnav_t >= 1.5:                      # never up onto some roof: ground below us, else the nearest spawn
					var g := NavigationServer3D.map_get_closest_point(map, Vector3(global_position.x, minf(global_position.y, np.y) - 0.5, global_position.z))
					if g.y > global_position.y + 0.5 or g.distance_to(global_position) > 3.0:
						g = global_position
						var best := INF
						for r in respawn_pts:
							if r.distance_to(global_position) < best: best = r.distance_to(global_position); g = r
						g = _free_near(g)
					global_position = g + Vector3(0, 0.1, 0); velocity = Vector3.ZERO; _offnav_t = 0.0
			else: _offnav_t = 0.0
		# the player stands on something low (a canopy, a car roof) right above: leap up after them
		_leap_cd = maxf(0.0, _leap_cd - delta)
		var up := player.global_position.y - global_position.y
		if is_on_floor() and _leap_cd <= 0.0 and up > 0.5 and up < 1.8 and dist < 3.2 \
				and Vector2(get_real_velocity().x, get_real_velocity().z).length() < 0.6:
			_leap_cd = 1.6
			velocity.y = 8.2
			var lp := to_player.normalized() * 3.2
			velocity.x = lp.x; velocity.z = lp.z
		# stuck watchdog: barely moved for a while while chasing -> sidestep, then put back at a spawn
		_stuck_t += delta
		if _agent.is_navigation_finished() or dist < 4.0:   # waiting under the player is not "stuck"
			_stuck_t = 0.0; _stuck_hits = 0; _stuck_from = global_position
		elif _stuck_t > 1.2:
			var moved := global_position.distance_to(_stuck_from)
			if moved < 0.4:
				_stuck_hits += 1
				if _stuck_hits >= 3 and not respawn_pts.is_empty():
					global_position = _free_spawn()
					velocity = Vector3.ZERO; _stuck_hits = 0
				else:
					var side := Vector3(-dir.z, 0, dir.x) * (1.0 if randf() < 0.5 else -1.0) * 0.35
					if test_move(global_transform, side): side = -side            # never shoved into a wall / corner
					if not test_move(global_transform, side): global_position += side + Vector3(0, 0.05, 0)
			else:
				_stuck_hits = 0
			_stuck_t = 0.0; _stuck_from = global_position
	else:
		velocity.x = 0.0; velocity.z = 0.0
	_body.drive(clampf(Vector2(velocity.x, velocity.z).length() / 5.0, 0.0, 0.6), true)   # shamble: walk / jog, never sprint
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	var want := Vector3(velocity.x, 0, velocity.z) * delta
	if not _climbing: StepUp.step(self, delta)          # up a step / over a lip / round the end of something
	move_and_slide()
	# landed on another zombie's head: slide off instead of stacking up (a tower of zombies climbs walls / floats by windows)
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_collider() is CharacterBody3D and c.get_normal().y > 0.5:
			var off := global_position - (c.get_collider() as Node3D).global_position
			off.y = 0.0
			if off.length() < 0.05: off = Vector3(randf() - 0.5, 0, randf() - 0.5)
			off = off.normalized() * 0.08
			if not test_move(global_transform, off): global_position += off
			velocity.y = minf(velocity.y, 0.0)
			break
	# step up low ledges (stair sides, kerbs) instead of walking into them
	if is_on_wall() and is_on_floor() and want.length() > 0.001:
		var up := Vector3(0, 0.32, 0)
		if not test_move(global_transform, up) and not test_move(global_transform.translated(up), want * 3.0):
			global_position += up + want

# a climb link on the path (jump routes up to roofs): lean into the wall and haul up to the top.
# Slow on purpose: the roof buys the player time, it is not a safe spot.
func _on_link(details: Dictionary) -> void:
	if _dead or _climbing: return
	var a: Vector3 = details.get("link_entry_position", global_position)
	var b: Vector3 = details.get("link_exit_position", global_position)
	var steps: Array = []
	var owner_n = details.get("owner", null)
	if owner_n is Node and (owner_n as Node).has_meta("via"): steps = ((owner_n as Node).get_meta("via") as Array).duplicate()
	var top := b.y
	for st in steps: top = maxf(top, (st as Vector3).y)
	if top < a.y + 0.6: return                 # going down: just walk off the edge (a window sill on the way still counts as a climb)
	if steps.size() > 1 and (steps[0] as Vector3).distance_to(a) > (steps[steps.size() - 1] as Vector3).distance_to(a): steps.reverse()
	_climbing = true
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	if flat.length() > 0.1: look_at(global_position + flat, Vector3.UP)
	steps.append(b)
	_body.rotation.x = -0.3                     # lean in, arms reaching up
	var t := create_tween(); _climb_tw = t
	var cur := global_position
	for st in steps:                            # hop up each step: haul up, then onto it
		var p: Vector3 = st
		var rise := maxf(p.y - cur.y, 0.0)
		t.tween_property(self, "global_position", Vector3(cur.x, p.y + 0.25, cur.z).lerp(Vector3(p.x, p.y + 0.25, p.z), 0.3), 0.25 + 0.3 * rise)
		t.tween_property(self, "global_position", p + Vector3(0, 0.08, 0), 0.22)
		t.tween_interval(0.12)
		cur = p
	t.tween_callback(func() -> void:
		_climbing = false; _body.rotation.x = 0.0; _stuck_t = 0.0; _stuck_from = global_position)

func hit(dmg: int, is_head: bool = false, _attacker = null) -> void:
	if _dead:
		return
	_last_head = is_head
	if _attacker is Node: _last_by = _attacker
	hp -= dmg * (_frozen_mult if _frozen_t > 0.0 else 1.0)
	_flash = 1.0
	if hp <= 0.0:
		_die()
	elif _frozen_t <= 0.0 and _voice: _voice.hurt(self)

## 미끼 폭탄: head for `pos` for `t` s
func lure(pos: Vector3, t: float) -> void:
	if _dead: return
	lure_pos = pos; lure_t = maxf(lure_t, t)

## slowed to `k` of its speed for `t` s
func slow(t: float, k: float) -> void:
	if _dead: return
	if _slow_t <= 0.0 or k < _slow_k: _slow_k = k
	_slow_t = maxf(_slow_t, t)

## 냉동: `amount` more chill (1 = frozen); frozen for `t` s, hits then do x `mult`
func chill(amount: float, t: float, mult: float) -> void:
	if _dead or _frozen_t > 0.0: return
	_chill = minf(1.0, _chill + amount); _chill_hold = 0.35
	ZFx.chill(self, _chill * 0.7)
	if _chill >= 1.0: freeze(t, mult)

func freeze(t: float, mult: float) -> void:
	if _dead or _climbing: return
	if self is BossBase: t *= 0.5                     # bosses shake it off sooner
	_frozen_mult = maxf(mult, _frozen_mult if _frozen_t > 0.0 else 1.0)
	if _frozen_t <= 0.0:
		_crust = ZFx.freeze_crust(self); _body.set_process(false)
		Sfx.play_at("freeze", global_position, -4.0)
		if Net.game: Net.game.zombie_event(self, "freeze", [t])
	_frozen_t = maxf(_frozen_t, t); _chill = 1.0
	_knock = Vector3.ZERO; _stagger = 0.0

func _thaw() -> void:
	_frozen_t = 0.0; _chill = 0.0
	ZFx.thaw(self, _crust); _crust = null; _body.set_process(true)
	if Net.game: Net.game.zombie_event(self, "thaw")

## set alight (flamethrower): `t` seconds, `dps` damage a second, flames on the body, 40% slower
func burn(t: float, dps: float, by: Node = null) -> void:
	if _dead: return
	_burn = maxf(_burn, t); _burn_dps = dps; _burn_by = by
	if _fire == null:
		_fire = FxCos.emitter({"n": 30, "life": 0.6, "size": 0.55, "mat": FxCos.glow_mat("glow"), "dir": Vector3.UP, "spread": 15.0,
			"vel": Vector2(1.0, 2.2), "grav": Vector3(0, 1.2, 0), "box": Vector3(0.28, 0.6, 0.22), "scale": Vector2(0.7, 1.4), "rot": true,
			"ramp": FxCos.ramp([Color(1.0, 0.85, 0.4, 0.8), Color(1.0, 0.45, 0.08, 0.75), Color(0.55, 0.1, 0.04, 0.4), Color(0.1, 0.1, 0.1, 0.0)])})
		add_child(_fire); _fire.position = Vector3(0, 1.0, 0)
	_fire.emitting = true

func _burning(delta: float) -> void:
	_burn -= delta; _burn_tick -= delta
	if _burn_tick <= 0.0:
		_burn_tick = 0.25
		hit(int(ceil(_burn_dps * 0.25)), false, _burn_by)
	if _burn <= 0.0 and _fire: _fire.emitting = false

## tesla: stopped in place for `t` s, crackling blue
var _zap: CPUParticles3D
func stun(t: float) -> void:
	if _dead or _climbing: return
	_knock = Vector3.ZERO; _stagger = maxf(_stagger, t); _flash = 1.0
	if _zap == null:
		_zap = FxCos.emitter({"n": 16, "life": 0.18, "size": 0.12, "mat": FxCos.glow_mat("glow"), "dir": Vector3.UP, "spread": 180.0,
			"vel": Vector2(1.5, 3.5), "grav": Vector3.ZERO, "box": Vector3(0.3, 0.7, 0.25),
			"ramp": FxCos.ramp([Color(1, 1, 1, 1), Color(0.5, 0.8, 1.0, 0.9), Color(0.2, 0.4, 1.0, 0.0)])})
		add_child(_zap); _zap.position = Vector3(0, 1.0, 0)
	_zap.emitting = true
	get_tree().create_timer(t).timeout.connect(func() -> void: if is_instance_valid(_zap): _zap.emitting = false)

func knock(push: Vector3, t := 0.35) -> void:
	if _dead or _climbing: return
	_knock = Vector3(push.x, 0, push.z); _stagger = t; _flash = 1.0

func _die() -> void:
	_dead = true
	if _frozen_t > 0.0:                               # frozen solid: it breaks apart instead of falling
		_frozen_t = 0.0; if is_instance_valid(_crust): _crust.queue_free()
		ZFx.shatter(get_parent(), global_position); _body.visible = false; _body.set_process(true)
		Sfx.play_at("glass", global_position, -2.0)
		if Net.game: Net.game.zombie_event(self, "shatter")
	if _fire: _fire.emitting = false
	if _zap: _zap.emitting = false
	var mine := not (_last_by is RemotePlayer or _last_by is CoopBot)   # co-op: a teammate's / AI's kill isn't mine
	if mine: FxCos.my_kill(self)
	_climbing = false
	if _climb_tw and _climb_tw.is_valid(): _climb_tw.kill()
	if practice:
		Controls.kills += 1
	elif mine:
		Controls.kills += 1
		Missions.add("kill"); if Controls.weapon_id == "knife": Missions.add("knife_kill")
		if _last_head: Controls.headshots += 1
	if not practice: Controls.points += kill_points + (5 if _last_head else 0)       # shared: everyone earns it
	if Net.game:
		Net.game.earn(kill_points + (5 if _last_head else 0)); Net.game.credit(_last_by, _last_head, global_position)
		Net.game.zombie_event(self, "die")
	if _voice: _voice.say(self, "die")
	died.emit()
	# death animation, then sink into the floor
	_body.rotation.x = 0.0
	_body.set_dead(true)
	var t := create_tween()
	t.tween_interval(1.1)
	t.tween_property(_body, "position:y", -0.6, 0.5)
	t.tween_callback(queue_free)
	# disable collision so bullets pass
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)

## nothing solid between this zombie's chest and the player's (a fence / an invisible zone wall stops the swipe too)
var _leap_cd := 0.0
var _offnav_chk := 0.0
var _offnav_t := 0.0
var _clear_t := 0.0
var _clear := true
func _reach_clear() -> bool:
	_clear_t -= get_physics_process_delta_time()
	if _clear_t > 0.0: return _clear
	_clear_t = 0.2
	var to: Vector3 = player.global_position                 # level with the zombie's chest: a player on a low roof is still in reach
	to.y = clampf(to.y + 1.1, global_position.y + 0.6, global_position.y + 1.2)
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.1, 0), to)
	q.exclude = [get_rid(), player.get_rid()]
	q.collide_with_areas = false
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	_clear = h.is_empty() or not (h.collider is StaticBody3D)
	return _clear

## a spawn point with room around it (respawning on the exact point stacks zombies on top of each other)
func _free_spawn() -> Vector3:
	return _free_near(respawn_pts[randi() % respawn_pts.size()])

func _free_near(base: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	for tries in 12:
		var p := base + Vector3(randf_range(-1.8, 1.8), 0.0, randf_range(-1.8, 1.8))
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			var q := NavigationServer3D.map_get_closest_point(map, p)
			if Vector2(q.x - p.x, q.z - p.z).length() > 0.4 or absf(q.y - base.y) > 1.5: continue
			p = q + Vector3(0, 0.15, 0)
		var free := true
		for o in get_tree().get_nodes_in_group("zombie"):
			if o != self and Vector2((o as Node3D).global_position.x - p.x, (o as Node3D).global_position.z - p.z).length() < 0.9:
				free = false; break
		if free: return p
	return base

## co-op host: go for the nearest player who is up (re-checked twice a second)
func _retarget(delta: float) -> void:
	if not (Net.is_host() and Net.game): return
	_tgt_t -= delta
	if _tgt_t > 0.0: return
	_tgt_t = 0.5
	player = Net.game.nearest(global_position)
