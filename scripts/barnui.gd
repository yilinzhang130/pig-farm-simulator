extends "res://scripts/careui.gd"
## The modern farm's menus: the control room, what each barn is waiting for, buying and mating whole groups, and the start screen's two kinds of farm.
static var WHY := {
	"psy": ["Piglets per mother a year", "%.0f", "More is better. A good farm reaches 25 to 30."],
	"fcr": ["Feed for 1 kg of growth", "%.2f kg", "Less is better. Real farms use about 2.6 kg."],
	"dead": ["Pigs lost", "%.1f%%", "Less is better. Under 5% is good."],
	"cost": ["Cost of 1 kg of pig", "$%.2f", "Feed, wages, power, medicine and new pigs. Compare it with the pork price."],
}
static var ACT := {"birth": ["Ready for the birth barn", "Moves to the birth barn in %s"], "wean": ["Piglets are ready for the nursery", "Piglets leave their mothers in %s"], "finish": ["Ready for a finishing barn", "Moves to a finishing barn in %s"], "sell": ["Ready to sell", "Ready to sell in %s"], "rest": ["Mothers are ready for a father, or resting", "Resting"]}

func _make_hud() -> void:
	super()
	var b: Button = _hud.bar_control; b.visible = false
func refresh() -> void:
	super()
	var farm = main.farm; var on: bool = farm.modern()
	if _hud.bar_control.visible != on: _hud.bar_control.visible = on; _bar.reset_size.call_deferred()
	_hud.dot_control.visible = on and (not farm.s.cut.is_empty() or farm.barns().any(func(r): return r.stuck != ""))

# ---------------------------------------------------------------- the control room
func _due_line(r) -> String:
	var farm = main.farm; var q: Dictionary = farm.due(r)
	if q.is_empty(): return T("Waiting for the lorry") if farm._leaving.has(r.id) else T("Pigs are on the way") if farm._booked(r) else T("Needs washing") if r.germs >= D.GERMS.dirty else T("Drying, %s") % clock(r.dry - farm.s.t) if farm.s.t < r.dry else T("Clean and empty")
	if r.stuck: return r.stuck
	return ACT[q.act][0] if q.left < 1.0 or q.act == "rest" else ACT[q.act][1] % clock(q.left)
func _barn_count(r) -> String:
	var farm = main.farm
	if r.kind in D.GROWERS: return T("%d of %d pigs") % [farm.count_in(r.id), farm.capacity(r)]
	var here: Array = farm.pigs_in(r.id); var sows: int = here.filter(func(p): return p.kind == "sow").size(); var kids: int = here.size() - sows
	return T("%d of %d mothers%s") % [sows, farm.capacity(r), T(", %d piglets") % kids if kids else ""]
func open_control() -> void:
	_open(T("Control room"), func():
		var farm = main.farm; var s = farm.s
		if s.cut: _power_card(farm)
		var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); g.size_flags_horizontal = Control.SIZE_EXPAND_FILL; add(g)
		for k in WHY:
			var c := card(SOFT, 12, 12, 9); c.tooltip_text = lines(WHY[k][2]); c.mouse_filter = Control.MOUSE_FILTER_STOP; var v := col(0); c.add_child(v); var n := text("", 24, INK, true); v.add_child(n); v.add_child(text(WHY[k][0], 13, DIM, false, true)); g.add_child(c)
			_live.append(func(): var x: float = farm.numbers()[k]; n.text = WHY[k][1] % x if x > 0.0 else T("Not yet"); n.add_theme_color_override("font_color", _grade(k, x)))
		say(T("These are the numbers real pig companies are run by. They appear once there is enough to measure."), DIM, 13)
		if not farm.barns().is_empty(): _hygiene(farm)
		head(T("Your barns"))
		if farm.barns().is_empty(): say(T("No barns yet. Build a finishing barn first, and fill it with one group.")); add(button(T("Open Build"), open_build, "main", 14))
		for k in D.BARN_ORDER:
			for r in farm.rooms_of(k):
				var c := card(Color("f3ead0") if r.stuck else SOFT, 12, 12, 8); var h := row(8); c.add_child(h); var v := col(1); h.add_child(v); v.add_child(text(farm.room_name(r), 15, INK, true, true)); var a := text("", 13, DIM, false, true); v.add_child(a); var b := text("", 13, INK, false, true); v.add_child(b)
				var bt := button(T("Look"), _visit.bind(r.id), "soft", 13); bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(bt); add(c)
				_live.append(func(): a.text = _barn_count(r); b.text = _due_line(r); b.add_theme_color_override("font_color", Color("8a5520") if r.stuck or farm.due(r).is_empty() and r.germs >= D.GERMS.dirty else INK))
		if not farm.barns().is_empty(): switch(T("Move groups by themselves"), T("Each group goes on to the next barn when it is old enough and a clean barn is free."), "move")
		_ai_part(farm); _past_part(farm)
		if not farm.barns().is_empty():
			head(T("Power")); var l := text("", 14, INK, false, true); add(l); _live.append(func(): l.text = T("Fans, heat and feeding lines use %s of power a minute.%s") % [cash(farm.power_cost()), T(" The generator takes over in a storm.") if farm.has_guard("power") else T(" A storm can cut it, and closed barns heat up fast.")])
			if not farm.has_guard("power"): add(button(T("Buy a backup generator, %s") % cash(D.GUARD.power.cost), func(): ok(farm.buy_guard("power"), "build"), "soft", 14)),
	func():
		var farm = main.farm; var s = farm.s; return "%s%s%s%s%s%s%d" % [s.tech.keys(), s.research.get("id", ""), farm.barns().map(func(r): return [r.id, r.stuck]), s.cut.is_empty(), s.auto.move, farm.has_guard("power"), s.lot_n * 100 + s.past_lots.size()] + s.hyg.rule + str(farm.has_guard("lock")) + str(s.ai.log.map(func(l): return int(l.t))) + str(s.auto.diet))
## Who showers, and when. The numbers show what the rule costs and what it keeps out.
func _hygiene(farm) -> void:
	var h: Dictionary = farm.s.hyg; head(T("Showers and clean clothes"))
	if h.rule == "none" or h.rule == "gate" and h.spread > 0:
		var c := card(Color("f3d3cb")); var v := col(5); c.add_child(v); var w := text("", 15, RED, true, true); v.add_child(w); _live.append(func(): w.text = T("Your people have carried illness from barn to barn %d time%s") % [h.spread, "" if h.spread == 1 else T("s")] if h.spread else T("Your people walk straight in, with whatever is on their clothes")); v.add_child(button(T("Make everybody shower at every barn"), func(): ok(farm.set_showers("every"), "chime"), "main", 14)); add(c)
	add(choice(D.SHOWER_ORDER.map(func(k): var n: int = farm.shower_cost(k); return [k, D.SHOWERS[k].name + (", %s" % cash(n) if n else "")]), h.rule, func(k): ok(farm.set_showers(k)))); say(D.SHOWERS[h.rule].text, DIM, 13)
	var l := text("", 14, INK, false, true); add(l); _live.append(func(): l.text = T("%d showers this month, %d last month. Your people spend %d%% of their time washing.") % [h.now, h.last, roundi(h.share * 100)] if h.rule != "none" else T("People went into a barn in dirty clothes %d time%s.") % [h.unsafe, "" if h.unsafe == 1 else T("s")])
	if not farm.has_guard("lock"): add(button(T("Build a shower block at the farm gate, %s") % cash(D.GUARD.lock.cost), func(): ok(farm.buy_guard("lock"), "build"), "soft", 14)); say(D.GUARD.lock.text, DIM, 13)
func _grade(k: String, x: float) -> Color:
	if x <= 0.0: return DIM
	var good: bool = {"psy": x >= 22.0, "fcr": x < 2.7, "dead": x < 5.0, "cost": x < main.farm.s.market.price * 0.75}[k]; var bad: bool = {"psy": x < 14.0, "fcr": x > 3.2, "dead": x > 9.0, "cost": x > main.farm.s.market.price}[k]
	return GREEN if good else RED if bad else INK
func _power_card(farm) -> void:
	var c := card(Color("f3d3cb")); var v := col(5); c.add_child(v); v.add_child(text(T("The power is out"), 17, RED, true, true)); var l := text("", 14, INK, false, true); v.add_child(l); add(c)
	_live.append(func(): l.text = T("No fans, no feeding lines and no AI. The pigs lose health until it is back, in %s.") % clock(farm.s.cut.get("left", 0.0)))
	var b := button(T("Rent a generator, %s") % cash(D.CUT.rent), func(): ok(farm.rent_power(), "build"), "main", 14); v.add_child(b)
func _ai_part(farm) -> void:
	var s = farm.s; head(T("AI systems"))
	if farm.has_ai():
		add(meter(T("Sure of itself"), func(): return farm.sure(), Color("86b3ba"), 0.0)); say(T("The AI gets better with every pig it watches. So far it was right %d time%s and wrong %d.") % [s.ai.right, "" if s.ai.right == 1 else T("s"), s.ai.wrong], DIM, 13)
	else: say(T("Nothing is watching your barns yet, so a sick pig is only found when somebody walks the round."), DIM, 14)
	for k in D.AI:
		var t = D.TECH[k]; var own: bool = s.tech.has(k); var o := row(8); var ic := Icon.new("tick" if own else "dot", 20, GREEN if own else DIM); ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; o.add_child(ic); var v := col(0); o.add_child(v); v.add_child(text(t.name, 15, INK, true, true)); v.add_child(text(t.text, 13, DIM, false, true))
		if not own:
			if s.research.get("id", "") == k: o.add_child(text(T("Working on it"), 13, GREEN))
			else:
				var miss: Array = farm.missing(k)
				if miss: v.add_child(text(T("First: ") + T(", ").join(miss.map(func(n): return farm.low(D.TECH[n].name))), 13, Color("8a5520"), false, true))
				else: var b := button(cash(t.cost), func(): if ok(farm.research(k), "chime"): note(T("%s will be ready in %s") % [t.name, clock(farm.s.research.left)]), "soft", 13); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; o.add_child(b); _live.append(func(): b.disabled = farm.why_not_research(k) != ""; b.tooltip_text = farm.why_not_research(k))
		add(o)
	if s.tech.has("pilot"): switch(T("Let the AI choose diets"), T("It weighs the pork price against the feed price in every barn."), "diet")
	if s.ai.log:
		head(T("What the AI noticed"))
		for l in s.ai.log.slice(0, 6): var o := row(8); var w := text(clock(maxf(0.0, s.t - l.t)) + T(" ago"), 13, DIM); w.custom_minimum_size.x = 70; w.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; o.add_child(w); o.add_child(text(l.text, 14, INK if l.good else DIM, false, true)); add(o)
func _past_part(farm) -> void:
	if farm.s.past_lots.is_empty(): return
	head(T("Groups you have sold"))
	for l in farm.s.past_lots.filter(func(x): return x.sold > 0).slice(0, 6):
		var o := row(8); var v := col(0); o.add_child(v); v.add_child(text("%d %s" % [l.n, l.breed], 15, INK, true, true)); v.add_child(text(T("%d sold, %d lost, %.2f kg of feed per kg%s") % [l.sold, l.lost, l.eat / maxf(1.0, l.out - l.kg0), T(". Mixed with other groups") if l.mixed else ""], 13, DIM, false, true)); var p: int = farm.lot_profit(l); o.add_child(text(cash(p), 16, GREEN if p > 0 else RED, true)); add(o)
	say(T("What the group earned, less its feed and what it cost to buy."), DIM, 13)

# ---------------------------------------------------------------- inside a barn
func open_room(id: int) -> void:
	var farm = main.farm; var r = farm.room(id); if r == null: return
	if r.kind == "office" and farm.modern(): open_control(); return
	if not r.kind in D.BARN: super(id); return
	_open(farm.room_name(r), func():
		_title.text = farm.room_name(r); var here: Array = farm.pigs_in(id)
		if farm.s.cut: _power_card(farm)
		var c := card(Color("f3ead0") if r.stuck else SOFT); var v := col(5); c.add_child(v); var a := text("", 17, INK, true, true); v.add_child(a); var b := text("", 14, INK, false, true); v.add_child(b); add(c)
		_live.append(func(): a.text = _barn_count(r); b.text = _due_line(r))
		if r.kind != "finish" and not here.is_empty():
			var mv := button({"breed": T("Move this group to the birth barn"), "farrow": T("Move the piglets to the nursery"), "nursery": T("Move them to a finishing barn")}[r.kind], func(): ok(farm.move_on(id, true), "chime"), "main", 14); v.add_child(mv)
			_live.append(func(): var q: Dictionary = farm.due(r); mv.visible = q.get("act", "") in ["birth", "wean", "finish"] and q.left < 25.0)
		if r.stuck: v.add_child(button(T("Open Build"), open_build, "soft", 13))
		if here.is_empty() and not farm._booked(r):
			if r.germs >= D.GERMS.dirty: v.add_child(button(T("Wash it now"), func(): var why: String = farm.request("wash:%d" % id); if why: note(why) else: main.sound.play("click"), "main", 14))
			elif r.kind == "finish": v.add_child(button(T("Fill this barn"), func(): _tab = "young"; open_pigs(), "main", 14))
			elif r.kind == "breed": v.add_child(button(T("Buy a group of mothers"), func(): _tab = "sow"; open_pigs(), "main", 14))
			elif r.kind == "nursery": v.add_child(text(T("The next litters move in here when they are 21 days old."), 13, DIM, false, true))
			else: v.add_child(text(T("The next group of mothers moves in six days before they are due."), 13, DIM, false, true))
		add(meter(T("Clean|how clean"), func(): return 1.0 - r.germs, Color("86b3ba"), 0.35)); say(T("Germs build up while pigs live here. Only washing an empty barn clears them."), DIM, 13)
		add(meter(T("Clean people"), func(): return 1.0 - r.get("trod", 0.0), Color("7fa9c9"), 0.8)); say(T("Drops when somebody walks in without a shower and clean clothes."), DIM, 13)
		add(meter(T("Feed"), func(): return r.trough / farm.trough_max(r), YEL, 0.15))
		if not here.is_empty():
			add(meter(T("Health"), func(): var l: Array = farm.adults_in(id); return l.reduce(func(n, p): return n + p.hp, 0.0) / maxf(1, l.size()) / 100.0, GREEN, 0.6)); add(meter(T("Happiness"), func(): var l: Array = farm.adults_in(id); return l.reduce(func(n, p): return n + p.mood, 0.0) / maxf(1, l.size()), PINK, 0.35))
		_lots(farm, r); room_care(r)
		if r.kind == "breed":
			var ready: Array = farm.ready_sows(id)
			if ready: add(button(T("Choose a father for %d mother%s") % [ready.size(), "" if ready.size() == 1 else T("s")], open_group.bind(id), "main", 15))
			if farm.space(r) > 0 and not here.is_empty(): add(button(T("Buy more mothers"), func(): _tab = "sow"; open_pigs(), "soft", 14))
		if r.kind == "finish":
			var kept: Dictionary = farm.promised(); var list: Array = farm.adults_in(id).filter(func(p): return farm.ready(p) and not p.sale and not kept.has(p.id))
			if list: _sell_all(list)
			if kept.values().size() and here.any(func(p): return kept.has(p.id)): say(T("Some pigs here are kept back for your contracts."), DIM, 13)
			if not farm.s.tech.has("scale"): say(T("Without camera scales your team guesses weights, and is up to 9% out."), DIM, 13)
		if r.kind in ["nursery", "finish"]: head(T("How much feed")); add(choice(D.DIETS.keys().map(func(k): return [k, D.DIETS[k].name]), r.diet, func(k): r.diet = k; farm.s.auto.diet = false; main.sound.play("click"); refresh())); say(D.DIETS[r.diet].text + T("."), DIM, 13)
		gear_row(r)
		if not here.is_empty(): vaccines(id)
		var adults: Array = farm.adults_in(id)
		if adults:
			head(T("Mothers here") if r.kind in D.MUMS else T("Pigs here")); adults.sort_custom(func(x, y): return (x.ill != "" and not x.hid) and not (y.ill != "" and not y.hid) or (x.ill == "" or x.hid) == (y.ill == "" or y.hid) and x.id < y.id)
			for p in adults.slice(0, 12): add(_mum_row(p) if p.kind == "sow" else pig_row(p))
			if adults.size() > 12: say(T("And %d more. Click a pig in the barn to see it.") % (adults.size() - 12), DIM, 13)
		if farm.pigs_in(id).is_empty(): add(button(T("Take down for %s back") % cash(farm.build_cost(r.kind, farm.rect(r)) * 0.5), func(): if ok(farm.remove_room(id), "build"): close(), "red")),
	func():
		var q = farm.room(id); if q == null: return "gone"
		var here: Array = farm.pigs_in(id); return "%s%s%s%d%s%s%s%s" % [q.stuck, q.diet, q.stock, q.items.size(), farm.s.tech.keys(), farm._booked(q), q.germs >= D.GERMS.dirty, farm.s.cut.is_empty()] + "%d %d %d %d" % [here.size(), here.filter(func(p): return p.ill != "" and not p.hid).size(), here.filter(func(p): return farm.ready(p)).size(), farm.ready_sows(id).size()] + str(farm.fever().get("hit", false)) + str(q.get("tested", 0)) + str(farm.promised().size()))
func _lots(farm, r) -> void:
	if not r.kind in D.GROWERS: return
	var m: Dictionary = farm._mix.get(r.id, {}); if m.is_empty(): return
	head(T("This group") if m.size() == 1 else T("%d groups are mixed here") % m.size())
	if m.size() > 1: say(T("Older pigs pass illness to younger ones. Keep one group to a barn."), Color("8a5520"), 13)
	for k in m:
		if not farm.s.lots.has(k): continue
		var l = farm.s.lots[k]; var t := text("", 14, INK, false, true); add(t)
		_live.append(func(): if farm.s.lots.has(k): var f: float = farm.lot_fcr(l); t.text = T("%d %s, %d lost, %d sold. Feed so far %s%s") % [m[k], l.breed, l.lost, l.sold, cash(l.feed), T(", %.2f kg per kg of growth") % f if f > 0.0 else ""])
func _mum_row(p) -> Control:
	var farm = main.farm; var c := card(SOFT, 10, 10, 6); var h := row(8); c.add_child(h); var v := col(0); h.add_child(v); v.add_child(text(T("%s, %s") % [p.name, farm.breed_name(p)], 15, INK, true, true)); var d := text("", 13, DIM); v.add_child(d)
	_live.append(func():
		var sick: bool = p.ill != "" and not p.hid; var left: float = farm.sow_left(p); var kids: int = farm._kids.get(p.id, 0) if p.st == "nurse" else 0
		d.text = D.ILLS[p.ill].name if sick else farm.stage(p) + (T(", %s left") % clock(left) if left > 0 else "") + (T(", %d piglets") % kids if kids else ""); d.add_theme_color_override("font_color", RED if sick else DIM))
	h.add_child(button(T("Look"), open_sow.bind(p.id), "soft", 13)); return c
func open_sow(id: int) -> void:
	var farm = main.farm; var p = farm.pig(id); if p == null: return
	_open(p.name, func(): _sow(p); if p.ill and not p.hid: say(T("%s: %s") % [D.ILLS[p.ill].name, D.ILLS[p.ill].text], RED); add(button(T("Back to the barn"), func(): open_room(p.room), "soft", 14)),
	func(): var q = farm.pig(id); return "gone" if q == null else "%s%s%s%s" % [q.st, q.ill, q.hid, q.order.is_empty()])
	sel_pig = id
func open_pig(id: int) -> void:
	var farm = main.farm; var p = farm.pig(id); if p == null: return
	if farm.spot(id): note(T("Good eye. You found it before anyone else"))
	if p.kind == "sow" and farm.room(p.room) and farm.room(p.room).kind in D.BARN: open_sow(id); return
	super(id)

# ---------------------------------------------------------------- one father for a whole group
func open_group(rid: int) -> void:
	var farm = main.farm; var list: Array = farm.ready_sows(rid); if list.is_empty(): open_room(rid); return
	var sow = list[0]
	_open(T("A father for %d mother%s") % [list.size(), "" if list.size() == 1 else T("s")], func():
		var n: int = farm.ready_sows(rid).size(); if n == 0: say(T("No mother here is waiting any more.")); add(button(T("Back to the barn"), open_room.bind(rid), "soft", 14)); return
		var pick := func(f: Dictionary) -> void: if ok(farm.mate_group(rid, f), "coin" if f.has("breed") else "chime"): note(T("Your team mates the whole group today")); open_room(rid)
		say(T("The whole group is mated on the same day, so the piglets are all one age. Different breeds together give stronger, faster piglets."))
		var best: String = farm.best_father(sow.breed); var bc := card(Color("f3ead0")); var bv := col(5); bc.add_child(bv); bv.add_child(text(T("Best for %s: %s fathers") % [D.BREEDS[sow.breed].name, D.BREEDS[best].name], 16, INK, true, true)); bv.add_child(button(T("Choose them, %s for the group") % cash(farm.mate_cost(best, false) * n), func(): pick.call({"breed": best, "star": false}), "main", 14)); bv.add_child(button(T("Always choose the best by itself"), func(): if ok(farm.set_auto("mate", "best"), "chime"): open_room(rid), "soft", 13)); add(bc)
		for b in farm.s.pigs.filter(func(q): return q.kind == "boar" and not q.away):
			var rel: bool = list.any(func(q): return farm.related(q, b)); var c := card(Color("ecd2ca") if rel else SOFT); var v := col(5); c.add_child(v); v.add_child(text(T("Your own %s") % b.name, 17, INK, true)); v.add_child(text(farm.breed_name(b) + (T(". Close relative of some of them: few, weak piglets") if rel else T(", about %d piglets each") % roundi(farm.expected_litter(sow, b))), 13, RED if rel else DIM, false, true)); v.add_child(traits(b)); v.add_child(button(T("Choose him, free"), func(): pick.call({"own": b.id}))); add(c)
		head(T("Fathers from other farms")); add(lands(_redraw, best))
		for k in breeds_here():
			var q = D.BREEDS[k]; var c := card(); var v := col(6); c.add_child(v); var h := row(10); v.add_child(h); h.add_child(face(k, 92)); var t := col(1); h.add_child(t); t.add_child(text(q.name, 17, INK, true)); t.add_child(text(T("About %d piglets each") % roundi(farm.expected_litter(sow, farm._dose(k, false))), 13, DIM)); t.add_child(text(q.note, 13, DIM, false, true)); v.add_child(traits(q)); var bs := row(6); v.add_child(bs)
			for star in [false, true]: var b := button("%s %s" % [T("Star males") if star else T("Farm males"), cash(farm.mate_cost(k, star) * n)], func(): pick.call({"breed": k, "star": star}), "main" if not star else "on", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bs.add_child(b)
			add(c),
	func(): return "%d%d" % [farm.ready_sows(rid).size(), farm.s.pigs.filter(func(p): return p.kind == "boar").size()])
func _tap(n: Dictionary) -> void:
	if main.tool: return
	match n.kind:
		"power": open_control(); main.sound.play("click")
		"nobarn": open_room(n.room); main.sound.play("click")
		"heat" when n.id == 0: open_group(n.room); main.sound.play("click")
		_: super(n)

# ---------------------------------------------------------------- buying pigs for barns
func open_pigs() -> void:
	if not main.farm.modern(): super(); return
	_open(T("Buy pigs"), func():
		var farm = main.farm; var tabs := row(6); add(tabs)
		for t in [["young", T("Young")], ["half", T("Half-grown")], ["sow", T("Mothers")], ["boar", T("Fathers")]]: var b := button(t[1], func(): _tab = t[0]; _redraw(), "on" if _tab == t[0] else "soft", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tabs.add_child(b)
		add(text({"young": T("One lorry fills a whole barn with pigs of about 25 kg. They are ready for market in 9 to 12 minutes."), "half": T("About 55 kg. They cost more, but are ready in 5 to 6 minutes."), "sow": T("Mothers arrive expecting, as one group, timed to fit your birth barn."), "boar": T("His matings are free, and he can father a whole group. Needs an empty father pen.")}[_tab], 14, DIM, false, true))
		var lv: float = farm.cycle_level(); add(text(T("Prices follow the pork market. They are %s right now.") % (T("high") if lv > 0.35 else T("low") if lv < -0.35 else T("about normal")), 14, RED if lv > 0.35 else GREEN if lv < -0.35 else DIM, false, true))
		var to = _free_barn(farm); var kind: String = {"young": "finish", "half": "finish", "sow": "breed", "boar": "boar"}[_tab]
		if farm.rooms_of(kind).is_empty(): var c := card(Color("f3ead0")); var v := col(5); c.add_child(v); v.add_child(text(T("You need a %s first.") % D.ROOMS[kind].name.to_lower(), 15, INK, true, true)); v.add_child(button(T("Open Build"), open_build, "main", 14)); add(c)
		elif kind == "finish": say(T("Goes into: %s") % farm.room_name(to) if to else T("No finishing barn is clean and empty. Sell the pigs in one, have it washed, or build another."), INK if to else Color("8a5520"), 15)
		var mine: String = farm.main_breed(); var order: Array = [mine] + (breeds_here(mine) if _land else D.BREED_ORDER.filter(func(k): return k != mine and D.BREEDS[k].from == D.BREEDS[mine].from))
		for b in order:
			var q = D.BREEDS[b]; var c := card(); var v := col(6); c.add_child(v); var h := row(10); v.add_child(h); h.add_child(face(b, 104)); var t := col(1); h.add_child(t); t.add_child(text(q.name, 17, INK, true)); t.add_child(breed_line(b, mine)); t.add_child(text(q.note, 13, DIM, false, true)); v.add_child(text(q.perk, 14, Color("75551c"), true, true)); v.add_child(traits(q))
			var base: int = {"young": D.PRICE_YOUNG, "half": D.PRICE_HALF, "sow": D.PRICE_MOTHER, "boar": D.PRICE_FATHER}[_tab]; var cost: int = farm.stock_cost(b, base); var bs := row(6); v.add_child(bs)
			var put := func(n: int, words: String, f: Callable) -> void: var bt := button(words, func(): if ok(f.call(), "coin"): note(T("The lorry is bringing %d %s pig%s") % [n, q.name, "" if n == 1 else T("s")]), "main", 14); bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bs.add_child(bt); _live.append(func(): bt.disabled = farm.s.money < cost * n)
			if kind == "finish":
				if to: var n: int = farm.group_size(to, b); put.call(n, T("Fill the barn: %d for %s") % [n, cash(cost * n)], func(): return farm.buy_group(b, to.id, _tab == "half")); v.add_child(_feed_line(farm, b, n, cost * n))
			elif kind == "breed":
				var n: int = farm.sow_group(); if n > 0: put.call(n, T("A group of %d for %s") % [n, cash(cost * n)], func(): return farm.buy_mothers(b, n))
				elif not farm.rooms_of("breed").is_empty(): v.add_child(text(T("The breeding barn is full."), 13, DIM))
			elif not farm.rooms_of("boar").is_empty(): put.call(1, T("Buy for %s") % cash(cost), func(): return farm.buy_adult("boar", b, farm.rooms_of("boar")[0].id))
			add(c)
			if b == mine: head(T("Other breeds")); add(lands(_redraw, mine))
		if farm.rooms_of("grow") or farm.rooms_of("mother"): add(button(T("Buy for a small pen instead"), func(): _small = true; _redraw(), "soft", 13)) if not _small else _small_pens(farm),
	func(): var farm = main.farm; var to = _free_barn(farm); return T("pigs%d %d %d %d") % [int(farm.cycle_level() * 6.0), to.id if to else 0, farm.sow_group(), farm.rooms_of("boar").size()])
## What a group will still eat before it can be sold, and a warning when the money will not last.
func _feed_line(farm, b: String, n: int, cost: int) -> Label:
	var l := text("", 13, DIM, false, true); var w: float = 25.0 if _tab == "young" else 55.0; var food: float = n * (112.0 - w) * 2.9 / D.SACK_KG * D.BREEDS[b].get("size", 1.0) * farm.sack_price()
	_live.append(func():
		var left: float = farm.s.money - cost; var mins: float = 10.5 if _tab == "young" else 5.5; var burn: float = farm.burn() + food / mins; var lasts: float = (maxf(0.0, left) + maxf(0.0, farm.tab_max() - farm.s.tab)) / burn; var first: float = minf(mins, farm.first_sale())
		var bad: bool = left >= 0.0 and lasts < first; l.text = T("Feed until they are sold: about %s.") % cash(food) + (T(" Careful: after this, your money lasts about %s, and the first pigs are ready in %s.") % [clock(lasts * 60.0), clock(first * 60.0)] if bad else ""); l.add_theme_color_override("font_color", RED if bad else DIM))
	return l
var _small := false
func _small_pens(farm) -> void:
	head(T("For your small pens"))
	for b in [farm.main_breed()] + breeds_here(farm.main_breed()):
		var base: int = {"young": D.PRICE_YOUNG, "half": D.PRICE_HALF, "sow": D.PRICE_MOTHER, "boar": D.PRICE_FATHER}[_tab]; var cost: int = farm.stock_cost(b, base); var h := row(6); h.add_child(text(D.BREEDS[b].name, 14, INK, false, true))
		for n in ([1, 4, 8] if _tab in ["young", "half"] else [1]): h.add_child(button(T("%d for %s") % [n, cash(cost * n)], _buy.bind(b, n), "soft", 13))
		add(h)
func _free_barn(farm):
	for r in farm.rooms_of("finish"): if not farm._booked(r) and farm.clean(r): return r
	# A group that has only just arrived can still be topped up.
	for r in farm.rooms_of("finish"): if farm.space(r) >= 5 and farm._mix.get(r.id, {}).size() <= 1 and farm.s.lots.values().any(func(l): return l.bought and farm.s.day - l.day < 8.0 and farm._mix.get(r.id, {}).has(l.id)): return r
	return null

# ---------------------------------------------------------------- the plan and building
func plan_card(farm) -> Control:
	var b: String = farm.main_breed(); var L = D.LINES[b]; var c := card(); var v := col(6); c.add_child(v); var h := row(10); v.add_child(h); h.add_child(face(b, 104)); var t := col(1); h.add_child(t); t.add_child(text(L.name, 18, INK, true, true)); t.add_child(text(T("Best for %s pigs") % D.BREEDS[b].name, 13, DIM)); v.add_child(text(L.idea, 14, INK, false, true))
	for l in [[T("Father"), D.BREEDS[farm.best_father(b)].name], [T("Special"), D.BREEDS[b].perk], [T("One line"), T("3 groups of %d mothers, a birth barn, a nursery and %d finishing barns. About 60 pigs go to market every 4 minutes.") % [L.crates, L.get("finish", 2)]]]: var o := row(8); var n := text(l[0], 13, DIM); n.custom_minimum_size.x = 56; n.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; o.add_child(n); o.add_child(text(l[1], 13, INK, false, true)); v.add_child(o)
	return c

# ---------------------------------------------------------------- the start screen and the news
func start_text() -> Dictionary: return {"modern": [T("Modern AI farm"), T("Closed barns, big groups, AI and a control room. You start with %s.") % cash(D.MODERN_MONEY)], "village": [T("Village farm"), T("Small pens, your own two hands and $6,000. You can go modern later.")]}
func whats_new_barns() -> void:
	var farm = main.farm
	_dialog(T("What is new on your farm"), [T("Pigs are solid now, and walk around each other. Workers kneel down and use their hands for births, matings and injections. Every sound is new."), T("You can now run a modern AI farm. Pigs move through breeding, birth, nursery and finishing barns as one group, and each barn is washed in between."), T("AI listens for coughs, weighs pigs by camera, sends out inspection robots and sets the feed. It is not always right, and it learns."), T("Control shows what every barn is waiting for, and the numbers real pig companies are run by."), T("There is a new Medicine menu too: real drugs with waiting times, births that get stuck, and a surgeon who operates. Factory lets you sell your own meat, and Company lets you grow to many sites."), T("Your farm stays as it is. To add barns, research Industrial barns in Technology. To start modern from day one, begin a new farm, which replaces this one.")], [[T("Open Technology"), open_tech], [T("Back to work"), func(): pass, "soft"]] if farm.rooms_of("office") else [[T("Got it"), func(): pass]])
