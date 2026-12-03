extends SceneTree
## 헬기 탈출 연출 demo on 「무너진 다리」 (mockup geometry): boss down -> the helicopter comes in over the river, lands on
## the deck pad, the door opens, the soldier runs aboard while zombies come down the deck, lift-off, '탈출 성공'.
## Run with --write-movie /tmp/heli/f.png --fixed-fps 30
var W: Node3D
var cam: Camera3D
var heli: Node3D
var sol: Node3D
var zs: Array = []
var banner: Label
var sub: Label
var fade: ColorRect
var t := 0.0
var step := 0
func _initialize() -> void: _run()
func B(x: float, y: float, z: float) -> Vector3: return Vector3(x, z, -y)
func _run() -> void:
	root.size = Vector2i(1280, 590)
	await process_frame
	W = Node3D.new(); root.add_child(W)
	var we := WorldEnvironment.new(); var e := Environment.new(); var sky := Sky.new(); var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("34406a"); sm.sky_horizon_color = Color("e8996a"); sm.ground_horizon_color = Color("b88060"); sm.ground_bottom_color = Color("2a2624")
	sky.sky_material = sm; e.sky = sky; e.background_mode = Environment.BG_SKY; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("a8a0b4"); e.ambient_light_energy = 0.65
	e.fog_enabled = true; e.fog_light_color = Color("d09a7a"); e.fog_density = 0.006; e.glow_enabled = true; we.environment = e; W.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-24, -115, 0); sun.light_color = Color("ffc898"); sun.light_energy = 1.1; sun.shadow_enabled = true; W.add_child(sun)
	W.add_child((load("res://assets/maps/zombie_bridge.gltf") as PackedScene).instantiate())
	cam = Camera3D.new(); cam.fov = 55; cam.current = true; W.add_child(cam)
	var S = load("res://soldier.gd")
	sol = S.new(); W.add_child(sol); sol.cosmetic = true; sol.setup(Color(0.95, 0.62, 0.24)); sol.set_weapon("m4"); sol.scale = Vector3.ONE * 0.85
	sol.position = B(-20, 2.5, 6.05); sol.rotation.y = deg_to_rad(-90)
	for k in 5:
		var z = S.new(); z.body = "zombie"; z.cheap = true; W.add_child(z); z.setup(Color(0.35, 0.55, 0.28)); z.scale = Vector3.ONE * 0.85
		z.position = B(-46 - k * 1.6, -3 + (k % 3) * 2.5, 6.05); z.rotation.y = deg_to_rad(-90); zs.append(z)
	heli = load("res://heli_escape.gd").new(); W.add_child(heli)
	heli.global_position = Vector3(160, 40, 120)
	var lay := CanvasLayer.new(); root.add_child(lay)
	fade = ColorRect.new(); fade.color = Color(0, 0, 0, 0); fade.set_anchors_preset(Control.PRESET_FULL_RECT); fade.size = Vector2(1280, 590); lay.add_child(fade)
	for i in 2:
		var l := Label.new(); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.size = Vector2(1280, 80); l.position = Vector2(0, 90 + i * 70)
		l.add_theme_font_size_override("font_size", 52 if i == 0 else 28); l.add_theme_color_override("font_color", Color(1, 0.82, 0.35) if i == 0 else Color(1, 1, 1))
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0)); l.add_theme_constant_override("outline_size", 12); lay.add_child(l)
		if i == 0: banner = l
		else: sub = l
	var drv := Node.new(); drv.set_script(load("res://_dev/helidemo_drv.gd")); drv.set_meta("demo", self); root.add_child(drv)
