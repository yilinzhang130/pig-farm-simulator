extends RefCounted
## What the land around the yard looks like: a sign while it is for sale, then a fence with fields or a yard for barns inside.
const D = preload("res://scripts/data.gd")
const Web = preload("res://scripts/web.gd")
const Lang = preload("res://scripts/lang.gd")
static func T(s: String) -> String: return Lang.t(s)
const M = preload("res://scripts/models.gd")
const Look = preload("res://scripts/look.gd")
const Barn = preload("res://scripts/barnlook.gd")
## How each crop looks: [blades, height, spread, how wide, plants per tile, young, ripe]
const PLANTS := {"maize": [9, 1.15, 0.42, 3.2, 1.7, Color("4e7a2c"), Color("8c8a3a")], "rice": [8, 0.52, 0.20, 1.7, 4.5, Color("5f8f35"), Color("c9a640")], "greens": [15, 0.20, 0.26, 3.4, 2.6, Color("5b9040"), Color("4b8038")]}

static func ground(farm, k: String) -> Node3D:
	var n := Node3D.new(); n.name = "Ground_" + k; var q: Rect2 = Rect2(D.GROUND[k].rect); n.set_meta("k", k); n.set_meta("sig", sig(farm, k))
	if not farm.has_land(k): _sign(n, k); return n
	var barns: bool = not farm.rooms_on(k).is_empty(); var modern: bool = farm.s.mode == "modern"
	if D.GROUND[k].barns:
		var mid := Vector3(q.get_center().x, -0.035, q.get_center().y)
		if barns: M.part(n, M.box(q.size.x + 0.5, 0.06, q.size.y + 0.5), mid, Look.concrete(Color("c3c0b7"), 0.2) if modern else Look.surf("soil", Color("9a958c"), {"per": 2.4, "keep": 0.0, "bump": 0.8}))
		else: _furrows(n, q)
		_round(n, k, q, modern); _grid(n, q)
		if k == "south": _track(n, modern)
	var c: String = farm.s.land[k].crop; if c: _plants(n, k, q, c)
	return n
## What has to change before the picture is drawn again.
static func sig(farm, k: String) -> String: return "%s %s %s" % [farm.has_land(k), farm.rooms_on(k).is_empty(), farm.s.land.get(k, {}).get("crop", "")]
static func live(farm, n: Node3D) -> void: if n.has_meta("mat"): (n.get_meta("mat") as ShaderMaterial).set_shader_parameter("grow", farm.crop_part(n.get_meta("k")))

static func _sign(n: Node3D, k: String) -> void:
	var at: Vector3 = {"meadow": Vector3(-2.4, 0, 6.6), "south": Vector3(24.5, 0, 27.6), "terrace": Vector3(25.0, 0, -3.0)}[k]; var wood := Look.wood(Color("a8957f")); var board := Look.paint(Color("e9e2cf"))
	for x in [-0.85, 0.85]: M.part(n, M.box(0.09, 1.55, 0.09), at + Vector3(x, 0.77, 0), wood)
	M.part(n, M.box(2.1, 0.86, 0.06), at + Vector3(0, 1.20, 0.05), board); M.part(n, M.box(2.2, 0.07, 0.16), at + Vector3(0, 1.67, 0.04), wood)
	for q in [[T("For sale or rent"), 1.36, 0.0036, Color("a3372a")], [D.GROUND[k].name, 1.06, 0.0026, Color("3a3f42")]]:
		var l := Label3D.new(); l.text = q[0]; l.font_size = 64; l.font = Barn.font; l.pixel_size = q[2]; l.modulate = q[3]; l.outline_size = 0; l.position = at + Vector3(0, q[1], 0.09); l.shaded = false; l.double_sided = false; n.add_child(l)
## Ploughed land, with a ridge for every row.
static func _furrows(n: Node3D, q: Rect2) -> void:
	var mid := Vector3(q.get_center().x, 0, q.get_center().y); M.part(n, M.box(q.size.x + 0.5, 0.06, q.size.y + 0.5), mid + Vector3(0, -0.035, 0), Look.surf("soil", Color("8a8884"), {"per": 1.6, "keep": 0.0, "bump": 1.3})); var m := Look.surf("soil", Color("74726e"), {"per": 1.2, "keep": 0.0, "bump": 1.5})
	for i in int(q.size.y): var o := M.part(n, M.tube(0.34, 0.34, q.size.x - 0.4, 14), Vector3(mid.x, -0.02, q.position.y + i + 0.5), m, Vector3(0, 0, PI / 2), Vector3(0.36, 1, 1)); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
## The fence. The side towards your own yard stays open.
static func _round(n: Node3D, k: String, q: Rect2, modern: bool) -> void:
	var a := q.grow(0.35); var y0 := a.position.y; var y1 := a.end.y; var x0 := a.position.x; var x1 := a.end.x; var runs := []
	if k == "meadow": runs = [[Vector3(-0.35, 0, y0), Vector3(x0, 0, y0)], [Vector3(x0, 0, y0), Vector3(x0, 0, y1)], [Vector3(x0, 0, y1), Vector3(-0.35, 0, y1)]]
	else: runs = [[Vector3(x0, 0, y0), Vector3(18.8, 0, y0)], [Vector3(22.2, 0, y0), Vector3(x1, 0, y0)], [Vector3(x0, 0, y0), Vector3(x0, 0, y1)], [Vector3(x0, 0, y1), Vector3(x1, 0, y1)], [Vector3(x1, 0, y0), Vector3(x1, 0, y1)]]
	if modern: Barn.fence(n, load("res://scripts/scenery.gd").net_mat(), runs); return
	var c := Look.wood(Color("a8957f"))
	for e in runs:
		var d: Vector3 = e[1] - e[0]; var many := maxi(1, roundi(d.length() / 2.0)); var turn := Vector3(0, atan2(-d.z, d.x), 0)
		for i in many + 1: M.part(n, M.tube(0.062, 0.055, 0.95, 9), e[0] + d * i / many + Vector3(0, 0.44, 0), c)
		for y in [0.32, 0.55, 0.78]: M.part(n, M.box(d.length(), 0.085, 0.028), (e[0] + e[1]) / 2.0 + Vector3(0, y, 0), c, turn)
## Across the lane to the south field: a track, two gate posts and a boot bath, because the two sides never mix.
static func _track(n: Node3D, modern: bool) -> void:
	M.part(n, M.box(2.9, 0.06, 4.3), Vector3(20.5, -0.012, 24.95), Look.concrete(Color("bdb8ae"), 0.8) if modern else Look.surf("soil", Color("a39d92"), {"per": 1.8, "keep": 0.0, "bump": 0.7}))
	for x in [18.85, 22.15]: M.part(n, M.box(0.16, 1.5, 0.16), Vector3(x, 0.75, 26.65), Look.wood(Color("9c8468"))); M.part(n, M.box(0.20, 0.06, 0.20), Vector3(x, 1.52, 26.65), Look.steel())
	var b := M.boot_bath(not modern); b.position = Vector3(20.5, 0.02, 25.9); n.add_child(b)
## Lines between the tiles, seen while you build.
static func _grid(n: Node3D, q: Rect2) -> void:
	var m := ShaderMaterial.new(); m.shader = Web.shade(Shader.new(), "shader_type spatial;render_mode unshaded,cull_disabled,depth_draw_never;varying vec3 wp;void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}void fragment(){vec2 z=abs(fract(wp.xz)-.5);float l=smoothstep(.470,.492,max(z.x,z.y));ALBEDO=vec3(.95,.92,.80);ALPHA=l*.42;}")
	var g := MeshInstance3D.new(); g.name = "Grid"; var p := PlaneMesh.new(); p.size = q.size; g.mesh = p; g.position = Vector3(q.get_center().x, 0.10, q.get_center().y); g.material_override = m; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.visible = false; n.add_child(g)
## Rows of young plants. One number in the material makes them all grow together.
static func _plants(n: Node3D, k: String, q: Rect2, c: String) -> void:
	var S = load("res://scripts/scenery.gd"); var look: Array = PLANTS[c]; var m: ShaderMaterial = S._blades("", "grass"); var r := RandomNumberGenerator.new(); r.seed = 77; var spots := []
	Web.shade(m.shader, m.shader.get_meta("raw").replace("varying float t;", "uniform float grow=0.0;uniform vec4 young:source_color;uniform vec4 ripe:source_color;varying float t;").replace("{t=UV.y;", "{t=UV.y;VERTEX*=vec3(mix(.30,1.0,grow),mix(.10,1.0,grow),mix(.30,1.0,grow));").replace("float sw=smoothstep(.1,.9,snow)", "c=mix(young.rgb,ripe.rgb,smoothstep(.72,1.0,grow))*mix(.40,1.10,t)*mix(.8,1.15,k);float sw=smoothstep(.1,.9,snow)"))
	m.set_shader_parameter("young", look[5]); m.set_shader_parameter("ripe", look[6]); n.set_meta("mat", m)
	if k == "terrace":
		var part: float = clampf(look[4] / 5.0, 0.34, 0.85); for p in S.rows: if r.randf() < part: spots.append(p)
	else:
		for i in int(q.size.y): for j in int(q.size.x * look[4] * 0.9): spots.append(Vector3(q.position.x + 0.4 + j / (look[4] * 0.9) + r.randf_range(-0.06, 0.06), 0.06, q.position.y + i + 0.5 + r.randf_range(-0.07, 0.07) + (0.16 if j % 2 and c == "rice" else 0.0)))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = S._tuft(look[0], look[1], look[2] / look[3], 6); mm.instance_count = spots.size()
	for i in spots.size(): var u := r.randf_range(0.85, 1.15); mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(u * look[3], u, u * look[3])), spots[i]))
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(o)
