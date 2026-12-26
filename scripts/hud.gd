extends CanvasLayer
## What is always on screen: the numbers at the top, the tool bar, the goal cards, messages and the signs over pens.
## ui.gd adds the side panel and the full-screen messages.
const D = preload("res://scripts/data.gd")
const Lang = preload("res://scripts/lang.gd")
static func T(s: String) -> String: return Lang.t(s)
const M = preload("res://scripts/models.gd")
const Icon = preload("res://scripts/icon.gd")
const Sign = preload("res://scripts/sign.gd")
const Graph = preload("res://scripts/graph.gd")
const YearStrip = preload("res://scripts/yearstrip.gd")
const Web = preload("res://scripts/web.gd")
const INK := Color("20262a")
const DIM := Color("626c72")
const PAPER := Color("f8f7f4")
const SOFT := Color("eae9e4")
const PINK := Color("c08457")
const PLUM := Color("23292d")
const YEL := Color("e3ae45")
const GREEN := Color("5a8f63")
const RED := Color("b9443a")

var main
var sel_pig := 0
var sel_person := 0
var _root: Control
var _signs: Control
var _panel: PanelContainer
var _box: VBoxContainer
var _title: Label
var _scroll: ScrollContainer
var _view: Callable              # draws the open panel again
var _key: Callable               # changes when the open panel must be redrawn
var _last := ""
var _live: Array = []
var _live_t := 0.0
var _pins := {}
var _tab := "young"
var _pick := ""                  # breed chosen on the title screen
var _hint: Label
var _notes: VBoxContainer
var _goal: PanelContainer
var _side: VBoxContainer
var _order: PanelContainer
var _next: PanelContainer
var _over: Control
var _faces := {}
var _hud := {}
var _bar: Control
var bold: Font
var body: Font

static var _sheet: FontFile
static func _letters(file: String) -> FontFile:
	var w := FontFile.new(); w.data = FileAccess.get_file_as_bytes("res://assets/font/%s.ttf" % file); w.antialiasing = TextServer.FONT_ANTIALIASING_GRAY; w.generate_mipmaps = true; return w
## Rare Chinese characters, which somebody may use in a name, come a little later.
static func rare() -> void: if _sheet and _sheet.fallbacks.is_empty() and FileAccess.file_exists("res://assets/font/sc500all.ttf"): _sheet.fallbacks = [_letters("sc500all")]
## Letters come from the computer's own fonts, Chinese ones too. A browser cannot lend its fonts to a game, so the web version brings its own.
static func _font(weight: int) -> Font:
	if Web.on:
		if not _sheet: _sheet = _letters("sc500"); rare()
		if weight != 700: return _sheet
		var thick := FontVariation.new(); thick.base_font = _sheet; thick.variation_embolden = 0.75; var w := _letters("sc700"); w.fallbacks = [thick]; return w
	var f := SystemFont.new(); f.font_names = PackedStringArray(["Avenir Next", "Segoe UI", "Noto Sans"]); f.font_weight = weight
	var zh := SystemFont.new(); zh.font_names = PackedStringArray(["Hiragino Sans GB", "Microsoft YaHei", "Noto Sans CJK SC", "Heiti SC"]); zh.font_weight = weight
	var v := FontVariation.new(); v.base_font = zh; v.variation_embolden = 0.75 if weight == 700 else 0.0; f.fallbacks = [v]; return f

func _ready() -> void:
	bold = _font(700); body = _font(500)
	_root = Control.new(); _root.set_anchors_preset(Control.PRESET_FULL_RECT); _root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_root)
	var th := Theme.new(); th.default_font = body; th.default_font_size = 15; th.set_color("font_color", "Label", INK); _root.theme = th
	th.set_stylebox("panel", "TooltipPanel", sb(PLUM, 10, 13, 9)); th.set_color("font_color", "TooltipLabel", PAPER); th.set_font_size("font_size", "TooltipLabel", 15)
	_signs = Control.new(); _signs.set_anchors_preset(Control.PRESET_FULL_RECT); _signs.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(_signs)
	_make_hud(); _make_panel()
	_over = Control.new(); _over.set_anchors_preset(Control.PRESET_FULL_RECT); _over.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(_over)

# ---------------------------------------------------------------- building blocks
func sb(c: Color, r := 12, px := 12, py := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(roundi(r * 0.42)); s.content_margin_left = px; s.content_margin_right = px; s.content_margin_top = py; s.content_margin_bottom = py; s.anti_aliasing_size = 0.6
	if c == PLUM: s.bg_color.a = 0.94
	if c in [PAPER, PLUM]: s.shadow_color = Color(0, 0, 0, 0.22); s.shadow_size = 7; s.shadow_offset = Vector2(0, 2)
	return s
## Breaks a long explanation into lines for a tooltip.
static func lines(t: String, width := 44) -> String:
	var out := ""; var n := 0
	if Lang.code == "zh":
		for c in t: out += "\n" if n >= width / 2 and not c in "，。、；：！？”）" else ""; n = 1 if out.ends_with("\n") else n + 1; out += c
		return out
	for w in t.split(" "):
		if n + w.length() > width: out += "\n"; n = 0
		elif n: out += " "; n += 1
		out += w; n += w.length()
	return out
func text(t: String, size := 15, c := INK, heavy := false, wrap := false) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if heavy: l.add_theme_font_override("font", bold)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
func row(gap := 8) -> HBoxContainer: var h := HBoxContainer.new(); h.add_theme_constant_override("separation", gap); return h
func col(gap := 6) -> VBoxContainer: var v := VBoxContainer.new(); v.add_theme_constant_override("separation", gap); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; return v
func card(c := SOFT, r := 12, px := 12, py := 10) -> PanelContainer: var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", sb(c, r, px, py)); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.mouse_filter = Control.MOUSE_FILTER_PASS; return p
func button(t: String, f: Callable, look := "main", size := 15) -> Button:
	var b := Button.new(); b.text = t; b.add_theme_font_override("font", bold); b.add_theme_font_size_override("font_size", size); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size.y = 38
	var base: Color = {"main": YEL, "soft": Color("dddcd5"), "red": Color("e6c3b9"), "green": Color("c3d8c3"), "on": PINK}[look]
	for st in [["normal", base], ["hover", base.lightened(0.18)], ["pressed", base.darkened(0.1)], ["disabled", Color("e4e3dd")]]: b.add_theme_stylebox_override(st[0], sb(st[1], 10, 12, 6))
	for n in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(n, INK)
	b.add_theme_color_override("font_disabled_color", Color("a3a49e")); b.pressed.connect(func(): main.sound.play("click"); f.call())
	return b
func _portrait(breed: String) -> Texture2D:
	var v := SubViewport.new(); v.size = Vector2i(300, 220); v.own_world_3d = true; v.transparent_bg = true; v.msaa_3d = Viewport.MSAA_4X; v.render_target_update_mode = SubViewport.UPDATE_ONCE; add_child(v)
	var p := M.pig(breed); p.rotation.y = 0.72; v.add_child(p)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-42, 28, 0); l.light_energy = 1.45; l.shadow_enabled = true; v.add_child(l)
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0, 0, 0, 0); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("fff3ea"); e.ambient_light_energy = 0.62; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_white = 2.5; e.tonemap_exposure = 0.6 if Web.simple() else 1.0; var w := WorldEnvironment.new(); w.environment = e; v.add_child(w)
	var c := Camera3D.new(); c.fov = 19.5; v.add_child(c); c.look_at_from_position(Vector3(0.1, 0.95, 2.75), Vector3(0.05, 0.37, 0)); _again(v)
	return v.get_texture()
## Right after a change of language the first drawing of a portrait comes out wrong, so each one is drawn once more a moment later.
func _again(v: SubViewport) -> void:
	for i in 3: await get_tree().process_frame
	if is_instance_valid(v): v.render_target_update_mode = SubViewport.UPDATE_ONCE
func face(breed: String, w := 96.0) -> TextureRect:
	if not _faces.has(breed): _faces[breed] = _portrait(breed)
	var t := TextureRect.new(); t.texture = _faces[breed]; t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.custom_minimum_size = Vector2(w, w * 0.73); t.mouse_filter = Control.MOUSE_FILTER_IGNORE; return t
func cash(n: float) -> String:
	var a := str(absi(int(round(n)))); var o := ""
	while a.length() > 3: o = "," + a.right(3) + o; a = a.left(a.length() - 3)
	return ("-$" if n < -0.5 else "$") + a + o
func clock(sec: float) -> String:
	if sec == INF: return T("not growing")
	return "%d:%02d" % [int(sec) / 60, int(sec) % 60]
func meter(name: String, get_value: Callable, c := GREEN, warn := 0.3) -> Control:
	var h := row(10); var l := text(name, 14, DIM); l.custom_minimum_size.x = 92; h.add_child(l); var g := Graph.new(c, 11.0); h.add_child(g); var n := text("", 14); n.custom_minimum_size.x = 42; n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(n)
	_live.append(func(): var v: float = get_value.call(); g.put(v, RED if v < warn else c); n.text = "%d%%" % roundi(v * 100))
	return h
func traits(b: Dictionary, w := 74.0) -> Control:
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 3); g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for t in D.TRAITS: var l := text(t[1], 13, DIM); l.custom_minimum_size.x = w; g.add_child(l); var m := Graph.new(PINK, 8.0); m.put((b[t[0]] - 0.55) / 1.1, PINK if t[0] != "eat" else Color("b08f68")); g.add_child(m)
	return g
func ok(why: String, good := "click") -> bool:
	if why: note(why, true); main.sound.play("no"); return false
	main.sound.play(good); refresh(); return true
## True while the screen shows the company and not the farm, see firmui.gd.
func _firm_view() -> bool: return false
func typing() -> bool: return get_viewport().gui_get_focus_owner() is LineEdit

# ---------------------------------------------------------------- always on screen
func _make_hud() -> void:
	var top := PanelContainer.new(); top.add_theme_stylebox_override("panel", sb(PLUM, 16, 16, 9)); top.position = Vector2(16, 14); _root.add_child(top); _hud.top = top
	var h := row(20); top.add_child(h)
	for i in [["money", T("Money"), 100, T("Your cash. Open Money to see what earns and what costs.")], ["price", T("Pork price"), 84, T("What the market pays for a kilo of pig. The usual price is $%.2f. A contract fixes your price, whatever the market does.") % D.MARKET.base], ["feed", T("Feed sacks"), 78, T("Sacks in your feed store, and how many fit. Autopilot orders more before you run out.")], ["meds", T("Medicine"), 66, T("Doses in the chest. Each cure uses one.")], ["rep", T("Good name"), 76, T("How much people trust you. It rises with healthy pigs and finished contracts, and falls when pigs die or run off. A better name brings better prices and buyers.")], ["care", T("Care grade"), 74, T("The inspector's grade for how you treat your pigs, from A to D. It changes the price of every pig. Open Care to see why.")]]:
		var v := col(0); v.custom_minimum_size.x = i[2]; v.mouse_filter = Control.MOUSE_FILTER_STOP; v.tooltip_text = lines(i[3]); var a := text("", 21 if i[0] == "money" else 19, YEL if i[0] == "money" else PAPER, true); v.add_child(a); var under := text(i[1], 13, Color("a9b2b7")); v.add_child(under); h.add_child(v); _hud[i[0]] = a; _hud["u_" + i[0]] = under
	var g := Graph.new(PINK, 34.0); g.custom_minimum_size.x = 96; g.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; h.add_child(g); h.move_child(g, 2); _hud.graph = g
	var chip := button("", Callable(self, "open_calendar")); chip.tooltip_text = T("Weather and season. Click for the calendar."); chip.custom_minimum_size = Vector2(214, 61); chip.position = Vector2(662, 14); _root.add_child(chip); _hud.chip = chip
	for st in [["normal", PLUM], ["hover", PLUM.lightened(0.12)], ["pressed", PLUM.darkened(0.15)]]: chip.add_theme_stylebox_override(st[0], sb(st[1], 16))
	var ch := row(12); ch.position = Vector2(16, 9); ch.mouse_filter = Control.MOUSE_FILTER_IGNORE; chip.add_child(ch); _hud.sky = Icon.new("clear", 34, YEL); _hud.sky.size_flags_vertical = Control.SIZE_SHRINK_CENTER; ch.add_child(_hud.sky)
	var cv := col(0); cv.mouse_filter = Control.MOUSE_FILTER_IGNORE; ch.add_child(cv); _hud.temp = text("", 19, PAPER, true); _hud.date = text("", 13, Color("a9b2b7")); cv.add_child(_hud.temp); cv.add_child(_hud.date)
	var tr := row(8); tr.set_anchors_preset(Control.PRESET_TOP_RIGHT); tr.grow_horizontal = Control.GROW_DIRECTION_BEGIN; tr.offset_top = 14; tr.offset_right = -16; tr.offset_left = -16; _root.add_child(tr); _hud.right = tr
	for i in [["pause", func(): main.toggle_pause()], ["sound", func(): main.sound.on = not main.sound.on; refresh()], ["music", func(): main.music.flip(); refresh()], ["help", func(): call("help")]]:
		var b := _square(i[0], i[1], 46); b.tooltip_text = {"pause": T("Pause or go on. Space does the same."), "sound": T("Sound on or off"), "music": T("Music on or off"), "help": T("How to play, and what the signs mean")}[i[0]]; tr.add_child(b); _hud["b_" + i[0]] = b.get_child(0)
	_side = col(8); _side.position = Vector2(16, 90); _side.custom_minimum_size.x = 300; _side.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(_side)
	_goal = card(PAPER, 14, 14, 11); _goal.custom_minimum_size.x = 300; _side.add_child(_goal); _order = card(Color("f1e3dd"), 14, 14, 11); _order.visible = false; _order.custom_minimum_size.x = 300; _side.add_child(_order)
	_next = card(PAPER, 14, 14, 11); _next.visible = false; _next.custom_minimum_size.x = 300; _side.add_child(_next)
	_bar = PanelContainer.new(); _bar.add_theme_stylebox_override("panel", sb(PLUM, 18, 12, 10)); _bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); _bar.grow_horizontal = Control.GROW_DIRECTION_BOTH; _bar.grow_vertical = Control.GROW_DIRECTION_BEGIN; _bar.offset_bottom = -14; _bar.offset_top = -14; _root.add_child(_bar)
	var b := row(5); _bar.add_child(b)
	for i in [["plan", T("Plan"), "open_plan", T("What to build next for your breed, step by step")], ["grow", T("Grow"), "open_grow", T("What you can do now, more land, pigs of other companies, and permits")], ["control", T("Control"), "open_control", T("What every barn is waiting for, the AI systems, and the numbers of your farm")], ["build", T("Build"), "open_build", T("Pens, rooms and gear")], ["tech", T("Technology"), "open_tech", T("Unlock modern barns, robots, climate control and more")], ["pigs", T("Buy pigs"), "open_pigs", T("Young pigs, mothers and fathers")], ["people", T("People"), "open_people", T("Hire, train and pay your team")], ["supplies", T("Feed"), "open_supplies", T("Prices, recipes and your store: the biggest cost on the farm")], ["vet", T("Medicine"), "open_vet", T("Drugs, operations, and the rules your team follows")], ["ready", T("Sell"), "open_sell", T("The market, and contracts with a fixed price")], ["factory", T("Factory"), "open_plant", T("Your own meat factory: fresh cuts, sausage, bacon and aged ham")], ["company", T("Company"), "open_company", T("Six-storey buildings, sites in eight regions, and thousands of people")], ["rivals", T("Rivals"), "open_rivals", T("Six other pig companies: who is the largest, what they want, and what you can do about it")], ["care", T("Care"), "open_care", T("How your pigs live, African swine fever, and the neighbours")], ["books", T("Money"), "open_money", T("What earns, what costs, and the bank")], ["auto", T("Autopilot"), "open_auto", T("Choose what the farm does by itself")]]: _bar_button(b, i)
	_hint = text("", 16, PAPER, true); _hint.add_theme_stylebox_override("normal", sb(PLUM, 12, 16, 9)); _hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); _hint.grow_horizontal = Control.GROW_DIRECTION_BOTH; _hint.grow_vertical = Control.GROW_DIRECTION_BEGIN; _hint.offset_bottom = -114; _hint.offset_top = -114; _hint.visible = false; _root.add_child(_hint)
	_notes = col(6); _notes.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); _notes.grow_vertical = Control.GROW_DIRECTION_BEGIN; _notes.offset_left = 16; _notes.offset_bottom = -112; _notes.offset_top = -112; _notes.custom_minimum_size.x = 330; _notes.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(_notes)
## One button of the bar: [name, word, what it opens, explanation, picture].
func _bar_button(b: HBoxContainer, i: Array) -> void:
	var bt := button("", Callable(self, i[2]), "soft"); bt.custom_minimum_size = Vector2(66, 64); bt.tooltip_text = i[3]; _hud["bar_" + i[0]] = bt
	for st in [["normal", Color("343c41")], ["hover", Color("46525a")], ["pressed", Color("191e21")]]: bt.add_theme_stylebox_override(st[0], sb(st[1], 12))
	var v := col(3); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.set_anchors_preset(Control.PRESET_FULL_RECT); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; bt.add_child(v)
	var ic := Icon.new(i[4] if i.size() > 4 else i[0], 26, PAPER if i[0] != "ready" else YEL); ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(ic); var l := text(i[1], 13 if i[1].length() < 9 else 12, PAPER, true); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l); b.add_child(bt)
	var dot := Panel.new(); dot.add_theme_stylebox_override("panel", sb(RED, 14, 0, 0)); dot.size = Vector2(12, 12); dot.position = Vector2(51, 5); dot.visible = false; dot.mouse_filter = Control.MOUSE_FILTER_IGNORE; bt.add_child(dot); _hud["dot_" + i[0]] = dot
func _square(kind: String, f: Callable, px: float, c := PLUM, ink := PAPER) -> Button:
	var b := button("", f); b.custom_minimum_size = Vector2(px, px)
	for st in [["normal", c], ["hover", c.lightened(0.15)], ["pressed", c.darkened(0.15)]]: b.add_theme_stylebox_override(st[0], sb(st[1], 12))
	var i := Icon.new(kind, 24, ink); i.position = Vector2(px / 2 - 12, px / 2 - 12); b.add_child(i)
	return b
func note(t: String, bad := false) -> void: _note(t, Color("5e2a28") if bad else PLUM, 5.0)
func tip(t: String) -> void: _note(t, Color("75551c"), 13.0)
func radio(t: String) -> void: _note(t, Color("2f434d"), 7.0)
func _note(t: String, c: Color, secs: float) -> void:
	for n in _notes.get_children():
		if n.get_meta("t", "") == t: return
	var l := text(t, 15, PAPER, false, true); l.add_theme_stylebox_override("normal", sb(c, 11, 14, 9)); l.custom_minimum_size.x = 330; l.set_meta("t", t); _notes.add_child(l)
	while _notes.get_child_count() > 4: var old := _notes.get_child(0); _notes.remove_child(old); old.queue_free()
	var tw := l.create_tween(); tw.tween_interval(secs); tw.tween_property(l, "modulate:a", 0.0, 0.4); tw.tween_callback(l.queue_free)
func pop(t: String, where: Vector3, c: Color) -> void:
	var l := text(t, 17, c.lerp(PAPER, 0.45), true); l.add_theme_color_override("font_outline_color", Color(0.09, 0.11, 0.12, 0.85)); l.add_theme_constant_override("outline_size", 5); _signs.add_child(l); l.position = main.cam.unproject_position(where) - Vector2(24, 20)
	var tw := l.create_tween().set_parallel(); tw.tween_property(l, "position:y", l.position.y - 38, 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC); tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.8); tw.chain().tween_callback(l.queue_free)
## A message with a button, for things worth acting on straight away.
func offer(t: String, label: String, f: Callable) -> void:
	for n in _notes.get_children(): if n.get_meta("t", "") == t: return
	var c := card(PLUM, 11, 14, 9); c.custom_minimum_size.x = 330; c.set_meta("t", t); c.mouse_filter = Control.MOUSE_FILTER_STOP; var h := row(10); c.add_child(h); h.add_child(text(t, 15, PAPER, false, true)); h.add_child(button(label, func(): c.queue_free(); f.call(), "main", 13)); _notes.add_child(c)
	while _notes.get_child_count() > 4: var old := _notes.get_child(0); _notes.remove_child(old); old.queue_free()
	var tw := c.create_tween(); tw.tween_interval(16.0); tw.tween_property(c, "modulate:a", 0.0, 0.4); tw.tween_callback(c.queue_free)
func hint(t: String, bad := false) -> void: _hint.visible = t != ""; _hint.text = t; _hint.add_theme_color_override("font_color", Color("eaa596") if bad else PAPER); _hint.reset_size()
func step_done(t: String, reward: int) -> void: _note(T("Done: %s%s") % [t, T(". You earned %s") % cash(reward) if reward else ""], Color("33573f"), 5.0); _goal.set_meta("k", "")

func _process(dt: float) -> void:
	var on: bool = main.playing
	for c in [_hud.top, _hud.right, _hud.chip, _side, _bar, _signs]: c.visible = on
	if not on: return
	_draw_signs()
	_live_t -= dt
	if _live_t > 0.0: return
	_live_t = 0.2; refresh()
func refresh() -> void:
	var s = main.farm.s
	_hud.money.text = cash(s.money) if s.money < 1.0e7 else "$%.0f万" % (s.money / 1.0e4) if Lang.code == "zh" else "$%.1f million" % (s.money / 1.0e6); _hud.price.text = "$%.2f/kg" % s.market.price; _hud.graph.plot(s.market.hist); _hud.feed.text = "%d/%d" % [int(s.sacks), int(main.farm.store_max())]; _hud.meds.text = str(s.meds); _hud.rep.text = "%d%%" % int(s.rep)
	_hud.money.add_theme_color_override("font_color", Color("e08a72") if s.money < 0 else YEL); _hud.feed.add_theme_color_override("font_color", Color("e08a72") if s.sacks < 10 else PAPER)
	_hud.b_pause.kind = "go" if main.paused else "pause"; _hud.b_pause.queue_redraw(); _hud.b_sound.kind = "sound" if main.sound.on else "mute"; _hud.b_sound.queue_redraw(); _hud.b_music.kind = "music" if main.music.on else "nomusic"; _hud.b_music.queue_redraw()
	_hud.chip.position.x = _hud.top.position.x + _hud.top.get_combined_minimum_size().x + 10.0
	_hud.u_price.text = T("Pork: ") + main.farm.market_word().to_lower(); var sky: String = s.weather.kind
	if _hud.sky.kind != sky: _hud.sky.kind = sky; _hud.sky.color = YEL if sky in ["clear", "heat"] else Color("c9d2d8"); _hud.sky.queue_redraw()
	_hud.temp.text = "%d°C  %s" % [roundi(s.temp), D.WEATHER[sky].name]; _hud.temp.add_theme_color_override("font_color", Color("dfa06a") if s.temp > 28.0 else Color("a9c8dc") if s.temp < 8.0 else PAPER); _hud.date.text = T("%s, year %d") % [main.farm.month(), main.farm.year()]
	_draw_goal(); _draw_order(); _draw_next()
	# Make room for the side panel, and put a dot on menus with something new.
	var shift := -190.0 if _panel.visible else 0.0; _bar.offset_left = shift; _bar.offset_right = shift; _hint.offset_left = shift; _hint.offset_right = shift
	_hud.dot_ready.visible = not s.offers.is_empty() and s.deals.size() < D.MAX_DEALS and not s.auto.sign
	_hud.dot_tech.visible = s.research.is_empty() and main.farm.rooms_of("office").size() > 0 and D.TECH_ORDER.any(func(t): return main.farm.why_not_research(t) == "")
	if _panel.visible and _key and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):   # never swap a button away under a click
		var k := str(_key.call())
		if k != _last: _last = k; _redraw()
	for f in _live: f.call()
func _draw_order() -> void:
	var farm = main.farm; var o: Dictionary = farm.s.order; _order.visible = not o.is_empty()
	if o.is_empty(): _order.set_meta("k", ""); return
	var k := "%s%d" % [o.id, o.got]
	if _order.get_meta("k", "") != k:
		_order.set_meta("k", k); for c in _order.get_children(): c.queue_free()
		var v := col(3); _order.add_child(v); v.add_child(text(T("%s order") % farm.fest(o.id).name, 16, INK, true)); var l := text("", 14, DIM); v.add_child(l); _order.set_meta("l", l); var g := Graph.new(RED, 7.0); g.put(float(o.got) / o.want); v.add_child(g)
	(_order.get_meta("l") as Label).text = T("%d of %d pigs, %s left. Bonus %s") % [o.got, o.want, clock((o.due - farm.s.day) * D.DAY), cash(o.bonus)]
static var PART := {"worth": "Own a farm worth %s", "sold": "Sell %s pigs", "rep": "Reach a good name of %s%%", "tech": "Own %s technologies", "deals": "Finish %s contracts", "line": "Take %s pigs through your factory", "fame": "Have your brand known by %s%%", "floors": "Build %s floors of pig buildings", "staff": "Employ %s people", "regions": "Own sites in %s regions", "rank": "Be number %s in the country", "cosold": "Sell %s pigs from your company", "abroad": "Sell pork to %s places across the sea"}
func _draw_goal() -> void:
	var farm_steps: Array = main.farm.steps(); var farm_goals: Array = main.farm.goals(); var s = main.farm.s; var k := "%d %d %d %d %d %d %d %d %d" % [s.step, s.grade, int(s.money) / 100, s.stats.sold, int(s.rep), s.tech.size(), s.deals_done, s.plant.n.own, int(s.plant.fame)] + str(main.farm.goal_parts().map(func(q): return int(q[1] * 60.0))) if s.step >= farm_steps.size() or s.auto.all else str(s.step)
	if _goal.get_meta("k", "") == k: return
	_goal.set_meta("k", k)
	for c in _goal.get_children(): c.queue_free()
	var v := col(3); _goal.add_child(v)
	if s.step < farm_steps.size() and not s.auto.all:
		var st = farm_steps[s.step]; v.add_child(text(T("Job %d of %d") % [s.step + 1, farm_steps.size()], 13, DIM))
		for l in [text(st[1], 17, INK, true, true), text(st[2], 14, DIM, false, true)]: l.custom_minimum_size.x = 272; v.add_child(l)
		var g := Graph.new(PINK, 7.0); g.put(float(s.step) / farm_steps.size()); v.add_child(g)
	elif s.grade >= farm_goals.size(): v.add_child(text(T("Every goal met"), 17, INK, true)); v.add_child(text(T("You run the biggest pork company in the country."), 14, DIM, false, true))
	else:
		v.add_child(text(farm_goals[s.grade].name, 17, INK, true, true))
		for q in main.farm.goal_parts():
			v.add_child(text(T("Own a technology") if q[0] == "tech" and q[2] == 1 else PART[q[0]] % (cash(q[2]) if q[0] == "worth" else cash(q[2]).trim_prefix("$")), 14, GREEN if q[1] >= 1 else DIM)); var g := Graph.new(GREEN if q[1] >= 1 else PINK, 7.0); g.put(q[1]); v.add_child(g)
	_goal.reset_size.call_deferred(); get_tree().create_timer(0.05).timeout.connect(_goal.reset_size)
## The next step of the farm plan, always in reach.
func _draw_next() -> void:
	var farm = main.farm; var s = farm.s; _next.visible = s.done.has("mother") or s.auto.plan
	if not _next.visible: return
	var list: Array = farm.plan_steps(); var at := -1
	for i in list.size(): if at < 0 and not list[i].done and not (list[i].kind == "tech" and s.research): at = i
	var rich: bool = at >= 0 and s.money >= list[at].cost; var k := "%d %s %s %s %d %d" % [at, rich, s.auto.plan, s.research.get("id", ""), list[at].have if at >= 0 else 0, list[at].cost if at >= 0 else 0]
	if _next.get_meta("k", "") == k: return
	_next.set_meta("k", k)
	for c in _next.get_children(): _next.remove_child(c); c.queue_free()
	var v := col(3); _next.add_child(v); var top := row(6); v.add_child(top); top.add_child(text(T("Farm plan: ") + D.BREEDS[farm.main_breed()].name, 13, DIM, false, true))
	if at < 0: v.add_child(text(T("Every step is done"), 16, INK, true)); _next.reset_size.call_deferred(); return
	var q = list[at]; v.add_child(text(q.text + (T(" (%d of %d)") % [q.have, q.want] if q.want > 1 else ""), 16, INK, true, true)); v.add_child(text(q.why, 13, DIM, false, true))
	var h := row(6); v.add_child(h)
	if s.auto.plan: h.add_child(text(T("Autopilot does this once there is money to spare."), 13, GREEN, false, true))
	else: var b := button(T("Do it, %s") % cash(q.cost), func(): do_plan(at), "main", 13); b.disabled = not rich; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b); h.add_child(button(T("Whole plan"), Callable(self, "open_plan"), "soft", 13))
	_next.reset_size.call_deferred()
func do_plan(i: int) -> void:
	var list: Array = main.farm.plan_steps(); if i >= list.size(): return
	if ok(main.farm.do_step(i), "build"): _next.set_meta("k", "")

## Every sign: colour, word, and what it means. The help screen shows the same list.
static var SIGN := {
	"catch": [Color("d5705c"), "Escaped", "This pig got out. Click to have it caught first."],
	"birth": [Color("d98f8a"), "Birth", "A mother is giving birth. With help, no piglet is lost. Click to have it done first."],
	"treat": [Color("cf7a66"), "Sick", "This pig is ill and needs medicine. Click to have it cured first."],
	"isolate": [Color("c4507a"), "Swine fever", "This pig has African swine fever, and there is no cure. Click to have it taken away first, before others catch it."],
	"mend": [Color("e3ae45"), "Mend gate", "The gate is worn out and pigs may escape. Click to have it mended first."],
	"feed": [Color("e3ae45"), "Feed", "The trough is running low. Click to have it filled first."],
	"clean": [Color("cbb08a"), "Clean", "Dirt makes pigs ill. Click to have the pen cleaned first."],
	"vacc": [Color("93c2bb"), "Vaccinate", "Vaccines are waiting to be given here."],
	"mate": [Color("e9c3bb"), "Mating", "A father has been chosen. Someone needs to arrange the mating."],
	"heat": [Color("e9c3bb"), "Pick a father", "This mother is ready for her next litter. Click to choose a father."],
	"wean": [Color("9cc0d6"), "Move piglets", "These piglets are old enough for a growing pen. Click to move them."],
	"ready": [Color("97bd98"), "Sell", "Pigs here are heavy enough to sell. Click to see them."],
	"hot": [Color("dd9a5c"), "Too hot", "Hot pigs eat less and grow slowly. Click to fix it."],
	"cold": [Color("a9c8dc"), "Too cold", "Cold pigs eat more and grow slowly. Click to fix it."],
	"wash": [Color("9cc0d6"), "Wash barn", "This barn is empty. Washed, it is safe for the next group. Click to have it done first."],
	"look": [Color("dd9a5c"), "AI alarm", "The AI thinks a pig here is ill. Click to have someone look first."],
	"round": [Color("cbd3c4"), "Walk round", "Nobody has checked these pigs for a while. Click to have it done first. Inspection robots do this for you."],
	"nobarn": [Color("d5705c"), "No free barn", "A group here is ready to move, but the next barn is missing, full or not washed. Click to see."],
	"stuck": [Color("c4507a"), "Stuck birth", "A piglet is stuck, and every second counts. Click to see what you can do."],
	"hernia": [Color("e3ae45"), "Hernia", "This pig has a hernia. Click to choose: operate, sell it as it is, or leave it."],
	"prolapse": [Color("d5705c"), "Prolapse", "This pig needs a surgeon now. Click to choose."],
	"quiet": [Color("e9c3bb"), "Not in heat", "This mother does not come into heat. Click to give her eCG with hCG."],
	"jabs": [Color("93c2bb"), "Injections", "Drugs are waiting to be given here. Click to have it done first."],
	"litter": [Color("9cc0d6"), "Piglet care", "Newborns need iron, and the males are castrated. Click to have it done first."],
	"op": [Color("93c2bb"), "Operation", "Waiting for the surgeon. Click to see the list."],
	"power": [Color("d5705c"), "No power", "The storm has cut the power. Click to rent a generator."],
}
const AT_PIG := ["treat", "catch", "isolate", "stuck", "hernia", "prolapse", "op"]
func _word(n: Dictionary) -> String:
	if n.kind == "ready": return T("Sell %d") % n.id
	if n.kind == "look": var a = main.farm.pig(main.farm.room(n.room).alarm); return T("AI alarm: %s") % a.name if a else SIGN.look[1]
	if n.kind == "heat" and n.id == 0: return T("Pick fathers")
	var p = main.farm.pig(n.id) if n.kind == "treat" else null; return T("Sick: ") + D.ILLS[p.ill].short if p and p.ill else SIGN[n.kind][1]
func _draw_signs() -> void:
	var farm = main.farm; var seen := {}; var slot := {}; var list: Array = farm.needs().filter(func(n): return not n.early or farm.claimed.has(n.key)); list.sort_custom(func(a, b): return a.key < b.key)
	# In a barn, the same job on many pigs is one sign with a number on it.
	var many := {}
	for n in list:
		if n.early or not farm.is_barn(n.room): continue
		var g := "%d %s %s" % [n.room, n.kind, farm.claimed.has(n.key)]; n.group = g; many[g] = many.get(g, []) + [n]
	for n in list:
		var r = farm.room(n.room); if r == null: continue
		var pack: Array = many.get(n.get("group", ""), [n]); if pack[0] != n: continue
		var by = farm.person(farm.claimed[n.key]) if farm.claimed.has(n.key) else null
		if n.early: continue
		seen[n.key] = true
		if not _pins.has(n.key):
			var made := Sign.new(n.kind, SIGN[n.kind][1], SIGN[n.kind][0], bold); made.tapped = _tap.bind(n.duplicate()); made.tooltip_text = lines(SIGN[n.kind][2]); _signs.add_child(made); _pins[n.key] = made
		var pin = _pins[n.key]; var where: Vector3; var up := 0.0
		if n.kind == "mend": var g: Vector2 = farm.door_pos(r) + Vector2(farm.SIDES[r.side]) * 0.5; where = Vector3(g.x, 0.9, g.y)
		elif n.kind in AT_PIG and pack.size() == 1: var p = farm.pig(n.id); where = Vector3(p.x, 0.8, p.y) if p else Vector3.ZERO
		else: where = Vector3(r.x + r.w / 2.0, 0.9, r.y + 0.35 + (r.h - 0.7) * 0.25); up = slot.get(n.room, 0) * 36.0; slot[n.room] = slot.get(n.room, 0) + 1
		var waiting: bool = by == null and farm.s.staff[0].queue.has(n.key)
		if pack.size() > 1: pin.say(T("%s: %d") % [SIGN[n.kind][1], pack.size()], T("%d people") % pack.size() if by else T("Next") if waiting else ""); pin.tapped = func(): _tap(pack[0]); for q in pack.slice(1): farm.request(q.key)
		else: pin.say(_word(n), by.name if by else T("Next") if waiting else "", T("showering") if by and farm.in_shower(by) else ""); pin.tapped = _tap.bind(n)
		pin.progress(clampf(by.bath.t / by.bath.need, 0.05, 1.0) if by and farm.in_shower(by) else (clampf(by.job.t / by.job.need, 0.05, 1.0) if by and by.job and by.job.get("need", 0.0) > 0.0 else 0.0) if by or waiting else -1.0)
		pin.visible = not main.cam.is_position_behind(where); var k: float = clampf(1.25 - main._far / 110.0, 0.78, 1.05); pin.scale = Vector2(k, k)
		pin.position = main.cam.unproject_position(where) - Vector2(pin.size.x / 2.0, 42 + up) * k
	var held: Array = farm.s.staff.filter(func(w): return farm.apart(w))
	if held:       # new people who still wait at the shower block
		seen["apart"] = true
		if not _pins.has("apart"): var made := Sign.new("shower", "", Color("9cc0d6"), bold); made.tooltip_text = lines(T("New people wash and wait two days before they meet a pig, so they bring nothing in from another farm.")); _signs.add_child(made); _pins["apart"] = made
		var pin = _pins["apart"]; var where := Vector3(D.W + 2.5, 2.2, D.H - 1.45); var k: float = clampf(1.25 - main._far / 110.0, 0.78, 1.05); pin.say(T("%s waits two days") % held[0].name if held.size() == 1 else T("%d people wait two days") % held.size()); pin.visible = not main.cam.is_position_behind(where); pin.scale = Vector2(k, k); pin.position = main.cam.unproject_position(where) - Vector2(pin.size.x / 2.0, 42) * k
	for g in farm.guests():
		var key := "guest%d" % g.id; seen[key] = true
		if not _pins.has(key):
			var q: Array = [Color("c9d2d8"), T("Inspector"), T("Grading how your pigs live. Click to see what they will notice.")] if g.kind == "inspector" else [Color("e3ae45"), g.name, T("A neighbour with a complaint. Click to answer.")]; var made := Sign.new("inspect" if g.kind == "inspector" else "village", q[1], q[0], bold); made.tapped = Callable(self, "open_care"); made.tooltip_text = lines(q[2]); _signs.add_child(made); _pins[key] = made
		var pin = _pins[key]; var where := Vector3(g.x, 1.65, g.y); var k: float = clampf(1.25 - main._far / 110.0, 0.78, 1.05); pin.visible = not main.cam.is_position_behind(where) and (g.kind == "inspector" or not farm.s.care.ask.is_empty()); pin.scale = Vector2(k, k); pin.position = main.cam.unproject_position(where) - Vector2(pin.size.x / 2.0, 42) * k
	for k in _pins.keys(): if not seen.has(k): _pins[k].queue_free(); _pins.erase(k)
func _tap(n: Dictionary) -> void:
	if main.tool: return
	match n.kind:
		"ready", "hot", "cold": call("open_room", n.room); main.sound.play("click")
		"heat": call("open_fathers", n.id); main.sound.play("click")
		"wean": ok(main.farm.wean(n.id), "chime")
		_:
			var why: String = main.farm.request(n.key)
			if why: note(why)
			else: main.sound.play("squeal" if n.kind == "catch" else "click")

# ---------------------------------------------------------------- the side panel
func _make_panel() -> void:
	_panel = card(PAPER, 18, 0, 0); _panel.mouse_filter = Control.MOUSE_FILTER_STOP; _panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE); _panel.offset_left = -396; _panel.offset_right = -16; _panel.offset_top = 74; _panel.offset_bottom = -16; _panel.visible = false; _root.add_child(_panel)
	var v := col(0); _panel.add_child(v)
	var head := PanelContainer.new(); var hs := sb(PLUM, 18, 16, 9); hs.corner_radius_bottom_left = 0; hs.corner_radius_bottom_right = 0; head.add_theme_stylebox_override("panel", hs); v.add_child(head)
	var h := row(); head.add_child(h); _title = text("", 20, PAPER, true, true); h.add_child(_title); h.add_child(_square("close", close, 34, Color("343c41"), PAPER))
	_scroll = ScrollContainer.new(); _scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; _scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; v.add_child(_scroll)
	var pad := MarginContainer.new(); pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL; for m in ["left", "right", "top", "bottom"]: pad.add_theme_constant_override("margin_" + m, 14)
	_scroll.add_child(pad); _box = col(10); pad.add_child(_box)
func close() -> void: _panel.visible = false; sel_pig = 0; sel_person = 0; _live = []; _view = Callable(); _key = Callable()
func _open(title: String, view: Callable, key: Callable) -> void:
	sel_pig = 0; sel_person = 0; _view = view; _key = key; _panel.visible = true; _title.text = title; _last = str(key.call()); _scroll.scroll_vertical = 0; _redraw()
func _redraw() -> void:
	var y := _scroll.scroll_vertical; _live = []
	for c in _box.get_children(): _box.remove_child(c); c.queue_free()
	_view.call()
	for f in _live: f.call()
	_scroll.set_deferred("scroll_vertical", y)
func add(c: Control) -> void: _box.add_child(c)
