extends SceneTree
## A simulated player. Shows how a farm develops with each breed and each style of play.
## Run: Godot --headless --path . -s tests/balance.gd -- <breed> <style> <minutes> <seed>
## lazy:  turns on "Run everything for me" and never touches the farm, except to buy technology once the plan is finished.
## Pigs are solid here, as in the real game. SOLID=0 is faster, but hides workers who get stuck. MODE=modern plays the modern farm.
## plain: builds more of the same, sells pigs as soon as they are ready, never signs a contract or buys technology.
const D = preload("res://scripts/data.gd")
const Farm = preload("res://scripts/choices.gd")
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var breed := a[0]; var lazy: bool = a[1] == "lazy"; var mins := int(a[2])
	var f = Farm.new(); f.new_farm(breed, int(a[3]), "modern" if OS.get_environment("MODE") == "modern" else "village"); f.max_step = 0.25; f.solid = OS.get_environment("SOLID") != "0"; if lazy: f.run_all(true)
	var s = f.s
	# WITHOUT="visit village" switches parts of the game off, to see what each one does to a farm.
	var off := OS.get_environment("WITHOUT"); if "visit" in off: s.care.visit_t = 1.0e9
	if "village" in off: s.care.ask_t = 1.0e9
	var goals := []; var ills := [0]; var broke := 0; var line := ""; var last := 0.0
	f.event.connect(func(k, _d):
		if k == "deal_missed" and a.size() > 4: print("missed ", _d)
		if k == "ill": ills[0] += 1
		if k == "won": goals.append("%.0f" % (f.s.t / 60.0)))
	var marks := []; var fever := []; f.event.connect(func(k, d):
		if k == "inspected": marks.append(d.mark)
		if k == "plague_over": fever.append("%dm %s-%d+%d" % [f.s.t / 60.0, "clean" if d.clean else "hit", d.lost, d.cases]))
	var moans := [0]; f.event.connect(func(k, _d): if k == "moan": moans[0] += 1)
	var idle_work := 0; var busy := 0.0; var hot := 0; var pigs_seen := 0
	if "rivals" in off: s.riv.next = 1.0e9
	for sec in mins * 60:
		if "showers" in off: f._in.clear()
		f.tick(1.0); s = f.s
		var open := 0; for n in f.needs(): if n.job and not n.early and not f.claimed.has(n.key): open += 1
		var free: int = s.staff.filter(func(w): return w.job == null and not w.rest).size()
		if open and free: idle_work += 1
		busy += 1.0 - free / float(s.staff.size())
		if sec % 5 == 0:
			for p in s.pigs: pigs_seen += 1; if absf(f.strain(p, f.room(p.room))) > 3.5: hot += 1
		if s.money < 0.0: broke += 1
		if sec % 6: continue
		if not lazy and s.money < 120.0 and s.loan <= 0.0: f.borrow()
		if not lazy and f.team_advice()[1] == "hire" and s.staff.size() < 9 and s.money > f.reserve() + 100.0 and s.applicants: f.hire(0)
		if lazy: _lazy(f, sec)
		else: _plain(f, sec, breed)
		if sec % 600 == 594: line += "  %d:%d$/%dp/%dh(+%d)" % [(sec + 6) / 60, int(s.money), s.pigs.size(), s.staff.size() - 1, int(s.stats.earned - last)]; last = s.stats.earned
	var st = f.s.stats; var rc: Dictionary = f.recent()
	print("%-11s %-5s goals at %-10s sold %3d born %3d lost %2d ill %3d rep %3d broke %d deals %d/%d tech %d idle-with-work %d%% busy %d%% uncomfortable %d%% | grades %s fever %s village %d moans %d |%s" % [breed, a[1], "/".join(goals), st.sold, st.born, st.lost, ills[0], int(s.rep), broke, s.deals_done, s.deals_lost, s.tech.size(), idle_work * 100 / (mins * 60), int(busy * 100 / (mins * 60)), hot * 100 / maxi(1, pigs_seen), "".join(marks), fever, int(s.care.village), moans[0], line])
	if a.size() > 4: print(rc, "  ", s.books.breeds)
func _lazy(f, _sec: int) -> void:
	var s = f.s; var list: Array = f.plan_steps()
	# The plan is finished: more of the best thing.
	if list.all(func(q): return q.done) and not f.saving():
		for t in D.TECH_ORDER: if s.money > D.TECH[t].cost + 3000.0 and f.research(t) == "": return
		for r in s.rooms: if not f.next_level(r).is_empty() and s.money > f.upgrade_cost(r) + 3000.0 and f.upgrade(r.id) == "": return
func _plain(f, sec: int, breed: String) -> void:
	var s = f.s; var grow: Array = f.rooms_of("grow"); var mums: Array = f.rooms_of("mother")
	if grow.size() < 7 and (grow.is_empty() or (s.money > 1200 + 500 * grow.size() and f.space(grow[-1]) < 4)): f.auto_build("grow", Vector2i(4, 4))
	if mums.size() < 6 and s.money > 1300 + 300 * mums.size() and sec > 60: f.auto_build("mother", Vector2i(3, 3))
	for r in grow: if f.adults_in(r.id).is_empty() and sec < 240 and s.money > 1500: f.buy_pigs(breed, true, 8, r.id)
	for r in mums: if f.space(r) > 0 and s.money > 900: f.buy_adult("sow", breed, r.id)
	for p in s.pigs: if p.kind == "sow" and p.st == "ready" and p.order.is_empty(): f.order_mate(p.id, {"breed": breed, "star": false})
	var out: Array = s.pigs.filter(func(p): return f.ready(p) and not p.sale)
	if out: f.sell(out.map(func(p): return p.id))
	if s.sacks < 30 and f.rooms_of("feed").size() < 2 and s.money > 1500 and grow.size() >= 3: f.auto_build("feed", Vector2i(3, 3))
func _process(_dt: float) -> bool: return true
