extends SceneTree
## For tools/gen/creatures.py: the client's map names (CACHE/maps.json, by client map id) and profession names (1-10), read
## from the user's own files, into a scratch JSON file OUTSIDE the repo. Names are only for matching; never commit it.
## Usage (from opengw/godot): CACHE=<cache dir> OUT=<file> godot --headless --path . --script ../tools/gen/user_names.gd


func _init() -> void:
	var G = load("res://game.gd")
	G.cache = OS.get_environment("CACHE")
	var C = load("res://content.gd")
	var out := {maps = {}, professions = {}}
	for k in C._ref("maps"):
		out.maps[k] = C.map_name(int(k))
	for p in range(1, 11):
		out.professions[str(p)] = C.profession_name(p)
	var f := FileAccess.open(OS.get_environment("OUT"), FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	print("user_names: %d maps, %d professions" % [out.maps.size(), out.professions.size()])
	quit()
