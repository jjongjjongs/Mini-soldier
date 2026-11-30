class_name Door
extends Node3D
## 제작 · 맵 doors: a fixed frame (the catalogue model) + leaves that move. `open` 0 (shut) .. 1 (fully open).
##  swing  : leaves turn about their hinge (나무문 · 철문 · 양문), 90° at open = 1
##  roll   : the shutter curtain shrinks up into its box (반쯤 = crouch under it)
##  slide  : the bar gate rolls sideways (layer 2: stops bodies, not shots or sight)
##  auto   : two glass panels part when anyone is near and close again
## The player opens / closes the nearest door with the action button; bots open any door they walk into; a 나무문 breaks
## after enough damage. Every change goes to the other phones in the room (Net.door_sync), indexed by build order.

const LEAF_DIR := "res://assets/mapkit/"
static var all: Array = []                 # doors of the current map, in build order (same on every phone)
static var hold := false                   # while the map bakes its navmesh: leaves without colliders (paths go through doors)

var id := ""
var spec := {}
var open := 0.0                            # where it is
var target := 0.0                          # where it is going
var open2 := 0.0                           # 양문: the right leaf (its own start)
var target2 := 0.0
var broken := false
var hp := 0
var editor := false
var _leaves: Array = []                    # [pivot Node3D, body (AnimatableBody3D or null), base yaw]
var _idx := -1

func setup(o: Array, edit: bool) -> Door:
	id = String(o[0]); editor = edit
	spec = MapKit.info(id).get("door", {})
	open = clampf(float(o[8]) if o.size() > 8 else 0.0, 0.0, 1.0); target = open
	open2 = clampf(float(o[9]) if o.size() > 9 else open, 0.0, 1.0); target2 = open2
	hp = int(spec.get("hp", 0))
	return self

func _ready() -> void:
	if not editor:
		_idx = all.size(); all.append(self)
	var leaf_scene: PackedScene = load(LEAF_DIR + id + "_leaf.glb")
	for L in spec.get("leaves", []):
		var pv := Node3D.new(); pv.position = Vector3(float(L[0]), float(L[1]), float(L[2])); add_child(pv)
		var body: AnimatableBody3D = null
		var holder: Node3D = pv
		if not editor:
			body = DoorLeaf.new(); body.door = self; body.sync_to_physics = false
			if spec.get("pass_shots", false): body.collision_layer = 2
			pv.add_child(body); holder = body
		var m: Node3D = leaf_scene.instantiate(); holder.add_child(m)
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			for s in g.mesh.get_surface_count():
				var sm := g.mesh.surface_get_material(s) as StandardMaterial3D
				if sm == null or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.emission_enabled: continue
				var dm := sm.duplicate() as StandardMaterial3D
				dm.albedo_texture = MapKit._grime_tex(); dm.uv1_triplanar = true; dm.uv1_world_triplanar = true; dm.uv1_scale = Vector3.ONE * 0.12
				g.set_surface_override_material(s, dm)
		if body and not hold: body.add_child(_leaf_shape())   # (while the map bakes: no collider yet)
		_leaves.append([pv, body, float(L[3])])
	_apply()

## leaf collider: a box round the closed leaf (from the catalogue), kept in step with the shutter curtain
func _leaf_shape() -> CollisionShape3D:
	var sz: Array = spec.get("leaf_size", [1, 2, 0.1]); var off: Array = spec.get("leaf_off", [0.5, 0])
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = Vector3(float(sz[0]), float(sz[1]), maxf(float(sz[2]), 0.08)); cs.shape = bs
	cs.position = Vector3(float(off[0]), float(spec.get("leaf_ymin", 0.0)) + float(sz[1]) * 0.5, float(off[1]))
	cs.name = "Shape"
	return cs

static func release_all() -> void:
	hold = false
	for d in all:
		if not is_instance_valid(d): continue
		for l in d._leaves:
			if l[1] and not (l[1] as Node).has_node("Shape"): (l[1] as Node).add_child(d._leaf_shape())
		d._apply()

## put every leaf where `open` / `open2` say
func _apply() -> void:
	var kind := String(spec.get("kind", "swing"))
	for i in _leaves.size():
		var pv: Node3D = _leaves[i][0]
		var t := open2 if i == 1 and kind == "swing" else open
		if broken: pv.visible = false
		match kind:
			"swing": pv.rotation.y = deg_to_rad(float(_leaves[i][2])) + (-1.0 if i == 0 else 1.0) * t * PI * 0.5   # both open toward +z
			"roll":
				var k := maxf(1.0 - t, 0.02)
				var vis := pv.get_child(0) as Node3D
				var m: Node3D = vis.get_child(0) if _leaves[i][1] else vis
				m.scale = Vector3(1, k, 1)
				if _leaves[i][1] and (_leaves[i][1] as Node3D).has_node("Shape"):
					var cs := (_leaves[i][1] as Node3D).get_node("Shape") as CollisionShape3D
					var h := float(spec.get("h", 3.0)) * k
					(cs.shape as BoxShape3D).size.y = maxf(h, 0.05); cs.position.y = -h * 0.5
			"slide": pv.position.x = float(spec["leaves"][i][0]) + t * float(spec.get("travel", 3.0))
			"auto": pv.position.x = float(spec["leaves"][i][0]) + (-1.0 if i == 0 else 1.0) * t * float(spec.get("travel", 1.0))

func _physics_process(dt: float) -> void:
	if editor or broken: return
	var sp := float(spec.get("speed", 1.5)) * dt
	var o0 := open; var o20 := open2
	open = move_toward(open, target, sp); open2 = move_toward(open2, target2, sp)
	if spec.get("kind", "") == "auto":                     # opens by itself while anyone stands near it
		target = 1.0 if _someone_near(2.6) else 0.0
	elif target < 0.5 and _bot_near(1.6):                  # a bot walking into a shut door opens it
		set_target(1.0, true)
	if open != o0 or open2 != o20: _apply()

func _someone_near(r: float) -> bool:
	for c in get_tree().get_nodes_in_group("combatant"):
		if c is Node3D and (c as Node3D).global_position.distance_to(global_position) < r: return true
	for c in get_tree().get_nodes_in_group("teammate"):
		if c is Node3D and (c as Node3D).global_position.distance_to(global_position) < r: return true
	return false

func _bot_near(r: float) -> bool:
	if Net.active() and not Net.is_host(): return false      # (the host's bots open doors; the change comes over)
	for c in get_tree().get_nodes_in_group("combatant"):
		if c is BotPlayer and (c as BotPlayer).alive and (c as Node3D).global_position.distance_to(global_position) < r: return true
	return false

## open / shut (both leaves); send=true tells the other phones
func set_target(t: float, send := false) -> void:
	target = t; target2 = t
	if send and Net.active(): Net.door_sync.rpc(_idx, t, broken)

## damage from a shot / grenade (나무문 only)
func damage(d: int) -> void:
	if broken or hp <= 0: return
	hp -= d
	FxCos.burst(get_tree().current_scene, global_position + Vector3(0, 1.1, 0.2), {"n": 6, "size": 0.06, "tex": "core", "vel": Vector2(1.0, 2.5), "grav": Vector3(0, -8, 0), "life": 0.4,
		"ramp": FxCos.ramp([Color(0.62, 0.45, 0.28, 1), Color(0.4, 0.28, 0.16, 0)]), "mat": FxCos.glow_mat("core", false)})
	if hp <= 0:
		break_door()
		if Net.active(): Net.door_sync.rpc(_idx, target, true)

func break_door() -> void:
	if broken: return
	broken = true
	for l in _leaves:
		(l[0] as Node3D).visible = false
		if l[1]: (l[1] as Node3D).queue_free()
	var at := global_position + global_transform.basis * Vector3(0, 1.0, 0.3)
	FxCos.burst(get_tree().current_scene, at, {"n": 28, "size": 0.16, "tex": "core", "vel": Vector2(2.0, 5.0), "grav": Vector3(0, -9, 0), "life": 0.9, "sphere": 0.5,
		"ramp": FxCos.ramp([Color(0.62, 0.45, 0.28, 1), Color(0.42, 0.29, 0.17, 1), Color(0.3, 0.2, 0.12, 0)]), "mat": FxCos.glow_mat("core", false)})
	Sfx.play_at("hit", at, 0.0)

## from another phone
static func remote(idx: int, t: float, br: bool) -> void:
	if idx < 0 or idx >= all.size() or not is_instance_valid(all[idx]): return
	var d: Door = all[idx]
	if br: d.break_door()
	else: d.target = t; d.target2 = t

## the player's door: the nearest one in reach (the action button shows 문 열기 / 문 닫기)
static func nearest(p: Vector3, r := 2.0) -> Door:
	var best: Door = null; var bd := r
	for d in all:
		if not is_instance_valid(d) or d.broken or d.spec.get("kind", "") == "auto": continue
		var dd := (d as Node3D).global_position.distance_to(p)
		if dd < bd: bd = dd; best = d
	return best


## the moving, shootable part of a door
class DoorLeaf extends AnimatableBody3D:
	var door: Door
	func hit(dmg: int, _head := false, _attacker = null) -> void:
		if is_instance_valid(door): door.damage(dmg)
