extends Control
## Two tiny charts: a level bar and the pork price line.
var value := 0.0
var points: Array = []
var next: Array = []              # forecast, drawn faintly after the line
var usual := 0.0                  # a dashed line at the usual price
var fill := Color("5a8f63")
var track := Color(0.12, 0.15, 0.17, 0.13)
func _init(c := Color("5a8f63"), h := 10.0) -> void: fill = c; custom_minimum_size = Vector2(40, h); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL; size_flags_vertical = Control.SIZE_SHRINK_CENTER
func put(v: float, c = null) -> void:
	if c: fill = c
	value = clampf(v, 0, 1); queue_redraw()
func plot(p: Array, ahead := []) -> void: points = p.duplicate(); next = ahead; queue_redraw()
func _draw() -> void:
	if points.is_empty():
		var sb := StyleBoxFlat.new(); sb.set_corner_radius_all(int(size.y / 2)); sb.bg_color = track; draw_style_box(sb, Rect2(Vector2.ZERO, size))
		if value > 0.01: sb.bg_color = fill; draw_style_box(sb, Rect2(0, 0, maxf(size.y, size.x * value), size.y))
		return
	var all := points + next; var lo: float = all.min() - 0.05; var hi: float = all.max() + 0.05; var line := PackedVector2Array(); var ahead := PackedVector2Array(); var step := size.x / (all.size() - 1)
	if usual: lo = minf(lo, usual - 0.1); hi = maxf(hi, usual + 0.1)
	var y := func(v: float) -> float: return size.y - (v - lo) / (hi - lo) * size.y
	for i in points.size(): line.append(Vector2(step * i, y.call(points[i])))
	var last: Vector2 = line[-1]; var area := line.duplicate(); area.append(Vector2(last.x, size.y)); area.append(Vector2(0, size.y)); draw_colored_polygon(area, Color(fill, 0.16))
	if usual: draw_dashed_line(Vector2(0, y.call(usual)), Vector2(size.x, y.call(usual)), Color(0.12, 0.15, 0.17, 0.4), 1.5, 7.0)
	if next.size() > 1:
		ahead.append(last); for i in range(1, next.size()): ahead.append(Vector2(step * (points.size() - 1 + i), y.call(next[i])))
		draw_polyline(ahead, Color(fill, 0.5), 2.5, true)
	draw_polyline(line, fill, 2.5, true); draw_circle(last, 4.0, fill)
