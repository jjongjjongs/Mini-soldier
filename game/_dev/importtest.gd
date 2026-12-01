extends SceneTree
## 모델 불러오기, the real way: 제작 hub › 새로 만들기 › 모델 불러오기 -> the file list (glb / zip of gltf / heavy glb /
## usdz / zip without a model) -> set up and add three -> map editor '내 모델' -> place -> 점검 -> a match (collision)
## MS_IMPORT_DIR = the test files, MS_MODEL_DIR = a fresh models folder
func _initialize() -> void: _run()
func shot(n: String) -> void: root.get_viewport().get_texture().get_image().save_png("/tmp/imp_%s.png" % n)
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var hub := WorkshopScreen.new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("model", "")
	for i in 10: await process_frame
	var scr: ModelImportScreen = hub.get_child(hub.get_child_count() - 1)
	var files := ModelLib.scan()
	for f in files: print("FILE %s %s %d %s" % [f["name"], f["status"], f["bytes"], f["note"]])
	shot("list")
	var by := {}
	for f in files: by[f["name"]] = f
	# 1. the tractor (a plain glb), as is
	await scr._open(by["tractor_green.glb"])
	for i in 8: await process_frame
	shot("setup")
	print("TRACTOR tris %d size %s" % [scr._res["tris"], (scr._pivot.transform * ModelLib.aabb(scr._res["node"])).size])
	await scr._add()
	for i in 4: await process_frame
	# 2. zip of a .gltf + .bin + texture, authored in centimetres -> 3 m, exact-shape collision
	await scr._open(by["my_house.zip"])
	print("HOUSE raw %s start height %.1f" % [ModelLib.aabb(scr._res["node"]).size, float(scr._set["height"])])
	scr._set["height"] = 3.0; scr._set["col"] = "shape"; scr._apply(); scr._panel()
	for i in 4: await process_frame
	shot("house")
	await scr._add()
	# 3. heavy glb: lighten
	await scr._open(by["statue_scan.glb"])
	var t0: int = scr._res["tris"]
	await scr._toggle_light()
	print("STATUE tris %d -> %d (lighten)" % [t0, int(scr._res["tris"])])
	scr._set["height"] = 2.4; scr._apply(); scr._panel()
	await scr._add()
	# 4. the ones that cannot load
	var u := ModelLib.load_source(String(by["chair.usdz"]["path"])); var z := ModelLib.load_source(String(by["textures_only.zip"]["path"]))
	print("USDZ -> ", u.get("err"), " | ZIP no model -> ", z.get("err"))
	var models := Workshop.items("model")
	for it in models: print("MODEL %s %s | %s" % [it["name"], it["data"]["mid"], WorkshopScreen.describe(it)])
	scr.queue_free(); hub._kind = "model"; hub._refresh()
	for i in 6: await process_frame
	shot("hub")
	hub.queue_free()
	# editor: 내 모델 category, place them
	var mids := MapKit.ids("내 모델")
	var objs := []
	var pos := [Vector3(0, 0, -8), Vector3(8, 0, 0), Vector3(-8, 0, 0), Vector3(0, 0, 14), Vector3(14, 0, 14)]
	for i in mini(mids.size(), pos.size()): objs.append([mids[i], pos[i].x, 0.0, pos[i].z, 0.0, 1.0, "", MapKit.default_mode(mids[i])])
	objs.append(["sp_ffa", 0, 0, 6, 0, 1.0, "", 0]); objs.append(["sp_ffa", 0, 0, -16, 0, 1.0, "", 0])
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"size": 40, "w": 40, "h": 40, "theme": "city", "objs": objs}; me._rebuild(); me._name.text = "내 모델 시험"
	me._cat = "내 모델"; me._catalog()
	me._view("3d"); me._target = Vector3(0, 0, -2); me._dist = 26.0; me._place_cam()
	for i in 12: await process_frame
	shot("editor")
	print("CHECK ", me.check())
	var id := me._save()
	print("MAP carries models ", (Workshop.get_item(id)["data"] as Dictionary).get("models", {}).keys())
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var pl = current_scene.player
	var sp: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	for t in [["tractor (box)", Vector3(0, 1.0, -2), Vector3(0, 1.0, -14)], ["house (shape)", Vector3(14, 1.0, 0), Vector3(2, 1.0, 0)], ["statue (box)", Vector3(-14, 1.0, 0), Vector3(-2, 1.0, 0)]]:
		var q := PhysicsRayQueryParameters3D.create(t[1], t[2])
		var h: Dictionary = sp.intersect_ray(q)
		print("RAY %s: %s" % [t[0], ("hit at %s" % h["position"]) if h else "clear"])
	pl.global_position = Vector3(2, 0.1, 6); pl.face(Vector3(0, 1.4, -8))
	for i in 40: await process_frame
	shot("match")
	# a share-code map on a phone without the files: grey boxes of the same size
	var mid0: String = mids[0]
	ModelLib.map_meta = {"um_missing00000": MapKit.info(mid0)}
	var gb := MapKit.make(["um_missing00000", 0, 0, 0, 0, 1.0, "", 1])
	print("MISSING -> ", gb.find_children("Col_missing", "", true, false).size(), " grey box, size ", MapKit.info("um_missing00000").get("size"))
	quit()
