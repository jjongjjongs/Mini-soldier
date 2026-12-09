class_name ZVoice
extends RefCounted
## Zombie / boss voices and feet (sounds made by tools/sfx/zsfx.py, loaded by Sfx): idle groans while chasing,
## a snarl up close, attack / hurt / death, footsteps near the camera. One per zombie - the host's Zombie / boss
## and the co-op client's NetZombie use the same sets, so both phones hear the same thing.
## A horde stays bearable: ordinary zombies share a few voice / step slots (Sfx.play_at groups), bosses never wait.

const SETS := {
	"zombie": {"die": ["z_die", 2], "attack": ["z_attack", 2], "hurt": ["z_hurt", 2], "idle": ["z_groan", 4], "near": ["z_snarl", 2],
		"idle_t": [3.0, 7.5], "idle_r": 30.0, "step": ["z_step", 2], "step_db": -5.0, "step_r": 14.0, "stride": 0.75, "pitch": [0.85, 1.18]},
	"brute": {"roar": "br_roar", "die": "br_die", "hurt": ["br_hurt", 2], "step": "br_step", "step_db": -1.0, "step_r": 45.0, "stride": 1.7},
	"fire": {"roar": "fi_roar", "die": "fi_die", "hurt": ["fi_hurt", 2], "idle": "fi_breath", "idle_t": [3.2, 4.5], "idle_r": 18.0,
		"step": ["z_step", 2], "step_db": 0.0, "step_r": 18.0, "stride": 1.2, "step_pitch": 0.72},
	"armor": {"roar": "ar_roar", "die": "ar_die", "hurt": ["ar_hurt", 2], "idle": ["ar_radio", 2], "idle_t": [6.0, 11.0], "idle_r": 26.0,
		"step": "ar_step", "step_db": 0.0, "step_r": 22.0, "stride": 1.2},
	"scream": {"roar": "sc_roar", "die": "sc_die", "hurt": ["sc_hurt", 2], "idle": ["sc_chitter", 2], "idle_t": [2.5, 5.0], "idle_r": 22.0,
		"step": ["z_step", 2], "step_db": -2.0, "step_r": 16.0, "stride": 1.1, "step_pitch": 1.12},
}

var s: Dictionary
var boss := false
var pitch := 1.0                 # each ordinary zombie its own voice
var _idle_t := 0.0
var _step_d := 0.0
var _hurt_at := 0.0             # (clock time: the next pain sound allowed - frozen / stunned bodies still count down)

func _init(body_id: String) -> void:
	boss = SETS.has(body_id) and body_id != "zombie"
	s = SETS.get(body_id, SETS["zombie"])
	var pr: Array = s.get("pitch", [1.0, 1.0])
	pitch = randf_range(float(pr[0]), float(pr[1]))
	_idle_t = randf_range(0.5, 4.0)

static func pick(v) -> String:
	if v is Array: return "%s%d" % [v[0], randi() % int(v[1]) + 1]
	return String(v)

func say(n: Node3D, key: String, db := 0.0) -> void:
	if not s.has(key): return
	var grp := "" if boss else ("death" if key == "die" else "voice")     # a death is never lost behind the groans
	Sfx.play_at(pick(s[key]), n.global_position + Vector3(0, 1.3, 0), db, pitch, grp)

## shot: a short grunt now and then. A boss's pain is decided by the host and sent to every co-op phone
## (NetZombie skips its own for bosses, so a client's shot isn't heard twice).
func hurt(n: Node3D) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _hurt_at or not s.has("hurt"): return
	if boss:
		if randf() > 0.7: return
		_hurt_at = now + randf_range(1.0, 1.6)            # steady fire: a groan every second or so, not a stutter
		var nm := pick(s["hurt"])
		Sfx.play_at(nm, n.global_position + Vector3(0, 1.8, 0), 1.0)
		NetFx.send(n, ["snd", nm, 1.0])
		return
	if randf() > 0.55: return
	_hurt_at = now + 0.8
	say(n, "hurt", -2.0)

## every physics frame while alive: idle voice (snarl within 6 m of its target) + a step per stride walked
func tick(n: Node3D, dt: float, speed: float, to_target: float) -> void:
	var cam := n.get_viewport().get_camera_3d()
	if cam == null: return
	var cd := cam.global_position.distance_to(n.global_position)
	if s.has("idle"):
		_idle_t -= dt
		if _idle_t <= 0.0:
			var r: Array = s["idle_t"]
			_idle_t = randf_range(float(r[0]), float(r[1]))
			if cd < float(s["idle_r"]):
				var near := s.has("near") and to_target < 6.0
				if near: _idle_t *= 0.45
				Sfx.play_at(pick(s["near"] if near else s["idle"]), n.global_position + Vector3(0, 1.3, 0), 0.0, pitch, "" if boss else "voice")
	if speed > 0.4 and cd < float(s["step_r"]):
		_step_d += speed * dt
		if _step_d >= float(s["stride"]):
			_step_d = 0.0
			Sfx.play_at(pick(s["step"]), n.global_position, float(s["step_db"]), float(s.get("step_pitch", 1.0)) * randf_range(0.92, 1.08), "" if boss else "step")
