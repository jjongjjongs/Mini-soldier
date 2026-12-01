extends SceneTree
## 2-storey building, 맵으로 쓰기 -> 스폰·폭탄 구역 정하기: the floors found; a tap from above with "모든 층" lands on the
## roof, with "1층" on the 1st floor (through roof + slab); a deathmatch then respawns only on the placed floor
func _initialize() -> void: _run()
func shot(n: String) -> void: root.get_viewport().get_texture().get_image().save_png("/tmp/fp_%s.png" % n)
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
	for x in ModelLib.scan(): if x["name"] == "two_storey.glb": f = x
	await scr._open(f)
	await scr._as_map()
	for i in 20: await process_frame
	var me: MapEditor = null
	for c in hub.get_children(): if c is MapEditor: me = c
	me._floors = me._find_floors()
	print("FLOORS ", me._floors)
	var o0: Array = me._d["objs"][0]
	var ox := float(o0[1]); var oz := float(o0[3])
	me._view("3d"); me._target = Vector3(ox, 0, oz); me._dist = 40.0; me._yaw = 0.5; me._pitch = -1.0; me._place_cam()
	for i in 6: await process_frame
	var tap := func(id: String, w: Vector3) -> float:
		me._arm = id
		var sp: Vector2 = me._cam.unproject_position(w) * me.size / Vector2(me._vp.size)
		me._press(sp, true); me._press(sp, false)
		return float(me._d["objs"][-1][2])
	var ground := float(me._floors[0][0])
	var inside := Vector3(-2.0 + ox, ground + 6.6, -1.0 + oz)            # a point on the roof, over the 1st floor room
	var y_all: float = tap.call("sp_red", inside)
	me._del()
	me._panel_right()
	me._set_cap(float(me._floors[0][0]) + 1.2)                          # "1층" (the first button)
	for i in 6: await process_frame
	shot("floor1")
	var ys := []
	for p in [Vector3(-3.0, 0, -2.0), Vector3(-3.0, 0, 2.0), Vector3(0.0, 0, 2.5)]:
		ys.append(snappedf(tap.call("sp_ffa", Vector3(p.x + ox, ground + 6.6, p.z + oz)), 0.01))
	print("TAP over the roof: 모든 층 -> y %.2f | 1층 -> %s" % [y_all, ys])
	me._set_cap(INF)
	var id := me._save()
	hub.queue_free()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	var hs := {}
	for k in 30:
		var p: Vector3 = sc._free_spawn()
		hs[snappedf(p.y, 0.1)] = int(hs.get(snappedf(p.y, 0.1), 0)) + 1
	print("DM respawn heights (30 picks): ", hs, "  spawns ", sc._spawns.size())
	quit()
