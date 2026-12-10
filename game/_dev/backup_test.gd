extends SceneTree
## 설정 › 데이터 내보내기 / 불러오기, through the real settings buttons:
## export -> delete this install's data (like a fresh app) -> import (two taps) ; pictures out_1..5.png
## -- <out prefix>   (MS_IMPORT_DIR = where the zip goes; LANGC=en for English; MS_OLD_APP=1 shows the moved notice)
func _initialize() -> void: _run()
func _btn(n: Node, t: String) -> Button:
	if n is Button and (n as Button).text == t: return n
	for c in n.get_children():
		var r := _btn(c, t)
		if r: return r
	return null
func _shot(p: String) -> void:
	for i in 6: await process_frame
	root.get_texture().get_image().save_png(p)
func _wipe(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for f in d.get_files(): d.remove(f)
	for s in d.get_directories(): _wipe(dir + "/" + s); d.remove(s)
func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	await process_frame
	var C = root.get_node("Controls"); var L = root.get_node("Lang"); var S = root.get_node("Settings")
	var lc := "en" if OS.get_environment("LANGC") == "en" else "ko"
	C.lang = lc; L.use(lc); C.save_settings()
	change_scene_to_file("res://Menu.tscn")
	for i in 12: await process_frame
	await _shot(out + "_0.png")
	var later := _btn(current_scene, "나중에")
	if later: later.pressed.emit()
	S.open(); await _shot(out + "_1.png")
	_btn(S, "내보내기").pressed.emit(); await _shot(out + "_2.png")
	print("export msg: ", S._data_msg.text, " | coins ", Missions.coins(), " nick ", Profile.nick(), " ws ", Workshop.items().size())
	# fresh install: no files, nothing cached
	for f in Backup.FILES: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	for d in Backup.DIRS: _wipe("user://" + d)
	Profile._loaded = false; Missions._loaded = false; Workshop._loaded = false; ModelLib.reload()
	S.close(); reload_current_scene()
	for i in 12: await process_frame
	print("after wipe: coins ", Missions.coins(), " nick ", Profile.nick(), " ws ", Workshop.items().size())
	await _shot(out + "_3.png")
	later = _btn(current_scene, "나중에")
	if later: later.pressed.emit()
	S.open()
	_btn(S, "불러오기").pressed.emit(); await _shot(out + "_4.png")
	print("confirm msg: ", S._data_msg.text)
	_btn(S, "덮어쓰기").pressed.emit()
	for i in 12: await process_frame
	await _shot(out + "_5.png")
	print("import msg: ", S._data_msg.text, " | coins ", Missions.coins(), " nick ", Profile.nick(), " ws ", Workshop.items().size())
	S.close(); await _shot(out + "_6.png")
	quit()
