extends Node3D
## Shows illness on the ground: a pulsing ring around every pig that can pass something on, a trail of dots from the pig it was caught from,
## red footprints behind people who carry germs, and, in the health view, the risk in every pen and barn.
const Ill = preload("res://scripts/illness.gd")
const D = preload("res://scripts/data.gd")
const Web = preload("res://scripts/web.gd")
const MOST := 900
const BEADS := 15
const STAY := 14.0               # seconds a trail stays after a case is found
var main
var flat: MultiMesh              # everything that lies on the floor
var air: MultiMesh               # the trails between pigs
var _n := 0
var _b := 0
var _steps := []                 # footprints: [place, direction, when]
var _last := {}
var _risk := {}
var _risk_t := 0.0
const CODE := "shader_type spatial; render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled; varying vec4 cd;
void vertex() { cd = INSTANCE_CUSTOM; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float a = 0.0;
	if (cd.x < 0.5) { a = smoothstep(1.0, 0.72, r); }                                                                     // a spot
	else if (cd.x < 1.5) { float w = fract(TIME * 0.45 + cd.y); a = smoothstep(0.10, 0.0, abs(r - w)) * (1.0 - w) + smoothstep(1.0, 0.1, r) * 0.30; }  // a pulse that runs outward
	else if (cd.x < 2.5) { a = smoothstep(1.0, 0.7, length(p * vec2(1.7, 1.0))); }                                         // a footprint
	else { vec2 e = (1.0 - abs(p)) * cd.yz; float d = min(e.x, e.y); a = 0.40 + 0.60 * smoothstep(0.16, 0.05, d); if (cd.w > 0.5) { a *= 0.82 + 0.18 * sin(TIME * 4.0); } }  // a whole pen
	ALBEDO = pow(COLOR.rgb, vec3(2.2)); ALPHA = a * COLOR.a;
}"
func _ready() -> void:
	var sh := Shader.new(); Web.shade(sh, CODE); var m := ShaderMaterial.new(); m.shader = sh; var q := PlaneMesh.new(); q.size = Vector2(1, 1); q.material = m
	flat = _multi(q, MOST, true); var ball := SphereMesh.new(); ball.radius = 0.5; ball.height = 1.0; ball.radial_segments = 8; ball.rings = 4
	var b := StandardMaterial3D.new(); b.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; b.vertex_color_use_as_albedo = true; b.vertex_color_is_srgb = true; b.no_depth_test = true; ball.material = b; air = _multi(ball, MOST, false)
func _multi(mesh: Mesh, most: int, custom: bool) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = custom; mm.mesh = mesh; mm.instance_count = most; mm.visible_instance_count = 0
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(120, 12, 120)); add_child(o); return mm
func _put(at: Vector3, size: Vector2, c: Color, kind: float, more := Vector3.ZERO, turn := 0.0) -> void:
	if _n >= MOST: return
	flat.set_instance_transform(_n, Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(size.x, 1, size.y)), at)); flat.set_instance_color(_n, c); flat.set_instance_custom_data(_n, Color(kind, more.x, more.y, more.z)); _n += 1
func _trail(a: Vector3, b: Vector3, c: Color, age: float) -> void:
	var high := clampf(a.distance_to(b) * 0.22, 0.5, 2.6); var fade := clampf((STAY - age) / 2.0, 0.0, 1.0) if age < 1.0e6 else 1.0
	for i in BEADS:
		if _b >= MOST: return
		var k := (i + fmod(Time.get_ticks_msec() * 0.0016, 1.0)) / BEADS; var p := a.lerp(b, k) + Vector3(0, 0.45 + sin(k * PI) * high, 0); var size := (0.07 + 0.09 * k) * fade * minf(1.0, age * 1.2 - k * 0.4 + 0.4)
		if size <= 0.0: continue
		air.set_instance_transform(_b, Transform3D(Basis.from_scale(Vector3.ONE * size), p)); air.set_instance_color(_b, c); _b += 1

## Every frame. `on` is the health view.
func live(on: bool) -> void:
	var farm = main.farm; var s = farm.s; _n = 0; _b = 0; if not s.has("sick"): return
	_risk_t -= get_process_delta_time(); if _risk_t <= 0.0 or on and _risk.is_empty(): _risk_t = 0.5; _risk = {}; for r in s.rooms if on else []: if r.kind in D.PENS or r.kind in D.BARN or r.kind == "quarantine": _risk[r.id] = farm.room_risk(r)
	if on:
		for r in s.rooms:
			if not _risk.has(r.id) or farm._by.get(r.id, []).is_empty(): continue
			var lv: int = _risk[r.id].level; var c: Color = [Ill.GREEN, Ill.AMBER, Ill.RED][lv]; _put(Vector3(r.x + r.w / 2.0, 0.085, r.y + r.h / 2.0), Vector2(r.w, r.h), Color(c, [0.22, 0.32, 0.34][lv]), 3.0, Vector3(r.w / 2.0, r.h / 2.0, 1.0 if lv == 2 else 0.0))
	for p in s.pigs:
		if p.away or p.has("gone") or p.get("hid", false) and p.ill: continue
		var at := Vector3(p.x, 0.105, p.y); var big: float = 0.45 + farm.radius(p) * 1.5
		if p.ill and farm.catching(p.ill): _put(at, Vector2.ONE * (2.6 if p.mum == 0 else 1.4), Color(Ill.RED, 0.85), 1.0, Vector3(fmod(p.id * 0.37, 1.0), 0, 0))
		if on:
			var c: Color = Ill.GREEN if p.ill == "" else Ill.RED if farm.catching(p.ill) else Ill.PLAIN; var ills: Dictionary = _risk.get(p.room, {}).get("ills", {})
			for i in ills: if not p.ill: c = Ill.AMBER if farm.can_catch(p, i) else Ill.BLUE
			_put(at, Vector2.ONE * big, Color(c, 0.85), 0.0)
	for o in s.sick.open:
		if not o.seen: continue
		for c in o.cases:
			if not c.seen or c.how == "lost" or not c.src.has("x"): continue
			var age: float = s.t - c.get("shown", 0.0); if age > STAY and not on: continue
			var a = farm.pig(c.src.id); var b = farm.pig(c.id); if b == null: continue
			_trail(Vector3(a.x, 0, a.y) if a != null and not a.away else Vector3(c.src.x, 0, c.src.y), Vector3(b.x, 0, b.y), Ill.RED, minf(age, STAY - 2.0) if on else age)
	_walks(farm); flat.visible_instance_count = _n; air.visible_instance_count = _b
## Red footprints behind anyone who carries an illness from one place to the next.
func _walks(farm) -> void:
	var now: float = farm.s.t; _steps = _steps.filter(func(q): return now - q[2] < 16.0 and now >= q[2])
	for w in farm.s.staff:
		if farm.carries(w) == "": _last.erase(w.id); continue
		var at := Vector2(w.x, w.y); _put(Vector3(at.x, 0.10, at.y), Vector2.ONE * 1.3, Color(Ill.RED, 0.8), 1.0)
		if not _last.has(w.id): _last[w.id] = at
		var was: Vector2 = _last[w.id]; var far := at.distance_to(was); if far > 3.0: _last[w.id] = at
		elif far > 0.34: var d := (at - was) / far; var side := 0.09 if _steps.size() % 2 else -0.09; _steps.append([Vector3(at.x - d.y * side, 0.095, at.y + d.x * side), atan2(d.x, d.y), now]); _last[w.id] = at
	for q in _steps: _put(q[0], Vector2(0.17, 0.30), Color(Ill.RED, 0.9 * clampf((16.0 - (now - q[2])) / 5.0, 0.0, 1.0)), 2.0, Vector3.ZERO, q[1])
