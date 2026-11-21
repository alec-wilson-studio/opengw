extends SceneTree
## The rule-key census: compares the rules block of every skills/records.json row (SkillDefs.rule) to desc_rules.gd and prints one
## "census key: desc N, file M, differ D" row per key (deep equality of the value the consumers read). An id with no rules block
## has none of that key, so a key desc_rules has and the rows lack (or the reverse) counts as differ.
## usage: --script res://tests/rules_dump.gd -- --cache=<dir>


func _init() -> void:
	var cache := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cache="):
			cache = a.trim_prefix("--cache=")
	preload("res://game.gd").cache = cache
	var Desc: GDScript = preload("res://desc_rules.gd")
	var Defs: GDScript = preload("res://skill_defs.gd")
	var ids: Array = preload("res://content.gd")._ref("skills").keys().map(func(i): return int(i))  # every skill of the data, not a count
	ids.sort()
	_lang_check(ids, Defs, Desc)
	for k in JSON.parse_string(FileAccess.get_file_as_string("res://skill_vocab.json")).rule_keys:
		var n := 0
		var m := 0
		var d := 0
		for id in ids:
			var r: Dictionary = Desc.rules(id)
			var f: Dictionary = Defs.rule(id)
			if r.has(k):
				n += 1
			if f.has(k):
				m += 1
			if r.has(k) != f.has(k) or (r.has(k) and not _same(Defs.rules(id)[k], r[k])):
				d += 1
		print("rules_dump: census %s: desc %d, file %d, differ %d" % [k, n, m, d])
	quit()


## Deep equality of two rule values (ints stay ints, nested keys match whether text or names).
static func _same(a, b) -> bool:
	if a is Dictionary and b is Dictionary:
		return a.size() == b.size() and a.keys().all(func(k): return b.has(k) and _same(a[k], b[k]))
	if a is Array and b is Array:
		return a.size() == b.size() and range(a.size()).all(func(i): return _same(a[i], b[i]))
	return typeof(a) == typeof(b) and a == b


## A text language other than English (Game.lang != 0): desc_rules gives no rules, the rule keys in the file still apply.
func _lang_check(ids: Array, Defs: GDScript, Desc: GDScript) -> void:
	var G: GDScript = preload("res://game.gd")
	G.lang = 1
	Desc._rules.clear()
	Defs.reset()
	var kept := 0
	var have := 0
	for id in ids:
		var f: Dictionary = Defs.rule(id)
		if f.is_empty():
			continue
		have += 1
		if f.keys().all(func(k): return Defs.rules(id).has(k)):
			kept += 1
	print("rules_dump: lang 1: %d of %d skills with rule keys keep them (their desc_rules: %d)" % [kept, have, ids.filter(func(i): return not Desc.rules(i).is_empty()).size()])
	G.lang = 0
	Desc._rules.clear()
	Defs.reset()
