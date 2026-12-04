extends SceneTree
## 시안 (preview only): sounds for the proposed new weapons, made with the game's own synth (Sfx) plus a few
## new generators here. Saves parts to /tmp/wsnd/<name>.wav; tools compose the previews from them.
## Nothing here is in the game's sound bank yet.
const RATE := 22050
var S
func _initialize() -> void:
	await process_frame
	S = root.get_node("Sfx")
	DirAccess.make_dir_recursive_absolute("/tmp/wsnd")
	var GUN := {
		"dmr":     {"crack": 1.2, "dark": 0.40, "body": 78.0, "bodyk": 1.05, "tail": 0.70, "decay": 6.5, "ring": 0.05},   # 지정사수: hard crack, long echo
		"burst":   {"crack": 1.0, "dark": 0.50, "body": 125.0, "bodyk": 0.65, "tail": 0.20, "decay": 19.0, "ring": 0.0}, # 점사: tight 5.56
		"smg":     {"crack": 0.6, "dark": 0.62, "body": 190.0, "bodyk": 0.35, "tail": 0.09, "decay": 40.0, "ring": 0.0}, # 소형 SMG: light, quick
		"mpistol": {"crack": 0.75, "dark": 0.66, "body": 205.0, "bodyk": 0.32, "tail": 0.09, "decay": 42.0, "ring": 0.1},# 기관 권총: snappy buzz
		"hpistol": {"crack": 1.35, "dark": 0.30, "body": 68.0, "bodyk": 1.35, "tail": 0.62, "decay": 6.5, "ring": 0.45}, # 대구경: boom + ring
		"turret":  {"crack": 0.55, "dark": 0.55, "body": 150.0, "bodyk": 0.45, "tail": 0.08, "decay": 44.0, "ring": 0.0},
	}
	for id in GUN: _save("shot_" + id, S._make_gun(GUN[id]))
	var REL := {
		"dmr":     [[0.0, 0.7, 1000.0], [0.5, 0.6, 650.0], [1.0, 1.0, 1300.0], [1.55, 0.8, 1800.0], [1.65, 0.9, 1100.0]],
		"burst":   [[0.0, 0.7, 950.0], [0.45, 0.6, 620.0], [0.85, 1.0, 1350.0], [1.25, 0.9, 2000.0]],
		"smg":     [[0.0, 0.6, 1200.0], [0.35, 0.6, 850.0], [0.7, 0.9, 1600.0], [1.05, 1.0, 2200.0]],
		"mpistol": [[0.0, 0.6, 1500.0], [0.4, 0.8, 1050.0], [0.8, 1.0, 2100.0]],
		"hpistol": [[0.0, 0.8, 1100.0], [0.5, 0.9, 800.0], [1.0, 1.0, 1500.0], [1.12, 0.8, 900.0]],
		"harpoon": [[0.0, 0.6, 700.0], [0.12, 0.5, 720.0], [0.24, 0.5, 700.0], [0.36, 0.5, 730.0], [0.48, 0.5, 700.0], [0.6, 0.5, 720.0], [1.1, 1.0, 1200.0]],  # reel ratchet, band cocked
	}
	for id in REL: _save("rel_" + id, S._make_seq(REL[id]))
	_save("burst_sel", S._make_seq([[0.0, 0.5, 2400.0], [0.06, 0.4, 1800.0]]))
	_save("machete_swing", S._make_whoosh(0.2, 0.5))        # lighter, quicker than the axe's
	_save("bat_swing", S._make_whoosh(0.32, 0.6))
	_save("axe_swing", S.stream("axe_swing")); _save("axe_hit", S.stream("axe_hit"))
	_save("machete_hit", _machete_hit())
	_save("bat_hit", _bat_hit())
	_save("harpoon_fire", _harpoon_fire())
	_save("harpoon_hit", _harpoon_hit())
	_save("pin", S._make_seq([[0.0, 0.6, 2600.0], [0.08, 0.5, 1700.0]]))   # pin out + spoon off
	_save("throw", S.stream("throw"))
	_save("clink", S._make_seq([[0.0, 0.6, 1900.0], [0.18, 0.35, 2100.0], [0.3, 0.2, 2000.0]]))   # canister bouncing
	_save("flash_bang", _flash_bang())
	_save("flash_ring", _flash_ring())
	_save("smoke_hiss", _smoke_hiss())
	_save("turret_deploy", _turret_deploy())
	_save("turret_beep", S._make_tone(1650.0, 0.09, 0.4))
	_save("turret_end", S._make_tone(900.0, 0.4, -0.8))
	_save("clay_plant", S._make_seq([[0.0, 0.7, 900.0], [0.15, 0.6, 1300.0], [0.32, 0.9, 2400.0]]))
	_save("clay_arm", S._make_tone(2400.0, 0.06, 0.0))
	_save("clay_boom", _clay_boom())
	quit()
func _save(n: String, w: AudioStreamWAV) -> void: w.save_to_wav("/tmp/wsnd/%s.wav" % n)
func _n(d: float) -> int: return int(d * RATE)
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
	return S._wav(s)
## 야구방망이: hollow wooden 'tok' (two partials of a struck log) + a meaty low thud + nails' tiny clink
func _bat_hit() -> AudioStreamWAV:
	var n := _n(0.35); var s := PackedFloat32Array(); s.resize(n); var y := 0.0
	for i in n:
		var t := float(i) / RATE
		y += (randf_range(-1.0, 1.0) - y) * 0.35
		var tok := (sin(t * TAU * 410.0) * 0.8 + sin(t * TAU * 1150.0) * 0.35) * exp(-t * 34.0)
		var thud := sin(t * TAU * (88.0 - 60.0 * t)) * exp(-t * 16.0)
		var clink := sin(t * TAU * 3600.0) * exp(-t * 40.0) * 0.08
		s[i] = tanh((tok + thud * 1.0 + y * exp(-t * 50.0) * 0.5 + clink) * 1.1)
	return S._wav(s)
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
	return S._wav(s)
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
	return S._wav(s)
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
	return S._wav(s)
## being flashed: everything muffled under a high whine that fades over ~2.5 s (played on top, game sound ducked)
func _flash_ring() -> AudioStreamWAV:
	var n := _n(2.8); var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.03) * pow(maxf(0.0, 1.0 - t / 2.8), 1.6)
		s[i] = (sin(t * TAU * 3700.0) * 0.5 + sin(t * TAU * 3711.0) * 0.3 + sin(t * TAU * 7400.0) * 0.05) * env * 0.45
	return S._wav(s)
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
	return S._wav(s)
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
	return S._wav(s)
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
	return S._wav(s)
