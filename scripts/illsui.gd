extends "res://scripts/spreadui.gd"
## Screens for the six diseases with a decision of their own: the vaccine plan, a helper with a cough, the closed birth barn, foot-and-mouth, worms.

# ---------------------------------------------------------------- news
## A question with two answers, in the corner. It does not stop the game, and it goes away by itself.
func ask(id: String, t: String, answers: Array, secs: float) -> void:
	for n in _notes.get_children(): if n.get_meta("t", "") == id: return
	var c := card(PLUM, 11, 14, 10); c.custom_minimum_size.x = 330; c.set_meta("t", id); c.mouse_filter = Control.MOUSE_FILTER_STOP; var v := col(7); c.add_child(v); v.add_child(text(t, 15, PAPER, false, true)); var h := row(8); v.add_child(h)
	for a in answers: var b := button(a[0], func(): c.queue_free(); a[1].call(), a[2], 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
	_notes.add_child(c); var tw := c.create_tween(); tw.tween_interval(secs); tw.tween_property(c, "modulate:a", 0.0, 0.4); tw.tween_callback(c.queue_free)
func farm_news(kind: String, d: Dictionary) -> void:
	var farm = main.farm; match kind:
		"cough":
			main.sound.play("radio"); ask("cough", T("%s came to work with the flu. Pigs can catch it from people.") % d.name, [[T("Send home, on pay"), func(): farm.let_cough("home"), "main"], [T("Keep at work"), func(): farm.let_cough("work"), "soft"]], Ill.EPI.ask)
		"sent_home": note(T("%s rests at home for a week") % d.name)
		"kept_out": if d.by != "home": note(Ill.KEPT[d.by] % D.ILLS[d.ill].short)
		"parvo": main.sound.play("no", -8.0); offer(T("%s lost %d piglets before birth. That is parvovirus, and a vaccine before mating prevents it") % [d.name, d.n], T("Vaccine plan"), Callable(self, "open_plan_shots"))
		"dewormed": if not farm.s.shots.worm: note(T("Worms and mites treated, %s") % cash(d.cost))
		"shut": main.sound.play("chime"); note(T("The birth barn is closed. Nobody walks from litter to litter without need"))
		"fmd_near":
			main.sound.play("radio")
			if farm.shot_bill("fmd") > 0 and not farm.s.shots.fmd: offer(T("Foot-and-mouth disease has been found at %s. There is still time to vaccinate your herd") % d.where, T("Vaccinate, %s") % cash(d.bill), func(): farm.set_shot("fmd", true); main.sound.play("chime"); note(T("The vet comes round with the vaccine")))
			else: radio(T("Foot-and-mouth disease has been found at %s. Your pigs are being vaccinated.") % d.where)
		"fmd_here": if not farm.s.auto.vet: main.sound.play("no"); fmd_dialog()
		"fmd_found": note(T("The vets found foot-and-mouth disease themselves, and pay less for the pigs"), true)
		"fmd_cleared": main.sound.play("radio"); offer(T("Foot-and-mouth: the vets took %d pigs and paid %s. No lorry may come for %d days") % [d.n, cash(d.paid), ceili(farm.s.epi.ban / D.DAY)], T("See"), func(): health_view(true))
		"fmd_caught": main.sound.play("no"); _dialog(T("It came out"), [T("Somebody saw the lame pigs and called the vets. The fine is %s, they pay nothing for the pigs they take, and the whole village talks about it.") % cash(d.fine)], [[T("Back to work"), func(): pass]])
		"ban_over": main.sound.play("chime"); note(T("Lorries may come and go again"))
		"fmd_over": note(T("Your farm is free of foot-and-mouth disease"))
func open_plan_shots() -> void: open_vet()
func fmd_dialog() -> void:
	var farm = main.farm; var g: Dictionary = farm.s.epi.fmd; if g.get("stage", "") not in ["here", "hidden"]: return
	var n: int = farm.fmd_ring().size()
	_dialog(T("Foot-and-mouth disease on your farm"), [
		T("Your pigs are suddenly lame, with blisters on the snout and feet. It races through a herd and there is no treatment. People cannot catch it."),
		T("The law says: report it today. The vets then take the %d pigs of the sick pens and pay %s. Everyone else gets the vaccine, and no lorry may come for %d days. Your contracts wait.") % [n, cash(farm.fmd_pay(Ill.FMD.pay)), ceili(Ill.FMD.ban / D.DAY)],
		T("Keeping quiet is against the law. Most pigs get over it, but it spreads. If it comes out, you pay a fine, get nothing for the pigs, and lose your good name.")],
		[[T("Report it"), func(): ok(farm.report_fmd(), "chime")], [T("Keep quiet"), func(): farm.hide_fmd(), "soft"]])
	reading = true      # the farm waits for the answer

# ---------------------------------------------------------------- the vaccine plan, in Medicine
func open_vet() -> void:
	super(); _more(func():
		var c := _shots_card(main.farm); add(c); _box.move_child(c, 0),
	func(): var s = main.farm.s; return str([s.shots, s.epi.rest]) + str(Ill.SHOTS.keys().map(func(k): return main.farm.shot_bill(k))))
func _shots_card(farm) -> Control:
	var c := card(Color("e6eef0")); var v := col(6); c.add_child(v); v.add_child(text(T("Vaccine plan"), 18, INK, true)); v.add_child(text(T("What you switch on, the vet does by itself from now on."), 13, DIM, false, true))
	for k in Ill.SHOTS:
		var on: bool = farm.s.shots[k]; var h := row(8); v.add_child(h); var t := col(0); h.add_child(t); t.add_child(text(Ill.SHOTS[k].name, 15, INK, true, true)); t.add_child(text(Ill.SHOTS[k].text, 13, DIM, false, true))
		var bill: int = farm.shot_bill(k); if not on and bill: t.add_child(text(T("%s for the pigs that need it now.") % cash(bill), 13, INK, false, true))
		var b := button(T("On") if on else T("Off"), func(): farm.set_shot(k, not on); main.sound.play("click"); refresh(), "green" if on else "soft", 13); b.custom_minimum_size.x = 56; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b)
	if farm.s.shots.values().any(func(q): return not q): v.add_child(button(T("Switch the whole plan on"), func(): farm.shot_all(); main.sound.play("chime"); refresh(), "main", 14))
	v.add_child(text(T("A helper with the flu"), 15, INK, true)); v.add_child(choice([["ask", T("Ask me")], ["home", T("Send home")], ["work", T("Keep at work")]], farm.s.epi.rest, func(k): farm.s.epi.rest = k; main.sound.play("click"); refresh()))
	v.add_child(text(T("People give flu to pigs, and get it back from them. A week at home costs the wage and a pair of hands."), 13, DIM, false, true)); return c

# ---------------------------------------------------------------- the Illness menu
func open_health() -> void:
	super(); _more(func():
		var farm = main.farm; var e: Dictionary = farm.s.epi; var at := 1; var put := func(c: Control) -> void: add(c); _box.move_child(c, mini(at, _box.get_child_count() - 1))
		# Each one goes on top of the last, so the most urgent comes at the end.
		var worst: Array = farm.worm_rooms(0.3); if worst: worst.sort_custom(func(a, b): return a.pests > b.pests); put.call(_worm_card(farm, worst[0]))
		for r in farm.s.rooms: if farm.can_shut(r): put.call(_shut_card(farm, r))
		if e.ban > 0.0: var c := card(ROSE); var l := text("", 14, RED, true, true); c.add_child(l); put.call(c); _live.append(func(): l.text = T("Foot-and-mouth: no lorry may come or go for %d more days.") % ceili(farm.s.epi.ban / D.DAY))
		if e.fmd.get("stage", "") == "near" and e.fmd.where != "": put.call(_near_card(farm))
		if e.fmd.get("stage", "") in ["here", "hidden"] and e.fmd.told: put.call(_law_card(farm)),
	func(): var farm = main.farm; var e: Dictionary = farm.s.epi; return str([e.fmd.get("stage", ""), e.fmd.get("told", false), e.ban > 0.0, farm.s.shots.fmd, farm.fmd_pigs().size(), farm.worm_rooms(0.3).map(func(r): return r.id), farm.s.rooms.filter(func(r): return farm.can_shut(r)).map(func(r): return r.id)]))
func _near_card(farm) -> Control:
	var c := card(WARM); var v := col(4); c.add_child(v); v.add_child(text(T("Foot-and-mouth disease is near"), 17, INK, true, true)); v.add_child(text(Ill.CATCH.fmd.how, 13, DIM, false, true)); var bill: int = farm.shot_bill("fmd")
	if farm.s.shots.fmd: v.add_child(text(T("Your herd is getting the vaccine."), 14, GREEN, true, true))
	else: v.add_child(button(T("Vaccinate the herd, %s") % cash(bill), func(): farm.set_shot("fmd", true); main.sound.play("chime"); refresh(), "main", 14))
	return c
func _law_card(farm) -> Control:
	var c := card(ROSE); var v := col(4); c.add_child(v); v.add_child(text(T("Foot-and-mouth disease must be reported"), 17, RED, true, true)); v.add_child(text(T("The vets would take %d pigs and pay %s.") % [farm.fmd_ring().size(), cash(farm.fmd_pay(Ill.FMD.pay))], 14, INK, false, true)); v.add_child(button(T("Decide"), fmd_dialog, "main", 14)); return c
func _worm_card(farm, r) -> Control:
	var c := card(WARM); var v := col(4); c.add_child(v); v.add_child(text(T("Worms and mange in the %s") % farm.low(farm.room_name(r)), 16, INK, true, true)); var l := text("", 13, DIM, false, true); v.add_child(l); _live.append(func(): l.text = T("They eat about %s of growth a month here. Treated pigs wait %d days before they can be sold.") % [cash(farm.worm_loss(r)), Ill.PESTS.days])
	var h := row(8); v.add_child(h); h.add_child(button(T("Treat, %s") % cash(farm.worm_cost(r)), func(): if ok(farm.deworm(r.id), "chime"): refresh(), "main", 13))
	if not farm.s.shots.worm: h.add_child(button(T("Always do this"), func(): farm.set_shot("worm", true); main.sound.play("chime"); refresh(), "soft", 13))
	return c
func _shut_card(farm, r) -> Control:
	var c := card(ROSE); var v := col(4); c.add_child(v); v.add_child(text(T("Piglet diarrhoea in the %s") % farm.low(farm.room_name(r)), 16, RED, true, true)); v.add_child(text(T("Close it for %d days: nobody moves in, and people change boots between litters. That slows it down four times. It costs money, and mothers who are due wait outside.") % ceili(Ill.PED.shut / D.DAY), 13, DIM, false, true))
	v.add_child(button(T("Close it, %s") % cash(farm.shut_cost(r)), func(): if ok(farm.shut_barn(r.id)): refresh(), "main", 13)); return c
func open_room(id: int) -> void:
	super(id); var farm = main.farm; var r = farm.room(id); if r == null or not r.kind in D.PENS or _title.text != farm.room_name(r): return
	_more(func():
		var o = farm.room(id); if o == null: return
		if farm.can_shut(o): var q := _shut_card(farm, o); add(q); _box.move_child(q, mini(1, _box.get_child_count() - 1))
		elif farm.shut(o): var c := card(SOFT); var l := text("", 14, INK, true, true); c.add_child(l); add(c); _box.move_child(c, mini(1, _box.get_child_count() - 1)); _live.append(func(): l.text = T("Closed because of piglet diarrhoea, for %d more days.") % maxi(0, ceili((o.shut - farm.s.t) / D.DAY)))
		if farm._pests(o) > 0.3 and not farm._by.get(id, []).is_empty(): var c := _worm_card(farm, o); add(c); _box.move_child(c, mini(2, _box.get_child_count() - 1)),
	func(): var o = farm.room(id); return "" if o == null else str([farm.can_shut(o), farm.shut(o), farm._pests(o) > 0.3]))

# ---------------------------------------------------------------- words
func _risk_word(q: Dictionary) -> String:
	if q.ills.is_empty() and q.why[0][0] in ["pests", "fmd"]: return T("At risk: %s") % {"pests": T("worms and mange"), "fmd": T("foot-and-mouth is near")}[q.why[0][0]]
	return super(q)
func _risk_line(w: Array) -> String:
	match w[0]:
		"pests": return T("Worms and mites have built up. The pigs scratch, and part of the feed is wasted.")
		"fmd": return T("Foot-and-mouth disease is near, and these pigs have no vaccine.")
	return super(w)
func _curb_done(c: Array):
	var farm = main.farm; if c[0] == "home": return farm.s.epi.rest == "home"
	return farm.s.shots[c[0].substr(5)] if c[0].begins_with("shot_") else super(c)
func _curb_row(c: Array) -> Control:
	if not (c[0] == "home" or c[0].begins_with("shot_")) or _curb_done(c): return super(c)
	var farm = main.farm; var h := row(8); var ic := Icon.new("dot", 20, Color("8a5520")); ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; h.add_child(ic); var v := col(0); h.add_child(v); v.add_child(text(Ill.CURB[c[0]][0], 15, INK, true, true)); v.add_child(text(Ill.CURB[c[0]][1], 13, DIM, false, true))
	var b := button(T("From now on"), func(): farm.follow(c[0]); main.sound.play("chime"); note(T("Done")), "soft", 13); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b); return h
func open_pig(id: int) -> void:
	super(id); var p = main.farm.pig(id); if p == null or sel_pig != id: return
	_more(func():
		var q = main.farm.pig(id); if q == null: return
		if q.get("thin", false): say(T("It had circovirus. It stays thin and pale, grows slowly and sells for less."), DIM, 13)
		if q.ill and not q.get("hid", false) and not main.farm.can_treat(q.ill) and q.ill != "asf": say(T("No medicine helps. Rest does: most are well again after a week.") if q.ill == "flu" else T("No medicine helps. The law says it must be reported.") if q.ill == "fmd" else T("No medicine helps. A jab as a piglet prevents it."), INK, 14)
		elif q.ill == "ped" and q.get("nursed", false): say(T("It has had water with salts. Now it has to get through by itself."), INK, 14),
	func(): var q = main.farm.pig(id); return "" if q == null else str([q.ill, q.get("thin", false), q.get("nursed", false)]))
