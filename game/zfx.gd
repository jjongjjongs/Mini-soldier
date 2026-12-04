class_name ZFx
## Effects for the zombie-mode weapons and throwables (전기톱 / 미니건 / 냉동총 / 유탄발사기, 화염병 / 미끼 폭탄 /
## 냉동 수류탄 / 전기 수류탄). Built from FxCos pieces (bursts, flashes, shock rings, bolt lines); kept cheap for phones.

const ICE_C := Color(0.62, 0.9, 1.0)
const FIRE_RAMP := [Color(1.0, 0.92, 0.55, 0.9), Color(1.0, 0.55, 0.12, 0.8), Color(0.75, 0.18, 0.05, 0.5), Color(0.15, 0.1, 0.1, 0.0)]

static func _box_mesh(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new(); b.size = s; return b

static func _solid_mat(c: Color, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.4
	if emit > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = emit
	return m

# ------------------------------------------------------------------ 전기톱
## the bar biting into a zombie: hot sparks off the chain, gore chunks and a dark spray
static func saw_bite(parent: Node, pos: Vector3, dir: Vector3) -> void:
	FxCos.pop(parent, pos, Color(1.0, 0.75, 0.35), 1.4, 0.05)
	FxCos.burst(parent, pos, {"n": 32, "life": 0.4, "size": 0.09, "dir": (dir * -0.5 + Vector3.UP).normalized(), "spread": 60.0,
		"vel": Vector2(4.0, 9.0), "grav": Vector3(0, -12, 0), "scale": Vector2(0.5, 1.2),
		"ramp": FxCos.ramp([Color(1, 1, 0.85, 1), Color(1.0, 0.75, 0.25, 1), Color(1.0, 0.4, 0.1, 0.0)])})
	FxCos.burst(parent, pos, {"n": 12, "life": 0.6, "size": 0.045, "mesh": _box_mesh(Vector3.ONE * 0.045), "mat": _solid_mat(Color(0.28, 0.42, 0.16)),
		"dir": (dir * 0.6 + Vector3.UP).normalized(), "spread": 70.0, "vel": Vector2(2.5, 5.0), "grav": Vector3(0, -14, 0), "rot": true, "spin": 400.0})
	FxCos.burst(parent, pos, {"n": 5, "life": 0.35, "size": 0.22, "mat": FxCos.glow_mat("glow", false), "dir": (dir + Vector3.UP * 0.6).normalized(), "spread": 40.0,
		"vel": Vector2(1.5, 3.0), "grav": Vector3(0, -6, 0), "scale": Vector2(0.6, 1.2),
		"ramp": FxCos.ramp([Color(0.55, 0.06, 0.05, 0.75), Color(0.3, 0.04, 0.03, 0.0)])})

## the running chain: a hot orange shimmer along the bar (a thin additive box on the blade, flickers while it runs)
## (model space: the bar runs along +x from 0.08 to 0.54, chain on the top / bottom edges)
static func saw_chain(model: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _box_mesh(Vector3(0.47, 0.085, 0.022))
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.55, 0.15, 0.35); mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(mi); mi.position = Vector3(0.31, 0, 0)
	return mi

## exhaust puff + chain flicker while it idles / revs (spawned at the engine every ~0.15 s)
static func saw_smoke(parent: Node, pos: Vector3) -> void:
	FxCos.burst(parent, pos, {"n": 3, "life": 0.7, "size": 0.18, "mat": FxCos.glow_mat("glow", false), "dir": Vector3.UP, "spread": 30.0,
		"vel": Vector2(0.4, 0.9), "grav": Vector3(0, 0.6, 0), "scale": Vector2(0.8, 1.6),
		"ramp": FxCos.ramp([Color(0.6, 0.6, 0.62, 0.45), Color(0.5, 0.5, 0.52, 0.0)])})

# ------------------------------------------------------------------ 미니건
## one round: hot muzzle star, a tracer, a brass case flicked out to the right
static func minigun_shot(parent: Node, muzzle: Vector3, hit: Vector3, right: Vector3, tracer_id := "") -> void:
	FxCos.pop(parent, muzzle, Color(1.0, 0.8, 0.4), 0.9, 0.06)
	FxCos.tracer(tracer_id, parent, muzzle, hit)
	FxCos.burst(parent, muzzle - right * 0.05 + Vector3(0, -0.05, 0), {"n": 1, "life": 0.6, "size": 0.03, "expl": 0.0,
		"mesh": _box_mesh(Vector3(0.025, 0.025, 0.06)), "mat": _solid_mat(Color(0.85, 0.65, 0.3)), "dir": (right + Vector3.UP).normalized(),
		"spread": 20.0, "vel": Vector2(2.5, 3.5), "grav": Vector3(0, -12, 0), "rot": true, "spin": 720.0})
	FxCos.burst(parent, hit, {"n": 5, "life": 0.25, "size": 0.06, "dir": Vector3.UP, "spread": 70.0, "vel": Vector2(1.5, 4.0),
		"grav": Vector3(0, -10, 0), "ramp": FxCos.ramp([Color(1, 0.9, 0.6, 1), Color(1, 0.6, 0.2, 0.0)])})

## barrels heating up: an orange glow sleeve over the cluster (alpha 0..1)
static func heat_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.45, 0.12, 0.0); return m

# ------------------------------------------------------------------ 냉동총 / 얼음
## a zombie freezing over (k 0..1 = chill building up, 1 = frozen solid): an icy overlay on its body
static func chill(z: Node3D, k: float) -> void:
	var body: Node = z.get("_body")
	if body == null: return
	var m: StandardMaterial3D = z.get_meta("ice_mat") if z.has_meta("ice_mat") else null
	if m == null:
		m = StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.7, 0.92, 1.0, 0.0); m.roughness = 0.08; m.metallic_specular = 1.0
		m.rim_enabled = true; m.rim = 1.0; m.rim_tint = 0.2
		m.emission_enabled = true; m.emission = Color(0.35, 0.7, 1.0); m.emission_energy_multiplier = 0.0
		z.set_meta("ice_mat", m)
		for mi in body.find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).visible: (mi as MeshInstance3D).material_overlay = m
	m.albedo_color.a = lerpf(0.0, 0.72, clampf(k, 0.0, 1.0))
	m.emission_energy_multiplier = lerpf(0.0, 0.6, clampf(k, 0.0, 1.0))

## frozen solid: ice spikes round the feet, a frost puff; returns the crystal node (free it on thaw)
static func freeze_crust(z: Node3D) -> Node3D:
	chill(z, 1.0)
	var root := Node3D.new(); z.add_child(root)
	var m := _solid_mat(Color(0.75, 0.93, 1.0), 0.4); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color.a = 0.8; m.roughness = 0.05
	for i in 9:
		var c := MeshInstance3D.new(); var pm := PrismMesh.new(); pm.size = Vector3(0.14, randf_range(0.25, 0.6), 0.14); c.mesh = pm
		c.material_override = m; root.add_child(c)
		var a := TAU * i / 9.0 + randf() * 0.4; var r := randf_range(0.18, 0.34)
		c.position = Vector3(cos(a) * r, pm.size.y * 0.4, sin(a) * r)
		c.rotation = Vector3(sin(a) * 0.5, randf() * TAU, -cos(a) * 0.5)
	FxCos.burst(z.get_parent(), z.global_position + Vector3(0, 0.8, 0), {"n": 14, "life": 0.7, "size": 0.5, "mat": FxCos.glow_mat("glow", false),
		"spread": 180.0, "vel": Vector2(0.6, 1.6), "grav": Vector3(0, 0.3, 0), "scale": Vector2(0.8, 1.6),
		"ramp": FxCos.ramp([Color(0.9, 0.97, 1.0, 0.6), Color(0.8, 0.92, 1.0, 0.0)])})
	return root

static func thaw(z: Node3D, crust: Node3D) -> void:
	chill(z, 0.0)
	if is_instance_valid(crust): crust.queue_free()

## a frozen zombie breaking apart: ice shards + white mist
static func shatter(parent: Node, pos: Vector3) -> void:
	var m := _solid_mat(Color(0.78, 0.94, 1.0), 0.5); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color.a = 0.9
	FxCos.burst(parent, pos + Vector3(0, 0.8, 0), {"n": 22, "life": 0.9, "size": 0.12, "mesh": _box_mesh(Vector3(0.1, 0.16, 0.06)), "mat": m,
		"spread": 180.0, "vel": Vector2(2.5, 6.0), "grav": Vector3(0, -14, 0), "rot": true, "spin": 500.0, "box": Vector3(0.25, 0.6, 0.2)})
	FxCos.burst(parent, pos + Vector3(0, 0.8, 0), {"n": 12, "life": 0.6, "size": 0.7, "mat": FxCos.glow_mat("glow", false), "spread": 180.0,
		"vel": Vector2(0.5, 1.5), "grav": Vector3.ZERO, "ramp": FxCos.ramp([Color(0.95, 0.98, 1.0, 0.7), Color(0.85, 0.95, 1.0, 0.0)])})
	FxCos.flash(parent, pos + Vector3(0, 1, 0), ICE_C, 3.0, 5.0, 0.2)

# ------------------------------------------------------------------ 유탄발사기
## the round in flight: a fat olive shell with a grey smoke trail (the caller moves it)
static func lob_round() -> Node3D:
	var root := Node3D.new()
	var b := MeshInstance3D.new(); var cm := CapsuleMesh.new(); cm.radius = 0.06; cm.height = 0.2; b.mesh = cm
	b.material_override = _solid_mat(Color(0.36, 0.4, 0.24)); b.rotation_degrees = Vector3(90, 0, 0); root.add_child(b)
	var tip := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.04; sm.height = 0.08; tip.mesh = sm
	tip.material_override = _solid_mat(Color(1.0, 0.75, 0.2), 2.0); tip.position = Vector3(0, 0, 0.1); root.add_child(tip)
	var trail := FxCos.emitter({"n": 40, "life": 0.6, "size": 0.25, "mat": FxCos.glow_mat("glow", false), "dir": Vector3.UP, "spread": 180.0,
		"vel": Vector2(0.1, 0.4), "grav": Vector3(0, 0.5, 0), "scale": Vector2(0.8, 1.6),
		"ramp": FxCos.ramp([Color(0.75, 0.73, 0.7, 0.5), Color(0.6, 0.58, 0.56, 0.0)])})
	trail.local_coords = false; root.add_child(trail); trail.emitting = true
	return root

## the blast: the bolt's fireball, plus dirt thrown up and a ring of dust
static func blast(parent: Node, pos: Vector3, r: float) -> void:
	XbowBolt._fx(parent, pos)
	FxCos.burst(parent, pos, {"n": 16, "life": 0.9, "size": 0.09, "mesh": _box_mesh(Vector3.ONE * 0.08), "mat": _solid_mat(Color(0.32, 0.26, 0.2)),
		"dir": Vector3.UP, "spread": 50.0, "vel": Vector2(4.0, 8.0), "grav": Vector3(0, -14, 0), "rot": true, "spin": 300.0})
	FxCos.shock(parent, pos + Vector3(0, 0.1, 0), Color(0.75, 0.65, 0.5, 0.7), r, 0.5)

# ------------------------------------------------------------------ 화염병
## the bottle smashes: glass glints, a whoosh of flame; then the pool burns for `t` s (returns it)
static func fire_pool(parent: Node, pos: Vector3, r: float, t: float) -> Node3D:
	var root := Node3D.new(); parent.add_child(root); root.global_position = pos
	var gm := _solid_mat(Color(0.3, 0.6, 0.3), 0.3); gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gm.albedo_color.a = 0.7
	FxCos.burst(parent, pos + Vector3(0, 0.15, 0), {"n": 14, "life": 0.6, "size": 0.05, "mesh": _box_mesh(Vector3(0.05, 0.02, 0.05)), "mat": gm,
		"spread": 80.0, "vel": Vector2(2.0, 4.5), "grav": Vector3(0, -12, 0), "rot": true, "spin": 600.0})
	FxCos.pop(parent, pos + Vector3(0, 0.5, 0), Color(1.0, 0.6, 0.2), r * 1.6, 0.35)
	var fl := FxCos.emitter({"n": int(40 + r * 20), "life": 0.8, "size": 0.7, "mat": FxCos.glow_mat("glow"), "dir": Vector3.UP, "spread": 12.0,
		"vel": Vector2(0.8, 2.0), "grav": Vector3(0, 1.0, 0), "box": Vector3(r * 0.8, 0.05, r * 0.8), "scale": Vector2(0.6, 1.5), "rot": true,
		"ramp": FxCos.ramp(FIRE_RAMP)})
	fl.preprocess = fl.lifetime; root.add_child(fl); fl.emitting = true      # (pre-filled: no black clump of unborn particles)
	var sm := FxCos.emitter({"n": 12, "life": 1.6, "size": 1.0, "mat": FxCos.glow_mat("glow", false), "dir": Vector3.UP, "spread": 15.0,
		"vel": Vector2(0.8, 1.4), "grav": Vector3(0, 0.6, 0), "box": Vector3(r * 0.6, 0.1, r * 0.6), "scale": Vector2(1.0, 2.2),
		"ramp": FxCos.ramp([Color(0.2, 0.18, 0.17, 0.0), Color(0.22, 0.2, 0.19, 0.35), Color(0.3, 0.28, 0.27, 0.0)])})
	sm.preprocess = sm.lifetime; root.add_child(sm); sm.position = Vector3(0, 1.0, 0); sm.emitting = true
	var scorch := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE * r * 2.2; scorch.mesh = q
	var smat := StandardMaterial3D.new(); smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_texture = FxCos.tex("glow"); smat.albedo_color = Color(0.05, 0.04, 0.04, 0.8); scorch.material_override = smat
	root.add_child(scorch); scorch.position = Vector3(0, 0.03, 0); scorch.rotation_degrees = Vector3(-90, 0, 0)
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.55, 0.2); l.omni_range = r * 3.0; l.light_energy = 2.5; root.add_child(l); l.position = Vector3(0, 0.8, 0)
	var tw := root.create_tween()
	tw.tween_interval(maxf(0.0, t - 0.8))
	tw.tween_callback(func() -> void: fl.emitting = false; sm.emitting = false)
	tw.tween_property(l, "light_energy", 0.0, 0.8)
	tw.parallel().tween_property(smat, "albedo_color:a", 0.0, 2.0)
	tw.tween_callback(root.queue_free)
	return root

# ------------------------------------------------------------------ 미끼 폭탄
## one beep: the red light flares and a red ring pulses out (the lure's reach)
static func decoy_beep(parent: Node, pos: Vector3, reach: float) -> void:
	FxCos.pop(parent, pos + Vector3(0, 0.12, 0), Color(1.0, 0.15, 0.1), 1.0, 0.22)
	FxCos.flash(parent, pos + Vector3(0, 0.4, 0), Color(1.0, 0.2, 0.15), 3.0, 4.0, 0.2)
	FxCos.shock(parent, pos + Vector3(0, 0.08, 0), Color(1.0, 0.25, 0.2, 0.55), reach * 0.35, 0.5)

# ------------------------------------------------------------------ 냉동 수류탄
static func frost_burst(parent: Node, pos: Vector3, r: float) -> void:
	FxCos.flash(parent, pos + Vector3(0, 0.6, 0), ICE_C, 5.0, r * 2.5, 0.35)
	FxCos.pop(parent, pos + Vector3(0, 0.4, 0), Color(0.8, 0.95, 1.0), r * 1.3, 0.3)
	FxCos.shock(parent, pos + Vector3(0, 0.08, 0), Color(0.75, 0.95, 1.0, 0.9), r, 0.45)
	FxCos.burst(parent, pos + Vector3(0, 0.3, 0), {"n": 26, "life": 1.1, "size": 1.0, "mat": FxCos.glow_mat("glow", false), "spread": 180.0,
		"vel": Vector2(2.0, r * 1.6), "damp": Vector2(3, 4), "grav": Vector3(0, 0.2, 0), "scale": Vector2(0.8, 1.8),
		"ramp": FxCos.ramp([Color(0.95, 0.99, 1.0, 0.75), Color(0.8, 0.93, 1.0, 0.4), Color(0.8, 0.93, 1.0, 0.0)])})
	var m := _solid_mat(Color(0.75, 0.93, 1.0), 0.6)
	FxCos.burst(parent, pos + Vector3(0, 0.2, 0), {"n": 18, "life": 0.7, "size": 0.1, "mesh": _box_mesh(Vector3(0.06, 0.12, 0.06)), "mat": m,
		"spread": 70.0, "vel": Vector2(3.0, 7.0), "grav": Vector3(0, -12, 0), "rot": true, "spin": 500.0})
	var frost := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE * r * 2.0; frost.mesh = q
	var fm := StandardMaterial3D.new(); fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_texture = FxCos.tex("glow"); fm.albedo_color = Color(0.85, 0.96, 1.0, 0.7); frost.material_override = fm
	parent.add_child(frost); frost.global_position = pos + Vector3(0, 0.04, 0); frost.rotation_degrees = Vector3(-90, 0, 0)
	var tw := frost.create_tween(); tw.tween_property(fm, "albedo_color:a", 0.0, 1.5).set_delay(2.5); tw.tween_callback(frost.queue_free)

# ------------------------------------------------------------------ 전기 / 번개
## a jagged bolt a -> b
static func bolt(parent: Node, a: Vector3, b: Vector3, w := 0.05, t := 0.25) -> void:
	var pts := [a]; var n := maxi(3, int(a.distance_to(b) / 0.6))
	var side := (b - a).cross(Vector3.UP).normalized()
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		pts.append(p + side * randf_range(-0.25, 0.25) + Vector3(0, randf_range(-0.25, 0.25), 0))
	pts.append(b)
	FxCos._bolt_line(parent, pts, w, t)

static func shock_burst(parent: Node, pos: Vector3, r: float) -> void:
	var c := Color(0.45, 0.7, 1.0)
	FxCos.flash(parent, pos + Vector3(0, 0.6, 0), c, 6.0, r * 2.5, 0.3)
	FxCos.pop(parent, pos + Vector3(0, 0.4, 0), Color(0.7, 0.85, 1.0), r * 0.9, 0.25)
	FxCos.shock(parent, pos + Vector3(0, 0.1, 0), Color(0.55, 0.8, 1.0, 0.9), r, 0.35)
	for i in 6:                                       # little arcs crawling over the ground
		var a := TAU * i / 6.0 + randf() * 0.5
		bolt(parent, pos + Vector3(0, 0.15, 0), pos + Vector3(cos(a), 0.05, sin(a)) * randf_range(1.0, r * 0.6), 0.03, 0.2)
	FxCos.burst(parent, pos + Vector3(0, 0.3, 0), {"n": 24, "life": 0.35, "size": 0.08, "spread": 180.0, "vel": Vector2(3.0, 8.0),
		"grav": Vector3(0, -6, 0), "ramp": FxCos.ramp([Color(1, 1, 1, 1), Color(0.5, 0.75, 1.0, 1), Color(0.3, 0.5, 1.0, 0.0)])})

# ------------------------------------------------------------------ 연막탄 (PvP)
## a grey wall of smoke: rolls out from the can, holds for `t` s, then thins away
static func smoke_cloud(parent: Node, pos: Vector3, r: float, t: float) -> void:
	var root := Node3D.new(); parent.add_child(root); root.global_position = pos
	var cols := [Color(0.72, 0.73, 0.74, 0.0), Color(0.70, 0.71, 0.72, 0.85), Color(0.66, 0.67, 0.68, 0.82), Color(0.62, 0.63, 0.64, 0.0)]
	var body := FxCos.emitter({"n": 95, "life": 3.2, "size": 2.6, "mat": FxCos.glow_mat("smoke", false), "dir": Vector3.UP, "spread": 60.0,
		"vel": Vector2(0.2, 0.7), "grav": Vector3(0, 0.08, 0), "box": Vector3(r * 0.7, 0.9, r * 0.7), "scale": Vector2(0.9, 1.5), "rot": true,
		"curve": FxCos.shrink(0.8, 1.2), "ramp": FxCos.ramp(cols)})
	# (pre-filled: on this renderer particles not born yet show as a black clump at the emitter for one lifetime)
	body.preprocess = body.lifetime; root.add_child(body); body.position = Vector3(0, 1.1, 0)
	var low := FxCos.emitter({"n": 30, "life": 2.6, "size": 2.0, "mat": FxCos.glow_mat("smoke", false), "dir": Vector3.UP, "spread": 80.0,
		"vel": Vector2(0.1, 0.4), "grav": Vector3(0, 0.0, 0), "box": Vector3(r * 0.85, 0.2, r * 0.85), "scale": Vector2(0.9, 1.4), "rot": true,
		"curve": FxCos.shrink(0.9, 1.1), "ramp": FxCos.ramp(cols)})
	low.preprocess = low.lifetime; root.add_child(low); low.position = Vector3(0, 0.35, 0)
	var jet := FxCos.emitter({"n": 16, "life": 0.9, "size": 0.5, "mat": FxCos.glow_mat("smoke", false), "dir": Vector3.UP, "spread": 25.0,
		"vel": Vector2(2.0, 3.5), "grav": Vector3(0, -1.0, 0), "scale": Vector2(0.8, 1.6), "ramp": FxCos.ramp(cols)})
	root.add_child(jet); jet.position = Vector3(0, 0.1, 0)
	var tw := root.create_tween()
	tw.tween_interval(1.5); tw.tween_callback(func() -> void: jet.emitting = false)
	tw.tween_interval(maxf(0.0, t - 1.5)); tw.tween_callback(func() -> void: body.emitting = false; low.emitting = false)
	tw.tween_interval(3.5); tw.tween_callback(root.queue_free)
