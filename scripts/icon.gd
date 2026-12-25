extends Control
## Small icons drawn in code. `pin` turns the icon into the clickable sign that floats over a pen.
var kind := "feed"
var color := Color("20262a")
var pin := false
var back := Color("e3ae45")
var busy := -1.0
var hover := false
var tapped: Callable
func _init(k := "feed", px := 24.0, c := Color("20262a")) -> void:
	kind = k; color = c; custom_minimum_size = Vector2(px, px); size = custom_minimum_size; mouse_filter = Control.MOUSE_FILTER_IGNORE
func _ready() -> void:
	mouse_entered.connect(func(): hover = true; queue_redraw()); mouse_exited.connect(func(): hover = false; queue_redraw())
func _gui_input(e: InputEvent) -> void:
	if pin and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not e.pressed and tapped: tapped.call()
func _draw() -> void:
	if not pin: _art(size / 2.0, minf(size.x, size.y) / 24.0, color); return
	var r := size.x / 2.0; var c := Vector2(r, r); var grow := 1.0 if not hover else 1.08
	draw_circle(c + Vector2(0, 3), r * 0.92, Color(0, 0, 0, 0.22))
	var tip := PackedVector2Array([c + Vector2(-9, r * 0.72), c + Vector2(9, r * 0.72), c + Vector2(0, r * 1.38)])
	draw_colored_polygon(tip, Color("f8f7f4")); draw_circle(c, r * 0.94 * grow, Color("f8f7f4")); draw_circle(c, r * 0.8 * grow, back)
	if busy >= 0.0: draw_arc(c, r * 0.87, -PI / 2, -PI / 2 + TAU * maxf(0.04, busy), 30, Color("5a8f63"), 5.0, true)
	_art(c, r * 1.12 / 24.0 * grow, Color("20262a") if back.get_luminance() > 0.5 else Color("f8f7f4"))
func _poly(c: Vector2, s: float, pts: Array, col: Color) -> void:
	var a := PackedVector2Array(); for p in pts: a.append(c + Vector2(p[0], p[1]) * s)
	draw_colored_polygon(a, col)
func _line(c: Vector2, s: float, pts: Array, col: Color, w := 2.4) -> void:
	var a := PackedVector2Array(); for p in pts: a.append(c + Vector2(p[0], p[1]) * s)
	draw_polyline(a, col, w * s, true)
func _heart(c: Vector2, s: float, col: Color) -> void:
	var a := PackedVector2Array()
	for i in 32: var t := TAU * i / 32.0; a.append(c + Vector2(16 * pow(sin(t), 3), -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))) * s * 0.58)
	draw_colored_polygon(a, col)
func _art(c: Vector2, s: float, col: Color) -> void:
	match kind:
		"feed": _poly(c, s, [[-6, -5], [-3, -7], [3, -7], [6, -5], [8, 6], [6, 9], [-6, 9], [-8, 6]], col); _line(c, s, [[-4, -10], [0, -7], [4, -10]], col); draw_circle(c + Vector2(0, 2) * s, 2.6 * s, Color(1, 1, 1, 0.55))
		"clean": _line(c, s, [[7, -10], [-1, 2]], col, 2.6); _poly(c, s, [[-3, -1], [3, 3], [0, 9], [-5, 10], [-8, 7], [-7, 2]], col)
		"treat": _poly(c, s, [[-3, -9], [3, -9], [3, -3], [9, -3], [9, 3], [3, 3], [3, 9], [-3, 9], [-3, 3], [-9, 3], [-9, -3], [-3, -3]], col)
		"birth": _heart(c, s, col)
		"heat", "mate": _heart(c + Vector2(-2.5, 1.5) * s, s * 0.78, col); _heart(c + Vector2(6, -5) * s, s * 0.42, col)
		"wean": _line(c, s, [[-9, 0], [7, 0]], col, 3.2); _poly(c, s, [[3, -7], [11, 0], [3, 7]], col)
		"ready", "money": draw_circle(c, 9.5 * s, col); var f := ThemeDB.fallback_font; draw_string(f, c + Vector2(-4.6, 5.8) * s, "$", HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * s), back if pin else Color("f8f7f4"))
		"vacc": _line(c, s, [[-9, 9], [-4, 4]], col, 1.8); _line(c, s, [[-4, 4], [4, -4]], col, 7.0); _line(c, s, [[4, -4], [8, -8]], col, 2.2); _line(c, s, [[5, -10], [10, -5]], col, 2.4)
		"build", "mend": _line(c, s, [[-7, 9], [2, -2]], col, 3.4); _poly(c, s, [[-4, -7], [2, -10], [9, -3], [6, 1], [2, -2]], col)
		"pigs":
			_poly(c, s, [[-9, -8], [-3, -7], [-8, -1]], col); _poly(c, s, [[9, -8], [3, -7], [8, -1]], col); draw_circle(c + Vector2(0, 1) * s, 8.6 * s, col)
			var pale := Color("c08457") if col.get_luminance() > 0.6 else Color("f8f7f4"); draw_circle(c + Vector2(0, 4) * s, 4.0 * s, pale); draw_circle(c + Vector2(-1.5, 4) * s, 1.0 * s, col); draw_circle(c + Vector2(1.5, 4) * s, 1.0 * s, col); draw_circle(c + Vector2(-4, -2) * s, 1.2 * s, pale); draw_circle(c + Vector2(4, -2) * s, 1.2 * s, pale)
		"people": draw_circle(c + Vector2(0, -5) * s, 4.4 * s, col); _poly(c, s, [[-8, 10], [-7, 3], [-3, 0], [3, 0], [7, 3], [8, 10]], col)
		"supplies": _poly(c, s, [[-9, -4], [0, -9], [9, -4], [0, 1]], col); _poly(c, s, [[-9, -2], [-1, 2.5], [-1, 10], [-9, 6]], col); _poly(c, s, [[9, -2], [1, 2.5], [1, 10], [9, 6]], col)
		"star": var a := []; for i in 10: var r := 10.0 if i % 2 == 0 else 4.4; a.append([sin(i * PI / 5) * r, -cos(i * PI / 5) * r]); 
	if kind == "rivals":
		_poly(c, s, [[-5, 2], [-1, 4], [-4, 11], [-6, 8], [-9, 9]], col); _poly(c, s, [[5, 2], [1, 4], [4, 11], [6, 8], [9, 9]], col); draw_circle(c + Vector2(0, -3) * s, 7.6 * s, col); draw_circle(c + Vector2(0, -3) * s, 4.6 * s, Color("c08457") if col.get_luminance() > 0.6 else Color("f8f7f4")); var one := ThemeDB.fallback_font; draw_string(one, c + Vector2(-2.6, -0.1) * s, "1", HORIZONTAL_ALIGNMENT_LEFT, -1, int(9 * s), col)
	elif kind == "star":
		var p := PackedVector2Array(); for i in 10: var r := (10.0 if i % 2 == 0 else 4.4) * s; p.append(c + Vector2(sin(i * PI / 5) * r, -cos(i * PI / 5) * r))
		draw_colored_polygon(p, col)
	elif kind == "grow":       # a young plant
		_line(c, s, [[0, 10], [0, -2]], col, 2.6); _poly(c, s, [[0, 0], [-3, -7], [-10, -8], [-8, -2], [-4, 0.5]], col); _poly(c, s, [[0, -3], [3, -9], [10, -10], [8, -4], [4, -2]], col); _line(c, s, [[-8, 10], [8, 10]], col, 2.4)
	elif kind == "phone":
		_poly(c, s, [[-9, -8], [-4, -10], [-1, -4], [-4, -1.5]], col); _poly(c, s, [[-9, -8], [-4, -1.5], [1.5, 4], [8, 9], [2, 9.5], [-6, 3]], col); _poly(c, s, [[1.5, 4], [4, 1], [10, 4], [8, 9]], col)
	elif kind == "permit":     # a paper with a seal
		_poly(c, s, [[-8, -10], [5, -10], [8, -7], [8, 4], [-8, 4]], col); draw_circle(c + Vector2(3, 5) * s, 4.6 * s, col.lightened(0.25)); _poly(c, s, [[0, 7], [3, 9], [6, 7], [6, 12], [3, 10], [0, 12]], col.lightened(0.25))
		var pale := Color("f8f7f4"); _line(c, s, [[-5, -6], [4, -6]], pale, 1.5); _line(c, s, [[-5, -2.5], [4, -2.5]], pale, 1.5)
	elif kind == "pause": _poly(c, s, [[-7, -8], [-2, -8], [-2, 8], [-7, 8]], col); _poly(c, s, [[2, -8], [7, -8], [7, 8], [2, 8]], col)
	elif kind == "go": _poly(c, s, [[-5, -9], [9, 0], [-5, 9]], col)
	elif kind in ["sound", "mute"]:
		_poly(c, s, [[-9, -3], [-5, -3], [1, -8], [1, 8], [-5, 3], [-9, 3]], col)
		if kind == "sound": draw_arc(c + Vector2(2, 0) * s, 5 * s, -0.9, 0.9, 10, col, 2 * s, true); draw_arc(c + Vector2(2, 0) * s, 9 * s, -0.9, 0.9, 12, col, 2 * s, true)
		else: _line(c, s, [[4, -4], [10, 4]], col, 2.2); _line(c, s, [[10, -4], [4, 4]], col, 2.2)
	elif kind == "music": for q in [[-6, 6], [5, 4]]: draw_circle(c + Vector2(q[0], q[1]) * s, 3.4 * s, col); _line(c, s, [[q[0] + 2.4, q[1]], [q[0] + 2.4, q[1] - 13]], col, 2.0); _line(c, s, [[-4.4, -6], [8.2, -8]], col, 3.4)
	elif kind == "nomusic": draw_circle(c + Vector2(-6, 6) * s, 3.4 * s, col); _line(c, s, [[-3.6, 6], [-3.6, -8], [0.5, -4]], col, 2.0); _line(c, s, [[4, -4], [10, 4]], col, 2.2); _line(c, s, [[10, -4], [4, 4]], col, 2.2)
	elif kind == "help": draw_string(ThemeDB.fallback_font, c + Vector2(-5, 7.5) * s, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(21 * s), col)
	elif kind == "close": _line(c, s, [[-6, -6], [6, 6]], col, 3.0); _line(c, s, [[6, -6], [-6, 6]], col, 3.0)
	elif kind == "remove": _poly(c, s, [[-6, -4], [6, -4], [5, 10], [-5, 10]], col); _line(c, s, [[-8, -6], [8, -6]], col, 2.6); _line(c, s, [[-3, -9], [3, -9]], col, 2.6)
	else: _more(c, s, col)
func _more(c: Vector2, s: float, col: Color) -> void:
	var cloud := func(up: float) -> void:
		for q in [[-5, 0, 4.4], [0, -3, 5.6], [5.4, 0, 4.2]]: draw_circle(c + Vector2(q[0], q[1] + up) * s, q[2] * s, col)
		_line(c, s, [[-5, 2 + up], [5.4, 2 + up]], col, 4.8)
	var flake := func() -> void:
		for i in 3: var v := Vector2(sin(i * PI / 3), cos(i * PI / 3)) * 9.0; _line(c, s, [[-v.x, -v.y], [v.x, v.y]], col, 2.2)
		for i in 6: var v := Vector2(sin(i * PI / 3), cos(i * PI / 3)); var w := Vector2(v.y, -v.x); _line(c, s, [[v.x * 8 + w.x * 3, v.y * 8 + w.y * 3], [v.x * 5, v.y * 5], [v.x * 8 - w.x * 3, v.y * 8 - w.y * 3]], col, 1.6)
	match kind:
		"hot": _line(c, s, [[0, -8], [0, 4]], col, 5.4); draw_circle(c + Vector2(0, -8) * s, 2.7 * s, col); draw_circle(c + Vector2(0, 6) * s, 5.0 * s, col); draw_circle(c + Vector2(0, 6) * s, 2.6 * s, Color("d9763f")); _line(c, s, [[0, -3], [0, 5]], Color("d9763f"), 2.0); for y in [-7, -3, 1]: _line(c, s, [[5, y], [8, y]], col, 1.6)
		"cold", "snowflake": flake.call()
		"tick": _line(c, s, [[-8, 1], [-2, 7], [9, -6]], col, 3.6)
		"dot": draw_arc(c, 7.5 * s, 0, TAU, 24, col, 2.2 * s, true)
		"plan":
			var pale := Color("c08457") if col.get_luminance() > 0.6 else Color("f8f7f4")
			_poly(c, s, [[-8, -8], [8, -8], [8, 10], [-8, 10]], col); _poly(c, s, [[-3, -11], [3, -11], [3, -6], [-3, -6]], col)
			for y in [-3, 2, 7]: _line(c, s, [[-5, y - 0.5], [-4, y + 0.8], [-2, y - 1.8]], pale, 1.5); _line(c, s, [[0.5, y], [5.5, y]], pale, 1.6)
		"tech": _poly(c, s, [[-3, -10], [3, -10], [3, -8], [2, -8], [2, -2], [9, 8], [7, 10], [-7, 10], [-9, 8], [-2, -2], [-2, -8], [-3, -8]], col); _poly(c, s, [[-3.4, 3], [3.4, 3], [6, 7.5], [-6, 7.5]], Color("7fb8ae"))
		"books": for q in [[-8, 3, 9], [-2.2, -2, 9], [3.6, -8, 9]]: _poly(c, s, [[q[0], q[1]], [q[0] + 4.4, q[1]], [q[0] + 4.4, q[2]], [q[0], q[2]]], col)
		"auto":
			draw_circle(c, 7.0 * s, col); for i in 8: var v := Vector2(sin(i * PI / 4), cos(i * PI / 4)); _line(c, s, [[v.x * 6, v.y * 6], [v.x * 10, v.y * 10]], col, 3.6)
			draw_circle(c, 3.0 * s, Color("343c41") if col.get_luminance() > 0.6 else Color("f8f7f4"))
		"catch": _poly(c, s, [[-4, -7], [1, -7], [-3, -1]], col); _poly(c, s, [[11, -7], [6, -7], [10, -1]], col); draw_circle(c + Vector2(3.5, 1) * s, 7.2 * s, col); draw_circle(c + Vector2(3.5, 3.4) * s, 3.3 * s, Color("f8f7f4")); draw_circle(c + Vector2(2.3, 3.4) * s, 0.9 * s, col); draw_circle(c + Vector2(4.7, 3.4) * s, 0.9 * s, col); for y in [-3, 1, 5]: _line(c, s, [[-11, y], [-6 + absf(y - 1) * 0.3, y]], col, 1.8)
		"calendar":
			var pale := Color("c08457") if col.get_luminance() > 0.6 else Color("f8f7f4")
			_poly(c, s, [[-9, -7], [9, -7], [9, 9], [-9, 9]], col); _poly(c, s, [[-7, -2.5], [7, -2.5], [7, 7], [-7, 7]], pale)
			for x in [-5, 5]: _line(c, s, [[x, -10], [x, -6]], col, 2.4)
			for x in [-4, 0, 4]: draw_circle(c + Vector2(x, 0.4) * s, 1.1 * s, col); draw_circle(c + Vector2(x, 4.2) * s, 1.1 * s, col)
		"clear", "heat":
			draw_circle(c, (4.8 if kind == "clear" else 5.6) * s, col); for i in 8: var v := Vector2(sin(i * PI / 4), cos(i * PI / 4)); _line(c, s, [[v.x * 7.4, v.y * 7.4], [v.x * (10.2 if kind == "clear" else 11.5), v.y * (10.2 if kind == "clear" else 11.5)]], col, 2.2)
		"cloud": cloud.call(1.5)
		"rain": cloud.call(-3.0); for x in [-5, 0, 5]: _line(c, s, [[x + 1, 4], [x - 1, 9]], col, 1.9)
		"storm": cloud.call(-3.5); _poly(c, s, [[1, 1], [-4, 7], [-0.5, 7], [-2, 12], [4, 5], [0.5, 5], [3, 1]], Color("e3ae45"))
		"snow": cloud.call(-3.0); for q in [[-5, 5], [0, 8], [5, 5]]: draw_circle(c + Vector2(q[0], q[1]) * s, 1.6 * s, col)
		"care":
			_poly(c, s, [[0, -10], [9, -7], [8.5, 1], [5, 7], [0, 11], [-5, 7], [-8.5, 1], [-9, -7]], col); _line(c, s, [[-4, 0], [-1, 3.4], [5, -4]], Color("5a8f63") if col.get_luminance() > 0.6 else Color("f8f7f4"), 2.6)
		"isolate": _poly(c, s, [[0, -10], [11, 9], [-11, 9]], col); _line(c, s, [[0, -3.5], [0, 3]], Color("f8f7f4"), 2.6); draw_circle(c + Vector2(0, 6.2) * s, 1.5 * s, Color("f8f7f4"))
		"inspect": _poly(c, s, [[-7, -8], [7, -8], [7, 10], [-7, 10]], col); _poly(c, s, [[-3, -11], [3, -11], [3, -6], [-3, -6]], col); _line(c, s, [[-3.6, 1.5], [-1, 4.4], [4, -2]], Color("f8f7f4"), 2.2)
		"village": _poly(c, s, [[0, -10], [11, -1], [-11, -1]], col); _poly(c, s, [[-7.5, 0], [7.5, 0], [7.5, 9], [-7.5, 9]], col); _poly(c, s, [[-2, 3], [2, 3], [2, 9], [-2, 9]], Color("f8f7f4"))
		"factory": _poly(c, s, [[-10, 9], [-10, -2], [-4, -6], [-4, -2], [2, -6], [2, -2], [5, -4], [5, -11], [9, -11], [9, 9]], col); for x in [-6.5, -1.5, 3.5]: _poly(c, s, [[x - 1.2, 2.5], [x + 1.6, 2.5], [x + 1.6, 5.5], [x - 1.2, 5.5]], Color("343c41") if col.get_luminance() > 0.6 else Color("f8f7f4"))
		"company": _poly(c, s, [[-4, -11], [6, -11], [6, 10], [-4, 10]], col); _poly(c, s, [[-10, -3], [-5, -3], [-5, 10], [-10, 10]], col); _poly(c, s, [[7, 1], [11, 1], [11, 10], [7, 10]], col); for y in [-8.0, -4.0, 0.0, 4.0]: _poly(c, s, [[-2, y], [4, y], [4, y + 1.8], [-2, y + 1.8]], Color("343c41") if col.get_luminance() > 0.6 else Color("f8f7f4"))
		"control": _poly(c, s, [[-10, -8], [10, -8], [10, 5], [-10, 5]], col); _poly(c, s, [[-3, 5], [3, 5], [5, 9], [-5, 9]], col); _line(c, s, [[-7, 1], [-3, -3], [1, 0], [7, -5]], Color("5a8f63") if col.get_luminance() > 0.6 else Color("f8f7f4"), 2.2)
		"shower": _poly(c, s, [[-8, -3], [8, -3], [5, -8], [-5, -8]], col); draw_line(c + Vector2(0, -8) * s, c + Vector2(0, -12) * s, col, 2.4 * s); for q in [[-6, 1], [0, 1], [6, 1], [-6, 6], [0, 6], [6, 6], [-3, 11], [3, 11]]: draw_line(c + Vector2(q[0], q[1]) * s, c + Vector2(q[0], q[1] + 2.6) * s, col, 1.8 * s)
		"wash": for x in [-6, 0, 6]: _poly(c, s, [[x, -9 + absf(x) * 0.5], [x + 3.2, -1], [x - 3.2, -1]], col); draw_circle(c + Vector2(x, 0.6) * s, 3.3 * s, col)
		"look": draw_circle(c + Vector2(-2, -2) * s, 7.0 * s, col); draw_circle(c + Vector2(-2, -2) * s, 4.0 * s, Color("f8f7f4")); _line(c, s, [[3.4, 3.4], [9, 9]], col, 3.4)
		"round": for q in [[-5, 4, 1.0], [3, -4, 1.0]]: draw_circle(c + Vector2(q[0], q[1]) * s, 3.6 * s, col); draw_circle(c + Vector2(q[0] + 0.6, q[1] - 6.0) * s, 2.4 * s, col)
		"nobarn": _poly(c, s, [[0, -10], [10, -3], [10, 9], [-10, 9], [-10, -3]], col); _line(c, s, [[-4, -1], [4, 6]], Color("f8f7f4"), 2.4); _line(c, s, [[4, -1], [-4, 6]], Color("f8f7f4"), 2.4)
		"power": _poly(c, s, [[3, -11], [-7, 2], [-1, 2], [-3, 11], [7, -3], [1, -3]], col)
		"vet": _line(c, s, [[-5, 5], [5, -5]], col, 9.0); draw_circle(c + Vector2(-5, 5) * s, 4.5 * s, col); draw_circle(c + Vector2(5, -5) * s, 4.5 * s, col); _line(c, s, [[-3.4, -3.4], [3.4, 3.4]], Color("343c41") if col.get_luminance() > 0.6 else Color("f8f7f4"), 2.2)
		"op": _poly(c, s, [[-10, 9], [-1.5, 0.5], [1.5, 3.5], [-6.5, 10]], col); _poly(c, s, [[0, -1], [9, -10], [10, -5], [4, 3]], col)
		"stuck": _heart(c, s, col); _line(c, s, [[0, -4.5], [0, 1.5]], Color("f8f7f4"), 2.6); draw_circle(c + Vector2(0, 4.8) * s, 1.5 * s, Color("f8f7f4"))
		"hernia", "prolapse": _line(c, s, [[-6, 6], [6, -6]], col, 8.6); draw_circle(c + Vector2(-6, 6) * s, 4.3 * s, col); draw_circle(c + Vector2(6, -6) * s, 4.3 * s, col); _poly(c, s, [[0, -4], [4, 0], [0, 4], [-4, 0]], Color("f8f7f4"))
		"quiet": _heart(c, s, col); _line(c, s, [[-9, 9], [9, -9]], Color("f8f7f4"), 4.6); _line(c, s, [[-9, 9], [9, -9]], col, 2.0)
		"jabs": _line(c, s, [[-9, 9], [-4, 4]], col, 1.8); _line(c, s, [[-4, 4], [4, -4]], col, 6.0); _line(c, s, [[4, -4], [8, -8]], col, 2.4); _line(c, s, [[5, -11], [11, -5]], col, 2.6)
		"litter": draw_circle(c + Vector2(0, 1) * s, 8.0 * s, col); _poly(c, s, [[-8, -3], [-6.5, -10], [-1.5, -6]], col); _poly(c, s, [[8, -3], [6.5, -10], [1.5, -6]], col); draw_circle(c + Vector2(0, 3) * s, 3.8 * s, Color("f8f7f4")); draw_circle(c + Vector2(-1.5, 3) * s, 1.0 * s, col); draw_circle(c + Vector2(1.5, 3) * s, 1.0 * s, col)
		"fog": for y in [-6, -1, 4, 9]: _line(c, s, [[-9 + (y % 2) * 2, y], [8 + (y % 2) * 2, y]], col, 2.2)
