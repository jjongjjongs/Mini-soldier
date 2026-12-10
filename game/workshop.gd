class_name Workshop
extends RefCounted
## 제작 (workshop): things the player makes - skins, effects, guns, maps. Kept on the phone in
## user://workshop.json. Each item: {id "ws_<time>", kind, name, t (unix time), data}.
## A share code is the item (kind, name, data) as gzip'd JSON in base64: "MS1-...". Paste it on another
## phone to get a copy. Colours inside data are "#rrggbb" strings so the JSON survives the trip.

const PATH := "user://workshop.json"
const KINDS := {"skin": "스킨", "effect": "이펙트", "gun": "조립", "map": "맵", "model": "모델"}
const PREFIX := "MS1-"

static var _items: Array = []
static var _loaded := false

static func _load() -> void:
	if _loaded: return
	_loaded = true
	_items = []
	if not FileAccess.file_exists(PATH): return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null: return
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary and d.get("items") is Array:
		for it in d["items"]:
			if it is Dictionary and it.has("id") and it.has("kind"): _items.append(it)

static func _save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"v": 1, "items": _items}))

## newest first; kind "" = all
static func items(kind := "") -> Array:
	_load()
	var out := _items.filter(func(it): return kind == "" or it["kind"] == kind)
	out.sort_custom(func(a, b): return float(a.get("t", 0)) > float(b.get("t", 0)))
	return out

static func get_item(id: String) -> Dictionary:
	_load()
	for it in _items:
		if it["id"] == id: return it
	return {}

static func is_ws(id: String) -> bool: return id.begins_with("ws_")

## save (new when id == "") -> the item's id
static func save_item(kind: String, name: String, data: Dictionary, id := "") -> String:
	_load()
	var it := get_item(id)
	if it.is_empty():
		id = "ws_%d_%d" % [int(Time.get_unix_time_from_system()), randi() % 100000]
		it = {"id": id, "kind": kind}
		_items.append(it)
	it["name"] = name.strip_edges().left(24) if name.strip_edges() != "" else Lang.t(KINDS.get(kind, "작품"))
	it["data"] = data
	it["t"] = Time.get_unix_time_from_system()
	_save()
	return id

static func remove(id: String) -> void:
	_load()
	_items = _items.filter(func(it): return it["id"] != id)
	_save()

static func next_name(kind: String) -> String:
	return Lang.t("내 %s %d") % [Lang.t(KINDS.get(kind, "작품")), items(kind).size() + 1]

# ---------------------------------------------------------------- share codes
static func share_code(id: String) -> String:
	var it := get_item(id)
	if it.is_empty(): return ""
	var raw := JSON.stringify({"k": it["kind"], "n": it["name"], "d": it["data"]}).to_utf8_buffer()
	return PREFIX + Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_GZIP)) + "~%d" % raw.size()

## a pasted code -> {kind, name, data} or {} when it is not a valid code
static func decode(code: String) -> Dictionary:
	code = code.strip_edges().replace(" ", "").replace("\n", "")
	if not code.begins_with(PREFIX): return {}
	code = code.substr(PREFIX.length())
	var cut := code.rfind("~")
	if cut < 0: return {}
	var n := int(code.substr(cut + 1))
	if n <= 0 or n > 4_000_000: return {}
	var z := Marshalls.base64_to_raw(code.left(cut))
	if z.is_empty(): return {}
	var raw := z.decompress(n, FileAccess.COMPRESSION_GZIP)
	var d = JSON.parse_string(raw.get_string_from_utf8())
	if not (d is Dictionary) or not KINDS.has(String(d.get("k", ""))) or not (d.get("d") is Dictionary): return {}
	return {"kind": String(d["k"]), "name": String(d.get("n", "")).left(24), "data": d["d"]}

## paste -> a new item in my workshop (its id) or "" when the code is broken
static func import_code(code: String) -> String:
	var d := decode(code)
	if d.is_empty() or d["kind"] == "model": return ""          # (a model is a file: it does not fit in a code)
	if d["kind"] == "skin" and not Soldier.CLASSES.has(String(d["data"].get("body", ""))): return ""
	return save_item(d["kind"], d["name"], d["data"])

# ---------------------------------------------------------------- skins
## the parts of a character that can be painted (material name -> label); only those the body has
const PARTS := [
	["R_Uniform", "옷"], ["R_Sleeve", "소매"], ["R_Gear", "조끼·장비"], ["R_Gear2", "장비 2"], ["R_Helmet", "헬멧·모자"],
	["R_Boot", "부츠"], ["R_Accent", "포인트"], ["R_Pauldron", "어깨 보호대"], ["R_Ghillie1", "위장망 1"],
	["R_Ghillie2", "위장망 2"], ["R_Ghillie3", "위장망 3"], ["R_Dark", "어두운 부분"], ["R_Lens", "렌즈"],
	["R_Hair", "머리카락"], ["R_Skin", "피부"],
]
const PATTERNS := ["단색", "위장", "디지털", "호랑이", "페이드"]
const PAT_SHADER := [0, 1, 2, 3, 7]          # -> skin.gdshader pattern

## skin data {"body", "parts": {mat: {"c", "c2", "p", "s"}}} -> the Soldier.skin dict
## (solid part -> Color, patterned part -> {c1, c2, pat, sc})
static func skin_mats(data: Dictionary) -> Dictionary:
	var out := {}
	var parts = data.get("parts", {})
	if not (parts is Dictionary): return out
	for k in parts:
		var p = parts[k]
		if not (p is Dictionary): continue
		var c := Color.from_string(String(p.get("c", "#808080")), Color.GRAY)
		var pat := clampi(int(p.get("p", 0)), 0, PATTERNS.size() - 1)
		if pat == 0: out[String(k)] = c
		else: out[String(k)] = {"c1": c, "c2": Color.from_string(String(p.get("c2", "#303030")), Color.DIM_GRAY),
			"pat": PAT_SHADER[pat], "sc": clampf(float(p.get("s", 1.0)), 0.3, 3.0)}
	return out

## the Soldier.skin dict of a skin id (shop item or a workshop skin)
static func mats_of(skin_id: String) -> Dictionary:
	if is_ws(skin_id): return skin_mats(get_item(skin_id).get("data", {}))
	return Profile.skin_mats(skin_id)
