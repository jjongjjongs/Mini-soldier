extends SceneTree
## 제작 · 이펙트 real path: Menu -> 제작 -> ＋ (이펙트) -> 3 effects (무기 / 캐릭터 / 처치) saved + equipped ->
## Training: 3rd person, 1st person, a training dummy killed (my kill effect)
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 12: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/fx_%s.png" % n)
func _btn(host: Node, txt: String) -> Button:
	for b in host.find_children("*", "Button", true, false):
		if (b as Button).text == txt and (b as Button).is_visible_in_tree(): return b
	return null
func _make(ws: WorkshopScreen, d: Dictionary, nm: String, shot: String) -> void:
	ws._kind = "effect"; ws._refresh()
	_btn(ws, "＋ 새로 만들기").pressed.emit()
	for i in 5: await process_frame
	var ed: EffectEditor = ws.find_children("*", "EffectEditor", true, false)[0]
	ed._d.merge(d, true); ed._name.text = nm; ed._build(); ed._dirty = 0.01
	for i in 90: await process_frame
	await _shot(shot)
	_btn(ed, "저장 · 장착").pressed.emit()
	for i in 5: await process_frame
func _run() -> void:
	await process_frame
	for it in Workshop.items(): Workshop.remove(it["id"])
	change_scene_to_file("res://Menu.tscn")
	for i in 60: await process_frame
	_btn(current_scene, "제작").pressed.emit()
	for i in 5: await process_frame
	var ws: WorkshopScreen = current_scene.find_children("*", "WorkshopScreen", true, false)[0]
	await _make(ws, {"type": "wfx", "shape": "fire", "at": "gun", "c1": "#3ff0e0", "c2": "#3c7dff", "size": 1.3, "n": 1.6, "glow": 0.9}, "청록 불꽃", "ed_wfx")
	await _make(ws, {"type": "cfx", "shape": "star", "at": "body", "c1": "#ffe14d", "c2": "#ff5fa8", "size": 1.4, "n": 1.5, "move": false}, "별 꼬리", "ed_cfx")
	await _make(ws, {"type": "killfx", "shape": "aura", "c1": "#b46bff", "c2": "#3ff0e0", "size": 1.5, "n": 2.0, "speed": 1.4}, "보라 폭발", "ed_kill")
	ws._kind = ""; ws._refresh()
	await _shot("hub")
	print("EQUIP wfx ", Profile.equipped("wfx"), " cfx ", Profile.equipped("cfx"), " kill ", Profile.equipped("killfx"))
	var code := Workshop.share_code(Profile.equipped("killfx")); print("CODE ", code.length(), " ok ", not Workshop.decode(code).is_empty())
	ws.queue_free()
	for i in 60: await process_frame
	var C = root.get_node("Controls")
	C.reset(); C.view_fp = false; C.loadout[0] = "m4"
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var pl = current_scene.player
	pl.global_position = Vector3(-3, 0.5, 4); pl.face(Vector3(-3, 1.4, -20))
	for i in 30: await process_frame
	await _shot("tp")
	var dums := current_scene.find_children("*", "TrainingDummy", true, false)
	var dm: Node3D = dums[0]
	var best := 1e9
	for d in dums:
		if int(d.get("mode")) == 0 and (d as Node3D).global_position.distance_to(pl.global_position) < best: best = (d as Node3D).global_position.distance_to(pl.global_position); dm = d
	var fwd: Vector3 = -dm.global_transform.basis.z
	pl.global_position = dm.global_position + fwd * 4.0 + Vector3(0, 0.3, 0); pl.face(dm.global_position + Vector3(0, 1.0, 0))
	for i in 30: await process_frame
	dm.hit(500, false, pl)
	for i in 2: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/fx_kill.png")
	C.view_fp = true
	for i in 40: await process_frame
	await _shot("fp")
	C.view_fp = false; C.save_settings()
	quit()
