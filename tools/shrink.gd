extends SceneTree
## Makes the game light enough to load in a web page. Changes the files where it runs, so web/build.sh runs it in a copy.
## Run: Godot --headless --path <copy> -s tools/shrink.gd -- <where to put later.pck>
## 1. The relief of every surface becomes half as fine: a quarter of the size, and hard to see from above.
## 2. Pigs and people lose the triangles that are smaller than two millimetres.
## 3. What a player can do without at first goes into later.pck. The page fetches it while somebody already plays.
const LATER := ["music/theme.res", "music/farm.res", "sound/birds0.res", "sound/birds1.res", "sound/barn.res", "sound/rain.res", "font/sc500all.ttf"]
const FACES := 9000
func _init() -> void:
	var was := 0; var now := 0
	for f in DirAccess.get_files_at("res://assets/tex"):
		if not f.ends_with("_n.webp"): continue
		var p := "res://assets/tex/" + f; var b := FileAccess.get_file_as_bytes(p); var i := Image.new(); i.load_webp_from_buffer(b); i.resize(i.get_width() / 2, i.get_height() / 2, Image.INTERPOLATE_LANCZOS)
		var d := i.save_webp_to_buffer(true, 0.92); var o := FileAccess.open(p, FileAccess.WRITE); o.store_buffer(d); o.close(); was += b.size(); now += d.size()
	print("relief: %.1f MB, was %.1f MB" % [now / 1048576.0, was / 1048576.0]); was = 0; now = 0
	for f in DirAccess.get_files_at("res://assets/mesh"): var p := "res://assets/mesh/" + f; was += FileAccess.get_file_as_bytes(p).size(); _body(p); now += FileAccess.get_file_as_bytes(p).size()
	print("bodies: %.1f MB, was %.1f MB" % [now / 1048576.0, was / 1048576.0])
	var pack := PCKPacker.new(); var ok := pack.pck_start(OS.get_cmdline_user_args()[0])
	for f in LATER: ok = maxi(ok, pack.add_file("res://assets/" + f, ProjectSettings.globalize_path("res://assets/" + f)))
	ok = maxi(ok, pack.flush()); if ok != OK: push_error("later.pck failed"); quit(1); return
	for f in LATER: DirAccess.remove_absolute("res://assets/" + f); if FileAccess.file_exists("res://assets/%s.import" % f): DirAccess.remove_absolute("res://assets/%s.import" % f)
	print("later: %d files" % LATER.size()); quit()
## The body already holds coarser versions of itself for a far camera. One of those becomes the finest.
func _body(p: String) -> void:
	var m: Mesh = ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_IGNORE); var a := m.surface_get_arrays(0); var s := RenderingServer.mesh_get_surface(m.get_rid(), 0); var n: int = a[Mesh.ARRAY_VERTEX].size(); var pick := PackedByteArray()
	for l in s.get("lods", []): if l.index_data.size() / (2 if n <= 65536 else 4) <= FACES * 3: pick = l.index_data; break
	if pick.is_empty(): return
	var new := {}; var index := PackedInt32Array(); var wide := 2 if n <= 65536 else 4
	for i in range(0, pick.size(), wide): var v := pick.decode_u16(i) if wide == 2 else pick.decode_u32(i); if not new.has(v): new[v] = new.size()
	for i in range(0, pick.size(), wide): index.append(new[pick.decode_u16(i) if wide == 2 else pick.decode_u32(i)])
	var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_INDEX] = index
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1]:
		var from = a[k]; var each: int = from.size() / n; var to = from.duplicate(); to.resize(new.size() * each)
		for v in new: for j in each: to[new[v] * each + j] = from[v * each + j]
		b[k] = to
	var fl := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, b, [], {}, null, m.surface_get_name(0), fl); im.generate_lods(30.0, 60.0, []); var o := im.get_mesh(); o.custom_aabb = m.custom_aabb; ResourceSaver.save(o, p)      # not compressed here: the page packs everything once more
