class_name Harpoon
extends Node3D
## 작살총 round: a barbed spear that flies fast and nearly flat, goes through up to `pierce` zombies (each one takes
## the hit and is pinned - held in place - for `pin` s), and sticks into the first wall / floor it meets, quivering.
## A thin cable runs back to the gun while it flies.
const SPEED := 55.0
const GRAV := 2.5
var vel := Vector3.ZERO
var by: Node
var dmg := 160.0
var pierce := 3
var pin := 2.0
var _ex: Array[RID] = []
var _hit := {}
var _stuck := false
var _t := 0.0
var _life := 0.0
var _cable: MeshInstance3D
var _from := Vector3.ZERO

static func fire(parent: Node, at: Vector3, dir: Vector3, shooter: Node) -> Harpoon:
	var h := Harpoon.new(); h.vel = dir.normalized() * SPEED; h.by = shooter; h._from = at
	if shooter is CollisionObject3D: h._ex = [(shooter as CollisionObject3D).get_rid()]
	parent.add_child(h); h.global_position = at
	h.look_at(at + dir, Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.RIGHT)
	return h

func _ready() -> void:
	var steel := StandardMaterial3D.new(); steel.albedo_color = Color(0.72, 0.74, 0.78); steel.metallic = 0.8; steel.roughness = 0.3
	var shaft := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.011; cm.bottom_radius = 0.011; cm.height = 0.9; cm.radial_segments = 8
	cm.material = steel; shaft.mesh = cm; shaft.rotation_degrees = Vector3(90, 0, 0); shaft.position = Vector3(0, 0, 0.3); add_child(shaft)
	var tip := MeshInstance3D.new(); var tm := CylinderMesh.new(); tm.top_radius = 0.0; tm.bottom_radius = 0.03; tm.height = 0.12; tm.radial_segments = 8
	tm.material = steel; tip.mesh = tm; tip.rotation_degrees = Vector3(-90, 0, 0); tip.position = Vector3(0, 0, -0.2); add_child(tip)
	for s in [-1.0, 1.0]:                                # barbs
		var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.008, 0.008, 0.08); bm.material = steel; b.mesh = bm
		b.position = Vector3(0.022 * s, 0, -0.1); b.rotation_degrees = Vector3(0, -28.0 * s, 0); add_child(b)
	_cable = MeshInstance3D.new(); var cb := CylinderMesh.new(); cb.top_radius = 0.004; cb.bottom_radius = 0.004; cb.height = 1.0; cb.radial_segments = 4
	var cmat := StandardMaterial3D.new(); cmat.albedo_color = Color(0.85, 0.75, 0.2); cmat.roughness = 0.6; cb.material = cmat; _cable.mesh = cb
	_cable.top_level = true; add_child(_cable)
	for c in get_children(): if c is GeometryInstance3D: (c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _physics_process(dt: float) -> void:
	_life += dt
	if _stuck:
		_t += dt
		if _t < 0.4: rotation.z = sin(_t * 70.0) * 0.05 * (1.0 - _t / 0.4)     # quiver
		if _t > 0.25: _cable.visible = false
		if _t > 6.0: queue_free()
		return
	if _life > 2.0: queue_free(); return
	vel.y -= GRAV * dt
	var to := global_position + vel * dt
	var space := get_world_3d().direct_space_state
	for k in 6:                                          # a few zombies can be in this one step
		var q := PhysicsRayQueryParameters3D.create(global_position, to); q.exclude = _ex; q.collision_mask = 1
		var h := space.intersect_ray(q)
		if h.is_empty(): break
		var col = h["collider"]
		if Allies.passes(by, col):                       # through the shooter's teammates
			_ex.append((col as CollisionObject3D).get_rid()); continue
		if col is Node3D and col.has_method("hit") and not _hit.has(col) and col != by:
			_hit[col] = true
			col.hit(int(dmg * Controls.dmg_mult), false, by)
			if col.has_method("knock"): col.knock(vel.normalized() * 2.5, pin)      # pinned: shoved a step and held
			if col.has_method("bleed_at"): col.bleed_at(h["position"])
			Fx.hitmarker(); Sfx.play_at("harpoon_hit", h["position"], -2.0)
			_ex.append((col as CollisionObject3D).get_rid())
			if _hit.size() >= pierce:
				_stick(h["position"], col); return
			continue
		if col is Node3D and col.has_method("hit"):
			_ex.append((col as CollisionObject3D).get_rid()); continue
		_stick(h["position"], null); return
	look_at(to, Vector3.UP if absf(vel.normalized().y) < 0.95 else Vector3.RIGHT)
	global_position = to
	_draw_cable()

func _stick(at: Vector3, into: Node) -> void:
	var d := vel.normalized()
	global_position = at - d * 0.05
	look_at(global_position + d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT)
	if into is Node3D:                                   # the last one carries it
		var gt := global_transform; get_parent().remove_child(self); (into as Node3D).add_child(self); global_transform = gt
	_stuck = true
	Sfx.play_at("harpoon_hit", at, 0.0)
	_draw_cable()

func _draw_cable() -> void:
	var a := _from; var b := global_position + global_transform.basis.z * 0.7
	var L := a.distance_to(b)
	if L < 0.05: _cable.visible = false; return
	_cable.visible = true
	var mid := (a + b) * 0.5; var dir := (b - a) / L
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var x := up.cross(dir).normalized(); var z := x.cross(dir)
	_cable.global_transform = Transform3D(Basis(x, dir * L, z), mid)
