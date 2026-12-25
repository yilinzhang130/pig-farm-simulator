extends "res://scripts/illsui.gd"
## The Feed menu: what to change now and what it saves, the store, a recipe for each age, prices, contracts and storage.
const Book = preload("res://scripts/feedbook.gd")
const STRAW := Color("f3ead0")
const LEAF_TINT := Color("e2ebe0")
const FOODS := {"maize": Color("d9a62e"), "wheat": Color("c9b183"), "soy": Color("7f9a55"), "bran": Color("a87f55"), "potato": Color("c9705a"), "ricebran": Color("b9ab86"), "acorn": Color("7c5a3c"), "scraps": Color("8d8f8a")}

# ---------------------------------------------------------------- news
func farm_news(kind: String, d: Dictionary) -> void:
	super(kind, d); var farm = main.farm; match kind:
		"feed_news":
			main.sound.play("radio"); var t: String = Book.FEED_NEWS[d.i][2]
			if farm.s.auto.mix: radio(t)
			elif d.up and farm.s.food.deal.is_empty(): offer(t, T("Fix today's prices"), func(): if ok(farm.fix_price(), "chime"): note(T("Your prices are fixed for the next %d sacks") % farm.s.food.deal.n))
			else: offer(t, T("See"), Callable(self, "open_supplies"))
		"auto_feed": note(_advice_text(d) + T(". Done by itself"))
		"feed_deal_over":
			if d.fee > 0: note(T("Your feed contract has ended. The sacks you did not take cost %s") % cash(d.fee), true)
			else: note(T("Your feed contract has ended. It saved %s") % cash(d.gain) if d.gain >= 0 else T("Your feed contract has ended. Prices fell, so it cost %s more") % cash(-d.gain))
		"mould": offer(T("%d sacks of feed went mouldy in the damp store. Buy less at a time, or build a silo") % d.n, T("See"), Callable(self, "open_supplies"))
		"feed_mill": note(T("Your own feed mill is running. Every sack costs %d%% less") % roundi(Book.MILL.save * 100))
		"scraps": if not farm.s.auto.mix: main.sound.play("radio"); ask("scraps", _scraps_text(farm), [[T("Buy, %s") % cash(farm.scraps_n() * Book.SCRAPS.price), func(): ok(farm.take_scraps(), "coin"), "soft"], [T("No, thanks"), func(): farm.refuse_scraps(false), "soft"], [T("Report him"), func(): farm.refuse_scraps(true), "main"]], Book.SCRAPS.stay)
		"scraps_told": note(T("The man with the kitchen scraps was fined. The county thanks you with %s") % cash(d.prize))
		"scraps_found": main.sound.play("no"); _dialog(T("The inspectors found kitchen scraps"), [T("Feeding kitchen scraps to pigs is against the law in China, because pork in them can carry African swine fever. You pay %s, the scraps are taken away, and the village talks about it.") % cash(d.fine)], [[T("Back to work"), func(): pass]])
func _scraps_text(farm) -> String: return T("A man at the gate sells %d sacks of kitchen scraps, very cheaply. It is against the law: pork in them can carry African swine fever.") % farm.scraps_n()

# ---------------------------------------------------------------- the Feed menu
func open_supplies() -> void:
	_open(T("Feed"), _feed_view, func():
		var farm = main.farm; var f: Dictionary = farm.s.food
		return str([f.recipe, f.grain, f.local, f.deal.is_empty(), f.mill, f.offer.is_empty(), farm.s.auto.mix, farm.s.auto.feed, farm.season(), farm.scraps_in(), farm.why_no_mill(), farm.too_much() > 1.0, f.store.keys().size(), farm.feed_advice().slice(0, 3).map(func(a): return [a.act, a.key, a.get("to", "")])]))
func _feed_view() -> void:
	var farm = main.farm; var f: Dictionary = farm.s.food
	if f.offer: add(_scraps_card(farm))
	add(_advice_card(farm)); _store_part(farm); _recipe_part(farm); _price_part(farm); _keep_part(farm)

# ---- what to do now
func _advice_text(a: Dictionary) -> String:
	match a.act:
		"recipe": return T("Give %s the recipe \"%s\"") % [Book.AGE[a.key].short, Book.RECIPES[a.to].name]
		"grain": return T("Buy whichever grain is cheaper. Now that is %s") % main.farm.low(Book.FEEDS[a.key].name)
		"local": return T("Mix in %s from farmers nearby") % main.farm.low(Book.FEEDS[a.key].name) if a.key else T("Stop the local feed")
		"fix": return T("Fix today's prices, before %s gets dear") % main.farm.low(Book.FEEDS[a.key].name)
		"bulk": return T("Stock up on %s while it is cheap") % main.farm.low(Book.FEEDS[a.key].name)
	return T("Build your own feed mill")
func _advice_card(farm) -> Control:
	var auto: bool = farm.s.auto.mix; var list: Array = farm.feed_advice(); var c := card(LEAF_TINT if list.is_empty() or auto else STRAW); var v := col(6); c.add_child(v); v.add_child(text(T("Feed advice"), 18, INK, true))
	if farm.eaten() <= 0.0: v.add_child(text(T("Advice comes once you have pigs to feed."), 14, DIM, false, true))
	elif list.is_empty(): v.add_child(text(T("Nothing to change. Your plan fits today's prices."), 14, GREEN, true, true))
	for a in list.slice(0, 3):
		var h := row(8); v.add_child(h); var t := col(0); h.add_child(t); t.add_child(text(_advice_text(a), 15, INK, true, true)); t.add_child(text((T("Saves about %s.") if a.act in ["bulk", "fix"] else T("Worth about %s a month.")) % cash(a.save), 13, GREEN, true, true))
		var b := button(T("Buy %d") % a.n if a.act == "bulk" else T("Fix them") if a.act == "fix" else cash(Book.MILL.cost) if a.act == "mill" else T("Switch now"), func(): ok(farm.take_advice(a), "coin" if a.act in ["bulk", "mill"] else "chime"), "main", 13); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b)
	if list.size() > 1 and not auto: v.add_child(button(T("Do all of it"), _take_all, "green", 14))
	var h2 := row(10); v.add_child(h2); var w := col(0); h2.add_child(w); w.add_child(text(T("Run the feed plan by itself"), 15, INK, true, true)); w.add_child(text(T("Your team follows this advice, and sends the scraps man away."), 13, DIM, false, true))
	var sw := button(T("On") if auto else T("Off"), func(): ok(farm.set_auto("mix", not auto)), "green" if auto else "soft", 13); sw.custom_minimum_size.x = 56; sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h2.add_child(sw); return c

func _take_all() -> void:
	for a in main.farm.feed_advice(): if a.act != "mill": main.farm.take_advice(a)
	main.sound.play("chime"); refresh()

# ---- the store
func _store_part(farm) -> void:
	head(T("In store")); add(meter(T("Sacks"), func(): return farm.s.sacks / maxf(1.0, farm.store_max()), YEL, 0.15)); var bar := StoreBar.new(); bar.farm = farm; bar.tints = FOODS; add(bar); _live.append(bar.queue_redraw)
	var l := text("", 13, DIM, false, true); add(l); _live.append(func():
		var st: Dictionary = farm.s.food.store; var keys: Array = (Book.ORDER + ["scraps"]).filter(func(k): return st.get(k, 0.0) >= 0.5); var e: float = farm.eaten()
		l.text = (T(", ").join(keys.map(func(k): return "%s %d" % [Book.FEEDS[k].name, roundi(st[k])])) + T(". ") if keys else "") + (T("Lasts about %s.") % clock(farm.s.sacks / e * 60.0) if e > 0.0 else "")
		if farm.s.food.lack > 0.12: l.text += T(" Too little protein in the mix, so pigs grow slower.") if farm.has_of("soy") < farm.s.sacks * farm._blend.get("soy", 0.0) * 0.8 else T(" Too little grain in the mix, so pigs grow slower."))
	var h := row(6); add(h)
	for n in [20, 50, 100]:
		var b := button("", func(): if ok(farm.order_feed(n), "coin"): note(T("Feed is on its way")), "main", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b); _live.append(func(): b.text = T("%d for %s|sacks") % [n, cash(n * farm.sack_price())])
	if farm.scraps_in(): say(T("Kitchen scraps are in the mix. Until they are eaten, African swine fever is three times as likely to get in."), RED, 13)
	say(T("An order is mixed for your recipes. A lorry needs a few seconds."), DIM, 13); switch(T("Order feed by itself"), T("More comes before the store runs out."), "feed")

# ---- recipes
func _recipe_part(farm) -> void:
	head(T("Recipes")); var f: Dictionary = farm.s.food
	for g in Book.AGES:
		if farm._eat.get(g, 0.0) <= 0.0 and g != "young" and g != "grow": continue
		var c := card(); var v := col(5); c.add_child(v); v.add_child(text(Book.AGE[g].name, 15, INK, true, true)); var h := row(6); v.add_child(h)
		for r in Book.RECIPE_ORDER:
			var b := button("", func(): farm.set_recipe(g, r); main.sound.play("click"); refresh(), "on" if f.recipe[g] == r else "soft", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b); _live.append(func(): b.text = "%s $%.1f" % [Book.RECIPES[r].name, farm.recipe_price(r)])
		v.add_child(text(Book.RECIPE_TEXT[g][f.recipe[g]], 13, DIM, false, true)); add(c)
	say(T("The prices are for one sack of 50 kg."), DIM, 13); add(text(T("Grain"), 16, INK, true)); add(choice([["maize", Book.FEEDS.maize.name], ["wheat", Book.FEEDS.wheat.name], ["cheap", T("Whichever is cheaper")]], f.grain, func(k): farm.set_grain(k); main.sound.play("click"); refresh()))
	add(text(T("Feed from nearby"), 16, INK, true)); var opts := [["", T("None")]]; for k in Book.LOCAL: opts.append([k, Book.FEEDS[k].name])
	add(choice(opts, f.local, func(k): farm.set_local(k); main.sound.play("click"); refresh())); var fond: float = farm.herd_likes()
	if f.local == "acorn" and farm.local_now() == "": say(T("Acorns come in autumn. Until then your pigs get grain."), Color("8a5520"), 13)
	elif f.local: say((T("Your breed does as well on it, and buyers pay up to %d%% more for the taste.") % roundi(Book.LOCAL[f.local].meat * 100 * fond)) if fond > 0.6 else T("Your breed is a modern one and grows %d%% slower on it.") % roundi(Book.LOCAL[f.local].slow * 100 * (1.0 - fond)), DIM, 13)
	else: say(T("It takes the place of a third of the grain and bran. Old breeds do well on it, and their meat sells for more. Modern breeds grow slower.") , DIM, 13)

# ---- prices
func _price_part(farm) -> void:
	head(T("Today's prices")); say(T("Against the usual price, and the last minutes. Buy one feed alone while it is cheap."), DIM, 13)
	for k in Book.ORDER:
		if k == "acorn" and farm.season() < 2: continue
		var h := row(7); var dot := ColorRect.new(); dot.color = FOODS[k]; dot.custom_minimum_size = Vector2(10, 10); dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER; dot.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(dot)
		var n := text(Book.FEEDS[k].name, 14, INK, true, true); n.custom_minimum_size.x = 88; n.size_flags_horizontal = Control.SIZE_FILL; n.size_flags_vertical = Control.SIZE_SHRINK_CENTER; n.mouse_filter = Control.MOUSE_FILTER_PASS; n.tooltip_text = lines(Book.FEEDS[k].text); h.add_child(n)
		var p := text("", 14, INK); p.custom_minimum_size.x = 50; p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(p); var q := text("", 13, DIM, true); q.custom_minimum_size.x = 44; q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(q)
		var g := Graph.new(FOODS[k].darkened(0.1), 24.0); g.usual = Book.FEEDS[k].base; h.add_child(g); var b := button("", func(): if ok(farm.buy_bulk(k, 20), "coin"): note(T("%s is on its way") % Book.FEEDS[k].name), "soft", 13); b.text = T("Buy 20"); h.add_child(b); add(h)
		_live.append(func():
			var a: float = farm.against_usual(k); p.text = "$%.2f" % farm.price_of(k); q.text = "%s%d%%" % ["+" if roundi(a * 100) > 0 else "", roundi(a * 100)]; q.add_theme_color_override("font_color", GREEN if a < -0.05 else RED if a > 0.08 else DIM)
			if farm.s.food.hist[k].size() > 1: g.plot(farm.s.food.hist[k])
			b.disabled = farm.room_in_store() < 1)
	_deal_card(farm)
func _deal_card(farm) -> void:
	var d: Dictionary = farm.s.food.deal; var c := card(LEAF_TINT if d else SOFT); var v := col(5); c.add_child(v); v.add_child(text(T("Fixed prices"), 16, INK, true))
	if d.is_empty():
		v.add_child(text(T("Today's prices for your next %d sacks, about three months, whatever happens. It costs %d%% extra, and sacks you do not take cost a little too.") % [farm.deal_size(), roundi(Book.DEAL.fee * 100)], 13, DIM, false, true)); v.add_child(button(T("Fix today's prices"), func(): ok(farm.fix_price(), "chime"), "main", 14))
	else:
		var l := text("", 14, INK, false, true); v.add_child(l); _live.append(func():
			var q: Dictionary = farm.s.food.deal; if q.is_empty(): return
			l.text = T("%d of %d sacks left, for %s more.") % [ceili(q.left), q.n, clock(maxf(0.0, q.until - farm.s.t))] + " " + (T("Saved so far: %s.") % cash(q.gain) if q.gain >= 0.0 else T("It has cost %s more than today's prices would.") % cash(-q.gain)))
	add(c)

# ---- damp, silo, mill
func _keep_part(farm) -> void:
	head(T("Keeping it dry")); var stores: Array = farm.rooms_of("feed"); var plain: Array = stores.filter(func(r): return r.level < 2)
	if stores.is_empty(): say(T("Build a feed store first."), INK, 14); return
	if plain.is_empty(): say(T("Silos stay dry. You can stock up as much as they hold."), GREEN, 14)
	else:
		var l := text("", 14, DIM, false, true); add(l); _live.append(func(): var n: float = farm.too_much(); l.text = T("%d sacks have more than two months to wait. In a plain store they slowly go mouldy, fastest in the rain.") % roundi(n) if n > 1.0 else T("A plain store keeps about two months of feed dry. Anything more slowly goes mouldy."); l.add_theme_color_override("font_color", Color("8a5520") if n > 1.0 else DIM))
		var r = plain[0]; var b := button(T("Build a silo, %s") % cash(farm.upgrade_cost(r)), func(): ok(farm.upgrade(r.id), "build"), "main", 14); add(b); _live.append(func(): b.disabled = farm.s.money < farm.upgrade_cost(r)); say(T("It holds far more, stays dry, and bulk feed is 8% cheaper."), DIM, 13)
	if farm.s.food.lost >= 1.0: say(T("Lost to mould so far: %d sacks.") % roundi(farm.s.food.lost), DIM, 13)
	var c := card(LEAF_TINT if farm.s.food.mill else SOFT); var v := col(5); c.add_child(v); v.add_child(text(T("Your own feed mill"), 16, INK, true)); v.add_child(text(T("You buy whole grain and grind and mix it yourself. Every sack costs %d%% less.") % roundi(Book.MILL.save * 100), 13, DIM, false, true))
	if farm.s.food.mill: v.add_child(text(T("It is running."), 14, GREEN, true))
	else: var why: String = farm.why_no_mill(); var b := button(T("Build it, %s") % cash(Book.MILL.cost), func(): ok(farm.buy_feed_mill(), "build"), "main", 14); v.add_child(b); if why: v.add_child(text(why, 13, Color("8a5520"), false, true)); _live.append(func(): b.disabled = why != "" or farm.s.money < Book.MILL.cost)
	add(c)
func _scraps_card(farm) -> Control:
	var c := card(ROSE); var v := col(6); c.add_child(v); v.add_child(text(_scraps_text(farm), 14, INK, false, true)); var h := row(6); v.add_child(h)
	for a in [[T("Buy, %s") % cash(farm.scraps_n() * Book.SCRAPS.price), func(): ok(farm.take_scraps(), "coin"), "soft"], [T("No, thanks"), func(): farm.refuse_scraps(false); refresh(), "soft"], [T("Report him"), func(): farm.refuse_scraps(true); refresh(), "main"]]: var b := button(a[0], a[1], a[2], 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
	return c

# ---------------------------------------------------------------- the medicine chest moved here from the old Supplies menu
func open_vet() -> void:
	super(); _more(func():
		var farm = main.farm; var c := card(); var v := col(6); c.add_child(v); var t := text("", 16, INK, true); v.add_child(t); _live.append(func(): t.text = T("Medicine chest: %d doses") % int(farm.s.meds)); var h := row(6); v.add_child(h)
		for n in [3, 10]: var b := button(T("%d for %s|doses") % [n, cash(n * farm.med_price())], func(): ok(farm.buy_meds(n), "coin"), "main", 13); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b)
		var on: bool = farm.s.auto.meds; var h2 := row(8); v.add_child(h2); var w := col(0); h2.add_child(w); w.add_child(text(T("Buy medicine by itself"), 15, INK, true, true)); w.add_child(text(T("Keeps a few doses in the chest."), 13, DIM, false, true))
		var s := button(T("On") if on else T("Off"), func(): ok(farm.set_auto("meds", not on)), "green" if on else "soft", 13); s.custom_minimum_size.x = 56; s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h2.add_child(s); add(c); _box.move_child(c, 0),
	func(): return "%s%.1f" % [main.farm.s.auto.meds, main.farm.med_price()])
func open_auto() -> void:
	super(); _more(func(): head(T("Feed")); switch(T("Run the feed plan by itself"), T("Recipes, grain, stocking up and fixed prices follow the market."), "mix"), func(): return str(main.farm.s.auto.mix))
func refresh() -> void:
	super(); var farm = main.farm; var f: Dictionary = farm.s.food; _hud.dot_supplies.visible = not f.offer.is_empty() or (not farm.s.auto.mix and farm.herd() >= 8 and _worth(farm))
var _worth_t := 0.0; var _worth_now := false
## A dot on the menu when changing something is clearly worth it. Worked out every few seconds.
func _worth(farm) -> bool:
	if absf(farm.s.t - _worth_t) > 4.0: _worth_t = farm.s.t; var l: Array = farm.feed_advice(); _worth_now = not l.is_empty() and l[0].save > maxf(40.0, farm._bill() * 0.08)
	return _worth_now

## A bar that shows what lies in the store.
class StoreBar extends Control:
	var farm; var tints := {}
	func _init() -> void: custom_minimum_size = Vector2(40, 14); size_flags_horizontal = Control.SIZE_EXPAND_FILL; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var st: Dictionary = farm.s.food.store; var all := 0.0; for k in st: all += st[k]
		if all < 0.5: return
		var x := 0.0; for k in tints: var w: float = st.get(k, 0.0) / all * size.x; if w > 0.0: draw_rect(Rect2(x, 0, w, size.y), tints[k]); x += w

## An older farm hears once what changed with illness and feed.
func whats_new_feed() -> void:
	_dialog(T("What is new on your farm"), [T("You can now watch illness spread. Press H for the Health view: it shows who is ill, who can catch it, and why."), T("Six more real diseases can reach your farm. Each one asks you for a different decision, and Medicine has one vaccine plan for them all."), T("Supplies is now Feed. Maize, soybean meal, wheat and local feeds have their own prices, and every age gets its own recipe. Your pigs keep eating as before until you change something.") if not main.farm.s.auto.mix else T("Supplies is now Feed. Maize, soybean meal, wheat and local feeds have their own prices, and every age gets its own recipe. Autopilot already picks the best ones for you."), T("Kitchen scraps are gone from the shop. In China they are banned, because they can carry African swine fever.")], [[T("Open Feed"), open_supplies], [T("Not now"), func(): pass, "soft"]] if main.farm.s.auto.mix else [[T("Open Feed"), open_supplies], [T("Let autopilot do it"), func(): ok(main.farm.set_auto("mix", true), "chime"), "green"], [T("Not now"), func(): pass, "soft"]])
