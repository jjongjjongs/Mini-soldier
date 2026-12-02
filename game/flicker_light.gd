extends OmniLight3D
## a dying fluorescent tube: mostly on, now and then a few fast flickers or a short blackout
var _t := randf_range(0.5, 4.0)
var _base := 1.4
func _ready() -> void: _base = light_energy
func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	var r := randf()
	if r < 0.55: light_energy = _base; _t = randf_range(1.5, 5.0)
	elif r < 0.9: light_energy = _base * randf_range(0.0, 0.4); _t = randf_range(0.04, 0.12)
	else: light_energy = 0.0; _t = randf_range(0.4, 1.2)
