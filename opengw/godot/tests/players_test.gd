extends SceneTree
## The players registry: entry 1 backs Game.me and main's _player; a new CharState through Game.me lands in the entry.
const Players := preload("res://players.gd")
const Game := preload("res://game.gd")
const Save := preload("res://save.gd")
const Storage := preload("res://storage.gd")


func _init() -> void:
	var fails := []
	var e: Players.Entry = Players.local()
	if e.id != 1 or Players.get_entry(1) != e or Players.ids() != [1]:
		fails.append("entry 1 is not the one local entry")
	if Game.me != e.state:
		fails.append("Game.me is not entry 1's state")
	var fresh = Game.me.get_script().new()
	Game.me = fresh
	if e.state != fresh:
		fails.append("Game.me = x did not reach the entry")
	if Save.path_for("Ann") != "user://saves/Ann.json" or Storage.path_of() != "user://storage.json":
		fails.append("the local account's files moved: %s %s" % [Save.path_for("Ann"), Storage.path_of()])
	if Save.path_for("Ann", "p2") != "user://accounts/p2/saves/Ann.json" or Storage.path_of("p2") != "user://accounts/p2/storage.json":
		fails.append("another account has no folder of its own: %s %s" % [Save.path_for("Ann", "p2"), Storage.path_of("p2")])
	e.account = "p2"
	if Save.path_for("Ann") != "user://accounts/p2/saves/Ann.json" or Storage.path_of() != "user://accounts/p2/storage.json":
		fails.append("the entry's account does not pick the default folder")
	e.account = "local"
	print("players_test: %s" % ("FAIL " + str(fails) if fails else "ok"))
	quit(1 if fails else 0)
