class_name Deployable
extends Node3D
## 좀비 모드 설치형 투척: the thrown can unfolds where it stopped.
##  turret   - stands up (~0.75 m), turns to the nearest zombie it can see in RANGE, fires RATE rounds/s of DMG for LIFE s
##  claymore - planted facing the throw; a zombie inside TRIG m in its front cone sets it off: 60° cone, 6 m, 150
## `fake` copies (a co-op teammate's) only show / sound, they never deal damage.
const T_RANGE := 15.0
const T_RATE := 10.0
const T_DMG := 12
const T_LIFE := 20.0
const C_TRIG := 3.0
const C_R := 6.0
const C_DMG := 150
const C_CONE := 30.0          # half-angle (60° in all)

var kind := "turret"
var by: Node = null
var fake := false
var face := Vector3.FORWARD
var _m: Node3D
var _t := 0.0
var _cd := 0.0
var _scan := 0.0
var _tgt: Node3D = null
var _beep := 0.0
var _armed := false
var _gone := false
var _led: OmniLight3D

func _ready() -> void:
	_m = _model(kind, 0.75 if kind == "turret" else 0.34)
	add_child(_m)
	if kind == "turret":
		_m.rotation.y = atan2(-face.z, face.x)
		_m.scale = Vector3.ONE * 0.05
		create_tween().tween_property(_m, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Sfx.play_at("turret_deploy", global_position, 2.0)
	else:
		look_at(global_position + face, Vector3.UP)
		Sfx.play_at("clay_plant", global_position, 1.0)
	_led = OmniLight3D.new(); _led.light_color = Color(1, 0.15, 0.1); _led.light_energy = 0.0; _led.omni_range = 1.5
	add_child(_led); _led.position = Vector3(0, 0.6 if kind == "turret" else 0.25, 0)

## the shop model, `h` m tall, standing on this node's origin
static func _model(k: String, h: float) -> Node3D:
	var root := Node3D.new()
	var m: Node3D = (load("res://assets/guns/%s.glb" % k) as PackedScene).instantiate()
	var ab := AABB(); var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var bx: AABB = (mi as MeshInstance3D).transform * (mi as MeshInstance3D).get_aabb(); ab = bx if first else ab.merge(bx); first = false
	var sc := h / maxf(0.01, ab.size.y)
	m.scale = Vector3.ONE * sc
	m.position = Vector3(-ab.get_center().x, -ab.position.y, -ab.get_center().z) * sc
	root.add_child(m)
	return root

func _physics_process(dt: float) -> void:
	if _gone: return
	_t += dt
	if kind == "turret": _turret(dt)
	else: _claymore(dt)

# ---------------------------------------------------------------- turret
func _turret(dt: float) -> void:
	if _t < 0.5: return
	_beep -= dt
	if _beep <= 0.0:
		_beep = 1.0; _led.light_energy = 2.0
		create_tween().tween_property(_led, "light_energy", 0.0, 0.25)
		if _t < 1.0 or _t > T_LIFE - 3.0: Sfx.play_at("turret_beep", global_position, -4.0)
	if _t >= T_LIFE:
		_gone = true; Sfx.play_at("turret_end", global_position, 1.0)
		var tw := create_tween(); tw.tween_property(_m, "scale", Vector3.ONE * 0.05, 0.4); tw.tween_callback(queue_free)
		return
	var eye := global_position + Vector3(0, 0.62, 0)
	_scan -= dt
	if _scan <= 0.0 or not _alive(_tgt):
		_scan = 0.3; _tgt = _nearest(eye)
	if _tgt == null: return
	var aim := _tgt.global_position + Vector3(0, 0.9, 0)
	var to := aim - eye; to.y = 0.0
	var want := atan2(-to.z, to.x)
	_m.rotation.y = lerp_angle(_m.rotation.y, want, minf(1.0, dt * 10.0))
	if absf(angle_difference(_m.rotation.y, want)) > 0.25: return
	_cd -= dt
	if _cd > 0.0: return
	_cd = 1.0 / T_RATE
	var fwd := Vector3(cos(_m.rotation.y), 0, -sin(_m.rotation.y))
	var muzzle := eye + fwd * 0.42
	var dir := (aim - muzzle).normalized()
	dir = (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.03).normalized()
	var q := PhysicsRayQueryParameters3D.create(muzzle, muzzle + dir * (T_RANGE + 2.0)); q.collision_mask = 1; q.hit_from_inside = true
	var h := _ray(get_world_3d().direct_space_state, q)
	var end: Vector3 = h["position"] if h else muzzle + dir * T_RANGE
	var sc := get_tree().current_scene
	ZFx.minigun_shot(sc, muzzle, end, fwd.cross(Vector3.UP).normalized())
	Sfx.play_at("shot_turret", muzzle, -3.0)
	if h and not fake:
		var c = h["collider"]
		if c is Node3D and c.has_method("hit") and c.is_in_group("zombie"):
			c.hit(int(T_DMG * Controls.dmg_mult), false, by)
			if c.has_method("bleed_at"): c.bleed_at(end)

## through the owner's side (a survivor standing in front of the turret / claymore isn't in the way)
func _ray(space: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D) -> Dictionary:
	if not is_instance_valid(by): return space.intersect_ray(q)
	if by is CollisionObject3D:
		var ex: Array[RID] = q.exclude; ex.append((by as CollisionObject3D).get_rid()); q.exclude = ex   # the owner too
	return Allies.ray(space, q, by)

func _alive(z: Node3D) -> bool:
	return z != null and is_instance_valid(z) and z.is_inside_tree() and not ("hp" in z and int(z.hp) <= 0)

func _nearest(eye: Vector3) -> Node3D:
	var space := get_world_3d().direct_space_state
	var best: Node3D = null; var bd := T_RANGE
	for z in get_tree().get_nodes_in_group("zombie"):
		var n := z as Node3D
		if not _alive(n): continue
		var c := n.global_position + Vector3(0, 0.9, 0)
		var d := eye.distance_to(c)
		if d >= bd: continue
		var q := PhysicsRayQueryParameters3D.create(eye, c); q.collision_mask = 1; q.hit_from_inside = true
		var h := _ray(space, q)
		if h and h["collider"] != z: continue
		bd = d; best = n
	return best

# ---------------------------------------------------------------- claymore
func _claymore(dt: float) -> void:
	if not _armed:
		if _t > 1.0: _armed = true; Sfx.play_at("clay_arm", global_position, -2.0)
		return
	_beep -= dt
	if _beep <= 0.0:
		_beep = 1.2; _led.light_energy = 1.2
		create_tween().tween_property(_led, "light_energy", 0.0, 0.2)
	if _t > 120.0: queue_free(); return
	var fwd := -global_transform.basis.z
	for z in get_tree().get_nodes_in_group("zombie"):
		var n := z as Node3D
		if not _alive(n): continue
		var to := n.global_position - global_position; to.y = 0.0
		if to.length() < C_TRIG and (to.length() < 0.6 or fwd.angle_to(to.normalized()) < deg_to_rad(C_CONE + 15.0)):
			_boom(); return

func _boom() -> void:
	_gone = true
	var at := global_position + Vector3(0, 0.25, 0)
	var fwd := -global_transform.basis.z
	var sc := get_tree().current_scene
	ZFx.blast(sc, at + fwd * 0.6, 2.0)
	FxCos.burst(sc, at, {"n": 40, "life": 0.35, "size": 0.05, "dir": fwd, "spread": C_CONE, "vel": Vector2(14.0, 22.0),
		"grav": Vector3(0, -6, 0), "ramp": FxCos.ramp([Color(1, 0.85, 0.5, 1), Color(1, 0.5, 0.2, 0.0)])})
	Sfx.play_at("clay_boom", at, 3.0)
	if not fake:
		var space := get_world_3d().direct_space_state
		for z in get_tree().get_nodes_in_group("zombie"):
			var n := z as Node3D
			if not _alive(n): continue
			var c := n.global_position + Vector3(0, 0.9, 0)
			var to := c - at; var d := to.length()
			if d > C_R: continue
			var flat := Vector3(to.x, 0, to.z)
			if d > 1.0 and fwd.angle_to(flat.normalized()) > deg_to_rad(C_CONE): continue
			var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.35, 0), c); q.collision_mask = 1; q.hit_from_inside = true   # (the spray rises: a kerb doesn't stop it)
			var h := _ray(space, q)
			if h and h["collider"] != z: continue
			n.hit(int(C_DMG * lerpf(1.0, 0.6, d / C_R) * Controls.dmg_mult), false, by)
			if n.has_method("knock"): n.knock(flat.normalized() * 7.0, 0.5)
	var p: Node3D = null
	for nd in get_tree().get_nodes_in_group("combatant"):
		if nd is PlayerBody: p = nd
	if p:
		var near := clampf(1.0 - p.global_position.distance_to(at) / 18.0, 0.0, 1.0)
		if near > 0.0: Controls.add_shake(0.6 * near); Controls.vibrate(int(50 + 120 * near))
	queue_free()
