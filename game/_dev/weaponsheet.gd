extends SceneTree
## 무기 전체 사진: every weapon / throwable model the game loads (assets/guns + grenade.held), named from Weapons.W / Profile
const GROUPS := [
	["PvP 주무기", ["ak", "m4", "burst", "mp5", "smg", "shotgun", "dmr", "sniper", "rpk"]],
	["PvP 보조 · 근접 · 투척", ["pistol", "mpistol", "revolver", "hpistol", "knife", "machete", "frag", "flash", "smoke"]],
	["좀비 모드 무기", ["dbarrel", "flamer", "xbow", "harpoon", "tesla", "minigun", "cryo", "glauncher", "nailgun", "medic", "axe", "chainsaw"]],
	["좀비 모드 투척 · 설치", ["molotov", "decoy", "cryonade", "shocknade", "turret", "claymore"]],
]
const TN := {"frag": "수류탄", "flash": "섬광탄", "smoke": "연막탄", "molotov": "화염병", "decoy": "미끼 폭탄", "cryonade": "냉동 수류탄",
	"shocknade": "전기 수류탄", "turret": "자동 터렛", "claymore": "클레이모어"}
const CW := 300; const CH := 210; const COLS := 6
func _initialize() -> void: _run()
func _model(id: String) -> Node3D:
	if id == "frag": return load("res://grenade.gd").mesh()
	return (load("res://assets/guns/%s.glb" % id) as PackedScene).instantiate()
func _cell(id: String, par: Node) -> void:
	var box := VBoxContainer.new(); box.custom_minimum_size = Vector2(CW, CH + 44); par.add_child(box)
	var svc := SubViewportContainer.new(); svc.custom_minimum_size = Vector2(CW, CH); svc.stretch = true; box.add_child(svc)
	var sv := SubViewport.new(); sv.own_world_3d = true; sv.size = Vector2i(CW, CH); sv.msaa_3d = Viewport.MSAA_4X; svc.add_child(sv)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.16, 0.19, 0.23)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.75, 0.8); e.ambient_light_energy = 0.9
	we.environment = e; sv.add_child(we)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 30, 0); l.light_energy = 1.2; sv.add_child(l)
	var m := _model(id); sv.add_child(m)
	var ab := AABB(); var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		ab = b if first else ab.merge(b); first = false
	var c := ab.get_center(); var sz := maxf(ab.size.x, maxf(ab.size.y, ab.size.z))
	var side := Vector3(0, 0, 1) if ab.size.x >= ab.size.z else Vector3(1, 0, 0)
	var cam := Camera3D.new(); sv.add_child(cam); cam.fov = 30
	cam.position = c + (side * 1.0 + Vector3(0, 0.25, 0) + (Vector3(0.25, 0, 0) if side.z > 0 else Vector3(0, 0, 0.25))).normalized() * sz * 1.75
	cam.look_at(c); cam.current = true
	var w: Dictionary = Weapons.W.get(id, {})
	var lb := Label.new(); lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.text = (String(w["name"]) + " · " + String(w.get("cls", ""))) if w.has("name") else String(TN.get(id, id))
	lb.add_theme_font_size_override("font_size", 20); box.add_child(lb)
func _run() -> void:
	await process_frame
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var args := OS.get_cmdline_user_args(); var gi := int(args[1])
	var groups := [GROUPS[gi]]
	var bg := ColorRect.new(); bg.color = Color(0.09, 0.1, 0.12); bg.set_anchors_preset(Control.PRESET_FULL_RECT); root.add_child(bg)
	var v := VBoxContainer.new(); v.position = Vector2(12, 8); root.add_child(v)
	for g in groups:
		var h := Label.new(); h.text = "■ %s (%d)" % [g[0], g[1].size()]; h.add_theme_font_size_override("font_size", 28)
		h.add_theme_color_override("font_color", Color(1, 0.6, 0.2)); v.add_child(h)
		var grid := GridContainer.new(); grid.columns = COLS; grid.add_theme_constant_override("h_separation", 8); v.add_child(grid)
		for id in g[1]: _cell(id, grid)
	for i in 30: await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.crop(mini(img.get_width(), int(v.size.x) + 24), mini(img.get_height(), int(v.size.y) + 16)); img.save_png(args[0])
	quit()
