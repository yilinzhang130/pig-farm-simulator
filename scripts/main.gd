extends Node3D
## Ties the farm rules to the picture: camera, mouse, moving models, saving.
const D = preload("res://scripts/data.gd")
const Lang = preload("res://scripts/lang.gd")
static func T(s: String) -> String: return Lang.t(s)
const M = preload("res://scripts/models.gd")
const Farm = preload("res://scripts/firm.gd")
const Barn = preload("res://scripts/barnlook.gd")
const HygLook = preload("res://scripts/hyglook.gd")
const Scenery = preload("res://scripts/scenery.gd")
const Ui = preload("res://scripts/firmui.gd")
const Vet = preload("res://scripts/vetlook.gd")
const Plant = preload("res://scripts/plantlook.gd")
const Sound = preload("res://scripts/sound.gd")
const Music = preload("res://scripts/music.gd")
const Boards = preload("res://scripts/rivallook.gd")
const Firm = preload("res://scripts/companylook.gd")
const Spread = preload("res://scripts/spreadlook.gd")
const Web = preload("res://scripts/web.gd")
var save_path := "user://farm.save"

var farm = Farm.new()
var ui
var sound
var music
var plant
var firm                      # the company: its sites and the map
var spread                    # illness, drawn on the ground
var cam: Camera3D
var focus := Vector3(13, 0, 12)
var yaw := 0.0
var far := 34.0
var _focus := focus
var _yaw := 0.0
var _far := 60.0
var playing := false
var paused := false
var rooms := {}; var pigs := {}; var people := {}; var piles := {}; var lorries := {}
var tool := ""            # "", "build", "item", "remove"
var tool_kind := ""
var side := 0
var turned := false
var drag_from = null
var ghost: Node3D
var ring: MeshInstance3D
var held := 0
var press := {}
var panning := false
var _save_t := 0.0
var _hidden_at := 0.0

func _ready() -> void:
	var to := Lang.saved(); for a in OS.get_cmdline_user_args(): if a.begins_with("--lang="): to = a.trim_prefix("--lang=")
	Lang.use(to)
	Scenery.build(self); if _spared: Scenery.spare(_spared)
	plant = Plant.new(); plant.farm = farm; add_child(plant); spread = Spread.new(); spread.main = self; add_child(spread); firm = Firm.new(); firm.farm = farm; firm.visible = false; add_child(firm); get_viewport().size_changed.connect(_sharpness); _sharpness()
	cam = Camera3D.new(); cam.fov = 26.0; cam.far = 400.0; add_child(cam)
	ghost = Node3D.new(); add_child(ghost)
	var t := TorusMesh.new(); t.inner_radius = 0.485; t.outer_radius = 0.515; ring = M.part(self, t, Vector3(0, 0.08, 0), M.mat(Color("f0c24a"), 0.5, 0.9)); ring.visible = false
	sound = Sound.new(); sound.firm = firm; add_child(sound); firm.noise.connect(func(what: String, where: Vector3, loud: float): sound.at(what, where.x, where.z, loud))
	music = Music.new(); add_child(music)
	farm.event.connect(_on_event); if Web.on: farm.max_step = 0.25      # a slow browser works the farm out once a picture, never twice
	farm.new_farm("large_white", 3)
	ui = Ui.new(); ui.main = self; add_child(ui); Barn.font = ui.bold
	redraw()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play="):
			save_path = "user://playtest.save"
			var n: Node = load(a.trim_prefix("--play=")).new(); n.set("main", self); add_child(n); return
	ui.title(FileAccess.file_exists(save_path))

## Saves the farm, then builds the whole picture again in the other language. The farm waits behind Continue.
func language(to: String) -> void:
	save(); playing = false; Lang.use(to, true); get_tree().reload_current_scene()
func start(breed: String, easy := false, kind := "village") -> void:
	farm.new_farm(breed, 0, kind); for k in ["new_v4", "new_v5", "new_v6", "new_v7", "new_v8", "new_feed", "new_land", "new_move"]: farm.s.tips[k] = true
	_begin()
	if easy: farm.run_all(true); ui.note(T("Autopilot is running your farm. Watch it grow, and step in whenever you like."))
	else: ui.note(T("Welcome to your farm. Start with the job at the top left."))
## What you see behind the start screen: a yard of the kind you are about to choose.
var _shown := ""
func preview(kind: String) -> void:
	if playing or kind == _shown: return
	_shown = kind; farm.quiet = true; farm.new_farm("large_white", 3, kind); Scenery.modern(kind == "modern")
	if kind == "modern": farm.s.money = 1.0e6; for k in ["finish", "finish", "breed", "farrow", "nursery"]: farm.auto_build(k, Vector2i(6, 5) if k == "nursery" else Vector2i(8, 6))
	farm.quiet = false; redraw()
func resume() -> void:
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null: ui.note(T("No saved farm was found"), true); return
	var when := f.get_double(); var ok: bool = farm.unpack(f.get_buffer(f.get_length() - 8)); f.close()
	if not ok: ui.note(T("That save could not be read, so it was left alone"), true); ui.title(false); return
	_begin()
	var gone := Time.get_unix_time_from_system() - when
	if gone > 30.0: ui.welcome_back(farm.catch_up(gone)); redraw()
	if farm.came_from < 4: ui.whats_new()
	elif farm.came_from < 5: ui.whats_new_care()
	elif farm.came_from < 6: ui.whats_new_barns()
	elif farm.came_from < 7: ui.whats_new_vet()
	elif farm.came_from < 8: ui.whats_new_plant()
	elif farm.came_from < 9: ui.whats_new_company()
	elif farm.came_from < 10: ui.whats_new_rivals()
	ui.reading = farm.came_from < 10
	if farm.came_from < 9: ui.also_rivals()
	news = []; var chief: bool = farm.came_from >= 10 and not farm.s.co.home.asked and farm.why_not_hand_over() == ""      # a company owner hears about managers, not about small farms
	for k in [["new_firm", ui.whats_new_firm], ["new_feed", ui.whats_new_feed], ["new_land", ui.whats_new_land], ["new_move", ui.whats_new_move]]:
		if chief if k[0] == "new_firm" else farm.came_from >= 10 and not farm.s.tips.has(k[0]) and not (chief and k[0] in ["new_land", "new_move"]): news.append(k)
		if k[0] != "new_firm": farm.s.tips[k[0]] = true
	_tell_news()
## One piece of news at a time. The next waits until the first is read and no menu is open.
var news := []
func _tell_news() -> void:
	if news.is_empty() or ui.reading or ui._over.get_child_count() > 0 or ui._panel.visible: return
	news.pop_front()[1].call(); ui.reading = true
func _begin() -> void:
	playing = true; paused = false; go("farm"); Scenery.modern(farm.s.mode == "modern"); redraw(); focus = Vector3(11, 0, 13); far = 31.0
	if farm.home_run(): ui.see(ui.biggest())         # the company comes first
func save() -> void:
	if not playing: return
	var f := FileAccess.open(save_path + ".new", FileAccess.WRITE)
	if f == null: return
	f.store_double(Time.get_unix_time_from_system()); f.store_buffer(farm.pack()); f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path + ".new"), ProjectSettings.globalize_path(save_path))
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and Web.on: save()      # a web page can be closed without a word
## Somebody looks at the page again. The farm catches up on the time it stood still.
func _back(gone: float) -> void:
	if not playing or paused or ui.reading: return
	if gone < 120.0: farm.catch_up(gone); redraw(); return
	ui.welcome_back(farm.catch_up(gone)); redraw()

func redraw() -> void:
	plant.clear(); firm.clear()
	for d in [rooms, pigs, people, piles, lorries, showers]:
		for k in d: d[k].queue_free()
		d.clear()

# ---------------------------------------------------------------- every frame
func _process(dt: float) -> void:
	var gone := Web.missed(); if gone > 0.0: _back(gone)
	if Web.on and Engine.get_frames_drawn() % 60 == 0 and Web.arrived(): sound.more(); music.more(); ui.rare()
	dt = minf(dt, 0.25); music.live(dt, playing, paused or not sound.on)
	if playing and news: _tell_news()
	if playing and not paused and not ui.reading: farm.tick(dt)
	elif not playing: yaw += dt * 0.02
	_camera(dt); _watch(dt)
	for z in Scenery.live(farm, 0.0 if paused else dt, _focus): if playing: sound.play(z, -3.0 if z == "bang" else 0.0)
	sound.live(farm, dt, _focus, _far, Scenery.now.rain, paused or not playing)
	if playing: _save_t += dt; if _save_t > 10.0: _save_t = 0.0; save()
	_show_boards(dt); firm.live(0.0 if paused else dt); spread.visible = firm.place == "farm"; if firm.place != "farm": return      # the farm goes on, but nobody is looking
	_show_rooms(); _show_showers(dt); if not Web.simple() or pigs.size() < 250 or Engine.get_frames_drawn() % 2 == 0: _show_pigs(dt if not Web.simple() or pigs.size() < 250 else dt * 2.0)
	_show_people(dt); spread.live(ui.health); plant.live(0.0 if paused else dt, _focus, _far); plant.after(0.0 if paused else dt); _show_lorries(dt); _show_ghost()
## A sound from a building of the site you are looking at.
func _firm_sound(what: String, sid: int, uid: int, loud: float) -> void:
	if firm.place != "site" or firm.sid != sid or not firm.units.has(uid): return
	var o: Vector3 = firm.units[uid].node.position; sound.at(what, o.x + 9.0, o.z + 9.0, loud)
func _room_sound(what: String, id: int, loud: float) -> void:
	var r = farm.room(id); if r: var c: Vector2 = Vector2(farm.rect(r).get_center()); sound.at(what, c.x, c.y, loud)
## Keeps the picture smooth on big screens and slower computers: the 3D view is drawn a little smaller and sharpened, the menus stay crisp.
var _slow := 0.0
var _count := 0
static var _spared := 0           # how much of the fine light a slow browser has given up
func _sharpness() -> void:
	var v := get_viewport(); var px := float(v.get_visible_rect().size.x * v.get_visible_rect().size.y) if not get_window() else float(get_window().size.x * get_window().size.y); v.mesh_lod_threshold = 2.0; v.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if Web.simple() else Viewport.SCALING_3D_MODE_FSR; v.fsr_sharpness = 0.4; v.scaling_3d_scale = clampf(sqrt(2300000.0 / maxf(px, 1.0)), 0.45, 1.0); _slow = 0.0; _count = 0
func _watch(dt: float) -> void:
	if not get_window().has_focus() or paused or not playing: _slow = 0.0; _count = 0; return
	_slow += dt; _count += 1
	if _slow < 3.0: return
	var v := get_viewport(); var late := _slow / _count > 1.0 / 42.0
	if late and Web.simple() and _spared < 3: _spared += 1; Scenery.spare(_spared); v.msaa_3d = Viewport.MSAA_DISABLED if _spared > 1 else v.msaa_3d
	elif late and v.scaling_3d_scale > 0.5: v.scaling_3d_scale = maxf(0.5, v.scaling_3d_scale - 0.12)
	_slow = 0.0; _count = 0
func _camera(dt: float) -> void:
	if playing and not ui.typing():
		var v := Vector3.ZERO
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.z -= 1
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.z += 1
		focus += v.rotated(Vector3.UP, yaw) * dt * far * 0.6
	match firm.place:
		"site":
			var room: AABB = firm.floor_box()
			if room.size == Vector3.ZERO: focus = Vector3(clampf(focus.x, -16, firm.wide() + 2.0), 0, clampf(focus.z, Firm.SITE.z, Firm.SITE.z + 38.0)); far = clampf(far, 14.0, 128.0)
			elif far > 30.0: ui.step_out()
			else: focus = Vector3(clampf(focus.x, room.position.x, room.end.x), room.position.y + 0.55, clampf(focus.z, room.position.z, room.end.z)); far = clampf(far, 6.5, 31.0)
		"map": focus = Vector3(clampf(focus.x, -18, 18), 0, clampf(focus.z, Firm.MAP.z - 18.0, Firm.MAP.z + 18.0)); far = clampf(far, 26.0, 104.0)
		_: focus = Vector3(clampf(focus.x, D.GROUND.meadow.rect.position.x, D.PLOT.end.x + 2.0), 0, clampf(focus.z, D.GROUND.terrace.rect.position.y + 6.0, D.GROUND.south.rect.end.y)); far = clampf(far, 7.0, 58.0)
	var k := 1.0 - exp(-dt * 9.0)
	_focus = _focus.lerp(focus, k); _yaw = lerp_angle(_yaw, yaw, k); _far = lerpf(_far, far, k)
	var pitch := deg_to_rad(lerpf(40.0, 54.0, clampf((_far - 11.0) / 40.0, 0, 1)) - 8.0 * clampf((11.0 - _far) / 4.0, 0, 1))
	if firm.place == "site": pitch = deg_to_rad(lerpf(30.0 if firm.inside.is_empty() else 27.0, 37.0, clampf((_far - 20.0) / 60.0, 0, 1)))
	elif firm.place == "map": pitch = deg_to_rad(52.0)
	cam.position = _focus + Vector3(0, sin(pitch), cos(pitch)).rotated(Vector3.UP, _yaw) * _far; cam.look_at(_focus)

## Looks at the farm, at one of the company's sites, or at the map. The farm goes on either way.
func go(to: String, id := 0) -> void:
	firm.go(to, id); set_tool(""); Scenery.far_view(to != "farm"); yaw = 0.0; _yaw = 0.0
	match to:
		"site": focus = firm.spot(); far = 84.0
		"map": focus = firm.spot(); far = 90.0
		_: focus = Vector3(13, 0, 12); far = 32.0
	_focus = focus; _far = far * 1.12
func back() -> void: if firm.place != "farm": go("farm")
## Onto one floor of a building, close enough to see every pig, and out again.
func walk(sid: int, uid: int, i: int) -> void:
	if firm.place != "site" or firm.sid != sid: go("site", sid)
	firm.live(0.0); firm.inside = {"unit": uid, "floor": i}; var room: AABB = firm.floor_box(); if room.size == Vector3.ZERO: firm.inside = {}; return
	focus = Vector3(room.position.x + 7.4, room.position.y + 0.55, room.end.z - 1.6); far = 13.5; yaw = 0.0; panning = false
func step_out() -> void:
	if firm.inside.is_empty(): return
	firm.inside = {}; focus.y = 0.0; focus.z = Firm.SITE.z + 7.0; far = 48.0
func at(o, y := 0.0) -> Vector3: return Vector3(o.x, y, o.y)
func _show_rooms() -> void:
	for r in farm.s.rooms:
		if not rooms.has(r.id):
			var n := Barn.barn(farm, r) if r.kind in D.BARN else M.room(farm, r); add_child(n); rooms[r.id] = n
			if not r.kind in D.BARN: M.upgrade(farm, r, n)
			if r.kind == "surgery": Vet.theatre(farm, r, n)
			if r.kind == "office" and r.level > 1: Barn.control(farm, r, n)
			for i in r.items:
				var m := M.item(i.kind); m.position = Vector3(i.x + 0.5, 0.03, i.y + 0.5); m.name = "Item_" + i.kind; n.add_child(m)
				if i.kind in ["line", "robot", "climate"]: m.position = Vector3.ZERO; M.fitted(farm, r, i.kind, m)
				if i.kind == "robot" and not n.has_node("Bot"): M._bot(n, r)
				if i.kind == "latch": m.position += Vector3(farm.SIDES[r.side].x * 0.45, 0, farm.SIDES[r.side].y * 0.45); m.rotation.y = 0.0 if r.side % 2 == 0 else PI / 2
			Web.pack(n)
		if r.kind == "surgery": var lit: OmniLight3D = rooms[r.id].find_child("Glow", true, false); if lit: lit.light_energy = lerpf(lit.light_energy, 1.5 if farm.s.pigs.any(func(p): return p.table) else 0.0, 0.08)
		var node: Node3D = rooms[r.id]; if r.kind in D.BARN: Barn.live(farm, r, node, 0.0 if paused else get_process_delta_time())
		var food := node.get_node_or_null("Food")
		if food: var k: float = r.trough / farm.trough_max(r); var long := lerpf(0.12, 1.0, k); food.visible = k > 0.02; food.position.y = 0.19 + 0.03 * k; food.scale = Vector3(long, 1, 1) if r.side % 2 == 0 else Vector3(1, 1, long)
		var sacks := node.get_node_or_null("Sacks")
		if sacks: for i in sacks.get_child_count(): sacks.get_child(i).visible = i < ceil(farm.s.sacks / farm.store_max() * 30.0)
		var gate: Node3D = node.get_node_or_null("Gate")
		if gate:
			var d: Vector2 = farm.door_pos(r) + Vector2(farm.SIDES[r.side]) * 0.5; var open := false
			for o in farm.s.staff:
				if not o.held and Vector2(o.x, o.y).distance_to(d) < 1.0: open = true
			for p in farm.s.pigs:
				if not p.path.is_empty() and Vector2(p.x, p.y).distance_to(d) < 1.3: open = true
			var broken: bool = r.gate <= 0.0; var loose: float = 0.0 if r.gate > 0.35 else sin(farm.s.t * 5.0) * 0.05
			gate.rotation.y = lerp_angle(gate.rotation.y, gate.get_meta("shut") + (2.1 if broken else 1.6 if open else 0.0) + loose, 0.16); gate.rotation.z = lerpf(gate.rotation.z, -0.3 if broken else -0.07 if r.gate < 0.35 else 0.0, 0.1)
		var bot := node.get_node_or_null("Bot")
		if bot and r.has("bot"): bot.position = bot.position.lerp(Vector3(r.bot.x, 0.04, r.bot.y), 0.3); bot.rotation.y = r.bot.dir
		var fan := node.get_node_or_null("Item_fan/Head/Blades")
		if fan and farm.s.temp > 22.0 and not paused: fan.rotation.z += 0.45
		var fire := node.get_node_or_null("Item_stove/Fire")
		if fire: fire.visible = farm.s.temp < 16.0
	_prune(rooms, farm.s.rooms); _show_guards()
	for m in farm.s.muck:
		if not piles.has(m.id): var n: Node3D = Web.pack(M.muck()); n.position = Vector3(m.x, 0.03, m.y); n.rotation.y = m.r; add_child(n); piles[m.id] = n
	_prune(piles, farm.s.muck)
## The lorry wash, the fence, the hedge, and a boot bath at every gate, once they are bought.
var guards := {}
func _show_guards() -> void:
	for k in D.GUARD_ORDER:
		var have: bool = farm.has_guard(k) if farm.s.has("care") else false
		if k == "boots":
			for r in farm.s.rooms:
				var n: Node3D = rooms[r.id]; var bath := n.get_node_or_null("Bath")
				if have and bath == null and (r.kind in D.PENS or r.kind == "quarantine"): bath = M.boot_bath(r.side % 2 == 0); bath.name = "Bath"; var d: Vector2 = farm.door_pos(r) + Vector2(farm.SIDES[r.side]) * 0.86; bath.position = Vector3(d.x, 0.02, d.y); n.add_child(bath)
				elif not have and bath: bath.queue_free()
		elif have and not guards.has(k): guards[k] = Web.pack(Barn.guard(k) if k in ["power", "lock"] else Scenery.guard(k)); add_child(guards[k])
		elif not have and guards.has(k): guards[k].queue_free(); guards.erase(k)
	if guards.has("wheel"): var near := false; for o in lorries.values(): near = near or (o.visible and absf(o.position.x - D.WASH_X) < 2.6); guards.wheel.get_node("Spray").emitting = near and not paused
## A shower room at the door of every barn. It moves when something is built in its place.
var showers := {}
func _show_showers(dt: float) -> void:
	for r in farm.barns():
		var l: Dictionary = farm.lock_at(r); var n = showers.get(r.id)
		if n and n.get_meta("at") != l.cab: n.queue_free(); showers.erase(r.id); n = null
		if not l.cabin: continue
		if n == null: n = HygLook.cabin(l, r.kind); n.set_meta("at", l.cab); add_child(n); showers[r.id] = n
		HygLook.live(farm, n, l, dt, paused)
	_prune(showers, farm.barns())
	if guards.has("lock"): guards.lock.get_node("Steam").emitting = not paused and farm.s.staff.any(func(w): return w.x > D.W and farm.in_shower(w))
## Everybody wears the clothes of the barn they work in.
func _dress(o: Node3D, w) -> void:
	var k: String = farm.suit(w); if o.get_meta("suit", "") == k: return
	o.set_meta("suit", k); var skin: MeshInstance3D = o.get_node("Hips/Skin"); var own: Array = skin.get_meta("own"); var c: Color = Barn.BAND[k].lightened(0.10) if k else own[0]
	skin.set_instance_shader_parameter("shirt", c); skin.set_instance_shader_parameter("pants", c.darkened(0.10) if k else own[1]); skin.set_instance_shader_parameter("boot", Color("e4e7e5") if k else own[2])
## New technology shows up in every barn, so they are drawn again.
func _barn_gear() -> void:
	for r in farm.barns(): if rooms.has(r.id): rooms[r.id].queue_free(); rooms.erase(r.id)
func _prune(d: Dictionary, list: Array) -> void:
	if d.size() == list.size(): return
	var live := {}
	for o in list: live[o.id] = true
	for k in d.keys():
		if not live.has(k): d[k].queue_free(); d.erase(k)

func _show_pigs(dt: float) -> void:
	var t: float = farm.s.t
	for p in farm.s.pigs:
		if not pigs.has(p.id):
			var n := M.pig(p.breed); add_child(n); pigs[p.id] = n
			n.set_meta("feel", 0.0); n.set_meta("ph", randf() * 9.0); n.set_meta("lie", 0.0); n.set_meta("side", 0.0); n.set_meta("down", 0.0)
		var o: Node3D = pigs[p.id]
		o.visible = not p.away
		if p.away: continue
		var kg: float = farm.show_weight(p); var size: float = farm.Body.scale_of(p, kg)
		var here := at(p, 0.04)
		var off: Vector2 = farm.Body.lane(p); here += Vector3(off.x, 0, off.y)
		var held_by: Node3D = people.get(p.hands) if p.get("hands_t", 0.0) > t else null
		if held_by and held_by.has_meta("lap"):       # a newborn, in the helper's hands
			var left: float = p.hands_t - t; var fresh := smoothstep(farm.HANDS, farm.HANDS - 0.2, left); o.position = held_by.transform * (held_by.get_meta("lap") as Vector3) - Vector3(0, 0.10, 0); o.rotation.y = held_by.rotation.y + PI * 0.5 * fresh; o.scale = Vector3.ONE * size * lerpf(0.75, 1.0, fresh)
		else: o.position = o.position.lerp(here, minf(1.0, dt * 14.0)) if o.position.distance_to(here) < 1.5 else here; o.rotation.y = p.dir; o.scale = Vector3.ONE * size
		var go: bool = p.get("moving", false) and not paused; var ph: float = o.get_meta("ph")
		if go: ph += dt * (7.5 if p.path.is_empty() else 12.0) / sqrt(size); o.set_meta("ph", ph)
		var k := minf(1.0, dt * 5.0)
		var lie := lerpf(o.get_meta("lie"), 1.0 if p.act == "sleep" and not go and not p.table else 0.0, k); o.set_meta("lie", lie)
		var roll := lerpf(o.get_meta("side"), 1.0 if (p.act == "nurse" and not go) or p.table else 0.0, k * 0.6); o.set_meta("side", roll)
		var down := lerpf(o.get_meta("down"), 1.0 if p.act == "eat" and not go else 0.0, k); o.set_meta("down", down)
		var tilt: Node3D = o.get_child(0); var skin: MeshInstance3D = tilt.get_child(0)
		if (Engine.get_frames_drawn() + p.id) % 40 == 0 or not o.has_meta("dirt"):
			o.set_meta("feel", 0.0 if p.out or p.room == 0 else farm.strain(p, farm.room(p.room))); var r = farm.room(p.room) if p.room and not p.out else null
			var want := 0.75 if p.out else clampf(0.22 + 2.2 * farm._dirt.get(p.room, 0) / maxf(1.0, r.w * r.h) + 0.35 * fmod(p.id * 0.618, 1.0), 0.0, 1.0) if r else 0.3
			o.set_meta("dirt", want if not o.has_meta("dirt") else lerpf(o.get_meta("dirt"), want, 0.12))
		var feel: float = o.get_meta("feel"); var hot := clampf((feel - 2.0) / 8.0, 0.0, 1.0); var shiver := clampf((-feel - 2.0) / 8.0, 0.0, 1.0)
		var breath := sin(t * lerpf(1.7, 9.0, hot) + p.id) * lerpf(0.008, 0.022, hot); var run: float = 0.0 if not go else 0.42 if p.path.is_empty() else 0.60
		tilt.position = Vector3(sin(t * 46.0 + p.id) * 0.010 * shiver, -0.235 * lie + 0.16 * roll + (absf(sin(ph)) * 0.012 if go else 0.0), 0); tilt.position.x += 0.42 * roll; tilt.rotation = Vector3(0, 0, 1.45 * roll + (sin(ph) * 0.02 if go else 0.0))
		# Walking: diagonal pairs swing together and the knee folds while the foot is in the air
		var leg := Vector4.ZERO; var knee := Vector4.ZERO
		for i in 4:
			var a := ph + (0.0 if i in [0, 3] else PI); leg[i] = lerpf(-sin(a) * run, -1.18 if i < 2 else -1.05, lie) + 0.10 * roll * sin(i * 2.0 + t * 0.7); knee[i] = lerpf(maxf(0.0, cos(a)) * run * (1.5 if i < 2 else -1.1), 2.0 if i < 2 else -0.45, lie) + (0.35 if i < 2 else -0.3) * roll
		var look := Vector4(0.50 * down + 0.16 * lie + sin(t * 11.0 + p.id) * 0.05 * down + sin(t * 0.9 + p.id * 1.7) * 0.05 + (sin(ph * 2.0) * 0.03 if go else 0.0), sin(t * 0.5 + p.id * 2.3) * 0.26 * (1.0 - down) * (1.0 - lie), lerpf(1.24, 1.0, clampf(kg / 60.0, 0, 1)), (sin(ph * 2.0) * 0.5 if go else 0.0) + maxf(0.0, sin(t * 0.8 + p.id * 3.1) - 0.93) * 9.0 * sin(t * 26.0))
		var body := Vector4(1.0 + breath, 1.0 + breath, 1.0, sin(t * 3.0 + p.id) * 0.35); var mark := Vector4(0.0, o.get_meta("dirt"), fmod(p.id * 0.37, 1.0), 0.0)
		if held_by:       # it kicks
			for i in 4: leg[i] = sin(t * 17.0 + i * 2.0 + p.id) * 0.5
		var hurt: float = 1.0 - (t - p.get("jab", -9.0)) / 0.7
		if hurt > 0.0 and hurt <= 1.0: tilt.position.y += absf(sin(hurt * 9.0)) * 0.05 * hurt; look.x -= 0.35 * hurt; look.y += sin(t * 30.0) * 0.12 * hurt      # it jumps at the needle
		if p.table: tilt.position.y += 0.50 / size
		if p.table or p.case == "hernia" or p.get("drape", 0.0) > farm.s.t or o.has_node("Drape") or o.has_meta("lump"): Vet.dress(farm, p, o); if o.has_node("Drape"): o.get_node("Drape").position.y = 0.50 / size if p.table else 0.0
		if p.st == "farrow" and roll > 0.5 and p.op == "": var push := pow(maxf(0.0, sin(t * 1.75)), 3.0); body.x -= push * 0.05; body.y += push * 0.04; look.x += push * 0.16; leg += push * Vector4(-0.18, -0.18, 0.30, 0.30)       # labour comes in waves
		match p.ill:
			"prrs": mark.x = 1.0; look.x += 0.22 * (1.0 - lie); body.x += sin(t * 7.0 + p.id) * 0.030; body.y += sin(t * 7.0 + p.id) * 0.030          # blue ears, hard breathing
			"pneumonia": var fit := smoothstep(0.35, 0.6, sin(t * 0.8 + p.id)); var hack := maxf(0.0, sin(t * 11.0)) * fit; look.x += 0.18 * fit + hack * 0.24; body.y += hack * 0.06; body.x -= hack * 0.05; tilt.position.y += hack * 0.012   # coughing fits
			"erysipelas": mark.x = 2.0; look.x += 0.15 * (1.0 - lie)                                          # red diamonds
			"edema": look.z *= 1.13; look.y += sin(t * 1.3 + p.id) * 0.25; tilt.rotation.z += sin(t * 1.9 + p.id) * 0.10 * (1.0 - lie); tilt.position.x += sin(t * 1.9 + p.id) * 0.03   # swollen head, drunken sway
			"dysentery": mark.x = 4.0; body.x *= 0.88; body.y *= 0.95; look.x += 0.14 * (1.0 - lie); body.w = 0.0       # thin, soiled
			"ped": mark.x = 4.0; body.x *= 0.90; look.x += 0.18 * (1.0 - lie); tilt.position.x += sin(t * 31.0 + p.id) * 0.006      # soiled, shivering
			"fmd": mark.x = 6.0; look.x += 0.20 * (1.0 - lie); var sore := maxf(0.0, sin(t * 2.4 + p.id)) * (1.0 - lie); leg[p.id % 2] -= 0.55 * sore; knee[p.id % 2] += 1.0 * sore      # blisters, and a foot it does not want to put down
			"flu": look.x += 0.24 * (1.0 - lie); var cough := smoothstep(0.55, 0.8, sin(t * 1.1 + p.id)) * maxf(0.0, sin(t * 13.0)); look.x += cough * 0.30; body.y += cough * 0.07; tilt.position.y += cough * 0.014; body.x += sin(t * 6.0 + p.id) * 0.020      # fever, a barking cough, lying in a heap
			"pcv": mark.x = 5.0; body.x *= 0.78; body.y *= 0.93; look.z *= 1.10; look.x += 0.10 * (1.0 - lie)      # pale and thin, with a head too big for it
			"": if p.get("thin", false): mark.x = 5.0; body.x *= 0.86
			"asf": mark.x = 3.0; look.x += 0.42 * (1.0 - lie); body.x += sin(t * 6.0 + p.id) * 0.02; tilt.rotation.z += sin(t * 1.2 + p.id) * 0.03   # dark red ears and belly, too weak to lift the head
		if mark.x == 0.0 and farm.itchy(p): mark.x = 7.0; var rub := smoothstep(0.2, 0.5, sin(t * 0.7 + p.id * 1.3)) * (1.0 - lie); tilt.position.x += sin(t * 15.0) * 0.022 * rub; tilt.rotation.z += 0.09 * rub      # red, crusty skin, and it rubs
		for q in [["leg", leg], ["knee", knee], ["head", look], ["body", body], ["skin", mark]]: skin.set_instance_shader_parameter(q[0], q[1])
	_prune(pigs, farm.s.pigs)
	var sel = farm.pig(ui.sel_pig) if ui.sel_pig else null; var who = farm.person(ui.sel_person) if ui.sel_person else null
	ring.visible = (sel != null and not sel.away) or who != null
	if sel: ring.position = at(sel, 0.09); ring.scale = Vector3.ONE * (0.5 + farm.radius(sel) * 1.9)
	elif who: ring.position = at(who, 0.09); ring.scale = Vector3.ONE * 0.75

func _show_people(dt: float) -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	var all: Array = farm.s.staff + farm.guests()
	for w in all:
		if not people.has(w.id): var n := M.human(w.you, w.id, w.get("kind", "surgeon" if w.get("vet", 0.0) > 0.0 else "modern" if farm.s.mode == "modern" else "")); add_child(n); people[w.id] = n; n.set_meta("ph", 0.0); n.position = at(w)
		var o: Node3D = people[w.id]; var hips: Node3D = o.get_node("Hips"); var hold: Node3D = o.get_node("Hold")
		o.scale = Vector3.ONE * 1.18; o.visible = not farm.inside(w); _dress(o, w)
		var skin: MeshInstance3D = hips.get_child(0); var leg := Vector4.ZERO; var arm := Vector4(0, 0, 0.10, 0.10); var bend := Vector4(-0.18, -0.18, 0, 0)
		if w.held:
			var g := ground(get_viewport().get_mouse_position()); o.position = o.position.lerp(g + Vector3(0, 1.0, 0), minf(1.0, dt * 18.0)); hips.position.y = 0.0; hips.rotation = Vector3(0, 0, sin(t * 5.0) * 0.10)
			for i in 2: leg[i] = sin(t * 9.0 + i * PI) * 0.45; leg[2 + i] = 0.35 + 0.3 * sin(t * 9.0 + i); arm[i] = sin(t * 8.0 + i) * 0.3; arm[2 + i] = 2.1; bend[i] = -0.3
			_pose(hips, skin, leg, arm, bend)
			for c in hold.get_children(): c.visible = false
			continue
		o.position = o.position.lerp(at(w, 0.04), minf(1.0, dt * 16.0)); o.rotation.y = w.dir
		var go: bool = w.get("moving", false) and not paused; var ph: float = o.get_meta("ph")
		if go: ph += dt * 8.5; o.set_meta("ph", ph)
		var wet: bool = farm.in_shower(w); var busy: bool = w.job != null and not go and not wet; hips.position.y = absf(cos(ph)) * 0.022 - 0.012 if go else 0.0; hips.rotation = Vector3(0, 0, sin(ph) * 0.02 if go else 0.0); bend.z = 0.36 if busy else 0.05 if go else sin(t * 1.4 + w.id) * 0.01; bend.w = sin(t * 0.6 + w.id * 2.0) * 0.45 * (0.3 if go or busy else 1.0)
		for i in 2:
			var a := ph + i * PI; if go: leg[i] = -sin(a) * 0.52 - 0.06; leg[2 + i] = 0.12 + maxf(0.0, cos(a)) * 0.95; arm[i] = sin(a) * 0.42; bend[i] = -0.35 - maxf(0.0, -sin(a)) * 0.3
			elif busy: leg[i] = -0.12 + 0.2 * i; leg[2 + i] = 0.22; arm[i] = -0.75 + sin(t * 6.0 + i * 0.6) * 0.30; bend[i] = -0.65 + sin(t * 6.0 + i) * 0.2
			if w.carry in ["sacks", "shovel", "hose"]: arm[i] = -0.55 + (sin(t * 6.0) * 0.22 if busy else 0.0); bend[i] = -0.55; arm[2 + i] = 0.02
			elif w.carry == "board": arm[i] = -0.62 + (sin(t * 7.0) * 0.06 if busy and i else 0.0); bend[i] = -1.05; arm[2 + i] = -0.12; bend.z = 0.16 if busy else bend.z
			elif w.carry == "hammer" and i == 1: arm[1] = -1.1 + (sin(t * 9.0) * 0.45 if busy else 0.0); bend[1] = -0.7
			if wet: leg[i] = 0.0; leg[2 + i] = 0.0; arm[i] = -2.55 + sin(t * 9.0 + i * 1.7) * 0.22; bend[i] = -0.95 + sin(t * 9.0 + i) * 0.25; arm[2 + i] = -0.10
			if w.rest and not go: leg[i] = -1.42; leg[2 + i] = 1.42; arm[i] = -0.55; bend[i] = -0.75
		if w.rest and not go: hips.position.y = -0.28; bend.z = 0.08
		var hands: String = w.job.kind if w.job and w.get("tend", "") != "" and not go else ""
		if hands: var set := _hands_on(o, w, hands, t); hips.position = set[0]; leg = set[1]; arm = set[2]; bend = set[3]
		var ease: float = lerpf(o.get_meta("ease", 0.0), 1.0 if hands else 0.0, minf(1.0, dt * 9.0)); o.set_meta("ease", ease)
		if ease > 0.02 and ease < 0.98 and o.has_meta("pose"):       # kneel down and get up smoothly
			var was: Array = o.get_meta("pose"); var k := minf(1.0, dt * 10.0); hips.position = (was[0] as Vector3).lerp(hips.position, k); leg = (was[1] as Vector4).lerp(leg, k); arm = (was[2] as Vector4).lerp(arm, k); bend = (was[3] as Vector4).lerp(bend, k)
		o.set_meta("pose", [hips.position, leg, arm, bend]); _tools(o, w, hands, arm, bend, hips)
		_pose(hips, skin, leg, arm, bend)
		for c in hold.get_children(): c.visible = c.name == w.carry and not (hands and c.name == "case") and not wet
		if o.get_meta("wet", false) != wet: o.set_meta("wet", wet); for c in hips.get_node("Head").get_children().slice(1): c.visible = not wet       # caps and masks come off
		hold.rotation.x = sin(t * 6.0) * 0.22 if busy and w.carry == "shovel" else 0.0
	_prune(people, all)

## Working on a pig with both hands. Gives [where the hips are, legs, arms, back].
func _hands_on(o: Node3D, w, kind: String, t: float) -> Array:
	var p = farm.pig(w.tend_id); var kneel := [Vector3(0, -0.315, 0), Vector4(-1.60, 0.02, 1.60, 1.62)]; var small: bool = p != null and farm.show_weight(p) < 45.0; var u: float = clampf(w.job.t / maxf(0.1, w.job.get("need", 1.0)), 0.0, 1.0)
	match kind:
		"birth":       # on one knee behind her: reach in, draw the piglet out, rub it dry, lay it down
			var c := fposmod(w.job.t + 0.9, 1.8) / 1.8; var pull := smoothstep(0.0, 0.16, c) * (1.0 - smoothstep(0.80, 1.0, c)); var rub := smoothstep(0.16, 0.24, c) * (1.0 - smoothstep(0.62, 0.72, c)); var lay := smoothstep(0.68, 0.80, c) * (1.0 - smoothstep(0.90, 1.0, c))
			var a := lerpf(-1.12, -0.62, pull); var saw := sin(t * 24.0) * 0.20 * rub
			return [kneel[0] + Vector3(0, 0, 0.05 * (1.0 - pull)), kneel[1], Vector4(a + saw - 0.25 * lay, a - saw - 0.25 * lay, -0.26, -0.26), Vector4(lerpf(-0.20, -1.05, pull) + 0.55 * lay, lerpf(-0.20, -1.05, pull) + 0.55 * lay, lerpf(0.62, 0.40, pull) + 0.22 * lay, 0.10 + 0.35 * lay)]
		"mate":        # one hand leans on her back, the other holds up the bottle
			var lean := sin(t * 3.4) * 0.05
			return [Vector3(0, -0.03, 0), Vector4(-0.30, 0.10, 0.34, 0.18), Vector4(-1.20 + lean, -0.95 + sin(t * 1.3) * 0.04, -0.12, 0.30), Vector4(-0.10, -1.35, 0.40 + lean, 0.12)]
		"stuck":       # on one knee behind her, both arms at work, slowly
			var ease_ := sin(t * 1.6) * 0.10
			return [kneel[0] + Vector3(0, 0, 0.05), kneel[1], Vector4(-1.14 + ease_, -1.05 - ease_, -0.22, -0.22), Vector4(-0.18, -0.30 + ease_, 0.60 + ease_ * 0.4, sin(t * 0.7) * 0.15)]
		"op":          # small, careful movements over the table, or on both knees in the pen
			var fine := sin(t * 5.0) * 0.045; var turn := sin(t * 0.55) * 0.16
			if p and p.table: return [Vector3(0, -0.02, 0), Vector4(-0.12, 0.10, 0.16, 0.14), Vector4(-0.92 + fine, -0.98 - fine, -0.16, -0.20 + fine), Vector4(-0.62, -0.50 + fine, 0.40, turn)]
			return [kneel[0], kneel[1], Vector4(-0.92 + fine, -0.98 - fine, -0.16, -0.18), Vector4(-0.55, -0.42 + fine, 0.56, turn)]
		"litter":      # the piglet on the lap, one hand holds it, the other gives the shot
			var prick := smoothstep(0.35, 0.55, u) * (1.0 - smoothstep(0.85, 1.0, u))
			return [kneel[0], kneel[1], Vector4(-0.66, -0.62 - 0.12 * prick, -0.26, -0.20), Vector4(-1.08, lerpf(-1.45, -1.0, prick), 0.36, 0.30)]
		"treat", "vacc", "isolate", "jabs":      # a hand on the shoulder, then a quick jab in the neck
			var jab := smoothstep(0.45, 0.60, u) * (1.0 - smoothstep(0.92, 1.0, u)) if kind != "isolate" else 0.4 + sin(t * 4.0) * 0.2
			var set := kneel if small else [Vector3(0, -0.05, 0), Vector4(-0.42, 0.16, 0.50, 0.30)]; var low := 0.30 if small else 0.0
			return [set[0], set[1], Vector4(-1.02 + low, lerpf(-0.55, -1.12, jab) + low, -0.05, -0.12), Vector4(-0.30, lerpf(-1.45, -0.30, jab), 0.52 + 0.10 * jab, 0.10)]
	return [Vector3(0, -0.02, 0), Vector4(-0.25, 0.10, 0.3, 0.2), Vector4(-0.55, -0.62 + sin(t * 7.0) * 0.06, -0.1, -0.12), Vector4(-1.05, -1.05, 0.35, 0.25)]      # bends over to look
## Where a hand is, worked out the same way as the picture bends the arm.
func _hand(i: int, arm: Vector4, bend: Vector4, hips: Node3D) -> Vector3:
	var sx := -1.0 if i == 0 else 1.0; var v := Vector3(sx * 0.227, 0.525, 0.035); var e := Vector3(sx * 0.205, 0.76, 0); var s := Vector3(sx * 0.145, 0.95, 0); var b := Vector3(0, 0.64, 0)
	v = e + Basis(Vector3.RIGHT, bend[i]) * (v - e); v = s + Basis(Vector3.BACK, sx * arm[2 + i]) * Basis(Vector3.RIGHT, arm[i]) * (v - s); v = b + Basis(Vector3.RIGHT, bend.z) * (v - b)
	return hips.transform * v
func _tools(o: Node3D, w, kind: String, arm: Vector4, bend: Vector4, hips: Node3D) -> void:
	var g: Node3D = o.get_node("Grip"); var l := _hand(0, arm, bend, hips); var r := _hand(1, arm, bend, hips); o.set_meta("lap", (l + r) / 2.0 + Vector3(0, 0.02, 0.03))
	g.get_node("syringe").visible = kind in ["treat", "vacc", "jabs", "litter"]; g.get_node("tool").visible = kind == "op"; if kind == "op": var fine: Node3D = g.get_node("tool"); fine.position = r + Vector3(0, -0.01, 0.03); fine.rotation = Vector3(0.9, -0.3, 0)
	g.get_node("bottle").visible = kind == "mate"; g.get_node("line").visible = kind == "mate"
	if kind in ["treat", "vacc", "jabs", "litter"]: var n: Node3D = g.get_node("syringe"); n.position = r + Vector3(0, 0.0, 0.03); n.rotation = Vector3(0.65, -0.35, 0)
	elif kind == "mate":
		var p = farm.pig(w.tend_id); var n: Node3D = g.get_node("bottle"); n.position = r + Vector3(0, 0.05, 0.02)
		if p:
			var rump := at(p, 0.0); var f: Vector2 = farm.Body.fwd(p); var b: float = farm.Body.of(farm, p).y; var into: Vector3 = o.transform.affine_inverse() * (rump + Vector3(f.x * (b - 0.03), 0.50, f.y * (b - 0.03))); var from := n.position + Vector3(0, -0.065, 0)
			var tube: Node3D = g.get_node("line"); var d := into - from; tube.position = (into + from) / 2.0; var y := d.normalized(); var x := y.cross(Vector3.FORWARD).normalized(); tube.basis = Basis(x, y, x.cross(y)).scaled_local(Vector3(1, d.length(), 1))

## Bends a person's body, and keeps the hat on a head that nods and turns.
func _pose(hips: Node3D, skin: MeshInstance3D, leg: Vector4, arm: Vector4, bend: Vector4) -> void:
	skin.set_instance_shader_parameter("leg", leg); skin.set_instance_shader_parameter("arm", arm); skin.set_instance_shader_parameter("bend", bend)
	var head: Node3D = hips.get_node("Head"); var b := Basis(Vector3.RIGHT, bend.z); var hip := Vector3(0, 0.64, 0); var neck := hip + b * Vector3(0, 0.40, 0); head.basis = Basis(Vector3.UP, bend.w) * b; head.position = neck + Basis(Vector3.UP, bend.w) * (b * Vector3(0, 0.105, 0.004))

func _show_lorries(_dt: float) -> void:
	for k in farm.s.trucks + farm.s.plant.lorries:
		if not lorries.has(k.id): var n: Node3D = Plant.lorry(farm, k.kind) if k.kind in ["plant", "toll", "meat"] else M.lorry(k.kind); add_child(n); lorries[k.id] = n; n.visible = false
		var o: Node3D = lorries[k.id]; o.visible = k.phase not in ["queue", "wait"] or not k.has("side"); if k.phase == "queue": o.visible = false
		var spot: Array
		if k.has("side"): spot = Plant.lorry_at(k.kind, k.side, k.phase, k.t, farm.come_secs(k.side))
		elif k.kind == "plant":      # the farm's own lorry comes from the village, loads, and drives on to the factory
			spot = Plant.lorry_at(k.kind, "in", "own", k.t) if k.phase == "out" else [Vector2(lerpf(-34.0, 25.85, 1.0 - pow(1.0 - clampf(k.t / 2.5, 0, 1), 2.2)) if k.phase == "in" else 25.85, 21.9), PI]
		else:
			var x: float = D.TRUCK_STOP.x; if k.phase == "in": x = lerpf(58.0, D.TRUCK_STOP.x, 1.0 - pow(1.0 - clampf(k.t / 2.5, 0, 1), 2.2))
			elif k.phase == "out": x = lerpf(D.TRUCK_STOP.x, -34.0, pow(clampf(k.t / 3.0, 0, 1), 2.0))
			spot = [Vector2(x - 0.6, lerpf(20.8, D.TRUCK_STOP.y, smoothstep(33.5, 29.8, x) * smoothstep(12.0, 18.0, x))), 0.0]
		o.position = Vector3(spot[0].x, absf(sin((spot[0].x + spot[0].y) * 3.0)) * 0.02, spot[0].y); o.rotation.y = spot[1]
	_prune(lorries, farm.s.trucks + farm.s.plant.lorries)

# ---------------------------------------------------------------- mouse
## New label, new paint on the lorries.
func fresh_lorries() -> void:
	for k in lorries: lorries[k].queue_free()
	lorries = {}
func ground(mouse: Vector2) -> Vector3:
	var o := cam.project_ray_origin(mouse); var d := cam.project_ray_normal(mouse)
	return o + d * (-o.y / d.y) if d.y < -0.01 else Vector3.ZERO
func tile(mouse: Vector2) -> Vector2i: var g := ground(mouse); return Vector2i(floori(g.x), floori(g.z))
func _near(list: Array, mouse: Vector2, high: float, reach: float):
	var best = null; var top := reach
	for o in list:
		if o.get("away", false): continue
		var d := cam.unproject_position(at(o, high)).distance_to(mouse)
		if d < top: top = d; best = o
	return best
func set_tool(what: String, kind := "") -> void:
	if what: back()
	tool = what; tool_kind = kind; drag_from = null; side = 0; turned = false; Scenery.grid(what in ["build", "item", "remove", "move", "size"])
	if what == "" and ghost: ghost.visible = false; ui.hint(""); _ghost_key = ""
	pick_room = 0; if what in ["move", "size"] and kind: _pick_up(int(kind), Vector2i(-1, -1))
func _unhandled_input(e: InputEvent) -> void:
	if not playing: return
	if e is InputEventPanGesture: focus += Vector3(e.delta.x, 0, e.delta.y).rotated(Vector3.UP, yaw) * far * 0.012
	elif e is InputEventMagnifyGesture: far /= e.factor
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				if held: farm.put_down(held, Vector2(ground(press.at).x, ground(press.at).z)); held = 0
				elif tool: set_tool("")
				else: ui.close()
			KEY_R:
				if tool == "build": side = (side + 1) % 4; turned = true; sound.play("click")
				elif tool == "move" and pick_room: turns = (turns + 1) % 4; side = (side + 1) % 4; turned = true; sound.play("click")
			KEY_G: if tool in ["move", "size"] and pick_room: side = (side + 1) % 4; turned = true; sound.play("click")
			KEY_Q: yaw -= PI / 4
			KEY_E: yaw += PI / 4
			KEY_SPACE: toggle_pause()
			KEY_H: if ui._hud.b_health.visible: ui.health_view()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: far *= 0.93
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: far *= 1.07
		elif e.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			panning = e.pressed
			if e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and tool: set_tool("")
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed: _press(e.position)
			else: _release(e.position)
	elif e is InputEventMouseMotion:
		if panning: focus -= Vector3(e.relative.x, 0, e.relative.y).rotated(Vector3.UP, yaw) * far * 0.00115
		elif press and tool == "" and not held:
			if e.position.distance_to(press.at) > 9.0:
				if press.who: held = press.who; farm.lift(held); sound.play("lift")
				else: panning = true; press.panned = true
func toggle_pause() -> void: paused = not paused; ui.refresh()
func _press(m: Vector2) -> void:
	press = {"at": m, "who": 0, "panned": false}
	if firm.place != "farm": return
	if tool == "build": drag_from = tile(m)
	elif tool == "size" and pick_room: drag_from = tile(m); _grab(ground(m))
	elif tool == "":
		var w = _near(farm.s.staff, m, 0.75, 30.0 * 30.0 / _far)
		if w: press.who = w.id
func _release(m: Vector2) -> void:
	if press.is_empty(): return
	var p := press; press = {}
	if held:
		var g := ground(m); var who = farm.person(held); farm.put_down(held, Vector2(g.x, g.z)); held = 0; sound.play("click")
		var r = farm.room_at(tile(m))
		if who and r: ui.note(T("%s will work in the %s first") % [who.name, D.ROOMS[r.kind].name.to_lower()] if not who.you else T("You start on whatever this pen needs"))
		return
	if p.panned: panning = false; return
	if firm.place != "farm":
		var from := cam.project_ray_origin(m); var dir := cam.project_ray_normal(m)
		if firm.inside: var k: int = firm.pick_pig(from, dir); if k >= 0: sound.play("snort", -4.0); ui.open_mate(firm.sid, firm.inside.unit, firm.inside.floor, k); return
		_pick_firm(firm.pick(from, dir)); return
	if tool == "build": _build(m); return
	if tool == "item":
		var why: String = farm.place_item(tool_kind, tile(m)); _result(why, "build")
		if why == "" and not Input.is_key_pressed(KEY_SHIFT): set_tool("")
		return
	if tool in ["move", "size"]: _shape(m); return
	if tool == "remove":
		var r = farm.room_at(tile(m))
		if r: _result(farm.remove_room(r.id), "build")
		set_tool(""); return
	if p.who: ui.open_person(p.who); sound.play("click"); return
	if _near(farm.guests(), m, 0.75, 30.0 * 30.0 / _far): ui.open_care(); sound.play("click"); return
	var pig = _near(farm.s.pigs, m, 0.35, 26.0 * 30.0 / _far)
	if pig: sound.pig(farm, pig, 2.0); ui.open_pig(pig.id); return
	var g3 := ground(m); if farm.on_plot(Vector2(g3.x, g3.z)): sound.play("click"); ui.open_hall(farm.hall_at(Vector2(g3.x, g3.z))); return
	var r = farm.room_at(tile(m))
	if r: sound.play("click"); ui.open_room(r.id)
	elif farm.land_at(Vector2(g3.x, g3.z)): sound.play("click"); ui.open_grow("land")
	else: ui.close()
## A click on a site or on the map.
func _pick_firm(q: Dictionary) -> void:
	if q.is_empty(): ui.close(); return
	sound.play("click")
	if q.has("abroad"): ui.open_orders(); return
	if q.has("region"): ui.open_region_card(q.region)
	elif firm.inside: ui.close()
	elif q.has("unit"): ui.open_unit(firm.sid, q.unit)
	elif q.has("office"): ui.open_company()
	else: ui.open_site(firm.sid); ui._to_build()
# ---------------------------------------------------------------- moving a room, or changing its size
var pick_room := 0               # the room in your hands
var grip := Vector2i.ZERO        # where you hold it while moving; which sides you pull while changing its size
var turns := 0                   # quarters it was turned to the right
var _shape_now := []             # the place and side that were checked last, and what came out
func _pick_up(id: int, at_tile: Vector2i) -> void:
	var r = farm.room(id); if r == null: return
	pick_room = id; turns = 0; side = r.side; turned = false; drag_from = null; _shape_now = []; grip = at_tile - Vector2i(r.x, r.y) if at_tile.x >= 0 else Vector2i(r.w / 2, r.h / 2)
	if at_tile.x < 0: focus = Vector3(r.x + r.w / 2.0, 0, r.y + r.h / 2.0); far = maxf(far, 24.0)
## Takes hold of the sides nearest to where you press.
func _grab(g: Vector3) -> void:
	var q: Rect2i = farm.rect(farm.room(pick_room)); var u := (g.x - q.position.x) / q.size.x; var v := (g.z - q.position.y) / q.size.y
	grip = Vector2i(-1 if u < 0.3 else 1 if u > 0.7 else 0, -1 if v < 0.3 else 1 if v > 0.7 else 0)
	if grip == Vector2i.ZERO: grip = Vector2i(-1 if u < 0.5 else 1, 0) if absf(u - 0.5) > absf(v - 0.5) else Vector2i(0, -1 if v < 0.5 else 1)
func shape_rect(m: Vector2) -> Rect2i:
	var r = farm.room(pick_room); var q: Rect2i = farm.rect(r); var need: Vector2i = D.ROOMS[r.kind].min
	if tool == "move": var size := q.size if turns % 2 == 0 else Vector2i(q.size.y, q.size.x); return Rect2i(tile(m) - (grip if turns == 0 else size / 2), size)
	if drag_from == null: return q
	var by: Vector2i = tile(m) - drag_from; var a := q.position; var b := q.end
	if grip.x < 0: a.x = mini(a.x + by.x, b.x - need.x)
	elif grip.x > 0: b.x = maxi(b.x + by.x, a.x + need.x)
	if grip.y < 0: a.y = mini(a.y + by.y, b.y - need.y)
	elif grip.y > 0: b.y = maxi(b.y + by.y, a.y + need.y)
	return Rect2i(a, b - a)
func _check_shape(q: Rect2i) -> Array:       # [place, side, why not, when]
	if _shape_now and _shape_now[0] == q and _shape_now[4] == side and Time.get_ticks_msec() - _shape_now[3] < 300: return _shape_now
	var sd: int = side if turned else farm.refit_side(pick_room, q, side); _shape_now = [q, sd, farm.why_not_refit(pick_room, q, sd), Time.get_ticks_msec(), side]; return _shape_now
func _shape(m: Vector2) -> void:
	if pick_room == 0:
		var r = farm.room_at(tile(m)); if r: sound.play("lift"); _pick_up(r.id, tile(m))
		return
	var q := shape_rect(m); drag_from = null; if tool == "size" and q == farm.rect(farm.room(pick_room)) and side == farm.room(pick_room).side: return
	var id := pick_room; _shape_now = []; var got: Array = _check_shape(q)
	if _result(farm.refit(id, q, got[1], turns), "build"): set_tool("")
func _result(why: String, good: String) -> bool:
	if why: ui.note(why, true); sound.play("no"); return false
	sound.play(good); return true
func drag_rect(m: Vector2) -> Rect2i:
	var b := tile(m); var a: Vector2i = drag_from if drag_from != null else b; var need: Vector2i = D.ROOMS[tool_kind].min
	var lo := Vector2i(mini(a.x, b.x), mini(a.y, b.y)); var size := Vector2i(absi(a.x - b.x) + 1, absi(a.y - b.y) + 1)
	if size.x < need.x: size.x = need.x
	if size.y < need.y: size.y = need.y
	return Rect2i(lo, size)
func _build(m: Vector2) -> void:
	var q := drag_rect(m); drag_from = null
	if _result(farm.build(tool_kind, q, side if turned else farm.best_side(tool_kind, q)), "build"):
		if not Input.is_key_pressed(KEY_SHIFT): set_tool("")
## What a room of this size would hold, shown while it is being drawn.
func _holds(q: Rect2i, have = null) -> String:
	if have: var n: int = farm._fits(have, q); return "" if n < 2 else T(", %d birth places") % n if have.kind == "farrow" else T(", holds %d mothers") % n if have.kind == "breed" else T(", holds %d pigs") % n
	var r := {"kind": tool_kind, "w": q.size.x, "h": q.size.y}
	match tool_kind:
		"grow": return T(", holds %d pigs") % int(q.size.x * q.size.y * 0.75)
		"farrow": return T(", %d birth places") % farm.crates(r)
		"breed": return T(", holds %d mothers") % int(q.size.x * q.size.y * D.BARN.breed.per + 0.001)
		"nursery", "finish": return T(", holds %d pigs") % int(q.size.x * q.size.y * D.BARN[tool_kind].per + 0.001)
	return ""
var _ghost_key := ""
func _show_ghost() -> void:
	ghost.visible = tool != "" and playing
	if not ghost.visible: ui.hint(""); _ghost_key = ""; return
	var m := get_viewport().get_mouse_position()
	if tool == "build":
		var q := drag_rect(m); var sd: int = side if turned else farm.best_side(tool_kind, q); var why: String = farm.why_not_build(tool_kind, q, sd)
		ui.hint(why if why else T("%d by %d tiles, $%d%s. Release to build, R turns the gate") % [q.size.x, q.size.y, farm.build_cost(tool_kind, q), _holds(q)], why != "")
		_ghost_box(q, Color(0.95, 0.25, 0.2, 0.45) if why else Color(0.35, 0.85, 0.45, 0.45), sd)
	elif tool == "item":
		var t := tile(m); var why: String = farm.why_not_item(tool_kind, t); ui.hint(why if why else T("Click to place the %s, $%d") % [D.ITEMS[tool_kind].name.to_lower(), D.ITEMS[tool_kind].cost], why != "")
		_ghost_box(Rect2i(t, Vector2i.ONE), Color(0.95, 0.25, 0.2, 0.45) if why else Color(0.35, 0.85, 0.45, 0.45), -1)
	elif tool in ["move", "size"]:
		var r = farm.room(pick_room) if pick_room else farm.room_at(tile(m))
		if pick_room and r == null: set_tool(""); return
		if pick_room == 0: ui.hint(T("Click the building you want to move") if tool == "move" else T("Click the building you want to make bigger or smaller")); _ghost_box(farm.rect(r) if r else Rect2i(tile(m), Vector2i.ONE), Color(0.95, 0.75, 0.25, 0.45), -1); return
		var q := shape_rect(m); var got := _check_shape(q); var same: bool = q == farm.rect(r) and got[1] == r.side; var cost: int = farm.refit_cost(r, q, got[1]); var price := T("costs %s") % ui.cash(cost) if cost > 0 else T("gives %s back") % ui.cash(-cost) if cost < 0 else T("free")
		if tool == "move": ui.hint(T("Move the mouse, and click where it should stand. R turns the building, G only its gate") if same else got[2] if got[2] else T("Click to put it here: %s. R turns the building, G only its gate") % price, not same and got[2] != "")
		elif same: ui.hint(T("Pull a side or a corner. A new tile costs %s, and you get %s back for one you give up. G turns the gate") % [ui.cash(farm.tile_price(r)), ui.cash(farm.tile_price(r) * D.MOVE.back)])
		else: ui.hint(got[2] if got[2] else T("%d by %d tiles%s: %s. %s") % [q.size.x, q.size.y, _holds(q, r), price, T("Let go to build it") if drag_from != null else T("Click to build it")], got[2] != "")
		_ghost_box(q, Color(0.95, 0.75, 0.25, 0.40) if same else Color(0.95, 0.25, 0.2, 0.45) if got[2] else Color(0.35, 0.85, 0.45, 0.45), got[1], tool == "size")
	else:
		var r = farm.room_at(tile(m)); ui.hint(T("Click a room to take it down. You get half the money back"))
		_ghost_box(farm.rect(r) if r else Rect2i(tile(m), Vector2i.ONE), Color(0.95, 0.45, 0.2, 0.45), -1)
func _ghost_box(q: Rect2i, c: Color, sd: int, knobs := false) -> void:
	var key := "%s%s%d%s" % [q, c, sd, knobs]
	if key == _ghost_key: return
	_ghost_key = key
	for n in ghost.get_children(): n.queue_free()
	var mid := Vector3(q.position.x + q.size.x / 2.0, 0.3, q.position.y + q.size.y / 2.0); M.part(ghost, M.box(q.size.x, 0.5, q.size.y), mid, M.mat(c, 0.9)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if knobs: for x in [0.0, 0.5, 1.0]: for z in [0.0, 0.5, 1.0]: if x != 0.5 or z != 0.5: M.part(ghost, M.ball(0.26), Vector3(q.position.x + x * q.size.x, 1.35, q.position.y + z * q.size.y), M.mat(Color("ffd23c"), 0.5, 0.5))
	if sd >= 0:
		var d: Vector2i = farm.door_of(q, sd); var o: Vector2 = Vector2(d) + Vector2(0.5, 0.5) + Vector2(farm.SIDES[sd]) * 0.75
		M.part(ghost, M.box(0.85, 0.12, 0.85), Vector3(o.x, 0.1, o.y), M.mat(Color("ffd23c"), 0.6, 0.6))

# ---------------------------------------------------------------- events from the farm
## While a manager runs the old farm, only what matters to the company reaches you elsewhere.
func _hush(kind: String, d: Dictionary) -> bool:
	if not farm.home_run() or firm.place == "farm" or kind.begins_with("co_") or kind.begins_with("riv") or kind.begins_with("ring"): return false
	if kind == "auto": return not (d.text.begins_with(T("Company: ")) or d.text.begins_with(T("Rivals: ")))
	return not kind in ["home", "news", "won", "tech", "season", "plant_fever", "plague_here", "built", "item", "removed", "guard", "hooked"]
func _on_event(kind: String, d: Dictionary) -> void:
	if ui == null: return
	if _hush(kind, d): if kind == "upgraded" and rooms.has(d.get("room", 0)): rooms[d.room].queue_free(); rooms.erase(d.room)
	if _hush(kind, d): return
	ui.farm_news(kind, d)
	match kind:
		"built", "item", "removed", "upgraded":
			if d.has("room") and rooms.has(d.room): rooms[d.room].queue_free(); rooms.erase(d.room)
			if kind == "upgraded": sound.play("chime"); ui.note(T("You now have a %s") % d.name.to_lower())
		"sold": sound.play("coin"); ui.pop("+$%d" % d.value, Vector3(d.x, 0.9, d.y), Color("f0cf7a"))
		"sent": sound.play("coin", -10.0); ui.pop(T("To your factory"), Vector3(d.x, 0.9, d.y), Color("cfe0d2"))
		"plot": sound.play("chime"); ui.note(T("The land is yours"))
		"hall": sound.play("chime", -4.0); ui.note(T("%s: %s") % [d.name, T("ready") if d.level == 1 else T("enlarged")])
		"plant_check": sound.play("radio"); ui.radio(T("The inspector is on the way to your factory."))
		"plant_open": sound.play("chime"); ui.offer(T("Your meat factory has its licence"), T("Look"), func(): ui._go(true); ui.open_plant())
		"plant_again": sound.play("chime"); ui.note(T("The tests are clear. Your factory is open again"))
		"plant_fever": sound.play("no"); ui.offer(T("African swine fever at your factory. %d pigs are lost, and it is closed") % d.n, T("See"), func(): ui._go(true); ui.open_plant())
		"lorry_dock": sound.at("lorry", D.DOCK_IN if d.side == "in" else D.DOCK_OUT, Plant.DOCK_Z, -7.0)
		"hooked": plant.hooked(d.id)
		"meat_sold": if d.value >= 1.0: sound.at("coin", D.DOCK_OUT, Plant.DOCK_Z, -5.0); if d.value >= 1.0: ui.pop("+$%d" % d.value, Vector3(D.DOCK_OUT, 1.9, Plant.DOCK_Z), Color("f0cf7a"))
		"scooped": sound.at("scoop", d.x, d.y, -8.0)
		"poured": _room_sound("pour", d.room, -5.0)
		"truck": sound.at("lorry", D.TRUCK_STOP.x, D.TRUCK_STOP.y, -3.0)
		"born": sound.at("baby", d.x, d.y, -3.0); ui.pop("+1", Vector3(d.x, 0.7, d.y), Color("e6c3bb"))
		"case": ui.new_case(d)
		"story": ui.story_news(d)
		"cured": sound.at("snort", d.x, d.y, -4.0); ui.pop(T("Cured"), Vector3(d.x, 0.9, d.y), Color("b5d6b4"))
		"jabbed": sound.at("snort", d.x, d.y, -4.0); ui.pop(T("Protected"), Vector3(d.x, 0.9, d.y), Color("b3d0df"))
		"mated": sound.at("nurse", d.x, d.y, -3.0); ui.pop(T("Expecting"), Vector3(d.x, 0.9, d.y), Color("e6c3bb"))
		"helped": sound.at("nurse", d.x, d.y, -2.0); ui.pop(T("Well done"), Vector3(d.x, 0.9, d.y), Color("b5d6b4"))
		"farrow": sound.play("radio"); ui.note(T("%s is giving birth") % d.name)
		"litter": sound.play("chime"); ui.note(T("%s has %d healthy piglets") % [d.name, d.n])
		"lost": if not d.piglet: ui.note(T("%s has died. Treat sick pigs sooner") % d.name, true)
		"feed_in": sound.play("pour"); ui.note(T("%d sacks of feed are in the store") % d.n)
		"no_feed": sound.play("no"); ui.note(T("The feed store is empty. Order more in Feed"), true)
		"no_meds": sound.play("no"); ui.note(T("No medicine left. Buy more in Medicine"), true)
		"hired": sound.play("chime"); ui.note(T("%s has joined. %s: %s") % [d.name, D.QUIRKS[d.quirk].name, D.QUIRKS[d.quirk].text.to_lower()])
		"step": sound.play("chime"); ui.step_done(d.text, d.reward)
		"radio": sound.play("radio"); ui.radio(d.text)
		"tip": ui.tip(d.text)
		"aid": sound.play("chime"); ui.note(T("The neighbour is sending %s. The village is talking about it") % ({"feed": T("%d sacks of bran for your hungry pigs"), "meds": T("%d doses of medicine for your sick pigs"), "pigs": T("%d young pigs to get you going again")}[d.kind] % d.n))
		"weather":
			if d.kind in ["storm", "heat", "cold", "snow"]: sound.play("radio"); ui.radio(T("Weather: ") + {"storm": T("a storm is here. Gates take a beating, so check for Mend gate signs."), "heat": T("a heatwave. Hot pigs eat less and grow slowly."), "cold": T("a cold snap. Cold pigs eat more and grow slowly."), "snow": T("snow is on the way. Keep the piglets warm.")}[d.kind])
		"season": sound.play("chime", -4.0); ui.radio([T("Spring is here. The peach trees are in blossom."), T("Summer is here. Fans and mud showers keep pigs growing."), T("Autumn is here. The rice is turning gold."), T("Winter is here. Stoves and straw keep pens warm.")][d.season])
		"news": sound.play("radio"); ui.radio(d.text)
		"order": sound.play("chime"); ui.note(T("%s order: %d pigs in %s. Bonus %s") % [d.name, d.want, ui.clock(d.days * D.DAY), ui.cash(d.bonus)])
		"order_done": sound.play("coin"); sound.play("chime"); ui.step_done(T("the %s order") % d.name, d.bonus)
		"order_missed": ui.note(T("The festival order is closed. You sent %d of %d pigs") % [d.got, d.want])
		"festival": sound.play("chime"); ui.radio(T("%s! %s") % [d.name, d.text])
		"gate_broken": _room_sound("gate", d.room, 2.0); ui.note(T("A gate has broken. Your team will mend it"), true)
		"escaped": sound.at("gate", d.x, d.y, 0.0); sound.at("squeal", d.x, d.y); ui.note(("%s%s" if Lang.code == "zh" else "%s %s") % [d.name, T("has worked out how to open the gate") if d.clever else T("has escaped")], true)
		"cabbage": sound.at("crunch", d.x, d.y, -2.0); ui.pop(T("-$%d cabbage") % D.CABBAGE_COST, Vector3(d.x, 0.9, d.y), Color("ffb4a8"))
		"caught": sound.at("squeal", d.x, d.y, -3.0); ui.pop(T("Caught"), Vector3(d.x, 0.9, d.y), Color("b5d6b4"))
		"mended": _room_sound("hammer", d.room, -2.0); ui.note(T("The gate is as good as new"))
		"guard": sound.play("chime"); ui.note(T("%s: done") % d.name); if d.get("id", "") == "filter": _barn_gear()
		"gate_shut": ui.note(T("The farm gate is closed. Nobody new comes in") if d.on else T("The farm gate is open again"))
		"inspect_soon": sound.play("radio"); ui.radio(T("The inspector visits in %s. Your team can still tidy up.") % ui.clock(d.secs))
		"inspect_here": sound.play("chime", -4.0); ui.note(T("The inspector has arrived"))
		"inspected":
			sound.play("chime" if d.mark in ["A", "B"] else "no"); ui.offer(T("The inspector gave you %s %s%s") % [T("an") if d.mark == "A" else T("a"), d.mark, T(". There is a fine of %s") % ui.cash(d.fine) if d.fine else T(". The first visit has no fine") if d.first and d.mark == "D" else ""], T("See why"), ui.open_care)
		"moan": sound.play("radio")
		"answered": ui.note(T("%s goes home %s") % [d.who, T("happier") if d.how != "no" else T("and tells the whole street")], d.how == "no")
		"brought": sound.play("chime", -6.0); ui.note(T("A neighbour brought %s home") % d.name)
		"quarantine": ui.note(T("%d new pig%s in quarantine for 14 days") % [d.n, T(" is") if d.n == 1 else T("s are")])
		"plague_news": sound.play("radio"); ui.radio(T("African swine fever has been found at %s.") % d.where)
		"plague_area": sound.play("no"); ui.note(T("African swine fever is in your area now"), true)
		"plague_here": sound.play("no"); ui.note(T("%s has African swine fever") % d.name, true)
		"plague_case": ui.note(T("%s has caught African swine fever too") % d.name, true)
		"removed_pig": ui.pop(T("+$%d from the vets") % d.value, Vector3(d.x, 0.9, d.y), Color("d9c3cf"))
		"tested": sound.play("chime" if d.found == 0 else "no", -4.0); ui.note(T("Tested %d pigs. %s") % [d.n, T("All clear, as far as a test can tell") if d.found == 0 else T("1 has it") if d.found == 1 else T("%d have it") % d.found], d.found > 0)
		"cleared": ui.note(T("The pen has been cleared"))
		"plague_over": sound.play("chime"); ui.plague_over(d)
		"year": sound.play("chime"); ui.year_report(d)
		"weaned": ui.note(T("%d piglets moved out%s") % [d.n, T(", %d are waiting for space") % d.left if d.left else ""])
		"won": sound.play("chime"); ui.won(d.goal)
		"tech": _barn_gear(); sound.play("chime"); ui.offer(T("%s: ready to use") % d.name, T("Look"), ui.open_control if d.id in D.AI and farm.modern() else ui.open_build if d.id in ["line", "climate", "robot", "barn", "biogas", "smart", "works"] else ui.open_tech)
		"group":
			sound.play("grunt", -2.0); ui.note({"birth": T("%d mothers move to the %s"), "wean": T("%d piglets move to the %s"), "finish": T("%d pigs move to the %s")}[d.what] % [d.n, d.to.left(1).to_lower() + d.to.substr(1)] if d.n != 1 else T("One %s moves to the %s") % [{"birth": T("mother|moves"), "wean": T("piglet|moves"), "finish": T("pig|moves")}[d.what], d.to.left(1).to_lower() + d.to.substr(1)])
		"lot_done": if d.lot.sold > 4: sound.play("coin", -6.0); ui.offer(T("A group of %d is sold. It made %s") % [d.lot.n, ui.cash(d.profit)], T("See"), ui.open_control)
		"false_alarm": ui.note(T("False alarm. %s is healthy") % d.name)
		"carried":
			sound.play("no"); var how: String = T("You carried %s into %s: no shower") % [d.ill, d.to] if d.you else T("%s carried %s into %s: no shower") % [d.name, d.ill, d.to]
			if farm.s.hyg.rule != "every": ui.offer(how, T("Everybody showers"), func(): ui.ok(farm.set_showers("every"), "chime"))
			else: ui.note(how)
		"rescue": sound.play("no"); ui.offer((T("The bank pays your bills of %s and sends %d sacks of feed. It goes on your loan") % [ui.cash(d.sum), d.n]) if d.n else T("The bank pays your bills of %s. It goes on your loan") % ui.cash(d.sum), T("Open Money"), func(): ui._go(true); ui.open_money())
		"tight": sound.play("no"); ui.offer(T("The money runs out before your first pigs are ready"), T("What can I do?"), func(): ui._go(true); ui.open_money())
		"washed": sound.play("chime", -4.0); ui.note(T("%s is clean") % d.name)
		"cut": sound.play("no"); ui.offer(T("The storm has cut the power to your barns"), T("Fix it"), ui.open_control)
		"power_ok": ui.note(T("The storm cut the power, and your generator took over"))
		"power_on": sound.play("chime"); ui.note(T("The power is back"))
		"offers": if not farm.s.auto.sign and farm.s.offers and farm.s.done.has("pigs") and farm.s.deals.size() < D.MAX_DEALS: sound.play("chime", -6.0); ui.offer(T("Buyers have new contracts for you"), T("See them"), func(): ui._shop = "deals"; ui.open_sell())
		"deal_signed": sound.play("chime"); ui.note(T("Signed with %s. The pigs leave when they are ready") % d.name)
		"deal_done": sound.play("coin"); sound.play("chime"); ui.step_done(T("the contract with %s. Your good name grows") % d.name, 0)
		"deal_missed": ui.note(T("The contract with %s has ended. You sent %d of %d pigs%s") % [d.name, d.got, d.want, T(" and paid a fine of $%d") % d.fine if d.fine else ""], true)
		"shot": sound.at("snort", d.x, d.y, -4.0); ui.pop(d.what, Vector3(d.x, 0.9, d.y), Color("b3d0df"))
		"piglet": sound.at("baby", d.x, d.y, -8.0)
		"no_cure": sound.at("snort", d.x, d.y, -4.0); ui.note(T("The cheap drug did not work on %s") % d.name, true)
		"drug": ui.note(d.text, d.get("bad", false))
		"stuck": sound.play("no"); ui.offer(T("%s's birth is stuck") % d.name, T("See"), func(): ui.open_pig(d.id))
		"still_stuck": if not farm.s.auto.vet: sound.play("no", -4.0); ui.offer(T("%s: %s") % [d.name, T("she is too tired to push") if d.why == "tired" else T("a piglet lies across the way")], T("Choose"), func(): ui.open_pig(d.id))
		"unstuck": sound.at("nurse", d.x, d.y, -2.0); ui.pop(T("The birth goes on"), Vector3(d.x, 0.9, d.y), Color("b5d6b4"))
		"stillborn": ui.pop("-1", Vector3(d.x, 0.8, d.y), Color("d9b7ae"))
		"birth_lost": ui.note(T("%s lost the rest of her litter. She needs treatment") % d.name, true)
		"prolapse": sound.play("no"); if not farm.s.auto.vet: ui.offer(T("%s has a prolapse and needs a surgeon") % d.name, T("Choose"), func(): ui.open_pig(d.id))
		"hernia_bad": ui.note(T("%s's hernia turned bad") % d.name, true)
		"put_down": ui.note(T("%s was put down") % d.name)
		"op_ordered": if d.own: ui.note(T("%s is on the surgeon's list") % d.name)
		"surgeon_called": sound.play("radio", -4.0); ui.note(T("%s is on the way to your farm") % d.name)
		"op_done": sound.play("chime" if d.good else "no", -4.0); ui.note(d.text, not d.good)
		"dealer": sound.play("radio"); ui.note(T("A man with a cool box is at your gate"))
		"dealt": ui.note({"report": T("You reported him. The county thanks you with $%d") % D.DEALER.prize, "no": T("He shrugs, and walks on"), "buy": T("The powder is in the feed. Nobody saw anything")}[d.how], d.how == "buy")
		"residue": sound.play("no"); ui.note(T("The slaughterhouse found %s in %s. No money, and a fine of %s") % [T(d.drug), d.name, ui.cash(d.fine)], true)
		"caught_powder": sound.play("no"); ui._dialog(T("The load was tested"), [T("The slaughterhouse found clenbuterol, and destroyed the whole load."), T("You pay a fine of %s, and the inspector gives you a D.%s") % [ui.cash(d.fine), T(" %d contract%s cancelled.") % [d.deals, T(" is") if d.deals == 1 else T("s are")] if d.deals else ""], T("Your other pigs have to wait 30 days before you can sell them.")], [[T("I understand"), func(): pass]])
		"co_found": sound.play("chime"); ui.note(T("%s is founded. Your first building site is waiting") % d.name)
		"co_site": sound.play("chime"); if firm.place != "site": ui.offer(T("Your site in %s is ready to build on") % d.name, T("Go there"), func(): ui.see(d.id))
		"co_hq": sound.play("chime"); ui.note(T("%s: you can look after %d sites now") % [d.name, d.sites])
		"co_dept": sound.play("chime"); ui.note(T("%s: %s") % [d.name, farm.low(d.text) if not d.text.begins_with("AI") else d.text])
		"co_start": _firm_sound("hammer", d.site, d.unit, -4.0)
		"co_built":
			sound.play("chime")
			if firm.place == "site" and firm.sid == d.site: ui.note(T("%s: ready") % d.name)
			else: ui.offer(T("%s in %s is ready") % [d.name, d.where], T("Look"), func(): ui.see(d.site))
		"co_sold":
			sound.play("coin", -4.0)
			if firm.place == "site" and firm.sid == d.site and firm.units.has(d.unit): ui.pop(T("+%s for %s pigs") % [ui.cash(d.net), ui.num(d.n)], firm.top_of(farm.unit(farm.site(d.site), d.unit)), Color("f0cf7a"))
			elif farm.s.co.n.groups <= 3: ui.offer(T("Your company sold %s pigs, and made %s") % [ui.num(d.n), ui.cash(d.net)], T("See"), ui.open_company)
		"co_chief": sound.play("chime"); ui.note(T("%s runs %s now") % [d.name, d.where])
		"co_ill": if not d.auto and not farm.s.auto.company: sound.play("no", -4.0); ui.offer(T("%s. %s") % [d.where, d.what], T("Treat, %s") % ui.cash(farm.treat_cost(farm.site(d.site))), func(): ui.ok(farm.treat_site(d.site), "chime"))
		"co_fever": sound.play("no"); if d.first or not farm.s.auto.company: ui.offer(T("African swine fever! %s") % d.where, T("Act now"), func(): ui.see(d.site, true))
		"co_cleared": ui.note(T("%s cleared") % (T("1 floor is") if d.n == 1 else T("%d floors are") % d.n))
		"co_tested": sound.play("chime" if d.found == 0 else "no", -4.0); ui.note(T("The tests found nothing new") if d.found == 0 else T("The tests found it on %s more") % (T("1 floor") if d.found == 1 else T("%d floors") % d.found), d.found > 0)
		"co_over":
			sound.play("chime")
			if farm.s.auto.company: ui.note(T("Swine fever is gone from %s. %s pigs were lost") % [d.where, ui.num(d.lost)])
			else: ui.fever_over(d)
		"co_ahead_over": ui.note(T("Your fixed price has ended"))
		"co_loan": sound.play("coin"); ui.note(T("The bank lends you %s") % ui.cash(d.n))
		"co_listed": sound.play("chime"); ui.step_done(T("your company is on the stock exchange, for %s") % ui.cash(d.n), 0)
		"riv_matter":
			if not farm.s.auto.rivals: sound.play("chime"); var m: Dictionary = farm.matter(d.id); if m: ui.ask_rival(m)
		"riv_news": _rival_news(d)
		"riv_bids": sound.play("chime" if d.won else "no", -4.0); ui.envelopes(d)
		"riv_rank": sound.play("chime"); ui.step_done((T("you passed %s and are number %d of %d") % [d.passed, d.place, d.of]) if d.place > 1 else T("you run the largest pig company in the country"), 0); _boards_t = 0.0
		"riv_dinner": sound.play("chime"); ui.note((D.DINNER[d.line]))
		"riv_swap": ui.note(T("New boars from %s have arrived. Every company pig grows 1%% faster") % farm.rival_name(d.r))
		"riv_lure": ui.offer(T("%s left %s and wants to work for you") % [d.name, farm.rival_name(d.r)], T("Choose a site"), func(): ui.open_company())
		"riv_bought": sound.play("coin"); ui.bought(d.r)
		"riv_show": sound.play("no" if d.gone or d.place > 3 else "chime"); ui.show_over(d)
		"auto": ui.note(d.text)
		"land":
			sound.play("chime")
			if not farm.s.auto.land: ui.offer((T("You own %s now") if d.how == "own" else T("You rent %s now")) % farm.low(d.name), T("See it"), func(): ui.see_land(d.id); ui.open_grow("land"))
		"land_left": ui.note(T("You gave up %s") % farm.low(d.name))
		"sown": ui.note(T("%s: sown on %s") % [d.name, farm.low(d.land)])
		"harvest": sound.play("scoop"); ui.note(T("Harvest: ") + d.name + T(". ") + (T("%d sacks in the store") % d.sacks if d.sacks else "") + (T(", ") if d.sacks and d.cash else "") + ("+" + ui.cash(d.cash) if d.cash else ""))
		"raise": sound.play("chime"); ui.note(T("%d pigs from %s are on the way. They paid %s at once") % [d.n, farm.rival_name(d.r), ui.cash(d.up)])
		"raise_out": ui.note(T("%s fetches %d pigs. They look good") % [farm.rival_name(d.r), d.n])
		"raise_done": sound.play("coin"); sound.play("chime" if d.plus else "no"); ui.note(T("%s is happy: %d of %d pigs came back. You earned %s, bonus included") % [farm.rival_name(d.r), d.got, d.n, ui.cash(d.all)] if d.plus else T("%s counts %d of %d pigs. You earned %s%s") % [farm.rival_name(d.r), d.got, d.n, ui.cash(d.all), T(", after a fine of %s") % ui.cash(d.fine) if d.fine else ""], d.plus == 0)
		"permit_ask": sound.play("click"); ui.note(T("The office is looking at your papers: %s") % farm.low(d.name))
		"permit": sound.play("chime"); ui.offer(T("%s: granted. %s") % [d.name, d.opens], T("Look"), func(): ui.open_grow("permits"))
		"ring": if not farm.s.auto.calls: sound.play("chime")
		"ring_done": sound.play("coin" if d.cash else "chime", -3.0); ui.note(d.text + (T(". +%s") % ui.cash(d.cash) if d.cash else ""))
		"ring_over": ui.note(T("All the fans are on again"))
		"refit": ui.note(T("%s has its new place") % d.name if d.bigger == 0 else T("%s is bigger now") % d.name if d.bigger > 0 else T("%s is smaller now") % d.name)
		"co_field": sound.play("chime"); ui.note(T("The field next to your site in %s is yours. Room for two more buildings") % d.name)
		"co_abroad": sound.play("chime"); ui.note(T("%s buys your pork from today") % d.name)
		"co_moved": sound.play("lift"); ui.note(T("The two buildings changed places") if d.swap else T("%s walks to its new plot") % d.name)
		"co_floor_off": sound.play("hammer"); ui.note(T("%s has one floor less") % d.name)
		"home":
			sound.play("chime"); if d.on: ui.step_done(T("%s runs the old farm now") % d.name + (T(". Your company had already met %d of its goals") % d.met.size() if d.met else ""), int(d.gift))
			else: ui.note(T("You run the old farm yourself again. Everything is as you left it"))
		"home_ask": sound.play("chime"); ui.offer(T("Your company has outgrown the old farm"), T("Look"), ui.ask_home)
		"co_order": if not farm.s.auto.company: sound.play("chime", -4.0); ui.offer(T("%s: %s pigs, %.1f%% above the market") % [d.name, ui.num(d.n), d.plus * 100.0], T("See"), ui.open_orders)
		"co_order_take": sound.play("click"); ui.note(T("Order taken: %s") % d.name)
		"co_order_done": sound.play("coin"); sound.play("chime"); ui.step_done(T("the order of %s, for %s extra") % [d.name, ui.cash(d.paid)], 0)
		"co_order_late": sound.play("no"); ui.note(T("%s did not get %s of the pigs they ordered. You pay %s") % [d.name, ui.num(d.n), ui.cash(d.fine)], true)
		"co_find": sound.play("snort" if d.good else "no", -3.0); ui.note(d.text, not d.good)
		"co_fixed": sound.play("hammer", -6.0); ui.note(T("Put right: %s") % d.text)
		"co_full": ui.offer(T("%s: as heavy as they get, so they are sold now") % d.where, T("See"), func(): ui.open_unit(d.site, d.unit))

# ---------------------------------------------------------------- rivals
var _news_t := -99.0
var _boards_t := 0.0
var _boards := {}                # where -> {key, node}
## Big news always, and small news now and then.
func _rival_news(d: Dictionary) -> void:
	var big: bool = d.k in ["bust", "tender_done", "tender_missed", "tender_won", "caught", "gone", "stays", "war", "war_won", "war_over", "land", "auction_won", "offer"]; var mine: bool = d.k in ["bought", "show"]
	if mine or (not big and (farm.s.t - _news_t < 75.0 or (farm.s.grade < 1 and not farm.s.co.own))): return
	_news_t = farm.s.t; if d.k in ["tender_done", "auction_won", "war_won"]: sound.play("coin")
	elif d.k in ["tender_missed", "caught", "gone"]: sound.play("no")
	var bad: bool = d.k in ["tender_missed", "caught", "gone", "war", "land", "offer"]; if big and (bad or d.k in ["tender_done", "tender_won", "war_won", "auction_won", "stays"]): ui.note(farm.news_text(d).trim_suffix(".").trim_suffix("\u3002"), bad)
	else: ui.radio(T("Pig news: ") + farm.news_text(d))
## The advertising boards by the road change every now and then.
func _show_boards(dt: float) -> void:
	_boards_t -= dt; if _boards_t > 0.0: return
	_boards_t = 45.0; var list: Array = farm.busy_rivals(); if list.is_empty(): return
	var first: bool = farm.s.co.own and farm.my_place() == 1; var turn := int(farm.s.t / 45.0)
	var si = farm.site(firm.sid) if firm.sid else null; var here: Array = farm.rivals_in(si.reg) if si else []
	for q in [["farm", Vector3(36.0, 0, 18.9), "" if first and turn % 2 == 0 else list[turn % list.size()], self], ["site", firm.SITE + Vector3(47.0, 0, 22.0), "" if first and turn % 2 else here[turn % here.size()] if here else list[0], firm]]:
		if _boards.has(q[0]) and _boards[q[0]].key == q[2] and is_instance_valid(_boards[q[0]].node): continue
		if _boards.has(q[0]) and is_instance_valid(_boards[q[0]].node): _boards[q[0]].node.queue_free()
		var n: Node3D = Boards.board(q[2], farm.s.co.name if farm.s.co.own else ""); n.position = q[1]; q[3].add_child(n); _boards[q[0]] = {"key": q[2], "node": n}
