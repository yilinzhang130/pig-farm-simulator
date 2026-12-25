extends "res://scripts/ills.gd"
## Feed as a decision: ingredients with moving prices, a recipe for each age, buying ahead, a damp store, your own mill, and the illegal kitchen scraps.
## s.sacks stays the total. s.food.store says what is in those sacks, and follows it.
const Book = preload("res://scripts/feedbook.gd")
var luck := RandomNumberGenerator.new()      # its own dice, so feed prices do not change what happens to the pigs
var _sack := 14.0                # what a sack of the usual order costs right now
var _food_t := 0.0
var _eat := {}                   # sacks a minute, by age group
var _blend := {}                 # what a sack holds, over all recipes

func _fill() -> void:
	var was: String = s.get("supplier", ""); super(); s.erase("supplier"); luck.seed = hash([rng.seed, int(s.t * 10.0)])
	if not s.has("food"): s.food = {}
	var r: String = {"scraps": "cheap", "factory": "fast"}.get(was, "balanced")          # what an older farm was buying
	s.food.merge({"recipe": {"young": r, "grow": r, "finish": r, "mothers": r}, "grain": "maize", "local": "", "wob": {}, "price": {}, "hist": {}, "hist_t": 0.0, "news": {}, "news_t": luck.randf_range(60.0, 130.0), "last": -1, "store": {}, "lack": 0.0, "deal": {}, "mill": false, "rot": 0.0, "lost": 0.0, "saved": 0.0, "offer": {}, "offer_t": Book.SCRAPS.first, "after": {}})
	if not s.auto.has("mix"): s.auto.mix = bool(s.auto.get("all", false))
	for k in Book.ORDER: if not s.food.price.has(k): s.food.wob[k] = 0.0; s.food.price[k] = Book.FEEDS[k].base; s.food.hist[k] = []
	_blend = {}; _appetites(); _even_out(); _reprice()
func rebuild_nav() -> void: super(); if s.has("food"): _reprice()

# ---------------------------------------------------------------- who eats what
func age_group(p) -> String: return "mothers" if p.kind != "pig" or p.mum else "young" if p.age < 70.0 else "grow" if p.age < 113.0 else "finish"
func recipe(p) -> String: return s.food.recipe[age_group(p)]
## How well a breed does on local feed: old Chinese breeds and the dear old breeds of other lands do, modern ones do not.
func likes(p) -> float: return (_likes(p.breed) + _likes(p.breed2)) / 2.0
static func _likes(b: String) -> float: var q: Dictionary = D.BREEDS[b]; return 1.0 if q.local or q.get("dear", false) else 0.0
func herd_likes() -> float: var l: Array = s.pigs.filter(func(p): return p.kind == "pig" and not p.mum and not p.has("guest")); return l.reduce(func(n, p): return n + likes(p), 0.0) / l.size() if l else _likes(s.breed)
func local_now() -> String: var k: String = s.food.local; return "" if k == "acorn" and season() < 2 and s.food.store.get("acorn", 0.0) < 1.0 else k
func grain() -> String: return s.food.grain if s.food.grain != "cheap" else "maize" if price_of("maize") <= price_of("wheat") else "wheat"
## What one sack of a recipe holds.
func mix_of(r: String, with_local := true) -> Dictionary:
	var q: Dictionary = Book.RECIPES[r]; var out := {grain(): q.grain, "soy": q.soy}; if q.bran > 0.0: out.bran = q.bran
	var l: String = local_now() if with_local else ""
	if l: out[l] = (q.grain + q.bran) * Book.LOCAL_SHARE; for k in [grain(), "bran"]: if out.has(k): out[k] *= 1.0 - Book.LOCAL_SHARE
	return out
func recipe_price(r: String) -> float: var m := mix_of(r); return m.keys().reduce(func(n, k): return n + m[k] * price_of(k), 0.0) + Book.RECIPES[r].extra
func _appetites() -> void:
	_eat = {"young": 0.0, "grow": 0.0, "finish": 0.0, "mothers": 0.0}
	for p in s.pigs: if not p.mum and not p.sale and not p.has("guest"): _eat[age_group(p)] += (0.12 * pow(real_kg(p), 0.68) * p.eat if p.kind == "pig" else 3.4 * pow(bulk(p), 0.68)) * (1.35 if _barns.has(p.room) else 1.0) * 60.0 / D.DAY / D.SACK_KG
	var all: float = _eat.values().reduce(func(a, b): return a + b, 0.0); _blend = {}
	for g in _eat:
		var part: float = _eat[g] / all if all > 0.0 else 0.25; var m := mix_of(s.food.recipe[g])
		for k in m: _blend[k] = _blend.get(k, 0.0) + m[k] * part
func eaten() -> float: return _eat.values().reduce(func(a, b): return a + b, 0.0)       # sacks a minute
func extra() -> float: var all := eaten(); return _eat.keys().reduce(func(n, g): return n + Book.RECIPES[s.food.recipe[g]].extra * (_eat[g] / all if all > 0.0 else 0.25), 0.0)

# ---------------------------------------------------------------- the store
## Brings the ingredients in line with the total: what was eaten goes out by recipe, what came in without a list is the usual mix.
func _even_out() -> void:
	var st: Dictionary = s.food.store; var sum: float = st.values().reduce(func(a, b): return a + b, 0.0); var d: float = s.sacks - sum
	if _blend.is_empty(): _appetites()
	if d > 0.001: for k in _blend: st[k] = st.get(k, 0.0) + _blend[k] * d
	elif d < -0.001:
		var out := -d; var short := 0.0
		if st.get("scraps", 0.0) > 0.0: var n := minf(st.scraps, out * 0.5); st.scraps -= n; out -= n
		for k in st: if not _blend.has(k) and not k in Book.GRAINS and k != "scraps": var n := minf(st[k], out * 0.12); st[k] -= n; out -= n      # leftovers from another recipe are used up
		for k in _blend:
			var n: float = minf(st.get(k, 0.0), _blend[k] * out); st[k] = st.get(k, 0.0) - n; var more: float = _blend[k] * out - n
			if more > 0.0 and k in Book.GRAINS: var o: String = "wheat" if k == "maize" else "maize"; n = minf(st.get(o, 0.0), more); st[o] = st.get(o, 0.0) - n; more -= n      # one grain does for the other
			short += more * (2.0 if k == "soy" else 0.5 if k in Book.GRAINS else 0.0)
		s.food.lack = lerpf(s.food.lack, clampf(short / -d, 0.0, 1.0), 0.25)
		var left: float = st.values().reduce(func(a, b): return a + b, 0.0) - s.sacks       # something ran out: the rest takes its place
		if left > 0.001: var all: float = st.values().reduce(func(a, b): return a + b, 0.0); for k in st: st[k] *= maxf(0.0, 1.0 - left / maxf(0.001, all))
	if s.sacks < 0.5: s.food.lack = 0.0      # an empty store is hunger, not a bad mix
	for k in st.keys(): if st[k] < 0.01: st.erase(k)
## A harvest from your own land goes in as what it is.
func store_crop(k: String, n: float) -> void: _even_out(); s.sacks += n; s.food.store[k] = s.food.store.get(k, 0.0) + n
func _line() -> Array:
	if s.sacks > eaten() * 0.8 or s.trucks.size() < 2: return s.trucks
	return s.trucks.filter(func(t): return t.kind == "feed") + s.trucks.filter(func(t): return t.kind != "feed")
func _unload(t) -> void:
	var was: float = s.sacks; super(t); var n: float = s.sacks - was; var m: Dictionary = t.get("mix", {})
	if m.is_empty() or n <= 0.0: _even_out(); return
	for k in m: s.food.store[k] = s.food.store.get(k, 0.0) + m[k] * n
	_even_out()

# ---------------------------------------------------------------- prices
func usual(k: String) -> float: var g: Dictionary = Book.FEEDS[k]; return g.base * (1.0 + g.swing * cos((yday() / 90.0 - 0.5 - g.dear) * PI / 2.0))
func off() -> float: return 1.0 if not rooms_of("feed").any(func(r): return r.level > 1) else 0.92 * (1.0 - Book.MILL.save if s.food.mill else 1.0)
func price_of(k: String) -> float: var d: Dictionary = s.food.deal; return (d.price[k] if d and d.price.has(k) else s.food.price.get(k, Book.FEEDS[k].base)) * off()
func against_usual(k: String) -> float: return s.food.price[k] / Book.FEEDS[k].base - 1.0
func _news_level() -> float:
	var w: Dictionary = s.food.news; if w.is_empty(): return 0.0
	var a: float = s.t - w.at - Book.NEWS_RUN.lead; return clampf(a / Book.NEWS_RUN.ramp, 0.0, 1.0) * clampf((Book.NEWS_RUN.ramp + w.hold + 60.0 - a) / 60.0, 0.0, 1.0)
func _tick_prices(dt: float) -> void:
	var f: Dictionary = s.food; var w: Dictionary = f.news
	if not w.is_empty():
		if s.t > w.at + Book.NEWS_RUN.lead + Book.NEWS_RUN.ramp + w.hold + 60.0: f.news = {}; f.news_t = luck.randf_range(Book.NEWS_GAP[0], Book.NEWS_GAP[1])
	else:
		f.news_t -= dt
		if f.news_t <= 0.0 and not _mild:
			var i: int = luck.randi() % Book.FEED_NEWS.size(); if i == f.last: i = (i + 1) % Book.FEED_NEWS.size()
			f.last = i; f.news = {"k": Book.FEED_NEWS[i][0], "to": Book.FEED_NEWS[i][1], "at": s.t, "hold": luck.randf_range(Book.NEWS_RUN.hold[0], Book.NEWS_RUN.hold[1])}; _say("feed_news", {"i": i, "k": f.news.k, "up": f.news.to > 1.0})
	var level := _news_level()
	for k in Book.ORDER:
		f.wob[k] = clampf(f.wob[k] * (1.0 - 0.010 * dt) + luck.randf_range(-0.020, 0.020) * sqrt(dt), -0.20, 0.20); f.price[k] = usual(k) * (1.0 + f.wob[k]) * (lerpf(1.0, f.news.to, level) if f.news and f.news.k == k else 1.0)
	f.hist_t += dt
	if f.hist_t >= 6.0: f.hist_t = 0.0; for k in Book.ORDER: f.hist[k].append(snappedf(f.price[k], 0.01)); if f.hist[k].size() > 80: f.hist[k].pop_front()
func _reprice() -> void:
	if s.food.price.is_empty(): return
	var m := order_mix(40.0); _sack = m.keys().reduce(func(n, k): return n + m[k] * price_of(k), 0.0) + extra()
func sack_price() -> float: return _sack

# ---------------------------------------------------------------- buying
## An order fills up what the recipes will miss first, so soybean meal you bought cheap is not bought again.
func has_of(k: String) -> float: return s.food.store.get("maize", 0.0) + s.food.store.get("wheat", 0.0) if k in Book.GRAINS else s.food.store.get(k, 0.0)
## How many sacks can be mixed by recipe from what is in the store. A silo full of maize alone feeds nobody well.
func usable() -> float:
	var soy: float = _blend.get("soy", 0.0); var have := has_of("soy")
	return s.sacks if soy <= 0.0 else minf(have / soy, (s.sacks - have) / (1.0 - soy))
func order_mix(n: float) -> Dictionary:
	if _blend.is_empty(): _appetites()
	var need := {}; var all := 0.0; var whole: float = s.sacks + n
	for k in _blend: var q: float = maxf(0.0, _blend[k] * whole - has_of(k)); if q > 0.0: need[k] = q; all += q
	if all <= 0.0: return _blend.duplicate()
	for k in need: need[k] /= all
	return need
func order_feed(n: int) -> String: _even_out(); _reprice(); return _order(n, order_mix(float(n)))
func _order(n: int, m: Dictionary) -> String:
	var t: int = s.trucks.size(); var why: String = super.order_feed(n); if why: return why
	var got: Dictionary = s.trucks[-1]; if s.trucks.size() <= t or got.kind != "feed": return ""
	got.mix = m; var d: Dictionary = s.food.deal
	if d:
		var gain := 0.0; for k in m: if d.price.has(k): gain += m[k] * got.n * (s.food.price[k] - d.price[k]) * off()
		d.left -= got.n; d.gain += gain
		if d.left <= 0.0: _deal_over()
	return ""
## Only one ingredient, because it is cheap now.
func buy_bulk(k: String, n: int) -> String:
	if k == "acorn" and season() < 2: return T("There are no acorns before autumn")
	_sack = price_of(k); var why := _order(n, {k: 1.0}); _reprice(); return why
func room_in_store() -> int: return maxi(0, int(store_max() - s.sacks - s.trucks.reduce(func(n, t): return n + (t.n if t.kind == "feed" else 0), 0.0)))
## A contract with the mill: today's prices, whatever happens.
func deal_size() -> int: return maxi(30, int(eaten() * Book.DEAL.days * D.DAY / 60.0 / 10.0) * 10)
func fix_price() -> String:
	if s.food.deal: return T("You have a feed contract already")
	var p := {}; for k in Book.ORDER: p[k] = s.food.price[k] * (1.0 + Book.DEAL.fee)
	s.food.deal = {"price": p, "left": deal_size(), "n": deal_size(), "until": s.t + Book.DEAL.days * D.DAY * 1.15, "gain": 0.0}; _reprice(); return ""
func _deal_over() -> void:
	var d: Dictionary = s.food.deal; if d.is_empty(): return
	s.food.deal = {}; _reprice(); var fee := 0
	if d.left > d.n * 0.1: fee = int(d.left * _sack * Book.DEAL.over); _pay(fee, "feed")
	s.food.saved += d.gain - fee; _say("feed_deal_over", {"gain": int(d.gain), "fee": fee})
func why_no_mill() -> String:
	if s.food.mill: return T("You have one")
	if not rooms_of("feed").any(func(r): return r.level > 1): return T("Build a feed silo first")
	return T("Worth it from %d pigs") % Book.MILL.herd if herd() < Book.MILL.herd else ""
func buy_feed_mill() -> String:
	var why := why_no_mill(); if why: return why
	if s.money < Book.MILL.cost: return T("Not enough money")
	_pay(Book.MILL.cost, "building"); s.food.mill = true; _reprice(); var r: Dictionary = rooms_of("feed").filter(func(q): return q.level > 1)[0]; r.mill = true; _say("item", {"room": r.id}); _say("feed_mill", {}); return ""

# ---------------------------------------------------------------- damp
## A plain store keeps two months of feed dry. What lies there longer goes mouldy, faster in wet weather. Silos stay dry.
func damp() -> float: return (Book.DAMP.wet if s.weather.kind in ["rain", "storm", "snow"] else 1.0) * [1.0, 1.4, 0.9, 0.5][season()]
func too_much() -> float:
	var all := store_max(); if all <= 0.0: return 0.0
	var plain: float = rooms_of("feed").reduce(func(n, r): return n + (r.w * r.h * D.STORE_PER_TILE if r.level < 2 else 0), 0.0) / all
	return maxf(0.0, s.sacks - maxf(24.0, eaten() * Book.DAMP.keep * D.DAY / 60.0)) * plain
func _tick_damp(dt: float) -> void:
	var gone: float = too_much() * Book.DAMP.rot * damp() * dt; if gone <= 0.0: return
	s.sacks -= gone; s.food.rot += gone; s.food.lost += gone
	for k in s.food.store: s.food.store[k] *= 1.0 - gone / maxf(1.0, s.sacks + gone)
	if s.food.rot >= 4.0: _say("mould", {"n": int(s.food.rot)}); s.food.rot = 0.0

# ---------------------------------------------------------------- what feed does to a pig
func feed_growth(p, _r) -> float:
	if p.has("guest"): return 1.0      # pigs of another company eat their own feed
	var f: Dictionary = s.food; var k: float = Book.GROWTH[age_group(p)][recipe(p)] * (1.0 - 0.35 * f.lack); var l := local_now()
	if l: k *= 1.0 - Book.LOCAL[l].slow * (1.0 - likes(p))
	return k * (Book.SCRAPS.grow if scraps_in() else 1.0)
func feed_risk(p, _r) -> float: return 1.0 if p.has("guest") else Book.RECIPES[recipe(p)].risk * (1.25 if scraps_in() else 1.0)
func expected_litter(sow, f) -> float: return super(sow, f) * Book.LITTER[s.food.recipe.mothers]
func smell() -> float: var all := eaten(); return clampf(super() * (1.0 + (_eat.keys().reduce(func(n, g): return n + Book.RECIPES[s.food.recipe[g]].smell * _eat[g], 0.0) / all if all > 0.0 else 0.0)), 0.0, 1.0)
## Too much protein right after weaning feeds the germs that cause oedema disease.
func _fall_ill(p, filth: float) -> void:
	if p.kind == "pig" and p.mum == 0 and p.age < 60.0 and not p.has("guest") and s.food.recipe.young == "fast" and luck.randf() < 0.18 and can_catch(p, "edema"): _catch(p, "edema", {"way": "wean"}); return
	super(p, filth)
func price(p) -> int: return int(super(p) * (1.0 + p.get("tasty", 0.0)) * (1.0 - p.get("fatty", 0.0)))
## What a pig has been fed shows in the meat after some months.
func _flavour(dt: float) -> void:
	var l := local_now(); var cheap: bool = s.food.recipe.finish == "cheap"; var by := dt / D.DAY / 60.0
	for p in s.pigs:
		if p.kind != "pig" or p.age < 90.0 or p.sale: continue
		var fond := likes(p); p.tasty = move_toward(p.get("tasty", 0.0), Book.LOCAL[l].meat * fond if l else 0.0, by * 0.08); p.fatty = move_toward(p.get("fatty", 0.0), Book.FAT * (1.0 - fond) if cheap else 0.0, by * Book.FAT)

# ---------------------------------------------------------------- kitchen scraps
func scraps_in() -> bool: return s.food.store.get("scraps", 0.0) > 0.0
func scraps_n() -> int: return mini(Book.SCRAPS.n, room_in_store())
func take_scraps() -> String:
	var n := scraps_n(); var cost := int(n * Book.SCRAPS.price); if s.food.offer.is_empty(): return T("Already gone")
	if n < 5: return T("The feed store is full. Build another one")
	if s.money < cost: return T("Not enough money")
	_even_out(); _pay(cost, "feed"); s.sacks += n; s.food.store.scraps = s.food.store.get("scraps", 0.0) + n; s.food.offer = {}; var roll := luck.randf()
	s.food.after = {"what": "fever" if roll < Book.SCRAPS.fever and herd() >= D.PLAGUE.pigs and s.care.plague.is_empty() else "found" if roll < Book.SCRAPS.fever + Book.SCRAPS.found else "none", "t": luck.randf_range(20.0, 45.0)}; return ""
func refuse_scraps(tell: bool) -> void:
	if s.food.offer.is_empty(): return
	s.food.offer = {}; if tell: _bonus(80); _rep(3.0); _say("scraps_told", {"prize": 80})
var _slop := false
func _contact(way: String, ids := []) -> void:
	super(way, ids); if way == "feed" and scraps_in(): _slop = true; super(way, ids); super(way, ids); _slop = false      # three times the chance
func _infect(p) -> void: super(p); if _slop: p.src = {"way": "scraps"}
func curbs(o: Dictionary, a: Dictionary) -> Array: return ([["scraps"]] if o.ways.has("scraps") else []) + super(o, a)
func _tick_scraps(dt: float) -> void:
	var f: Dictionary = s.food
	if f.offer: f.offer.left -= dt; if f.offer.left <= 0.0: f.offer = {}
	if herd() >= Book.SCRAPS.pigs and s.care.plague.is_empty() and s.epi.ban <= 0.0: f.offer_t -= dt
	if f.offer_t <= 0.0: f.offer_t = luck.randf_range(Book.SCRAPS.gap[0], Book.SCRAPS.gap[1]); if room_in_store() >= 10: f.offer = {"left": Book.SCRAPS.stay}; _say("scraps", {"n": scraps_n(), "cost": int(scraps_n() * Book.SCRAPS.price)})
	if f.after:
		f.after.t -= dt; if f.after.t > 0.0: return
		var what: String = f.after.what; f.after = {}
		if what == "found": var fine := int(clampf(s.money * 0.1, 120.0, 1500.0)); _pay(fine, "fines"); _rep(-10.0); s.sacks = maxf(0.0, s.sacks - f.store.get("scraps", 0.0)); f.store.erase("scraps"); _say("scraps_found", {"fine": fine})
		elif what == "fever" and s.care.plague.is_empty():
			start_plague(); s.care.plague.stage = "area"; s.care.plague.t = D.PLAGUE.area; _via = {"way": "scraps"}; _infect_one(); _via = {}

# ---------------------------------------------------------------- every second
func _tick_care(dt: float) -> void:
	super(dt); _tick_damp(dt); _food_t -= dt; if _food_t > 0.0: return
	_food_t = 1.0; _appetites(); _even_out(); _tick_prices(1.0); _reprice(); _tick_scraps(1.0); _flavour(1.0)
	var d: Dictionary = s.food.deal; if d and s.t > d.until: _deal_over()
## The contract waits while the player is away.
func catch_up(seconds: float) -> Dictionary:
	var was: float = s.t; var out := super(seconds); if s.food.deal: s.food.deal.until += s.t - was
	return out
func _while_away() -> void: super(); if int(s.t) % 20 < 2: _appetites(); _even_out()

# ---------------------------------------------------------------- advice
func set_recipe(g: String, r: String) -> void: s.food.recipe[g] = r; _fresh()
func set_grain(k: String) -> void: s.food.grain = k; _fresh()
func set_local(k: String) -> void: s.food.local = k; _fresh()
func _fresh() -> void: _appetites(); _even_out(); _reprice()
## What a recipe earns or loses in a month against another, for one age group: growth is worth money, and so is feed.
func recipe_gain(g: String, to: String) -> float:
	var now: String = s.food.recipe[g]; if to == now: return 0.0
	var save: float = _eat[g] * D.DAY / 2.0 * (recipe_price(now) - recipe_price(to)); var grow := 0.0          # thirty days are two and a half minutes
	var pork: float = lerpf(D.MARKET.base, s.market.price, 0.6)
	if g == "mothers":
		var n: int = s.pigs.filter(func(p): return p.kind == "sow").size(); grow = n * 1.7 * 90.0 * (Book.LITTER[to] - Book.LITTER[now]) + n * 14.0 * (Book.GROWTH[g][to] - Book.GROWTH[g][now])
	else:
		for p in s.pigs:
			if p.kind != "pig" or p.mum or age_group(p) != g: continue
			var tough := gift(p, "rough"); var step: float = _tough(Book.GROWTH[g][to], tough) - _tough(Book.GROWTH[g][now], tough)
			grow += 30.0 * step * 0.72 * p.growth * bulk(p) * p.meat * pork * {"young": 0.55, "grow": 0.85, "finish": 0.95}[g]
			if g == "finish": grow += (Book.FAT * (1.0 - likes(p)) * 100.0 * pork / 3.0) * (1.0 if now == "cheap" else -1.0 if to == "cheap" else 0.0)
	return save + grow
static func _tough(k: float, rough: float) -> float: return lerpf(k, 1.0, rough) if k < 1.0 else k      # as in growth_rate
func best_recipe(g: String) -> Array:
	var best: String = s.food.recipe[g]; var gain := 0.0
	for r in Book.RECIPE_ORDER: var v := recipe_gain(g, r); if v > gain: gain = v; best = r
	return [best, gain]
func _bill() -> float: return eaten() * 2.5 * (_blend.keys().reduce(func(n, i): return n + _blend[i] * price_of(i), 0.0) + extra())      # dollars a month
func local_gain(k: String) -> float:
	var now: String = s.food.local; if k == now: return 0.0
	var a := 0.0; s.food.local = k; _appetites(); var b: float = _bill(); s.food.local = now; _appetites(); a = _bill()
	var fond := herd_likes(); var sold: float = s.pigs.filter(func(p): return p.kind == "pig" and p.age > 90.0).size() * 0.35 * 110.0 * s.market.price
	var worth := func(l: String) -> float: return sold * (Book.LOCAL[l].meat * fond - Book.LOCAL[l].slow * (1.0 - fond)) if l else 0.0
	return a - b + worth.call(k) - worth.call(now)
## Everything worth doing now, the best first. "save" is dollars a month, or in all for a single purchase.
func feed_advice() -> Array:
	var out := []; var f: Dictionary = s.food; if eaten() <= 0.0: return out
	for g in Book.AGES:
		if _eat[g] <= 0.0: continue
		var b := best_recipe(g); if b[0] != f.recipe[g] and b[1] > maxf(5.0, _eat[g] * 2.5 * _sack * 0.03): out.append({"act": "recipe", "key": g, "to": b[0], "save": b[1]})
	if f.grain != "cheap": var o: String = "wheat" if f.grain == "maize" else "maize"; var g2: float = (price_of(f.grain) - price_of(o)) * _blend.get(f.grain, 0.0) * eaten() * 2.5; if g2 > 4.0: out.append({"act": "grain", "key": o, "save": g2})
	var best := ""; var most := 0.0
	for k in ["", "potato", "ricebran", "acorn"]:
		if k == "acorn" and season() < 2: continue
		var v := local_gain(k); if v > most: most = v; best = k
	if best != f.local and most > maxf(8.0, _bill() * 0.03): out.append({"act": "local", "key": best, "save": most})
	var rising: bool = f.news and f.news.to > 1.0 and s.t - f.news.at < Book.NEWS_RUN.lead + Book.NEWS_RUN.ramp * 0.5 and _blend.get(f.news.k, 0.0) > 0.0
	if rising and f.deal.is_empty(): out.append({"act": "fix", "key": f.news.k, "save": deal_size() * _blend[f.news.k] * s.food.price[f.news.k] * off() * (f.news.to - 1.0) * 0.55})
	if f.deal.is_empty() or rising:
		for k in Book.ORDER:
			var share: float = _blend.get(k, 0.0); if share <= 0.0 or against_usual(k) > -0.12: continue
			var n := mini(int(room_in_store() * 0.5), int(share * eaten() * 7.5 - has_of(k))); if too_much() > 0.0 or not rooms_of("feed").any(func(r): return r.level > 1): n = mini(n, int(share * eaten() * 4.5 - has_of(k)))
			if n >= 5: out.append({"act": "bulk", "key": k, "n": n, "save": -against_usual(k) * Book.FEEDS[k].base * off() * n})
	if why_no_mill() == "" and eaten() * 2.5 * _sack * Book.MILL.save * 14.0 > Book.MILL.cost: out.append({"act": "mill", "key": "", "save": eaten() * 2.5 * _sack * Book.MILL.save})
	out.sort_custom(func(a, b): return a.save > b.save); return out
func advice_text(a: Dictionary) -> String:
	match a.act:
		"recipe": return T("Give %s the recipe \"%s\"") % [Book.AGE[a.key].short, Book.RECIPES[a.to].name]
		"grain": return T("Buy whichever grain is cheaper. Now that is %s") % low(Book.FEEDS[a.key].name)
		"local": return T("Mix in %s from farmers nearby") % low(Book.FEEDS[a.key].name) if a.key else T("Stop the local feed")
		"fix": return T("Fix today's prices, before %s gets dear") % low(Book.FEEDS[a.key].name)
		"bulk": return T("Stock up on %s while it is cheap") % low(Book.FEEDS[a.key].name)
	return T("Build your own feed mill")
func advice_cost(a: Dictionary) -> float: return a.n * price_of(a.key) if a.act == "bulk" else float(Book.MILL.cost) if a.act == "mill" else 0.0
func take_advice(a: Dictionary) -> String:
	match a.act:
		"recipe": set_recipe(a.key, a.to)
		"grain": set_grain("cheap")
		"local": set_local(a.key)
		"fix": return fix_price()
		"bulk": return buy_bulk(a.key, a.n)
		"mill": return buy_feed_mill()
	return ""
## Run by autopilot every ten seconds or so.
func _auto_mix() -> void:
	if s.food.offer: refuse_scraps(true)
	if s.t < s.food.get("wait", 0.0): return
	s.food.wait = s.t + 9.0
	for a in feed_advice():
		var cost := advice_cost(a)
		if cost > 0.0 and s.money < cost + reserve() + (1500.0 if a.act == "mill" else 200.0): continue
		if take_advice(a) == "": _say("auto_feed", a); return
