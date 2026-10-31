extends RefCounted
## CP1a static skill-record check (docs/SKILL-SCRIPTING.md section 3). A record is pure data: check() tests its shape, its
## tokens against skill_vocab.json and its numbers against the value rules, without running it and without client data.
## Run headless by `opengw skill validate` / `opengw check`; the module loader calls check() too, so a /mod record
## that names a verb, event, gate or token outside the vocabulary is refused before it runs.

const VOCAB_PATH := "res://skill_vocab.json"
const RECORD_KEYS := ["id", "run", "rules", "effects", "hooks", "end", "on_hit", "ai", "source", "no_hit", "recharge", "visual", "sound"]
## The skill-table fields a record may carry (the core skills.json fields a bar and the skill list read). A module's own skill
## (id >= CUSTOM_MIN) must carry name, profession, energy_cost and recharge_time; the client table ends at 3494.
const TABLE_KEYS := ["name", "profession", "attribute", "type", "energy_cost", "adrenaline_cost", "activation_time", "recharge_time", "upkeep", "elite", "used_by", "m1a"]
const RUNS := ["rules", "effects", "script"]
const CUSTOM_MIN := 9000
const EFFECT_KEYS := ["do", "from", "to", "when"]
const HOOK_KEYS := ["on", "on_whom", "for", "count", "when", "do"]
const VALUE_KEYS := ["pair", "pair_pct", "flat", "pct", "percent", "per", "rank", "const", "mult"]

static var _vocab := {}


## The vocabulary (skill_vocab.json), read once.
static func vocab() -> Dictionary:
	if _vocab.is_empty():
		_vocab = JSON.parse_string(FileAccess.get_file_as_string(VOCAB_PATH))
	return _vocab


## A row's run: exactly one of RUNS; effects needs effects or hooks (and a rules skill or script none), a script needs its
## res://skills/s<id>.gd, a rules skill needs a rules block; the rules block's keys and values fit skill_vocab.json rule_keys.
static func _run(rec: Dictionary, errs: PackedStringArray, dir := "") -> void:
	var run = rec.get("run")
	if not run in RUNS:
		errs.append("run must be one of %s" % [RUNS])
		return
	var body := rec.keys().filter(func(k): return k in ["effects", "hooks", "end", "on_hit"])
	if run == "effects" and not rec.has("effects") and not rec.has("hooks"):
		errs.append("run effects needs effects or hooks")
	elif run != "effects" and not body.is_empty():
		errs.append("run %s has no %s" % [run, body[0]])
	if run == "script":
		var sid := int(rec.get("id", 0))
		if sid < CUSTOM_MIN and not ResourceLoader.exists("res://skills/s%d.gd" % sid):
			errs.append("run script needs res://skills/s%d.gd" % sid)
		elif sid >= CUSTOM_MIN and not FileAccess.file_exists(dir.path_join("skills/s%d.gd" % sid)):
			errs.append("run script needs skills/s%d.gd in the module" % sid)
		elif sid >= CUSTOM_MIN and not (JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("module.json"))) as Dictionary).get("code", false):
			errs.append("a script skill needs \"code\": true in module.json")
	if run == "rules" and not rec.has("rules"):
		errs.append("run rules needs a rules block")
	var rules = rec.get("rules", {})
	if not rules is Dictionary:
		errs.append("rules must be an object")
		return
	for k in rules:
		if not vocab().rule_keys.has(k):
			errs.append("rules key %s not in rule_keys" % k)
		else:
			for e in shape_errors(rules[k], vocab().rule_keys[k]):
				errs.append("rules %s %s" % [k, e])


## The problems with record rec (an empty array when it passes). Appends to errs.
static func check(rec, errs := PackedStringArray(), dir := "") -> PackedStringArray:
	var v := vocab()
	if not rec is Dictionary:
		errs.append("record is not an object")
		return errs
	for k in rec.keys():
		if not (k in RECORD_KEYS or k in TABLE_KEYS):
			errs.append("unknown key %s" % k)
	if not _int_ok(rec.get("id")):
		errs.append("id must be an integer")
	elif int(rec.id) >= CUSTOM_MIN:
		_custom_table(rec, errs)
	_run(rec, errs, dir)
	if rec.has("recharge") and not str(rec.recharge) in v.recharges:  # MO-4 (call 7): disabled until a morale boost clears it
		errs.append("recharge %s not in the vocabulary" % str(rec.recharge))
	for e in _items(rec.get("effects", []), "effects", errs):
		_effect(e, false, "effects", v, errs)
	var hooks := _items(rec.get("hooks", []), "hooks", errs)
	if hooks.size() > int(v.max_hooks):
		errs.append("more than %d hooks" % int(v.max_hooks))
	for h in hooks:
		_hook(h, v, errs)
	for e in _items(rec.get("end", []), "end", errs):
		_effect(e, true, "end", v, errs)
	for e in _items(rec.get("on_hit", []), "on_hit", errs):  # the landed hit's effects (skill_run.land), as effects
		_effect(e, false, "on_hit", v, errs)
	if _int_ok(rec.get("id")):
		_stats(rec, int(rec.id), v, errs)
	if rec.has("ai") and not (rec.ai is String and rec.ai in v.ai_tags):
		errs.append("unknown ai tag %s" % str(rec.ai))
	if rec.has("source") and not (rec.source is String and rec.source in v.sources):
		errs.append("unknown source %s (a token from the vocabulary, not text)" % str(rec.source))
	if rec.has("no_hit") and not rec.no_hit is bool:
		errs.append("no_hit must be true or absent")
	if rec.has("visual") and not _visual_ok(rec.visual, v):  # GS-1: a simple shape the engine draws, from the vocabulary
		errs.append("visual must be {kind, color, shape} from the vocabulary")
	if rec.has("sound") and not (rec.sound is String and rec.sound in v.sound_roles):  # GS-1: a sound role, played at effect_start
		errs.append("sound %s is not a sound role in the vocabulary" % str(rec.sound))
	return errs


static func _visual_ok(vis, v: Dictionary) -> bool:
	## GS-1: {kind, color, shape}, each a token of its list (no other keys).
	if not vis is Dictionary:
		return false
	for k in vis.keys():
		if not k in ["kind", "color", "shape"]:
			return false
	return str(vis.get("kind", "")) in v.visual_kinds and str(vis.get("color", "")) in v.visual_colors and str(vis.get("shape", "")) in v.visual_shapes


## A module's own skill (its id is in the custom range): the table fields a bar and the skill list need.
static func _custom_table(rec: Dictionary, errs: PackedStringArray) -> void:
	var n = rec.get("name")
	if not (n is String and n.strip_edges() != "" and n.length() <= 40):
		errs.append("custom skill needs a name (1 to 40 characters)")
	var p = rec.get("profession")
	if not (_int_ok(p) and int(p) >= 1 and int(p) <= 10):
		errs.append("custom skill needs a profession (1 to 10)")
	var ec = rec.get("energy_cost")
	if not (_int_ok(ec) and int(ec) >= 0 and int(ec) <= 50):
		errs.append("custom skill needs energy_cost (0 to 50)")
	var rt = rec.get("recharge_time")
	if not ((rt is float or rt is int) and rt >= 0 and rt <= 60):
		errs.append("custom skill needs recharge_time (0 to 60 seconds)")


## Every stat effect in the record (at any depth: effects, hooks, end, each): a stat from skill_vocab.json stats, one of mult or
## add with the factor inside the stat's range, a duration, and for a custom_only stat a custom skill (id >= CUSTOM_MIN).
static func _stats(node, id: int, v: Dictionary, errs: PackedStringArray) -> void:
	if node is Array:
		for x in node:
			_stats(x, id, v, errs)
	elif node is Dictionary:
		if node.get("do") is String and node.do == "stat":
			_stat(node, id, v, errs)
		for k in node:
			_stats(node[k], id, v, errs)


static func _stat(e: Dictionary, id: int, v: Dictionary, errs: PackedStringArray) -> void:
	var spec = v.stats.get(e.get("stat"))
	if not spec is Dictionary:
		return  # the token itself is reported by _arg
	if spec.custom_only and id < CUSTOM_MIN:
		errs.append("stat %s is for custom skills only (id %d)" % [e.stat, id])
	if e.has("mult") == e.has("add"):
		errs.append("stat %s needs exactly one of mult or add" % e.stat)
		return
	var raw = e.get("mult") if e.has("mult") else e.get("add")
	if not (raw is float or raw is int):
		return  # reported by _arg
	var factor := float(raw) if e.has("mult") else 1.0 + float(raw)
	if factor < spec["min"] or factor > spec["max"]:
		errs.append("stat %s factor %s out of range %s..%s" % [e.stat, str(factor), str(spec["min"]), str(spec["max"])])
	if not e.has("duration"):
		errs.append("stat %s needs duration" % e.stat)
		return
	var secs = e.duration.get("flat") if e.duration is Dictionary else e.duration
	if (secs is float or secs is int) and secs > v.stat_max_secs:
		errs.append("stat %s duration %s s over the %d s max" % [e.stat, str(secs), int(v.stat_max_secs)])


## The items of a list-valued field, or [] with an error when it is not a list.
static func _items(val, where: String, errs: PackedStringArray) -> Array:
	if val is Array:
		return val
	errs.append("%s must be a list" % where)
	return []


static func _int_ok(x) -> bool:
	return (x is int or x is float) and x == floorf(x)


static func _hook(h, v: Dictionary, errs: PackedStringArray) -> void:
	if not h is Dictionary:
		errs.append("hook is not an object")
		return
	for k in h.keys():
		if not k in HOOK_KEYS:
			errs.append("hook: unknown key %s" % k)
	if not (h.get("on") is String and h.on in v.events):
		errs.append("hook: unknown event %s" % str(h.get("on")))
	if h.has("on_whom"):
		_selector(h.on_whom, true, v, errs)
	if not h.has("for"):
		errs.append("hook needs for (a lifetime or until_used): no cleanup path")
	elif not (h["for"] is String and h["for"] == "until_used"):
		_value(h["for"], v, errs)
	if h.has("count") and not (_int_ok(h.count) and _in_range(h.count, "count", v)):
		errs.append("hook count must be an integer from %s" % str(v.ranges.count))
	for g in _items(h.get("when", []), "hook when", errs):
		_gate(g, v, errs)
	var dos := _items(h.get("do", []), "hook do", errs)
	if dos.is_empty():
		errs.append("hook needs do")
	for e in dos:
		_effect(e, true, "hook", v, errs)


static func _effect(e, full_selectors: bool, where: String, v: Dictionary, errs: PackedStringArray) -> void:
	if not e is Dictionary:
		errs.append("%s: effect is not an object" % where)
		return
	var verb = e.get("do")
	if not (verb is String and v.verbs.has(verb)):
		errs.append("%s: unknown verb %s" % [where, str(verb)])
		return
	var spec: Dictionary = v.verbs[verb]
	for k in e.keys():
		if k == "do" or k in EFFECT_KEYS:
			continue
		if not spec.args.has(k):
			errs.append("%s %s: unknown argument %s" % [where, verb, k])
			continue
		_arg(e[k], str(spec.args[k]), v, errs, "%s %s.%s" % [where, verb, k])
	if verb == "each":
		if where.contains("each"):
			errs.append("%s: each inside each is not allowed" % where)
		if not (e.has("who") and e.has("effects")):
			errs.append("%s each: needs who and effects" % where)
	if spec.get("needs_from", false) and not e.has("from"):
		errs.append("%s %s: needs from" % [where, verb])
	if e.has("from"):
		_selector(e.from, full_selectors, v, errs)
	if e.has("to"):
		_selector(e.to, full_selectors, v, errs)
	for g in _items(e.get("when", []), "%s when" % where, errs):
		_gate(g, v, errs)


static func _arg(val, typ: String, v: Dictionary, errs: PackedStringArray, where: String) -> void:
	match typ:
		"value", "secs":
			_value(val, v, errs)
		"int":
			if not _int_ok(val):
				errs.append("%s: must be an integer" % where)
		"number":
			if not (val is float or val is int):
				errs.append("%s: must be a number" % where)
		"bool":
			if not val is bool:
				errs.append("%s: must be true or false" % where)
		"kind":
			if not _kind_ok(val, v):
				errs.append("%s: unknown buff kind %s" % [where, str(val)])
		"condition":
			if not (val is String and val in v.conditions):
				errs.append("%s: unknown condition %s" % [where, str(val)])
		"values":
			for x in _items(val, where, errs):
				_value(x, v, errs)
		"effects":
			var list := _items(val, where, errs)
			if list.size() > int(v.each_max):
				errs.append("%s: more than %d effects" % [where, int(v.each_max)])
			for x in list:
				_effect(x, false, where + " each", v, errs)
		"token:this":
			if not (val is String and val == "this"):
				errs.append("%s: must be this" % where)
		_:
			var name := typ.trim_prefix("token:")
			var allowed = v.get(name)
			var ok: bool = (allowed is Dictionary and val is String and allowed.has(val)) or (allowed is Array and val in allowed)
			if not ok:
				errs.append("%s: unknown token %s" % [where, str(val)])


static func _kind_ok(val, v: Dictionary) -> bool:
	if not val is String:
		return false
	if val in v.kinds:
		return true
	for p in v.kind_prefixes:
		if val.begins_with(p) and _token_ok(val.trim_prefix(p)):
			return true
	return false


## A token: 1 to 24 lowercase letters, digits or underscores. Anything with a space, a capital or punctuation is text.
static func _token_ok(s: String) -> bool:
	return RegEx.create_from_string("^[a-z0-9_]{1,24}$").search(s) != null


## A value: exactly one of VALUE_KEYS. flat and pct are bounded by the vocabulary's ranges; pair, const, rank and per are not.
static func _value(val, v: Dictionary, errs: PackedStringArray) -> void:
	if not val is Dictionary:
		errs.append("value must be an object")
		return
	var kind := ""
	var values := 0
	for k in val.keys():
		if k in VALUE_KEYS:
			kind = k
			values += 1
		elif not (k == "of" and (val.has("pct") or val.has("mult"))):
			errs.append("value: unknown key %s" % k)
	if values > 1:
		errs.append("value: more than one value key")
	match kind:
		"pair":
			if not (_int_ok(val.pair) and _pair_ok(int(val.pair), v)):
				errs.append("value: pair must be one of %s" % str(v.pairs))
		"pair_pct":  # a pair read as a percent (the value / 100, as the old path did for block and reduce_pct)
			if not (_int_ok(val.pair_pct) and _pair_ok(int(val.pair_pct), v)):
				errs.append("value: pair_pct must be one of %s" % str(v.pairs))
		"mult":  # a Value times a number (of: the Value; 27 splash: 75% of the target's damage)
			if not (val.mult is float or val.mult is int) or not val.has("of"):
				errs.append("value: mult needs a number and an of value")
			else:
				_value(val.of, v, errs)
		"flat":
			if not val.flat is float and not val.flat is int:
				errs.append("value: flat must be a number")
			elif not _in_range(val.flat, "flat", v):
				errs.append("value: flat %s out of range" % str(val.flat))
		"pct":
			if not val.pct is float and not val.pct is int:
				errs.append("value: pct must be a number")
			elif not _in_range(val.pct, "pct", v):
				errs.append("value: pct %s out of range" % str(val.pct))
			if val.has("of") and not val.of in v.pct_of:
				errs.append("value: unknown pct base %s" % str(val.of))
		"percent":  # a percent amount, read as n/100 (the buff verb takes a fraction)
			if not val.percent is float and not val.percent is int:
				errs.append("value: percent must be a number")
			elif not _in_range(val.percent, "percent", v):
				errs.append("value: percent %s out of range" % str(val.percent))
		"per":
			if not (val.per is Dictionary and val.per.get("count") in v.counters):
				errs.append("value: per needs a known counter")
		"rank":
			if not (val.rank is Array and val.rank.size() == 2):
				errs.append("value: rank needs [lo, hi]")
		"const":
			if not (val.const is String and preload("res://content.gd").has_knob(val.const)):
				errs.append("value: unknown constant %s" % str(val.const))
		_:
			errs.append("value: needs one of %s" % str(VALUE_KEYS))


static func _in_range(x, name: String, v: Dictionary) -> bool:
	var r: Array = v.ranges[name]
	return x >= r[0] and x <= r[1]


## Whether n is one of the vocabulary's pair numbers (JSON numbers read as floats, so compare by value).
static func _pair_ok(n: int, v: Dictionary) -> bool:
	for p in v.pairs:
		if int(p) == n:
			return true
	return false


static func _selector(s, full: bool, v: Dictionary, errs: PackedStringArray) -> void:
	var list: Array = v.selectors if full else v.selectors_cast_only
	if not (s is String and s in list):
		errs.append("selector %s is not valid here" % str(s))


static func _gate(g, v: Dictionary, errs: PackedStringArray) -> void:
	if not g is Array or g.is_empty():
		errs.append("gate must be a non-empty list")
		return
	var name = g[0]
	if name is String and name == "not":
		var inner: Array = g.slice(1) if not (g.size() == 2 and g[1] is Array) else g[1]
		_gate(inner, v, errs)
		return
	if not (name is String and v.gates.has(name)):
		errs.append("unknown gate %s" % str(name))
		return
	var want: Array = v.gates[name].args
	if g.size() - 1 != want.size():
		errs.append("gate %s takes %d argument(s)" % [name, want.size()])
		return
	for i in want.size():
		_gate_arg(g[i + 1], str(want[i]), v, errs, name)


static func _gate_arg(val, typ: String, v: Dictionary, errs: PackedStringArray, gate: String) -> void:
	match typ:
		"condition":
			if not (val is String and val in v.conditions):
				errs.append("gate %s: unknown condition %s" % [gate, str(val)])
		"n":
			if not _int_ok(val):
				errs.append("gate %s: needs an integer" % gate)
		"value":
			_value(val, v, errs)
		"selector":
			var ok: bool = val is String and (val in v.selectors or val in v.relative_selectors)
			if not ok:
				errs.append("gate %s: unknown selector %s" % [gate, str(val)])
		"field":
			if not (val is String and val in _event_fields(v)):
				errs.append("gate %s: unknown event field %s" % [gate, str(val)])
		"gate":
			_gate(val, v, errs)
		"token:states":
			if not (val is String and val in v.states):
				errs.append("gate %s: unknown state %s" % [gate, str(val)])
		"token:skill_kinds":
			if not (val is String and val in v.skill_kinds):
				errs.append("gate %s: unknown skill kind %s" % [gate, str(val)])
		"token:flags":
			if not (val is String and val in v.flags):
				errs.append("gate %s: unknown flag %s" % [gate, str(val)])
		_:
			errs.append("gate %s: unknown argument type %s" % [gate, typ])


static func _event_fields(v: Dictionary) -> Array:
	var out := []
	for name in v.events:
		for f in v.events[name].data:
			if not f in out:
				out.append(f)
	return out


## The rows and scripts under the project (res://skills) and the module roots, counted against the id list.
## --file=<path>: only that one skills.json (a /mod builder's output, outside the project); no id list, no scripts.
## --one=<id> (or --one <id>): only that skill's row, from --file or the project and module files; one line, "skillcheck: one <id> ok" or a FAIL.
## The check as [exit code, output lines] (mod_tool.gd prints them for `opengw`).
static func report(ids_path: String, one: String, only: int) -> Array:
	var lines := []
	var errors := PackedStringArray()
	var recs := {}  # id -> run
	var files := [one] if one != "" else _record_files()
	var ids := {}
	if one == "" and only < 0:
		for line in FileAccess.get_file_as_string(ids_path).split("\n", false):
			ids[int(line)] = true
	for f in files:
		var data = JSON.parse_string(FileAccess.get_file_as_string(f))
		if not data is Array:
			errors.append("%s: not a list of records" % f)
			continue
		for rec in data:
			var rid := int(rec.get("id", -1)) if rec is Dictionary else -1
			if only >= 0 and rid != only:
				continue
			var errs := check(rec, PackedStringArray(), f.get_base_dir())
			if recs.has(rid):
				errs.append("duplicate id %d" % rid)
			recs[rid] = rec.get("run") if rec is Dictionary else ""
			for e in errs:
				errors.append("%s id %d: %s" % [f, rid, e])
	if only >= 0:
		if not recs.has(only):
			errors.append("no row for id %d" % only)
		elif errors.is_empty():
			lines.append("skillcheck: one %d ok (run %s)" % [only, recs[only]])
	elif one != "":
		lines.append("skillcheck: file %s, rows %d" % [one, recs.size()])
	else:
		var scripts := _scripts()
		for rid in recs:
			if (recs[rid] == "rules" or int(rid) < CUSTOM_MIN) and not ids.has(rid):
				errors.append("id %d is not a skill id" % rid)
		for sid in scripts:
			if recs.get(sid) != "script":
				errors.append("res://skills/s%d.gd has no run script row" % sid)
		var table_only := 0
		for i in ids:
			if not recs.has(i):
				table_only += 1
		var runs := {}
		for rid in recs:
			runs[recs[rid]] = runs.get(recs[rid], 0) + 1
		lines.append("skillcheck: rows %d (%s), scripts %d, table-only %d" % [recs.size(), runs, scripts.size(), table_only])
	for e in errors:
		lines.append("skillcheck: FAIL %s" % e)
	lines.append("skillcheck: %d problem(s)" % errors.size())
	return [1 if errors.size() > 0 else 0, lines]


## What is wrong with v against a rule_keys shape (skill_vocab.json rule_shapes); empty when it fits.
static func shape_errors(v, shape) -> PackedStringArray:
	var out := PackedStringArray()
	if shape is Dictionary and shape.has("obj"):
		if not v is Dictionary:
			return PackedStringArray(["must be an object"])
		for f in v:
			if not shape.obj.has(f):
				out.append("has no field %s" % f)
			else:
				for e in shape_errors(v[f], shape.obj[f]):
					out.append("%s %s" % [f, e])
	elif shape is Dictionary and shape.has("list"):
		if not v is Array:
			return PackedStringArray(["must be a list"])
		for x in v:
			out.append_array(shape_errors(x, shape.list))
	elif shape is Dictionary and shape.has("tuple"):
		if not v is Array or v.size() != shape.tuple.size():
			return PackedStringArray(["must be a list of %d" % shape.tuple.size()])
		for i in v.size():
			for e in shape_errors(v[i], shape.tuple[i]):
				out.append("item %d %s" % [i, e])
	elif shape is Dictionary and shape.has("enum"):
		var ok: Array = vocab()[shape["enum"]] if shape["enum"] is String else shape["enum"]
		if not v in ok:
			out.append("is not one of %s" % [ok])
	elif shape == "int":
		if not _int_ok(v):
			out.append("must be an integer")
	elif shape == "bool":
		if not v is bool:
			out.append("must be true or false")
	elif shape == "flag":
		if not (v is bool and v):  # v != true errors in Godot 4 when v is not a bool
			out.append("must be true")
	elif shape == "tree":
		if v is Dictionary:
			for f in v:
				out.append_array(shape_errors(v[f], "tree"))
				if not _token_ok(f):
					out.append("field %s is not a token" % f)
		elif v is Array:
			for x in v:
				out.append_array(shape_errors(x, "tree"))
		elif not (v is bool or _int_ok(v) or (v is String and _token_ok(v))):
			out.append("leaf %s is not a number, boolean or token" % [v])
	else:
		out.append("has an unknown shape %s" % [shape])
	return out


static func _record_files() -> Array:
	return preload("res://skill_defs.gd").record_files()


static func _scripts() -> Array:
	var out := []
	var d := DirAccess.open("res://skills")
	if d == null:
		return out
	for f in d.get_files():
		if f.begins_with("s") and f.ends_with(".gd"):
			out.append(int(f.trim_prefix("s").trim_suffix(".gd")))
	return out
