extends SceneTree
## The conditions table check: opengw-core/conditions.json, read by effects.gd _t(). "defaults" has a row per condition with the
## fields the code reads, each of the right type; "one_at_a_time" maps the skill types 3, 19, 25 (strings in JSON) to a name.
## Headless:
##   godot --headless --audio-driver Dummy --path godot --script res://tests/conditions_test.gd
## Reads the file directly (no Content autoload). A bad fixture must be refused (the last checks).

const NEEDS := {  # condition id -> field -> type ("num", "bool", "str")
	"cracked_armor": {"armor": "num", "armor_floor": "num"}, "dazed": {"cast": "num", "hit_interrupts": "bool"},
	"weakness": {"attrs": "num"}, "deep_wound": {"max_health_loss_cap": "num"},
	"disease": {"spreads": "str", "fleshy": "bool"}, "poisoned": {"fleshy": "bool"}, "bleeding": {"fleshy": "bool"}}
const SKILL_TYPES := [3, 19, 25]  # ON-1: stance, preparation, weapon spell

var _fails := 0


func _check(name: String, ok: bool) -> void:
	print("conditions test: %s %s" % ["ok  " if ok else "FAIL", name])
	if not ok:
		_fails += 1


func _is(v, kind: String) -> bool:
	match kind:
		"num":
			return v is float or v is int
		"bool":
			return v is bool
	return v is String


func problems(defaults: Dictionary, one: Dictionary) -> Array:
	## What is wrong with the table: a condition with no row, a field missing or of the wrong type, a skill type with no
	## name, a one_at_a_time key that is not a skill type, a name that is not a string.
	var out := []
	for id in NEEDS:
		if not (defaults.get(id) is Dictionary):
			out.append("%s: no row" % id)
			continue
		for f in NEEDS[id]:
			if not _is(defaults[id].get(f), NEEDS[id][f]):
				out.append("%s.%s: missing or not %s" % [id, f, NEEDS[id][f]])
	for t in SKILL_TYPES:
		if not one.has(str(t)):
			out.append("one_at_a_time %d: no name" % t)
	for k in one:
		if not (k is String and k.is_valid_int()):
			out.append("one_at_a_time %s: not a skill type" % k)
		elif not (one[k] is String):
			out.append("one_at_a_time %s: name is not a string" % k)
	return out


func _init() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://opengw-core/conditions.json"))
	var parsed: bool = d is Dictionary and d.get("defaults") is Dictionary and d.get("one_at_a_time") is Dictionary
	_check("conditions.json parses: defaults and one_at_a_time", parsed)
	if parsed:
		var bad := problems(d.defaults, d.one_at_a_time)
		for b in bad:
			print("conditions test: ", b)
		_check("every condition field the code reads is present, of its type", bad.is_empty())
	var fixture := {"cracked_armor": {"armor": -20, "armor_floor": 60}, "dazed": {"cast": "2.0"}, "weakness": {"attrs": -1},
		"deep_wound": {"max_health_loss_cap": 100}, "disease": {"spreads": "adjacent", "fleshy": true}, "poisoned": {"fleshy": true},
		"bleeding": {"fleshy": true}}
	var refused := problems(fixture, {"3": "stance", "19": "preparation", "25": "weapon spell"})
	_check("fixture: a field of the wrong type is refused", refused.has("dazed.cast: missing or not num"))
	_check("fixture: a field removed is refused", refused.has("dazed.hit_interrupts: missing or not bool"))
	var refused_one := problems(fixture, {"3": "stance", "19": "preparation", "x": "bad", "25": 7})
	_check("fixture: a non-skill-type key and a non-string name are refused", refused_one.has("one_at_a_time x: not a skill type") and refused_one.has("one_at_a_time 25: name is not a string"))
	print("conditions test: %d failed" % _fails)
	quit(1 if _fails else 0)
