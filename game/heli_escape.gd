class_name HeliEscape
extends Node3D
## 구조 헬기: the rescue helicopter model (assets/heli/heli.glb, built by tools/blender/build_heli.py) with a rope
## ladder that unrolls from the hoist arm. Rotor speed drives the blades, the blur disc, the downwash dust and the
## rotor sound; the ladder swings behind the helicopter when it speeds up or turns.
## Moves are driven from outside (RescueEscape) - this node only animates itself from its own motion.

const MODEL := preload("res://assets/heli/heli.glb")
const RUNG := 0.34                  # metres between rungs
const MAX_LEN := 40.0

var rotor := 1.0                   # 0..1 main rotor speed
var ladder_len := 0.0              # how far the ladder has unrolled (m)
var _main: Node3D
var _tail: Node3D
var _blur: MeshInstance3D
var _door: Node3D
var _winch: Node3D
var ladder: Node3D                 # pivot at the hoist pulley; rungs hang down its -Y
var _ropes: Array[MeshInstance3D] = []
var _rungs: MultiMeshInstance3D
var _dust: CPUParticles3D
var _snd: AudioStreamPlayer
var _beacons: Array[StandardMaterial3D] = []
var _t := 0.0
var _swing := Vector2.ZERO         # ladder tilt (x: about the heli's forward axis, y: about its side axis), radians
var _swing_v := Vector2.ZERO
var _last_v := Vector3.ZERO
var _last_p := Vector3.ZERO
var _door_closed_z := 0.0

static var _rotor_wav: AudioStreamWAV

func _ready() -> void:
	var m := MODEL.instantiate(); add_child(m)
	_main = m.find_child("Rotor", true, false) as Node3D
	_tail = m.find_child("TailRotor", true, false) as Node3D
	_door = m.find_child("Door", true, false) as Node3D
	_winch = m.find_child("Winch", true, false) as Node3D
	_blur = m.find_child("RotorBlur", true, false) as MeshInstance3D
	if _blur:
		var bm := StandardMaterial3D.new(); bm.albedo_color = Color(0.1, 0.11, 0.1, 0.0)
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bm.cull_mode = BaseMaterial3D.CULL_DISABLED; bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blur.material_override = bm; _blur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _door: _door_closed_z = _door.position.z
	# the red lights blink (they are emissive materials in the model)
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if mat and mat.resource_name == "H_Red":
				var c := mat.duplicate() as StandardMaterial3D; mi.set_surface_override_material(s, c); _beacons.append(c)
	_build_ladder()
	var ll := SpotLight3D.new(); ll.position = Vector3(0, 1.0, -2.9); ll.rotation_degrees = Vector3(-62, 0, 0)
	ll.light_energy = 4.0; ll.spot_range = 45; ll.spot_angle = 22; ll.shadow_enabled = false; add_child(ll)
	_dust = FxCos.emitter({"tex": "smoke", "add": false, "n": 70, "life": 1.5, "size": 1.6, "vel": Vector2(6.0, 10.0), "grav": Vector3(0, 0.4, 0),
		"spread": 8.0, "dir": Vector3(1, 0.05, 0), "ring": 2.5, "damp": Vector2(3.0, 5.0), "curve": FxCos.shrink(0.6, 1.4),
		"ramp": FxCos.ramp([Color(0.8, 0.7, 0.55, 0.0), Color(0.8, 0.7, 0.55, 0.5), Color(0.75, 0.68, 0.58, 0.0)])})
	_dust.direction = Vector3(1, 0, 0); _dust.spread = 180.0; _dust.flatness = 0.95
	_dust.emitting = false; add_child(_dust); _dust.top_level = true
	# not positional: a cut-scene sound, its loudness from the distance to the camera (works in any viewport)
	_snd = AudioStreamPlayer.new(); _snd.stream = rotor_sound(); _snd.volume_db = -60.0
	add_child(_snd)
	if Controls.sfx_on: _snd.play()
	_last_p = global_position

func _build_ladder() -> void:
	ladder = Node3D.new(); ladder.name = "Ladder"; add_child(ladder)
	ladder.position = _winch.position if _winch else Vector3(1.9, 2.66, 0.25)
	var rope := StandardMaterial3D.new(); rope.albedo_color = Color("c9b48a"); rope.roughness = 0.9
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color("e0662a"); wood.roughness = 0.6
	for z in [-0.21, 0.21]:
		var r := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.022; cm.bottom_radius = 0.022; cm.height = 1.0; cm.radial_segments = 6
		r.mesh = cm; r.material_override = rope; ladder.add_child(r); r.position.z = z; _ropes.append(r)
	var bar := MeshInstance3D.new(); var bb := BoxMesh.new(); bb.size = Vector3(0.06, 0.06, 0.5); bar.mesh = bb; bar.material_override = wood
	ladder.add_child(bar)                                                    # spreader under the pulley
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	var rm := BoxMesh.new(); rm.size = Vector3(0.05, 0.04, 0.46); mm.mesh = rm
	mm.instance_count = int(MAX_LEN / RUNG) + 1
	for i in mm.instance_count: mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, -RUNG * (i + 1), 0)))
	mm.visible_instance_count = 0
	_rungs = MultiMeshInstance3D.new(); _rungs.multimesh = mm; _rungs.material_override = wood; ladder.add_child(_rungs)

## the world transform of a point `d` metres down the ladder, facing the helicopter's side (for a climber)
func rung_xform(d: float) -> Transform3D:
	var p := ladder.to_global(Vector3(0.2, -d, 0))
	var face := -ladder.global_basis.x; face.y = 0
	if face.length() < 0.01: face = Vector3.FORWARD
	return Transform3D(Basis.looking_at(face.normalized(), Vector3.UP), p)       # climbers face the helicopter (-Z forward)

## the winch in world space, for placing the helicopter so its ladder hangs over a spot
func winch_offset() -> Vector3:
	return ladder.position

## a jolt through the ladder (someone grabbed on)
func kick_ladder(v: float) -> void:
	_swing_v += Vector2(v * 0.4, v)

func door(open: bool, t := 0.8) -> void:
	if _door: create_tween().tween_property(_door, "position:z", _door_closed_z + (1.5 if open else 0.0), t).set_trans(Tween.TRANS_SINE)

func _process(dt: float) -> void:
	if dt <= 0.0: return
	_t += dt
	if _main: _main.rotate_object_local(Vector3.UP, dt * rotor * 24.0)
	if _tail: _tail.rotate_object_local(Vector3.RIGHT, dt * rotor * 55.0)
	if _blur: (_blur.material_override as StandardMaterial3D).albedo_color.a = clampf((rotor - 0.4) * 0.8, 0.0, 0.32)
	for b in _beacons: b.emission_energy_multiplier = 6.0 if fmod(_t, 1.1) < 0.12 else 0.2
	if _snd:
		_snd.pitch_scale = 0.6 + 0.4 * rotor
		var c := get_viewport().get_camera_3d()
		var d := c.global_position.distance_to(global_position) if c else 30.0
		_snd.volume_db = linear_to_db(clampf(28.0 / maxf(d, 1.0), 0.08, 1.0) * rotor)
	# ladder: ropes / rungs to the unrolled length; it trails behind the acceleration like a pendulum
	var L := clampf(ladder_len, 0.0, MAX_LEN)
	for r in _ropes: r.visible = L > 0.05; r.scale.y = maxf(L, 0.01); r.position.y = -L * 0.5
	_rungs.multimesh.visible_instance_count = int(L / RUNG)
	var v := (global_position - _last_p) / dt; _last_p = global_position
	var a := (v - _last_v) / dt; _last_v = v
	a = a.limit_length(25.0)
	var loc := global_basis.inverse() * (a + v * 0.12)                    # drag from air speed keeps it trailing
	var tgt := Vector2(clampf(atan2(loc.x, 9.8), -0.6, 0.6), clampf(-atan2(loc.z, 9.8), -0.6, 0.6))
	var k := 9.8 / maxf(2.0, L * 0.5)                                        # a longer ladder swings slower
	_swing_v += ((tgt - _swing) * k - _swing_v * 1.6) * dt
	_swing += _swing_v * dt
	ladder.rotation = Vector3(_swing.y, 0, _swing.x)
	# downwash dust where the rotor wash meets the ground (within 14 m)
	var on := false
	if rotor > 0.5 and is_inside_tree():
		var sp := get_world_3d().direct_space_state
		var hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3(0, -0.5, 0), global_position - Vector3(0, 14, 0)))
		if not hit.is_empty(): on = true; _dust.global_position = hit["position"] + Vector3(0, 0.2, 0)
	_dust.emitting = on

## the rotor, one seamless second: 10 blade slaps (a band of noise 200 Hz - 2 kHz with a short thump under it, the
## band phone speakers play) over a turbine whine and a steady hiss; normalised loud
static func rotor_sound() -> AudioStreamWAV:
	if _rotor_wav: return _rotor_wav
	var rate := 22050; var n := rate
	var buf := PackedFloat32Array(); buf.resize(n)
	var lo := 0.0; var lo2 := 0.0; var hp_in := 0.0; var hp := 0.0
	var seed_ := 12345
	var peak := 0.0
	for i in n:
		var t := float(i) / rate
		seed_ = (seed_ * 1103515245 + 12345) & 0x7fffffff
		var noise := float(seed_) / 0x7fffffff * 2.0 - 1.0
		lo += (noise - lo) * 0.45                   # ~2 kHz low-pass
		hp = 0.94 * (hp + lo - hp_in); hp_in = lo   # ~200 Hz high-pass
		lo2 += (hp - lo2) * 0.6
		var ph := fmod(t * 10.0, 1.0)
		var slap := exp(-ph * 14.0)
		var thump := sin(TAU * 110.0 * ph / 10.0) * exp(-ph * 22.0)
		var whine := sin(TAU * 1320.0 * t) * 0.05 + sin(TAU * 2640.0 * t) * 0.025 + sin(TAU * 3960.0 * t) * 0.012
		var v := lo2 * (0.18 + 1.6 * slap) + thump * 0.55 + whine
		buf[i] = v; peak = maxf(peak, absf(v))
	var data := PackedByteArray(); data.resize(n * 2)
	for i in n:
		var q := int(clampf(buf[i] / peak * 0.9, -1.0, 1.0) * 32767.0)
		if q < 0: q += 65536
		data[i * 2] = q & 0xFF; data[i * 2 + 1] = (q >> 8) & 0xFF
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_begin = 0; w.loop_end = n
	_rotor_wav = w; return w
