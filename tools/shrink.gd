extends SceneTree
## Makes the relief of every surface half as fine, for the web version: a quarter of the size, and hard to see from above.
## Changes the files where it runs, so web/build.sh runs it in a copy. Run: Godot --headless --path <copy> -s tools/shrink.gd
func _init() -> void:
	var was := 0; var now := 0
	for f in DirAccess.get_files_at("res://assets/tex"):
		if not f.ends_with("_n.webp"): continue
		var p := "res://assets/tex/" + f; var b := FileAccess.get_file_as_bytes(p); var i := Image.new(); i.load_webp_from_buffer(b); i.resize(i.get_width() / 2, i.get_height() / 2, Image.INTERPOLATE_LANCZOS)
		var d := i.save_webp_to_buffer(true, 0.92); var o := FileAccess.open(p, FileAccess.WRITE); o.store_buffer(d); o.close(); was += b.size(); now += d.size()
	print("relief: %.1f MB, was %.1f MB" % [now / 1048576.0, was / 1048576.0]); quit()
