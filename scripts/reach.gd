extends "res://scripts/moving.gd"
## A company that owns a site in every region can still grow: the field next to a site has room for two more buildings, twice, and pork can go
## across the sea. Every market has its own rule about swine fever, so clean sites are worth money.

func _fill() -> void:
	super()
	if not s.co.has("abroad"): s.co.abroad = {}
	if not s.co.has("sent"): s.co.sent = {}
	for si in s.co.sites: if not si.has("more"): si.more = 0

# ---------------------------------------------------------------- more land beside a site
func _add_site(reg: String) -> void: super(reg); s.co.sites[-1].more = 0
func plots(si) -> int: return D.PLOTS + int(si.get("more", 0))
func field_cost(si) -> int: return int(snappedf(land_cost(si.reg) * D.NEXT_DOOR.cost[mini(int(si.get("more", 0)) / D.NEXT_DOOR.plots, D.NEXT_DOOR.cost.size() - 1)], 1000.0))
func why_not_field(sid: int) -> String:
	var si = site(sid); if si == null: return T("There is no such site")
	if si.more >= D.NEXT_DOOR.plots * D.NEXT_DOOR.cost.size(): return T("The land ends at the river. There is no more field to buy here")
	if free_plot(si) >= 0: return T("First build on the plots you have")
	return T("Not enough money") if s.money < field_cost(si) else ""
func buy_field(sid: int) -> String:
	var why := why_not_field(sid); if why: return why
	var si = site(sid); _pay(field_cost(si), "company_build"); si.more += D.NEXT_DOOR.plots; _best_t = 0.0; _say("co_field", {"site": sid, "name": site_name(si)}); return ""

# ---------------------------------------------------------------- across the sea
func buyers_in(r: String) -> Dictionary: return D.REGIONS[r] if D.REGIONS.has(r) else D.ABROAD[r]
func sells_to(r: String) -> bool: return s.co.abroad.has(r)
func plants() -> int: return s.co.sites.filter(func(si): return not ready_units(si, "abattoir").is_empty()).size()
func abroad_needs(r: String) -> Array:
	var q: Dictionary = D.ABROAD[r]
	return [{"text": T("%d site%s with a meat plant") % [q.plants, "" if q.plants == 1 else T("s")], "ok": plants() >= q.plants, "now": plants()}, {"text": T("Animal health team, step %d") % q.vet, "ok": dept("vet") >= q.vet, "now": dept("vet")}, {"text": T("Showers at every site"), "ok": s.co.rules.entry != "open", "now": 0}]
func why_not_abroad(r: String) -> String:
	if sells_to(r): return T("You already sell there")
	for q in abroad_needs(r): if not q.ok: return T("Still missing: %s") % low(q.text)
	return T("Not enough money") if s.money < D.ABROAD[r].cost else ""
func open_abroad(r: String) -> String:
	var why := why_not_abroad(r); if why: return why
	_pay(D.ABROAD[r].cost, "company_build"); s.co.abroad[r] = s.t; _best_t = 0.0; _say("co_abroad", {"r": r, "name": D.ABROAD[r].name}); return ""
## Seconds until a site may send meat there again. Hong Kong looks at the site, Singapore at the whole company. Cooked meat may always go.
func shut_for(r: String, si = null) -> float:
	if s.co.rules.entry == "open": return D.FEVER_FREE
	var from: float = -1.0e9; var kind: String = D.ABROAD[r].shut
	for z in s.co.sites: if kind == "all" or kind == "site" and si != null and z.id == si.id: from = maxf(from, s.t if z.get("lock", false) else z.get("hit", -1.0e9))
	return maxf(0.0, from + D.FEVER_FREE - s.t)
func outlets(si) -> Array: return D.REGION_ORDER + D.ABROAD_ORDER.filter(func(r): return sells_to(r) and shut_for(r, si) <= 0.0)
func meat_road(home: String, r: String) -> float: return D.ABROAD[r].road if D.ABROAD.has(r) else super(home, r)
func _meat_sent(to: String, n: float) -> void: if D.ABROAD.has(to): s.co.sent[to] = s.co.sent.get(to, 0.0) + n
func _tick_company(dt: float) -> void: super(dt); for si in s.co.sites: if si.get("lock", false): si.hit = s.t
func assets() -> float: return super() + (s.co.abroad.keys().reduce(func(n, r): return n + D.ABROAD[r].cost * 0.3, 0.0) + s.co.sites.reduce(func(n, si): return n + range(int(si.get("more", 0)) / D.NEXT_DOOR.plots).reduce(func(k, i): return k + D.REGIONS[si.reg].land * D.NEXT_DOOR.cost[i], 0.0), 0.0) if s.co.own else 0.0)

# ---------------------------------------------------------------- what to do next
func _find_best() -> Array:
	var out := super(); var c: Dictionary = s.co; var sh := _shape(); var now: float = co_sums(sh).net
	for i in c.sites.size():
		var si = c.sites[i]; if free_plot(si) >= 0 or why_not_field(si.id) not in ["", T("Not enough money")] or c.fever.get("site", -1) == si.id: continue
		var q: Dictionary = sh.sites[i]; var top := {}; var tries := [["tower", 6, D.UNITS.tower.cost + 6.0 * D.UNITS.tower.floor]]
		if units_of(si, "abattoir").is_empty() and q.tower + q.barns + q.farmers >= 6: tries.append(["abattoir", true, unit_cost("abattoir")])
		if units_of(si, "mill").is_empty() and q.tower + q.barns >= 5: tries.append(["mill", true, unit_cost("mill")])
		for t in tries:
			var had = q[t[0]]; q[t[0]] = had + t[1] if t[1] is int else t[1]; var gain: float = co_sums(sh).net - now; q[t[0]] = had
			var cost: float = field_cost(si) + t[2]; if gain > 1.0 and (top.is_empty() or cost / gain < top.mins): top = {"mins": cost / gain, "gain": gain, "what": t[0]}
		if top: out.append({"kind": "field", "arg": si.id, "text": T("The field next to your site in %s") % site_name(si), "why": T("Room for two more buildings. Best for it: %s") % low(D.UNITS[top.what].name), "cost": float(field_cost(si)), "gain": top.gain, "mins": top.mins, "rank": top.mins, "can": field_cost(si) <= s.money})
	for r in D.ABROAD_ORDER:
		if why_not_abroad(r) not in ["", T("Not enough money")]: continue
		c.abroad[r] = s.t; var gain: float = co_sums(sh).net - now; c.abroad.erase(r)
		if gain > 1.0: out.append({"kind": "abroad", "arg": r, "text": T("Sell pork to %s") % D.ABROAD[r].name, "why": D.ABROAD[r].rule, "cost": float(D.ABROAD[r].cost), "gain": gain, "mins": D.ABROAD[r].cost / gain, "rank": D.ABROAD[r].cost / gain, "can": D.ABROAD[r].cost <= s.money})
	out.sort_custom(func(a, b): return a.rank < b.rank); return out
func do_option(q: Dictionary) -> String:
	match q.kind:
		"field": return buy_field(q.arg)
		"abroad": return open_abroad(q.arg)
	return super(q)
