extends Node
## Listens to the music in the real game: when each piece plays, stops, waits and repeats. Three parts that can run at the same time.
## Run: Godot --headless --path . -- --play=res://tests/music.gd --part=<title|farm|rounds> --out=<folder for recordings>
var main
var out := "/tmp"
var part := "title"
var bad := 0
var m
func ok(what: String, good: bool) -> void: print(("ok    " if good else "FAIL  ") + what); bad += 0 if good else 1
func rest(secs: float) -> void: await get_tree().create_timer(secs).timeout
func plays(k: String) -> bool: return m._p[k].playing and not m._p[k].stream_paused and m._v[k] > 0.0
func at(k: String) -> float: return m._p[k].get_playback_position()
func near_end(k: String, secs: float) -> void: m._p[k].seek(m._p[k].stream.get_length() - secs)
## Records what comes out for a while.
func hear(n: String, secs: float) -> void:
	var rec := AudioEffectRecord.new(); AudioServer.add_bus_effect(0, rec); var i := AudioServer.get_bus_effect_count(0) - 1; rec.set_recording_active(true); await rest(secs); rec.set_recording_active(false)
	if rec.get_recording(): rec.get_recording().save_to_wav("%s/music_%s.wav" % [out, n])
	AudioServer.remove_bus_effect(0, i)
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		if a.begins_with("--part="): part = a.trim_prefix("--part=")
	main.save_path = "user://playtest_music_%s.save" % part; go.call_deferred()
func go() -> void:
	m = main.music; m.file = "user://playtest_music_%s.txt" % part; m.on = true; await call(part); if part == "again": return      # the game was built again, and a new copy of this test reads the result
	for x in [m.file, main.save_path]: if FileAccess.file_exists(x): DirAccess.remove_absolute(ProjectSettings.globalize_path(x))
	print("MUSIC %s: %d failed" % [part, bad]); get_tree().quit(1 if bad else 0)
func title() -> void:
	if Engine.has_meta("again"): bad = Engine.get_meta("bad"); await rest(1.0); var was: float = Engine.get_meta("again"); ok("after a change of language the tune goes on where it was (%.1f s, then %.1f s)" % [was, at("theme")], at("theme") > was); return
	main.ui.title(false); await rest(1.0); ok("the theme plays on the start screen, alone", plays("theme") and not plays("farm")); await hear("theme", 12.0)
	near_end("theme", 5.0); await hear("theme_join", 10.0); ok("the theme repeats", plays("theme") and at("theme") < 9.0)
	m.flip(); await rest(1.0); ok("no music after the note button", not plays("theme")); m.flip(); await rest(1.0); ok("music again, from the same place", plays("theme") and at("theme") > 5.0)
	Engine.set_meta("again", at("theme")); Engine.set_meta("bad", bad); get_tree().reload_current_scene(); part = "again"
func farm_() -> void:
	main.ui._clear(); main.start("duroc", true, "modern"); var f = main.farm; f.quiet = true; f.tick(200.0); f.quiet = false; main.redraw(); main.sound.on = true; f.s.weather = {"kind": "clear", "left": 1.0e6}; f.s.day = 120.0
func farm() -> void:
	main.ui.title(false); await rest(1.0); farm_(); m._wait = 99.0; await rest(6.0); ok("the theme has faded out on the farm", not m._begun.theme and not m._p.theme.playing); ok("the farm is heard alone first", not plays("farm")); await hear("farm_only", 14.0)
	m._wait = 0.0; await rest(0.5); ok("then the quiet piece begins", plays("farm") and not plays("theme")); await hear("farm_and_music", 14.0)
	main.paused = true; await rest(1.2); var was := at("farm"); ok("a pause is silent", not plays("farm")); await rest(1.0); main.paused = false; await rest(1.0); ok("and it goes on where it was (%.1f s, then %.1f s)" % [was, at("farm")], plays("farm") and at("farm") >= was and at("farm") < was + 3.0 and was > 10.0)
	main.sound.on = false; await rest(1.2); ok("the sound button silences the music too", not plays("farm")); main.sound.on = true; await rest(1.0); ok("and brings it back", plays("farm"))
func rounds() -> void:
	farm_(); m._wait = 0.0; await rest(2.0); near_end("farm", 5.0); await hear("farm_join", 9.0); ok("the quiet piece plays a second time", plays("farm") and m._round == 1)
	near_end("farm", 7.0); await hear("farm_end", 9.0); ok("then it stops and rests for %d s" % int(m._wait), not m._begun.farm and not m._p.farm.playing and m._wait > 100.0)
	m._wait = 0.0; await rest(1.0); ok("it starts from the beginning after the rest", plays("farm") and at("farm") < 3.0)
	main.playing = false; main.ui.title(false); var both := false; for i in 40: await rest(0.05); both = both or (plays("farm") and plays("theme"))
	ok("back on the start screen the theme returns, never both at once", plays("theme") and not both)
