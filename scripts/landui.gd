extends "res://scripts/rivalui.gd"
## The Grow menu: what you can do now, land, pigs of other companies, and permits. Also the card at the left with the best next step, and the telephone.
var _gtab := "now"
var _ring: PanelContainer
var _best := []                  # what farm.moves() said last, and when
var _best_t := -9999
var _rroom := 0                  # the barn that the next group of guests goes to

func _make_hud() -> void:
	super()
	_ring = card(PAPER, 16, 18, 14); _ring.custom_minimum_size.x = 400; _ring.set_anchors_preset(Control.PRESET_CENTER_TOP); _ring.grow_horizontal = Control.GROW_DIRECTION_BOTH; _ring.offset_top = 90; _ring.visible = false; _root.add_child(_ring)
func refresh() -> void:
	super(); _next.visible = true; _draw_ring()
	_hud.dot_grow.visible = not main.farm.s.auto.all and (not main.farm.s.tips.has("grow_seen") or D.PERMIT_ORDER.any(func(k): return main.farm.why_not_permit(k) == ""))
func _again_soon() -> void: _best_t = -9999; _next.set_meta("k", "")
func best_moves() -> Array:
	var now := Time.get_ticks_msec(); if now - _best_t > 900: _best_t = now; _best = main.farm.moves()
	return _best

# ---------------------------------------------------------------- what can I do now?
func _by_itself(farm) -> bool: return farm.s.auto.company if farm.home_run() else farm.s.auto.all
## Always on screen: the best next step, what it costs, and how long until you can pay for it.
func _draw_next() -> void:
	var farm = main.farm; var list := best_moves(); var m: Dictionary = {}; for q in list: if q.id != "ring" and q.no == "": m = q; break
	var small: bool = _alert.visible or _order.visible; var n := list.filter(func(q): return q.can).size()
	var k := "%s %s %s %s %d %s %s %s" % [m.get("id", ""), m.get("title", ""), m.get("cost", 0), m.get("can", false), n, small, m.get("gain", ""), _by_itself(farm)]
	if _next.get_meta("k", "") != k:
		_next.set_meta("k", k); for c in _next.get_children(): _next.remove_child(c); c.queue_free()
		var v := col(3); _next.add_child(v); v.add_child(text(T("What can I do now?"), 13, DIM, true))
		if m:
			var a := text(m.title, 16, INK, true, true); a.custom_minimum_size.x = 272; v.add_child(a)
			if m.gain: v.add_child(text(m.gain, 14, GREEN, true, true))
			if not small or not m.can and farm.pays(m.cost): var b := text(m.why, 13, DIM, false, true); b.custom_minimum_size.x = 272; v.add_child(b)
		else: v.add_child(text(T("Everything is running. Enjoy the view."), 14, DIM, false, true))
		if _by_itself(farm) and m.get("id", "") != "home": v.add_child(text(T("Autopilot takes care of it. You can always do it first."), 13, GREEN, false, true))
		var h := row(6); v.add_child(h); if m: h.add_child(_move_button(m, 13))
		h.add_child(button(T("%d choices") % n if n > 1 else T("All choices"), open_grow.bind("now"), "soft", 13)); _next.reset_size.call_deferred()
	if _next.has_meta("tick") and is_instance_valid(_next.get_meta("b", null)): _next.get_meta("tick").call()
## The button of one step: "Do it", with the price, or how long the money still takes.
func _move_button(m: Dictionary, size := 14, live := false) -> Button:
	var look: bool = main.farm.move_needs_menu(m) and (m.can or m.cost <= 0 or m.no != ""); var b := button("", func(): play_move(m), "main" if m.can or look else "soft", size); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tick := func() -> void:
		var can: bool = main.farm.pays(m.cost) and m.no == ""; b.disabled = not can and not look
		if look: b.text = T("Have a look")
		elif can: b.text = T("Do it, %s") % cash(m.cost) if m.cost > 0 else T("Do it")
		elif m.no: b.text = T("Not now")
		else: var x: float = main.farm.secs_to(m.cost); b.text = T("%s, in %s") % [cash(m.cost), clock(x)] if x > 0.0 else T("%s, save up") % cash(m.cost)
	tick.call()
	if live: _live.append(tick)
	else: _next.set_meta("tick", tick); _next.set_meta("b", b)
	return b
func play_move(m: Dictionary) -> void:
	if main.farm.move_needs_menu(m): _go_to(m); return
	if ok(main.farm.do_move(m), {"sell": "coin", "deal": "chime", "loan": "coin", "raise": "chime", "group": "coin", "permit": "chime", "feed": "chime"}.get(m.id, "build")): _again_soon(); _last = ""
	else: _best_t = -9999
func _go_to(m: Dictionary) -> void:
	match m.go:
		"call": _talk = main.farm.call_now().get("id", -1); _draw_ring()
		"company": open_company()
		"plant": open_plant()
		"money": open_money()
		"feed": open_supplies()
		"tech": open_tech()
		"plan": open_plan()
		"people": open_people()
		"vet": open_vet()
		"mate":
			for p in main.farm.s.pigs: if p.kind == "sow" and p.st == "ready" and p.order.is_empty() and p.ill == "" and not p.away:
				var r = main.farm.room(p.room); if r and r.kind == "breed": open_group(r.id); return
				open_fathers(p.id); return
		"permits":
			if m.act and main.farm.permit_left(m.act[1]) == 1 and main.farm.permit_needs(m.act[1]).any(func(q): return not q.ok and q.do == "care"): open_care()
			else: open_grow("permits")
		_: open_grow(m.go if m.go in ["land", "raise"] else "now")

# ---------------------------------------------------------------- the telephone
var _talk := -1                  # the call you have picked up
func _draw_ring() -> void:
	var farm = main.farm; var c: Dictionary = farm.call_now(); _ring.visible = main.playing and not c.is_empty() and not farm.s.auto.calls and not reading and _over.get_child_count() == 0
	var x := -202.0 if _panel.visible else 0.0; if _ring.offset_left + _ring.offset_right != x * 2.0: _ring.offset_left = x; _ring.offset_right = x
	if not _ring.visible: return
	var y := _legend.position.y + _legend.size.y + 8.0 if _legend.visible else _legend.position.y if _places.visible else 90.0; if _ring.offset_top != y: _ring.offset_top = y; _ring.offset_bottom = y      # below the place names and the health colours
	var opts: Array = farm.call_options(); var talk: bool = _talk == c.id; var k := "%d%s%s" % [c.id, talk, opts.map(func(o): return o.why)]
	if _ring.get_meta("k", "") != k and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_ring.set_meta("k", k); for o in _ring.get_children(): _ring.remove_child(o); o.queue_free()
		var v := col(6); _ring.add_child(v); var h := row(9); v.add_child(h); var ic := Icon.new("phone", 26, Color("4d7a57")); ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(ic); h.add_child(text(farm.ring_who(c), 17, INK, true, true)); var n := text("", 13, DIM); h.add_child(n); _ring.set_meta("n", n)
		# Only a small strip until you pick up, so it never hides what happens on the farm.
		if not talk: h.add_child(button(T("Pick up"), func(): _talk = c.id; main.sound.play("click"); _draw_ring(), "main", 14)); h.add_child(button(T("Let it ring"), func(): main.farm.let_ring(); main.sound.play("click"); _ring.set_meta("k", ""); _again_soon(); _draw_ring(), "soft", 14)); opts = []; _ring.reset_size.call_deferred(); _put_time(c); return
		var l := text("\u201c%s\u201d" % farm.ring_line(c), 14, INK, false, true); l.custom_minimum_size.x = 364; v.add_child(l)
		for o in opts:
			var b := button(o.text, func(): _pick_up(o.key), "soft" if o.key == "no" else "main", 14); b.disabled = o.why != ""; v.add_child(b)
			if o.note or o.why: var q := text(o.why if o.why else o.note, 13, Color("8a5520") if o.why else DIM, false, true); q.custom_minimum_size.x = 364; v.add_child(q)
		_ring.reset_size.call_deferred()
	_put_time(c)
func _put_time(c: Dictionary) -> void: var left = _ring.get_meta("n", null); if is_instance_valid(left): left.text = clock(maxf(0.0, c.left))
func _pick_up(key: String) -> void: if ok(main.farm.answer_call(key), "click"): _ring.set_meta("k", ""); _again_soon(); _draw_ring()

# ---------------------------------------------------------------- the Grow menu
func open_grow(tab := "") -> void:
	if tab: _gtab = tab
	main.farm.s.tips.grow_seen = true
	_open(T("Grow"), func():
		var farm = main.farm; var tabs := row(5); add(tabs)
		for t in [["now", T("What now?")], ["land", T("Land")], ["raise", T("Raise pigs")], ["permits", T("Permits")]]: var b := button(t[1], func(): _gtab = t[0]; main.sound.play("click"); _scroll.scroll_vertical = 0; _redraw(), "on" if _gtab == t[0] else "soft", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tabs.add_child(b)
		_grow_body(farm),
	_grow_key)
func _grow_body(farm) -> void:
	match _gtab:
		"land": _land_tab(farm)
		"raise": _raise_tab(farm)
		"permits": _permit_tab(farm)
		_: _now_tab(farm)
func _grow_key() -> String:
	var farm = main.farm; var s: Dictionary = farm.s
	match _gtab:
		"land": return "%s %d" % [D.GROUND_ORDER.map(func(k): return [s.land.get(k, {}).get("how", ""), s.land.get(k, {}).get("crop", ""), s.land.get(k, {}).get("again", true), farm.rooms_on(k).size()]), int(s.t / 20.0)]
		"raise": return str([s.raise.offers.map(func(o): return o.id), s.raise.jobs.map(func(j): return j.id), farm.raise_rooms().map(func(r): return r.id), farm._closed(1), _rroom])
		"permits": return str(D.PERMIT_ORDER.map(func(k): return [farm.has_permit(k), farm.permit_waits(k), farm.permit_needs(k).map(func(q): return [q.ok, q.text, q.cost]), farm.why_not_permit(k)]))
	return str(best_moves().map(func(m): return [m.id, m.title, m.can, m.cost, m.no]))
func _now_tab(farm) -> void:
	var list := best_moves(); var now: Array = list.filter(func(m): return m.can and m.id != "ring"); var soon: Array = list.filter(func(m): return not m.can and m.no == ""); var shut: Array = list.filter(func(m): return m.no != "")
	if now: head(T("You can do this now"))
	else: say(T("There is no money for a big step yet. Pigs of another company bring some at once, and the telephone rings every few minutes."), INK, 14)
	for m in now: _move_card(m)
	if soon: head(T("When the money is there"))
	for m in soon: _move_card(m)
	if shut: head(T("Closed for the moment"))
	for m in shut: _move_card(m)
	head(T("Autopilot")); say(T("Autopilot can do each of these for you. You choose which ones."), DIM, 13); add(button(T("Open Autopilot"), open_auto, "soft", 13))
func _move_card(m: Dictionary) -> void:
	var c := card(SOFT if m.can else Color("eeece6")); var v := col(4); c.add_child(v); v.add_child(text(m.title, 16, INK, true, true)); if m.gain: v.add_child(text(m.gain, 14, GREEN, true, true))
	v.add_child(text(m.why, 13, DIM, false, true)); if m.no: v.add_child(text(m.no, 13, Color("8a5520"), false, true))
	var h := row(6); v.add_child(h); h.add_child(_move_button(m, 14, true)); if m.go and not (main.farm.move_needs_menu(m) and m.can): h.add_child(button(T("More"), _go_to.bind(m), "soft", 13))
	add(c)

# ---------------------------------------------------------------- land
func see_land(k: String) -> void: var q: Rect2i = D.GROUND[k].rect; main.go("farm"); main.focus = Vector3(q.get_center().x, 0, q.get_center().y); main.far = 34.0
func _land_tab(farm) -> void:
	say(T("Your yard is only the beginning. Rent costs little at first. Buying costs more, and you get %d%% back when you sell.") % roundi(D.GROUND_DEAL.back * 100), INK, 14)
	for k in D.GROUND_ORDER:
		var g = D.GROUND[k]; var mine: bool = farm.has_land(k); var c := card(LEAF if mine else SOFT); var v := col(6); c.add_child(v); add(c); var h := row(8); v.add_child(h); h.add_child(text(g.name, 18, INK, true, true)); h.add_child(button(T("Show me"), see_land.bind(k), "soft", 12))
		if not mine:
			v.add_child(text(g.text, 14, INK, false, true)); var o := row(6); v.add_child(o)
			for way in [["rent", T("Rent, %s") % cash(farm.land_deposit(k)), "soft"], ["own", T("Buy, %s") % cash(farm.land_price(k)), "main"]]:
				var b := button(way[1], func(): if ok(farm.take_land(k, way[0]), "chime"): _again_soon(), way[2], 14); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; o.add_child(b); _live.append(func(): b.disabled = farm.why_not_land(k, way[0]) != "")
			v.add_child(text(T("Rent is %s a minute. You pay %d minutes at the start.") % [cash(farm.land_rent(k)), int(D.GROUND_DEAL.deposit)], 13, DIM, false, true)); continue
		var here: Array = farm.rooms_on(k); var q: Dictionary = farm.s.land[k]
		v.add_child(text((T("You own it.") if q.how == "own" else T("You rent it for %s a minute.") % cash(farm.land_rent(k))) + (T(" %d building%s here.") % [here.size(), "" if here.size() == 1 else T("s")] if here else ""), 14, GREEN, true, true))
		if g.barns: var b := button(T("Build something here"), func(): see_land(k); open_build(), "main" if here else "soft", 14); v.add_child(b)
		if farm.can_sow(k): _crop_box(farm, k, q, v)
		elif g.barns: v.add_child(text(T("Swine fever on one side of the road does not reach the other.") if k == "south" else T("Barns stand here now, so nothing can be sown."), 13, DIM, false, true))
		var e := row(6); v.add_child(e)
		if q.how == "rent": var b := button(T("Buy it, %s") % cash(farm.land_price(k)), func(): if ok(farm.take_land(k, "own"), "chime"): _again_soon(), "soft", 13); e.add_child(b); _live.append(func(): b.disabled = farm.s.money < farm.land_price(k))
		if here.is_empty(): e.add_child(button(T("Give it back") if q.how == "rent" else T("Sell it, %s") % cash(farm.land_back(k)), func(): ok(farm.leave_land(k), "click"), "soft", 13))
	if farm.s.harvest.n: say(T("So far your fields brought in %d harvest%s, %s sacks of feed and %s.") % [farm.s.harvest.n, "" if farm.s.harvest.n == 1 else T("s"), num(farm.s.harvest.sacks), cash(farm.s.harvest.cash)], DIM, 13)
	head(T("Autopilot")); switch(T("Look after the land"), T("Rents or buys land when the yard is full, sows the fields, and brings in the harvest."), "land")
func _crop_box(farm, k: String, q: Dictionary, v: VBoxContainer) -> void:
	if q.crop:
		var g := Graph.new(GREEN, 10.0); var l := text("", 14, INK, false, true); v.add_child(g); v.add_child(l)
		_live.append(func():
			if q.crop == "": return
			g.put(farm.crop_part(k)); l.text = T("%s, ready in %s. It will bring %s.") % [D.CROPS[q.crop].name, clock(farm.crop_left(k)), _yield(farm, k, q.crop)])
		var b := button(T("Sow the same again by itself: %s") % (T("yes") if q.again else T("no")), func(): q.again = not q.again; _last = "", "soft", 13); v.add_child(b); return
	var m: float = farm.muck_share(k); v.add_child(text(T("What do you want to sow? Muck from your pigs covers %d%% of what this field can use, and more muck means a bigger harvest.") % roundi(m * 100), 13, DIM, false, true)); var top: String = farm.best_crop(k)
	for c in D.CROP_ORDER:
		var b := button(T("%s, %s") % [D.CROPS[c].name, cash(farm.crop_cost(k, c))], func(): if ok(farm.sow(k, c), "scoop"): _again_soon(), "main" if c == top else "soft", 14); v.add_child(b); _live.append(func(): b.disabled = farm.s.money < farm.crop_cost(k, c))
		v.add_child(text(T("%s in %d minutes, %s. %s") % [_yield(farm, k, c), int(D.CROPS[c].mins), farm.crop_word(c), D.CROPS[c].text], 13, DIM, false, true))
func _yield(farm, k: String, c: String) -> String: var h: Dictionary = farm.harvest_of(k, c); return T("%d sacks of feed") % h.sacks if h.sacks else cash(h.cash)

# ---------------------------------------------------------------- pigs of another company
func _raise_tab(farm) -> void:
	say(T("Other companies have more pigs than places. They bring the pigs and the feed, you give them a barn and good care, and they pay you for every pig. It costs you nothing to start."), INK, 14)
	for j in farm.s.raise.jobs: _job_card(farm, j)
	var rooms: Array = farm.raise_rooms(); if rooms and not rooms.any(func(r): return r.id == _rroom): _rroom = rooms[0].id
	head(T("Who is asking"))
	if rooms.is_empty():
		say(T("You need an empty, clean barn or growing pen. When one is free, come back here."), Color("8a5520"), 14)
	elif rooms.size() > 1: say(T("Which barn?"), DIM, 13); add(choice(rooms.map(func(r): return [r.id, T("%s, %d places") % [farm.room_name(r), farm.capacity(r)]]), _rroom, func(id): _rroom = id; main.sound.play("click"); _last = ""))
	for o in farm.s.raise.offers:
		var r = farm.room(_rroom) if rooms else null; var c := card(); var h := row(10); c.add_child(h); h.add_child(_badge(o.k, 70.0)); var v := col(4); h.add_child(v); add(c)
		v.add_child(text(farm.rival_name(o.k), 16, INK, true, true)); v.add_child(text(T("%s. %s") % [D.RAISE[o.kind].name, D.RAISE[o.kind].text], 13, DIM, false, true)); v.add_child(text(T("%s for every pig") % cash(o.fee), 14, GREEN, true, true))
		if farm.trust(o.k): v.add_child(text(T("They know you from %d good group%s, so they pay more.") % [farm.trust(o.k), "" if farm.trust(o.k) == 1 else T("s")], 13, DIM, false, true))
		if r == null: continue
		v.add_child(text(T("%d pigs, back in about %d minutes. %s at the start, %s in all.") % [farm.raise_n(o, r), ceili(farm.raise_secs(o, r) / 60.0), cash(farm.raise_first(o, r)), cash(farm.raise_fee(o, r))], 14, INK, false, true))
		var b := button(T("Take them in"), func(): if ok(farm.take_in(o.id, _rroom), "chime"): _again_soon(), "main", 14); v.add_child(b); var l := text("", 13, Color("8a5520"), false, true); v.add_child(l); _live.append(func(): var why: String = farm.why_not_raise(o.id, _rroom); b.disabled = why != ""; l.text = why; l.visible = why != "")
	say(T("If nearly all of them stay alive you get %d%% on top, and that company pays more next time. Every pig you lose beyond that costs %s.") % [roundi(D.RAISING.bonus * 100), cash(D.RAISING.fine)], DIM, 13)
	var n: Dictionary = farm.s.raise.n; if n.jobs: say(T("So far: %d group%s, %s pigs, %s.") % [n.jobs, "" if n.jobs == 1 else T("s"), num(n.pigs), cash(n.cash)], DIM, 13)
	head(T("Autopilot")); switch(T("Fill empty barns this way"), T("Takes in pigs of another company when there is no money to fill a barn yourself."), "raise")
func _job_card(farm, j: Dictionary) -> void:
	var c := card(LEAF); var h := row(10); c.add_child(h); h.add_child(_badge(j.k, 64.0)); var v := col(4); h.add_child(v); add(c); v.add_child(text(T("Pigs from %s") % farm.rival_name(j.k), 16, INK, true, true)); var g := Graph.new(GREEN, 8.0); v.add_child(g); var l := text("", 14, INK, false, true); v.add_child(l)
	_live.append(func():
		var list: Array = farm.guests_in(j); if list.is_empty(): return
		var kg: float = list.reduce(func(n, p): return n + farm.weight(p), 0.0) / list.size(); g.put(clampf(kg / D.READY_KG, 0.0, 1.0)); var left: float = list.reduce(func(n, p): return n + farm.seconds_to_ready(p), 0.0) / list.size()
		l.text = T("%d of %d pigs, about %d kg each. %s to come%s") % [list.size(), j.n, roundi(kg), cash(list.size() * j.fee * (1.0 - D.RAISING.up)), T(", in %s") % clock(left) if left < 3600.0 and left > 1.0 else ""])
	if farm.room(j.room): v.add_child(button(T("Look"), func(): _visit(j.room); open_room(j.room), "soft", 13))

# ---------------------------------------------------------------- permits
func _permit_tab(farm) -> void:
	say(T("Four permits, in any order. Each one opens a new way to earn. Two of them open the land for a meat factory, and three a pig company, even before your first goal."), INK, 14)
	add(text(T("You have %d of 4") % farm.permits(), 16, GREEN if farm.permits() else DIM, true))
	for k in D.PERMIT_ORDER:
		var q = D.PERMITS[k]; var has: bool = farm.has_permit(k); var c := card(LEAF if has else SOFT); var v := col(6); c.add_child(v); add(c); var h := row(8); v.add_child(h); var ic := Icon.new("permit", 24, GREEN if has else DIM); ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; h.add_child(ic); h.add_child(text(q.name, 17, INK, true, true))
		v.add_child(text(q.opens, 14, GREEN if has else INK, has, true))
		if has:
			if k == "green": v.add_child(text(T("Right now that is %s a minute.") % cash(farm.muck_income()), 13, DIM, false, true))
			elif k == "meat": v.add_child(button(T("Open the factory"), open_plant, "soft", 13))
			continue
		v.add_child(text(q.text, 13, DIM, false, true))
		for n in farm.permit_needs(k):
			var o := row(8); v.add_child(o); var t := Icon.new("tick" if n.ok else "dot", 18, GREEN if n.ok else DIM); t.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; o.add_child(t); var w := col(0); o.add_child(w); w.add_child(text(n.text, 14, DIM if n.ok else INK, not n.ok, true)); if n.ok: continue
			w.add_child(text(n.why, 12, DIM, false, true))
			var to: Callable = {"care": open_care, "plant": open_plant}.get(n.do, func(): if ok(farm.permit_step(n.do), "build"): _again_soon(); _last = "")
			var b := button(T("Look") if n.do in ["care", "plant"] else cash(n.cost) if n.cost else T("Do it"), to, "soft", 13); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; o.add_child(b); if not n.do in ["care", "plant"]: _live.append(func(): b.disabled = farm.s.money < n.cost)
		if farm.permit_waits(k):
			var g := Graph.new(YEL, 8.0); var l := text("", 13, DIM, false, true); v.add_child(g); v.add_child(l); _live.append(func(): var x: float = farm.s.plant.check if k == "meat" else farm.s.permit.get(k, {}).get("t", 0.0); g.put(1.0 - clampf(x / D.PERMIT.wait, 0.0, 1.0)); l.text = T("The office is looking at your papers, %s left.") % clock(maxf(0.0, x)))
		elif farm.permit_left(k) == 0:
			var fee: int = D.LICENCE if k == "meat" else farm.permit_fee(k); var b := button(T("Ask for it, %s") % cash(fee), func(): if ok(farm.ask_permit(k), "chime"): _again_soon(), "main", 14); v.add_child(b); _live.append(func(): b.disabled = farm.why_not_permit(k) != "")
	head(T("Autopilot")); switch(T("Ask for permits"), T("Puts right what is missing and asks the office, when there is money to spare."), "permit")

# ---------------------------------------------------------------- the other menus
func open_auto() -> void:
	super(); _more(func():
		head(T("Land, permits and the telephone")); switch(T("Look after the land"), T("Rents or buys land when the yard is full, sows the fields, and brings in the harvest."), "land"); switch(T("Fill empty barns this way") + T(": pigs of other companies"), T("Takes in pigs of another company when there is no money to fill a barn yourself."), "raise")
		switch(T("Ask for permits"), T("Puts right what is missing and asks the office, when there is money to spare."), "permit"); switch(T("Answer the telephone"), T("Says yes when it is worth it, and never spends much."), "calls"), func(): return "")
func open_money() -> void:
	super(); _more(func():
		var q: Dictionary = main.farm.worth_parts(); head(T("What your farm is worth")); add(text(cash(main.farm.worth()), 20, INK, true)); say(T("Your goals look at this, not at the cash. Building something keeps the money in your farm."), DIM, 13)
		for k in q: if absf(q[k]) >= 1.0: var h := row(10); var l := text({"cash": T("Money"), "pigs": T("Your pigs"), "rooms": T("Buildings"), "land": T("Land"), "gear": T("Machines"), "feed": T("Feed"), "debt": T("What you owe"), "company": T("Pig company")}[k], 14, INK, false, true); h.add_child(l); h.add_child(text(cash(q[k]), 14, RED if q[k] < 0.0 else INK)); add(h), func(): return int(main.farm.s.t / 10.0))
func open_room(id: int) -> void:
	super(id); var j: Dictionary = main.farm.host_job(id); if j.is_empty(): return
	_more(func(): if not main.farm.host_job(id).is_empty(): _job_card(main.farm, main.farm.host_job(id)); _box.move_child(_box.get_child(-1), 0), func(): return main.farm.host_job(id).is_empty())
func open_pig(id: int) -> void:
	var farm = main.farm; var p = farm.pig(id); if p == null or not farm.guest(p): super(id); return
	_open(p.name, func():
		var j: Dictionary = farm._job_of(p); var h := row(10); add(h); h.add_child(face(p.breed, 110)); var v := col(3); h.add_child(v); v.add_child(text(D.BREEDS[p.breed].name, 16, INK, true, true)); v.add_child(text(T("Belongs to %s") % farm.rival_name(j.k), 14, DIM, false, true)); var l := text("", 14, INK); v.add_child(l); _live.append(func(): l.text = T("About %d kg") % roundi(farm.seen_kg(p)))
		if p.ill and not p.hid: say(T("%s: %s") % [D.ILLS[p.ill].name, D.ILLS[p.ill].text], RED)
		add(meter(T("Health"), func(): return p.hp / 100.0, GREEN, 0.6)); add(meter(T("Happiness"), func(): return p.mood, PINK, 0.35)); say(T("You are paid %s for this pig, a part at the start and the rest when the lorry takes it back healthy.") % cash(j.fee), DIM, 13)
		add(button(T("Back to the barn"), func(): open_room(p.room), "soft", 14)), func(): return "gone" if farm.pig(id) == null else "%s%s" % [p.ill, p.hid])
	sel_pig = id

# ---------------------------------------------------------------- once, for a farm from an older version
func whats_new_land() -> void:
	_dialog(T("Your farm can grow again"), [T("The card at the left now always shows your best next step, what it costs, and when you can pay for it."), T("Full yard? Rent or buy the west meadow, the field across the road, or the rice terraces, where you grow your own feed. Every barn can be made better twice."), T("No money? Raise pigs for another company. They bring the pigs and the feed, and pay a part at once."),
		T("Four permits open new ways to earn, in any order. Goals now look at what your whole farm is worth, so you never have to stop building."), T("And answer the telephone. One answer always costs nothing.")], [[T("Show me"), open_grow.bind("now")], [T("Later"), func(): pass, "soft"]])
