extends "res://scripts/farm.gd"
## More land: a meadow next to the yard, a field across the road that illness does not reach, and terraces to grow feed on. And better barns for a full yard.
## s.land holds one entry for every piece you have: {"how": "own" or "rent", "crop", "t" (seconds grown), "again"}.

var _rent := 0.0

func _fill() -> void:
	super()
	if not s.has("land"): s.land = {}
	for k in s.land: s.land[k].merge({"how": "own", "crop": "", "t": 0.0, "again": true})
	if not s.has("harvest"): s.harvest = {"n": 0, "sacks": 0, "cash": 0}
	s.auto.merge({"land": s.auto.all})

# ---------------------------------------------------------------- the land itself
func has_land(k: String) -> bool: return s.land.has(k)
func rate_here() -> float: return D.GROUND_DEAL.village if s.mode == "village" else 1.0
func land_price(k: String) -> int: return int(snappedf(D.GROUND[k].buy * rate_here(), 50.0))
func land_rent(k: String) -> int: return int(snappedf(D.GROUND[k].rent * rate_here(), 5.0))
func land_deposit(k: String) -> int: return int(land_rent(k) * D.GROUND_DEAL.deposit)
func land_back(k: String) -> int: return int(land_price(k) * D.GROUND_DEAL.back) if has_land(k) and s.land[k].how == "own" else 0
func rents() -> int: return s.land.keys().reduce(func(n, k): return n + (land_rent(k) if s.land[k].how == "rent" else 0), 0)
func areas() -> Array:
	var out: Array = super()
	for k in s.get("land", {}): if D.GROUND[k].barns: out.append(D.GROUND[k].rect); out.append_array(D.GROUND[k].walk)
	return out
func yards() -> Array:
	var out: Array = super()
	for k in s.get("land", {}): if D.GROUND[k].barns: out.append(D.GROUND[k].rect)
	return out
## The piece of land a place belongs to, or "" for the yard you started with.
static func land_at(at: Vector2) -> String:
	for k in D.GROUND_ORDER: if Rect2(D.GROUND[k].rect).has_point(at): return k
	return ""
func rooms_on(k: String) -> Array: return s.rooms.filter(func(r): return D.GROUND[k].rect.intersects(rect(r))) if D.GROUND[k].barns else []
func _off_land(q: Rect2i) -> String:
	for k in D.GROUND_ORDER:
		if D.GROUND[k].barns and D.GROUND[k].rect.encloses(q) and not has_land(k): return T("%s is not yours yet. Rent or buy it first") % D.GROUND[k].name
	return super(q)
func why_not_land(k: String, how: String) -> String:
	if has_land(k) and (how == "rent" or s.land[k].how == "own"): return T("You already have this")
	return T("Not enough money") if s.money < (land_price(k) if how == "own" else land_deposit(k)) else ""
func take_land(k: String, how: String) -> String:
	var why := why_not_land(k, how); if why: return why
	_pay(land_price(k) if how == "own" else land_deposit(k), "land"); var had := has_land(k)
	if had: s.land[k].how = how
	else: s.land[k] = {"how": how, "crop": "", "t": 0.0, "again": true}
	_new_ground(); _say("land", {"id": k, "name": D.GROUND[k].name, "how": how, "had": had}); return ""
func why_not_leave(k: String) -> String:
	if not has_land(k): return T("Already gone")
	return T("Take the barns down first") if not rooms_on(k).is_empty() else ""
func leave_land(k: String) -> String:
	var why := why_not_leave(k); if why: return why
	var n := land_back(k); s.land.erase(k); s.money += n
	for w in s.staff + s.pigs:       # whoever stands there walks back first
		if land_at(Vector2(w.x, w.y)) == k: w.path = []; var at := _keep_in(Vector2(w.x, w.y), 0.5); w.x = at.x; w.y = at.y; if w.has("goal"): w.goal = null
	_new_ground(); _say("land_left", {"id": k, "name": D.GROUND[k].name, "back": n}); return ""
func _new_ground() -> void:
	rebuild_nav(); _spot = [-1, false]
	for w in s.staff: w.path = []; w.goal = null

# ---------------------------------------------------------------- two herds
## The field across the road has its own gate, boots and clothes. 0 is the yard and the meadow, 1 the other side.
static func side_of(r) -> int: return 1 if r != null and r.y >= D.H + D.LANE else 0
func _open_to(p) -> bool:
	if not super(p): return false
	var g: Dictionary = s.care.plague; return not g.has("side") or side_of(room(p.room)) == g.side
func _same_air(a, b) -> bool: return side_of(a) == side_of(b)
func _infect(p) -> void:
	if s.care.plague and not s.care.plague.has("side"): s.care.plague.side = side_of(room(p.room))
	super(p)
func _infect_one(rid := 0) -> void:
	# What comes along the road finds the yard first, where the lorries stop.
	if rid == 0 and s.care.plague and not s.care.plague.has("side") and has_land("south") and rng.randf() < 0.75 and s.pigs.any(func(p): return _open_to(p) and side_of(room(p.room)) == 0): s.care.plague.side = 0
	super(rid)
func _job_done(w) -> void:
	if w.get("scour", 0) and w.job.room and side_of(room(w.scour)) != side_of(room(w.job.room)): w.scour = 0
	if w.get("mud", 0) and w.job.room and side_of(room(w.mud)) != side_of(room(w.job.room)): w.mud = 0
	super(w)

# ---------------------------------------------------------------- fields
## Land without barns on it grows something: feed for the pigs, or crops to sell.
func can_sow(k: String) -> bool: return has_land(k) and rooms_on(k).is_empty()
func crop_cost(k: String, c: String) -> int: return maxi(10, int(snappedf(D.CROPS[c].cost * D.GROUND[k].size * lerpf(1.0, rate_here(), 0.5), 5.0)))
## Prices go up and down through the year, each crop at its own pace.
func crop_dear(c: String) -> float: return 1.0 + D.FIELD.wave * sin(s.day / D.CROPS[c].len * TAU + D.CROP_ORDER.find(c) * 2.1)
func crop_word(c: String) -> String: var x := crop_dear(c); return T("dear now") if x > 1.12 else T("cheap now") if x < 0.88 else T("a normal price")
## How well fed the field is, from the muck of your own pigs.
func muck_share(k: String) -> float: return minf(1.0, herd() / (D.FIELD.pigs * D.GROUND[k].size * (1.0 if s.mode == "modern" else 0.4)))
## What the harvest brings: {"sacks", "cash"}.
func harvest_of(k: String, c: String) -> Dictionary:
	var n: float = D.GROUND[k].size * lerpf(D.FIELD.bare, 1.0, muck_share(k)) * lerpf(1.0, rate_here(), 0.35); var q = D.CROPS[c]
	return {"sacks": int(q.sacks * n), "cash": int(snappedf(q.cash * n * crop_dear(c), 5.0))}
## What a harvest is worth, less the seed, for each minute it takes.
func crop_gain(k: String, c: String) -> float: var h := harvest_of(k, c); return (h.sacks * _crop_price(c) + h.cash - crop_cost(k, c)) / D.CROPS[c].mins
func _crop_price(c: String) -> float: return price_of(c) if s.food.price.has(c) else sack_price()
func why_not_sow(k: String, c: String) -> String:
	if not has_land(k): return T("Rent or buy it first")
	if not rooms_on(k).is_empty(): return T("There are barns on it")
	return T("Not enough money") if s.money < crop_cost(k, c) else ""
func sow(k: String, c: String) -> String:
	var why := why_not_sow(k, c); if why: return why
	_pay(crop_cost(k, c), "fields"); s.land[k].crop = c; s.land[k].t = 0.0; _say("sown", {"id": k, "crop": c, "name": D.CROPS[c].name, "land": D.GROUND[k].name}); return ""
func crop_part(k: String) -> float: var q: Dictionary = s.land.get(k, {}); return q.t / (D.CROPS[q.crop].mins * 60.0) if q.get("crop", "") else 0.0
func crop_left(k: String) -> float: var q: Dictionary = s.land.get(k, {}); return D.CROPS[q.crop].mins * 60.0 - q.t if q.get("crop", "") else 0.0
func _harvest(k: String) -> void:
	var q: Dictionary = s.land[k]; var c: String = q.crop; var h := harvest_of(k, c); var into := mini(int(h.sacks), room_in_store()); var over: int = h.sacks - into
	if into > 0: store_crop(c, into)
	var cash: float = h.cash + over * _crop_price(c) * 0.7; if cash > 0.0: _earn(cash, "fields")
	if c == "greens": s.care.village = minf(100.0, s.care.village + 3.0)
	s.harvest.n += 1; s.harvest.sacks += into; s.harvest.cash += int(cash); q.crop = ""; q.t = 0.0
	_say("harvest", {"id": k, "crop": c, "name": D.CROPS[c].name, "sacks": into, "over": over, "cash": int(cash)}); if q.again and s.money > crop_cost(k, c) + 40.0: sow(k, c)
func smell() -> float: return super() * (D.FIELD.smell if s.land.values().any(func(q): return q.crop != "") else 1.0)
func _tick_business(dt: float) -> void:
	if not _mild:
		var n := rents(); if n: _rent += n * dt / 60.0; if _rent >= 1.0: _pay(floorf(_rent), "rent"); _rent -= floorf(_rent)
	for k in s.land.keys():
		var q: Dictionary = s.land[k]; if q.crop == "": continue
		if not rooms_on(k).is_empty(): q.crop = ""; q.t = 0.0; continue        # the diggers have been over it
		q.t += dt; if q.t >= D.CROPS[q.crop].mins * 60.0: _harvest(k)
	super(dt)
func burn() -> float: return super() + rents()
## Fields carry on while the player is away, as long as somebody sowed them. One harvest waits for you.
func catch_up(seconds: float) -> Dictionary:
	var was: float = s.t; var out := super(seconds)
	for k in s.land: var q: Dictionary = s.land[k]; if q.crop and rooms_on(k).is_empty(): q.t = minf(D.CROPS[q.crop].mins * 60.0, q.t + s.t - was)
	return out

# ---------------------------------------------------------------- better barns
static func more(r) -> float: return D.MORE[r.level - 1] if r.kind in ["breed", "nursery", "finish"] else 1.0
func base_capacity(r) -> float: return super(r) * more(r)
func capacity(r) -> int:
	var n: int = super(r); return mini(n, int(r.w * r.h * D.BARN[r.kind].per * D.MORE_TOP)) if r.kind in ["nursery", "finish"] else n
func room_name(r) -> String:
	var n: String = super(r); return n.replace(D.ROOMS[r.kind].name, D.LEVELS[r.kind][r.level - 2].name) if r.level > 1 and r.kind in D.BARN else n
func expected_litter(sow, f) -> float: var r = room(sow.room); return super(sow, f) * (1.06 if r and r.kind == "farrow" and r.level > 1 else 1.0)
func _barn_growth(p, r) -> float: return super(p, r) * (D.WARM_KIDS if r.kind == "farrow" and r.level > 1 and p.mum else 1.0)

# ---------------------------------------------------------------- where the next barn goes
func auto_place(kind: String, size: Vector2i) -> Rect2i:
	var q: Rect2i = super(kind, size); if q.size.x: return q
	for k in D.GROUND_ORDER:
		if not has_land(k) or not D.GROUND[k].barns: continue
		q = place_on(k, kind, size); if q.size.x: return q
	return Rect2i()
## Two rows of barns with a lane behind each, filled from one end.
func place_on(k: String, kind: String, size: Vector2i) -> Rect2i:
	var a: Rect2i = D.GROUND[k].rect; var tries := 0
	for y in [a.position.y + (1 if k == "south" else 0), a.position.y + (8 if k == "south" else 7)] + range(a.position.y, a.end.y - size.y):
		for i in a.size.x - size.x + 1:
			var x: int = a.end.x - size.x - i if k == "meadow" else a.position.x + 1 + i if i < a.size.x - size.x else a.position.x
			var q := Rect2i(x, y, size.x, size.y); if not a.encloses(q) or s.rooms.any(func(r): return rect(r).intersects(q)): continue
			if k == "south" and x < 22 and x + size.x > 19 and y < a.position.y + 1: continue        # the way in from the road
			var keep: float = s.money; s.money = 1.0e9; var why := why_not_build(kind, q, 0); s.money = keep; if why == "": return q
			tries += 1; if tries > 40: return Rect2i()
	return Rect2i()
## A piece of land that would take this barn, cheapest first, when nothing you have does.
func land_for(kind: String, size: Vector2i) -> String:
	for k in ["meadow", "south"]: if not has_land(k): return k
	return ""

# ---------------------------------------------------------------- the manager
func _autopilot() -> void:
	super()
	if s.auto.get("land", false): _auto_land()
func _auto_land() -> void:
	for k in s.land:
		if s.land[k].crop or not can_sow(k): continue
		var best := ""; for c in D.CROP_ORDER: if best == "" or crop_gain(k, c) > crop_gain(k, best): best = c
		if s.money > crop_cost(k, best) + 150.0 and sow(k, best) == "": _say("auto", {"text": T("Your manager sowed %s on %s") % [low(D.CROPS[best].name), low(D.GROUND[k].name)]})
	if s.t < s.get("land_t", 0.0): return
	s.land_t = s.t + 12.0
	if not has_land("terrace") and s.grade >= 1 and s.money > reserve() + land_price("terrace") * 1.4: _auto_buy("terrace"); return
	# More barns once the plan is done or has no room left, one at a time and only with money to spare.
	if not modern() and s.grade < 1 or saving(): return
	var kind := "finish" if modern() else "grow"; var z := Vector2i(8, 6) if modern() else Vector2i(D.PLANS[main_breed()].size[0], D.PLANS[main_breed()].size[1]); var bill := build_cost(kind, Rect2i(Vector2i.ZERO, z)) * 2.2
	if s.money < reserve() + bill * 1.5 or plan_steps().any(func(q): return not q.done and q.kind in ["room", "mothers", "group", "sow"] and s.money < q.cost + bill): return
	for r in s.rooms:
		if next_level(r).is_empty() or why_not_upgrade(r) != "" or s.money < reserve() + upgrade_cost(r) * 1.3 or r.kind in ["breed", "farrow", "mother"] and s.grade < 1: continue
		if upgrade(r.id) == "": _say("auto", {"text": T("Your manager upgraded a barn: %s") % low(room_name(r))}); return
	if rooms_of(kind).size() >= (14 if modern() else 12) or s.pigs.size() > D.HERD_MOST: return
	if auto_place(kind, z).size.x == 0:
		var k := land_for(kind, z); if k and s.money > reserve() + land_price(k) + bill: _auto_buy(k)
	elif auto_build(kind, z) == "": _say("auto", {"text": T("Your manager built one more: %s") % low(D.ROOMS[kind].name)})
func _auto_buy(k: String) -> void: if take_land(k, "own") == "": _say("auto", {"text": T("Your manager bought %s") % low(D.GROUND[k].name)})
func run_all(on: bool) -> void: super(on); s.auto.land = on
