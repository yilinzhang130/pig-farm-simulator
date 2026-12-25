extends Node
## Opens the real game, sets up scenes, saves pictures and quits. For checking how it looks.
## Run: Godot --path . --resolution 1440x860 -- --play=res://tests/shots.gd --out=<folder> --set=<seasons|events|barns|menus>
const D = preload("res://scripts/data.gd")
const Scenery = preload("res://scripts/scenery.gd")
var main
var out := "/tmp"
var pick := "seasons"
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		if a.begins_with("--set="): pick = a.trim_prefix("--set=")
	main.save_path = "user://playtest_shots_%s.save" % pick; call_deferred(pick)
## Texts that were shown without a translation
func _exit_tree() -> void:
	var l = main.Lang; if l.code != "en": for k in l.missing: if RegEx.create_from_string("[A-Za-z]{2}").search(k): print("NO CHINESE: ", k.c_escape())
## In another language: every text on the screen that still holds an English word
var seen_latin := {}
func _latin(node: Node, n: String) -> void:
	if main.Lang.code == "en": return
	for c in node.get_children():
		var w: String = c.text if c is Label or c is Button or c is LineEdit else ""
		if w and not seen_latin.has(w) and RegEx.create_from_string("[A-Za-z]{3,}").search(w.replace("pFSH", "").replace("English", "").replace("PRRS", "").replace("GnRH", "")): seen_latin[w] = true; print("ENGLISH LEFT in %s: %s" % [n, w.c_escape()])
		_latin(c, n)
func rest(secs: float) -> void: await get_tree().create_timer(secs).timeout
func when(day: float, kind: String) -> void: var f = main.farm; f.s.day = day; f.s.weather = {"kind": kind, "left": 20.0}; f.s.temp = f.climate(f.yday()) + D.WEATHER[kind].temp; Scenery.live(f, 40.0, main._focus)
func look(x: float, z: float, far: float) -> void: main.focus = Vector3(x, 0, z); main.far = far; main._focus = main.focus; main._far = far
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw; _latin(main.ui, n)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
func busy() -> void:
	main.ui._clear(); main.start("meishan"); main.farm.s.auto.climate = false; var f = main.farm; f.s.money = 60000.0
	f.build("grow", Rect2i(6, 11, 6, 5), 0); f.build("grow", Rect2i(24, 12, 5, 5), 0); f.build("mother", Rect2i(13, 12, 3, 4), 0); f.build("mother", Rect2i(17, 12, 3, 4), 0); f.build("boar", Rect2i(21, 5, 4, 3), 0); f.build("vet", Rect2i(6, 5, 4, 3), 0); f.build("staff", Rect2i(1, 9, 4, 3), 3)
	var g: Array = f.rooms_of("grow"); var m: Array = f.rooms_of("mother")
	f.buy_pigs("meishan", true, 5, g[0].id); f.buy_pigs("jinhua", true, 5, g[0].id); f.buy_pigs("large_white", false, 6, g[0].id); f.buy_pigs("duroc", true, 6, g[1].id); f.buy_pigs("landrace", true, 5, g[1].id); f.buy_adult("sow", "meishan", m[0].id); f.buy_adult("sow", "large_white", m[1].id); f.buy_adult("boar", "min", f.rooms_of("boar")[0].id)
	f.hire(0); f.hire(0); f.s.sacks = 90.0
	for i in [["fan", g[0].id], ["stove", g[0].id], ["latch", g[0].id], ["lamp", m[0].id], ["straw", m[0].id], ["lamp", m[1].id], ["fan", m[1].id], ["ball", g[1].id]]: f.fit(i[0], i[1])
	for r in g + m: r.trough = f.trough_max(r)
	main.ui.set_process(false); f.quiet = true; f.tick(150.0); f.quiet = false; main.ui.set_process(true); main.redraw()
	for r in f.s.rooms: r.trough = f.trough_max(r)
	f.s.step = 12; f.s.order = {"id": "dragon", "want": 12, "got": 4, "bonus": 336, "due": 108.0}
func seasons() -> void:
	busy(); look(14, 8, 46.0)
	for q in [["b1_spring", 30.0, "clear"], ["b2_summer", 135.0, "heat"], ["b3_autumn", 226.0, "clear"], ["b4_winter", 308.0, "snow"]]: when(q[1], q[2]); await rest(2.0); await snap(q[0])
	get_tree().quit()
func events() -> void:
	busy(); var f = main.farm; look(13, 19, 24.0); when(150.0, "storm"); for p in f.pigs_in(f.rooms_of("grow")[1].id).slice(0, 5): f._escape(p); p.x = D.PATCH.position.x + randf() * 6.0; p.y = D.PATCH.position.y + randf() * 1.5; p.path = []
	f.rooms_of("grow")[1].gate = 0.0; await rest(2.2); await snap("b5_escape")
	look(26, 15, 17.0); await rest(1.0); await snap("b6_gate"); for p in f.s.pigs: p.out = false
	when(134.0, "heat"); look(9, 13, 18.0); main.ui.open_room(f.rooms_of("grow")[0].id); await rest(1.2); await snap("b7_hot")
	when(322.0, "cold"); main.ui.open_calendar(); await rest(1.2); await snap("b8_calendar")
	when(338.0, "clear"); main.ui.open_sell(); look(13, 17, 28.0); await rest(3.0); await snap("b9_festival"); main.ui.close(); main.ui.year_report({"year": 1, "sold": 48, "earned": 9120.0, "born": 77, "escaped": 7, "caught": 7}); await rest(0.6); await snap("b10_year")
	get_tree().quit()
func barns() -> void:
	main.ui.title(true); await rest(1.5); await snap("c1_title"); main.ui._pick = "landrace"; main.ui.title(false); await rest(0.6); await snap("c2_title"); main.ui._clear(); busy(); var f = main.farm; f.s.money = 90000.0
	for k in D.TECH: if k != "genes": f.s.tech[k] = true
	var g: Array = f.rooms_of("grow"); var m: Array = f.rooms_of("mother"); f.upgrade(g[0].id); f.upgrade(g[0].id); f.upgrade(g[1].id); f.fit("line", g[1].id); f.fit("robot", g[1].id); f.upgrade(m[0].id); f.upgrade(m[0].id); f.upgrade(m[1].id); f.upgrade(f.rooms_of("feed")[0].id); f.upgrade(f.rooms_of("vet")[0].id); f.upgrade(f.rooms_of("staff")[0].id)
	f.auto_build("office", Vector2i(4, 3)); f.auto_build("biogas", Vector2i(4, 4)); when(60.0, "clear"); f.tick(20.0); look(15, 9, 40.0); await rest(1.5); await snap("c3_barns"); look(10, 13, 20.0); await rest(1.0); await snap("c4_close"); look(26, 14, 18.0); await rest(1.0); await snap("c5_close"); get_tree().quit()
## Part G: the sites, the map, and the company menus.
func firm_now() -> void:
	main.ui._clear(); main.start("large_white", false, "modern"); var f = main.farm; f.s.grade = 3; f.s.money = 3.0e6; f.s.plant.brand = "Green Valley"; f.found_company("Green Valley Group"); var c: Dictionary = f.s.co; c.hq = 3; c.since = f.s.t + 1.0e9; var a: Dictionary = c.sites[0]
	for k in ["tower", "tower", "mill", "farmers", "farmers"]: f.add_unit(a.id, k); a.units[-1].build = {}
	for q in [[0, 6], [1, 4]]: for i in q[1]: var o: Dictionary = f._new_floor(); o.st = ["grow", "grow", "ship", "grow", "fill", "grow"][i]; o.n = [1000, 980, 990, 960, 520, 970][i]; o.kg = [112.0, 64.0, 115.0, 88.0, 30.0, 47.0][i]; a.units[q[0]].floors.append(o)
	for i in [3, 4]: var o: Dictionary = f._new_floor(); o.st = "grow"; o.n = 1000.0; o.kg = 80.0; a.units[i].floors.append(o)
	f.add_storey(a.id, a.units[1].id); a.units[1].build.left = 9999.0; a.units[0].floors[3].ill = {"k": "prrs", "t": 40.0, "seen": true, "cure": -1.0}; a.units[0].floors[1].use = "mums"; a.units[0].floors[1].st = "mums"
	f.open_region("gd"); var b: Dictionary = c.sites[1]; for k in ["barns", "abattoir", "tower", "farmers"]: f.add_unit(b.id, k); if k != "tower": b.units[-1].build = {}
	for i in 2: var o: Dictionary = f._new_floor(); o.st = "grow"; o.n = 1000.0; o.kg = 70.0 + i * 30.0; b.units[0].floors.append(o)
	f.open_region("sc"); f.add_unit(c.sites[2].id, "tower"); for si in c.sites: si.crew = float(f.crew_wanted(si)); f._new_chiefs(); f.hire_chief(si.id, 0)
	f.s.tips.new_v8 = true; when(60.0, "clear")
func company() -> void:
	firm_now(); var c: Dictionary = main.farm.s.co; main.go("site", c.sites[0].id); await rest(5.0); await snap("co1_site"); main.far = 24.0; main.focus = main.Firm.SITE + Vector3(9, 0, 11); await rest(2.0); await snap("co2_tower"); main.far = 34.0; main.focus = main.Firm.SITE + Vector3(32, 0, 9); await rest(1.6); await snap("co3_build")
	main.go("site", c.sites[1].id); await rest(4.0); await snap("co4_site2"); main.go("map"); await rest(2.5); await snap("co5_map"); get_tree().quit()
func company3() -> void:
	firm_now(); var c: Dictionary = main.farm.s.co; var a: Dictionary = c.sites[0]; main.ui.open_company(); main.ui._ctab = "now"; await rest(0.5); main.ui.see(a.id); await rest(9.0); await snap("cn1_start"); main.far = 40.0; main.focus = main.Firm.SITE + Vector3(1, 0, 18); await rest(6.0); await snap("cn2_gate")
	main.far = 30.0; main.focus = main.Firm.SITE + Vector3(17, 0, 10); await rest(4.0); await snap("cn3_lift"); main.farm.start_fever(a); a.units[0].floors[2].asf = 50.0; a.units[0].floors[2].known = true; a.units[0].floors[2].n = 700.0; c.fever.known = true; a.lock = true; when(320.0, "snow"); main.ui.see(a.id, true); await rest(6.0); await snap("cn4_fever")
	main.ui.see(c.sites[2].id); await rest(5.0); await snap("cn5_empty"); get_tree().quit()
func company2() -> void:
	firm_now(); var c: Dictionary = main.farm.s.co; var ui = main.ui; main.go("site", c.sites[0].id); await rest(3.0); ui.open_site(c.sites[0].id); await rest(0.6); await snap("cm1_site"); ui._scroll.scroll_vertical = 900; await rest(0.4); await snap("cm2_site"); ui._scroll.scroll_vertical = 1900; await rest(0.4); await snap("cm3_site")
	ui.open_unit(c.sites[0].id, c.sites[0].units[0].id); await rest(0.5); await snap("cm4_unit"); ui._ctab = "now"; ui.open_company(); await rest(0.5); await snap("cm5_now"); ui._ctab = "sites"; ui.open_company(); await rest(0.5); await snap("cm6_sites")
	ui._ctab = "team"; ui.open_company(); await rest(0.5); await snap("cm7_team"); ui._ctab = "money"; ui.open_company(); await rest(0.5); await snap("cm8_money"); ui.open_chief(c.sites[2].id); await rest(0.4); await snap("cm9_chief"); ui.see_map(); await rest(2.0); await snap("cm10_map"); get_tree().quit()
func menus() -> void:
	busy(); var f = main.farm; f.s.day = 60.0; f.s.order = {}; f.build("office", Rect2i(12, 5, 4, 3), 0); f.s.money = 7400.0; f.research("line"); f._new_offers(); look(12, 13, 30.0); f.s.grade = 1; f.s.won = true
	f.s.books = {"in": {"sales": 3100.0, "contracts": 5200.0, "bonuses": 336.0}, "out": {"feed": 1900.0, "wages": 420.0, "care": 180.0, "building": 1500.0, "technology": 800.0}, "past": [], "breeds": {"Meishan": {"n": 12, "value": 3900.0}, "Duroc x Meishan": {"n": 20, "value": 7100.0}}}
	var ui = main.ui; await rest(1.0); await snap("d0_signs")
	for q in [["d1_plan", ui.open_plan], ["d2_auto", ui.open_auto], ["d3_tech", ui.open_tech], ["d4_money", ui.open_money], ["d5_build", ui.open_build], ["d6_people", ui.open_people], ["d7_supplies", ui.open_supplies], ["d8_sell", ui.open_sell]]: q[1].call(); await rest(0.5); await snap(q[0])
	f.sign_deal(0); f.s.tech.forecast = true; ui._shop = "deals"; ui.open_sell(); await rest(0.4); await snap("d9_deals"); ui._shop = "market"; ui.open_sell(); await rest(0.4); await snap("d10_forecast"); ui.open_room(f.rooms_of("grow")[1].id); when(134.0, "heat"); await rest(1.0); await snap("d11_room"); ui.open_person(f.s.staff[1].id); await rest(0.4); await snap("d12_person"); ui.close(); ui.legend(); await rest(0.5); await snap("d13_legend"); ui._clear(); ui.won(D.GOALS[0]); await rest(0.4); await snap("d14_won"); ui._clear(); ui.whats_new(); await rest(0.4); await snap("d15_new"); get_tree().quit()
## Part C: the Care menu, the inspector, the neighbour, the outbreak, and the diseases close up.
func care() -> void:
	busy(); var f = main.farm; var ui = main.ui; f.s.day = 60.0; f.s.order = {}; f.s.money = 9000.0; when(60.0, "clear"); f.auto_build("quarantine", Vector2i(3, 3)); var g: Array = f.rooms_of("grow")
	f.set_stock(g[0].id, "packed"); f.s.care.visit_t = 80.0; look(12, 13, 30.0); ui.open_care(); await rest(1.2); await snap("e1_care")
	ui._scroll.scroll_vertical = 700; await rest(0.4); await snap("e2_care"); ui._scroll.scroll_vertical = 1400; await rest(0.4); await snap("e3_care"); ui.close()
	f.s.care.visit_t = 0.05; f.s.care.village = 30.0; await rest(9.0); f._moan(D.MOANS[0]); await rest(6.0); look(12, 17, 24.0); await rest(0.4); await snap("e4_guests")
	for q in f.guests(): look(q.x, q.y, 9.0); await rest(0.6); await snap("e5_%s" % q.kind)
	f.s.care.ask = {}; f.s.care.visit = {}; f.s.care.caller = {}; f.s.care.visit_t = 900.0
	for k in D.GUARD_ORDER: f.buy_guard(k)
	f.start_plague(); f.s.care.plague.stage = "area"; f.s.care.plague.t = 200.0; f._show_asf(f.pigs_in(g[1].id)[0]); f._show_asf(f.pigs_in(g[1].id)[1]); f._truck("feed", {"n": 10}, 0.0); look(22, 18, 26.0); ui.open_room(g[1].id); await rest(1.6); await snap("e6_outbreak"); ui.close()
	look(D.WASH_X - 2.0, 21.0, 12.0); f._truck("pigs", {"ids": []}, 0.0); await rest(0.5); f.s.trucks = [{"id": 9002, "kind": "pigs", "phase": "in", "t": 1.0, "ids": []}]; f._index(); await rest(0.35); await snap("e7_wash"); f.s.trucks = []
	look(14, 24, 20.0); await rest(0.6); await snap("e8_hedge"); var qr = f.rooms_of("quarantine")[0]; look(qr.x + 1.5, qr.y + 1.5, 11.0); await rest(0.6); await snap("e9_quarantine")
	ui.legend(); await rest(0.4); await snap("e10_legend"); ui._clear(); ui.plague_over({"clean": false, "lost": 5, "paid": 610, "prize": 0}); await rest(0.4); await snap("e11_over"); ui._clear(); ui.whats_new_care(); await rest(0.4); await snap("e12_new"); get_tree().quit()
## Every disease on a pale pig and a dark one, from close by.
func ills() -> void:
	main.ui.set_process(false); busy(); main.ui.visible = false; var f = main.farm; when(60.0, "clear"); var room: Dictionary = f.rooms_of("grow")[0]; f.s.muck = []; f.s.staff = [f.s.staff[0]]; f.s.staff[0].x = 1.0; f.s.staff[0].y = 1.0; main.paused = true
	var kinds := ["prrs", "pneumonia", "erysipelas", "edema", "dysentery", "asf"]; var n := 0
	for p in f.pigs_in(room.id):
		if n >= 12: p.x = 40.0; continue
		p.x = 6.9 + (n % 6) * 0.86; p.y = 12.4 + int(n / 6.0) * 1.7; p.breed = "large_white" if n < 6 else "meishan"; p.ill = kinds[n % 6]; p.dir = 0.9; p.path = []; p.act = "idle"; p.age = 150.0; p.moving = false; n += 1
	main.redraw(); look(9.1, 13.4, 11.0); main.cam.fov = 26.0; await rest(1.0); await snap("f1_ills")
	main.cam.fov = 9.0; look(7.7, 12.6, 11.0); await rest(0.4); await snap("f2_ills"); look(10.3, 12.6, 11.0); await rest(0.4); await snap("f3_ills")
	for p in f.pigs_in(room.id): p.dir = 2.6
	look(7.7, 14.2, 11.0); await rest(0.4); await snap("f4_ills"); look(10.3, 14.2, 11.0); await rest(0.4); await snap("f5_ills"); get_tree().quit()
func views() -> void:
	main.ui.set_process(false); busy(); main.ui.visible = false; var f = main.farm
	for q in [["v1_house", -6.0, 16.0, 20.0, 60.0, 0.0], ["v2_terrace", 14.0, -2.0, 30.0, 150.0, 0.0], ["v3_trees", -6.0, 6.0, 30.0, 20.0, 0.6], ["v8_autumn", -4.0, 8.0, 50.0, 226.0, 0.3], ["v4_lane", 20.0, 20.0, 22.0, 232.0, -0.5]]:
		when(q[4], "clear")
		if q[0] == "v4_lane": f.s.trucks = [{"id": 9001, "kind": "market", "phase": "wait", "t": 0.0}]
		main.yaw = q[5]; main._yaw = q[5]; look(q[1], q[2], q[3]); await rest(0.7); await snap(q[0])
	main.yaw = 0.0; main._yaw = 0.0; when(60.0, "clear"); var g: Array = f.rooms_of("grow"); var i := 0
	for p in f.pigs_in(g[0].id): p.ill = ["", "prrs", "pneumonia", "erysipelas", "edema", "dysentery"][i % 6]; i += 1
	look(8.5, 13.0, 11.0); await rest(0.8); await snap("v5_ill")
	for p in f.pigs_in(g[1].id): p.act = "sleep"; p.act_t = 30.0; p.path = []
	look(26.5, 14.0, 11.0); await rest(1.6); await snap("v6_sleep"); look(16.5, 14.0, 11.0); await rest(0.6); await snap("v7_mothers"); get_tree().quit()
## Part D: the modern farm. Needs saves made by a simulated farm, given as --farm=<file without the minutes>
func _farm_at(mins: int) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--farm="):
			var f := FileAccess.open("%s_%d.save" % [a.trim_prefix("--farm="), mins], FileAccess.READ); f.get_double(); main.farm.unpack(f.get_buffer(f.get_length() - 8)); f.close()
	for k in ["new_v4", "new_v5", "new_v6", "new_v7"]: main.farm.s.tips[k] = true
	main.ui._clear(); main._begin()
func modern() -> void:
	_farm_at(24); var f = main.farm; when(60.0, "clear"); look(17, 11, 46.0); await rest(2.0); await snap("g1_farm")
	for k in D.GUARD_ORDER: f.s.care.gear[k] = true
	for k in ["ears", "scale", "camera", "rover"]: f.s.tech[k] = true
	main._barn_gear(); await rest(0.5); main.ui.visible = false
	for kind in D.BARN: var r: Dictionary = f.rooms_of(kind)[0]; look(r.x + r.w / 2.0, r.y + r.h / 2.0, 15.0); await rest(0.8); await snap("g2_%s" % kind)
	look(1, D.H - 3, 18.0); await rest(0.6); await snap("g3_lock"); look(D.W + 1, D.H - 5, 16.0); await rest(0.6); await snap("g4_power")
	var o: Array = f.rooms_of("office"); if o: look(o[0].x + 2, o[0].y + 1.5, 12.0); await rest(0.6); await snap("g5_office")
	when(308.0, "snow"); look(17, 11, 46.0); await rest(2.0); await snap("g6_snow"); get_tree().quit()
func modernmenus() -> void:
	main.ui.title(false); await rest(1.2); await snap("h0_title"); _farm_at(24); var f = main.farm; var ui = main.ui; when(60.0, "clear"); look(12, 13, 34.0); await rest(1.0)
	var i := 0
	for q in [ui.open_control, ui.open_plan, ui.open_auto, ui.open_tech, ui.open_build, ui.open_pigs, ui.open_money, ui.open_supplies, ui.open_sell, ui.open_care]: i += 1; q.call(); await rest(0.35); await snap("h%02d_%s" % [i, q.get_method()])
	ui.open_control(); ui._scroll.scroll_vertical = 700; await rest(0.3); await snap("h11_control2")
	for k in D.BARN: var r: Dictionary = f.rooms_of(k)[0]; look(r.x + r.w / 2.0, r.y + r.h / 2.0, 24.0); ui.open_room(r.id); await rest(0.4); await snap("h12_%s" % k)
	var b: Dictionary = f.rooms_of("breed")[0]; ui.open_group(b.id); await rest(0.4); await snap("h13_group")
	var sow = f.s.pigs.filter(func(p): return p.kind == "sow"); if sow: ui.open_sow(sow[0].id); await rest(0.4); await snap("h14_sow")
	ui.open_pig(f.s.pigs.filter(func(p): return p.kind == "pig")[0].id); await rest(0.4); await snap("h15_pig"); ui.close(); ui.whats_new_barns(); await rest(0.4); await snap("h16_new"); ui._clear(); ui.legend(); await rest(0.4); await snap("h17_legend"); get_tree().quit()
## People at work on pigs, close up. Each one is a strip of moments.
func hands() -> void:
	_farm_at(24); await _hands("m"); main.ui._clear(); busy(); await rest(1.0); await _hands("v"); get_tree().quit()
func _hands(tag: String) -> void:
	var f = main.farm; f.s.meds = 60; f.s.sacks = 200.0; main.ui.visible = false; when(60.0, "clear"); f.quiet = true
	for kind in ["birth", "mate", "vacc", "treat"]:
		for r in f.s.rooms: r.trough = maxf(r.trough, f.trough_max(r) * 0.7)
		var pens: Array = f.s.pigs.filter(func(p): return p.kind == "sow" and p.room and p.path.is_empty() and not p.out and (tag == "v" or (f.room(p.room).kind == "farrow") == (kind == "birth")))
		if kind == "birth" and pens: pens[0].st = "farrow"; pens[0].st_t = 0.3; pens[0].father = f.s.pigs[0] if pens[0].father.is_empty() else pens[0].father; pens[0].total = 12; pens[0].left = 12; pens[0].helped = false
		if kind == "mate" and pens: pens[0].st = "ready"; pens[0].order = pens[0].father if pens[0].father else f.s.pigs[0]
		if kind == "vacc": var big: Array = f.s.pigs.filter(func(p): return p.kind == "pig" and p.age > 60.0 and p.room and p.path.is_empty()); for p in big.slice(0, 3): p.vac_order = "basic"
		if kind == "treat": var kid: Array = f.s.pigs.filter(func(p): return p.kind == "pig" and p.room and not p.mum and p.path.is_empty()); if kid: kid[0].ill = "erysipelas"; kid[0].hid = false
		f._needs_t = 0.0; var who = null
		for i in 2400:
			f.tick(0.05); for w in f.s.staff: if w.job and w.job.kind == kind and w.get("tend", "") != "" and (w.job.t > 0.0 or kind == "birth"): who = w
			if who: break
		if who == null: print("no ", kind, " seen on ", tag); continue
		look(who.x, who.y - 0.5, 7.0); await rest(0.15)
		for i in 4: await snap("k_%s_%s%d" % [tag, kind, i]); await rest(0.42)
## Records what the player hears, to measure how loud it is.
func sounds() -> void:
	_farm_at(24); var f = main.farm; f.s.sacks = 200.0; var b: Dictionary = f.rooms_of("finish")[0] if f.rooms_of("finish") else f.s.rooms[0]; var part := "morning"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--part="): part = a.trim_prefix("--part=")
	when(60.0, "storm" if part == "rain" else "clear"); f.s.weather.left = 1.0e6; look(b.x + 4, b.y + 3, {"close": 14.0, "far": 55.0}.get(part, 30.0)); main.sound.on = part != "off"
	if part == "buttons": f.s.pigs.clear()
	await rest(4.0); var rec := AudioEffectRecord.new(); AudioServer.add_bus_effect(0, rec); rec.set_recording_active(true)
	if part == "buttons": for k in ["click", "click", "coin", "chime", "build", "lift", "no", "radio"]: main.sound.play(k); await rest(2.0)
	else: await rest(30.0)
	rec.set_recording_active(false); rec.get_recording().save_to_wav("%s/snd_%s.wav" % [out, part]); print("heard: ", main.sound._last.keys()); get_tree().quit()
## A farm with a surgery room, one mother with a litter, and pigs of selling weight.
func ward() -> void:
	busy(); var f = main.farm; when(120.0, "clear"); f.s.vet.dealer_t = 1.0e9; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.s.step = 12; f.s.order = {}
	print("surgery: ", f.auto_build("surgery", Vector2i(5, 3))); f.s.vet.doctors[0].vet = 1.1; f.hire_surgeon(0); for w in f.s.staff: w.energy = 1.0
	main.redraw(); main.ui._clear(); main.ui.close()
func wait_for(secs: float, done: Callable) -> void:
	for i in int(secs * 20): await rest(0.05); if done.call(): return
func vet() -> void:
	ward(); var f = main.farm; var th = f.theatre(); var doc: Dictionary = f.s.staff[-1]; var list: Array = f.s.pigs.filter(func(p): return p.kind == "pig" and p.mum == 0 and f.weight(p) > 40.0 and p.room == f.rooms_of("grow")[1].id)
	var p: Dictionary = list[0]; p.case = "hernia"; p.flaw = "navel"; look(th.x + 2.6, th.y + 2.2, 13.0); f.order_op(p.id, "hernia"); doc.x = th.x + 2.0; doc.y = th.y + 4.5
	await wait_for(25.0, func(): return p.table); await rest(3.0); await snap("v1_table"); look(th.x + 1.8, th.y + 1.6, 6.5); await rest(0.4); await snap("v2_table_close")
	await wait_for(20.0, func(): return p.op == ""); await rest(5.0); look(th.x + 2.6, th.y + 1.6, 9.0); await rest(0.6); await snap("v3_resting")
	var m: Dictionary = f.s.pigs.filter(func(q): return q.kind == "sow" and q.room == f.rooms_of("mother")[1].id)[0]; for q in f.litter(m): q.gone = true
	f.s.pigs = f.s.pigs.filter(func(q): return not q.has("gone")); m.st = "farrow"; m.st_t = 1.5; m.total = 11; m.left = 8; m.father = f._dose("duroc", false); m.helped = true; m.snag = -1; f._index(); f._get_stuck(m); m.stuck.why = "blocked"; var r = f.room(m.room); look(r.x + 1.6, r.y + 2.2, 8.0); main.ui.open_pig(m.id)
	await wait_for(20.0, func(): return f.s.staff.any(func(w): return w.job and w.job.kind == "stuck" and w.tend != "")); await rest(1.6); await snap("v4_stuck")
	m.stuck.hands = 1; m.stuck.again = false; await rest(0.3); f.order_op(m.id, "csec"); doc.x = r.x + 1.5; doc.y = r.y + 5.0
	await wait_for(25.0, func(): return m.get("drape", 0.0) > f.s.t); await rest(2.5); main.ui.close(); await rest(0.2); await snap("v5_csec")
	await wait_for(20.0, func(): return m.stuck.is_empty()); for k in f.litter(m): k.age = 3.5; k.cut = ""; k.iron = false
	f.s.vet.males = "cut"; await wait_for(25.0, func(): return f.s.staff.any(func(w): return w.job and w.job.kind == "litter" and w.tend != "")); look(r.x + 1.6, r.y + 2.2, 7.0); await rest(0.7); await snap("v6_piglets"); await rest(0.8); await snap("v7_piglets")
	get_tree().quit()
func vetmenus() -> void:
	ward(); var f = main.farm; var ui = main.ui; f.s.auto.vet = false; f.s.vet.heat = "ask"; var list: Array = f.s.pigs.filter(func(p): return p.kind == "pig" and p.mum == 0 and f.weight(p) > 40.0)
	for w in f.s.staff.duplicate(): if w.get("vet", 0.0) > 0.0: f.fire(w.id)
	for i in 3: list[i].case = "hernia"; list[i].flaw = "navel"; list[i].female = true
	list[3].case = "prolapse"; list[4].wd = 9.0; list[4].drug = "florfenicol"; list[4].age = 170.0; var m: Dictionary = f.s.pigs.filter(func(q): return q.kind == "sow")[0]; look(15, 14, 30.0); main.paused = true
	ui.open_vet(); await rest(0.8); await snap("vm1_medicine"); ui._scroll.scroll_vertical = 640; await rest(0.3); await snap("vm2_medicine"); ui._scroll.scroll_vertical = 1280; await rest(0.3); await snap("vm3_medicine"); ui._scroll.scroll_vertical = 1950; await rest(0.3); await snap("vm3b_medicine")
	ui.open_pig(list[0].id); await rest(0.5); await snap("vm4_hernia"); ui.open_pig(list[4].id); await rest(0.5); await snap("vm5_wait")
	m.st = "farrow"; m.st_t = 2.0; m.total = 11; m.left = 7; f._get_stuck(m); m.stuck.why = "tired"; m.stuck.hands = 1; m.stuck.again = false; ui.open_pig(m.id); await rest(0.5); await snap("vm6_stuck")
	m.stuck = {}; m.st = "rest"; m.slow = 1; m.st_t = -8.0; ui.open_pig(m.id); await rest(0.5); await snap("vm7_quiet"); f.s.tech["embryo"] = true; m.st = "ready"; m.slow = -1; f.s.vet.stock = [{"id": 9, "n": 14, "mum": f._genes(m), "father": f._dose("duroc", true), "name": "Truffle"}]; ui.open_pig(m.id); await rest(0.5); await snap("vm8_embryo")
	ui.open_people(); await rest(0.3); ui._scroll.scroll_vertical = 1500; await rest(0.4); await snap("vm9_people"); main.paused = false; ui.close(); f.s.vet.dealer_t = 0.0; f.s.care.shut = false; await wait_for(25.0, func(): return not f.s.vet.dealer.is_empty() and Vector2(f.s.vet.dealer.x, f.s.vet.dealer.y).distance_to(Vector2(16.5, 22.4)) < 1.0); look(16, 18, 20.0); await rest(1.2); await snap("vm10_dealer")
	ui.legend(); await rest(0.6); await snap("vm11_signs"); ui.whats_new_vet(); await rest(0.6); await snap("vm12_news"); get_tree().quit()


## Part F: the meat factory, from a saved farm (--farm=) with the factory open. --tag= goes into the picture names.
func factory() -> void:
	var from := ""; var tag := "f"; for a in OS.get_cmdline_user_args(): if a.begins_with("--farm="): from = a.trim_prefix("--farm=")
	for a in OS.get_cmdline_user_args(): if a.begins_with("--tag="): tag = a.trim_prefix("--tag=")
	main.ui._clear(); DirAccess.copy_absolute(from, ProjectSettings.globalize_path(main.save_path)); main.resume(); var f = main.farm; f.s.order = {}; f.s.care.plague_t = 1.0e9; f.s.vet.dealer_t = 1.0e9; when(60.0, "clear"); await rest(1.0); main.ui.close(); for c in main.ui.get_children(): if c is Control: c.visible = false
	look(53.5, 11, 38.0); await rest(2.0); await snap(tag + "1_all")
	for q in [["2_pens", 41.5, 13, 13.0], ["3_kill", 43.5, 6.5, 13.0], ["4_chill", 53.5, 6.5, 14.0], ["5_cut", 59, 6.5, 12.0], ["6_kitchen", 54, 13.5, 13.0], ["7_ham", 61, 13.5, 13.0], ["8_cold", 67, 13.5, 13.0], ["9_lab", 48, 14.0, 13.0]]: look(q[1], q[2], q[3]); await rest(1.6); await snap(tag + q[0])
	look(30, 14, 46.0); await rest(1.0); await snap(tag + "10_both")
	f.s.plant.lorries = []; f._new_lorry("toll", "in", []); f._new_lorry("meat", "out"); f.s.plant.lorries[0].merge({"phase": "come", "t": 3.4}, true); f.s.plant.lorries[1].merge({"phase": "dock", "t": 0.0}, true)
	look(53.5, 14, 40.0); await rest(0.3); await snap(tag + "11_come"); look(71, 14, 13.0); await rest(0.6); await snap(tag + "12_meat"); look(36.5, 15, 13.0); await rest(0.5); await snap(tag + "13_toll")
	f.s.plant.lorries[0].merge({"phase": "back", "t": 1.0}, true); await rest(0.35); await snap(tag + "14_back"); get_tree().quit()
func _load(tag := "--farm=") -> void:
	var from := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with(tag): from = a.trim_prefix(tag)
	main.ui._clear(); DirAccess.copy_absolute(from, ProjectSettings.globalize_path(main.save_path)); main.resume(); main.ui._clear(); var f = main.farm; f.s.order = {}; f.s.care.plague_t = 1.0e9; f.s.vet.dealer_t = 1.0e9
## Every menu of the meat factory. Needs --farm=<a farm with a factory>.
func factorymenus() -> void:
	_load(); var f = main.farm; var ui = main.ui; ui._go(true); await rest(1.5); f.quiet = false; ui.open_plant(); await rest(0.8); await snap("fm1_now"); ui._scroll.scroll_vertical = 700; await rest(0.3); await snap("fm2_now2")
	ui._ptab = "goods"; ui.open_plant(); await rest(0.5); await snap("fm3_goods"); ui._scroll.scroll_vertical = 760; await rest(0.3); await snap("fm4_goods2"); ui._scroll.scroll_vertical = 1600; await rest(0.3); await snap("fm5_goods3")
	ui._ptab = "halls"; ui.open_plant(); await rest(0.5); await snap("fm6_halls"); ui.open_hall("pens"); await rest(0.4); await snap("fm7_pens"); ui.open_hall("ham"); await rest(0.4); await snap("fm8_ham"); ui._ptab = "now"
	ui.open_sell(); await rest(0.4); await snap("fm9_sell"); ui.open_auto(); ui._scroll.scroll_vertical = 2000; await rest(0.4); await snap("fm10_auto"); ui.close(); f.s.plant.shut = 47.0; f.s.plant.pens = []; ui.open_plant(); await rest(1.2); await snap("fm11_shut"); f.s.plant.shut = 0.0
	ui.whats_new_plant(); await rest(0.5); await snap("fm12_news"); ui._clear(); ui.close()
	# The same farm before it owned a factory
	var g = f.s.plant; g.own = false; g.open = false; g.check = 0.0; g.pens = []; g.lorries = []; g.halls = {}; g.crew = 0; f.run_all(false); f.s.auto.plan = false; f.s.auto.plant = false; main.redraw(); ui._go(true); await rest(1.5); await snap("fm13_sale"); ui.open_plant(); await rest(0.6); await snap("fm14_start"); f.s.money = 200000.0; f.buy_plot(); f.build_hall("pens"); await rest(0.8); await snap("fm15_steps"); f.start_plant(); await rest(2.5); await snap("fm16_check"); get_tree().quit()
## The lorries of the factory on the road, by day and in snow. Needs --farm.
func lorries() -> void:
	_load(); var f = main.farm; main.ui.close(); for c in main.ui.get_children(): if c is Control: c.visible = false
	f.s.plant.toll = false; f.s.plant.lorries = []; f.s.plant.pens = []; f.s.trucks = []; look(30, 17, 24.0); f.s.auto.sell = "off"; f.s.plant.route = "market"
	print("send: ", f.send(f.s.pigs.filter(f.ready).map(func(p): return p.id))); Engine.time_scale = 5.0; var t0: float = f.s.t
	while f.s.t < t0 + 200.0 and not f.s.plant.lorries.any(func(l): return l.kind == "plant" and l.phase not in ["wait", "go"]): await get_tree().process_frame
	Engine.time_scale = 1.0; print("PIGS ", f.s.pigs.size(), " nodes ", main.pigs.size(), " after ", f.s.t - t0, " trucks ", f.s.trucks.map(func(k): return [k.kind, k.phase, int(k.t)]), " gate ", f.s.pigs.filter(func(p): return not p.away and p.y > 20.0).size(), " sale ", f.s.pigs.filter(func(p): return p.sale != 0).size(), " away ", f.s.pigs.filter(func(p): return p.away).size(), " solid ", f.solid, " step ", f.max_step)
	for i in 6: await snap("lo%d" % i); print(f.s.plant.lorries.map(func(l): return [l.kind, l.phase, snappedf(l.t, 0.1)])); await rest(0.7)
	f._new_lorry("toll", "in", []); f._new_lorry("meat", "out"); look(53, 16, 34.0); await rest(2.0); await snap("lo6"); await rest(2.0); await snap("lo7"); look(43.5, 11, 15.0); await rest(6.0); await snap("lo8"); when(330.0, "snow"); await rest(4.0); look(53.5, 11, 38.0); await rest(1.5); await snap("lo9"); get_tree().quit()
## The breeds: the start screen, every menu with breeds in it, and small and large pigs side by side in open pens.
func breeds() -> void:
	var ui = main.ui
	for q in [["ningxiang", "village"], ["berkshire", "modern"], ["iberian", "village"], ["mong_cai", "modern"]]: ui._land = D.BREEDS[q[0]].from; ui._pick = q[0]; ui._kind = q[1]; ui.title(false); await rest(1.0); await snap("n1_title_" + q[0])
	ui._clear(); main.start("ningxiang"); var f = main.farm; f.s.auto.climate = false; f.s.money = 60000.0; var pens := []; var i := 0
	for at in [Rect2i(6, 11, 6, 5), Rect2i(13, 11, 6, 5), Rect2i(20, 11, 6, 5)]: f.build("grow", at, 0); pens.append(f.s.rooms[-1])
	f.build("mother", Rect2i(6, 5, 3, 4), 0); f.build("mother", Rect2i(11, 5, 3, 4), 0); f.build("boar", Rect2i(16, 5, 4, 3), 0); var m: Array = f.rooms_of("mother")
	for b in D.BREED_ORDER: if b not in ["jinhua", "min", "landrace"]: f.buy_pigs(b, true, 1, pens[i % 3].id); i += 1
	f.buy_adult("sow", "mong_cai", m[0].id); f.buy_adult("sow", "large_white", m[1].id); f.buy_adult("boar", "bama", f.rooms_of("boar")[0].id)
	ui.set_process(false); f.quiet = true; f.tick(75.0); for r in f.s.rooms: r.trough = f.trough_max(r)
	f.tick(20.0); f.quiet = false; for p in f.s.pigs: if p.kind == "pig" and not p.mum: p.age = 176.0
	ui.set_process(true); main.redraw(); when(40.0, "clear"); look(16, 12.5, 17.0); await rest(2.0); await snap("n2_pens"); look(10, 13, 9.0); await rest(1.0); await snap("n3_close")
	look(14, 10, 26.0); for t in ["young", "sow"]: ui._tab = t; ui._land = ""; ui.open_pigs(); await rest(0.5); await snap("n4_buy_" + t)
	var sow = f.s.pigs.filter(func(p): return p.kind == "sow")[0]; ui.open_fathers(sow.id); await rest(0.5); await snap("n5_fathers"); ui.open_plan(); await rest(0.4); ui._scroll.scroll_vertical = 9000; await rest(0.3); await snap("n6_plan"); ui.open_auto(); await rest(0.4); ui._scroll.scroll_vertical = 420; await rest(0.3); await snap("n7_auto")
	f.s.offers = []; while not f.s.offers.any(func(o): return o.buyer == "table"): f._new_offers()
	ui.open_sell(); await rest(0.5); await snap("n8_sell"); ui.open_pig(f.s.pigs.filter(func(p): return p.breed == "tibetan")[0].id); await rest(0.5); await snap("n9_pig"); get_tree().quit()
## Part H: the rivals.
func rivals() -> void:
	firm_now(); var f = main.farm; var ui = main.ui; var v: Dictionary = f.s.riv; v.next = 1.0e9; f.s.auto.rivals = false; f.s.riv.open = []; await rest(1.0)
	f._open_matter({"k": "tender", "r": "ladle", "shop": 0, "n": 8000.0, "who": ["ladle", "lantern", "cloud"], "bids": {"ladle": 0.045, "lantern": 0.05, "cloud": 0.06}}); var si: Dictionary = f.s.co.sites[0]; f._open_matter({"k": "poach", "r": "cloud", "site": si.id, "name": si.mgr.get("name", "Meng Qi"), "wage": 560})
	ui.open_rivals(); await rest(1.2); await snap("r_a"); ui._scroll.scroll_vertical = 560; await rest(0.3); await snap("r_b"); ui._scroll.scroll_vertical = 1250; await rest(0.3); await snap("r_c")
	f.answer_rival(v.open[0].id, "fair"); v.open = []; f._start_war("banyan", "zj", true); f._open_matter({"k": "war", "r": "comet", "reg": "zj"}); await rest(0.8); ui._scroll.scroll_vertical = 0; await rest(0.4); await snap("r_d")
	for q in [["ladle", 0.2], ["banyan", 0.7], ["lantern", 0.4], ["comet", 0.5], ["cloud", 0.7], ["hill", 0.9]]: f.rival(q[0]).like = q[1]; ui.open_rival(q[0]); await rest(0.5); await snap("r_" + q[0])
	v.open = []; f._go_bust("comet"); f._open_matter({"k": "auction", "r": "comet", "reg": "ha", "n": 5, "who": ["ladle"], "bids": {"ladle": 0.6}}); ui.open_rivals(); await rest(0.6); await snap("r_e"); ui.close()
	ui.see_map(); await rest(1.5); await snap("r_map"); ui.open_region_card("sc"); await rest(0.6); await snap("r_region")
	main.go("site", si.id); await rest(0.8); main._focus = main.firm.SITE + Vector3(44, 0, 18); main.focus = main._focus; await rest(1.2); await snap("r_site"); ui.close()
	main.go("farm"); look(30, 15, 24.0); await rest(1.6); await snap("r_farm")
	ui.show_over({"gone": false, "name": "Biscuit", "breed": "duroc", "id": 1, "place": 1, "prize": 2700.0, "list": [{"k": "", "name": "Biscuit", "score": 88.0}, {"k": "hill", "name": f.rival_name("hill"), "score": 85.0}, {"k": "banyan", "name": f.rival_name("banyan"), "score": 79.0}, {"k": "ladle", "name": f.rival_name("ladle"), "score": 70.0}, {"k": "cloud", "name": f.rival_name("cloud"), "score": 66.0}, {"k": "lantern", "name": f.rival_name("lantern"), "score": 61.0}]}); await rest(0.8); await snap("r_show")
	ui.whats_new_rivals(); await rest(0.5); await snap("r_new"); ui._clear(); ui.bought("lantern"); await rest(0.6); await snap("r_bought"); get_tree().quit()
## The six bosses, large, and a region that is not yours.
func bosses() -> void:
	firm_now(); var ui = main.ui; main.farm.s.riv.next = 1.0e9; ui._clear(); var h := HBoxContainer.new(); h.position = Vector2(20, 300); for k in D.RIVAL_ORDER: h.add_child(ui._badge(k, 226.0))
	var c := CanvasLayer.new(); c.layer = 50; add_child(c); c.add_child(h); await rest(1.0); await snap("r_bosses"); c.queue_free(); ui.see_map(); ui.open_region_card("ha"); await rest(1.5); await snap("r_region"); ui.close(); main.go("farm"); ui.open_calendar(); await rest(0.6); await snap("r_year"); get_tree().quit()
## Showers: people coming and going at the barn doors.
func hyg() -> void:
	var file: Array = Array(OS.get_cmdline_user_args()).filter(func(a): return a.begins_with("--farm=")); main.ui._clear(); var raw := FileAccess.get_file_as_bytes(file[0].trim_prefix("--farm=")); main.farm.unpack(raw.slice(8)); 
	for k in ["new_v4", "new_v5", "new_v6", "new_v7", "new_v8", "new_v9", "new_v10"]: main.farm.s.tips[k] = true
	main._begin()
	var f = main.farm; f.s.care.gear.lock = true; f.s.day = 60.0; when(60.0, "clear"); await rest(1.0); look(17, 11, 40.0); await rest(1.0); await snap("hy1_farm"); var n := 0
	for i in 400:
		await rest(0.15)
		for w in f.s.staff:
			if n < 4 and f.in_shower(w) and w.bath.r and w.bath.t > 0.3: look(w.x, w.y - 0.6, 7.0 if n < 3 else 13.0); main.paused = false; await rest(0.12); await snap("hy2_shower%d" % n); n += 1; break
		if n >= 4: break
	look(D.W - 1, D.H - 3, 16.0); f.s.applicants.is_empty(); f._new_applicants(); f.s.money += 5000.0; f.s.care.shut = false; print("hire: ", f.hire(0)); await rest(6.5); await snap("hy3_gate")
	look(32, 14, 44.0); await rest(0.6); await snap("hy8_wide")
	main.ui.open_control(); await rest(0.5); await snap("hy4_control"); var sc: ScrollContainer = main.ui.find_children("*", "ScrollContainer", true, false)[-1]; sc.scroll_vertical = 160; await rest(0.4); await snap("hy5_control"); f.s.hyg.rule = "none"; f.s.hyg.spread = 7; main.ui.refresh(); await rest(0.4); await snap("hy6_none"); f.s.hyg.rule = "every"
	main.ui.open_care(); await rest(0.4); sc = main.ui.find_children("*", "ScrollContainer", true, false)[-1]; sc.scroll_vertical = 700; await rest(0.4); await snap("hy7_care"); get_tree().quit()
## Illness: a pen where one pig infects the next, the health view, the menus and the story; then boots between two modern barns.
func illness() -> void:
	busy(); var f = main.farm; var g: Array = f.rooms_of("grow"); f.quiet = false; when(60.0, "clear"); f.s.auto.meds = false; f.s.meds = 0; for k in f.s.staff: k.rest = false
	for p in f.s.pigs: p.safe = 0.0; p.ill = ""; p.hp = 100.0; p.vac = {}
	var l: Array = f.adults_in(g[0].id); look(10, 13, 22.0); await rest(0.5); f._catch(l[0], "pneumonia"); await rest(1.5); await snap("s1_first"); f._catch(l[1], "pneumonia", f._from_pig(l[0])); f._catch(l[2], "pneumonia", f._from_pig(l[0])); l[4].vac = {"pneumonia": [0.0, 1.0e9]}; await rest(1.6); await snap("s2_spread")
	main.ui.health_view(true); await rest(1.2); await snap("s3_view"); main.ui.open_pig(l[1].id); await rest(0.6); await snap("s4_pig"); main.ui.open_room(g[0].id); await rest(0.6); await snap("s5_pen")
	var o: Dictionary = f.s.sick.open[0]; main.ui.story_dialog(f.story(o)); await rest(0.6); await snap("s6_story"); main.ui._clear(); main.ui.health_view(false); main.ui.close()
	main.start("large_white", false, "modern"); f = main.farm; f.s.money = 1.0e6; f.s.hyg.rule = "none"
	for k in ["finish", "finish"]: f.auto_build(k, Vector2i(8, 6))
	var b: Array = f.rooms_of("finish"); f.quiet = true
	for r in b: f.buy_group("large_white", r.id, true); f.tick(25.0)
	f.quiet = false; var h: Array = f.adults_in(b[0].id); for p in f.s.pigs: p.safe = 0.0; p.vac = {}
	look(15, 10, 40.0); f._catch(h[0], "pneumonia"); f._found(h[0], ""); for i in 5: f._catch(h[i + 1], "pneumonia", f._from_pig(h[i])); f._found(h[i + 1], "")
	var w = f.s.staff[0]; w.bug = "pneumonia"; w.from = b[0].id; await rest(1.0); await snap("s7_modern"); w.x = b[0].x - 1.0; w.y = b[0].y + b[0].h + 1.0
	for i in 24: w.bug = "pneumonia"; w.from = b[0].id; w.x += 0.4; w.y += sin(i * 0.5) * 0.1; w.path = []; w.job = null; await rest(0.08)
	await snap("s8_boots"); f._catch(f.adults_in(b[1].id)[0], "pneumonia", {"way": "boots", "who": w.name, "you": true, "room": b[0].id}); f._found(f.adults_in(b[1].id)[0], ""); main.ui.health_view(true); await rest(1.2); await snap("s9_modernview")
	for p in f.s.pigs: p.ill = ""
	f.tick(26.0); await rest(0.4); await snap("s10_over"); if f.s.sick.past: main.ui.story_dialog(f.s.sick.past[0]); await rest(0.5); await snap("s11_story"); get_tree().quit()
## The six diseases with a decision of their own: the signs on the pigs, the questions they ask, and the vaccine plan.
func newills() -> void:
	busy(); var f = main.farm; var g: Array = f.rooms_of("grow"); f.quiet = false; when(60.0, "clear"); f.s.auto.meds = false; f.s.meds = 0; f.s.auto.vet = false; f.s.auto.all = false; f.s.epi.next = 1.0e9; f.s.epi.fmd_t = 1.0e9
	for k in f.s.shots: f.s.shots[k] = false
	for p in f.s.pigs: p.safe = 1.0e9; p.ill = ""; p.hp = 100.0; p.vac = {}
	var l: Array = f.adults_in(g[0].id); var i := 0; f.quiet = true; main.paused = true
	for q in ["", "flu", "fmd", "pcv", "ped", "itch"]:
		if i >= l.size(): break
		var p: Dictionary = l[i]; p.breed = "large_white"; p.breed2 = "large_white"; p.id = p.id - p.id % 3 + 300 if q == "itch" else p.id; p.ill = "" if q == "itch" else q; p.ends = f.s.t + 1000.0; p.age = 90.0; p.x = g[0].x + 0.9 + 1.25 * (i % 3); p.y = g[0].y + 1.2 + 1.5 * (i / 3); p.dir = 1.2; p.path = []; p.act = "sleep" if q == "flu" else "idle"; p.act_t = 99.0; p.moving = false; i += 1
	for j in range(i, l.size()): l[j].x = g[0].x + 3.4; l[j].y = g[0].y + 3.4
	g[0].pests = 0.9; look(g[0].x + 2.0, g[0].y + 2.0, 9.0); await rest(1.6); await snap("n1_signs"); look(g[0].x + 2.0, g[0].y + 2.0, 20.0); await rest(0.8); await snap("n2_far"); main.paused = false
	for p in l: p.ill = ""; p.safe = 0.0
	f.quiet = false; f.expose("flu"); f.s.epi.fmd = {}; f._say("fmd_near", {"where": "Willow Creek", "bill": f.shot_bill("fmd")}); f._say("kept_out", {"ill": "ped", "by": "wheel"}); await rest(0.8); await snap("n3_news"); main.ui.open_vet(); await rest(0.6); await snap("n4_plan"); main.ui.close()
	for n in main.ui._notes.get_children(): n.queue_free()
	f._catch(l[0], "fmd"); await rest(0.6); await snap("n5_law"); main.ui._clear(); main.ui.health_view(true); await rest(0.8); await snap("n6_menu"); f.report_fmd(); await rest(1.0); await snap("n7_after"); main.ui.open_room(g[1].id); g[1].pests = 0.7; await rest(1.0); await snap("n8_worms"); get_tree().quit()
## Feed: the menu from top to bottom, the news, and the man with the kitchen scraps.
func feed() -> void:
	busy(); var f = main.farm; f.quiet = false; f.s.auto.mix = false; f.s.epi.next = 1.0e9; f.s.epi.fmd_t = 1.0e9; f.s.auto.feed = false; when(60.0, "clear"); look(12, 13, 30.0)
	for i in 70: f._tick_prices(6.0)
	f.s.food.price.soy = 32.0; f.s.food.price.wheat = 9.8; f._reprice(); f.luck.seed = 4; f.s.food.news_t = 1.0e9; main.ui.open_supplies(); await rest(0.6); await snap("p1_top")
	for i in 3: main.ui._scroll.scroll_vertical = 620 * (i + 1); await rest(0.3); await snap("p%d_feed" % (i + 2))
	f._say("feed_news", {"i": 0, "k": "soy", "up": true}); f.s.food.offer = {"left": 30.0}; f._say("scraps", {"n": 40, "cost": 200}); await rest(0.5); main.ui._scroll.scroll_vertical = 0; await rest(0.3); await snap("p5_news")
	f.fix_price(); f.s.food.mill = true; main.ui.open_vet(); await rest(0.4); await snap("p6_chest"); main.ui.open_supplies(); await rest(0.3); main.ui._scroll.scroll_vertical = 1500; await rest(0.3); await snap("p7_deal"); f._say("scraps_found", {"fine": 200}); await rest(0.4); await snap("p8_found"); main.ui._clear(); main.ui.close()
	var st: Dictionary = f.rooms_of("feed")[0]; f.s.food.mill = false; f.upgrade(st.id); for i in 60: f.s.pigs.append(f._make_pig("pig", "meishan", 0, 100.0)); f.s.pigs[-1].away = false
	print("mill: ", f.buy_feed_mill()); look(st.x + st.w / 2.0, st.y + st.h / 2.0, 11.0); await rest(1.0); await snap("p9_mill"); get_tree().quit()
