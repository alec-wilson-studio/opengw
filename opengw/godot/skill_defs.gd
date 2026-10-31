extends RefCounted
## Loads the skill rows (res://skills/*.json, then each enabled module's res://modules/<id>/skills.json; a later row replaces an
## earlier one with its id). A row is {id, run: rules | effects | script, rules?: {...}}: run names who casts it (rules: generic_skill
## from the rule keys, effects: skill_run from the row's effects, script: res://skills/s<id>.gd, skill_script.gd) and the optional
## rules block holds the rule keys every consumer reads through rules(id). Each row is checked by skill_validate.gd when it is read;
## a refused one is skipped with a warning. Read once, on first use; reset() drops them (Content.reset calls it).

static var _records := {}  # id -> the row of an effects skill or a module's own skill
static var _run := {}  # id -> the row's run
static var _scripts := {}  # id -> the script object, or null (no script)
static var _loaded := false
static var _rules := {}  # id (text) -> the rules block of the row
static var _merged := {}  # id -> rules(id)


## The record files to read: the built-in ones, then each enabled module's (built-in or user module), in Game.mods order.
static func record_files() -> Array:
	var out := []
	var d := DirAccess.open("res://skills")
	if d != null:
		for f in d.get_files():
			if f.ends_with(".json"):
				out.append("res://skills/%s" % f)
	for id in preload("res://game.gd").mods:  # res://modules or user://modules (a /mod module is in the user's folder)
		var md: String = preload("res://content.gd").module_dir(id)
		var f := md.path_join("skills.json") if md != "" else ""
		if f != "" and FileAccess.file_exists(f):
			out.append(f)
	return out


## Every effects row and every module-own skill row, by id (loaded once).
static func records() -> Dictionary:
	if not _loaded:
		_loaded = true
		var check: GDScript = preload("res://skill_validate.gd")
		for f in record_files():
			var list = JSON.parse_string(FileAccess.get_file_as_string(f))
			if not list is Array:
				push_warning("skill_defs: %s is not a list of records" % f)
				continue
			for rec in list:
				if rec is Dictionary and not rec.has("run") and int(rec.get("id", 0)) >= check.CUSTOM_MIN and (rec.has("effects") or rec.has("hooks")):
					rec.run = "effects"  # a module row written before rows named their run: it can only be an effects row
				var errs: PackedStringArray = check.check(rec, PackedStringArray(), f.get_base_dir())
				if errs.is_empty():
					var id := int(rec.id)
					_run[id] = rec.run
					_records.erase(id)
					if rec.run == "effects" or id >= check.CUSTOM_MIN:  # a module's own skill is its row (skills.gd skill(id) reads its table fields)
						_records[id] = rec
					if rec.has("rules"):
						_rules[str(id)] = _ints(rec.rules)
				else:
					push_warning("skill_defs: %s record %s refused: %s" % [f, str(rec.get("id", "?")), "; ".join(errs)])
	return _records


## The record of skill id, or {} when it has none.
static func record(id: int) -> Dictionary:
	return records().get(id, {})


static func has_record(id: int) -> bool:
	return records().has(id)


## The rules block of skill id's row (keys per skill_vocab.json rule_keys), or {} for a skill with none. Whole numbers read back as ints. Not a record: it never runs a cast.
static func rule(id: int) -> Dictionary:
	records()
	return _rules.get(str(id), {})


## How many rows were accepted (every run), for the check that no row was refused.
static func row_count() -> int:
	records()
	return _run.size()


## Who casts skill id: "rules", "effects" or "script"; "" for a skill with no row.
static func run(id: int) -> String:
	records()
	return _run.get(id, "")


## Every run-time rule of skill id, as the consumers read it: the keys of skill_vocab.json rule_keys from the row's rules block (any text
## language), every other key from desc_rules.gd (English text only, Game.lang 0). A key moves to data by joining rule_keys.
static func rules(id: int) -> Dictionary:
	if not _merged.has(id):
		var keys: Dictionary = preload("res://skill_validate.gd").vocab().rule_keys
		var d: Dictionary = preload("res://desc_rules.gd").rules(id)
		var f := rule(id)
		var m := {}
		for k in d:  # desc_rules' order, so a loop over the keys reads as before
			if not keys.has(k):
				m[k] = d[k]
			elif f.has(k):
				m[k] = f[k]
		m.merge(f)
		preload("res://desc_rules.gd")._apply_override(id, m)
		_merged[id] = m
	return _merged[id]


static func _ints(v):
	if v is Dictionary:
		for k in v:
			v[k] = _ints(v[k])
	elif v is Array:
		for i in v.size():
			v[i] = _ints(v[i])
	elif v is float and v == floorf(v):
		return int(v)
	return v


## Where skill id's script lives: res://skills/s<id>.gd, or for a module's own id (CUSTOM_MIN up) the skills/s<id>.gd of the
## last enabled module with code: true that ships one.
static func script_path(id: int) -> String:
	if id >= preload("res://skill_validate.gd").CUSTOM_MIN:
		for m in preload("res://game.gd").mods:
			var p: String = preload("res://content.gd").module_dir(m).path_join("skills/s%d.gd" % id)
			if preload("res://content.gd").manifest(m).get("code", false) and ResourceLoader.exists(p):
				return p
	return "res://skills/s%d.gd" % id


## The script of a run: script skill id (script_path), loaded once and cached. -> the script object, or null.
static func script(id: int):
	if not _scripts.has(id):
		var s = null
		if run(id) == "script":
			s = load(script_path(id)).new()
			s.id = id
		_scripts[id] = s
	return _scripts[id]


## Whether skill id's script declares that it rides the next arrow (a bow attack). -> true or false.
static func bow_ride(id: int) -> bool:
	var s = script(id)
	return s != null and s.has_method("bow_ride") and s.bow_ride()


## Whether skill id runs from its effects or a script of its own (not the rule keys). -> true or false.
static func has(id: int) -> bool:
	return run(id) in ["effects", "script"]


## A landed hit of attack id (player.gd's hit branch only): its record's on_hit effects; nothing for a skill without one.
static func land(id: int, caster, target, rank: int) -> void:
	if has_record(id):
		preload("res://skill_run.gd").land(record(id), caster, target, rank)


## True when the record's on_hit effects carry the skill's "if this attack hits" condition (generic_skill's old path leaves it).
static func lands_on_hit(id: int) -> bool:
	return has_record(id) and record(id).has("on_hit")


## Casts skill id by its row's run, from caster on target at attribute rank rank. -> false for a rules skill (generic_skill's clause paths run it).
static func cast(id: int, caster, target, rank: int) -> bool:
	match run(id):
		"effects":
			preload("res://skill_run.gd").cast(record(id), caster, target, rank)
			return true
		"script":
			script(id).cast(caster, target, rank)
			return true
	return false


## party_ai.gd's use rule for skill id from its record (or script), "" for the generic kind's.
static func ai_tag(id: int) -> String:
	var s = script(id)
	return s.ai_tag if s != null else str(record(id).get("ai", ""))


## An attack skill's shot starts (player.gd _shoot): its script may set the shot's numbers in atk (bonus, arrows, hit_mult).
static func attack_start(id: int, caster, atk: Dictionary) -> void:
	var s = script(id)
	if s != null and s.has_method("attack_start"):
		s.attack_start(caster, atk)


## Why skill id cannot start for p now (player.gd use_skill: its script's refusal), "" when it can. -> [log line, notice] or [].
static func refusal(id: int, p) -> Array:
	var s = script(id)
	return s.refusal(p) if s != null and s.has_method("refusal") else []


## The skill starts its cast (player.gd use_skill, after every check): its script may react (skill 411 angers its animal).
static func started(id: int, p, foe) -> void:
	var s = script(id)
	if s != null and s.has_method("started"):
		s.started(p, foe)


## The reach factor an attack skill's script gives its shot (player.gd: the walk-in range). 1.0 when it has none.
static func attack_reach(id: int) -> float:
	var s = script(id)
	return s.reach_mult() if s != null and s.has_method("reach_mult") else 1.0


## Drops the loaded records and scripts (Content.reset: a module change takes effect at the next read).
static func reset() -> void:
	_records.clear()
	_scripts.clear()
	_loaded = false
	_rules.clear()
	_run.clear()
	_merged.clear()
