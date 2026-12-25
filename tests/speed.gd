extends Node
## Measures how smoothly a big farm runs. Run with --disable-vsync.
var main
var n := 0
var t := 0.0
var worst := 0.0
var going := false
func _ready() -> void: go.call_deferred()
func go() -> void:
	main.save_path = "user://playtest_speed.save"; main.start("duroc"); var f = main.farm; f.s.money = 90000.0
	for i in 4: f.build("grow", Rect2i(5 + i * 6, 12, 5, 5), 0); f.build("grow", Rect2i(5 + i * 6, 5, 5, 5), 0)
	for i in 6: f.build("mother", Rect2i(1 + i * 4, 0, 3, 3), 0)
	for r in f.rooms_of("grow"): f.buy_pigs(["duroc", "jinhua", "min"][r.id % 3], true, 18, r.id)
	for r in f.rooms_of("mother"): f.buy_adult("sow", "meishan", r.id)
	for i in 3: f.hire(0)
	f.s.sacks = 100.0; f.tick(150.0); main.far = 40.0; main.focus = Vector3(15, 0, 9); main.redraw()
	await get_tree().create_timer(3.0).timeout; going = true; await get_tree().create_timer(8.0).timeout
	print("SPEED: %s, 3D at %.2f, %d pigs, %d people, %.0f frames a second, slowest frame %.0f ms, %.1f million triangles" % [get_window().size, get_viewport().scaling_3d_scale, f.s.pigs.size(), f.s.staff.size(), n / t, worst * 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6]); get_tree().quit()
func _process(dt: float) -> void: if going: n += 1; t += dt; worst = maxf(worst, dt)
