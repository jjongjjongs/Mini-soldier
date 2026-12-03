extends SceneTree
## dump procedural sounds to WAV (listen off-device): args = names, out /tmp/snd/<name>.wav
func _initialize() -> void:
	await process_frame
	var S = root.get_node("Sfx")
	for n in OS.get_cmdline_user_args():
		if S.has(n): (S.stream(n) as AudioStreamWAV).save_to_wav("/tmp/snd/%s.wav" % n); print("saved ", n)
	quit()
