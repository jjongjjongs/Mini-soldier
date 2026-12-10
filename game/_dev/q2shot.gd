extends SceneTree
## quarter remake: pictures of the real bomb-mode scene (HUD hidden).  -- <out dir>
var cam: Camera3D
func _initialize() -> void: _run()
func P(x: float, y: float, z: float) -> Vector3: return Vector3(x - 56.0, z, y - 50.0)
func _shot(path: String, from: Vector3, to: Vector3, fov := 75.0) -> void:
	cam.global_position = from; cam.look_at(to); cam.fov = fov; cam.current = true
	for i in 4: await process_frame
	root.get_texture().get_image().save_png(path)
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "quarter"; C.team_size = 5
	change_scene_to_file("res://BombMode.tscn")
	for i in 200: await physics_frame
	var sc = current_scene
	for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	cam = Camera3D.new(); sc.add_child(cam)
	var d := OS.get_cmdline_user_args()[0]
	var E := 1.6
	var L := [["01_top", P(56, 50.1, 120), P(56, 50, 0), 50.0],
		["02_att_start", P(58, 94, E), P(58, 80, E), 75.0], ["03_mid_street", P(56, 76, E), P(52, 60, E), 75.0],
		["04_square_to_apt", P(60, 50, E), P(46, 45, 3.5), 75.0], ["05_square_to_market", P(52, 50, E), P(67, 50, 3.5), 75.0],
		["06_siteA", P(17, 35, E), P(30, 20, 1.5), 75.0], ["07_siteA_from_apt_window", P(35.2, 34, 5.0), P(22, 27, 0.5), 80.0],
		["08_apt_1F", P(42.5, 33.5, E), P(38, 44, 1.2), 85.0], ["09_apt_2F", P(42.5, 48.5, 3.4 + E), P(39, 36, 4.5), 85.0],
		["10_apt_low_window_outside", P(41, 58, E), P(38.5, 53.5, 1.4), 75.0],
		["11_market_hall", P(69.5, 62.5, E), P(84, 54, 3.0), 85.0], ["12_market_gallery", P(68, 47.5, 3.4 + E), P(86, 53, 3.6), 85.0],
		["13_siteB_from_market_window", P(83, 39.2, 5.0), P(90, 28, 0.5), 80.0], ["14_siteB", P(100, 36, E), P(84, 22, 1.5), 75.0],
		["15_market_low_window_outside", P(95.5, 56, E), P(91.5, 54, 1.4), 75.0],
		["16_well_yard", P(54, 34, E), P(50, 24, 3.0), 80.0], ["17_watch_2F", P(47.5, 22.5, 3.4 + E), P(56, 16, 4.5), 85.0],
		["18_underpass", P(48, 37.5, -3 + E), P(72, 37.5, -1.8), 80.0], ["19_underpass_pit", P(61.5, 27, E), P(61.5, 36, -2.5), 80.0],
		["20_top_mid", P(62, 12, E), P(62, 38, E), 75.0], ["21_bent_lane", P(67, 19, E), P(76, 20, E), 80.0],
		["22_A_long", P(7, 86, E), P(7, 66, E), 75.0], ["23_B_long", P(105, 86, E), P(105, 68, E), 75.0]]
	for s in L: await _shot("%s/%s.png" % [d, s[0]], s[1], s[2], s[3])
	quit()
