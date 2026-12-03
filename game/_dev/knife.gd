extends Node3D
# knife model thumbnails + SWAT holding the bayonet in melee poses
func _all(n):
	var o=[n]
	for c in n.get_children(): o += _all(c)
	return o
func _local_aabb(root: Node3D) -> AABB:
	var out := AABB(); var first := true
	for c in _all(root):
		if c is MeshInstance3D:
			var t := Transform3D.IDENTITY; var cur: Node = c
			while cur != root:
				t = (cur as Node3D).transform * t; cur = cur.get_parent()
			var a: AABB = t * (c as MeshInstance3D).get_aabb()
			out = a if first else out.merge(a); first = false
	return out
func _env() -> Camera3D:
	var cam := Camera3D.new(); add_child(cam); cam.current = true
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-35, -140, 0); add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-30, 40, 0); l2.light_energy = 0.6; add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.11, 0.14, 0.17)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.85, 0.85, 0.9)
	we.environment = e; add_child(we)
	return cam
func _ready() -> void:
	var cam := _env()
	# 1) model thumbnails
	var i := 0
	for nm in ["q-guns50-bayonet", "q-guns50-bayonet-2"]:
		var g: Node3D = (load("res://_dev/rguns/%s.glb" % nm) as PackedScene).instantiate()
		add_child(g); await get_tree().process_frame
		var a := _local_aabb(g); var sz := maxf(a.size.x, maxf(a.size.y, a.size.z)); var c := a.get_center()
		cam.position = c + Vector3(sz * 0.08, sz * 0.15, sz * 1.1); cam.look_at(c)
		for k in 3: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/knife_m%d.png" % i)
		print(nm, " size=", a.size); g.queue_free(); i += 1
	# 2) SWAT holding bayonet
	var s := Soldier.new(); add_child(s); s.setup(Color(0.95, 0.62, 0.24))
	s._oneshot = 99999.0
	for c2 in s._gun.get_children(): c2.visible = false
	var m: Node3D = (load("res://_dev/rguns/q-guns50-bayonet.glb") as PackedScene).instantiate()
	var a2 := _local_aabb(m); var L := maxf(a2.size.x, a2.size.z); var sc := 0.30 / L
	s._gun.add_child(m)
	m.rotation.y = PI * 0.5; m.scale = Vector3.ONE * sc
	m.position = -(Basis(Vector3.UP, PI * 0.5) * (a2.get_center() * sc)) + Vector3(0, 0.0, -0.06)
	cam.position = Vector3(-1.05, 1.3, -0.95); cam.look_at(Vector3(0.05, 1.05, -0.3))
	var j := 0
	for sh in [["Sword_Idle", 0.4], ["Sword_Attack", 0.25], ["Sword_Attack", 0.45], ["Punch_Jab", 0.15], ["Punch_Cross", 0.2]]:
		s._ap.play(sh[0]); s._ap.seek(sh[1], true)
		for k in 4: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/knife_h%d.png" % j); j += 1
	get_tree().quit()
