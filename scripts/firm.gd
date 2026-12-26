extends "res://scripts/reach.gd"
## When the company outgrows the farm where it began: a manager takes over the old farm, and you play the company. You choose how each group of
## 1,000 is raised and when it is sold, walk onto the floors and help pigs one by one, take big orders, and answer when a site manager rings.

func _fill() -> void:
	super()
	var c: Dictionary = s.co
	for k in ["home", "orders", "feed"]: if not c.has(k): c[k] = {}
	c.home.merge({"on": false, "boss": "", "asked": false, "keep": {}}); c.orders.merge({"open": [], "mine": [], "next": D.ORDER.first, "n": {"done": 0, "missed": 0, "plus": 0.0}}); c.n.merge({"helped": 0, "walks": 0})
	for si in c.sites:
		for u in si.units: for f in u.floors: if not f.has("small") and f.st in ["grow", "mums"]: _group_in(si, u, f)

# ---------------------------------------------------------------- the old farm and its manager
func home_run() -> bool: return s.co.home.on
func why_not_hand_over() -> String:
	if not s.co.own: return T("Found your company first")
	if home_run(): return T("It already has a manager")
	return "" if s.co.n.groups > 0 or co_pigs() >= 800 else T("First sell a group of pigs from your new site")
## The best of your helpers takes over. All daily work on the old farm goes on by itself, and its messages stay there.
func hand_over() -> String:
	var why := why_not_hand_over(); if why: return why
	var h: Dictionary = s.co.home; var top = null; for w in s.staff: if not w.you and not w.has("vet") and (top == null or w.feed + w.clean + w.care > top.feed + top.clean + top.care): top = w
	h.boss = top.name if top else D.CHIEFS.filter(func(n): return not s.co.sites.any(func(si): return si.mgr.get("name", "") == n))[0]
	h.keep = s.auto.duplicate(); h.rules = {"shots": s.shots.duplicate(), "rest": s.epi.rest, "vet": {}, "food": {"recipe": s.food.recipe.duplicate(), "grain": s.food.grain, "local": s.food.local}}; for k in ["iron", "pain", "cure", "heat", "start"]: h.rules.vet[k] = s.vet[k]
	h.rules.showers = s.hyg.rule; h.rules.plant = {}; if s.plant.open: for k in ["route", "use", "ads", "rule", "pace", "toll"]: h.rules.plant[k] = s.plant[k]
	h.rules.plant = h.rules.plant.duplicate(true)
	h.on = true; h.asked = true; _home_keys(); s.ring.now = {}
	# The company has its own goals. What it has already done counts.
	var first: int = goals().size() - D.CO_GOALS.size(); s.grade = maxi(s.grade, first); var gift := 0; var met := []
	while s.grade < goals().size() and goal_parts().all(func(q): return q[1] >= 1.0): gift += goals()[s.grade].gift; met.append(goals()[s.grade].name); s.grade += 1; s.won = true
	if gift: _bonus(gift)
	_say("home", {"on": true, "name": h.boss, "gift": gift, "met": met}); return ""
## Everything on the old farm runs by itself. What belongs to the company stays as the player set it.
func _home_keys() -> void:
	var was := {}; for k in ["company", "rivals", "calls"]: was[k] = s.auto[k]
	super.run_all(true); for k in was: s.auto[k] = was[k]
func run_all(on: bool) -> void:
	super(on); if home_run() and not on: _home_keys()
func take_back() -> String:
	var h: Dictionary = s.co.home; if not h.on: return T("You already run it yourself")
	h.on = false; for k in h.keep: if not k in ["company", "rivals", "calls"]: s.auto[k] = h.keep[k]
	if h.get("rules", {}): s.shots = h.rules.shots.duplicate(); s.epi.rest = h.rules.rest; s.vet.merge(h.rules.vet, true); s.food.merge(h.rules.food.duplicate(true), true); _fresh()      # and the vaccine plan and recipes are yours again
	if h.get("rules", {}).has("plant"):
		s.plant.merge(h.rules.plant.duplicate(true), true); if h.rules.showers != s.hyg.rule: set_showers(h.rules.showers)
	h.keep = {}; h.rules = {}; s.ring.now = {}; _say("home", {"on": false, "name": h.boss}); return ""
## What the old farm made in the last minutes, for each minute.
func home_profit() -> float:
	var b: Dictionary = s.books; if b.past.is_empty(): return 0.0
	var was: Dictionary = b.past[0]; return (_of_farm(b["in"]) - _of_farm(b.out) - _of_farm(was["in"]) + _of_farm(was.out)) / b.past.size()
static func _of_farm(d: Dictionary) -> float: return d.keys().reduce(func(n, k): return n + (0.0 if str(k).begins_with("company") or k in ["rivals", "bonuses"] else d[k]), 0.0)

# ---------------------------------------------------------------- how one group of 1,000 is raised
## The plan of this group, or the usual one of its site.
func plan_of(si, f: Dictionary) -> Dictionary: return f.plan if f.get("plan", {}) and (f.st != "wash" or f.get("fresh", false)) else si.plan if si.get("plan", {}) else D.GROUP_STD
func group_to(si, f: Dictionary) -> float: return float(plan_of(si, f).to)
func group_most(_si, _f: Dictionary) -> float: return D.GROUP_MOST
func group_room(si, f: Dictionary) -> float: return D.GROUP[plan_of(si, f).room].n
func group_risk(si, f: Dictionary) -> float: return D.GROUP[plan_of(si, f).room].risk
func group_plan_pace(si, f: Dictionary) -> float: var p := plan_of(si, f); return D.GROUP[p.feed].pace * D.GROUP[p.room].pace       # also while you are away
func group_pace(si, f: Dictionary) -> float: return group_plan_pace(si, f) * (si.slow.k if si.get("slow", {}) else 1.0)
func group_goes(_si, f: Dictionary) -> bool: return not f.get("hold", false)
## Feed is counted while they eat it, so another feed or another price halfway changes only what comes after.
func _feed_price() -> float: return s.co.feed.k if s.co.get("feed", {}) else 1.0
func _group_ate(si, f: Dictionary, gain: float, _d: float) -> void:
	var p := plan_of(si, f); if not f.has("eat"): f.eat = maxf(0.0, f.kg - gain - D.CO.from); f.fine = 0.0
	var late: float = clampf(f.kg - D.FAT.from, 0.0, gain); f.eat += (gain - late + late * D.FAT.late) * D.GROUP[p.feed].cost * _feed_price(); if p.feed == "fine": f.fine += gain
func group_feed(_si, f: Dictionary) -> float: return f.get("eat", f.kg - D.CO.from) / (D.CO.to - D.CO.from)
## People cure their own meat in the south-west, and most of them before the Spring Festival.
func fat_like(reg: String) -> float: var d := yday(); return D.FAT_LIKE.get(reg, 0.2) * (1.6 if d > 240.0 and d < 335.0 else 1.0)
func _weight_worth(reg: String, kg: float) -> float: return 1.0 - (104.0 - kg) * 0.007 if kg < 104.0 else 1.0 + maxf(0.0, kg - D.FAT.from) * (D.FAT.like * fat_like(reg) - D.FAT.less)
func evenness(f: Dictionary) -> float: return clampf(D.EVEN.from + f.get("even", 0.0), 0.0, D.EVEN.top)
func _group_worth(reg: String, kg: float, fine: float, even: float, room_: String) -> float: return _weight_worth(reg, kg) * (1.0 + 0.05 * clampf(fine, 0.0, 1.0)) * (1.0 + (even - D.EVEN.from) * D.EVEN.pay) * D.GROUP[room_].worth
func group_worth(si, f: Dictionary) -> float: return _group_worth(si.reg, f.kg, f.get("fine", 0.0) / maxf(1.0, f.kg - D.CO.from), evenness(f), plan_of(si, f).room)
## What one group makes with a plan: {"n", "brings", "net", "secs", "each"}. "each" is dollars a minute, with the days the floor stands empty.
func group_forecast(si, u, f: Dictionary, p := {}, ahead := true) -> Dictionary:
	if p.is_empty(): p = plan_of(si, f)
	var on: bool = f.st in ["grow", "ship"]; var kg: float = f.kg if on else D.CO.from; var to := maxf(kg, float(p.to)); var L: float = D.CO.to - D.CO.from; var had: Dictionary = f if on else {}
	var n: float = f.n if on else D.CO_FLOOR * D.GROUP[p.room].n; var secs: float = (to - kg) / L * grow_secs(si, u.kind) / D.GROUP[p.feed].pace / D.GROUP[p.room].pace
	var late := maxf(0.0, to - maxf(kg, D.FAT.from)); var eat: float = had.get("eat", kg - D.CO.from) + (to - kg - late + late * D.FAT.late) * D.GROUP[p.feed].cost * _feed_price()
	var worth: float = (1.0 + (co_breed(si.breed).meat - 1.0) * 0.5) * to * _group_worth(si.reg, to, (had.get("fine", 0.0) + (to - kg if p.feed == "fine" else 0.0)) / maxf(1.0, to - D.CO.from), evenness(had), p.room)
	var way := ways_out(si); var market := co_market() * (expected_price(secs) / expected_price(0.0) if ahead else 1.0); var one := reg_price(si.reg, _loads.get(si.reg, 0.0), market) * worth
	if way.cut > 0.0: one = lerpf(one, reg_price(way.to, _loads.get(way.to, 0.0), market) * worth + D.CO.meat + D.CO.fame * s.plant.fame - meat_road(si.reg, way.to), way.cut)
	var q := pig_costs(si, u.kind, _sums.get("own", 0.0), not ready_units(si, "mill").is_empty()); var lost: float = had.get("lost", 0.0)
	var spent: float = (n + lost) * (q.piglet + q.care) + (n + lost * 0.5) * q.feed * eat / L + n * (q.haul + q.fee); if had.get("half", false): spent = n * (q.piglet + 75.0 + q.care + q.feed * eat / L * 0.45 + q.haul + q.fee)
	return {"n": n, "brings": n * one, "net": n * one - spent, "secs": secs, "each": (n * one - spent) / (maxf(0.0, (kg - D.CO.from) / L * grow_secs(si, u.kind)) + secs + D.CO.fill + D.CO.ship + D.CO.wash) * 60.0}
## What pays best for this group. More pigs on a floor also means more illness, so a packed floor has to earn clearly more.
func best_plan(si, u, f: Dictionary) -> Dictionary:
	var top := {}; var best := -INF; var fixed: bool = f.st == "grow"; var x := 0.0
	for a in ["lean", "norm", "rich", "fine"]:
		for b in [plan_of(si, f).room] if fixed else D.GROUP_PICKS.room:
			for c in D.GROUP_PICKS.to:
				if fixed and f.kg > c: continue
				var p := {"feed": a, "room": b, "to": c}; x = group_forecast(si, u, f, p).each; x -= absf(x) * (0.05 if b == "tight" else 0.0) - absf(x) * (0.02 if b == "wide" else 0.0)
				if x > best: best = x; top = p
	return top if top else plan_of(si, f)
func why_not_plan(sid: int, uid: int, i: int, key: String, v) -> String:
	var si = site(sid); var u = unit(si, uid) if si else null; if u == null or i >= u.floors.size(): return T("There is no such floor")
	var f: Dictionary = u.floors[i]; if f.use == "mums": return T("Mothers live here")
	if key == "room" and not f.st in ["wash", "fill"]: return T("Only before a group moves in")
	return T("They already weigh more") if key == "to" and f.st == "grow" and f.kg > float(v) + 1.0 else ""
func set_group(sid: int, uid: int, i: int, key: String, v) -> String:
	var why := why_not_plan(sid, uid, i, key, v); if why: return why
	var si = site(sid); var f: Dictionary = unit(si, uid).floors[i]; f.plan = plan_of(si, f).duplicate(); f.plan[key] = v; f.hold = false; f.mine = true; f.fresh = f.st == "wash"; return ""
## The usual way on a site, or everywhere. Groups with a plan of their own keep it until they are sold.
func set_site_plan(sid: int, p: Dictionary) -> void:
	for si in s.co.sites:
		if sid != 0 and si.id != sid: continue
		for u in si.units: for f in u.floors: if f.st in ["grow", "ship"] and not f.get("plan", {}): f.plan = plan_of(si, f).duplicate()       # who lives here now goes on as before
		si.plan = p.duplicate()
## A group that you chose something for, or that you keep. Autopilot leaves it alone.
func _yours(f: Dictionary) -> bool: return f.get("hold", false) or f.get("mine", false) and (f.st in ["fill", "grow"] or f.get("fresh", false))
func why_not_sell_group(sid: int, uid: int, i: int) -> String:
	var si = site(sid); var u = unit(si, uid) if si else null; if u == null or i >= u.floors.size(): return T("There is no such floor")
	var f: Dictionary = u.floors[i]; if f.use == "mums" or f.st != "grow": return T("No group to sell here right now")
	if si.lock or f.asf > 0.0 and f.known: return T("Not while there is swine fever here")
	return T("Nobody buys pigs under 85 kg") if f.kg < 85.0 else ""
func sell_group(sid: int, uid: int, i: int) -> String:
	var why := why_not_sell_group(sid, uid, i); if why: return why
	var f: Dictionary = unit(site(sid), uid).floors[i]; f.st = "ship"; f.t = 0.0; f.hold = false; return ""
## Keeps a group although it is heavy enough, for a better price or an order.
func hold_group(sid: int, uid: int, i: int, on := true) -> String:
	var u = unit(site(sid), uid); if u == null or u.floors[i].use == "mums" or u.floors[i].st != "grow": return T("No group to sell here right now")
	u.floors[i].hold = on; return ""
func _group_new(si, u, f: Dictionary) -> void:
	var chosen: bool = f.get("fresh", false)       # you chose while the floor was being washed
	for k in ["eat", "fine", "small", "even", "hold", "for", "bonus", "fresh"] + ([] if chosen else ["plan", "mine"]): f.erase(k)
	var o = my_order(f.get("then", 0)); f.erase("then")
	if chosen: return
	if o: _aim(o, si, f)
	elif s.auto.company: f.plan = best_plan(si, u, f)
## The group is complete. A few always stay behind the others, and somebody has to find them.
func _group_in(_si, _u, f: Dictionary) -> void:
	f.small = []; f.even = 0.0; if f.use == "mums": f.birth = cr.randf_range(8.0, 40.0); return
	if f.kg < 90.0: for n in 2 + cr.randi() % 3: var k := cr.randi() % 18; if not k in f.small: f.small.append(k)

# ---------------------------------------------------------------- on the floor: pigs you help one by one
## Who needs you here: [{"kind": "small" | "cough" | "birth", "k"}]. k is the place of the pig in the picture.
func floor_finds(u, i: int) -> Array:
	var f: Dictionary = u.floors[i]; var out := []; if u.kind == "farmers" or f.known or f.n < 50.0 or not f.st in ["grow", "mums"]: return out
	if f.ill and f.ill.t > 3.0 and f.ill.cure < 0.0 and not f.ill.get("tried", false): out.append({"kind": "cough", "k": cough_at(u, i)})
	for k in f.get("small", []): out.append({"kind": "birth" if f.use == "mums" else "small", "k": k})
	return out
func cough_at(u, i: int) -> int:
	var f: Dictionary = u.floors[i]; var k: int = (u.id * 7 + i * 13 + f.groups * 5) % 18; while k in f.get("small", []): k = (k + 1) % 18
	return k
func site_finds(si) -> int: return si.units.reduce(func(n, u): return n + range(u.floors.size()).reduce(func(m, i): return m + floor_finds(u, i).size(), 0), 0)
## What you can do for one of them: [{"key", "text", "note", "cost", "why"}]. One of them is free.
func find_options(sid: int, uid: int, i: int, kind: String) -> Array:
	var si = site(sid); var u = unit(si, uid) if si else null; if u == null or i >= u.floors.size(): return []
	var f: Dictionary = u.floors[i]; var out := []; var add := func(key: String, words: String, note: String, cost := 0.0) -> void: out.append({"key": key, "text": words, "note": note, "cost": cost, "why": "" if pays(cost) else T("Not enough money")})
	match kind:
		"small":
			add.call("pen", T("A quiet pen and warm mash, %s") % _money(D.FLOOR_HELP.mash), T("It catches up. Buyers pay more for a group of the same size."), D.FLOOR_HELP.mash); add.call("out", T("Sell it now, +%s") % _money(D.FLOOR_HELP.roast), T("A restaurant wants a small one. The group gets a little more even."))
		"cough":
			add.call("pen", T("Treat this pen, %s") % _money(D.FLOOR_HELP.pen), T("Early like this, it works four times out of five."), D.FLOOR_HELP.pen); add.call("all", T("Treat the whole floor, %s") % _money(f.n * D.CO_SICK.cure), T("Nobody on this floor coughs any more."), f.n * D.CO_SICK.cure); add.call("wait", T("Wait and see"), T("Perhaps it is only dust."))
		"birth":
			add.call("you", T("Help her yourself"), T("%d healthy piglets, and the night shift tells everybody.") % D.LITTER); add.call("teach", T("Let a beginner do it while you watch"), T("Two piglets fewer, and somebody who can do it next time."))
	return out
func help_find(sid: int, uid: int, i: int, kind: String, k: int, key: String) -> String:
	var si = site(sid); var u = unit(si, uid) if si else null; if u == null or i >= u.floors.size() or not floor_finds(u, i).any(func(q): return q.kind == kind and q.k == k): return T("Your team was faster")
	var opt: Array = find_options(sid, uid, i, kind).filter(func(q): return q.key == key); if opt.is_empty(): return T("Nothing to do")
	if opt[0].why: return opt[0].why
	var f: Dictionary = u.floors[i]; var words := ""; var good := true; if opt[0].cost > 0.0: _co_out(opt[0].cost)
	match kind + ":" + key:
		"small:pen": f.small.erase(k); f.even += D.EVEN.you; words = T("Off to the quiet pen. The group is %d%% even now") % roundi(evenness(f) * 100.0)
		"small:out": f.small.erase(k); f.even += D.EVEN.you * 0.4; f.n -= 1.0; _co_in(D.FLOOR_HELP.roast); words = T("Sold. Small, but somebody's favourite")
		"cough:pen": if cr.randf() < 0.8: f.ill = {}; words = T("The coughing stops. You caught it early")
		"cough:all": f.ill.seen = true; f.ill.cure = D.CO_SICK.cured; words = T("The whole floor is treated")
		"cough:wait": f.ill.tried = true; words = T("You wait. The pig coughs again, and looks at you")
		"birth:you": f.small.erase(k); _co_in(D.LITTER * D.CO.own); si.mood = minf(1.0, si.mood + 0.02); words = T("%d piglets, all of them drinking") % D.LITTER
		"birth:teach": f.small.erase(k); _co_in((D.LITTER - 2) * D.CO.own); si.skill = minf(1.0, si.skill + 0.015); words = T("%d piglets, and one very proud beginner") % (D.LITTER - 2)
	if kind == "cough" and key == "pen" and f.ill: f.ill.tried = true; good = false; words = T("The next pen coughs too. This needs the whole floor")
	s.co.n.helped += 1; _say("co_find", {"site": sid, "unit": uid, "floor": i, "k": k, "text": words, "good": good}); return ""
func _tick_floor(si, u, f: Dictionary, d: float) -> void:
	super(si, u, f, d)
	if f.st == "mums":
		f.birth = f.get("birth", 20.0) - d
		if f.birth <= 0.0:
			f.birth = cr.randf_range(35.0, 80.0); if not f.has("small"): f.small = []
			var k := cr.randi() % 18; if f.small.size() < 3 and not k in f.small: f.small.append(k)
	elif f.st == "grow":
		if f.kg > 95.0 and f.get("small", []): f.even += f.small.size() * D.EVEN.team * si.skill; f.small = []         # your team finds them in the end, when it is late
		if f.get("hold", false) and f.kg >= D.GROUP_MOST - 1.0: f.hold = false; _say("co_full", {"site": si.id, "unit": u.id, "where": T("%s: %s") % [site_name(si), floor_name(si, u, u.floors.find(f))]})
## Small things that went wrong: a firm puts them right at once, or you show your team how, and they learn something.
func teach_odd(sid: int, i: int) -> String:
	var si = site(sid); if si == null or not i in si.found: return T("Everything is in order")
	if not si.has("fixing"): si.fixing = {}
	if si.fixing: return T("Your team is still busy with the last one")
	si.fixing[str(i)] = D.FLOOR_HELP.teach; return ""
func pay_odd(sid: int, i: int) -> String:
	var si = site(sid); if si == null or not i in si.found: return T("Everything is in order")
	if s.money < D.ODD_COST: return T("Not enough money")
	_co_out(D.ODD_COST); _odd_done(si, i); return ""
func _odd_done(si, i: int) -> void: si.odd.erase(i); si.found.erase(i); if si.has("fixing"): si.fixing.erase(str(i))

# ---------------------------------------------------------------- orders from big buyers
func my_order(id: int):
	for o in s.co.orders.mine: if o.id == id: return o
	return null
func open_order(id: int):
	for o in s.co.orders.open: if o.id == id: return o
	return null
static func order_to(o: Dictionary) -> int: return {"heavy": 130, "light": 100}.get(o.k, 115)
func order_name(o: Dictionary) -> String: return "%s, %s" % [D.SHOPS[o.shop], D.REGIONS[o.reg].name]
func order_from(o: Dictionary, si) -> bool: return si.reg == o.reg or not ready_units(si, "abattoir").is_empty()
## How much of a group can go to this order. Live pigs stay in their region, so elsewhere only what the meat plant can take counts.
func order_part(o: Dictionary, si) -> float: return 1.0 if si.reg == o.reg else ways_out(si).cut
## Whether a group that leaves now counts for this order.
func order_fits(o: Dictionary, si, f: Dictionary) -> bool:
	var q: Dictionary = D.ORDERS[o.k]; if not order_from(o, si) or f.kg < q.lo or f.kg > q.hi: return false
	match o.k:
		"wide": return plan_of(si, f).room == "wide"
		"fine": return f.get("fine", 0.0) >= (f.kg - D.CO.from) * 0.5
		"home": return co_breed(si.breed).get("local", false)
	return true
## Seconds until this floor can send a group for the order, and whether that is the group that lives there now.
func order_when(o: Dictionary, si, u, f: Dictionary) -> Dictionary:
	if f.use != "fat" or si.lock or f.known or not order_from(o, si) or o.k == "home" and not co_breed(si.breed).get("local", false): return {}
	var to := float(order_to(o)); var L: float = D.CO.to - D.CO.from; var g := grow_secs(si, u.kind); var p := plan_of(si, f); var pace: float = D.GROUP[p.feed].pace * D.GROUP[p.room].pace; var hi: float = D.ORDERS[o.k].hi
	if f.st == "grow" and f.kg < hi - 1.0 and (o.k != "wide" or p.room == "wide") and (o.k != "fine" or f.get("fine", 0.0) + maxf(0.0, to - f.kg) >= (maxf(to, f.kg) - D.CO.from) * 0.5): return {"now": true, "secs": maxf(0.0, to - f.kg) / L * g / (0.92 if o.k == "fine" else pace) + D.CO.ship, "n": f.n}
	var rest: float = {"wash": D.CO.wash - f.t, "ship": D.CO.ship - f.t + D.CO.wash, "fill": 0.0, "grow": maxf(0.0, group_to(si, f) - f.kg) / L * g / pace + D.CO.ship + D.CO.wash}[f.st]
	if f.st == "fill" and o.k == "wide" and p.room != "wide" and f.t > D.CO.fill * 0.8: return {}
	return {"now": f.st == "fill", "secs": maxf(0.0, rest) + D.CO.fill + (to - D.CO.from) / L * g / ({"fine": 0.92, "wide": 1.05}.get(o.k, 1.0)) + D.CO.ship, "n": D.CO_FLOOR * (0.82 if o.k == "wide" else 0.965)}
## The groups that would fill an order soonest: {"list": [{"si", "u", "i", "f", "secs", "n", "now"}], "n", "secs", "ok"}.
## With `shy`, only groups that you did not choose anything for.
func order_groups(o: Dictionary, shy := false) -> Dictionary:
	var all := []
	for si in s.co.sites:
		var part := order_part(o, si); if part <= 0.0: continue
		for u in si.units:
			for i in u.floors.size():
				var f: Dictionary = u.floors[i]; var busy: int = f.get("for", 0); if busy and busy != o.id or f.get("then", 0) and f.then != o.id or shy and _yours(f): continue
				var w := order_when(o, si, u, f); if w: w.n *= part; w.merge({"si": si, "u": u, "i": i, "f": f}); all.append(w)
	all.sort_custom(func(a, b): return a.secs < b.secs); var need: float = o.n - o.got; var out := {"list": [], "n": 0.0, "secs": 0.0, "ok": false}
	for w in all: if out.n < need: out.list.append(w); out.n += w.n; out.secs = maxf(out.secs, w.secs)
	out.ok = out.n >= need * 0.96 and out.secs <= o.left; return out
func order_worth(o: Dictionary) -> float: return (o.n - o.got) * reg_price(o.reg, _loads.get(o.reg, 0.0)) * order_to(o) * o.plus
func _tick_orders(d: float) -> void:
	var c: Dictionary = s.co.orders
	for o in c.mine.duplicate(): o.left -= d; if o.left <= 0.0: _order_over(o)
	for o in c.open.duplicate(): o.stay -= d; if o.stay <= 0.0: c.open.erase(o)
	if s.co.n.groups == 0: return
	c.next -= d; if c.next > 0.0: return
	c.next = cr.randf_range(D.ORDER.gap[0], D.ORDER.gap[1]); if c.open.size() >= D.ORDER.open: return
	var o := _new_order(); if o: c.open.append(o); _say("co_order", {"id": o.id, "name": order_name(o), "n": o.n, "plus": o.plus})
func _new_order(kind := "") -> Dictionary:
	var sites: Array = s.co.sites.filter(func(si): return not si.lock and si.units.any(func(u): return u.floors.any(func(f): return f.use == "fat"))); if sites.is_empty(): return {}
	var si = sites[cr.randi() % sites.size()]; var floors: int = si.units.reduce(func(n, u): return n + u.floors.filter(func(f): return f.use == "fat").size(), 0); var k := kind
	if k == "":
		var bag := []; var many := {"plain": 3, "heavy": 1 + roundi(3.0 * fat_like(si.reg)), "light": 2, "wide": 1, "fine": 1, "home": 2 if co_breed(si.breed).get("local", false) else 0}
		for q in many: if not (s.co.orders.open + s.co.orders.mine).any(func(o): return o.k == q and o.reg == si.reg): for i in many[q]: bag.append(q)
		if bag.is_empty(): return {}
		k = bag[cr.randi() % bag.size()]
	var o := {"id": _id(), "k": k, "shop": cr.randi() % D.SHOPS.size(), "reg": si.reg, "n": 0, "got": 0.0, "paid": 0.0, "plus": snappedf(D.ORDERS[k].plus * cr.randf_range(0.9, 1.35) + 0.005 * dept("sales"), 0.005), "left": 1.0e6, "stay": D.ORDER.stay}
	o.n = D.ORDER.lot * cr.randi_range(1, clampi(ceili(floors * 0.6), 1, 6)); var g := order_groups(o); if g.list.is_empty(): return {}
	if g.n < o.n * 0.96: o.n = maxi(1, int(g.n / D.ORDER.lot)) * D.ORDER.lot; g = order_groups(o)
	o.left = maxf(240.0, snappedf(g.secs * cr.randf_range(1.15, 1.4) + 60.0, 30.0)); return o
## Gives a floor to an order: from now on it raises what they asked for.
func _aim(o: Dictionary, si, f: Dictionary) -> void:
	f["for"] = o.id; f.hold = false; f.plan = plan_of(si, f).duplicate(); f.plan.to = order_to(o); if o.k == "fine": f.plan.feed = "fine"
	if o.k == "wide" and f.st in ["wash", "fill"]: f.plan.room = "wide"
func why_not_order(id: int) -> String:
	if open_order(id) == null: return T("Somebody else took it")
	return T("%d orders at a time are enough") % D.ORDER.mine if s.co.orders.mine.size() >= D.ORDER.mine else ""
func take_order(id: int, shy := false) -> String:
	var why := why_not_order(id); if why: return why
	var c: Dictionary = s.co.orders; var o = open_order(id); c.open.erase(o); c.mine.append(o)
	for w in order_groups(o, shy).list: if w.now: _aim(o, w.si, w.f)
	for w in order_groups(o, shy).list: if not w.now: w.f.then = o.id
	_say("co_order_take", {"name": order_name(o)}); return ""
func no_order(id: int) -> void: var o = open_order(id); if o: s.co.orders.open.erase(o)
## Pigs that a supermarket contract took already do not count twice.
var _took := 0.0
func _extra(n: float, brings: float) -> float: var was: float = s.riv.tender.get("got", 0.0); var t: Dictionary = s.riv.tender; var out := super(n, brings); _took = maxf(0.0, t.get("got", 0.0) - was); return out
func _order_extra(si, _u, f: Dictionary, n: float, brings: float) -> float:
	var out: float = n * brings * f.get("bonus", 0.0); f.erase("bonus"); var left := n - _took; _took = 0.0; var meat: float = n * ways_out(si).cut
	var list: Array = s.co.orders.mine.duplicate(); list.sort_custom(func(a, b): return int(a.id == f.get("for", 0)) > int(b.id == f.get("for", 0)))
	for o in list:
		if left < 1.0: break
		if not order_fits(o, si, f): continue
		var k: float = minf(left if si.reg == o.reg else minf(left, meat), o.n - o.got); if k < 1.0: continue
		o.got += k; left -= k; meat = minf(meat - (0.0 if si.reg == o.reg else k), left); o.paid += k * brings * o.plus; out += k * brings * o.plus
		if o.got >= o.n * 0.96: _order_over(o)
	return out
func _order_over(o: Dictionary) -> void:
	var c: Dictionary = s.co.orders; c.mine.erase(o)
	for si in s.co.sites: for u in si.units: for f in u.floors: for k in ["for", "then"]: if f.get(k, 0) == o.id: f.erase(k)
	c.n.plus += o.paid
	if o.got >= o.n * 0.95: c.n.done += 1; _rep(1.5); _say("co_order_done", {"name": order_name(o), "n": int(o.got), "paid": o.paid}); return
	var fine: float = (o.n - o.got) * D.ORDER.fine; _co_out(fine); c.n.missed += 1; _rep(-2.0); _say("co_order_late", {"name": order_name(o), "n": int(o.n - o.got), "fine": fine})

func _tick_company(dt: float) -> void:
	super(dt); if not s.co.own: return
	_firm_t += dt; if _firm_t < 0.5: return
	var d := _firm_t; _firm_t = 0.0; _tick_orders(d); if not s.co.home.asked and not s.tips.has("home_ask") and why_not_hand_over() == "": s.tips.home_ask = true; _say("home_ask")
	if s.co.feed: s.co.feed.left -= d; if s.co.feed.left <= 0.0: s.co.feed = {}
	for si in s.co.sites:
		if si.get("slow", {}): si.slow.left -= d; if si.slow.left <= 0.0: si.slow = {}
		for k in si.get("fixing", {}).keys():
			si.fixing[k] -= d; if si.fixing[k] <= 0.0: _odd_done(si, int(k)); si.skill = minf(1.0, si.skill + 0.015); _say("co_fixed", {"site": si.id, "text": D.ODD[int(k)]})
var _firm_t := 0.0

# ---------------------------------------------------------------- the managers of your sites ring you
func _callers() -> Array: return (super() if not home_run() else []) + (D.BOSS_RINGS if s.co.own and co_pigs() > 700 else [])
func _ring_quiet() -> bool: return super() if not home_run() else false
func ring_who(c: Dictionary) -> String:
	if not c.k.begins_with("b_"): return super(c)
	var si = site(c.site); return T("%s, %s") % [si.mgr.name if si and si.mgr else T("The night shift"), site_name(si)] if si else T("Your company")
func ring_line(c: Dictionary) -> String: return super(c) if not c.k.begins_with("b_") else D.BOSS[c.k] % (c.i + 1) if c.k == "b_cam" else D.BOSS[c.k] % c.kg if c.k == "b_shelf" else D.BOSS[c.k]
func _ring(k: String) -> Dictionary:
	if not k.begins_with("b_"): return super(k)
	var pool: Array = s.co.sites.filter(func(q): return site_pigs(q) > 700.0 and not q.lock); if pool.is_empty(): return {}
	var si = pool[cr.randi() % pool.size()]; var n := site_pigs(si); var c := {"site": si.id, "n": int(n)}
	match k:
		"b_heat": return c.merged({"cost": int(snappedf(n * 0.9, 50.0))}) if s.temp > 24.0 else {}
		"b_lorry": return c.merged({"cost": 600})
		"b_soy": return c.merged({"cost": int(snappedf(co_pigs() * 4.0, 100.0))}) if s.co.feed.is_empty() else {}
		"b_home": return c.merged({"cost": int(snappedf(si.crew * 50.0, 50.0))}) if si.crew > 10.0 and si.mood < 0.85 else {}
		"b_lift": return c.merged({"cost": 2400}) if units_of(si, "tower").any(func(u): return u.floors.size() >= 2) else {}
		"b_smell": return c.merged({"cost": int(snappedf(4000.0 + n * 0.8, 100.0)), "ham": int(snappedf(800.0 + n * 0.15, 50.0))})
		"b_cam":
			for u in si.units: for i in u.floors.size(): var f: Dictionary = u.floors[i]; if u.kind == "tower" and f.st == "grow" and f.ill.is_empty() and f.kg < 100.0: return c.merged({"unit": u.id, "i": i, "ill": cr.randf() < 0.5, "cost": int(snappedf(f.n * 3.0, 50.0))})
		"b_shelf":
			for u in si.units: for i in u.floors.size(): var f: Dictionary = u.floors[i]; if f.use == "fat" and f.st == "grow" and f.kg > 88.0 and f.kg < group_to(si, f) - 4.0 and not f.get("for", 0): return c.merged({"unit": u.id, "i": i, "kg": int(f.kg)})
		"b_band", "b_class": return c
	return {}
func call_options() -> Array:
	var c: Dictionary = s.ring.now; if c.is_empty() or not c.k.begins_with("b_"): return super()
	var out := []; var add := func(key: String, words: String, note: String, cost := 0) -> void: out.append({"key": key, "text": words, "note": note, "why": "" if pays(cost) else T("Not enough money")})
	match c.k:
		"b_heat": add.call("ice", T("Rent chillers for everybody, %s") % _money(c.cost), T("Nobody notices the heat, and they grow a little faster."), c.cost); add.call("hose", T("Hoses and buckets, all hands"), T("The pigs love it. Your people are tired.")); add.call("no", T("Wait for the evening"), T("Pigs eat less, and grow a tenth slower for two minutes."))
		"b_lorry": add.call("wash", T("Wash it, then heat it to 70 degrees, %s") % _money(c.cost), T("Half an hour at 70 degrees, and no germ is left."), c.cost); add.call("back", T("Send it back"), T("Safe. The next group leaves a little later.")); add.call("no", T("Let it in, just this once"), T("Saves time. One in five of these lorries carries something."))
		"b_soy": add.call("buy", T("Buy ten minutes of feed, %s") % _money(c.cost), T("All feed is 8% cheaper until then."), c.cost); add.call("no", T("I do not believe it"), T("Half of these rumours are true."))
		"b_home": add.call("go", T("Go home, all of you"), T("Happy people. The site is slower for two minutes.")); add.call("pay", T("A bonus instead, %s") % _money(c.cost), T("They buy phones for their children."), c.cost); add.call("no", T("After this group"), T("They heard that last time too."))
		"b_lift": add.call("firm", T("Call the lift company, %s") % _money(c.cost), T("Here in ten minutes."), c.cost); add.call("crank", T("Crank it down by hand"), T("Slow and sweaty. Everybody learns how it works.")); add.call("no", T("Bring them lunch, and wait"), T("Everything on this site takes longer for a while."))
		"b_smell": add.call("filter", T("Put filters on the fans, %s") % _money(c.cost), T("The smell is gone, and the newspaper writes about it."), c.cost); add.call("ham", T("A ham for every house, %s") % _money(c.ham), T("Hard to be angry with your mouth full."), c.ham); add.call("no", T("The wind will turn"), T("So will your good name, a little."))
		"b_cam": add.call("treat", T("Treat the floor now, %s") % _money(c.cost), T("Safe, and perhaps for nothing."), c.cost); add.call("swab", T("Test a few pigs first, %s") % _money(400), T("Costs little. If it is an illness, you catch it early."), 400); add.call("no", T("The vet is right"), T("Dust is free."))
		"b_shelf": add.call("yes", T("Sell them now"), T("Lighter pigs, a better price, and an empty floor.")); add.call("no", T("They keep growing"), "")
		"b_band": add.call("yes", T("Play, by all means"), T("Everybody is happier, the pigs too.")); add.call("gear", T("Buy them real speakers, %s") % _money(800), T("Your people will never forget it."), 800); add.call("no", T("Not at night"), T("They play in the canteen instead."))
		"b_class": add.call("all", T("All forty of them"), T("Many hands that do not know much yet.")); add.call("few", T("Only the ten best"), T("They show your people something new.")); add.call("no", T("Next year, perhaps"), "")
	return out
func answer_call(key: String) -> String:
	var g: Dictionary = s.ring; var c: Dictionary = g.now; if c.is_empty() or not c.k.begins_with("b_"): return super(key)
	for q in call_options(): if q.key == key and q.why: return q.why
	var si = site(c.site); if si == null: g.now = {}; g.next = _gap_next(); return ""
	var mood := func(n: float) -> void: si.mood = clampf(si.mood + n, 0.05, 1.0)
	var u = unit(si, c.get("unit", 0)); var f = u.floors[c.i] if u and c.i < u.floors.size() else null; var words := ""; var ill := {"k": D.CO_ILL[cr.randi() % D.CO_ILL.size()], "t": 4.0, "seen": false, "cure": -1.0}
	match c.k + ":" + key:
		"b_heat:ice": _co_out(c.cost); si.slow = {"k": 1.04, "left": 120.0}; words = T("The pigs have never been so cool")
		"b_heat:hose": mood.call(-0.05); words = T("A thousand wet pigs, and one very wet manager")
		"b_heat:no": si.slow = {"k": 0.90, "left": 120.0}; words = T("They lie still and wait for the evening")
		"b_lorry:wash": _co_out(c.cost); words = T("The lorry has never been this clean. Nor has the driver")
		"b_lorry:back": for v in si.units: for q in v.floors: if q.st == "ship": q.t = -45.0
		"b_lorry:no":
			var sick := cr.randf() < 0.2; words = T("The lorry was fine. This time"); if sick: for v in si.units: for q in v.floors: if q.st == "grow" and q.ill.is_empty() and words != "": q.ill = ill; words = ""
			if words == "": words = T("The lorry has left. The coughing has not")
		"b_soy:buy": _co_out(c.cost); s.co.feed = {"k": 0.92, "left": 600.0}; words = T("The stores are full of soya at the old price")
		"b_soy:no": if cr.randf() < 0.5: s.co.feed = {"k": 1.05, "left": 300.0}; words = T("It was true. Feed is 5% dearer for five minutes")
		"b_home:go": mood.call(0.14); si.slow = {"k": 0.93, "left": 120.0}; words = T("They come back with ham from their mothers")
		"b_home:pay": _co_out(c.cost); mood.call(0.08); words = T("They stay, and they smile")
		"b_home:no": mood.call(-0.05); words = T("Nobody says anything. That says a lot")
		"b_lift:firm": _co_out(c.cost); words = T("Sixty pigs walk out as if nothing had happened")
		"b_lift:crank": mood.call(-0.03); si.skill = minf(1.0, si.skill + 0.02); words = T("Four hundred turns. The pigs cheered them on")
		"b_lift:no": si.slow = {"k": 0.95, "left": 90.0}; words = T("They had lunch, a nap, and a second lunch")
		"b_smell:filter": _co_out(c.cost); _rep(2.5); si.odd_t += 90.0; words = T("The banner now says thank you")
		"b_smell:ham": _co_out(c.ham); _rep(1.0); words = T("The banner is gone. So are the hams")
		"b_smell:no": _rep(-1.5); words = T("The wind took its time")
		"b_cam:treat": _co_out(c.cost); words = T("They really were ill. Good call") if c.ill else T("It was dust. Very healthy dust")
		"b_cam:swab": _co_out(400.0); words = T("The camera was right. You caught it in the first pen") if c.ill else T("Dust. The vet will talk about it for a year")
		"b_cam:no": if c.ill and f and f.st == "grow" and f.ill.is_empty(): f.ill = ill; words = T("It was not dust")
		"b_shelf:yes": var why := sell_group(si.id, c.unit, c.i); if why == "": f.bonus = 0.07; words = T("The lorries are on the way. The shelves will be full tonight")
		"b_band:yes": mood.call(0.08); words = T("They call themselves The Night Snouts")
		"b_band:gear": _co_out(800.0); mood.call(0.16); words = T("The Night Snouts play in all the canteens now")
		"b_band:no": words = T("They wrote a sad song about you")
		"b_class:all": var gap := maxf(0.0, crew_wanted(si) - si.crew); si.crew += minf(40.0, gap); si.skill = maxf(0.2, si.skill - 0.03); mood.call(0.03); words = T("Forty students, forty selfies with a pig")
		"b_class:few": si.skill = minf(1.0, si.skill + 0.02); words = T("Two of them want to stay for good")
	if c.k == "b_lorry" and key == "back": words = T("The driver is not in a hurry any more")
	if c.k == "b_soy" and key == "no" and words == "": words = T("It was only a rumour")
	if c.k == "b_cam" and key == "no" and words == "": words = T("It was dust")
	g.now = {}; g.next = _gap_next(); if words: _say("ring_done", {"k": c.k, "key": key, "text": words, "cash": 0})
	return ""
func auto_answer() -> String:
	var c: Dictionary = s.ring.now; if not c.k.begins_with("b_"): return super()
	var rich: bool = s.money > co_reserve() + c.get("cost", 0) * 2.0
	return {"b_heat": "ice" if rich else "hose", "b_lorry": "wash" if rich else "back", "b_soy": "buy" if rich else "no", "b_home": "go", "b_lift": "firm" if rich else "crank", "b_smell": "ham" if rich else "no", "b_cam": "swab" if rich else "no", "b_shelf": "no", "b_band": "yes", "b_class": "few"}[c.k]

# ---------------------------------------------------------------- what can I do now, as the head of a company?
func secs_to(n: float) -> float:
	if not s.co.own or s.money >= n: return super(n)
	var each := maxf(co_profit(), 0.0) + maxf(home_profit(), 0.0); var x: float = (n - s.money) / each * 60.0 if each > 50.0 else -1.0; var y: float = super(n) if not home_run() else -1.0; return x if y < 0.0 else y if x < 0.0 else minf(x, y)
func moves() -> Array:
	var out: Array = super().filter(func(q): return q.id == "ring") if home_run() else super(); if not s.co.own: return out
	var add := func(id: String, rank: float, title: String, why: String, cost: float, act: Array, go := "", gain := "") -> void: out.append({"id": id, "rank": rank, "title": title, "why": why, "cost": cost, "act": act, "go": go, "gain": gain, "no": "", "can": pays(cost), "wait": 0.0 if pays(cost) else secs_to(cost)})
	if why_not_hand_over() == "": add.call("home", 0.5, T("Give the old farm a manager"), T("It runs itself from then on, and you run the company."), 0, ["home"])
	var c: Dictionary = s.co; if c.fever.get("known", false): add.call("fever", 0.2, T("Swine fever in %s") % site_name(site(c.fever.site)), T("Clear the sick floors before it reaches the next one."), 0, [], "site:%d" % c.fever.site)
	if s.riv.open: add.call("rivals", 1.6, T("Another company wants an answer"), matter_text(s.riv.open[0]).title, 0, [], "rivals")
	for o in c.orders.open:
		var g := order_groups(o); if g.ok and c.orders.mine.size() < D.ORDER.mine: add.call("order", 1.4, T("Take an order: %s pigs") % _th(o.n), T("%s. %s") % [order_name(o), D.ORDERS[o.k].wants], 0, ["order", o.id], "orders", "+" + _money(order_worth(o))); break
	var most := {}; var ripe := {}; var fresh := {}
	for si in c.sites:
		if treat_cost(si) > 0.0: add.call("treat", 0.8, T("Treat the sick pigs in %s") % site_name(si), T("Sick pigs grow a third slower, and some die."), treat_cost(si), ["treat", si.id])
		if si.found: add.call("odd", 2.4, T("Put %d thing%s right in %s") % [si.found.size(), "" if si.found.size() == 1 else T("s"), site_name(si)], D.ODD[si.found[0]], si.found.size() * D.ODD_COST, ["odd", si.id], "site:%d" % si.id)
		elif si.units and s.t - si.seen > 300.0 and not out.any(func(q): return q.id == "visit"): add.call("visit", 3.4, T("Have a look at the site in %s") % site_name(si), T("Nobody from the head office has been there for a while. People notice."), 0, [], "see:%d" % si.id)
		for u in si.units:
			for i in u.floors.size():
				var f: Dictionary = u.floors[i]; var n := floor_finds(u, i).size(); if n > most.get("n", 0): most = {"n": n, "si": si, "u": u, "i": i}
				if f.st == "grow" and f.get("hold", false) and f.kg > 104.0 and sale_advice().sell and ripe.is_empty(): ripe = {"si": si, "u": u, "i": i, "f": f}
				if f.use == "fat" and f.st in ["wash", "fill"] and not f.get("plan", {}) and fresh.is_empty(): fresh = {"si": si, "u": u, "i": i}
	if ripe: add.call("sell", 1.2, T("Sell %s pigs in %s") % [_th(int(ripe.f.n)), site_name(ripe.si)], T("The price will not get better soon."), 0, ["go_group", ripe.si.id, ripe.u.id, ripe.i], "", "+" + _money(group_forecast(ripe.si, ripe.u, ripe.f, {}, false).brings))
	if most: add.call("walk", 2.0, T("Walk onto a floor: %d pig%s need%s you") % [most.n, "" if most.n == 1 else T("s"), T("s|need") if most.n == 1 else ""], T("%s: %s") % [site_name(most.si), floor_name(most.si, most.u, most.i)], 0, [], "walk:%d:%d:%d" % [most.si.id, most.u.id, most.i])
	if fresh: add.call("group", 2.8, T("Choose how the next 1,000 pigs are raised"), T("%s: %s") % [site_name(fresh.si), floor_name(fresh.si, fresh.u, fresh.i)], 0, [], "unit:%d:%d" % [fresh.si.id, fresh.u.id])
	if c.ahead.is_empty() and s.market.price > D.MARKET.base * 1.08 and due_soon() > 500.0: add.call("ahead", 3.0, T("Fix today's price for %s pigs") % _th(int(due_soon())), T("Pork is dear now. For five minutes you get this price, whatever happens."), 0, ["ahead"], "money")
	var i := 0; var cheap := false
	for q in co_options():
		if i >= 3: break
		if q.kind == "mums" and not unit(site(q.arg[0]), q.arg[1]).floors.any(func(f): return f.use == "fat" and f.st in ["fill", "wash"]): continue
		if q.mins == INF or q.kind == "chief" and out.any(func(m): return m.id == "co" and m.act[1].kind == "chief"): continue
		add.call("co", 4.0 + i * 0.4 if q.kind != "chief" else 1.0, q.text, q.why, q.cost, ["co", q], "", T("+%s a minute") % _money(q.gain)); i += 1; cheap = cheap or q.cost <= s.money
	# Another way to grow: buy a rival, or make a friend who may sell one day
	var pool := busy_rivals().filter(func(k): return herd_share(k) <= D.RIV.share); pool.sort_custom(func(a, b): return rival_price(a) < rival_price(b))
	for k in pool:
		var why := why_not_buy(k)
		if why in ["", T("Not enough money")]: add.call("rival", 4.6, T("Buy %s") % D.RIVALS[k].name, T("%s pigs, and their buyers with them.") % _th(rival_pigs(k)), rival_price(k), ["rival", k], "", T("+%s a minute") % _money(rival_earns(k))); break
		if s.money > rival_price(k) and why_not_dinner(k) == "": add.call("dinner", 4.9, T("Invite %s to dinner") % D.RIVALS[k].boss, T("A friend may sell you the company one day."), dinner_cost(), ["dinner", k]); break
	if why_not_list() == "": add.call("list", 3.2, T("Go to the stock exchange"), T("Investors buy a part of your company, for %s.") % _money(co_value() * D.CO_LIST.share), 0, [], "money")
	if not cheap and s.money < 500000.0 and co_loan_max() - c.loan >= 20000.0: var n: float = minf(floorf((co_loan_max() - c.loan) / 10000.0) * 10000.0, 300000.0); add.call("co_loan", 5.6 if s.money > 0.0 else 0.9, T("Borrow %s from the bank") % _money(n), T("Enough for the next step. You pay it back when you like."), 0, ["co_loan", n], "money")
	out.sort_custom(func(x, y): return x.rank + (0.0 if x.can else 20.0 + (minf(900.0, x.wait) if x.wait >= 0.0 else 900.0) / 60.0) < y.rank + (0.0 if y.can else 20.0 + (minf(900.0, y.wait) if y.wait >= 0.0 else 900.0) / 60.0)); return out
func do_move(m: Dictionary) -> String:
	var a: Array = m.act; if a.is_empty(): return super(m)
	match a[0]:
		"home": return hand_over()
		"order": return take_order(a[1])
		"treat": return treat_site(a[1])
		"odd": return fix_odd(a[1])
		"go_group": return sell_group(a[1], a[2], a[3])
		"ahead": return sell_ahead(1.0)
		"co_loan": return co_borrow(a[1])
		"rival": return buy_rival(a[1])
		"dinner": return dinner(a[1])
		"co": var why := do_option(a[1]); _best_t = 0.0; return why
	return super(m)
func _auto_company() -> void:
	super(); if not s.co.own: return
	for o in s.co.orders.open.duplicate(): if o.stay < D.ORDER.stay - 25.0 and s.co.orders.mine.size() < D.ORDER.mine and order_groups(o, true).ok: take_order(o.id, true); break
func _auto_odd(si) -> void: if si.get("fixing", {}).is_empty() and s.t - si.get("shown", 0.0) > 30.0: teach_odd(si.id, si.found[0])
func visit(sid: int) -> Array:
	var new: Array = super(sid); if new: site(sid).shown = s.t
	return new
