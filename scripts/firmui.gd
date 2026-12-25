extends "res://scripts/landui.gd"
## The screen of a company. Away from the old farm the numbers at the top, the menus and the cards are about all sites together. Here you also walk
## onto a floor and help pigs, choose how each group of 1,000 is raised, take orders from big buyers, and give the old farm to a manager.
const FARM_BAR := ["plan", "grow", "control", "build", "pigs", "people", "supplies", "vet", "ready", "company", "care", "books"]
const FIRM_BAR := ["co_now", "co_sites", "co_orders", "co_team", "co_money", "co_map", "home"]
var _mode := ""                  # which of the two sets of menus is on screen
var _fpins := {}                 # signs over pigs on a floor
var _heads := {}                 # the words at the top as the farm shows them

func _make_hud() -> void:
	super(); var b: HBoxContainer = _bar.get_child(0)
	for i in [["co_now", T("Next steps"), "open_now", T("What you can do now, with its cost and what it brings"), "grow"], ["co_sites", T("Sites"), "open_sites", T("Every site, the head office, and new regions"), "company"], ["co_orders", T("Orders"), "open_orders", T("What supermarkets, sausage makers and restaurants want from you"), "supplies"],
		["co_team", T("Teams"), "open_teams", T("Wages, leave, hygiene, and the departments of your head office"), "people"], ["co_money", T("Money"), "open_bank", T("What the company earns, the bank, fixed prices and the stock exchange"), "books"], ["co_map", T("Map"), "see_map", T("All eight regions"), "look"]]: _bar_button(b, i); b.move_child(_hud["bar_" + i[0]], FIRM_BAR.find(i[0]))
	_bar_button(b, ["home", T("Old farm"), "see_home", T("The farm where it all began"), "village"])
	for k in ["feed", "meds", "rep", "care"]: _heads[k] = [_hud["u_" + k].text, _hud[k].get_parent().tooltip_text]
func _firm_view() -> bool: return main.farm.s.co.own and _away()
func _inside() -> Dictionary: return main.firm.inside if main.firm.place == "site" else {}
## Large sums in a few letters.
func brief(n: float) -> String:
	var a := absf(n); var m := "-$" if n < -0.5 else "$"
	if Lang.code == "zh": return m + ("%.2f亿" % (a / 1.0e8) if a >= 1.0e8 else "%.0f万" % (a / 1.0e4) if a >= 1.0e6 else "%.1f万" % (a / 1.0e4) if a >= 1.0e4 else str(roundi(a)))
	return m + ("%.2fbn" % (a / 1.0e9) if a >= 1.0e9 else "%.1fm" % (a / 1.0e6) if a >= 1.0e6 else "%.0fk" % (a / 1.0e3) if a >= 1.0e4 else num(a))
func refresh() -> void:
	super(); var farm = main.farm; var on := _firm_view(); var run: bool = farm.home_run(); var want := "firm" if on else "farm"
	for k in FARM_BAR: _hud["bar_" + k].visible = not on and (k != "control" or farm.modern())
	for k in FIRM_BAR: _hud["bar_" + k].visible = on
	_hud.b_health.visible = not on      # it looks at the pigs of the old farm
	if _mode != want:
		_mode = want; for k in _heads: var q: Array = _heads[k] if not on else {"feed": [T("Pigs"), lines(T("All your pigs, on every site and on the old farm."))], "meds": [T("A minute"), lines(T("What the company earned or lost in a minute, lately. Floors sell in groups of 1,000, so it jumps."))], "rep": _heads.rep, "care": [T("People"), lines(T("Everybody who works for you."))]}[k]; _hud["u_" + k].text = q[0]; _hud[k].get_parent().tooltip_text = q[1]
		_hud.top.reset_size.call_deferred()
	_fit_bar()
	if on:
		var p: float = farm.co_profit(); _hud.feed.text = num(farm.co_pigs() + farm.herd()); _hud.meds.text = brief(p) if farm.s.co.past else "-"; _hud.care.text = num(farm.employees())
		_hud.feed.add_theme_color_override("font_color", PAPER); _hud.meds.add_theme_color_override("font_color", Color("e08a72") if p < 0.0 else Color("9fd0a2")); _hud.care.add_theme_color_override("font_color", PAPER)
		_hud.dot_co_orders.visible = farm.s.co.orders.open.any(func(o): return farm.order_groups(o).ok) and not farm.s.auto.company; _hud.dot_co_sites.visible = farm.s.co.fever.get("known", false) or farm.s.co.sites.any(func(si): return si.units and si.mgr.is_empty() and not farm.s.auto.company)
	_goal.visible = not on or run or farm.s.grade >= farm.goals().size() - D.CO_GOALS.size()
	if run: _order.visible = false; if on: _alert.visible = false
	if _inside(): _next.visible = false; _goal.visible = false
	_fit_notes()
## Messages never cover the cards: the oldest ones wait until there is room.
func _fit_notes() -> void:
	_notes.visible = main.tool == ""
	var low := 90.0; for c in _side.get_children(): if c.visible: low = maxf(low, c.global_position.y + c.size.y)
	var y: float = main.get_viewport().get_visible_rect().size.y - 112.0
	for i in range(_notes.get_child_count() - 1, -1, -1): var n: Control = _notes.get_child(i); y -= n.size.y + 6.0; n.visible = y > low or i == _notes.get_child_count() - 1

# ---------------------------------------------------------------- the old farm and its manager
func see_home() -> void: _go(false); _next.set_meta("k", "")
func biggest() -> int:
	var top = null; for si in main.farm.s.co.sites: if top == null or main.farm.site_pigs(si) > main.farm.site_pigs(top): top = si
	return top.id if top else 0
func ask_home() -> void:
	var farm = main.farm; var why: String = farm.why_not_hand_over(); if why: ok(why); return
	_dialog(T("Your company has outgrown the old farm"), [T("The old farm makes about %s a minute. Your company makes %s.") % [cash(farm.home_profit()), cash(farm.co_profit())], T("Give it a manager, and it runs by itself: feeding, medicine, breeding, selling, contracts and building. Its messages stay there."), T("From then on your screen shows the whole company, with goals and menus of its own. You can visit the old farm whenever you like, and take it back.")],
		[[T("Give it a manager"), func(): if ok(farm.hand_over(), "chime"): _again_soon(); see(biggest()), "green"], [T("Later"), func(): farm.s.co.home.asked = true, "soft"]])
func _home_card(where: Container, small := false) -> void:
	var farm = main.farm; var v := col(4); where.add_child(v); v.add_child(text(T("The old farm"), 16, INK, true)); var l := text("", 14, DIM, false, true); v.add_child(l)
	var say_it := func() -> void: l.text = T("Run by %s. %s pigs, and about %s a minute.") % [farm.s.co.home.boss, num(farm.herd()), cash(farm.home_profit())]
	say_it.call(); if not small: _live.append(func(): if is_instance_valid(l): say_it.call())
	var h := row(6); v.add_child(h)
	for q in [[T("Back to the company") if small else T("Visit it"), func(): see(biggest()) if small else see_home(), "main" if small else "soft"], [T("Run it yourself"), func(): if ok(farm.take_back(), "click"): _next.set_meta("k", ""); _last = "", "soft"]]: var b := button(q[0], q[1], q[2], 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
func _draw_next() -> void:
	if not main.farm.home_run() or _away(): super(); return
	var k := "home %s %d %d" % [main.farm.s.co.home.boss, main.farm.herd() / 10, main.farm.home_profit() / 100.0]; if _next.get_meta("k", "") == k: return
	_next.set_meta("k", k); _next.remove_meta("tick"); for c in _next.get_children(): _next.remove_child(c); c.queue_free()
	var v := col(0); _next.add_child(v); _home_card(v, true); _next.reset_size.call_deferred()

# ---------------------------------------------------------------- next steps
func play_move(m: Dictionary) -> void:
	if m.id == "home": ask_home(); return
	super(m)
func _go_to(m: Dictionary) -> void:
	var q: PackedStringArray = m.go.split(":"); var n := func(i: int) -> int: return int(q[i])
	match q[0]:
		"site": see(n.call(1), true)
		"see": see(n.call(1)); main.farm.visit(n.call(1)); _again_soon()
		"walk": walk(n.call(1), n.call(2), n.call(3))
		"unit":
			if main.firm.sid != n.call(1) or not _away(): see(n.call(1))
			for i in main.farm.unit(main.farm.site(n.call(1)), n.call(2)).floors.size(): var f: Dictionary = main.farm.unit(main.farm.site(n.call(1)), n.call(2)).floors[i]; if f.use == "fat" and f.st in ["wash", "fill"]: open_batch(n.call(1), n.call(2), i); return
			open_unit(n.call(1), n.call(2))
		"orders": open_orders()
		"rivals": open_rivals()
		"money":
			if main.farm.s.co.own and m.id in ["ahead", "list", "co_loan"]: open_bank()
			else: super(m)
		_: super(m)
func open_grow(tab := "") -> void:
	if tab == "now" and (_firm_view() or main.farm.home_run()): open_now(); return
	super(tab)
func _tab_of(t: String) -> void: _ctab = t; open_company()
func open_now() -> void: _tab_of("now")
func open_sites() -> void: _tab_of("sites")
func open_orders() -> void: main.farm.s.tips.orders_seen = true; _tab_of("orders")
func open_teams() -> void: _tab_of("team")
func open_bank() -> void: _tab_of("money")
func _tabs() -> Array: return [["now", T("Now")], ["sites", T("Sites")], ["orders", T("Orders")], ["team", T("Teams")], ["money", T("Money")]]
func _company_tab(farm, c: Dictionary) -> void:
	if _ctab == "orders": _orders(farm, c); return
	super(farm, c); if _ctab == "money": add(button(T("The accounts of farm and company"), open_money, "soft", 13))
func _company_key() -> String:
	var k := super(); var farm = main.farm; if not farm.s.co.own or typing(): return k
	if _ctab == "orders": return k + str(D.ABROAD_ORDER.map(func(r): return [farm.sells_to(r), farm.abroad_needs(r)])) + str([farm.s.co.orders.open.map(func(o): return [o.id, farm.order_groups(o).ok]), farm.s.co.orders.mine.map(func(o): return o.id)])
	return k + (str(best_moves().map(func(m): return [m.id, m.title, m.can])) + str(farm.home_run()) if _ctab == "now" else "")
func _company_today(farm, c: Dictionary) -> void:
	for si in c.sites: _alarms(farm, si, true)
	_box4([[T("Pigs"), func(): return num(farm.co_pigs())], [T("People"), func(): return num(farm.employees())], [T("Lately, a minute"), func(): return _signed(farm.co_profit()) if c.past else T("Too early")], [T("When all is full"), func(): return _signed(farm.co_sums(farm._shape()).net)]])
	if c.past.size() > 2: var g := Graph.new(GREEN, 58.0); add(g); say(T("Profit in each of the last %d minutes. Floors sell in groups of 1,000, so it jumps.") % c.past.size(), DIM, 13); _live.append(func(): g.plot(c.past.map(func(q): return q["in"] - q.out)))
	var list := best_moves().filter(func(m): return m.id != "ring" and m.no == ""); var now: Array = list.filter(func(m): return m.can); var soon: Array = list.filter(func(m): return not m.can)
	if now: head(T("You can do this now"))
	for m in now: _move_card(m)
	if soon: head(T("When the money is there"))
	for m in soon.slice(0, 4): _move_card(m)
	head(T("Autopilot")); switch(T("Run the company"), T("Builds what pays best, hires managers, treats ill floors, fights swine fever and opens new sites."), "company"); if farm.s.auto.company: say(T("It waits a little before it takes an order or puts something right, so you can always do it first."), DIM, 13)
	if farm.home_run(): var k := card(); add(k); _home_card(k)
	elif farm.why_not_hand_over() == "": add(button(T("Give the old farm a manager"), ask_home, "green", 14))
	var n := text("", 14, INK, false, true); head(T("So far")); add(n); _live.append(func(): n.text = T("%s pigs sold in %s, for %s after costs. You walked round a site %s.") % [num(c.n.sold), _count(c.n.groups, "group"), _signed(c.n["in"] - c.n.out), T("once") if c.n.visits == 1 else T("%d times") % c.n.visits] + (T(" You helped %d pigs yourself.") % c.n.helped if c.n.helped > 1 else ""))

# ---------------------------------------------------------------- orders
func _orders(farm, c: Dictionary) -> void:
	say(T("Big buyers pay more than the market when you send exactly what they want, on time. Live pigs stay in their own region. A site with a meat plant can send meat anywhere."), INK, 14)
	var o: Dictionary = c.orders; if o.mine: head(T("Your orders"))
	for q in o.mine:
		var k := card(LEAF); var v := col(4); k.add_child(v); add(k); v.add_child(text(T("%s pigs for %s") % [num(q.n), farm.order_name(q)], 16, INK, true, true)); v.add_child(text(D.ORDERS[q.k].wants, 13, DIM, false, true)); var g := Graph.new(GREEN, 8.0); v.add_child(g); var l := text("", 14, INK, false, true); v.add_child(l)
		_live.append(func(): var w: Dictionary = farm.order_groups(q); g.put(q.got / q.n); l.text = T("%s of %s sent, %s left. %s") % [num(q.got), num(q.n), clock(maxf(0.0, q.left)), T("On the way: %s") % _from_where(farm, w) if w.ok else T("You will be late. Every pig that is missing costs %s.") % cash(D.ORDER.fine)]; l.add_theme_color_override("font_color", INK if w.ok else Color("8a5520")))
	head(T("New orders")); if o.open.is_empty(): say(T("Nobody is asking for anything right now. The next order comes within two minutes.") if c.n.groups else T("Orders come once you have sold your first group of 1,000."), DIM, 14)
	for q in o.open: _order_card(farm, q)
	if o.n.done + o.n.missed: say(T("So far: %d order%s filled for %s extra, and %d missed.") % [o.n.done, "" if o.n.done == 1 else T("s"), cash(o.n.plus), o.n.missed], DIM, 13)
	_across(farm)
	head(T("Autopilot")); say(T("With autopilot, your sales team takes every order you can fill, after a short wait."), DIM, 13)
func _from_where(farm, w: Dictionary) -> String:
	var by := {}; for q in w.list: var n: String = farm.site_name(q.si); by[n] = by.get(n, 0) + 1
	return ", ".join(by.keys().map(func(n): return n if by[n] == 1 else T("%s, %d floors") % [n, by[n]]))
func _order_card(farm, q: Dictionary) -> void:
	var w: Dictionary = farm.order_groups(q); var k := card(); var v := col(4); k.add_child(v); add(k); v.add_child(text(D.SHOPS[q.shop], 16, INK, true, true)); v.add_child(text(T("%s: %s pigs from %s") % [D.ORDERS[q.k].name, num(q.n), D.REGIONS[q.reg].name], 14, INK, true, true)); v.add_child(text(D.ORDERS[q.k].wants, 13, DIM, false, true))
	v.add_child(text(T("%.1f%% above the market, about %s extra") % [q.plus * 100.0, cash(farm.order_worth(q))], 14, GREEN, true, true)); var l := text("", 13, DIM, false, true); v.add_child(l)
	_live.append(func(): var z: Dictionary = farm.order_groups(q); l.text = T("Within %s. You can do it in %s: %s.") % [clock(q.left), clock(z.secs), _from_where(farm, z)] if z.ok else T("Within %s. You do not have enough pigs for it in time.") % clock(q.left); l.add_theme_color_override("font_color", DIM if z.ok else Color("8a5520")))
	var h := row(6); v.add_child(h); var b := button(T("Take it"), func(): if ok(farm.take_order(q.id), "chime"): _again_soon(); _last = "", "main" if w.ok else "soft", 14); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b); h.add_child(button(T("No, thank you"), func(): farm.no_order(q.id); _again_soon(); _last = "", "soft", 13)); _live.append(func(): b.disabled = farm.why_not_order(q.id) != "")

# ---------------------------------------------------------------- more land, and pork across the sea
## The field next to a site: two more plots, on offer once the land you have is full.
func _more_land(farm, si, free: int) -> void:
	var why: String = farm.why_not_field(si.id); if free > 0: return
	var k := card(LEAF); var v := col(4); k.add_child(v); add(k); v.add_child(text(T("The field next door"), 16, INK, true, true))
	if why and why != T("Not enough money"): v.add_child(text(why + T("."), 13, DIM, false, true)); return
	v.add_child(text(T("Room for two more buildings. Neighbours of a big company ask a high price."), 13, DIM, false, true)); var b := button(T("Buy it, %s") % cash(farm.field_cost(si)), func(): if ok(farm.buy_field(si.id), "chime"): _again_soon(); _last = "", "main", 14); v.add_child(b); _live.append(func(): b.disabled = farm.why_not_field(si.id) != "")
func _across(farm) -> void:
	head(T("Across the sea")); say(T("Your own regions fill up. These markets buy pork too, and each has its own rule about swine fever."), DIM, 13)
	for r in D.ABROAD_ORDER:
		var q: Dictionary = D.ABROAD[r]; var on: bool = farm.sells_to(r); var k := card(LEAF if on else SOFT); var v := col(4); k.add_child(v); add(k); v.add_child(text(q.name, 16, INK, true, true)); v.add_child(text(T("Pays %d%% more than Zhejiang. %s") % [roundi((q.price - 1.0) * 100.0), q.text], 14, INK, false, true)); v.add_child(text(q.rule, 13, DIM, false, true))
		if on: var l := text("", 14, GREEN, true, true); v.add_child(l); _live.append(func(): l.text = _abroad_state(farm, r); l.add_theme_color_override("font_color", GREEN if farm.shut_for(r) <= 0.0 else Color("8a5520"))); continue
		for n in farm.abroad_needs(r): var h := row(8); v.add_child(h); var ic := Icon.new("tick" if n.ok else "dot", 17, GREEN if n.ok else DIM); ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(ic); h.add_child(text(n.text + ("" if n.ok or n.now == 0 else T(" (now %d)") % n.now), 14, DIM if n.ok else INK, not n.ok, true))
		var b := button(T("Start selling there, %s") % cash(q.cost), func(): if ok(farm.open_abroad(r), "chime"): _again_soon(); _last = "", "main", 14); v.add_child(b); _live.append(func(): b.disabled = farm.why_not_abroad(r) != "")
func _sea_signs(farm, f, want: Dictionary) -> void:
	for r in D.ABROAD_ORDER:
		var q: Dictionary = D.ABROAD[r]; var on: bool = farm.sells_to(r); var shut: float = farm.shut_for(r) if on else 0.0; var at: Vector3 = f.MAP + f.hexes(r) + Vector3(0, 0.6, 1.9)
		var words: String = T("%s: closed, %s") % [q.name, clock(shut)] if shut > 0.0 and shut < D.FEVER_FREE else T("%s: closed") % q.name if shut > 0.0 else T("%s: %s a minute") % [q.name, num(farm._loads.get(r, 0.0))] if on else T("%s: %s") % [q.name, cash(q.cost)]
		want[r] = ["isolate" if shut > 0.0 else "company" if on else "money", words, Color("d5705c") if shut > 0.0 else Color("97bd98") if on else Color("e3ae45") if farm.why_not_abroad(r) == "" else Color("c9d2d8"), at, open_orders, q.rule]
func _abroad_state(farm, r: String) -> String:
	var shut: float = farm.shut_for(r); if shut > 0.0: return T("Closed: anybody can walk into your sites") if farm.s.co.rules.entry == "open" else T("Closed after swine fever. It opens again in %s") % clock(shut)
	var out: String = T("%s pigs a minute go there now, %s so far.") % [num(farm._loads.get(r, 0.0)), num(farm.s.co.sent.get(r, 0.0))]; var wait: Array = farm.s.co.sites.filter(func(si): return farm.shut_for(r, si) > 0.0)
	return out + (T(" %s has to wait after swine fever.") % farm.site_name(wait[0]) if wait else "")

# ---------------------------------------------------------------- a building moves, grows or shrinks
func _shape_row(id: int) -> void:
	var farm = main.farm; var r = farm.room(id); if r == null: return
	var h := row(6); add(h)
	for q in [["move", T("Move it, %s") % cash(farm.move_cost(r))], ["size", T("Change its size")]]: var b := button(q[1], func(): close(); main.set_tool(q[0], str(id)), "soft", 14); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.tooltip_text = lines(T("Pick it up with everything inside, and put it down somewhere else.") if q[0] == "move" else T("Pull its sides to make it bigger or smaller. The pigs stay inside.")); h.add_child(b)
	_box.move_child(h, mini(1, _box.get_child_count() - 1))
func open_room(id: int) -> void:
	super(id); if main.farm.room(id) == null: return
	_more(_shape_row.bind(id), func(): var r = main.farm.room(id); return "gone" if r == null else str(farm_shape(r)))
func farm_shape(r) -> Array: return [r.x, r.y, r.w, r.h, r.level]
func open_build() -> void:
	super(); _more(func():
		var h := row(6); add(h); for q in [["move", T("Move a building")], ["size", T("Change its size")]]: var b := button(q[1], func(): close(); main.set_tool(q[0]), "soft", 14); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
		_box.move_child(h, 0), func(): return "")
func _unit_shape(sid: int, uid: int) -> void:
	var farm = main.farm; var si = farm.site(sid); var u = farm.unit(si, uid) if si else null; if u == null or u.plot < 0: return
	head(T("Move it to another plot")); var h := row(6); add(h)
	for p in farm.plots(si):
		if p > 0 and p % 4 == 0: h = row(6); add(h)
		var o = farm._on_plot(si, p); var b := button(T("Plot %d") % (p + 1), func(): if ok(farm.move_unit(sid, uid, p), "build"): _last = "", "on" if p == u.plot else "soft", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
		b.tooltip_text = lines(T("It stands here now") if p == u.plot else (T("Free. Moving costs %s") if o == null else T("The two buildings change places, for %s")) % cash(farm.unit_move_cost(sid, uid, p))); if p != u.plot: _live.append(func(): b.disabled = farm.why_not_move_unit(sid, uid, p) != "")
	var free := 0; var taken := 0
	for p in farm.plots(si):
		if p == u.plot: continue
		if farm._on_plot(si, p) == null: free = farm.unit_move_cost(sid, uid, p)
		else: taken = maxi(taken, farm.unit_move_cost(sid, uid, p))
	say((T("To a free plot: %s.") % cash(free) if free else "") + (" " if free and taken else "") + (T("Two buildings change places: up to %s.") % cash(taken) if taken else ""), DIM, 13)
	if u.kind == "tower" and u.floors.size() > 1: var b := button(T("Take off the top floor, +%s") % cash(farm.floor_back()), func(): if ok(farm.drop_floor(sid, uid), "build"): _last = "", "soft", 13); add(b); var l := text("", 13, Color("8a5520"), false, true); add(l); _live.append(func(): var why: String = farm.why_not_drop_floor(sid, uid); b.disabled = why != ""; l.visible = why != ""; l.text = why)

# ---------------------------------------------------------------- one group of 1,000
func _plan_words(farm, si, f: Dictionary) -> String: var p: Dictionary = farm.plan_of(si, f); return "%s · %s · %s" % [D.GROUP[p.feed].name, D.GROUP[p.room].name, T("%d kg") % p.to]
func _floor_card(farm, si, u, i: int) -> void:
	super(farm, si, u, i); var f: Dictionary = u.floors[i]; if f.known or si.lock: return
	var v: VBoxContainer = _box.get_child(-1).get_child(0); var o = farm.my_order(f.get("for", 0))
	if f.use == "fat": v.add_child(text(_plan_words(farm, si, f) + (T(". For %s") % D.SHOPS[o.shop] if o else ""), 13, GREEN if o else DIM, false, true))
	var h := row(6); v.add_child(h); if f.use == "fat": h.add_child(button(T("Plan this group"), open_batch.bind(si.id, u.id, i), "soft", 13))
	if u.kind != "farmers": var b := button(T("Walk in"), walk.bind(si.id, u.id, i), "soft", 13); h.add_child(b); _live.append(func(): var n: int = farm.floor_finds(u, i).size(); b.text = T("Walk in: %d need you") % n if n > 1 else T("Walk in: 1 needs you") if n == 1 else T("Walk in"))
func open_unit(sid: int, uid: int) -> void:
	super(sid, uid); _more(_unit_shape.bind(sid, uid), func(): var u = main.farm.unit(main.farm.site(sid), uid) if main.farm.site(sid) else null; return str([u.plot, u.floors.map(func(f): return [f.get("plan", {}), f.get("for", 0)])]) if u else "")
func open_batch(sid: int, uid: int, i: int) -> void:
	var farm = main.farm; var gone := func() -> bool: var a = farm.site(sid); var b = farm.unit(a, uid) if a else null; return b == null or i >= b.floors.size() or b.floors[i].use == "mums"
	if gone.call(): return
	_open(T("%s: %s") % [farm.site_name(farm.site(sid)), farm.floor_name(farm.site(sid), farm.unit(farm.site(sid), uid), i)], func():
		if gone.call(): say(T("No group to sell here right now")); return
		var si = farm.site(sid); var u = farm.unit(si, uid); var f: Dictionary = u.floors[i]; var c := card(LEAF); var v := col(4); c.add_child(v); add(c); var l := text("", 16, INK, true, true); v.add_child(l); var m := text("", 14, INK, false, true); v.add_child(m)
		_live.append(func():
			if gone.call(): return
			var x: Dictionary = farm.group_forecast(si, u, f, {}, false); l.text = _floor_state(farm, si, u, f); m.text = T("With this plan it leaves about %s after all costs. %d%% of the pigs are the same size.") % [cash(x.net), roundi(farm.evenness(f) * 100.0)] if f.st == "grow" else T("With this plan the next group leaves about %s after all costs.") % cash(farm.group_forecast(si, u, farm._new_floor().merged({"plan": farm.plan_of(si, f)}), {}, false).net))
		var o = farm.my_order(f.get("for", 0)); if o: v.add_child(text(T("It is meant for %s: %s") % [D.SHOPS[o.shop], D.ORDERS[o.k].wants], 13, GREEN, false, true))
		if f.st == "grow":
			var h := row(6); add(h); var s := button("", func(): if ok(farm.sell_group(sid, uid, i), "coin"): _last = "", "main", 14); s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(s); var w := button("", func(): ok(farm.hold_group(sid, uid, i, not f.get("hold", false)), "click"); _last = "", "soft", 14); w.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(w)
			_live.append(func(): if not gone.call(): s.disabled = farm.why_not_sell_group(sid, uid, i) != ""; s.text = T("Sell them now") if f.kg >= 85.0 else T("Too light to sell"); w.text = T("Sell at %d kg after all") % farm.plan_of(si, f).to if f.get("hold", false) else T("Keep them until I say so"))
			if f.get("hold", false): say(T("They stay until you sell them, or until they weigh %d kg. The price now: $%.2f/kg.") % [int(D.GROUP_MOST), farm.s.market.price], Color("8a5520"), 13)
		var p: Dictionary = farm.plan_of(si, f)
		for q in [["feed", T("What they eat")], ["room", T("How many share a floor")], ["to", T("How heavy they get")]]:
			head(q[1]); var why: String = farm.why_not_plan(sid, uid, i, q[0], 999)
			add(choice(D.GROUP_PICKS[q[0]].map(func(k): return [k, D.GROUP[k].name if q[0] != "to" else T("%d kg") % k]), p[q[0]], func(k): ok(farm.set_group(sid, uid, i, q[0], k), "click"); _last = ""))
			say(why if why and q[0] == "room" else D.GROUP[p[q[0]]].text if q[0] != "to" else {100: T("Soon out again. Restaurants roast pigs whole, but the market pays less for light ones."), 115: T("What most buyers want."), 130: T("Takes longer, and eats more for every kilo. Good for sausage, above all where people cure their own meat.")}.get(int(p.to), ""), Color("8a5520") if why and q[0] == "room" else DIM, 13)
		head(T("Use it again")); var h := row(6); add(h)
		for q in [[T("On this whole site"), sid], [T("On every site"), 0]]: var b := button(q[0], func(): farm.set_site_plan(q[1], farm.plan_of(si, f)); main.sound.play("chime"); note(T("New groups are raised this way from now on")), "soft", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
		if farm.s.auto.company: say(T("On autopilot, your managers choose what pays best for every new group. A group you change stays as you want it."), DIM, 13)
		add(button(T("The whole building"), open_unit.bind(sid, uid), "soft", 13)),
	func():
		if gone.call(): return "gone"
		var f: Dictionary = farm.unit(farm.site(sid), uid).floors[i]; return str([farm.plan_of(farm.site(sid), f), f.st, f.get("hold", false), f.get("for", 0), f.kg >= 85.0]))

# ---------------------------------------------------------------- walking onto a floor
func walk(sid: int, uid: int, i: int) -> void:
	var farm = main.farm; var si = farm.site(sid); var u = farm.unit(si, uid) if si else null; if u == null or i < 0 or i >= u.floors.size() or u.kind == "farmers": return
	if _panel.visible: close()
	main.walk(sid, uid, i); farm.s.co.n.walks += 1; _firm_card.set_meta("k", ""); farm.visit(sid)
func step_out() -> void: main.step_out(); _firm_card.set_meta("k", ""); if _panel.visible: close()
func _draw_firm_card() -> void:
	var farm = main.farm; var si = farm.site(main.firm.sid) if main.firm.place == "site" else null; var at := _inside(); var u = farm.unit(si, at.unit) if at and si else null
	if at and (u == null or at.floor >= u.floors.size()): main.step_out(); at = {}
	var c: Dictionary = farm.s.co; var finds: int = farm.floor_finds(u, at.floor).size() if at else 0
	var k := "%s %s %s %s %d %s" % [main.firm.place, main.firm.sid, at, si.found.size() if si else 0, finds, int(farm.s.t / 2.0)]; if _firm_card.get_meta("k", "") == k: return
	_firm_card.set_meta("k", k); for o in _firm_card.get_children(): _firm_card.remove_child(o); o.queue_free()
	var v := col(4); _firm_card.add_child(v)
	if at:
		var f: Dictionary = u.floors[at.floor]; v.add_child(text(farm.floor_name(si, u, at.floor), 18, INK, true)); v.add_child(text(T("%s pigs. %s.") % [num(f.n), _floor_state(farm, si, u, f)], 14, DIM, false, true))
		if f.use == "fat": v.add_child(text(_plan_words(farm, si, f), 13, DIM, false, true))
		if f.use == "fat" and f.st == "grow": v.add_child(text(T("%d%% of them are the same size") % roundi(farm.evenness(f) * 100.0), 13, DIM, false, true))
		v.add_child(text(T("%d pigs here need somebody. Click their signs.") % finds if finds > 1 else T("One pig here needs somebody. Click its sign.") if finds else T("Everybody is fine here. Click any pig to say hello."), 14, Color("8a5520") if finds else GREEN, true, true))
		var h := row(6); v.add_child(h); if u.floors.size() > 1: for q in [[T("Up"), at.floor + 1], [T("Down"), at.floor - 1]]: var b := button(q[0], walk.bind(si.id, u.id, q[1]), "soft", 13); b.disabled = q[1] < 0 or q[1] >= u.floors.size(); h.add_child(b)
		if f.use == "fat": h.add_child(button(T("Plan this group"), open_batch.bind(si.id, u.id, at.floor), "soft", 13))
		v.add_child(button(T("Step outside"), step_out, "main", 13)); _firm_card.reset_size.call_deferred(); return
	if si:
		v.add_child(text(T("%s site") % farm.site_name(si), 18, INK, true)); v.add_child(text(T("%s pigs, and %d of %d people. The team is %s.") % [num(farm.site_pigs(si)), roundi(si.crew), farm.crew_wanted(si), _mood(si.mood)] if farm.crew_wanted(si) else T("The builders are at work.") if si.units else T("Nothing stands here yet. Choose what to build."), 14, DIM, false, true)); v.add_child(text(T("Run by %s") % si.mgr.name if si.mgr else T("Nobody runs this site yet"), 14, DIM if si.mgr else Color("8a5520"), false, true))
	else: v.add_child(text(c.name, 18, INK, true, true)); v.add_child(text(T("%s pigs on %s, and %s people.") % [num(farm.co_pigs()), _count(c.sites.size(), "site"), num(farm.employees())], 14, DIM, false, true))
	var h := row(6); v.add_child(h)
	if si:
		for q in [[T("Manage this site"), open_site.bind(si.id)], [T("Walk in"), _walk_best.bind(si.id)]]: var b := button(q[0], q[1], "soft", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b); if q[0] == T("Walk in"): b.disabled = not si.units.any(func(x): return x.kind in ["tower", "barns"] and x.floors)
	else: var b := button(T("Company"), open_company, "soft", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
	_firm_card.reset_size.call_deferred()
## The floor of this site where most pigs need somebody.
func _walk_best(sid: int) -> void:
	var farm = main.farm; var top := []; var most := -1
	for u in farm.site(sid).units: if u.kind in ["tower", "barns"]: for i in u.floors.size(): var n: int = farm.floor_finds(u, i).size(); if n > most: most = n; top = [u.id, i]
	if top: walk(sid, top[0], top[1])
## What you see when you stand next to one pig.
func open_mate(sid: int, uid: int, i: int, k: int) -> void:
	var farm = main.farm; var si = farm.site(sid); var u = farm.unit(si, uid); if u == null or i >= u.floors.size(): return
	var hit: Array = farm.floor_finds(u, i).filter(func(q): return q.k == k); if hit: open_find(sid, uid, i, hit[0].kind, k); return
	var f: Dictionary = u.floors[i]; var breed: String = si.breed if si.breed != "cross" else D.CROSS.look; var kg: float = (190.0 if f.use == "mums" else f.kg) * (0.96 + 0.01 * (k * 7 % 9)); var tag: int = (uid * 131 + i * 977 + f.groups * 53 + k * 29) % 9000 + 1000
	_open(T("Pig %d") % tag, func():
		var h := row(10); add(h); h.add_child(face(breed, 110)); var v := col(3); h.add_child(v); v.add_child(text(farm.co_breed(si.breed).name, 16, INK, true, true)); v.add_child(text(T("About %d kg") % roundi(kg), 14, INK)); v.add_child(text(T("Ill, like the whole floor") if f.known or f.ill and f.ill.seen else T("Healthy, and curious"), 14, RED if f.known or f.ill and f.ill.seen else GREEN, false, true))
		say([T("It chews on your boot. It likes your boot."), T("It looks at you, then at the trough, then at you."), T("It has found the one warm spot on the floor."), T("It runs a lap around the pen, for no reason at all."), T("It is asleep, and it is dreaming of maize.")][k % 5], INK, 14)
		add(button(T("Scratch it behind the ears"), func(): main.sound.play("grunt", -2.0); si.mood = minf(1.0, si.mood + 0.002); pop(T("Oink"), main.firm.pig_place(uid, i, k), Color("e6c3bb")), "main", 14)); if f.use == "fat": add(button(T("Plan this group"), open_batch.bind(sid, uid, i), "soft", 13)), func(): return "%s" % [f.known])
static var FIND_WORDS := {"small": ["This one stays small", "It weighs much less than the others. The strong ones push it away from the trough."], "cough": ["This one coughs", "Nobody has reported anything yet. In a day or two the whole floor could have it."], "birth": ["She is giving birth", "The night shift is at the other end of the floor."]}
func open_find(sid: int, uid: int, i: int, kind: String, k: int) -> void:
	var farm = main.farm; var here := func() -> bool: var a = farm.site(sid); var b = farm.unit(a, uid) if a else null; return b != null and i < b.floors.size() and farm.floor_finds(b, i).any(func(q): return q.kind == kind and q.k == k)
	_open(FIND_WORDS[kind][0], func():
		if not here.call(): say(T("Your team was faster"), INK, 15); add(button(T("Back to the floor"), close, "soft", 14)); return
		var si = farm.site(sid); var h := row(10); add(h); h.add_child(face(si.breed if si.breed != "cross" else D.CROSS.look, 110)); h.add_child(text(FIND_WORDS[kind][1], 15, INK, false, true))
		for q in farm.find_options(sid, uid, i, kind):
			var b := button(q.text, func(): if ok(farm.help_find(sid, uid, i, kind, k, q.key), "chime"): close(), "main" if q.key in ["pen", "you"] else "soft", 14); b.disabled = q.why != ""; add(b); say(q.why if q.why else q.note, Color("8a5520") if q.why else DIM, 13),
	func(): return "%s %s" % [here.call(), farm.find_options(sid, uid, i, kind).map(func(q): return q.why) if here.call() else ""])
func open_odd(sid: int, i: int) -> void:
	var farm = main.farm; var there := func() -> bool: return farm.site(sid) != null and i in farm.site(sid).found
	_open(T("Something is not right"), func():
		if not there.call(): say(T("It has been put right"), GREEN, 15); return
		say(D.ODD[i], INK, 16); say(T("Until somebody puts it right, everything here is 2% slower and illness comes 10% more often."), DIM, 13); var busy: Dictionary = farm.site(sid).get("fixing", {})
		if busy.has(str(i)): var l := text("", 14, GREEN, true, true); add(l); _live.append(func(): l.text = T("Your team is at it, %s left") % clock(maxf(0.0, busy.get(str(i), 0.0)))); return
		var a := button(T("Show the team how"), func(): if ok(farm.teach_odd(sid, i), "hammer"): _last = "", "main", 14); a.disabled = not busy.is_empty(); add(a); say(T("Your team is still busy with the last one") if busy else T("Takes %d seconds and costs nothing. They know how next time.") % int(D.FLOOR_HELP.teach), DIM, 13)
		var b := button(T("Call a firm, %s") % cash(D.ODD_COST), func(): if ok(farm.pay_odd(sid, i), "hammer"): close(), "soft", 14); b.disabled = farm.s.money < D.ODD_COST; add(b); say(T("Done at once."), DIM, 13),
	func(): return "%s %s" % [there.call(), farm.site(sid).get("fixing", {}).keys()])
func _round(id: int) -> void:
	var new: Array = main.farm.visit(id); if new: radio(D.ODD[new[0]]); _again_soon()
const ODD_AT := [Vector3(-3.0, 3.1, 17.0), Vector3(10.0, 1.6, 17.6), Vector3(31.0, 1.6, 17.6), Vector3(52.0, 1.6, 17.6)]
func _draw_signs() -> void:
	super(); var want := {}; var farm = main.farm; var at := _inside(); var f = main.firm; var si = farm.site(f.sid) if f.place == "site" else null
	if at and f.units.has(at.unit):
		for k in _cpins: _cpins[k].visible = false
		var u = farm.unit(si, at.unit)
		if u and at.floor < u.floors.size():
			for q in farm.floor_finds(u, at.floor): want["%s%d" % [q.kind, q.k]] = [{"small": "feed", "cough": "treat", "birth": "birth"}[q.kind], {"small": T("Too small"), "cough": T("Coughs"), "birth": T("Birth")}[q.kind], {"small": Color("e3ae45"), "cough": Color("cf7a66"), "birth": Color("d98f8a")}[q.kind], f.pig_place(at.unit, at.floor, q.k) + Vector3(0, 0.55, 0), open_find.bind(si.id, u.id, at.floor, q.kind, q.k), FIND_WORDS[q.kind][1]]
	elif si and _away():
		if _cpins.has("odd"): _cpins.odd.visible = false
		for i in mini(4, si.found.size()): var n: int = si.found[i]; var busy: bool = si.get("fixing", {}).has(str(n)); want["odd%d" % n] = ["mend" if busy else "look", T("Being fixed") if busy else T("Look here"), Color("c9d2d8") if busy else Color("e3ae45"), f.SITE + ODD_AT[i], open_odd.bind(si.id, n), D.ODD[n]]
	for k in _fpins.keys(): if not want.has(k): _fpins[k].queue_free(); _fpins.erase(k)
	var s := 0.92
	for k in want:
		var q: Array = want[k]; if _fpins.has(k) and _fpins[k].kind != q[0]: _fpins[k].queue_free(); _fpins.erase(k)
		if not _fpins.has(k): var made := Sign.new(q[0], q[1], q[2], bold); _marks.add_child(made); _fpins[k] = made
		var p = _fpins[k]; p.say(q[1]); p.tapped = func(): main.sound.play("click"); q[4].call()
		p.tooltip_text = lines(q[5]); p.visible = not main.cam.is_position_behind(q[3]); p.scale = Vector2(s, s); p.position = main.cam.unproject_position(q[3]) - Vector2(p.size.x / 2.0, 42) * s

# ---------------------------------------------------------------- autopilot
func open_auto() -> void:
	if not main.farm.home_run() or not _firm_view(): super(); return
	_open(T("Autopilot"), func():
		say(T("Choose what your company does by itself. You can always do it first."), INK, 14)
		switch(T("Run the company"), T("Builds what pays best, plans every group, takes orders, treats ill floors, fights swine fever and opens new sites."), "company"); switch(T("Deal with rivals"), T("Bids for orders and land, and answers what other companies want."), "rivals"); switch(T("Answer the telephone"), T("Says yes when it is worth it, and never spends much."), "calls")
		var k := card(); add(k); _home_card(k), func(): return str([main.farm.s.auto, main.farm.home_run()]))

# ---------------------------------------------------------------- once, for a farm that already has a company
func whats_new_move() -> void:
	_dialog(T("Nothing stands still any more"), [T("Click a pen or a barn to move it, turn it, or change its size. The pigs inside come along."), T("A company grows up too: the old farm can get a manager, you can walk onto every floor, and pork can go across the sea.")], [[T("Got it"), func(): pass]])
func whats_new_firm() -> void:
	var farm = main.farm
	_dialog(T("Your company comes first now"), [T("Give the old farm a manager, and it runs by itself. Your screen then shows the whole company, with next steps, orders and goals of its own. You can visit the farm, or take it back, whenever you like."), T("Walk onto any floor, click any pig, and choose what every group of 1,000 eats and when it is sold."),
		T("Every plot full? Buy the field next to a site, or sell your pork across the sea."), T("Every building can move and change its size now, with the pigs inside.")],
		[[T("Give it a manager"), func(): if ok(farm.hand_over(), "chime"): _again_soon(); see(biggest()), "green"], [T("Later"), func(): farm.s.co.home.asked = true, "soft"]])
