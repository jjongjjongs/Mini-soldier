class_name NetZombie
extends CharacterBody3D
## Co-op client: a zombie / boss owned by the host. Follows the host's snapshots (interpolated ~100 ms behind),
## plays the attack / death animations it is told to, and forwards every hit / burn / stun / knock to the host.
## In the "zombie" group with the same collider as the real one, so the player's guns, knife, flamer and tesla
## find it exactly as they find a local zombie.

signal hp_changed(frac: float)

var net_id := 0
var body_id := "zombie"
var body_scale := 1.0
var title := ""
var hp := 1.0                      # (fraction; some UI reads .hp)
var _dead := false
var _body: Soldier
var _from := Transform3D()
var _to := Transform3D()
var _lerp := 1.0
var _loco := 0.0
var _flash := 0.0
var haste := 0.0
var _jet: FlameJet
var _voice: ZVoice
var _last_p := Vector3.ZERO
var _jet_until := 0.0
var _jet_off := Vector3.ZERO
var _jet_dir := Vector3.FORWARD

## boss flame from the host: nozzle (world) + aim, kept lit for 0.35 s (the host refreshes it 4x a second)
func flame(nozzle: Vector3, aim: Vector3) -> void:
	if _jet == null: _jet = FlameJet.new(); _jet.snd3d = "fi_flame"; add_child(_jet)
	_jet_off = global_transform.affine_inverse() * nozzle
	_jet_dir = aim; _jet_until = Time.get_ticks_msec() / 1000.0 + 0.35

func _ready() -> void:
	add_to_group("zombie")
	if title != "": add_to_group("boss")
	collision_layer = 1; collision_mask = 0          # shot at, never pushed around locally
	_body = Soldier.new(); _body.body = body_id; _body.cheap = true
	add_child(_body); _body.scale = Vector3.ONE * body_scale
	_body.setup(Color(0.35, 0.55, 0.28))
	_voice = ZVoice.new(body_id)
	if title != "": _voice.say(self, "roar", 4.0)
	if title == "" or body_id in ["armor", "scream"]:
		_body.set_weapon("pistol")
		if _body._wmodel: _body._wmodel.visible = false
	else:
		_body.hold_ready = false
	var col := CollisionShape3D.new(); var cs := CapsuleShape3D.new()
	var big := title != ""
	cs.radius = 0.45 if big else 0.4; cs.height = 2.5 if big else 2.1
	col.shape = cs; col.position = Vector3(0, cs.height * 0.5, 0); add_child(col)
	_from = global_transform; _to = global_transform
	if body_id == "armor": ArmorBoss.add_shield(_body)

func snap(pos: Vector3, yaw: float, loco: float, frac: float) -> void:
	_from = global_transform
	_to = Transform3D(Basis(Vector3.UP, yaw), pos)
	_lerp = 0.0; _loco = loco
	if absf(frac - hp) > 0.0001:
		hp = frac; hp_changed.emit(frac)

func _physics_process(dt: float) -> void:
	if _dead: return
	_lerp = minf(1.0, _lerp + dt * 15.0)
	global_transform = _from.interpolate_with(_to, _lerp)
	if _voice and dt > 0.0:                           # groans / feet, like the host's (cosmetic, local)
		var sp := Vector2(global_position.x - _last_p.x, global_position.z - _last_p.z).length() / dt
		_last_p = global_position
		var cam := get_viewport().get_camera_3d()
		_voice.tick(self, dt, sp if sp < 15.0 else 0.0, cam.global_position.distance_to(global_position) - 3.0 if cam else 99.0)
	_body.drive(_loco, title == "" or body_id in ["armor", "scream"])
	if _jet and Time.get_ticks_msec() / 1000.0 < _jet_until: _jet.feed(global_transform * _jet_off, _jet_dir)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - dt * 6.0)
		_body.rotation.x = -0.18 * _flash
	if _chill > 0.0 and _crust == null:
		_chill_hold -= dt
		if _chill_hold <= 0.0: _chill = maxf(0.0, _chill - dt * 0.5); ZFx.chill(self, _chill * 0.7)

func event(kind: String, a: Array) -> void:
	match kind:
		"throw":
			_body.throw()
			if title == "": _voice.say(self, "attack")       # (bosses send their own attack sounds)
		"die": _die()
		"tilt": _body.rotation.x = float(a[0]) if a.size() else 0.0
		"fx": NetFx.play(self, a)
		"freeze":
			if _crust == null: _crust = ZFx.freeze_crust(self); _body.set_process(false)
		"thaw":
			ZFx.thaw(self, _crust); _crust = null; _chill = 0.0; _body.set_process(true)
		"shatter":
			if is_instance_valid(_crust): _crust.queue_free()
			ZFx.shatter(get_parent(), global_position); _body.visible = false

# ---- local hits -> host
static var dbg_hits := 0
func hit(dmg: int, is_head: bool = false, _attacker = null) -> void:
	dbg_hits += 1
	if _dead: return
	_flash = 1.0
	if _voice and title == "": _voice.hurt(self)         # (a boss's pain comes from the host)
	Net.z_hit.rpc_id(1, net_id, "hit", [dmg, is_head])
func burn(t: float, dps: float, _by: Node = null) -> void:
	if not _dead: Net.z_hit.rpc_id(1, net_id, "burn", [t, dps])
func stun(t: float) -> void:
	if not _dead: Net.z_hit.rpc_id(1, net_id, "stun", [t])
func knock(push: Vector3, t := 0.35) -> void:
	if not _dead: Net.z_hit.rpc_id(1, net_id, "knock", [push, t])
func slow(t: float, k: float) -> void:
	if not _dead: Net.z_hit.rpc_id(1, net_id, "slow", [t, k])
func lure(pos: Vector3, t: float) -> void:
	if not _dead: Net.z_hit.rpc_id(1, net_id, "lure", [pos, t])
var _chill := 0.0                 # (the frost building up is drawn here; the host decides when it freezes)
var _chill_hold := 0.0
var _crust: Node3D
func chill(amount: float, t: float, mult: float) -> void:
	if _dead: return
	Net.z_hit.rpc_id(1, net_id, "chill", [amount, t, mult])
	if _crust == null:
		_chill = minf(1.0, _chill + amount); _chill_hold = 0.35; ZFx.chill(self, _chill * 0.7)
func freeze(t: float, mult: float) -> void:
	if not _dead: Net.z_hit.rpc_id(1, net_id, "freeze", [t, mult])

func _die() -> void:
	if _dead: return
	_dead = true
	remove_from_group("zombie")
	hp_changed.emit(0.0)
	for c in get_children():
		if c is CollisionShape3D: (c as CollisionShape3D).disabled = true
	if _voice: _voice.say(self, "die")
	_body.rotation.x = 0.0
	_body.set_dead(true)
	var t := create_tween()
	t.tween_interval(1.1)
	t.tween_property(self, "position:y", position.y - 1.2, 0.9)
	t.tween_callback(queue_free)
