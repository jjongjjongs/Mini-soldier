extends Node3D
# walk cycle, feet close-up from behind and from the right
const TIMES := [0.0, 0.15, 0.3, 0.45, 0.6, 0.75]
func _ready() -> void:
	var cam := Camera3D.new(); add_child(cam); cam.current = true; cam.fov = 40
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, -150, 0); add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-30, 30, 0); l2.light_energy = 0.7; add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.11, 0.14, 0.17)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.85, 0.85, 0.9)
	we.environment = e; add_child(we)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(6, 6); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.2, 0.24, 0.27); fl.material_override = fm; add_child(fl)
	var s := Soldier.new(); add_child(s); s.setup(Color(0.95, 0.62, 0.24))
	s.set_process(false)
	var anim: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "Walk"
	var views := [[Vector3(0.0, 0.55, 1.6), Vector3(0, 0.3, 0)], [Vector3(1.6, 0.5, 0.0), Vector3(0, 0.3, 0)], [Vector3(-0.9, 0.6, -1.4), Vector3(0, 0.3, 0)]]
	var r := 0
	for v in views:
		var c := 0
		for t in TIMES:
			s._ap.play(anim)
			cam.position = v[0]; cam.look_at(v[1])
			for k in 3:
				s._ap.seek(t, true); s._retarget(); s._update_gun()
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("/tmp/f2/%d_%d.png" % [r, c]); c += 1
		r += 1
	get_tree().quit()
