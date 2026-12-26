extends Node
## Everything you hear. All of it is cut from real recordings (SOUNDS.md says whose), and what has no good recording stays silent.
## The farm is meant to be calm: one pig speaks now and then, squeals are rare, and nothing repeats quickly.
## Farm sounds come from where they happen: louder up close, left or right on the screen, and deeper for a bigger pig.
const D = preload("res://scripts/data.gd")
const Web = preload("res://scripts/web.gd")
const MANY := {"grunt": 6, "snort": 2, "nurse": 5, "squeal": 2, "munch": 5, "doze": 4, "pour": 2, "scoop": 4, "hammer": 3, "chop": 3, "build_site": 2}
const ONE := ["click", "coin", "chime", "build", "lorry", "thunder"]
const LOOPS := ["birds0", "birds1", "barn", "rain"]
const SAME := {"lift": "click", "crunch": "munch"}
const SILENT := ["no", "radio", "baby", "cough", "gate", "bang", "rail", "steam", "hoist"]      # no good free recording, or only noise
const REST := {"click": 0.04, "chime": 7.0, "coin": 3.0, "scoop": 1.6, "pour": 3.0, "squeal": 9.0, "snort": 4.0, "nurse": 2.0, "munch": 1.2, "grunt": 0.8, "hammer": 0.5, "lorry": 9.0, "chop": 1.8, "build_site": 6.0, "thunder": 5.0}      # seconds before the same sound may come again
const LEVEL := {"click": -3.0, "coin": -4.0, "chime": -5.0, "build": -4.0, "thunder": -4.0, "pour": -8.0, "grunt": -5.0, "squeal": -9.0}
var on := true                    # the button at the top turns it off
var _bank := {}
var _flat := []
var _near := []
var _n := 0
var _m := 0
var _last := {}
var _old := {}
var _loop := {}
var _want := {"birds0": 0.0, "birds1": 0.0, "barn": 0.0, "rain": 0.0}
var _pig_t := 2.0
var _look_t := 0.0
var _seen := []
var firm                         # what you see of the company, when you are not at the farm
func _ready() -> void:
	for k in ONE + LOOPS: _bank[k] = Web.get_it("res://assets/sound/%s.res" % k)
	for k in MANY: for i in MANY[k]: _bank["%s%d" % [k, i]] = load("res://assets/sound/%s%d.res" % [k, i])
	if AudioServer.get_bus_effect_count(0) == 0: var lim := AudioEffectHardLimiter.new(); lim.ceiling_db = -1.0; AudioServer.add_bus_effect(0, lim)
	for i in 8: var p := AudioStreamPlayer.new(); add_child(p); _flat.append(p)
	for i in 14: var p := AudioStreamPlayer3D.new(); p.unit_size = 15.0; p.max_db = 0.0; p.panning_strength = 0.8; p.attenuation_filter_cutoff_hz = 9000.0; p.attenuation_filter_db = -14.0; p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED; add_child(p); _near.append(p)
	for k in LOOPS: var p := AudioStreamPlayer.new(); p.stream = _bank[k]; p.volume_db = -80.0; add_child(p); _loop[k] = p
## On the web the background sounds come a little later.
func more() -> void: for k in LOOPS: if _bank[k] == null: _bank[k] = Web.get_it("res://assets/sound/%s.res" % k); _loop[k].stream = _bank[k]
## One of the recordings of a sound, never the same one twice in a row.
func _pick(what: String) -> String:
	if not MANY.has(what): return what
	var i := randi() % int(MANY[what]); if i == _old.get(what, -1): i = (i + 1) % int(MANY[what])
	_old[what] = i; return "%s%d" % [what, i]
func _ok(what: String) -> bool:
	if not on or what in SILENT or not (MANY.has(what) or _bank.has(what)): return false
	var now := Time.get_ticks_msec() / 1000.0; if now - _last.get(what, -9.0) < REST.get(what, 0.0): return false
	_last[what] = now; return true
## Buttons and news.
func play(what: String, loud := 0.0, pitch := 1.0) -> void:
	what = SAME.get(what, what); if not _ok(what): return
	var p: AudioStreamPlayer = _flat[_n]; _n = (_n + 1) % _flat.size(); p.stream = _bank[_pick(what)]; p.volume_db = loud + LEVEL.get(what, -8.0); p.pitch_scale = pitch * randf_range(0.97, 1.03); p.play()
## Something that happens at a place on the farm.
func at(what: String, x: float, y: float, loud := 0.0, pitch := 1.0) -> void:
	what = SAME.get(what, what); if not _ok(what): return
	var p: AudioStreamPlayer3D = _near[_m]; _m = (_m + 1) % _near.size(); p.stream = _bank[_pick(what)]; p.position = Vector3(x, 0.6, y); p.volume_db = loud; p.pitch_scale = pitch * randf_range(0.94, 1.07); p.play()
static func depth(kg: float) -> float: return clampf(pow(110.0 / maxf(kg, 1.0), 0.16), 0.88, 1.45)
## One pig speaks. What it says depends on what it is doing. Piglets are silent: nobody has shared a good recording of them.
func pig(f, p, loud := 0.0) -> void:
	var kg: float = f.show_weight(p); if kg < 14.0: return
	var what := "grunt"; var tone := depth(kg)
	if p.act == "nurse": what = "nurse"; tone = 1.0
	elif p.act == "eat" and randf() < 0.75: what = "munch"; tone = 1.0
	elif p.act == "sleep": what = "doze"; tone = 1.0
	elif p.hunger > 0.7 and randf() < 0.25: what = "squeal"; loud -= 5.0
	elif randf() < 0.25: what = "snort"
	at(what, p.x, p.y, loud, tone)
## The background: country birds that fit the season, the barn murmur when you look at many pigs, rain, and one pig you can see now and then.
func live(f, dt: float, focus: Vector3, far: float, wet: float, stopped: bool) -> void:
	var quiet_ := stopped or not on; var c := Vector2(focus.x, focus.z); var close := clampf(1.0 - (far - 12.0) / 46.0, 0.0, 1.0); var kind: String = f.s.weather.kind; var season := int(f.yday() / 90.0) % 4
	var fair: float = 0.0 if kind in ["storm", "rain", "snow"] else 0.12 if season == 3 else 0.45 if kind in ["fog", "cloud", "cold"] else 0.7
	_want.rain = wet * 0.8; _want.birds1 = fair * 0.6 if season == 0 else 0.0; _want.birds0 = fair if season != 0 else 0.0; _want.barn = 0.0
	if f.s.plant.open and f.s.cut.is_empty() and c.x > D.PLOT.position.x - 3.0: _factory(f, dt, c, far, quiet_)
	if firm.place == "site": _site(f, dt, focus, far, quiet_)
	_look_t -= dt
	if _look_t <= 0.0 or firm.place != "farm":      # twice a second is enough to know which pigs you can see
		_look_t = 0.5; _seen = []; var reach := 3.0 + far * 0.45
		if firm.place == "farm" and not quiet_:
			for p in f.s.pigs: if not p.away and absf(p.x - c.x) < reach * 1.4 and absf(p.y - c.y) < reach: _seen.append(p)
	_want.barn = 0.42 * close * clampf((_seen.size() - 5) / 25.0, 0.0, 1.0)
	for k in _loop:
		var p: AudioStreamPlayer = _loop[k]; var v := lerpf(db_to_linear(p.volume_db), 0.0 if quiet_ else _want[k], minf(1.0, dt * 1.2)); p.volume_db = linear_to_db(maxf(v, 0.0001))
		if v > 0.004 and not p.playing and p.stream: p.play(randf() * 30.0)
		elif v < 0.002 and p.playing: p.stop()
	if quiet_ or firm.place != "farm": return
	_pig_t -= dt
	if _pig_t <= 0.0:
		_pig_t = randf_range(2.2, 5.5) * lerpf(2.0, 1.0, minf(1.0, _seen.size() / 12.0)) * lerpf(1.6, 1.0, close)
		if _seen: var awake := _seen.filter(func(p): return p.act != "sleep"); pig(f, (awake if awake and randf() < 0.8 else _seen).pick_random(), -1.0)
## One of the company's sites: pigs on the floors you look at, and builders where something goes up.
var _site_t := 1.0
func _site(f, dt: float, focus: Vector3, far: float, hush: bool) -> void:
	_site_t -= dt; if hush or _site_t > 0.0: return
	_site_t = randf_range(2.5, 6.0); var list: Array = firm.heard(focus, 8.0 + far * 0.42); if list.is_empty(): return
	var q: Dictionary = list.pick_random(); if q.what == "build": at("build_site", q.at.x, q.at.z, -3.0); return
	var kg: float = q.kg; if kg >= 14.0: at("munch" if randf() < 0.2 else "nurse" if q.mum and randf() < 0.5 else "grunt", q.at.x, q.at.z, -2.0, depth(kg))
## The meat factory at work: knives on boards. Only when you look at it, and never much at once.
var _work_t := 1.0
func _factory(f, dt: float, c: Vector2, far: float, hush: bool) -> void:
	_work_t -= dt; if hush or _work_t > 0.0 or f.s.plant.shut > 0.0 or f.s.plant.flow.get("pigs", 0.0) < 0.5: return
	_work_t = randf_range(2.0, 4.5); var list := []
	for q in ["cut", "kitchen"]: if f.hall(q) > 0 and (q != "kitchen" or not f.s.plant.drying.is_empty()): list.append(q)
	if list.is_empty(): return
	var p: Vector2 = D.HALLS[list.pick_random()].at.get_center(); if p.distance_to(c) < 7.0 + far * 0.6: at("chop", p.x, p.y, -3.0)
