extends SceneTree
## 제작 · 맵 real path: Menu -> 제작 -> 맵 ＋ -> catalogue taps + moves (the editor's own add / drag functions) ->
## 점검 -> 저장 -> 바로 플레이 (deathmatch with bots) -> bots walk the custom map -> back to the editor
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/map_%s.png" % n)
func _btn(host: Node, txt: String) -> Button:
	for b in host.find_children("*", "Button", true, false):
		if (b as Button).text == txt and (b as Button).is_visible_in_tree(): return b
	return null
const LAYOUT := [
	["bld_shop", -14, 0, -12, 0], ["bld_3f", 14, 0, 12, 180], ["bld_ruin", 15, 0, -15, 90], ["bld_white", -16, 0, 16, 270],
	["container", 0, 0, -4, 0], ["container", 0, 0, 4, 0], ["ramp", 4, 0, -7.5, 180],
	["car", -6, 0, 0, 30], ["car_burnt", 7, 0, 1, -20], ["bus_side", -2, 0, 14, 90], ["truck", 2, 0, -16, 0],
	["sandbags", -9, 0, -5, 90], ["sandbags", 9, 0, 5, 90], ["wall_conc", -4, 0, -10, 0], ["wall_conc", 4, 0, 10, 0],
	["conc_block", 12, 0, -3, 0], ["conc_block", -12, 0, 3, 0], ["crate", -3, 0, -6, 0], ["drums", 3, 0, 6, 0],
	["tree_dead", -22, 0, 0, 0], ["tree_dead", 22, 0, 0, 0], ["rubble", 20, 0, -6, 0], ["streetlamp", 0, 0, 10, 0],
	["sp_red", -24, 0, -24, 0], ["sp_red", -24, 0, -18, 0], ["sp_blue", 24, 0, 24, 0], ["sp_blue", 24, 0, 18, 0],
	["sp_ffa", -24, 0, 24, 0], ["sp_ffa", 24, 0, -24, 0], ["site_a", -8, 0, 8, 0], ["site_b", 9, 0, -9, 0],
]
func _run() -> void:
	await process_frame
	for it in Workshop.items("map"): Workshop.remove(it["id"])
	change_scene_to_file("res://Menu.tscn")
	for i in 60: await process_frame
	_btn(current_scene, "제작").pressed.emit()
	for i in 5: await process_frame
	var ws: WorkshopScreen = current_scene.find_children("*", "WorkshopScreen", true, false)[0]
	ws._kind = "map"; ws._refresh()
	_btn(ws, "＋ 새로 만들기").pressed.emit()
	for i in 20: await process_frame
	var ed: MapEditor = ws.find_children("*", "MapEditor", true, false)[0]
	ed._name.text = "테스트 교차로"
	for o in LAYOUT:
		ed._target = Vector3(o[1], 0, o[3])
		ed.add_obj(o[0])
		if float(o[4]) != 0.0: ed._setv(4, float(o[4]))
	ed._target = Vector3.ZERO
	ed._sel = 7; ed._setv(6, "#b8402e", true)          # the car: red
	ed._view("3d")
	await _shot("ed_3d")
	# a finger drag on the selected car (move tool)
	ed._sel = 7; ed._update_sel()
	var cam: Camera3D = ed._cam
	var sp := cam.unproject_position(Vector3(-6, 0.7, 0)) * ed.size / Vector2(ed._vp.size)
	print("PICK car ", ed._pick(sp))
	ed._press(sp, true); ed._drag(sp + Vector2(40, 0), Vector2(40, 0)); ed._drag(sp + Vector2(90, 20), Vector2(50, 20)); ed._press(sp + Vector2(90, 20), false)
	print("CAR moved to ", ed._d["objs"][7].slice(1, 4))
	await _shot("ed_sel")
	ed._sel = -1; ed._update_sel(); ed._view("top")
	var r := ed.check()
	print("CHECK ", r)
	await _shot("ed_top")
	ed._save()
	print("SAVED modes ", MapCustom.modes(ed._d), " code ", Workshop.share_code(ed.ws_id).length())
	print("SORTIE dm ", SortieScreen.maps_for("dm").map(func(m): return m["name"]).back(), " bomb ", SortieScreen.maps_for("bomb").map(func(m): return m["name"]).back())
	ed._view("3d")
	var C = root.get_node("Controls")
	C.view_fp = false
	ed._play(-1)
	for i in 120: await process_frame
	var sc = current_scene
	print("SPAWNS ffa ", sc._spawns.size())
	var bots := sc.find_children("*", "BotPlayer", true, false)
	var p0 := bots.map(func(b): return (b as Node3D).global_position)
	await _shot("play")
	for i in 400: await physics_frame
	var moved := 0
	for k in bots.size():
		if is_instance_valid(bots[k]) and (bots[k] as Node3D).global_position.distance_to(p0[k]) > 3.0: moved += 1
	print("BOTS ", bots.size(), " moved ", moved, " kills ", C.kills, " intel ", MapIntel.points.size())
	await _shot("play2")
	sc.player.global_position = Vector3(2, 6, -4); 
	for i in 30: await process_frame
	root.get_node("Pause")._to_menu()                 # the pause menu's 나가기
	for i in 40: await process_frame
	print("BACK in editor ", current_scene.find_children("*", "MapEditor", true, false).size())
	await _shot("back")
	quit()
