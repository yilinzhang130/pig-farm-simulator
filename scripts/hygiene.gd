extends "res://scripts/barns.gd"
## People carry germs on hair, hands, clothes and boots. On a real modern farm everybody showers and puts on that barn's own clothes on the way in,
## showers again on the way out, and never walks from one barn into another. Here people do the same, or the pigs fall ill.
## Sources: Animals 2025, 15(17), 2521 (a 6,000-sow farm in Shandong); The Pig Site on swine fever. How strong each effect is, is an estimate.

var _in := {}                    # tile -> the barn it belongs to
var _locks := {}                 # room id -> where its shower room stands
var _bath := {}                  # room id -> who is in the shower, and when they were last seen there
var _bugs := {}                  # room id -> an illness that people can carry out of it
var _hyg_t := 0.0
var _new_here := false

func _fill() -> void:
	super()
	if not s.has("hyg"): s.hyg = {}
	s.hyg.merge({"rule": "every", "n": 0, "now": 0, "last": 0, "month": int(s.day / 30.0), "share": 0.0, "spread": 0, "unsafe": 0})
	for r in s.rooms: r.merge({"trod": 0.0})
	_map_barns()
	for w in s.staff: _slate(w); w.bath = {}; w.was = _in.get(_tile(Vector2(w.x, w.y)), 0); w.suit = w.was if s.hyg.rule == "every" else 0
func _slate(w) -> void: w.merge({"suit": 0, "soil": 0.3, "bug": "", "from": 0, "bath": {}, "apart": 0.0, "was": 0})
func _map_barns() -> void:
	_in.clear(); _locks.clear()
	for r in s.rooms: if r.kind in D.BARN: for x in r.w: for y in r.h: _in[Vector2i(r.x + x, r.y + y)] = r.id
func rebuild_nav() -> void:
	super(); _map_barns()
	for r in s.rooms: if r.kind in D.BARN: var l := lock_at(r); if l.cabin: nav.set_point_weight_scale(_tid(_tile(l.cab)), 6.0)       # others walk round it
func _add_room(kind: String, q: Rect2i, side: int): var r = super(kind, q, side); r.merge({"trod": 0.0}); return r
func remove_room(id: int) -> String:
	var why := super(id)
	if why == "": for w in s.staff: if w.get("suit", 0) == id: w.suit = 0; w.bath = {}
	return why

# ---------------------------------------------------------------- the shower rooms
## The shower stands against the outside of the wall, next to the gate: in from the yard, out into the barn.
func lock_at(r) -> Dictionary:
	if _locks.has(r.id): return _locks[r.id]
	var out := Vector2(SIDES[r.side]); var along := Vector2(absf(out.y), absf(out.x)); var d := door_pos(r); var taken := {}; var best := {}
	for q in s.rooms: taken[_tile(door_pos(q) + Vector2(SIDES[q.side]))] = true
	for k in [1, -1, 2, -2, 3, -3]:
		var t: Vector2 = d + along * k; var o := t + out; var q := Vector2i(floori(o.x), floori(o.y))
		if not Rect2(r.x, r.y, r.w, r.h).has_point(t) or q.x < 0 or q.y < 0 or q.x >= D.W or q.y >= D.H + D.LANE or taken.has(q) or room_at(q): continue
		best = {"in": t, "cab": o, "wait": d + out, "face": out, "cabin": true}; break
	if best.is_empty(): best = {"in": d, "cab": d + out, "wait": d + out, "face": out, "cabin": false}       # no room beside the gate: they wash at the gate
	_locks[r.id] = best; return best
func _gate_lock() -> Dictionary: return {"in": Vector2(D.W - 0.5, D.H + 0.6), "cab": Vector2(D.W + 1.75, D.H - 0.40), "wait": Vector2(D.W - 0.5, D.H + 0.6), "face": Vector2(0, 1), "cabin": true}
func showers_on() -> bool: return s.hyg.rule != "none"
## Which rule holds. The shower block at the farm gate has to be there before people can use it.
func shower_cost(rule: String) -> int: return D.GUARD.lock.cost if rule == "gate" and not has_guard("lock") else 0
func set_showers(rule: String) -> String:
	if shower_cost(rule): var why := buy_guard("lock"); if why: return why
	s.hyg.rule = rule
	for w in s.staff: _slate(w); if w.bath.get("st", 0) < 1: w.bath = {}
	if rule != "every": for w in s.staff: w.suit = 0
	return ""
## The shower that has to come first before somebody can go to this place: [which barn, on the way in]. The farm gate is barn 0.
func _next_shower(w, to: Vector2) -> Array:
	if _in.is_empty() or s.hyg.rule == "none": return []
	if not w.has("suit"): _slate(w)
	var goal: int = _in.get(_tile(to), 0)
	if s.hyg.rule == "gate": return [0, true] if goal and w.soil >= D.HYG.gate and has_guard("lock") and w.has("queue") and not _in.has(_tile(Vector2(w.x, w.y))) else []
	if w.suit and not _barns.has(w.suit): w.suit = 0
	if w.suit and w.suit != goal: return [w.suit, false]
	return [goal, true] if goal and w.suit != goal else []
func _go(w, to: Vector2, dt: float, speed: float) -> bool:
	var q := _next_shower(w, to)
	if q: _shower(w, q[0], q[1], dt, speed); return false
	return super(w, to, dt, speed)
func _tend(w, p, how: String, dt: float, speed: float) -> bool:
	var q := _next_shower(w, Vector2(p.x, p.y))
	if q: _shower(w, q[0], q[1], dt, speed); return false
	return super(w, p, how, dt, speed)
func _free(id: int, w) -> bool: var b: Array = _bath.get(id, []); return b.is_empty() or b[0] == w.id or s.t - b[1] > 0.5
## Straight there, through the doors of the shower room. True once there.
func _slide(w, to: Vector2, dt: float, speed: float) -> bool:
	var step := to - Vector2(w.x, w.y); w.path = []; w.goal = null
	if step.length() < 0.06: return true
	w.moving = true; w.dir = lerp_angle(w.dir, atan2(step.x, step.y), minf(1.0, dt * 12.0)); step = step.limit_length(minf(3.6, speed) * dt); w.x += step.x; w.y += step.y; return false
func _shower(w, id: int, inward: bool, dt: float, speed: float) -> void:
	if not w.bath or w.bath.r != id or w.bath.into != inward: w.bath = {"r": id, "into": inward, "st": 0, "t": 0.0, "need": D.HYG.gate_secs if id == 0 else D.HYG.enter if inward else D.HYG.leave}
	var b: Dictionary = w.bath; var r = room(id) if id else null; var l: Dictionary = _gate_lock() if id == 0 else lock_at(r); w.tend = ""
	match b.st:
		0:
			b.seen = s.t
			var free: bool = id == 0 or _free(id, w); var from: Vector2 = l["in"] if not inward or id == 0 else l.cab if free else l.wait
			if super._go(w, from, dt, speed) and free: b.st = 1; w.path = []; w.goal = null; _bath[id] = [w.id, s.t]
		1:
			_bath[id] = [w.id, s.t]
			if _slide(w, l.cab, dt, speed):
				b.t += dt; w.dir = lerp_angle(w.dir, atan2(l.face.x, l.face.y), minf(1.0, dt * 9.0))
				if b.t >= b.need: b.st = 2; _rinsed(w, id, inward)
		2:
			_bath[id] = [w.id, s.t]
			if (not inward and id != 0) or _slide(w, l["in"], dt, speed): w.bath = {}; _bath.erase(id); w.was = _in.get(_tile(Vector2(w.x, w.y)), 0)
func _rinsed(w, id: int, inward: bool) -> void:
	w.soil = 0.0; w.bug = ""; w.mud = 0; w.suit = id if inward else 0; s.hyg.n += 1; s.hyg.now += 1; _pay(D.HYG.cost, "showers"); _tip("shower")
## Called for everybody who works here, before anything else they do. True while they are busy getting clean.
func _washing(w, dt: float, speed: float) -> bool:
	if not w.has("suit"): _slate(w)
	if _in.is_empty(): return false
	if w.apart > 0.0:
		if s.t >= w.apart: w.apart = 0.0; _rinsed(w, 0, false); return false
		var l := _gate_lock(); var there: bool = w.x > D.W or super._go(w, l["in"], dt, speed)
		if there and _slide(w, l.cab, dt, speed): w.dir = lerp_angle(w.dir, 0.0, minf(1.0, dt * 6.0))
		return true
	if w.x > D.W and not w.bath: _slide(w, _gate_lock()["in"], dt, speed); return true
	if w.bath and w.bath.st >= 1: _shower(w, w.bath.r, w.bath.into, dt, speed); return true
	if w.bath and s.t - w.bath.get("seen", 0.0) > 0.6: w.bath = {}        # something else came up on the way there
	_tread(w, dt); return false
func in_shower(w) -> bool: return w.get("bath", {}).get("st", 0) == 1 and w.bath.t > 0.0
func apart(w) -> bool: return w.get("apart", 0.0) > s.t
## Out of sight, inside the shower block at the farm gate.
func inside(w) -> bool: return w.x > D.W and (in_shower(w) or apart(w)) and Vector2(w.x, w.y).distance_to(_gate_lock().cab) < 0.2
## The kind of barn whose clothes somebody is wearing.
func suit(w) -> String: return _barns.get(w.get("suit", 0), "")
## People like to finish what there is to do in a barn before they shower out again.
func _stay(w, n: Dictionary) -> float: return D.HYG.stay if n.room == w.get("suit", 0) and n.room else 0.0

# ---------------------------------------------------------------- what they carry
func _tread(w, dt: float) -> void:
	var here: int = _in.get(_tile(Vector2(w.x, w.y)), 0)
	if here != w.was:
		w.was = here; if here and w.suit != here: _walk_in(w, room(here))
	if here:
		w.soil = move_toward(w.soil, maxf(room(here).germs, 0.8 if _bugs.has(here) else 0.0), dt * 0.05)
		if _bugs.has(here): w.bug = _bugs[here]; w.from = here
	else: w.soil = minf(1.0, w.soil + dt * D.HYG.yard)
## Somebody walks into a barn in the clothes they had on.
func _walk_in(w, r) -> void:
	var boots := 0.55 if has_guard("boots") else 1.0; r.trod = minf(1.0, r.trod + w.soil * D.HYG.tread * boots); s.hyg.unsafe += 1
	if w.bug == "" or w.from == r.id or rng.randf() > D.HYG.carry * boots: return
	var list: Array = _by.get(r.id, []).filter(func(p): return p.ill == "" and not p.mum and not p.away and not p.sale and not p.has("gone") and s.t > p.safe and not protected(p, w.bug))
	if list.is_empty(): return
	var from = room(w.from); s.hyg.spread += 1; _tip("carried")
	for i in 1 + int(list.size() * D.HYG.many): var p = list.pop_at(rng.randi() % list.size()); _catch(p, w.bug, {"way": "boots", "who": w.name, "you": w.you, "room": w.from})
	_say("carried", {"name": w.name, "you": w.you, "from": room_name(from) if from else "", "to": room_name(r), "room": r.id, "ill": D.ILLS[w.bug].short})
func _tick_care(dt: float) -> void:
	super(dt)
	if _in.is_empty(): return
	var busy := 0.0; for w in s.staff: if w.get("bath", {}): busy += 1.0
	s.hyg.share = lerpf(s.hyg.share, busy / maxf(1.0, s.staff.size()), minf(1.0, dt / 40.0)); _hyg_t -= dt
	if _hyg_t > 0.0: return
	_hyg_t = 1.0; _bugs.clear(); var m := int(s.day / 30.0)
	if m != s.hyg.month: s.hyg.last = s.hyg.now; s.hyg.now = 0; s.hyg.month = m
	for p in s.pigs: if p.ill in D.HYG.travel and _barns.has(p.room) and not p.has("gone"): _bugs[p.room] = p.ill
	for r in s.rooms: r.trod = maxf(0.0, r.get("trod", 0.0) - D.HYG.fade)
func _barn_risk(p, r) -> float: return super(p, r) * (D.HYG.safe if s.hyg.rule == "every" else 1.0) * (1.0 + D.HYG.risk * r.get("trod", 0.0))
func _contact(way: String, ids := []) -> void:
	if _new_here: return                                # they wait two days before they meet a pig
	if not _in.is_empty() and s.hyg.rule == "none" and way != "pigs" and rng.randf() < 0.5: super(way, ids)
	super(way, ids)
func hire(i: int) -> String:
	_new_here = has_guard("lock") and not _in.is_empty() and showers_on(); var held := _new_here; var why := super(i); _new_here = false
	if why: return why
	var w = s.staff[-1]; _slate(w); if held: w.apart = s.t + D.HYG.apart * D.DAY; w.x = D.W - 0.5; w.y = D.H + 2.3
	return why
func put_down(id: int, at: Vector2) -> void:
	super(id, at); var w = person(id); if w == null: return
	_slate(w); w.bath = {}; if _in.get(_tile(Vector2(w.x, w.y)), 0) != w.suit: w.suit = 0; w.was = 0
func ways() -> Array:
	var out := super(); if not _in.is_empty(): out.append([T("People, from barn to barn"), s.hyg.rule == "every", "shower", D.SHOWERS.every.text])
	return out
func protect() -> String:
	if not _in.is_empty(): set_showers("every")
	return super()
func catch_up(seconds: float) -> Dictionary:
	for w in s.staff: w.bath = {}; w.apart = 0.0
	for r in s.rooms: r.trod = 0.0
	return super(seconds)
