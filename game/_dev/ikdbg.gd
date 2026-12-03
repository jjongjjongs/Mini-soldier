extends SceneTree
func _init() -> void:
	var S = load("res://soldier.gd")
	var s = S.new(); root.add_child(s); s.setup(Color.RED)
	s._ap.play("Idle"); s._ap.seek(0.3, true); s._retarget()
	for side in ["R", "L"]:
		var u = s._bone_s(s._arm["UpperArm."+side]); var l = s._bone_s(s._arm["LowerArm."+side]); var h = s._bone_s(s._arm["Hand."+side])
		print(side, " shoulder=", u, " a=", u.distance_to(l), " b=", l.distance_to(h), " hand->mid=", h.distance_to(s._bone_s(s._arm["Middle2."+side])))
	for id in ["ak", "m4", "pistol"]:
		s.set_weapon(id); s._aim_b = 0.0; s._update_gun()
		var su = s._bone_s(s._arm["UpperArm.L"])
		print(id, " fore target dist from L shoulder=", su.distance_to(s._gun_s * (s._anchor("fore") + Vector3(-0.03,-0.075,0.02))) if s._wdef.has("fore") else 0, " handL=", s._bone_s(s._arm["Hand.L"]))
	var head = s._tgt.find_bone("Head")
	print("head=", s._bone_s(head), " neck=", s._bone_s(s._tgt.find_bone("Neck")))
	quit()
