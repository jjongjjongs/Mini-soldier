extends SceneTree
## map weapon rule, real path: a map made in 제작 · 맵 with 무기 규칙 set in the editor panel -> saved -> 출격 (team 데스매치 /
## 데스매치 / 폭파) -> match: player slots, grenades, bots' weapons, kills by weapon; then the saved loadout comes back.
## env RULE=sniper|melee  MODE=team|dm|bomb  SECS=60  FP=1
var C
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 12: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/rule_%s.png" % n)
func _run() -> void:
	await process_frame
	C = root.get_node("Controls")
	var rule := OS.get_environment("RULE") if OS.has_environment("RULE") else "melee"
	var mode := OS.get_environment("MODE") if OS.has_environment("MODE") else "team"
	var secs := float(OS.get_environment("SECS")) if OS.has_environment("SECS") else 60.0
	C.loadout = ["ak", "revolver", "machete"]; C.pnade = "flash"; C.save_settings()
	var before: Array = C.loadout.duplicate()
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	# a small arena with cover, spawns and sites, made the way a player would: 제작 -> 맵 -> new
	var objs := []
	for p in [[-6, 0, -4], [6, 0, 4], [0, 0, 0], [-10, 0, 8], [10, 0, -8], [-3, 0, 10], [3, 0, -10]]:
		objs.append(["container", p[0], 0.0, p[2], 0.0 if p[0] != 0 else 90.0, 1.0, "", 1])
	for p in [[-12, 4], [12, -4], [-4, -12], [4, 12]]: objs.append(["crate", p[0], 0.0, p[1], 0.0, 1.0, "", 1])
	for z in [-14, -10, -6]: objs.append(["sp_red", -17.0, 0.0, float(z), 0.0, 1.0, "", 0])
	for z in [6, 10, 14]: objs.append(["sp_blue", 17.0, 0.0, float(z), 0.0, 1.0, "", 0])
	objs.append(["site_a", -6.0, 0.0, 12.0, 0.0, 1.0, "", 0]); objs.append(["site_b", 6.0, 0.0, -12.0, 0.0, 1.0, "", 0])
	var wid: String = Workshop.save_item("map", "규칙 시험", {"size": 40, "w": 40, "h": 40, "shape": "rect", "floor": "conc", "theme": "city", "objs": objs}, "")
	var hub := WorkshopScreen.new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("map", wid)
	for i in 30: await process_frame
	var me: MapEditor = null
	for n in current_scene.find_children("*", "MapEditor", true, false): me = n
	# press the rule button in the settings panel (the same button the maker taps)
	var want: String = C.rule_name(rule); var hit := false
	for b in me.find_children("*", "Button", true, false):
		if (b as Button).text == want and (b as Button).is_visible_in_tree(): (b as Button).pressed.emit(); hit = true; break
	print("EDITOR rule button '%s' pressed: %s -> _d.rule=%s" % [want, hit, me._d.get("rule", "")])
	for i in 3: await process_frame
	var rsc = me._right.get_parent()
	if rsc is ScrollContainer: rsc.scroll_vertical = 100000
	await _shot("editor")
	me._save()
	for i in 5: await process_frame
	print("SAVED rule=", Workshop.get_item(wid)["data"].get("rule", ""), " share code has rule: ", "rule" in JSON.stringify(Workshop.get_item(wid)["data"]))
	hub.queue_free(); me.queue_free()
	for i in 5: await process_frame
	# 출격 준비 -> the map card -> launch
	var scene: String = {"team": "res://TeamDeathmatch.tscn", "dm": "res://Deathmatch.tscn", "bomb": "res://BombMode.tscn"}[mode]
	C.sel_map = wid; C.bot_diff = "reg"; C.team_size = 4; C.dm_count = 6; C.view_fp = OS.has_environment("FP")
	var so := SortieScreen.new().setup("팀 데스매치", "", scene, mode)
	current_scene.add_child(so)
	for i in 10: await process_frame
	var tags := SortieScreen.custom_maps(mode).filter(func(m): return m["id"] == wid).map(func(m): return m["tag"])
	print("SORTIE card tag: ", tags, "  summary: ", so._summary.text)
	await _shot("sortie")
	so._launch()
	for i in 90: await process_frame
	var sc = current_scene; var pl = sc.player
	print("MATCH rule=%s loadout=%s slot=%d weapon=%s grenades=%d slot_ok=%s" % [C.rule, C.loadout, C.slot, C.weapon_id, C.grenades, [C.slot_ok(0), C.slot_ok(1), C.slot_ok(2)]])
	C.request_swap(0); await process_frame; await process_frame
	C.request_swap(1); await process_frame; await process_frame
	print("  after swap 0/1 requests: weapon=", C.weapon_id)
	var bots: Array = sc.get_tree().get_nodes_in_group("bots")
	print("BOTS ", bots.map(func(b): return "%s nades=%d" % [b.loadout, b.nades]))
	await _shot("hud")
	if mode != "bomb":                  # dead -> the respawn wait's 장비 교체 panel
		var pp: PrepLoadout = PrepLoadout.new().setup(sc, "free"); var cl := CanvasLayer.new(); sc.add_child(cl); cl.add_child(pp)    # (the same panel, opened)
		for i in 3: await process_frame
		pp._set_open(true); await _shot("prep"); pp._set_open(false); pp.queue_free()
	# prep loadout panel (the in-match 장비 교체)
	# let the bots play; count weapons in hand when someone dies
	pl.set_physics_process(false); pl.global_position = Vector3(0, -300, 0); pl.visible = false
	var seen := {}; var deaths := 0; var alive := {}
	var t := 0.0
	while t < secs:
		await physics_frame; t += 1.0 / 60.0
		if paused: break
		for b in bots:
			if not is_instance_valid(b): continue
			seen[b.wid] = int(seen.get(b.wid, 0)) + 1
			if alive.get(b, true) and not b.alive: deaths += 1
			alive[b] = b.alive
	print("PLAY %.0fs: bot deaths %d, weapon in hand frames %s" % [t, deaths, seen])
	pl.visible = true; pl.set_physics_process(true)
	change_scene_to_file("res://Menu.tscn")
	for i in 20: await process_frame
	print("AFTER loadout=%s (before %s) rule='%s' saved=%s" % [C.loadout, before, C.rule, C.loadout == before])
	quit()
