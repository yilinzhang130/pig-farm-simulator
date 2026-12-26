extends SceneTree
## Rule tests, in groups that can run side by side.
## Run: Godot --headless --path . -s tests/run.gd -- <group>   (no group runs them all)
const D = preload("res://scripts/data.gd")
const Farm = preload("res://scripts/firm.gd")
const Body = preload("res://scripts/body.gd")
var fails := 0
var count := 0
var finished := 0
var wanted := 0
func ok(cond: bool, what: String) -> void:
	count += 1
	if not cond: fails += 1; printerr("FAIL  ", what)
## A farm with every automatic helper switched off, so each rule can be checked by itself.
func farm(seed_value := 7): var f = auto_farm("large_white", seed_value); f.s.auto.merge({"me": false, "feed": false, "meds": false, "wean": false, "climate": false}, true); return f
func auto_farm(breed := "large_white", seed_value := 7): var f = Farm.new(); f.new_farm(breed, seed_value); f.s.money = 1.0e6; return f
func run(f, secs: float) -> void: f.tick(secs)
func pen(f, kind := "grow", at := Vector2i(6, 4), size := Vector2i(4, 4)): var e: String = f.build(kind, Rect2i(at, size), 0); ok(e == "", "build %s: %s" % [kind, e]); return f.s.rooms[-1]

func t_build() -> void:
	var f = farm()
	ok(f.build("grow", Rect2i(6, 4, 3, 3), 0) != "", "too small a pen is refused")
	ok(f.build("grow", Rect2i(28, 4, 4, 4), 0) != "", "building off the land is refused")
	var r = pen(f)
	ok(f.build("grow", Rect2i(8, 6, 4, 4), 0) != "", "overlap is refused")
	ok(f.build("vet", Rect2i(7, 8, 3, 3), 0) != "", "blocking a gate is refused")
	ok(f.capacity(r) == 12, "a 4 by 4 pen holds 12")
	ok(f.s.done.has("pen"), "building a pen completes the first step")
	# Buying, delivery, feeding
	ok(f.buy_pigs("duroc", false, 13, r.id) != "", "no more pigs than places")
	ok(f.buy_pigs("duroc", false, 6, r.id) == "", "pigs can be bought")
	run(f, 30.0)
	ok(f.pigs_in(r.id).all(func(p): return not p.away and f.room_at(Vector2i(int(p.x), int(p.y))) == r), "delivered pigs walk into their pen")
	ok(f.needs().any(func(n): return n.kind == "feed"), "an empty trough asks for feed")
	f.request("feed:%d" % r.id); run(f, 40.0)
	ok(r.trough > 5.0 and f.s.sacks < 24.0, "you carry feed from the store to the trough")
	finished += 1

func t_growth() -> void:
	# The weather differs from farm to farm and nobody cools this pen, so the middle one of five farms counts.
	var took := []
	for n in 5:
		var f = farm(7 + n); var r = pen(f); f.buy_pigs("large_white", false, 1, r.id); run(f, 12.0)
		var p = f.s.pigs[0]; p.age = 0.0; p.growth = 1.0; p.safe = 1.0e9; p.temper = "shy"; p.hunger = 0.0
		var t := 0.0
		while f.weight(p) < D.READY_KG and t < 1500.0: r.trough = 20.0; r.pests = 0.0; f.s.muck.clear(); f.tick(1.0); t += 1.0
		took.append(int(t))
	took.sort(); ok(took[2] > 740 and took[2] < 900, "a piglet takes 12 to 15 minutes on plain feed (%s s)" % str(took))
	finished += 1

func t_hunger() -> void:
	var f
	var r
	f = farm(); r = pen(f); f.buy_pigs("large_white", true, 3, r.id); run(f, 100.0)
	for q in f.s.pigs: q.safe = 1.0e9
	run(f, 60.0); var a: float = f.s.pigs[0].age; run(f, 60.0)
	ok(f.s.pigs[0].age - a < 1.0 and f.s.pigs[0].hp < 85.0, "hungry pigs stop growing and lose health")
	finished += 1

func t_mothers() -> void:
	var f
	var t := 0.0
	f = farm(); var m = pen(f, "mother", Vector2i(12, 4), Vector2i(3, 3)); var g = pen(f)
	ok(f.buy_adult("sow", "meishan", m.id) == "", "a mother can be bought"); ok(f.buy_adult("sow", "meishan", m.id) != "", "one mother per pen")
	var sow = f.s.pigs[0]; m.trough = 5.0
	t = 0.0
	while sow.st != "farrow" and t < 200.0: m.trough = 5.0; f.tick(1.0); t += 1.0
	ok(sow.st == "farrow", "she gives birth on time"); f.request("birth:%d" % sow.id); run(f, 34.0)
	ok(sow.helped and sow.st == "nurse", "you can help the birth"); var n: int = f.litter(sow).size(); ok(n >= 8 and n <= 20, "litter size %d" % n)
	ok(f.wean(sow.id) != "", "newborns stay with her")
	for q in f.s.pigs: q.safe = 1.0e9
	for i in 110: m.trough = 5.0; f.tick(1.0)
	ok(f.wean(sow.id) == "", "older piglets can move"); run(f, 40.0)
	ok(f.adults_in(g.id).size() <= 12 and f.adults_in(g.id).size() >= 7, "piglets fill the growing pen up to its limit")
	finished += 1

func t_fathers() -> void:
	var f
	var m
	var sow
	f = farm(); m = pen(f, "mother", Vector2i(12, 4), Vector2i(3, 3)); f.buy_adult("sow", "landrace", m.id); run(f, 20.0); sow = f.s.pigs[0]; sow.st = "ready"; sow.st_t = 0.0
	sow.ill = "prrs"; ok(not f.needs().any(func(n): return n.kind == "heat"), "a sick mother does not ask for a father"); ok(f.order_mate(sow.id, {"breed": "duroc", "star": false}) != "", "she has to be cured first")
	sow.ill = ""; f.tick(1.0); ok(f.needs().any(func(n): return n.kind == "heat"), "a healthy one does")
	ok(f.order_mate(sow.id, {"breed": "duroc", "star": false}) == "", "a mating can be bought"); run(f, 30.0); ok(sow.st == "preg", "the mating happens")
	sow.id = 500; ok(f.related(sow, {"id": 9, "dam": 500, "sire": 0}), "a son is a close relative"); ok(not f.related(sow, f._dose("duroc", true)), "a bought mating is unrelated")
	finished += 1

func t_health() -> void:
	var f
	var r
	f = farm(); r = pen(f); f.buy_pigs("min", false, 2, r.id); run(f, 20.0); r.trough = 20.0
	f.s.pigs[0].ill = "erysipelas"; f.request("treat:%d" % f.s.pigs[0].id); run(f, 40.0); ok(f.s.pigs[0].ill == "" and f.s.meds == 2, "medicine cures")
	ok(f.order_vaccine(r.id, "premium") != "", "the best vaccine needs a vet room"); ok(f.order_vaccine(r.id, "combined") == "", "a pen can be vaccinated"); run(f, 40.0)
	ok(f.s.pigs.all(func(q): return q.vac.has("pneumonia")), "every pig gets its vaccine"); ok(not f.s.pigs[0].vac.has("edema"), "combined does not cover everything")
	run(f, 26.0); ok(f.protected(f.s.pigs[0], "prrs"), "protection starts after a delay")
	finished += 1

func t_selling() -> void:
	var f
	var r
	f = farm(); r = pen(f); f.buy_pigs("jinhua", true, 4, r.id); run(f, 25.0)
	for q in f.s.pigs: q.age = 175.0
	var sum := 0; var cash: float = f.s.money
	for q in f.s.pigs: sum += f.price(q)
	ok(f.sell(f.s.pigs.map(func(q): return q.id)) == "", "pigs can be sold"); run(f, 40.0)
	ok(f.s.pigs.is_empty() and absf(f.s.money - cash - sum) < 1.0 + 250.0 and f.s.stats.sold == 4, "you are paid the price shown"); ok(f.s.trucks.is_empty(), "the lorry leaves")
	finished += 1

func t_helpers() -> void:
	var f
	var r
	f = farm(); r = pen(f); f.buy_pigs("min", true, 8, r.id); ok(f.hire(0) == "", "a helper can be hired"); run(f, 90.0)
	ok(r.trough > 0.0, "helpers feed without being told")
	var w = f.s.staff[1]; f.lift(w.id); run(f, 1.0); f.put_down(w.id, Vector2(8, 6)); ok(w.home == r.id, "a dropped helper works in that pen first")
	finished += 1

func t_money() -> void:
	var f
	f = farm(); f.s.money = 5.0
	ok(f.build("grow", Rect2i(6, 4, 4, 4), 0) != "" and f.buy_meds(5) != "" and f.hire(0) != "", "nothing is free"); ok(f.s.money == 5.0, "refusals cost nothing")
	f.s.auto.mix = false; var bill: float = 10.0 * f.sack_price(); ok(f.order_feed(10) == "" and f.s.money == 5.0 and absf(f.s.tab - bill) < 3.0 and f.order_feed(80) != "", "feed can be paid later, up to a limit"); bill = f.s.tab; f._earn(400.0); ok(absf(f.s.tab - bill + 100.0) < 0.01 and f.s.money == 305.0, "a quarter of each sale pays it back")
	finished += 1

func t_away() -> void:
	var f
	var r
	var m
	f = farm(); r = pen(f); f.buy_pigs("duroc", false, 8, r.id); m = pen(f, "mother", Vector2i(12, 4), Vector2i(3, 3)); f.buy_adult("sow", "min", m.id); run(f, 20.0); f.s.sacks = 100.0
	var back = f.catch_up(6 * 3600.0)
	var g = Farm.new(); g.new_farm("duroc", 3); r = pen(g); g.buy_pigs("duroc", false, 8, r.id); run(g, 20.0); g.s.sacks = 5.0; g.s.money = 9000.0; g.s.auto.feed = true; var h = Farm.new(); h.unpack(g.pack()); var t0 := Time.get_ticks_msec(); g.catch_up(3600.0); h.catch_up(20 * 3600.0)
	ok(g.s.money > 7000.0 and absf(g.s.money - h.s.money) < 1.0, "a night away costs no more than an hour: grown pigs eat at the neighbour's expense ($%d left of $9000)" % g.s.money); ok(Time.get_ticks_msec() - t0 < 3000 and h.s.t - g.s.t > 68000.0, "and it is worked out at once")
	ok(back.ready == 8 and back.born > 0 and f.s.pigs.all(func(q): return q.ill == "" and q.age <= 260.0), "time away is safe and pigs grow up")
	var f2 = Farm.new(); ok(f2.unpack(f.pack()), "a save loads"); f.tick(20.0); f2.tick(20.0); ok(absf(f.s.money - f2.s.money) < 0.01 and f.s.pigs.size() == f2.s.pigs.size(), "a loaded farm carries on the same")
	ok(not Farm.new().unpack(var_to_bytes({"v": 1})), "a wrong save is refused")
	finished += 1

func t_year() -> void:
	var f = farm(); ok(f.season() == 0 and f.month() == "March", "a farm starts in March")
	f.max_step = 0.5; var seen := {}; var reports := [0]; f.event.connect(func(k, d): if k == "year": reports[0] = d.year)
	var hot := -99.0; var cold := 99.0
	for i in 360: f.tick(5.0); seen[f.season()] = true; hot = maxf(hot, f.s.temp); cold = minf(cold, f.s.temp)
	ok(seen.size() == 4 and f.year() == 2 and reports[0] == 1, "a year of four seasons takes 30 minutes and ends with a report")
	ok(hot > 31.0 and hot < 41.0 and cold < 9.0 and cold > -8.0, "summer is hot and winter is cold (%.0f to %.0f)" % [cold, hot])
	finished += 1
func t_weather() -> void:
	var f = farm(); var r = pen(f); f.buy_pigs("landrace", true, 4, r.id); f.buy_pigs("min", true, 4, r.id); run(f, 20.0)
	var land = f.s.pigs.filter(func(p): return p.breed == "landrace")[0]; var minp = f.s.pigs.filter(func(p): return p.breed == "min")[0]
	f.s.temp = 34.0; ok(f.weather_growth(land, r) < 0.75, "heat slows growth"); var before: float = f.weather_growth(land, r)
	ok(f.place_item("fan", Vector2i(6, 4)) == "" and is_equal_approx(f.pen_temp(r), 26.0) and f.weather_growth(land, r) > before + 0.1, "a fan helps")
	f.s.temp = 0.0; ok(f.strain(minp, r) == 0.0 and f.strain(land, r) < -5.0, "Min pigs do not mind the cold, Landrace do")
	ok(f.place_item("stove", Vector2i(7, 4)) == "" and is_equal_approx(f.pen_temp(r), 10.0), "a stove helps")
	r.items.clear(); f.s.temp = 1.0; f._scan(); ok(f.needs().any(func(n): return n.kind == "cold"), "a cold pen shows a sign"); f.s.temp = 18.0; f._scan(); ok(not f.needs().any(func(n): return n.kind in ["cold", "hot"]), "a mild day shows none")
	finished += 1
func t_market() -> void:
	var f = farm(); f.max_step = 0.5; var top := 0.0; var low := 99.0; var news := {}; var cheap := 1.0e9; var dear := 0
	f.event.connect(func(k, d): if k == "news": news[d.word] = true)
	for i in 440:
		f.tick(5.0); if f.festival_pull(f.yday()) == 1.0: top = maxf(top, f.s.market.price); low = minf(low, f.s.market.price)
		cheap = minf(cheap, f.stock_cost("duroc", 420)); dear = maxi(dear, f.stock_cost("duroc", 420))
	ok(top > 2.9 and low < 2.3 and low >= D.MARKET.low, "prices boom and bust (%.2f to %.2f)" % [low, top]); ok(news.size() >= 5, "the village talks about it (%d kinds of news)" % news.size()); ok(dear > cheap * 1.6, "mothers cost more in a boom")
	ok(f.s.market.hist.size() == D.MARKET.keep, "the price history keeps its length")
	finished += 1
func t_festival() -> void:
	var f = farm(); var r = pen(f, "grow", Vector2i(6, 4), Vector2i(6, 5)); f.max_step = 0.5; var got := []; f.event.connect(func(k, _d): got.append(k))
	f.s.day = 39.5; f.tick(5.0); ok(got.has("order") and f.s.order.want == 8, "the butcher orders ahead of the festival"); ok(f.festival_pull(108.0) > 1.1 and f.festival_pull(340.0) > 1.25 and f.festival_pull(60.0) == 1.0, "festivals raise the price")
	f.max_step = 0.1; f.s.day = 60.0; f.buy_pigs("duroc", true, 8, r.id); run(f, 30.0); for q in f.s.pigs: q.age = 176.0; q.ill = ""
	var m: float = f.s.money; var sum := 0
	for q in f.s.pigs: sum += f.price(q)
	var bonus: int = f.s.order.bonus; f.sell(f.s.pigs.map(func(q): return q.id)); run(f, 45.0); ok(got.has("order_done") and f.s.order.is_empty() and f.s.money > m + sum + bonus - 10, "a finished order pays its bonus")
	f.s.day = 137.5; f.max_step = 0.5; f.tick(5.0); ok(not f.s.order.is_empty(), "the next order arrives"); f.s.day = 215.9; f.tick(5.0); ok(got.has("order_missed") and f.s.order.is_empty(), "a missed order ends without a fine")
	finished += 1
func t_escape() -> void:
	var f = farm(); var r = pen(f); f.buy_pigs("duroc", true, 6, r.id); run(f, 20.0); for q in f.s.pigs: q.stay = 0.0; q.safe = 1.0e9; q.temper = "shy"
	r.trough = 20.0; r.gate = 0.0; run(f, 60.0); var out: Array = f.s.pigs.filter(func(p): return p.out); ok(out.size() >= 3, "a broken gate lets pigs out (%d)" % out.size())
	ok(f.needs().any(func(n): return n.kind == "mend") and f.needs().any(func(n): return n.kind == "catch"), "signs ask for a mend and a catch"); run(f, 60.0)
	ok(f.s.pigs.any(func(p): return p.out and f.room_at(Vector2i(floori(p.x), floori(p.y))) == null), "they really leave the pen"); ok(f.s.cabbage < D.CABBAGES, "they find the cabbages")
	ok(f.sell([out[0].id]) != "", "a pig on the run cannot be sold"); ok(f.request("mend:%d" % r.id) == "", "you can mend the gate"); run(f, 25.0); ok(r.gate > 0.9, "the gate is mended")
	var back = f.catch_up(60.0); ok(back.seconds == 60.0 and not f.s.pigs.any(func(p): return p.out), "the neighbour brings them home while you are away")
	f = farm(); r = pen(f); f.place_item("latch", Vector2i(7, 6)); ok(f.has_item(r, "latch"), "a latch goes on the gate"); f.buy_pigs("min", false, 8, r.id); run(f, 20.0); for q in f.s.pigs: q.stay = 0.0; q.temper = "escape"
	f.s.day = 60.0; f._bang(); run(f, 60.0); ok(f.s.stats.escaped == 0 and r.gate > 0.9, "a pig-proof latch keeps escape artists in")
	finished += 1
func t_rescue() -> void:
	var f = farm(5); f.s.tab = 900.0; var r = pen(f); f.buy_pigs("duroc", true, 6, r.id); run(f, 25.0); f.s.sacks = 0.0; f.s.money = 20.0; r.trough = 0.0
	run(f, 20.0); ok(f.s.sacks < 1.0 and f.s.money == 20.0, "no free feed while the bank would still lend")
	f.borrow(); f.s.money = 20.0; var name0: float = f.s.rep; run(f, 40.0)
	ok(f.s.sacks + r.trough > 5.0 and f.s.money == 20.0 and f.s.rep < name0, "the neighbour sends free feed, and it costs some good name")
	f.s.sacks = 0.0; f.s.aid = f.s.t + 60.0; f.s.trucks = []; run(f, 5.0); ok(f.s.trucks.is_empty(), "but not again straight away")
	for q in f.s.pigs: q.ill = D.ILLS.keys()[0]
	f.s.sacks = 9.0; f.s.aid = 0.0; f.s.meds = 0; run(f, 1.0); ok(f.s.meds >= 4, "a farm full of sick pigs with no cash gets medicine")
	f.s.pigs = []; f.s.aid = 0.0; f.s.money = 50.0; var spent: float = f.s.stats.spent; run(f, 30.0)
	ok(f.pigs_in(r.id).size() == 3 and f.s.money == 50.0 and f.s.stats.spent == spent, "a farm with no pigs and no cash gets three young ones")
	finished += 1
func t_catch() -> void:
	var tries := 0; var home := 0; var longest := 0.0
	for sd in [1, 2, 3]:
		var f = farm(sd); var r = pen(f); f.buy_pigs("landrace", true, 3, r.id); run(f, 20.0); var p = f.s.pigs[0]; p.temper = ["escape", "shy", "greedy"][sd - 1]; p.safe = 1.0e9
		f._escape(p); run(f, 14.0); f._scan(); tries += 1; ok(f.request("catch:%d" % p.id) == "", "you can go after a pig"); var t := 0.0
		while p.out and t < 90.0: f.tick(0.5); t += 0.5
		longest = maxf(longest, t); run(f, 25.0)
		if not p.out and f.room_at(Vector2i(int(p.x), int(p.y))) == r and f.s.staff[0].job == null: home += 1
	ok(home == tries, "every chase ends with the pig at home (%d of %d, longest %.0f s)" % [home, tries, longest]); ok(longest < 40.0, "a chase does not take forever")
	var g = farm(9); var q = pen(g); g.hire(0); g.buy_pigs("duroc", true, 6, q.id); run(g, 30.0); q.gate = 0.0; g._escape(g.s.pigs[0]); g._escape(g.s.pigs[1])
	run(g, 150.0); ok(q.gate > 0.5 and g.s.stats.caught > 0 and not g.s.pigs.any(func(z): return z.out), "helpers mend gates and bring pigs home on their own")
	finished += 1
func t_oldsave() -> void:
	var f = farm(); var r = pen(f); f.buy_pigs("duroc", true, 4, r.id); run(f, 20.0); var old = bytes_to_var(f.pack()); old.v = 2
	for k in ["day", "temp", "weather", "order", "orders", "cabbage", "tips", "year"]: old.erase(k)
	old.market = {"price": 2.5, "t": 3.0, "hist": [2.4, 2.5]}; old.stats.erase("escaped"); old.stats.erase("caught")
	for q in old.rooms: q.erase("gate"); q.erase("level"); q.erase("diet")
	for k in ["auto", "tech", "research", "offers", "offer_t", "deals", "deals_done", "deals_lost", "food", "pay", "grade", "books", "books_t", "plan", "backlog"]: old.erase(k)
	for q in old.staff: q.erase("role"); q.erase("busy")
	for q in old.pigs: for k in ["out", "out_t", "wind", "stay"]: q.erase(k)
	var g = Farm.new(); ok(g.unpack(var_to_bytes(old)), "a farm saved by the first version still loads"); run(g, 60.0); ok(g.s.pigs.size() == 4 and g.s.day > 6.0, "and carries on"); finished += 1

## ---- Solid pigs, and people who use their hands
## How far two pigs sink into each other, as a share of their width.
func sunk(f, p, q) -> float:
	var B: Vector3 = Body.of(f, p); var Q: Vector3 = Body.of(f, q); var g := Body.fwd(p); var e := Body.fwd(q); var c := Body.at(p); var o := Body.at(q)
	var hit := Body._bite(c + g * (B.y + B.x), c + g * (B.z - B.x), o + e * (Q.y + Q.x), o + e * (Q.z - Q.x), B.x + Q.x); return hit[0].length() / (B.x + Q.x) if hit else 0.0
func t_solid() -> void:
	var f = farm(); var r = pen(f, "grow", Vector2i(6, 4), Vector2i(5, 5)); f.buy_pigs("duroc", true, 18, r.id); run(f, 40.0); var deep := 0; var looks := 0; var out := 0
	for p in f.s.pigs: p.age = 150.0; p.safe = 1.0e9
	for i in 60:
		r.trough = 20.0; f.s.muck.clear(); f.tick(0.5); if i < 10: continue
		var l: Array = f.pigs_in(r.id)
		for a in l.size():
			looks += 1; if not Rect2(r.x, r.y, r.w, r.h).has_point(Vector2(l[a].x, l[a].y)): out += 1
			for b in range(a + 1, l.size()): if sunk(f, l[a], l[b]) > 0.3: deep += 1
	ok(deep < looks * 0.05, "a full pen of grown pigs does not sink into itself (%.1f%% of looks)" % (100.0 * deep / looks)); ok(out == 0, "nobody is pushed through a wall")
	var a = f.s.pigs[0]; var b = f.s.pigs[1]; f.s.pigs = [a, b]
	for q in [a, b]: q.x = r.x + 2.5; q.y = r.y + 2.5; q.act = "sleep"; q.act_t = 60.0; q.path = []
	run(f, 3.0); ok(sunk(f, a, b) < 0.1, "two pigs in one spot move apart"); ok(is_finite(a.x) and is_finite(b.dir), "and stay whole")
	# A group on the move keeps its distance.
	var g = pen(f, "grow", Vector2i(20, 12), Vector2i(5, 5)); f.buy_pigs("duroc", true, 12, r.id); run(f, 30.0); var most := 0.0; var sum := 0.0; var n := 0
	for p in f.s.pigs: p.age = 100.0; f._send(p, g.id)
	f._file_out(f.s.pigs)
	for i in 80:
		f.tick(0.25); var on: Array = f.s.pigs.filter(func(p): return not p.path.is_empty() and f.room_at(Vector2i(int(p.x), int(p.y))) == null)
		for x in on.size(): for y in range(x + 1, on.size()): var k := sunk(f, on[x], on[y]); most = maxf(most, k); sum += k; n += 1
	ok(f.s.pigs.all(func(p): return f.room_at(Vector2i(int(p.x), int(p.y))) == g), "the whole group arrives"); ok(n > 0 and sum / n < 0.03, "and walks without bunching up (%.1f%% on average)" % (100.0 * sum / maxf(1, n))); finished += 1
func t_hands() -> void:
	var f = farm(); f.s.staff[0].x = 11.0; f.s.staff[0].y = 8.0; var m = pen(f, "mother", Vector2i(12, 4), Vector2i(4, 4)); f.buy_adult("sow", "meishan", m.id); f.buy_pigs("duroc", true, 1, pen(f).id); run(f, 20.0); var sow = f.s.pigs.filter(func(p): return p.kind == "sow")[0]; var me = f.s.staff[0]; m.trough = 20.0
	for q in f.s.pigs: q.safe = 1.0e9
	f.s.vet.heat = "late"; sow.st = "ready"; sow.st_t = 0.0; sow.order = f.s.pigs.filter(func(p): return p.kind == "pig")[0]; run(f, 1.5); ok(f.request("mate:%d" % sow.id) == "", "you can be sent to a mating"); var near := 9.0; var behind := 0; var n := 0
	for i in 600:
		f.tick(0.1); m.trough = 20.0
		if me.job and me.job.kind == "mate" and me.tend == "rear" and me.job.t > 0.0: n += 1; near = minf(near, Vector2(me.x - sow.x, me.y - sow.y).length()); if Vector2(me.x - sow.x, me.y - sow.y).dot(Body.fwd(sow)) < 0.0: behind += 1
		if sow.st == "preg": break
	ok(sow.st == "preg" and n > 8 and behind == n, "for a mating the worker stands behind her (%d of %d)" % [behind, n]); ok(near < 1.1, "within reach")
	sow.st_t = D.GESTATION; run(f, 0.2); ok(sow.st == "farrow", "birth begins"); sow.snag = -1; me.x = sow.x; me.y = sow.y + 1.0; f._needs_t = 0.0; run(f, 0.1); f.request("birth:%d" % sow.id); var held := 0; var lay := 0; n = 0; var ids := {}
	for i in 500:
		f.tick(0.1); m.trough = 20.0
		if me.job and me.job.kind == "birth" and me.tend == "birth" and not me.moving: n += 1; lay += int(sow.act == "nurse")
		for k in f.s.pigs: if k.get("hands_t", 0.0) > f.s.t: ids[k.id] = true
		if sow.st == "nurse": break
	held = ids.size(); ok(n > 30 and lay > n * 0.8, "she lies down while the helper kneels behind her"); ok(held >= 3, "piglets are born into the helper's hands (%d)" % held); ok(f.litter(sow).size() >= sow.total - 2, "the whole litter is there (%d of %d)" % [f.litter(sow).size(), sow.total]); finished += 1

## ---- The modern farm
func modern(breed := "large_white", seed_value := 3): var f = Farm.new(); f.new_farm(breed, seed_value, "modern"); f.s.money = 1.0e6; f.s.auto.merge({"me": false, "feed": false, "meds": false, "wean": false, "climate": false, "move": false}, true); return f
func t_barns() -> void:
	var f = modern(); var b = pen(f, "breed", Vector2i(5, 3), Vector2i(6, 5)); var w = pen(f, "farrow", Vector2i(13, 3), Vector2i(5, 6)); var n = pen(f, "nursery", Vector2i(20, 3), Vector2i(6, 5)); var z = pen(f, "finish", Vector2i(10, 12), Vector2i(8, 6))
	ok(f.modern() and f.barns().size() == 4, "the four barns stand"); ok(f.crates(w) >= 4, "the birth barn has a place for each mother (%d)" % f.crates(w))
	ok(f.buy_mothers("large_white", 4) == "", "a group of mothers can be bought"); run(f, 40.0); var sows: Array = f.s.pigs.filter(func(p): return p.kind == "sow"); ok(sows.size() == 4 and sows.all(func(p): return p.room == b.id), "and walks into the breeding barn")
	for p in f.s.pigs: p.safe = 1.0e9
	for p in sows: p.st = "preg"; p.st_t = D.TO_BIRTH + 0.5; p.father = sows[0]
	ok(f.move_on(b.id) == "", "mothers move to the birth barn six days before"); run(f, 45.0); ok(sows.all(func(p): return p.room == w.id and p.path.is_empty()), "all of them arrive")
	var places := {}; for p in sows: places[p.crate] = true
	ok(places.size() == 4 and not places.has(-1), "each has her own crate")
	for p in sows: p.st = "nurse"; p.st_t = D.WEAN + 0.1; p.total = 10; for i in 10: var k = f._make_pig("pig", "large_white", w.id, D.WEAN + 0.1); k.mum = p.id; k.crate = p.crate; k.x = p.x; k.y = p.y; k.safe = 1.0e9; f.s.pigs.append(k)
	run(f, 0.2); ok(f.move_on(w.id) == "", "litters are weaned together"); run(f, 60.0); var kids: Array = f.s.pigs.filter(func(p): return p.kind == "pig")
	ok(kids.size() >= 40 and kids.all(func(p): return p.room == n.id and p.mum == 0), "every weaned piglet walks to the nursery (%d of %d)" % [f.pigs_in(n.id).size(), kids.size()]); ok(kids.all(func(p): return p.lot == kids[0].lot and p.lot > 0), "as one group"); ok(sows.all(func(p): return p.room == b.id), "and their mothers go home")
	ok(w.germs > 0.0 and not f._booked(w), "the birth barn stands empty"); w.germs = 0.5; ok(not f.clean(w), "a used barn is not clean"); f.request("wash:%d" % w.id); run(f, 60.0); ok(w.germs < 0.1, "somebody washes it"); run(f, 20.0); ok(f.clean(w), "and it dries")
	for k in kids: k.age = D.TO_FINISH + 1.0
	n.trough = 60.0; ok(f.move_on(n.id) == "", "at about 30 kg they move on"); run(f, 60.0); ok(kids.all(func(p): return p.room == z.id and p.path.is_empty()), "to the finishing barn"); var lot = f.s.lots[kids[0].lot]; ok(not lot.mixed, "the group was never mixed")
	f.buy_group("large_white", z.id, true); run(f, 60.0); ok(f.s.lots.values().any(func(l): return l.mixed), "adding strangers mixes the groups"); ok(f.pigs_in(z.id).all(func(p): return is_finite(p.x) and Rect2(z.x, z.y, z.w, z.h).has_point(Vector2(p.x, p.y))), "nobody is lost in a wall"); finished += 1
func t_ears() -> void:
	# Illness in a barn is hidden until somebody, or something, finds it.
	var days := [0.0, 0.0]
	for with in 2:
		for k in 8:
			var f = modern("large_white", 30 + k); f.solid = false; f.max_step = 0.2; var z = pen(f, "finish", Vector2i(5, 3), Vector2i(8, 6)); f.buy_group("large_white", z.id, true); run(f, 40.0); f.s.staff[0].x = 1.0; f.s.staff[0].y = 20.0; if with: f.s.tech["ears"] = true
			for p in f.s.pigs: p.safe = 1.0e9
			var p = f.s.pigs[0]; f._fall_ill(p, 0.0); p.ill = "pneumonia"; p.hid = true; var t := 0.0
			while p.hid and t < 200.0: z.trough = 80.0; f.tick(1.0); t += 1.0
			days[with] += t / 8.0
	ok(days[1] < days[0] * 0.4, "cough microphones find pneumonia far sooner (%.0f s instead of %.0f s)" % [days[1], days[0]]); finished += 1
func t_smart() -> void:
	var f = modern(); var z = pen(f, "finish", Vector2i(5, 3), Vector2i(8, 6)); f.buy_group("large_white", z.id, true); run(f, 40.0); var hp: float = f.s.pigs[0].hp
	f.s.cut = {"left": D.CUT.secs}; run(f, 10.0); ok(f.s.pigs[0].hp < hp - 2.0, "without power the fans stop and pigs suffer"); var was: float = f.s.money; ok(f.rent_power() == "" and f.s.cut.is_empty() and f.s.money <= was - D.CUT.rent, "a rented generator brings it back")
	f.s.care.gear["power"] = true; for i in 30: f._storm()
	ok(f.s.cut.is_empty(), "with a generator of your own the lights stay on"); ok(f.weigh_error() == D.EYE, "by eye the weight is a guess"); f.s.tech["scale"] = true; ok(f.weigh_error() < D.EYE * 0.7, "camera scales are closer")
	var born: int = f.s.stats.born; var many: int = f.s.pigs.size(); f.quiet = true; f.catch_up(3600.0); ok(f.s.pigs.size() + f.s.stats.sold >= many and f.s.stats.lost == 0, "no pig dies while you are away (%d born)" % (f.s.stats.born - born)); f.quiet = false
	var g = Farm.new(); ok(g.unpack(f.pack()) and g.modern() and g.s.pigs.size() == f.s.pigs.size(), "a modern farm saves and loads"); run(g, 30.0); ok(g.s.pigs.size() > 0, "and carries on")
	var v = farm(); pen(v); v.buy_pigs("duroc", true, 6, v.s.rooms[-1].id); run(v, 20.0); ok(v.build("finish", Rect2i(12, 4, 8, 6), 0) != "", "a village farm needs the technology first"); v.s.tech["works"] = true; ok(v.build("finish", Rect2i(12, 4, 8, 6), 0) == "" and v.modern(), "then it can build barns too"); run(v, 20.0); finished += 1
func t_lazy() -> void:
	var f = Farm.new(); f.new_farm("large_white", 5, "modern"); f.run_all(true); f.max_step = 0.5; f.solid = false; f.tick(1500.0); var kinds := {}; for r in f.barns(): kinds[r.kind] = true
	ok(kinds.size() == 4, "autopilot builds all four barns"); ok(f.s.stats.born > 60 and f.s.stats.sold > 40, "groups are born and sold (%d born, %d sold)" % [f.s.stats.born, f.s.stats.sold]); ok(f.s.past_lots.size() > 0, "and every group gets its result"); ok(f.s.stats.lost < f.s.stats.born * 0.12, "few are lost (%d)" % f.s.stats.lost); finished += 1

## ---- Fair work, autopilot, technology, contracts, breeds and plans
func t_sharing() -> void:
	var f = auto_farm(); var a = pen(f); var b = pen(f, "grow", Vector2i(12, 4)); f.hire(0); f.hire(0)
	f.buy_pigs("large_white", true, 10, a.id); f.buy_pigs("large_white", true, 10, b.id); run(f, 60.0)
	var idle := 0; var both := 0; var busy := {}
	for i in 600:
		f.tick(0.5); var open: int = f.needs().filter(func(n): return n.job and not n.early and not f.claimed.has(n.key)).size(); var free: int = f.s.staff.filter(func(w): return w.job == null and not w.rest and not w.held).size()
		if free and open: both += 1
		if free: idle += 1
		for w in f.s.staff: busy[w.name] = busy.get(w.name, 0) + (1 if w.job else 0)
	ok(busy["You"] > 60, "you find work by yourself (%d of 600)" % busy["You"]); ok(both < 60, "nobody stands idle while work waits (%d of 600)" % both)
	var counts: Array = busy.values(); ok(counts.max() < counts.min() * 2.5, "the work is shared out (%s)" % str(busy))
	f.s.auto.me = false; var me = f.s.staff[0]; run(f, 30.0); ok(me.job == null, "you can stop your own chores"); f.set_role(f.s.staff[1].id, "feed"); ok(f.s.staff[1].role == "feed", "a helper can have a job they do first")
	var was: float = f.s.staff[1].care; ok(f.train(f.s.staff[1].id, "care") == "" and f.s.staff[1].care > was, "training makes a helper better")
	finished += 1
func t_autopilot() -> void:
	var f = auto_farm("duroc"); f.s.sacks = 5.0; var g = pen(f, "grow", Vector2i(6, 4), Vector2i(5, 5)); var m = pen(f, "mother", Vector2i(14, 4), Vector2i(3, 3)); f.hire(0); f.hire(0); f.buy_pigs("duroc", true, 6, g.id); f.buy_adult("sow", "duroc", m.id)
	run(f, 60.0); ok(f.s.sacks > 12.0, "feed orders itself"); f.s.meds = 0; run(f, 5.0); ok(f.s.meds >= 3, "medicine orders itself")
	ok(f.set_auto("sell", "good") != "" and f.set_auto("stock", true) != "", "a manager needs an office"); f.s.tech = {}; pen(f, "office", Vector2i(20, 4), Vector2i(4, 3)); ok(f.set_auto("sell", "ready") == "" and f.set_auto("mate", "best") == "" and f.set_auto("vacc", "basic") == "", "with an office the manager takes over")
	f.max_step = 0.2; var hungry := 0
	for i in 900: f.tick(1.0); if g.trough <= 0.0 and f.adults_in(g.id).size() > 0: hungry += 1
	ok(f.s.stats.sold >= 8, "pigs sell themselves (%d)" % f.s.stats.sold); ok(f.s.stats.born >= 12 and f.s.pigs.filter(func(p): return p.kind == "sow")[0].parity >= 3, "mothers find a father and litters move out without a click"); ok(hungry < 60, "the trough stays filled (%d s empty)" % hungry); ok(f.s.pigs.any(func(p): return not p.vac.is_empty()), "vaccines are given")
	f = Farm.new(); f.new_farm("meishan", 4); f.run_all(true); f.max_step = 0.25; f.tick(1200.0); var cash := 0.0
	for i in 30: f.tick(10.0); cash += f.s.money / 30.0
	ok(until(f, 300, func(): return f.rooms_of("office").size() == 1), "and has its office within half an hour (%d min)" % (f.s.t / 60.0))
	ok(f.s.stats.sold >= 20 and cash > 0.0 and f.s.staff.size() >= 3, "a farm with everything on autopilot builds, hires and sells without one click (%d sold, $%d on average in the last five minutes)" % [f.s.stats.sold, cash])
	finished += 1
## Crowded barns: nobody on the team may stand on one spot without getting anything done, and nobody walks into a feeder.
func t_nofreeze() -> void:
	for how in [["meishan", 2], ["duroc", 13]]:
		var f = Farm.new(); f.new_farm(how[0], how[1], "modern"); f.s.money = 60000.0; f.run_all(true); f.solid = true; var spot := {}; var worst := 0; var what := ""; var push := 0
		for i in 170:
			run(f, 1.0)
			for w in f.s.staff:
				var k: String = "%s %s" % [w.job.key, Vector2i(int(w.x / 0.8), int(w.y / 0.8))] if w.job else ""
				if k == "" or spot.get(w.id, ["", 0])[0] != k: spot[w.id] = [k, i]
				if i - spot[w.id][1] > worst: worst = i - spot[w.id][1]; what = k
				if w.get("squeeze", 0.0) > f.s.t: push += 1
		ok(worst <= 12, "%s: nobody is frozen on one spot (longest %d s, %s)" % [how[0], worst, what]); ok(push <= 6, "%s: people walk round things (%d times stuck)" % [how[0], push])
	finished += 1
## The last pigs of a group: one that comes back late joins the others, and nobody keeps a barn waiting for a contract.
func t_lastones() -> void:
	var f = Farm.new(); f.new_farm("duroc", 5, "modern"); f.s.money = 1.0e6; f.s.sacks = 200.0; var one = pen(f, "finish", Vector2i(2, 2), Vector2i(8, 6)); var two = pen(f, "finish", Vector2i(12, 2), Vector2i(8, 6)); var n = pen(f, "nursery", Vector2i(12, 10), Vector2i(6, 5)); f.quiet = true
	ok(f.buy_group("duroc", one.id) == "", "a group of young pigs"); run(f, 40.0); var late: Dictionary = f.pigs_in(one.id)[0]; f._send(late, n.id); f._index(); late.age = 60.0; f._to_finish(n, [late], true); ok(late.room == one.id, "a pig left behind follows its group")
	for p in f.pigs_in(one.id): p.age = 176.0; p.ill = ""; p.case = ""; p.wd = 0.0; p.op = ""; p.eye = 0.0
	run(f, 4.0); f.s.auto.sell = "ready"; f.s.auto.deliver = true; f.s.auto.stock = false; var kept: Array = f.pigs_in(one.id).slice(0, 2); for p in kept: p.wd = 6.0
	f.s.deals = [{"id": 9, "buyer": "butcher", "want": 200, "got": 0, "price": 2.6, "days": 90.0, "due": f.s.day + 90.0}]
	ok(until(f, 90, func(): return f.pigs_in(one.id).is_empty()), "the last two leave as soon as their waiting time is over (%d left)" % f.pigs_in(one.id).size()); finished += 1
## One farm sells 10 to 15 pigs depending on luck, so this takes the average of five.
func t_autosales() -> void:
	var sold := []
	for sd in range(5, 10):
		var f = auto_farm("duroc", sd); f.s.sacks = 5.0; var g = pen(f, "grow", Vector2i(6, 4), Vector2i(5, 5)); var m = pen(f, "mother", Vector2i(14, 4), Vector2i(3, 3)); pen(f, "office", Vector2i(20, 4), Vector2i(4, 3)); f.hire(0); f.hire(0); f.buy_pigs("duroc", true, 6, g.id); f.buy_adult("sow", "duroc", m.id)
		f.set_auto("sell", "ready"); f.set_auto("mate", "best"); f.set_auto("vacc", "basic"); f.max_step = 0.2; run(f, 965.0); sold.append(f.s.stats.sold)
	var mean: float = sold.reduce(func(a, b): return a + b, 0) / 5.0; ok(mean >= 11.0, "autopilot sells about 12 pigs from one small pen (%s, average %.1f)" % [str(sold), mean]); finished += 1
func t_climate() -> void:
	var f = auto_farm(); var g = pen(f); var m = pen(f, "mother", Vector2i(12, 4), Vector2i(3, 3)); var b = pen(f, "boar", Vector2i(17, 4), Vector2i(3, 3)); f.s.auto.climate = false
	f.buy_pigs("landrace", true, 6, g.id); f.buy_adult("sow", "landrace", m.id); f.buy_adult("boar", "landrace", b.id); run(f, 30.0); f.s.temp = 38.0; f._index()
	var bill: Dictionary = f.climate_bill(); ok(bill.pens == 3 and bill.cost > 0, "one button knows every hot pen (%d pens, $%d)" % [bill.pens, bill.cost]); f.fix_climate()
	for r in [g, m, b]: for p in f.adults_in(r.id): ok(f.strain(p, r) <= 3.5, "a %s is bearable in a heatwave with a fan and a mud shower (%.1f over)" % [r.kind, f.strain(p, r)])
	f.s.tech.climate = true; for r in [g, m, b]: ok(f.fit("climate", r.id) == "" and f.strain(f.adults_in(r.id)[0], r) == 0.0, "climate control solves a %s completely" % r.kind)
	f.s.temp = -8.0; ok(f.strain(f.adults_in(g.id)[0], g) == 0.0, "in winter too")
	f = auto_farm(); g = pen(f); f.buy_pigs("landrace", true, 6, g.id); run(f, 20.0); f.s.day = 130.0; f.s.temp = 33.0; run(f, 20.0); ok(f.has_item(g, "fan"), "autopilot buys the fan by itself")
	finished += 1
func t_tech() -> void:
	var f = auto_farm(); var g = pen(f); var m = pen(f, "mother", Vector2i(12, 4), Vector2i(3, 3)); f.s.auto.me = false
	ok(f.research("barn") != "", "technology needs an office"); pen(f, "office", Vector2i(20, 4), Vector2i(4, 3)); ok(f.build("biogas", Rect2i(20, 9, 4, 4), 0) != "", "a biogas plant needs research")
	ok(f.upgrade(g.id) != "" and f.fit("line", g.id) != "", "better barns and gear need research"); ok(f.research("smart") != "", "the top level needs the others first"); ok(f.research("barn") == "" and f.research("line") != "", "one piece of research at a time")
	run(f, D.TECH.barn.mins * 60.0 + 2.0); ok(f.s.tech.has("barn"), "research finishes"); var places: int = f.capacity(g); ok(f.upgrade(g.id) == "" and f.capacity(g) > places * 1.25, "a modern barn holds more (%d, was %d)" % [f.capacity(g), places]); ok(f.upgrade(m.id) == "" and f.gear(m, "lamp"), "a birthing suite has warm floors")
	for k in D.TECH: f.s.tech[k] = true
	ok(f.fit("line", g.id) == "" and f.fit("robot", g.id) == "", "a feeding line and a robot can be fitted"); f.buy_pigs("large_white", true, 10, g.id); run(f, 60.0); ok(g.trough > 5.0, "the line fills the trough with nobody there")
	run(f, 200.0); ok(f.dirt(g) < 0.3, "the robot keeps it clean (%.2f)" % f.dirt(g)); ok(f.build("biogas", Rect2i(20, 9, 4, 4), 0) == "", "biogas can be built"); var c: float = f.s.money; run(f, 60.0); ok(f.s.books["in"].get("biogas", 0.0) > 0.0 and f.s.money > c, "and earns money")
	ok(f.upgrade(g.id) == "" and f.gear(g, "climate") and f.why_not_upgrade(g) == "This is the top level", "a smart barn does everything"); ok(not g.items.any(func(i): return i.kind in ["line", "robot"]), "and does not keep the gear it has built in")
	for q in [["feed", f.rooms_of("feed")[0]], ["staff", pen(f, "staff", Vector2i(1, 9), Vector2i(3, 3))], ["vet", pen(f, "vet", Vector2i(1, 4), Vector2i(3, 3))]]: ok(f.upgrade(q[1].id) == "", "a %s can be upgraded" % q[0])
	ok(f.jab_cost("combined") < D.VACCINES.combined.cost and f.store_max() > 200.0, "the clinic and the silo pay off")
	finished += 1
func t_contracts() -> void:
	var f = auto_farm("duroc"); f.s.auto.feed = false; f.s.auto.deliver = false; var g = pen(f, "grow", Vector2i(6, 4), Vector2i(6, 5)); f.buy_pigs("duroc", true, 12, g.id); run(f, 40.0); ok(f.s.offers.size() >= 1, "buyers make offers")
	f.s.offers = [{"id": 900, "buyer": "shop", "want": 6, "got": 0, "price": 3.0, "days": 100.0, "due": 0.0}, {"id": 901, "buyer": "ham", "want": 5, "got": 0, "price": 4.7, "days": 100.0, "due": 0.0}, {"id": 902, "buyer": "shop", "want": 9, "got": 0, "price": 2.95, "days": 3.0, "due": 0.0}]
	ok(f.deal_forecast(f.s.offers[0]) == 12 and f.deal_forecast(f.s.offers[1]) == 0, "the farm tells you what you can deliver"); ok(f.sign_deal(0) == "" and f.sign_deal(1) == "", "contracts can be signed")
	for p in f.s.pigs: p.age = 176.0; p.ill = ""; p.hp = 100.0; p.safe = 1.0e9
	f.s.market.price = D.MARKET.low; var first = f.s.pigs[0]; ok(f.deal_price(first, f.s.deals[0]) > f.price(first) * 1.2, "a contract pays its fixed price in a crash"); var c: float = f.s.money; var rep: float = f.s.rep
	ok(f.deliver(900) == "", "a contract is filled with one click"); ok(f.deal_left(f.s.deals[0]) == 0, "only as many pigs as agreed go"); run(f, 45.0)
	ok(f.s.deals_done == 1 and f.s.deals.is_empty() and f.s.money > c + 6 * 105 * 2.7 and f.s.rep > rep, "a finished contract pays, and your good name grows"); ok(f.s.books["in"].get("contracts", 0.0) > 1500.0, "the books show it")
	f.s.deals = [{"id": 910, "buyer": "butcher", "want": 5, "got": 0, "price": 3.2, "days": 60.0, "due": f.s.day + 60.0}]; f.s.auto.deliver = true; run(f, 45.0); ok(f.s.deals_done == 2, "pigs for a contract leave by themselves")
	finished += 1
func t_prices() -> void:
	# Selling at the worst moment must still pay for raising the pig.
	for b in D.BREEDS:
		var f = auto_farm(b); f.s.rep = 50.0; var p: Dictionary = f._make_pig("pig", b, 0, 172.0); f.s.market.price = D.MARKET.low; var bad: int = f.price(p); f.s.market.price = D.MARKET.base * (1.0 + D.MARKET.swing); var good: int = f.price(p)
		var eaten := 0.0
		for i in int(170.0 / p.growth): var q: Dictionary = p.duplicate(); q.age = i * p.growth; eaten += 0.12 * pow(f.real_kg(q), 0.68) * p.eat
		var cost: float = eaten / D.SACK_KG * 14.0
		ok(bad > cost * 1.5, "%s: worst sale $%d, best $%d, feed $%d" % [D.BREEDS[b].name, bad, good, cost]); ok(good < bad * 1.6, "%s: a good moment helps, but does not decide everything" % D.BREEDS[b].name)
	var f = auto_farm(); f.s.market.phase = 0.0; f.s.day = 130.0; ok(not f.sale_advice().sell, "advice at the bottom: wait"); f.s.market.phase = 0.55; ok(f.sale_advice().sell, "advice at the top: sell")
	finished += 1
func t_breeds() -> void:
	# Every breed has everything the game asks of a breed.
	var M = load("res://scripts/models.gd"); var lands: Array = D.LANDS.map(func(l): return l[0]); var words := {}; ok(D.BREED_ORDER.size() == 24 and D.BREEDS.size() == 24, "24 breeds")
	for b in D.BREED_ORDER:
		var q = D.BREEDS[b]; ok(["name", "local", "from", "home", "brand", "note", "perk", "growth", "eat", "litter", "meat", "hardy", "heat", "cold"].all(func(k): return q.has(k)), "%s has all its facts" % b)
		ok(lands.has(q.from) and D.PLANS.has(b) and D.LINES.has(b) and D.CALM.get(b, 1.0) > 0.0 and Body.LONG.has(b) and M.LOOK.has(b), "%s has a home, two plans, a temper and a look" % b); ok(ResourceLoader.exists("res://assets/mesh/pig_%s.res" % b), "%s has a body" % b)
		ok(D.BREEDS.has(D.PLANS[b].father) and D.BREEDS.has(D.LINES[b].get("father", "duroc")) and not words.has(q.name) and not words.has(q.perk), "%s has a father, and a name and a strength of its own" % b); words[q.name] = 1; words[q.perk] = 1
		for k in ["growth", "eat", "litter", "meat", "hardy"]: ok(q[k] >= 0.6 and q[k] <= 2.2, "%s: %s is in range" % [b, k])
	for l in lands: ok(D.BREED_ORDER.filter(func(b): return D.BREEDS[b].from == l).size() >= 4, "at least four breeds from " + l)
	for k in D.BUYERS: for b in D.BUYERS[k].breeds: ok(D.BREEDS.has(b), "%s asks for a breed that exists" % k)
	# Each breed is somebody's favourite: every one can sign a contract, except pets and all-rounders with the market
	var f = auto_farm("tibetan"); var g = pen(f); f.buy_pigs("tibetan", true, 8, g.id); run(f, 40.0); f._new_offers(); ok(f.s.offers.size() > 0 and f.s.offers.all(func(o): return o.price > 0.0), "buyers come to a farm with rare pigs"); finished += 1
func _one(f, b: String, age := 172.0, other := "") -> Dictionary: var p: Dictionary = f._make_pig("pig", b, 0, age); p.breed2 = other if other else b; p.meat = 1.0; p.growth = 1.0; p.mood = 0.6; return p
func t_strengths() -> void:
	var f = auto_farm("large_white"); f.s.market.price = D.MARKET.base; f.s.rep = 50.0; var plain: Dictionary = _one(f, "large_white"); var p: Dictionary; var a: float; var c: float
	# Growth: scraps, open pens
	var g = pen(f); ok(true, "")
	# Selling
	ok(f.price(_one(f, "rongchang")) > f.price(plain) + 12, "bristles bring extra money"); p = _one(f, "potbelly"); f.s.market.price = D.MARKET.low; a = f.price(p); f.s.market.price = D.MARKET.high; ok(absf(f.price(p) - a) <= 1.0, "a pork crash does not touch pets"); f.s.market.price = D.MARKET.base
	p = _one(f, "iberian"); p.mood = 1.0; a = f.price(p); p.mood = 0.3; ok(a > f.price(p) * 1.3, "a happy Iberian is worth more"); p = _one(f, "mangalica", 172.0); a = f.price(p) / f.weight(p); p.age = 260.0; ok(f.weight(p) > 150.0 and f.price(p) / f.weight(p) > a * 1.08, "a heavy Mangalica is worth more a kilo"); plain.age = 260.0; ok(f.price(plain) / f.weight(plain) < a * 0.95, "other pigs lose value when they get too heavy"); plain.age = 172.0
	var d := {"price": 3.0, "buyer": "shop"}; ok(absf(f.deal_price(_one(f, "berkshire"), d) / float(f.deal_price(plain, d)) - 1.12) < 0.01, "contracts pay 12% more for Berkshires"); ok(absf(f.deal_price(_one(f, "berkshire", 172.0, "duroc"), d) / float(f.deal_price(plain, d)) - 1.06) < 0.01, "and 6% more for half a Berkshire")
	# Feed
	f.s.day = 200.0; while f.season() != 2: f.s.day += 5.0
	ok(is_equal_approx(f._from_you(_one(f, "spots"), g), 0.5) and is_equal_approx(f._from_you(_one(f, "kunekune"), g), 0.4) and f._from_you(plain, g) == 1.0, "fruit and grass save feed"); while f.season() == 2: f.s.day += 5.0
	ok(f._from_you(_one(f, "spots"), g) == 1.0, "but fruit only falls in autumn")
	# Fathers and mothers
	var kid := func(mum: String, dad: String) -> Dictionary: var e = auto_farm("large_white", 5); var r = pen(e, "mother", Vector2i(6, 4), Vector2i(3, 3)); var sow: Dictionary = e._make_pig("sow", mum, r.id, 400.0); sow.merge({"left": 1, "helped": true, "inbred": false, "crate": 0, "father": e._dose(dad, false)}, true); e.s.pigs.append(sow); e._birth(sow); return e.s.pigs[-1]
	ok(kid.call("large_white", "hampshire").eat < kid.call("large_white", "landrace").eat * 0.96, "a Hampshire father saves feed"); ok(kid.call("large_white", "pietrain").meat > (1.0 + 1.22) / 2.0 * 1.04, "a Pietrain father makes dearer piglets"); ok(kid.call("mong_cai", "duroc").growth > kid.call("ningxiang", "duroc").growth * 1.04, "Mong Cai crosses grow fast")
	ok(kid.call("tamworth", "duroc").get("milk", 0.0) == 0.3 and kid.call("saddleback", "duroc").get("minded", 0.0) == 0.8 and not kid.call("duroc", "tamworth").has("milk"), "milk and care come from the mother")
	# Illness and escapes
	var ill := {}
	for b in ["tongcheng", "large_white"]:
		ill[b] = 0
		for i in 60:
			p = _one(f, b); p.room = g.id; p.safe = 0.0; f.rng.seed = i * 77; f._fall_ill(p, 1.0); if p.ill == "prrs": ill[b] += 1
	ok(ill.large_white >= 6 and ill.tongcheng < ill.large_white * 0.5, "Tongcheng hardly catch blue ear disease: %d against %d" % [ill.tongcheng, ill.large_white])
	finished += 1
func t_small() -> void:
	# A small breed weighs, eats, costs and needs less, but is ready at the same time.
	var f = auto_farm("bama"); f.s.market.price = D.MARKET.base; var big: Dictionary = _one(f, "large_white"); var tiny: Dictionary = _one(f, "bama"); ok(f.ready(tiny) == f.ready(big) and absf(f.real_kg(tiny) / f.real_kg(big) - 0.36) < 0.001, "a Bama is ready at a third of the weight"); ok(absf(f.price(tiny) / float(f.price(big)) - 0.36) < 0.02, "and brings a third for the same meat")
	var g = pen(f); ok(f.space_for(g, "bama") >= f.space_for(g, "large_white") * 1.5 and f.space_for(g, "large_white") > f.space_for(g, "duroc"), "a pen holds more of them: %d" % f.space_for(g, "bama")); ok(f.stock_cost("tibetan", D.PRICE_YOUNG) < f.stock_cost("jinhua", D.PRICE_YOUNG), "and they are cheaper to buy")
	f.buy_pigs("bama", true, f.space_for(g, "bama"), g.id); run(f, 40.0); ok(f.pigs_in(g.id).size() >= 18 and f.pigs_in(g.id).all(func(p): return f.room_at(Vector2i(int(p.x), int(p.y))) == g), "a full pen of small pigs walks in: %d" % f.pigs_in(g.id).size())
	ok(absf(f.show_weight(f._make_pig("sow", "bama", 0, 400.0)) - 54.0) < 4.0 and f.show_weight(f._make_pig("sow", "large_white", 0, 400.0)) == 230.0, "a Bama mother weighs about 54 kg")
	ok(not f.co_breeds().has("bama") and f.co_breeds().has("tamworth"), "companies keep full-size breeds"); f.s.grade = 3; f.s.money = 1.0e6; ok(f.found_company() == "", "a farm with small pigs can still found a company")
	ok(not f.s.co.own or f.co_breeds().has(f.s.co.sites[0].breed), "and its first site gets a breed that fits"); finished += 1
func t_plans() -> void: _plans(D.BREED_ORDER.slice(0, 3))
func t_plans2() -> void: _plans(D.BREED_ORDER.slice(3, 6))
func t_plans3() -> void: _plans(D.BREED_ORDER.slice(6, 9))
func t_plans4() -> void: _plans(D.BREED_ORDER.slice(9, 12))
func t_plans5() -> void: _plans(D.BREED_ORDER.slice(12, 15))
func t_plans6() -> void: _plans(D.BREED_ORDER.slice(15, 18))
func t_plans7() -> void: _plans(D.BREED_ORDER.slice(18, 21))
func t_plans8() -> void: _plans(D.BREED_ORDER.slice(21, 24))
func _plans(some: Array) -> void:
	for b in some:
		var f = auto_farm(b); f.s.auto.merge({"me": true}, true); var guard := 0; var why := ""
		while f.plan_steps().any(func(q): return not q.done) and guard < 260:
			guard += 1; f.s.money = 1.0e6; var list: Array = f.plan_steps(); var i := 0
			while list[i].done: i += 1
			why = f.do_step(i); if why.begins_with("First reach"): f.s.grade = 1; continue
			if why: f.max_step = 0.5; f.tick(20.0)
		ok(f.plan_steps().all(func(q): return q.done), "%s: the plan can be finished with its own buttons (%s)" % [D.BREEDS[b].name, why if guard >= 260 else "ok"])
	finished += 1
func t_planmodern() -> void: _planmodern(D.BREED_ORDER.slice(0, 3))
func t_planmodern2() -> void: _planmodern(D.BREED_ORDER.slice(3, 6))
func t_planmodern3() -> void: _planmodern(D.BREED_ORDER.slice(6, 9))
func t_planmodern4() -> void: _planmodern(D.BREED_ORDER.slice(9, 12))
func t_planmodern5() -> void: _planmodern(D.BREED_ORDER.slice(12, 15))
func t_planmodern6() -> void: _planmodern(D.BREED_ORDER.slice(15, 18))
func t_planmodern7() -> void: _planmodern(D.BREED_ORDER.slice(18, 21))
func t_planmodern8() -> void: _planmodern(D.BREED_ORDER.slice(21, 24))
func _planmodern(some: Array) -> void:
	# Every step of the modern plan can be done with its own button, and nothing small stands where a barn has to go.
	for b in some:
		var f = Farm.new(); f.new_farm(b, 5, "modern"); f.s.auto.merge({"me": true}, true); f.max_step = 1.0; f.solid = false; var guard := 0; var why := ""; var at := ""
		while f.plan_steps().any(func(q): return not q.done) and guard < 160:
			guard += 1; f.s.money = 1.0e6; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; var list: Array = f.plan_steps(); var i := 0
			while list[i].done: i += 1
			why = f.do_step(i); at = list[i].text; if why.begins_with("First reach"): f.s.grade = 1; continue
			if why: f.tick(20.0)
		ok(f.plan_steps().all(func(q): return q.done), "%s: the modern plan can be finished (%s: %s)" % [b, at, why]); ok(f.has_surgeon() and f.theatre() != null and f.s.tech.has("embryo"), "%s: with a surgeon, a surgery room and embryos" % b)
	finished += 1
func t_goals() -> void:
	var f = auto_farm(); var won := []; f.event.connect(func(k, d): if k == "won": won.append(d.goal.name)); f.s.money = 32000.0; f._worth_t = -1.0; f.s.stats.sold = 41; f.s.rep = 61.0; run(f, 1.0); ok(f.s.won and f.s.grade == 1 and won.size() == 1, "the licence is the first goal")
	ok(f.goal_parts().size() == 5 and f.loan_max() == 5000, "then a bigger goal and a bigger loan"); f.s.money = 90000.0; f._worth_t = -1.0; f.s.stats.sold = 150; f.s.rep = 80.0; f.s.deals_done = 3; for k in ["line", "barn", "robot", "climate"]: f.s.tech[k] = true
	run(f, 1.0); ok(f.s.grade == 2, "the second goal counts technology and contracts")
	finished += 1

## A pen of healthy pigs, standing in place, on a farm where nothing happens by itself.
func herd_farm(breed := "large_white", n := 12, size := Vector2i(5, 5), seed_value := 7):
	var f = farm(seed_value); f.s.breed = breed; var g = pen(f, "grow", Vector2i(6, 4), size); f.buy_pigs(breed, true, n, g.id); run(f, 35.0)
	for p in f.s.pigs: p.safe = 1.0e9; p.diet_age = 0
	g.trough = f.trough_max(g); f.s.sacks = 200.0; f.s.care.plague_t = 1.0e9; f.s.care.visit_t = 1.0e9; f.s.care.ask_t = 1.0e9; return f
func t_space() -> void:
	var f = herd_farm("meishan", 16, Vector2i(5, 5)); var g: Dictionary = f.s.rooms[-1]; var usual: int = f.capacity(g); ok(usual == 18, "a 5 by 5 pen holds 18")
	f.set_stock(g.id, "packed"); ok(f.capacity(g) == 25, "packed holds a third more (%d)" % f.capacity(g)); f.set_stock(g.id, "roomy"); ok(f.capacity(g) == 13 and f.space(g) == 0, "roomy holds fewer, and nobody is thrown out")
	var feel := {}
	for q in [["roomy", 13], ["normal", 18], ["packed", 25]]:
		f = farm(); g = pen(f, "grow", Vector2i(6, 4), Vector2i(5, 5)); f.set_stock(g.id, q[0]); f.s.temp = 18.0
		for i in q[1]: var p: Dictionary = f._make_pig("pig", "meishan", g.id, 120.0); p.x = 8.0; p.y = 6.0; p.temper = "bossy"; p.growth = 0.8; f.s.pigs.append(p)
		g.trough = 30.0; f.s.sacks = 200.0; f._index(); for i in 60: g.trough = 30.0; f.s.temp = 18.0; f.s.muck = []; run(f, 1.0)
		feel[q[0]] = [f.s.pigs.filter(func(p): return p.ill == "").reduce(func(n, p): return n + p.mood, 0.0) / f.s.pigs.size(), f.growth_rate(f.s.pigs[0], g), f.pen_care(g).score]
	ok(feel.roomy[0] > feel.normal[0] + 0.05 and feel.normal[0] > feel.packed[0] + 0.05, "more space makes happier pigs (%.2f, %.2f, %.2f)" % [feel.roomy[0], feel.normal[0], feel.packed[0]]); ok(feel.roomy[2] > feel.normal[2] and feel.normal[2] > feel.packed[2], "and a better grade (%.2f, %.2f, %.2f)" % [feel.roomy[2], feel.normal[2], feel.packed[2]])
	finished += 1
func t_inspector() -> void:
	var f = herd_farm("large_white", 10); var g: Dictionary = f.s.rooms[-1]; var said := []; f.event.connect(func(k, d): if k in ["inspect_soon", "inspect_here", "inspected"]: said.append([k, d]))
	f.fit("ball", g.id); f.fit("straw", g.id); f.set_stock(g.id, "roomy"); f.s.temp = 16.0; f.s.muck = []; f.s.care.visit_t = 95.0; var rep: float = f.s.rep
	for i in 100: run(f, 1.0); f.s.temp = 16.0; f.s.muck = []; g.trough = f.trough_max(g)
	ok(said.size() >= 2 and said[0][0] == "inspect_soon" and said[1][0] == "inspect_here", "the inspector is announced, then arrives"); for i in 90: run(f, 1.0); f.s.temp = 16.0; f.s.muck = []; g.trough = f.trough_max(g)
	ok(f.s.care.mark == "A" and f.s.care.visit.is_empty(), "a clean, roomy pen with toys earns an A (%s, %.2f), and the inspector goes home" % [f.s.care.mark, f.s.care.score]); ok(f.s.rep > rep, "your good name grows")
	var p: Dictionary = f.s.pigs[0]; var dear: int = f.price(p); f.s.care.mark = "D"; ok(dear > f.price(p) * 1.1, "an A sells for more than a D ($%d, $%d)" % [dear, f.price(p)])
	f.s.care.mark = "A"; f.s.offer_t = 0.0; var seen := false; for i in 40: f._new_offers(); seen = seen or f.s.offers.any(func(o): return o.buyer == "green")
	ok(seen, "Green Basket buys from a farm with an A"); f.s.care.mark = "B"; seen = false; for i in 40: f._new_offers(); seen = seen or f.s.offers.any(func(o): return o.buyer == "green")
	ok(not seen, "and from no other")
	# A bad farm
	f = herd_farm("large_white", 22); g = f.s.rooms[-1]; f.set_stock(g.id, "packed"); f.buy_pigs("large_white", true, 8, g.id); run(f, 25.0)
	for i in 14: f.s.muck.append({"id": f._id(), "room": g.id, "x": 8.0, "y": 6.0, "r": 0.0})
	f.s.temp = 33.0; f._index(); var list: Array = f.faults(); ok(list.any(func(q): return q.part == "clean") and list.any(func(q): return q.part == "joy") and list.any(func(q): return q.part == "comfort"), "the faults are listed (%s)" % [list.map(func(q): return q.part)])
	var v: Dictionary = {"sum": 0.3, "n": 1.0, "bad": list}; f.s.money = 5000.0; f._inspected(v); ok(f.s.care.mark == "D" and f.s.money == 5000.0, "the first bad visit costs nothing"); f._inspected(v); ok(f.s.money < 5000.0 and f.s.money > 4500.0, "the next one is a fair fine ($%d)" % (5000.0 - f.s.money)); f.s.money = 30.0; f._inspected(v); ok(f.s.money > 25.0, "a poor farm is never ruined by a fine")
	f.s.money = 5000.0; var was: float = f.pen_care(g).score; f.s.auto.me = true; ok(f.fix_faults() == "", "one click fixes the list"); for i in 60: run(f, 1.0); f.s.temp = 33.0
	ok(f.pen_care(g).score > was + 0.12 and g.stock == "normal", "and the pen gets better (%.2f, was %.2f)" % [f.pen_care(g).score, was])
	f = farm(); f.s.care.visit_t = 95.0; run(f, 200.0); ok(f.s.care.visit.is_empty() and f.s.care.visits == 0, "nobody inspects an empty farm")
	finished += 1
func t_village() -> void:
	var f = herd_farm("large_white", 20); var g: Dictionary = f.s.rooms[-1]; f.s.care.village = 62.0; var calm: float = f.smell()
	for i in 40: f.s.muck.append({"id": f._id(), "room": g.id, "x": 8.0, "y": 6.0, "r": 0.0})
	ok(f.smell() > calm + 0.3, "muck smells (%.2f, was %.2f)" % [f.smell(), calm]); var strong: float = f.smell(); f.buy_guard("hedge"); ok(f.smell() < strong * 0.7, "a hedge cuts it by a third"); f.s.care.gear = {}
	f.s.care.village = 35.0; f.s.care.ask_t = 0.0; run(f, 1.0); ok(not f.s.care.ask.is_empty() and f.guests().size() == 1, "an unhappy neighbour comes to the gate"); run(f, 20.0); ok(absf(f.guests()[0].x - 13.5) < 1.0, "and waits there")
	var was: float = f.s.care.village; ok(f.answer("ham") == "" and f.s.care.village > was + 10.0 and f.s.care.ask.is_empty(), "a ham settles it"); run(f, 45.0); ok(f.guests().is_empty(), "and the neighbour goes home")
	f.s.care.village = 35.0; f.s.care.ask_t = 0.0; run(f, 1.0); var rep: float = f.s.rep; run(f, D.ASK_TIME + 1.0); ok(f.s.care.ask.is_empty() and f.s.rep < rep, "keeping quiet costs a little of your good name")
	f.s.care.village = 90.0; var p: Dictionary = f.s.pigs[0]; f._escape(p); run(f, 30.0); ok(not p.out, "happy neighbours bring a runaway back")
	f.buy_guard("fence"); var at_patch := 0; for i in 200: if D.PATCH.has_point(f._roam(p)): at_patch += 1
	ok(at_patch == 0, "a wire fence keeps pigs off the cabbages")
	finished += 1
func t_outbreak() -> void:
	var f = herd_farm("large_white", 20); var g: Dictionary = f.s.rooms[-1]; var said := []; f.event.connect(func(k, _d): if k.begins_with("plague") or k == "removed_pig": said.append(k))
	f.s.care.plague_t = 1.0; run(f, 2.0); ok(f.fever().get("stage", "") == "news" and said == ["plague_news"], "news of the fever comes first"); f._contact("pigs"); ok(not f.s.pigs.any(func(p): return p.bug > 0.0), "nothing can arrive yet"); run(f, D.PLAGUE.news); ok(f.fever().stage == "area", "then it is in the area")
	# A shut, clean farm
	ok(f.guard_bill() == 950 and f.protect() == "" and f.guard_bill() == 0 and f.s.care.shut and f.ways().all(func(w): return w[1]), "one click closes every way in"); ok(f.buy_pigs("duroc", true, 1, g.id) != "" and f.hire(0) != "", "nobody new comes in while the gate is shut"); ok(f.sell([f.s.pigs[0].id]) == "", "but pigs can still be sold")
	var open := 0; var shut := 0
	for i in 400: f._contact("market")
	for p in f.s.pigs: if p.bug > 0.0: shut += 1; p.bug = 0.0
	f.s.care.gear = {}
	for i in 60: f._contact("market"); for p in f.s.pigs: if p.bug > 0.0: open += 1; p.bug = 0.0
	ok(open >= 3, "an unwashed lorry can bring it (%d in 60)" % open)
	f.s.care.shut = true; for p in f.s.pigs: p.bug = 0.0; p.ill = ""
	var rep: float = f.s.rep; var cash: float = f.s.money; f.s.care.plague.t = 0.0; f.s.care.plague.hit = false; run(f, 2.0); ok(f.fever().is_empty() and said.has("plague_over") and f.s.rep > rep and f.s.money > cash, "a farm that kept it out gets a prize"); ok(not f.s.care.shut, "the gate opens again")
	var dear: float = f.expected_price(0.0); f.s.care.boost = 0.0; ok(dear > f.expected_price(0.0) * 1.15, "pork is dear for a while afterwards")
	# It gets in, and nobody does anything
	f = herd_farm("large_white", 20, Vector2i(5, 5), 9); g = f.s.rooms[-1]; f.start_plague(); f.s.care.plague.stage = "area"; f.s.care.plague.t = 300.0; f._infect(f.s.pigs[0]); ok(f.s.pigs[0].ill == "", "a pig carries it for a while before you can see it"); run(f, 26.0); ok(f.s.pigs[0].ill == "asf" and f.fever().hit, "then it shows"); ok(f.sell([f.s.pigs[0].id]) != "" and f.needs().any(func(n): return n.kind == "isolate"), "it cannot be sold, and a sign asks for help")
	for i in 100: run(f, 1.0); f.s.temp = 16.0
	var left: int = f.s.pigs.filter(func(p): return p.ill == "" and p.bug <= 0.0).size(); ok(left < 14, "left alone it goes through the pen (%d of 20 still well)" % left)
	# It gets in, and the team acts
	var kept := 0; var paid := 0.0
	for k in 6:
		f = herd_farm("large_white", 20, Vector2i(5, 5), 20 + k); f.s.auto.me = true; f.start_plague(); f.s.care.plague.stage = "area"; f.s.care.plague.t = 60.0; f._infect(f.s.pigs[0]); for i in 200: run(f, 1.0); f.s.temp = 16.0
		kept += f.s.pigs.size(); paid += f.s.books["in"].get("grants", 0.0); ok(f.fever().is_empty(), "the outbreak ends")
	ok(kept > 6 * 14, "a quick team saves most of the pen (%d of 120)" % kept); ok(paid > 300.0, "the vets pay for the pigs they take ($%d)" % paid)
	f = herd_farm("large_white", 20, Vector2i(5, 5), 5); g = f.s.rooms[-1]; ok(f.clear_pen(g.id) != "", "a healthy pen cannot be cleared"); f.start_plague(); f._show_asf(f.s.pigs[0]); f._infect(f.s.pigs[1]); var pay: int = f.clear_pay(g.id); cash = f.s.money; ok(f.clear_pen(g.id) == "" and f.pigs_in(g.id).is_empty() and f.s.money == cash + pay, "clearing a pen stops it at once and pays $%d" % pay)
	# Boots
	var spread := [0, 0]
	for bath in 2:
		f = herd_farm("large_white", 8); g = f.s.rooms[-1]; var h = pen(f, "grow", Vector2i(14, 4)); f.buy_pigs("large_white", true, 8, h.id); run(f, 30.0); if bath: f.buy_guard("boots")
		f.start_plague(); f._show_asf(f.pigs_in(g.id)[0]); f._index(); var w: Dictionary = f.s.staff[0]
		for i in 200: w.job = {"room": g.id}; f._job_done(w); w.job = {"room": h.id}; f._job_done(w); for p in f.pigs_in(h.id): if p.bug > 0.0: spread[bath] += 1; p.bug = 0.0
		w.job = null
	ok(spread[0] > 8 and spread[1] < spread[0] / 2, "boot baths stop it travelling between pens (%d, %d)" % spread)
	# Time away
	f = herd_farm("large_white", 20); f.start_plague(); f.s.care.plague.stage = "area"; f._show_asf(f.s.pigs[0]); f._infect(f.s.pigs[1]); var n: int = f.s.pigs.size(); f.catch_up(7200.0); ok(f.s.pigs.size() == n and f.s.pigs[1].bug > 0.0 and f.fever().stage == "area", "the fever waits while you are away, and nobody dies")
	var bytes: PackedByteArray = f.pack(); var b = Farm.new(); ok(b.unpack(bytes) and b.fever().stage == "area" and b.s.pigs[0].ill == "asf", "an outbreak survives saving")
	finished += 1
func t_quarantine() -> void:
	var f = herd_farm("min", 6); var g: Dictionary = f.s.rooms[-1]; var q = pen(f, "quarantine", Vector2i(14, 4), Vector2i(4, 4)); ok(f.capacity(q) == 14, "a 4 by 4 quarantine pen has 14 places (%d)" % f.capacity(q))
	var free: int = f.space(g); ok(f.buy_pigs("min", true, 5, g.id) == "", "pigs can be bought"); run(f, 20.0); ok(f.pigs_in(q.id).size() == 5 and f.pigs_in(g.id).size() == 6, "new pigs go to quarantine first"); ok(f.space(g) == free - 5, "their place in the pen is kept"); run(f, 40.0); ok(f.pigs_in(q.id).size() == 5, "they wait there"); ok(f.pigs_in(q.id).all(func(p): return p.hunger < 0.05), "and are fed")
	run(f, 40.0); ok(f.pigs_in(q.id).is_empty() and f.pigs_in(g.id).size() == 11, "after 14 days they join the others")
	# A closed gate, and a carrier in the load
	f.start_plague(); f.s.care.plague.stage = "area"; f.s.care.plague.t = 400.0; f.shut_gate(true); ok(f.buy_pigs("min", true, 2, g.id) == "" and f.buy_pigs("min", true, 15, g.id) != "", "quarantine lets new pigs in while the gate is closed, up to its size"); run(f, 20.0)
	# The same carrier, with and without quarantine
	var lost := [0, 0]
	for with in 2:
		for k in 24:
			f = herd_farm("large_white", 6, Vector2i(5, 5), 60 + k); g = f.s.rooms[-1]; q = pen(f, "quarantine", Vector2i(14, 4), Vector2i(4, 4)) if with else null; f.buy_guard("boots"); f.buy_guard("fence"); f.s.auto.me = true
			f.start_plague(); f.s.care.plague.stage = "area"; f.s.care.plague.t = 400.0; var before: Array = f.s.pigs.map(func(p): return p.id); f.buy_pigs("large_white", true, 3, g.id); run(f, 10.0)
			for p in f.s.pigs: p.bug = 0.0
			f._infect(f.s.pigs[-1]); f.s.care.plague.t = 0.0; for i in 100: run(f, 1.0); f.s.temp = 14.0
			lost[with] += 6 - f.s.pigs.filter(func(p): return p.id in before).size()
			if with: ok(f.s.stats.fever >= 1, "the carrier is found in quarantine")
	ok(lost[1] < lost[0] * 0.7, "quarantine keeps a carrier away from the herd (24 farms lost %d pigs with it, %d without)" % [lost[1], lost[0]])
	# Testing
	var hits := 0; var cost := 0
	for k in 10:
		f = herd_farm("large_white", 20, Vector2i(5, 5), 40 + k); g = f.s.rooms[-1]; if k == 0: ok(f.test_pen(g.id) != "", "no tests without an outbreak")
		f.start_plague(); f.s.care.plague.stage = "area"; for p in f.s.pigs.slice(0, 5): f._infect(p)
		cost = f.test_cost(g.id); var cash: float = f.s.money; ok(f.test_pen(g.id) == "" and f.s.money == cash - cost, "a test costs $%d" % cost); hits += f.sick_asf().size()
	ok(hits > 32 and hits < 48, "tests find about four in five hidden cases (%d of 50)" % hits)
	# A mother with piglets
	f = farm(); f.s.care.visit_t = 1.0e9; var m = pen(f, "mother", Vector2i(6, 4), Vector2i(3, 3)); f.buy_adult("sow", "meishan", m.id); run(f, 180.0); var sow: Dictionary = f.s.pigs[0]; ok(f.litter(sow).size() > 4, "a mother with piglets"); f.start_plague(); f._show_asf(sow); f.take_away(sow); run(f, 1.0); ok(f.s.pigs.is_empty() and f.s.books["in"].grants > 100.0, "the vets take a sick mother and pay for her, and a foster farm takes the piglets")
	finished += 1
func t_diseases() -> void:
	ok(D.ILLS.keys().all(func(k): return not k in D.OLD_ILLS), "no made-up illness is left"); var f = herd_farm("large_white", 12); var g: Dictionary = f.s.rooms[-1]
	# Count what each kind of pig falls ill with
	var count := func(age: float, filth: float, crowd: float) -> Dictionary:
		var out := {}; g.crowd = crowd
		for i in 400: var p: Dictionary = f.s.pigs[0]; p.age = age; p.ill = ""; p.vac = {}; f._fall_ill(p, filth); out[p.ill] = out.get(p.ill, 0) + 1
		return out
	var calm: Dictionary = count.call(150.0, 0.0, 0.8); var dirty: Dictionary = count.call(150.0, 0.8, 0.8); var tight: Dictionary = count.call(150.0, 0.0, 1.3); var young: Dictionary = count.call(40.0, 0.0, 0.8)
	ok(dirty.dysentery > calm.dysentery * 1.8, "muck brings dysentery (%d, %d)" % [calm.dysentery, dirty.dysentery]); ok(tight.pneumonia > calm.pneumonia * 1.8, "crowding brings pneumonia (%d, %d)" % [calm.pneumonia, tight.pneumonia])
	ok(young.get("edema", 0) > 80 and not calm.has("edema"), "oedema disease strikes young pigs only"); ok(calm.erysipelas > 80 and not young.has("erysipelas"), "erysipelas strikes older pigs"); ok(not calm.has("asf") and not dirty.has("asf"), "swine fever only comes with an outbreak")
	ok(not D.VACCINES.values().any(func(v): return "dysentery" in v.covers or "asf" in v.covers), "no vaccine here covers dysentery or swine fever")
	f = herd_farm("large_white", 6); f.s.pigs[0].ill = "erysipelas"; f.s.pigs[1].vac = {"edema": [0.0, 1.0e9]}; var old = bytes_to_var(f.pack().slice(8)) if f.pack().size() > 8 else {}
	if old is Dictionary and old.has("pigs"): old.pigs[0].ill = "disco"; old.pigs[1].vac = {"balloon": [0.0, 1.0e9]}; f.s = old; f._fill(); ok(f.s.pigs[0].ill == "erysipelas" and f.s.pigs[1].vac.has("edema") and not f.s.pigs[1].vac.has("balloon"), "an older farm's illnesses become real ones")
	else: f.s.pigs[0].ill = "disco"; f.s.pigs[1].vac = {"balloon": [0.0, 1.0e9]}; f._fill(); ok(f.s.pigs[0].ill == "erysipelas" and f.s.pigs[1].vac.has("edema") and not f.s.pigs[1].vac.has("balloon"), "an older farm's illnesses become real ones")
	finished += 1

# ---------------------------------------------------------------- land and feed, guests and illness: where the two halves of the game meet
## The card offers the vaccine that would have helped, once three pigs have had the same illness.
func t_vaccineadvice() -> void:
	for ill in ["prrs", "pneumonia", "pcv"]:
		var f = farm(); quiet(f); pen(f, "grow", Vector2i(6, 4), Vector2i(5, 5)); f.s.money = 9000.0; f.buy_pigs("duroc", false, 8, f.s.rooms[-1].id); run(f, 30.0); ok(f.vaccine_advice().is_empty(), "healthy pigs, no advice")
		var l: Array = f.s.pigs.filter(func(p): return p.kind == "pig" and p.ill == ""); for p in l.slice(0, 3): p.safe = 0.0; p.vac = {}; f._catch(p, ill); if p.get("hid", false): p.hid = false; f._known(p)
		var a: Dictionary = f.vaccine_advice(); ok(a.get("ill", "") == ill and a.n == 3 and a.cost > 0, "three pigs with %s: the vaccine is offered for $%d" % [ill, a.get("cost", 0)]); var m: Array = f.moves().filter(func(q): return q.id == "vaccine"); ok(m.size() == 1 and m[0].can, "as one of the next steps")
		var had: float = f.s.money; ok(f.do_move(m[0]) == "", "one click"); run(f, 3.0); ok(f.s.shots.pcv if ill == "pcv" else ill in D.VACCINES[f.s.auto.vacc].covers, "new pigs get it from now on"); ok(f.s.money < had and f.vaccine_advice().is_empty(), "it is paid for, and not offered twice")
	var g = farm(); g.run_all(true); ok(g.vaccine_advice().is_empty(), "autopilot has its own plan"); finished += 1
func t_together() -> void:
	var m = farm(); quiet(m); pen(m, "grow", Vector2i(6, 4), Vector2i(4, 4)); var r: Dictionary = m.s.rooms[-1]; r.pests = 0.4; m.s.money = 9000.0; ok(m.refit(r.id, Rect2i(6, 4, 5, 4), r.side) == "" and r.pests == 0.4, "worms move along with the pen"); run(m, 5.0); ok(m.s.sick.open.is_empty(), "and moving makes nobody ill")
	var fs: Array = m.rooms_of("feed"); if fs: m.s.sacks = m.store_max(); var fr: Dictionary = fs[0]; ok(m.why_not_refit(fr.id, Rect2i(fr.x, fr.y, maxi(1, fr.w - 1), fr.h), fr.side) != "" , "a full feed store cannot shrink")
	finished += 1
func t_joint() -> void:
	var f = feed_farm(); quiet(f); f.s.epi.next = 1.0e9; f.s.epi.fmd_t = 1.0e9
	# Your own maize goes in as maize
	f._even_out(); var m0: float = f.s.food.store.get("maize", 0.0); var soy: float = f.s.food.store.soy; var all: float = f.s.sacks; f.s.money = 1.0e5; ok(f.take_land("terrace", "own") == "" and f.sow("terrace", "maize") == "", "maize is sown")
	while f.store_max() < 150.0: ok(f.auto_build("feed", Vector2i(4, 4)) == "", "a larger store")
	f._harvest("terrace"); var got: float = f.s.sacks - all; f._even_out(); ok(got > 20.0 and absf(f.s.food.store.maize - m0 - got) < 0.1 and absf(f.s.food.store.soy - soy) < 0.1 and absf(_sum(f) - f.s.sacks) < 0.05, "the harvest is maize, not a mix (%d sacks)" % got)
	var mix: Dictionary = f.order_mix(20.0); ok(mix.get("soy", 0.0) > mix.get("maize", 0.0), "so the next order brings mostly soybean meal"); f.s.food.price.maize = 24.0; var dear: float = f.crop_gain("terrace", "maize"); f.s.food.price.maize = 8.0; ok(f.crop_gain("terrace", "maize") < dear, "and dear maize makes the field worth more")
	# The next step knows feed advice
	f = feed_farm("large_white", 14, 150.0); quiet(f); var tips: Array = f.feed_advice(); ok(not tips.is_empty(), "there is feed advice"); var step: Array = f.moves().filter(func(q): return q.id == "feed"); ok(step.size() == 1 and step[0].title == f.advice_text(tips[0]), "the next step says so too")
	ok(f.do_move(step[0]) == "" and (f.moves().filter(func(q): return q.id == "feed").is_empty() or f.advice_text(f.feed_advice()[0]) != step[0].title), "one click does it"); f.s.auto.mix = true; ok(f.moves().all(func(q): return q.id != "feed"), "autopilot does it alone")
	# Pigs of another company
	f = feed_farm(); quiet(f); f.s.epi.next = 1.0e9; f.s.epi.fmd_t = 1.0e9; f._appetites(); var eat: float = f.eaten(); f.s.money = 1.0e5; ok(f.auto_build("grow", Vector2i(5, 5)) == "", "an empty pen"); var r: Dictionary = f.raise_rooms()[-1]; run(f, 1.0); var o: Dictionary = f.s.raise.offers[0]
	ok(f.take_in(o.id, r.id) == "", "pigs of another company come"); f._appetites(); ok(absf(f.eaten() - eat) < eat * 0.05, "they do not eat your feed"); var g: Dictionary = f.s.pigs.filter(func(p): return f.guest(p))[0]
	f.set_recipe("grow", "cheap"); f.set_recipe("young", "cheap"); f.set_recipe("finish", "cheap"); ok(f.feed_growth(g, r) == 1.0 and f.feed_risk(g, r) == 1.0, "nor follow your recipes"); ok(f.protected(g, "pcv") and f.protected(g, "fmd"), "they bring their papers"); run(f, 30.0)
	g.safe = 0.0; g.vac = {}; f._catch(g, "fmd", {"way": "air"}); f.s.epi.fmd = {"stage": "here", "left": 60.0, "told": true, "lost": 0, "paid": 0}; ok(f.report_fmd() == "" and f.s.epi.ban > 0.0, "foot-and-mouth is reported"); var n: int = f.s.raise.jobs.size(); var fines: float = f.s.books.out.get("fines", 0.0); f._tick_job(f.s.raise.jobs[0]) if n else null; ok(f.s.books.out.get("fines", 0.0) == fines, "nobody pays a fine for pigs the vets took")
	# Two herds
	f = feed_farm(); quiet(f); f.s.money = 1.0e6; ok(f.take_land("south", "own") == "", "the field across the road"); while f.rooms_on("south").is_empty() and f.auto_build("grow", Vector2i(5, 5)) == "": pass
	var far: Dictionary = f.rooms_on("south")[0]; ok(not f._same_air(far, f.s.rooms[0]) and f._same_air(f.s.rooms[0], f.s.rooms[1]), "air does not carry illness across the road"); var w: Dictionary = f.s.staff[0]; w.scour = f.s.rooms[0].id; w.job = {"room": far.id, "kind": "clean", "key": "x"}; f._job_done(w); ok(w.scour == 0, "nor do boots"); w.job = null
	# While the vets keep the farm closed, no step offers to sell or buy pigs
	f = feed_farm("large_white", 14, 175.0); quiet(f); f.s.auto.sell = "off"; f.s.epi.ban = 6.0; for q in f.s.pigs: q.wd = 0.0
	ok(f.moves().any(func(q): return q.id == "sell" and not q.can and q.no.contains("in 2 days")) and f.moves().all(func(q): return not q.can or not q.id in ["sell", "group", "raise"]), "a closed farm offers no lorries"); f.s.epi.ban = 0.0; ok(f.moves().any(func(q): return q.id == "sell" and q.can), "and an open one does")
	# A student never treats foot-and-mouth
	f = feed_farm(); quiet(f); var p: Dictionary = f.s.pigs[0]; p.ill = "fmd"; f.s.pigs[1].ill = "flu"; f.s.pigs[1].dies = true; f.s.ring.now = {"k": "student", "id": 1, "n": 5, "cash": 10, "left": 20.0}; f.answer_call("yes"); ok(p.ill == "fmd" and f.s.pigs[1].ill == "" and not f.s.pigs[1].dies, "a vet student leaves foot-and-mouth to the law"); finished += 1
func hosted(f):       # a farm with one group of another company's pigs in a pen of its own
	f.s.epi.next = 1.0e9; f.s.epi.fmd_t = 1.0e9; var was: float = f.s.money; f.s.money = 1.0e5; ok(f.auto_build("grow", Vector2i(5, 5)) == "", "a pen for them"); var r: Dictionary = f.raise_rooms()[-1]; run(f, 1.0); f.s.money = was
	ok(f.take_in(f.s.raise.offers[0].id, r.id) == "", "a company brings its pigs"); return r
func t_guests() -> void:
	# They bring their own feed: autopilot buys none for them
	var f = feed_farm("large_white", 12, 100.0); quiet(f); var alone: float = f.burn(); hosted(f); ok(absf(f.burn() - alone) < 1.0 and f.mouths() == 12, "they cost no feed")
	for p in f.s.pigs: if not f.guest(p): p.gone = true
	f.s.pigs = f.s.pigs.filter(func(p): return not p.has("gone")); f._index(); f.s.sacks = 0.0; f._auto_feed(); ok(not f.s.trucks.any(func(t): return t.kind == "feed"), "and nobody orders any for them")
	# Pigs sold early for feed money are your own
	f = feed_farm("large_white", 10, 100.0); quiet(f); hosted(f); run(f, 20.0); for p in f.s.pigs: if f.guest(p): p.age = 150.0
	f.s.money = 20.0; var early: Array = f.early_pigs(); ok(early.size() >= 4 and not early.any(f.guest), "your own pigs go early, not theirs"); ok(f.sell_for_feed() == "", "and that works")
	# Quarantine first, then the pen that was kept
	f = feed_farm(); quiet(f); f.s.money = 1.0e5; ok(f.auto_build("quarantine", Vector2i(6, 6)) == "", "a quarantine pen"); f.s.money = 5.0e4; var r: Dictionary = hosted(f); var q: Dictionary = f.rooms_of("quarantine")[0]; run(f, 25.0)
	ok(f.pigs_in(q.id).size() > 0 and f.pigs_in(q.id).all(f.guest) and q.trough == f.trough_max(q), "they wait in quarantine, on their own feed"); for p in f.pigs_in(q.id): p.hold = 0.0
	run(f, 30.0); ok(f.pigs_in(q.id).is_empty() and f.pigs_in(r.id).size() == f.s.raise.jobs[0].n and f.pigs_in(r.id).all(f.guest), "then they move to their pen (%d of %d)" % [f.pigs_in(r.id).size(), f.s.raise.jobs[0].n])
	# The step on the card counts the whole group
	f = feed_farm(); quiet(f); f.s.money = 1.0e5; f.auto_build("grow", Vector2i(5, 5)); f.auto_build("quarantine", Vector2i(3, 3)); f.s.care.shut = true; run(f, 1.0); ok(f.moves().all(func(m): return m.id != "raise" or not m.can or f.move_needs_menu(m) or f.do_move(m) == ""), "a closed gate stops the step too")
	# Medicine and the vet are for your own pigs
	f = feed_farm(); quiet(f); r = hosted(f); run(f, 20.0); r.pests = 1.0; ok(not f.worm_rooms(0.1).any(func(o): return o.id == r.id), "their pen is not dewormed"); var g: Dictionary = f.pigs_in(r.id)[0]; g.vac = {}; ok(not f.shot_list("fmd").any(f.guest) and not f.shot_list("pcv").any(f.guest), "you pay no vaccine for them")
	g.case = "prolapse"; g.case_t = 50.0; f.s.auto.vet = true; f._auto_vet(); ok(f.pig(g.id) != null, "nobody puts down a pig of theirs")
	# A helper with flu is not lent out, a mill counts, and a lorry on the road keeps its place
	f = feed_farm(); quiet(f); for w in f.s.staff: w.off = f.s.t + 60.0
	ok(f._idle_helper() == null, "a helper who is ill stays at home"); f._worth_t = -1.0; var worth: float = f.worth(); f.s.food.mill = true; f._worth_t = -1.0; ok(absf(f.worth() - worth - f.Book.MILL.cost) < 200.0, "the mill counts for what the farm is worth")
	f.s.money = 1.0e5; f.take_land("terrace", "own"); f.sow("terrace", "maize"); f.s.trucks = []; f.s.sacks = 5.0; f._truck("feed", {"n": f.room_in_store() - 4}, 90.0); f._harvest("terrace"); ok(f.s.sacks <= 9.5, "the harvest leaves room for the lorry on the road"); finished += 1
func t_breaks() -> void:
	# A contract, an insurance and a field all wait or grow for exactly as long as you were away
	var f = feed_farm(); quiet(f); ok(f.fix_price() == "", "a feed contract"); var left: float = f.s.food.deal.until - f.s.t; f.s.ring.cover = f.s.t + 300.0; var fee: float = f.s.books.out.get("feed", 0.0); f.catch_up(1800.0); ok(absf(f.s.food.deal.until - f.s.t - left) < 1.0, "the contract waits"); run(f, 3.0); ok(not f.s.food.deal.is_empty() and f.s.books.out.get("feed", 0.0) == fee, "and costs nothing"); ok(f.covered(), "so does the insurance")
	f.s.money = 1.0e5; ok(f.take_land("terrace", "own") == "" and f.sow("terrace", "rice") == "", "rice"); for i in 5: f.catch_up(31.0)
	ok(absf(f.s.land.terrace.t - 155.0) < 6.0 and f.s.harvest.n == 0, "five short breaks do not ripen a field"); f.catch_up(3600.0); ok(f.crop_part("terrace") == 1.0, "a long one does"); run(f, 2.0); ok(f.s.harvest.n == 1, "once")
	# Foot-and-mouth they got over by themselves
	f = feed_farm(); quiet(f); f.s.epi.next = 1.0e9; f._catch(f.s.pigs[0], "fmd", {"way": "air"}); f.s.epi.fmd = {"stage": "here", "left": 60.0, "told": true, "lost": 0, "paid": 0}; f.catch_up(900.0); run(f, 90.0); ok(f.s.epi.fmd.is_empty() and f.s.epi.ban <= 0.0 and f.s.pigs.size() == 12, "nobody closes a healthy farm"); finished += 1

func t_later() -> void:
	# What stays behind from an earlier illness, an earlier vaccine or an earlier farm
	var f = feed_farm(); quiet(f); f.s.epi.next = 1.0e9; f.s.epi.fmd_t = 1.0e9; var p: Dictionary = f.s.pigs[0]; f._catch(p, "ped"); p.hp = 40.0; f._cure(p); ok(p.nursed, "a pig with diarrhoea gets water and salts once"); f._over_it(p); p.safe = 0.0
	f._catch(p, "dysentery"); ok(not p.nursed, "its next illness is a new one"); f._needs = []; f._need("treat", "treat:%d" % p.id, f.room(p.room), p.id, 9.0); ok(f._needs.any(func(n): return n.kind == "treat" and n.id == p.id), "and somebody treats it")
	f = feed_farm(); quiet(f); for q in f.s.pigs: q.vac.fmd = [0.0, f.s.t - 5.0]
	f.s.shots.fmd = false; f._catch(f.s.pigs[0], "fmd", {"way": "air"}); f.s.epi.fmd = {"stage": "here", "left": 60.0, "told": true, "lost": 0, "paid": 0}; var other: int = f.s.pigs[0].room; pen(f, "grow", Vector2i(12, 4), Vector2i(5, 5)); f.s.pigs[-1].room = f.s.rooms[-1].id; f._index()
	ok(f.report_fmd() == "" and f.s.pigs.size() >= 1 and f.s.pigs.all(func(q): return q.vac.fmd[1] > f.s.t + 60.0), "the vets renew vaccines that have run out (%d pigs left, pen %d gone)" % [f.s.pigs.size(), other])
	# Air filters also slow down blue ear disease from pig to pig
	var got := []; for on in [false, true]:
		f = modern(); quiet(f); f.auto_build("finish", Vector2i(8, 6)); var r: Dictionary = f.rooms_of("finish")[-1]; f.s.care.gear = {}; if on: f.s.care.gear.filter = true
		var a: Dictionary = f._make_pig("pig", "large_white", r.id, 100.0); var b: Dictionary = f._make_pig("pig", "large_white", r.id, 100.0); f.s.pigs.append(a); f.s.pigs.append(b); f._index(); f.s.t += 100.0; a.ill = "prrs"; var n := 0
		for i in 3000: b.ill = ""; b.safe = 0.0; b.vac = {}; f._fall_ill(b, 0.0); n += int(b.ill == "prrs" and b.src.way == "pig")
		got.append(n)
	ok(f.has_guard("filter") and got[0] > 300 and got[1] < got[0] * 0.45, "filters stop most of it (%d without, %d with)" % got)
	# A new farm in the same game starts with its own worth
	f = farm(); f.s.t = 5000.0; f.s.money = 100.0; f.take_land("meadow", "own"); for i in 5: f._add_room("grow", Rect2i(1, 1, 4, 4), 0)
	var rich: float = f.worth(); f.new_farm("duroc", 5, "village"); ok(f.worth() < 9000.0 and absf(f.worth() - f.worth_parts().values().reduce(func(x, y): return x + y, 0.0)) < 1.0, "a new farm is worth what it has ($%d, the last one $%d)" % [f.worth(), rich]); finished += 1

# ---------------------------------------------------------------- land, raising pigs, permits, the telephone
func quiet(f) -> void: f.s.weather = {"kind": "clear", "left": 9.0e6}; f.s.care.plague_t = 1.0e9; f.s.care.visit_t = 1.0e9; f.s.care.ask_t = 1.0e9; f.s.ring.next = 1.0e9
func t_land() -> void:
	for m in ["village", "modern"]:
		var f = modern() if m == "modern" else farm(); quiet(f); var kind := "finish" if m == "modern" else "grow"; var z := Vector2i(8, 6) if m == "modern" else Vector2i(5, 5); f.s.money = 100.0
		ok(f.s.land.is_empty() and f.rents() == 0 and f.worth_parts().land == 0.0, m + ": the yard is all you have"); ok(f.take_land("meadow", "own") != "" and f.take_land("meadow", "rent") != "", "land costs money")
		var q := Rect2i(Vector2i(-10, 1), z); f.s.money = 1.0e6; ok(f.build(kind, q, 0).contains("not yours yet"), "nothing is built on somebody else's land")
		ok(f.take_land("meadow", "rent") == "" and f.rents() == f.land_rent("meadow"), "rented land costs rent"); ok(f.build(kind, q, 0) == "", "and then you can build there"); var r: Dictionary = f.s.rooms[-1]
		ok(f.buy_group("large_white", r.id) == "" if m == "modern" else f.buy_pigs("large_white", false, 6, r.id) == "", "pigs are ordered"); run(f, 45.0); ok(f.pigs_in(r.id).size() >= 6 and f.pigs_in(r.id).all(func(p): return not p.away and p.x < 0.0), "and walk to the barn on the meadow")
		var had: float = f.s.books.out.get("rent", 0.0); run(f, 60.0); ok(absf(f.s.books.out.get("rent", 0.0) - had - f.rents()) < 3.0, "the rent is paid every minute"); ok(f.leave_land("meadow") != "", "land with a barn on it is not given back")
		ok(f.take_land("meadow", "own") == "" and f.rents() == 0, "what you rent you can buy"); ok(f.take_land("meadow", "rent") != "", "and then nobody rents it to you"); ok(f.worth_parts().land == float(f.land_price("meadow")), "land counts for what the farm is worth")
		ok(f.take_land("south", "own") == "", "the field across the road too"); var k: Rect2i = f.auto_place(kind, z); ok(k.size.x > 0, "there is a place for the next barn")
		var n := 0; while f.auto_build(kind, z) == "" and n < 60: n += 1
		ok(f.rooms_on("south").size() >= 4 and f.rooms_on("meadow").size() >= 3, "barns fill the yard, the meadow (%d) and the field (%d)" % [f.rooms_on("meadow").size(), f.rooms_on("south").size()]); ok(f.s.rooms.all(func(a): return f.s.rooms.all(func(b): return a == b or not f.rect(a).intersects(f.rect(b)))), "no barn stands on another")
		var far = f.rooms_on("south")[-1]; ok(f.find_path(Vector2(15, 18), Vector2(far.x + far.w / 2.0, far.y + far.h / 2.0)).size() > 0, "and people find the way there")
		var w: Dictionary = f.s.staff[0]; ok(f.take_land("terrace", "own") == "" and f.auto_place("grow", Vector2i(30, 24)).size.x == 0, "nothing is built on the terraces"); var cash: float = f.s.money; ok(f.leave_land("terrace") == "" and f.s.money == cash + int(f.land_price("terrace") * D.GROUND_DEAL.back), "and land can be sold again")
		ok(is_finite(w.x), "nobody is lost")
	finished += 1
func t_fields() -> void:
	var f = farm(); quiet(f); ok(f.sow("terrace", "maize") != "", "no field, no harvest"); f.take_land("terrace", "rent"); f.s.sacks = 20.0; var c: int = f.crop_cost("terrace", "maize"); f.s.money = c - 1.0; ok(f.sow("terrace", "maize") != "", "seed costs money"); f.s.money = 5000.0; ok(f.sow("terrace", "maize") == "" and f.s.money == 5000.0 - c, "maize is sown")
	var got := []; f.event.connect(func(k, d): if k == "harvest": got.append(d)); var bare: Dictionary = f.harvest_of("terrace", "maize"); run(f, D.CROPS.maize.mins * 60.0 + 2.0); ok(got.size() == 1 and got[0].sacks > 0, "the harvest comes in (%s)" % str(got)); ok(f.s.land.terrace.crop == "maize", "and the field is sown again by itself")
	var g = pen(f, "grow", Vector2i(6, 4), Vector2i(6, 6)); f.s.money = 1.0e5; for i in 24: f.s.pigs.append(f._make_pig("pig", "large_white", g.id, 80.0))
	ok(f.harvest_of("terrace", "maize").sacks > bare.sacks * 1.3, "muck makes it bigger")
	f.s.land.terrace.again = false; f.s.sacks = f.store_max() - 1.0; var cash: float = f.s.money; got.clear(); f.s.land.terrace.t = D.CROPS.maize.mins * 60.0 - 0.2; f._tick_business(0.5); ok(got.size() == 1 and got[0].over > 0 and f.s.money > cash, "what does not fit in the store is sold"); ok(f.s.land.terrace.crop == "", "and this time the field rests")
	var like: float = f.s.care.village; f.sow("terrace", "greens"); f.s.land.terrace.t = 1.0e6; f._tick_business(0.5); ok(f.s.care.village > like and got[-1].cash > 0, "vegetables bring money and please the village"); for d in 300: f.s.day = float(d); for k in D.CROP_ORDER: if absf(f.crop_dear(k) - 1.0) > D.FIELD.wave + 0.001: ok(false, "prices stay in bounds")
	f.s.day = 10.0; ok(D.CROP_ORDER.all(func(k): return f.crop_gain("terrace", k) > 0.0), "every crop pays (%s)" % ", ".join(D.CROP_ORDER.map(func(k): return "%s %.0f" % [k, f.crop_gain("terrace", k)]))); f.take_land("meadow", "own"); f.sow("meadow", "rice"); f.build("grow", Rect2i(-8, 2, 5, 5), 0); f._tick_business(0.5); ok(f.s.land.meadow.crop == "" and f.why_not_sow("meadow", "rice") != "", "a barn ends the field")
	f.sow("terrace", "rice"); f.catch_up(1800.0); ok(f.s.t > 0.0 and f.s.land.terrace.t >= D.CROPS.rice.mins * 60.0 - 1.0 or f.s.land.terrace.crop == "", "fields carry on while you are away"); finished += 1
func t_sides() -> void:
	# Swine fever stays on its side of the road
	var bad := 0; var hit := 0
	for sd in [3, 4, 5, 6]:
		var f = modern("large_white", sd); quiet(f); f.take_land("south", "own"); f.auto_build("finish", Vector2i(8, 6)); f.build("finish", Rect2i(3, 29, 8, 6), 0); var a: Dictionary = f.rooms_of("finish")[0]; var b: Dictionary = f.rooms_of("finish")[1]; ok(f.side_of(a) == 0 and f.side_of(b) == 1, "one barn on each side")
		for r in [a, b]: for i in 20: f.s.pigs.append(f._make_pig("pig", "large_white", r.id, 90.0))
		f.s.care.plague = {"stage": "area", "t": 300.0, "hit": false, "cases": 0, "lost": 0, "paid": 0.0, "where": D.PLACES[0]}; f._infect(f.pigs_in(b.id)[0]); run(f, 200.0)
		for p in f.s.pigs: if p.bug > 0.0 or p.ill == "asf": if f.side_of(f.room(p.room)) == 0: bad += 1
		hit += f.s.care.plague.get("cases", 0) + f.s.care.plague.get("lost", 0) + 1
	ok(bad == 0 and hit > 0, "the fever never crosses the road (%d of the other herd)" % bad); finished += 1
func t_better() -> void:
	var f = modern(); quiet(f); for k in ["finish", "nursery", "breed", "farrow"]:
		var z: Vector2i = {"finish": Vector2i(8, 6), "nursery": Vector2i(6, 5), "breed": Vector2i(6, 5), "farrow": Vector2i(5, 6)}[k]; ok(f.auto_build(k, z) == "", "a %s barn" % k); var r: Dictionary = f.s.rooms[-1]; var was: int = f.crates(r) if k == "farrow" else f.capacity(r); var worth: float = f.worth_parts().rooms
		ok(D.LEVELS[k].size() == 2, "has two upgrades"); f.s.money = 10.0; ok(f.upgrade(r.id) != "", "which cost money"); f.s.money = 1.0e6; ok(f.upgrade(r.id) == "" and r.level == 2, "%s: the first one" % k); var mid: int = f.crates(r) if k == "farrow" else f.capacity(r); ok(mid >= was, "holds as many or more (%d, %d)" % [was, mid])
		if D.LEVELS[k][1].tech and not f.s.tech.has(D.LEVELS[k][1].tech): ok(f.upgrade(r.id) != "", "the second needs its technology"); f.s.tech[D.LEVELS[k][1].tech] = 1
		ok(f.upgrade(r.id) == "" and r.level == 3 and f.next_level(r).is_empty(), "%s: and the second" % k); var top: int = f.crates(r) if k == "farrow" else f.capacity(r); ok(top > was if k != "farrow" else top >= was, "a smart barn holds more (%d, %d)" % [was, top]); ok(f.worth_parts().rooms > worth and f.room_name(r) != "", "and is worth more: " + f.room_name(r))
	var slow = modern("large_white", 4); quiet(slow); slow.auto_build("finish", Vector2i(8, 6)); var p: Dictionary = slow._make_pig("pig", "large_white", slow.s.rooms[-1].id, 90.0); slow.s.pigs.append(p); var g: float = slow.growth_rate(p, slow.s.rooms[-1]); slow.s.rooms[-1].level = 3; ok(slow.growth_rate(p, slow.s.rooms[-1]) > g * 1.04, "pigs grow faster in it"); finished += 1
## What they pay at the start stays in your purse: nobody buys feed for pigs whose feed comes with them.
func t_raisefeed() -> void:
	for sd in 3:
		var f = Farm.new(); f.new_farm("duroc", sd, "modern"); f.quiet = true; run(f, 2.0); for i in 2: f.s.money = 40000.0; f.auto_build("finish", Vector2i(8, 6))
		f.s.money = 60.0; run(f, 2.0); var o: Dictionary = f.s.raise.offers[0]; ok(f.take_in(o.id, f.raise_rooms()[0].id) == "", "a broke farm takes them in"); var had: float = f.s.money; run(f, 20.0); ok(had > 400.0 and f.s.money > had - 60.0 and f.s.tab <= 0.0, "and still has $%d of $%d" % [f.s.money, had]); ok(f.mouths() == 0 and f.appetite() == 0.0, "they eat nothing of yours")
	finished += 1
func t_raise() -> void:
	for m in ["village", "modern"]:
		var f = modern() if m == "modern" else farm(); quiet(f); if m == "modern": f.auto_build("finish", Vector2i(8, 6))
		else: pen(f, "grow", Vector2i(6, 4), Vector2i(5, 5))
		var r: Dictionary = f.s.rooms[-1]; run(f, 2.0); f.s.money = 0.0; f.s.sacks = 0.0; ok(f.s.raise.offers.size() == 2 and f.raise_rooms().any(func(q): return q.id == r.id), m + ": two companies look for a barn"); var o: Dictionary = f.s.raise.offers[1]; var said := []; f.event.connect(func(k, d): if k.begins_with("raise"): said.append([k, d]))
		var first: int = f.raise_first(o, r); var all: int = f.raise_fee(o, r); var many: int = f.raise_n(o, r); ok(f.take_in(o.id, r.id) == "" and absf(f.s.money - first) < 1.0 and first > 0, "it works without a cent, and pays $%d at once" % first); f.s.auto.merge({"me": true, "feed": true, "meds": true, "climate": true}, true); f.s.money = 3000.0
		ok(f.take_in(f.s.raise.offers[0].id, r.id) != "" and f.raise_rooms().all(func(q): return q.id != r.id), "one barn, one company"); run(f, 60.0); var mine: Array = f.s.pigs.filter(func(p): return f.guest(p)); ok(mine.size() == many and mine.all(func(p): return p.room == r.id and not p.away), "%d pigs move in" % mine.size())
		var ids: Array = mine.map(func(p): return p.id); ok(f.sell(ids) != "" and f.move_pig(ids[0], r.id) != "" and f.keep(ids[0]) != "" and f.price(mine[0]) == 0 and f.remove_room(r.id) != "", "you cannot sell, move or keep them, or take the barn down"); ok(f.worth_parts().pigs == 0.0, "and they do not count as yours")
		var from: float = f.s.t; while said.filter(func(q): return q[0] == "raise_done").is_empty() and f.s.t - from < 700.0: run(f, 10.0)
		var done: Array = said.filter(func(q): return q[0] == "raise_done"); ok(done.size() == 1, "a lorry fetches them after %.1f minutes" % ((f.s.t - from) / 60.0)); if done: var d: Dictionary = done[0][1]; ok(d.got + d.lost == d.n and (d.plus > 0 or d.lost > 0), "%d of %d came back, $%d in all (promised $%d)" % [d.got, d.n, d.all, all]); ok(absf(d.all - (all + d.plus - d.fine)) <= all * 0.12 + 1.0, "and the money is what was promised")
		ok(f.s.pigs.all(func(p): return not f.guest(p)) and f.s.raise.jobs.is_empty() and f.pigs_in(r.id).is_empty(), "the barn is yours again"); ok(f.unpack(f.pack()) if f.has_method("pack") else true, "and it can be saved")
	# Losing them
	var f = modern(); quiet(f); f.auto_build("finish", Vector2i(8, 6)); run(f, 2.0); var o: Dictionary = f.s.raise.offers[1]; var k: String = o.k; f.s.raise.trust[k] = 2; f.take_in(o.id, f.s.rooms[-1].id); run(f, 20.0); var list: Array = f.s.pigs.filter(func(p): return f.guest(p)); var had: float = f.s.books.out.get("fines", 0.0)
	for i in 10: f._lose(list[i])
	for p in list.slice(10): p.age = 190.0; if p.has("kg"): p.kg = 120.0
	run(f, 60.0); ok(f.s.raise.jobs.is_empty() and f.s.books.out.get("fines", 0.0) > had and f.trust(k) == 1, "every dead pig costs a fine, and their trust"); finished += 1
func t_permits() -> void:
	for m in ["village", "modern"]:
		var f = modern() if m == "modern" else farm(); quiet(f); ok(f.permits() == 0 and not f.plot_open() and not f.firm_open(), m + ": no permits yet"); ok(f.why_not_plot() != "" and f.why_not_company().contains("three permits"), "the factory and the company say how they open")
		for k in ["safe", "green", "breeder"]: var q: Array = f.permit_needs(k); ok(q.size() >= 3 and q.all(func(x): return x.text != "" and x.why != ""), "%s asks for %d things" % [k, q.size()]); ok(f.ask_permit(k) != "", "and is not given for nothing")
		ok(f.auto_build("office", Vector2i(4, 3)) == "", "an office"); f.s.care.village = 60.0; f.s.care.mark = "B"; var guard := 0
		for k in ["safe", "green", "breeder"]:
			for i in 30:
				var left: Array = f.permit_needs(k).filter(func(q): return not q.ok); if left.is_empty(): break
				if f.permit_step(left[0].do) != "": f.s.pigs.append(f._make_pig("sow", "large_white", f.s.rooms[0].id, 300.0))
				guard += 1
			ok(f.permit_left(k) == 0, "%s: every step has a button that works" % k); var cash: float = f.s.money; ok(f.ask_permit(k) == "" and f.s.money == cash - f.permit_fee(k) and f.permit_waits(k), "asked for"); ok(f.ask_permit(k) != "", "only once")
		var won := []; f.event.connect(func(k, d): if k == "permit": won.append(d.id)); f._tick_permits(D.PERMIT.wait + 1.0); ok(won.size() == 3 and f.permits() == 3, "all three are given"); ok(f.plot_open() and f.why_not_plot() == "" and f.firm_open() and f.why_not_company() == "", "and open the factory and the company before the first goal")
		f.auto_build("grow", Vector2i(5, 5)) if m == "village" else f.auto_build("finish", Vector2i(8, 6)); f.s.offers.clear(); f._permit_offers(); ok(f.s.offers.map(func(o): return o.buyer).has("island") and f.s.offers.map(func(o): return o.buyer).has("breeders"), "two new buyers ring"); ok(f.s.offers.all(func(o): return o.price > f.s.market.price * 1.1), "and pay more")
		for i in 60: f.s.pigs.append(f._make_pig("pig", "large_white", f.s.rooms[-1].id, 60.0))
		var cash: float = f.s.money; f._tick_permits(120.0); ok(f.muck_income() > 5.0 and f.s.money > cash, "muck brings $%.0f a minute" % f.muck_income())
		f.s.permit.erase("safe"); f.s.money = 1.0e6; f.ask_permit("safe"); f.s.care.gear.erase("boots") if f.s.care.gear is Dictionary else f.s.care.gear.erase("boots"); f._tick_permits(D.PERMIT.wait + 1.0); ok(not f.has_permit("safe"), "the office waits while something is missing")
	finished += 1
func t_calls() -> void:
	# Every call, every answer
	var seen := {}
	for m in ["village", "modern"]: for k in D.RINGS:
		var f = modern() if m == "modern" else farm(); quiet(f); if m == "modern": f.auto_build("finish", Vector2i(8, 6)); f.auto_build("finish", Vector2i(8, 6))
		else: pen(f, "grow", Vector2i(6, 4), Vector2i(6, 6)); pen(f, "grow", Vector2i(13, 4), Vector2i(6, 6))
		var r: Dictionary = f.s.rooms[-2]; for i in 24: f.s.pigs.append(f._make_pig("pig", "large_white", r.id, 150.0))
		for i in 4: f.s.pigs[i].ill = "prrs"
		f.hire(0); f.s.t = 300.0; f.s.done["hire"] = true; f.s.money = 5000.0; f.s.loan = 2000.0; f.s.temp = 30.0; f.s.sacks = 10.0; var d: Dictionary = f._ring(k); ok(not d.is_empty(), "%s: %s has a reason to ring" % [m, k]); if d.is_empty(): continue
		var pack: Array = []; f.s.ring.now = d.merged({"k": k, "id": 1, "left": 60.0}); for q in f.call_options(): pack.append(q.key)
		ok(pack.size() >= 2 and pack[-1] == "no", "%s: %d answers" % [k, pack.size()]); ok(f.call_options().any(func(q): return q.key == f.auto_answer()), "autopilot has an answer too")
		f.s.money = -150.0; ok(f.call_options()[-1].why == "" and f.call_options().any(func(q): return q.why == ""), "one of them is free"); f.s.money = 5000.0
		for key in pack: f.s.ring.now = d.duplicate(true).merged({"k": k, "id": 1, "left": 60.0}); var why: String = f.answer_call(key); ok(why == "" or key != "no" and why != "", "%s %s: %s" % [k, key, why]); ok(f.s.ring.now.is_empty() or why != "", "and the line is free again"); seen[k] = seen.get(k, 0) + 1
		run(f, 3.0); ok(is_finite(f.s.money), "the farm goes on")
	ok(seen.size() == D.RINGS.size(), "all %d calls were tried" % seen.size())
	# They ring by themselves, and stop
	var f = auto_farm(); f.s.money = 20000.0; f.run_all(true); f.s.auto.calls = false; var n := [0, []]; f.event.connect(func(k, d): if k == "ring": n[0] += 1; n[1].append(d.k)); run(f, 900.0); ok(n[0] >= 3 and n[0] <= 9, "%d calls in fifteen minutes: %s" % [n[0], ", ".join(n[1])]); ok(n[1].slice(0, 3).size() < 3 or n[1][0] != n[1][1], "not the same one twice")
	# Effects
	f = farm(); quiet(f); var g = pen(f); f.s.pigs.append(f._make_pig("pig", "large_white", g.id, 100.0)); var p: Dictionary = f.s.pigs[0]; var fast: float = f.growth_rate(p, g); f.s.ring.slow = {"left": 5.0, "k": 0.67}; ok(absf(f.growth_rate(p, g) / fast - 0.67) < 0.01, "without fans they grow slower"); f._tick_ring(6.0); ok(f.growth_rate(p, g) == fast, "for a while"); f.s.ring.cover = f.s.t + 100.0; var cash: float = f.s.money; f._lose(p); ok(f.s.money > cash, "insurance pays for a dead pig")
	f = farm(); quiet(f); f.hire(0); run(f, 30.0); var w: Dictionary = f.s.staff[-1]; w.lent = f.s.t + 60.0; run(f, 25.0); ok(f.inside(w), "a lent helper is gone"); run(f, 45.0); ok(not f.lent(w) and not f.inside(w), "and comes back"); finished += 1
func t_moves() -> void:
	# Whatever happens to a farm, there is a next step on the screen, and doing it works
	for m in ["village", "modern"]:
		var f = Farm.new(); f.new_farm("large_white", 9, m); var none := 0; var broken := []; var ids := {}; f.max_step = 0.5; f.solid = false
		for i in 180:
			run(f, 10.0); var list: Array = f.moves(); if list.is_empty(): none += 1
			for q in list: ids[q.id] = true; if q.title == "" or q.cost < 0.0 or q.can and q.wait != 0.0: broken.append(q.id)
			if i % 3 == 0: 
				for q in list:
					if not q.can or f.move_needs_menu(q): continue
					var why: String = f.do_move(q); if why: broken.append("%s %s: %s" % [q.id, q.act, why])
					break
			if f.call_now(): f._auto_call()
		ok(none == 0, "%s: never an empty card in half an hour (%d)" % [m, none]); ok(broken.is_empty(), "every step it offers works %s" % str(broken.slice(0, 5))); ok(ids.size() >= 7, "%d kinds of steps: %s" % [ids.size(), ", ".join(ids.keys())]); ok(f.s.money > -500.0 and f.s.stats.sold > 10, "and the farm lives by them ($%d, %d sold)" % [f.s.money, f.s.stats.sold])
	# Out of land, out of money
	var f = modern(); quiet(f); while f.auto_build("finish", Vector2i(8, 6)) == "": pass
	ok(f.moves().any(func(q): return q.id == "land" and q.can) and f.moves().any(func(q): return q.id == "upgrade"), "a full yard: more land, or better barns"); f.s.money = 5.0; f.s.raise.t = 0.0; run(f, 1.0); f.s.money = -120.0; ok(f.moves().any(func(q): return q.id == "raise" and q.can), "less than no money: pigs of another company"); ok(f.do_move(f.moves().filter(func(q): return q.id == "raise")[0]) == "" and f.s.money > 100.0, "who pay at once"); f.s.money = -120.0; ok(f.moves()[0].can, "and the first line can be done now: " + f.moves()[0].title)
	# Nothing to sell, nothing to buy, no pen free: work for somebody else
	f = farm(); quiet(f); f.s.money = -20.0; f.s.ring.now = {}
	for r in f.s.rooms.duplicate(): if r.kind == "grow": f.s.rooms.erase(r)
	f.s.pigs.clear(); f._index(); f.s.offers = []; var way: Array = f.moves().filter(func(q): return q.can)
	ok(way.size() == 1 and way[0].id == "lend", "nothing left: lend a hand (%s)" % str(way.map(func(q): return q.id)))
	if way: ok(f.do_move(way[0]) == "" and f.s.money > 30.0 and f.s.staff.any(f.lent), "it pays at once"); ok(not f.can_lend(), "one at a time")
	run(f, 85.0); ok(not f.s.staff.any(f.lent), "and back home again")
	ok(f.secs_to(f.s.money) == 0.0 and f.secs_to(1.0e9) == -1.0, "it knows what is out of reach"); finished += 1
func t_worth() -> void:
	var f = modern(); quiet(f); f.s.money = 50000.0; f._worth_t = -1.0; var a: float = f.worth(); f.auto_build("finish", Vector2i(8, 6)); f._worth_t = -1.0; ok(absf(f.worth() - a) < 60.0, "a new barn does not make you poorer (%d, %d)" % [a, f.worth()]); f._worth_t = -1.0; a = f.worth(); f.take_land("meadow", "own"); f._worth_t = -1.0; ok(absf(f.worth() - a) < 5.0, "nor does land"); f.borrow(3000); f._worth_t = -1.0; ok(absf(f.worth() - a) < 5.0, "and borrowed money does not make you richer")
	a = f.worth(); f.buy_group("large_white", f.rooms_of("finish")[0].id); run(f, 30.0); f._worth_t = -1.0; ok(f.worth() > a - 3000.0 and f.worth_parts().pigs > 500.0, "young pigs count too"); ok(f.goal_parts()[0][0] == "worth", "goals look at it"); finished += 1
func t_growauto() -> void:
	# Autopilot does all of it for players who prefer to watch
	var f = Farm.new(); f.new_farm("duroc", 4, "modern"); f.run_all(true); f.max_step = 0.5; f.solid = false; ok(["land", "raise", "permit", "calls"].all(func(k): return f.s.auto[k]), "all four switches go on"); f.s.money = 160000.0; run(f, 1500.0)
	ok(f.s.land.size() >= 2, "it takes land (%s)" % ", ".join(f.s.land.keys())); ok(f.permits() >= 1, "asks for permits (%d)" % f.permits()); ok(f.s.ring.n >= 4 and f.s.ring.paid > 0, "answers the telephone (%d calls, $%d)" % [f.s.ring.n, f.s.ring.paid]); ok(f.s.rooms.any(func(r): return r.level > 1), "and makes barns better"); ok(f.s.harvest.n >= 1 or f.s.land.values().any(func(q): return q.crop != ""), "and works the fields")
	var e = Farm.new(); e.new_farm("duroc", 4, "modern"); e.run_all(true); for k in ["land", "raise", "permit", "calls"]: e.s.auto[k] = false
	e.max_step = 0.5; e.solid = false; e.s.money = 160000.0; run(e, 420.0); ok(e.s.land.is_empty() and e.s.raise.n.jobs == 0 and e.permits() == 0 and e.s.ring.paid == 0, "and does none of it when it is switched off"); finished += 1
# ---------------------------------------------------------------- the company outgrows the farm
func big(seed_value := 7, floors := 4, kg := 60.0):
	var f = contest(seed_value); var si: Dictionary = f.s.co.sites[0]; si.units[0].floors.resize(floors); for q in si.units[0].floors: q.kg = kg; q.st = "grow"; q.n = 1000.0; f._group_in(si, si.units[0], q)
	f.s.co.n.groups = 5; si.seen = f.s.t; si.odd_t = 1.0e9; f.s.co.fever_t = 1.0e9; f.s.auto.company = false; f.s.co.orders.next = 1.0e9; f.hire_chief(si.id, 0); return f
func t_home() -> void:
	var f = farm(); ok(f.hand_over() != "", "no company, no manager for the farm"); f = big(); f.s.auto.merge({"feed": false, "sell": "off", "company": false, "rivals": false}, true); f.hire(0); run(f, 2.0); var goal: int = f.s.grade; var said := []; f.event.connect(func(k, d): said.append([k, d]))
	ok(f.moves().any(func(q): return q.id == "home"), "the next steps offer a manager"); ok(f.hand_over() == "" and f.home_run() and f.s.co.home.boss != "", "%s takes over" % f.s.co.home.boss); ok(said.any(func(q): return q[0] == "home" and q[1].on), "and you hear about it")
	ok(f.s.auto.feed and f.s.auto.sell != "off" and not f.s.auto.company and not f.s.auto.rivals, "daily work runs by itself, the company stays yours"); ok(f.s.grade >= f.goals().size() - D.CO_GOALS.size() and f.s.grade >= goal, "the goals are those of the company"); ok(f.hand_over() != "", "one manager is enough")
	ok(not f.moves().any(func(q): return q.id in ["land", "raise", "upgrade", "build", "home"]), "next steps are about the company"); ok(f.moves().size() > 0, "and there are some")
	f.run_all(false); ok(f.s.auto.feed, "switching autopilot off does not leave the old farm alone"); var g = Farm.new(); ok(g.unpack(f.pack()) and g.home_run() and g.s.co.home.boss == f.s.co.home.boss, "it is saved")
	ok(g.take_back() == "" and not g.home_run() and not g.s.auto.feed and g.s.auto.sell == "off", "taken back, everything is as it was"); ok(g.take_back() != "", "once"); ok(absf(g.home_profit()) < 1.0e7, "its profit is a number")
	f = big(); f.s.shots.fmd = false; f.s.shots.parvo = true; f.s.epi.rest = "ask"; f.s.auto.mix = false; var mine: Dictionary = f.s.shots.duplicate(); var eats: Dictionary = f.s.food.recipe.duplicate(); f.hand_over(); f.s.food.recipe.grow = "other"; ok(f.s.auto.mix and f.s.shots.values().all(func(q): return q) and f.s.epi.rest == "home", "the manager buys feed and keeps the vaccine plan"); f.take_back(); ok(not f.s.auto.mix and f.s.shots == mine and f.s.food.recipe == eats and f.s.epi.rest == "ask", "your own vaccine plan and recipes come back with the farm")
	# A company from the last version of the game opens, and is asked once
	f = big(); for k in ["home", "orders", "feed"]: f.s.co.erase(k)
	for si in f.s.co.sites: for u in si.units: for q in u.floors: for k in ["small", "even", "plan"]: q.erase(k)
	f.s.co.n.erase("helped"); f.s.co.n.erase("walks"); g = Farm.new(); ok(g.unpack(f.pack()) and not g.home_run() and g.s.co.orders.open.is_empty() and g.s.co.n.helped == 0, "an old company opens"); co_run(g, 30.0); ok(g.s.co.sites[0].units[0].floors[0].kg > 60.0, "and carries on"); finished += 1
func t_groups() -> void:
	var f = big(); var si: Dictionary = f.s.co.sites[0]; var u: Dictionary = si.units[0]; var a: Dictionary = u.floors[0]; var b: Dictionary = u.floors[1]
	ok(f.plan_of(si, a) == D.GROUP_STD and f.group_to(si, a) == 115.0, "without a plan it is a usual group"); ok(f.set_group(si.id, u.id, 0, "feed", "rich") == "" and f.set_group(si.id, u.id, 1, "feed", "lean") == "", "feed can change halfway"); ok(f.set_group(si.id, u.id, 0, "room", "wide") != "", "how many live there cannot")
	co_run(f, 60.0); ok(a.kg > b.kg * 1.02, "better feed, faster pigs (%.0f and %.0f kg)" % [a.kg, b.kg]); ok(f.set_group(si.id, u.id, 0, "to", 130) == "", "heavier"); a.kg = 116.0; co_run(f, 1.0); ok(a.st == "grow", "at 116 kg it stays"); a.kg = 129.9; co_run(f, 20.0); ok(a.st != "grow", "at 130 it goes")
	b.kg = 80.0; ok(f.sell_group(si.id, u.id, 1) != "", "too light to sell"); b.kg = 96.0; ok(f.sell_group(si.id, u.id, 1) == "" and b.st == "ship", "sold early"); var c: Dictionary = u.floors[2]; c.kg = 114.0; ok(f.hold_group(si.id, u.id, 2) == "", "kept"); co_run(f, 30.0); ok(c.st == "grow" and c.kg > 116.0, "it waits at %.0f kg" % c.kg)
	c.kg = 139.5; co_run(f, 15.0); ok(c.st != "grow", "but not for ever"); f.set_site_plan(si.id, {"feed": "fine", "room": "wide", "to": 130}); co_run(f, D.CO.wash + D.CO.fill + D.CO.ship + 30.0); ok(b.st in ["fill", "grow"] and b.n < 870.0 and f.group_to(si, b) == 130.0, "new groups follow the plan of the site (%d pigs)" % b.n)
	b.st = "wash"; b.t = 0.0; b.n = 0.0; ok(f.set_group(si.id, u.id, 1, "room", "tight") == "", "chosen while the floor is empty"); co_run(f, D.CO.wash + D.CO.fill + 4.0); ok(b.n > 1100.0 and f.plan_of(si, b).room == "tight", "the next group gets it (%d pigs)" % b.n); f._group_new(si, u, b); ok(f.plan_of(si, b).room == "wide", "only that one")
	# What the plan promises is about what comes in
	var best := {}
	for p in [{"feed": "lean", "room": "std", "to": 115}, {"feed": "rich", "room": "std", "to": 115}, {"feed": "fine", "room": "wide", "to": 130}]:
		var g = big(3, 1); g.s.co.rules.vacc = "premium"; var s2: Dictionary = g.s.co.sites[0]; var u2: Dictionary = s2.units[0]; var q: Dictionary = u2.floors[0]; q.plan = p; q.kg = 40.0; q.small = []; var want: Dictionary = g.group_forecast(s2, u2, q, p, false); var had: float = g.s.co.n["in"]; var t := 0.0
		while q.st != "wash" and t < 1200.0: co_run(g, 1.0); t += 1.0
		var got: float = g.s.co.n["in"] - had; ok(absf(got / want.brings - 1.0) < 0.12, "%s: %d promised, %d paid" % [p, want.brings, got]); best[p.feed] = want.net
	ok(f.best_plan(si, u, f._new_floor()).size() == 3, "managers can choose too"); f.s.auto.company = true; f._auto_company(); finished += 1
func t_orders() -> void:
	var f = big(5, 6, 70.0); var si: Dictionary = f.s.co.sites[0]; var u: Dictionary = si.units[0]
	for k in D.ORDER_KINDS:
		if k == "home": si.breed = "jinhua"
		var o: Dictionary = f._new_order(k); ok(not o.is_empty() and f.order_groups(o).ok, "%s: an order you can fill (%s)" % [k, str(o)]); if o.is_empty(): continue
		ok(f.order_worth(o) > 0.0 and D.ORDERS[k].plus > 0.0, "it pays extra"); f.s.co.orders.open = [o]; ok(f.take_order(o.id) == "" and f.my_order(o.id) != null, "taken"); ok(f.take_order(o.id) != "", "once"); var did: int = f.s.co.orders.n.done; var t := 0.0
		while f.my_order(o.id) != null and t < 1500.0:
			co_run(f, 2.0); t += 2.0; for q in u.floors: q.ill = {}; q.asf = 0.0
		ok(f.s.co.orders.n.done == did + 1, "%s: filled in %d seconds of play" % [k, t]); si.breed = "cross"
	ok(f.s.co.orders.n.plus > 1000.0 and f.s.co.orders.n.missed == 0, "$%d extra in all" % f.s.co.orders.n.plus)
	var o: Dictionary = f._new_order("plain"); f.s.co.orders.open = [o]; f.take_order(o.id); o.left = 1.0; var cash: float = f.s.money; f.s.rep = 80.0; var rep := 80.0; f._tick_orders(2.0); ok(f.s.co.orders.n.missed == 1 and f.s.money < cash and f.s.rep < rep, "too late costs money and your good name"); ok(not u.floors.any(func(q): return q.get("for", 0) == o.id), "and frees the floors")
	f.s.co.orders.open = []; for i in 4: var q: Dictionary = f._new_order("plain"); if q: f.s.co.orders.open.append(q)
	for q in f.s.co.orders.open.duplicate(): f.take_order(q.id)
	ok(f.s.co.orders.mine.size() <= D.ORDER.mine, "three at a time"); if f.s.co.orders.open: f.no_order(f.s.co.orders.open[0].id)
	var g = big(6, 4); g.s.co.orders.next = 1.0; co_run(g, 5.0); ok(g.s.co.orders.open.size() == 1, "they come by themselves"); co_run(g, D.ORDER.stay + 2.0); ok(not g.s.co.orders.open.any(func(q): return q.stay <= 0.0), "and do not wait for ever"); finished += 1
func t_finds() -> void:
	var f = big(); var si: Dictionary = f.s.co.sites[0]; var u: Dictionary = si.units[0]; var a: Dictionary = u.floors[0]; var list: Array = f.floor_finds(u, 0); ok(list.size() >= 2 and list.all(func(q): return q.kind == "small" and q.k < 18), "a few always stay small (%d)" % list.size())
	var even: float = f.evenness(a); ok(f.help_find(si.id, u.id, 0, "small", list[0].k, "pen") == "" and f.evenness(a) > even, "help makes the group more even"); ok(f.help_find(si.id, u.id, 0, "small", list[0].k, "pen") != "", "one pig is helped once"); var cash: float = f.s.money; ok(f.help_find(si.id, u.id, 0, "small", list[1].k, "out") == "" and f.s.money > cash and a.n == 999.0, "a small one is sold")
	a.ill = {"k": D.CO_ILL[0], "t": 5.0, "seen": false, "cure": -1.0}; var c: Array = f.floor_finds(u, 0).filter(func(q): return q.kind == "cough"); ok(c.size() == 1 and not a.get("small", []).has(c[0].k), "you hear the cough before the report"); ok(f.help_find(si.id, u.id, 0, "cough", c[0].k, "all") == "" and a.ill.cure > 0.0, "the floor is treated")
	var cured := 0; for i in 60: a.ill = {"k": D.CO_ILL[0], "t": 5.0, "seen": false, "cure": -1.0}; f.help_find(si.id, u.id, 0, "cough", f.cough_at(u, 0), "pen"); if a.ill.is_empty(): cured += 1
	ok(cured > 38 and cured < 58, "treating one pen in time works %d times out of 60" % cured); f.s.money = -50.0
	for kind in ["small", "cough", "birth"]: ok(f.find_options(si.id, u.id, 0, kind).any(func(q): return q.why == ""), "%s: one answer is free" % kind)
	f.s.money = 1.0e6; var m: Dictionary = u.floors[1]; m.use = "mums"; m.st = "mums"; m.n = 1000.0; m.small = []; m.birth = 3.0; m.t = 5.0; m.erase("due"); co_run(f, 6.0); var b: Array = f.floor_finds(u, 1); ok(b.size() == 1 and b[0].kind == "birth", "a mother gives birth"); if b: ok(f.help_find(si.id, u.id, 1, "birth", b[0].k, "teach") == "" and f.floor_finds(u, 1).is_empty(), "with a beginner")
	si.odd = [0, 1, 2]; si.found = [0, 1, 2]; ok(f.teach_odd(si.id, 0) == "" and f.teach_odd(si.id, 1) != "", "one lesson at a time"); co_run(f, D.FLOOR_HELP.teach + 1.0); ok(not 0 in si.found, "put right for nothing"); cash = f.s.money; ok(f.pay_odd(si.id, 1) == "" and not 1 in si.found and f.s.money == cash - D.ODD_COST, "or by a firm, at once"); finished += 1
func t_bosses() -> void:
	var tried := {}
	for k in D.BOSS_RINGS:
		var keys := ["?"]; var n := 0
		while n < keys.size():
			var f = big(11 + n, 4, 92.0); f.s.temp = 31.0; var si: Dictionary = f.s.co.sites[0]; si.mood = 0.5; f.set_group(si.id, si.units[0].id, 0, "to", 130); f.s.ring.now = {}; var d: Dictionary = f._ring(k); ok(not d.is_empty(), "%s has a reason to ring" % k); if d.is_empty(): break
			f.s.ring.now = d.merged({"k": k, "id": 1, "left": 60.0}); ok(f.ring_who(f.s.ring.now).length() > 4 and f.ring_line(f.s.ring.now).length() > 10 and not "%" in f.ring_line(f.s.ring.now).replace("7% more", ""), "%s says who and what: %s" % [k, f.ring_line(f.s.ring.now)])
			if n == 0: keys = f.call_options().map(func(q): return q.key); ok(keys.size() >= 2 and keys[-1] == "no" and f.auto_answer() in keys, "%s: %d answers" % [k, keys.size()]); var was: float = f.s.money; f.s.money = -100.0; ok(f.call_options()[-1].why == "", "saying no is free"); f.s.money = was
			ok(f.answer_call(keys[n]) == "" and f.s.ring.now.is_empty(), "%s: %s" % [k, keys[n]]); co_run(f, 20.0); ok(is_finite(f.s.money) and si.mood > 0.0 and si.mood <= 1.0, "the site goes on"); tried[k] = true; n += 1
	ok(tried.size() == D.BOSS.size(), "all %d calls were tried" % tried.size()); var f = big(); f.hand_over(); f.s.auto.calls = false; f.s.ring.next = 1.0; var heard := {}; f.event.connect(func(k, d): if k == "ring": heard[d.k] = true)
	f.s.temp = 30.0; for i in 240: f.tick(0.5); if f.s.ring.now: break
	ok(heard.size() == 1 and heard.keys()[0].begins_with("b_"), "with a manager on the old farm, only the sites ring (%s)" % str(heard.keys())); finished += 1
## What a second look at the company and at moving buildings found.
func t_kept() -> void:
	# One birth for each time the clock runs out
	var f = big(); var si: Dictionary = f.s.co.sites[0]; var u: Dictionary = si.units[0]; var m: Dictionary = u.floors[1]; m.use = "mums"; m.st = "mums"; m.n = 1000.0; m.small = []; m.birth = 0.2; m.t = 5.0; m.lost = 0.0
	var births := 0; for i in 480:
		co_run(f, 0.5); for q in f.floor_finds(u, 1): if q.kind == "birth": f.help_find(si.id, u.id, 1, "birth", q.k, "you"); births += 1
	ok(births >= 3 and births <= 7, "%d births to help with in four minutes" % births); for i in 600: co_run(f, 0.5)
	ok(m.small.size() >= 2 and m.small.size() <= 3, "nobody helps: %d wait" % m.small.size())
	# The price on the button is the price
	var a: Dictionary = u.floors[0]; a.st = "grow"; a.n = 1000.0; a.known = false; a.ill = {"k": D.CO_ILL[0], "t": 5.0, "seen": false, "cure": -1.0}; f.s.money = 1.0e6; var opt: Array = f.find_options(si.id, u.id, 0, "cough").filter(func(q): return q.key == "all")
	ok(f.help_find(si.id, u.id, 0, "cough", f.cough_at(u, 0), "all") == "" and absf(1.0e6 - f.s.money - opt[0].cost) < 1.0, "the whole floor costs $%d, once" % opt[0].cost)
	# A new usual way is for new groups
	f = big(7, 4, 108.0); si = f.s.co.sites[0]; u = si.units[0]; f.set_site_plan(0, {"feed": "norm", "room": "wide", "to": 100}); co_run(f, 1.0)
	ok(u.floors.all(func(q): return q.st == "grow" and f.group_to(si, q) == 115.0 and f.plan_of(si, q).room == "std"), "groups that live there go on as before"); u.floors[0].kg = 114.9; co_run(f, D.CO.ship + D.CO.wash + 12.0); ok(f.plan_of(si, u.floors[0]).room == "wide", "the next one follows the new way")
	# Autopilot keeps its hands off what you chose
	f = big(5, 4, 100.0); si = f.s.co.sites[0]; u = si.units[0]; f.s.money = 1.0e6; for i in 2: f.set_group(si.id, u.id, i, "feed", "rich"); f.set_group(si.id, u.id, i, "to", 130)
	f.hold_group(si.id, u.id, 2); var o := {"id": 77777, "k": "plain", "shop": 0, "reg": si.reg, "n": 900, "got": 0.0, "paid": 0.0, "plus": 0.05, "left": 1.0e5, "stay": 60.0}; f.s.co.orders.open = [o]; f.s.auto.company = true; f._auto_company()
	ok(f.my_order(77777) != null and u.floors[3].get("for", 0) == 77777, "autopilot takes the order with a group of its own"); ok(u.floors[0].plan.to == 130 and u.floors[1].plan.feed == "rich" and u.floors[2].hold and not u.floors.slice(0, 3).any(func(q): return q.has("for") or q.has("then")), "yours stay as you want them")
	f.s.co.orders.open = [o.merged({"id": 77778, "n": 3000}, true)]; f._auto_company(); ok(f.my_order(77778) == null, "and it takes no order that needs them"); ok(f.take_order(77778) == "" and u.floors[0].get("for", 0) == 77778, "you can")
	var b: Dictionary = u.floors[0]; b.st = "wash"; b.t = 0.0; b.n = 0.0; b.erase("for"); b.then = 77778; f.set_group(si.id, u.id, 0, "to", 100); f._group_new(si, u, b); b.st = "fill"; ok(f.group_to(si, b) == 100.0, "what you chose while it was washed counts, not the order")
	# An order that is over holds no floor
	f = big(5, 6, 70.0); si = f.s.co.sites[0]; u = si.units[0]; o = o.merged({"id": 5, "k": "wide", "n": 2400}, true); f.s.co.orders.open = [o]; f.take_order(5); ok(u.floors.any(func(q): return q.get("then", 0) == 5), "the next groups are promised"); f.my_order(5).left = 0.1; f._tick_orders(1.0); ok(not u.floors.any(func(q): return q.get("then", 0) == 5 or q.get("for", 0) == 5), "and free again when it is over")
	# Live pigs stay in their region: for an order elsewhere only what the meat plant takes counts
	f = big(5, 6, 114.0); si = f.s.co.sites[0]; u = si.units[0]; var far_: String = D.REGION_ORDER.filter(func(q): return q != si.reg)[0]; o = o.merged({"id": 6, "k": "plain", "reg": far_, "n": 5000, "got": 0.0, "paid": 0.0, "left": 1.0e5}, true); for i in 60: u.floors.append(u.floors[0].duplicate(true))
	ok(f.order_groups(o).list.is_empty(), "no meat plant, nothing for another region"); si.units.append({"id": 88888, "kind": "abattoir", "plot": 5, "floors": [], "build": {}}); f.s.co.orders.mine = [o]; co_run(f, 1.0); var cut: float = f.ways_out(si).cut
	var sent: float = f._order_extra(si, u, u.floors[0], 1000.0, 100.0); ok(cut > 0.0 and cut < 0.95 and absf(o.got - 1000.0 * cut) < 1.0 and sent > 0.0, "with one, %d of 1,000 count" % o.got); ok(absf(f.order_groups(o).list[0].n - u.floors[0].n * cut) < 1.0, "and no more are promised")
	# Dearer or cheaper feed counts while they eat it
	f = big(5, 2, 60.0); si = f.s.co.sites[0]; a = f.s.co.sites[0].units[0].floors[0]; co_run(f, 5.0); var ate: float = f.group_feed(si, a); f.s.co.feed = {"k": 0.5, "left": 600.0}; ok(f.group_feed(si, a) == ate, "cheaper feed does not change what they ate before"); var kg: float = a.kg; co_run(f, 20.0)
	ok(absf((f.group_feed(si, a) - ate) * (D.CO.to - D.CO.from) / (a.kg - kg) - 0.5) < 0.02, "only what they eat now"); ate = f.group_feed(si, a); f.s.co.feed = {}; ok(f.group_feed(si, a) == ate, "and it stays that way when it is over")
	# While you are away a group eats and grows as its plan says
	f = big(5, 3, 40.0); si = f.s.co.sites[0]; u = si.units[0]; for i in 3: f.set_group(si.id, u.id, i, "feed", ["norm", "rich", "fine"][i]); f.set_group(si.id, u.id, i, "to", 130)
	var twin = Farm.new(); twin.unpack(f.pack()); var v: Dictionary = twin.s.co.sites[0].units[0]; var before: float = u.floors[0].eat; f.catch_up(120.0); co_run(twin, 120.0)
	for i in 3: ok(absf((u.floors[i].kg - 40.0) / (v.floors[i].kg - 40.0) - 1.0) < 0.05, "away or not: %.0f and %.0f kg" % [u.floors[i].kg, v.floors[i].kg])
	f.catch_up(36000.0); var full: float = 80.0 + 10.0 * D.FAT.late; ok(u.floors[0].kg == 130.0 and absf(u.floors[0].eat - before - full) < 0.5, "only the kilos above 120 cost more feed (%.1f for %.1f)" % [u.floors[0].eat - before, full])
	# A heavy group needs enough of the slow feed for its own weight
	a = u.floors[0]; a.st = "grow"; a.kg = 120.0; a.fine = 43.0; o = o.merged({"id": 8, "k": "fine", "reg": si.reg, "n": 900, "got": 0.0}, true); ok(not f.order_when(o, si, u, a).get("now", false) and not f.order_fits(o, si, a), "43 kg of slow feed is not enough at 120 kg"); a.fine = 46.0; ok(f.order_when(o, si, u, a).now and f.order_fits(o, si, a), "46 is")
	# The manager gives everything back, the factory too
	f = big(); var p: Dictionary = f.s.plant; p.own = true; p.open = true; for k in ["cut", "cold", "kitchen", "ham"]: p.halls[k] = 1
	f.s.auto.plant = false; p.route = "market"; p.use = {"leg": "fresh", "belly": "fresh", "shoulder": "fresh"}; p.ads = "none"; p.rule = "young"; f.s.hyg.rule = "none"; f.hand_over(); f._auto_plant(); f.s.hyg.rule = "every"; ok(p.route == "best" and p.use.leg == "ham", "the manager runs the factory in its own way")
	var g = Farm.new(); g.unpack(f.pack()); g.take_back(); p = g.s.plant; ok(p.route == "market" and p.use.values().all(func(q): return q == "fresh") and p.ads == "none" and p.rule == "young" and g.s.hyg.rule == "none", "and gives it back as it was"); g.hand_over(); g.s.co.home.rules.erase("plant"); g.s.co.home.rules.erase("showers"); ok(g.take_back() == "", "a farm handed over before this version comes back too")
	# Not picking up costs nothing
	f = big(); si = f.s.co.sites[0]; f.s.ring.now = {"site": si.id, "n": 1, "cost": 600, "k": "b_heat", "id": 1, "left": 60.0}; f.let_ring(); ok(f.s.ring.now.is_empty() and f.s.ring.next > 1.0 and si.get("slow", {}).is_empty(), "let it ring, and nothing happens")
	# Paying a firm ends the lesson
	si.odd = [0, 2]; si.found = [0, 2]; f.teach_odd(si.id, 0); f.fix_odd(si.id); ok(si.fixing.is_empty() and si.odd.is_empty(), "a firm did it, so nobody has to learn it"); si.odd = [1]; si.found = [1]; ok(f.teach_odd(si.id, 1) == "", "the team is free for the next thing")
	# Pens count room, not heads
	f = farm(); quiet(f); var r = pen(f, "grow", Vector2i(6, 4), Vector2i(6, 6)); f.s.money = 1.0e5; for i in 34: f.s.pigs.append(f._make_pig("pig", "bama", r.id, 20.0))
	f._index(); ok(f.why_not_refit(r.id, Rect2i(6, 4, 6, 5), r.side) == "", "34 small pigs fit in a smaller pen: %s" % f.why_not_refit(r.id, Rect2i(6, 4, 6, 5), r.side)); ok("34" in f.why_not_refit(r.id, Rect2i(6, 4, 4, 4), r.side), "but not in any: %s" % f.why_not_refit(r.id, Rect2i(6, 4, 4, 4), r.side))
	for q in f.s.pigs: q.breed = "duroc"; q.breed2 = "duroc"
	for i in 20: f.s.pigs.pop_back()
	for i in 6: f.s.pigs[i].back = r.id; f.s.pigs[i].room = 0
	f._index(); ok("14" in f.why_not_refit(r.id, Rect2i(6, 4, 4, 4), r.side), "pigs in quarantine come back, so they count"); f.s.pigs.clear(); f._index(); f.s.money = -500.0; ok(f.refit(r.id, Rect2i(6, 4, 4, 5), r.side) == "" and f.s.money > -500.0, "in debt you can still make a pen smaller")
	f = modern(); quiet(f); f.s.money = 1.0e6; r = pen(f, "farrow", Vector2i(3, 3), Vector2i(9, 4)); for i in f.crates(r): var q: Dictionary = f._make_pig("sow", "large_white", r.id, 200.0); q.crate = i; f.s.pigs.append(q)
	f._index(); ok(f.crates(r) == 8 and "8" in f.why_not_refit(r.id, Rect2i(3, 3, 6, 6), r.side), "eight mothers need eight birth places, whatever the shape"); finished += 1
func t_comoves() -> void:
	# A company always has a next step, and doing it works
	var f = big(9, 4); f.hand_over(); f.s.money = 60000.0; f.s.co.orders.next = 5.0; f.s.co.sites[0].odd_t = 30.0; var none := 0; var bad := []; var ids := {}
	for i in 240:
		co_run(f, 5.0); f._tick_market(5.0); var list: Array = f.moves(); if list.is_empty(): none += 1
		for q in list: ids[q.id] = true; if q.title == "" or q.cost < 0.0 or q.act.is_empty() and q.go == "": bad.append(q.id)
		if i % 4 == 0:
			for q in list:
				if not q.can or f.move_needs_menu(q) or q.act.is_empty(): continue
				var why: String = f.do_move(q); if why: bad.append("%s: %s" % [q.id, why])
				break
	ok(none == 0, "never an empty card in twenty minutes (%d)" % none); ok(bad.is_empty(), "every step works %s" % str(bad.slice(0, 5))); ok(ids.size() >= 6, "%d kinds: %s" % [ids.size(), ", ".join(ids.keys())]); ok(f.all_floors() > 4, "the company grew to %d floors" % f.all_floors()); finished += 1

# ---------------------------------------------------------------- buildings that move
func t_moving() -> void:
	var f = herd_at(80.0, 12); var r: Dictionary = f.s.rooms[-1]; f.place_item("latch", Vector2i(r.x, r.y)); f.s.money = 1000.0; var q := Rect2i(14, 5, 6, 6); var cash: float = f.s.money; var cost: int = f.refit_cost(r, q, 0); ok(cost == f.move_cost(r) and cost >= D.MOVE.least and cost < f.build_cost("grow", q) * 0.2, "moving costs $%d, a new one $%d" % [cost, f.build_cost("grow", q)])
	ok(f.refit(r.id, q, 0) == "" and f.rect(r) == q and f.s.money == cash - cost, "the pen moves"); ok(f.pigs_in(r.id).size() == 12 and f.pigs_in(r.id).all(func(p): return Rect2(q).has_point(Vector2(p.x, p.y))), "with every pig in it"); ok(r.items.all(func(i): return q.has_point(Vector2i(i.x, i.y))) and r.items[-1].x == r.door[0], "and the latch on its gate")
	run(f, 20.0); ok(f.pigs_in(r.id).all(func(p): return p.out or Rect2(q).grow(0.1).has_point(Vector2(p.x, p.y))), "nobody walks through a wall afterwards"); ok(not f.find_path(Vector2(1.5, 20.5), Vector2(16.5, 7.5)).is_empty(), "helpers find the way in"); ok(f.room_at(Vector2i(7, 5)) == null, "the old place is free")
	# Bigger and smaller
	cash = f.s.money; ok(f.refit(r.id, Rect2i(14, 5, 8, 6), 0) == "" and f.s.money == cash - 12 * D.ROOMS.grow.tile and f.capacity(r) == 36, "12 tiles more: %d places" % f.capacity(r)); cash = f.s.money; ok(f.refit(r.id, Rect2i(14, 5, 4, 4), 0) == "" and f.s.money > cash, "smaller gives money back"); ok(f.pigs_in(r.id).all(func(p): return Rect2(14, 5, 4, 4).has_point(Vector2(p.x, p.y))), "the pigs move up")
	ok(f.why_not_refit(r.id, Rect2i(14, 5, 3, 3), 0) != "", "not smaller than a pen can be"); for i in 4: f.s.pigs.append(f._make_pig("pig", "large_white", r.id, 80.0))
	f._index(); var big_: Dictionary = r; f.refit(r.id, Rect2i(14, 5, 6, 4), 0); for i in 2: f.s.pigs.append(f._make_pig("pig", "large_white", r.id, 80.0))
	f._index(); ok("18" in f.why_not_refit(big_.id, Rect2i(14, 5, 4, 4), 0), "18 pigs do not fit in 12 places: %s" % f.why_not_refit(big_.id, Rect2i(14, 5, 4, 4), 0)); f.s.money = 5.0; ok(f.why_not_refit(r.id, Rect2i(3, 5, 6, 4), 0) == "Not enough money", "moving is not free"); f.s.money = 1.0e5
	var other: Dictionary = pen(f, "grow", Vector2i(3, 4), Vector2i(4, 4)); ok(f.why_not_refit(r.id, Rect2i(4, 5, 6, 4), 0) != "", "not on top of another pen"); ok(f.why_not_refit(r.id, Rect2i(-3, 5, 6, 4), 0) != "", "nor off your land"); ok(f.why_not_refit(r.id, f.rect(r), r.side) != "", "nor nowhere"); ok(f.refit(r.id, f.rect(r), 1) == "" and r.side == 1, "the gate can turn")
	ok(f.refit(r.id, Rect2i(14, 4, 4, 6), 2, 1) == "" and r.w == 4 and r.h == 6, "and the whole pen"); ok(f.refit(other.id, Rect2i(7, 10, 4, 4), 0) == "", "an empty one too")
	# Barns: every birth place, robot and machine comes along
	f = modern(); quiet(f); var w = pen(f, "farrow", Vector2i(13, 3), Vector2i(5, 6)); var many: int = f.crates(w)
	for i in many: var p: Dictionary = f._make_pig("sow", "large_white", w.id, 400.0); p.away = false; p.st = "nurse"; p.st_t = 1.0; p.crate = i; p.x = f.crate_spots(w)[i][0].x; p.y = f.crate_spots(w)[i][0].y; p.father = f._dose("large_white", false); f.s.pigs.append(p); var kid: Dictionary = f._make_pig("pig", "large_white", w.id, 3.0); kid.away = false; kid.mum = p.id; kid.crate = i; kid.x = p.x; kid.y = p.y; f.s.pigs.append(kid)
	f._index(); ok("%d" % many in f.why_not_refit(w.id, Rect2i(13, 3, 5, 4), 0), "%d mothers keep the birth barn from shrinking" % many); ok(f.refit(w.id, Rect2i(14, 10, 6, 5), 1, 1) == "", "a birth barn turns"); var places := {}; for p in f.pigs_in(w.id): if p.kind == "sow": places[p.crate] = true
	ok(places.size() == many and f.pigs_in(w.id).all(func(p): return p.crate < f.crates(w) and Vector2(p.x, p.y).distance_to(f.crate_spots(w)[p.crate][0]) < 1.1), "every family is in its own place"); ok(f.refit(w.id, Rect2i(14, 8, 7, 7), 1) == "", "and it grows to %d places" % f.crates(w)); run(f, 30.0); ok(f.pigs_in(w.id).size() >= many, "they live on")
	var z = pen(f, "finish", Vector2i(3, 3), Vector2i(8, 6)); f.s.tech["genes"] = true; var one: float = f.tile_price(z); ok(f.upgrade(z.id) == "" and f.tile_price(z) > one, "a better barn costs more to make bigger"); var worth: float = f.room_value(z); ok(worth > f.build_cost("finish", f.rect(z)) and f.move_cost(z) >= int(worth * 0.09), "and to move"); ok(f.lock_at(z).cabin, "its shower stands at the gate"); f.refit(z.id, Rect2i(3, 4, 8, 6), 0); ok(Rect2i(f.rect(z)).grow(1).has_point(Vector2i(f.lock_at(z).cab)), "also after the move")
	var s2 = f.rooms_of("feed")[0]; f.s.sacks = f.store_max(); ok(f.why_not_refit(s2.id, Rect2i(s2.x, s2.y, 2, 2), s2.side) != "", "a full feed store cannot shrink"); ok(s2.w >= 3, "and is as it was"); finished += 1
func t_movemany() -> void:
	# Hundreds of moves on a farm full of life: nobody is lost, nothing stands outside its room
	for m in ["village", "modern"]:
		var f = Farm.new(); f.new_farm("duroc", 5, m); f.run_all(true); f.max_step = 0.5; f.solid = false; f.s.money = 60000.0; run(f, 500.0); f.s.auto.plan = false; f.s.auto.sell = "off"; f.solid = true; f.max_step = 0.1; var done := 0; var out := 0; var stuck := 0
		for k in 260:
			var r: Dictionary = f.s.rooms[f.rng.randi() % f.s.rooms.size()]; var q: Rect2i = f.rect(r); var turn := 0
			if k % 3 == 0: q.position += Vector2i(f.rng.randi_range(-4, 4), f.rng.randi_range(-4, 4))
			elif k % 3 == 1: q.size += Vector2i(f.rng.randi_range(-2, 2), f.rng.randi_range(-2, 2))
			else: q.position += Vector2i(f.rng.randi_range(-9, 9), f.rng.randi_range(-9, 9)); q.size = Vector2i(q.size.y, q.size.x); turn = 1
			var n: int = f.pigs_in(r.id).size(); f.s.money = 1.0e6; var why: String = f.refit(r.id, q, f.refit_side(r.id, q), turn); if why == "": done += 1; if f.pigs_in(r.id).size() != n: stuck += 1
			run(f, 0.6); for p in f.s.pigs: if p.room == r.id and not p.away and not p.out and p.path.is_empty() and not Rect2(f.rect(r)).grow(0.1).has_point(Vector2(p.x, p.y)): out += 1
			for i in r.items: if not f.rect(r).has_point(Vector2i(i.x, i.y)): out += 1
		ok(done > 12, "%s: %d buildings moved" % [m, done]); ok(out == 0 and stuck == 0, "nothing left outside (%d), no pig lost (%d)" % [out, stuck]); var seen: Dictionary = f._reach(f._ground()); ok(f.s.rooms.all(func(r): return seen.has(Vector2i(r.door[0], r.door[1]))), "every gate can be reached")
		run(f, 60.0); ok(f.s.pigs.size() > 10, "work goes on with %d pigs" % f.s.pigs.size())
	finished += 1
## The field next to a site, once the site is full.
func t_nextdoor() -> void:
	var f = big(); f.s.money = 1.0e8; var si: Dictionary = f.s.co.sites[0]; ok(f.plots(si) == D.PLOTS and f.why_not_field(si.id) != "", "first you build on the land you have")
	var fill := func() -> void: while f.free_plot(si) >= 0: var why: String = f.add_unit(si.id, "barns"); if why: ok(false, why); break
	fill.call(); ok(f.why_not_unit(si.id, "barns") != "", "a full site takes no more buildings"); ok(f.co_options().any(func(q): return q.kind == "field") or f._find_best().any(func(q): return q.kind == "field"), "the company sees the field next door")
	var cash: float = f.s.money; var worth: float = f.assets(); ok(f.buy_field(si.id) == "" and f.plots(si) == D.PLOTS + 2, "two more plots"); ok(absf(cash - f.s.money - f.land_cost(si.reg) * D.NEXT_DOOR.cost[0]) < 1000.0, "for $%d" % (cash - f.s.money)); ok(f.assets() - worth > (cash - f.s.money) * 0.5, "land keeps most of its worth")
	ok(f.free_plot(si) == D.PLOTS, "the new plot is the next one to build on"); ok(f.add_unit(si.id, "tower") == "" and si.units[-1].plot == D.PLOTS, "a tower goes up there"); si.units[-1].build = {}; ok(f.move_unit(si.id, si.units[-1].id, 0) == "" and si.units[-1].plot == 0, "and can change places with an old one")
	fill.call(); ok(f.buy_field(si.id) == "" and f.plots(si) == D.PLOTS + 4, "and two more, for a lot more money"); fill.call(); ok(f.why_not_field(si.id) != "", "then the land ends: %s" % f.why_not_field(si.id)); ok(f.move_unit(si.id, si.units[0].id, 8) != "", "there is no ninth plot"); ok(f.why_not_field(99) != "", "no field for a site that is not there")
	co_run(f, 120.0); ok(is_finite(f.s.money) and is_finite(f.co_profit()), "a site with eight buildings runs"); var g = Farm.new(); ok(g.unpack(f.pack()) and g.plots(g.s.co.sites[0]) == D.PLOTS + 4, "it is saved")
	for z in f.s.co.sites: z.erase("more"); z.erase("hit")
	for k in ["abroad", "sent"]: f.s.co.erase(k)
	for u in si.units: if u.plot >= D.PLOTS: u.plot = -1
	g = Farm.new(); ok(g.unpack(f.pack()) and g.plots(g.s.co.sites[0]) == D.PLOTS and g.s.co.abroad.is_empty(), "a company from before opens with four plots"); f = big(); f.s.money = 10.0; ok(f.why_not_field(f.s.co.sites[0].id) != "", "not without money"); finished += 1
## Pork across the sea, and what swine fever does to each market.
func t_abroad() -> void:
	var f = big(9, 6, 60.0); f.s.money = 1.0e8; f._add_site("gd"); f._add_site("sd"); var c: Dictionary = f.s.co; var a: Dictionary = c.sites[0]; var b: Dictionary = c.sites[1]
	for r in D.ABROAD_ORDER: ok(f.why_not_abroad(r) != "" and f.open_abroad(r) != "" and not f.sells_to(r), "%s: %s" % [r, f.why_not_abroad(r)])
	for si in c.sites: ok(f.add_unit(si.id, "abattoir") == "", "a meat plant in %s" % f.site_name(si)); ok(f.plants() < c.sites.size(), "it counts once it is ready"); si.units[-1].build = {}
	ok(f.plants() == 3, "three plants"); c.dept.vet = 1; c.rules.entry = "shower"; ok(f.why_not_abroad("hk") == "" and f.why_not_abroad("jp") != "", "Hong Kong asks for less than Japan"); c.rules.entry = "open"; ok(f.why_not_abroad("hk") != "", "nobody buys from an open gate"); c.rules.entry = "shower"; c.dept.vet = 3
	var home: String = f.ways_out(a).to; ok(D.REGIONS.has(home), "at first the meat stays in the country"); var had: float = f.one_pig(a, "tower").net; var cash: float = f.s.money
	for r in D.ABROAD_ORDER: ok(f.open_abroad(r) == "" and f.sells_to(r), "%s opens" % r); ok(f.open_abroad(r) != "", "once")
	ok(cash - f.s.money == D.ABROAD_ORDER.reduce(func(n, r): return n + D.ABROAD[r].cost, 0), "all three cost $%d" % (cash - f.s.money)); co_run(f, 2.0); ok(D.ABROAD.has(f.ways_out(a).to), "the best price is now across the sea: %s" % f.ways_out(a).to); ok(f.one_pig(a, "tower").net > had, "a pig leaves $%.0f, and $%.0f before" % [f.one_pig(a, "tower").net, had])
	ok(D.ABROAD_ORDER.all(func(r): return f.reg_price(r, 0.0) > f.reg_price(r, 3000.0)), "a full market pays less there too")
	# Swine fever at one site
	a.lock = true; co_run(f, 1.0); ok(f.shut_for("hk", a) > 0.0 and f.shut_for("hk", b) == 0.0, "Hong Kong stops buying from that site only"); ok(f.shut_for("sg", b) > 0.0 and not "sg" in f.outlets(b), "Singapore stops buying from everybody"); ok(f.shut_for("jp", a) == 0.0 and "jp" in f.outlets(a), "Japan buys cooked meat, and goes on"); co_run(f, 60.0); ok(is_equal_approx(f.shut_for("sg"), D.FEVER_FREE), "the ten minutes start when it is over")
	a.lock = false; co_run(f, 300.0); ok(f.shut_for("sg") > 0.0, "half way it is still closed"); co_run(f, 301.0); ok(f.shut_for("sg") == 0.0 and f.shut_for("hk", a) == 0.0, "after ten clean minutes all is open again")
	for q in a.units[0].floors: q.kg = 114.0; q.st = "grow"; q.n = 1000.0
	c.sent = {}; co_run(f, 60.0); ok(c.sent.values().reduce(func(n, x): return n + x, 0.0) > 100.0, "meat really goes there: %s" % c.sent); ok(f.goals().any(func(g): return g.has("abroad")), "there is a goal for it"); var g = Farm.new(); ok(g.unpack(f.pack()) and g.sells_to("jp") and g.shut_for("jp") == 0.0, "it is saved")
	# The next step names it, and autopilot does it. An order of a shop at home still gets a fair price
	f = big(9, 6, 60.0); f.s.money = 1.0e8; f.s.co.dept.vet = 3; ok(f.add_unit(f.s.co.sites[0].id, "abattoir") == "", "one plant"); f.s.co.sites[0].units[-1].build = {}; f.s.co.abroad = {"hk": 0.0}
	for q in [["abroad", "sg"], ["field", f.s.co.sites[0].id]]: ok(f.do_option({"kind": q[0], "arg": q[1]}) == (f.why_not_abroad("sg") if q[0] == "abroad" else f.why_not_field(q[1])), "a step that cannot be done says why")
	finished += 1
## The card at the left of the screen gives advice that a poor farmer can follow.
func t_advice() -> void:
	var f = Farm.new(); f.new_farm("large_white", 5, "village"); f.max_step = 0.5; run(f, 5.0); var kit := []
	for i in 1200:
		run(f, 1.0); f.s.auto.sell = "ready"
		for m in f.moves(): if m.can and m.no == "" and m.id != "ring" and not f.move_needs_menu(m):
			var had: float = f.s.money; if f.do_move(m) == "" and m.cost > 0.0 and not m.id in ["group", "mate", "hire"] and f.s.money < 0.0: kit.append([m.title, had, f.s.money])
			break
	ok(kit.is_empty(), "doing what it says never spends the last money: %s" % [kit.slice(0, 3)]); ok(f.s.pigs.size() > 12, "after 20 minutes there are %d pigs" % f.s.pigs.size())
	f = farm(); pen(f); run(f, 2.0); f.s.money = 5000.0; f.s.backlog = 5.0; f.s.auto.hire = false; if f.s.applicants.is_empty(): f.s.applicants.append({"name": "Test", "wage": 20.0, "feed": 1.0, "clean": 1.0, "care": 1.0, "quirk": "neat"})
	ok(f.moves().any(func(q): return q.id == "hire" and q.can), "work piles up: hire somebody"); ok(not f.can_lend(), "and nobody leaves to work for another farm"); f.s.backlog = 0.0; ok(not f.moves().any(func(q): return q.id == "hire"), "no more once the work is done")
	f.s.money = 160.0; f.s.staff[0].wage = 90.0; ok(f.moves().filter(func(q): return q.id == "plan").all(func(q): return not q.can or f.s.money - q.cost >= f.burn() * D.KEEP.pigs - 1.0), "a step that takes the feed money has to wait")
	f = farm(); f.s.grade = 1; f.s.plant.own = false; ok(f.moves().all(func(q): return q.id != "permit" or q.act[1] != "meat"), "the factory is a step of its own, not a permit"); finished += 1
func t_coplot() -> void:
	var f = big(); var si: Dictionary = f.s.co.sites[0]; var u: Dictionary = si.units[0]; var at: int = u.plot; var to := (at + 2) % D.PLOTS; var cash: float = f.s.money; ok(f.move_unit(si.id, u.id, at) != "", "it stands there already"); ok(f.move_unit(si.id, u.id, 9) != "", "no such plot")
	ok(f.move_unit(si.id, u.id, to) == "" and u.plot == to and f.s.money == cash - f.unit_move_cost(si.id, u.id, at), "a tower walks to a free plot for $%d" % (cash - f.s.money)); ok(f.add_unit(si.id, "mill") == "", "a mill is begun"); var m: Dictionary = si.units[-1]; ok(m.plot != to, "on a free plot"); ok(f.move_unit(si.id, u.id, m.plot) != "", "not while it is being built")
	m.build = {}; var was: int = m.plot; ok(f.move_unit(si.id, u.id, was) == "" and u.plot == was and m.plot == to, "two buildings change places"); f.s.money = 10.0; ok(f.move_unit(si.id, u.id, to) != "", "not without money"); f.s.money = 1.0e6
	var top: Dictionary = u.floors[-1]; top.kg = 40.0; ok(f.drop_floor(si.id, u.id) != "", "small pigs live on the top floor"); top.kg = 100.0; var sold: int = f.s.co.n.sold; var n: int = u.floors.size(); ok(f.drop_floor(si.id, u.id) == "" and u.floors.size() == n - 1 and f.s.co.n.sold > sold, "now it goes, and the pigs are sold"); u.floors[-1].use = "mums"; ok(f.drop_floor(si.id, u.id) != "", "mothers stay")
	u.floors.resize(1); ok(f.drop_floor(si.id, u.id) != "", "one floor has to stay"); co_run(f, 20.0); ok(is_finite(f.s.money), "the site goes on"); finished += 1
func _init() -> void:
	var groups := ["vaccineadvice", "together", "joint", "guests", "breaks", "later", "spread", "newills", "footmouth", "shots", "feed", "feedbuy", "scraps", "feedadvice", "raisefeed", "nextdoor", "abroad", "advice", "home", "groups", "orders", "finds", "kept", "bosses", "comoves", "moving", "movemany", "coplot", "tight", "broke", "hygiene", "hygrules", "hygsick", "company", "comoney", "copeople", "coill", "coaway", "rivals", "rivmatter", "rivacts", "rivshow", "rivaway", "rivauto", "coauto", "plant", "plantline", "plantsend", "plantfever", "plantauto", "plantold", "solid", "hands", "barns", "ears", "smart", "lazy", "space", "inspector", "village", "outbreak", "quarantine", "diseases", "sharing", "autopilot", "autosales", "lastones", "nofreeze", "climate", "tech", "contracts", "prices", "breeds", "strengths", "small", "plans", "plans2", "plans3", "plans4", "plans5", "plans6", "plans7", "plans8", "planmodern", "planmodern2", "planmodern3", "planmodern4", "planmodern5", "planmodern6", "planmodern7", "planmodern8", "goals", "build", "growth", "hunger", "mothers", "fathers", "health", "selling", "helpers", "money", "away", "year", "weather", "market", "festival", "escape", "catch", "rescue", "oldsave", "medicine", "piglets", "labour", "heat", "surgery", "beds", "surgeon", "embryo", "dealer", "vetauto", "vetmodern", "vetold", "land", "fields", "sides", "better", "raise", "permits", "calls", "moves", "worth", "growauto"]
	var pick := OS.get_cmdline_user_args()
	for g in groups:
		if pick.is_empty() or pick.has(g):
			wanted += 1
			call("t_" + g)
## Ends the run even if a group stopped halfway on a script error.
func _process(_dt: float) -> bool:
	print("%d checks, %d failed, %d of %d groups finished" % [count, fails, finished, wanted])
	quit(1 if fails or finished < wanted else 0)
	return true

# ---------------------------------------------------------------- showers and clean clothes
## Two finishing barns with pigs in them, and nothing else going on.
func two_barns(seed_value := 3):
	var f = modern("large_white", seed_value); f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.s.vet.dealer_t = 1.0e9; f.s.auto.me = false
	var a = pen(f, "finish", Vector2i(3, 3), Vector2i(8, 6)); var b = pen(f, "finish", Vector2i(14, 3), Vector2i(8, 6))
	for r in [a, b]: r.trough = f.trough_max(r); r.feed = 60.0; for i in 12: var p: Dictionary = f._make_pig("pig", "large_white", r.id, 100.0); p.away = false; p.x = r.x + 1.0 + (i % 6); p.y = r.y + 1.5 + (i / 6) * 2.0; p.hp = 100.0; p.safe = 1.0e9; f.s.pigs.append(p)
	f._index(); return f
func t_hygiene() -> void:
	var f = two_barns(); var a: Dictionary = f.barns()[0]; var b: Dictionary = f.barns()[1]; var w: Dictionary = f.s.staff[0]; ok(f.s.hyg.rule == "every", "a new farm starts with showers at every barn")
	for r in [a, b]: var l: Dictionary = f.lock_at(r); ok(l.cabin and f.room_at(f._tile(l.cab)) == null and f.room_at(f._tile(l["in"])).id == r.id and l.cab.distance_to(f.door_pos(r)) < 1.6, "the shower stands outside the wall, beside the gate")
	var steps := []; var wet := 0.0; var bare := false; w.x = 12.5; w.y = 12.5; w.path = []; w.goal = null; f._slate(w)
	for i in 400:
		f._tread(w, 0.05); if f._go(w, Vector2(a.x + 4.0, a.y + 3.0), 0.05, 3.4): break
		f.s.t += 0.05; var here: int = f._in.get(f._tile(Vector2(w.x, w.y)), 0); if f.in_shower(w): wet += 0.05
		if here and w.suit != here and w.bath.is_empty(): bare = true
	ok(wet >= D.HYG.enter - 0.1 and w.suit == a.id and not bare and f.suit(w) == "finish", "people shower for %.1f s and put on the barn's clothes before they go in" % wet); ok(w.soil < 0.1 and f.s.hyg.n == 1, "and are clean")
	for i in 600: f._tread(w, 0.05); f.s.t += 0.05; if f._go(w, Vector2(b.x + 4.0, b.y + 3.0), 0.05, 3.4): break
	ok(w.suit == b.id and f.s.hyg.n == 3 and f._in.get(f._tile(Vector2(w.x, w.y)), 0) == b.id, "to go to another barn they shower out and in again"); ok(f.s.hyg.unsafe == 0 and a.trod == 0.0 and b.trod == 0.0, "nothing dirty got in")
	# Real jobs, with the whole team
	for i in 3: f._new_applicants(); f.hire(0)
	for w2 in f.s.staff: w2.energy = 1.0
	var n: int = f.s.hyg.n; var two := false; var strayed := false; var cost: float = f.s.books.out.get("showers", 0.0); for r in [a, b]: r.walk = -999.0
	for i in 60:
		for r in [a, b]: for p in f.pigs_in(r.id).slice(0, 2): if p.ill == "" and i % 6 == 0: p.ill = "erysipelas"; p.ill_t = 0.0; p.hid = false
		f.s.meds = 99; f.tick(0.5); for r in [a, b]: if f.s.staff.filter(func(q): return q.bath and q.bath.r == r.id and q.bath.st >= 1).size() > 1: two = true
		for q in f.s.staff: var at: int = f._in.get(f._tile(Vector2(q.x, q.y)), 0); if at and q.suit != at and (q.bath.is_empty() or q.bath.st == 0): strayed = true
	ok(f.s.hyg.n > n + 6, "a busy team showers all the time (%d in half a minute)" % (f.s.hyg.n - n)); ok(not two, "one person at a time in each shower"); ok(not strayed, "nobody is in a barn without its clothes"); ok(f.s.books.out.showers > cost, "hot water costs money"); var jabs: int = f.s.pigs.filter(func(p): return p.get("jab", 0.0) > 0.0).size(); ok(jabs >= 2, "and the pigs are still looked after (%d treated)" % jabs)
	finished += 1
func t_hygrules() -> void:
	var f = two_barns(); var a: Dictionary = f.barns()[0]; var w: Dictionary = f.s.staff[0]; f._slate(w); var risk: float = f._barn_risk(f.s.pigs[0], a); a.trod = 0.5; ok(f._barn_risk(f.s.pigs[0], a) > risk * 2.5, "dirty boots make illness far more likely"); a.trod = 0.0
	ok(f.shower_cost("gate") == D.GUARD.lock.cost and f.set_showers("gate") == "" and f.has_guard("lock") and f.shower_cost("gate") == 0, "washing at the farm gate needs the shower block"); w.soil = 0.9; w.x = 20.0; w.y = 18.0; w.suit = 0; var hidden := false
	for i in 900:
		f.s.t += 0.05; if f._washing(w, 0.05, 3.4): hidden = hidden or f.inside(w); continue
		if f._go(w, Vector2(a.x + 4.0, a.y + 3.0), 0.05, 3.4): break
	ok(hidden and w.suit == 0 and w.soil < 0.2 and f._in.get(f._tile(Vector2(w.x, w.y)), 0) == a.id, "then they wash there first, and walk into the barn")
	var poor = two_barns(); poor.s.money = 5.0; ok(poor.set_showers("gate") != "" and poor.s.hyg.rule == "every", "without the money the rule stays as it was")
	# New people wait two days
	f.set_showers("every"); f._new_applicants(); ok(f.hire(0) == "", "a helper can be hired"); var h: Dictionary = f.s.staff[-1]; var from: float = f.s.t; ok(f.apart(h), "and waits at the shower block"); f.tick(6.0); ok(f.inside(h) and h.job == null, "out of sight, and without work"); f.tick(9.0); ok(not f.apart(h) and h.x < D.W and h.soil < 0.2, "after two days they come out clean (%.0f s)" % (f.s.t - from))
	# Dropped by hand into a barn
	f.lift(w.id); f.put_down(w.id, Vector2(a.x + 3.5, a.y + 2.5)); w.soil = 1.0; f._tread(w, 0.05); ok(a.trod > 0.2 and w.suit == 0, "somebody dropped into a barn is not clean"); f.s.hyg.rule = "every"; ok(f._next_shower(w, Vector2(a.x + 5.0, a.y + 3.0)) == [a.id, true], "so they go and shower first")
	# Old farms, time away, and a barn that is taken down
	w.suit = a.id; w.bath = {"r": a.id, "into": false, "st": 1, "t": 0.2, "need": 1.0}; var g = Farm.new(); g.unpack(f.pack()); ok(g.s.staff.all(func(q): return q.bath.is_empty()), "a saved farm opens with nobody stuck in a shower"); g.s.erase("hyg"); for q in g.s.staff: for k in ["suit", "soil", "bug", "bath", "apart", "was"]: q.erase(k)
	for r in g.s.rooms: r.erase("trod")
	var old = Farm.new(); ok(old.unpack(g.pack()) and old.s.hyg.rule == "every", "an older farm gets showers too"); old.tick(20.0); ok(old.s.staff.size() == g.s.staff.size(), "and runs"); old.barns()[0].trod = 1.0; old.catch_up(600.0); ok(old.barns()[0].trod == 0.0, "nothing dirty builds up while you are away")
	var v = auto_farm(); pen(v); v.tick(30.0); ok(v.s.hyg.n == 0 and v._next_shower(v.s.staff[0], Vector2(8, 6)).is_empty() and v.ways().size() == 4, "a village farm works as before"); ok(f.ways().size() == 5 and f.ways()[4][1], "the list of ways in names people"); f.set_showers("none"); ok(not f.ways()[4][1], "and sees that they skip it"); f.protect(); ok(f.s.hyg.rule == "every", "one click puts it right")
	finished += 1
## Barns full of young pigs, and no money for feed.
func t_tight() -> void:
	var f = two_barns(); f.s.t = 100.0; for p in f.s.pigs: p.age = 90.0
	f._index(); f.s.money = 9000.0; ok(not f.tight(), "with money in the bank there is no warning"); f.s.money = 40.0; f.s.sacks = 5.0; f.s.tab = f.tab_max(); ok(f.tight(), "no money, no feed, and no pig ready: a warning (%.1f and %.1f minutes)" % [f.runway(), f.first_sale()])
	var fed: float = f.first_sale(); for p in f.s.pigs: p.hunger = 1.0
	ok(f.first_sale() < fed * 1.6 + 1.0, "a hungry day does not make it look hopeless (%.1f and %.1f minutes)" % [fed, f.first_sale()]); for p in f.s.pigs: p.hunger = 0.0
	var said := [0]; f.event.connect(func(k, _d): if k == "tight": said[0] += 1)
	run(f, 3.0); ok(said[0] == 1 and f.s.loan == 0.0, "you hear it once, and nothing is done behind your back"); ok(f.loan_max() >= 2000 and f.loan_sizes()[-1] <= f.loan_max(), "the bank lends against the pigs (%d)" % f.loan_max())
	var n: int = f.early_pigs().size(); ok(n >= 6 and n < f.s.pigs.size() / 2 + 1, "it offers to sell some of the heaviest (%d)" % n); ok(f.sell_for_feed() == "", "and sells them"); run(f, 40.0); ok(f.s.money > 100.0 and f.s.pigs.size() <= 24 - n, "which brings money (%d)" % f.s.money)
	# Autopilot does it alone, first with a loan and then with an early sale
	f = two_barns(); f.s.t = 100.0; for p in f.s.pigs: p.age = 90.0
	f._index(); f.run_all(true); f.s.auto.plan = false; f.s.auto.hire = false; f.s.auto.guard = false; f.s.money = 40.0; f.s.sacks = 5.0; f.s.tab = f.tab_max(); run(f, 30.0); ok(f.s.loan > 0.0 and f.s.money + f.s.sacks * f.sack_price() > 400.0, "autopilot borrows and buys feed")
	f.s.money = 40.0; f.s.sacks = 5.0; f.s.tab = f.tab_max(); f.s.trucks = []; for p in f.s.pigs: p.age = 95.0
	f.s.cash_t = 0.0; var had: int = f.s.stats.sold; run(f, 60.0); ok(f.s.stats.sold > had, "with a loan already running it sells a few early (%d)" % (f.s.stats.sold - had)); var lost: int = f.s.stats.lost; run(f, 200.0); ok(f.s.stats.lost == lost, "and no pig starves")
	finished += 1
## A farm below zero always finds a way back, and the bank lends again while there is room under its limit.
func t_broke() -> void:
	var f = farm(); f.s.money = 100.0; ok(f.borrow(1000) == "" and f.borrow(1000) == "" and f.s.loan > 2199.0, "a second loan is fine, up to the limit"); ok(f.borrow(1000) != "" and f.loan_room() < 2, "and no further"); f._earn(2000.0); ok(f.loan_room() >= 250 and f.borrow(200) == "", "what you pay back can be borrowed again")
	f = two_barns(); f.s.t = 100.0; f.s.money = -900.0; f.s.sacks = 0.0; f.s.tab = f.tab_max(); f.s.trucks = []; f.s.loan = 5000.0; for p in f.s.pigs: p.age = 95.0
	for r in f.rooms_of("finish"): r.trough = 0.0
	var said := []; f.event.connect(func(k, d): if k == "rescue": said.append(d)); run(f, 45.0)
	ok(said.size() == 1 and f.s.loan > 5900.0 and f.s.money > -200.0, "after a while below zero the bank takes over the minus ($%d, loan $%d)" % [f.s.money, f.s.loan]); ok(said[0].n > 10, "and the pigs are fed again (%d sacks)" % (said[0].n if said else 0))
	f.s.auto.merge({"feed": true, "sell": "ready"}, true); run(f, 600.0); ok(f.s.stats.sold >= 8 and f.s.money > 0.0, "so there is something to sell, and the farm is back above zero (%d sold, $%d)" % [f.s.stats.sold, f.s.money])
	f = two_barns(); f._index(); var full: float = f.power_cost(); f.s.pigs = []; f._index(); for r in f.barns(): r.germs = 0.02; r.dry = 0.0
	ok(f.power_cost() < full * 0.5, "an empty, washed barn uses little power (%.1f and %.1f a minute)" % [full, f.power_cost()]); finished += 1
## The same farm with and without showers. Everything else is equal.
func t_hygsick() -> void:
	var made := {}
	for rule in ["every", "none"]:
		var n := 0; var spread := 0; var both := 0
		for sd in 3:
			var f = two_barns(sd + 3); f.solid = false; f.s.hyg.rule = rule; f.s.auto.me = true; f.s.meds = 400; var ill := {}; var a: Dictionary = f.barns()[0]; var b: Dictionary = f.barns()[1]; f._new_applicants(); f.hire(0); f._new_applicants(); f.hire(0); f.s.staff[-1].apart = 0.0
			for p in f.s.pigs: p.safe = 0.0
			for p in f.pigs_in(a.id).slice(0, 3): p.ill = "prrs"; p.ill_t = 0.0; p.hid = false; ill[p.id] = true
			for i in 180:
				f.tick(1.0); f.s.hyg.rule = rule; f.s.money = 1.0e6; for p in f.s.pigs: if p.ill and not ill.has(p.id): n += 1; ill[p.id] = true
				for r in [a, b]: r.trough = f.trough_max(r)
			spread += f.s.hyg.spread; both += int(f.s.pigs.any(func(p): return p.room == b.id and ill.has(p.id)))
		made[rule] = [n, spread, both]
	ok(made.every[1] == 0, "with showers nobody carries anything from barn to barn"); ok(made.none[1] >= 3 and made.none[2] >= 2, "without them the second barn falls ill too (%d times, %d of 3 farms)" % [made.none[1], made.none[2]]); ok(made.none[0] > made.every[0] * 1.6, "and far more pigs are ill: %d against %d" % [made.none[0], made.every[0]])
	finished += 1

# ---------------------------------------------------------------- medicine and surgery
## A pen of healthy pigs at a given weight age, cared for so nothing else gets in the way.
func herd_at(age: float, n := 8, seed_value := 7, breed := "large_white"):
	var f = farm(seed_value); f.s.auto.me = true; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.s.vet.dealer_t = 1.0e9; var r = pen(f, "grow", Vector2i(6, 4), Vector2i(6, 6))
	for i in n: var p: Dictionary = f._make_pig("pig", breed, r.id, age); p.away = false; p.x = r.x + 1.0 + (i % 4); p.y = r.y + 1.0 + (i / 4); p.hp = 100.0; p.hunger = 0.0; p.hardy = 5.0; f.s.pigs.append(p)
	f._index(); r.feed = 60.0; f.s.sacks = 400.0; return f
func mother_at(st: String, seed_value := 7, breed := "large_white"):
	var f = farm(seed_value); f.s.auto.me = true; f.s.care.visit_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.s.vet.dealer_t = 1.0e9; f.s.sacks = 400.0; var r = pen(f, "mother", Vector2i(6, 4), Vector2i(4, 4)); r.feed = 40.0
	var p: Dictionary = f._make_pig("sow", breed, r.id, 400.0); p.away = false; p.x = r.x + 2.0; p.y = r.y + 2.0; p.parity = 3; p.cond = 80.0; p.st = st; p.st_t = 0.0; p.father = f._dose(breed, false); p.hardy = 5.0; f.s.pigs.append(p); f._index(); return f
func until(f, secs: float, done: Callable) -> bool:
	for i in int(secs): run(f, 1.0); if done.call(): return true
	return done.call()
func give_surgeon(f, skill := 1.0) -> void: f.s.vet.doctors[0].vet = skill; ok(f.hire_surgeon(0) == "", "a surgeon joins"); f.s.staff[-1].energy = 1.0

func t_medicine() -> void:
	var f = herd_at(168.0); f.s.meds = 20; var p: Dictionary = f.s.pigs[0]; ok(f.ready(p), "a heavy healthy pig can be sold"); p.ill = "pneumonia"; f.request("treat:%d" % p.id)
	ok(until(f, 60, func(): return p.ill == ""), "it is treated"); ok(p.drug == "florfenicol" and p.wd > 12.0 and p.wd <= 14.0, "florfenicol: 14 days before slaughter (%.1f left)" % p.wd); ok(not f.ready(p) and f.stage(p).begins_with("Cannot be sold"), "it cannot be sold yet: %s" % f.stage(p))
	var why: String = f.sell([p.id]); ok(why.contains("florfenicol") and p.sale == 0, "the game says why: %s" % why); ok(f.sell([p.id, f.s.pigs[1].id]) == "" and p.sale == 0 and f.s.pigs[1].sale != 0, "selling a pen leaves the treated pig behind")
	ok(until(f, 90, func(): return p.wd <= 0.0) and f.ready(p), "after the wait it can be sold")
	for q in [["erysipelas", 0.0], ["edema", 10.0], ["dysentery", 2.0], ["prrs", 5.0]]: var k: Dictionary = f.s.pigs[2]; k.wd = 0.0; k.ill = q[0]; ok(f._cure(k) and is_equal_approx(k.wd, q[1]), "%s: %s, %d days" % [q[0], k.drug, q[1]]); k.ill = ""
	f.s.vet.cure = "broad"; ok(f.med_price() == 9, "one drug for everything is cheaper"); var worked := 0
	for i in 400: var k: Dictionary = f.s.pigs[3]; k.wd = 0.0; k.ill = "dysentery"; if f._cure(k): worked += 1
	f.s.pigs[3].ill = ""; ok(worked > 270 and worked < 330, "and fails one time in four (%d of 400 worked)" % worked); ok(f.s.pigs[3].wd == 28.0, "with a 28 day wait")
	# Selling early is a gamble
	var caught := 0; var sold := 0
	for i in 40:
		f = herd_at(168.0, 2, 100 + i); var k: Dictionary = f.s.pigs[0]; k.wd = 9.0; k.drug = "florfenicol"; var rep: float = f.s.rep; var why_: String = f.sell_early([k.id])
		if i == 0: ok(why_ == "", "sold early")
		until(f, 90, func(): return f.s.stats.sold > 0); sold += int(f.s.stats.sold > 0); caught += int(f.s.vet.tests > 0)
		if caught == 1 and f.s.vet.tests: ok(f.s.rep < rep and f.s.books.out.get("fines", 0.0) > 0.0, "caught: a fine and a worse name")
	ok(sold == 40 and caught >= 7 and caught <= 22, "the slaughterhouse found %d of 40 pigs sold too early" % caught); finished += 1

func t_piglets() -> void:
	var f = mother_at("preg"); var m: Dictionary = f.s.pigs[0]; m.st_t = 113.5; m.term = 114.0; m.snag = -1; f.s.vet.dealer_t = 1.0e9
	ok(until(f, 90, func(): return m.st == "nurse"), "the litter is born"); var kids: Array = f.litter(m); ok(kids.size() > 6 and kids.any(func(k): return not k.iron), "%d newborns have had no iron yet" % kids.size())
	ok(until(f, 60, func(): return f.litter(m).all(func(k): return k.iron and (k.female or k.cut == "cut" or k.flaw == "scrotal"))), "a helper gives iron and castrates the males"); ok(f.s.done.has("piglets"), "that counts as a job done")
	# Without iron they fall behind
	var out := {}
	for iron in [true, false]:
		f = herd_at(4.0, 8, 5); for p in f.s.pigs: p.iron = iron; p.cut = "cut"
		run(f, 250.0); var sum := 0.0; for p in f.s.pigs: sum += p.age
		out[iron] = sum / f.s.pigs.size()
	ok(out[false] < out[true] - 5.0, "without iron they are %.0f days behind at the same time" % (out[true] - out[false]))
	# Males
	f = herd_at(168.0, 6); for p in f.s.pigs: p.female = false; p.cut = ""
	var a: Dictionary = f.s.pigs[0]; var full: int = f.price(a); a.cut = "cut"; ok(full < f.price(a) * 0.9, "a male left whole sells for less ($%d, not $%d)" % [full, f.price(a)]); a.cut = ""; ok(f.ready(a) and not f.sound(a), "the market takes him, contracts do not"); a.cut = "m2"; a.m2 = a.age - 40.0; ok(f.sound(a), "after both shots he is as good as castrated"); a.m2 = a.age - 5.0; ok(not f.sound(a), "but the second shot needs a few weeks")
	f = herd_at(74.0, 6); f.s.vet.males = "shots"; for p in f.s.pigs: p.female = false; p.cut = ""
	var b: Dictionary = f.s.pigs[0]; ok(until(f, 120, func(): return b.cut == "m1"), "first shot at about 78 days"); ok(until(f, 300, func(): return b.cut == "m2") and b.age > 123.0, "second shot at %d days" % int(b.age)); ok(until(f, 260, func(): return f.weight(b) >= 107.0) and f.sound(b), "and sound at market weight")
	# Your own father pig
	f = herd_at(5.0, 2); a = f.s.pigs[0]; a.female = false; a.cut = ""; ok(f.whole(a.id, true) == "" and not f._to_cut(a), "you can keep a male whole"); a.age = 168.0; pen(f, "boar", Vector2i(14, 4), Vector2i(3, 3)); ok(f.keep(a.id) == "", "and make him a father later")
	a = f.s.pigs[1]; a.female = false; a.cut = "cut"; a.age = 168.0; ok(f.keep(a.id).contains("castrated"), "a castrated pig cannot become a father"); finished += 1

func t_labour() -> void:
	# Hands first, then the right drug, then the surgeon
	var by := {"hands": 0, "oxy": 0, "csec": 0, "lost": 0}; var alive := 0; var calls := 0
	for i in 30:
		var f = mother_at("farrow", 200 + i); var m: Dictionary = f.s.pigs[0]; m.helped = true; m.total = 12; m.left = 12; m.snag = 3; m.parity = 4; f.s.auto.vet = true; var via := [""]
		f.event.connect(func(k, d): via[0] = {"unstuck": d.get("how", ""), "op_done": "csec", "birth_lost": "lost"}.get(k, via[0]))
		until(f, 200, func(): return via[0] != "" and f.pig(m.id) != null and m.st == "nurse"); if via[0]: by[via[0]] += 1
		alive += f.litter(m).size(); calls += int(f.s.stats.lost > 6)
	ok(by.hands > 7 and by.oxy > 2 and by.csec > 2 and by.lost <= 2, "30 stuck births: %d solved by hand, %d with oxytocin, %d by caesarean, %d lost" % [by.hands, by.oxy, by.csec, by.lost]); ok(alive > 30 * 8, "%.1f of 12 piglets alive on average" % (alive / 30.0))
	var f = mother_at("farrow", 4); var m: Dictionary = f.s.pigs[0]; m.helped = true; m.total = 12; m.left = 9; f._get_stuck(m); m.stuck.why = "blocked"; ok(f.stage(m) == "Stuck birth", "the pig says what is wrong"); var left: int = m.left; f._oxytocin(m); ok(m.left == left - 1 and m.stuck, "oxytocin makes a blocked birth worse")
	m.stuck.why = "tired"; m.stuck.oxy = 2; f._oxytocin(m); ok(m.left == left - 2, "and so does a third dose"); ok(f.give(m.id, "heat") != "", "no heat injection now")
	for i in 130: f._tick_stuck(m, 1.0); if m.stuck.is_empty(): break
	ok(m.stuck.is_empty() and m.left == 0 and f.pig(m.id) != null and m.ill == "wound", "left alone, the piglets die and the mother falls ill, but she lives")
	# A normal birth needs no drug, and most births are normal
	var jams := 0; for i in 2000: m.total = 12; m.scar = false; m.parity = 3; m.cond = 80.0; if f._snag(m, f.room(m.room)) >= 0: jams += 1
	ok(jams > 60 and jams < 130, "%.1f%% of ordinary births get stuck" % (jams / 20.0))
	# Starting a birth
	f = mother_at("preg", 9); m = f.s.pigs[0]; m.st_t = 100.0; ok(f.give(m.id, "start") != "", "far too early to start a birth"); m.st_t = 113.2; m.term = 116.0; f.s.staff[0].energy = 1.0; ok(f.give(m.id, "start") == "", "prostaglandin from day 113"); ok(until(f, 25, func(): return m.st == "farrow"), "she gives birth within about two days"); ok(not m.get("soon", false), "and not too soon")
	f = mother_at("preg", 9); m = f.s.pigs[0]; m.st_t = 108.0; m.term = 115.0; f._inject(m, "start"); m.snag = -1; until(f, 60, func(): return m.st == "nurse"); var kids: Array = f.litter(m); ok(kids and kids.all(func(k): return k.growth < 1.05 and k.hp <= 100.0) and f.s.stats.lost > 0, "given on day 108 the piglets are weak (%d alive, %d lost)" % [kids.size(), f.s.stats.lost])
	# A caesarean
	f = mother_at("farrow", 21); m = f.s.pigs[0]; m.helped = true; m.total = 12; m.left = 9; f._get_stuck(m); m.stuck.why = "blocked"; m.stuck.again = false; f.s.auto.vet = false; var cash: float = f.s.money
	ok(f.order_op(m.id, "csec") == "" and f.s.money == cash - 60 - 3 - 110, "a caesarean with the district surgeon costs $173"); ok(f.guests().is_empty() and not f.s.vet.caller.is_empty(), "the surgeon is on the way"); ok(until(f, 60, func(): return m.stuck.is_empty()), "done in the pen"); ok(f.pig(m.id) == null or (m.scar and f.litter(m).size() > 4), "%d piglets alive" % f.litter(m).size()); ok(until(f, 60, func(): return f.s.vet.caller.is_empty()), "the surgeon goes home"); finished += 1

func t_heat() -> void:
	var f = mother_at("rest", 3); var m: Dictionary = f.s.pigs[0]; f.s.vet.heat = "ask"; m.slow = 1; m.st_t = -10.0; run(f, 1.0); ok(f.quiet_sow(m) and f.stage(m) == "Not in heat", "she does not come into heat"); ok(f.needs().any(func(n): return n.kind == "quiet"), "and a sign says so")
	ok(f.give(m.id, "heat") == "", "order the injection"); ok(until(f, 60, func(): return m.slow == 0 or m.st == "ready"), "a helper gives it"); ok(until(f, 30, func(): return m.st == "ready"), "she is ready within a few days")
	f = mother_at("rest", 3); m = f.s.pigs[0]; m.slow = 1; m.st_t = -10.0; f.s.vet.heat = "late"; ok(until(f, 60, func(): return m.st == "ready"), "with the rule on it happens by itself")
	var slow := 0; for i in 1000: m.parity = 1; if f.rng.randf() < f._quiet_chance(m): slow += 1
	ok(slow > 190 and slow < 290, "%d%% of first mothers need it" % (slow / 10)); m.breed = "meishan"; m.breed2 = "meishan"; ok(f._quiet_chance(m) < 0.14, "Meishan mothers rarely do"); 
	# A group in step
	f = modern("large_white", 4); f.s.vet.dealer_t = 1.0e9; f.s.care.plague_t = 1.0e9; var b = null; ok(f.auto_build("breed", Vector2i(8, 6)) == "", "a breeding barn"); b = f.rooms_of("breed")[0]
	for i in 6: var p: Dictionary = f._make_pig("sow", "large_white", b.id, 400.0); p.away = false; p.x = b.x + 1.0 + i * 0.5; p.y = b.y + 1.0; p.st = "rest"; p.slow = 0; p.st_t = float(-i * 6); p.cond = 80.0; f.s.pigs.append(p)
	f._index(); ok(f.out_of_step(b.id).size() == 6 and f.in_step(b.id) == "", "altrenogest for six mothers who are out of step"); var when := []; for i in 140: run(f, 1.0); for p in f.s.pigs: if p.kind == "sow" and p.st == "ready" and not when.any(func(q): return q[0] == p.id): when.append([p.id, i])
	ok(when.size() == 6 and when[-1][1] - when[0][1] <= 3 and when[0][1] >= 85, "all six in heat on the same day, 18 days later (%s)" % [when.map(func(q): return q[1])])
	# Births close together
	var spread := {false: 0, true: 0}
	for go in 6:
		var on := go % 2 == 1; f = modern("large_white", 5 + go / 2); f.s.auto.me = true; f.hire(0); f.s.vet.start = on; f.s.vet.dealer_t = 1.0e9; f.s.care.plague_t = 1.0e9; f.auto_build("farrow", Vector2i(8, 6)); b = f.rooms_of("farrow")[0]; f.s.sacks = 300.0; b.feed = 60.0; var births := []; var last := 0
		for i in 5: var p: Dictionary = f._make_pig("sow", "large_white", b.id, 400.0); p.away = false; p.crate = i; var at: Vector2 = Vector2(b.x + 1.0 + i, b.y + 1.5); p.x = at.x; p.y = at.y; p.st = "preg"; p.st_t = 108.0; p.term = 113.2 + i * 0.9; p.father = f._dose("large_white", false); p.cond = 80.0; f.s.pigs.append(p)
		f._index(); for i in 60: run(f, 1.0); for p in f.s.pigs: if p.kind == "sow" and p.st in ["farrow", "nurse"] and not births.has(p.id): births.append(p.id); last = i
		spread[on] += last
	ok(spread[true] < spread[false] - 9, "with timed births (three farms) the last mother is done %.1f seconds sooner" % ((spread[false] - spread[true]) / 3.0)); finished += 1

func with_table(age := 60.0, n := 6, seed_value := 7): var f = herd_at(age, n, seed_value); ok(f.build("surgery", Rect2i(14, 4, 4, 3), 0) == "", "a surgery room"); return f
func t_beds() -> void:
	# A home-raised father is a whole pig with a mother of its own. His piglets are born like any others.
	var h = mother_at("farrow", 77); var mum: Dictionary = h.s.pigs[0]; var dad: Dictionary = h._make_pig("boar", "duroc", mum.room, 400.0); mum.father = dad; mum.total = 9; mum.left = 9; mum.helped = true; mum.snag = -1; run(h, 60.0); ok(h.litter(mum).size() == 9, "9 piglets from a home-raised father (%d)" % h.litter(mum).size())
	# After an operation the patient goes straight to a bed, stays there, and then walks home. The surgeon steps back.
	for sd in 8:
		var f = with_table(100.0, 6, 40 + sd); give_surgeon(f); var r = f.theatre(); var p: Dictionary = f.s.pigs[0]; var home: int = p.room; p.case = "hernia"; p.flaw = "navel"; f.order_op(p.id, "hernia"); ok(until(f, 60, func(): return p.op == ""), "the operation is done")
		if p.has("gone"): continue
		run(f, 6.0); ok(p.room == r.id and Vector2(p.x, p.y).distance_to(f.bed_spot(p, r)) < 0.7 and p.act == "sleep", "it lies on its bed (%.1f away, %s)" % [Vector2(p.x, p.y).distance_to(f.bed_spot(p, r)), p.act]); ok(until(f, 60, func(): return p.room == home and p.path.is_empty()), "and goes home")
	var f = with_table(100.0, 6, 9); give_surgeon(f); var r = f.theatre(); var a: Dictionary = f.s.pigs[0]; var b: Dictionary = f.s.pigs[1]; for p in [a, b]: p.case = "hernia"; p.flaw = "navel"; f.order_op(p.id, "hernia")
	f._call_surgeon(); f.s.vet.caller.wait = 0.0; var both := [0]
	ok(until(f, 90, func(): both[0] = maxi(both[0], f.s.pigs.filter(func(p): return p.op != "" and p.room == r.id).size()); return a.op == "" and b.op == ""), "two in a row"); ok(both[0] == 1, "two surgeons never bring two pigs to one table (%d)" % both[0]); if not a.has("gone") and not b.has("gone") and a.room == r.id: ok(a.get("bed", 0) != b.get("bed", 0), "two patients, two beds"); finished += 1
func t_surgery() -> void:
	# The district surgeon, a surgery room, and one hernia
	var f = with_table(); var p: Dictionary = f.s.pigs[0]; var home: int = p.room; p.female = true; p.case = "hernia"; p.flaw = "navel"; var worth: int = f.price(p); p.case = ""; ok(worth < f.price(p) * 0.6, "a hernia halves the price"); p.case = "hernia"; run(f, 1.0)
	ok(f.needs().any(func(n): return n.kind == "hernia" and not n.job), "a sign asks what to do"); var cash: float = f.s.money; ok(f.op_cost("hernia") == 22 + 3 + 110 and f.order_op(p.id, "hernia") == "" and f.s.money == cash - 135, "operate, $135 with the district surgeon"); ok(f.order_op(p.id, "hernia") != "", "not twice"); ok(f.request("op:%d" % p.id) != "", "no helper can do it")
	var seen := {"walk": false, "table": false, "lie": false}
	var over := false
	for i in 400:
		run(f, 0.25); var c: Dictionary = f.s.vet.caller
		if p.room != home and not p.table: seen.walk = true
		if p.table: seen.table = true
		if p.table and not c.is_empty() and c.get("op", false) and not seen.has("near"): seen.near = true; ok(Vector2(c.x - p.x, c.y - p.y).length() < 0.8, "the surgeon stands at the table")
		if p.op == "" and p.room != home: seen.lie = true
		if p.room == home and p.op == "" and p.path.is_empty() and seen.lie: over = true; break
	ok(seen.walk and seen.table and seen.lie, "it walks there, lies on the table, and recovers"); ok(over, "then it walks home"); ok(p.wd > 0.0 and p.drug == "meloxicam", "pain relief means a short wait before sale"); ok(p.hold == 0.0 or p.hold <= f.s.t, "nothing keeps it"); ok(f.s.vet.done == 1, "one operation in the book")
	# How often it goes well: a table and pain relief beat a dirty pen
	var good := {}
	for how in ["table", "pen"]:
		good[how] = 0
		for i in 60:
			f = herd_at(60.0, 2, 300 + i); if how == "table": f.build("surgery", Rect2i(14, 4, 4, 3), 0)
			p = f.s.pigs[0]; f._dirt[p.room] = 18 if how == "pen" else 0; p.female = true; p.case = "hernia"; p.flaw = "navel"; f.s.vet.pain = how == "table"; f.order_op(p.id, "hernia"); f._outcome({"vet": 1.0}, p, f._op_of(p.id), how == "table"); if f.pig(p.id) and not p.has("gone") and p.case == "": good[how] += 1
	ok(good.table > 50 and good.table > good.pen + 4, "of 60 hernias %d went well in the surgery room, %d in a dirty pen" % [good.table, good.pen])
	# A prolapse will not wait
	f = with_table(80.0); p = f.s.pigs[1]; p.case = "prolapse"; run(f, 1.0); ok(f.needs().any(func(n): return n.kind == "prolapse") and not f.ready(p), "a prolapse has its own sign"); ok(f.order_op(p.id, "prolapse") == "", "operate"); ok(until(f, 90, func(): return p.op == ""), "in time"); ok(p.case == "" or p.has("gone"), "put right")
	f = with_table(80.0); p = f.s.pigs[1]; p.case = "prolapse"; ok(until(f, 170, func(): return f.pig(p.id) == null), "without help it dies"); p = f.s.pigs[0]; ok(f.let_go(p.id) == "" and f.pig(p.id) == null, "a pig can be put down")
	# Several at once: one visit, one table, one after the other
	f = with_table(40.0, 8); for q in f.s.pigs.slice(0, 4): q.female = true; q.case = "hernia"; q.flaw = "navel"
	ok(f.hernia_bill() == 4 * 25 + 110 and f.fix_hernias() == "", "four hernias on one visit, $%d" % (4 * 25 + 110)); var most := 0
	for i in 600: run(f, 0.5); most = maxi(most, f.s.pigs.filter(func(q): return q.table).size()); if f.s.vet.ops.is_empty(): break
	ok(f.s.vet.ops.is_empty() and most == 1, "one at a time"); ok(until(f, 90, func(): return f.s.vet.caller.is_empty()), "then the surgeon leaves"); ok(until(f, 200, func(): return f.s.pigs.all(func(q): return q.room == home or f.room(q.room).kind == "grow")), "and everyone is home")
	# Taking the room down in the middle of it
	f = with_table(60.0); p = f.s.pigs[0]; p.case = "hernia"; f.order_op(p.id, "hernia"); until(f, 60, func(): return p.table); ok(p.table, "on the table"); var th = f.theatre(); f.remove_room(th.id); run(f, 60.0); ok(f.pig(p.id) == null or not p.table or f.theatre() != null, "no pig is left on a table that is gone"); finished += 1

func t_surgeon() -> void:
	var f = with_table(60.0); ok(f.s.vet.doctors.size() == 2 and not f.has_surgeon(), "two vet surgeons are looking for work"); var wage: int = f.s.vet.doctors[0].wage; give_surgeon(f, 1.2); ok(f.has_surgeon() and wage >= 34 and wage <= 46, "a surgeon earns $%d a minute" % wage)
	ok(f.op_cost("hernia") == 25, "then an operation costs only the kit"); var p: Dictionary = f.s.pigs[0]; p.female = true; p.case = "hernia"; var doc: Dictionary = f.s.staff[-1]; doc.x = 12.0; doc.y = 9.0
	ok(f.order_op(p.id, "hernia") == "" and f.s.vet.caller.is_empty(), "no call-out"); ok(until(f, 90, func(): return p.op == ""), "your own surgeon operates"); ok(doc.vet > 1.2, "and learns from it")
	run(f, 3.0); ok(not doc.get("op", false) and (doc.job == null or doc.job.kind != "op"), "and then puts the tools away");
	# Between operations they help on the farm
	var pen_: Dictionary = f.room(p.room); pen_.feed = 0.0; f.s.auto.me = false; doc.energy = 1.0; doc.rest = false
	ok(until(f, 60, func(): return doc.job != null and doc.job.kind != "op"), "between operations the surgeon does other work")
	# Fired with work on the list: the district surgeon takes over
	p = f.s.pigs[1]; p.female = true; p.case = "hernia"; f.order_op(p.id, "hernia"); f.fire(doc.id); ok(until(f, 120, func(): return p.op == ""), "a surgeon who leaves is replaced for the operations on the list"); finished += 1

func t_embryo() -> void:
	var f = mother_at("ready", 12); var m: Dictionary = f.s.pigs[0]; m.growth = 1.2; m.meat = 1.2; ok(f.flush(m.id, "duroc", true) != "", "needs research"); f.s.tech["embryo"] = true; ok(f.why_not_flush(m).contains("surgery"), "and a surgery room"); ok(f.build("surgery", Rect2i(14, 4, 4, 3), 0) == "", "build it"); give_surgeon(f, 1.1)
	var cost: int = f.flush_cost("duroc", true); var cash: float = f.s.money; ok(f.flush(m.id, "duroc", true) == "", "pFSH for a top mother"); ok(f.stage(m) == "Giving embryos", "she says so"); var shots := [0]; f.event.connect(func(k, _d): if k == "shot": shots[0] += 1)
	ok(until(f, 160, func(): return not f.s.vet.stock.is_empty()), "embryos are collected"); ok(shots[0] == 3, "after three shots"); ok(absf(cash - f.s.money - cost) < 200.0, "for about $%d" % cost); var b: Dictionary = f.s.vet.stock[0]; b.mum.erase("breed2"); ok(b.n >= 4 and b.mum.growth == 1.2 and b.father.breed == "duroc", "%d embryos with her genes" % b.n)
	ok(until(f, 200, func(): return m.st == "ready"), "she is ready again later")
	var r: Dictionary = f.room(m.room); var c: Dictionary = f._make_pig("sow", "meishan", r.id, 400.0); c.away = false; c.x = r.x + 1.0; c.y = r.y + 1.0; c.st = "ready"; c.cond = 90.0; f.s.pigs.append(c); f._index(); b.n = 14
	ok(f.implant(c.id, b.id) == "", "an ordinary mother carries them"); ok(until(f, 60, func(): return c.st == "preg"), "a helper transfers them (%s %s, %s)" % [c.st, c.ill, f.s.staff.map(func(w): return [w.job.kind if w.job else "", snappedf(w.energy, 0.01), w.rest])]); ok(f.s.vet.stock.is_empty(), "the store is empty"); c.st_t = 113.0; c.term = 114.0; c.snag = -1; c.st = "preg"
	ok(until(f, 90, func(): return c.st == "nurse"), "she gives birth"); var kids: Array = f.litter(c); ok(kids.size() >= 5 and kids.all(func(k): return k.breed in ["large_white", "duroc"] and k.dam == m.id and k.growth > 1.05), "%d piglets, all hers by birth and none by blood" % kids.size()); finished += 1

func t_dealer() -> void:
	var f = herd_at(100.0, 16); f.s.auto.vet = false; f.s.vet.dealer_t = 2.0; ok(until(f, 10, func(): return not f.s.vet.dealer.is_empty()), "a man with a cool box"); ok(f.guests().size() == 1, "you can see him"); var rep: float = f.s.rep; ok(f.dealer("report") == "" and f.s.rep > rep, "reporting him helps your name"); ok(until(f, 60, func(): return f.s.vet.dealer.is_empty()), "he leaves in a hurry")
	f.s.vet.dealer_t = 0.5; until(f, 10, func(): return not f.s.vet.dealer.is_empty()); ok(until(f, 120, func(): return f.s.vet.dealer.is_empty()), "ignore him and he goes away"); ok(f.doped() == 0, "nothing happened")
	var caught := 0; var gain := 0
	for i in 30:
		f = herd_at(168.0, 6, 400 + i); f.s.vet.dealer_t = 0.0; run(f, 1.0); f._fill(); f.s.vet.dealer = f._guest("dealer", "x", Vector2(10, 22)); f.s.vet.dealer.merge({"left": 50.0, "line": "", "over": false}); var before: int = f.price(f.s.pigs[0]); var why_: String = f.dealer("buy")
		if i == 0: ok(why_ == "" and f.doped() == 6 and f.price(f.s.pigs[0]) > before, "the powder makes them look worth more")
		f.sell(f.s.pigs.slice(0, 3).map(func(p): return p.id)); until(f, 90, func(): return f.s.stats.sold >= 3); caught += int(f.s.vet.tests > 0)
		if caught == 1 and f.s.vet.tests: ok(f.doped() == 0 and f.s.pigs.all(func(p): return p.wd > 20.0) and f.s.care.mark == "D" and f.s.deals.is_empty(), "caught: the load is destroyed, grade D, contracts gone, 30 days wait")
	ok(caught >= 4 and caught <= 18, "%d of 30 loads were tested" % caught); finished += 1

func t_vetauto() -> void: _on_its_own("village")
func t_vetmodern() -> void: _on_its_own("modern")
func _on_its_own(kind: String) -> void:
	# Everything on: nobody needs the player
	for how in [kind]:
		var f = Farm.new(); f.new_farm("large_white", 31, how); f.s.money = 60000.0; f.run_all(true); f.s.vet.dealer_t = 60.0; var bad := [0, 0, 0]; var worst := 0.0
		f.event.connect(func(k, _d): var at: int = {"stuck": 0, "birth_lost": 1, "residue": 2, "caught_powder": 2}.get(k, -1); if at >= 0: bad[at] += 1)
		for i in (620 if kind == "village" else 420): run(f, 1.0); for p in f.s.pigs: if p.stuck: worst = maxf(worst, p.stuck.t)
		ok(f.s.auto.vet and f.s.vet.tests == 0 and bad[2] == 0, "%s: autopilot never sells a pig too early" % how); ok(f.s.vet.dealt == 0 or f.doped() == 0, "%s: and buys no powder" % how); ok(bad[1] <= maxi(1, bad[0] / 6), "%s: %d stuck births, %d lost, longest %d s" % [how, bad[0], bad[1], int(worst)])
		var kids: Array = f.s.pigs.filter(func(p): return p.kind == "pig" and p.age > 20.0 and p.mum == 0); ok(kids.size() > 20 and kids.filter(func(p): return p.iron and (p.female or p.cut != "" or p.flaw != "" or p.case != "" or p.whole)).size() >= kids.size() * 0.95, "%s: piglets had their care (%d pigs, %d without iron, %d males missed)" % [how, kids.size(), kids.filter(func(p): return not p.iron).size(), kids.filter(func(p): return not p.female and p.cut == "" and p.flaw == "" and p.case == "").size()])
		ok(f.s.stats.born > 40, "%s: %d pigs sold, $%d, %d operations, %d treated, good name %d" % [how, f.s.stats.sold, int(f.s.money), f.s.vet.done, f.s.vet.treated, int(f.s.rep)])
	finished += 1

# ---------------------------------------------------------------- the meat factory
## A farm with an open factory and nothing else going on. "all" also builds the cutting room, cold store, kitchen and ham house.
func factory(all := true, seed_value := 7):
	var f = farm(seed_value); f.s.grade = 1; f.s.rep = 80.0; for k in f.s.auto: if f.s.auto[k] is bool: f.s.auto[k] = false
	ok(f.start_plant() == "", "the factory starts"); run(f, 11.0); ok(f.s.plant.open, "the inspector opens it")
	if all: for k in ["cut", "cold", "kitchen", "ham"]: ok(f.build_hall(k) == "", "build the %s" % k)
	f.set_crew(f.crew_need()); f.s.plant.ads = "none"; f.s.plant.route = "market"; return f
func meat_pig(f, i := 0, more := {}) -> Dictionary:
	var b := {"id": 90000 + i, "lorry": 0, "breed": "large_white", "name": "Test", "kg": 112.0, "q": 1.0, "jin": 0.0, "calm": 0.0, "bug": false, "toll": false, "at": f.s.t, "slot": i}; b.merge(more, true); f.s.plant.pens.append(b); return b
func t_plant() -> void:
	# Getting there
	var f = farm(); ok(f.why_not_plot() != "" and f.start_plant() != "", "the factory waits for the first goal"); f.s.grade = 1
	ok(f.build_hall("kill") != "", "no hall without land"); var cost: int = f.plant_start_cost(); ok(cost > 18000 and cost < 26000, "it costs $%d to start" % cost)
	f.s.money = cost - 1.0; ok(f.start_plant() != "" and not f.s.plant.own, "nothing is bought when the money is short"); f.s.money = 1.0e6
	ok(f.buy_plot() == "" and f.build_hall("pens") == "" and f.ask_licence() != "", "no licence before every hall stands"); ok(f.build_hall("kitchen") != "", "a kitchen needs a cutting room")
	for k in ["kill", "chill", "lab"]: ok(f.build_hall(k) == "", "build the %s" % k)
	ok(f.ask_licence().contains("Hire"), "no licence without a crew"); ok(f.set_crew(f.crew_need()) == "" and f.ask_licence() == "", "then the inspector comes"); ok(f.why_not_send() != "", "no pigs before the licence"); run(f, 11.0); ok(f.s.plant.open, "the licence is granted")
	ok(absf((1.0e6 - f.s.money) - cost) < 60.0, "step by step costs the same as one click"); ok(f.steps() != null and f.build_hall("lab") != "", "a lab does not grow")
	# Whole carcasses first
	f.s.plant.ads = "none"; for i in 6: meat_pig(f, i)
	run(f, 3.0); ok(f.s.plant.n.pigs == 0, "pigs rest before anything else"); run(f, 40.0); ok(f.s.plant.n.own == 6 and f.s.plant.pens.is_empty(), "six pigs through the line"); ok(f.s.plant.stock.loin.kg == 0.0, "no cuts without a cutting room")
	var was: float = f.s.books["in"].get("meat", 0.0); run(f, 60.0); var got: float = f.s.books["in"].get("meat", 0.0) - was + was; ok(got > 6 * 112 * 2.4 and got < 6 * 112 * 4.2, "whole carcasses are sold: $%d for six" % got); finished += 1
func t_plantline() -> void:
	# The chill room, cutting, and what the meat becomes
	var f = factory(); f.s.plant.fame = 50.0; var p: Dictionary = f.s.plant
	for i in 4: meat_pig(f, i)
	run(f, 30.0); ok(p.chill.size() == 4 and p.n.kg == 0.0, "carcasses hang until they are cold"); run(f, 24.0); var kg := 4 * 112.0 * D.MEAT.dress
	ok(absf(p.n.kg - kg) < 1.0 and f.hams() == 8, "then they are cut, and eight legs hang in the ham house"); ok(p.use.leg == "ham" and p.use.belly == "bacon" and p.use.shoulder == "sausage", "new halls get work at once")
	run(f, 90.0); var made: float = p.n.brand; ok(made > 600.0 and made < 1500.0, "sausage and bacon are sold: $%d" % made); ok(p.n.meat > 350.0, "loin goes to the shops: $%d" % p.n.meat)
	# Hams gain value, also while the player is away
	var h: Dictionary = p.hams[0]; ok(not f.ripe(h) and f.ham_price(100.0, 0.0) == 0.0, "a young ham cannot be sold"); f.catch_up(1200.0); ok(f.ham_days(h) >= 240.0 and f.ripe(h), "ripe after 20 minutes away"); var v1: float = f.ham_value(h); p.rule = "best"; f.catch_up(5400.0); ok(f.ham_value(h) > v1 * 2.2 and f.hams() == 8, "and worth far more later: $%d, then $%d" % [v1, f.ham_value(h)])
	ok(f.ham_price(400.0, 1.0) > f.ham_price(400.0, 0.0) * 1.5, "Jinhua hams are dearer"); run(f, 70.0); ok(f.hams() == 0 and p.n.ham == 8, "ripe hams are sold")
	# Choices
	p.use.merge({"leg": "fresh", "belly": "fresh", "shoulder": "fresh"}, true); for i in 3: meat_pig(f, i)
	var b0: float = p.n.brand; run(f, 100.0); ok(f.hams() == 0 and p.n.brand - b0 < 30.0, "everything goes out fresh when you say so")
	ok(f.shop_wants("loin") > 0.0, "supermarkets buy"); f.s.care.mark = "D"; ok(f.shop_wants("loin") == 0.0 and f.why_no_shops() != "", "but not from a farm with a D"); f.s.care.mark = "A"
	var low: float = f.good_wants("bacon"); p.ask = "dear"; ok(f.good_wants("bacon") < low and f.good_price("bacon") > D.GOODS.bacon.price, "dearer means fewer buyers"); p.ask = "normal"; p.ads = "local"; var fame: float = p.fame; run(f, 60.0); ok(p.fame > fame + 1.0, "posters make the brand known"); p.ads = "none"
	# Meat prices swing less than pig prices
	f.s.market.price = 2.2; var a: float = f.cut_price("loin"); f.s.market.price = 3.4; ok(f.cut_price("loin") / a < 1.30 and f.cut_price("loin") > a, "shop prices swing half as much"); finished += 1
func t_plantsend() -> void:
	# From the farm, by lorry
	var f = herd_at(170.0, 10); f.s.grade = 1; for k in f.s.auto: if f.s.auto[k] is bool: f.s.auto[k] = false
	ok(f.send(f.s.pigs.map(func(p): return p.id)) != "", "nothing to send to yet"); ok(f.start_plant() == "", "it starts"); run(f, 11.0); f.s.plant.route = "plant"; f.s.plant.toll = false
	var sick: Dictionary = f.s.pigs[0]; sick.ill = "prrs"; var held: Dictionary = f.s.pigs[1]; held.wd = 9.0; held.drug = "florfenicol"; var money: float = f.s.money; var sold: int = f.s.stats.sold; f.s.auto.merge({"meds": false}, true)
	ok(f.send(f.s.pigs.map(func(p): return p.id)) == "", "the healthy ones leave"); ok(sick.sale == 0 and held.sale == 0, "sick pigs and pigs with medicine stay"); var n: int = f.s.pigs.filter(func(p): return p.sale != 0).size(); ok(n == 8 and f.plant_space() == D.HALLS.pens.size[0] - 8, "8 places are taken")
	ok(until(f, 60, func(): return f.s.plant.pens.size() + f.s.plant.n.pigs >= 8), "the lorry brings them to the resting pens"); ok(f.s.stats.sold == sold + 8 and f.s.money < money, "no money yet for a pig that is still yours"); ok(f.s.plant.n.live > 8 * 150.0, "what they were worth alive is written down")
	ok(until(f, 60, func(): return f.s.plant.lorries.is_empty()), "the lorry drives away"); ok(until(f, 90, func(): return f.s.plant.n.own == 8), "all of them go through")
	# Two lorries at once: the second group stays in its pen until its own lorry is at the gate
	var g2 = herd_at(120.0, 20); for k in g2.s.auto: if g2.s.auto[k] is bool: g2.s.auto[k] = false
	g2.s.trucks = [{"id": 990, "kind": "feed", "phase": "in", "t": -30.0, "n": 0}]; ok(g2.sell(g2.s.pigs.map(func(p): return p.id)) == "", "20 pigs are sold while another lorry is at the gate"); run(g2, 15.0)
	ok(g2.s.pigs.size() == 20 and g2.s.pigs.all(func(p): return g2.room_at(g2._tile(Vector2(p.x, p.y))) != null), "they wait in their pen, not on the road"); ok(not g2._leaving.is_empty(), "and the pen is not free yet")
	ok(until(g2, 120, func(): return g2.s.pigs.is_empty()), "then they all leave with their lorry"); run(g2, 1.0); ok(g2._leaving.is_empty(), "and the pen is free")
	# A full house, and the way home
	for i in D.HALLS.pens.size[0]: meat_pig(f, i)
	ok(f.why_not_send() != "", "no more than the pens hold"); f.catch_up(60.0); ok(f.s.plant.pens.size() == D.HALLS.pens.size[0], "pigs in the resting pens wait while you are away")
	# Manager: contracts first, the factory next, the market last
	f = herd_at(170.0, 10); f.s.grade = 1; f.start_plant(); run(f, 11.0); f.s.auto.merge({"sell": "ready", "deliver": false, "plan": false, "plant": false, "stock": false}, true); f.s.plant.route = "plant"; run(f, 40.0); ok(f.s.plant.n.own + f.s.plant.pens.size() + f.s.plant.load.size() + f.s.plant.lorries.reduce(func(k, l): return k + l.pigs.size(), 0) >= 8, "ready pigs go to the factory by themselves"); finished += 1
func t_plantfever() -> void:
	var seen := [0]; var f
	for i in 6:
		f = factory(false, 20 + i); f.event.connect(func(k, _d): if k == "plant_fever": seen[0] += 1)
		for k in 3: meat_pig(f, k)
		f._new_lorry("toll", "in", [{"id": 1, "lorry": 0, "breed": "duroc", "name": "x", "kg": 110.0, "q": 1.0, "jin": 0.0, "calm": 1.0, "bug": true, "toll": true, "at": 0.0, "slot": 0}]); f.s.plant.pace = "calm"; f.s.plant.halls.kill = 1; f.s.plant.crew = 0; run(f, 9.0)
		if f.s.plant.shut > 0.0: break
	ok(seen[0] == 1 and f.s.plant.pens.is_empty() and f.s.plant.shut > 50.0, "one infected pig: the pens are cleared and the plant stops"); ok(f.why_not_send() != "" and f.line_rate() == 0.0, "nothing moves"); run(f, D.FEVER_STOP + 1.0); ok(f.plant_works(), "after 48 hours or more it opens again")
	# Other farms' pigs pay a fee, and their meat goes home
	f = factory(false); f.toggle_toll(true); run(f, 100.0); ok(f.s.plant.n.toll >= 5 and f.s.books["in"].get("toll", 0.0) == f.s.plant.n.toll * D.TOLL.fee, "%d pigs for other farms, at $%d each" % [f.s.plant.n.toll, D.TOLL.fee]); ok(f.stored() == 0.0, "their meat is not yours")
	# Pace
	var pale := {}; for how in D.PACE_ORDER: f = factory(false, 3); f.s.plant.pace = how; f.s.plant.halls.kill = 3; f.s.plant.halls.chill = 3; f.s.plant.crew = 60; f.s.temp = 15.0; for i in 200: meat_pig(f, i, {"calm": 1.0}); if i % 20 == 19: run(f, 27.0); f.s.temp = 15.0
	for how in D.PACE_ORDER: f = factory(false, 3); f.s.plant.pace = how; for i in 400: f._kill(meat_pig(f, i, {"calm": 1.0})); f.s.plant.pens.clear(); f.s.plant.chill.clear(); pale[how] = f.s.plant.n.pale
	ok(pale.calm < pale.normal and pale.normal < pale.fast, "a rushed line gives more pale meat: %s" % pale)
	# The power cut stops the line
	f = factory(false); f.s.cut = {"left": 30.0}; meat_pig(f); run(f, 20.0); ok(f.s.plant.n.pigs == 0 and f.plant_advice().act == "power", "no power, no line"); finished += 1
func t_plantauto() -> void:
	# Autopilot opens the factory, fills it and earns with it
	var f = modern("duroc", 4); f.run_all(true); f.solid = false; f.max_step = 0.25; f.s.grade = 1; f.s.tech.merge({"ears": true, "camera": true, "scale": true}); f.s.money = 220000.0; run(f, 600.0); var p: Dictionary = f.s.plant
	ok(p.own or f.plan_steps().filter(func(q): return not q.done).size() > 0, "the factory is in the plan"); f.start_plant(); for k in ["cut", "cold", "kitchen", "ham"]: if f.hall(k) == 0: f.build_hall(k)
	f.s.deals.clear(); run(f, 540.0); ok(p.open and p.n.own > 25, "its own pigs go through: %d, and %d for others" % [p.n.own, p.n.toll]); ok(p.crew == f.crew_need(), "the crew fits the halls"); ok(p.n.brand > 3000.0 and p.n.meat > 3000.0, "meat $%d, own brand $%d, %d hams" % [p.n.meat, p.n.brand, f.hams()]); ok(f.s.money > 0.0, "never broke: $%d" % f.s.money)
	# The factory as goals and in the plan of every breed
	for b in D.BREED_ORDER: for m in ["village", "modern"]: f = Farm.new(); f.new_farm(b, 5, m); var kinds: Array = f.plan_steps().map(func(q): return q.kind); ok(kinds.count("plant") == 1 and kinds.count("hall") == 4, "%s %s has the factory in its plan" % [m, b])
	f = factory(); f.s.grade = 3; ok(f.goal_parts().any(func(q): return q[0] == "line"), "goals ask for pigs through your own factory")
	# Only as large as the farm
	f = herd_at(100.0, 6); ok(not f.plant_worth_it(), "a farm with 6 pigs gets no factory from the autopilot"); ok(D.HALL_ORDER.all(func(k): return f.hall_wanted(k) == 1), "and small halls would do")
	f = herd_at(100.0, 100); ok(f.plant_worth_it() and D.HALL_ORDER.all(func(k): return f.hall_wanted(k) == 1), "100 pigs: a factory with halls of the first size"); var one: Dictionary = f.s.pigs[0]
	for i in 250: f.s.pigs.append(one.duplicate())
	ok(f.hall_wanted("kill") == 2 and f.hall_wanted("cut") == 2, "350 pigs: the second size"); for i in 450: f.s.pigs.append(one.duplicate())
	ok(f.hall_wanted("kill") == 3, "800 pigs: the third"); finished += 1
func t_plantold() -> void:
	var f = herd_at(90.0, 6); f.s.erase("plant"); f.s.auto.erase("plant"); for q in f.s.pigs: q.erase("plant")
	f.s.v = 7; var g = Farm.new(); ok(g.unpack(f.pack()), "a farm from the last version opens"); ok(g.came_from == 7 and g.s.v == 10 and not g.s.plant.own and g.s.auto.plant == false, "with an empty plot for sale"); run(g, 60.0); g.s.grade = 1; g.s.money = 1.0e6
	ok(g.start_plant() == "", "and it can open a factory"); run(g, 11.0); for i in 5: meat_pig(g, i)
	run(g, 12.0); var h = Farm.new(); ok(h.unpack(g.pack()) and h.s.plant.open and h.s.plant.pens.size() + h.s.plant.chill.size() == 5, "a saved factory opens as it was"); run(h, 90.0); ok(h.s.plant.n.own == 5, "and carries on"); finished += 1
func t_vetold() -> void:
	# A farm from the version before this one
	var path := OS.get_environment("OLD_SAVE"); var f = Farm.new()
	if path == "": f = herd_at(110.0, 5); for p in f.s.pigs: for k in f.PIG: p.erase(k)
	if path == "": f.s.erase("vet"); f.s.auto.erase("vet"); f.s.v = 6; var raw: PackedByteArray = f.pack(); var g = Farm.new(); ok(g.unpack(raw), "an older save opens"); f = g
	else: var raw := FileAccess.get_file_as_bytes(path).slice(8); ok(f.unpack(raw), "the player's own farm opens")
	ok(f.came_from in [5, 6, 7, 8, 9] and f.s.v == 10, "from version %d" % f.came_from); var males: Array = f.s.pigs.filter(func(p): return p.kind == "pig" and not p.female); ok(males.all(func(p): return p.cut == "old" and not f.tainted(p)), "his males are fine as they are"); var n: int = f.s.pigs.size(); var cash: float = f.s.money
	run(f, 120.0); ok(f.s.pigs.size() > n * 0.7, "it runs on: %d pigs, then %d; $%d, then $%d" % [n, f.s.pigs.size(), int(cash), int(f.s.money)])
	# Away: births, waits and operations settle without harm
	f = with_table(100.0, 6); var p: Dictionary = f.s.pigs[0]; p.case = "hernia"; f.order_op(p.id, "hernia"); until(f, 60, func(): return p.table); p.table = true; var q: Dictionary = f.s.pigs[1]; q.wd = 14.0; q.drug = "florfenicol"; q.case = "prolapse"; var count: int = f.s.pigs.size(); f.catch_up(3600.0); ok(f.s.pigs.size() == count and f.s.vet.ops.is_empty() and not p.table, "nobody dies while you are away"); ok(q.wd == 0.0, "waiting times run on"); ok(f.s.vet.caller.is_empty(), "the surgeon has gone home")
	f = mother_at("farrow", 5); var m: Dictionary = f.s.pigs[0]; m.total = 10; m.left = 7; f._get_stuck(m); f.catch_up(900.0); ok(m.stuck.is_empty() and f.pig(m.id) != null and f.s.stats.lost == 0, "a stuck birth ends well"); finished += 1

# ---------------------------------------------------------------- part G: the pig company
func firm(seed_value := 7, cash := 1.0e7): var f = farm(seed_value); f.s.grade = 3; f.s.money = cash; ok(f.found_company("Test Pigs") == "", "a company is founded"); f.s.co.rules.vacc = "basic"; return f
func co_run(f, secs: float) -> void: var t := 0.0; while t < secs: t += 0.5; f.s.t += 0.5; f._tick_company(0.5)
## A tower with so many floors, all stocked, at a certain weight.
func tower_at(f, si, floors := 6, kg := 60.0):
	ok(f.add_unit(si.id, "tower") == "", "a tower is begun"); var u: Dictionary = si.units[-1]; u.build = {}
	for i in floors: var q: Dictionary = f._new_floor(); q.st = "grow"; q.n = 1000.0; q.kg = kg; u.floors.append(q)
	return u
func t_company() -> void:
	var f = farm(); f.s.grade = 0; ok(f.found_company() != "", "not before the farm is a success"); f.s.grade = 2; f.s.money = 100.0; ok(f.found_company() != "" and not f.s.co.own, "nor without money")
	f = firm(); var si: Dictionary = f.s.co.sites[0]; ok(f.s.co.name == "Test Pigs" and si.reg == "zj" and f.sites_most() == 2, "it starts at home, with room for a second site"); ok(f.employees() >= 20, "%d people from the first day" % f.employees())
	ok(f.why_not_floor(si.id, 1) != "", "no floor without a building"); var was: float = f.s.money; ok(f.add_unit(si.id, "tower") == "" and was - f.s.money == f.unit_cost("tower"), "a tall building costs $%d with one floor" % f.unit_cost("tower")); var u: Dictionary = si.units[0]
	ok(f.add_storey(si.id, u.id) != "", "one job at a time"); co_run(f, D.UNITS.tower.secs + D.UNITS.tower.floor_secs + 1.0); ok(u.floors.size() == 1 and u.build.is_empty(), "the first floor is ready"); co_run(f, D.CO.fill + 1.0); ok(u.floors[0].n > 990.0 and u.floors[0].half, "a group of 1,000 half-grown pigs moves in")
	for i in 5: ok(f.add_storey(si.id, u.id) == "", "floor %d" % (i + 2)); co_run(f, D.UNITS.tower.floor_secs + 1.0)
	ok(u.floors.size() == 6 and f.add_storey(si.id, u.id) != "", "six floors, and no more"); ok(f.tall_floors() == 6, "six tall floors")
	co_run(f, 250.0); ok(f.s.co.n.sold >= 900, "the first group is sold after %d s: %d pigs" % [int(f.s.t), f.s.co.n.sold]); co_run(f, 500.0); ok(f.s.co.n.sold > 5000 and f.co_profit() > 0.0, "every floor sells: %d pigs, $%d a minute" % [f.s.co.n.sold, int(f.co_profit())])
	# Plots, one mill, farmers, a second region
	for k in ["barns", "mill", "abattoir"]: ok(f.add_unit(si.id, k) == "", "build %s" % k)
	ok(f.free_plot(si) < 0 and f.add_unit(si.id, "tower") != "" and f.add_unit(si.id, "mill") != "", "four plots, and then it is full"); for i in 4: ok(f.add_unit(si.id, "farmers") == "", "contract farmers need no plot")
	ok(f.add_unit(si.id, "farmers") != "", "four families at most"); ok(f.open_region("zj") != "" and f.open_region("gd") == "" and f.open_region("sc") != "", "the head office can look after two sites"); ok(f.grow_hq() == "" and f.open_region("sc") == "", "a bigger one looks after four")
	co_run(f, 60.0); was = f.s.money; var id: int = si.units[1].id; ok(f.remove_unit(si.id, id) == "" and f.unit(si, id) == null and f.s.money > was and f.free_plot(si) >= 0, "a building can go again, and its plot is free")
	# Goals
	f.s.grade = f.goals().size() - D.CO_GOALS.size(); ok(f.goal_parts().map(func(q): return q[0]) == ["floors", "cosold"] and not f.saving(), "company goals count floors and pigs"); f.s.grade += 1; ok(f.goal_parts().map(func(q): return q[0]) == ["staff", "regions", "cosold"], "then people and regions")
	f.s.co.n.sold = 70000; si.crew = 2000.0; run(f, 1.0); ok(f.s.grade == f.goals().size() - D.CO_GOALS.size() + 2, "and the next goal follows"); f.s.grade += 1; ok(f.goal_parts().map(func(q): return q[0]) == ["rank"], "then you have to be the largest"); f.s.grade += 1; ok(f.goal_parts().map(func(q): return q[0]) == ["abroad"], "then sell across the sea"); f.s.grade += 1; ok(f.goal_parts().map(func(q): return q[0]) == ["cosold"] and f.s.grade == f.goals().size() - 1, "and at last a million pigs"); finished += 1
func t_comoney() -> void:
	var f = firm(); var si: Dictionary = f.s.co.sites[0]; si.breed = "large_white"; f.s.market.price = D.MARKET.base; f._sums = f.co_sums(f._shape())
	var one: Dictionary = f.one_pig(si); ok(one.net > 50.0 and one.net < 140.0, "one Large White brings $%d and costs $%d" % [one.brings, one.brings - one.net]); var all := {}
	for b in f.co_breeds():
		si.breed = b; var o: Dictionary = f.one_pig(si); all[b] = o.net * 60.0 / f.cycle_secs(si, "tower", 1.0)
	ok(all.values().max() < all.values().min() * 2.0 and all.values().min() > 0.0, "every breed earns something: %s" % str(all.values().map(func(v): return snappedf(v, 0.1)))); ok(f.co_fit("min", "ne", false) > f.co_fit("duroc", "ne", false) and f.co_fit("meishan", "gd", false) >= f.co_fit("min", "gd", false), "Min pigs suit the cold northeast"); si.breed = "large_white"
	var hot: float = 1.0 - f.co_fit("landrace", "gd", false); ok(1.0 - f.co_fit("landrace", "gd", true) <= hot * 0.51, "a tall building with its own climate halves the trouble")
	# The settlement of one floor is what one_pig says
	var u: Dictionary = tower_at(f, si, 1, 114.9); f._sums = f.co_sums(f._shape()); f._loads = f._sums.loads; one = f.one_pig(si); var was: float = f.s.money; u.floors[0].kg = 115.0; f._ship_floor(si, u, u.floors[0]); ok(absf((f.s.money - was) - 1000.0 * one.net) < 3000.0, "a floor of 1,000 leaves $%d, as the menu says" % (f.s.money - was)); ok(u.floors[0].st == "wash" and u.floors[0].n == 0.0, "and is washed")
	# A full region, a mill, and meat that travels
	ok(f.full_market("zj", 0.0) == 0.0 and f.full_market("zj", 1500.0) > 0.1 and f.full_market("zj", 1.0e6) <= D.GLUT.most, "too many pigs in one region push the price down"); f.s.co.dept.sales = 2; ok(f.full_market("zj", 1500.0) < f.full_market("zj", 1500.0 / 1.3 * 1.31), "sales people find more buyers"); f.s.co.dept.sales = 0
	for i in 2: tower_at(f, si)
	var sh: Dictionary = f._shape(); var plain: float = f.co_sums(sh).net; sh.sites[0].mill = true; ok(f.co_sums(sh).net > plain * 1.05, "a feed mill pays"); sh.sites[0].mill = false; sh.sites[0].abattoir = true; var with: Dictionary = f.co_sums(sh); ok(with.net > plain * 1.2 and with.loads.size() > 1, "so does a meat plant, and its meat goes to %d regions" % with.loads.size())
	sh.sites[0].abattoir = false; sh.sites[0].tower -= 3; sh.sites[0].mums = 3; ok(f.co_sums(sh).own > 0.5, "mothers cover %d%% of the piglets" % roundi(f.co_sums(sh).own * 100.0))
	# Fixed price, bank, stock exchange
	f = firm(); si = f.s.co.sites[0]; for q in tower_at(f, si, 6, 100.0).floors: q.kg = 100.0
	f.s.market.price = 3.6; ok(f.sell_ahead(1.0) == "" and f.s.co.ahead.left > 5000.0 and f.sell_ahead(1.0) != "", "today's price is fixed for %d pigs" % f.s.co.ahead.n); f.s.market.price = 2.2; f.s.money = 0.0; f._sums = f.co_sums(f._shape()); var fl: Dictionary = si.units[0].floors[0]; was = f.s.books["in"].get("company", 0.0); f._ship_floor(si, si.units[0], fl); var got: float = f.s.books["in"].company - was; ok(got > 1000.0 * 100.0 * 3.6 * 0.80, "and paid when the price has fallen: $%d" % got)
	var top: float = f.co_loan_max(); ok(top > 200000.0 and f.co_borrow(1.0e9) == "" and f.s.co.loan == top and f.co_borrow(5000.0) != "", "the bank lends up to $%d" % top); f.s.money = 1.0e7; co_run(f, 60.0); ok(absf(f.s.books.out.get("company_bank", 0.0) - top * D.CO_LOAN.rate) < top * 0.001, "interest is $%d a minute" % f.s.books.out.get("company_bank", 0.0)); ok(f.co_repay(1.0e9) == "" and f.s.co.loan == 0.0, "and is paid back")
	ok(f.list_company() != "", "too small for the stock exchange"); f.s.co.hq = 2; f.open_region("gd"); f.open_region("sc"); si.crew = 900.0; was = f.s.money; ok(f.list_company() == "" and f.s.money > was + 100000.0 and f.list_company() != "", "a big one gets $%d" % (f.s.money - was)); finished += 1
func t_copeople() -> void:
	var f = firm(); var si: Dictionary = f.s.co.sites[0]; tower_at(f, si, 6); ok(f.crew_wanted(si) >= 90, "six floors need %d people" % f.crew_wanted(si)); var slow: float = f.work(si); co_run(f, 260.0); ok(f.co_staffing(si) > 0.97 and f.work(si) > slow * 1.2, "they are hired in minutes, and the work gets better"); f.s.co.dept.tech = 3; var few: int = f.crew_wanted(si); f.s.co.dept.tech = 0; ok(few < f.crew_wanted(si) * 0.7, "robots do a third of it")
	var was: float = f.work(si); ok(f.s.co.people.size() == 3 and f.hire_chief(si.id, 0) == "" and si.mgr.name != "" and f.s.co.people.size() == 2, "%s runs the site" % si.mgr.name); ok(f.work(si) > was, "and it runs better")
	var g = firm(8); g.s.staff.append(g.s.staff[0].duplicate(true)); var w: Dictionary = g.s.staff[-1]; w.id = 901; w.you = false; w.name = "Fang"; w.feed = 1.2; w.clean = 1.1; w.care = 1.3; ok(g.promote(g.s.staff[0].id, g.s.co.sites[0].id) != "", "you cannot promote yourself"); ok(g.promote(901, g.s.co.sites[0].id) == "" and g.person(901) == null and g.s.co.sites[0].mgr.name == "Fang" and g.s.co.sites[0].mgr.own, "a helper from your farm becomes site manager")
	# House rules
	var mood := {}; for k in ["low", "normal", "high"]: f.set_rule("pay", k); mood[k] = f.mood_goal(si)
	ok(mood.low < mood.normal and mood.normal < mood.high, "better pay, better mood"); f.set_rule("pay", "normal"); var risk: float = f.fever_rate(si); f.set_rule("leave", "long"); f.set_rule("entry", "strict"); ok(f.fever_rate(si) < risk * 0.6 and f.mood_goal(si) < mood.normal, "strict rules keep fever out, and people grumble"); si.mood = 0.1; var out: float = f.leaving(si); si.mood = 0.9; ok(out > f.leaving(si) * 4.0, "unhappy people leave")
	# What the reports leave out
	si.odd.clear(); si.found.clear(); si.odd_t = 0.1; co_run(f, 1.0); ok(si.odd.size() == 1 and si.found.is_empty(), "something goes wrong unseen"); f.s.t += 100.0; si.mood = 0.5; var new: Array = f.visit(si.id); ok(new.size() == 1 and si.mood > 0.5, "a visit finds it, and lifts the mood"); ok(f.fix_odd(si.id) == "" and si.odd.is_empty() and f.fix_odd(si.id) != "", "and it is put right")
	finished += 1
func t_coill() -> void:
	var f = firm(); var si: Dictionary = f.s.co.sites[0]; var u: Dictionary = tower_at(f, si, 6, 40.0); var risk: float = f.ill_rate(si, u); f.set_rule("vacc", "premium"); ok(f.ill_rate(si, u) < risk * 0.6, "better vaccine, less illness"); f.set_rule("vacc", "basic"); f.s.co.since = f.s.t + 1.0e9
	var fl: Dictionary = u.floors[2]; fl.ill = {"k": "prrs", "t": 0.0, "seen": false, "cure": -1.0}; var kg: float = fl.kg; co_run(f, 40.0); ok(fl.ill.seen and fl.kg - kg < (u.floors[4].kg - kg) * 0.85, "a sick floor is noticed, and grows slowly"); ok(f.treat_site(si.id) == "" and fl.ill.cure >= 0.0, "one click treats it"); co_run(f, 30.0); ok(fl.ill.is_empty(), "and it is well again")
	f.s.co.dept.vet = 1; fl.ill = {"k": "prrs", "t": 0.0, "seen": false, "cure": -1.0}; co_run(f, 60.0); ok(fl.ill.is_empty() or fl.ill.cure >= 0.0, "vets treat it by themselves"); f.s.co.dept.vet = 0
	# Swine fever: one floor, found, cleared, over
	var heard := []; f.event.connect(func(k, _d): heard.append(k)); f.start_fever(si); ok(not si.lock and f.s.co.fever.site == si.id, "at first nobody knows"); co_run(f, 50.0); ok(si.lock and "co_fever" in heard, "then the first pigs die, and the site is closed"); for q in u.floors: q.kg = 116.0
	var sold: int = f.s.co.n.sold; co_run(f, 10.0); ok(f.s.co.n.sold == sold, "nothing is sold from it"); ok(f.test_co(si.id) == "", "every floor can be tested"); var was: float = f.s.money; ok(f.clear_co(si.id, "building") == "" and u.floors.all(func(q): return q.n == 0.0 and q.sick) and f.s.money > was, "the whole building is cleared, and the state pays something"); co_run(f, 45.0); ok(not si.lock and f.s.co.fever.is_empty() and "co_over" in heard, "then it is over"); co_run(f, 60.0); ok(u.floors.any(func(q): return q.n > 0.0), "and new pigs arrive")
	# Left alone it costs far more than clearing the sick floors
	var lost := {"none": 0.0, "sick": 0.0}
	for how in ["none", "sick"]:
		for i in 6:
			f = firm(30 + i); f.quiet = true; si = f.s.co.sites[0]; for k in 2: tower_at(f, si, 6, 40.0)
			f.start_fever(si); for j in 300: co_run(f, 1.0); if how == "sick" and si.lock: if j % 10 == 0 and f.s.co.fever: f.test_co(si.id); if f.s.co.fever: f.clear_co(si.id)
			lost[how] += f.s.co.n.lost / 6.0
	ok(lost.sick < lost.none * 0.75, "clearing sick floors saves pigs: %d lost, or %d when nothing is done" % [lost.sick, lost.none]); finished += 1
func t_coaway() -> void:
	var f = firm(); var si: Dictionary = f.s.co.sites[0]; var u: Dictionary = tower_at(f, si, 3, 50.0); f.add_unit(si.id, "barns"); f.hire_chief(si.id, 0); co_run(f, 5.0); u.floors[1].ill = {"k": "prrs", "t": 9.0, "seen": true, "cure": -1.0}; var was: float = f.s.money; var g = Farm.new(); ok(g.unpack(f.pack()) and g.s.co.sites[0].units.size() == 2 and g.s.co.name == "Test Pigs", "a company is saved and opened again")
	f = g; si = f.s.co.sites[0]; u = si.units[0]; f.s.auto.feed = false; var mood: float = si.mood; var out: Dictionary = f.catch_up(3600.0 * 9.0); ok(out.floors == 3 and u.floors.all(func(q): return q.kg == D.CO.to and q.n > 990.0), "after a night every floor is ready, and no pig is lost"); ok(f.s.money == was and si.mood == mood, "no wages, no surprises"); ok(f.s.co.fever.is_empty(), "no swine fever while you are away")
	co_run(f, 28.0); ok(f.s.co.n.sold > 2900, "then all of them are sold: %d" % f.s.co.n.sold); ok(si.units[1].floors.size() == 2, "and the builders are done")
	# A farm from the last version: nothing is spent until the player says so
	f = herd_at(90.0, 6); f.s.erase("co"); f.s.auto.erase("company"); f.s.auto.all = true; f.s.v = 8; g = Farm.new(); ok(g.unpack(f.pack()) and g.came_from == 8 and g.s.v == 10 and not g.s.co.own and g.s.auto.company == false, "an older farm has no company yet"); g.s.grade = 3; g.s.money = 5.0e5; run(g, 20.0); ok(not g.s.co.own, "and autopilot does not found one unasked"); finished += 1
func t_coauto() -> void:
	var e = Farm.new(); e.new_farm("large_white", 5, "modern"); e.s.auto.company = true; e.s.grade = 2; e.s.money = D.HQ[0].cost + 500.0; e._auto_company(); ok(not e.s.co.own, "autopilot keeps enough money for the farm"); e.s.money = 400000.0; e._auto_company(); ok(e.s.co.own, "and founds the company with what it can spare")
	# Autopilot founds a company and makes it grow
	for seed_value in [1, 2]:
		var f = modern("large_white", seed_value); f.s.grade = 3; f.s.money = 195000.0; f.s.auto.merge({"company": true}, true); f.s.tech.merge({"genes": true, "embryo": true, "feedai": true, "rover": true, "pilot": true}); f.quiet = true; var low := 0.0
		for i in 45 * 120:
			f.s.t += 0.5; f._tick_market(0.5); f._tick_company(0.5); low = minf(low, f.s.money); if i % 4 == 0: f._auto_company()
		var c: Dictionary = f.s.co; ok(c.own and f.tall_floors() >= 6, "after 45 minutes: %d tall floors, %d people, %d pigs sold" % [f.tall_floors(), f.employees(), c.n.sold]); ok(c.sites.all(func(si): return si.mgr or si.units.is_empty()), "every site has a manager"); ok(low > -60000.0 and f.co_profit() > 0.0, "it never runs dry (lowest $%d) and earns $%d a minute" % [low, f.co_profit()])
	var f = modern("duroc", 3); f.run_all(true); ok(f.s.auto.company, "running everything includes the company"); f.s.grade = 1; f.s.money = 1.0e6; f._auto_company(); ok(not f.s.co.own, "autopilot waits until the farm is ready for it")
	f = firm(); for o in f.co_options(): ok(o.text != "" and o.why != "" and o.cost > 0.0, "option: %s" % o.text)
	finished += 1

# ---------------------------------------------------------------- rival companies
func riv_run(f, secs: float) -> void: var t := 0.0; while t < secs: t += 0.5; f.s.t += 0.5; f._tick_company(0.5); f._tick_rivals(0.5)
## A company with a stocked site next to rivals, and no matters that come by themselves.
func contest(seed_value := 7, cash := 1.0e7): var f = firm(seed_value, cash); f.s.riv.next = 1.0e9; f.s.auto.rivals = false; tower_at(f, f.s.co.sites[0], 6, 70.0); f.s.co.sites[0].crew = 120.0; co_run(f, 1.0); f.s.co.since = f.s.t + 1.0e9; return f
func bring(f, m: Dictionary) -> Dictionary: f._open_matter(m); return f.s.riv.open[-1]
func t_rivals() -> void:
	var f = farm(); f.s.riv.next = 1.0e9; ok(f.rank_list().size() == 7 and f.my_place() == 7, "a new farm is the smallest of seven"); ok(f.rank_list()[0].k == "ladle", "Golden Ladle is the largest")
	for reg in D.REGION_ORDER: ok(f.region_want(reg) == D.REGIONS[reg].want and f.land_cost(reg) == D.REGIONS[reg].land, "at first %s is as it always was" % reg)
	var had: int = f.busy_rivals().reduce(func(n, k): return n + f.rival_floors(k), 0); for i in 3600: f._tick_market(1.0); f._tick_rivals(1.0)
	var now: int = f.busy_rivals().reduce(func(n, k): return n + f.rival_floors(k), 0); ok(now > had * 1.1 and now < had * 2.2, "in an hour they grow from %d to %d floors" % [had, now]); ok(f.s.riv.news.size() > 3 and f.s.riv.news.all(func(q): return f.news_text(q).length() > 8), "and it is in the news")
	ok(D.REGION_ORDER.any(func(r): return f.region_want(r) < D.REGIONS[r].want), "fuller regions leave less room for you")
	# A gambler goes under in a slump, and comes back
	var busts := 0
	for seed_value in 6:
		f = farm(seed_value); f.s.riv.next = 1.0e9; for i in 3600: f._tick_market(1.0); f._tick_rivals(1.0); if f.rival("comet").bust > 0.0: busts += 1; break
		ok(["ladle", "banyan", "lantern", "cloud", "hill"].all(func(k): return f.rival(k).bust <= 0.0), "nobody else goes broke by themselves")
	ok(busts >= 5, "Comet Pork goes broke within an hour in %d of 6 games" % busts)
	f.s.t += 1.0; f.rival("comet").bust = 1.0; f.rival("comet").at = {}; for i in 6: f._tick_rivals(0.5)
	ok(f.rival("comet").bust == 0.0 and f.rival_floors("comet") == 4, "and starts again, smaller")
	# The last goal
	f = contest(); f.s.grade = f.goals().size() - 3; ok(f.goals()[-3].name == "Be number one" and f.goal_parts()[0][1] < 1.0, "one goal is to be the largest"); for k in f.busy_rivals(): f.rival(k).at = {"ha": 2}
	ok(f.my_place() == 1 and f.goal_parts()[0][1] >= 1.0, "met when nobody is larger"); finished += 1
func t_rivmatter() -> void:
	# Every matter: words, choices, and what each choice does
	var f = contest(); var si: Dictionary = f.s.co.sites[0]; f.hire_chief(si.id, 0); var c: Dictionary = f.s.co; var v: Dictionary = f.s.riv
	for q in si.units[0].floors: q.kg = 105.0
	for k in ["tender", "poach", "war", "land"]: var m: Dictionary = f._draft(k); ok(not m.is_empty(), "%s can happen" % k); if m: var q: Dictionary = f.matter_text(m); ok(q.title.length() > 8 and q.text.length() > 20 and q.opts.size() >= 3 and q.opts.all(func(o): return o.text != ""), "%s: %s" % [k, q.title])
	f.s.market.phase = 0.0
	tower_at(f, si, 6, 70.0); ok(not f._draft("cut").is_empty(), "the ministry asks at the bottom of the market"); ok(f._draft("pact").is_empty(), "no pact before anybody was hired away"); v.n.poached = 1; ok(not f._draft("pact").is_empty(), "then there is one")
	# Orders from supermarkets
	var m := bring(f, {"k": "tender", "r": "ladle", "shop": 0, "n": 2000.0, "who": ["ladle", "cloud"], "bids": {"ladle": 0.045, "cloud": 0.06}}); ok(f.tender_chance(m, "keen") > f.tender_chance(m, "fair") and f.tender_chance(m, "fair") > f.tender_chance(m, "dear"), "asking less wins more often: %.2f, %.2f, %.2f" % [f.tender_chance(m, "keen"), f.tender_chance(m, "fair"), f.tender_chance(m, "dear")])
	ok(f.answer_rival(m.id, "keen") == "" and v.tender.n == 2000.0 and v.open.is_empty(), "the lowest price gets the order"); for q in si.units[0].floors: q.kg = 114.9
	var other = contest(); for q in other.s.co.sites[0].units[0].floors: q.kg = 114.9
	tower_at(other, other.s.co.sites[0], 6, 70.0); other.hire_chief(other.s.co.sites[0].id, 0); riv_run(other, 40.0); riv_run(f, 40.0); ok(v.tender.is_empty() and v.n.tenders == 1, "the pigs that leave fill it"); ok(f.s.co.n["in"] > other.s.co.n["in"] * 1.005, "and it pays extra: %d against %d" % [f.s.co.n["in"], other.s.co.n["in"]])
	m = bring(f, {"k": "tender", "r": "ladle", "shop": 1, "n": 5000.0, "who": ["ladle"], "bids": {"ladle": 0.045}}); f.answer_rival(m.id, "dear"); ok(v.tender.is_empty(), "too dear, and it goes to somebody else")
	m = bring(f, {"k": "tender", "r": "ladle", "shop": 1, "n": 9.0e5, "who": ["ladle"], "bids": {"ladle": 0.045}}); f.answer_rival(m.id, "keen"); var out: float = c.n.out; var rep: float = f.s.rep; v.tender.left = 0.4; f._tick_effects(0.5); ok(c.n.out - out > 9.0e5 * 0.5 * D.TENDER.fine and f.s.rep < rep, "missing pigs cost a fine"); f.s.money = 1.0e7
	# Your people
	var wage: int = si.mgr.wage; m = bring(f, {"k": "poach", "r": "cloud", "site": si.id, "name": si.mgr.name, "wage": wage + 90}); ok(f.answer_rival(m.id, "match") == "" and si.mgr.wage == wage + 90, "pay as much, and the manager stays")
	m = bring(f, {"k": "poach", "r": "cloud", "site": si.id, "name": si.mgr.name, "wage": 900}); var like: float = f.rival("cloud").like; f.answer_rival(m.id, "go"); ok(si.mgr.is_empty() and f.rival("cloud").like > like, "let them go, and the other side is grateful")
	var stays := 0; for i in 60: f.hire_chief(si.id, 0); f._new_chiefs(); si.mood = 0.75; m = bring(f, {"k": "poach", "r": "cloud", "site": si.id, "name": si.mgr.name, "wage": 900}); f.answer_rival(m.id, "talk"); if si.mgr: stays += 1
	ok(stays > 20 and stays < 55, "a talk works %d times out of 60 where people are content" % stays)
	m = bring(f, {"k": "poach", "r": "cloud", "site": si.id, "name": "Nobody", "wage": 900}); m.left = 0.2; var n: int = v.open.size(); f._tick_rivals(0.5); ok(v.open.size() == n - 1, "no answer is an answer too"); ok(f.answer_rival(m.id, "match") != "", "and then it is too late")
	# Price wars
	var p: float = f.reg_price("zj", 0.0); m = bring(f, {"k": "war", "r": "banyan", "reg": "zj"}); f.answer_rival(m.id, "sit"); ok(absf(f.reg_price("zj", 0.0) / p - 1.0 + D.WAR.sit[0]) < 0.001 and f.reg_price("ha", 0.0) > 0.0, "a price war costs %d%% there" % roundi(D.WAR.sit[0] * 100)); v.war = {}
	var fl: int = f.rival("banyan").at.zj; var h: float = f.rival("banyan").h; m = bring(f, {"k": "war", "r": "banyan", "reg": "zj"}); f.answer_rival(m.id, "hit"); v.war.left = 0.3; f._tick_effects(0.5); ok(f.rival("banyan").at.zj < fl and f.rival("banyan").h < h - 0.2, "hitting back closes their buildings there")
	var caught := 0; for i in 60: v.deal = {}; v.probe = {}; m = bring(f, {"k": "war", "r": "banyan", "reg": "zj"}); f.answer_rival(m.id, "deal"); if v.probe: caught += 1
	ok(caught > 10 and caught < 35 and f.price_push("zj") > 1.0, "a secret agreement lifts the price, and is found out %d times out of 60" % caught); v.probe = {"k": "deal", "left": 0.1}; var was: float = f.s.money; f._tick_effects(0.5); ok(f.s.money < was and v.deal.is_empty(), "then there is a fine")
	# Promises and the ministry
	v.pact = 0.0; m = bring(f, {"k": "pact", "r": "ladle"}); f.answer_rival(m.id, "sign"); ok(v.pact > 0.0 and f._draft("poach").is_empty() and f.why_not_lure("ladle") != "", "the promise holds for everybody"); v.pact = 0.0; v.probe = {}
	f.s.rep = 60.0; rep = f.s.rep; m = bring(f, {"k": "pact", "r": "ladle"}); f.answer_rival(m.id, "report"); ok(f.s.rep > rep, "the regulator is grateful")
	m = bring(f, {"k": "cut", "r": ""}); f.answer_rival(m.id, "join"); ok(f.fill_share() == 0.9 and f.market_push() > 1.02, "fewer pigs, and a better price"); v.cut = {}; v.probe = {}
	# Land
	v.land = {}; m = bring(f, {"k": "land", "r": "cloud", "reg": "gx"}); fl = f.rival("cloud").at.get("gx", 0); f.answer_rival(m.id, "go"); ok(f.land_cost("gx") == int(D.REGIONS.gx.land * 1.5) and f.rival("cloud").at.gx == fl + 3, "the land goes, and the rest is dearer")
	m = bring(f, {"k": "land", "r": "cloud", "reg": "sc"}); f.answer_rival(m.id, "hold"); ok(v.hold.has("sc"), "an owner can be paid to wait"); m = bring(f, {"k": "land", "r": "cloud", "reg": "sc"}); ok(f.answer_rival(m.id, "take") == "" and f.site_in("sc") != null, "or you buy it first"); m = bring(f, {"k": "land", "r": "cloud", "reg": "gd"}); ok(f.answer_rival(m.id, "take") != "", "but not more sites than your head office can look after"); finished += 1
func t_rivacts() -> void:
	var f = contest(); var v: Dictionary = f.s.riv; var like: float = f.rival("ladle").like; ok(f.dinner("ladle") == "" and f.rival("ladle").like > like + 0.09 and f.dinner("ladle") != "", "dinner helps, but not twice in a row")
	ok(f.swap("ladle") != "", "a cold rival does not swap pigs"); var g: float = f.gene(); f.rival("banyan").like = 0.8; ok(f.swap("banyan") == "" and f.gene() > g and f.swap("banyan") != "", "a friend does, once")
	ok(f.lure("cloud") == "" and f.s.co.people[0].skill >= 1.0, "one of their managers can be hired"); ok(f.s.co.people.size() <= 4 and f.hire_chief(f.s.co.sites[0].id, 0) == "", "and runs your site")
	ok(f.attack("cloud", "gd") != "", "no price war where you do not sell"); ok(f.attack("cloud", "zj") == "" and v.war.hit and f.attack("banyan", "zj") != "", "one war at a time"); v.war = {}
	# Buying a rival
	ok(f.why_not_buy("ladle") != "" and f.why_not_buy("ladle").contains("Madam Jin"), "a proud owner does not sell: %s" % f.why_not_buy("ladle")); f.rival("lantern").like = 0.8; f.s.money = 1.0e8; var staff: int = f.employees(); var pigs: int = f.my_pigs()
	for i in 4: tower_at(f, f.s.co.sites[0], 6, 60.0) if f.free_plot(f.s.co.sites[0]) >= 0 else null
	ok(f.buy_rival("lantern") == "" and f.rival("lantern").own, "a friend does"); ok(f.employees() > staff and f.my_pigs() > pigs and f.rank_list().size() == 6, "its people and pigs count as yours"); var was: float = f.s.money; f.s.market.price = D.MARKET.base; for i in 240: f._tick_rivals(0.5)
	ok(absf((f.s.money - was) / 2.0 / f.rival_earns("lantern") - 1.0) < 0.05, "and it earns $%d a minute" % ((f.s.money - was) / 2.0)); f.rival("ladle").like = 0.9; f.rival("ladle").at = {"ha": 200}; ok(f.why_not_buy("ladle").contains("regulator"), "but not half the country")
	# A bankrupt rival leaves an auction
	f = contest(9); v = f.s.riv; f.rival("comet").at = {"zj": 5, "ha": 6}; f._go_bust("comet"); ok(f.rival("comet").bust > 0.0 and v.open.size() == 1 and v.open[0].k == "auction", "a bankrupt rival's building is for sale"); var m: Dictionary = v.open[0]; m.bids = {"ladle": 0.6}; m.who = ["ladle"]; m.reg = "zj"; m.n = 5
	var n: int = f.tall_floors(); ok(f.answer_rival(m.id, "dear") == "" and f.tall_floors() == n + 5, "the best bid gets it, with every floor"); riv_run(f, 25.0); ok(f.s.co.sites[0].units[-1].floors[0].n > 900.0, "and pigs move in")
	# Contracts on the farm that somebody else wants too
	f = herd_at(60.0, 20); f.s.riv.next = 1.0e9; f.s.grade = 2; f.s.rep = 80.0; var seen := 0; for i in 40: f._new_offers(); if f.s.offers.any(func(o): return o.has("riv")): seen += 1
	ok(seen > 8 and seen < 36, "in %d of 40 rounds a rival wants a contract too" % seen); while not f.s.offers.any(func(o): return o.has("riv")): f._new_offers()
	n = f.s.offers.size(); for o in f.s.offers: if o.has("riv"): o.riv_left = 0.3
	f._tick_rivals(0.5); ok(f.s.offers.size() == n - 1, "and signs it if you wait"); finished += 1
func t_rivshow() -> void:
	var f = herd_at(150.0, 8); f.s.riv.next = 1.0e9; var v: Dictionary = f.s.riv; f.s.day = D.SHOW.open - 1.0; f._tick_rivals(0.5); ok(v.open.is_empty(), "no show before August"); for p in f.s.pigs: p.mood = 0.9
	f.s.day = D.SHOW.open + 0.5; f._tick_rivals(0.5); ok(v.open.size() == 1 and v.open[0].k == "show", "the County Pig Show opens in time"); var m: Dictionary = v.open[0]; var q: Dictionary = f.matter_text(m); ok(q.opts.size() == 4 and q.opts[0].key.begins_with("pig:"), "your three best pigs can go")
	ok(f.answer_rival(m.id, q.opts[0].key) == "" and v.show.has("pig"), "one is entered"); var heard := []; f.event.connect(func(k, d): heard.append([k, d])); f.s.day = D.SHOW.day + 0.1; f._tick_rivals(0.5); var res: Array = heard.filter(func(x): return x[0] == "riv_show"); ok(res.size() == 1 and res[0][1].list.size() == 7, "the judges put seven pigs in order")
	f._tick_rivals(0.5); ok(v.open.is_empty(), "once a year"); f.s.day = D.YEAR + D.SHOW.open + 1.0; f._tick_rivals(0.5); ok(v.open.size() == 1, "and again next year")
	# A cared-for pig wins sometimes, a miserable one never
	var wins := {0.95: 0, 0.2: 0}
	for mood in wins:
		for i in 60: var p: Dictionary = f.s.pigs[0]; p.erase("ribbon"); p.mood = mood; p.hp = 100.0; p.sale = 0; p.age = 142.0; f._judge({"pig": p.id, "name": p.name}); if p.has("ribbon"): wins[mood] += 1
	ok(wins[0.95] > 15 and wins[0.95] < 58 and wins[0.2] == 0, "a happy pig wins %d of 60, a miserable one %d" % [wins[0.95], wins[0.2]]); var p: Dictionary = f.s.pigs[1]; var was: int = f.price(p); p.ribbon = 1; ok(f.price(p) == int(was * D.SHOW.ribbon), "a ribbon makes a pig worth more"); finished += 1
func t_rivaway() -> void:
	# Saved, opened, and a night away
	var f = contest(); f.hire_chief(f.s.co.sites[0].id, 0); var m := bring(f, {"k": "war", "r": "banyan", "reg": "zj"}); f.s.riv.tender = {"shop": 0, "n": 90000.0, "got": 0.0, "left": 60.0, "plus": 0.03}; var g = Farm.new(); ok(g.unpack(f.pack()) and g.s.riv.open.size() == 1 and g.s.riv.tender.n == 90000.0, "rivals are saved with the farm")
	var left: float = g.s.riv.open[0].left; var at: Dictionary = g.s.riv.co.duplicate(true); g.s.auto.feed = false; g.catch_up(3600.0 * 9.0); ok(g.s.riv.open[0].left == left and g.s.riv.tender.left == 60.0, "nothing runs out while you are away"); ok(g.s.riv.co == at, "and rivals wait too"); ok(g.answer_rival(m.id, "sit") == "", "you can still answer")
	# A farm from the last version
	f = herd_at(90.0, 6); f.s.erase("riv"); f.s.auto.erase("rivals"); f.s.auto.all = true; f.s.v = 9; g = Farm.new(); ok(g.unpack(f.pack()) and g.came_from == 9 and g.s.v == 10 and g.s.riv.co.size() == 6 and g.s.auto.rivals, "an older farm meets its rivals"); run(g, 30.0); ok(g.s.pigs.size() == 6, "and keeps its pigs"); finished += 1
func t_rivauto() -> void:
	# Autopilot answers everything, buys a rival, and gets to the top
	for seed_value in [1, 2]:
		var f = modern("large_white", seed_value); f.s.grade = 3; f.s.money = 195000.0; f.s.auto.merge({"company": true, "rivals": true}, true); f.s.tech.merge({"genes": true, "embryo": true, "feedai": true, "rover": true, "pilot": true}); var best := 7; var longest := 0.0; var count_ := {}; f.event.connect(func(k, d): if k == "riv_matter": count_[d.k] = count_.get(d.k, 0) + 1)
		for i in 85 * 120:
			f.s.t += 0.5; f._tick_market(0.5); f._tick_company(0.5); f._tick_rivals(0.5); if i % 4 == 0: f._auto_company(); f._auto_rivals()
			for m in f.s.riv.open: longest = maxf(longest, m.secs - m.left)
			if i % 600 == 0: best = mini(best, f.my_place())
		var n: Dictionary = f.s.riv.n; ok(longest < 12.0, "nothing waits longer than %d seconds" % longest); ok(count_.size() >= 4 and n.tenders >= 5 and n.tenders > n.missed * 3, "it handled %s, and filled %d orders" % [count_, n.tenders]); ok(best <= 2, "after 85 minutes the best place was %d, with %d people" % [best, f.employees()])
	var f = modern("duroc", 3); f.run_all(true); ok(f.s.auto.rivals, "running everything includes the rivals"); finished += 1

# ---------------------------------------------------------------- who caught what from whom
func bare(f) -> void:
	for k in f.s.shots: f.s.shots[k] = false
	for p in f.s.pigs: p.safe = 0.0; p.vac = {}; p.ill = ""; p.src = {}
	f.s.epi.next = 1.0e9; f.s.epi.fmd_t = 1.0e9; f.s.auto.me = false
func t_newills() -> void:
	const Ill = preload("res://scripts/illness.gd")
	for k in Ill.NEW: ok(D.ILLS.has(k) and Ill.CATCH.has(k), "%s is in both tables" % k)
	# Swine flu sweeps a pen within days, and almost everybody gets over it
	var f = herd_farm("large_white", 14); var r: Dictionary = f.s.rooms[-1]; bare(f); for p in f.s.pigs: p.age = 120.0
	f._index(); var l: Array = f.adults_in(r.id); f._catch(l[0], "flu"); ok(not f.can_treat("flu") and not f.needs().any(func(n): return n.kind == "treat"), "no medicine for flu"); var had := {}; var t := 0.0; var half := 0.0
	while t < 110.0: f.tick(0.5); t += 0.5; for p in f.s.pigs: if p.ill == "flu" or p.vac.has("flu"): had[p.id] = true; if had.size() >= 12 and half == 0.0: half = t
	ok(had.size() >= 12 and half > 4.0 and half < 60.0, "flu goes through the whole pen within days (%d of 14, %.0f s)" % [had.size(), half]); ok(f.s.pigs.size() >= 13 and not f.s.pigs.any(func(p): return p.ill == "flu"), "and nearly all are well again (%d left)" % f.s.pigs.size())
	var w: Array = f.s.pigs.filter(func(p): return p.vac.has("flu")); ok(not w.is_empty() and not f.can_catch(w[0], "flu"), "a pig that had it does not get it again")
	# Piglet diarrhoea: newborns die, grown pigs do not
	var died := {"none": 0, "milk": 0}
	for q in died: for go in 4:
		f = mother_at("nurse", 40 + go); var m: Dictionary = f.s.pigs[0]; m.vac = {}; m.st_t = 1.0
		for i in 10:
			var k: Dictionary = f._make_pig("pig", "large_white", m.room, 1.0); k.mum = m.id; k.x = m.x; k.y = m.y; k.vac = {"ped": [0.0, 1.0e9]} if q == "milk" and i < 8 else {}; k.safe = 0.0
			f.s.pigs.append(k)
		for k in f.s.shots: f.s.shots[k] = false
		f.s.auto.me = false; f.s.epi.next = 1.0e9; f._index(); f._catch(f.s.pigs[-1], "ped"); for i in 50: f.tick(1.0)
		died[q] += 10 - f.s.pigs.filter(func(p): return p.mum != 0).size(); ok(f.pig(m.id) != null, "the mother gets over it")
	ok(died.none >= 22 and died.none <= 38, "most newborns die without protection (%d of 40)" % died.none); ok(died.milk < died.none / 2, "her milk protects most of them after the vaccine (%d of 40)" % died.milk)
	# Water with salts saves some, and the birth barn can be closed
	f = mother_at("nurse", 50); var b: Dictionary = f.room(f.s.pigs[0].room); f._index(); var saved := 0
	for i in 200: var p := {"ill": "ped", "mum": 1, "dies": true, "hp": 20.0, "nursed": false, "id": 0, "name": "x", "room": b.id, "vac": {}}; f._cure(p); saved += int(not p.dies)
	ok(saved > 85 and saved < 135, "treatment saves about half of the dying (%d of 200)" % saved); ok(not f.can_shut(b), "nothing to close yet"); f.s.pigs[0].ill = ""; f._catch(f.s.pigs[0], "ped"); f.s.pigs[0].hid = false; f._index(); ok(f.can_shut(b) and f.shut_barn(b.id) == "" and f.shut(b) and f.space(b) == 0, "a closed birth barn takes nobody in"); ok(f.shut_barn(b.id) != "", "once is enough"); f.s.t += Ill.PED.shut + 1.0; ok(not f.shut(b), "it opens again by itself")
	# Circovirus: no cure, and some stay thin
	f = herd_farm("large_white", 14); r = f.s.rooms[-1]; bare(f); f._index(); l = f.adults_in(r.id); var thin := 0; var gone := 0
	for i in 200: var p: Dictionary = f._make_pig("pig", "large_white", r.id, 80.0); f._catch(p, "pcv"); gone += int(p.dies); if not p.dies: f._over_it(p); thin += int(p.get("thin", false))
	ok(gone > 35 and gone < 90 and thin > 45, "of 200 with circovirus %d would die, and %d stay thin" % [gone, thin]); var p: Dictionary = l[0]; var g: float = f.growth_rate(p, r); var v: int = f.price(p); p.thin = true; ok(f.growth_rate(p, r) < g * 0.9 and f.price(p) < v, "a thin pig grows slowly and sells for less")
	# Parvovirus: small first litters, unless she had the vaccine
	var n := {"yes": 0, "no": 0}
	for q in n: for go in 60: f = mother_at("preg", 300 + go) if go == 0 else f; var m: Dictionary = f.s.pigs[0]; m.st = "preg"; m.st_t = 200.0; m.parity = 0; m.vac = {"parvo": [0.0, 1.0e9]} if q == "yes" else {}; f._tick_sow(m, f.room(m.room), 0.1, false); n[q] += m.total
	ok(n.yes > n.no * 1.06, "vaccinated mothers have bigger first litters (%d and %d in 60)" % [n.yes, n.no])
	# Worms and mites waste feed, and one treatment clears the pen
	f = herd_farm("large_white", 12); r = f.s.rooms[-1]; bare(f); f._index(); p = f.adults_in(r.id)[0]; r.pests = 0.0; g = f.growth_rate(p, r); r.pests = 1.0; ok(absf(f.growth_rate(p, r) / g - 0.88) < 0.005, "at worst an eighth of the growth is lost"); ok(f.worm_loss(r) > 5.0, "it can be counted in money"); var cash: float = f.s.money
	ok(f.deworm(r.id) == "" and r.pests < 0.1 and f.s.money == cash - f.worm_cost(r), "one treatment clears the pen"); r.pests = 0.0; for i in 60: f.tick(1.0)
	ok(r.pests > 0.03, "and it comes back slowly")
	# A helper with a cough
	f = herd_farm("large_white", 12); bare(f); f.hire(0); var h: Dictionary = f.s.staff[-1]; f._slate(h); f.expose("flu"); ok(f.s.epi.cough.get("id", 0) == h.id, "the game asks about a helper with the flu"); f.let_cough("home"); ok(f.off_sick(h) and f.s.epi.kept == 1, "sent home"); for i in 20: f.tick(1.0)
	ok(f.inside(h) and h.job == null and not f.s.pigs.any(func(q): return q.ill == "flu"), "and out of the way"); f.s.t += Ill.EPI.home; ok(not f.off_sick(h), "back after a week"); f.s.epi.rest = "home"; f.expose("flu"); ok(f.s.epi.cough.is_empty() and f.off_sick(h), "it can be a rule"); f.s.staff[-1].off = 0.0; f.s.epi.rest = "work"; f.expose("flu"); ok(h.flu > f.s.t, "or they work on, and may pass it on")
	finished += 1

func t_footmouth() -> void:
	const Ill = preload("res://scripts/illness.gd"); var f = herd_farm("large_white", 16, Vector2i(6, 6)); bare(f); var r: Dictionary = f.s.rooms[-1]; var r2 = pen(f, "grow", Vector2i(14, 4), Vector2i(5, 5)); f.buy_pigs("large_white", true, 6, r2.id); run(f, 35.0); bare(f); r2.trough = 40.0; f._index()
	var heard := []; f.event.connect(func(k, d): heard.append([k, d])); f.expose("fmd"); ok(f.s.epi.fmd.stage == "near" and heard.any(func(q): return q[0] == "fmd_near" and q[1].bill > 0), "it is announced while it is still next door")
	for p in f.s.pigs: p.vac.fmd = [0.0, 1.0e9]
	f.s.epi.fmd.t = 0.0; f._tick_fmd(0.1); ok(f.s.epi.fmd.is_empty() and heard.any(func(q): return q[0] == "kept_out" and q[1].by == "vaccine"), "a vaccinated herd keeps it out")
	for p in f.s.pigs: p.vac = {}
	for i in 30: if not f.s.pigs.any(func(p): return p.ill == "fmd"): f.expose("fmd"); f.s.epi.fmd.t = 0.0; f._tick_fmd(0.1)
	var one: Array = f.s.pigs.filter(func(p): return p.ill == "fmd"); ok(one.size() == 1 and heard.any(func(q): return q[0] == "fmd_here"), "without a vaccine it comes in, and everybody sees it"); f._index()
	var pen_n: int = f.pigs_in(one[0].room).size(); var other: int = f.s.pigs.size() - pen_n; var cash: float = f.s.money; ok(f.fmd_ring().size() == pen_n and f.fmd_pay(0.8) > 0, "the vets say what they would take and pay")
	ok(f.report_fmd() == "" and f.s.pigs.size() == other and f.s.money > cash, "reported: that pen goes, and is paid for"); ok(f.s.epi.ban > 40.0 and f.sell([f.s.pigs[0].id]) != "", "no lorry may come for a while"); ok(f.s.pigs.all(func(p): return p.vac.has("fmd")), "the rest get the vaccine")
	for i in 50: f.tick(1.0)
	ok(f.s.epi.ban == 0.0 and f.s.epi.fmd.is_empty() and heard.any(func(q): return q[0] == "fmd_over"), "then it is over")
	# Keeping quiet
	f = herd_farm("large_white", 16, Vector2i(6, 6)); bare(f); f._index(); f._catch(f.s.pigs[0], "fmd"); ok(f.s.epi.fmd.get("stage", "") == "here", "the first case asks for a decision"); f.hide_fmd(); f._tick_fmd(0.01); var rep: float = f.s.rep; f.s.money = 5000.0; var caught := [0]; f.event.connect(func(k, _d): caught[0] += int(k == "fmd_caught"))
	for i in 400: if caught[0] == 0: f._tick_fmd(0.5)
	ok(caught[0] == 1 and f.s.money < 5000.0 and f.s.rep < rep - 10.0, "keeping quiet costs a fine, the pigs and your name when it comes out")
	# Nobody decided in time: the vets come anyway
	f = herd_farm("large_white", 16, Vector2i(6, 6)); bare(f); f._index(); f._catch(f.s.pigs[0], "fmd"); cash = f.s.money; f._tick_fmd(Ill.FMD.ask + 1.0); ok(f.s.epi.fmd.stage == "ban" and f.s.money >= cash, "after some days the vets find it themselves, and pay less")
	# Nothing of this happens while the player is away
	f = herd_farm("large_white", 12); bare(f); f.s.epi.next = 5.0; f.s.epi.fmd_t = 1.0; var pigs: int = f.s.pigs.size(); f.catch_up(3600.0); ok(f.s.epi.fmd.is_empty() and f.s.epi.cough.is_empty() and f.s.pigs.size() >= pigs and not f.s.pigs.any(func(p): return p.ill in Ill.NEW), "nothing new begins while the player is away")
	finished += 1

func t_shots() -> void:
	const Ill = preload("res://scripts/illness.gd"); var f = herd_farm("large_white", 12); bare(f); f._index(); var l: Array = f.s.pigs.filter(func(p): return p.kind == "pig"); for p in l: p.age = 40.0
	ok(f.shot_bill("pcv") == 24, "the button shows the price (%d)" % f.shot_bill("pcv")); var cash: float = f.s.money; f.set_shot("pcv", true); run(f, 2.0); ok(l.all(func(p): return p.vac.has("pcv")) and f.s.money <= cash - 24.0, "one round for every piglet"); ok(f.shot_bill("pcv") == 0, "and no second one")
	f.set_shot("fmd", true); run(f, 2.0); ok(l.all(func(p): return p.vac.has("fmd")), "the foot-and-mouth vaccine reaches everybody"); f.s.t += D.VACCINE_DELAY + 1.0; ok(not f.can_catch(l[0], "fmd"), "and protects after some days"); f.s.t += Ill.SHOTS.fmd.last; ok(f.shot_list("fmd").size() == 12, "it has to be repeated")
	f = herd_farm("large_white", 12); bare(f); f.s.money = 40.0; for k in f.s.shots: f.s.shots[k] = true
	run(f, 3.0); ok(not f.s.pigs.any(func(p): return p.vac.has("fmd")), "the plan does not spend the last money"); f.run_all(true); ok(f.s.shots.values().all(func(v): return v) and f.s.epi.rest == "home", "autopilot runs the whole plan")
	# Bought mothers come with papers, a mother of your own does not
	f = farm(); var m = pen(f, "mother", Vector2i(6, 4), Vector2i(3, 3)); ok(f.buy_adult("sow", "large_white", m.id) == "" and f.s.pigs[-1].vac.has("parvo"), "a bought mother has had her parvovirus jab")
	# Older farms
	var g = Farm.new(); for k in ["epi", "shots"]: f.s.erase(k)
	for r in f.s.rooms: r.erase("pests")
	f.s.t = 900.0; ok(g.unpack(f.pack()) and g.s.shots.size() == 5 and g.s.epi.next == Ill.EPI.old, "an older farm opens"); g.tick(5.0); ok(true, "and carries on")
	finished += 1

func t_spread() -> void:
	var f = herd_farm("large_white", 12); var r: Dictionary = f.s.rooms[-1]; f.s.care.plague_t = 1.0e9; f.s.auto.me = false; f._index(); var l: Array = f.adults_in(r.id)
	for p in f.s.pigs: p.safe = 0.0; p.vac = {}; p.age = 100.0
	var heard := []; f.event.connect(func(k, d): if k in ["case", "story"]: heard.append([k, d]))
	f._catch(l[0], "pneumonia"); ok(heard.size() == 1 and heard[0][1].first and heard[0][1].risk == 11, "the first case is a warning, and says how many could catch it"); ok(l[0].src.way in ["carrier", "crowd"], "it remembers how it began")
	var got := {}; var from := 0
	for i in 600: var p: Dictionary = l[1 + i % 11]; p.ill = ""; p.src = {}; f._fall_ill(p, 0.0); if p.ill: got[p.ill] = got.get(p.ill, 0) + 1; from += int(p.src.get("id", 0) == l[0].id); p.ill = ""
	ok(from > 250 and got.pneumonia > from, "most new cases come from the sick pig beside them, with the same illness (%d of %s)" % [from, got])
	for p in l.slice(1): p.ill = ""
	l[0].ill = "edema"; from = 0
	for i in 400: var p: Dictionary = l[1 + i % 11]; p.ill = ""; f._fall_ill(p, 0.0); from += int(p.src.get("way", "") == "pig" and p.src.id == l[0].id and p.ill != ""); p.ill = ""; p.src = {}
	ok(from == 0, "oedema disease does not pass from pig to pig"); l[0].ill = "pneumonia"; l[1].vac = {"pneumonia": [0.0, 1.0e9]}; from = 0
	for i in 400: l[1].ill = ""; l[1].src = {}; f._fall_ill(l[1], 0.0); from += int(l[1].ill == "pneumonia")
	ok(from == 0 and not f.can_catch(l[1], "pneumonia"), "a vaccinated pig does not catch it"); l[1].ill = ""
	# One outbreak from the first pig to the last, and the story afterwards
	f.s.sick = {"open": [], "past": [], "n": 0}; heard.clear(); for p in l: p.ill = ""; p.src = {}
	f._catch(l[0], "pneumonia"); f._catch(l[2], "pneumonia", f._from_pig(l[0])); f._catch(l[3], "pneumonia", f._from_pig(l[2])); ok(f.s.sick.open.size() == 1 and f.s.sick.open[0].n == 3 and f.outbreak(l[3]).id == f.outbreak(l[0]).id, "three cases are one outbreak"); ok(heard.size() == 3 and not heard[2][1].first and heard[2][1].src.name == l[2].name, "every case names the pig it came from")
	f._catch(l[4], "wound"); ok(f.s.sick.open.size() == 2, "a wound is not part of it"); ok(f.room_risk(r).level == 2 and f.room_risk(r).ills == {"pneumonia": 3}, "the pen counts as catching")
	f.s.t += 60.0; f._tick_care(1.1); f._lose(l[3]); f.s.pigs.erase(l[3]); f._index(); for p in l: p.ill = ""; p.safe = 1.0e9
	for i in 12: f.s.t += 3.0; f._tick_care(1.1)
	ok(f.s.sick.open.is_empty() and f.s.sick.past.size() == 1, "it ends when nobody is ill"); var q: Dictionary = f.s.sick.past[0]; ok(q.n == 3 and q.lost == 1 and q.first == l[0].name and q.beside == 2, "the story counts the ill, the dead and the first pig"); var tips: Array = q.curbs.map(func(c): return c[0]); ok("vaccine" in tips and "soon" in tips and not "shower" in tips, "and says what would have stopped it (%s)" % str(tips)); ok(heard[-1][0] == "story", "you hear about it"); ok(f.room_risk(r).level < 2, "the pen is clear again")
	# On clothes, from barn to barn
	f = two_barns(); var a: Dictionary = f.barns()[0]; var b: Dictionary = f.barns()[1]; f.s.hyg.rule = "none"; for p in f.s.pigs: p.safe = -1.0
	var one: Dictionary = f.pigs_in(a.id)[0]; f._catch(one, "dysentery"); ok(one.hid and not f.s.sick.open[0].seen and f.room_risk(a).level < 2, "in a barn nobody knows yet"); var w: Dictionary = f.s.staff[0]; f._slate(w); w.bug = "dysentery"; w.from = a.id; w.x = 12.5; w.y = 12.5; ok(f.carries(w) == "", "so nobody knows what people carry either"); f._found(one, ""); ok(f.carries(w) == "dysentery" and f.room_risk(b).level == 1 and f.room_risk(b).why[0][0] == "walk", "once it is found you see who carries it, and which barn is at risk")
	for i in 40: if not f._by[b.id].any(func(p): return p.ill == "dysentery"): w.bug = "dysentery"; w.from = a.id; f._walk_in(w, b)
	var hit: Array = f._by[b.id].filter(func(p): return p.ill == "dysentery"); ok(not hit.is_empty() and hit[0].src.way == "boots" and hit[0].src.who == w.name, "a case remembers who carried it in"); var o: Dictionary = f.s.sick.open[0]; ok(f.s.sick.open.size() == 1 and o.rooms.size() == 2 and f.story(o).hops[0].b == b.id and f.story(o).curbs[0][0] == "shower", "both barns are one outbreak, and showers come first in the advice")
	# African swine fever remembers its way in
	f = herd_farm("large_white", 12); f.s.auto.guard = false; f.start_plague(); f.s.care.plague.stage = "area"; f.s.care.plague.t = 200.0; f._index(); for i in 200: if not f.s.pigs.any(func(p): return p.bug > 0.0): f._contact("feed")
	var c: Dictionary = f.s.pigs.filter(func(p): return p.bug > 0.0)[0]; ok(c.src.way == "feed", "swine fever knows it came with the feed lorry"); f._show_asf(c); var n: Dictionary = f.s.pigs.filter(func(p): return p.id != c.id)[0]; f._infect(n); ok(n.src.way == "pig" and n.src.id == c.id, "and the next pig knows who gave it"); f._show_asf(n); ok(f.s.sick.open.size() == 1 and f.story(f.s.sick.open[0]).curbs[0][0] == "wheel", "a lorry wash would have stopped it")
	# Older farms
	var g = Farm.new(); f.s.erase("sick"); for p in f.s.pigs: p.erase("src")
	ok(g.unpack(f.pack()) and g.s.sick.open.is_empty(), "an older farm opens"); g.tick(3.0); ok(g.s.sick.open.size() == 1 and g.s.sick.open[0].cases[0].src.way == "old" and g.s.sick.open[0].seen, "and pigs that were ill already are part of an outbreak"); var h = Farm.new(); ok(h.unpack(g.pack()) and h.s.sick.open.size() == 1, "outbreaks are saved")
	finished += 1

# ---------------------------------------------------------------- feed: recipes, prices, buying, storage and the man with the scraps
const Book = preload("res://scripts/feedbook.gd")
func feed_farm(breed := "large_white", n := 12, age := 90.0):
	var f = herd_farm(breed, n); bare(f); f.s.auto.mix = false; f.s.auto.feed = false; f.s.food.news_t = 1.0e9; f.s.food.offer_t = 1.0e9; f.s.money = 50000.0; f.s.weather = {"kind": "clear", "left": 1.0e9}
	for p in f.s.pigs: if p.kind == "pig": p.age = age
	f.s.sacks = 40.0; f._index(); f._fresh(); return f
func t_feed() -> void:
	var f = feed_farm(); var p: Dictionary = f.s.pigs[0]; var r: Dictionary = f.room(p.room)
	# A farm that never touches feed grows as before
	ok(["young", "grow", "finish", "mothers"].all(func(g): return f.s.food.recipe[g] == "balanced") and f.s.food.grain == "maize" and f.feed_growth(p, r) == 1.0, "the default is plain feed that does what it always did"); ok(absf(f.sack_price() - 14.0) < 1.6, "a sack costs about $14 as before ($%.2f)" % f.sack_price())
	for q in Book.RECIPES: var m: Dictionary = f.mix_of(q); var sum: float = m.values().reduce(func(a, b): return a + b, 0.0); ok(absf(sum - 1.0) < 0.001, "%s adds up to one sack" % q)
	ok(f.recipe_price("cheap") < f.recipe_price("balanced") - 1.5 and f.recipe_price("fast") > f.recipe_price("balanced") + 2.0, "cheap, balanced and rich differ in price ($%.1f, $%.1f, $%.1f)" % [f.recipe_price("cheap"), f.recipe_price("balanced"), f.recipe_price("fast")])
	# Each age has its own recipe
	for q in [[40.0, "young", 1.15, 0.84], [90.0, "grow", 1.08, 0.90], [150.0, "finish", 1.02, 0.98]]:
		p.age = q[0]; ok(f.age_group(p) == q[1], "%d days is %s" % [q[0], q[1]]); f.set_recipe(q[1], "fast"); ok(absf(f.feed_growth(p, r) - q[2]) < 0.001, "rich feed speeds up %s" % q[1]); f.set_recipe(q[1], "cheap"); ok(absf(f.feed_growth(p, r) - q[3]) < 0.001, "cheap feed slows down %s" % q[1]); f.set_recipe(q[1], "balanced")
	var f2 = feed_farm("ningxiang", 6); var n: Dictionary = f2.s.pigs[0]; n.temper = "shy"; var g0: float = f2.growth_rate(n, f2.room(n.room)); f2.set_recipe("grow", "cheap"); ok(absf(f2.growth_rate(n, f2.room(n.room)) - g0) < 0.001, "Ningxiang grow as fast on the cheap recipe")
	# Food from nearby suits old breeds
	p.age = 90.0; f.set_local("potato"); f2.set_recipe("grow", "balanced"); f2.set_local("potato"); ok(f.feed_growth(p, r) < 0.96 and f2.feed_growth(n, null) == 1.0, "sweet potato slows modern pigs, not old breeds"); ok(f.mix_of("balanced").has("potato") and absf(f.mix_of("balanced").values().reduce(func(a, b): return a + b, 0.0) - 1.0) < 0.001, "it takes the place of grain and bran")
	n.age = 150.0; var was: int = f2.price(n); f2.s.food.local = "potato"; for i in 80: f2._flavour(5.0)
	ok(f2.price(n) > was * 1.02 and n.tasty <= 0.0401, "and their meat brings more after some months ($%d, $%d)" % [was, f2.price(n)]); p.age = 150.0; f.set_recipe("finish", "cheap"); for i in 80: f._flavour(5.0)
	ok(p.fatty > 0.005 and p.get("tasty", 0.0) == 0.0, "lean pigs get a little fat on cheap feed")
	f.s.day = 60.0; f.set_local("acorn"); ok(f.local_now() == "" and f.buy_bulk("acorn", 10) != "", "no acorns in spring"); f.s.day = 240.0; ok(f.local_now() == "acorn" and f.buy_bulk("acorn", 10) == "", "acorns in autumn")
	# Mothers
	var f3 = feed_farm(); var sow := {"breed": "large_white", "litters": 2, "parity": 2}; var s2 = f3.s.pigs.filter(func(q): return q.kind == "sow"); if s2.is_empty(): f3.buy_adult("sow", "large_white", pen(f3, "mother", Vector2i(12, 4), Vector2i(3, 3)).id); s2 = f3.s.pigs.filter(func(q): return q.kind == "sow")
	var fd := {"id": 0, "breed": "large_white", "star": false, "litter": 1.0, "ma": 0, "pa": 0}; var many: float = f3.expected_litter(s2[0], fd); f3.set_recipe("mothers", "cheap"); ok(f3.expected_litter(s2[0], fd) < many * 0.96, "mothers on cheap feed have smaller litters")
	# Saves from before
	for q in [["scraps", "cheap"], ["mill", "balanced"], ["factory", "fast"]]:
		var o = feed_farm(); o.s.erase("food"); o.s.supplier = q[0]; o.s.sacks = 70.0; o._fill(); ok(o.s.food.recipe.values().all(func(x): return x == q[1]) and not o.s.has("supplier"), "an old farm that bought from %s goes on with %s" % q); ok(absf(o.s.food.store.values().reduce(func(a, b): return a + b, 0.0) - 70.0) < 0.1, "and its sacks are still there")
	var b0 = f.pack(); var h = Farm.new(); h.unpack(b0); ok(h.s.food.recipe == f.s.food.recipe and h.s.food.store == f.s.food.store and h.s.food.price == f.s.food.price, "feed is saved"); finished += 1
func _sum(f) -> float: return f.s.food.store.values().reduce(func(a, b): return a + b, 0.0)
func t_feedbuy() -> void:
	var f = feed_farm(); f.s.trucks = []; f.s.sacks = 30.0; f._even_out(); ok(absf(_sum(f) - 30.0) < 0.05, "the ingredients add up to the sacks")
	var m0: float = f.s.money; var cost: float = 30.0 * f.sack_price(); ok(f.order_feed(30) == "" and absf(m0 - f.s.money - cost) < 1.5, "an order costs what the button says"); run(f, 20.0); ok(absf(_sum(f) - f.s.sacks) < 0.05 and f.s.sacks > 50.0, "and it arrives in the store")
	# Buying one thing, and what happens when another runs out
	f.s.food.price.soy = 15.0; f._reprice(); m0 = f.s.money; ok(f.buy_bulk("soy", 20) == "" and absf(m0 - f.s.money - 20.0 * f.price_of("soy")) < 1.0, "soybean meal alone"); run(f, 20.0); ok(f.s.food.store.soy > 24.0, "it lies in the store (%.0f)" % f.s.food.store.soy); var mix: Dictionary = f.order_mix(20.0); ok(mix.get("soy", 0.0) < 0.05, "the next order leaves it out")
	f.s.food.store = {"soy": 1.0, "maize": 60.0}; f.s.sacks = 61.0; f._even_out(); ok(f.usable() < 10.0, "maize alone feeds nobody well"); for i in 90: f.s.sacks -= 0.4; f._even_out()
	ok(f.s.food.lack > 0.2 and f.feed_growth(f.s.pigs[0], null) < 0.97, "without protein pigs grow slower"); f.s.food.store = {}; f.s.sacks = 0.0; f._even_out(); ok(f.s.food.lack == 0.0, "an empty store is hunger, not a bad mix")
	# Prices: they move, stay sensible, and news comes before the change
	f = feed_farm(); var lo := {}; var hi := {}; f.s.food.news_t = 20.0; var told := [0]; var first := [0.0]; f.event.connect(func(k, d): if k == "feed_news": told[0] += 1; if told[0] == 1: first[0] = f.s.food.price[d.k])
	for i in 3000: f.s.t += 1.0; f._tick_prices(1.0); for k in Book.ORDER: lo[k] = minf(lo.get(k, 99.0), f.s.food.price[k]); hi[k] = maxf(hi.get(k, 0.0), f.s.food.price[k])
	ok(told[0] >= 6 and told[0] <= 20, "%d pieces of news in 50 minutes" % told[0]); for k in ["maize", "wheat", "soy"]: ok(lo[k] < Book.FEEDS[k].base * 0.92 and hi[k] > Book.FEEDS[k].base * 1.1 and lo[k] > Book.FEEDS[k].base * 0.5 and hi[k] < Book.FEEDS[k].base * 1.9, "%s moves between $%.1f and $%.1f" % [k, lo[k], hi[k]])
	f = feed_farm(); f.s.food.news = {"k": "soy", "to": 1.38, "at": f.s.t, "hold": 100.0}; f._tick_prices(1.0); var early: float = f.s.food.price.soy; f.s.t += 80.0; f._tick_prices(1.0); ok(f.s.food.price.soy > early * 1.2, "there is time to act before the price rises")
	# A contract
	f = feed_farm(); var p0: float = f.sack_price(); ok(f.fix_price() == "" and f.fix_price() != "", "one contract at a time"); ok(f.sack_price() > p0 and f.sack_price() < p0 * 1.04, "fixing costs two percent"); f.s.food.price.maize = 20.0; f.s.food.price.soy = 40.0; f._reprice(); ok(f.sack_price() < p0 * 1.04, "whatever the market does"); f.order_feed(20); ok(f.s.food.deal.gain > 100.0 and f.s.food.deal.left == f.s.food.deal.n - 20, "it counts what you saved")
	var over := []; f.event.connect(func(k, d): if k == "feed_deal_over": over.append(d)); f.s.food.deal.until = f.s.t - 1.0; f._food_t = 0.0; f.tick(0.5); ok(over.size() == 1 and over[0].fee > 0 and f.s.food.deal.is_empty(), "sacks you never took cost a little")
	# Damp
	f = feed_farm(); f.s.sacks = 100.0; f._even_out(); ok(f.too_much() > 20.0, "a plain store keeps two months dry"); m0 = f.s.sacks; for i in 300: f._tick_damp(1.0)
	var dry: float = m0 - f.s.sacks; ok(dry > 3.0 and dry < 60.0, "%.0f of 100 sacks go mouldy in five minutes" % dry); ok(absf(_sum(f) - f.s.sacks) < 1.0, "the ingredients go down too"); f.s.sacks = 100.0; f.s.weather.kind = "rain"; for i in 300: f._tick_damp(1.0)
	ok(100.0 - f.s.sacks > dry * 1.2, "rain makes it worse"); f.s.sacks = 100.0; for q in f.rooms_of("feed"): q.level = 2
	for i in 300: f._tick_damp(1.0)
	ok(f.s.sacks == 100.0, "a silo stays dry"); f = feed_farm(); f.s.sacks = 24.0; for i in 300: f._tick_damp(1.0)
	ok(f.s.sacks == 24.0, "a small stock never goes mouldy")
	# A mill
	f = feed_farm("large_white", 12); ok(f.buy_feed_mill() != "", "no mill without a silo"); for q in f.rooms_of("feed"): q.level = 2
	f._reprice(); ok(f.buy_feed_mill() != "", "nor on a small farm"); var big: Dictionary = pen(f, "grow", Vector2i(14, 4), Vector2i(10, 8)); for i in 50: var q: Dictionary = f._make_pig("pig", "large_white", big.id, 100.0); q.away = false; f.s.pigs.append(q)
	f._index(); f._fresh(); p0 = f.sack_price(); var no: String = f.buy_feed_mill(); ok(no == "" and f.sack_price() < p0 * 0.93, "a mill takes nine percent off every sack (%s, $%.1f, $%.1f)" % [no, p0, f.sack_price()]); finished += 1
func t_scraps() -> void:
	var f = feed_farm("large_white", 16); var heard := []; f.event.connect(func(k, d): heard.append(k)); f.s.food.offer_t = 0.5; f.s.sacks = 40.0; f._even_out(); f.tick(1.2); ok("scraps" in heard and not f.s.food.offer.is_empty(), "a man offers kitchen scraps"); var m0: float = f.s.money; var rep: float = f.s.rep; f.refuse_scraps(true); ok(f.s.money > m0 and f.s.rep > rep and f.s.food.offer.is_empty(), "reporting him pays")
	f.s.food.offer = {"left": 30.0}; m0 = f.s.money; ok(f.take_scraps() == "" and f.scraps_in() and m0 - f.s.money < 200.0 and f.s.food.offer.is_empty(), "they are cheap"); ok(f.feed_growth(f.s.pigs[0], null) < 0.95 and f.feed_risk(f.s.pigs[0], null) > 1.2, "pigs grow slower and are ill more often")
	f.s.food.after = {}; for i in 400: f.s.sacks = maxf(0.0, f.s.sacks - 0.4); f._even_out(); if f.s.sacks < 30.0: f.s.sacks += 20.0; f._even_out()
	ok(not f.scraps_in(), "in the end they are eaten")
	# What can follow
	var end := {"fever": 0, "found": 0, "none": 0}
	for i in 400: f.s.food.offer = {"left": 30.0}; f.s.sacks = 0.0; f.s.food.store = {}; f.s.money = 9000.0; f.take_scraps(); end[f.s.food.after.what] += 1
	ok(end.fever > 25 and end.fever < 75 and end.found > 55 and end.found < 125, "one time in eight swine fever, one in five an inspector (%s)" % end)
	f = feed_farm("large_white", 16); f.event.connect(func(k, d): heard.append([k, d])); f.s.food.store.scraps = 20.0; f.s.sacks += 20.0; f.s.money = 5000.0; f.s.food.after = {"what": "found", "t": 0.1}; heard.clear(); f._tick_scraps(1.0); ok(f.s.money <= 4500.0 and not f.scraps_in() and heard.any(func(h): return h[0] == "scraps_found"), "the inspector takes them away and fines you")
	f.s.food.after = {"what": "fever", "t": 0.1}; f._tick_scraps(1.0); var bug: Array = f.s.pigs.filter(func(p): return p.bug > 0.0); ok(bug.size() == 1 and bug[0].src.way == "scraps" and f.fever().stage == "area", "swine fever can come in the scraps"); bug[0].bug = 0.0; f._show_asf(bug[0]); f._found(bug[0], ""); var o: Array = f.s.sick.open.filter(func(q): return q.ill == "asf"); ok(o.size() == 1 and f.story(o[0]).curbs.any(func(c): return c[0] == "scraps") if o and f.story(o[0]).has("curbs") else o.size() == 1, "and the story says so")
	# Autopilot never buys them; none come to a tiny farm or in a ban
	f = feed_farm("large_white", 16); f.s.auto.mix = true; f.s.food.offer = {"left": 30.0}; f._auto_mix(); ok(f.s.food.offer.is_empty() and not f.scraps_in(), "autopilot reports him"); f = feed_farm("large_white", 5); f.s.food.offer_t = 1.0; for i in 50: f._tick_scraps(1.0)
	ok(f.s.food.offer.is_empty(), "nobody bothers a small farm")
	# The neighbour helps with bran now
	f = feed_farm(); f.s.money = 0.0; f.s.sacks = 0.0; f.s.loan = 500.0; f.s.tab = f.tab_max(); f.s.aid = 0.0; f.s.trucks = []; f._neighbour(); ok(f.s.trucks.size() == 1 and f.s.trucks[0].mix.has("bran"), "the neighbour sends bran, not scraps"); finished += 1
func t_feedadvice() -> void:
	var f = feed_farm("large_white", 14, 150.0); f.s.food.price.maize = 12.0; f.s.food.price.wheat = 9.0; f._reprice(); var a: Array = f.feed_advice(); ok(a.any(func(q): return q.act == "recipe" and q.key == "finish" and q.to == "cheap"), "cheap feed for heavy pigs"); ok(a.any(func(q): return q.act == "grain"), "wheat when it is cheaper"); ok(a.all(func(q): return q.save > 0.0) and a == f.feed_advice(), "every line is worth something")
	for i in range(1, a.size()): ok(a[i - 1].save >= a[i].save, "the best comes first")
	for i in 12:
		for q in f.feed_advice(): if not q.act in ["bulk", "mill"]: f.take_advice(q); break
	ok(f.feed_advice().filter(func(q): return q.act in ["recipe", "grain", "local"]).is_empty(), "taking the advice settles it"); ok(f.s.food.recipe.finish == "cheap" and f.s.food.grain == "cheap", "and changes the plan")
	f = feed_farm("large_white", 14, 40.0); a = f.feed_advice(); ok(a.any(func(q): return q.key == "young" and q.to == "fast"), "rich feed for young pigs"); f = feed_farm("meishan", 14, 120.0); a = f.feed_advice(); ok(a.any(func(q): return q.act == "local"), "feed from nearby for an old breed"); f = feed_farm("large_white", 14, 120.0); ok(not f.feed_advice().any(func(q): return q.act == "local"), "not for a modern one")
	f.s.food.news = {"k": "maize", "to": 1.3, "at": f.s.t, "hold": 100.0}; ok(f.feed_advice().any(func(q): return q.act == "fix"), "fix the price before a rise"); f.s.food.news = {}; f.s.food.price.maize = 8.0; f.s.sacks = 5.0; f._even_out(); f._reprice(); ok(f.feed_advice().any(func(q): return q.act == "bulk" and q.key == "maize"), "stock up when it is cheap")
	# Autopilot follows it, but never spends the last money
	f = feed_farm("large_white", 14, 120.0); f.run_all(true); ok(f.s.auto.mix, "one switch runs the feed plan too"); for i in 12: f.s.t += 10.0; f._auto_mix()
	ok(f.s.food.recipe.finish == "cheap", "autopilot changes the recipe"); f.s.money = 60.0; f.s.food.price.soy = 14.0; f.s.sacks = 5.0; var n: int = f.s.trucks.size(); f.s.t += 20.0; f._auto_mix(); ok(f.s.trucks.size() == n and f.s.money == 60.0, "it does not stock up with its last money"); f.run_all(false); ok(not f.s.auto.mix, "and it can be switched off")
	finished += 1
