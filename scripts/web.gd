extends RefCounted
## What is different when the game runs in a web page instead of as a program.
static var on := OS.has_feature("web") or "--web" in OS.get_cmdline_user_args()      # --web tries the web version's letters and light on a computer
static func simple() -> bool: return RenderingServer.get_current_rendering_method() == "gl_compatibility"
## A page that nobody looks at stands still. Says how many seconds the farm missed, once, when somebody looks again.
static var _last := 0.0
static func missed() -> float:
	var now := Time.get_unix_time_from_system(); var gap := now - _last if _last > 0.0 else 0.0; _last = now
	return gap if on and gap > 5.0 else 0.0

# ---------------------------------------------------------------- what comes later
## Music, birds, rain and rare Chinese characters are not in the first download. The page puts them here when they have arrived.
const PARCEL := "/later.pck"
static var _here := false
static func get_it(path: String) -> Resource: return load(path) if ResourceLoader.exists(path) else null
## True once, when the parcel has come.
static func arrived() -> bool:
	if _here or not OS.has_feature("web") or not FileAccess.file_exists(PARCEL): return false
	_here = true; return ProjectSettings.load_resource_pack(PARCEL, false)

# ---------------------------------------------------------------- colours
## The simple graphics of a browser take the colours in a shader as they look on a screen, not as amounts of light.
## The game mixes light, so there every colour is turned into light when it is read, and back when it is handed over.
const TURN := "vec3 li_(vec3 c){return c*(c*(c*.305306011+.682171111)+.012522878);}vec3 sr_(vec3 c){return max(1.055*pow(max(c,vec3(0.0)),vec3(.416666667))-.055,vec3(0.0));}vec4 tx_(sampler2D s,vec2 u){vec4 c=texture(s,u);c.rgb=li_(c.rgb);return c;}vec4 tl_(sampler2D s,vec2 u,float l){vec4 c=textureLod(s,u,l);c.rgb=li_(c.rgb);return c;}\n"
static var _is_simple := -1
static func _sub(code: String, find: String, put: String) -> String: return RegEx.create_from_string(find).sub(code, put, true)
static func fit(code: String) -> String:
	var names := ["t"] if code.contains("void lay(sampler2D t,") else []
	for m in RegEx.create_from_string("uniform sampler2D (\\w+)\\s*:\\s*source_color").search_all(code): names.append(m.get_string(1))
	for n in names: code = _sub(_sub(code, "\\btexture\\(%s," % n, "tx_(%s," % n), "\\btextureLod\\(%s," % n, "tl_(%s," % n)
	for m in RegEx.create_from_string("uniform vec4 (\\w+)\\s*:\\s*source_color").search_all(code): code = _sub(code, "\\b%s\\.rgb\\b" % m.get_string(1), "li_(%s.rgb)" % m.get_string(1))
	for q in ["ALBEDO", "EMISSION", "BACKLIGHT"]: code = _sub(code, "\\b%s\\s*=\\s*([^;]+);" % q, q + "=sr_($1);")
	var head := RegEx.create_from_string("^\\s*shader_type spatial;(\\s*render_mode [^;]+;)?").search(code).get_string()
	return head + TURN + code.substr(head.length())
## Every shader of the game is made here. "raw" keeps the text as written, for shaders that change another one.
static func shade(sh: Shader, code: String) -> Shader:
	if _is_simple < 0: _is_simple = 1 if simple() else 0
	sh.code = fit(code) if _is_simple else code; sh.set_meta("raw", code); return sh

# ---------------------------------------------------------------- fewer things to draw
## A browser draws every loose part on its own, thousands of them. So parts that never move are joined into one, by material.
## The rule in the whole game: what moves, hides or is looked up later has a name of its own, a note (meta) or is hidden. All the rest may be joined.
const LEAVE := ["Sacks", "Hips", "Hold"]
static func pack(n: Node3D) -> Node3D:
	if _is_simple < 0: _is_simple = 1 if simple() else 0
	if _is_simple: _pack(n)
	return n
static func _pack(n: Node3D) -> void:
	var by := {}; _gather(n, Transform3D.IDENTITY, by)
	for k in by:
		var l: Array = by[k]; if l.size() < 2: continue
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var o := MeshInstance3D.new(); o.material_override = l[0][0].material_override; o.cast_shadow = l[0][0].cast_shadow
		for e in l: st.append_from(e[0].mesh, 0, e[1]); e[0].get_parent().remove_child(e[0]); e[0].free()
		o.mesh = st.commit(); n.add_child(o)
static func _gather(n: Node3D, at: Transform3D, by: Dictionary) -> void:
	for c in n.get_children():
		if not c is Node3D or String(c.name) in LEAVE: continue
		var plain: bool = c.get_class() == "Node3D" and c.get_script() == null
		if not String(c.name).begins_with("@") or not c.get_meta_list().is_empty() or not c.visible:
			if plain: _pack(c)
		elif plain: _gather(c, at * c.transform, by)
		elif c is MeshInstance3D and c.get_class() == "MeshInstance3D" and c.get_child_count() == 0 and c.mesh and c.mesh.get_surface_count() == 1 and _joins(c.material_override):
			var k := [c.material_override, c.cast_shadow]; if not by.has(k): by[k] = []
			by[k].append([c, at * c.transform])
## Skins that take numbers from each body cannot be shared.
static func _joins(m: Material) -> bool:
	if m == null: return false
	return not (m is ShaderMaterial and m.shader.code.contains("instance uniform"))
