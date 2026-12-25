extends Node
## Draws the app icon from the game's own pig. Run through --play like the other tools, with --out=<file.png>
const M = preload("res://scripts/models.gd")
var main
func _ready() -> void: go.call_deferred()
func go() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--out="): out = a.trim_prefix("--out=")
	var v := SubViewport.new(); v.size = Vector2i(1024, 1024); v.own_world_3d = true; v.transparent_bg = true; v.msaa_3d = Viewport.MSAA_8X; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(v)
	var p := M.pig("large_white"); p.rotation.y = 0.62; v.add_child(p); p.get_child(0).get_child(0).set_instance_shader_parameter("head", Vector4(-0.12, -0.10, 1.12, 0))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-42, 28, 0); l.light_energy = 1.5; l.shadow_enabled = true; v.add_child(l)
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0, 0, 0, 0); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("fff3ea"); e.ambient_light_energy = 0.6; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_white = 2.5; var w := WorldEnvironment.new(); w.environment = e; v.add_child(w)
	var c := Camera3D.new(); c.fov = 19.5; v.add_child(c); c.look_at_from_position(Vector3(0.09, 0.95, 4.1), Vector3(0.14, 0.42, 0))
	var o := SubViewport.new(); o.size = Vector2i(1024, 1024); o.transparent_bg = true; o.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(o)
	var b := Panel.new(); var s := StyleBoxFlat.new(); s.bg_color = Color("55694c"); s.set_corner_radius_all(185); s.corner_detail = 20; b.add_theme_stylebox_override("panel", s); b.position = Vector2(100, 100); b.size = Vector2(824, 824); b.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW; o.add_child(b)
	var t := TextureRect.new(); t.texture = v.get_texture(); t.position = Vector2(-100, -100); b.add_child(t)
	for i in 10: await get_tree().process_frame
	await RenderingServer.frame_post_draw; o.get_texture().get_image().save_png(out); get_tree().quit()
