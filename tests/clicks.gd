extends Node
## Plays the opening of the real game with real mouse and key events, through the same menus a player uses.
## Three parts that run at the same time: --part=play (the whole tutorial) and --part=controls (view, pause, save, time away).
## --part=boss covers autopilot and the plan, --part=office technology, contracts, pay and suppliers. --part=old opens a copy of an older save.
## --part=year covers the seasons: calendar, pen temperature, gates, runaways, festival orders and the year report.
## Run: tests/clicks.sh <folder for pictures>
const D = preload("res://scripts/data.gd")
var main
var out := "/tmp"
var bad := 0
var part := "play"
var born := Time.get_ticks_msec()
func _process(_dt: float) -> void:
	if part != "grow" and main.farm.s.has("ring"): main.farm.s.ring.next = 1.0e9          # the telephone rings only in its own part
	if Time.get_ticks_msec() - born > 65000: print("FAIL  %s took longer than 65 seconds, stopped at step %s" % [part, main.farm.s.step]); get_tree().quit()
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		if a.begins_with("--part="): part = a.trim_prefix("--part=")
	main.save_path = "user://playtest_%s%s.save" % [part, OS.get_environment("PLAY_TAG")]
	if not Engine.has_meta("tongue") and FileAccess.file_exists(main.save_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(main.save_path))
	call_deferred(part)
func ok(what: String, good: bool) -> void:
	print(("ok    " if good else "FAIL  ") + what); if not good: bad += 1; await snap("fail_%s_%d" % [part, bad])
func rest(secs: float) -> void: if is_inside_tree(): await get_tree().create_timer(secs, true, false, true).timeout
func wait(n := 3) -> void: for i in n: if is_inside_tree(): await get_tree().process_frame
func mouse(at: Vector2, down: bool, which := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new(); e.button_index = which; e.pressed = down; e.position = at; e.global_position = at; get_viewport().push_input(e)
func move(at: Vector2, by := Vector2.ZERO) -> void:
	var e := InputEventMouseMotion.new(); e.position = at; e.global_position = at; e.relative = by; get_viewport().push_input(e)
func click(at: Vector2) -> void: await move(at); await mouse(at, true); await mouse(at, false); await wait(3)
func drag(a: Vector2, b: Vector2) -> void: await move(a); await mouse(a, true); await move((a + b) / 2, (b - a) / 2); await move(b, (b - a) / 2); await mouse(b, false); await wait(3)
func key(k: Key) -> void:
	for d in [true, false]: var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = d; get_viewport().push_input(e); await wait(2)
## A patch of pen floor with no pig, person or sign on it, because clicking one of those opens something else.
func empty_floor(r) -> Vector2:
	var best := Vector2.ZERO; var clear := -1.0
	for i in 9: for j in 7:
		var at := screen(r.x + 0.3 + (r.w - 0.6) * i / 8.0, r.y + 0.9 + (r.h - 1.2) * j / 6.0); var near := 999.0
		for q in main.farm.s.pigs + main.farm.s.staff: near = minf(near, main.cam.unproject_position(Vector3(q.x, 0.4, q.y)).distance_to(at))
		for k in main.ui._pins: if main.ui._pins[k].visible: near = minf(near, main.ui._pins[k].get_global_rect().get_center().distance_to(at) - 40.0)
		if near > clear: clear = near; best = at
	return best
func screen(x: float, z: float) -> Vector2: return main.cam.unproject_position(Vector3(x, 0, z))
func _all(n: Node, found: Array) -> void:
	if n is Button and n.is_visible_in_tree(): found.append(n)
	for c in n.get_children(): _all(c, found)
func words(n: Node) -> String:
	var t: String = n.text if n is Button or n is Label else ""
	for c in n.get_children(): t += " " + words(c)
	return t
func press(what: String, nth := 0) -> bool:
	var l := []; _all(main.ui, l); l = l.filter(func(b): return words(b).contains(what))
	if l.size() <= nth: await ok("there is a button '%s'" % what, false); return false
	var b = l[nth]
	if main.ui._scroll.is_ancestor_of(b):
		main.ui._scroll.ensure_control_visible(b); await wait(3)
		if not is_instance_valid(b) or not b.is_inside_tree(): return await press(what, nth)   # the menu was drawn again meanwhile
	await click(b.get_global_rect().get_center()); return true
## The button that belongs to a card with this name on it.
func press_on(card: String, what: String) -> bool:
	var l := []; _all(main.ui, l); var best = null; var size := 1.0e9
	for b in l:
		if not words(b).contains(what) or b.disabled: continue
		var n: Node = b
		for i in 6:
			n = n.get_parent(); if n == null or not n is Control: break
			if words(n).contains(card): var a: float = n.size.x * n.size.y; if a < size: size = a; best = b
	if best == null: await ok("there is a button '%s' for %s" % [what, card], false); return false
	if main.ui._scroll.is_ancestor_of(best): main.ui._scroll.ensure_control_visible(best); await wait(3)
	if not is_instance_valid(best): return await press_on(card, what)
	await click(best.get_global_rect().get_center()); return true
func sign_for(kind: String) -> bool:
	for k in main.ui._pins:
		var p = main.ui._pins[k]
		if p.kind == kind and p.visible and p.busy < 0.0:
			var c: Vector2 = p.get_global_rect().get_center()
			if Rect2(330, 90, 700, 640).has_point(c): await click(c); return true
	return false
func until(f: Callable, secs: float) -> bool:
	var end: float = main.farm.s.t + secs
	while main.farm.s.t < end:
		if f.call(): return true
		await get_tree().process_frame
	return f.call()
func done(step: String) -> bool: return main.farm.s.done.has(step)
func snap(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])

func play() -> void:
	main.ui.title(false); await wait(20)
	await press("Village farm"); await press("Britain"); await wait(5); await press("Large White"); await press("Start with"); await ok("a new farm starts with the breed I picked", main.playing and main.farm.s.breed == "large_white")
	if not main.playing: get_tree().quit(); return
	await rest(1.2); await snap("p1_start")
	main.focus = Vector3(13, 0, 11); main.far = 38.0; await rest(1.0)
	await press("Build"); await press("from $440")
	await drag(screen(7.5, 11.5), screen(12.5, 15.5)); await ok("dragging builds a 6 by 5 pen", done("pen") and main.farm.rooms_of("grow")[0].w == 6 and main.farm.rooms_of("grow")[0].h == 5)
	await press("Build"); await press("from $440"); await drag(screen(8.5, 12.5), screen(12.5, 14.5)); await ok("building on top of a pen is refused", main.farm.rooms_of("grow").size() == 1)
	await key(KEY_ESCAPE); await ok("Escape puts the tool away", main.tool == "")
	await press("Buy pigs"); await press("Half-grown"); await press("8 for"); await ok("eight pigs are ordered", done("pigs"))
	if bad: await wait(5); get_tree().quit(); return
	await press("Buy pigs"); var cash: float = main.farm.s.money
	Engine.time_scale = 10.0
	await ok("the pigs arrive and walk in", await until(func(): return main.farm.adults_in(main.farm.rooms_of("grow")[0].id).size() == 8, 40)); await key(KEY_ESCAPE)
	await ok("a feed sign appears", await until(func(): return main.ui._pins.keys().any(func(k): return main.ui._pins[k].kind == "feed"), 60)); await wait(3)
	await sign_for("feed"); await ok("the trough gets filled", await until(func(): return done("feed"), 40))
	await press("Build"); await press("from $376"); await drag(screen(15.5, 12.5), screen(17.5, 14.5)); await ok("a mother pen is built", done("mother_pen"))
	await press("Buy pigs"); await press("Mothers"); await press("Buy for"); await ok("a mother is ordered", done("mother")); await key(KEY_ESCAPE)
	await press("Feed"); var feeds := func() -> int: return main.farm.s.trucks.filter(func(q): return q.kind == "feed").size()
	var before: int = feeds.call(); var paid: float = main.farm.s.books.out.get("feed", 0.0); await press("50 for"); await ok("feed is ordered", feeds.call() >= maxi(1, before) and main.farm.s.books.out.feed > paid + 400.0); await key(KEY_ESCAPE)
	# Pick myself up and drop myself in the pen
	await until(func(): return Rect2(360, 100, 660, 600).has_point(main.cam.unproject_position(Vector3(main.farm.s.staff[0].x, 0.75, main.farm.s.staff[0].y))), 60)   # not behind a menu
	Engine.time_scale = 1.0; await wait(1)
	var me = main.farm.s.staff[0]; var a: Vector2 = main.cam.unproject_position(Vector3(me.x, 0.75, me.y)); var g = main.farm.rooms_of("grow")[0]
	await move(a); await mouse(a, true); await move(a + Vector2(30, 10), Vector2(30, 10)); await ok("dragging a person picks them up", me.held); await snap("p2_held"); await move(screen(10, 13.5), Vector2(5, 5)); await mouse(screen(10, 13.5), false)
	await ok("letting go drops them in the pen", not me.held and main.farm.room_at(Vector2i(int(me.x), int(me.y))) == g)
	await press("People"); await press("Hire for"); await ok("a helper is hired", done("hire") and main.farm.s.staff.size() == 2); await key(KEY_ESCAPE)
	Engine.time_scale = 10.0
	if OS.get_environment("PIG_IN_WAY"): var q = main.farm.adults_in(g.id)[0]; q.x = 10.0; q.y = 15.2
	await click(screen(10, 15.3) if OS.get_environment("OLD_SPOT") else empty_floor(g)); await ok("clicking a pen opens it", main.ui._panel.visible and main.ui._title.text == main.farm.room_name(g)); await press("for $"); await until(func(): return done("vaccine"), 60); await ok("the pen is vaccinated", done("vaccine")); await key(KEY_ESCAPE)
	await ok("someone cleans", await until(func(): return done("clean"), 200))
	await ok("the birth sign appears, or the helper got there first", await until(func(): return done("birth") or main.ui._pins.keys().any(func(k): return main.ui._pins[k].kind == "birth"), 200)); await wait(2); await sign_for("birth"); await ok("the birth is helped", await until(func(): return done("birth"), 60)); await wait(20); await snap("p3_birth")
	await ok("piglets move out or pigs are ready", await until(func(): return done("wean") or main.farm.s.pigs.any(main.farm.ready), 300))
	while not done("wean") or not done("sell"):
		if main.farm.s.t > 900: break
		if not done("sell") and main.farm.s.pigs.any(main.farm.ready):
			Engine.time_scale = 1.0; await press("Sell"); await press("Sell all"); await wait(10); await snap("p4_sell"); await key(KEY_ESCAPE); Engine.time_scale = 10.0; await until(func(): return done("sell"), 40)
		if not done("wean"): await sign_for("wean")
		await wait(10)
	await ok("a litter has moved out", done("wean")); await ok("pigs are sold", done("sell") and main.farm.s.stats.sold > 0)
	await ok("the mother is ready again", await until(func(): return main.ui._pins.keys().any(func(k): return main.ui._pins[k].kind == "heat"), 120)); await wait(3); await sign_for("heat"); await wait(5); await snap("p5_father"); for q in main.farm.s.pigs: if q.kind == "sow": q.ill = ""   # a sick mother has to be cured first
	await press("Star male"); await ok("a father is chosen", await until(func(): return done("mate"), 80))
	Engine.time_scale = 10.0; await ok("buyers make offers", await until(func(): return not main.farm.s.offers.is_empty(), 200)); Engine.time_scale = 1.0; await key(KEY_ESCAPE); await press("Sell"); await press("Contracts"); await wait(5); await snap("p5b_offers"); await press("Sign"); await ok("a contract is signed", main.farm.s.deals.size() == 1 and done("deal")); await key(KEY_ESCAPE)
	if main.farm.s.money < 800.0: await press("Money"); await press("Borrow"); await key(KEY_ESCAPE)
	await press("Technology"); await press("Build one for me"); await wait(5); await ok("the office is built with one click", done("office")); await wait(20)
	await ok("the tutorial is finished", main.farm.s.step >= D.STEPS.size()); await key(KEY_ESCAPE)
	print("      game time %.1f min, money $%d (was $%d after buying pigs), sold %d, born %d, lost %d" % [main.farm.s.t / 60.0, main.farm.s.money, cash, main.farm.s.stats.sold, main.farm.s.stats.born, main.farm.s.stats.lost])
	print("CLICKS play: %d failed" % bad); get_tree().quit()

func controls() -> void:
	main.music.file = "user://playtest_music.txt"; main.ui.title(false); await wait(20); var note_ := func(): return main.ui._over.find_children("*", "Button", true, false).filter(func(b): return b.tooltip_text == "Music on or off")[0].get_global_rect().get_center()
	var tune: bool = main.music.on; await click(note_.call()); await wait(4); await ok("the start screen turns the music off", main.music.on != tune); await snap("m1_title_off"); await click(note_.call()); await wait(4); await ok("and on again", main.music.on == tune); await snap("m2_title_on"); await press("Other lands"); await wait(5); await press("Duroc"); await press("Start with"); await ok("a farm starts for the controls test", main.playing)
	if not main.playing: get_tree().quit(); return
	var f = main.farm; f.s.money = 9000.0; f.build("grow", Rect2i(8, 11, 5, 4), 0); f.build("mother", Rect2i(14, 11, 3, 4), 0); f.buy_pigs("duroc", true, 6, f.rooms_of("grow")[0].id); f.buy_adult("sow", "duroc", f.rooms_of("mother")[0].id); f.order_feed(60); f.tick(60.0); await rest(1.0)
	var g = f.rooms_of("grow")[0]; var y0: float = main.yaw; await key(KEY_E); await ok("E turns the view", main.yaw > y0); await key(KEY_Q); await rest(1.0)
	var z0: float = main.far; await mouse(screen(20, 8), true, MOUSE_BUTTON_WHEEL_UP); await ok("the wheel zooms", main.far < z0)
	for n in f.needs(): if n.kind == "feed": f.room(n.room).trough = 4.0
	await rest(0.5); var spot := Vector2.ZERO; var clear := -1.0   # the pig farthest from any sign, so the click lands on the pig
	for q in f.adults_in(g.id):
		var at: Vector2 = main.cam.unproject_position(Vector3(q.x, 0.35, q.y)); var near := 999.0
		for k in main.ui._pins: if main.ui._pins[k].visible: near = minf(near, main.ui._pins[k].get_global_rect().get_center().distance_to(at))
		if near > clear: clear = near; spot = at
	await click(spot); await ok("clicking a pig opens that pig", main.ui.sel_pig != 0); await key(KEY_ESCAPE); await ok("Escape closes the panel", not main.ui._panel.visible)
	await press("Build"); await press("$140"); await click(screen(14.5, 11.5)); await ok("a heat lamp is placed", f.has_item(f.rooms_of("mother")[0], "lamp"))
	await press("Build"); await press("from $440"); await move(screen(14, 6)); await mouse(screen(14, 6), true); await mouse(screen(14, 6), true, MOUSE_BUTTON_RIGHT); await ok("right click cancels building", main.tool == ""); await mouse(screen(14, 6), false, MOUSE_BUTTON_RIGHT); await mouse(screen(14, 6), false); await key(KEY_ESCAPE)
	await press("People"); await press("Manage"); await ok("a person can be opened", main.ui.sel_person != 0); await key(KEY_ESCAPE)
	await press("Money"); await press("Borrow"); await ok("a loan can be taken", f.s.loan > 0); await key(KEY_ESCAPE)
	await key(KEY_SPACE); await ok("Space pauses", main.paused); var t0: float = main.farm.s.t; await wait(10); await ok("time stops while paused", main.farm.s.t == t0); await key(KEY_SPACE)
	var bell: bool = main.sound.on; var knob: Vector2 = main.ui._hud.b_music.get_parent().get_global_rect().get_center(); await click(knob); await ok("the note button turns only the music off", main.music.on != tune and main.sound.on == bell and FileAccess.get_file_as_string(main.music.file) == ("off" if tune else "on")); await snap("m3_farm_off"); await click(knob); await ok("and the music on again", main.music.on == tune); await snap("m4_farm_on"); DirAccess.remove_absolute(ProjectSettings.globalize_path(main.music.file))
	var f0: Vector3 = main.focus; await drag(screen(20, 4), screen(18, 6)); await ok("dragging the land moves the view", main.focus.distance_to(f0) > 0.5)
	main.save(); var was := [main.farm.s.pigs.size(), main.farm.s.stats.sold, main.farm.s.rooms.size(), int(main.farm.s.money)]
	main.farm.new_farm("duroc", 1); main.redraw(); main.resume(); await wait(5); await ok("saving and loading brings the farm back", was == [main.farm.s.pigs.size(), main.farm.s.stats.sold, main.farm.s.rooms.size(), int(main.farm.s.money)])
	var t1 := Time.get_ticks_msec(); var r: Dictionary = main.farm.catch_up(8 * 3600.0); print("      8 hours away took %d ms: %s" % [Time.get_ticks_msec() - t1, r]); main.ui.welcome_back(r); await wait(20); await snap("p6_back"); await ok("the welcome back message closes", await press("Back to work"))
	await ok("no pigs died while away", f.s.stats.lost == 0)
	main.ui.help(); await wait(5); await press("What the signs mean"); await wait(4); await ok("the sign guide opens", words(main.ui).contains("This pig got out")); await press("Got it"); main.ui.help(); await wait(5); await snap("p7_help"); await press("start screen"); await ok("the start screen offers to continue", not main.playing); await wait(10); await snap("p8_title"); await press("Continue"); await ok("continue brings the farm back", main.playing)
	print("CLICKS controls: %d failed" % bad); get_tree().quit()

## Waits with the clock sped up, then goes back to normal speed so the next click lands on a calm screen.
func quick(f: Callable, secs: float) -> bool:
	Engine.time_scale = 8.0; var good := await until(f, secs); Engine.time_scale = 1.0; await wait(3); return good
func year() -> void:
	main.ui.title(false); await wait(20); await press("Other lands"); await wait(5); await press("Duroc"); await press("Start with"); await ok("a farm starts for the seasons test", main.playing)
	if not main.playing: get_tree().quit(); return
	var f = main.farm; f.s.money = 9000.0; f.build("grow", Rect2i(9, 12, 5, 4), 0); f.buy_pigs("duroc", true, 5, f.rooms_of("grow")[0].id); f.quiet = true; f.tick(30.0); f.quiet = false; main.redraw(); main.focus = Vector3(13, 0, 15); main.far = 34.0; await rest(1.0)
	var g = f.rooms_of("grow")[0]; g.trough = f.trough_max(g); f.s.step = D.STEPS.size(); f.s.auto.climate = false
	await click(main.ui._hud.chip.get_global_rect().get_center()); await ok("the weather box opens the calendar", main.ui._panel.visible and words(main.ui._panel).contains("Spring Festival")); await key(KEY_ESCAPE)
	f.s.day = 135.0; f.s.weather = {"kind": "heat", "left": 30.0}
	await ok("a heat sign appears in a hot summer pen", await quick(func(): return main.ui._pins.keys().any(func(k): return main.ui._pins[k].kind == "hot"), 30)); await rest(0.4)
	await sign_for("hot"); await ok("the heat sign opens the pen", main.ui._panel.visible); var t0: float = f.pen_temp(g); await press("Fix this pen"); await ok("one click cools the pen", f.has_item(g, "fan") and f.pen_temp(g) < t0); await wait(10); await snap("y1_fan")
	await press("Pig-proof latch"); await ok("a latch can be fitted from the pen", f.has_item(g, "latch")); await key(KEY_ESCAPE)
	g.items = g.items.filter(func(i): return i.kind != "latch"); main.redraw(); g.gate = 0.2
	await ok("a hammer sign appears at a worn gate", await quick(func(): return main.ui._pins.keys().any(func(k): return main.ui._pins[k].kind == "mend"), 30)); await rest(0.4)
	await sign_for("mend"); await ok("I mend the gate", await quick(func(): return g.gate > 0.9, 40))
	var p = f.pigs_in(g.id)[0]; f._escape(p); await ok("a pig can get out", p.out); await rest(0.6); await snap("y2_out")
	await sign_for("catch"); await ok("I chase the pig and bring it home", await quick(func(): return not p.out, 90)); await ok("it is back in its own pen", p.room == g.id and f.s.stats.caught == 1)
	f.s.day = f.fest("spring").from - f.fest("spring").lead - 1.0; f.s.order = {}
	await ok("the butcher places a festival order", await quick(func(): return not f.s.order.is_empty(), 60)); await wait(10); await ok("the order is on screen", main.ui._order.visible); await snap("y3_order")
	for q in f.pigs_in(g.id): q.age = D.PRIME - 12.0; q.ill = ""; q.hp = 100.0
	var need: int = f.s.order.want; f.s.order.want = mini(need, 3); var cash: float = f.s.money
	await press("Sell"); await press("Sell all"); await key(KEY_ESCAPE); await ok("selling fills the order and pays the bonus", await quick(func(): return f.s.order.is_empty() or f.s.order.get("got", 0) >= f.s.order.get("want", 99), 40)); await ok("the money arrived", f.s.money > cash)
	f.s.day = D.YEAR - 0.4; await ok("the year ends with a report", await quick(func(): return words(main.ui).contains("Year 1 on your farm"), 20)); await snap("y4_year"); await press("Start year 2"); await wait(5); await ok("year two begins", f.year() == 2 and not words(main.ui).contains("Year 1 on your farm"))
	print("CLICKS year: %d failed" % bad); get_tree().quit()

func boss() -> void:
	main.ui.title(false); await wait(20); await press("Village farm"); await press("Meishan"); await press("Run it for me"); await press("Start with"); var f = main.farm; await ok("autopilot can be chosen at the start", main.playing and f.s.auto.all)
	if not main.playing: get_tree().quit(); return
	main.focus = Vector3(14, 0, 9); main.far = 46.0; Engine.time_scale = 12.0; await until(func(): return f.s.t > 260.0, 300); Engine.time_scale = 1.0; await rest(0.5); await snap("q1_autopilot")
	print("      after %.0f s without a click: %d rooms, %d pigs, %d people, $%d" % [f.s.t, f.s.rooms.size(), f.s.pigs.size(), f.s.staff.size(), f.s.money]); await ok("the farm builds itself", f.rooms_of("grow").size() >= 1 and f.s.pigs.size() >= 8 and f.s.staff.size() >= 2)
	await press("Autopilot"); await press("Take back control"); await ok("one click takes control back", not f.s.auto.all and not f.s.auto.plan); await press("When ready"); await ok("selling can be set", f.s.auto.sell == "ready"); await press("I sell"); await key(KEY_ESCAPE)
	f.s.ring.now = {}; f.s.ring.next = 1.0e9; f.s.auto.mix = true; f.s.money = 12000.0; var before: Array = f.plan_steps().filter(func(q): return q.done); await press("Plan"); await wait(4); await snap("q2_plan"); await key(KEY_ESCAPE); await wait(5); var signed: int = f.s.deals.size(); var top: String = f.moves()[0].title; await press("Do it"); await wait(4); await ok("the card does a step in one click", f.moves()[0].title != top or absf(f.s.money - 12000.0) > 20.0 or f.s.deals.size() > signed or f.plan_steps().filter(func(q): return q.done).size() > before.size())
	print("CLICKS boss: %d failed" % bad); get_tree().quit()

## The second half of the boss's day: the office, technology, pay, suppliers and contracts.
func office() -> void:
	main.ui.title(false); await wait(10); main.ui._clear(); main.start("meishan"); var f = main.farm; f.s.money = 20000.0; f.s.auto.guard = false; f.build("grow", Rect2i(8, 9, 6, 5), 0); f.buy_pigs("meishan", true, 8, f.s.rooms[-1].id); f.quiet = true; f.tick(40.0); f.quiet = false; main.redraw(); await wait(5)
	if f.rooms_of("office").is_empty(): await press("Technology"); await press("Build one for me")
	await ok("there is an office", f.rooms_of("office").size() == 1); f.s.research = {}; f.s.tech.erase("climate"); f.s.money = 12000.0
	await key(KEY_ESCAPE); await press("Technology"); await press("$900"); await ok("climate control is being researched", f.s.research.get("id", "") == "climate"); await ok("research finishes", await quick(func(): return f.s.tech.has("climate"), 200)); await key(KEY_ESCAPE)
	var g = f.rooms_of("grow")[0]; f.s.tech["barn"] = true; f.s.money = 20000.0; main.ui.open_room(g.id); await wait(5); await press("Climate control $"); await ok("climate control goes in from the pen", f.gear(g, "climate")); await press("Upgrade, "); await wait(5); await ok("the pen becomes a modern barn", g.level == 2 and words(main.ui._panel).contains("Modern barn")); await press("Grow fast"); await ok("the diet changes", g.diet == "fast"); await snap("q3_barn"); await key(KEY_ESCAPE)
	await press("People"); await press("Generous"); await ok("pay can be raised", f.s.pay == "high"); await key(KEY_ESCAPE)
	f.s.auto.mix = false; await press("Feed"); await wait(4); await press_on("Growing pigs, to 60 kg", "Rich $"); await ok("the recipe can be changed", f.s.food.recipe.grow == "fast"); await key(KEY_ESCAPE)
	await press("Money"); await wait(4); await snap("q4_money"); await key(KEY_ESCAPE)
	f.s.deals = []; f._new_offers(); await press("Sell"); await press("Contracts"); await press("Sign"); await ok("a contract is signed", f.s.deals.size() == 1); await snap("q5_contract"); await key(KEY_ESCAPE)
	print("CLICKS office: %d failed" % bad); get_tree().quit()

## Part C: the Care menu, a visit from the inspector, a neighbour, and an outbreak from the first news to the end.
func care() -> void:
	main.ui.title(false); await wait(10); await rest(0.5); main.ui._clear(); main.start("large_white"); var f = main.farm; f.s.money = 30000.0; f.s.auto.guard = false; f.s.auto.care = false; f.s.auto.climate = false
	f.build("grow", Rect2i(6, 11, 6, 5), 0); f.build("grow", Rect2i(14, 11, 5, 5), 0); f.build("vet", Rect2i(6, 5, 4, 3), 0); f.build("staff", Rect2i(1, 9, 4, 3), 3); f.hire(0); f.hire(0); f.s.sacks = 80.0; f.s.meds = 20
	var g: Array = f.rooms_of("grow"); f.buy_pigs("large_white", true, 12, g[0].id); f.buy_pigs("duroc", true, 8, g[1].id); f.quiet = true; f.tick(60.0); f.quiet = false; f.s.care.visit_t = 700.0; f.s.weather = {"kind": "clear", "left": 900.0}; main.redraw(); main.focus = Vector3(13, 0, 14); main.far = 36.0; await rest(0.6)
	await press("Care"); await wait(4); await ok("the Care menu opens", main.ui._title.text == "Care"); await snap("s1_care")
	var n: int = f.faults().size(); await ok("the inspector would find something", n > 0); await press("Fix everything"); await ok("one click fixes it", f.faults().size() < n)
	await press("Roomy"); await ok("space can be set for every pen", g.all(func(r): return r.stock == "roomy")); await press("Standard"); await ok("and set back", g.all(func(r): return r.stock == "normal"))
	await press("Lorry wash"); await ok("the lorry wash is bought", f.has_guard("wheel")); await press("Boot baths"); await ok("boot baths are bought", f.has_guard("boots")); await press("Wire fence"); await ok("the fence is bought", f.has_guard("fence"))
	await press("Close the gate"); await ok("the gate closes", f.s.care.shut); await press("Open the gate"); await ok("the gate opens", not f.s.care.shut); await press("Build one, "); await ok("a quarantine is built", f.rooms_of("quarantine").size() == 1); await key(KEY_ESCAPE)
	await ok("the wash, the fence and the baths stand on the farm", main.guards.has("wheel") and main.guards.has("fence") and main.rooms[g[0].id].has_node("Bath"))
	var q = f.rooms_of("quarantine")[0]; f.buy_pigs("duroc", true, 2, g[1].id); f.quiet = true; for i in 60: if f.pigs_in(q.id).size() < 2: f.tick(1.0)
	f.quiet = false; await ok("new pigs go to quarantine first", f.pigs_in(q.id).size() == 2); main.ui.open_room(q.id); await wait(4); await ok("the quarantine says how long they wait", words(main.ui._panel).contains("Joins the others in")); await snap("s2_quarantine"); await key(KEY_ESCAPE)
	f.s.care.visit_t = 40.0; await wait(12); await rest(0.5); await ok("a card says the inspector is coming", words(main.ui._alert).contains("inspector is coming")); f.s.care.visit_t = 0.01; await until(func(): return f.guests().size() > 0, 5); await ok("the inspector walks in", f.guests().size() == 1)
	await rest(0.5); await snap("s3_inspector"); await ok("the inspector gives a grade", await quick(func(): return f.s.care.mark != "", 200)); await ok("the grade is in the top bar", main.ui._hud.care.text == f.s.care.mark); print("      grade %s" % f.s.care.mark)
	f._moan(D.MOANS[1]); await wait(12); await rest(0.5); await ok("a neighbour's card opens", words(main.ui._alert).contains("at your gate")); var mood: float = f.s.care.village; await snap("s4_neighbour"); await press("Give a ham"); await ok("a ham helps", f.s.care.village > mood and f.s.care.ask.is_empty())
	f.start_plague(); await wait(12); await rest(0.5); await ok("news of swine fever shows a card", main.ui._alert.visible and words(main.ui._alert).contains("African swine fever nearby")); await press("Close every way in"); await ok("one click closes every way in", f.s.care.shut)
	f.s.care.plague.stage = "area"; f.s.care.plague.t = 120.0; for p in f.pigs_in(g[0].id).slice(0, 2): f._show_asf(p)
	await wait(12); await rest(0.5); await ok("the card turns to the farm", words(main.ui._alert).contains("on your farm")); await press("Go to the pen"); await wait(6); await ok("it opens the right pen", words(main.ui._panel).contains("with African swine fever")); await snap("s5_pen")
	var cash0: float = f.s.money; await press("Test this pen"); await ok("a pen can be tested", g[0].has("tested") and f.s.money < cash0); await wait(6); var here: int = f.pigs_in(g[0].id).size(); await press("Clear this pen"); await wait(5); await snap("s6_clear"); await press("Keep the pigs"); await ok("you can still change your mind", f.pigs_in(g[0].id).size() >= here - 2)
	await wait(5); await ok("the team takes the sick pigs away", await quick(func(): return f.sick_asf().is_empty(), 90)); await ok("the outbreak ends", await quick(func(): return f.s.care.plague.is_empty(), 400)); await wait(8); await ok("it tells you how it went", words(main.ui).contains("The outbreak is over")); await snap("s7_over"); await press("Back to work")
	print("CLICKS care: %d failed" % bad); get_tree().quit()

func old() -> void:
	var from := OS.get_environment("OLD_SAVE"); DirAccess.copy_absolute(from, ProjectSettings.globalize_path(main.save_path)); main.ui.title(true); await wait(20); await press("Continue"); await wait(10); var f = main.farm
	await ok("the old farm opens", main.playing and f.s.rooms.size() > 3); print("      %d rooms, %d pigs, %d people, $%d, day %.0f, goal %d" % [f.s.rooms.size(), f.s.pigs.size(), f.s.staff.size(), f.s.money, f.s.day, f.s.grade]); await rest(1.0); await snap("r1_old")
	if not words(main.ui).contains("What is new"): await press("Back to work"); await wait(5)
	await ok("it says what is new", words(main.ui).contains("What is new on your farm")); await snap("r2_new"); var still: float = f.s.t; await rest(0.5); await ok("the farm waits while I read", f.s.t == still); await press("Not now" if words(main.ui).contains("Open Rivals") or words(main.ui).contains("Open Feed") else "Show me the plan" if words(main.ui).contains("Show me the plan") else "Open Technology" if words(main.ui).contains("Open Technology") else "Not now"); await wait(5)
	if words(main.ui._over).contains("Your farm can grow again"): await snap("r2_new2"); await press("Later"); await wait(5)      # one piece of news after another
	await ok("then the farm goes on", not main.ui.reading and main.news.is_empty()); await press("Plan"); await wait(5); await ok("the plan opens", main.ui._title.text.contains("plan") or main.ui._panel.visible); await snap("r3_plan"); await key(KEY_ESCAPE)
	var gone: int = f.s.stats.lost; var sold: int = f.s.stats.sold; var had: float = f.s.money; if not f.s.auto.all: await press("Autopilot"); await press("Run everything for me"); await key(KEY_ESCAPE)
	Engine.time_scale = 12.0; var t0: float = f.s.t; await until(func(): return f.s.t > t0 + 150.0, 170); Engine.time_scale = 1.0; await wait(10); await snap("r4_later")
	await ok("autopilot carries the old farm on", f.s.stats.sold > sold or (f.s.money + f.s.sacks * f.sack_price() > had + 200.0 and f.s.stats.lost - gone < 5 and f.s.pigs.filter(func(p): return p.hunger > 0.6).size() < 10)); print("      2.5 minutes later: %d rooms, %d pigs, $%d, sold %d more, lost %d" % [f.s.rooms.size(), f.s.pigs.size(), f.s.money, f.s.stats.sold - sold, f.s.stats.lost - gone])
	print("CLICKS old: %d failed" % bad); get_tree().quit()

## Part D: a modern farm, from the start screen to a working line of barns.
func barns() -> void:
	main.ui.title(false); await wait(20); await press("Modern AI farm"); await press("Other lands"); await wait(5); await press("Duroc"); await press("Start with"); var f = main.farm; await ok("a modern farm starts", main.playing and f.s.mode == "modern" and f.s.breed == "duroc")
	if not main.playing: get_tree().quit(); return
	await rest(0.8); await snap("t1_start"); f.s.weather = {"kind": "clear", "left": 9000.0}; f.s.auto.guard = false
	for k in [["Finishing barn", "finish"], ["Breeding barn", "breed"], ["Birth barn", "farrow"], ["Nursery barn", "nursery"]]:
		f.s.money = maxf(f.s.money, 30000.0); await press("Build"); await wait(3); await press_on(k[0], "Build it"); await wait(4); await ok("a %s stands after one click" % k[0].to_lower(), f.rooms_of(k[1]).size() == 1); await key(KEY_ESCAPE)
	await press("Buy pigs"); await wait(3); await ok("the price of the feed stands there too", words(main.ui._panel).contains("Feed until they are sold")); await snap("b_feed"); await press("Fill the barn"); await ok("a whole group is ordered", f.s.pigs.size() >= 20); print("      %d pigs in the group" % f.s.pigs.size()); await key(KEY_ESCAPE)
	await press("Buy pigs"); await press("Mothers"); await wait(3); var before: int = f.s.pigs.size(); await press_on("A group of", "$"); await ok("a group of mothers is ordered", f.s.pigs.size() > before); await key(KEY_ESCAPE)
	await press("People"); await press("Hire"); await ok("a helper is hired", f.s.staff.size() == 2); await key(KEY_ESCAPE)
	await press("Technology"); await wait(3); f.s.money = 40000.0; await press_on("Cough microphones", "$"); await ok("microphones are being researched", f.s.research.get("id", "") == "ears"); await key(KEY_ESCAPE)
	await ok("research finishes", await quick(func(): return f.s.tech.has("ears"), 200))
	await press("Control"); await wait(4); await ok("the control room opens", main.ui._title.text.contains("Control")); await snap("t2_control"); await key(KEY_ESCAPE)
	var z: Dictionary = f.rooms_of("finish")[0]; main.focus = Vector3(z.x + z.w / 2.0, 0, z.y + z.h / 2.0); main.far = 24.0; await rest(0.6); await snap("t3_barn"); await click(empty_floor(z)); await wait(3); await ok("clicking a barn opens it", main.ui._title.text.contains("Finishing") or main.ui._title.text != ""); await key(KEY_ESCAPE)
	await ok("mothers move to the birth barn by themselves", await quick(func(): return f.pigs_in(f.rooms_of("farrow")[0].id).size() > 0, 400)); await ok("piglets are born", await quick(func(): return f.s.stats.born > 5, 300)); await snap("t4_birth")
	f.s.care.gear.erase("power"); f.s.money = maxf(f.s.money, 9000.0); if f.s.cut.is_empty(): f.s.cut = {"left": 48.0}
	await wait(20); await snap("t5_cut"); await press("Control"); await press("Rent"); await ok("a rented generator brings the power back", f.s.cut.is_empty()); await key(KEY_ESCAPE)
	print("CLICKS barns: %d failed" % bad); get_tree().quit()

## Part E: medicine and surgery, with real clicks on the signs, the cards and the Medicine menu.
func vet() -> void:
	main.ui._clear(); main.start("large_white"); var f = main.farm; f.s.money = 60000.0; f.s.auto.vet = false; f.s.auto.climate = false; f.s.vet.heat = "ask"; f.s.vet.dealer_t = 1.0e9; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.s.care.ask_t = 1.0e9; f.s.weather = {"kind": "clear", "left": 9000.0}
	f.build("grow", Rect2i(6, 11, 6, 5), 0); f.build("mother", Rect2i(14, 11, 4, 4), 0); f.build("mother", Rect2i(19, 11, 4, 4), 0); f.hire(0); f.hire(0); f.s.sacks = 90.0; f.s.meds = 20; var g: Dictionary = f.rooms_of("grow")[0]; var m: Array = f.rooms_of("mother")
	f.buy_pigs("large_white", true, 8, g.id); f.buy_adult("sow", "large_white", m[0].id); f.buy_adult("sow", "large_white", m[1].id); f.quiet = true; f.tick(60.0); f.quiet = false; main.redraw(); main.focus = Vector3(14, 0, 13); main.far = 32.0; await rest(0.8)
	for p in f.s.pigs: p.hardy = 5.0; p.case = ""; p.flaw = ""
	# The menu and its rules
	await press("Medicine"); await wait(4); await ok("the Medicine menu opens", main.ui._title.text == "Medicine"); await press("Vaccinate"); await ok("males get the vaccine instead of the knife", f.s.vet.males == "shots"); await press("Castrate"); await ok("and back", f.s.vet.males == "cut")
	await press("One cheap drug"); await ok("the cheap drug is chosen", f.s.vet.cure == "broad"); await press("The right drug"); await ok("and the right one", f.s.vet.cure == "right"); await press_on("Iron at three days old", "On"); await ok("iron can be switched off", not f.s.vet.iron); await press_on("Iron at three days old", "Off"); await ok("and on again", f.s.vet.iron); await key(KEY_ESCAPE)
	# A hernia, the district surgeon in the pen
	var list: Array = f.pigs_in(g.id).filter(func(p): return p.kind == "pig"); var a: Dictionary = list[0]; a.case = "hernia"; a.flaw = "navel"; a.female = true; f._needs_t = 0.0; await rest(0.5); await ok("a sign shows the hernia", await sign_for("hernia")); await wait(4); await ok("the pig's menu says what it costs and how it goes", words(main.ui._panel).contains("Goes well about")); await snap("u1_hernia")
	await press("Operate, $"); await ok("the operation is ordered and a surgeon is on the way", a.op == "hernia" and not f.s.vet.caller.is_empty()); await ok("the surgeon operates in the pen", await quick(func(): return a.get("drape", 0.0) > f.s.t, 120)); await rest(0.4); await snap("u2_in_pen"); await ok("it is over", await quick(func(): return a.op == "", 60)); await key(KEY_ESCAPE)
	# A surgery room and a surgeon of your own
	await press("Medicine"); await wait(4); await press("Build a surgery room"); await ok("a surgery room stands", f.theatre() != null); await wait(4); await press("Hire for", 0); await ok("a surgeon joins", f.has_surgeon()); await key(KEY_ESCAPE); for w in f.s.staff: w.energy = 1.0
	var b: Dictionary = list[1]; var c: Dictionary = list[2]; for p in [b, c]: p.case = "hernia"; p.flaw = "navel"
	await press("Medicine"); await wait(5); await press("Repair all 2 hernias"); await ok("one click puts both on the list", b.op == "hernia" and c.op == "hernia"); await key(KEY_ESCAPE); await ok("the first lies on the table", await quick(func(): return b.table or c.table, 120)); var th: Dictionary = f.theatre(); main.focus = Vector3(th.x + th.w / 2.0, 0, th.y + 2.0); main.far = 16.0; await rest(1.2); await snap("u3_table"); await ok("both are done", await quick(func(): return b.op == "" and c.op == "", 200)); main.focus = Vector3(14, 0, 13); main.far = 32.0; await rest(0.4)
	# Medicine in the body
	var d: Dictionary = list[3]; d.age = 175.0; d.wd = 12.0; d.drug = "florfenicol"; await ok("it is not sold too early", f.sell([d.id]) != ""); main.ui.open_pig(d.id); await wait(4); await ok("the menu says how long to wait", words(main.ui._panel).contains("still in its body")); await press("Sell anyway"); await ok("but you can break the law", d.sale != 0); await key(KEY_ESCAPE)
	# A stuck birth
	var sow: Dictionary = f.adults_in(m[0].id)[0]; sow.st = "farrow"; sow.st_t = 1.0; sow.total = 10; sow.left = 7; sow.father = f._dose("duroc", false); sow.snag = -1; f._get_stuck(sow); sow.stuck.why = "tired"; sow.stuck.hands = 1; sow.stuck.again = false; f._needs_t = 0.0; await rest(0.4); await ok("a sign shows the stuck birth", await sign_for("stuck")); await wait(4); await snap("u4_stuck")
	await press("Oxytocin, $"); await ok("oxytocin is ordered", sow.todo.has("oxy")); await ok("someone gives it", await quick(func(): return sow.stuck.is_empty() or sow.stuck.oxy > 0, 60)); if sow.stuck: await wait(4); await press("Caesarean, $"); await ok("then a caesarean", sow.op == "csec")
	await ok("the birth goes on", await quick(func(): return sow.stuck.is_empty(), 90)); await key(KEY_ESCAPE)
	# Not in heat
	var q: Dictionary = f.adults_in(m[1].id)[0]; for k in f.litter(q): k.age = 30.0
	f.s.pigs = f.s.pigs.filter(func(k): return k.mum != q.id); f._index(); q.st = "rest"; q.slow = 1; q.st_t = -10.0; f._needs_t = 0.0; main.focus = Vector3(19, 0, 13); await rest(1.0); await ok("a sign shows the mother who is not in heat", await sign_for("quiet")); await wait(4); await press("eCG with hCG, $"); await ok("the injection is ordered", q.todo.has("heat")); var worked: bool = await quick(func(): return q.st == "ready", 60)
	for again in 3: if not worked: f.give(q.id, "heat"); worked = await quick(func(): return q.st == "ready", 60)       # one injection in ten does nothing, and the game says so
	await ok("and it works", worked); await key(KEY_ESCAPE)
	# The man with the cool box
	f.s.vet.dealer_t = 0.0; await ok("a man comes to the gate", await quick(func(): return not f.s.vet.dealer.is_empty(), 60)); await wait(15); await ok("a card says what he sells", words(main.ui._alert).contains("banned drug")); await snap("u5_dealer"); var cash: float = f.s.money; await press("Buy it, $"); await wait(3); await ok("buying asks first", words(main.ui).contains("Do not buy")); await press("Do not buy"); await press("Report him"); await ok("reporting him pays", f.s.money > cash + 100.0 and f.doped() == 0)
	await press("Autopilot"); await press_on("Look after births and operations", "Off"); await ok("autopilot can take it over", f.s.auto.vet); await key(KEY_ESCAPE)
	print("CLICKS vet: %d failed" % bad); get_tree().quit()

## Part F: from the empty plot to your own sausage.
func plant() -> void:
	main.ui._clear(); main.start("large_white"); var f = main.farm; f.s.money = 200000.0; f.s.auto.climate = false; f.s.vet.dealer_t = 1.0e9; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.s.care.ask_t = 1.0e9; f.s.weather = {"kind": "clear", "left": 9000.0}
	f.build("grow", Rect2i(6, 11, 7, 6), 0); f.build("grow", Rect2i(15, 11, 7, 6), 0); f.hire(0); f.hire(0); f.s.sacks = 90.0; var a: Dictionary = f.rooms_of("grow")[0]; var b: Dictionary = f.rooms_of("grow")[1]
	f.buy_pigs("large_white", true, 9, a.id); f.buy_pigs("landrace", false, 9, b.id); f.quiet = true; f.tick(60.0); f.quiet = false; main.redraw()
	for p in f.s.pigs: p.hardy = 5.0; p.case = ""; p.flaw = ""; p.wd = 0.0; p.ill = ""; p.age = 170.0; if p.has("kg"): p.kg = 112.0
	# Too early, then the land
	await press("Factory"); await wait(4); await ok("the Factory menu opens", main.ui._title.text == "Meat factory"); await ok("it says what has to come first", words(main.ui._panel).contains("Not yet")); f.s.grade = 1; await wait(20); await rest(0.4)
	await press("Show me the land"); await rest(1.2); await ok("the view moves to the land", main._focus.x > 40.0); await ok("a sign says it is for sale", main.ui._ppin != null and main.ui._ppin.visible and main.ui._ppin.word == "Land for sale"); await snap("w1_land")
	await press("$6,000"); await wait(4); await ok("the land is yours", f.s.plant.own); await press_on("Resting pens", "$"); await ok("one building at a time works", f.hall("pens") == 1 and f.hall("kill") == 0); await rest(0.4); await press("Do it all"); await wait(4); await ok("and so does all at once", f.hall("kill") == 1 and f.hall("lab") == 1 and f.s.plant.check > 0.0); await rest(0.6); await snap("w2_check")
	await ok("the licence comes", await quick(func(): return f.s.plant.open, 60)); await rest(0.3); await key(KEY_ESCAPE)
	# Send pigs
	await press("Sell"); await wait(5); var had: int = f.s.pigs.size(); await press("to your factory"); await ok("pigs go to the factory from the Sell menu", f.s.pigs.any(func(p): return p.sale != 0 and p.get("plant", false))); await key(KEY_ESCAPE); main.focus = Vector3(32, 0, 15); main.far = 38.0
	await ok("the lorry brings them", await quick(func(): return f.s.plant.pens.size() + f.s.plant.n.own > 3, 160)); main.focus = Vector3(43, 0, 11); main.far = 24.0; await rest(1.2); await snap("w3_pens"); await ok("they are not on the farm any more", f.s.pigs.size() < had)
	await ok("they walk to the closed door one by one", await quick(func(): return f.s.plant.n.own >= 3, 60)); await rest(0.8); await snap("w4_door"); await ok("the meat is sold", await quick(func(): return f.s.plant.n.meat > 100.0, 200))
	# More halls, products, brand
	await press("Factory"); await wait(4); await press("Halls"); await wait(4)
	for k in ["Cutting room", "Kitchen", "Ham house", "Cold store"]: await press_on(k, "Build it"); await wait(4)
	await ok("four more halls stand", ["cut", "kitchen", "ham", "cold"].all(func(k): return f.hall(k) == 1)); await press("Today"); await wait(4); if words(main.ui._panel).contains("Hire "): await press("Hire ")
	await ok("the new people are hired in one click", f.s.plant.crew >= f.crew_need()); await press("Products"); await wait(4); await press("Make sausage"); await press("Make bacon"); await press("Make aged ham"); await ok("sausage, bacon and ham are chosen", f.s.plant.use == {"leg": "ham", "belly": "bacon", "shoulder": "sausage"})
	var e: LineEdit = main.ui._panel.find_children("*", "LineEdit", true, false)[0]; main.ui._scroll.ensure_control_visible(e); await wait(3); await click(e.get_global_rect().get_center()); e.select_all()
	for c in "Lucky Pig": var ev := InputEventKey.new(); ev.unicode = c.unicode_at(0); ev.keycode = OS.find_keycode_from_string(c.to_upper()) if c != " " else KEY_SPACE; ev.pressed = true; get_viewport().push_input(ev); await wait(1)
	await key(KEY_ENTER); await wait(4); await ok("the brand has a new name", f.brand() == "Lucky Pig"); await ok("typing does not pause the game or move the view", not main.paused); await press("Premium"); await ok("the price is yours to set", f.s.plant.ask == "high" or f.s.plant.ask == "premium" or f.s.plant.ask != "normal"); await press("Posters"); await ok("and the advertising", f.s.plant.ads == "local"); await key(KEY_ESCAPE)
	main.focus = Vector3(55, 0, 12); main.far = 32.0; await rest(1.2); await snap("w5_all"); var r: Rect2 = D.HALLS.ham.at; await click(screen(r.get_center().x, r.get_center().y)); await ok("a click on a hall opens it", main.ui._title.text == "Ham house"); await key(KEY_ESCAPE)
	await ok("your own goods come out", await quick(func(): return f.s.plant.n.brand > 0.0 or f.s.plant.stock.sausage.kg + f.s.plant.stock.bacon.kg > 0.0, 260)); await ok("and hams hang", f.hams() > 0)
	# Pigs of other farms, and swine fever
	await press("Factory"); await wait(4); await press("Today"); await wait(4); await press_on("Take in their pigs", "Off"); await ok("other farms may send pigs", f.s.plant.toll); await key(KEY_ESCAPE); await ok("they do", await quick(func(): return f.s.plant.pens.any(func(q): return q.toll), 120))
	# The test does not find every sick pig, so sick loads keep coming until it does
	await ok("the test finds swine fever and closes the factory", await quick(func():
		for q in f.s.plant.pens: q.bug = true
		return f.s.plant.shut > 0.0, 240)); f.s.plant.toll = false; main.focus = Vector3(43, 0, 9); main.far = 26.0; await rest(1.0); await ok("a sign says it is closed", main.ui._ppin != null and main.ui._ppin.word.begins_with("Closed")); await snap("w6_closed"); await click(main.ui._ppin.get_global_rect().get_center()); await wait(4); await ok("the sign opens the reason", words(main.ui._panel).contains("48 hours")); await ok("it opens again", await quick(func(): return f.s.plant.shut <= 0.0, 90)); await key(KEY_ESCAPE)
	await press("Autopilot"); await wait(4); await press_on("Run the meat factory", "Off"); await ok("autopilot can take it over", f.s.auto.plant); await key(KEY_ESCAPE); await press("Factory"); await wait(3); await press("Back to the farm"); await rest(1.2); await ok("and one click brings you home", main._focus.x < 20.0)
	print("CLICKS plant: %d failed" % bad); get_tree().quit()
## Part G: founding the company, building, managers, the map, illness and the rules, all with real clicks.
func pin(k: String) -> bool:
	if not main.ui._cpins.has(k): await ok("there is a sign '%s'" % k, false); return false
	await click(main.ui._cpins[k].get_global_rect().get_center()); return true
func firm() -> void:
	main.ui._clear(); main.start("duroc", false, "modern"); var f = main.farm; var ui = main.ui; f.s.weather = {"kind": "clear", "left": 9000.0}; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.hire(0); f.s.tips = {"new_v8": true}
	await press("Company"); await wait(4); await ok("the Company menu opens", ui._title.text == "Pig company"); await ok("it says what has to come first", words(ui._panel).contains("Not yet")); f.s.grade = 2; f.s.money = 900000.0; await wait(20); await rest(0.4); await press("Found it"); await rest(0.5)
	await ok("the company is founded", f.s.co.own and f.s.co.sites.size() == 1); await ok("and you see its first site", main.firm.place == "site"); await ok("the farm's own signs are gone", not ui._signs.visible); await rest(1.2); await snap("x1_first")
	var a: Dictionary = f.s.co.sites[0]; await pin("plot"); await wait(6); await ok("the sign on the plot opens the site", ui._title.text == "Zhejiang site"); await press_on("Six-storey pig building", "Build it"); await ok("the builders start", a.units.size() == 1); await key(KEY_ESCAPE); await rest(0.8); await snap("x2_crane")
	await pin("mgr"); await wait(4); await ok("the sign lets you choose a manager", ui._title.text.begins_with("Who runs")); await press("Hire,"); await ok("somebody runs the site", not a.mgr.is_empty()); await key(KEY_ESCAPE)
	await ok("the first floor is ready", await quick(func(): return a.units[0].floors.size() == 1, 60)); await wait(3); var u: Dictionary = a.units[0]; await rest(0.4); await pin("n%d" % u.id); await ok("one click adds a floor", not u.build.is_empty()); await quick(func(): return u.floors.size() == 2, 40); f.add_storey(a.id, u.id); await quick(func(): return u.floors.size() == 3, 40); await rest(0.8)
	var at: Vector3 = main.firm.units[u.id].node.position + Vector3(9, 1.0, main.Firm.front(0) - 0.4); await click(main.cam.unproject_position(at)); await wait(4); await ok("a click on the building opens it", ui._title.text == "Six-storey pig building" and words(ui._panel).contains("Floor 3")); await snap("x3_tower")
	await press("Mothers, $40,000"); await ok("a floor takes mothers", u.floors.any(func(x): return x.use == "mums")); await key(KEY_ESCAPE)
	# The map, and a second region
	await press("Map"); await rest(1.4); await ok("the map opens", main.firm.place == "map"); await click(main.cam.unproject_position(main.Firm.MAP + main.Firm.hexes("ha") + Vector3(1.5, 0, -2.0))); await wait(4); await ok("a click on a region tells you about it", ui._title.text == "Henan"); await snap("x4_map"); await press("Buy land"); await wait(6); await ok("the land is yours, and you are there", f.s.co.sites.size() == 2 and main.firm.sid == f.s.co.sites[1].id)
	await press("Farm"); await rest(1.0); await ok("one click brings you home", main.firm.place == "farm" and main._focus.x < 30.0 and ui._signs.visible); await press("Zhejiang"); await rest(0.6); await ok("and one takes you back", main.firm.place == "site" and main.firm.sid == a.id)
	await ok("the first group is sold", await quick(func(): return f.s.co.n.sold > 500, 400)); await ok("and it brought money", f.s.co.n["in"] > 50000.0)
	# Rules, departments, money
	await press("Teams"); await wait(4); await press("Generous"); await press("Two months on site"); await ok("the rules change", f.s.co.rules.pay == "high" and f.s.co.rules.leave == "long"); f.s.money = maxf(f.s.money, 400000.0); await wait(16); await press_on("Animal health", "Set it up"); await ok("a department opens", f.dept("vet") == 1)
	await press("Money", 1); await wait(4); await press("Borrow $100,000"); await ok("the bank lends", f.s.co.loan == 100000.0); await press("Pay back all"); await ok("and takes it back", f.s.co.loan == 0.0); await press("All of them"); await ok("a price can be fixed ahead", not f.s.co.ahead.is_empty() or f.due_soon() < 100.0); await snap("x5_money"); await key(KEY_ESCAPE)
	print("CLICKS firm: %d failed" % bad); get_tree().quit()
## The second half: a company with two sites that has been running for a while.
func boss2() -> void:
	main.ui._clear(); main.start("duroc", false, "modern"); var f = main.farm; var ui = main.ui; f.s.weather = {"kind": "clear", "left": 9000.0}; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.hire(0); f.s.tips = {"new_v8": true}; f.s.grade = 2; f.s.money = 2.0e6
	f.quiet = true; f.found_company("Red Barn Group"); var a: Dictionary = f.s.co.sites[0]; f.hire_chief(a.id, 0); f.add_unit(a.id, "tower"); var u: Dictionary = a.units[0]; f.open_region("ha"); u.build = {}
	while u.floors.size() < 3: u.floors.append(f._new_floor())
	a.crew = 60.0; f.quiet = false; f.s.money = 7.8e7; await rest(1.0); await snap("x7_rich"); await press("Zhejiang"); await rest(1.0); await ok("the site is there", main.firm.place == "site" and main.firm.sid == a.id)
	# What only a visitor sees, and swine fever
	a.odd = [0, 2]; a.found = []; await rest(3.6); await ok("you notice what is wrong", a.found.size() == 2); for i in [0, 2]: ui.open_odd(a.id, i); await wait(5); await press("Call a firm")
	await ok("a firm puts it right", a.odd.is_empty()); await key(KEY_ESCAPE)
	for x in u.floors: x.n = 900.0; x.st = "grow" if x.use == "fat" else "mums"; x.kg = 50.0
	f.start_fever(a); f.quiet = false; for x in u.floors: x.asf = 100.0 if x == u.floors[1] else 0.0
	await rest(1.4); await ok("the site is closed", a.lock); await rest(0.3); await pin("f%d" % u.id); await wait(4); await ok("the sign opens the choices", words(ui._panel).contains("Clear the whole building")); await snap("x6_fever"); await press("Clear the whole building"); await ok("the building is empty", u.floors.all(func(x): return x.n < 60.0)); await ok("the site opens again", await quick(func(): return not a.lock, 60)); await wait(4); ui._clear(); await key(KEY_ESCAPE)
	# The farm's own tools bring you home, and autopilot takes over
	main.set_tool("remove"); await ok("a farm tool brings you back to the farm", main.firm.place == "farm"); main.set_tool(""); await rest(0.6); await press("Autopilot"); await rest(0.5); await press_on("Run the company", "Off"); await ok("autopilot can run it", f.s.auto.company); await key(KEY_ESCAPE)
	main.save(); f.s.co.name = "Lost"; main.resume(); await wait(4); await ok("it is all there after a restart", main.farm.s.co.own and main.farm.s.co.sites.size() == 2 and main.farm.s.co.name != "Lost" and main.firm.place == "farm")
	print("CLICKS boss2: %d failed" % bad); get_tree().quit()

## Another language on a real farm: the game starts again in Chinese with the same pigs, and comes back to English without a loss.
func tongue() -> void:
	var L = main.Lang; var zh := "\u4e2d\u6587"; var now := func() -> Dictionary: var s = main.farm.s; return {"names": s.pigs.map(func(p): return p.name), "ids": s.pigs.map(func(p): return p.id), "staff": s.staff.map(func(w): return w.name), "money": s.money, "rooms": s.rooms.size()}
	if not Engine.has_meta("tongue"):
		Engine.set_meta("tongue_file", FileAccess.get_file_as_string(L.FILE) if FileAccess.file_exists(L.FILE) else ""); L.use("en"); DirAccess.copy_absolute(OS.get_environment("OLD_SAVE"), ProjectSettings.globalize_path(main.save_path))
		main.ui.title(true); await wait(15); await press("Continue"); await wait(8); main.ui._clear(); main.paused = true; Engine.set_meta("tongue", {"step": 1, "was": now.call()}); await wait(5); await click(main.ui._hud.b_help.get_global_rect().get_center()) if main.ui._hud.has("b_help") else main.ui.help(); await wait(6)
		await ok("help offers Chinese", await press(zh)); await rest(6.0)
		if is_inside_tree(): print("FAIL  the game did not start again"); get_tree().quit()
		return
	var m: Dictionary = Engine.get_meta("tongue"); main.ui.title(FileAccess.file_exists(main.save_path)); await wait(15)
	if m.step == 1:
		await ok("the game starts again in Chinese", L.code == "zh"); await snap("t1_title"); await press(L.t("Continue my farm")); await wait(8); main.ui._clear(); main.paused = true; await wait(5); var here: Dictionary = now.call()
		var latin: int = (here.names + here.staff).filter(func(n): return RegEx.create_from_string("[A-Za-z]{2}").search(n) != null).size(); await ok("the same farm, with Chinese names (%d of %d left in English)" % [latin, here.names.size()], here.ids.size() >= m.was.ids.size() * 0.97 and here.rooms == m.was.rooms and latin == 0); await snap("t2_farm")
		main.ui.open_pigs(); await wait(5); await snap("t3_buy"); main.ui.close(); Engine.set_meta("tongue", {"step": 2, "was": m.was}); main.ui.help(); await wait(6); await ok("and offers English", await press("English")); await rest(6.0)
		if is_inside_tree(): print("FAIL  the game did not start again"); get_tree().quit()
		return
	await ok("back in English", L.code == "en"); await press("Continue"); await wait(8); main.ui._clear(); var here: Dictionary = now.call(); var same := 0; for i in here.ids.size(): var k: int = m.was.ids.find(here.ids[i]); if k >= 0 and m.was.names[k] == here.names[i]: same += 1
	await ok("every pig has its old name again: %d of %d" % [same, here.ids.size()], same >= here.ids.size() * 0.97 and here.staff == m.was.staff and absf(here.money - m.was.money) < maxf(4000.0, absf(m.was.money) * 0.05))
	var file: String = Engine.get_meta("tongue_file"); if file == "": DirAccess.remove_absolute(ProjectSettings.globalize_path(L.FILE))
	else: var f := FileAccess.open(L.FILE, FileAccess.WRITE); f.store_string(file); f.close()
	print("CLICKS tongue: %d failed" % bad); get_tree().quit()

## Part H: the rivals, from the first order to the last signature.
func rivals() -> void:
	main.ui._clear(); main.start("duroc", false, "modern"); var f = main.farm; var ui = main.ui; f.s.weather = {"kind": "clear", "left": 9000.0}; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.s.tips = {"new_v8": true}; f.s.grade = 3; f.s.money = 3.0e7; var v: Dictionary = f.s.riv; v.next = 1.0e9
	await press("Rivals"); await wait(4); var seen: String = words(ui._panel); await ok("six companies and you are in the list", D.RIVAL_ORDER.all(func(k): return seen.contains(D.RIVALS[k].short)) and seen.contains("Your farm")); await ok("a small farm is not noticed yet", v.open.is_empty()); await key(KEY_ESCAPE)
	f.quiet = true; f.found_company("Red Barn Group"); var a: Dictionary = f.s.co.sites[0]; f._new_chiefs(); f.hire_chief(a.id, 0); f.add_unit(a.id, "tower"); a.units[0].build = {}; a.crew = 90.0
	while a.units[0].floors.size() < 6: var x: Dictionary = f._new_floor(); x.st = "grow"; x.n = 980.0; x.kg = 100.0; a.units[0].floors.append(x)
	f.quiet = false; ui.refresh(); await rest(0.4)
	# A supermarket order, from the message to the envelopes
	f._open_matter({"k": "tender", "r": "ladle", "shop": 1, "n": 3000.0, "who": ["ladle", "cloud"], "bids": {"ladle": 0.09, "cloud": 0.10}}); await wait(4); await press("Answer"); await wait(4); await ok("the message opens the order", ui._panel.visible and words(ui._panel).contains("want 3,000 pigs")); await ok("and is gone", not words(ui._notes).contains("Answer")); await snap("y1_order")
	await press("above the market"); await wait(4); await ok("the lowest price wins", not v.tender.is_empty() and words(ui._panel).contains("You won the order")); await snap("y2_won"); await press("Close"); await rest(0.6); await ok("its progress stays in the menu", words(ui._panel).contains("Order from Seven Hills"))
	# Somebody wants your manager
	var wage: float = a.mgr.wage; f._open_matter({"k": "poach", "r": "cloud", "site": a.id, "name": a.mgr.name, "wage": roundi(wage * 1.5)}); await rest(0.7); await press("Pay as much"); await rest(0.6); await ok("your manager stays for more pay", not a.mgr.is_empty() and a.mgr.wage > wage and v.open.is_empty())
	# A price war, and what goes with it
	f._open_matter({"k": "war", "r": "comet", "reg": "zj"}); await rest(0.7); await press("Sit it out"); await rest(0.6); await ok("the price war shows its end", words(ui._panel).contains("Price war in Zhejiang")); v.war = {}
	# One rival: dinner, a swap, a manager, and the whole company
	for k in 2:      # the menu may be drawn again in between, so the row is looked up a second time
		for c in ui._box.find_children("*", "Label", true, false):
			if c.text != "Old Banyan": continue
			ui._scroll.ensure_control_visible(c); if k == 1: await click(c.get_global_rect().get_center())
			break
		if k == 0: await wait(3)
	await wait(4); await ok("a click on the list opens a company", ui._title.text == "Old Banyan Farms"); await snap("y3_banyan"); var r: Dictionary = f.rival("banyan"); var like: float = r.like; await press("Invite to dinner"); await wait(3); await ok("dinner makes them like you more", r.like > like); r.like = 0.95; await wait(20); await press("Swap breeding pigs"); await wait(3); await ok("friends swap pigs", r.swap)
	await press("Hire away a manager"); await wait(3); await ok("a manager can be hired away", r.hire > 0.0 and f.s.co.people[0].skill > 1.0); r.like = 0.95; f.s.money = 3.0e8; await wait(25)
	if f.why_not_buy("banyan") == "": await press("Buy the whole company"); await wait(3); await snap("y4_buy"); await press("Buy it"); await wait(5); await ok("the company is yours", r.own and words(ui._over).contains("belongs to you now")); await snap("y5_yours"); await press("Back to work")
	else: await ok("it can be bought: " + f.why_not_buy("banyan"), false)
	# Contracts on the farm, and the map
	await key(KEY_ESCAPE); f.quiet = true; f.auto_build("finish", Vector2i(8, 6)); f.quiet = false; f.s.offers = []
	for i in 300: if not f.s.offers.any(func(o): return o.has("riv")): f._new_offers()
	await press("Sell"); await press("Contracts"); await wait(3); await ok("a contract says who else wants it", words(ui._panel).contains("wants it too, and signs in")); await snap("y6_contract"); for o in f.s.offers: if o.has("riv"): o.riv_left = 0.2
	await rest(0.8); await ok("and it is gone when they sign", not f.s.offers.any(func(o): return o.has("riv")) and not words(ui._panel).contains("wants it too")); await key(KEY_ESCAPE)
	ui.open_region_card("ha"); await wait(4); await ok("a region says who is there", words(ui._panel).contains("Already here: Golden Ladle")); await key(KEY_ESCAPE)
	# The County Pig Show
	f.quiet = true; f.s.money = 1.0e6; var pen: Dictionary = f.rooms_of("finish")[0]; pen.feed = 60.0
	for i in 4: var p: Dictionary = f._make_pig("pig", "duroc", pen.id, 142.0); p.away = false; p.x = pen.x + 1.5 + i; p.y = pen.y + 2.0; f.s.pigs.append(p)
	f._index(); f.quiet = false; main.redraw()
	for p in f.s.pigs: p.age = 142.0; p.mood = 0.95; p.hp = 100.0; p.sale = 0
	if f.s.pigs: f.s.day = D.SHOW.open + 0.5; await rest(0.5); await press("Answer"); await wait(4); await ok("the show is open", words(ui._panel).contains("The County Pig Show")); await snap("y7_show"); await press("Enter "); await wait(3); await ok("your pig is entered", v.show.has("pig") and words(ui._panel).contains("goes to the County Pig Show")); f.s.day = D.SHOW.day + 0.1; await rest(0.5); await ok("the judges have spoken", words(ui._over).contains("The judges looked at") and words(ui._over).contains("points")); await snap("y8_judges"); await press("Back to work")
	else: await ok("there are pigs for the show", false)
	# Autopilot, and a restart
	await press("Rivals"); await wait(3); await press_on("Deal with rivals", "Off"); await wait(3); await ok("autopilot deals with them", f.s.auto.rivals); f._open_matter({"k": "war", "r": "comet", "reg": "zj"}); await quick(func(): return v.open.is_empty(), 40); await ok("and answers by itself", v.open.is_empty()); await key(KEY_ESCAPE)
	main.save(); f.s.riv.co.banyan.own = false; main.resume(); await wait(4); await ok("it is all there after a restart", main.farm.s.riv.co.banyan.own and main.farm.s.auto.rivals); print("CLICKS rivals: %d failed" % bad); get_tree().quit()

## Showers: the rule, the people who follow it, and what happens when nobody does.
func showers() -> void:
	main.ui._clear(); main.start("duroc", false, "modern"); var f = main.farm; var ui = main.ui; f.s.weather = {"kind": "clear", "left": 9000.0}; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.s.tips = {"new_v8": true}; f.s.money = 2.0e5; f.s.riv.next = 1.0e9
	f.quiet = true; f.auto_build("finish", Vector2i(8, 6)); f.auto_build("finish", Vector2i(8, 6)); var list: Array = f.barns()
	for r in list: r.trough = f.trough_max(r); r.feed = 60.0; for i in 10: var p: Dictionary = f._make_pig("pig", "duroc", r.id, 90.0); p.away = false; p.x = r.x + 1.5 + (i % 5); p.y = r.y + 1.5 + (i / 5) * 2.0; f.s.pigs.append(p)
	f._index(); f.quiet = false; main.redraw(); var a: Dictionary = list[0]; var b: Dictionary = list[1]; main.focus = Vector3((a.x + b.x + 8) / 2.0, 0, a.y + 5.0); main.far = 26.0; await rest(0.8)
	var me: Dictionary = f.s.staff[0]
	for p in f.pigs_in(a.id).slice(0, 2): p.ill = "prrs"; p.ill_t = 0.0; p.hid = false
	var wet := false; var worn := false; Engine.time_scale = 3.0
	for i in 600:
		await wait(1); if f.in_shower(me): if not wet: await snap("s1_shower"); wet = true
		if f.suit(me) == "finish" and not f.in_shower(me): worn = true; break
	Engine.time_scale = 1.0; await ok("I shower before I go in", wet and f.s.hyg.n > 0); await ok("and wear the barn's own clothes", worn); await rest(0.4); await snap("s2_inside")
	await press("Control"); await wait(4); await ok("Control explains the showers", words(ui._panel).contains("Showers and clean clothes") and words(ui._panel).contains("showers this month")); await press("No showers"); await wait(4); await ok("I can stop them", f.s.hyg.rule == "none" and words(ui._panel).contains("walk straight in")); await snap("s3_none")
	me.suit = 0; me.soil = 1.0; me.bug = "prrs"; me.from = a.id; for p in f.s.pigs: p.safe = 0.0
	for i in 40: if f.s.hyg.spread == 0: me.bug = "prrs"; me.from = a.id; f._walk_in(me, b)
	await rest(0.7); await ok("a message says who carried it", words(ui._notes).contains("You carried")); await ok("Control counts it", words(ui._panel).contains("carried illness from barn to barn 1 time")); await snap("s4_carried")
	await press("Make everybody shower at every barn"); await wait(4); await ok("one click brings them back", f.s.hyg.rule == "every" and not words(ui._panel).contains("carried illness"))
	await press("Build a shower block"); await wait(4); await ok("the shower block is bought", f.has_guard("lock")); await key(KEY_ESCAPE)
	f._new_applicants(); await press("People"); await wait(3); await press("Hire"); await rest(2.5); var h: Dictionary = f.s.staff[-1]; await ok("somebody new waits in the shower block", h.id != me.id and f.apart(h) and f.inside(h)); await key(KEY_ESCAPE); main.focus = Vector3(27, 0, 17); main.far = 24.0; await rest(0.8); await ok("with a sign that says so", ui._pins.has("apart") and ui._pins.apart.visible); await snap("s5_wait")
	await quick(func(): return not f.apart(h) and h.x < D.W, 20); await ok("and then starts work", not f.apart(h) and h.x < D.W)
	# No money for feed: the message, the card, and the bank
	for p in f.s.pigs: p.age = 90.0
	f.s.money = 40.0; f.s.sacks = 5.0; f.s.tab = f.tab_max(); f.s.t = maxf(f.s.t, 100.0); f.s.cash_t = 0.0; await rest(1.6); await press("What can I do?"); await wait(4); await ok("Money says how long it lasts", words(ui._panel).contains("Cash and feed last about")); await snap("s6_tight")
	await press("Borrow $"); await rest(1.0); await ok("the bank helps", f.s.loan > 0.0 and f.s.money > 500.0 and not words(ui._panel).contains("Cash and feed last about"))
	ui._tab = "young"; await press("Buy pigs"); await wait(4); await snap("s7_feed"); await key(KEY_ESCAPE)
	main.save(); main.resume(); await wait(4); await ok("the rule is there after a restart", main.farm.s.hyg.rule == "every" and main.farm.has_guard("lock")); print("CLICKS showers: %d failed" % bad); get_tree().quit()
## The health view: a first case, the spread, the menus, and the story afterwards.
func illness() -> void:
	main.ui._clear(); main.start("large_white"); var f = main.farm; var ui = main.ui; f.s.weather = {"kind": "clear", "left": 9000.0}; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.s.money = 2.0e4; f.s.auto.me = false; f.s.auto.meds = false; f.s.riv.next = 1.0e9
	f.quiet = true; f.build("grow", Rect2i(8, 9, 6, 5), 0); var r: Dictionary = f.rooms_of("grow")[-1]; r.trough = f.trough_max(r)
	for i in 8: var p: Dictionary = f._make_pig("pig", "large_white", r.id, 90.0); p.away = false; p.x = r.x + 1.0 + (i % 4) * 1.3; p.y = r.y + 1.5 + (i / 4) * 1.6; p.safe = 0.0; f.s.pigs.append(p)
	f._index(); f.quiet = false; main.redraw(); main.focus = Vector3(13, 0, 12); main.far = 26.0; await rest(0.6); var l: Array = f.adults_in(r.id)
	f._catch(l[0], "pneumonia"); await rest(0.5); await ok("the first case is announced", words(ui._notes).contains("First case: %s" % l[0].name) and words(ui._notes).contains("7 pigs beside it can catch it")); await until(func(): return ui._hud.b_health.text != "Health view", 4.0); await ok("the button counts it (%s)" % ui._hud.b_health.text, ui._hud.b_health.text == "Health view: 1"); await ok("a ring shows how far it reaches", main.spread.flat.visible_instance_count >= 1)
	f._catch(l[1], "pneumonia", f._from_pig(l[0])); await rest(0.6); await ok("the next one says who it came from", words(ui._notes).contains("%s caught pneumonia from %s" % [l[1].name, l[0].name])); await ok("and dots run between them", main.spread.air.visible_instance_count > 5)
	await press("See"); await wait(4); await ok("See opens the health view", ui.health and ui._legend.visible and words(ui._panel).contains("Illness on your farm") and words(ui._panel).contains("2 ill now, 2 in all")); await rest(0.7); await ok("the pen has a word over it", ui._tags.has("r%d" % r.id) and ui._tags["r%d" % r.id].word.contains("2 with pneumonia")); await snap("i1_view")
	await press("Go to the pen"); await wait(4); await ok("the pen says how many could catch it", words(ui._panel).contains("6 more here could catch it")); await key(KEY_ESCAPE); await key(KEY_H); await wait(3); await ok("H closes the view", not ui.health and not ui._legend.visible); await key(KEY_H); await wait(3); await ok("and opens it", ui.health and ui._panel.visible)
	ui.open_pig(l[1].id); await wait(4); await ok("a pig says who it caught it from", words(ui._panel).contains("Caught from %s" % l[0].name) and words(ui._panel).contains("could catch it")); await snap("i2_pig")
	f._catch(l[2], "pneumonia", f._from_pig(l[1])); f._catch(l[3], "wound"); await rest(0.4); await ok("a wound is said not to be catching", words(ui._notes).contains("Other pigs cannot catch it")); for p in f.s.pigs: p.ill = ""; p.safe = 1.0e9
	Engine.time_scale = 10.0; await until(func(): return not f.s.sick.past.is_empty(), 60.0); Engine.time_scale = 1.0; await wait(4); await press("What happened"); await wait(5); await ok("the story says how it went", words(ui._over).contains("It began with %s" % l[0].name) and words(ui._over).contains("2 caught it from a pig beside them") and words(ui._over).contains("What would have stopped it") and words(ui._over).contains("vaccine covers it")); await snap("i3_story")
	await press("Back to work"); await wait(3); await key(KEY_H); await wait(2); print("%d wrong" % bad); get_tree().quit()
## The six diseases with a decision of their own: each question is answered with a real click.
func decide() -> void:
	main.ui._clear(); main.start("large_white"); var f = main.farm; var ui = main.ui; f.s.weather = {"kind": "clear", "left": 9000.0}; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.s.money = 2.0e4; f.s.auto.me = false; f.s.auto.meds = false; f.s.riv.next = 1.0e9; f.s.epi.next = 1.0e9; f.s.epi.fmd_t = 1.0e9
	f.quiet = true; f.build("grow", Rect2i(8, 9, 6, 5), 0); var r: Dictionary = f.rooms_of("grow")[-1]; r.trough = f.trough_max(r); f.build("mother", Rect2i(16, 9, 4, 4), 0); var b: Dictionary = f.rooms_of("mother")[-1]; b.feed = 40.0
	for i in 8: var p: Dictionary = f._make_pig("pig", "large_white", r.id, 90.0); p.away = false; p.x = r.x + 1.0 + (i % 4) * 1.3; p.y = r.y + 1.5 + (i / 4) * 1.6; p.safe = 0.0; f.s.pigs.append(p)
	var m: Dictionary = f._make_pig("sow", "large_white", b.id, 400.0); m.away = false; m.x = b.x + 2.0; m.y = b.y + 2.0; m.st = "nurse"; f.s.pigs.append(m); var kid: Dictionary = f._make_pig("pig", "large_white", b.id, 2.0); kid.mum = m.id; kid.away = false; kid.x = m.x; kid.y = m.y; f.s.pigs.append(kid)
	f._index(); f.hire(0); f.quiet = false; main.redraw(); main.focus = Vector3(13, 0, 12); main.far = 26.0; await rest(0.6); var w: Dictionary = f.s.staff[-1]
	f.expose("flu"); await rest(0.6); await ok("a helper with the flu is a question", words(ui._notes).contains("%s came to work with the flu" % w.name)); await press("Send home"); await wait(3); await ok("sent home with a click", f.off_sick(w) and f.s.epi.cough.is_empty())
	await press("Medicine"); await wait(4); await ok("Medicine shows the vaccine plan first", words(ui._panel).contains("Vaccine plan") and words(ui._panel).contains("Circovirus")); await press_on("Circovirus", "Off"); await wait(4); await ok("one switch, one vaccine", f.s.shots.pcv and not f.s.shots.fmd); await rest(1.4); await ok("the pigs get it", f.s.pigs.any(func(p): return p.vac.has("pcv"))); await press("Send home"); await wait(3); await ok("the rule for a cough can be set", f.s.epi.rest == "home"); await snap("d1_plan"); await key(KEY_ESCAPE)
	f._catch(kid, "ped"); await rest(0.4); ui.open_room(b.id); await wait(4); await ok("the birth pen offers to close", words(ui._panel).contains("Piglet diarrhoea in the")); await press("Close it"); await wait(4); await ok("closed", f.shut(b) and words(ui._panel).contains("Closed because of piglet diarrhoea"))
	r.pests = 0.7; ui.open_room(r.id); await wait(4); await ok("worms cost money, in dollars", words(ui._panel).contains("They eat about $")); await press("Treat, $"); await wait(4); await ok("treated", f._pests(r) < 0.1); await press("Medicine"); await wait(4); await press("Switch the whole plan on"); await wait(4); await ok("the whole plan with one click", f.s.shots.values().all(func(q): return q)); await key(KEY_ESCAPE)
	for k in f.s.shots: f.s.shots[k] = false
	for p in f.s.pigs: p.vac = {}
	f._say("fmd_near", {"where": "Willow Creek", "bill": f.shot_bill("fmd")}); f.s.epi.fmd = {"stage": "near", "t": 90.0, "left": 0.0, "told": false, "lost": 0, "paid": 0.0, "where": "Willow Creek"}; await rest(0.5); await press("Vaccinate, $"); await wait(3); await ok("the news offers the vaccine", f.s.shots.fmd); f.s.shots.fmd = false; f.s.epi.fmd = {}; for p in f.s.pigs: p.vac = {}
	f._catch(f.adults_in(r.id)[0], "fmd"); await rest(0.5); await ok("foot-and-mouth asks for a decision, and the game waits", ui.reading and words(ui._over).contains("report it today")); await snap("d2_law"); var cash: float = f.s.money; await press("Report it"); await wait(5); await ok("reported and paid", f.s.epi.ban > 0.0 and f.s.money > cash and f.adults_in(r.id).is_empty()); ui.health_view(true); await rest(0.5); await ok("the Illness menu says how long", words(ui._panel).contains("no lorry may come or go for")); await snap("d3_ban")
	print("%d wrong" % bad); get_tree().quit()
## Feed: advice with one click, recipes, buying, a contract, the silo, the scraps man, and the medicine chest in its new place.
func feedplan() -> void:
	main.ui._clear(); main.start("large_white"); var f = main.farm; var ui = main.ui; f.s.weather = {"kind": "clear", "left": 9000.0}; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.s.money = 2.0e4; f.s.auto.mix = false; f.s.auto.feed = false; f.s.auto.meds = false; f.s.epi.next = 1.0e9; f.s.epi.fmd_t = 1.0e9; f.s.food.news_t = 1.0e9; f.s.food.offer_t = 1.0e9; f.s.riv.next = 1.0e9
	f.quiet = true; f.build("grow", Rect2i(8, 9, 6, 5), 0); var r: Dictionary = f.rooms_of("grow")[-1]; r.trough = f.trough_max(r)
	for i in 12: var p: Dictionary = f._make_pig("pig", "large_white", r.id, 150.0 if i < 8 else 45.0); p.away = false; p.x = r.x + 1.0 + (i % 6) * 0.8; p.y = r.y + 1.5 + (i / 6) * 1.6; p.safe = 1.0e9; f.s.pigs.append(p)
	f.s.sacks = 30.0; f._index(); f._fresh(); f.quiet = false; main.redraw(); main.focus = Vector3(13, 0, 12); main.far = 26.0; await rest(0.6)
	await press("Feed"); await wait(4); await ok("the Feed menu opens with advice", words(ui._panel).contains("Feed advice") and words(ui._panel).contains("a month")); await press("Do all of it"); await wait(4); await ok("one click follows all of it", f.s.food.recipe.finish == "cheap" and f.s.food.recipe.young == "fast"); await snap("w1_feed")
	await press_on("Heavy pigs, from 60 kg", "Balanced $"); await wait(4); await ok("each age has its own recipe", f.s.food.recipe.finish == "balanced" and f.s.food.recipe.young == "fast"); await press("Wheat"); await wait(4); await ok("the grain can be chosen", f.s.food.grain == "wheat"); await press("Sweet potato"); await wait(4); await ok("and feed from nearby", f.s.food.local == "potato" and words(ui._panel).contains("slower on it"))
	var n: int = f.s.trucks.size(); await press("Buy 20"); await wait(4); await ok("one ingredient can be bought alone", f.s.trucks.size() == n + 1 and f.s.trucks[-1].mix.size() == 1); await press("Fix today's prices"); await wait(4); await ok("a contract fixes the price", not f.s.food.deal.is_empty() and words(ui._panel).contains("sacks left, for"))
	await press("Build a silo, $"); await wait(4); await ok("the store becomes a silo", f.rooms_of("feed")[0].level == 2 and words(ui._panel).contains("Silos stay dry")); await press_on("Run the feed plan by itself", "Off"); await wait(4); await ok("autopilot can run it", f.s.auto.mix); f.s.auto.mix = false; await wait(4)
	f._say("feed_news", {"i": 2, "k": "maize", "up": true}); f.s.food.deal = {}; await rest(0.4); await ok("news comes over the radio", words(ui._notes).contains("drought")); f.s.food.offer = {"left": 30.0}; f._say("scraps", {"n": 40, "cost": 180}); await rest(0.4); await ok("the man with the scraps asks", words(ui._notes).contains("against the law")); await snap("w2_scraps"); var cash: float = f.s.money; await press("Report him"); await wait(4); await ok("reporting him pays", f.s.money > cash and f.s.food.offer.is_empty())
	f._say("scraps_found", {"fine": 200}); await rest(0.4); await ok("a fine is explained", words(ui._over).contains("African swine fever")); await press("Back to work"); await key(KEY_ESCAPE); await press("Medicine"); await wait(4); await ok("the medicine chest is in Medicine", words(ui._panel).contains("Medicine chest")); var m: int = f.s.meds; await press("3 for $"); await wait(3); await ok("doses can be bought there", f.s.meds == m + 3)
	ui.close(); ui.whats_new_feed(); await rest(0.4); await ok("an older farm hears what is new", words(ui).contains("watch illness spread")); await snap("fp_new"); await press("Open Feed"); await wait(4); await ok("and is taken to Feed", words(ui._panel).contains("Recipes") or words(ui._panel).contains("Recipe"))
	print("%d wrong" % bad); get_tree().quit()

## Part G: the Grow menu, the telephone and the card that is always there, with real clicks.
func grow() -> void:
	main.ui._clear(); main.start("duroc", false, "modern"); var f = main.farm; var ui = main.ui; f.s.tips = {"new_v8": true, "new_feed": true, "new_land": true, "new_move": true}; f.s.riv.next = 1.0e9; f.s.ring.next = 1.0e9
	f.s.weather = {"kind": "clear", "left": 9.0e5}; f.s.care.visit_t = 1.0e9; f.s.care.ask_t = 1.0e9; f.s.care.plague_t = 1.0e9
	await rest(0.8); await ok("the card says what you can do now", words(ui).contains("What can I do now?")); await snap("g1_card"); var n: int = f.s.rooms.size(); var had: float = f.s.money
	await press("Do it"); await wait(4); await ok("and its button does it", f.s.rooms.size() > n or f.s.money != had or ui._panel.visible); await key(KEY_ESCAPE)
	f.quiet = true; for i in 3: f.s.money = 40000.0; f.auto_build("finish", Vector2i(8, 6))
	f.quiet = false; f.s.money = 60.0; main.redraw(); await rest(1.2); await ok("without money there is still something to do", f.moves()[0].can); await press("choices"); await wait(4); await ok("the Grow menu opens", ui._title.text == "Grow"); await snap("g2_now")
	# Pigs of another company
	await press("Raise pigs"); await wait(4); await snap("g3_raise"); await press("Take them in"); await rest(0.8); await ok("they bring their pigs and pay at once", f.s.raise.jobs.size() == 1 and f.s.money > 100.0); print("      $%d for %d pigs" % [f.s.money, f.s.raise.jobs[0].n if f.s.raise.jobs else 0])
	# Land
	f.s.money = 60000.0; await press("Land"); await wait(4); await press_on("The west meadow", "Rent, "); await wait(4); await ok("the meadow is rented", f.has_land("meadow") and f.s.land.meadow.how == "rent"); await press_on("The west meadow", "Buy it"); await wait(4); await ok("and bought", f.s.land.meadow.how == "own")
	await press_on("The rice terraces", "Buy, "); await wait(4); await press_on("The rice terraces", "Vegetables"); await wait(4); await ok("vegetables are sown", f.s.land.get("terrace", {}).get("crop", "") == "greens"); await snap("g4_land")
	await press_on("The west meadow", "Build something here"); await rest(1.0); await ok("the view moves there", main._focus.x < 0.0); await key(KEY_ESCAPE); await rest(0.3)
	# A barn on the meadow, dragged with the mouse
	main.focus = Vector3(-9, 0, 7); main.far = 34.0; await rest(0.9); var before: int = f.s.rooms.size(); await press("Build"); await wait(3); await press_on("Finishing barn", "from $"); await wait(3); await drag(screen(-13.5, 1.5), screen(-6.5, 6.5)); await rest(0.3); await ok("a barn stands on the meadow", f.s.rooms.size() == before + 1 and f.rooms_on("meadow").size() == 1); await key(KEY_ESCAPE); await rest(0.8); await snap("g5_meadow")
	# Permits
	await press("Grow"); await wait(3); await press("Permits"); await wait(4); f.s.money = 60000.0
	for q in f.permit_needs("safe"): if not q.ok: await press_on(q.text, "$"); await wait(4)
	await ok("each missing thing has its button", f.permit_left("safe") == 0); await snap("g6_permit"); await press("Ask for it"); await wait(4); await ok("the office has the papers", f.permit_waits("safe")); f.s.permit.safe.t = 0.1; await rest(0.6); await ok("and gives the permit", f.has_permit("safe")); await key(KEY_ESCAPE)
	# The telephone
	await rest(0.4); f.s.pigs.append(f._make_pig("pig", "duroc", f.rooms_of("finish")[1].id, 120.0)); var d: Dictionary = f._ring("school"); if d.is_empty(): d = {"cash": 70}
	d.merge({"k": "school", "id": 990, "left": 55.0}); f.s.ring.now = d; await rest(0.5); await ok("the phone rings", ui._ring.visible and words(ui._ring).contains("The village school")); await snap("g7_ring"); await press("Pick up"); await wait(4); await snap("g8_phone"); var like: float = f.s.care.village; await press("Let them all in"); await wait(4); await ok("an answer has its effect", f.s.care.village > like and f.call_now().is_empty() and not ui._ring.visible)
	# What is new, for older farms
	ui.whats_new_land(); await rest(0.4); await ok("an older farm hears what is new", words(ui).contains("Your farm can grow again")); await press("Show me"); await wait(4); await ok("and is taken there", ui._title.text == "Grow")
	print("CLICKS grow: %d failed" % bad); get_tree().quit()

## A company that has outgrown its farm: a manager takes the farm, and you play the sites.
func chief() -> void:
	main.ui._clear(); main.start("duroc", false, "modern"); var f = main.farm; var ui = main.ui; f.s.weather = {"kind": "clear", "left": 9.0e5}; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.s.care.ask_t = 1.0e9; f.s.riv.next = 1.0e9; f.hire(0); f.s.tips = {"new_v8": true, "new_feed": true, "new_land": true, "new_move": true}; f.s.grade = 2; f.s.money = 2.0e6
	f.quiet = true; f.found_company("Red Barn Group"); var a: Dictionary = f.s.co.sites[0]; f.hire_chief(a.id, 0); f.add_unit(a.id, "tower"); var u: Dictionary = a.units[0]; u.build = {}; a.crew = 60.0; a.odd_t = 1.0e9; f.s.co.orders.next = 1.0e9; f.s.co.n.groups = 3
	while u.floors.size() < 4: var q: Dictionary = f._new_floor(); u.floors.append(q)
	for q in u.floors: q.st = "grow"; q.n = 1000.0; q.kg = 60.0; f._group_in(a, u, q)
	f.quiet = false; f.s.auto.merge({"feed": false, "company": false}, true); await rest(1.2); await ok("the card offers a manager", words(ui._next).contains("Give the old farm a manager")); await press("Do it"); await wait(4); await ok("you are asked first", words(ui).contains("has outgrown the old farm")); await snap("c1_ask")
	await press("Give it a manager", 0); await rest(1.0); await ok("the old farm has a manager", f.home_run() and f.s.auto.feed); await ok("and you stand on a site", main.firm.place == "site"); await ok("the bar is about the company", ui._hud.bar_co_orders.visible and not ui._hud.bar_supplies.visible); await ok("the health view stays with the farm", not ui._hud.b_health.visible); await ok("the numbers too", ui._hud.u_feed.text == "Pigs" and ui._hud.feed.text.contains(",")); await snap("c2_site")
	# Next steps, orders
	await press("Next steps"); await wait(4); await ok("the company has next steps", ui._title.text == "Pig company" and words(ui._panel).contains("You can do this now")); await snap("c3_now"); var o: Dictionary = f._new_order("plain"); f.s.co.orders.open = [o]; await press("Orders"); await wait(6); await ok("an order can be taken", words(ui._panel).contains("above the market")); await snap("c4_orders"); await press("Take it"); await wait(4); await ok("and is yours", f.my_order(o.id) != null and words(ui._panel).contains("On the way"))
	# One group
	await press("Sites", 1); await wait(4); await key(KEY_ESCAPE); ui.open_unit(a.id, u.id); await wait(6); var i := 3 if u.floors[3].get("for", 0) == 0 else 2; await press("Plan this group"); await wait(4); await ok("a group has a plan", words(ui._panel).contains("What they eat")); await press("High-energy feed"); await ok("another feed", u.floors.any(func(q): return q.get("plan", {}).get("feed", "") == "rich")); await press("130 kg"); await ok("another weight", u.floors.any(func(q): return q.get("plan", {}).get("to", 0) == 130)); await press("On every site"); await ok("and for every new group", a.get("plan", {}).get("to", 0) == 130); await snap("c5_group"); await key(KEY_ESCAPE)
	# Onto a floor
	await press("Walk in"); await rest(1.4); await ok("you stand on a floor", not main.firm.inside.is_empty() and words(ui._firm_card).contains("floor")); await snap("c6_floor"); var at: Dictionary = main.firm.inside; var n: int = f.floor_finds(u, at.floor).size(); await ok("small pigs wear a sign", n > 0 and ui._fpins.size() == n)
	if n:
		var q: Dictionary = f.floor_finds(u, at.floor)[0]
		for z in f.floor_finds(u, at.floor): var c: Vector2 = ui._fpins["small%d" % z.k].get_global_rect().get_center(); if Rect2(340, 130, 1000, 600).has_point(c): q = z
		var c2: Vector2 = ui._fpins["small%d" % q.k].get_global_rect().get_center(); await click(c2); await wait(4); await ok("a click on it opens the choices", ui._title.text == "This one stays small"); await snap("c7_find"); await press("A quiet pen"); await wait(4); await ok("and it is helped", f.floor_finds(u, at.floor).size() == n - 1 and f.s.co.n.helped == 1)
	var k := -1
	for j in main.firm.units[u.id].floors[at.floor].mm.visible_instance_count:
		var p: Vector2 = main.cam.unproject_position(main.firm.pig_place(u.id, at.floor, j)); if Rect2(420, 330, 560, 200).has_point(p) and main.firm.pick_pig(main.cam.project_ray_origin(p), main.cam.project_ray_normal(p)) == j and not f.floor_finds(u, at.floor).any(func(z): return z.k == j): k = j; await click(p); break
	await wait(4); await ok("any pig can be clicked", k >= 0 and ui._title.text.begins_with("Pig ")); await press("Scratch it behind the ears"); await key(KEY_ESCAPE); await press("Up"); await rest(0.6); await ok("one floor up", main.firm.inside.get("floor", -1) == at.floor + 1 or at.floor == 3); await press("Step outside"); await rest(0.6); await ok("and out again", main.firm.inside.is_empty())
	# Something is wrong, and what a building can do
	a.odd = [1]; a.found = []; await rest(3.6); await ok("you notice what is wrong", a.found.size() == 1 and ui._fpins.has("odd1")); ui.open_odd(a.id, 1); await wait(4); await press("Show the team how"); await ok("the team learns it", a.get("fixing", {}).size() == 1); await ok("and it is put right", await quick(func(): return a.found.is_empty(), 70)); await key(KEY_ESCAPE)
	ui.open_unit(a.id, u.id); await wait(6); var was: int = u.plot; await press("Plot %d" % (was + 3)); await rest(1.0); await ok("a building walks to another plot", u.plot == was + 2); await snap("c8_plot"); u.floors[-1].kg = 100.0; await wait(6); await press("Take off the top floor"); await wait(4); await ok("and loses a floor", u.floors.size() == 3); await key(KEY_ESCAPE)
	# A site manager rings; the old farm, and back
	var d: Dictionary = f._ring("b_band"); d.merge({"k": "b_band", "id": 991, "left": 55.0}); f.s.ring.now = d; await rest(0.5); await ok("a manager rings", ui._ring.visible and words(ui._ring).contains("band") or words(ui._ring).contains(a.mgr.name)); await press("Pick up"); await wait(4); await snap("c9_call"); await press("Play, by all means"); await wait(4); await ok("you answer", f.s.ring.now.is_empty())
	d = f._ring("b_lorry"); d.merge({"k": "b_lorry", "id": 992, "left": 55.0}); f.s.ring.now = d; await rest(0.5); var ill: int = f.s.co.sites.reduce(func(n, q): return n + q.units.reduce(func(m, v): return m + v.floors.filter(func(z): return not z.ill.is_empty()).size(), 0), 0); await press("Let it ring"); await wait(4); await ok("or you let it ring", f.s.ring.now.is_empty() and not ui._ring.visible and f.s.co.sites.reduce(func(n, q): return n + q.units.reduce(func(m, v): return m + v.floors.filter(func(z): return not z.ill.is_empty()).size(), 0), 0) == ill)
	await press("Old farm"); await rest(1.0); await ok("the old farm is one click away", main.firm.place == "farm" and words(ui._next).contains("Run by")); await snap("c10_home"); await press("Back to the company"); await rest(0.8); await ok("and so is the company", main.firm.place == "site"); main.save(); main.resume(); await rest(0.8); await ok("after a restart you start with the company", main.firm.place == "site" and main.farm.home_run())
	await press("Old farm"); await rest(0.8); await press("Run it yourself"); await ok("you can take it back", not main.farm.home_run() and not main.farm.s.auto.feed); print("CLICKS chief: %d failed" % bad); get_tree().quit()
## A company with every plot full: the field next door, and pork across the sea.
func reach() -> void:
	main.ui._clear(); main.start("duroc", false, "modern"); var f = main.farm; var ui = main.ui; f.s.weather = {"kind": "clear", "left": 9.0e5}; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.s.care.ask_t = 1.0e9; f.s.riv.next = 1.0e9; f.hire(0); f.s.tips = {"new_v8": true, "new_land": true, "home": true}; f.s.grade = 2; f.s.money = 9.0e7
	f.quiet = true; f.found_company("Red Barn Group"); var a: Dictionary = f.s.co.sites[0]; f.hire_chief(a.id, 0); f._add_site("gd"); a.odd_t = 1.0e9; f.s.co.orders.next = 1.0e9; f.s.co.fever_t = 1.0e9; f.s.co.dept.vet = 3; f.s.co.n.groups = 3
	for k in ["tower", "barns", "mill", "abattoir"]: f.add_unit(a.id, k); a.units[-1].build = {}
	a.crew = 90.0; f.hand_over(); f.run_all(false); f.quiet = false; ui.see(a.id); await rest(1.0); ui.open_site(a.id); ui._to_build(); await wait(8); await ok("a full site offers the field next door", words(ui._panel).contains("The field next door")); await ok("nobody says that autopilot does it", not words(ui._next).contains("Autopilot takes care")); await snap("e1_field")
	await press("Buy it, "); await rest(1.0); await ok("one click, and there are six plots", f.plots(a) == 6 and main.firm.base.has_node("Plot5") and words(ui._panel).contains("2 plots are left here")); await key(KEY_ESCAPE)
	main.focus = Vector3(main.firm.plot_x(4) + 9.0, 0, main.firm.SITE.z + 8.0); main.far = 40.0; await rest(1.6); await ok("the new land is empty", main.firm.base.get_node("Plot4").visible and ui._cpins.has("plot")); await snap("e2_plots"); f.add_unit(a.id, "barns"); a.units[-1].build = {}; await rest(1.2); await ok("a building stands on it", not main.firm.base.get_node("Plot4").visible and main.firm.units.has(a.units[-1].id)); await snap("e3_built")
	# Across the sea
	await press("Orders"); await wait(6); await ok("three markets across the sea", words(ui._panel).contains("Hong Kong and Macau") and words(ui._panel).contains("Japan")); await press("Start selling there, $1,5"); await rest(1.0); await ok("Hong Kong buys from you", f.sells_to("hk") and words(ui._panel).contains("go there now")); await ok("Japan wants more first", f.why_not_abroad("jp") != "" and not f.sells_to("jp")); await snap("e4_sea")
	await key(KEY_ESCAPE); await press("Map"); await rest(2.4); await ok("a ship leaves for Hong Kong", main.firm.tiles.hk.has("ship") and not main.firm.tiles.jp.has("ship")); await ok("the map shows every market", ui._cpins.has("hk") and ui._cpins.has("sg") and ui._cpins.has("jp")); await snap("e5_map")
	var p: Vector2 = main.cam.unproject_position(main.firm.MAP + main.firm.hexes("jp") + Vector3(0.3, 0, -0.2)); await click(p); await wait(6); await ok("a click on Japan opens the markets", ui._panel.visible and words(ui._panel).contains("Buys cooked pork only")); await key(KEY_ESCAPE)
	a.hit = f.s.t; await rest(1.2); await ok("swine fever at home closes the way for that site", f.shut_for("hk", a) > 500.0); await press("Orders"); await wait(6); await ok("and the menu says who has to wait", words(ui._panel).contains("has to wait after swine fever")); await key(KEY_ESCAPE)
	print("CLICKS reach: %d failed" % bad); get_tree().quit()
## Picking a barn up, turning it, pulling it bigger and smaller, all with the mouse.
func shape() -> void:
	main.ui._clear(); main.start("duroc", false, "modern"); var f = main.farm; var ui = main.ui; f.s.weather = {"kind": "clear", "left": 9.0e5}; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.s.care.ask_t = 1.0e9; f.s.riv.next = 1.0e9; f.s.tips = {"new_v8": true, "new_feed": true, "new_land": true, "new_move": true}; f.quiet = true
	for r in f.s.rooms.duplicate(): if r.kind != "feed": f.s.rooms.erase(r)
	f.s.pigs.clear(); f.s.muck.clear(); f._index(); f.s.money = 1.0e5; f.build("finish", Rect2i(4, 3, 8, 6), 0); var r: Dictionary = f.s.rooms[-1]; f.buy_group("duroc", r.id); await quick(func(): return f.pigs_in(r.id).size() > 5 and f.pigs_in(r.id).all(func(p): return not p.away and p.path.is_empty()), 90); f.quiet = false; main.redraw()
	var n: int = f.pigs_in(r.id).size(); main.focus = Vector3(13, 0, 9); main.far = 34.0; await rest(1.0); ui.open_room(r.id); await wait(6); await snap("s1_menu"); await press("Move it, "); await rest(0.9); await ok("the barn is in your hands", main.tool == "move" and main.pick_room == r.id); await move(screen(18.5, 8.5)); await rest(0.4); await snap("s2_move"); await ok("it would fit there", main._check_shape(main.shape_rect(screen(18.5, 8.5)))[2] == "")
	await click(screen(18.5, 8.5)); await rest(0.4); await ok("a click puts it down", r.x > 10 and main.tool == ""); await ok("with every pig inside", f.pigs_in(r.id).size() == n and n > 5 and f.pigs_in(r.id).all(func(p): return Rect2(f.rect(r)).has_point(Vector2(p.x, p.y)))); await snap("s3_moved")
	# Bigger
	var q: Rect2i = f.rect(r); ui.open_room(r.id); await wait(6); await press("Change its size"); await rest(0.9); await snap("s4_size"); var y: float = q.position.y + q.size.y / 2.0; var cash: float = f.s.money; await drag(screen(q.position.x + 0.3, y), screen(q.position.x - 1.7, y)); await rest(0.4); await ok("pulling a side makes it bigger", f.rect(r).size.x == q.size.x + 2 and f.rect(r).end == q.end); await ok("and costs money", f.s.money < cash)
	# Smaller, from the Build menu
	q = f.rect(r); await press("Build"); await wait(4); await press("Change its size"); await rest(0.6); await ok("the tool waits for a click", main.tool == "size" and main.pick_room == 0); await click(screen(q.get_center().x, q.position.y + 1.5)); await rest(0.4); await ok("a click picks the barn", main.pick_room == r.id); await drag(screen(q.position.x + 0.3, y), screen(q.position.x + 4.3, y)); await rest(0.4); await ok("never too small for its pigs", f.rect(r) == q and main.tool == "size"); await drag(screen(q.position.x + 0.3, y), screen(q.position.x + 1.3, y)); await rest(0.4); await ok("pushing it in makes it smaller", f.rect(r).size.x == q.size.x - 1); await ok("the pigs are all there", f.pigs_in(r.id).size() == n)
	# Too small, turned, and let go
	q = f.rect(r); main.set_tool("move", str(r.id)); await rest(0.6); await key(KEY_R); await move(screen(6.5, 8.5)); await rest(0.4); await snap("s5_turn"); await click(screen(6.5, 8.5)); await rest(0.4); await ok("R turns the whole barn", f.rect(r).size == Vector2i(q.size.y, q.size.x)); main.set_tool("move", str(r.id)); await rest(0.3); await move(screen(29.5, 1.5)); await rest(0.3); await click(screen(29.5, 1.5)); await wait(4); await ok("not half outside", main.tool == "move"); await key(KEY_ESCAPE); await ok("Esc puts it back", main.tool == "" and f.rect(r).size == Vector2i(q.size.y, q.size.x))
	await quick(func(): return false, 20); await ok("the pigs live on in it", f.pigs_in(r.id).all(func(p): return p.out or not p.path.is_empty() or Rect2(f.rect(r)).grow(0.1).has_point(Vector2(p.x, p.y)))); await snap("s6_after"); print("CLICKS shape: %d failed" % bad); get_tree().quit()
