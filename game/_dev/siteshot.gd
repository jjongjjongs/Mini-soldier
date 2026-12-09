extends SceneTree
## pictures for the web page (real game). -- <kind: solo|res://Scene.tscn> <map> <frames> <out> [hud 0/1] [fp 0/1]
func _initialize() -> void:
	_run()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	var C = root.get_node("Controls")
	if OS.get_environment("TRIPO_ALL") != "": Soldier.tripo_preview = true
	if OS.get_environment("TEST_BODY") != "": Soldier.test_body = OS.get_environment("TEST_BODY")     # preview a body on everyone
	C.sel_map = a[1]; C.view_fp = a.size() > 5 and a[5] == "1"; C.wave_mode = 5
	if a[0] == "solo":
		root.get_node("Net").solo_start(3, "vet")
	else:
		C.reset(); C.set_zmode(false)
		change_scene_to_file(a[0])
	for i in int(a[2]): await process_frame
	if not (a.size() > 4 and a[4] == "1"):
		for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png(a[3])
	quit()
