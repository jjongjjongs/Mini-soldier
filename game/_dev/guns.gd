extends Node3D
const NAMES := ["k-weapon-grenade", "k-weapon-grenadeflash", "k-weapon-grenadesmoke", "k-weapon-knife-sharp", "k-weapon-machinegun", "k-weapon-pistol", "k-weapon-pistolsilencer", "k-weapon-rocketlauncher", "k-weapon-shotgun", "k-weapon-shotgunshort", "k-weapon-sniper", "k-weapon-snipersand", "k-weapon-uzi", "k-weapon-uzilong", "q-guns50-assaultrifle-1", "q-guns50-assaultrifle-2", "q-guns50-assaultrifle-3", "q-guns50-assaultrifle-4", "q-guns50-assaultrifle-5", "q-guns50-assaultrifle2-1", "q-guns50-assaultrifle2-2", "q-guns50-assaultrifle2-3", "q-guns50-assaultrifle2-4", "q-guns50-bullpup-1", "q-guns50-bullpup-2", "q-guns50-bullpup-3", "q-guns50-pistol-1", "q-guns50-pistol-2", "q-guns50-pistol-3", "q-guns50-pistol-4", "q-guns50-pistol-5", "q-guns50-pistol-6", "q-guns50-revolver-1", "q-guns50-revolver-2", "q-guns50-revolver-3", "q-guns50-revolver-4", "q-guns50-revolver-5", "q-guns50-shotgun-1", "q-guns50-shotgun-2", "q-guns50-shotgun-3", "q-guns50-shotgun-4", "q-guns50-shotgun-sawedoff", "q-guns50-shotgun-shortstock", "q-guns50-sniperrifle-1", "q-guns50-sniperrifle-2", "q-guns50-sniperrifle-3", "q-guns50-sniperrifle-4", "q-guns50-sniperrifle-5", "q-guns50-sniperrifle-6", "q-guns50-submachinegun-1", "q-guns50-submachinegun-2", "q-guns50-submachinegun-3", "q-guns50-submachinegun-4", "q-guns50-submachinegun-5"]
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
		cam.position = c + Vector3(sz * 0.08, sz * 0.18, sz * 1.15)
		cam.look_at(c)
		for k in 3: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/gun_%02d.png" % i)
		print("%s size=%.2fm" % [nm, sz])
		g.queue_free(); i += 1
	get_tree().quit()
