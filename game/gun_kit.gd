class_name GunKit
## 제작 · 조립: guns assembled from Blender parts (assets/guns/parts, tools/blender/build_gunparts.py).
## A custom gun is a workshop item "ws_..." of kind "gun": {"base": a primary weapon id (its stats),
## "parts": {slot: part id}, "c_main": furniture colour, "c_acc": point colour, "name"}.
## The parts mount on fixed sockets (parts.json), so the grip / foregrip / butt anchors the hands use are
## known for every combination and measured the same way as the concept guns ([from-butt, height] / length).

const DIR := "res://assets/guns/parts/"
const SLOTS := [["rc", "몸체"], ["hg", "총열덮개"], ["mz", "총구"], ["st", "개머리판"], ["sg", "조준기"], ["mg", "탄창"], ["fg", "앞손잡이"]]
const OPTIONS := {
	"rc": [["rc_ar", "돌격형"], ["rc_smg", "소형"], ["rc_heavy", "중형"]],
	"hg": [["hg_short", "짧은"], ["hg_rail", "레일"], ["hg_long", "긴 탄색"]],
	"mz": [["mz_flash", "소염기"], ["mz_supp", "소음기"], ["mz_long", "긴 총열"]],
	"st": [["st_collapse", "접이식"], ["st_skeleton", "스켈레톤"], ["st_fold", "와이어"]],
	"sg": [["sg_iron", "가늠쇠"], ["sg_dot", "도트"], ["sg_holo", "홀로"], ["sg_scope", "스코프"]],
	"mg": [["mg_curve", "곡선"], ["mg_straight", "일자"], ["mg_drum", "드럼"]],
	"fg": [["fg_none", "없음"], ["fg_vert", "수직"], ["fg_angle", "경사"]],
}
const DEFAULT := {"base": "m4", "parts": {"rc": "rc_ar", "hg": "hg_rail", "mz": "mz_flash", "st": "st_collapse", "sg": "sg_dot", "mg": "mg_curve", "fg": "fg_vert"},
	"c_main": "#c2a26f", "c_acc": "#3c6fd8", "name": "내 총"}

static var defs := {}            # other players' guns (from the room entry)
static var _meta := {}
static var _spec_cache := {}

static func meta() -> Dictionary:
	if _meta.is_empty():
		var f := FileAccess.open(DIR + "parts.json", FileAccess.READ)
		if f: _meta = JSON.parse_string(f.get_as_text())
	return _meta

static func is_custom(id: String) -> bool: return id.begins_with("ws_")

static func def_of(id: String) -> Dictionary:
	if defs.has(id): return defs[id]
	var it := Workshop.get_item(id)
	if it.get("kind", "") != "gun": return {}
	var d: Dictionary = it["data"].duplicate()
	d["name"] = it["name"]
	return d

static func part(d: Dictionary, slot: String) -> String:
	var p := String(d.get("parts", {}).get(slot, DEFAULT["parts"][slot]))
	return p if p == "fg_none" or meta().has(p) else String(DEFAULT["parts"][slot])

static func _v(a) -> Vector2: return Vector2(float(a[0]), float(a[1]))

## where each part sits (x along the gun, z up; Blender metres) + the hand anchors
static func layout(d: Dictionary) -> Dictionary:
	var M := meta()
	var rc: Dictionary = M[part(d, "rc")]; var hg: Dictionary = M[part(d, "hg")]; var st: Dictionary = M[part(d, "st")]
	var pos := {}
	pos[part(d, "rc")] = Vector2.ZERO
	var hp := _v(rc["front"]); pos[part(d, "hg")] = hp
	pos[part(d, "mz")] = hp + _v(hg["end"])
	var sp := _v(rc["rear"]); pos[part(d, "st")] = sp
	pos[part(d, "sg")] = _v(rc["top"])
	pos[part(d, "mg")] = _v(rc["mag"])
	var fg := part(d, "fg")
	var fore := hp + _v(hg["fore"])
	if fg != "fg_none":
		pos[fg] = hp + _v(hg["fg"])
		fore = pos[fg] + _v(M[fg]["fore"])
	var bb := Rect2(); var first := true
	for p in pos:
		var b: Array = M[p]["bb"]
		var r := Rect2(Vector2(float(b[0]), float(b[2])) + pos[p], Vector2(float(b[1]) - float(b[0]), float(b[3]) - float(b[2])))
		bb = r if first else bb.merge(r); first = false
	return {"pos": pos, "grip": _v(rc["grip"]), "fore": fore, "butt": sp + _v(st["butt"]), "bb": bb, "vfore": fg == "fg_vert"}

## the Soldier.WEAPONS-style entry (length, anchors) of a custom gun
static func spec(id: String) -> Dictionary:
	var d := def_of(id)
	if d.is_empty(): return {}
	var key := id + JSON.stringify(d.get("parts", {}))
	if _spec_cache.has(key): return _spec_cache[key]
	var lo := layout(d)
	var bb: Rect2 = lo["bb"]
	var L := bb.size.x; var zc := bb.get_center().y
	var fr := func(p: Vector2) -> Array: return [snappedf((p.x - bb.position.x) / L, 0.001), snappedf((p.y - zc) / L, 0.001)]
	var s := {"len": snappedf(L, 0.001), "kind": "long", "butt": fr.call(lo["butt"]), "grip": fr.call(lo["grip"]), "fore": fr.call(lo["fore"]), "fp": 0.8}
	if lo["vfore"]: s["vfore"] = true
	_spec_cache[key] = s
	return s

## the gun's model: a concept gun's glb, or the parts of a custom gun put together (muzzle +X, like the glbs)
static func model(id: String) -> Node3D:
	if not is_custom(id) or def_of(id).is_empty():
		var wid := id if ResourceLoader.exists("res://assets/guns/%s.glb" % id) else "m4"
		var g: Node3D = (load("res://assets/guns/%s.glb" % wid) as PackedScene).instantiate()
		if wid == "medic": MediPulse.dress(g, Profile.wlevel("medic"))         # 3 / 4 capsules, gold at Lv5 (my level)
		return g
	return build(def_of(id))

static func build(d: Dictionary) -> Node3D:
	var root := Node3D.new(); root.name = "CustomGun"
	var lo := layout(d)
	var cm := Color.from_string(String(d.get("c_main", DEFAULT["c_main"])), Color.TAN)
	var ca := Color.from_string(String(d.get("c_acc", DEFAULT["c_acc"])), Color.WHITE)
	var mats := {}
	for p in lo["pos"]:
		var n: Node3D = (load(DIR + p + ".glb") as PackedScene).instantiate()
		var v: Vector2 = lo["pos"][p]
		n.position = Vector3(v.x, v.y, 0.0)
		root.add_child(n)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			for s in m3.mesh.get_surface_count():
				var src := m3.mesh.surface_get_material(s) as StandardMaterial3D
				if src == null or not src.resource_name in ["G_Tan", "G_Accent"]: continue
				if not mats.has(src.resource_name):
					var dm := src.duplicate() as StandardMaterial3D
					dm.albedo_color = cm if src.resource_name == "G_Tan" else ca
					mats[src.resource_name] = dm
				m3.set_surface_override_material(s, mats[src.resource_name])
	return root

## stats: the base weapon's, under the gun's own name
static func stats(id: String) -> Dictionary:
	var d := def_of(id)
	var base := String(d.get("base", "m4"))
	if not Weapons.W.has(base) or int(Weapons.W[base]["slot"]) != 0 or Weapons.W[base].get("zombie", false): base = "m4"
	var w: Dictionary = Weapons.W[base].duplicate()
	w["name"] = String(d.get("name", "내 총")); w["base"] = base; w["custom"] = true
	w["desc"] = Lang.t("제작 총 · 성능은 %s 기준. %s") % [Lang.t(String(Weapons.W[base]["name"])), Lang.t(String(Weapons.W[base]["desc"]))]
	return w

## my custom guns that are in a loadout (id -> data with name), for the room entry
static func mine_in(ids: Array) -> Dictionary:
	var out := {}
	for id in ids:
		if is_custom(String(id)) and not def_of(String(id)).is_empty(): out[String(id)] = def_of(String(id))
	return out
