extends "res://scripts/choices.gd"
## Nothing you build is stuck where it stands. A pen or a barn can be picked up, turned round, made bigger or made smaller, with its pigs and everything
## else inside. On a company site a building moves to another plot, and a tall one can lose its top floor again.

# ---------------------------------------------------------------- pens and barns on the farm
## What one tile of this room cost, with every improvement so far.
func tile_price(r) -> float:
	var n: float = D.ROOMS[r.kind].tile; for i in r.level - 1: n += D.LEVELS[r.kind][i].tile
	return n
func room_value(r) -> float:
	var n: float = build_cost(r.kind, rect(r)); for i in r.level - 1: var l = D.LEVELS[r.kind][i]; n += l.base + l.tile * r.w * r.h
	return n
func move_cost(r) -> int: return int(maxf(D.MOVE.least, snappedf(room_value(r) * D.MOVE.part, 10.0)))
## What it costs to give a room this place and size. Less than zero: you get money back.
func refit_cost(r, q: Rect2i, side: int) -> int:
	var old := rect(r); var n := 0.0; var more := q.get_area() - old.get_area()
	if q == old: return D.MOVE.gate if side != r.side else 0
	if not q.encloses(old) and not old.encloses(q): n += move_cost(r)
	return int(n + more * tile_price(r) * (1.0 if more > 0 else D.MOVE.back))
## What lives here now, and how much would fit in another size.
func _at_home(r) -> Array: return s.pigs.filter(func(p): return (p.room == r.id or p.back == r.id) and (p.kind == "sow" if r.kind == "farrow" else not p.mum))       # those away for an operation come back
func _needs_room(r) -> float: return _at_home(r).reduce(func(n, p): return n + (place(p) if r.kind in D.GROWERS else 0.0 if p.kind == "pig" and r.kind in D.MUMS else 1.0), 0.0)
func _fits(r, q: Rect2i) -> int: var t: Dictionary = r.duplicate(); t.merge({"x": q.position.x, "y": q.position.y, "w": q.size.x, "h": q.size.y}, true); return capacity(t)
func why_not_refit(id: int, q: Rect2i, side: int) -> String:
	var r = room(id); if r == null: return T("Already gone")
	var old := rect(r); if q == old and side == r.side: return T("It stands here now")
	if s.pigs.any(func(p): return p.table and Rect2(old).has_point(Vector2(p.x, p.y))): return T("Not during an operation")
	if q.size != old.size and r.kind in D.PENS + D.BARN.keys() + ["quarantine"]:       # birth places depend on the shape too, not only on the size
		var need := _needs_room(r); var fit := _fits(r, q)
		if need > fit + 0.001 and fit < capacity(r): var n := _at_home(r).size(); return T("Too small: %d live here, and it would hold %d") % [n, int(fit * n / need)]
	if q.get_area() < old.get_area():
		if r.kind == "feed": var w: int = r.w; var h: int = r.h; r.w = q.size.x; r.h = q.size.y; var most := store_max(); r.w = w; r.h = h; if s.sacks > most: return T("Too small for the feed that is in it")
	var at: int = s.rooms.find(r); s.rooms.remove_at(at); var why := why_not_here(r.kind, q, side, refit_cost(r, q, side)); s.rooms.insert(at, r); return why
## The gate stays where it is if it can, and otherwise goes to a side that is free.
func refit_side(id: int, q: Rect2i, like := -1) -> int:
	var r = room(id); if r == null: return 0
	var first: int = r.side if like < 0 else like
	for side in [first, 0, 3, 1, 2]: if not why_not_refit(id, q, side).begins_with(T("The gate")): return side
	return first
## Picks a room up and puts it down again. `turns` is how many quarters it was turned to the right.
func refit(id: int, q: Rect2i, side: int, turns := 0) -> String:
	var why := why_not_refit(id, q, side); if why: return why
	var r = room(id); var old := rect(r); var cost := refit_cost(r, q, side); if cost >= 0: _pay(cost, "building")
	else: s.money -= cost
	var a := Vector2(old.position); var b := Vector2(q.position); var was := Vector2(old.size); var now := Vector2(q.size); var whole: bool = old.get_area() == q.get_area()
	var shift := func(x: float, y: float, edge: float) -> Vector2:
		if not whole: return Vector2(x, y).clamp(b + Vector2(edge, edge), b + now - Vector2(edge, edge))
		var u := (Vector2(x, y) - a) / was; for i in turns: u = Vector2(1.0 - u.y, u.x)
		return (b + u * now).clamp(b + Vector2(edge, edge), b + now - Vector2(edge, edge))
	var ways := {}       # pigs on their way somewhere find a new way there
	for p in s.pigs:
		if p.away: continue
		if not p.path.is_empty(): var e: Vector2 = p.path[-1]; ways[p.id] = shift.call(e.x, e.y, 0.4) if Rect2(old).has_point(e) else e
		if p.room != id or not Rect2(old).has_point(Vector2(p.x, p.y)): continue
		var v: Vector2 = shift.call(p.x, p.y, 0.3); p.x = v.x; p.y = v.y; p.tx = v.x; p.ty = v.y; p.dir -= turns * PI / 2.0; if p.path.is_empty(): p.act = "idle"; p.act_t = rng.randf_range(0.5, 2.5)
	for m in s.muck: if m.room == id: var v: Vector2 = shift.call(m.x, m.y, 0.3); m.x = v.x; m.y = v.y
	if r.has("bot"): var v: Vector2 = shift.call(r.bot.x, r.bot.y, 0.5); r.bot.x = v.x; r.bot.y = v.y
	var carried := {}
	for w in s.staff:
		if Rect2(old).has_point(Vector2(w.x, w.y)): carried[w.id] = true; var v: Vector2 = shift.call(w.x, w.y, 0.3); w.x = v.x; w.y = v.y
	var d := door_of(q, side); var seats := {d: true}; var tiles := []
	for i in r.items:
		if i.kind == "latch": i.x = d.x; i.y = d.y; tiles.append(i); continue
		var u := Vector2(i.x - old.position.x, i.y - old.position.y) / Vector2(maxi(1, old.size.x - 1), maxi(1, old.size.y - 1)); if whole: for k in turns: u = Vector2(1.0 - u.y, u.x)
		var t := q.position + Vector2i((u * Vector2(q.size - Vector2i.ONE)).round()); var best := t; var near := INF
		for x in q.size.x: for y in q.size.y: var c := q.position + Vector2i(x, y); var far := Vector2(c - t).length(); if not seats.has(c) and far < near: near = far; best = c
		if near < INF: seats[best] = true; i.x = best.x; i.y = best.y; tiles.append(i)
	r.items = tiles; r.x = q.position.x; r.y = q.position.y; r.w = q.size.x; r.h = q.size.y; r.side = side; r.door = [d.x, d.y]; _room_moved(r)
	rebuild_nav()
	for w in s.staff:
		w.path = []; w.goal = null; if w.get("bath", {}) and w.bath.get("r", 0) == id: w.bath = {}
		var on = room_at(_tile(Vector2(w.x, w.y))); if on != null and on.id == id and not carried.has(w.id): var o := door_pos(r) + Vector2(SIDES[side]); w.x = o.x; w.y = o.y
	for p in s.pigs: if ways.has(p.id): p.path = find_path(Vector2(p.x, p.y), ways[p.id])
	_say("built", {"room": id}); _say("refit", {"room": id, "name": room_name(r), "cost": cost, "bigger": q.get_area() - old.get_area(), "holds": capacity(r)}); return ""
## Mothers keep a birth place each when a birth barn changes shape, and their piglets stay with them.
func _room_moved(r) -> void:
	_spots.erase(r.id); if r.kind != "farrow": return
	var most := crates(r); var used := {}; var to := {}; var mums: Array = s.pigs.filter(func(p): return p.room == r.id and p.kind == "sow" and p.crate >= 0)
	for p in mums: if p.crate < most and not used.has(p.crate): used[p.crate] = true; to[p.id] = p.crate
	for p in mums: if not to.has(p.id): for i in most: if not used.has(i): used[i] = true; to[p.id] = i; break
	var spots: Array = crate_spots(r); var moved := {}
	for p in mums: moved[p.crate] = to.get(p.id, 0); p.crate = to.get(p.id, 0); p.x = spots[p.crate][0].x; p.y = spots[p.crate][0].y; p.tx = p.x; p.ty = p.y
	for p in s.pigs:
		if p.room != r.id or p.kind != "pig" or p.crate < 0: continue
		p.crate = to.get(p.mum, moved.get(p.crate, mini(p.crate, most - 1))); var c: Vector2 = spots[p.crate][0]; p.x = clampf(p.x, c.x - 0.7, c.x + 0.7); p.y = clampf(p.y, c.y - 0.7, c.y + 0.7); p.tx = p.x; p.ty = p.y

# ---------------------------------------------------------------- buildings on a company site
func unit_value(u) -> float: return D.UNITS[u.kind].cost + (D.UNITS.tower.floor * maxi(1, u.floors.size()) if u.kind == "tower" else 0)
func _on_plot(si, plot: int):
	for u in si.units: if u.plot == plot: return u
	return null
## Whole buildings do walk: in Shanghai a school of 7,600 tonnes went 62 metres on moving legs. If the plot is taken, the two change places.
func unit_move_cost(sid: int, uid: int, plot: int) -> int:
	var si = site(sid); var u = unit(si, uid) if si else null; if u == null: return 0
	var o = _on_plot(si, plot); return int(snappedf((unit_value(u) + (unit_value(o) if o and o != u else 0.0)) * D.MOVE.site, 1000.0))
func why_not_move_unit(sid: int, uid: int, plot: int) -> String:
	var si = site(sid); var u = unit(si, uid) if si else null; if u == null: return T("It is already gone")
	if u.plot < 0 or plot < 0 or plot >= plots(si): return T("That does not work")
	if u.plot == plot: return T("It stands here now")
	if si.lock: return T("Not while there is swine fever here")
	var o = _on_plot(si, plot); if u.build or (o and o.build): return T("The builders are still busy here")
	return T("Not enough money") if s.money < unit_move_cost(sid, uid, plot) else ""
func move_unit(sid: int, uid: int, plot: int) -> String:
	var why := why_not_move_unit(sid, uid, plot); if why: return why
	var si = site(sid); var u = unit(si, uid); var o = _on_plot(si, plot); _pay(unit_move_cost(sid, uid, plot), "company"); if o: o.plot = u.plot
	u.plot = plot; _say("co_moved", {"site": sid, "unit": uid, "name": unit_name(si, u), "swap": o != null}); return ""
func why_not_drop_floor(sid: int, uid: int) -> String:
	var si = site(sid); var u = unit(si, uid) if si else null; if u == null: return T("It is already gone")
	if u.kind != "tower" or u.floors.size() < 2: return T("That does not work")
	if si.lock: return T("Not while there is swine fever here")
	if u.build: return T("The builders are still busy here")
	var f: Dictionary = u.floors[-1]; if f.use == "mums" and f.n > 0.0: return T("Mothers live there. Use it for growing pigs first")
	return T("The pigs up there are too small to sell. Wait until they weigh 60 kg") if f.n > 0.0 and f.kg < 60.0 else ""
func floor_back() -> float: return 0.25 * D.UNITS.tower.floor
func drop_floor(sid: int, uid: int) -> String:
	var why := why_not_drop_floor(sid, uid); if why: return why
	var si = site(sid); var u = unit(si, uid); var f: Dictionary = u.floors[-1]; if f.n > 0.0: _ship_floor(si, u, f)
	u.floors.pop_back(); _co_in(floor_back()); _best_t = 0.0; _say("co_floor_off", {"site": sid, "unit": uid, "name": unit_name(si, u)}); return ""
