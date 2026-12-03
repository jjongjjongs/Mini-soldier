extends Node3D
# procedural "cock arm back" pose: aim UpperArm.R up/back and LowerArm.R up, over a Pistol_Idle base
func _aim(s, bone: String, child: String, dir_s: Vector3) -> void:
	var sk: Skeleton3D = s._tgt
	var rt: Transform3D = s._rel(sk)
	var b := sk.find_bone(bone); var c := sk.find_bone(child)
	var gb := sk.get_bone_global_pose(b); var gc := sk.get_bone_global_pose(c)
	var cur := ((rt * gc.origin) - (rt * gb.origin)).normalized()
	var q: Quaternion = s._arc(cur, dir_s.normalized())           # rotate in soldier space
	var kt: Quaternion = s._kt
	var new_g: Quaternion = kt.inverse() * q * kt * gb.basis.get_rotation_quaternion()
	var p := sk.get_bone_parent(b)
	var pg := sk.get_bone_global_pose(p).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(b, pg.inverse() * new_g)
func _ready() -> void:
	var cam := Camera3D.new(); add_child(cam)
	cam.position = Vector3(2.3, 1.1, 0.4); cam.look_at(Vector3(0, 0.9, 0.0)); cam.current = true
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 40, 0); add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.11, 0.14, 0.17)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.75, 0.78)
	we.environment = e; add_child(we)
	var s := Soldier.new(); add_child(s); s.setup(Color(0.95, 0.62, 0.24))
	s._oneshot = 99999.0
	s._ap.play("Idle"); s._ap.seek(0.3, true)
	for k in 3: await get_tree().process_frame
	s.set_process(false)
	s._retarget()
	_aim(s, "UpperArm.R", "LowerArm.R", Vector3(0.25, 0.25, 1.0))   # elbow up & back (+Z = behind)
	_aim(s, "LowerArm.R", "Hand.R", Vector3(0.0, 1.0, 0.45))       # forearm up, hand above shoulder
	for k in 3: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/mo_windup.png")
	get_tree().quit()
