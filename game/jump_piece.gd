class_name JumpPiece
extends Node3D
## 제작 · 맵 › 점프맵 pieces with behaviour (built here, not from a model):
##   jp_bounce   점프대        - anyone landing on it is thrown up (~5 m)
##   jp_move     움직이는 발판 - goes back and forth: 좌우 / 앞뒤 / 위아래, distance and time of one round trip set in
##                               the editor (o[8] axis 0/1/2, o[9] seconds, o[12] metres)
##   jp_crumble  부서지는 발판 - shakes when stood on, falls away, comes back a few seconds later
##   jp_start / jp_check / jp_goal   시작 · 체크포인트 · 골 - pads the 점프맵 mode reads (timer, respawn, finish)
## Same pieces in every mode (a deathmatch map can have bounce pads). The moving / crumbling ones get no collider
## until the map's navmesh is baked (bots don't plan over things that move away), like door leaves.

const CODE := {
	"jp_bounce": {"name": "점프대", "cat": "점프맵", "col": Color("3a8dff"), "size": [2.2, 0.4, 2.2]},
	"jp_move": {"name": "움직이는 발판", "cat": "점프맵", "col": Color("9b6cf0"), "size": [2.4, 0.5, 2.4]},
	"jp_crumble": {"name": "부서지는 발판", "cat": "점프맵", "col": Color("ffd23c"), "size": [2.2, 0.5, 2.2]},
	"jp_start": {"name": "시작", "cat": "점프맵", "col": Color("2fbf5b"), "size": [3.0, 0.3, 3.0]},
	"jp_check": {"name": "체크포인트", "cat": "점프맵", "col": Color("ff9a3c"), "size": [3.0, 0.3, 3.0]},
	"jp_goal": {"name": "골", "cat": "점프맵", "col": Color("ffc83a"), "size": [3.0, 0.3, 3.0]},
	"jp_gear": {"name": "톱니바퀴 (도는 발판)", "cat": "점프맵", "col": Color("e0a040"), "size": [3.6, 0.45, 3.6]},
	"jp_kill": {"name": "빨간 바닥 (닿으면 탈락)", "cat": "점프맵", "col": Color("ff2a1a"), "size": [2.4, 0.12, 0.7]},
	"jp_spin": {"name": "회전 막대", "cat": "점프맵", "col": Color("3cc6c0"), "size": [6.4, 1.2, 6.4]},
	"jp_blink": {"name": "깜빡이 발판", "cat": "점프맵", "col": Color("ff5fa8"), "size": [2.0, 0.4, 2.0]},
	"jp_conv": {"name": "컨베이어", "cat": "점프맵", "col": Color("2c2d33"), "size": [6.0, 0.4, 2.2]},
	"jp_pend": {"name": "진자", "cat": "점프맵", "col": Color("8c8f99"), "size": [2.2, 6.4, 4.2]},
}
## the settings each piece keeps in o[8] (a choice), o[9] (a time / speed) and o[12] (a length) - editor rows + defaults
const PARAMS := {
	"jp_move": {"def": [0, 4.0, 0.0, 0.0, 4.0]},
	"jp_gear": {"def": [0, 6.0, 0.0, 0.0, 0.0], "choice": ["돌기", [[0, "시계"], [1, "반시계"]]], "time": ["한 바퀴", 2.0, 20.0, 0.5, "%.1f초"]},
	"jp_spin": {"def": [0, 3.0, 0.0, 0.0, 5.6], "choice": ["돌기", [[0, "시계"], [1, "반시계"]]], "time": ["한 바퀴", 1.5, 10.0, 0.5, "%.1f초"], "len": ["막대 길이", 3.0, 6.2, 0.2, "%.1fm"]},
	"jp_blink": {"def": [0, 1.5, 0.0, 0.0, 0.0], "choice": ["색 (번갈아 켜짐)", [[0, "분홍"], [1, "파랑"]]], "time": ["바뀌는 간격", 0.6, 4.0, 0.1, "%.1f초"]},
	"jp_conv": {"def": [0, 2.0, 0.0, 0.0, 0.0], "choice": ["미는 방향", [[0, "화살표 쪽"], [1, "반대쪽"]]], "time": ["미는 세기", 0.5, 4.5, 0.25, "%.2fm/초"]},
	"jp_pend": {"def": [0, 2.6, 0.0, 0.0, 55.0], "time": ["한 번 왕복", 1.2, 6.0, 0.2, "%.1f초"], "len": ["흔들림 각도", 20.0, 80.0, 5.0, "%d°"]},
	"jp_goal": {"def": [0, 0.0, 0.0, 0.0, 0.0]},
	"sp_zombie": {"def": [0, 0.0, 0.0, 0.0, 1.0]},
	"zone_gate": {"def": [3, "", 0.0, 0.0, 0.0]},           # (o[8] the wave it opens, o[9] the area's name)          # (a marker: o[8] what comes out, o[12] from which wave; 넓이 = o[5])
}
static func extra(i: String) -> Array: return (PARAMS[i]["def"] as Array).duplicate() if PARAMS.has(i) else []
static func pv(ob: Array, k: int, dflt: float) -> float: return float(ob[k]) if ob.size() > k else dflt
static func _dflt(i: String, k: int) -> float:
	var d: Array = PARAMS.get(i, {}).get("def", [0, 0, 0, 0, 0])
	return float(d[k - 8])

## 골 보상: what the course's maker asks for (o[8] on the goal) and what its pieces allow -
## difficulty points from the hazards on the course, its length and the height climbed
const TIERS := [["보통", 1.0, 0], ["어려움", 1.5, 15], ["매우 어려움", 2.0, 30], ["극악", 3.0, 50]]
const HAZARD := {"jp_kill": 2.0, "jp_spin": 3.0, "jp_pend": 3.0, "jp_blink": 2.0, "jp_gear": 2.0, "jp_conv": 1.0, "jp_move": 1.0, "jp_crumble": 1.0, "jp_bounce": 0.5}
static func difficulty(objs: Array) -> Dictionary:
	var pts := 0.0; var lo := INF; var hi := -INF; var start := Vector3.ZERO; var goal := Vector3.ZERO; var checks := []
	for o2 in objs:
		var i := String(o2[0])
		pts += float(HAZARD.get(i, 0.0))
		if is_code(i):
			var y := float(o2[2]); lo = minf(lo, y); hi = maxf(hi, y)
		var at := Vector3(float(o2[1]), float(o2[2]), float(o2[3]))
		match i:
			"jp_start": start = at
			"jp_goal": goal = at
			"jp_check": checks.append(at)
	var L := 0.0; var cur := start; var left := checks.duplicate()
	while not left.is_empty():
		left.sort_custom(func(a, b): return cur.distance_to(a) < cur.distance_to(b))
		L += cur.distance_to(left[0]); cur = left[0]; left.pop_front()
	L += cur.distance_to(goal)
	var climb := maxf(0.0, hi - lo) if hi > lo else 0.0
	var score := pts + L / 10.0 + climb / 3.0
	var top := 0
	for t in TIERS.size():
		if score >= float(TIERS[t][2]): top = t
	return {"score": score, "max": top, "hazard": pts, "len": L, "climb": climb}

## a player touched a 빨간 바닥 (the 점프맵 mode sends them back to their checkpoint)
static var killed := false
const BOUNCE_V := 14.0             # (jump is 8: 1.6 m; this ~4.9 m)
const SHAKE := 0.8
const GONE := 4.0
const AXIS := 8                    # o[8]: 0 좌우 · 1 위아래 · 2 앞뒤
const PERIOD := 9                  # o[9]: seconds for there and back
const DIST := 12                   # o[12]: metres
static var all: Array = []         # this match's pieces, in build order
static var hold := false           # while the map bakes its navmesh: movers / crumbling tiles without colliders

var id := ""
var editor := false
var o: Array = []
var _body: PhysicsBody3D
var _mesh: Node3D
var _area: Area3D
var _t := 0.0
var _state := 0                    # crumble: 0 solid · 1 shaking · 2 gone
var _st := 0.0
var _a := Vector3.ZERO             # mover: start (local to the parent) and the far end
var _b := Vector3.ZERO
var _arm: PhysicsBody3D            # spin bar / pendulum weight
var _arm_size := Vector3.ZERO
var _arm_at := Vector3.ZERO
var _hit: Area3D
var _arrows: Array = []
var _hit_cd := {}

static func is_code(i: String) -> bool: return CODE.has(i)
static func move_dist(ob: Array) -> float: return float(ob[DIST]) if ob.size() > DIST else 4.0
static func move_period(ob: Array) -> float: return float(ob[PERIOD]) if ob.size() > PERIOD and float(ob[PERIOD]) > 0.5 else 4.0
static func move_axis(ob: Array) -> int: return int(ob[AXIS]) if ob.size() > AXIS else 0

func setup(ob: Array, edit: bool) -> JumpPiece:
	id = String(ob[0]); o = ob; editor = edit
	return self

func _mat(c: Color, glow := 0.0, a := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(c.r, c.g, c.b, a); m.roughness = 0.55
	if a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = glow
	return m

func _box(parent: Node, top: float, size: Vector3, c: Color, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm
	mi.material_override = _mat(c, glow); mi.position = Vector3(0, top - size.y * 0.5, 0); parent.add_child(mi)
	var rim := MeshInstance3D.new(); var rb := BoxMesh.new(); rb.size = Vector3(size.x + 0.04, 0.07, size.z + 0.04); rim.mesh = rb
	rim.material_override = _mat(c.darkened(0.4)); rim.position = Vector3(0, top - 0.035, 0); mi.add_child(rim)
	rim.position = Vector3(0, size.y * 0.5 - 0.035, 0)
	return mi

func _cyl(parent: Node, at: Vector3, r: float, h: float, c: Color, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = h; mi.mesh = cm
	mi.material_override = _mat(c, glow); mi.position = at; parent.add_child(mi); return mi

func _shape(size: Vector3, top: float) -> CollisionShape3D:
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = size; cs.shape = bs
	cs.position = Vector3(0, top - size.y * 0.5, 0); cs.name = "Shape"; return cs

func _ready() -> void:
	if not editor: all.append(self)
	var c: Color = CODE[id]["col"]
	if o.size() > 6 and String(o[6]) != "": c = Color.from_string(String(o[6]), c)
	var s: Array = CODE[id]["size"]
	var size := Vector3(float(s[0]), float(s[1]), float(s[2]))
	match id:
		"jp_move":
			_body = AnimatableBody3D.new(); (_body as AnimatableBody3D).sync_to_physics = true
			add_child(_body)
			_mesh = _box(_body, size.y, size, c, 0.15)
			for k in [-1, 1]:                                   # arrows on top: which way it goes
				var ar := _box(_body, size.y + 0.03, Vector3(0.5, 0.04, 0.16), Color.WHITE)
				ar.position = Vector3(0.65 * k, size.y + 0.01, 0)
			var dir := _dir()
			_a = Vector3.ZERO; _b = dir * move_dist(o)
			if editor:                                          # where it goes: a ghost at the far end + the track
				var gh := MeshInstance3D.new(); var gb := BoxMesh.new(); gb.size = size; gh.mesh = gb
				gh.material_override = _mat(c, 0.0, 0.3); gh.position = _b + Vector3(0, size.y * 0.5, 0); add_child(gh)
				var tr := MeshInstance3D.new(); var tb := BoxMesh.new(); tb.size = Vector3(0.06, 0.06, 0.06) + dir.abs() * move_dist(o); tr.mesh = tb
				tr.material_override = _mat(Color(1, 0.3, 0.2), 0.6); tr.position = _b * 0.5 + Vector3(0, size.y * 0.5, 0); add_child(tr)
			elif not hold: _body.add_child(_shape(size, size.y))
		"jp_crumble":
			_body = StaticBody3D.new(); add_child(_body)
			_mesh = _box(_body, size.y, size, c)
			for k in 5:                                         # cracks
				var cr := _box(_mesh, 0.0, Vector3(randf_range(0.5, 1.2), 0.02, 0.05), c.darkened(0.6))
				cr.position = Vector3(randf_range(-0.6, 0.6), size.y * 0.5 + 0.005, randf_range(-0.6, 0.6)); cr.rotation.y = randf() * PI
			if not editor and not hold: _body.add_child(_shape(size, size.y))
		"jp_bounce":
			_body = StaticBody3D.new(); add_child(_body)
			_mesh = _cyl(_body, Vector3(0, 0.15, 0), 1.1, 0.3, Color(0.18, 0.19, 0.22))
			_cyl(_body, Vector3(0, 0.33, 0), 0.92, 0.06, c, 0.6)
			for k in 8:
				var a := TAU * k / 8.0
				_cyl(_body, Vector3(cos(a) * 1.0, 0.2, sin(a) * 1.0), 0.05, 0.3, Color(0.9, 0.9, 0.9))
			if not editor: _body.add_child(_shape(Vector3(2.2, 0.36, 2.2), 0.36))
		"jp_gear":                                              # a cog that turns: ride it round
			_body = AnimatableBody3D.new(); (_body as AnimatableBody3D).sync_to_physics = true; add_child(_body)
			_mesh = _cyl(_body, Vector3(0, 0.225, 0), 1.6, 0.45, c, 0.1)
			_cyl(_body, Vector3(0, 0.46, 0), 0.35, 0.04, c.darkened(0.5))
			for k in 12:
				var a := TAU * k / 12.0
				var tooth := _box(_body, 0.45, Vector3(0.36, 0.45, 0.4), c.darkened(0.25)); tooth.position = Vector3(cos(a) * 1.68, 0.225, sin(a) * 1.68); tooth.rotation.y = -a
			for k in 3:                                           # spokes: you can see it turn
				var sp := _box(_body, 0.47, Vector3(2.8, 0.03, 0.14), c.darkened(0.45)); sp.rotation.y = PI * k / 3.0
			var cs := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = 1.75; cy.height = 0.45; cs.shape = cy; cs.position.y = 0.225; cs.name = "Shape"
			_body.add_child(cs)
		"jp_kill":                                              # a glowing red strip: touch it = back to the checkpoint
			_body = StaticBody3D.new(); add_child(_body)
			_mesh = _box(_body, size.y, size, c, 1.4)
			_body.add_child(_shape(size, size.y))
		"jp_spin":                                              # a round deck with a bar sweeping over it: jump it
			_body = StaticBody3D.new(); add_child(_body)
			_mesh = _cyl(_body, Vector3(0, -0.25, 0), 3.2, 0.5, c, 0.05)
			_cyl(_body, Vector3(0, 0.55, 0), 0.22, 1.1, Color(0.22, 0.23, 0.27))
			var cs := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = 3.2; cy.height = 0.5; cs.shape = cy; cs.position.y = -0.25; _body.add_child(cs)
			var post := CollisionShape3D.new(); var pc := CylinderShape3D.new(); pc.radius = 0.22; pc.height = 1.1; post.shape = pc; post.position.y = 0.55; _body.add_child(post)
			_arm = AnimatableBody3D.new(); (_arm as AnimatableBody3D).sync_to_physics = true; add_child(_arm)
			var L := pv(o, 12, 5.6)
			var bar := _box(_arm, 0.82, Vector3(L, 0.32, 0.32), Color(0.95, 0.2, 0.25), 0.5)
			bar.position.y = 0.66
			_arm.add_child(_shape(Vector3(L, 0.32, 0.32), 0.82)); _arm_size = Vector3(L, 0.32, 0.32); _arm_at = Vector3(0, 0.66, 0)
		"jp_blink":                                             # on / off by turns (pink and blue swap)
			_body = StaticBody3D.new(); add_child(_body)
			if int(pv(o, 8, 0)) == 1 and (o.size() <= 6 or String(o[6]) == ""): c = Color("3c8dff")
			_mesh = _box(_body, size.y, size, c, 0.35)
			_body.add_child(_shape(size, size.y))
		"jp_conv":                                              # a belt that carries you (arrows = the way it goes)
			var sb := StaticBody3D.new(); _body = sb; add_child(sb)
			_mesh = _box(_body, size.y, size, c)
			var sgn := 1.0 if int(pv(o, 8, 0)) == 0 else -1.0
			for k in 6:
				var ar := _box(_body, size.y + 0.02, Vector3(0.12, 0.03, 0.9), Color(1, 0.82, 0.2), 0.7)
				ar.position = Vector3(-2.5 + k * 1.0, size.y + 0.005, 0); ar.rotation.y = 0.0
				var tip := _box(ar, 0.0, Vector3(0.45, 0.03, 0.12), Color(1, 0.82, 0.2), 0.7); tip.position = Vector3(0.18 * sgn, 0.0, 0.34); tip.rotation.y = -0.7 * sgn
				var tip2 := _box(ar, 0.0, Vector3(0.45, 0.03, 0.12), Color(1, 0.82, 0.2), 0.7); tip2.position = Vector3(0.18 * sgn, 0.0, -0.34); tip2.rotation.y = 0.7 * sgn
				_arrows.append(ar)
			sb.add_child(_shape(size, size.y))
		"jp_pend":                                              # a frame with a weight swinging across the way: get past it
			_body = StaticBody3D.new(); add_child(_body)
			for z in [-1.9, 1.9]:
				var po := _box(_body, 6.2, Vector3(0.22, 6.2, 0.22), c); po.position = Vector3(0, 3.1, z)
				_body.add_child(_shape(Vector3(0.22, 6.2, 0.22), 6.2)); _body.get_child(_body.get_child_count() - 1).position = Vector3(0, 3.1, z)
			var beam := _box(_body, 6.4, Vector3(0.3, 0.3, 4.2), c.darkened(0.2)); beam.position = Vector3(0, 6.25, 0)
			_mesh = beam
			_arm = AnimatableBody3D.new(); (_arm as AnimatableBody3D).sync_to_physics = true; _arm.position = Vector3(0, 6.1, 0); add_child(_arm)
			var rod := _box(_arm, 0.0, Vector3(0.12, 4.6, 0.12), Color(0.3, 0.3, 0.33)); rod.position = Vector3(0, -2.3, 0)
			var bob := _box(_arm, 0.0, Vector3(1.3, 1.3, 1.3), Color(0.55, 0.56, 0.62)); bob.position = Vector3(0, -5.0, 0)
			_arm.add_child(_shape(Vector3(1.3, 1.3, 1.3), -4.35)); _arm_size = Vector3(1.3, 1.3, 1.3); _arm_at = Vector3(0, -5.0, 0)
		_:                                                      # start / checkpoint / goal: a flat pad, a pole and a flag
			_body = StaticBody3D.new(); add_child(_body)
			_mesh = _cyl(_body, Vector3(0, 0.15, 0), 1.5, 0.3, c, 0.25)
			_cyl(self, Vector3(1.1, 1.6, -1.1), 0.05, 2.6, Color(0.92, 0.92, 0.9))
			var fl := MeshInstance3D.new(); var fb := BoxMesh.new(); fb.size = Vector3(0.9, 0.55, 0.04); fl.mesh = fb
			fl.material_override = _mat(c, 0.4); fl.position = Vector3(0.62, 2.6, -1.1); add_child(fl)
			if id == "jp_goal":
				var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 1.2; tm.outer_radius = 1.42; ring.mesh = tm
				ring.material_override = _mat(c, 0.8); ring.rotation_degrees = Vector3(90, 0, 0); ring.position = Vector3(0, 1.9, 0); add_child(ring)
			var lb := Label3D.new(); lb.text = {"jp_start": "START", "jp_check": "CHECK", "jp_goal": "GOAL"}[id]
			lb.font_size = 56; lb.pixel_size = 0.012; lb.outline_size = 12; lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			lb.modulate = c.lightened(0.4); lb.position = Vector3(0, 3.2, 0); add_child(lb)
			if not editor: _body.add_child(_shape(Vector3(3.0, 0.3, 3.0), 0.3))
	if not editor and hold and id in ["jp_gear", "jp_spin", "jp_blink", "jp_pend", "jp_conv"]:
		for b in [_body, _arm]:                                 # (no colliders for the navmesh bake: bots don't plan over them)
			if b: b.set_meta("layer", b.collision_layer); b.collision_layer = 0
	if not editor and _arm:                                     # what the bar / the weight hits gets knocked away
		_hit = Area3D.new(); _hit.collision_layer = 0; _hit.collision_mask = 0xFFFFFFFF
		var hcs := CollisionShape3D.new(); var hb := BoxShape3D.new(); hb.size = _arm_size + Vector3(0.35, 0.35, 0.35); hcs.shape = hb; hcs.position = _arm_at
		_hit.add_child(hcs); _arm.add_child(_hit)
	if not editor and id == "jp_kill":
		_area = Area3D.new(); _area.collision_layer = 0; _area.collision_mask = 0xFFFFFFFF
		var kcs := CollisionShape3D.new(); var kb := BoxShape3D.new(); kb.size = Vector3(size.x * 0.98, 0.3, size.z * 0.98); kcs.shape = kb
		kcs.position = Vector3(0, size.y + 0.1, 0); _area.add_child(kcs); add_child(_area)
	if editor and id == "jp_spin":                              # the editor shows where the bar sweeps
		var ring := MeshInstance3D.new(); var tm := TorusMesh.new()
		var L2 := pv(o, 12, 5.6) * 0.5; tm.inner_radius = L2 - 0.06; tm.outer_radius = L2; ring.position.y = 0.66
		ring.mesh = tm; ring.material_override = _mat(Color(1, 0.3, 0.2), 0.6, 0.6); add_child(ring)
	if not editor and id in ["jp_bounce", "jp_crumble"]:        # who is on it (a thin box just over the top)
		_area = Area3D.new(); _area.collision_layer = 0; _area.collision_mask = 0xFFFFFFFF
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(size.x * 0.95, 0.5, size.z * 0.95); cs.shape = bs
		cs.position = Vector3(0, size.y + 0.25, 0); _area.add_child(cs); add_child(_area)

## the mover's direction in its parent's space (the piece's own yaw applies: 좌우 = its x, 앞뒤 = its z)
func _dir() -> Vector3:
	match move_axis(o):
		1: return Vector3.UP
		2: return Vector3.BACK
	return Vector3.RIGHT

## after the navmesh bake: the movers and crumbling tiles get their colliders
static func release_all() -> void:
	hold = false
	for p in all:
		if not is_instance_valid(p) or p.editor: continue
		for b in [p._body, p._arm]:
			if b and b.has_meta("layer"): b.collision_layer = int(b.get_meta("layer")); b.remove_meta("layer")
		if not (p.id in ["jp_move", "jp_crumble"]): continue
		if not p._body.has_node("Shape"):
			var s: Array = CODE[p.id]["size"]
			p._body.add_child(p._shape(Vector3(float(s[0]), float(s[1]), float(s[2])), float(s[1])))

## a match starts: forget the last one's pieces
static func reset() -> void:
	all.clear(); hold = false

## knocked by a bar / a weight: thrown away from it (players get a shove, others a push)
func _knock(b: Node3D, from: Vector3) -> void:
	var k := b.get_instance_id()
	if float(_hit_cd.get(k, 0.0)) > _t: return
	_hit_cd[k] = _t + 0.5
	var d := b.global_position - from; d.y = 0.0
	if d.length() < 0.05: d = Vector3.RIGHT
	var v := d.normalized() * 9.0 + Vector3(0, 4.0, 0)
	if b.get("shove") != null: b.set("shove", v); (b as CharacterBody3D).velocity.y = 4.0
	elif b is CharacterBody3D: (b as CharacterBody3D).velocity = v
	if b is PlayerBody: Sfx.play("hit"); Controls.add_shake(0.4)

func _physics_process(dt: float) -> void:
	if editor: return
	_t += dt
	match id:
		"jp_gear":
			_body.rotation.y = (-1.0 if int(pv(o, 8, 0)) == 0 else 1.0) * TAU * _t / maxf(pv(o, 9, 6.0), 0.5)
		"jp_spin":
			_arm.rotation.y = (-1.0 if int(pv(o, 8, 0)) == 0 else 1.0) * TAU * _t / maxf(pv(o, 9, 3.0), 0.5)
			for b in _hit.get_overlapping_bodies():
				if b is CharacterBody3D: _knock(b, global_position)
		"jp_pend":
			_arm.rotation.z = deg_to_rad(pv(o, 12, 55.0)) * sin(TAU * _t / maxf(pv(o, 9, 2.6), 0.5))
			for b in _hit.get_overlapping_bodies():
				if b is CharacterBody3D: _knock(b, _hit.global_position)
		"jp_blink":
			var per := maxf(pv(o, 9, 1.5), 0.3)
			var ph := fmod(_t + 1000.0, per * 2.0)
			var on := (ph < per) == (int(pv(o, 8, 0)) == 0)
			var left := per - fmod(ph, per)
			var cs := _body.get_node_or_null("Shape") as CollisionShape3D
			if cs and cs.disabled == on: cs.set_deferred("disabled", not on)
			var m := (_mesh as MeshInstance3D).material_override as StandardMaterial3D
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color.a = (1.0 if left > 0.35 or fmod(_t * 10.0, 1.0) < 0.5 else 0.45) if on else 0.18
		"jp_conv":
			var sgn := 1.0 if int(pv(o, 8, 0)) == 0 else -1.0
			var spd := pv(o, 9, 2.0)
			(_body as StaticBody3D).constant_linear_velocity = global_basis.x.normalized() * sgn * spd
			for ar in _arrows: (ar as Node3D).position.x = fposmod((ar as Node3D).position.x + 2.5 + sgn * spd * dt, 6.0) - 2.5
		"jp_kill":
			for b in _area.get_overlapping_bodies():
				if b is PlayerBody: killed = true
		"jp_move":
			var k := 0.5 - 0.5 * cos(TAU * _t / move_period(o))
			_body.position = _a.lerp(_b, k)
		"jp_bounce":
			for b in _area.get_overlapping_bodies():
				if b is CharacterBody3D and (b as CharacterBody3D).velocity.y <= 0.5 and (b as Node3D).global_position.y > global_position.y + 0.1:
					(b as CharacterBody3D).velocity.y = BOUNCE_V
					if b is PlayerBody: Sfx.play("ui")
		"jp_crumble":
			match _state:
				0:
					for b in _area.get_overlapping_bodies():
						if b is CharacterBody3D and (b as CharacterBody3D).is_on_floor(): _state = 1; _st = SHAKE; break
				1:
					_st -= dt
					_mesh.position.x = randf_range(-0.05, 0.05); _mesh.position.z = randf_range(-0.05, 0.05)
					if _st <= 0.0:
						_state = 2; _st = GONE; _body.visible = false
						if _body.has_node("Shape"): (_body.get_node("Shape") as CollisionShape3D).set_deferred("disabled", true)
				2:
					_st -= dt
					if _st <= 0.0 and _area.get_overlapping_bodies().filter(func(b): return b is CharacterBody3D).is_empty():
						_state = 0; _body.visible = true; _mesh.position = Vector3(0, _mesh.position.y, 0)
						if _body.has_node("Shape"): (_body.get_node("Shape") as CollisionShape3D).set_deferred("disabled", false)
