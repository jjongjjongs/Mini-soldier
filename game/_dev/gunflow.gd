extends SceneTree
## 제작 · 조립 real path: Menu -> 제작 -> 조립 ＋ -> parts / colours / base -> 손 보기 -> 저장 · 장비에 추가 ->
## loadout screen -> Training 3P (shoot) / 1P
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 12: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/gun_%s.png" % n)
func _btn(host: Node, txt: String) -> Button:
	for b in host.find_children("*", "Button", true, false):
		if (b as Button).text == txt and (b as Button).is_visible_in_tree(): return b
	return null
func _run() -> void:
	await process_frame
	for it in Workshop.items("gun"): Workshop.remove(it["id"])
	change_scene_to_file("res://Menu.tscn")
	for i in 60: await process_frame
	_btn(current_scene, "제작").pressed.emit()
	for i in 5: await process_frame
	var ws: WorkshopScreen = current_scene.find_children("*", "WorkshopScreen", true, false)[0]
	ws._kind = "gun"; ws._refresh()
	_btn(ws, "＋ 새로 만들기").pressed.emit()
	for i in 10: await process_frame
	var ed: GunEditor = ws.find_children("*", "GunEditor", true, false)[0]
	await _shot("ed_default")
	for pick in [["sg", "스코프"], ["hg", "긴 탄색"], ["mz", "소음기"], ["mg", "드럼"], ["fg", "경사"], ["st", "스켈레톤"]]:
		ed._slot = pick[0]; ed._build(); for i in 2: await process_frame
		_btn(ed, pick[1]).pressed.emit(); for i in 2: await process_frame
	ed._d["c_main"] = "#5f6b3c"; ed._d["c_acc"] = "#e0543e"; ed._d["base"] = "sniper"; ed._name.text = "올리브 저격총"; ed._build(); ed._rebuild()
	for i in 20: await process_frame
	await _shot("ed_custom")
	_btn(ed, "손 보기").pressed.emit()
	for i in 40: await process_frame
	await _shot("ed_hands")
	_btn(ed, "저장 · 장비에 추가").pressed.emit()
	for i in 10: await process_frame
	ws._kind = ""; ws._refresh()
	await _shot("hub")
	var C = root.get_node("Controls")
	print("LOADOUT ", C.loadout, " stats ", Weapons.get_w(C.loadout[0])["name"], " base ", Weapons.base(C.loadout[0]), " scope ", Weapons.get_w(C.loadout[0]).has("scope"))
	print("CODE ok ", not Workshop.decode(Workshop.share_code(C.loadout[0])).is_empty())
	ws.queue_free()
	for i in 30: await process_frame
	var lo = LoadoutScreen.new(); current_scene.add_child(lo)
	await _shot("loadout")
	lo.queue_free()
	C.view_fp = false
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var pl = current_scene.player
	pl.global_position = Vector3(-3, 0.5, 4); pl.face(Vector3(-3, 1.4, -20))
	for i in 20: await process_frame
	C.fire_held = true
	for i in 3: await process_frame
	C.fire_held = false
	for i in 4: await process_frame
	await _shot("tp")
	print("SHOTS ", C.shots)
	C.view_fp = true
	for i in 60: await process_frame
	await _shot("fp")
	C.view_fp = false; C.save_settings()
	quit()
