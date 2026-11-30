class_name Ladder
extends Node3D
## a climbable ladder of any length (제작 · 맵 "사다리", and the one inside the barn): two rails + a rung every 30 cm,
## the rails run 0.9 m past the top and bend over the ledge. Local frame: the ledge / wall is toward -Z, the climber
## stands on the +Z side. A player climbs by pushing toward it (up) / away (down); a bot climbs when its path's next
## point is above it - the navmesh gets a NavigationLink3D from the foot to the ledge top.

const RUNG := 0.3
const CLIMB := 3.0                 # m/s up / down
const ZONE_W := 0.55               # half width of the climbing zone
const ZONE_D := 1.0                # how far out from the ladder plane (capsule radius 0.4 + reach)
const MIN_LEN := 1.0
const MAX_LEN := 10.0

static var all: Array = []         # the ladders of the current match (cleared by the map builder)

var length := 3.0
var col := Color(0.88, 0.52, 0.1)
var nav_link := true

func setup(l: float, c := Color(0, 0, 0, 0), link := true) -> Ladder:
	length = clampf(l, MIN_LEN, MAX_LEN)
	if c.a > 0: col = c
	nav_link = link
	return self

func _ready() -> void:
	name = "Ladder"
	_build_mesh()
	all.append(self)
	if nav_link and length >= 1.0:
		var nl := NavigationLink3D.new(); nl.bidirectional = true
		nl.start_position = Vector3(0, 0.0, 0.9)               # the foot, out in front
		nl.end_position = Vector3(0, length, -0.8)            # on the ledge, past the top
		add_child(nl)

func _exit_tree() -> void: all.erase(self)

func _build_mesh() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := length + 0.9
	for x in [-0.25, 0.25]:
		_box(st, Vector3(x, top * 0.5, 0.22), Vector3(0.06, top, 0.06))                  # rails
		_box(st, Vector3(x, top - 0.03, -0.05), Vector3(0.06, 0.06, 0.6))                 # bent over the ledge
		var z := 1.0
		while z < length:                                                                  # wall brackets
			_box(st, Vector3(x, z, 0.1), Vector3(0.05, 0.05, 0.22)); z += 1.8
	var n := int(round(length / RUNG))
	for k in n: _box(st, Vector3(0, RUNG + k * RUNG, 0.22), Vector3(0.5, 0.045, 0.045))
	st.generate_normals()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.5; m.metallic = 0.4
	mi.material_override = m; add_child(mi)

static func _box(st: SurfaceTool, c: Vector3, s: Vector3) -> void:
	var h := s * 0.5
	var v := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	for f in [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [3, 7, 6, 2], [0, 4, 7, 3], [1, 2, 6, 5]]:
		for i in [0, 1, 2, 0, 2, 3]: st.add_vertex(c + (v[f[i]] as Vector3))

## out of the wall, toward the climber (horizontal, global)
func out_dir() -> Vector3:
	var z := global_transform.basis.z; z.y = 0.0
	return z.normalized()

func top_y() -> float: return global_position.y + length

## feet at p inside this ladder's climbing zone?
func has(p: Vector3) -> bool:
	var l := global_transform.affine_inverse() * p
	return absf(l.x) < ZONE_W and l.z > -0.15 and l.z < ZONE_D and l.y > -0.3 and l.y < length + 0.2

static func at(p: Vector3) -> Ladder:
	for l in all:
		if is_instance_valid(l) and (l as Ladder).has(p): return l
	return null

## one body's climb step: returns true when it is on the ladder this frame (velocity set, no gravity).
## push > 0: toward the ladder (up), < 0: away (down). side: sideways input (m/s).
static func climb(body: CharacterBody3D, push: float, side: Vector3) -> bool:
	var l := at(body.global_position)
	if l == null: return false
	var n := l.out_dir()
	var feet := body.global_position.y
	if body.is_on_floor() and push <= 0.3: return false       # standing at the foot / walking away: just walk
	if feet > l.top_y() - 0.1 and push > 0.3:                 # at the top: step over onto the ledge
		body.velocity = -n * 3.2 + Vector3(0, 1.5, 0); return true
	var vy := 0.0
	if push > 0.3: vy = CLIMB
	elif push < -0.3: vy = -CLIMB
	body.velocity = Vector3(side.x, vy, side.z) - n * 0.4    # hug the rungs
	return true
