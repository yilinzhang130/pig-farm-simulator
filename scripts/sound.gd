extends Node
## Everything you hear. The sounds are made by tools/sounds.c, so there is nothing to license.
## Farm sounds come from where they happen: louder up close, left or right on the screen, and deeper for a bigger pig.
const D = preload("res://scripts/data.gd")
const MANY := {"grunt": 8, "nurse": 4, "baby": 6, "squeal": 5, "cough": 3, "munch": 3, "pour": 2, "scoop": 3, "bang": 3, "rail": 3, "chop": 3, "build_site": 2}
const ONE := ["click", "chime", "radio", "coin", "no", "build", "hammer", "gate", "lift", "lorry", "crunch", "thunder", "bird0", "bird1", "bird2", "bird3", "bird4", "bird5", "cicada", "steam", "hoist"]
const LOOPS := ["rain", "wind", "fans", "spray"]
const REST := {"click": 0.04, "chime": 1.2, "radio": 1.5, "coin": 0.35, "no": 0.6, "scoop": 0.25, "pour": 0.4, "squeal": 0.25, "gate": 0.3, "lorry": 1.0, "rail": 1.6, "chop": 0.9, "steam": 5.0, "hoist": 2.5, "build_site": 3.0}      # the same sound does not pile up on itself
const LEVEL := {"click": -10.0, "chime": -13.0, "radio": -13.0, "coin": -12.0, "no": -9.0, "lift": -10.0, "build": -7.0, "thunder": -5.0}
var on := false                   # off until real recordings replace the sounds made in code; the button at the top turns it on
var _bank := {}
var _flat := []
var _near := []
var _n := 0
var _m := 0
var _last := {}
var _loop := {}
var _want := {"rain": 0.0, "wind": 0.0, "fans": 0.0, "spray": 0.0}
var _pig_t := 1.0
var _bird_t := 3.0
var firm                         # what you see of the company, when you are not at the farm
func _ready() -> void:
	for k in ONE + LOOPS: _bank[k] = load("res://assets/sound/%s.res" % k)
	for k in MANY: for i in MANY[k]: _bank["%s%d" % [k, i]] = load("res://assets/sound/%s%d.res" % [k, i])
	if AudioServer.get_bus_effect_count(0) == 0: var lim := AudioEffectHardLimiter.new(); lim.ceiling_db = -1.0; AudioServer.add_bus_effect(0, lim)
	for i in 8: var p := AudioStreamPlayer.new(); add_child(p); _flat.append(p)
	for i in 14: var p := AudioStreamPlayer3D.new(); p.unit_size = 15.0; p.max_db = 0.0; p.panning_strength = 0.8; p.attenuation_filter_cutoff_hz = 9000.0; p.attenuation_filter_db = -14.0; p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED; add_child(p); _near.append(p)
	for k in LOOPS: var p := AudioStreamPlayer.new(); p.stream = _bank[k]; p.volume_db = -80.0; add_child(p); _loop[k] = p
func _pick(what: String) -> String: return "%s%d" % [what, randi() % MANY[what]] if MANY.has(what) else what
func _ok(what: String) -> bool:
	if not on: return false
	var now := Time.get_ticks_msec() / 1000.0; if now - _last.get(what, -9.0) < REST.get(what, 0.0): return false
	_last[what] = now; return true
## Buttons and news.
func play(what: String, loud := 0.0, pitch := 1.0) -> void:
	if not _ok(what) or not _bank.has(_pick(what)): return
	var p: AudioStreamPlayer = _flat[_n]; _n = (_n + 1) % _flat.size(); p.stream = _bank[_pick(what)]; p.volume_db = loud + LEVEL.get(what, -8.0); p.pitch_scale = pitch * randf_range(0.97, 1.03); p.play()
## Something that happens at a place on the farm.
func at(what: String, x: float, y: float, loud := 0.0, pitch := 1.0) -> void:
	if not _ok(what): return
	var p: AudioStreamPlayer3D = _near[_m]; _m = (_m + 1) % _near.size(); p.stream = _bank[_pick(what)]; p.position = Vector3(x, 0.6, y); p.volume_db = loud; p.pitch_scale = pitch * randf_range(0.94, 1.07); p.play()
static func depth(kg: float) -> float: return clampf(pow(110.0 / maxf(kg, 1.0), 0.20), 0.86, 1.75)
## One pig speaks. What it says depends on what it is doing.
func pig(f, p, loud := 0.0) -> void:
	var kg: float = f.show_weight(p); var small := kg < 14.0; var what := "baby" if small else "grunt"; var tone := clampf(depth(kg) / 1.45, 0.8, 1.2) if small else depth(kg)
	if p.ill in ["pneumonia", "prrs"] and randf() < 0.7: what = "cough"; tone = depth(kg)
	elif p.act == "nurse": what = "nurse"; tone = 1.0
	elif p.act == "eat" and randf() < 0.65: what = "munch"; tone = 1.0
	elif p.act == "sleep": loud -= 8.0; tone *= 0.88
	elif p.hunger > 0.7 and randf() < 0.4: what = "squeal"; tone = depth(kg); loud -= 6.0
	at(what, p.x, p.y, loud - 3.0, tone)
func squeal(f, p, loud := 0.0) -> void: at("baby" if f.show_weight(p) < 6.0 else "squeal", p.x, p.y, loud - 4.0, depth(f.show_weight(p)))
## The background: pigs you can see, birds that fit the season, wind, rain, barn fans and the washing hose.
func live(f, dt: float, focus: Vector3, far: float, wet: float, stopped: bool) -> void:
	var quiet_ := stopped or not on; var c := Vector2(focus.x, focus.z); var close := clampf(1.0 - (far - 12.0) / 46.0, 0.0, 1.0); var kind: String = f.s.weather.kind; var season := int(f.yday() / 90.0) % 4
	_want.rain = wet * 0.55; _want.wind = 0.06 + (0.45 if kind == "storm" else 0.16 if kind == "snow" else 0.0); _want.fans = 0.0; _want.spray = 0.0
	if f.modern() and f.s.get("cut", {}).is_empty():
		for r in f.s.rooms: if r.kind in D.BARN: _want.fans = maxf(_want.fans, 0.15 * close * clampf(1.4 - c.distance_to(Vector2(r.x + r.w / 2.0, r.y + r.h / 2.0)) / (4.0 + far * 0.35), 0.0, 1.0))
	if f.s.plant.open and f.s.cut.is_empty() and c.x > D.PLOT.position.x - 3.0: _want.fans = maxf(_want.fans, 0.11 * close); _factory(f, dt, c, far, quiet_)
	for w in f.s.staff: if w.job and w.job.kind == "wash" and not w.moving and w.carry == "hose": _want.spray = maxf(_want.spray, 0.5 * (0.25 + 0.75 * close) * clampf(1.3 - c.distance_to(Vector2(w.x, w.y)) / (4.0 + far * 0.45), 0.0, 1.0))
	for w in f.s.staff: if f.in_shower(w): _want.spray = maxf(_want.spray, 0.30 * close * clampf(1.2 - c.distance_to(Vector2(w.x, w.y)) / (3.0 + far * 0.35), 0.0, 1.0))
	if firm.place != "farm": _want.fans = 0.0; _want.spray = 0.0; if firm.place == "site": _want.fans = firm.hum() * clampf(1.25 - (far - 14.0) / 130.0, 0.2, 1.0); _site(f, dt, focus, far, quiet_)
	for k in _loop:
		var p: AudioStreamPlayer = _loop[k]; var v := lerpf(db_to_linear(p.volume_db), 0.0 if quiet_ else _want[k], minf(1.0, dt * 2.5)); p.volume_db = linear_to_db(maxf(v, 0.0001))
		if v > 0.004 and not p.playing: p.play(randf() * 2.0)
		elif v < 0.002 and p.playing: p.stop()
	if quiet_ or firm.place == "map": return
	_pig_t -= dt; _bird_t -= dt
	if _pig_t <= 0.0:
		var seen: Array = []; var reach := 3.0 + far * 0.45
		for i in mini(40, f.s.pigs.size()): var p = f.s.pigs[randi() % f.s.pigs.size()]; if not p.away and absf(p.x - c.x) < reach * 1.4 and absf(p.y - c.y) < reach: seen.append(p)
		_pig_t = randf_range(0.5, 1.6) * lerpf(2.6, 1.0, minf(1.0, seen.size() / 12.0)) * lerpf(1.8, 1.0, close)
		if firm.place == "site": seen = []
		if seen:
			var awake := seen.filter(func(p): return p.act != "sleep"); pig(f, (awake if awake and randf() < 0.85 else seen).pick_random(), -4.0)
	if _bird_t <= 0.0:
		_bird_t = randf_range(4.0, 11.0) * (3.0 if season == 3 else 1.0)
		if kind in ["storm", "rain", "snow"]: return
		var hot: bool = season == 1 and f.s.temp > 28.0
		play("cicada" if hot and randf() < 0.6 else "bird5" if season == 0 and randf() < 0.25 else "bird%d" % (randi() % 5), -12.0 if not hot else -10.0)
## One of the company's sites: pigs on the floors you look at, and builders where something goes up.
var _site_t := 1.0
func _site(f, dt: float, focus: Vector3, far: float, hush: bool) -> void:
	_site_t -= dt; if hush or _site_t > 0.0: return
	_site_t = randf_range(0.7, 2.0); var list: Array = firm.heard(focus, 8.0 + far * 0.42); if list.is_empty(): return
	var q: Dictionary = list.pick_random(); if q.what == "build": at("build_site", q.at.x, q.at.z, -7.0); return
	var kg: float = q.kg; at("munch" if randf() < 0.2 else "cough" if q.ill and randf() < 0.5 else "nurse" if q.mum and randf() < 0.5 else "grunt", q.at.x, q.at.z, -7.0, depth(kg))
## The meat factory at work: rollers on the rail, knives on boards, and a puff of steam. Only when you look at it, and never much at once.
var _work_t := 1.0
func _factory(f, dt: float, c: Vector2, far: float, hush: bool) -> void:
	_work_t -= dt; if hush or _work_t > 0.0 or f.s.plant.shut > 0.0 or f.s.plant.flow.get("pigs", 0.0) < 0.5: return
	_work_t = randf_range(0.8, 2.2); var list := []
	for q in [["rail", "kill"], ["chop", "cut"], ["chop", "kitchen"], ["steam", "kitchen"]]: if f.hall(q[1]) > 0 and (q[1] != "kitchen" or not f.s.plant.drying.is_empty()): list.append(q)
	if list.is_empty(): return
	var pick: Array = list.pick_random(); var p: Vector2 = D.HALLS[pick[1]].at.get_center(); if p.distance_to(c) < 7.0 + far * 0.6: at(pick[0], p.x, p.y, {"rail": -9.0, "chop": -9.0, "steam": -12.0}[pick[0]])
