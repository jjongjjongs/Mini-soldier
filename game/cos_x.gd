class_name CosX
## 상점 꾸미기 extras: the kill counter on a gun (처치 카운터) and the jump trail (점프 궤적).
## Counter: a little screen on the gun's left side showing that gun's kills (Profile stat k_<gun>), "+1" when one lands.
## Trail: a glowing tail from the take-off spot while airborne, a puff at the take-off, a short one at the feet when running.

# ---------------------------------------------------------------- 처치 카운터
static func counter_on(wid: String) -> bool:
	return wid != "" and not Weapons.is_melee(wid) and wid != "grenade" and Profile.owns("ctr_" + wid)

static func kills(wid: String) -> int: return int(Profile.stat("k_" + wid))

static var _anchors := {}        # gun id -> [pos, width] in the model's own space (left side, behind the middle)

## where on the model the screen goes: the left (-Z) wall of the receiver, measured from the model's vertices
static func _anchor(model: Node3D, wid: String) -> Array:
	if _anchors.has(wid): return _anchors[wid]
	var vs := PackedVector3Array()
	var inv := model.global_transform.affine_inverse() if model.is_inside_tree() else Transform3D()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null: continue
		var t: Transform3D = (inv * g.global_transform) if model.is_inside_tree() else _rel(model, g)
		for si in g.mesh.get_surface_count():
			for v in (g.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array): vs.append(t * v)
	if vs.is_empty(): return [Vector3.ZERO, 0.1]
	var lo := vs[0]; var hi := vs[0]
	for v in vs: lo = lo.min(v); hi = hi.max(v)
	var L := hi.x - lo.x
	var x0 := lerpf(lo.x, hi.x, 0.42); var y0 := lerpf(lo.y, hi.y, 0.58)
	var side := INF
	for v in vs:
		if absf(v.x - x0) < L * 0.12 and absf(v.y - y0) < L * 0.06: side = minf(side, v.z)
	if side == INF: side = lo.z
	var a := [Vector3(x0, y0, side - L * 0.004), L]
	_anchors[wid] = a
	return a

static func _rel(root: Node3D, n: Node3D) -> Transform3D:
	var t := n.transform; var p := n.get_parent()
	while p != null and p != root: t = (p as Node3D).transform * t; p = p.get_parent()
	return t

## put the counter screen on a gun model (the model's +X is the muzzle, -Z its left side)
static func attach_counter(model: Node3D, wid: String, n: int) -> void:
	if model == null: return
	var old := model.get_node_or_null("KillCounter")
	if old: old.free()
	var a := _anchor(model, wid); var L: float = a[1]
	var c := Node3D.new(); c.name = "KillCounter"; model.add_child(c)
	c.position = a[0]; c.rotation_degrees.y = 180.0                     # face out of the left side
	c.add_to_group("kill_counter"); c.set_meta("wid", wid)
	var w := L * 0.11; var h := w * 0.38
	var rim := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(w * 1.08, h * 1.2, L * 0.004); rim.mesh = rm
	var rk := StandardMaterial3D.new(); rk.albedo_color = Color(0.35, 0.36, 0.38); rk.metallic = 0.8; rk.roughness = 0.35; rim.material_override = rk
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; c.add_child(rim)
	var back := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(w, h, L * 0.006); back.mesh = bm; back.position.z = L * 0.001
	var bk := StandardMaterial3D.new(); bk.albedo_color = Color(0.03, 0.03, 0.04); bk.roughness = 0.3; back.material_override = bk
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; c.add_child(back)
	var lab := Label3D.new(); lab.name = "N"; lab.text = "%04d" % clampi(n, 0, 9999); lab.font_size = 96; lab.outline_size = 0
	lab.pixel_size = h * 0.85 / 96.0; lab.modulate = Color(1, 0.6, 0.15); lab.shaded = false
	lab.position.z = L * 0.0045; c.add_child(lab)

## one of my kills with `wid`: every counter on that gun counts up, "+1" pops over it
static func counted(tree: SceneTree, wid: String) -> void:
	if tree == null: return
	for c in tree.get_nodes_in_group("kill_counter"):
		if not is_instance_valid(c) or String(c.get_meta("wid", "")) != wid or c.get_meta("remote", false): continue
		var lab := c.get_node_or_null("N") as Label3D
		if lab == null: continue
		lab.text = "%04d" % clampi(kills(wid), 0, 9999)
		var p := Label3D.new(); p.text = "+1"; p.font_size = 96; p.pixel_size = lab.pixel_size; p.modulate = Color(1, 0.9, 0.4)
		p.outline_size = 12; p.outline_modulate = Color(0, 0, 0, 0.7); p.shaded = false
		var h: float = lab.pixel_size * 96.0
		p.position = Vector3(-h * 1.6, h * 0.9, lab.position.z); c.add_child(p)
		var tw := p.create_tween().set_parallel(true)
		tw.tween_property(p, "position:y", h * 2.2, 0.7)
		tw.tween_property(p, "modulate:a", 0.0, 0.7).set_delay(0.25)
		tw.chain().tween_callback(p.queue_free)

# ---------------------------------------------------------------- 점프 궤적
## style -> [colours along the tail, particle look]
const TRAILS := {
	"trail_star": {"cols": [Color(0.8, 0.4, 1.0), Color(0.35, 0.9, 1.0)], "tex": "glow", "glint": true},
	"trail_dust": {"cols": [Color(0.62, 0.55, 0.45), Color(0.8, 0.74, 0.62)], "tex": "smoke", "add": false, "big": true},
	"trail_fire": {"cols": [Color(1.0, 0.25, 0.05), Color(1.0, 0.8, 0.3)], "tex": "glow"},
	"trail_rainbow": {"cols": [Color(1, 0.3, 0.3), Color(1, 0.85, 0.3), Color(0.35, 1, 0.45), Color(0.3, 0.7, 1), Color(0.75, 0.4, 1)], "tex": "glow"},
	"trail_bolt": {"cols": [Color(0.45, 0.65, 1.0), Color(0.95, 0.97, 1.0)], "tex": "core", "zig": true},
	"trail_leaf": {"cols": [Color(0.95, 0.55, 0.15), Color(0.75, 0.3, 0.1)], "petal": true},
}

static func is_trail(id: String) -> bool: return TRAILS.has(id)

## a trail on a body (a CharacterBody3D: in the air = on); `always` = shop preview (keeps tailing)
static func add_trail(body: Node3D, id: String, always := false) -> Node3D:
	if not TRAILS.has(id) or body == null: return null
	var t := Trail.new(); t.style = id; t.always = always; t.name = "JumpTrail"
	body.add_child(t)
	return t

class Trail extends Node3D:
	var style := ""
	var always := false
	var _air: CPUParticles3D
	var _run: CPUParticles3D
	var _was_air := false
	var _air_t := 0.0
	var _last := Vector3.ZERO
	func _ready() -> void:
		var d: Dictionary = CosX.TRAILS[style]
		var cols: Array = d["cols"]
		var ramp_cols := []
		for c in cols: ramp_cols.append(Color(c.r, c.g, c.b, 0.95))
		ramp_cols.append(Color(cols[-1].r, cols[-1].g, cols[-1].b, 0.0))
		var o := {"n": 46, "life": 0.6, "size": 0.34 if d.get("big", false) else 0.24, "tex": String(d.get("tex", "glow")), "add": bool(d.get("add", true)),
			"vel": Vector2(0.0, 0.25), "grav": Vector3(0, -0.4 if d.get("petal", false) else 0.15, 0), "spread": 180.0, "box": Vector3(0.12, 0.12, 0.12),
			"curve": FxCos.shrink(1.0, 0.15), "ramp": FxCos.ramp(ramp_cols), "pos": Vector3(0, 0.45, 0)}
		if d.get("petal", false):
			var pm := QuadMesh.new(); pm.size = Vector2(0.18, 0.1); o["mesh"] = pm; o["mat"] = FxCos.glow_mat("core", false); o["spin"] = 300.0; o["rot"] = true
		if d.get("zig", false): o["vel"] = Vector2(0.6, 1.4); o["damp"] = Vector2(5.0, 8.0); o["life"] = 0.35; o["n"] = 60
		_air = FxCos.emitter(o); _air.emitting = false; add_child(_air)
		var r := o.duplicate(); r["n"] = 10; r["life"] = 0.3; r["pos"] = Vector3(0, 0.08, 0); r["size"] = float(o["size"]) * 0.6
		_run = FxCos.emitter(r); _run.emitting = false; add_child(_run)
		if d.get("glint", false):
			var g := o.duplicate(); g["tex"] = "star"; g["n"] = 16; g["size"] = 0.1; g["rot"] = true
			var e := FxCos.emitter(g); e.emitting = false; add_child(e); e.set_meta("air", true)
		_last = global_position
	func _process(dt: float) -> void:
		var b := get_parent()
		var p := global_position
		var v := (p - _last) / maxf(dt, 0.001); _last = p
		var air := false
		if always: air = true
		elif b is CharacterBody3D:
			air = not (b as CharacterBody3D).is_on_floor() and absf(v.y) > 0.4
			if b.get("on_ladder") == true: air = false
		else: air = absf(v.y) > 0.4                              # (a preview figure hopping up and down)
		_air_t = 0.12 if air else maxf(_air_t - dt, 0.0)
		var on := _air_t > 0.0
		_air.emitting = on
		for c in get_children():
			if c.has_meta("air"): (c as CPUParticles3D).emitting = on
		_run.emitting = not on and not always and Vector2(v.x, v.z).length() > 4.5
		if on and not _was_air and not always and b is CharacterBody3D:                  # take-off: a puff on the ground
			var d: Dictionary = CosX.TRAILS[style]
			var c0: Color = (d["cols"] as Array)[0]
			FxCos.shock(get_tree().current_scene, p + Vector3(0, 0.03, 0), Color(c0.r, c0.g, c0.b, 0.7), 0.9, 0.35)
		_was_air = on
