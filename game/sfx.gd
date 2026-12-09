extends Node
## Procedural SFX — all sounds are synthesized into AudioStreamWAV buffers at
## startup (no binary assets, stays text-authorable for the no-PC pipeline).
## Player's own weapon/UI play non-positional; bots/zombies/deaths play in 3D.

const RATE := 22050

var _bank := {}          # name -> AudioStreamWAV
var _pool: Array = []    # non-positional AudioStreamPlayer round-robin
var _pi := 0

func _ready() -> void:
	_bank["shot"] = _make_shot()
	_bank["hit"] = _make_hit()
	_bank["hurt"] = _make_hurt()
	_bank["reload"] = _make_reload()
	_bank["die"] = _make_die()
	_bank["ui"] = _make_ui()
	_bank["boom"] = _make_boom()
	_bank["throw"] = _make_throw()
	_bank["step"] = _make_step(0)
	_bank["step2"] = _make_step(1)
	_bank["jump"] = _make_jump()
	_bank["land"] = _make_land()
	_bank["key"] = _make_tone(1480.0, 0.07, 0.0)        # bomb keypad while planting
	_bank["beep"] = _make_tone(2200.0, 0.11, 0.0)       # planted bomb tick
	_bank["armed"] = _make_tone(1200.0, 0.32, 1.6)      # rising chirp: bomb planted
	_bank["defuse"] = _make_click()                     # wire / tool clicks while defusing
	_bank["defused"] = _make_tone(900.0, 0.35, -0.6)    # falling tone: defused
	_bank["ding"] = _make_ding()                        # steel plate hit
	# zombie weapons
	_bank["axe_swing"] = _make_whoosh(0.28, 0.55)
	_bank["axe_hit"] = _make_chop()
	_bank["dbarrel"] = _make_boomstick()
	_bank["break"] = _make_break()
	_bank["glass"] = _make_glass()
	_bank["flame"] = _make_flame()
	_bank["nail"] = _make_nail()
	_bank["medic"] = _make_medic()                      # 메디 펄스: an airy hiss + a bright two-note chime
	_bank["medic_ready"] = _make_medic_ready()          # 메디 펄스: a charge is back (soft high blip)
	_bank["twang"] = _make_twang()
	_bank["zap"] = _make_zap()
	_bank["saw"] = _make_saw()                          # (old one-shot slice, kept for the effect editor / fallbacks)
	_bank["saw_loop"] = _make_saw_loop()
	_bank["saw_idle"] = _make_saw_idle()                # 전기톱: two-stroke engine + chain, a seamless loop (pitch = rpm)
	_bank["saw_cut"] = _make_saw_cut()                  # 전기톱: the chain chewing into a zombie
	_bank["molotov"] = _make_molotov()                  # 화염병: bottle smash, whoomph, 5 s of crackling fire
	_bank["decoy_beep"] = _make_decoy_beep()            # 미끼 폭탄: cheap electronic double chirp
	_bank["bigboom"] = _make_bigboom()                  # 미끼 폭탄: the big blast
	_bank["cryo_burst"] = _make_cryo_burst()            # 냉동 수류탄: gas hiss, ice crackling over
	_bank["shock_burst"] = _make_shock_burst()          # 전기 수류탄: crack + buzzing arcs
	_bank["spin"] = _make_spin()                        # 미니건: barrels winding up
	_bank["freeze"] = _make_seq([[0.0, 0.6, 3200.0], [0.05, 0.5, 3900.0], [0.11, 0.45, 2700.0], [0.18, 0.35, 4400.0]])
	_bank["launch"] = _make_launch()                    # 유탄발사기: the hollow thump out of the tube
	_bank["roar"] = _make_roar()
	_bank["scream"] = _make_scream()
	_bank["slam"] = _make_boom()
	# 제작 · 이펙트: kill sounds
	_bank["fx_sparkle"] = _make_seq([[0.0, 0.5, 2600.0], [0.06, 0.45, 3300.0], [0.12, 0.4, 4100.0]])
	_bank["fx_pop"] = _make_tone(420.0, 0.12, -1.2)
	_bank["fx_whoosh"] = _make_whoosh(0.32, 0.5)
	_bank["fx_zap"] = _make_zap()
	_bank["fx_ding"] = _make_ding()
	# every gun its own report + its own reload (shot_<id>, rel_<id>; anything without one falls back)
	for id in GUN:
		var g: Dictionary = GUN[id]
		_bank["shot_" + id] = _make_gun(g)
	for id in RELOAD: _bank["rel_" + id] = _make_seq(RELOAD[id])
	# the second weapon batch (machete, harpoon, flash / smoke, turret, claymore)
	_bank["machete_swing"] = _make_whoosh(0.2, 0.5)
	_bank["machete_hit"] = _machete_hit()
	_bank["harpoon_fire"] = _harpoon_fire()
	_bank["harpoon_hit"] = _harpoon_hit()
	_bank["clink"] = _make_seq([[0.0, 0.6, 1900.0], [0.18, 0.35, 2100.0], [0.3, 0.2, 2000.0]])
	_bank["flash_bang"] = _flash_bang()
	_bank["flash_ring"] = _flash_ring()
	_bank["smoke_hiss"] = _smoke_hiss()
	_bank["turret_deploy"] = _turret_deploy()
	_bank["turret_beep"] = _make_tone(1650.0, 0.09, 0.4)
	_bank["turret_end"] = _make_tone(900.0, 0.4, -0.8)
	_bank["clay_plant"] = _make_seq([[0.0, 0.7, 900.0], [0.15, 0.6, 1300.0], [0.32, 0.9, 2400.0]])
	_bank["clay_arm"] = _make_tone(2400.0, 0.06, 0.0)
	_bank["clay_boom"] = _clay_boom()
	_bank["pump"] = _make_seq([[0.0, 0.8, 700.0], [0.12, 1.0, 1400.0]])
	_bank["bolt"] = _make_seq([[0.0, 0.7, 1800.0], [0.09, 0.6, 900.0], [0.25, 0.7, 1100.0], [0.33, 0.9, 2200.0]])
	for n in FILES:                                      # made offline (tools/sfx/zsfx.py) - imported wavs
		var st = load("res://assets/sfx/z/%s.wav" % n)
		if st: _bank[n] = st
		if st is AudioStreamWAV and n in LOOPS:          # (boss flame jet: a seamless loop)
			var w := st as AudioStreamWAV
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_begin = 0; w.loop_end = int(w.get_length() * w.mix_rate) - 1
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p); _pool.append(p)

## tools/sfx/zsfx.py output in assets/sfx/z (a fixed list: an exported build can't list res:// folders)
const FILES := [
	"ar_bash", "ar_block1", "ar_block2", "ar_block3", "ar_die", "ar_nade", "ar_pin", "ar_radio1", "ar_radio2", "ar_roar", "ar_step",
	"br_charge_wind", "br_crash", "br_debris", "br_die", "br_hit", "br_roar", "br_slam", "br_slam_wind", "br_step", "br_swing",
	"br_throw", "fi_breath", "fi_die", "fi_flame", "fi_hit", "fi_ignite", "fi_roar", "fi_swat", "fi_tank", "fi_wind", "hit_flesh1",
	"hit_flesh2", "hit_flesh3", "hit_flesh4", "hit_head1", "hit_head2", "hit_head3", "hit_ice1", "hit_ice2", "hit_shield1",
	"hit_shield2", "hit_shield3", "hit_tank", "hit_weak1", "hit_weak2", "sc_chitter1", "sc_chitter2", "sc_claw", "sc_die",
	"sc_roar", "sc_scream", "sc_wind", "z_attack1", "z_attack2", "z_die1", "z_die2", "z_groan1", "z_groan2", "z_groan3", "z_groan4",
	"z_hurt1", "z_hurt2", "br_hurt1", "br_hurt2", "fi_hurt1", "fi_hurt2", "ar_hurt1", "ar_hurt2", "sc_hurt1", "sc_hurt2", "z_snarl1", "z_snarl2", "z_step1", "z_step2"]
const LOOPS := ["fi_flame"]
const IMPACT_N := {"flesh": 4, "head": 3, "shield": 3, "weak": 2, "tank": 1, "ice": 2}
const IMPACT_DB := {"flesh": -1.0, "head": 1.0, "shield": -3.0, "weak": 0.0, "tank": -1.0, "ice": -2.0}
var _imp_last := {}
var last_impact := ""          # (tests read it)
var log_on := false            # (tests: every 3D sound that actually started, by name)
var heard: Array = []

## the shooter hears the round land (replaces the old beep): flesh / head / shield / weak / tank / ice.
## Not positional (it is feedback) but quieter the farther the target; a random take, slightly re-pitched.
func impact(kind: String, dist: float = 0.0, vol_db: float = 0.0) -> void:
	if not Controls.sfx_on: return
	if not IMPACT_N.has(kind): kind = "flesh"
	var n := int(IMPACT_N[kind])
	var k := randi() % n
	if n > 1 and k == int(_imp_last.get(kind, -1)): k = (k + 1) % n
	_imp_last[kind] = k
	var name := "hit_" + kind + (str(k + 1) if n > 1 else "")
	last_impact = name
	if not _bank.has(name): play("hit", vol_db); return
	var p: AudioStreamPlayer = _pool[_pi]
	_pi = (_pi + 1) % _pool.size()
	p.stream = _bank[name]
	p.volume_db = vol_db + float(IMPACT_DB[kind]) - clampf((dist - 6.0) / 40.0, 0.0, 1.0) * 9.0
	p.pitch_scale = randf_range(0.92, 1.08)
	p.play()

# ---- playback -------------------------------------------------------------
func play(name: String, vol_db: float = 0.0) -> void:
	if not Controls.sfx_on or not _bank.has(name):
		return
	var p: AudioStreamPlayer = _pool[_pi]
	_pi = (_pi + 1) % _pool.size()
	p.stream = _bank[name]; p.volume_db = vol_db; p.pitch_scale = 1.0; p.play()

## positional: full volume within `unit` metres, fading with distance, silent past `max_d`
## (gunshots carry far, footsteps only nearby, the bomb beeps across a site)
const RANGE := {"shot": [9.0, 90.0], "boom": [14.0, 120.0], "step": [2.2, 24.0], "step2": [2.2, 24.0],
	"jump": [2.5, 24.0], "land": [2.5, 26.0], "key": [2.0, 30.0], "beep": [4.0, 70.0], "armed": [5.0, 80.0],
	"defuse": [2.0, 26.0], "defused": [5.0, 70.0], "ding": [8.0, 80.0], "roar": [10.0, 90.0], "scream": [16.0, 120.0], "slam": [12.0, 100.0], "bigboom": [16.0, 130.0], "molotov": [7.0, 60.0], "decoy_beep": [5.0, 60.0],
	"cryo_burst": [9.0, 80.0], "shock_burst": [9.0, 80.0], "flash_bang": [10.0, 90.0], "clay_boom": [14.0, 120.0], "smoke_hiss": [5.0, 50.0], "harpoon_fire": [8.0, 60.0]}
## zombie / boss sounds (tools/sfx/zsfx.py) by prefix: [unit, max distance]; the exact names in RANGE win
const ZRANGE := {"z_step": [2.0, 16.0], "z_": [5.0, 40.0], "br_step": [7.0, 60.0], "br_": [12.0, 110.0], "fi_breath": [3.0, 22.0],
	"fi_flame": [7.0, 60.0], "fi_tank": [14.0, 120.0], "fi_": [9.0, 90.0], "ar_radio": [4.0, 30.0], "ar_step": [3.0, 26.0], "ar_nade": [14.0, 120.0],
	"ar_": [9.0, 90.0], "sc_chitter": [4.0, 28.0], "sc_": [14.0, 120.0]}
## shared slots so a horde stays a few voices, not forty: group -> max playing at once
const SLOTS := {"voice": 5, "step": 6, "death": 4}
var _slot := {}
func _range_of(name: String) -> Array:
	if RANGE.has(name): return RANGE[name]
	if name.begins_with("shot_"): return RANGE["shot"]
	for k in ZRANGE:
		if name.begins_with(k): return ZRANGE[k]
	return [8.0, 60.0]
func play_at(name: String, pos: Vector3, vol_db: float = 0.0, pitch: float = 1.0, group: String = "") -> void:
	if not Controls.sfx_on or not _bank.has(name):
		return
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return
	var r: Array = _range_of(name)
	var cam := tree.root.get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(pos) > float(r[1]): return
	if group != "":
		var live: Array = (_slot.get(group, []) as Array).filter(func(q) -> bool: return is_instance_valid(q))
		_slot[group] = live
		if live.size() >= int(SLOTS.get(group, 4)): return
	if log_on: heard.append(name)
	var p := AudioStreamPlayer3D.new()
	if group != "": (_slot[group] as Array).append(p)
	p.stream = _bank[name]; p.volume_db = vol_db; p.pitch_scale = pitch
	p.unit_size = float(r[0]); p.max_distance = float(r[1])
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	tree.current_scene.add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)

# ---- zombie weapons ----------------------------------------------------------
## one-pole low-pass over white noise: k small = darker
func _lp(s: PackedFloat32Array, k: float) -> PackedFloat32Array:
	var y := 0.0
	for i in s.size(): y += (s[i] - y) * k; s[i] = y
	return s

## heavy blade cutting the air: band of noise swelling and fading, pitch of the hiss rising through the swing
func _make_whoosh(dur: float, peak: float) -> AudioStreamWAV:
	var n := _n(dur); var s := PackedFloat32Array(); s.resize(n)
	var y := 0.0; var y2 := 0.0
	for i in n:
		var t := float(i) / RATE; var u := t / dur
		var env := pow(sin(PI * clampf(u / peak * 0.5 if u < peak else 0.5 + (u - peak) / (1.0 - peak) * 0.5, 0.0, 1.0)), 2.0)
		var k := 0.04 + 0.22 * u
		y += (randf_range(-1.0, 1.0) - y) * k; y2 += (y - y2) * k
		s[i] = (y - y2) * env * 3.2
	return _wav(s)

## axe biting in: low wet thud + short crack
func _make_chop() -> AudioStreamWAV:
	var n := _n(0.26); var s := PackedFloat32Array(); s.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		y += (randf_range(-1.0, 1.0) - y) * 0.25
		var thud := sin(t * TAU * (95.0 - t * 120.0)) * exp(-t * 18.0)
		var crack := randf_range(-1.0, 1.0) * exp(-t * 90.0)
		s[i] = thud * 0.9 + y * exp(-t * 26.0) * 0.8 + crack * 0.5
	return _wav(s)

## double barrel: a big boom - crack, low body, long rumbling tail
func _make_boomstick() -> AudioStreamWAV:
	var n := _n(0.65); var s := PackedFloat32Array(); s.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		y += (randf_range(-1.0, 1.0) - y) * (0.5 - 0.4 * minf(t / 0.3, 1.0))
		var crack := randf_range(-1.0, 1.0) * exp(-t * 60.0)
		var body := sin(t * TAU * (70.0 - t * 30.0)) * exp(-t * 9.0)
		s[i] = clampf(crack * 0.9 + y * exp(-t * 6.0) * 1.4 + body * 0.9, -1.0, 1.0)
	return _wav(s)

## break-action reload: lever clack + barrels dropping open, two shells thunking in, snapping shut
func _make_break() -> AudioStreamWAV:
	var n := _n(1.2); var s := PackedFloat32Array(); s.resize(n)
	var hits := [[0.0, 1.0, 2400.0], [0.06, 0.8, 900.0], [0.45, 0.5, 1300.0], [0.62, 0.5, 1250.0], [1.0, 1.0, 1800.0], [1.03, 0.6, 700.0]]
	for i in n:
		var t := float(i) / RATE; var v := 0.0
		for h in hits:
			var dt: float = t - float(h[0])
			if dt >= 0.0 and dt < 0.08:
				v += (randf_range(-1.0, 1.0) * 0.6 + sin(dt * TAU * float(h[2])) * 0.5) * exp(-dt * 70.0) * float(h[1])
		s[i] = v * 0.8
	return _wav(s)

## window glass shattering: a sharp crack, then many small bright tinkles falling off
func _make_glass() -> AudioStreamWAV:
	var n := _n(0.9); var s := PackedFloat32Array(); s.resize(n)
	var bits := [[0.0, 1.0, 3800.0]]
	for k in 26: bits.append([randf_range(0.02, 0.75), randf_range(0.15, 0.5), randf_range(3000.0, 7500.0)])
	for i in n:
		var t := float(i) / RATE; var v := 0.0
		if t < 0.05: v += randf_range(-1.0, 1.0) * exp(-t * 60.0)
		for h in bits:
			var dt: float = t - float(h[0])
			if dt >= 0.0 and dt < 0.06: v += sin(dt * TAU * float(h[2])) * exp(-dt * 90.0) * float(h[1])
		s[i] = v * 0.6
	return _wav(s)

## flamethrower: a seamless 1 s loop of low roaring noise with crackles (played looped while firing)
func _make_flame() -> AudioStreamWAV:
	var n := _n(1.0); var s := PackedFloat32Array(); s.resize(n)
	var y := 0.0; var y2 := 0.0
	for i in n:
		var t := float(i) / RATE
		y += (randf_range(-1.0, 1.0) - y) * 0.09; y2 += (y - y2) * 0.02
		var rumble := 0.75 + 0.25 * sin(t * TAU * 7.0) * sin(t * TAU * 3.0)
		var crackle := randf_range(-1.0, 1.0) * (1.0 if randf() < 0.004 else 0.0)
		s[i] = (y * 2.2 + y2 * 3.0) * rumble + crackle * 0.6
	var fade := _n(0.05)                   # cross-fade the ends so the loop has no click
	for i in fade:
		var a := float(i) / fade
		s[i] = s[i] * a + s[n - fade + i] * (1.0 - a)
	var w := _wav(s.slice(0, n - fade))
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_begin = 0; w.loop_end = n - fade
	return w

## nail gun: pneumatic "tchk" - a sharp metallic snap and a short burst of air
func _make_nail() -> AudioStreamWAV:
	var n := _n(0.14); var s := PackedFloat32Array(); s.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		y += (randf_range(-1.0, 1.0) - y) * 0.6
		var snap := (sin(t * TAU * 2600.0) * 0.5 + sin(t * TAU * 3900.0) * 0.3) * exp(-t * 110.0)
		var air := y * exp(-t * 35.0) * (1.0 if t > 0.01 else 0.3)
		var thud := sin(t * TAU * 180.0) * exp(-t * 60.0)
		s[i] = snap * 0.8 + air * 0.6 + thud * 0.5
	return _wav(s)

## 메디 펄스: a short airy "shhk" from the dish, then a clear rising chime (two bell partials)
func _make_medic() -> AudioStreamWAV:
	var n := _n(0.9); var s := PackedFloat32Array(); s.resize(n)
	var y := 0.0; var y2 := 0.0
	for i in n:
		var t := float(i) / RATE
		y += (randf_range(-1.0, 1.0) - y) * 0.75; y2 += (y - y2) * 0.35
		var hiss := (y - y2) * exp(-t * 14.0) * (minf(t / 0.02, 1.0))
		var b1 := sin(t * TAU * 1046.5) + 0.35 * sin(t * TAU * 2093.0 * 1.003)
		var b2 := (sin(t * TAU * 1568.0) + 0.3 * sin(t * TAU * 3136.0)) * (1.0 if t > 0.09 else 0.0)
		var chime := b1 * exp(-t * 5.0) * 0.32 + b2 * exp(-maxf(t - 0.09, 0.0) * 4.0) * 0.3
		var whoosh := sin(t * TAU * (220.0 + 380.0 * t)) * exp(-t * 9.0) * 0.18
		s[i] = hiss * 0.7 + chime + whoosh
	return _wav(s)
func _make_medic_ready() -> AudioStreamWAV:
	var n := _n(0.22); var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(t * TAU * 1760.0) * exp(-t * 18.0) + 0.5 * sin(t * TAU * 2637.0) * exp(-maxf(t - 0.06, 0.0) * 20.0) * (1.0 if t > 0.06 else 0.0)) * 0.35
	return _wav(s)

## crossbow: a string's twang - low plucked tone that drops a little, wood knock, quick air
func _make_twang() -> AudioStreamWAV:
	var n := _n(0.35); var s := PackedFloat32Array(); s.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 140.0 * (1.0 + 0.6 * exp(-t * 30.0))
		var string := (sin(t * TAU * f) + 0.4 * sin(t * TAU * f * 2.0) + 0.2 * sin(t * TAU * f * 3.0)) * exp(-t * 11.0)
		y += (randf_range(-1.0, 1.0) - y) * 0.4
		var knock := sin(t * TAU * 320.0) * exp(-t * 80.0)
		s[i] = string * 0.6 + knock * 0.5 + y * exp(-t * 40.0) * 0.4
	return _wav(s)

## tesla: an electric crack - buzzing square-ish tone with random snaps, quick decay
func _make_saw() -> AudioStreamWAV:
	var n := _n(0.2); var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var f := 92.0 + 14.0 * sin(t * TAU * 11.0)
		var saw := fposmod(t * f, 1.0) * 2.0 - 1.0
		var saw2 := fposmod(t * f * 2.02, 1.0) * 2.0 - 1.0
		var env := minf(1.0, t / 0.01) * minf(1.0, (0.2 - t) / 0.03)
		s[i] = (saw * 0.45 + saw2 * 0.25 + randf_range(-1.0, 1.0) * 0.22) * env * 0.75
	return _wav(s)

## 전기톱, modelled on a real two-stroke saw: the firing rate IS the pitch - ~50 Hz lumpy idle (2,900 rpm), ~160 Hz
## cutting under load, ~200 Hz wide open. Two loops cross-faded by throttle (player._saw_engine):
## saw_loop = the screaming high end (175 firings/s, sharp exhaust pulses through a nasal muffler + chain hiss),
## saw_idle = the burbling idle (50/s, uneven, a little clutch rattle).
func _saw_pulse_loop(fire_hz: int, cycles: int, idle: bool) -> AudioStreamWAV:
	var per := RATE / fire_hz                       # whole samples per firing (175 -> 126, 50 -> 441)
	var n := per * cycles; var s := PackedFloat32Array(); s.resize(n)
	var amp := []
	for k in cycles:
		var a := randf_range(0.85, 1.0)
		if idle and randf() < 0.22: a *= randf_range(0.2, 0.5)           # misfires: the "blub-blub" idle
		amp.append(a)
	var f1 := 420.0 if idle else 760.0; var f2 := 1100.0 if idle else 1650.0; var f3 := 2600.0 if idle else 3300.0
	var y := 0.0; var hp := 0.0
	for i in n:
		var c := i / per; var k := i % per
		var dt := float(k) / RATE
		var x := float(amp[c]) * (exp(-dt * 900.0) - 0.35 * exp(-dt * 260.0))   # exhaust pulse: sharp push, softer pull back
		# three resonators (muffler / housing): a damped spring each, driven by the pulse
		var o := 0.0
		for rr in [[f1, 0.55], [f2, 0.4], [f3, 0.18]]:
			o += sin(dt * TAU * float(rr[0])) * exp(-dt * float(rr[0]) * 0.22) * float(rr[1])
		o *= float(amp[c])
		var w := randf_range(-1.0, 1.0)
		y += (w - y) * 0.55; hp = w - y
		var chain := 0.0 if idle else hp * (0.6 + 0.4 * sin(float(i) / n * TAU * float(cycles) * 2.0)) * 0.11
		var rattle := 0.0
		if idle and k < 18 and c % 3 == 0: rattle = w * 0.12 * (1.0 - k / 18.0)
		s[i] = tanh((x * 0.7 + o * 1.15 + chain + rattle) * 1.3) * 0.8
	var wv := _wav(s)
	wv.loop_mode = AudioStreamWAV.LOOP_FORWARD; wv.loop_begin = 0; wv.loop_end = n
	return wv
func _make_saw_loop() -> AudioStreamWAV: return _saw_pulse_loop(175, 175, false)
func _make_saw_idle() -> AudioStreamWAV: return _saw_pulse_loop(50, 100, true)

## the chain biting meat: a wet grinding tear (noise, gurgling at ~35 Hz) over a dropping bog-down thud
func _make_saw_cut() -> AudioStreamWAV:
	var n := _n(0.26); var s := PackedFloat32Array(); s.resize(n)
	var y := 0.0; var y2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := randf_range(-1.0, 1.0)
		y += (w - y) * 0.3; y2 += (y - y2) * 0.3
		var grind := (y - y2) * (0.55 + 0.45 * sin(t * TAU * 35.0)) * 2.6
		var thud := sin(t * TAU * (160.0 - 140.0 * t)) * exp(-t * 14.0)
		var env := minf(1.0, t / 0.008) * exp(-t * 7.0)
		s[i] = tanh((grind * env * 0.8 + thud * 1.1) * 0.9)
	return _wav(s)

## 화염병: a thick bottle bursting, a deep "whoomph" as the fuel catches, then a fire bed that crackles and
## pops for ~5 s and dies down (one sound, the pool's whole life)
func _make_molotov() -> AudioStreamWAV:
	var dur := 5.6; var n := _n(dur); var s := PackedFloat32Array(); s.resize(n)
	var bits := []
	for k in 22: bits.append([randf_range(0.0, 0.45), randf_range(0.2, 0.6), randf_range(1800.0, 5200.0)])
	var pops := []
	for k in 70: pops.append([randf_range(0.35, dur - 0.4), randf_range(0.25, 1.0), randf_range(0.002, 0.012)])
	var lp := 0.0; var lp2 := 0.0; var hp := 0.0
	for i in n:
		var t := float(i) / RATE; var v := 0.0
		var w := randf_range(-1.0, 1.0)
		if t < 0.06: v += w * exp(-t * 45.0) * 0.9                                     # the smash
		for h in bits:
			var dt: float = t - float(h[0])
			if dt >= 0.0 and dt < 0.07: v += sin(dt * TAU * float(h[2])) * exp(-dt * 70.0) * float(h[1]) * 0.5
		lp += (w - lp) * 0.05; lp2 += (lp - lp2) * 0.05; hp += (w - hp) * 0.4
		var catch_ := clampf((t - 0.05) / 0.12, 0.0, 1.0) * exp(-maxf(0.0, t - 0.17) * 3.0)   # whoomph swell
		var whoomph := (lp2 * 9.0 + sin(t * TAU * (55.0 + 70.0 * clampf(t / 0.3, 0.0, 1.0))) * 0.6) * catch_
		var bed := clampf((t - 0.1) / 0.3, 0.0, 1.0) * clampf((dur - t) / 1.2, 0.0, 1.0)
		var roar := (lp * 2.0 + lp2 * 3.5) * (0.7 + 0.3 * sin(t * TAU * 5.0) * sin(t * TAU * 1.7)) * bed
		var cr := 0.0
		for p in pops:
			var dt2: float = t - float(p[0])
			if dt2 >= 0.0 and dt2 < 0.03: cr += (w - hp) * exp(-dt2 / float(p[2])) * float(p[1])
		s[i] = tanh(v + whoomph * 0.9 + roar * 0.9 + cr * 0.9 * bed)
	return _wav(s)

## 미끼 폭탄 ping: two quick square-ish chirps (low-high), a toy-electronics sound that carries
func _make_decoy_beep() -> AudioStreamWAV:
	var n := _n(0.17); var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var f := 1750.0 if t < 0.07 else 2600.0
		var dt := t if t < 0.07 else t - 0.08
		var on := 1.0 if (t < 0.065 or (t > 0.08 and t < 0.16)) else 0.0
		var sq := clampf(sin(dt * TAU * f) * 3.0, -1.0, 1.0)
		s[i] = sq * on * minf(1.0, dt / 0.003) * exp(-dt * 12.0) * 0.45
	return _wav(s)

## a big blast: sharp crack, a deep falling body, long rolling rumble with debris rattling down
func _make_bigboom() -> AudioStreamWAV:
	var n := _n(1.9); var s := PackedFloat32Array(); s.resize(n)
	var lp := 0.0; var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.06; lp2 += (lp - lp2) * 0.06
		var crack := w * exp(-t * 40.0)
		var body := sin(t * TAU * (48.0 - 18.0 * minf(t, 1.0))) * exp(-t * 3.0)
		var rumble := (lp * 2.0 + lp2 * 4.0) * exp(-t * 1.9)
		var debris := (w * (1.0 if randf() < 0.01 else 0.0)) * clampf((t - 0.25) / 0.2, 0.0, 1.0) * exp(-t * 2.5)
		s[i] = tanh((crack * 1.0 + body * 1.0 + rumble * 1.1 + debris * 0.7) * 0.9)     # soft-clipped: loud, not crackly
	return _wav(s)

## 냉동 수류탄: a pressurised gas blast (hiss), a soft low whump, then ice crystals crackling and tinkling
## as everything frosts over, with a cold falling shimmer
func _make_cryo_burst() -> AudioStreamWAV:
	var n := _n(1.4); var s := PackedFloat32Array(); s.resize(n)
	var ice := []
	for k in 60: ice.append([0.04 + pow(randf(), 1.6) * 1.1, randf_range(0.15, 0.6), randf_range(3500.0, 9000.0)])
	var y := 0.0; var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := randf_range(-1.0, 1.0)
		y += (w - y) * 0.5; var hiss := (w - y) * minf(1.0, t / 0.01) * exp(-t * 5.0) * 1.3
		lp += (w - lp) * 0.04
		var whump := (sin(t * TAU * (90.0 - 40.0 * t)) * 0.8 + lp * 3.0) * exp(-t * 14.0)
		var tk := 0.0
		for h in ice:
			var dt: float = t - float(h[0])
			if dt >= 0.0 and dt < 0.05: tk += sin(dt * TAU * float(h[2])) * exp(-dt * 120.0) * float(h[1])
		var shim := sin(t * TAU * (2600.0 - 900.0 * minf(t, 1.0)) + 3.0 * sin(t * TAU * 7.0)) * 0.12 * clampf(t / 0.1, 0.0, 1.0) * exp(-t * 2.8)
		s[i] = clampf(hiss * 0.7 + whump * 0.8 + tk * 0.55 + shim, -1.0, 1.0)
	return _wav(s)

## 전기 수류탄: a capacitor whine for a blink, the big crack, then a crackling buzz of arcs that flicker on and
## off and fizzle out
func _make_shock_burst() -> AudioStreamWAV:
	var n := _n(1.15); var s := PackedFloat32Array(); s.resize(n)
	var gate := 1.0; var gt := 0.0; var y := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := randf_range(-1.0, 1.0)
		var whine := sin(t * TAU * (1800.0 + 9000.0 * t)) * 0.25 if t < 0.07 else 0.0
		var tc := t - 0.07
		var crack := w * exp(-maxf(tc, 0.0) * 45.0) * (1.0 if tc >= 0.0 else 0.0)
		gt -= 1.0 / RATE
		if gt <= 0.0: gt = randf_range(0.008, 0.035); gate = 1.0 if randf() < 0.7 else 0.15   # the arc flickers
		y += (w - y) * 0.7
		var f := 100.0 + 25.0 * sin(t * TAU * 13.0)
		var buzz := (fposmod(t * f, 1.0) * 2.0 - 1.0) * 0.5 + (fposmod(t * f * 3.0, 1.0) * 2.0 - 1.0) * 0.25 + (w - y) * 0.35
		var snap := w * (1.0 if randf() < 0.004 else 0.0) * 1.5
		var arc := (buzz * gate + snap) * clampf(tc / 0.02, 0.0, 1.0) * exp(-maxf(tc, 0.0) * 3.2)
		s[i] = clampf(whine + crack * 1.1 + arc * 0.8, -1.0, 1.0)
	return _wav(s)

func _make_spin() -> AudioStreamWAV:
	var n := _n(0.6); var s := PackedFloat32Array(); s.resize(n); var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += (180.0 + 900.0 * (t / 0.6)) / RATE
		var env := minf(1.0, t / 0.05) * minf(1.0, (0.6 - t) / 0.05)
		s[i] = (sin(ph * TAU) * 0.4 + sign(sin(ph * TAU * 3.0)) * 0.12 + randf_range(-1.0, 1.0) * 0.12) * env * 0.6
	return _wav(s)

func _make_launch() -> AudioStreamWAV:
	var n := _n(0.35); var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var thump := sin(t * TAU * (95.0 - 120.0 * t)) * exp(-t * 14.0)
		s[i] = (thump * 0.9 + randf_range(-1.0, 1.0) * exp(-t * 40.0) * 0.5) * 0.9
	return _wav(s)

func _make_zap() -> AudioStreamWAV:
	var n := _n(0.32); var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var buzz: float = sign(sin(t * TAU * (120.0 + 40.0 * sin(t * TAU * 30.0)))) * 0.35
		var hiss := randf_range(-1.0, 1.0) * 0.5
		var snap := randf_range(-1.0, 1.0) * (1.0 if randf() < 0.02 else 0.0)
		var crack := randf_range(-1.0, 1.0) * exp(-t * 70.0)
		s[i] = (buzz + hiss + snap) * exp(-t * 9.0) * 0.7 + crack * 0.8
	return _wav(s)

## gun reports: crack (sharp transient), noise blast (low-passed, how dark), body (low thump, the calibre),
## tail (room / echo length), ring (metal), all scaled; numbers picked by ear per weapon class
const GUN := {
	"m4":       {"crack": 1.0, "dark": 0.45, "body": 120.0, "bodyk": 0.7, "tail": 0.28, "decay": 16.0, "ring": 0.0},   # 5.56: sharp, snappy
	"ak":       {"crack": 0.9, "dark": 0.32, "body": 85.0, "bodyk": 1.0, "tail": 0.36, "decay": 12.0, "ring": 0.0},    # 7.62: heavier, rougher
	"mp5":      {"crack": 0.7, "dark": 0.55, "body": 165.0, "bodyk": 0.45, "tail": 0.16, "decay": 28.0, "ring": 0.0},  # 9 mm SMG: light, quick
	"shotgun":  {"crack": 0.8, "dark": 0.22, "body": 62.0, "bodyk": 1.2, "tail": 0.55, "decay": 8.0, "ring": 0.0},     # 12 ga: deep boom
	"sniper":   {"crack": 1.2, "dark": 0.38, "body": 70.0, "bodyk": 1.1, "tail": 0.95, "decay": 5.0, "ring": 0.0},     # big rifle: crack + long echo
	"rpk":      {"crack": 0.9, "dark": 0.28, "body": 75.0, "bodyk": 1.1, "tail": 0.32, "decay": 13.0, "ring": 0.0},    # LMG: deep and fat
	"pistol":   {"crack": 0.9, "dark": 0.6, "body": 180.0, "bodyk": 0.4, "tail": 0.14, "decay": 32.0, "ring": 0.15},   # 9 mm pistol: snappy pop
	"minigun":  {"crack": 0.6, "dark": 0.5, "body": 140.0, "bodyk": 0.5, "tail": 0.1, "decay": 40.0, "ring": 0.0},     # 미니건: short, buzzy
	"revolver": {"crack": 1.1, "dark": 0.35, "body": 95.0, "bodyk": 1.0, "tail": 0.45, "decay": 9.0, "ring": 0.35},    # magnum: heavy boom, metal ring
	"dmr":      {"crack": 1.2, "dark": 0.40, "body": 78.0, "bodyk": 1.05, "tail": 0.70, "decay": 6.5, "ring": 0.05},  # 지정사수: hard crack, long echo
	"burst":    {"crack": 1.0, "dark": 0.50, "body": 125.0, "bodyk": 0.65, "tail": 0.20, "decay": 19.0, "ring": 0.0}, # 점사: tight 5.56
	"smg":      {"crack": 0.6, "dark": 0.62, "body": 190.0, "bodyk": 0.35, "tail": 0.09, "decay": 40.0, "ring": 0.0}, # 소형 SMG: light, quick
	"mpistol":  {"crack": 0.75, "dark": 0.66, "body": 205.0, "bodyk": 0.32, "tail": 0.09, "decay": 42.0, "ring": 0.1},# 기관 권총: snappy buzz
	"hpistol":  {"crack": 1.35, "dark": 0.30, "body": 68.0, "bodyk": 1.35, "tail": 0.62, "decay": 6.5, "ring": 0.45}, # 대구경: boom + ring
	"turret":   {"crack": 0.55, "dark": 0.55, "body": 150.0, "bodyk": 0.45, "tail": 0.08, "decay": 44.0, "ring": 0.0},  # 자동 터렛
}
## reload sequences: [time, loudness, pitch] clicks / clacks spread over the reload
const RELOAD := {
	"m4":       [[0.0, 0.7, 900.0], [0.45, 0.6, 600.0], [0.9, 1.0, 1300.0], [1.35, 0.9, 1900.0], [1.45, 0.8, 1100.0]],    # mag out, mag in, slap, charging handle
	"ak":       [[0.0, 0.8, 700.0], [0.5, 0.7, 500.0], [1.0, 1.0, 1000.0], [1.55, 1.0, 1500.0], [1.65, 0.9, 900.0]],
	"mp5":      [[0.0, 0.6, 1100.0], [0.4, 0.6, 800.0], [0.8, 0.9, 1500.0], [1.2, 1.0, 2100.0]],
	"shotgun":  [[0.2, 0.7, 600.0], [0.6, 0.7, 620.0], [1.0, 0.7, 640.0], [1.4, 0.7, 600.0], [1.8, 0.7, 620.0], [2.4, 0.9, 700.0], [2.52, 1.0, 1400.0]],   # shells in, pump
	"sniper":   [[0.0, 0.7, 1800.0], [0.15, 0.7, 900.0], [0.7, 0.6, 600.0], [1.3, 0.9, 1000.0], [1.9, 0.7, 1100.0], [2.0, 0.9, 2200.0]],               # bolt back, mag, bolt home
	"rpk":      [[0.0, 0.9, 800.0], [0.5, 0.8, 500.0], [1.2, 1.0, 700.0], [1.9, 0.8, 1200.0], [2.4, 1.0, 900.0], [2.9, 1.0, 1600.0]],                  # cover up, box, belt, cover shut, handle
	"pistol":   [[0.0, 0.6, 1400.0], [0.45, 0.8, 1000.0], [0.9, 1.0, 2000.0]],                                                                       # mag out, in, slide
	"revolver": [[0.0, 0.7, 1600.0], [0.35, 0.5, 2400.0], [0.8, 0.4, 2600.0], [1.1, 0.4, 2500.0], [1.4, 0.4, 2600.0], [1.9, 0.9, 1500.0]],         # swing out, eject, rounds, snap shut
}

func _make_gun(g: Dictionary) -> AudioStreamWAV:
	var tail: float = g["tail"]
	var n := _n(tail + 0.05); var s := PackedFloat32Array(); s.resize(n)
	var y := 0.0; var y2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var nz := randf_range(-1.0, 1.0)
		y += (nz - y) * float(g["dark"]); y2 += (y - y2) * 0.08
		var crack := nz * exp(-t * 140.0) * float(g["crack"])
		var blast := (y * 1.3 + y2 * 1.6) * exp(-t * float(g["decay"]))
		var f: float = float(g["body"]) * (1.0 - 0.35 * minf(t / 0.08, 1.0))
		var body := sin(t * TAU * f) * exp(-t * 24.0) * float(g["bodyk"])
		var ring := (sin(t * TAU * 2300.0) + 0.6 * sin(t * TAU * 3400.0)) * exp(-t * 18.0) * float(g["ring"]) * 0.4
		s[i] = clampf((crack * 0.8 + blast + body * 0.8 + ring) * 0.85, -1.0, 1.0)
	return _wav(s)

## a run of metallic clicks / clacks: each a noise tick + a short tone, decaying fast
func _make_seq(hits: Array) -> AudioStreamWAV:
	var last := 0.0
	for h in hits: last = maxf(last, float(h[0]))
	var n := _n(last + 0.12); var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE; var v := 0.0
		for h in hits:
			var dt: float = t - float(h[0])
			if dt >= 0.0 and dt < 0.09:
				v += (randf_range(-1.0, 1.0) * 0.55 + sin(dt * TAU * float(h[2])) * 0.5 + sin(dt * TAU * float(h[2]) * 0.5) * 0.3) * exp(-dt * 75.0) * float(h[1])
		s[i] = clampf(v * 0.8, -1.0, 1.0)
	return _wav(s)

func has(name: String) -> bool:
	return _bank.has(name)

func stream(name: String) -> AudioStream:
	return _bank.get(name)

# ---- synthesis helpers ----------------------------------------------------
func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var v: float = clampf(samples[i], -1.0, 1.0)
		var s := int(v * 32767.0)
		if s < 0:
			s += 65536
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	w.data = data
	return w

func _n(dur: float) -> int:
	return int(dur * RATE)

func _make_shot() -> AudioStreamWAV:
	var n := _n(0.16)
	var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * 34.0)
		var noise := randf_range(-1.0, 1.0)
		var thump := sin(t * TAU * 90.0) * exp(-t * 22.0)
		s[i] = (noise * 0.8 + thump * 0.6) * env
	return _wav(s)

func _make_hit() -> AudioStreamWAV:
	var n := _n(0.07)
	var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * 48.0)
		s[i] = sin(t * TAU * 1500.0) * env * 0.7
	return _wav(s)

func _make_hurt() -> AudioStreamWAV:
	var n := _n(0.18)
	var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * 16.0)
		var f := 320.0 - t * 500.0
		s[i] = (sin(t * TAU * f) * 0.6 + randf_range(-1.0, 1.0) * 0.4) * env
	return _wav(s)

func _make_reload() -> AudioStreamWAV:
	var n := _n(0.30)
	var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var click := 0.0
		if t < 0.03:
			click = randf_range(-1.0, 1.0) * exp(-t * 120.0)
		elif t > 0.15 and t < 0.19:
			click = randf_range(-1.0, 1.0) * exp(-(t - 0.15) * 120.0)
		s[i] = click * 0.8
	return _wav(s)

func _make_die() -> AudioStreamWAV:
	var n := _n(0.34)
	var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * 7.0)
		var f := 260.0 - t * 420.0
		s[i] = (sin(t * TAU * maxf(40.0, f)) * 0.7 + randf_range(-1.0, 1.0) * 0.3) * env
	return _wav(s)

## boss roar: a low growl - rough low-passed noise, wobbling pitch body, swelling then dying
func _make_roar() -> AudioStreamWAV:
	var n := _n(1.3)
	var s := PackedFloat32Array(); s.resize(n)
	var lp := 0.0; var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t * 6.0) * exp(-maxf(0.0, t - 0.5) * 3.2)
		var f := 70.0 + 18.0 * sin(t * TAU * 5.5) + 25.0 * exp(-t * 2.0)
		var noise := randf_range(-1.0, 1.0)
		lp = lp + (noise - lp) * 0.18; lp2 = lp2 + (lp - lp2) * 0.3
		var buzz := signf(sin(t * TAU * f)) * 0.35 + sin(t * TAU * f * 2.0) * 0.25
		s[i] = clampf((lp2 * 2.6 * (0.6 + 0.4 * sin(t * TAU * f)) + buzz * 0.5) * env, -1.0, 1.0)
	return _wav(s)

## screamer boss: a shrill wavering shriek over hiss, rising then cracking down
func _make_scream() -> AudioStreamWAV:
	var n := _n(1.4)
	var s := PackedFloat32Array(); s.resize(n)
	var ph := 0.0; var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t * 10.0) * exp(-maxf(0.0, t - 0.8) * 4.0)
		var f := 620.0 + 380.0 * minf(t * 2.0, 1.0) - 300.0 * maxf(0.0, t - 0.9) + 60.0 * sin(t * TAU * 9.0)
		ph += f / RATE
		var noise := randf_range(-1.0, 1.0); lp = lp + (noise - lp) * 0.5
		s[i] = clampf((sin(ph * TAU) * 0.45 + sin(ph * TAU * 2.01) * 0.2 + lp * 0.45) * env, -1.0, 1.0)
	return _wav(s)

func _make_ui() -> AudioStreamWAV:
	var n := _n(0.06)
	var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * 30.0)
		s[i] = sin(t * TAU * 880.0) * env * 0.5
	return _wav(s)

func _make_boom() -> AudioStreamWAV:
	# low rumble + noise crack, long decay
	var n := _n(1.1)
	var s := PackedFloat32Array(); s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := randf_range(-1.0, 1.0)
		lp = lp + (noise - lp) * 0.08              # low-passed noise = rumble
		var crack := noise * exp(-t * 30.0)
		var thump := sin(t * TAU * (55.0 - t * 25.0)) * exp(-t * 4.0)
		s[i] = clampf((lp * 2.2 + crack * 0.7 + thump * 0.9) * exp(-t * 2.6), -1.0, 1.0)
	return _wav(s)

func _make_step(v: int) -> AudioStreamWAV:      # soft scuff + low thud (two variants)
	var n := _n(0.09)
	var s := PackedFloat32Array(); s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.18 if v == 0 else 0.25)
		s[i] = (lp * 1.6 + sin(t * TAU * (70.0 + v * 15.0)) * 0.5) * exp(-t * 48.0) * 0.7
	return _wav(s)

func _make_jump() -> AudioStreamWAV:            # cloth whoosh
	var n := _n(0.18)
	var s := PackedFloat32Array(); s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.08 + t * 0.6)
		s[i] = lp * 1.8 * sin(PI * t / 0.18) * 0.6
	return _wav(s)

func _make_land() -> AudioStreamWAV:            # heavier thud
	var n := _n(0.16)
	var s := PackedFloat32Array(); s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.12)
		s[i] = (lp * 1.4 + sin(t * TAU * 55.0) * 0.9) * exp(-t * 30.0) * 0.8
	return _wav(s)

func _make_tone(f: float, dur: float, glide: float) -> AudioStreamWAV:   # electronic beep (glide: octaves over the tone)
	var n := _n(dur)
	var s := PackedFloat32Array(); s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * f * pow(2.0, glide * t / dur) / RATE
		var env := minf(1.0, t * 300.0) * minf(1.0, (dur - t) * 60.0)
		s[i] = (sin(ph) * 0.7 + sin(ph * 2.0) * 0.15) * env * 0.6
	return _wav(s)

func _make_ding() -> AudioStreamWAV:            # struck steel: inharmonic partials, long ring
	var n := _n(0.7)
	var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(TAU * 1180.0 * t) * 0.5 + sin(TAU * 2950.0 * t) * 0.3 * exp(-t * 6.0) + sin(TAU * 4410.0 * t) * 0.15 * exp(-t * 10.0)) * exp(-t * 5.0) * 0.7
	return _wav(s)

func _make_click() -> AudioStreamWAV:
	var n := _n(0.05)
	var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (randf_range(-1.0, 1.0) * 0.6 + sin(t * TAU * 3200.0) * 0.4) * exp(-t * 120.0)
	return _wav(s)

func _make_throw() -> AudioStreamWAV:
	# short airy whoosh
	var n := _n(0.22)
	var s := PackedFloat32Array(); s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp = lp + (randf_range(-1.0, 1.0) - lp) * 0.25
		var env := sin(PI * t / 0.22)
		s[i] = lp * env * 0.9
	return _wav(s)

# ---- second weapon batch -------------------------------------------------
## 마체테: thin blade slicing in - a bright scrape-y hiss, a soft wet thud, a faint steel ring
func _machete_hit() -> AudioStreamWAV:
	var n := _n(0.3); var s := PackedFloat32Array(); s.resize(n); var y := 0.0; var y2 := 0.0
	for i in n:
		var t := float(i) / RATE; var w := randf_range(-1.0, 1.0)
		y += (w - y) * 0.55; y2 += (y - y2) * 0.2
		var slice := (y - y2) * exp(-t * 22.0) * 1.2
		var thud := sin(t * TAU * (150.0 - 160.0 * t)) * exp(-t * 30.0)
		var ring := (sin(t * TAU * 3100.0) + 0.5 * sin(t * TAU * 4700.0)) * exp(-t * 14.0) * 0.12
		s[i] = tanh((slice + thud * 0.7 + ring) * 1.1)
	return _wav(s)
## 작살총: rubber bands snapping forward (low elastic thwack) + the spear hissing out + cable whizzing off the reel
func _harpoon_fire() -> AudioStreamWAV:
	var n := _n(0.6); var s := PackedFloat32Array(); s.resize(n); var y := 0.0; var y2 := 0.0
	for i in n:
		var t := float(i) / RATE; var w := randf_range(-1.0, 1.0)
		y += (w - y) * 0.3; y2 += (y - y2) * 0.1
		var thwack: float = sin(t * TAU * (110.0 * (1.0 + 0.8 * exp(-t * 40.0)))) * exp(-t * 20.0)
		var snap := w * exp(-t * 120.0)
		var air := (y - y2) * exp(-t * 9.0) * minf(1.0, t / 0.02)
		var reel: float = sin(t * TAU * (900.0 - 500.0 * t)) * (0.5 + 0.5 * sign(sin(t * TAU * 60.0))) * exp(-t * 5.0) * 0.12 * minf(1.0, t / 0.05)
		s[i] = tanh((thwack * 0.9 + snap * 0.6 + air * 1.2 + reel) * 1.0)
	return _wav(s)
## the spear punching through and biting into the wall: wet thunk, then a steel 'tchunk' and a short shaft vibration
func _harpoon_hit() -> AudioStreamWAV:
	var n := _n(0.6); var s := PackedFloat32Array(); s.resize(n); var y := 0.0
	for i in n:
		var t := float(i) / RATE
		y += (randf_range(-1.0, 1.0) - y) * 0.3
		var thunk := sin(t * TAU * (120.0 - 80.0 * t)) * exp(-t * 22.0)
		var t2 := t - 0.07
		var stick := 0.0
		if t2 > 0.0: stick = (randf_range(-1.0, 1.0) * exp(-t2 * 90.0) * 0.6 + sin(t2 * TAU * 240.0) * exp(-t2 * 25.0) * 0.6
			+ sin(t2 * TAU * 520.0) * sin(t2 * TAU * 18.0) * exp(-t2 * 6.0) * 0.18)
		s[i] = tanh((thunk + y * exp(-t * 35.0) * 0.6 + stick) * 1.1)
	return _wav(s)
## 섬광탄: a very sharp, bright bang (more crack than boom - it is a flash, not a frag)
func _flash_bang() -> AudioStreamWAV:
	var n := _n(1.0); var s := PackedFloat32Array(); s.resize(n); var y := 0.0; var y2 := 0.0
	for i in n:
		var t := float(i) / RATE; var w := randf_range(-1.0, 1.0)
		y += (w - y) * 0.5; y2 += (y - y2) * 0.05
		var crack := w * exp(-t * 28.0) * 1.4
		var body := sin(t * TAU * (95.0 - 30.0 * t)) * exp(-t * 9.0) * 0.8
		var tail := (y * 0.6 + y2 * 2.5) * exp(-t * 4.0)
		s[i] = tanh((crack + body + tail) * 1.2)
	return _wav(s)
## being flashed: everything muffled under a high whine that fades over ~2.5 s (played on top, game sound ducked)
func _flash_ring() -> AudioStreamWAV:
	var n := _n(2.8); var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.03) * pow(maxf(0.0, 1.0 - t / 2.8), 1.6)
		s[i] = (sin(t * TAU * 3700.0) * 0.5 + sin(t * TAU * 3711.0) * 0.3 + sin(t * TAU * 7400.0) * 0.05) * env * 0.45
	return _wav(s)
## 연막탄: a small pop, then pressurised smoke pouring out - a fizzing hiss that swells and slowly dies (4 s cut)
func _smoke_hiss() -> AudioStreamWAV:
	var n := _n(4.0); var s := PackedFloat32Array(); s.resize(n); var y := 0.0; var y2 := 0.0; var g := 1.0
	for i in n:
		var t := float(i) / RATE; var w := randf_range(-1.0, 1.0)
		y += (w - y) * 0.45; y2 += (y - y2) * 0.12
		if i % 400 == 0: g = randf_range(0.75, 1.0)
		var pop := sin(t * TAU * 160.0) * exp(-t * 30.0) * 0.8 + w * exp(-t * 80.0) * 0.6
		var env := minf(1.0, maxf(0.0, t - 0.08) / 0.4) * (1.0 - 0.45 * t / 4.0) * minf(1.0, (4.0 - t) / 0.4)
		s[i] = tanh(pop + (y - y2) * env * g * 0.9 + y2 * env * 0.25)
	return _wav(s)
## 자동 터렛: legs clacking open, a servo whirring up and the head panning, then a ready chirp
func _turret_deploy() -> AudioStreamWAV:
	var n := _n(1.3); var s := PackedFloat32Array(); s.resize(n); var ph := 0.0
	var clacks := [[0.0, 900.0], [0.12, 1100.0], [0.24, 1000.0], [0.36, 1400.0]]
	for i in n:
		var t := float(i) / RATE; var v := 0.0
		for c in clacks:
			var dt: float = t - float(c[0])
			if dt >= 0.0 and dt < 0.08: v += (randf_range(-1.0, 1.0) * 0.6 + sin(dt * TAU * float(c[1])) * 0.5) * exp(-dt * 70.0)
		var st := t - 0.45
		if st > 0.0 and st < 0.7:
			var f := 420.0 + 380.0 * sin(clampf(st / 0.7, 0.0, 1.0) * PI * 0.5)
			ph += f / RATE
			v += (sin(ph * TAU) * 0.35 + sign(sin(ph * TAU * 2.0)) * 0.08) * minf(1.0, st / 0.05) * minf(1.0, (0.7 - st) / 0.08)
		var bt := t - 1.18
		if bt > 0.0 and bt < 0.1: v += sin(bt * TAU * 1900.0) * 0.4 * minf(1.0, (0.1 - bt) * 60.0)
		s[i] = clampf(v * 0.8, -1.0, 1.0)
	return _wav(s)
## 클레이모어: a sharp directional blast with a hail of pellets rattling off
func _clay_boom() -> AudioStreamWAV:
	var n := _n(1.6); var s := PackedFloat32Array(); s.resize(n); var lp := 0.0; var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE; var w := randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.08; lp2 += (lp - lp2) * 0.06
		var crack := w * exp(-t * 35.0) * 1.2
		var body := sin(t * TAU * (60.0 - 20.0 * minf(t, 1.0))) * exp(-t * 4.0)
		var rumble := (lp * 1.6 + lp2 * 3.5) * exp(-t * 2.4)
		var hail := w * (1.0 if randf() < 0.03 else 0.0) * clampf((t - 0.05) / 0.05, 0.0, 1.0) * exp(-t * 4.0) * 0.8
		s[i] = tanh((crack + body + rumble + hail) * 0.95)
	return _wav(s)
