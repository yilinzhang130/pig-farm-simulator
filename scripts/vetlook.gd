extends RefCounted
## How medicine looks: the surgery room, green drapes and screens, and a lump where a pig has a hernia. Nothing bloody, ever.
const M = preload("res://scripts/models.gd")
const Look = preload("res://scripts/look.gd")
const GREEN := Color("4f8478")

static func _cloth(c := GREEN) -> Material: return Look.surf("cloth", c, {"per": 0.35, "cover": 0.0, "keep": 0.0})
static func theatre(farm, r, n: Node3D) -> void:
	var at: Vector2 = farm.table_spot(r); var t := Node3D.new(); t.position = Vector3(at.x, 0, at.y); n.add_child(t); var iron := Look.steel(Color("e4e8e8")); var white := Look.clean(Color("e6e9e8")); var dark := M.mat(Color("2a2f33"), 0.5)
	# The table: a steel top with a mat, on one thick leg
	M.part(t, M.box(1.72, 0.045, 0.74), Vector3(0, 0.475, 0), iron); M.part(t, M.box(1.64, 0.04, 0.66), Vector3(0, 0.51, 0), _cloth(Color("6f9f93"))); M.part(t, M.box(0.30, 0.42, 0.26), Vector3(0, 0.25, 0), white); M.part(t, M.box(0.9, 0.06, 0.5), Vector3(0, 0.05, 0), dark)
	for z in [-0.385, 0.385]: M.pipe(t, Vector3(-0.8, 0.44, z), Vector3(0.8, 0.44, z), 0.014, iron)
	# The lamp, on an arm from a post behind the table
	var post := Vector3(-1.02, 0, -0.62); M.pipe(t, post, post + Vector3(0, 1.72, 0), 0.030, white); M.pipe(t, post + Vector3(0, 1.70, 0), Vector3(-0.10, 1.70, -0.18), 0.022, white); M.pipe(t, Vector3(-0.10, 1.70, -0.18), Vector3(-0.06, 1.58, -0.12), 0.018, white)
	var lamp := Node3D.new(); lamp.position = Vector3(-0.06, 1.55, -0.12); lamp.rotation = Vector3(0.12, 0, 0); t.add_child(lamp); M.part(lamp, M.tube(0.25, 0.20, 0.07, 28), Vector3.ZERO, white); M.part(lamp, M.tube(0.20, 0.20, 0.012, 28), Vector3(0, -0.040, 0), M.mat(Color("fff6dc"), 0.3, 1.6))
	var glow := OmniLight3D.new(); glow.name = "Glow"; glow.position = Vector3(-0.05, 1.32, -0.05); glow.omni_range = 2.1; glow.light_energy = 0.0; glow.light_color = Color("fff3d8"); glow.shadow_enabled = false; t.add_child(glow)
	# The trolley with instruments under a cloth, and a drip
	var o := Vector3(1.12, 0, -0.52); for x in [-0.2, 0.2]: for z in [-0.14, 0.14]: M.pipe(t, o + Vector3(x, 0.05, z), o + Vector3(x, 0.56, z), 0.012, iron)
	M.part(t, M.box(0.46, 0.02, 0.34), o + Vector3(0, 0.56, 0), iron); M.part(t, M.box(0.46, 0.02, 0.34), o + Vector3(0, 0.24, 0), iron); M.part(t, M.box(0.40, 0.012, 0.28), o + Vector3(0, 0.576, 0), _cloth())
	for i in 4: M.part(t, M.box(0.014, 0.010, 0.17), o + Vector3(-0.12 + i * 0.07, 0.590, 0.0), iron, Vector3(0, 0.06 * i, 0))
	M.part(t, M.tube(0.05, 0.06, 0.04, 16), o + Vector3(0.13, 0.27, 0), white); M.pipe(t, Vector3(0.98, 0, 0.30), Vector3(0.98, 1.42, 0.30), 0.013, iron); M.part(t, M.box(0.12, 0.17, 0.035), Vector3(0.98, 1.27, 0.30), M.mat(Color("d8ecf0"), 0.15)); M.pipe(t, Vector3(0.98, 1.18, 0.30), Vector3(0.78, 0.62, 0.16), 0.006, white)
	# A monitor with a heartbeat
	var s := Node3D.new(); s.position = post + Vector3(0.10, 1.06, 0.12); s.rotation.y = 0.5; t.add_child(s); M.part(s, M.box(0.36, 0.26, 0.05), Vector3.ZERO, dark); M.part(s, M.box(0.32, 0.21, 0.01), Vector3(0, 0, 0.026), M.mat(Color("12201f"), 0.3))
	var line := M.mat(Color("63e0a0"), 0.3, 1.4); var pts := [[-0.14, 0.0], [-0.06, 0.0], [-0.03, 0.06], [0.0, -0.05], [0.03, 0.0], [0.14, 0.0]]; for i in 5: M.pipe(s, Vector3(pts[i][0], pts[i][1], 0.033), Vector3(pts[i + 1][0], pts[i + 1][1], 0.033), 0.004, line)
	# Two places to recover: rubber mats, straw and a heat lamp
	for z in [r.y + 0.75, r.y + r.h - 0.75]:
		var bed := Vector3(r.x + r.w - 0.75, 0, z); M.part(n, M.box(1.0, 0.035, 0.80), bed + Vector3(0, 0.055, 0), M.mat(Color("3f4a4c"), 0.9)); M.part(n, M.box(0.88, 0.03, 0.68), bed + Vector3(0, 0.078, 0), Look.surf("straw", Color("cfc8ba"), {"per": 0.8, "keep": 0.0, "cover": 0.0}))
	# A sink and a cupboard along the back wall
	var back := M._back(r, 0.30); M.part(n, M.box(1.1, 0.50, 0.38), back + Vector3(-0.15, 0.30, 0), white); M.part(n, M.box(1.14, 0.03, 0.42), back + Vector3(-0.15, 0.565, 0), iron); M.part(n, M.box(0.34, 0.02, 0.24), back + Vector3(0.10, 0.584, 0), dark); M.pipe(n, back + Vector3(0.10, 0.57, -0.14), back + Vector3(0.10, 0.76, -0.14), 0.012, iron); M.pipe(n, back + Vector3(0.10, 0.76, -0.14), back + Vector3(0.10, 0.74, -0.02), 0.012, iron)
	for x in [-0.42, 0.12]: M.part(n, M.box(0.03, 0.10, 0.02), back + Vector3(x, 0.36, 0.20), iron)

## A folded cloth over the middle of a pig that lies on its side. The head and the feet stay free.
static func drape() -> Node3D:
	var n := Node3D.new(); var c := _cloth(); M.part(n, M.ball(0.5), Vector3(0, 0.20, -0.02), c, Vector3.ZERO, Vector3(0.70, 0.58, 0.92)); M.part(n, M.box(0.72, 0.012, 0.86), Vector3(0, 0.05, -0.02), c); M.part(n, M.box(0.17, 0.02, 0.22), Vector3(0.0, 0.487, 0.02), _cloth(Color("d9e6e2"))); return n
## Two light screens, for an operation in the pen.
static func screens() -> Node3D:
	var n := Node3D.new(); var iron := Look.steel(Color("d5d8d6"))
	for q in [[Vector3(0.0, 0, 0.98), 0.0, 1.0], [Vector3(-0.72, 0, 0.10), PI / 2, 1.5]]:
		var s := Node3D.new(); s.position = q[0]; s.rotation.y = q[1]; n.add_child(s); var w: float = q[2]
		for x in [-w / 2, w / 2]: M.pipe(s, Vector3(x, 0.02, 0), Vector3(x, 0.86, 0), 0.014, iron); M.pipe(s, Vector3(x, 0.03, -0.14), Vector3(x, 0.03, 0.14), 0.014, iron)
		M.pipe(s, Vector3(-w / 2, 0.86, 0), Vector3(w / 2, 0.86, 0), 0.012, iron); M.part(s, M.box(w - 0.04, 0.62, 0.012), Vector3(0, 0.52, 0), _cloth())
	return n
## Drapes, screens and lumps for one pig, made when they are first needed.
static func dress(farm, p, o: Node3D) -> void:
	var t: float = farm.s.t; var sheet: bool = p.table or p.get("drape", 0.0) > t; var lump: bool = p.case == "hernia" and not sheet
	for q in [["Drape", sheet], ["Screens", sheet and not p.table], ["Lump", lump]]:
		var n: Node3D = o.get_node_or_null(q[0]) if q[0] != "Lump" else o.get_meta("lump") if o.has_meta("lump") else null
		if n == null and q[1]:
			n = drape() if q[0] == "Drape" else screens() if q[0] == "Screens" else MeshInstance3D.new(); n.name = q[0]
			if q[0] == "Lump": (n as MeshInstance3D).mesh = M.ball(0.075); (n as MeshInstance3D).material_override = Look.pig(p.breed, M.LOOK[p.breed]); o.get_child(0).add_child(n); o.set_meta("lump", n); n.position = Vector3(0, 0.235, -0.06); n.scale = Vector3(1.0, 1.05, 1.1)
			else: o.add_child(n)
		if n and q[0] != "Lump": n.visible = q[1]
	if o.has_meta("lump"): (o.get_meta("lump") as Node3D).visible = lump
