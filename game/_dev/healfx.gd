extends SceneTree
## 메디 펄스 pulse look-dev: real co-op zombie match (host + 2 AI mates), the effect driven by hand at fixed times,
## frames saved for the mockup. usage: godot ... -s _dev/healfx.gd -- <outdir>
var out := "/tmp"
var MAP := "reststop"
var R := 6.0
var fx: Node3D
var ring: MeshInstance3D; var fill: MeshInstance3D; var dome: MeshInstance3D; var flash: MeshInstance3D
var who := []          # [{"n": Node3D, "d": dist, "col": col, "lbl": Label3D, "sp": [quads], "ov": mat}]
const RING_SH := """
shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float a = 1.0; uniform float w = 0.06;
void fragment() { vec2 p = UV * 2.0 - 1.0; float r = length(p);
	float edge = smoothstep(1.0 - w * 2.5, 1.0 - w, r) * (1.0 - smoothstep(1.0 - w * 0.5, 1.0, r));
	float inner = smoothstep(0.55, 0.98, r) * (1.0 - smoothstep(0.98, 1.0, r)) * 0.35;
	float ang = atan(p.y, p.x); float ticks = step(0.75, fract(ang / 6.2832 * 24.0)) * smoothstep(0.86, 0.9, r) * (1.0 - smoothstep(0.92, 0.94, r));
	ALBEDO = vec3(0.32, 1.0, 0.58) * (edge * 1.6 + inner + ticks * 0.9); ALPHA = a; }
"""
const FILL_SH := """
shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float a = 1.0;
void fragment() { vec2 p = UV * 2.0 - 1.0; float r = length(p);
	vec2 g = abs(fract(p * 5.0) - 0.5); float plus = step(g.x, 0.06) * step(g.y, 0.22) + step(g.y, 0.06) * step(g.x, 0.22);
	float m = (1.0 - smoothstep(0.85, 1.0, r)) * (0.18 + min(plus, 1.0) * 0.35 * smoothstep(0.2, 0.9, r));
	ALBEDO = vec3(0.3, 1.0, 0.55) * m; ALPHA = a; }
"""
const DOME_SH := """
shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float a = 1.0;
void fragment() { float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5); ALBEDO = vec3(0.35, 1.0, 0.6) * f * 1.4; ALPHA = a; }
"""
const SPARK_SH := """
shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float a = 1.0;
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() { vec2 g = abs(UV * 2.0 - 1.0); float plus = max(step(g.x, 0.22) * step(g.y, 0.85), step(g.y, 0.22) * step(g.x, 0.85));
	float glow = (1.0 - smoothstep(0.0, 1.0, length(UV * 2.0 - 1.0))) * 0.5;
	ALBEDO = vec3(0.4, 1.0, 0.62) * (plus * 1.5 + glow); ALPHA = a; }
"""
const BODY_SH := """
shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform float a = 0.0;
void fragment() { float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0); ALBEDO = vec3(0.3, 1.0, 0.55) * (0.15 + f * 1.2) * a; }
"""
func _mat(code: String) -> ShaderMaterial:
	var s := Shader.new(); s.code = code; var m := ShaderMaterial.new(); m.shader = s; return m
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/fx_%s.png" % [out, n])
func _run() -> void:
	if OS.get_cmdline_user_args().size() > 0: out = OS.get_cmdline_user_args()[0]
	if OS.get_cmdline_user_args().size() > 1: MAP = OS.get_cmdline_user_args()[1]
	await process_frame
	var Net = root.get_node("Net"); var C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	C.view_fp = "fp" in OS.get_cmdline_user_args(); C.zloadout = ["m4", "pistol", "knife"]; C.loadout = ["m4", "pistol", "knife"]
	Net.host_room(); Net.set_opt("mode", "coop"); Net.set_opt("map", MAP); Net.set_opt("waves", 5)
	Net.add_bot(0); Net.add_bot(0)
	for i in 20: await process_frame
	Net.start_match()
	var t2 := 0
	while not (current_scene and current_scene.name == "Main") and t2 < 900: await process_frame; t2 += 1
	for i in 120: await process_frame
	var sc = current_scene; var pl = sc.player; var G = Net.game
	for u in sc.find_children("*", "UpgradeShop", true, false): u.process_mode = Node.PROCESS_MODE_DISABLED; u.visible = false
	for n in sc.find_children("*", "Node", true, false):
		if n is WaveManager: n.process_mode = Node.PROCESS_MODE_DISABLED
	C.hp = 62
	pl._equip(1, true)
	for i in 30: await physics_frame
	var ss: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var nm: RID = pl.get_world_3d().navigation_map
	var best: Vector3 = pl.global_position; var bs := -1.0
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	for k0 in 400:
		var c: Vector3 = NavigationServer3D.map_get_closest_point(nm, pl.global_position + Vector3(rng.randf_range(-22, 22), 0, rng.randf_range(-22, 22)))
		var sc0 := 99.0
		for a in 16:
			var d := Vector3(cos(a * TAU / 16), 0, sin(a * TAU / 16))
			var q := PhysicsRayQueryParameters3D.create(c + Vector3.UP * 1.0, c + Vector3.UP * 1.0 + d * 9.0); q.exclude = [pl.get_rid()]
			var h := ss.intersect_ray(q)
			sc0 = minf(sc0, 9.0 if h.is_empty() else (h["position"] - c - Vector3.UP).length())
		var dn := PhysicsRayQueryParameters3D.create(c + Vector3.UP * 0.5, c - Vector3.UP * 1.0); dn.exclude = [pl.get_rid()]
		if ss.intersect_ray(dn).is_empty(): continue
		sc0 = minf(sc0, 7.0) - c.distance_to(pl.global_position) * 0.01
		if sc0 > bs: bs = sc0; best = c
	print("open spot ", best, " clear ", bs)
	if "move" in OS.get_cmdline_user_args(): pl.global_position = best + Vector3.UP * 0.1
	for i in 40: await physics_frame
	var cam := root.get_viewport().get_camera_3d()
	var fw := -cam.global_transform.basis.z; fw.y = 0; fw = fw.normalized(); var rt := fw.cross(Vector3.UP)
	var p0: Vector3 = pl.global_position
	var spots := [p0 + fw * 3.2 - rt * 1.9, p0 + fw * 4.6 + rt * 1.7]
	var k := 0
	for aid in G.ais:
		var cb: CoopBot = G.ais[aid]
		cb.global_position = NavigationServer3D.map_get_closest_point(nm, spots[k % 2]) + Vector3.UP * 0.05; cb.look_at(p0 + fw * 9.0, Vector3.UP); cb.rotation.x = 0; cb.rotation.z = 0
		cb.process_mode = Node.PROCESS_MODE_DISABLED; k += 1
	for i in 10: await physics_frame
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	_build(sc, pl, G)
	for t in [0.0, 0.08, 0.22, 0.42, 0.7, 1.1, 1.6]:
		_update(t); await _shot("t%03d" % int(t * 100))
	# overview: a camera up and behind, same moment as the 0.42 frame
	_update(0.3)
	var oc := Camera3D.new(); sc.add_child(oc); oc.fov = 60
	oc.fov = 70; oc.global_position = p0 - fw * 2.0 + Vector3.UP * 14.0; oc.look_at(p0 + fw * 1.5, Vector3.UP); oc.current = true
	await _shot("over")
	_update(0.9); await _shot("over2")
	quit()
func _build(sc: Node, pl: Node3D, G) -> void:
	fx = Node3D.new(); sc.add_child(fx)
	var p0 := pl.global_position + Vector3.UP * 0.06
	fx.global_position = p0
	var pm := PlaneMesh.new(); pm.size = Vector2(2, 2)
	ring = MeshInstance3D.new(); ring.mesh = pm; ring.material_override = _mat(RING_SH); fx.add_child(ring)
	fill = MeshInstance3D.new(); fill.mesh = pm; fill.material_override = _mat(FILL_SH); fx.add_child(fill); fill.position.y = -0.01
	var sm := SphereMesh.new(); sm.radius = 1.0; sm.height = 2.0; sm.is_hemisphere = true; sm.radial_segments = 48; sm.rings = 16
	dome = MeshInstance3D.new(); dome.mesh = sm; dome.material_override = _mat(DOME_SH); fx.add_child(dome)
	var fm := SphereMesh.new(); fm.radius = 0.12; fm.height = 0.24
	flash = MeshInstance3D.new(); flash.mesh = fm; flash.material_override = _mat(DOME_SH); sc.add_child(flash)
	flash.global_position = pl.global_position + Vector3.UP * 1.05 + (-root.get_viewport().get_camera_3d().global_transform.basis.z) * 0.45
	var list: Array = [pl]
	for aid in G.ais: list.append(G.ais[aid])
	for n in list:
		var e := {"n": n, "d": Vector2(n.global_position.x - p0.x, n.global_position.z - p0.z).length(), "sp": []}
		var l := Label3D.new(); l.text = "+35"; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.font_size = 96; l.pixel_size = 0.004
		l.modulate = Color(0.5, 1.0, 0.68); l.outline_modulate = Color(0.03, 0.2, 0.08); l.outline_size = 22; l.no_depth_test = true
		sc.add_child(l); e["lbl"] = l
		var qm := QuadMesh.new(); qm.size = Vector2(0.24, 0.24)
		for i in 10:
			var q := MeshInstance3D.new(); q.mesh = qm; q.material_override = _mat(SPARK_SH); sc.add_child(q); e["sp"].append(q)
		var ov := _mat(BODY_SH); e["ov"] = ov
		var cm := CylinderMesh.new(); cm.top_radius = 0.55; cm.bottom_radius = 0.7; cm.height = 2.4; cm.cap_top = false; cm.cap_bottom = false
		var col := MeshInstance3D.new(); col.mesh = cm; col.material_override = _mat(DOME_SH); sc.add_child(col); e["col"] = col
		for mi in n.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).material_overlay = ov
		who.append(e)
func _ease(x: float) -> float: x = clampf(x, 0, 1); return 1.0 - pow(1.0 - x, 3.0)
func _update(t: float) -> void:
	var r := maxf(R * _ease(t / 0.5), 0.05)
	ring.scale = Vector3(r, 1, r); fill.scale = Vector3(r, 1, r); dome.scale = Vector3(1, 0.3, 1) * maxf(R * _ease(t / 0.4), 0.05)
	(ring.material_override as ShaderMaterial).set_shader_parameter("a", 1.0 - smoothstep(0.55, 1.1, t))
	(fill.material_override as ShaderMaterial).set_shader_parameter("a", (1.0 - smoothstep(0.3, 0.9, t)) * 0.9)
	(dome.material_override as ShaderMaterial).set_shader_parameter("a", 0.55 * (1.0 - smoothstep(0.08, 0.45, t)))
	(flash.material_override as ShaderMaterial).set_shader_parameter("a", 1.0 - smoothstep(0.0, 0.18, t))
	flash.scale = Vector3.ONE * (1.0 + t * 8.0)
	for e in who:
		var th: float = 0.0 if e["d"] < 0.5 else _hit_t(e["d"])
		var u := t - th
		var on := u >= 0.0
		var n: Node3D = e["n"]; var base := n.global_position
		var l: Label3D = e["lbl"]
		l.visible = on and u < 1.6; l.global_position = base + Vector3.UP * (2.05 + 0.45 * _ease(u / 1.2))
		l.modulate.a = 1.0 - smoothstep(1.0, 1.6, u); l.outline_modulate.a = l.modulate.a
		l.scale = Vector3.ONE * (1.0 + 0.5 * (1.0 - _ease(u / 0.2)))
		(e["ov"] as ShaderMaterial).set_shader_parameter("a", (smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.5, 1.4, u))) if on else 0.0)
		var col: MeshInstance3D = e["col"]; col.visible = on and u < 0.7
		col.global_position = base + Vector3.UP * 1.2; col.scale = Vector3(1.0 - 0.4 * _ease(u / 0.6), 0.6 + 0.6 * _ease(u / 0.3), 1.0 - 0.4 * _ease(u / 0.6))
		(col.material_override as ShaderMaterial).set_shader_parameter("a", (0.45 if e["d"] < 0.5 else 1.0) * (1.0 - smoothstep(0.15, 0.7, u)))
		var i := 0
		for q in e["sp"]:
			var ph := float(i) / 10.0; var ang := ph * TAU * 1.618 * 3.0; var rr := 0.28 + 0.12 * sin(ph * 17.0)
			var uu := u - ph * 0.35
			q.visible = on and uu > 0.0 and uu < 1.1
			q.global_position = base + Vector3(cos(ang) * rr, 0.25 + uu * 1.5 + ph * 0.3, sin(ang) * rr)
			(q.material_override as ShaderMaterial).set_shader_parameter("a", 1.0 - smoothstep(0.6, 1.1, uu))
			q.scale = Vector3.ONE * (0.7 + 0.6 * sin(ph * 9.0) * sin(ph * 9.0))
			i += 1
func _hit_t(d: float) -> float:          # when the growing ring reaches distance d
	var x := clampf(d / R, 0, 0.999); return 0.5 * (1.0 - pow(1.0 - x, 1.0 / 3.0))
