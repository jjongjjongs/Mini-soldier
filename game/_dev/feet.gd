extends Node3D
func _ready() -> void:
	var s := Soldier.new(); add_child(s); s.setup(Color(0.9, 0.6, 0.2))
	s._oneshot = 99999.0
	for a in [["Idle", 0.3], ["Walk", 0.3], ["Crouch_Idle", 0.4], ["Crouch_Fwd", 0.3], ["Crouch_Fwd", 0.7]]:
		s._ap.play(a[0]); s._ap.seek(a[1], true)
		for k in 4: await get_tree().process_frame
		var sk: Skeleton3D = s._tgt
		var ys := []
		for f in ["Foot.L", "Foot.R", "Foot.L_end", "Foot.R_end"]:
			var i := sk.find_bone(f)
			if i >= 0: ys.append(snappedf((sk.global_transform * sk.get_bone_global_pose(i)).origin.y, 0.01))
		var hi := sk.find_bone("Hips")
		print("%-12s t=%.1f  feet y=%s  hips y=%.2f" % [a[0], a[1], str(ys), (sk.global_transform * sk.get_bone_global_pose(hi)).origin.y])
	get_tree().quit()
