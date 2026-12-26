extends RefCounted
## The living farm: land, pens, pigs, weather, people and lorries. farm.gd adds the business side on top.
## The whole farm is plain data plus rules. It never touches graphics, so it can be tested without a window
## and could later run on a server. Positions are in tiles: x to the right, y towards the road.
const D = preload("res://scripts/data.gd")
const Body = preload("res://scripts/body.gd")
const Lang = preload("res://scripts/lang.gd")
static func T(s: String) -> String: return Lang.t(s)

signal event(kind: String, data: Dictionary)

var s := {}                      # everything that is saved
var rng := RandomNumberGenerator.new()
var nav := AStar2D.new()
var claimed := {}                # job key -> person id
var _needs: Array = []
var _needs_t := 0.0
var quiet := false
var max_step := 0.1
var came_from := 10   # the version of the game that saved this farm, so the news fits
var solid := true                 # pigs push each other apart. Long trial games switch it off to run faster
var bodies := Body.new()
var _by := {}                    # room id -> pigs inside, rebuilt every step
var _dirt := {}                  # room id -> piles
var _acc := {}                   # room id -> time not yet played out in that pen
var _warm := [0, 0.0]            # the pen being worked out right now, and its temperature
var _like := {}                  # breeds and kind -> comfortable range
var _beat := 0
var _kids := {}                  # sow id -> piglets still with her
var _mild := false               # true while the neighbour looks after the farm: no heat, cold or worn gates

# ---------------------------------------------------------------- new, save, load
func new_farm(breed := "meishan", seed_value := 0, mode := "village") -> void:
	rng.seed = seed_value if seed_value else int(Time.get_unix_time_from_system() * 1000.0)
	s = {
		"v": 7, "mode": mode, "t": 0.0, "money": D.MODERN_MONEY if mode == "modern" else 6000.0, "rep": 50.0, "loan": 0.0, "breed": breed, "next": 1,
		"rooms": [], "pigs": [], "staff": [], "muck": [], "trucks": [], "applicants": [], "app_t": 0.0,
		"sacks": 24.0, "meds": 3, "done": {}, "step": 0, "won": false, "radio_t": 50.0,
		"stats": {"sold": 0, "born": 0, "lost": 0, "earned": 0.0, "spent": 0.0, "best": 0},
	}
	claimed.clear()
	_fill()
	_add_room("feed", Rect2i(1, 15, 3, 3), 2)
	if mode == "modern": s.rooms[0].level = 2; s.tech.works = true; _add_room("office", Rect2i(5, 15, 4, 3), 0); s.done.office = true
	s.staff.append({"id": _id(), "name": T("You"), "you": true, "feed": 1.0, "clean": 1.0, "care": 1.0, "quirk": "", "wage": 0,
		"moving": false, "energy": 1.0, "x": 5.5, "y": 19.0, "dir": 0.0, "path": [], "goal": null, "job": null, "queue": [], "home": 0, "carry": "", "load": 0.0, "held": false, "rest": false, "pause": 0.0, "role": "", "busy": 0.0})
	_new_applicants()
	rebuild_nav()

## Adds whatever a farm saved by an older version does not have yet.
func _fill() -> void:
	s.v = 10
	if not s.has("mode"): s.mode = "village"
	var start := {"day": 6.0, "temp": 14.0, "weather": {"kind": "clear", "left": 14.0}, "order": {}, "orders": 0, "cabbage": float(D.CABBAGES), "tips": {}, "year": {}, "aid": 0.0,
		"auto": {}, "tech": {}, "research": {}, "offers": [], "offer_t": 20.0, "deals": [], "deals_done": 0, "deals_lost": 0, "pay": "normal", "grade": 1 if s.get("won", false) else 0,
		"books": {"in": {}, "out": {}, "past": [], "breeds": {}}, "books_t": 0.0, "plan": "", "backlog": 0.0, "tab": 0.0}
	for k in start: if not s.has(k): s[k] = start[k]
	for k in {"escaped": 0, "caught": 0}: if not s.stats.has(k): s.stats[k] = 0
	if s.year.is_empty(): s.year = s.stats.duplicate()
	for r in s.rooms: r.merge({"gate": 1.0, "level": 1, "diet": "normal"})
	for w in s.staff: w.merge({"role": "", "load": 0.0, "busy": 0.0})
	s.auto.merge({"me": true, "feed": true, "meds": true, "wean": true, "climate": true, "deliver": true, "plan": false, "sell": "off", "mate": "off", "vacc": "off", "stock": false, "sign": false, "hire": false, "all": false})
	for p in s.pigs: if not p.has("out"): p.merge({"out": false, "out_t": 0.0, "wind": 0.0, "stay": 0.0})
	if not s.has("market") or not s.market.has("phase"):
		s.market = {"price": D.MARKET.base, "t": 0.0, "hist": [], "phase": 0.0, "len": rng.randf_range(D.MARKET.cycle[0], D.MARKET.cycle[1]), "wob": 0.0, "news": 1}
		var step: float = D.MARKET.step / D.DAY / s.market.len
		s.market.phase = 0.20 - step * D.MARKET.keep
		for i in D.MARKET.keep: s.market.phase += step; _price_now(false)
		s.market.phase = 0.20

func pack() -> PackedByteArray:
	s.rng = rng.state; s.lang = Lang.code
	return var_to_bytes(s)

func unpack(bytes: PackedByteArray) -> bool:
	var data = bytes_to_var(bytes)
	if typeof(data) != TYPE_DICTIONARY or not data.get("v", 0) in [2, 3, 4, 5, 6, 7, 8, 9, 10]:
		return false
	s = data; came_from = data.v
	if s.get("lang", "en") != Lang.code:
		s = Lang.rename(s)
		for k in ["ai", "vet"]: if s.has(k): s[k].log = []
	if s.get("books", {}).has("breeds"):       # the sales book is sorted by the name of the breed
		var book := {}
		for k in s.books.breeds: var to := Lang.name_of(k); var b = book.get(to, {"n": 0, "value": 0.0}); b.n += s.books.breeds[k].n; b.value += s.books.breeds[k].value; book[to] = b
		s.books.breeds = book
	rng.state = s.rng
	_fill()
	claimed.clear()
	for w in s.staff:
		w.job = null; w.held = false; w.path = []; w.goal = null; w.carry = ""
	rebuild_nav()
	return true

func _id() -> int:
	s.next += 1
	return s.next - 1

func _say(kind: String, data := {}) -> void:
	if not quiet:
		event.emit(kind, data)

# ---------------------------------------------------------------- looking things up
## Lower case for the middle of a sentence, but AI stays AI.
static func low(t: String) -> String: return t if t.begins_with("AI") else t.to_lower()
func room(id: int):
	for r in s.rooms:
		if r.id == id: return r
	return null
func pig(id: int):
	for p in s.pigs:
		if p.id == id: return p
	return null
func person(id: int):
	for w in s.staff:
		if w.id == id: return w
	return null
func rect(r) -> Rect2i: return Rect2i(r.x, r.y, r.w, r.h)
func room_at(tile: Vector2i):
	for r in s.rooms:
		if rect(r).has_point(tile): return r
	return null
func rooms_of(kind: String) -> Array: return s.rooms.filter(func(r): return r.kind == kind)
func pigs_in(id: int) -> Array: return s.pigs.filter(func(p): return p.room == id)
func adults_in(id: int) -> Array: return s.pigs.filter(func(p): return p.room == id and not p.mum)
func growers() -> Array: return s.rooms.filter(func(r): return r.kind in D.GROWERS)
func litter(sow) -> Array: return s.pigs.filter(func(p): return p.mum == sow.id)
func has_item(r, kind: String) -> bool: return r.items.any(func(i): return i.kind == kind)
## Gear that was fitted, or that comes built into a better barn.
func gear(r, kind: String) -> bool:
	if has_item(r, kind): return true
	if r.kind in D.BARN: return kind in ["line", "climate", "latch"] or (kind == "lamp" and r.kind in ["farrow", "nursery"])
	if not r.kind in ["grow", "mother"]: return false
	return (r.level >= 3 and kind in ["climate", "line", "robot"]) or (r.level >= 2 and (kind == "latch" or (kind == "lamp" and r.kind == "mother")))
func room_name(r) -> String: return D.LEVELS[r.kind][r.level - 2].name if r.level > 1 else D.ROOMS[r.kind].name
func base_capacity(r) -> float: return r.w * r.h * (D.BARN[r.kind].per if r.kind in D.BARN else 0.75 * [1.0, 1.35, 1.7][r.level - 1])
func capacity(r) -> int:
	match r.kind:
		"grow", "nursery", "finish": return int(base_capacity(r) * D.STOCK[r.stock].places + 0.001)
		"breed": return int(base_capacity(r) + 0.001)
		"farrow": return crates(r)
		"mother", "boar": return 1
		"quarantine": return int(r.w * r.h * 0.9)
	return 0
## Birth places are 2 by 2 tiles, on both sides of an aisle one tile wide.
static func crates(r) -> int: return maxi(((r.w - 1) / 2) * (r.h / 2), (r.w / 2) * ((r.h - 1) / 2))
## How much of a pig is of one breed: 1 for a pure pig, a half for a cross.
static func share(p, breed: String) -> float: return (0.5 if p.breed == breed else 0.0) + (0.5 if p.breed2 == breed else 0.0)
## What a breed brings with it: its size, the room it takes and its own strengths. A cross has half of each parent's.
static var _traits := {}
static func nature(p) -> Dictionary:
	if not _traits.has(p.breed): _traits[p.breed] = {}
	var row: Dictionary = _traits[p.breed]
	if not row.has(p.breed2):
		var a = D.BREEDS[p.breed]; var b = D.BREEDS[p.breed2]; var out := {"size": (a.get("size", 1.0) + b.get("size", 1.0)) / 2.0, "place": (place_of(p.breed) + place_of(p.breed2)) / 2.0}
		for q in [a, b]:
			for k in q.get("gift", {}): out[k] = out.get(k, 0.0) + q.gift[k] / 2.0
		row[p.breed2] = out
	return row[p.breed2]
static func gift(p, what: String) -> float: return nature(p).get(what, 0.0)
static func bulk(p) -> float: return nature(p).size
## The room a pure pig needs. Large Whites are calm in a crowd, and small breeds take up less.
static func place_of(breed: String) -> float: var q = D.BREEDS[breed]; return q.get("place", pow(q.get("size", 1.0), 0.67))
static func place(p) -> float: return nature(p).place
## How much of its feed a pig still needs from you: some breeds graze, or eat fallen fruit in autumn.
func _from_you(p, r) -> float:
	var g := nature(p); var n := 1.0
	if g.has("graze"): n -= g.graze * (1.0 if r == null or not r.kind in D.BARN else 0.42)
	if g.has("orchard") and season() == 2: n *= 1.0 - g.orchard
	return n
## Pigs waiting in quarantine have their place in the new pen kept for them.
func room_left(r) -> float: return capacity(r) - (adults_in(r.id) + s.pigs.filter(func(p): return p.back == r.id)).reduce(func(n, p): return n + (place(p) if r.kind in D.GROWERS else 0.0 if p.kind == "pig" and r.kind in D.MUMS else 1.0), 0.0)
func space(r) -> int: return int(maxf(0.0, room_left(r)) + 0.001)
func space_for(r, breed: String) -> int: return int(maxf(0.0, room_left(r)) / (place_of(breed) if r.kind in D.GROWERS else 1.0) + 0.001)
func trough_max(r) -> float: return ceilf(capacity(r) * (1.7 if r.kind in ["grow", "finish"] else 0.6 if r.kind == "nursery" else 2.0)) if r.kind != "mother" and r.kind != "boar" and r.kind != "quarantine" else 5.0
func store_max() -> float:
	var n := 0.0
	for r in rooms_of("feed"): n += r.w * r.h * D.STORE_PER_TILE * ((5.0 if s.mode == "modern" else 2.5) if r.level > 1 else 1.0)
	return n
func muck_in(id: int) -> Array: return s.muck.filter(func(m): return m.room == id)
func dirt(r) -> float: return clampf(_dirt.get(r.id, 0) / (r.w * r.h * 0.5), 0.0, 1.0)

## How far a pig has grown, as the weight a full-size pig would have. real_kg() is what the scales say: small breeds weigh less.
static func weight(p) -> float:
	var a: float = p.age
	for i in range(1, D.GROWTH.size()):
		if a <= D.GROWTH[i][0]:
			return remap(a, D.GROWTH[i - 1][0], D.GROWTH[i][0], D.GROWTH[i - 1][1], D.GROWTH[i][1])
	return D.GROWTH[-1][1]
static func real_kg(p) -> float: return weight(p) * bulk(p)
func show_weight(p) -> float: return real_kg(p) if p.kind == "pig" else (230.0 if p.kind == "sow" else 260.0) * bulk(p) * lerpf(0.65, 1.0, smoothstep(0.7, 1.0, bulk(p)))
func seen_kg(p) -> float: return seen(p) * bulk(p)
## The size of the breed you keep, for texts about weight.
func main_size() -> float: return D.BREEDS[call("main_breed")].get("size", 1.0)
## What your team thinks a pig weighs. In a big barn that is a guess, until cameras do it.
func seen(p) -> float: return weight(p)
func ready(p) -> bool: return p.kind == "pig" and not p.out and not p.mum and p.ill == "" and seen(p) >= D.READY_KG
func stage(p) -> String:
	if p.out: return T("On the run")
	if p.kind == "sow": return {"ready": T("Ready for a father"), "preg": T("Expecting"), "farrow": T("Giving birth"), "nurse": T("Nursing"), "rest": T("Resting")}[p.st]
	if p.kind == "boar": return T("Father pig")
	if p.mum: return T("Piglet")
	var w := weight(p)
	return T("Young pig") if w < 30 else T("Growing") if w < D.READY_KG else T("Ready to sell") if w <= D.HEAVY_KG or gift(p, "lard") >= 0.5 else T("Too heavy")
func breed_name(p) -> String:
	return D.BREEDS[p.breed].name if p.breed == p.breed2 else "%s x %s" % [D.BREEDS[p.breed].name, D.BREEDS[p.breed2].name]
## What the feed does to growth and health. The rules are in feed.gd.
func feed_growth(_p, _r) -> float: return 1.0
func usable() -> float: return s.sacks
func feed_risk(_p, _r) -> float: return 1.0
func growth_rate(p, r) -> float:
	var k: float = feed_growth(p, r); var g := nature(p)
	if k < 1.0 and g.has("rough"): k = lerpf(k, 1.0, g.rough)
	if p.mum and p.has("milk"): k *= 1.0 + p.milk
	if r:
		if p.kind == "pig" and not p.mum: k *= D.DIETS[r.diet].growth
		if g.has("tech") and (r.level > 1 or gear(r, "climate")): k *= 1.0 + g.tech
		if g.has("open") and r.kind == "grow" and r.level == 1: k *= 1.0 + g.open
		if r.level > 2: k *= 1.06
		if r.kind in D.GROWERS: k *= 1.0 - 0.16 * maxf(0.0, r.crowd - 1.0)
		if r.kind in D.BARN: k *= _barn_growth(p, r)
	return k * p.growth * (0.5 + p.hp / 200.0) * (1.0 - p.hunger) * (0.3 if p.ill else 1.0) * (0.9 + 0.2 * p.mood) * (1.04 if p.temper == "greedy" else 1.0) * weather_growth(p, r)

# ---------------------------------------------------------------- the year, weather and temperature
func yday() -> float: return fmod(s.day, D.YEAR)
func year() -> int: return int(s.day / D.YEAR) + 1
func season() -> int: return int(yday() / 90.0)
func month() -> String: return D.MONTHS[int(yday() / 30.0)]
static func climate(d: float) -> float:
	for i in range(1, D.CLIMATE.size()):
		if d <= D.CLIMATE[i][0]: return remap(d, D.CLIMATE[i - 1][0], D.CLIMATE[i][0], D.CLIMATE[i - 1][1], D.CLIMATE[i][1])
	return D.CLIMATE[-1][1]
## Temperature inside a pen, after fans, showers, stoves and straw.
func pen_temp(r) -> float:
	var t: float = s.temp
	if r == null: return t
	if _warm[0] == r.id: return _warm[1]
	if gear(r, "climate"): return clampf(t, 17.0, 21.0) if not r.kind in D.BARN else _barn_temp(r)
	if r.level > 1: t = lerpf(t, 19.0, 0.5)
	if t > 22.0: return maxf(21.0, t - (8.0 if has_item(r, "fan") else 0.0) - (6.0 if has_item(r, "shower") else 0.0))
	if t < 16.0: return minf(16.0, t + (10.0 if has_item(r, "stove") else 0.0) + (4.0 if has_item(r, "straw") else 0.0))
	return t
func comfort(p) -> Vector2:
	var kind: String = "baby" if p.mum else p.kind; var key: String = kind + p.breed + p.breed2
	if not _like.has(key):
		var c: Array = D.COMFORT[kind]; var a = D.BREEDS[p.breed]; var b = D.BREEDS[p.breed2]
		_like[key] = Vector2(c[0] + (a.cold + b.cold) / 2.0, c[1] + (a.heat + b.heat) / 2.0)
	return _like[key]
## Degrees outside the comfortable range: above zero is too hot, below zero is too cold.
func strain(p, r) -> float:
	if _mild or r == null: return 0.0
	var t := pen_temp(r); var c := comfort(p)
	if t <= c.y and t >= c.x: return 0.0
	if p.mum and gear(r, "lamp"): c.x -= 12.0
	return maxf(0.0, t - c.y) - maxf(0.0, c.x - t)
## A controlled study found pigs in constant heat gained 25% less, which is about 8 degrees over here.
func weather_growth(p, r) -> float:
	var x := strain(p, r)
	return maxf(0.45, 1.0 - 0.03 * x) if x > 0.0 else maxf(0.6, 1.0 + 0.015 * x)
func _tick_year(dt: float) -> void:
	var before: float = s.day; var y := year(); var se := season()
	s.day += dt / D.DAY
	var w = s.weather; w.left -= dt / D.DAY
	if w.left <= 0.0:
		var pool: Array = D.SPELLS[season()].filter(func(k): return k != w.kind or k == "clear")
		if s.day < 60.0: pool = ["clear", "cloud", "rain"]
		w.kind = pool[rng.randi() % pool.size()]; w.left = rng.randf_range(8.0, 13.0) if w.kind in ["storm", "heat", "cold"] else rng.randf_range(12.0, 24.0)
		_say("weather", {"kind": w.kind})
		if w.kind == "storm":
			_storm()
			for r in s.rooms: if r.kind in D.GATED: r.gate = maxf(0.0 if r.gate < 0.3 else 0.12, r.gate - (0.15 if gear(r, "latch") else 0.4))
	s.temp = move_toward(s.temp, climate(yday()) + D.WEATHER[w.kind].temp, dt * 0.6)
	if season() != se: _say("season", {"season": season()})
	if year() != y:
		var was: Dictionary = s.year; s.year = s.stats.duplicate()
		var made := {"year": y}
		for k in ["sold", "born", "lost", "earned", "spent", "escaped", "caught", "fever"]: made[k] = s.stats[k] - was.get(k, 0)
		_say("year", made)
	# Festivals: the order arrives, the festival starts, the festival ends.
	var a := fmod(before, D.YEAR); var b := yday()
	for f in D.FESTIVALS:
		if _passed(a, b, f.from - f.lead):
			var places := 0
			for r in growers(): places += capacity(r)
			var want := clampi(roundi(places * f.share), 4, 40)
			s.order = {"id": f.id, "want": want, "got": 0, "bonus": want * f.bonus, "due": s.day - b + f.to}
			_tip("order"); _say("order", {"name": f.name, "want": want, "bonus": s.order.bonus, "days": f.to - b})
		if _passed(a, b, f.from):
			_say("festival", {"id": f.id, "name": f.name, "text": f.text})
			if f.id == "spring": _bang()
	if s.order and s.day > s.order.due:
		_say("order_missed", {"got": s.order.got, "want": s.order.want}); s.order = {}
	if s.cabbage < D.CABBAGES: s.cabbage = minf(D.CABBAGES, s.cabbage + dt / 15.0)
static func _passed(a: float, b: float, at: float) -> bool: return a < at and b >= at if b >= a else at > a or at <= b
func festival() -> Dictionary:
	for f in D.FESTIVALS: if yday() >= f.from and yday() <= f.to: return f
	return {}
func fest(id: String) -> Dictionary:
	for f in D.FESTIVALS: if f.id == id: return f
	return {}
## The price climbs in the 12 days before a festival, and dips for a while after the Spring Festival.
static func festival_pull(d: float) -> float:
	var n := 1.0
	for f in D.FESTIVALS:
		if d >= f.from - 12.0 and d <= f.to + 8.0: n += f.boost * minf(1.0, minf((d - f.from + 12.0) / 12.0, (f.to + 8.0 - d) / 8.0))
	if d < 24.0 or d > 356.0: n -= 0.10
	return n
func seconds_to_ready(p) -> float:
	if weight(p) >= D.READY_KG: return 0.0
	var rate := growth_rate(p, room(p.room))
	return INF if rate < 0.02 else (D.PRIME - 65.0 * 20.0 / 55.0 - p.age) * D.DAY / rate
func sow_left(p) -> float:
	var n: float = {"preg": p.get("term", D.GESTATION), "farrow": D.FARROWING, "nurse": D.WEAN, "rest": D.RECOVER}.get(p.st, 0.0)
	return maxf(0.0, (n - p.st_t) * D.DAY)
func price(p) -> int:
	var rep: float = 0.9 + 0.2 * s.rep / 100.0
	var care: float = (0.6 + 0.4 * p.hp / 100.0) * (0.4 if p.ill else 1.0)
	if p.kind != "pig": return int(300.0 * care * rep)
	var w := weight(p)
	var g := nature(p); if w < 32.0: return int(34.0 * (0.5 + w / 36.0) * care * rep * pow(g.size, 0.7))
	var band := 0.72 if w < 90.0 else 0.9 if w < D.READY_KG else 1.0 if w <= D.HEAVY_KG else lerpf(0.86, 1.0, g.get("lard", 0.0))
	if g.has("lard") and w > 115.0: band *= 1.0 + 0.15 * g.lard * minf(1.0, (w - 115.0) / 50.0)
	if g.has("joy"): band *= 1.0 + g.joy * (p.mood - 0.5)
	var kilo: float = lerpf(s.market.price, D.MARKET.base * 1.08, g.get("steady", 0.0)); if g.has("floor"): kilo = maxf(kilo, D.MARKET.base * (0.9 + 0.2 * g.floor))
	return int((w * g.size * kilo * band * p.meat + g.get("bristle", 0.0)) * care * rep * _mark_rate())
## Young pigs, mothers and fathers follow the pork price: dear in a boom, cheap in a bust.
func stock_cost(b: String, base: float) -> int: return int(round(breed_cost(b, base) * (1.0 + D.MARKET.stock * cycle_level())))
func breed_cost(b: String, base: float) -> int: return int(round(base * (1.0 if D.BREEDS[b].local else D.IMPORT) * lerpf(1.0, D.BREEDS[b].meat, 0.5) * pow(D.BREEDS[b].get("size", 1.0), 0.8)))

# ---------------------------------------------------------------- land and paths
const SIDES := [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)]
static func door_of(q: Rect2i, side: int) -> Vector2i:
	match side:
		0: return Vector2i(q.position.x + q.size.x / 2, q.end.y - 1)
		1: return Vector2i(q.position.x, q.position.y + q.size.y / 2)
		2: return Vector2i(q.position.x + q.size.x / 2, q.position.y)
		_: return Vector2i(q.end.x - 1, q.position.y + q.size.y / 2)

func build_cost(kind: String, q: Rect2i) -> int: return D.ROOMS[kind].base + D.ROOMS[kind].tile * q.size.x * q.size.y

func why_not_build(kind: String, q: Rect2i, side: int) -> String:
	if D.ROOMS[kind].has("tech") and not s.tech.has(D.ROOMS[kind].tech): return T("Research %s first") % low(D.TECH[D.ROOMS[kind].tech].name)
	return why_not_here(kind, q, side, build_cost(kind, q))
## Whether a room can stand here, whatever it is that puts it there.
func why_not_here(kind: String, q: Rect2i, side: int, cost: float) -> String:
	var need: Vector2i = D.ROOMS[kind].min
	if not yards().any(func(y): return y.encloses(q)): return _off_land(q)
	if q.size.x < need.x or q.size.y < need.y: return T("Needs at least %d by %d tiles") % [need.x, need.y]
	if q.size.x > 10 or q.size.y > 10: return T("Too big. The limit is 10 by 10 tiles")
	for r in s.rooms:
		if rect(r).intersects(q): return T("Something is already here")
		if q.has_point(Vector2i(r.door[0], r.door[1]) + SIDES[r.side]): return T("This would block the gate of the %s") % D.ROOMS[r.kind].name.to_lower()
	var out: Vector2i = door_of(q, side) + SIDES[side]
	if not on_ground(out) or room_at(out) != null: return T("The gate is blocked. Turn the room")
	if cost > 0.0 and s.money < cost: return T("Not enough money")
	var trial := {"id": -1, "kind": kind, "x": q.position.x, "y": q.position.y, "w": q.size.x, "h": q.size.y, "side": side, "door": [door_of(q, side).x, door_of(q, side).y], "items": []}
	var seen := _reach(_ground(trial))
	for r in s.rooms + [trial]: if not seen.has(Vector2i(r.door[0], r.door[1])): return T("Nobody could walk to every gate")
	return ""

func best_side(kind: String, q: Rect2i) -> int:
	for side in [0, 3, 1, 2]:
		if not why_not_build(kind, q, side).begins_with(T("The gate")): return side
	return 0

func _add_room(kind: String, q: Rect2i, side: int):
	var d := door_of(q, side)
	var r := {"id": _id(), "kind": kind, "x": q.position.x, "y": q.position.y, "w": q.size.x, "h": q.size.y, "side": side, "door": [d.x, d.y], "trough": 0.0, "gate": 1.0, "level": 1, "diet": "normal", "stock": "normal", "crowd": 0.0, "items": [], "germs": 0.02, "dry": 0.0, "walk": s.t, "alarm": 0, "stuck": ""}
	s.rooms.append(r)
	return r

func build(kind: String, q: Rect2i, side: int) -> String:
	var why := why_not_build(kind, q, side)
	if why: return why
	_pay(build_cost(kind, q), "building")
	var r = _add_room(kind, q, side)
	rebuild_nav()
	for w in s.staff: w.path = []; w.goal = null
	if kind == "grow": _done("pen")
	if kind in D.BARN: _done(kind)
	if kind == "mother": _done("mother_pen")
	if kind == "office": _done("office")
	_say("built", {"room": r.id})
	return ""

func remove_room(id: int) -> String:
	var r = room(id)
	if r == null: return T("Already gone")
	if not pigs_in(id).is_empty(): return T("Move or sell the pigs first")
	if r.kind == "feed" and rooms_of("feed").size() == 1: return T("You need one feed store")
	s.money += int(build_cost(r.kind, rect(r)) * 0.5)   # half of the first cost, whatever the level
	s.rooms.erase(r)
	s.muck = s.muck.filter(func(m): return m.room != id)
	s.sacks = minf(s.sacks, store_max())
	for w in s.staff:
		if w.home == id: w.home = 0
	rebuild_nav()
	_say("removed", {"room": id})
	return ""

func why_not_item(kind: String, tile: Vector2i) -> String:
	var r = room_at(tile)
	var it = D.ITEMS[kind]
	if it.has("tech") and not s.tech.has(it.tech): return T("Research %s first") % low(D.TECH[it.tech].name)
	if r == null or not it.rooms.has(r.kind): return T("Goes in: ") + T(", ").join(it.rooms.map(func(k): return D.ROOMS[k].name.to_lower()))
	if kind != "latch":
		if r.items.any(func(i): return i.x == tile.x and i.y == tile.y): return T("This spot is taken")
		if tile == Vector2i(r.door[0], r.door[1]): return T("Keep the gate clear")
	if gear(r, kind) and kind != "plant": return T("This pen already has one")
	if s.money < it.cost: return T("Not enough money")
	return ""
func place_item(kind: String, tile: Vector2i) -> String:
	var why := why_not_item(kind, tile)
	if why: return why
	_pay(D.ITEMS[kind].cost, "building")
	var r = room_at(tile)
	if kind == "latch": tile = Vector2i(r.door[0], r.door[1])   # it goes on the gate, wherever you click
	r.items.append({"kind": kind, "x": tile.x, "y": tile.y})
	_say("item", {"room": r.id})
	return ""

## Puts an item in the first good spot, corners first. Used by the buttons on a pen's own panel.
func fit(kind: String, rid: int) -> String:
	var r = room(rid); var why := T("There is no free spot in this pen")
	if r == null: return why
	var spots := [Vector2i(r.x, r.y), Vector2i(r.x + r.w - 1, r.y), Vector2i(r.x, r.y + r.h - 1), Vector2i(r.x + r.w - 1, r.y + r.h - 1)]
	for x in r.w: for y in r.h: spots.append(Vector2i(r.x + x, r.y + y))
	for t in spots:
		var no := why_not_item(kind, t)
		if no == "": return place_item(kind, t)
		if no.begins_with(T("Not enough")) or no.begins_with(T("This pen already")) or no.begins_with(T("Research %s first").left(3)): return no
	return why
func _tid(t: Vector2i) -> int: return (t.y + 8) * 128 + t.x + 40
## Where people can walk, and where rooms can stand. More land adds to both.
func areas() -> Array: return [Rect2i(0, 0, D.W, D.H + D.LANE)]
func yards() -> Array: return [Rect2i(0, 0, D.W, D.H)]
func on_ground(t: Vector2i) -> bool: return areas().any(func(a): return a.has_point(t))
func _off_land(_q: Rect2i) -> String: return T("That is outside your land")
## Every tile people can walk on, with the room that stands there, if any.
func _ground(more = null) -> Dictionary:
	var m := {}
	for a in areas(): for y in a.size.y: for x in a.size.x: m[a.position + Vector2i(x, y)] = null
	for r in (s.rooms + [more] if more else s.rooms): for y in r.h: for x in r.w: m[Vector2i(r.x + x, r.y + y)] = r
	return m
## Rooms have walls. The only way through is the gate.
static func _joined(a: Vector2i, ra, b: Vector2i, rb) -> bool:
	if ra == null and rb == null or ra != null and rb != null and ra.id == rb.id: return true
	for r in [ra, rb]:
		if r == null: continue
		var inside := Vector2i(r.door[0], r.door[1]); var outside: Vector2i = inside + SIDES[r.side]
		if not ((a == inside and b == outside) or (b == inside and a == outside)): return false
	return true
## Everywhere somebody can walk to from the farm gate.
func _reach(m: Dictionary) -> Dictionary:
	var at := Vector2i(0, D.H + 1); var seen := {at: true}; var todo := [at]
	while todo:
		var a: Vector2i = todo.pop_back(); var ra = m[a]
		for d in SIDES:
			var b: Vector2i = a + d
			if m.has(b) and not seen.has(b) and _joined(a, ra, b, m[b]): seen[b] = true; todo.append(b)
	return seen
func rebuild_nav() -> void:
	nav.clear(); var m := _ground(); const E := Vector2i(1, 0); const S := Vector2i(0, 1); const C := Vector2i(1, 1)
	for a in m: nav.add_point(_tid(a), Vector2(a) + Vector2(0.5, 0.5))
	for a in m:
		var r = m[a]; var id := _tid(a); var e: bool = m.has(a + E); var d: bool = m.has(a + S)
		if e and _joined(a, r, a + E, m[a + E]): nav.connect_points(id, id + 1)
		if d and _joined(a, r, a + S, m[a + S]): nav.connect_points(id, id + 128)
		if r == null and e and d and m.has(a + C) and m[a + E] == null and m[a + S] == null and m[a + C] == null: nav.connect_points(id, id + 129); nav.connect_points(id + 1, id + 128)
## The nearest place on your land.
func _keep_in(p: Vector2, edge := 0.0) -> Vector2:
	var best := p; var far := INF
	for a in areas():
		var q := p.clamp(Vector2(a.position) + Vector2(edge, edge), Vector2(a.end) - Vector2(edge, edge)); var x := q.distance_squared_to(p)
		if x < far: far = x; best = q
	return best
func _tile(p: Vector2) -> Vector2i:
	var t := Vector2i(floori(p.x), floori(p.y)); if nav.has_point(_tid(t)): return t
	var q := _keep_in(p, 0.01); return Vector2i(floori(q.x), floori(q.y))
func find_path(from: Vector2, to: Vector2) -> Array:
	var a := _tile(from); var b := _tile(to)
	if a == b: return [to]
	var pts := Array(nav.get_point_path(_tid(a), _tid(b)))
	if pts.is_empty(): return []
	pts.pop_front()
	if not pts.is_empty(): pts[-1] = to
	# Drop points on straight lines so walkers do not zigzag.
	var out := []
	for i in pts.size():
		if i > 0 and i < pts.size() - 1 and (pts[i] - pts[i - 1]).normalized().is_equal_approx((pts[i + 1] - pts[i]).normalized()): continue
		out.append(pts[i])
	return out

func door_pos(r) -> Vector2: return Vector2(r.door[0] + 0.5, r.door[1] + 0.5)
## Middle of the trough, on the wall opposite the gate.
func trough_pos(r) -> Vector2:
	var c := Vector2(r.x + r.w / 2.0, r.y + r.h / 2.0); var n := Vector2(SIDES[r.side])
	return c - Vector2(n.x * (r.w / 2.0 - 0.4), n.y * (r.h / 2.0 - 0.4))
func trough_len(r) -> float: return (minf(4.0, (r.w if r.side % 2 == 0 else r.h) - 1.2)) if r.kind == "grow" else 1.2
func trough_spot(r, k: float, back := 0.7) -> Vector2:
	var n := Vector2(SIDES[r.side]); var side := Vector2(n.y, n.x).abs()
	return trough_pos(r) + n * back + side * (k - 0.5) * trough_len(r)
func med_spot() -> Vector2:
	var v := rooms_of("vet")
	return Vector2(v[0].x + v[0].w / 2.0, v[0].y + v[0].h / 2.0) if v else D.CHEST
func store_spot() -> Vector2:
	var v := rooms_of("feed")
	return Vector2(v[0].x + v[0].w / 2.0, v[0].y + v[0].h / 2.0)

# ---------------------------------------------------------------- money, goals
func _pay(n: float, what := "other") -> void: s.money -= n; s.stats.spent += n; s.books.out[what] = s.books.out.get(what, 0.0) + n
func _earn(n: float, what := "sales") -> void:
	s.stats.earned += n; s.books["in"][what] = s.books["in"].get(what, 0.0) + n
	if s.tab > 0.0: var owed := minf(s.tab, roundf(n * 0.25)); s.tab -= owed; n -= owed
	if s.loan > 0.0:
		var back := minf(s.loan, roundf(n * 0.15)); s.loan -= back; n -= back
	s.money += n
## A hint the player sees only once per farm.
func _tip(id: String) -> void:
	if s.tips.has(id) or quiet: return
	s.tips[id] = true; _say("tip", {"text": D.TIPS[id]})
func _rep(n: float) -> void: s.rep = clampf(s.rep + n, 0.0, 100.0)
func _done(step: String) -> void:
	s.done[step] = true
	while s.step < steps().size() and s.done.has(steps()[s.step][0]):
		var st = steps()[s.step]
		s.step += 1; s.money += st[3]
		_say("step", {"text": st[1], "reward": st[3]})
func steps() -> Array: return D.STEPS_MODERN if s.mode == "modern" else D.STEPS
func goals() -> Array: return D.GOALS_MODERN if s.mode == "modern" else D.GOALS
func loan_max() -> int: return D.LOANS[mini(s.grade, D.LOANS.size() - 1)]
func borrow(n := 2000) -> String:
	if n > loan_max(): return T("The bank wants to see a bigger farm first")
	if n > loan_room() + 1: return T("Pay some of the current loan back first")
	s.money += n; s.loan += n * 1.1; _say("loan"); return ""
## What the bank would still lend, on top of what you already owe.
func loan_room() -> int: return maxi(0, int(loan_max() - s.loan / 1.1 + 0.5))

# ---------------------------------------------------------------- buying and moving pigs
func _make_pig(kind: String, breed: String, r: int, age: float) -> Dictionary:
	var b = D.BREEDS[breed]
	var used := {}
	for p in s.pigs: used[p.name] = true
	var free := D.PIG_NAMES.filter(func(n): return not used.has(n))
	var nm: String = free[rng.randi() % free.size()] if free else "%s %d" % [D.PIG_NAMES[rng.randi() % D.PIG_NAMES.size()], s.next]
	var temper: String = D.TEMPERS.keys()[rng.randi() % D.TEMPERS.size()]
	return {
		"id": _id(), "name": nm, "kind": kind, "breed": breed, "breed2": breed, "female": kind != "boar" and (kind == "sow" or rng.randf() < 0.5),
		"room": r, "mum": 0, "dam": 0, "sire": 0, "age": age, "hp": 100.0, "hunger": 0.0, "mood": 0.6, "ill": "", "ill_t": 0.0, "safe": s.t + 30.0, "vac": {}, "vac_order": "",
		"growth": b.growth + rng.randf_range(-0.03, 0.03), "eat": b.eat, "litter": b.litter + rng.randf_range(-0.03, 0.03), "meat": b.meat + rng.randf_range(-0.02, 0.02), "hardy": b.hardy,
		"temper": temper, "x": D.TRUCK_STOP.x, "y": D.TRUCK_STOP.y, "dir": 0.0, "path": [], "act": "idle", "act_t": rng.randf() * 3.0, "tx": 0.0, "ty": 0.0,
		"away": false, "sale": 0, "value": 0, "out": false, "out_t": 0.0, "wind": 0.0, "stay": s.t + 60.0,
		"st": "ready", "st_t": 0.0, "parity": 0, "cond": 80.0, "bug": 0.0, "back": 0, "hold": 0.0, "father": {}, "order": {}, "lot": 0, "crate": -1, "hid": false, "eye": fmod(s.next * 0.618034, 1.0) * 2.0 - 1.0, "left": 0, "total": 0, "helped": false, "inbred": false, "rest_t": 0.0,
	}
func buy_pigs(breed: String, half: bool, n: int, rid: int) -> String:
	var r = room(rid)
	if _closed(n): return _closed(n)
	if r == null or not r.kind in D.GROWERS: return T("Choose a growing pen")
	if space_for(r, breed) < n: return T("Only %d places left in that pen") % space_for(r, breed)
	var weaned: bool = r.kind == "nursery"; var cost := stock_cost(breed, D.PRICE_WEANED if weaned else D.PRICE_HALF if half else D.PRICE_YOUNG) * n
	if s.money < cost: return T("Not enough money")
	_pay(cost, "pigs")
	var ids := []
	for i in n:
		var p := _make_pig("pig", breed, rid, rng.randf_range(21, 24) if weaned else rng.randf_range(100, 112) if half else rng.randf_range(58, 68))
		p.away = true; s.pigs.append(p); ids.append(p.id)
	_truck("pigs", {"ids": ids, "n": n}, 2.0)
	_arrived(ids, r, cost)
	_done("pigs")
	return ""
func buy_adult(kind: String, breed: String, rid: int) -> String:
	var r = room(rid)
	if _closed(1): return _closed(1)
	if r == null or not r.kind in (["mother", "breed"] if kind == "sow" else ["boar"]) or space(r) < 1: return T("Build an empty %s first") % (T("mother pen") if kind == "sow" else T("father pen"))
	var cost := stock_cost(breed, D.PRICE_MOTHER if kind == "sow" else D.PRICE_FATHER)
	if s.money < cost: return T("Not enough money")
	_pay(cost, "pigs")
	var p := _make_pig(kind, breed, rid, 260.0)
	p.away = true
	if kind == "sow":
		p.st = "preg"; p.st_t = D.GESTATION - 20.0; p.parity = 1; p.father = _dose(breed, false)
		_done("mother")
	s.pigs.append(p)
	_truck("pigs", {"ids": [p.id]}, 2.0)
	return ""
func keep(id: int) -> String:
	var p = pig(id)
	if p == null or p.kind != "pig" or p.mum or weight(p) < 90.0: return T("Only a nearly grown pig can become a parent")
	if p.ill == "asf": return T("%s has African swine fever and has to stay put") % p.name
	if p.out: return T("Catch %s first") % p.name
	var kind := "mother" if p.female else "boar"
	for r in rooms_of(kind) + (rooms_of("breed") if p.female else []):
		if space(r) > 0:
			p.kind = "sow" if p.female else "boar"; p.st = "ready"; p.cond = 85.0
			_send(p, r.id); _say("kept", {"name": p.name, "kind": p.kind}); return ""
	return T("Build an empty %s first") % D.ROOMS[kind].name.to_lower()
func move_pig(id: int, rid: int) -> String:
	var p = pig(id); var r = room(rid)
	if p == null or r == null or p.kind != "pig" or p.mum or not r.kind in D.GROWERS: return T("That pig cannot go there")
	if p.out: return T("Catch %s first") % p.name
	if p.ill == "asf": return T("%s has African swine fever and has to stay put") % p.name
	if space(r) < 1: return T("That pen is full")
	_send(p, rid); return ""
func _send(p, rid: int) -> void:
	p.room = rid; p.act = "march"; p.wait = 0.0
	p.path = find_path(Vector2(p.x, p.y), _spot_in(room(rid)))
## A group leaves nearest first, two by two, so nobody walks through the pig in front.
func _file_out(list: Array) -> void:
	var by := {}; for p in list: var r = room_at(_tile(Vector2(p.x, p.y))); var k: int = r.id if r else 0; by[k] = by.get(k, []) + [p]
	for k in by:
		var o: Vector2 = door_pos(room(k)) if k else D.TRUCK_STOP; by[k].sort_custom(func(a, b): return Vector2(a.x, a.y).distance_squared_to(o) < Vector2(b.x, b.y).distance_squared_to(o)); var t := 0.0
		for p in by[k]: p.wait = 0.0 if solid else t; t += 0.29 * maxf(0.30, pow(show_weight(p) / 125.0, 0.36))
func _spot_in(r) -> Vector2:
	return Vector2(rng.randf_range(r.x + 0.7, r.x + r.w - 0.7), rng.randf_range(r.y + 0.7, r.y + r.h - 0.7))
func wean(id: int) -> String:
	var sow = pig(id)
	if sow == null or sow.st != "nurse" or sow.st_t < D.WEAN: return T("The piglets still need their mother")
	var pens := rooms_of("grow"); pens.sort_custom(func(a, b): return space(a) > space(b)); pens += rooms_of("nursery").filter(func(q): return space(q) > 0)
	if pens.is_empty() or not pens.any(func(q): return space(q) > 0): return T("No growing pen has room")
	var moved := 0; var kids := litter(sow)
	for p in kids:
		var r = null
		for q in pens:
			if space(q) > 0: r = q; break
		if r == null: break
		p.mum = 0; p.safe = s.t + 20.0; _send(p, r.id); moved += 1
	if moved == kids.size(): sow.st = "rest"; sow.st_t = 0.0
	_done("wean"); _say("weaned", {"n": moved, "left": kids.size() - moved, "name": sow.name})
	return ""
## Sells to the market, or to a buyer you signed a contract with.
func sell(ids: Array, deal = null) -> String:
	var list: Array = s.pigs.filter(func(p): return ids.has(p.id) and not p.mum and not p.sale and not p.away and not p.out and p.ill != "asf" and (p.kind != "sow" or p.st in ["ready", "rest"]))
	if list.is_empty(): return T("Nobody buys a pig with African swine fever") if s.pigs.any(func(p): return ids.has(p.id) and p.ill == "asf") else T("No pigs to sell")
	var truck = null; var way := "plant" if _own_lorry() else "market"
	for t in s.trucks:
		if t.kind == way and t.phase != "out": truck = t
	if truck == null: truck = _truck(way, {}, 0.0)
	for p in list:
		p.plant = way == "plant"
		p.deal = deal.id if deal else 0
		p.value = deal_price(p, deal) if deal else price(p); p.sale = truck.id; p.room = 0; p.act = "march"
		p.path = find_path(Vector2(p.x, p.y), D.TRUCK_STOP + Vector2(1.6, -0.6))
	_file_out(list); return ""

func deal_price(p, d) -> int: return int(real_kg(p) * d.price * (1.0 + gift(p, "deal")) * (0.6 + 0.4 * p.hp / 100.0))
func sack_price() -> float: return 14.0

# ---------------------------------------------------------------- supplies
func order_feed(n: int) -> String:
	var coming := 0.0
	for t in s.trucks:
		if t.kind == "feed": coming += t.n
	n = mini(n, int(store_max() - s.sacks - coming))
	if n < 1: return T("The feed store is full. Build another one")
	var cost := n * sack_price()
	if s.money < cost + 40.0:
		# The mill lets a farmer who is short of cash pay later, so pigs never go hungry over one bad week.
		if s.tab + cost > tab_max(): return T("Not enough money")
		s.tab += cost; s.stats.spent += cost; s.books.out.feed = s.books.out.get("feed", 0.0) + cost; _tip("tab")
	else: _pay(cost, "feed")
	_truck("feed", {"n": n}, D.DELIVERY); _say("ordered", {"n": n})
	return ""
func tab_max() -> float: return 900.0 + 900.0 * s.grade
func buy_meds(n: int) -> String:
	if s.money < n * med_price(): return T("Not enough money")
	_pay(n * med_price(), "care"); s.meds += n; return ""

# ---------------------------------------------------------------- fathers and vaccines
func _dose(breed: String, star: bool) -> Dictionary:
	var b = D.BREEDS[breed]; var k := D.STAR_GAIN if star else 1.0
	return {"id": 0, "breed": breed, "growth": b.growth * k, "litter": b.litter * k, "meat": b.meat * k, "hardy": b.hardy * k, "eat": b.eat, "dam": 0, "sire": 0}
func mate_cost(breed: String, star: bool) -> int: return int(round(breed_cost(breed, D.MATE_PRICE) * (D.STAR if star else 1.0)))
func related(sow, f) -> bool:
	return f.id != 0 and (sow.sire == f.id or f.dam == sow.id or (sow.dam != 0 and sow.dam == f.dam) or (sow.sire != 0 and sow.sire == f.sire))
func order_mate(id: int, father: Dictionary, by_me := true) -> String:
	var sow = pig(id)
	if sow == null or sow.kind != "sow" or sow.st != "ready": return T("She is not ready yet")
	if sow.ill: return T("Cure her first")
	if father.has("own"):
		var b = pig(father.own)
		if b == null or b.kind != "boar": return T("He has gone")
		if s.t < b.rest_t: return T("%s needs a rest") % b.name
		sow.order = {"id": b.id, "breed": b.breed, "growth": b.growth, "litter": b.litter, "meat": b.meat, "hardy": b.hardy, "eat": b.eat, "dam": b.dam, "sire": b.sire}
		b.rest_t = s.t + 60.0
	else:
		var cost := mate_cost(father.breed, father.star)
		if s.money < cost: return T("Not enough money")
		_pay(cost, "pigs"); sow.order = _dose(father.breed, father.star)
	if by_me: request("mate:%d" % id)
	return ""
func jab_cost(tier: String) -> int: return int(D.VACCINES[tier].cost * (0.67 if rooms_of("vet").any(func(r): return r.level > 1) else 1.0))
func order_vaccine(rid: int, tier: String, by_me := true) -> String:
	var v = D.VACCINES[tier]
	if v.vet and rooms_of("vet").is_empty(): return T("Build a vet room first")
	var list := to_vaccinate(rid, tier)
	if list.is_empty(): return T("Everyone here already has this protection")
	if s.money < list.size() * jab_cost(tier): return T("Not enough money")
	_pay(list.size() * jab_cost(tier), "care")
	for p in list: p.vac_order = tier
	if by_me: request("vacc:%d" % rid)
	return ""
func protected(p, ill: String) -> bool: return p.vac.has(ill) and s.t >= p.vac[ill][0] and s.t < p.vac[ill][1]
func to_vaccinate(rid: int, tier: String) -> Array:
	return pigs_in(rid).filter(func(p): return p.vac_order == "" and not p.away and not p.out and D.VACCINES[tier].covers.any(func(i): return not p.vac.has(i) or p.vac[i][1] < s.t + 60.0))
func _vaccinate(p) -> void:
	var v = D.VACCINES[p.vac_order]
	for i in v.covers: p.vac[i] = [s.t + D.VACCINE_DELAY, maxf(s.t + v.last, p.vac[i][1] if p.vac.has(i) else 0.0)]
	p.vac_order = ""
	_done("vaccine")

# ---------------------------------------------------------------- people
func _new_applicants() -> void:
	s.applicants = []; s.app_t = 100.0
	var used: Array = s.staff.map(func(w): return w.name)
	var names := D.STAFF_NAMES.filter(func(n): return not used.has(n))
	for i in 3:
		if names.is_empty(): break
		var nm = names.pop_at(rng.randi() % names.size())
		var a := {"name": nm, "feed": rng.randf_range(0.7, 1.3), "clean": rng.randf_range(0.7, 1.3), "care": rng.randf_range(0.7, 1.3), "quirk": D.QUIRKS.keys()[rng.randi() % D.QUIRKS.size()]}
		a.wage = int(roundf(9.0 + (a.feed + a.clean + a.care) * 4.5))
		s.applicants.append(a)
func hire(i: int) -> String:
	if i < 0 or i >= s.applicants.size(): return T("They have left")
	if _closed(): return _closed()
	var a = s.applicants[i]
	if s.money < a.wage * 3: return T("Not enough money")
	_pay(a.wage * 3, "wages")
	s.applicants.remove_at(i)
	var w = a.duplicate()
	w.merge({"id": _id(), "you": false, "moving": false, "energy": 1.0, "x": 0.5, "y": 21.5, "dir": 0.0, "path": [], "goal": null, "job": null, "queue": [], "home": 0, "carry": "", "load": 0.0, "held": false, "rest": false, "pause": 0.0, "role": "", "busy": 0.0})
	s.staff.append(w); _contact("visitor")
	_done("hire"); _say("hired", {"id": w.id, "name": w.name, "quirk": w.quirk})
	return ""
func fire(id: int) -> String:
	var w = person(id)
	if w == null or w.you: return T("You cannot fire yourself")
	_drop_job(w); s.staff.erase(w); _say("fired", {"name": w.name})
	return ""
func lift(id: int) -> void:
	var w = person(id)
	if w: _drop_job(w); w.held = true; w.path = []; w.goal = null; w.rest = false
func put_down(id: int, at: Vector2) -> void:
	var w = person(id)
	if w == null: return
	var t := _tile(at); w.held = false; at = _keep_in(at, 0.3); w.x = at.x; w.y = at.y
	var r = room_at(t)
	w.home = r.id if r else 0
	if w.you and r:
		w.queue = []
		for n in open_jobs():
			if n.room == r.id: w.queue.append(n.key)
	if r and r.kind == "staff": w.rest = true
## The player clicked a job. You do it yourself, unless a helper already has it.
func request(key: String) -> String:
	if claimed.has(key): return T("%s is on it") % person(claimed[key]).name
	var me = s.staff[0]
	if me.queue.has(key): return T("Already on your list")
	_scan()
	if _find_need(key) == null: return T("Nothing to do here right now")
	me.queue.append(key)
	return ""

# ---------------------------------------------------------------- what needs doing
func needs() -> Array: return _needs
func open_jobs() -> Array: _scan(); return _needs.filter(func(n): return n.job and not n.early)
## "early" work is not urgent yet and shows no sign. People with nothing better to do take it, so nobody stands about.
func _need(kind: String, key: String, r, id: int, urgency: float, job := true, early := false) -> void:
	_needs.append({"kind": kind, "key": key, "room": r.id, "id": id, "urgency": urgency, "job": job, "early": early})
func _scan() -> void:
	_needs = []
	_index()
	for r in s.rooms:
		if r.kind in D.BARN: _scan_barn(r); continue
		if not r.kind in ["grow", "mother", "boar", "quarantine"]: continue
		var here: Array = _by.get(r.id, []); var wait: bool = r.kind == "quarantine"
		if r.kind in D.GATED and r.gate < 0.35: _tip("gate"); _need("mend", "mend:%d" % r.id, r, 0, 130.0 if r.gate <= 0.0 else 40.0)
		elif r.kind in D.GATED and r.gate < 0.7: _need("mend", "mend:%d" % r.id, r, 0, 12.0, true, true)
		if here.is_empty() and _dirt.get(r.id, 0) < 3: continue
		var worst := 0.0
		for p in here: var x := strain(p, r); worst = x if absf(x) > absf(worst) else worst
		if wait: pass
		elif worst > 3.5: _need("hot", "hot:%d" % r.id, r, 0, 4.0, false); _tip("hot")
		elif worst < -3.5: _need("cold", "cold:%d" % r.id, r, 0, 4.0, false); _tip("cold")
		var full := r.trough / trough_max(r) as float
		var self_fed: bool = gear(r, "line") and full > 0.1; var piles: int = _dirt.get(r.id, 0)
		if full < 0.8 and not self_fed and not wait and here.any(func(p): return not p.mum): _need("feed", "feed:%d" % r.id, r, 0, 90.0 if full < 0.05 else 55.0 if full < 0.4 else 24.0 * (1.0 - full), true, full >= 0.4)
		var tidy := _tidy(r); var limit := 0.08 if tidy else 0.3   # tidying up before a visit
		if dirt(r) > limit or (piles > 0 and not gear(r, "robot")):
			_need("clean", "clean:%d" % r.id, r, 0, (38.0 if tidy else 28.0) + 40.0 * dirt(r) if dirt(r) > limit else 6.0 + 20.0 * dirt(r), true, dirt(r) <= limit)
			if piles >= 5: _need("clean", "clean:%d:2" % r.id, r, 0, 20.0 + 30.0 * dirt(r), true, true)   # a second pair of hands
		var ready_n := 0; var vacc := false
		for p in here:
			if p.ill == "asf": _need("isolate", "isolate:%d" % p.id, r, p.id, 170.0)
			elif p.ill: _need("treat", "treat:%d" % p.id, r, p.id, 70.0 + (100.0 - p.hp) * 0.3)
			if p.vac_order: vacc = true
			if ready(p) and not wait: ready_n += 1
			if p.kind == "sow":
				if p.st == "farrow" and not p.helped and p.stuck.is_empty(): _need("birth", "birth:%d" % p.id, r, p.id, 120.0)
				if p.st == "ready" and p.order: _need("mate", "mate:%d" % p.id, r, p.id, 45.0)
				elif p.st == "ready" and not p.ill: _need("heat", "heat:%d" % p.id, r, p.id, 10.0, false)
				if p.st == "nurse" and p.st_t >= D.WEAN: _need("wean", "wean:%d" % p.id, r, p.id, 10.0, false)
		if vacc: _need("vacc", "vacc:%d" % r.id, r, 0, 40.0)
		if ready_n: _need("ready", "ready:%d" % r.id, r, ready_n, 5.0, false)
	for p in s.pigs:
		if p.out and room(p.room): _need("catch", "catch:%d" % p.id, room(p.room), p.id, 100.0)
func _find_need(key: String):
	for n in _needs:
		if n.key == key: return n
	return null

# ---------------------------------------------------------------- time
func tick(dt: float) -> void:
	while dt > 0.0:
		var step := minf(dt, max_step); dt -= step; _tick(step)

func _tick(dt: float) -> void:
	s.t += dt
	_tick_year(dt)
	_tick_trucks(dt)
	_index()
	for r in s.rooms:
		if not (r.kind in D.PENS or r.kind == "quarantine"): continue
		# Pens are worked out ten times a second, each at its own moment, which is plenty and keeps big farms smooth.
		var wait: float = _acc.get(r.id, -0.016 * (r.id % 6)) + dt
		if wait < 0.099: _acc[r.id] = wait; continue
		_acc[r.id] = 0.0; _tick_pen(r, wait, false)
	_beat += 1; _called.clear(); _leaving.clear()
	for t in s.trucks: if t.phase in ["in", "wait"]: _called[t.id] = true
	for p in s.pigs:
		if not p.away: _tick_body(p, dt)
	if solid: bodies.apart(self, dt)
	_tick_care(dt)
	s.pigs = s.pigs.filter(func(p): return not p.has("gone"))
	_needs_t -= dt
	if _needs_t <= 0.0: _needs_t = 0.25; _scan()
	for w in s.staff: _tick_person(w, dt)
	_tick_market(dt)
	_tick_business(dt)
	s.app_t -= dt
	if s.app_t <= 0.0: _new_applicants()
	if s.t > 60.0 and s.loan <= 0.0 and s.money < 280.0 and (s.sacks < 8.0 or (s.meds < 1 and s.money < D.MED_PRICE * 3)): _tip("broke")
	elif s.sacks < 8.0 and s.t > 60.0 and not s.trucks.any(func(t): return t.kind == "feed"): _tip("hungry")
	_neighbour()
	s.radio_t -= dt
	if s.radio_t <= 0.0:
		s.radio_t = rng.randf_range(70, 120); _say("radio", {"text": D.RADIO[rng.randi() % D.RADIO.size()]})

func _tick_business(_dt: float) -> void: pass
## Filled in by barns.gd: the modern farm.
func _scan_barn(_r) -> void: pass
func _storm() -> void: pass
func _barn_growth(_p, _r) -> float: return 1.0
func _barn_temp(_r) -> float: return 19.0
func _barn_risk(_p, _r) -> float: return 1.0
func _barn_ate(_r, _here: Array, _kg: float) -> void: pass
func _eats(_r) -> float: return 1.0
func _arrived(_ids: Array, _r, _cost: float) -> void: pass
func _blocked(_p, _r, _ill: String) -> bool: return false
func _cure(_p) -> bool: return true
func med_price() -> int: return D.MED_PRICE
func _show_ill(p) -> void: _say("ill", {"id": p.id, "name": p.name, "ill": D.ILLS[p.ill].name})
func _bounds(_p, r) -> Rect2: return Rect2(r.x, r.y, r.w, r.h)
func _face(_p, r) -> float: return atan2(-SIDES[r.side].x, -SIDES[r.side].y)
func _work_more(_w, _r, _p, _dt: float, _speed: float) -> bool: return true
func _haste() -> float: return 1.0
## Filled in by hygiene.gd: showers, clean clothes, and people who still have to wait at the gate.
func _washing(_w, _dt: float, _speed: float) -> bool: return false
func _stay(_w, _n: Dictionary) -> float: return 0.0
func showers_on() -> bool: return true
func _while_away() -> void: pass
## Filled in by care.gd: outbreaks, the inspector and the village.
func _tick_care(_dt: float) -> void: pass
func _mark_rate() -> float: return 1.0
func _scarce(_secs := 0.0) -> float: return 1.0
func _closed(_pigs := 0) -> String: return ""
func _contact(_way: String, _ids := []) -> void: pass
func _quarantine(_ids: Array) -> void: pass
func _tidy(_r) -> bool: return false
func _tire() -> float: return 1.0
func _job_done(_w) -> void: pass
func _brought_home(_p) -> bool: return false
func _isolate(_w, _p, _dt: float, _speed: float) -> bool: return true
func fenced() -> bool: return false

## The way back for a farm with no feed, no cash and no loan left: the neighbour helps, and the village talks about it.
func _neighbour() -> void:
	if _mild or s.loan <= 0.0 or s.t < s.aid or not s.trucks.is_empty() or _closed(): return
	if s.pigs.is_empty():
		var pens := rooms_of("grow").filter(func(r): return space(r) >= 3)
		if pens.is_empty() or s.money >= stock_cost(s.breed, D.PRICE_YOUNG) * 3: return
		var keep: float = s.money; s.money = 1e6; var spent: float = s.stats.spent; buy_pigs(s.breed, true, 3, pens[0].id); s.money = keep; s.stats.spent = spent
		s.aid = s.t + D.AID_WAIT; _rep(-2.0); _say("aid", {"kind": "pigs", "n": 3})
	elif s.sacks < 1.0 and s.money < sack_price() * 10 and s.tab + sack_price() * 10 > tab_max():
		var n := clampi(10 + s.pigs.size(), 15, 40); _truck("feed", {"n": n, "mix": {"bran": 1.0}}, 4.0)
		s.aid = s.t + D.AID_WAIT; _rep(-2.0); _say("aid", {"kind": "feed", "n": n})
	elif s.meds < 1 and s.money < D.MED_PRICE * 2 and s.pigs.filter(func(p): return p.ill != "" and p.ill != "asf").size() >= 3:
		s.meds += 5; s.aid = s.t + D.AID_WAIT; _rep(-2.0); _say("aid", {"kind": "meds", "n": 5})

func _index() -> void:
	_by.clear(); _dirt.clear(); _kids.clear()
	for p in s.pigs:
		if p.mum: _kids[p.mum] = _kids.get(p.mum, 0) + 1
		if p.away or p.out or not p.room: continue
		if _by.has(p.room): _by[p.room].append(p)
		else: _by[p.room] = [p]
	for m in s.muck: _dirt[m.room] = _dirt.get(m.room, 0) + 1

func _tick_market(dt: float) -> void:
	var m = s.market
	m.t += dt
	if m.t >= D.MARKET.step:
		m.t -= D.MARKET.step
		m.phase += D.MARKET.step / D.DAY / m.len
		if m.phase >= 1.0: m.phase -= 1.0; m.len = rng.randf_range(D.MARKET.cycle[0], D.MARKET.cycle[1]); m.news = -1
		_price_now()
		var stage_now := _cycle_stage()
		if stage_now != m.news: m.news = stage_now; _say("news", {"text": D.CYCLE[stage_now][2], "word": D.CYCLE[stage_now][1]})
func _price_now(in_play := true) -> void:
	var m = s.market
	m.wob = m.wob * 0.85 + rng.randf_range(-0.045, 0.045)
	m.price = clampf(D.MARKET.base * (1.0 + D.MARKET.swing * cycle_level()) * (festival_pull(yday()) * _scarce() if in_play else 1.0) + m.wob, D.MARKET.low, D.MARKET.high)
	m.hist.append(m.price)
	if m.hist.size() > D.MARKET.keep: m.hist.pop_front()
## From -1 at the bottom of a bust to 1 at the top of a boom.
func cycle_level() -> float: return -cos(s.market.phase * TAU)
func _cycle_stage() -> int:
	var at := D.CYCLE.size() - 1
	for i in D.CYCLE.size(): if s.market.phase >= D.CYCLE[i][0]: at = i
	return at
func market_word() -> String: return T("Festival rush") if festival_pull(yday()) > 1.08 else T("Scarce") if _scarce() > 1.06 else D.CYCLE[_cycle_stage()][1]

## Food, dirt, health, growth and births for one pen.
func _tick_pen(r, dt: float, away: bool) -> void:
	var here: Array = _by.get(r.id, [])
	if here.is_empty(): r.crowd = 0.0; return
	var want := 0.0; var full := 0.0; _warm[0] = 0; _warm[1] = pen_temp(r); _warm[0] = r.id
	for p in here:
		if not p.mum: full += place(p)
		if away and _settled(p): continue                # the neighbour feeds those who only wait for you
		var x := strain(p, r); var bite := maxf(0.6, 1.0 - 0.02 * x) if x > 0.0 else minf(1.5, 1.0 - 0.03 * x)   # less in heat, more in cold
		if p.kind == "pig": want += 0.0 if p.mum else 0.12 * pow(real_kg(p), 0.68) * p.eat * D.DIETS[r.diet].eat * _from_you(p, r) * bite * (1.08 if p.temper == "greedy" else 1.0)
		else: want += (6.2 if p.st == "nurse" else 2.6) * pow(bulk(p), 0.68) * _from_you(p, r) * bite
	want *= dt / D.DAY / D.SACK_KG; r.crowd = full / base_capacity(r) if r.kind in D.GROWERS else 0.0
	var barn: bool = r.kind in D.BARN
	if barn: want *= _eats(r)
	var roomy: float = (0.12 if r.crowd <= 0.72 else (1.0 - r.crowd) * 0.43 if r.crowd < 1.0 else (1.0 - r.crowd) * 0.55) if r.kind in D.GROWERS else 0.0; var press := clampf(1.0 + (r.crowd - 1.0) * 1.2, 0.75, 1.5) if r.kind in D.GROWERS else 1.0
	if gear(r, "line") and not away and r.trough < trough_max(r) * 0.6: r.line_on = true
	if r.get("line_on", false):
		var flow := minf(minf(dt * (2.0 if not barn else 8.0), s.sacks), trough_max(r) - r.trough); r.trough += flow; s.sacks -= flow
		if flow <= 0.0001: r.line_on = false
	if gear(r, "robot") and not away: _tick_bot(r, dt)
	var fed: bool = r.trough >= want
	r.trough = maxf(0.0, r.trough - want)
	if barn and fed: _barn_ate(r, here, want * D.SACK_KG)
	var filth := dirt(r); var foul := 1.0 + 5.0 * pow(maxf(0.0, filth - 0.3) / 0.7, 2)
	var straw := has_item(r, "straw"); var ball := has_item(r, "ball"); var shower := has_item(r, "shower"); var lamp := gear(r, "lamp"); var suite: bool = (r.kind == "mother" and r.level > 1) or r.kind == "farrow"; var camera: bool = s.tech.has("camera")
	var sick := 0.0
	for p in here:
		if p.ill: sick += D.ILLS[p.ill].spread
	var songs: bool = s.staff.any(func(w): return w.quirk == "sings" and room_at(_tile(Vector2(w.x, w.y))) == r)
	if r.kind in D.GATED and not away: _tick_gate(r, here, dt)
	for p in here:
		if p.has("gone"): continue
		var baby: bool = p.mum != 0
		var x := strain(p, r); var bad := absf(x)
		p.hunger = clampf(p.hunger + (-dt / 12.0 if fed or baby else dt / 80.0), 0.0, 1.0)
		var mood: float = 0.6 + roomy + (0.15 if ball else 0.0) + (0.08 if straw else 0.0) + (0.15 if shower else 0.0) + (0.15 if songs else 0.0) - p.hunger * 0.5 - filth * 0.35 - (0.3 if p.ill else 0.0) - minf(0.4, bad * 0.03)
		p.mood = move_toward(p.mood, clampf(mood, 0.0, 1.0), dt * 0.05)
		if not away and not barn and rng.randf() < dt * clampf(show_weight(p) / 80.0, 0.12, 1.3) / 200.0 * (2.5 if p.ill == "dysentery" else 1.0) * (0.6 if shower else 1.0) * (0.65 if r.kind == "grow" and r.level > 1 else 1.0) and p.act != "march":
			if _dirt.get(r.id, 0) < r.w * r.h * 0.6: s.muck.append({"id": _id(), "room": r.id, "x": p.x, "y": p.y, "r": rng.randf() * TAU})
		if p.ill:
			p.ill_t += dt
			if not away:
				p.hp -= D.ILLS[p.ill].drain * dt * (0.5 if camera else 1.0) * (0.6 if p.kind != "pig" else 1.0) / lerpf(1.0, p.hardy, 0.6)
				if p.hp <= 0.0: _lose(p); continue
		else:
			p.hp = move_toward(p.hp, 100.0 - 55.0 * p.hunger - 35.0 * maxf(0.0, filth - 0.5) - minf(25.0, 2.5 * maxf(0.0, bad - 4.0)), 0.32 * dt)
			var risk: float = (0.00042 * foul + minf(sick, 4.0) * 0.0007) * (1.0 + p.hunger) * (0.5 if baby else 1.0) * (0.8 if straw else 1.0) * (1.0 + minf(1.0, 0.07 * bad)) * (0.6 if camera else 1.0) * feed_risk(p, r) * press / p.hardy
			if barn: risk *= _barn_risk(p, r)
			if not away and s.t > p.safe and rng.randf() < risk * dt: _fall_ill(p, filth)
		if p.kind == "sow": _tick_sow(p, r, dt, away)
		elif p.kind == "pig":
			var top := (30.0 if baby else D.PRIME) if away else (34.0 if baby else D.MAX_AGE)
			if p.age < top: p.age = minf(top, p.age + dt / D.DAY * growth_rate(p, r))
			if baby and not away and p.age < D.WEAN and rng.randf() < dt * 0.0011 * (1.0 - p.get("minded", 0.0)) * (0.35 if lamp else 1.0 if r.kind != "breed" else 3.0) * (0.5 if suite else 1.0) * (2.0 if filth > 0.5 else 1.0) * (1.0 + 0.25 * maxf(0.0, -x)): _lose(p, true)
		p.rad = radius(p)
	_warm[0] = 0

func _fall_ill(p, filth: float) -> void:
	# Each disease comes the way it does on a real farm.
	var pool := ["prrs", "prrs", "pneumonia", "dysentery"]; var r = room(p.room); var baby: bool = p.mum != 0
	if filth > 0.45: pool += ["dysentery", "dysentery", "dysentery"]                                  # muck
	if r and r.kind in D.GROWERS and r.crowd > 1.0: pool += ["pneumonia", "pneumonia", "pneumonia"]      # crowded, stuffy pens
	if p.kind != "pig" or p.age >= 84.0: pool += ["erysipelas", "erysipelas"]                         # from about 12 weeks
	elif not baby: pool += ["edema", "edema"] + (["edema", "edema"] if p.temper == "greedy" else [])  # soon after weaning, the best eaters first
	var ill: String = pool[rng.randi() % pool.size()]
	if protected(p, ill) or _blocked(p, r, ill): return
	if ill == "prrs" and gift(p, "prrs") > 0.0 and rng.randf() < gift(p, "prrs"): return
	_catch(p, ill)
## Every illness starts here. spread.gd also writes down where it came from.
func _catch(p, ill: String, _src := {}) -> void: p.ill = ill; p.ill_t = 0.0; _show_ill(p)
func _lose(p, piglet := false) -> void:
	p.gone = true; s.stats.lost += 1; _rep(-0.5 if piglet or p.mum else -1.0 if p.ill == "asf" else -3.0)
	if p.kind == "sow":
		for k in litter(p): k.gone = true
	_say("lost", {"name": p.name, "piglet": piglet or p.mum != 0, "x": p.x, "y": p.y})

func expected_litter(sow, f) -> float:
	var parity: float = [0.9, 1.0, 1.05, 1.08, 1.08, 1.02, 0.94, 0.84, 0.72][mini(sow.parity, 8)]
	var n: float = 9.6 * (sow.litter * 0.8 + f.litter * 0.2) * parity * (0.7 + 0.3 * sow.cond / 100.0) * (1.05 if sow.breed != sow.breed2 else 1.0)
	var r = room(sow.room)
	if r and r.kind == "mother" and r.level > 1: n *= 1.08
	if s.tech.has("genes"): n *= 1.06
	return n * (0.55 if related(sow, f) else 1.0) * f.get("cool", 1.0)
const HANDS := 1.35              # seconds a newborn spends in the helper's hands
## Nothing more happens to this one until the player is back.
func _settled(p) -> bool:
	if p.kind == "pig": return p.age >= (30.0 if p.mum else D.PRIME)
	return p.kind == "boar" or p.st == "ready" or (p.st == "nurse" and p.st_t > 45.0)
func _tick_sow(p, r, dt: float, away: bool) -> void:
	p.cond = clampf(p.cond + dt * ((-0.18 if p.st == "nurse" else 0.07) - p.hunger * 0.3 - 0.1 * dirt(r) - minf(0.12, 0.012 * absf(strain(p, r))) + (0.04 if has_item(r, "straw") else 0.0)), 15.0, 100.0)
	if p.st == "ready": return
	p.st_t += dt / D.DAY * (0.5 if p.st == "preg" and p.hunger > 0.6 else 1.0)
	if p.st == "preg" and p.st_t >= p.get("term", D.GESTATION):
		p.st = "farrow"; p.st_t = 0.0; p.helped = away or r.level > 2; p.inbred = related(p, p.father)
		p.total = clampi(roundi(expected_litter(p, p.father) + rng.randf_range(-1.6, 1.6)), 3, 20); p.left = p.total; p.parity += 1
		_say("farrow", {"id": p.id, "name": p.name})
	elif p.st == "farrow":
		var due: int = p.total - int(clampf((p.st_t - 0.6) / (D.FARROWING - 0.8), 0.0, 1.0) * p.total)
		while p.left > due: _birth(p)
		if p.st_t >= D.FARROWING:
			while p.left > 0: _birth(p)
			p.st = "nurse"; p.st_t = 0.0; _say("litter", {"id": p.id, "name": p.name, "n": litter(p).size()})
	elif p.st == "nurse":
		if not _kids.has(p.id): p.st = "rest"; p.st_t = 0.0
	elif p.st == "rest" and p.st_t >= D.RECOVER * (1.0 - gift(p, "rest")): p.st = "ready"; p.st_t = 0.0
func _birth(sow, hands = null) -> void:
	sow.left -= 1
	if rng.randf() < (0.0 if sow.helped else 0.16 * (1.0 - gift(sow, "careful"))): s.stats.lost += 1; return
	var f = sow.father; var m = f.mum if f.get("mum") is Dictionary else sow       # with embryo transfer the piglets are another mother's
	if not m.has("breed2"): m.breed2 = m.breed       # embryos frozen in an older version
	var k := _make_pig("pig", m.breed if rng.randf() < 0.5 else f.breed, sow.room, 0.0)
	k.breed2 = f.breed if k.breed == m.breed else m.breed
	for g in ["growth", "litter", "meat", "hardy", "eat"]: k[g] = clampf((m[g] + f[g]) / 2.0 + rng.randf_range(-0.03, 0.03), 0.6, 2.2)
	if m.breed != f.breed: k.growth *= 1.06 + maxf(gift(m, "hybrid"), D.BREEDS[f.breed].get("gift", {}).get("hybrid", 0.0)); k.hardy *= 1.12
	var from: Dictionary = D.BREEDS[f.breed].get("gift", {}); for g in ["growth", "meat", "eat"]: if from.has("sire_" + g): k[g] *= 1.0 + from["sire_" + g]
	if gift(sow, "milk") > 0.0: k.milk = gift(sow, "milk")
	if gift(sow, "careful") > 0.0: k.minded = gift(sow, "careful")
	if s.tech.has("genes"): k.growth *= 1.06
	if sow.inbred: k.growth *= 0.88; k.hardy *= 0.75
	k.mum = sow.id; k.dam = m.id; k.sire = f.id; k.crate = sow.crate
	var back := Body.fwd(sow) * (Body.of(self, sow).y - 0.16); k.x = sow.x + back.x + rng.randf_range(-0.08, 0.08); k.y = sow.y + back.y + rng.randf_range(-0.08, 0.08); k.dir = sow.dir + PI; k.act_t = 1.2
	for i in sow.vac:
		if protected(sow, i): k.vac[i] = [s.t, s.t + 180.0]
	if hands:       # dried off in the helper's hands, then laid at the belly
		var side := Vector2(cos(sow.dir), -sin(sow.dir)); k.hands = hands.id; k.hands_t = s.t + HANDS; k.x = sow.x + side.x * 0.5 - Body.fwd(sow).x * 0.2; k.y = sow.y + side.y * 0.5 - Body.fwd(sow).y * 0.2; k.still = s.t + HANDS; k.act_t = HANDS
	s.pigs.append(k); s.stats.born += 1
	_say("born", {"x": k.x, "y": k.y})

## A small robot that drives to the nearest muck and clears it.
func _tick_bot(r, dt: float) -> void:
	if not r.has("bot"): r.bot = {"x": r.x + 0.6, "y": r.y + 0.6, "dir": 0.0}
	if not _dirt.has(r.id): return
	var b = r.bot; var m = null; var near := 1.0e9
	for q in s.muck:
		if q.room == r.id:
			var d := Vector2(q.x - b.x, q.y - b.y).length_squared()
			if d < near: near = d; m = q
	if m == null: return
	var to := Vector2(m.x - b.x, m.y - b.y)
	if to.length() < 0.15: s.muck.erase(m); _scooped(); return
	b.dir = lerp_angle(b.dir, atan2(to.x, to.y), minf(1.0, dt * 6.0)); to = to.normalized() * minf(to.length(), dt * 1.1); b.x += to.x; b.y += to.y
func _scooped() -> void:
	if not rooms_of("biogas").is_empty(): s.money += 4.0; s.books["in"].biogas = s.books["in"].get("biogas", 0.0) + 4.0

# ---------------------------------------------------------------- pigs moving about
func radius(p) -> float: return 0.13 + 0.0019 * show_weight(p)

# ---------------------------------------------------------------- gates, escapes and catching
## Gates wear out, faster in a full pen. A broken gate lets pigs wander off, and an escape artist can open a good one.
func _tick_gate(r, here: Array, dt: float) -> void:
	var latch := gear(r, "latch"); var was: float = r.gate
	here = here.filter(func(p): return gift(p, "calm") < 0.9)       # a calm breed never tries the gate
	r.gate = maxf(0.0, r.gate - dt / D.GATE_LIFE * (0.35 + here.size() / 15.0) * (0.33 if latch else 1.0))
	if was > 0.0 and r.gate <= 0.0: _say("gate_broken", {"room": r.id})
	for p in here:
		if p.mum or p.sale or p.ill or s.t < p.stay or not p.path.is_empty(): continue
		if r.gate <= 0.0:
			if rng.randf() < dt / 16.0: _escape(p)
		elif p.temper == "escape" and not latch and s.day > 40.0 and rng.randf() < dt / 650.0: _escape(p, true)
func _bang() -> void:
	for r in rooms_of("grow"):
		var here: Array = _by.get(r.id, []).filter(func(p): return not p.sale and not p.ill and gift(p, "calm") < 0.9)
		if here and not gear(r, "latch"): _escape(here[rng.randi() % here.size()])
func _escape(p, clever := false) -> void:
	p.out = true; p.out_t = 0.0; p.wind = 7.0 if p.temper == "escape" else 4.0; p.act = "walk"; p.act_t = 0.0
	p.path = find_path(Vector2(p.x, p.y), _roam(p))
	s.stats.escaped += 1; _tip("escape"); _say("escaped", {"id": p.id, "name": p.name, "clever": clever, "x": p.x, "y": p.y})
func _roam(_p) -> Vector2:
	if rng.randf() < 0.5 and s.cabbage >= 1.0 and not fenced(): return Vector2(rng.randf_range(D.PATCH.position.x, D.PATCH.end.x), rng.randf_range(D.PATCH.position.y, D.PATCH.end.y))
	for i in 12:
		var at := Vector2(rng.randf_range(1, D.W - 1), rng.randf_range(1, D.H + 2))
		if room_at(_tile(at)) == null: return at
	return Vector2(rng.randf_range(2, D.W - 2), D.H + 1.0)
func _tick_out(p, dt: float) -> void:
	p.out_t += dt; p.moving = false; p.mood = minf(1.0, p.mood + dt * 0.03)
	if _brought_home(p): return
	var me := Vector2(p.x, p.y); var chased = null
	for w in s.staff:
		if w.job and w.job.kind == "catch" and w.job.id == p.id and Vector2(w.x, w.y).distance_to(me) < 3.0: chased = w
	if chased and p.temper in ["greedy", "cuddly"]: p.path = []; p.act = "idle"; return    # happy to be fetched
	if chased and p.wind > 0.0:
		p.wind -= dt; p.act = "walk"; p.act_t -= dt
		if p.path.is_empty() or p.act_t <= 0.0:
			var best := me; var top := -1.0
			for i in 6:
				var at := _roam(p); var d := at.distance_to(Vector2(chased.x, chased.y))
				if d > top: top = d; best = at
			p.path = find_path(me, best); p.act_t = 2.5
		_walk(p, 3.3, dt); return
	if not p.path.is_empty(): p.act = "walk"; _walk(p, 1.5, dt); return
	p.act_t -= dt
	if D.PATCH.grow(0.3).has_point(me) and s.cabbage >= 1.0:
		if p.act != "eat": p.act = "eat"; p.act_t = 3.5
		elif p.act_t <= 0.0:
			s.cabbage -= 1.0; _pay(D.CABBAGE_COST, "cabbages"); _rep(-0.4); p.act_t = 3.5; _say("cabbage", {"name": p.name, "x": p.x, "y": p.y})
			if rng.randf() < 0.25: p.path = find_path(me, _roam(p))
	elif p.act_t <= 0.0: p.act = "idle"; p.act_t = rng.randf_range(1.0, 3.0); p.path = find_path(me, _roam(p))

var _called := {}        # lorries that are at the gate now
var _leaving := {}       # rooms where sold pigs still wait for their lorry
func _tick_body(p, dt: float) -> void:
	if p.out: _tick_out(p, dt); return
	if not p.path.is_empty():
		if p.sale and not _called.has(p.sale):      # sold pigs stay in their pen until their lorry is here, so nobody crowds the road
			var pen = room_at(_tile(Vector2(p.x, p.y)))
			if pen: _leaving[pen.id] = true; p.wait = maxf(p.get("wait", 0.0), 0.05); p.moving = false; var k: float = p.get("rad", 0.2) + 0.12; p.x = clampf(p.x, pen.x + k, pen.x + pen.w - k); p.y = clampf(p.y, pen.y + k, pen.y + pen.h - k); return
		if p.get("wait", 0.0) > 0.0: p.wait -= dt; p.moving = false; return
		_walk(p, 2.4 if p.get("lag", 0.0) <= s.t else 2.4 * p.get("crawl", 0.3), dt)
		if solid and not p.sale and p.crate < 0 and p.path.size() == 1 and room_at(_tile(Vector2(p.x, p.y))) == room(p.room):      # inside: from here it finds its own way between the others
			var off := Body.lane(p); p.x += off.x; p.y += off.y; p.tx = p.path[0].x; p.ty = p.path[0].y; p.path = []; p.act = "walk"; p.act_t = 4.0; return
		if p.path.is_empty():
			if p.sale: _board(p)
			else: p.act = "idle"; p.act_t = 0.5
		return
	if p.sale: _board(p); return
	if p.get("still", 0.0) > s.t:       # somebody is at work on this pig
		p.moving = false; if p.st == "farrow": p.act = "nurse"; p.act_t = 6.0
		elif not p.act in ["nurse", "sleep"] or p.get("up", 0.0) > s.t: p.act = "idle"
		return
	var r = room(p.room)
	p.act = "idle" if p.act == "march" else p.act
	if r == null: return
	p.act_t -= dt
	if p.act_t <= 0.0: _choose(p, r)
	if p.act in ["walk", "eat", "suckle"]:
		var to := Vector2(p.tx, p.ty) - Vector2(p.x, p.y)
		if to.length() > 0.12:
			var pace := 1.2 if p.act != "walk" else 0.55 if p.temper == "lazy" else 0.85; var want := atan2(to.x, to.y)
			if solid and p.get("block", 0.0) > s.t: want = p.dir + p.round * 1.1; pace *= 0.35       # go round whoever is in the way
			p.dir = lerp_angle(p.dir, want, minf(1.0, dt * 5.0)); p.moving = true
			var ahead := Vector2(sin(p.dir), cos(p.dir)); var v := ahead * minf(to.length(), dt * pace * clampf(ahead.dot(to.normalized()) + 0.35, 0.15, 1.0)); p.x += v.x; p.y += v.y
			if p.get("jam", 0.0) > 1.6: p.jam = 0.0; p.act = "idle"; p.act_t = rng.randf_range(1.0, 3.0)      # no way through: think again
		else:
			p.moving = false
			if p.act == "eat": p.dir = lerp_angle(p.dir, _face(p, r), minf(1.0, dt * 6.0))
			elif p.act == "walk": p.act = "idle"; p.act_t = minf(p.act_t, 0.3) if p.kind == "sow" else p.act_t
			elif p.act == "suckle":
				var mum = pig(p.mum)
				if mum: p.dir = lerp_angle(p.dir, atan2(mum.x - p.x, mum.y - p.y), minf(1.0, dt * 6.0))
	else: p.moving = false
	var rad: float = p.get("rad", 0.2)
	var box := _bounds(p, r) if p.crate >= 0 else Rect2(r.x, r.y, r.w, r.h); p.x = clampf(p.x, box.position.x + rad + 0.12, box.end.x - rad - 0.12); p.y = clampf(p.y, box.position.y + rad + 0.12, box.end.y - rad - 0.12)
## Every piglet has its own place at its mother's belly: x is how far out, y is how far along her.
func _teat(p) -> Vector2:
	var n := 0; var mine := 0
	for q in _by.get(p.room, []): if q.mum == p.mum: n += 1; if q.id < p.id: mine += 1
	return Vector2(0.17 + Body.of(self, p).z + 0.05 * (mine % 2), lerpf(-0.56, 0.44, (mine + 0.5) / maxf(8.0, n)))
func _choose(p, r) -> void:
	p.act_t = rng.randf_range(2.0, 6.0)
	var roll := rng.randf()
	if p.kind == "sow" and p.st in ["farrow", "nurse"] and p.hunger < 0.5 and roll < 0.9:
		# She lies down in the middle, clear of the trough and with room for piglets at her belly.
		var bed := Vector2(r.x + r.w / 2.0 - 0.15, r.y + r.h / 2.0) + Vector2(SIDES[r.side]) * 0.25
		if Vector2(p.x, p.y).distance_to(bed) > 0.25: p.act = "walk"; p.tx = bed.x; p.ty = bed.y; p.act_t = 1.5
		else: p.act = "nurse"; p.act_t = 8.0
		return
	if p.mum:
		var mum = pig(p.mum)
		if mum and roll < 0.6:
			p.act = "suckle"; p.act_t = rng.randf_range(4, 9)
			var side := Vector2(cos(mum.dir), -sin(mum.dir)); var along := Vector2(sin(mum.dir), cos(mum.dir))
			var at: Vector2 = Vector2(mum.x, mum.y) + side * _teat(p).x + along * _teat(p).y
			p.tx = at.x; p.ty = at.y; return
	var eat: float = 0.3 + p.hunger * 0.5 + (0.2 if p.temper == "greedy" else 0.0)
	var nap := 0.45 if p.temper == "lazy" else 0.2
	if roll < eat and not p.mum:
		p.act = "eat"; p.act_t = rng.randf_range(4, 8); var at := trough_spot(r, rng.randf(), 0.20 + Body.of(self, p).z); p.tx = at.x; p.ty = at.y
	elif roll < eat + nap: p.act = "sleep"; p.act_t = rng.randf_range(6, 14)
	else:
		p.act = "walk"; var at := _spot_in(r)
		if p.temper == "escape" and rng.randf() < 0.5: at = door_pos(r)
		if p.temper == "shy" and rng.randf() < 0.5: at = Vector2(r.x + (0.6 if p.id % 2 else r.w - 0.6), r.y + (0.6 if p.id % 3 else r.h - 0.6))
		for w in s.staff:
			if p.temper == "cuddly" and room_at(_tile(Vector2(w.x, w.y))) == r: at = Vector2(w.x, w.y)
		p.tx = at.x; p.ty = at.y
func _walk(o, speed: float, dt: float) -> void:
	var left := speed * dt
	while left > 0.0 and not o.path.is_empty():
		var to: Vector2 = o.path[0] - Vector2(o.x, o.y); var d := to.length()
		if d > 0.02: o.dir = lerp_angle(o.dir, atan2(to.x, to.y), minf(1.0, dt * 9.0))
		if d <= left: o.x = o.path[0].x; o.y = o.path[0].y; o.path.pop_front(); left -= d
		else: o.x += to.x / d * left; o.y += to.y / d * left; left = 0.0
	o.moving = true

# ---------------------------------------------------------------- lorries
func _truck(kind: String, data: Dictionary, delay: float) -> Dictionary:
	var t := {"id": _id(), "kind": kind, "phase": "queue", "t": -delay}
	t.merge(data); s.trucks.append(t)
	return t
func _tick_trucks(dt: float) -> void:
	if s.trucks.is_empty(): return
	for t in s.trucks:
		if t.phase == "queue": t.t += dt
	var busy = null
	for t in s.trucks:
		if t.phase in ["in", "wait"] or (t.kind == "plant" and t.phase == "out"): busy = t
	for t in _line():
		if busy == null and t.phase == "queue" and t.t >= 0.0 and _road_clear():
			t.phase = "in"; t.t = 0.0; busy = t; _say("truck", {"kind": t.kind})
			if t.kind == "pigs": _quarantine(t.ids)
			_contact(t.kind, t.get("ids", []))
		if t.phase == "queue": continue
		t.t += dt
		if t.phase == "in" and t.t >= 2.5: t.phase = "wait"; t.t = 0.0
		elif t.phase == "wait":
			var finished := false
			if t.kind == "pigs":
				if t.ids.is_empty(): finished = t.t > 0.8
				elif t.t > minf(0.45, 14.0 / maxf(1.0, t.get("n", 1))):
					t.t = 0.0; var p = pig(t.ids.pop_front())
					if p: p.away = false; p.x = D.TRUCK_STOP.x + 1.6; p.y = D.TRUCK_STOP.y - 0.6; _send(p, p.room)
			elif t.kind == "feed":
				if t.t > 1.5: _unload(t); finished = true; _say("feed_in", {"n": t.n})
			elif t.t > 1.0: finished = not s.pigs.any(func(p): return p.sale == t.id)
			if finished and _may_leave(t): t.phase = "out"; t.t = 0.0
	s.trucks = s.trucks.filter(func(t): return not (t.phase == "out" and t.t > 3.0))
## Who drives in first. feed.gd lets feed pass when the store is nearly empty.
func _line() -> Array: return s.trucks
func _may_leave(_t) -> bool: return true
func _unload(t) -> void: s.sacks = minf(store_max(), s.sacks + t.n)
func _sold(p) -> void:
	if not p.get("plant", false): _earn(p.value, "contracts" if p.get("deal", 0) else "sales")
	s.stats.sold += 1
	if p.kind == "pig":
		var b = s.books.breeds.get(breed_name(p), {"n": 0, "value": 0.0}); b.n += 1; b.value += p.value; s.books.breeds[breed_name(p)] = b
	if p.get("deal", 0): _delivered(p)
	if s.order and p.kind == "pig" and p.ill == "" and weight(p) >= D.READY_KG:
		s.order.got += 1
		if s.order.got >= s.order.want:
			_bonus(s.order.bonus); s.orders += 1; _rep(6.0); _say("order_done", {"bonus": s.order.bonus, "name": fest(s.order.id).name}); s.order = {}
## Filled in by plant.gd: your own meat factory.
func _own_lorry() -> bool: return false
func _road_clear() -> bool: return true
func _bonus(n: float) -> void: s.money += n; s.books["in"].bonuses = s.books["in"].get("bonuses", 0.0) + n
func _delivered(_p) -> void: pass
func _board(p) -> void:
	var open: bool = s.trucks.any(func(t): return t.id == p.sale and t.phase == "wait")
	p.moving = false
	if not open: return
	_sold(p); s.stats.best = maxi(s.stats.best, p.value)
	_rep(-1.0 if p.ill else 0.45 if p.hp > 85.0 else 0.1)
	p.gone = true
	if p.kind == "pig" and weight(p) >= D.READY_KG: _done("sell")
	_say("sent" if p.get("plant", false) else "sold", {"name": p.name, "value": p.value, "x": p.x, "y": p.y})

# ---------------------------------------------------------------- people working
func _drop_job(w) -> void:
	if w.job: claimed.erase(w.job.key)
	if w.carry == "sacks" and w.load > 0.0: s.sacks = minf(store_max(), s.sacks + w.load)
	w.job = null; w.carry = ""; w.load = 0.0
## Puts a worker where a real one stands: behind a mother for a birth or a mating, at the shoulder for everything else.
## The pig stands still while somebody works on it. True once the worker is in place.
func _tend(w, p, how: String, dt: float, speed: float) -> bool:
	var b := Body.of(self, p); var c := Vector2(p.x, p.y); var me := Vector2(w.x, w.y); var on := Body.fwd(p); var side := Vector2(on.y, -on.x); var to: Vector2; var r = room(p.room)
	if how == "side":
		# Once somebody picked a side of the pig, they keep to it. Changing it at every step means walking back and forth on the spot.
		var over := side.dot(me - c); if w.get("side_id", 0) != p.id or over * w.side < -0.6: w.side_id = p.id; w.side = 1.0 if over > 0.0 else -1.0
		var k: float = w.side; to = c + side * k * (b.x + 0.25) + on * b.z * 0.5
		if r and not Rect2(r.x, r.y, r.w, r.h).grow(-0.25).has_point(to): to = c - side * k * (b.x + 0.25) + on * b.z * 0.5
	else: to = c + on * (b.y - (0.36 if how == "rear" else 0.24))
	if r: to = to.clamp(Vector2(r.x + 0.22, r.y + 0.22), Vector2(r.x + r.w - 0.22, r.y + r.h - 0.22))
	if me.distance_to(c) < 1.7: p.still = s.t + 0.7
	if w.get("near_id", 0) != p.id: w.near_id = p.id; w.near = 0.0
	if me.distance_to(to) > 0.75: _go(w, to, dt, speed); w.tend = ""; w.near = maxf(0.0, w.get("near", 0.0) - dt); return false
	var step := to - me; w.path = []; w.goal = null
	if step.length() > 0.07: step = step.limit_length(maxf(2.4, speed * 0.8) * dt); w.x += step.x; w.y += step.y
	var look := c + on * (b.z * 0.5 if how == "side" else b.y) - Vector2(w.x, w.y); w.dir = lerp_angle(w.dir, atan2(look.x, look.y), minf(1.0, dt * 10.0)); w.tend = how; w.tend_id = p.id
	# A feeder or a crowd can be in the way of the right spot. Whoever is this close can still reach the pig.
	if me.distance_to(to) < 0.16: w.near = 0.0; return true
	w.near = w.get("near", 0.0) + dt; return w.near > 0.6
func _round_feeders(path: Array, _from: Vector2) -> Array: return path
func _go(w, to: Vector2, dt: float, speed: float) -> bool:
	var at := Vector2(w.x, w.y)
	if at.distance_to(to) < 0.55: w.path = []; w.goal = null; w.moving = false; return true
	if w.goal == null or (w.goal as Vector2).distance_to(to) > 0.7:
		w.path = _round_feeders(find_path(at, to), at); w.goal = to
	if w.path.is_empty(): w.goal = null; return at.distance_to(to) < 0.8
	_walk(w, speed, dt)
	if w.path.is_empty(): w.goal = null
	return Vector2(w.x, w.y).distance_to(to) < 0.55
## Someone who walks but gets nowhere for a second squeezes past whatever is in the way.
func _unstick(w, dt: float) -> void:
	var at := Vector2(w.x, w.y); var from: Vector2 = w.get("mark", at)
	if not w.get("moving", false) or at.distance_to(from) > 0.6: w.mark = at; w.mark_t = 0.0; return
	w.mark_t = w.get("mark_t", 0.0) + dt; w.mark = from
	if w.mark_t > 1.0: w.squeeze = s.t + 1.2; w.mark_t = 0.0; w.goal = null
func _tick_person(w, dt: float) -> void:
	if w.held: return
	_unstick(w, dt); w.moving = false
	var pay = D.PAY[s.pay]; var house: bool = rooms_of("staff").any(func(r): return r.level > 1)
	if not w.you: _pay(w.wage * pay.wage * dt / 60.0, "wages")
	w.busy = lerpf(w.busy, 1.0 if w.job or w.rest else 0.0, minf(1.0, dt / 60.0))
	var speed: float = 3.4 * (0.75 if w.energy < 0.15 else 1.0) * (1.0 if w.you else pay.speed) * (1.12 if house else 1.0) * _haste()
	if w.quirk == "chatty" and s.staff.any(func(o): return o.id != w.id and Vector2(o.x, o.y).distance_to(Vector2(w.x, w.y)) < 2.5): speed *= 0.75
	if w.pause > 0.0: w.pause -= dt; return
	if _washing(w, dt, speed): return
	if w.job:
		if not w.you:
			w.energy = maxf(0.0, w.energy - dt / 400.0 * pay.tire * _tire() * (0.7 if house else 1.0) * (0.5 if w.quirk == "tireless" else 1.7 if w.quirk == "snacks" else 1.0))
			if w.quirk == "dream" and rng.randf() < dt * 0.02: w.pause = 3.0; return
		if _work(w, dt, speed): _job_done(w); claimed.erase(w.job.key); w.job = null; w.carry = ""; w.load = 0.0
		return
	if w.energy < 0.15: w.rest = true
	if w.rest:
		var tea := rooms_of("staff")
		var spot: Vector2 = Vector2(tea[0].x + tea[0].w / 2.0, tea[0].y + tea[0].h / 2.0) if tea else D.CHEST + Vector2(1.5, 0.2)
		if _go(w, spot, dt, speed):
			w.energy = minf(1.0, w.energy + dt / (30.0 if tea else 90.0))
			if w.energy >= 0.97: w.rest = false
		return
	if w.you:
		while not w.queue.is_empty():
			var n = _find_need(w.queue.pop_front())
			if n and not claimed.has(n.key): _take(w, n); return
		if not s.auto.me: return
	var best = _best_job(w)
	if best: _take(w, best)
	elif w.home:
		var r = room(w.home)
		if r: _go(w, door_pos(r), dt, speed * 0.6)
const ROLE_OF := {"feed": "feed", "clean": "clean", "mend": "clean", "treat": "care", "birth": "care", "mate": "care", "vacc": "care", "catch": "clean", "isolate": "care", "wash": "clean", "round": "care", "look": "care", "stuck": "care", "jabs": "care", "litter": "care", "op": "care"}
func _best_job(w):
	var best = null; var top := -1.0e9; var mine: Array = s.staff[0].queue.slice(0, 1) if not w.you else []   # only your very next job is kept for you
	for n in _needs:
		if not n.job or claimed.has(n.key) or mine.has(n.key): continue
		var r = room(n.room)
		if r == null or (w.get("quirk", "") == "boars" and r.kind == "boar") or (n.kind == "op" and w.get("vet", 0.0) <= 0.0): continue
		if n.kind == "feed" and s.sacks < 1.0: continue
		if n.kind == "treat" and s.meds < 1: continue
		var skill: float = w[ROLE_OF[n.kind]]
		var score: float = n.urgency + skill * 20.0 - Vector2(w.x, w.y).distance_to(door_pos(r)) + (150.0 if w.home == r.id and not n.early else 0.0) + (400.0 if n.kind == "op" else 0.0) + (60.0 if w.role == ROLE_OF[n.kind] else 0.0) - (500.0 if n.early else 0.0) + _stay(w, n)
		if score > top: top = score; best = n
	return best
func _take(w, n) -> void:
	claimed[n.key] = w.id
	w.job = {"key": n.key, "kind": n.kind, "room": n.room, "id": n.id, "stage": 0, "t": 0.0, "at": 0}
	w.goal = null; w.path = []; w.tend = ""; w.tend_id = 0
func _wait(w, dt: float, secs: float) -> bool:
	w.job.t += dt; w.job.need = secs
	if w.job.t < secs: return false
	w.job.t = 0.0; return true
## One slice of work. Returns true when the job is finished or no longer makes sense.
func _work(w, dt: float, speed: float) -> bool:
	var j = w.job; var r = room(j.room)
	if r == null: return true
	var p = pig(j.id) if j.id else null
	if j.id and (p == null or p.room != j.room or (p.out and j.kind != "catch")): return true
	match j.kind:
		"feed":
			match j.stage:
				0:
					if s.sacks < 1.0:
						if w.you: _say("no_feed")
						return true
					if _go(w, store_spot(), dt, speed): j.stage = 1
				1:
					if _wait(w, dt, 1.0 / w.feed):
						w.load = minf(minf(D.CART, s.sacks), trough_max(r) - r.trough); s.sacks -= w.load; w.carry = "sacks"; j.stage = 2
				2:
					if _go(w, trough_spot(r, 0.5, 0.9), dt, speed * 0.85): j.stage = 3
				3:
					if _wait(w, dt, 1.4 / w.feed):
						r.trough = minf(trough_max(r), r.trough + w.load); w.load = 0.0; w.carry = ""; _done("feed"); _learn(w, "feed"); _say("poured", {"room": r.id})
						if r.trough / trough_max(r) > 0.7 or s.sacks < 1.0: return true
						j.stage = 0
		"clean":
			w.carry = "shovel"
			var m = null
			for q in s.muck:
				if q.room == r.id and not s.staff.any(func(o): return o.id != w.id and o.job and o.job.kind == "clean" and o.job.at == q.id) and (m == null or Vector2(q.x - w.x, q.y - w.y).length() < Vector2(m.x - w.x, m.y - w.y).length()): m = q
			if m == null: _done("clean"); _learn(w, "clean"); return true
			if j.at != m.id: j.t = 0.0; j.at = m.id
			if _go(w, Vector2(clampf(m.x, r.x + 0.4, r.x + r.w - 0.4), clampf(m.y, r.y + 0.4, r.y + r.h - 0.4)), dt, speed):
				if _wait(w, dt, 0.75 / (w.clean * (1.5 if w.quirk == "neat" else 1.0))): s.muck.erase(m); _scooped(); _say("scooped", {"x": m.x, "y": m.y})
		"treat", "mate", "vacc":
			if j.stage == 0:
				if j.kind == "treat" and (p.ill in ["", "asf"] or s.meds < 1):
					if s.meds < 1 and w.you: _say("no_meds")
					return true
				w.carry = "case" if w.carry == "case" else ""
				if _go(w, med_spot(), dt, speed): j.stage = 1
			elif j.stage == 1:
				if _wait(w, dt, 0.7): w.carry = "case"; j.stage = 2
			elif j.kind == "vacc":
				var q = null
				for k in pigs_in(r.id):
					if k.vac_order and not k.out and (q == null or Vector2(k.x - w.x, k.y - w.y).length() < Vector2(q.x - w.x, q.y - w.y).length()): q = k
				if q == null: _learn(w, "care"); return true
				if w.tend_id and w.tend_id != q.id and pig(w.tend_id) and pig(w.tend_id).vac_order: q = pig(w.tend_id)
				if _tend(w, q, "side", dt, speed) and _wait(w, dt, 0.6 / w.care): q.jab = s.t; w.tend_id = 0; _vaccinate(q); _say("jabbed", {"x": q.x, "y": q.y})
			elif _tend(w, p, "side" if j.kind == "treat" else "rear", dt, speed):
				if j.kind == "mate": p.up = s.t + 0.6       # she stands for it
				if j.kind == "treat":
					if _wait(w, dt, (2.2 if rooms_of("vet").is_empty() else 0.5 if rooms_of("vet").any(func(v): return v.level > 1) else 1.0) / w.care):
						if not p.ill in ["", "asf"] and s.meds > 0:
							s.meds -= 1; p.jab = s.t; _learn(w, "care")
							if _cure(p): p.ill = ""; p.hid = false; p.safe = s.t + 120.0; _rep(0.2); _say("cured", {"name": p.name, "x": p.x, "y": p.y})
							else: _say("no_cure", {"name": p.name, "x": p.x, "y": p.y})
						return true
				elif p.st != "ready" or p.order.is_empty(): return true
				elif _wait(w, dt, 2.0 / w.care):
					p.st = "preg"; p.st_t = 0.0; p.father = p.order; p.father.cool = 1.0 - 0.015 * clampf(strain(p, r), 0.0, 12.0); p.order = {}; p.helped = false; _done("mate"); _learn(w, "care"); _say("mated", {"name": p.name, "x": p.x, "y": p.y})
					return true
		"mend":
			w.carry = "hammer"
			if r.gate >= 0.9: return true
			if _go(w, door_pos(r) + Vector2(SIDES[r.side]) * 0.6, dt, speed) and _wait(w, dt, 2.4 / w.clean): r.gate = 1.0; _learn(w, "clean"); _say("mended", {"room": r.id}); return true
		"catch":
			if j.stage == 0:
				if not p.out: return true
				if Vector2(p.x, p.y).distance_to(Vector2(w.x, w.y)) < 0.95: j.stage = 1; w.path = []; w.goal = null
				else: _go(w, Vector2(p.x, p.y), dt, speed * 1.12)
			elif j.stage == 1:
				if p.out:
					p.path = []; p.wind = 0.0
					if not _wait(w, dt, 0.5): return false
					p.out = false; p.stay = s.t + 90.0; s.stats.caught += 1; _send(p, r.id); _rep(0.3); _contact("stray"); _say("caught", {"id": p.id, "name": p.name, "x": p.x, "y": p.y})
				if _go(w, door_pos(r) + Vector2(SIDES[r.side]) * 0.6, dt, 2.5) or p.path.is_empty(): return true
		"birth":
			if p.st != "farrow" or not p.stuck.is_empty(): return true
			if _tend(w, p, "birth", dt, speed):
				p.still = s.t + 1.5; p.helped = true; j.work = j.get("work", 0.0) + dt; w.job.t = j.work; w.job.need = 2.7 if w.quirk == "midwife" else 4.5       # one piglet after another
				var pulls := int((j.work + 0.9) / 1.8); if pulls > j.at: j.at = pulls; if p.left > 0: _birth(p, w)
				if j.work < w.job.need: return false
				_done("birth"); _learn(w, "care"); _say("helped", {"name": p.name, "x": p.x, "y": p.y}); return true
		"isolate": return _isolate(w, p, dt, speed)
		_: return _work_more(w, r, p, dt, speed)
	return false
func _learn(w, skill: String) -> void:
	if not w.you: w[skill] = minf(1.6, w[skill] + 0.004)

# ---------------------------------------------------------------- time away
## The neighbour looks after things: pigs grow and are fed from your store. Nothing falls ill and nobody is paid.
## The calendar, the weather, the price and festival orders wait until you are back.
func catch_up(seconds: float) -> Dictionary:
	quiet = true; _mild = true
	if s.research: s.research.left -= seconds   # the scientists carry on without you
	for p in s.pigs: if p.out: p.out = false; p.path = []
	for r in s.rooms: r.gate = maxf(r.gate, 0.7)
	var before := {"born": s.stats.born, "ready": s.pigs.filter(ready).size()}
	seconds = minf(seconds, 86400.0)
	for p in s.pigs:
		if p.away: p.away = false
		if p.room and not p.path.is_empty(): p.path = []
	for t in s.trucks:
		if t.kind == "feed": _unload(t)
	for p in s.pigs.filter(func(q): return q.sale != 0): _sold(p); p.gone = true
	s.pigs = s.pigs.filter(func(p): return not p.has("gone"))
	s.trucks = []
	var t := 0.0; var look := 20.0
	while t < seconds:
		if t >= look:      # once everybody is grown there is nothing left to work out, however long the night was
			look += 20.0
			if t > 3000.0 or s.pigs.all(_settled):
				s.t += seconds - t; for p in s.pigs: if p.get("wd", 0.0) > 0.0: p.wd = maxf(0.0, p.wd - (seconds - t) / D.DAY)
				break
		var dt := minf(2.0, seconds - t); t += dt; s.t += dt
		_index()
		if s.auto.feed and s.sacks < 6.0 and s.money > 20.0 * sack_price() + 200.0: s.sacks += 20.0; _pay(20.0 * sack_price(), "feed")
		for r in s.rooms:
			if not r.kind in D.PENS: continue
			if r.trough < trough_max(r) * 0.4 and s.sacks > 0.0:
				var n := minf(trough_max(r) - r.trough, s.sacks); r.trough += n; s.sacks -= n
			_tick_pen(r, dt, true)
		_while_away()
	_index()
	for p in s.pigs:
		var r = room(p.room); p.path = []
		if r:
			var at := _spot_in(r); p.x = at.x; p.y = at.y; p.act = "idle"; p.act_t = 1.0
	quiet = false; _mild = false
	_scan()
	return {"seconds": seconds, "born": s.stats.born - before.born, "ready": s.pigs.filter(ready).size() - before.ready, "hungry": s.sacks < 1.0}
