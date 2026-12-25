extends Node3D
## The meat factory as you see it: land for sale, then eight halls with the roof off. Putting pigs to sleep happens behind a closed door,
## carcasses are wrapped in white cloth, and nothing bloody is ever shown.
const D = preload("res://scripts/data.gd")
const Lang = preload("res://scripts/lang.gd")
static func T(s: String) -> String: return Lang.t(s)
const M = preload("res://scripts/models.gd")
const Look = preload("res://scripts/look.gd")
const Barn = preload("res://scripts/barnlook.gd")
const Scenery = preload("res://scripts/scenery.gd")
const BAND := {"pens": Color("33734f"), "kill": Color("8d4153"), "chill": Color("2f5f8c"), "lab": Color("5b6d78"), "cut": Color("b87d22"), "cold": Color("2f7d92"), "kitchen": Color("99582c"), "ham": Color("6d4a30")}
const DOOR := Vector2(39.6, 9.2)          # the closed door at the end of the pigs' way
const GATE := Vector2(37.2, 14.45)        # where they step off the lorry
const DOCK_Z := 14.0
const ROWS := [11.36, 13.30, 15.00]       # three rows of standing places
const AISLE := [12.42, 12.42, 15.98]
const COLS := 8
const RAIL := 1.90
var farm
var land: Node3D                          # the yard, or the sign that it is for sale
var halls := {}                           # kind -> [level, node]
var beasts := {}                          # id -> {node, path, spot, ph, out}
var spots := {}                           # place -> id
var crew := []
var _who := ""
var _kind := ""
var _gate_t := 0.0
var _t := 0.0
var _rail := 0.0
var _belt := 0.0
var _look_t := 0.0
var _guest: Node3D
var _bar := 1.0

func clear() -> void:
	for c in get_children(): remove_child(c); c.queue_free()
	land = null; halls = {}; beasts = {}; spots = {}; crew = []; _who = ""; _kind = ""; _guest = null

# ---------------------------------------------------------------- the lorries, on the lane and in the two drives
## The way of a lorry as a curve. Lorries keep to the right, turn into the drive, and leave it backwards.
static var _ways := {}
static func _way(key: String) -> Curve2D:
	if not _ways.has(key):
		var c := Curve2D.new(); c.bake_interval = 0.15; var x: float = D.DOCK_IN if key.ends_with("in") else D.DOCK_OUT
		if key.begins_with("come"): c.add_point(Vector2(x + 62.0, 20.8)); c.add_point(Vector2(x + 3.6, 20.8), Vector2.ZERO, Vector2(-2.4, 0)); c.add_point(Vector2(x, 17.0), Vector2(0, 2.2), Vector2.ZERO); c.add_point(Vector2(x, DOCK_Z))
		elif key.begins_with("own"): c.add_point(Vector2(25.85, 21.9)); c.add_point(Vector2(x - 4.4, 21.9), Vector2.ZERO, Vector2(2.9, 0)); c.add_point(Vector2(x, 17.0), Vector2(0, 2.9), Vector2.ZERO); c.add_point(Vector2(x, DOCK_Z))
		else: c.add_point(Vector2(x, DOCK_Z)); c.add_point(Vector2(x, 17.6), Vector2.ZERO, Vector2(0, 2.9)); c.add_point(Vector2(x - 4.4, 22.25), Vector2(2.9, 0), Vector2.ZERO)
		_ways[key] = c
	return _ways[key]
## Where a lorry is and which way it faces, for each part of its trip.
static func lorry_at(kind: String, side: String, phase: String, t: float, secs := 3.5) -> Array:
	var x: float = D.DOCK_IN if side == "in" else D.DOCK_OUT; var key := ""; var k := 0.0
	match phase:
		"come": key = "come_" + side; k = clampf(t / secs, 0, 1); k = 1.0 - pow(1.0 - k, 1.7)
		"own": key = "own_in"; k = smoothstep(0.0, 1.0, clampf(t / 3.0, 0, 1))
		"back": key = "back_" + side; k = smoothstep(0.0, 1.0, clampf(t / 2.4, 0, 1))
		"go": return [Vector2(x - 4.4 + pow(clampf(t / 3.2, 0, 1), 1.8) * 60.0, 22.25), PI]
		_: return [Vector2(x, DOCK_Z), -PI / 2]
	var c := _way(key); var l := c.get_baked_length(); var at := c.sample_baked(l * k); var d := c.sample_baked(minf(l, l * k + 0.25)) - c.sample_baked(maxf(0.0, l * k - 0.25)); if phase == "back": d = -d
	return [at, atan2(d.y, -d.x)]
static func lorry(farm_, kind: String) -> Node3D:
	if kind == "toll": return M.lorry("pigs")
	var n := Node3D.new(); var stripe: Color = Color(D.LABELS[farm_.s.plant.label]); var white := Look.clean(Color("eef0ee")); var dark := M.mat(Color("26272a"), 0.7); var steel := Look.steel(); var band := Look.clean(stripe)
	var glass := StandardMaterial3D.new(); glass.albedo_color = Color("1c262b"); glass.roughness = 0.08; glass.metallic = 0.3
	for z in [-0.34, 0.34]: M.part(n, M.box(3.5, 0.13, 0.08), Vector3(-0.05, 0.42, z), dark)
	M.part(n, M.box(0.98, 0.52, 1.12), Vector3(-1.45, 0.72, 0), white); M.part(n, M.box(0.86, 0.50, 1.04), Vector3(-1.40, 1.20, 0), white); M.part(n, M.box(0.80, 0.34, 1.06), Vector3(-1.40, 1.23, 0), glass); M.part(n, M.box(0.05, 0.38, 0.94), Vector3(-1.835, 1.20, 0), glass, Vector3(0, 0, -0.10)); M.part(n, M.box(0.88, 0.05, 1.08), Vector3(-1.40, 1.46, 0), white)
	M.part(n, M.box(0.10, 0.17, 1.16), Vector3(-1.96, 0.47, 0), steel); M.part(n, M.box(0.04, 0.16, 0.60), Vector3(-1.95, 0.72, 0), dark); M.part(n, M.box(0.99, 0.10, 1.13), Vector3(-1.45, 0.60, 0), band)
	for z in [-0.43, 0.43]: M.part(n, M.tube(0.075, 0.075, 0.04, 16), Vector3(-1.945, 0.72, z), M.mat(Color("f3ecd2"), 0.15, 0.3), Vector3(0, 0, PI / 2)); M.part(n, M.box(0.03, 0.22, 0.10), Vector3(-1.72, 1.20, z * 1.52), dark)
	M.part(n, M.box(2.44, 0.08, 1.16), Vector3(0.45, 0.55, 0), steel)
	if kind == "meat":
		M.part(n, M.box(2.42, 1.22, 1.18), Vector3(0.45, 1.20, 0), white); M.part(n, M.box(2.43, 0.16, 1.19), Vector3(0.45, 0.76, 0), band); M.part(n, M.box(0.16, 0.36, 0.80), Vector3(-0.83, 1.62, 0), Look.clean(Color("cfd5d5"))); M.part(n, M.box(0.03, 1.10, 0.02), Vector3(1.67, 1.18, 0), dark)
		for q in [[0.60, 0.0], [-0.60, PI]]: var l := Label3D.new(); l.name = "Brand%d" % int(q[1]); l.text = farm_.brand(); l.font = Barn.font; l.font_size = 64; l.pixel_size = minf(0.0052, 2.1 / (maxi(6, l.text.length()) * 38.0)); l.modulate = stripe.darkened(0.25); l.outline_size = 0; l.position = Vector3(0.45, 1.28, q[0]); l.rotation.y = q[1]; l.double_sided = false; n.add_child(l)
	else:
		for y in [0.80, 1.36]: for z in [-0.55, 0.55]: M.part(n, M.box(2.42, 0.42 if y < 1.0 else 0.10, 0.035), Vector3(0.45, y, z), white if y < 1.0 else steel)
		for x in [-0.74, 1.64]: M.part(n, M.box(0.035, 0.42, 1.10), Vector3(x, 0.80, 0), white); M.part(n, M.box(0.035, 0.10, 1.10), Vector3(x, 1.36, 0), steel)
		for i in 9: for z in [-0.55, 0.55]: M.part(n, M.box(0.03, 0.60, 0.03), Vector3(-0.74 + i * 0.2975, 1.10, z), steel)
		M.part(n, M.box(2.48, 0.04, 1.18), Vector3(0.45, 1.46, 0), white); M.part(n, M.box(2.43, 0.08, 1.125), Vector3(0.45, 0.94, 0), band)
	for x in [-1.40, 0.80, 1.36]:
		for z in [-0.48, 0.48]: M.part(n, M.tube(0.255, 0.255, 0.17, 26), Vector3(x, 0.255, z), M.mat(Color("1b1a1a"), 0.95), Vector3(PI / 2, 0, 0)); M.part(n, M.tube(0.14, 0.14, 0.18, 18), Vector3(x, 0.255, z), steel, Vector3(PI / 2, 0, 0))
	Barn._merge(n); return n

# ---------------------------------------------------------------- building
func _label(n: Node3D, text: String, at: Vector3, size: float, c := Color("f4f5f2"), turn := Vector3.ZERO) -> Label3D:
	var l := Label3D.new(); l.text = text; l.font_size = 72; l.font = Barn.font; l.pixel_size = size; l.modulate = c; l.outline_size = 0; l.position = at; l.rotation = turn; l.shaded = false; l.double_sided = false; n.add_child(l); return l
func _fence(n: Node3D, a: Vector3, b: Vector3) -> void:
	var steel := Look.galv(); var d := b - a; var k := maxi(1, roundi(d.length() / 2.2))
	for i in k + 1: M.part(n, M.tube(0.030, 0.030, 1.05, 8), a + d * i / k + Vector3(0, 0.52, 0), steel)
	for y in [0.08, 0.54, 1.0]: M.pipe(n, a + Vector3(0, y, 0), b + Vector3(0, y, 0), 0.012, steel)
func _make_land() -> void:
	if land: land.queue_free()
	land = Node3D.new(); add_child(land); var p := D.PLOT; var mid := p.get_center()
	if not farm.s.plant.own:
		# A plain wooden board by the lane, and four stakes with a rope
		var oak := Look.wood(Color("9c8468")); var at := Vector3(mid.x - 2.0, 0, p.end.y - 0.9)
		for x in [-1.5, 1.5]: M.part(land, M.box(0.12, 1.9, 0.12), at + Vector3(x, 0.95, 0), oak)
		M.part(land, M.box(3.5, 1.15, 0.07), at + Vector3(0, 1.45, 0.04), Look.paint(Color("e9e6dc"))); M.part(land, M.box(3.5, 0.10, 0.08), at + Vector3(0, 1.98, 0.045), Look.paint(Color("a3322b"))); _label(land, T("Land for sale"), at + Vector3(0, 1.62, 0.085), 0.0056, Color("2a2622")); _label(land, T("room for a meat factory"), at + Vector3(0, 1.22, 0.085), 0.0030, Color("55504a"))
		for q in [p.position, Vector2(p.end.x, p.position.y), p.end, Vector2(p.position.x, p.end.y)]: M.part(land, M.box(0.08, 0.8, 0.08), Vector3(q.x, 0.4, q.y), oak); M.part(land, M.box(0.085, 0.14, 0.085), Vector3(q.x, 0.74, q.y), Look.paint(Color("a3322b")))
		Barn._merge(land); return
	var yard := Look.concrete(Color("d6d5cf"), 0.05); M.part(land, M.box(p.size.x, 0.06, p.size.y - 2.6), Vector3(mid.x, -0.02, p.position.y + (p.size.y - 2.6) / 2.0), yard)
	for x in [D.DOCK_IN, D.DOCK_OUT]: M.part(land, M.box(3.3, 0.062, 3.4), Vector3(x, -0.02, p.end.y - 1.0), Look.concrete(Color("b4b4b0"), 0.10)); M.part(land, M.box(3.0, 0.066, 7.0), Vector3(x, -0.018, 13.4), Look.concrete(Color("b4b4b0"), 0.10))
	# The fence, open at both drives, with a boom at each
	var c := [Vector3(p.position.x + 0.1, 0, p.end.y - 0.1), Vector3(p.position.x + 0.1, 0, p.position.y + 0.1), Vector3(p.end.x - 0.1, 0, p.position.y + 0.1), Vector3(p.end.x - 0.1, 0, p.end.y - 0.1)]; for i in 3: _fence(land, c[i], c[i + 1])
	_fence(land, Vector3(D.DOCK_IN + 1.7, 0, c[0].z), Vector3(D.DOCK_OUT - 1.7, 0, c[0].z)); var white := Look.clean(Color("eceeec")); var red := Look.clean(Color("a3322b"))
	for x in [D.DOCK_IN, D.DOCK_OUT]:
		M.part(land, M.box(0.30, 0.95, 0.30), Vector3(x + 1.62, 0.47, c[0].z - 0.5), Look.clean(Color("c78a24"))); var b := Node3D.new(); b.name = "Boom%d" % int(x); b.position = Vector3(x + 1.62, 0.88, c[0].z - 0.5); land.add_child(b); b.rotation.z = -1.35
		for i in 6: var o := M.part(b, M.box(0.52, 0.07, 0.05), Vector3(-0.26 - i * 0.52, 0, 0), white if i % 2 else red); o.set_meta("fan", true)
	# A strip of lawn at the front with the name of the factory
	M.part(land, M.box(31.0, 0.07, 2.2), Vector3(mid.x - 0.1, -0.01, p.end.y - 1.45), Look.surf("grass", Color(1.02, 1.16, 0.98), {"per": 3.2, "keep": 0.0, "grime": 0.0})); var at := Vector3(mid.x - 0.1, 0, p.end.y - 1.7)
	for x in [-2.6, 2.6]: M.part(land, M.box(0.14, 1.5, 0.14), at + Vector3(x, 0.75, 0), Look.galv())
	M.part(land, M.box(5.8, 0.95, 0.10), at + Vector3(0, 1.30, 0), white); var band := M.part(land, M.box(5.8, 0.16, 0.11), at + Vector3(0, 0.90, 0), Look.clean(Color(D.LABELS[farm.s.plant.label]))); band.set_meta("fan", true); band.name = "Stripe"
	for i in 22: M.part(land, M.ball(0.20), at + Vector3(-5.2 + i * 0.5, 0.10, 0.45), Look.surf("grass", Color(0.62, 0.80, 0.58), {"per": 0.8, "bump": 2.0, "grime": 0.0}), Vector3.ZERO, Vector3(1.5, 1.0, 1.1))
	Barn._merge(land); _label(land, farm.brand(), at + Vector3(0, 1.38, 0.056), 0.0070, Color("2a2f33")).name = "Name"
	var stop := Node3D.new(); stop.name = "Stop"; land.add_child(stop)
	for x in [D.DOCK_IN, D.DOCK_OUT]: M.part(stop, M.box(2.4, 0.62, 0.06), Vector3(x, 0.95, c[0].z + 0.02), red); _label(stop, T("Closed by the vet"), Vector3(x, 0.96, c[0].z + 0.06), 0.0036)
	stop.visible = false
## Floor and walls of one hall. `gaps` are openings: side (0 front, 1 left, 2 back, 3 right), from, to.
func _shell(n: Node3D, k: String, gaps: Array, floor_: Material, panel: Material = null, high := 0.0) -> void:
	var r: Rect2 = D.HALLS[k].at; var w := r.size.x; var h := r.size.y; var mid := r.get_center(); var steel := Look.galv(); var band := Look.clean(BAND[k]); if panel == null: panel = Look.clean(Color("eceeec"), {"ribs": Vector3(24, 0, 24)})
	var back := high if high > 0.0 else 1.5 if r.position.y < 5.0 else 1.0
	M.part(n, M.box(w + 0.16, 0.08, h + 0.16), Vector3(mid.x, 0.0, mid.y), Look.concrete(Color("c9c7c1"), 0.15)); M.part(n, M.box(w - 0.10, 0.05, h - 0.10), Vector3(mid.x, 0.026, mid.y), floor_)
	for side in 4:
		var flat := side % 2 == 0; var tall := back if side == 2 else 0.72; var a0 := r.position.x if flat else r.position.y; var a1 := a0 + (w if flat else h); var fix: float = [r.end.y - 0.06, r.position.x + 0.06, r.position.y + 0.06, r.end.x - 0.06][side]
		var cuts: Array = gaps.filter(func(g): return g[0] == side); cuts.sort_custom(func(a, b): return a[1] < b[1]); var from := a0
		for g in cuts + [[side, a1, a1]]:
			var l: float = g[1] - from; var m: float = (g[1] + from) / 2.0; from = g[2]; if l < 0.06: continue
			var slab := func(y0: float, y1: float, thick: float, mt: Material) -> void: M.part(n, M.box(l, y1 - y0, thick) if flat else M.box(thick, y1 - y0, l), Vector3(m, (y0 + y1) / 2.0, fix) if flat else Vector3(fix, (y0 + y1) / 2.0, m), mt)
			slab.call(0.0, 0.20, 0.14, Look.concrete(Color("c4c2bb"), 0.25)); slab.call(0.20, tall, 0.10, panel); slab.call(tall - 0.18, tall - 0.08, 0.115, band); slab.call(tall, tall + 0.035, 0.14, steel)
	var wide := minf(w - 0.3, 3.3); M.part(n, M.box(wide, 0.34, 0.05), Vector3(mid.x, back + 0.20, r.position.y + 0.05), band); _label(n, D.HALLS[k].name, Vector3(mid.x, back + 0.20, r.position.y + 0.09), minf(0.0034, wide / (D.HALLS[k].name.length() * 42.0)))
func _cooler(n: Node3D, x: float, z: float) -> void:
	M.part(n, M.box(1.3, 0.42, 0.40), Vector3(x, 1.18, z + 0.28), Look.clean(Color("dfe5e6"))); for q in [-0.32, 0.32]: M.part(n, M.tube(0.16, 0.16, 0.02, 22), Vector3(x + q, 1.18, z + 0.49), M.mat(Color("2a3136"), 0.6), Vector3(PI / 2, 0, 0)); var f := MeshInstance3D.new(); f.mesh = Barn._blades(); f.scale = Vector3.ONE * 0.5; f.position = Vector3(x + q, 1.18, z + 0.505); f.material_override = Look.steel(Color("9aa1a2")); f.set_meta("fan", true); f.add_to_group("plant_fan"); f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(f)
func _many(n: Node3D, name_: String, mesh: Mesh, mt: Material, list: Array, colours := false) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = colours; mm.mesh = mesh; mm.instance_count = list.size(); for i in list.size(): mm.set_instance_transform(i, list[i])
	mm.visible_instance_count = 0; var o := MultiMeshInstance3D.new(); o.name = name_; o.multimesh = mm; o.material_override = mt; n.add_child(o)
static var _shapes := {}
static func _mesh(kind: String) -> Mesh:
	if not _shapes.has(kind):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var add := func(m: Mesh, at: Vector3, size := Vector3.ONE, turn := Vector3.ZERO) -> void: st.append_from(m, 0, Transform3D(Basis.from_euler(turn).scaled(size), at))
		match kind:
			"carcass": add.call(M.ball(0.5), Vector3(0, -0.52, 0), Vector3(0.30, 0.88, 0.24)); add.call(M.tube(0.085, 0.040, 0.26, 12), Vector3(0, -0.12, 0)); add.call(M.ball(0.5), Vector3(0, -0.86, 0), Vector3(0.20, 0.30, 0.18)); add.call(M.tube(0.012, 0.012, 0.14, 8), Vector3(0, 0.05, 0))
			"ham": add.call(M.ball(0.5), Vector3(0, -0.29, 0), Vector3(0.23, 0.33, 0.17)); add.call(M.tube(0.062, 0.030, 0.20, 12), Vector3(0, -0.10, 0)); add.call(M.tube(0.006, 0.006, 0.10, 6), Vector3(0, 0.03, 0))
			"sausage": for i in 4: add.call(M.tube(0.020, 0.020, 0.26, 10), Vector3(-0.12 + i * 0.08, -0.15, 0)); add.call(M.ball(0.020), Vector3(-0.12 + i * 0.08, -0.28, 0))
			"tray": add.call(M.box(0.30, 0.035, 0.22), Vector3.ZERO)
			"meat": for i in 3: add.call(M.ball(0.5), Vector3(-0.085 + i * 0.085, 0.032, 0), Vector3(0.10, 0.045, 0.17), Vector3(0, 0.25, 0.25))
			"box": add.call(M.box(0.42, 0.30, 0.36), Vector3.ZERO)
		_shapes[kind] = st.commit()
	return _shapes[kind]
func _make_hall(k: String, lv: int) -> Node3D:
	var n := Node3D.new(); var r: Rect2 = D.HALLS[k].at; var mid := r.get_center(); var steel := Look.galv(); var iron := Look.surf("steel", Color("e2e7e8"), {"metal": 0.35, "per": 1.4, "bump": 0.12, "plain": 0.85, "grime": 0.04}); var white := Look.clean(Color("eef0ee")); var dark := M.mat(Color("26292c"), 0.6); var wet := Look.clean(Color("c3cbc9"), {"keep": 0.0, "cover": 0.0, "grime": 0.0, "rough": 0.35}); var P := Transform3D.IDENTITY
	if lv == 0:
		# A marked-out place that says what can stand here
		M.part(n, M.box(r.size.x, 0.03, r.size.y), Vector3(mid.x, 0.012, mid.y), Look.concrete(Color("b7b4ac"), 0.5)); var yellow := Look.clean(Color("c79a2e"))
		for q in [[Vector3(mid.x, 0.03, r.position.y), r.size.x, 0.08], [Vector3(mid.x, 0.03, r.end.y), r.size.x, 0.08], [Vector3(r.position.x, 0.03, mid.y), 0.08, r.size.y], [Vector3(r.end.x, 0.03, mid.y), 0.08, r.size.y]]: M.part(n, M.box(q[1], 0.012, q[2]), q[0], yellow)
		Barn._merge(n); _label(n, D.HALLS[k].name, Vector3(mid.x, 0.05, mid.y - 0.25), minf(0.0056, (r.size.x - 0.5) / (D.HALLS[k].name.length() * 40.0)), Color("4a4842"), Vector3(-PI / 2, 0, 0)); _label(n, T("not built yet"), Vector3(mid.x, 0.05, mid.y + 0.45), 0.0034, Color("6c6a63"), Vector3(-PI / 2, 0, 0)); return n
	match k:
		"pens":
			_shell(n, k, [[1, 13.95, 14.95], [2, 44.15, 44.92]], Look.surf("concrete", Color("c0beb7"), {"per": 2.6, "keep": 0.0, "cover": 0.0, "ribs": Vector3(42, 0, 0)}))
			for i in range(0, COLS + 1, 2):
				var x := 38.85 + i * 0.66
				for z in [[10.62, 12.0], [12.84, 15.55]]: for y in [0.28, 0.54]: M.pipe(n, Vector3(x, y, z[0]), Vector3(x, y, z[1]), 0.017, steel)
				for z in [12.0, 12.84, 14.17, 15.55]: M.pipe(n, Vector3(x, 0.04, z), Vector3(x, 0.60, z), 0.020, steel)
			for y in [0.28, 0.54]: M.pipe(n, Vector3(38.85, y, 14.17), Vector3(38.85 + COLS * 0.66, y, 14.17), 0.017, steel)
			M.pipe(n, Vector3(38.9, 0.92, 14.17), Vector3(44.1, 0.92, 14.17), 0.022, steel); for i in COLS: M.pipe(n, Vector3(39.18 + i * 0.66, 0.92, 14.17), Vector3(39.18 + i * 0.66, 0.60, 14.17), 0.010, steel)
			# The bridge from the lorry, and the way to the closed door: solid sides, so pigs see nothing that frightens them
			M.part(n, M.box(1.45, 0.05, 0.92), Vector3(37.28, 0.05, 14.45), Look.concrete(Color("b9b6ae"))); for z in [13.98, 14.92]: M.part(n, M.box(1.40, 0.50, 0.04), Vector3(37.28, 0.30, z), white)
			var side := Look.clean(Color("d5dad8")); M.part(n, M.box(5.0, 0.55, 0.05), Vector3(42.45, 0.30, 10.12), side); M.part(n, M.box(4.9, 0.55, 0.05), Vector3(42.55, 0.30, 9.42), side); M.part(n, M.box(0.05, 0.55, 1.1), Vector3(45.0, 0.30, 9.96), side); M.part(n, M.box(0.05, 0.55, 1.1), Vector3(39.12, 0.30, 9.58), side)
		"kill":
			_shell(n, k, [[0, 39.15, 40.05], [3, 3.3, 5.2]], wet)
			# The closed part has a roof and no windows
			M.part(n, M.box(2.95, 1.80, 6.25), Vector3(39.68, 0.95, 5.75), Look.clean(Color("dde2e1"), {"ribs": Vector3(18, 0, 18)})); M.part(n, M.box(3.10, 0.08, 6.40), Vector3(39.68, 1.89, 5.75), Look.clean(Color("c3c9c8"), {"ribs": Vector3(30, 0, 0), "grime": 0.0})); M.part(n, M.box(0.94, 1.02, 0.06), Vector3(DOOR.x, 0.55, 8.90), dark)
			for i in 7: M.part(n, M.box(0.115, 0.96, 0.02), Vector3(DOOR.x - 0.39 + i * 0.13, 0.54, 8.945), M.mat(Color("8fa9b2"), 0.35))
			for z in [3.6, 7.4]: M.part(n, M.box(0.7, 0.32, 0.7), Vector3(39.4, 2.08, z), Look.clean(Color("c9d0cf"))); M.part(n, M.tube(0.24, 0.24, 0.04, 20), Vector3(39.4, 2.26, z), dark)
			# Washing tunnel, then the rail to the chill room
			for q in ([4.25, 6.9] if lv > 1 else [4.25]):
				M.part(n, M.box(1.9, 1.25, 1.0), Vector3(42.15, 1.30, q), iron); M.part(n, M.box(1.96, 0.05, 1.06), Vector3(42.15, 1.95, q), steel); for x in [41.4, 42.9]: M.part(n, M.box(0.10, 0.66, 0.90), Vector3(x, 0.35, q), steel)
				M.part(n, M.box(0.02, 1.1, 0.62), Vector3(43.11, 1.28, q), dark); M.pipe(n, Vector3(43.0, RAIL, q), Vector3(47.9 if q < 5 else 46.6, RAIL, q), 0.030, steel)
				for x in [44.3, 45.7]: M.pipe(n, Vector3(x, RAIL, q), Vector3(x, 2.12, q), 0.014, steel)
				M.part(n, M.box(3.2, 0.16, 0.62), Vector3(45.0, 0.13, q + 0.95), Look.clean(Color("9fb3b8"), {"ribs": Vector3(40, 0, 0)}))
				for x in [44.0, 45.4]: M.part(n, M.box(0.16, 0.30, 0.14), Vector3(x, 0.95, q + 0.55), iron); M.pipe(n, Vector3(x, 0.10, q + 0.55), Vector3(x, 0.85, q + 0.55), 0.016, steel)
			if lv > 1: M.pipe(n, Vector3(46.6, RAIL, 6.9), Vector3(46.6, RAIL, 4.25), 0.030, steel)
			M.part(n, M.box(0.62, 0.05, 0.14), Vector3(45.3, 1.98, 4.75), white); M.part(n, M.box(0.56, 0.02, 0.10), Vector3(45.3, 1.95, 4.75), M.mat(Color("f4f8ff"), 0.3, 1.5))
			M.part(n, M.box(0.9, 0.5, 0.36), Vector3(42.2, 0.42, 8.55), iron); M.pipe(n, Vector3(42.2, 0.66, 8.70), Vector3(42.2, 0.92, 8.70), 0.012, steel); M.pipe(n, Vector3(42.2, 0.92, 8.70), Vector3(42.2, 0.90, 8.56), 0.012, steel)
			_many(n, "Rail", _mesh("carcass"), _cloth(), _blank(14))
		"chill":
			_shell(n, k, [[1, 3.3, 5.2], [3, 3.6, 5.2]], Look.clean(Color("b9c9d1"), {"keep": 0.0, "cover": 0.0, "grime": 0.0, "rough": 0.4})); _cooler(n, 49.7, r.position.y); _cooler(n, 52.3, r.position.y); var list := []
			for q in 7: var z := 8.35 - q * 0.74; M.pipe(n, Vector3(48.3, RAIL, z), Vector3(53.7, RAIL, z), 0.022, steel); for x in 7: list.append(Transform3D(Basis(Vector3.UP, PI / 2 + sin(q * 3.0 + x) * 0.12), Vector3(48.75 + x * 0.76, RAIL - 0.03, z)))
			for x in [48.25, 51.0, 53.75]: M.pipe(n, Vector3(x, RAIL + 0.03, 3.6), Vector3(x, RAIL + 0.03, 8.6), 0.030, steel); for z in [3.5, 8.6]: M.pipe(n, Vector3(x, 0.05, z), Vector3(x, RAIL + 0.03, z), 0.030, steel)
			_many(n, "Hang", _mesh("carcass"), _cloth(), list)
		"cut":
			_shell(n, k, [[1, 3.6, 5.2], [0, 60.6, 62.0]], wet); var trays := []
			for q in lv:
				var z: float = [5.5, 7.35, 3.75][q]; M.part(n, M.box(6.9, 0.05, 0.52), Vector3(59.0, 0.62, z), Look.clean(Color("e9edec"), {"grime": 0.0})); for y in [0.56, 0.66]: for e in [-0.28, 0.28]: M.part(n, M.box(6.9, 0.05, 0.03), Vector3(59.0, y, z + e), iron)
				for x in [55.7, 57.4, 59.0, 60.7, 62.3]: M.part(n, M.box(0.05, 0.58, 0.50), Vector3(x, 0.30, z), steel)
				M.part(n, M.box(6.0, 0.035, 0.09), Vector3(59.0, 1.95, z), white); M.part(n, M.box(5.9, 0.02, 0.05), Vector3(59.0, 1.925, z), M.mat(Color("f7f4ea"), 0.3, 1.2)); for x in [56.2, 61.8]: M.pipe(n, Vector3(x, 0.62, z - 0.30), Vector3(x, 1.95, z - 0.30), 0.014, steel); M.pipe(n, Vector3(x, 1.95, z - 0.30), Vector3(x, 1.95, z), 0.014, steel)
				for i in 13: trays.append(P)
			for i in 6: M.part(n, M.box(0.42, 0.30, 0.36), Vector3(62.55, 0.21 + (i % 3) * 0.31, 8.0 + (i / 3) * 0.42 - 0.3), Look.clean(Color("d9d2c2")))
			_many(n, "Trays", _mesh("tray"), white, trays); _many(n, "Meat", _mesh("meat"), Look.clean(Color("bb7d72"), {"grime": 0.0, "rough": 0.5}), trays)
			if farm.s.tech.has("carver"): for q in mini(2, lv): _robot(n, Vector3(61.4, 0, [5.5, 7.35][q] - 0.62), q)
		"cold":
			_shell(n, k, [[2, 63.15, 64.35], [3, 13.9, 15.0]], Look.clean(Color("b3c6cf"), {"keep": 0.0, "cover": 0.0, "grime": 0.0, "rough": 0.4}), null, 1.2); _cooler(n, 67.6, r.position.y - 0.05); var list := []; var blue := Look.clean(Color("38698c"))
			for y in 3:
				for z in [15.75, 13.05, 11.75]: M.part(n, M.box(4.1, 0.035, 0.56), Vector3(66.62, 0.12 + y * 0.48, z), steel); for x in 8: list.append(Transform3D(Basis(Vector3.UP, sin(x * 5.0 + z) * 0.05), Vector3(64.86 + x * 0.503, 0.29 + y * 0.48, z)))
			for z in [15.75, 13.05, 11.75]: for x in [64.57, 66.62, 68.67]: for e in [-0.27, 0.27]: M.part(n, M.box(0.05, 1.42, 0.05), Vector3(x, 0.72, z + e), blue)
			_many(n, "Boxes", _mesh("box"), Look.clean(Color("d9d2c2")), list); _many(n, "Brand", _mesh("box"), Look.clean(Color(D.LABELS[farm.s.plant.label])), list)
		"kitchen":
			_shell(n, k, [[2, 52.3, 53.4], [3, 13.4, 14.5]], Look.clean(Color("c9c3b6"), {"keep": 0.0, "cover": 0.0, "grime": 0.0, "rough": 0.45})); var list := []
			for i in mini(3, lv + 1): var at := Vector3(51.75 + i * 1.05, 0, 11.35); M.part(n, M.tube(0.34, 0.42, 0.52, 28), at + Vector3(0, 0.42, 0), iron); M.part(n, M.tube(0.43, 0.43, 0.05, 28), at + Vector3(0, 0.69, 0), steel); M.part(n, M.tube(0.37, 0.37, 0.02, 28), at + Vector3(0, 0.70, 0), M.mat(Color("9a6a4c"), 0.5)); for a in 3: M.pipe(n, at + Vector3(cos(a * 2.1), 0, sin(a * 2.1)) * 0.30 + Vector3(0, 0.04, 0), at + Vector3(cos(a * 2.1), 0, sin(a * 2.1)) * 0.30 + Vector3(0, 0.3, 0), 0.022, steel)
			M.part(n, M.box(2.6, 0.05, 0.75), Vector3(52.7, 0.62, 13.6), iron); for x in [51.5, 53.9]: M.part(n, M.box(0.05, 0.6, 0.65), Vector3(x, 0.32, 13.6), steel)
			for i in 3: M.part(n, M.box(0.28, 0.12, 0.40), Vector3(51.9 + i * 0.75, 0.71, 13.55), Look.clean([Color("c78a24"), Color("d9dedb"), Color("a3475a")][i]))
			M.part(n, M.box(1.05, 1.55, 0.9), Vector3(55.8, 0.80, 11.25), iron); M.part(n, M.box(0.80, 1.20, 0.02), Vector3(55.8, 0.80, 11.71), M.mat(Color("4a3a30"), 0.25)); M.pipe(n, Vector3(55.8, 1.55, 11.1), Vector3(55.8, 2.15, 11.1), 0.09, steel)
			for i in 3:
				var o := Vector3(51.9 + i * 1.55, 0, 15.6); for x in [-0.55, 0.55]: M.pipe(n, o + Vector3(x, 0.05, 0), o + Vector3(x, 1.32, 0), 0.018, steel); M.pipe(n, o + Vector3(x, 0.05, -0.25), o + Vector3(x, 0.05, 0.25), 0.018, steel)
				for y in [0.78, 1.30]: M.pipe(n, o + Vector3(-0.55, y, 0), o + Vector3(0.55, y, 0), 0.014, steel); for x in 3: list.append(Transform3D(Basis.IDENTITY, o + Vector3(-0.36 + x * 0.36, y, 0)))
			_many(n, "Sausages", _mesh("sausage"), Look.surf("hide", Color("8d3f2c"), {"per": 0.3, "bump": 0.4, "rough": 0.5, "keep": 0.0, "cover": 0.0}), list); _steam(n, Vector3(55.8, 2.2, 11.1), 10)
		"ham":
			_shell(n, k, [[1, 13.4, 14.5]], Look.surf("planks", Color("a08a70"), {"along": 0.0, "per": 1.4, "keep": 0.0, "cover": 0.0, "grime": 0.4}), Look.wood(Color("8f6f54")), 1.35); var oak := Look.wood(Color("7d5f47")); var list := []
			for q in 4:
				var z := 15.9 - q * 1.42 if q < 2 else 12.55 - (q - 2) * 1.0; for x in [57.9, 59.75, 61.6]: M.part(n, M.box(0.09, 1.85, 0.09), Vector3(x, 0.95, z), oak)
				for y in [1.05, 1.82]: M.part(n, M.box(3.8, 0.07, 0.07), Vector3(59.75, y, z), oak); for x in 9: list.append(Transform3D(Basis(Vector3.UP, sin(x * 4.0 + q) * 0.5), Vector3(58.12 + x * 0.407, y - 0.05, z)))
			var skin := StandardMaterial3D.new(); skin.vertex_color_use_as_albedo = true; skin.roughness = 0.62; skin.albedo_texture = Look.tex("hide_a"); skin.uv1_triplanar = true; skin.uv1_scale = Vector3.ONE * 2.0; _many(n, "Hams", _mesh("ham"), skin, list, true)
		"lab":
			var c := Vector3(47.45, 0, 12.7); M.part(n, M.box(r.size.x, 0.05, r.size.y), Vector3(mid.x, 0.02, mid.y), Look.concrete(Color("cfcdc7"), 0.10)); M.part(n, M.box(2.6, 1.45, 3.0), c + Vector3(0, 0.76, 0), Look.clean(Color("eceeec"), {"ribs": Vector3(24, 0, 24)})); M.part(n, M.box(2.62, 0.14, 3.02), c + Vector3(0, 1.34, 0), Look.clean(BAND.lab)); M.part(n, M.box(2.8, 0.08, 3.2), c + Vector3(0, 1.52, 0), Look.clean(Color("c3c9c8"), {"ribs": Vector3(30, 0, 0), "grime": 0.0}))
			M.part(n, M.box(0.62, 1.12, 0.05), c + Vector3(0.75, 0.60, 1.51), Look.clean(Color("9fb0b8"))); M.part(n, M.box(1.1, 0.46, 0.03), c + Vector3(-0.42, 0.82, 1.515), M.mat(Color("8fb4c4"), 0.15, 0.25)); M.part(n, M.box(0.6, 0.35, 0.5), c + Vector3(0.6, 1.74, -0.6), Look.clean(Color("d5d9d7"))); _label(n, T("Lab"), c + Vector3(0, 1.34, 1.52), 0.0024)
			for i in 2:
				var o := Vector3(49.28, 0, 12.0 + i * 1.75); M.part(n, M.tube(0.66, 0.66, 0.50, 34), o + Vector3(0, 0.26, 0), Look.concrete(Color("c6c5bf"), 0.25)); M.part(n, M.tube(0.58, 0.58, 0.02, 34), o + Vector3(0, 0.505, 0), M.mat([Color("51604c"), Color("3f6f78")][i], 0.08)); M.pipe(n, o + Vector3(-0.66, 0.60, 0), o + Vector3(0.66, 0.60, 0), 0.022, steel)
			M.pipe(n, Vector3(49.28, 0.30, 14.4), Vector3(49.28, 0.30, 15.6), 0.07, Look.clean(Color("38698c"))); M.pipe(n, Vector3(49.28, 0.30, 15.6), Vector3(46.4, 0.30, 15.6), 0.07, Look.clean(Color("38698c")))
	Barn._merge(n); return n
func _blank(k: int) -> Array:
	var out := []; out.resize(k); out.fill(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3(45, -2, 4))); return out
static func _cloth() -> Material: return Look.surf("cloth", Color("e6ddd0"), {"per": 0.30, "keep": 0.0, "cover": 0.0, "grime": 0.0})
func _robot(n: Node3D, at: Vector3, i: int) -> void:
	var yellow := Look.clean(Color("d59a2a")); M.part(n, M.tube(0.17, 0.14, 0.75, 18), at + Vector3(0, 0.40, 0), Look.clean(Color("40464a"))); var a := Node3D.new(); a.name = "Arm%d" % i; a.position = at + Vector3(0, 0.82, 0); a.set_meta("fan", true); n.add_child(a)
	M.part(a, M.box(0.16, 0.62, 0.16), Vector3(0, 0.26, 0.08), yellow, Vector3(0.35, 0, 0)); M.part(a, M.ball(0.11), Vector3(0, 0.55, 0.19), Look.clean(Color("40464a"))); M.part(a, M.box(0.12, 0.12, 0.52), Vector3(0, 0.42, 0.42), yellow, Vector3(0.5, 0, 0)); M.part(a, M.box(0.03, 0.24, 0.07), Vector3(0, 0.18, 0.64), Look.steel())
func _steam(n: Node3D, at: Vector3, k: int) -> void:
	var p := GPUParticles3D.new(); p.name = "Steam"; p.amount = k; p.lifetime = 2.4; p.position = at; p.emitting = false; var pm := ParticleProcessMaterial.new(); pm.direction = Vector3(0.2, 1, 0); pm.spread = 12.0; pm.initial_velocity_min = 0.35; pm.initial_velocity_max = 0.6; pm.gravity = Vector3(0.15, 0.1, 0); pm.scale_min = 0.5; pm.scale_max = 1.1
	var c := Curve.new(); c.add_point(Vector2(0, 0.4)); c.add_point(Vector2(1, 1.6)); var ct := CurveTexture.new(); ct.curve = c; pm.scale_curve = ct; p.process_material = pm; var q := QuadMesh.new(); q.size = Vector2.ONE * 0.45; var white_ := M.puff().duplicate(); white_.albedo_color = Color(0.93, 0.95, 0.96, 0.30); q.material = white_; p.draw_pass_1 = q; n.add_child(p)

# ---------------------------------------------------------------- the crew
## Places to stand: hall, x, z, where to look, and what the hands do. The first ones are filled first.
func _stations(k: String, lv: int) -> Array:
	match k:
		"kill": return [["inspect", 45.3, 5.2, PI], ["cut", 44.0, 5.2, PI], ["cut", 46.0, 5.2, PI]] + ([["cut", 44.0, 7.85, PI], ["inspect", 45.3, 7.85, PI], ["cut", 46.0, 7.85, PI]] if lv > 1 else []) + ([["wash", 46.2, 3.2, 0.0], ["wash", 44.6, 3.2, 0.0]] if lv > 2 else [])
		"cut":
			var out := []; for q in lv: var z: float = [5.5, 7.35, 3.75][q]; for i in 3: out.append(["cut" if i < 2 else "pack", 56.9 + i * 1.75, z + (0.60 if i % 2 == 0 else -0.60), PI if i % 2 == 0 else 0.0])
			return out
		"kitchen": return [["stir", 51.75, 12.1, PI], ["pack", 52.6, 14.25, PI], ["pack", 53.5, 12.95, 0.0]].slice(0, [1, 3, 3][lv - 1])
		"ham": return [["inspect", 58.7, 15.1, 0.0]]
		"pens": return [["watch", 38.1, 9.8, 1.2]]
		"cold": return [["cart", 0, 0, 0.0], ["cart", 1, 0, 0.0], ["pack", 67.6, 15.15, 0.0]]
	return []
const ROUND := [Vector2(61.3, 8.3), Vector2(61.3, 9.75), Vector2(63.75, 9.75), Vector2(63.75, 14.45), Vector2(65.9, 14.45), Vector2(63.75, 14.45), Vector2(63.75, 9.75), Vector2(61.3, 9.75)]
func _make_crew() -> void:
	for c in crew: c.node.queue_free()
	crew = []; var left: int = farm.s.plant.crew; var i := 0
	for k in ["kill", "lab", "cut", "kitchen", "cold", "ham", "pens"]:
		var lv: int = farm.hall(k); if lv == 0: continue
		var here := mini(left, D.HALLS[k].crew[lv - 1]); left -= here
		for q in _stations(k, lv).slice(0, here):
			var n := M.human(false, 700 + i * 13, "inspector" if q[0] == "inspect" and k == "kill" else "plant"); n.scale = Vector3.ONE * 1.18; add_child(n); i += 1; var up := 0.21 if k == "kill" and q[2] > 5.0 else 0.05
			n.position = Vector3(q[1], up, q[2]); n.rotation.y = q[3]; var c := {"node": n, "do": q[0], "hall": k, "seed": i * 1.7, "way": float(q[1]) * 0.5, "dir": 1.0}; crew.append(c)
			if q[0] == "cart": var o := Node3D.new(); o.position = Vector3(0, 0, 0.50); n.add_child(o); M.part(o, M.box(0.46, 0.04, 0.60), Vector3(0, 0.20, 0.05), Look.steel()); for y in 2: M.part(o, M.box(0.40, 0.26, 0.36), Vector3(0, 0.36 + y * 0.27, 0.05), Look.clean(Color("d9d2c2"))); for x in [-0.20, 0.20]: M.pipe(o, Vector3(x, 0.20, -0.24), Vector3(x, 0.78, -0.27), 0.012, Look.steel()); M.part(o, M.tube(0.06, 0.06, 0.03, 12), Vector3(x, 0.07, -0.15), M.mat(Color("1b1a1a")), Vector3(0, 0, PI / 2)); M.part(o, M.tube(0.06, 0.06, 0.03, 12), Vector3(x, 0.07, 0.28), M.mat(Color("1b1a1a")), Vector3(0, 0, PI / 2))
static func pose(n: Node3D, leg: Vector4, arm: Vector4, bend: Vector4) -> void:
	var hips: Node3D = n.get_node("Hips"); var skin: MeshInstance3D = hips.get_child(0); skin.set_instance_shader_parameter("leg", leg); skin.set_instance_shader_parameter("arm", arm); skin.set_instance_shader_parameter("bend", bend)
	var head: Node3D = hips.get_node("Head"); var b := Basis(Vector3.RIGHT, bend.z); var neck := Vector3(0, 0.64, 0) + b * Vector3(0, 0.40, 0); head.basis = Basis(Vector3.UP, bend.w) * b; head.position = neck + Basis(Vector3.UP, bend.w) * (b * Vector3(0, 0.105, 0.004))
func _work(c: Dictionary, dt: float, on: bool) -> void:
	var t: float = _t + c.seed; var leg := Vector4(-0.05, 0.05, 0.05, 0.05); var arm := Vector4(0.0, 0.0, 0.10, 0.10); var bend := Vector4(-0.2, -0.2, sin(t * 1.3) * 0.012, sin(t * 0.6) * 0.35)
	if on:
		match c.do:
			"cut": arm = Vector4(-0.75, -0.80 + sin(t * 6.5) * 0.22, 0.05, 0.02); bend = Vector4(-0.95, -0.85 + sin(t * 6.5 + 0.6) * 0.30, 0.20, sin(t * 0.5) * 0.10)
			"pack": var k := sin(t * 3.0); arm = Vector4(-0.80 + k * 0.10, -0.80 + k * 0.10, 0.10 + k * 0.18, 0.10 - k * 0.18); bend = Vector4(-0.70, -0.70, 0.18, k * 0.30)
			"stir": arm = Vector4(-0.95 + sin(t * 2.6) * 0.18, -0.95 + sin(t * 2.6) * 0.18, 0.06 + cos(t * 2.6) * 0.14, 0.06 - cos(t * 2.6) * 0.14); bend = Vector4(-0.55, -0.55, 0.22, 0.0)
			"inspect": arm = Vector4(-0.55, -1.35 + sin(t * 1.6) * 0.25, 0.05, 0.05); bend = Vector4(-1.05, -0.35 + sin(t * 1.6) * 0.15, 0.05, sin(t * 0.9) * 0.25)
			"wash": arm = Vector4(-1.0 + sin(t * 2.0) * 0.12, -1.0 + sin(t * 2.0) * 0.12, 0.0, 0.0); bend = Vector4(-0.45, -0.45, 0.08, sin(t * 2.0) * 0.2)
			"cart": arm = Vector4(-0.62, -0.62, 0.02, 0.02); bend = Vector4(-0.55, -0.55, 0.06, 0.0)
	if c.do == "cart":
		var l := 0.0; for i in ROUND.size(): l += ROUND[i].distance_to(ROUND[(i + 1) % ROUND.size()])
		if on: c.way += dt * 1.25 / l
		var left := fposmod(c.way, 1.0) * l; var i := 0
		while left > ROUND[i].distance_to(ROUND[(i + 1) % ROUND.size()]): left -= ROUND[i].distance_to(ROUND[(i + 1) % ROUND.size()]); i = (i + 1) % ROUND.size()
		var a: Vector2 = ROUND[i]; var b: Vector2 = ROUND[(i + 1) % ROUND.size()]; var d := (b - a).normalized(); var at := a + d * left; c.node.position = Vector3(at.x, 0.05, at.y); c.node.rotation.y = lerp_angle(c.node.rotation.y, atan2(d.x, d.y), minf(1.0, dt * 7.0))
		if on: for q in 2: var ph: float = t * 7.0 + q * PI; leg[q] = -sin(ph) * 0.45; leg[2 + q] = 0.12 + maxf(0.0, cos(ph)) * 0.8
	pose(c.node, leg, arm, bend)

# ---------------------------------------------------------------- pigs in the resting pens
func _spot() -> int:
	# The far end of an aisle first, so nobody has to push past a pig that is still coming in
	for c in range(COLS - 1, -1, -1): for r in ROWS.size(): if not spots.has(r * COLS + c): return r * COLS + c
	return -1
static func _spot_at(i: int) -> Vector2: return Vector2(39.18 + (i % COLS) * 0.66, ROWS[i / COLS])
func _way_in(i: int) -> Array: var p := _spot_at(i); var a: float = AISLE[i / COLS]; return [Vector2(38.45, 14.45), Vector2(38.45, a), Vector2(p.x, a), p]
func _way_out(i: int) -> Array: var p := _spot_at(i); var a: float = AISLE[i / COLS]; return [Vector2(p.x, a), Vector2(44.55, a), Vector2(44.55, 9.77), Vector2(DOOR.x, 9.77), DOOR, Vector2(DOOR.x, 8.7)]
func hooked(id: int) -> void: if beasts.has(id): beasts[id].out = true
func _show_beasts(dt: float) -> void:
	var here := {}; _gate_t -= dt
	for b in farm.s.plant.pens:
		here[b.id] = true; if beasts.has(b.id) or beasts.size() >= ROWS.size() * COLS: continue
		var i := _spot(); if i < 0 or (farm.s.t - b.at < 6.0 and (_gate_t > 0.0 or beasts.values().any(func(q): return q.path and absf(q.node.position.x - GATE.x) < 1.5 and absf(q.node.position.z - GATE.y) < 0.6))): continue
		var n := M.pig(b.breed); add_child(n); var o := {"node": n, "spot": i, "ph": b.id * 1.7, "out": false, "path": [], "size": 0.88 * pow(b.kg / 125.0, 0.36), "id": b.id, "gone": false, "back": false}; spots[i] = b.id; beasts[b.id] = o
		if farm.s.t - b.at < 6.0: n.position = Vector3(GATE.x - 0.5, 0.05, GATE.y); n.rotation.y = PI / 2; o.path = _way_in(i); _gate_t = 0.42
		else: var p := _spot_at(i); n.position = Vector3(p.x, 0.05, p.y); n.rotation.y = 0.0 if p.y > AISLE[i / COLS] else PI
		n.scale = Vector3.ONE * o.size
	for id in beasts.keys():
		var o: Dictionary = beasts[id]; var n: Node3D = o.node
		if not here.has(id) and not o.gone:
			o.gone = true
			if o.out: o.back = o.path.is_empty(); o.path = _way_out(o.spot) if o.back else o.path + _way_out(o.spot)
			else: spots.erase(o.spot); n.queue_free(); beasts.erase(id); continue       # taken away after a fever test
		var go := false; var at := Vector2(n.position.x, n.position.z)
		if o.path:
			var to: Vector2 = o.path[0] - at; var step := dt * 2.9
			# Keep a pig's length behind the one in front
			var free := true; var start: bool = o.back and to.length() > 0.85
			for q in beasts.values():
				if q.id == id or q.path.is_empty(): continue
				var there := Vector2(q.node.position.x, q.node.position.z); var f := there - at
				if start: if there.distance_to(o.path[0]) < 1.3: free = false; break
				if not start and f.length() < 1.45 and f.dot(to) > 0.0 and not (q.id > id and (q.path[0] - there).dot(-f) > 0.0): free = false; break
			o.wait = 0.0 if free else o.get("wait", 0.0) + dt; free = free or o.wait > 2.5
			if free:
				go = true; at += to.limit_length(step); if to.length() <= step: o.path.pop_front(); o.back = o.back and o.path.size() > 5
				var face := atan2(to.x, to.y) + (PI if o.back else 0.0); if to.length() > 0.02: n.rotation.y = lerp_angle(n.rotation.y, face, minf(1.0, dt * 8.0))
				n.position = Vector3(at.x, 0.05, at.y)
			if o.gone and o.path.size() < 5 and spots.get(o.spot, 0) == id: spots.erase(o.spot)
			if o.gone and o.path.is_empty(): n.queue_free(); beasts.erase(id); continue
		if go: o.ph += dt * 13.0
		var skin: MeshInstance3D = n.get_child(0).get_child(0); var leg := Vector4.ZERO; var knee := Vector4.ZERO
		if go: for i in 4: var a: float = o.ph + (0.0 if i in [0, 3] else PI); leg[i] = -sin(a) * 0.5; knee[i] = maxf(0.0, cos(a)) * 0.5 * (1.5 if i < 2 else -1.1)
		var t: float = _t + o.ph * 0.0 + id * 0.7; var look := Vector4(sin(t * 0.9) * 0.08, sin(t * 0.5) * 0.24 * (0.0 if go else 1.0), 1.0, maxf(0.0, sin(t * 0.8) - 0.93) * 9.0 * sin(t * 26.0)); var puff := sin(t * 2.0) * 0.010
		skin.set_instance_shader_parameter("leg", leg); skin.set_instance_shader_parameter("knee", knee); skin.set_instance_shader_parameter("head", look); skin.set_instance_shader_parameter("body", Vector4(1.0 + puff, 1.0 + puff, 1.0, sin(t * 3.0) * 0.35))

# ---------------------------------------------------------------- every frame
func live(dt: float, focus: Vector3, far: float) -> void:
	var f: Dictionary = farm.s.plant; _t += dt; var kind := "own" if f.own else "sale"
	if kind != _kind or land == null: _kind = kind; _make_land(); Scenery.plot(not f.own); for k in halls: halls[k][1].queue_free()
	if not f.own: halls = {}; visible = true; return
	for k in D.HALL_ORDER:
		var key := "%d %s %d" % [farm.hall(k), farm.s.tech.has("carver") if k == "cut" else "", f.label if k == "cold" else 0]
		if not halls.has(k) or halls[k][0] != key: if halls.has(k): halls[k][1].queue_free()
		if not halls.has(k) or halls[k][0] != key: var n := _make_hall(k, farm.hall(k)); add_child(n); halls[k] = [key, n]
	var who := "%d %s" % [f.crew, f.halls]; if who != _who: _who = who; _make_crew()
	visible = absf(focus.x - 53.6) < 26.0 + far * 1.25
	if not visible: return
	_show_beasts(dt)
	var power: bool = farm.s.cut.is_empty(); var on: bool = f.open and f.shut <= 0.0 and power and farm.staffing() > 0.0; var busy := {"kill": on and f.flow.get("pigs", 0.0) > 0.4 and (f.pens.size() > 0 or f.chill.size() > 0), "cut": on and f.chill.any(func(c): return not c.toll and farm.hall("cut") > 0), "kitchen": on and (f.raw.sausage.kg > 1.0 or f.raw.bacon.kg > 1.0 or not f.drying.is_empty()), "cold": on and farm.stored() > 20.0, "ham": on and farm.hams() > 0, "pens": on, "lab": on}
	for c in crew: _work(c, dt, busy[c.hall])
	for q in get_tree().get_nodes_in_group("plant_fan"): if power: q.rotation.z += dt * 8.0
	# Carcasses on the rail, trays on the belts
	if farm.hall("kill"):
		if busy.kill: _rail = fposmod(_rail + dt * 0.16, 1.0)
		var mm: MultiMesh = halls.kill[1].get_node("Rail").multimesh; var many := mini(5, ceili(f.flow.get("pigs", 0.0) / 3.0)) if on else 0; var two: bool = farm.hall("kill") > 1; mm.visible_instance_count = many * (2 if two else 1)
		for i in mm.visible_instance_count:
			var second := two and i >= many; var u := fposmod(_rail + float(i % many) / many, 1.0); var at := Vector3(lerpf(43.15, 47.9, u), RAIL - 0.03, 4.25)
			if second: var l := u * (3.45 + 2.65); at = Vector3(43.15 + l, RAIL - 0.03, 6.9) if l < 3.45 else Vector3(46.6, RAIL - 0.03, 6.9 - (l - 3.45))
			mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, PI / 2, sin(_t * 2.0 + i) * 0.03 if busy.kill else 0.0)), at))
	if farm.hall("cut"):
		if busy.cut: _belt = fposmod(_belt + dt * 0.055, 1.0)
		var a: MultiMesh = halls.cut[1].get_node("Trays").multimesh; var b: MultiMesh = halls.cut[1].get_node("Meat").multimesh; var full := a.instance_count if busy.cut or f.n.kg > 0.0 else 0; a.visible_instance_count = full; b.visible_instance_count = full
		if busy.cut or b.get_meta("still", 0) != full:
			b.set_meta("still", full); for i in full: var u := fposmod(_belt + (i % 13) / 13.0, 1.0); var at := Transform3D(Basis.IDENTITY, Vector3(55.75 + u * 6.5, 0.665, [5.5, 7.35, 3.75][i / 13])); a.set_instance_transform(i, at); b.set_instance_transform(i, at)
		for i in 2: var arm: Node3D = halls.cut[1].get_node_or_null("Arm%d" % i); if arm and busy.cut: arm.rotation = Vector3(sin(_t * 3.1 + i) * 0.16, sin(_t * 1.5 + i) * 0.5, 0)
	_look_t -= dt; if _look_t > 0.0: return
	_look_t = 0.4
	if farm.hall("chill"): halls.chill[1].get_node("Hang").multimesh.visible_instance_count = mini(49, f.chill.size())
	if farm.hall("cold"):
		var a: MultiMesh = halls.cold[1].get_node("Boxes").multimesh; var b: MultiMesh = halls.cold[1].get_node("Brand").multimesh; var size: float = farm.hall_size("cold"); var all := a.instance_count; var fresh := mini(all, ceili(farm.stored() / size * all)); var mine := mini(fresh, ceili(D.GOOD_ORDER.reduce(func(n, g): return n + f.stock[g].kg, 0.0) / size * all))
		a.visible_instance_count = fresh; b.visible_instance_count = mine; for i in all: var y := 0.0 if i >= mine else -3.0; var o := a.get_instance_transform(i); var want := b.get_instance_transform(i).origin.y + y; if absf(o.origin.y - want) > 0.01: o.origin.y = want; a.set_instance_transform(i, o)
	if farm.hall("kitchen"): var n: Node3D = halls.kitchen[1]; n.get_node("Sausages").multimesh.visible_instance_count = clampi(ceili(f.drying.reduce(func(k, d): return k + d.kg, 0.0) / 12.0), 0, 18); n.get_node("Steam").emitting = busy.kitchen
	if farm.hall("ham"):
		var mm: MultiMesh = halls.ham[1].get_node("Hams").multimesh; var size: float = farm.hall_size("ham"); mm.visible_instance_count = mini(72, ceili(farm.hams() / size * 72.0)); var i := 0
		for h in f.hams: var c: Color = Color("e0b9a4").lerp(Color("8a4a22"), clampf(farm.ham_days(h) / 900.0, 0.0, 1.0)); for q in ceili(h.n / size * 72.0): if i < 72: mm.set_instance_color(i, c); i += 1
	var closed: bool = f.shut > 0.0; land.get_node("Stop").visible = closed
	(land.get_node("Name") as Label3D).text = farm.brand(); (land.get_node("Stripe") as MeshInstance3D).material_override = Look.clean(Color(D.LABELS[f.label]))
	if f.check > 0.0 and _guest == null: _guest = M.human(false, 77, "inspector"); _guest.scale = Vector3.ONE * 1.18; add_child(_guest)
	if f.check <= 0.0 and _guest: _guest.queue_free(); _guest = null
func after(dt: float) -> void:
	if land == null or not farm.s.plant.own or not visible: return
	_bar = move_toward(_bar, 0.0 if farm.s.plant.shut > 0.0 else 1.0, dt * 1.2); for x in [D.DOCK_IN, D.DOCK_OUT]: land.get_node("Boom%d" % int(x)).rotation.z = -1.35 * smoothstep(0.0, 1.0, _bar)
	if _guest: var u: float = clampf(1.0 - farm.s.plant.check / 10.0, 0.0, 1.0) * 24.0; var z := 9.75; _guest.position = Vector3(minf(45.6 + u, 64.5), 0.05, z); _guest.rotation.y = PI / 2; var ph := u * 4.6; pose(_guest, Vector4(-sin(ph) * 0.45, sin(ph) * 0.45, 0.12 + maxf(0.0, cos(ph)) * 0.8, 0.12 + maxf(0.0, -cos(ph)) * 0.8), Vector4(-0.62, -0.62, -0.1, -0.1), Vector4(-1.05, -1.05, 0.06, sin(ph * 0.3) * 0.5))
