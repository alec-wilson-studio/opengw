extends SceneTree
## The upgrades table check (opengw-core/upgrades.json, read by mods.gd): the six top-level tables exist with the right
## shape, and every field the code reads from a row is present with the right type. Headless:
##   godot --headless --audio-driver Dummy --path godot --script res://tests/upgrades_test.gd
## A bad fixture (a row with a field removed, a row with a field of the wrong type) must be refused (the last two checks).

const TABLES := {"BASE_MODS": TYPE_DICTIONARY, "PREFIX": TYPE_DICTIONARY, "SUFFIX": TYPE_DICTIONARY, "INSCRIPTION": TYPE_DICTIONARY, "BASE_LABELS": TYPE_DICTIONARY, "RANGES": TYPE_DICTIONARY}
const FIELD_TYPES := {"value": "number", "pen": "number", "short": "number", "health_pips": "number", "energy_pips": "number",
	"armor_attacking": "number", "energy": "number", "health": "number", "less": "number", "short_types": "strings",
	"damage_type": "string", "when": "string", "group": "string", "dtype": "string", "on_you": "string", "condition": "string",
	"attribute": "string", "self_too": "bool", "own_attribute": "bool"}  # every field the code reads from a BASE_MODS row
const REQUIRED := {"life_drain": ["value", "short", "short_types"], "armor_pen": ["value", "pen"], "dmg_less_armor": ["armor_attacking"],
	"dmg_less_energy": ["energy"], "armor_less_energy": ["energy"], "armor_less_health": ["health"], "received_chance": ["less"],
	"cond_less_bleeding": ["on_you"], "cond_bleeding": ["condition"]}  # the rows the code names by id
var _fails := 0


func _check(name: String, ok: bool) -> void:
	print("upgrades test: %s %s" % ["ok  " if ok else "FAIL", name])
	if not ok:
		_fails += 1


func _is(v, kind: String) -> bool:
	match kind:
		"number":
			return v is float or v is int
		"string":
			return v is String
		"bool":
			return v is bool
		"strings":
			return v is Array and v.all(func(s): return s is String)
	return false


func _ranges_ok(r) -> bool:
	if r is Dictionary:
		return r.values().all(func(x): return _ranges_ok(x))
	return r is Array and r.size() == 2 and r.all(func(n): return n is float or n is int)


func problems(t: Dictionary) -> Array:
	## What is wrong with the table: a missing table, a row that is not a dict, a field of the wrong type, a required field gone.
	var out := []
	for k in TABLES:
		if typeof(t.get(k)) != TABLES[k]:
			out.append("%s: missing or not a dict" % k)
	if not out.is_empty():
		return out
	for id in t.BASE_MODS:
		var m = t.BASE_MODS[id]
		if not m is Dictionary:
			out.append("BASE_MODS.%s: not a dict" % id)
			continue
		if not (m.has("value") or m.has("damage_type")):
			out.append("BASE_MODS.%s: neither value nor damage_type" % id)
		for f in m:
			if FIELD_TYPES.has(f) and not _is(m[f], FIELD_TYPES[f]):
				out.append("BASE_MODS.%s.%s: not a %s" % [id, f, FIELD_TYPES[f]])
	for id in REQUIRED:
		for f in REQUIRED[id]:
			if not t.BASE_MODS.get(id, {}).has(f):
				out.append("BASE_MODS.%s: no %s" % [id, f])
	for part in ["PREFIX", "SUFFIX", "INSCRIPTION"]:
		for id in t[part]:
			if not _is(t[part][id], "strings"):
				out.append("%s.%s: not a list of names" % [part, id])
	for id in t.BASE_LABELS:
		if not t.BASE_LABELS[id] is String:
			out.append("BASE_LABELS.%s: not a string" % id)
	for id in t.RANGES:
		if not _ranges_ok(t.RANGES[id]):
			out.append("RANGES.%s: not [min, max] (or a part dict of them)" % id)
	return out


func _init() -> void:
	var t = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/upgrades.json"))
	_check("the file parses to a dict", t is Dictionary)
	if t is Dictionary:
		var bad := problems(t)
		for b in bad:
			print("upgrades test: ", b)
		_check("%d rows, none refused" % t.BASE_MODS.size(), bad.is_empty())
		var f: Dictionary = t.duplicate(true)
		f.BASE_MODS.life_drain.erase("short")
		_check("fixture: a row with a field removed is refused", problems(f).any(func(p): return p == "BASE_MODS.life_drain: no short"))
		f = t.duplicate(true)
		f.BASE_MODS.armor_pen.pen = "0.20"
		_check("fixture: a field of the wrong type is refused", problems(f).any(func(p): return p.begins_with("BASE_MODS.armor_pen.pen")))
	print("upgrades test: %d failed" % _fails)
	quit(1 if _fails else 0)
