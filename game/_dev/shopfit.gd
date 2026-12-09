extends SceneTree
## shop preview: zombie weapons fit in the panel, description only on zombie items (real Menu -> shop path)
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 40: await process_frame
	var shop = load("res://shop_screen.gd").new(); current_scene.add_child(shop)
	for i in 10: await process_frame
	var shots := [["zweapon", "zw_nailgun"], ["zweapon", "zw_minigun"], ["zweapon", "zw_chainsaw"], ["zweapon", "zw_harpoon"], ["zweapon", "zw_flamer"], ["ztoss", ""], ["skin", ""], ["killfx", ""], ["bomb", ""], ["finish", ""]]
	for s in shots:
		var cat: String = s[0]
		shop._cat = cat
		var sel: String = s[1]
		if sel == "": sel = String(Profile.items(cat)[0]["id"])
		shop._sel = sel; shop._refresh()
		for i in 20: await process_frame
		print("SHOT ", cat, " ", sel, " lbl=", shop._zw_lbl.visible if shop._zw_lbl else false)
		root.get_viewport().get_texture().get_image().save_png("/tmp/shopfit_%s_%s.png" % [cat, sel])
	quit()
