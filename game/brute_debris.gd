class_name BruteDebris
extends RigidBody3D
## a chunk of concrete thrown by the brute boss: a ballistic rock - it breaks on whatever it hits
## (a wall or a roof edge in the way protects the player); a burst on impact hurts within 2 m with line of sight.

var target: Node3D
var dmg := 20
var _done := false
var _life := 4.0

func _ready() -> void:
	mass = 30.0; gravity_scale = 1.0
	contact_monitor = true; max_contacts_reported = 4
	set_collision_mask_value(2, false)              # flies over the invisible zone walls like everything else
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.55, 0.45, 0.5); mi.mesh = bm
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.58, 0.56, 0.52); m.roughness = 0.95; mi.material_override = m
	add_child(mi)
	for k in 3:                                        # rebar ends
		var r := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.025; c.bottom_radius = 0.025; c.height = 0.5
		r.mesh = c; var rm := StandardMaterial3D.new(); rm.albedo_color = Color(0.4, 0.2, 0.1); r.material_override = rm
		r.rotation = Vector3(randf() * 3.0, randf() * 3.0, 0); add_child(r)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(0.5, 0.42, 0.46); cs.shape = bs; add_child(cs)
	angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	body_entered.connect(func(_b: Node) -> void: _break())

## arc from `from` to land on `to` (about 1.1 s flight)
func launch(from: Vector3, to: Vector3, ex: Array) -> void:
	global_position = from
	for r in ex: add_collision_exception_with(instance_from_id(PhysicsServer3D.body_get_object_instance_id(r)))
	var t := clampf(from.distance_to(to) / 14.0, 0.7, 1.4)
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var d := to - from
	linear_velocity = Vector3(d.x / t, (d.y + 0.5 * g * t * t) / t, d.z / t)

func _physics_process(dt: float) -> void:
	_life -= dt
	if _life <= 0.0: _break()

func _break() -> void:
	if _done: return
	_done = true
	var at := global_position
	FxCos.burst(get_parent(), at, {"n": 16, "life": 0.7, "size": 0.3, "vel": Vector2(2, 5), "grav": Vector3(0, -8, 0), "mat": FxCos.glow_mat("glow", false),
		"ramp": FxCos.ramp([Color(0.6, 0.57, 0.52, 0.9), Color(0.45, 0.42, 0.4, 0.0)])})
	Sfx.play_at("br_debris", at)
	if is_instance_valid(target) and target.has_method("take_damage"):
		var c: Vector3 = target.global_position + Vector3(0, 0.9, 0)
		if at.distance_to(c) < 2.0:
			var q := PhysicsRayQueryParameters3D.create(at, c); q.collision_mask = 1
			q.exclude = [get_rid(), (target as CollisionObject3D).get_rid()]
			var h := get_world_3d().direct_space_state.intersect_ray(q)
			if h.is_empty():
				target.take_damage(dmg); Controls.shake = maxf(Controls.shake, 0.4)
	queue_free()
