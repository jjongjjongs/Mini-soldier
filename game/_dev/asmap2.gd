extends SceneTree
## 맵으로 쓰기 with a map authored around its middle (ground at -6 m) and a basement under the ground (lowest floor,
## -7.6 m): the lowest floor must sit on the game floor, nothing buried, the basement walkable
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
	var f: Dictionary = {}
	for x in ModelLib.scan(): if x["name"] == "sunken_town.glb": f = x
	await scr._open(f)
	await scr._as_map()
	for i in 20: await process_frame
	var me: MapEditor = null
	for c in hub.get_children(): if c is MapEditor: me = c
	var o0: Array = me._d["objs"][0]
	var inf := MapKit.info(String(o0[0]))
	print("MODEL placed y %.2f  lowest point at y %.2f  map %s" % [float(o0[2]), float(o0[2]) + float(inf["ymin"]), MapGround.dims(me._d)])
	for o in me._d["objs"].slice(1): print("MARK %s y %.2f" % [o[0], float(o[2])])
	print("SURFACE basement floor %.2f | town ground %.2f | 3-storey roof %.2f" % [me._top_at(-6 + float(o0[1]), 6 + float(o0[3])), me._top_at(0 + float(o0[1]), 20 + float(o0[3])), me._top_at(-18 + float(o0[1]), -14 + float(o0[3]))])
	var id := me._save()
	hub.queue_free()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var pl = current_scene.player
	pl.global_position = Vector3(-6 + float(o0[1]), 0.4, 6 + float(o0[3])); pl.velocity = Vector3.ZERO
	for i in 90: await physics_frame
	print("PLAYER in the basement stands at y %.2f (floor %s)" % [pl.global_position.y, pl.is_on_floor()])
	pl.global_position = Vector3(0 + float(o0[1]), 5.0, 20 + float(o0[3])); pl.velocity = Vector3.ZERO
	for i in 90: await physics_frame
	print("PLAYER on the town ground stands at y %.2f" % pl.global_position.y)
	quit()
