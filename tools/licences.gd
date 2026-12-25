extends SceneTree
## Writes the licences that must travel with every download: ours, Godot's, and those of the parts inside Godot.
## Run: Godot --headless --path . -s tools/licences.gd -- <file to write>
func _init() -> void:
	var t := "PIG FARM SIMULATOR\n\n" + FileAccess.get_file_as_string("res://LICENSE") + "\n\nThis game runs on Godot Engine (https://godotengine.org).\n\nGODOT ENGINE\n\n" + Engine.get_license_text() + "\n\nPARTS INSIDE GODOT ENGINE\n"
	for c in Engine.get_copyright_info():
		t += "\n- " + c.name + "\n"
		for p in c.parts: t += "    Copyright: %s\n    Licence: %s\n" % ["; ".join(p.copyright), p.license]
	t += "\n\nLICENCE TEXTS\n"; var all := Engine.get_license_info()
	for k in all: t += "\n==== %s ====\n\n%s\n" % [k, all[k]]
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE); f.store_string(t); f.close(); quit()
