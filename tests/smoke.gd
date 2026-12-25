extends Node
## Checks a finished download: starts a modern farm in Chinese and in English, lets it run, and says what it saw.
## Run: <the game> [--headless] -- --play=<full path to this file> --out=<text file to write>
const D = preload("res://scripts/data.gd")
const Look = preload("res://scripts/look.gd")
var main
var bad := 0
var said := PackedStringArray()
func ok(good: bool, what: String) -> void: said.append(("ok    " if good else "FAIL  ") + what); bad += 0 if good else 1
func _ready() -> void: go.call_deferred()
func go() -> void:
	var out := "smoke.txt"; for a in OS.get_cmdline_user_args(): if a.begins_with("--out="): out = a.trim_prefix("--out=")
	main.save_path = "user://playtest_smoke.save"; ok(D.BREED_ORDER.size() == 24, "24 breeds")
	for n in ["hide_a", "hide_n", "steel_a", "grass_a"]: ok(Look.tex(n).get_width() > 64, "texture " + n)
	for b in D.BREED_ORDER: if load("res://assets/mesh/pig_%s.res" % b) == null: ok(false, "the body of a " + b)
	ok(main.sound._bank.values().all(func(s): return s != null), "%d sounds" % main.sound._bank.size())
	ok(main.music._p.values().all(func(p): return p.stream != null and p.stream.get_length() > 60.0 and p.stream.loop_mode != 0), "%d pieces of music" % main.music._p.size())
	main.ui._clear(); main.start("duroc", true, "modern"); var f = main.farm; await get_tree().create_timer(1.0).timeout
	f.tick(400.0); ok(f.s.pigs.size() > 20 and f.s.rooms.size() > 3, "the farm runs: %d pigs, %d rooms, %d people" % [f.s.pigs.size(), f.s.rooms.size(), f.s.staff.size()])
	ok(f.s.food.price.size() >= 7 and f.sack_price() > 5.0 and f.eaten() > 0.0, "feed has prices: $%.1f a sack" % f.sack_price()); ok(f.s.has("epi") and f.s.has("sick") and not f.moves().is_empty(), "illness, land and a next step")
	main.save(); ok(FileAccess.file_exists(main.save_path), "it saves"); DirAccess.remove_absolute(ProjectSettings.globalize_path(main.save_path)); main.save_path = "user://playtest_smoke.save"
	main.Lang.use("zh"); ok(main.Lang.t("Pig Farm Simulator") == "\u517b\u732a\u573a\u6a21\u62df\u5668", "Chinese"); ok(main.ui.bold.has_char(0x732a), "a font with Chinese characters: %s" % main.ui.bold.has_char(0x732a)) if OS.get_name() != "Linux" else null
	if DisplayServer.get_name() != "headless":
		main.redraw(); await get_tree().create_timer(3.0).timeout; await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.resize(8, 5, Image.INTERPOLATE_LANCZOS); var seen := {}
		for y in 5: var line := ""; for x in 8: var c := im.get_pixel(x, y); line += c.to_html(false) + " "; seen[c.to_html(false).left(2)] = true
		ok(seen.size() > 6, "a real picture: %d tones, drawn with %s on %s" % [seen.size(), RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()])
	said.append("%s: %d failed" % [OS.get_name(), bad]); var t := FileAccess.open(out, FileAccess.WRITE); t.store_string("\n".join(said) + "\n"); t.close(); print("\n".join(said)); get_tree().quit(1 if bad else 0)
