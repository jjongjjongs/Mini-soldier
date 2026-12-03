extends Node3D
var shots := [["Idle", 0.3], ["Crouch_Idle", 0.4], ["Crouch_Fwd", 0.3], ["Crouch_Fwd", 0.7]]
func _ready() -> void:
	var cam := Camera3D.new(); add_child(cam)
	cam.position = Vector3(2.6, 0.25, 0.4); cam.look_at(Vector3(0, 0.45, 0.0)); cam.current = true
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 40, 0); add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.11, 0.14, 0.17)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.75, 0.78)
	we.environment = e; add_child(we)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(8, 8); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.25, 0.3, 0.33); fl.material_override = fm; add_child(fl)
	var s := Soldier.new(); add_child(s); s.setup(Color(0.95, 0.62, 0.24))
	s._oneshot = 99999.0
	var i := 0
	for sh in shots:
		s._ap.play(sh[0]); s._ap.seek(sh[1], true)
		for k in 5: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/mo_%d.png" % i)
		i += 1
	get_tree().quit()
