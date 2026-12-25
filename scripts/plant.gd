extends "res://scripts/feed.gd"
## The meat factory down the road: live pigs in at one end, and meat, sausage, bacon and aged ham out at the other.
## It has a crew of its own, so your farm helpers stay with the pigs. While the player is away the line stands still, but hams go on ageing.
## Times are kept as moments on the farm's clock (s.t), so nothing here has to count for every ham or carcass.

var _to_plant := false
var _owe := {"factory": 0.0, "ads": 0.0}
var _owe_t := 0.0
var _sale_t := 0.0
var _jam := ["", 0]                # what has been in the way, and for how many looks in a row

func _fill() -> void:
	super()
	if not s.has("plant"): s.plant = {}
	var f: Dictionary = s.plant
	f.merge({"own": false, "open": false, "check": 0.0, "halls": {}, "pens": [], "load": [], "line": 0.0, "cutting": 0.0, "chill": [], "stock": {}, "raw": {}, "drying": [], "hams": [], "lorries": [],
		"use": {"leg": "fresh", "belly": "fresh", "shoulder": "fresh"}, "pace": "normal", "crew": 0, "route": "market", "toll": false, "toll_t": 10.0, "shut": 0.0, "shuts": 0, "ask": "normal", "rule": "young", "ads": "none",
		"brand": "", "label": 0, "fame": 0.0, "buy": {}, "left": 0.0, "flow": {}, "n": {"pigs": 0, "own": 0, "toll": 0, "pale": 0, "lost": 0, "kg": 0.0, "ham": 0, "meat": 0.0, "brand": 0.0, "live": 0.0, "cost": 0.0, "from": 0.0}})
	for k in D.CUT_ORDER + D.GOOD_ORDER + ["carcass"]: if not f.stock.has(k): f.stock[k] = {"kg": 0.0, "q": 1.0}
	for k in ["sausage", "bacon"]: if not f.raw.has(k): f.raw[k] = {"kg": 0.0, "q": 1.0}
	s.auto.merge({"plant": s.auto.all})

# ---------------------------------------------------------------- the halls
func hall(kind: String) -> int: return s.plant.halls.get(kind, 0)
func hall_size(kind: String) -> int: return D.HALLS[kind].size[hall(kind) - 1] if hall(kind) else 0
func hall_max(kind: String) -> int: return D.HALLS[kind].cost.size()
func hall_cost(kind: String) -> int: return D.HALLS[kind].cost[hall(kind)] if hall(kind) < hall_max(kind) else 0
func hall_at(at: Vector2) -> String:
	if s.plant.own: for k in s.plant.halls: if (D.HALLS[k].at as Rect2).has_point(at): return k
	return ""
func on_plot(at: Vector2) -> bool: return D.PLOT.has_point(at)
func plot_open() -> bool: return s.grade >= D.PLANT_FROM
func why_not_plot() -> String:
	if s.plant.own: return T("You already own this land")
	if not plot_open(): return T("First reach your goal: %s") % low(goals()[0].name)
	return T("Not enough money") if s.money < D.PLOT_COST else ""
func buy_plot() -> String:
	var why := why_not_plot(); if why: return why
	_pay(D.PLOT_COST, "building"); s.plant.own = true; _say("plot"); return ""
func why_not_hall(kind: String) -> String:
	if not s.plant.own: return T("Buy the land first")
	if hall(kind) >= hall_max(kind): return T("This is as big as it gets")
	if kind in ["kitchen", "ham"] and hall("cut") == 0: return T("Build a cutting room first")
	return T("Not enough money") if s.money < hall_cost(kind) else ""
func build_hall(kind: String) -> String:
	var why := why_not_hall(kind); if why: return why
	_pay(hall_cost(kind), "building"); s.plant.halls[kind] = hall(kind) + 1
	match kind:       # a new kitchen or ham house gets something to do at once
		"kitchen": if hall(kind) == 1: s.plant.use.merge({"belly": "bacon", "shoulder": "sausage"}, true)
		"ham": if hall(kind) == 1: s.plant.use.leg = "ham"
	_say("hall", {"kind": kind, "name": D.HALLS[kind].name, "level": hall(kind)}); return ""
## People the factory needs for the halls it has. Cutting robots do half the work in the cutting room.
func crew_need() -> int:
	var n := 0
	for k in s.plant.halls: var c: int = D.HALLS[k].crew[hall(k) - 1]; n += ceili(c / 2.0) if k == "cut" and s.tech.has("carver") else c
	return n
func set_crew(n: int) -> String:
	var f: Dictionary = s.plant; n = clampi(n, 0, D.CREW_MOST); var more: int = n - f.crew
	if more > 0:
		if s.money < more * D.CREW_FEE: return T("Not enough money")
		_pay(more * D.CREW_FEE, "factory")
	f.crew = n; return ""
func staffing() -> float: var need := crew_need(); return 1.0 if need == 0 else minf(1.0, s.plant.crew / float(need))

# ---------------------------------------------------------------- opening it
func plant_left() -> Array: return D.HALL_NEED.filter(func(k): return hall(k) == 0)
## What is still missing before the inspector can come, and what all of it costs.
func plant_start_cost() -> int:
	var f: Dictionary = s.plant; if f.open or f.check > 0.0: return 0
	var n: int = 0 if f.own else D.PLOT_COST
	for k in plant_left(): n += D.HALLS[k].cost[0]
	return n + maxi(0, start_crew() - f.crew) * D.CREW_FEE + D.LICENCE
func start_crew() -> int: return plant_left().reduce(func(n, k): return n + D.HALLS[k].crew[0], crew_need())
func why_not_licence() -> String:
	var f: Dictionary = s.plant
	if f.open: return T("You have your licence")
	if f.check > 0.0: return T("The inspector is looking round")
	if not f.own: return T("Buy the land first")
	if plant_left(): return T("Build the %s first") % low(D.HALLS[plant_left()[0]].name)
	if f.crew < crew_need(): return T("Hire %d people first") % crew_need()
	return T("Not enough money") if s.money < D.LICENCE else ""
func ask_licence() -> String:
	var why := why_not_licence(); if why: return why
	_pay(D.LICENCE, "building"); s.plant.check = 10.0; _say("plant_check"); return ""
## Everything that is still missing, in one go.
func start_plant() -> String:
	if s.plant.open: return T("Your factory is already open")
	if not s.plant.own and not plot_open(): return why_not_plot()
	if s.money < plant_start_cost(): return T("Not enough money")
	if not s.plant.own: var why := buy_plot(); if why: return why
	for k in plant_left(): var why := build_hall(k); if why: return why
	if s.plant.crew < crew_need(): set_crew(crew_need())
	return ask_licence()

# ---------------------------------------------------------------- prices
## What the shops are used to paying for a kilo of live pig. It moves only half as much as the market does.
func meat_base() -> float: return D.MARKET.base + D.MEAT.swing * (s.market.price - D.MARKET.base)
func cut_price(c: String, q := 1.0) -> float: return meat_base() / D.MEAT.dress * (D.MEAT.carcass if c == "carcass" else D.CUTS[c].rel * D.MEAT.cut) * q
## Supermarkets want a cold store, and a farm the inspector is not unhappy with.
func why_no_shops() -> String:
	if hall("cut") == 0: return T("They buy cuts, not whole carcasses. Build a cutting room")
	if hall("cold") == 0: return T("They only buy meat from a cold store")
	return T("The inspector gave your farm a D. They wait for a better mark") if s.care.mark == "D" else ""
func shop_wants(c: String) -> float: return 0.0 if why_no_shops() or not D.CUTS.has(c) or c == "trim" else (60.0 + 1.6 * s.rep) * (1.0 + 0.35 * hall("cold"))
func good_price(g: String) -> float: return D.GOODS[g].price * D.ASK[s.plant.ask][0]
func good_wants(g: String) -> float: return D.GOODS[g].want * (0.15 + 0.85 * s.plant.fame / 100.0) * D.ASK[s.plant.ask][1]
## What a kilo of ham brings after so many days, and how that changes with the pig it came from.
func ham_price(days: float, jin: float) -> float:
	var a: Array = D.HAM_AGE; if days < a[0][0]: return 0.0
	var x: float = a[-1][1]
	for i in a.size() - 1: if days < a[i + 1][0]: x = lerpf(a[i][1], a[i + 1][1], (days - a[i][0]) / (a[i + 1][0] - a[i][0])); break
	return x * (1.0 + D.HAM_JINHUA * jin) * D.ASK[s.plant.ask][0]
func ham_days(h) -> float: return (s.t - h.at) / D.DAY
func hams() -> int: return s.plant.hams.reduce(func(n, h): return n + h.n, 0)
func ham_value(h, days := -1.0) -> float: return h.n * h.kg * D.GOODS.ham.keep * ham_price(maxf(240.0, days if days >= 0.0 else ham_days(h)), h.jin) * h.q
func ripe(h) -> bool: return s.plant.rule != "wait" and ham_days(h) >= D.HAM_RULES[s.plant.rule][0]
func stored() -> float: return s.plant.stock.values().reduce(func(n, b): return n + b.kg, 0.0)
func store_room() -> float: return (float(hall_size("cold")) if hall("cold") else D.DOCK_KG) - stored()
## What one pig brings through the factory, less its own costs. Wages are not counted: they are paid with or without this pig.
func meat_value(kg: float, q := 1.0, jin := 0.0) -> float:
	var f: Dictionary = s.plant; var c: float = kg * D.MEAT.dress; q *= 1.0 - D.PACE[f.pace].pale * (1.0 - _pale_worth())
	if hall("cut") == 0: return c * cut_price("carcass", q) - D.PER_PIG.kill
	var n := -D.PER_PIG.kill - D.PER_PIG.cut; var rate: float = maxf(1.0, f.flow.get("pigs", 0.0)) * 81.0
	for k in D.CUT_ORDER:
		var part: float = c * D.CUTS[k].share; var plain := cut_price(k, q) * (1.0 + (D.MEAT.shop - 1.0) * minf(1.0, shop_wants(k) / (rate * D.CUTS[k].share)))
		var g := goes_to(k); if g == "" or (g != "ham" and hall("kitchen") == 0) or (g == "ham" and hall("ham") == 0): n += part * plain; continue
		var own: float = D.GOODS[g].keep * (ham_price(240.0, jin) if g == "ham" else good_price(g)) * q - D.GOODS[g].cost
		var room_: float = minf(1.0, (hall_size("ham") * 3.0 / 60.0 if g == "ham" else minf(good_wants(g) / D.GOODS[g].keep, hall_size("kitchen") * 0.5)) / (rate * D.CUTS[k].share)) if g != "ham" else minf(1.0, hall_size("ham") / 20.0 / (maxf(1.0, f.flow.get("pigs", 0.0)) * 2.0))
		n += part * lerpf(plain, maxf(own, plain * 0.5), room_)
	return n
func goes_to(c: String) -> String:
	var u: String = s.plant.use.get("shoulder" if c == "trim" else c, "fresh"); return "" if u == "fresh" else u
func _pale_worth() -> float: return D.MEAT.eye if s.tech.has("eye") else D.MEAT.pale
## How good the meat of a pig is: the same things that move its price alive.
func _meat_q(p) -> float: return (0.6 + 0.4 * p.hp / 100.0) * p.meat * (0.9 + 0.2 * s.rep / 100.0) * _mark_rate() * (D.TAINT if tainted(p) else 1.0) * (1.0 + gift(p, "marble")) * (1.0 + gift(p, "joy") * (p.mood - 0.5))
func pig_through(p) -> float: return meat_value(real_kg(p) * (0.94 if p.case == "hernia" else 1.0), _meat_q(p), gift(p, "ham"))
## What a finished pig brings once all the halls stand: the autopilot plans with this, so a new factory gets the pigs it needs to grow.
func full_value() -> float:
	var f: Dictionary = s.plant; var was: Dictionary = f.halls; var use: Dictionary = f.use; f.halls = was.duplicate(); f.use = {"leg": "ham", "belly": "bacon", "shoulder": "sausage"}
	for k in D.HALL_ORDER: f.halls[k] = maxi(1, hall(k))
	var n := meat_value(112.0, (0.9 + 0.2 * s.rep / 100.0) * _mark_rate()); f.halls = was; f.use = use; return n
## Finished pigs a minute that a farm of this size sells. In trial farms it was about one for every ten pigs in the herd.
func pigs_a_minute() -> float: return s.pigs.size() / 10.0
## Is the herd big enough? The land, all eight halls and the crew should pay for themselves within about 20 minutes once the pigs flow.
func plant_worth_it() -> bool:
	if s.plant.own: return true
	var k: float = (0.9 + 0.2 * s.rep / 100.0) * _mark_rate(); var more: float = pigs_a_minute() * 0.85 * (full_value() - 112.0 * k * maxf(s.market.price, D.MARKET.base * 1.15)) - 130.0
	return more * 20.0 > plant_start_cost() + ["cut", "cold", "kitchen", "ham"].reduce(func(n, q): return n + D.HALLS[q].cost[0], 0)
## How large a hall should be for the pigs this farm really has. Short peaks do not count: those pigs wait for the next lorry.
func hall_wanted(k: String) -> int:
	var n: float = pigs_a_minute(); var need: float = {"pens": n * 1.2, "kill": n * 0.8 / (D.PACE.calm.line if n < 9.0 else 1.0), "chill": n * D.CHILL_SECS / 60.0 * 1.15, "cut": n * 0.8, "ham": minf(n * 0.5, 45.0) * 20.0, "kitchen": minf(n * 81.0 * 0.5, (good_wants("sausage") + good_wants("bacon")) * 1.3)}.get(k, 0.0)
	for i in hall_max(k): if D.HALLS[k].size[i] * 1.15 >= need: return i + 1
	return hall_max(k)
## True when a pig brings more through the factory than alive.
func plant_pays() -> bool: var k: float = 0.9 + 0.2 * s.rep / 100.0; return meat_value(112.0, k * _mark_rate()) > 112.0 * s.market.price * k * _mark_rate()

# ---------------------------------------------------------------- pigs on their way
func plant_works() -> bool: return s.plant.open and s.plant.shut <= 0.0
func plant_space() -> int:
	var f: Dictionary = s.plant; var n: int = hall_size("pens") - f.pens.size() - f.load.size()
	for l in f.lorries: n -= l.pigs.size()
	return n - s.pigs.reduce(func(k, p): return k + int(p.sale != 0 and p.get("plant", false)), 0)
func why_not_send() -> String:
	if not s.plant.open: return T("Your factory is not open yet")
	if s.plant.shut > 0.0: return T("Your factory is closed after the swine fever")
	return T("The resting pens are full") if plant_space() <= 0 else ""
func _own_lorry() -> bool: return _to_plant
## Sends pigs to your own factory, as many as fit, the heaviest first.
func send(ids: Array) -> String:
	var why := why_not_send(); if why: return why
	var list: Array = s.pigs.filter(func(p): return ids.has(p.id) and p.kind == "pig" and p.ill == "" and not p.sale and p.case != "prolapse"); if list.is_empty(): return T("Only healthy, grown pigs can go to the factory")
	list.sort_custom(func(a, b): return weight(a) > weight(b)); _to_plant = true; why = sell(list.slice(0, plant_space()).map(func(p): return p.id)); _to_plant = false; return why
## Where the manager sends pigs that are ready: the factory first if it pays, the market for the rest.
func ship(ids: Array, now: bool) -> void:
	var f: Dictionary = s.plant; var list: Array = ids.map(func(i): return pig(i)).filter(func(p): return p != null)
	if f.route != "market" and plant_works() and (f.route == "plant" or plant_pays()):
		var good: Array = list.filter(func(p): return p.kind == "pig" and p.ill == "" and p.case != "prolapse")
		good.sort_custom(func(a, b): return weight(a) > weight(b)); good = good.slice(0, maxi(0, plant_space()))
		if good and (good.size() >= 4 or good.size() == list.size()): send(good.map(func(p): return p.id)); list = list.filter(func(p): return not p.sale)
		# The rest wait for the next lorry, unless they get too heavy or stand in the way.
		list = list.filter(func(p): return p.sale == 0 and (seen(p) > 134.0 or _straggler(p) or (now and _wait_for.has("finish"))))
		_count("missed", list.filter(func(p): return p.kind == "pig").size())
	if list: sell(list.map(func(p): return p.id))
func _straggler(_p) -> bool: return false
func _sold(p) -> void:
	super(p)
	if not p.get("plant", false): return
	var f: Dictionary = s.plant; f.n.live += p.value
	f.load.append({"id": p.id, "lorry": p.sale, "breed": p.breed, "name": p.name, "kg": real_kg(p) * (0.94 if p.case == "hernia" else 1.0), "q": _meat_q(p), "jin": gift(p, "ham"), "calm": _calm(p.breed), "bug": p.bug > 0.0, "toll": false, "at": s.t, "slot": -1})
static func _calm(breed: String) -> float: return D.CALM.get(breed, 1.0)

# ---------------------------------------------------------------- lorries on the factory's drives
## The road is quiet when no lorry is turning on it.
func _road_clear() -> bool: return not s.plant.lorries.any(func(l): return l.phase in ["come", "back"])
func _may_leave(t) -> bool: return t.kind != "plant" or (_road_clear() and not s.plant.lorries.any(func(l): return l.side == "in" and l.phase != "wait" and l.phase != "go"))
static func come_secs(side: String) -> float: return 4.6 if side == "in" else 4.0
func _tick_trucks(dt: float) -> void:
	var f: Dictionary = s.plant
	for t in s.trucks:       # the farm's own lorry, on its way down the road
		if t.kind == "plant" and t.phase == "out" and t.t + dt > 3.0 and not f.lorries.any(func(l): return l.id == t.id):
			f.lorries.append({"id": t.id, "kind": "plant", "phase": "dock", "t": 0.0, "side": "in", "n": 0, "pigs": f.load.filter(func(b): return b.lorry == t.id)}); f.load = f.load.filter(func(b): return b.lorry != t.id); f.lorries[-1].n = f.lorries[-1].pigs.size()
	super(dt)
	if f.lorries.is_empty(): return
	var road: bool = not s.trucks.any(func(t): return t.phase == "in" or (t.kind == "plant" and t.phase == "out"))
	for l in f.lorries:
		l.t += dt
		match l.phase:
			"wait":
				if road and _road_clear() and not f.lorries.any(func(o): return o != l and o.side == l.side and o.phase != "wait" and o.phase != "go"): l.phase = "come"; l.t = 0.0
			"come": if l.t >= come_secs(l.side): l.phase = "dock"; l.t = 0.0; _say("lorry_dock", {"side": l.side, "kind": l.kind})
			"dock":
				var ready_ := false
				if l.kind == "meat":
					if l.t >= 3.0 and l.n == 0: l.n = 1; _load_meat(l)
					ready_ = l.t >= 4.0
				elif l.pigs.is_empty(): ready_ = l.t > 0.8
				elif l.t > clampf(14.0 / maxf(1.0, l.n), 0.2, 0.42): l.t = 0.0; var b: Dictionary = l.pigs.pop_front(); b.at = s.t; b.slot = _free_slot(); f.pens.append(b); if l.pigs.is_empty(): _test_load(l)
				if ready_ and road and _road_clear(): l.phase = "back"; l.t = 0.0
			"back": if l.t >= 2.4: l.phase = "go"; l.t = 0.0
	f.lorries = f.lorries.filter(func(l): return not (l.phase == "go" and l.t > 3.2))
func _free_slot() -> int:
	var used := {}; for b in s.plant.pens: used[b.slot] = true
	var i := 0
	while used.has(i): i += 1
	return i
func _new_lorry(kind: String, side: String, pigs := []) -> void: s.plant.lorries.append({"id": _id(), "kind": kind, "phase": "wait", "t": 0.0, "side": side, "n": 0, "pigs": pigs})
## Every load is tested. One pig with the fever means that all pigs waiting are lost, and the plant stops.
func _test_load(l) -> void:
	var f: Dictionary = s.plant; var bad: Array = f.pens.filter(func(b): return b.bug)
	if l.kind == "toll": _say("toll_in", {"n": l.n if l.n else 0})
	if bad.is_empty() or rng.randf() > D.FEVER_FIND: return
	var n: int = f.pens.size(); f.shut = D.FEVER_STOP; f.shuts += 1; f.n.lost += n; f.pens = []; f.fame *= 0.9; _rep(-3.0)
	_say("plant_fever", {"n": n, "own": not bad[0].toll, "name": bad[0].name})
func _tick_toll(dt: float) -> void:
	var f: Dictionary = s.plant; if not f.toll: return
	f.toll_t -= dt; if f.toll_t > 0.0: return
	f.toll_t = D.TOLL.every
	# Your own pigs go first: they earn far more than the fee
	var own: int = 0 if f.route == "market" else s.pigs.filter(func(p): return ready(p) and not p.sale).size()
	if f.lorries.any(func(l): return l.kind == "toll") or s.trucks.any(func(t): return t.kind == "plant") or f.pens.size() + own > hall_size("pens") * 0.45: return
	var n := mini(rng.randi_range(D.TOLL.n[0], D.TOLL.n[1]) * hall("pens"), plant_space()); if n < 3: return
	var sick: bool = rng.randf() < (D.TOLL.area if s.care.plague.get("stage", "") == "area" else D.TOLL.bug); var list := []
	for i in n:
		var b: String = ["large_white", "landrace", "duroc"][rng.randi() % 3]
		list.append({"id": _id(), "lorry": 0, "breed": b, "name": T("a pig from another farm"), "kg": rng.randf_range(104.0, 122.0), "q": 1.0, "jin": 0.0, "calm": _calm(b), "bug": sick and i == 0, "toll": true, "at": s.t, "slot": -1})
	_new_lorry("toll", "in", list); s.plant.lorries[-1].n = n

# ---------------------------------------------------------------- the line, from resting pen to cold store
func _tick_plant(dt: float) -> void:
	var f: Dictionary = s.plant
	if not f.own: return
	if f.check > 0.0:
		f.check -= dt
		if f.check <= 0.0: f.check = 0.0; f.open = true; f.n.from = s.t; f.route = "best"; f.fame = maxf(f.fame, s.rep * 0.2); _say("plant_open")     # people who know your farm already trust its meat
	if not f.open: return
	for k in f.flow: f.flow[k] *= exp(-dt / 60.0)
	if f.shut > 0.0: f.shut -= dt; if f.shut <= 0.0: f.shut = 0.0; _say("plant_again")
	_costs(dt); _tick_toll(dt); _tick_line(dt); _tick_cutting(dt); _tick_kitchen(dt); _tick_market_side(dt)
func _speed() -> float: return 0.0 if s.plant.shut > 0.0 or s.cut else staffing() * D.PAY[s.pay].speed
func line_rate() -> float: return hall_size("kill") * D.PACE[s.plant.pace].line * _speed()
func cut_rate() -> float: return hall_size("cut") * (1.15 if s.tech.has("carver") else 1.0) * _speed()
func _count(k: String, n := 1.0) -> void: s.plant.flow[k] = s.plant.flow.get(k, 0.0) + n
func rested() -> int: var rest: float = D.PACE[s.plant.pace].rest; return s.plant.pens.filter(func(b): return s.t - b.at >= rest).size()
func _tick_line(dt: float) -> void:
	var f: Dictionary = s.plant; f.line = minf(f.line + line_rate() / 60.0 * dt, 1.0 + line_rate() / 60.0 * dt)
	while f.line >= 1.0:
		if f.pens.is_empty() or f.chill.size() >= hall_size("chill") or s.t - f.pens[0].at < D.PACE[f.pace].rest: f.line = 1.0; return
		f.line -= 1.0; _kill(f.pens.pop_front())
func _kill(b: Dictionary) -> void:
	var f: Dictionary = s.plant; f.n.pigs += 1; f.n["toll" if b.toll else "own"] += 1; _count("pigs"); _count("toll" if b.toll else "own"); _pay(D.PER_PIG.kill, "factory"); _say("hooked", {"id": b.id})
	if b.toll: _earn(D.TOLL.fee, "toll"); _count("in", D.TOLL.fee)
	if rng.randf() < D.CONDEMN: f.n.lost += 1; return       # the vet takes this one off the rail
	var pale: bool = rng.randf() < D.PACE[f.pace].pale * b.calm * (1.6 if s.temp > 28.0 else 1.0); if pale: f.n.pale += 1; _count("pale")
	f.chill.append({"kg": b.kg * D.MEAT.dress, "q": b.q * (_pale_worth() if pale else 1.0), "jin": b.jin, "at": s.t, "toll": b.toll, "pale": pale})
func _fill_box(box: Dictionary, kg: float, q: float) -> void:
	if box.kg + kg <= 0.0: return
	box.q = (box.q * box.kg + q * kg) / (box.kg + kg); box.kg += kg
func _tick_cutting(dt: float) -> void:
	var f: Dictionary = s.plant; var i := 0
	while i < f.chill.size():       # other farms fetch their carcasses as soon as they are cold
		if f.chill[i].toll and s.t - f.chill[i].at >= D.CHILL_SECS and not s.cut: f.chill.remove_at(i)
		else: i += 1
	f.cutting = minf(f.cutting + (cut_rate() if hall("cut") else 90.0 * _speed()) / 60.0 * dt, 1.5)
	while f.cutting >= 1.0:
		if f.chill.is_empty() or s.t - f.chill[0].at < D.CHILL_SECS or f.chill[0].toll or store_room() < f.chill[0].kg: f.cutting = minf(f.cutting, 1.0); return
		f.cutting -= 1.0; var c: Dictionary = f.chill.pop_front(); f.n.kg += c.kg; _count("cut")
		if hall("cut") == 0: _fill_box(f.stock.carcass, c.kg, c.q)
		else: _cut(c)
func _cut(c: Dictionary) -> void:
	var f: Dictionary = s.plant; _pay(D.PER_PIG.cut, "factory"); var more := 1.02 if s.tech.has("carver") else 1.0
	for k in D.CUT_ORDER:
		var kg: float = c.kg * D.CUTS[k].share * more; var g := goes_to(k)
		if g == "ham" and hall("ham") and hams() + 2 <= hall_size("ham"): _hang(kg / 2.0, c.q, c.jin)
		elif g in ["sausage", "bacon"] and hall("kitchen") and _short(g): _fill_box(f.raw[g], kg, c.q)
		else: _fill_box(f.stock[k], kg, c.q)
## Two legs a pig. Legs hung within a few days of each other are kept as one batch.
func _hang(kg: float, q: float, jin: float) -> void:
	var f: Dictionary = s.plant; _pay(kg * 2.0 * D.GOODS.ham.cost, "factory")
	if f.hams and s.t - f.hams[-1].at < 15.0: var h: Dictionary = f.hams[-1]; var n: float = h.n + 2.0; h.kg = (h.kg * h.n + kg * 2.0) / n; h.q = (h.q * h.n + q * 2.0) / n; h.jin = (h.jin * h.n + jin * 2.0) / n; h.n += 2
	else: f.hams.append({"n": 2, "kg": kg, "q": q, "jin": jin, "at": s.t})
## The kitchen only makes what people will buy soon. The rest of the meat goes out fresh.
func on_way(g: String) -> float: return s.plant.stock[g].kg + s.plant.raw[g].kg * D.GOODS[g].keep + s.plant.drying.reduce(func(n, b): return n + (b.kg if b.g == g else 0.0), 0.0)
func _short(g: String) -> bool: return on_way(g) < good_wants(g) * 1.8 + 40.0
func _tick_kitchen(dt: float) -> void:
	var f: Dictionary = s.plant; if hall("kitchen") == 0: return
	var can: float = hall_size("kitchen") * _speed() / 60.0 * dt
	for g in ["sausage", "bacon"]:
		var raw: Dictionary = f.raw[g]; var kg := minf(raw.kg, can * (0.5 if f.raw.sausage.kg > 0.5 and f.raw.bacon.kg > 0.5 else 1.0)); if kg <= 0.0: continue
		raw.kg -= kg; _owe.factory += kg * D.GOODS[g].cost; var out: float = kg * D.GOODS[g].keep; var last = null
		for b in f.drying: if b.g == g and s.t - b.at < 3.0: last = b
		if last: _fill_box(last, out, raw.q)
		else: f.drying.append({"g": g, "kg": out, "q": raw.q, "at": s.t})
	for b in f.drying: if s.t - b.at >= D.GOODS[b.g].secs: _fill_box(f.stock[b.g], b.kg, b.q); b.done = true
	f.drying = f.drying.filter(func(b): return not b.has("done"))

# ---------------------------------------------------------------- customers
func _tick_market_side(dt: float) -> void:
	var f: Dictionary = s.plant
	for k in D.CUT_ORDER: f.buy[k] = minf(f.buy.get(k, 0.0) + shop_wants(k) / 60.0 * dt, shop_wants(k))
	for g in D.GOOD_ORDER: f.buy[g] = minf(f.buy.get(g, 0.0) + good_wants(g) / 60.0 * dt, good_wants(g))
	var ad: Dictionary = D.ADS[f.ads]; f.fame = clampf(f.fame + (ad.fame * (1.0 - f.fame / 100.0) - D.FAME_FADE * f.fame / 100.0) * dt / 60.0, 0.0, 100.0)
	_sale_t -= dt; if _sale_t > 0.0: return
	_sale_t = 1.0
	for h in f.hams:       # ripe hams go to the shelves, as many as people want
		if ripe(h) and f.stock.ham.kg < f.buy.ham + 30.0 and store_room() > 100.0: var n: int = mini(h.n, 12); _fill_box(f.stock.ham, n * h.kg * D.GOODS.ham.keep, h.q * ham_price(ham_days(h), h.jin) / (D.GOODS.ham.price * D.ASK[f.ask][0])); h.n -= n; f.n.ham += n
	f.hams = f.hams.filter(func(h): return h.n > 0)
	if f.lorries.any(func(l): return l.kind == "meat" and l.phase != "go"): return
	var value := load_value(); if value >= 2400.0 * maxf(1.0, hall("kill")) or (value >= 150.0 and s.t - f.left > 26.0): f.left = s.t; _new_lorry("meat", "out")
func load_value() -> float:
	var n := 0.0
	for k in D.CUT_ORDER + ["carcass"]: n += s.plant.stock[k].kg * cut_price(k, s.plant.stock[k].q)
	for g in D.GOOD_ORDER: n += minf(s.plant.stock[g].kg, s.plant.buy.get(g, 0.0)) * good_price(g) * s.plant.stock[g].q
	return n
## One cold lorry: your own brand and the supermarkets first, and the wholesale market takes the rest.
func _load_meat(l) -> void:
	var f: Dictionary = s.plant; var free: float = D.MEAT_LOAD * maxf(1.0, hall("kill")); var fresh := 0.0; var brand := 0.0; var kg := 0.0
	for g in D.GOOD_ORDER:
		var box: Dictionary = f.stock[g]; var n: float = minf(free, minf(box.kg, f.buy.get(g, 0.0))); if n <= 0.01: continue
		box.kg -= n; f.buy[g] -= n; free -= n; kg += n; brand += n * good_price(g) * box.q; f.fame += n * D.FAME_KG * minf(1.2, box.q if g != "ham" else 1.0) * (1.0 - f.fame / 100.0)
	for k in D.CUT_ORDER + ["carcass"]:
		var box: Dictionary = f.stock[k]; var n: float = minf(free, box.kg); if n <= 0.01: continue
		var dear: float = minf(n, f.buy.get(k, 0.0)); if dear > 0.0: f.buy[k] -= dear
		box.kg -= n; free -= n; kg += n; fresh += (n - dear + dear * D.MEAT.shop) * cut_price(k, box.q)
	if fresh >= 1.0: _earn(int(fresh), "meat")
	if brand >= 1.0: _earn(int(brand), "brand")
	f.n.meat += fresh; f.n.brand += brand; _count("in", fresh + brand); _count("brand", brand); l.kg = int(kg); l.value = int(fresh + brand); _say("meat_sold", {"value": l.value, "kg": l.kg})

# ---------------------------------------------------------------- what it costs
func hall_power() -> float: return s.plant.halls.keys().reduce(func(n, k): return n + D.HALLS[k].power[hall(k) - 1], 0.0) * (0.6 if not rooms_of("biogas").is_empty() else 1.0)
func plant_burn() -> float: return s.plant.crew * D.CREW_WAGE * D.PAY[s.pay].wage + hall_power() + D.ADS[s.plant.ads].cost if s.plant.own else 0.0
func _costs(dt: float) -> void:
	var f: Dictionary = s.plant; _owe.factory += (plant_burn() - D.ADS[f.ads].cost) / 60.0 * dt; _owe.ads += D.ADS[f.ads].cost / 60.0 * dt; _owe_t += dt
	if _owe_t < 1.0: return
	_owe_t = 0.0
	for k in _owe: if _owe[k] > 0.0: _pay(_owe[k], k); _count("out", _owe[k]); _owe[k] = 0.0

# ---------------------------------------------------------------- what holds it back
## The one thing that slows the factory down now: {text, fix, act, arg, cost, hall}. "act" is empty when nothing is wrong.
func plant_advice() -> Dictionary:
	var f: Dictionary = s.plant; var out := func(text: String, at := "", fix := "", act := "", arg = null, cost := 0) -> Dictionary: return {"text": text, "hall": at, "fix": fix, "act": act, "arg": arg, "cost": cost}
	if f.shut > 0.0: return out.call(T("Closed until the cleaning is done and the tests are clear."), "kill")
	if s.cut: return out.call(T("The storm has cut the power, so the line stands still."), "kill", T("Rent a generator"), "power", null, D.CUT.rent)
	if f.crew < crew_need(): var n: int = crew_need() - f.crew; return out.call(T("%d more %s needed. The line runs at %d%%.") % [n, T("person is") if n == 1 else T("people are"), roundi(staffing() * 100)], "kill", T("Hire %d") % n, "crew", crew_need(), n * D.CREW_FEE)
	var bigger := func(k: String, text: String) -> Dictionary: return out.call(text, k, (T("Enlarge the %s") if hall(k) else T("Build a %s")) % low(D.HALLS[k].name), "hall", k, hall_cost(k)) if hall(k) < hall_max(k) else {}
	var q := {}
	if store_room() < 90.0: q = bigger.call("cold", T("The cold store is full, so the cutting has stopped.")); if q: return q
	var waits_: bool = rested() > 0
	if waits_ and f.chill.size() >= hall_size("chill") and f.flow.get("own", 0.0) > line_rate() * 0.4:
		var cold_: int = f.chill.filter(func(c): return s.t - c.at >= D.CHILL_SECS and not c.toll).size()
		if cold_ > 3 and hall("cut"): q = bigger.call("cut", T("Cold carcasses are waiting for the cutting room.")); if q: return q
		q = bigger.call("chill", T("The chill room is full, so pigs have to wait.")); if q: return q
	if f.pens.size() >= hall_size("pens") * 0.7 and f.flow.get("own", 0.0) > line_rate() * 0.7: q = bigger.call("kill", T("Pigs arrive faster than the line can take them.")); if q: return q
	var busy: bool = f.flow.get("own", 0.0) > line_rate() * 0.6
	if f.flow.get("missed", 0.0) > 3.0 and hall("kill") >= hall_wanted("kill") and hall("pens") >= hall_wanted("pens"): return out.call(T("A big group came at once, so some pigs were sold alive. Your factory is large enough for this farm."), "pens")
	if f.flow.get("missed", 0.0) > 3.0 and (busy or hall("pens") <= hall("kill")): q = bigger.call("kill" if busy else "pens", T("More pigs are ready than your factory can take, so some are sold alive.")); if q: return q
	if f.route != "market" and plant_space() <= 2 and s.pigs.filter(func(p): return ready(p) and not p.sale).size() > hall_size("pens"): q = bigger.call("pens", T("More pigs are ready than the resting pens can hold.")); if q: return q
	if hall("cut") == 0 and f.n.pigs >= 10: return bigger.call("cut", T("You sell whole carcasses. Cuts bring about 16% more."))
	if hall("cold") == 0 and f.n.pigs >= 15: return bigger.call("cold", T("Supermarkets pay 20% more for fresh cuts, but want a cold store."))
	if hall("kitchen") == 0 and f.n.pigs >= 30: return bigger.call("kitchen", T("Sausage and bacon would bring more than fresh shoulder and belly."))
	if hall("ham") == 0 and f.n.pigs >= 40: return bigger.call("ham", T("Aged ham brings two to five times as much as a fresh leg."))
	if f.ads == "none" and hall("kitchen") and ["sausage", "bacon"].any(func(g): return on_way(g) >= good_wants(g) * 1.7 + 30.0) and f.fame < 60.0: return out.call(T("You could make more sausage and bacon than people buy. More of them should know your brand."), "kitchen", T("Put up posters"), "ads", "local", int(D.ADS.local.cost))
	var idle: float = line_rate() - f.flow.get("pigs", 0.0)
	if not f.toll and f.n.pigs >= 10 and idle > hall_size("kill") * 0.4 and s.care.plague.is_empty(): return out.call(T("The line could take about %d more pigs a minute. Other farms pay $%d for each.") % [int(idle), D.TOLL.fee], "pens", T("Take in their pigs"), "toll", true)
	if f.pens.is_empty() and f.flow.get("pigs", 0.0) < 1.0: return out.call(T("Waiting for pigs.%s") % (T(" Yours go to the market now.") if f.route == "market" else T(" They come as soon as they are heavy enough.")), "pens")
	return out.call(T("Everything flows."))
func fix_plant() -> String:
	var a := plant_advice()
	match a.act:
		"power": return rent_power()
		"crew": return set_crew(a.arg)
		"hall": return build_hall(a.arg)
		"ads": s.plant.ads = a.arg
		"toll": s.plant.toll = true; s.plant.toll_t = 1.0
		_: return T("Nothing needs fixing")
	return ""
func toggle_toll(on: bool) -> void: s.plant.toll = on; s.plant.toll_t = 1.0
func name_brand(t: String) -> void: s.plant.brand = t.strip_edges().left(22)
func brand() -> String: return s.plant.brand if s.plant.brand else D.BREEDS[s.breed].brand

# ---------------------------------------------------------------- autopilot
func _auto_plant() -> void:
	var f: Dictionary = s.plant; var spare: float = s.money - reserve()
	if not f.own:
		if why_not_plot() == "" and spare > plant_start_cost() * 1.2 and plant_worth_it(): start_plant()
		return
	if not f.open:
		if f.check <= 0.0 and spare > plant_start_cost(): start_plant()
		return
	if f.crew < crew_need(): set_crew(crew_need())
	elif f.crew > crew_need() + 1: set_crew(crew_need())
	if f.route == "market": f.route = "best"
	if f.shut > 0.0: return
	f.toll = s.care.plague.is_empty() and f.flow.get("own", 0.0) < line_rate() * 0.6
	if hall("kitchen"): f.use.belly = "bacon"; f.use.shoulder = "sausage"
	if hall("ham"): f.use.leg = "ham"
	f.pace = "calm" if f.flow.get("pigs", 0.0) < hall_size("kill") * 0.7 and rested() < 4 else "normal"
	var made: float = hall_size("kitchen") * 0.7; var want: float = good_wants("sausage") + good_wants("bacon")
	f.ads = "none" if hall("kitchen") == 0 or spare < 2500.0 else "tv" if made > 380.0 and f.fame < 82.0 and spare > 15000.0 else "local" if made > want * 0.8 or f.fame < 45.0 else "none"
	f.rule = "best" if hall("ham") == 3 and f.fame < 40.0 else "good" if hams() < hall_size("ham") * 0.9 else "young"
	if saving(): return
	# The missing halls first, because every one of them raises the price of every pig. Then only as large as the herd needs.
	var next := ""
	for k in ["cut", "cold", "kitchen", "ham"]: if hall(k) == 0: next = k; break
	if next == "": for k in ["kill", "cut", "chill", "pens", "kitchen", "ham"]: if hall(k) < hall_wanted(k): next = k; break
	if next != "":
		if spare > hall_cost(next) * 1.15 + 900.0: var word: String = (T("Enlarge the %s") if hall(next) else T("Build a %s")) % low(D.HALLS[next].name); if build_hall(next) == "": _say("auto", {"text": T("Factory: ") + low(word)})
		return
	var a := plant_advice(); _jam = [a.act, _jam[1] + 1 if _jam[0] == a.act else 0]
	if a.act == "power" or (a.act == "hall" and a.arg == "cold" and _jam[1] >= 10): if spare > a.cost * 1.15 + 1200.0: var n: String = a.fix; if fix_plant() == "": _say("auto", {"text": T("Factory: ") + low(n)})
func saving() -> bool: return false
func reserve() -> float: return 0.0

# ---------------------------------------------------------------- away from the farm
func catch_up(seconds: float) -> Dictionary:
	var f: Dictionary = s.plant; var n := hams(); _rest_all()
	var out := super(seconds); _rest_all()
	if n: out.hams = n; out.ham_days = ham_days(f.hams[0]); out.ham_value = f.hams.reduce(func(k, h): return k + (ham_value(h) if ham_days(h) >= 240.0 else 0.0), 0.0)
	return out
## Lorries on the road arrive at once.
func _rest_all() -> void:
	var f: Dictionary = s.plant
	for l in f.lorries: f.load += l.pigs
	for b in f.load: b.at = s.t; b.slot = _free_slot(); f.pens.append(b)
	f.load = []; f.lorries = []
