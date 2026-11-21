extends SceneTree
## Names fall back to the id, not empty: with an empty cache zone_name and skill_name give the id label, and every
## skills row still has a name; foe, NPC and item rows show their role label until the wiki-name install (OPENGW_WIKI, a
## local wiki copy) fills the name cache. Only foes have a wiki id; NPCs and items stay labels. The install writes a test
## file (Content.names_path), never the player's user://names.json. Headless: godot --headless --audio-driver Dummy --path godot --script res://tests/fallback_test.gd

const Content := preload("res://content.gd")
const Game := preload("res://game.gd")


func _init() -> void:
	Game.cache = "/nonexistent/fallback_empty_cache"  # nothing converted
	Game.mods = Content.resolve_mods(["presearing"])
	Content.reset()
	var bad := []
	var n: int = Content.data("maps").size() + Content.data("skills").size()
	for z in Content.data("maps"):
		if Content.zone_name(z) != String(z.id):
			bad.append("zone " + String(z.id))
	for r in Content.data("skills"):
		if Content.skill_name(int(r.id)) != "Skill %d" % int(r.id) or String(r.name) != "Skill %d" % int(r.id):
			bad.append("skill %d" % int(r.id))
	var rows := 0
	for kind in ["foes", "npcs", "items"]:
		for r in Content.data(kind):
			if r.has("label"):
				rows += 1
				if String(r.name) != String(r.label):
					bad.append("%s %s" % [kind, r.id])
	var wiki: String = OS.get_environment("OPENGW_WIKI")
	if wiki == "" or not DirAccess.dir_exists_absolute(wiki):
		print("fallback test: install: skipped (no wiki dir; set OPENGW_WIKI)")
	elif rows > 0:  # the install step on a local copy: a foe with a wiki id leaves its label
		Content.names_path = "user://names_test.json"
		var got := Content.install_names(wiki)
		var named := 0
		for r in Content.data("foes"):
			if r.has("wiki") and String(r.name) != String(r.label):
				named += 1
		print("fallback test: install read %d names, %d of %d foes with a wiki id named" % [got, named, Content.data("foes").filter(func(r): return r.has("wiki")).size()])
		if got == 0 or named != got:
			bad.append("install")
		DirAccess.remove_absolute(Content.names_path)
		Content.names_path = "user://names.json"
	n += rows
	print("fallback test: %s empty cache: %d of %d names are not their id label" % ["ok  " if bad.is_empty() and n > 0 else "FAIL", bad.size(), n])
	quit(0 if bad.is_empty() and n > 0 else 1)
