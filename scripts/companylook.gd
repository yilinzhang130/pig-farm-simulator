extends Node3D
## What the pig company looks like. One site at a time, far away from the farm in the same world, and a board with all eight regions.
## The tall buildings are cut open at the front like a model, and every floor stands a little further back, so you can see the pigs on all of them.
const RivalLook = preload("res://scripts/rivallook.gd")
const D = preload("res://scripts/data.gd")
const Web = preload("res://scripts/web.gd")
const Lang = preload("res://scripts/lang.gd")
static func T(s: String) -> String: return Lang.t(s)
const M = preload("res://scripts/models.gd")
const Look = preload("res://scripts/look.gd")
const Barn = preload("res://scripts/barnlook.gd")
const Scenery = preload("res://scripts/scenery.gd")
const Plant = preload("res://scripts/plantlook.gd")
const SITE := Vector3(0, 0, 400)
const MAP := Vector3(0, 0, 800)
const PW := 21.0                 # width of a building plot
const FRONT := 15.5              # where the ground floor ends
const BACK := 1.5
const STEP := 1.7                # every floor stands this much further back
const H := 2.05                  # from floor to floor
const W := 15.0                  # width of a tall building without its lift
const ROAD := 18.4               # the road inside the fence
const HEX := 4.5
var farm
var place := "farm"
var sid := 0
var inside := {}                 # the floor you stand on: {"unit", "floor"}
var base: Node3D                 # ground, fence, gate, offices
var units := {}                  # unit id -> {key, node, floors: [{mm, n, kg, key}], lift, crane}
var lorries := []
var crew := []
var board: Node3D
var tiles := {}
var riders := []
var _t := 0.0
var _slow := 0.0
var _key := ""
var _lorry_t := 2.0
signal noise(what: String, at: Vector3, loud: float)

func clear() -> void:
	for c in get_children(): remove_child(c); c.queue_free()
	base = null; board = null; units = {}; lorries = []; crew = []; tiles = {}; riders = []; _key = ""
static func label(n: Node3D, text: String, at: Vector3, size: float, c := Color("f4f5f2"), turn := Vector3.ZERO) -> Label3D:
	var l := Label3D.new(); l.text = text; l.font_size = 72; l.font = Barn.font; l.pixel_size = size; l.modulate = c; l.outline_size = 0; l.position = at; l.rotation = turn; l.shaded = false; l.double_sided = false; n.add_child(l); return l
static func fence(n: Node3D, a: Vector3, b: Vector3) -> void:
	var steel := Look.galv(); var d := b - a; var k := maxi(1, roundi(d.length() / 2.6))
	for i in k + 1: M.part(n, M.tube(0.030, 0.030, 1.35, 6), a + d * i / k + Vector3(0, 0.66, 0), steel)
	for y in [0.10, 0.70, 1.30]: M.pipe(n, a + Vector3(0, y, 0), b + Vector3(0, y, 0), 0.014, steel)
func stripe() -> Material: return Look.clean(Color(D.LABELS[farm.s.plant.label]))
static func front(i: int) -> float: return FRONT - i * STEP
static func plot_x(p: int) -> float: return p * PW + 0.6

# ---------------------------------------------------------------- where the player is looking
func go(to: String, id := 0) -> void:
	place = to; inside = {}
	if to == "site" and id != sid: sid = id; _drop_site()
	visible = to != "farm"
func _drop_site() -> void:
	for o in [base]: if o: o.queue_free()
	base = null; for k in units: units[k].node.queue_free()
	for q in lorries: q.node.queue_free()
	for q in crew: q.node.queue_free()
	units = {}; lorries = []; crew = []; _lorry_t = 1.0
func spot() -> Vector3: return MAP + Vector3(-1.0, 0, 3.4) if place == "map" else SITE + Vector3(_middle() - 3.0, 0, 7.0)
func _middle() -> float:
	var si = farm.site(sid); if si == null: return 20.0
	var most := 0; for u in si.units: most = maxi(most, u.plot)
	return clampf((most + 1) * PW / 2.0, 14.0, wide() / 2.0)
## How far the land of this site goes to the east. It grows when you buy the field next door.
func wide() -> float: var si = farm.site(sid); return PW * (farm.plots(si) if si else D.PLOTS)
## Everything that is drawn for a site, checked twice a second.
func live(dt: float) -> void:
	if place == "farm": return
	_t += dt; _slow -= dt
	if place == "map": _live_map(dt); return
	var si = farm.site(sid); if si == null: return
	if base == null: _make_base(si)
	var key := "%s %s %s %d" % [farm.s.co.hq, farm.s.plant.label, farm.s.co.name, farm.plots(si)]
	if key != _key and _key:
		base.queue_free(); base = null; _make_base(si)
		for q in lorries: q.node.queue_free()
		lorries = []
	_key = key
	if _slow <= 0.0:
		_slow = 0.4; var seen := {}
		for u in si.units:
			seen[u.id] = true; var k := "%d %s %d" % [u.floors.size(), u.build.get("what", ""), farm.s.plant.label]
			if not units.has(u.id) or units[u.id].key != k: if units.has(u.id): units[u.id].node.queue_free()
			if not units.has(u.id) or units[u.id].key != k: units[u.id] = _make_unit(si, u); units[u.id].key = k
			for i in units[u.id].floors.size(): if i < u.floors.size(): _stock(si, u, u.floors[i], units[u.id].floors[i], i)
		for k in units.keys(): if not seen.has(k): units[k].node.queue_free(); units.erase(k)
		for i in farm.plots(si): base.get_node("Plot%d" % i).visible = not si.units.any(func(u): return u.plot == i)
		_people(si)
	for id in units: _move_unit(si, units[id], dt); _slide(si, units[id], dt)
	_walk(dt); _drive(si, dt)

# ---------------------------------------------------------------- the land, the gate and the offices
func _make_base(si) -> void:
	base = Node3D.new(); base.position = SITE; add_child(base); var n := base; var wide := wide(); var steel := Look.galv(); var white := Look.clean(Color("eceeec")); var glass := M.mat(Color("27343a"), 0.12); var band := stripe()
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(420, 300); g.mesh = pm; g.position = Vector3(42, -0.06, 10); g.material_override = Scenery._ground(); g.set_meta("fan", true); n.add_child(g)
	M.part(n, M.box(wide + 20.0, 0.06, 21.6), Vector3(wide / 2.0 - 8.0, -0.03, 10.4), Look.concrete(Color("e6ebef"), 0.05))
	var lane := Scenery._lane(); lane.set_shader_parameter("at", Vector2(SITE.z + 24.8, 1.55)); var road := M.part(n, M.box(420, 0.05, 3.4), Vector3(42, -0.02, 24.8), lane); road.set_meta("fan", true)
	for z in [23.0, 26.6]: M.part(n, M.box(420, 0.07, 0.16), Vector3(42, 0.0, z), Look.surf("concrete", Color("c4c0b6"), {"per": 2.0, "keep": 0.0, "grime": 0.5}))
	M.part(n, M.box(wide + 20.0, 0.062, 3.4), Vector3(wide / 2.0 - 8.0, -0.028, ROAD), Look.concrete(Color("8f979d"), 0.08))
	for x in [-6.0, wide + 0.2]: M.part(n, M.box(4.2, 0.064, 5.2), Vector3(x, -0.028, 21.8), Look.concrete(Color("8f979d"), 0.08))
	var x0 := -17.8; var x1 := wide + 2.6
	fence(n, Vector3(x0, 0, 21.0), Vector3(x0, 0, -0.4)); fence(n, Vector3(x0, 0, -0.4), Vector3(x1, 0, -0.4)); fence(n, Vector3(x1, 0, -0.4), Vector3(x1, 0, 21.0)); fence(n, Vector3(x0, 0, 21.0), Vector3(-8.4, 0, 21.0)); fence(n, Vector3(-3.6, 0, 21.0), Vector3(wide - 2.2, 0, 21.0))
	# Marked-out plots
	for i in farm.plots(si):
		var o := Node3D.new(); o.name = "Plot%d" % i; n.add_child(o); var yellow := Look.clean(Color("c79a2e")); var a := plot_x(i); var b := a + PW - 2.2; var mid := (a + b) / 2.0
		for q in [[Vector3(mid, 0.012, BACK), b - a, 0.12], [Vector3(mid, 0.012, FRONT), b - a, 0.12], [Vector3(a, 0.012, 8.5), 0.12, FRONT - BACK], [Vector3(b, 0.012, 8.5), 0.12, FRONT - BACK]]: M.part(o, M.box(q[1], 0.02, q[2]), q[0], yellow)
		Barn._merge(o); label(o, T("Empty plot"), Vector3(mid, 0.03, 8.3), 0.018, Color("6c6a63"), Vector3(-PI / 2, 0, 0))
	# The way in: a gatehouse with showers, and a house where the team lives
	M.part(n, M.box(3.4, 1.9, 3.0), Vector3(-1.2 - 0.6, 0.95, 19.9 - 3.6), white); M.part(n, M.box(3.42, 0.22, 3.02), Vector3(-1.8, 1.55, 16.3), band); M.part(n, M.box(3.7, 0.10, 3.3), Vector3(-1.8, 1.94, 16.3), steel); M.part(n, M.box(0.7, 1.35, 0.04), Vector3(-2.6, 0.68, 17.82), glass); M.part(n, M.box(1.1, 0.6, 0.04), Vector3(-1.2, 1.05, 17.82), glass)
	label(n, T("Shower in, shower out"), Vector3(-1.8, 1.55, 17.83), 0.0027)
	for f in 3:
		var y := f * 1.5; M.part(n, M.box(8.4, 1.5, 5.0), Vector3(-12.6, y + 0.75, 4.2), white); M.part(n, M.box(8.6, 0.10, 5.2), Vector3(-12.6, y + 1.5, 4.2), steel)
		for i in 7: M.part(n, M.box(0.72, 0.78, 0.06), Vector3(-16.2 + i * 1.2, y + 0.80, 6.70), glass)
	M.part(n, M.box(8.42, 0.18, 5.02), Vector3(-12.6, 4.36, 4.2), band); label(n, T("Team house and canteen"), Vector3(-12.6, 4.36, 6.73), 0.0050)
	for i in 5: M.part(n, M.box(1.5, 0.05, 0.8), Vector3(-15.8 + i * 1.7, 4.66, 4.2), M.mat(Color("1d2a3c"), 0.2), Vector3(0.35, 0, 0))
	if si.reg == "zj" or farm.s.co.sites.find(si) == 0: _head_office(n)
	# The name of the company at the gate
	for x in [-16.6, -10.4]: M.part(n, M.box(0.18, 2.3, 0.18), Vector3(x, 1.15, 20.6), steel)
	M.part(n, M.box(6.6, 1.15, 0.14), Vector3(-13.5, 1.75, 20.6), white); M.part(n, M.box(6.6, 0.18, 0.15), Vector3(-13.5, 1.20, 20.6), band)
	# Trees and hedges along the fence
	var bush := Look.surf("grass", Color(0.62, 0.80, 0.58), {"per": 0.8, "bump": 2.0, "grime": 0.0}); for i in int((wide - 1.6) / 2.06): M.part(n, M.ball(0.42), Vector3(-2.6 + i * 2.06, 0.18, 21.7), bush, Vector3.ZERO, Vector3(1.5, 0.95, 0.9))
	Barn._merge(n); label(n, farm.s.co.name, Vector3(-13.5, 1.84, 20.68), minf(0.0115, 6.0 / (maxi(8, farm.s.co.name.length()) * 40.0)), Color("2a2f33")); label(n, T("%s site") % D.REGIONS[si.reg].name, Vector3(-13.5, 1.44, 20.68), 0.0042, Color("5a6066"))
	_trees(n)
func _trees(n: Node3D) -> void:
	var w := wide(); var r := RandomNumberGenerator.new(); r.seed = sid * 31 + 5; var bark := Look.surf("bark", Color.WHITE, {"per": 1.1, "bump": 1.2}); var list := []; var wood := Node3D.new(); n.add_child(wood); var gm := Scenery._blades("", "grass"); var clear := func(p: Vector3) -> bool: return p.x > -18.2 and p.x < w + 3.2 and p.z > -0.8 and p.z < 21.6 or p.z > 22.6 and p.z < 27.0 or p.z > 21.0 and p.z < 23.0 and (p.x > -8.6 and p.x < -3.4 or p.x > w - 2.2 and p.x < w + 2.8) or p.z > 28.0 and p.z < 40.0 and p.x > 2.0 and p.x < 84.0
	Scenery._scatter(wood, Scenery._tuft(13, 0.17, 0.11, 1), gm, int(5200 * (w + 56.0) / 140.0), r, clear, Rect2(-34, -14, w + 56.0, 60), 0.8, 1.7)
	for i in 34:
		var at := Vector3(r.randf_range(-40, w + 34.0), 0, r.randf_range(-17, -4)) if i < 22 else Vector3(r.randf_range(-44, w + 38.0), 0, r.randf_range(42, 52)) if i < 28 else Vector3([-24.0, w + 10.0][i % 2] + r.randf_range(-4, 4), 0, r.randf_range(0, 20)); var s := r.randf_range(1.2, 2.0)
		M.part(wood, M.tube(0.11 * s, 0.19 * s, 1.9 * s, 9), at + Vector3(0, 0.9 * s, 0), bark); var mid := at + Vector3(0, 2.6, 0) * s
		for j in 70: var q := Vector3(r.randfn(0.0, 0.62), r.randfn(0.0, 0.52), r.randfn(0.0, 0.62)) * s; var b := Basis.from_euler(Vector3(r.randf_range(-1.5, 0.1), r.randf() * TAU, r.randf() * TAU)); var d := q / (1.3 * s); list.append([Transform3D(b.scaled(Vector3.ONE * r.randf_range(0.65, 1.05) * s), mid + q), Color(d.x, d.y, d.z, r.randf())])
	Barn._merge(wood); Scenery._sprays(wood, list, Scenery._leaf[0])
func _head_office(n: Node3D) -> void:
	var lv: int = farm.s.co.hq; var high: int = [2, 4, 8][lv - 1]; var c := Vector3(-13.0, 0, 13.0); var w: float = [5.5, 7.0, 7.6][lv - 1]; var d: float = [3.6, 4.4, 5.0][lv - 1]; var glass := M.mat(Color("3a5566"), 0.10); var white := Look.clean(Color("f0f1ee")); var steel := Look.galv()
	for f in high: M.part(n, M.box(w, 1.28, d), c + Vector3(0, f * 1.5 + 0.70, 0), glass); M.part(n, M.box(w + 0.16, 0.24, d + 0.16), c + Vector3(0, f * 1.5 + 1.42, 0), white)
	for f in high: for i in int(w / 0.9) + 1: M.part(n, M.box(0.05, 1.28, 0.05), c + Vector3(-w / 2.0 + i * w / int(w / 0.9), f * 1.5 + 0.70, d / 2.0 + 0.01), steel)
	M.part(n, M.box(w + 0.18, 0.20, d + 0.18), c + Vector3(0, high * 1.5 - 0.08, 0), stripe()); M.part(n, M.box(1.3, 1.2, 0.08), c + Vector3(0, 0.62, d / 2.0 + 0.03), M.mat(Color("d8e4e8"), 0.1)); label(n, T("Head office"), c + Vector3(0, 1.42, d / 2.0 + 0.10), 0.0046, Color("3a4046"))

# ---------------------------------------------------------------- buildings
func _make_unit(si, u) -> Dictionary:
	var n := Node3D.new(); add_child(n); var out := {"node": n, "floors": [], "kind": u.kind, "u": u, "lift": null, "crane": null, "fans": []}; n.position = SITE + (Vector3(plot_x(u.plot), 0, 0) if u.plot >= 0 else Vector3(4.0 + units_before(si, u) * PW, 0, 29.0))
	match u.kind:
		"tower": _tower(n, u, out)
		"barns": _barns(n, u, out)
		"mill": _mill(n, u)
		"abattoir": _meat(n, u, out)
		"farmers": _farmers(n, u, out)
	if u.build: _site_work(n, u, out)
	return out
func units_before(si, u) -> int: return farm.units_of(si, u.kind).find(u)
static func _shade(n: Node3D, x: float, y: float, z: float, power := 1.4, reach := 8.0) -> void:
	var l := OmniLight3D.new(); l.position = Vector3(x, y, z); l.omni_range = reach; l.light_energy = power; l.light_color = Color("fff2dc"); l.shadow_enabled = false; l.light_specular = 0.1; l.distance_fade_enabled = true; l.distance_fade_begin = 120.0; n.add_child(l)
func _tower(n: Node3D, u, out: Dictionary) -> void:
	var many: int = u.floors.size(); var levels: int = maxi(1, many); var steel := Look.galv(); var panel := Look.clean(Color("e9ecea"), {"ribs": Vector3(16, 0, 16)}); var slab := Look.concrete(Color("c6c4bd"), 0.12); var white := Look.clean(Color("eceeec")); var band := stripe(); var slats := Look.surf("concrete", Color("b4b1a9"), {"per": 2.6, "keep": 0.0, "cover": 0.0, "ribs": Vector3(42, 0, 0)}); var walk := Look.clean(Color("aebcb9"), {"keep": 0.0, "cover": 0.0, "grime": 0.0}); var dark := M.mat(Color("22272a"), 0.7); var lit := M.mat(Color("f4f1e2"), 0.4, 1.2); var x0 := 2.4; var x1 := x0 + W; var top := levels * H
	for i in levels:
		var y := i * H; var zf := front(i); var deep := zf - BACK; var c := x0 + W / 2.0
		M.part(n, M.box(W + 0.2, 0.20, deep), Vector3(c, y - 0.04, (zf + BACK) / 2.0), slab); M.part(n, M.box(W + 0.24, 0.34, 0.10), Vector3(c, y - 0.05, zf + 0.02), white); M.part(n, M.box(W + 0.25, 0.09, 0.11), Vector3(c, y - 0.17, zf + 0.02), band)
		if many == 0: break
		M.part(n, M.box(W, 0.03, 3.6), Vector3(c, y + 0.07, zf - 2.9), slats); M.part(n, M.box(W, 0.034, 1.0), Vector3(c, y + 0.07, zf - 0.55), walk); M.part(n, M.box(W, 0.03, deep - 4.8), Vector3(c, y + 0.066, (zf - 4.7 + BACK) / 2.0), walk)
		M.part(n, M.box(W, H - 0.2, 0.12), Vector3(c, y + H / 2.0, BACK + 0.06), panel); M.part(n, M.box(W, H - 0.24, 0.08), Vector3(c, y + H / 2.0 - 0.02, zf - 4.75), panel)
		for x in [x0 + 0.05, x1 - 0.05]: M.part(n, M.box(0.12, H - 0.2, deep - STEP), Vector3(x, y + H / 2.0, (BACK + zf - STEP) / 2.0), panel); M.part(n, M.box(0.12, 0.62, STEP), Vector3(x, y + 0.36, zf - STEP / 2.0), panel); M.part(n, M.box(0.14, 0.12, deep - STEP), Vector3(x, y + H - 0.34, (BACK + zf - STEP) / 2.0), band)
		for k in 7: M.part(n, M.box(0.16, H - 0.14, 0.16), Vector3(x0 + 0.1 + k * (W - 0.2) / 6.0, y + H / 2.0, zf - STEP - 0.10), white)
		# The rail along the walkway, the pens, a feeder between every two pens, and drinkers
		for yy in [0.34, 0.66]: M.pipe(n, Vector3(x0, y + yy + 0.08, zf - 0.06), Vector3(x1, y + yy + 0.08, zf - 0.06), 0.020, steel)
		for k in 16: M.pipe(n, Vector3(x0 + k, y + 0.06, zf - 0.06), Vector3(x0 + k, y + 0.76, zf - 0.06), 0.016, steel)
		for yy in [0.22, 0.42, 0.62]: M.pipe(n, Vector3(x0, y + yy + 0.06, zf - 1.10), Vector3(x1, y + yy + 0.06, zf - 1.10), 0.017, steel)
		for k in 7: for yy in [0.22, 0.42, 0.62]: M.pipe(n, Vector3(x0 + k * W / 6.0, y + yy + 0.06, zf - 1.10), Vector3(x0 + k * W / 6.0, y + yy + 0.06, zf - 4.70), 0.017, steel)
		for k in 7: M.pipe(n, Vector3(x0 + k * W / 6.0, y + 0.06, zf - 1.10), Vector3(x0 + k * W / 6.0, y + 0.74, zf - 1.10), 0.026, steel)
		for k in 3: var fx := x0 + (k * 2 + 1) * W / 6.0; M.part(n, M.box(0.50, 0.46, 0.34), Vector3(fx, y + 0.30, zf - 4.45), Look.clean(Color("c9d2d3"))); M.pipe(n, Vector3(fx, y + 0.5, zf - 4.45), Vector3(fx, y + H - 0.4, zf - 4.45), 0.035, steel)
		M.pipe(n, Vector3(x0 - 1.0, y + H - 0.40, zf - 4.45), Vector3(x1, y + H - 0.40, zf - 4.45), 0.06, Look.clean(Color("d59a2a")))
		for k in 3: M.part(n, M.box(3.6, 0.04, 0.10), Vector3(x0 + 2.5 + k * 5.0, y + H - 0.22, zf - 2.6), lit)
		for k in 3: M.part(n, M.box(0.9, 0.9, 0.05), Vector3(x0 + 2.5 + k * 5.0, y + 1.25, zf - 4.69), dark)
		_shade(n, c - 3.8, y + 1.55, zf - 2.1); _shade(n, c + 3.8, y + 1.55, zf - 2.1); label(n, T("Floor %d") % (i + 1), Vector3(x0 + 0.95, y - 0.02, zf + 0.075), 0.0033, Color("33393d"))
		if u.floors[i].use == "mums": M.part(n, M.box(2.2, 0.30, 0.03), Vector3(c, y - 0.05, zf + 0.08), Look.clean(Color("a3475a"))); label(n, T("Mothers"), Vector3(c, y - 0.05, zf + 0.10), 0.0032)
		out.floors.append(_herd(n, Vector3(x0, y + 0.085, zf - 4.2), 6, W / 6.0, 3.0, u.id * 10 + i))
	if many == 0: return
	# The roof: air washers, ducts, a water tank and the name of the company
	var zt := front(many); var ct := x0 + W / 2.0; M.part(n, M.box(W + 0.3, 0.24, zt - BACK + 0.1), Vector3(ct, top - 0.03, (zt + BACK) / 2.0), slab); M.part(n, M.box(W + 0.34, 0.42, 0.12), Vector3(ct, top + 0.10, zt + 0.08), white); M.part(n, M.box(W + 0.35, 0.12, 0.13), Vector3(ct, top - 0.02, zt + 0.08), band)
	for k in 4:
		var at := Vector3(x0 + 2.0 + k * 3.6, top + 0.62, BACK + 1.7); M.part(n, M.box(2.5, 1.1, 2.2), at, Look.clean(Color("9fb4bd"), {"ribs": Vector3(0, 20, 0)})); M.part(n, M.tube(0.72, 0.72, 0.16, 26), at + Vector3(0, 0.62, 0), dark); var f := MeshInstance3D.new(); f.mesh = Barn._blades(); f.scale = Vector3.ONE * 1.75; f.position = at + Vector3(0, 0.71, 0); f.rotation = Vector3(-PI / 2, 0, 0); f.material_override = Look.steel(Color("c3cacb")); f.set_meta("fan", true); n.add_child(f); out.fans.append(f)
	# Feed silos, with a pipe to every floor
	for k in 2:
		var s := Vector3(0.75, 0, 9.0 + k * 2.5); M.part(n, M.tube(0.95, 0.95, 3.4, 26), s + Vector3(0, 3.0, 0), Look.clean(Color("e3e7e6"), {"ribs": Vector3(0, 9, 0)})); M.part(n, M.tube(0.20, 0.95, 0.9, 26), s + Vector3(0, 0.86, 0), Look.clean(Color("d5dad9"))); M.part(n, M.tube(0.95, 0.10, 0.5, 26), s + Vector3(0, 4.94, 0), Look.clean(Color("d5dad9")))
		for a in 4: M.pipe(n, s + Vector3(cos(a * PI / 2 + 0.78) * 0.85, 0, sin(a * PI / 2 + 0.78) * 0.85), s + Vector3(cos(a * PI / 2 + 0.78) * 0.85, 1.5, sin(a * PI / 2 + 0.78) * 0.85), 0.05, steel)
	M.pipe(n, Vector3(1.4, 0.5, 9.0), Vector3(1.4, top - 0.4, 6.0), 0.07, Look.clean(Color("d59a2a")))
	_lift(n, u, out, x1 + 0.1, top)
	Barn._merge(n)
## The lift that brings pigs up and down, and the ramp in front of it.
func _lift(n: Node3D, _u, out: Dictionary, x: float, top: float) -> void:
	var steel := Look.galv(); var w := 2.3; var z0 := 3.6; var z1 := 6.9; var c := x + w / 2.0; var glass := StandardMaterial3D.new(); glass.albedo_color = Color(0.70, 0.82, 0.86, 0.16); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glass.roughness = 0.08; glass.metallic = 0.2
	var high := top + 1.4; for xx in [x, x + w]: for z in [z0, z1]: M.part(n, M.box(0.14, high, 0.14), Vector3(xx, high / 2.0, z), steel)
	M.part(n, M.box(w, high, 0.10), Vector3(c, high / 2.0, z0), Look.clean(Color("d9dedd"), {"ribs": Vector3(12, 0, 0)})); M.part(n, M.box(w + 0.3, 0.7, z1 - z0 + 0.3), Vector3(c, high + 0.2, (z0 + z1) / 2.0), stripe())
	for i in int(top / H) + 1: M.part(n, M.box(w, 0.10, 0.10), Vector3(c, i * H, z1), steel); M.part(n, M.box(0.10, 0.10, z1 - z0), Vector3(x + w, i * H, (z0 + z1) / 2.0), steel)
	var pane := M.part(n, M.box(w, high, 0.02), Vector3(c, high / 2.0, z1 + 0.04), glass); pane.set_meta("fan", true); pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for xx in [x + 0.15, x + w - 0.15]: for y in [0.25, 0.5, 0.75]: M.pipe(n, Vector3(xx, y, z1 + 0.1), Vector3(xx, y, 16.2), 0.018, steel)
	for xx in [x + 0.15, x + w - 0.15]: for k in 6: M.pipe(n, Vector3(xx, 0, 7.2 + k * 1.8), Vector3(xx, 0.78, 7.2 + k * 1.8), 0.020, steel)
	M.part(n, M.box(w - 0.4, 0.04, 9.0), Vector3(c, 0.02, 11.7), Look.surf("concrete", Color("b4b1a9"), {"per": 2.6, "keep": 0.0, "cover": 0.0, "ribs": Vector3(0, 0, 30)}))
	var cab := Node3D.new(); cab.name = "Lift"; cab.position = Vector3(c, 0.1, (z0 + z1) / 2.0); n.add_child(cab); var floor_ := M.part(cab, M.box(w - 0.25, 0.10, z1 - z0 - 0.25), Vector3.ZERO, Look.steel()); floor_.set_meta("fan", true)
	for y in [0.3, 0.6, 0.9]: for z in [-1.45, 1.45]: M.pipe(cab, Vector3(-0.98, y, z), Vector3(0.98, y, z), 0.022, Look.clean(Color("d59a2a")))
	for xx in [-0.98, 0.98]: for z in [-1.45, 1.45]: M.pipe(cab, Vector3(xx, 0, z), Vector3(xx, 1.6, z), 0.030, Look.clean(Color("d59a2a")))
	M.part(cab, M.box(w - 0.25, 0.08, z1 - z0 - 0.25), Vector3(0, 1.62, 0), Look.steel()); var h := _herd(cab, Vector3(-1.0, 0.06, -1.35), 1, 2.0, 2.7, 77); h.lift = true; out.lift = {"node": cab, "herd": h, "y": 0.0, "to": 0.0, "wait": 0.0, "full": false}
func _barns(n: Node3D, u, out: Dictionary) -> void:
	var steel := Look.galv(); var panel := Look.clean(Color("eceeec"), {"ribs": Vector3(24, 0, 24)}); var band := stripe(); var slats := Look.surf("concrete", Color("b4b1a9"), {"per": 2.6, "keep": 0.0, "cover": 0.0, "ribs": Vector3(0, 0, 42)}); var lit := M.mat(Color("f4f1e2"), 0.4, 1.1); var w := 8.6
	for i in 2:
		var x := 0.6 + i * 9.9; var c := x + w / 2.0; var d := FRONT - BACK; var z := (FRONT + BACK) / 2.0; M.part(n, M.box(w + 0.2, 0.10, d + 0.2), Vector3(c, 0.0, z), Look.concrete(Color("bdbab3"))); M.part(n, M.box(w - 0.1, 0.05, d - 0.1), Vector3(c, 0.04, z), slats); M.part(n, M.box(1.0, 0.055, d - 0.1), Vector3(c, 0.042, z), Look.clean(Color("aebcb9"), {"keep": 0.0, "cover": 0.0, "grime": 0.0}))
		M.part(n, M.box(w, 2.3, 0.12), Vector3(c, 1.15, BACK), panel); M.part(n, M.box(w, 0.75, 0.12), Vector3(c, 0.38, FRONT), panel); M.part(n, M.box(w, 0.12, 0.14), Vector3(c, 0.64, FRONT), band); M.part(n, M.box(w, 0.16, 0.14), Vector3(c, 2.12, BACK), band)
		for xx in [x, x + w]: M.part(n, M.box(0.12, 0.95, d), Vector3(xx, 0.48, z), panel); M.part(n, M.box(0.14, 0.12, d), Vector3(xx, 0.84, z), band)
		for k in 5: var zz := BACK + k * d / 4.0; M.pipe(n, Vector3(x, 1.9, zz), Vector3(c, 2.9, zz), 0.045, steel); M.pipe(n, Vector3(c, 2.9, zz), Vector3(x + w, 1.9, zz), 0.045, steel); for xx in [x, x + w]: M.pipe(n, Vector3(xx, 0, zz), Vector3(xx, 1.9, zz), 0.045, steel)
		for xx in [x, c, x + w]: M.pipe(n, Vector3(xx, 2.9 if xx == c else 1.9, BACK), Vector3(xx, 2.9 if xx == c else 1.9, FRONT), 0.030, steel)
		for side in [-1, 1]:
			for y in [0.28, 0.54]: M.pipe(n, Vector3(c + side * 0.6, y, BACK), Vector3(c + side * 0.6, y, FRONT), 0.017, steel)
			for k in range(1, 5): for y in [0.28, 0.54]: M.pipe(n, Vector3(c + side * 0.6, y, BACK + k * d / 5.0), Vector3(c + side * w / 2.0, y, BACK + k * d / 5.0), 0.017, steel)
		for k in 3: M.part(n, M.box(0.08, 0.03, 2.6), Vector3(c, 2.6, 4.0 + k * 4.3), lit)
		label(n, T("Barn %d") % (i + 1), Vector3(c, 1.5, BACK + 0.08), 0.0062, Color("4a5056")); M.part(n, M.tube(0.9, 0.9, 3.0, 24), Vector3(x + w + 0.05 - (0.0 if i == 0 else w + 0.75), 2.4, 1.0 - 0.1), Look.clean(Color("e3e7e6"), {"ribs": Vector3(0, 9, 0)}))
		if i < u.floors.size(): var a := _herd(n, Vector3(x + 0.15, 0.075, BACK + 0.2), 5, 3.55, d / 5.0, u.id * 10 + i, true, w); out.floors.append(a)
	Barn._merge(n)
func _mill(n: Node3D, _u) -> void:
	var steel := Look.galv(); var white := Look.clean(Color("e9ecea"), {"ribs": Vector3(14, 0, 14)}); var band := stripe(); var tin := Look.clean(Color("d9dedd"), {"ribs": Vector3(0, 8, 0)}); var dark := M.mat(Color("27343a"), 0.15)
	M.part(n, M.box(6.0, 9.4, 5.6), Vector3(4.6, 4.7, 5.0), white); M.part(n, M.box(6.05, 0.5, 5.65), Vector3(4.6, 8.6, 5.0), band); M.part(n, M.box(6.3, 0.16, 5.9), Vector3(4.6, 9.45, 5.0), steel); M.part(n, M.box(2.2, 2.0, 2.0), Vector3(4.6, 10.5, 4.4), white); for y in 3: M.part(n, M.box(3.6, 0.9, 0.06), Vector3(4.6, 2.6 + y * 2.2, 7.84), dark)
	for i in 4:
		var at := Vector3(10.2 + (i % 2) * 3.7, 0, 3.8 + (i / 2) * 3.9); M.part(n, M.tube(1.65, 1.65, 6.6, 34), at + Vector3(0, 3.3, 0), tin); M.part(n, M.tube(1.70, 0.25, 1.1, 34), at + Vector3(0, 7.15, 0), Look.clean(Color("c5cccc"))); M.pipe(n, at + Vector3(0, 7.7, 0), Vector3(at.x, 8.6, 5.7), 0.10, steel)
	M.pipe(n, Vector3(7.4, 8.9, 5.7), Vector3(14.6, 8.6, 5.7), 0.20, steel); M.pipe(n, Vector3(4.6, 0.4, 11.2), Vector3(4.6, 7.0, 7.8), 0.16, steel); M.part(n, M.box(6.0, 0.14, 4.2), Vector3(4.6, 3.1, 11.4), steel); for x in [1.8, 7.4]: M.part(n, M.box(0.16, 3.1, 0.16), Vector3(x, 1.55, 13.2), steel)
	for i in 14: M.part(n, M.sack(), Vector3(12.0 + (i % 5) * 0.72, 0.12 + (i / 5) * 0.26, 11.2 + (i % 2) * 0.3), Look.surf("cloth", Color("b89f74"), {"per": 0.5}), Vector3(0, i * 0.2, 0), Vector3.ONE * 1.6)
	M.part(n, M.box(4.4, 0.10, 1.8), Vector3(13.4, 0.05, 11.4), Look.wood()); Barn._merge(n); label(n, T("Feed mill"), Vector3(4.6, 8.6, 7.84), 0.0060)
func _meat(n: Node3D, _u, out: Dictionary) -> void:
	var steel := Look.galv(); var white := Look.clean(Color("f0f2ef"), {"ribs": Vector3(10, 0, 10)}); var band := stripe(); var dark := M.mat(Color("27343a"), 0.15); M.part(n, M.box(17.6, 3.6, 11.0), Vector3(9.4, 1.8, 7.2), white); M.part(n, M.box(17.66, 0.55, 11.06), Vector3(9.4, 3.1, 7.2), band); M.part(n, M.box(17.9, 0.14, 11.3), Vector3(9.4, 3.66, 7.2), steel)
	M.part(n, M.box(6.0, 2.4, 6.0), Vector3(13.8, 4.8, 5.4), white); M.part(n, M.box(6.2, 0.12, 6.2), Vector3(13.8, 6.05, 5.4), steel)
	for i in 4: M.part(n, M.box(2.0, 2.2, 0.10), Vector3(3.0 + i * 3.0, 1.35, 12.74), Look.clean(Color("c3cbc9"), {"ribs": Vector3(0, 12, 0)})); M.part(n, M.box(2.4, 0.16, 0.6), Vector3(3.0 + i * 3.0, 2.62, 13.0), band); M.part(n, M.box(2.2, 0.55, 0.5), Vector3(3.0 + i * 3.0, 0.27, 13.0), Look.concrete(Color("a9a9a5"), 0.3))
	for i in 3: M.part(n, M.box(1.1, 1.2, 0.06), Vector3(14.6 + i * 1.4, 1.5, 12.74), dark)
	for k in 5: var at := Vector3(2.4 + k * 2.0, 4.25, 4.6); M.part(n, M.box(1.5, 1.0, 1.8), at, Look.clean(Color("9fb4bd"), {"ribs": Vector3(0, 20, 0)})); var f := MeshInstance3D.new(); f.mesh = Barn._blades(); f.scale = Vector3.ONE * 1.1; f.position = at + Vector3(0, 0.54, 0); f.rotation = Vector3(-PI / 2, 0, 0); f.material_override = Look.steel(Color("5a6468")); f.set_meta("fan", true); n.add_child(f); out.fans.append(f)
	Barn._merge(n); label(n, T("%s meat") % farm.brand(), Vector3(7.4, 3.1, 12.76), 0.0066)
func _farmers(n: Node3D, u, out: Dictionary) -> void:
	var oak := Look.wood(Color("a8957f")); var house := Node3D.new(); house.position = Vector3(3.2, 0, 7.0); n.add_child(house); Scenery._cottage(house, 4.4, 3.2, 1.7, 1.1, Color("b7a58c"), true)
	M.part(n, M.box(7.4, 0.07, 3.4), Vector3(11.2, 0.0, 3.2), Look.concrete(Color("bdbab3"))); M.part(n, M.box(7.2, 0.05, 3.2), Vector3(11.2, 0.03, 3.2), Look.surf("soil", Color("a8a29a"), {"per": 1.6, "keep": 0.0}))
	for z in [1.5, 4.9]: for y in [0.25, 0.5, 0.75]: M.part(n, M.box(7.4, 0.09, 0.04), Vector3(11.2, y, z), oak)
	for x in [7.5, 11.2, 14.9]: for y in [0.25, 0.5, 0.75]: M.part(n, M.box(0.04, 0.09, 3.4), Vector3(x, y, 3.2), oak)
	for x in [7.5, 9.35, 11.2, 13.05, 14.9]: for z in [1.5, 4.9]: M.part(n, M.tube(0.06, 0.06, 0.95, 8), Vector3(x, 0.45, z), oak)
	Barn._merge(n); if u.floors: out.floors.append(_herd(n, Vector3(7.7, 0.07, 1.7), 2, 3.6, 3.0, u.id * 10))
## The builders: scaffolding, a crane, and what will stand here.
func _site_work(n: Node3D, u, out: Dictionary) -> void:
	var o := Node3D.new(); n.add_child(o); var yellow := Look.clean(Color("d59a2a")); var steel := Look.galv(); var y0: float = u.floors.size() * H; var plank := Look.wood(Color("b59f80")); var zf := front(u.floors.size()) if u.kind == "tower" else FRONT; var x0 := 2.4 if u.kind == "tower" else 1.0
	if u.kind == "farmers": return
	for k in 6: for z in [BACK + 0.3, zf - 0.3]: M.pipe(o, Vector3(x0 + k * 3.0, y0, z), Vector3(x0 + k * 3.0, y0 + 2.4, z), 0.05, steel)
	for z in [BACK + 0.3, zf - 0.3]: for y in [1.1, 2.3]: M.pipe(o, Vector3(x0, y0 + y, z), Vector3(x0 + 15.0, y0 + y, z), 0.04, steel); if y > 2.0: M.part(o, M.box(15.0, 0.05, 0.6), Vector3(x0 + 7.5, y0 + 1.16, z), plank)
	for k in 5: M.part(o, M.box(0.5, 0.22, 3.0), Vector3(x0 + 1.6 + k * 0.6, y0 + 0.2, (BACK + zf) / 2.0), Look.concrete(Color("a9a9a5")))
	Barn._merge(o); var c := Node3D.new(); c.position = Vector3(18.6 if u.kind == "tower" else 17.6, 0, 1.0); n.add_child(c); var high := y0 + 7.0
	for q in [Vector3(-0.35, 0, -0.35), Vector3(0.35, 0, -0.35), Vector3(-0.35, 0, 0.35), Vector3(0.35, 0, 0.35)]: M.pipe(c, q, q + Vector3(0, high, 0), 0.055, yellow)
	for k in int(high / 0.9): var y := k * 0.9; var s := 1.0 if k % 2 else -1.0; M.pipe(c, Vector3(-0.35 * s, y, 0.35), Vector3(0.35 * s, y + 0.9, 0.35), 0.03, yellow); M.pipe(c, Vector3(0.35, y, -0.35 * s), Vector3(0.35, y + 0.9, 0.35 * s), 0.03, yellow)
	Barn._merge(c); var jib := Node3D.new(); jib.position = Vector3(0, high, 0); c.add_child(jib)
	for q in [[Vector3(4.0, 0, 0.3), Vector3(-15.0, 0, 0.3)], [Vector3(4.0, 0, -0.3), Vector3(-15.0, 0, -0.3)], [Vector3(2.0, 0.9, 0), Vector3(-14.0, 0.7, 0)]]: M.pipe(jib, q[0], q[1], 0.055, yellow)
	for k in 17: M.pipe(jib, Vector3(1.5 - k, 0, 0.3 if k % 2 else -0.3), Vector3(1.0 - k, 0.78, 0), 0.03, yellow)
	M.part(jib, M.box(1.6, 1.0, 0.9), Vector3(3.6, -0.3, 0), Look.concrete(Color("8d8d88"))); M.part(jib, M.box(0.9, 1.0, 0.8), Vector3(-0.2, -0.55, 0.75), Look.clean(Color("dfe5e6"))); Barn._merge(jib)
	var load_ := Node3D.new(); jib.add_child(load_); M.pipe(load_, Vector3.ZERO, Vector3(0, -3.2, 0), 0.02, M.mat(Color("26292c"))); M.part(load_, M.box(2.4, 0.18, 0.9), Vector3(0, -3.3, 0), Look.concrete(Color("c6c4bd"))); out.crane = {"jib": jib, "load": load_, "low": y0 - high + 2.8}

# ---------------------------------------------------------------- pigs by the hundred, drawn in one go
static var _hide := {}
static func coat(breed: String) -> ShaderMaterial:
	if not _hide.has(breed):
		var code := ""
		for l in Look.PIG.split("\n"): code += ("varying flat vec4 skin;instance uniform float young=1.0;" if l.begins_with("instance uniform") else l) + "\n"
		code = code.replace("void vertex(){P=VERTEX;", "void vertex(){vec4 ic=INSTANCE_CUSTOM;float ph=ic.x*6.2832;float lie=ic.y>.5&&ic.y<1.5?1.0:0.0;float eat=ic.y>1.5?1.0:0.0;float T=TIME;vec4 leg=vec4(-1.18,-1.18,-1.05,-1.05)*lie;vec4 knee=vec4(2.0,2.0,-.45,-.45)*lie;vec4 head=vec4(.50*eat+.16*lie+sin(T*11.0+ph)*.05*eat+sin(T*.9+ph*1.7)*.05,sin(T*.5+ph*2.3)*.26*(1.0-eat)*(1.0-lie),young,max(0.0,sin(T*.8+ph*3.1)-.93)*9.0*sin(T*26.0));float br=sin(T*1.7+ph)*.008;vec4 body=vec4(1.0+br,1.0+br,1.0,sin(T*3.0+ph)*.35);skin=vec4(floor(ic.z),fract(ic.z),ic.w,0.0);P=VERTEX;")
		var sh := Shader.new(); Web.shade(sh, code); var from := Look.pig(breed, M.LOOK[breed]); var m := ShaderMaterial.new(); m.shader = sh
		for k in ["ta", "tn", "hair", "len", "wide", "nose"]: m.set_shader_parameter(k, from.get_shader_parameter(k))
		_hide[breed] = m
	return _hide[breed]
## Places for pigs in a row of pens. In every pen they stand or lie side by side with room between them.
func _herd(n: Node3D, at: Vector3, pens: int, w: float, d: float, seed_value: int, along := false, wide := 0.0) -> Dictionary:
	var r := RandomNumberGenerator.new(); r.seed = seed_value * 97 + 11; var list := []
	for p in pens:
		for side in (2 if along else 1):
			var o := at + (Vector3(side * (wide - w - 0.3), 0, p * d) if along else Vector3(p * w, 0, 0)); var cols := maxi(2, int((w - 0.35) / 0.62)); var rows := maxi(1, int((d - 0.1) / 1.42)); var mix := r.randi() % 3
			if along: # long pens beside the aisle: pigs lie across them
				for i in int((d - 0.3) / 0.64): for j in int((w - 0.2) / 1.55): list.append([o + Vector3(0.85 + j * 1.6 + r.randf_range(-0.08, 0.08), 0, 0.45 + i * 0.64 + r.randf_range(-0.04, 0.04)), PI / 2 * (1.0 if r.randf() < 0.5 else -1.0) + r.randf_range(-0.09, 0.09)])
			elif mix == 0 or w > 3.0:
				for i in rows: for j in cols: list.append([o + Vector3(0.42 + j * (w - 0.84) / (cols - 1), 0, 0.78 + i * 1.44), (0.0 if r.randf() < 0.5 else PI) + r.randf_range(-0.08, 0.08)])
			else:
				var flip := mix == 1; for i in int((d - 0.2) / 0.66): var x := 0.86 if flip else w - 0.86; list.append([o + Vector3(x, 0, 0.42 + i * 0.68), PI / 2 * (1.0 if r.randf() < 0.5 else -1.0) + r.randf_range(-0.07, 0.07)])
				for i in rows: var x := w - 0.42 if flip else 0.42; list.append([o + Vector3(x, 0, 0.78 + i * 1.44), (0.0 if r.randf() < 0.5 else PI) + r.randf_range(-0.07, 0.07)])
	for q in list: q.append(r.randf()); q.append(1 if r.randf() < 0.45 else 2 if r.randf() < 0.35 else 0)
	for i in range(list.size() - 1, 0, -1): var j := r.randi() % (i + 1); var k = list[i]; list[i] = list[j]; list[j] = k
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = Web.simple(); var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.set_meta("fan", true); n.add_child(o); return {"mm": mm, "node": o, "list": list, "kg": -9.0, "breed": "", "ill": "", "lift": false}
## Puts the right number of pigs of the right size on a floor.
func _stock(si, u, f: Dictionary, h: Dictionary, _i: int) -> void:
	var mum: bool = f.use == "mums"; var kg: float = 190.0 if mum else f.kg; var ill: String = "asf" if f.known else f.ill.k if f.ill and f.ill.seen else ""; var many := ceili(h.list.size() * clampf(f.n / 1000.0, 0.0, 1.0) * (0.6 if mum else 1.0))
	var small: Array = f.get("small", []) if not mum and f.st == "grow" else []; if h.get("small", []) != small: h.small = small.duplicate(); h.kg = -9.0
	_put(h, D.CROSS.look if si.breed == "cross" else si.breed, kg, ill, many)
	var _u = u
## The room you can walk through on this floor, and the place of one pig there.
func floor_box() -> AABB:
	if inside.is_empty() or not units.has(inside.unit) or units[inside.unit].floors.size() <= inside.floor: return AABB()
	var q: Dictionary = units[inside.unit]; var o: Vector3 = q.node.position; var i: int = inside.floor
	return AABB(o + Vector3(1.0, i * H, BACK), Vector3(W + 1.0, H, front(i) - BACK)) if q.kind == "tower" else AABB(o + Vector3(0.6 + i * 9.9, 0, BACK + 1.0), Vector3(8.6, H, FRONT - BACK))
func pig_place(uid: int, i: int, k: int) -> Vector3:
	if not units.has(uid) or i >= units[uid].floors.size(): return SITE
	var h: Dictionary = units[uid].floors[i]; return (h.node as Node3D).global_transform * (h.list[k % h.list.size()][0] as Vector3) + Vector3(0, 0.35, 0)
func pick_pig(from: Vector3, dir: Vector3) -> int:
	if floor_box().size == Vector3.ZERO: return -1
	var h: Dictionary = units[inside.unit].floors[inside.floor]; var best := -1; var near := 0.42
	for k in h.mm.visible_instance_count: var p := pig_place(inside.unit, inside.floor, k); var t := (p - from).dot(dir); var d := (from + dir * t).distance_to(p); if d < near: near = d; best = k
	return best
static func _put(h: Dictionary, breed: String, kg: float, ill: String, many: int) -> void:
	var mm: MultiMesh = h.mm
	if h.breed != breed:
		h.breed = breed; mm.instance_count = 0; mm.mesh = M._skin("pig_" + breed); mm.instance_count = h.list.size(); h.node.material_override = coat(breed); h.kg = -9.0
		if mm.use_colors: for i in mm.instance_count: mm.set_instance_color(i, Color.WHITE)      # a browser takes "no colour given" for black
	if absf(h.kg - kg) > 3.0 or h.ill != ill:
		h.kg = kg; h.ill = ill; var size: float = maxf(0.27, 0.92 * pow(kg / 125.0, 0.36)); var mark: float = {"prrs": 1.0, "erysipelas": 2.0, "asf": 3.0, "dysentery": 4.0}.get(ill, 0.0); h.node.set_instance_shader_parameter("young", lerpf(1.24, 1.0, clampf(kg / 60.0, 0, 1)))
		for i in h.list.size():
			var q: Array = h.list[i]; var how: int = q[3] if ill == "" else 1 if i % 4 else 0; var down := 0.235 * size if how == 1 else 0.0
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, q[1]).scaled(Vector3.ONE * size * (0.95 + 0.1 * q[2]) * (0.66 if i in h.get("small", []) else 1.0)), q[0] - Vector3(0, down, 0))); mm.set_instance_custom_data(i, Color(q[2], how, (mark if i % 3 else 0.0) + 0.15 + 0.25 * q[2], q[2]))
	mm.visible_instance_count = clampi(many, 0, h.list.size())

# ---------------------------------------------------------------- things that move
func _move_unit(si, q: Dictionary, dt: float) -> void:
	for i in q.fans.size(): q.fans[i].rotation.y += dt * (5.0 + i * 0.3)
	if q.crane:
		var c: Dictionary = q.crane; c.jib.rotation.y = 0.15 + sin(_t * 0.22) * 0.42; c.load.position = Vector3(-7.0 - sin(_t * 0.31) * 4.0, 0, 0); c.load.scale.y = 1.0 + 0.35 * sin(_t * 0.4)
	if q.lift: _move_lift(si, q, dt)
## A building that moves to another plot walks there, if nothing stands in between.
func _slide(si, q: Dictionary, dt: float) -> void:
	if q.u.plot < 0: return
	var to: float = SITE.x + plot_x(q.u.plot); var x: float = q.node.position.x; if absf(to - x) < 0.02: return
	var free: bool = si.units.all(func(o): return o.id == q.u.id or o.plot < 0 or not units.has(o.id) or units[o.id].node.position.x < minf(x, to) or units[o.id].node.position.x > maxf(x, to))
	q.node.position.x = move_toward(x, to, dt * 6.0) if free else to; q.node.position.y = 0.10 * absf(sin(q.node.position.x * 1.5)) if free and absf(q.node.position.x - to) > 0.02 else 0.0
## The lift goes where pigs are moving in or out. It carries them, and rides empty the other way.
func _move_lift(si, q: Dictionary, dt: float) -> void:
	var l: Dictionary = q.lift; var u: Dictionary = q.u; var busy := -1; var way := ""
	for i in u.floors.size(): if u.floors[i].st in ["fill", "ship"] and not si.lock: busy = i; way = u.floors[i].st
	if l.wait > 0.0: l.wait -= dt
	elif absf(l.y - l.to) > 0.01: l.y = move_toward(l.y, l.to, dt * 2.6)
	else:
		l.wait = 1.1; var up: bool = l.to < 0.1; if busy > 0: noise.emit("hoist", q.node.position + Vector3(18.6, 0, 6.0), -9.0)
		if busy >= 0: l.to = busy * H if up else 0.0; l.full = up == (way == "fill")
		else: l.to = l.to; l.full = false
	l.node.position.y = 0.1 + l.y; _put(l.herd, D.CROSS.look if si.breed == "cross" else si.breed, 30.0 if way == "fill" else 115.0, "", l.herd.list.size() if l.full and busy >= 0 else 0)
## People: some on the walkways of the first floors, some in the yard, never on top of each other.
func _people(si) -> void:
	var want := []
	for u in si.units:
		if not u.kind in ["tower", "barns"]: continue
		for i in u.floors.size():
			if u.kind == "tower": for k in (2 if i < 3 else 1): want.append(["%d %d %d" % [u.id, i, k], Vector3(plot_x(u.plot) + 2.8 + k * 7.6, i * H + 0.09, front(i) - 0.56), 6.6])
			else: want.append(["%d %d" % [u.id, i], Vector3(plot_x(u.plot) + 0.6 + i * 9.9 + 4.3, 0.08, BACK + 1.0), -11.5])
	for i in mini(3, 1 + int(si.crew / 40.0)): want.append([T("yard %d") % i, Vector3(2.0 + i * 24.0, 0.02, 16.55), 19.0])
	if si.crew < 1.0: want = []
	var keep := {}; for q in want: keep[q[0]] = q
	for c in crew.duplicate():
		if not keep.has(c.id): c.node.queue_free(); crew.erase(c)
		else: keep.erase(c.id)
	for k in keep:
		if crew.size() >= 34: break
		var n := M.human(false, 900 + hash(k) % 5000, "modern"); n.scale = Vector3.ONE * 1.18; add_child(n); var q: Array = keep[k]; crew.append({"id": k, "node": n, "from": q[1], "long": q[2], "at": randf() * absf(q[2]), "dir": 1.0 if randf() < 0.5 else -1.0, "wait": randf() * 3.0, "ph": randf() * 6.0, "turn": 0.0})
func _walk(dt: float) -> void:
	for c in crew:
		var n: Node3D = c.node; var side: bool = c.long < 0.0; var long := absf(c.long); var go: bool = c.wait <= 0.0; var leg := Vector4.ZERO; var arm := Vector4(0, 0, 0.10, 0.10); var bend := Vector4(-0.18, -0.18, 0.02, 0.0)
		if go:
			c.at += dt * 1.15 * c.dir; c.ph += dt * 8.5
			if c.at > long or c.at < 0.0: c.at = clampf(c.at, 0.0, long); c.dir = -c.dir; c.wait = randf_range(1.5, 5.0)
			elif randf() < dt * 0.12: c.wait = randf_range(2.0, 6.0)
			for i in 2: var a: float = c.ph + i * PI; leg[i] = -sin(a) * 0.52 - 0.06; leg[2 + i] = 0.12 + maxf(0.0, cos(a)) * 0.95; arm[i] = sin(a) * 0.42; bend[i] = -0.35 - maxf(0.0, -sin(a)) * 0.3
		else: c.wait -= dt; for i in 2: arm[i] = -0.55 + sin(_t * 5.0 + i + c.ph) * 0.22; bend[i] = -0.75; bend.z = 0.22; bend.w = sin(_t * 0.7 + c.ph) * 0.4
		var face: float = ((0.0 if c.dir > 0 else PI) if side else PI / 2 * c.dir) if go else (PI / 2 if side else PI); c.turn = lerp_angle(c.turn, face, minf(1.0, dt * 7.0)); n.position = SITE + c.from + (Vector3(0, 0, c.at) if side else Vector3(c.at, 0, 0)); n.rotation.y = c.turn; Plant.pose(n, leg, arm, bend)
## Lorries come in at the left gate, stop at a building, and leave at the right one. They queue, and never drive through each other.
static var _ways := {}
func way() -> Curve2D:
	var w := wide(); var _way: Curve2D = _ways.get(w)
	if _way == null:
		_way = Curve2D.new(); _ways[w] = _way; _way.bake_interval = 0.3; _way.add_point(Vector2(-75, 24.1)); _way.add_point(Vector2(-10.5, 24.1), Vector2.ZERO, Vector2(3.4, 0)); _way.add_point(Vector2(-6.0, 20.9), Vector2(0, 1.8), Vector2(0, -1.4)); _way.add_point(Vector2(-2.6, ROAD), Vector2(-2.0, 0), Vector2.ZERO); _way.add_point(Vector2(w - 3.0, ROAD), Vector2.ZERO, Vector2(2.0, 0)); _way.add_point(Vector2(w + 0.4, 20.9), Vector2(0, -1.4), Vector2(0, 1.8)); _way.add_point(Vector2(w + 5.0, 24.1), Vector2(-3.4, 0), Vector2.ZERO); _way.add_point(Vector2(w + 80.0, 24.1))
	return _way
func _drive(si, dt: float) -> void:
	_lorry_t -= dt
	if _lorry_t <= 0.0 and lorries.size() < 4 and not si.units.is_empty():
		_lorry_t = randf_range(9.0, 15.0); var kind := "feed"; var x := -999.0
		for u in si.units: if u.plot >= 0: for f in u.floors: if f.st in ["fill", "ship"] and not si.lock and (x < -900.0 or randf() < 0.5): kind = "pigs"; x = plot_x(u.plot) + (18.7 if u.kind == "tower" else 9.0)
		if x < -900.0: var own: Array = si.units.filter(func(u): return u.plot >= 0); if own: var u = own.pick_random(); x = plot_x(u.plot) + (1.0 if u.kind == "tower" else 5.0); if u.kind == "abattoir": kind = "meat"
		if x > -900.0 and not (si.lock and kind != "feed"): var n := Plant.lorry(farm, kind) if kind != "feed" else M.lorry("feed"); add_child(n); n.scale = Vector3.ONE * 1.35; lorries.append({"node": n, "d": 0.0, "stop": way().get_closest_offset(Vector2(x, ROAD)), "wait": 6.0, "v": 0.0, "kind": kind}); noise.emit("lorry", SITE + Vector3(-22.0, 0, 24.0), -5.0)
	var c := way(); var full := c.get_baked_length()
	for i in lorries.size():
		var q: Dictionary = lorries[i]; var top := 9.0; if q.wait > 0.0: top = minf(top, maxf(0.0, (q.stop - q.d) * 1.1))
		if i > 0: top = minf(top, maxf(0.0, (lorries[i - 1].d - q.d - 7.5) * 1.2))
		if q.d > c.get_closest_offset(Vector2(-14, 24.1)) and q.d < c.get_closest_offset(Vector2(wide() + 8.0, 24.1)): top = minf(top, 5.0)
		q.v = move_toward(q.v, top, dt * 5.0) if top > q.v else top; q.d += q.v * dt; if q.wait > 0.0 and q.stop - q.d < 0.25: q.wait -= dt
		var at := c.sample_baked(q.d); var b := c.sample_baked(minf(full, q.d + 1.2)) - c.sample_baked(maxf(0.0, q.d - 1.2)); q.node.position = SITE + Vector3(at.x, 0, at.y); q.node.rotation.y = atan2(b.y, -b.x)
	while lorries and lorries[0].d >= full - 0.5: lorries[0].node.queue_free(); lorries.pop_front()

# ---------------------------------------------------------------- the map
static func hexes(reg: String) -> Vector3: var a: Array = (D.REGIONS[reg] if D.REGIONS.has(reg) else D.ABROAD[reg]).at; return Vector3((a[0] - 1.75) * 9.4, 0, (a[1] - 2.45) * 9.0)
const ROADS := [["zj", "sd"], ["zj", "hb"], ["zj", "gd"], ["sd", "ha"], ["sd", "ne"], ["ha", "hb"], ["ha", "sc"], ["hb", "sc"], ["hb", "gx"], ["gx", "gd"], ["ha", "ne"], ["sc", "gx"]]
func _make_map() -> void:
	board = Node3D.new(); board.position = MAP; add_child(board); var n := board; M.part(n, M.box(240, 0.1, 200), Vector3(0, -1.2, 0), M.mat(Color("29353c"), 0.9)); M.part(n, M.box(46, 0.5, 46), Vector3(0, -0.85, 0), Look.wood(Color("8a745c"))); M.part(n, M.box(44.6, 0.52, 44.6), Vector3(0, -0.80, 0), Look.clean(Color("7f98a3"), {"keep": 0.0, "cover": 0.0, "grime": 0.05}))
	for q in ROADS: var a := hexes(q[0]); var b := hexes(q[1]); var d := b - a; M.part(n, M.box(d.length(), 0.10, 0.55), (a + b) / 2.0 + Vector3(0, -0.38, 0), Look.concrete(Color("c9c7c0"), 0.1), Vector3(0, atan2(-d.z, d.x), 0))
	Barn._merge(n)
func _live_map(dt: float) -> void:
	if board == null: _make_map()
	if _slow <= 0.0:
		_slow = 0.6
		for r in D.REGION_ORDER:
			var si = farm.site_in(r); var key := str(si.units.map(func(u): return [u.kind, u.plot, u.floors.size(), u.build.is_empty()])) + str([farm.s.plant.label, farm.plots(si)]) if si else "none"; key += str(farm.rivals_in(r).map(func(k): return [k, farm.rival(k).at[r]]))
			if not tiles.has(r) or tiles[r].key != key: if tiles.has(r): tiles[r].node.queue_free()
			if not tiles.has(r) or tiles[r].key != key: tiles[r] = {"key": key, "node": _tile(r, si)}
		for r in D.ABROAD_ORDER: if not tiles.has(r): tiles[r] = {"key": "", "node": _harbour(r)}
	_sail(dt)
	# Lorries between the sites
	var own: Array = ROADS.filter(func(q): return farm.site_in(q[0]) or farm.site_in(q[1])); var many := mini(own.size() * 2, 12)
	while riders.size() < many: var o := Plant.lorry(farm, "meat" if riders.size() % 2 else "pigs"); o.scale = Vector3.ONE * 0.36; board.add_child(o); riders.append({"node": o, "road": own[riders.size() % own.size()], "t": randf(), "dir": 1.0 if riders.size() % 2 else -1.0})
	for q in riders:
		var a := hexes(q.road[0]); var b := hexes(q.road[1]); q.t += dt * 1.6 / a.distance_to(b); if q.t > 1.0: q.t -= 1.0; q.road = own.pick_random(); a = hexes(q.road[0]); b = hexes(q.road[1])
		if q.dir < 0: var c := a; a = b; b = c
		var d := (b - a).normalized(); q.node.position = a.lerp(b, q.t) + Vector3(-d.z, 0, d.x) * 0.14 + Vector3(0, -0.33, 0); q.node.rotation.y = atan2(d.z, -d.x); q.node.visible = q.t > 0.36 and q.t < 0.64
func _tile(r: String, si) -> Node3D:
	var n := Node3D.new(); n.position = hexes(r); board.add_child(n); var q: Dictionary = D.REGIONS[r]; var own: bool = si != null; var rnd := RandomNumberGenerator.new(); rnd.seed = hash(r)
	var tint: Color = {"zj": Color(0.86, 1.05, 0.74), "ha": Color(1.35, 1.22, 0.72), "sd": Color(1.12, 1.14, 0.76), "hb": Color(0.88, 1.08, 0.82), "sc": Color(0.80, 1.00, 0.72), "ne": Color(1.12, 1.10, 0.86), "gx": Color(0.72, 1.00, 0.62), "gd": Color(0.84, 1.10, 0.64)}[r]
	M.part(n, M.tube(HEX, HEX * 0.985, 0.60, 6), Vector3(0, -0.32, 0), Look.surf("soil", Color("8c7a66"), {"per": 2.0, "keep": 0.0, "bump": 0.8})); M.part(n, M.tube(HEX * 0.985, HEX * 0.97, 0.10, 6), Vector3(0, 0.0, 0), Look.surf("grass", tint, {"per": 2.6, "keep": 0.0, "grime": 0.0}))
	# What the land is like: hills, fields, or a river
	var hill := Look.surf("grass", tint * Color(0.72, 0.80, 0.70), {"per": 1.4, "bump": 1.5, "grime": 0.0}); var field := Look.surf("soil", Color("b39a6a") if r in ["ha", "sd", "ne"] else Color("7f9a55"), {"per": 0.9, "keep": 0.0, "along": 1.0})
	if r in ["gx", "sc", "zj"]: for i in 7: var a := rnd.randf_range(PI * 1.05, PI * 1.95); var at := Vector3(cos(a) * 3.2, 0.0, sin(a) * 2.9); M.part(n, M.ball(0.6), at, hill, Vector3.ZERO, Vector3(1.0, rnd.randf_range(1.2, 2.6) if r == "gx" else rnd.randf_range(0.8, 1.5), 1.0))
	else: for i in 6: M.part(n, M.box(1.25, 0.03, 0.72), Vector3(-2.2 + (i % 3) * 1.5, 0.062, -2.7 + (i / 3) * 0.85), field)
	if r == "hb": for i in 9: M.part(n, M.box(1.05, 0.03, 0.42), Vector3(-3.7 + i * 0.92, 0.060, 0.9 + sin(i * 0.9) * 0.35 - 1.6), M.mat(Color("4f7f96"), 0.15), Vector3(0, -cos(i * 0.9) * 0.32, 0))
	if r in ["gd", "zj"]: for i in 9: var h := rnd.randf_range(0.5, 1.7); M.part(n, M.box(0.30, h, 0.30), Vector3(1.6 + (i % 3) * 0.44, h / 2.0, -2.8 + (i / 3) * 0.44), Look.clean(Color("cdd3d3"), {"ribs": Vector3(0, 30, 0)}))
	for i in 12: var a := rnd.randf() * TAU; var at := Vector3(cos(a), 0, sin(a)) * rnd.randf_range(3.2, 3.7); if at.z < 1.8: M.part(n, M.ball(0.17), at + Vector3(0, 0.20, 0), hill, Vector3.ZERO, Vector3(1, 1.25, 1))
	if own:
		M.part(n, M.box(6.0, 0.05, 1.9), Vector3(0, 0.06, 0.55), Look.concrete(Color("d2d0c9"), 0.1)); var white := Look.clean(Color("eceeec")); var glow := M.mat(Color("f4e6b8"), 0.4, 0.9); var band := stripe(); var steel := Look.galv()
		# With more land the buildings are drawn smaller, so that they still fit on their tile
		var many: int = farm.plots(si); var small := 4.0 / many; var tile := n; n = Node3D.new(); tile.add_child(n); n.scale = Vector3.ONE * small; n.position = Vector3(0, 0.08, 0.55) * (1.0 - small)
		for u in si.units:
			var x: float = (u.plot - (many - 1) / 2.0) * 1.5
			match u.kind:
				"tower":
					for i in maxi(1, u.floors.size()): M.part(n, M.box(1.05, 0.26, 1.15 - i * 0.12), Vector3(x, 0.22 + i * 0.30, 0.55 - i * 0.06), white if u.floors else steel); if u.floors: M.part(n, M.box(0.95, 0.13, 0.03), Vector3(x, 0.22 + i * 0.30, 1.135 - i * 0.12), glow)
					M.part(n, M.box(0.20, 0.35 + maxi(1, u.floors.size()) * 0.30, 0.24), Vector3(x + 0.62, 0.18 + maxi(1, u.floors.size()) * 0.15, 0.35), band)
				"barns": for i in 2: M.part(n, M.box(0.44, 0.20, 1.2), Vector3(x - 0.28 + i * 0.56, 0.18, 0.55), white); M.part(n, M.box(0.48, 0.06, 1.24), Vector3(x - 0.28 + i * 0.56, 0.31, 0.55), steel)
				"mill": M.part(n, M.box(0.45, 1.1, 0.45), Vector3(x - 0.25, 0.63, 0.5), white); for i in 2: M.part(n, M.tube(0.20, 0.20, 0.8, 16), Vector3(x + 0.2, 0.48, 0.3 + i * 0.45), steel)
				"abattoir": M.part(n, M.box(1.2, 0.42, 1.0), Vector3(x, 0.29, 0.55), white); M.part(n, M.box(1.22, 0.08, 1.02), Vector3(x, 0.44, 0.55), band)
				"farmers": var k: int = farm.units_of(si, "farmers").find(u); M.part(tile, M.box(0.36, 0.22, 0.28), Vector3(-1.6 + k * 1.05, 0.16, 2.0), Look.clean(Color("d8cdb8"))); var tri := PrismMesh.new(); tri.size = Vector3(0.42, 0.18, 0.34); M.part(tile, tri, Vector3(-1.6 + k * 1.05, 0.36, 2.0), Look.clean(Color("8a4a38")))
			if u.build and u.plot >= 0: M.pipe(n, Vector3(x + 0.5, 0, -0.2), Vector3(x + 0.5, 1.6 + u.floors.size() * 0.3, -0.2), 0.03, Look.clean(Color("d59a2a"))); M.pipe(n, Vector3(x + 0.8, 1.5 + u.floors.size() * 0.3, -0.2), Vector3(x - 0.7, 1.5 + u.floors.size() * 0.3, -0.2), 0.03, Look.clean(Color("d59a2a")))
		Barn._merge(n); n = tile
		M.pipe(n, Vector3(3.05, 0, 1.2), Vector3(3.05, 1.5, 1.2), 0.03, steel); M.part(n, M.box(0.62, 0.36, 0.03), Vector3(3.37, 1.3, 1.2), band)
	else: for x in range(-3, 4): M.part(n, M.tube(0.035, 0.035, 0.5, 6), Vector3(x * 0.95, 0.25, 0.2), Look.wood()); M.part(n, M.tube(0.035, 0.035, 0.5, 6), Vector3(x * 0.95, 0.25, 1.9), Look.wood())
	RivalLook.huts(n, farm, r); Barn._merge(n)
	return n

## A harbour across the sea: an island with a town, and a pier for the ship with your meat.
func _harbour(r: String) -> Node3D:
	var n := Node3D.new(); n.position = hexes(r); board.add_child(n); var rnd := RandomNumberGenerator.new(); rnd.seed = hash(r); var white := Look.clean(Color("dfe3e2"), {"ribs": Vector3(0, 30, 0)}); var grass := Look.surf("grass", Color(0.78, 1.0, 0.70), {"per": 2.0, "keep": 0.0, "grime": 0.0})
	M.part(n, M.tube(2.15, 2.0, 0.44, 24), Vector3(0, -0.34, 0), Look.surf("soil", Color("a8977c"), {"per": 2.0, "keep": 0.0, "bump": 0.6})); M.part(n, M.tube(2.0, 1.96, 0.08, 24), Vector3(0, -0.10, 0), grass)
	M.part(n, M.box(1.5, 0.10, 0.5), Vector3(-2.3, -0.24, 0.5), Look.concrete(Color("c9c7c0"), 0.1)); M.pipe(n, Vector3(-2.6, -0.2, 0.35), Vector3(-2.6, 0.7, 0.35), 0.04, Look.clean(Color("d59a2a"))); M.pipe(n, Vector3(-2.2, 0.62, 0.35), Vector3(-3.2, 0.72, 0.35), 0.035, Look.clean(Color("d59a2a")))
	match r:
		"hk": for i in 16: var h := rnd.randf_range(0.7, 2.3); M.part(n, M.box(0.24, h, 0.24), Vector3(-0.9 + (i % 4) * 0.52, h / 2.0 - 0.06, -0.95 + (i / 4) * 0.46), white)
		"sg":
			for i in 3: M.part(n, M.box(0.30, 1.5, 0.42), Vector3(-0.75 + i * 0.62, 0.68, -0.4), white)
			M.part(n, M.box(2.1, 0.11, 0.46), Vector3(-0.1, 1.49, -0.4), Look.galv()); for i in 7: var h := rnd.randf_range(0.5, 1.3); M.part(n, M.box(0.22, h, 0.22), Vector3(-0.9 + i * 0.30, h / 2.0 - 0.06, -1.15), white)
		"jp":
			M.part(n, M.tube(0.16, 1.25, 1.5, 24), Vector3(0.35, 0.68, -0.55), Look.surf("soil", Color("6f7f8c"), {"per": 1.4, "keep": 0.0, "bump": 0.6})); M.part(n, M.tube(0.17, 0.52, 0.50, 24), Vector3(0.35, 1.20, -0.55), Look.clean(Color("f6f7f7")))
			for i in 4: M.part(n, M.box(0.42 - i * 0.05, 0.16, 0.42 - i * 0.05), Vector3(-1.0, 0.04 + i * 0.28, 0.5), Look.clean(Color("a3475a"))); M.part(n, M.box(0.66 - i * 0.07, 0.05, 0.66 - i * 0.07), Vector3(-1.0, 0.15 + i * 0.28, 0.5), Look.galv())
	for i in 7: var a := rnd.randf() * TAU; M.part(n, M.ball(0.15), Vector3(cos(a), 0, sin(a)) * 1.6 + Vector3(0, 0.02, 0), Look.surf("grass", Color(0.55, 0.78, 0.52), {"per": 1.0, "bump": 1.4, "grime": 0.0}))
	Barn._merge(n); return n
## One ship for every market that buys from you. It stays in the harbour while that market is closed.
func _sail(dt: float) -> void:
	for r in D.ABROAD_ORDER:
		if not farm.sells_to(r): continue
		var q: Dictionary = tiles.get(r, {}); if q.is_empty(): continue
		if not q.has("ship"): var made := _ship(); board.add_child(made); q.ship = made; q.t = randf()
		var from := hexes("zj" if r == "jp" else "gd"); var to := hexes(r); var d := (to - from).normalized(); from += d * (HEX + 0.5); to -= d * 2.6; var side := Vector3(-d.z, 0, d.x)
		if farm.shut_for(r) <= 0.0 or q.t > 0.03: q.t = fposmod(q.t + dt * 0.055, 1.0)
		var u: float = 1.0 - absf(1.0 - q.t * 2.0); var back: bool = q.t > 0.5; q.ship.position = from.lerp(to, u) + side * sin(u * PI) * (0.7 if back else -0.7) + Vector3(0, -0.42 + sin(_t * 1.6) * 0.02, 0); q.ship.rotation.y = lerp_angle(q.ship.rotation.y, atan2(d.z, -d.x) + (PI if back else 0.0), minf(1.0, dt * 3.0))
func _ship() -> Node3D:
	var n := Node3D.new(); M.part(n, M.box(1.7, 0.24, 0.52), Vector3.ZERO, Look.clean(Color("35505f"))); M.part(n, M.box(1.72, 0.06, 0.54), Vector3(0, 0.13, 0), Look.clean(Color("eceeec"))); M.part(n, M.box(0.30, 0.42, 0.42), Vector3(0.62, 0.36, 0), Look.clean(Color("f4f5f2")))
	for i in 3: for k in 2: M.part(n, M.box(0.34, 0.17, 0.20), Vector3(-0.60 + i * 0.38, 0.25, -0.11 + k * 0.22), stripe() if (i + k) % 2 else Look.clean(Color("f4f5f2")))
	Barn._merge(n); return n

# ---------------------------------------------------------------- what you can hear
func hum() -> float: return 0.0 if units.is_empty() else 0.13
func heard(focus: Vector3, reach: float) -> Array:
	var out := []; var si = farm.site(sid); if si == null: return out
	for u in si.units:
		if not units.has(u.id): continue
		var o: Vector3 = units[u.id].node.position + Vector3(9.0, 0, 9.0); if o.distance_to(focus) > reach + 12.0: continue
		if u.build: out.append({"what": "build", "at": o})
		for i in u.floors.size(): if u.floors[i].n > 50.0: out.append({"what": "pig", "at": o + Vector3(randf_range(-6, 6), 0, 0), "kg": 190.0 if u.floors[i].use == "mums" else u.floors[i].kg, "ill": not u.floors[i].ill.is_empty(), "mum": u.floors[i].use == "mums"})
	return out

# ---------------------------------------------------------------- what is under the mouse
## On a site: {unit, floor}. On the map: {region}.
func pick(from: Vector3, dir: Vector3) -> Dictionary:
	if place == "map":
		if dir.y >= 0.0: return {}
		var at := from + dir * (-from.y / dir.y) - MAP; var top := ""; var best := HEX * 0.98
		for r in D.REGION_ORDER: var d := Vector2(at.x, at.z).distance_to(Vector2(hexes(r).x, hexes(r).z)); if d < best: best = d; top = r
		for r in D.ABROAD_ORDER: if Vector2(at.x, at.z).distance_to(Vector2(hexes(r).x, hexes(r).z)) < 2.3: return {"abroad": r}
		return {"region": top} if top else {}
	var si = farm.site(sid); var out := {}; var near := 1.0e9; if si == null: return out
	for u in si.units:
		if not units.has(u.id): continue
		var o: Vector3 = units[u.id].node.position
		for i in maxi(1, u.floors.size()) if u.kind == "tower" else 1:
			var box := AABB(o + Vector3(0, i * H, BACK), Vector3(20.0, H, front(i) - BACK)) if u.kind == "tower" else AABB(o + Vector3(0, 0, 1.0), Vector3(19.6, {"mill": 9.4, "abattoir": 4.2, "farmers": 2.0}.get(u.kind, 1.6), 14.5 if u.plot >= 0 else 9.0)); var hit = box.intersects_ray(from, dir)
			if hit != null and from.distance_to(hit) < near: near = from.distance_to(hit); out = {"unit": u.id, "floor": clampi(int((hit.x - o.x) / 9.9), 0, 1) if u.kind == "barns" else i}
	if out.is_empty() and dir.y < 0.0:
		var g := from + dir * (-from.y / dir.y) - SITE
		if g.z > BACK and g.z < FRONT and g.x > 0.0 and g.x < wide(): out = {"plot": int(g.x / PW)}
		elif g.x < -1.0 and g.x > -18.0 and g.z > 0.0 and g.z < 21.0: out = {"office": true}
	return out
## Where the sign of a building floats.
func top_of(u) -> Vector3: return units[u.id].node.position + ({"tower": Vector3(10, maxi(1, u.floors.size()) * H + 1.6, 4.0), "barns": Vector3(9.4, 3.0, 5.0), "mill": Vector3(8.0, 10.2, 5.0), "abattoir": Vector3(9.4, 5.4, 6.0), "farmers": Vector3(9.0, 2.2, 3.4)}[u.kind] as Vector3) if units.has(u.id) else SITE
