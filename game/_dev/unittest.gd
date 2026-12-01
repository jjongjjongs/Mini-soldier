extends SceneTree
## 모델 불러오기 keeps the file's size (no auto shrinking): a tall map stays tall; a centimetre file gets ÷100 by hand
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var scr := ModelImportScreen.new(); current_scene.add_child(scr)
	for i in 6: await process_frame
	var by := {}
	for f in ModelLib.scan(): by[f["name"]] = f
	for n in ["harbor_town.glb", "my_house.zip", "tall_tower.glb"]:
		if not by.has(n): continue
		await scr._open(by[n])
		var sz: Vector3 = (scr._pivot.transform * ModelLib.aabb(scr._res["node"])).size
		print("OPEN %s -> %.1f x %.1f x %.1f m (unit %s)" % [n, sz.x, sz.y, sz.z, scr._set["unit"]])
		if n == "my_house.zip":
			scr._set["unit"] = 0.01; scr._set["height"] = 0.0; scr._apply(); scr._panel(); scr._frame()
			sz = (scr._pivot.transform * ModelLib.aabb(scr._res["node"])).size
			print("  ÷100 -> %.2f m" % sz.y)
			for i in 6: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/unit_house.png")
		scr._list()
	quit()
