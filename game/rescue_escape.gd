class_name RescueEscape
extends Node
## 좀비 모드 클리어 연출: after the last wave of a 5/10/15-wave survival the game fades into a scene of its own - a dusk
## sky with clouds and the rescue helicopter, nothing of the map, so it fits every map. The helicopter comes in from
## the upper left, flares into a hover and unrolls its rope ladder down out of the frame; a moment later (the player
## has grabbed on) it flies off to the right and climbs, the player's own character rising into view on the ladder.
## Then the result. The scene lives in a SubViewport with its own world; the map's 3D is switched off meanwhile.

static var active := false

var main: Node3D
var player: PlayerBody
var heli: HeliEscape
var rider: Soldier
var _t := 0.0
var _phase := "out"
var _hidden: Array = []
var _layer: CanvasLayer
var _view: SubViewport
var _box: SubViewportContainer
var _sky_cam: Camera3D
var _title: Label
var _sub: Label
var _fade: ColorRect
var _bars: Array[ColorRect] = []
var _clouds: Array[Sprite3D] = []
const HOVER := Vector3(0, 5.0, -22.0)
const FROM := Vector3(-58, 22.0, -30.0)
const LEN := 15.5
const AIM := Vector3(2.5, 5.0, -22.0)

static func start(m: Node3D, p: PlayerBody, _c: Camera3D = null) -> RescueEscape:
	var e := RescueEscape.new(); e.main = m; e.player = p
	m.add_child(e); return e

func _ready() -> void:
	active = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	player.set_physics_process(false); player.set_process(false); player.velocity = Vector3.ZERO
	Controls.move = Vector2.ZERO; Controls.fire_held = false
	for n in main.get_tree().root.find_children("*", "CanvasLayer", true, false):
		if (n as CanvasLayer).visible: (n as CanvasLayer).visible = false; _hidden.append(n)
	_ui()

# ------------------------------------------------------------------ the sky scene
func _build_sky() -> void:
	_box = SubViewportContainer.new(); _box.stretch = true; _box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_box); _layer.move_child(_box, 0)
	_view = SubViewport.new(); _view.own_world_3d = true; _view.audio_listener_enable_3d = true
	_view.msaa_3d = Viewport.MSAA_2X
	_box.add_child(_view)
	var w := Node3D.new(); _view.add_child(w)
	# dusk sky: deep violet overhead, orange to rose at the horizon, the sun low on the right
	var env := Environment.new(); env.background_mode = Environment.BG_SKY
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("2b2a5c"); sm.sky_horizon_color = Color("f08a4b"); sm.sky_curve = 0.12
	sm.ground_bottom_color = Color("c0604a"); sm.ground_horizon_color = Color("f08a4b"); sm.ground_curve = 0.05
	sm.sun_angle_max = 18.0; sm.sun_curve = 0.08
	var sky := Sky.new(); sky.sky_material = sm; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.glow_enabled = true; env.glow_intensity = 0.6
	var we := WorldEnvironment.new(); we.environment = env; w.add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_color = Color("ffb070"); sun.light_energy = 1.6
	sun.rotation_degrees = Vector3(-7, 160, 0); w.add_child(sun)                      # low, ahead-right: rim light
	var fill := DirectionalLight3D.new(); fill.light_color = Color("ffc9a0"); fill.light_energy = 0.7
	fill.rotation_degrees = Vector3(-25, -20, 0); w.add_child(fill)                    # from behind the camera
	_sky_cam = Camera3D.new(); _sky_cam.fov = 50.0; _sky_cam.current = true; w.add_child(_sky_cam)
	_sky_cam.look_at_from_position(Vector3.ZERO, AIM, Vector3.UP)
	_cloud_field(w)
	heli = HeliEscape.new(); w.add_child(heli)
	heli.global_position = FROM; heli.rotation = Vector3(0, -PI / 2, 0)               # nose to the right (+X)
	# the player's own character, waiting on the end of the ladder below the frame
	rider = Soldier.new(); w.add_child(rider); rider.scale = Vector3.ONE * Soldier.WORLD
	rider.cosmetic = true
	rider.body = Profile.equipped("body").substr(5); rider.gear = Profile.equipped("gear").substr(5); rider.skin = Profile.skin_mats(Profile.equipped("skin"))
	rider.fx_preview = false
	rider.setup(Profile.suit_color(), Profile.kit_color())
	rider.set_hang(true); rider.visible = false

func _cloud_field(w: Node3D) -> void:
	var tex := _cloud_tex()
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	for i in 16:
		var c := Sprite3D.new(); c.texture = tex; c.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		c.shaded = false; c.transparent = true
		var far := rng.randf_range(70.0, 170.0)
		c.position = Vector3(rng.randf_range(-1.1, 1.1) * far, rng.randf_range(-0.35, 0.25) * far, -far)
		c.pixel_size = far * rng.randf_range(0.0009, 0.0016)
		var warm := rng.randf_range(0.0, 1.0)
		c.modulate = Color(1.0, lerpf(0.62, 0.8, warm), lerpf(0.55, 0.72, warm), rng.randf_range(0.55, 0.9))
		c.flip_h = rng.randf() < 0.5
		w.add_child(c); _clouds.append(c)

static var _ctex: ImageTexture
static func _cloud_tex() -> ImageTexture:
	if _ctex: return _ctex
	var n := FastNoiseLite.new(); n.frequency = 0.012; n.fractal_octaves = 4; n.seed = 3
	var W := 256; var H := 128
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		for x in W:
			var dx := (float(x) / W - 0.5) * 2.0; var dy := (float(y) / H - 0.55) * 2.6
			var r := 1.0 - (dx * dx + dy * dy)
			var v := clampf(r * 1.3 + n.get_noise_2d(x, y) * 0.9, 0.0, 1.0)
			var shade := lerpf(0.82, 1.0, clampf(1.0 - float(y) / H, 0.0, 1.0))
			img.set_pixel(x, y, Color(shade, shade, shade, smoothstep(0.15, 0.7, v)))
	_ctex = ImageTexture.create_from_image(img); return _ctex

# ------------------------------------------------------------------ timeline
func _process(dt: float) -> void:
	if _phase == "done": return
	_t += dt
	_bars_in(dt)
	match _phase:
		"out":                # the map fades to black
			_fade.color.a = minf(1.0, _t / 0.5)
			if _t >= 0.55:
				_build_sky(); main.get_viewport().disable_3d = true; _go("in")
		"in":                 # fly in from the upper left, flare into the hover
			_fade.color.a = maxf(0.0, 1.0 - _t / 0.6)
			var u := clampf(_t / 5.0, 0.0, 1.0)
			var e := 1.0 - pow(1.0 - u, 3.0)
			heli.global_position = FROM.lerp(HOVER, e)
			var pitch := -lerpf(0.18, 0.0, u) if u < 0.7 else sin((u - 0.7) / 0.3 * PI) * 0.16
			_attitude(pitch, sin(u * PI) * 0.1)
			if _t > 0.4 and _t < 1.4: _banner("생존 성공!", "구조 헬기가 도착합니다", (_t - 0.4) / 0.5)
			elif _t >= 1.4: _banner("", "", 1.0 - (_t - 1.4))
			if u >= 1.0: _go("ladder")
		"ladder":             # hover; the ladder unrolls down out of the frame
			_bob()
			heli.ladder_len = LEN * ease(clampf(_t / 1.5, 0.0, 1.0), 0.4)
			if _t > 1.6: rider.visible = true; _go("wait")
		"wait":               # a moment on the hover - the player grabs on below (the ladder jerks once)
			_bob()
			heli.ladder_len = LEN
			if _t > 0.35 and _t < 0.5: heli.kick_ladder(0.05)
			_ride()
			if _t > 1.3: _go("away")
		"away":               # off to the right and up, the player rising into view on the ladder
			var a := _t
			heli.global_position = HOVER + Vector3(0.5 * 3.4 * a * a, 1.0 * a + 0.2 * a * a, -a * 0.8)
			_attitude(-minf(0.26, a * 0.2), 0.0)
			_ride()
			if a > 2.6 and a < 3.1: _banner("탈출 성공", _stats(), (a - 2.6) / 0.5)
			if a > 5.6: _fade.color.a = minf(1.0, (a - 5.6) / 1.0); _banner("", "", 1.0 - _fade.color.a)
			if a > 6.8: _finish(); return
	for c in _clouds: c.position.x -= dt * 0.6          # a slow drift
	if _sky_cam and is_instance_valid(heli):
		# the camera eases after the helicopter once it leaves
		var k := minf(1.0, _t / 2.5) * 0.75 if _phase == "away" else 0.0
		_sky_cam.look_at(AIM.lerp(heli.global_position + Vector3(0, -7, 0), k), Vector3.UP)

func _go(p: String) -> void:
	_phase = p; _t = 0.0

## nose to the right (+X); pitch > 0 = nose up, roll about the line of flight
func _attitude(pitch: float, roll: float) -> void:
	heli.rotation = Vector3(0, -PI / 2, 0)
	heli.rotate_object_local(Vector3.RIGHT, pitch)
	heli.rotate_object_local(Vector3.BACK, roll)

func _bob() -> void:
	var s := Time.get_ticks_msec() * 0.001
	heli.global_position = HOVER + Vector3(sin(s * 1.7) * 0.15, sin(s * 2.3) * 0.2, 0)
	_attitude(0.0, sin(s * 1.1) * 0.03)

func _ride() -> void:
	rider.global_transform = heli.rung_xform(LEN - 0.6).scaled_local(Vector3.ONE * Soldier.WORLD)

# ------------------------------------------------------------------ UI
func _ui() -> void:
	_layer = CanvasLayer.new(); _layer.layer = 60; add_child(_layer)
	var vs := get_viewport().get_visible_rect().size
	for top in [true, false]:
		var b := ColorRect.new(); b.color = Color.BLACK; b.size = Vector2(vs.x, 0); b.position = Vector2(0, 0 if top else vs.y)
		b.set_meta("top", top); _layer.add_child(b); _bars.append(b)
	_title = Label.new(); _title.add_theme_font_size_override("font_size", 64); _title.add_theme_color_override("font_color", Color("ffd25a"))
	_title.add_theme_constant_override("outline_size", 10); _title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; _title.size = Vector2(vs.x, 80); _title.position = Vector2(vs.x * 0.06, vs.y * 0.6)
	_layer.add_child(_title)
	_sub = Label.new(); _sub.add_theme_font_size_override("font_size", 30); _sub.add_theme_constant_override("outline_size", 8)
	_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; _sub.size = Vector2(vs.x, 40); _sub.position = Vector2(vs.x * 0.06 + 4, vs.y * 0.6 + 84)
	_layer.add_child(_sub)
	_banner("", "", 0.0)
	var skip := Button.new(); skip.text = "건너뛰기 ▶"; skip.add_theme_font_size_override("font_size", 26)
	skip.position = Vector2(vs.x - 220, vs.y * 0.09 + 8); skip.size = Vector2(190, 58); skip.flat = true
	skip.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	skip.pressed.connect(_finish); _layer.add_child(skip)
	_fade = ColorRect.new(); _fade.color = Color(0, 0, 0, 0); _fade.size = vs; _fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)

func _bars_in(dt: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	for b in _bars:
		var h := move_toward(b.size.y, vs.y * 0.09, dt * vs.y * 0.2)
		b.size = Vector2(vs.x, h)
		if not b.get_meta("top"): b.position.y = vs.y - h

func _banner(t: String, s: String, a: float) -> void:
	if t != "": _title.text = t; _sub.text = s
	_title.modulate.a = clampf(a, 0.0, 1.0); _sub.modulate.a = clampf(a, 0.0, 1.0)

func _stats() -> String:
	return Lang.t("%d 웨이브 클리어 · 처치 %d · ◆ %d") % [Controls.wave_total, Controls.kills, Controls.points]

func _finish() -> void:
	if _phase == "done": return
	_phase = "done"
	active = false
	main.get_viewport().disable_3d = false
	for n in _hidden:
		if is_instance_valid(n): (n as CanvasLayer).visible = true
	_layer.queue_free()
	Controls.end_run(true)
