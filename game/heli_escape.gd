class_name HeliEscape
extends Node3D
## 구조 헬기: an original utility helicopter built from primitives (olive with an orange band), and its moves for the
## survival ending - fly in, land on a pad, open the door, lift off and fly away. Rotor speed drives the blade spin,
## a blur disc and the downwash dust near the ground.

signal landed
signal gone

var rotor := 0.0                   # 0..1 main rotor speed
var _main: Node3D
var _tail: Node3D
var _blur: MeshInstance3D
var _door: Node3D
var _dust: CPUParticles3D
var _beacon: MeshInstance3D
var _t := 0.0

const OLIVE := Color("4f5a3a")
const DARK := Color("2a2e26")
const BAND := Color("e07a1a")

func _mat(c: Color, rough := 0.6, metal := 0.2, glow := 0.0, a := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(c.r, c.g, c.b, a); m.roughness = rough; m.metallic = metal
	if glow > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = glow
	if a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _box(p: Node3D, at: Vector3, s: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = s; mi.mesh = b; mi.material_override = m
	mi.position = at; mi.rotation_degrees = rot; p.add_child(mi); return mi

func _cyl(p: Node3D, at: Vector3, r0: float, r1: float, h: float, m: Material, rot := Vector3.ZERO, seg := 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = r0; c.bottom_radius = r1; c.height = h; c.radial_segments = seg
	mi.mesh = c; mi.material_override = m; mi.position = at; mi.rotation_degrees = rot; p.add_child(mi); return mi

func _sph(p: Node3D, at: Vector3, s: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.5; sm.height = 1.0; mi.mesh = sm; mi.material_override = m
	mi.position = at; mi.scale = s; p.add_child(mi); return mi

## the airframe faces -Z (nose), skids at y 0; ~13 m nose to tail rotor, 11 m rotor
func _ready() -> void:
	var body := _mat(OLIVE); var dark := _mat(DARK, 0.7); var band := _mat(BAND, 0.5)
	var glass := _mat(Color("1d2a30"), 0.1, 0.6); var steel := _mat(Color("6c6f72"), 0.4, 0.8)
	_box(self, Vector3(0, 1.75, 0.2), Vector3(2.3, 1.9, 4.2), body)                        # cabin
	_sph(self, Vector3(0, 1.75, -2.0), Vector3(2.3, 1.9, 2.4), body)                       # rounded nose
	_sph(self, Vector3(0, 2.05, -2.55), Vector3(2.0, 1.2, 1.6), glass)                      # canopy
	_box(self, Vector3(0, 1.75, 0.2), Vector3(2.34, 0.35, 4.22), band)                      # the orange band
	_box(self, Vector3(0, 2.85, 0.6), Vector3(1.5, 0.6, 2.6), body)                         # engine housing
	_box(self, Vector3(0, 2.85, 2.0), Vector3(0.9, 0.5, 0.6), dark)                         # exhausts
	_cyl(self, Vector3(0, 2.15, 5.0), 0.28, 0.6, 5.6, body, Vector3(90, 0, 0))              # tail boom
	_box(self, Vector3(0, 3.0, 7.6), Vector3(0.18, 1.8, 1.1), body, Vector3(-18, 0, 0))     # fin
	_box(self, Vector3(0, 2.25, 7.3), Vector3(2.0, 0.1, 0.6), body)                         # stabiliser
	for w in [[-1.1, 1.0], [1.1, -1.0]]:                                                     # side windows
		_box(self, Vector3(w[0], 2.1, -0.4), Vector3(0.05, 0.6, 0.8), glass)
	for sx in [-1.0, 1.0]:                                                                   # skids
		_cyl(self, Vector3(sx * 1.25, 0.08, 0.0), 0.07, 0.07, 4.6, steel, Vector3(90, 0, 0), 8)
		for sz in [-1.2, 1.3]: _box(self, Vector3(sx * 1.1, 0.45, sz), Vector3(0.08, 0.75, 0.12), steel, Vector3(0, 0, sx * 18))
	_door = Node3D.new(); add_child(_door); _door.position = Vector3(1.17, 1.65, 0.6)        # sliding door (right side)
	_box(_door, Vector3.ZERO, Vector3(0.06, 1.5, 1.6), body)
	_box(_door, Vector3(0.02, 0.25, 0), Vector3(0.05, 0.5, 1.0), glass)
	_box(self, Vector3(1.12, 1.6, 0.6), Vector3(0.02, 1.45, 1.55), _mat(Color("15181a"), 0.9, 0.0))   # the dark doorway behind it
	# main rotor
	_cyl(self, Vector3(0, 3.35, 0.4), 0.12, 0.14, 0.5, steel, Vector3.ZERO, 8)
	_main = Node3D.new(); add_child(_main); _main.position = Vector3(0, 3.62, 0.4)
	_cyl(_main, Vector3.ZERO, 0.32, 0.32, 0.18, dark, Vector3.ZERO, 10)
	for k in 4:
		var b := _box(_main, Vector3.ZERO, Vector3(0.38, 0.05, 5.4), dark); b.rotation.y = TAU * k / 4.0
		b.translate_object_local(Vector3(0, 0, 2.75))
	_blur = MeshInstance3D.new(); var bm := CylinderMesh.new(); bm.top_radius = 5.6; bm.bottom_radius = 5.6; bm.height = 0.02; bm.radial_segments = 40
	_blur.mesh = bm; _blur.material_override = _mat(Color(0.15, 0.16, 0.14), 1.0, 0.0, 0.0, 0.0); _main.add_child(_blur)
	# tail rotor
	_tail = Node3D.new(); add_child(_tail); _tail.position = Vector3(0.18, 3.1, 7.8)
	for k in 2:
		var tb := _box(_tail, Vector3.ZERO, Vector3(0.04, 1.5, 0.16), dark); tb.rotation.x = PI * k / 2.0
	# lights: a red beacon on top, a white landing light under the nose
	_beacon = _sph(self, Vector3(0, 3.2, 1.6), Vector3(0.18, 0.18, 0.18), _mat(Color(1, 0.1, 0.05), 0.5, 0.0, 6.0))
	var ll := SpotLight3D.new(); ll.position = Vector3(0, 0.9, -2.6); ll.rotation_degrees = Vector3(-70, 0, 0); ll.light_energy = 3.0; ll.spot_range = 30; ll.spot_angle = 28; add_child(ll)
	# downwash dust, world-space, switched on near the ground
	_dust = FxCos.emitter({"tex": "smoke", "add": false, "n": 60, "life": 1.4, "size": 1.4, "vel": Vector2(5.0, 9.0), "grav": Vector3(0, 0.4, 0),
		"spread": 8.0, "dir": Vector3(1, 0.05, 0), "ring": 2.5, "damp": Vector2(3.0, 5.0), "curve": FxCos.shrink(0.6, 1.4),
		"ramp": FxCos.ramp([Color(0.8, 0.7, 0.55, 0.0), Color(0.8, 0.7, 0.55, 0.55), Color(0.75, 0.68, 0.58, 0.0)])})
	_dust.angle_min = 0; _dust.angle_max = 360; _dust.direction = Vector3(1, 0, 0); _dust.spread = 180.0; _dust.flatness = 0.95
	_dust.emitting = false; add_child(_dust); _dust.top_level = true

func _process(dt: float) -> void:
	_t += dt
	_main.rotation.y += dt * rotor * 26.0
	_tail.rotation.x += dt * rotor * 60.0
	var bmat := _blur.material_override as StandardMaterial3D
	bmat.albedo_color.a = clampf((rotor - 0.4) * 0.9, 0.0, 0.35)
	(_beacon.material_override as StandardMaterial3D).emission_energy_multiplier = 8.0 if fmod(_t, 1.0) < 0.12 else 0.3
	# dust where the downwash meets the ground (ray straight down, within 9 m)
	var sp := get_world_3d().direct_space_state if is_inside_tree() else null
	var on := false
	if sp and rotor > 0.5:
		var hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position - Vector3(0, 9, 0)))
		if not hit.is_empty(): on = true; _dust.global_position = hit["position"] + Vector3(0, 0.2, 0)
		elif global_position.y < 16.0: on = true; _dust.global_position = Vector3(global_position.x, global_position.y - minf(9.0, global_position.y - 6.0), global_position.z)
	_dust.emitting = on

func door(open: bool, t := 0.8) -> void:
	create_tween().tween_property(_door, "position:z", 2.2 if open else 0.6, t).set_trans(Tween.TRANS_SINE)

## from far off over `from`, a banking approach, a hover over the pad, then down onto it
func fly_in(from: Vector3, pad: Vector3, yaw: float, time := 9.0) -> void:
	global_position = from; rotor = 1.0
	var hover := pad + Vector3(0, 9.0, 0)
	look_at(hover, Vector3.UP); rotation.x = deg_to_rad(-10.0)           # nose down while flying in
	var tw := create_tween()
	tw.tween_property(self, "global_position", hover, time * 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "rotation", Vector3(deg_to_rad(6.0), yaw, deg_to_rad(-6.0)), time * 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "rotation", Vector3(0, yaw, 0), time * 0.08)
	tw.tween_property(self, "global_position", pad, time * 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: landed.emit())

## up, nose down, away over `to`, the rotor spinning on
func lift_off(to: Vector3, time := 6.0) -> void:
	var up := global_position + Vector3(0, 7.0, 0)
	var tw := create_tween()
	tw.tween_property(self, "global_position", up, time * 0.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "rotation:x", deg_to_rad(-14.0), time * 0.15)
	tw.tween_property(self, "global_position", to, time * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: gone.emit())
