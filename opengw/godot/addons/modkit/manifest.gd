## Frozen module.json format 1 (docs/MODDING.md "module.json"): schema check, version ranges, and the load plan
## (requires, conflicts, load_after) for a list of enabled ids. Pure static functions, no engine state.

const FORMAT := 1
const ID_RE := "^[a-z0-9_]{1,64}$"
const FIELDS := {  # key -> expected type
	"format": TYPE_FLOAT, "id": TYPE_STRING, "name": TYPE_STRING, "version": TYPE_STRING, "description": TYPE_STRING,
	"authentic": TYPE_BOOL, "code": TYPE_BOOL, "dev": TYPE_BOOL, "features": TYPE_ARRAY, "opengw": TYPE_STRING, "requires": TYPE_DICTIONARY,
	"kind": TYPE_STRING, "conflicts": TYPE_ARRAY, "load_after": TYPE_ARRAY, "overrides": TYPE_ARRAY, "keys": TYPE_ARRAY}


static func parse(v: String) -> Array:
	## "1.2.3" or "1.2" -> [1, 2, 3]; [] when it is not 1-3 dotted whole numbers (no sign, no empty part).
	var out := []
	for p in v.split("."):
		if not p.is_valid_int() or p.begins_with("-") or p.begins_with("+"):
			return []
		out.append(int(p))
	while out.size() < 3 and not out.is_empty():
		out.append(0)
	return out if out.size() == 3 else []


static func range_error(range_: String) -> String:
	## "" when the range is usable, else why not. Terms are space separated: [>= <= > < =]version, or *.
	if range_.strip_edges().is_empty():
		return "empty range"
	for term in range_.split(" ", false):
		if term == "*":
			continue
		var t := term
		for o in [">=", "<=", ">", "<", "="]:
			if term.begins_with(o):
				t = term.trim_prefix(o)
				break
		if parse(t).is_empty():
			return "range term '%s' is not a version comparison" % term
	return ""


static func in_range(v: String, range_: String) -> bool:
	## All terms must hold: ">=0.3 <1", "=1.2.0", "1.2.0" (= exact), "*" = any. An unusable range or version is false.
	if range_error(range_) != "":
		return false
	var have := parse(v)
	for term in range_.split(" ", false):
		if term == "*":
			continue
		var op := "="
		for o in [">=", "<=", ">", "<", "="]:
			if term.begins_with(o):
				op = o
				break
		var want := parse(term.trim_prefix(op))
		if have.is_empty():
			return false
		var c := 0 if have == want else (-1 if have < want else 1)
		if not (c >= 0 if op == ">=" else c <= 0 if op == "<=" else c > 0 if op == ">" else c < 0 if op == "<" else c == 0):
			return false
	return true


static func _ids(m: Dictionary, k: String) -> Array:
	## The module ids named by a list field (conflicts, load_after) or a dictionary field (requires), [] if mistyped.
	var v = m.get(k)
	return v if v is Array else (v.keys() if v is Dictionary else [])


static func problems(m: Dictionary, folder: String) -> Array:
	## Every reason this manifest breaks format 1 (empty = valid). Keys starting "x_" are free for tools. Types are
	## checked first; later checks only look at fields that passed.
	var out := []
	var bad := {}
	for k in m:
		if str(k).begins_with("x_"):
			continue
		if not FIELDS.has(k):
			out.append("unknown field '%s' (use an x_ prefix for your own)" % k)
			bad[k] = true
		elif typeof(m[k]) != FIELDS[k] and not (FIELDS[k] == TYPE_FLOAT and typeof(m[k]) == TYPE_INT):
			out.append("field '%s' has the wrong type" % k)
			bad[k] = true
	if RegEx.create_from_string(ID_RE).search(folder) == null:
		out.append("folder name '%s' is not letters, digits, _ (1-64)" % folder)
	if m.has("id") and not bad.has("id") and m.id != folder:
		out.append("id '%s' must equal the folder name '%s'" % [m.id, folder])
	if not m.get("name", "") is String or m.get("name", "") == "":
		out.append("name is required")
	if m.has("format") and not bad.has("format"):
		if float(m.format) != floorf(float(m.format)):
			out.append("format must be a whole number")
		elif int(m.format) != FORMAT:
			out.append("format %d is not supported (this build reads %d)" % [int(m.format), FORMAT])
	if m.has("kind") and not bad.has("kind") and m.kind not in ["gameplay", "content", "package"]:
		out.append("kind must be 'gameplay', 'content' or 'package'")
	if m.get("kind") == "package" and m.get("code") == true:
		out.append("a package has no code (code: false)")
	if m.has("version") and not bad.has("version") and parse(m.version).is_empty():
		out.append("version '%s' is not dotted numbers" % m.version)
	if m.has("opengw") and not bad.has("opengw") and range_error(m.opengw) != "":
		out.append("opengw: " + range_error(m.opengw))
	for k in ["features", "conflicts", "load_after", "overrides"]:
		if m.has(k) and not bad.has(k) and m[k].any(func(e): return typeof(e) != TYPE_STRING):
			out.append("%s must list strings" % k)
			bad[k] = true
	if m.has("keys") and not bad.has("keys") and m.keys.any(func(k): return not (k is Array and k.size() in [3, 4]) or k.any(func(e): return typeof(e) != TYPE_STRING)):
		out.append("keys must list [action, label, primary key, optional secondary key] strings")
	if m.has("requires") and not bad.has("requires"):
		for dep in m.requires:
			if typeof(m.requires[dep]) != TYPE_STRING:
				out.append("requires.%s must be a version range string" % dep)
			elif range_error(m.requires[dep]) != "":
				out.append("requires.%s: %s" % [dep, range_error(m.requires[dep])])
	for k in ["conflicts", "load_after", "requires"]:
		if not bad.has(k) and folder in _ids(m, k):
			out.append("a module cannot name itself in requires, conflicts or load_after")
			break
	return out


static func override_problems(m: Dictionary, shipped: Array, core: Array) -> Array:
	## `overrides` names the core data files the module replaces: each must be a file it ships, and each shipped file that
	## has a core namesake must be listed. shipped: the module's own file names; core: the core data file names.
	var out := []
	var over: Array = m.get("overrides", []) if m.get("overrides") is Array else []
	for f in over:
		if not f in shipped:
			out.append("overrides %s but ships no such file" % f)
	for f in shipped:
		if f in core and not f in over:
			out.append("ships %s (a core file) but does not list it in overrides" % f)
	return out


static func plan(enabled: Array, found: Dictionary, engine: String) -> Dictionary:
	## found: id -> manifest; a manifest with a "_bad" string (set by the caller from problems(), or for unreadable JSON)
	## is refused with it. Returns {order: [ids to load, requirements first], refused: {id: one-line reason}}.
	## Rules: a refused module takes down the modules that require it; conflicts are symmetric (either side naming the
	## other) and the module later in the enabled list is the one refused; a load order cycle refuses only its members.
	var refused := {}
	var live := []
	for id in enabled:
		if id in live or refused.has(id):
			continue
		var m: Dictionary = found.get(id, {})
		if m.is_empty():
			refused[id] = "no module.json found"
		elif m.has("_bad"):
			refused[id] = m._bad
		elif not in_range(engine, str(m.get("opengw", "*"))):
			refused[id] = "needs opengw %s, this is %s" % [m.opengw, engine]
		else:
			live.append(id)
	var order := []
	while true:
		var changed := true
		while changed:
			changed = false
			for id in live.duplicate():
				var why := ""
				for dep in _ids(found[id], "requires"):
					var r := str(found[id].requires[dep])
					if not dep in live:
						why = "requires %s, which is %s" % [dep, "not enabled" if not refused.has(dep) else "refused"]
					elif not in_range(str(found[dep].get("version", "")), r):
						why = "requires %s %s, found %s" % [dep, r, found[dep].get("version", "none")]
					if why:
						break
				for other in live:
					if not why and live.find(other) < live.find(id) and (other in _ids(found[id], "conflicts") or id in _ids(found[other], "conflicts")):
						why = "conflicts with %s" % other
				if why:
					refused[id] = why
					live.erase(id)
					changed = true
		order = []
		var left := live.duplicate()
		var placed := true
		while placed and not left.is_empty():
			placed = false
			var cands := left.filter(func(i): return found[i].get("kind") == "content") + left.filter(func(i): return found[i].get("kind") != "content")
			for id in cands:
				var after: Array = _ids(found[id], "requires") + _ids(found[id], "load_after")
				if after.all(func(d): return d in order or not d in left):
					order.append(id)
					left.erase(id)
					placed = true
					break
		if left.is_empty():
			break
		var cyc := left.filter(func(i): return _reaches(i, i, left, found, {}))  # members only; waiters on them follow
		for id in cyc:
			refused[id] = "load order cycle in requires/load_after"
			live.erase(id)
	return {order = order, refused = refused}


static func _reaches(from: String, target: String, among: Array, found: Dictionary, seen: Dictionary) -> bool:
	## True when `target` can be reached from `from` through requires/load_after edges inside `among` (at least one step).
	for d in _ids(found[from], "requires") + _ids(found[from], "load_after"):
		if d == target:
			return true
		if d in among and not seen.has(d):
			seen[d] = true
			if _reaches(d, target, among, found, seen):
				return true
	return false
