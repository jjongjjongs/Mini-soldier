extends Node3D
# render SWAT (Pistol_Idle aim pose) holding each candidate gun
const GUNS := [["q-guns50-assaultrifle-2", 0.88], ["q-guns50-assaultrifle2-1", 0.86], ["q-guns50-submachinegun-2", 0.62],
	["q-guns50-shotgun-1", 1.0], ["q-guns50-sniperrifle-1", 1.15], ["q-guns50-assaultrifle-1", 0.98],
	["q-guns50-pistol-1", 0.22], ["q-guns50-revolver-1", 0.27]]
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
func _ready() -> void:
	var cam := Camera3D.new(); add_child(cam); cam.current = true
	cam.position = Vector3(-1.05, 1.35, -0.95); cam.look_at(Vector3(0.05, 1.1, -0.3))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-35, -140, 0); add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.11, 0.14, 0.17)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.85, 0.85, 0.9)
	we.environment = e; add_child(we)
	var s := Soldier.new(); add_child(s); s.setup(Color(0.95, 0.62, 0.24))
	s._oneshot = 99999.0
	s._ap.play("Pistol_Idle"); s._ap.seek(0.4, true)
	for c in s._gun.get_children(): c.visible = false
	var i := 0
	for g in GUNS:
		var m: Node3D = (load("res://_dev/rguns/%s.glb" % g[0]) as PackedScene).instantiate()
		var a := _local_aabb(m)
		var length: float = maxf(a.size.x, a.size.z)
		var sc: float = float(g[1]) / length
		var holder := Node3D.new(); s._gun.add_child(holder)
		holder.add_child(m)
		m.rotation.y = PI * 0.5                      # model barrel +X -> holder -Z (forward)
		m.scale = Vector3.ONE * sc
		var c: Vector3 = a.get_center()
		var rot := Basis(Vector3.UP, PI * 0.5)
		var L := float(g[1])
		# long guns: grip at the hand, stock back toward the shoulder; pistols: just ahead of the fist
		var off := Vector3(0, -0.05, L * 0.22) if L > 0.4 else Vector3(0, 0.03, -0.05)
		m.position = -(rot * (c * sc)) + off
		for k in 4: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/hold_%d.png" % i)
		holder.queue_free(); i += 1
	get_tree().quit()
