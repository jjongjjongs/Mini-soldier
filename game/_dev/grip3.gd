extends Node3D
# grip review v3: every weapon, ready + aim, several angles (uses Soldier as in game)
const IDS := ["ak", "m4", "mp5", "shotgun", "sniper", "rpk", "pistol", "revolver", "knife"]
# [anim, t, aiming, cam pos, look]
const SHOTS := [
	["Idle", 0.3, false, Vector3(1.55, 1.3, -0.4), Vector3(0, 1.08, -0.4)],
	["Idle", 0.3, false, Vector3(-1.05, 1.4, -1.45), Vector3(0, 1.08, -0.3)],
	["Pistol_Idle", 0.3, true, Vector3(1.55, 1.35, -0.45), Vector3(0, 1.15, -0.45)],
	["Pistol_Idle", 0.3, true, Vector3(-1.05, 1.45, -1.45), Vector3(0, 1.15, -0.3)],
	["Jog_Fwd", 0.25, false, Vector3(1.6, 1.3, -0.35), Vector3(0, 1.0, -0.35)],
	["Pistol_Idle", 0.3, true, Vector3(0.5, 1.6, 1.4), Vector3(0, 1.2, -3.0)],
	["Crouch_Idle", 0.4, false, Vector3(-1.1, 0.95, -1.4), Vector3(0, 0.65, -0.2)],
]
var only := []
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: only = args[0].split(",")
	var cam := Camera3D.new(); add_child(cam); cam.current = true; cam.fov = 45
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
	var wi := 0
	for id in IDS:
		if only.size() > 0 and not only.has(id): wi += 1; continue
		s.set_weapon(id)
		var vi := 0
		for sh in SHOTS:
			s._ap.play(sh[0]); s._crouch = sh[0].begins_with("Crouch")
			s._aiming = sh[2]; s._aim_b = 1.0 if sh[2] else 0.0
			cam.position = sh[3]; cam.look_at(sh[4])
			for k in 3:
				s._ap.seek(sh[1], true)
				s._retarget(); s._update_gun()
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("/tmp/g3/%d_%d.png" % [wi, vi]); vi += 1
		wi += 1
	get_tree().quit()
