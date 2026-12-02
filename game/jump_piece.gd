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
}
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
		if not is_instance_valid(p) or p.editor or not (p.id in ["jp_move", "jp_crumble"]): continue
		if not p._body.has_node("Shape"):
			var s: Array = CODE[p.id]["size"]
			p._body.add_child(p._shape(Vector3(float(s[0]), float(s[1]), float(s[2])), float(s[1])))

## a match starts: forget the last one's pieces
static func reset() -> void:
	all.clear(); hold = false

func _physics_process(dt: float) -> void:
	if editor: return
	_t += dt
	match id:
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
