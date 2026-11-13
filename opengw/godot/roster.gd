## The characters on this install (character select): names in user://roster.cfg, each with its own save
## (user://saves/<name>.json, save.gd) holding its look and progress. user://character.cfg stays "the selected
## character" for the rest of the game. An install from before the roster has one character: it is listed, and so is
## every save already in user://saves (picked up once).

const Game := preload("res://game.gd")  # by path, so a fresh checkout runs without an editor import
const Content := preload("res://content.gd")
const Save := preload("res://save.gd")
const PATH := "user://roster.cfg"


static func _names(cfg: ConfigFile) -> Array:
	## SV-5: the roster's names, Strings only. Anything else in the list (or a list that isn't one) is left out and
	## kept in the file under [unreadable] names, so a later write doesn't destroy it.
	var v = cfg.get_value("roster", "names", [])
	var out: Array = (v as Array).filter(func(n): return n is String) if v is Array else []
	if not v is Array or out.size() != v.size():
		if not cfg.has_section_key("unreadable", "names"):
			cfg.set_value("unreadable", "names", v)
		print("opengw select: %s: roster names that aren't names left out: %s" % [PATH, v])
	return out


static func names() -> Array:
	var cfg := ConfigFile.new()
	preload("res://save.gd").cfg_load(cfg, PATH)
	var out: Array = _names(cfg)
	var cc := ConfigFile.new()
	if preload("res://save.gd").cfg_load(cc, "user://character.cfg") == OK:  # migration: the one character from before the roster
		var n := String(cc.get_value("character", "name", ""))
		if n and not n in out:
			out.append(n)
			cfg.set_value("roster", "names", out)
			preload("res://save.gd").cfg_save(cfg, PATH)
			print("opengw select: %s added to the roster (from character.cfg)" % n)
	if cfg.get_value("roster", "saves_picked_up", false) != true:  # SV-5: only a real true counts
		for n in _saved(out):
			out.append(n)
			print("opengw select: %s added to the roster (from %s)" % [n, Save.path_for(n)])
		cfg.set_value("roster", "names", out)
		cfg.set_value("roster", "saves_picked_up", true)
		preload("res://save.gd").cfg_save(cfg, PATH)
	return out


static func _saved(listed: Array) -> Array:
	## Saves in user://saves not on the roster (from before it, or an old single save): their look's name, else the
	## file's name, so Save.path_for gives the same file back (saves/character.json, unnamed: "character").
	var out := []
	if not DirAccess.dir_exists_absolute(Save.dir()):
		return out
	for f in DirAccess.get_files_at(Save.dir()):
		if f.get_extension() != "json":
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(Save.dir().path_join(f)))
		var n := Content.txt(d.get("look", {}).get("name", "")) if d is Dictionary and d.get("look") is Dictionary else ""
		if n.is_empty() or Save.path_for(n) != Save.dir().path_join(f):
			n = f.get_basename()
		if not n in listed and not n in out and Save.path_for(n) == Save.dir().path_join(f):
			out.append(n)
	return out


static func add(name: String) -> void:
	var cfg := ConfigFile.new()
	preload("res://save.gd").cfg_load(cfg, PATH)
	var out: Array = _names(cfg)
	if not name in out:
		out.append(name)
	cfg.set_value("roster", "names", out)
	preload("res://save.gd").cfg_save(cfg, PATH)


static func info(name: String) -> Dictionary:
	## What the select screen shows: name, profession, level, last outpost (from the save; a character not saved yet
	## shows its look from character.cfg and level 1).
	var d = JSON.parse_string(Save.text(Save.path_for(name))) if Save.exists(Save.path_for(name)) else null
	var look: Dictionary = d.get("look", {}) if d is Dictionary else {}
	if look.is_empty():
		var cc := ConfigFile.new()
		if preload("res://save.gd").cfg_load(cc, "user://character.cfg") == OK and cc.get_value("character", "name", "") == name:
			for k in cc.get_section_keys("character"):
				look[k] = cc.get_value("character", k)
	look = Save.clean_look(look, name)[0]  # SV-5: wrong-typed values left out
	var sd: Dictionary = d if d is Dictionary else {}  # SV-5: wrong-typed values give the defaults (SV-3's checks)
	var xp := int(sd.xp) if Save._is_num(sd.get("xp")) else 0
	var played := float(sd.played_s) if Save._is_num(sd.get("played_s")) else 0.0
	var where := Save._str(sd, "outpost")
	var zone := Save._str(sd, "zone")
	return {name = name, look = look, profession = int(look.get("profession", 2)),
		level = preload("res://player.gd").level_for(xp), outpost = where if where else zone,
		played_s = played,  # SL-1: time played, last played (the save's time)
		last = Save.modified(Save.path_for(name)) if d is Dictionary else 0}


static func choose(name: String) -> void:
	## Make this the selected character: character.cfg gets its look and progress (Game.save_character's format).
	var i := info(name)
	var cfg := ConfigFile.new()
	for k in i.look:
		cfg.set_value("character", k, i.look[k])
	var d = JSON.parse_string(Save.text(Save.path_for(name))) if Save.exists(Save.path_for(name)) else null
	cfg.set_value("progress", "visited", d.get("visited", []) if d is Dictionary else [])
	preload("res://save.gd").cfg_save(cfg, "user://character.cfg")
	print("opengw select: playing %s" % name)


static func delete(name: String) -> void:
	## Off the roster; the save is kept aside in user://saves/deleted/ (recoverable by hand), not destroyed.
	var cfg := ConfigFile.new()
	preload("res://save.gd").cfg_load(cfg, PATH)
	cfg.set_value("roster", "names", _names(cfg).filter(func(n): return n != name))
	preload("res://save.gd").cfg_save(cfg, PATH)
	var src := ProjectSettings.globalize_path(Save.path_for(name))
	if Save.exists(src):
		Save.move(src, src.get_base_dir().path_join("deleted").path_join("%s-%d.json" % [name.validate_filename(), int(Time.get_unix_time_from_system())]))
	var cc := ConfigFile.new()
	if preload("res://save.gd").cfg_load(cc, "user://character.cfg") == OK and cc.get_value("character", "name", "") == name:
		Save.move("user://character.cfg", "user://character.cfg.deleted")
	print("opengw select: deleted %s (save kept in saves/deleted)" % name)


static func taken(n: String) -> bool:
	## A name whose save file another character already has (same file after validate_filename too): creating it
	## would overwrite that character's progress (foil).
	var p := Save.path_for(n)
	return Save.exists(p) or names().any(func(o): return Save.path_for(o) == p)


static func rename(old: String, new: String) -> bool:
	## X9: the character called old is now new: save file first (look.name and the owner in customized gear inside it),
	## then shared storage, the roster row and, when selected, character.cfg and Game.me. Any failure prints and leaves
	## everything as it was (unreadable storage refuses the rename).
	if taken(new):
		print("opengw select: rename %s to %s refused: name taken" % [old, new])
		return false
	var src := Save.path_for(old)
	if Save.exists(src):
		var d = JSON.parse_string(Save.text(src))
		if not d is Dictionary:
			print("opengw select: rename %s failed: the save isn't readable" % old)
			return false
		d = _rekey(d, old, new)
		d.get_or_add("look", {}).name = new
		var body := JSON.stringify(d)
		Save.put_text(Save.path_for(new), body)
		if Save.text(Save.path_for(new)) != body:
			print("opengw select: rename %s failed: couldn't write the new save" % old)
			return false
	var St := preload("res://storage.gd")  # shared storage: customized gear kept there follows its owner too
	if FileAccess.file_exists(ProjectSettings.globalize_path(St.path_of())):
		var ok := St.load_file()
		if ok:
			St.items = _rekey(St.items, old, new)
			ok = St.save_file()
		if not ok:
			print("opengw select: rename %s failed: storage can't be updated" % old)
			St.load_file()  # storage as it is on disk again, not the rekeyed copy
			if Save.exists(src):
				Save.remove(Save.path_for(new))
			return false
	if Save.exists(src):
		Save.remove(src)
	var cfg := ConfigFile.new()
	preload("res://save.gd").cfg_load(cfg, PATH)
	cfg.set_value("roster", "names", _names(cfg).map(func(n): return new if n == old else n))
	preload("res://save.gd").cfg_save(cfg, PATH)
	var cc := ConfigFile.new()
	if preload("res://save.gd").cfg_load(cc, "user://character.cfg") == OK and cc.get_value("character", "name", "") == old:
		cc.set_value("character", "name", new)
		preload("res://save.gd").cfg_save(cc, "user://character.cfg")
	if Game.me.look.get("name", "") == old:  # the selected character: no later save_character() brings the old name back
		Game.me.look.name = new
		for k in ["bag", "equipped", "weapon_sets", "weapon_set_offhands", "builds", "extra", "carry", "pet"]:
			Game.me.set(k, _rekey(Game.me.get(k), old, new))
	print("opengw select: renamed %s to %s" % [old, new])
	return true


static func _rekey(v, old: String, new: String):
	## The owner named in customized gear (item names "... (customized: old)", ids "...@old", customized_for) follows a
	## rename, wherever it sits in v (bag, equipped, storage).
	if v is Dictionary:
		var out := {}
		for k in v:
			out[_rekey(k, old, new)] = new if k == "customized_for" and v[k] == old else _rekey(v[k], old, new)
		return out
	if v is Array:
		return v.map(func(x): return _rekey(x, old, new))
	if v is String:
		for suffix in [" (customized: %s)", "@%s"]:
			if v.ends_with(suffix % old):
				return v.trim_suffix(suffix % old) + suffix % new
	return v
