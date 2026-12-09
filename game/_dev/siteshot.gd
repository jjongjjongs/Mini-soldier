extends SceneTree
## a clean picture for the web page: survival, third person, AI squad, no HUD.  -- <map> <frames> <out>
func _initialize() -> void:
	_run()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	var C = root.get_node("Controls")
	C.sel_map = a[0]; C.view_fp = false; C.wave_mode = 5
	root.get_node("Net").solo_start(3, "vet")
	for i in int(a[1]): await process_frame
	for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png(a[2])
	quit()
