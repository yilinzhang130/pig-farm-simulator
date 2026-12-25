extends "res://scripts/hud.gd"
## The side panel with its menus, and the full-screen messages.

# ---------------------------------------------------------------- pieces used by several menus
## An on and off switch with a sentence that says what it does.
func switch(title_text: String, what: String, key: String) -> void:
	var farm = main.farm; var h := row(10); var v := col(0); h.add_child(v); v.add_child(text(title_text, 16, INK, true, true)); v.add_child(text(what, 13, DIM, false, true))
	var on: bool = farm.s.auto[key]; var why: String = farm.why_not_auto(key, true)
	var b := button(T("On") if on else T("Off"), func(): ok(farm.set_auto(key, not on)), "green" if on else "soft", 14); b.custom_minimum_size.x = 62; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b); add(h)
	if why and not on: v.add_child(text(why, 13, Color("8a5520"), false, true))
## A row of options with the chosen one lit up.
func choice(options: Array, now, pick: Callable) -> Control:
	var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 6); h.add_theme_constant_override("v_separation", 6); h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for o in options: h.add_child(button(o[1], func(): pick.call(o[0]), "on" if str(o[0]) == str(now) else "soft", 13))
	return h
## Breeds are grouped by where they come from. The tab you last opened stays open.
var _land := ""
func lands(again: Callable, own := "") -> Control:
	if _land == "": _land = D.BREEDS[own].from if D.BREEDS.has(own) else "china"
	return choice(D.LANDS, _land, func(k): _land = k; main.sound.play("click"); again.call())
func breeds_here(but := "") -> Array: return D.BREED_ORDER.filter(func(b): return D.BREEDS[b].from == _land and b != but)
## A choice out of many breeds: tabs first, then the breeds from that part of the world.
func breed_choice(allowed: Array, now: String, pick: Callable, again: Callable) -> Control:
	var v := col(6); var l := text(T("Now: %s") % (main.farm.co_breed(now).name if now in allowed else T("not a fixed breed")), 14, INK, true); v.add_child(l); v.add_child(lands(again, now if D.BREEDS.has(now) else ""))
	v.add_child(choice(allowed.filter(func(b): return b == "cross" or D.BREEDS[b].from == _land).map(func(b): return [b, main.farm.co_breed(b).name]), now, pick)); return v
## Where a breed comes from, and how heavy it is sold when it is a small one.
func breed_line(b: String, mine := "") -> Control:
	var q = D.BREEDS[b]; var t: String = T("Your plan's breed") if b == mine else T("Local breed") if q.local else T("Imported")
	return text(t + T(". ") + q.home + ((T(". ") + T("Small: sold at about %d kg") % roundi(112.0 * q.size)) if q.has("size") else ""), 13, Color("75551c") if b == mine else GREEN if q.local else DIM, false, true)
func auto_choice(title_text: String, what: String, key: String, options: Array) -> void:
	var v := col(4); v.add_child(text(title_text, 16, INK, true)); v.add_child(text(what, 13, DIM, false, true)); v.add_child(choice(options, main.farm.s.auto[key], func(x): ok(main.farm.set_auto(key, x)))); add(v)
func head(t: String) -> void: add(text(t, 18, INK, true))
func say(t: String, c := DIM, size := 14) -> void: add(text(t, size, c, false, true))
func locked(tech: String) -> Button: return button(T("Needs research"), open_tech, "soft", 13)

# ---------------------------------------------------------------- the farm plan
func open_plan() -> void:
	_open(T("Farm plan"), func():
		var farm = main.farm; var b: String = farm.main_breed(); var q = D.PLANS[b]; var c := card(); var v := col(6); c.add_child(v); var h := row(10); v.add_child(h); h.add_child(face(b, 104)); var t := col(1); h.add_child(t); if farm.s.mode == "modern": c.queue_free(); c = call("plan_card", farm)
		t.add_child(text(q.name, 18, INK, true, true)); t.add_child(text(T("Best for %s pigs") % D.BREEDS[b].name, 13, DIM)); v.add_child(text(q.idea, 14, INK, false, true))
		for l in [[T("Father"), D.BREEDS[q.father].name], [T("Special"), D.BREEDS[b].perk], [T("Selling"), q.sell]]: var o := row(8); var n := text(l[0], 13, DIM); n.custom_minimum_size.x = 56; n.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; o.add_child(n); o.add_child(text(l[1], 13, INK, false, true)); v.add_child(o)
		add(c); switch(T("Build this plan for me"), T("Autopilot does the next step as soon as you can afford it."), "plan")
		var list: Array = farm.plan_steps(); var first := true
		for i in list.size():
			var p = list[i]; var o := row(8); var ic := Icon.new("tick" if p.done else "dot", 20, GREEN if p.done else DIM); ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; o.add_child(ic); var w := col(0); o.add_child(w); w.add_child(text(p.text + (T(" (%d of %d)") % [p.have, p.want] if p.want > 1 and not p.done else ""), 15, DIM if p.done else INK, not p.done, true))
			if not p.done: w.add_child(text(p.why, 13, DIM, false, true))
			if not p.done and not (p.kind == "tech" and farm.s.research.get("id", "") == str(p.arg)):
				var bt := button(cash(p.cost), do_plan.bind(i), "main" if first else "soft", 13); bt.tooltip_text = T("Do this step now"); bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER; o.add_child(bt); first = false; _live.append(func(): bt.disabled = farm.s.money < p.cost)
			elif not p.done: o.add_child(text(T("Working on it"), 13, GREEN))
			add(o)
		head(T("Plan for another breed")); add(breed_choice(D.BREED_ORDER, b, func(k): farm.s.plan = k; _next.set_meta("k", ""); refresh(), _redraw)),
	func(): return main.farm.main_breed() + str(main.farm.s.auto.plan) + str(main.farm.plan_steps().map(func(q): return [q.have, q.want])) + main.farm.s.research.get("id", ""))

# ---------------------------------------------------------------- autopilot
func open_auto() -> void:
	_open(T("Autopilot"), func():
		var farm = main.farm; var a: Dictionary = farm.s.auto; var c := card(Color("e2ebe0") if a.all else SOFT); var v := col(6); c.add_child(v)
		v.add_child(text(T("Your farm runs itself") if a.all else T("Want to sit back?"), 18, INK, true)); v.add_child(text(T("Your team does every job, orders supplies, builds the plan, hires, breeds and sells. You can still step in at any time.") if a.all else T("One click, and your team does every job, orders supplies, builds the plan, hires, breeds and sells."), 14, DIM, false, true))
		v.add_child(button(T("Take back control") if a.all else T("Run everything for me"), func(): farm.run_all(not a.all); main.sound.play("chime"); refresh(), "soft" if a.all else "green", 16)); add(c)
		head(T("Daily work")); switch(T("I do chores too"), T("You pick up jobs by yourself, like your helpers."), "me"); switch(T("Order feed"), T("More feed comes before the store runs out."), "feed"); switch(T("Buy medicine"), T("Keeps a few doses in the chest."), "meds"); switch(T("Look after births and operations"), T("Picks the right drug, calls the surgeon when it pays, and reports the man with the powder."), "vet"); switch(T("Move piglets out"), T("Litters go to a growing pen when they are old enough."), "wean") if farm.s.mode != "modern" else switch(T("Move groups on"), T("Each group goes to the next barn when it is old enough and a clean barn is free."), "move")
		if farm.s.mode != "modern" or farm.s.rooms.any(func(r): return r.kind in ["grow", "mother", "boar"]): switch(T("Fix hot and cold pens"), T("Buys fans, showers, stoves and straw when a pen needs them."), "climate")
		head(T("Pigs")); auto_choice(T("Choose fathers"), T("Mothers get a new father as soon as they are ready."), "mate", [["off", T("I choose")], ["best", T("Best for the plan")]]); add(breed_choice(D.BREED_ORDER, a.mate, func(k): ok(farm.set_auto("mate", k)), _redraw))
		auto_choice(T("Vaccinate"), T("New pigs get their vaccine, and it is renewed in time."), "vacc", [["off", T("Off")]] + D.VACCINES.keys().map(func(k): return [k, D.VACCINES[k].name])); switch(T("Fill empty places"), T("Buys young pigs when a pen or a barn has room to spare."), "stock"); if farm.s.tech.has("pilot"): switch(T("Let the AI choose diets"), T("It weighs the pork price against the feed price in every barn."), "diet")
		head(T("Selling")); auto_choice(T("Sell pigs"), T("A manager in an office waits for a good price, but never until pigs get too heavy."), "sell", [["off", T("I sell")], ["ready", T("When ready")], ["good", T("At a good price")]]); switch(T("Send contract pigs"), T("Pigs for a signed contract leave when they are ready."), "deliver"); switch(T("Sign contracts"), T("Signs the ones your farm can fill in time."), "sign")
		head(T("Growing the farm")); switch(T("Build the farm plan"), T("Does the next step when there is enough money."), "plan"); switch(T("Hire helpers"), T("Hires someone when the team cannot keep up."), "hire"),
	func(): return str(main.farm.s.auto) + str(main.farm.rooms_of("office").size()))

# ---------------------------------------------------------------- technology
func open_tech() -> void:
	_open(T("Technology"), func():
		var farm = main.farm; var s = farm.s
		if farm.rooms_of("office").is_empty():
			var c := card(Color("f3ead0")); var v := col(6); c.add_child(v); v.add_child(text(T("You need a farm office first"), 17, INK, true, true)); v.add_child(text(T("It gives your scientists a desk, and lets a manager sell and sign contracts for you."), 14, DIM, false, true))
			var cost: int = farm.build_cost("office", Rect2i(0, 0, 4, 3)); var b := button(T("Build one for me, %s") % cash(cost), func(): if ok(farm.auto_build("office", Vector2i(4, 3)), "build"): note(T("The office is ready"))); v.add_child(b); _live.append(func(): b.disabled = s.money < cost); add(c)
		elif s.research: var c := card(Color("e2ebe0")); var v := col(5); c.add_child(v); v.add_child(text(T("Working on %s") % farm.low(D.TECH[s.research.id].name), 17, INK, true, true)); var g := Graph.new(GREEN, 10.0); v.add_child(g); var l := text("", 13, DIM); v.add_child(l); add(c); _live.append(func(): if s.research: g.put(1.0 - s.research.left / (D.TECH[s.research.id].mins * 60.0)); l.text = T("Done in %s") % clock(s.research.left))
		else: say(T("Choose what to work on next. One at a time."))
		var small: bool = s.mode != "modern" or not farm.rooms_of("grow").is_empty()
		for k in D.TECH_ORDER:
			if k in D.TECH_VILLAGE and not small: continue
			if k in ["works", "forecast", "line"]: head({"works": T("The modern AI farm"), "forecast": T("For every farm"), "line": T("For small pens")}[k])
			var t = D.TECH[k]; var own: bool = s.tech.has(k); var c := card(Color("e2ebe0") if own else SOFT); var v := col(3); c.add_child(v); var h := row(); v.add_child(h); h.add_child(text(t.name, 17, INK, true, true)); v.add_child(text(t.text, 14, DIM, false, true))
			if own: h.add_child(text(T("Yours"), 14, GREEN, true))
			elif s.research.get("id", "") != k:
				var b := button(cash(t.cost), func(): if ok(farm.research(k), "chime"): note(T("%s will be ready in %s") % [t.name, clock(s.research.left)])); h.add_child(b); _live.append(func(): b.disabled = farm.why_not_research(k) != "")
				var miss: Array = farm.missing(k); v.add_child(text(T("Takes %s") % clock(t.mins * 60.0) + (T(". First: ") + T(", ").join(miss.map(func(n): return farm.low(D.TECH[n].name))) if miss else ""), 13, Color("8a5520") if miss else DIM, false, true))
			add(c), func(): return "%s%s%d" % [main.farm.s.tech.keys(), main.farm.s.research.get("id", ""), main.farm.rooms_of("office").size()])

# ---------------------------------------------------------------- money
static var BOOK := {"land": "Land", "rent": "Rent for land", "fields": "Fields", "raising": "Pigs of other companies", "fertiliser": "Fertiliser", "calls": "Phone calls", "insurance": "Insurance", "sales": "Market sales", "contracts": "Contracts", "meat": "Meat", "brand": "Your own brand", "toll": "Other farms' pigs", "factory": "Factory", "ads": "Advertising", "bonuses": "Bonuses", "biogas": "Biogas", "feed": "Feed", "wages": "Wages and training", "pigs": "Pigs and matings", "care": "Medicine and vaccines", "surgery": "Operations", "power": "Power", "showers": "Showers and laundry", "building": "Building and gear", "technology": "Technology", "fines": "Fines", "village": "Gifts to the village", "grants": "Paid by the vets", "cabbages": "Eaten cabbages", "company": "Pig company", "company_build": "Company buildings", "company_wages": "Company wages", "company_bank": "Company loan", "company_shares": "Shareholders", "other": "Other"}
## Three ways out when the money ends before the pigs are ready.
func _tight_card(farm) -> void:
	var c := card(Color("f3d3cb")); var v := col(6); c.add_child(v); add(c); v.add_child(text(T("The money runs out before your first pigs are ready"), 16, RED, true, true))
	var l := text("", 14, INK, false, true); v.add_child(l); _live.append(func(): l.text = T("Cash and feed last about %s. The first pigs are ready in about %s.") % [clock(farm.runway() * 60.0), clock(farm.first_sale() * 60.0)])
	if farm.loan_room() >= 500: var n: int = farm.loan_need(); v.add_child(button(T("Borrow ") + cash(n), func(): ok(farm.borrow(n), "coin"), "main", 14))
	var list: Array = farm.early_pigs(); if list: v.add_child(button(T("Sell the %d heaviest pigs now, %s") % [list.size(), cash(list.reduce(func(q, p): return q + farm.price(p), 0))], func(): ok(farm.sell_for_feed(), "lorry"), "main" if farm.loan_room() < 500 else "soft", 14)); v.add_child(text(T("They bring less than full-grown pigs, but they stop eating."), 13, DIM, false, true))
	if not farm.s.auto.all: v.add_child(button(T("Let autopilot run the farm"), func(): farm.run_all(true); main.sound.play("chime"), "soft", 14))
func open_money() -> void:
	_open(T("Money"), func():
		var farm = main.farm; var s = farm.s; var r: Dictionary = farm.recent(); var top := 1.0; var made := 0.0; var gone := 0.0
		if farm.tight(): _tight_card(farm)
		for k in r["in"]: made += r["in"][k]; top = maxf(top, r["in"][k])
		for k in r.out: gone += r.out[k]; top = maxf(top, r.out[k])
		add(text(T("%s in the last %s") % [(T("Profit ") + cash(made - gone)) if made >= gone else (T("Down ") + cash(gone - made)), T("minute") if r.mins == 1 else T("%d minutes") % r.mins], 20, GREEN if made >= gone else RED, true, true))
		for side in [["in", T("Coming in|money"), GREEN], ["out", T("Going out"), Color("c08457")]]:
			head(side[1]); var keys: Array = r[side[0]].keys(); keys.sort_custom(func(a, b): return r[side[0]][a] > r[side[0]][b])
			if keys.is_empty(): say(T("Nothing yet."))
			for k in keys: var h := row(10); var l := text(BOOK.get(str(k), str(k)), 14); l.custom_minimum_size.x = 156; h.add_child(l); var g := Graph.new(side[2], 9.0); g.put(r[side[0]][k] / top); h.add_child(g); var n := text(cash(r[side[0]][k]), 14); n.custom_minimum_size.x = 62; n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(n); add(h)
		say(T("Building and technology are investments, so a minus here can be a good thing."), DIM, 13)
		if s.books.breeds:
			head(T("Average sale by breed")); var names: Array = s.books.breeds.keys(); names.sort_custom(func(a, b): return s.books.breeds[a].value / s.books.breeds[a].n > s.books.breeds[b].value / s.books.breeds[b].n)
			for k in names.slice(0, 7): var h := row(10); h.add_child(text(k, 14, INK, false, true)); h.add_child(text(T("%s, %d sold") % [cash(s.books.breeds[k].value / s.books.breeds[k].n), s.books.breeds[k].n], 14, DIM)); add(h)
		head(T("Bank"))
		if s.loan > 0: say(T("You owe %s. 15%% of each sale pays it back.") % cash(s.loan))
		var sizes: Array = farm.loan_sizes()
		if s.loan <= 0: say(T("Pay back 10% more than you borrow, from later sales. A bigger farm can borrow more."))
		elif sizes: say(T("The bank would lend you more, up to %s in all.") % cash(farm.loan_max()))
		else: say(T("The bank will lend more once some of this is paid back, or once your pigs are worth more."), DIM, 13)
		if sizes:
			var h := row(6); add(h)
			for n in sizes: var b := button(T("Borrow ") + cash(n), func(): ok(farm.borrow(n), "coin"), "soft", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
		if s.tab > 0: say(T("You also owe the feed mill %s. A quarter of each sale pays it back.") % cash(s.tab)),
	func(): return "%d%d%d%d" % [main.farm.s.loan / 100, main.farm.s.tab / 100, main.farm.s.t / 4.0, main.farm.s.grade])

# ---------------------------------------------------------------- building
func open_build() -> void:
	_open(T("Build"), func():
		var farm = main.farm; var q = D.PLANS[farm.main_breed()]; var tip_card := card(Color("f3ead0")); var tv := col(5); tip_card.add_child(tv); var L = D.LINES[farm.main_breed()]; var new_way: bool = farm.s.mode == "modern"
		tv.add_child(text(T("For %s pigs, one line is a breeding barn, a birth barn with %d places, a nursery and %d finishing barns. The plan builds it step by step.") % [D.BREEDS[farm.main_breed()].name, L.crates, L.get("finish", 2)], 14, INK, false, true) if new_way else text(T("For %s pigs: %d growing pens of %d by %d tiles and %d mother pens.") % [D.BREEDS[farm.main_breed()].name, q.pens, q.size[0], q.size[1], q.mothers], 14, INK, false, true)); tv.add_child(button(T("See the whole plan"), open_plan, "soft", 13)); add(tip_card)
		var kinds: Array = D.ROOM_ORDER if new_way or farm.s.tech.has("works") else D.ROOM_ORDER.slice(4) + D.ROOM_ORDER.slice(0, 4)
		for k in kinds:
			if k in ["breed", "grow"]: head(T("Modern barns") if k == "breed" else T("Small pens and rooms"))
			var r = D.ROOMS[k]; var c := card(); var v := col(4); c.add_child(v); v.add_child(text(r.name, 17, INK, true, true)); v.add_child(text(r.text, 14, DIM, false, true)); add(c); var h := row(6); v.add_child(h)
			if r.has("tech") and not farm.s.tech.has(r.tech): h.add_child(locked(r.tech)); continue
			var barn: Array = {"finish": [8, 6], "nursery": [6, 5], "farrow": L.birth, "breed": farm.breed_size(L.crates)}.get(k, []); var size: Vector2i = Vector2i(q.size[0], q.size[1]) if k == "grow" else Vector2i(barn[0], barn[1]) if barn else r.min; var cost: int = farm.build_cost(k, Rect2i(Vector2i.ZERO, size)); var least: int = r.base + r.tile * r.min.x * r.min.y
			var a := button(T("Build it, %s") % cash(cost), func(): ok(farm.auto_build(k, size), "build"), "main", 13); a.tooltip_text = T("%d by %d tiles, in a good free spot") % [size.x, size.y]; h.add_child(a); _live.append(func(): a.disabled = farm.s.money < cost)
			h.add_child(button(T("Draw it, from %s") % cash(least), func(): main.set_tool("build", k); note(T("Drag on the land to set the size")), "soft", 13))
		head(T("Upgrade what you have")); var any := false
		for r in farm.s.rooms:
			var n: Dictionary = farm.next_level(r)
			if n.is_empty() or (n.tech and not farm.s.tech.has(n.tech)): continue
			any = true; var h := row(8); var v := col(0); h.add_child(v); v.add_child(text(farm.room_name(r) + T(" to ") + n.name.to_lower(), 15, INK, true, true)); v.add_child(text(n.text, 13, DIM, false, true)); h.add_child(_upgrade_button(r)); add(h)
		if not any: say(T("Technology unlocks modern barns, a clinic and more.")); add(button(T("Open technology"), open_tech, "soft", 13))
		head(T("Gear for pens"))
		for k in D.ITEM_ORDER:
			var it = D.ITEMS[k]; var h := row(10); var v := col(0); h.add_child(v); v.add_child(text(it.name, 16, INK, true)); v.add_child(text(it.text, 13, DIM, false, true)); h.add_child(locked(it.tech) if it.has("tech") and not farm.s.tech.has(it.tech) else button("$%d" % it.cost, func(): main.set_tool("item", k), "soft")); add(h)
		add(button(T("Take down a room"), func(): main.set_tool("remove"), "red")), func(): return "%s%s%s" % [main.farm.s.tech.keys(), main.farm.main_breed(), main.farm.s.rooms.map(func(r): return [r.id, r.level])])
func _upgrade_button(r) -> Button:
	var farm = main.farm; var b := button(T("Upgrade, %s") % cash(farm.upgrade_cost(r)), func(): ok(farm.upgrade(r.id), "build"), "main", 13); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; _live.append(func(): b.disabled = farm.why_not_upgrade(r) != ""); return b
func upgrade_card(r) -> void:
	var farm = main.farm; var n: Dictionary = farm.next_level(r); if n.is_empty(): return
	var c := card(Color("f3ead0")); var v := col(4); c.add_child(v); v.add_child(text(T("Next: ") + n.name.to_lower(), 16, INK, true, true)); v.add_child(text(n.text, 14, DIM, false, true)); add(c)
	if n.tech and not farm.s.tech.has(n.tech): v.add_child(text(T("Research %s first.") % farm.low(D.TECH[n.tech].name), 13, Color("8a5520"))); v.add_child(button(T("Open technology"), open_tech, "soft", 13))
	else: v.add_child(_upgrade_button(r))
func open_pigs() -> void:
	_open(T("Buy pigs"), func():
		var tabs := row(6); add(tabs)
		for t in [["young", T("Young")], ["half", T("Half-grown")], ["sow", T("Mothers")], ["boar", T("Fathers")]]: var b := button(t[1], func(): _tab = t[0]; _redraw(), "on" if _tab == t[0] else "soft", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tabs.add_child(b)
		add(text({"young": T("About 25 kg. Ready for market in 9 to 12 minutes."), "half": T("About 55 kg. They cost more but are ready in 5 to 6 minutes."), "sow": T("Arrives expecting, with piglets due in about 2 minutes. Needs an empty mother pen."), "boar": T("His matings are free. Needs an empty father pen.")}[_tab], 14, DIM, false, true))
		var lv: float = main.farm.cycle_level(); add(text(T("Prices follow the pork market. They are %s right now.") % (T("high") if lv > 0.35 else T("low") if lv < -0.35 else T("about normal")), 14, RED if lv > 0.35 else GREEN if lv < -0.35 else DIM, false, true))
		var mine: String = main.farm.main_breed(); var order: Array = [mine] if D.BREEDS.has(mine) else []
		order += breeds_here(mine) if _land else D.BREED_ORDER.filter(func(k): return k != mine and D.BREEDS[k].from == D.BREEDS[mine].from)
		for b in order:
			var q = D.BREEDS[b]; var c := card(); var v := col(6); c.add_child(v); var h := row(10); v.add_child(h); h.add_child(face(b, 104)); var t := col(1); h.add_child(t); t.add_child(text(q.name, 17, INK, true)); t.add_child(breed_line(b, mine)); t.add_child(text(q.note, 13, DIM, false, true)); v.add_child(text(q.perk, 14, Color("75551c"), true, true)); v.add_child(traits(q)); v.add_child(text(T("Comfortable from %d to %d°C") % [D.COMFORT.pig[0] + q.cold, D.COMFORT.pig[1] + q.heat], 13, DIM))
			var base: int = {"young": D.PRICE_YOUNG, "half": D.PRICE_HALF, "sow": D.PRICE_MOTHER, "boar": D.PRICE_FATHER}[_tab]; var cost: int = main.farm.stock_cost(b, base); var bs := row(6); v.add_child(bs)
			if _tab in ["young", "half"]:
				for n in [1, 4, 8]: var bt := button(T("%d for %s") % [n, cash(cost * n)], _buy.bind(b, n), "main", 13); bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bs.add_child(bt)
			else: var bt := button(T("Buy for %s") % cash(cost), _buy.bind(b, 1)); bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bs.add_child(bt)
			add(c)
			if b == mine: head(T("Other breeds")); add(lands(_redraw, mine)),
	func(): return "pigs%d" % int(main.farm.cycle_level() * 6.0))
func _buy(b: String, n: int) -> void:
	var farm = main.farm; var kind: String = {"young": "grow", "half": "grow", "sow": "mother", "boar": "boar"}[_tab]; var pens: Array = farm.rooms_of(kind); pens.sort_custom(func(x, y): return farm.space(x) > farm.space(y))
	if pens.is_empty(): ok(T("Build a %s first") % D.ROOMS[kind].name.to_lower()); return
	var why: String = farm.buy_pigs(b, _tab == "half", n, pens[0].id) if kind == "grow" else farm.buy_adult(_tab, b, pens[0].id)
	if ok(why, "coin"): note(T("The lorry is bringing %s") % (T("%d %s pigs") % [n, D.BREEDS[b].name] if n > 1 else T("a %s pig") % D.BREEDS[b].name))

func open_people() -> void:
	_open(T("People"), func():
		var farm = main.farm; var c0 := card(); var v0 := col(6); c0.add_child(v0); var adv := text("", 15, INK, true, true); v0.add_child(adv); _live.append(func(): var a: Array = farm.team_advice(); adv.text = a[0]; adv.add_theme_color_override("font_color", GREEN if a[1] == "fine" else Color("8a5520")))
		v0.add_child(text(T("Pay"), 14, DIM)); v0.add_child(choice(D.PAY.keys().map(func(k): return [k, D.PAY[k].name]), farm.s.pay, func(k): farm.s.pay = k; main.sound.play("click"); refresh())); v0.add_child(text(D.PAY[farm.s.pay].text, 13, DIM, false, true)); add(c0)
		for w in farm.s.staff:
			var c := card(); var v := col(4); c.add_child(v); var h := row(); v.add_child(h); h.add_child(text(w.name, 17, INK, true, true)); h.add_child(button(T("Manage"), open_person.bind(w.id), "soft", 13)); var d := text("", 14, DIM); v.add_child(d); var g := Graph.new(GREEN, 7.0); v.add_child(g); g.tooltip_text = T("How busy they are"); g.mouse_filter = Control.MOUSE_FILTER_STOP; add(c)
			_live.append(func(): d.text = T("%s. Busy %d%% of the time") % [doing(w), roundi(w.busy * 100)]; g.put(w.busy, RED if w.busy > 0.9 else GREEN))
		head(T("Looking for work"))
		for i in farm.s.applicants.size():
			var a = farm.s.applicants[i]; var c := card(); var v := col(5); c.add_child(v); var h := row(); v.add_child(h); h.add_child(text(a.name, 17, INK, true, true)); h.add_child(text(T("$%d a minute") % a.wage, 14, DIM)); v.add_child(skills(a)); v.add_child(text(T("%s. %s.") % [D.QUIRKS[a.quirk].name, D.QUIRKS[a.quirk].text], 14, INK, false, true)); v.add_child(button(T("Hire for %s") % cash(a.wage * 3), func(): ok(farm.hire(i)))); add(c)
		say(T("New people come by every couple of minutes."), DIM, 13), func(): return "%s|%s|%s" % [main.farm.s.staff.map(func(w): return w.id), main.farm.s.applicants.map(func(a): return a.name), main.farm.s.pay])
func skills(a: Dictionary) -> Control:
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 8); g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for t in [["feed", T("Feeding")], ["clean", T("Cleaning")], ["care", T("Pig care")]]: var l := text(t[1], 13, DIM); l.custom_minimum_size.x = 74; g.add_child(l); var m := Graph.new(PINK, 8.0); m.put((a[t[0]] - 0.4) / 1.2); g.add_child(m)
	return g
func doing(w) -> String:
	if w.held: return T("Dangling in the air")
	if main.farm.apart(w): return T("Waiting two days before meeting the pigs")
	if main.farm.in_shower(w): return T("Taking a shower")
	if w.job: return {"feed": T("Bringing feed"), "clean": T("Cleaning"), "treat": T("Curing a pig"), "birth": T("Helping a birth"), "mate": T("Arranging a mating"), "vacc": T("Giving vaccines"), "mend": T("Mending a gate"), "catch": T("Chasing a pig"), "isolate": T("Taking a sick pig away"), "wash": T("Washing a barn"), "round": T("Checking the pigs"), "look": T("Checking an AI alarm"), "stuck": T("Helping a stuck birth"), "jabs": T("Giving injections"), "litter": T("Looking after newborns"), "op": T("Operating")}[w.job.kind]
	if w.rest: return T("Having tea")
	return T("Waiting for you to click a job") if w.you and not main.farm.s.auto.me else T("Nothing to do right now")
func open_person(id: int) -> void:
	var w = main.farm.person(id); if w == null: return
	_open(w.name, func():
		var farm = main.farm; var d := text("", 16, INK, true); add(d); _live.append(func(): d.text = doing(w)); add(skills(w))
		if w.you: switch(T("I do chores too"), T("You pick up jobs by yourself. Click a sign and you do that one first."), "me")
		head(T("Does first")); add(choice(D.ROLES.keys().map(func(k): return [k, D.ROLES[k]]), w.role, func(k): farm.set_role(id, k); main.sound.play("click"); refresh())); say(T("Everyone still helps with other work when there is nothing of their own to do."), DIM, 13)
		var r = farm.room(w.home); say(T("Works first in: %s") % (farm.room_name(r) if r else T("anywhere on the farm"))); say(T("Pick someone up with the mouse and drop them in a pen to have them work there first. Drop them on open ground to work anywhere."), DIM, 13)
		if w.you: return
		add(meter(T("Energy"), func(): return w.energy, YEL)); say(T("%s. %s.") % [D.QUIRKS[w.quirk].name, D.QUIRKS[w.quirk].text], INK, 15); say(T("Paid $%d a minute") % roundi(w.wage * D.PAY[farm.s.pay].wage))
		head(T("Training, $%d each") % D.TRAIN_COST); var h := row(6); add(h)
		for t in [["feed", T("Feeding")], ["clean", T("Cleaning")], ["care", T("Pig care")]]: var b := button(t[1], func(): ok(farm.train(id, t[0]), "chime"), "soft", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.disabled = w[t[0]] >= 1.6; h.add_child(b)
		add(button(T("Let go"), func(): if ok(farm.fire(id)): open_people(), "red")), func(): return "gone" if main.farm.person(id) == null else "%d%s%.1f%.1f%.1f%s%s" % [w.home, w.role, w.feed, w.clean, w.care, main.farm.s.auto.me, main.farm.s.pay])
	sel_person = id
func open_supplies() -> void:
	_open(T("Supplies"), func():
		var farm = main.farm; head(T("Feed")); add(meter(T("In store"), func(): return farm.s.sacks / maxf(1.0, farm.store_max()), YEL, 0.15)); switch(T("Order feed by itself"), T("More comes before the store runs out."), "feed"); var h := row(6); add(h)
		for n in [20, 50, 100]: var b := button(T("%d for %s|sacks") % [n, cash(n * farm.sack_price())], func(): if ok(farm.order_feed(n), "coin"): note(T("Feed is on its way")), "main", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
		say(T("Each growing pig eats about %d sacks before market.") % maxi(2, roundi(5.0 * pow(farm.main_size(), 0.68))), DIM, 13); head(T("Where you buy feed"))
		for k in D.SUPPLIERS: var q = D.SUPPLIERS[k]; var on: bool = farm.s.supplier == k; var c := card(Color("f3ead0") if on else SOFT); var hh := row(8); c.add_child(hh); var v := col(0); hh.add_child(v); v.add_child(text(T("%s, $%d a sack") % [q.name, q.price], 15, INK, true, true)); v.add_child(text(q.text, 13, DIM, false, true)); hh.add_child(text(T("Chosen"), 14, GREEN, true) if on else button(T("Choose"), func(): farm.s.supplier = k; main.sound.play("click"); refresh(), "soft", 13)); add(c)
		head(T("Medicine")); switch(T("Buy medicine by itself"), T("Keeps a few doses in the chest."), "meds"); var h2 := row(6); add(h2)
		for n in [3, 10]: var b := button(T("%d for %s|doses") % [n, cash(n * farm.med_price())], func(): ok(farm.buy_meds(n), "coin"), "main", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h2.add_child(b)
		head(T("Diseases to look out for"))
		for i in D.ILLS: var v := col(0); v.add_child(text(D.ILLS[i].name, 15, INK, true)); v.add_child(text(D.ILLS[i].text, 13, DIM, false, true)); add(v)
		say(T("Which drug your team uses is a choice in Medicine."), DIM, 13); add(button(T("Open Medicine"), Callable(self, "open_vet"), "soft", 13)), func(): return "%s%s%s%s%.1f" % [main.farm.s.vet.cure, main.farm.s.supplier, main.farm.s.auto.feed, main.farm.s.auto.meds, main.farm.sack_price()])
var _shop := "market"
func open_sell() -> void:
	_open(T("Sell pigs"), func():
		var farm = main.farm; var tabs := row(6); add(tabs)
		for t in [["market", T("Market")], ["deals", T("Contracts") + (T(" (%d new)") % farm.s.offers.size() if farm.s.offers else "")]]: var b := button(t[1], func(): _shop = t[0]; _redraw(), "on" if _shop == t[0] else "soft", 14); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tabs.add_child(b)
		if _shop == "deals": _contracts()
		else: _market(), func(): return str(main.farm.s.pigs.filter(func(p): return main.farm.ready(p) and not p.sale).map(func(p): return p.id)) + str(main.farm.s.offers.map(func(o): return o.id)) + str(main.farm.s.deals.map(func(d): return [d.id, d.got, main.farm.deal_pigs(d).size(), main.farm.deal_left(d)])) + str(main.farm.s.tech.has("forecast")) + str(main.farm.s.auto.sell))
func _market() -> void:
	var farm = main.farm; var g := Graph.new(PINK, 84.0); g.usual = D.MARKET.base; add(g); _live.append(func():
		var next := []; if farm.s.tech.has("forecast"): for i in 81: next.append(farm.expected_price(i * 6.0))
		g.plot(farm.s.market.hist, next))
	say(T("The dashed line is the usual price, $%.2f.") % D.MARKET.base + (T(" The faint part is the forecast for the next 8 minutes.") if farm.s.tech.has("forecast") else T(" Research the market forecast to see ahead.")), DIM, 13)
	var c := card(); var v := col(2); c.add_child(v); var a := text("", 16, INK, true, true); var b := text("", 14, DIM, false, true); v.add_child(a); v.add_child(b); add(c)
	_live.append(func():
		var q: Dictionary = farm.sale_advice(); a.text = T("Good time to sell") if q.sell else T("Prices are rising"); a.add_theme_color_override("font_color", GREEN if q.sell else Color("8a5520"))
		b.text = T("Pork is $%.2f a kilo, and waiting is unlikely to bring much more.") % farm.s.market.price if q.sell else T("Pork is $%.2f a kilo. In about %s a pig should bring $%d more. A pig can wait until it weighs %d kg.") % [farm.s.market.price, clock(q.wait), roundi(q.gain * farm.main_size()), roundi(D.HEAVY_KG * farm.main_size())])
	say(T("Festival shoppers have pushed the price up. It drops back soon after the festival ends.") if farm.market_word() == T("Festival rush") else _sentence(D.CYCLE[farm._cycle_stage()][2]), INK)
	auto_choice(T("Sell by itself"), T("A manager in an office can wait for a good price."), "sell", [["off", T("I sell")], ["ready", T("When ready")], ["good", T("At a good price")]])
	var kept: Dictionary = farm.promised(); var list: Array = farm.s.pigs.filter(func(p): return farm.ready(p) and not p.sale and not kept.has(p.id)); list.sort_custom(func(x, y): return farm.weight(x) > farm.weight(y))
	if kept: say(T("%d more are kept back for your contracts.") % kept.size())
	if list.is_empty(): say(T("No pigs are ready. They need to reach %d kg.") % roundi(D.READY_KG * farm.main_size()), INK, 15)
	else: _sell_all(list)
	for p in list: add(pig_row(p, true))
func _contracts() -> void:
	var farm = main.farm; say(T("A contract fixes your price, so a pork crash cannot hurt you. Send the pigs in time and your good name grows."))
	if farm.s.deals: head(T("Signed"))
	for d in farm.s.deals:
		var c := card(Color("e2ebe0")); var v := col(4); c.add_child(v); v.add_child(text(D.BUYERS[d.buyer].name, 17, INK, true, true)); var g := Graph.new(GREEN, 9.0); g.put(float(d.got) / d.want); v.add_child(g); var l := text("", 14, INK, false, true); v.add_child(l); add(c)
		_live.append(func(): l.text = T("%d of %d sent, %s left. $%.2f a kilo%s") % [d.got, d.want, clock(maxf(0.0, d.due - farm.s.day) * D.DAY), d.price, T(". Fine if you miss it: %s") % cash(farm.deal_fine(d)) if D.BUYERS[d.buyer].fine > 0 else ""])
		v.add_child(text(_wants(d), 13, DIM, false, true)); var n: int = farm.deal_pigs(d).size()
		if n: v.add_child(button(T("Send %d now") % n, func(): ok(farm.deliver(d.id)), "main", 14))
		elif farm.deal_left(d) == 0: v.add_child(text(T("The last pigs are on their way."), 14, GREEN))
	head(T("Offers"))
	if farm.s.offers.is_empty(): say(T("No offers right now.") if farm.growers() else T("Buyers come once you have growing pigs."))
	for i in farm.s.offers.size():
		var o = farm.s.offers[i]; var c := card(); var v := col(4); c.add_child(v); v.add_child(text(D.BUYERS[o.buyer].name, 17, INK, true, true)); v.add_child(text(D.BUYERS[o.buyer].text, 13, DIM, false, true)); v.add_child(text(T("%d pigs within %s, at $%.2f a kilo") % [o.want, clock(o.days * D.DAY), o.price], 15, INK, true, true)); v.add_child(text(_wants(o), 13, DIM, false, true))
		var l := text("", 14, INK, true, true); v.add_child(l); _live.append(func(): var n: int = farm.deal_forecast(o); l.text = T("You should have about %d in time") % n; l.add_theme_color_override("font_color", GREEN if n >= o.want else RED))
		if o.has("riv"): var w := text("", 14, RED, true, true); v.add_child(w); _live.append(func(): w.text = T("%s wants it too, and signs in %s") % [farm.rival_name(o.riv), clock(maxf(0.0, o.get("riv_left", 0.0)))])
		v.add_child(button(T("Sign"), func(): ok(farm.sign_deal(i), "chime"), "main", 14)); add(c)
	var t := text("", 13, DIM); add(t); _live.append(func(): t.text = T("New offers in %s") % clock(farm.s.offer_t)); switch(T("Send contract pigs by itself"), T("They leave as soon as they are ready."), "deliver"); switch(T("Sign contracts by itself"), T("Your manager signs the ones you can fill in time."), "sign")
func _wants(d) -> String:
	var b = D.BUYERS[d.buyer]; return T("Takes healthy pigs over %d kg%s%s.") % [roundi(b.kg * main.farm.main_size()), T(": ") + T(", ").join(b.breeds.map(func(k): return D.BREEDS[k].name)) + T(" or crosses of them") if b.breeds else T(" of any breed"), T(", at least %d%% happy") % int(b.mood * 100) if b.mood > 0.0 else ""]
func _sentence(t: String) -> String: t = t.trim_prefix(T("Village news: ")); return t.left(1).to_upper() + t.substr(1)
func _fit(kind: String, rid: int) -> void: ok(main.farm.fit(kind, rid), "build")
func open_calendar() -> void:
	_open(T("Calendar"), func():
		var farm = main.farm; var st := YearStrip.new(); st.farm = farm; add(st); _live.append(st.queue_redraw); add(text(T("The line shows the usual temperature. Red marks a festival, and gold the County Pig Show."), 13, DIM, false, true))
		var w := text("", 15, INK, false, true); add(w); _live.append(func(): w.text = "%s, %d°C. %s" % [D.WEATHER[farm.s.weather.kind].name, roundi(farm.s.temp), [T("Next comes summer. Hot pens slow growth, so plan for fans."), T("Next comes autumn, and milder days."), T("Next comes winter. Cold pens slow growth, so plan for stoves and straw."), T("Next comes spring, and milder days.")][farm.season()]])
		if farm.s.order: var o: Dictionary = farm.s.order; var c := card(Color("f1e3dd")); var v := col(3); c.add_child(v); v.add_child(text(T("The butcher's order"), 17, INK, true)); v.add_child(text(T("Sell %d healthy pigs over %d kg. The bonus is %s on top of the price. There is no fine if you miss it.") % [o.want, roundi(D.READY_KG * farm.main_size()), cash(o.bonus)], 14, INK, false, true)); add(c)
		add(text(T("Festivals"), 18, INK, true)); var list := D.FESTIVALS.duplicate(); list.sort_custom(func(a, b): return fposmod(a.to - farm.yday(), D.YEAR) < fposmod(b.to - farm.yday(), D.YEAR))
		for f in list:
			var c := card(); var v := col(3); c.add_child(v); v.add_child(text(f.name, 17, INK, true)); v.add_child(text(f.text, 14, DIM, false, true)); var l := text("", 14, INK, false, true); v.add_child(l); add(c)
			_live.append(func(): var on: bool = farm.yday() >= f.from and farm.yday() <= f.to; l.text = (T("Happening now. ") if on else T("Starts in %s. ") % clock(fposmod(f.from - farm.yday(), D.YEAR) * D.DAY)) + T("Pork goes up by about %d%%.") % roundi(f.boost * 100))
		var sc := card(Color("f3ead0")); var sv := col(3); sc.add_child(sv); sv.add_child(text(T("County Pig Show"), 17, INK, true)); sv.add_child(text(T("Your best pig against the pigs of six other companies. You can enter one from the middle of August."), 14, DIM, false, true)); var sl := text("", 14, INK, false, true); sv.add_child(sl); add(sc); _live.append(func(): sl.text = T("The judges come in %s.") % clock(fposmod(D.SHOW.day - farm.yday(), D.YEAR) * D.DAY))
		add(text(T("A year takes 30 minutes. The calendar waits while you are away."), 13, DIM, false, true)), func(): return "%s%d%s" % [main.farm.s.order.get("id", ""), main.farm.season(), main.farm.festival().get("id", "")])
func climate_row(r) -> void:
	var farm = main.farm; var t := text("", 15, INK, true, true); add(t)
	_live.append(func():
		var worst := 0.0; for p in farm.adults_in(r.id): var x: float = farm.strain(p, r); worst = x if absf(x) > absf(worst) else worst
		t.text = T("%d°C in this pen%s") % [roundi(farm.pen_temp(r)), T(". Too hot for these pigs") if worst > 1.5 else T(". Too cold for these pigs") if worst < -1.5 else T(". The pigs are comfortable") if not farm.adults_in(r.id).is_empty() else ""]; t.add_theme_color_override("font_color", Color("a5501f") if worst > 1.5 else Color("34658f") if worst < -1.5 else GREEN))
	var need: Array = farm.climate_fix(r); var feel := 0.0; for p in farm.adults_in(r.id): var x: float = farm.strain(p, r); feel = maxf(feel, absf(x))
	if need:
		var cost: int = need.reduce(func(n, k): return n + D.ITEMS[k].cost, 0); var names: String = T(" and ").join(need.map(func(k): return D.ITEMS[k].name.to_lower())); add(button(T("Fix this pen: %s, %s") % [names, cash(cost)], func(): for k in need: if not ok(farm.fit(k, r.id), "build"): break, "main", 14))
		var bill: Dictionary = farm.climate_bill(); if bill.pens > 1: add(button(T("Fix every pen: %d pens, %s") % [bill.pens, cash(bill.cost)], func(): ok(farm.fix_climate(), "build"), "soft", 14))
	elif feel > 1.5:
		var c := card(Color("f3ead0")); var v := col(5); c.add_child(v); v.add_child(text(T("This pen has every %s it can hold. Climate control solves heat and cold for good.") % (T("fan and shower") if farm.s.temp > 20.0 else T("stove and straw bed")), 14, INK, false, true)); v.add_child(button(T("Open technology"), open_tech, "main", 13)); add(c)
	if r.kind in D.GATED: add(meter(T("Gate"), func(): return r.gate, Color("a5845c"), 0.35))
## Gear that is not in this pen yet, one click each.
func gear_row(r) -> void:
	var farm = main.farm; var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 6); h.add_theme_constant_override("v_separation", 6)
	for k in D.ITEM_ORDER:
		var it = D.ITEMS[k]
		if k == "plant" or not it.rooms.has(r.kind) or farm.gear(r, k) or (it.has("tech") and not farm.s.tech.has(it.tech)) or (farm.gear(r, "climate") and k in ["fan", "shower", "stove"]): continue
		var b := button("%s $%d" % [it.name, it.cost], func(): ok(farm.fit(k, r.id), "build"), "soft", 13); b.tooltip_text = lines(it.text); h.add_child(b)
	if h.get_child_count(): head(T("Add gear")); add(h)
func _sell_all(list: Array) -> void:
	var farm = main.farm; var b := button("", func(): ok(farm.sell(list.map(func(p): return p.id))), "main", 17); b.custom_minimum_size.y = 46; add(b)
	_live.append(func(): b.text = T("Sell all %d ready for %s") % [list.size(), cash(list.reduce(func(n, p): return n + farm.price(p), 0))])
func pig_row(p, sale := false) -> Control:
	var farm = main.farm; var c := card(SOFT, 10, 10, 6); var h := row(8); c.add_child(h); var v := col(0); h.add_child(v); v.add_child(text(p.name, 15, INK, true)); var d := text("", 13, DIM); v.add_child(d)
	_live.append(func():
		if p.ill and not p.get("hid", false): d.text = T("%s, health %d%%") % [D.ILLS[p.ill].name, int(p.hp)]; d.add_theme_color_override("font_color", RED)
		else: d.text = T("%s%d kg, %s%s") % ["" if farm.sharp(p) else T("About "), int(farm.seen_kg(p)), farm.stage(p).to_lower(), "" if farm.ready(p) or farm.weight(p) > 105 or farm.troubled(p) else T(" in ") + clock(farm.seconds_to_ready(p))]; d.add_theme_color_override("font_color", DIM))
	if sale: var b := button("", func(): ok(farm.sell([p.id])), "soft", 13); _live.append(func(): b.text = cash(farm.price(p))); h.add_child(b)
	h.add_child(button(T("Look"), open_pig.bind(p.id), "soft", 13)); return c

func vaccines(rid: int) -> void:
	add(text(T("Vaccines"), 18, INK, true)); var farm = main.farm
	for k in D.VACCINES:
		var v = D.VACCINES[k]; var h := row(8); var t := col(0); h.add_child(t); t.add_child(text(v.name, 15, INK, true)); t.add_child(text(v.text, 13, DIM, false, true)); var b := button("", func(): if ok(farm.order_vaccine(rid, k), "coin"): note(T("Vaccines ordered. Protection starts %d seconds after the jab") % int(D.VACCINE_DELAY)), "soft", 13); h.add_child(b); add(h)
		_live.append(func(): var n: int = farm.to_vaccinate(rid, k).size(); b.disabled = n == 0; b.text = T("%d for %s") % [n, cash(n * farm.jab_cost(k))] if n else T("Covered"))
func open_room(id: int) -> void:
	var farm = main.farm; var r = farm.room(id); if r == null: return
	_open(farm.room_name(r), func():
		_title.text = farm.room_name(r)
		if r.kind == "quarantine":
			call("quarantine_panel", r)
			if farm.pigs_in(id).is_empty(): add(button(T("Take down for %s back") % cash(farm.build_cost(r.kind, farm.rect(r)) * 0.5), func(): if ok(farm.remove_room(id), "build"): close(), "red"))
			return
		if not r.kind in ["grow", "mother", "boar"]:
			add(text(D.ROOMS[r.kind].text if r.level == 1 else D.LEVELS[r.kind][r.level - 2].text, 15, INK, false, true)); upgrade_card(r)
			if r.kind == "office": add(button(T("Technology"), open_tech)); add(button(T("Autopilot"), open_auto, "soft"))
			if r.kind == "feed": add(meter(T("In store"), func(): return farm.s.sacks / farm.store_max(), YEL, 0.15)); add(button(T("Order feed"), open_supplies))
			add(button(T("Take down for %s back") % cash(farm.build_cost(r.kind, farm.rect(r)) * 0.5), func(): if ok(farm.remove_room(id), "build"): close(), "red")); return
		var here: Array = farm.adults_in(id)
		if r.kind == "grow": add(text(T("%d of %d places taken") % [here.size(), farm.capacity(r)], 15, DIM))
		add(meter(T("Trough"), func(): return r.trough / farm.trough_max(r), YEL, 0.25)); add(meter(T("Clean floor"), func(): return 1.0 - farm.dirt(r), Color("86b3ba"), 0.45)); climate_row(r); call("room_care", r)
		if r.kind == "grow": head(T("Diet")); add(choice(D.DIETS.keys().map(func(k): return [k, D.DIETS[k].name]), r.diet, func(k): r.diet = k; main.sound.play("click"); refresh())); say(D.DIETS[r.diet].text + T("."), DIM, 13)
		if not here.is_empty(): add(meter(T("Health"), func(): var l: Array = farm.adults_in(id); return l.reduce(func(n, p): return n + p.hp, 0.0) / maxf(1, l.size()) / 100.0, GREEN, 0.6)); add(meter(T("Happiness"), func(): var l: Array = farm.adults_in(id); return l.reduce(func(n, p): return n + p.mood, 0.0) / maxf(1, l.size()), PINK, 0.35))
		var sow = null; for p in here: if p.kind == "sow": sow = p
		if sow: _sow(sow)
		elif r.kind == "mother": add(button(T("Buy a mother"), func(): _tab = "sow"; open_pigs()))
		elif r.kind == "boar" and here.is_empty(): add(button(T("Buy a father"), func(): _tab = "boar"; open_pigs()))
		elif r.kind == "grow":
			var ready: Array = here.filter(farm.ready)
			if ready: _sell_all(ready)
			if here.is_empty(): add(button(T("Buy pigs for this pen"), func(): _tab = "half"; open_pigs()))
		upgrade_card(r); gear_row(r)
		if not here.is_empty(): vaccines(id)
		if r.kind != "mother" and not here.is_empty():
			add(text(T("Pigs here"), 18, INK, true)); here.sort_custom(func(a, b): return a.age > b.age)
			for p in here: add(pig_row(p))
		if farm.pigs_in(id).is_empty(): add(button(T("Take down for %s back") % cash(farm.build_cost(r.kind, farm.rect(r)) * 0.5), func(): if ok(farm.remove_room(id), "build"): close(), "red")),
	func():
		if farm.room(id) == null: return "gone"
		var feel := 0; for p in farm.adults_in(id): var x: float = farm.strain(p, farm.room(id)); feel = maxi(feel, 1 if x > 1.5 else 2 if x < -1.5 else 0)
		return "%s%s%d%d" % [farm.room(id).stock, farm.room(id).get("tested", 0), farm.adults_in(id).filter(func(p): return p.ill == "asf").size(), int(farm.fever().get("hit", false))] + "%d%d%d%s%d%d" % [feel, farm.room(id).items.size(), farm.room(id).level, farm.room(id).diet, farm.s.tech.size(), farm.climate_fix(farm.room(id)).size()] + str(farm.pigs_in(id).map(func(p): return "%d%s%s%s" % [p.id, p.st if p.kind == "sow" else "", farm.ready(p), p.order.is_empty()])))
func _sow(p) -> void:
	var farm = main.farm; var c := card(); var v := col(6); c.add_child(v); var h := row(10); v.add_child(h); h.add_child(face(p.breed, 96)); var t := col(1); h.add_child(t); t.add_child(text(p.name, 18, INK, true)); t.add_child(text(farm.breed_name(p), 13, DIM)); var st := text("", 14, INK, false, true); t.add_child(st); var g := Graph.new(PINK, 10.0); v.add_child(g)
	_live.append(func():
		var left: float = farm.sow_left(p); st.text = farm.stage(p) + (T(", %s left") % clock(left) if left > 0 else ""); var full: float = {"preg": D.GESTATION, "farrow": D.FARROWING, "nurse": D.WEAN, "rest": D.RECOVER}.get(p.st, 1.0); g.put(p.st_t / full))
	v.add_child(text(T("Condition %d%%, %d litter%s so far") % [int(p.cond), p.parity, "" if p.parity == 1 else T("s")], 13, DIM)); add(c)
	var kids: int = farm.litter(p).size()
	match p.st:
		"ready": add(button(T("Choose a father"), open_fathers.bind(p.id)) if p.order.is_empty() else text(T("A mating is ordered. Someone needs to bring it."), 14, DIM, false, true)); add(button(T("Sell her for %s") % cash(farm.price(p)), func(): ok(farm.sell([p.id])), "red"))
		"preg": add(text(T("Expecting about %d piglets by a %s father") % [roundi(farm.expected_litter(p, p.father)), D.BREEDS[p.father.breed].name], 14, DIM, false, true))
		"nurse":
			add(text(T("%d piglets") % kids, 16, INK, true)); var b := button("", func(): ok(farm.wean(p.id), "chime")); add(b); _live.append(func(): b.disabled = p.st_t < D.WEAN; b.text = T("Move them to a growing pen") if p.st_t >= D.WEAN else T("Too young to move for %s") % clock(farm.sow_left(p)))
func open_fathers(id: int) -> void:
	var farm = main.farm; var sow = farm.pig(id); if sow == null: return
	_open(T("A father for %s") % sow.name, func():
		var best: String = farm.best_father(sow.breed); var bc := card(Color("f3ead0")); var bv := col(5); bc.add_child(bv); bv.add_child(text(T("Best for %s: a %s father") % [D.BREEDS[sow.breed].name, D.BREEDS[best].name], 16, INK, true, true)); bv.add_child(button(T("Choose him, %s") % cash(farm.mate_cost(best, false)), func(): if ok(farm.order_mate(id, {"breed": best, "star": false}), "coin"): open_room(sow.room), "main", 14)); bv.add_child(button(T("Always choose the best by itself"), func(): if ok(farm.set_auto("mate", "best"), "chime"): open_room(sow.room), "soft", 13)); add(bc)
		add(text(T("Piglets take after both parents. Different breeds together give stronger, faster piglets."), 14, DIM, false, true)); var own: Array = farm.s.pigs.filter(func(p): return p.kind == "boar" and not p.away)
		for b in own:
			var rel: bool = farm.related(sow, b); var c := card(Color("ecd2ca") if rel else SOFT); var v := col(5); c.add_child(v); v.add_child(text(T("Your own %s") % b.name, 17, INK, true)); v.add_child(text(farm.breed_name(b) + (T(". Close relative: few, weak piglets") if rel else T(", about %d piglets") % roundi(farm.expected_litter(sow, b))), 13, RED if rel else DIM, false, true)); v.add_child(traits(b)); v.add_child(button(T("Choose him, free"), func(): if ok(farm.order_mate(id, {"own": b.id}), "chime"): open_room(sow.room))); add(c)
		head(T("Fathers from other farms")); add(lands(_redraw, best))
		for k in breeds_here():
			var q = D.BREEDS[k]; var c := card(); var v := col(6); c.add_child(v); var h := row(10); v.add_child(h); h.add_child(face(k, 92)); var t := col(1); h.add_child(t); t.add_child(text(q.name, 17, INK, true)); t.add_child(text(T("About %d piglets") % roundi(farm.expected_litter(sow, farm._dose(k, false))), 13, DIM)); t.add_child(text(q.note, 13, DIM, false, true)); v.add_child(traits(q)); var bs := row(6); v.add_child(bs)
			for star in [false, true]: var b := button("%s %s" % [T("Star male") if star else T("Farm male"), cash(farm.mate_cost(k, star))], func(): if ok(farm.order_mate(id, {"breed": k, "star": star}), "coin"): open_room(sow.room), "main" if not star else "on", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bs.add_child(b)
			add(c), func(): return "%s%s" % [sow.st, farm.s.pigs.filter(func(p): return p.kind == "boar").size()])
func open_pig(id: int) -> void:
	var farm = main.farm; var p = farm.pig(id); if p == null: return
	if p.kind == "sow": open_room(p.room); sel_pig = id; return
	_open(p.name, func():
		var h := row(12); add(h); h.add_child(face(p.breed, 128)); var t := col(2); h.add_child(t); t.add_child(text(farm.breed_name(p), 16, INK, true, true)); t.add_child(text(T("%s, %s") % [T("Female") if p.female else T("Male"), farm.stage(p).to_lower()], 14, DIM)); t.add_child(text(T("%s. %s.") % [D.TEMPERS[p.temper].name, D.TEMPERS[p.temper].text], 14, INK, false, true))
		if p.out: add(button(T("Go and catch %s") % p.name, func(): var why: String = farm.request("catch:%d" % id); if why: note(why)))
		if p.ill and not p.get("hid", false): var c := card(Color("ecd2ca")); var v := col(4); c.add_child(v); v.add_child(text(D.ILLS[p.ill].name, 17, RED, true)); v.add_child(text(D.ILLS[p.ill].text, 14, INK, false, true)); v.add_child(button(T("Treat, uses 1 medicine"), func(): var why: String = farm.request("treat:%d" % id); if why: note(why)) if p.ill != "asf" else button(T("Take away first"), func(): var why: String = farm.request("isolate:%d" % id); if why: note(why))); add(c)
		var w := text("", 22, INK, true); add(w); var g := Graph.new(PINK, 12.0); add(g); var n := text("", 14, DIM); add(n)
		_live.append(func(): w.text = T("%.1f kg") % farm.show_weight(p) if farm.sharp(p) else T("About %d kg") % roundi(farm.seen_kg(p)); g.put(farm.weight(p) / D.READY_KG); n.text = "" if p.kind != "pig" or p.mum else T("Ready to sell") if farm.weight(p) >= D.READY_KG else T("Ready to sell in %s") % clock(farm.seconds_to_ready(p)))
		add(meter(T("Health"), func(): return p.hp / 100.0, GREEN, 0.5)); add(meter(T("Hunger"), func(): return p.hunger, RED, 0.0)); add(meter(T("Happiness"), func(): return p.mood, PINK, 0.35)); add(traits(p, 92.0)); var cf: Vector2 = farm.comfort(p); add(text(T("Comfortable from %d to %d°C") % [cf[0], cf[1]], 14, DIM))
		var cover: Array = D.ILLS.keys().filter(func(i): return p.vac.has(i) and p.vac[i][1] > farm.s.t); add(text(T("Protected from: ") + (T(", ").join(cover.map(func(i): return D.ILLS[i].name)) if cover else T("nothing yet")), 14, DIM, false, true))
		if p.mum: add(text(T("Still with the mother."), 14, DIM)); return
		if p.ill == "asf": return
		var b := button("", func(): if ok(farm.sell([id])): close()); add(b); _live.append(func(): b.text = T("Sell for %s") % cash(farm.price(p)))
		if p.kind == "pig" and farm.weight(p) >= 90: add(button(T("Keep as a %s") % (T("mother") if p.female else T("father")), func(): if ok(farm.keep(id), "chime"): note(T("%s now has a pen of their own") % p.name), "soft"))
		for r in farm.rooms_of("grow"):
			if p.kind == "pig" and r.id != p.room and farm.space(r) > 0: add(button(T("Move to another growing pen"), func(): ok(farm.move_pig(id, r.id)), "soft")); break,
	func(): var q = farm.pig(id); return "gone" if q == null else "%s%s%s%s%s%s%s%s" % [q.get("hid", false), q.out, q.ill, q.kind, q.mum, farm.stage(q), farm.weight(q) >= 90, q.room])
	sel_pig = id

# ---------------------------------------------------------------- full-screen messages
func _clear() -> void:
	reading = false
	for c in _over.get_children(): _over.remove_child(c); c.queue_free()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
var reading := false            # the farm waits while you read what is new
func _dialog(title_text: String, lines: Array, buttons: Array) -> void:
	_clear(); _over.mouse_filter = Control.MOUSE_FILTER_STOP; var shade := ColorRect.new(); shade.color = Color(PLUM, 0.45); shade.set_anchors_preset(Control.PRESET_FULL_RECT); shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; _over.add_child(shade)
	var mid := CenterContainer.new(); mid.set_anchors_preset(Control.PRESET_FULL_RECT); mid.mouse_filter = Control.MOUSE_FILTER_IGNORE; _over.add_child(mid); var c := card(PAPER, 20, 28, 24); c.custom_minimum_size.x = 520; mid.add_child(c); var v := col(10); c.add_child(v); v.add_child(text(title_text, 28, INK, true, true))
	for l in lines: v.add_child(text(l, 16, INK, false, true))
	var h := row(10); v.add_child(h)
	for b in buttons: var bt := button(b[0], func(): _clear(); b[1].call(), b[2] if b.size() > 2 else "main", 17); bt.custom_minimum_size = Vector2(120, 46); h.add_child(bt)
func help() -> void:
	_dialog(T("How to play"), [T("Your team finds work by itself. Click a sign over a pen to have that job done first."), T("Open Care to see how your pigs live and how to keep African swine fever out."), T("Not sure what to build? Open Plan. Too much to do? Open Autopilot."), T("Pick up anyone with the mouse and drop them in a pen to have them work there first."), T("Move the view with W A S D, two fingers, or by dragging the land. Zoom with the wheel or a pinch. Q and E turn the view."), T("R turns a gate while building. Hold Shift to build another. Space pauses."), T("On a modern farm, pigs move from barn to barn as one group. Open Control to see what every barn is waiting for."), T("After your first goal you can open a meat factory down the road, and sell sausage, bacon and ham."), T("Later, found a pig company in Company. The buttons at the top take you to your farm, every site and the map."), T("The farm saves itself. Pigs keep growing while you are away, and none of them die.")], [[T("Got it"), func(): pass], [T("What the signs mean"), legend, "soft"], [T("Save and go to the start screen"), func(): main.save(); main.playing = false; close(); title(true), "soft"], [Lang.NAMES["en" if Lang.code == "zh" else "zh"], func(): main.language("en" if Lang.code == "zh" else "zh"), "soft"]])
func legend() -> void:
	_dialog(T("What the signs mean"), [], [[T("Got it"), func(): pass]])
	var box: Node = _over.get_child(1).get_child(0).get_child(0); box.get_parent().custom_minimum_size.x = 1130; var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 22); g.add_theme_constant_override("v_separation", 5)
	for k in SIGN:
		var h := row(10); h.custom_minimum_size.x = 350; var hold := Control.new(); hold.mouse_filter = Control.MOUSE_FILTER_IGNORE; var p := Sign.new(k, SIGN[k][1], SIGN[k][0], bold); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; hold.custom_minimum_size = Vector2(150, 40); hold.add_child(p); h.add_child(hold); h.add_child(text(SIGN[k][2].replace(T(" Click to have it done first."), "").replace(T(" Click to fix it."), ""), 12, DIM, false, true)); g.add_child(h)
	box.add_child(g); box.move_child(g, 1)
func year_report(d: Dictionary) -> void:
	var awards := [T("The Golden Trough, for selling the most pigs in the village. Nobody else entered."), T("The Quiet Gate Cup, for a year without a single runaway."), T("Friend of Cabbages. The neighbour chose this one, and did not mean it kindly."), T("The Silver Bucket, for turning up every day.")]
	var a: String = awards[2] if d.escaped > 5 else awards[1] if d.escaped == 0 and d.sold > 5 else awards[0] if d.sold > 30 else awards[3]
	_dialog(T("Year %d on your farm") % d.year, [T("You sold %d pigs for %s, and %d piglets were born.") % [d.sold, cash(d.earned), d.born], (T("1 pig escaped") if d.escaped == 1 else T("%d pigs escaped") % d.escaped) + T(", and you caught %d.") % d.caught if d.escaped else T("No pigs escaped."), (T("%d pigs were lost to African swine fever.") % d.fever if d.get("fever", 0) else T("Your care grade is %s.") % main.farm.s.care.mark if main.farm.s.care.mark else T("No inspector has graded you yet.")), T("Your award: ") + a], [[T("Start year %d") % (d.year + 1), func(): pass]])
## Shown once to someone who comes back to a farm saved by an older version.
func whats_new() -> void:
	_dialog(T("What is new on your farm"), [T("Your team now finds work by itself, you included, and feed and medicine order themselves."), T("Plan shows what to build for your breed. Autopilot can run the whole farm."), T("Build a farm office to unlock Technology: modern barns, robots, and climate control for hot summers."), T("Sell has contracts with a fixed price, so a pork crash cannot hurt you."), T("The diseases are real now, each with its own cause and signs. African swine fever has no cure, so keep it out."), T("An inspector grades how your pigs live, and the neighbours notice the smell. You will find both in Care.")], [[T("Show me the plan"), open_plan], [T("Turn on autopilot"), open_auto, "soft"]])
func whats_new_care() -> void:
	_dialog(T("What is new on your farm"), [T("The diseases are real now: blue ear disease, pneumonia, erysipelas, oedema disease and dysentery. Each has its own cause and signs."), T("African swine fever can reach your area. Nothing cures it, so close the ways in before it arrives."), T("An inspector grades how your pigs live, from A to D. The grade changes the price of every pig."), T("Neighbours notice the smell. Keep them happy and they bring runaway pigs back."), T("You will find all of it in Care.")], [[T("Open Care"), Callable(self, "open_care")], [T("Back to work"), func(): pass, "soft"]])
func welcome_back(r: Dictionary) -> void:
	var m := int(r.seconds / 60.0); var lines := [T("You were away for %s. Your neighbour kept an eye on things.") % (T("%d minutes") % m if m < 120 else T("%d hours") % (m / 60))]
	if r.born: lines.append(T("%d piglets were born.") % r.born)
	if r.ready > 0: lines.append(T("%d more pigs are ready to sell.") % r.ready)
	if r.hungry: lines.append(T("The feed store ran empty, so the pigs stopped growing. Order more feed."))
	if r.get("hams", 0): lines.append(T("Your %d hams went on ageing, and are worth %s more than before.") % [r.hams, cash(r.ham_value)] if r.get("ham_value", 0.0) >= 1.0 else T("Your %d hams went on ageing.") % r.hams)
	_dialog(T("Welcome back"), lines, [[T("Back to work"), func(): pass]])
func won(g: Dictionary) -> void:
	var s = main.farm.s; var goals: Array = main.farm.goals(); var next: String = T("Next goal: %s.") % (goals[s.grade].name.left(1).to_lower() + goals[s.grade].name.substr(1)) if s.grade < goals.size() else T("There is nothing left to prove. Keep going as long as you like.")
	_dialog(g.done, [T("A farm worth %s, %d pigs sold and a good name of %d%%.") % [cash(main.farm.worth()), s.stats.sold, int(s.rep)]] + ([T("The county gives you %s towards the next step.") % cash(g.gift)] if g.gift else []) + [T("The bank now lends up to %s, and bigger buyers know your name.") % cash(main.farm.loan_max())] + ([T("The land down the road is for sale now. You could build your own meat factory there.")] if s.grade == D.PLANT_FROM and not s.plant.own else []) + ([T("You can found a pig company now, with six-storey buildings and sites in eight regions. Open Company.")] if s.grade == D.CO_FROM and not s.co.own else []) + [next], [[T("Keep farming"), func(): pass]])
func title(saved: bool) -> void:
	_clear(); _over.mouse_filter = Control.MOUSE_FILTER_STOP; if _pick == "": _pick = "meishan"
	main.preview(_kind)
	var shade := ColorRect.new(); shade.color = Color(PLUM, 0.28); shade.set_anchors_preset(Control.PRESET_FULL_RECT); shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; _over.add_child(shade)
	var mid := CenterContainer.new(); mid.set_anchors_preset(Control.PRESET_FULL_RECT); _over.add_child(mid); var v := col(14); mid.add_child(v)
	var t := text(T("Pig Farm Simulator"), 60, PAPER, true); t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55)); t.add_theme_constant_override("shadow_offset_y", 3); t.add_theme_constant_override("shadow_outline_size", 10); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	var c := card(PAPER, 22, 24, 18); c.custom_minimum_size.x = 1040; v.add_child(c); var b := col(10); c.add_child(b); var kinds: Dictionary = call("start_text"); var kr := row(10); b.add_child(kr)
	for k in kinds:
		var kb := button("", func(): _kind = k; title(saved), "soft"); kb.custom_minimum_size = Vector2(0, 66); kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; kr.add_child(kb)
		if k == _kind: for st in ["normal", "hover", "pressed"]: var on_box := sb(Color("f3e6c4"), 12); on_box.set_border_width_all(4); on_box.border_color = YEL; kb.add_theme_stylebox_override(st, on_box)
		var kv := col(1); kv.set_anchors_preset(Control.PRESET_FULL_RECT); kv.offset_left = 16; kv.offset_right = -12; kv.alignment = BoxContainer.ALIGNMENT_CENTER; kv.mouse_filter = Control.MOUSE_FILTER_IGNORE; kb.add_child(kv); kv.add_child(text(kinds[k][0], 19, INK, true)); kv.add_child(text(kinds[k][1], 13, DIM, false, true))
	var new_way: bool = _kind == "modern"; b.add_child(text(T("Choose your first breed"), 21, INK, true)); b.add_child(text(T("Each breed needs a different farm. Your farm is in China, so local breeds are cheaper."), 14, DIM))
	if _land == "": _land = D.BREEDS[_pick].from
	b.add_child(lands(func(): _pick = breeds_here()[0]; _scrolled = 0; title(saved), _pick))
	var both := row(18); b.add_child(both); var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(516, 356); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; both.add_child(sc); sc.get_v_scroll_bar().value_changed.connect(func(x): _scrolled = int(x)); sc.ready.connect(func(): sc.set_deferred("scroll_vertical", _keep_scroll), CONNECT_ONE_SHOT); _keep_scroll = _scrolled
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10); sc.add_child(g)
	for k in breeds_here():
		var q = D.BREEDS[k]; var bt := button("", func(): _pick = k; title(saved), "soft")
		if k == _pick:
			for st in ["normal", "hover", "pressed"]: var pick_box := sb(Color("f3e6c4"), 12); pick_box.set_border_width_all(4); pick_box.border_color = YEL; bt.add_theme_stylebox_override(st, pick_box)
		bt.custom_minimum_size = Vector2(246, 112); g.add_child(bt); var o := row(6); o.set_anchors_preset(Control.PRESET_FULL_RECT); o.offset_left = 10; o.offset_right = -10; o.mouse_filter = Control.MOUSE_FILTER_IGNORE; bt.add_child(o); var f := face(k, 104); f.size_flags_vertical = Control.SIZE_SHRINK_CENTER; o.add_child(f)
		var n := col(2); n.alignment = BoxContainer.ALIGNMENT_CENTER; n.mouse_filter = Control.MOUSE_FILTER_IGNORE; o.add_child(n); n.add_child(text(q.name, 18, INK, true)); n.add_child(text(q.home, 13, INK, false, true)); var lv: String = (D.LINES if new_way else D.PLANS)[k].level; n.add_child(text(lv.get_slice(T(","), 0), 13, GREEN if lv == T("Easy start") else RED if lv in [T("Harder")] else Color("8a5520"), true))
	var q = D.BREEDS[_pick]; var p = D.PLANS[_pick]; var d := card(SOFT, 14, 18, 14); both.add_child(d); var dv := col(8); d.add_child(dv); dv.add_child(text(T("%s: %s") % [q.name, (D.LINES[_pick].name if new_way else p.name).to_lower()], 21, INK, true, true)); dv.add_child(text(q.note + T("."), 15, DIM, false, true))
	if q.has("size"): dv.add_child(text(T("Small: sold at about %d kg") % roundi(112.0 * q.size) + T("."), 14, DIM))
	dv.add_child(text(q.perk, 15, Color("75551c"), true, true)); dv.add_child(traits(q, 90.0)); dv.add_child(text(D.LINES[_pick].idea if new_way else p.idea, 14, INK, false, true))
	if new_way: var L = D.LINES[_pick]; dv.add_child(text(T("One line has 3 groups of %d mothers, a birth barn, a nursery and %d finishing barns. It sends about 60 pigs to market every 4 minutes.") % [L.crates, L.get("finish", 2)], 14, DIM, false, true))
	else: dv.add_child(text(T("Aim for %d growing pens of %d by %d tiles, %d mothers and a %s father.") % [p.pens, p.size[0], p.size[1], p.mothers, D.BREEDS[p.father].name], 14, INK, false, true)); dv.add_child(text(p.sell, 14, DIM, false, true))
	var m := row(10); b.add_child(m); m.add_child(text(T("How do you want to play?"), 16, INK, true)); m.add_child(choice([[false, T("I run the farm")], [true, T("Run it for me")]], _easy, func(x): _easy = x; title(saved))); m.add_child(text(T("Your team builds, hires, breeds and sells. You can step in at any time.") if _easy else T("You make the decisions. Your team does the daily work."), 14, DIM, false, true))
	var h := row(10); h.alignment = BoxContainer.ALIGNMENT_END; b.add_child(h)
	for k in Lang.NAMES: var lb := button(Lang.NAMES[k], func(): main.language(k), "on" if k == Lang.code else "soft", 15); lb.custom_minimum_size = Vector2(88, 50); h.add_child(lb)
	var gap := Control.new(); gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(gap)
	if saved: var r := button(T("Continue my farm"), func(): _clear(); main.resume(), "green", 18); r.custom_minimum_size = Vector2(210, 50); h.add_child(r)
	var go := button(T("Start with %s") % q.name, func(): _begin(saved), "main", 18); go.custom_minimum_size = Vector2(260, 50); h.add_child(go)
var _scrolled := 0; var _keep_scroll := 0       # where the list of breeds stood before a click drew it again
var _easy := false
var _kind := "modern"
func _begin(saved: bool) -> void:
	if saved: _dialog(T("Replace your saved farm?"), [T("Starting again replaces the farm you saved. You cannot get it back.")], [[T("Keep my farm"), func(): title(true)], [T("Start again"), func(): _clear(); main.start(_pick, _easy, _kind), "red"]])
	else: _clear(); main.start(_pick, _easy, _kind)
