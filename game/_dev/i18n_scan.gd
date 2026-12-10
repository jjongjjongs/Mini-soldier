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
	else:
		C.reset(); C.set_zmode(a.size() > 3 and a[3] == "1")
		change_scene_to_file(a[0])
	for i in int(a[1]): await process_frame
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
