extends RefCounted
## The language of the game. Every text in the code is written in English as T("...") and looked up here. zh.gd holds the Chinese.
## One English text with two meanings gets a note after a bar, T("Coming in|money"), which players never see.
## Tables full of texts (data.gd and a few others) are swapped for translated copies when the language changes.
const FILE := "user://language.txt"
const NAMES := {"en": "English", "zh": "中文"}
const TABLES := {
	"res://scripts/data.gd": ["GROUND", "CROPS", "RAISE", "PERMITS", "RINGS", "GROUP", "ABROAD", "ORDERS", "BOSS", "SHOWERS", "RIVALS", "SHOPS", "DINNER", "ODD", "WAYS", "CHIEFS", "RULES", "DEPTS", "CROSS", "REGIONS", "UNITS", "HQ", "ADS", "ASK", "HAM_RULES", "GOODS", "PACE", "HALLS", "CUTS", "PITCH", "DOCTORS", "OPS", "CASES", "MALES", "DRUGS", "CURE_WAYS", "STEPS_MODERN", "GOALS_MODERN", "LINES", "BARN", "MOANS_CABBAGE", "MOANS", "FOLK", "PLACES", "GUARD", "MARKS", "PARTS", "STOCK", "RADIO", "STAFF_NAMES", "PIG_NAMES", "TIPS", "STEPS", "GOALS", "CO_GOALS", "FESTIVALS", "WEATHER", "SEASONS", "MONTHS", "CYCLE", "QUIRKS", "TEMPERS", "VACCINES", "ILLS", "BUYERS", "ROLES", "PAY", "DIETS", "TECH", "LEVELS", "ITEMS", "ROOMS", "TRAITS", "PLANS", "BREEDS", "LANDS"],
	"res://scripts/illness.gd": ["CATCH", "BEGAN", "CURB", "SHOTS", "KEPT"], "res://scripts/feedbook.gd": ["FEEDS", "RECIPES", "AGE", "RECIPE_TEXT", "FEED_NEWS"], "res://scripts/barnui.gd": ["ACT", "WHY"], "res://scripts/companyui.gd": ["COST_NAME"], "res://scripts/hud.gd": ["SIGN", "PART"], "res://scripts/plantui.gd": ["PART_NAME", "JOB_WORD"], "res://scripts/sign.gd": ["WORK"], "res://scripts/ui.gd": ["BOOK"], "res://scripts/firmui.gd": ["FIND_WORDS"]}
static var code := "en"
static var _map := {}
static var _back := {}           # names only: from any language to English
static var _first := {}          # the English tables, as written
static var missing := {}         # texts without a translation, for the tests

static func t(s: String) -> String:
	if code == "en": return s.get_slice("|", 0)
	var out = _map.get(s)
	if out == null: missing[s] = true; return s.get_slice("|", 0)
	return out
static func saved() -> String: return FileAccess.get_file_as_string(FILE).strip_edges() if FileAccess.file_exists(FILE) else OS.get_locale_language()
static func use(to: String, keep := false) -> void:
	if not NAMES.has(to): to = "en"
	if keep: var f := FileAccess.open(FILE, FileAccess.WRITE); f.store_string(to); f.close()
	if to == code and not _first.is_empty(): return
	code = to; _map = load("res://scripts/zh.gd").MAP if to == "zh" else {}
	for path in TABLES:
		var g: GDScript = load(path)
		for k in TABLES[path]:
			if not _first.has(k): _first[k] = g.get(k)
			g.set(k, _first[k] if to == "en" else _turn(_first[k], k))
## A translated copy of a table. A single lower-case word is a name for the code, not for people, unless it stands under "short" or in WORK.
static func _turn(v, at := ""):
	if v is String: return t(v) if v.contains(" ") or (v != "" and v[0] != v[0].to_lower()) or at in ["short", "WORK"] else v
	if v is Array: return v.map(func(x): return _turn(x, at))
	if v is Dictionary:
		var out := {}
		for k in v: out[k] = _turn(v[k], at if at == "WORK" else str(k))
		return out
	return v
## Pigs, people and villages keep their name in the saved farm, so names follow the language when a farm is opened.
const NAMED := ["PIG_NAMES", "STAFF_NAMES", "DOCTORS", "CHIEFS", "PLACES", "FOLK", "MOANS", "MOANS_CABBAGE", "PITCH"]
const ALSO := ["You", "Inspector Fang", "A man with a cool box", "a pig from another farm", "a pig from another farm"]
static func _names() -> Dictionary:
	if _back.is_empty():
		var zh: Dictionary = load("res://scripts/zh.gd").MAP; var all: Array = ALSO.duplicate()
		for k in NAMED: all += _first.get(k, load("res://scripts/data.gd").get(k))
		for b in _first.get("BREEDS", load("res://scripts/data.gd").BREEDS).values(): all.append(b.name)
		for n in all:
			_back[n] = n
			if zh.has(n): _back[zh[n]] = n
	return _back
static func name_of(n: String) -> String:
	if n.contains(" x "): var two := n.split(" x "); return name_of(two[0]) + " x " + name_of(two[1])
	var back := _names(); if back.has(n): return t(back[n])
	var cut := n.rfind(" "); if cut > 0 and n.substr(cut + 1).is_valid_int() and back.has(n.left(cut)): return t(back[n.left(cut)]) + n.substr(cut)
	return n
static func rename(v):
	if v is String: return name_of(v)
	if v is Array:
		for i in v.size(): if v[i] is String or v[i] is Array or v[i] is Dictionary: v[i] = rename(v[i])
	if v is Dictionary:
		for k in v: if v[k] is String or v[k] is Array or v[k] is Dictionary: v[k] = rename(v[k])
	return v
