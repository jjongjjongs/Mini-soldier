class_name Allies
## 같은 편끼리 몸이 부딪히지 않게 (collision exceptions between allied bodies: they walk through each other,
## shots and sight rays still hit), and the third-person camera's view: characters never pull the camera in,
## and any character right in front of the lens is hidden while it is there.

const GROUPS := ["combatant", "coop_ai", "teammate", "zombie"]

static func _bodies(tree: SceneTree) -> Array:
	var out := []
	for g in GROUPS:
		for n in tree.get_nodes_in_group(g):
			if n is CharacterBody3D and is_instance_valid(n) and not out.has(n): out.append(n)
	return out

static func allied(a: Node, b: Node) -> bool:
	if a.is_in_group("zombie") or b.is_in_group("zombie"): return false
	if Controls.zmode: return true                      # 좀비 모드: every survivor is on one side
	var ta = a.get("team"); var tb = b.get("team")
	return ta != null and tb != null and int(ta) >= 0 and int(ta) == int(tb)

## intersect_ray that flies on through `me`'s own side (a teammate between you and the enemy doesn't soak the shot / block sight)
static func ray(space: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D, me: Node) -> Dictionary:
	for i in 8:
		var h := space.intersect_ray(q)
		if h.is_empty(): return h
		var c = h.collider
		if c is CharacterBody3D and c != me and allied(me, c):
			var ex: Array[RID] = q.exclude; ex.append((c as CollisionObject3D).get_rid()); q.exclude = ex
			continue
		return h
	return {}

## a projectile / blast from `me` flies on through this body (one of `me`'s own side)
static func passes(me: Node, c) -> bool:
	return me != null and is_instance_valid(me) and c is CharacterBody3D and c != me and allied(me, c)

## a thrown / fired physics body (grenade) doesn't bounce off `me`'s teammates
static func ignore_by(body: PhysicsBody3D, me: Node) -> void:
	if me == null or not is_instance_valid(me) or not body.is_inside_tree(): return
	for b in _bodies(body.get_tree()):
		if passes(me, b): body.add_collision_exception_with(b)

## RIDs of `me` and its teammates (a throw preview / ray that ignores them)
static func own_side(me: CollisionObject3D) -> Array[RID]:
	var out: Array[RID] = [me.get_rid()]
	for b in _bodies(me.get_tree()):
		if passes(me, b): out.append((b as CollisionObject3D).get_rid())
	return out

## (re)apply the exceptions between every allied pair (cheap: a dozen bodies; teams can change between rounds)
static func refresh(tree: SceneTree) -> void:
	var bs := _bodies(tree)
	for i in bs.size():
		var a: CharacterBody3D = bs[i]
		for j in range(i + 1, bs.size()):
			var b: CharacterBody3D = bs[j]
			var have := a.get_collision_exceptions().has(b)
			if allied(a, b):
				if not have: a.add_collision_exception_with(b); b.add_collision_exception_with(a)
			elif have:
				a.remove_collision_exception_with(b); b.remove_collision_exception_with(a)

## RIDs of every character (the camera's wall ray goes through them)
static func rids(tree: SceneTree) -> Array:
	return _bodies(tree).map(func(b): return (b as CollisionObject3D).get_rid())

static func _look(b: Node) -> Node3D:
	var v = b.get("_body")
	if v == null: v = b.get("_soldier")
	return v as Node3D

## hide characters whose body the camera is inside / right against; show them again once it moves off
static func clear_lens(cam: Camera3D, me: Node) -> void:
	var c := cam.global_position
	for b in _bodies(cam.get_tree()):
		if b == me: continue
		var v := _look(b)
		if v == null: continue
		var p: Vector3 = b.global_position
		var top := p.y + 2.1 * Soldier.WORLD * (1.6 if b.is_in_group("boss") else 1.0)
		var dy := 0.0 if c.y >= p.y and c.y <= top else minf(absf(c.y - p.y), absf(c.y - top))
		var d := Vector2(c.x - p.x, c.z - p.z).length()
		var r := 0.95 * (1.8 if b.is_in_group("boss") else 1.0)
		var near := d < r and dy < 0.35
		if near and v.visible: v.visible = false; v.set_meta("lens_hid", true)
		elif not near and v.get_meta("lens_hid", false) and d > r + 0.2: v.visible = true; v.set_meta("lens_hid", false)
