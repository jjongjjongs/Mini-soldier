class_name FirePool
extends Node3D
## 화염병's burning ground (the flames are ZFx.fire_pool): for `life` s every zombie that walks in is set alight
## (burning zombies are 40% slower) - on the ground at that level only

var radius := 3.0
var life := 5.0
var by: Node = null
var burn_t := 3.0
var burn_dps := 15.0
var _tick := 0.0

func _physics_process(dt: float) -> void:
	life -= dt
	if life <= 0.0: queue_free(); return
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.25
	for z in get_tree().get_nodes_in_group("zombie"):
		if not is_instance_valid(z) or z.get("_dead") == true or not z.has_method("burn"): continue
		var d: Vector3 = (z as Node3D).global_position - global_position
		if Vector2(d.x, d.z).length() < radius and absf(d.y) < 1.0:
			z.burn(burn_t, burn_dps * Controls.dmg_mult, by)
