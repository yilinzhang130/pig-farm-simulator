extends SceneTree
## Turns the cleaned recordings into game files. Called by tools/sounds.sh.
func _init() -> void:
	var from := OS.get_cmdline_user_args()[0]; var to := "res://assets/sound"; DirAccess.make_dir_recursive_absolute(to); var n := 0; var size := 0; var made := []
	for f in DirAccess.get_files_at(from):
		if not f.ends_with(".wav"): continue
		var k := f.get_basename(); var long := k in ["birds0", "birds1", "barn", "rain", "thunder", "lorry"]; var w := AudioStreamWAV.load_from_file(from + "/" + f, {"compress/mode": 2 if long else 0})
		if k in ["birds0", "birds1", "barn", "rain"]: w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_begin = 0; w.loop_end = roundi(w.get_length() * w.mix_rate)
		ResourceSaver.save(w, "%s/%s.res" % [to, k], ResourceSaver.FLAG_COMPRESS); n += 1; made.append(k + ".res"); size += w.data.size()
	for f in DirAccess.get_files_at(to): if f.ends_with(".res") and f not in made: print("not from a recording: ", f)
	print("%d sounds saved, %.1f MB" % [n, size / 1.0e6]); quit()
