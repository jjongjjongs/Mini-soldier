extends SceneTree
## real path: shop (세트 · 처치 카운터 · 점프 궤적) with the shop's own buttons, then a match (1인칭 counter +1, 3인칭 jump trail),
## then 제작 · 이펙트 (가운데 색 · 움직임 · 소리 · 보기)
var C
func _initialize() -> void: _run()
func shot(n: String, wait := 10) -> void:
	for i in wait: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ct/%s.png" % n)
func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 40: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	var P = load("res://profile.gd"); var M = load("res://missions.gd")
	P._load()
	for id in ["fin_neon", "tr_neon", "wfx_spark", "suit_night", "trail_bolt", "bomb_cyber", "ctr_m4", "trail_star"]: P._d["owned"].erase(id)
	P.save(); M.earn(5000)
	var coins0: int = M.coins()
	var m: Node = current_scene
	var shop: Node = load("res://shop_screen.gd").new(); m.add_child(shop)
	for i in 10: await process_frame
	# 세트: the category button, the first card, the buy button
	var setb: Button = shop._cats_box.get_child(0); setb.pressed.emit()
	for i in 6: await process_frame
	print("SET cat ", shop._cat, " sel ", shop._sel, " cards ", shop._grid.get_child_count(), " btn '", shop._btn.text, "'")
	await shot("1set")
	var pr: Array = P.bundle_price(P.bundle("set_neon"))
	shop._btn.pressed.emit()
	for i in 6: await process_frame
	print("SET bought: price ", pr, " coins ", coins0, " -> ", M.coins(), " | owned ", ["fin_neon", "trail_bolt", "bomb_cyber"].map(func(x): return P.owns(x)), " | worn trail ", P.equipped("trail"), " finish ", P.equipped("finish"), " btn '", shop._btn.text, "'")
	# 처치 카운터
	for b in shop._cats_box.get_children(): if b is Button and (b as Button).text == "처치 카운터": (b as Button).pressed.emit()
	for i in 6: await process_frame
	print("CTR cat ", shop._cat, " sel ", shop._sel, " btn '", shop._btn.text, "'")
	shop._btn.pressed.emit()
	for i in 8: await process_frame
	print("CTR bought ", P.owns("ctr_m4"), " btn '", shop._btn.text, "' counter on model ", shop._gun_pv.find_child("KillCounter", true, false) != null)
	await shot("2counter_shop")
	# 점프 궤적
	for b in shop._cats_box.get_children(): if b is Button and (b as Button).text == "점프 궤적": (b as Button).pressed.emit()
	for i in 4: await process_frame
	shop._sel = "trail_star"; shop._refresh()
	shop._btn.pressed.emit()
	for i in 4: await process_frame
	print("TRAIL bought ", P.owns("trail_star"), " worn ", P.equipped("trail"), " preview trail ", shop._soldier.find_child("JumpTrail", true, false) != null)
	for i in 30: await process_frame
	await shot("3trail_shop", 4)
	shop.queue_free()
	# =========== match
	C.reset(); C.view_fp = true; C.loadout[0] = "m4"
	change_scene_to_file("res://Training.tscn")
	for i in 70: await process_frame
	var sc: Node = current_scene; var pl: Node3D = sc.player
	pl.global_position = Vector3(-3, 0.5, 4); pl.face(Vector3(8, 1.4, -14))
	for i in 40: await process_frame
	var kc := get_nodes_in_group("kill_counter")
	print("MATCH counters in scene ", kc.size(), " texts ", kc.map(func(c): return (c.get_node("N") as Label3D).text))
	var k0: int = int(P.stat("k_m4"))
	C.weapon_id = "m4"; M.add("kill")
	for i in 3: await process_frame
	print("KILL k_m4 ", k0, " -> ", int(P.stat("k_m4")), " texts ", get_nodes_in_group("kill_counter").map(func(c): return (c.get_node("N") as Label3D).text), " pops ", get_nodes_in_group("kill_counter").map(func(c): return c.get_child_count()))
	await shot("4fp_counter", 0)
	C.view_fp = false
	pl.global_position = Vector3(-3, 0.5, 6); pl.face(Vector3(-3, 1.4, -20))
	for i in 30: await process_frame
	print("TRAIL node on player ", pl.find_child("JumpTrail", false, false) != null, " style ", (pl.find_child("JumpTrail", false, false) as Node).get("style") if pl.find_child("JumpTrail", false, false) else "")
	C.request_jump()
	for i in 14: await physics_frame
	var tr: Node = pl.find_child("JumpTrail", false, false)
	print("JUMP in air ", not (pl as CharacterBody3D).is_on_floor(), " y ", pl.global_position.y, " emitting ", (tr.get("_air") as CPUParticles3D).emitting if tr else false)
	await shot("5tp_trail", 1)
	for i in 60: await physics_frame
	print("LANDED on floor ", (pl as CharacterBody3D).is_on_floor(), " emitting ", (tr.get("_air") as CPUParticles3D).emitting if tr else false)
	# net entry carries both
	var net = root.get_node("Net")
	var e: Dictionary = net._my_entry()
	print("NET trail ", e.get("trail"), " ctr ", e.get("ctr"))
	# a remote player built from that entry wears them
	var rp = load("res://remote_player.gd").new()
	if rp.has_method("setup"): rp.setup(2, e, Color.RED); current_scene.add_child(rp); rp.global_position = Vector3(0, 0.5, 2)
	for i in 10: await process_frame
	print("REMOTE trail ", rp.find_child("JumpTrail", false, false) != null, " counter ", rp.find_child("KillCounter", true, false) != null)
	# =========== effect editor
	change_scene_to_file("res://Menu.tscn")
	for i in 50: await process_frame
	var hub: Node = load("res://workshop_screen.gd").new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("effect", "")
	for i in 30: await process_frame
	var ed: Node = null
	for c in hub.get_children(): if c.get("_left") != null and c.has_method("_views"): ed = c
	ed._d["type"] = "killfx"; ed._d["at"] = ""; ed._d["c3"] = "#ff6a1a"; ed._d["path"] = "spiral"; ed._d["snd"] = "fx_sparkle"; ed._build(); ed._dirty = 0.01
	for i in 30: await process_frame
	await shot("6fx_kill", 20)
	var o: Dictionary = FxCos.custom_opts(ed._d)
	print("FX opts tang ", o.get("tang"), " ramp stops ", (o["ramp"] as Gradient).get_point_count())
	ed._d["type"] = "wfx"; ed._d["at"] = "gun"; ed._build(); ed._dirty = 0.01
	for i in 20: await process_frame
	(ed._view_btns["fp"] as Button).pressed.emit()
	for i in 20: await process_frame
	await shot("7fx_fp")
	(ed._view_btns["far"] as Button).pressed.emit()
	for i in 20: await process_frame
	await shot("8fx_far")
	ed._save()
	for i in 5: await process_frame
	var it: Dictionary = load("res://workshop.gd").get_item(P.equipped("wfx"))
	print("SAVED ", it.get("data", {}).get("c3"), " ", it.get("data", {}).get("path"), " ", it.get("data", {}).get("snd"))
	quit()
