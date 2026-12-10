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
	if OS.get_environment("CAM") != "":            # wide shot: a camera placed around the player ("back,up,right,ahead" in metres)
		var c := OS.get_environment("CAM").split_floats(",")
		var pl: Node3D = current_scene.get("player")
		if pl:
			var bs := pl.global_transform.basis.orthonormalized()
			var yaw_n = pl.get("_yaw_node")
			var fw := -bs.z; fw.y = 0.0; fw = fw.normalized(); var rt := fw.cross(Vector3.UP).normalized()
			if OS.get_environment("CAMYAW") != "": fw = fw.rotated(Vector3.UP, deg_to_rad(float(OS.get_environment("CAMYAW")))); rt = fw.cross(Vector3.UP).normalized()
			var cam := Camera3D.new(); current_scene.add_child(cam); cam.fov = 60.0
			cam.global_position = pl.global_position - fw * c[0] + Vector3.UP * c[1] + rt * c[2]
			cam.look_at(pl.global_position + fw * c[3] + Vector3.UP * 1.0); cam.make_current()
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png(a[3])
	quit()
