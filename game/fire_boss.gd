class_name FireBoss
extends BossBase
## Boss: 소방관 좀비 (firefighter). Hose nozzle flamethrower + oxygen tanks on the back.
##  - flame: a 2 s cone in front (turns slowly after the player); walls / cars / cover block it (ray from the nozzle)
##  - burning ground: patches of fire left where the jet lands, burning ~5 s; jump over / stand on something to avoid
##  - out of reach (roof, no path): walks under the player and sprays upward - cover still blocks it
##  - swat: a short shove with the free arm when the player is right next to him
## Weak point: the O2 tank valve on the back - hits from behind do 1.5x, and enough of them (~700) blow the tanks:
## a big explosion that tears off a quarter of his health and stuns him; after that his flame is short and weak.

const FLAME_RANGE := 8.0
const FLAME_HALF_ANGLE := 22.0
const FLAME_DPS := 26.0
const PATCH_DPS := 12.0
const SWAT_DMG := 15

var _jet: FlameJet
var _aim := Vector3.FORWARD
var _tick := 0.0
var _patch_cd := 0.0
var _tank_dmg := 0.0
var _tanks_ok := true
var _valve_fx: CPUParticles3D
var _jet_net := 0.0

func _init() -> void:
	body_id = "fire"; body_scale = 1.3; cap_r = 0.45; cap_h = 2.4
	max_hp = 3000.0; kill_points = 100; reach_pose = false
	walk_speed = 2.0; title = "소방관 좀비"
	cd = {"flame": 2.0, "swat": 0.0}

func _ready() -> void:
	super._ready()
	_jet = FlameJet.new(); _jet.snd3d = "fi_flame"; add_child(_jet)

func _damage_mul(attacker, _is_head: bool) -> float:
	if _side_dot(attacker) < -0.35:
		_spark(global_position + Vector3(0, 2.0, 0) + global_transform.basis.z * 0.45, Color(1, 0.6, 0.2))
		if _tanks_ok:
			return 1.5
	return 1.0

func hit(dmg: int, is_head: bool = false, attacker = null) -> void:
	if _dead: return
	if _tanks_ok and _side_dot(attacker) < -0.35:
		_tank_dmg += dmg
		if _tank_dmg >= 700.0: _blow_tanks()
	super.hit(dmg, is_head, attacker)

func _nozzle() -> Vector3:
	return global_position + Vector3(0, 1.75, 0) - global_transform.basis.z * 1.1 - global_transform.basis.x * 0.35

func _pick(to_p: Vector3, dist: float, dy: float, _clear: bool) -> bool:
	var rng := FLAME_RANGE * (1.0 if _tanks_ok else 0.6)
	if dist < 2.2 and dy < 0.8 and ready_cd("swat"):
		state = "swat"; _t = 0.6; cd["swat"] = 2.0; _done = false; _anim_throw(); _snd("fi_swat"); return true
	# in range (horizontal + height: he can spray up at a roof) and a clear line from the nozzle
	if ready_cd("flame") and Vector2(dist, dy).length() < rng - 0.5 and not _blocked(_nozzle(), player.global_position + Vector3(0, 1.0, 0)):
		state = "flame_wind"; _t = 0.5; _snd("fi_wind"); return true
	return false

func _stop_dist() -> float: return 3.0          # stands off a little: he wants the player in his cone, not in his arms

func _act(delta: float, to_p: Vector3, dist: float, dy: float) -> void:
	match state:
		"swat":
			_hold(); _face(to_p)
			if _t <= 0.3 and not _done:
				_done = true
				if dist < 2.6 and dy < 0.8 and _reach_clear(): _hurt(SWAT_DMG, to_p.normalized() * 8.0); _snd("fi_hit")
			if _t <= 0.0: state = "walk"
		"flame_wind":
			_hold(); _face(to_p)
			_aim = (player.global_position + Vector3(0, 1.0, 0) - _nozzle()).normalized()
			if _t <= 0.0: state = "flame"; _t = 2.0 if _tanks_ok else 1.2; _tick = 0.0; _patch_cd = 0.15
		"flame":
			# walk slowly after the player while spraying, turning toward them at a limited rate
			var want := (player.global_position + Vector3(0, 1.0, 0) - _nozzle()).normalized()
			_aim = _aim.slerp(want, clampf(delta * 1.4, 0.0, 1.0)).normalized()
			_face(Vector3(_aim.x, 0, _aim.z))
			var flat := Vector3(_aim.x, 0, _aim.z).normalized()
			velocity.x = flat.x * 0.6; velocity.z = flat.z * 0.6
			var rng := FLAME_RANGE * (1.0 if _tanks_ok else 0.6)
			if _jet: _jet.feed(_nozzle(), _aim)
			_jet_net -= delta
			if _jet_net <= 0.0: _jet_net = 0.25; NetFx.send(self, ["flame", _nozzle(), _aim])
			_tick -= delta
			if _tick <= 0.0:
				_tick = 0.2
				_flame_hits(rng)
			_patch_cd -= delta
			if _patch_cd <= 0.0:
				_patch_cd = 0.45
				_drop_patch(rng)
			if _t <= 0.0: state = "walk"; cd["flame"] = 3.5
		"stunned":
			_hold()
			_body.rotation.x = -0.3 + sin(_t * 9.0) * 0.05
			if _t <= 0.0: state = "walk"; _body.rotation.x = 0.0
		_: state = "walk"

## damage the player inside the cone, unless something solid is between the nozzle and them
func _flame_hits(rng: float) -> void:
	var n := _nozzle()
	var keep := player
	for t in _all_targets():
		var c: Vector3 = (t as Node3D).global_position + Vector3(0, 1.0, 0)
		var d := c - n
		if d.length() > rng: continue
		if rad_to_deg(_aim.angle_to(d.normalized())) > FLAME_HALF_ANGLE: continue
		player = t
		if _blocked(n, c): continue
		_hurt(int(FLAME_DPS * 0.2 * (1.0 if _tanks_ok else 0.6)), Vector3.ZERO)
		_unreach = 0.0
	player = keep

## a burning patch where the jet meets the ground (or the first wall)
func _drop_patch(rng: float) -> void:
	var n := _nozzle()
	var q := PhysicsRayQueryParameters3D.create(n, n + _aim * rng); q.collision_mask = 1; q.exclude = [get_rid(), player.get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var at: Vector3 = h.position if not h.is_empty() else n + _aim * rng
	var g := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.5, 0), at + Vector3(0, -6, 0)); g.collision_mask = 1
	var gh := get_world_3d().direct_space_state.intersect_ray(g)
	if gh.is_empty(): return
	var p := FirePatch.new(); p.target = player; p.dps = PATCH_DPS
	get_parent().add_child(p); p.global_position = gh.position + Vector3(0, 0.05, 0)
	Sfx.play_at("fi_ignite", p.global_position, -8.0)
	NetFx.world(["patch", p.global_position])

func _blow_tanks() -> void:
	_tanks_ok = false
	var at := global_position + Vector3(0, 1.9, 0) + global_transform.basis.z * 0.4
	FxCos.flash(get_parent(), at, Color(1, 0.6, 0.2), 8.0, 12.0, 0.35)
	FxCos.burst(get_parent(), at, {"n": 40, "life": 0.9, "size": 0.9, "vel": Vector2(3, 8), "grav": Vector3(0, 2, 0), "mat": FxCos.glow_mat("glow"),
		"ramp": FxCos.ramp([Color(1, 0.9, 0.5, 1), Color(1, 0.45, 0.1, 0.8), Color(0.3, 0.1, 0.05, 0.0)])})
	FxCos.shock(get_parent(), global_position + Vector3(0, 0.1, 0), Color(1, 0.55, 0.2), 4.0, 0.4)
	Sfx.play_at("fi_tank", at, 3.0); Controls.shake = maxf(Controls.shake, 0.8)
	NetFx.world(["boom", at])
	super.hit(int(_max * 0.25), false, null)
	hp_changed.emit(hp_frac())
	if not _dead:
		state = "stunned"; _t = 2.5
		_valve_fx = FxCos.emitter({"n": 14, "life": 1.2, "size": 0.35, "mat": FxCos.glow_mat("glow", false), "dir": Vector3.UP, "spread": 25.0,
			"vel": Vector2(0.8, 1.6), "grav": Vector3(0, 0.8, 0), "ramp": FxCos.ramp([Color(0.3, 0.3, 0.3, 0.6), Color(0.4, 0.4, 0.4, 0.0)])})
		add_child(_valve_fx); _valve_fx.position = Vector3(0.12, 2.2, 0.35)
	# the player standing next to the blast gets singed too (cover blocks)
	var c: Vector3 = player.global_position + Vector3(0, 1.0, 0)
	if at.distance_to(c) < 4.0 and not _blocked(at, c): _hurt(20, (c - at).normalized() * 8.0)

func _die() -> void:
	if _valve_fx: _valve_fx.emitting = false
	super._die()
