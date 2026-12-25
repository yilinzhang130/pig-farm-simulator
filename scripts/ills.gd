extends "res://scripts/spread.gd"
## Six more real diseases, each with a decision of its own: piglet diarrhoea, foot-and-mouth, swine flu, circovirus, parvovirus, and worms with mange.
## Facts and sources: docs/what-is-real.md. Times are shortened (a pig-day is five seconds), and chances are estimates made for play.
## Nothing here begins while the player is away.
const GATE_OUT := Vector2(0.5, 21.5)      # where people wait who are at home with the flu
var _shot_t := 0.0
var _epi_t := 0.0

func _fill() -> void:
	var old: bool = not s.has("epi") and s.t > 60.0
	super()
	if not s.has("epi"): s.epi = {}
	s.epi.merge({"next": Ill.EPI.old if old else Ill.EPI.first, "fmd": {}, "fmd_t": Ill.EPI.fmd_first, "ban": 0.0, "cough": {}, "rest": "ask", "kept": 0, "auto": {}})
	if not s.has("shots"): s.shots = {}
	for k in Ill.SHOTS: if not s.shots.has(k): s.shots[k] = bool(s.auto.all)
	if old and s.auto.all: s.epi.rest = "home"
	for r in s.rooms: if not r.has("pests"): r.pests = 0.05
func _pests(r) -> float: return r.get("pests", 0.0)

# ---------------------------------------------------------------- the illness itself
## Fast ones sweep through a barn, and end by themselves. "ends" and "dies" are drawn when the pig falls ill, so good care can still change the second.
func _catch(p, ill: String, src := {}) -> void:
	p.nursed = false
	if Ill.COURSE.has(ill):
		var c: Dictionary = Ill.COURSE[ill]; var baby: bool = p.mum != 0; p.ends = s.t + rng.randf_range(c.lasts[0], c.lasts[1]) * (0.7 if baby else 1.0)
		p.dies = rng.randf() < (c.newborn if baby and p.age < 7.0 else c.baby if baby else c.young if p.kind == "pig" and p.age < 98.0 else c.adult)
	super(p, ill, src)
func _show_ill(p) -> void:
	super(p); if p.ill in Ill.LOUD and p.get("hid", false): p.hid = false; _known(p)      # a whole pen that coughs or cannot stand is hard to miss
func _began(p, ill: String) -> String: return {"pcv": "carrier", "flu": "outside", "ped": "lorry", "fmd": "air"}.get(ill, super(p, ill))
## Circovirus is in most herds. It takes its share of the illness young pigs had anyway.
func _fall_ill(p, filth: float) -> void:
	if p.kind == "pig" and p.mum == 0 and p.age >= Ill.PCV.from and p.age <= Ill.PCV.to and rng.randf() < Ill.PCV.share:
		if can_catch(p, "pcv"): _catch(p, "pcv")
		return
	super(p, filth)
func shut(r) -> bool: return r != null and r.get("shut", 0.0) > s.t
func space(r) -> int: return 0 if shut(r) else super(r)
func _tick_pen(r, dt: float, away: bool) -> void:
	super(r, dt, away)
	var here: Array = _by.get(r.id, []); if here.is_empty(): return
	if not away: r.pests = minf(1.0, _pests(r) + dt * Ill.PESTS.grow * (0.25 if r.kind in D.BARN else 1.0 + 2.0 * dirt(r)))
	var by := {}
	for p in here:
		if p.has("gone") or not Ill.COURSE.has(p.ill): continue
		if s.t >= p.get("ends", 0.0):
			if p.get("dies", false) and not away and not _mild: _lose(p, p.mum != 0)
			else: _over_it(p)
			continue
		if p.get("dies", false) and not away: p.hp = minf(p.hp, 12.0 + 88.0 * (p.ends - s.t) / Ill.COURSE[p.ill].lasts[1])
		if by.has(p.ill): by[p.ill].append(p)
		else: by[p.ill] = [p]
	if away: return
	for ill in by:
		var beta: float = Ill.COURSE[ill].beta; if beta <= 0.0: continue
		var risk: float = beta * by[ill].size() / maxf(4.0, here.size()) * dt * (0.25 if ill == "ped" and shut(r) else 1.0)
		for p in here: if p.ill == "" and rng.randf() < risk * (1.6 if ill == "ped" and p.mum else 1.0) and can_catch(p, ill): _catch(p, ill, _from_pig(by[ill][rng.randi() % by[ill].size()]))
## Well again, and safe from this illness from now on. After circovirus one pig in two stays thin.
func _over_it(p) -> void:
	var ill: String = p.ill; p.ill = ""; p.hid = false; p.dies = false; p.safe = maxf(p.safe, s.t + 40.0); p.vac[ill] = [0.0, 1.0e9]
	if ill == "pcv" and rng.randf() < Ill.PCV.thin and not _mild: p.thin = true
## Rest is the only answer to flu and circovirus, and the law decides about foot-and-mouth.
func can_treat(ill: String) -> bool: return not ill in ["flu", "pcv", "fmd", "asf"]
func _need(kind: String, key: String, r, id: int, urgency: float, job := true, early := false) -> void:
	if kind == "treat": var p = pig(id); if p and (not can_treat(p.ill) or p.get("nursed", false)): return
	super(kind, key, r, id, urgency, job, early)
## Water and salts carry a piglet with diarrhoea through, more often than not.
func _cure(p) -> bool:
	if p.ill != "ped": return super(p)
	s.vet.treated += 1; p.nursed = true
	if p.get("dies", false) and rng.randf() < (Ill.PED.fluids if p.mum else 0.9): p.dies = false; p.hp = maxf(p.hp, 60.0)
	return false
func growth_rate(p, r) -> float: return super(p, r) * (Ill.PCV.slow if p.get("thin", false) else 1.0) * (1.0 - Ill.PESTS.slow * _pests(r) if r else 1.0)
func price(p) -> int: return int(super(p) * (Ill.PCV.price if p.get("thin", false) else 1.0))

## Pigs with flu or sore feet lie down, close together.
func _choose(p, r) -> void:
	if not p.ill in Ill.LOUD or p.st in ["farrow", "nurse"] or p.mum or p.out: super(p, r); return
	var me := Vector2(p.x, p.y); var near = null; var d := 1.0e9
	for q in _by.get(p.room, []): if q.ill == p.ill and q.id < p.id and not q.away: var k := me.distance_to(Vector2(q.x, q.y)); if k < d: d = k; near = q
	if near and d > 1.3 and rng.randf() < 0.5: p.act = "walk"; p.tx = near.x; p.ty = near.y; p.act_t = 3.0
	else: p.act = "sleep"; p.act_t = rng.randf_range(5.0, 9.0)

# ---------------------------------------------------------------- the vaccine plan
func shot_cost(k: String) -> float: return Ill.SHOTS[k].cost
## Who still needs it, for the price on the button.
func shot_list(k: String) -> Array:
	match k:
		"pcv": return s.pigs.filter(func(p): return p.kind == "pig" and p.age >= 14.0 and p.age < Ill.PCV.to and not p.vac.has("pcv") and _handy(p))
		"fmd": return s.pigs.filter(func(p): return p.age >= 40.0 and (not p.vac.has("fmd") or p.vac.fmd[1] < s.t + 40.0) and _handy(p))
		"parvo": return s.pigs.filter(func(p): return p.kind == "sow" and (p.st in ["ready", "rest"] or (p.st == "preg" and p.st_t < 8.0)) and (not p.vac.has("parvo") or p.vac.parvo[1] < s.t + 60.0) and _handy(p))
		"ped": return s.pigs.filter(func(p): return p.kind == "sow" and p.st == "preg" and p.st_t > 78.0 and (not p.vac.has("ped") or p.vac.ped[1] < s.t + 240.0) and _handy(p))
	return []
func _handy(p) -> bool: return p.ill == "" and not p.away and not p.sale and not p.out and not p.has("gone") and room(p.room) != null
func shot_bill(k: String) -> int: return ceili(shot_list(k).size() * shot_cost(k)) if k != "worm" else worm_rooms(0.15).reduce(func(n, r): return n + worm_cost(r), 0)
func set_shot(k: String, on: bool) -> void: s.shots[k] = on; _shot_t = 0.0
## A lesson from an outbreak, turned into a rule.
func follow(k: String) -> void:
	if k == "home": s.epi.rest = "home"
	else: set_shot(k.substr(5), true)
func shot_all() -> void: for k in Ill.SHOTS: s.shots[k] = true
## A breeder's mothers come with their jabs, enough for the litter they carry.
func buy_adult(kind: String, breed: String, rid: int) -> String: var n: int = s.pigs.size(); var why := super(kind, breed, rid); _papers(n); return why
func buy_mothers(breed: String, n: int) -> String: var was: int = s.pigs.size(); var why: String = super(breed, n); _papers(was); return why
func _papers(from: int) -> void: for p in s.pigs.slice(from): if p.kind == "sow": p.vac.parvo = [s.t, s.t + 420.0]
func _jab(p, k: String) -> void:
	_pay(shot_cost(k), "care"); p.vac[k] = [s.t + D.VACCINE_DELAY, s.t + Ill.SHOTS[k].last]; p.jab = s.t
## The vet comes round with a full tray, so this takes no time from the team.
func _give_shots() -> void:
	for k in ["fmd", "pcv", "parvo", "ped"]:
		if not s.shots[k]: continue
		for p in shot_list(k).slice(0, 14):
			if s.money < 60.0: return
			_jab(p, k)
	if not s.shots.worm: return
	for r in worm_rooms(Ill.PESTS.routine):
		if s.money < 60.0 + worm_cost(r) or (_pests(r) < 0.6 and adults_in(r.id).any(func(p): return ready(p))): continue       # not just before a sale: they would have to wait
		deworm(r.id); break
func _birth(sow, hands = null) -> void:
	var n: int = s.pigs.size(); super(sow, hands); if s.pigs.size() == n: return
	var k = s.pigs[-1]; k.vac.erase("parvo"); k.vac.erase("pcv")
	if k.vac.has("ped") and rng.randf() > Ill.PED.milk: k.vac.erase("ped")                # what she passes on in her milk helps most piglets, not all

# ---------------------------------------------------------------- parvovirus: the mother looks well, the litter is small
func _tick_sow(p, r, dt: float, away: bool) -> void:
	var was: String = p.st; super(p, r, dt, away)
	if was != "preg" or p.st != "farrow" or p.vac.get("parvo", [0.0, 0.0])[1] > s.t: return
	if away or _mild: return
	if rng.randf() < (Ill.PARVO.first if p.parity <= 1 else Ill.PARVO.later):
		var n := clampi(roundi(p.total * rng.randf_range(Ill.PARVO.takes[0], Ill.PARVO.takes[1])), 1, maxi(1, p.total - 2)); p.total -= n; p.left = p.total; s.stats.lost += n
		s.epi.parvo = s.epi.get("parvo", 0) + 1; _say("parvo", {"id": p.id, "name": p.name, "n": n, "room": p.room})
	p.vac.parvo = [0.0, s.t + 1500.0]                                                     # she has met it by now

# ---------------------------------------------------------------- worms and mange: nobody dies, the feed is wasted
func worm_rooms(from: float) -> Array: return s.rooms.filter(func(r): return r.kind in D.PENS and _pests(r) > from and not _by.get(r.id, []).is_empty())
func worm_cost(r) -> int: return maxi(1, ceili(adults_in(r.id).size() * shot_cost("worm")))
func deworm(rid: int) -> String:
	var r = room(rid); if r == null or _by.get(rid, []).is_empty(): return T("Nobody here")
	var n := worm_cost(r); if s.money < n: return T("Not enough money")
	_pay(n, "care"); r.pests = 0.03; for p in adults_in(rid): _days(p, Ill.PESTS.days, "ivermectin")
	_say("dewormed", {"room": rid, "cost": n}); return ""
## What the worms and mites of one pen eat, in dollars a month.
func worm_loss(r) -> float: return adults_in(r.id).size() * 26.0 * _pests(r) * Ill.PESTS.slow
func _washed(r) -> void: super(r); r.pests = 0.0
func itchy(p) -> bool: var r = room(p.room); return r != null and _pests(r) > 0.45 and p.id % 3 == 0

# ---------------------------------------------------------------- what comes in from outside
func _tick_care(dt: float) -> void:
	super(dt); var e: Dictionary = s.epi
	_shot_t -= dt; if _shot_t <= 0.0: _shot_t = 1.0; _give_shots()
	if e.cough:
		e.cough.left -= dt; if e.cough.left <= 0.0: let_cough("work")
	_tick_fmd(dt); _epi_t -= dt; if _epi_t > 0.0: return
	_epi_t = 1.0
	if herd() >= Ill.EPI.pigs and s.t > 240.0: e.next -= 1.0; e.fmd_t -= 1.0
	if e.next <= 0.0: e.next = rng.randf_range(Ill.EPI.gap[0], Ill.EPI.gap[1]); _expose()
	# Foot-and-mouth and flu also travel through the air, from one barn to the next.
	for r in s.rooms:
		for ill in ["fmd", "flu"]:
			var n: int = _by.get(r.id, []).filter(func(p): return p.ill == ill).size(); if n == 0 or rng.randf() > Ill.COURSE[ill].air * sqrt(n): continue
			var others: Array = s.pigs.filter(func(p): return p.room != r.id and p.room and can_catch(p, ill) and _same_air(r, room(p.room))); if others.is_empty(): continue
			var p: Dictionary = others[rng.randi() % others.size()]; if has_guard("filter") and _barns.has(p.room) and rng.randf() < 0.75: continue
			_catch(p, ill, {"way": "air", "room": r.id})
func _same_air(_a, _b) -> bool: return true       # a field across the road is too far
## Which illness is about this season. A lorry, a cough or the wind brings it to the gate, and the gate may hold.
func _expose() -> void:
	if s.care.plague or s.epi.fmd or s.epi.cough: s.epi.next = 45.0; return              # one trouble at a time
	var pool := {}; var q := season()
	if s.pigs.any(func(p): return p.mum != 0 or (p.kind == "sow" and p.st in ["preg", "farrow"])): pool.ped = [1.4, 0.6, 1.4, 3.0][q]
	if s.staff.any(func(w): return _can_cough(w)): pool.flu = [1.0, 0.4, 1.8, 2.2][q]
	if s.epi.fmd_t <= 0.0 and herd() >= Ill.EPI.fmd_pigs: pool.fmd = 2.4
	if pool.is_empty(): return
	var roll: float = rng.randf() * pool.values().reduce(func(a, b): return a + b, 0.0); var ill: String = pool.keys()[-1]
	for k in pool:
		roll -= pool[k]
		if roll <= 0.0: ill = k; break
	expose(ill)
func expose(ill: String) -> void:
	match ill:
		"ped":
			if has_guard("wheel") and rng.randf() < 0.85: _kept("ped", "wheel"); return
			if not _barns.is_empty() and showers_on() and rng.randf() < 0.5: _kept("ped", "shower"); return
			var list: Array = s.pigs.filter(func(p): return can_catch(p, "ped") and room(p.room) != null and (p.mum != 0 or p.kind == "sow")); if list.is_empty(): _kept("ped", "vaccine"); return
			var one: Dictionary = list[rng.randi() % list.size()]; _catch(one, "ped", {"way": "lorry"})
		"flu":
			var sick: Array = s.staff.filter(_can_cough); if sick.is_empty(): return
			var w: Dictionary = sick[rng.randi() % sick.size()]; s.epi.cough = {"id": w.id, "name": w.name, "left": Ill.EPI.ask}
			if s.epi.rest == "ask": _say("cough", {"id": w.id, "name": w.name})
			else: let_cough(s.epi.rest)
		"fmd": s.epi.fmd = {"stage": "near", "t": rng.randf_range(Ill.FMD.near[0], Ill.FMD.near[1]), "left": 0.0, "told": false, "lost": 0, "paid": 0.0, "where": D.PLACES[int(s.t) % D.PLACES.size()]}; _say("fmd_near", {"where": s.epi.fmd.where, "bill": shot_bill("fmd")})
func _kept(ill: String, by: String) -> void: s.epi.kept += 1; _say("kept_out", {"ill": ill, "by": by})

# ---------------------------------------------------------------- a helper with a cough
func _can_cough(w) -> bool: return not w.you and not w.held and not apart(w) and w.get("off", 0.0) < s.t and w.get("flu", 0.0) < s.t
func let_cough(how: String) -> void:
	var c: Dictionary = s.epi.cough; s.epi.cough = {}; if c.is_empty(): return
	var w = person(c.id); if w == null: return
	if how == "home": _drop_job(w); w.queue = []; w.rest = false; w.off = s.t + Ill.EPI.home; _kept("flu", "home"); _say("sent_home", {"name": w.name})
	else: w.flu = s.t + Ill.EPI.home
func off_sick(w) -> bool: return w.get("off", 0.0) > s.t
func _washing(w, dt: float, speed: float) -> bool:
	if super(w, dt, speed): return true
	if not off_sick(w): return false
	_go(w, GATE_OUT, dt, speed); return true
func inside(w) -> bool: return super(w) or (off_sick(w) and Vector2(w.x, w.y).distance_to(GATE_OUT) < 0.8)
func _job_done(w) -> void:
	super(w); var r = room(w.job.room) if w.job else null; if r == null: return
	if w.get("flu", 0.0) > s.t and rng.randf() < Ill.EPI.cough: _first("flu", r, {"way": "cough", "who": w.name, "you": w.you, "room": 0})
	# Piglet diarrhoea needs very little muck on a boot.
	var here: bool = _by.get(r.id, []).any(func(p): return p.ill == "ped")
	if here: w.scour = r.id
	elif w.get("scour", 0) and w.scour != r.id:
		var from = room(w.scour); var risk: float = Ill.PED.boots * (0.2 if has_guard("boots") else 1.0) * (0.05 if _barns.has(r.id) and s.hyg.rule == "every" else 1.0) * (0.15 if shut(from) else 1.0)
		if rng.randf() < risk: _first("ped", r, {"way": "boots", "who": w.name, "you": w.you, "room": w.scour})
		w.scour = 0
func _first(ill: String, r, src: Dictionary) -> void:
	var list: Array = _by.get(r.id, []).filter(func(p): return can_catch(p, ill)); if list: _catch(list[rng.randi() % list.size()], ill, src)

# ---------------------------------------------------------------- piglet diarrhoea: close the birth barn
func can_shut(r) -> bool: return r != null and not shut(r) and _by.get(r.id, []).any(func(p): return p.ill == "ped" and not p.get("hid", false))
func shut_cost(r) -> int: return 12 + 6 * _by.get(r.id, []).filter(func(p): return p.kind == "sow").size()
func shut_barn(rid: int) -> String:
	var r = room(rid); if r == null: return T("Already gone")
	if shut(r): return T("It is closed already")
	if s.money < shut_cost(r): return T("Not enough money")
	_pay(shut_cost(r), "care"); r.shut = s.t + Ill.PED.shut; _say("shut", {"room": rid}); return ""

# ---------------------------------------------------------------- foot-and-mouth: the law decides
func _known(p, by := "") -> void:
	super(p, by); if p.ill != "fmd": return
	var g: Dictionary = s.epi.fmd
	if g.is_empty(): g = {"stage": "near", "t": 0.0, "left": 0.0, "told": false, "lost": 0, "paid": 0.0, "where": ""}; s.epi.fmd = g
	if not g.told: g.told = true; g.stage = "here"; g.left = Ill.FMD.ask; _say("fmd_here", {"id": p.id, "name": p.name, "room": p.room})
func fmd_pigs() -> Array: return s.pigs.filter(func(p): return p.ill == "fmd" and not p.has("gone"))
## Every pig in a pen with a case goes, sick or not.
func fmd_ring() -> Array:
	var rooms := {}; for p in fmd_pigs(): rooms[p.room] = true
	return s.pigs.filter(func(p): return rooms.has(p.room) and not p.sale and not p.away and not p.has("gone"))
func fmd_pay(part: float) -> int: return fmd_ring().reduce(func(n, p): return n + (15 if p.mum else int(_worth_well(p) * part)), 0)
func _tick_fmd(dt: float) -> void:
	var e: Dictionary = s.epi; var g: Dictionary = e.fmd
	if e.ban > 0.0:
		e.ban = maxf(0.0, e.ban - dt); if e.ban == 0.0: _say("ban_over", {})
	if g.is_empty(): return
	match g.stage:
		"near":
			g.t -= dt; if g.t > 0.0: return
			var cover: Array = s.pigs.filter(_handy); var open: Array = cover.filter(func(p): return can_catch(p, "fmd")); var chance: float = Ill.FMD.comes * (0.55 if has_guard("wheel") else 1.0) * (0.6 if s.care.shut else 1.0) * (0.7 if has_guard("lock") and showers_on() else 1.0)
			if open.is_empty() or rng.randf() > open.size() / maxf(1.0, cover.size()): _kept("fmd", "vaccine"); _fmd_end()
			elif rng.randf() > chance: _kept("fmd", "wheel" if has_guard("wheel") else "luck"); _fmd_end()
			else: g.stage = "here"; _catch(open[rng.randi() % open.size()], "fmd", {"way": "air"})
		"here":
			if not g.told: return
			if fmd_pigs().is_empty(): _fmd_end(); return      # they got over it while the player was away
			g.left -= dt; if g.left <= 0.0: _report(Ill.FMD.late); _say("fmd_found", {})
		"hidden":
			if fmd_pigs().is_empty(): _fmd_end()
			elif rng.randf() < dt * Ill.FMD.talk: _caught_out()
		"ban": if e.ban <= 0.0 and fmd_pigs().is_empty(): _fmd_end()
func _fmd_end() -> void: var g: Dictionary = s.epi.fmd; s.epi.fmd = {}; s.epi.fmd_t = rng.randf_range(Ill.FMD.gap[0], Ill.FMD.gap[1]); if g.get("told", false): _say("fmd_over", {"lost": g.lost, "paid": int(g.paid)})
func report_fmd() -> String:
	if s.epi.fmd.get("stage", "") not in ["here", "hidden"]: return T("There is nothing to report")
	_report(Ill.FMD.pay); _rep(4.0); return ""
func hide_fmd() -> void: if s.epi.fmd.get("stage", "") == "here": s.epi.fmd.stage = "hidden"
## The vets take every pig of the pens that have it and pay for them. The rest get a free vaccine, and no lorry may come for a while.
func _report(part: float) -> void:
	var g: Dictionary = s.epi.fmd; var list := fmd_ring(); var paid := 0
	for p in list: paid += 15 if p.mum else int(_worth_well(p) * part)
	for p in list: _ended(p, "taken"); _taken(p); p.gone = true
	s.money += paid; s.books["in"].grants = s.books["in"].get("grants", 0.0) + paid; g.lost += list.size(); g.paid += paid
	s.pigs = s.pigs.filter(func(p): return not p.has("gone")); _index()
	for p in s.pigs: if _handy(p) and (not p.vac.has("fmd") or p.vac.fmd[1] < s.t + 40.0): p.vac.fmd = [s.t + D.VACCINE_DELAY, s.t + Ill.SHOTS.fmd.last]
	s.epi.ban = Ill.FMD.ban; for d in s.deals: d.due += Ill.FMD.ban / D.DAY
	g.stage = "ban"; g.told = true; _say("fmd_cleared", {"n": list.size(), "paid": paid})
func _taken(_p) -> void: pass
func _caught_out() -> void:
	var fine := int(clampf(s.money * 0.2, 0.0, 400.0 + 30.0 * herd())); _pay(fine, "fines"); _rep(-18.0); _report(0.0); _say("fmd_caught", {"fine": fine})
## Why no pig may leave the farm just now.
func stopped() -> String: var n := ceili(s.epi.ban / D.DAY); return T("The vets have stopped all lorries because of foot-and-mouth. They may drive again in %d day%s") % [n, "" if n == 1 else T("s")] if n > 0 else ""
func sell(ids: Array, deal = null) -> String:
	if stopped(): return stopped()
	var n: int = s.pigs.filter(func(p): return p.sale != 0).size(); var why := super(ids, deal)
	if why == "" and s.epi.fmd.get("stage", "") in ["here", "hidden"] and s.epi.fmd.told and s.pigs.filter(func(p): return p.sale != 0).size() > n and rng.randf() < Ill.FMD.found: _caught_out()
	return why
func _closed(n := 0) -> String: return T("The vets have closed the farm because of foot-and-mouth") if n > 0 and s.epi.ban > 0.0 else super(n)

# ---------------------------------------------------------------- what would have stopped it, and where the risk is
func curbs(o: Dictionary, a: Dictionary) -> Array:
	if not o.ill in Ill.NEW: return super(o, a)
	var out := []; var w: Dictionary = o.ways
	if w.has("lorry"): out.append(["wheel"])
	if w.has("cough"): out.append(["home"])
	if w.has("boots"): out.append(["shower" if not _barns.is_empty() else "boots"])
	if Ill.SHOTS.has(o.ill): out.append(["shot_" + o.ill])
	if o.ill == "ped" and w.get("pig", 0) > 1: out.append(["shut"])
	if o.ill == "fmd": out.append(["report"])
	return out
func room_risk(r) -> Dictionary:
	var q := super(r)
	if _pests(r) > 0.45: q.why.append(["pests"])
	if s.epi.fmd.get("stage", "") == "near" and _by.get(r.id, []).any(func(p): return can_catch(p, "fmd")): q.why.push_front(["fmd"])
	if q.level == 0 and q.why: q.level = 1
	return q
func catch_up(seconds: float) -> Dictionary:
	for p in s.pigs: if p.get("dies", false): p.dies = false
	for w in s.staff: w.off = 0.0; w.flu = 0.0
	if s.epi.cough: s.epi.cough = {}
	return super(seconds)

# ---------------------------------------------------------------- autopilot
func _auto_ills() -> void:
	if s.epi.cough: let_cough("home")
	if s.epi.fmd.get("stage", "") in ["here", "hidden"] and s.epi.fmd.told: if report_fmd() == "": _say("auto", {"text": T("Reported foot-and-mouth disease to the vets at once")})
	if s.epi.fmd and not s.shots.fmd: set_shot("fmd", true); _say("auto", {"text": T("Vaccinating against foot-and-mouth disease")})
	for r in s.rooms: if can_shut(r) and s.money > shut_cost(r) + 100.0 and shut_barn(r.id) == "": _say("auto", {"text": T("Closed the %s to stop piglet diarrhoea") % room_name(r).to_lower()}); return
	if not s.shots.worm: for r in worm_rooms(0.5): if s.money > reserve() + worm_cost(r): deworm(r.id); return
func reserve() -> float: return 400.0
