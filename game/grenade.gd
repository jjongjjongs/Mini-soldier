class_name Grenade
extends RigidBody3D
## Frag grenade: bounces, explodes FUSE seconds after the throw. Damage falls off
## from DMG_MAX at the center to DMG_MIN at RADIUS and is blocked by cover (line
## of sight from the blast). Team rules: no damage to the thrower's teammates;
## the thrower takes SELF_MULT of the damage.

const FUSE := 2.5
const RADIUS := 4.0
const DMG_MAX := 100.0
const DMG_MIN := 20.0
const SELF_MULT := 0.5
const SPEED := 14.0          # player throw speed (m/s)
const G := 9.8

## 좀비 모드 투척 무기 (shop "zt_<kind>", one kind picked in 장비 · 투척; 2 per match like the frag)
const KINDS := {
	"frag":      {"name": "수류탄", "price": 0, "desc": "기본 수류탄. 2.5초 뒤 폭발, 반경 4m."},
	"molotov":   {"name": "화염병", "price": 500, "desc": "닿는 순간 깨져 반경 3m 불바다 5초. 지나가는 좀비는 불붙고 느려짐."},
	"decoy":     {"name": "미끼 폭탄", "price": 700, "desc": "3초 동안 삑삑거리며 15m 안 좀비를 끌어모은 뒤 반경 5m 대폭발 (150)."},
	"cryonade":  {"name": "냉동 수류탄", "price": 800, "desc": "1.5초 뒤 냉기 폭발. 반경 4m 좀비를 3초간 얼림 (언 좀비 2배 피해)."},
	"shocknade": {"name": "전기 수류탄", "price": 900, "desc": "1.5초 뒤 방전. 주변 좀비 최대 8마리에 번개 연쇄 (40), 1.5초 감전."},
}
static func kind_name(k: String) -> String: return String(KINDS.get(k, KINDS["frag"])["name"])

var kind := "frag"
var thrower: Node = null
var dmg_k := 1.0                 # boss grenades hit softer
var team := -1
var _t := 0.0
var _done := false

static func spawn(parent: Node, origin: Vector3, vel: Vector3, by: Node, k := "frag") -> Grenade:
	var g := Grenade.new()
	g.kind = k if KINDS.has(k) else "frag"
	g.thrower = by
	g.team = int(by.team) if by != null and "team" in by else -1
	parent.add_child(g)
	g.global_position = origin
	g.linear_velocity = vel
	g.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	if by is PhysicsBody3D:
		g.add_collision_exception_with(by)
	return g

func _ready() -> void:
	mass = 0.4
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0                     # match the trajectory preview (no drag)
	angular_damp = 1.5
	continuous_cd = true
	var pm := PhysicsMaterial.new(); pm.bounce = 0.32; pm.friction = 0.7
	physics_material_override = pm
	var col := CollisionShape3D.new()
	var sh := SphereShape3D.new(); sh.radius = 0.09
	col.shape = sh; add_child(col)
	if kind == "decoy":                   # lands and stays put (a beacon that rolls off a ledge lures nobody)
		pm.bounce = 0.08; pm.friction = 1.0
		contact_monitor = true; max_contacts_reported = 2
		body_entered.connect(func(_b: Node) -> void: linear_damp = 6.0; angular_damp = 8.0)
	var vis := Grenade.held(kind); vis.scale *= 1.5   # readable in flight
	add_child(vis)
	if kind == "molotov":                 # a lit rag; the bottle breaks on the first thing it touches
		contact_monitor = true; max_contacts_reported = 2
		body_entered.connect(func(_b: Node) -> void: if not _done and _t > 0.05: _done = true; _explode())
		var fl := FxCos.emitter({"n": 14, "life": 0.35, "size": 0.16, "mat": FxCos.glow_mat("glow"), "dir": Vector3.UP, "spread": 25.0,
			"vel": Vector2(0.3, 0.8), "grav": Vector3(0, 1.5, 0), "ramp": FxCos.ramp(ZFx.FIRE_RAMP)})
		fl.local_coords = false; add_child(fl); fl.position = Vector3(0, 0.2, 0); fl.emitting = true

## the thing in the hand / in flight: the frag, or the zombie-mode throwable's model
static func held(k: String) -> Node3D:
	if k == "frag" or not ResourceLoader.exists("res://assets/guns/%s.glb" % k): return mesh()
	var root := Node3D.new()
	var m: Node3D = (load("res://assets/guns/%s.glb" % k) as PackedScene).instantiate()
	var ab := AABB(); var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var bx: AABB = (mi as MeshInstance3D).get_aabb(); ab = bx if first else ab.merge(bx); first = false
	var sc := 0.2 / maxf(0.01, maxf(ab.size.x, maxf(ab.size.y, ab.size.z)))     # ~20 cm across, like the frag
	m.scale = Vector3.ONE * sc; m.position = -ab.get_center() * sc
	root.add_child(m)
	for gi in root.find_children("*", "GeometryInstance3D", true, false): (gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

static func mesh() -> Node3D:
	# olive body + dark lever/cap, ~10 cm
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.075; sm.height = 0.17; body.mesh = sm
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.30, 0.36, 0.22); m.roughness = 0.8
	body.material_override = m
	root.add_child(body)
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.03; cm.bottom_radius = 0.035; cm.height = 0.05
	cap.mesh = cm; cap.position = Vector3(0, 0.095, 0)
	var dm := StandardMaterial3D.new(); dm.albedo_color = Color(0.12, 0.12, 0.13)
	cap.material_override = dm
	root.add_child(cap)
	var lever := MeshInstance3D.new()
	var lm := BoxMesh.new(); lm.size = Vector3(0.02, 0.09, 0.025); lever.mesh = lm
	lever.position = Vector3(0.05, 0.06, 0); lever.material_override = dm
	root.add_child(lever)
	return root

var _beep_t := 0.0
func _physics_process(dt: float) -> void:
	_t += dt
	match kind:
		"molotov":
			if _t >= 4.0 and not _done: _done = true; _explode()
			return
		"decoy":                          # beeping: every 0.5 s a ping and every zombie in 15 m heads for it
			if _t > 0.4 and not _done:
				_beep_t -= dt
				if _beep_t <= 0.0:
					_beep_t = 0.5
					if not has_meta("fake"):
						for z in get_tree().get_nodes_in_group("zombie"):
							if z.has_method("lure") and (z as Node3D).global_position.distance_to(global_position) < 15.0: z.lure(global_position, 0.8)
					ZFx.decoy_beep(get_tree().current_scene, global_position, 15.0); Sfx.play_at("decoy_beep", global_position, 2.0)
			if _t >= 3.4 and not _done: _done = true; _explode()
			return
	if _t >= (1.5 if kind in ["cryonade", "shocknade"] else FUSE) and not _done:
		_done = true
		_explode()

func _explode() -> void:
	var at := global_position + Vector3(0, 0.15, 0)
	if kind != "frag":
		_special(at); queue_free(); return
	if has_meta("fake"):
		_fx(at); queue_free(); return
	if thrower is BossBase and Net.game:
		for t in Net.game.targets():
			if t is RemotePlayer:
				var c: Vector3 = (t as Node3D).global_position + Vector3(0, 0.9, 0)
				var dd := at.distance_to(c)
				if dd > RADIUS: continue
				var rq := PhysicsRayQueryParameters3D.create(at, c); rq.collision_mask = 1; rq.exclude = [get_rid()]
				if not get_world_3d().direct_space_state.intersect_ray(rq).is_empty(): continue
				t.take_damage(int(lerpf(DMG_MAX, DMG_MIN, clampf(dd / RADIUS, 0.0, 1.0)) * dmg_k))
	if not GlassPane.all.is_empty(): GlassPane.blast(at, RADIUS)
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new(); sh.radius = RADIUS
	q.shape = sh
	q.transform = Transform3D(Basis.IDENTITY, at)
	q.exclude = [get_rid()]
	var seen := {}
	for r in space.intersect_shape(q, 48):
		var c = r["collider"]
		if c == null or seen.has(c) or not c.has_method("hit"):
			continue
		seen[c] = true
		var center: Vector3 = (c as Node3D).global_position + Vector3(0, 0.9, 0)
		var d := at.distance_to(center)
		if d > RADIUS:
			continue
		# cover: the first thing between the blast and the target must be the target
		var ray := PhysicsRayQueryParameters3D.create(at, center)
		ray.collision_mask = 1   # not the invisible zone walls (layer 2)
		ray.exclude = [get_rid()]
		var h := space.intersect_ray(ray)
		if h and h["collider"] != c:
			continue
		var dmg := lerpf(DMG_MAX, DMG_MIN, clampf(d / RADIUS, 0.0, 1.0))
		if thrower is BossBase and c.is_in_group("zombie"):
			continue                                         # a boss's grenade spares the horde (and itself)
		dmg *= dmg_k
		if c == thrower:
			c.hit(int(dmg * SELF_MULT), false, null)        # self damage, no kill credit
		elif team != -1 and "team" in c and int(c.team) == team:
			continue                                         # teammates are safe
		else:
			c.hit(int(dmg), false, thrower)
	_fx(at)
	queue_free()

func _fx(at: Vector3) -> void:
	var root := get_tree().current_scene
	if root == null: return
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 1.0; sm.height = 2.0; ball.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.62, 0.18, 0.85)
	ball.material_override = m
	root.add_child(ball)
	ball.global_position = at
	ball.scale = Vector3.ONE * 0.3
	var light := OmniLight3D.new(); light.light_color = Color(1.0, 0.7, 0.35)
	light.light_energy = 6.0; light.omni_range = 9.0
	root.add_child(light); light.global_position = at + Vector3(0, 0.6, 0)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(ball, "scale", Vector3.ONE * RADIUS * 0.8, 0.28)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.35)
	tw.tween_property(light, "light_energy", 0.0, 0.35)
	tw.chain().tween_callback(func() -> void:
		ball.queue_free(); light.queue_free())
	Sfx.play_at("boom", at)
	# shake/vibrate scaled by how close the local player is
	var p: Node3D = null
	for n in get_tree().get_nodes_in_group("combatant"):
		if n is PlayerBody: p = n
	var near := 1.0
	if p: near = clampf(1.0 - p.global_position.distance_to(at) / 18.0, 0.0, 1.0)
	if near > 0.0:
		Controls.add_shake(0.7 * near)
		Controls.vibrate(int(60 + 140 * near))

# ---- 좀비 모드 투척 무기 ----
## zombies the blast reaches: within r of `at`, not behind a wall (other bodies don't shield); nearest first
func _in_blast(at: Vector3, r: float) -> Array:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new(); var sh := SphereShape3D.new(); sh.radius = r; q.shape = sh
	q.transform = Transform3D(Basis.IDENTITY, at); q.exclude = [get_rid()]
	var hits := space.intersect_shape(q, 64)
	var bodies: Array[RID] = [get_rid()]
	for h in hits: if h["collider"] != null and h["collider"].has_method("hit"): bodies.append(h["rid"])
	var out := []; var seen := {}
	for h in hits:
		var c = h["collider"]
		if c == null or seen.has(c) or not c.has_method("hit") or not c.is_in_group("zombie"): continue
		seen[c] = true
		var center: Vector3 = (c as Node3D).global_position + Vector3(0, 0.9, 0)
		var d := at.distance_to(center)
		if d > r + 0.4: continue
		var ray := PhysicsRayQueryParameters3D.create(at, center); ray.collision_mask = 1; ray.exclude = bodies
		if not space.intersect_ray(ray).is_empty(): continue
		out.append([d, c])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out.map(func(e): return e[1])

func _special(at: Vector3) -> void:
	var sc := get_tree().current_scene
	if sc == null: return
	var fake := has_meta("fake")
	var by: Node = null if fake else thrower
	match kind:
		"molotov":
			var ground := at
			var rq := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.3, 0), at + Vector3(0, -3, 0)); rq.collision_mask = 1; rq.exclude = [get_rid()]
			var h := get_world_3d().direct_space_state.intersect_ray(rq)
			if h: ground = h["position"]
			ZFx.fire_pool(sc, ground, 3.0, 5.0)
			Sfx.play_at("molotov", ground, 2.0)
			if not fake:
				var pool := FirePool.new(); pool.radius = 3.0; pool.life = 5.0; pool.by = by
				sc.add_child(pool); pool.global_position = ground
		"decoy":
			ZFx.blast(sc, at, 5.0); Sfx.play_at("bigboom", at, 2.0)
			if not fake:
				for z in _in_blast(at, 5.0):
					z.hit(150, false, by)
					var push: Vector3 = (z as Node3D).global_position - at; push.y = 0.0
					if z.has_method("knock"): z.knock(push.normalized() * 8.0, 0.5)
				_self_blast(at, 5.0, 60.0)
		"cryonade":
			ZFx.frost_burst(sc, at, 4.0); Sfx.play_at("cryo_burst", at, 3.0)
			if not fake:
				for z in _in_blast(at, 4.0):
					z.hit(20, false, by)
					if z.has_method("freeze"): z.freeze(3.0, 2.0)
		"shocknade":
			ZFx.shock_burst(sc, at, 5.0); Sfx.play_at("shock_burst", at, 3.0)
			var prev := at + Vector3(0, 0.4, 0); var n := 0
			for z in _in_blast(at, 5.0) if not fake else []:
				if n >= 8: break
				var c: Vector3 = (z as Node3D).global_position + Vector3(0, 0.9, 0)
				ZFx.bolt(sc, prev, c, 0.05, 0.35); prev = c
				z.hit(40, false, by)
				if z.has_method("stun"): z.stun(1.5)
				n += 1
	var p: Node3D = null
	for nd in get_tree().get_nodes_in_group("combatant"):
		if nd is PlayerBody: p = nd
	if p:
		var near := clampf(1.0 - p.global_position.distance_to(at) / 18.0, 0.0, 1.0)
		if near > 0.0: Controls.add_shake(0.5 * near); Controls.vibrate(int(40 + 100 * near))

## the decoy's blast also catches the thrower standing too close (half, like the frag)
func _self_blast(at: Vector3, r: float, dmg: float) -> void:
	if thrower is Node3D and thrower.has_method("hit") and (thrower as Node3D).global_position.distance_to(at) < r:
		thrower.hit(int(dmg * SELF_MULT), false, null)

# ---- ballistics shared by the preview and the bots ----
static func simulate(space: PhysicsDirectSpaceState3D, origin: Vector3, vel: Vector3, exclude: Array, max_t := 3.0) -> Dictionary:
	# returns {"points": PackedVector3Array, "hit": Vector3, "landed": bool}
	var pts := PackedVector3Array([origin])
	var p := origin
	var v := vel
	var dt := 0.04
	var t := 0.0
	while t < max_t:
		var np := p + v * dt
		v.y -= G * dt
		var ray := PhysicsRayQueryParameters3D.create(p, np)
		ray.collision_mask = 1   # not the invisible zone walls (layer 2)
		ray.exclude = exclude
		var h := space.intersect_ray(ray)
		if h:
			pts.append(h["position"])
			return {"points": pts, "hit": h["position"], "landed": true}
		pts.append(np)
		p = np
		t += dt
	return {"points": pts, "hit": p, "landed": false}

static func lob_velocity(from: Vector3, to: Vector3) -> Vector3:
	# fixed-flight-time lob (used by bots): farther -> longer air time
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	var t := clampf(flat / 11.0, 0.7, 1.6)
	var v := (to - from) / t
	v.y = (to.y - from.y + 0.5 * G * t * t) / t
	return v
