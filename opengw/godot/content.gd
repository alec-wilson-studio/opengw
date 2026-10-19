## Content layers (docs/INSTALLER.md §4): res://opengw-core, then each enabled module (Game.mods order) from
## res://modules/<id> or user://modules/<id>. Records merge by id: same id replaces, "_patch": true merges fields,
## "_delete": true removes. Dictionaries merge key by key. Later layers win. Toggles apply on the next load (reset()).

const Game := preload("res://game.gd")  # by path, so a fresh checkout runs without an editor import

const Kit := preload("res://addons/modkit/modkit.gd")  # the shared mod-system core

static var _cache := {}
const _ABSENT := &"<absent>"  # (_cache holds no StringName)


static func _cget(key: String) -> Variant:
	_lock.lock()
	var v = _cache.get(key, _ABSENT)
	_lock.unlock()
	return v


static func _cput(key: String, v) -> Variant:
	## Publishes a table built with no lock held: the first one in stands (two threads may have built the same one).
	_lock.lock()
	if _cache.has(key):
		v = _cache[key]
	else:
		_cache[key] = v
	_lock.unlock()
	return v
static var kit := Kit.new(func(): return Game.mods, "opengw mods", _constant)
static var _lock: Mutex = kit.lock  # the kit's: guards _cache, _assets, clashes and kit.knob_ranges. A table's first read may come from a worker thread (setup.gd converters, main.gd model build). Held only to look up or publish, never while building or converting: an error in a mod's table must not leave it locked


static func reset() -> void:
	## (main thread only, with no worker running: it empties the caches without the lock)
	_cache.clear()
	clashes.clear()
	_assets.clear()
	preload("res://skill_defs.gd").reset()
	preload("res://desc_rules.gd").reload_overrides()


const RELOADED := ["constants", "skills", "items", "quests"]  # reload_tables(): the tables whose changed rows are named


static func reload_tables() -> Array:
	## D6: the one place that loads the tables again (not named reload: that is Script.reload): reset() drops them, knobs.cfg is read again (over the overrides held now),
	## and the next read parses core and every enabled module's files. -> "<table> <row id>" for each row of RELOADED that changed
	## (a constants row counts its override). Living bodies' numbers follow (spec: knob_bus, body.gd reknob). Not reloaded: which modules
	## are on, module code, assets, a table another script copied into its own variable (EffectModel's skill effects, read from the cache), the scene.
	## A line deleted from knobs.cfg stays an override until /knobs reset.
	var was := _rows()
	reset()
	load_knobs()
	var now := _rows()
	var out := []
	for k in now:
		if was.get(k) != now[k]:
			out.append(k)
	for k in was:
		if not now.has(k):
			out.append(k)
	out.sort()
	knob_bus.changed.emit("")  # the look re-reads
	return out


static func _rows() -> Dictionary:
	var out := {}
	for kind in RELOADED:
		var t = data(kind)
		for r in (t if t is Array else t.keys()):
			var id = r.get("id", "?") if r is Dictionary else r
			out["%s %s" % [kind, id]] = str(r) + (str(overrides.get(id)) if kind == "constants" else "")
	return out


static var _assets := {}  # MO-1: relative path -> the overriding module file ("" for none), per load


static func asset(rel: String, exts: Array) -> String:
	## MO-1 asset override (MODDING.md): the file an enabled module ships at <module>/<rel>.<ext> (the last module
	## in the enabled list wins, as for data), or "" to use the converted cache file.
	_lock.lock()
	var out = _assets.get(rel)
	_lock.unlock()
	if out != null:
		return out
	out = ""
	for id in Game.mods:
		var d := module_dir(id)
		for e in exts:
			if d and FileAccess.file_exists(d.path_join("%s.%s" % [rel, e])):
				out = d.path_join("%s.%s" % [rel, e])
	if out:
		print("opengw data: %s from %s" % [rel, out])
	_lock.lock()
	if _assets.has(rel):  # (two threads may have found it: the first stands)
		out = _assets[rel]
	else:
		_assets[rel] = out
	_lock.unlock()
	return out


static func module_dir(id: String) -> String:
	return kit.module_dir(id)


const Manifest := preload("res://addons/modkit/manifest.gd")
const ENGINE_VERSION := "0.3.0"  # what a module's "opengw" range is checked against


static var refused := {}  # id -> why, from the last resolve_mods


static func resolve_mods(list: Array) -> Array:
	## Format 1 (docs/MODDING.md): the enabled ids that may load, requirements first. Each refusal is one log line and
	## only that module (and the ones needing it) stays off.
	var found := {}
	for root in ["res://modules", "user://modules"]:  # the raw files, not modules(): "dir" there is the engine's, not the author's
		for folder in DirAccess.get_directories_at(root) if DirAccess.dir_exists_absolute(root) else PackedStringArray():
			var path: String = root.path_join(folder).path_join("module.json")
			if found.has(folder) or not FileAccess.file_exists(path):
				continue  # a built-in module wins over a user one with the same folder name
			var js := JSON.new()  # parse() returns an error code; parse_string() would also print an engine ERROR
			var parsed := js.parse(FileAccess.get_file_as_string(path))
			var man = js.data if parsed == OK else null
			if not man is Dictionary:
				man = {_bad = "module.json is not valid JSON" if parsed != OK else "module.json is not a JSON object"}
			else:
				var bad: Array = Manifest.problems(man, folder)
				if typeof(man.get("code")) == TYPE_BOOL and man.code and not ResourceLoader.exists(root.path_join(folder).path_join(folder + ".gd")):
					bad.append("code is true but %s.gd is missing" % folder)
				if bad:
					man._bad = "; ".join(bad)
				for w in Manifest.override_problems(man, Array(DirAccess.get_files_at(root.path_join(folder))), Array(DirAccess.get_files_at("res://opengw-core"))):
					print("opengw mods: %s: %s" % [folder, w])  # a note, not a refusal
			found[folder] = man
	var p := Manifest.plan(list, found, ENGINE_VERSION)
	refused = p.refused
	for id in p.refused:
		print("opengw mods: REFUSED %s: %s" % [id, p.refused[id]])
	return p.order


static func modules() -> Array:
	return kit.modules()


static func manifest(id: String) -> Dictionary:
	var m := modules().filter(func(x): return x.id == id)
	return m[0] if m else {}


static func package_rows() -> Dictionary:
	## id -> the enabled module whose constants.json sets it (the last one wins; a core row has none).
	var out := {}
	for p in Game.mods:
		var f: String = module_dir(p).path_join("constants.json")
		if FileAccess.file_exists(f):
			for r in JSON.parse_string(FileAccess.get_file_as_string(f)):
				out[r.id] = p
	return out


## MV-6 (docs/RULES.md "Movement and reach", exe): keyboard turning 2*PI/3 rad/s (120 degrees a second); backward and
## backward-diagonal moves 0.66 of run speed (strafe 0.75 confirmed). Engine values over the core constants.
const EXE_CONSTANTS := {"backward_factor": 0.66}


## WP-6 (docs/RULES.md "Customization"; wiki "Customized"): a weapon customized for a character deals 20% more base
## damage; only that character (and its heroes) can use it. A customized copy is the base record under the id
## "<base id>@<owner>" and the name "<base name> (customized: <owner>)", its damage x1.2 (bags and saves keep names and
## ids as text, so nothing new is stored). Starter weapons already customized (SW-1) carry the bonus in their numbers.
const CUSTOM_MULT := 1.2


static func customized(base: Dictionary, owner: String) -> Dictionary:
	var it := base.duplicate()
	it.id = "%s@%s" % [base.id, owner]
	it.name = "%s (customized: %s)" % [base.name, owner]
	it.customized = true
	it.customized_for = owner
	it.damage_min = float(base.damage_min) * CUSTOM_MULT
	it.damage_max = float(base.damage_max) * CUSTOM_MULT
	return it


static func customizable(it: Dictionary) -> bool:
	## WP-6: a weapon (not an off-hand or armor) not customized yet.
	return it.get("slot") == "weapon" and it.get("weapon_type") and not it.get("customized", false)


static func resolve_item(key: String, by_name: bool) -> Dictionary:
	## An item record by id (or name), a WP-6 customized copy included; {} if none.
	for it in data("items"):
		if (it.name if by_name else it.id) == key:
			return it
	var owner := ""
	var base_key := key
	if by_name and key.ends_with(")") and key.contains(" (customized: "):
		owner = key.get_slice(" (customized: ", key.get_slice_count(" (customized: ") - 1).trim_suffix(")")
		base_key = key.trim_suffix(" (customized: %s)" % owner)
	elif not by_name and key.contains("@"):
		owner = key.get_slice("@", key.get_slice_count("@") - 1)
		base_key = key.trim_suffix("@" + owner)
	var looks_armored: bool = key.ends_with("}") if by_name else ("~a." in key or "~g." in key)
	var armored: Dictionary = preload("res://armor_upg.gd").resolve(key, by_name) if looks_armored else {}
	if not armored.is_empty():  # RN-5: an armor piece with a rune or insignia (before mods.gd's "~" ids)
		return armored
	if by_name and key.begins_with("Rune: "):  # RN-3: armor upgrades as bag items
		return preload("res://runes.gd").item_named(key)
	if by_name and key.begins_with("Insignia: "):
		return preload("res://insignias.gd").item_named(key)
	if not by_name and (key.begins_with("rune:") or key.begins_with("insignia:")):
		return (preload("res://runes.gd") if key.begins_with("rune:") else preload("res://insignias.gd")).item_for(key.substr(key.find(":") + 1))
	if owner == "":
		return preload("res://mods.gd").resolve(key) if "~" in key or key.ends_with("]") or preload("res://mods.gd").UNID in key or " #" in key else {}  # WP-4b: an upgraded weapon; IK-1 unidentified
	var base := resolve_item(base_key, by_name)
	return customized(base, owner) if base and customizable(base) else {}


static func placements() -> Array:
	## placements.json rows. A portal row with no ref_xy gets its point from GWToolbox's row for its direction (portal_connections.json:
	## from_x, from_y); portalcheck.py keeps every such row backed by one.
	var rows: Array = data("placements").placements
	var tb: Array = data("portal_connections").connections
	var ids := {}
	for m in data("maps"):
		ids[m.id] = m.ref_map_id
	for r in rows:
		if r.kind == "portal" and not (r.has("ref_xy") and r.has("arrive_xy")):
			for c in tb:
				if c.from_map == ids[r.map] and c.to_map == ids[r.to]:
					if not r.has("ref_xy"):
						r["ref_xy"] = [c.from_x, c.from_y]
					if not r.has("arrive_xy"):
						r["arrive_xy"] = [c.to_x, c.to_y]
					break
	return rows


static func start_of(zone: String) -> Variant:
	## Where a load with no arrival puts the player in `zone` (main.gd's spawn): its player row [x, y], else the arrival of a portal into it [x, y, yaw];
	## null: neither (main.gd takes dry pathing near the centre). spec: a hop with no portal from here (the Reaper's Onward and Return, map travel) sends this in its 0x1A6, so the server spawns the client where the engine puts him and his hero.
	var all := placements()
	for p in all:
		if p.kind == "player" and p.get("map", "map146") == zone:
			return [float(p.ref_xy[0]), float(p.ref_xy[1])]
	for p in all:
		if p.kind == "portal" and p.to == zone and p.has("arrive_xy"):
			return [float(p.arrive_xy[0]), float(p.arrive_xy[1]), float(p.get("arrive_yaw", 0.0))]
	return null


static func data(kind: String) -> Variant:
	## opengw-core/<kind>.json with every enabled module's <kind>.json merged on top (a table only modules ship, with no core file, starts empty).
	var cached = _cget(kind)
	if typeof(cached) == TYPE_STRING_NAME:  # not built yet
		var core := "res://opengw-core/%s.json" % kind
		var shipped := func(id): return module_dir(id) != "" and FileAccess.file_exists(module_dir(id).path_join(kind + ".json"))
		var v = JSON.parse_string(FileAccess.get_file_as_string(core)) if FileAccess.file_exists(core) else ({} if kind in ["preforged_foes", "skill_wire_fx"] else [])
		if kind == "items":  # MV-3, SW-1, WP-3: the sourced starters (items_sourced.json, patch rows over the core stand-ins); modules still win
			v = _merge(v, JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/items_sourced.json")))
			var have: Array = v.map(func(it): return it.id)
			for it in preload("res://weapons.gd").all():  # WP-1: real weapon items, every type and requirement (after the
				if not it.id in have:  # core and starters: first-of-a-type lookups still find those)
					v.append(it)
			for it in preload("res://armor_items.gd").all():  # AR-4: each profession's pieces at its highest basic armor
				if not it.id in have:
					v.append(it)
			for it in preload("res://offhands.gd").all():  # WP-7: real shields and focus items, every attribute and requirement
				if not it.id in have:
					v.append(it)
			for it in preload("res://mods.gd").components():  # WP-4b: upgrade components
				if not it.id in have:
					v.append(it)
			if not preload("res://mods.gd").SALVAGE_KIT.id in have:  # KT-1
				v.append(preload("res://mods.gd").SALVAGE_KIT.duplicate())
			if not preload("res://mods.gd").ID_KIT.id in have and not v.any(func(x): return x.get("name") == "Identification Kit"):  # IK-1
				v.append(preload("res://mods.gd").ID_KIT.duplicate())
		if kind == "constants":  # MV-6: values read from the client exe over the core's
			for c in v:
				if EXE_CONSTANTS.has(c.id):
					c.value = EXE_CONSTANTS[c.id]
		var owner := {}  # row id -> the module whose row stands, for the clash line
		for id in Game.mods:
			var d := module_dir(id)
			var path := d.path_join(kind + ".json")
			if d and FileAccess.file_exists(path):
				var over = JSON.parse_string(FileAccess.get_file_as_string(path))
				if over is Array and v is Array and not v.is_empty() and v[0] is Dictionary:  # a table of rows: a module's row that is no Dictionary with an id would abort every reader of the table
					var ok: Array = over.filter(func(r): return r is Dictionary and r.has("id"))
					if ok.size() < over.size():
						push_warning("opengw data: %s.json from module %s: %d row(s) skipped (no id)" % [kind, id, over.size() - ok.size()])
						over = ok
				if over is Array:
					for r in over:
						if r is Dictionary and r.has("id") and not r.get("_patch", false) and not r.get("_delete", false):
							if owner.has(r.id) and owner[r.id] != id:
								_clash(kind, str(r.id), owner[r.id], id)
							owner[r.id] = id
				v = _merge(v, over)
				print("opengw data: %s.json from module %s" % [kind, id])
		var mine = JSON.parse_string(FileAccess.get_file_as_string("user://weapon_grips.json")) if kind == "weapon_grips" and FileAccess.file_exists("user://weapon_grips.json") else null
		if mine is Dictionary: v.merge(mine, true)  # the dev verb grip's rows: whole rows over the core's, never in git (a test run sees them too)
		if kind == "items":
			_quest_items(v)  # QS-2: the quest module's reward items as engine items
		if kind == "skills":  # skills.json keeps no names (ids only): each row is named from the user's text
			for r in v:
				if not r.has("name"):
					var n := text("skills", r.id)
					r.name = n if n else skill_name(int(r.id))
		if kind in ["foes", "npcs", "items"]:  # foes, NPCs and the base armor keep no names (label + wiki page id): named from the player's cache
			for r in v:
				if r is Dictionary and not r.has("name"):
					r.name = row_name(r)
		cached = _cput(kind, v)
	return cached


static var clashes := {}  # "kind id" -> [first module, later module]: two modules' whole rows for one id (the later wins); `opengw check` lists them
static var _clash_logged := {}


static func _clash(kind: String, id: String, first: String, later: String) -> void:
	var key := "%s %s" % [kind, id]
	_lock.lock()  # (called from the data() builder, which may be on a worker)
	clashes[key] = [first, later]
	var logged: bool = _clash_logged.get(key) == later
	_clash_logged[key] = later
	_lock.unlock()
	if not logged:  # once per pair, not once per reload
		print("opengw data: %s.json row %s: module %s replaces module %s's" % [kind, id, later, first])


static func _quest_items(v: Array) -> void:
	## QS-2: a quest reward item {id, type, damage, dtype, energy, armor} takes an engine template of its kind (attack
	## interval, range, attribute: weapons.gd / offhands.gd at requirement 0) and its own numbers; named by kind and id (no
	## game names); its conditional mods are left out (GUESSES). A plain quest item {id} is a bag item named by its id.
	const KIND := {flatbow = "bow", bow = "bow", axe = "axe", sword = "sword", hammer = "hammer", staff = "caster", wand = "caster"}
	for it in v:
		if not (it is Dictionary) or it.has("slot") or it.has("name") and not it.has("type"):
			continue
		var t := String(it.get("type", "quest"))
		var tpl = null
		if KIND.has(t):
			var w: Array = preload("res://weapons.gd").all().filter(func(x): return x.weapon_type == KIND[t] and int(x.get("requirement", 0)) == 0)
			tpl = w[0] if w else null
		elif t in ["focus", "shield"]:
			var o: Array = preload("res://offhands.gd").all().filter(func(x): return String(x.get("offhand_type", "")) == t)
			tpl = o[0] if o else null
		if tpl != null:
			var keep: Dictionary = it.duplicate()
			it.merge(tpl, false)
			it.erase("random_drop")
			if keep.has("damage"):
				it.damage_min = int(keep.damage[0])
				it.damage_max = int(keep.damage[1])
			if keep.has("dtype"):
				it.damage_type = String(keep.dtype)
			if t == "staff":
				it.two_handed = true
		it.name = "%s %s" % ["Quest item" if tpl == null else "Reward %s" % t, it.id] if not it.has("name") else it.name


static func _merge(base, over):
	if base is Array and over is Array:
		var out: Array = base.duplicate(true)
		for r in over:
			var i := -1 if not (r is Dictionary and r.has("id")) else \
				out.find_custom(func(b): return b is Dictionary and b.get("id") == r.id)
			if i < 0:
				if not (r is Dictionary and r.get("_delete", false)):
					out.append(r)
			elif r.get("_delete", false):
				out.remove_at(i)
			elif r.get("_patch", false):
				out[i].merge(r, true)
				out[i].erase("_patch")
			else:
				out[i] = r
		return out
	if base is Dictionary and over is Dictionary:
		var out: Dictionary = base.duplicate(true)
		for k in over:
			out[k] = _merge(out[k], over[k]) if out.has(k) else over[k]
		return out
	return over


static func text(category: String, id) -> String:
	## A name from the user's own game files (TEXT.md): text_ids.json maps our id -> [text file id, index]; the string
	## comes from CACHE/text/<file id>.json (convert.gd convert_text). "" when unlinked or not converted.
	var link = data("text_ids").get(category, {}).get(str(id))
	if link == null:
		return ""
	var key := "text/%d" % lang_file(int(link[0]))
	var block = _cget(key)
	if typeof(block) == TYPE_STRING_NAME:
		var path := Game.cache.path_join(key + ".json")
		if not FileAccess.file_exists(path):
			return ""  # not converted (yet): read again next time
		block = _cput(key, JSON.parse_string(FileAccess.get_file_as_string(path)))
	if not (block is Array) or block[int(link[1])] == null:
		return ""
	return _clean(String(block[int(link[1])]))


static func text_id(tid: int, lang := -1) -> String:
	## A string by the game's own text id (block = id / 1024, record = id % 1024; TEXT.md), in Game.lang (or lang), or "".
	## Blocks 0-27: 185423 + 28 * language + block. Later blocks: text_blocks.json (TEXT.md §3b; the user's
	## language when its file is known, else English); a block not in it: "".
	var fid := lang_file(TEXT_BASE + tid / 1024, lang)
	if tid / 1024 >= TEXT_BLOCKS:
		var row = block_row(tid / 1024)
		if row == null:
			return ""
		var l: int = Game.lang if lang < 0 else lang
		fid = int(row[l]) if row[l] != null else int(row[0])
	var key := "text/%d" % fid
	var block = _cget(key)
	if typeof(block) == TYPE_STRING_NAME:  # a block that wasn't converted: no string (and no parse error)
		var path := Game.cache.path_join(key + ".json")
		block = _cput(key, JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null)
	return _clean(String(block[tid % 1024])) if block is Array and block[tid % 1024] != null else ""


static func block_row(b: int):
	## A later text block's files [language 0-9 or null] (TEXT.md §3b): opengw-core's text_blocks.json, else the row
	## the converter derived from a neighbour and checked (CACHE/text_blocks.json); null if neither has it.
	var row = data("text_blocks").get(str(b))
	return row if row != null else _ref("text_blocks").get(str(b))


static func derived_block_file(b: int) -> Array:
	## [English file, neighbour block or -1] of later block b by its neighbours in text_blocks.json: inside one group of
	## text files the English files of consecutive blocks are consecutive ids (TEXT.md §3b), so a block between two
	## listed blocks whose files are that far apart (neighbour -1), or right next to a listed one (that neighbour), is
	## the neighbour's file +/- the distance. [-1, -1] if neither.
	var core: Dictionary = data("text_blocks")
	var lo := -1
	var hi := -1
	for k in range(1, 4):
		if lo < 0 and core.has(str(b - k)):
			lo = b - k
		if hi < 0 and core.has(str(b + k)):
			hi = b + k
	var f := func(k: int) -> int: return int(core[str(k)][0])
	if lo >= 0 and hi >= 0 and f.call(hi) - f.call(lo) == hi - lo:
		return [f.call(lo) + b - lo, -1]
	if lo == b - 1:
		return [f.call(lo) + 1, lo]
	if hi == b + 1:
		return [f.call(hi) - 1, hi]
	return [-1, -1]


static func skill_name(id: int) -> String:
	## The skill's name from the user's text, or "Skill <id>" when it can't be read (an encrypted record, a block
	## whose file isn't known, or a sentence where a name should be: a drifted block). A module's own skill names itself.
	if id >= preload("res://skill_validate.gd").CUSTOM_MIN:
		return String(preload("res://skill_defs.gd").record(id).get("name", "Skill %d" % id))
	var s = _ref("skills").get(str(id))
	var n := text_id(int(s.name_text)) if s else ""
	if s and float(int(s.name_text) / 1024) in _ref("text_blocks").get("names_unreadable", []):
		return "Skill %d" % id  # a listed block whose skill-name records aren't names (the converter checked)
	return n if name_like(n) else "Skill %d" % id


static func name_like(s: String) -> bool:
	## Reads as a name in any language: not empty, short, no full stop at the end, no "[null]" or one-word all-capitals
	## placeholder (unused skills are called "REMOVE" in the user's text).
	return s != "" and s.length() <= 40 and not s.ends_with(".") and not (s.begins_with("[") and s.ends_with("]")) \
		and not (s.length() >= 4 and not " " in s and s == s.to_upper() and s != s.to_lower())


static func map_name(ref_map_id) -> String:
	## A map's name via the user's client exe map table (CACHE/maps.json name_text, MECHANICS.md §5), or "".
	var m = _ref("maps").get(str(int(ref_map_id)))
	return text_id(int(m.name_text)) if m else ""


static var names_path := "user://names.json"  # the name cache (a test points it at its own file)


static func row_name(r: Dictionary) -> String:
	## A foe, NPC or item row's name: the player's name cache (keyed by the row's wiki page id), else its role label.
	## Only foes carry a wiki id; NPCs and items are labels only until a live fetch exists.
	var names = _cget("_names")  # names_path: {wiki page id: {name, url}}, filled by install_names
	if typeof(names) == TYPE_STRING_NAME:
		names = _cput("_names", JSON.parse_string(FileAccess.get_file_as_string(names_path)) if FileAccess.file_exists(names_path) else {})
	var n = names.get(str(int(r.wiki))) if r.has("wiki") else null
	return String(n.name) if n else String(r.get("label", r.id))


static func install_names(dir: String) -> int:
	## The install step (--wiki=<dir>, a LOCAL wiki copy; no network): every page header holds wgTitle and wgArticleId. Writes
	## names_path for the rows that carry a wiki id (foes only: NPCs and items have none): the title without a "(...)" tag,
	## and the page's source URL (constants.json source_url_base + the id).
	var want := {}
	for r in data("foes"):
		if r is Dictionary and r.has("wiki"):
			want[str(int(r.wiki))] = true
	var out := {}
	var tx := RegEx.create_from_string('"wgTitle":("[^"]*")')
	var ix := RegEx.create_from_string('"wgArticleId":(\\d+)')
	for f in DirAccess.get_files_at(dir):
		var fa := FileAccess.open(dir.path_join(f), FileAccess.READ)
		var head := fa.get_buffer(4096).get_string_from_utf8() if fa else ""
		var t := tx.search(head)
		var i := ix.search(head)
		if t and i and want.has(i.get_string(1)):
			var title := String(JSON.parse_string(t.get_string(1)))
			out[i.get_string(1)] = {name = title.get_slice(" (", 0), url = String(value("source_url_base")) + i.get_string(1)}
	var fw := FileAccess.open(names_path, FileAccess.WRITE)
	fw.store_string(JSON.stringify(out))
	fw.close()
	_cache.erase("_names")  # (main thread: the next row_name reads the new file)
	_cache.erase("foes")
	return out.size()


static func zone_name(z: Dictionary) -> String:
	## A maps.json zone's name in the user's language (its client map id's name, else text_ids "maps"), else its id.
	var n := map_name(int(z.ref_map_id)) if z.get("ref_map_id") != null else ""
	n = n if n else text("maps", z.id)
	return n if n else String(z.id)


static func skill_families(id: int) -> Array:
	## The skill's two animation-family ids (client table +0x50, +0x54; 0 = none), from the converted cache.
	var s = _ref("skills").get(str(id))
	return [int(s.get("act1", 0)), int(s.get("act2", 0))] if s != null else []


static func _ref(name: String):
	## A client exe table converted into the cache (CACHE/<name>.json), parsed once it exists: before a fresh cache's
	## conversion writes it (an --explore map named at load) it's {} and not remembered, so a later call reads it.
	var d = _cget("ref_" + name)
	if typeof(d) == TYPE_STRING_NAME:
		var path := Game.cache.path_join(name + ".json")
		d = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		if not d is Dictionary:
			return {}
		d = _cput("ref_" + name, d)
	return d


static func attributes(profession: int) -> Array:
	## A profession's attributes from the client exe attribute table, primary first, as English names: the engine's
	## internal keys (rank("..."), Game.me.attrs). Read from the user's English text, never typed into our data.
	var out := []
	var attrs: Dictionary = _ref("attributes")
	for id in attrs:
		if int(attrs[id].profession) == profession:
			var n := text_id(int(attrs[id].name_text), 0)
			if attrs[id].primary:
				out.push_front(n)
			else:
				out.append(n)
	if out.is_empty():  # no client exe attribute table (archives only): opengw-core's hand-written list, if it has one
		for pr in data("professions"):
			if int(pr.get("ref_profession", 2 if pr.id == "ranger" else 0)) == profession:
				out = [pr.primary_attribute] + pr.attributes.filter(func(a): return a != pr.primary_attribute)
	return out


static func touch(id: int) -> bool:
	## TR-1: a touch skill (skill table +16 bit 1: skills.json special "touch"), used from touch range (formulas.json).
	var s = _ref("skills").get(str(id))
	return s is Dictionary and "touch" in s.get("special", [])


static func elite(id: int) -> bool:
	## EL-2: an elite skill (one per bar): the skill table's +16 bit 2 (skills.json special "elite"), else opengw-core's
	## own flag for a cache without it.
	var s = _ref("skills").get(str(id))
	if s is Dictionary and s.has("special"):
		return "elite" in s.special
	for c in data("skills"):
		if int(c.id) == id:
			return bool(c.get("elite", false))
	return false


const TABLE_ENERGY := {11: 15, 12: 25, 13: 40, 14: 60, 15: 90, 16: 135, 17: 200, 18: -1}  # WA-1: the skill table stores a 15 or 25 energy cost
# as 11 or 12 (93 and 27 skills match the wiki's costs only this way; 1, 3, 5 and 10 are literal); 13..18 are the client's 19-entry table (T5/98)


static func energy_of(code: int) -> int:
	## The energy cost a skill-table energy code stands for: the energy_code_<n> knob for a coded index, else the code itself.
	## A cost is never below 0 (A1: code 18's -1 stays in the table; a skill can't grant energy by its cost).
	if not TABLE_ENERGY.has(code):
		return maxi(code, 0)
	return maxi(int(knob("energy_code_%d" % code)), 0)


## Effects bar order: skill type -> sort group (OBSERVED: the client's type switch, same type numbering as the skill table's
## type field; unlisted types fx_group_unlisted = 14, unassigned, last). Knobs fx_group_<type>; fx_group_other (GUESSED 0: conditions, knockdown,
## penalties, i.e. entries with no skill; the client's handle groups 0..3 have no known equivalent here); fx_bar_reverse
## (GUESSED 0: which end draws first is not established).
static func fx_group(type: int) -> int:
	if type < 0:
		return int(knob("fx_group_other"))
	var id := "fx_group_%d" % type
	return int(knob(id if has_knob(id) else "fx_group_unlisted"))


static func file_skill(id: int) -> Dictionary:
	## A skill record built from the client exe skill table (MECHANICS.md §1) in opengw-core's field names, for skills
	## opengw-core doesn't describe; {} if unknown. Name in the user's language; attribute as the English internal key.
	var s = _ref("skills").get(str(id))
	if s == null:
		return {}
	var attr = _ref("attributes").get(str(int(s.attribute)))
	return {id = id, name = skill_name(id), profession = int(s.profession),  # "Skill <id>" when unreadable (as the creator)
		attribute = text_id(int(attr.name_text), 0) if attr else null, energy_cost = energy_of(int(s.energy)),  # WA-1 codes 11..18
		activation_time = float(s.activation) if float(s.activation) > 0.0 else null,
		recharge_time = int(s.recharge) if int(s.recharge) > 0 else null, duration = int(s.duration0),
		duration15 = int(s.duration15), type = int(s.type), generic = true, attribute_id = int(s.attribute),
		combo = int(s.get("combo", 0)), combo_req = int(s.get("combo_req", 0)), weapon_req = int(s.get("weapon_req", 0)),  # generic_skill.gd: approximate effects
		adrenaline = int(s.get("adrenaline", 0)), aftercast = float(s.get("aftercast", 0.0)),  # AC-1
		overcast = int(s.get("overcast", 0)),  # EX-1: max energy an exhaustion skill takes away (docs/RULES.md, skill table byte 52)
		elite = "elite" in s.get("special", []),  # EL-2
		sacrifice = int(s.get("sacrifice", 0)),  # HS-1: percent of maximum health the skill costs (docs/RULES.md, skill table byte 54)
		target_type = int(s.get("target", 0)),  # AB-1: the table's target byte (MECHANICS.md offset 49, inferred: 5 foe, 3 ally)  # AD-1: in the table's own points (player.gd adrenaline_points)
		scaling = [{r0 = float(s.scale0), r12 = float(s.scale0) + (float(s.scale15) - float(s.scale0)) * 12.0 / 15.0}],
		source = "the client exe skill table (file data)"}


static func skill_desc_tid(s) -> int:
	## TX-1: the text id of a skill record's own description: the client table's desc_text (convert.gd, skills part 4);
	## an older cache without it: name_text + 1 (right for all but 90 records, which read another skill's text).
	if not s is Dictionary:
		return -1
	return int(s.desc_text) if s.get("desc_text") != null else int(s.get("name_text", -2)) + 1


static func skill_description(id: int, rank := -1) -> String:
	## TT-2: the skill's description from the user's own text (its desc_text, TX-1), its numbers
	## filled in from the client exe table: %str1% the scale pair, %str2% the bonus pair, %str3% the duration pair, at
	## attribute rank `rank` (rounded as the tables are), or "a...b" (rank -1: the creator). "" when the text is not in
	## the user's files or not readable (a skill shown as "Skill <id>"), or holds a number the table doesn't give.
	var s = _ref("skills").get(str(id))
	if s == null or skill_name(id) == "Skill %d" % id:
		return ""
	var t := text_id(skill_desc_tid(s))
	for k in [["%str1%", "scale0", "scale15"], ["%str2%", "bonus0", "bonus15"], ["%str3%", "duration0", "duration15"]]:
		if k[0] in t:
			if s.get(k[1]) == null:  # a cache from before VERSION 50
				return ""
			var a := int(s[k[1]])
			var b := int(s[k[2]])
			t = t.replace(k[0], str(ceili(lerpf(a, b, rank / 15.0) - 0.5)) if rank >= 0 else (str(a) if a == b else "%d...%d" % [a, b]))
	t = t.replace("%%", "%")
	return "" if "%str" in t else t


static func attribute_info(name: String) -> Dictionary:
	## AT-1: {primary, desc} for an attribute by its English name (the engine's key): desc from the user's own text in
	## their language (the attribute table's desc_text), "" when not in their converted files.
	var attrs: Dictionary = _ref("attributes")
	for id in attrs:
		if text_id(int(attrs[id].name_text), 0) == name:
			return {primary = bool(attrs[id].primary), desc = text_id(int(attrs[id].desc_text)).replace("%%", "%")}
	return {primary = false, desc = ""}


static func profession_name(p: int) -> String:
	## Profession p's name in the user's language, or "" (callers show "Profession N"). Two lists in the user's text,
	## each a run of names followed by their one-letter abbreviations: 1-8 at text id 2058 + p ("(none)" at 2058, then
	## Warrior ... Ritualist; the block the attribute names share), 9-10 at 31539 + p (Paragon, Dervish; block 30).
	## Not 2040 + p: its block is never converted, and from 2048 on it reads another list ("W", "R" ...; build-qa).
	if p >= 1 and p <= 8:
		return text_id(2058 + p)
	if p == 9 or p == 10:
		return text_id(31539 + p)
	return ""


static func profession_label(p: int) -> String:
	## P8: profession p for display: its name; 0 the fixed text at profession_none_text_id; else "profession N".
	var n := text_id(int(value("profession_none_text_id", 3))) if p == 0 else profession_name(p)
	return n if n else ("No profession" if p == 0 else "profession %d" % p)


static func profession_abbr(p: int) -> String:
	## UI-L10: profession p's short form in the user's text ("" if none): 1-8 at 2049 + p (the run before the names),
	## 9-10 at 31544 + p (after Paragon, Dervish).
	if p >= 1 and p <= 8:
		return text_id(2049 + p)
	if p == 9 or p == 10:
		return text_id(31544 + p)
	return ""


static func profession_skills(p: int) -> Array:
	## Skill ids of profession p from the client exe skill table, first release (h0004 == 1: the first campaign's set; not campaign <= 1,
	## which adds later core skills and PvP copies), with a name and icon,
	## then the enabled modules' own skills (records in the custom id range, with a profession and a name, no icon).
	var out := []
	var all: Dictionary = _ref("skills")
	for id in all:
		var s: Dictionary = all[id]
		if int(s.profession) == p and (s.get("first_release", false) or p > 6) and int(s.icon) > 0 \
				and (p > 6 or text_id(int(s.name_text)) != ""):  # 7-10: names may sit in later text blocks
			out.append(int(id))
	for id in preload("res://skill_defs.gd").records():
		if id >= preload("res://skill_validate.gd").CUSTOM_MIN and int(preload("res://skill_defs.gd").record(id).profession) == p:
			out.append(id)
	return out


static func txt(v) -> String:
	## ST-1: String(v) for a record field that can be null or a number (String() accepts only string-like values in
	## Godot 4: a null attribute or an int profession crashed it): "" for null, the text otherwise.
	return "" if v == null else str(v)


static func attr_name(attr_id) -> String:
	## An attribute's name via the user's client exe attribute table (CACHE/attributes.json, MECHANICS.md §6), or "".
	var a = _ref("attributes").get(str(int(attr_id)))
	return text_id(int(a.name_text)) if a else ""


const TEXT_BASE := 185423  # TEXT.md §3: the original 28 blocks, language after language
const TEXT_BLOCKS := 28
const TEXT_LANGS := 10


static func lang_file(english_fid: int, lang := -1) -> int:
	## The text file holding an English file's block in Game.lang or lang (only the original blocks have per-language files).
	var b := english_fid - TEXT_BASE
	return TEXT_BASE + TEXT_BLOCKS * (Game.lang if lang < 0 else lang) + b if b >= 0 and b < TEXT_BLOCKS else english_fid


static func _clean(t: String) -> String:
	## Display form: drop a leading grammar tag ("[M]", "[PF]" ...) and the plural markup ("[s]" -> singular).
	var r := RegEx.create_from_string("^\\[[A-Z]{1,2}\\]|\\[[a-z]+\\]")
	return r.sub(t, "", true)


static func max_level() -> int:
	## LV-2: the top character level: the last progression row with a total_xp (later rows are foe-only), or the
	## max_level rule constant when a module sets a lower one.
	var lv: Array = data("progression").levels
	var top := 1
	while top + 1 < lv.size() and lv[top + 1].get("total_xp") != null:
		top += 1
	return clampi(int(value("max_level", top)), 1, top)


class KnobBus:
	signal changed(id: String)  # a knob write (modules/knobs) is announced here; a static class holds no signal itself
static var knob_bus := KnobBus.new()
static var overrides := kit.overrides  # modules/knobs fills these two (the same dictionaries the kit reads)
static var knob_ranges := kit.knob_ranges


static func load_knobs(path := "user://knobs.cfg") -> int:
	## The saved knob overrides (numbers, switches, text) into overrides, with or without the knobs module; how many.
	var cfg := ConfigFile.new()
	var n := 0
	if cfg.load(path) == OK:
		for id in cfg.get_section_keys("knobs"):
			var v = cfg.get_value("knobs", id)
			if v is int or v is float or v is bool or v is String:
				overrides[id] = v
				n += 1
	return n


static func _constant(id: String, default) -> Variant:
	var by_id = _cget("_constant_values")
	if typeof(by_id) == TYPE_STRING_NAME:  # id -> value, built once per load (reset() clears it with data()); the last row of an id wins (a module's over the core's)
		by_id = {}
		for c in data("constants"):
			by_id[c.id] = c.get("value")  # (a patch or id-only row has none)
		by_id = _cput("_constant_values", by_id)
	return by_id.get(id, default)


static func value(id: String, default = null) -> Variant:
	## A rule constant from constants.json (core or module), by id; modules/knobs overrides win.
	return kit.value(id, default)


static func _row(id: String) -> Dictionary:
	var by_id = _cget("_constant_rows")
	if typeof(by_id) == TYPE_STRING_NAME:  # id -> its row, built once per load (reset() clears it with data()); the last row of an id wins
		by_id = {}
		for c in data("constants"):
			by_id[c.id] = c
		by_id = _cput("_constant_rows", by_id)
	return by_id.get(id, {})


static func has_knob(id: String) -> bool:
	return _row(id).has("value")


static func knob(id: String) -> float:
	## A number from its constants.json row: the row's value (a module or /knobs override first), clamped to the row's
	## lo..hi (absent = unbounded). A row is required (the constants check refuses a read id with none).
	var r := _row(id)
	if not r.has("value"):
		push_error("opengw: knob %s has no constants.json row" % id)
		return 0.0
	return kit.knob(id, r.value, r.get("lo", -INF), r.get("hi", INF))


static func knob_min1(id: String) -> int:
	if not _row(id).has("value"):
		push_error("opengw: knob %s has no constants.json row" % id)
	return kit.knob_min1(id, int(_row(id).get("value", 1)))




static func range_in(name: String, default := 0.0) -> float:
	## A named distance from formulas.json "ranges" (game inches: casting, earshot_aggro, ...), else default; a knob
	## "range_<name>" (the knobs window can change it for every reader at once).
	for f in data("formulas").get("formulas", []):
		if f.get("id") == "ranges":
			default = float(f.get("values_inches", {}).get(name, default))
	return kit.knob("range_" + name, default, 0.0, 1000000.0)  # the one knob with a code default: a call site's, for names formulas.json lacks


static func foe_source(what: String, arg = null, default = null):
	return kit.ask("foe_source", [what, arg], default)  # the foes module: creature table, generated foe, arming a placed foe


static func dev_build() -> bool:
	return kit.ask("dev_build", [], false)  # the devmenu module answers true: dev builds only


static func feature(id: String) -> bool:
	return kit.feature(id)


static func authentic_line() -> String:
	## "Authentic (N unverified)" with no non-authentic module on, else the modules that make it modded.
	var off := modules().filter(func(m): return m.id in Game.mods and not m.get("authentic", false))
	var named := []  # a package stands for the modules it requires
	for m in off:
		if m.get("kind") == "package":
			named.append_array(m.get("requires", {}).keys())
	off = off.filter(func(m): return not m.id in named)
	if off:
		return "Modded: %s (not authentic)" % ", ".join(off.map(func(m): return m.get("name", m.id)))
	var n := 0
	var emu := 0
	for c in JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/constants.json")):
		n += int(c.status in ["guess", "gap"])
		emu += int(c.status == "emulator")
	return "Authentic (%d unverified, %d from an emulator)" % [n, emu] if emu else "Authentic (%d unverified)" % n
