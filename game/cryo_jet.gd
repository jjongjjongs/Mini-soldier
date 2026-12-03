class_name CryoJet
extends Node3D
## 냉동총 stream: lives in the scene, follows the nozzle; `feed(pos, dir)` every fire tick keeps it on (like FlameJet).
## Layers: a dense white-blue core, billowing frost mist that spreads and sinks, glittering ice motes, a pale cone
## at the nozzle and a cold light.
var _core: CPUParticles3D
var _mist: CPUParticles3D
var _glit: CPUParticles3D
var _cone: MeshInstance3D
var _light: OmniLight3D
var _on_t := 0.0
var _fed := false
var fp := false

func _emitter(n: int, life: float, size: float, add: bool, vel: Vector2, spread: float, damp: Vector2, grav: Vector3, curve: Curve, ramp: Gradient) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n; p.lifetime = life; p.local_coords = false; p.emitting = false
	var q := QuadMesh.new(); q.size = Vector2.ONE * size; p.mesh = q
	p.material_override = FxCos.glow_mat("glow", add)
	p.direction = Vector3(0, 0, -1); p.spread = spread
	p.initial_velocity_min = vel.x; p.initial_velocity_max = vel.y
	p.damping_min = damp.x; p.damping_max = damp.y; p.gravity = grav
	p.scale_amount_curve = curve; p.color_ramp = ramp
	p.angle_min = 0.0; p.angle_max = 360.0; p.angular_velocity_min = -60.0; p.angular_velocity_max = 60.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.04
	add_child(p); return p

func _ready() -> void:
	top_level = true
	_core = _emitter(70, 0.3, 0.35, true, Vector2(18, 22), 3.0, Vector2(4, 6), Vector3.ZERO,
		FlameJet._curve([Vector2(0, 0.5), Vector2(0.5, 1.4), Vector2(1, 2.2)]),
		FxCos.ramp([Color(1, 1, 1, 0.9), Color(0.75, 0.93, 1.0, 0.7), Color(0.5, 0.8, 1.0, 0.3), Color(0.5, 0.8, 1.0, 0.0)]))
	_mist = _emitter(120, 0.9, 0.9, false, Vector2(13, 17), 8.0, Vector2(9, 12), Vector3(0, -1.2, 0),
		FlameJet._curve([Vector2(0, 0.4), Vector2(0.35, 1.6), Vector2(1, 3.8)]),
		FxCos.ramp([Color(0.95, 0.99, 1.0, 0.0), Color(0.88, 0.96, 1.0, 0.55), Color(0.8, 0.93, 1.0, 0.3), Color(0.8, 0.93, 1.0, 0.0)]))
	_glit = _emitter(40, 0.6, 0.07, true, Vector2(12, 18), 9.0, Vector2(6, 9), Vector3(0, -2.0, 0),
		FlameJet._curve([Vector2(0, 1.0), Vector2(1, 0.3)]),
		FxCos.ramp([Color(1, 1, 1, 1), Color(0.7, 0.92, 1.0, 1), Color(0.6, 0.9, 1.0, 0.0)]))
	_cone = MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.025; cm.bottom_radius = 0.14; cm.height = 0.9; cm.radial_segments = 12; cm.rings = 1; cm.cap_top = false; cm.cap_bottom = false
	_cone.mesh = cm
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.7, 0.9, 1.0, 0.45); m.albedo_texture = FxCos.tex("glow")
	_cone.material_override = m; _cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cone); _cone.rotation_degrees = Vector3(-90, 0, 0); _cone.position = Vector3(0, 0, -0.45)
	_light = OmniLight3D.new(); _light.light_color = Color(0.6, 0.85, 1.0); _light.omni_range = 6.0; _light.light_energy = 0.0
	add_child(_light); _light.position = Vector3(0, 0, -2.0)

func feed(pos: Vector3, dir: Vector3) -> void:
	global_position = pos
	if dir.length() > 0.01: look_at(pos + dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	_on_t = 0.12
	if not _fed:
		_fed = true
		for p in [_core, _mist, _glit]: (p as CPUParticles3D).emitting = true
	_cone.visible = true

func _process(dt: float) -> void:
	_on_t -= dt
	if _fed and _on_t <= 0.0:
		_fed = false
		for p in [_core, _mist, _glit]: (p as CPUParticles3D).emitting = false
		_cone.visible = false
	_light.light_energy = move_toward(_light.light_energy, (1.6 if _fed else 0.0) * (0.6 if fp else 1.0), dt * 10.0)
	if _fed: _cone.scale = Vector3.ONE * randf_range(0.9, 1.1)
