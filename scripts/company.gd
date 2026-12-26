extends "res://scripts/plant.gd"
## The pig company: other sites in eight regions, six-storey buildings, contract farmers, hundreds of people you know only as a number, and the head office.
## Here nothing is counted pig by pig. A floor is one group of 1,000 that fills, grows, leaves and is washed. Its costs are settled on the day it is sold.
## Everything lives in s.co. While the player is away every floor finishes at most one group and then waits, and nobody falls ill.

var _co_t := 0.0
var _co_owe := {"company_wages": 0.0, "company_bank": 0.0}
var _loads := {}                 # region -> pigs a minute that reach its shops
var _sums := {}                  # what the company is built to earn right now, see co_sums()
var _best := []                  # what would pay best next
var _best_t := 0.0

func _fill() -> void:
	super()
	var old: bool = s.has("co") or came_from >= 9
	if not s.has("co"): s.co = {}
	s.co.merge({"own": false, "name": "", "since": 0.0, "hq": 0, "sites": [], "loan": 0.0, "listed": false, "dept": {}, "rules": {"pay": "normal", "leave": "month", "entry": "shower", "vacc": "basic"}, "ahead": {},
		"people": [], "people_t": 0.0, "fever": {}, "now": {"in": 0.0, "out": 0.0, "pigs": 0.0}, "now_t": 0.0, "past": [], "n": {"sold": 0, "lost": 0, "in": 0.0, "out": 0.0, "groups": 0, "fevers": 0, "visits": 0}})
	for k in D.DEPT_ORDER: if not s.co.dept.has(k): s.co.dept[k] = 0
	s.auto.merge({"company": s.auto.all and old})       # a farm from an older version is asked first
	_sums = {}; _best = []; _best_t = 0.0

# ---------------------------------------------------------------- looking things up
func site(id: int):
	for si in s.co.sites: if si.id == id: return si
	return null
func site_in(reg: String):
	for si in s.co.sites: if si.reg == reg: return si
	return null
func unit(si, id: int):
	for u in si.units: if u.id == id: return u
	return null
func units_of(si, kind: String) -> Array: return si.units.filter(func(u): return u.kind == kind)
func ready_units(si, kind: String) -> Array: return si.units.filter(func(u): return u.kind == kind and not (u.build and u.build.what == "all"))
func dept(k: String) -> int: return s.co.dept[k]
func co_breed(b: String) -> Dictionary: return D.CROSS if b == "cross" else D.BREEDS[b]
## A company fills whole buildings, so it keeps full-size breeds only.
func co_breeds() -> Array: return D.BREED_ORDER.filter(func(b): return D.BREEDS[b].get("size", 1.0) >= 0.8) + (["cross"] if s.tech.has("genes") else [])
func free_plot(si) -> int:
	for i in plots(si): if not si.units.any(func(u): return u.plot == i): return i
	return -1
func site_name(si) -> String: return D.REGIONS[si.reg].name
func unit_name(si, u) -> String:
	if u.kind != "tower": return D.UNITS[u.kind].short
	return T("Building %d") % (units_of(si, "tower").find(u) + 1)
func floor_name(si, u, i: int) -> String: return T("%s, floor %d") % [unit_name(si, u), i + 1] if u.kind == "tower" else T("Barn %d") % (i + 1) if u.kind == "barns" else T("Contract farmers")
func all_floors() -> int: return s.co.sites.reduce(func(n, si): return n + si.units.reduce(func(k, u): return k + u.floors.size(), 0), 0)
func tall_floors() -> int: return s.co.sites.reduce(func(n, si): return n + units_of(si, "tower").reduce(func(k, u): return k + u.floors.size(), 0), 0)
func co_pigs() -> int: return int(s.co.sites.reduce(func(n, si): return n + site_pigs(si), 0.0))
func site_pigs(si) -> float: return si.units.reduce(func(k, u): return k + u.floors.reduce(func(m, f): return m + f.n, 0.0), 0.0)
## Everybody on the payroll: sites, head office, the meat factory and the farm where it all began.
func employees() -> int: return int(s.co.sites.reduce(func(n, si): return n + si.crew + (1 if si.mgr else 0), 0.0)) + office_staff() + s.staff.size() - 1 + s.plant.crew
func office_staff() -> int:
	if not s.co.own: return 0
	return D.HQ[s.co.hq - 1].staff + D.DEPT_ORDER.reduce(func(n, k): return n + (D.DEPT_STAFF[dept(k) - 1] if dept(k) else 0), 0)
func sites_most() -> int: return D.HQ[s.co.hq - 1].sites if s.co.own else 0
## Your own breeding makes every company pig a little better too.
func gene() -> float: return 1.0 + (0.03 if s.tech.has("genes") else 0.0) + (0.03 if s.tech.has("embryo") else 0.0)

# ---------------------------------------------------------------- founding it, and opening sites
func firm_open() -> bool: return s.grade >= D.CO_FROM
func why_not_company() -> String:
	if s.co.own: return T("You already run a company")
	if not firm_open(): return T("First reach your goal: %s") % low(goals()[s.grade if s.grade < D.CO_FROM - 1 else D.CO_FROM - 1].name)
	return T("Not enough money") if s.money < D.HQ[0].cost else ""
func found_company(title := "") -> String:
	var why := why_not_company(); if why: return why
	var c: Dictionary = s.co; _pay(D.HQ[0].cost, "company_build"); c.own = true; c.hq = 1; c.since = s.t; c.name = title.strip_edges().left(22) if title.strip_edges() else brand() + T(" Group")
	_new_chiefs(); _add_site("zj"); _say("co_found", {"name": c.name}); return ""
func name_company(t: String) -> void: s.co.name = t.strip_edges().left(22)
func why_not_region(reg: String) -> String:
	if not s.co.own: return T("Found your company first")
	if site_in(reg): return T("You already have a site here")
	if s.co.sites.size() >= sites_most(): return T("Your head office can only look after %d sites") % sites_most()
	return T("Not enough money") if s.money < land_cost(reg) else ""
func open_region(reg: String) -> String:
	var why := why_not_region(reg); if why: return why
	_pay(land_cost(reg), "company_build"); _add_site(reg); _say("co_site", {"name": D.REGIONS[reg].name, "id": s.co.sites[-1].id}); return ""
func _add_site(reg: String) -> void:
	var b: String = main_breed(); if not b in co_breeds(): b = best_breed(reg)
	if s.tech.has("genes") and D.BREEDS[b].growth < 1.2: b = "cross"
	s.co.sites.append({"id": _id(), "reg": reg, "units": [], "mgr": {}, "crew": 0.0, "mood": 0.65, "skill": 0.45, "breed": b, "seen": s.t, "odd": [], "odd_t": 150.0, "found": [], "lock": false, "in": 0.0, "out": 0.0}); _best_t = 0.0
func why_not_hq() -> String:
	if not s.co.own: return T("Found your company first")
	if s.co.hq >= D.HQ.size(): return T("This is as big as it gets")
	return T("Not enough money") if s.money < D.HQ[s.co.hq].cost else ""
func grow_hq() -> String:
	var why := why_not_hq(); if why: return why
	_pay(D.HQ[s.co.hq].cost, "company_build"); s.co.hq += 1; _best_t = 0.0; _say("co_hq", {"name": D.HQ[s.co.hq - 1].name, "sites": sites_most()}); return ""
func why_not_dept(k: String) -> String:
	if not s.co.own: return T("Found your company first")
	var n := dept(k); if n >= D.DEPT_COST.size(): return T("This is as big as it gets")
	if n >= s.co.hq: return T("Enlarge your head office first")
	if k == "tech" and not s.tech.has(D.DEPT_TECH[s.mode][n]): return T("Research %s on your own farm first") % low(D.TECH[D.DEPT_TECH[s.mode][n]].name)
	return T("Not enough money") if s.money < D.DEPT_COST[n] else ""
func grow_dept(k: String) -> String:
	var why := why_not_dept(k); if why: return why
	_pay(D.DEPT_COST[dept(k)], "company_build"); s.co.dept[k] += 1; _best_t = 0.0; _say("co_dept", {"name": D.DEPTS[k].name, "text": D.DEPTS[k].steps[dept(k) - 1]}); return ""

# ---------------------------------------------------------------- building
func unit_cost(kind: String) -> int: return D.UNITS[kind].cost + D.UNITS[kind].floor
func why_not_unit(sid: int, kind: String) -> String:
	var si = site(sid); if si == null: return T("There is no such site")
	if kind == "farmers":
		if units_of(si, "farmers").size() >= D.FARMERS_MOST: return T("Every family that wants a contract has one")
	elif kind in ["mill", "abattoir"] and units_of(si, kind): return T("One is enough for a site")
	elif free_plot(si) < 0: return T("Every plot on this site is taken")
	return T("Not enough money") if s.money < unit_cost(kind) else ""
func add_unit(sid: int, kind: String, plot := -1) -> String:
	var why := why_not_unit(sid, kind); if why: return why
	var si = site(sid); var q = D.UNITS[kind]
	if kind == "farmers": plot = -1
	elif plot < 0 or si.units.any(func(u): return u.plot == plot): plot = free_plot(si)
	_pay(unit_cost(kind), "company_build")
	si.units.append({"id": _id(), "kind": kind, "plot": plot, "floors": [], "build": {"what": "all", "left": q.secs + q.floor_secs, "secs": q.secs + q.floor_secs}}); _best_t = 0.0
	_say("co_start", {"site": sid, "unit": si.units[-1].id, "name": q.name}); return ""
func why_not_floor(sid: int, uid: int) -> String:
	var si = site(sid); var u = unit(si, uid) if si else null; if u == null or u.kind != "tower": return T("Only a tall building takes another floor")
	if u.build: return T("The builders are still busy here")
	if u.floors.size() >= D.UNITS.tower.floors: return T("Six floors is as high as it goes")
	return T("Not enough money") if s.money < D.UNITS.tower.floor else ""
func add_storey(sid: int, uid: int) -> String:
	var why := why_not_floor(sid, uid); if why: return why
	var u = unit(site(sid), uid); _pay(D.UNITS.tower.floor, "company_build"); u.build = {"what": "floor", "left": D.UNITS.tower.floor_secs, "secs": D.UNITS.tower.floor_secs}; _best_t = 0.0
	_say("co_start", {"site": sid, "unit": uid, "name": T("Floor %d") % (u.floors.size() + 1)}); return ""
func _built(si, u) -> void:
	var what: String = u.build.what; u.build = {}
	if what == "floor" or u.kind == "tower": u.floors.append(_new_floor())
	else: for i in D.UNITS[u.kind].floors: u.floors.append(_new_floor())
	# The very first group of all arrives half-grown, so the company earns something within minutes.
	if what == "all" and s.co.n.groups == 0 and all_floors() == u.floors.size() and u.floors: for f in u.floors: f.kg = 78.0; f.half = true
	_best_t = 0.0; _say("co_built", {"site": si.id, "unit": u.id, "kind": u.kind, "floors": u.floors.size(), "name": D.UNITS[u.kind].name if what == "all" else T("%s, floor %d") % [unit_name(si, u), u.floors.size()], "where": site_name(si)})
static func _new_floor() -> Dictionary: return {"use": "fat", "st": "fill", "t": 0.0, "n": 0.0, "kg": D.CO.from, "ill": {}, "asf": 0.0, "known": false, "lost": 0.0, "groups": 0}
## How one group is raised, and when it leaves. Without a plan every group is a usual one. See firm.gd.
func group_to(_si, _f: Dictionary) -> float: return D.CO.to
func group_most(_si, _f: Dictionary) -> float: return D.CO.to + 20.0
func group_room(_si, _f: Dictionary) -> float: return 1.0
func group_pace(_si, _f: Dictionary) -> float: return 1.0
func group_plan_pace(_si, _f: Dictionary) -> float: return 1.0
func group_risk(_si, _f: Dictionary) -> float: return 1.0
func group_worth(_si, _f: Dictionary) -> float: return 1.0
func group_feed(_si, _f: Dictionary) -> float: return 1.0
func group_goes(_si, _f: Dictionary) -> bool: return true
func _group_ate(_si, _f: Dictionary, _gain: float, _d: float) -> void: pass
func _group_in(_si, _u, _f: Dictionary) -> void: pass
func _group_new(_si, _u, _f: Dictionary) -> void: pass
func _order_extra(_si, _u, _f: Dictionary, _n: float, _brings: float) -> float: return 0.0
## A floor of mothers gives piglets to every site: piglets may cross a region's border, pigs for slaughter may not.
func set_use(sid: int, uid: int, i: int, use: String) -> String:
	var u = unit(site(sid), uid); if u == null or i >= u.floors.size(): return T("There is no such floor")
	var f = u.floors[i]; if f.use == use: return ""
	if u.kind == "farmers": return T("Contract farmers only fatten pigs")
	if use == "mums":
		if s.money < D.CO.sows: return T("Not enough money")
		_pay(D.CO.sows, "company")
	if f.n > 0.0 and f.use == "fat" and f.kg > 45.0: _ship_floor(site(sid), u, f)       # piglets that have only just come move to another floor
	f.use = use; f.st = "wash"; f.t = 0.0; f.n = 0.0; f.kg = D.CO.from; f.ill = {}; _best_t = 0.0; return ""
## Takes a building down. What is in it is sold first, and part of the price comes back.
func why_not_remove(sid: int, uid: int) -> String:
	var u = unit(site(sid), uid); if u == null: return T("It is already gone")
	return T("Not while there is swine fever here") if site(sid).lock else ""
func remove_unit(sid: int, uid: int) -> String:
	var why := why_not_remove(sid, uid); if why: return why
	var si = site(sid); var u = unit(si, uid)
	for f in u.floors: if f.use == "fat" and f.n > 0.0 and f.kg > 60.0: _ship_floor(si, u, f)
	si.units.erase(u); _co_in(scrap(u)); _best_t = 0.0; _say("co_removed", {"site": sid, "unit": uid}); return ""
func scrap(u) -> float: return 0.25 * (D.UNITS[u.kind].cost + (D.UNITS.tower.floor * maxi(1, u.floors.size()) if u.kind == "tower" else 0)) if u.kind != "farmers" else 0.0
func set_co_breed(sid: int, b: String) -> void: site(sid).breed = b; _best_t = 0.0

# ---------------------------------------------------------------- people
func crew_wanted(si) -> int:
	var n := 0.0
	for u in si.units: if not (u.build and u.build.what == "all"): n += D.UNITS[u.kind].staff * (u.floors.size() if u.kind in ["tower", "barns"] else 1)
	if n > 0.0 and si.units.any(func(u): return u.plot >= 0): n += 20.0       # gate, canteen, drivers
	return ceili(n * (1.0 - 0.12 * dept("tech")) * (0.9 if si.mgr.get("way", "") == "gadget" else 1.0))
func co_staffing(si) -> float: var n := crew_wanted(si); return 1.0 if n == 0 else minf(1.0, si.crew / n)
func _new_chiefs() -> void:
	var c: Dictionary = s.co; c.people_t = 150.0; c.people = []; var names := D.CHIEFS.filter(func(n): return not c.sites.any(func(si): return si.mgr.get("name", "") == n)); var ways: Array = D.WAYS.keys()
	for i in 3:
		var k := snappedf(clampf(rng.randfn(0.85, 0.17) + 0.05 * dept("train"), 0.5, 1.25), 0.01)
		c.people.append({"name": names.pop_at(rng.randi() % names.size()), "skill": k, "way": ways.pop_at(rng.randi() % ways.size()), "wage": int(snappedf(160.0 + 520.0 * maxf(0.0, k - 0.4), 10.0)), "own": false})
func hire_chief(sid: int, i: int) -> String:
	var c: Dictionary = s.co; var si = site(sid); if si == null or i < 0 or i >= c.people.size(): return T("That person has found another job")
	var a: Dictionary = c.people[i]; if s.money < a.wage * 2: return T("Not enough money")
	_pay(a.wage * 2, "company"); si.mgr = a; c.people.remove_at(i); _best_t = 0.0; _say("co_chief", {"name": a.name, "where": site_name(si)}); return ""
## Somebody who carried buckets with you knows how you like things done.
func promote(pid: int, sid: int) -> String:
	var w = person(pid); var si = site(sid); if w == null or w.you or si == null: return T("That does not work")
	if w.has("vet"): return T("You need your surgeon here")
	var k := snappedf(clampf((w.feed + w.clean + w.care) / 3.0 * 0.95, 0.6, 1.25), 0.01); si.mgr = {"name": w.name, "skill": k, "way": "names", "wage": int(snappedf(160.0 + 420.0 * maxf(0.0, k - 0.4), 10.0)), "own": true}; si.mood = minf(1.0, si.mood + 0.10)
	_drop_job(w); s.staff.erase(w); _best_t = 0.0; _say("co_chief", {"name": si.mgr.name, "where": site_name(si), "own": true}); return ""
func set_rule(k: String, v: String) -> void: s.co.rules[k] = v; _best_t = 0.0
## What the mood on a site is heading for.
func mood_goal(si) -> float:
	var r: Dictionary = s.co.rules; var m := 0.58
	m += {"low": -0.18, "normal": 0.0, "high": 0.18}[r.pay] + {"long": -0.14, "month": 0.0, "week": 0.13}[r.leave] + {"strict": -0.07, "shower": 0.0, "open": 0.02}[r.entry]
	if si.mgr: m += 0.05 * si.mgr.skill + {"names": 0.12, "calm": 0.08}.get(si.mgr.way, 0.0)
	return clampf(m - (0.12 if co_staffing(si) < 0.75 else 0.0) - (0.10 if si.lock else 0.0) + 0.12 * maxf(0.0, 1.0 - (s.t - si.seen) / 420.0), 0.05, 1.0)
func leaving(si) -> float: return 0.030 * pow(1.35 - si.mood, 2.0) * (1.0 - 0.2 * dept("train")) * (0.6 if si.mgr.get("way", "") == "names" else 1.0)       # share of the crew that leaves in a minute
## How well a site works, all told. 1 is a good site.
func work(si) -> float:
	var q: float = (0.50 + 0.50 * co_staffing(si)) * (0.94 + 0.08 * si.skill) * (0.94 + 0.08 * si.mood) * (0.93 + 0.08 * si.mgr.skill if si.mgr else 0.90) * (1.0 - 0.02 * si.odd.size())
	return q * (0.97 if si.mgr.get("way", "") == "calm" else 1.0)

# ---------------------------------------------------------------- what a pig costs and brings
func co_fit(b: String, reg: String, tall: bool) -> float:
	var q := co_breed(b); var r = D.REGIONS[reg]; var off: float = maxf(0.0, r.hot - 1.0 - q.heat) * 0.025 + maxf(0.0, r.cold - 1.0 + q.cold / 5.0) * 0.03
	return 1.0 - off * (0.5 if tall else 1.0)
func grow_secs(si, kind: String, quality := -1.0) -> float:
	return D.CO.grow / (co_breed(si.breed).growth * co_fit(si.breed, si.reg, kind == "tower") * gene() * (1.0 + 0.03 * dept("tech")) * (quality if quality > 0.0 else work(si)) * (0.95 if kind == "farmers" else 1.0))
func cycle_secs(si, kind: String, quality := -1.0) -> float: return D.CO.fill + grow_secs(si, kind, quality) + D.CO.ship + D.CO.wash
func co_market() -> float: return s.market.price * D.CO.lot * market_push()
## Rival companies change these, see rivals.gd
## More land and other countries, see reach.gd
func plots(_si) -> int: return D.PLOTS
func buyers_in(r: String) -> Dictionary: return D.REGIONS[r]
func outlets(_si) -> Array: return D.REGION_ORDER
func meat_road(home: String, r: String) -> float: return 0.0 if r == home else D.CO.road
func _meat_sent(_to: String, _n: float) -> void: pass
func region_want(reg: String) -> float: return buyers_in(reg).want
func land_cost(reg: String) -> int: return D.REGIONS[reg].land
func price_push(_reg: String) -> float: return 1.0
func market_push() -> float: return 1.0
func fill_share() -> float: return 1.0
func _extra(_n: float, _brings: float) -> float: return 0.0
func full_market(reg: String, load: float) -> float: var want: float = region_want(reg) * (1.0 + 0.15 * dept("sales")); return clampf(D.GLUT.rate * (load / want - D.GLUT.from), 0.0, D.GLUT.most)
func reg_price(reg: String, load: float, market := -1.0) -> float: return (market if market > 0.0 else co_market()) * buyers_in(reg).price * (1.0 + 0.01 * dept("sales")) * (1.0 - full_market(reg, load)) * price_push(reg)
## The costs of raising one pig on this site, part by part.
func pig_costs(si, kind: String, own: float, mill: bool) -> Dictionary:
	var q := co_breed(si.breed); var buy := 1.0 - 0.03 * dept("buy"); var L: float = D.CO.to - D.CO.from
	var out := {"piglet": lerpf(D.CO.young, D.CO.own, own) * buy, "feed": L * D.CO.eat * q.eat / q.growth * D.CO.feed * D.REGIONS[si.reg].feed * buy * (0.88 if mill else 1.0) * (0.96 if si.mgr.get("way", "") == "count" else 1.0) * (1.0 - 0.02 * dept("tech"))}
	out.care = {"basic": 3.0, "combined": 7.0, "premium": 14.0}[s.co.rules.vacc] + (0.0 if kind == "farmers" else D.CO.power + (3.0 if kind == "tower" else 0.0)) + {"strict": 4.0, "shower": 1.0, "open": 0.0}[s.co.rules.entry]
	out.haul = D.CO.haul; out.fee = D.UNITS.farmers.fee if kind == "farmers" else 0.0; return out
static func _add_up(d: Dictionary) -> float: return d.values().reduce(func(a, b): return a + b, 0.0)
func wage_rate() -> float: return D.CO.wage * {"low": 0.8, "normal": 1.0, "high": 1.3}[s.co.rules.pay]

# ---------------------------------------------------------------- the whole company as numbers: what it is built to earn in a minute
## A site in a few numbers. The menus and autopilot change one of them to see what would pay best.
func _shape() -> Dictionary:
	var out := {"sites": [], "staff": 0.0}
	for si in s.co.sites:
		var q := {"id": si.id, "si": si, "reg": si.reg, "tower": 0, "barns": 0, "farmers": 0, "mums": 0, "mill": not ready_units(si, "mill").is_empty(), "abattoir": not ready_units(si, "abattoir").is_empty()}
		for u in si.units: for f in u.floors: q["mums" if f.use == "mums" else u.kind] += 1
		out.sites.append(q)
	return out
## Where every pig goes, and what is left after all costs. "steady" leaves out what is wrong today, for looking ahead.
func co_sums(shape: Dictionary, steady := true) -> Dictionary:
	var loads := {}; var rates := []; var born := 0.0; var need := 0.0; var net := 0.0; var pigs := 0.0; var wage := wage_rate(); var pay := 0.0
	for q in shape.sites:
		var by := {}; var all := 0.0; var good := clampf(work(q.si) if not steady else 0.99, 0.5, 1.2)
		for k in ["tower", "barns", "farmers"]: by[k] = q[k] * D.CO_FLOOR * 60.0 / cycle_secs(q.si, k, good) if q[k] else 0.0; all += by[k]
		rates.append([by, all]); need += all; born += q.mums * D.CO.litters
	var own := minf(1.0, born / need) if need > 0.0 else 0.0; var live := 1.0 - D.CO.die
	for i in shape.sites.size(): var q = shape.sites[i]; var cut: float = minf(rates[i][1] * live, D.CO.line) if q.abattoir else 0.0; rates[i].append(cut); loads[q.reg] = loads.get(q.reg, 0.0) + rates[i][1] * live - cut
	# Meat goes wherever it brings the most, a lorry at a time.
	var meat := []
	for i in shape.sites.size():
		var left: float = rates[i][2]; var got := 0.0; var home: String = shape.sites[i].reg; var ways := outlets(shape.sites[i].si) if left > 1.0 else []
		while left > 1.0:
			var part := minf(left, 350.0); var top := ""; var best := -1.0
			for r in ways: var p: float = reg_price(r, loads.get(r, 0.0) + part) * D.CO.to - meat_road(home, r); if p > best: best = p; top = r
			loads[top] = loads.get(top, 0.0) + part; got += part * best; left -= part
			meat.append([i, top, part])
		rates[i].append(got)
	for i in shape.sites.size():
		var q = shape.sites[i]; var si = q.si; var all: float = rates[i][1]; var pigs_out: float = all * live; pigs += pigs_out; var m: float = co_breed(si.breed).meat; var worth := 1.0 + (m - 1.0) * 0.5
		var alive: float = pigs_out - rates[i][2]; net += alive * reg_price(q.reg, loads.get(q.reg, 0.0)) * D.CO.to * worth + rates[i][3] * worth + rates[i][2] * (D.CO.meat + D.CO.fame * s.plant.fame)
		for k in rates[i][0]: if rates[i][0][k] > 0.0: net -= rates[i][0][k] * _add_up(pig_costs(si, k, own, q.mill))
		var crew: float = q.tower * D.UNITS.tower.staff + q.barns * D.UNITS.barns.staff + q.farmers * D.UNITS.farmers.staff + q.mums * D.UNITS.tower.staff + (D.UNITS.mill.staff if q.mill else 0) + (D.UNITS.abattoir.staff if q.abattoir else 0)
		pay += crew * (1.0 - 0.12 * dept("tech")) * wage + (20.0 * wage if q.tower + q.barns + q.mums else 0.0) + (si.mgr.wage if si.mgr else 300.0)
	pay += office_staff() * wage
	return {"loads": loads, "own": own, "net": net - pay, "pigs": pigs, "wages": pay, "meat": meat}
## What one pig from this site brings and costs, for the menus.
func one_pig(si, kind := "tower") -> Dictionary:
	var out := pig_costs(si, kind, _sums.get("own", 0.0), not ready_units(si, "mill").is_empty()); var worth: float = 1.0 + (co_breed(si.breed).meat - 1.0) * 0.5
	var way := ways_out(si); var cut: float = way.cut; var best: String = way.to; out = {"costs": out, "live": reg_price(si.reg, _loads.get(si.reg, 0.0)) * D.CO.to * worth}
	out.brings = out.live if cut <= 0.0 else lerpf(out.live, reg_price(best, _loads.get(best, 0.0)) * D.CO.to * worth + D.CO.meat + D.CO.fame * s.plant.fame - meat_road(si.reg, best), cut); out.net = out.brings - _add_up(out.costs); return out
## Which share of this site's pigs its own meat plant takes, and the region most of that meat goes to.
func ways_out(si) -> Dictionary:
	if ready_units(si, "abattoir").is_empty(): return {"cut": 0.0, "to": si.reg}
	var i: int = s.co.sites.find(si); var by := {}; var sum := 0.0
	for m in _sums.get("meat", []): if m[0] == i: by[m[1]] = by.get(m[1], 0.0) + m[2]; sum += m[2]
	var top: String = si.reg
	for r in by: if by[r] > by.get(top, 0.0): top = r
	var rate := 0.0
	for u in si.units: rate += u.floors.filter(func(f): return f.use == "fat").size() * D.CO_FLOOR * 60.0 / cycle_secs(si, u.kind if u.kind in ["tower", "barns", "farmers"] else "tower")
	return {"cut": clampf(D.CO.line / maxf(rate, 1.0), 0.0, 1.0), "to": top}

# ---------------------------------------------------------------- time passes
func _tick_company(dt: float) -> void:
	var c: Dictionary = s.co; if not c.own: return
	_co_t += dt; if _co_t < 0.5: return
	var d := _co_t; _co_t = 0.0; _sums = co_sums(_shape(), false); _loads = _sums.loads
	for si in c.sites: _tick_site(si, d)
	_tick_co_fever(d)
	c.people_t -= d; if c.people_t <= 0.0: _new_chiefs()
	if c.ahead and (s.t >= c.ahead.until or c.ahead.left <= 0.0): _say("co_ahead_over", {"left": int(c.ahead.left)}); c.ahead = {}
	_co_owe.company_wages += _payroll() / 60.0 * d; _co_owe.company_bank += c.loan * D.CO_LOAN.rate / 60.0 * d
	for k in _co_owe: if _co_owe[k] >= 1.0: _co_out(_co_owe[k], k); _co_owe[k] = 0.0
	c.now_t += d
	if c.now_t >= 60.0:
		if c.listed and c.now["in"] > c.now.out: var share: float = (c.now["in"] - c.now.out) * D.CO_LIST.share; _co_out(share, "company_shares")
		c.past.append(c.now); c.now = {"in": 0.0, "out": 0.0, "pigs": 0.0}; c.now_t = 0.0; if c.past.size() > 12: c.past.pop_front()
func _payroll() -> float: return (s.co.sites.reduce(func(n, si): return n + si.crew, 0.0) + office_staff()) * wage_rate() + s.co.sites.reduce(func(n, si): return n + si.mgr.get("wage", 0.0), 0.0)
func _co_out(n: float, what := "company") -> void: _pay(n, what); s.co.now.out += n; s.co.n.out += n
func _co_in(n: float) -> void:       # company money does not go through the farm's own loan or feed bill
	s.money += n; s.stats.earned += n; s.books["in"].company = s.books["in"].get("company", 0.0) + n; s.co.now["in"] += n; s.co.n["in"] += n

func _tick_site(si, d: float) -> void:
	var want := crew_wanted(si); var c: Dictionary = s.co; var gap: float = want - si.crew
	if gap > 0.0 and s.money > 0.0:
		var more := minf(gap, (30.0 + 40.0 * dept("train")) * {"low": 0.6, "normal": 1.0, "high": 1.6}[c.rules.pay] / 60.0 * d); si.skill = (si.skill * si.crew + (0.40 + 0.08 * dept("train")) * more) / maxf(1.0, si.crew + more); si.crew += more; _co_out(more * D.CO.hire)
	elif gap < 0.0: si.crew = maxf(want, si.crew - 40.0 / 60.0 * d)
	si.crew = maxf(0.0, si.crew * (1.0 - leaving(si) / 60.0 * d)); si.skill = move_toward(si.skill, minf(1.0, 0.72 + 0.09 * dept("train")), 0.0011 * d * (1.0 + 0.5 * dept("train"))); si.mood = move_toward(si.mood, mood_goal(si), d / 260.0)
	if s.money < -20000.0: si.mood = maxf(0.05, si.mood - 0.004 * d)
	# Small things go wrong where nobody looks.
	if si.units.any(func(u): return u.plot >= 0 and not u.floors.is_empty()):
		si.odd_t -= d * (1.0 if si.mgr else 1.8) * (0.6 if si.mgr.get("way", "") == "early" else 1.0) * (1.0 - 0.2 * dept("tech"))
		if si.odd_t <= 0.0: si.odd_t = rng.randf_range(130.0, 210.0); if si.odd.size() < 4: si.odd.append(_odd(si))
	for u in si.units:
		if u.build:
			u.build.left -= d
			if u.build.left <= 0.0: _built(si, u)
			elif u.build.what == "all": continue
		for f in u.floors: _tick_floor(si, u, f, d)
func _odd(si) -> int:
	var free := range(D.ODD.size()).filter(func(i): return not i in si.odd and not i in si.found and (i not in [1, 5] or not units_of(si, "tower").is_empty())); return free[rng.randi() % free.size()] if free else 0

func _tick_floor(si, u, f: Dictionary, d: float) -> void:
	var c: Dictionary = s.co; f.t += d
	match f.st:
		"fill":
			var secs: float = D.CO.fill * (3.0 if f.use == "mums" else 1.0); f.n = minf(D.CO_FLOOR, D.CO_FLOOR * f.t / secs) * (fill_share() * group_room(si, f) if f.use == "fat" else 1.0)
			if f.t >= secs: f.st = "mums" if f.use == "mums" else "grow"; f.t = 0.0; _group_in(si, u, f)
		"grow":
			var had: float = f.kg; f.kg += (D.CO.to - D.CO.from) / grow_secs(si, u.kind) * d * (D.CO_SICK.slow if f.ill or f.asf > 0.0 else 1.0) * group_pace(si, f) * (0.0 if f.kg > group_most(si, f) else 1.0); _group_ate(si, f, f.kg - had, d)
			var gone: float = minf(f.n, f.n * D.CO.die / grow_secs(si, u.kind) * d * (1.6 - 0.6 * work(si))); f.n -= gone; f.lost += gone; c.n.lost += gone
			if f.kg >= group_to(si, f) and not si.lock and f.asf <= 0.0 and group_goes(si, f): f.st = "ship"; f.t = 0.0
		"ship":
			if si.lock or f.asf > 0.0: f.st = "grow"
			elif f.t >= D.CO.ship: _ship_floor(si, u, f)
		"wash": if f.t >= (D.CO.wash_sick if f.get("sick", false) else D.CO.wash): f.st = "fill"; f.t = 0.0; f.n = 0.0; f.kg = D.CO.from; f.erase("sick"); f.erase("half"); _group_new(si, u, f)
	if f.st in ["grow", "mums"] and f.asf <= 0.0: _tick_co_ill(si, u, f, d)
## The group leaves: what it brings, less everything it has cost.
func _ship_floor(si, u, f: Dictionary) -> void:
	var c: Dictionary = s.co; if f.n < 1.0 or f.use != "fat": f.st = "wash"; f.t = 0.0; return
	var n: float = f.n; var way := ways_out(si); var worth: float = (1.0 + (co_breed(si.breed).meat - 1.0) * 0.5) * f.kg * group_worth(si, f); var market := co_market()
	if c.ahead:
		var fixed: float = minf(n, c.ahead.left); market = lerpf(market, c.ahead.price * D.CO.lot, fixed / n); c.ahead.left -= fixed
	var cut: float = way.cut; var to: String = way.to; var live := reg_price(si.reg, _loads.get(si.reg, 0.0), market) * worth; var brings := live
	if cut > 0.0: brings = lerpf(live, reg_price(to, _loads.get(to, 0.0), market) * worth + D.CO.meat + D.CO.fame * s.plant.fame - meat_road(si.reg, to), cut); _meat_sent(to, n * cut)
	var q := pig_costs(si, u.kind, _sums.get("own", 0.0), not ready_units(si, "mill").is_empty()); q.feed *= group_feed(si, f); if f.get("half", false): q.piglet += 75.0; q.feed *= 0.45
	var spent: float = (n + f.lost) * (q.piglet + q.care) + (n + f.lost * 0.5) * q.feed + n * (q.haul + q.fee); var got := n * brings + _extra(n, brings) + _order_extra(si, u, f, n, brings); _co_in(got); _co_out(spent); si["in"] += got; si.out += spent
	c.n.sold += int(n); c.n.groups += 1; c.now.pigs += n; f.groups += 1; f.st = "wash"; f.t = 0.0; f.n = 0.0; f.lost = 0.0; f.ill = {}
	_say("co_sold", {"site": si.id, "unit": u.id, "floor": u.floors.find(f), "n": int(n), "net": got - spent, "value": got})

# ---------------------------------------------------------------- illness
func ill_rate(si, u) -> float:
	var r: Dictionary = s.co.rules; var b := co_breed(si.breed); var bought: float = 1.0 - _sums.get("own", 0.0)
	return D.CO_SICK.rate * D.REGIONS[si.reg].risk / b.hardy * {"tower": 0.8, "barns": 1.0, "farmers": 1.6}.get(u.kind, 1.0) * {"basic": 1.0, "combined": 0.67, "premium": 0.5}[r.vacc] * {"strict": 0.65, "shower": 1.0, "open": 2.6}[r.entry] * {"long": 0.85, "month": 1.0, "week": 1.15}[r.leave] * [1.0, 0.75, 0.55, 0.40][dept("vet")] * (0.75 + 0.4 * bought) * (1.0 + 0.10 * si.odd.size()) * (0.75 if si.mgr.get("way", "") == "clean" else 1.0)
func _tick_co_ill(si, u, f: Dictionary, d: float) -> void:
	if f.ill.is_empty():
		if rng.randf() < ill_rate(si, u) * group_risk(si, f) / 60.0 * d: f.ill = {"k": D.CO_ILL[rng.randi() % D.CO_ILL.size()], "t": 0.0, "seen": false, "cure": -1.0}
		return
	var q: Dictionary = f.ill; q.t += d; var gone: float = f.n * D.CO_SICK.die * d * (0.4 if q.cure >= 0.0 else 1.0); f.n -= gone; f.lost += gone; s.co.n.lost += gone
	if not q.seen and q.t > D.CO_SICK.seen * (1.0 - 0.25 * dept("tech")): q.seen = true; _say("co_ill", {"site": si.id, "unit": u.id, "what": D.ILLS[q.k].name, "where": T("%s: %s") % [site_name(si), floor_name(si, u, u.floors.find(f))], "auto": dept("vet") > 0})
	if q.seen and q.cure < 0.0 and dept("vet") > 0: _treat(f)
	if q.cure >= 0.0: q.cure += d
	if q.cure > D.CO_SICK.cured or q.t > D.CO_SICK.lasts * 2.0: f.ill = {}
func _treat(f: Dictionary) -> void: _co_out(f.n * D.CO_SICK.cure); f.ill.cure = 0.0
func treat_cost(si) -> float: return si.units.reduce(func(n, u): return n + u.floors.reduce(func(k, f): return k + (f.n * D.CO_SICK.cure if f.ill and f.ill.seen and f.ill.cure < 0.0 else 0.0), 0.0), 0.0)
func treat_site(sid: int) -> String:
	var si = site(sid); var cost := treat_cost(si); if cost <= 0.0: return T("Nobody needs treatment here")
	if s.money < cost: return T("Not enough money")
	for u in si.units: for f in u.floors: if f.ill and f.ill.seen and f.ill.cure < 0.0: _treat(f)
	return ""

# ---- African swine fever in the company: one site at a time. The whole site stops selling until it is gone.
func fever_rate(si) -> float:
	var r: Dictionary = s.co.rules
	return D.CO_ASF.rate * D.REGIONS[si.reg].risk * {"long": 0.75, "month": 1.0, "week": 1.4}[r.leave] * {"strict": 0.5, "shower": 1.0, "open": 2.6}[r.entry] * [1.0, 0.85, 0.70, 0.55][dept("vet")] * (1.0 + 0.35 * units_of(si, "farmers").size()) * (1.0 + 0.10 * si.odd.size()) * (0.75 if si.mgr.get("way", "") == "clean" else 1.0)
func _tick_co_fever(d: float) -> void:
	var c: Dictionary = s.co; var e: Dictionary = c.fever
	if e.is_empty():
		if s.t - c.since < D.CO_ASF.wait: return
		for si in c.sites:
			if site_pigs(si) > 500.0 and rng.randf() < fever_rate(si) / 60.0 * d: start_fever(si); return
		return
	var si = site(e.site); var alive := false; e.t += d; e.jump -= d
	for u in si.units:
		for f in u.floors:
			if f.asf <= 0.0: continue
			alive = true; f.asf += d
			if f.asf > D.CO_ASF.hatch * (1.0 - 0.18 * dept("tech")): if not f.known: _know(si, u, f)
			if f.known: var gone: float = minf(f.n, maxf(f.n * D.CO_ASF.die, 3.0) * d); f.n -= gone; e.lost += gone; c.n.lost += gone; if f.n < 40.0: _clear(f, e)
	if e.jump <= 0.0:
		e.jump = D.CO_ASF.every; var r: Dictionary = c.rules; var k: float = {"strict": 0.55, "shower": 1.0, "open": 2.2}[r.entry]
		for u in si.units:
			for f in u.floors:
				if f.asf < 8.0: continue
				for u2 in si.units: for f2 in u2.floors: if f2.asf <= 0.0 and f2.n > 100.0 and rng.randf() < k * ({"tower": D.CO_ASF.floor, "barns": D.CO_ASF.barn}.get(u.kind, 0.05) if u2 == u else D.CO_ASF.unit): f2.asf = 0.1
	if alive: e.safe = 0.0
	else:
		e.safe += d
		if e.safe > D.CO_ASF.safe:
			si.lock = false; c.fever = {}; _say("co_over", {"where": site_name(si), "lost": int(e.lost), "secs": e.t, "site": si.id})
func start_fever(si) -> void:
	var pool := []; for u in si.units: for f in u.floors: if f.n > 200.0: pool.append(f); if u.kind != "tower": pool.append(f)
	if pool.is_empty(): return
	pool[rng.randi() % pool.size()].asf = 0.1; s.co.fever = {"site": si.id, "t": 0.0, "lost": 0.0, "safe": 0.0, "jump": D.CO_ASF.every, "known": false, "tested": 0.0, "paid": 0.0}; s.co.n.fevers += 1
func _know(si, u, f: Dictionary) -> void:
	f.known = true; var e: Dictionary = s.co.fever; var first: bool = not e.known; e.known = true; si.lock = true
	_say("co_fever", {"site": si.id, "unit": u.id, "first": first, "where": T("%s: %s") % [site_name(si), floor_name(si, u, u.floors.find(f))]})
func _clear(f: Dictionary, e: Dictionary) -> void:
	e.lost += f.n; e.paid += f.n * D.CO_ASF.pay; s.co.n.lost += f.n; _co_in(f.n * D.CO_ASF.pay); f.n = 0.0; f.asf = 0.0; f.known = false; f.ill = {}; f.lost = 0.0; f.st = "wash"; f.t = 0.0; f.sick = true; f.kg = D.CO.from
## how: "sick" clears the floors that are known to have it, "building" clears every floor of the buildings they are in.
func clear_co(sid: int, how := "sick") -> String:
	var si = site(sid); var e: Dictionary = s.co.fever; if e.is_empty() or e.site != sid: return T("There is no swine fever here")
	var n := 0
	for u in si.units:
		if not u.floors.any(func(f): return f.known): continue
		for f in u.floors: if f.known or (how == "building" and f.n > 0.0): _clear(f, e); n += 1
	if n: _say("co_cleared", {"n": n})
	return "" if n else T("No floor is known to have it")
func test_co_cost(sid: int) -> float: return site_pigs(site(sid)) * D.CO_ASF.test
func test_co(sid: int) -> String:
	var si = site(sid); var e: Dictionary = s.co.fever; if e.is_empty() or e.site != sid: return T("There is no swine fever here")
	var cost := test_co_cost(sid); if s.money < cost: return T("Not enough money")
	_co_out(cost); e.tested = s.t; var n := 0
	for u in si.units: for f in u.floors: if f.asf > 0.0 and not f.known and rng.randf() < D.CO_ASF.finds: _know(si, u, f); n += 1
	_say("co_tested", {"found": n}); return ""

# ---------------------------------------------------------------- going there yourself
## Shows what the reports leave out. People like it when the boss walks round.
func visit(sid: int) -> Array:
	var si = site(sid); if si == null: return []
	if s.t - si.seen > 60.0: si.mood = minf(1.0, si.mood + 0.06); s.co.n.visits += 1
	si.seen = s.t; var new: Array = si.odd.filter(func(i): return not i in si.found); si.found = si.odd.duplicate(); return new
func fix_odd(sid: int) -> String:
	var si = site(sid); if si.found.is_empty(): return T("Everything is in order")
	var cost: int = si.found.size() * D.ODD_COST; if s.money < cost: return T("Not enough money")
	_co_out(cost); si.odd = si.odd.filter(func(i): return not i in si.found); si.found = []; si.fixing = {}; return ""       # nobody has to learn it any more

# ---------------------------------------------------------------- money: the bank, selling ahead, the stock exchange
func assets() -> float:
	var n: float = 0.0; if not s.co.own: return n
	for i in s.co.hq: n += D.HQ[i].cost
	for k in D.DEPT_ORDER: for i in dept(k): n += D.DEPT_COST[i] * 0.3
	for si in s.co.sites: n += D.REGIONS[si.reg].land; for u in si.units: n += D.UNITS[u.kind].cost + (D.UNITS.tower.floor * maxi(1, u.floors.size()) if u.kind == "tower" else 0)
	return n
func co_loan_max() -> float: return floorf((D.CO_LOAN.base + D.CO_LOAN.share * assets()) / 10000.0) * 10000.0 if s.co.own else 0.0
func co_borrow(n: float) -> String:
	if not s.co.own: return T("Found your company first")
	n = minf(n, co_loan_max() - s.co.loan); if n < 1000.0: return T("The bank will not lend more until the company is bigger")
	s.co.loan += n; s.money += n; _say("co_loan", {"n": n}); return ""
func co_repay(n: float) -> String:
	n = minf(n, s.co.loan); if n <= 0.0: return T("There is nothing to pay back")
	if s.money < n: return T("Not enough money")
	s.co.loan -= n; s.money -= n; return ""
## Pigs that will leave within the next minutes, for selling ahead.
func due_soon(mins: float = D.CO_AHEAD.mins) -> float:
	var n := 0.0; for si in s.co.sites: for u in si.units: for f in u.floors: if f.use == "fat" and f.st in ["grow", "ship"] and (group_to(si, f) - f.kg) / (D.CO.to - D.CO.from) * grow_secs(si, u.kind) < mins * 60.0 and not si.lock: n += f.n
	return n
func sell_ahead(part: float) -> String:
	if s.co.ahead: return T("You have already fixed a price")
	var n := due_soon() * part; if n < 100.0: return T("No pigs are due within the next %d minutes") % int(D.CO_AHEAD.mins)
	s.co.ahead = {"price": s.market.price * (1.0 - D.CO_AHEAD.fee), "left": n, "until": s.t + D.CO_AHEAD.mins * 60.0, "n": n}; return ""
func co_profit() -> float:       # dollars a minute, over the last few minutes
	var p: Array = s.co.past.slice(-6); return p.reduce(func(n, q): return n + q["in"] - q.out, 0.0) / p.size() if p else 0.0
func co_value() -> float: return maxf(assets(), assets() * 0.6 + co_profit() * D.CO_LIST.mins * 2.0)
func why_not_list() -> String:
	var c: Dictionary = s.co; if c.listed: return T("You are on the stock exchange")
	if c.sites.size() < D.CO_LIST.regions: return T("Open sites in %d regions first") % D.CO_LIST.regions
	return T("Investors want to see %d employees first") % D.CO_LIST.staff if employees() < D.CO_LIST.staff else ""
func list_company() -> String:
	var why := why_not_list(); if why: return why
	var n := co_value() * D.CO_LIST.share; s.co.listed = true; s.money += n; _say("co_listed", {"n": n}); return ""

# ---------------------------------------------------------------- what to do next: every option with what it would earn
## Each option: {kind, arg, text, why, cost, gain, mins, can}. The one that pays for itself soonest comes first.
func co_options() -> Array:
	if not s.co.own: return []
	if _best_t > s.t and _best: return _best
	_best_t = s.t + 6.0; _best = _find_best(); return _best
func _find_best() -> Array:
	var c: Dictionary = s.co; var out := []; var sh := _shape(); var now: float = co_sums(sh).net; var fat := 0; var mums := 0
	for q in sh.sites: fat += q.tower + q.barns + q.farmers; mums += q.mums
	var add := func(kind: String, arg, text: String, why: String, cost: float, gain: float) -> void: out.append({"kind": kind, "arg": arg, "text": text, "why": why, "cost": cost, "gain": gain, "mins": cost / gain if gain > 1.0 else INF, "rank": cost / gain * (1.6 if arg is Array and str(arg[1]) == "barns" else 1.0) if gain > 1.0 else INF, "can": cost <= s.money})
	var try := func(i: int, key: String, by) -> float: var old = sh.sites[i][key]; sh.sites[i][key] = old + by if by is int else by; var n: float = co_sums(sh).net - now; sh.sites[i][key] = old; return n
	for i in c.sites.size():
		var si = c.sites[i]; var where := site_name(si); var q = sh.sites[i]; var plot := free_plot(si); var tall := units_of(si, "tower").filter(func(u): return u.floors.size() < D.UNITS.tower.floors and not u.build); var busy := units_of(si, "tower").filter(func(u): return u.build)
		if si.mgr.is_empty() and si.units: add.call("chief", si.id, T("A manager for the site in %s") % where, T("Without one, work is slower and more goes wrong"), 600.0, 2000.0)
		var one: float = try.call(i, "tower", 1) if tall or plot >= 0 else 0.0
		if tall: var k: int = tall[0].floors.size() + 1; add.call("floor", [si.id, tall[0].id], T("Floor %d of %s in %s") % [k, low(unit_name(si, tall[0])), where], T("Room for 1,000 more pigs"), D.UNITS.tower.floor, one)
		elif plot >= 0 and busy.is_empty():
			var six: float = try.call(i, "tower", 6); add.call("unit", [si.id, "tower"], T("A six-storey building in %s") % where, T("Starts with one floor. Full, it holds 6,000 pigs"), unit_cost("tower"), six * unit_cost("tower") / (D.UNITS.tower.cost + 6.0 * D.UNITS.tower.floor))
			if c.sites.all(func(z): return units_of(z, "tower").is_empty()): out[-1].rank *= 0.4       # the first tall building is where a company starts
		if plot >= 0: add.call("unit", [si.id, "barns"], T("Low barns in %s") % where, T("2,000 pigs at once, but they fill a whole plot"), unit_cost("barns"), try.call(i, "barns", 2) * 0.8)
		if units_of(si, "farmers").size() < D.FARMERS_MOST: add.call("unit", [si.id, "farmers"], T("Contract farmers in %s") % where, T("1,000 more pigs without building anything"), unit_cost("farmers"), try.call(i, "farmers", 1) * 0.85)
		if plot >= 0 and units_of(si, "mill").is_empty() and q.tower + q.barns >= 5: add.call("unit", [si.id, "mill"], T("A feed mill in %s") % where, T("12% cheaper feed for every pig on this site"), unit_cost("mill"), try.call(i, "mill", true))
		if plot >= 0 and units_of(si, "abattoir").is_empty() and q.tower + q.barns + q.farmers >= 6: add.call("unit", [si.id, "abattoir"], T("A meat plant in %s") % where, T("Meat brings more than live pigs, and can go to any region"), unit_cost("abattoir"), try.call(i, "abattoir", true))
		if fat >= 3 and mums * D.CO.litters < fat * 105.0 * 0.85:
			var u = si.units.filter(func(k): return k.kind in ["tower", "barns"] and k.floors.any(func(f): return f.use == "fat" and f.st in ["fill", "wash"] and not f.known and f.asf <= 0.0))
			if u:
				var key: String = u[0].kind
				q[key] -= 1; var gain: float = try.call(i, "mums", 1); q[key] += 1; add.call("mums", [si.id, u[0].id], T("A floor of mothers in %s") % where, T("Your own piglets cost half as much as bought ones, and bring in less illness"), D.CO.sows, gain)
	if c.sites.size() < sites_most():
		var top := {}
		for r in D.REGION_ORDER:
			if site_in(r): continue
			var probe := {"id": -1, "reg": r, "units": [], "mgr": {}, "crew": 0.0, "mood": 0.65, "skill": 0.45, "breed": best_breed(r), "seen": s.t, "odd": []}; sh.sites.append({"id": -1, "si": probe, "reg": r, "tower": 6, "barns": 0, "farmers": 0, "mums": 0, "mill": false, "abattoir": false}); var n: float = co_sums(sh).net - now; sh.sites.pop_back()
			if top.is_empty() or n > top.n: top = {"r": r, "n": n}
		if top: add.call("region", top.r, T("A site in %s") % D.REGIONS[top.r].name, T("New buyers who are not full yet"), land_cost(top.r), top.n * 0.055)
	elif c.hq < D.HQ.size() and c.sites.all(func(si): return free_plot(si) < 0 and units_of(si, "tower").all(func(u): return u.floors.size() >= 4)): add.call("hq", null, T("A bigger head office"), T("Room to look after %d sites") % D.HQ[c.hq].sites, D.HQ[c.hq].cost, maxf(now * 0.35, D.HQ[c.hq].cost / 9.0))
	for k in D.DEPT_ORDER:
		var n := dept(k); if n >= D.DEPT_COST.size() or n >= c.hq or fat < [2, 9, 24][n]: continue
		if k == "tech" and not s.tech.has(D.DEPT_TECH[s.mode][n]): continue
		c.dept[k] += 1; var gain: float = co_sums(sh).net - now; c.dept[k] -= 1; if k == "vet": gain += fat * (560.0 - 170.0 * n)
		elif k == "train": gain += fat * (320.0 - 90.0 * n)
		add.call("dept", k, (T("Set up %s") if n == 0 else T("Enlarge %s")) % (low(D.DEPTS[k].name) if k != "tech" else D.DEPTS[k].name), D.DEPTS[k].steps[n], D.DEPT_COST[n], gain)
	if c.fever.get("known", false): out = out.filter(func(q): return not (q.arg is Array and q.arg[0] == c.fever.site))
	out.sort_custom(func(a, b): return a.rank < b.rank); return out
func best_breed(reg: String) -> String:
	var top := ""; var best := -1.0e9; var probe := {"id": -1, "reg": reg, "units": [], "mgr": {}, "crew": 0.0, "mood": 0.65, "skill": 0.45, "breed": "", "odd": [], "seen": s.t}
	for b in co_breeds():
		probe.breed = b; var n: float = (reg_price(reg, _loads.get(reg, 0.0)) * D.CO.to * (1.0 + (co_breed(b).meat - 1.0) * 0.5) - _add_up(pig_costs(probe, "tower", 0.0, false))) / cycle_secs(probe, "tower", 1.0) - 0.03 / co_breed(b).hardy; if n > best: best = n; top = b
	return top
func do_option(q: Dictionary) -> String:
	match q.kind:
		"chief":
			var top := -1
			for i in s.co.people.size(): if top < 0 or s.co.people[i].skill > s.co.people[top].skill: top = i
			return hire_chief(q.arg, top) if top >= 0 else T("Nobody is looking for work right now")
		"floor": return add_storey(q.arg[0], q.arg[1])
		"unit": return add_unit(q.arg[0], q.arg[1])
		"mums":
			var u = unit(site(q.arg[0]), q.arg[1])
			for i in u.floors.size(): if u.floors[i].use == "fat" and u.floors[i].st in ["fill", "wash"]: return set_use(q.arg[0], q.arg[1], i, "mums")
			return T("No floor is empty right now")
		"region":
			var why := open_region(q.arg)
			if why == "": s.co.sites[-1].breed = best_breed(q.arg)
			return why
		"hq": return grow_hq()
		"dept": return grow_dept(q.arg)
	return T("Nothing to do")

# ---------------------------------------------------------------- autopilot
## Enough to pay everybody until the next few groups are sold.
func co_reserve() -> float:
	var waits := []
	for si in s.co.sites: for u in si.units: for f in u.floors: if f.use == "fat" and not si.lock: waits.append(maxf(0.0, group_to(si, f) - f.kg) / (D.CO.to - D.CO.from) * grow_secs(si, u.kind) / 60.0 + (0.5 if f.st in ["fill", "wash"] else 0.0))
	waits.sort(); var next: float = waits[mini(1, waits.size() - 1)] if waits else 9.0
	return maxf(reserve(), 0.0) + (maxf(_payroll(), _sums.get("wages", 0.0)) + s.co.loan * D.CO_LOAN.rate + 1500.0) * (minf(next, 9.0) + 1.0) + s.co.sites.reduce(func(n, si): return n + maxf(0.0, crew_wanted(si) - si.crew + si.units.reduce(func(k, u): return k + (D.UNITS[u.kind].staff if u.build else 0), 0)), 0.0) * D.CO.hire
func _auto_company() -> void:
	var c: Dictionary = s.co
	if not c.own:
		var goal: float = 0.0 if s.grade >= 3 else goals()[s.grade].get("money", 0)       # before the third goal, only with money that goal does not need
		if why_not_company() == "" and s.money > goal + D.HQ[0].cost + unit_cost("farmers") + reserve() * 1.5 and (goal > 0.0 or not saving()): if found_company() == "": _say("auto", {"text": T("Founded %s") % c.name})
		return
	var e: Dictionary = c.fever
	if e.get("known", false):
		if s.t - e.tested > 24.0 and s.money > test_co_cost(e.site) * 1.5: test_co(e.site)
		if site(e.site).units.any(func(u): return u.floors.any(func(f): return f.known)): clear_co(e.site)
	for si in c.sites:
		if dept("vet") == 0 and treat_cost(si) > 0.0: treat_site(si.id)
		if si.found: _auto_odd(si)
		if si.odd and s.t - si.seen > 260.0: si.odd.pop_front(); si.found = []; _co_out(D.ODD_COST); si.seen = s.t - 120.0       # the site manager gets round to it in the end
		if si.mgr.is_empty() and si.units and c.people: do_option({"kind": "chief", "arg": si.id})
	if c.ahead.is_empty() and s.market.price > D.MARKET.base * 1.14 and not sale_advice().get("sell", true) == false: sell_ahead(1.0)
	if c.loan > 0.0 and s.money > co_reserve() + c.loan + 400000.0: co_repay(c.loan)
	if s.money < 0.0 and co_loan_max() - c.loan > 5000.0: co_borrow(-s.money + co_reserve() * 0.5)
	if co_saving(): return
	var keep := co_reserve(); var list := co_options(); if list.is_empty() or list[0].mins > 40.0: return
	var q: Dictionary = list[0]
	# Something almost as good that is affordable now beats waiting for the very best.
	var first: bool = q.rank < q.mins      # the first tall building is worth a loan
	if q.cost + keep > s.money and not first:
		for o in list.slice(1, 6): if o.cost + keep <= s.money and o.mins < q.mins * 1.5 and o.mins < 30.0: q = o; break
	if q.cost + keep > s.money:
		var short: float = q.cost + keep - s.money; if q.mins < 22.0 and short < co_loan_max() - c.loan and c.loan + short < maxf(100000.0, co_profit() * 12.0): co_borrow(maxf(short, 20000.0))
		else: return
	if do_option(q) == "": _say("auto", {"text": T("Company: ") + (q.text if q.text.begins_with("AI") else low(q.text.left(1)) + q.text.substr(1))}); _best_t = 0.0
## Holds the money when only money is missing for the goal, and the company can make the rest within a few minutes.
func _auto_odd(si) -> void: if s.money > 20000.0: fix_odd(si.id)
func co_saving() -> bool:
	if saving(): return true
	var parts := goal_parts(); if parts.is_empty() or parts[0][0] != "money" or parts.slice(1).any(func(q): return q[1] < 1.0): return false
	return parts[0][2] - s.money < maxf(0.0, co_profit()) * 5.0
func goal_parts() -> Array: return []
func sale_advice() -> Dictionary: return {}
func main_breed() -> String: return s.breed
func _tick_business(_dt: float) -> void: pass

# ---------------------------------------------------------------- away
func catch_up(seconds: float) -> Dictionary:
	var c: Dictionary = s.co; var ready_ := 0
	if c.own:
		for si in c.sites:
			for u in si.units:
				if u.build: u.build.left = maxf(0.1, u.build.left - seconds)
				for f in u.floors:
					f.ill = {}
					if f.use == "mums":
						f.t += seconds
						if f.st == "fill": f.n = minf(D.CO_FLOOR, D.CO_FLOOR * f.t / (D.CO.fill * 3.0))
						continue
					if f.asf > 0.0 or si.lock: continue
					var left := seconds
					if f.st == "wash":
						left -= maxf(0.0, (D.CO.wash_sick if f.get("sick", false) else D.CO.wash) - f.t)
						if left > 0.0: f.st = "fill"; f.t = 0.0; f.n = 0.0; f.kg = D.CO.from; f.erase("sick"); _group_new(si, u, f)
						else: f.t += seconds
					if f.st == "fill" and left > 0.0: f.n = D.CO_FLOOR * group_room(si, f); f.st = "grow"; f.t = 0.0; left -= D.CO.fill; _group_in(si, u, f)
					if f.st == "grow" and left > 0.0: var had: float = f.kg; f.kg = maxf(had, minf(group_to(si, f), had + (D.CO.to - D.CO.from) / grow_secs(si, u.kind) * group_plan_pace(si, f) * left)); _group_ate(si, f, f.kg - had, 0.0)
					if f.kg >= group_to(si, f): ready_ += 1
			si.seen = maxf(si.seen, s.t - 200.0)
	var was: float = s.t; var out := super(seconds)
	if c.own:
		out.floors = ready_
		for si in c.sites: si.seen += s.t - was
		if c.ahead: c.ahead.until += s.t - was
		c.since += s.t - was if s.t - c.since < D.CO_ASF.wait else 0.0; _best_t = 0.0
	return out
