extends SceneTree
## 제작 › 공유 게시판 through the real buttons (Menu -> 제작 -> 게시판에 올리기 / 공유 게시판 › -> 받기 ...).
## -- <out prefix>    MS_BOARD_URL = the board server (tests: the stand-in), MS_GALLERY_DIR = pictures folder
var out := ""
var n := 0
func _initialize() -> void: _run()
func _btn(nd: Node, t: String) -> Button:
	if nd is Button and (nd as Button).text == t and (nd as Button).is_visible_in_tree(): return nd
	for i in range(nd.get_child_count() - 1, -1, -1):
		var r := _btn(nd.get_child(i), t)
		if r: return r
	return null
func _find(nd: Node, cls: String) -> Node:
	if nd.get_script() and nd.get_script().get_global_name() == cls: return nd
	for i in range(nd.get_child_count() - 1, -1, -1):
		var r := _find(nd.get_child(i), cls)
		if r: return r
	return null
func _wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0: await process_frame
func _shot(name: String) -> void:
	for i in 4: await process_frame
	root.get_texture().get_image().save_png("%s_%02d_%s.png" % [out, n, name]); n += 1
func _press(t: String, from: Node = null) -> bool:
	var b := _btn(from if from else root, t)
	if b == null: print("NO BUTTON: ", t); return false
	if b.disabled: print("DISABLED: ", t); return false
	b.pressed.emit(); return true
func _run() -> void:
	out = OS.get_cmdline_user_args()[0]
	create_timer(280.0).timeout.connect(func() -> void: print("WATCHDOG"); quit())
	await process_frame
	var C = root.get_node("Controls"); var L = root.get_node("Lang")
	var lc := "en" if OS.get_environment("LANGC") == "en" else "ko"
	C.lang = lc; L.use(lc); C.save_settings()
	# things to upload: the first playable map, an effect, + a skin and a gun made here
	var ids := {}
	for it in Workshop.items("map"):
		if Board.cannot(it) == "" and (it["data"].get("objs", []) as Array).size() > 10: ids["map"] = it["id"]
	for it in Workshop.items("effect"): ids["effect"] = it["id"]
	for it in Workshop.items("skin"): if String(it["name"]) == "게시판 시험 스킨": ids["skin"] = it["id"]
	for it in Workshop.items("gun"): if String(it["name"]) == "게시판 시험 총": ids["gun"] = it["id"]
	if not ids.has("skin"): ids["skin"] = Workshop.save_item("skin", "게시판 시험 스킨", {"body": "heavy", "parts": {"R_Uniform": {"c": "#b89a5a", "c2": "#5a4a2a", "p": 1, "s": 1.0}, "R_Gear": {"c": "#3a3f2c"}, "R_Helmet": {"c": "#8a7444"}}})
	if not ids.has("gun"): ids["gun"] = Workshop.save_item("gun", "게시판 시험 총", GunKit.DEFAULT.duplicate(true))
	var blocked := Workshop.items("model")
	if blocked.size(): print("model cannot: ", Board.cannot(blocked[0]))
	for it in Workshop.items("map"):
		if Board.cannot(it) != "": print("map cannot: ", it["name"], " -> ", Board.cannot(it)); break
	change_scene_to_file("res://Menu.tscn")
	await _wait(1.0)
	var later := _btn(current_scene, "나중에")
	if later: later.pressed.emit()
	_press("제작")
	await _wait(0.5)
	var ws = _find(root, "WorkshopScreen")
	if ws == null: print("NO WORKSHOP"); quit(); return
	ws._kind = "map"; ws._sel = ids["map"]; ws._refresh()
	await _shot("workshop")
	if lc != "ko":
		_press("게시판에 올리기", ws); await _wait(2.0); await _shot("en_upload")
		_press("취소"); await _wait(1.0); await _shot("en_list")
		var bs0 = _find(root, "BoardScreen")
		if bs0._grid.get_child_count() > 0: bs0._grid.get_child(0).pressed.emit(); await _wait(1.0); await _shot("en_post")
		quit(); return
	if OS.get_environment("MODE") == "report":            # someone else's post: 신고; a server without board_list2: newest only
		Board.mine(); Board._d["mine"] = []; Board._d["got"] = {}
		_press("공유 게시판 ›", ws); await _wait(3.0)
		var bsr = _find(root, "BoardScreen")
		print("sort ok: ", bsr._sort_ok, " cards ", bsr._grid.get_child_count())
		_press("최신순 ▾", bsr); await _wait(1.5); await _shot("r_sort")
		bsr._grid.get_child(0).pressed.emit(); await _wait(0.8)
		_press("신고"); await _wait(0.2); await _shot("r_ask"); _press("한 번 더 누르기"); await _wait(1.5); await _shot("r_reported")
		quit(); return
	if OS.get_environment("MODE") == "live":              # the real board: post one map, see it, receive it, delete it
		Board.set_nick("시험대원")
		ws._kind = "map"; ws._sel = ids["map"]; ws._refresh(); await process_frame
		_press("게시판에 올리기", ws); await _wait(2.5)
		_press("올리기"); await _wait(8.0); await _shot("live_list")
		var bl = _find(root, "BoardScreen")
		print("live mine: ", Board.mine().size(), " cards ", bl._grid.get_child_count(), " sort ok ", bl._sort_ok)
		Board._d["got"] = {}
		bl._grid.get_child(0).pressed.emit(); await _wait(2.5); await _shot("live_post")
		var n0 := Workshop.items().size()
		_press("받기"); await _wait(4.0); await _shot("live_got")
		print("live received: ", Workshop.items().size() - n0, " name ", Workshop.items()[0]["name"], " same data ", JSON.stringify(Workshop.items()[0]["data"]) == JSON.stringify(Workshop.get_item(ids["map"])["data"]))
		_press("내 글 삭제"); await _wait(0.3); _press("한 번 더 누르기"); await _wait(6.0); await _shot("live_deleted")
		print("live after delete: mine ", Board.mine().size(), " cards ", bl._grid.get_child_count())
		quit(); return
	if OS.get_environment("MODE") == "livesort":          # the real board: two posts, the older one received -> first in 받은 순; both deleted
		Board.set_nick("시험대원")
		if Board.mine().is_empty():
			for k in ["map", "effect"]:
				ws._kind = k; ws._sel = ids[k]; ws._refresh(); await process_frame
				_press("게시판에 올리기", ws); await _wait(2.5)
				_press("올리기"); await _wait(8.0)
				_press("‹ 제작"); await _wait(0.3)
		Board._d["got"] = {}
		_press("공유 게시판 ›", ws); await _wait(5.0)
		var bq = _find(root, "BoardScreen")
		var first := func() -> String:
			for l in bq._grid.get_child(0).get_children(): if l is Label: return (l as Label).text
			return "?"
		print("sort ok ", bq._sort_ok, " cards ", bq._grid.get_child_count(), " newest first: ", first.call())
		var mc: Node = null
		for c in bq._grid.get_children():
			for l in c.get_children(): if l is Label and (l as Label).text == String(Workshop.get_item(ids["map"])["name"]): mc = c
		_press("받기", mc)
		await _wait(5.0)
		_press("최신순 ▾", bq); await _wait(5.0); await _shot("sort_top")
		print("받은 순 first: ", first.call(), " sort ", bq._sort)
		_press("받은 순 ▾", bq); await _wait(5.0); await _shot("sort_new")
		print("최신순 first: ", first.call(), " sort ", bq._sort)
		for i in 2:
			_press("내 글", bq) if not bq._mine else null
			await _wait(5.0)
			if bq._grid.get_child_count() == 0: break
			bq._grid.get_child(0).pressed.emit(); await _wait(1.0)
			_press("내 글 삭제"); await _wait(0.3); _press("한 번 더 누르기"); await _wait(6.0)
		print("after delete: mine ", Board.mine().size())
		quit(); return
	# upload one of each kind (the upload dialog comes up on the board screen)
	for k in ["map", "skin", "gun", "effect"]:
		ws._kind = k; ws._sel = ids[k]; ws._refresh(); await process_frame
		_press("게시판에 올리기", ws)
		await _wait(2.0)
		await _shot("upload_" + k)
		if k == "map":
			_press("다시 찍기"); await _wait(1.5); await _shot("upload_map_again")
			_press("갤러리에서 고르기"); await _wait(2.0); await _shot("gallery")
			_press("닫기"); await _wait(0.3)
		if k == "skin":
			_press("갤러리에서 고르기"); await _wait(2.0)
			var bs1 = _find(root, "BoardScreen")
			var grid := bs1.get_child(bs1.get_child_count() - 1).get_child(0).get_child(3).get_child(0) as GridContainer   # gallery modal > panel > scroll > grid
			(grid.get_child(1) as Button).pressed.emit(); await _wait(0.5); await _shot("upload_skin_gallery_pic")
			_press("다시 찍기"); await _wait(1.5)
		if k == "map":
			_press("올리기"); await _wait(0.3); await _shot("upload_no_nick")
			var bsx = _find(root, "BoardScreen")
			var les := bsx.get_child(bsx.get_child_count() - 1).get_child(0).get_children().filter(func(c): return c is LineEdit)
			(les[1] as LineEdit).text = "시험대원"
		_press("올리기")
		await _wait(2.5)
		await _shot("after_upload_" + k)
		_press("‹ 제작"); await _wait(0.3)
	print("mine: ", Board.mine())
	Board._d["got"] = {}; Board._save()                  # (as another phone would see them: nothing received yet)
	# the board
	_press("공유 게시판 ›", ws); await _wait(2.5)
	var bs = _find(root, "BoardScreen")
	await _shot("list")
	_press("맵", bs); await _wait(1.5); await _shot("list_map")
	_press("전체", bs); await _wait(1.0)
	bs._search.text = "스킨"; bs._set_q(); await _wait(1.5); await _shot("search")
	bs._search.text = ""; bs._set_q(); await _wait(1.5)
	# a post: receive, use
	var rows: Array = []
	for c in bs._grid.get_children(): rows.append(c)
	print("cards: ", rows.size())
	var before := Workshop.items().size()
	var map_card: Button = null
	for c in rows:
		for l in c.get_children(): if l is Label and (l as Label).text == String(Workshop.get_item(ids["map"])["name"]): map_card = c
	map_card.pressed.emit(); await _wait(1.0); await _shot("post")
	_press("받기", bs.get_child(bs.get_child_count() - 1)); await _wait(2.0); await _shot("post_got")
	print("items before ", before, " after ", Workshop.items().size())
	_press("코드 복사"); await _wait(1.0); await _shot("copied")
	print("clipboard is a code: ", DisplayServer.clipboard_get().begins_with("MS1-"), " same as mine: ", DisplayServer.clipboard_get() == Workshop.share_code(ids["map"]))
	_press("바로 플레이"); await _wait(1.5); await _shot("play")
	var so = _find(root, "SortieScreen")
	print("sortie: ", so != null, " kind ", so.kind if so else "", " map ", C.sel_map, " = received ", Workshop.get_item(C.sel_map).get("name", "?"))
	if so: so.queue_free()
	await _wait(0.3)
	_press("닫기"); await _wait(0.3)
	# card button of a skin: 받기 then 바로 장착
	for c in bs._grid.get_children():
		for l in c.get_children():
			if l is Label and (l as Label).text == "게시판 시험 스킨":
				_press("받기", c); await _wait(2.0)
				c.pressed.emit(); await _wait(1.0); _press("바로 장착"); await _wait(0.5); await _shot("skin_equip")
				_press("닫기"); await _wait(0.3)
	# sort: most received first
	_press("최신순 ▾", bs); await _wait(1.5); await _shot("sort_top")
	var first := ""
	for l in bs._grid.get_child(0).get_children(): if l is Label and first == "": first = (l as Label).text
	print("top sort first card: ", first, " | sort ok ", bs._sort_ok)
	# my posts, delete one
	_press("내 글", bs); await _wait(6.0); await _shot("mine")
	var cnt: int = bs._grid.get_child_count()
	bs._grid.get_child(0).pressed.emit(); await _wait(0.8)
	_press("내 글 삭제"); await _wait(0.3); await _shot("delete_ask")
	_press("한 번 더 누르기"); await _wait(3.0); await _shot("deleted")
	print("mine cards ", cnt, " -> ", bs._grid.get_child_count(), " | saved mine ", Board.mine().size())
	# report someone's post (not mine: forget one of mine first)
	var m: Array = Board.mine()
	if m.size():
		Board.drop_mine(int(m[0]["id"]))
		_press("내 글", bs); await _wait(3.0)
		for c in bs._grid.get_children():
			if c is Button: (c as Button).pressed.emit(); break
		await _wait(0.8); await _shot("post_other")
		_press("신고"); await _wait(0.2); _press("한 번 더 누르기"); await _wait(1.0); await _shot("reported")
	# 받음 · 열기 -> the workshop selects it
	_press("닫기"); await _wait(0.3)
	_press("✓ 받음 · 열기", bs); await _wait(0.8); await _shot("opened_in_workshop")
	print("workshop selected: ", Workshop.get_item(ws._sel).get("name", "?"), " kind ", Workshop.get_item(ws._sel).get("kind", "?"))
	quit()
