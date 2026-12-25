extends Control
## The sign that floats over a pen: an icon and a word, so nobody has to guess what it means.
const Icon = preload("res://scripts/icon.gd")
const INK := Color("20262a")
const PAPER := Color("f8f7f4")
var kind := ""
var word := ""
var back := Color("e3ae45")
var who := ""                    # name of the person on the job
var busy := -1.0
var hover := false
var tapped: Callable
var font: Font
var _icon
func _init(k: String, w: String, c: Color, f: Font) -> void:
	kind = k; back = c; font = f; mouse_filter = Control.MOUSE_FILTER_STOP; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_icon = Icon.new(k, 21, INK); _icon.position = Vector2(8, 6); add_child(_icon); say(w)
	mouse_entered.connect(func(): hover = true; queue_redraw()); mouse_exited.connect(func(): hover = false; queue_redraw())
var now := ""                    # what that person is doing first, such as a shower
func say(w: String, name_of := "", first := "") -> void:
	if w == word and name_of == who and first == now: return
	word = w; who = name_of; now = first; custom_minimum_size = Vector2(font.get_string_size(shown(), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 45, 33); size = custom_minimum_size; queue_redraw()
static var WORK := {"catch": "catching", "birth": "helping birth", "treat": "curing", "mend": "mending", "feed": "feeding", "clean": "cleaning", "vacc": "vaccinating", "stuck": "helping", "jabs": "giving injections", "litter": "piglet care", "op": "operating", "mate": "mating", "isolate": "taking away", "wash": "washing", "round": "checking pigs", "look": "checking"}
func shown() -> String: return "%s: %s" % [who, now if now else WORK.get(kind, word.to_lower())] if who else word
func progress(v: float) -> void:
	if v == busy: return
	busy = v; mouse_filter = Control.MOUSE_FILTER_IGNORE if v >= 0.0 else Control.MOUSE_FILTER_STOP; queue_redraw()   # never cover the person at work
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not e.pressed and tapped: tapped.call()
func _draw() -> void:
	var working := busy >= 0.0; var b := StyleBoxFlat.new(); b.set_corner_radius_all(5); b.anti_aliasing_size = 0.8
	b.bg_color = Color(0, 0, 0, 0.2); draw_style_box(b, Rect2(Vector2(0, 3), size)); var mid := size.x / 2.0
	draw_colored_polygon(PackedVector2Array([Vector2(mid - 7, size.y - 2), Vector2(mid + 7, size.y - 2), Vector2(mid, size.y + 6)]), PAPER if working else back)
	b.bg_color = PAPER if working else back.lightened(0.2) if hover else back; b.set_border_width_all(1 if not working else 2); b.border_color = Color(0, 0, 0, 0.28) if not working else back; draw_style_box(b, Rect2(Vector2.ZERO, size))
	if working and busy > 0.0: draw_rect(Rect2(34, size.y - 8, (size.x - 46) * busy, 3), Color("5a8f63"))
	draw_string(font, Vector2(33, 21.5 if not working else 19.5), shown(), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
