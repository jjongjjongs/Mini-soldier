extends SceneTree
## 맵으로 쓰기, the real way: 제작 › 모델 불러오기 › harbor_town.glb › 맵으로 쓰기 -> the editor opens on
## "스폰·폭탄 구역 정하기" with the file's named markers placed -> tap a card + tap the deck / the roof -> the markers
## land on those surfaces -> modes -> 점검 -> save -> a bomb match on it
func _initialize() -> void: _run()
func shot(n: String) -> void: root.get_viewport().get_texture().get_image().save_png("/tmp/asm_%s.png" % n)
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
	for x in ModelLib.scan(): if x["name"] == "harbor_town.glb": f = x
	await scr._open(f)
	for i in 6: await process_frame
	shot("setup")
	await scr._as_map()
	for i in 20: await process_frame
	var me: MapEditor = null
	for c in hub.get_children(): if c is MapEditor: me = c
	print("EDITOR markers_only ", me.markers_only, " cat ", me._cat, " objs ", me._d["objs"].map(func(o): return [o[0], snappedf(float(o[1]), 0.1), snappedf(float(o[2]), 0.01), snappedf(float(o[3]), 0.1)]))
	print("SIZE ", MapGround.dims(me._d), " as_is ", me._d.get("as_is"))
	me._view("3d"); me._target = Vector3(0, 0, 0); me._dist = 60.0; me._yaw = 0.6; me._pitch = -0.75; me._place_cam()
	for i in 8: await process_frame
	shot("editor")
	# tap-to-place onto the raised deck (game 16, 3.2, 14) and the 3-storey roof (-18, 10.4, -14)
	var place := func(id: String, w: Vector3) -> void:
		me._arm = id
		var sp: Vector2 = me._cam.unproject_position(w) * me.size / Vector2(me._vp.size)
		me._press(sp, true); me._press(sp, false)
		for c in me.get_children():                       # more than one height under the finger: take the top one
			if c is ColorRect and c.get_child_count() > 0:
				for b in (c.get_child(0) as Control).get_children():
					if b is Button and (b as Button).text != "취소": (b as Button).pressed.emit(); break
				c.get_parent().remove_child(c)
	var off: Array = MapKit.info(String(me._d["objs"][0][0]))["off"]
	var o0: Array = me._d["objs"][0]
	place.call("sp_ffa", Vector3(-18 + float(o0[1]), 10.45, -14 + float(o0[3])))
	var roof_y := float(me._d["objs"][-1][2])
	me._del()                                              # (nobody can reach that roof: 점검 would say so)
	place.call("site_b", Vector3(16 + float(o0[1]), 3.25, 14 + float(o0[3])))
	place.call("sp_ffa", Vector3(0, float(o0[2]) - float(MapKit.info(String(o0[0]))["ymin"]) + 1.1, 18))
	me._arm = ""; me._hint_text()
	var last: Array = me._d["objs"].slice(-2)
	print("TAP site_b on the deck -> y %.2f | sp_ffa on the 10.4 m roof -> y %.2f | on the ground -> y %.2f" % [float(last[0][2]), roof_y, float(last[1][2])])
	me._sel = -1; me._update_sel()
	for m in me._mode_lines(): print("MODE %s %s (%s)" % [m[0], "OK" if m[1] else "no", m[2]])
	print("CHECK ", me.check())
	for i in 8: await process_frame
	shot("editor2")
	var id := me._save()
	print("SORTIE bomb lists it: ", SortieScreen.custom_maps("bomb").any(func(m): return m["id"] == id), " tag ", SortieScreen.custom_maps("bomb").filter(func(m): return m["id"] == id).map(func(m): return m["tag"]))
	me.queue_free(); hub._kind = "map"; hub._refresh()
	for i in 6: await process_frame
	shot("hub")
	hub.queue_free()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	change_scene_to_file("res://BombMode.tscn")
	for i in 90: await process_frame
	var sc = current_scene
	var crates := 0
	for n in sc.find_children("*", "", true, false): if String(n.name).begins_with("AutoRoute") or String(n.name).begins_with("Route"): crates += 1
	print("BOMB att ", (sc.info["att"] as Array).map(func(v): return (v as Vector3).snapped(Vector3.ONE * 0.1)), " def ", (sc.info["def"] as Array).map(func(v): return (v as Vector3).snapped(Vector3.ONE * 0.1)))
	print("BOMB scene ", sc.name, " player at ", sc.player.global_position.snapped(Vector3.ONE * 0.1), " added route crates ", crates)
	sc.player.face(Vector3(0, 1.4, 0))
	for i in 30: await process_frame
	shot("bomb")
	quit()
