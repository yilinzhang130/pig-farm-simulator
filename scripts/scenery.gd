extends RefCounted
## The country around the farm: lane, farmhouse, rice terraces, bamboo, hills.
const D = preload("res://scripts/data.gd")
const M = preload("res://scripts/models.gd")
const BarnLook = preload("res://scripts/barnlook.gd")
const Look = preload("res://scripts/look.gd")
const Web = preload("res://scripts/web.gd")

static func build(root: Node3D) -> void:
	# The scenery is built again when the language changes, so nothing may point at the old one.
	for l in [_land, _leaf, _cabbages, _burst, _yards, _west, _gaps]: l.clear()
	_wild.clear(); _own.clear(); _root = root; owned = {}
	_fall.clear(); _party.clear(); _light(root)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(260, 220); g.mesh = pm; g.position = Vector3(D.W / 2.0, -0.06, 10); g.material_override = _ground(); root.add_child(g)
	# The farm yard, the lane and its verges
	M.part(root, M.box(D.W + 0.6, 0.06, D.H + 0.3), Vector3(D.W / 2.0, -0.035, D.H / 2.0 - 0.1), _yard())
	M.part(root, M.box(200, 0.05, D.LANE - 0.5), Vector3(D.W / 2.0, -0.02, D.H + D.LANE / 2.0), _lane())
	for z in [D.H + 0.13, D.H + D.LANE - 0.13]: M.part(root, M.box(200, 0.075, 0.16), Vector3(D.W / 2.0, 0.0, z), Look.surf("concrete", Color("c4c0b6"), {"per": 2.0, "keep": 0.0, "grime": 0.5}))
	var old := Node3D.new(); root.add_child(old); _fence(old); var steel := Node3D.new(); root.add_child(steel); _steel_fence(steel); steel.visible = false; _yards = [old, steel]; _house(root); _terraces(root); _plants(root); _patch(root); _festivals(root); _sky(root)
	for n in _yards + _west + _gaps + _cabbages + _wild.values() + ([_meadow] if _meadow else []): n.set_meta("apart", true)      # these come and go
	Web.pack(root)

# ---------------------------------------------------------------- the year on the land
static var _sun: DirectionalLight3D
static var _env: Environment
static var _land: Array = []        # shader materials that take the season's colours
static var _leaf: Array = []
static var _fall := {}              # rain and snow in the air
static var _cabbages: Array = []
static var _party := {}
static var _burst: Array = []
static var now := {"rain": 0.0, "snowing": 0.0, "snow": 0.0, "fog": 0.0, "heat": 0.0, "dark": 0.0, "flash": 0.0}
static var _bolt := 4.0
static var reach := 0.0             # how much further you can see, when the camera is far away
static var _rocket := 0.0
## day, grass dark, grass light, leaves, light leaves, rice, how much of the water the rice hides
const LOOKS := [
	[0.0, Color(0.27, 0.36, 0.14), Color(0.42, 0.48, 0.20), Color("d9a3ae"), Color("e8c6cc"), Color(0.45, 0.42, 0.26), 0.0],
	[42.0, Color(0.21, 0.38, 0.10), Color(0.38, 0.52, 0.16), Color("d9a3ae"), Color("e8c6cc"), Color(0.50, 0.70, 0.22), 0.30],
	[68.0, Color(0.20, 0.38, 0.10), Color(0.37, 0.52, 0.15), Color("5f8a3a"), Color("76974a"), Color(0.44, 0.66, 0.18), 0.45],
	[135.0, Color(0.19, 0.36, 0.10), Color(0.34, 0.48, 0.14), Color("456d2f"), Color("577d38"), Color(0.33, 0.55, 0.14), 0.75],
	[188.0, Color(0.23, 0.37, 0.11), Color(0.42, 0.48, 0.16), Color("56702f"), Color("76833a"), Color(0.56, 0.60, 0.18), 1.0],
	[222.0, Color(0.36, 0.37, 0.13), Color(0.56, 0.49, 0.20), Color("a85c26"), Color("bf8830"), Color(0.86, 0.65, 0.20), 1.0],
	[262.0, Color(0.38, 0.35, 0.17), Color(0.55, 0.47, 0.24), Color("84502a"), Color("97693a"), Color(0.56, 0.44, 0.25), 1.0],
	[300.0, Color(0.33, 0.34, 0.20), Color(0.48, 0.45, 0.28), Color("6b5f49"), Color("776b55"), Color(0.46, 0.38, 0.25), 0.8],
	[342.0, Color(0.32, 0.35, 0.19), Color(0.47, 0.46, 0.27), Color("6b5f49"), Color("776b55"), Color(0.45, 0.40, 0.25), 0.3],
	[360.0, Color(0.27, 0.36, 0.14), Color(0.42, 0.48, 0.20), Color("d9a3ae"), Color("e8c6cc"), Color(0.45, 0.42, 0.26), 0.0]]
static func live(farm, dt: float, focus: Vector3) -> Array:
	if Engine.get_process_frames() % 12 == 0:
		if _own.is_empty() or _own.keys().any(func(k): return _own[k].get_meta("sig") != LandLook.sig(farm, k)): land(farm)
		for k in _own: LandLook.live(farm, _own[k])
	var made := []; var d: float = farm.yday(); var k: String = farm.s.weather.kind; var a = LOOKS[0]; var b = LOOKS[1]
	for i in range(1, LOOKS.size()):
		if d <= LOOKS[i][0]: a = LOOKS[i - 1]; b = LOOKS[i]; break
	var t: float = clampf((d - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	for q in [["rain", k in ["rain", "storm"], 0.5], ["snowing", k == "snow", 0.4], ["fog", k == "fog", 0.25], ["heat", k == "heat", 0.3], ["dark", k in ["storm", "rain", "snow", "cloud", "cold"], 0.4]]: now[q[0]] = move_toward(now[q[0]], 1.0 if q[1] else 0.0, dt * q[2])
	now.snow = move_toward(now.snow, 1.0 if k == "snow" else (0.75 if k == "cold" and now.snow > 0.1 else 0.0), dt * (0.045 if k == "snow" else 0.03))
	Look.weather(now.snow, now.rain)
	var tone := func(i: int) -> Vector3: var c: Color = (a[i] as Color).lerp(b[i], t); var g := c.get_luminance(); return Vector3(lerpf(g, c.r, 0.90), lerpf(g, c.g, 0.90), lerpf(g, c.b, 0.90)) * 0.36
	var ga: Vector3 = tone.call(1); var gb: Vector3 = tone.call(2); var rice: Vector3 = tone.call(5) * 1.05
	for m in _land: m.set_shader_parameter("ga", ga); m.set_shader_parameter("gb", gb); m.set_shader_parameter("rice", rice); m.set_shader_parameter("cover", lerpf(a[6], b[6], t))
	for i in 2: var c: Color = (a[3 + i] as Color).lerp(b[3 + i], t); _leaf[i].set_shader_parameter("tint", c); _leaf[i].set_shader_parameter("thin", 0.32 if d > 290.0 and d < 352.0 else 0.0)
	# Light
	_bolt -= dt
	if k == "storm" and _bolt < 0.0 and dt < 1.0: _bolt = randf_range(5.0, 11.0); now.flash = 1.0; made.append("thunder")
	now.flash = move_toward(now.flash, 0.0, dt * 3.5)
	var cold := clampf((14.0 - farm.s.temp) / 14.0, 0.0, 1.0)
	_sun.light_energy = 1.75 * lerpf(1.0, 0.36 if k != "cloud" else 0.62, now.dark) * lerpf(1.0, 1.12, now.heat) + now.flash * 1.6; _sun.shadow_opacity = lerpf(1.0, 0.62, now.dark)
	_sun.light_color = Color("fff0d6").lerp(Color("ffdcae"), now.heat).lerp(Color("eef2ff"), cold * 0.6)
	_env.ambient_light_energy = 0.78 + 0.16 * now.dark + now.flash * 0.4; _env.ambient_light_color = Color("c3d3ea").lerp(Color("c9ced6"), now.dark); _env.fog_light_color = Color("c9d6da").lerp(Color("98a4ae"), now.dark * 0.8); _env.fog_depth_begin = lerpf(60.0, 14.0, now.fog) + reach; _env.fog_depth_end = lerpf(220.0, 95.0, now.fog) + reach * 2.0; _env.background_energy_multiplier = lerpf(1.0, 0.7, now.dark)
	for q in ["rain", "snowing"]: var p: GPUParticles3D = _fall[q]; p.visible = now[q] > 0.02; p.emitting = now[q] > 0.02; p.amount_ratio = maxf(0.05, now[q]); p.position = Vector3(focus.x, 11.0, focus.z)
	for i in _cabbages.size(): var c: Node3D = _cabbages[i]; var up := clampf(farm.s.cabbage - i, 0.0, 1.0); c.visible = up > 0.05; c.scale = Vector3.ONE * maxf(0.05, up)
	# Festivals
	for f in D.FESTIVALS:
		var n: Node3D = _party[f.id]; n.visible = d > f.from - 12.0 and d < f.to + 2.0
		if n.visible: for i in n.get_child_count(): var c := n.get_child(i) as Node3D; if c.has_meta("sway"): c.rotation.z = sin(Time.get_ticks_msec() / 700.0 + i) * 0.13
	_rocket -= dt
	if farm.festival().get("id", "") == "spring" and _rocket < 0.0 and dt < 1.0:
		_rocket = randf_range(0.5, 1.9); var p: CPUParticles3D = _burst[randi() % _burst.size()]
		if not p.emitting: p.position = focus + Vector3(randf_range(-13, 13), randf_range(3.5, 6.0), randf_range(-9, 6)); p.color = [Color("ffd23c"), Color("ff5a4a"), Color("7fe0a0"), Color("ff9ad0")][randi() % 4]; p.restart(); p.emitting = true; made.append("bang")
	return made
static func _sky(root: Node3D) -> void:
	var flat := func(c: Color) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = c; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; return m
	for q in ["rain", "snowing"]:
		var p := GPUParticles3D.new(); var m := ParticleProcessMaterial.new(); var wet: bool = q == "rain"; p.amount = 1500 if wet else 1100; p.lifetime = 0.75 if wet else 7.0; p.preprocess = p.lifetime; p.visibility_aabb = AABB(Vector3(-40, -20, -40), Vector3(80, 40, 80)); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(24, 0.5 if wet else 3.0, 19); m.direction = Vector3(0.08, -1, 0); m.spread = 2.0 if wet else 25.0; m.gravity = Vector3(0, -14, 0) if wet else Vector3(0.12, -0.35, 0)
		m.initial_velocity_min = 12.0 if wet else 0.9; m.initial_velocity_max = 16.0 if wet else 1.6
		if not wet: m.scale_min = 0.6; m.scale_max = 1.4
		p.process_material = m; p.draw_pass_1 = M.box(0.010, 0.60, 0.010) if wet else M.ball(0.034); p.material_override = flat.call(Color(0.78, 0.84, 0.90, 0.24) if wet else Color(1, 1, 1, 0.92)); root.add_child(p); _fall[q] = p; p.emitting = false; p.visible = false
	for i in 6:
		var p := CPUParticles3D.new(); p.emitting = false; p.one_shot = true; p.explosiveness = 0.96; p.amount = 60; p.lifetime = 1.1; p.direction = Vector3.UP; p.spread = 180.0; p.initial_velocity_min = 2.6; p.initial_velocity_max = 3.8; p.gravity = Vector3(0, -2.6, 0); p.damping_min = 1.0; p.damping_max = 1.8; p.mesh = M.ball(0.06)
		var fade := Curve.new(); fade.add_point(Vector2(0, 1)); fade.add_point(Vector2(0.6, 0.8)); fade.add_point(Vector2(1, 0)); p.scale_amount_curve = fade
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; p.material_override = m; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(p); _burst.append(p)
static func _patch(root: Node3D) -> void:
	var q: Rect2 = D.PATCH; var mid := Vector3(q.position.x + q.size.x / 2, 0, q.position.y + q.size.y / 2)
	M.part(root, M.box(q.size.x + 0.5, 0.08, q.size.y + 0.4), mid + Vector3(0, -0.02, 0), Look.surf("soil", Color("8a8884"), {"per": 1.6, "keep": 0.0, "bump": 1.3}))
	for i in 2: M.part(root, M.ball(0.5), mid + Vector3(0, 0.0, -0.42 + i * 0.84), Look.surf("soil", Color("74726e"), {"per": 1.2, "keep": 0.0, "bump": 1.5}), Vector3.ZERO, Vector3(q.size.x + 0.2, 0.20, 0.62))
	for i in D.CABBAGES: var c := M.cabbage(); c.position = Vector3(q.position.x + 0.5 + (i % 7) * (q.size.x - 1.0) / 6.0, 0.06, mid.z - 0.42 + (i / 7) * 0.84); c.rotation.y = i * 1.3; root.add_child(c); _cabbages.append(c)
	M.part(root, M.box(0.08, 0.9, 0.08), Vector3(q.end.x + 0.6, 0.45, q.position.y + 0.2), Look.wood()); M.part(root, M.box(1.0, 0.42, 0.06), Vector3(q.end.x + 0.6, 0.85, q.position.y + 0.25), Look.paint(Color("d8d3c6")))
	for x in [-0.25, 0.05]: M.part(root, M.ball(0.11), Vector3(q.end.x + 0.6 + x, 0.85, q.position.y + 0.29), M.mat(Color("82b757")), Vector3.ZERO, Vector3(1, 1, 0.3))
	M.part(root, M.box(0.3, 0.06, 0.02), Vector3(q.end.x + 0.85, 0.85, q.position.y + 0.29), M.mat(Color("d8332c")), Vector3(0, 0, 0.7)); M.part(root, M.box(0.3, 0.06, 0.02), Vector3(q.end.x + 0.85, 0.85, q.position.y + 0.29), M.mat(Color("d8332c")), Vector3(0, 0, -0.7))
## Poles along the lane with something different to hang at each festival.
static func _festivals(root: Node3D) -> void:
	for f in D.FESTIVALS:
		var n := Node3D.new(); n.visible = false; root.add_child(n); _party[f.id] = n
		for side in 2:
			var z: float = D.H + 0.02 if side == 0 else D.H + D.LANE + 0.1
			for i in 7:
				var x := -1.0 + i * 5.4; M.part(n, M.tube(0.05, 0.04, 2.3, 8), Vector3(x, 1.15, z), Look.wood(Color("b0745e")))
				if i == 6: continue
				for j in 5:
					var u := (j + 0.5) / 5.0; var at := Vector3(x + u * 5.4, 2.2 - sin(u * PI) * 0.45, z); M.part(n, M.box(1.1, 0.02, 0.02), at, M.mat(Color("5a3a34")), Vector3(0, 0, -cos(u * PI) * 0.26))
					var h := Node3D.new(); h.position = at; h.set_meta("sway", true); n.add_child(h)
					match f.id:
						"spring": M.part(h, M.ball(0.21), Vector3(0, -0.28, 0), M.mat(Color("8f140e"), 0.6, 0.35), Vector3.ZERO, Vector3(1, 0.82, 1)); M.part(h, M.tube(0.085, 0.085, 0.38, 14), Vector3(0, -0.28, 0), M.mat(Color("a8812f"), 0.5)); M.part(h, M.tube(0.012, 0.028, 0.24, 8), Vector3(0, -0.58, 0), M.mat(Color("9c2f22")))
						"moon": M.part(h, M.ball(0.2), Vector3(0, -0.27, 0), M.mat(Color("d8b874"), 0.6, 0.45) if j % 2 else M.mat(Color("c98a48"), 0.6, 0.4))
						_:
							var tri := PrismMesh.new(); tri.size = Vector3(0.34, 0.42, 0.02); M.part(h, tri, Vector3(0, -0.24, 0), M.mat([Color("2f9e6b"), Color("e0483c"), Color("f2b92e"), Color("3c7fc0")][(i + j) % 4], 0.7), Vector3(0, 0, PI))

static func _light(root: Node3D) -> void:
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-46, -42, 0); sun.light_color = Color("fff0d6"); sun.light_energy = 1.75; sun.light_angular_distance = 0.6
	sun.shadow_enabled = true; sun.shadow_blur = 1.0; sun.directional_shadow_max_distance = 85.0; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if Web.simple() else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.8
	root.add_child(sun); _sun = sun
	var e := Environment.new(); var sky := Sky.new(); var sm := ProceduralSkyMaterial.new(); sm.sky_top_color = Color("5f86b5"); sm.sky_horizon_color = Color("c7d3da"); sm.ground_bottom_color = Color("4d483c"); sm.ground_horizon_color = Color("a9a894"); sm.sun_angle_max = 20.0; sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_128; sky.process_mode = Sky.PROCESS_MODE_QUALITY
	e.background_mode = Environment.BG_SKY; e.sky = sky; e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_sky_contribution = 0.55; e.ambient_light_color = Color("c3d3ea"); e.ambient_light_energy = 0.78; e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.tonemap_exposure = 0.62 if Web.simple() else 1.12      # measured: with these two numbers both kinds of graphics show the same colours
	e.ssao_enabled = true; e.ssao_radius = 0.55; e.ssao_intensity = 2.4; e.ssao_power = 1.4; e.ssao_light_affect = 0.12
	e.fog_enabled = true; e.fog_mode = Environment.FOG_MODE_DEPTH; e.fog_depth_begin = 60.0; e.fog_depth_end = 220.0; e.fog_light_color = Color("c9d6da"); e.fog_density = 0.7; e.fog_sky_affect = 0.0
	e.glow_enabled = true; e.glow_intensity = 0.22; e.glow_bloom = 0.0; e.glow_hdr_threshold = 1.3
	e.adjustment_enabled = true; e.adjustment_saturation = 1.08; e.adjustment_contrast = 1.06
	var w := WorldEnvironment.new(); w.environment = e; root.add_child(w); _env = e

static func _shader(code: String) -> ShaderMaterial:
	var sh := Shader.new(); Web.shade(sh, code); var m := ShaderMaterial.new(); m.shader = sh
	return m
static func _give(m: ShaderMaterial, set: Dictionary) -> ShaderMaterial:
	for k in set: m.set_shader_parameter(k, Look.tex(set[k]))
	return m
const SEASONAL := "shader_type spatial;uniform vec3 ga=vec3(0.10,0.16,0.05);uniform vec3 gb=vec3(0.16,0.21,0.07);uniform vec3 rice=vec3(0.16,0.25,0.07);uniform float cover=0.5;global uniform float snow;global uniform float wet;"
const NOISE := "
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
varying vec3 wp;
"
const LAND := "uniform sampler2D gt:source_color,filter_linear_mipmap_anisotropic,repeat_enable;uniform sampler2D gn:filter_linear_mipmap_anisotropic,repeat_enable;uniform sampler2D st:source_color,filter_linear_mipmap_anisotropic,repeat_enable;uniform sampler2D sn:filter_linear_mipmap_anisotropic,repeat_enable;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
const mat2 R=mat2(vec2(.80,.60),vec2(-.60,.80));
// Each texture is laid twice at different sizes and angles, so the eye cannot find the repeat
void lay(sampler2D t:source_color,sampler2D m,vec2 p,float per,float mixer,out vec3 c,out vec4 q){vec2 u=p/per,v=R*p/(per*1.63);c=mix(texture(t,u).rgb,texture(t,v).rgb,mixer);vec4 a=texture(m,u),b=texture(m,v);vec2 bs=transpose(R)*(b.xy*2.0-1.0);q=vec4(mix(a.xy*2.0-1.0,bs,mixer),mix(a.zw,b.zw,mixer));}
void finish(vec3 c,vec4 q,float bump,float rough,vec3 vm,inout vec3 alb){}
"
static func _seasonal(code: String) -> ShaderMaterial: var m := _shader(SEASONAL + NOISE + code); _land.append(m); return m
static func _textured(code: String) -> ShaderMaterial: return _give(_seasonal(LAND.replace("void finish(vec3 c,vec4 q,float bump,float rough,vec3 vm,inout vec3 alb){}\n", "").replace("sampler2D t:source_color", "sampler2D t") + code), {"gt": "grass_a", "gn": "grass_n", "st": "soil_a", "sn": "soil_n"})
const FIELD := "vec2 wq=R*wp.xz+vec2(n(wp.xz*.31),n(wp.xz*.27+5.0))*4.0;float b=n(wp.xz*.9),big=n(wq*.11)*.62+n(wq*.24+3.0)*.38,mid=n(wq*.33+7.0)*.7+n(wp.xz*.71)*.3;vec3 g;vec4 gq;lay(gt,gn,wp.xz,1.55,smoothstep(.35,.65,n(wp.xz*.55)),g,gq);vec3 so;vec4 sq;lay(st,sn,wp.xz,2.9,smoothstep(.35,.65,n(wp.xz*.4+3.0)),so,sq);
vec3 gm=textureLod(gt,vec2(.5),12.0).rgb;float gl=dot(g,vec3(.3,.6,.1))/dot(gm,vec3(.3,.6,.1));gl=min(gl,1.55);vec3 grass=mix(ga,gb,clamp(big*.6+mid*.55-.1,0.0,1.0))*mix(1.0,gl,.55)*mix(vec3(1.0),g/gm/max(gl,.2),.35);so=mix(vec3(dot(so,vec3(.3,.6,.1))),so,.72)*mix(.72,.92,mid);
"
static func _ground() -> ShaderMaterial:
	return _textured("void fragment(){" + FIELD + "float bare=smoothstep(.66,.80,mid*.6+big*.4+(sq.w-gq.w)*.30);vec3 c=mix(grass,so,bare*.8);vec4 q=mix(gq,sq,bare);
float sw=smoothstep(0.0,.45,snow*1.25-b*.3-q.w*.25)*step(.01,snow);c=mix(c*(1.0-.25*wet),vec3(.80,.84,.90),sw*.97);ALBEDO=c;ROUGHNESS=mix(.96,.62,wet*(1.0-sw));SPECULAR=.25;NORMAL=normalize((VIEW_MATRIX*vec4(normalize(vec3(q.x*(1.0-.7*sw),1.0,q.y*(1.0-.7*sw))),0.0)).xyz);}")
static func _yard() -> ShaderMaterial:
	var m := _textured("uniform float grid=0.0;uniform float paved=0.0;uniform sampler2D pave:source_color,filter_linear_mipmap_anisotropic,repeat_enable;uniform vec2 size=vec2(%.1f,%.1f);
void fragment(){" % [D.W, D.H] + FIELD + "vec2 e=min(wp.xz,size-wp.xz);float edge=min(e.x,e.y);float grow=smoothstep(.50,.66,mid*.42+big*.36+smoothstep(1.4,.0,edge)*.30+(gq.w-sq.w)*.34);
float worn=smoothstep(1.0,.2,abs(wp.z-size.y+1.1));grow*=1.0-worn*.85;float pv=paved*(1.0-.55*smoothstep(.60,.80,mid*.55+big*.25+smoothstep(1.0,.0,edge)*.35));grow*=1.0-pv;vec3 c=mix(so*mix(.86,1.10,big),grass,grow);vec4 q=mix(sq,gq,grow);
vec2 jt=abs(fract(wp.xz/4.0)-.5);vec3 pc=texture(pave,wp.xz/2.6).rgb*vec3(.74,.73,.70)*mix(.88,1.06,big)*mix(1.0,.90,smoothstep(.45,.65,mid));pc*=1.0-.40*smoothstep(.490,.497,max(jt.x,jt.y));c=mix(c,pc,pv);q.xy*=1.0-.85*pv;
float pud=smoothstep(.62,.40,mid*.7+b*.2+sq.w*.35)*wet*(1.0-grow);float sw=smoothstep(0.0,.5,snow*1.2-b*.35-q.w*.25)*step(.01,snow);c*=1.0-.38*wet*(1.0-grow*.5);c=mix(c,c*.45+vec3(.012,.010,.008),pud);
c=mix(c,vec3(.80,.84,.90),sw*.94);vec2 z=abs(fract(wp.xz)-.5);float l=smoothstep(.470,.492,max(z.x,z.y));c=mix(c,vec3(.95,.92,.80),l*.42*grid);ALBEDO=c;ROUGHNESS=mix(mix(.95,.55,wet),.05,pud*(1.0-sw));SPECULAR=mix(.3,.5,pud);float k=(1.0-pud)*(1.0-.7*sw);NORMAL=normalize((VIEW_MATRIX*vec4(normalize(vec3(q.x*k,1.0,q.y*k)),0.0)).xyz);}")
	m.set_shader_parameter("pave", Look.tex("concrete_a")); M._mats["yard"] = m
	return m
static func _lane() -> ShaderMaterial:
	var m := _seasonal(LAND.substr(0, LAND.find("void finish")).replace("sampler2D t:source_color", "sampler2D t") + "uniform vec2 at;
void fragment(){vec3 c;vec4 q;lay(st,sn,wp.xz,2.1,smoothstep(.3,.7,n(wp.xz*.4)),c,q);float z=(wp.z-at.x)/at.y;float a=n(vec2(wp.x*.35,wp.z*1.4)),b=n(wp.xz*1.7);c*=mix(.78,1.12,a);c*=1.0-.18*smoothstep(.30,.0,abs(abs(z)-.42))*b;
vec3 d;vec4 dq;lay(gt,gn,wp.xz,2.6,.4,d,dq);float dirt=smoothstep(.55,.95,abs(z)+(b-.5)*.55+(dq.w-.5)*.3);d=mix(vec3(dot(d,vec3(.3,.6,.1))),d,.62)*.72;c=mix(c,d,dirt*.9);q=mix(q,dq,dirt);float line=step(abs(z),.022)*step(fract(wp.x/2.6),.45)*smoothstep(.30,.55,q.w+b*.35);c=mix(c,vec3(.52,.51,.47),line*.55);
float sw=smoothstep(0.0,.5,snow*1.15-a*.4-q.w*.2)*step(.01,snow)*mix(1.0,.35,smoothstep(.16,.0,abs(abs(z)-.42)));c*=1.0-.35*wet;c=mix(c,vec3(.76,.80,.86),sw*.9);ALBEDO=c;ROUGHNESS=mix(.93,.28,wet*(1.0-sw)*smoothstep(.7,.3,b*.5+q.w*.5));NORMAL=normalize((VIEW_MATRIX*vec4(normalize(vec3(q.x*.7,1.0,q.y*.7)),0.0)).xyz);}")
	_give(m, {"st": "road_a", "sn": "road_n", "gt": "soil_a", "gn": "soil_n"}); m.set_shader_parameter("at", Vector2(D.H + D.LANE / 2.0, D.LANE / 2.0 - 0.25)); return m
## The company's sites are much larger than the farm, so shadows and clear air have to reach further there.
static func far_view(on: bool) -> void: reach = 90.0 if on else 0.0; _sun.directional_shadow_max_distance = 190.0 if on else 85.0
## A browser that cannot keep up gives up the finest light first: soft corners, then smooth edges, then sharp shadows.
static func spare(k: int) -> void:
	if k >= 1: _env.ssao_enabled = false; _env.glow_enabled = false
	if k >= 3: RenderingServer.directional_shadow_atlas_set_size(2048, true); RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
static func grid(on: bool) -> void:
	M._mats["yard"].set_shader_parameter("grid", 1.0 if on else 0.0); for k in _own: var g = _own[k].get_node_or_null("Grid"); if g: g.visible = on

## Land that comes and goes: the wild plants on it, the fence on that side, the gap in the hedge, and what you put in their place.
const LandLook = preload("res://scripts/landlook.gd")
static var _root: Node3D
static var _wild := {}             # what grows on a piece of land as long as it is not yours
static var _own := {}              # and what stands there once it is
static var _west: Array = []       # the fences between the yard and the west meadow
static var _gaps: Array = []       # the part of the hedge where the track to the south field goes
static var owned := {}
static var rows: Array = []        # where the plants stand on your part of the terraces
static func land(farm) -> void:
	owned = farm.s.land; for k in _own: _own[k].queue_free()
	_own.clear()
	for k in D.GROUND_ORDER: if _wild.has(k): _wild[k].visible = not owned.has(k)
	for k in D.GROUND_ORDER: var n: Node3D = Web.pack(LandLook.ground(farm, k)); _root.add_child(n); _own[k] = n
	_hide_ways()
static func _hide_ways() -> void:
	for l in [[_west, "meadow"], [_gaps, "south"]]:
		for n in l[0]: if is_instance_valid(n): n.visible = not owned.has(l[1])
static func _steel_fence(n: Node3D) -> void:
	var w := Node3D.new(); BarnLook.fence(n, net_mat(), [[Vector3(-0.35, 0, -0.35), Vector3(D.W + 0.35, 0, -0.35)], [Vector3(-0.35, 0, 14.15), Vector3(-0.35, 0, D.H)], [Vector3(D.W + 0.35, 0, -0.35), Vector3(D.W + 0.35, 0, D.H)]])
	BarnLook.fence(w, net_mat(), [[Vector3(-0.35, 0, -0.35), Vector3(-0.35, 0, 14.15)]]); n.add_child(w); _west.append(w)

## A modern farm has a concrete yard and a steel fence. A village farm has earth and wooden rails.
static var _yards: Array = []
static func modern(on: bool) -> void: M.modern = on; _yards[0].visible = not on; _yards[1].visible = on; M._mats["yard"].set_shader_parameter("paved", 1.0 if on else 0.0)
static func _fence(root: Node3D) -> void:
	var c := Look.wood(Color("a8957f")); var pts := []; var r := RandomNumberGenerator.new(); r.seed = 8
	for x in range(0, D.W + 1, 2): pts.append(Vector3(x, 0, -0.35))
	for z in range(0, D.H + 1, 2): pts.append(Vector3(-0.35, 0, z)); pts.append(Vector3(D.W + 0.35, 0, z))
	var west := Node3D.new(); root.add_child(west); _west.append(west)
	for p in pts: M.part(west if p.x < 0.0 and p.z > 0.0 and p.z < 14.0 else root, M.tube(0.062, 0.055, 0.95, 9), p + Vector3(0, 0.44, 0), c, Vector3(r.randf_range(-0.04, 0.04), r.randf() * 3.0, r.randf_range(-0.04, 0.04)))
	for y in [0.32, 0.55, 0.78]:
		for x in D.W / 2: M.part(root, M.box(2.06, 0.085, 0.028), Vector3(x * 2 + 1, y + r.randf_range(-0.015, 0.015), -0.29), c, Vector3(0, 0, r.randf_range(-0.012, 0.012)))
		for x in [-0.29, D.W + 0.29]: for z in D.H / 2: M.part(west if x < 0.0 and z < 7 else root, M.box(0.028, 0.085, 2.06), Vector3(x, y + r.randf_range(-0.015, 0.015), z * 2 + 1), c, Vector3(r.randf_range(-0.012, 0.012), 0, 0))

## Things bought once for the whole farm: the lorry wash, the wire fence and the hedge.
static func guard(kind: String) -> Node3D:
	var root := Node3D.new(); var steel := Look.steel(Color("cfd4d3"))
	match kind:
		"wheel":
			var x := D.WASH_X; var a := D.TRUCK_STOP.y - 1.05; var b := D.TRUCK_STOP.y + 1.05; var blue := Look.paint(Color("33617a"))
			M.part(root, M.box(2.6, 0.04, 2.3), Vector3(x, 0.03, D.TRUCK_STOP.y), Look.concrete(Color("a9a79f"), 0.9)); for i in 9: M.part(root, M.box(0.03, 0.012, 2.0), Vector3(x - 1.0 + i * 0.25, 0.056, D.TRUCK_STOP.y), Look.steel(Color("6e7473")))
			for dx in [-0.7, 0.7]:
				for z in [a, b]: M.part(root, M.box(0.11, 2.15, 0.11), Vector3(x + dx, 1.07, z), blue)
				M.part(root, M.box(0.11, 0.11, b - a + 0.11), Vector3(x + dx, 2.18, D.TRUCK_STOP.y), blue); M.pipe(root, Vector3(x + dx, 2.06, a), Vector3(x + dx, 2.06, b), 0.022, steel)
				for z in [a + 0.10, b - 0.10]: M.pipe(root, Vector3(x + dx, 0.25, z), Vector3(x + dx, 2.06, z), 0.020, steel); for y in [0.45, 0.85, 1.25, 1.65]: M.part(root, M.ball(0.035), Vector3(x + dx, y, z + (0.04 if z < D.TRUCK_STOP.y else -0.04)), mat_nozzle())
			for z in [a, b]: M.part(root, M.box(1.51, 0.11, 0.11), Vector3(x, 2.18, z), blue)
			M.part(root, M.tube(0.34, 0.34, 0.95, 26), Vector3(x + 1.35, 0.50, b + 0.55), Look.paint(Color("d8dcd8"))); M.part(root, M.tube(0.35, 0.35, 0.05, 26), Vector3(x + 1.35, 0.80, b + 0.55), blue); M.pipe(root, Vector3(x + 1.0, 0.30, b + 0.5), Vector3(x + 0.7, 0.30, b), 0.022, steel)
			var p := GPUParticles3D.new(); p.name = "Spray"; p.amount = 900; p.lifetime = 0.75; p.emitting = false; p.position = Vector3(x, 1.9, D.TRUCK_STOP.y); var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(0.75, 0.15, 0.95); pm.direction = Vector3(0, -1, 0); pm.spread = 28.0; pm.initial_velocity_min = 1.4; pm.initial_velocity_max = 2.8; pm.gravity = Vector3(0, -5, 0); pm.scale_min = 0.6; pm.scale_max = 1.5; p.process_material = pm
			var q := QuadMesh.new(); q.size = Vector2(0.010, 0.085); var dm := StandardMaterial3D.new(); dm.albedo_color = Color(0.90, 0.95, 0.98, 0.34); dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; q.material = dm; p.draw_pass_1 = q; root.add_child(p)
		"fence":
			# Posts and netting just outside the wooden rails, and along the lane where it opens to the fields
			var net := net_mat(); var run := func(from: Vector3, to: Vector3, into: Node3D) -> void:
				var d := to - from; var n := maxi(1, roundi(d.length() / 2.0)); var turn := atan2(-d.z, d.x)
				for i in n + 1: M.part(into, M.tube(0.026, 0.026, 1.35, 8), from + d * i / n + Vector3(0, 0.66, 0), steel)
				var m := M.part(into, M.box(d.length(), 1.12, 0.004), (from + to) / 2.0 + Vector3(0, 0.70, 0), net, Vector3(0, turn, 0)); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.set_instance_shader_parameter("long", d.length())
				for y in [0.14, 1.26]: M.pipe(into, from + Vector3(0, y, 0), to + Vector3(0, y, 0), 0.007, steel)
			run.call(Vector3(-0.62, 0, -0.62), Vector3(D.W + 0.62, 0, -0.62), root); run.call(Vector3(D.W + 0.62, 0, -0.62), Vector3(D.W + 0.62, 0, D.H + 0.2), root); var west := Node3D.new(); root.add_child(west); _west.append(west); run.call(Vector3(-0.62, 0, -0.62), Vector3(-0.62, 0, 13.6), west); run.call(Vector3(-0.6, 0, D.PATCH.position.y - 0.35), Vector3(D.W + 0.6, 0, D.PATCH.position.y - 0.35), root)
		"hedge":
			var r := RandomNumberGenerator.new(); r.seed = 12; var list := []; var gap := []; var z := D.PATCH.end.y + 0.95
			for i in 5200:
				var x := r.randf_range(-3.0, D.W + 3.0); var a := r.randf() * PI; var u := pow(r.randf(), 0.35); var off := Vector3(0, sin(a) * 0.62 * u, cos(a) * 0.46 * u); var at := Vector3(x, 0.66 + off.y * (1.0 + 0.10 * sin(x * 1.7)), z + off.z + sin(x * 0.6) * 0.06); if r.randf() < 0.45: at.y = r.randf_range(0.08, 0.75)
				var out := Vector3(r.randf_range(-0.3, 0.3), sin(a), cos(a)); (gap if x > 18.6 and x < 22.4 else list).append([Transform3D(Basis.from_euler(Vector3(r.randf_range(-1.4, 0.2), r.randf() * TAU, r.randf() * TAU)).scaled(Vector3.ONE * r.randf_range(0.19, 0.33)), at), Color(out.x, out.y, out.z, r.randf())])
			var leaf := _foliage("leaf", Color("41622f")); var way := Node3D.new(); root.add_child(way); _gaps.append(way); _sprays(root, list, leaf); _sprays(way, gap, leaf); for i in 30: if absf(-2.4 + i * 1.2 - 20.5) > 1.9: M.part(root, M.tube(0.02, 0.035, 0.7, 7), Vector3(-2.4 + i * 1.2, 0.32, z), Look.surf("bark", Color.WHITE, {"per": 1.1, "bump": 1.2}))
	_hide_ways(); return root
static func mat_nozzle() -> Material: return M.mat(Color("b0862f"), 0.35)
static func net_mat() -> ShaderMaterial:
	return _shader("shader_type spatial;render_mode cull_disabled;instance uniform float long=1.0;varying vec3 P;void vertex(){P=VERTEX;}void fragment(){vec2 g=vec2(P.x+P.y,P.x-P.y)/.13;vec2 f=abs(fract(g)-.5);vec2 w=fwidth(g);float l=max(smoothstep(.5-.055-w.x,.5-.03,f.x),smoothstep(.5-.055-w.y,.5-.03,f.y));float far=clamp(max(w.x,w.y)*1.6,0.0,1.0);ALBEDO=vec3(.50,.53,.53);METALLIC=.4;ROUGHNESS=.5;ALPHA=mix(l*.95,.20,far);}")

## A tiled roof with gently upturned eaves, as one piece.
static func roof(root: Node3D, at: Vector3, w: float, d: float, rise: float, c: Color) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rows := 11; var cols := int(w / 0.26) * 6
	var y_at := func(t: float) -> float: return rise * pow(1.0 - t, 1.45) + 0.14 * pow(t, 6)
	for side in [-1.0, 1.0]:
		for i in rows:
			var t0 := float(i) / rows; var t1 := float(i + 1) / rows; var z0: float = side * d / 2.0 * t0; var z1: float = side * d / 2.0 * t1; var y0: float = y_at.call(t0); var y1: float = y_at.call(t1) + 0.028
			for j in cols:
				var q := []
				for e in [[j, 0], [j + 1, 0], [j + 1, 1], [j, 1]]: var x: float = -w / 2.0 + w * e[0] / cols; var rib := pow(absf(sin(PI * e[0] / 6.0)), 0.7) * 0.055; q.append(Vector3(x, (y0 if e[1] == 0 else y1) + rib, z0 if e[1] == 0 else z1))
				for k in ([0, 2, 1, 0, 3, 2] if side < 0 else [0, 1, 2, 0, 2, 3]): st.add_vertex(q[k])
			var lip: float = y_at.call(t1) - 0.02
			for k in ([[-1, y1 + 0.04, z1], [1, y1 + 0.04, z1], [1, lip, z1], [-1, y1 + 0.04, z1], [1, lip, z1], [-1, lip, z1]] if side > 0 else [[-1, y1 + 0.04, z1], [1, lip, z1], [1, y1 + 0.04, z1], [-1, y1 + 0.04, z1], [-1, lip, z1], [1, lip, z1]]): st.add_vertex(Vector3(k[0] * w / 2.0, k[1], k[2]))
	st.generate_normals(); var m := Look.surf("concrete", c, {"per": 1.6, "keep": 0.0, "bump": 0.8}); M.part(root, st.commit(), at, m)
	M.part(root, M.box(w + 0.25, 0.20, 0.20), at + Vector3(0, rise + 0.08, 0), Look.surf("concrete", c.darkened(0.2), {"per": 1.6, "keep": 0.0})); for x in [-w / 2 - 0.1, w / 2 + 0.1]: M.part(root, M.box(0.16, 0.26, 0.24), at + Vector3(x, rise + 0.16, 0), Look.surf("concrete", c.darkened(0.2), {"per": 1.6, "keep": 0.0}), Vector3(0, 0, signf(x) * 0.35))
static func _gable(root: Node3D, at: Vector3, w: float, d: float, rise: float, m: Material) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [-w / 2, w / 2]:
		for i in 12: var z0 := (i / 12.0 - 0.5) * d; var z1 := ((i + 1) / 12.0 - 0.5) * d; var y0 := rise * pow(1.0 - absf(z0) * 2.0 / d, 1.3); var y1 := rise * pow(1.0 - absf(z1) * 2.0 / d, 1.3); for v in ([Vector3(x, 0, z0), Vector3(x, y0, z0), Vector3(x, y1, z1), Vector3(x, 0, z0), Vector3(x, y1, z1), Vector3(x, 0, z1)] if x < 0 else [Vector3(x, 0, z0), Vector3(x, y1, z1), Vector3(x, y0, z0), Vector3(x, 0, z0), Vector3(x, 0, z1), Vector3(x, y1, z1)]): st.add_vertex(v)
	st.generate_normals(); M.part(root, st.commit(), at, m)
static func _cottage(o: Node3D, w: float, d: float, h: float, rise: float, tint: Color, main: bool) -> void:
	var wall := Look.surf("concrete", tint * 1.25, {"per": 3.6, "keep": 0.0, "bump": 0.4, "grime": 0.35}); var stone := Look.surf("brick", Color("c8c4bc"), {"per": 1.3, "keep": 0.0, "grime": 0.5}); var timber := Look.wood(Color("7d5c46")); var glass := StandardMaterial3D.new(); glass.albedo_color = Color("1b2226"); glass.roughness = 0.08; glass.metallic = 0.4; var f := d / 2.0
	M.part(o, M.box(w, h, d), Vector3(0, h / 2, 0), wall); M.part(o, M.box(w + 0.06, 0.55, d + 0.06), Vector3(0, 0.27, 0), stone); _gable(o, Vector3(0, h, 0), w, d + 0.02, rise, wall); roof(o, Vector3(0, h + 0.02, 0), w + 0.7, d + 1.4, rise, Color("6f7274"))
	for x in [-w / 2 + 0.05, w / 2 - 0.05]: M.part(o, M.box(0.16, h, 0.16), Vector3(x, h / 2, f), timber)
	M.part(o, M.box(1.16, 1.86, 0.10), Vector3(0, 0.95, f + 0.02), timber); for x in [-0.26, 0.26]: M.part(o, M.box(0.49, 1.70, 0.05), Vector3(x, 0.92, f + 0.06), Look.wood(Color("9a5a48") if main else Color("8f7560"))); M.part(o, M.ball(0.028), Vector3(x * 0.25, 0.92, f + 0.10), Look.steel(Color("c9b27a")))
	M.part(o, M.box(1.9, 0.12, 0.7), Vector3(0, 0.05, f + 0.35), Look.concrete())
	for x in ([-w * 0.32, w * 0.32]): M.part(o, M.box(1.24, 1.02, 0.08), Vector3(x, 1.42, f + 0.01), timber); M.part(o, M.box(1.08, 0.86, 0.06), Vector3(x, 1.42, f + 0.03), glass); for k in 4: M.part(o, M.box(0.03, 0.86, 0.03), Vector3(x - 0.36 + k * 0.24, 1.42, f + 0.07), timber); 
	for x in ([-w * 0.32, w * 0.32]): for y in [1.20, 1.42, 1.64]: M.part(o, M.box(1.08, 0.025, 0.03), Vector3(x, y, f + 0.07), timber)
static func _house(root: Node3D) -> void:
	var o := Node3D.new(); o.position = Vector3(-6.2, 0, 16.6); root.add_child(o); _cottage(o, 7.0, 4.0, 2.5, 1.5, Color("dcd5c6"), true)
	for x in [-0.95, 0.95]: M.part(o, M.ball(0.17), Vector3(x, 1.98, 2.3), M.mat(Color("7d1a12"), 0.6, 0.25), Vector3.ZERO, Vector3(1, 0.85, 1)); M.part(o, M.tube(0.012, 0.004, 0.2, 6), Vector3(x, 1.74, 2.3), M.mat(Color("b98a2c")))
	# Water butt, wood pile and stools by the door
	M.part(o, M.tube(0.34, 0.30, 0.75, 22), Vector3(3.0, 0.37, 2.45), Look.wood(Color("9c8066"))); for y in [0.15, 0.60]: M.part(o, M.tube(0.345, 0.345, 0.04, 22), Vector3(3.0, y, 2.45), Look.steel(Color("8b8782"))); M.part(o, M.tube(0.30, 0.30, 0.01, 22), Vector3(3.0, 0.72, 2.45), M._wet())
	for i in 14: M.part(o, M.tube(0.075, 0.075, 0.62, 9), Vector3(-3.0 + (i % 5) * 0.16 + (0.08 if (i / 5) % 2 else 0.0), 0.08 + (i / 5) * 0.135, 2.45), Look.surf("bark", Color.WHITE, {"per": 0.8}), Vector3(PI / 2, 0, 0))
	# Medicine cupboard on the way to the yard
	var red := Look.paint(Color("9c2f28")); M.part(root, M.box(0.7, 1.1, 0.4), Vector3(D.CHEST.x, 0.60, D.CHEST.y - 0.75), Look.paint(Color("dcdcd5"), 0.7)); M.part(root, M.box(0.78, 0.05, 0.48), Vector3(D.CHEST.x, 1.17, D.CHEST.y - 0.75), Look.steel()); M.part(root, M.box(0.008, 0.98, 0.41), Vector3(D.CHEST.x, 0.60, D.CHEST.y - 0.747), M.mat(Color("4a4a48"))); M.part(root, M.box(0.30, 0.09, 0.42), Vector3(D.CHEST.x, 0.80, D.CHEST.y - 0.742), red); M.part(root, M.box(0.09, 0.30, 0.42), Vector3(D.CHEST.x, 0.80, D.CHEST.y - 0.742), red)
	# Loading ramp
	var rp := Vector3(D.TRUCK_STOP.x + 1.9, 0.14, D.TRUCK_STOP.y - 1.05); M.part(root, M.box(1.3, 0.07, 1.6), rp, Look.wood(), Vector3(0.16, 0, 0)); for i in 6: M.part(root, M.box(1.24, 0.03, 0.05), rp + Vector3(0, 0.05 - (i - 2.5) * 0.04, (i - 2.5) * 0.25), Look.wood(Color("9c8468")), Vector3(0.16, 0, 0)); 
	for x in [-0.62, 0.62]: M.pipe(root, rp + Vector3(x, 0.55, 0.75), rp + Vector3(x, 0.80, -0.75), 0.018, Look.steel()); for z in [-0.72, 0.0, 0.72]: M.pipe(root, rp + Vector3(x, -0.12, z), rp + Vector3(x, 0.67 - z * 0.165, z), 0.018, Look.steel())
	# Neighbours down the lane
	for q in [[Vector3(-28, 0, 7), 0.4], [Vector3(-27, 0, 20), -0.2], [Vector3(80, 0, 6), -0.5], [Vector3(85, 0, 15), 0.2], [Vector3(-9, 0, 34), 2.9], [Vector3(38, 0, 36), 3.3]]:
		var h := Node3D.new(); h.position = q[0]; h.rotation.y = q[1]; root.add_child(h); _cottage(h, 5.0, 3.4, 2.2, 1.2, [Color("d6cdbb"), Color("cfc9be"), Color("d9cfb6")][int(absf(q[0].x)) % 3], false)

static func _terraces(root: Node3D) -> void:
	var water := _seasonal("void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){vec2 p=wp.xz;float t=TIME*.35;vec2 w=vec2(n(p*4.0+t)-n(p*4.0+vec2(.3,0)+t),n(p*4.0-t)-n(p*4.0+vec2(0,.3)-t))*.10;float a=n(p*.6);vec3 c=mix(vec3(.075,.095,.095),vec3(.13,.155,.155),a*.7+n(p*.17)*.3);float dry=smoothstep(.85,1.0,cover);c=mix(c,rice*.62,dry*.92);float ice=smoothstep(.2,.8,snow);c=mix(c,vec3(.62,.68,.74),ice*.8);ALBEDO=c;ROUGHNESS=mix(.06,.85,max(dry,ice*.8));SPECULAR=.55;NORMAL=normalize((VIEW_MATRIX*vec4(normalize(vec3(w.x,1.0,w.y)),0.0)).xyz);}")
	var bank := _textured("void fragment(){" + FIELD + "vec3 nn=normalize(transpose(mat3(VIEW_MATRIX))*NORMAL);float side=smoothstep(.85,.45,nn.y);vec2 u=vec2(wp.x,wp.y*1.4)/2.0;vec3 sd=texture(st,u).rgb;sd=mix(vec3(dot(sd,vec3(.3,.6,.1))),sd,.6)*.62;float k=side*smoothstep(.25,.6,mid+sq.w*.4);vec3 c=mix(grass,sd,k*.75);float sw=smoothstep(0.0,.45,snow*1.2-b*.3)*step(.01,snow)*smoothstep(.2,.7,nn.y);ALBEDO=mix(c*(1.0-.25*wet),vec3(.80,.84,.90),sw*.95);ROUGHNESS=.95;SPECULAR=.25;NORMAL=normalize((VIEW_MATRIX*vec4(normalize(nn+vec3(gq.x,0.0,gq.y)*.8),0.0)).xyz);}")
	Web.shade(bank.shader, bank.shader.get_meta("raw").replace("shader_type spatial;", "shader_type spatial;render_mode cull_disabled;"))
	var r := RandomNumberGenerator.new(); r.seed = 21; var spots := [[], [], [], [], [], []]; rows = []
	for i in 6:
		var curve := []
		for k in 95: var x := -34.0 + k * 1.4; curve.append(Vector2(x, -5.5 - i * 3.6 - sin(x * 0.09 + i * 0.7) * 1.8 - sin(x * 0.31 + i * 2.0) * 0.28))
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var wt := SurfaceTool.new(); wt.begin(Mesh.PRIMITIVE_TRIANGLES); var y := 0.25 + i * 0.62; var shape := [[0.75, -0.95], [0.35, -0.55], [0.10, -0.05], [0.0, 0.13], [-0.22, 0.16], [-0.42, 0.08], [-0.52, -0.12]]
		for k in curve.size():
			var a: Vector2 = curve[k]; for q in shape: var j := sin(a.x * 2.3 + q[0] * 9.0) * 0.035; st.add_vertex(Vector3(a.x, y + q[1] + j, a.y + q[0] + j))
			if k > 0: var b := (k - 1) * shape.size(); var c := k * shape.size(); for e in shape.size() - 1: for z in [b + e, b + e + 1, c + e, c + e, b + e + 1, c + e + 1]: st.add_index(z)
		for k in curve.size() - 1:
			var a: Vector2 = curve[k]; var b: Vector2 = curve[k + 1]
			for q in [Vector3(a.x, y, a.y - 0.3), Vector3(a.x, y, a.y - 6.5), Vector3(b.x, y, b.y - 0.3), Vector3(b.x, y, b.y - 0.3), Vector3(a.x, y, a.y - 6.5), Vector3(b.x, y, b.y - 6.5)]: wt.add_vertex(q)
			for row in 12: for h in 4: var u := (h + r.randf_range(0.25, 0.75)) / 4.0; var z := lerpf(a.y, b.y, u) - 0.70 - row * 0.26; spots[i].append(Vector3(lerpf(a.x, b.x, u), y - 0.02, z + r.randf_range(-0.05, 0.05)))
		st.generate_normals(); wt.generate_normals(); M.part(root, st.commit(), Vector3.ZERO, bank); M.part(root, wt.commit(), Vector3.ZERO, water)
	# Rice, planted in rows, growing through the year
	var gm := _blades("float up=smoothstep(.0,.35,cover)*mix(.45,1.15,cover);VERTEX*=vec3(mix(.6,1.7,cover),up,mix(.6,1.7,cover));", "rice"); var clump := _tuft(7, 0.40, 0.17, 4)
	var fall := Node3D.new(); root.add_child(fall); _wild.terrace = fall; var parts := []
	for row in spots: parts.append([row.filter(func(p): return p.x <= 0.0 or p.x >= D.W), root]); parts.append([row.filter(func(p): return p.x > 0.0 and p.x < D.W), fall])
	for part in parts:
		var row: Array = part[0]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = clump; mm.instance_count = row.size()
		for i in row.size(): mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.8, 1.2)), row[i]))
		if part[1] == fall: rows.append_array(row)
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = gm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; part[1].add_child(mi)
## A clump of curved blades.
static func _tuft(blades: int, tall: float, spread: float, seed_value: int) -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := RandomNumberGenerator.new(); r.seed = seed_value
	for i in blades:
		var a := i * 2.4 + r.randf(); var d := Vector3(cos(a), 0, sin(a)); var o := d * r.randf() * 0.05; var side := Vector3(-d.z, 0, d.x) * 0.011; var h := tall * r.randf_range(0.6, 1.0); var out := spread * r.randf_range(0.4, 1.2); var last := []
		for k in 4:
			var t := k / 3.0; var c := o + d * out * t * t + Vector3(0, h * (t - 0.22 * t * t), 0); var w := side * (1.0 - t * t * 0.96); var now_at := [c - w, c + w]
			if k > 0: for v in [[last[0], t - 0.333], [last[1], t - 0.333], [now_at[0], t], [last[1], t - 0.333], [now_at[1], t], [now_at[0], t]]: st.set_uv(Vector2(r.randf(), v[1])); st.set_normal((Vector3.UP * 1.6 + d * 0.5).normalized()); st.add_vertex(v[0])
			last = now_at
	return st.commit()
static func _blades(bend: String, kind: String) -> ShaderMaterial:
	var m := _shader(SEASONAL.replace("shader_type spatial;", "shader_type spatial;render_mode cull_disabled;") + NOISE + "varying float t;varying float k;
void vertex(){t=UV.y;" + bend + "wp=(MODEL_MATRIX*vec4(0,0,0,1)).xyz;k=n(wp.xz*.8)*.6+h(floor(wp.xz*20.0))*.4;VERTEX.xz+=vec2(sin(TIME*1.5+wp.x*.8+wp.z*.5),cos(TIME*1.1+wp.z*.7))*.022*t*t*(1.0+wet);}
void fragment(){vec3 c=" + ("mix(rice*.55,rice*1.25,t)*mix(.8,1.15,k)" if kind == "rice" else "mix(mix(ga,gb,.3)*.75,mix(gb*.95,vec3(.17,.15,.08),k*.40),t)") + ";float sw=smoothstep(.1,.9,snow)*smoothstep(.2,.7,t);ALBEDO=mix(c,vec3(.72,.76,.82),sw*.8);ROUGHNESS=.9;SPECULAR=.2;BACKLIGHT=c*.6;NORMAL=normalize((VIEW_MATRIX*vec4(normalize(vec3((k-.5)*.5,1.0,(k-.5)*.4)),0.0)).xyz);}"); _land.append(m); return m
## Leaves: many small see-through sprays, lit as one round crown.
static func _foliage(kind: String, tint: Color) -> ShaderMaterial:
	var m := _shader("shader_type spatial;render_mode cull_disabled;uniform sampler2D ta:source_color,filter_linear_mipmap;uniform vec4 tint:source_color;uniform float thin=0.0;global uniform float snow;varying vec3 dir;varying float k;
void vertex(){dir=INSTANCE_CUSTOM.xyz;k=INSTANCE_CUSTOM.w;VERTEX+=vec3(sin(TIME*1.2+k*20.0),0.0,cos(TIME*.9+k*30.0))*.018*UV.x;}
void fragment(){vec4 c=texture(ta,UV);float l=dot(c.rgb,vec3(.3,.6,.1))/max(.02,dot(textureLod(ta,vec2(.5),3.0).rgb,vec3(.3,.6,.1)));vec3 col=tint.rgb*mix(.55,1.30,k)*clamp(l,.45,1.6);col=mix(col,vec3(.76,.80,.86),smoothstep(.15,.9,snow)*smoothstep(-.1,.6,dir.y)*.8);ALBEDO=col*mix(.55,1.0,smoothstep(-.8,.5,dir.y));ALPHA=c.a*step(thin,k);ALPHA_SCISSOR_THRESHOLD=.42;ROUGHNESS=.72;SPECULAR=.25;BACKLIGHT=col*.55;NORMAL=normalize((VIEW_MATRIX*vec4(normalize(dir+vec3(0,.25,0)),0.0)).xyz);}")
	m.set_shader_parameter("ta", Look.tex(kind + "_a")); m.set_shader_parameter("tint", tint); return m
static func _sprays(root: Node3D, list: Array, m: Material) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; var q := QuadMesh.new(); q.size = Vector2.ONE; mm.mesh = q; mm.instance_count = list.size()
	for i in list.size(): mm.set_instance_transform(i, list[i][0]); mm.set_instance_custom_data(i, list[i][1])
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = m; root.add_child(n)
static var _meadow: Node3D
static func plot(grass: bool) -> void: if _meadow: _meadow.visible = grass
static func _plants(root: Node3D) -> void:
	var r := RandomNumberGenerator.new(); r.seed = 5
	var clear := func(p: Vector3) -> bool: return p.x > -0.9 and p.x < D.W + 0.9 and p.z > -0.7 or (p.z > D.H - 0.5 and p.z < D.H + D.LANE + 0.3) or D.PATCH.grow(0.7).has_point(Vector2(p.x, p.z)) or (p.x > -10.3 and p.x < -2.2 and p.z > 13.9 and p.z < 19.6) or (p.z < -4.6 and p.z > -30.0 and p.x > -35.0 and p.x < 96.0) or D.PLOT.grow(0.35).has_point(Vector2(p.x, p.z)) or Rect2(D.GROUND.meadow.rect).grow(0.4).has_point(Vector2(p.x, p.z)) or Rect2(D.GROUND.south.rect).grow(0.4).has_point(Vector2(p.x, p.z))
	var gm := _blades("", "grass"); _scatter(root, _tuft(13, 0.17, 0.11, 1), gm, 17000, r, clear, Rect2(-30, -4.6, 92, 48), 0.55, 1.35); _scatter(root, _tuft(9, 0.36, 0.17, 2), gm, 1500, r, clear, Rect2(-30, -4.6, 92, 48), 0.7, 1.25)
	# More grass to the east, and the meadow that is for sale. That one goes when the factory comes.
	_scatter(root, _tuft(13, 0.17, 0.11, 1), gm, 4600, r, clear, Rect2(62, -4.6, 28, 48), 0.55, 1.35); _scatter(root, _tuft(9, 0.36, 0.17, 2), gm, 400, r, clear, Rect2(62, -4.6, 28, 48), 0.7, 1.25)
	_meadow = Node3D.new(); root.add_child(_meadow); var none := func(_p: Vector3) -> bool: return false
	_scatter(_meadow, _tuft(13, 0.17, 0.11, 1), gm, 2700, r, none, D.PLOT, 0.55, 1.35); _scatter(_meadow, _tuft(9, 0.36, 0.17, 2), gm, 380, r, none, D.PLOT, 0.7, 1.3)
	for k in ["meadow", "south"]:
		var w := Node3D.new(); root.add_child(w); _wild[k] = w; var a := Rect2(D.GROUND[k].rect); _scatter(w, _tuft(13, 0.17, 0.11, 1), gm, int(a.get_area() * 7.0), r, none, a.grow(0.4), 0.55, 1.35); _scatter(w, _tuft(9, 0.36, 0.17, 2), gm, int(a.get_area() * 0.7), r, none, a.grow(0.4), 0.7, 1.25)
	var on := func(p: Vector3) -> String:
		for k in ["meadow", "south"]: if Rect2(D.GROUND[k].rect).grow(1.2).has_point(Vector2(p.x, p.z)): return k
		return ""
	var leafy := {"": [], "meadow": [], "south": []}; var stem := Look.surf("hide", Color("7d9150") * 1.15, {"per": 0.7, "bump": 0.3, "rough": 0.7}); var stem2 := Look.surf("hide", Color("9a9560") * 1.15, {"per": 0.7, "bump": 0.3, "rough": 0.7})
	for g in [Vector3(-3.4, 0, 3.5), Vector3(-5.5, 0, 9), Vector3(32.4, 0, 3), Vector3(76.0, 0, 3.5), Vector3(77.0, 0, 11), Vector3(-14, 0, 13), Vector3(4, 0, 27), Vector3(20, 0, 27.5), Vector3(37, 0, 26), Vector3(-9, 0, 26.5)]:
		var ground: String = on.call(g); var home: Node3D = _wild.get(ground, root)
		for i in 15:
			var at: Vector3 = g + Vector3(r.randf_range(-1.5, 1.5), 0, r.randf_range(-1.5, 1.5)); var h := r.randf_range(3.2, 5.6); var way := Vector3(at.x - g.x, 0, at.z - g.z) * 0.16 + Vector3(r.randf_range(-0.2, 0.2), 0, r.randf_range(-0.2, 0.2)); var last := at
			for k in 5: var t := (k + 1) / 5.0; var p := at + way * t * t * 2.0 + Vector3(0, h * (t - 0.08 * t * t), 0); M.pipe(home, last, p, 0.040 * (1.12 - t * 0.8), stem if i % 3 else stem2); last = p
			for k in 9:
				var t := r.randf_range(0.38, 1.02); var p := at + way * t * t * 2.0 + Vector3(0, h * (t - 0.08 * t * t), 0); var a := r.randf() * TAU; var out := Vector3(cos(a), 0, sin(a)); var size := r.randf_range(0.75, 1.15) * (1.15 - t * 0.4); var b := Basis(Vector3.UP, -a) * Basis(Vector3.BACK, r.randf_range(-0.6, 0.1)) * Basis(Vector3.RIGHT, r.randf_range(-1.2, 1.2)); leafy[ground].append([Transform3D(b.scaled(Vector3.ONE * size), p + out * size * 0.35), Color(out.x * 0.7, 0.35 + t * 0.4, out.z * 0.7, r.randf())])
	var bam := _foliage("bamboo", Color("63803c")); for k in leafy: _sprays(_wild.get(k, root), leafy[k], bam)
	# Peach trees: blossom in spring, copper in autumn, thin in winter
	var crowns := {"": [[], []], "meadow": [[], []], "south": [[], []]}; for i in 2: _leaf.append(_foliage("leaf", Color("5f8a3a")))
	var bark := Look.surf("bark", Color.WHITE, {"per": 1.1, "bump": 1.2})
	for t in [Vector3(-9, 0, 4), Vector3(-13, 0, 7), Vector3(76.5, 0, 17), Vector3(52, 0, 28), Vector3(-17, 0, 26), Vector3(31, 0, 28.5), Vector3(-3, 0, 30), Vector3(13, 0, 39), Vector3(44, 0, 29)]:
		var ground: String = on.call(t); var home: Node3D = _wild.get(ground, root); var s := r.randf_range(1.0, 1.4); var fork: Vector3 = t + Vector3(r.randf_range(-0.1, 0.1), 1.05, r.randf_range(-0.1, 0.1)) * s; M.part(home, M.tube(0.15 * s, 0.21 * s, 1.15 * s, 12), t + Vector3(0, 0.55 * s, 0), bark); M.part(home, M.tube(0.20 * s, 0.34 * s, 0.22 * s, 12), t + Vector3(0, 0.05, 0), bark)
		var mid: Vector3 = t + Vector3(0, 2.35, 0) * s
		for k in 7:
			var a := k * TAU / 7.0 + r.randf() * 0.5; var tip: Vector3 = mid + Vector3(cos(a) * r.randf_range(0.7, 1.15), r.randf_range(-0.35, 0.65), sin(a) * r.randf_range(0.7, 1.15)) * s; var knee: Vector3 = fork.lerp(tip, 0.45) + Vector3(0, 0.12, 0) * s; M.pipe(home, fork, knee, 0.075 * s, bark); M.pipe(home, knee, tip, 0.042 * s, bark)
			for j in 44:
				var q := Vector3(r.randfn(0.0, 0.36), r.randfn(0.05, 0.27), r.randfn(0.0, 0.36)) * s; var p := tip + q; var d := (p - mid) / (1.45 * s); var b := Basis.from_euler(Vector3(r.randf_range(-1.5, 0.1), r.randf() * TAU, r.randf() * TAU)); crowns[ground][1 if r.randf() < 0.4 else 0].append([Transform3D(b.scaled(Vector3.ONE * r.randf_range(0.42, 0.70) * s), p), Color(d.x, d.y, d.z, r.randf())])
	for k in crowns: for i in 2: if crowns[k][i]: _sprays(_wild.get(k, root), crowns[k][i], _leaf[i])
	# Stones along the verges
	var stone := Look.surf("concrete", Color("a39d92"), {"per": 0.9, "bump": 1.2, "grime": 0.8}); for i in 70: var p := Vector3(r.randf_range(-24, 54), 0, r.randf_range(-3.5, 40)); if not clear.call(p): M.part(root, M.ball(0.16), p, stone, Vector3(r.randf(), r.randf() * 3.0, r.randf()), Vector3(r.randf_range(0.5, 1.5), r.randf_range(0.35, 0.8), r.randf_range(0.6, 1.3)))
static func _scatter(root: Node3D, mesh: Mesh, m: Material, n: int, r: RandomNumberGenerator, clear: Callable, area: Rect2, lo: float, hi: float) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = n
	for i in n:
		var p := Vector3.ZERO
		for t in 6:
			p = Vector3(r.randf_range(area.position.x, area.end.x), -0.05, r.randf_range(area.position.y, area.end.y))
			if not clear.call(p): break
		var s := 0.0 if clear.call(p) else r.randf_range(lo, hi)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * maxf(s, 0.001)), p))
	var n3 := MultiMeshInstance3D.new(); n3.multimesh = mm; n3.material_override = m; n3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(n3)
