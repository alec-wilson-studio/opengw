extends SceneTree
## The projectile flight table check: opengw-core/projectiles.json, read by skills.gd _t(). Every key is a skill id (a
## string in JSON) and every value a number of seconds, 0 or more (0: it lands at once). The learnable projectile spells
## the code had are all present; Lightning Javelin (230) is the staff's 0.56 s (RULES.md). Headless:
##   godot --headless --audio-driver Dummy --path godot --script res://tests/projectiles_test.gd
## Reads the file directly (no Content autoload). A bad fixture must be refused (the last checks).

const IDS := [171, 172, 186, 193, 194, 213, 214, 229, 230, 237, 571, 824, 858, 1038, 1082, 1130, 1369, 1374, 1661]

var _fails := 0


func _check(name: String, ok: bool) -> void:
	print("projectiles test: %s %s" % ["ok  " if ok else "FAIL", name])
	if not ok:
		_fails += 1


func problems(table: Dictionary) -> Array:
	## What is wrong with the table: a spell id with no entry, a key that is not a skill id, a value that is not a number
	## or is below 0.
	var out := []
	for id in IDS:
		if not table.has(str(id)):
			out.append("%d: no entry" % id)
	for k in table:
		if not (k is String and k.is_valid_int()):
			out.append("%s: not a skill id" % k)
		var v = table[k]
		if not (v is float or v is int) or v < 0:
			out.append("%s: flight %s is not a number of seconds 0 or more" % [k, v])
	return out


func _init() -> void:
	var t = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/projectiles.json"))
	var parsed: bool = t is Dictionary
	_check("projectiles.json parses to an object", parsed)
	if parsed:
		var bad := problems(t)
		for b in bad:
			print("projectiles test: ", b)
		_check("every spell has an entry; every key and value is valid", bad.is_empty())
		_check("Lightning Javelin is the staff's 0.56 s", is_equal_approx(float(t.get("230", -1.0)), 0.56))
	var refused := problems({"230": "0.56", "abc": 0.0, "171": -1.0})
	_check("fixture: a value that is a string is refused", refused.has("230: flight 0.56 is not a number of seconds 0 or more"))
	_check("fixture: a key that is not a skill id is refused", refused.has("abc: not a skill id"))
	_check("fixture: a negative flight is refused", refused.any(func(p): return p.begins_with("171: flight")))
	print("projectiles test: %d failed" % _fails)
	quit(1 if _fails else 0)
