extends SceneTree
## a remade bomb map: pictures of the real bomb-mode scene (HUD hidden).
## -- <map id> <spec.json> <out dir>   spec: {"W","H","shots": [[name, x,y,z, look x,y,z, fov]]} (plan metres)
var cam: Camera3D
func _initialize() -> void: _run()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var sp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1]))
	var hw := float(sp["W"]) * 0.5; var hh := float(sp["H"]) * 0.5
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = a[0]; C.team_size = 5
	change_scene_to_file(String(sp.get("scene", "res://BombMode.tscn")))
	for i in 200: await physics_frame
	var sc = current_scene
	for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	cam = Camera3D.new(); sc.add_child(cam)
	for s in sp["shots"]:
		cam.global_position = Vector3(s[1] - hw, s[3], s[2] - hh); cam.look_at(Vector3(s[4] - hw, s[6], s[5] - hh)); cam.fov = s[7]; cam.current = true
		for i in 4: await process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [a[2], s[0]])
	quit()
