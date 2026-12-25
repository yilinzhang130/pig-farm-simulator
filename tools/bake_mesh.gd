extends SceneTree
## Sculpts pigs and people as soft blended volumes and turns each into one smooth skin. Saved to assets/mesh.
## Run: Godot --headless --path . -s tools/bake_mesh.gd -- [names]
const M = preload("res://scripts/models.gd")
const Sh = preload("res://tools/shape.gd")
var noise := FastNoiseLite.new()
# ---------------------------------------------------------------- the pig
class Pig extends "res://tools/shape.gd":
	var k: Dictionary; var l: float; var w: float; var sag: float; var sn: float; var hb: Basis; var hp: Vector3
	func _init(look: Dictionary) -> void:
		k = look; l = k.long; w = k.wide; sag = k.sag; sn = k.snout; hb = Basis(Vector3.RIGHT, deg_to_rad(k.get("nod", 30.0))); hp = Vector3(0, 0.525, 0.49 * l)
	func trunk(p: Vector3) -> float:
		var q := Vector3(absf(p.x), p.y, p.z); var z := p.z / l; var back: float = k.get("arch", 0.0) * (1.0 - pow(z / 0.45, 2.0)) if absf(z) < 0.45 else 0.0; q.y -= back; p.y -= back
		var d := ell(p, Vector3(0, 0.475, 0.12 * l), Vector3(0.198 * w, 0.205 + sag * 0.4, 0.32 * l))
		d = join(d, ell(p, Vector3(0, 0.435 - sag * 0.75, -0.08 * l), Vector3(0.203 * w, 0.195 + sag * 0.9, 0.34 * l)), 0.07)
		d = join(d, ell(p, Vector3(0, 0.505, -0.22 * l), Vector3(0.172 * w, 0.165, 0.28 * l)), 0.06)
		d = join(d, ell(q, Vector3(0.088 * w, 0.44, -0.365 * l), Vector3(0.112 * w, 0.18, 0.165 * l)), 0.06)
		d = join(d, ell(p, Vector3(0, 0.515, -0.41 * l), Vector3(0.135 * w, 0.125, 0.13 * l)), 0.05)
		d = join(d, ell(q, Vector3(0.098 * w, 0.44, 0.27 * l), Vector3(0.092 * w, 0.185, 0.125 * l)), 0.06)
		d = join(d, ell(p, Vector3(0, 0.505, 0.39 * l), Vector3(0.138 * w, 0.155, 0.17 * l)), 0.08)
		return d
	func skull(p: Vector3) -> float:
		var h := hb.inverse() * (p - hp); var q := Vector3(absf(h.x), h.y, h.z); var u := 0.13 + 0.19 * sn
		var d := ell(h, Vector3(0, 0.0, 0.05), Vector3(0.104, 0.108, 0.14))
		d = join(d, ell(q, Vector3(0.052, -0.055, 0.065), Vector3(0.066 * k.get("jowl", 1.0), 0.078 * k.get("jowl", 1.0), 0.115)), 0.05)
		var s := h; s.y *= 1.08; d = join(d, cone(s, Vector3(0, -0.018, 0.10), Vector3(0, -0.050, u - 0.012), 0.086, 0.050), 0.05)
		d = join(d, cone(h, Vector3(0, -0.085, 0.10), Vector3(0, -0.092, u - 0.045), 0.045, 0.026), 0.02)
		d = join(d, ell(q, Vector3(0.070, 0.044, 0.108), Vector3(0.028, 0.017, 0.036)), 0.025)
		var n := h - Vector3(0, -0.047, u); n = Basis(Vector3.RIGHT, -0.12) * n; var disc := maxf(Vector2(n.x, n.y * 1.12).length() - 0.057, absf(n.z) - 0.010) - 0.006; d = join(d, disc, 0.012)
		d = cut(d, ell(Vector3(absf(n.x), n.y, n.z), Vector3(0.0215, -0.002, 0.014), Vector3(0.0105, 0.015, 0.020)), 0.006)
		d = cut(d, cone(q, Vector3(0.030, -0.092, u - 0.018), Vector3(0.074, -0.082, 0.115), 0.0045, 0.006), 0.010)
		d = cut(d, ell(q, Vector3(0.090, 0.022, 0.122), Vector3(0.014, 0.013, 0.019)), 0.012)
		return d
	func fore(q: Vector3) -> float:
		var x := 0.108 * w; var d := cone(q, Vector3(x * 0.93, 0.37, 0.27 * l), Vector3(x, 0.235, 0.245 * l), 0.088, 0.055)
		d = join(d, cone(q, Vector3(x, 0.235, 0.245 * l), Vector3(x, 0.135, 0.262 * l), 0.050, 0.036), 0.03); d = join(d, cone(q, Vector3(x, 0.140, 0.263 * l), Vector3(x, 0.060, 0.256 * l), 0.034, 0.028), 0.02)
		return join(d, toes(q, Vector3(x, 0, 0.268 * l)), 0.016)
	func hind(q: Vector3) -> float:
		var x := 0.104 * w; var d := cone(q, Vector3(x * 0.9, 0.40, -0.365 * l), Vector3(x, 0.245, -0.330 * l), 0.118, 0.066)
		d = join(d, cone(q, Vector3(x, 0.245, -0.335 * l), Vector3(x, 0.160, -0.412 * l), 0.058, 0.036), 0.04); d = join(d, cone(q, Vector3(x, 0.165, -0.413 * l), Vector3(x, 0.060, -0.382 * l), 0.034, 0.028), 0.02)
		return join(d, toes(q, Vector3(x, 0, -0.368 * l)), 0.016)
	func toes(q: Vector3, c: Vector3) -> float:
		var r := q - c; var d := cone(Vector3(absf(r.x), r.y, r.z), Vector3(0.0155, 0.052, -0.004), Vector3(0.0185, 0.017, 0.022), 0.0165, 0.0175)
		d = minf(d, cone(Vector3(absf(r.x), r.y, r.z), Vector3(0.016, 0.058, -0.022), Vector3(0.019, 0.044, -0.034), 0.009, 0.007)); return maxf(d, -q.y + 0.002)
	func at(p: Vector3) -> float:
		var q := Vector3(absf(p.x), p.y, p.z); var d := join(trunk(p), skull(p), 0.09)
		if p.y < 0.56: d = join(d, fore(q) if p.z > -0.02 else hind(q), 0.045)
		var f: float = k.get("folds", 0.0)
		if f > 0.0: var h := hb.inverse() * (p - hp); var on := smoothstep(0.02, 0.2, h.z + 0.12) * (1.0 - smoothstep(0.17, 0.24, h.z)); d += f * (0.0075 * on * sin((h.z + absf(h.x) * 0.9 + h.y * 0.4) * 110.0) + 0.004 * (1.0 - on) * smoothstep(0.0, 0.3, p.z) * sin((p.z * 1.0 + p.y * 0.55) * 75.0))
		if k.has("curl") and p.y > 0.17: d += k.curl * sin(p.x * 62.0 + sin(p.y * 41.0) * 1.7) * sin(p.y * 58.0 + sin(p.z * 37.0) * 1.9) * sin(p.z * 55.0) * smoothstep(0.17, 0.30, p.y) * (1.0 - smoothstep(0.52 * l, 0.60 * l, p.z))
		if k.has("tassel"): var h := hb.inverse() * (p - hp); d = join(d, cone(Vector3(absf(h.x), h.y, h.z), Vector3(0.048, -0.115, 0.085), Vector3(0.052, -0.185, 0.070), 0.013, 0.017), 0.010)
		return d
## Shared: volume to skin. Returns arrays plus the volume's shade in the creases.
func skinify(f: Callable, lo: Vector3, hi: Vector3, cell: float) -> Dictionary:
	var n := Vector3i(((hi - lo) / cell).ceil()) + Vector3i.ONE; var nx := n.x; var ny := n.y; var nz := n.z; var slices := []; slices.resize(nz)
	var job := func(z: int) -> void:
		var row := PackedFloat32Array(); row.resize(nx * ny)
		for y in ny:
			for x in nx: row[y * nx + x] = f.call(lo + Vector3(x, y, z) * cell)
		slices[z] = row
	var g := WorkerThreadPool.add_group_task(job, nz, 8); WorkerThreadPool.wait_for_group_task_completion(g)
	var idx := {}; var pts := PackedVector3Array(); var ind := PackedInt32Array(); var corner := [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1)]
	var edges := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
	for z in nz - 1:
		var s0: PackedFloat32Array = slices[z]; var s1: PackedFloat32Array = slices[z + 1]
		for y in ny - 1:
			for x in nx - 1:
				var b := y * nx + x; var v := [s0[b], s0[b + 1], s0[b + nx], s0[b + nx + 1], s1[b], s1[b + 1], s1[b + nx], s1[b + nx + 1]]; var m := 0
				for i in 8: if v[i] < 0.0: m |= 1 << i
				if m == 0 or m == 255: continue
				var sum := Vector3.ZERO; var c := 0
				for e in edges: var a: float = v[e[0]]; var d: float = v[e[1]]; if (a < 0.0) != (d < 0.0): sum += Vector3(corner[e[0]]).lerp(Vector3(corner[e[1]]), a / (a - d)); c += 1
				idx[z * nx * ny + b] = pts.size(); pts.append(lo + (Vector3(x, y, z) + sum / c) * cell)
	for z in range(1, nz - 1):
		var s0: PackedFloat32Array = slices[z]; var s1: PackedFloat32Array = slices[z + 1]
		for y in range(1, ny - 1):
			for x in range(1, nx - 1):
				var b := y * nx + x; var here: float = s0[b]; var o := z * nx * ny + b; var X := 1; var Y := nx; var Z := nx * ny
				for q in [[s0[b + 1], Y, Z], [s0[b + nx], Z, X], [s1[b], X, Y]]:
					if (here < 0.0) == (q[0] < 0.0): continue
					var i0: int = idx[o]; var i1: int = idx[o - q[1]]; var i2: int = idx[o - q[1] - q[2]]; var i3: int = idx[o - q[2]]
					if here < 0.0: ind.append_array([i0, i2, i1, i0, i3, i2])
					else: ind.append_array([i0, i1, i2, i0, i2, i3])
	var nor := PackedVector3Array(); nor.resize(pts.size()); var ao := PackedFloat32Array(); ao.resize(pts.size()); var out_pts := pts.duplicate(); var lock := Mutex.new(); var parts := 16
	var fix := func(j: int) -> void:
		var a: int = pts.size() * j / parts; var z: int = pts.size() * (j + 1) / parts; var res := []
		for i in range(a, z):
			var p := pts[i]; var e := cell * 0.5; var gr := Vector3.UP
			for t in 2:
				gr = Vector3(f.call(p + Vector3(e, 0, 0)) - f.call(p - Vector3(e, 0, 0)), f.call(p + Vector3(0, e, 0)) - f.call(p - Vector3(0, e, 0)), f.call(p + Vector3(0, 0, e)) - f.call(p - Vector3(0, 0, e))) / (2.0 * e)
				p -= gr.normalized() * clampf(f.call(p) / maxf(gr.length(), 0.5), -cell, cell) * 0.9
			var nn := gr.normalized(); var occ := 0.0; for s in [0.015, 0.04, 0.08, 0.14]: occ += maxf(0.0, s - f.call(p + nn * s)) / s
			res.append([i, p, nn, clampf(1.0 - occ * 0.30, 0.0, 1.0)])
		lock.lock(); for r in res: out_pts[r[0]] = r[1]; nor[r[0]] = r[2]; ao[r[0]] = r[3]
		lock.unlock()
	g = WorkerThreadPool.add_group_task(fix, parts, 8); WorkerThreadPool.wait_for_group_task_completion(g)
	return {"v": out_pts, "n": nor, "i": ind, "ao": ao}
var V := PackedVector3Array(); var NN := PackedVector3Array(); var C := PackedColorArray(); var C0 := PackedFloat32Array(); var C1 := PackedFloat32Array(); var I := PackedInt32Array()
func fresh() -> void: V.clear(); NN.clear(); C.clear(); C0.clear(); C1.clear(); I.clear()
func push(v: Vector3, n: Vector3, c: Color, a: Array, b: Array) -> void: V.append(v); NN.append(n); C.append(c); C0.append_array(a); C1.append_array(b)
## Adds rings of points joined into a skin: ears, tails, hats.
func rings(list: Array, sides: int, paint: Callable) -> void:
	var base := V.size(); var count := list.size()
	for r in count: for s in sides: var q: Array = paint.call(list[r][s], r, s); push(list[r][s], Vector3.ZERO, q[0], q[1], q[2])
	for r in count - 1: for s in sides: var a := base + r * sides + s; var b := base + r * sides + (s + 1) % sides; I.append_array([a, b, a + sides, b, b + sides, a + sides])
	for i in range(base, V.size()): NN[i] = Vector3.ZERO
	for t in range(0, I.size(), 3):
		if I[t] < base: continue
		var n := (V[I[t + 2]] - V[I[t]]).cross(V[I[t + 1]] - V[I[t]]); for j in 3: NN[I[t + j]] += n
	for i in range(base, V.size()): NN[i] = NN[i].normalized()
func save(n: String) -> void:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = NN; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_CUSTOM0] = C0; a[Mesh.ARRAY_CUSTOM1] = C1; a[Mesh.ARRAY_INDEX] = I
	var fl := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, n, fl); im.generate_lods(30.0, 60.0, []); var m := im.get_mesh(); DirAccess.make_dir_recursive_absolute("res://assets/mesh"); ResourceSaver.save(m, "res://assets/mesh/%s.res" % n, ResourceSaver.FLAG_COMPRESS); print(n, "  ", V.size(), " points  ", I.size() / 3, " faces")
func pig(breed: String) -> void:
	fresh(); var k: Dictionary = M.LOOK[breed]; var b := Pig.new(k); var l := b.l; var g := skinify(b.at, Vector3(-0.34, -0.03, -0.62 * l), Vector3(0.34, 0.80, 0.60 * l + 0.40), 0.0145)
	for i in g.v.size():
		var p: Vector3 = g.v[i]; var q := Vector3(absf(p.x), p.y, p.z); var side := 0 if p.x < 0.0 else 1; var h := b.hb.inverse() * (p - b.hp)
		var lw := smoothstep(0.004, 0.055, b.trunk(p)) if p.y < 0.40 else 0.0; var front := p.z > -0.05; var hw := smoothstep(0.37 * l, 0.53 * l, p.z + (0.52 - p.y) * 0.25)
		if front:
			if b.skull(p) < b.fore(q): lw = 0.0
			elif p.y < 0.30: hw = 0.0
			else: lw *= 1.0 - smoothstep(0.0, 0.4, hw)
		var ky := 0.135 if front else 0.155; var part := 0.0
		if p.y < 0.040 and lw > 0.5: part = -1.0
		var u := 0.13 + 0.19 * b.sn; if h.z > u + 0.001 and absf(h.y + 0.047) < 0.064: part = 1.0
		var c := coat(k, p, h, l, u)
		if part == 1.0: c = (k.nose as Color).srgb_to_linear()
		if part == 1.0 and Vector2(absf(h.x) - 0.0215, h.y + 0.049).length() < 0.012: c = Color(0.02, 0.008, 0.008)
		push(p, g.n[i], Color(c.r, c.g, c.b, g.ao[i]), [float((0 if front else 2) + side), lw, smoothstep(ky + 0.035, ky - 0.03, p.y), hw], [0.0, 0.0, part, 0.0])
	I.append_array(g.i)
	# Eyes, ears and tail
	for sx in [-1.0, 1.0]:
		var o: Vector3 = b.hp + b.hb * Vector3(sx * 0.0865, 0.022, 0.121); var list := []
		for r in 7: var e := []; for s in 10: var a: float = TAU * s / 10.0 * sx; var t := PI * r / 6.0; e.append(o + Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a)) * 0.0135); list.append(e)
		rings(list, 10, func(_p, _r, _s): return [Color(0.02, 0.02, 0.02, 1), [0.0, 0.0, 0.0, 1.0], [0.0, 0.0, 3.0, 0.0]])
		var size: float = 0.172 * k.ear; var droop: float = k.droop; var root := b.hp + b.hb * Vector3(sx * 0.066, 0.078, 0.020); var line := []; var dir := Vector3(sx * lerpf(0.42, 0.62, droop), lerpf(0.95, 0.42, droop), lerpf(0.05, 0.38, droop)).normalized(); var at := root - dir * 0.02
		for r in 16: line.append([at, dir]); dir = (dir + Vector3(sx * 0.015, -0.30 * droop * droop, lerpf(0.03, 0.085, droop))).normalized(); at += dir * size / 15.0
		list = []
		for r in 16:
			var t := 1.0 - pow(1.0 - r / 15.0, 1.0); var wide: float = size * 0.40 * pow(sin(PI * clampf(0.16 + 0.84 * pow(t, 0.85), 0.0, 1.0)), 0.75) + 0.002; var d: Vector3 = line[r][1]; var face := Vector3(sx * 0.25, 0.1, 1.0); face = (face - d * face.dot(d)).normalized(); var across: Vector3 = d.cross(face).normalized() * sx; var e := []
			for s in 14: var a := TAU * s / 14.0; var x := cos(a); e.append(line[r][0] + across * x * wide + face * (sin(a) * lerpf(0.010, 0.0035, t) - (1.0 - x * x) * wide * 0.42 * (1.0 - t * 0.7)) )
			if sx < 0: e.reverse()
			list.append(e)
		var c1 := coat(k, root, Vector3(0, 0.08, 0), l, 9.0); rings(list, 14, func(p, r, _s): var c: Color = c1.lerp(k.nose, 0.18 if (p - line[r][0]).z > 0.0 else 0.0); return [Color(c.r, c.g, c.b, 0.9), [0.0, 0.0, 0.0, 1.0], [0.0, pow(r / 15.0, 1.4) * sx * sx, 4.0, 0.0]])
	var tail := []; var tc := coat(k, Vector3(0, 0.55, -0.5 * l), Vector3(0, 0, -9), l, 9.0)
	for i in 22: var t := i / 21.0; var r := 0.032 * smoothstep(0.0, 0.35, t); var c := Vector3(sin(t * 9.0) * r, 0.560 - 0.05 * t + cos(t * 9.0) * r - r, -0.520 * l - 0.115 * t); var e := []; for s in 7: var a := TAU * s / 7.0; e.append(c + Vector3(cos(a), sin(a), 0) * lerpf(0.0165, 0.0055, t)); tail.append(e)
	tail.reverse(); rings(tail, 7, func(_p, r, _s): return [Color(tc.r, tc.g, tc.b, 0.9), [0.0, 0.0, 0.0, 0.0], [1.0 - r / 21.0, 0.0, 4.0, 0.0]]); save("pig_" + breed)
## Coat colours, in light values rather than screen values.
func coat(k: Dictionary, p: Vector3, h: Vector3, l: float, u: float) -> Color:
	var c: Color = k.coat; var n := noise.get_noise_3dv(p * 9.0); var fine := noise.get_noise_3dv(p * 38.0 + Vector3.ONE * 5.0); var mark: String = "ends" if k.get("ends", false) else k.get("mark", "")
	var z := p.z / l + n * 0.055 + fine * 0.012; var head := u < 5.0      # ears and tail are painted with u = 9
	var tip := head and h.z > u - 0.075 + n * 0.02
	match mark:
		"ends":
			if z > 0.30 or z < -0.36: c = k.coat2
			if p.y < 0.16: c = k.coat
			if k.get("blaze", true) and (tip or (absf(h.x) < 0.022 and h.z > 0.10 and head)): c = k.coat
		"saddle":          # dark above, white legs and belly, and a white band behind the head
			var low: float = k.low + n * 0.06 + fine * 0.015
			if p.y > low or z > 0.40 or not head: c = k.coat2
			if head and absf(z - k.collar) < k.collar_w + n * 0.03 and z < 0.42: c = k.coat
			if p.y < 0.30: c = k.coat
			if k.has("tip") and (tip or (absf(h.x) < 0.020 and h.z > 0.09 and head)): c = k.coat
		"belt":            # a white belt over the shoulders, down both front legs
			c = c.lerp(k.coat2, clampf(0.30 + n * 0.8 + fine * 0.25, 0.0, 1.0) * 0.8)
			if head and (absf(z - k.belt) < k.belt_w or (p.y < 0.30 and p.z > 0.0)) and h.z < 0.0: c = k.white
		"eyes":
			var e := Vector3(absf(h.x), h.y, h.z) - Vector3(0.080, 0.034, 0.100)
			if head and e.length() < 0.062 + n * 0.022 + fine * 0.006: c = k.coat2
			if not head and p.z > 0.0: c = k.coat2.lerp(k.coat, 0.15)
		"spots":
			var s := noise.get_noise_3dv(p * k.blot * 4.0 + Vector3(11.0, 3.0, 7.0)); var edge: float = k.much
			if p.y > 0.20 or not head:
				if s + fine * 0.05 > edge: c = k.coat2
				elif k.has("ring") and s + fine * 0.05 > edge - 0.07: c = k.coat.lerp(k.coat2, 0.42)
		"points":          # black, with white feet, snout and tail
			c = c.lerp(k.coat2, clampf(0.30 + n * 0.8 + fine * 0.25, 0.0, 1.0) * 0.8)
			if head and (p.y < 0.125 + n * 0.04 or h.z > u - 0.050 + n * 0.02): c = k.white
			if not head and p.z < -0.60 * l: c = k.white
		_: c = c.lerp(k.coat2, clampf(0.30 + n * 0.8 + fine * 0.25, 0.0, 1.0) * 0.8)
	if not k.get("dark", false) and (mark == "" or c.v > 0.5): c = c.lerp(k.nose, 0.30 * smoothstep(0.42, 0.26, p.y) + (0.35 * smoothstep(u - 0.10, u, h.z) if head else 0.0))
	return c.srgb_to_linear()

# ---------------------------------------------------------------- people
static func torso(p: Vector3) -> float:
	var q := Vector3(absf(p.x), p.y, p.z); var d := Sh.ell(p, Vector3(0, 0.650, -0.004), Vector3(0.112, 0.085, 0.086)); d = Sh.join(d, Sh.ell(p, Vector3(0, 0.755, 0.004), Vector3(0.110, 0.125, 0.088)), 0.05); d = Sh.join(d, Sh.cone(Vector3(p.x * 0.80, p.y, p.z), Vector3(0, 0.80, 0.0), Vector3(0, 0.665, 0.0), 0.070, 0.098), 0.02); d = Sh.join(d, Sh.ell(p, Vector3(0, 0.885, -0.004), Vector3(0.128, 0.125, 0.088)), 0.05); d = Sh.join(d, Sh.cone(q, Vector3(0.03, 0.985, -0.012), Vector3(0.128, 0.955, -0.006), 0.044, 0.046), 0.04); return d + 0.0028 * sin(p.y * 62.0 + p.x * 21.0 + sin(p.z * 30.0) * 2.0)
static func human(p: Vector3) -> float:
	var q := Vector3(absf(p.x), p.y, p.z); var d := torso(p)
	d = Sh.join(d, Sh.cone(p, Vector3(0, 0.98, -0.012), Vector3(0, 1.07, 0.004), 0.043, 0.038), 0.03); d = Sh.join(d, Sh.ell(p, Vector3(0, 1.145, 0.004), Vector3(0.068, 0.084, 0.079)), 0.025); d = Sh.join(d, Sh.ell(p, Vector3(0, 1.098, 0.030), Vector3(0.046, 0.044, 0.050)), 0.03); d = Sh.join(d, Sh.ell(p, Vector3(0, 1.125, 0.084), Vector3(0.011, 0.017, 0.014)), 0.012); d = Sh.join(d, Sh.ell(q, Vector3(0.069, 1.13, 0.0), Vector3(0.009, 0.022, 0.014)), 0.008)
	d = Sh.join(d, Sh.cone(q, Vector3(0.142, 0.948, -0.004), Vector3(0.200, 0.765, -0.012), 0.050, 0.040), 0.03); d = Sh.join(d, Sh.cone(q, Vector3(0.200, 0.765, -0.012), Vector3(0.222, 0.625, 0.014), 0.039, 0.033), 0.015); d = Sh.join(d, Sh.cone(q, Vector3(0.222, 0.63, 0.013), Vector3(0.226, 0.575, 0.022), 0.024, 0.022), 0.006); d = Sh.join(d, Sh.ell(q, Vector3(0.227, 0.545, 0.028), Vector3(0.017, 0.040, 0.028)), 0.012)
	d = Sh.join(d, Sh.cone(q, Vector3(0.058, 0.620, 0.0), Vector3(0.069, 0.350, 0.006), 0.080, 0.057), 0.03); d = Sh.join(d, Sh.cone(q, Vector3(0.069, 0.350, 0.004), Vector3(0.071, 0.230, -0.006), 0.056, 0.050), 0.02); d = Sh.join(d, Sh.cone(q, Vector3(0.071, 0.262, -0.006), Vector3(0.071, 0.075, -0.012), 0.058, 0.046), 0.004); d = Sh.join(d, Sh.ell(q, Vector3(0.073, 0.036, 0.040), Vector3(0.040, 0.037, 0.092)), 0.03); return maxf(d, -p.y + 0.001)
func person() -> void:
	fresh(); var g := skinify(human, Vector3(-0.27, -0.02, -0.14), Vector3(0.27, 1.26, 0.17), 0.0125)
	for i in g.v.size():
		var p: Vector3 = g.v[i]; var x := absf(p.x); var arm := smoothstep(-0.004, 0.030, torso(p)) if x > lerpf(0.165, 0.10, smoothstep(0.70, 0.86, p.y)) and p.y > 0.48 else 0.0; var lw := smoothstep(0.66, 0.54, p.y) if arm == 0.0 else 0.0; var c := Color(0, 0, 0, 0)
		if arm > 0.0 and p.y < 0.622: c.b = 1.0
		elif p.y > 1.022 and x < 0.10: c.b = 1.0
		elif p.y > 0.655 or arm > 0.0: c.r = 1.0
		elif p.y > 0.268: c.g = 1.0
		else: c.a = 1.0
		var eye := smoothstep(0.014, 0.008, Vector2(x - 0.026, (p.y - 1.142) * 1.5).length()) if p.z > 0.05 else 0.0
		push(p, g.n[i], c, [arm, smoothstep(0.795, 0.735, p.y), lw, smoothstep(0.385, 0.300, p.y)], [smoothstep(1.0, 1.06, p.y), eye, g.ao[i], 0.0])
	I.append_array(g.i); save("human")
func _initialize() -> void:
	noise.frequency = 0.25; noise.seed = 4; var want := OS.get_cmdline_user_args(); var t := Time.get_ticks_msec()
	for b in M.LOOK: if not want or b in want: pig(b)
	if not want or "human" in want: person()
	print("%.1f s" % ((Time.get_ticks_msec() - t) / 1000.0)); quit()
