class_name Board
extends RefCounted
## 공유 게시판 (the same board as site/board.html): Supabase PostgREST rpc + storage with the PUBLIC key only.
## Every write goes through the board_* functions of tools/board/schema.sql (lengths, rate limit, passwords are
## checked there). This file: the calls, pictures, and what this phone remembers in user://board.json
## (nickname, my posts with their delete passwords, which posts were received -> which 제작 item).

const URL := "https://bgyattdkmyowuhzlmyzs.supabase.co"
const KEY := "sb_publishable_Yq7f1Ye0dNO3_w7YlgW5Lw__qGA8yBH"          # public (publishable) key, same as the site
const PATH := "user://board.json"
const KINDS := {"map": "맵", "skin": "스킨", "gun": "총", "effect": "이펙트"}
const ERR := {
	"nick": "닉네임은 2~12자로 적어 주세요", "title": "제목은 2~30자로, 링크 없이 적어 주세요",
	"code": "이 작품은 올릴 수 없어요", "img": "사진을 올리지 못했어요", "pw": "다시 시도해 주세요",
	"slow": "잠시 뒤에 다시 올려 주세요 (한 시간에 5개까지)", "full": "오늘은 글이 너무 많이 올라왔어요. 내일 다시 올려 주세요",
	"net": "인터넷 연결을 확인해 주세요",
}
const PIC := Vector2i(960, 540)
const PIC_BYTES := 380000

static var _d := {}
static var _loaded := false
static var _tex := {}             # picture file name -> ImageTexture (this run)

static func url() -> String:
	var e := OS.get_environment("MS_BOARD_URL")          # (tests: a stand-in server)
	return e if e != "" else URL

# ---------------------------------------------------------------- what this phone remembers
static func _load() -> void:
	if _loaded: return
	_loaded = true
	_d = {"nick": "", "mine": [], "got": {}}
	if not FileAccess.file_exists(PATH): return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null: return
	var j = JSON.parse_string(f.get_as_text())
	if j is Dictionary:
		if j.get("nick") is String: _d["nick"] = j["nick"]
		if j.get("mine") is Array: _d["mine"] = j["mine"].filter(func(m): return m is Dictionary and m.has("id") and m.has("pw"))
		if j.get("got") is Dictionary: _d["got"] = j["got"]

static func _save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(_d))

static func nick() -> String:
	_load()
	if String(_d["nick"]) != "": return String(_d["nick"])
	var n := Profile.nick()
	return "" if n == "SOLDIER_01" else n.left(12)

static func set_nick(n: String) -> void:
	_load(); _d["nick"] = n.strip_edges().left(12); _save()

## my posts, newest first: [{id, pw, ws}]
static func mine() -> Array:
	_load()
	var out: Array = _d["mine"].duplicate()
	out.reverse()
	return out

static func my_pw(post: int) -> String:
	_load()
	for m in _d["mine"]: if int(m["id"]) == post: return String(m["pw"])
	return ""

## the post this 제작 item was uploaded as (0 = not on the board)
static func post_of(ws_id: String) -> int:
	_load()
	for m in _d["mine"]: if String(m.get("ws", "")) == ws_id: return int(m["id"])
	return 0

static func add_mine(post: int, pw: String, ws_id: String) -> void:
	_load(); _d["mine"].append({"id": post, "pw": pw, "ws": ws_id}); _save()

static func drop_mine(post: int) -> void:
	_load(); _d["mine"] = _d["mine"].filter(func(m): return int(m["id"]) != post); _save()

## the 제작 item a post was received as ("" = not received, or the item was deleted since)
static func got(post: int) -> String:
	_load()
	var id := String(_d["got"].get(str(post), ""))
	return id if id != "" and not Workshop.get_item(id).is_empty() else ""

static func set_got(post: int, ws_id: String) -> void:
	_load(); _d["got"][str(post)] = ws_id; _save()

# ---------------------------------------------------------------- what goes on the board
## why an item cannot be uploaded ("" = it can)
static func cannot(it: Dictionary) -> String:
	if it.is_empty(): return "작품을 먼저 고르세요"
	var k := String(it.get("kind", ""))
	if k == "model": return "모델은 파일이라 게시판에 올릴 수 없어요"
	if not KINDS.has(k): return "이 작품은 올릴 수 없어요"
	if k == "map":
		var d: Dictionary = it["data"]
		if d.get("models") is Dictionary and not (d["models"] as Dictionary).is_empty(): return "가져온 3D 모델이 들어간 맵은 올릴 수 없어요"
		for o in d.get("objs", []):
			if String(o[0]).begins_with("um_"): return "가져온 3D 모델이 들어간 맵은 올릴 수 없어요"
		if MapCustom.mode_names(d).is_empty(): return "스폰이 없는 맵은 올릴 수 없어요 (플레이할 수 없어요)"
	return ""

## a map's modes as the board shows them ("팀전·폭파", the same words as the site writes)
static func sub_of(it: Dictionary) -> String:
	if String(it.get("kind", "")) != "map": return ""
	var md := MapCustom.modes(it["data"]); var s := []
	for k in [["dm", "데스매치"], ["tdm", "팀전"], ["bomb", "폭파"], ["jump", "점프"], ["zombie", "좀비"]]:
		if md[k[0]]: s.append(k[1])
	return "·".join(s.slice(maxi(0, s.size() - 2)))

## "맵 · 팀전·폭파" (translated)
static func tag_of(p: Dictionary) -> String:
	var t := Lang.t(String(KINDS.get(String(p.get("kind", "")), "")))
	var sub := String(p.get("sub", ""))
	if sub != "": t += " · " + "·".join(Array(sub.split("·")).map(func(x): return Lang.t(String(x))))
	return t

static func ago(iso: String) -> String:
	var t := Time.get_unix_time_from_datetime_string(iso.left(19))
	var m := int((Time.get_unix_time_from_system() - t) / 60.0)
	if m < 1: return Lang.t("방금")
	if m < 60: return Lang.t("%d분 전") % m
	if m < 1440: return Lang.t("%d시간 전") % (m / 60)
	if m < 43200: return Lang.t("%d일 전") % (m / 1440)
	return iso.left(10)

static func _rand(n: int) -> String:
	var cs := "abcdefghijklmnopqrstuvwxyz0123456789"; var s := ""
	var b := Crypto.new().generate_random_bytes(n)
	for i in n: s += cs[b[i] % cs.length()]
	return s

## a picture -> jpg bytes that fit the bucket (<= 960 px, <= 380 KB)
static func jpg(img: Image) -> PackedByteArray:
	img = img.duplicate()
	if img.is_compressed(): img.decompress()
	img.convert(Image.FORMAT_RGB8)
	var k := minf(1.0, float(PIC.x) / float(maxi(img.get_width(), img.get_height())))
	if k < 1.0: img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	var q := 0.86
	var out := img.save_jpg_to_buffer(q)
	while out.size() > PIC_BYTES and q > 0.4:
		q -= 0.12; out = img.save_jpg_to_buffer(q)
	return out

static func image_of(bytes: PackedByteArray) -> Image:
	var img := Image.new()
	if bytes.size() < 12: return null
	var err := ERR_FILE_UNRECOGNIZED
	if bytes[0] == 0xFF and bytes[1] == 0xD8: err = img.load_jpg_from_buffer(bytes)
	elif bytes.slice(0, 4).get_string_from_ascii() == "RIFF": err = img.load_webp_from_buffer(bytes)
	elif bytes[0] == 0x89 and bytes[1] == 0x50: err = img.load_png_from_buffer(bytes)
	return img if err == OK and not img.is_empty() else null

# ---------------------------------------------------------------- calls (host = a node in the tree; it carries the request)
static func _send(host: Node, u: String, headers: PackedStringArray, method: int, body: PackedByteArray) -> Array:
	var h := HTTPRequest.new(); h.timeout = 25.0; host.add_child(h)
	if h.request_raw(u, headers, method, body) != OK:
		h.queue_free(); return [0, PackedByteArray()]
	var r: Array = await h.request_completed
	h.queue_free()
	return [int(r[1]) if int(r[0]) == HTTPRequest.RESULT_SUCCESS else 0, r[3]]

## {ok, data, err}: err is a key of ERR ("net" = no answer), or "missing" when the function is not on the server yet
static func rpc(host: Node, fn: String, args := {}) -> Dictionary:
	var hd := PackedStringArray(["apikey: " + KEY, "Authorization: Bearer " + KEY, "Content-Type: application/json"])
	var r: Array = await _send(host, url() + "/rest/v1/rpc/" + fn, hd, HTTPClient.METHOD_POST, JSON.stringify(args).to_utf8_buffer())
	var code: int = r[0]; var txt: String = (r[1] as PackedByteArray).get_string_from_utf8()
	var j = JSON.parse_string(txt) if txt != "" else null
	if code >= 200 and code < 300: return {"ok": true, "data": j, "err": ""}
	if code == 0: return {"ok": false, "data": null, "err": "net"}
	var msg := String((j as Dictionary).get("message", "")) if j is Dictionary else ""
	if code == 404 or String((j as Dictionary).get("code", "") if j is Dictionary else "") == "PGRST202": return {"ok": false, "data": null, "err": "missing"}
	return {"ok": false, "data": null, "err": msg if ERR.has(msg) else "net"}

static func err_text(e: String) -> String: return Lang.t(String(ERR.get(e, ERR["net"])))

## a post's picture (cached); null when it cannot be loaded
static func picture(host: Node, name: String) -> ImageTexture:
	if name == "": return null
	if _tex.has(name): return _tex[name]
	var r: Array = await _send(host, url() + "/storage/v1/object/public/board/" + name, PackedStringArray(), HTTPClient.METHOD_GET, PackedByteArray())
	if int(r[0]) != 200: return null
	var img := image_of(r[1])
	if img == null: return null
	if _tex.size() > 120: _tex.clear()
	_tex[name] = ImageTexture.create_from_image(img)
	return _tex[name]

## upload an item: {ok, id, err}
static func upload(host: Node, it: Dictionary, title: String, nick_: String, pic: Image) -> Dictionary:
	var why := cannot(it)
	if why != "": return {"ok": false, "err": "code"}
	var code := Workshop.share_code(String(it["id"]))
	if code == "" or code.length() > 400000: return {"ok": false, "err": "code"}
	var name = null
	if pic != null:
		name = _rand(24) + ".jpg"
		var hd := PackedStringArray(["apikey: " + KEY, "Authorization: Bearer " + KEY, "Content-Type: image/jpeg", "Cache-Control: max-age=31536000"])
		var up: Array = await _send(host, url() + "/storage/v1/object/board/" + String(name), hd, HTTPClient.METHOD_POST, jpg(pic))
		if int(up[0]) == 0: return {"ok": false, "err": "net"}
		if int(up[0]) < 200 or int(up[0]) >= 300: return {"ok": false, "err": "img"}
	var pw := _rand(20)
	var r: Dictionary = await rpc(host, "board_post", {"p_kind": String(it["kind"]), "p_sub": sub_of(it), "p_title": title.strip_edges(),
		"p_nick": nick_.strip_edges(), "p_code": code, "p_img": name, "p_pw": pw})
	if not r["ok"]: return {"ok": false, "err": r["err"]}
	var id := int(r["data"]) if (r["data"] is float or r["data"] is int) else 0
	if id <= 0: return {"ok": false, "err": "net"}
	add_mine(id, pw, String(it["id"]))
	set_got(id, String(it["id"]))                       # (my own post: 열기 goes to the original, no copy)
	set_nick(nick_)
	if name != null and pic != null: _tex[String(name)] = ImageTexture.create_from_image(pic)
	return {"ok": true, "id": id, "err": ""}

## receive a post into 제작: {ok, ws, err ("net" / "gone" / "bad")}
static func receive(host: Node, post: int) -> Dictionary:
	var have := got(post)
	if have != "": return {"ok": true, "ws": have, "err": ""}
	var r: Dictionary = await rpc(host, "board_get", {"p_id": post})
	if not r["ok"]: return {"ok": false, "ws": "", "err": "net"}
	if not (r["data"] is Array) or (r["data"] as Array).is_empty(): return {"ok": false, "ws": "", "err": "gone"}
	var id := Workshop.import_code(String(r["data"][0].get("code", "")))
	if id == "": return {"ok": false, "ws": "", "err": "bad"}
	set_got(post, id)
	rpc(host, "board_copied", {"p_id": post})          # (the count; nobody waits for it)
	return {"ok": true, "ws": id, "err": ""}
