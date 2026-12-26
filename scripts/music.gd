extends Node
const Web = preload("res://scripts/web.gd")
## The music: a country tune on the start screen, and a slower, quieter version of it on the farm. SOUNDS.md says who recorded the instruments.
## On the farm it comes and goes: the piece plays twice, fades out, and then the farm has a few minutes to itself.
const LEVEL := {"theme": -2.0, "farm": -5.0}
const TIMES := 2                  # how often the farm piece plays before a rest
var file := "user://music.txt"    # remembers that a player wants no music
var on := true                    # the button with the note
var _p := {}
var _v := {"theme": 0.0, "farm": 0.0}
var _begun := {"theme": false, "farm": false}      # a paused piece counts as begun, while the engine says it is not playing
var _wait := 12.0                 # seconds of farm sounds only, before the farm piece starts
var _round := 0
var _pos := 0.0
func _ready() -> void:
	on = not (FileAccess.file_exists(file) and FileAccess.get_file_as_string(file).strip_edges() == "off")
	for k in LEVEL: var p := AudioStreamPlayer.new(); p.stream = Web.get_it("res://assets/music/%s.res" % k); add_child(p); _p[k] = p
## On the web the music comes a little later.
func more() -> void: for k in _p: if _p[k].stream == null: _p[k].stream = Web.get_it("res://assets/music/%s.res" % k)
func flip() -> void:
	on = not on; _wait = 0.0 if on else _wait; var f := FileAccess.open(file, FileAccess.WRITE); if f: f.store_string("on" if on else "off"); f.close()
## A change of language builds the whole game again. The tune then goes on where it was.
func _exit_tree() -> void: Engine.set_meta("tune", _p.theme.get_playback_position() if _begun.theme else 0.0)
func live(dt: float, farm: bool, hush: bool) -> void:
	var want := "" if hush or not on else "farm" if farm else "theme"
	if not farm: _wait = 12.0; if _v.farm > 0.0: want = ""       # never both at once
	if want == "farm":
		if _wait > 0.0: _wait -= dt; want = ""
		elif _begun.farm:
			var at: float = _p.farm.get_playback_position(); if at < _pos - 1.0: _round += 1
			_pos = at
			if _round >= TIMES or (_round == TIMES - 1 and at > _p.farm.stream.get_length() - 6.0):
				want = ""; if _v.farm <= 0.0: _p.farm.stop(); _begun.farm = false; _round = 0; _pos = 0.0; _wait = randf_range(120.0, 210.0)
	var secs := 0.7 if hush or not on or not farm else 4.5
	for k in _p:
		var p: AudioStreamPlayer = _p[k]; if p.stream == null: continue
		if want == k and not _begun[k]: _begun[k] = true; var from: float = Engine.get_meta("tune", 0.0) if k == "theme" else 0.0; p.stream_paused = false; p.play(from); Engine.set_meta("tune", 0.0); _v[k] = 0.0 if from > 0.0 else 1.0
		_v[k] = move_toward(_v[k], 1.0 if want == k else 0.0, dt / (0.7 if want == k else secs))
		p.volume_db = LEVEL[k] + linear_to_db(maxf(_v[k], 0.0001)); p.stream_paused = _v[k] <= 0.0
	if farm and _v.theme <= 0.0 and _begun.theme: _p.theme.stop(); _begun.theme = false
