extends SceneTree
## 모델 불러오기 screen with a map that has doors: the 문 N개 (통과 / 막기) row, at the maker's 높이 19 m
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var hub := WorkshopScreen.new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("model", "")
	for i in 10: await process_frame
	var scr: ModelImportScreen = hub.get_child(hub.get_child_count() - 1)
	await scr._open(ModelLib.scan()[0])
	scr._set["height"] = 19.0; scr._set["clip"] = "off"; scr._apply(); scr._panel(); scr._frame()
	print("DOORS ", ModelLib.doors(scr._res["node"]), " set ", scr._set)
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTDIR").path_join("doorrow.png"))
	quit()
