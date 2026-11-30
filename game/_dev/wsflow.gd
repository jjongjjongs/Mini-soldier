extends SceneTree
## 제작 real path: Menu -> 제작 tab -> ＋ -> skin editor -> paint -> 저장·장착 -> share code round trip -> Training 3P / 1P
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 12: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ws_%s.png" % n)
func _btn(host: Node, txt: String) -> Button:
	for b in host.find_children("*", "Button", true, false):
		if (b as Button).text == txt and (b as Button).is_visible_in_tree(): return b
	return null
func _run() -> void:
	await process_frame
	var cls := "rookie" if OS.get_cmdline_user_args().is_empty() else OS.get_cmdline_user_args()[0]
	if not Profile.owns("body_" + cls): Profile._d["owned"].append("body_" + cls)
	Profile.equip("body_" + cls)
	for it in Workshop.items(): Workshop.remove(it["id"])
	change_scene_to_file("res://Menu.tscn")
	for i in 60: await process_frame
	await _shot("menu")
	_btn(current_scene, "제작").pressed.emit()
	for i in 5: await process_frame
	var ws: WorkshopScreen = current_scene.find_children("*", "WorkshopScreen", true, false)[0]
	ws._kind = "skin"; ws._refresh()
	await _shot("hub_empty")
	_btn(ws, "＋ 새로 만들기").pressed.emit()
	for i in 20: await process_frame
	var ed: SkinEditor = ws.find_children("*", "SkinEditor", true, false)[0]
	ed._name.text = "사막 위장 " + cls
	ed._pick("R_Uniform"); ed._put("c", Color("#c2a26f")); ed._put("p", 1); ed._put("c2", Color("#6e4a2e")); ed._build_right()
	ed._pick("R_Gear"); ed._put("c", Color("#3b4250"))
	ed._pick("R_Helmet"); ed._put("c", Color("#c2a26f")); ed._put("p", 2); ed._put("c2", Color("#5f6b3c")); ed._build_right()
	await _shot("editor")
	ed._yaw = PI; ed._soldier.rotation.y = PI
	await _shot("editor_back")
	_btn(ed, "저장 · 장착").pressed.emit()
	for i in 10: await process_frame
	ws._sel = Workshop.items()[0]["id"]; ws._kind = ""; ws._refresh()
	_btn(ws, "공유 코드 만들기 (복사)").pressed.emit()
	for i in 3: await process_frame
	var code := DisplayServer.clipboard_get()
	print("CODE len ", code.length(), " ", code.left(40))
	print("DECODE ", Workshop.decode(code).get("name"), " parts ", Workshop.decode(code).get("data", {}).get("parts", {}).size())
	var id2 := Workshop.import_code(code)
	print("IMPORTED ", id2, " total ", Workshop.items().size(), " broken -> '", Workshop.import_code("MS1-abc~12"), "'")
	ws._refresh()
	await _shot("hub")
	print("EQUIPPED skin ", Profile.equipped("skin"), " mats ", Profile.skin_mats(Profile.equipped("skin")).keys())
	ws.queue_free()
	for i in 60: await process_frame
	await _shot("menu_after")
	var C = root.get_node("Controls")
	C.reset(); C.view_fp = false; C.loadout[0] = "m4"
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var pl = current_scene.player
	pl.global_position = Vector3(-3, 0.5, 4); pl.face(Vector3(-3, 1.4, -20))
	for i in 30: await process_frame
	await _shot("tp")
	C.view_fp = true
	for i in 40: await process_frame
	await _shot("fp")
	C.view_fp = false; C.save_settings()
	quit()
