extends "res://scripts/barnui.gd"
## Medicine and surgery: the drug cabinet, the rules your team follows, the surgeons, and what to do about one pig.
const WARM := Color("f3ead0")
const ROSE := Color("f3d9d2")
const RULES_CURE := ["right", "broad"]

## Adds something under a menu that another script has made.
func _more(extra: Callable, watch: Callable) -> void:
	var old := _view; var key := _key; _view = func(): old.call(); extra.call()
	_key = func(): return str(key.call()) + str(watch.call())
	_last = str(_key.call()); _redraw()
func refresh() -> void:
	super()
	var farm = main.farm; _hud.dot_vet.visible = not farm.s.auto.vet and farm.needs().any(func(n): return n.kind in ["hernia", "prolapse", "quiet"] or (n.kind == "stuck" and not n.job))
func _count(n: int, one: String, many := "") -> String: return "%d%s" % [n, T(one)] if Lang.code == "zh" else "%d %s" % [n, one if n == 1 else many if many else one + "s"]
func _days_text(d: float) -> String: return T("Can be sold at once") if d <= 0.0 else T("%d days before it can be sold") % ceili(d)

# ---------------------------------------------------------------- the Medicine menu
func open_vet() -> void:
	_open(T("Medicine"), func():
		var farm = main.farm; var v: Dictionary = farm.s.vet; _open_cases(farm)
		head(T("Treating illness")); add(choice(RULES_CURE.map(func(k): return [k, D.CURE_WAYS[k].name]), v.cure, func(k): v.cure = k; main.sound.play("click"); refresh())); say(D.CURE_WAYS[v.cure].text, DIM, 13)
		var wait: Array = farm.s.pigs.filter(func(p): return p.wd > 0.0 and p.kind == "pig" and p.mum == 0); if wait: say(T("%s still %s medicine in the body and cannot be sold yet. Selling too early is against the law.") % [_count(wait.size(), "pig"), T("has") if wait.size() == 1 else T("have")], INK, 14)
		head(T("Newborn piglets")); _rule(T("Iron at three days old"), T("$0.50 a piglet. Without it they fall behind."), "iron")
		add(text(T("Male piglets"), 15, INK, true)); add(choice(D.MALES.keys().map(func(k): return [k, D.MALES[k].name]), v.males, func(k): v.males = k; main.sound.play("click"); refresh())); say(D.MALES[v.males].text, DIM, 13)
		if v.males != "whole": _rule(T("Keep the best male of each litter whole"), T("So you can raise your own father pigs."), "best")
		_rule(T("Pain relief"), T("$1 a piglet, $3 for an operation. Without it more wounds go bad, and the inspector takes marks off."), "pain")
		head(T("Mothers")); _rule(T("Help mothers who do not come into heat"), T("$14 for eCG with hCG. About one first-time mother in four needs it."), "heat", "late", "ask")
		if farm.modern(): _rule(T("Start births together"), T("$6 for prostaglandin on day 113, so a whole birth barn is finished sooner."), "start")
		_surgeons(farm); if farm.s.tech.has("embryo"): _store(farm)
		head(T("In the cabinet"))
		for i in D.CURES: _drug(T(D.CURES[i][0]).capitalize(), T("For %s. %s.") % [farm.low(D.ILLS[i].name), _days_text(D.CURES[i][1])])
		_drug(T("Oxytetracycline"), T("For most infections, but not always enough. %s.") % _days_text(D.BROAD.days)); _drug(T("Meloxicam"), T("Pain relief with every operation. %s.") % _days_text(D.PAIN.days))
		for k in D.DRUGS: _drug(D.DRUGS[k].name, D.DRUGS[k].text)
		say(T("Waiting times are China's official ones for pigs, and Europe's for meloxicam."), DIM, 13); head(T("Autopilot")); switch(T("Look after births and operations"), T("Picks the right drug, calls the surgeon when it pays, and reports the man with the powder."), "vet"),
	func(): var s = main.farm.s; return "%s%s%s%s%s%s%s%s%s" % [s.vet.cure, s.vet.males, s.vet.iron, s.vet.best, s.vet.pain, s.vet.heat, s.vet.start, s.auto.vet, s.tech.has("embryo")] + _vet_watch())
func _vet_watch() -> String:
	var farm = main.farm; var v: Dictionary = farm.s.vet; return "%s %s %s %s %d %s %d" % [v.ops, v.doctors.map(func(d): return d.name), farm.has_surgeon(), v.caller.get("name", ""), v.log.size() + v.done, v.stock.map(func(b): return b.n), farm.rooms_of("surgery").size()] + str(farm.s.pigs.filter(func(p): return p.case != "" or not p.stuck.is_empty() or farm.quiet_sow(p)).map(func(p): return [p.id, p.op, p.todo]))
func _rule(title_text: String, what: String, key: String, yes = true, no = false) -> void:
	var v: Dictionary = main.farm.s.vet; var on: bool = v[key] == yes; var h := row(8); var t := col(0); h.add_child(t); t.add_child(text(title_text, 15, INK, true, true)); t.add_child(text(what, 13, DIM, false, true))
	var b := button(T("On") if on else T("Off"), func(): v[key] = no if on else yes; main.sound.play("click"); refresh(), "green" if on else "soft", 13); b.custom_minimum_size.x = 56; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b); add(h)
func _drug(name_of: String, what: String) -> void: var v := col(0); v.add_child(text(name_of, 15, INK, true)); v.add_child(text(what, 13, DIM, false, true)); add(v)
## Everything that waits for a decision, each with its button.
func _open_cases(farm) -> void:
	var list: Array = farm.s.pigs.filter(func(p): return not p.away and p.op == "" and (not p.stuck.is_empty() or (p.case != "" and p.mum == 0 and not p.leave and (p.case == "prolapse" or p.age >= D.HERNIA.from)) or (farm.quiet_sow(p) and p.todo.is_empty())))
	if list.is_empty(): return
	head(T("Needs a decision")); var some: Array = farm.hernias()
	if some.size() > 1: add(button(T("Repair all %d hernias, %s") % [some.size(), cash(farm.hernia_bill())], func(): if ok(farm.fix_hernias(), "chime"): note(T("%d operations are on the list") % some.size()), "main", 14))
	for p in list.slice(0, 6):
		var c := card(SOFT, 10, 10, 6); var h := row(8); c.add_child(h); var t := col(0); h.add_child(t); t.add_child(text(p.name, 15, INK, true)); t.add_child(text(farm.stage(p), 13, RED)); h.add_child(button(T("Decide"), open_pig.bind(p.id), "main", 13)); add(c)
	if list.size() > 6: say(T("And %d more.") % (list.size() - 6), DIM, 13)
func _surgeons(farm) -> void:
	var v: Dictionary = farm.s.vet; head(T("Operations")); var own: Array = farm.s.staff.filter(func(w): return w.get("vet", 0.0) > 0.0)
	for w in own: var c := card(); var h := row(8); c.add_child(h); var t := col(0); h.add_child(t); t.add_child(text(T("%s, your surgeon") % w.name, 16, INK, true, true)); var d := text("", 13, DIM); t.add_child(d); _live.append(func(): d.text = doing(w)); h.add_child(button(T("Manage"), open_person.bind(w.id), "soft", 13)); add(c)
	if own.is_empty(): say(T("Your team cannot operate. The district surgeon comes for %s a visit and does everything on the list.") % cash(D.CALLOUT), INK, 14)
	var r = farm.theatre(); if r == null: var cost: int = farm.build_cost("surgery", Rect2i(0, 0, 4, 3)); say(D.ROOMS.surgery.text, DIM, 13); add(button(T("Build a surgery room, %s") % cash(cost), func(): ok(farm.auto_build("surgery", Vector2i(4, 3)), "build"), "main", 13))
	if v.ops:
		for o in v.ops: var p = farm.pig(o.pig); if p: var l := text("", 14, INK, false, true); add(l); _live.append(func(): l.text = T("%s: %s. %s") % [p.name, farm.low(D.OPS[o.kind].name), farm.stage(p)])
	if own.is_empty(): head(T("Vet surgeons looking for work")); _doctors(farm); say(T("Your own surgeon pays off with a big herd. Between operations they help with the pigs."), DIM, 13)
	if v.done:
		head(T("Results")); say(T("%d of %d operations went well.") % [v.well, v.done], INK, 14)
		for q in v.log.slice(0, 5): var h := row(8); var ic := Icon.new("tick" if q.good else "dot", 18, GREEN if q.good else RED); ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; h.add_child(ic); h.add_child(text(q.text, 14, INK, false, true)); add(h)
func _doctors(farm) -> void:
	for i in farm.s.vet.doctors.size():
		var a = farm.s.vet.doctors[i]; var c := card(); var t := col(5); c.add_child(t); var h := row(); t.add_child(h); h.add_child(text(a.name, 17, INK, true, true)); h.add_child(text(T("$%d a minute") % a.wage, 14, DIM)); t.add_child(skills(a)); t.add_child(text(T("%s. %s.") % [D.QUIRKS[a.quirk].name, D.QUIRKS[a.quirk].text], 14, INK, false, true)); t.add_child(button(T("Hire for %s") % cash(a.wage * 3), func(): ok(farm.hire_surgeon(i)))); add(c)
func _store(farm) -> void:
	head(T("Embryos in store"))
	if farm.s.vet.stock.is_empty(): say(T("None yet. Open a mother who is ready for a father, and choose \"Collect embryos\"."), DIM, 14)
	for b in farm.s.vet.stock: say(T("%d from %s with a %s father. Open an ordinary mother who is ready, and let her carry them.") % [b.n, b.name, D.BREEDS[b.father.breed].name], INK, 14)

# ---------------------------------------------------------------- one pig: what is wrong, and what you can do
func _pig_key(p) -> String:
	if p == null: return "gone"
	var farm = main.farm; return "%s%s%s%s%s%s%d%d%s%s%s%s" % [p.case, p.op, p.whole, p.leave, p.cut, p.wd > 0.0, p.stuck.get("hands", -1), p.stuck.get("oxy", -1), p.stuck.get("again", false), p.todo, farm.surgeon_here(), farm.quiet_sow(p)] + str(p.donor.get("n", -1)) + str(farm.s.vet.stock.size())
func open_pig(id: int) -> void:
	super(id); var farm = main.farm; var p = farm.pig(id); if p == null or p.kind == "sow" or sel_pig != id: return
	_more(func(): _pig_part(farm, p), func(): return _pig_key(farm.pig(id)))
func open_sow(id: int) -> void: super(id); if main.farm.pig(id): _more(func(): pass, func(): return _pig_key(main.farm.pig(id)))
func _pig_part(farm, p) -> void:
	var c = _case_card(farm, p); if c: add(c); _box.move_child(c, 1)
	if p.wd > 0.0 and p.kind == "pig":
		var w := card(WARM); var v := col(4); w.add_child(v); var l := text("", 15, INK, true, true); v.add_child(l); _live.append(func(): l.text = T("%s is still in its body for %d days") % [T(p.drug).left(1).to_upper() + T(p.drug).substr(1), ceili(p.wd)]); v.add_child(text(T("Selling before that breaks the law. The slaughterhouse tests some pigs, and then you lose the money, pay a fine and lose your good name."), 13, DIM, false, true))
		if p.mum == 0 and farm.weight(p) >= 60.0 and p.op == "": v.add_child(button(T("Sell anyway, and risk it"), func(): if ok(farm.sell_early([p.id])): close(), "red", 13))
		add(w); _box.move_child(w, 2 if c else 1)
	if p.kind != "pig" or p.female: return
	if p.cut == "":
		add(text(T("He has not been castrated."), 14, DIM))
		if p.age < 60.0: add(button(T("Let the team castrate him") if p.whole else T("Keep him whole"), func(): ok(farm.whole(p.id, not p.whole)), "soft")); say(T("A whole male can become one of your fathers once he is nearly grown."), DIM, 13)
	elif p.cut in ["cut", "m1", "m2"]: add(text({"cut": T("Castrated in his first days."), "m1": T("Had his first castration vaccine."), "m2": T("Had both castration vaccines.")}[p.cut], 14, DIM))
## The card at the top of a pig's menu. Null when there is nothing to decide.
func _case_card(farm, p):
	var kind: String = "csec" if p.stuck else p.case; if p.op: return _list_card(farm, p)
	if kind == "" or p.mum: return null
	var c := card(ROSE); var v := col(5); c.add_child(v); v.add_child(text(T("Stuck birth") if p.stuck else D.CASES[p.case].name, 18, RED, true))
	if p.stuck: _stuck_part(farm, p, v); return c
	v.add_child(text(D.CASES[p.case].text, 14, INK, false, true)); var whole_: int = int(farm.price(p) / D.CASES[p.case].price); _op_button(farm, p, kind, v, T("It then sells for its full price.") if p.case == "hernia" else T("The stitch stays in for five days."))
	var many: int = farm.hernias().size(); if p.case == "hernia" and many > 1: v.add_child(button(T("Repair all %d hernias, %s") % [many, cash(farm.hernia_bill())], func(): ok(farm.fix_hernias(), "chime"), "main", 14)); v.add_child(text(T("One visit, so the fee is paid once."), 13, DIM))
	var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 6); h.add_theme_constant_override("v_separation", 6); v.add_child(h); var b := button("", func(): if ok(farm.sell([p.id])): close(), "soft", 13); h.add_child(b); _live.append(func(): b.text = T("Sell it as it is, %s") % cash(farm.price(p)); b.tooltip_text = T("Healthy, it would sell for %s today") % cash(whole_))
	if p.case == "hernia" and not p.leave: h.add_child(button(T("Leave it"), func(): p.leave = true; main.sound.play("click"); refresh(), "soft", 13))
	h.add_child(button(T("Put it down"), _let_go_ask.bind(p.id), "red", 13)); return c
func _op_button(farm, p, kind: String, v: Control, after: String) -> void:
	var why: String = farm.why_not_op(p, kind); var b := button(T("%s, %s") % [T("Operate") if kind != "csec" else T("Caesarean"), cash(farm.op_cost(kind))], func(): if ok(farm.order_op(p.id, kind), "chime"): refresh(), "main", 15); b.disabled = why != "" and why != T("Not enough money"); v.add_child(b); if b.disabled: v.add_child(text(why, 13, Color("8a5520"), false, true)); return
	var where: String = T("in the surgery room") if farm.theatre() and kind != "csec" else T("in the pen"); v.add_child(text(T("Goes well about %d times in 100, %s%s. %s") % [roundi(farm.op_chance(p, kind) * 100.0), where, "" if farm.surgeon_here() else T(", with %s for the surgeon's visit") % cash(D.CALLOUT), after], 13, DIM, false, true))
func _list_card(farm, p) -> Control:
	var c := card(WARM); var v := col(4); c.add_child(v); v.add_child(text(D.OPS[p.op].name, 18, INK, true)); var l := text("", 14, INK, false, true); v.add_child(l)
	_live.append(func():
		var d: Dictionary = farm.s.vet.caller; var first: bool = farm.s.vet.ops and farm.s.vet.ops[0].pig == p.id
		l.text = T("The surgeon is working now.") if p.table or p.get("drape", 0.0) > farm.s.t else T("%s is on the way to the farm.") % d.name if not d.is_empty() and d.wait > 0.0 else T("Next on the list.") if first else T("Waiting for its turn.")); return c
func _stuck_part(farm, p, v: Control) -> void:
	var q: Dictionary = p.stuck; var l := text("", 14, INK, false, true); v.add_child(l)
	_live.append(func(): if p.stuck: l.text = T("%s still to come%s.") % [_count(p.left, T("piglet is"), T("piglets are")), T(". Every few seconds counts") if p.stuck.t > 12.0 else ""])
	if q.hands == 0: v.add_child(text(T("A helper is on the way to turn the piglet by hand."), 14, INK, false, true))
	else: v.add_child(text(T("She is worn out and has stopped pushing. Oxytocin usually helps.") if q.why == "tired" else T("A piglet lies across the way. Oxytocin would make it worse. She needs a caesarean, or one more try by hand."), 14, INK, true, true))
	if q.hands > 0:
		var o := button(T("Oxytocin, %s") % cash(D.DRUGS.oxy.cost) if not p.todo.has("oxy") else T("Oxytocin is on its way"), func(): ok(farm.give(p.id, "oxy"), "click"), "main" if q.why == "tired" else "soft", 14); o.disabled = p.todo.has("oxy"); v.add_child(o); if q.oxy: v.add_child(text(T("Given %s. More than twice is dangerous.") % (T("once") if q.oxy == 1 else T("twice")), 13, Color("8a5520")))
	_op_button(farm, p, "csec", v, T("She may need help again at later births.")); if q.hands > 0 and not q.again: v.add_child(button(T("Try by hand again"), func(): ok(farm.try_again(p.id), "click"), "soft", 13))
func _let_go_ask(id: int) -> void:
	var p = main.farm.pig(id); if p == null: return
	_dialog(T("Put %s down?") % p.name, [T("It is quick and painless, and nobody thinks less of you for it."), T("You cannot undo this.")], [[T("Keep %s") % p.name, func(): pass], [T("Put down"), func(): if ok(main.farm.let_go(id)): close(), "red"]])
func _sow(p) -> void:
	super(p); var farm = main.farm; var c = _case_card(farm, p); if c: add(c); if farm.room(p.room).kind == "mother": _box.move_child(c, 0)
	if p.donor: say(T("pFSH: %d of 3 shots given. Then the surgeon collects the embryos.") % p.donor.n, INK, 14)
	if farm.quiet_sow(p):
		var q := card(WARM); var v := col(5); q.add_child(v); v.add_child(text(T("She is not coming into heat"), 17, INK, true, true)); v.add_child(text(T("Some mothers do not, most often after their first litter. Left alone it takes about three more weeks."), 14, INK, false, true))
		v.add_child(text(T("The injection is on its way."), 14, GREEN, true) if p.todo.has("heat") else button(T("eCG with hCG, %s") % cash(D.DRUGS.heat.cost), func(): ok(farm.give(p.id, "heat"), "click"), "main", 14)); v.add_child(button(T("Always do this by itself"), func(): farm.s.vet.heat = "late"; main.sound.play("chime"); refresh(), "soft", 13)); add(q)
	if p.scar: say(T("She has had a caesarean. Her litters are a little smaller, and births get stuck more often."), DIM, 13)
	if p.st == "preg" and p.st_t >= D.TO_BIRTH - 1.0 and p.term > p.st_t + 1.5:
		var early: bool = p.st_t < D.LABOUR.early; add(button(T("Start the birth, %s") % cash(D.DRUGS.start.cost) if not p.todo.has("start") else T("The injection is on its way"), func(): ok(farm.give(p.id, "start"), "click"), "soft", 13)); say(T("Day %d. Before day %d the piglets come too early, and are weak.") % [int(p.st_t), int(D.LABOUR.early)] if early else T("Prostaglandin starts the birth about a day later."), RED if early else DIM, 13)
	if farm.s.tech.has("embryo") and p.st == "ready" and p.order.is_empty(): _embryos(farm, p)
func _embryos(farm, p) -> void:
	var c := card(); var v := col(5); c.add_child(v); v.add_child(text(T("Embryo transfer"), 17, INK, true)); var best: String = farm.best_father(p.breed); var why: String = farm.why_not_flush(p)
	v.add_child(text(T("Three shots of pFSH, a star %s father, and the surgeon collects the embryos. Best with your very best mother.") % D.BREEDS[best].name, 14, DIM, false, true)); var b := button(T("Collect embryos, %s") % cash(farm.flush_cost(best, true)), func(): ok(farm.flush(p.id, best, true), "chime"), "main", 14); b.disabled = why != ""; v.add_child(b); if why: v.add_child(text(why, 13, Color("8a5520"), false, true))
	for q in farm.s.vet.stock: v.add_child(button(T("Let her carry %d from %s, %s") % [mini(q.n, D.EGGS.most), q.name, cash(D.EGGS.cost)], func(): ok(farm.implant(p.id, q.id), "chime"), "soft", 14))
	add(c)

# ---------------------------------------------------------------- the surgery room, the barns, and people
func open_room(id: int) -> void:
	var farm = main.farm; var r = farm.room(id); if r == null: return
	if r.kind == "surgery": _theatre_menu(id); return
	super(id)
	_more(func(): if r.kind == "breed": _in_step(farm, id), func(): return "" if farm.room(id) == null else str(farm.adults_in(id).filter(func(p): return p.kind == "sow").map(_pig_key)) if r.kind == "mother" else "%d%s" % [farm.out_of_step(id).size() if r.kind == "breed" else 0, farm.s.vet.stock.size()])
func _in_step(farm, id: int) -> void:
	var list: Array = farm.out_of_step(id); if list.size() < 3: return
	head(T("One group, one day")); add(button(T("Bring %d mothers into heat together, %s") % [list.size(), cash(farm.step_cost(id))], func(): ok(farm.in_step(id), "chime"), "soft", 14)); say(T("Altrenogest in the feed for 14 days. Worth it when mothers are out of step. They wait 18 days in all."), DIM, 13)
func _theatre_menu(id: int) -> void:
	var farm = main.farm
	_open(T("Surgery room"), func():
		var r = farm.room(id); say(D.ROOMS.surgery.text, INK, 15); var here: Array = farm.pigs_in(id)
		for p in here: var c := card(SOFT, 10, 10, 6); var h := row(8); c.add_child(h); var t := col(0); h.add_child(t); t.add_child(text(p.name, 15, INK, true)); var d := text("", 13, DIM); t.add_child(d); h.add_child(button(T("Look"), open_pig.bind(p.id), "soft", 13)); add(c); _live.append(func(): d.text = T("Resting, goes home in %s") % clock(maxf(0.0, p.hold - farm.s.t)) if p.op == "" else farm.stage(p))
		if here.is_empty(): say(T("Nobody is here right now."), DIM, 14)
		_open_cases(farm); _surgeons(farm)
		if here.is_empty(): add(button(T("Take down for %s back") % cash(farm.build_cost(r.kind, farm.rect(r)) * 0.5), func(): if ok(farm.remove_room(id), "build"): close(), "red")),
	func(): return "gone" if farm.room(id) == null else str(farm.pigs_in(id).map(func(p): return [p.id, p.op])) + _vet_watch())
func skills(a: Dictionary) -> Control:
	var g := super(a); if a.get("vet", 0.0) <= 0.0: return g
	var l := text(T("Surgery"), 13, DIM); l.custom_minimum_size.x = 74; g.add_child(l); var m := Graph.new(GREEN, 8.0); m.put((a.vet - 0.4) / 1.1); g.add_child(m); return g
func open_people() -> void:
	super(); _more(func(): head(T("Vet surgeons")); _doctors(main.farm); say(T("Only a vet surgeon can operate."), DIM, 13), func(): return main.farm.s.vet.doctors.map(func(d): return d.name))
func _sell_all(list: Array) -> void:
	super(list); var farm = main.farm; var rooms_ := {}; for p in list: rooms_[p.room] = true
	var wait: Array = farm.s.pigs.filter(func(p): return rooms_.has(p.room) and p.wd > 0.0 and p.kind == "pig" and farm.weight(p) >= D.READY_KG); if wait: say(T("%s medicine in the body and stay%s behind.") % [_count(wait.size(), T("more still has"), T("more still have")), T("s") if wait.size() == 1 else ""], DIM, 13)
func _tap(n: Dictionary) -> void:
	if main.tool: return
	match n.kind:
		"hernia", "prolapse", "quiet", "stuck": open_pig(n.id); main.sound.play("click")
		"op": open_vet(); main.sound.play("click")
		_: super(n)

# ---------------------------------------------------------------- the man with the cool box, and news
func _draw_alert() -> void:
	var farm = main.farm; var g: Dictionary = farm.s.vet.dealer; var c: Dictionary = farm.s.care
	if g.is_empty() or g.over or c.plague or c.ask: super(); return
	_alert.visible = true
	if _alert.get_meta("k", "") != "dealer":
		_alert.set_meta("k", "dealer"); for o in _alert.get_children(): _alert.remove_child(o); o.queue_free()
		_alert.add_theme_stylebox_override("panel", sb(Color("f3e4c8"), 14, 14, 11)); var v := col(5); _alert.add_child(v); var q := text(T("A man with a cool box"), 17, INK, true, true); q.custom_minimum_size.x = 272; v.add_child(q); v.add_child(text("\"%s\"" % g.line, 14, INK, false, true)); v.add_child(text(T("It is clenbuterol, a banned drug. Your pigs would sell for %d%% more, until a load is tested.") % roundi((D.DEALER.boost - 1.0) * 100.0), 13, DIM, false, true)); var l := text("", 13, DIM); v.add_child(l); _alert.set_meta("l", l)
		var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 6); h.add_theme_constant_override("v_separation", 6); v.add_child(h)
		h.add_child(button(T("Report him"), func(): _deal("report"), "main", 13)); h.add_child(button(T("Send him away"), func(): _deal("no"), "soft", 13)); h.add_child(button(T("Buy it, %s") % cash(D.DEALER.cost), _powder_ask, "red", 13)); _alert.reset_size.call_deferred()
	(_alert.get_meta("l") as Label).text = T("He leaves in %s") % clock(g.left)
func _deal(how: String) -> void: if ok(main.farm.dealer(how), "chime" if how == "report" else "click"): _alert.set_meta("k", ""); refresh()
func _powder_ask() -> void:
	_dialog(T("Buy the powder?"), [T("It has been illegal in Chinese pig feed since 2002, and it can make people ill."), T("About one load in three is tested. If yours is, the load is destroyed. You pay %s, lose your contracts and most of your good name, and get a D from the inspector.") % cash(D.DEALER.fine)], [[T("Do not buy"), func(): pass], [T("Buy it"), func(): _deal("buy"), "red"]])
func whats_new_vet() -> void:
	_dialog(T("What is new on your farm"), [T("Every disease now has its real drug, with a real waiting time before the pig can be sold."), T("Piglets get iron, and castration with pain relief, at three days old. You can choose a vaccine instead."), T("Births can get stuck. A helper tries by hand first. Then you choose between oxytocin and a caesarean."), T("Some pigs get a hernia or a prolapse. Call the district surgeon, or build a surgery room and hire your own."), T("In Technology you can research embryo transfer with pFSH, so your best mother has far more piglets."), T("It is all in the new Medicine menu, and autopilot can do it for you."), T("Two more new menus: Factory, to sell your own meat, and Company, to grow into a pig company with many sites.")], [[T("Open Medicine"), open_vet], [T("Back to work"), func(): pass, "soft"]])
