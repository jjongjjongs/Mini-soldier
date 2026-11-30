class_name GlassPane
extends StaticBody3D
## window glass (제작 · 맵 "창문 벽"): see-through, stops bodies (collision layer 2, like the chain-link fence) but
## not shots or sight rays (mask 1). The first shot / grenade that crosses it shatters it and flies on; then the frame
## is open (climb / shoot through). Breaks reach the other phones in the room (Net.glass_sync, by build order).

static var all: Array = []

var size := Vector2(0.7, 1.2)          # pane width / height (local x / y), pane plane = local z 0
var broken := false
var _idx := -1
var _mesh: MeshInstance3D
var _cs: CollisionShape3D

func setup(w: float, h: float) -> GlassPane:
	size = Vector2(w, h); collision_layer = 2; collision_mask = 0
	_cs = CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(w, h, 0.04); _cs.shape = bs; add_child(_cs)
	_mesh = MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(w, h, 0.012); _mesh.mesh = bm
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.62, 0.76, 0.82, 0.32); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05; m.metallic = 0.3; _mesh.material_override = m; _mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	return self

func _ready() -> void:
	_idx = all.size(); all.append(self)

## a shot from a to b: shatter every intact pane it crosses (the shot itself goes on)
static func pierce(a: Vector3, b: Vector3) -> void:
	for g in all:
		var p := g as GlassPane
		if not is_instance_valid(p) or p.broken: continue
		var inv := p.global_transform.affine_inverse()
		var la := inv * a; var lb := inv * b
		if signf(la.z) == signf(lb.z) or absf(la.z - lb.z) < 1e-5: continue
		var t := la.z / (la.z - lb.z); var q := la.lerp(lb, t)
		if absf(q.x) <= p.size.x * 0.5 and absf(q.y) <= p.size.y * 0.5: p.shatter(true, (b - a).normalized())

## a blast: panes within r of c
static func blast(c: Vector3, r: float) -> void:
	for g in all:
		var p := g as GlassPane
		if is_instance_valid(p) and not p.broken and p.global_position.distance_to(c) < r: p.shatter(true, (p.global_position - c).normalized())

static func remote(idx: int) -> void:
	if idx >= 0 and idx < all.size() and is_instance_valid(all[idx]): (all[idx] as GlassPane).shatter(false, Vector3.ZERO)

func shatter(send: bool, dir: Vector3) -> void:
	if broken: return
	broken = true
	_cs.disabled = true; _mesh.visible = false
	if send and Net.active(): Net.glass_sync.rpc(_idx)
	if is_inside_tree(): Sfx.play_at("glass", global_position)
	_shards(dir)

## jagged pieces left in the frame + glitter falling out + bits on the floor
func _shards(dir: Vector3) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := size.x * 0.5; var hh := size.y * 0.5
	var rng := RandomNumberGenerator.new(); rng.seed = _idx * 7 + 3
	for e in 4:
		for k in 3:
			var t := rng.randf_range(-0.8, 0.8); var L := rng.randf_range(0.1, 0.3)
			var a: Vector3; var tip: Vector3; var sd: Vector3
			match e:
				0: a = Vector3(t * hw, -hh, 0); tip = a + Vector3(rng.randf_range(-0.08, 0.08), L, 0); sd = Vector3(0.08, 0, 0)
				1: a = Vector3(t * hw, hh, 0); tip = a + Vector3(rng.randf_range(-0.08, 0.08), -L, 0); sd = Vector3(0.08, 0, 0)
				2: a = Vector3(-hw, t * hh, 0); tip = a + Vector3(L, rng.randf_range(-0.08, 0.08), 0); sd = Vector3(0, 0.08, 0)
				_: a = Vector3(hw, t * hh, 0); tip = a + Vector3(-L, rng.randf_range(-0.08, 0.08), 0); sd = Vector3(0, 0.08, 0)
			for v in [a - sd, a + sd, tip, a + sd, a - sd, tip]: st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = _mesh.material_override
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	var side := 1.0 if dir == Vector3.ZERO or global_transform.basis.z.dot(dir) >= 0.0 else -1.0
	var fl := Node3D.new(); add_child(fl)
	for k in 18:                                       # on the floor, on the far side of the shot
		var b := MeshInstance3D.new(); var bm := BoxMesh.new(); var sz := rng.randf_range(0.04, 0.12); bm.size = Vector3(sz, 0.006, sz * 0.7); b.mesh = bm
		b.material_override = _mesh.material_override
		b.position = Vector3(rng.randf_range(-hw - 0.3, hw + 0.3), -position.y + 0.004, side * rng.randf_range(0.15, 1.3)); b.rotation.y = rng.randf_range(0, TAU)
		fl.add_child(b)
	add_child(FxCos.emitter({"n": 26, "life": 0.7, "size": 0.06, "mat": FxCos.glow_mat("glow"), "spread": 70.0, "dir": Vector3(0, 0, side),
		"vel": Vector2(1.0, 3.0), "grav": Vector3(0, -9.0, 0), "box": Vector3(hw, hh, 0.02),
		"ramp": FxCos.ramp([Color(0.85, 0.95, 1.0, 0.9), Color(0.7, 0.85, 0.95, 0.0)])}))
	var e: CPUParticles3D = get_child(get_child_count() - 1); e.one_shot = true
