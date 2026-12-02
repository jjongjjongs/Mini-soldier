extends SceneTree
## Tailscale joining: (1) codes <-> addresses for Tailscale addresses (100.64.0.0/10), LAN codes still work, an IP
## and a device name are taken as typed; (2) on one machine, run `-- host` and `-- client`: the client types the
## host's address into the real join box (협동 · 근처 방 · 방 코드 칸) and presses 참가 -> both see 2 in the lobby.
var role := "test"
func _initialize() -> void: _run()
func _run() -> void:
	role = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "test"
	await process_frame
	var Net = root.get_node("Net")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	if role == "test":
		for ip in ["100.64.0.1", "100.101.5.7", "100.127.255.254", "100.88.13.200"]:
			var v := (int(ip.split(".")[1]) - 64) * 65536 + int(ip.split(".")[2]) * 256 + int(ip.split(".")[3])
			var s := ""
			for i in 5: s = Net.CODE_CHARS[v % 32] + s; v /= 32
			print("TS %s -> code %s -> back %s" % [ip, s, Net.parse_target(s.to_lower(), "")])
		print("LAN code ABCD with my 192.168.0.7 -> ", Net.parse_target("ABCD", "192.168.0.7"))
		print("typed IP -> ", Net.parse_target(" 100.70.1.2 ", ""), " | name localhost -> ", Net.parse_target("localhost", ""), " | junk -> '", Net.parse_target("hello world", ""), "'")
		quit(); return
	var scr := CoopScreen.new(); current_scene.add_child(scr)
	for i in 10: await process_frame
	if role == "host":
		Net.host_room()
		var t := 0
		while Net.lobby.size() < 2 and t < 1200: await process_frame; t += 1
		print("HOST lobby size ", Net.lobby.size())
		for i in 60: await process_frame
	else:
		for i in 60: await process_frame
		scr._code_edit.text = "127.0.0.1"                  # (here the host's Tailscale address would be typed, e.g. 100.101.5.7)
		for b in scr.find_children("*", "Button", true, false):
			if (b as Button).text == "참가": (b as Button).pressed.emit(); break
		var t := 0
		while Net.lobby.size() < 2 and t < 900: await process_frame; t += 1
		print("CLIENT typed the address -> lobby size ", Net.lobby.size(), " mode ", Net.mode)
	quit()
