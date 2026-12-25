extends RefCounted
## What the modern barns look like: seen from above with the roof lifted off, so you can always see the pigs.
const D = preload("res://scripts/data.gd")
const Lang = preload("res://scripts/lang.gd")
static func T(s: String) -> String: return Lang.t(s)
const M = preload("res://scripts/models.gd")
const Look = preload("res://scripts/look.gd")
const BAND := {"breed": Color("2f5f8c"), "farrow": Color("a3475a"), "nursery": Color("c78a24"), "finish": Color("33734f")}
const TOP := 1.78                # height of the steel frame
static var _bits := {}
static var font: Font

static func barn(farm, r) -> Node3D:
	var n := Node3D.new(); var w := float(r.w); var h := float(r.h); var c := Vector3(r.x + w / 2.0, 0, r.y + h / 2.0); var steel := Look.galv(); var panel := Look.clean(Color("eceeec"), {"ribs": Vector3(24, 0, 24)}); var band := Look.clean(BAND[r.kind]); var dark := M.mat(Color("22272a"), 0.7)
	M.part(n, M.box(w + 0.16, 0.08, h + 0.16), c + Vector3(0, -0.012, 0), Look.concrete(Color("bdbab3"))); M.part(n, M.box(w - 0.10, 0.05, h - 0.10), c + Vector3(0, 0.014, 0), _floor(r))
	# Walls: insulated panels, low all round and full height at the back, with a coloured band for each kind of barn
	for side in 4:
		var horiz := side % 2 == 0; var at: Vector3 = [Vector3(c.x, 0, r.y + h - 0.06), Vector3(r.x + 0.06, 0, c.z), Vector3(c.x, 0, r.y + 0.06), Vector3(r.x + w - 0.06, 0, c.z)][side]; var tall := 1.50 if side == 2 else 0.80; var a0: float = r.x if horiz else r.y; var a1 := a0 + (w if horiz else h); var runs := [[a0, a1]]
		if side == r.side: var gate: float = (r.door[0] + 0.5) if horiz else (r.door[1] + 0.5); runs = [[a0, gate - 0.46], [gate + 0.46, a1]]
		for q in runs:
			var l: float = q[1] - q[0]; if l < 0.06: continue
			var o := Vector3((q[0] + q[1]) / 2.0, 0, at.z) if horiz else Vector3(at.x, 0, (q[0] + q[1]) / 2.0); var slab := func(y0: float, y1: float, thick: float, m: Material) -> void: M.part(n, M.box(l, y1 - y0, thick) if horiz else M.box(thick, y1 - y0, l), o + Vector3(0, (y0 + y1) / 2.0, 0), m)
			slab.call(0.0, 0.24, 0.14, Look.concrete(Color("b9b6ae"), 0.9)); slab.call(0.24, tall, 0.10, panel); slab.call(tall - 0.20, tall - 0.09, 0.115, band); slab.call(tall, tall + 0.035, 0.14, steel)
	_gate(n, r); _frame(n, r, steel); _fans(n, farm, r, dark, steel); _name(n, farm, r)
	match r.kind:
		"farrow": _crates(n, farm, r, steel)
		_: _feeders(n, farm, r, steel)
	if r.kind == "nursery":
		var pad := M.mat(Color("a8612e"), 0.8); for i in int(w / 1.6): var x: float = r.x + (i + 0.5) * w / int(w / 1.6); M.part(n, M.box(1.15, 0.018, 0.75), Vector3(x, 0.046, r.y + 0.62), pad); _lamp(n, Vector3(x, 1.02, r.y + 0.62), steel)
	if r.kind == "breed":
		var bays := maxi(2, int(w / 2.0)); for i in range(1, bays): var x: float = r.x + i * w / bays; for z in [r.y + 0.70, r.y + h - 0.70]: for y in [0.25, 0.50, 0.75]: M.pipe(n, Vector3(x, y, z - 0.60), Vector3(x, y, z + 0.60), 0.018, steel)
	_smart(n, farm, r, steel, dark); _better(n, r, steel)
	_merge(n)
	# Dirt that builds up until the barn is washed
	var soil := MeshInstance3D.new(); soil.name = "Soil"; var pm := PlaneMesh.new(); pm.size = Vector2(w - 0.2, h - 0.2); soil.mesh = pm; soil.position = c + Vector3(0, 0.043, 0); soil.material_override = _soil(); soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; soil.transparency = 1.0; n.add_child(soil)
	return n
static func _soil() -> Material:
	if not _bits.has("soil"): var m := StandardMaterial3D.new(); m.albedo_texture = Look.tex("soil_a"); m.albedo_color = Color(0.62, 0.50, 0.38, 0.86); m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE * 0.6; m.roughness = 0.55; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _bits.soil = m
	return _bits.soil
## A barn that was made better: air chimneys over the back wall, then solar panels, and a strip of soft light for the smart one.
static func _better(n: Node3D, r, steel: Material) -> void:
	if r.level < 2: return
	var w := float(r.w); var white := Look.clean(Color("eef0ee")); var cap := Look.clean(BAND[r.kind]); var many := maxi(2, int(w / 3.0))
	for i in many: var at := Vector3(r.x + (i + 0.5) * w / many + 0.62, TOP + 0.36, r.y + 0.10); M.part(n, M.tube(0.17, 0.17, 0.72, 20), at, white); M.part(n, M.tube(0.27, 0.10, 0.16, 20), at + Vector3(0, 0.44, 0), cap)
	if r.level < 3: return
	var glass := M.mat(Color("1d3557"), 0.18); var line := M.mat(Color("8fb6d6"), 0.4)
	for i in int(w / 1.25):
		var at := Vector3(r.x + (i + 0.5) * w / int(w / 1.25), TOP + 0.24, r.y + 0.62); M.part(n, M.box(1.12, 0.04, 0.82), at, glass, Vector3(0.42, 0, 0)); M.part(n, M.box(1.13, 0.045, 0.02), at, line, Vector3(0.42, 0, 0)); M.part(n, M.box(0.02, 0.045, 0.83), at, line, Vector3(0.42, 0, 0))
	M.part(n, M.box(w - 0.3, 0.035, 0.03), Vector3(r.x + w / 2.0, 1.30, r.y + 0.15), M.mat(Color("7fe0c8"), 0.3, 1.8))
static func _floor(r) -> Material:
	if r.level > 1 and r.kind in ["finish", "breed"]: return Look.clean(Color("b9c1bd") if r.level == 2 else Color("a9b9bb"), {"keep": 0.0, "cover": 0.0, "ribs": Vector3(58, 0, 0) if r.w >= r.h else Vector3(0, 0, 58), "grime": 0.05})
	match r.kind:
		"nursery": return Look.clean(Color("aeb9b8"), {"keep": 0.0, "cover": 0.0, "ribs": Vector3(62, 0, 0), "grime": 0.0})
		"farrow": return Look.surf("concrete", Color("c6c4bd"), {"per": 2.6, "keep": 0.0, "cover": 0.0})
	return Look.surf("concrete", Color("b4b1a9"), {"per": 2.6, "keep": 0.0, "cover": 0.0, "ribs": Vector3(42, 0, 0) if r.w >= r.h else Vector3(0, 0, 42)})
static func _gate(n: Node3D, r) -> void:
	var horiz: bool = r.side % 2 == 0; var at := Vector3(r.x + 0.06 if r.side == 1 else r.x + r.w - 0.06, 0, r.y + 0.06 if r.side == 2 else r.y + r.h - 0.06); var gate: float = (r.door[0] + 0.5) if horiz else (r.door[1] + 0.5)
	var hinge := Node3D.new(); hinge.name = "Gate"; hinge.position = Vector3(gate - 0.44, 0, at.z) if horiz else Vector3(at.x, 0, gate - 0.44); hinge.rotation.y = 0.0 if horiz else -PI / 2; hinge.set_meta("shut", hinge.rotation.y); n.add_child(hinge)
	M.part(hinge, M.box(0.86, 0.70, 0.05), Vector3(0.44, 0.42, 0), Look.clean(Color("c9d0d0"))); M.part(hinge, M.box(0.86, 0.10, 0.056), Vector3(0.44, 0.66, 0), Look.clean(BAND[r.kind])); M.part(hinge, M.box(0.14, 0.03, 0.09), Vector3(0.76, 0.48, 0), Look.galv())
## Steel portal frames. They are thin, so the pigs stay in view.
static func _frame(n: Node3D, r, steel: Material) -> void:
	var w := float(r.w); var h := float(r.h); var bays := maxi(2, int(round(w / 2.7)))
	for i in bays + 1:
		var x: float = r.x + 0.06 + (w - 0.12) * i / bays
		for z in [r.y + 0.02, r.y + h - 0.02]: if z < r.y + 1.0 or i in [0, bays]: M.part(n, M.box(0.08, TOP, 0.08), Vector3(x, TOP / 2, z), steel)
		if i in [0, bays]: M.part(n, M.box(0.05, 0.07, h), Vector3(x, TOP, r.y + h / 2.0), steel)
		else: M.pipe(n, Vector3(x, TOP, r.y), Vector3(x, TOP, r.y + h), 0.018, steel)
	for z in [r.y + 0.02, r.y + h - 0.02]: M.part(n, M.box(w, 0.06, 0.05), Vector3(r.x + w / 2.0, TOP + 0.02, z), steel)
	var lights := Node3D.new(); lights.name = "Lights"; n.add_child(lights); var lit := M.mat(Color("f4f1e2"), 0.4, 1.1)
	for i in bays: var x: float = r.x + (i + 0.5) * w / bays; M.part(n, M.box(0.95, 0.035, 0.08), Vector3(x, TOP - 0.05, r.y + 0.30), steel); M.part(lights, M.box(0.90, 0.02, 0.045), Vector3(x, TOP - 0.075, r.y + 0.30), lit)
## Big extractor fans on the back wall. The blades turn while the power is on.
static func _fans(n: Node3D, farm, r, dark: Material, steel: Material) -> void:
	var many := maxi(1, int(r.w / 2.6)); var filter: bool = farm.has_guard("filter")
	for i in many:
		var at := Vector3(r.x + (i + 0.5) * r.w / many + (0.9 if many == 1 else 0.0), 0.86, r.y + 0.12); M.part(n, M.box(0.78, 0.78, 0.07), at, Look.clean(Color("b9bfbe"))); M.part(n, M.tube(0.335, 0.335, 0.075, 28), at + Vector3(0, 0, 0.004), dark, Vector3(PI / 2, 0, 0))
		var f := MeshInstance3D.new(); f.mesh = _blades(); f.position = at + Vector3(0, 0, 0.055); f.material_override = Look.steel(Color("9aa1a2")); f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; f.add_to_group("barn_fan"); f.set_meta("fan", true); f.name = "Fan%d" % i; n.add_child(f)
		for q in 3: var t := TorusMesh.new(); t.inner_radius = 0.10 + q * 0.11; t.outer_radius = t.inner_radius + 0.008; t.rings = 26; t.ring_segments = 5; M.part(n, t, at + Vector3(0, 0, 0.075), steel, Vector3(PI / 2, 0, 0))
		if filter: M.part(n, M.box(1.0, 0.72, 0.34), at + Vector3(0, 0.0, -0.36), Look.clean(Color("e4e8e8"))); for q in 5: M.part(n, M.box(0.92, 0.05, 0.03), at + Vector3(0, -0.26 + q * 0.13, -0.54), M.mat(Color("7f9aa6"), 0.7))
static func _blades() -> Mesh:
	if not _bits.has("blades"):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); for i in 5: st.append_from(M.box(0.12, 0.25, 0.012), 0, Transform3D(Basis(Vector3(0, 0, 1), i * TAU / 5) * Basis(Vector3(0, 1, 0), 0.55), Basis(Vector3(0, 0, 1), i * TAU / 5) * Vector3(0, 0.17, 0)))
		st.append_from(M.tube(0.05, 0.05, 0.05, 14), 0, Transform3D(Basis(Vector3(1, 0, 0), PI / 2), Vector3.ZERO)); _bits.blades = st.commit()
	return _bits.blades
static func _name(n: Node3D, farm, r) -> void:
	var up := 0.42 if r.level > 2 and r.kind in D.BARN else 0.0; var l := Label3D.new(); l.name = "Sign"; l.text = farm.room_name(r); l.font_size = 72; l.font = font; l.pixel_size = 0.0036; l.modulate = Color("f4f5f2"); l.outline_modulate = Color(0, 0, 0, 0.0); l.outline_size = 0; l.position = Vector3(r.x + r.w / 2.0, 2.0 + up, r.y + 0.09); l.shaded = false; l.double_sided = false; n.add_child(l)
	M.part(n, M.box(minf(r.w - 0.4, 3.3), 0.36, 0.05), Vector3(r.x + r.w / 2.0, 2.0 + up, r.y + 0.05), Look.clean(BAND[r.kind]))
## Steel hopper feeders in a row, filled from a pipe overhead.
static func _feeders(n: Node3D, farm, r, steel: Material) -> void:
	var list: Array = farm.feeders(r); var long: bool = r.w >= r.h; var turn := Vector3.ZERO if long else Vector3(0, PI / 2, 0); var red := M.mat(Color("a8392e"), 0.55); var small: bool = r.kind == "nursery"; var k := 0.78 if small else 1.0; var rows := {}
	for f in list:
		var at := Vector3(f.x, 0.04, f.y); var o := Basis.from_euler(turn); rows[snappedf(f.y if long else f.x, 0.01)] = true
		M.part(n, M.box(0.96 * k, 0.05, 0.56 * k), at + Vector3(0, 0.05, 0), steel, turn); for z in [-0.27, 0.27]: M.part(n, M.box(0.96 * k, 0.11, 0.02), at + o * Vector3(0, 0.10, z * k), steel, turn)
		M.part(n, M.tube(0.13 * k, 0.34 * k, 0.46 * k, 4), at + o * Vector3(0, 0.36 * k, 0), steel, turn + Vector3(0, PI / 4, 0), Vector3(1.5 if long else 1.0, 1, 1.0 if long else 1.5)); M.part(n, M.box(0.76 * k, 0.03, 0.50 * k), at + Vector3(0, 0.60 * k, 0), steel, turn)
		M.pipe(n, at + Vector3(0, 0.60 * k, 0), Vector3(at.x, 1.34, at.z), 0.030, M.mat(Color("c9cec9"), 0.6)); M.part(n, M.tube(0.05, 0.075, 0.12, 12), Vector3(at.x, 1.30, at.z), red)
	for v in rows:
		var a := Vector3(r.x + 0.1, 1.40, v) if long else Vector3(v, 1.40, r.y + 0.1); var b := Vector3(r.x + r.w - 0.1, 1.40, v) if long else Vector3(v, 1.40, r.y + r.h - 0.1); M.pipe(n, a, b, 0.036, steel)
## A birth place for one mother: rails that stop her lying on the piglets, a trough at her head and a warm mat beside her.
static func _crates(n: Node3D, farm, r, steel: Material) -> void:
	var slat := Look.clean(Color("8ea39f"), {"keep": 0.0, "cover": 0.0, "ribs": Vector3(70, 0, 0), "grime": 0.0}); var wall := Look.clean(Color("e2e5e3")); var pad := M.mat(Color("a8612e"), 0.8)
	for q in farm.crate_spots(r):
		var at := Vector3(q[0].x, 0, q[0].y); var b := Basis(Vector3.UP, q[1]); var turn := Vector3(0, q[1], 0)
		M.part(n, M.box(1.92, 0.03, 1.92), at + Vector3(0, 0.040, 0), slat)
		for e in [[Vector3(-0.97, 0, 0), 0.03, 1.96], [Vector3(0.97, 0, 0), 0.03, 1.96], [Vector3(0, 0, 0.97), 1.96, 0.03], [Vector3(0, 0, -0.97), 1.96, 0.03]]: M.part(n, M.box(e[1], 0.40, e[2]), at + b * e[0] + Vector3(0, 0.24, 0), wall, turn)
		for x in [-0.36, 0.36]:
			for y in [0.30, 0.52, 0.74]: M.pipe(n, at + b * Vector3(x, y, -0.86), at + b * Vector3(x, y, 0.86), 0.015, steel)
			for z in [-0.86, 0.0, 0.86]: M.pipe(n, at + b * Vector3(x, 0.05, z), at + b * Vector3(x, 0.78, z), 0.016, steel)
		for z in [-0.86, 0.86]: M.pipe(n, at + b * Vector3(-0.36, 0.74, z), at + b * Vector3(0.36, 0.74, z), 0.015, steel)
		M.part(n, M.box(0.46, 0.20, 0.24), at + b * Vector3(0, 0.20, 0.82), steel, turn); M.part(n, M.box(0.44, 0.015, 1.15), at + b * Vector3(0.68, 0.062, 0.05), pad, turn); _lamp(n, at + b * Vector3(0.68, 0.92, 0.25), steel)
## A heat lamp on a cable. It glows but casts no light of its own, so a barn full of them stays cheap to draw.
static func _lamp(n: Node3D, at: Vector3, steel: Material) -> void:
	M.part(n, M.tube(0.15, 0.045, 0.12, 20), at, Look.steel(Color("c9a07a"))); M.part(n, M.ball(0.05), at - Vector3(0, 0.045, 0), M.mat(Color("ff7a3a"), 0.5, 2.6)); M.pipe(n, at + Vector3(0, 0.06, 0), Vector3(at.x, TOP, at.z), 0.004, steel)
## What the AI sees and hears with: microphones, cameras over the feeders, and a robot on a rail.
static func _smart(n: Node3D, farm, r, steel: Material, dark: Material) -> void:
	var tech: Dictionary = farm.s.tech; var long: bool = r.w >= r.h; var mid := Vector3(r.x + r.w / 2.0, 0, r.y + r.h / 2.0); var d := Vector3(1, 0, 0) if long else Vector3(0, 0, 1); var side := Vector3(0, 0, 1) if long else Vector3(1, 0, 0); var len: float = maxf(r.w, r.h); var white := Look.clean(Color("eef0ee"))
	if tech.has("ears"):
		for x in [-0.30, 0.30]: var at: Vector3 = mid + d * len * x - side * 0.75 + Vector3(0, 1.52, 0); M.pipe(n, at, at + Vector3(0, TOP - 1.52, 0), 0.006, dark); M.part(n, M.tube(0.085, 0.085, 0.13, 20), at, white); M.part(n, M.tube(0.088, 0.088, 0.03, 20), at - Vector3(0, 0.02, 0), M.mat(Color("5fb4d8"), 0.4, 1.4)); M.part(n, M.ball(0.075), at - Vector3(0, 0.07, 0), dark, Vector3.ZERO, Vector3(1, 0.5, 1))
	if tech.has("scale") or tech.has("camera"):
		for x in ([-0.22, 0.22] if len >= 6 else [0.0]):
			var at: Vector3 = mid + d * len * x + side * 0.62 + Vector3(0, 1.60, 0); M.pipe(n, at - side * 0.16, at + side * 0.16, 0.012, steel); M.part(n, M.box(0.26, 0.10, 0.15), at - Vector3(0, 0.05, 0), white, Vector3(0, 0 if long else PI / 2, 0)); M.part(n, M.tube(0.035, 0.035, 0.05, 14), at - Vector3(0, 0.12, 0), dark); M.part(n, M.ball(0.014), at + d * 0.10 - Vector3(0, 0.10, 0), M.mat(Color("63d98f"), 0.3, 2.4))
	if tech.has("rover"):
		var y := 1.60; var rail := Look.clean(Color("c78a24")); var o := mid - side * (minf(r.w, r.h) * 0.30); M.part(n, M.box(len - 0.3, 0.05, 0.05) if long else M.box(0.05, 0.05, len - 0.3), o + Vector3(0, y, 0), rail)
		var b := Node3D.new(); b.name = "Rover"; b.position = o + Vector3(0, y, 0); b.set_meta("from", o - d * (len / 2.0 - 0.5) + Vector3(0, y, 0)); b.set_meta("to", o + d * (len / 2.0 - 0.5) + Vector3(0, y, 0)); b.rotation.y = 0.0 if long else PI / 2; n.add_child(b)
		M.part(b, M.box(0.40, 0.15, 0.20), Vector3(0, -0.13, 0), white); M.part(b, M.box(0.30, 0.05, 0.22), Vector3(0, -0.10, 0), M.mat(Color("2f5f8c"), 0.5)); M.part(b, M.tube(0.012, 0.012, 0.30, 8), Vector3(0, -0.34, 0), steel); M.part(b, M.ball(0.095), Vector3(0, -0.52, 0), dark); M.part(b, M.tube(0.045, 0.045, 0.04, 16), Vector3(0, -0.53, 0.085), M.mat(Color("6fc8ff"), 0.2, 2.6), Vector3(PI / 2, 0, 0)); for x in [-0.13, 0.13]: M.part(b, M.tube(0.045, 0.045, 0.03, 14), Vector3(x, 0.0, 0.04), dark, Vector3(PI / 2, 0, 0))
## Joins everything of one material into one mesh, so a barn costs the graphics card about fifteen draws instead of three hundred.
static func _merge(n: Node3D) -> void:
	var by := {}
	for c in n.get_children():
		if not c is MeshInstance3D or c.has_meta("fan") or c.material_override == null: continue
		if not by.has(c.material_override): by[c.material_override] = []
		by[c.material_override].append(c)
	for m in by:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for c in by[m]: st.append_from(c.mesh, 0, c.transform); n.remove_child(c); c.free()
		var o := MeshInstance3D.new(); o.mesh = st.commit(); o.material_override = m; n.add_child(o)
## Every frame: fans, the robot on its rail, lights, the name and the dirt.
static func live(farm, r, n: Node3D, dt: float) -> void:
	var on: bool = farm.s.cut.is_empty(); n.get_node("Lights").visible = on
	for i in 8:
		var f := n.get_node_or_null("Fan%d" % i); if f == null: break
		if on: f.rotation.z += dt * (7.0 if farm.s.temp > 22.0 else 3.5)
	var b := n.get_node_or_null("Rover")
	if b and on: var t: float = fposmod(farm.s.t * 0.05 + r.id * 0.37, 2.0); b.position = b.get_meta("from").lerp(b.get_meta("to"), smoothstep(0.0, 1.0, t if t < 1.0 else 2.0 - t))
	var soil: MeshInstance3D = n.get_node("Soil"); soil.transparency = move_toward(soil.transparency, clampf(1.0 - r.germs * 0.85, 0.15, 1.0), dt * 0.6); soil.visible = soil.transparency < 0.98
	var l: Label3D = n.get_node("Sign"); if Engine.get_frames_drawn() % 60 == 0: l.text = farm.room_name(r)

# ---------------------------------------------------------------- things bought once for the whole farm
static func guard(kind: String) -> Node3D:
	var n := Node3D.new(); var steel := Look.galv(); var dark := M.mat(Color("22272a"), 0.7)
	match kind:
		"power":
			# A diesel generator on its own slab, outside the fence
			var c := Vector3(D.W + 2.2, 0, D.H - 4.5); var green := Look.clean(Color("3b5d4a")); M.part(n, M.box(1.5, 0.10, 2.7), c + Vector3(0, 0.03, 0), Look.concrete(Color("bdbab3"))); M.part(n, M.box(1.05, 1.05, 2.2), c + Vector3(0, 0.65, 0), green); M.part(n, M.box(1.12, 0.05, 2.28), c + Vector3(0, 1.20, 0), dark)
			for i in 6: M.part(n, M.box(0.02, 0.05, 0.8), c + Vector3(-0.53, 0.42 + i * 0.11, 0.45), dark); M.part(n, M.box(0.02, 0.05, 0.8), c + Vector3(0.53, 0.42 + i * 0.11, 0.45), dark)
			M.part(n, M.box(0.02, 0.40, 0.45), c + Vector3(-0.535, 0.75, -0.55), Look.clean(Color("d8dcd8"))); M.part(n, M.ball(0.03), c + Vector3(-0.55, 0.88, -0.45), M.mat(Color("63d98f"), 0.3, 2.4)); M.pipe(n, c + Vector3(0.25, 1.2, -0.8), c + Vector3(0.25, 1.75, -0.8), 0.05, steel); M.pipe(n, c + Vector3(0.25, 1.73, -0.8), c + Vector3(0.25, 1.80, -0.98), 0.05, steel)
		"lock":
			# The only door to a clean farm: everyone showers and changes here first
			var c := Vector3(D.W + 2.5, 0, D.H - 1.45); var wall := Look.clean(Color("eceeec"), {"ribs": Vector3(24, 0, 0)}); var blue := Look.clean(Color("2f5f8c")); M.part(n, M.box(2.9, 0.10, 1.9), c + Vector3(0, 0.03, 0), Look.concrete(Color("bdbab3"))); M.part(n, M.box(2.6, 1.45, 1.5), c + Vector3(0, 0.80, 0), wall); M.part(n, M.box(2.62, 0.12, 1.52), c + Vector3(0, 1.36, 0), blue); M.part(n, M.box(2.8, 0.07, 1.7), c + Vector3(0, 1.56, 0), Look.sheet(Color("b9beba")))
			for x in [-0.75, 0.75]: M.part(n, M.box(0.62, 1.12, 0.05), c + Vector3(x, 0.63, 0.76), Look.clean(Color("9fb0b8"))); M.part(n, M.box(0.04, 0.12, 0.05), c + Vector3(x + 0.22, 0.62, 0.79), steel)
			M.part(n, M.box(0.62, 0.40, 0.03), c + Vector3(0, 0.98, 0.765), M.mat(Color("4d6a78"), 0.15)); M.part(n, M.box(0.9, 0.42, 0.42), c + Vector3(-0.5, 1.78, 0), Look.clean(Color("d5d9d7"))); M.part(n, M.tube(0.14, 0.14, 0.02, 18), c + Vector3(-0.5, 1.78, 0.22), dark, Vector3(PI / 2, 0, 0))
			var l := Label3D.new(); l.text = T("Showers"); l.font_size = 64; l.font = font; l.pixel_size = 0.003; l.modulate = Color("f4f5f2"); l.outline_size = 0; l.position = c + Vector3(0, 1.36, 0.785); n.add_child(l); _merge(n); var st: GPUParticles3D = load("res://scripts/hyglook.gd").steam(0.25); st.position = c + Vector3(-0.5, 2.0, 0); n.add_child(st); return n
	_merge(n); return n
## Galvanised posts and mesh round a modern yard, in place of the wooden rails.
static func fence(n: Node3D, net: Material, runs: Array) -> void:
	var steel := Look.galv(); var run := func(a: Vector3, b: Vector3) -> void:
		var d := b - a; var k := maxi(1, roundi(d.length() / 2.0)); for i in k + 1: M.part(n, M.tube(0.030, 0.030, 1.05, 8), a + d * i / k + Vector3(0, 0.52, 0), steel)
		for y in [0.08, 1.0]: M.pipe(n, a + Vector3(0, y, 0), b + Vector3(0, y, 0), 0.012, steel)
	for q in runs: run.call(q[0], q[1])
	_merge(n)
	for q in runs:
		var d: Vector3 = q[1] - q[0]; var m := M.part(n, M.box(d.length(), 0.92, 0.004), (q[0] + q[1]) / 2.0 + Vector3(0, 0.54, 0), net, Vector3(0, atan2(-d.z, d.x), 0)); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.set_instance_shader_parameter("long", d.length())
## A desk of screens and a server rack for the control room.
static func control(farm, r, n: Node3D) -> void:
	var c := Vector3(r.x + r.w / 2.0, 0, r.y + r.h / 2.0); var black := M.mat(Color("17191c"), 0.45); var steel := Look.galv(); var box := Node3D.new(); n.add_child(box)
	M.part(box, M.box(3.0, 1.30, 0.06), Vector3(c.x, 0.95, r.y + 0.16), black)
	for i in 6: var x := c.x - 1.0 + (i % 3) * 1.0; var y := 1.26 - int(i / 3.0) * 0.62; M.part(box, M.box(0.92, 0.54, 0.02), Vector3(x, y, r.y + 0.20), M.mat([Color("3f86a8"), Color("3f9a6c"), Color("c0862c")][i % 3], 0.2, 0.75)); for k in 5: M.part(box, M.box(0.09, 0.06 + 0.07 * ((i * 3 + k * 2) % 5), 0.01), Vector3(x - 0.30 + k * 0.15, y - 0.16 + 0.035 * ((i * 3 + k * 2) % 5), r.y + 0.213), M.mat(Color("e9f3f0"), 0.3, 0.9))
	M.part(box, M.box(0.55, 1.35, 0.55), Vector3(r.x + r.w - 0.45, 0.70, r.y + 0.45), black); for i in 8: M.part(box, M.box(0.45, 0.012, 0.01), Vector3(r.x + r.w - 0.45, 0.25 + i * 0.13, r.y + 0.73), steel); M.part(box, M.ball(0.014), Vector3(r.x + r.w - 0.62 + (i % 3) * 0.1, 0.30 + i * 0.13, r.y + 0.735), M.mat(Color("63d98f") if i % 3 else Color("6fc8ff"), 0.3, 2.6))
	_merge(box)
