extends SceneTree
## Turns the files made by sounds.c into game files. Run: Godot --headless --path . -s tools/bake_sound.gd -- <folder>
func _init() -> void:
	var from := OS.get_cmdline_user_args()[0]; DirAccess.make_dir_recursive_absolute("res://assets/sound"); var n := 0
	for f in DirAccess.get_files_at(from):
		if not f.ends_with(".wav"): continue
		var o := FileAccess.open(from + "/" + f, FileAccess.READ); o.seek(44); var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = 44100; w.data = o.get_buffer(o.get_length() - 44); var k := f.get_basename()
		if k in ["rain", "wind", "fans", "spray"]: w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = w.data.size() / 2
		ResourceSaver.save(w, "res://assets/sound/%s.res" % k, ResourceSaver.FLAG_COMPRESS); n += 1
	print(n, " sounds saved"); quit()
