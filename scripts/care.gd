extends "res://scripts/core.gd"
## How you treat your pigs, what the inspector and the village think of it, and African swine fever, the disease nobody can cure.
## Everything here waits while the player is away.

var _care_t := 0.0
var _now := {}                   # what the inspector would write down today, renewed every second

## Adds this part of the game to a farm saved by an older version.
func _fill() -> void:
	var old: bool = not s.has("care") and s.t > 60.0
	super()
	if not s.has("care"): s.care = {}
	s.care.merge({"gear": {}, "shut": false, "plague": {}, "plague_t": D.PLAGUE.old if old else D.PLAGUE.first, "past": 0, "boost": 0.0,
		"village": 62.0, "ask": {}, "ask_t": 120.0, "caller": {}, "visit": {}, "visit_t": 240.0 if old else D.VISIT_FIRST, "visits": 0, "mark": "", "score": 0.0, "faults": []})
	for r in s.rooms: r.merge({"stock": "normal", "crowd": 0.0})
	for p in s.pigs: p.merge({"bug": 0.0, "back": 0, "hold": 0.0})
	for p in s.pigs:
		p.ill = D.OLD_ILLS.get(p.ill, p.ill)
		for k in D.OLD_ILLS: if p.vac.has(k): p.vac[D.OLD_ILLS[k]] = p.vac[k]; p.vac.erase(k)
	if not s.stats.has("fever"): s.stats.fever = 0
	s.auto.merge({"guard": s.auto.all, "care": s.auto.all})

func _tick_care(dt: float) -> void:
	_care_t -= dt
	if _care_t <= 0.0: _care_t = 1.0; _now = farm_care()
	_tick_plague(dt); _tick_visit(dt); _tick_village(dt)
	for r in s.rooms: if r.kind == "quarantine": _tick_quarantine(r, dt)
func has_guard(k: String) -> bool: return s.care.gear.has(k)
func buy_guard(k: String) -> String:
	if has_guard(k): return T("You already have this")
	if s.money < D.GUARD[k].cost: return T("Not enough money")
	_pay(D.GUARD[k].cost, "building"); s.care.gear[k] = true; _say("guard", {"id": k, "name": D.GUARD[k].name}); return ""
## People who do not work here: the inspector, and a neighbour at the gate. They are drawn like everyone else.
func guests() -> Array: return [s.care.visit, s.care.caller].filter(func(g): return not g.is_empty())
func _guest(kind: String, nm: String, at: Vector2) -> Dictionary:
	return {"id": _id(), "kind": kind, "name": nm, "you": false, "held": false, "rest": false, "job": null, "carry": "", "energy": 1.0, "x": at.x, "y": at.y, "dir": 0.0, "path": [], "goal": null, "moving": false, "t": 0.0, "slow": 0.0}

# ---------------------------------------------------------------- how you treat your pigs
func set_stock(rid: int, how: String) -> void:
	var r = room(rid)
	if r == null or not r.kind in D.GROWERS: return
	r.stock = how
	if how == "packed": _tip("packed")
## The five things the inspector looks at in one pen, from 0 to 1, and the total.
func pen_care(r) -> Dictionary:
	var n := 0; var hp := 0.0; var ill := 0; var bad := 0.0
	for p in _by.get(r.id, []):
		if p.mum: continue
		n += 1; hp += p.hp; bad += absf(strain(p, r)); if p.ill: ill += 1
	if n == 0: return {}
	var q := {"space": clampf(1.0 - (r.crowd - 0.72) * 1.05, 0.0, 1.0) if r.kind in D.GROWERS else 0.6 if r.kind == "farrow" else 0.85, "clean": 1.0 - minf(1.0, dirt(r) * 1.4), "comfort": 1.0 - minf(1.0, bad / n / 10.0), "health": clampf(hp / n / 100.0 * (1.0 - 1.5 * ill / float(n)), 0.0, 1.0)}
	q.joy = minf(1.0, (0.20 if r.kind == "grow" else 0.35 if r.kind in D.BARN else 0.45) + (0.40 if has_item(r, "ball") else 0.0) + (0.30 if has_item(r, "straw") else 0.0) + (0.30 if has_item(r, "shower") else 0.0) + (0.10 if r.level > 1 or r.kind in D.BARN else 0.0))
	q.score = 0.0; for k in D.PARTS: q.score += q[k] * D.PARTS[k].share
	q.n = n; return q
func _pens() -> Array: return s.rooms.filter(func(r): return r.kind in D.PENS)
## The whole farm, counted by pig. A mother counts for three.
func farm_care() -> Dictionary:
	var sum := {"score": 0.0, "n": 0.0}; for k in D.PARTS: sum[k] = 0.0
	for r in _pens():
		var q := pen_care(r); if q.is_empty(): continue
		var w: float = q.n * (1.0 if r.kind in D.GROWERS else 3.0); sum.n += w
		for k in D.PARTS: sum[k] += q[k] * w
		sum.score += q.score * w
	if sum.n > 0.0: for k in sum: if k != "n": sum[k] /= sum.n
	return sum
func care_now() -> Dictionary:
	if _now.is_empty(): _index(); _now = farm_care()
	return _now
static func mark_for(score: float) -> String:
	for m in D.MARK_ORDER: if score >= D.MARKS[m].from: return m
	return "D"
func _mark_rate() -> float: return D.MARKS[s.care.mark].price if s.care.mark else 1.0
## People like working on a farm where the pigs are happy, and tire sooner where they are not.
func _tire() -> float: return clampf(1.0 + (0.74 - care_now().score) * 1.2, 0.82, 1.25) if care_now().n > 0.0 else 1.0
## Everything the inspector would write down, worst pen first: [{room, part, low}].
func faults() -> Array:
	var out := []
	for r in _pens():
		var q := pen_care(r); if q.is_empty(): continue
		for k in D.PARTS: if q[k] < D.PARTS[k].low: out.append({"room": r.id, "part": k, "low": D.PARTS[k].low - q[k]})
	out.sort_custom(func(a, b): return a.low > b.low); return out
## Pens get a thorough clean only when somebody asks for it: a farmer who is short of hands feeds and cures first.
func _tidy(r) -> bool: return s.t < r.get("tidy", 0.0)
func tidy_all() -> void: for r in _pens(): r.tidy = s.t + 60.0

# ---------------------------------------------------------------- the inspector
func herd() -> int: return s.pigs.reduce(func(n, p): return n + (1 if not p.mum and not p.away else 0), 0)
func _tick_visit(dt: float) -> void:
	var c: Dictionary = s.care; var v: Dictionary = c.visit
	if v.is_empty():
		# Nobody inspects a farm with a handful of pigs, or drives around while African swine fever is about.
		if c.visit_t > D.VISIT_WARN + 1.0 or (c.plague.is_empty() and herd() >= D.VISIT_PIGS):
			var was: float = c.visit_t; c.visit_t -= dt * (2.0 if c.village < 25.0 and c.visit_t > D.VISIT_WARN * 2.0 else 1.0)
			if was > D.VISIT_WARN and c.visit_t <= D.VISIT_WARN: _tip("inspect"); _say("inspect_soon", {"secs": D.VISIT_WARN})
		elif c.visit_t < D.VISIT_WARN: c.visit_t = D.VISIT_WARN + 1.0
		if c.visit_t > 0.0: return
		var stops := _pens().filter(func(r): return not _by.get(r.id, []).is_empty())
		while stops.size() > 5: stops.remove_at(rng.randi() % stops.size())
		stops.sort_custom(func(a, b): return a.x + a.y * 0.3 < b.x + b.y * 0.3)
		v = _guest("inspector", T("Inspector Fang"), Vector2(0.5, 21.5)); v.merge({"stops": stops.map(func(r): return r.id), "at": 0, "sum": 0.0, "n": 0.0, "bad": [], "out": false}); v.carry = "board"
		c.visit = v; _say("inspect_here", {}); return
	v.moving = false; v.job = null
	if v.at < v.stops.size():
		var r = room(v.stops[v.at]); v.slow += dt
		if r == null: v.at += 1; v.slow = 0.0; return
		if _go(v, door_pos(r) + Vector2(SIDES[r.side]) * 0.75, dt, 2.3) or v.slow > 30.0:
			v.dir = lerp_angle(v.dir, atan2(-SIDES[r.side].x, -SIDES[r.side].y), minf(1.0, dt * 6.0)); v.job = {"kind": "write", "key": "", "t": 0.0}; v.t += dt
			if v.t >= 3.0:
				var q := pen_care(r); v.t = 0.0; v.slow = 0.0; v.at += 1
				if not q.is_empty():
					var w: float = q.n * (1.0 if r.kind in D.GROWERS else 3.0); v.sum += q.score * w; v.n += w
					for k in D.PARTS: if q[k] < D.PARTS[k].low: v.bad.append({"room": r.id, "part": k, "low": D.PARTS[k].low - q[k]})
	elif not v.out: v.out = true; _inspected(v)
	else:
		v.slow += dt; v.carry = ""
		if _go(v, Vector2(0.5, 21.5), dt, 2.6) or v.slow > 40.0: c.visit = {}
func _inspected(v: Dictionary) -> void:
	var c: Dictionary = s.care; var score: float = v.sum / v.n if v.n > 0.0 else care_now().score; var m := mark_for(score); var was: String = c.mark; var fine := 0
	c.mark = m; c.score = score; c.visits += 1; c.faults = v.bad; c.visit_t = D.MARKS[m].next; if c.visits > 1 or m != "D": _rep(D.MARKS[m].rep)
	if m == "A": c.village = minf(100.0, c.village + 5.0)
	# The first visit is a practice run. After that a D costs money, but never more than a farm can bear.
	if m == "D" and c.visits > 1: fine = int(minf(60.0 + 6.0 * herd(), maxf(0.0, s.money) * 0.08))
	if fine: _pay(fine, "fines")
	_say("inspected", {"mark": m, "was": was, "fine": fine, "faults": v.bad.size(), "first": c.visits == 1})

# ---------------------------------------------------------------- the village
## From 0 to 1: how strongly your farm smells from the road.
func smell() -> float:
	var stink := 0; for p in s.pigs: if p.ill == "dysentery": stink += 1
	return clampf((herd() * 0.006 + s.muck.size() * 0.012 + stink * 0.04) * (0.70 if not rooms_of("biogas").is_empty() else 1.0) * (0.65 if has_guard("hedge") else 1.0), 0.0, 1.0)
func village_word() -> String: var v: float = s.care.village; return T("Happy") if v >= D.FRIENDS else T("Fine") if v >= 45.0 else T("Grumbling") if v >= 25.0 else T("Angry")
func _tick_village(dt: float) -> void:
	var c: Dictionary = s.care; var g: Dictionary = c.caller
	c.village = move_toward(c.village, clampf(77.0 - smell() * 68.0 + (s.rep - 50.0) * 0.12, 5.0, 95.0), dt * 0.09)
	if c.village >= D.FRIENDS and s.rep < 75.0: s.rep = minf(75.0, s.rep + dt * 0.010)
	elif c.village < 25.0 and s.rep > 35.0: s.rep = maxf(35.0, s.rep - dt * 0.018)
	c.ask_t -= dt
	if c.ask.is_empty():
		if c.village < 40.0 and c.ask_t <= 0.0 and herd() >= 6 and g.is_empty() and not c.shut: _moan(D.MOANS[rng.randi() % D.MOANS.size()])
	else:
		c.ask.left -= dt
		if c.ask.left <= 0.0: answer("no")
	if g.is_empty(): return
	g.moving = false
	if c.ask.is_empty():
		if _go(g, Vector2(D.W - 0.5, 22.5), dt, 2.0) or g.slow > 40.0: c.caller = {}
		g.slow += dt
	elif _go(g, Vector2(13.5, 22.5), dt, 2.0): g.dir = lerp_angle(g.dir, PI, minf(1.0, dt * 5.0))
func _moan(line: String) -> void:
	var c: Dictionary = s.care; var who: String = D.FOLK[rng.randi() % D.FOLK.size()]
	c.ask = {"who": who, "line": line, "left": D.ASK_TIME}; c.caller = _guest("neighbour", who, Vector2(D.W - 0.5, 22.5)); _tip("village"); _say("moan", {"who": who, "line": line})
func ham_cost() -> int: return 40 + 2 * herd()
## What you say to a neighbour at the gate: "hedge", "ham", "clean" or "no".
func answer(how: String) -> String:
	var c: Dictionary = s.care; var up := 0.0
	if c.ask.is_empty() and how != "ham": return T("Nobody is waiting")
	match how:
		"hedge":
			var why := buy_guard("hedge"); if why: return why
			up = 12.0
		"ham":
			if s.money < ham_cost(): return T("Not enough money")
			_pay(ham_cost(), "village"); up = 16.0
		"clean": tidy_all(); up = 6.0
		"no": up = -6.0; _rep(-1.0)
	c.village = clampf(c.village + up, 0.0, 100.0); var who: String = c.ask.get("who", T("The village")); c.ask = {}; c.ask_t = 240.0; _say("answered", {"how": how, "who": who}); return ""
## Happy neighbours bring a runaway pig back by themselves.
func _brought_home(p) -> bool:
	if s.care.village < D.FRIENDS or p.out_t < 18.0 or claimed.has("catch:%d" % p.id) or room(p.room) == null: return false
	p.out = false; p.wind = 0.0; p.stay = s.t + 90.0; s.stats.caught += 1; _send(p, p.room); _say("brought", {"id": p.id, "name": p.name, "x": p.x, "y": p.y}); return true
func fenced() -> bool: return has_guard("fence")

# ---------------------------------------------------------------- African swine fever
## With enough places in quarantine, new pigs may come in while the gate is closed.
func _closed(n := 0) -> String:
	if not s.care.shut or (n > 0 and quarantine_for(n) != null): return ""
	return T("The gate is closed. Open it in Care, or make %d places in quarantine") % n if n else T("The farm gate is closed. Open it in Care first")
func quarantine_for(n: int): for r in rooms_of("quarantine"): if space(r) >= n: return r

func shut_gate(on: bool) -> void: s.care.shut = on; _say("gate_shut", {"on": on})
## Pork is dear for a while after an outbreak.
func _scarce(secs := 0.0) -> float: return 1.0 + maxf(0.0, s.care.boost - secs * D.PLAGUE.boost / D.PLAGUE.fade)
func fever() -> Dictionary: return s.care.plague
func sick_asf() -> Array: return s.pigs.filter(func(p): return p.ill == "asf" and not p.has("gone"))
## The ways in, and whether each one is closed: [name, closed, guard to buy or "shut", what it does].
func ways() -> Array:
	var out := []
	for k in ["wheel", "fence", "boots"]: out.append([D.GUARD[k].way, has_guard(k), k, D.GUARD[k].text])
	out.insert(1, [T("Visitors and new pigs"), s.care.shut, "shut", T("Close the farm gate. Nobody new comes in: no hiring, and new pigs only through quarantine. Selling still works.")]); return out
func guard_bill() -> int: return ["wheel", "boots", "fence"].reduce(func(n, k): return n + (0 if has_guard(k) else D.GUARD[k].cost), 0)
## One click: closes the gate and buys whatever is missing, as far as the money goes.
func protect() -> String:
	if not s.care.shut: shut_gate(true)
	for k in ["wheel", "boots", "fence"]:
		if not has_guard(k): var why := buy_guard(k); if why: return T("The gate is closed. There was not enough money for the %s") % D.GUARD[k].name.to_lower()
	return ""
func _tick_plague(dt: float) -> void:
	var c: Dictionary = s.care; var g: Dictionary = c.plague; var L := D.PLAGUE
	if c.boost > 0.0: c.boost = maxf(0.0, c.boost - dt * L.boost / L.fade)
	if g.is_empty():
		if herd() >= L.pigs and (s.money >= L.cash or s.grade > 0): c.plague_t -= dt    # never on top of an empty purse
		if c.plague_t <= 0.0: start_plague()
		return
	g.t = maxf(0.0, g.t - dt)
	if g.stage == "news":
		if g.t <= 0.0: g.stage = "area"; g.t = L.area; _say("plague_area", {"where": g.where})
		return
	if g.t > 0.0 and rng.randf() < dt * L.boar * (0.2 if fenced() else 1.0): _infect_one()
	if g.t <= 0.0 and not s.pigs.any(func(p): return p.bug > 0.0 or p.ill == "asf"): _plague_over()
func start_plague() -> void:
	s.care.plague = {"stage": "news", "t": D.PLAGUE.news, "hit": false, "cases": 0, "lost": 0, "paid": 0.0, "where": D.PLACES[s.care.past % D.PLACES.size()]}
	_tip("plague"); _say("plague_news", {"where": s.care.plague.where})
func _plague_over() -> void:
	var c: Dictionary = s.care; var g: Dictionary = c.plague; var prize := 0
	c.plague = {}; c.past += 1; c.plague_t = rng.randf_range(D.PLAGUE.gap[0], D.PLAGUE.gap[1]); c.boost = D.PLAGUE.boost; if c.shut: c.shut = false
	if not g.hit: prize = int(minf(1200.0, 150.0 + 8.0 * herd())); _bonus(prize); _rep(8.0); c.village = minf(100.0, c.village + 8.0)
	_say("plague_over", {"clean": not g.hit, "prize": prize, "lost": g.lost, "paid": int(g.paid), "cases": g.cases})
## Something or somebody came onto the farm. While the fever is in the area it may bring it along.
func _contact(way: String, ids := []) -> void:
	if s.care.plague.get("stage", "") != "area" or s.care.plague.t <= 0.0: return
	var risk: float = D.CONTACT[way]
	if way in ["feed", "market"] and has_guard("wheel"): risk *= 0.15
	if way == "pigs" and has_guard("wheel"): risk *= 0.5         # washing the lorry does nothing for what the pigs carry inside
	if way == "feed" and s.supplier == "scraps": risk *= 1.8     # feeding scraps is one of the ways the real disease travels
	if way == "stray" and fenced(): risk *= 0.3
	if rng.randf() >= risk: return
	if way == "pigs" and ids: var p = pig(ids[rng.randi() % ids.size()]); if p: _infect(p); return
	_infect_one()
func _infect_one(rid := 0) -> void:
	var list: Array = s.pigs.filter(func(p): return _open_to(p) and (p.room == rid if rid else room(p.room).kind != "quarantine"))
	if list: _infect(list[rng.randi() % list.size()])
func _open_to(p) -> bool:
	if p.mum or p.away or p.out or p.sale or p.bug > 0.0 or p.ill == "asf" or p.has("gone"): return false
	return room(p.room) != null
## No breed resists it, however hardy.
func _infect(p) -> void:
	p.bug = rng.randf_range(D.PLAGUE.hatch[0], D.PLAGUE.hatch[1])
func _tick_pen(r, dt: float, away: bool) -> void:
	if r.kind == "quarantine":                       # fed by hand, straight from the store
		var full := trough_max(r); r.trough = full; super(r, dt, away); s.sacks = maxf(0.0, s.sacks - (full - r.trough)); r.trough = full
	else: super(r, dt, away)
	if away or s.care.plague.is_empty(): return
	var here: Array = _by.get(r.id, []); var risk := 0.0
	for p in here:
		if p.has("gone"): continue
		if p.ill == "asf": risk += D.PLAGUE.sick
		elif p.bug > 0.0: risk += D.PLAGUE.quiet
	if risk <= 0.0: return
	risk *= clampf(0.5 + r.crowd * 0.5, 0.75, 1.25)
	for p in here:
		if p.has("gone"): continue
		if p.bug > 0.0:
			p.bug -= dt
			if p.bug <= 0.0: _show_asf(p)
		elif _open_to(p) and rng.randf() < risk * dt: _infect(p)
func _show_asf(p) -> void:
	var g: Dictionary = s.care.plague; p.bug = 0.0; p.ill = "asf"; p.ill_t = 0.0; p.vac_order = ""; g.cases += 1; g.t = maxf(g.t, 40.0)
	if not g.hit: g.hit = true; _tip("plague_here"); _say("plague_here", {"id": p.id, "name": p.name, "room": p.room})
	else: _say("plague_case", {"id": p.id, "name": p.name})
## Boots carry the fever to the next pen, unless there is a bath at every gate.
func _job_done(w) -> void:
	if s.care.plague.is_empty(): w.mud = 0; return
	var rid: int = w.job.room; var foul: bool = _by.get(rid, []).any(func(p): return p.ill == "asf" or p.bug > 0.0)
	if foul: w.mud = rid
	elif w.get("mud", 0) and w.mud != rid:
		w.mud = 0; if rng.randf() < D.PLAGUE.mud * (0.1 if has_guard("boots") else 1.0): _infect_one(rid)
func _isolate(w, p, dt: float, speed: float) -> bool:
	if p.ill != "asf": return true
	w.carry = "case"
	if _tend(w, p, "side", dt, speed) and _wait(w, dt, 1.6 / w.care): _learn(w, "care"); take_away(p); return true
	return false
## Off the farm with the vets, who pay for it.
func take_away(p) -> void: _remove(p, D.PLAGUE.pay)
func _worth_well(p) -> int: var ill: String = p.ill; var hp: float = p.hp; p.ill = ""; p.hp = 100.0; var n := price(p); p.ill = ill; p.hp = hp; return n
func _remove(p, part: float) -> void:
	var n := int(_worth_well(p) * part); var g: Dictionary = s.care.plague
	for k in litter(p): k.gone = true; n += 15    # a foster farm takes the piglets
	p.gone = true; s.money += n; s.books["in"].grants = s.books["in"].get("grants", 0.0) + n; s.stats.fever += 1
	if g: g.lost += 1; g.paid += n
	_say("removed_pig", {"name": p.name, "x": p.x, "y": p.y, "value": n})
## Every pig in the pen goes, sick or not. It stops the fever there for certain.
func clear_pay(rid: int) -> int: return adults_in(rid).reduce(func(n, p): return n + int(_worth_well(p) * D.PLAGUE.clear) + litter(p).size() * 15, 0)
func clear_pen(rid: int) -> String:
	var list := adults_in(rid)
	if not list.any(func(p): return p.ill == "asf"): return T("There is no African swine fever in this pen")
	for p in list: if not p.sale and not p.away: _remove(p, D.PLAGUE.clear)
	s.pigs = s.pigs.filter(func(p): return not p.has("gone")); _index(); _say("cleared", {"room": rid, "n": list.size()}); return ""
## Finds most of the pigs that carry the fever but do not show it yet. Your team then takes those away.
func test_cost(rid: int) -> int: return adults_in(rid).filter(func(p): return p.ill != "asf").size() * D.PLAGUE.test
func test_pen(rid: int) -> String:
	if s.care.plague.is_empty(): return T("There is no outbreak to test for")
	var n := test_cost(rid); var found := 0
	if n == 0: return T("There is nobody left to test in this pen")
	if s.money < n: return T("Not enough money")
	_pay(n, "care"); var list := adults_in(rid); room(rid).tested = s.t
	for p in list: if p.bug > 0.0 and rng.randf() < D.PLAGUE.finds: _show_asf(p); found += 1
	_say("tested", {"room": rid, "n": list.size(), "found": found}); return ""

# ---------------------------------------------------------------- quarantine
## New pigs go to quarantine first if it can take the whole load. Their place in the new pen is kept.
func _quarantine(ids: Array) -> void:
	var r = quarantine_for(ids.size()); if r == null: return
	for id in ids: var p = pig(id); if p: p.back = p.room; p.room = r.id; p.hold = s.t + D.PLAGUE.hold + 6.0
	_say("quarantine", {"n": ids.size()})
func _tick_quarantine(r, _dt: float) -> void:
	var here: Array = _by.get(r.id, []); var bad: bool = here.any(func(p): return p.ill == "asf")
	for p in here:
		if p.has("gone"): continue
		if bad: p.hold = maxf(p.hold, s.t + D.PLAGUE.hatch[1] + 6.0)     # one case, and the wait starts again for the rest
		if s.t < p.hold or p.away or p.ill == "asf": continue
		var home = room(p.back); p.back = 0
		if home != null and space(home) > 0: _send(p, home.id); continue
		var kind: String = {"sow": "mother", "boar": "boar"}.get(p.kind, "grow")
		for q in rooms_of(kind) + rooms_of({"sow": "breed", "boar": "boar"}.get(p.kind, "finish")): if space(q) > 0: _send(p, q.id); break
func _lose(p, piglet := false) -> void:
	if p.ill == "asf": s.stats.fever += 1; if s.care.plague: s.care.plague.lost += 1
	super(p, piglet)
