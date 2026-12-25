extends "res://scripts/vet.gd"
## Who caught what from whom. A sick pig passes on the illness it has itself, every case remembers where it came from,
## and every outbreak can be told as a story afterwards: how it began, how it travelled, and what would have stopped it.
const Ill = preload("res://scripts/illness.gd")
var _via := {}                   # what is bringing African swine fever in at this moment
var _sick_t := 0.0

func _fill() -> void:
	super()
	if not s.has("sick"): s.sick = {}
	s.sick.merge({"open": [], "past": [], "n": 0})
static func catching(ill: String) -> bool: return ill != "" and Ill.CATCH[ill].on

# ---------------------------------------------------------------- how it gets into a pig
## How likely a pig is to fall ill has not changed. What it gets is now the illness of the sick pig beside it, or one that began by itself.
func _fall_ill(p, filth: float) -> void:
	var near := []; var sum := 0.0
	for q in _by.get(p.room, []): if q.ill and q.id != p.id and not q.has("gone"): near.append(q); sum += D.ILLS[q.ill].spread
	var beside := minf(sum, 4.0) * 0.0007; var alone := 0.00042 * (1.0 + 5.0 * pow(maxf(0.0, filth - 0.3) / 0.7, 2))
	if near.is_empty() or rng.randf() >= beside / (beside + alone): super(p, filth); return
	var roll := rng.randf() * sum; var from = near[-1]
	for q in near:
		roll -= D.ILLS[q.ill].spread
		if roll <= 0.0: from = q; break
	if not catching(from.ill) or not can_catch(p, from.ill): return
	if from.ill == "prrs" and rng.randf() < gift(p, "prrs") or _blocked(p, room(p.room), from.ill): return
	_catch(p, from.ill, _from_pig(from))
func can_catch(p, ill: String) -> bool: return p.ill == "" and s.t > p.safe and not p.away and not p.sale and not p.has("gone") and not protected(p, ill)
func _from_pig(q) -> Dictionary: return {"way": "pig", "id": q.id, "name": q.name, "room": q.room, "x": q.x, "y": q.y}
func _catch(p, ill: String, src := {}) -> void:
	p.src = src if src else {"way": _began(p, ill)}; p.ill = ill; p.ill_t = 0.0; _log_case(p); _show_ill(p)
func _began(p, ill: String) -> String:
	var r = room(p.room)
	match ill:
		"dysentery": return "muck" if r and dirt(r) > 0.45 else "carrier"
		"pneumonia": return "crowd" if r and r.kind in D.GROWERS and r.crowd > 1.0 else "carrier"
		"erysipelas": return "soil"
		"edema": return "wean"
		"wound": return "cut"
	return "outside"
# African swine fever has its own rules in care.gd. Here it only remembers which way it came.
func _contact(way: String, ids := []) -> void: _via = {"way": way}; super(way, ids); _via = {}
func _tick_plague(dt: float) -> void: _via = {"way": "boar"}; super(dt); _via = {}
func _job_done(w) -> void: _via = {"way": "boots", "who": w.name, "you": w.you, "room": w.get("mud", 0)}; super(w); _via = {}
func _infect(p) -> void:
	super(p); p.src = _via.duplicate()
	if _via.is_empty(): var l: Array = _by.get(p.room, []).filter(func(q): return q.id != p.id and (q.ill == "asf" or q.bug > 0.0)); p.src = _from_pig(l[rng.randi() % l.size()]) if l else {"way": "outside"}
func _show_asf(p) -> void:
	if p.get("src", {}).is_empty(): p.src = {"way": "outside"}
	super(p); _log_case(p); _known(p)
func _show_ill(p) -> void:
	super(p); if not p.get("hid", false): _known(p)
func _found(p, by: String) -> void: super(p, by); _known(p, by)

# ---------------------------------------------------------------- outbreaks
func outbreak(p):
	for o in s.sick.open: if o.ill == p.ill and o.cases.any(func(c): return c.id == p.id and c.how == ""): return o
	return null
func _joins(p):
	var q: Dictionary = p.src
	for o in s.sick.open:
		if o.ill != p.ill: continue
		if p.ill == "asf" or p.room in o.rooms or (q.has("room") and q.room in o.rooms) or (q.has("id") and o.cases.any(func(c): return c.id == q.id)): return o
	return null
func _log_case(p) -> void:
	if outbreak(p) != null: return
	var o = _joins(p); var r = room(p.room)
	if o == null: s.sick.n += 1; o = {"id": s.sick.n, "ill": p.ill, "t": s.t, "n": 0, "rooms": [], "kinds": {}, "cases": [], "last": s.t, "seen": false, "mixed": false, "bare": 0, "lost": 0, "ways": {}}; s.sick.open.append(o)
	o.n += 1; o.last = s.t; o.ways[p.src.way] = o.ways.get(p.src.way, 0) + 1
	if not p.room in o.rooms: o.rooms.append(p.room); o.kinds[p.room] = r.kind if r else "grow"
	if r and r.kind in D.BARN and _mix.get(r.id, {}).size() > 1: o.mixed = true
	if vaccine_for(p.ill) and not protected(p, p.ill): o.bare += 1
	o.cases.append({"id": p.id, "name": p.name, "room": p.room, "t": s.t, "end": 0.0, "how": "", "seen": false, "src": p.src, "x": p.x, "y": p.y})
	if o.cases.size() > 60: for i in range(1, o.cases.size()): if o.cases[i].how != "": o.cases.remove_at(i); break
## Somebody has seen that this pig is ill. The first pig of an outbreak is worth a warning, the rest show how it spreads.
func _known(p, by := "") -> void:
	var o = outbreak(p); if o == null: return
	var first: bool = not o.seen; o.seen = true; var c: Dictionary = o.cases.filter(func(q): return q.id == p.id)[-1]; c.seen = true; c.shown = s.t
	_say("case", {"id": p.id, "name": p.name, "ill": p.ill, "room": p.room, "first": first, "by": by, "src": p.src, "n": known(o), "risk": at_risk(p), "x": p.x, "y": p.y})
func known(o: Dictionary) -> int: return o.cases.filter(func(c): return c.seen).size()
func still_ill(o: Dictionary) -> Array: return o.cases.filter(func(c): return c.seen and c.how == "")
## How many pigs beside this one could catch what it has.
func at_risk(p) -> int: return _by.get(p.room, []).filter(func(q): return q.id != p.id and can_catch(q, p.ill)).size() if catching(p.ill) else 0
func _ended(p, how: String) -> void:
	var o = outbreak(p); if o == null: return
	for c in o.cases: if c.id == p.id and c.how == "": c.how = how; c.end = s.t
	if how == "lost": o.lost += 1
func _lose(p, piglet := false) -> void:
	if p.ill: _ended(p, "lost")
	super(p, piglet)
func _remove(p, part: float) -> void:
	if p.ill: _ended(p, "taken")
	super(p, part)
func _tick_care(dt: float) -> void:
	super(dt); _sick_t -= dt; if _sick_t > 0.0: return
	_sick_t = 1.0; var now := {}
	for p in s.pigs:
		if p.ill and not p.has("gone"):
			now[p.id] = p.ill
			if outbreak(p) == null:                  # a pig that was already ill in an older save
				if p.get("src", {}).is_empty(): p.src = {"way": "old"}
				_log_case(p); if not p.get("hid", false): var a = outbreak(p); a.seen = true; a.cases[-1].seen = true
	for o in s.sick.open.duplicate():
		for c in o.cases: if c.how == "" and now.get(c.id, "") != o.ill: c.how = "well"; c.end = s.t
		if s.t - o.last > 20.0 and o.cases.all(func(c): return c.how != "" and s.t - c.end > 6.0): _close_outbreak(o)
func _close_outbreak(o: Dictionary) -> void:
	s.sick.open.erase(o); if not catching(o.ill) or not o.seen or (o.n < 2 and o.lost == 0): return
	var q := story(o); s.sick.past.push_front(q); if s.sick.past.size() > 8: s.sick.past.pop_back()
	if o.n >= 3 and o.ill != "asf": _say("story", {"id": q.id, "ill": o.ill, "n": o.n, "lost": o.lost})
## Everything the tale needs, small enough to keep in the saved farm.
func story(o: Dictionary) -> Dictionary:
	var a: Dictionary = o.cases[0]; var hops := {}
	for c in o.cases: if c.src.way == "boots": var k := "%s>%s" % [c.src.get("room", 0), c.room]; if not hops.has(k): hops[k] = {"who": c.src.get("who", ""), "you": c.src.get("you", false), "from": o.kinds.get(c.src.get("room", 0), "grow"), "to": o.kinds.get(c.room, "grow"), "a": c.src.get("room", 0), "b": c.room, "n": 0}
	for c in o.cases: if c.src.way == "boots": hops["%s>%s" % [c.src.get("room", 0), c.room]].n += 1
	return {"id": o.id, "ill": o.ill, "t": o.t, "secs": s.t - o.t, "n": o.n, "lost": o.lost, "first": a.name, "where": o.kinds.get(a.room, "grow"), "room": a.room, "way": a.src.way, "wait": maxf(0.0, (a.end if a.end else s.t) - a.t), "beside": o.ways.get("pig", 0), "hops": hops.values(), "rooms": o.rooms.size(), "curbs": curbs(o, a)}
func vaccine_for(ill: String) -> String:
	for k in ["basic", "combined", "premium"]: if ill in D.VACCINES[k].covers: return k
	return ""
## What would have stopped it, the strongest first.
func curbs(o: Dictionary, a: Dictionary) -> Array:
	var out := []; var w: Dictionary = o.ways; var v := vaccine_for(o.ill)
	if w.has("boots"): out.append(["boots" if o.ill == "asf" else "shower"])
	if v and o.bare > 0: out.append(["vaccine", v, o.bare])
	if w.has("muck") or o.ill == "dysentery": out.append(["clean"])
	if w.has("crowd"): out.append(["space"])
	if o.mixed: out.append(["mix"])
	if o.ill == "asf":
		if w.has("feed") or w.has("market") or w.has("plant"): out.append(["wheel"])
		if w.has("boar") or w.has("stray"): out.append(["fence"])
		if w.has("pigs"): out.append(["quarantine"])
		if w.has("visitor"): out.append(["gate"])
	elif (a.end if a.end else s.t) - a.t > 40.0 and w.get("pig", 0) > 0: out.append(["soon", roundi((a.end if a.end else s.t) - a.t)])
	return out

# ---------------------------------------------------------------- where the risk is
## 2: catching pigs here that you know of. 1: something here makes an outbreak likely. 0: nothing to worry about.
func room_risk(r) -> Dictionary:
	var why := []; var ills := {}
	for p in _by.get(r.id, []): if p.ill and not p.get("hid", false) and catching(p.ill): ills[p.ill] = ills.get(p.ill, 0) + 1
	if r.kind in D.BARN and s.hyg.rule != "every":
		for b in barns(): if b.id != r.id and _by.get(b.id, []).any(func(p): return p.ill in D.HYG.travel and not p.hid): why.append(["walk", b.kind]); break
	if dirt(r) > 0.45 and not r.kind in D.BARN: why.append(["muck"])
	if r.get("trod", 0.0) > 0.12: why.append(["trod"])
	if r.kind in D.GROWERS and r.crowd > 1.05: why.append(["crowd"])
	if r.kind in D.BARN and _mix.get(r.id, {}).size() > 1: why.append(["mix"])
	if r.get("germs", 0.0) > 0.7: why.append(["germs"])
	if s.care.plague.get("stage", "") == "area" and s.care.plague.t > 0.0 and ways().any(func(w): return not w[1]): why.append(["fever"])
	return {"level": 2 if ills else 1 if why else 0, "ills": ills, "why": why}
## What somebody carries on boots and clothes right now, outside the pen or barn it came from. Only shown once you know that pigs there are ill.
func carries(w) -> String:
	var asf: bool = w.get("mud", 0) > 0; var from: int = w.mud if asf else w.get("from", 0); var ill: String = "asf" if asf else w.get("bug", "")
	var r = room(from); if ill == "" or r == null or rect(r).has_point(_tile(Vector2(w.x, w.y))): return ""
	return ill if _by.get(from, []).any(func(p): return p.ill == ill and not p.get("hid", false)) else ""
