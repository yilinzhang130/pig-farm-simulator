extends Control
## The year at a glance: four seasons, the usual temperature, the festivals and today.
const D = preload("res://scripts/data.gd")
const Lang = preload("res://scripts/lang.gd")
static func T(s: String) -> String: return Lang.t(s)
const TINT := [Color("dcbfc2"), Color("a9bd86"), Color("d9aa62"), Color("bccad6")]
var farm
func _init() -> void: custom_minimum_size = Vector2(320, 108); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
func _draw() -> void:
	var w := size.x; var h := 78.0; var f := get_theme_default_font(); var ink := Color("20262a")
	for i in 4:
		var b := StyleBoxFlat.new(); b.bg_color = TINT[i]; b.corner_radius_top_left = 10 if i == 0 else 0; b.corner_radius_bottom_left = b.corner_radius_top_left; b.corner_radius_top_right = 10 if i == 3 else 0; b.corner_radius_bottom_right = b.corner_radius_top_right
		draw_style_box(b, Rect2(w * i / 4.0, 0, w / 4.0 + 0.5, h)); draw_string(f, Vector2(w * i / 4.0 + 8, 17), D.SEASONS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
	for q in D.FESTIVALS: draw_rect(Rect2(w * q.from / D.YEAR, 24, maxf(5.0, w * (q.to - q.from) / D.YEAR), h - 24), Color("b9443a"))
	draw_rect(Rect2(w * D.SHOW.day / D.YEAR - 2.0, 24, 4.0, h - 24), Color("c98a22"))      # the County Pig Show
	var line := PackedVector2Array(); for i in 61: line.append(Vector2(w * i / 60.0, h - 6 - (farm.climate(i * 6.0) - 5.0) / 30.0 * (h - 34)))
	draw_polyline(line, ink, 2.0, true)
	var x: float = w * farm.yday() / D.YEAR; draw_line(Vector2(x, 0), Vector2(x, h + 6), ink, 3.0); draw_colored_polygon(PackedVector2Array([Vector2(x - 7, h + 14), Vector2(x + 7, h + 14), Vector2(x, h + 4)]), ink)
	draw_string(f, Vector2(clampf(x - 18, 0, w - 40), h + 28), T("Today"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
