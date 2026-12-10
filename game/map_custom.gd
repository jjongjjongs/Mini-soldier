class_name MapCustom
extends MapPlan
## A map made in 제작 · 맵: ground + edge walls of the chosen size, the placed catalogue objects (solid ones collide),
## then the same machinery as the Blender plan maps: crate stairs onto reachable roofs (_auto_routes), the navmesh baked
## from the colliders, MapIntel's cover / chokepoint analysis for the bots, a radar picture, spawns and bomb sites.
## data: {"size": metres, "theme": MapPlan.ENVS key, "objs": [[id, x, y, z, yaw, scale, "#col", solid], ...]}

static var defs := {}            # maps sent by the room host (id -> data)

const THEMES := [["city", "낮"], ["dusk", "노을"], ["old", "흐림"], ["desert", "사막"], ["night", "밤"]]
const SIZES := [40, 60, 80]

var _made := []                 # (nodes of the placed objects, in objs order where made, for the pole arms)
var _made_objs := []
func _made_nodes() -> Array:
	var out := []; var k := 0
	for o in _made_objs:
		if String(o[0]) in ["sp_red", "sp_blue", "sp_ffa", "site_a", "site_b", "sp_zombie", "sp_survivor"]: out.append(null)
		else: out.append(_made[k]); k += 1
	return out

static func def_of(id: String) -> Dictionary:
	if defs.has(id): return defs[id]
	if BuiltinMaps.has(id): return BuiltinMaps.def(id)
	var it := Workshop.get_item(id)
	return it.get("data", {}) if it.get("kind", "") == "map" else {}

## the map's weapon rule: "" 자유 / "sniper" 저격전 / "melee" 칼전 (the built-in 스나전 map is 저격전)
static func rule_of(id: String) -> String:
	if id == "snipe": return "sniper"
	var r := String(def_of(id).get("rule", ""))
	return r if r in ["sniper", "melee"] else ""

## which game modes a map can host (its markers)
static func modes(d: Dictionary) -> Dictionary:
	var c := counts(d)
	return {"tdm": c["sp_red"] > 0 and c["sp_blue"] > 0, "dm": c["sp_ffa"] + c["sp_red"] + c["sp_blue"] >= 2,
		"bomb": c["sp_red"] > 0 and c["sp_blue"] > 0 and c["site_a"] > 0 and c["site_b"] > 0,
		"jump": c["jp_start"] > 0 and c["jp_goal"] > 0, "zombie": c["sp_zombie"] > 0 and c["sp_survivor"] > 0}

## "데스매치", "팀전", "폭파" - the modes a map's markers allow (cards / badges)
static func mode_names(d: Dictionary) -> Array:
	var md := modes(d); var out := []
	for k in [["dm", "데스매치"], ["tdm", "팀전"], ["bomb", "폭파"], ["jump", "점프맵"], ["zombie", "좀비 서바이벌"]]: if md[k[0]]: out.append(Lang.t(k[1]))
	return out

static func counts(d: Dictionary) -> Dictionary:
	var c := {"sp_red": 0, "sp_blue": 0, "sp_ffa": 0, "site_a": 0, "site_b": 0, "jp_start": 0, "jp_check": 0, "jp_goal": 0, "sp_zombie": 0, "sp_survivor": 0}
	for o in d.get("objs", []):
		if c.has(String(o[0])): c[String(o[0])] += 1
	return c

func build_custom(id: String) -> Dictionary:
	var d := def_of(id)
	var D := MapGround.dims(d)
	_hw = D.x * 0.5; _hh = D.y * 0.5; _bx = _hw; _bz = _hh
	var e: Array = ENVS.get(String(d.get("theme", "city")), ENVS["city"])
	_env(e[0], e[1], 1.0, e[2], e[3], e[4], e[5], float(e[6]) if e.size() > 6 else 0.006)
	MapKit.reset(String(d.get("theme", "city")) == "night")
	ModelLib.map_meta = d.get("models", {})          # 내 모델 this phone lacks: grey boxes of their size   # lamps / fires / signs light up at night; water + ladders of this map
	nav.add_child(MapGround.build(d))                # the floor in its size / shape / material, kerb + walls at its edge
	var pts := {"sp_red": [], "sp_blue": [], "sp_ffa": [], "site_a": [], "site_b": [], "sp_survivor": []}
	var zsp := []
	var gates := []                                  # 구역 바리케이드: [node, the wave it opens, the area's name]                                    # 좀비 출현: [centre, radius, what (0 normal / 1 + bosses / 2 bosses only), from wave]
	Door.all.clear(); Door.hold = not MapBuilder.backdrop    # doors: no leaf colliders until the navmesh is baked
	JumpPiece.hold = not MapBuilder.backdrop                 # (moving / crumbling pads: the same)
	var sites := {}                                  # site -> [centre, side length, yaw°] (the marker's size % / turn in the editor)
	for o in d.get("objs", []):
		var k := String(o[0])
		if k.begins_with("site_") and not sites.has(k): sites[k] = [Vector3(float(o[1]), float(o[2]), float(o[3])), SITE * float(o[5]), float(o[4])]
		if k == "sp_zombie":
			zsp.append([Vector3(float(o[1]), float(o[2]) + 0.5, float(o[3])), 2.0 * float(o[5]), int(JumpPiece.pv(o, 8, 0)), int(JumpPiece.pv(o, 12, 1))]); continue
		if pts.has(k): pts[k].append(Vector3(float(o[1]), float(o[2]), float(o[3]))); continue
		var nd := MapKit.make(o); nav.add_child(nd); _made.append(nd)
		if k == "zone_gate": gates.append([nd, MapKit.gate_wave(o), MapKit.gate_name(o)])
	_made_objs = d.get("objs", [])
	nav.add_child(MapKit.wires(_made_objs, _made_nodes()))
	# plan-style lists in plan coordinates (0..S) for _auto_routes' "not next to a spawn" check
	plan = {"name": "custom", "att_spawns": _pc(pts["sp_red"]), "def_spawns": _pc(pts["sp_blue"]), "ffa_spawns": _pc(pts["sp_ffa"])}
	if not MapBuilder.backdrop and not d.get("as_is", false): _auto_routes(2)     # (an imported map stays as it was made: no crate stairs added)
	var bomb: bool = pts["site_a"].size() > 0 and pts["site_b"].size() > 0
	var sa: Vector3 = pts["site_a"][0] if bomb else Vector3.ZERO
	var sb: Vector3 = pts["site_b"][0] if bomb else Vector3.ZERO
	if bomb:
		_site_mark_rot("A", sites["site_a"]); _site_mark_rot("B", sites["site_b"])
	_bake_colliders()
	if not MapBuilder.backdrop: MapIntel.analyze(nav.get_world_3d(), Rect2(-_hw, -_hh, _hw * 2.0, _hh * 2.0))
	Door.release_all(); JumpPiece.release_all()
	if not Door.all.is_empty(): nav.add_child(DoorUse.new())     # the action button opens / shuts the nearest door
	Radar.overview = overview(d)
	var up := func(a: Array) -> Array[Vector3]:
		var r: Array[Vector3] = []
		for p in a: r.append((p as Vector3) + Vector3(0, 1.0, 0))
		return r
	var red: Array[Vector3] = up.call(pts["sp_red"]); var blue: Array[Vector3] = up.call(pts["sp_blue"]); var ffa: Array[Vector3] = up.call(pts["sp_ffa"])
	ffa = ffa + red + blue                           # free-for-all: every spawn the map has ...
	if ffa.is_empty():                               # (no spawn at all - 걸어보기 on a zombie / jump map: start where its players start)
		ffa = up.call(pts["sp_survivor"])
		for o in d.get("objs", []):
			if String(o[0]) == "jp_start": ffa.append(Vector3(float(o[1]), float(o[2]) + 1.3, float(o[3])))
	if ffa.size() < 14 and not d.get("as_is", false): ffa += _open_spots(14 - ffa.size(), ffa)     # ... plus open ground, so 12 players never share 2 spots (an imported map: only the spawns its maker placed)
	if ffa.is_empty(): ffa = [Vector3(0, 1, 0)] as Array[Vector3]
	if red.is_empty(): red = ffa
	if blue.is_empty(): blue = ffa
	var surv: Array[Vector3] = up.call(pts["sp_survivor"])
	var zpos: Array[Vector3] = []
	for z in zsp: zpos.append(z[0])
	var out := {"att": red, "def": blue, "red": red, "blue": blue, "ffa": ffa, "zombie": zpos if not zpos.is_empty() else ffa, "zspawns": zsp,
		"player": surv[0] if not surv.is_empty() else ffa[0], "survivors": surv, "gates": gates, "nav": nav,
		"bounds": Rect2(-_hw, -_hh, _hw * 2.0, _hh * 2.0), "mid": Vector3(0, 0.5, 0)}
	if bomb:
		out["site_a_poly"] = site_poly(sites["site_a"]); out["site_b_poly"] = site_poly(sites["site_b"])
		out["site_a"] = _bbox(out["site_a_poly"]); out["site_b"] = _bbox(out["site_b_poly"])
		out["mid"] = (sa + sb) * 0.5 + Vector3(0, 0.5, 0)
	return out

## free ground away from objects and from the spawns already there (ray down from above on a 5 m grid)
func _open_spots(n: int, have: Array[Vector3]) -> Array[Vector3]:
	var sp := nav.get_world_3d().direct_space_state
	var cands: Array[Vector3] = []
	var x := -_hw + 3.0
	while x <= _hw - 3.0:
		var z := -_hh + 3.0
		while z <= _hh - 3.0:
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 30, z), Vector3(x, -5, z)))
			if h and (h["position"] as Vector3).y < 0.2:
				var clear := true
				for d in [Vector3(1.5, 0, 0), Vector3(-1.5, 0, 0), Vector3(0, 0, 1.5), Vector3(0, 0, -1.5)]:
					var hh := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 30, z) + d, Vector3(x, -5, z) + d))
					if not hh or (hh["position"] as Vector3).y > 0.2: clear = false
				if clear: cands.append(Vector3(x, 1.0, z))
			z += 5.0
		x += 5.0
	var out: Array[Vector3] = []
	while out.size() < n and not cands.is_empty():       # farthest-point picks: spread over the map
		var best := 0; var bd := -1.0
		for i in cands.size():
			var dmin := 1e9
			for q in have + out: dmin = minf(dmin, (q as Vector3).distance_to(cands[i]))
			if have.is_empty() and out.is_empty(): dmin = randf()
			if dmin > bd: bd = dmin; best = i
		out.append(cands[best]); cands.remove_at(best)
	return out

func _pc(a: Array) -> Array:
	return a.map(func(p: Vector3) -> Array: return [p.x + _hw, p.z + _hh])

const SITE := 8.0                 # a bomb site marker at 100 % is 8 x 8 m (50 % = 4 m ... 250 % = 20 m)

## the planting area: a square of side s around c, turned like the marker (yaw° about +Y, as Node3D.rotation)
static func site_poly(st: Array) -> PackedVector2Array:
	var c: Vector3 = st[0]; var h := float(st[1]) * 0.5; var a := deg_to_rad(float(st[2]))
	var out := PackedVector2Array()
	for q in [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]:
		var x: float = q.x * cos(a) + q.y * sin(a); var z: float = -q.x * sin(a) + q.y * cos(a)
		out.append(Vector2(c.x + x, c.z + z))
	return out

static func _bbox(p: PackedVector2Array) -> Rect2:
	var r := Rect2(p[0], Vector2.ZERO)
	for q in p: r = r.expand(q)
	return r

## the site outline on the ground (turned with the area) + its big letter
func _site_mark_rot(letter: String, st: Array) -> void:
	var col := Color(1.0, 0.55, 0.15) if letter == "A" else Color(0.98, 0.78, 0.25)
	var c: Vector3 = st[0] + Vector3(0, 0.06, 0); var s := float(st[1]); var yaw := float(st[2]); var t := 0.25
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	for e in [[Vector3(0, 0, -s * 0.5), Vector3(s, 0.01, t)], [Vector3(0, 0, s * 0.5), Vector3(s, 0.01, t)],
			[Vector3(-s * 0.5, 0, 0), Vector3(t, 0.01, s)], [Vector3(s * 0.5, 0, 0), Vector3(t, 0.01, s)]]:
		box(c + b * (e[0] as Vector3), e[1], col, yaw, false, false)
	var lb := Label3D.new()
	lb.text = letter; lb.font_size = 512; lb.pixel_size = 0.01 * clampf(s / 8.0, 0.6, 1.8)
	lb.modulate = Color(col.r, col.g, col.b, 0.55); lb.outline_size = 0
	lb.rotation_degrees = Vector3(-90, yaw, 0)
	lb.position = c + Vector3(0, 0.03, 0)
	nav.add_child(lb)

func _ground(S: float) -> void:
	var sb := StaticBody3D.new()
	var mi := MeshInstance3D.new(); var pm := BoxMesh.new(); pm.size = Vector3(S + 2.0, 0.2, S + 2.0); mi.mesh = pm
	mi.position.y = -0.1
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.36, 0.35, 0.34); m.roughness = 0.95
	m.albedo_texture = MapKit._grime_tex(); m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE * 0.08
	mi.material_override = m
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = pm.size; cs.shape = bs; cs.position.y = -0.1
	sb.add_child(mi); sb.add_child(cs); nav.add_child(sb)

## radar / card picture: object footprints from above
const OVPX := 6.0
static func overview(d: Dictionary) -> ImageTexture:
	var D := MapGround.dims(d)
	var S := float(maxi(D.x, D.y))                   # (a square picture: the radar centres the map)
	var n := int(S * OVPX)
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.13, 0.14, 0.16))
	var fl := MapGround.floor_color(d).lerp(Color(0.55, 0.55, 0.53), 0.5)
	for py in range(0, n, 2):                        # the ground's shape (2 px steps)
		for px in range(0, n, 2):
			if MapGround.inside(d, px / OVPX - S * 0.5, py / OVPX - S * 0.5): img.fill_rect(Rect2i(px, py, 2, 2), fl)
	for o in d.get("objs", []):
		var id := String(o[0])
		var inf := MapKit.box(o) if not MapKit.info(id).is_empty() else {}
		if inf.is_empty(): continue
		var sz: Array = inf["size"]
		var k := float(o[5]); var SS := MapKit.stretch_of(o) if MapKit.can_stretch(id) else Vector3.ONE
		var hx := float(sz[0]) * k * SS.x * 0.5; var hz := float(sz[2]) * k * SS.z * 0.5
		var yaw := deg_to_rad(float(o[4]))
		var c := Vector2(float(o[1]), float(o[3])) + Vector2(S, S) * 0.5
		var col: Color = Color(0.25, 0.27, 0.3) if float(sz[1]) > 2.5 else Color(0.4, 0.37, 0.33)
		if MapKit.is_marker(id): col = MapKit.MARKERS[id]["col"]
		elif id.begins_with("floor") or id == "ramp": col = Color(0.62, 0.62, 0.6)
		# fill the rotated rectangle
		var ax := Vector2(cos(yaw), -sin(yaw)); var az := Vector2(sin(yaw), cos(yaw))
		var r := maxf(hx, hz) * 1.5
		for py in range(int((c.y - r) * OVPX), int((c.y + r) * OVPX) + 1):
			for px in range(int((c.x - r) * OVPX), int((c.x + r) * OVPX) + 1):
				if px < 0 or py < 0 or px >= n or py >= n: continue
				var q := Vector2(px / OVPX, py / OVPX) - c
				if absf(q.dot(ax)) <= hx and absf(q.dot(az)) <= hz: img.set_pixel(px, py, col)
	return ImageTexture.create_from_image(img)

## the sortie / room card: footprints as rects in 0..100
static func card_rects(d: Dictionary) -> Array:
	var D := MapGround.dims(d); var S := float(maxi(D.x, D.y)); var out := []
	var g := 5.0                                     # the ground's shape: dark where there is none (5 m blocks)
	var gy := -S * 0.5
	while gy < S * 0.5:
		var gx := -S * 0.5
		while gx < S * 0.5:
			if not MapGround.inside(d, gx + g * 0.5, gy + g * 0.5): out.append([(gx + S * 0.5) / S * 100.0, (gy + S * 0.5) / S * 100.0, g / S * 100.0 + 0.3, g / S * 100.0 + 0.3, "#16171a"])
			gx += g
		gy += g
	for o in d.get("objs", []):
		var inf := MapKit.box(o) if not MapKit.info(String(o[0])).is_empty() else {}
		if inf.is_empty() or String(o[0]).begins_with("floor"): continue
		var sz: Array = inf["size"]; var k := float(o[5])
		var rot := int(round(float(o[4]) / 90.0)) % 2 != 0
		var SS := MapKit.stretch_of(o) if MapKit.can_stretch(String(o[0])) else Vector3.ONE
		var w := float(sz[2]) * SS.z * k if rot else float(sz[0]) * SS.x * k; var h := float(sz[0]) * SS.x * k if rot else float(sz[2]) * SS.z * k
		var x := (float(o[1]) + S * 0.5 - w * 0.5) / S * 100.0; var y := (float(o[3]) + S * 0.5 - h * 0.5) / S * 100.0
		var col := "#" + ((MapKit.MARKERS[String(o[0])]["col"] as Color).to_html(false) if MapKit.is_marker(String(o[0])) else ("40444a" if float(sz[1]) > 2.5 else "6a6258"))
		out.append([x, y, w / S * 100.0, h / S * 100.0, col])
	return out
