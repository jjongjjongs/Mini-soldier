extends SceneTree
## English check: opens a screen in English, saves a picture and prints every text on it that still shows Korean.
## -- <res://Scene.tscn | settings | pause> <frames> <out.png> [zmode 0/1] [map]
func _initialize() -> void:
	_run()
func _han(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 0xAC00 and c <= 0xD7A3: return true
	return false
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	var C = root.get_node("Controls"); var L = root.get_node("Lang")
	var lc := "ko" if OS.get_environment("LANGC") == "ko" else "en"
	C.lang = lc; L.use(lc)
	if a.size() > 4: C.sel_map = a[4]
	if a[0] == "settings":
		change_scene_to_file("res://Menu.tscn")
		for i in 10: await process_frame
		root.get_node("Settings").open()
	elif a[0] == "single" or a[0].begins_with("sortie:"):      # Menu -> 싱글 (-> a mode's 출격 screen)
		change_scene_to_file("res://Menu.tscn")
		for i in 10: await process_frame
		current_scene.add_child(SingleScreen.new() if a[0] == "single" else SortieScreen.for_kind(a[0].get_slice(":", 1)))
	elif a[0].begins_with("shop"):                            # shop[:cat[:item]]
		change_scene_to_file("res://Menu.tscn")
		for i in 10: await process_frame
		var sh := ShopScreen.new(); current_scene.add_child(sh)
		for i in 5: await process_frame
		if a[0].get_slice_count(":") > 1:
			sh._cat = a[0].get_slice(":", 1)
			sh._sel = a[0].get_slice(":", 2) if a[0].get_slice_count(":") > 2 else (("set:" + String(Profile.BUNDLES[0]["id"])) if sh._cat == "set" else String(Profile.items(sh._cat)[0]["id"]))
			sh._refresh()
	elif a[0].begins_with("coop"):                            # coop (home) | coop:<mode> (my room)
		change_scene_to_file("res://Menu.tscn")
		for i in 10: await process_frame
		var N = root.get_node("Net")
		if a[0].get_slice_count(":") > 1:
			N.host_room()
			if a[0].get_slice(":", 1) != "coop": N.set_opt("mode", a[0].get_slice(":", 1))
		current_scene.add_child(CoopScreen.new())
	elif a[0].begins_with("ws"):                              # ws (창작 마당) | ws:<model|skin|map|gun|effect> (a new item's editor)
		change_scene_to_file("res://Menu.tscn")
		for i in 10: await process_frame
		var ws := WorkshopScreen.new(); current_scene.add_child(ws)
		for i in 5: await process_frame
		if a[0].get_slice_count(":") > 1: ws._open_editor(a[0].get_slice(":", 1), "")
	elif a[0] == "solo":                                      # zombie mode with an AI squad mate: the co-op rules (NetGame) run offline
		C.reset(); C.set_zmode(true)
		root.get_node("Net").solo_start(1, "reg")
	else:
		C.reset(); C.set_zmode(a.size() > 3 and a[3] == "1")
		change_scene_to_file(a[0])
	for i in int(a[1]): await process_frame
	# STEPS="fn=arg;C.prop=val;C!fn=arg;wait=30": calls on the opened editor / screen (else the scene), or on Controls
	var tgt: Node = current_scene
	if a[0].begins_with("ws"):
		tgt = current_scene.get_child(current_scene.get_child_count() - 1)
		if a[0].get_slice_count(":") > 1: tgt = tgt.get_child(tgt.get_child_count() - 1)
	for st in OS.get_environment("STEPS").split(";", false):
		var k: String = st.get_slice("=", 0); var raw: String = st.get_slice("=", 1) if "=" in st else ""
		var v = raw
		if raw.is_valid_int(): v = int(raw)
		elif raw.is_valid_float(): v = float(raw)
		elif raw in ["true", "false"]: v = raw == "true"
		elif raw == "{glb}": v = {"path": ProjectSettings.globalize_path("res://assets/guns/ak.glb"), "name": "ak.glb", "size": 100000}
		elif raw.begins_with("{first:"): v = String(Workshop.items(raw.trim_prefix("{first:").trim_suffix("}"))[0]["id"])
		if k.begins_with("N:"):                              # N:<ClassName>.fn=arg | N:<ClassName>.@prop=val : the first node of that class
			var cn: String = k.substr(2).get_slice(".", 0); var mem: String = k.substr(2).get_slice(".", 1)
			var hit: Node = null
			for n in root.find_children("*", "", true, false):
				var sc = n.get_script()
				if sc != null and sc.get_global_name() == cn: hit = n; break
			if hit == null: print("STEP: no node of class ", cn)
			elif mem.begins_with("@"): hit.set(mem.substr(1), v)
			else: hit.callv(mem, [] if raw == "" else [v])
			for i in 4: await process_frame
			continue
		if k == "wait":
			for i in int(v): await process_frame
		elif k.begins_with("C."): C.set(k.substr(2), v)
		elif k.begins_with("C!"): C.callv(k.substr(2), [] if raw == "" else [v])
		elif k.begins_with("%"): tgt.get("_d")[k.substr(1)] = v
		elif k.begins_with("@"): tgt.set(k.substr(1), v)
		else: tgt.callv(k, [] if raw == "" else [v])
		for i in 4: await process_frame
	var seen := {}
	for n in root.find_children("*", "Control", true, false):
		if not (n as Control).is_visible_in_tree(): continue
		for prop in ["text", "placeholder_text", "tooltip_text"]:
			var v = n.get(prop)
			if typeof(v) != TYPE_STRING or v == "": continue
			var shown: String = v if n.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED else TranslationServer.translate(v)
			if _han(shown) and not seen.has(shown) and n.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED:
				seen[shown] = true; print("KO: ", JSON.stringify(shown), "   @ ", str(n.get_path()).right(60))
	if lc == "ko":                      # Korean mode: nothing may come out translated
		var bad := 0
		for n in root.find_children("*", "Control", true, false):
			var v = n.get("text")
			if typeof(v) == TYPE_STRING and v != "" and _han(v) and TranslationServer.translate(v) != v: bad += 1; print("EN IN KO MODE: ", v)
		print("english shown in korean mode: ", bad)
	print("korean left: ", seen.size())
	root.get_viewport().get_texture().get_image().save_png(a[2])
	quit()
