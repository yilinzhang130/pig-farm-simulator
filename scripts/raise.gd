extends "res://scripts/land.gd"
## Raising pigs for another company. They bring the pigs, the feed and the medicine, and pay part of the fee at once, so it works with no money at all.
## The pigs carry the number of the job in p.guest, belong to somebody else, and are never sold, moved or mixed with yours.

var _job_t := 0.0
var _hosts := {}                 # room id -> job, renewed with every change

func _fill() -> void:
	super()
	if not s.has("raise"): s.raise = {}
	s.raise.merge({"offers": [], "jobs": [], "t": 0.0, "trust": {}, "n": {"jobs": 0, "pigs": 0, "lost": 0, "cash": 0}})
	s.auto.merge({"raise": s.auto.all}); _host()
func _host() -> void: _hosts.clear(); for j in s.raise.jobs: _hosts[j.room] = j
static func guest(p) -> bool: return p.get("guest", 0) != 0
func host_job(rid: int) -> Dictionary: return _hosts.get(rid, {})
func guests_in(j) -> Array: return s.pigs.filter(func(p): return p.get("guest", 0) == j.id and not p.has("gone"))

# ---------------------------------------------------------------- what the companies offer
func trust(k: String) -> int: return s.raise.trust.get(k, 0)
func _fresh_offers() -> void:
	s.raise.t = D.RAISING.every; var list := busy_rivals(); if list.is_empty(): list = ["banyan"]
	s.raise.offers = []
	for kind in ["young", "half"]:
		# Whoever knows you calls first.
		var k: String = list[rr.randi() % list.size()]; for q in list: if trust(q) > trust(k) and rr.randf() < 0.6: k = q
		var up := 1.0 + minf(D.RAISING.top, D.RAISING.trust * trust(k)); s.raise.offers.append({"id": _id(), "k": k, "kind": kind, "fee": int(round(D.RAISE[kind].fee * up * rr.randf_range(0.95, 1.10)))})
func raise_offer(id: int): for o in s.raise.offers: if o.id == id: return o
## The rooms that can take a group: empty, clean and not kept for somebody.
func raise_rooms() -> Array:
	return s.rooms.filter(func(r): return (r.kind == "finish" and clean(r) or r.kind == "grow") and not _booked(r) and not _hosts.has(r.id))
func raise_n(o, r) -> int: return space_for(r, D.RAISE_BREED[o.k])
func raise_fee(o, r) -> int: return raise_n(o, r) * o.fee
func raise_first(o, r) -> int: return int(raise_fee(o, r) * D.RAISING.up)
## Seconds until the lorry fetches them.
func raise_secs(o, r) -> float:
	var q = {"kind": "pig", "breed": D.RAISE_BREED[o.k], "breed2": D.RAISE_BREED[o.k], "mum": 0, "age": D.RAISE[o.kind].age[0] + 4.0, "growth": D.BREEDS[D.RAISE_BREED[o.k]].growth, "hp": 95.0, "hunger": 0.0, "ill": "", "mood": 0.6, "temper": "", "room": r.id, "iron": true, "case": "", "female": true, "cut": "cut"}
	return (D.PRIME - 65.0 * 20.0 / 55.0 - q.age) * D.DAY / maxf(0.5, growth_rate(q, r)) + 10.0
func why_not_raise(id: int, rid: int) -> String:
	var o = raise_offer(id); var r = room(rid)
	if o == null: return T("That offer has gone")
	if r == null: return T("You need an empty barn or growing pen for this")
	if not r.kind in ["finish", "grow"] or _booked(r) or _hosts.has(rid): return T("There are pigs in there")
	if r.kind == "finish" and not clean(r): return T("Wash and dry this barn first")
	return _closed(raise_n(o, r))
func take_in(id: int, rid: int) -> String:
	var why := why_not_raise(id, rid); if why: return why
	var o = raise_offer(id); var r = room(rid); var n := raise_n(o, r); var b: String = D.RAISE_BREED[o.k]; var q = D.RAISE[o.kind]; var ids := []
	var j := {"id": _id(), "k": o.k, "kind": o.kind, "fee": o.fee, "n": n, "room": rid, "got": 0, "called": false, "fever": false, "from": s.t}
	for i in n:
		var p := _make_pig("pig", b, rid, rng.randf_range(q.age[0], q.age[1])); p.guest = j.id; p.flaw = ""; p.away = true; p.safe = s.t + 60.0; p.iron = true
		for v in D.VACCINES.basic.covers + ["pcv", "fmd"]: p.vac[v] = [s.t, s.t + 1200.0]
		if not p.female: p.cut = "cut"
		s.pigs.append(p); ids.append(p.id)
	s.raise.jobs.append(j); s.raise.offers.erase(o); _host(); _truck("pigs", {"ids": ids, "n": n}, 2.0); if r.kind in D.BARN: _enter(r)
	s.meds += ceili(n / 12.0); var up := int(n * o.fee * D.RAISING.up); s.raise.n.cash += up; _earn(up, "raising"); _tip("raise")
	_done("finish" if r.kind == "finish" else "pen"); _done("group" if r.kind == "finish" else "pigs")
	_say("raise", {"r": o.k, "n": n, "up": up, "room": rid}); return ""

# ---------------------------------------------------------------- somebody else's pigs
func ready(p) -> bool: return not guest(p) and super(p)
func price(p) -> int: return 0 if guest(p) else super(p)
func _from_you(p, r) -> float: return 0.0 if guest(p) else super(p, r)
func room_left(r) -> float: return 0.0 if _hosts.has(r.id) else super(r)
func _i_feed(p) -> bool: return super(p) and not guest(p)      # the other company sends their feed
func guest_n() -> int: return s.pigs.filter(guest).size()
func to_vaccinate(rid: int, tier: String) -> Array: return [] if _hosts.has(rid) else super(rid, tier)
func hernias() -> Array: return super().filter(func(p): return not guest(p))
func shot_list(k: String) -> Array: return super(k).filter(func(p): return not guest(p))
func worm_rooms(from: float) -> Array: return super(from).filter(func(r): return not _hosts.has(r.id))
func _pests(r) -> float: return 0.0 if _hosts.has(r.id) else super(r)      # their own vet has treated them
func keep(id: int) -> String: return T("This pig belongs to %s") % rival_name(_job_of(pig(id)).k) if pig(id) and guest(pig(id)) else super(id)
func move_pig(id: int, rid: int) -> String: return T("These pigs stay together. They belong to %s") % rival_name(_job_of(pig(id)).k) if pig(id) and guest(pig(id)) else super(id, rid)
func _job_of(p) -> Dictionary:
	for j in s.raise.jobs: if j.id == p.get("guest", 0): return j
	return {"k": "banyan", "fee": 0}
func deal_ok(p, d) -> bool: return not guest(p) and super(p, d)
func show_pigs(n := 3) -> Array: return super(n + guest_n()).filter(func(p): return not guest(p)).slice(0, n)
func sell(ids: Array, deal = null) -> String:
	var mine: Array = ids.filter(func(i): var p = pig(i); return p != null and not guest(p))
	return T("These pigs belong to somebody else. A lorry fetches them") if mine.is_empty() and not ids.is_empty() and pig(ids[0]) else super(mine, deal)
func deal_forecast(d) -> int:
	if _hosts.is_empty(): return super(d)
	var all: Array = s.pigs; s.pigs = all.filter(func(p): return not guest(p)); var n: int = super(d); s.pigs = all; return n
func _tick_pen(r, dt: float, away: bool) -> void:
	if _hosts.has(r.id) or r.kind == "quarantine" and guests_only(r): r.trough = trough_max(r)      # their own feed lorry keeps it full
	super(r, dt, away)
func guests_only(r) -> bool: var here: Array = _by.get(r.id, []); return not here.is_empty() and here.all(guest)
## After quarantine they go to the barn that was kept for them.
func _kept_for(p, r) -> bool: return host_job(r.id).get("id", 0) == p.guest if guest(p) else super(p, r)
func remove_room(id: int) -> String: return T("These pigs have to leave first") if _hosts.has(id) else super(id)
func _remove(p, part: float) -> void:
	if guest(p): _job_of(p).fever = true
	super(p, part)
func _taken(p) -> void: if guest(p): _job_of(p).fever = true      # nobody pays a fine for pigs the vets took
func _sold(p) -> void:
	if not guest(p): super(p); return
	var j := _job_of(p); j.got = j.get("got", 0) + 1; s.stats.sold += 1; s.raise.n.pigs += 1; s.raise.n.cash += p.value; _earn(p.value, "raising")
func _tick_business(dt: float) -> void:
	if not _mild:
		s.raise.t -= dt; if s.raise.t <= 0.0: _fresh_offers()
		_job_t -= dt; if _job_t <= 0.0: _job_t = 1.0; for j in s.raise.jobs.duplicate(): _tick_job(j)
	super(dt)
func _tick_job(j) -> void:
	var list := guests_in(j); if list.is_empty(): _settle(j); return
	if s.epi.ban > 0.0: return      # foot-and-mouth: no lorry may come
	var here: Array = list.filter(func(p): return not p.sale and not p.away and not p.out and p.ill != "asf"); if here.is_empty(): return
	if here.filter(func(p): return weight(p) >= D.READY_KG).size() < here.size() * 0.85: return
	var t = null; for q in s.trucks: if q.kind == "market" and q.phase != "out": t = q
	if t == null: t = _truck("market", {"who": j.k}, 0.0)
	for p in here:
		p.plant = false; p.deal = 0; p.value = int(j.fee * (1.0 - D.RAISING.up) * (0.5 if p.ill or p.case else 1.0)); p.sale = t.id; p.room = 0; p.act = "march"; p.path = find_path(Vector2(p.x, p.y), D.TRUCK_STOP + Vector2(1.6, -0.6))
	_file_out(here); if not j.called: j.called = true; _say("raise_out", {"r": j.k, "n": here.size()})
func _settle(j) -> void:
	s.raise.jobs.erase(j); _host(); var lost: int = j.n - j.got; var ok := ceili(j.n * D.RAISING.ok); var plus := 0; var fine := 0; s.raise.n.jobs += 1; s.raise.n.lost += lost
	if lost <= ok: plus = int(j.n * j.fee * D.RAISING.bonus); _earn(plus, "raising"); s.raise.trust[j.k] = trust(j.k) + 1; rival(j.k).like = minf(1.0, rival(j.k).like + 0.04); _rep(1.5)
	elif not j.fever: fine = (lost - ok) * D.RAISING.fine; _pay(fine, "fines"); s.raise.trust[j.k] = maxi(0, trust(j.k) - 1)
	s.raise.n.cash += plus - fine; _say("raise_done", {"r": j.k, "got": j.got, "n": j.n, "lost": lost, "plus": plus, "fine": fine, "all": int(j.got * j.fee * (1.0 - D.RAISING.up) + j.n * j.fee * D.RAISING.up) + plus - fine, "secs": s.t - j.from})

# ---------------------------------------------------------------- the manager
## When the money is too thin to fill a barn with pigs of your own, somebody else's keep it earning.
func _autopilot() -> void:
	super()
	if s.auto.get("raise", false) and s.t > 60.0 and _low(): _auto_raise()
func _low() -> bool:
	var r := raise_rooms(); return not r.is_empty() and s.money < reserve() * 0.6 + stock_cost(main_breed(), D.PRICE_YOUNG) * group_size(r[0], main_breed())
func _auto_raise() -> void:
	var rooms := raise_rooms(); if rooms.is_empty() or s.raise.offers.is_empty() or _closed(1): return
	# A group of your own that is about to move keeps its barn.
	if _wait_for.has("finish") or rooms_of("nursery").any(func(r): var q := due(r); return q.get("act", "") == "finish" and q.left < 240.0) and rooms.size() < 2 and rooms[0].kind == "finish": return
	var o = s.raise.offers[-1]; if raise_n(o, rooms[0]) >= 3 and take_in(o.id, rooms[0].id) == "": _say("auto", {"text": T("Your manager took in pigs from %s") % rival_name(o.k)})
func run_all(on: bool) -> void: super(on); s.auto["raise"] = on
