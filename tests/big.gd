extends Node
## Measures how smoothly a very big modern farm runs. Run with --disable-vsync --play=res://tests/big.gd -- --pigs=<how many>
var main
var n := 0
var t := 0.0
var worst := 0.0
var going := false
func _ready() -> void: go.call_deferred()
func go() -> void:
	var want := 300; for a in OS.get_cmdline_user_args(): if a.begins_with("--pigs="): want = int(a.trim_prefix("--pigs="))
	main.save_path = "user://playtest_big.save"; main.start("large_white", false, "modern"); var f = main.farm; f.s.money = 900000.0
	f.build("finish", Rect2i(4, 1, 8, 6), 0); f.build("finish", Rect2i(13, 1, 8, 6), 0); f.build("finish", Rect2i(22, 1, 7, 6), 0); f.build("finish", Rect2i(10, 9, 8, 6), 0); f.build("finish", Rect2i(20, 9, 8, 6), 0); f.quiet = true
	for r in f.rooms_of("finish"): f.buy_group("large_white", r.id, r.id % 2 == 0)
	while f.s.pigs.size() < want: var r: Dictionary = f.rooms_of("finish")[f.s.pigs.size() % f.rooms_of("finish").size()]; var p: Dictionary = f._make_pig("pig", "large_white", r.id, 60.0 + randf() * 80.0); p.x = r.x + 1 + randf() * (r.w - 2); p.y = r.y + 1 + randf() * (r.h - 2); f.s.pigs.append(p)
	for i in 4: f.hire(0)
	f.s.sacks = 400.0; f.tick(40.0); f.quiet = false; main.ui._clear(); main.focus = Vector3(15, 0, 8); main.far = 38.0; main.redraw()
	if "--plant" in OS.get_cmdline_user_args():       # the largest factory, at full work, in view
		f.s.grade = 1; f.quiet = true; f.start_plant(); f.tick(12.0); for k in f.D.HALL_ORDER: while f.hall(k) < f.hall_max(k): f.build_hall(k)
		f.set_crew(f.crew_need()); f.s.plant.toll = true; f.send(f.s.pigs.map(func(p): return p.id)); f.tick(90.0); f.quiet = false; main.ui._clear(); main.focus = Vector3(46, 0, 9); main.far = 44.0; main.redraw(); print("crew ", f.s.plant.crew, ", halls ", f.s.plant.halls.values())
	if "--firm" in OS.get_cmdline_user_args():       # a company site with four full buildings, seen as a whole
		f.s.grade = 3; f.quiet = true; f.found_company("Big"); f.s.co.hq = 3; var a: Dictionary = f.s.co.sites[0]; f.s.money = 9.0e7
		for k in 4: f.add_unit(a.id, "tower"); a.units[-1].build = {}; for i in 6: var o: Dictionary = f._new_floor(); o.st = "ship" if i == 2 and k == 1 else "grow"; o.n = 1000.0; o.kg = 40.0 + i * 14.0; a.units[-1].floors.append(o)
		for k in 4: f.add_unit(a.id, "farmers")
		a.crew = 400.0; f.quiet = false; main.ui._clear(); main.go("site", a.id); main.far = 100.0
	await get_tree().create_timer(3.0).timeout; going = true; await get_tree().create_timer(7.0).timeout; var us := Time.get_ticks_usec(); for i in 60: f.tick(1.0 / 60.0)
	print("BIG: %s, %d pigs, %.0f frames a second, slowest frame %.0f ms, rules %.2f ms a frame" % [get_window().size, f.s.pigs.size(), n / t, worst * 1000, (Time.get_ticks_usec() - us) / 60000.0]); get_tree().quit()
func _process(dt: float) -> void: if going: n += 1; t += dt; worst = maxf(worst, dt)
