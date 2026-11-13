## Shared mod-system core (plain preloaded script, no class_name): module lookup by id, the manifest listing and
## "features", the code guard + per-id script cache behind has/ask/each, and the knob store. A host makes one with
## Modkit.new(enabled, prefix, fallback): enabled () -> the enabled module ids in order; prefix is printed before the
## code-guard line; fallback (id, default) -> the host's own value for a knob id when no override is set.

var overrides := {}  # id -> value, checked before the fallback (empty = as authored)
var knob_ranges := {}  # id -> [parity, lo, hi], recorded by knob() the first time each id is read
var lock := Mutex.new()  # knob() may first run on a worker thread: it takes this around knob_ranges
var _enabled: Callable
var _prefix: String
var _fallback: Callable
var _logged := {}  # "hook first other" lines already printed, so a collision is logged once
var _scripts := {}  # module id -> its instance (null when it ships no script)


func _init(enabled: Callable, prefix: String, fallback: Callable) -> void:
	_enabled = enabled
	_prefix = prefix
	_fallback = fallback


func module_dir(id: String) -> String:
	if RegEx.create_from_string("^[a-z0-9_]{1,64}$").search(id) == null:
		print("%s: module id %s refused: letters, digits and _ only" % [_prefix, id.c_escape()])
		return ""
	for root in ["res://modules", "user://modules"]:
		if FileAccess.file_exists(root.path_join(id).path_join("module.json")):
			return root.path_join(id)
	return ""


func modules() -> Array:
	## Every module manifest found (built-in, then user-added), each with its "dir".
	var out := []
	for root in ["res://modules", "user://modules"]:
		if not DirAccess.dir_exists_absolute(root):
			continue  # no user modules folder yet
		for dir in DirAccess.get_directories_at(root):
			var m = JSON.parse_string(FileAccess.get_file_as_string(root.path_join(dir).path_join("module.json")))
			if m is Dictionary:
				m.id = m.get("id", dir)  # a custom module.json may omit its id: the folder name stands in
			if m is Dictionary and not out.any(func(o): return o.id == m.id):
				m.dir = root.path_join(dir)
				out.append(m)
	return out


func feature(id: String) -> bool:
	## A behaviour switched on by an enabled module's manifest "features".
	return _enabled.call().any(func(m):
		var d := module_dir(m)
		var man = JSON.parse_string(FileAccess.get_file_as_string(d.path_join("module.json"))) if d else null
		return man is Dictionary and id in man.get("features", []))


func _of(id: String):
	if not _scripts.has(id):
		var d := module_dir(id)
		var path := d.path_join(id + ".gd") if d else ""
		var inst = null
		var m = JSON.parse_string(FileAccess.get_file_as_string(d.path_join("module.json"))) if d else null
		var code: bool = m is Dictionary and m.get("code", false) == true  # data-only unless the manifest declares code
		if code and path and ResourceLoader.exists(path):
			var msg := "%s: %s ships code (GDScript) and runs with full game access" % [_prefix, id]
			print(msg)
			push_warning(msg)  # once per id per session: _scripts caches the result below
			var sc = load(path)
			inst = sc.new() if sc != null else null
			if inst == null:
				push_warning("Hooks: module '%s' script %s failed to load; treated as no module" % [id, path])
		_scripts[id] = inst
	return _scripts[id]


func has(hook: String) -> bool:
	return _enabled.call().any(func(id): return _of(id) != null and _of(id).has_method(hook))


func ask(hook: String, args := [], default = null):
	var first := ""
	for id in _enabled.call():
		var s = _of(id)
		if s != null and s.has_method(hook):
			if first == "":
				first = id
			elif not _logged.has(hook + first + id):
				_logged[hook + first + id] = true
				print("%s: hook %s is answered by %s and %s; %s wins" % [_prefix, hook, first, id, first])
	return _of(first).callv(hook, args) if first != "" else default


func each(hook: String, args := []) -> Array:
	## Fan-out (ask is first-module-wins): every enabled module that has the method is called; the answers, in order.
	var out := []
	for id in _enabled.call():
		var s = _of(id)
		if s != null and s.has_method(hook):
			out.append(s.callv(hook, args))
	return out


func manifest_rows(field: String) -> Array:
	## One field of every enabled module's manifest, concatenated in load order (the "keys" rows).
	var out := []
	for m in _enabled.call():
		var d := module_dir(m)
		var man = JSON.parse_string(FileAccess.get_file_as_string(d.path_join("module.json"))) if d else null
		if man is Dictionary:
			out.append_array(man.get(field, []))
	return out


func value(id: String, default = null) -> Variant:
	return overrides[id] if overrides.has(id) else _fallback.call(id, default)


func knob(id: String, parity: float, lo: float, hi: float) -> float:
	## A float knob: the value (parity when unset), clamped to lo..hi (far wider than the parity value).
	lock.lock()
	if not knob_ranges.has(id):
		knob_ranges[id] = [parity, lo, hi]
	lock.unlock()
	return clampf(float(value(id, parity)), lo, hi)


func knob_min1(id: String, parity: int) -> int:
	## An integer cap knob floored at 1, so a mod value of 0 or below cannot make buying or gold moves impossible; unset = parity.
	return maxi(1, int(value(id, parity)))
