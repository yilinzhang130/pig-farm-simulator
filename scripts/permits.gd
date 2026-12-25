extends "res://scripts/raise.gd"
## Four permits, in any order. Each asks for real things on the farm, and opens a new way to earn. And what the whole farm is worth, which is what goals look at.
## s.permit[k] is {"t": seconds until the office answers} while it waits, and {"since"} once you have it.

var _worth_t := -1.0
var _worth_n := 0.0
var _muck_owe := 0.0

func _fill() -> void:
	super(); _worth_t = -1.0; _worth_n = 0.0      # another farm is worth something else
	if not s.has("permit"): s.permit = {}
	s.auto.merge({"permit": s.auto.all})

# ---------------------------------------------------------------- the permits
func has_permit(k: String) -> bool: return s.plant.open if k == "meat" else s.permit.get(k, {}).has("since")
func permit_waits(k: String) -> bool: return s.plant.check > 0.0 if k == "meat" else s.permit.has(k) and not has_permit(k)
func permits() -> int: return D.PERMIT_ORDER.filter(func(k): return has_permit(k)).size()
func permit_fee(k: String) -> int: return int(snappedf(D.PERMITS[k].fee * (D.PERMIT.village if s.mode == "village" else 1.0), 50.0))
func plot_open() -> bool: return super() or permits() >= D.PERMIT.plant
func firm_open() -> bool: return super() or permits() >= D.PERMIT.company
func why_not_plot() -> String:
	var why := super(); return T("First reach your goal, or get two permits") if not plot_open() and not s.plant.own else why
func why_not_company() -> String: return super() if firm_open() or s.co.own else super() + T(", or get three permits")
func mums_need() -> int: return D.PERMIT.mums[s.mode]
## What a permit asks for: [{"text", "why", "ok", "do", "cost"}]. "do" is the button that puts it right.
func permit_needs(k: String) -> Array:
	var out := []; var add := func(words: String, why: String, met: bool, act: String, cost := 0) -> void: out.append({"text": words, "why": why, "ok": met, "do": act, "cost": cost})
	var guard := func(g: String) -> void: add.call(D.GUARD[g].name, D.GUARD[g].text, has_guard(g), "guard:" + g, D.GUARD[g].cost)
	var pen := func() -> void: add.call(D.ROOMS.quarantine.name, D.ROOMS.quarantine.text, not rooms_of("quarantine").is_empty(), "room:quarantine:3:3", build_cost("quarantine", Rect2i(0, 0, 3, 3)))
	match k:
		"safe":
			if s.mode == "modern": guard.call("lock")
			guard.call("wheel"); guard.call("boots"); if s.mode != "modern": guard.call("fence")
			pen.call()
			if not _in.is_empty(): add.call(T("Everybody showers"), T("At the farm gate, or better, at every barn."), s.hyg.rule != "none", "showers")
			if sick_asf(): add.call(T("No swine fever"), T("The office only comes to a healthy farm."), false, "care")
		"green":
			add.call(T("A place for your muck"), T("Fields to spread it on, or a biogas plant."), s.land.size() > 0 or not rooms_of("biogas").is_empty(), "land", land_deposit("terrace"))
			guard.call("hedge")
			add.call(T("A village that is not cross"), T("A good neighbour at %d%% or more. It is %d%% now. A ham helps.") % [int(D.PERMIT.mood), int(s.care.village)], s.care.village >= D.PERMIT.mood, "ham", ham_cost())
		"breeder":
			var n: int = s.pigs.filter(func(p): return p.kind == "sow" and not guest(p)).size(); add.call(T("%d mothers") % mums_need(), T("You have %d.") % n, n >= mums_need(), "mothers", stock_cost(main_breed(), D.PRICE_MOTHER) * (mums_need() - n) if n < mums_need() else 0)
			pen.call()
			add.call(D.ROOMS.office.name, T("Every family tree has to be on paper."), not rooms_of("office").is_empty(), "room:office:4:3", build_cost("office", Rect2i(0, 0, 4, 3)))
			add.call(T("A B or better from the inspector"), T("Your grade is %s. The inspector comes by, and Care shows what to put right.") % (s.care.mark if s.care.mark else T("not there yet")), s.care.mark in ["A", "B"], "care")
		"meat":
			var f: Dictionary = s.plant; add.call(T("The land"), T("Your first goal opens it, or two permits."), f.own, "plant", D.PLOT_COST)
			add.call(T("The first halls"), T("Holding pens, a slaughter hall and a cold store."), f.own and plant_left().is_empty(), "plant", plant_left().reduce(func(n, h): return n + D.HALLS[h].cost[0], 0))
			add.call(T("The crew"), T("%d people") % start_crew(), f.own and plant_left().is_empty() and f.crew >= crew_need(), "plant", maxi(0, start_crew() - f.crew) * D.CREW_FEE)
	return out
func permit_left(k: String) -> int: return permit_needs(k).filter(func(q): return not q.ok).size()
## Does one of the things a permit asks for. The ones that take a decision are left to the menus: "care", "land" and "plant".
func permit_step(act: String) -> String:
	var a := act.split(":")
	match a[0]:
		"guard": return buy_guard(a[1])
		"room": return auto_build(a[1], Vector2i(int(a[2]), int(a[3])))
		"showers": return set_showers("every")
		"ham": return answer("ham")
		"land": return take_land("terrace", "rent")
		"mothers":
			if s.mode == "modern": return buy_mothers(main_breed(), mini(D.LINES[main_breed()].crates, sow_group()))
			var pens := rooms_of("mother").filter(func(r): return space(r) > 0); return buy_adult("sow", main_breed(), pens[0].id) if pens else auto_build("mother", Vector2i(3, 3))
		"plant": return start_plant()
	return T("Nothing to do")
func why_not_permit(k: String) -> String:
	if has_permit(k): return T("You have this permit")
	if permit_waits(k): return T("The office is looking at it")
	for q in permit_needs(k): if not q.ok: return T("Still missing: %s") % low(q.text)
	if k == "meat": return why_not_licence()
	return T("Not enough money") if s.money < permit_fee(k) else ""
func ask_permit(k: String) -> String:
	var why := why_not_permit(k); if why: return why
	if k == "meat": return ask_licence()
	_pay(permit_fee(k), "building"); s.permit[k] = {"t": D.PERMIT.wait}; _say("permit_ask", {"id": k, "name": D.PERMITS[k].name}); return ""
func _tick_permits(dt: float) -> void:
	for k in s.permit:
		var q: Dictionary = s.permit[k]; if q.has("since"): continue
		q.t -= dt; if q.t > 0.0: continue
		if permit_left(k): q.t = 10.0; q.held = true; continue          # they wait until it is put right
		s.permit[k] = {"since": s.t}; _rep(4.0); _say("permit", {"id": k, "name": D.PERMITS[k].name, "opens": D.PERMITS[k].opens, "n": permits()}); _permit_offers()
	if has_permit("green"):
		_muck_owe += muck_income() * dt / 60.0; if _muck_owe >= 25.0: _earn(floorf(_muck_owe), "fertiliser"); _muck_owe -= floorf(_muck_owe)
func muck_income() -> float: return herd() * D.PERMIT.muck * (1.0 if s.mode == "modern" else 1.4) if has_permit("green") else 0.0
## Buyers who come because of a permit always make an offer, on top of the others.
func _new_offers() -> void: super(); _permit_offers()
func _permit_offers() -> void:
	var places := 0; for r in growers(): places += capacity(r)
	for k in D.BUYERS:
		var p: String = D.BUYERS[k].get("permit", ""); if p == "" or p == "call" or not has_permit(p) or places == 0: continue
		if (s.offers + s.deals).any(func(o): return o.buyer == k): continue
		s.offers.append(_offer(k, places, _dear()))

# ---------------------------------------------------------------- what the farm is worth
## Money, pigs, buildings, land and machines, less what you owe. Building something never makes you poorer.
func worth() -> float:
	if s.t < _worth_t: return _worth_n + s.money
	_worth_t = s.t + 1.0; var q := worth_parts(); _worth_n = 0.0; for k in q: if k != "cash": _worth_n += q[k]
	return _worth_n + s.money
func worth_parts() -> Dictionary:
	var out := {"cash": s.money, "pigs": 0.0, "rooms": 0.0, "land": 0.0, "gear": 0.0, "feed": s.sacks * sack_price() * 0.8, "debt": -s.loan - s.tab}
	for p in s.pigs:
		if guest(p) or p.has("gone"): continue
		out.pigs += p.value if p.sale else stock_cost(p.breed, D.PRICE_MOTHER if p.kind == "sow" else D.PRICE_FATHER) * 0.7 if p.kind != "pig" else maxf(12.0, price(p) * (0.55 + 0.45 * smoothstep(40.0, 105.0, weight(p))))
	for r in s.rooms:
		out.rooms += build_cost(r.kind, rect(r)); for i in r.level - 1: var n = D.LEVELS[r.kind][i]; out.rooms += n.base + n.tile * r.w * r.h
		for i in r.items: out.gear += D.ITEMS[i.kind].cost
	for k in s.land: if s.land[k].how == "own": out.land += land_price(k)
	for k in s.care.gear: out.gear += D.GUARD[k].cost
	for k in s.tech: if k != "works" or s.mode != "modern": out.gear += D.TECH[k].cost
	if s.food.mill: out.gear += Book.MILL.cost
	if s.plant.own: out.land += D.PLOT_COST; for k in s.plant.halls: for i in s.plant.halls[k]: out.rooms += D.HALLS[k].cost[i]
	if s.co.own: out.company = maxf(0.0, assets() - s.co.loan)
	return out

# ---------------------------------------------------------------- the manager
func _tick_business(dt: float) -> void:
	if not _mild: _tick_permits(dt)
	super(dt)
func _autopilot() -> void:
	super()
	if s.auto.get("permit", false) and s.t > s.get("permit_t", 0.0) and s.t > 120.0: s.permit_t = s.t + 15.0; _auto_permits()
## One thing at a time, and only with money that the farm does not need.
func _auto_permits() -> void:
	for k in ["safe", "green", "breeder"]:
		if has_permit(k) or permit_waits(k): continue
		var left: Array = permit_needs(k).filter(func(q): return not q.ok); var bill: int = left.reduce(func(n, q): return n + q.cost, 0) + permit_fee(k)
		if s.money < reserve() * (1.2 if s.grade else 1.8) + bill or left.any(func(q): return q.do in ["care", "mothers"]): continue
		if left.is_empty():
			if ask_permit(k) == "": _say("auto", {"text": T("Your manager asked for a permit: %s") % low(D.PERMITS[k].name)})
		elif permit_step(left[0].do) == "": _say("auto", {"text": T("For the %s: %s") % [low(D.PERMITS[k].name), low(left[0].text)]})
		return
func run_all(on: bool) -> void: super(on); s.auto["permit"] = on
