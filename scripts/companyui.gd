extends "res://scripts/plantui.gd"
## The pig company's menus: founding it, what to do next, every site and floor, the teams and their rules, money, and the map.
const BLUSH := Color("f3d3cb")
var _ctab := "now"
var _marks: Control              # signs over sites and the map
var _cpins := {}
var _firm_card: PanelContainer
var _places: HFlowContainer
var _round_t := 0.0

static func num(n: float) -> String:
	var a := str(absi(roundi(n))); var o := ""
	while a.length() > 3: o = "," + a.right(3) + o; a = a.left(a.length() - 3)
	return ("-" if n < -0.5 else "") + a + o

func _make_hud() -> void:
	super()
	_marks = Control.new(); _marks.set_anchors_preset(Control.PRESET_FULL_RECT); _marks.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(_marks); _root.move_child(_marks, 1)
	_firm_card = card(PAPER, 14, 14, 11); _firm_card.custom_minimum_size.x = 300; _firm_card.visible = false; _side.add_child(_firm_card)
	_places = HFlowContainer.new(); _places.add_theme_constant_override("h_separation", 6); _places.add_theme_constant_override("v_separation", 6); _places.mouse_filter = Control.MOUSE_FILTER_IGNORE; _places.position = Vector2(330, 90); _places.visible = false; _root.add_child(_places)
func _away() -> bool: return main.firm.place != "farm"
func _process(dt: float) -> void:
	super(dt); var on: bool = main.playing; _signs.visible = on and not _away(); _marks.visible = on and _away(); _places.visible = on and main.farm.s.co.own; _legend.position.y = 98.0 + _places.get_child(-1).position.y + 34.0 if _places.visible and _places.get_child_count() else 90.0
	if on and main.firm.place == "site" and not main.paused:
		_round_t -= dt
		if _round_t <= 0.0: _round_t = 3.0; _round(main.firm.sid)
func refresh() -> void:
	super(); var farm = main.farm; var c: Dictionary = farm.s.co
	_hud.dot_company.visible = (not c.own and farm.why_not_company() == "" and not farm.s.tips.has("company_seen")) or c.fever.get("known", false) or (c.own and not farm.s.auto.company and c.sites.any(func(si): return si.units and si.mgr.is_empty()))
	if c.own: _draw_places(c)
	_firm_card.visible = _away(); if _away(): _draw_firm_card()
func _draw_order() -> void: super(); if _away(): _order.visible = false
func _draw_next() -> void: super(); if _away(): _next.visible = false
func pop(t: String, where: Vector3, c: Color) -> void:
	if (where.z > 200.0) != _away(): return
	var was := _signs; if _away(): _signs = _marks
	super(t, where, c); _signs = was
func _there() -> bool: return not _away() and super()
func _go(there: bool) -> void: main.back(); super(there)

# ---------------------------------------------------------------- going places
func see(id: int, menu := false) -> void:
	main.go("site", id); _round_t = 1.2; _firm_card.set_meta("k", "")
	if menu: open_site(id)
	elif _panel.visible: close()
func see_map() -> void: main.go("map"); _firm_card.set_meta("k", ""); if _panel.visible: close()
## You walk through the site. What the report leaves out, you see now.
func _round(id: int) -> void:
	var farm = main.farm; var new: Array = farm.visit(id); if new.is_empty(): return
	if farm.s.auto.company: note(T("%s You have it put right") % D.ODD[new[0]]); farm.fix_odd(id); return
	offer(D.ODD[new[0]], T("Put it right, %s") % cash(farm.site(id).found.size() * D.ODD_COST), func(): ok(farm.fix_odd(id), "chime"))
func _draw_places(c: Dictionary) -> void:
	var f = main.firm; var wide: float = get_viewport().get_visible_rect().size.x - 330.0 - (412.0 if _panel.visible else 16.0); _places.size = Vector2(wide, 40)
	var k := "%s %s %s %s %s %s" % [f.place, f.sid, _there(), c.sites.map(func(si): return [si.id, si.lock]), main.farm.s.plant.own, main.farm.home_run()]; if _places.get_meta("k", "") == k: return
	_places.set_meta("k", k); for o in _places.get_children(): _places.remove_child(o); o.queue_free()
	var list := [[T("Farm"), f.place == "farm" and not _there(), func(): _go(false), false]]; if main.farm.s.plant.own: list.append([T("Factory"), _there(), func(): _go(true), false])
	for si in c.sites: list.append([main.farm.site_name(si), f.place == "site" and f.sid == si.id, func(): see(si.id), si.lock])
	if main.farm.home_run(): list = [[T("Map"), f.place == "map", see_map, false]] + list.slice(1) + [[T("Old farm"), list[0][1], list[0][2], false]]
	else: list.append([T("Map"), f.place == "map", see_map, false])
	for q in list:
		var b := button(q[0], func(): q[2].call(); refresh(), "soft", 14); b.custom_minimum_size.y = 34; var bg: Color = PINK if q[1] else Color("8a3a36") if q[3] else PLUM
		for st in [["normal", bg], ["hover", bg.lightened(0.14)], ["pressed", bg.darkened(0.12)]]: b.add_theme_stylebox_override(st[0], sb(st[1], 11, 13, 5))
		for n in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(n, INK if q[1] else PAPER)
		_places.add_child(b)
func _mood(m: float) -> String: return T("happy") if m > 0.75 else T("content") if m > 0.55 else T("grumbling") if m > 0.38 else T("miserable")
## The card at the left while you look at a site or the map.
func _draw_firm_card() -> void:
	var farm = main.farm; var c: Dictionary = farm.s.co; var f = main.firm; var si = farm.site(f.sid) if f.place == "site" else null; var all: Array = farm.co_options(); var best: Array = all.filter(func(q): return si == null or (q.arg is Array and q.arg[0] == si.id) or (q.arg is int and q.arg == si.id)); var q = best[0] if best and best[0].rank < 60.0 else {}
	var k := "%s %s %s %s %s %s %s %s" % [f.place, f.sid, q.get("text", ""), q.get("can", false), farm.s.auto.company, si.found.size() if si else 0, c.fever.get("known", false), int(farm.s.t / 2.0)]; if _firm_card.get_meta("k", "") == k: return
	_firm_card.set_meta("k", k); for o in _firm_card.get_children(): _firm_card.remove_child(o); o.queue_free()
	var v := col(4); _firm_card.add_child(v)
	if si:
		v.add_child(text(T("%s site") % farm.site_name(si), 18, INK, true)); v.add_child(text(T("%s pigs, and %d of %d people. The team is %s.") % [num(farm.site_pigs(si)), roundi(si.crew), farm.crew_wanted(si), _mood(si.mood)] if farm.crew_wanted(si) else T("The builders are at work.") if si.units else T("Nothing stands here yet. Choose what to build."), 14, DIM, false, true)); v.add_child(text(T("Run by %s") % si.mgr.name if si.mgr else T("Nobody runs this site yet"), 14, DIM if si.mgr else Color("8a5520"), false, true))
	else: v.add_child(text(c.name, 18, INK, true, true)); v.add_child(text(T("%s pigs on %s, and %s people. %s") % [num(farm.co_pigs()), _count(c.sites.size(), "site"), num(farm.employees()), (T("Lately it made %s a minute.") % cash(farm.co_profit()) if farm.co_profit() >= 0.0 else T("Lately it lost %s a minute.") % cash(-farm.co_profit())) if c.past else T("It has not sold anything yet.")], 14, DIM, false, true))
	if q: _idea(v, q, false)
	var h := row(6); v.add_child(h)
	if si: var b := button(T("Manage this site"), func(): open_site(si.id), "soft", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
	var o := button(T("Company"), open_company, "soft", 13); o.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(o); _firm_card.reset_size.call_deferred()
func _soon(mins: float) -> String:
	if mins > 90.0: return T("Pays for itself slowly")
	return T("Pays for itself in about %s") % (T("a minute") if mins < 1.6 else T("%d minutes") % roundi(mins))
## One thing worth doing, with the button that does it.
func _idea(v: VBoxContainer, q: Dictionary, small: bool) -> void:
	v.add_child(text(q.text, 15 if small else 16, INK, true, true)); v.add_child(text(T("%s. %s.") % [q.why, _soon(q.mins)] if q.kind != "chief" else T("%s.") % q.why, 13, DIM, false, true))
	if main.farm.s.auto.company: v.add_child(text(T("Autopilot does this once there is money to spare."), 13, GREEN, false, true)); return
	var b := button(T("Choose someone") if q.kind == "chief" else T("Do it, %s") % cash(q.cost), func():
		if q.kind == "chief": open_chief(q.arg); return
		if ok(main.farm.do_option(q), "build"): _firm_card.set_meta("k", ""), "soft" if small else "main", 13); b.disabled = main.farm.s.money < q.cost; v.add_child(b)

# ---------------------------------------------------------------- the Company menu
func open_company() -> void:
	main.farm.s.tips.company_seen = true
	_open(T("Pig company"), func():
		var farm = main.farm; var c: Dictionary = farm.s.co
		if not c.own: _founding(farm); return
		var tabs := row(5); add(tabs)
		for t in _tabs(): var b := button(t[1], func(): _ctab = t[0]; main.sound.play("click"); _redraw(), "on" if _ctab == t[0] else "soft", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tabs.add_child(b)
		_company_tab(farm, c),
	func(): return _company_key())
func _tabs() -> Array: return [["now", T("Today")], ["sites", T("Sites")], ["team", T("Teams")], ["money", T("Money")]]
func _company_tab(farm, c: Dictionary) -> void:
	match _ctab:
		"sites": _sites(farm, c)
		"team": _teams(farm, c)
		"money": _bank(farm, c)
		_: _company_today(farm, c)
func _company_key() -> String:
	if typing(): return _last
	var farm = main.farm; var c: Dictionary = farm.s.co; if not c.own: return T("no %s %s %s") % [farm.why_not_company(), farm.s.auto.company, farm.firm_open()]
	return "%s %s %s %s %s %s %s %s %s %s" % [_ctab, c.hq, c.name, c.dept, c.rules, c.loan, c.listed, c.ahead.is_empty(), farm.s.auto.company, farm.s.grade] + str(c.sites.map(func(si): return [si.id, si.units.size(), si.lock, si.mgr.get("name", ""), si.found.size(), farm.treat_cost(si) > 0.0])) + (str(farm.co_options().slice(0, 4).map(func(q): return [q.text, q.can])) if _ctab == "now" else "")
func _founding(farm) -> void:
	say(T("Grow past one farm: six-storey pig buildings, sites all over the country, and thousands of people who work for you."), INK, 15); var why: String = farm.why_not_company()
	if not farm.firm_open(): var c := card(WARM); var v := col(4); c.add_child(v); v.add_child(text(T("Not yet"), 17, INK, true)); v.add_child(text(why + T(". Investors want to see a farm that works."), 14, INK, false, true)); v.add_child(button(T("Show the permits"), func(): call("open_grow", "permits"), "green", 14)); add(c); return
	var c := card(LEAF); var v := col(7); c.add_child(v); v.add_child(text(T("Found your company"), 18, INK, true)); v.add_child(text(T("You get a head office with %d people, and a building site in Zhejiang with room for four large buildings.") % D.HQ[0].staff, 14, DIM, false, true)); v.add_child(text(T("What is it called?"), 14, INK, true)); var e := _field(T("%s Group") % farm.brand(), func(_t): pass); v.add_child(e)
	var b := button(T("Found it, %s") % cash(D.HQ[0].cost), func(): if ok(farm.found_company(e.text), "chime"): see(farm.s.co.sites[0].id), "green", 16); v.add_child(b); _live.append(func(): b.disabled = farm.s.money < D.HQ[0].cost); add(c)
	head(T("What comes after that")); for l in [T("Your first six-storey building costs %s, with one floor. Every further floor holds 1,000 more pigs.") % cash(farm.unit_cost("tower")), T("The bank lends a new company up to %s.") % cash(D.CO_LOAN.base), T("Your farm and your factory go on as before.")]: say(l, INK, 14)
	switch(T("Let autopilot do it"), T("Founds the company once there is money to spare, and then builds and runs it."), "company")
func _field(t: String, done: Callable) -> LineEdit:
	var e := LineEdit.new(); e.text = t; e.max_length = 22; e.add_theme_font_size_override("font_size", 18); e.add_theme_color_override("font_color", INK); e.add_theme_color_override("caret_color", INK)
	for st in ["normal", "focus"]: var o := sb(Color("ffffff"), 10, 12, 8); o.set_border_width_all(2); o.border_color = Color("cfd2ce") if st == "normal" else YEL; e.add_theme_stylebox_override(st, o)
	e.text_submitted.connect(func(x): done.call(x); e.release_focus()); e.focus_exited.connect(func(): done.call(e.text)); return e
func _box4(list: Array) -> void:
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); g.size_flags_horizontal = Control.SIZE_EXPAND_FILL; add(g)
	for q in list: var k := card(SOFT, 12, 12, 9); var t := col(0); k.add_child(t); var n := text("", 21, INK, true); t.add_child(n); t.add_child(text(q[0], 13, DIM)); g.add_child(k); _live.append(func(): n.text = q[1].call())
func _company_today(farm, c: Dictionary) -> void:
	for si in c.sites: _alarms(farm, si, true)
	_box4([[T("Pigs"), func(): return num(farm.co_pigs())], [T("People"), func(): return num(farm.employees())], [T("Lately, a minute"), func(): return _signed(farm.co_profit()) if c.past else T("Too early")], [T("When all is full"), func(): return _signed(farm.co_sums(farm._shape()).net)]])
	if c.past.size() > 2: var g := Graph.new(GREEN, 58.0); add(g); say(T("Profit in each of the last %d minutes. Floors sell in groups of 1,000, so it jumps.") % c.past.size(), DIM, 13); _live.append(func(): g.plot(c.past.map(func(q): return q["in"] - q.out)))
	var list: Array = farm.co_options()
	if list:
		head(T("Best next step")); var k := card(LEAF); var v := col(5); k.add_child(v); _idea(v, list[0], false); add(k)
		var more: Array = list.slice(1).filter(func(q): return q.rank < 90.0).slice(0, 3); if more: head(T("Also worth it"))
		for q in more: var k2 := card(); var v2 := col(4); k2.add_child(v2); _idea(v2, q, true); add(k2)
	head(T("Autopilot")); switch(T("Run the company"), T("Builds what pays best, hires managers, treats ill floors, fights swine fever and opens new sites."), "company")
	var n := text("", 14, INK, false, true); head(T("So far")); add(n); _live.append(func(): n.text = T("%s pigs sold in %s, for %s after costs. You walked round a site %s.") % [num(c.n.sold), _count(c.n.groups, "group"), _signed(c.n["in"] - c.n.out), T("once") if c.n.visits == 1 else T("%d times") % c.n.visits])
## What is wrong at a site, and the button that solves it.
func _alarms(farm, si, brief := false) -> void:
	var e: Dictionary = farm.s.co.fever; var where: String = farm.site_name(si)
	if e.get("known", false) and e.site == si.id:
		var c := card(BLUSH); var v := col(6); c.add_child(v); v.add_child(text(T("African swine fever in %s") % where, 17, RED, true, true)); var l := text("", 14, INK, false, true); v.add_child(l); var ill := func() -> int: return si.units.reduce(func(n, u): return n + u.floors.filter(func(f): return f.known).size(), 0)
		_live.append(func(): l.text = T("Nothing leaves the site until it is gone. %s so far, and %s pigs are lost. It spreads through lifts, boots and pipes, and hides for a while on floors that still look healthy.") % [(T("%d floors have it") % ill.call()) if ill.call() != 1 else T("1 floor has it"), num(e.lost)] if ill.call() else T("No floor is known to have it now. The site opens again when nothing new turns up for %d seconds.") % int(D.CO_ASF.safe - e.safe))
		var a := button(T("Clear the ill floors"), func(): ok(farm.clear_co(si.id, "sick"), "chime"), "main", 14); var b := button(T("Clear the whole building"), func(): ok(farm.clear_co(si.id, "building"), "chime"), "soft", 14); var t := button("", func(): ok(farm.test_co(si.id), "chime"), "soft", 14)
		for x in [a, b, t]: v.add_child(x)
		_live.append(func(): t.text = T("Test every floor, %s") % cash(farm.test_co_cost(si.id)); a.disabled = ill.call() == 0; b.disabled = a.disabled); v.add_child(text(T("The state pays %s for every pig that has to go. Clearing the building costs more pigs now, but stops it more often.") % cash(D.CO_ASF.pay), 13, DIM, false, true)); add(c)
	if si.units and si.mgr.is_empty(): var c := card(WARM); var v := col(5); c.add_child(v); v.add_child(text(T("%s has no manager") % where, 16, INK, true, true)); v.add_child(text(T("Work is 10% slower without one, and more goes wrong."), 13, DIM, false, true)); v.add_child(button(T("Choose someone"), func(): open_chief(si.id), "main", 14)); add(c)
	var ill_cost: float = farm.treat_cost(si)
	if ill_cost > 0.0: var c := card(WARM); var v := col(5); c.add_child(v); v.add_child(text(T("Ill floors in %s") % where, 16, INK, true, true)); v.add_child(text(T("Ill pigs grow 30% slower, and more of them die. With an animal health team, the vets do this by themselves."), 13, DIM, false, true)); v.add_child(button(T("Treat them, %s") % cash(ill_cost), func(): ok(farm.treat_site(si.id), "chime"), "main", 14)); add(c)
	if si.found and not brief:
		var c := card(WARM); var v := col(5); c.add_child(v); v.add_child(text(T("What you saw on your walk"), 16, INK, true, true)); for i in si.found: v.add_child(text(D.ODD[i], 14, INK, false, true))
		v.add_child(button(T("Put it right, %s") % cash(si.found.size() * D.ODD_COST), func(): ok(farm.fix_odd(si.id), "chime"), "main", 14)); add(c)

# ---------------------------------------------------------------- sites
func _sites(farm, c: Dictionary) -> void:
	add(button(T("Open the map"), see_map, "main", 15))
	for si in c.sites:
		var k := card(BLUSH if si.lock else SOFT); var v := col(4); k.add_child(v); v.add_child(text(farm.site_name(si), 17, INK, true)); var l := text("", 14, DIM, false, true); v.add_child(l); _live.append(func(): l.text = T("%s pigs, %d people, %s") % [num(farm.site_pigs(si)), roundi(si.crew), T("run by %s") % si.mgr.name if si.mgr else T("no manager")] if si.units else T("Bought, but still empty"))
		var n := text("", 14, INK, true); v.add_child(n); _live.append(func(): n.text = T("%s since it opened") % _signed(si["in"] - si.out) if si["in"] > 0.0 else T("Nothing sold yet"))
		var h := row(6); v.add_child(h); for q in [[T("Go there"), func(): see(si.id), "main"], [T("Manage"), func(): open_site(si.id), "soft"]]: var b := button(q[0], q[1], q[2], 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
		add(k)
	head(T("Head office")); var lv: int = c.hq; var k := card(); var v := col(5); k.add_child(v); v.add_child(text(T("%s, for %d sites") % [D.HQ[lv - 1].name, D.HQ[lv - 1].sites], 16, INK, true, true)); v.add_child(text(T("%s people work here, departments included.") % num(farm.office_staff()), 13, DIM, false, true))
	if lv < D.HQ.size(): var b := button(T("Enlarge it, %s") % cash(D.HQ[lv].cost), func(): ok(farm.grow_hq(), "build"), "main", 14); v.add_child(b); _live.append(func(): b.disabled = farm.s.money < D.HQ[lv].cost); v.add_child(text(T("%s: room for %d sites, and larger departments.") % [D.HQ[lv].name, D.HQ[lv].sites], 13, DIM, false, true))
	add(k)
	if c.sites.size() < D.REGION_ORDER.size(): head(T("New regions")); say(T("You have %d of %d sites your head office can look after.") % [c.sites.size(), farm.sites_most()]) 
	for r in D.REGION_ORDER: if farm.site_in(r) == null: _region_card(farm, r, false)
func _region_card(farm, r: String, alone: bool) -> void:
	var q: Dictionary = D.REGIONS[r]; var k := card(); var v := col(4); k.add_child(v); if not alone: v.add_child(text(q.name, 17, INK, true))
	v.add_child(text(q.text, 14, INK, false, true)); var l := text("", 13, DIM, false, true); v.add_child(l)
	_live.append(func(): var full: float = farm.full_market(r, farm._loads.get(r, 0.0)); l.text = T("Pork %s, feed %s, illness %s. Best breed: %s.%s") % [_pct(q.price, T("dearer"), T("cheaper")), _pct(q.feed, T("dearer"), T("cheaper")), T("often") if q.risk > 1.15 else T("seldom") if q.risk < 0.85 else T("as usual"), farm.co_breed(farm.best_breed(r)).name, T(" Your own pigs push the price down %d%%.") % roundi(full * 100.0) if full > 0.005 else ""])
	_region_extra(farm, r, v); var why: String = farm.why_not_region(r); var b := button(T("Buy land, %s") % cash(farm.land_cost(r)), func(): if ok(farm.open_region(r), "chime"): farm.s.co.sites[-1].breed = farm.best_breed(r); see(farm.s.co.sites[-1].id), "main", 14); b.disabled = why != ""; v.add_child(b); if why and why != T("Not enough money"): v.add_child(text(why, 13, Color("8a5520"), false, true))
	add(k)
func _region_extra(_farm, _r: String, _v: VBoxContainer) -> void: pass
func _sea_signs(_farm, _f, _want: Dictionary) -> void: pass
func _pct(x: float, more: String, less: String) -> String: var n := roundi((x - 1.0) * 100.0); return T("at the usual price") if n == 0 else "%d%% %s" % [absi(n), more if n > 0 else less]
func open_region_card(r: String) -> void:
	var si = main.farm.site_in(r); if si: see(si.id); return
	_open(D.REGIONS[r].name, func(): _region_card(main.farm, r, true); say(T("A site has room for four large buildings, and four groups of contract farmers."), DIM, 14), func(): return "%s %s %s" % [r, main.farm.why_not_region(r), main.farm.rivals_in(r).map(func(k): return main.farm.rival(k).at[r])])
## Everything about one site: who runs it, what grows there, and what could be built.
func open_site(id: int) -> void:
	var farm = main.farm; if farm.site(id) == null: return
	_open(T("%s site") % farm.site_name(farm.site(id)), func():
		var si = farm.site(id); if main.firm.place != "site" or main.firm.sid != id: add(button(T("Go there"), func(): see(id, true), "main", 14))
		_alarms(farm, si); var there := col(4); add(there); _region_extra(farm, si.reg, there)
		head(T("Buildings")); if si.units.is_empty(): say(T("Nothing stands here yet. A six-storey building is the best start: it holds six times the pigs of a barn on the same land."), INK, 14)
		for u in si.units: _unit_row(farm, si, u)
		_build_list(farm, si); _site_people(farm, si); _site_breed(farm, si); _site_money(farm, si),
	func():
		var si = farm.site(id); return "%s %s %s %s %s %s %s" % [main.firm.place, si.units.map(func(u): return [u.id, u.floors.size(), u.build.is_empty()]), si.mgr.get("name", ""), si.breed, si.found, farm.s.co.fever.get("known", false), farm.treat_cost(si) > 0.0] + str(D.UNIT_ORDER.map(func(k): return farm.why_not_unit(id, k))))
func _unit_row(farm, si, u) -> void:
	var c := card(); var h := row(8); c.add_child(h); var v := col(0); h.add_child(v); v.add_child(text(farm.unit_name(si, u), 16, INK, true, true)); var l := text("", 13, DIM, false, true); v.add_child(l); _live.append(func(): l.text = _unit_state(farm, si, u))
	var b := button(T("Open"), func(): open_unit(si.id, u.id), "soft", 13); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b); add(c)
func _unit_state(farm, si, u) -> String:
	if u.build and u.build.what == "all": return T("Ready in %s") % clock(u.build.left)
	var out := ""; if u.floors: var ill: int = u.floors.filter(func(f): return f.known or (f.ill and f.ill.seen)).size(); out = T("%s, %s pigs%s") % [_count(u.floors.size(), "floor") if u.kind == "tower" else _count(u.floors.size(), "barn") if u.kind == "barns" else T("50 family farms"), num(u.floors.reduce(func(n, f): return n + f.n, 0.0)), T(", %d ill") % ill if ill else ""]
	elif u.kind == "mill": out = T("Feed for every pig on this site, 12% cheaper")
	elif u.kind == "abattoir": var w: Dictionary = farm.ways_out(si); out = T("Takes %d%% of the pigs here. Most of the meat goes to %s") % [roundi(w.cut * 100.0), farm.buyers_in(w.to).name]
	return out + (T(". Floor %d is ready in %s") % [u.floors.size() + 1, clock(u.build.left)] if u.build else "")
func _build_list(farm, si) -> void:
	head(T("Build")); var free: int = farm.plots(si) - si.units.filter(func(u): return u.plot >= 0).size(); say(T("%s left here.") % (T("No plots are") if free == 0 else T("1 plot is") if free == 1 else T("%d plots are") % free)); var ideas: Array = farm.co_options(); _more_land(farm, si, free)
	for k in D.UNIT_ORDER:
		var why: String = farm.why_not_unit(si.id, k); if why and why != T("Not enough money"): continue
		var q: Dictionary = D.UNITS[k]; var c := card(); var v := col(4); c.add_child(v); v.add_child(text(q.name, 16, INK, true, true)); v.add_child(text(q.text, 13, DIM, false, true)); var hit := ideas.filter(func(o): return o.kind == "unit" and o.arg[0] == si.id and o.arg[1] == k); if hit: v.add_child(text(_soon(hit[0].mins) + T("."), 13, GREEN if hit[0].mins < 20.0 else DIM, false, true))
		var b := button(T("%s, %s") % [T("Build it with one floor") if k == "tower" else T("Sign them") if k == "farmers" else T("Build it"), cash(farm.unit_cost(k))], func(): ok(farm.add_unit(si.id, k), "build"), "main", 14); b.disabled = why != ""; v.add_child(b); add(c)
func _more_land(_farm, _si, _free: int) -> void: pass
func _site_people(farm, si) -> void:
	head(T("Team")); var c := card(); var v := col(5); c.add_child(v)
	if si.mgr: v.add_child(text(si.mgr.name, 16, INK, true, true)); v.add_child(text(T("%s. %s. %s a minute.") % [D.WAYS[si.mgr.way].name, D.WAYS[si.mgr.way].text, cash(si.mgr.wage)], 13, DIM, false, true))
	else: v.add_child(text(T("Nobody runs this site"), 16, Color("8a5520"), true, true))
	v.add_child(button(T("Choose someone else") if si.mgr else T("Choose a manager"), func(): open_chief(si.id), "soft", 13)); add(c); add(meter(T("People"), func(): return farm.co_staffing(si), GREEN, 0.75)); add(meter(T("Mood"), func(): return si.mood, GREEN, 0.4)); add(meter(T("Skill"), func(): return clampf(si.skill, 0.0, 1.0), GREEN, 0.3))
	var l := text("", 13, DIM, false, true); add(l); _live.append(func(): l.text = T("%d of %d people. About %d leave in a minute, and new ones are found by themselves.") % [roundi(si.crew), farm.crew_wanted(si), roundi(farm.leaving(si) * si.crew)])
func _site_breed(farm, si) -> void:
	head(T("Breed")); var best: String = farm.best_breed(si.reg); add(breed_choice(farm.co_breeds(), si.breed, func(b): farm.set_co_breed(si.id, b); main.sound.play("click"); refresh(), _redraw))
	add(traits(farm.co_breed(si.breed) if si.breed != "cross" else D.BREEDS[D.CROSS.look].merged(D.CROSS, true), 104.0)); say(T("New groups arrive in this breed."), DIM, 13); say(T("%s earns the most here.") % farm.co_breed(best).name if best != si.breed else T("This one earns the most here."), Color("8a5520") if best != si.breed else GREEN, 14)
static var COST_NAME := {"piglet": "Piglet", "feed": "Feed", "care": "Vaccines, power, hygiene", "haul": "Lorry", "fee": "Paid to the farmer"}
func _site_money(farm, si) -> void:
	var kind: String = "tower"; for u in si.units: if u.kind in ["tower", "barns", "farmers"]: kind = u.kind; break
	head(T("One pig of 115 kg")); var top := text("", 16, INK, true, true); add(top); var q: Dictionary = farm.one_pig(si, kind); var most: float = q.costs.values().max()
	for k in COST_NAME: if q.costs[k] > 0.0: var h := row(10); var l := text(COST_NAME[k], 14); l.custom_minimum_size.x = 172; h.add_child(l); var g := Graph.new(Color("c08457"), 8.0); h.add_child(g); var n := text("", 14); n.custom_minimum_size.x = 48; n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(n); add(h); _live.append(func(): var z: Dictionary = farm.one_pig(si, kind); g.put(z.costs[k] / most); n.text = cash(z.costs[k]))
	_live.append(func(): var z: Dictionary = farm.one_pig(si, kind); top.text = T("Brings %s, and leaves %s before wages") % [cash(z.brings), cash(z.net)])
	var full := text("", 13, DIM, false, true); add(full); _live.append(func(): var x: float = farm.full_market(si.reg, farm._loads.get(si.reg, 0.0)); full.text = T("Buyers in %s take what you bring.") % farm.site_name(si) if x < 0.01 else T("You sell so many pigs in %s that the price is %d%% lower. Other regions still have room.") % [farm.site_name(si), roundi(x * 100.0)])

# ---------------------------------------------------------------- one building
func open_unit(sid: int, uid: int) -> void:
	var farm = main.farm; var u0 = farm.unit(farm.site(sid), uid) if farm.site(sid) else null; if u0 == null: return
	_open(D.UNITS[u0.kind].name, func():
		var si = farm.site(sid); var u = farm.unit(si, uid); if u == null: say(T("It has been taken down.")); return
		say(D.UNITS[u.kind].text, DIM, 14); if u.build: var l := text("", 16, INK, true, true); add(l); _live.append(func(): l.text = T("%s ready in %s") % [T("Floor %d is") % (u.floors.size() + 1) if u.build.what == "floor" else T("It is"), clock(u.build.get("left", 0.0))])
		if not u.floors: if u.kind in ["mill", "abattoir"]: say(_unit_state(farm, si, u) + T("."), INK, 15)
		_alarms(farm, si)
		if u.kind == "tower" and u.floors.size() < D.UNITS.tower.floors: var b := button(T("Add floor %d, %s") % [u.floors.size() + 1, cash(D.UNITS.tower.floor)], func(): ok(farm.add_storey(sid, uid), "build"), "main", 15); add(b); _live.append(func(): b.disabled = farm.why_not_floor(sid, uid) != "")
		for i in range(u.floors.size() - 1, -1, -1): _floor_card(farm, si, u, i)
		if u.plot >= 0: add(button(T("Take it down"), func(): _ask_scrap(farm, si, u), "red", 13))
		add(button(T("The whole site"), func(): open_site(sid), "soft", 13)),
	func(): var si = farm.site(sid); var u = farm.unit(si, uid); return "gone" if u == null else "%s %s %s %s %s" % [u.build.get("what", ""), u.floors.map(func(f): return [f.use, f.known, f.ill.get("seen", false), f.ill.get("cure", -1.0) >= 0.0]), si.mgr.get("name", ""), farm.s.co.fever.get("known", false), si.found.size()])
func _floor_state(farm, si, u, f: Dictionary) -> String:
	if f.known: return T("African swine fever")
	match f.st:
		"fill": return T("%s are arriving. %s of 1,000") % [T("Mothers") if f.use == "mums" else T("Pigs"), num(f.n)]
		"ship": return T("Leaving for the %s") % (T("meat plant") if farm.ways_out(si).cut > 0.0 else T("market"))
		"wash": return T("Empty, and being washed")
		"mums": return T("Mothers. About %d piglets a minute") % int(D.CO.litters)
	if f.get("hold", false): return T("%d kg, waiting for your word") % int(f.kg)
	return T("%d kg, ready in %s") % [int(f.kg), clock(maxf(0.0, (farm.group_to(si, f) - f.kg) / (D.CO.to - D.CO.from) * farm.grow_secs(si, u.kind) / maxf(0.1, farm.group_pace(si, f))))]
func _floor_card(farm, si, u, i: int) -> void:
	var f: Dictionary = u.floors[i]; var bad: bool = f.known; var c := card(BLUSH if bad else SOFT, 12, 12, 8); var v := col(3); c.add_child(v); var h := row(8); v.add_child(h); var t := col(0); h.add_child(t); t.add_child(text(T("Floor %d") % (i + 1) if u.kind == "tower" else T("Barn %d") % (i + 1) if u.kind == "barns" else T("1,000 pigs on 50 farms"), 15, INK, true)); var l := text("", 13, DIM, false, true); t.add_child(l); var g := Graph.new(GREEN, 7.0); v.add_child(g)
	_live.append(func(): l.text = _floor_state(farm, si, u, f) + (T(". %s%s") % [D.ILLS[f.ill.k].name, T(", under treatment") if f.ill.cure >= 0.0 else T(", not treated yet")] if f.ill and f.ill.seen and not f.known else ""); g.put(1.0 if f.use == "mums" and f.st == "mums" else f.n / D.CO_FLOOR if f.st == "fill" else (f.kg - D.CO.from) / (farm.group_to(si, f) - D.CO.from), RED if f.known else Color("c08457") if f.ill and f.ill.seen else GREEN))
	if u.kind != "farmers" and not bad and not si.lock:
		var to: String = "fat" if f.use == "mums" else "mums"; var b := button(T("Fatten pigs") if to == "fat" else T("Mothers, %s") % cash(D.CO.sows), func(): ok(farm.set_use(si.id, u.id, i, to), "chime"), "soft", 13); b.tooltip_text = lines(T("Your own piglets cost about half as much as bought ones, and bring in less illness. One floor of mothers feeds about three floors of growing pigs.") if to == "mums" else T("Use this floor for growing pigs again. The mothers leave.")); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b)
	add(c)
func _ask_scrap(farm, si, u) -> void:
	_dialog(T("Take down %s?") % farm.low(farm.unit_name(si, u)), [T("You get %s back. Pigs that are heavy enough are sold first, and the rest are lost.") % cash(farm.scrap(u)), T("You cannot undo this.")], [[T("Keep it"), func(): pass], [T("Take it down"), func(): if ok(farm.remove_unit(si.id, u.id), "build"): open_site(si.id), "red"]])
func open_chief(sid: int) -> void:
	var farm = main.farm; if farm.site(sid) == null: return
	_open(T("Who runs %s?") % farm.site_name(farm.site(sid)), func():
		say(T("A manager hires, trains and keeps an eye on everything. You pay two minutes of wages up front."), INK, 14); var own: Array = farm.s.staff.filter(func(w): return not w.you and not w.has("vet"))
		for i in farm.s.co.people.size():
			var a: Dictionary = farm.s.co.people[i]; var c := card(); var v := col(4); c.add_child(v); v.add_child(text(a.name, 16, INK, true)); v.add_child(text(T("%s. %s.") % [D.WAYS[a.way].name, D.WAYS[a.way].text], 14, INK, false, true)); var h := row(10); h.add_child(text(T("Skill"), 14, DIM)); var g := Graph.new(GREEN, 9.0); g.put(a.skill / 1.25); h.add_child(g); v.add_child(h)
			var b := button(T("Hire, %s a minute") % cash(a.wage), func(): if ok(farm.hire_chief(sid, i), "chime"): open_site(sid), "main", 14); b.disabled = farm.s.money < a.wage * 2; v.add_child(b); add(c)
		var t := text("", 13, DIM, false, true); add(t); _live.append(func(): t.text = T("Other people apply in %s.") % clock(farm.s.co.people_t))
		if own: head(T("Somebody from your farm")); say(T("They carried buckets with you, and know how you like things done. The team likes them at once. You need a new helper for the farm."), DIM, 13)
		for w in own: var h := row(8); var v := col(0); h.add_child(v); v.add_child(text(w.name, 15, INK, true)); v.add_child(text(T("Feeding %d, cleaning %d, care %d") % [roundi(w.feed * 100), roundi(w.clean * 100), roundi(w.care * 100)], 13, DIM)); var b := button(T("Promote"), func(): if ok(farm.promote(w.id, sid), "chime"): open_site(sid), "soft", 13); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b); add(h),
	func(): return "%s %s" % [farm.s.co.people.map(func(a): return a.name), farm.s.staff.size()])

# ---------------------------------------------------------------- the teams and their rules
func _teams(farm, c: Dictionary) -> void:
	var l := text("", 15, INK, true, true); add(l); _live.append(func(): l.text = T("%s people work for you") % num(farm.employees())); say(T("You cannot know them all any more, so these rules hold on every site."))
	for k in D.RULE_ORDER: head(D.RULES[k].name); add(choice(D.RULE_PICKS[k].map(func(o): return [o, D.RULES[k][o][0]]), c.rules[k], func(o): farm.set_rule(k, o); main.sound.play("click"); refresh())); say(D.RULES[k][c.rules[k]][1] + (T(" That is about %s showers a day.") % num(farm.employees() * (8 if c.rules.entry == "strict" else 6)) if k == "entry" and c.rules.entry != "open" else ""), DIM, 13)
	var m := text("", 14, INK, false, true); add(m); _live.append(func(): var mood: float = c.sites.reduce(func(n, si): return n + farm.mood_goal(si), 0.0) / maxf(1.0, c.sites.size()); m.text = T("With these rules, your teams will be %s. Germs get in %s.") % [_mood(mood), T("seldom") if c.rules.entry == "strict" or c.rules.leave == "long" else T("easily") if c.rules.entry == "open" or c.rules.leave == "week" else T("now and then")])
	head(T("Departments")); say(T("People in your head office who make every site better."))
	for k in D.DEPT_ORDER:
		var n: int = c.dept[k]; var q: Dictionary = D.DEPTS[k]; var card_ := card(LEAF if n else SOFT); var v := col(4); card_.add_child(v); v.add_child(text(q.name, 16, INK, true)); if n: v.add_child(text(q.steps[n - 1] + T("."), 14, INK, false, true))
		if n < D.DEPT_COST.size():
			var why: String = farm.why_not_dept(k); v.add_child(text(T("%s: %s.") % [T("Next") if n else T("It brings"), farm.low(q.steps[n]) if not q.steps[n].begins_with("AI") else q.steps[n]], 13, DIM, false, true)); var b := button(T("%s, %s") % [T("Enlarge") if n else T("Set it up"), cash(D.DEPT_COST[n])], func(): ok(farm.grow_dept(k), "chime"), "main", 13); b.disabled = why != ""; v.add_child(b); _live.append(func(): b.disabled = farm.why_not_dept(k) != ""); if why and why != T("Not enough money"): v.add_child(text(why, 13, Color("8a5520"), false, true))
		add(card_)

# ---------------------------------------------------------------- money
func _bank(farm, c: Dictionary) -> void:
	head(T("Name")); add(_field(c.name, func(t: String): if t.strip_edges() and t != c.name: farm.name_company(t); main.sound.play("chime", -6.0); note(T("Your company is called %s now") % c.name)))
	head(T("Wages")); var w := text("", 14, INK, false, true); add(w); _live.append(func(): w.text = T("%s a minute for %s people in the company, managers included.") % [cash(farm._payroll()), num(farm.employees() - farm.s.staff.size() + 1 - farm.s.plant.crew)])
	head(T("Fix a price ahead"))
	if c.ahead: var l := text("", 15, INK, true, true); add(l); _live.append(func(): if c.ahead: l.text = T("%s pigs still go at $%.2f/kg, whatever the market does. It ends in %s.") % [num(c.ahead.left), c.ahead.price, clock(maxf(0.0, c.ahead.until - farm.s.t))])
	else:
		var l := text("", 14, INK, false, true); add(l); _live.append(func(): l.text = T("%s pigs are due in the next %d minutes. You can fix today's price for them, $%.2f/kg, less 2%%. Good when prices are high and about to fall.") % [num(farm.due_soon()), int(D.CO_AHEAD.mins), farm.s.market.price]); var h := row(6); add(h)
		for q in [[T("Half of them"), 0.5], [T("All of them"), 1.0]]: var b := button(q[0], func(): ok(farm.sell_ahead(q[1]), "coin"), "soft", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
	head(T("Bank")); var o := text("", 14, INK, false, true); add(o); _live.append(func(): o.text = T("You owe %s. The bank lends up to %s, for %.1f%% interest a minute.") % [cash(c.loan), cash(farm.co_loan_max()), D.CO_LOAN.rate * 100.0]); var h2 := HFlowContainer.new(); h2.add_theme_constant_override("h_separation", 6); h2.add_theme_constant_override("v_separation", 6); add(h2); var room: float = farm.co_loan_max() - c.loan
	for n in [100000.0, 500000.0]: if room > n + 1.0: h2.add_child(button(T("Borrow %s") % cash(n), func(): ok(farm.co_borrow(n), "coin"), "soft", 13))
	if room >= 1000.0: h2.add_child(button(T("Borrow all, %s") % cash(room), func(): ok(farm.co_borrow(1.0e12), "coin"), "soft", 13))
	if c.loan > 0.0: var b := button(T("Pay back all"), func(): ok(farm.co_repay(1.0e12), "coin"), "soft", 13); h2.add_child(b); if c.loan > 100000.0: h2.add_child(button(T("Pay back $100,000"), func(): ok(farm.co_repay(100000.0), "coin"), "soft", 13))
	head(T("Stock exchange")); var why: String = farm.why_not_list(); var v := text("", 14, INK, false, true); add(v)
	if c.listed: v.text = T("A quarter of your company belongs to shareholders. They get a quarter of every good minute.")
	else:
		_live.append(func(): v.text = T("Investors think your company is worth %s. They would pay %s for a quarter of it, and then take a quarter of every good minute, for good.") % [cash(farm.co_value()), cash(farm.co_value() * D.CO_LIST.share)]); var b := button(T("Sell a quarter"), func(): _ask_list(farm), "main", 14); b.disabled = why != ""; add(b); if why: say(why, Color("8a5520"), 13)
func _ask_list(farm) -> void: _dialog(T("Sell a quarter of your company?"), [T("You get %s now.") % cash(farm.co_value() * D.CO_LIST.share), T("From then on, a quarter of every minute's profit goes to your shareholders. You cannot buy them out.")], [[T("Not now"), func(): pass], [T("Sell a quarter"), func(): ok(farm.list_company(), "coin"), "green"]])

# ---------------------------------------------------------------- signs over the sites and the map
func _draw_signs() -> void:
	if not _away(): super(); return
	var farm = main.farm; var c: Dictionary = farm.s.co; var f = main.firm; var want := {}; var auto: bool = farm.s.auto.company
	if f.place == "map":
		for r in D.REGION_ORDER:
			var si = farm.site_in(r); var at: Vector3 = f.MAP + f.hexes(r) + Vector3(0, 0.6, 3.2); var name_of: String = D.REGIONS[r].name
			if si: want[r] = ["isolate" if si.lock else "company", T("%s: swine fever") % name_of if si.lock else T("%s: %s pigs") % [name_of, num(roundf(farm.site_pigs(si) / 10.0) * 10.0)] if si.units else T("%s: nothing built yet") % name_of, Color("d5705c") if si.lock else Color("97bd98"), at, func(): see(si.id), T("Click to go there.")]
			else: var can: bool = farm.why_not_region(r) == ""; want[r] = ["money", T("%s: %s") % [name_of, cash(farm.land_cost(r))], Color("e3ae45") if can else Color("c9d2d8"), at, func(): open_region_card(r), D.REGIONS[r].text]
		if c.sites.size() > 1: _sea_signs(farm, f, want)
	else:
		var si = farm.site(f.sid); if si == null: return
		for u in si.units:
			if not f.units.has(u.id): continue
			var bad := -1; var ill := -1
			for i in u.floors.size():
				if u.floors[i].known: bad = i
				elif u.floors[i].ill and u.floors[i].ill.seen and u.floors[i].ill.cure < 0.0: ill = i
			var at: Vector3 = f.top_of(u); var open := func(): open_unit(si.id, u.id)
			if bad >= 0: want["f%d" % u.id] = ["isolate", T("Swine fever: %s") % ((T("floor %d") % (bad + 1)) if u.kind == "tower" else "%s" % farm.low(farm.unit_name(si, u))), Color("d5705c"), at, open, T("Click to see what you can do.")]
			elif ill >= 0 and farm.dept("vet") == 0 and not auto: want["i%d" % u.id] = ["treat", T("Ill: %s") % ((T("floor %d") % (ill + 1)) if u.kind == "tower" else "%s" % farm.low(farm.unit_name(si, u))), Color("cf7a66"), at, open, T("Click to treat them.")]
			elif u.build: want["b%d" % u.id] = ["build", T("%s: %s") % [T("Floor %d") % (u.floors.size() + 1) if u.build.what == "floor" else D.UNITS[u.kind].short, clock(maxf(0.0, u.build.left))], Color("c9d2d8"), at, open, T("The builders are at work.")]
			elif u.kind == "tower" and u.floors.size() < D.UNITS.tower.floors and not auto and farm.why_not_floor(si.id, u.id) == "": want["n%d" % u.id] = ["build", T("Add floor %d: %s") % [u.floors.size() + 1, cash(D.UNITS.tower.floor)], Color("e3ae45"), at, func(): ok(farm.add_storey(si.id, u.id), "build"), T("One click, and the builders start.")]
			else: want["o%d" % u.id] = ["company", T("%s: %s pigs") % [farm.unit_name(si, u), num(roundf(u.floors.reduce(func(n, x): return n + x.n, 0.0) / 10.0) * 10.0)] if u.floors else farm.unit_name(si, u), Color("cbd3c4"), at, open, T("Click to look inside.")]
		var gate: Vector3 = f.SITE + Vector3(-3.0, 3.1, 17.0); var plot: int = farm.free_plot(si)
		if plot >= 0 and not auto: want["plot"] = ["build", T("Build here"), Color("e3ae45"), f.SITE + Vector3(f.plot_x(plot) + 9.4, 0.8, 8.4), func(): open_site(si.id); _to_build(), T("Click to see what you could build.")]
		if si.units and si.mgr.is_empty(): want["mgr"] = ["people", T("Needs a manager"), Color("e3ae45"), gate, func(): open_chief(si.id), T("Click to choose one.")]
		elif si.found: want["odd"] = ["look", T("%s to put right") % _count(si.found.size(), "thing"), Color("e3ae45"), gate, func(): open_site(si.id), T("What you saw on your walk.")]
		elif si.units and farm.co_staffing(si) < 0.7: want["crew"] = ["people", T("Hiring: %d of %d") % [roundi(si.crew), farm.crew_wanted(si)], Color("c9d2d8"), gate, func(): open_site(si.id), T("New people arrive every few seconds. Better pay brings them faster.")]
	for k in _cpins.keys(): if not want.has(k): _cpins[k].queue_free(); _cpins.erase(k)
	var s: float = clampf(1.22 - main._far / 260.0, 0.80, 1.06)
	for k in want:
		var q: Array = want[k]; if _cpins.has(k) and _cpins[k].kind != q[0]: _cpins[k].queue_free(); _cpins.erase(k)
		if not _cpins.has(k): var made := Sign.new(q[0], q[1], q[2], bold); _marks.add_child(made); _cpins[k] = made
		var p = _cpins[k]; p.back = q[2]; p.say(q[1]); p.tapped = func(): main.sound.play("click"); q[4].call()
		p.tooltip_text = lines(q[5]); p.visible = not main.cam.is_position_behind(q[3]); p.scale = Vector2(s, s); p.position = main.cam.unproject_position(q[3]) - Vector2(p.size.x / 2.0, 42) * s
		if f.place == "site" and p.position.y > -260.0: p.position.y = maxf(p.position.y, _places.position.y + _places.size.y + 10.0)      # the top of a tall building may be out of sight
## Scrolls the site menu to the list of buildings.
func _to_build() -> void:
	await get_tree().process_frame; await get_tree().process_frame
	for o in _box.get_children(): if o is Label and o.text == T("Build"): _scroll.scroll_vertical = int(o.position.y) - 6; return

# ---------------------------------------------------------------- autopilot and news
func open_auto() -> void:
	super(); _more(func(): head(T("Pig company")); switch(T("Run the company"), T("Founds it when there is money to spare, builds what pays best, hires managers, fights illness and opens new sites."), "company"), func(): return "")
func welcome_back(r: Dictionary) -> void:
	super(r); if r.get("floors", 0) < 1: return
	var v: Node = _over.get_child(1).get_child(0).get_child(0); var l := text(T("In your company, %s finished growing and will be sold now.") % (T("a group of 1,000 pigs has") if r.floors == 1 else T("%d groups of 1,000 pigs have") % r.floors), 16, INK, false, true); v.add_child(l); v.move_child(l, v.get_child_count() - 2)
func fever_over(d: Dictionary) -> void: _dialog(T("Swine fever is gone from %s") % d.where, [T("It lasted %s, and took %s pigs.") % [clock(d.secs), num(d.lost)], T("The site may sell again. Empty floors are washed twice, and then new pigs arrive."), T("To keep it out: a stricter way in, longer stays on site, and an animal health team. You find them under Teams.")], [[T("Back to work"), func(): pass], [T("Open Teams"), func(): _ctab = "team"; open_company(), "soft"]])
func whats_new_company() -> void:
	var farm = main.farm; var can: bool = farm.why_not_company() == ""
	_dialog(T("What is new on your farm"), [T("You can found a pig company. It is in the new Company menu%s.") % ("" if can or farm.firm_open() else T(", once your farm is big enough")), T("Build six-storey pig buildings. Every floor holds 1,000 pigs, and a lift carries them up and down."), T("Open sites in eight regions, each with its own prices, feed, climate and risks. The map shows them all."), T("Hire managers, set the rules for thousands of people, and set up departments."), T("You can still visit any site. People like it, and you see what the reports leave out.")], [[T("Open Company"), open_company], [T("Let autopilot build it"), func(): ok(farm.set_auto("company", true), "chime"); note(T("Autopilot will build your company when there is money to spare")), "green"], [T("Not now"), func(): pass, "soft"]])
