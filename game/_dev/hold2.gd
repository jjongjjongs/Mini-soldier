extends Node3D
# grip review: each weapon from several angles, using the in-game gun-follow logic
const W := [["AK-47", "q-guns50-assaultrifle-2", 0.88], ["권총", "q-guns50-pistol-1", 0.22]]
# [label, camera pos, look target, anim, time]
const VIEWS := [["앞 대각", Vector3(-1.1, 1.35, -1.5), Vector3(0.0, 1.05, -0.2)],
	["왼쪽", Vector3(-2.0, 1.2, -0.25), Vector3(0.0, 1.0, -0.25)],
	["오른쪽", Vector3(2.0, 1.2, -0.25), Vector3(0.0, 1.0, -0.25)],
	["뒤 (게임 시점)", Vector3(0.45, 1.55, 2.3), Vector3(0.0, 1.2, -4.0)],
	["앉기 오른쪽", Vector3(2.3, 0.75, -0.3), Vector3(0.0, 0.6, -0.3)],
	["앉기 앞대각", Vector3(-1.6, 0.95, -1.9), Vector3(0.0, 0.6, -0.3)],
	["앉기 게임", Vector3(0.45, 1.15, 2.3), Vector3(0.0, 0.8, -4.0)]]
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
	var cam := Camera3D.new(); add_child(cam); cam.current = true; cam.fov = 50
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, -150, 0); add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-30, 30, 0); l2.light_energy = 0.7; add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.11, 0.14, 0.17)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.85, 0.85, 0.9)
	we.environment = e; add_child(we)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(6, 6); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.2, 0.24, 0.27); fl.material_override = fm; add_child(fl)
	var s := Soldier.new(); add_child(s); s.setup(Color(0.95, 0.62, 0.24))
	s._oneshot = 0.0
	s.set_process(false)
	for c2 in s._gun.get_children(): c2.visible = false
	var wi := 0
	for w in W:
		var m: Node3D = (load("res://_dev/rguns/%s.glb" % w[1]) as PackedScene).instantiate()
		var a := _local_aabb(m)
		var L: float = w[2]
		var sc: float = L / maxf(a.size.x, a.size.z)
		var holder := Node3D.new(); s._gun.add_child(holder); holder.add_child(m)
		m.rotation.y = PI * 0.5; m.scale = Vector3.ONE * sc
		var off := Vector3(0, -0.05, L * 0.08) if L > 0.4 else Vector3(0, 0.03, -0.05)
		if w[0] == "대검": off = Vector3(0, 0.0, -0.06)
		m.position = -(Basis(Vector3.UP, PI * 0.5) * (a.get_center() * sc)) + off
		var knife: bool = w[0] == "대검"
		var shots := []
		shots = [["Crouch_Idle", 0.4, true, 4], ["Crouch_Idle", 0.4, true, 5], ["Crouch_Fwd", 0.3, true, 4], ["Crouch_Fwd", 0.3, true, 6]]
		var vi := 0
		for sh in shots:
			s._ap.play(sh[0]); s._ap.seek(sh[1], true)
			s._oneshot = 0.0 if sh[2] else 1.0          # one-shot clips own the arms
			var v = VIEWS[sh[3]]
			cam.position = v[1]; cam.look_at(v[2])
			for k in 4:
				s._ap.seek(sh[1], true)
				s._retarget(); s._update_gun()
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("/tmp/g2_%d_%d.png" % [wi, vi]); vi += 1
		holder.queue_free(); wi += 1
	get_tree().quit()
