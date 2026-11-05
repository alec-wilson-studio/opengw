## Progress per character in user://saves/<name>.json: read once at start, written on every zone change and on quit.
## game rule: you come back in the last outpost you were in. Saved in an explorable zone, you resume at that
## outpost's spawn; no outpost visited yet, at the start of the zone you were in. Missing keys (older saves) take
## new-game defaults; an unreadable file is kept as .bad and the newest readable of the last three saves (.bak1-.bak3,
## SV-2) is loaded instead; with none, the game starts fresh. Autosave (main.gd) every 2 minutes while saving is on.

const Players := preload("res://players.gd")
const Game := preload("res://game.gd")  # by path, so a fresh checkout runs without an editor import
const VERSION := 1


static func path() -> String:
	var n := preload("res://content.gd").txt(Game.me.look.get("name", ""))
	if n.is_empty():  # main.gd reads character.cfg after the zone is chosen
		var cc := ConfigFile.new()
		if cfg_load(cc, "user://character.cfg") == OK:
			n = String(cc.get_value("character", "name", ""))
	return path_for(n)


static func account_of(account: String) -> String:  # "" is the local player's
	return account if not account.is_empty() else Players.local().account


static func dir(account := "") -> String:
	## An account's saves: the local account's stay where they always were (nothing moves); any other has a folder of its own.
	account = account_of(account)
	return "user://saves" if account == "local" else "user://accounts/%s/saves" % account.validate_filename()


static func path_for(n: String, account := "") -> String:
	n = n.validate_filename().strip_edges()
	return "%s/%s.json" % [dir(account), n if n else "character"]


static func write(player, zone: String, why: String) -> void:
	var at := Game.to_ref(player.position)  # player is a direct child of main (origin): position works off-tree too
	var out := {
		version = VERSION, zone = zone, outpost = Game.me.last_outpost,
		at = [roundf(at.x), roundf(at.y), roundf(rad_to_deg(player.rotation.y))] if player.outpost else null,
		xp = Game.me.xp, attrs = Game.me.attrs, gold = Game.me.gold, bag = Game.me.bag, quests = Game.me.quests, pet = Game.me.pet,
		learned = Game.me.learned, bar = player.bar, equipped = Game.me.equipped, weapon_sets = Game.me.weapon_sets, weapon_set_offhands = Game.me.weapon_set_offhands,
		builds = Game.me.builds,  # TP-1
		skill_points_spent = Game.me.skill_points_spent,  # SP-1
		dp = Game.me.dp, dp_xp = Game.me.dp_xp,  # DP-1
		morale = Game.me.morale,  # MO-1
		runes = Game.me.runes,  # RN-1
		insignias = Game.me.insignias,  # RN-2
		secondary = Game.me.secondary,  # SEC-1
		secondaries = Game.me.secondaries,  # SEC-2
		acts_won = Game.me.acts_won,  # decision 14
		played_s = roundf(Game.me.played_s),
		party = Game.me.party,
		explored = pack_explored(Game.me.explored),  # MM-1: zone -> [bytes, base64 of the deflated bitset]
		look = Game.me.look, visited = Game.me.visited,  # the select screen reads these (roster.gd)  # current: changes only in outposts and at zone changes (party_ai.gd)
	}
	for k in Game.me.extra:  # SV-1: a newer build's keys survive this build's save
		if not out.has(k):
			out[k] = Game.me.extra[k]
	var p := ProjectSettings.globalize_path(path())
	if _in_memory(p):  # TP-2: a run without saving (or a test run) keeps it in memory: no file, no .bak rotation
		put_text(p, JSON.stringify(out, " "))
		print("opengw save: saved (%s) in memory (this run writes no files): %s" % [why, summary(out)])
		return
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f == null:
		push_error("save: cannot write %s.tmp (%s)" % [p, error_string(FileAccess.get_open_error())])
		return
	f.store_string(JSON.stringify(out, " "))
	f.close()
	_rotate(p)  # SV-2: the last good saves as .bak1-.bak3 first
	DirAccess.rename_absolute(p + ".tmp", p)  # the whole file or the old one, never half
	print("opengw save: saved (%s) to %s: %s" % [why, p, summary(out)])


static func pack_explored(ex: Dictionary) -> Dictionary:
	## MM-1: each zone's explored bitset as [its size, base64 of it deflated] (a few hundred bytes, not a cell list).
	var out := {}
	for z in ex:
		var b: PackedByteArray = ex[z]
		out[z] = [b.size(), Marshalls.raw_to_base64(b.compress(FileAccess.COMPRESSION_DEFLATE))]
	return out


static func unpack_explored(d) -> Dictionary:
	var out := {}
	if d is Dictionary:
		for z in d:
			var v = d[z]
			if v is Array and v.size() == 2:
				if not (v[0] is int or v[0] is float) or not v[1] is String:  # SV-3: a bad zone's map is left out
					continue
				var b := Marshalls.base64_to_raw(String(v[1])).decompress(int(v[0]), FileAccess.COMPRESSION_DEFLATE)
				if b.size() == int(v[0]):
					out[z] = b
	return out


const BACKUPS := 3  # SV-2: how many earlier saves are kept (.bak1 newest)
static var restored := ""  # SV-2: set when a backup was loaded (the chat log says so once the zone is up)


static func _rotate(p: String, readable := Callable()) -> void:
	## SV-2: before a save replaces <p>: .bak2 -> .bak3, .bak1 -> .bak2, <p> -> .bak1, only when <p> reads (a broken
	## file never pushes out a good backup; readable(path) tells, else it must parse as a JSON object). Each step a
	## rename: atomic.
	if not FileAccess.file_exists(p):
		return
	if not (readable.call(p) if readable.is_valid() else JSON.parse_string(FileAccess.get_file_as_string(p)) is Dictionary):
		return
	for k in range(BACKUPS - 1, 0, -1):
		if FileAccess.file_exists("%s.bak%d" % [p, k]):
			DirAccess.rename_absolute("%s.bak%d" % [p, k], "%s.bak%d" % [p, k + 1])
	DirAccess.copy_absolute(p, p + ".bak1.tmp")
	DirAccess.rename_absolute(p + ".bak1.tmp", p + ".bak1")


static var to_memory := false  # TP-2: a run without saving (scripted, --nosave) writes nothing to the user dir: the
static var _mem := {}  # roster, character.cfg, saves and sound_roles live here (absolute path -> text; null: deleted)
static var _mem_t := {}  # and when each was "written" (unix time), for the select screen's last-played order


static func _key(path: String) -> String:
	return ProjectSettings.globalize_path(path)


static func _in_memory(path: String) -> bool:
	## TP-2: the files a run without saving keeps in memory (opengw.cfg has its own rule, Settings.persist; a test's
	## own --settings file is written).
	var k := _key(path)
	return to_memory and (k.get_file() in ["character.cfg", "roster.cfg", "sound_roles.json"] or k.get_base_dir().get_file() in ["saves", "deleted"] \
		or "/templates/" in k)  # TM-2 (QA): template files too


static func files_under(dir: String, ext: String) -> Array:
	## TM-2 (QA): the files with this extension under dir (sub-folders too), as paths relative to it: on disk, plus
	## those a run without saving keeps in memory, less those it deleted there.
	var root := _key(dir)
	var out := {}
	var walk := func(d: String, prefix: String, me) -> void:
		var da := DirAccess.open(d)
		if da == null:
			return
		for f in da.get_files():
			if f.ends_with(ext):
				out[prefix + f] = true
		for sub in da.get_directories():
			me.call(d.path_join(sub), prefix + sub + "/", me)
	walk.call(root, "", walk)
	for k in _mem:
		if String(k).begins_with(root + "/") and String(k).ends_with(ext):
			var rel := String(k).substr(root.length() + 1)
			if _mem[k] == null:
				out.erase(rel)
			else:
				out[rel] = true
	var keys := out.keys()
	keys.sort()
	return keys


static func exists(path: String) -> bool:
	return _mem[_key(path)] != null if _mem.has(_key(path)) else FileAccess.file_exists(path)


static func text(path: String) -> String:
	if _mem.has(_key(path)):
		return _mem[_key(path)] if _mem[_key(path)] != null else ""
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


static func modified(path: String) -> int:
	return int(_mem_t.get(_key(path), 0)) if _mem.has(_key(path)) else FileAccess.get_modified_time(path)


static func put_text(path: String, body: String) -> void:
	## A whole file: in memory for a run without saving, else written atomically (temp + rename).
	if _in_memory(path):
		_mem[_key(path)] = body
		_mem_t[_key(path)] = int(Time.get_unix_time_from_system())
		return
	var p := _key(path)
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f == null:
		push_error("save: cannot write %s.tmp (%s)" % [p, error_string(FileAccess.get_open_error())])
		return
	f.store_string(body)
	f.close()
	DirAccess.rename_absolute(p + ".tmp", p)


static func remove(path: String) -> void:
	if _in_memory(path):
		_mem[_key(path)] = null
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(_key(path))


static func move(from: String, to: String) -> void:
	## A rename (a deleted character's save and look kept aside), in memory for a run without saving.
	if _in_memory(from):
		if exists(from):
			put_text(to, text(from))
		_mem[_key(from)] = null
	elif FileAccess.file_exists(from):
		DirAccess.make_dir_recursive_absolute(_key(to).get_base_dir())
		DirAccess.rename_absolute(_key(from), _key(to))


static func _cfg_reads(p: String) -> bool:
	var c := ConfigFile.new()
	return c.load(p) == OK and not _cfg_garbage(c, p)


static func _cfg_garbage(c: ConfigFile, p: String) -> bool:
	## ConfigFile loads some garbage (e.g. "broken [[[") as OK with no sections: a non-empty file that gives no
	## sections counts as unreadable.
	return c.get_sections().is_empty() and not FileAccess.get_file_as_string(p).strip_edges().is_empty()


static func cfg_load(cfg: ConfigFile, path: String) -> Error:
	## SV-4: ConfigFile.load for opengw.cfg, character.cfg and roster.cfg, but an unreadable file loads its newest
	## readable backup (.bak1-.bak3) instead of nothing: a load-change-save would otherwise write back an all but empty
	## file (the keys, modules or look gone). A missing file stays ERR_FILE_NOT_FOUND (a first start).
	if _mem.has(_key(path)):  # TP-2: written (or deleted) in memory this run
		return cfg.parse(_mem[_key(path)]) if _mem[_key(path)] != null else ERR_FILE_NOT_FOUND
	var err := cfg.load(path)
	var p := ProjectSettings.globalize_path(path)
	if err == OK and _cfg_garbage(cfg, p):
		err = ERR_PARSE_ERROR
	if err == OK or err == ERR_FILE_NOT_FOUND:
		return err
	for k in range(1, BACKUPS + 1):
		var b := "%s.bak%d" % [p, k]
		if FileAccess.file_exists(b) and cfg.load(b) == OK and not _cfg_garbage(cfg, b):
			print("opengw save: %s unreadable (%s); loaded %s" % [path, error_string(err), b.get_file()])
			return OK
	print("opengw save: %s unreadable (%s), no readable backup" % [path, error_string(err)])
	return err


static func cfg_save(cfg: ConfigFile, path: String) -> Error:
	## SV-4: ConfigFile.save, atomic (temp + rename), the last good files rotated to .bak1-.bak3 first.
	if _in_memory(path):  # TP-2
		put_text(path, cfg.encode_to_text())
		return OK
	var p := ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var err := cfg.save(p + ".tmp")
	if err != OK:
		return err
	_rotate(p, _cfg_reads)
	return DirAccess.rename_absolute(p + ".tmp", p)


static func read(maps: Dictionary) -> void:
	var p := ProjectSettings.globalize_path(path())
	if not exists(p):  # TP-2: this run's own save in memory first, else the file
		print("opengw save: no save at %s, new game" % p)
		return
	var d = JSON.parse_string(text(p))
	if not d is Dictionary:
		DirAccess.copy_absolute(p, p + ".bad")
		for k in range(1, BACKUPS + 1):  # SV-2: the newest readable backup instead of a new game
			d = JSON.parse_string(FileAccess.get_file_as_string("%s.bak%d" % [p, k])) if FileAccess.file_exists("%s.bak%d" % [p, k]) else null
			if d is Dictionary:
				print("opengw save: %s unreadable, kept as %s.bad; restored from %s.bak%d" % [p, p, p, k])
				restored = "Your save couldn't be read; the copy from %s was loaded" % Time.get_datetime_string_from_unix_time(
					FileAccess.get_modified_time("%s.bak%d" % [p, k]) + int(Time.get_time_zone_from_system().bias) * 60, true)  # local time
				break
		if not d is Dictionary:
			print("opengw save: %s unreadable, kept as %s.bad, no readable backup: new game" % [p, p])
			return
	var ver = d.get("version", VERSION)
	if (ver is int or ver is float) and ver > VERSION:
		print("opengw save: %s is from a newer build (version %s, this build %d): keys it doesn't know are kept as they are" % [
			p, ver, VERSION])
	Game.me.extra = d
	_bad = {}  # SV-3: a field of the wrong type (or a bad entry in a list) is left out, not a crash; kept under "unreadable"
	Game.me.xp = int(_num(d, "xp", 0))
	Game.me.gold = int(_num(d, "gold", 0))
	Game.me.attrs = {}
	var attrs := _dict(d, "attrs")
	for a in attrs:
		if _is_num(attrs[a]):
			Game.me.attrs[String(a)] = int(attrs[a])
		else:
			_bad_entry("attrs", {a: attrs[a]})
	var inv := preload("res://inventory.gd")
	Game.me.bag = _entries(d, "bag", func(st): return inv.is_valid_entry(st)).map(
		func(st): return inv.to_legacy_pair(st))
	Game.me.quests = {}
	var quests := _dict(d, "quests")
	for id in quests:
		var q = quests[id]
		if not q is Dictionary or not q.get("state") is String:
			_bad_entry("quests", {id: q})
			continue
		for k in ["step", "count"]:  # JSON numbers come back as floats; these index arrays
			if q.has(k):
				q[k] = int(q[k]) if _is_num(q[k]) else 0
		Game.me.quests[String(id)] = q
	var pet = d.get("pet")
	Game.me.pet = null
	if pet is Dictionary and pet.get("id") != null and _is_num(pet.get("level")):
		Game.me.pet = {id = String(pet.id), level = int(pet.level), mode = preload("res://content.gd").txt(pet.get("mode", "guard"))}  # PT-1 mode
		if _is_num(pet.get("xp")):
			Game.me.pet.xp = int(pet.xp)  # PX-1
	elif pet != null:
		_bad.pet = pet
	Game.me.learned = _entries(d, "learned", _is_num).map(func(i): return int(i))
	Game.me.skill_points_spent = int(_num(d, "skill_points_spent", 0))  # SP-1: an older save has spent none; its earned points come from xp
	var bar: Array = _entries(d, "bar", _is_num) if d.has("bar") else Game.me.learned.slice(0, 8)
	Game.me.carry = {bar = load("res://player.gd").one_elite(bar.map(func(i): return int(i)))}  # EL-2: one elite per bar
	Game.me.equipped = {}
	var eq := _dict(d, "equipped")
	for slot in eq:
		if eq[slot] is String:
			Game.me.equipped[String(slot)] = eq[slot]
		else:
			_bad_entry("equipped", {slot: eq[slot]})
	Game.me.played_s = float(_num(d, "played_s", 0.0))  # CI-2
	Game.me.dp = clampi(int(_num(d, "dp", 0)), 0, 100)  # DP-1: an older save has none
	Game.me.dp_xp = maxi(int(_num(d, "dp_xp", 0)), 0)
	Game.me.morale = clampi(int(_num(d, "morale", 0)), 0, 10)  # MO-1: an older save has none
	Game.me.runes = _runes(d)  # RN-1: an older save has none (all empty)
	Game.me.insignias = _slots(d, "insignias")  # RN-2
	Game.me.secondary = clampi(int(_num(d, "secondary", 0)), 0, 10)  # SEC-1: an older save has none
	Game.me.secondaries = _entries(d, "secondaries", _is_num).map(func(i): return int(i)).filter(func(i): return i > 0 and i <= 10)  # SEC-2
	Game.me.acts_won = _entries(d, "acts_won", func(v): return v is String)  # decision 14: an older save has none
	if Game.me.secondary > 0 and not Game.me.secondaries.has(Game.me.secondary):
		Game.me.secondaries.append(Game.me.secondary)  # SEC-2: a SEC-1 save: its secondary counts as unlocked
	var sets: Array = _list(d, "weapon_sets")
	Game.me.weapon_sets = range(4).map(func(k): return String(sets[k]) if k < sets.size() and sets[k] is String else "")  # WS-1
	var ohs: Array = _list(d, "weapon_set_offhands")  # WS-4: an older save has none: each set keeps the off-hand worn now
	var worn_oh := preload("res://content.gd").txt(Game.me.equipped.get("offhand", ""))
	Game.me.weapon_set_offhands = range(4).map(func(k): return String(ohs[k]) if k < ohs.size() and ohs[k] is String else ("" if d.has("weapon_set_offhands") else worn_oh))
	Game.me.builds = []  # TP-1: JSON numbers back to ints
	for bd in _entries(d, "builds", func(x): return x is Dictionary and x.get("bar") is Array and x.get("attrs") is Dictionary):
		var battrs := {}
		for k in bd.attrs:
			battrs[k] = int(bd.attrs[k]) if _is_num(bd.attrs[k]) else 0
		Game.me.builds.append({name = preload("res://content.gd").txt(bd.get("name", "Build")), bar = bd.bar.filter(_is_num).map(func(i): return int(i)),
			attrs = battrs})
	Game.me.party = _entries(d, "party", func(x): return x is Dictionary)  # the AI party (heroes, henchmen) (PARTY.md)
	Game.me.explored = unpack_explored(d.get("explored", {}))
	Game.me.last_outpost = _str(d, "outpost")
	if Game.me.look.is_empty() and d.get("look") is Dictionary:  # no character.cfg (an old single save): its own look,
		Game.me.look = clean_look(d.look, p)[0]  # else the next save would write the default look over it
	if Game.me.secondary != 0 and Game.me.secondary == Game.profession():  # TQ-1 (foil): a secondary that is the primary is none
		print("opengw save: secondary profession %d is the primary: read as none" % Game.me.secondary)
		Game.me.secondary = 0
	Game.me.secondaries = Game.me.secondaries.filter(func(i): return i != Game.profession())  # (nor unlocked)
	var at = d.get("at")
	if at != null and not (at is Array and at.size() >= 3 and at.slice(0, 3).all(_is_num)):
		_bad.at = at
		at = null
	var zone := _str(d, "zone")
	var z := zone if at != null else Game.me.last_outpost
	if z.is_empty():
		z = zone
	if maps.has(z):
		Game.zone = z
		Game.arrive = at if at != null and z == zone else null
	if _bad:  # SV-3: kept for whoever repairs it; the next write carries it (SV-1 keeps keys this build doesn't write)
		var kept = d.get("unreadable")
		d.unreadable = (kept if kept is Dictionary else {}).merged(_bad, true)
		restored = "Parts of your save couldn't be read (%s); they were left out and kept in the file" % ", ".join(_bad.keys())
		print("opengw save: %s: unreadable fields left out (kept under \"unreadable\"): %s" % [p, _bad])
	print("opengw save: loaded %s (version %s): resume in %s%s; %s" % [p, d.get("version", "none"), z,
		" at (%.0f, %.0f)" % [at[0], at[1]] if Game.arrive != null else " (its spawn)", summary({xp = Game.me.xp,
		attrs = Game.me.attrs, gold = Game.me.gold, bag = Game.me.bag, equipped = Game.me.equipped, learned = Game.me.learned,
		bar = Game.me.carry.bar, quests = Game.me.quests, pet = Game.me.pet})])


static func clean_look(look: Dictionary, where: String) -> Array:
	## SV-5: a look as the game uses it: name a String, sex male/female/third, head/hair/profession numbers (profession
	## 1-10). Values of the wrong type are left out (the game's defaults apply) and returned aside: [look, bad].
	var out := {}
	var bad := {}
	for k in look:
		var v = look[k]
		var good := true
		match String(k):
			"name":
				good = v is String
			"sex":
				good = v is String and v in ["male", "female", "third"]
			"head", "hair":
				good = _is_num(v)
			"profession":
				good = _is_num(v) and int(v) >= 1 and int(v) <= 10
		if not good:
			bad[k] = v
		else:
			out[k] = int(v) if String(k) in ["head", "hair", "profession"] else v
	if bad:
		print("opengw save: %s: look values left out (the defaults apply): %s" % [where, bad])
	return [out, bad]


static var _bad := {}  # SV-3: this read's unreadable fields: key -> the value as it was (a list's or map's bad entries only)


static func _is_num(v) -> bool:
	return v is int or v is float


static func _num(d: Dictionary, k: String, def):
	var v = d.get(k, def)
	if _is_num(v):
		return v
	_bad[k] = v
	return def


static func _str(d: Dictionary, k: String) -> String:
	var v = d.get(k, "")
	if v is String:
		return v
	_bad[k] = v
	return ""


static func _list(d: Dictionary, k: String) -> Array:
	var v = d.get(k, [])
	if v is Array:
		return v
	_bad[k] = v
	return []


static func _dict(d: Dictionary, k: String) -> Dictionary:
	var v = d.get(k, {})
	if v is Dictionary:
		return v
	_bad[k] = v
	return {}


static func _entries(d: Dictionary, k: String, good: Callable) -> Array:
	## A list field's readable entries; the others are kept aside as unreadable.
	var all := _list(d, k)
	var bad := all.filter(func(x): return not good.call(x))
	if bad:
		_bad[k] = bad
	return all.filter(func(x): return good.call(x))


static func _slots(d: Dictionary, k: String) -> Array:
	## RN-1 / RN-2: five upgrade slots; a slot that isn't a string is left empty, reported and kept (SV-3).
	var l: Array = _list(d, k)
	var out := []
	for i in 5:
		if i < l.size() and not l[i] is String:
			_bad_entry(k, {str(i): l[i]})
		out.append(String(l[i]) if i < l.size() and l[i] is String else "")
	return out


static func _runes(d: Dictionary) -> Array:
	## The five rune slots; a key the rune table doesn't know (an older save's) is dropped.
	return _slots(d, "runes").map(func(k): return k if preload("res://runes.gd").known(k) else "")


static func _bad_entry(k: String, entry: Dictionary) -> void:
	_bad[k] = (_bad.get(k, {}) as Dictionary).merged(entry) if _bad.get(k) is Dictionary else entry


static func summary(d: Dictionary) -> String:
	return "xp %d, attrs %s, gold %d, bag %s, equipped %s, learned %s, bar %s, quests %s, pet %s" % [
		int(d.get("xp", 0)), d.get("attrs", {}), int(d.get("gold", 0)), d.get("bag", []), d.get("equipped", {}),
		d.get("learned", []), d.get("bar", []), d.quests.keys().map(func(k): return "%s:%s" % [k, d.quests[k].get("state")])
			if d.get("quests") is Dictionary else [],
		d.get("pet")]
