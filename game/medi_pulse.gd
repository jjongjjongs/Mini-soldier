class_name MediPulse
extends Node3D
## 메디 펄스 (좀비 모드 보조무기): a green pulse from the emitter dish heals me and the squad mates within the
## radius (Weapons "medic": dmg = heal, area = radius, recharge = s per charge, mag = charges). It shoves nearby
## zombies back without hurting them. Lv3+: healed people take 20% less damage for 3 s; Lv5: a downed mate in
## range gets up (once per wave per user).
## This node is the look of one pulse (dome, ground ring, a light pillar + "+N" + rising crosses on everyone
## healed, a green rim on their bodies); static helpers dress the model (3 / 4 capsules, gold at Lv5, a used
## charge's capsule goes dark) and apply the pulse (solo, or co-op through NetGame).

const GUARD_T := 3.0
const DUR := 1.6

# ---------------------------------------------------------------- the model
static var _glass: StandardMaterial3D; static var _glow: StandardMaterial3D
static func _glass_mat() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new(); _glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.albedo_color = Color(0.85, 1.0, 0.92, 0.22); _glass.roughness = 0.05; _glass.metallic_specular = 0.9
	return _glass
static func _glow_mat() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new(); _glow.albedo_color = Color(0.3, 1.0, 0.55)
		_glow.emission_enabled = true; _glow.emission = Color(0.3, 1.0, 0.55); _glow.emission_energy_multiplier = 1.6
	return _glow
static var _dim: StandardMaterial3D
static func _dim_mat() -> StandardMaterial3D:
	if _dim == null:
		_dim = StandardMaterial3D.new(); _dim.albedo_color = Color(0.1, 0.2, 0.15); _dim.roughness = 0.35
	return _dim
## show the parts for a level: 3 capsules (4 from Lv4), steel or gold (Lv5) rings and caps
static func dress(m: Node, lv: int) -> void:
	if m == null: return
	var n4 := int(Weapons.leveled("medic", lv)["mag"] if lv > 0 else Weapons.W["medic"]["mag"]) >= 4
	var gold := lv >= 5
	var vis := {"C3": not n4, "V3": not n4, "C4": n4 and not gold, "C4g": n4 and gold, "V4": n4, "RimS": not gold, "RimG": gold}
	for k in 4: vis["L3_%d" % k] = not n4 and k < 3; vis["L4_%d" % k] = n4
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var key := _part(mi)
		if vis.has(key): (mi as Node3D).visible = vis[key]
		if key.begins_with("V"): (mi as MeshInstance3D).material_override = _glass_mat()     # (glTF glass comes in opaque)
		elif key.begins_with("L"): (mi as MeshInstance3D).material_override = _glow_mat()
	m.set_meta("medic_lv", lv)
## light the first `n` capsules (the one nearest the muzzle goes dark first)
static func charges(m: Node, n: int) -> void:
	if m == null or not is_instance_valid(m): return
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var key := _part(mi)
		if key.begins_with("L") and key.contains("_"):
			var k := int(key.get_slice("_", 1))
			(mi as MeshInstance3D).material_override = _glow_mat() if k < n else _dim_mat()
## the part name of a mesh (glTF import names the node after the Blender object, sometimes on the parent)
static func _part(mi: Node) -> String:
	for nm in [String(mi.name), String(mi.get_parent().name) if mi.get_parent() else ""]:
		for k in ["C4g", "C3", "C4", "V3", "V4", "RimS", "RimG"]:
			if nm == k: return k
		if nm.length() == 4 and nm[0] == "L" and nm[2] == "_": return nm
	return ""

# ---------------------------------------------------------------- applying a pulse
## stats for a level (lv 0 = not upgraded)
static func stats(lv: int) -> Dictionary:
	return Weapons.leveled("medic", lv) if lv > 0 else Weapons.W["medic"]

## my own pulse (the player pressed 치료): heal, shove, show; in co-op everyone else is told
static func fire_mine(pl: PlayerBody, lv: int) -> void:
	var at := pl.global_position
	var rev := false
	if int(stats(lv).get("revive", 0)) > 0 and Net.game and pl.get_meta("medic_rev_wave", -1) != Controls.wave:
		for n in _downed_near(at, stats(lv)):
			rev = true
		if rev: pl.set_meta("medic_rev_wave", Controls.wave)
	if Net.active() and Net.game: Net.p_event.rpc("medic", [at, lv, rev])
	apply(pl.get_tree().current_scene, at, lv, rev)

## a pulse at `at` (mine, a teammate's or an AI's): what this phone owns gets healed / shoved, and it is shown
static func apply(scene: Node, at: Vector3, lv: int, rev: bool) -> void:
	var w := stats(lv)
	var heal := int(w["dmg"][0]); var R := float(w["area"]); var guard := float(w.get("guard", 0.0))
	var shown := []
	var G = Net.game if Net.active() else null
	var pl: PlayerBody = G.player if G else (scene.get("player") if scene else null)
	# my own soldier
	if is_instance_valid(pl) and _flat(pl.global_position, at) <= R:
		if G and G.downed and rev:
			G.revive_me(heal); Fx.healed(heal, Controls.view_fp)
			shown.append([pl, heal])
		elif pl.alive and not (G and (G.downed or G.dead)):
			var got := mini(heal, Controls.hp_max - Controls.hp)
			Controls.hp = mini(Controls.hp_max, Controls.hp + heal)
			Fx.healed(got, Controls.view_fp)
			if guard > 0.0: guard_on(pl, guard)
			shown.append([pl, got])
	if G:
		for id in G.puppets:                              # teammates (and, on a client, the host's AI mates)
			var rp: RemotePlayer = G.puppets[id]
			if not is_instance_valid(rp) or _flat(rp.global_position, at) > R: continue
			if rp.alive: shown.append([rp, mini(heal, maxi(0, Controls.hp_max - rp.hp))])
			elif rp.downed and rev: shown.append([rp, heal])
		if Net.is_host():
			for aid in G.ais:
				var cb: CoopBot = G.ais[aid]
				if not is_instance_valid(cb) or _flat(cb.global_position, at) > R: continue
				if cb.downed and rev:
					cb.get_up(heal); shown.append([cb, heal])
				elif cb.alive:
					var got := mini(heal, Controls.hp_max - cb.hp)
					cb.hp = mini(Controls.hp_max, cb.hp + heal)
					if guard > 0.0: guard_on(cb, guard)
					shown.append([cb, got])
	# zombies: shoved back (whoever owns them - solo or the host)
	if G == null or Net.is_host():
		var push := float(w.get("push", 2.0))
		for z in scene.get_tree().get_nodes_in_group("zombie"):
			if not is_instance_valid(z) or z.get("_dead"): continue
			var zp: Vector3 = (z as Node3D).global_position
			var d := _flat(zp, at)
			if d > R * 0.6: continue
			var dir := zp - at; dir.y = 0.0
			dir = dir.normalized() if dir.length() > 0.05 else Vector3.FORWARD
			if z.has_method("knock"): z.knock(dir * push * 5.5 * (1.0 - d / (R * 0.6) * 0.4), 0.3)
	var fx := MediPulse.new(); fx.R = R; fx.gold = lv >= 5; fx.who = shown
	scene.add_child(fx); fx.global_position = at + Vector3.UP * 0.06
	Sfx.play_at("medic", at, -2.0)

## Lv3+: 20% less damage for a few seconds after a heal
static func guard_on(n: Node, g: float) -> void:
	n.set_meta("guard_until", Time.get_ticks_msec() + int(GUARD_T * 1000.0)); n.set_meta("guard", g)
static func guarded(n: Node, dmg: int) -> int:
	if dmg <= 0 or not n.has_meta("guard_until") or Time.get_ticks_msec() > int(n.get_meta("guard_until")): return dmg
	return maxi(1, int(round(float(dmg) * (1.0 - float(n.get_meta("guard", 0.0))))))
static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length() if absf(a.y - b.y) < 3.0 else INF
static func _downed_near(at: Vector3, w: Dictionary) -> Array:
	var out := []
	var G = Net.game
	if G == null: return out
	if G.downed and is_instance_valid(G.player) and _flat(G.player.global_position, at) <= float(w["area"]): out.append(G.player)
	for id in G.puppets:
		var rp: RemotePlayer = G.puppets[id]
		if is_instance_valid(rp) and rp.downed and _flat(rp.global_position, at) <= float(w["area"]): out.append(rp)
	for aid in G.ais:
		var cb: CoopBot = G.ais[aid]
		if is_instance_valid(cb) and cb.downed and _flat(cb.global_position, at) <= float(w["area"]): out.append(cb)
	return out

# ---------------------------------------------------------------- the look of one pulse
var R := 6.0
var gold := false
var who := []            # [node, amount]
var _t := 0.0
var _ring: MeshInstance3D; var _fill: MeshInstance3D; var _dome: MeshInstance3D
var _per := []           # {n, d, lbl, sp[], col, ov, meshes[]}

const RING_SH := """
shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float a = 1.0; uniform float w = 0.06; uniform vec3 edge_col = vec3(0.32, 1.0, 0.58);
void fragment() { vec2 p = UV * 2.0 - 1.0; float r = length(p);
	float edge = smoothstep(1.0 - w * 2.5, 1.0 - w, r) * (1.0 - smoothstep(1.0 - w * 0.5, 1.0, r));
	float inner = smoothstep(0.55, 0.98, r) * (1.0 - smoothstep(0.98, 1.0, r)) * 0.35;
	float ang = atan(p.y, p.x); float ticks = step(0.75, fract(ang / 6.2832 * 24.0)) * smoothstep(0.86, 0.9, r) * (1.0 - smoothstep(0.92, 0.94, r));
	ALBEDO = edge_col * edge * 1.6 + vec3(0.32, 1.0, 0.58) * (inner + ticks * 0.9); ALPHA = a; }
"""
const FILL_SH := """
shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float a = 1.0;
void fragment() { vec2 p = UV * 2.0 - 1.0; float r = length(p);
	vec2 g = abs(fract(p * 5.0) - 0.5); float plus = step(g.x, 0.06) * step(g.y, 0.22) + step(g.y, 0.06) * step(g.x, 0.22);
	float m = (1.0 - smoothstep(0.85, 1.0, r)) * (0.18 + min(plus, 1.0) * 0.35 * smoothstep(0.2, 0.9, r));
	ALBEDO = vec3(0.3, 1.0, 0.55) * m; ALPHA = a; }
"""
const GLOW_SH := """
shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float a = 1.0; uniform vec3 col = vec3(0.35, 1.0, 0.6);
void fragment() { float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5); ALBEDO = col * f * 1.4; ALPHA = a; }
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
static var _sh := {}
static func _mat(code: String) -> ShaderMaterial:
	if not _sh.has(code):
		var s := Shader.new(); s.code = code; _sh[code] = s
	var m := ShaderMaterial.new(); m.shader = _sh[code]; return m
static var _plane: PlaneMesh; static var _half: SphereMesh; static var _quad: QuadMesh; static var _tube: CylinderMesh
static func _meshes() -> void:
	if _plane: return
	_plane = PlaneMesh.new(); _plane.size = Vector2(2, 2)
	_half = SphereMesh.new(); _half.radius = 1.0; _half.height = 2.0; _half.is_hemisphere = true; _half.radial_segments = 40; _half.rings = 12
	_quad = QuadMesh.new(); _quad.size = Vector2(0.22, 0.22)
	_tube = CylinderMesh.new(); _tube.top_radius = 0.5; _tube.bottom_radius = 0.62; _tube.height = 2.2; _tube.cap_top = false; _tube.cap_bottom = false; _tube.radial_segments = 24; _tube.rings = 1

func _ready() -> void:
	_meshes()
	var gc := Vector3(1.0, 0.8, 0.35) if gold else Vector3(0.32, 1.0, 0.58)
	_ring = _mi(_plane, _mat(RING_SH), self); (_ring.material_override as ShaderMaterial).set_shader_parameter("edge_col", gc)
	_fill = _mi(_plane, _mat(FILL_SH), self); _fill.position.y = -0.01
	_dome = _mi(_half, _mat(GLOW_SH), self)
	for e in who:
		var n: Node3D = e[0]
		if not is_instance_valid(n): continue
		var p := {"n": n, "d": Vector2(n.global_position.x - global_position.x, n.global_position.z - global_position.z).length(), "sp": [], "amt": int(e[1])}
		if n is PlayerBody and Controls.view_fp: continue          # my own view: the screen wash + number (Fx.healed) instead
		var l := Label3D.new(); l.text = "+%d" % int(e[1]); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.font_size = 96; l.pixel_size = 0.004
		l.modulate = Color(0.5, 1.0, 0.68); l.outline_modulate = Color(0.03, 0.2, 0.08); l.outline_size = 22; l.no_depth_test = true
		l.visible = false; add_child(l); p["lbl"] = l
		for i in 8:
			var q := _mi(_quad, _mat(SPARK_SH), self); q.visible = false; p["sp"].append(q)
		var col := _mi(_tube, _mat(GLOW_SH), self); col.visible = false; p["col"] = col
		(col.material_override as ShaderMaterial).set_shader_parameter("col", gc)
		var ov := _mat(BODY_SH); p["ov"] = ov; p["meshes"] = []
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			if g.material_overlay == null and g.visible:
				g.material_overlay = ov; p["meshes"].append(g)
		_per.append(p)
	_tick(0.0)

func _mi(mesh: Mesh, m: Material, parent: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; parent.add_child(mi); return mi

func _process(dt: float) -> void:
	_t += dt
	if _t > DUR:
		_cleanup(); queue_free(); return
	_tick(_t)

func _cleanup() -> void:
	for p in _per:
		for g in p["meshes"]:
			if is_instance_valid(g) and g.material_overlay == p["ov"]: g.material_overlay = null

static func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0); return 1.0 - pow(1.0 - x, 3.0)
func _hit_t(d: float) -> float:              # when the growing ring reaches distance d
	if d < 0.5: return 0.0
	var x := clampf(d / R, 0.0, 0.999); return 0.5 * (1.0 - pow(1.0 - x, 1.0 / 3.0))

func _tick(t: float) -> void:
	var r := maxf(R * _ease(t / 0.5), 0.05)
	_ring.scale = Vector3(r, 1, r); _fill.scale = Vector3(r, 1, r)
	_dome.scale = Vector3(1, 0.3, 1) * maxf(R * _ease(t / 0.4), 0.05)
	(_ring.material_override as ShaderMaterial).set_shader_parameter("a", 1.0 - smoothstep(0.55, 1.1, t))
	(_fill.material_override as ShaderMaterial).set_shader_parameter("a", (1.0 - smoothstep(0.3, 0.9, t)) * 0.9)
	(_dome.material_override as ShaderMaterial).set_shader_parameter("a", 0.55 * (1.0 - smoothstep(0.08, 0.45, t)))
	for p in _per:
		if not is_instance_valid(p["n"]): continue
		var n: Node3D = p["n"]
		var u: float = t - _hit_t(p["d"])
		var on := u >= 0.0
		var base := n.global_position
		var l: Label3D = p["lbl"]
		l.visible = on and u < 1.4 and int(p["amt"]) > 0
		l.global_position = base + Vector3.UP * (2.0 + 0.45 * _ease(u / 1.1))
		l.modulate.a = 1.0 - smoothstep(0.9, 1.4, u); l.outline_modulate.a = l.modulate.a
		l.scale = Vector3.ONE * (1.0 + 0.5 * (1.0 - _ease(u / 0.2)))
		(p["ov"] as ShaderMaterial).set_shader_parameter("a", (smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.5, 1.3, u))) if on else 0.0)
		var col: MeshInstance3D = p["col"]; col.visible = on and u < 0.7
		col.global_position = base + Vector3.UP * 1.1
		col.scale = Vector3(1.0 - 0.4 * _ease(u / 0.6), 0.6 + 0.6 * _ease(u / 0.3), 1.0 - 0.4 * _ease(u / 0.6))
		(col.material_override as ShaderMaterial).set_shader_parameter("a", (0.45 if p["d"] < 0.5 else 1.0) * (1.0 - smoothstep(0.15, 0.7, u)))
		var i := 0
		for q in p["sp"]:
			var ph := float(i) / 8.0; var ang := ph * TAU * 1.618 * 3.0; var rr := 0.28 + 0.12 * sin(ph * 17.0)
			var uu := u - ph * 0.35
			q.visible = on and uu > 0.0 and uu < 1.0
			q.global_position = base + Vector3(cos(ang) * rr, 0.25 + uu * 1.5 + ph * 0.3, sin(ang) * rr)
			(q.material_override as ShaderMaterial).set_shader_parameter("a", 1.0 - smoothstep(0.55, 1.0, uu))
			q.scale = Vector3.ONE * (0.7 + 0.6 * sin(ph * 9.0) * sin(ph * 9.0))
			i += 1
