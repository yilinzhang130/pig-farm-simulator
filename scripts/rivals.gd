extends "res://scripts/company.gd"
## Six rival companies that want the same buyers, land and people. They build in booms, get into trouble in slumps, and come to you with matters that need an answer.
## Everything lives in s.riv. A rival is a number of floors in each region, how much money it has (0 to 1), and how much it likes you (0 to 1).
## Nothing here is an exact moment: every countdown is a number of seconds left, so all of it waits while the player is away.

var rr := RandomNumberGenerator.new()        # dice of its own, so rivals never change how your pigs grow
var _riv_t := 0.0
var _riv_owe := 0.0
var _fit := {}                               # region -> how much its buyers still want, 1 is the usual
var _rank_t := 0.0

func _fill() -> void:
	super()
	if not s.has("riv"): s.riv = {}
	var v: Dictionary = s.riv
	v.merge({"co": {}, "open": [], "next": D.RIV.first, "tender": {}, "war": {}, "deal": {}, "cut": {}, "pact": 0.0, "probe": {}, "land": {}, "hold": {}, "swaps": 0, "show": {}, "news": [], "place": 0, "last": "", "wait": {},
		"n": {"tenders": 0, "missed": 0, "auctions": 0, "bought": 0, "ribbons": 0, "poached": 0, "lost": 0, "fines": 0.0}})
	for k in D.RIVAL_ORDER: if not v.co.has(k): var q = D.RIVALS[k]; v.co[k] = {"at": q.at.duplicate(), "h": q.h, "like": q.like, "own": false, "bust": 0.0, "dinner": 0.0, "hire": 0.0, "swap": false}
	s.auto.merge({"rivals": s.auto.all}); rr.seed = rng.seed ^ 0x51f3; _room_now()

# ---------------------------------------------------------------- looking things up
func rival(k: String) -> Dictionary: return s.riv.co[k]
func rival_floors(k: String) -> int: return rival(k).at.values().reduce(func(n, x): return n + x, 0)
func rival_name(k: String) -> String: return D.RIVALS[k].short
func busy_rivals() -> Array: return D.RIVAL_ORDER.filter(func(k): return not rival(k).own and rival(k).bust <= 0.0 and rival_floors(k) > 0)
func rivals_in(reg: String) -> Array: var out := busy_rivals().filter(func(k): return rival(k).at.get(reg, 0) > 0); out.sort_custom(func(a, b): return rival(a).at[reg] > rival(b).at[reg]); return out
func rival_pigs(k: String) -> int: return int(rival_floors(k) * D.CO_FLOOR * D.RIV.herd)
func my_rivals() -> Array: return D.RIVAL_ORDER.filter(func(k): return rival(k).own)
func my_pigs() -> int: return s.pigs.size() + co_pigs() + my_rivals().reduce(func(n, k): return n + rival_pigs(k), 0)
## Everybody who raises pigs, the largest first. You are the one without a key.
func rank_list() -> Array:
	var out := [{"k": "", "name": s.co.name if s.co.own else T("Your farm"), "pigs": my_pigs()}]
	for k in busy_rivals(): out.append({"k": k, "name": rival_name(k), "pigs": rival_pigs(k)})
	out.sort_custom(func(a, b): return a.pigs > b.pigs); return out
func my_place() -> int:
	var l := rank_list(); for i in l.size(): if l[i].k == "": return i + 1
	return l.size()
func top_rival() -> int: return busy_rivals().reduce(func(n, k): return maxi(n, rival_pigs(k)), 1)
## Your part of all the pigs the big companies keep, with one more company bought.
func herd_share(with := "") -> float:
	var mine := my_pigs() + (rival_pigs(with) if with else 0); var all: float = my_pigs() + busy_rivals().reduce(func(n, k): return n + rival_pigs(k), 0); return mine / maxf(1.0, all)
func feeling(k: String) -> String: var x: float = rival(k).like; return T("a true friend") if x > 0.80 else T("friendly") if x > 0.62 else T("polite") if x > 0.42 else T("cold") if x > 0.22 else T("an enemy")
func purse(k: String) -> String: var x: float = rival(k).h; return T("full") if x > 0.72 else T("healthy") if x > 0.48 else T("thin") if x > 0.25 else T("nearly empty")
func employees() -> int: return super() + my_rivals().reduce(func(n, k): return n + rival_floors(k) * D.RIV.staff, 0)
func gene() -> float: return super() * (1.0 + 0.01 * s.riv.swaps)
static func _nf(n: int) -> String: return T("1 floor") if n == 1 else T("%d floors") % n

# ---------------------------------------------------------------- what rivals change for your company
func _room_now() -> void:
	for reg in D.REGION_ORDER:
		var now := 0.0; var usual := 0.0
		for k in D.RIVAL_ORDER: now += rival(k).at.get(reg, 0); usual += D.RIVALS[k].at.get(reg, 0)
		_fit[reg] = clampf(1.0 - D.RIV.room * (now / maxf(1.0, usual) - 1.0), 0.6, 1.4)
func region_want(reg: String) -> float: return super(reg) * _fit.get(reg, 1.0)
func land_cost(reg: String) -> int: return int(snappedf(super(reg) * s.riv.land.get(reg, 1.0), 500.0))
func price_push(reg: String) -> float:
	var v: Dictionary = s.riv; return (1.0 - v.war.cut if v.war and v.war.reg == reg else 1.0) * (1.0 + v.deal.up if v.deal and v.deal.reg == reg else 1.0)
func market_push() -> float: return 1.0 + s.riv.cut.up if s.riv.cut else 1.0
func fill_share() -> float: return 1.0 - D.GLUTCUT.part if s.riv.cut and s.riv.cut.join else 1.0
## What a supermarket pays on top for pigs that go to its order.
func _extra(n: float, brings: float) -> float:
	var o: Dictionary = s.riv.tender; if o.is_empty(): return 0.0
	var take: float = minf(n, o.n - o.got); o.got += take; if o.got >= o.n: _tender_over()
	return take * brings * o.plus

# ---------------------------------------------------------------- time passes
func _tick_rivals(dt: float) -> void:
	if _mild: return
	_riv_t += dt; if _riv_t < 0.5: return
	var d := _riv_t; _riv_t = 0.0; var v: Dictionary = s.riv
	for k in D.RIVAL_ORDER: _tick_rival(k, d)
	if _riv_owe >= 200.0: _co_in(_riv_owe); _riv_owe = 0.0
	elif _riv_owe <= -200.0: _co_out(-_riv_owe); _riv_owe = 0.0
	_tick_effects(d)
	for m in v.open.duplicate(): m.left -= d; if m.left <= 0.0: _too_late(m)
	for o in s.offers.duplicate():
		if not o.has("riv"): continue
		o.riv_left -= d; if o.riv_left <= 0.0: s.offers.erase(o); _news("offer", {"r": o.riv, "buyer": o.buyer})
	_tick_show(); _room_now()
	v.next -= d; if v.next <= 0.0: v.next = rr.randf_range(D.RIV.gap[0], D.RIV.gap[1]) if _new_matter() else 20.0
	_rank_t -= d
	if _rank_t <= 0.0:
		_rank_t = 5.0; var p := my_place(); if v.place and p < v.place: _say("riv_rank", {"place": p, "of": rank_list().size(), "passed": rank_list()[p].name if p < rank_list().size() else ""})
		v.place = mini(p, v.place) if v.place else p          # only a place you never had before is news
func _tick_rival(k: String, d: float) -> void:
	var r := rival(k); var q = D.RIVALS[k]; var mins := d / 60.0; var level := cycle_level()
	if r.own: _riv_owe += rival_floors(k) * D.RIV.earn * (1.0 + 3.0 * (s.market.price / D.MARKET.base - 1.0)) * mins; return
	if r.bust > 0.0:
		r.bust -= d; if r.bust <= 0.0: r.bust = 0.0; r.at = {q.home: 4}; r.h = 0.6; _news("back", {"r": k})
		return
	r.dinner = maxf(0.0, r.dinner - d); r.hire = maxf(0.0, r.hire - d); r.like = move_toward(r.like, q.like, 0.008 * mins)
	# Good prices fill their purses and bad ones empty them. Only a gambler goes broke from that alone.
	var step: float = (0.035 * level * q.nerve + 0.012) * mins; r.h = clampf(r.h + step, minf(r.h, q.floor) if step < 0.0 else 0.0, 1.0)
	var total := rival_floors(k)
	if total < q.most and rr.randf() < q.pace * clampf(0.35 + 0.65 * level, 0.0 if k == "comet" else 0.08, 1.0) * (0.3 + 0.7 * r.h) * mins * 0.28: _rival_builds(k)
	elif total > 4 and rr.randf() < 0.010 * mins:
		var reg: String = r.at.keys()[rr.randi() % r.at.size()]; var n := mini(r.at[reg], maxi(1, roundi(r.at[reg] * 0.25)))
		if n < total: _shrink(k, reg, n); r.h = maxf(minf(r.h, 0.1), r.h - 0.05); _news("fever", {"r": k, "reg": reg, "n": n})
	if r.h <= 0.03: _go_bust(k)
func _shrink(k: String, reg: String, n: int) -> void: var r := rival(k); r.at[reg] = r.at.get(reg, 0) - n; if r.at[reg] <= 0: r.at.erase(reg)
func _rival_builds(k: String) -> void:
	var r := rival(k); var q = D.RIVALS[k]; var pool := []; var sum := 0.0
	for reg in D.REGION_ORDER:
		var w: float = (3.0 if r.at.has(reg) else 0.5) * _fit.get(reg, 1.0) * D.REGIONS[reg].price * (1.0 + (0.7 - r.like if site_in(reg) else 0.0)); pool.append([reg, w]); sum += w
	var x := rr.randf() * sum; var to: String = q.home
	for w in pool: x -= w[1]; if x <= 0.0: to = w[0]; break
	var n: int = 1 if k == "hill" else rr.randi_range(1, 3); r.at[to] = r.at.get(to, 0) + n; if k == "comet": r.h -= 0.02
	_news("build", {"r": k, "reg": to, "n": n})
func _tick_effects(d: float) -> void:
	var v: Dictionary = s.riv
	if v.tender: v.tender.left -= d; if v.tender.left <= 0.0: _tender_over()
	if v.war: v.war.left -= d; if v.war.left <= 0.0: _war_over()
	for k in ["deal", "cut"]: if v[k]: v[k].left -= d; if v[k].left <= 0.0: v[k] = {}
	v.pact = maxf(0.0, v.pact - d)
	if v.probe: v.probe.left -= d; if v.probe.left <= 0.0: _found_out(v.probe.k); v.probe = {}
	for q in [v.hold, v.wait]: for k in q.keys(): q[k] -= d; if q[k] <= 0.0: q.erase(k)
func _news(k: String, data := {}) -> void:
	var q := {"k": k, "day": s.day}; q.merge(data); s.riv.news.push_front(q); if s.riv.news.size() > 12: s.riv.news.pop_back()
	_say("riv_news", q)
func news_text(q: Dictionary) -> String:
	var who: String = rival_name(q.r) if q.get("r", "") else ""; var where: String = D.REGIONS[q.reg].name if q.has("reg") else ""
	match q.k:
		"build": return T("%s built %s in %s.") % [who, _nf(q.n), where]
		"fever": return T("Swine fever at %s in %s. It lost %s.") % [who, where, _nf(q.n)]
		"bust": return T("%s is bankrupt. Its buildings are for sale.") % who
		"back": return T("%s is back, smaller and louder.") % who
		"split": return T("%s took over %s from %s.") % [who, _nf(q.n), rival_name(q.from)]
		"offer": return T("%s signed the contract with %s before you did.") % [who, D.BUYERS[q.buyer].name]
		"tender": return T("%s won the order from %s.") % [who, D.SHOPS[q.shop]]
		"tender_won": return T("You won the order from %s: %s pigs in %d minutes.") % [D.SHOPS[q.shop], _th(q.n), int(D.TENDER.mins)]
		"tender_done": return T("%s got all its pigs. That paid %s extra.") % [D.SHOPS[q.shop], _money(q.got)]
		"tender_missed": return T("%s missed %s pigs, and you paid a fine of %s.") % [D.SHOPS[q.shop], _th(q.n), _money(q.fine)]
		"gone": return T("%s now works for %s.") % [q.name, who]
		"stays": return T("%s stays with you.") % q.name
		"war": return T("%s sells pork below cost in %s.") % [who, where]
		"war_over": return T("The price war in %s is over.") % where
		"war_won": return T("You won the price war in %s. %s closed %s there.") % [where, who, _nf(q.n)]
		"land": return T("%s bought the land in %s. What is left there costs more now.") % [who, where]
		"caught": return T("The regulator found out. You paid a fine of %s.") % _money(q.fine)
		"auction": return T("%s got the building in %s for %s.") % [who, where, _money(q.bid)]
		"auction_won": return T("The building in %s is yours for %s.") % [where, _money(q.bid)]
		"bought": return T("%s belongs to you now.") % who
		"show": return T("Your pig %s came %s at the County Pig Show.") % [q.name, [T("first"), T("second"), T("third"), T("fourth"), T("fifth"), T("sixth"), T("seventh")][q.place - 1]]
	return ""
static func _th(n: float) -> String: var a := str(absi(roundi(n))); return a if a.length() < 4 else a.left(a.length() - 3) + "," + a.right(3)
static func _money(n: float) -> String:
	var a := str(absi(roundi(n))); var o := ""
	while a.length() > 3: o = "," + a.right(3) + o; a = a.left(a.length() - 3)
	return "$" + a + o

# ---------------------------------------------------------------- matters: things that need an answer before the time runs out
func matter(id: int) -> Dictionary:
	for m in s.riv.open: if m.id == id: return m
	return {}
func _pick_rival(pool: Array, extra := {}) -> String:       # those who like you least come first
	var sum := 0.0; for k in pool: sum += (1.15 - rival(k).like) * extra.get(k, 1.0)
	var x := rr.randf() * sum; for k in pool: x -= (1.15 - rival(k).like) * extra.get(k, 1.0); if x <= 0.0: return k
	return pool[-1] if pool else ""
func _new_matter() -> bool:
	if s.riv.open.filter(func(m): return m.k != "show").size() >= D.RIV.most: return false
	var pool := []; var sum := 0.0
	for q in [["tender", 2.2], ["poach", 0.9], ["war", 0.8], ["pact", 0.6], ["cut", 2.0], ["land", 1.3], ["helper", 0.3 if s.co.own else 1.0]]:
		if q[0] == s.riv.last or s.riv.open.any(func(m): return m.k == q[0]): continue
		var m := _draft(q[0]); if m: pool.append([m, q[1]]); sum += q[1]
	if pool.is_empty(): s.riv.last = ""; return false
	var x := rr.randf() * sum; for q in pool: x -= q[1]; if x <= 0.0: _open_matter(q[0]); return true
	_open_matter(pool[-1][0]); return true
func _open_matter(m: Dictionary, secs := 0.0) -> void:
	m.id = _id(); m.left = secs if secs else D.RIV.time; m.secs = m.left; s.riv.open.append(m); if m.k != "show": s.riv.last = m.k
	_say("riv_matter", {"id": m.id, "k": m.k, "r": m.get("r", "")})
func _draft(k: String) -> Dictionary:
	var v: Dictionary = s.riv; var c: Dictionary = s.co; var up := busy_rivals().filter(func(x): return x != "hill"); if up.is_empty(): return {}
	var fl := all_floors() if c.own else 0
	match k:
		"tender":
			if fl < 4 or v.tender: return {}
			var n := snappedf(due_soon(D.TENDER.mins - 0.6) * rr.randf_range(0.45, 0.80), 100.0); if n < 1000.0: return {}
			var who: Array = []; var pool := up.filter(func(x): return rival_floors(x) >= 4); while who.size() < (2 if fl < 12 else 3) and pool: who.append(pool.pop_at(rr.randi() % pool.size()))
			if who.is_empty(): return {}
			var bids := {}; for x in who: bids[x] = maxf(0.01, D.RIVALS[x].bid + rr.randfn(0.0, D.TENDER.spread))
			return {"k": k, "r": who[0], "shop": rr.randi() % D.SHOPS.size(), "n": n, "who": who, "bids": bids}
		"poach":
			var pool: Array = c.sites.filter(func(si): return not si.mgr.is_empty()); if pool.is_empty() or v.pact > 0.0 or fl < 3: return {}
			var si = pool[rr.randi() % pool.size()]; return {"k": k, "r": _pick_rival(up, {"cloud": 2.2}), "site": si.id, "name": si.mgr.name, "wage": int(snappedf(si.mgr.wage * 1.35, 10.0))}
		"helper":
			var pool: Array = s.staff.filter(func(w): return not w.you and not w.has("vet")); if pool.size() < 3 or s.grade < 1 or v.pact > 0.0: return {}
			pool.sort_custom(func(a, b): return a.feed + a.clean + a.care > b.feed + b.clean + b.care); var w = pool[rr.randi() % mini(3, pool.size())]
			return {"k": k, "r": _pick_rival(up, {"cloud": 2.0}), "who": w.id, "name": w.name, "wage": int(ceilf(w.wage * 1.35))}
		"war":
			if fl < 5 or v.war or v.deal: return {}
			var pool := []; for si in c.sites: if site_pigs(si) > 1500.0: for x in up: if rival(x).at.get(si.reg, 0) >= 3 and rival(x).h > 0.35: pool.append([x, si.reg])
			if pool.is_empty(): return {}
			var x := _pick_rival(pool.map(func(q): return q[0])); var here := pool.filter(func(q): return q[0] == x); return {"k": k, "r": x, "reg": here[rr.randi() % here.size()][1]}
		"pact": return {"k": k, "r": "ladle" if "ladle" in up else up[0]} if fl >= 10 and v.n.poached > 0 and v.pact <= 0.0 and v.probe.is_empty() and not v.wait.has("pact") else {}
		"cut": return {"k": k, "r": ""} if fl >= 8 and cycle_level() < D.GLUTCUT.level and v.cut.is_empty() and v.probe.is_empty() and not v.wait.has("cut") else {}
		"land":
			var pool := D.REGION_ORDER.filter(func(reg): return site_in(reg) == null and not v.hold.has(reg) and v.land.get(reg, 1.0) < D.LAND.top); if fl < 3 or pool.is_empty(): return {}
			return {"k": k, "r": _pick_rival(up), "reg": pool[rr.randi() % pool.size()]}
	return {}
## Your name counts for something: a shop pays a little more for pork it trusts.
func edge() -> float: return maxf(0.0, s.rep - 50.0) / 1000.0 + 0.005 * dept("sales") + 0.0001 * s.plant.fame
func tender_chance(m: Dictionary, bid: String) -> float:
	var out := 1.0; for k in m.who: out *= 1.0 / (1.0 + exp(-1.7 * (D.RIVALS[k].bid - D.BIDS[bid] + edge()) / D.TENDER.spread))
	return out
func auction_worth(m: Dictionary) -> float: return D.UNITS.tower.cost + D.UNITS.tower.floor * m.n + (D.REGIONS[m.reg].land if site_in(m.reg) == null else 0)
func auction_chance(m: Dictionary, bid: String) -> float:
	var out := 1.0; for i in m.who.size(): out *= 1.0 / (1.0 + exp(-1.7 * (D.AUCTION[bid] - D.AUCTION.mid) / D.AUCTION.spread))
	return out
func stay_chance(m: Dictionary) -> float:
	if m.k == "helper": return clampf(0.55 + {"low": -0.25, "normal": 0.0, "high": 0.25}[s.pay], 0.1, 0.9)
	var si = site(m.site); if si == null: return 0.0
	return clampf(0.35 + 0.9 * (si.mood - 0.5) + (0.2 if si.mgr.get("own", false) else 0.0) + (0.1 if si.mgr.get("way", "") == "names" else 0.0), 0.1, 0.9)
func fine_size() -> float: return clampf(maxf(0.0, co_profit()) * 3.0, 30000.0, maxf(30000.0, s.money * 0.4))
func _pct(x: float) -> int: return clampi(roundi(x * 20.0) * 5, 5, 95)       # nobody knows a chance to the last percent
## The words and the choices. Each choice: {key, text, note, why}. "why" says what stands in the way.
func matter_text(m: Dictionary) -> Dictionary:
	var who: String = rival_name(m.r) if m.get("r", "") else ""; var out := {"title": "", "text": "", "opts": []}; var where: String = D.REGIONS[m.reg].name if m.has("reg") else ""
	var opt := func(key: String, text: String, note: String, cost := 0.0, why := "") -> void: out.opts.append({"key": key, "text": text, "note": note, "why": why if why else T("Not enough money") if cost > 0.0 and s.money < cost else ""})
	match m.k:
		"tender":
			out.title = T("%s want %s pigs") % [D.SHOPS[m.shop], _th(m.n)]; out.text = T("They come from your floors within %d minutes, and the lowest price wins. Also bidding: %s.") % [int(D.TENDER.mins), T(", ").join(m.who.map(rival_name))]; var one := co_market() * D.CO.to
			for b in ["keen", "fair", "dear"]: opt.call(b, T("Ask %d%% above the market") % roundi(D.BIDS[b] * 100.0), T("About %d%% chance. Pays %s extra.") % [_pct(tender_chance(m, b)), _money(m.n * one * D.BIDS[b])])
			opt.call("no", T("Do not bid"), T("If you win and send too few, every missing pig costs $%d.") % int(D.TENDER.fine))
		"poach", "helper":
			var si = site(m.site) if m.k == "poach" else null
			out.title = T("%s wants to hire %s") % [who, m.name]; out.text = T("%s runs your site in %s, and could earn $%d a minute there.") % [m.name, site_name(si), m.wage] if si else T("%s works on your farm, and could earn $%d a minute there.") % [m.name, m.wage]
			opt.call("match", T("Pay as much"), T("$%d a minute from now on. %s stays for certain.") % [m.wage, m.name]); opt.call("talk", T("Have a talk"), T("Costs nothing. About %d%% chance that it works.") % _pct(stay_chance(m))); opt.call("go", T("Let them go"), T("%s will remember that you made no trouble.") % who)
		"war":
			out.title = T("%s starts a price war in %s") % [who, where]; out.text = T("It sells below cost there, and buyers expect the same from you.")
			opt.call("sit", T("Sit it out"), T("Your price there is %d%% lower for %d minutes.") % [roundi(D.WAR.sit[0] * 100), roundi(D.WAR.sit[1] / 60.0)]); opt.call("hit", T("Sell even cheaper"), T("%d%% lower for %d minutes, but it hurts them more. They will close buildings there.") % [roundi(D.WAR.hit[0] * 100), roundi(D.WAR.hit[1] / 60.0)])
			opt.call("deal", T("Agree on a price in secret"), T("Ends it at once. It is against the law: about %d%% chance of a fine of %s, and a bad name.") % [_pct(D.WAR.caught), _money(fine_size())])
		"pact":
			out.title = T("The big companies offer you a promise"); out.text = T("Nobody hires anybody else's people any more. Four real companies signed one like it in 2023. The regulator said it broke the law, and they took it back.")
			opt.call("sign", T("Sign it"), T("No one hires your people away for %d minutes. About %d%% chance of a fine of %s.") % [int(D.PACT.secs / 60.0), _pct(D.PACT.caught), _money(fine_size())]); opt.call("no", T("Say no"), T("Things stay as they are.")); opt.call("report", T("Tell the regulator"), T("Your good name grows. The others will not thank you."))
		"cut":
			out.title = T("The ministry asks for fewer pigs"); out.text = T("There is too much pork, and the price is at the bottom. Every large company is asked to fill its floors %d%% less.") % roundi(D.GLUTCUT.part * 100)
			opt.call("join", T("Join in"), T("%d%% fewer pigs for %d minutes. Prices rise by about %d%%, and so does your good name.") % [roundi(D.GLUTCUT.part * 100), int(D.GLUTCUT.secs / 60.0), roundi(D.GLUTCUT.up * 100)]); opt.call("fake", T("Say yes, and change nothing"), T("About %d%% chance that somebody counts your pigs. Then it costs %s and your good name.") % [_pct(D.GLUTCUT.caught), _money(fine_size())]); opt.call("no", T("Say no"), T("Your good name drops a little."))
		"land":
			var cost := land_cost(m.reg); var why := why_not_region(m.reg); if s.money >= cost and why == T("Not enough money"): why = ""
			out.title = T("%s wants land in %s") % [who, where]; out.text = T("It is the best building land left there, and they sign today. A site there costs you %s now.") % _money(cost)
			opt.call("take", T("Buy it first, %s") % _money(cost * D.LAND.rush), T("Your site in %s opens at once.") % where, cost * D.LAND.rush, why if why != T("Not enough money") else ""); opt.call("hold", T("Pay the owner to wait, %s") % _money(cost * D.LAND.hold), T("Nobody else can buy there for %d minutes.") % int(D.LAND.hold_secs / 60.0), cost * D.LAND.hold); opt.call("go", T("Let them have it"), T("They build there, and land in %s will cost you half as much again.") % where)
		"auction":
			var worth := auction_worth(m); out.title = T("Auction: a building of %s in %s") % [_nf(m.n), where]
			out.text = T("It belonged to %s, which is bankrupt. New, it would cost %s. Everybody sends one bid in a closed envelope.") % [who, _money(worth)] + (" " + T("The land comes with it.") if site_in(m.reg) == null else "")
			for b in ["keen", "fair", "dear"]: opt.call(b, T("Bid %s") % _money(worth * D.AUCTION[b]), T("About %d%% chance.") % _pct(auction_chance(m, b)), worth * D.AUCTION[b])
			opt.call("no", T("Do not bid"), T("Somebody else gets it."))
		"show":
			out.title = T("The County Pig Show"); out.text = T("Your best pig against theirs. The judges look at weight, health, happiness, breeding and a clean pen. First prize is %s and a ribbon, and a pig with a ribbon sells for %d%% more.") % [_money(show_prize(1)), roundi((D.SHOW.ribbon - 1.0) * 100)]
			for p in show_pigs(): opt.call("pig:%d" % p.id, T("Enter %s") % p.name, T("%s, %d points today") % [breed_name(p), roundi(show_score(p))])
			opt.call("no", T("Not this year"), "")
	return out
## Answers a matter. Returns why it cannot be done, or nothing.
func answer_rival(id: int, key: String) -> String:
	var m := matter(id); if m.is_empty(): return T("It is too late for that")
	var o: Array = matter_text(m).opts.filter(func(q): return q.key == key); if o.is_empty(): return T("That does not work")
	if o[0].why: return o[0].why
	s.riv.open.erase(m); call("_do_" + ("poach" if m.k == "helper" else m.k), m, key); return ""
## Nobody answered. The mildest thing happens.
func _too_late(m: Dictionary) -> void: answer_rival(m.id, {"tender": "no", "poach": "talk", "helper": "talk", "war": "sit", "pact": "no", "cut": "no", "land": "go", "auction": "no", "show": "no"}[m.k])
func _warm_to(k: String, by: float) -> void: if k: var r := rival(k); r.like = clampf(r.like + by, 0.0, 1.0)
func _fined() -> void: var n := fine_size(); _pay(n, "fines"); s.riv.n.fines += n; _rep(-8.0); _news("caught", {"fine": n})

func _do_tender(m: Dictionary, key: String) -> void:
	var v: Dictionary = s.riv; var top: String = m.who[0]; for k in m.who: if m.bids[k] < m.bids[top]: top = k
	if key != "no" and D.BIDS[key] - edge() < m.bids[top]:
		v.tender = {"shop": m.shop, "n": m.n, "got": 0.0, "left": D.TENDER.mins * 60.0, "plus": D.BIDS[key]}; for k in m.who: _warm_to(k, -0.02)
	else: rival(top).h = minf(1.0, rival(top).h + 0.03)
	if key == "no": _news("tender", {"r": top, "shop": m.shop}); return
	_say("riv_bids", {"kind": "tender", "mine": D.BIDS[key], "bids": m.bids, "won": not v.tender.is_empty(), "shop": m.shop, "edge": edge()})
	_news("tender_won" if v.tender else "tender", {"r": "" if v.tender else top, "shop": m.shop, "n": m.n})
func _tender_over() -> void:
	var o: Dictionary = s.riv.tender; s.riv.tender = {}
	if o.got >= o.n * 0.9: s.riv.n.tenders += 1; _rep(2.0); _news("tender_done", {"shop": o.shop, "got": o.got * co_market() * D.CO.to * o.plus}); return
	var fine: float = (o.n - o.got) * D.TENDER.fine; _co_out(fine); s.riv.n.missed += 1; _rep(-3.0); _news("tender_missed", {"shop": o.shop, "n": o.n - o.got, "fine": fine})
func _do_poach(m: Dictionary, key: String) -> void:
	s.riv.n.poached += 1; var stays := key == "match" or (key == "talk" and rr.randf() < stay_chance(m)); if key == "go": _warm_to(m.r, 0.10)
	if m.k == "poach":
		var si = site(m.site); if si == null or si.mgr.get("name", "") != m.name: return
		if key == "match": si.mgr.wage = m.wage; si.mood = minf(1.0, si.mood + 0.03)
		if not stays: si.mgr = {}; _best_t = 0.0
	else:
		var w = person(m.who); if w == null: return
		if key == "match": w.wage = m.wage
		if not stays: _drop_job(w); s.staff.erase(w)
	if not stays: s.riv.n.lost += 1
	_news("stays" if stays else "gone", {"r": m.r, "name": m.name})
func _do_war(m: Dictionary, key: String) -> void:
	var v: Dictionary = s.riv
	if key == "deal":
		_warm_to(m.r, 0.10); if rr.randf() < D.WAR.caught: v.probe = {"k": "deal", "left": rr.randf_range(25.0, 60.0)}
		v.deal = {"reg": m.reg, "r": m.r, "up": D.WAR.deal[0], "left": D.WAR.deal[1]}; _news("war_over", {"r": m.r, "reg": m.reg}); return
	_start_war(m.r, m.reg, key == "hit")
func _start_war(k: String, reg: String, hit: bool) -> void:
	var q: Array = D.WAR.hit if hit else D.WAR.sit; s.riv.war = {"r": k, "reg": reg, "cut": q[0], "left": q[1], "hit": hit}; if hit: _warm_to(k, -0.20)
	_news("war", {"r": k, "reg": reg})
func _war_over() -> void:
	var w: Dictionary = s.riv.war; s.riv.war = {}; var r := rival(w.r); if r.own or r.bust > 0.0: return
	r.h = maxf(0.0, r.h - (0.30 if w.hit else 0.08)); var n := mini(r.at.get(w.reg, 0), maxi(1, roundi(r.at.get(w.reg, 0) * 0.35))) if w.hit else 0
	if n > 0: _shrink(w.r, w.reg, n)
	_news("war_won" if n > 0 else "war_over", {"r": w.r, "reg": w.reg, "n": n})
func _do_pact(_m: Dictionary, key: String) -> void:
	var v: Dictionary = s.riv; v.wait.pact = 2400.0
	if key == "sign":
		v.pact = D.PACT.secs
		if rr.randf() < D.PACT.caught: v.probe = {"k": "pact", "left": rr.randf_range(40.0, 120.0)}
	elif key == "report":
		_rep(6.0); for k in ["ladle", "banyan", "lantern", "comet"]: _warm_to(k, -0.12)
	if key == "sign": for k in busy_rivals(): _warm_to(k, 0.05)
func _found_out(k: String) -> void:
	if k == "pact": s.riv.pact = 0.0
	elif k == "deal": s.riv.deal = {}
	_fined()
func _do_cut(_m: Dictionary, key: String) -> void:
	var v: Dictionary = s.riv; v.wait.cut = 1500.0
	v.cut = {"left": D.GLUTCUT.secs, "up": D.GLUTCUT.up if key == "join" else D.GLUTCUT.up * 0.5, "join": key == "join"}; if key == "join": _rep(5.0)
	elif key == "no": _rep(-3.0)
	elif rr.randf() < D.GLUTCUT.caught: v.probe = {"k": "cut", "left": rr.randf_range(40.0, 100.0)}
func _do_land(m: Dictionary, key: String) -> void:
	var v: Dictionary = s.riv
	match key:
		"take":
			var n := land_cost(m.reg) * D.LAND.rush; _pay(n, "company_build"); _add_site(m.reg); s.co.sites[-1].breed = best_breed(m.reg); _warm_to(m.r, -0.06); _say("co_site", {"name": D.REGIONS[m.reg].name, "id": s.co.sites[-1].id})
		"hold": _pay(land_cost(m.reg) * D.LAND.hold, "company_build"); v.hold[m.reg] = D.LAND.hold_secs
		"go": var r := rival(m.r); r.at[m.reg] = r.at.get(m.reg, 0) + 3; v.land[m.reg] = minf(D.LAND.top, v.land.get(m.reg, 1.0) * D.LAND.up); _news("land", {"r": m.r, "reg": m.reg})

# ---------------------------------------------------------------- a rival goes under
func _go_bust(k: String) -> void:
	var r := rival(k); var at: Dictionary = r.at; r.at = {}; r.bust = rr.randf_range(420.0, 620.0); r.h = 0.0; if s.riv.war and s.riv.war.r == k: s.riv.war = {}
	s.riv.open = s.riv.open.filter(func(m): return m.get("r", "") != k); _news("bust", {"r": k})
	var regs := at.keys(); regs.sort_custom(func(a, b): return at[a] > at[b]); var sold := ""
	for reg in regs:
		var si = site_in(reg); if not s.co.own or at[reg] < 2 or (si != null and (free_plot(si) < 0 or si.lock)) or (si == null and s.co.sites.size() >= sites_most()): continue
		sold = reg; var others := busy_rivals().filter(func(x): return x != "hill" and rival(x).h > 0.3); var who: Array = []; while who.size() < 2 and others: who.append(others.pop_at(rr.randi() % others.size()))
		var n := clampi(at[reg], 2, 6); at[reg] -= n; var bids := {}; for x in who: bids[x] = clampf(rr.randfn(D.AUCTION.mid, D.AUCTION.spread), 0.3, 1.1)
		_open_matter({"k": "auction", "r": k, "reg": reg, "n": n, "who": who, "bids": bids}); break
	# Half of the rest finds a new owner, and half is closed for good.
	for reg in at:
		var n := int(at[reg] / 2); var pool := busy_rivals().filter(func(x): return x not in ["hill", "comet"] and rival(x).h > 0.35); if n < 1 or pool.is_empty(): continue
		var to: String = pool[rr.randi() % pool.size()]; rival(to).at[reg] = rival(to).at.get(reg, 0) + n; _news("split", {"r": to, "from": k, "n": n})
func _do_auction(m: Dictionary, key: String) -> void:
	var top := ""; for k in m.who: if top == "" or m.bids[k] > m.bids[top]: top = k
	var worth := auction_worth(m); var mine: float = D.AUCTION.get(key, 0.0) if key != "no" else 0.0; var si = site_in(m.reg)
	var won: bool = mine > 0.0 and (top == "" or mine > m.bids[top]) and (si != null and free_plot(si) >= 0 or si == null and s.co.sites.size() < sites_most())
	if key != "no": _say("riv_bids", {"kind": "auction", "mine": mine * worth, "bids": m.bids, "worth": worth, "won": won, "reg": m.reg})
	if not won:
		if top == "": return
		rival(top).at[m.reg] = rival(top).at.get(m.reg, 0) + m.n; _news("auction", {"r": top, "reg": m.reg, "bid": m.bids[top] * worth}); return
	_pay(mine * worth, "company_build"); s.riv.n.auctions += 1; if si == null: _add_site(m.reg); si = s.co.sites[-1]; si.breed = best_breed(m.reg)
	var u := {"id": _id(), "kind": "tower", "plot": free_plot(si), "floors": [], "build": {}, "was": m.r}; for i in m.n: u.floors.append(_new_floor())
	si.units.append(u); _best_t = 0.0; _news("auction_won", {"r": m.r, "reg": m.reg, "bid": mine * worth}); _say("co_built", {"site": si.id, "unit": u.id, "kind": "tower", "floors": m.n, "name": D.UNITS.tower.name, "where": site_name(si)})

# ---------------------------------------------------------------- the County Pig Show
func show_score(p) -> float:
	var r = room(p.room); return 30.0 * clampf(1.0 - absf(weight(p) - 112.0) / 45.0, 0.0, 1.0) + 20.0 * p.hp / 100.0 + 25.0 * p.mood + (15.0 if p.breed == p.breed2 else 9.0) + 10.0 * (1.0 - clampf(dirt(r) * 2.5, 0.0, 1.0) if r else 0.0)
func show_pigs(n := 3) -> Array:
	var l: Array = s.pigs.filter(func(p): return p.kind == "pig" and not p.mum and not p.out and p.ill == "" and p.case == "" and p.sale == 0 and weight(p) > 70.0); l.sort_custom(func(a, b): return show_score(a) > show_score(b)); return l.slice(0, n)
func show_prize(place: int) -> float: return D.SHOW.prize[place - 1] * (1.0 + s.grade) if place <= D.SHOW.prize.size() else 0.0
func _tick_show() -> void:
	var w: Dictionary = s.riv.show; var y := yday()
	if y >= D.SHOW.open and y < D.SHOW.day - 6.0 and w.get("year", 0) != year():
		if _closed() or show_pigs().is_empty(): return
		w.year = year(); w.erase("pig"); _open_matter({"k": "show", "r": "hill"}, (D.SHOW.day - y) * D.DAY)
	if w.has("pig") and (y >= D.SHOW.day or w.year != year()): _judge(w)
func _do_show(_m: Dictionary, key: String) -> void: if key.begins_with("pig:"): s.riv.show.pig = int(key.trim_prefix("pig:")); s.riv.show.name = pig(s.riv.show.pig).name
func _judge(w: Dictionary) -> void:
	var p = pig(w.pig); w.erase("pig"); if p == null or p.sale or p.ill: _say("riv_show", {"gone": true, "name": w.name}); return
	var list := [{"k": "", "name": p.name, "score": show_score(p)}]; for k in busy_rivals(): list.append({"k": k, "name": rival_name(k), "score": clampf(rr.randfn(D.RIVALS[k].show, 4.5), 40.0, 98.0)})
	list.sort_custom(func(a, b): return a.score > b.score); var place := 1; for i in list.size(): if list[i].k == "": place = i + 1
	var prize := show_prize(place); if prize > 0.0: _bonus(prize)
	_rep([6.0, 3.0, 1.0][place - 1] if place < 4 else 0.0); if place == 1: p.ribbon = year(); s.riv.n.ribbons += 1
	_news("show", {"name": p.name, "place": place}); _say("riv_show", {"gone": false, "name": p.name, "breed": p.breed, "id": p.id, "place": place, "prize": prize, "list": list})
func price(p) -> int: return int(super(p) * D.SHOW.ribbon) if p.has("ribbon") else super(p)
## One of the new contract offers may have somebody else after it too.
func _contest() -> void:
	if s.grade < 1 or s.offers.size() < 2 or rr.randf() > 0.55: return
	var top = s.offers[0]; for o in s.offers: if o.price > top.price: top = o
	var pool := busy_rivals(); if pool: top.riv = pool[rr.randi() % pool.size()]; top.riv_left = rr.randf_range(45.0, 85.0)

# ---------------------------------------------------------------- what you can do yourself
func dinner_cost() -> int: return D.RIV.dinner if s.co.own else D.RIV.dinner / 10
func why_not_dinner(k: String) -> String:
	if rival(k).bust > 0.0: return T("Nobody answers the phone")
	return T("You had dinner only just now") if rival(k).dinner > 0.0 else T("Not enough money") if s.money < dinner_cost() else ""
func dinner(k: String) -> String:
	var why := why_not_dinner(k); if why: return why
	_pay(dinner_cost()); rival(k).dinner = D.RIV.dinner_t; _warm_to(k, rr.randf_range(0.10, 0.18)); _say("riv_dinner", {"r": k, "line": rr.randi() % D.DINNER.size()}); return ""
func why_not_swap(k: String) -> String:
	if rival(k).swap: return T("You have already swapped")
	if not s.co.own: return T("Found your company first")
	if rival(k).like < 0.62: return T("Only a friend would do that")
	if s.riv.swaps >= D.RIV.swaps: return T("Your pigs have all the new blood they can use")
	return T("Not enough money") if s.money < D.RIV.swap else ""
func swap(k: String) -> String:
	var why := why_not_swap(k); if why: return why
	_pay(D.RIV.swap, "company"); rival(k).swap = true; s.riv.swaps += 1; _best_t = 0.0; _say("riv_swap", {"r": k}); return ""
func lure_cost() -> int: return 12000
func why_not_lure(k: String) -> String:
	if not s.co.own: return T("Found your company first")
	if s.riv.pact > 0.0: return T("You signed a promise not to")
	if rival_floors(k) < 6: return T("They have nobody to spare")
	return T("Try again in a few minutes") if rival(k).hire > 0.0 else T("Not enough money") if s.money < lure_cost() else ""
## One of their managers comes over. They wait on the list of people who look for work.
func lure(k: String) -> String:
	var why := why_not_lure(k); if why: return why
	var c: Dictionary = s.co; var names := D.CHIEFS.filter(func(n): return not c.sites.any(func(si): return si.mgr.get("name", "") == n) and not c.people.any(func(p): return p.name == n)); if names.is_empty(): return T("They have nobody to spare")
	_pay(lure_cost(), "company"); rival(k).hire = D.RIV.hire_t; _warm_to(k, -0.20); var x := snappedf(rr.randf_range(1.02, 1.25), 0.01); var ways: Array = D.WAYS.keys()
	c.people.push_front({"name": names[rr.randi() % names.size()], "skill": x, "way": ways[rr.randi() % ways.size()], "wage": int(snappedf(200.0 + 560.0 * (x - 0.4), 10.0)), "own": false}); c.people = c.people.slice(0, 4); c.people_t = 240.0; _say("riv_lure", {"r": k, "name": c.people[0].name}); return ""
func war_regions(k: String) -> Array: return s.co.sites.filter(func(si): return rival(k).at.get(si.reg, 0) > 0).map(func(si): return si.reg)
func why_not_attack(k: String) -> String:
	if not s.co.own: return T("Found your company first")
	if s.riv.war: return T("One price war at a time")
	if s.riv.wait.has("attack"): return T("Try again in a few minutes")
	return T("You do not sell in the same place") if war_regions(k).is_empty() else ""
func attack(k: String, reg: String) -> String:
	var why := why_not_attack(k); if why: return why
	if not reg in war_regions(k): return T("You do not sell in the same place")
	s.riv.wait.attack = D.RIV.attack_t; _start_war(k, reg, true); return ""
func rival_price(k: String) -> float: return snappedf(rival_floors(k) * D.RIV.price * (0.55 + 0.6 * rival(k).h) * (1.25 - 0.4 * rival(k).like), 1000.0)
func rival_earns(k: String) -> float: return rival_floors(k) * D.RIV.earn
func why_not_buy(k: String) -> String:
	if not s.co.own: return T("Found your company first")
	if rival(k).bust > 0.0: return T("There is nothing left to buy")
	if rival(k).like < 0.62 and rival(k).h > 0.30: return T("%s will not sell to you. Become a friend, or wait until the money runs out") % D.RIVALS[k].boss
	if herd_share(k) > D.RIV.share: return T("The regulator says no: you would own more than half of all the pigs")
	return T("Not enough money") if s.money < rival_price(k) else ""
func buy_rival(k: String) -> String:
	var why := why_not_buy(k); if why: return why
	_pay(rival_price(k), "company_build"); rival(k).own = true; s.riv.n.bought += 1; s.riv.open = s.riv.open.filter(func(m): return m.get("r", "") != k or m.k in ["show", "tender", "auction"]); if s.riv.war and s.riv.war.r == k: s.riv.war = {}
	_news("bought", {"r": k}); _say("riv_bought", {"r": k}); return ""

# ---------------------------------------------------------------- autopilot
func _auto_rivals() -> void:
	var v: Dictionary = s.riv; var c: Dictionary = s.co; var keep := co_reserve() if c.own else reserve()
	for m in v.open.duplicate():
		if m.left > m.secs - 6.0: continue        # you can see what it is about first
		var key := _auto_key(m, keep); var o: Dictionary = {}; for q in matter_text(m).opts: if q.key == key: o = q
		if o and answer_rival(m.id, key) == "" and key not in ["no", "go"]: _say("auto", {"text": T("Rivals: ") + o.text})
	if not c.own or co_saving() or (co_options() and co_options()[0].mins < 14.0): return
	# With nothing better left to build, it makes friends and buys companies.
	var pool := busy_rivals().filter(func(k): return herd_share(k) <= D.RIV.share); pool.sort_custom(func(a, b): return rival_price(a) < rival_price(b))
	for k in pool:
		if rival_price(k) + keep * 1.5 > s.money: break
		if why_not_buy(k) == "": buy_rival(k); return
		if why_not_dinner(k) == "": dinner(k); return
func _auto_key(m: Dictionary, keep: float) -> String:
	match m.k:
		"tender":
			var best := "no"; var top := 0.0
			for b in D.BIDS: var x: float = tender_chance(m, b) * D.BIDS[b]; if x > top: top = x; best = b
			return best
		"poach": return "match" if site(m.site) and site(m.site).mgr.get("skill", 0.0) >= 0.8 else "talk"
		"helper": return "match"
		"war": return "hit" if rival(m.r).h < 0.45 else "sit"
		"cut": return "join"
		"land":
			var cost := land_cost(m.reg); return "take" if why_not_region(m.reg) == "" and s.money > cost * D.LAND.rush + keep else "hold" if s.money > cost * D.LAND.hold * 10.0 + keep else "go"
		"auction":
			var best := "no"; var top := 0.0
			for b in ["keen", "fair", "dear"]: var x: float = auction_chance(m, b) * (1.05 - D.AUCTION[b]); if x > top and s.money > auction_worth(m) * D.AUCTION[b] + keep: top = x; best = b
			return best
		"show": var l := show_pigs(1); return "pig:%d" % l[0].id if l and show_score(l[0]) >= D.SHOW.least else "no"
	return "no"
