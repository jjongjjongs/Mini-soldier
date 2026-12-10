class_name BoardShot
extends RefCounted
## the picture the game takes of a 제작 item for the share board (960 x 540): a map from one of four corners,
## a skin on its character, a gun, an effect's card. `n` picks the angle (다시 찍기 = the next one).

static func angles(kind: String) -> int:
	return {"map": 4, "skin": 4, "gun": 3}.get(kind, 1)

static func shoot(host: Node, it: Dictionary, n := 0) -> Image:
	var vp := SubViewport.new(); vp.size = Board.PIC; vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.msaa_3d = Viewport.MSAA_2X
	host.add_child(vp)
	var frames := 4
	match String(it.get("kind", "")):
		"map": _map(vp, it["data"], n); frames = 6
		"skin": _skin(vp, it["data"], n); frames = 6
		"gun": _gun(vp, it["data"], n)
		_:
			vp.disable_3d = true
			vp.add_child(WorkshopScreen.thumb(it, Vector2(Board.PIC)))
	for i in frames: await host.get_tree().process_frame
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img

static func _env(vp: SubViewport, night: bool, sky_bg: bool, amb: Color) -> void:
	var we := WorldEnvironment.new(); var e := Environment.new()
	if sky_bg:
		var sky := ProceduralSkyMaterial.new()
		sky.sky_top_color = Color(0.04, 0.05, 0.1) if night else Color(0.42, 0.52, 0.64)
		sky.sky_horizon_color = Color(0.1, 0.12, 0.2) if night else Color(0.72, 0.78, 0.84)
		sky.ground_bottom_color = sky.sky_horizon_color.darkened(0.3); sky.ground_horizon_color = sky.sky_horizon_color
		var s := Sky.new(); s.sky_material = sky; s.radiance_size = Sky.RADIANCE_SIZE_32
		e.background_mode = Environment.BG_SKY; e.sky = s
	else:
		e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.12, 0.14, 0.17)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = amb
	we.environment = e; vp.add_child(we)

static func _map(vp: SubViewport, d: Dictionary, n: int) -> void:
	var night := String(d.get("theme", "city")) == "night"
	MapKit.reset(night)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, -35, 0); sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.light_energy = 0.3 if night else 1.0; sun.light_color = Color(0.62, 0.72, 1.0) if night else Color(1, 1, 1)
	vp.add_child(sun)
	_env(vp, night, true, Color(0.3, 0.34, 0.48) if night else Color(0.78, 0.8, 0.84))
	var root := Node3D.new(); vp.add_child(root)
	root.add_child(MapGround.build(d, false, false))
	var top := 3.0
	for o in d.get("objs", []):
		if MapKit.is_marker(String(o[0])): continue
		root.add_child(MapKit.make(o, true))
		top = maxf(top, float(o[2]) + 2.0)
	var D := MapGround.dims(d)
	var S := float(maxi(D.x, D.y))
	var cam := Camera3D.new(); cam.fov = 46.0; cam.far = 600.0; vp.add_child(cam)
	var yaw := deg_to_rad(35.0 + 90.0 * (n % 4))
	var dist := S * 0.78 + top * 0.3
	var pitch := deg_to_rad(36.0)
	var tgt := Vector3(0, minf(top, 8.0) * 0.25, 0)
	cam.look_at_from_position(tgt + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist, tgt)

static func _skin(vp: SubViewport, d: Dictionary, n: int) -> void:
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, -150, 0); vp.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-30, 30, 0); l2.light_energy = 0.6; vp.add_child(l2)
	_env(vp, false, false, Color(0.8, 0.82, 0.86))
	var s := Soldier.new(); s.cosmetic = true
	s.body = String(d.get("body", "rookie")) if Soldier.CLASSES.has(String(d.get("body", ""))) else "rookie"
	s.skin = Workshop.skin_mats(d)
	vp.add_child(s)
	s.setup(Profile.suit_color(), Profile.kit_color())
	s.set_weapon("m4")
	s.drive(0.0, true)
	s.rotation.y = [0.55, -0.55, PI - 0.6, PI + 0.6][n % 4]
	var cam := Camera3D.new(); cam.fov = 23.0; vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.1, -4.3), Vector3(0, 0.8, 0))

static func _gun(vp: SubViewport, d: Dictionary, n: int) -> void:
	var lt := DirectionalLight3D.new(); lt.rotation_degrees = Vector3(-40, -30, 0); vp.add_child(lt)
	_env(vp, false, false, Color(0.7, 0.72, 0.76))
	var g := GunKit.build(d); var bb: Rect2 = GunKit.layout(d)["bb"]
	var piv := Node3D.new(); vp.add_child(piv)
	g.position = -Vector3(bb.get_center().x, bb.get_center().y, 0); piv.add_child(g)
	piv.rotation.y = [0.0, 0.5, -0.5][n % 3]
	var cam := Camera3D.new(); cam.fov = 30.0; vp.add_child(cam)
	var w := maxf(bb.size.x, bb.size.y * 1.9)
	cam.look_at_from_position(Vector3(0, 0.08, maxf(0.9, w * 1.25)), Vector3.ZERO)
