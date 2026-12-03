extends SceneTree
## renders the 제작 · 맵 catalogue cards: assets/mapkit/thumbs/<id>.png (3/4 view, transparent background), centred on
## each piece's box. ONLY=<ids> renders just those; ANGLES=1 renders each from four corners to /tmp/thumb_angles to pick a view.
## Pieces that read badly from the usual corner get their own view (VIEW):
##   d: from where (direction), k: distance factor, at: point looked at (else the box centre), h: look at this
##   fraction of the height, metal: lighten metal (it reads black with nothing to reflect), nofx: hide particles
const VIEW := {
	"bridge_stair": {"d": Vector3(-0.9, 0.75, 0.75), "k": 0.5, "light": Vector3(-50, -120, 0), "at": Vector3(3.6, 1.2, 0.0), "metal": true},
	"tunnel_corner": {"d": Vector3(-0.75, 0.55, 1.0)},                                   # (the open sides)
	"city_sign_stop": {"d": Vector3(0.75, 0.45, -1.0), "h": 0.7, "k": 0.7, "metal": true},  # (the sign's face)
	"city_trafficlight": {"d": Vector3(0.75, 0.45, -1.0), "h": 0.7, "k": 0.75, "metal": true},
	"traffic_light": {"h": 0.6, "k": 0.85, "metal": true},
	"streetlamp": {"h": 0.72, "k": 0.6, "metal": true},                                  # tall thin poles: the head, bigger
	"floodlight": {"h": 0.72, "k": 0.6, "metal": true},
	"utility_pole": {"h": 0.72, "k": 0.6, "metal": true},
	"city_streetlight_single": {"h": 0.72, "k": 0.65, "metal": true},
	"city_streetlight_double": {"h": 0.72, "k": 0.65, "metal": true},
	"chain_fence": {"d": Vector3(0.45, 0.35, 1.0), "k": 0.85, "metal": true},
	"pullup_bars": {"d": Vector3(0.45, 0.35, 1.0), "k": 0.85, "metal": true},
	"city_decal_doubleyellow_straight": {"d": Vector3(0.2, 1.0, 0.45), "k": 0.85},       # a road line: from above
	"bridge_lights": {"d": Vector3(0.2, 0.3, 1.0), "k": 0.8},
	"smoke": {"puffs": true, "at": Vector3(0, 1.5, 0), "k": 1.5},                                                          # see-through smoke cannot be drawn on a see-through card: solid puffs
}
const DEF_DIR := Vector3(0.75, 0.55, 1.0)
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	for sp in ["res://jump_piece.gd", "res://map_kit.gd"]: (load(sp) as GDScript).reload()   # (harness: compiled before the autoloads)
	var vp := SubViewport.new(); vp.size = Vector2i(160, 120); vp.transparent_bg = true; vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
	var cam := Camera3D.new(); cam.fov = 30; vp.add_child(cam)
	var l := DirectionalLight3D.new(); vp.add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.75, 0.78); we.environment = e; vp.add_child(we)
	var angles := OS.has_environment("ANGLES")
	if angles: DirAccess.make_dir_recursive_absolute("/tmp/thumb_angles")
	for id in MapKit.meta():
		if MapKit.is_marker(id): continue
		if OS.has_environment("ONLY") and not (id in OS.get_environment("ONLY").split(",")): continue
		var n := MapKit.make([id, 0, 0, 0, 0, 1.0, "", false], true)
		vp.add_child(n)
		var inf := MapKit.info(id); var v: Dictionary = VIEW.get(id, {})
		var s: Array = inf["size"]; var off: Array = inf.get("off", [0, 0])
		var r := Vector3(float(s[0]), float(s[1]), float(s[2])).length() * 0.5
		var c := Vector3(float(off[0]), float(inf.get("ymin", 0.0)) + float(s[1]) * float(v.get("h", 0.45)), float(off[1]))
		if v.has("at"): c = v["at"]
		var dist := r / tan(deg_to_rad(15.0)) * 1.05 * float(v.get("k", 1.0))
		if v.get("puffs", false):
			for g in n.find_children("*", "CPUParticles3D", true, false): (g as GeometryInstance3D).visible = false
			for i in 7:
				var pf := MeshInstance3D.new(); var sm := SphereMesh.new(); var rr := 0.22 + 0.07 * i
				sm.radius = rr; sm.height = rr * 1.6; sm.radial_segments = 12; sm.rings = 6; pf.mesh = sm
				var pmat := StandardMaterial3D.new(); pmat.albedo_color = Color(0.42, 0.41, 0.4).lerp(Color(0.72, 0.71, 0.7), i / 6.0); pmat.roughness = 1.0
				pf.material_override = pmat; pf.position = Vector3(0.18 * i + 0.2 * sin(i * 2.1), 0.45 + 0.42 * i, 0.15 * cos(i * 1.7)); n.add_child(pf)
		if v.get("fxlight", false):
			for g in n.find_children("*", "CPUParticles3D", true, false):
				var pc := g as CPUParticles3D
				pc.color_ramp = FxCos.ramp([Color(0.85, 0.85, 0.85, 0.0), Color(0.88, 0.88, 0.88, 0.8), Color(0.95, 0.95, 0.95, 0.0)])
				pc.preprocess = 4.0
				var pm := (pc.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
				pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; pc.material_override = pm
				pc.color_ramp = FxCos.ramp([Color(0.5, 0.5, 0.52, 0.0), Color(0.55, 0.55, 0.57, 0.5), Color(0.6, 0.6, 0.62, 0.0)])
		if v.get("metal", false) or v.get("nofx", false):
			for g in n.find_children("*", "GeometryInstance3D", true, false):
				if v.get("nofx", false) and (g is CPUParticles3D or g is GPUParticles3D): (g as GeometryInstance3D).visible = false
				if v.get("metal", false) and g is MeshInstance3D:
					var mi := g as MeshInstance3D
					for si in mi.mesh.get_surface_count():
						var m := mi.get_active_material(si) as StandardMaterial3D
						if m and m.metallic > 0.2: m = m.duplicate(); m.metallic = 0.15; m.roughness = maxf(m.roughness, 0.5); mi.set_surface_override_material(si, m)
		var dirs: Array = [Vector3(0.75, 0.55, 1.0), Vector3(-0.75, 0.55, 1.0), Vector3(-0.75, 0.55, -1.0), Vector3(0.75, 0.55, -1.0)] if angles else [v.get("d", DEF_DIR)]
		for k in dirs.size():
			var d: Vector3 = dirs[k]
			# the light from the camera's side, turned as the usual card has it (or as the view says)
			l.rotation_degrees = v["light"] if v.has("light") and not angles else Vector3(-45, rad_to_deg(atan2(d.x, d.z)) - 72.0, 0)
			cam.look_at_from_position(c + d.normalized() * dist, c)
			for i in 6: await process_frame
			var img := vp.get_texture().get_image()
			if angles: img.save_png("/tmp/thumb_angles/%s_%d.png" % [id, k])
			else: img.save_png("res://assets/mapkit/thumbs/%s.png" % id)
		n.queue_free()
	print("THUMBS done")
	quit()
