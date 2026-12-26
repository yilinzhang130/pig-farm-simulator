extends Node
## Test builds only: plays a little by itself and tells the test page how it went. web/build.sh adds it when TRY names this folder.
const D = preload("res://scripts/data.gd")
var main
func _ready() -> void: go.call_deferred()
func tell(what: String) -> void: print(what); JavaScriptBridge.eval("fetch('/log',{method:'POST',body:%s})" % JSON.stringify(what))
func ok(good: bool, what: String) -> void: tell(("ok " if good else "FAIL ") + what)
func go() -> void:
	main.save_path = "user://farm.save"; await get_tree().create_timer(1.0).timeout
	if JavaScriptBridge.eval("localStorage.getItem('part')") != "2":
		ok(main.ui.body is FontFile and Array("饲料器“，：长金".split("")).all(func(c): return main.ui.body.has_char(c.unicode_at(0))), "Chinese letters are here")
		main.ui._clear(); main.start("duroc", true, "modern"); var f = main.farm; f.tick(120.0); main.redraw(); await get_tree().create_timer(3.0).timeout
		ok(f.s.pigs.size() > 20, "the farm runs: %d pigs" % f.s.pigs.size()); await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.resize(8, 5, Image.INTERPOLATE_LANCZOS); var seen := {}
		for y in 5: for x in 8: seen[im.get_pixel(x, y).to_html(false).left(2)] = true
		ok(seen.size() > 6, "a real picture: %d tones" % seen.size()); ok(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME) < 3000, "%d things to draw" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		for i in 90:
			if main.sound._loop.values().all(func(p): return p.stream != null): break
			await get_tree().create_timer(1.0).timeout
		ok(main.sound._bank.values().all(func(s): return s != null) and main.music._p.values().all(func(p): return p.stream != null) and main.ui.body.has_char("獠".unicode_at(0)), "sounds, music and rare letters have arrived")
		f.s.money = 54321.0; main.save(); await get_tree().create_timer(1.5).timeout; JavaScriptBridge.eval("localStorage.setItem('part','2');location.reload()"); return
	ok(int(JavaScriptBridge.eval("performance.getEntriesByType('resource').filter(r => r.name.includes('.gz')).length")) == 0, "the second visit loads nothing big")
	main.ui._clear(); main.resume(); ok(main.playing and absf(main.farm.s.money - 54321.0) < 9000.0 and main.farm.s.pigs.size() > 20, "the farm is still here after a reload: $%d, %d pigs" % [main.farm.s.money, main.farm.s.pigs.size()])
	main.ui.reading = false; var was: float = main.farm.s.t; main.Web._last -= 200.0; await get_tree().create_timer(0.5).timeout; ok(main.farm.s.t > was + 190.0, "it catches up on time nobody looked"); tell("done")
