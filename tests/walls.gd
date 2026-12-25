extends SceneTree
## Finds the walls: moments in which a player has nothing useful to do, and what stands in the way.
## Run: Godot --headless --path . -s tests/walls.gd -- <breed> <player> <minutes> <seed> [saved farm]
## Players, all of them without autopilot unless it says so:
##   poor:    buys whatever it can afford at once, never borrows, never signs a contract. Most new players start like this.
##   average: follows the farm plan and keeps some money back, borrows when the money gets tight, signs contracts it can fill.
##   card:    does what the card at the left of the screen says, whatever it is. It shows how good that advice is.
##   auto:    watches, with everything on autopilot.
##   rich:    starts with three times the money, on full autopilot, and spends what is left on whatever is still for sale.
## MODE=modern plays the modern farm. Every five seconds it asks: which steps forward could I take right now?
const D = preload("res://scripts/data.gd")
const Farm = preload("res://scripts/choices.gd")
const SMALL := ["sell", "father", "contract", "visitor", "rival", "lend"]      # answers and chores: something to do, but the farm does not grow by it
var f
var _room_ok := {}
var _room_key := -1
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var breed := a[0]; var who := a[1]; var mins := int(a[2]); var mode := "modern" if OS.get_environment("MODE") == "modern" else "village"
	f = Farm.new(); f.new_farm(breed, int(a[3]), mode); f.max_step = 0.25; f.solid = OS.get_environment("SOLID") == "1"
	if a.size() > 4: var h := FileAccess.open(a[4], FileAccess.READ); h.get_double(); f.unpack(h.get_buffer(h.get_length() - 8)); mode = f.s.mode
	if who == "rich": f.s.money *= 3.0
	if who in ["rich", "auto"]: f.run_all(true)
	var goals := []; f.event.connect(func(k, _d): if k == "won": goals.append("%.0f" % (f.s.t / 60.0)))
	var chores := 0; var spans := []; var now := {"why": "", "from": 0.0}; var none := {}; var idle := 0; var looks := 0; var per := []; var cell := 0; var poor_t := 0.0; var tight: Array = [0]
	for sec in mins * 60:
		f.tick(1.0)
		if sec % 6 == 0: match who:
			"poor": _poor(breed)
			"average": _average(breed)
			"rich": _rich()
			"card": _card(breed)
		if sec % 5: continue
		looks += 1; var c := choices(); var why: String = "" if c.can else c.why
		if why: idle += 1; cell += 1; none[why] = none.get(why, 0) + 1
		elif c.can.all(func(q): return q in SMALL or q.begins_with("plan:2 helper") or q.begins_with("plan:3 helper")): chores += 1; why = c.why2
		if why != now.why:
			if now.why and f.s.t - now.from >= 20.0: spans.append([f.s.t - now.from, now.why, now.from / 60.0])
			now = {"why": why, "from": f.s.t}
		if sec % 60 == 55: per.append("." if cell == 0 else "#" if cell >= 11 else "+" if cell >= 6 else "-"); cell = 0
		if f.s.money < 300.0: poor_t += 5.0
		if sec % 600 == 595 and OS.get_environment("SHOW"):
			var big: Array = c.can.filter(func(q): return not q in SMALL); print("   minute %d: $%d, %d pigs, %d rooms, room for another barn: %s, plan steps left %d, grade %d, steps forward %d %s, stopped by %s" % [(sec + 5) / 60, f.s.money, f.s.pigs.size(), f.s.rooms.size(), _spot("finish", Vector2i(8, 6)) if mode == "modern" else _spot("grow", Vector2i(5, 5)), f.plan_steps().filter(func(q): return not q.done).size(), f.s.grade, big.size(), big.slice(0, 3), c.stop.keys().map(func(k): return "%s %d" % [k, c.stop[k].size()])])
	if now.why: spans.append([f.s.t - now.from, now.why, now.from / 60.0])
	spans.sort_custom(func(x, y): return x[0] > y[0]); var parts := []
	for k in none: parts.append("%s %d%%" % [k, none[k] * 100 / looks])
	print("%-11s %-7s %-7s nothing to do %3d%%, only chores %3d%% of %d min (%s) | goals at %s | sold %d money %d worth %d pigs %d rooms %d | under $300 for %d min | longest: %s" % [breed, who, mode, idle * 100 / looks, chores * 100 / looks, mins, ", ".join(parts), "/".join(goals), f.s.stats.sold, f.s.money, f.worth() if f.has_method("worth") else f.s.money, f.s.pigs.size(), f.s.rooms.size(), poor_t / 60.0, "; ".join(spans.slice(0, 4).map(func(q): return "%.1f min from minute %.0f (%s)" % [q[0] / 60.0, q[2], q[1]]))])
	print("            ", "".join(per)); if OS.get_environment("SHOW"): print("            ", choices())
func _spot(kind: String, z: Vector2i) -> bool:
	var k: int = f.s.rooms.size() * 1000 + f.s.rooms.reduce(func(n, r): return n + r.id, 0)
	if _room_key != k: _room_key = k; _room_ok = {}
	var q := "%s%s" % [kind, z]; if not _room_ok.has(q): var keep: float = f.s.money; f.s.money = 1.0e9; _room_ok[q] = f.auto_place(kind, z).size.x > 0; f.s.money = keep
	return _room_ok[q]
## Everything that moves the farm forward and can be done this moment. Small extras (a potted bamboo) do not count.
func choices() -> Dictionary:
	var s = f.s; var can := []; var stop := {}; var add := func(what: String, why: String) -> void:
		if why == "": can.append(what)
		else: stop[why] = stop.get(why, []) + [what]
	var list: Array = f.plan_steps()
	for q in list:
		if q.done: continue
		var why := ""
		match q.kind:
			"room": why = "money" if s.money < q.cost else "" if _spot(q.arg[0], Vector2i(q.arg[1][0], q.arg[1][1])) else "land"
			"tech": why = "waiting" if s.research else "money" if s.money < q.cost else "" if not f.rooms_of("office").is_empty() else "office"
			"plant": why = "goal" if not f.plot_open() else "money" if s.money < q.cost else ""
			"hall": why = "goal" if not s.plant.open else "money" if s.money < q.cost else ""
			"group", "pigs": why = "money" if s.money < q.cost else ""
			"mothers", "sow": why = "money" if s.money < q.cost else "land" if q.kind == "mothers" and f.rooms_of("breed").all(func(r): return f.space(r) < 4) else ""
			"upgrade": why = "money" if s.money < q.cost else ""
			_: why = "money" if s.money < q.cost else ""
		add.call("plan:" + q.text, why)
	for t in D.TECH_ORDER: if not s.tech.has(t) and not D.TECH[t].has("plant") and not list.any(func(q): return q.kind == "tech" and q.arg == t): add.call("tech:" + t, "waiting" if s.research else "money" if s.money < D.TECH[t].cost else "" if f.why_not_research(t) == "" else "office")
	for r in s.rooms: if not f.next_level(r).is_empty(): add.call("upgrade:" + r.kind, "" if f.why_not_upgrade(r) == "" else "money" if s.money < f.upgrade_cost(r) else "waiting")
	# More pigs
	for r in f.rooms_of("finish"): if not f._booked(r): add.call("fill a barn", "waiting" if not f.clean(r) else "money" if s.money < f.stock_cost(breed(), D.PRICE_YOUNG) * f.group_size(r, breed()) else "")
	for r in f.rooms_of("grow"): if f.space(r) >= 4: add.call("fill a pen", "money" if s.money < f.stock_cost(breed(), D.PRICE_YOUNG) * 4 else "")
	# More room than the plan asks for
	var more := ["grow", Vector2i(5, 5)] if s.mode == "village" else ["finish", Vector2i(8, 6)]
	add.call("another " + more[0], "money" if s.money < f.build_cost(more[0], Rect2i(Vector2i.ZERO, more[1])) else "" if _spot(more[0], more[1]) else "land")
	# Things that ask for an answer
	if f.s.pigs.any(func(p): return f.ready(p) and not p.sale): can.append("sell")
	if s.deals.size() < D.MAX_DEALS and s.offers.any(func(o): return f.deal_forecast(o) >= o.want): can.append("contract")
	if f.s.pigs.any(func(p): return p.kind == "sow" and p.st == "ready" and p.order.is_empty()) and s.money > 60.0: can.append("father")
	if s.care.ask or s.vet.dealer: can.append("visitor")
	if s.riv.get("asks", s.riv.get("open", [])): can.append("rival")
	# The factory and the company
	if s.plant.open:
		for k in D.HALL_ORDER: if f.hall(k) < f.hall_max(k): add.call("hall:" + k, "money" if s.money < D.HALLS[k].cost[f.hall(k)] else "")
	if not s.co.own: add.call("company", "goal" if not f.firm_open() else "money" if s.money < D.HQ[0].cost else "")
	elif f.co_options().any(func(q): return q.cost <= s.money): can.append("company step")
	else: stop.money = stop.get("money", []) + ["company step"]
	if f.has_method("more_choices"): for q in f.more_choices(): add.call(q[0], q[1])
	var why := ""
	for k in ["money", "land", "goal", "waiting", "office"]: if stop.has(k) and (why == "" or stop[k].size() > stop[why].size()): why = k
	return {"can": can, "stop": stop, "why": why if can.is_empty() else "", "why2": why + ", only chores"}
func breed() -> String: return f.main_breed()
func _sell_ready() -> void:
	var out: Array = f.s.pigs.filter(func(p): return f.ready(p) and not p.sale and f.sound(p))
	if out: f.sell(out.map(func(p): return p.id))
func _mate(b: String) -> void:
	for p in f.s.pigs: if p.kind == "sow" and p.st == "ready" and p.order.is_empty(): f.order_mate(p.id, {"breed": b, "star": false})
func _poor(b: String) -> void:
	var s = f.s; _sell_ready(); _mate(b)
	var list: Array = f.plan_steps()
	for i in list.size(): if not list[i].done and s.money > list[i].cost + 30.0 and f.do_step(i) == "": return
	for r in f.rooms_of("finish"): if not f._booked(r) and f.clean(r) and f.buy_group(b, r.id) == "": return
	for r in f.rooms_of("grow"): if f.space(r) >= 4 and f.buy_pigs(b, false, mini(8, f.space_for(r, b)), r.id) == "": return
func _average(b: String) -> void:
	var s = f.s; _sell_ready(); _mate(f.best_father(b))
	if f.tight() and s.loan <= 0.0: f.borrow(f.loan_need())
	for i in range(s.offers.size() - 1, -1, -1): if f.deal_forecast(s.offers[i]) >= s.offers[i].want: f.sign_deal(i)
	if (s.money < 1500.0 or f.call_now()) and f.play_free(): return
	var keep: float = f.reserve() * 0.5; var list: Array = f.plan_steps()
	for i in list.size():
		if list[i].done: continue
		if s.money > list[i].cost + (60.0 if i < 2 else keep) and f.do_step(i) == "": return
		if list[i].kind != "tech" and not (list[i].kind == "room" and s.money > list[i].cost + keep): break
	for r in f.rooms_of("finish"): if not f._booked(r) and f.clean(r) and s.money > keep + 5000.0 and f.buy_group(b, r.id) == "": return
	for r in f.rooms_of("grow"): if f.space(r) >= 4 and s.money > keep + 600.0 and f.buy_pigs(b, false, mini(8, f.space_for(r, b)), r.id) == "": return
	_after(keep)
func _card(b: String) -> void:
	_sell_ready(); _mate(b); if f.call_now(): f._auto_call()
	for m in f.moves(): if m.id != "ring" and m.no == "": if m.can: f.do_move(m) if not f.move_needs_menu(m) else f._auto_permits(); return
func _rich() -> void: _after(f.reserve() * 1.5)
## The plan is done or stuck: whatever else is for sale.
func _after(keep: float) -> void:
	var s = f.s; if f.plan_steps().any(func(q): return not q.done and q.kind in ["room", "mothers", "group", "sow"] and s.money < q.cost + keep): return
	for t in D.TECH_ORDER: if s.money > D.TECH[t].cost + keep and f.research(t) == "": return
	for r in s.rooms: if not f.next_level(r).is_empty() and s.money > f.upgrade_cost(r) + keep and f.upgrade(r.id) == "": return
	if f.has_method("play_more"): f.play_more(keep)
func _process(_dt: float) -> bool: return true
