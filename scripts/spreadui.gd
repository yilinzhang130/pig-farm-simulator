extends "res://scripts/vetui.gd"
## The health view and the Illness menu: who is ill, who caught it from whom, where the risk is, and the story of every outbreak.
const Ill = preload("res://scripts/illness.gd")
var health := false              # the health view is on
var _tags := {}                  # words over pens and people, only for illness
var _legend: PanelContainer

func _make_hud() -> void:
	super()
	var b := button(T("Health view"), func(): health_view()); b.custom_minimum_size = Vector2(0, 46); b.tooltip_text = lines(T("Shows who is ill, who could catch it, and where the risk is. H does the same.")); _hud.right.add_child(b); _hud.right.move_child(b, 0); _hud.b_health = b
	_legend = PanelContainer.new(); _legend.add_theme_stylebox_override("panel", sb(PLUM, 14, 14, 7)); _legend.position = Vector2(332, 90); _legend.visible = false; _legend.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(_legend); _root.move_child(_legend, _signs.get_index() + 1)
	var h := row(16); _legend.add_child(h)
	for q in [[Ill.RED, T("Ill, and catching")], [Ill.AMBER, T("Could catch it")], [Ill.BLUE, T("Protected")], [Ill.GREEN, T("Clear")], [Ill.PLAIN, T("Ill, but not catching")]]: var o := row(6); o.add_child(Icon.new("dot", 18, q[0])); o.add_child(text(q[1], 14, PAPER, true)); h.add_child(o)
func health_view(on := not health) -> void:
	health = on; if on: main.back(); open_health()
	refresh()
func refresh() -> void:
	super()
	var open: Array = main.farm.s.sick.open.filter(func(o): return o.seen and main.farm.catching(o.ill)) if main.farm.s.has("sick") else []; var n: int = open.reduce(func(k, o): return k + main.farm.still_ill(o).size(), 0)
	var b: Button = _hud.b_health; var t: String = T("Health view") + (": %d" % n if n else ""); var look := "on" if health else "red" if n else "plum"
	if b.text != t: b.text = t
	if b.get_meta("look", "") != look:
		b.set_meta("look", look); var c: Color = {"on": PINK, "red": Color("a8402f"), "plum": PLUM}[look]; for st in [["normal", c], ["hover", c.lightened(0.12)], ["pressed", c.darkened(0.12)]]: b.add_theme_stylebox_override(st[0], sb(st[1], 12, 14, 6))
		for k in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(k, INK if look == "on" else PAPER)
	_legend.visible = health and main.playing and main.firm.place == "farm"

# ---------------------------------------------------------------- words over the farm
func _draw_signs() -> void:
	super()
	var farm = main.farm; var seen := {}
	if health: for k in _pins: if not _pins[k].kind in ["treat", "isolate", "look", "vacc", "jabs", "clean", "wash"]: _pins[k].visible = false
	for w in farm.s.staff:
		var ill: String = farm.carries(w); if ill: _tag(seen, "w%d" % w.id, "isolate", (T("You carry %s") % D.ILLS[ill].short if w.you else T("%s carries %s") % [w.name, D.ILLS[ill].short]), Color("d5705c"), Vector3(w.x, 1.75, w.y), func(): health_view(true), T("Germs travel on hair, hands and boots. The red footprints show where they have been carried."))
	if health:
		for r in farm.s.rooms:
			if farm._by.get(r.id, []).is_empty() or not main.spread._risk.has(r.id): continue
			var q: Dictionary = main.spread._risk[r.id]; if q.level == 0: continue
			_tag(seen, "r%d" % r.id, "isolate" if q.level == 2 else "look", _risk_word(q), Color("d5705c") if q.level == 2 else Color("e3ae45"), Vector3(r.x + r.w / 2.0, 0.6, r.y + r.h - 0.2), open_room.bind(r.id), T("Click to see why."))
	for k in _tags.keys(): if not seen.has(k): _tags[k].queue_free(); _tags.erase(k)
func _tag(seen: Dictionary, key: String, icon: String, word: String, c: Color, where: Vector3, f: Callable, why: String) -> void:
	seen[key] = true
	if _tags.has(key) and _tags[key].back != c: _tags[key].queue_free(); _tags.erase(key)
	if not _tags.has(key): var made := Sign.new(icon, "", c, bold); made.tooltip_text = lines(why); _signs.add_child(made); _tags[key] = made; made.tapped = f
	var pin = _tags[key]; pin.say(word); var k: float = clampf(1.25 - main._far / 110.0, 0.78, 1.05); pin.visible = not main.cam.is_position_behind(where); pin.scale = Vector2(k, k); pin.position = main.cam.unproject_position(where) - Vector2(pin.size.x / 2.0, 42) * k
func _risk_word(q: Dictionary) -> String:
	if q.ills: var k: String = q.ills.keys()[0]; return T("%d with %s") % [q.ills[k], D.ILLS[k].short] if q.ills.size() == 1 else T("%d ill, %d illnesses") % [q.ills.values().reduce(func(a, b): return a + b, 0), q.ills.size()]
	return T("At risk: %s") % {"walk": T("no showers"), "muck": T("muck"), "trod": T("dirty clothes"), "crowd": T("crowded"), "mix": T("mixed groups"), "germs": T("needs washing"), "fever": T("swine fever is near")}[q.why[0][0]]
func _risk_line(w: Array) -> String:
	return {"walk": T("Pigs are ill in the %s, and people walk over without a shower.") % main.farm.low(D.ROOMS[w[1]].name) if w[0] == "walk" else "", "muck": T("There is muck on the floor. Dysentery lives in it."), "trod": T("People came in here without a shower and clean clothes."), "crowd": T("The pigs are crowded, and share every cough."), "mix": T("Two groups are mixed here. Older pigs pass illness to younger ones."), "germs": T("Germs have built up. Only washing the empty barn clears them."), "fever": T("African swine fever is in your area, and not every way in is closed.")}[w[0]]

# ---------------------------------------------------------------- news
func new_case(d: Dictionary) -> void:
	var farm = main.farm; if d.ill == "asf": return            # it has news of its own
	var r = farm.room(d.room); var where: String = farm.low(farm.room_name(r)) if r else ""; var ill: String = D.ILLS[d.ill].short; var by: String = {"ears": T("Microphones"), "camera": T("Camera"), "rover": T("Robot")}.get(d.by, ""); var from: String = d.src.get("name", "")
	if not farm.catching(d.ill): note((by + T(": ") if by else "") + T("%s has %s. Other pigs cannot catch it") % [d.name, ill]); return
	if d.first:
		main.sound.play("no", -8.0); offer((by + T(": ") if by else "") + (T("First case: %s in the %s has %s. %d pigs beside it can catch it") % [d.name, where, ill, d.risk] if d.risk else T("First case: %s in the %s has %s") % [d.name, where, ill]), T("See"), func(): health_view(true)); return
	pop(T("From %s") % from if from else T("Ill too"), Vector3(d.x, 0.9, d.y), Color("f0b0a0"))
	if d.n % 5 == 0: note(T("%s has spread to %d pigs") % [ill.left(1).to_upper() + ill.substr(1), d.n], true)
	elif d.n < 5: note(T("%s caught %s from %s") % [d.name, ill, from] if from else T("%s has %s too") % [d.name, ill], true)
func story_news(d: Dictionary) -> void:
	offer((T("The %s outbreak is over: %d ill, %d died") if d.lost else T("The %s outbreak is over: %d ill, none died")) % ([D.ILLS[d.ill].short, d.n, d.lost] if d.lost else [D.ILLS[d.ill].short, d.n]), T("What happened"), _tell.bind(d.id))
func _tell(id: int) -> void: for q in main.farm.s.sick.past: if q.id == id: story_dialog(q)
## How it began, how it travelled, and what would have stopped it.
func tale(q: Dictionary) -> Array:
	var farm = main.farm; var name_of := func(id: int, k: String) -> String: var r = farm.room(id); return farm.low(farm.room_name(r) if r else D.ROOMS[k].name)
	var out := [T("It began with %s in the %s. %s") % [q.first, name_of.call(q.room, q.where), Ill.BEGAN.get(q.way, Ill.BEGAN.outside)]]
	if q.beside: out.append(T("%d caught it from a pig beside them.") % q.beside)
	for h in q.hops: out.append((T("You carried it from the %s to the %s on your clothes: %d ill there.") % [name_of.call(h.a, h.from), name_of.call(h.b, h.to), h.n]) if h.you else (T("%s carried it from the %s to the %s: %d ill there.") % [h.who, name_of.call(h.a, h.from), name_of.call(h.b, h.to), h.n]))
	out.append(T("%d ill, %d died. It was over after %s.") % [q.n, q.lost, clock(q.secs)] if q.lost else T("%d ill, and none of them died. It was over after %s.") % [q.n, clock(q.secs)]); return out
func _curb_line(c: Array) -> String:
	var w: Array = Ill.CURB[c[0]]; return w[1] % ([main.farm.low(D.VACCINES[c[1]].name), c[2]] if c[0] == "vaccine" else [clock(c[1])]) if c[0] in ["vaccine", "soon"] else w[1]
## In place now, or not yet. Null when there is no switch for it.
func _curb_done(c: Array):
	var farm = main.farm; match c[0]:
		"shower": return farm.s.hyg.rule == "every"
		"wheel", "fence", "boots": return farm.has_guard(c[0])
		"quarantine": return not farm.rooms_of("quarantine").is_empty()
	return null
func _curb_row(c: Array) -> Control:
	var farm = main.farm; var done = _curb_done(c); var h := row(8); var ic := Icon.new("tick" if done == true else "dot", 20, GREEN if done == true else Color("8a5520")); ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; h.add_child(ic); var v := col(0); h.add_child(v); v.add_child(text(Ill.CURB[c[0]][0] + (T(". In place now") if done == true else ""), 15, INK, true, true)); v.add_child(text(_curb_line(c), 13, DIM, false, true))
	if done == false:
		var b: Button = button(T("Everybody showers"), func(): ok(farm.set_showers("every"), "chime"), "soft", 13) if c[0] == "shower" else button(T("Build one, %s") % cash(farm.build_cost("quarantine", Rect2i(0, 0, 3, 3))), func(): ok(farm.auto_build("quarantine", Vector2i(3, 3)), "build"), "soft", 13) if c[0] == "quarantine" else button(T("Buy, %s") % cash(D.GUARD[c[0]].cost), func(): ok(farm.buy_guard(c[0]), "build"), "soft", 13)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b)
	return h
func story_dialog(q: Dictionary) -> void:
	_dialog(T("What happened: %s") % main.farm.low(D.ILLS[q.ill].name), tale(q), [[T("Back to work"), func(): pass], [T("Open Illness"), func(): health_view(true), "soft"]])
	if q.curbs.is_empty(): return
	var v: Node = _over.get_child(1).get_child(0).get_child(0); var at := v.get_child_count() - 1; var add_ := func(c: Control) -> void: v.add_child(c); v.move_child(c, at + v.get_child_count() - 1 - at - 1)
	add_.call(text(T("What would have stopped it"), 18, INK, true)); for c in q.curbs: add_.call(_curb_row(c))
func plague_over(d: Dictionary) -> void:
	super(d); if d.clean: return
	for o in main.farm.s.sick.open + main.farm.s.sick.past:
		if o.ill != "asf": continue
		var q: Dictionary = main.farm.story(o) if o.has("cases") else o; var v: Node = _over.get_child(1).get_child(0).get_child(0); var i := 1
		for l in tale(q).slice(0, -1): var t := text(l, 16, INK, false, true); v.add_child(t); v.move_child(t, i); i += 1
		for c in q.curbs: var w := _curb_row(c); v.add_child(w); v.move_child(w, v.get_child_count() - 2)
		return

# ---------------------------------------------------------------- the Illness menu
func open_health() -> void:
	_open(T("Illness on your farm"), func():
		var farm = main.farm; var s = farm.s; var open: Array = s.sick.open.filter(func(o): return o.seen)
		var bt := button(T("Close the health view") if health else T("Show it on the farm"), func(): health = not health; refresh(); _redraw(), "soft", 13); add(bt)
		if open.is_empty(): say(T("No pig is ill right now, as far as anybody knows."), INK, 15)
		for o in open: _open_card(farm, o)
		head(T("Where the risk is")); var worst: Array = s.rooms.filter(func(r): return not farm._by.get(r.id, []).is_empty()).map(func(r): return [r, farm.room_risk(r)]).filter(func(q): return q[1].level > 0); worst.sort_custom(func(a, b): return a[1].level > b[1].level or a[1].level == b[1].level and a[1].why.size() > b[1].why.size())
		if worst.is_empty(): say(T("Every pen is clean, roomy and clear."), GREEN, 14)
		for q in worst.slice(0, 6):
			var c := card(ROSE if q[1].level == 2 else WARM, 10, 10, 7); var h := row(8); c.add_child(h); var v := col(1); h.add_child(v); v.add_child(text(farm.room_name(q[0]) + T(": ") + _risk_word(q[1]), 15, RED if q[1].level == 2 else INK, true, true)); for w in q[1].why.slice(0, 3): v.add_child(text(_risk_line(w), 13, DIM, false, true))
			var b := button(T("Look"), _visit.bind(q[0].id), "soft", 13); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b); add(c)
		if s.sick.past:
			head(T("What happened before"))
			for q in s.sick.past.slice(0, 5): var h := row(8); var v := col(0); h.add_child(v); v.add_child(text(D.ILLS[q.ill].name, 15, INK, true, true)); v.add_child(text(T("%d ill, %d died, %s ago") % [q.n, q.lost, clock(s.t - q.t - q.secs)], 13, DIM)); h.add_child(button(T("Story"), story_dialog.bind(q), "soft", 13)); add(h)
		head(T("Which illnesses are catching"))
		for i in D.ILLS: var v := col(0); var h := row(8); v.add_child(h); h.add_child(text(D.ILLS[i].name, 15, INK, true, true)); h.add_child(text(T("Catching") if Ill.CATCH[i].on else T("Not catching"), 13, RED if Ill.CATCH[i].on else GREEN, true)); v.add_child(text(Ill.CATCH[i].how, 13, DIM, false, true)); add(v),
	func(): var farm = main.farm; return "%s%s%s" % [health, farm.s.sick.open.map(func(o): return [o.id, o.seen, farm.known(o), farm.still_ill(o).size()]), farm.s.sick.past.size()] + str(farm.s.rooms.map(func(r): var q: Dictionary = farm.room_risk(r); return [q.level, q.ills.size(), q.why.size()])))
func _open_card(farm, o: Dictionary) -> void:
	var on: bool = farm.catching(o.ill); var c := card(ROSE if on else SOFT); var v := col(4); c.add_child(v); var ill_now: Array = farm.still_ill(o); var n: int = farm.known(o)
	v.add_child(text(D.ILLS[o.ill].name, 17, RED if on else INK, true, true)); v.add_child(text(T("%d ill now, %d in all, %d died.") % [ill_now.size(), n, o.lost] if o.lost else T("%d ill now, %d in all.") % [ill_now.size(), n] , 14, INK, true, true))
	if on:
		var a: Dictionary = o.cases.filter(func(q): return q.seen)[0]; v.add_child(text(T("First seen in %s, in the %s.") % [a.name, farm.low(D.ROOMS[o.kinds.get(a.room, "grow")].name)], 14, INK, false, true)); v.add_child(text(T("How it travels: ") + Ill.CATCH[o.ill].how, 13, DIM, false, true))
		var near := {}; for q in ill_now: near[q.room] = true
		var could: int = near.keys().reduce(func(k, rid): return k + farm._by.get(rid, []).filter(func(p): return farm.can_catch(p, o.ill)).size(), 0); if ill_now: v.add_child(text(T("%d pigs beside them could catch it.") % could, 14, RED if could else GREEN, true, true))
	if ill_now: var rid: int = ill_now[0].room; v.add_child(button(T("Go to the pen"), _visit.bind(rid), "main", 13))
	add(c)

# ---------------------------------------------------------------- one pig, one pen
func _origin(p) -> String:
	var q: Dictionary = p.get("src", {}); if q.is_empty(): return ""
	match q.way:
		"pig": return T("Caught from %s, %s ago.") % [q.name, clock(p.ill_t)]
		"boots": return (T("You carried it in on your clothes, %s ago.") % clock(p.ill_t)) if q.get("you", false) else T("%s carried it in on clothes and boots, %s ago.") % [q.get("who", T("Somebody")), clock(p.ill_t)]
	return Ill.BEGAN.get(q.way, Ill.BEGAN.outside)
func _spread_card(farm, p) -> Control:
	var on: bool = farm.catching(p.ill); var c := card(ROSE if on else SOFT); var v := col(3); c.add_child(v); v.add_child(text(T("Catching") if on else T("Not catching"), 16, RED if on else GREEN, true)); var l := text("", 14, INK, false, true); v.add_child(l); _live.append(func(): l.text = _origin(p))
	v.add_child(text(Ill.CATCH[p.ill].how, 13, DIM, false, true))
	if on:
		var n := text("", 14, INK, true, true); v.add_child(n); _live.append(func(): var k: int = farm.at_risk(p); n.text = T("%d pigs in this pen could catch it.") % k if k else T("Nobody else in this pen can catch it."); n.add_theme_color_override("font_color", RED if k else GREEN))
		v.add_child(button(T("See where it spreads"), func(): health_view(true), "soft", 13))
	return c
func open_pig(id: int) -> void: super(id); _spread_part(id)
func open_sow(id: int) -> void: super(id); _spread_part(id)
func _spread_part(id: int) -> void:
	var p = main.farm.pig(id); if p == null or sel_pig != id: return
	_more(func():
		var q = main.farm.pig(id); if q == null or q.ill == "" or q.get("hid", false): return
		var c := _spread_card(main.farm, q); add(c); _box.move_child(c, mini(2, _box.get_child_count() - 1)),
	func(): var q = main.farm.pig(id); return "" if q == null else q.ill)
func open_room(id: int) -> void:
	super(id); var farm = main.farm; var r = farm.room(id); if r == null or not (r.kind in D.PENS or r.kind == "quarantine") or _title.text != farm.room_name(r): return
	_more(func():
		var o = farm.room(id); if o == null: return
		var q: Dictionary = farm.room_risk(o); if q.level == 0 or farm._by.get(id, []).is_empty(): return
		var c := card(ROSE if q.level == 2 else WARM); var v := col(3); c.add_child(v); v.add_child(text(_risk_word(q), 16, RED if q.level == 2 else INK, true, true))
		for k in q.ills: var could: int = farm._by[id].filter(func(p): return farm.can_catch(p, k)).size(); v.add_child(text(T("%s: %d more here could catch it.") % [D.ILLS[k].name, could], 14, INK, false, true))
		for w in q.why: v.add_child(text(_risk_line(w), 13, DIM, false, true))
		v.add_child(button(T("Health view"), func(): health_view(true), "soft", 13)); add(c); _box.move_child(c, mini(1, _box.get_child_count() - 1)),
	func():
		var o = farm.room(id); if o == null: return "gone"
		var q: Dictionary = farm.room_risk(o); return str([q.ills, q.why]))
