extends "res://scripts/ui.gd"
## The Care menu: the inspector's grade, African swine fever and the village. Also the red alert card, and what changes in a pen's own menu.
const MARK_INK := {"A": Color("3f7a4a"), "B": Color("5c7a34"), "C": Color("a87420"), "D": Color("b9443a"), "": Color("8a9196")}
var _alert: PanelContainer

func _make_hud() -> void:
	super()
	_alert = card(Color("f3d9d2"), 14, 14, 11); _alert.visible = false; _alert.custom_minimum_size.x = 300; _side.add_child(_alert); _side.move_child(_alert, 0)
func refresh() -> void:
	super()
	var c: Dictionary = main.farm.s.care; _hud.care.text = c.mark if c.mark else T("None"); _hud.care.add_theme_color_override("font_color", {"A": Color("9fd0a2"), "B": Color("c3d79a"), "C": YEL, "D": Color("e08a72")}.get(c.mark, PAPER))
	_hud.dot_care.visible = not c.ask.is_empty() or not c.plague.is_empty() or (c.visit_t < D.VISIT_WARN and not main.farm.faults().is_empty())
	_draw_alert(); if _alert.visible: _next.visible = false

# ---------------------------------------------------------------- the alert card
func _draw_alert() -> void:
	var farm = main.farm; var c: Dictionary = farm.s.care; var g: Dictionary = c.plague; var soon: bool = c.visit_t < D.VISIT_WARN and c.visit.is_empty()
	_alert.visible = not g.is_empty() or not c.ask.is_empty() or soon
	if not _alert.visible: _alert.set_meta("k", ""); return
	var shut: int = farm.ways().filter(func(w): return w[1]).size(); var sick: Array = farm.sick_asf(); var bill: int = farm.guard_bill(); var list: Array = farm.faults() if soon else []; var k: String
	if g: k = "g%s%s%d%d%d" % [g.stage, g.hit, shut, sick.size(), bill]
	elif c.ask: k = "a%s%s" % [c.ask.who, farm.has_guard("hedge")]
	else: k = "v%d%d%s" % [list.size(), farm.faults_bill(), farm.mark_for(farm.care_now().score)]
	if _alert.get_meta("k", "") != k:
		_alert.set_meta("k", k); for o in _alert.get_children(): _alert.remove_child(o); o.queue_free()
		var v := col(5); _alert.add_child(v); var l := text("", 14, INK, false, true); l.custom_minimum_size.x = 272
		var put := func(t: String, dark: Color) -> void: var q := text(t, 17, dark, true, true); q.custom_minimum_size.x = 272; v.add_child(q); v.add_child(l)
		var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 6); h.add_theme_constant_override("v_separation", 6)
		if g:
			_alert.add_theme_stylebox_override("panel", sb(Color("f3d3cb"), 14, 14, 11)); put.call(T("African swine fever on your farm") if sick else T("African swine fever nearby"), RED)
			v.add_child(text(T("%d of 4 ways in are closed") % shut, 14, GREEN if shut == 4 else Color("8a5520"), true))
			if sick: h.add_child(button(T("Go to the pen"), func(): var s: Array = farm.sick_asf(); if s: _visit(s[0].room), "main", 13))
			if shut < 4: h.add_child(button(T("Close every way in%s") % (T(", ") + cash(bill) if bill else ""), func(): var why: String = farm.protect(); if why: ok(why) else: ok("", "build"), "main" if not sick else "soft", 13))
			h.add_child(button(T("Open Care"), open_care, "soft", 13))
		elif c.ask:
			_alert.add_theme_stylebox_override("panel", sb(Color("f3e4c8"), 14, 14, 11)); put.call(T("%s is at your gate") % c.ask.who, INK); v.add_child(text("\"%s\"" % c.ask.line, 14, INK, false, true))
			if not farm.has_guard("hedge"): h.add_child(button(T("Plant a hedge, %s") % cash(D.GUARD.hedge.cost), _answer.bind("hedge"), "main", 13))
			h.add_child(button(T("Give a ham, %s") % cash(farm.ham_cost()), _answer.bind("ham"), "main" if farm.has_guard("hedge") else "soft", 13)); h.add_child(button(T("Clean up now"), _answer.bind("clean"), "soft", 13)); h.add_child(button(T("Say no"), _answer.bind("no"), "red", 13))
		else:
			_alert.add_theme_stylebox_override("panel", sb(PAPER, 14, 14, 11)); put.call(T("The inspector is coming"), INK); var m: String = farm.mark_for(farm.care_now().score); v.add_child(text(T("Today you would get %s %s") % [T("an") if m == "A" else T("a"), m], 15, MARK_INK[m], true))
			if list: h.add_child(button(T("Fix %d thing%s, %s") % [list.size(), "" if list.size() == 1 else T("s"), cash(farm.faults_bill())], func(): ok(farm.fix_faults(), "build"), "main", 13))
			h.add_child(button(T("Open Care"), open_care, "soft", 13))
		v.add_child(h); _alert.set_meta("l", l); _alert.reset_size.call_deferred()
	var line: Label = _alert.get_meta("l")
	if g: line.text = T("Found at %s. It could reach your area in %s.") % [g.where, clock(g.t)] if g.stage == "news" else T("%d sick pig%s. Your team is taking them away.") % [sick.size(), "" if sick.size() == 1 else T("s")] if sick else T("It is in your area for another %s.") % clock(g.t) if g.t > 0.0 else T("The vets are checking that it is over.")
	elif c.ask: line.text = T("Waiting for an answer, %s left") % clock(c.ask.left)
	else: line.text = T("Here in %s") % clock(maxf(0.0, c.visit_t))
func _answer(how: String) -> void: if ok(main.farm.answer(how), "chime" if how != "no" else "no"): _alert.set_meta("k", "")
func _visit(rid: int) -> void:
	var r = main.farm.room(rid); if r == null: return
	main.back(); main.focus = Vector3(r.x + r.w / 2.0 + 3.0, 0, r.y + r.h / 2.0); open_room(rid)

# ---------------------------------------------------------------- the Care menu
func badge(m: String, px := 58.0) -> Control:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", sb(MARK_INK[m], 14, 4, 0)); p.custom_minimum_size = Vector2(px, px); p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; var l := text(m if m else T("?"), int(px * 0.62), PAPER, true); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; p.add_child(l); return p
func open_care() -> void:
	_open(T("Care"), func():
		var farm = main.farm; var c: Dictionary = farm.s.care; var top := card(SOFT, 14, 14, 12); var h := row(14); top.add_child(h); h.add_child(badge(c.mark)); var v := col(2); h.add_child(v)
		v.add_child(text(T("Your farm's grade") if c.mark else T("No grade yet"), 18, INK, true)); v.add_child(text(D.MARKS[c.mark].text if c.mark else T("An inspector visits once you have %d pigs. A good grade raises the price of every pig.") % D.VISIT_PIGS, 14, DIM, false, true)); var l := text("", 14, INK, false, true); v.add_child(l); add(top)
		_live.append(func(): l.text = T("The inspector is here now.") if c.visit else T("No visits during an outbreak.") if c.plague else T("Next visit in %s.") % clock(c.visit_t) if farm.herd() >= D.VISIT_PIGS else "")
		head(T("How your pigs live today")); var now := text("", 14, INK, true); add(now); _live.append(func(): var q: Dictionary = farm.care_now(); var m: String = farm.mark_for(q.score); now.text = T("The inspector would give you %s %s") % [T("an") if m == "A" else T("a"), m] if q.n > 0.0 else T("You have no pigs yet"); now.add_theme_color_override("font_color", MARK_INK[m] if q.n > 0.0 else DIM))
		for k in D.PARTS: add(meter(D.PARTS[k].name, func(): return farm.care_now()[k], GREEN, D.PARTS[k].low))
		var list: Array = farm.faults()
		if list:
			head(T("What the inspector would write down"))
			for f in list.slice(0, 5): var r = farm.room(f.room); var o := row(8); var t := col(0); o.add_child(t); t.add_child(text(D.PARTS[f.part].bad, 15, INK, true)); t.add_child(text(T("%s, %d pig%s") % [farm.room_name(r), farm.adults_in(r.id).size(), "" if farm.adults_in(r.id).size() == 1 else T("s")], 13, DIM)); o.add_child(button(farm.fault_word(f), func(): ok(farm.fix_fault(f), "build"), "soft", 13)); add(o)
			if list.size() > 5: say(T("And %d more.") % (list.size() - 5), DIM, 13)
			add(button(T("Fix everything, %s") % cash(farm.faults_bill()), func(): ok(farm.fix_faults(), "build"), "main", 15))
		if farm.growers():
			head(T("Space in every pen and barn") if farm.modern() else T("Space in every growing pen")); var all: Array = farm.growers().map(func(r): return r.stock); var same: String = all[0] if all.all(func(x): return x == all[0]) else ""
			add(choice(D.STOCK_ORDER.map(func(k): return [k, D.STOCK[k].name]), same, func(k): for r in farm.growers(): farm.set_stock(r.id, k); main.sound.play("click"); refresh())); say(D.STOCK[same].text if same else T("Your pens differ. Each pen has its own choice too."), DIM, 13)
		_fever(farm); _village(farm); head(T("Autopilot")); switch(T("Keep swine fever out"), T("Buys the lorry wash, boot baths and fence, and in an outbreak closes the gate and tests pens."), "guard"); switch(T("Look after the grade"), T("Answers the neighbours and fixes what the inspector would notice."), "care"),
	func():
		var farm = main.farm; var c: Dictionary = farm.s.care; return "%s%s%s%s%s%s%s" % [c.mark, c.shut, c.gear.keys(), c.ask.is_empty(), c.plague.get("stage", ""), farm.s.auto, farm.rooms_of("quarantine").size()] + str(farm.faults().slice(0, 6).map(func(f): return [f.room, f.part])) + str(farm.growers().map(func(r): return r.stock)) + str(farm.sick_asf().size()))
func _fever(farm) -> void:
	var c: Dictionary = farm.s.care; head(T("African swine fever")); var n: int = farm.sick_asf().size()
	if c.plague: var a := card(Color("f3d3cb")); var v := col(3); a.add_child(v); v.add_child(text(T("%d sick pig%s on your farm") % [n, "" if n == 1 else T("s")] if n else T("It is close. Your pigs are still clear") if not c.plague.hit else T("No sick pigs right now"), 16, RED if n else INK, true, true)); v.add_child(text(T("Sick pigs cannot be cured or sold. The vets take them and pay %d%% of their price.") % int(D.PLAGUE.pay * 100), 14, INK, false, true)); add(a)
	else: say(T("A real disease with no cure, and harmless to people. An outbreak comes to the area about once a year. These are the ways it gets in."))
	for w in farm.ways():
		var o := row(8); var ic := Icon.new("tick" if w[1] else "dot", 20, GREEN if w[1] else DIM); ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; o.add_child(ic); var t := col(0); o.add_child(t); t.add_child(text(w[0], 15, INK, true, true)); t.add_child(text(w[3], 13, DIM, false, true))
		if w[2] == "shut": o.add_child(button(T("Open the gate") if w[1] else T("Close the gate"), func(): farm.shut_gate(not c.shut); main.sound.play("click"); refresh(), "soft", 13))
		elif w[2] == "shower":
			if not w[1]: o.add_child(button(T("Everybody showers"), func(): ok(farm.set_showers("every"), "chime"), "soft", 13))
		elif not w[1]: o.add_child(button(T("%s, %s") % [D.GUARD[w[2]].name, cash(D.GUARD[w[2]].cost)], func(): ok(farm.buy_guard(w[2]), "build"), "soft", 13))
		o.get_child(-1).size_flags_vertical = Control.SIZE_SHRINK_CENTER; add(o)
	if farm.rooms_of("quarantine").is_empty():
		var o := row(8); var ic := Icon.new("dot", 20, DIM); ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; o.add_child(ic); var t := col(0); o.add_child(t); t.add_child(text(T("Quarantine"), 15, INK, true)); t.add_child(text(D.ROOMS.quarantine.text, 13, DIM, false, true)); var cost: int = farm.build_cost("quarantine", Rect2i(0, 0, 3, 3)); o.add_child(button(T("Build one, %s") % cash(cost), func(): ok(farm.auto_build("quarantine", Vector2i(3, 3)), "build"), "soft", 13)); o.get_child(-1).size_flags_vertical = Control.SIZE_SHRINK_CENTER; add(o)
	else: var o := row(8); o.add_child(Icon.new("tick", 20, GREEN)); o.add_child(text(T("Quarantine: new pigs wait there for 14 days"), 15, INK, true, true)); add(o)
func _village(farm) -> void:
	var c: Dictionary = farm.s.care; head(T("The village")); var t := text("", 14, INK, true, true); add(t)
	_live.append(func(): var w: String = farm.village_word(); t.text = {T("Happy"): T("Happy. They bring runaway pigs back, and your good name grows."), T("Fine"): T("Fine. They have no complaints."), T("Grumbling"): T("Grumbling. Someone may come to the gate."), T("Angry"): T("Angry. Your good name is slipping, and inspectors come sooner.")}[w]; t.add_theme_color_override("font_color", GREEN if w == T("Happy") else INK if w == T("Fine") else RED))
	add(meter(T("Mood"), func(): return c.village / 100.0, PINK, 0.4)); add(meter(T("Clean air"), func(): return 1.0 - farm.smell(), Color("86b3ba"), 0.5)); say(T("Muck, big herds and dysentery make the smell. A biogas plant cuts it too."), DIM, 13)
	var h := row(6); add(h)
	if not farm.has_guard("hedge"): var b := button(T("Plant a hedge, %s") % cash(D.GUARD.hedge.cost), func(): ok(farm.buy_guard("hedge"), "build"), "soft", 13); b.tooltip_text = lines(D.GUARD.hedge.text); h.add_child(b)
	h.add_child(button(T("Give a ham, %s") % cash(farm.ham_cost()), func(): ok(farm.answer("ham"), "chime"), "soft", 13))

# ---------------------------------------------------------------- inside a pen's menu
func room_care(r) -> void:
	var farm = main.farm; var here: Array = farm.adults_in(r.id); var sick: int = here.filter(func(p): return p.ill == "asf").size(); var g: Dictionary = farm.fever()
	if g and g.hit and not here.is_empty():
		var c := card(Color("f3d3cb")); var v := col(5); c.add_child(v); v.add_child(text(T("%d with African swine fever") % sick if sick else T("African swine fever is on your farm"), 17, RED, true, true)); v.add_child(text(T("It hides for a few days, so others here may carry it. A test finds about %d in 10 of those.") % int(D.PLAGUE.finds * 10), 14, INK, false, true)); var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 6); h.add_theme_constant_override("v_separation", 6); v.add_child(h)
		h.add_child(button(T("Test this pen, %s") % cash(farm.test_cost(r.id)), func(): ok(farm.test_pen(r.id)), "main", 13))
		if sick: h.add_child(button(T("Clear this pen"), clear_ask.bind(r.id), "red", 13))
		if r.has("tested"): v.add_child(text(T("Last tested %s ago") % clock(farm.s.t - r.tested), 13, DIM))
		add(c)
	if r.kind in D.GROWERS: head(T("Space")); add(choice(D.STOCK_ORDER.map(func(k): return [k, T("%s, %d") % [D.STOCK[k].name, int(farm.base_capacity(r) * D.STOCK[k].places + 0.001)]]), r.stock, func(k): farm.set_stock(r.id, k); main.sound.play("click"); refresh())); say(D.STOCK[r.stock].text, DIM, 13)
func clear_ask(rid: int) -> void:
	var farm = main.farm; var n: int = farm.adults_in(rid).size()
	_dialog(T("Clear this pen?"), [T("All %d pigs go, healthy ones too. It stops the disease here for certain.") % n, T("The vets pay you %s, which is %d%% of what the pigs are worth.") % [cash(farm.clear_pay(rid)), int(D.PLAGUE.clear * 100)], T("You cannot undo this.")], [[T("Keep the pigs"), func(): pass], [T("Clear the pen"), func(): ok(farm.clear_pen(rid)), "red"]])
func quarantine_panel(r) -> void:
	var farm = main.farm; var here: Array = farm.adults_in(r.id); say(D.ROOMS.quarantine.text, INK, 15); add(text(T("%d of %d places taken") % [here.size(), farm.capacity(r)], 15, DIM)); add(meter(T("Clean floor"), func(): return 1.0 - farm.dirt(r), Color("86b3ba"), 0.45)); room_care(r)
	for p in here: var c := card(SOFT, 10, 10, 6); var h := row(8); c.add_child(h); var v := col(0); h.add_child(v); v.add_child(text(p.name, 15, INK, true)); var d := text("", 13, DIM); v.add_child(d); h.add_child(button(T("Look"), open_pig.bind(p.id), "soft", 13)); add(c); _live.append(func(): d.text = D.ILLS[p.ill].name if p.ill else T("Joins the others in %s") % clock(maxf(0.0, p.hold - farm.s.t)))
func plague_over(d: Dictionary) -> void:
	_dialog(T("The outbreak is over"), ([T("African swine fever never reached your pigs. The county pays you %s, and people talk about your farm.") % cash(d.prize)] if d.clean else [T("You lost %d pig%s. The vets paid you %s.") % [d.lost, "" if d.lost == 1 else T("s"), cash(d.paid)]]) + [T("Pork is scarce, so the price is up for the next few minutes."), T("Your gate is open again. The next outbreak is about a year away.")], [[T("Back to work"), func(): pass]])
