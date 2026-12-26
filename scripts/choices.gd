extends "res://scripts/permits.gd"
## There is always something to do. The telephone brings a small decision every few minutes, and moves() lists every step forward there is right now,
## what it costs, and how long until you can pay for it.

var cr := RandomNumberGenerator.new()        # dice of its own, so a phone call never changes how your pigs grow
var _flow := []                              # [seconds, money]: what will be sold, soonest first
var _flow_t := -9.0

func _fill() -> void:
	super()
	if not s.has("ring"): s.ring = {}
	s.ring.merge({"now": {}, "next": D.RING.first, "n": 0, "past": [], "slow": {}, "cover": 0.0, "paid": 0})
	for w in s.staff: w.merge({"lent": 0.0})
	s.auto.merge({"calls": s.auto.all}); cr.seed = rng.seed ^ 0x2b7d

# ---------------------------------------------------------------- the telephone
func call_now() -> Dictionary: return s.ring.now
func _fever_near() -> bool: return s.care.shut or not s.care.plague.is_empty()
func _own_pigs(from := 0.0) -> Array: return s.pigs.filter(func(p): return p.kind == "pig" and not guest(p) and not p.mum and not p.sale and not p.away and not p.out and p.ill == "" and weight(p) >= from)
func _idle_helper():
	var best = null; for w in s.staff: if not w.you and not w.has("vet") and not off_sick(w) and w.get("lent", 0.0) <= s.t and w.get("apart", 0.0) <= s.t and (best == null or w.busy < best.busy): best = w
	return best
## Who has a reason to ring. Gives the facts of the call, or nothing.
func _ring(k: String) -> Dictionary:
	var big: bool = s.mode == "modern"; var pigs := herd()
	match k:
		"brewer":
			var n := mini(room_in_store(), clampi(int(pigs * 0.5), 15, 120)); if n >= 12: return {"n": n, "cost": maxi(20, int(n * sack_price() * 0.35)), "few": maxi(5, n / 6)}
		"wedding": if _own_pigs(60.0).size() >= 3 and not s.deals.any(func(d): return d.buyer == "wedding"): var o := _offer("wedding", 100, _dear()); o.want = 3; o.days = 60.0; return {"deal": o}
		"school": if pigs >= 6 and not _fever_near(): return {"cash": 70 if big else 35}
		"melon": if pigs >= 10 and not has_permit("green"): return {"cash": clampi(int(pigs * 0.9), 25, 380)}
		"break":
			if _fever_near() or s.t < 200.0: return {}
			var r = null; for q in raise_rooms(): r = q; break
			if r == null: for q in rooms_of("grow"): if space_for(q, main_breed()) >= 4 and not _hosts.has(q.id): r = q
			if r == null: return {}
			var n := mini(space_for(r, main_breed()), 24 if big else 8); if n >= 4: return {"room": r.id, "n": n, "cost": int(stock_cost(main_breed(), D.PRICE_YOUNG) * n * 0.6)}
		"power": if s.temp > 18.0 and (big or rooms_of("grow").size() > 1): var n: int = barns().reduce(func(c, r): return c + r.w * r.h, 0) if big else 60; return {"cash": clampi(int(n * 0.7), 40, 260)}
		"star": if pigs >= 8 and not _fever_near(): return {}.merged({"good": star_ready()})
		"hand": if (_idle_helper() != null or s.staff.size() == 1) and not rival("hill").own and rival("hill").bust <= 0.0 and s.done.has("hire"): return {"cash": 190 if big else 95}
		"student": var ill: int = s.pigs.filter(func(p): return p.ill and p.ill != "asf" and not p.hid).size(); if ill >= 2 and not _fever_near(): return {"n": mini(ill, 6), "cash": 60}
		"cover": if pigs >= 20 and s.care.plague.is_empty() and s.ring.cover < s.t: var n := 0.0; for p in s.pigs: n += price(p) if p.kind == "pig" else 0.0; if n > 2000.0: return {"cost": int(snappedf(n * 0.012, 5.0))}
		"film": if pigs >= 6 and not _fever_near(): return {"cash": 260 if big else 120}
		"bank": if s.loan >= 600.0 and s.money > 900.0: var n := int(snappedf(minf(s.loan, s.money * 0.4), 50.0)); if n >= 200: return {"n": n, "off": int(n * 0.1)}
		"scales":
			var list := _own_pigs(45.0); if list.is_empty(): return {}
			var p = list[cr.randi() % list.size()]; var kg := roundi(real_kg(p)); var gap := maxi(6, int(kg * 0.11)); var at := cr.randi() % 3
			return {"pig": p.id, "name": p.name, "kg": kg, "picks": range(3).map(func(i): return kg + (i - at) * gap), "cash": 90 if big else 45}
	return {}
func star_ready() -> bool: return care_now().score >= 0.62 and faults().filter(func(q): return q.part == "clean").size() <= 1
func _tick_ring(dt: float) -> void:
	var g: Dictionary = s.ring
	if g.slow: g.slow.left -= dt; if g.slow.left <= 0.0: g.slow = {}; _say("ring_over", {"k": "power"})
	if g.now:
		g.now.left -= dt; if g.now.left <= 0.0: g.now = {}; g.next = _gap_next()
	else:
		g.next -= dt; if g.next > 0.0 or _ring_quiet(): return
		var pool: Array = _callers().filter(func(k): return not g.past.has(k))
		for i in pool.size(): var j := cr.randi_range(i, pool.size() - 1); var x = pool[i]; pool[i] = pool[j]; pool[j] = x
		for k in pool:
			var d := _ring(k); if d.is_empty(): continue
			d.merge({"k": k, "id": _id(), "left": D.RING.left}); g.now = d; g.n += 1; g.past.append(k); if g.past.size() > 7: g.past.pop_front()
			_say("ring", {"id": d.id, "k": k}); return
		g.next = 20.0
## You do not pick up. They hang up, and nothing else happens.
func let_ring() -> void: s.ring.now = {}; s.ring.next = _gap_next()
func _callers() -> Array: return D.RINGS.keys()
func _ring_quiet() -> bool: return true if herd() < 4 or s.care.ask or s.vet.dealer else false
func ring_who(c: Dictionary) -> String: return D.RINGS[c.k].who
func ring_line(c: Dictionary) -> String: return D.RINGS[c.k].line
func _gap_next() -> float: return cr.randf_range(D.RING.gap[0], D.RING.gap[1])
## What you can answer: [{"key", "text", "note", "why"}]. The last one is always free.
func call_options() -> Array:
	var c: Dictionary = s.ring.now; var out := []; if c.is_empty(): return out
	var add := func(key: String, words: String, note: String, cost := 0) -> void: out.append({"key": key, "text": words, "note": note, "why": "" if pays(cost) else T("Not enough money")})
	var m := func(n) -> String: return _money(n)
	match c.k:
		"brewer":
			add.call("buy", T("Take %d sacks, %s") % [c.n, m.call(c.cost)], T("A third of the usual price."), c.cost); add.call("swap", T("Swap some muck for %d sacks") % c.few, T("Costs nothing.")); add.call("no", T("No, thank you"), "")
		"wedding":
			add.call("yes", T("Of course. Three pigs"), T("$%.2f a kilo, within five minutes. No fine if you are late.") % c.deal.price); add.call("ham", T("Send a ham instead, %s") % m.call(ham_cost()), T("The village will talk about it for weeks."), ham_cost()); add.call("no", T("Wish them luck"), "")
		"school":
			add.call("in", T("Let them all in"), T("The village loves it. The pigs find it loud.")); add.call("fee", T("Sell tickets, %s") % m.call(c.cash), T("The teacher sighs, and pays.")); add.call("no", T("Not today"), "")
		"melon":
			add.call("sell", T("Sell a load, %s") % m.call(c.cash), T("Money for muck.")); add.call("gift", T("Give it away"), T("The village likes you more.")); add.call("no", T("Not today"), "")
		"break":
			add.call("buy", T("Buy %d pigs, %s") % [c.n, m.call(c.cost)], T("Four tenths off. They go to your empty places."), c.cost); add.call("push", T("Help him push"), T("Costs nothing. People will hear about it.")); add.call("no", T("Wish him luck"), "")
		"power":
			add.call("half", T("Half the fans, %s") % m.call(c.cash), T("Pigs grow a tenth slower for two minutes.")); add.call("all", T("All of them, %s") % m.call(int(c.cash * 2.2)), T("Pigs grow a third slower for two minutes.")); add.call("no", T("Keep the fans on"), "")
		"star":
			add.call("now", T("Come right in"), T("Your barns look good today. Your good name goes up.") if star_ready() else T("Your barns look dirty today. That could go wrong.")); add.call("sweep", T("Sweep first, %s") % m.call(60), T("A sure thing, and half as famous."), 60); add.call("no", T("No cameras"), "")
		"hand":
			var w = _idle_helper(); add.call("send", T("Send %s, %s") % [w.name, m.call(c.cash)] if w else T("Go yourself, %s") % m.call(c.cash), T("Back in two and a half minutes. Your own farm has two hands less.")); add.call("no", T("We need everybody here"), "")
		"student":
			add.call("yes", T("Let her treat %d pigs") % c.n, T("Costs nothing, and uses none of your medicine.")); add.call("teach", T("Teach the whole class, %s") % m.call(c.cash), T("They pay you. The pigs stay ill.")); add.call("no", T("Not today"), "")
		"cover":
			add.call("yes", T("Insure them, %s") % m.call(c.cost), T("For ten minutes you get 60% of the price of every pig that dies."), c.cost); add.call("no", T("Trust your luck"), "")
		"film":
			add.call("yes", T("Rent them the yard, %s") % m.call(c.cash), T("It gets loud. The pigs are not amused.")); add.call("extras", T("With pigs in it, %s") % m.call(int(c.cash * 1.8)), T("The pigs hate it. One of them becomes famous.")); add.call("no", T("Quiet, please"), "")
		"bank":
			add.call("pay", T("Pay back %s") % m.call(c.n), T("They forget another %s.") % m.call(c.off), c.n); add.call("no", T("Not now"), "")
		"scales":
			for kg in c.picks: add.call("kg:%d" % kg, T("%s weighs %d kg") % [c.name, kg], T("If you are right, you win %s.") % m.call(c.cash) if kg == c.picks[-1] else "")
			add.call("no", T("I never bet"), "")
	return out
func answer_call(key: String) -> String:
	var g: Dictionary = s.ring; var c: Dictionary = g.now; if c.is_empty(): return T("They have hung up")
	for q in call_options(): if q.key == key and q.why: return q.why
	var got := 0; var words := ""; var pay := func(n: int) -> void: _earn(n, "calls")
	match c.k + ":" + key.get_slice(":", 0):
		"brewer:buy": _pay(c.cost, "feed"); s.sacks = minf(store_max(), s.sacks + c.n); words = T("%d sacks of warm barley. The pigs are singing") % c.n
		"brewer:swap": s.sacks = minf(store_max(), s.sacks + c.few); words = T("%d sacks for a cart of muck. Everybody thinks they won") % c.few
		"wedding:yes": var d: Dictionary = c.deal; d.due = s.day + d.days; s.deals.append(d); words = T("Three pigs for the wedding. Send them from Sell, or let your team do it")
		"wedding:ham": _pay(ham_cost(), "village"); s.care.village = minf(100.0, s.care.village + 14.0); words = T("The ham got its own table at the wedding")
		"school:in": s.care.village = minf(100.0, s.care.village + 8.0); _rep(1.5); _moods(-0.05); _contact("visitor"); words = T("Thirty children, one pig sneezed on. The village loves you")
		"school:fee": got = c.cash; s.care.village = minf(100.0, s.care.village + 1.0); _contact("visitor"); words = T("The children paid in very small coins")
		"melon:sell": got = c.cash; words = T("The melons will be enormous")
		"melon:gift": s.care.village = minf(100.0, s.care.village + 9.0); words = T("You were promised the first melon")
		"break:buy":
			var full := stock_cost(main_breed(), D.PRICE_YOUNG) * int(c.n); s.money += full - c.cost; var why := buy_pigs(main_breed(), false, c.n, c.room)
			if why: s.money -= full - c.cost; return why
			s.stats.spent -= full - c.cost; s.books.out.pigs = s.books.out.get("pigs", 0.0) - (full - c.cost); words = T("%d young pigs walk in. The lorry stays where it is") % c.n
		"break:push": _rep(3.0); words = T("It started on the third push. Everybody in the valley knows your name")
		"power:half": got = c.cash; g.slow = {"left": 120.0, "k": 0.90}; words = T("Half the fans are off")
		"power:all": got = int(c.cash * 2.2); g.slow = {"left": 120.0, "k": 0.67}; words = T("All the fans are off. The pigs are looking at you")
		"star:now": var fine := star_ready(); _rep(6.0 if fine else -3.0); _contact("visitor"); words = T("Two million people like your pigs. Your good name goes up") if fine else T("Two million people saw the muck. Your good name goes down"); if fine: s.offer_t = minf(s.offer_t, 5.0)
		"star:sweep": _pay(60, "care"); tidy_all(); _rep(3.0); _contact("visitor"); words = T("One very clean pig became very famous")
		"hand:send":
			var w = _idle_helper(); if w == null: w = s.staff[0]
			_drop_job(w); w.lent = s.t + 150.0; w.path = []; w.goal = null; got = c.cash; rival("hill").like = minf(1.0, rival("hill").like + 0.06); words = T("%s is on the way to Crooked Hill") % w.name
		"student:yes":
			var n := 0; for p in s.pigs: if n < c.n and p.ill and not p.ill in ["asf", "fmd"] and not p.hid: p.ill = ""; p.ill_t = 0.0; p.dies = false; p.hp = maxf(p.hp, 70.0); p.safe = s.t + 60.0; n += 1
			_contact("visitor"); words = T("%d pigs are better, and so is the student") % n
		"student:teach": got = c.cash; _rep(1.0); words = T("Thirty students now know which end bites")
		"cover:yes": _pay(c.cost, "care"); g.cover = s.t + 600.0; words = T("Your pigs are insured for ten minutes")
		"film:yes": got = c.cash; _moods(-0.10); _contact("visitor"); words = T("The car chase took nine tries")
		"film:extras": got = int(c.cash * 1.8); _moods(-0.22); _contact("visitor"); words = T("A pig ate the script. They kept it in the film")
		"bank:pay": s.money -= c.n; s.loan = maxf(0.0, s.loan - c.n - c.off); words = T("The bank forgot %s") % _money(c.off)
		"scales:kg":
			var right: bool = int(key.get_slice(":", 1)) == c.kg; got = c.cash if right else 0; if right: _rep(1.0)
			words = T("Right! %d kg, to the kilo") % c.kg if right else T("Not quite. %s weighs %d kg") % [c.name, c.kg]
	if got: pay.call(got); g.paid += got
	g.now = {}; g.next = _gap_next(); if words: _say("ring_done", {"k": c.k, "key": key, "text": words, "cash": got})
	return ""
func _moods(n: float) -> void: for p in s.pigs: p.mood = clampf(p.mood + n, 0.0, 1.0)
func growth_rate(p, r) -> float: return super(p, r) * (s.ring.slow.k if s.get("ring", {}).get("slow", {}) else 1.0)
func catch_up(seconds: float) -> Dictionary:
	var was: float = s.t; var on := covered(); var out := super(seconds); if on: s.ring.cover += s.t - was
	return out
func covered() -> bool: return s.ring.cover > s.t
func _lose(p, piglet := false) -> void:
	if covered() and not guest(p) and not p.has("gone") and not p.mum and not piglet:
		var ill: String = p.ill; p.ill = ""; var n := int(price(p) * 0.6) if p.kind == "pig" else 150; p.ill = ill; _earn(n, "insurance")
	super(p, piglet)
## Somebody who helps out on another farm walks to the road and is gone for a while.
func lent(w) -> bool: return w.get("lent", 0.0) > s.t
func _tick_person(w, dt: float) -> void:
	if not lent(w): super(w, dt); return
	if w.held: return
	w.moving = false; w.job = null; w.carry = ""; w.busy = lerpf(w.busy, 1.0, minf(1.0, dt / 60.0)); if not w.you: _pay(w.wage * D.PAY[s.pay].wage * dt / 60.0, "wages")
	_go(w, Vector2(0.5, D.H + 1.5), dt, 3.6); w.gone_out = Vector2(w.x, w.y).distance_to(Vector2(0.5, D.H + 1.5)) < 0.8
func inside(w) -> bool: return super(w) or lent(w) and w.get("gone_out", false)

# ---------------------------------------------------------------- what can I do now?
## What is free can always be done, even with less than nothing in the bank.
func pays(cost: float) -> bool: return cost <= 0.0 or s.money >= cost
## Seconds until there is this much money, from what is growing in the barns. -1 when nothing in them is enough.
func secs_to(n: float) -> float:
	if s.money >= n: return 0.0
	if absf(s.t - _flow_t) > 2.0:
		_flow_t = s.t; _flow = []; var full: float = 115.0 * s.market.price * 0.92 * _mark_rate()
		for p in s.pigs:
			if p.kind != "pig" or p.mum or p.sale: continue
			var x := seconds_to_ready(p); if x == INF: continue
			_flow.append([x, _job_of(p).fee * 0.7 if guest(p) else full * bulk(p) * p.meat * (0.75 if s.tab > 0.0 else 1.0) * (0.85 if s.loan > 0.0 else 1.0)])
		_flow.sort_custom(func(a, b): return a[0] < b[0])
	var have: float = s.money; var cost := burn() / 60.0
	for q in _flow: have += q[1]; if have - cost * q[0] >= n: return maxf(3.0, q[0])
	return -1.0
## Every step forward, the best first: [{"id", "title", "why", "cost", "gain", "can", "wait", "act", "go"}].
## "act" is a call do_move() makes for you. "go" is the menu to open when there is something to choose.
func moves() -> Array:
	# Good advice leaves money for feed and wages: a little before something that brings pigs, more before something that only helps later.
	var bread := maxf(0.0, burn()) * D.KEEP.pigs; var later := maxf(bread, reserve() * D.KEEP.later)
	var out := []; var add := func(id: String, rank: float, title: String, why: String, cost: float, act: Array, go := "", no := "", gain := "") -> void:
		var keep: float = 0.0 if cost <= 0.0 or id in ["group", "mate", "hire"] else bread if id in ["plan", "more", "sow", "vaccine"] else later; var thin: bool = pays(cost) and s.money - cost < keep
		out.append({"id": id, "rank": rank, "title": title, "why": T("First keep %s for feed and wages.") % _money(keep) if thin else why, "cost": cost, "act": act, "go": go, "gain": gain, "no": no if no != T("Not enough money") else "", "can": pays(cost + keep) and no == "", "wait": 0.0 if pays(cost + keep) else secs_to(cost + keep)})
	var b := main_breed(); var big := modern()
	if s.ring.now: add.call("ring", 0.0, T("The phone is ringing"), T("%s. One answer costs nothing.") % ring_who(s.ring.now), 0, [], "call")
	# Pigs to sell, promises to make, mothers who wait
	var ripe: Array = s.pigs.filter(func(p): return ready(p) and not p.sale)
	if ripe.size() >= 2 and s.auto.sell == "off": add.call("sell", 1.0, T("Sell %d pigs") % ripe.size(), T("They are ready, and eat every day they stay."), 0, ["sell"], "", stopped(), "+" + _money(ripe.reduce(func(n, p): return n + price(p), 0)))
	if s.deals.size() < D.MAX_DEALS and not s.auto.sign: for i in s.offers.size(): var o = s.offers[i]; if o.price >= s.market.price * 0.97 and deal_forecast(o) >= o.want: add.call("deal", 2.0, T("Sign a contract: %s") % D.BUYERS[o.buyer].name, T("%d pigs at $%.2f a kilo. You will have them in time.") % [o.want, o.price], 0, ["deal", o.id], "", "", T("%d%% more than today") % roundi((o.price / s.market.price - 1.0) * 100.0) if o.price > s.market.price * 1.03 else ""); break
	var wait: Array = s.pigs.filter(func(p): return p.kind == "sow" and p.st == "ready" and p.order.is_empty() and p.ill == "" and not p.away)
	if wait and s.auto.mate == "off": add.call("mate", 2.5, T("Find a father for %d mother%s") % [wait.size(), "" if wait.size() == 1 else T("s")], T("Every day they wait is a litter later."), mate_cost(best_father(b), false), [], "mate")
	# Work that piles up makes pigs ill, and that costs more than any wage
	if short_handed() and s.applicants and not s.auto.hire: add.call("hire", 1.2, T("Hire one more helper"), T("The work piles up, and pigs fall ill in dirty pens."), hire_bill(), ["hire"], "people")
	# Pigs that need not have been ill
	var jab := vaccine_advice()
	if jab: add.call("vaccine", 2.8, T("Vaccinate against %s") % low(D.ILLS[jab.ill].short), T("%d pigs caught it lately. From now on new pigs get the vaccine too.") % jab.n, jab.cost, ["vaccine", jab.ill, jab.tier], "vet")
	# An empty barn earns nothing
	var rooms := raise_rooms(); var kept: bool = _wait_for.has("finish")
	if rooms and not kept:
		var r: Dictionary = rooms[0]; var n := space_for(r, b); var bill: float = stock_cost(b, D.PRICE_YOUNG) * n; var few := maxi(4, mini(8, n)) if r.kind == "grow" else n; bill = stock_cost(b, D.PRICE_YOUNG) * few
		add.call("group", 3.0 if s.money > bill + burn() * 3.0 else 6.0, T("Fill your empty barn with %d young pigs") % few if r.kind == "finish" else T("Buy %d young pigs for an empty pen") % few, T("Ready to sell in about 9 minutes."), bill, ["group", r.id, few], "", _closed(few))
		if s.raise.offers:
			var o = s.raise.offers[-1] if s.money < bill else s.raise.offers[0]; add.call("raise", 3.4 if s.money > bill + burn() * 3.0 else 1.4, T("Raise %d pigs for %s") % [raise_n(o, r), rival_name(o.k)], T("They bring pigs and feed. Ready in about %d minutes, and it costs you nothing.") % ceili(raise_secs(o, r) / 60.0), 0, ["raise", o.id, r.id], "raise", _closed(raise_n(o, r)), T("%s now, %s in all") % [_money(raise_first(o, r)), _money(raise_fee(o, r))])
	# The farm plan
	var list := plan_steps(); var full := false
	for i in list.size():
		var q = list[i]; if q.done or q.kind == "tech" and s.research or q.kind == "plant" and not plot_open() or _plan_waits(q): continue
		if q.kind == "room" and _no_room(q.arg[0], Vector2i(q.arg[1][0], q.arg[1][1])): full = true; continue
		add.call("plan", 4.0, q.text + (T(" (%d of %d)") % [q.have, q.want] if q.want > 1 else ""), q.why, q.cost, ["plan", i], "plan"); break
	# More land, and better barns for what you have
	var z := Vector2i(8, 6) if big else Vector2i(D.PLANS[b].size[0], D.PLANS[b].size[1]); var kind := "finish" if big else "grow"; var no_spot := _no_room(kind, z)
	if not full and not no_spot and list.all(func(q): return q.done or q.kind != "room"): add.call("more", 5.0, T("Build one more %s") % low(D.ROOMS[kind].name), T("There is still room for it."), build_cost(kind, Rect2i(Vector2i.ZERO, z)), ["build", kind, z.x, z.y])
	for k in D.GROUND_ORDER:
		if has_land(k):
			if can_sow(k) and s.land[k].crop == "": var c := best_crop(k); add.call("sow", 3.8, T("Sow %s on %s") % [low(D.CROPS[c].name), low(D.GROUND[k].name)], T("Ready in %d minutes.") % int(D.CROPS[c].mins), crop_cost(k, c), ["sow", k, c], "land", "", _harvest_word(harvest_of(k, c)))
			continue
		if out.any(func(q): return q.id == "land"): continue
		if D.GROUND[k].barns and not (no_spot or full): continue
		add.call("land", 4.5 if no_spot or full else 7.5, T("Rent %s") % low(D.GROUND[k].name) if s.money < land_price(k) else T("Buy %s") % low(D.GROUND[k].name), D.GROUND[k].text, land_price(k) if s.money >= land_price(k) else land_deposit(k), ["land", k, "own" if s.money >= land_price(k) else "rent"], "land")
	var best = null; for r in s.rooms: if not next_level(r).is_empty() and (next_level(r).tech == "" or s.tech.has(next_level(r).tech)) and (r.kind in D.GROWERS or r.kind in D.MUMS or no_spot) and (best == null or upgrade_cost(r) < upgrade_cost(best)): best = r
	if best: add.call("upgrade", 5.2 if no_spot or full else 7.0, T("Upgrade a barn: %s") % low(next_level(best).name), next_level(best).text, upgrade_cost(best), ["upgrade", best.id])
	# Permits
	var near := ""; var miss := 99
	for k in D.PERMIT_ORDER: if k != "meat" and not has_permit(k) and not permit_waits(k): var n := permit_left(k); if n < miss: miss = n; near = k      # the meat licence is a step of its own: the factory
	if near:
		var left: Array = permit_needs(near).filter(func(q): return not q.ok); if left: left.sort_custom(_easier)
		var todo: String = low(left[0].text) if left else T("ask the office"); var bill: float = left[0].cost if left else permit_fee(near)
		add.call("permit", 5.6 if miss else 3.2, T("%s: %s") % [D.PERMITS[near].name, todo], T("%d thing%s to go. %s") % [miss, "" if miss == 1 else T("s"), D.PERMITS[near].opens] if miss else D.PERMITS[near].opens, bill, ["permit", near], "permits")
	# New machines, the factory, the company
	if s.research.is_empty() and not rooms_of("office").is_empty() and not out.any(func(q): return q.id == "plan" and list[q.act[1]].kind == "tech"):
		var pick := ""; for t in D.TECH_ORDER: if not s.tech.has(t) and missing(t).is_empty() and not (D.TECH[t].has("plant") and not s.plant.open) and not (big and t in D.TECH_VILLAGE) and (pick == "" or D.TECH[t].cost < D.TECH[pick].cost): pick = t
		if pick: add.call("tech", 6.4, T("Research %s") % low(D.TECH[pick].name), D.TECH[pick].text, D.TECH[pick].cost, ["tech", pick], "tech")
	if plot_open() and not s.plant.open and s.plant.check <= 0.0: add.call("plant", 6.0, T("Open your own meat factory"), T("A pig then brings more than it does alive."), plant_start_cost(), ["plant"], "plant")
	if firm_open() and not s.co.own: add.call("company", 6.1, T("Found a pig company"), T("Six-storey buildings, in every province."), D.HQ[0].cost, [], "company")
	# What the pigs eat
	if not s.auto.mix: for a in feed_advice().slice(0, 1): add.call("feed", 4.2 if advice_cost(a) == 0.0 else 5.4, advice_text(a), T("Worth about %s a month.") % _money(a.save), advice_cost(a), ["feed", a], "feed")
	# When the purse is empty
	if tight() and loan_room() >= 500: add.call("loan", 1.5, T("Borrow %s from the bank") % _money(loan_need()), T("The money runs out before your pigs are ready. You pay it back out of what you sell."), 0, ["loan"], "money")
	# Whoever can pay for nothing at all can still work for somebody else
	if can_lend() and not out.any(func(q): return q.can and q.id != "ring"): add.call("lend", 9.0, T("Lend a hand on another farm"), T("Back in a minute and a half. Your own farm has two hands less."), 0, ["lend"], "", "", "+" + _money(D.LEND[s.mode]))
	out.sort_custom(func(x, y): return x.rank + (0.0 if x.can else 20.0 + (minf(900.0, x.wait) if x.wait >= 0.0 else 900.0) / 60.0) < y.rank + (0.0 if y.can else 20.0 + (minf(900.0, y.wait) if y.wait >= 0.0 else 900.0) / 60.0)); return out
func hire_bill() -> float:
	var top = null; for a in s.applicants: if top == null or _worth(a) > _worth(top): top = a
	return top.wage * 3.0 if top else 0.0
func short_handed() -> bool: return s.backlog > 1.2 and s.staff.size() < 12
func can_lend() -> bool: return s.backlog < 0.6 and not s.staff.any(lent) and not _fever_near() and (_idle_helper() != null or s.staff.size() == 1)
func _lend() -> String:
	if not can_lend(): return T("We need everybody here")
	var w = _idle_helper(); if w == null: w = s.staff[0]
	_drop_job(w); w.lent = s.t + D.LEND.secs; w.path = []; w.goal = null; _earn(D.LEND[s.mode], "calls")
	_say("ring_done", {"k": "lend", "key": "", "text": T("%s: off to help on another farm") % w.name, "cash": D.LEND[s.mode]}); return ""
## Steps of the plan that wait for something else first, usually for technology.
func _plan_waits(q: Dictionary) -> bool:
	match q.kind:
		"tech": return rooms_of("office").is_empty() or not missing(q.arg).is_empty()
		"upgrade": return not s.rooms.any(func(r): return r.kind == q.arg and r.level == 1 and (next_level(r).tech == "" or s.tech.has(next_level(r).tech)))
		"gear": return D.ITEMS[q.arg[1]].has("tech") and not s.tech.has(D.ITEMS[q.arg[1]].tech)
		"hire": return s.applicants.is_empty()
		"pigs", "group", "mothers": return _closed(1) != ""      # nobody brings pigs to a closed farm
		"sow": return _closed(1) != "" and rooms_of("mother").any(func(r): return space(r) > 0)
		"surgeon": return s.vet.doctors.is_empty()
		"room": return D.ROOMS[q.arg[0]].has("tech") and not s.tech.has(D.ROOMS[q.arg[0]].tech)
	return false
func best_crop(k: String) -> String:
	var top: String = D.CROP_ORDER[0]; for c in D.CROP_ORDER: if crop_gain(k, c) > crop_gain(k, top): top = c
	return top
func _harvest_word(h: Dictionary) -> String: return T("%d sacks") % h.sacks if h.sacks else "+" + _money(h.cash)
var _room_for := {}
var _room_sig := ""
## True when a barn of this size fits nowhere on your land. Looked up again only when something is built, or land comes or goes.
func _no_room(kind: String, z: Vector2i) -> bool:
	var sig := "%d %s" % [s.rooms.reduce(func(n, r): return n * 31 % 1000003 + r.id, 7), s.land.keys()]; if sig != _room_sig: _room_sig = sig; _room_for = {}
	var k := "%s%s" % [kind, z]
	if not _room_for.has(k): var keep: float = s.money; s.money = 1.0e9; _room_for[k] = auto_place(kind, z).size.x == 0; s.money = keep
	return _room_for[k]
## The vaccine that would have helped most lately, if you do not give it yet: {"ill", "tier", "n", "cost"}.
func vaccine_advice() -> Dictionary:
	var had := {}; var best := {}
	for o in s.sick.open: if o.seen: had[o.ill] = had.get(o.ill, 0) + known(o)
	for q in s.sick.past: if s.t - q.t - q.secs < D.VACCINE_ADVICE.back: had[q.ill] = had.get(q.ill, 0) + q.n
	for ill in had:
		if had[ill] < D.VACCINE_ADVICE.cases or had[ill] <= best.get("n", 0): continue
		if s.shots.has(ill):
			if not s.shots[ill] and shot_bill(ill) > 0: best = {"ill": ill, "tier": "", "n": had[ill], "cost": shot_bill(ill)}
			continue
		var tier := vaccine_for(ill); if tier == "" or D.VACCINES[tier].vet and rooms_of("vet").is_empty() or s.auto.vacc != "off" and ill in D.VACCINES[s.auto.vacc].covers: continue
		var many: int = s.rooms.reduce(func(n, r): return n + to_vaccinate(r.id, tier).size(), 0); if many: best = {"ill": ill, "tier": tier, "n": had[ill], "cost": many * jab_cost(tier)}
	return best
## Everybody here gets it now, and every new pig from now on.
func start_vaccine(ill: String, tier: String) -> String:
	if tier == "": set_shot(ill, true); return ""
	s.auto.vacc = tier; for r in s.rooms: if to_vaccinate(r.id, tier): order_vaccine(r.id, tier, false)
	return ""
func do_move(m: Dictionary) -> String:
	var a: Array = m.act; if a.is_empty(): return T("Nothing to do")
	match a[0]:
		"sell": return sell(s.pigs.filter(func(p): return ready(p) and not p.sale).map(func(p): return p.id))
		"deal": for i in s.offers.size(): if s.offers[i].id == a[1]: return sign_deal(i)
		"group": var r = room(a[1]); return T("Already gone") if r == null else buy_group(main_breed(), r.id) if r.kind == "finish" else buy_pigs(main_breed(), false, mini(a[2], space_for(r, main_breed())), r.id)
		"raise": return take_in(a[1], a[2])
		"plan": return do_step(a[1])
		"build": return auto_build(a[1], Vector2i(a[2], a[3]))
		"sow": return sow(a[1], a[2])
		"land": return take_land(a[1], a[2])
		"upgrade": return upgrade(a[1])
		"tech": return research(a[1])
		"plant": return start_plant()
		"loan": return borrow(loan_need())
		"feed": return take_advice(a[1])
		"vaccine": return start_vaccine(a[1], a[2])
		"lend": return _lend()
		"hire": return _hire_best()
		"permit":
			var left: Array = permit_needs(a[1]).filter(func(q): return not q.ok); if left.is_empty(): return ask_permit(a[1])
			left.sort_custom(_easier); return permit_step(left[0].do)
	return T("That offer has gone")
## Things a click cannot settle: somebody has to look at them first.
func move_needs_menu(m: Dictionary) -> bool: return m.act.is_empty() or m.act[0] == "permit" and permit_left(m.act[1]) > 0 and permit_needs(m.act[1]).all(func(q): return q.ok or q.do == "care")
## The cheapest step first, and last the ones that only good care can put right.
func _easier(x, y) -> bool: return x.cost + (1.0e9 if x.do == "care" else 0.0) < y.cost + (1.0e9 if y.do == "care" else 0.0)

# ---------------------------------------------------------------- the manager
func _tick_business(dt: float) -> void:
	if not _mild: _tick_ring(dt)
	super(dt)
func _autopilot() -> void:
	super()
	if s.auto.get("calls", false) and s.ring.now and s.ring.now.left < D.RING.left - 6.0: _auto_call()
func auto_answer() -> String:
	var c: Dictionary = s.ring.now; var spare: float = s.money - reserve()
	match c.k:
		"brewer": return "buy" if s.money > c.cost + 150.0 else "swap"
		"wedding": return "yes"
		"school": return "in"
		"melon": return "gift" if s.care.village < 45.0 else "sell"
		"break": return "buy" if spare > c.cost and not _wait_for.has("finish") else "push"
		"power": return "half"
		"star": return "now" if star_ready() else "sweep" if s.money > 200.0 else "no"
		"hand": return "send" if s.staff.size() >= 4 and s.backlog < 0.6 else "no"
		"student": return "yes"
		"film": return "yes"
		"bank": return "pay" if spare > c.n else "no"
		"scales":
			var kg: float = seen_kg(pig(c.pig)) if pig(c.pig) else c.kg; var top: int = c.picks[0]; for q in c.picks: if absf(q - kg) < absf(top - kg): top = q
			return "kg:%d" % top
	return "no"
func _auto_call() -> void: if answer_call(auto_answer()) != "": answer_call("no")
func run_all(on: bool) -> void: super(on); s.auto["calls"] = on

# ---------------------------------------------------------------- for the players in tests/walls.gd
## Every new step forward, and what stands in its way.
func more_choices() -> Array:
	var out := []
	for m in moves():
		if m.id in ["sell", "deal", "mate", "group", "plan", "upgrade", "tech", "plant", "company", "home"]: continue
		out.append(["call" if m.id == "ring" else m.id, "" if m.can else "goal" if m.no else "money"])
	return out
## What costs nothing: the telephone, pigs of another company in a barn that stands empty, and a day of work for somebody else.
func play_free() -> bool:
	if s.ring.now: _auto_call(); return true
	for m in moves(): if m.id in ["raise", "lend"] and m.can and do_move(m) == "": return true
	return false
## Takes the best step that leaves enough money.
func play_more(keep: float) -> bool:
	for m in moves():
		if not m.can or m.id in ["ring", "loan", "sell", "deal", "mate", "group", "plan", "lend", "home"] or m.cost > 0 and s.money < m.cost + keep: continue
		if do_move(m) == "": return true
	return false
