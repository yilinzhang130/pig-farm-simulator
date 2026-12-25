extends RefCounted
## The shower rooms at the barn doors: frosted walls, steam, and the barn's own clothes hanging outside. People come in from the yard and go out into the barn.
const D = preload("res://scripts/data.gd")
const M = preload("res://scripts/models.gd")
const Look = preload("res://scripts/look.gd")
const Barn = preload("res://scripts/barnlook.gd")
static var _bits := {}
static func T(t: String) -> String: return Barn.T(t)
static func glass() -> Material:
	if not _bits.has("glass"): var m := StandardMaterial3D.new(); m.albedo_color = Color(0.86, 0.93, 0.95, 0.62); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.roughness = 0.35; m.metallic_specular = 0.6; m.cull_mode = BaseMaterial3D.CULL_DISABLED; _bits.glass = m
	return _bits.glass
## A clean coverall on its hook.
static func _suit(n: Node3D, at: Vector3, c: Color) -> void:
	var m := Look.surf("cloth", c, {"per": 0.4}); M.part(n, M.box(0.105, 0.23, 0.045), at, m); for x in [-1.0, 1.0]: M.part(n, M.box(0.032, 0.21, 0.04), at + Vector3(x * 0.070, 0.005, 0), m, Vector3(0, 0, x * 0.10)); M.part(n, M.box(0.047, 0.28, 0.045), at + Vector3(x * 0.029, -0.245, 0), m)
	M.part(n, M.box(0.02, 0.05, 0.03), at + Vector3(0, 0.145, 0), Look.galv())
static func cabin(l: Dictionary, kind: String) -> Node3D:
	var root := Node3D.new(); root.position = Vector3(l.cab.x, 0, l.cab.y); var face: Vector2 = l.face; var steel := Look.galv(); var n := Node3D.new(); n.rotation.y = atan2(face.x, face.y); root.add_child(n)
	var band: Color = Barn.BAND[kind]; var wall := glass(); var white := Look.clean(Color("e6eae9"))
	M.part(n, M.box(0.98, 0.05, 0.98), Vector3(0, 0.03, 0), Look.clean(Color("c3cccd"), {"ribs": Vector3(40, 0, 0), "grime": 0.0})); M.part(n, M.tube(0.06, 0.06, 0.01, 16), Vector3(0, 0.060, 0), M.mat(Color("2b3033"), 0.4))
	for x in [-0.47, 0.47]:
		for z in [-0.44, 0.47]: M.part(n, M.box(0.045, 1.98, 0.045), Vector3(x, 0.99, z), steel)
		M.part(n, M.box(0.018, 1.22, 0.88), Vector3(x, 0.76, 0.015), wall); M.part(n, M.box(0.03, 0.03, 0.90), Vector3(x, 1.38, 0.015), steel); M.part(n, M.box(0.045, 0.045, 0.94), Vector3(x, 1.97, 0.015), steel)
	for z in [-0.44, 0.47]: M.part(n, M.box(0.98, 0.045, 0.045), Vector3(0, 1.97, z), steel)
	M.part(n, M.box(0.46, 1.22, 0.018), Vector3(0.24, 0.76, 0.47), wall); M.part(n, M.box(0.46, 0.03, 0.03), Vector3(0.24, 1.38, 0.47), steel)
	# The shower itself, on a pipe from the barn wall
	M.pipe(n, Vector3(0.0, 0.7, -0.44), Vector3(0.0, 1.88, -0.44), 0.016, steel); M.pipe(n, Vector3(0.0, 1.88, -0.44), Vector3(0.0, 1.88, -0.05), 0.016, steel); M.part(n, M.tube(0.12, 0.05, 0.05, 22), Vector3(0, 1.85, -0.05), steel); M.part(n, M.ball(0.03), Vector3(0.05, 0.95, -0.42), M.mat(Color("b23a30"), 0.4)); M.part(n, M.ball(0.03), Vector3(-0.05, 0.95, -0.42), M.mat(Color("2f6fa8"), 0.4))
	for i in 2: _suit(n, Vector3(0.13 + i * 0.21, 1.12, 0.53), band); for q in 2: M.part(n, M.box(0.05, 0.13, 0.07), Vector3(0.10 + i * 0.22 + q * 0.065, 0.09, 0.57), white); M.part(n, M.box(0.05, 0.05, 0.13), Vector3(0.10 + i * 0.22 + q * 0.065, 0.05, 0.60), white)
	Barn._merge(n)
	var door := Node3D.new(); door.name = "Door"; door.position = Vector3(-0.46, 0, 0.47); n.add_child(door); M.part(door, M.box(0.46, 1.22, 0.018), Vector3(0.235, 0.76, 0), wall); M.part(door, M.box(0.46, 0.03, 0.03), Vector3(0.235, 1.38, 0), steel); M.part(door, M.box(0.03, 0.16, 0.05), Vector3(0.42, 0.75, 0.02), steel); root.set_meta("door", door)
	# The word faces you, whichever way the door does
	var sign := Node3D.new(); sign.position = Vector3(0, 2.12, 0.49 if face.y > 0.0 else 0.0); root.add_child(sign); M.part(sign, M.box(0.98, 0.27, 0.035), Vector3.ZERO, Look.clean(band))
	var t := Label3D.new(); t.name = "Word"; t.text = T("Shower"); t.font_size = 64; t.font = Barn.font; t.pixel_size = 0.0031; t.modulate = Color("f4f5f2"); t.outline_size = 0; t.position = Vector3(0, 0, 0.022); t.double_sided = false; sign.add_child(t)
	var s := steam(0.30); s.position = Vector3(0, 1.0, 0); root.add_child(s); var w := water(); w.position = Vector3(0, 1.80, 0) + Vector3(-face.x, 0, -face.y) * 0.05; root.add_child(w); return root
static func steam(wide: float) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.name = "Steam"; p.amount = 26; p.lifetime = 1.5; p.emitting = false; var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(wide, 0.25, wide); m.direction = Vector3(0, 1, 0); m.spread = 16.0; m.initial_velocity_min = 0.35; m.initial_velocity_max = 0.8; m.gravity = Vector3(0.12, 0.10, 0); m.scale_min = 0.7; m.scale_max = 1.5
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(0.25, Color(1, 1, 1, 1)); var gt := GradientTexture1D.new(); gt.gradient = g; m.color_ramp = gt; p.process_material = m
	if not _bits.has("steam"): var q := QuadMesh.new(); q.size = Vector2(0.52, 0.52); var c: StandardMaterial3D = M.puff().duplicate(); c.albedo_color = Color(0.93, 0.96, 0.98, 0.42); c.vertex_color_use_as_albedo = true; c.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; c.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; q.material = c; _bits.steam = q
	p.draw_pass_1 = _bits.steam; return p
static func water() -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.name = "Water"; p.amount = 170; p.lifetime = 0.42; p.emitting = false; var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = 0.09; m.direction = Vector3(0, -1, 0); m.spread = 11.0; m.initial_velocity_min = 2.6; m.initial_velocity_max = 3.4; m.gravity = Vector3(0, -5, 0); p.process_material = m
	if not _bits.has("drop"): var q := QuadMesh.new(); q.size = Vector2(0.009, 0.10); var c := StandardMaterial3D.new(); c.albedo_color = Color(0.92, 0.97, 1.0, 0.42); c.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; c.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; c.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; q.material = c; _bits.drop = q
	p.draw_pass_1 = _bits.drop; return p
## Every frame: water and steam while somebody is in there, and the door while they come and go.
static func live(farm, n: Node3D, l: Dictionary, dt: float, stopped: bool) -> void:
	var on := false; var near := false
	for w in farm.s.staff + farm.guests():
		var d := Vector2(w.x, w.y).distance_to(l.cab); if d < 0.25 and farm.in_shower(w): on = true
		elif d < 1.05 and (d > 0.1 or not w.get("bath", {})): near = true
	n.get_node("Steam").emitting = on and not stopped; n.get_node("Water").emitting = on and not stopped
	var door: Node3D = n.get_meta("door"); door.rotation.y = lerp_angle(door.rotation.y, -1.9 if near and not on else 0.0, minf(1.0, dt * 9.0))
