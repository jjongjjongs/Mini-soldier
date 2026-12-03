extends SceneTree
# 시안: weapon change in training (HUD button) and deathmatch (while dead)
func _initialize() -> void:
	_run()
func _snap(n: String, f := 20) -> void:
	for i in f: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ls_%s.png" % n)
func _fake(pl) -> Node:
	var g := GDScript.new()
	g.source_code = "extends Node\nvar state := \"prep\"\nvar t := 9.0\nvar PREP := 9.0\nvar player\n"
	g.reload()
	var n := Node.new(); n.set_script(g); n.set("player", pl); root.add_child(n)
	return n
func _chip_button(layer: Node) -> Button:
	var b := Button.new(); b.text = "  장비  "; b.add_theme_font_size_override("font_size", 22)
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.06, 0.08, 0.10, 0.85); sb.border_color = Color(1.0, 0.48, 0.10); sb.set_border_width_all(2); sb.set_corner_radius_all(12)
	sb.set_content_margin_all(8)
	for k in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(k, sb)
	b.anchor_left = 1.0; b.anchor_right = 1.0; b.offset_left = -236; b.offset_right = -100; b.offset_top = 20; b.offset_bottom = 72
	layer.add_child(b); return b
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	# shop preview check
	change_scene_to_file("res://Menu.tscn")
	for i in 10: await process_frame
	var sh = load("res://shop_screen.gd").new(); current_scene.add_child(sh); sh._cat = "suit"; sh._sel = "suit_crimson"; sh._refresh()
	await _snap("shop", 30)
	sh._cat = "title"; sh._sel = "tt_demo"; sh._refresh()
	await _snap("shop_title", 10)
	sh.queue_free()
	# training: HUD button + panel
	C.sel_map = "range"; C.reset(); C.view_fp = false
	change_scene_to_file("res://Training.tscn")
	for i in 90: await process_frame
	var sc = current_scene
	var layer: CanvasLayer = sc.find_children("*", "CanvasLayer", false, false)[0]
	_chip_button(layer)
	await _snap("train_btn")
	FileAccess.open("/tmp/ls_mark.txt", FileAccess.WRITE).store_string("A"); var fk := _fake(sc.player); FileAccess.open("/tmp/ls_mark.txt", FileAccess.WRITE).store_string("B"); var pl_ = load("res://prep_loadout.gd").new().setup(fk); FileAccess.open("/tmp/ls_mark.txt", FileAccess.WRITE).store_string("C"); layer.add_child(pl_); FileAccess.open("/tmp/ls_mark.txt", FileAccess.WRITE).store_string("D")
	for i in 3: await process_frame
	pl_.set_process(false); pl_._set_open(true); pl_._chip.visible = false
	pl_._time_lbl.text = "훈련 중엔 언제든 바꿀 수 있어요"
	await _snap("train_panel")
	C.shop_open = false
	# deathmatch: dead -> panel during the respawn wait
	C.sel_map = "bazaar"; C.reset()
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 90: await process_frame
	sc = current_scene
	for b in sc._bots: b.set_physics_process(false)
	sc.player.invuln_t = 0.0; sc.player.hit(999, false, sc._bots[0])
	for i in 10: await process_frame
	var lay2: CanvasLayer = sc.find_children("*", "CanvasLayer", false, false)[0]
	var stub := Node.new(); var gs := GDScript.new(); gs.source_code = "extends Node\nvar alive := true\nvar _ammo := {}\nfunc _mag_of(id): return 0\nfunc _sync_hud(): pass\nfunc _equip(a, b): pass\n"; gs.reload(); stub.set_script(gs); root.add_child(stub)
	var p2 = load("res://prep_loadout.gd").new().setup(_fake(stub)); lay2.add_child(p2)
	for i in 3: await process_frame
	p2.set_process(false); p2._set_open(true); p2._chip.visible = false
	p2._time_lbl.text = "부활까지 3초 · 고른 장비로 부활"
	p2._bar.max_value = 3.0; p2._bar.value = 2.2
	await _snap("dm_dead")
	C.shop_open = false
	quit()
