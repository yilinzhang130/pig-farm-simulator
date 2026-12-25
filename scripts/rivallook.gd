extends RefCounted
## What you see of the rivals: their boards along the road, and their buildings on the map.
const D = preload("res://scripts/data.gd")
const M = preload("res://scripts/models.gd")
const Look = preload("res://scripts/look.gd")
const Barn = preload("res://scripts/barnlook.gd")
const Lang = preload("res://scripts/lang.gd")
static func T(s: String) -> String: return Lang.t(s)
static func _say(n: Node3D, text: String, at: Vector3, size: float, c: Color, wide: float) -> void:
	var l := Label3D.new(); l.text = text; l.font_size = 72; l.font = Barn.font; l.pixel_size = size; l.modulate = c; l.outline_size = 0; l.position = at; l.shaded = false; l.double_sided = false; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.width = wide / size; n.add_child(l)
## A board on two posts with an advertisement. Without a key it is your own.
static func board(k: String, mine := "") -> Node3D:
	var n := Node3D.new(); var c := Color(D.RIVALS[k].hue) if k else Color("33573f"); var steel := Look.galv()
	for x in [-1.25, 1.25]: M.part(n, M.tube(0.06, 0.07, 2.7, 10), Vector3(x, 1.35, 0), steel); M.pipe(n, Vector3(x, 2.4, -0.04), Vector3(x, 0.0, -0.95), 0.035, steel)
	M.part(n, M.box(3.5, 1.72, 0.10), Vector3(0, 2.05, 0.06), Look.clean(c.darkened(0.10))); M.part(n, M.box(3.62, 0.08, 0.16), Vector3(0, 2.94, 0.06), steel); M.part(n, M.box(3.62, 0.08, 0.16), Vector3(0, 1.16, 0.06), steel); M.part(n, M.box(3.5, 0.44, 0.11), Vector3(0, 2.66, 0.062), Look.clean(Color("f2efe6")))
	_say(n, D.RIVALS[k].name if k else mine, Vector3(0, 2.66, 0.125), 0.0036, c.darkened(0.35), 3.4); _say(n, D.RIVALS[k].ad if k else T("The largest pig company in the country"), Vector3(0, 1.92, 0.125), 0.0050, Color("f6f3ea"), 3.2); return n
## Small buildings with a flag in the company's colour, along the edge of a region on the map.
static func huts(n: Node3D, farm, reg: String) -> void:
	var list: Array = farm.rivals_in(reg).slice(0, 4); var white := Look.clean(Color("dfe1df")); var glow := M.mat(Color("f4e6b8"), 0.4, 0.7)
	for i in list.size():
		var k: String = list[i]; var c := Look.clean(Color(D.RIVALS[k].hue)); var fl: int = farm.rival(k).at[reg]; var x: float = -2.55 + i * 1.28; var z := -0.95; var many := clampi(ceili(fl / 6.0), 1, 4); var tall := clampi(fl, 1, 6)
		for j in many: var at := Vector3(x + (j % 2) * 0.46 - 0.23, 0.06, z - (j / 2) * 0.46); var h := (tall if j < many - 1 or fl % 6 == 0 else maxi(1, fl % 6)) * 0.14 + 0.10; M.part(n, M.box(0.38, h, 0.36), at + Vector3(0, h / 2.0, 0), white); M.part(n, M.box(0.41, 0.06, 0.39), at + Vector3(0, h + 0.03, 0), c); for y in maxi(1, tall - 1): if y * 0.14 + 0.16 < h: M.part(n, M.box(0.30, 0.05, 0.01), at + Vector3(0, y * 0.14 + 0.12, 0.184), glow)
		M.pipe(n, Vector3(x + 0.50, 0, z + 0.30), Vector3(x + 0.50, 1.35, z + 0.30), 0.022, Look.galv()); M.part(n, M.box(0.40, 0.24, 0.02), Vector3(x + 0.71, 1.22, z + 0.30), c)
