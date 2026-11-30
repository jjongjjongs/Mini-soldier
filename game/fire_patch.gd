class_name FirePatch
extends Node3D
## a patch of burning ground left by the firefighter boss: ~5 s of fire, hurts a player standing in it
## (on the ground at that level - jumping over it or standing on something is safe)

var target: Node3D
var dps := 12.0
var life := 5.0
var radius := 1.2
var _tick := 0.0
var _fx: CPUParticles3D

func _ready() -> void:
	_fx = FxCos.emitter({"n": 10, "life": 0.7, "size": 0.6, "mat": FxCos.glow_mat("glow"), "dir": Vector3.UP, "spread": 20.0,
		"vel": Vector2(0.6, 1.4), "grav": Vector3(0, 1.0, 0), "box": Vector3(radius * 0.6, 0.05, radius * 0.6), "scale": Vector2(0.6, 1.2), "rot": true,
		"ramp": FxCos.ramp([Color(1, 0.8, 0.35, 0.7), Color(1, 0.4, 0.08, 0.6), Color(0.3, 0.08, 0.03, 0.0)])})
	add_child(_fx)
	var t := create_tween(); t.tween_interval(life); t.tween_callback(func() -> void: _fx.emitting = false)
	t.tween_interval(0.8); t.tween_callback(queue_free)

func _physics_process(dt: float) -> void:
	life -= dt
	if life <= 0.0 or dps <= 0.0: return
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.25
	var who: Array = Net.game.targets() if Net.game else ([target] if is_instance_valid(target) else [])
	for t in who:
		var d: Vector3 = (t as Node3D).global_position - global_position
		if Vector2(d.x, d.z).length() < radius and absf(d.y) < 0.45 and BossBase.grounded(t) and t.has_method("take_damage"):
			t.take_damage(int(ceil(dps * 0.25 * Difficulty.v("z_dmg"))))
