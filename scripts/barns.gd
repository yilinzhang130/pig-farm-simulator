extends "res://scripts/care.gd"
## The modern farm: barns by stage, pigs that move on together as a group, washing in between, AI systems that watch them, power, and the numbers for the control room.

var _group_t := 0.0
var _look_t := 0.0
var _mix := {}                   # room id -> {group id: pigs}, renewed every second
var _barns := {}                 # room id -> kind, so a pig's barn is found at once
var _wait_for := {}              # room id -> true when a group is waiting for this kind of barn
var _spots := {}                 # room id -> birth places, which never change

func _fill() -> void:
	super()
	for k in {"lots": {}, "lot_n": 0, "past_lots": [], "cut": {}, "ai": {}, "kpi": {}}: if not s.has(k): s[k] = {"lots": {}, "lot_n": 0, "past_lots": [], "cut": {}, "ai": {}, "kpi": {}}[k]
	s.ai.merge({"seen": 0.0, "log": [], "right": 0, "wrong": 0}); s.kpi.merge({"weaned": [], "sows": 0.0, "kg": 0.0, "past": [], "from": s.day, "got": 0})
	s.auto.merge({"move": true, "diet": true})
	for r in s.rooms: r.merge({"germs": 0.02, "dry": 0.0, "walk": s.t, "alarm": 0, "stuck": ""})
	for p in s.pigs: p.merge({"lot": 0, "crate": -1, "hid": false, "eye": fmod(p.id * 0.618034, 1.0) * 2.0 - 1.0})
	_spots.clear(); _barns.clear(); for r in s.rooms: if r.kind in D.BARN: _barns[r.id] = r.kind

func barns() -> Array: return s.rooms.filter(func(r): return r.kind in D.BARN)
func modern() -> bool: return s.mode == "modern" or not _barns.is_empty()
func is_barn(id: int) -> bool: return _barns.has(id)
func room_name(r) -> String:
	if not r.kind in D.BARN: return super(r)
	var same := rooms_of(r.kind); return D.ROOMS[r.kind].name + (" %d" % (same.find(r) + 1) if same.size() > 1 else "")
func _add_room(kind: String, q: Rect2i, side: int):
	var r = super(kind, q, side); if kind in D.BARN: _barns[r.id] = kind
	return r
func remove_room(id: int) -> String:
	var why := super(id)
	if why == "": _barns.erase(id)
	return why
func count_in(id: int) -> int: return _by.get(id, []).size()
func _booked(r) -> bool: return _leaving.has(r.id) or s.pigs.any(func(p): return p.room == r.id or p.back == r.id)
func clean(r) -> bool: return r.germs < D.GERMS.dirty and s.t >= r.dry
func dirt(r) -> float: return super(r) if not r.kind in D.BARN else clampf((r.germs - 0.35) * 0.6, 0.0, 0.4)

# ---------------------------------------------------------------- places inside a barn
## Every birth place: its middle, and which way the mother faces.
func crate_spots(r) -> Array:
	if _spots.has(r.id): return _spots[r.id]
	var out := []; var wide: bool = ((r.w - 1) / 2) * (r.h / 2) >= (r.w / 2) * ((r.h - 1) / 2)
	var a: int = r.w if wide else r.h; var b: int = r.h if wide else r.w; var cols := (a - 1) / 2; var left := ceili(cols / 2.0); var pad := (b - (b / 2) * 2) / 2.0
	for i in cols: for j in b / 2:
		var x := i * 2 + 1.0 + (1.0 if i >= left else 0.0) + (a - cols * 2 - 1) / 2.0; var y := j * 2 + 1.0 + pad
		out.append([Vector2(r.x + (x if wide else y), r.y + (y if wide else x)), (0.0 if i < left else PI) if not wide else (PI / 2 if i < left else -PI / 2)])
	_spots[r.id] = out; return out
func _free_crate(r) -> int:
	var used := {}; for p in s.pigs: if p.room == r.id and p.kind == "sow": used[p.crate] = true
	for i in crates(r): if not used.has(i): return i
	return -1
func _bounds(p, r) -> Rect2:
	var l := crate_spots(r) if r.kind == "farrow" else []; if p.crate >= l.size(): return Rect2(r.x, r.y, r.w, r.h)
	var c: Vector2 = l[p.crate][0]; return Rect2(c.x - 1.0, c.y - 1.0, 2.0, 2.0) if p.kind == "pig" else Rect2(c.x - 0.62, c.y - 0.62, 1.24, 1.24)
## Feeders stand in rows down the middle, so pigs can reach them from both sides.
func feeders(r) -> Array:
	var long: bool = r.w >= r.h; var a: float = maxf(r.w, r.h); var b: float = minf(r.w, r.h); var rows := 2 if b >= 7 else 1; var n := maxi(2, int(a / 2.6)); var out := []
	for j in rows: for i in n:
		var u := (i + 0.5) * a / n; var v := b * (j + 1) / (rows + 1.0); out.append(Vector2(r.x + (u if long else v), r.y + (v if long else u)))
	return out
## Feeders stand in the middle of a tile, so a way through that tile bends round them, and a line across one gets a corner.
func _round_feeders(path: Array, from: Vector2) -> Array:
	if _barns.is_empty() or path.is_empty(): return path
	var last := from; var out := []
	for i in path.size():
		var at: Vector2 = path[i]; var r = room_at(_tile(at))
		if r != null and r.kind in D.BARN and r.kind != "farrow":
			var on := Vector2(1, 0) if r.w >= r.h else Vector2(0, 1); var side := Vector2(on.y, on.x)
			for q in feeders(r):
				var a := Vector2((at - q).dot(on), (at - q).dot(side)); var b := Vector2((last - q).dot(on), (last - q).dot(side))       # as seen from the feeder: along it, and away from it
				if absf(a.x) < 0.74 and absf(a.y) < (0.62 if i < path.size() - 1 else 0.5):
					if i == path.size() - 1: a.y = 0.52 * signf(a.y if absf(a.y) > 0.05 else b.y + 0.001)       # the end stays on the side where the work is
					else: a.y = 0.64 * signf(b.y if absf(b.y) > 0.15 else a.y + 0.001)
					at = q + on * a.x + side * a.y
				if a.y * b.y < 0.0:
					var x := lerpf(b.x, a.x, b.y / (b.y - a.y))
					if absf(x) < 0.72: var way := signf(x if absf(x) > 0.1 else a.x + b.x + 0.01); out.append(q + on * way * 0.80 + side * 0.30 * signf(b.y)); out.append(q + on * way * 0.80 + side * 0.30 * signf(a.y))
		out.append(at); last = at
	return out
func trough_spot(r, k: float, back := 0.7) -> Vector2:
	if not r.kind in D.BARN: return super(r, k, back)
	var f := feeders(r); var u := k * f.size() * 2.0; var i := mini(int(u), f.size() * 2 - 1); var side := Vector2(0, 1) if r.w >= r.h else Vector2(1, 0); var along := Vector2(side.y, side.x)
	return f[i / 2] + side * (back - 0.05) * (1.0 if i % 2 else -1.0) + along * (u - i - 0.5) * 0.9
func _face(p, r) -> float:
	if not r.kind in D.BARN: return super(p, r)
	if p.crate >= 0 and p.kind == "sow": return crate_spots(r)[p.crate][1] if p.crate < crates(r) else 0.0
	var best := Vector2(p.x, p.y + 1.0); var near := 1.0e9
	for f in feeders(r): var d: float = f.distance_to(Vector2(p.x, p.y)); if d < near: near = d; best = f
	return atan2(best.x - p.x, best.y - p.y)
func _send(p, rid: int) -> void:
	var r = room(rid); p.crate = -1
	if r.kind == "farrow" and p.kind == "sow": p.crate = _free_crate(r)
	super(p, rid)
	if p.crate >= 0: p.path = find_path(Vector2(p.x, p.y), crate_spots(r)[p.crate][0])
func _choose(p, r) -> void:
	if p.kind == "sow" and p.crate >= 0 and r.kind == "farrow" and p.crate < crates(r):
		var c: Array = crate_spots(r)[p.crate]; p.act_t = rng.randf_range(4.0, 9.0); p.tx = c[0].x; p.ty = c[0].y
		if Vector2(p.x, p.y).distance_to(c[0]) > 0.2: p.act = "walk"; p.act_t = 1.5; return
		p.dir = c[1]; var roll := rng.randf(); p.act = "nurse" if p.st in ["farrow", "nurse"] and roll < 0.85 else "eat" if roll > 0.75 else "sleep"; return
	if p.mum and p.crate >= 0:
		var c: Vector2 = _bounds(p, r).get_center(); var mum = pig(p.mum); p.act_t = rng.randf_range(4.0, 9.0)
		if mum and rng.randf() < 0.65:
			var side := Vector2(cos(mum.dir), -sin(mum.dir)); var along := Vector2(sin(mum.dir), cos(mum.dir)); var at := Vector2(mum.x, mum.y) + side * _teat(p).x + along * _teat(p).y; p.act = "suckle"; p.tx = at.x; p.ty = at.y; return
		p.act = "sleep" if rng.randf() < 0.6 else "walk"; p.tx = c.x + rng.randf_range(-0.8, 0.8); p.ty = c.y + rng.randf_range(-0.8, 0.8); return
	if r.kind == "farrow" or p.mum or p.temper in ["escape", "shy", "cuddly"] and rng.randf() < 0.3: super(p, r); return
	# Two or three pigs to each side of a feeder. The rest lie down or stroll, spread over the whole barn.
	var each := 3 if r.kind == "nursery" else 2; var f := feeders(r); var n := f.size() * 2 * each; var used := {}
	for q in _by.get(r.id, []): if q.act == "eat" and q.id != p.id: used[q.get("slot", -1)] = true
	p.act_t = rng.randf_range(4.0, 9.0)
	if used.size() < n and rng.randf() < 0.18 + p.hunger * 0.5 + (0.12 if p.temper == "greedy" else 0.0):
		var j := rng.randi() % n; while used.has(j): j = (j + 1) % n
		var at := trough_spot(r, (j + 0.5) / n, 0.05 + (0.22 if r.kind == "nursery" else 0.28) + Body.of(self, p).z); p.slot = j; p.act = "eat"; p.tx = at.x; p.ty = at.y; return
	var close: bool = f.any(func(q): return absf(q.x - p.x) < 1.2 and absf(q.y - p.y) < 1.0)
	if not close and rng.randf() < (0.8 if p.temper == "lazy" else 0.62): p.act = "sleep"; p.act_t = rng.randf_range(8.0, 18.0); return
	var to := _spot_in(r); for i in 4: if f.any(func(q): return absf(q.x - to.x) < 1.2 and absf(q.y - to.y) < 1.0): to = _spot_in(r)
	p.act = "walk"; p.tx = to.x; p.ty = to.y

# ---------------------------------------------------------------- groups
## A group is all the pigs that came in or were weaned together. Its costs and results are kept until the last one has gone.
func _new_lot(list: Array, cost := 0.0, bought := false) -> int:
	s.lot_n += 1; var kg := 0.0; var names := {}
	for p in list: p.lot = s.lot_n; kg += real_kg(p); names[breed_name(p)] = names.get(breed_name(p), 0) + 1
	var top := ""; for k in names: if top == "" or names[k] > names[top]: top = k
	s.lots[s.lot_n] = {"id": s.lot_n, "n": list.size(), "breed": top, "day": s.day, "mixed": false, "bought": bought, "lost": 0, "sold": 0, "kg0": kg, "out": 0.0, "eat": 0.0, "feed": 0.0, "cost": cost, "value": 0.0}
	return s.lot_n
func _arrived(ids: Array, r, cost: float) -> void:
	if not r.kind in D.BARN: return
	var list: Array = ids.map(func(i): return pig(i)); var id := 0
	# More pigs for a group that has only just come in join that group.
	for k in s.lots: var l = s.lots[k]; if l.bought and s.day - l.day < 8.0 and s.pigs.any(func(p): return p.lot == k and p.room == r.id): id = k
	if id: var l = s.lots[id]; for p in list: p.lot = id; l.kg0 += real_kg(p); l.n += 1; l.cost += cost / list.size()
	else:
		id = _new_lot(list, cost, true); _enter(r, id)
	s.kpi.got += list.size(); _done("group")
## A group walks into a barn. Older pigs, or a barn nobody washed, pass their germs on.
func _enter(r, lot := 0) -> void:
	var others: bool = s.pigs.any(func(p): return p.room == r.id and p.lot != lot and not p.sale and not p.mum) if r.kind in D.GROWERS else false
	if others:
		r.germs = minf(1.0, r.germs + 0.35); _tip("mixed")
		for p in s.pigs: if p.room == r.id and s.lots.has(p.lot): s.lots[p.lot].mixed = true
		if s.lots.has(lot): s.lots[lot].mixed = true
	r.walk = s.t - rng.randf() * D.FIND.every * 0.5; r.stuck = ""
static func squeeze(cap: int) -> int: return int(cap * 1.15 + 0.001)
## An empty, washed barn if there is one. A group that has waited `late` days also takes an unwashed one, or moves in with others.
func _pick_barn(kind: String, n: int, late: float, not_in := 0):
	var best = null; var top := -1.0
	for r in rooms_of(kind):
		if r.id == not_in: continue
		var empty := not _booked(r); var free: int = (squeeze(capacity(r)) if empty else space(r)) if kind != "farrow" else space(r); var score := 0.0
		if free < 1 or (kind != "farrow" and free < mini(n, maxi(8, n / 2))): continue     # a group is never spread out a few pigs at a time
		if empty and clean(r): score = 100.0
		elif empty and (late > 4.0 if s.t >= r.dry else late > 2.0): score = 50.0
		elif not empty and (late > 9.0 or (kind in ["breed", "farrow"] and late > 3.0)): score = 20.0
		else: continue
		score += 10.0 if free >= n else 10.0 * free / n
		score -= 0.05 * maxf(0.0, free - n)
		if score > top: top = score; best = r
	return best
func _put(list: Array, r) -> void:
	for p in list: p.mum = 0; p.safe = maxf(p.safe, s.t + 8.0); _send(p, r.id)
	_file_out(list)
	if list: _enter(r, list[0].lot)
## What the pigs in a barn are waiting for: {act, left (seconds), n}. An empty barn gives {}.
func due(r) -> Dictionary:
	var here: Array = _by.get(r.id, []).filter(func(p): return not p.sale); if here.is_empty(): return {}
	match r.kind:
		"farrow", "breed":
			var left := -1.0; var act := ""; var n := 0
			for p in here:
				if p.kind != "sow": continue
				n += 1; var x := -1.0
				if p.st == "nurse": x = (D.WEAN - p.st_t) * D.DAY
				elif p.st == "farrow": x = (D.FARROWING - p.st_t + D.WEAN) * D.DAY
				elif p.st == "preg" and r.kind == "farrow": x = (p.get("term", D.GESTATION) - p.st_t + D.FARROWING + D.WEAN) * D.DAY
				elif p.st == "preg": x = (D.TO_BIRTH - p.st_t) * D.DAY
				else: continue
				var a := "birth" if p.st == "preg" and r.kind == "breed" else "wean"
				if act == "" or (x > left if r.kind == "farrow" else x < left): left = x; act = a
			return {"act": act if act else "rest", "left": maxf(0.0, left), "n": n}
		"nursery":
			var age := _mean_age(here); return {"act": "finish", "left": maxf(0.0, (D.TO_FINISH - age) * D.DAY / maxf(0.1, _mean_rate(here, r))), "n": here.size()}
	var kids := here.filter(func(p): return p.kind == "pig"); if kids.is_empty(): return {}
	return {"act": "sell", "left": maxf(0.0, (D.PRIME - 65.0 * 20.0 / 55.0 - _mean_age(kids)) * D.DAY / maxf(0.1, _mean_rate(kids, r))), "n": kids.size()}
static func _mean_age(list: Array) -> float: return list.reduce(func(n, p): return n + p.age, 0.0) / maxf(1.0, list.size())
func _mean_rate(list: Array, r) -> float:
	var n := 0.0; var k := maxi(1, list.size() / 6); var c := 0
	for i in range(0, list.size(), k): n += growth_rate(list[i], r); c += 1
	return n / maxf(1.0, c)

## Moves whatever is ready to move. `hurry` is the player's own click, which does not wait for the perfect barn.
func move_on(rid: int, hurry := true) -> String:
	var r = room(rid); if r == null: return T("Already gone")
	var here: Array = _by.get(r.id, []).filter(func(p): return not p.sale and p.path.is_empty()); var why := ""
	match r.kind:
		"breed": why = _to_birth(r, here, hurry); if why == "": return ""
		"nursery": return _to_finish(r, here, hurry)
		"finish": return T("These pigs stay here until they are sold")
	if r.kind in ["breed", "farrow"]:
		var no := _wean_barn(r, here, hurry)
		return no if r.kind == "farrow" or no == "" else why
	return why
func _to_birth(r, here: Array, hurry: bool) -> String:
	var preg := here.filter(func(p): return p.kind == "sow" and p.st == "preg" and p.ill != "asf"); preg.sort_custom(func(a, b): return a.st_t > b.st_t)
	if preg.is_empty(): return T("No mother here is expecting")
	var lead: float = preg[0].st_t; if lead < (D.TO_BIRTH if not hurry else 90.0): return T("They move to the birth barn six days before they are due")
	var group := preg.filter(func(p): return p.st_t >= lead - 10.0); var late := (lead - D.TO_BIRTH) * 2.0 + (12.0 if hurry else 0.0); var b = _pick_barn("farrow", group.size(), late)
	if b == null: return _stuck(r, T("No birth barn is free") if rooms_of("farrow") else T("Build a birth barn"), late > 4.0 or rooms_of("farrow").is_empty())
	group = group.slice(0, space(b)); _put(group, b); r.stuck = ""; _say("group", {"what": "birth", "n": group.size(), "to": room_name(b)}); return ""
func _wean_barn(r, here: Array, hurry: bool) -> String:
	var sows := here.filter(func(p): return p.kind == "sow"); var back := sows.filter(func(p): return p.st in ["ready", "rest"]) if r.kind == "farrow" else []
	if back and _sows_home(back): r.stuck = ""
	var due_now := sows.filter(func(p): return p.st == "nurse" and p.st_t >= D.WEAN); var rest := sows.filter(func(p): return p.st in ["farrow", "nurse"] and p.st_t < D.WEAN)
	if due_now.is_empty(): return T("The piglets still need their mothers") if sows else T("Nobody here")
	var late: float = due_now.reduce(func(n, p): return maxf(n, p.st_t), 0.0) - D.WEAN
	if not rest.is_empty() and late < 7.0 and not hurry: return T("Waiting for the last litters")
	var kids: Array = s.pigs.filter(func(p): return p.mum and due_now.any(func(q): return q.id == p.mum)); if hurry: late += 12.0
	if not rooms_of("nursery"): late += 6.0
	var b = _pick_barn("nursery", kids.size(), late)
	if b == null and late > 6.0: b = _pick_barn("finish", kids.size(), late)
	if b == null and late > 6.0: for q in rooms_of("grow"): if space(q) > 0 and (b == null or space(q) > space(b)): b = q
	if b == null: return _stuck(r, T("No nursery barn is free") if rooms_of("nursery") else T("Build a nursery barn"), late > 4.0 or rooms_of("nursery").is_empty())
	var free: int = squeeze(capacity(b)) if not _booked(b) and b.kind != "grow" else space(b); var go := kids.slice(0, free); var lot := _new_lot(go); _put(go, b)
	s.kpi.weaned.append([s.day, go.size()]); if s.kpi.weaned.size() > 40: s.kpi.weaned.pop_front()
	for q in due_now: if not s.pigs.any(func(p): return p.mum == q.id): q.st = "rest"; q.st_t = 0.0
	r.stuck = ""; if r.kind == "farrow": _sows_home(due_now.filter(func(p): return p.st == "rest"))
	_done("wean"); _say("group", {"what": "wean", "n": go.size(), "to": room_name(b), "lot": lot}); return ""
## Mothers go back to the breeding barn once their piglets have left.
func _sows_home(list: Array) -> bool:
	var all := true
	for p in list:
		var b = null; for q in rooms_of("breed") + rooms_of("mother"): if space(q) > 0: b = q; break
		if b: _send(p, b.id)
		else: all = false; room(p.room).stuck = T("The breeding barn is full")
	_file_out(list.filter(func(p): return not p.path.is_empty()))
	return all
func _to_finish(r, here: Array, hurry: bool) -> String:
	var by_lot := {}
	for p in here: by_lot[p.lot] = by_lot.get(p.lot, []) + [p]
	var why := T("They move on at about 30 kg")
	for k in by_lot:
		var list: Array = by_lot[k]; var age := _mean_age(list); var late := age - D.TO_FINISH
		if age < (45.0 if hurry else 52.0) or (late < 0.0 and not hurry and not _wait_for.has("nursery")): continue
		if hurry: late = maxf(late, 0.0) + 12.0
		if not rooms_of("finish"): late += 6.0
		var b = _mates(k, "finish") if list.size() <= 4 else null; if b == null: b = _pick_barn("finish", list.size(), late)
		if b == null and late > 6.0: for q in rooms_of("grow"): if space(q) > 0 and (b == null or space(q) > space(b)): b = q
		if b == null: why = _stuck(r, T("No finishing barn is free") if rooms_of("finish") else T("Build a finishing barn"), late > 5.0 or rooms_of("finish").is_empty()); continue
		var free: int = squeeze(capacity(b)) if (not _booked(b) and b.kind != "grow") or _mates(k, "finish") == b else space(b); var go := list.slice(0, free); _put(go, b); r.stuck = ""
		_say("group", {"what": "finish", "n": go.size(), "to": room_name(b), "lot": k}); why = ""
	return why
## The barn where the rest of a group already lives. One pig that stayed behind (at the surgeon, say) goes there, not to a barn of its own.
func _mates(lot: int, kind: String):
	for q in s.pigs:
		if q.lot != lot or q.sale or q.mum != 0: continue
		var g = room(q.room); if g != null and g.kind == kind: return g
	return null
func _stuck(r, why: String, now: bool) -> String:
	if now: r.stuck = why; if not quiet: _tip("nobarn")
	return why
func _tick_groups(away := false) -> void:
	_mix.clear(); _wait_for.clear()
	for id in _barns:
		var m := {}; for p in _by.get(id, []): if p.lot: m[p.lot] = m.get(p.lot, 0) + 1
		_mix[id] = m
	for r in rooms_of("farrow"): var q := due(r); if q.get("act", "") == "wean" and q.left < 60.0 and not rooms_of("nursery").any(func(b): return not _booked(b)): _wait_for["nursery"] = true
	for r in rooms_of("nursery"): var q := due(r); if q and q.left < 50.0 and not rooms_of("finish").any(func(b): return not _booked(b)): _wait_for["finish"] = true
	if s.auto.move or away:
		for r in barns(): if r.kind != "finish" and _by.has(r.id): move_on(r.id, false)
	if away:
		for r in barns(): if r.germs >= D.GERMS.dirty and not _booked(r): _washed(r)
	# Groups whose last pig has left go into the books.
	var alive := {}; for p in s.pigs: if p.lot: alive[p.lot] = true
	for k in s.lots.keys():
		if alive.has(k): continue
		var l = s.lots[k]; s.lots.erase(k); s.past_lots.push_front(l); if s.past_lots.size() > 12: s.past_lots.pop_back()
		if l.sold: _say("lot_done", {"lot": l, "profit": lot_profit(l)})
func lot_profit(l) -> int: return int(l.value - l.cost - l.feed)
## Kilos of feed for each kilo of growth, so far.
func lot_fcr(l) -> float:
	var now := 0.0; for p in s.pigs: if p.lot == l.id: now += real_kg(p)
	var gain: float = now + l.out - l.kg0; return l.eat / gain if gain > 40.0 else 0.0
func _leave(p, how: String) -> void:
	if s.lots.has(p.lot): var l = s.lots[p.lot]; l[how] += 1; l.out += real_kg(p); if how == "sold": l.value += p.value
func _sold(p) -> void: _leave(p, "sold"); s.kpi.kg += real_kg(p) if p.kind == "pig" else 0.0; super(p)
func _lose(p, piglet := false) -> void: if not p.has("gone"): _leave(p, "lost"); super(p, piglet)
func _remove(p, part: float) -> void: _leave(p, "lost"); super(p, part)
func _barn_ate(r, here: Array, kg: float) -> void:
	var m: Dictionary = _mix.get(r.id, {}); var n := 0; for k in m: n += m[k]
	for k in m: if s.lots.has(k): var l = s.lots[k]; l.eat += kg * m[k] / n; l.feed += kg * m[k] / n / D.SACK_KG * sack_price()

# ---------------------------------------------------------------- buying and mating whole groups
func group_size(r, breed: String) -> int: return space_for(r, breed)
func buy_group(breed: String, rid: int, half := false) -> String:
	var r = room(rid); if r == null: return T("Build a barn first")
	if not _booked(r) and not clean(r): return T("Wash and dry this barn first")
	var n := group_size(r, breed); return buy_pigs(breed, half, n, rid) if n > 0 else T("This barn is full")
## Days from now when birth places are taken: [from, to, mothers].
func birth_calendar() -> Array:
	var out := []
	for p in s.pigs:
		if p.kind != "sow" or not room(p.room if not p.back else p.back) or not _barns.has(p.room if not p.back else p.back): continue
		match p.st:
			"preg": out.append([maxf(0.0, D.TO_BIRTH - p.st_t), D.GESTATION - p.st_t + D.FARROWING + D.WEAN + 6.0])
			"farrow": out.append([0.0, D.FARROWING - p.st_t + D.WEAN + 6.0])
			"nurse": out.append([0.0, D.WEAN - p.st_t + 6.0])
			_: out.append([D.TO_BIRTH + 4.0, D.TO_BIRTH + 45.0])
	return out
func birth_places() -> int: return rooms_of("farrow").reduce(func(n, r): return n + capacity(r), 0)
## How many days until `n` more mothers fit in the birth barns, if they came today and were due as late as possible or as soon as possible.
func birth_gap(n: int) -> float:
	var list := birth_calendar(); var all := maxi(birth_places(), n)
	for d in range(12, 106, 3):
		var most := 0
		for q in range(d, d + 40, 5): most = maxi(most, list.reduce(func(c, x): return c + (1 if x[0] <= q and x[1] >= q else 0), 0))
		if most + n <= all: return d
	return -1.0
func sow_group(_breed := "") -> int:
	var free: int = rooms_of("breed").reduce(func(n, r): return n + space(r), 0); return mini(free, crates(rooms_of("farrow")[0]) if rooms_of("farrow") else 6)
## Mothers arrive expecting, at a stage that fits a gap in the birth barns.
func buy_mothers(breed: String, n: int) -> String:
	if rooms_of("breed").is_empty(): return T("Build a breeding barn first")
	if n < 1 or sow_group() < n: return T("The breeding barn has no room for %d more") % maxi(1, n)
	if _closed(n): return _closed(n)
	var cost := stock_cost(breed, D.PRICE_MOTHER) * n; if s.money < cost: return T("Not enough money")
	var gap := birth_gap(n); var stage_now := D.TO_BIRTH - (gap if gap >= 0.0 else 100.0); var ids := []; _pay(cost, "pigs")
	for i in n:
		var home = null; for r in rooms_of("breed"): if space(r) > 0: home = r; break
		var p := _make_pig("sow", breed, home.id, 260.0); p.away = true; p.st = "preg"; p.st_t = stage_now + rng.randf_range(-1.0, 1.0); p.parity = rng.randi_range(1, 2); p.father = _dose(D.PLANS[breed].father, false); s.pigs.append(p); ids.append(p.id)
	_truck("pigs", {"ids": ids, "n": n}, 2.0); _done("mother"); return ""
func ready_sows(rid: int) -> Array: return _by.get(rid, []).filter(func(p): return p.kind == "sow" and p.st == "ready" and p.ill == "" and p.order.is_empty() and not p.away)
## Lets the whole group catch up, so they are mated on the same day.
func mate_time(r) -> bool:
	var l := ready_sows(r.id); if l.is_empty(): return false
	return l.any(func(p): return s.t - p.get("since", s.t) > 40.0) or not _by.get(r.id, []).any(func(p): return p.kind == "sow" and p.st == "rest")
func group_mate_cost(rid: int, father: Dictionary) -> int: return 0 if father.has("own") else mate_cost(father.breed, father.star) * ready_sows(rid).size()
func mate_group(rid: int, father: Dictionary, by_me := true) -> String:
	var list := ready_sows(rid); if list.is_empty(): return T("No mother here is ready yet")
	if s.money < group_mate_cost(rid, father): return T("Not enough money")
	var boar = pig(father.own) if father.has("own") else null; if boar and s.t < boar.rest_t: return T("%s needs a rest") % boar.name
	for p in list:
		if boar: boar.rest_t = 0.0     # one male gives enough doses for a whole group
		var why := order_mate(p.id, father, by_me); if why and why != T("Already on your list") and not why.ends_with(T("is on it")) and p.order.is_empty(): return why
	_done("mate"); return ""

# ---------------------------------------------------------------- the AI systems
func has_ai() -> bool: return D.AI.any(func(k): return s.tech.has(k)) and not _barns.is_empty()
func _on(k: String) -> bool: return s.tech.has(k) and not s.cut
## From 0 to 1: how much the AI has learned from the pigs it has watched.
func learned() -> float: return 1.0 - exp(-s.ai.seen / D.SURE[2])
func sure() -> float: return lerpf(D.SURE[0], D.SURE[1], learned())
func weigh_error() -> float: return lerpf(D.LENS[0], D.LENS[1], learned()) if _on("scale") else D.EYE
func seen(p) -> float:
	var w := weight(p); return w if not _barns.has(p.room) or p.kind != "pig" else w * (1.0 + p.eye * weigh_error())
func sharp(p) -> bool: return s.tech.has("scale") or not _barns.has(p.room) or p.kind != "pig"
func _note(t: String, good := true) -> void:
	if quiet: return
	s.ai.log.push_front({"day": s.day, "t": s.t, "text": t, "good": good}); if s.ai.log.size() > 16: s.ai.log.pop_back()
func _show_ill(p) -> void:
	if not _barns.has(p.room): super(p); return
	p.hid = true
	if not has_ai(): _tip("rounds")
func _blocked(_p, r, ill: String) -> bool: return ill == "prrs" and r != null and r.kind in D.BARN and has_guard("filter") and rng.randf() < 0.75
func _detect(dt: float) -> void:
	var ok := sure(); var close := {}
	for w in s.staff: var r = room_at(_tile(Vector2(w.x, w.y))); if r: close[r.id] = true
	for p in s.pigs:
		if not p.hid: continue
		if p.ill == "" or not _barns.has(p.room): p.hid = false; continue
		var ears: float = ok / D.FIND.ai if _on("ears") and p.ill in D.COUGH else 0.0; var eyes: float = ok / (D.FIND.ai * 1.6) if _on("camera") else 0.0; var bot: float = 0.85 / D.FIND.robot if _on("rover") else 0.0; var near: float = 1.0 / D.FIND.near if close.has(p.room) else 0.0
		var all := ears + eyes + bot + near; if all <= 0.0 or rng.randf() > 1.0 - exp(-all * dt): continue
		var roll := rng.randf() * all; _found(p, "ears" if roll < ears else "camera" if roll < ears + eyes else "rover" if roll < ears + eyes + bot else "")
	# It is not always right: sometimes a healthy pig sets off the alarm.
	if (_on("ears") or _on("camera")) and rng.randf() < dt * D.FIND["false"] * (1.0 - 0.88 * learned()):
		var full := barns().filter(func(r): return r.alarm == 0 and count_in(r.id) > 3)
		if full: var r = full[rng.randi() % full.size()]; var h: Array = _by[r.id].filter(func(p): return p.ill == "" and not p.mum); if h: r.alarm = h[rng.randi() % h.size()].id; _tip("alarm"); _note(T("%s may be ill in the %s. Somebody is going to look.") % [pig(r.alarm).name, room_name(r).to_lower()])
## The player clicked on a pig that nobody knew was ill.
func spot(id: int) -> bool:
	var p = pig(id); if p == null or not p.get("hid", false) or p.ill == "": return false
	_found(p, ""); return true
func _found(p, by: String) -> void:
	p.hid = false; var nm: String = D.ILLS[p.ill].short; var where: String = room_name(room(p.room)).to_lower()
	if by: s.ai.right += 1; _note({"ears": T("Microphones heard %s cough in the %s: %s."), "camera": T("A camera saw that %s is ill in the %s: %s."), "rover": T("The robot found %s in the %s: %s.")}[by] % [p.name, where, nm])
	_say("found", {"id": p.id, "name": p.name, "ill": nm, "by": by, "room": p.room})

# ---------------------------------------------------------------- how a barn changes its pigs
func _barn_growth(p, r) -> float:
	var k := lerpf(1.09, 1.0, minf(1.0, r.germs * 1.6))     # Purdue: groups in clean barns gained 9% more a day
	if _on("feedai"): k *= 1.02 + 0.03 * learned()
	if p.mum == 0 and p.kind == "pig" and p.age < 55.0 and r.kind != "nursery": k *= 0.86
	return k
## Real pigs need about 2.6 kg of feed for each kilo they gain from weaning to market.
func _eats(_r) -> float: return 1.35 * (1.0 - (0.04 + 0.06 * learned()) if _on("feedai") else 1.0)
func _barn_risk(p, r) -> float: return lerpf(D.GERMS.quiet, D.GERMS.loud, r.germs) * (0.85 if has_guard("lock") and showers_on() else 1.0) * (1.5 if p.kind == "pig" and p.mum == 0 and p.age < 55.0 and r.kind != "nursery" else 1.0)
func _barn_temp(r) -> float: return 20.0 if not s.cut else maxf(s.temp, 12.0) + 6.0 + (4.0 if count_in(r.id) > 20 else 0.0)
func gear(r, kind: String) -> bool: return super(r, kind) and not (s.cut and r.kind in D.BARN and kind == "line")
func _contact(way: String, ids := []) -> void:
	if has_guard("lock") and showers_on() and way != "pigs" and not _barns.is_empty() and rng.randf() < 0.6: return
	super(way, ids)
func smell() -> float:
	if _barns.is_empty(): return super()
	var stink := 0.0; for p in s.pigs: if not p.mum and not p.away: stink += (0.0011 if has_guard("filter") else 0.0024) if _barns.has(p.room) else 0.006
	return clampf((stink + s.muck.size() * 0.012) * (0.70 if not rooms_of("biogas").is_empty() else 1.0) * (0.65 if has_guard("hedge") else 1.0), 0.0, 1.0)

# ---------------------------------------------------------------- power
## Nobody airs an empty barn: once it is washed and dry, most of it is switched off.
func power_cost() -> float: return barns().reduce(func(n, r): return n + r.w * r.h * (1.0 if _by.has(r.id) or not clean(r) else D.STANDBY), 0.0) * D.POWER * (0.4 if not rooms_of("biogas").is_empty() else 1.0)
func _storm() -> void:
	if quiet or _barns.is_empty() or rng.randf() > D.CUT.chance: return
	if has_guard("power"): _say("power_ok"); return
	s.cut = {"left": D.CUT.secs}; _tip("cut"); _say("cut", {})
func rent_power() -> String:
	if not s.cut: return T("The power is on")
	if s.money < D.CUT.rent: return T("Not enough money")
	_pay(D.CUT.rent, "power"); s.cut = {}; _say("power_on", {"rent": true}); return ""

# ---------------------------------------------------------------- one tick of the modern farm
func _tick_care(dt: float) -> void:
	super(dt)
	if s.kpi.is_empty(): return
	var sows := 0; for p in s.pigs: if p.kind == "sow": sows += 1
	s.kpi.sows = lerpf(s.kpi.sows, sows, minf(1.0, dt / 90.0)) if s.kpi.sows > 0.0 else float(sows)
	if _barns.is_empty(): return
	_pay(power_cost() * dt / 60.0, "power")
	if s.cut:
		s.cut.left -= dt
		for id in _barns: for p in _by.get(id, []): p.hp = maxf(6.0, p.hp - D.CUT.drain * dt)
		if s.cut.left <= 0.0: s.cut = {}; _say("power_on", {"rent": false})
	var n := 0
	for id in _barns:
		var r = room(id); var c := count_in(id); if c == 0: continue
		n += c; r.germs = minf(1.0 if r.kind != "breed" else maxf(0.35, r.germs), r.germs + D.GERMS.grow * dt * (1.6 if r.crowd > 1.1 else 1.0) * (0.7 if r.level > 1 else 1.0))
	if has_ai(): s.ai.seen += n * dt / 240.0
	_look_t -= dt; if _look_t <= 0.0: _look_t = 0.5; _detect(0.5)
	_group_t -= dt; if _group_t <= 0.0: _group_t = 1.0; _tick_groups()
func _while_away() -> void: if not _barns.is_empty(): _tick_groups(true)
func _washed(r) -> void: r.germs = 0.02; r.dry = s.t + D.GERMS.dry; s.muck = s.muck.filter(func(m): return m.room != r.id)

# ---------------------------------------------------------------- jobs in a barn
func _scan_barn(r) -> void:
	var here: Array = _by.get(r.id, [])
	if s.cut and not here.is_empty(): _need("power", "power:%d" % r.id, r, 0, 4.0, false)
	if here.is_empty():
		if r.germs >= D.GERMS.dirty and not _booked(r): _tip("wash"); _need("wash", "wash:%d" % r.id, r, 0, 88.0 if _wait_for.has(r.kind) else 52.0)
		return
	var ready_n := 0; var vacc := false
	for p in here:
		if p.ill == "asf": _need("isolate", "isolate:%d" % p.id, r, p.id, 170.0)
		elif p.ill and not p.hid: _need("treat", "treat:%d" % p.id, r, p.id, 70.0 + (100.0 - p.hp) * 0.3)
		if p.vac_order: vacc = true
		if p.kind == "sow":
			if p.st == "ready" and not p.has("since"): p.since = s.t
			elif p.st != "ready" and p.has("since"): p.erase("since")
			if p.st == "farrow" and not p.helped and p.stuck.is_empty(): _need("birth", "birth:%d" % p.id, r, p.id, 120.0)
			if p.st == "ready" and p.order: _need("mate", "mate:%d" % p.id, r, p.id, 60.0)
		elif not p.sale and ready(p): ready_n += 1
	if vacc: _need("vacc", "vacc:%d" % r.id, r, 0, 40.0)
	if ready_n: _need("ready", "ready:%d" % r.id, r, ready_n, 5.0, false)
	if mate_time(r): _need("heat", "heat:%d" % r.id, r, 0, 10.0, false)
	if r.alarm: _need("look", "look:%d" % r.id, r, 0, 58.0)
	if r.stuck: _need("nobarn", "nobarn:%d" % r.id, r, 0, 6.0, false)
	if not _on("rover") and s.t - r.walk > D.FIND.every: _need("round", "round:%d" % r.id, r, 0, 34.0 + minf(30.0, (s.t - r.walk - D.FIND.every) * 0.3), true, false)
	elif not _on("rover") and s.t - r.walk > D.FIND.every * 0.5: _need("round", "round:%d" % r.id, r, 0, 10.0, true, true)
## A slow walk up and down the barn.
func lap(r, n: int) -> Array:
	var out := []; var long: bool = r.w >= r.h
	for i in n:
		var u := (i + 0.5) / n; var v := 0.28 if i % 2 == 0 else 0.72; out.append(Vector2(r.x + r.w * (u if long else v), r.y + r.h * (v if long else u)))
	return out
func _work_more(w, r, p, dt: float, speed: float) -> bool:
	var j = w.job
	match j.kind:
		"wash":
			if r.germs < D.GERMS.dirty or _booked(r): return true
			w.carry = "hose"; var pts := lap(r, maxi(3, maxi(r.w, r.h) - 1))
			if _go(w, pts[j.at], dt, speed * 0.8) and _wait(w, dt, r.w * r.h * D.GERMS.wash * (0.5 if r.level > 1 else 1.0) / pts.size() / w.clean):
				j.at += 1; if j.at >= pts.size(): _washed(r); _done("wash"); _learn(w, "clean"); _say("washed", {"room": r.id, "name": room_name(r)}); return true
		"round":
			w.carry = "board"; var pts := lap(r, 3)
			if _go(w, pts[j.at], dt, speed) and _wait(w, dt, 0.8 / w.care):
				j.at += 1; if j.at < pts.size(): return false
				r.walk = s.t; _learn(w, "care")
				for q in _by.get(r.id, []): if q.hid and rng.randf() < minf(0.95, D.FIND.round * w.care): _found(q, "")
				return true
		"look":
			var q = pig(r.alarm); if q == null or q.room != r.id: r.alarm = 0; return true
			w.carry = "board"
			if _tend(w, q, "side", dt, speed) and _wait(w, dt, 1.0 / w.care):
				r.alarm = 0
				if q.hid: _found(q, "")
				else: s.ai.wrong += 1; _note(T("False alarm. %s is healthy.") % q.name, false); _say("false_alarm", {"name": q.name})
				return true
		_: return true
	return false
func _haste() -> float: return (1.05 if rooms_of("office").any(func(r): return r.level > 1) else 1.0) * (1.15 if _on("pilot") else 1.0)

# ---------------------------------------------------------------- the numbers in the control room
## Piglets raised per mother per year, feed per kilo, deaths and cost per kilo: the four numbers real pig companies are run by.
func numbers() -> Dictionary:
	var out := {"psy": 0.0, "fcr": 0.0, "dead": 0.0, "cost": 0.0, "days": s.day - s.kpi.from}
	var span := minf(219.0, out.days); var n := 0.0; for q in s.kpi.weaned: if q[0] >= s.day - span: n += q[1]
	if s.kpi.sows > 0.5 and span >= 110.0: out.psy = n / s.kpi.sows / span * 365.0
	var eat := 0.0; var gain := 0.0; var now := {}
	for p in s.pigs: if p.lot: now[p.lot] = now.get(p.lot, 0.0) + real_kg(p)
	for l in s.lots.values() + s.past_lots.slice(0, 5): eat += l.eat; gain += now.get(l.id, 0.0) + l.out - l.kg0
	if gain > 600.0: out.fcr = eat / gain
	var all: float = s.stats.born + s.kpi.got + s.stats.lost; if all >= 40.0: out.dead = 100.0 * s.stats.lost / all; out.known = true
	if s.kpi.past:
		var was = s.kpi.past[0]; var kg: float = s.kpi.kg - was.kg; if kg > 400.0: out.cost = (running_cost() - was.cost) / kg
	return out
## Everything spent on keeping pigs, without buildings and technology.
func running_cost() -> float:
	var n := 0.0; for k in s.books.out: if not k in ["building", "technology", "fines", "factory", "ads"]: n += s.books.out[k]
	return n
