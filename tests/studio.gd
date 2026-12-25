extends Node3D
## A plain stage for checking models close up. Run: Godot --path . -s is not needed: use tests/studio.tscn with --out=<folder>
const M = preload("res://scripts/models.gd")
const Look = preload("res://scripts/look.gd")
const Scenery = preload("res://scripts/scenery.gd")
func _ready() -> void:
	var out := "/tmp"; for a in OS.get_cmdline_user_args(): if a.begins_with("--out="): out = a.trim_prefix("--out=")
	Scenery._light(self); Look.start(); M.part(self, M.box(30, 0.1, 30), Vector3(0, -0.05, 0), Look.surf("soil", Color.WHITE, {"per": 3.2, "keep": 0.0})); M.part(self, M.box(5, 0.06, 2.2), Vector3(0, 0, -0.1), Look.surf("straw", Color.WHITE, {"per": 1.7, "keep": 0.0}))
	var i := 0
	for b in M.LOOK: var p := M.pig(b); p.position = Vector3(-1.9 + (i % 3) * 1.55, 0.03, -0.7 + (i / 3) * 1.15); p.rotation.y = 0.75 + (i % 2) * 0.35; add_child(p); i += 1
	for k in 3: var h := M.human(k == 0, k + 2); h.position = Vector3(2.55 + k * 0.55, 0, -0.4 + 0.25 * k); h.rotation.y = -0.3 + k * 0.3; h.scale = Vector3.ONE * 1.18; add_child(h)
	var cam := Camera3D.new(); cam.fov = 26.0; add_child(cam); cam.look_at_from_position(Vector3(0.6, 4.0, 7.0), Vector3(0.55, 0.35, -0.2)); await get_tree().create_timer(1.2).timeout; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/st1.png")
	cam.look_at_from_position(Vector3(-0.5, 1.3, 3.4), Vector3(-0.35, 0.35, 0.3)); await get_tree().create_timer(0.3).timeout; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/st2.png"); get_tree().quit()
