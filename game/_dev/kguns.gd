extends Node3D
const NAMES := ["k-weapon-machinegun","k-weapon-shotgun","k-weapon-sniper","k-weapon-uzilong","k-weapon-rocketlauncher","k-weapon-pistol"]
func _aabb(n: Node) -> AABB:
	var out := AABB(); var first := true
	for c in _all(n):
		if c is MeshInstance3D:
			var a: AABB = c.global_transform * c.get_aabb()
			out = a if first else out.merge(a); first = false
	return out
func _all(n): 
	var o=[n]
	for c in n.get_children(): o += _all(c)
	return o
func _ready() -> void:
	var cam := Camera3D.new(); add_child(cam); cam.current = true
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-35, 35, 0); add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.11, 0.14, 0.17)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.8, 0.8, 0.85)
	we.environment = e; add_child(we)
	var i := 0
	for nm in NAMES:
		var g: Node3D = (load("res://_dev/rguns/%s.glb" % nm) as PackedScene).instantiate()
		add_child(g)
		await get_tree().process_frame
		var a := _aabb(g)
		var sz := maxf(a.size.x, maxf(a.size.y, a.size.z))
		var c := a.get_center()
		cam.position = c + Vector3(sz * 1.15, sz * 0.18, sz * 0.08)
		cam.look_at(c)
		for k in 3: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/kgun_%02d.png" % i)
		print("%s size=%.2fm" % [nm, sz])
		g.queue_free(); i += 1
	get_tree().quit()
