extends SceneTree
## Turns the two finished pieces into game files that repeat without a gap.
## Run: Godot --headless --path . -s tools/bake_music.gd -- <folder with theme-loop.wav and background-loop.wav>
func _init() -> void:
	var from := OS.get_cmdline_user_args()[0]; DirAccess.make_dir_recursive_absolute("res://assets/music")
	for i in [["theme-loop", "theme"], ["background-loop", "farm"]]:
		var w := AudioStreamWAV.load_from_file("%s/%s.wav" % [from, i[0]], {"compress/mode": 2}); w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_begin = 0; w.loop_end = roundi(w.get_length() * w.mix_rate)
		ResourceSaver.save(w, "res://assets/music/%s.res" % i[1], ResourceSaver.FLAG_COMPRESS); print("%s: %.3f s, %d frames at %d, stereo %s, %.1f MB" % [i[1], w.get_length(), w.loop_end, w.mix_rate, w.stereo, w.data.size() / 1.0e6])
	quit()
