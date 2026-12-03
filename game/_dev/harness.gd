extends Node3D
var anims := ["Pistol_Shoot", "Death01", "Sprint"]
func _ready() -> void:
	var cam := Camera3D.new(); add_child(cam)
	cam.position = Vector3(0.7, 1.6, 4.0); cam.look_at(Vector3(0.7, 1.0, 0)); cam.current = true
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 30, 0); add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55, 0.6, 0.65)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.7, 0.7)
	we.environment = e; add_child(we)
	var s := Soldier.new(); add_child(s); s.setup(Color(0.9, 0.6, 0.2))
	s.rotation.y = PI * 0.5
	var anim_inst: Node3D = s.get_child(1)
	anim_inst.position.x = 1.4
	for n in s._all(anim_inst):
		if n is MeshInstance3D: n.visible = true
	s._oneshot = 99999.0
	for a in anims:
		s._ap.play(a); s._ap.seek(0.35, true)
		for i in 6: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/rt_%s.png" % a)
	get_tree().quit()
