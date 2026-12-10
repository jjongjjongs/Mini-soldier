class_name MapMemory
## Bots learn the map from the matches people play on it (not a neural net: a record kept per map on this phone).
## Recorded only from what people do: where a person shot a bot from (their spots) and where bots died to people
## (danger), plus which bomb site people's side goes for. At the end of every match the old record fades (x0.933:
## half after 10 matches) and the new one is added. Bots from 정규 up use it: they share out routes so fewer go
## through danger, look toward people's spots, lob grenades at them, and put an extra defender on the site people
## usually attack. LAN: the host's phone runs the bots, so its record is used. 출격 준비 has it on / off and a wipe.

const DIR := "user://memory/"
const CELL := 6.0
const FADE := 0.933
const HOT := 1.5                 # a person's spot counts from this weight on (about 2 recent kills from there)

static var map_id := ""
static var data := {}            # {"n": matches, "s": {cell: w}, "d": {cell: w}, "site": {"A": w, "B": w}}
static var _new := {}            # this match: same layout, added at the end
static var hot: Array = []       # [[pos, weight]] people's spots, strongest first
static var _cell_pos := {}       # cell key -> mean position seen (y included)

static func enabled() -> bool:
	return Controls.bot_learn

static func _key(p: Vector3) -> String:
	return "%d,%d,%d" % [floori(p.x / CELL), floori(p.z / CELL), floori(p.y / 3.0)]

## a remade map keeps its id but gets a new file: what was learnt on the old layout points at walls now
const REV := {"quarter": "quarter_r2", "dockside": "dockside_r2", "facility": "facility_r2", "temple": "temple_r2", "downtown": "downtown_r2", "bazaar": "bazaar_r2", "cell": "cell_r2", "harbor": "harbor_r2", "snipe": "snipe_r2"}
static func _path(id: String) -> String:
	return DIR + String(REV.get(id, id)).validate_filename() + ".json"

static func load_map(id: String) -> Dictionary:
	if not FileAccess.file_exists(_path(id)): return {"n": 0, "s": {}, "d": {}, "site": {}, "pos": {}}
	var t = JSON.parse_string(FileAccess.get_file_as_string(_path(id)))
	if not (t is Dictionary): return {"n": 0, "s": {}, "d": {}, "site": {}, "pos": {}}
	for k in ["s", "d", "site", "pos"]: if not (t as Dictionary).has(k): t[k] = {}
	return t

## a match on this map starts
static func begin(id: String) -> void:
	map_id = id
	data = load_map(id)
	_new = {"s": {}, "d": {}, "site": {}, "pos": {}}
	hot.clear()
	for k in data["s"]:
		if float(data["s"][k]) >= HOT and data["pos"].has(k):
			var a: Array = data["pos"][k]
			hot.append([Vector3(a[0], a[1], a[2]), float(data["s"][k])])
	hot.sort_custom(func(a, b): return a[1] > b[1])

static func _add(bucket: String, p: Vector3, w := 1.0) -> void:
	var k := _key(p)
	_new[bucket][k] = float(_new[bucket].get(k, 0.0)) + w
	var a: Array = _new["pos"].get(k, data["pos"].get(k, [p.x, p.y, p.z]))
	_new["pos"][k] = [lerpf(a[0], p.x, 0.3), lerpf(a[1], p.y, 0.3), lerpf(a[2], p.z, 0.3)]

static func _person(n) -> bool:
	return n != null and is_instance_valid(n) and (n is PlayerBody or n is RemotePlayer)

## a bot died: counts only when a person killed it
static func bot_killed(bot: Node3D, attacker) -> void:
	if map_id == "" or not _person(attacker): return
	_add("d", bot.global_position)
	_add("s", (attacker as Node3D).global_position)

## the side with people on it planted at `site` (planted by a person: counts double)
static func site_taken(site: String, by_person: bool) -> void:
	if map_id == "": return
	_new["site"][site] = float(_new["site"].get(site, 0.0)) + (2.0 if by_person else 1.0)

## the match is over (or left): fade the old record, add this one, save
static func commit() -> void:
	if map_id == "": return
	var any := false
	for b in ["s", "d", "site"]: if not (_new[b] as Dictionary).is_empty(): any = true
	var id := map_id
	map_id = ""
	if not any or not enabled(): data = {}; hot.clear(); return
	for b in ["s", "d", "site"]:
		var m: Dictionary = data[b]
		for k in m.keys():
			m[k] = float(m[k]) * FADE
			if m[k] < 0.05: m.erase(k)
		for k in _new[b]: m[k] = float(m.get(k, 0.0)) + float(_new[b][k])
	for k in _new["pos"]: data["pos"][k] = _new["pos"][k]
	for k in data["pos"].keys():
		if not data["s"].has(k) and not data["d"].has(k): data["pos"].erase(k)
	data["n"] = int(data["n"]) + 1
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(_path(id), FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(data))
	data = {}; hot.clear()                       # (nothing left over for the next map)

static func wipe(id: String) -> void:
	if FileAccess.file_exists(_path(id)): DirAccess.remove_absolute(ProjectSettings.globalize_path(_path(id)))

## for 출격 준비: [matches, danger areas, people's spots]
static func summary(id: String) -> Array:
	var d := load_map(id)
	return [int(d["n"]), d["d"].values().filter(func(w): return float(w) >= HOT).size(), d["s"].values().filter(func(w): return float(w) >= HOT).size()]

# ---- what bots ask (all return "nothing" when off / 신병)
static func active(diff: String) -> bool:
	return enabled() and diff != "rook" and not data.is_empty()

## how dangerous a route is (sum of the danger near its points)
static func route_danger(wp: PackedVector3Array) -> float:
	var s := 0.0
	var dd: Dictionary = data.get("d", {})
	if dd.is_empty(): return 0.0
	var seen := {}
	for p in wp:
		var k := _key(p)
		if seen.has(k): continue
		seen[k] = true
		s += float(dd.get(k, 0.0))
	return s

## the strongest person's spot within r of p (or INF)
static func spot_near(p: Vector3, r: float) -> Vector3:
	for h in hot:
		if (h[0] as Vector3).distance_to(p) < r: return h[0]
	return Vector3.INF

## the site people's side goes for, if they clearly prefer one ("" = no clear habit yet)
static func fav_site() -> String:
	var s: Dictionary = data.get("site", {})
	var a := float(s.get("A", 0.0)); var b := float(s.get("B", 0.0))
	if a + b < 2.5: return ""
	if a > b * 1.6: return "A"
	if b > a * 1.6: return "B"
	return ""
