extends "res://scripts/rivals.gd"
## The business side: contracts, technology, better barns, the manager who runs things for you, the books, and the farm plan.

var _auto_t := 0.0
var _places := {}                # kind and size -> last good building spot, so the Plan menu stays quick

func _tick_business(dt: float) -> void:
	s.offer_t -= dt
	if s.offer_t <= 0.0: _new_offers()
	for d in s.deals.duplicate():
		if s.day > d.due: _end_deal(d)
	if s.research:
		s.research.left -= dt
		if s.research.left <= 0.0:
			var id: String = s.research.id; s.research = {}; s.tech[id] = true; _say("tech", {"id": id, "name": D.TECH[id].name})
	s.books_t -= dt
	if s.books_t <= 0.0:
		s.books_t = 60.0; s.books.past.append({"in": s.books["in"].duplicate(), "out": s.books.out.duplicate()})
		if s.books.past.size() > 6: s.books.past.pop_front()
		s.kpi.past.append({"cost": running_cost(), "kg": s.kpi.kg}); if s.kpi.past.size() > 8: s.kpi.past.pop_front()
	var waiting := 0
	for n in _needs: if n.job and not n.early and n.kind != "op" and not claimed.has(n.key): waiting += 1
	s.backlog = lerpf(s.backlog, waiting, minf(1.0, dt / 40.0))
	_bank(dt); _tick_plant(dt); _tick_company(dt); _tick_rivals(dt)
	_auto_t -= dt
	if _auto_t <= 0.0: _auto_t = 2.0; _autopilot()
	if s.grade < goals().size() and goal_parts().all(func(q): return q[1] >= 1.0):
		var g = goals()[s.grade]; s.grade += 1; s.won = true; if g.gift: _bonus(g.gift)
		_say("won", {"goal": g})
func worth() -> float: return s.money
## What the current goal asks for, and how far along each part is.
func goal_parts() -> Array:
	if s.grade >= goals().size(): return []
	var g = goals()[s.grade]; var out := [["worth", worth() / g.worth, g.worth], ["sold", s.stats.sold / float(g.sold), g.sold], ["rep", s.rep / g.rep, g.rep]] if g.has("worth") else []
	if g.has("floors"): out.append(["floors", tall_floors() / float(g.floors), g.floors])
	if g.has("staff"): out.append(["staff", employees() / float(g.staff), g.staff])
	if g.has("regions"): out.append(["regions", s.co.sites.size() / float(g.regions), g.regions])
	if g.has("rank"): out.append(["rank", my_pigs() / float(top_rival()) if my_place() > g.rank else 1.0, g.rank])
	if g.has("abroad"): out.append(["abroad", s.co.abroad.size() / float(g.abroad), g.abroad])
	if g.has("cosold"): out.append(["cosold", s.co.n.sold / float(g.cosold), g.cosold])
	if g.get("tech", 0): out.append(["tech", s.tech.size() / float(g.tech), g.tech])
	if g.get("deals", 0): out.append(["deals", s.deals_done / float(g.deals), g.deals])
	if g.has("line"): out.append(["line", s.plant.n.own / float(g.line), g.line])
	if g.has("fame"): out.append(["fame", s.plant.fame / g.fame, g.fame])
	return out

# ---------------------------------------------------------------- contracts
func _new_offers() -> void:
	s.offer_t = 110.0; s.offers = []
	var places := 0
	for r in growers(): places += capacity(r)
	if places == 0: return
	var pool := D.BUYERS.keys().filter(func(k): return D.BUYERS[k].grade <= s.grade and D.BUYERS[k].rep <= s.rep)
	pool = pool.filter(func(k): return D.BUYERS[k].get("mark", "") in ["", s.care.mark] and not D.BUYERS[k].has("permit"))
	# Skip buyers who want breeds you do not keep, most of the time.
	pool = pool.filter(func(k): return D.BUYERS[k].breeds.is_empty() or rng.randf() < 0.2 or s.pigs.any(func(p): return _suits(p, D.BUYERS[k].breeds)))
	var dear := _dear()
	for i in 3:
		if pool.is_empty(): break
		s.offers.append(_offer(pool.pop_at(rng.randi() % pool.size()), places, dear))
	_contest(); _say("offers", {})
func _offer(k: String, places: int, dear: float) -> Dictionary:
	var b = D.BUYERS[k]; var want := clampi(roundi(places * rng.randf_range(b.share[0], b.share[1])), 3, 80)
	return {"id": _id(), "buyer": k, "want": want, "got": 0, "price": snappedf(D.MARKET.base * rng.randf_range(b.rate[0], b.rate[1]) * dear, 0.05), "days": roundf(rng.randf_range(b.days[0], b.days[1])), "due": 0.0}
## Buyers know what a rare breed is worth. They look at the pigs you keep, so a cross counts for half.
func _dear() -> float:
	var worth := func(b: String) -> float: return D.BREEDS[b].meat if D.BREEDS[b].get("dear", false) else 1.0
	var herd: Array = s.pigs.filter(func(p): return p.kind == "pig" and not p.has("guest"))
	return herd.reduce(func(n, p): return n + (worth.call(p.breed) + worth.call(p.breed2)) * 0.5, 0.0) / herd.size() if herd else worth.call(main_breed())
static func _suits(p, breeds: Array) -> bool: return breeds.is_empty() or breeds.any(func(b): return share(p, b) >= 0.5)
func sign_deal(i: int) -> String:
	if i < 0 or i >= s.offers.size(): return T("That offer has gone")
	if s.deals.size() >= D.MAX_DEALS: return T("You can handle %d contracts at a time") % D.MAX_DEALS
	var d = s.offers[i]; s.offers.remove_at(i); d.due = s.day + d.days; s.deals.append(d); _done("deal"); _say("deal_signed", {"name": D.BUYERS[d.buyer].name}); return ""
func deal_fine(d) -> int: return int((d.want - d.got) * d.price * 110.0 * main_size() * D.BUYERS[d.buyer].fine)
## Pigs still to be sent, not counting the ones already walking to the lorry.
func deal_left(d) -> int: return d.want - d.got - s.pigs.filter(func(p): return p.sale and p.get("deal", 0) == d.id).size()
func deal_ok(p, d) -> bool:
	var b = D.BUYERS[d.buyer]
	return ready(p) and sound(p) and not p.sale and weight(p) >= b.kg and _suits(p, b.breeds) and p.mood >= b.mood
func deal_pigs(d) -> Array:
	var list: Array = s.pigs.filter(func(p): return deal_ok(p, d)); list.sort_custom(func(a, b): return weight(a) > weight(b)); return list.slice(0, deal_left(d))
func deliver(id: int) -> String:
	for d in s.deals:
		if d.id == id:
			var list := deal_pigs(d)
			return sell(list.map(func(p): return p.id), d) if list else T("No pigs are ready for this contract yet")
	return T("That contract has ended")
## How many matching pigs should be ready before the time runs out.
func deal_forecast(d) -> int:
	var secs: float = (d.due - s.day if d.due > 0.0 else d.days) * D.DAY * 0.92 - 40.0; var b = D.BUYERS[d.buyer]; var n := 0
	for p in s.pigs:
		if p.kind != "pig" or p.sale or p.case or tainted(p) or not _suits(p, b.breeds) or p.mood < b.mood - 0.05: continue
		var need: float = D.PRIME - 65.0 * 20.0 / 55.0 - p.age + (6.0 if b.kg > D.READY_KG else 0.0)
		var rate: float = growth_rate(p, room(p.room)) if not p.mum else p.growth
		if need <= 0.0 or (rate > 0.05 and need * D.DAY / rate < secs): n += 1
	# Pigs already promised to a contract that ends sooner are taken.
	for o in s.deals: if o.id != d.id and (d.due <= 0.0 or o.due < d.due) and (D.BUYERS[o.buyer].breeds.is_empty() or b.breeds == D.BUYERS[o.buyer].breeds or b.breeds.is_empty()): n -= deal_left(o)
	return maxi(0, n)
func _delivered(p) -> void:
	for d in s.deals:
		if d.id == p.deal:
			d.got += 1
			if d.got >= d.want: _end_deal(d)
			return
func _end_deal(d) -> void:
	s.deals.erase(d); var who: String = D.BUYERS[d.buyer].name
	# One pig short is close enough.
	if d.got >= d.want * 0.9: s.deals_done += 1; _rep(5.0); _say("deal_done", {"name": who}); return
	var fine := deal_fine(d); s.deals_lost += 1
	if fine: _pay(fine, "fines"); _rep(-4.0)
	_say("deal_missed", {"name": who, "fine": fine, "got": d.got, "want": d.want})

# ---------------------------------------------------------------- when to sell
func expected_price(secs: float) -> float:
	var d := secs / D.DAY; var m = s.market
	return clampf(D.MARKET.base * (1.0 - D.MARKET.swing * cos((m.phase + d / m.len) * TAU)) * festival_pull(fmod(s.day + d, D.YEAR)) * _scarce(secs), D.MARKET.low, D.MARKET.high)
## Looks five minutes ahead, which is about how long a ready pig can wait before it gets too heavy.
func sale_advice() -> Dictionary:
	var now := expected_price(0.0); var top := now; var at := 0.0
	for i in range(1, 11): var x := expected_price(i * 30.0); if x > top: top = x; at = i * 30.0
	var gain := (top - now) * 115.0
	return {"sell": gain < 14.0, "wait": at, "gain": gain, "price": top}

# ---------------------------------------------------------------- technology and better barns
## What has to be researched first. A modern farm does not need the village pens' robots for biogas.
func missing(id: String) -> Array: return D.TECH[id].needs.filter(func(n): return not s.tech.has(n) and not (s.mode == "modern" and n in D.TECH_VILLAGE))
func why_not_research(id: String) -> String:
	if s.tech.has(id): return T("You already have this")
	if rooms_of("office").is_empty(): return T("Build a farm office first")
	if D.TECH[id].has("plant") and not s.plant.open: return T("Open your meat factory first")
	if s.research: return T("%s is still being worked on") % D.TECH[s.research.id].name
	for n in missing(id): return T("Needs %s first") % low(D.TECH[n].name)
	return T("Not enough money") if s.money < D.TECH[id].cost else ""
func research(id: String) -> String:
	var why := why_not_research(id)
	if why: return why
	_pay(D.TECH[id].cost, "technology"); s.research = {"id": id, "left": D.TECH[id].mins * 60.0 * (0.75 if rooms_of("office").any(func(r): return r.level > 1) else 1.0)}; if id in D.AI: _done("ai")
	return ""
func next_level(r) -> Dictionary:
	var list: Array = D.LEVELS.get(r.kind, []); return list[r.level - 1] if r.level - 1 < list.size() else {}
func upgrade_cost(r) -> int: var n := next_level(r); return n.base + n.tile * r.w * r.h
func why_not_upgrade(r) -> String:
	var n := next_level(r)
	if n.is_empty(): return T("This is the top level")
	if n.tech and not s.tech.has(n.tech): return T("Research %s first") % low(D.TECH[n.tech].name)
	return T("Not enough money") if s.money < upgrade_cost(r) else ""
func upgrade(id: int) -> String:
	var r = room(id); var why := why_not_upgrade(r) if r else T("Already gone")
	if why: return why
	_pay(upgrade_cost(r), "building"); r.level += 1; r.items = r.items.filter(func(i): return i.kind == "latch" or not _built_in(r, i.kind)); _say("upgraded", {"room": id, "name": room_name(r)}); return ""
func _built_in(r, kind: String) -> bool: var bare = {"kind": r.kind, "level": r.level, "items": []}; return gear(bare, kind)

# ---------------------------------------------------------------- heat and cold: always something you can do
## The gear that would make a pen comfortable, cheapest first. Climate control is the last step.
func climate_fix(r) -> Array:
	if r.kind in D.BARN: return []
	var worst := 0.0
	for p in adults_in(r.id): var x := strain(p, r); worst = x if absf(x) > absf(worst) else worst
	if absf(worst) <= 1.5: return []
	var out := []; var left := absf(worst)
	for k in (["fan", "shower"] if worst > 0.0 else ["stove", "straw"]):
		if left > 1.5 and not has_item(r, k): out.append(k); left -= {"fan": 8.0, "shower": 6.0, "stove": 10.0, "straw": 4.0}[k]
	if left > 1.5 and s.tech.has("climate"): return ["climate"]
	return out
func climate_bill() -> Dictionary:
	var pens := 0; var cost := 0; var jobs := []
	for r in s.rooms:
		if not r.kind in ["grow", "mother", "boar"]: continue
		var list := climate_fix(r)
		if list: pens += 1
		for k in list: cost += D.ITEMS[k].cost; jobs.append([r.id, k])
	return {"pens": pens, "cost": cost, "jobs": jobs}
func fix_climate() -> String:
	var bill := climate_bill()
	if bill.jobs.is_empty(): return T("Every pen has all the gear there is. Research climate control for the full answer")
	var why := ""
	for j in bill.jobs: why = fit(j[1], j[0]); if why.begins_with(T("Not enough")): break
	return why

# ---------------------------------------------------------------- the manager: jobs that run themselves
func why_not_auto(key: String, value) -> String:
	if rooms_of("office").is_empty() and ((key == "sell" and str(value) == "good") or (key in ["stock", "sign"] and value)): return T("Build a farm office first. A manager needs a desk")
	if key == "vacc" and D.VACCINES.has(value) and D.VACCINES[value].vet and rooms_of("vet").is_empty(): return T("Build a vet room first")
	return ""
func set_auto(key: String, value) -> String:
	var why := why_not_auto(key, value)
	if why: return why
	s.auto[key] = value; _auto_t = 0.0; return ""
## One switch for the whole farm. What needs an office joins in as soon as there is one.
func run_all(on: bool) -> void:
	for k in ["me", "feed", "meds", "wean", "climate", "deliver"]: s.auto[k] = true
	s.auto.all = on; s.auto.plan = on; s.auto.hire = on; s.auto.guard = on; s.auto.care = on; s.auto.vet = on; s.auto.plant = on; s.auto.company = on; s.auto.rivals = on
	if on and gift({"breed": main_breed(), "breed2": main_breed()}, "rough") >= 1.0: s.supplier = "scraps"      # a breed that thrives on cheap feed gets it
	if on: s.vet.merge({"iron": true, "pain": true, "cure": "right", "heat": "late", "start": true}, true)
	s.auto.merge({"sell": "ready", "mate": "best", "vacc": "basic"} if on else {"sell": "off", "mate": "off", "vacc": "off", "stock": false, "sign": false}, true); _auto_t = 0.0
func _manager() -> bool: return not rooms_of("office").is_empty()
func _autopilot() -> void:
	var a = s.auto
	if a.all and _manager(): a.sell = "good"; a.stock = true; a.sign = true
	if a.hire and s.applicants and s.staff.size() < 12 and s.money > reserve() + 100.0 and team_advice()[1] == "hire" and _hire_best() == "": s.backlog = 0.0
	if a.sign and _manager():
		for i in range(s.offers.size() - 1, -1, -1):
			var o = s.offers[i]
			if _deal_better(o) and deal_forecast(o) * (0.95 if modern() else 1.0) >= o.want and sign_deal(i) == "": _say("auto", {"text": T("Your manager signed a contract with %s") % D.BUYERS[o.buyer].name})
	_auto_cash()
	if a.feed: _auto_feed()
	if a.meds and s.meds < maxi(3, s.pigs.size() / 12) and s.money > med_price() * 4: buy_meds(4)
	if s.cut and (a.all or a.guard) and s.money > D.CUT.rent + 400.0: if rent_power() == "": _say("auto", {"text": T("Rented a generator until the power came back")})
	if a.diet and _on("pilot"): _auto_diet()
	if a.wean:
		for p in s.pigs.filter(func(q): return q.kind == "sow" and q.st == "nurse" and q.st_t >= D.WEAN and not _barns.has(q.room)):
			if rooms_of("grow").any(func(r): return space(r) >= 1): wean(p.id)
			else: _tip("full")
	if a.climate:
		var bill := climate_bill()
		if bill.jobs and s.money > 250.0 + D.ITEMS[bill.jobs[0][1]].cost: var j = bill.jobs[0]; if fit(j[1], j[0]) == "": _say("auto", {"text": T("Fitted a %s in the %s") % [D.ITEMS[j[1]].name.to_lower(), room_name(room(j[0])).to_lower()]})
	if a.deliver: _auto_deliver()
	if a.guard: _auto_guard()
	if a.care: _auto_care()
	if a.vet: _auto_vet()
	if a.plant: _auto_plant()
	if a.company: _auto_company()
	if a.rivals: _auto_rivals()
	if a.plan and s.t > 5.0 and not (a.all and (saving() or _gap())):
		var list := plan_steps()
		for i in list.size():
			if list[i].done or (list[i].kind == "plant" and not plant_worth_it()): continue
			if s.money > list[i].cost + (60.0 if i < (3 if s.mode == "village" else 2) else reserve()) and do_step(i) == "": _say("auto", {"text": T("Farm plan: ") + list[i].text}); break
			if list[i].kind != "tech" or not s.research: break
	if a.sell != "off": _auto_sell(a.sell)
	if a.vet and a.mate != "off": _auto_embryo()
	if a.mate != "off":
		for r in rooms_of("breed"):
			if not mate_time(r): continue
			var first = ready_sows(r.id)[0]; var f: String = best_father(first.breed) if a.mate == "best" else a.mate
			var own: Array = s.pigs.filter(func(b): return b.kind == "boar" and b.breed == f and not b.away and s.t >= b.rest_t and not ready_sows(r.id).any(func(q): return related(q, b)))
			mate_group(r.id, {"own": own[0].id} if own else {"breed": f, "star": false}, false)
		for p in s.pigs.filter(func(q): return q.kind == "sow" and q.st == "ready" and q.order.is_empty() and q.ill == "" and not _barns.has(q.room)):
			var f: String = best_father(p.breed) if a.mate == "best" else a.mate
			var own: Array = s.pigs.filter(func(b): return b.kind == "boar" and b.breed == f and not b.away and s.t >= b.rest_t and not related(p, b))
			order_mate(p.id, {"own": own[0].id} if own else {"breed": f, "star": false}, false)
	if a.vacc != "off":
		for r in rooms_of("grow") + rooms_of("mother") + rooms_of("breed") + rooms_of("nursery") + rooms_of("finish"):
			var n := to_vaccinate(r.id, a.vacc).size()
			if n and (n >= 4 or r.kind in D.MUMS) and s.money > 600.0 + n * jab_cost(a.vacc): order_vaccine(r.id, a.vacc, false)
	if a.stock and _manager() and not rooms_of("finish").is_empty(): _auto_group()
	if a.stock and _manager() and not rooms_of("grow").is_empty():
		# Leave room for the litters that move out within the next few minutes.
		var free := 0; var best = null
		for r in rooms_of("grow"): free += space(r); if best == null or space(r) > space(best): best = r
		for p in s.pigs: if p.kind == "sow" and (p.st in ["farrow", "nurse"] or (p.st == "preg" and p.st_t > D.GESTATION - 25.0)): free -= maxi(p.total if p.st == "farrow" else 0, litter(p).size()) if p.st != "preg" else 10
		var pens := rooms_of("quarantine"); var beds: int = space(pens[0]) if pens else (0 if s.care.shut else 8)
		var n: int = mini(mini(8, beds), mini(free, space(best))) if best else 0; var cost := n * stock_cost(main_breed(), D.PRICE_YOUNG)
		if n >= 4 and s.money > reserve() + cost and buy_pigs(main_breed(), false, n, best.id) == "": _say("auto", {"text": T("Your manager bought %d young pigs") % n})
## True when hardly any pigs are growing and a clean barn stands empty: fill that before building more.
func _gap() -> bool:
	if s.mode != "modern" or not s.done.has("group") or s.grade > 1: return false
	var kids := 0; for p in s.pigs: if p.kind == "pig": kids += 1
	return kids < 45 and rooms_of("finish").any(func(r): return not _booked(r)) and s.pigs.filter(func(p): return p.kind == "sow").size() >= D.LINES[main_breed()].crates
## Fills a finishing barn that would stand empty for a while: clean, and no group of your own on the way.
func _auto_group() -> void:
	if s.pigs.any(func(p): return p.away) or s.grade > 1: return
	var coming := 0; for r in rooms_of("nursery"): if count_in(r.id): coming += 1
	for r in rooms_of("farrow"): var q := due(r); if q.get("act", "") == "wean" and q.left < 120.0: coming += 1
	for r in rooms_of("finish"):
		if _booked(r) or not clean(r): continue
		coming -= 1
		if coming >= 0: continue
		var b := main_breed(); var n := group_size(r, b); var cost := n * stock_cost(b, D.PRICE_YOUNG)
		if s.money > reserve() + cost and buy_group(b, r.id) == "": _say("auto", {"text": T("Your manager filled a barn with %d young pigs") % n}); return
## The AI manager weighs the price of pork against the price of feed, barn by barn.
func _auto_diet() -> void:
	var fast: bool = s.market.price * 0.102 > sack_price() * 0.0152; var wait: bool = not sale_advice().sell
	for r in rooms_of("nursery") + rooms_of("finish"):
		var here: Array = _by.get(r.id, []); if here.is_empty(): continue
		var old: bool = r.kind == "finish" and _mean_age(here) > 172.0
		r.diet = "hold" if old and wait and not _wait_for.has("finish") else "fast" if fast else "normal"
## Shuts the gate once per outbreak, so you can still open it yourself. Buys the baths and the wash early when there is money to spare.
func _auto_guard() -> void:
	var g := fever(); var spare: float = s.money - (120.0 if g else reserve() + 1100.0)
	if g and not g.get("did", false) and (g.stage == "area" or g.t < 15.0):
		g.did = true; if s.hyg.rule != "every" and not _in.is_empty(): set_showers("every"); _say("auto", {"text": T("Everybody showers at every barn until the fever is over")})
		if not s.care.shut: shut_gate(true)
	if not g and (saving() or s.mode == "modern"): return     # a modern farm follows its plan, and protects itself there
	for k in ["wheel", "boots", "fence"] + (["lock", "power"] if not _barns.is_empty() else []):
		if not has_guard(k) and spare > D.GUARD[k].cost: if buy_guard(k) == "": _say("auto", {"text": T("Bought: %s") % D.GUARD[k].name.to_lower()}); return
	# A case in a pen: test the others. When a third of them have it, clear the pen.
	for r in s.rooms:
		var here := adults_in(r.id); var bad: int = here.filter(func(p): return p.ill == "asf").size()
		if bad == 0: continue
		if here.size() >= 4 and bad * (3 if here.size() < 30 else 12) >= here.size(): if clear_pen(r.id) == "": _say("auto", {"text": T("Cleared a pen to stop African swine fever")}); return
		if s.t > r.get("tested", -99.0) + 22.0 and s.money > test_cost(r.id) + 60.0 and test_pen(r.id) == "": return
	if (g or s.grade > 0) and rooms_of("quarantine").is_empty() and s.money > reserve() + 900.0 and auto_build("quarantine", Vector2i(3, 3)) == "": _say("auto", {"text": T("Built a quarantine pen")})
## Answers the neighbours, and puts right what the inspector would notice.
func _auto_care() -> void:
	var c: Dictionary = s.care
	if c.ask and c.ask.left < D.ASK_TIME - 12.0:
		var how := "hedge" if not has_guard("hedge") and s.money > reserve() + D.GUARD.hedge.cost else "ham" if s.money > ham_cost() + 200.0 else "clean"
		if answer(how) == "": _say("auto", {"text": T("%s was angry about the smell. %s") % [T("A neighbour"), {"hedge": T("We planted a hedge"), "ham": T("A ham settled it"), "clean": T("Your team is cleaning up")}[how]]})
	if saving(): return
	var soon: bool = c.visit_t < D.VISIT_WARN; if not soon and (care_now().score >= D.MARKS.B.from + 0.02 or s.money < reserve() + 500.0): return
	if soon and s.backlog < 0.8 and not c.get("swept", false): c.swept = true; tidy_all()
	elif not soon: c.swept = false
	for f in faults():
		if not f.part in ["joy", "comfort", "space"]: continue
		if s.money > fault_cost(f) + 260.0 and fix_fault(f) == "": return

## Operations and difficult births. What pays for itself is done, and nobody is left to suffer.
func _auto_vet() -> void:
	if s.vet.dealer and not s.vet.dealer.over and s.vet.dealer.left < D.DEALER.stay - 14.0: dealer("report"); _say("auto", {"text": T("Your team reported the man with the powder")})
	var kit: int = D.PAIN.cost if s.vet.pain else 0
	for p in s.pigs.duplicate():
		if p.op or p.away or p.sale: continue
		if p.stuck and p.stuck.hands > 0 and not p.stuck.again and p.todo.is_empty():
			if p.stuck.why == "tired" and p.stuck.oxy < 2: give(p.id, "oxy", false)
			elif s.money < op_cost("csec") + 60.0 or order_op(p.id, "csec") != "": p.stuck.again = true
		elif p.case == "prolapse" and p.mum == 0:
			# Worth an operation when the surgeon is here anyway. One visit for one half-grown pig costs more than the pig.
			if surgeon_here() and order_op(p.id, "prolapse") == "": continue
			if p.case_t > 5.0 and sell([p.id]) != "" and p.case_t > 45.0: let_go(p.id)
	var list := hernias(); if list.is_empty(): return
	var gain := 0.0; for p in list: gain += 115.0 * s.market.price * p.meat * (1.0 - D.CASES.hernia.price) * 0.92 - D.OPS.hernia.kit - kit
	if surgeon_here() and s.money > 200.0: order_op(list[0].id, "hernia")
	elif gain > D.CALLOUT * 1.15 and s.money > reserve() + hernia_bill(): if fix_hernias() == "": _say("auto", {"text": T("Called the district surgeon for %d hernia%s") % [list.size(), "" if list.size() == 1 else T("s")]})
## Top mothers give embryos, ordinary ones carry them.
func _auto_embryo() -> void:
	if not s.tech.has("embryo") or theatre() == null: return
	var open: Array = s.pigs.filter(func(p): return p.kind == "sow" and p.st == "ready" and p.order.is_empty() and p.ill == "" and not p.away and (not _barns.has(p.room) or mate_time(room(p.room)))); if open.is_empty(): return
	open.sort_custom(func(a, b): return a.growth + a.meat + a.litter > b.growth + b.meat + b.litter)
	if s.vet.stock: implant(open[-1].id, s.vet.stock[0].id, false)
	elif open.size() > 1 and has_surgeon() and s.money > reserve() + 1200.0 and not s.pigs.any(func(p): return not p.donor.is_empty()): flush(open[0].id, best_father(open[0].breed), true, false)

# ---------------------------------------------------------------- one click for everything the inspector would write down
func _toy(r) -> String: return "straw" if r.kind == "mother" or (has_item(r, "ball") and not r.kind in D.BARN) else "ball"
func fault_cost(f) -> int:
	var r = room(f.room); if r == null: return 0
	if f.part == "joy": return D.ITEMS[_toy(r)].cost
	return climate_fix(r).reduce(func(n, k): return n + D.ITEMS[k].cost, 0) if f.part == "comfort" else 0
func fault_word(f) -> String:
	match f.part:
		"space": return T("Give more space")
		"clean": return T("Clean it")
		"health": return T("Look after them")
		"joy": return T("%s, $%d") % [D.ITEMS[_toy(room(f.room))].name, fault_cost(f)]
	return T("Fix it, $%d") % fault_cost(f) if fault_cost(f) else T("Climate control")
func fix_fault(f) -> String:
	var r = room(f.room); if r == null: return T("Already gone")
	match f.part:
		"space": set_stock(r.id, "normal"); return ""
		"joy": return fit(_toy(r), r.id)
		"comfort":
			var list := climate_fix(r); var why := "" if list else T("This pen has all the gear there is. Climate control is the full answer")
			for k in list: why = fit(k, r.id); if why: break
			return why
	r.tidy = s.t + 60.0; return ""
func fix_faults() -> String:
	var why := ""
	for f in faults(): var no := fix_fault(f); if no: why = no; if no.begins_with(T("Not enough")): break
	return why
func faults_bill() -> int: return faults().reduce(func(n, f): return n + fault_cost(f), 0)

## Money worth keeping back: feed and wages until the next pigs are ready to sell.
## Does this pig eat feed that you pay for? Piglets drink milk.
func _i_feed(p) -> bool: return not p.mum
func mouths() -> int: return s.pigs.reduce(func(n, p): return n + (1 if _i_feed(p) else 0), 0)
func burn() -> float:   # dollars a minute
	var many := mouths()
	return (many * 0.38 if _barns.is_empty() else appetite()) * sack_price() + power_cost() + plant_burn() + s.staff.reduce(func(n, w): return n + w.wage, 0.0) * D.PAY[s.pay].wage
## Sacks a minute the whole herd eats.
func appetite() -> float:
	var kg := 0.0
	for p in s.pigs: if _i_feed(p): kg += (0.12 * pow(real_kg(p), 0.68) * p.eat if p.kind == "pig" else 3.4 * pow(bulk(p), 0.68)) * _from_you(p, room(p.room)) * (1.35 if _barns.has(p.room) else 1.0)
	return kg * 60.0 / D.DAY / D.SACK_KG
func reserve() -> float:
	var waits := []
	for p in s.pigs: if p.kind == "pig" and not p.mum: waits.append(minf(900.0, seconds_to_ready(p)))
	waits.sort(); var next: float = waits[4] if waits.size() > 4 else 900.0
	var keep := 350.0 + burn() * clampf(next / 60.0 + 1.5, 3.0, 9.0) - minf(s.sacks, 60.0) * sack_price() * 0.5
	return keep if _barns.is_empty() else keep * 1.35 + 400.0     # barns full of young pigs eat more every minute
# ---------------------------------------------------------------- when the money runs out before the first pigs are ready
## Minutes that the cash, the feed mill's credit and the feed in the store will last.
func runway() -> float: return maxf(0.0, maxf(0.0, s.money) + maxf(0.0, tab_max() - s.tab) + s.sacks * sack_price()) / maxf(1.0, burn())
## Minutes until there is a small lorry load to sell.
func first_sale() -> float:
	var waits := []; for p in s.pigs: if p.kind == "pig" and not p.mum: waits.append(0.0 if ready(p) else maxf(0.0, D.PRIME - 65.0 * 20.0 / 55.0 - p.age) * D.DAY / maxf(0.75, growth_rate(p, room(p.room))) / 60.0)      # as if they are fed
	waits.sort(); return waits[mini(4, waits.size() - 1)] if waits else 20.0
func tight() -> bool:
	if s.co.own or s.pigs.size() < 8 or s.t < 60.0 or not s.deals.is_empty() and s.money > 600.0: return false
	var r := runway(); return r < 2.5 and r < first_sale()
## A bank also lends against the pigs in the barns.
func loan_max() -> int:
	var worth := 0.0; if modern(): for p in s.pigs: if p.ill != "asf" and not p.mum: worth += price(p)
	return maxi(super(), mini(40000, int(snappedf(worth * 0.4, 500.0))))
func loan_sizes() -> Array:
	var top := int(snappedf(loan_room() - 249.0, 500.0)); var out: Array = D.LOANS.filter(func(n): return n <= top)
	if out.size() < 3 and top >= 500 and (out.is_empty() or top >= out[-1] * 1.2): out.append(top)
	return out
func loan_need() -> int: return clampi(int(snappedf(burn() * clampf(first_sale() + 2.0, 5.0, 10.0) - s.money + 500.0, 500.0)), mini(2000, loan_room()), loan_room())
## The last way back. A farm that has been below zero for a while gets a rescue plan: the bank takes over the minus, and the mill brings feed until
## there is something to sell. All of it goes on the loan, so it is help, not a gift. Without this, a farm with hungry pigs and no cash never got out again.
func _bank(dt: float) -> void:
	if s.co.own or _mild or s.money >= 0.0: s.red_t = 0.0; return
	s.red_t = s.get("red_t", 0.0) + dt
	if s.red_t < D.RESCUE.wait: return
	s.red_t = 0.0; var coming := 0.0
	for t in s.trucks: if t.kind == "feed": coming += t.n
	var many := mouths(); var eat: float = many * 0.38 if _barns.is_empty() else appetite()
	var n := clampi(int(eat * clampf(first_sale() + 2.0, 3.0, 8.0) - s.sacks - coming), 0, maxi(0, int(store_max() - s.sacks - coming)))
	var sum: float = -s.money + n * sack_price(); s.loan += sum * 1.1; s.money = 0.0; s.stats.spent += n * sack_price(); s.books.out.feed = s.books.out.get("feed", 0.0) + n * sack_price()
	if n: _truck("feed", {"n": n}, D.DELIVERY)
	_rep(-D.RESCUE.rep); _say("rescue", {"sum": sum, "n": n})
## The heaviest pigs that are not ready yet. They bring less than a full-grown pig, but they bring it now, and they stop eating.
func early_pigs() -> Array:
	var list: Array = s.pigs.filter(func(p): return p.kind == "pig" and not p.mum and not p.sale and not p.away and not p.out and p.ill == "" and p.op == "" and sound(p) and not waits(p) and not ready(p))
	list.sort_custom(func(a, b): return weight(a) > weight(b)); var want := burn() * 4.0 + 200.0; var got := 0.0; var out := []
	for p in list: if got < want and out.size() < maxi(6, list.size() * 2 / 5): out.append(p); got += price(p)
	return out
func sell_for_feed() -> String:
	var list := early_pigs(); if list.is_empty(): return T("No pigs to sell")
	return sell(list.map(func(p): return p.id))
func _auto_cash() -> void:
	if s.t < s.get("cash_t", 0.0) or not tight(): return
	s.cash_t = s.t + 70.0
	if not s.auto.all: _say("tight", {}); return
	if runway() > 1.8 or s.trucks.any(func(t): return t.kind in ["market", "plant"]): s.cash_t = s.t + 10.0; return
	if s.loan <= 0.0: var n := loan_need(); if borrow(n) == "": _say("auto", {"text": T("Borrowed %s from the bank to feed the pigs") % _money(n)}); return
	var some := early_pigs().size(); if sell_for_feed() == "": _say("auto", {"text": T("Sold %d pigs early to pay for feed") % some})
func _auto_feed() -> void:
	var coming := 0.0
	for t in s.trucks: if t.kind == "feed": coming += t.n
	var many := mouths()
	var eat := appetite() if not _barns.is_empty() else 0.0     # minutes of feed, counted for the pigs a big farm really has
	if many == 0 or s.sacks + coming > minf(store_max() * 0.5, 12.0 + maxf(many * 1.6, eat * 2.5)): return
	var n := mini(int(minf(store_max(), 16.0 + maxf(many * 2.4, eat * 4.5)) - s.sacks - coming), int(maxf(s.money * 0.45, tab_max() - s.tab) / sack_price()))
	if n >= 5 or (n >= 3 and s.sacks < 5.0): order_feed(n)
func _auto_deliver() -> void:
	var order: Array = s.deals.duplicate(); order.sort_custom(func(a, b): return a.due < b.due)
	for d in order:
		var list := deal_pigs(d)
		if list and (list.size() >= mini(4, deal_left(d)) or d.due - s.day < 20.0 or list.any(func(p): return _straggler(p))): deliver(d.id)
## One of the last pigs of a group that has mostly been sold. The barn cannot be washed until it has left.
func _straggler(p) -> bool: return _barns.has(p.room) and p.lot and s.lots.has(p.lot) and s.lots[p.lot].sold > 0 and count_in(p.room) <= maxi(4, capacity(room(p.room)) / 6)
## With a factory of your own, a contract has to pay more than the factory does, unless a goal still asks for contracts or the factory cannot take every pig.
func _deal_better(o) -> bool:
	if not plant_works() or s.plant.route == "market": return true
	var worth: float = full_value() / 112.0      # what the factory can bring for a kilo of pig alive
	# A goal that asks for contracts gets one at a time: a fair one, or any once nothing else is missing.
	if s.deals.is_empty() and s.grade < goals().size() and s.deals_done < goals()[s.grade].get("deals", 0): return o.price > worth * 0.75 or goal_parts().all(func(q): return q[0] == "deals" or q[1] >= 1.0)
	return (s.plant.flow.get("own", 0.0) > line_rate() * 0.85 and hall("kill") == hall_max("kill")) or o.price > worth
## Ready pigs that a contract still needs. They are not sold on the market.
func promised() -> Dictionary:
	var keep := {}
	for d in s.deals:
		var left := deal_left(d); var b = D.BUYERS[d.buyer]
		for p in s.pigs: if left > 0 and ready(p) and sound(p) and not p.sale and not keep.has(p.id) and _suits(p, b.breeds) and p.mood >= b.mood - 0.05: keep[p.id] = d.id; left -= 1
	return keep
func _auto_sell(rule: String) -> void:
	var market: bool = rule == "ready" or not _manager() or sale_advice().sell
	var good: bool = market or (s.plant.route != "market" and plant_works() and plant_space() > 0 and (s.plant.route == "plant" or plant_pays()))
	var keep := promised()
	var full: bool = s.pigs.any(func(p): return p.kind == "sow" and p.st == "nurse" and p.st_t >= D.WEAN) or _wait_for.has("finish")
	var out: Array = s.pigs.filter(func(p): return ready(p) and not p.sale and not keep.has(p.id) and ((good and seen(p) >= 111.0 + 27.0 * gift(p, "lard")) or seen(p) > 140.0 + 15.0 * gift(p, "lard") or (full and seen(p) >= 107.0)))
	# A barn is only washed once the last pig has left, so the slow ones go with the rest.
	for r in rooms_of("finish"):
		var here: Array = _by.get(r.id, []).filter(func(p): return not p.sale and _straggler(p))
		if here: out += here.filter(func(p): return seen(p) >= 98.0 and p.ill == "" and not waits(p) and p.op == "" and not out.has(p) and not keep.has(p.id))
	if out.size() >= 3 or out.any(func(p): return seen(p) > 118.0 or _barns.has(p.room)): ship(out.map(func(p): return p.id), market)

# ---------------------------------------------------------------- the team
func set_role(id: int, role: String) -> void:
	var w: Dictionary = person(id)
	w.role = role
func train(id: int, skill: String) -> String:
	var w: Dictionary = person(id)
	if w.you: return T("Pick one of your helpers")
	if w[skill] >= 1.6: return T("%s cannot get any better at this") % w.name
	if s.money < D.TRAIN_COST: return T("Not enough money")
	_pay(D.TRAIN_COST, "wages"); w[skill] = minf(1.6, w[skill] + 0.2); return ""
## One line on whether the team is the right size: [text, "hire" or "spare" or "fine"].
func team_advice() -> Array:
	var team: Array = s.staff.filter(func(w): return not w.you or s.auto.me)
	if team.is_empty(): return [T("Nobody is working. Hire a helper."), "hire"]
	var busy: float = team.reduce(func(n, w): return n + w.busy, 0.0) / team.size()
	if s.backlog > 1.2 and busy > 0.75: return [T("Your team cannot keep up. Hire one more helper."), "hire"]
	if busy < 0.3 and s.staff.size() > 2 and s.backlog < 0.2: return [T("You have more people than work. You could let one go."), "spare"]
	return [T("Your team is keeping up."), "fine"]

# ---------------------------------------------------------------- the books
## Money in and out by kind, over the last few minutes of play.
func recent() -> Dictionary:
	var was: Dictionary = s.books.past[0] if s.books.past else {"in": {}, "out": {}}; var made := {"in": {}, "out": {}, "mins": maxi(1, s.books.past.size())}
	for side in ["in", "out"]: for k in s.books[side]: var n: float = s.books[side][k] - was[side].get(k, 0.0); if absf(n) >= 1.0: made[side][k] = n
	return made

# ---------------------------------------------------------------- the farm plan: what to build next for your breed
func main_breed() -> String: return s.plan if s.plan else s.breed
func best_father(breed: String) -> String: return D.LINES[breed].get("father", D.PLANS[breed].father) if modern() else D.PLANS[breed].father
## The first pigs you buy: eight, or more of a small breed.
func first_pigs(b: String) -> int: return roundi(8.0 / maxf(0.5, minf(1.0, place_of(b)))) if D.BREEDS[b].has("size") else 8
func plan_steps() -> Array:
	if s.mode == "modern": return _plan_modern()
	var b := main_breed(); var q = D.PLANS[b]; var out := []; var z: Array = q.size; var nm: String = D.BREEDS[b].name
	var add := func(kind: String, arg, words: String, why: String, have: int, want: int, cost: int) -> void: out.append({"kind": kind, "arg": arg, "text": words, "why": why, "have": mini(have, want), "want": want, "cost": cost, "done": have >= want})
	var grow := rooms_of("grow"); var mums := rooms_of("mother"); var half: int = ceili(q.pens / 2.0)
	var pen_cost := build_cost("grow", Rect2i(0, 0, z[0], z[1])); var sows: int = s.pigs.filter(func(p): return p.kind == "sow").size()
	add.call("room", ["grow", z], T("%d growing pens, %d by %d tiles") % [half, z[0], z[1]], T("Somewhere for the pigs to grow"), grow.size(), half, pen_cost)
	add.call("pigs", b, T("Your first %s pigs") % nm, T("Half-grown pigs are ready to sell in about 5 minutes"), 1 if s.done.has("pigs") else 0, 1, stock_cost(b, D.PRICE_HALF) * first_pigs(b))
	var mum_cost := stock_cost(b, D.PRICE_MOTHER) + (0 if mums.any(func(r): return space(r) > 0) else build_cost("mother", Rect2i(0, 0, 3, 3)))
	add.call("sow", b, T("2 mothers, each in her own pen"), T("Your own piglets cost far less than bought ones"), mini(sows, mums.size()), 2, mum_cost)
	add.call("hire", null, T("2 helpers"), T("So you can plan instead of carrying buckets"), s.staff.size() - 1, 2, s.applicants.reduce(func(n, a): return mini(n, a.wage * 3), 999) if s.applicants else 60)
	for g in q.gear:
		var rooms := rooms_of(g[0]); var it = D.ITEMS[g[1]]
		add.call("gear", g, T("%s in every %s") % [it.name, D.ROOMS[g[0]].name.to_lower()], it.text, rooms.filter(func(r): return gear(r, g[1]) or gear(r, "climate") and g[1] in ["fan", "stove", "shower"]).size(), maxi(1, rooms.size()), it.cost)
	add.call("room", ["grow", z], T("%d growing pens in all") % q.pens, T("Room for every litter"), grow.size(), q.pens, pen_cost)
	if q.mothers > 2: add.call("sow", b, T("%d mothers in all") % q.mothers, T("Enough piglets to keep every pen full"), mini(sows, mums.size()), q.mothers, mum_cost)
	add.call("room", ["office", [4, 3]], T("A farm office"), T("Opens Technology, and a manager who sells and signs contracts for you"), rooms_of("office").size(), 1, build_cost("office", Rect2i(0, 0, 4, 3)))
	add.call("guard", null, T("A lorry wash and boot baths"), T("They keep African swine fever out, the disease nobody can cure"), int(has_guard("wheel")) + int(has_guard("boots")), 2, D.GUARD.wheel.cost if not has_guard("wheel") else D.GUARD.boots.cost)
	if q.vet: add.call("room", ["vet", [3, 3]], T("A vet room"), T("%s fall ill easily. This opens the best vaccine") % nm, rooms_of("vet").size(), 1, build_cost("vet", Rect2i(0, 0, 3, 3)))
	for t in q.tech:
		var need: String = ""; for n in D.TECH[t].needs: if not s.tech.has(n): need = n
		add.call("tech", t, T("Research %s") % low(D.TECH[t].name), D.TECH[t].text, 1 if s.tech.has(t) else 0, 1, D.TECH[t].cost)
		if t == "barn": add.call("upgrade", "grow", T("Turn a growing pen into a modern barn"), D.LEVELS.grow[0].text, grow.filter(func(r): return r.level > 1).size(), 1, upgrade_cost({"kind": "grow", "level": 1, "w": z[0], "h": z[1]}))
		elif t in ["line", "robot", "climate"]: add.call("gear", ["grow", t], T("%s in every growing pen") % D.ITEMS[t].name, D.ITEMS[t].text, grow.filter(func(r): return gear(r, t)).size(), maxi(1, grow.size()), D.ITEMS[t].cost)
	if _has_spot(): add.call("room", ["surgery", [4, 3]], T("A surgery room"), D.ROOMS.surgery.text, rooms_of("surgery").size(), 1, build_cost("surgery", Rect2i(0, 0, 4, 3)))
	_plant_steps(add); return out
## The modern plan: one full line first, from birth to market, then the AI, then more mothers.
func _plan_modern() -> Array:
	var b := main_breed(); var L = D.LINES[b]; var out := []; var nm: String = D.BREEDS[b].name; var c: int = L.crates; var need: int = L.get("finish", 2)
	var add := func(kind: String, arg, words: String, why: String, have: int, want: int, cost: int) -> void: out.append({"kind": kind, "arg": arg, "text": words, "why": why, "have": mini(have, want), "want": want, "cost": cost, "done": have >= want})
	var barn := func(kind: String, z: Array, words: String, why: String, want: int) -> void: add.call("room", [kind, z], words, why, rooms_of(kind).size(), want, build_cost(kind, Rect2i(0, 0, z[0], z[1])))
	var home := breed_size(c); var sows: int = s.pigs.filter(func(p): return p.kind == "sow").size(); var groups := int(round(sows / float(c)))
	var helpers := func(n: int, why: String) -> void: add.call("hire", null, T("%d helper%s") % [n, T("s") if n > 1 else ""], why, s.staff.size() - 1, n, s.applicants.reduce(func(k, a): return mini(k, a.wage * 3), 999) if s.applicants else 60)
	var ai := func(t: String) -> void: add.call("tech", t, T("Research %s") % low(D.TECH[t].name), D.TECH[t].text, 1 if s.tech.has(t) else 0, 1, D.TECH[t].cost)
	barn.call("finish", [8, 6], T("A finishing barn, 8 by 6 tiles"), T("One group of about 60 pigs grows to market weight here"), 1)
	add.call("group", b, T("Fill it with young %s pigs") % nm, T("The quickest way to earn. They are ready in about 9 minutes"), 1 if s.done.has("group") else 0, 1, stock_cost(b, D.PRICE_YOUNG) * int(60.0 / place_of(b)))
	barn.call("breed", home, T("A breeding barn, %d by %d tiles") % [home[0], home[1]], T("Room for three groups of %d mothers") % c, 1)
	barn.call("farrow", L.birth, T("A birth barn with %d places") % c, T("One group of mothers gives birth here at a time"), 1)
	add.call("mothers", b, T("The first %d mothers") % c, T("Together they give about 60 piglets every 12 minutes"), groups, 1, stock_cost(b, D.PRICE_MOTHER) * c)
	helpers.call(2, T("Barns have to be washed, and births need hands"))
	barn.call("nursery", [6, 5], T("A nursery barn"), T("Warm, and away from older pigs"), 1)
	barn.call("finish", [8, 6], T("%d finishing barns in all") % need, T("So the next group always has an empty, washed barn"), need)
	ai.call(L.ai[0])
	add.call("mothers", b, T("A second group of mothers"), T("They are due when the birth barn is free again"), groups, 2, stock_cost(b, D.PRICE_MOTHER) * c)
	add.call("guard", ["lock", "wheel", "boots"], T("Shower block, lorry wash and boot baths"), T("They keep African swine fever out, the disease nobody can cure"), ["lock", "wheel", "boots"].reduce(func(n, k): return n + int(has_guard(k)), 0), 3, _next_guard(["lock", "wheel", "boots"]))
	helpers.call(3, T("More pigs, more hands"))
	ai.call(L.ai[1])
	if L.has("filter"): add.call("guard", ["filter"], T("Air filters"), D.GUARD.filter.text, int(has_guard("filter")), 1, D.GUARD.filter.cost)
	add.call("guard", ["power"], T("A backup generator"), D.GUARD.power.text, int(has_guard("power")), 1, D.GUARD.power.cost)
	add.call("mothers", b, T("A third group of mothers"), T("Now a new group is born every 4 minutes"), groups, 3, stock_cost(b, D.PRICE_MOTHER) * c)
	ai.call(L.ai[2]); ai.call(L.ai[3])
	add.call("upgrade", "office", T("Turn the office into a control room"), D.LEVELS.office[0].text, rooms_of("office").filter(func(r): return r.level > 1).size(), 1, upgrade_cost({"kind": "office", "level": 1, "w": 4, "h": 3}))
	if not L.has("filter"): add.call("guard", ["filter"], T("Air filters"), D.GUARD.filter.text, int(has_guard("filter")), 1, D.GUARD.filter.cost)
	if _has_spot(): barn.call("surgery", [4, 3], T("A surgery room"), D.ROOMS.surgery.text, 1)
	ai.call("rover"); ai.call("pilot"); ai.call("genes")
	barn.call("farrow", L.birth, T("A second birth barn"), T("The start of your second line"), 2)
	barn.call("breed", home, T("A second breeding barn"), T("Room for three more groups"), 2)
	barn.call("nursery", [6, 5], T("A second nursery barn"), T("One for each line"), 2)
	barn.call("finish", [8, 6], T("%d finishing barns in all") % L.get("most", need * 2), T("Two lines of pigs, side by side"), L.get("most", need * 2))
	_surgeon_step(add)
	var full: int = L.get("groups", 6); add.call("mothers", b, T("%s groups of mothers") % (T("Six") if full == 6 else T("Five")), T("About 30 pigs ready for market every minute"), groups, full, stock_cost(b, D.PRICE_MOTHER) * c)
	if _has_spot(): ai.call("embryo")
	_plant_steps(add); return out
## The meat factory comes last in every plan: first enough pigs, then more money for each of them.
func _plant_steps(add: Callable) -> void:
	add.call("plant", null, T("Open your own meat factory"), T("Land down the road, four buildings, a crew and a licence. A pig then brings more than it does alive"), int(s.plant.open), 1, plant_start_cost())
	for k in ["cut", "cold", "kitchen", "ham"]: add.call("hall", k, T("Factory: a %s") % low(D.HALLS[k].name), D.HALLS[k].text, mini(1, hall(k)), 1, D.HALLS[k].cost[0])
## True when a surgery room stands, or fits somewhere. Looked up again only after something is built or taken down.
var _spot := [-1, false]
func _has_spot() -> bool:
	var k: int = s.rooms.size() * 1000 + s.rooms.reduce(func(n, r): return n + r.id, 0)
	if _spot[0] != k: _spot = [k, theatre() != null or auto_place("surgery", Vector2i(4, 3)).size.x > 0]
	return _spot[1]
func _surgeon_step(add: Callable) -> void:
	add.call("surgeon", null, T("Your own vet surgeon"), T("With this many pigs, a surgeon of your own costs less than calling one every few minutes"), int(has_surgeon()), 1, s.vet.doctors.reduce(func(n, a): return mini(n, a.wage * 3), 999) if s.vet.doctors else 120)
func breed_size(c: int) -> Array: return {4: [5, 5], 6: [6, 6], 8: [8, 6]}[c]
func _next_guard(list: Array) -> int:
	for k in list: if not has_guard(k): return D.GUARD[k].cost
	return 0
## Does one piece of a plan step for you, and picks a good place for it.
func do_step(i: int) -> String:
	var list := plan_steps()
	if i < 0 or i >= list.size() or list[i].done: return T("This step is done")
	var q = list[i]
	match q.kind:
		"room": return auto_build(q.arg[0], Vector2i(q.arg[1][0], q.arg[1][1]))
		"pigs":
			var pens := rooms_of("grow"); pens.sort_custom(func(a, b): return space(a) > space(b))
			return buy_pigs(q.arg, true, mini(first_pigs(q.arg), space_for(pens[0], q.arg)), pens[0].id) if pens and space(pens[0]) > 0 else T("Build a growing pen first")
		"sow":
			var free := rooms_of("mother").filter(func(r): return space(r) > 0)
			if free: return buy_adult("sow", q.arg, free[0].id)
			return auto_build("mother", Vector2i(3, 3))
		"hire":
			return _hire_best()
		"surgeon":
			var top := -1; for k in s.vet.doctors.size(): if top < 0 or s.vet.doctors[k].vet > s.vet.doctors[top].vet: top = k
			return hire_surgeon(top) if top >= 0 else T("No surgeon is looking for work right now")
		"gear":
			for r in rooms_of(q.arg[0]): if not gear(r, q.arg[1]) and not (gear(r, "climate") and q.arg[1] in ["fan", "stove", "shower"]): return fit(q.arg[1], r.id)
			return T("Build a %s first") % D.ROOMS[q.arg[0]].name.to_lower()
		"group":
			for r in rooms_of("finish"): if not _booked(r): return buy_group(q.arg, r.id)
			return T("Build a finishing barn first")
		"mothers": return buy_mothers(q.arg, mini(D.LINES[main_breed()].crates, sow_group()))
		"guard":
			for k in (q.arg if q.arg else ["wheel", "boots"]): if not has_guard(k): return buy_guard(k)
		"plant": return start_plant()
		"hall": return build_hall(q.arg)
		"tech":
			for n in D.TECH[q.arg].needs: if not s.tech.has(n): return research(n)
			return research(q.arg)
		"upgrade":
			var pens := rooms_of(q.arg).filter(func(r): return r.level == 1); pens.sort_custom(func(a, b): return a.w * a.h > b.w * b.h)
			return upgrade(pens[0].id) if pens else T("Build a %s first") % D.ROOMS[q.arg].name.to_lower()
	return T("Nothing to do")
## True when only money is missing for the next goal and it is within reach, so autopilot stops spending.
func saving() -> bool:
	var parts := goal_parts()
	return not parts.is_empty() and parts[0][0] == "money" and parts[0][1] >= 0.5 and parts.slice(1).all(func(q): return q[1] >= 1.0)
func _hire_best() -> String:
	var best := -1
	for k in s.applicants.size(): if best < 0 or _worth(s.applicants[k]) > _worth(s.applicants[best]): best = k
	return hire(best) if best >= 0 else T("Nobody is looking for work right now")
static func _worth(a) -> float: return (a.feed + a.clean + a.care) / a.wage + (0.03 if a.quirk in ["neat", "tireless", "midwife", "sings"] else 0.0)
func auto_build(kind: String, size: Vector2i) -> String:
	if s.money < build_cost(kind, Rect2i(Vector2i.ZERO, size)): return T("Not enough money")
	var q := auto_place(kind, size)
	return build(kind, q, 0) if q.size.x else T("There is no free spot this big. Take something down, or upgrade a pen instead")
## Finds a spot with a clear path all round, close to the other buildings.
func auto_place(kind: String, size: Vector2i) -> Rect2i:
	var tries := []; var hub := store_spot(); var later := []
	if s.mode == "modern":
		var plan: Dictionary = D.SITE_WIDE if D.LINES[main_breed()].crates == 8 else D.SITE; var L = D.LINES[main_breed()]
		for t in plan.get(kind, []): var q := Rect2i(Vector2i(t[0], t[1]), size); if why_not_build(kind, q, 0) == "": return q
		# Smaller rooms keep off the places that are still meant for barns.
		for k in plan: for t in plan[k]: var z: Array = D.SITE_SIZE.get(k, L.birth if k == "farrow" else breed_size(L.crates)); later.append(Rect2i(t[0], t[1], z[0], z[1] + 1))
	for gap in [1, 0]:
		for y in D.H - size.y + 1: for x in D.W - size.x + 1:
			var q := Rect2i(x, y, size.x, size.y)
			if s.rooms.any(func(r): return rect(r).grow(gap).intersects(q)): continue
			if gap == 1 and later.any(func(k): return k.intersects(q)): continue
			if y + size.y >= D.H and size.y > 0 and gap == 1: continue
			tries.append([Vector2(q.get_center()).distance_to(hub) + (0.0 if kind in D.PENS else 3.0), q])
		tries.sort_custom(func(a, b): return a[0] < b[0])
		for t in tries.slice(0, 14): if why_not_build(kind, t[1], 0) == "": return t[1]
		tries = []
	return Rect2i()
