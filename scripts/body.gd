extends RefCounted
## Solid bodies. Every pig is a rounded bar as long and as wide as its picture. Bars push each other apart and turn
## until they fit side by side, feeders and walls do not move, and a walking group keeps its distance.
const LONG := {"meishan": 0.95, "jinhua": 0.95, "min": 1.0, "large_white": 1.06, "landrace": 1.16, "duroc": 1.02,
	"ningxiang": 0.95, "tongcheng": 0.97, "rongchang": 0.98, "laiwu": 1.0, "luchuan": 0.90, "tibetan": 0.98, "bama": 0.90, "berkshire": 1.0, "tamworth": 1.08, "spots": 1.03,
	"saddleback": 1.06, "pietrain": 0.98, "iberian": 1.02, "mangalica": 0.98, "hampshire": 1.04, "mong_cai": 0.92, "potbelly": 0.88, "kunekune": 0.88}
static func scale_of(p, kg: float) -> float: return 1.08 * minf(1.0, pow(kg / 230.0, 0.36)) if p.kind != "pig" else maxf(0.27, 0.92 * pow(kg / 125.0, 0.36))
## x: half the width, y: from the middle back to the rump, z: from the middle forward to the cheeks.
static func shape(p, kg: float) -> Vector3:
	var k := scale_of(p, kg); var l: float = k * LONG[p.breed]; return Vector3(0.20 * k, -0.41 * l, 0.50 * l)
static func of(f, p) -> Vector3:
	if not p.has("body"): p.body = shape(p, f.show_weight(p))
	return p.body
static func fwd(p) -> Vector2: return Vector2(sin(p.dir), cos(p.dir))
## Where the pig is seen. A walking group goes two by two, half of it to each side of the path.
static func at(p) -> Vector2: return Vector2(p.x, p.y) + lane(p)
static func lane(p) -> Vector2:
	if p.path.is_empty() or p.out or p.get("wait", 0.0) > 0.0: return Vector2.ZERO
	return Vector2(cos(p.dir), -sin(p.dir)) * p.get("rad", 0.2) * (0.62 if p.id % 2 else -0.62)
## How far it is to the door of the new pen, along the path. 0 once inside.
static func _to_go(p, door: Vector2) -> float:
	var at := Vector2(p.x, p.y); var l := 0.0
	for x in p.path:
		var c := _reach(door, at, x - at); if c.distance_to(door) < 0.35: return l + at.distance_to(c)
		l += at.distance_to(x); at = x
	return 0.0 if p.path.size() < 3 and not p.sale else l
## True while it is really walking a path, not waiting its turn.
static func _on_way(p, now: float) -> bool: return not p.path.is_empty() and p.get("wait", 0.0) <= 0.0 and not (p.get("lag", 0.0) > now and p.get("crawl", 1.0) == 0.0)
## A group walks in two files. A pig sets off, or goes on, once the one in front of it in its file is a body length ahead.
func _march(f) -> void:
	var by := {}; var now: float = f.s.t
	for p in _list:
		if p.path.is_empty() or p.out or p.get("wait", 0.0) > 0.0: continue
		var k := "%d %d" % [p.room if not p.sale else -1, p.id % 2]; if not by.has(k): by[k] = []
		var r = f.room(p.room); var l := _to_go(p, f.D.TRUCK_STOP if p.sale or r == null else f.door_pos(r)); if l > 0.0: by[k].append([l, p])
	for k in by:
		by[k].sort_custom(func(a, b): return a[0] < b[0] or a[0] == b[0] and a[1].id < b[1].id); var last := -99.0; var room := 0.0
		for e in by[k]:
			var B: Vector3 = e[1].body; var need: float = (B.z - B.y) * 0.62 + room; if e[0] - last < need: e[1].lag = now + 0.2; e[1].crawl = 0.0
			last = e[0]; room = (B.z - B.y) * 0.5
static func _firm(p, now: float) -> float:
	if p.kind == "sow" and p.crate >= 0 and p.path.is_empty(): return 1.0e6
	var m: float = p.body.x * p.body.x * 25.0
	if p.get("still", 0.0) > now or p.act == "suckle": return m * 60.0
	if _on_way(p, now): return m * 25.0
	return m * (1000.0 if p.act == "nurse" else 4.0 if p.act == "sleep" else 2.5 if p.act == "eat" else 1.0)

var _grid := {}
var _list: Array = []
var _next := 0
var _men := {}
var _beds := {}
const CELL := 1.3
## Each pig is looked at about ten times a second, a few in every frame.
func apart(f, dt: float) -> void:
	if _next >= _list.size(): _lay_out(f, dt)
	var n := mini(_list.size() - _next, ceili(_list.size() * dt * 10.0)); var now: float = f.s.t
	for i in range(_next, _next + n): var p = _list[i]; if not p.has("gone") and not p.away: _one(f, p, now)
	_next += n
func _lay_out(f, dt: float) -> void:
	_grid.clear(); _list = f.s.pigs.filter(func(p): return not p.away); _next = 0; _men.clear(); _beds.clear()
	for p in _list:
		if not p.has("body") or (p.id + f._beat) % 7 == 0: p.body = shape(p, f.show_weight(p))
		var c := at(p); var k := Vector2i(int(c.x / CELL), int(c.y / CELL)); if not _grid.has(k): _grid[k] = []
		_grid[k].append(p)
	for w in f.s.staff:
		if w.held: continue
		var r = f.room_at(f._tile(Vector2(w.x, w.y))); if r: _men[r.id] = _men.get(r.id, []) + [w]
	_people(f, dt); _march(f)
static func _reach(q: Vector2, a: Vector2, ab: Vector2) -> Vector2:
	return a + ab * clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
## The shortest way out of an overlap between two bars: [push, the point on the first bar where it bites].
static func _bite(a: Vector2, b: Vector2, c: Vector2, d: Vector2, gap: float) -> Array:
	var ab := b - a; var cd := d - c; var best := gap * gap; var from := Vector2.ZERO; var to := Vector2.ZERO; var hit := false
	var q := _reach(a, c, cd); var l := a.distance_squared_to(q); if l < best: best = l; from = a; to = q; hit = true
	q = _reach(b, c, cd); l = b.distance_squared_to(q); if l < best: best = l; from = b; to = q; hit = true
	q = _reach(c, a, ab); l = c.distance_squared_to(q); if l < best: best = l; from = q; to = c; hit = true
	q = _reach(d, a, ab); l = d.distance_squared_to(q); if l < best: best = l; from = q; to = d; hit = true
	if not hit: return []
	var x = Geometry2D.segment_intersects_segment(a, b, c, d) if best > 0.0 else to
	if x != null:       # one bar lies across the other: slide off sideways, away from its middle
		var side := cd.orthogonal().normalized(); if ((a + b) / 2.0 - (c + d) / 2.0).dot(side) < 0.0: side = -side
		return [side * (gap + minf(0.0, minf((a - x).dot(side), (b - x).dot(side))) * -1.0) * 0.5, x]
	return [(from - to).normalized() * (gap - sqrt(best)), from]
func _one(f, p, now: float) -> void:
	var me := _firm(p, now); if me > 9.0e5 or p.get("hands_t", 0.0) > now or p.get("table", false): return
	var B: Vector3 = p.body; var dir := fwd(p); var c := at(p); var a := c + dir * (B.y + B.x); var b := c + dir * (B.z - B.x); var walking := _on_way(p, now); if not walking and not p.path.is_empty() and f.room_at(f._tile(c)) == null: return
	var push := Vector2.ZERO; var turn := 0.0; var far := B.z - B.y; var X := int(c.x / CELL); var Y := int(c.y / CELL); var kid: bool = p.mum != 0
	var goes: bool = not walking and p.get("moving", false); var nose := b + dir * 0.16; var stop := Vector2.ZERO
	for i in range(X - 1, X + 2): for j in range(Y - 1, Y + 2):
		for q in _grid.get(Vector2i(i, j), []):
			if q.id == p.id or q.has("gone") or q.away or not q.has("body") or q.get("hands_t", 0.0) > now or q.get("table", false): continue
			var Q: Vector3 = q.body; var o := at(q); var gap := B.x + Q.x; var lim: float = (far + Q.z - Q.y) * 0.5 + 0.12
			if o.distance_squared_to(c) > lim * lim: continue
			if kid and (q.mum and p.act == "suckle" and q.act == "suckle" or q.id == p.mum and p.act == "suckle"): continue
			if walking and _on_way(q, now):
				var g := fwd(q)       # both on the move: the one behind waits
				if p.room == q.room and p.sale == q.sale: continue        # the files see to that
				if dir.dot(g) > 0.2:
					if (o - c).dot(dir) > 0.05 and _bite(a, b, o + g * (Q.y + Q.x), o + g * (Q.z - Q.x), gap): p.lag = now + 0.16; p.crawl = 0.5
					continue
			var e := fwd(q)
			if goes:       # something right in front of the snout: go round it
				var x := _reach(nose, o + e * (Q.y + Q.x), o + e * (Q.z - Q.x) - o - e * (Q.y + Q.x)); var d := nose - x; if d.length_squared() < gap * gap and (x - c).dot(dir) > 0.0: stop += d.normalized()
			var hit := _bite(a, b, o + e * (Q.y + Q.x), o + e * (Q.z - Q.x), gap); if hit.is_empty(): continue
			if walking and hit[0].length() > gap * 0.2 and (hit[1] - c).dot(dir) > 0.0: p.lag = now + 0.16; p.crawl = 0.35       # nudge the sleeper aside first
			var you := _firm(q, now); var give: Vector2 = hit[0] * (you / (me + you)); push += give
			var arm: float = (hit[1] - c).dot(dir); turn += arm * give.dot(Vector2(dir.y, -dir.x)) / (arm * arm + 0.10)
	if not walking:
		for w in _men.get(p.room, []):
			if w.get("tend_id", 0) == p.id: continue
			var o := Vector2(w.x, w.y); var x := _reach(o, a, b - a); var d := x.distance_to(o)
			if d < B.x + 0.17 and d > 0.001: push += (x - o) / d * (B.x + 0.17 - d) * 0.8
		var r = f.room(p.room) if p.path.is_empty() else f.room_at(f._tile(c))       # still waiting to leave: the old pen counts
		if r and not p.out:
			if r.kind in f.D.BARN and r.kind != "farrow":
				for s in _troughs(f, r):
					if goes: var x := _reach(nose, s[0], s[1] - s[0]); var d := nose - x; if d.length() < B.x + s[2] and Vector2(p.tx, p.ty).distance_to(c) > 0.35: stop += d.normalized()
					var hit := _bite(a, b, s[0], s[1], B.x + s[2]); if hit.is_empty(): continue
					push += hit[0]; var arm: float = (hit[1] - c).dot(dir); turn += 0.6 * arm * hit[0].dot(Vector2(dir.y, -dir.x)) / (arm * arm + 0.10)
			var box: Rect2 = f._bounds(p, r) if p.crate >= 0 else Rect2(r.x, r.y, r.w, r.h); box = box.grow(-0.11 if p.crate < 0 else -0.02)
			for e in [a + push, b + push]:
				var x := Vector2(clampf(e.x, box.position.x + B.x, box.end.x - B.x), clampf(e.y, box.position.y + B.x, box.end.y - B.x)); var fix: Vector2 = x - e
				if fix != Vector2.ZERO: push += fix; var arm: float = (e - c).dot(dir); turn += 0.7 * arm * fix.dot(Vector2(dir.y, -dir.x)) / (arm * arm + 0.10)
	if stop != Vector2.ZERO:
		var side := Vector2(dir.y, -dir.x); var k := stop.dot(side); var pick: float = p.get("round", 0.0) if now < p.get("round_t", 0.0) else signf(k) if absf(k) > 0.15 else (1.0 if p.id % 2 else -1.0)
		p.round = pick; p.round_t = now + 0.6; p.block = now + 0.14; p.jam = p.get("jam", 0.0) + 0.1
	elif p.has("jam"): p.jam = maxf(0.0, p.jam - 0.04)
	if push == Vector2.ZERO: return
	push = push.limit_length(0.16); p.x += push.x; p.y += push.y
	if p.get("still", 0.0) <= now and p.act != "nurse": p.dir += clampf(turn, -0.22, 0.22)
## Feeders as bars: [end, end, half their width].
func _troughs(f, r) -> Array:
	if not _beds.has(r.id):
		var k := 0.78 if r.kind == "nursery" else 1.0; var d := Vector2(1, 0) if r.w >= r.h else Vector2(0, 1); _beds[r.id] = f.feeders(r).map(func(q): return [q - d * 0.24 * k, q + d * 0.24 * k, 0.27 * k])
	return _beds[r.id]
## People walk round feeders and do not stand inside each other.
func _people(f, _dt: float) -> void:
	var now: float = f.s.t
	for id in _men:
		var r = f.room(id); if r == null: continue
		if r.kind in f.D.BARN and r.kind != "farrow":
			for w in _men[id]:
				if w.get("squeeze", 0.0) > now: continue
				for s in _troughs(f, r):
					var o := Vector2(w.x, w.y); var x := _reach(o, s[0], s[1] - s[0]); var d := o.distance_to(x); var gap: float = s[2] + 0.20
					if d >= gap or d <= 0.001: continue
					var out := (o - x) / d; var on := Vector2(sin(w.dir), cos(w.dir)); var along := Vector2(-out.y, out.x)
					if now > w.get("slip_t", 0.0): w.slip = 1.0 if along.dot(on) >= 0.0 else -1.0       # once round one side, keep to that side
					if w.moving and out.dot(on) < -0.2: w.slip_t = now + 0.5; o += along * w.slip * 0.14
					o += out * (gap - d); w.x = o.x; w.y = o.y
	# Done with a pig, with nothing else to do: step back from it.
	for id in _men: for w in _men[id]:
		if w.job or w.moving or not w.get("tend_id", 0): continue
		var q = f.pig(w.tend_id); if q == null or not q.has("body") or q.mum: w.tend_id = 0; w.tend = ""; continue
		var B: Vector3 = q.body; var c := at(q); var o := Vector2(w.x, w.y); var x := _reach(o, c + fwd(q) * B.y, fwd(q) * (B.z - B.y)); var d := o.distance_to(x); if d > B.x + 0.45: w.tend_id = 0; w.tend = ""; continue
		var r = f.room(id); var out := (o - x) / d if d > 0.02 else fwd(q).orthogonal(); var to := (o + out * 0.12).clamp(Vector2(r.x + 0.22, r.y + 0.22), Vector2(r.x + r.w - 0.22, r.y + r.h - 0.22)) if r else o + out * 0.12
		if to.distance_to(o) < 0.03: w.tend_id = 0; w.tend = ""; continue
		w.x = to.x; w.y = to.y
	# They walk round pigs that are lying down.
	for id in _men: for w in _men[id]:
		if not w.moving or w.get("squeeze", 0.0) > now: continue
		var o := Vector2(w.x, w.y); var on := Vector2(sin(w.dir), cos(w.dir)); var X := int(o.x / CELL); var Y := int(o.y / CELL)
		for i in range(X - 1, X + 2): for j in range(Y - 1, Y + 2):
			for q in _grid.get(Vector2i(i, j), []):
				if not q.act in ["nurse", "sleep"] or q.mum or w.get("tend_id", 0) == q.id or not q.path.is_empty(): continue
				var e := fwd(q); var c := at(q); var a: Vector2 = c + e * (q.body.y + q.body.x); var x := _reach(o, a, e * (q.body.z - q.body.y - 2.0 * q.body.x)); var gap: float = q.body.x + 0.16; var d := o.distance_to(x)
				if d < gap and d > 0.001: var out := (o - x) / d; var slip := Vector2(-out.y, out.x) * (1.0 if Vector2(-out.y, out.x).dot(on) >= 0.0 else -1.0); o += out * (gap - d) * 0.8 + slip * (0.16 if out.dot(on) < -0.3 else 0.0)
		var r = f.room(id); w.x = clampf(o.x, r.x + 0.15, r.x + r.w - 0.15) if r else o.x; w.y = clampf(o.y, r.y + 0.15, r.y + r.h - 0.15) if r else o.y
	var all: Array = f.s.staff
	for i in all.size():
		var w = all[i]; if w.held or w.get("tend", "") != "" and not w.moving or w.get("bath", {}).get("st", 0) >= 1 or w.x > f.D.W: continue
		for q in all:
			if q.id == w.id or q.held or q.get("bath", {}).get("st", 0) >= 1: continue
			var d := Vector2(w.x - q.x, w.y - q.y); var l := d.length(); if l < 0.42: d = d / l if l > 0.01 else Vector2.RIGHT.rotated(w.id); w.x += d.x * (0.42 - l) * 0.5; w.y += d.y * (0.42 - l) * 0.5
