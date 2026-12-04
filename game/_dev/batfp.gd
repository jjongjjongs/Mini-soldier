extends SceneTree
## 시안 (mockup only): swing A in first person, staged in a zombie match on the bridge (1인칭). The game's own
## view model is hidden and the bat is posed the same way the view model poses the axe: the bat in camera
## space, the equipped body's own arms (arms_only) placed under the camera and reaching for the handle.
## Frames -> /tmp/batfp/<nn>.png   args: body (default: the equipped one)
const BatSoldier := preload("res://_dev/bat_soldier.gd")
const S := 0.62                    # ViewModel.S: the first-person rig is a scaled-down copy close to the camera
# [s, hands' midpoint from the shoulders' midpoint (arm lengths, camera space), barrel direction (camera space)]
# [s, hands' midpoint (camera space, arm lengths), barrel direction (camera space)]; the shoulders follow the
# fists from below / behind (as the view model does for the axe), so the arms always reach and stay low
const FP_KEYS := [
	[0.00, Vector3(0.55, -0.62, -1.15), Vector3(0.40, 0.75, -0.52)],    # ready: fists low right, barrel up in the top-right
	[0.24, Vector3(0.85, -0.40, -0.90), Vector3(0.70, 0.55, 0.45)],     # load: pulled back right, barrel up behind (leaves the frame)
	[0.40, Vector3(0.65, -0.52, -1.20), Vector3(0.80, 0.22, -0.56)],    # launch: barrel comes in flat from the right
	[0.50, Vector3(0.10, -0.50, -1.35), Vector3(-0.45, 0.28, -0.85)],   # contact: sweeping across the crosshair
	[0.66, Vector3(-0.60, -0.52, -1.20), Vector3(-0.85, 0.25, -0.46)],  # follow-through out to the left
	[0.84, Vector3(-0.85, -0.40, -0.90), Vector3(-0.70, 0.50, 0.40)],   # finish: up behind to the left (leaves the frame)
	[1.00, Vector3(0.55, -0.62, -1.15), Vector3(0.40, 0.75, -0.52)],
]
static func key_at(s: float) -> Array:
	var i := 0
	while i < FP_KEYS.size() - 2 and s > float(FP_KEYS[i + 1][0]): i += 1
	var a: Array = FP_KEYS[i]; var b: Array = FP_KEYS[i + 1]
	var t := clampf((s - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	return [(a[1] as Vector3).lerp(b[1], t), (a[2] as Vector3).normalized().slerp((b[2] as Vector3).normalized(), t)]
func _initialize() -> void: _run()
func C(): return root.get_node("Controls")
func _run() -> void:
	await process_frame
	root.size = Vector2i(1600, 738)
	DirAccess.make_dir_recursive_absolute("/tmp/batfp")
	var args := OS.get_cmdline_user_args()
	C().reset(); C().sel_map = "bridge"; C().wave_mode = 5; C().view_fp = true
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	for n in sc.find_children("*", "WaveManager", true, false): n.process_mode = Node.PROCESS_MODE_DISABLED
	for u in sc.find_children("*", "UpgradeShop", true, false): u.visible = false; u.process_mode = Node.PROCESS_MODE_DISABLED
	for z in sc.get_tree().get_nodes_in_group("zombie"): z.queue_free()
	pl.set_physics_process(false)
	pl.global_position = Vector3(-2, 0.25, 17); pl.aim_yaw = 0.0; pl.aim_pitch = -3.0; pl.rotation.y = 0.0
	for i in 10: await process_frame
	var nav: RID = sc.get_world_3d().navigation_map
	for p in [Vector2(0.2, 2.1), Vector2(-1.3, 3.6), Vector2(1.5, 4.2)]:      # one zombie in swing range, two behind
		var z := Zombie.new(); z.player = pl; sc.add_child(z)
		z.global_position = NavigationServer3D.map_get_closest_point(nav, pl.global_position + Vector3(p.x, 0, -p.y)) + Vector3(0, 0.05, 0)
		z.set_physics_process(false); z.look_at(Vector3(pl.global_position.x, z.global_position.y, pl.global_position.z), Vector3.UP)
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	if OS.has_environment("AXEREF"):                         # reference: the real fire axe in first person (the game's view model)
		C().loadout = ["m4", "pistol", "axe"]; pl._equip(2, true)
		for f in 30: pl.invuln_t = 99.0; await process_frame
		for sv in [0.0, 0.1, 0.22, 0.3, 0.36, 0.45, 0.56, 0.75]:
			for f in 2:
				pl._soldier._kick = 1.0 - sv if sv > 0.0 else 0.0
				await process_frame
			root.get_viewport().get_texture().get_image().save_png((OS.get_environment("AXEOUT") if OS.has_environment("AXEOUT") else "/tmp/batfp") + "/axe_%02d.png" % int(sv * 100))
		quit(); return
	var vm := cam.get_node_or_null("ViewModel")
	if vm: vm.visible = false; vm.process_mode = Node.PROCESS_MODE_DISABLED
	# the first-person rig, as ViewModel builds it
	var rig := Node3D.new(); cam.add_child(rig)
	var holder := Node3D.new(); rig.add_child(holder)
	var body := BatSoldier.new(); body.cosmetic = true
	body.body = args[0] if args.size() > 0 else Profile.equipped("body").substr(5)
	body.gear = Profile.equipped("gear").substr(5); body.skin = Profile.skin_mats(Profile.equipped("skin"))
	rig.add_child(body); body.setup(Profile.suit_color(), Profile.kit_color())
	body.fp_gun = true; body.arms_only()
	body.set_weapon("axe")
	body._wdef = {"len": 0.95, "kind": "bat", "grip": [0.10, 0.0], "butt": [0.05, 0.0], "fore": [0.15, 0.0]}
	var vlen := 0.95 * S
	var doc := GLTFDocument.new(); var st := GLTFState.new(); doc.append_from_file("/tmp/wm/bat.glb", st)
	var m: Node3D = doc.generate_scene(st); holder.add_child(m)
	var ab := AABB(); var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bx: AABB = (m.global_transform.affine_inverse() * g.global_transform) * g.get_aabb()
		ab = bx if first else ab.merge(bx); first = false
	var scl := vlen / maxf(ab.size.x, 0.001); var rb := Basis(Vector3.UP, PI * 0.5)
	m.transform = Transform3D(rb * Basis.from_scale(Vector3.ONE * scl), -(rb * (ab.get_center() * scl)))
	for f in 6: body.drive(0.0, true); await process_frame
	var k := vlen / maxf(body._len(), 0.001)                 # body -> view-model scale
	var rr: float = body._reach("R") * k
	var sw: float = body._bone_s(body._arm["UpperArm.R"]).distance_to(body._bone_s(body._arm["UpperArm.L"])) * k
	var mid := Vector3(0, -0.80, 0.10) * rr                   # shoulders below and just behind the eye
	var rs := mid + Vector3(sw * 0.5, 0, 0); var ls := mid - Vector3(sw * 0.5, 0, 0)
	var grip_c := Vector3(0, 0, (0.5 - 0.10) * vlen)          # holder space: hands' midpoint on the handle
	const N := 16
	for i in N + 4:
		var t := float((i - 4 + N) % N) / N
		var kk := key_at(t)
		var gp: Vector3 = (kk[0] as Vector3) * rr
		mid = gp + Vector3(0, -0.30, 0.95).normalized() * rr * 0.92
		rs = mid + Vector3(sw * 0.5, 0, 0); ls = mid - Vector3(sw * 0.5, 0, 0)
		var d: Vector3 = kk[1]
		var bas := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.9 else Vector3.BACK)
		holder.transform = Transform3D(bas, gp - bas * grip_c)
		# the body's arms under the camera (ViewModel._pose_body)
		var rs_m: Vector3 = body._bone_s(body._arm["UpperArm.R"]); var ls_m: Vector3 = body._bone_s(body._arm["UpperArm.L"])
		var xm := (rs_m - ls_m).normalized(); var ym := (Vector3.UP - xm * Vector3.UP.dot(xm)).normalized()
		var xt := (rs - ls).normalized(); var yt := (Vector3.UP - xt * Vector3.UP.dot(xt)).normalized()
		var r := Basis(xt, yt, xt.cross(yt)) * Basis(xm, ym, xm.cross(ym)).inverse()
		var b := r.scaled(Vector3.ONE * k)
		body.transform = Transform3D(b, rs - b * rs_m)
		body.transform.origin -= b * body.fp_shift
		body.fp_gun_xf = body.transform.affine_inverse() * holder.transform * Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO)
		body.drive(0.0, true)
		pl.invuln_t = 99.0
		await process_frame; await process_frame
		if i >= 4:                                             # (4 warm-up frames so the arms settle)
			var hr: Vector3 = (body._bone_s(body._arm["Hand.R"]) + body._bone_s(body._arm["Middle2.R"])) * 0.5
			var hl: Vector3 = (body._bone_s(body._arm["Hand.L"]) + body._bone_s(body._arm["Middle2.L"])) * 0.5
			print("FP s=%.2f R-hand %.3f L-hand %.3f" % [t, hr.distance_to(body._gun_s * (body._bat_grip("R")[0] as Vector3)), hl.distance_to(body._gun_s * (body._bat_grip("L")[0] as Vector3))])
			root.get_viewport().get_texture().get_image().save_png("/tmp/batfp/%02d.png" % (i - 4))
	print("BATFP done")
	quit()
