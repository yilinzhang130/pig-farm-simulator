extends "res://scripts/feedui.gd"
## The meat factory's menus: getting the licence, what holds it up, what the meat becomes, your brand, and the halls.
const PALE_BLUE := Color("dfe8ec")
const LEAF := Color("e2ebe0")
var _ptab := "now"
var _ppin
static var JOB_WORD := {"crew": "Needs people", "power": "No power", "hall": "Too small"}

func refresh() -> void:
	super(); var f: Dictionary = main.farm.s.plant; var a: Dictionary = main.farm.plant_advice() if f.open else {}
	_hud.dot_factory.visible = (f.open and (f.shut > 0.0 or a.act in ["crew", "power"] or (a.act == "hall" and not main.farm.s.auto.plant))) or (not f.own and main.farm.why_not_plot() == "" and not main.farm.s.tips.has("plant_seen"))
func _there() -> bool: return main.focus.x > D.PLOT.position.x - 2.0
func _go(there: bool) -> void: main.focus = Vector3(53.5, 0, 11.5) if there else Vector3(13, 0, 12); main.far = 38.0 if there else 32.0; main.sound.play("click")
func _signed(v: float) -> String: return ("+" if v >= 0.0 else "-") + cash(absf(v))

# ---------------------------------------------------------------- the Factory menu
func open_plant() -> void:
	main.farm.s.tips.plant_seen = true
	_open(T("Meat factory"), func():
		var farm = main.farm; var f: Dictionary = farm.s.plant; var go := button("", func(): _go(not _there()); refresh(), "soft", 14); add(go); _live.append(func(): go.text = T("Back to the farm") if _there() else T("Go to the factory") if f.own else T("Show me the land"))
		if not f.open: _opening(farm, f); return
		var tabs := row(6); add(tabs)
		for t in [["now", T("Today")], ["goods", T("Products")], ["halls", T("Halls")]]: var b := button(t[1], func(): _ptab = t[0]; main.sound.play("click"); _redraw(), "on" if _ptab == t[0] else "soft", 14); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tabs.add_child(b)
		_tab_body(farm, f),
	func(): return _plant_key())
func _tab_body(farm, f: Dictionary) -> void:
	match _ptab:
		"goods": _products(farm, f); _brand(farm, f)
		"halls":
			for k in D.HALL_ORDER: _hall_card(farm, k)
		_: _today(farm, f)
func _plant_key() -> String:
	if typing(): return _last
	var farm = main.farm; var f: Dictionary = farm.s.plant; var a: Dictionary = farm.plant_advice() if f.open and _ptab == "now" else {"text": "", "fix": ""}
	return "%s %s %s %s %s" % [_ptab, f.own, f.open, f.check > 0.0, f.shut > 0.0] + "%s %s %s %s %s %s %s %s %s" % [f.halls, f.route, f.use, f.rule, f.ask, f.ads, f.label, f.toll, f.pace] + "%s %s %s" % [a.fix if a.text else "", farm.s.auto.plant, farm.plot_open()] + ("" if f.open else str(f.crew))
## Before it opens: what is still missing, one click each, or everything at once.
func _opening(farm, f: Dictionary) -> void:
	say(T("Sell meat instead of live pigs. A pig brings more as fresh cuts, and more again as your own sausage, bacon and aged ham."), INK, 15)
	if not farm.plot_open(): var c := card(WARM); var v := col(4); c.add_child(v); v.add_child(text(T("Not yet"), 17, INK, true)); v.add_child(text(farm.why_not_plot() + T(". Then the land down the road is yours to buy."), 14, INK, false, true)); v.add_child(button(T("Show the permits"), func(): call("open_grow", "permits"), "green", 14)); add(c); return
	if f.check > 0.0: var c := card(PALE_BLUE); var v := col(4); c.add_child(v); v.add_child(text(T("The inspector is walking through"), 17, INK, true, true)); var l := text("", 14, INK); v.add_child(l); _live.append(func(): l.text = T("The licence is ready in %s") % clock(maxf(0.0, f.check))); add(c); return
	var c := card(LEAF); var v := col(6); c.add_child(v); v.add_child(text(T("Open it in one go"), 18, INK, true)); v.add_child(text(T("Land, four buildings, a crew of %d and the licence.") % farm.start_crew(), 14, DIM, false, true))
	var all := button("", func(): if ok(farm.start_plant(), "build"): _go(true), "green", 16); v.add_child(all); _live.append(func(): var n: int = farm.plant_start_cost(); all.text = T("Do it all, %s") % cash(n); all.disabled = farm.s.money < n); add(c)
	head(T("Or one step at a time")); var step := func(done: bool, name_of: String, what: String, cost: int, f_: Callable, can := true) -> void:
		var h := row(8); var ic := Icon.new("tick" if done else "dot", 20, GREEN if done else Color("b9bdbb")); ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; h.add_child(ic); var t := col(0); h.add_child(t); t.add_child(text(name_of, 15, INK, true, true)); if not done: t.add_child(text(what, 13, DIM, false, true))
		if not done: var b := button(cash(cost), f_, "main", 13); b.disabled = not can; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b)
		add(h)
	step.call(f.own, T("The land"), T("Down the road, past the bend."), D.PLOT_COST, func(): ok(farm.buy_plot(), "coin"))
	for k in D.HALL_NEED: step.call(farm.hall(k) > 0, D.HALLS[k].name, D.HALLS[k].text, D.HALLS[k].cost[0], func(): ok(farm.build_hall(k), "build"), f.own)
	var need: int = maxi(1, farm.crew_need()); var short: int = maxi(0, need - f.crew); step.call(farm.plant_left().is_empty() and short == 0, T("The crew"), T("They work only here, for $%d a minute each.") % int(D.CREW_WAGE), short * D.CREW_FEE, func(): ok(farm.set_crew(need), "chime"), farm.plant_left().is_empty())
	step.call(false, T("The licence"), T("An inspector walks through first. In China nobody may slaughter pigs for sale without one."), D.LICENCE, func(): ok(farm.ask_licence(), "chime"), farm.why_not_licence() == "" or farm.why_not_licence() == T("Not enough money"))
	switch(T("Let autopilot open it"), T("Once there is money to spare."), "plant"); say(T("The kill itself stays behind a closed door. You will not see it."), DIM, 13)
func _today(farm, f: Dictionary) -> void:
	var a: Dictionary = farm.plant_advice(); var bad: bool = f.shut > 0.0 or a.fix != ""; var c := card(Color("f3d3cb") if f.shut > 0.0 else WARM if bad else LEAF); var v := col(5); c.add_child(v); var l := text("", 16, RED if f.shut > 0.0 else INK, true, true); v.add_child(l)
	_live.append(func(): l.text = T("Swine fever: closed for another %s") % clock(f.shut) if f.shut > 0.0 else farm.plant_advice().text)
	if f.shut > 0.0: v.add_child(text(T("A pig in the resting pens had it. The law clears the pens and stops the line for at least 48 hours, while everything is disinfected."), 14, INK, false, true))
	elif a.fix: var b := button(T("%s, %s") % [a.fix, cash(a.cost)] if a.cost else a.fix, func(): ok(farm.fix_plant(), "build"), "main", 14); v.add_child(b)
	add(c)
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); g.size_flags_horizontal = Control.SIZE_EXPAND_FILL; add(g)
	for q in [[T("Pigs a minute"), func(): return T("Closed") if f.shut > 0.0 else T("%d of %d") % [roundi(f.flow.get("pigs", 0.0)), roundi(farm.line_rate())]], [T("Meat in store"), func(): return T("%s kg") % cash(farm.stored()).trim_prefix("$")], [T("Earned last minute"), func(): return cash(f.flow.get("in", 0.0))], [T("Spent last minute"), func(): return cash(f.flow.get("out", 0.0))]]:
		var k := card(SOFT, 12, 12, 9); var t := col(0); k.add_child(t); var n := text("", 22, INK, true); t.add_child(n); t.add_child(text(q[0], 13, DIM)); g.add_child(k); _live.append(func(): n.text = q[1].call())
	head(T("One pig of 112 kg")); var m := text("", 15, INK, true, true); add(m)
	_live.append(func():
		var k: float = (0.9 + 0.2 * farm.s.rep / 100.0) * farm._mark_rate(); var live: float = 112.0 * farm.s.market.price * k; var meat: float = farm.meat_value(112.0, k); m.text = T("%s alive, or about %s through your factory") % [cash(live), cash(meat)]; m.add_theme_color_override("font_color", GREEN if meat > live else Color("8a5520")))
	say(T("Before wages and power. The more you sell of one thing, the less the last kilo brings."), DIM, 13); _route(farm, f)
	head(T("Speed")); add(choice(D.PACE_ORDER.map(func(k): return [k, D.PACE[k].name]), f.pace, func(k): f.pace = k; main.sound.play("click"); refresh())); say(D.PACE[f.pace].text, DIM, 13)
	head(T("Crew")); var h := row(8); add(h); var n := text("", 15, INK, false, true); n.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(n); _live.append(func(): var need: int = farm.crew_need(); n.text = T("%d people, and %d needed. They cost %s a minute") % [f.crew, need, cash(f.crew * D.CREW_WAGE * D.PAY[farm.s.pay].wage)])
	for d in [-1, 1]: var b := button("-" if d < 0 else "+", func(): ok(farm.set_crew(f.crew + d), "click"), "soft", 17); b.custom_minimum_size.x = 40; b.tooltip_text = T("One less") if d < 0 else T("One more, %s") % cash(D.CREW_FEE); h.add_child(b)
	head(T("Other farms")); _toll(farm, f); head(T("So far")); var r := text("", 14, INK, false, true); add(r)
	_live.append(func(): r.text = T("%d of your pigs, and %d for other farms. Yours were worth %s alive. Their meat has brought %s, and %d hams still hang.") % [f.n.own, f.n.toll, cash(f.n.live), cash(f.n.meat + f.n.brand), farm.hams()])
	head(T("Autopilot")); switch(T("Run the meat factory"), T("Sends the pigs, hires the crew, picks the products and enlarges what is too small."), "plant")
func _route(farm, f: Dictionary) -> void:
	head(T("Where ready pigs go")); add(choice([["market", T("The market")], ["plant", T("Your factory")], ["best", T("Whichever pays more")]], f.route, func(k): f.route = k; main.sound.play("click"); refresh())); say(T("Contract pigs always go to the buyer who signed for them."), DIM, 13)
func _toll(farm, f: Dictionary) -> void:
	var h := row(8); var t := col(0); h.add_child(t); t.add_child(text(T("Take in their pigs"), 15, INK, true, true)); t.add_child(text(T("%s for each pig, and they keep the meat. Their pigs can bring in swine fever, though every load is tested.") % cash(D.TOLL.fee), 13, DIM, false, true))
	var b := button(T("On") if f.toll else T("Off"), func(): farm.toggle_toll(not f.toll); main.sound.play("click"); refresh(), "green" if f.toll else "soft", 13); b.custom_minimum_size.x = 56; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b); add(h)

# ---------------------------------------------------------------- what the meat becomes, and who buys it
static var PART_NAME := {"leg": "Legs", "belly": "Belly", "shoulder": "Shoulder and trimmings"}
func _products(farm, f: Dictionary) -> void:
	if farm.hall("cut") == 0: var c := card(WARM); var v := col(5); c.add_child(v); v.add_child(text(T("You sell whole carcasses"), 17, INK, true)); v.add_child(text(D.HALLS.cut.text, 14, INK, false, true)); v.add_child(_build_button(farm, "cut")); add(c); return
	head(T("What the meat becomes"))
	for p in PART_NAME: _use(farm, f, p)
	var why: String = farm.why_no_shops(); if why: say(why, Color("8a5520"), 14)
	if farm.hams() or farm.hall("ham"): _ham_part(farm, f)
	head(T("In the store"))
	for k in D.CUT_ORDER + D.GOOD_ORDER:
		var h := row(8); var a := text((D.CUTS[k] if D.CUTS.has(k) else D.GOODS[k]).name, 14, INK, false, true); a.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(a); var kg := text("", 14, DIM); h.add_child(kg); var pr := text("", 14, INK, true); pr.custom_minimum_size.x = 84; pr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(pr); add(h)
		_live.append(func(): kg.text = T("%d kg") % roundi(f.stock[k].kg); pr.text = "$%.2f/kg" % (farm.cut_price(k) if D.CUTS.has(k) else farm.ham_price(240.0, 0.0) if k == "ham" else farm.good_price(k)))
func _use(farm, f: Dictionary, p: String) -> void:
	var good: String = D.USE[p][1]; var hall: String = "ham" if good == "ham" else "kitchen"; var c := card(); var v := col(5); c.add_child(v); v.add_child(text(PART_NAME[p], 16, INK, true))
	if farm.hall(hall): v.add_child(choice([["fresh", T("Sell fresh")], [good, T("Make %s") % farm.low(D.GOODS[good].name)]], f.use[p], func(k): f.use[p] = k; main.sound.play("click"); refresh()))
	else: v.add_child(text(T("Sold fresh. %s") % D.GOODS[good].text, 13, DIM, false, true)); v.add_child(_build_button(farm, hall))
	var l := text("", 13, DIM, false, true); v.add_child(l); add(c)
	_live.append(func(): var own: float = D.GOODS[good].keep * (farm.ham_price(240.0, 0.0) if good == "ham" else farm.good_price(good)) - D.GOODS[good].cost; l.text = T("1 kg brings $%.2f fresh, or $%.2f as %s after it has dried.") % [farm.cut_price(p) * D.MEAT.shop if farm.hall("cold") else farm.cut_price(p), own, farm.low(D.GOODS[good].name)])
func _ham_part(farm, f: Dictionary) -> void:
	head(T("Aged ham")); var c := card(Color("eee3d6")); var v := col(5); c.add_child(v); var a := text("", 16, INK, true, true); v.add_child(a); var b := text("", 14, DIM, false, true); v.add_child(b); add(c)
	_live.append(func():
		var n: int = farm.hams(); if n == 0: a.text = T("No hams yet"); b.text = T("Set legs to ham, and the first ones are ready after 8 months. That is 20 minutes."); return
		var now: float = f.hams.reduce(func(x, h): return x + (farm.ham_value(h) if farm.ham_days(h) >= 240.0 else 0.0), 0.0); var later: float = f.hams.reduce(func(x, h): return x + farm.ham_value(h, 1080.0), 0.0); var old: float = f.hams.reduce(func(x, h): return maxf(x, farm.ham_days(h)), 0.0)
		a.text = T("%s, worth %s at 3 years") % [_count(n, "ham"), cash(later)]; b.text = T("The oldest has hung for %d months. %s Hams go on ageing while you are away.") % [int(old / 30.0), T("The ripe ones are worth %s today.") % cash(now) if now > 0.0 else T("None is ripe yet.")])
	v.add_child(text(T("Sell them"), 14, INK, true)); v.add_child(choice(D.HAM_RULES.keys().map(func(k): return [k, D.HAM_RULES[k][1]]) + [["wait", T("Keep all")]], f.rule, func(k): f.rule = k; main.sound.play("click"); refresh())); v.add_child(text(T("A year is 30 minutes. Jinhua legs bring %d%% more.") % roundi(D.HAM_JINHUA * 100.0), 13, DIM, false, true))
func _brand(farm, f: Dictionary) -> void:
	if farm.hall("cut") == 0: return
	head(T("Your brand")); var e := LineEdit.new(); e.text = farm.brand(); e.max_length = 22; e.add_theme_font_size_override("font_size", 18); e.add_theme_color_override("font_color", INK); e.add_theme_color_override("caret_color", INK)
	for st in ["normal", "focus"]: var o := sb(Color("ffffff"), 10, 12, 8); o.set_border_width_all(2); o.border_color = Color("cfd2ce") if st == "normal" else YEL; e.add_theme_stylebox_override(st, o)
	var set_ := func(t: String) -> void: if t.strip_edges() and t != farm.brand(): farm.name_brand(t); main.sound.play("chime", -6.0); note(T("Your brand is called %s now") % farm.brand())
	e.text_submitted.connect(func(t): set_.call(t); e.release_focus()); e.focus_exited.connect(func(): set_.call(e.text)); add(e); say(T("Click the name to change it, then press Return."), DIM, 13)
	var h := row(8); add(h)
	for i in D.LABELS.size():
		var b := button("", func(): f.label = i; main.sound.play("click"); main.fresh_lorries(); refresh(), "soft"); b.custom_minimum_size = Vector2(46, 34)
		for st in ["normal", "hover", "pressed"]: var o := sb(Color(D.LABELS[i]), 9, 0, 0); o.set_border_width_all(4 if i == f.label else 0); o.border_color = INK; b.add_theme_stylebox_override(st, o)
		b.tooltip_text = T("The colour of your label, your boxes and your lorries"); h.add_child(b)
	add(meter(T("Known by"), func(): return f.fame / 100.0, Color(D.LABELS[f.label]), 0.0)); say(T("The better people know it, the more sausage, bacon and ham they buy. It grows with every kilo you sell."), DIM, 13)
	add(text(T("Your prices"), 15, INK, true)); add(choice(D.ASK.keys().map(func(k): return [k, D.ASK[k][2]]), f.ask, func(k): f.ask = k; main.sound.play("click"); refresh()))
	var w := text("", 13, DIM, false, true); add(w); _live.append(func(): w.text = T("In a minute, people would buy %d kg of sausage at $%.2f and %d kg of bacon at $%.2f.") % [roundi(farm.good_wants("sausage")), farm.good_price("sausage"), roundi(farm.good_wants("bacon")), farm.good_price("bacon")])
	add(text(T("Advertising"), 15, INK, true)); add(choice(D.ADS.keys().map(func(k): return [k, D.ADS[k].name]), f.ads, func(k): f.ads = k; main.sound.play("click"); refresh())); say(D.ADS[f.ads].text, DIM, 13)

# ---------------------------------------------------------------- the halls
func _build_button(farm, k: String) -> Button:
	var b := button("", func(): ok(farm.build_hall(k), "build"), "main", 14); b.disabled = farm.why_not_hall(k) not in ["", T("Not enough money")]; b.text = T("%s, %s") % [T("Build it") if farm.hall(k) == 0 else T("Enlarge"), cash(farm.hall_cost(k))]; return b
## What a hall is doing right now, and how full it is (0 to 1, or -1).
func _hall_now(farm, k: String) -> Array:
	var f: Dictionary = farm.s.plant; if farm.hall(k) == 0: return [T("Not built yet"), -1.0]
	match k:
		"pens": return [T("%d of %d pigs. %d have rested enough") % [f.pens.size(), farm.hall_size(k), farm.rested()], f.pens.size() / float(farm.hall_size(k))]
		"kill": return [T("%d pigs in the last minute, and room for %d") % [roundi(f.flow.get("pigs", 0.0)), maxi(roundi(farm.line_rate()), roundi(f.flow.get("pigs", 0.0)))], f.flow.get("pigs", 0.0) / maxf(1.0, farm.line_rate())]
		"chill": return [T("%d of %d carcasses") % [f.chill.size(), farm.hall_size(k)], f.chill.size() / float(farm.hall_size(k))]
		"lab": return [T("Every load is tested. The line has stopped %s for swine fever") % (T("once") if f.shuts == 1 else T("%d times") % f.shuts) if f.shuts else T("Every load is tested. All clear so far"), -1.0]
		"cut": return [T("%d pigs in the last minute, and room for %d") % [roundi(f.flow.get("cut", 0.0)), roundi(farm.cut_rate())], f.flow.get("cut", 0.0) / maxf(1.0, farm.cut_rate())]
		"cold": return [T("%s of %s kg") % [cash(farm.stored()).trim_prefix("$"), cash(farm.hall_size(k)).trim_prefix("$")], farm.stored() / farm.hall_size(k)]
		"kitchen": var on: float = f.drying.reduce(func(n, b): return n + b.kg, 0.0); return [T("%d kg waiting, and %d kg drying") % [roundi(f.raw.sausage.kg + f.raw.bacon.kg), roundi(on)], -1.0]
		"ham": return [T("%d of %d hams") % [farm.hams(), farm.hall_size(k)], farm.hams() / float(farm.hall_size(k))]
	return ["", -1.0]
func _hall_card(farm, k: String, alone := false) -> void:
	var lv: int = farm.hall(k); var c := card(); var v := col(4); c.add_child(v); var top := row(8); v.add_child(top); var nm := text(D.HALLS[k].name, 17, INK, true, true); nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(nm)
	if lv: top.add_child(text(T("Size %d of %d") % [lv, farm.hall_max(k)] if farm.hall_max(k) > 1 else T("Done"), 13, DIM))
	var l := text("", 14, INK, false, true); v.add_child(l); var g := Graph.new(GREEN, 8.0); if lv: v.add_child(g)
	_live.append(func(): var q: Array = _hall_now(farm, k); l.text = q[0]; g.visible = q[1] >= 0.0; g.put(clampf(q[1], 0.0, 1.0)))
	if lv == 0 or alone: v.add_child(text(D.HALLS[k].text, 13, DIM, false, true))
	if lv < farm.hall_max(k): var why: String = farm.why_not_hall(k); v.add_child(_build_button(farm, k)); v.add_child(text(why if why and why != T("Not enough money") else (T("Then it ") if lv else T("It ")) + D.HALLS[k].unit % D.HALLS[k].size[lv] if D.HALLS[k].unit.begins_with("holds") or D.HALLS[k].unit.begins_with("keeps") or D.HALLS[k].unit.begins_with("ages") else (T("Then it does ") if lv else T("It does ")) + D.HALLS[k].unit % D.HALLS[k].size[lv] if D.HALLS[k].unit.contains("%d") else T("It %s") % D.HALLS[k].unit, 13, DIM, false, true))
	add(c)
## The menu of one hall: what it does now, and the choices that belong to it.
func open_hall(k: String) -> void:
	var farm = main.farm; if k == "" or not farm.s.plant.own: open_plant(); return
	_open(D.HALLS[k].name, func():
		var f: Dictionary = farm.s.plant; _hall_card(farm, k, true)
		if f.open: _hall_choices(farm, f, k)
		add(button(T("The whole factory"), open_plant, "soft", 14)),
	func(): return "%s %s %s" % [k, farm.s.auto.plant, farm.s.money >= farm.hall_cost(k)] + _plant_key())

func _hall_choices(farm, f: Dictionary, k: String) -> void:
	match k:
		"pens": _route(farm, f); head(T("Other farms")); _toll(farm, f)
		"kill":
			head(T("Speed")); add(choice(D.PACE_ORDER.map(func(q): return [q, D.PACE[q].name]), f.pace, func(q): f.pace = q; main.sound.play("click"); refresh())); say(D.PACE[f.pace].text, DIM, 13)
			if f.n.pigs: say(T("%d of %d carcasses so far were pale and soft.") % [f.n.pale, f.n.pigs], INK, 14)
		"cut", "kitchen":
			if farm.hall("cut"):
				head(T("What the meat becomes"))
				for p in PART_NAME: if k == "cut" or D.USE[p][1] != "ham": _use(farm, f, p)
		"ham":
			if farm.hall("ham"): _use(farm, f, "leg"); _ham_part(farm, f)
		"cold": _products(farm, f)

# ---------------------------------------------------------------- signs, selling, autopilot, news
func _draw_signs() -> void:
	super(); var farm = main.farm; var f: Dictionary = farm.s.plant; var word := ""; var where := Vector3.ZERO; var bad := true; var a := {"act": "", "hall": ""}
	if not f.own and farm.why_not_plot() in ["", T("Not enough money")]: word = T("Land for sale"); bad = false; where = Vector3(D.PLOT.get_center().x - 2.0, 2.0, D.PLOT.end.y - 0.9)
	elif f.check > 0.0: word = T("Inspector: %s") % clock(f.check); bad = false; where = Vector3(50.5, 1.4, 9.8)
	if f.open:
		a = farm.plant_advice()
		if f.shut > 0.0: word = T("Closed: %s") % clock(f.shut)
		elif JOB_WORD.has(a.act) and not (a.act == "hall" and (farm.s.auto.plant or farm.hall(a.arg) == 0)): word = JOB_WORD[a.act]
		if word and a.hall: var r: Rect2 = D.HALLS[a.hall].at; where = Vector3(r.get_center().x + (1.5 if a.hall == "kill" else 0.0), 1.2, r.get_center().y)
	if word == "": if _ppin: _ppin.queue_free(); _ppin = null
	if word == "": return
	var look := "%s%s" % [bad, a.act]; if _ppin and _ppin.get_meta("look") != look: _ppin.queue_free(); _ppin = null
	if _ppin == null: _ppin = Sign.new("factory", word, Color("e3ae45") if bad else Color("c9d2d8"), bold); _ppin.set_meta("look", look); _ppin.tooltip_text = lines(T("Click to see what the factory needs.") if bad else T("Click to see what a meat factory would bring you.")); _signs.add_child(_ppin); _ppin.tapped = func(): main.sound.play("click"); open_plant()
	_ppin.say(word); var k: float = clampf(1.25 - main._far / 110.0, 0.78, 1.05); _ppin.visible = not main.cam.is_position_behind(where); _ppin.scale = Vector2(k, k); _ppin.position = main.cam.unproject_position(where) - Vector2(_ppin.size.x / 2.0, 42) * k
func _market() -> void:
	if main.farm.s.plant.open: _route(main.farm, main.farm.s.plant)
	super()
func _sell_all(list: Array) -> void:
	super(list); var farm = main.farm; if not farm.s.plant.open: return
	var b := button("", func(): ok(farm.send(list.map(func(p): return p.id)), "lorry"), "soft", 15); add(b); var t := text("", 13, Color("8a5520"), false, true); add(t)
	_live.append(func():
		var why: String = farm.why_not_send(); var good: Array = list.filter(func(p): return p.kind == "pig" and p.ill == "" and p.case != "prolapse"); good.sort_custom(func(x, y): return farm.weight(x) > farm.weight(y)); good = good.slice(0, maxi(0, farm.plant_space())); b.disabled = why != "" or good.is_empty(); t.visible = why != ""; t.text = why
		b.text = T("Send %d to your factory, about %s") % [good.size(), cash(good.reduce(func(n, p): return n + farm.pig_through(p), 0.0))] if good else T("Send them to your factory"))
func open_sell() -> void: super(); _more(func(): pass, func(): return "%s%s" % [main.farm.s.plant.route, main.farm.s.plant.open])
func open_auto() -> void:
	super(); _more(func(): head(T("Meat factory")); switch(T("Run the meat factory"), T("Opens it when there is money to spare, sends pigs, hires the crew, picks the products and enlarges what is too small."), "plant"), func(): return "")
func whats_new_plant() -> void:
	_dialog(T("What is new on your farm"), [T("You can open your own meat factory. The land is down the road, to the right of your farm."), T("Pigs rest first, and the lab tests every load for swine fever. The kill itself stays behind a closed door."), T("Then you sell meat instead of pigs: whole carcasses, fresh cuts, or your own sausage and bacon."), T("Hams hang for 8 months to 3 years, and gain value even while you are away."), T("Give your brand a name and a colour, set the prices, and advertise. It is all in the new Factory menu, and autopilot can run it."), T("And once your farm is big enough, you can found a pig company, with six-storey buildings, sites in eight regions and thousands of people. The new Company menu says when.")], [[T("Open Factory"), open_plant], [T("Open Company"), Callable(self, "open_company"), "soft"], [T("Back to work"), func(): pass, "soft"]])
