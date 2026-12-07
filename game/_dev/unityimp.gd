extends SceneTree
## 유니티 에셋 불러오기, the real way: 제작 hub › 모델 불러오기 -> list (a loose .fbx + a .unitypackage)
## -> 패키지 열기 -> the model inside -> set up (Unity materials: remapped bark, URP cut-out leaves (.tga), rock by name)
## -> add -> map editor 내 모델 -> a match. MS_IMPORT_DIR = test files, MS_MODEL_DIR = a fresh models folder
func _initialize() -> void: _run()
func shot(n: String) -> void: root.get_viewport().get_texture().get_image().save_png("/tmp/uimp_%s.png" % n)
func _mats(n: Node) -> String:
	var out := []
	for mi in ModelLib.meshes(n):
		var m: Mesh = mi.mesh
		for s in m.get_surface_count():
			var mt = m.surface_get_material(s)
			var tx = mt.albedo_texture if mt is BaseMaterial3D else null
			out.append("%s/%s tex=%s%s" % [mi.name, mt.resource_name if mt else "-", ("%dx%d" % [tx.get_width(), tx.get_height()]) if tx else "none",
				" cutout" if mt is BaseMaterial3D and mt.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else ""])
	return ", ".join(out)
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var hub := WorkshopScreen.new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("model", "")
	for i in 10: await process_frame
	var scr: ModelImportScreen = hub.get_child(hub.get_child_count() - 1)
	for f in ModelLib.scan(): print("FILE %s | %s | %s" % [f["name"], f["status"], f["note"]])
	await process_frame
	shot("list")
	var pkg: Dictionary = ModelLib.scan().filter(func(f): return f["ext"] == "unitypackage")[0]
	var t0 := Time.get_ticks_msec()
	await scr._unpack(String(pkg["path"]))
	print("UNPACK %d ms" % (Time.get_ticks_msec() - t0))
	for i in 4: await process_frame
	for f in ModelLib.scan(): print("FILE %s | %s | %s" % [f["name"], f["status"], f["note"]])
	shot("list2")
	var by := {}
	for f in ModelLib.scan(): by[f["name"]] = f
	# loose fbx
	await scr._open(by["LooseOak.fbx"])
	for i in 6: await process_frame
	print("LOOSE FBX tris %d size %s | %s" % [scr._res["tris"], ModelLib.aabb(scr._res["node"]).size, _mats(scr._res["node"])])
	shot("loose")
	scr._list()
	# from the package
	await scr._open(by["NaturePack › Oak.fbx"])
	for i in 8: await process_frame
	print("PKG FBX tris %d size %s | %s" % [scr._res["tris"], ModelLib.aabb(scr._res["node"]).size, _mats(scr._res["node"])])
	shot("setup")
	await scr._add()
	for i in 4: await process_frame
	for it in Workshop.items("model"): print("MODEL %s %s" % [it["name"], it["data"]["mid"]])
	scr.queue_free(); hub.queue_free()
	# the kept .glb, as the game loads it, placed in a map and played
	var mids := MapKit.ids("내 모델")
	var objs := [[mids[0], 0.0, 0.0, -6.0, 0.0, 1.0, "", MapKit.default_mode(mids[0])], [mids[0], 5.0, 0.0, -9.0, 40.0, 1.0, "", MapKit.default_mode(mids[0])],
		["sp_ffa", 0, 0, 6, 0, 1.0, "", 0], ["sp_ffa", 0, 0, -16, 0, 1.0, "", 0]]
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"size": 40, "w": 40, "h": 40, "theme": "city", "objs": objs}; me._rebuild(); me._name.text = "유니티 에셋 시험"
	me._cat = "내 모델"; me._catalog()
	me._view("3d"); me._target = Vector3(0, 1, -6); me._dist = 14.0; me._place_cam()
	for i in 12: await process_frame
	shot("editor")
	var id := me._save()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var pl = current_scene.player
	pl.global_position = Vector3(1.5, 0.1, 2); pl.face(Vector3(0, 1.4, -6))
	for i in 40: await process_frame
	var sp: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 1.0, 0), Vector3(0, 1.0, -12)))
	print("RAY into the tree: ", ("hit at %s" % h["position"]) if h else "clear")
	shot("match")
	quit()
