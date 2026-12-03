extends Node
var d
var t := 0.0
var phase := 0
var run_from := Vector3.ZERO
func _ready() -> void: d = get_meta("demo")
func _cam(pos: Vector3, at: Vector3) -> void: d.cam.look_at_from_position(pos, at, Vector3.UP)
func _process(dt: float) -> void:
	t += dt
	var B := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, z, -y)
	if Engine.get_frames_drawn() > 1500: d.quit()
	var pad: Vector3 = B.call(-12.5, 0, 6.22)
	for z in d.zs:                                             # the dead keep coming down the deck
		if t > 2.0: z.global_position.x += dt * 1.25; z.drive(0.35, true)
	match phase:
		0:
			d.banner.text = "보스 처치!"; d.sub.text = "구조 헬기가 옵니다 · 헬기장으로!"
			_cam(B.call(-30, -4.5, 8.2), B.call(5, 10, 9))
			if t > 0.4: phase = 1; d.heli.fly_in(B.call(70, 70, 34), pad, deg_to_rad(90.0), 9.0); d.heli.landed.connect(func() -> void: phase = 3; t = 0.0)
		1:
			d.sol.drive(0.0, true)
			if t > 3.0: d.banner.text = ""; d.sub.text = ""
			# a wide shot from the deck: the heli crosses the gorge
			_cam(B.call(-30, -4.5, 8.2), d.heli.global_position.lerp(pad, 0.35) + Vector3(0, 1, 0))
			if t > 6.0: phase = 2
		2:
			_cam(B.call(-20, 9, 7.5), d.heli.global_position + Vector3(0, -1.5, 0))     # low by the pad as it comes down
		3:
			_cam(B.call(-20, 9, 7.5), pad + Vector3(0, 2.0, 0))
			if t > 0.3 and t < 0.4: d.heli.door(true)
			if t > 0.9: phase = 4; t = 0.0; run_from = d.sol.global_position
		4:                                                     # run to the door
			var door: Vector3 = d.heli.to_global(Vector3(2.6, 0, 0.6))
			var to: Vector3 = door - d.sol.global_position; to.y = 0
			if to.length() > 0.3:
				d.sol.global_position += to.normalized() * minf(to.length(), dt * 5.0)
				d.sol.rotation.y = atan2(-to.x, -to.z); d.sol.drive(1.0, false)
			_cam(run_from + Vector3(-3.5, 2.2, 3.5), d.heli.global_position + Vector3(0, 1.6, 0))
			if to.length() <= 0.3 or t > 3.5:
				phase = 5; t = 0.0
		5:
			d.sol.visible = t < 0.25
			if t > 0.6 and t < 0.7: d.heli.door(false)
			if t > 1.2: phase = 6; t = 0.0; d.heli.lift_off(B.call(-120, -60, 60), 7.0)
			_cam(run_from + Vector3(-3.5, 2.2, 3.5), d.heli.global_position + Vector3(0, 1.6, 0))
		6:
			_cam(B.call(-24, 7, 7.0), d.heli.global_position + Vector3(0, 1, 0))
			if t > 3.0: d.banner.text = "탈출 성공"; d.sub.text = "10 웨이브 클리어 · 보스 3 처치 · ◆350"
			if t > 5.0: d.fade.color.a = minf(1.0, (t - 5.0) / 1.5)
			if t > 7.0: d.quit()
