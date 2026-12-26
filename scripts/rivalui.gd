extends "res://scripts/companyui.gd"
## The Rivals menu: what they want from you, who is the largest, and a page for each of the six companies.
const RivalLook = preload("res://scripts/rivallook.gd")
var _bosses := {}
var _bids := {}                  # the envelopes that were opened last
var _bar_w := 0.0

func hue(k: String) -> Color: return Color(D.RIVALS[k].hue) if k else PINK
## The boss of a rival company, as a small picture.
func boss(k: String, w := 84.0) -> TextureRect:
	if not _bosses.has(k):
		var v := SubViewport.new(); v.size = Vector2i(260, 260); v.own_world_3d = true; v.transparent_bg = true; v.msaa_3d = Viewport.MSAA_4X; v.render_target_update_mode = SubViewport.UPDATE_ONCE; add_child(v)
		var p := M.human(false, D.RIVALS[k].seed, "boss:%s:%s" % [D.RIVALS[k].look, D.RIVALS[k].hue]); p.rotation.y = 0.30; v.add_child(p)
		var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-34, 32, 0); l.light_energy = 1.35; l.shadow_enabled = true; v.add_child(l)
		var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0, 0, 0, 0); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("fff3ea"); e.ambient_light_energy = 0.70; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_white = 2.5; e.tonemap_exposure = 0.6 if Web.simple() else 1.0; var we := WorldEnvironment.new(); we.environment = e; v.add_child(we)
		var c := Camera3D.new(); c.fov = 15.0; v.add_child(c); c.look_at_from_position(Vector3(0.0, 1.26, 1.75), Vector3(0.0, 1.10, 0)); _again(v); _bosses[k] = v.get_texture()
	var t := TextureRect.new(); t.texture = _bosses[k]; t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.custom_minimum_size = Vector2(w, w); t.mouse_filter = Control.MOUSE_FILTER_IGNORE; return t
func _badge(k: String, w := 84.0) -> PanelContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", sb(hue(k).lerp(PAPER, 0.62), 12, 0, 0)); p.clip_contents = true; p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; p.add_child(boss(k, w)); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; return p
func refresh() -> void:
	super(); var farm = main.farm; var v: Dictionary = farm.s.riv; _hud.dot_rivals.visible = not v.open.is_empty() and not farm.s.auto.rivals; _fit_bar()
	for n in _notes.get_children(): if n.has_meta("riv") and (farm.matter(n.get_meta("riv")).is_empty() or (_panel.visible and _title.text == T("Rivals"))): n.queue_free()
## A message that waits for an answer, and goes away once it is answered.
func ask_rival(m: Dictionary) -> void:
	offer(main.farm.matter_text(m).title, T("Answer"), open_rivals); if _notes.get_child_count(): _notes.get_child(-1).set_meta("riv", m.id)
## Every tool stays in reach, also next to an open menu or in a small window.
func _fit_bar() -> void:
	var list: Array = _bar.get_child(0).get_children().filter(func(b): return b.visible); var free: float = get_viewport().get_visible_rect().size.x - (404.0 if _panel.visible else 0.0) - 58.0; var w := clampf(floorf(free / list.size()) - 5.0, 46.0, 66.0)
	var shift := -202.0 if _panel.visible else 0.0; _bar.offset_left = shift; _bar.offset_right = shift; if w == _bar_w and _bar.get_meta("n", 0) == list.size(): return
	_bar_w = w; _bar.set_meta("n", list.size())
	for b in _bar.get_child(0).get_children():
		b.custom_minimum_size.x = w; b.size.x = w; var l: Label = b.get_child(0).get_child(1); l.add_theme_font_size_override("font_size", (13 if l.text.length() < 9 else 12) - (0 if w > 64.0 else 1 if w > 58.0 else 2)); b.get_child(1).position.x = w - 15.0
	_bar.reset_size()

# ---------------------------------------------------------------- the Rivals menu
func open_rivals() -> void:
	main.farm.s.tips.rivals_seen = true
	_open(T("Rivals"), func():
		var farm = main.farm; var v: Dictionary = farm.s.riv; if _bids: _envelopes()
		for m in v.open: _matter_card(farm, m)
		_running(farm, v)
		if v.open.is_empty() and _bids.is_empty(): say(T("Six other companies want the same buyers, land and people as you. When one of them wants something, it is here.") if farm.s.co.own or farm.s.grade > 0 else T("Six other companies raise pigs for the same buyers. They do not notice you yet. That will change."), INK, 14)
		head(T("The largest pig companies")); _ranking(farm)
		head(T("Autopilot")); switch(T("Deal with rivals"), T("Answers whatever comes up, makes friends, and buys a rival when there is money to spare."), "rivals")
		if v.news: head(T("News")); for q in v.news.slice(0, 7): say(farm.news_text(q), INK, 14),
	func(): return "%s %s %s %s" % [_running_key(), _bids.get("t", 0), main.farm.s.auto.rivals, main.farm.s.riv.news.size()] + str(main.farm.s.riv.open.map(func(m): return [m.id, farm_can(m)])) + str(main.farm.rank_list().map(func(q): return q.k)) + str(main.farm.s.riv.news.slice(0, 2)))
func farm_can(m: Dictionary) -> Array: return main.farm.matter_text(m).opts.map(func(o): return [o.key, o.why])
func _matter_card(farm, m: Dictionary) -> void:
	var q: Dictionary = farm.matter_text(m); var c := card(WARM); var v := col(7); c.add_child(v); add(c); var top := row(10); v.add_child(top); if m.get("r", ""): top.add_child(_badge(m.r))
	var t := col(3); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(t); t.add_child(text(q.title, 17, INK, true, true))
	var line: String = D.RIVALS[m.r].say.get({"helper": "poach"}.get(m.k, m.k), "") if m.get("r", "") else ""; if line and m.k != "auction": t.add_child(text("\u201c%s\u201d" % line, 14, DIM, false, true)); t.add_child(text(D.RIVALS[m.r].boss, 13, DIM, true))
	v.add_child(text(q.text, 14, INK, false, true)); var h := row(8); v.add_child(h); var g := Graph.new(YEL, 7.0); g.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(g); var n := text("", 13, DIM); h.add_child(n); _live.append(func(): g.put(m.left / m.secs, RED if m.left < 15.0 else YEL); n.text = clock(maxf(0.0, m.left)))
	if farm.s.auto.rivals: v.add_child(text(T("Autopilot answers this in a moment."), 13, GREEN, false, true))
	for o in q.opts:
		var b := button(o.text, func(): _reply(m, o.key), "soft" if o.key in ["no", "go"] else "main", 14); b.disabled = o.why != ""; v.add_child(b)
		if o.note or o.why: v.add_child(text(o.why if o.why else o.note, 13, Color("8a5520") if o.why else DIM, false, true))
func _reply(m: Dictionary, key: String) -> void: _bids = {}; if ok(main.farm.answer_rival(m.id, key), "click"): _last = ""
## What everybody asked or offered, once the envelopes are open.
func envelopes(d: Dictionary) -> void: _bids = d.duplicate(); _bids.t = main.farm.s.t; if not main.farm.s.auto.rivals and not (_panel.visible and _title.text == T("Rivals")): open_rivals()
func _envelopes() -> void:
	var d := _bids; var sale: bool = d.kind == "auction"; var c := card(LEAF if d.won else SOFT); var v := col(4); c.add_child(v); v.add_child(text((T("You won the auction") if sale else T("You won the order")) if d.won else (T("Somebody bid more") if sale else T("Somebody was cheaper")), 17, INK, true, true)); var list := [["", d.mine]]; for k in d.bids: list.append([k, d.bids[k] * d.worth if sale else d.bids[k]])
	list.sort_custom(func(a, b): return a[1] > b[1] if sale else a[1] - (d.edge if a[0] == "" else 0.0) < b[1] - (d.edge if b[0] == "" else 0.0))
	for q in list: var h := row(8); v.add_child(h); var n := text(main.farm.rival_name(q[0]) if q[0] else T("You"), 14, INK, q[0] == ""); n.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(n); h.add_child(text(cash(q[1]) if sale else T("%.1f%% above the market") % (q[1] * 100.0), 14, INK, q[0] == ""))
	if not sale and d.edge > 0.004: v.add_child(text(T("Your good name counts for %.1f%%.") % (d.edge * 100.0), 13, DIM, false, true))
	v.add_child(button(T("Close"), func(): _bids = {}; _last = "", "soft", 13)); add(c)
func _running_key() -> String: var v: Dictionary = main.farm.s.riv; return str([v.tender.get("shop", -1), v.war.get("reg", ""), v.deal.get("reg", ""), v.cut.is_empty(), v.pact > 0.0, v.show.has("pig"), v.hold.size()])
## Things that are going on right now.
func _running(farm, v: Dictionary) -> void:
	var line := func(title: String, body: Callable, part: Callable, c := GREEN) -> void:
		var k := card(); var b := col(4); k.add_child(b); b.add_child(text(title, 16, INK, true, true)); var l := text("", 14, DIM, false, true); var g := Graph.new(c, 7.0); b.add_child(g); b.add_child(l); add(k); _live.append(func(): l.text = body.call(); g.put(part.call(), c))
	if v.tender: line.call(T("Order from %s") % D.SHOPS[v.tender.shop], func(): return T("%s of %s pigs sent, %s left.") % [num(v.tender.got), num(v.tender.n), clock(v.tender.left)] if v.tender else "", func(): return v.tender.got / v.tender.n if v.tender else 1.0)
	if v.war: line.call(T("Price war in %s") % D.REGIONS[v.war.reg].name, func(): return T("Your price is %d%% lower there for %s more.") % [roundi(v.war.cut * 100), clock(v.war.left)] if v.war else "", func(): return v.war.left / (D.WAR.hit[1] if v.war.hit else D.WAR.sit[1]) if v.war else 0.0, RED)
	if v.deal: line.call(T("Secret agreement in %s") % D.REGIONS[v.deal.reg].name, func(): return T("Prices are %d%% higher for %s more. Hope that nobody asks.") % [roundi(v.deal.up * 100), clock(v.deal.left)] if v.deal else "", func(): return v.deal.left / D.WAR.deal[1] if v.deal else 0.0, YEL)
	if v.cut: line.call(T("Fewer pigs for the ministry"), func(): return (T("Your floors take %d%% fewer pigs, and prices are %d%% higher, for %s more.") % [roundi(D.GLUTCUT.part * 100), roundi(v.cut.up * 100), clock(v.cut.left)] if v.cut.join else T("The others take fewer pigs for %s more.") % clock(v.cut.left)) if v.cut else "", func(): return v.cut.left / D.GLUTCUT.secs if v.cut else 0.0)
	if v.pact > 0.0: line.call(T("The promise"), func(): return T("Nobody hires anybody's people for %s more.") % clock(v.pact), func(): return v.pact / D.PACT.secs)
	if v.show.has("pig"): line.call(T("%s goes to the County Pig Show") % v.show.name, func(): var p = farm.pig(v.show.get("pig", 0)); return T("The judges come in %s. %d points today. Good food, a clean pen and room to move still help.") % [clock(maxf(0.0, (D.SHOW.day - farm.yday()) * D.DAY)), roundi(farm.show_score(p))] if p else T("The judges come soon."), func(): return clampf((D.SHOW.day - farm.yday()) / (D.SHOW.day - D.SHOW.open), 0.0, 1.0), YEL)
	for r in v.hold: line.call(T("Land in %s is held for you") % D.REGIONS[r].name, func(): return T("Nobody else can buy it for %s.") % clock(v.hold.get(r, 0.0)), func(): return v.hold.get(r, 0.0) / D.LAND.hold_secs)
func _ranking(farm) -> void:
	var list: Array = farm.rank_list(); var top: float = maxf(1.0, list[0].pigs)
	for i in list.size():
		var q: Dictionary = list[i]; var mine: bool = q.k == ""; var c := card(LEAF if mine else SOFT, 10, 10, 6); var h := row(9); c.add_child(h); var n := text(str(i + 1), 17, INK, true); n.custom_minimum_size.x = 16; h.add_child(n)
		if not mine: h.add_child(_badge(q.k, 44.0))
		var v := col(3); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(v); var l := row(6); v.add_child(l); var nm := text(q.name, 15, INK, true, true); nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.add_child(nm); var p := text("", 14, INK); l.add_child(p)
		var g := Graph.new(hue(q.k), 7.0); v.add_child(g); _live.append(func(): var now: int = farm.my_pigs() if mine else farm.rival_pigs(q.k); p.text = T("%s pigs") % num(now); g.put(now / top, hue(q.k)))
		if not mine: c.mouse_filter = Control.MOUSE_FILTER_STOP; c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; c.gui_input.connect(func(e): if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed: main.sound.play("click"); open_rival(q.k)); for x in c.find_children("*", "Control", true, false): x.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add(c)
	for k in D.RIVAL_ORDER:
		if farm.rival(k).own: say(T("%s belongs to you, and earns about %s a minute.") % [farm.rival_name(k), cash(farm.rival_earns(k))], INK, 14)
		elif farm.rival(k).bust > 0.0: say(T("%s is bankrupt.") % farm.rival_name(k), DIM, 14)
	say(T("Click a company to see what it is like, and what you can do."), DIM, 13)

# ---------------------------------------------------------------- one rival
func open_rival(k: String) -> void:
	var q: Dictionary = D.RIVALS[k]
	_open(q.name, func():
		var farm = main.farm; var r: Dictionary = farm.rival(k); add(button(T("All rivals"), open_rivals, "soft", 13))
		var h := row(12); add(h); h.add_child(_badge(k, 112.0)); var t := col(3); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(t); t.add_child(text(q.boss, 17, INK, true, true)); t.add_child(text(q.style, 14, DIM, false, true)); t.add_child(text("\u201c%s\u201d" % q.say["friend" if r.like > 0.62 else "cross" if r.like < 0.30 else "hi"], 14, INK, false, true)); say(q.text, INK, 14)
		if r.bust > 0.0: say(T("Bankrupt. It will try again when prices are better."), Color("8a5520"), 15); return
		_box4([[T("Pigs"), func(): return num(farm.rival_pigs(k))], [T("Its purse"), func(): return farm.purse(k)], [T("To you it is"), func(): return farm.feeling(k)], [T("Your share of all pigs"), func(): return "%d%%" % roundi(farm.herd_share() * 100.0)]])
		var where: Array = r.at.keys(); where.sort_custom(func(a, b): return r.at[a] > r.at[b]); say(T("Where it is: ") + T(", ").join(where.map(func(x): return T("%s (%s)") % [D.REGIONS[x].name, farm._nf(r.at[x])])), INK, 14)
		if r.own: say(T("It belongs to you, and earns about %s a minute.") % cash(farm.rival_earns(k)), GREEN, 15); return
		head(T("What you can do"))
		_deed(T("Invite to dinner, %s") % cash(farm.dinner_cost()), T("They like you more. Friends start fewer fights, swap pigs, and may sell."), func(): return farm.why_not_dinner(k), func(): ok(farm.dinner(k), "chime"))
		if not farm.s.co.own: say(T("Once you have a company of your own, you can also hire its managers, fight over prices, or buy it."), DIM, 13); return
		if not r.swap: _deed(T("Swap breeding pigs, %s") % cash(D.RIV.swap), T("New blood on both sides. All your company's pigs grow 1% faster."), func(): return farm.why_not_swap(k), func(): ok(farm.swap(k), "chime"))
		_deed(T("Hire away a manager, %s") % cash(farm.lure_cost()), T("A very good one joins the people you can choose from. They will not like it."), func(): return farm.why_not_lure(k), func(): ok(farm.lure(k), "chime"))
		var regs: Array = farm.war_regions(k)
		if k != "hill": for reg in regs.slice(0, 3): _deed(T("Start a price war in %s") % D.REGIONS[reg].name, T("You sell %d%% cheaper there for %d minutes. They close buildings and lose money.") % [roundi(D.WAR.hit[0] * 100), roundi(D.WAR.hit[1] / 60.0)], func(): return farm.why_not_attack(k), func(): ok(farm.attack(k, reg), "click"))
		_deed(T("Buy the whole company, %s") % cash(farm.rival_price(k)), T("It goes on as it is, and earns you about %s a minute when prices are normal. A thin purse and a good friend make it cheaper.") % cash(farm.rival_earns(k)), func(): return farm.why_not_buy(k), func(): _ask_buy(farm, k)),
	func(): var r: Dictionary = main.farm.rival(k); return "%s %s %s %s %s %s %s" % [r.at, r.own, r.bust > 0.0, r.swap, main.farm.feeling(k), main.farm.purse(k), main.farm.s.co.own] + str(main.farm.war_regions(k)))
func _deed(what: String, note_: String, why: Callable, act: Callable) -> void:
	var c := card(); var v := col(4); c.add_child(v); var b := button(what, act, "main", 14); v.add_child(b); v.add_child(text(note_, 13, DIM, false, true)); var l := text("", 13, Color("8a5520"), false, true); v.add_child(l); add(c)
	_live.append(func(): var w: String = why.call(); b.disabled = w != ""; l.text = w; l.visible = w != "")
func _ask_buy(farm, k: String) -> void: _dialog(T("Buy %s?") % D.RIVALS[k].name, [T("It costs %s. You then own %d%% of all the pigs in this list.") % [cash(farm.rival_price(k)), roundi(farm.herd_share(k) * 100.0)], T("Its %d people work for you from today.") % (farm.rival_floors(k) * D.RIV.staff)], [[T("Not now"), func(): pass], [T("Buy it"), func(): ok(farm.buy_rival(k), "coin"), "green"]])

# ---------------------------------------------------------------- rivals in the other menus
func _region_extra(farm, r: String, v: VBoxContainer) -> void:
	var list: Array = farm.rivals_in(r); v.add_child(text(T("Already here: ") + T(", ").join(list.map(func(k): return T("%s (%s)") % [farm.rival_name(k), farm._nf(farm.rival(k).at[r])])) if list else T("No other large company is here."), 13, DIM, false, true))
	if farm.s.riv.land.get(r, 1.0) > 1.0: v.add_child(text(T("The best land is gone, so the rest costs more."), 13, Color("8a5520"), false, true))
func open_auto() -> void:
	super(); _more(func(): head(T("Rivals")); switch(T("Deal with rivals"), T("Answers whatever comes up, makes friends, and buys a rival when there is money to spare."), "rivals"), func(): return "")
## One more line under the news of an older version.
func also_rivals() -> void:
	var v: Node = _over.get_child(1).get_child(0).get_child(0) if _over.get_child_count() > 1 else null; if v == null: return
	var l := text(T("There is also a new Rivals menu: six other companies compete with you for buyers, land and people. Autopilot can deal with them."), 16, INK, true, true); v.add_child(l); v.move_child(l, v.get_child_count() - 2)
## The judges have spoken.
func show_over(d: Dictionary) -> void:
	if d.gone: note(T("%s was not ready for the County Pig Show") % d.name, true); return
	var place: String = [T("First prize for %s!"), T("Second prize for %s"), T("Third prize for %s")][d.place - 1] % d.name if d.place < 4 else T("%s came home without a prize") % d.name
	if main.farm.s.auto.rivals: note(T("County Pig Show: ") + place); return
	_dialog(place, [T("The judges looked at weight, health, happiness, breeding and the pen it lives in.")] + ([T("You win %s, and more people know your name.") % cash(d.prize)] if d.prize > 0.0 else [T("A happier pig in a clean pen, at about 110 kilos, does better.")]), [[T("Back to work"), func(): pass]])
	var v: Node = _over.get_child(1).get_child(0).get_child(0); var h := row(18); v.add_child(h); v.move_child(h, 1); var f := face(d.breed, 190.0); f.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(f); var l := col(3); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(l)
	for i in d.list.size(): var q: Dictionary = d.list[i]; var b := row(8); l.add_child(b); var n := text("%d.  %s" % [i + 1, q.name], 15, INK if q.k == "" else DIM, q.k == ""); n.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_child(n); b.add_child(text(T("%d points") % roundi(q.score), 15, INK if q.k == "" else DIM, q.k == ""))
func bought(k: String) -> void:
	if main.farm.s.auto.rivals: note(T("%s belongs to you now") % D.RIVALS[k].name); return
	_dialog(T("%s belongs to you now") % D.RIVALS[k].name, [T("%s hands you the keys, and asks if the portrait may stay.") % D.RIVALS[k].boss, T("It runs itself, and its profit comes to you every minute.")], [[T("Back to work"), func(): pass]])
	var v: Node = _over.get_child(1).get_child(0).get_child(0); var b := _badge(k, 150.0); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; v.add_child(b); v.move_child(b, 1)
func _new_showers() -> Array: return [T("In your barns everybody now showers and changes clothes on the way in and out, as on real farms. Skip it, and one sick barn soon becomes all of them.")] if not main.farm.barns().is_empty() else []
func whats_new_rivals() -> void:
	_dialog(T("What is new on your farm"), [T("Six rival companies raise pigs too. The new Rivals menu shows who is the largest, and you start at number %d.") % main.farm.my_place(), T("They bid for the same supermarket orders, buy the land you wanted, start price wars, and try to hire your best people. Each time you choose what to do."), T("Make friends over dinner, swap pigs, hire their managers, or buy the whole company."), T("Every September there is a County Pig Show. Enter your best pig for a prize and a ribbon.")] + _new_showers(), [[T("Open Rivals"), open_rivals], [T("Let autopilot do it"), func(): ok(main.farm.set_auto("rivals", true), "chime"), "green"], [T("Not now"), func(): pass, "soft"]])
