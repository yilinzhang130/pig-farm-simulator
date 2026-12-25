extends RefCounted
## Builds every model from code: pigs, people, pens, trees and lorries.
## Smooth shapes are "lofts": rings of points along a line, joined into a skin.
const D = preload("res://scripts/data.gd")

const Look = preload("res://scripts/look.gd")
static var _cache := {}
static var _mats := {}
static var modern := false          # a modern farm has clean panels and concrete in place of planks, brick and plaster

## A plain painted or matt surface in natural colours, with fine wear on it.
static func mat(c: Color, rough := 0.85, glow := 0.0) -> Material:
	if c.a == 1.0 and glow == 0.0: return Look.paint(Look.real(c), 0.45 + rough * 0.85)
	var key := "%s%s%s" % [c.to_html(), rough, glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough
		if c.a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = glow
		_mats[key] = m
	return _mats[key]
static func part(parent: Node3D, mesh: Mesh, at := Vector3.ZERO, m: Material = null, turn := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh; n.position = at; n.rotation = turn; n.scale = size
	if m: n.material_override = m
	parent.add_child(n)
	return n
## A block with softly worn edges. Its texture follows the longest side.
static func box(x: float, y: float, z: float) -> Mesh:
	var key := "b%.3f_%.3f_%.3f" % [x, y, z]
	if _cache.has(key): return _cache[key]
	var half := Vector3(x, y, z) / 2.0; var c := minf(0.016, minf(x, minf(y, z)) * 0.24); var core := half - Vector3.ONE * c; var big := half.max_axis_index()
	var V := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var T := PackedFloat32Array(); var I := PackedInt32Array(); var way := Vector3.ZERO; way[big] = 1.0
	for f in 6:
		var a := f / 2; var s := 1.0 if f % 2 == 0 else -1.0; var u := (a + 1) % 3; var v := (a + 2) % 3; var base := V.size(); var gu := [-half[u], -core[u], core[u], half[u]]; var gv := [-half[v], -core[v], core[v], half[v]]
		for j in 4: for i in 4:
			var p := Vector3.ZERO; p[a] = s * half[a]; p[u] = gu[i]; p[v] = gv[j]; var q := p.clamp(-core, core); var n := (p - q).normalized(); p = q + n * c; V.append(p); N.append(n)
			U.append(Vector2(p[big], p[v if u == big else u]) if big != a else Vector2(p[u], p[v])); T.append_array([way.x, way.y, way.z, 1.0])
		for j in 3: for i in 3:
			var k := base + j * 4 + i; for t in ([k, k + 4, k + 1, k + 1, k + 4, k + 5] if s > 0.0 else [k, k + 1, k + 4, k + 1, k + 5, k + 4]): I.append(t)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_TANGENT] = T; arr[Mesh.ARRAY_INDEX] = I; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); _cache[key] = m
	return m
static func tube(bottom: float, top: float, h: float, sides := 14) -> Mesh:
	var key := "c%.3f_%.3f_%.3f_%d" % [bottom, top, h, sides]
	if not _cache.has(key):
		var c := CylinderMesh.new(); c.bottom_radius = bottom; c.top_radius = top; c.height = h; c.radial_segments = sides; c.rings = 1
		_cache[key] = c
	return _cache[key]
static func ball(r: float) -> Mesh:
	var key := "s%.3f" % r
	if not _cache.has(key): var b := SphereMesh.new(); b.radius = r; b.height = r * 2.0; b.radial_segments = 26; b.rings = 14; _cache[key] = b
	return _cache[key]

## rings: [z, y, half width, half height]. `paint` gives a colour for a point.
static func loft(rings: Array, sides: int, paint: Callable) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in rings.size():
		var g = rings[i]
		for k in sides:
			var a := TAU * k / sides
			var v := Vector3(cos(a) * g[2], g[1] + sin(a) * g[3], g[0])
			st.set_color(paint.call(v, a, float(i) / (rings.size() - 1)))
			st.add_vertex(v)
	for i in rings.size() - 1:
		for k in sides:
			var a := i * sides + k; var b := i * sides + (k + 1) % sides; var c := a + sides; var d := b + sides
			for q in [a, c, b, b, c, d]: st.add_index(q)
	st.generate_normals()
	return st.commit()
static func _smooth(keys: Array, steps: int) -> Array:
	var out := []
	for i in keys.size() - 1:
		var p0 = keys[maxi(i - 1, 0)]; var p1 = keys[i]; var p2 = keys[i + 1]; var p3 = keys[mini(i + 2, keys.size() - 1)]
		for j in steps:
			var t := float(j) / steps; var ring := []
			for n in 4: ring.append(cubic_interpolate(p1[n], p2[n], p0[n], p3[n], t))
			ring[2] = maxf(ring[2], 0.002); ring[3] = maxf(ring[3], 0.002)
			out.append(ring)
	out.append(keys[-1])
	return out

# ---------------------------------------------------------------- pigs
## How each breed looks: length, girth, belly sag, ear type (0 upright, 1 drooping), ear size, snout length, coat.
const LOOK := {
	"meishan": {"long": 0.95, "wide": 1.10, "sag": 0.075, "droop": 1.0, "ear": 1.40, "snout": 0.82, "jowl": 1.12, "arch": -0.012, "nod": 34.0, "coat": Color("3d3836"), "coat2": Color("282423"), "nose": Color("7a5f5c"), "folds": 1.0, "dark": true, "fur": 0.45},
	"jinhua": {"long": 0.95, "wide": 1.04, "sag": 0.050, "droop": 0.75, "ear": 1.0, "snout": 0.95, "arch": -0.008, "coat": Color("dcc3b2"), "coat2": Color("262221"), "nose": Color("c48f83"), "ends": true, "fur": 0.40},
	"min": {"long": 1.00, "wide": 0.98, "sag": 0.030, "droop": 0.9, "ear": 1.20, "snout": 1.20, "coat": Color("2a2523"), "coat2": Color("463a33"), "nose": Color("5d4a47"), "dark": true, "fur": 1.0},
	"large_white": {"long": 1.06, "wide": 1.0, "sag": 0.0, "droop": 0.0, "ear": 1.0, "snout": 1.0, "arch": 0.014, "coat": Color("e3bfae"), "coat2": Color("d8a998"), "nose": Color("cf8e82"), "fur": 0.25},
	"landrace": {"long": 1.16, "wide": 0.96, "sag": 0.0, "droop": 0.92, "ear": 1.15, "snout": 1.12, "arch": 0.018, "coat": Color("e6c5b5"), "coat2": Color("dbb09f"), "nose": Color("d0948a"), "fur": 0.20},
	"duroc": {"long": 1.02, "wide": 1.04, "sag": 0.0, "droop": 0.50, "ear": 0.92, "snout": 0.95, "arch": 0.020, "coat": Color("7a4229"), "coat2": Color("56291a"), "nose": Color("94614f"), "dark": true, "fur": 0.60},
	# "mark" is the pattern of the coat: ends, belt, spots, eyes, saddle or points. Patterns are painted when the skins are made.
	"ningxiang": {"long": 0.95, "wide": 1.10, "sag": 0.080, "droop": 0.80, "ear": 0.95, "snout": 0.82, "jowl": 1.10, "arch": -0.016, "coat": Color("dccabd"), "coat2": Color("262221"), "nose": Color("8d6a63"), "mark": "saddle", "collar": 0.36, "collar_w": 0.045, "low": 0.40, "fur": 0.45},
	"tongcheng": {"long": 0.97, "wide": 1.04, "sag": 0.045, "droop": 0.80, "ear": 1.05, "snout": 1.0, "arch": -0.006, "coat": Color("d8c3b3"), "coat2": Color("2b2725"), "nose": Color("5d4b48"), "mark": "ends", "blaze": false, "fur": 0.45},
	"rongchang": {"long": 0.98, "wide": 1.02, "sag": 0.035, "droop": 0.70, "ear": 0.95, "snout": 0.98, "arch": -0.004, "coat": Color("e2c9ba"), "coat2": Color("292423"), "nose": Color("cb958a"), "mark": "eyes", "fur": 0.60},
	"laiwu": {"long": 1.00, "wide": 1.00, "sag": 0.050, "droop": 0.90, "ear": 1.15, "snout": 1.12, "coat": Color("2b2725"), "coat2": Color("3b332f"), "nose": Color("56464a"), "dark": true, "fur": 0.70},
	"luchuan": {"long": 0.90, "wide": 1.16, "sag": 0.090, "droop": 0.18, "ear": 0.72, "snout": 0.78, "jowl": 1.12, "arch": -0.020, "coat": Color("e0c8ba"), "coat2": Color("231f1f"), "nose": Color("b98379"), "mark": "saddle", "collar": 0.17, "collar_w": 0.075, "low": 0.43, "fur": 0.25},
	"tibetan": {"long": 0.98, "wide": 0.84, "sag": 0.005, "droop": 0.10, "ear": 0.80, "snout": 1.32, "jowl": 0.85, "arch": 0.018, "coat": Color("2c2724"), "coat2": Color("4a3d33"), "nose": Color("4f4140"), "dark": true, "fur": 1.0},
	"bama": {"long": 0.90, "wide": 1.10, "sag": 0.055, "droop": 0.12, "ear": 0.70, "snout": 0.86, "arch": -0.010, "coat": Color("e4c9bb"), "coat2": Color("252120"), "nose": Color("cd958a"), "mark": "ends", "fur": 0.25},
	"berkshire": {"long": 1.00, "wide": 1.05, "sag": 0.010, "droop": 0.0, "ear": 0.95, "snout": 0.80, "jowl": 1.06, "arch": 0.008, "coat": Color("282423"), "coat2": Color("3a322f"), "nose": Color("8b6c68"), "mark": "points", "white": Color("ddc7ba"), "dark": true, "fur": 0.45},
	"tamworth": {"long": 1.08, "wide": 0.93, "sag": 0.0, "droop": 0.0, "ear": 1.12, "snout": 1.34, "arch": 0.016, "coat": Color("a8602f"), "coat2": Color("8a451f"), "nose": Color("c08a74"), "dark": true, "fur": 0.85},
	"spots": {"long": 1.03, "wide": 1.05, "sag": 0.030, "droop": 1.0, "ear": 1.35, "snout": 0.98, "nod": 33.0, "coat": Color("e4cabb"), "coat2": Color("2a2524"), "nose": Color("cf968a"), "mark": "spots", "much": 0.42, "blot": 5.0, "fur": 0.40},
	"saddleback": {"long": 1.06, "wide": 1.02, "sag": 0.022, "droop": 0.95, "ear": 1.20, "snout": 1.05, "arch": 0.004, "coat": Color("262221"), "coat2": Color("37302d"), "nose": Color("6d5653"), "mark": "belt", "belt": 0.24, "belt_w": 0.105, "white": Color("e0c8bb"), "dark": true, "fur": 0.50},
	"pietrain": {"long": 0.98, "wide": 1.17, "sag": 0.0, "droop": 0.05, "ear": 0.82, "snout": 0.92, "arch": 0.010, "coat": Color("dcc1b2"), "coat2": Color("2c2726"), "nose": Color("c58d82"), "mark": "spots", "much": 0.20, "blot": 7.0, "ring": true, "fur": 0.20},
	"iberian": {"long": 1.02, "wide": 0.93, "sag": 0.012, "droop": 0.72, "ear": 0.98, "snout": 1.26, "arch": 0.014, "coat": Color("3b322f"), "coat2": Color("4c3b33"), "nose": Color("4a3d3c"), "dark": true, "fur": 0.15},
	"mangalica": {"long": 0.98, "wide": 1.10, "sag": 0.030, "droop": 0.75, "ear": 1.05, "snout": 0.98, "arch": 0.0, "coat": Color("c7ab82"), "coat2": Color("a08259"), "nose": Color("3a3231"), "curl": 0.012, "dark": true, "fur": 1.6},
	"hampshire": {"long": 1.04, "wide": 1.04, "sag": 0.0, "droop": 0.0, "ear": 0.95, "snout": 1.06, "arch": 0.018, "coat": Color("252120"), "coat2": Color("352e2b"), "nose": Color("665250"), "mark": "belt", "belt": 0.25, "belt_w": 0.085, "white": Color("e2cabd"), "dark": true, "fur": 0.30},
	"mong_cai": {"long": 0.92, "wide": 1.12, "sag": 0.088, "droop": 0.22, "ear": 0.75, "snout": 0.88, "arch": -0.020, "coat": Color("e2c8ba"), "coat2": Color("282322"), "nose": Color("c9938a"), "mark": "saddle", "collar": 0.24, "collar_w": 0.095, "low": 0.42, "tip": true, "fur": 0.25},
	"potbelly": {"long": 0.88, "wide": 1.14, "sag": 0.095, "droop": 0.0, "ear": 0.68, "snout": 0.68, "jowl": 1.18, "arch": -0.022, "coat": Color("2d2928"), "coat2": Color("423a37"), "nose": Color("4f4241"), "folds": 0.7, "dark": true, "fur": 0.55},
	"kunekune": {"long": 0.88, "wide": 1.18, "sag": 0.055, "droop": 0.45, "ear": 0.82, "snout": 0.66, "jowl": 1.16, "arch": -0.004, "coat": Color("a87446"), "coat2": Color("2d2523"), "nose": Color("8d6a5c"), "mark": "spots", "much": 0.34, "blot": 4.0, "tassel": true, "curl": 0.004, "dark": true, "fur": 1.2},
}
static func _skin(name_of: String) -> Mesh:
	if not _cache.has(name_of): _cache[name_of] = load("res://assets/mesh/%s.res" % name_of)
	return _cache[name_of]
static func pig(breed: String) -> Node3D:
	var root := Node3D.new(); var tilt := Node3D.new(); tilt.name = "Tilt"; root.add_child(tilt)
	var s := part(tilt, _skin("pig_" + breed), Vector3.ZERO, Look.pig(breed, LOOK[breed])); s.name = "Skin"; s.extra_cull_margin = 0.6; s.set_instance_shader_parameter("skin", Vector4(0, 0.3, randf(), 0))
	return root

# ---------------------------------------------------------------- people
const TALL := 1.25
static func human(you: bool, seed_value: int, kind := "") -> Node3D:
	var root := Node3D.new(); var r := RandomNumberGenerator.new(); r.seed = seed_value * 7919 + 3
	var tops := [Color("5c6b7a"), Color("7a3b34"), Color("4d5b45"), Color("8a7a5c"), Color("36475e"), Color("6b5a68")]
	var skins := [Color("c99b78"), Color("b98a66"), Color("a87650"), Color("d3a988")]; var hairs := [Color("1c1716"), Color("2a201c"), Color("5f5955"), Color("171415")]
	var top: Color = Color("2f4a6b") if you else tops[r.randi() % tops.size()]; var face: Color = skins[r.randi() % skins.size()]; var hair: Color = hairs[r.randi() % hairs.size()]
	var hips := Node3D.new(); hips.name = "Hips"; root.add_child(hips); var s := part(hips, _skin("human"), Vector3.ZERO, Look.human()); s.name = "Skin"; s.extra_cull_margin = 0.6
	s.set_instance_shader_parameter("shirt", top); s.set_instance_shader_parameter("pants", Color("2b3442") if you else [Color("3a3833"), Color("2e3440"), Color("4a4338")][r.randi() % 3]); s.set_instance_shader_parameter("face", face); s.set_instance_shader_parameter("boot", Color("23392c") if you or r.randf() < 0.5 else Color("1d1c1b"))
	if kind == "modern": top = Color("2b4a66") if you else [Color("4d7f9c"), Color("5b6d78"), Color("7d8f94"), Color("3f6b5a")][r.randi() % 4]; s.set_instance_shader_parameter("shirt", top); s.set_instance_shader_parameter("pants", top.darkened(0.12)); s.set_instance_shader_parameter("boot", Color("d9dcda") if r.randf() < 0.5 else Color("23392c"))
	if kind == "inspector": top = Color("dfe3e2"); s.set_instance_shader_parameter("shirt", top); s.set_instance_shader_parameter("pants", Color("39424a")); s.set_instance_shader_parameter("boot", Color("1d1c1b"))
	if kind == "surgeon": top = Color("4f8478"); s.set_instance_shader_parameter("shirt", top); s.set_instance_shader_parameter("pants", top.darkened(0.10)); s.set_instance_shader_parameter("boot", Color("d9dcda"))
	if kind == "dealer": top = Color("26282c"); s.set_instance_shader_parameter("shirt", top); s.set_instance_shader_parameter("pants", Color("4a4338")); s.set_instance_shader_parameter("boot", Color("1d1c1b"))
	if kind == "plant": top = Color("e9ecea"); s.set_instance_shader_parameter("shirt", top); s.set_instance_shader_parameter("pants", Color("6f8ea6")); s.set_instance_shader_parameter("boot", Color("e4e7e5"))
	if kind.begins_with("boss"): top = Color(kind.get_slice(":", 2)); face = {"bun": Color("d3a988"), "beard": Color("b98a66"), "bob": Color("d3a988"), "shades": Color("c99b78"), "lab": Color("c99b78"), "scarf": Color("a87650")}[kind.get_slice(":", 1)]; hair = Color("d8d4cc") if "beard" in kind else Color("1c1716"); s.set_instance_shader_parameter("face", face); s.set_instance_shader_parameter("shirt", Color("e9ecea") if "lab" in kind else top.darkened(0.15)); s.set_instance_shader_parameter("pants", Color("2b2d33"))
	s.set_meta("own", [s.get_instance_shader_parameter("shirt"), s.get_instance_shader_parameter("pants"), s.get_instance_shader_parameter("boot")])
	var head := Node3D.new(); head.name = "Head"; head.position = Vector3(0, 1.145, 0.004); hips.add_child(head)
	part(head, ball(0.075), Vector3(0, 0.022, -0.012), Look.surf("cloth", hair, {"per": 0.2, "rough": 0.7}), Vector3.ZERO, Vector3(0.98, 1.02, 1.04))
	if kind.begins_with("boss"): _boss(head, kind.get_slice(":", 1), top, hair); return root
	if kind == "inspector":
		var shell := mat(Color("e7e9e6"), 0.35); part(head, ball(0.094), Vector3(0, 0.045, -0.004), shell, Vector3.ZERO, Vector3(1.0, 0.86, 1.12)); part(head, tube(0.112, 0.108, 0.010, 26), Vector3(0, 0.036, 0.010), shell, Vector3(0.05, 0, 0), Vector3(1.0, 1.0, 1.12)); part(head, box(0.012, 0.03, 0.18), Vector3(0, 0.122, -0.004), mat(Color("2f6f8f"), 0.4))
	elif kind == "plant":
		var net := Look.surf("cloth", Color("5b93b4") if r.randf() < 0.75 else Color("dfe9ee"), {"per": 0.3}); part(head, ball(0.088), Vector3(0, 0.034, -0.008), net, Vector3.ZERO, Vector3(1.0, 0.90, 1.06)); return root
	elif kind == "surgeon":
		var cap := Look.surf("cloth", top.darkened(0.12), {"per": 0.3}); part(head, ball(0.084), Vector3(0, 0.030, -0.008), cap, Vector3.ZERO, Vector3(1.0, 0.92, 1.06)); part(head, tube(0.080, 0.080, 0.022, 22), Vector3(0, 0.026, -0.004), cap, Vector3(-0.16, 0, 0), Vector3(1, 1, 1.05))
		var mask := part(head, ball(0.050), Vector3(0, -0.034, 0.045), Look.surf("cloth", Color("bcd8d2"), {"per": 0.3}), Vector3.ZERO, Vector3(1.05, 0.72, 0.8)); mask.name = "Mask"
	elif kind != "modern" and kind != "dealer" and (you or r.randf() < 0.55):
		var straw := Look.surf("cloth", Color("c4a874"), {"per": 0.16, "bump": 1.4}); part(head, tube(0.205, 0.075, 0.055, 28), Vector3(0, 0.052, 0), straw); part(head, tube(0.075, 0.006, 0.055, 24), Vector3(0, 0.107, 0), straw)
	else:
		var cap := Look.surf("cloth", top.darkened(0.35), {"per": 0.3}); part(head, ball(0.081), Vector3(0, 0.03, -0.006), cap, Vector3.ZERO, Vector3(1.0, 0.9, 1.06)); part(head, tube(0.062, 0.060, 0.008, 20), Vector3(0, 0.032, 0.085), cap, Vector3(0.18, 0, 0), Vector3(1, 1, 0.9))
	var hold := Node3D.new(); hold.name = "Hold"; hold.position = Vector3(0, 0.50, 0.30); root.add_child(hold)
	var cart := Node3D.new(); cart.name = "sacks"; hold.add_child(cart); var grip := Look.steel()
	part(cart, box(0.40, 0.14, 0.52), Vector3(0, -0.08, 0.34), Look.paint(Color("4c6a55"))); part(cart, box(0.46, 0.03, 0.58), Vector3(0, 0.0, 0.34), Look.paint(Color("3f5a48"))); part(cart, tube(0.13, 0.13, 0.05, 20), Vector3(0, -0.36, 0.66), mat(Color("1a1918"), 0.9), Vector3(0, 0, PI / 2)); part(cart, tube(0.06, 0.06, 0.06, 14), Vector3(0, -0.36, 0.66), grip, Vector3(0, 0, PI / 2))
	for x in [-0.17, 0.17]: part(cart, tube(0.014, 0.014, 0.66, 8), Vector3(x, 0.02, -0.02), grip, Vector3(PI / 2 - 0.12, 0, 0)); part(cart, tube(0.014, 0.014, 0.40, 8), Vector3(x * 0.95, -0.31, 0.16), grip); part(cart, tube(0.012, 0.012, 0.46, 8), Vector3(x * 0.5, -0.25, 0.50), grip, Vector3(-0.75, 0, 0))
	for q in [Vector3(-0.08, 0.06, 0.24), Vector3(0.09, 0.07, 0.40), Vector3(-0.03, 0.15, 0.33)]: part(cart, sack(), q, Look.surf("cloth", Color("b89f74"), {"per": 0.35}), Vector3(0, q.x * 9.0, 0), Vector3.ONE * 0.82)
	var shovel := Node3D.new(); shovel.name = "shovel"; hold.add_child(shovel); shovel.rotation = Vector3(0.75, 0, 0)
	part(shovel, tube(0.013, 0.013, 0.85, 8), Vector3(0.1, 0.05, 0), Look.wood()); part(shovel, box(0.19, 0.22, 0.012), Vector3(0.1, -0.45, 0), grip)
	var case := Node3D.new(); case.name = "case"; hold.add_child(case); part(case, box(0.25, 0.16, 0.11), Vector3(0.23, -0.10, -0.24), Look.paint(Color("d9d7cf"))); part(case, box(0.08, 0.026, 0.114), Vector3(0.23, -0.10, -0.24), Look.paint(Color("a3322b"))); part(case, box(0.026, 0.08, 0.114), Vector3(0.23, -0.10, -0.24), Look.paint(Color("a3322b")))
	var kit := Node3D.new(); kit.name = "kit"; hold.add_child(kit); part(kit, box(0.30, 0.17, 0.14), Vector3(0.24, -0.12, -0.24), mat(Color("4a3224"), 0.6)); part(kit, box(0.31, 0.03, 0.05), Vector3(0.24, -0.03, -0.24), grip); part(kit, box(0.10, 0.02, 0.02), Vector3(0.24, 0.01, -0.24), mat(Color("2a1c14"), 0.6))
	var hammer := Node3D.new(); hammer.name = "hammer"; hold.add_child(hammer); hammer.rotation = Vector3(0.5, 0, 0); part(hammer, tube(0.013, 0.013, 0.34, 8), Vector3(0.18, 0.05, 0), Look.wood()); part(hammer, box(0.045, 0.045, 0.14), Vector3(0.18, 0.21, 0), grip)
	var board := Node3D.new(); board.name = "board"; hold.add_child(board); board.position = Vector3(0, 0.36, 0.02); board.rotation = Vector3(-0.75, 0, 0); part(board, box(0.24, 0.32, 0.012), Vector3.ZERO, mat(Color("6d4c33"), 0.7)); part(board, box(0.21, 0.28, 0.006), Vector3(0, -0.008, -0.010), mat(Color("efeee8"), 0.9)); part(board, box(0.09, 0.03, 0.02), Vector3(0, 0.15, -0.010), grip); for y in 6: part(board, box(0.15, 0.006, 0.002), Vector3(0, 0.09 - y * 0.036, -0.014), mat(Color("8a8f92"), 0.9))
	var hose := Node3D.new(); hose.name = "hose"; hold.add_child(hose); pipe(hose, Vector3(0.14, 0.02, -0.18), Vector3(0.05, 0.10, 0.48), 0.014, grip); part(hose, box(0.05, 0.14, 0.07), Vector3(0.14, -0.02, -0.12), mat(Color("c78a24"), 0.5)); var jet := StandardMaterial3D.new(); jet.albedo_color = Color(0.88, 0.95, 1.0, 0.30); jet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; jet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; jet.cull_mode = BaseMaterial3D.CULL_DISABLED
	var spray := part(hose, tube(0.26, 0.010, 0.95, 18), Vector3(0.02, -0.12, 0.88), jet, Vector3(-1.05, 0, 0)); spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in hold.get_children(): c.visible = false
	# What goes in the hands themselves: a syringe, and the tube and bottle for a mating. main.gd puts them where the fingers are.
	var grip2 := Node3D.new(); grip2.name = "Grip"; root.add_child(grip2)
	var shot := Node3D.new(); shot.name = "syringe"; grip2.add_child(shot); part(shot, tube(0.016, 0.016, 0.10, 12), Vector3(0, 0, 0.04), mat(Color("e9eef0"), 0.2), Vector3(PI / 2, 0, 0)); part(shot, tube(0.012, 0.012, 0.055, 12), Vector3(0, 0, 0.062), mat(Color("c4553c"), 0.3), Vector3(PI / 2, 0, 0)); part(shot, tube(0.006, 0.006, 0.07, 8), Vector3(0, 0, -0.04), mat(Color("3a4348"), 0.4), Vector3(PI / 2, 0, 0)); part(shot, tube(0.018, 0.018, 0.006, 12), Vector3(0, 0, -0.075), mat(Color("3a4348"), 0.4), Vector3(PI / 2, 0, 0)); part(shot, tube(0.003, 0.002, 0.05, 6), Vector3(0, 0, 0.115), grip, Vector3(PI / 2, 0, 0))
	var bottle := Node3D.new(); bottle.name = "bottle"; grip2.add_child(bottle); part(bottle, tube(0.026, 0.026, 0.085, 14), Vector3.ZERO, mat(Color("f1efe6"), 0.35)); part(bottle, tube(0.012, 0.024, 0.024, 12), Vector3(0, -0.054, 0), mat(Color("4f8fb0"), 0.4))
	var line := MeshInstance3D.new(); line.name = "line"; line.mesh = tube(0.007, 0.007, 1.0, 8); line.material_override = mat(Color("dfe8ea"), 0.35); grip2.add_child(line)
	var fine := Node3D.new(); fine.name = "tool"; grip2.add_child(fine); part(fine, tube(0.006, 0.006, 0.13, 8), Vector3(0, 0, 0.03), grip, Vector3(PI / 2, 0, 0)); part(fine, tube(0.009, 0.009, 0.05, 8), Vector3(0, 0, -0.03), grip, Vector3(PI / 2, 0, 0))
	for c in grip2.get_children(): c.visible = false
	return root
## What makes each rival's boss easy to recognise.
static func _boss(head: Node3D, look: String, c: Color, hair: Color) -> void:
	var lip := mat(Color("a4584c") if look in ["bun", "bob", "scarf"] else Color("8d5644"), 0.55); var brow := mat(hair.darkened(0.1), 0.8)
	if look != "beard": part(head, ball(0.012), Vector3(0, -0.040, 0.0795), lip, Vector3.ZERO, Vector3(1.35, 0.32, 0.60))
	if look != "shades": for x in [-0.029, 0.029]: part(head, ball(0.0095), Vector3(x, 0.006, 0.0690), mat(Color("efeae2"), 0.3), Vector3.ZERO, Vector3(1.05, 0.62, 0.60)); part(head, ball(0.0056), Vector3(x + 0.001, 0.006, 0.0728), mat(Color("1d1512"), 0.2), Vector3.ZERO, Vector3(1.0, 1.0, 0.60))
	for x in [-0.029, 0.029]: part(head, box(0.026, 0.0045, 0.006), Vector3(x, 0.027, 0.0735), brow, Vector3(0, 0, -x * 4.0 if look != "bun" else x * 5.0))
	var h := Look.surf("cloth", hair, {"per": 0.2, "rough": 0.6}); var gold := mat(Color("d7a93a"), 0.25, 0.1); var dark := mat(Color("15171a"), 0.15)
	match look:
		"bun":
			part(head, ball(0.082), Vector3(0, 0.032, -0.016), h, Vector3.ZERO, Vector3(1.0, 0.98, 1.02)); part(head, ball(0.040), Vector3(0, 0.118, -0.030), h)
			for x in [-0.082, 0.082]: part(head, ball(0.012), Vector3(x, -0.028, 0.004), gold)
			part(head, tube(0.062, 0.070, 0.016, 24), Vector3(0, -0.112, 0.006), gold)
		"beard":
			part(head, ball(0.079), Vector3(0, 0.026, -0.018), h, Vector3.ZERO, Vector3(1.0, 0.96, 1.0)); part(head, ball(0.042), Vector3(0, -0.070, 0.050), h, Vector3.ZERO, Vector3(0.95, 1.15, 0.70)); var straw := Look.surf("cloth", Color("c4a874"), {"per": 0.16, "bump": 1.4}); part(head, tube(0.175, 0.072, 0.050, 28), Vector3(0, 0.060, -0.010), straw, Vector3(-0.14, 0, 0)); part(head, tube(0.072, 0.006, 0.050, 24), Vector3(0, 0.108, -0.017), straw, Vector3(-0.14, 0, 0))
		"bob":
			part(head, ball(0.088), Vector3(0, 0.026, -0.020), h, Vector3.ZERO, Vector3(1.02, 0.98, 1.0))
			for x in [-0.070, 0.070]: part(head, ball(0.034), Vector3(x, -0.040, -0.002), h, Vector3.ZERO, Vector3(0.75, 1.9, 1.35))
		"shades":
			part(head, ball(0.081), Vector3(0, 0.032, -0.018), h, Vector3.ZERO, Vector3(1.0, 0.94, 1.06))
			for x in [-0.030, 0.030]: part(head, box(0.046, 0.026, 0.012), Vector3(x, 0.004, 0.078), dark)
			part(head, box(0.014, 0.006, 0.010), Vector3(0, 0.010, 0.080), dark)
			for x in [-0.062, 0.062]: part(head, box(0.006, 0.008, 0.070), Vector3(x, 0.008, 0.044), dark)
		"lab":
			part(head, ball(0.080), Vector3(0, 0.030, -0.016), h, Vector3.ZERO, Vector3(1.0, 0.95, 1.04))
			for x in [-0.030, 0.030]: var ring := TorusMesh.new(); ring.inner_radius = 0.017; ring.outer_radius = 0.0215; ring.rings = 20; ring.ring_segments = 8; part(head, ring, Vector3(x, 0.004, 0.080), dark, Vector3(PI / 2, 0, 0))
			part(head, box(0.016, 0.004, 0.006), Vector3(0, 0.006, 0.081), dark)
		"scarf":
			var cloth := Look.surf("cloth", Color("a8453a"), {"per": 0.22}); part(head, ball(0.090), Vector3(0, 0.022, -0.020), cloth, Vector3.ZERO, Vector3(1.0, 1.02, 0.98)); part(head, ball(0.026), Vector3(0, -0.088, 0.048), cloth, Vector3.ZERO, Vector3(1.6, 0.9, 0.9))
## A filled sack: a pillow with pinched corners.
static func sack() -> Mesh:
	if not _cache.has("sack"):
		var rings := []; for i in 13: var t := i / 12.0 * 2.0 - 1.0; var f := pow(1.0 - pow(absf(t), 3.2), 0.5); rings.append([t * 0.24, 0.0, 0.035 + 0.125 * f, 0.014 + 0.078 * f])
		_cache["sack"] = loft(rings, 18, func(_v, _a, _t): return Color.WHITE)
	return _cache["sack"]

## A tray of disinfectant to step through.
static func boot_bath(flat: bool) -> Node3D:
	var n := Node3D.new(); n.rotation.y = 0.0 if flat else PI / 2; var rim := mat(Color("23282b"), 0.7); part(n, box(0.74, 0.03, 0.42), Vector3(0, 0.015, 0), rim)
	for z in [-0.20, 0.20]: part(n, box(0.74, 0.065, 0.03), Vector3(0, 0.032, z), rim)
	for x in [-0.36, 0.36]: part(n, box(0.03, 0.065, 0.42), Vector3(x, 0.032, 0), rim)
	var w := StandardMaterial3D.new(); w.albedo_color = Color("3f7f86"); w.roughness = 0.06; w.metallic = 0.1; part(n, box(0.70, 0.012, 0.38), Vector3(0, 0.044, 0), w); return n

# ---------------------------------------------------------------- lorry
static func lorry(kind: String) -> Node3D:
	var n := Node3D.new(); var cab := Look.paint(Color("6b2621") if kind == "market" else Color("2f4a68") if kind == "pigs" else Color("8a6a2e"), 0.55); var dark := mat(Color("26272a"), 0.7); var steel := Look.steel()
	var glass := StandardMaterial3D.new(); glass.albedo_color = Color("1c262b"); glass.roughness = 0.08; glass.metallic = 0.3
	for z in [-0.34, 0.34]: part(n, box(3.5, 0.13, 0.08), Vector3(-0.05, 0.42, z), dark)
	part(n, box(0.98, 0.52, 1.12), Vector3(-1.45, 0.72, 0), cab); part(n, box(0.86, 0.50, 1.04), Vector3(-1.40, 1.20, 0), cab); part(n, box(0.80, 0.34, 1.06), Vector3(-1.40, 1.23, 0), glass); part(n, box(0.05, 0.38, 0.94), Vector3(-1.835, 1.20, 0), glass, Vector3(0, 0, -0.10)); part(n, box(0.88, 0.05, 1.08), Vector3(-1.40, 1.46, 0), cab)
	part(n, box(0.10, 0.17, 1.16), Vector3(-1.96, 0.47, 0), steel); part(n, box(0.04, 0.16, 0.60), Vector3(-1.95, 0.72, 0), dark)
	for z in [-0.43, 0.43]: part(n, tube(0.075, 0.075, 0.04, 16), Vector3(-1.945, 0.72, z), mat(Color("f3ecd2"), 0.15, 0.3), Vector3(0, 0, PI / 2)); part(n, box(0.03, 0.22, 0.10), Vector3(-1.72, 1.20, z * 1.52), dark)
	part(n, box(2.42, 0.08, 1.14), Vector3(0.45, 0.55, 0), Look.wood())
	if kind == "feed":
		for z in [-0.55, 0.55]: part(n, box(2.42, 0.28, 0.04), Vector3(0.45, 0.72, z), cab)
		var cloth := Look.surf("cloth", Color("b89f74"), {"per": 0.5}); for i in 12: part(n, sack(), Vector3(-0.42 + (i % 4) * 0.58, 0.72 + (i / 8) * 0.15 + (0.15 if i % 8 > 3 else 0.0), -0.26 if (i / 4) % 2 else 0.26), cloth, Vector3(0, PI / 2 + sin(i * 2.0) * 0.12, 0), Vector3.ONE * 1.15)
	else:
		for i in 8: for z in [-0.54, 0.54]: part(n, box(0.045, 0.95, 0.045), Vector3(-0.72 + i * 0.335, 1.06, z), steel)
		for y in [0.70, 0.90, 1.12, 1.36]: for z in [-0.54, 0.54]: part(n, box(2.42, 0.075 if y < 1.3 else 0.05, 0.025), Vector3(0.45, y, z), cab if y < 0.8 else steel)
		for x in [-0.74, 1.64]: for y in [0.70, 0.90, 1.12, 1.36]: part(n, box(0.025, 0.075, 1.08), Vector3(x, y, 0), steel)
		part(n, box(2.48, 0.035, 1.18), Vector3(0.45, 1.55, 0), Look.sheet(Color("c9ccc9")))
	for x in [-1.40, 0.80, 1.36]:
		for z in [-0.48, 0.48]: part(n, tube(0.255, 0.255, 0.17, 26), Vector3(x, 0.255, z), mat(Color("1b1a1a"), 0.95), Vector3(PI / 2, 0, 0)); part(n, tube(0.14, 0.14, 0.18, 18), Vector3(x, 0.255, z), steel, Vector3(PI / 2, 0, 0)); part(n, tube(0.045, 0.045, 0.20, 10), Vector3(x, 0.255, z), dark, Vector3(PI / 2, 0, 0))
	return n

# ---------------------------------------------------------------- pens and rooms
static func pipe(n: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	var d := b - a; var up := Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.RIGHT; var o := part(n, tube(r, r, d.length(), 10), (a + b) / 2.0, m); o.basis = Basis.looking_at(d, up) * Basis(Vector3.RIGHT, PI / 2); return o
static func _floor(kind: String) -> Material:
	if modern and kind in ["staff", "office", "feed", "vet", "surgery"]: return Look.clean(Color("9da6a8") if not kind in ["vet", "surgery"] else Color("c9d3d3"), {"keep": 0.0, "cover": 0.0, "grime": 0.0, "bump": 0.02})
	match kind:
		"grow", "boar", "quarantine": return Look.surf("straw", Color("b9b2a6"), {"per": 1.15, "keep": 0.0, "cover": 0.35})
		"mother": return Look.surf("straw", Color("cfc8ba"), {"per": 1.15, "keep": 0.0, "cover": 0.2})
		"vet", "surgery": return Look.surf("tile", Color.WHITE, {"per": 1.6, "keep": 0.0, "cover": 0.0})
		"staff", "office": return Look.surf("planks", Color("c9a988") if kind == "staff" else Color("a88c74"), {"per": 1.3, "keep": 0.0, "cover": 0.0, "rough": 0.75})
	return Look.surf("concrete", Color("c9c4ba"), {"per": 2.6, "keep": 0.0, "cover": 0.0})
static func room(farm, r) -> Node3D:
	var n := Node3D.new(); var pen: bool = r.kind in ["grow", "mother", "boar"]; var w := float(r.w); var h := float(r.h); var c := Vector3(r.x + w / 2.0, 0, r.y + h / 2.0)
	part(n, box(w + 0.10, 0.07, h + 0.10), c + Vector3(0, -0.012, 0), Look.concrete(Color("b5b0a6")))
	part(n, box(w - 0.10, 0.05, h - 0.10), c + Vector3(0, 0.012, 0), _floor(r.kind))
	if pen or r.kind == "quarantine": _litter(n, r)
	var tall := 0.62 if pen else 1.05
	for side in 4:
		var horiz := side % 2 == 0; var len := w if horiz else h; var at: Vector3
		match side:
			0: at = Vector3(c.x, 0, r.y + h - 0.06)
			1: at = Vector3(r.x + 0.06, 0, c.z)
			2: at = Vector3(c.x, 0, r.y + 0.06)
			_: at = Vector3(r.x + w - 0.06, 0, c.z)
		if side != r.side: _wall(n, at, len, horiz, tall, r, pen); continue
		var gate: float = (r.door[0] + 0.5) if horiz else (r.door[1] + 0.5); var a0: float = r.x if horiz else r.y; var a1 := a0 + len
		for seg in [[a0, gate - 0.45], [gate + 0.45, a1]]:
			var sl: float = seg[1] - seg[0]
			if sl > 0.05: _wall(n, Vector3((seg[0] + seg[1]) / 2.0, 0, at.z) if horiz else Vector3(at.x, 0, (seg[0] + seg[1]) / 2.0), sl, horiz, tall, r, pen)
		var hinge := Node3D.new(); hinge.name = "Gate"; hinge.position = Vector3(gate - 0.43, 0, at.z) if horiz else Vector3(at.x, 0, gate - 0.43); hinge.rotation.y = 0.0 if horiz else -PI / 2; n.add_child(hinge); hinge.set_meta("shut", hinge.rotation.y)
		var g := Look.steel(Color("d5d8d6")); for x in [0.03, 0.83]: pipe(hinge, Vector3(x, 0.10, 0), Vector3(x, 0.74, 0), 0.020, g)
		for y in [0.12, 0.27, 0.42, 0.57, 0.72]: pipe(hinge, Vector3(0.03, y, 0), Vector3(0.83, y, 0), 0.015, g)
		pipe(hinge, Vector3(0.05, 0.13, 0.016), Vector3(0.81, 0.71, 0.016), 0.012, g)
	if r.kind == "quarantine":
		# Tall sheet walls, a water drinker, and a red and white board on the gate post
		var red := Look.paint(Color("a3322b")); var white := Look.paint(Color("e9e8e2")); var gp := Vector3(r.door[0] + 0.5, 0, r.door[1] + 0.5) + Vector3(farm.SIDES[r.side].x * 0.52, 0, farm.SIDES[r.side].y * 0.52); var flat: bool = r.side % 2 == 0; var post := gp + (Vector3(0.62, 0, 0) if flat else Vector3(0, 0, 0.62))
		pipe(n, post, post + Vector3(0, 1.62, 0), 0.028, Look.steel()); var sign := Node3D.new(); sign.position = post + Vector3(farm.SIDES[r.side].x * 0.05, 1.42, farm.SIDES[r.side].y * 0.05); sign.rotation.y = 0.0 if flat else PI / 2; n.add_child(sign); part(sign, box(0.52, 0.34, 0.03), Vector3.ZERO, white); part(sign, box(0.52, 0.09, 0.034), Vector3(0, 0.125, 0), red); part(sign, box(0.20, 0.055, 0.036), Vector3(0, -0.045, 0), red); part(sign, box(0.055, 0.20, 0.036), Vector3(0, -0.045, 0), red)
		var bowl := _back(r, 0.45); part(n, box(1.0, 0.16, 0.34), bowl + Vector3(0, 0.10, 0), Look.steel()); part(n, box(0.92, 0.02, 0.27), bowl + Vector3(0, 0.175, 0), _wet())
	if pen:
		var tp: Vector2 = farm.trough_pos(r); var tl: float = farm.trough_len(r); var flat: bool = r.side % 2 == 0; var iron := Look.steel(Color("c4c8c6")); var t := Node3D.new(); t.position = Vector3(tp.x, 0.03, tp.y); t.rotation.y = 0.0 if flat else PI / 2; n.add_child(t)
		part(t, box(tl, 0.05, 0.40), Vector3(0, 0.045, 0), iron); for z in [-0.20, 0.20]: part(t, box(tl, 0.18, 0.022), Vector3(0, 0.11, z), iron, Vector3(signf(z) * 0.22, 0, 0)); pipe(t, Vector3(-tl / 2, 0.20, z * 1.1), Vector3(tl / 2, 0.20, z * 1.1), 0.013, iron)
		for x in [-tl / 2, tl / 2]: part(t, box(0.022, 0.18, 0.44), Vector3(x, 0.11, 0), iron)
		for i in int(tl / 0.42): var x := -tl / 2 + 0.42 * (i + 0.5); pipe(t, Vector3(x, 0.20, -0.21), Vector3(x, 0.20, 0.21), 0.008, iron)
		var food := part(n, box(tl - 0.03, 0.03, 0.37) if flat else box(0.37, 0.03, tl - 0.03), Vector3(tp.x, 0.16, tp.y), Look.surf("road", Color("f2c68a"), {"per": 0.7, "bump": 1.5, "keep": 0.0, "cover": 0.0})); food.name = "Food"
	elif r.kind == "feed":
		for i in 3: part(n, box(w - 0.6, 0.05, 0.12), Vector3(c.x, 0.06, r.y + 0.25 + i * 0.32 if r.side != 2 else r.y + h - 0.25 - i * 0.32), Look.wood())
		var sacks := Node3D.new(); sacks.name = "Sacks"; n.add_child(sacks); var cols := maxi(4, int((w - 0.5) / 0.52)); var cloth := [Look.surf("cloth", Color("bda67d"), {"per": 0.5, "cover": 0.0}), Look.surf("cloth", Color("a99168"), {"per": 0.5, "cover": 0.0})]
		for i in 30:
			var layer := i / 10; var col := i % 5; var back := (i % 10) / 5; var x: float = r.x + 0.45 + col * ((w - 0.9) / 4.0) + 0.06 * (layer % 2)
			part(sacks, sack(), Vector3(x, 0.15 + layer * 0.165, r.y + 0.40 + back * 0.52 if r.side != 2 else r.y + h - 0.40 - back * 0.52), cloth[i % 2], Vector3(0, (PI / 2 if layer % 2 else 0.0) + sin(i * 3.7) * 0.10, 0), Vector3(1.15, 1.05, 1.15))
	elif r.kind == "vet":
		var iron := Look.steel(Color("e4e8e8")); part(n, box(1.5, 0.05, 0.66), c + Vector3(0, 0.56, -0.2), iron); part(n, box(1.3, 0.03, 0.5), c + Vector3(0, 0.20, -0.2), iron)
		for x in [-0.70, 0.70]: for z in [-0.48, 0.08]: pipe(n, c + Vector3(x, 0.03, z), c + Vector3(x, 0.55, z), 0.018, iron)
		part(n, box(0.9, 0.04, 0.5), c + Vector3(-0.1, 0.60, -0.2), mat(Color("5d7f78"), 0.6)); part(n, tube(0.05, 0.05, 0.14, 12), c + Vector3(0.52, 0.66, -0.3), mat(Color("8a5a2c"), 0.2)); part(n, tube(0.035, 0.035, 0.10, 12), c + Vector3(0.62, 0.64, -0.15), mat(Color("d9dcdb"), 0.2))
		var back := _back(r, 0.35); part(n, box(0.7, 1.3, 0.42), back + Vector3(0.7, 0.68, 0), Look.paint(Color("dfe0db"))); for x in [0.53, 0.87]: part(n, box(0.31, 1.18, 0.02), back + Vector3(x, 0.69, 0.215), Look.paint(Color("e8e9e5"))); part(n, box(0.02, 0.16, 0.03), back + Vector3(x + (0.12 if x < 0.7 else -0.12), 0.72, 0.235), iron)
		part(n, box(0.16, 0.045, 0.012), back + Vector3(0.53, 1.10, 0.23), Look.paint(Color("a3322b"))); part(n, box(0.045, 0.16, 0.012), back + Vector3(0.53, 1.10, 0.23), Look.paint(Color("a3322b")))
	elif r.kind == "staff":
		part(n, tube(0.5, 0.5, 0.045, 30), c + Vector3(0, 0.50, 0), Look.surf("planks", Color("b98d68"), {"per": 1.0, "rough": 0.7})); part(n, tube(0.05, 0.05, 0.46, 12), c + Vector3(0, 0.26, 0), Look.wood(Color("9a7a60"))); part(n, tube(0.26, 0.22, 0.04, 18), c + Vector3(0, 0.05, 0), Look.wood(Color("9a7a60")))
		var clay := mat(Color("6b3a2a"), 0.35); part(n, ball(0.085), c + Vector3(0, 0.595, 0), clay, Vector3.ZERO, Vector3(1.1, 0.9, 1.1)); pipe(n, c + Vector3(0.07, 0.59, 0), c + Vector3(0.15, 0.64, 0), 0.012, clay); part(n, ball(0.018), c + Vector3(0, 0.68, 0), clay)
		for a in 4: var q := c + Vector3(cos(a * PI / 2 + 0.78), 0, sin(a * PI / 2 + 0.78)) * 0.85; part(n, tube(0.17, 0.17, 0.04, 20), q + Vector3(0, 0.33, 0), Look.wood(Color("b08a68"))); for b in 3: pipe(n, q + Vector3(cos(b * 2.09) * 0.11, 0.32, sin(b * 2.09) * 0.11), q + Vector3(cos(b * 2.09) * 0.15, 0.03, sin(b * 2.09) * 0.15), 0.016, Look.wood(Color("9a7a60")))
		for a in 4: part(n, tube(0.028, 0.034, 0.05, 12), c + Vector3(cos(a * PI / 2 + 0.78) * 0.32, 0.545, sin(a * PI / 2 + 0.78) * 0.32), mat(Color("d8d4c8"), 0.3))
	elif r.kind == "office":
		var oak := Look.surf("planks", Color("a37c5c"), {"per": 1.0, "rough": 0.7, "along": 1.0}); part(n, box(1.7, 0.045, 0.75), c + Vector3(0, 0.60, -0.1), oak); for x in [-0.62, 0.62]: part(n, box(0.40, 0.54, 0.65), c + Vector3(x, 0.31, -0.1), oak); for y in [0.16, 0.33, 0.50]: part(n, box(0.10, 0.015, 0.02), c + Vector3(x, y, 0.235), Look.steel())
		var black := mat(Color("1d1e20"), 0.5); part(n, box(0.60, 0.37, 0.03), c + Vector3(0, 0.90, -0.28), black); part(n, box(0.56, 0.32, 0.01), c + Vector3(0, 0.905, -0.262), mat(Color("6f9fb5"), 0.2, 0.5)); part(n, box(0.05, 0.12, 0.04), c + Vector3(0, 0.67, -0.29), black); part(n, box(0.40, 0.015, 0.14), c + Vector3(0, 0.63, -0.02), black)
		for i in 5: part(n, box(0.21, 0.006, 0.29), c + Vector3(0.58 + sin(i * 2.0) * 0.03, 0.628 + i * 0.006, 0.0), mat(Color("e6e2d6"), 0.9), Vector3(0, sin(i * 5.0) * 0.2, 0))
		var seat := mat(Color("33363b"), 0.8); part(n, box(0.46, 0.07, 0.44), c + Vector3(0, 0.42, 0.62), seat); part(n, box(0.44, 0.50, 0.06), c + Vector3(0, 0.72, 0.84), seat, Vector3(0.12, 0, 0)); part(n, tube(0.025, 0.025, 0.36, 10), c + Vector3(0, 0.22, 0.62), Look.steel()); for a in 5: pipe(n, c + Vector3(0, 0.08, 0.62), c + Vector3(cos(a * TAU / 5) * 0.24, 0.05, 0.62 + sin(a * TAU / 5) * 0.24), 0.014, black)
		if r.level < 2: _shelf(n, r, oak)
	elif r.kind == "biogas":
		var rad := minf(w, h) / 2.0 - 0.55; var o := c + Vector3(-0.15, 0, 0); part(n, tube(rad, rad, 0.72, 40), o + Vector3(0, 0.37, 0), Look.concrete(Color("c4c0b6"))); part(n, tube(rad + 0.03, rad + 0.03, 0.06, 40), o + Vector3(0, 0.72, 0), Look.steel()); part(n, ball(rad), o + Vector3(0, 0.72, 0), mat(Color("4a5a4c"), 0.6), Vector3.ZERO, Vector3(1.0, 0.62, 1.0))
		var gas := Look.paint(Color("b08a2c")); pipe(n, o + Vector3(rad + 0.05, 0.05, -rad * 0.6), o + Vector3(rad + 0.05, 1.45, -rad * 0.6), 0.032, gas); pipe(n, o + Vector3(rad + 0.05, 0.30, -rad * 0.6), o + Vector3(rad * 0.7, 0.30, -rad * 0.6), 0.032, gas); part(n, ball(0.07), o + Vector3(rad + 0.05, 1.53, -rad * 0.6), mat(Color("ff9a3c"), 0.5, 3.0), Vector3.ZERO, Vector3(0.7, 1.6, 0.7))
		for a in 3: pipe(n, o + Vector3(cos(a * 2.1 + 0.8) * rad, 0.03, sin(a * 2.1 + 0.8) * rad), o + Vector3(cos(a * 2.1 + 0.8) * rad, 0.75, sin(a * 2.1 + 0.8) * rad), 0.03, Look.steel())
	if not pen:
		var gp := Vector3(r.door[0] + 0.5, 0, r.door[1] + 0.5) + Vector3(farm.SIDES[r.side].x * 0.5, 0, farm.SIDES[r.side].y * 0.5); part(n, box(1.0, 0.13, 0.13) if r.side % 2 == 0 else box(0.13, 0.13, 1.0), gp + Vector3(0, 1.13, 0), Look.wood(Color("8a7058")) if not modern else Look.galv())
	return n
static func _shelf(n: Node3D, r, oak: Material) -> void:
	var shelf := _back(r, 0.25); part(n, box(1.6, 0.95, 0.30), shelf + Vector3(-0.35, 0.50, 0), oak); for y in [0.34, 0.66]: part(n, box(1.5, 0.27, 0.02), shelf + Vector3(-0.35, y, 0.148), mat(Color("241d18"), 0.9)); for i in 18: part(n, box(0.055, 0.21 + (i * 7 % 5) * 0.010, 0.05), shelf + Vector3(-1.06 + i * 0.080, y - 0.02, 0.165), mat([Color("7a2f2a"), Color("2f4d6b"), Color("a58b4c"), Color("47603d"), Color("d8d3c4")][(i * 3 + int(y * 10)) % 5], 0.8))
## Loose straw on top of the bed, drawn all at once.
static func _litter(n: Node3D, r) -> void:
	if not _cache.has("strand"): _cache["strand"] = box(0.26, 0.007, 0.009)
	var rr := RandomNumberGenerator.new(); rr.seed = r.id; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = _cache["strand"]; var count := int(r.w * r.h * 26); mm.instance_count = count
	for i in count:
		var edge := rr.randf() < 0.45; var x := rr.randf_range(0.18, r.w - 0.18); var z := rr.randf_range(0.18, r.h - 0.18)
		if edge and rr.randf() < 0.5: x = 0.16 + pow(rr.randf(), 2.5) * 0.5 if rr.randf() < 0.5 else r.w - 0.16 - pow(rr.randf(), 2.5) * 0.5
		elif edge: z = 0.16 + pow(rr.randf(), 2.5) * 0.5 if rr.randf() < 0.5 else r.h - 0.16 - pow(rr.randf(), 2.5) * 0.5
		var b := Basis(Vector3.UP, rr.randf() * TAU) * Basis(Vector3.FORWARD, rr.randf_range(-0.22, 0.22)) * Basis(Vector3.RIGHT, rr.randf() * 3.0); mm.set_instance_transform(i, Transform3D(b.scaled(Vector3(rr.randf_range(0.4, 1.25), 1, 1)), Vector3(r.x + x, rr.randf_range(0.040, 0.075), r.y + z))); mm.set_instance_color(i, Color("a08a5e").lerp(Color("cdb98c"), rr.randf()).darkened(rr.randf() * 0.35))
	var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _mats.has("strand"): var sm := StandardMaterial3D.new(); sm.vertex_color_use_as_albedo = true; sm.vertex_color_is_srgb = true; sm.roughness = 0.75; _mats["strand"] = sm
	m.material_override = _mats["strand"]; n.add_child(m)
static func _wall(n: Node3D, at: Vector3, len: float, horiz: bool, tall: float, r, pen: bool) -> void:
	var across := Vector3(1, 0, 0) if horiz else Vector3(0, 0, 1); var slab := func(l: float, y0: float, y1: float, thick: float, m: Material) -> void: part(n, box(l, y1 - y0, thick) if horiz else box(thick, y1 - y0, l), at + Vector3(0, (y0 + y1) / 2.0, 0), m)
	if pen:
		var base: Material = {"grow": Look.concrete(Color("cfcac0"), 0.9), "mother": Look.surf("brick", Color("e6dcd2"), {"per": 1.15, "keep": 0.0, "grime": 0.6}), "boar": Look.concrete(Color("aeb0a6"), 0.9)}[r.kind]
		slab.call(len, 0.0, 0.36, 0.12, base); slab.call(len + 0.02, 0.36, 0.395, 0.15, Look.concrete(Color("dad6cc"), 0.0)); var g := Look.steel(Color("d5d8d6")); var top := 0.76 if r.kind != "boar" else 0.92; var posts := maxi(1, int(round(len / 1.25)))
		for i in posts + 1: var x := (float(i) / posts - 0.5) * (len - 0.06); pipe(n, at + across * x + Vector3(0, 0.38, 0), at + across * x + Vector3(0, top + 0.02, 0), 0.021, g)
		for y in ([0.50, 0.63, 0.76] if r.kind != "boar" else [0.50, 0.64, 0.78, 0.92]): pipe(n, at - across * (len / 2.0) + Vector3(0, y, 0), at + across * (len / 2.0) + Vector3(0, y, 0), 0.0155, g)
		return
	if modern and r.kind != "biogas":
		slab.call(len, 0.0, 0.22, 0.14, Look.concrete(Color("b9b6ae"), 0.6)); slab.call(len, 0.22, tall, 0.10, Look.clean(Color("eceeec"), {"ribs": across * 24.0})); slab.call(len + 0.01, tall - 0.18, tall - 0.08, 0.115, Look.clean({"feed": Color("c78a24"), "staff": Color("6d7a80"), "vet": Color("a3322b"), "quarantine": Color("a3322b")}.get(r.kind, Color("2f5f8c")))); slab.call(len + 0.03, tall, tall + 0.035, 0.14, Look.galv()); return
	match r.kind:
		"feed": slab.call(len, 0.0, tall, 0.10, Look.surf("planks", Color("b7a48e"), {"per": 1.1, "keep": 0.0, "grime": 0.7}))
		"staff": slab.call(len, 0.0, tall, 0.12, Look.surf("brick", Color("e2d5ca"), {"per": 1.35, "keep": 0.0, "grime": 0.5}))
		"biogas": slab.call(len, 0.0, tall * 0.62, 0.12, Look.concrete(Color("b9b6ac"), 0.9))
		"quarantine": slab.call(len, 0.0, 0.30, 0.13, Look.concrete(Color("bdbab0"), 0.9)); slab.call(len, 0.30, tall * 0.88, 0.06, Look.sheet(Color("dfe5e4"), across))
		_: slab.call(len, 0.0, 0.30, 0.13, Look.concrete(Color("8d8b84"), 0.8)); slab.call(len, 0.30, tall, 0.115, Look.surf("concrete", Color("f6f1e4") * 1.35 if r.kind == "vet" else Color("e9d9b8") * 1.3, {"per": 3.4, "keep": 0.0, "bump": 0.4, "grime": 0.15}))
	var h := tall * 0.62 if r.kind == "biogas" else tall * 0.88 if r.kind == "quarantine" else tall; slab.call(len + 0.03, h, h + 0.055, 0.17, Look.concrete(Color("9a978f"), 0.0) if r.kind != "feed" else Look.wood(Color("94826e")))
## What a better level of a room adds: a steel frame, insulated walls, lights, solar panels, a silo.
static func upgrade(farm, r, n: Node3D) -> void:
	if r.level < 2: return
	var w := float(r.w); var h := float(r.h); var c := Vector3(r.x + w / 2.0, 0, r.y + h / 2.0); var steel := Look.steel(Color("d9dcda")); var smart: bool = r.level > 2; var trim := Look.paint(Color("4f6673") if smart else Color("5e6f5c"), 0.7)
	if r.kind in ["grow", "mother"]:
		var bays := maxi(2, int(round(w / 2.0))); var y := 1.72
		for i in bays + 1:
			var x: float = r.x + 0.05 + (w - 0.10) * i / float(bays)
			for z in [r.y + 0.05, r.y + h - 0.05]: if i in [0, bays] or z < c.z: part(n, box(0.10, y, 0.035), Vector3(x, y / 2, z - 0.035), steel); part(n, box(0.10, y, 0.035), Vector3(x, y / 2, z + 0.035), steel); part(n, box(0.03, y, 0.07), Vector3(x, y / 2, z), steel)
			part(n, box(0.055, 0.10, h), Vector3(x, y, c.z), steel); pipe(n, Vector3(x, y + 0.16, r.y + 0.05), Vector3(x, y + 0.16, r.y + h - 0.05), 0.016, steel)
			for j in int(h): pipe(n, Vector3(x, y + (0.03 if j % 2 else 0.16), r.y + j + 0.05), Vector3(x, y + (0.16 if j % 2 else 0.03), r.y + j + 0.95), 0.011, steel)
		for z in [r.y + 0.05, r.y + h - 0.05]: part(n, box(w, 0.12, 0.06), Vector3(c.x, y + 0.04, z), trim)
		part(n, box(w, 1.30, 0.06), Vector3(c.x, 1.05, r.y + 0.0), Look.sheet(Color("e6e8e4"))); part(n, box(w + 0.3, 0.03, 0.62), Vector3(c.x, y + 0.22, r.y + 0.10), Look.sheet(Color("b9beba") if smart else Color("8fa08c")), Vector3(0.10, 0, 0))
		if smart:
			var cell := StandardMaterial3D.new(); cell.albedo_color = Color("16243a"); cell.roughness = 0.12; cell.metallic = 0.55
			for i in int(w): part(n, box(0.92, 0.03, 0.56), Vector3(r.x + 0.5 + i, y + 0.36, r.y + 0.10), Look.steel(), Vector3(0.40, 0, 0)); part(n, box(0.88, 0.034, 0.52), Vector3(r.x + 0.5 + i, y + 0.362, r.y + 0.10), cell, Vector3(0.40, 0, 0)); for j in 5: part(n, box(0.006, 0.037, 0.52), Vector3(r.x + 0.20 + i + j * 0.15, y + 0.363, r.y + 0.10), Look.steel(), Vector3(0.40, 0, 0))
			for i in bays: part(n, box(0.80, 0.045, 0.09), Vector3(r.x + (i + 0.5) * w / bays, y - 0.03, r.y + 0.62), steel); part(n, box(0.74, 0.02, 0.05), Vector3(r.x + (i + 0.5) * w / bays, y - 0.055, r.y + 0.62), mat(Color("f6eedb"), 0.4, 0.6)); pipe(n, Vector3(r.x + (i + 0.5) * w / bays, y - 0.03, r.y + 0.62), Vector3(r.x + (i + 0.5) * w / bays, y + 0.20, r.y + 0.42), 0.008, steel)
			for k in ["line", "climate"]: var q := Node3D.new(); fitted(farm, r, k, q); n.add_child(q)
			if not n.has_node("Bot"): _bot(n, r)
	elif r.kind == "feed":
		var at := Vector3(r.x + w - 0.75, 0, r.y + (0.75 if r.side == 0 else h - 0.75)); var tin := Look.surf("steel", Color("e3e6e4"), {"metal": 0.5, "per": 2.0, "bump": 0.3, "ribs": Vector3(0, 70, 0)}); part(n, tube(0.55, 0.55, 2.0, 32), at + Vector3(0, 1.45, 0), tin); part(n, tube(0.56, 0.10, 0.42, 32), at + Vector3(0, 2.66, 0), steel); part(n, tube(0.12, 0.55, 0.42, 32), at + Vector3(0, 0.24, 0), steel)
		for a in 5: pipe(n, at + Vector3(cos(a * TAU / 5) * 0.56, 0, sin(a * TAU / 5) * 0.56), at + Vector3(cos(a * TAU / 5) * 0.56, 2.42, sin(a * TAU / 5) * 0.56), 0.022, steel)
		for x in [-0.10, 0.10]: pipe(n, at + Vector3(x, 0.2, 0.62), at + Vector3(x, 2.5, 0.62), 0.011, steel); 
		for i in 9: pipe(n, at + Vector3(-0.10, 0.4 + i * 0.24, 0.62), at + Vector3(0.10, 0.4 + i * 0.24, 0.62), 0.009, steel)
		if r.get("mill", false): _mill(n, Vector3(r.x + 0.8, 0, at.z), at, steel)
	else:
		part(n, box(w + 0.05, 0.10, 0.20), Vector3(c.x, 1.16, r.y + 0.06), trim); for x in [r.x + 0.10, r.x + w - 0.10]: pipe(n, Vector3(x, 0, r.y + 0.08), Vector3(x, 1.75, r.y + 0.08), 0.022, steel)
		part(n, box(w * 0.5, 0.34, 0.03), Vector3(c.x, 1.48, r.y + 0.06), Look.paint(Color("e7e6df"))); part(n, box(w * 0.5, 0.05, 0.035), Vector3(c.x, 1.33, r.y + 0.06), trim); part(n, box(0.72, 0.42, 0.30), Vector3(r.x + w - 0.6, 1.40, r.y + 0.12), Look.paint(Color("d9dad5"))); part(n, tube(0.14, 0.14, 0.02, 18), Vector3(r.x + w - 0.68, 1.40, r.y + 0.28), mat(Color("26282a"), 0.6), Vector3(PI / 2, 0, 0))
## Your own feed mill: a hopper over a grinder, a motor, a mixer drum, and the pipe that takes the feed to the silo.
static func _mill(n: Node3D, at: Vector3, silo: Vector3, steel: Material) -> void:
	var green := Look.paint(Color("3f6b52"), 0.5); var dark := mat(Color("26282a"), 0.6)
	for x in [-0.30, 0.30]: for z in [-0.26, 0.26]: pipe(n, at + Vector3(x, 0, z), at + Vector3(x, 1.02, z), 0.028, steel)
	part(n, box(0.52, 0.42, 0.44), at + Vector3(0, 0.62, 0), green); part(n, tube(0.44, 0.14, 0.42, 4), at + Vector3(0, 1.22, 0), Look.steel(), Vector3(0, PI / 4, 0)); part(n, tube(0.13, 0.13, 0.34, 20), at + Vector3(0.46, 0.60, 0), dark, Vector3(0, 0, PI / 2))
	part(n, tube(0.26, 0.26, 0.74, 28), at + Vector3(0.02, 0.27, 0), Look.steel(Color("dfe2e0")), Vector3(0, 0, PI / 2)); pipe(n, at + Vector3(0.2, 1.0, 0), at + Vector3(0.45, 2.55, 0), 0.055, steel); pipe(n, at + Vector3(0.45, 2.55, 0), silo + Vector3(0, 2.86, 0), 0.055, steel)
static func _bot(n: Node3D, r) -> void:
	var b := Node3D.new(); b.name = "Bot"; b.position = Vector3(r.x + 0.6, 0.04, r.y + 0.6); n.add_child(b); part(b, tube(0.24, 0.23, 0.13, 26), Vector3(0, 0.10, 0), Look.paint(Color("c9cbc6"), 0.6)); part(b, tube(0.13, 0.12, 0.04, 20), Vector3(0, 0.18, 0), mat(Color("23262a"), 0.35)); part(b, ball(0.022), Vector3(0, 0.205, 0.08), mat(Color("5fd08a"), 0.4, 2.0)); part(b, box(0.42, 0.06, 0.06), Vector3(0, 0.05, 0.21), mat(Color("1f1f20"), 0.9)); part(b, box(0.30, 0.05, 0.02), Vector3(0, 0.11, 0.225), mat(Color("b98f2a"), 0.6))
## Gear that belongs to the whole pen: a feed pipe over the trough, an air unit on the wall, a robot.
static func fitted(farm, r, kind: String, n: Node3D) -> void:
	var tp: Vector2 = farm.trough_pos(r); var tl: float = farm.trough_len(r); var flat: bool = r.side % 2 == 0; var out := -Vector2(farm.SIDES[r.side]); var steel := Look.steel(Color("dfe2e0"))
	match kind:
		"line":
			var d := Vector3(1, 0, 0) if flat else Vector3(0, 0, 1); var o := Vector3(tp.x, 0, tp.y); var y := 1.02; pipe(n, o - d * (tl / 2 + 0.1) + Vector3(0, y, 0), o + d * (tl / 2 + 0.1) + Vector3(0, y, 0), 0.034, steel)
			for i in 4: var q := o + d * ((i / 3.0 - 0.5) * tl * 0.86); part(n, tube(0.045, 0.075, 0.12, 14), q + Vector3(0, y - 0.09, 0), mat(Color("8f3b2c"), 0.6)); pipe(n, q + Vector3(0, y - 0.12, 0), q + Vector3(0, 0.26, 0), 0.022, mat(Color("cfd2cc"), 0.6))
			for e in [-1.0, 1.0]: pipe(n, o + d * e * (tl / 2) + Vector3(0, 0.03, 0), o + d * e * (tl / 2) + Vector3(0, y + 0.1, 0), 0.018, steel)
			var hop := o + Vector3(out.x, 0, out.y) * 0.16 - d * (tl / 2 - 0.1); part(n, box(0.40, 0.30, 0.34), hop + Vector3(0, y + 0.28, 0), steel); part(n, tube(0.05, 0.22, 0.18, 4), hop + Vector3(0, y + 0.06, 0), steel, Vector3(0, PI / 4, 0))
		"climate":
			var at := Vector3(r.x + r.w - 0.55, 0, r.y + 0.24) if r.side != 2 else Vector3(r.x + r.w - 0.55, 0, r.y + r.h - 0.24); part(n, box(0.80, 0.58, 0.32), at + Vector3(0, 0.98, 0), Look.paint(Color("d5d6d0"))); part(n, tube(0.215, 0.215, 0.02, 26), at + Vector3(-0.13, 0.98, 0.165), mat(Color("1e2022"), 0.7), Vector3(PI / 2, 0, 0))
			for i in 7: pipe(n, at + Vector3(-0.13 - 0.2 * sqrt(1.0 - pow((i - 3) / 3.6, 2)), 0.98 + (i - 3) * 0.058, 0.18), at + Vector3(-0.13 + 0.2 * sqrt(1.0 - pow((i - 3) / 3.6, 2)), 0.98 + (i - 3) * 0.058, 0.18), 0.005, steel)
			for i in 6: part(n, box(0.20, 0.012, 0.01), at + Vector3(0.24, 0.80 + i * 0.045, 0.165), mat(Color("6c6f6d"), 0.7))
			part(n, box(0.05, 0.02, 0.012), at + Vector3(0.28, 1.17, 0.166), mat(Color("63d98f"), 0.3, 1.6)); for x in [-0.3, 0.3]: part(n, box(0.04, 0.68, 0.04), at + Vector3(x, 0.35, 0), steel)
		"robot": pass
static func _back(r, inset: float) -> Vector3: return Vector3(r.x + r.w / 2.0, 0, r.y + inset if r.side != 2 else r.y + r.h - inset)

static func item(kind: String) -> Node3D:
	var n := Node3D.new(); var steel := Look.steel(Color("d5d8d6")); var black := mat(Color("242527"), 0.6)
	match kind:
		"lamp":
			pipe(n, Vector3(-0.36, 0, -0.36), Vector3(-0.36, 1.2, -0.36), 0.018, steel); pipe(n, Vector3(-0.36, 1.19, -0.36), Vector3(0.0, 1.19, -0.36), 0.014, steel); pipe(n, Vector3(0, 1.19, -0.36), Vector3(0, 1.05, -0.36), 0.005, black)
			part(n, tube(0.17, 0.05, 0.13, 26), Vector3(0, 1.0, -0.36), Look.steel(Color("c9a07a"))); part(n, ball(0.055), Vector3(0, 0.95, -0.36), mat(Color("ff7a3a"), 0.5, 3.0))
			var l := OmniLight3D.new(); l.position = Vector3(0, 0.85, -0.3); l.light_color = Color("ff8040"); l.light_energy = 0.55; l.omni_range = 1.9; n.add_child(l)
		"fan":
			part(n, tube(0.21, 0.19, 0.05, 24), Vector3(0, 0.05, 0), black); pipe(n, Vector3(0, 0.05, 0), Vector3(0, 0.82, 0), 0.022, steel); var hub := Node3D.new(); hub.name = "Head"; hub.position = Vector3(0, 0.84, 0); hub.rotation = Vector3(-0.2, 0.6, 0); n.add_child(hub)
			for z in [-0.07, 0.07]: for q in [0.32, 0.20]: var t := TorusMesh.new(); t.inner_radius = q - 0.008; t.outer_radius = q + 0.008; t.rings = 40; t.ring_segments = 8; part(hub, t, Vector3(0, 0, z), steel, Vector3(PI / 2, 0, 0))
			for i in 20: var a := i * TAU / 20; for z in [-0.07, 0.075]: pipe(hub, Vector3(cos(a) * 0.05, sin(a) * 0.05, z), Vector3(cos(a) * 0.32, sin(a) * 0.32, z), 0.0035, steel)
			part(hub, tube(0.085, 0.075, 0.16, 18), Vector3(0, 0, -0.15), black, Vector3(PI / 2, 0, 0)); var blades := Node3D.new(); blades.name = "Blades"; hub.add_child(blades); part(blades, ball(0.05), Vector3.ZERO, black)
			for i in 4: part(blades, box(0.13, 0.25, 0.008), Vector3(sin(i * PI / 2) * 0.16, cos(i * PI / 2) * 0.16, 0), Look.steel(), Vector3(0, 0.45, -i * PI / 2))
		"stove":
			var iron := mat(Color("2b2a2a"), 0.7); part(n, tube(0.24, 0.22, 0.48, 26), Vector3(0, 0.33, 0), iron); for y in [0.12, 0.56]: part(n, tube(0.26, 0.26, 0.035, 26), Vector3(0, y, 0), iron); pipe(n, Vector3(0, 0.55, -0.08), Vector3(0, 1.35, -0.08), 0.052, Look.steel(Color("8b8782"))); for a in 3: pipe(n, Vector3(cos(a * 2.1) * 0.17, 0.12, sin(a * 2.1) * 0.17), Vector3(cos(a * 2.1) * 0.21, 0.02, sin(a * 2.1) * 0.21), 0.018, iron)
			part(n, box(0.23, 0.20, 0.03), Vector3(0, 0.32, 0.225), iron); var fire := Node3D.new(); fire.name = "Fire"; n.add_child(fire); for i in 4: part(fire, box(0.17, 0.016, 0.012), Vector3(0, 0.27 + i * 0.034, 0.243), mat(Color("ff7a22"), 0.5, 4.0))
			var glow := OmniLight3D.new(); glow.position = Vector3(0, 0.5, 0.5); glow.light_color = Color("ff7a30"); glow.light_energy = 0.8; glow.omni_range = 2.4; fire.add_child(glow)
		"latch":
			part(n, box(0.15, 0.13, 0.10), Vector3(0.4, 0.45, 0), Look.steel(Color("c9a457"))); pipe(n, Vector3(0.18, 0.45, 0.03), Vector3(0.5, 0.45, 0.03), 0.013, steel); part(n, tube(0.018, 0.018, 0.012, 12), Vector3(0.4, 0.44, 0.052), black, Vector3(PI / 2, 0, 0))
		"straw":
			var rr := RandomNumberGenerator.new(); rr.seed = 9; part(n, ball(0.42), Vector3(0, 0.0, 0), Look.surf("straw", Color("e6dabd"), {"per": 0.9}), Vector3.ZERO, Vector3(1.0, 0.30, 0.9))
			for i in 46: var a := rr.randf() * TAU; var q := sqrt(rr.randf()) * 0.40; part(n, box(0.26, 0.007, 0.009), Vector3(cos(a) * q, 0.05 + 0.10 * (1.0 - q * 2.2), sin(a) * q), mat(Color("cdb27a") if i % 2 else Color("b3965c"), 0.8), Vector3(rr.randf_range(-0.3, 0.3), rr.randf() * TAU, rr.randf_range(-0.35, 0.35)))
		"ball":
			part(n, ball(0.15), Vector3(0, 0.19, 0), mat(Color("9c3b30"), 0.45)).name = "Ball"
		"shower":
			part(n, tube(0.46, 0.46, 0.012, 30), Vector3(0, 0.046, 0), _wet()); pipe(n, Vector3(-0.38, 0, 0), Vector3(-0.38, 1.3, 0), 0.02, steel); pipe(n, Vector3(-0.38, 1.29, 0), Vector3(0, 1.29, 0), 0.016, steel); part(n, tube(0.085, 0.03, 0.06, 20), Vector3(0, 1.25, 0), steel); part(n, tube(0.04, 0.04, 0.02, 14), Vector3(-0.38, 0.8, 0.03), mat(Color("9c3b30"), 0.5), Vector3(PI / 2, 0, 0))
		"plant":
			part(n, tube(0.12, 0.17, 0.26, 20), Vector3(0, 0.16, 0), Look.surf("brick", Color("e8c9b4"), {"per": 6.0})); part(n, tube(0.155, 0.155, 0.02, 20), Vector3(0, 0.285, 0), Look.surf("soil", Color("9a8a78"), {"per": 0.8}))
			for i in 14: var a := i * 2.4; var lean := 0.35 + (i % 4) * 0.16; part(n, leaf_card(), Vector3(sin(a) * 0.05, 0.27, cos(a) * 0.05), card("bamboo", Color("5f7d3c")), Vector3(0, a, 0) + Vector3(lean, 0, 0), Vector3.ONE * (0.55 + (i % 3) * 0.12))
	return n
static func _wet() -> Material:
	if not _mats.has("puddle"): var m := StandardMaterial3D.new(); m.albedo_color = Color("3b2c20"); m.roughness = 0.12; m.metallic_specular = 0.6; _mats["puddle"] = m
	return _mats["puddle"]
## A soft wisp of smell or steam that always faces the camera.
static func puff() -> StandardMaterial3D:
	if not _mats.has("puff"):
		var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0.55)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(0.5, Color(1, 1, 1, 0.22)); var t := GradientTexture2D.new(); t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(0.98, 0.5)
		var m := StandardMaterial3D.new(); m.albedo_texture = t; m.albedo_color = Color(0.40, 0.46, 0.16, 0.75); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.billboard_keep_scale = true; m.roughness = 1.0; m.proximity_fade_enabled = true; m.proximity_fade_distance = 0.3; _mats["puff"] = m
	return _mats["puff"]
## A see-through card for leaves, standing on its bottom edge.
static func leaf_card() -> Mesh:
	if not _cache.has("card"): var q := QuadMesh.new(); q.size = Vector2(1, 1); q.center_offset = Vector3(0, 0.5, 0); _cache["card"] = q
	return _cache["card"]
static func card(kind: String, c: Color) -> StandardMaterial3D:
	var key := kind + c.to_html()
	if not _mats.has(key): var m := StandardMaterial3D.new(); m.albedo_texture = Look.tex(kind + "_a"); m.albedo_color = c; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.4; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = 0.7; m.backlight_enabled = true; m.backlight = c * 0.5; _mats[key] = m
	return _mats[key]
static func cabbage() -> Node3D:
	var n := Node3D.new(); var a := Look.surf("hide", Color("8fae62") * 1.1, {"per": 0.35, "bump": 0.7}); var b := Look.surf("hide", Color("5d8246") * 1.1, {"per": 0.35, "bump": 0.7}); part(n, ball(0.13), Vector3(0, 0.13, 0), a, Vector3.ZERO, Vector3(1, 0.85, 1))
	for i in 11: var t := i * 2.4; var q := 0.13 + 0.05 * (i % 3); part(n, ball(0.14), Vector3(sin(t) * q, 0.075 + 0.02 * (i % 2), cos(t) * q), b if i % 3 else a, Vector3(cos(t) * 0.75, 0, -sin(t) * 0.75), Vector3(1.0, 0.16, 1.05))
	return n
static func muck() -> Node3D:
	var n := Node3D.new(); var m := Look.surf("soil", Color("5a4636"), {"per": 0.5, "rough": 0.45, "bump": 1.4, "cover": 0.4}); var rr := RandomNumberGenerator.new(); rr.seed = 3
	for i in 9: var a := i * 2.4; var q := 0.03 * sqrt(float(i)) * 1.1; part(n, ball(0.05), Vector3(cos(a) * q, 0.03 + 0.05 * (1.0 - i / 9.0), sin(a) * q), m, Vector3(rr.randf(), rr.randf() * 3.0, 0), Vector3(1.35, 0.85, 1.0))
	part(n, tube(0.17, 0.12, 0.015, 18), Vector3(0, 0.012, 0), _wet()); return n
