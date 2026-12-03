extends Node3D
# side view of each candidate model, normalized to length; grid lines every 10% of length
const NAMES := ["q-guns50-assaultrifle-2","q-guns50-assaultrifle2-2","q-guns50-submachinegun-2","q-guns50-shotgun-1","q-guns50-sniperrifle-1","q-guns50-assaultrifle-5","q-guns50-pistol-1","q-guns50-revolver-1","q-guns50-bayonet"]
func _all(n):
	var o=[n]
	for c in n.get_children(): o += _all(c)
	return o
func _aabb(n: Node) -> AABB:
	var out := AABB(); var first := true
	for c in _all(n):
		if c is MeshInstance3D:
			var a: AABB = c.global_transform * c.get_aabb()
			out = a if first else out.merge(a); first = false
	return out
func _ready() -> void:
	var cam := Camera3D.new(); add_child(cam); cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.keep_aspect = Camera3D.KEEP_WIDTH
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-35, 35, 0); add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.85, 0.85, 0.85)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.8, 0.8, 0.85)
	we.environment = e; add_child(we)
	var i := 0
	for nm in NAMES:
		var g: Node3D = (load("res://_dev/rguns/%s.glb" % nm) as PackedScene).instantiate()
		add_child(g)
		await get_tree().process_frame
		var a := _aabb(g)
		print(nm, " size=", a.size, " pos=", a.position)
		# assume long axis is x or z; look from the side perpendicular to it
		var c := a.get_center()
		if a.size.x >= a.size.z:
			cam.position = c + Vector3(0, 0, 5); cam.size = a.size.x
		else:
			cam.position = c + Vector3(5, 0, 0); cam.size = a.size.z
		cam.look_at(c)
		await get_tree().process_frame; await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/gc/%02d.png" % i)
		g.queue_free(); i += 1
	get_tree().quit()
