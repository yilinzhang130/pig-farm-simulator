extends "res://scripts/hygiene.gd"
## Medicine and surgery: real drugs and their waiting times, piglet care, births that get stuck, operations, embryo transfer,
## and the man who sells a powder that is against the law. Nothing here goes wrong while the player is away.

const PIG := {"wd": 0.0, "drug": "", "cut": "", "m2": 0.0, "whole": false, "iron": true, "flaw": "", "case": "", "case_t": 0.0, "todo": [], "slow": -1, "stuck": {}, "scar": false, "donor": {}, "dope": false, "op": "", "sore": false, "leave": false, "no_op": 0.0, "early": false, "table": false}
var _vet_t := 0.0
var _risky := false

func _fill() -> void:
	var old: bool = not s.has("vet") and s.t > 60.0
	super()
	if not s.has("vet"): s.vet = {}
	s.vet.merge({"iron": true, "males": "cut", "best": false, "pain": true, "cure": "right", "heat": "late" if s.mode == "modern" or s.auto.all else "ask", "start": s.mode == "modern" or s.auto.all,
		"ops": [], "done": 0, "well": 0, "tests": 0, "treated": 0, "stock": [], "caller": {}, "dealer": {}, "dealer_t": 500.0 if old else D.DEALER.first, "dealt": 0, "doctors": [], "log": []})
	s.auto.merge({"vet": s.auto.all})
	for p in s.pigs:
		if not p.has("wd"): p.merge(PIG.duplicate(true)); if not p.female: p.cut = "old"      # males from before can still become fathers
	if s.vet.doctors.is_empty(): _new_doctors()
	_reset_ops()
func _make_pig(kind: String, breed: String, r: int, age: float) -> Dictionary:
	var p := super(kind, breed, r, age); p.merge(PIG.duplicate(true))
	if kind == "pig": p.iron = age > 1.0; p.cut = "cut" if age > 1.0 and not p.female else ""      # bought pigs have had their piglet care
	return p

# ---------------------------------------------------------------- treatment, and the wait before slaughter
func med_price() -> int: return D.CURE_WAYS[s.vet.cure].price
func _days(p, n: float, drug: String) -> void: if n > p.wd: p.wd = n; p.drug = drug
## One dose. The right drug always works; the cheap one sometimes does not.
func _cure(p) -> bool:
	s.vet.treated += 1; p.sore = false
	if s.vet.cure == "broad": _days(p, D.BROAD.days, D.BROAD.drug); return rng.randf() >= D.BROAD.fail
	var c: Array = D.CURES.get(p.ill, ["penicillin", 0.0]); _days(p, c[1], c[0]); return true
func ready(p) -> bool: return super(p) and p.wd <= 0.0 and p.op == "" and p.case != "prolapse"
func waits(p) -> bool: return p.wd > 0.0
## Its line in a list says what is wrong, not how long until it is grown.
func troubled(p) -> bool: return p.case != "" or p.op != "" or p.table or p.back != 0
## A male left whole, or vaccinated too late, may smell when cooked.
func tainted(p) -> bool: return p.kind == "pig" and not p.female and (p.cut in ["", "m1"] or (p.cut == "m2" and p.age < p.m2 + 28.0)) and weight(p) >= 80.0
## What a buyer with a contract accepts.
func sound(p) -> bool: return p.case == "" and not tainted(p)
func price(p) -> int:
	var n := super(p); if p.kind != "pig": return n
	return int(n * (D.CASES[p.case].price if p.case else 1.0) * (D.TAINT if tainted(p) else 1.0) * (D.DEALER.boost if p.dope else 1.0))
func growth_rate(p, r) -> float:
	var k := super(p, r)
	if p.kind != "pig": return k
	if not p.iron and p.age > 8.0 and p.age < 75.0: k *= D.PALE
	if p.case: k *= 0.96 if p.case == "hernia" else 0.2
	if not p.female and p.cut in ["", "m1"] and p.age > 21.0: k *= D.LEAN
	return k
func stage(p) -> String:
	if p.room and p.op == "" and not p.out and s.rooms.any(func(r): return r.id == p.room and r.kind == "surgery"): return T("Recovering")
	if p.table: return T("On the table")
	if p.op: return T("Waiting for the surgeon")
	if p.stuck: return T("Stuck birth")
	if p.donor: return T("Giving embryos")
	if p.kind == "sow" and quiet_sow(p): return T("Not in heat")
	if p.case and not p.sale: return D.CASES[p.case].name
	if p.wd > 0.0 and p.kind == "pig" and not p.mum and weight(p) >= D.READY_KG: return T("Cannot be sold for %d days") % ceili(p.wd)
	return super(p)
## Pigs with medicine still in them stay behind, unless the player insists.
func sell(ids: Array, deal = null) -> String:
	if _risky: return super(ids, deal)
	var held := 0; var list := []
	for p in s.pigs:
		if not ids.has(p.id): continue
		if p.wd > 0.0 or p.op or p.donor: held += 1
		else: list.append(p.id)
	if list.is_empty() and held:
		var p = pig(ids[0]); return T("%s is waiting for the surgeon") % p.name if p.op or p.donor else T("%s has had %s. Wait %d more days before selling") % [p.name, T(p.drug), ceili(p.wd)]
	return super(list, deal)
func sell_early(ids: Array) -> String:
	for i in ids: var p = pig(i); if p: p.early = true
	_risky = true; var why := sell(ids); _risky = false; return why
func _sold(p) -> void:
	if not _mild and p.early and p.wd > 0.0 and rng.randf() < D.RESIDUE.chance:
		var fine := int(p.value * D.RESIDUE.fine); s.vet.tests += 1; _pay(fine, "fines"); _rep(-D.RESIDUE.rep); p.value = 0; _say("residue", {"name": p.name, "drug": p.drug, "fine": fine})
	elif not _mild and p.dope: _check_load(p)
	super(p)
func keep(id: int) -> String:
	var p = pig(id)
	if p and not p.female and p.cut in ["cut", "m1", "m2"]: return T("%s was %s, so he cannot be a father. For one of your own, open a male piglet and choose \"Keep him whole\"") % [p.name, T("castrated") if p.cut == "cut" else T("vaccinated")]
	if p and (p.op or p.case): return T("%s needs a surgeon first") % p.name
	return super(id)

# ---------------------------------------------------------------- piglets: iron, and what to do with the males
func _to_cut(k) -> bool: return s.vet.males == "cut" and not k.female and k.cut == "" and not k.whole and k.flaw != "scrotal"
func _wants_care(k) -> bool: return k.mum != 0 and k.age >= 3.0 and k.age < 20.0 and ((s.vet.iron and not k.iron) or _to_cut(k))
func whole(id: int, on: bool) -> String:
	var p = pig(id); if p == null or p.female or p.cut not in ["", "old"]: return T("It is too late for that")
	p.whole = on; return ""
func _best_male(kids: Array):
	var best = null
	for k in kids: if not k.female and k.cut == "" and k.flaw == "" and (best == null or k.growth + k.meat + k.hardy + k.litter > best.growth + best.meat + best.hardy + best.litter): best = k
	return best
func _care_for(w, k) -> void:
	if s.vet.iron and not k.iron: k.iron = true; _pay(D.DRUGS.iron.cost, "care")
	if _to_cut(k):
		k.cut = "cut"; _pay(D.CUT_COST + (D.PAIN_COST if s.vet.pain else 0.0), "care"); k.mood = maxf(0.0, k.mood - (0.10 if s.vet.pain else 0.35)); k.hp = maxf(40.0, k.hp - (3.0 if s.vet.pain else 12.0))
		var r = room(k.room); if rng.randf() < 0.012 * (1.0 + 2.0 * (dirt(r) if r else 0.0)) * (1.0 if s.vet.pain else 1.6) / w.care: _get_wound(k)
func _get_wound(p) -> void: if p.ill == "": p.ill = "wound"; p.ill_t = 0.0; _show_ill(p)

# ---------------------------------------------------------------- mothers: heat, timing and birth
func recover(p) -> float: return D.RECOVER * (1.0 - gift(p, "rest"))
func quiet_sow(p) -> bool: return p.kind == "sow" and p.st == "rest" and p.slow == 1 and p.st_t < recover(p) - 4.5
func _quiet_chance(p) -> float: return ((D.QUIET.first if p.parity <= 1 else D.QUIET.other) + (D.QUIET.thin if p.cond < 45.0 else 0.0)) * (1.0 - gift(p, "rest"))
## Orders an injection for a mother: "heat", "start" or "oxy".
func give(id: int, drug: String, by_me := true) -> String:
	var p = pig(id); if p == null or p.kind != "sow": return T("That is for mothers")
	if p.away or room(p.room) == null: return T("She is not here yet")
	if p.todo.has(drug): return T("Already on the way")
	match drug:
		"heat":
			if not quiet_sow(p): return T("She does not need it")
		"start":
			if p.st != "preg" or p.st_t < D.TO_BIRTH: return T("It is too early for this")
		"oxy":
			if p.st != "farrow" or p.stuck.is_empty(): return T("She is pushing well on her own. Oxytocin now would do harm")
	if s.money < D.DRUGS[drug].cost: return T("Not enough money")
	_pay(D.DRUGS[drug].cost, "care"); p.todo.append(drug); if by_me: request("jabs:%d" % p.room)
	return ""
func _inject(p, drug: String) -> void:
	p.jab = s.t
	match drug:
		"heat":
			if p.st == "rest" and p.slow == 1:
				if rng.randf() < D.QUIET.works: p.slow = 0; p.st_t = maxf(p.st_t, recover(p) - 4.0); _say("drug", {"id": p.id, "text": T("%s should be in heat within four days") % p.name})
				else: _say("drug", {"id": p.id, "text": T("The injection did nothing for %s") % p.name, "bad": true})
		"start": if p.st == "preg": p.soon = p.st_t < D.LABOUR.early; p.term = minf(p.get("term", D.GESTATION), p.st_t + 0.9)
		"oxy": _oxytocin(p)
		"m1": p.cut = "m1"; _pay(D.DRUGS.males.cost, "care")
		"m2": p.cut = "m2"; p.m2 = p.age; _pay(D.DRUGS.males.cost, "care")
		"fsh": if p.donor: p.donor.n += 1; p.donor.next = s.t + D.DAY; if p.donor.n >= 3: _collect(p)
## Altrenogest for a whole barn: mothers who are out of step come into heat on the same day.
func out_of_step(rid: int) -> Array: return _by.get(rid, []).filter(func(p): return p.kind == "sow" and p.st in ["ready", "rest"] and p.order.is_empty() and p.donor.is_empty() and p.op == "" and not p.away)
func step_cost(rid: int) -> int: return out_of_step(rid).size() * D.DRUGS.step.cost
func in_step(rid: int) -> String:
	var list := out_of_step(rid); if list.size() < 2: return T("This needs two or more mothers who are not expecting")
	if s.money < step_cost(rid): return T("Not enough money")
	_pay(step_cost(rid), "care"); for p in list: p.st = "rest"; p.slow = 0; p.st_t = recover(p) - D.STEP_DAYS; p.todo.erase("heat"); p.erase("since")
	_say("drug", {"id": 0, "text": T("%d mothers will come into heat together in %d days") % [list.size(), int(D.STEP_DAYS)]}); return ""
func expected_litter(sow, f) -> float:
	if f.has("eggs"): return minf(14.0, f.eggs * D.EGGS.take) * (0.75 + 0.25 * sow.cond / 100.0)
	return super(sow, f) * (0.9 if sow.scar else 1.0)
func _tick_sow(p, r, dt: float, away: bool) -> void:
	if p.donor: return                                   # her cycle waits for the surgeon
	if p.stuck:
		if away: _freed(p)
		else: _tick_stuck(p, dt); return
	if p.st == "farrow" and not p.has("snag"): p.snag = _snag(p, r) if not away else -1
	super(p, r, dt, away)
	match p.st:
		"preg": if not p.has("term"): p.term = D.GESTATION + rng.randf_range(-1.0, 3.0); p.soon = false
		"farrow": if p.get("snag", -1) >= 0 and p.total - p.left >= p.snag and p.left > 0 and not away: _get_stuck(p)
		"rest":
			if p.slow < 0:
				p.slow = 1 if not away and rng.randf() < _quiet_chance(p) else 0; if p.slow == 1: p.st_t -= D.QUIET.days
			if p.slow == 1 and s.vet.heat != "ask" and not away and p.todo.is_empty() and quiet_sow(p) and s.t > p.get("shot", -99.0) + 40.0: if give(p.id, "heat", false) == "": p.shot = s.t
	if p.st != "rest" and p.slow != -1: p.slow = -1
	if p.todo and ((p.st != "preg" and p.todo.has("start")) or (p.slow != 1 and p.todo.has("heat")) or p.todo.has("oxy")): p.todo.clear()      # no longer needed (a stuck birth never gets this far)
	if p.st != "farrow" and p.has("snag"): p.erase("snag")
	if p.st != "preg" and p.has("term"): p.erase("term")
	if p.st == "nurse" and p.get("soon", false): p.soon = false
func _snag(p, r) -> int:
	var L := D.LABOUR; var k: float = L.rate + (L.first if p.parity <= 1 else L.old if p.parity >= 6 else 0.0) + (L.scar if p.scar else 0.0) + (L.thin if p.cond < 40.0 or absf(strain(p, r)) > 6.0 else 0.0)
	return clampi(int(p.total * rng.randf_range(0.2, 0.7)), 1, maxi(1, p.total - 2)) if rng.randf() < k and p.total > 3 else -1
func _get_stuck(p) -> void:
	p.snag = -1; p.stuck = {"t": 0.0, "why": "tired" if rng.randf() < D.LABOUR.tired else "blocked", "hands": 0, "again": true, "oxy": 0, "dead": 0}; _tip("stuck"); _say("stuck", {"id": p.id, "name": p.name, "room": p.room})
func _tick_stuck(p, dt: float) -> void:
	var q: Dictionary = p.stuck; var L := D.LABOUR; q.t += dt; p.act = "nurse"; p.act_t = 4.0
	if q.t > L.grace + L.each * q.dead and p.left > 0: q.dead += 1; p.left -= 1; s.stats.lost += 1; _say("stillborn", {"name": p.name, "x": p.x, "y": p.y})
	if p.left <= 0 or q.t > L.end:
		s.stats.lost += maxi(0, p.left); p.left = 0; _freed(p); p.hp = minf(p.hp, 42.0); _get_wound(p); _say("birth_lost", {"name": p.name})
func _freed(p) -> void: p.stuck = {}; p.helped = true
func _oxytocin(p) -> void:
	var q: Dictionary = p.stuck; if q.is_empty(): return
	q.oxy += 1
	if q.why == "tired" and q.oxy <= 2 and rng.randf() < D.LABOUR.oxy: _freed(p); _say("unstuck", {"name": p.name, "how": "oxy", "x": p.x, "y": p.y}); return
	# Pushing harder against a piglet that lies across, or a third dose, kills.
	if q.why == "blocked" or q.oxy > 2:
		if p.left > 0: p.left -= 1; q.dead += 1; s.stats.lost += 1
		p.hp = maxf(20.0, p.hp - 14.0); _say("drug", {"id": p.id, "text": T("Oxytocin made it worse for %s") % p.name, "bad": true})
	else: _say("drug", {"id": p.id, "text": T("%s is still too tired to push") % p.name, "bad": true})
func try_again(id: int) -> String:
	var p = pig(id); if p == null or p.stuck.is_empty(): return T("She does not need it any more")
	p.stuck.again = true; request("stuck:%d" % id); return ""
func _birth(sow, hands = null) -> void:
	var n: int = s.pigs.size(); super(sow, hands); if s.pigs.size() == n: return
	var k = s.pigs[-1]; if _mild: k.iron = true; return
	if rng.randf() < D.HERNIA.navel: k.flaw = "navel"
	elif not k.female and rng.randf() < D.HERNIA.scrotal * 2.0: k.flaw = "scrotal"      # one pig in a hundred, and only males
	if sow.get("soon", false): k.growth *= 0.92; k.hp = 55.0; if rng.randf() < 0.4: k.gone = true; s.stats.lost += 1

# ---------------------------------------------------------------- things a surgeon puts right
func _tick_pen(r, dt: float, away: bool) -> void:
	super(r, dt, away)
	var days := dt / D.DAY; var shots: bool = s.vet.males == "shots"
	for p in _by.get(r.id, []):
		if p.has("gone"): continue
		if p.wd > 0.0: p.wd = maxf(0.0, p.wd - days)
		if p.kind != "pig" or away: continue
		if p.case: _tick_case(p, dt)
		elif p.flaw and p.age > D.HERNIA.shows:
			p.case = "hernia"
		elif p.mum == 0 and p.age > D.PROLAPSE.from and p.age < D.PROLAPSE.to and p.ill != "asf":
			var k: float = D.PROLAPSE.rate * (4.0 if p.ill in D.COUGH else 1.0) * (2.0 if strain(p, r) < -3.0 else 1.0) * (1.6 if r.crowd > 1.05 else 1.0)
			if rng.randf() < k * dt: p.case = "prolapse"; p.case_t = 0.0; _tip("prolapse"); _say("prolapse", {"id": p.id, "name": p.name, "room": p.room})
		if not p.female and p.mum == 0 and p.todo.is_empty() and not p.whole:
			if (shots and p.cut == "" and p.age >= D.SHOT1 and p.age < 130.0): p.todo.append("m1")
			elif p.cut == "m1" and p.age >= D.SHOT2: p.todo.append("m2")
func _tick_case(p, dt: float) -> void:
	p.case_t += dt
	if p.case == "prolapse":
		if p.op == "" or p.case_t > 60.0: p.hp -= D.PROLAPSE.drain * dt
		if p.hp <= 0.0: _lose(p)
	elif p.op == "" and p.age > 95.0 and rng.randf() < D.HERNIA.bad * dt: _say("hernia_bad", {"name": p.name}); _lose(p)
## Takes a pig out of its misery. Nobody thinks less of you for it.
func let_go(id: int) -> String:
	var p = pig(id); if p == null: return T("Already gone")
	for k in litter(p): _foster(k, p)
	_leave(p, "lost"); p.gone = true; s.stats.lost += 1; _say("put_down", {"name": p.name, "x": p.x, "y": p.y}); s.pigs = s.pigs.filter(func(q): return not q.has("gone")); _index(); return ""
## A piglet without a mother goes to another one who is nursing nearby.
func _foster(k, from) -> void:
	for q in s.pigs:
		if q.kind == "sow" and q.id != from.id and q.st == "nurse" and q.room == from.room and _kids.get(q.id, 0) < 15 and not q.has("gone"): k.mum = q.id; k.crate = q.crate; _kids[q.id] = _kids.get(q.id, 0) + 1; return
	k.gone = true; s.stats.lost += 1

# ---------------------------------------------------------------- the surgeon and the operations
func theatre(): for r in s.rooms: if r.kind == "surgery": return r
func has_surgeon() -> bool: return s.staff.any(func(w): return w.get("vet", 0.0) > 0.0)
func surgeon_here() -> bool: return has_surgeon() or not s.vet.caller.is_empty()
func person(id: int):
	var w = super(id); return w if w != null else s.vet.caller if s.vet.caller.get("id", -1) == id else null
func guests() -> Array:
	var out := super(); if not s.vet.caller.is_empty() and s.vet.caller.wait <= 0.0: out.append(s.vet.caller)
	if not s.vet.dealer.is_empty(): out.append(s.vet.dealer)
	return out
func table_spot(r) -> Vector2: return Vector2(r.x + r.w * 0.40, r.y + r.h * 0.5 + 0.10)
## Two beds along the right wall. The one at the back is used first, because the front wall hides the other.
func bed_spot(p, r) -> Vector2:
	var back: bool = p.get("bed", 0) == 0; return Vector2(r.x + r.w - 0.75, r.y + 0.75 if back == (r.side != 2) else r.y + r.h - 0.75)
func _free_bed(p, r) -> int: return 1 if _by.get(r.id, []).any(func(q): return q.id != p.id and not q.op and not q.table and q.get("bed", 0) == 0) else 0
func op_cost(kind: String) -> int: return D.OPS[kind].kit + (D.PAIN.cost if s.vet.pain else 0) + (0 if surgeon_here() else D.CALLOUT)
func _risk(skill: float, p, table: bool) -> float:
	var r = room(p.room); return (1.0 if table else 1.9 + 1.4 * (dirt(r) if r else 0.0)) / pow(skill, 1.5) * (1.0 + (100.0 - p.hp) / 90.0) * (1.0 if s.vet.pain else 1.3)
## How likely an operation is to go well, with the best surgeon you can get today.
func op_chance(p, kind: String) -> float:
	var skill: float = s.staff.reduce(func(n, w): return maxf(n, w.get("vet", 0.0)), 0.0); if skill <= 0.0: skill = 1.0
	return clampf(1.0 - (1.0 - D.OPS[kind].good) * _risk(skill, p, theatre() != null and kind != "csec"), 0.3, 0.99)
func why_not_op(p, kind: String) -> String:
	if p.op: return T("Already on the list")
	if s.t < p.no_op: return T("%s has to heal first") % p.name
	if p.away or p.out or p.sale or room(p.room) == null: return T("%s is not in a pen") % p.name
	if p.ill == "asf": return T("No surgeon goes near African swine fever")
	if room(p.room).kind == "quarantine": return T("Wait until the quarantine is over")
	if kind == "hernia" and (p.case != "hernia" or p.mum): return T("The piglet has to leave its mother first") if p.mum else T("There is no hernia")
	if kind == "prolapse" and p.case != "prolapse": return T("That has been put right")
	if kind == "csec" and p.stuck.is_empty(): return T("She does not need it any more")
	if kind == "embryo" and theatre() == null: return T("Build a surgery room first")
	if not surgeon_here() and s.care.shut: return T("The gate is closed, so the district surgeon cannot come. Open it in Care, or hire your own")
	return T("Not enough money") if s.money < op_cost(kind) else ""
func order_op(id: int, kind: String) -> String:
	var p = pig(id); if p == null: return T("Already gone")
	var why := why_not_op(p, kind); if why: return why
	_pay(op_cost(kind), "surgery"); if not surgeon_here(): _call_surgeon()
	p.op = kind; p.leave = false; s.vet.ops.append({"pig": id, "kind": kind}); _needs_t = 0.0; _say("op_ordered", {"name": p.name, "kind": kind, "own": has_surgeon()}); return ""
## One call, every hernia on the farm.
func hernias() -> Array: return s.pigs.filter(func(p): return p.case == "hernia" and p.age >= D.HERNIA.from and p.mum == 0 and why_not_op(p, "hernia") in ["", T("Not enough money")])
func hernia_bill() -> int: var n := hernias().size(); return n * (D.OPS.hernia.kit + (D.PAIN.cost if s.vet.pain else 0)) + (0 if surgeon_here() or n == 0 else D.CALLOUT)
func fix_hernias() -> String:
	if hernias().is_empty(): return T("Nobody has a hernia right now")
	if s.money < hernia_bill(): return T("Not enough money")
	for p in hernias(): var why := order_op(p.id, "hernia"); if why: return why
	return ""
func _call_surgeon() -> void:
	var c := _guest("surgeon", D.DOCTORS[rng.randi() % D.DOCTORS.size()], Vector2(0.5, 21.5)); c.merge({"vet": 1.0, "care": 1.2, "wait": 5.0, "idle": 0.0, "tend": "", "tend_id": 0, "quirk": ""}); s.vet.caller = c
	_contact("visitor"); _say("surgeon_called", {"name": c.name})
func _op_of(id: int): for o in s.vet.ops: if o.pig == id: return o
## The most urgent operation that can start now. One table takes one pig at a time.
func _next_op():
	var r = theatre(); var busy: bool = r != null and (s.pigs.any(func(p): return p.room == r.id and p.op != "") or s.vet.ops.any(func(o): return o.kind != "csec" and claimed.has("op:%d" % o.pig)))
	for kind in D.OPS:
		for o in s.vet.ops:
			var p = pig(o.pig); if o.kind != kind or p == null or claimed.has("op:%d" % o.pig): continue
			if kind == "csec" or r == null or not busy or p.room == r.id: return o
	return null
func _new_doctors() -> void:
	s.vet.doctors = []; var used: Array = s.staff.map(func(w): return w.name); var names := D.DOCTORS.filter(func(n): return not used.has(n))
	for i in 2:
		if names.is_empty(): break
		var d := {"name": names.pop_at(rng.randi() % names.size()), "feed": 0.7, "clean": 0.8, "care": rng.randf_range(1.25, 1.5), "vet": snappedf(rng.randf_range(0.85, 1.35), 0.01), "quirk": ["tireless", "neat", "sings", "midwife", "chatty"][rng.randi() % 5]}
		d.wage = int(roundf(16.0 + d.vet * 22.0)); s.vet.doctors.append(d)
func _new_applicants() -> void: super(); if s.has("vet"): _new_doctors()
func hire_surgeon(i: int) -> String:
	if i < 0 or i >= s.vet.doctors.size(): return T("They have left")
	var a: Dictionary = s.vet.doctors[i]; s.applicants.append(a); var why := hire(s.applicants.size() - 1)
	if why: s.applicants.erase(a); return why
	s.vet.doctors.remove_at(i); s.staff[-1].role = "care"; _done("surgeon"); return ""

## The same steps for your own surgeon and for the one from the district. True when it is over.
func _op_step(w, p, dt: float, speed: float) -> bool:
	var o = _op_of(p.id); var j = w.job; if o == null or p.has("gone"): return true
	var q: Dictionary = D.OPS[o.kind]; var r = theatre()
	if o.kind == "csec" or r == null:       # in the pen, behind green sheets
		w.carry = "kit"
		if not _tend(w, p, "side", dt, speed): return false
		p.still = s.t + 1.0; p.drape = s.t + 0.5; w.op = true
		if not _wait(w, dt, q.secs * 1.25 / w.vet): return false
		w.op = false; _outcome(w, p, o, false); return true
	var at := table_spot(r)
	if p.room != r.id:
		if not p.path.is_empty() and p.act == "march": return false
		p.back = p.room; p.hold = 1.0e12; _send(p, r.id); p.path = find_path(Vector2(p.x, p.y), at); j.room = r.id; j.late = 0.0
	if not p.table:
		j.late = j.get("late", 0.0) + dt; w.carry = "kit"; _go(w, at + Vector2(0.0, -0.85), dt, speed); w.tend = ""
		if Vector2(p.x, p.y).distance_to(at) < 0.9 or j.late > 40.0: p.table = true; p.path = []; p.x = at.x; p.y = at.y; p.dir = PI / 2; p.act = "sleep"; j.t = 0.0
		return false
	var spot := at + Vector2(0.05, -0.62); var step := spot - Vector2(w.x, w.y)
	if step.length() > 0.9: _go(w, spot, dt, speed); return false
	p.x = at.x; p.y = at.y; p.dir = PI / 2; p.act = "sleep"; p.act_t = 3.0; p.still = s.t + 1.0
	var there := step.length() < 0.15; step = step.limit_length(2.4 * dt); w.x += step.x; w.y += step.y; w.path = []; w.goal = null; w.dir = lerp_angle(w.dir, 0.0, minf(1.0, dt * 9.0)); w.tend = "side"; w.tend_id = p.id; w.op = there; w.moving = false
	if not there: return false
	if not _wait(w, dt, q.secs / w.vet): return false
	w.op = false; _outcome(w, p, o, true); return true
func _outcome(w, p, o: Dictionary, table: bool) -> void:
	var q: Dictionary = D.OPS[o.kind]; var risk := _risk(w.vet, p, table); var good := rng.randf() < clampf(1.0 - (1.0 - q.good) * risk, 0.25, 0.99); var words := ""; var dead := false
	s.vet.ops.erase(o); p.op = ""; s.vet.done += 1; if good: s.vet.well += 1
	if s.vet.pain: _days(p, D.PAIN.days, D.PAIN.drug)
	p.hp = maxf(30.0, p.hp - 8.0); p.table = false; p.hold = s.t + q.rest; if table: p.bed = _free_bed(p, theatre())
	match o.kind:
		"hernia":
			if good: p.case = ""; p.flaw = ""; words = T("%s's hernia is repaired") % p.name
			elif rng.randf() < 0.35: dead = true
			else: p.no_op = s.t + 200.0; p.sore = true; words = T("%s's hernia came back") % p.name
		"prolapse":
			if good: p.case = ""; words = T("%s is stitched up and doing well") % p.name
			elif rng.randf() < 0.5: dead = true
			else: p.case = ""; p.sore = true; words = T("%s pulled through, but the wound is not clean") % p.name
		"csec":
			var n := 0; p.helped = true
			while p.left > 0:
				if rng.randf() < 0.86: n += 1; _birth(p)
				else: p.left -= 1; s.stats.lost += 1
			p.stuck = {}; p.scar = true; p.hp = minf(p.hp, 60.0); words = T("%s is fine, and %d more piglet%s born") % [p.name, n, T(" was") if n == 1 else T("s were")]
			if not good: dead = true; _index(); for k in litter(p): _foster(k, p)
		"embryo": words = _eggs(p, good)
	if not dead and rng.randf() < 0.045 * risk: p.sore = true
	if dead: words = T("%s did not survive the operation") % p.name; _lose(p)
	elif p.sore and (theatre() == null or p.room != theatre().id): p.sore = false; _get_wound(p)
	s.vet.log.push_front({"t": s.t, "text": words, "good": good and not dead}); if s.vet.log.size() > 10: s.vet.log.pop_back()
	if w.has("role"): w.vet = minf(1.5, w.vet + 0.006)
	_say("op_done", {"id": p.id, "name": p.name, "kind": o.kind, "good": good and not dead, "dead": dead, "text": words, "x": p.x, "y": p.y})
## After the operation it lies down for a few days, then goes back to its own group.
func _tick_theatre(r, dt: float) -> void:
	for p in _by.get(r.id, []):
		if p.has("gone"): continue
		p.wd = maxf(0.0, p.wd - dt / D.DAY); p.hunger = 0.0; p.hp = minf(100.0, p.hp + dt * 0.5)
		if p.op or p.table: continue
		if s.t >= p.hold: _go_home(p); continue
		var bed := bed_spot(p, r); if Vector2(p.x, p.y).distance_to(bed) > 0.5 and (p.path.is_empty() or p.act != "march"): p.path = find_path(Vector2(p.x, p.y), bed); p.act = "march"
		elif p.path.is_empty(): p.act = "sleep"; p.act_t = 3.0; p.still = s.t + 1.0
func _go_home(p) -> void:
	var home = room(p.back); p.back = 0; p.hold = 0.0; p.table = false
	if p.lot: for q in s.pigs: if q.lot == p.lot and q.id != p.id and q.room != p.room and not q.sale and q.mum == 0: var g = room(q.room); if g != null and g.kind in D.GROWERS: home = g; break
	if home == null: for r in (rooms_of("mother") + rooms_of("breed") if p.kind == "sow" else growers()): if space(r) > 0: home = r; break
	if home == null: p.hold = s.t + 5.0; return
	_send(p, home.id); p.safe = maxf(p.safe, s.t + 30.0); if p.sore: p.sore = false; _get_wound(p)
## Everyone back where they were, for when a game is loaded or the player has been away.
func _reset_ops(all := false) -> void:
	for p in s.pigs: p.table = false
	if not s.vet.caller.is_empty(): s.vet.caller.merge({"job": null, "tend": "", "path": [], "goal": null, "moving": false}, true)
	if not all: return
	for o in s.vet.ops: var p = pig(o.pig); if p: p.op = ""; s.money += D.OPS[o.kind].kit
	s.vet.ops = []; s.vet.caller = {}; s.vet.dealer = {}; var r = theatre()
	for p in s.pigs:
		if p.stuck: _freed(p)
		if p.donor: p.donor = {}; p.st = "ready"; p.st_t = 0.0
		if r != null and p.room == r.id: _go_home(p)
func catch_up(seconds: float) -> Dictionary: _reset_ops(true); return super(seconds)

# ---------------------------------------------------------------- embryo transfer
func why_not_flush(p) -> String:
	if not s.tech.has("embryo"): return T("Research embryo transfer first")
	if theatre() == null: return T("Build a surgery room first")
	if p.kind != "sow" or p.st != "ready" or p.order: return T("She has to be ready for a father")
	if p.ill or p.cond < 45.0: return T("She is not fit enough")
	return T("The gate is closed, so the district surgeon cannot come") if not surgeon_here() and s.care.shut else ""
func flush_cost(breed: String, star: bool) -> int: return D.DRUGS.fsh.cost + mate_cost(breed, star) + op_cost("embryo")
## pFSH for three days, the father of your choice, then the embryos are collected.
func flush(id: int, breed: String, star: bool, by_me := true) -> String:
	var p = pig(id); if p == null: return T("Already gone")
	var why := why_not_flush(p); if why: return why
	if s.money < flush_cost(breed, star): return T("Not enough money")
	_pay(D.DRUGS.fsh.cost + mate_cost(breed, star), "care"); p.donor = {"n": 0, "next": s.t, "father": _dose(breed, star)}; p.st = "rest"; p.st_t = 0.0; p.slow = 0; p.todo = ["fsh"]; p.erase("since")
	if by_me: request("jabs:%d" % p.room)
	return ""
func _collect(p) -> void: var why := order_op(p.id, "embryo"); if why: p.donor.next = s.t + 10.0; p.donor.n = 2; _say("drug", {"id": p.id, "text": T("%s is ready for the surgeon. %s") % [p.name, why], "bad": true})
func _genes(p) -> Dictionary: return {"id": p.id, "breed": p.breed, "breed2": p.breed2, "growth": p.growth, "litter": p.litter, "meat": p.meat, "hardy": p.hardy, "eat": p.eat}
func _eggs(p, good: bool) -> String:
	var n := maxi(4, roundi(D.EGGS.n * (0.6 + 0.4 * p.litter) + rng.randf_range(-5.0, 5.0))); var cyst := rng.randf() < D.EGGS.cyst; if not good or cyst: n = maxi(4, n / 2)
	s.vet.stock.append({"id": _id(), "n": n, "mum": _genes(p), "father": p.donor.father, "name": p.name}); p.donor = {}; p.st = "rest"; p.slow = 0; p.st_t = recover(p) - (40.0 if cyst else 12.0)
	return T("%s gave %d embryos%s") % [p.name, n, T(". She has cysts on her ovaries, and needs 40 days of rest") if cyst else ""]
func why_not_implant(p) -> String: return T("No embryos in store") if s.vet.stock.is_empty() else T("She has to be ready for a father") if p.kind != "sow" or p.st != "ready" or p.order or p.ill else ""
func implant(id: int, batch: int, by_me := true) -> String:
	var p = pig(id); var why := why_not_implant(p) if p else T("Already gone"); if why: return why
	if s.money < D.EGGS.cost: return T("Not enough money")
	for b in s.vet.stock:
		if b.id != batch: continue
		var n := mini(b.n, D.EGGS.most); _pay(D.EGGS.cost, "care"); var f: Dictionary = b.father.duplicate(); f.mum = b.mum; f.eggs = n; f.of = b.name; f.id = 0; p.order = f; b.n -= n; if b.n < 5: s.vet.stock.erase(b)
		if by_me: request("mate:%d" % id)
		return ""
	return T("Those embryos have been used")

# ---------------------------------------------------------------- the man with the cool box
func _tick_dealer(dt: float) -> void:
	var v: Dictionary = s.vet; var g: Dictionary = v.dealer
	if g.is_empty():
		if herd() >= 14 and s.care.ask.is_empty() and s.care.plague.is_empty() and not s.care.shut and s.care.visit.is_empty(): v.dealer_t -= dt
		if v.dealer_t > 0.0: return
		v.dealer_t = rng.randf_range(D.DEALER.gap[0], D.DEALER.gap[1]); g = _guest("dealer", T("A man with a cool box"), Vector2(0.5, 22.4)); g.merge({"left": D.DEALER.stay, "line": D.PITCH[v.dealt % D.PITCH.size()], "over": false}); g.carry = "case"; v.dealer = g; v.dealt += 1; _say("dealer", {"line": g.line}); return
	g.moving = false
	if g.over:
		g.slow += dt; if _go(g, Vector2(0.5, 22.4), dt, 3.0) or g.slow > 40.0: v.dealer = {}
		return
	if _go(g, Vector2(16.5, 22.4), dt, 2.0): g.dir = lerp_angle(g.dir, PI, minf(1.0, dt * 5.0))
	g.left -= dt; if g.left <= 0.0: dealer("no")
## "report", "no" or "buy".
func dealer(how: String) -> String:
	var g: Dictionary = s.vet.dealer; if g.is_empty() or g.over: return T("He has gone")
	if how == "buy":
		if s.money < D.DEALER.cost: return T("Not enough money")
		_pay(D.DEALER.cost, "care"); for p in s.pigs: if p.kind == "pig" and not p.mum and weight(p) >= 35.0: p.dope = true
	elif how == "report": _rep(4.0); s.care.village = minf(100.0, s.care.village + 4.0); _bonus(D.DEALER.prize)
	g.over = true; _say("dealt", {"how": how}); return ""
func doped() -> int: return s.pigs.filter(func(p): return p.dope and not p.sale).size()
## Every load with banned powder in it is one test away from disaster.
func _check_load(p) -> void:
	for t in s.trucks:
		if t.id != p.sale: continue
		if not t.has("tested"): t.tested = rng.randf() < D.DEALER.caught; if t.tested: _caught()
		if t.tested: p.value = 0
func _caught() -> void:
	s.vet.tests += 1; _pay(D.DEALER.fine, "fines"); _rep(-D.DEALER.rep); s.care.mark = "D"; s.care.visit_t = D.MARKS.D.next; var n: int = s.deals.size(); s.deals_lost += n; s.deals.clear()
	for p in s.pigs: if p.dope and not p.sale: p.dope = false; _days(p, 30.0, "clenbuterol")
	_say("caught_powder", {"fine": D.DEALER.fine, "deals": n})

# ---------------------------------------------------------------- one tick, the signs, and the work
func pen_care(r) -> Dictionary:
	var q := super(r); if not q.is_empty() and not s.vet.pain and (s.vet.males == "cut" or s.vet.done > 0): q.score -= 0.05     # the inspector asks about pain relief
	return q
func _tick_care(dt: float) -> void:
	super(dt); _tick_dealer(dt); _tick_caller(dt)
	var r = theatre(); if r != null: _tick_theatre(r, dt)
	_vet_t -= dt; if _vet_t > 0.0: return
	_vet_t = 0.5
	if s.vet.ops: s.vet.ops = s.vet.ops.filter(func(o): var p = pig(o.pig); return p != null and not p.has("gone") and p.op == o.kind)
	if s.vet.start: for b in rooms_of("farrow"): _start_group(b)
	for p in s.pigs: if p.donor and p.donor.n < 3 and p.todo.is_empty() and s.t >= p.donor.next: p.todo.append("fsh")
	if not has_surgeon() and s.vet.caller.is_empty() and s.vet.ops: _pay(D.CALLOUT, "surgery"); _call_surgeon()     # your own surgeon has left with work on the list
## A whole group gets prostaglandin on day 113, so they all give birth together and the barn is empty sooner.
func _start_group(b) -> void:
	var list: Array = _by.get(b.id, []).filter(func(p): return p.kind == "sow" and p.st in ["preg", "farrow"]); if list.size() < 2: return
	for p in list: if p.st == "preg" and p.st_t >= D.LABOUR.early and p.term > p.st_t + 1.6 and p.todo.is_empty() and s.money > 60.0: give(p.id, "start", false)
func _tick_caller(dt: float) -> void:
	var c: Dictionary = s.vet.caller; if c.is_empty(): return
	c.moving = false
	if c.wait > 0.0: c.wait -= dt; return
	if c.job != null:
		var p = pig(c.job.id)
		if p == null or _op_step(c, p, dt, 3.6): claimed.erase(c.job.key); c.job = null; c.carry = ""; c.tend = ""; c.op = false; c.idle = 0.0; c.path = []; c.goal = null
		return
	var o = _next_op()
	if o != null: c.job = {"key": "op:%d" % o.pig, "kind": "op", "room": pig(o.pig).room, "id": o.pig, "stage": 0, "t": 0.0, "at": 0}; claimed[c.job.key] = c.id; c.slow = 0.0; return
	c.idle += dt; if s.vet.ops and c.idle < 60.0 or c.idle < 2.5: return
	c.slow += dt; if _go(c, Vector2(0.5, 21.5), dt, 3.0) or c.slow > 40.0: s.vet.caller = {}
func request(key: String) -> String:
	if key.begins_with("op:"): return T("Only a vet surgeon can operate")
	return super(key)
## Piglet care can wait a little, but not past day 20: by day 14 it comes before the next birth.
static func litter_urgency(age: float) -> float: return 34.0 + age * 2.0 + maxf(0.0, age - 8.0) * 12.0
func _scan() -> void:
	super()
	var jabs := {}; var kids := {}; var ask: bool = not s.auto.vet
	for p in s.pigs:
		if p.away or p.out or p.sale or p.has("gone"): continue
		if p.todo and p.path.is_empty(): jabs[p.room] = maxf(jabs.get(p.room, 0.0), 158.0 if p.stuck else 130.0 if p.todo.has("start") else 46.0 if p.kind == "sow" else 26.0)
		if p.mum:
			if _wants_care(p): kids[p.room] = maxf(kids.get(p.room, 0.0), p.age)
			continue
		if not (p.stuck or p.case or p.slow == 1) or p.op: continue
		var home = room(p.room); if home == null: continue
		if p.stuck: _need("stuck", "stuck:%d" % p.id, home, p.id, 156.0, p.stuck.again)
		elif p.case and home.kind != "quarantine" and (p.case == "prolapse" or (ask and not p.leave and p.age >= D.HERNIA.from and s.t >= p.no_op)): _need(p.case, "%s:%d" % [p.case, p.id], home, p.id, 9.0, false)
		elif p.slow == 1 and s.vet.heat == "ask" and p.todo.is_empty() and quiet_sow(p): _need("quiet", "quiet:%d" % p.id, home, p.id, 8.0, false)
	for id in jabs: var pen_ = room(id); if pen_: _need("jabs", "jabs:%d" % id, pen_, 0, jabs[id])
	for id in kids:
		var pen_ = room(id); if pen_ == null: continue
		_need("litter", "litter:%d" % id, pen_, 0, litter_urgency(kids[id]))
		if _by.get(id, []).filter(_wants_care).size() > 20: _need("litter", "litter:%d:2" % id, pen_, 0, litter_urgency(kids[id]) - 10.0, true, true)
	var next = _next_op(); var seen := {}
	for o in s.vet.ops:
		var p = pig(o.pig); var key := "op:%d" % o.pig; if p == null or seen.has(key): continue
		seen[key] = true; var r = room(p.room); if r: _need("op", key, r, p.id, 190.0 if o.kind == "csec" else 170.0, has_surgeon() and (o == next or claimed.has(key)))
func _work_more(w, r, p, dt: float, speed: float) -> bool:
	var j = w.job
	match j.kind:
		"op": return _op_step(w, p, dt, speed)
		"stuck":
			if p == null or p.stuck.is_empty() or p.op: return true
			if not _tend(w, p, "birth", dt, speed): return false
			p.still = s.t + 1.5; if not _wait(w, dt, 3.6 / w.care): return false
			var q: Dictionary = p.stuck; q.hands += 1; q.again = false; p.helped = true; _learn(w, "care")
			if rng.randf() < (0.95 if w.quirk == "midwife" else D.LABOUR.hands[q.why] * clampf(w.care, 0.8, 1.35)): _freed(p); _say("unstuck", {"name": p.name, "how": "hands", "x": p.x, "y": p.y})
			else: _say("still_stuck", {"id": p.id, "name": p.name, "why": q.why})
			return true
		"jabs":
			if j.stage == 0:
				w.carry = ""; if _go(w, med_spot(), dt, speed): j.stage = 1
			elif j.stage == 1:
				if _wait(w, dt, 0.5): w.carry = "case"; j.stage = 2
			else:
				var q = pig(w.tend_id) if w.tend_id else null
				if q == null or q.todo.is_empty() or q.room != r.id or q.has("gone"):
					q = null; for k in _by.get(r.id, []): if k.todo and not k.has("gone") and k.path.is_empty() and (q == null or (1 if k.stuck else 0) > (1 if q.stuck else 0) or (k.stuck.is_empty() == q.stuck.is_empty() and Vector2(k.x - w.x, k.y - w.y).length() < Vector2(q.x - w.x, q.y - w.y).length())): q = k
				if q == null: _learn(w, "care"); return true
				if _tend(w, q, "side", dt, speed) and _wait(w, dt, 0.6 / w.care): var d: String = q.todo.pop_front(); w.tend_id = 0; _inject(q, d); _say("shot", {"x": q.x, "y": q.y, "what": D.DRUGS["males" if d in ["m1", "m2"] else d].name})
		"litter":
			var k = pig(j.at) if j.at else null
			if k == null or not _wants_care(k) or k.room != r.id:
				k = null; for q in _by.get(r.id, []): if _wants_care(q) and not q.has("gone") and (q.get("hands_t", 0.0) <= s.t or q.get("hands", 0) == w.id) and (k == null or Vector2(q.x - w.x, q.y - w.y).length() < Vector2(k.x - w.x, k.y - w.y).length()): k = q
				if k == null: _learn(w, "care"); _done("piglets"); return true
				j.at = k.id; j.t = 0.0
				if s.vet.best: var kin: Array = s.pigs.filter(func(q): return q.mum == k.mum); if not kin.any(func(q): return q.whole): var top = _best_male(kin); if top: top.whole = true
			w.carry = "case"
			if Vector2(w.x, w.y).distance_to(Vector2(k.x, k.y)) > 0.85 or not _next_shower(w, Vector2(k.x, k.y)).is_empty(): w.tend = ""; _go(w, Vector2(clampf(k.x, r.x + 0.3, r.x + r.w - 0.3), clampf(k.y, r.y + 0.3, r.y + r.h - 0.3)), dt, speed); return false
			w.path = []; w.goal = null; w.tend = "side"; w.tend_id = k.id; var to := Vector2(k.x - w.x, k.y - w.y); if to.length() > 0.05 and k.get("hands_t", 0.0) <= s.t: w.dir = lerp_angle(w.dir, atan2(to.x, to.y), minf(1.0, dt * 9.0))
			k.hands = w.id; k.hands_t = s.t + 0.25; k.still = s.t + 0.3
			if _wait(w, dt, 0.7 / w.care):
				_care_for(w, k); k.jab = s.t; _say("piglet", {"x": k.x, "y": k.y}); j.at = 0
				# The rest of the litter waits on the trolley, so the next ones go quicker.
				var more := 3 if r.kind in D.BARN else 1
				for q in _by.get(r.id, []): if more > 0 and q.mum == k.mum and _wants_care(q) and not q.has("gone"): more -= 1; _care_for(w, q); q.jab = s.t
		_: return super(w, r, p, dt, speed)
	return false
