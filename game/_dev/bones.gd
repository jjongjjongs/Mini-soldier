extends SceneTree
func _init() -> void:
	for path in ["res://assets/soldier/Swat.glb", "res://assets/soldier/AnimationLibrary_Godot_Standard.gltf"]:
		var n = load(path).instantiate()
		for c in n.find_children("*", "Skeleton3D", true, false):
			var out := []
			for i in c.get_bone_count():
				var nm: String = c.get_bone_name(i)
				if nm.to_lower().contains("foot") or nm.to_lower().contains("toe") or nm.to_lower().contains("heel"): out.append("%s<-%s" % [nm, c.get_bone_name(c.get_bone_parent(i))])
			print(path.get_file(), ": ", out)
	quit()
