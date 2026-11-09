## Knobs module (modules/knobs/module.json, feature knobs): one setting per rule constant (constants.json, core and
## modules) and per id the game reads through Content.knob(). Core keeps the override dict (Content.overrides, checked by
## Content.value before constants.json) and the lo/hi registry (Content.knob_ranges); this module only fills them. Overrides live in
## user://knobs.cfg [knobs], which Content.load_knobs reads at boot with or without this module. Arrays, dicts and rows whose value lives in another file are read-only.

const Content := preload("res://content.gd")
const Self := preload("res://modules/knobs/knobs.gd")

const NEXT_LOAD := ["wave_hunt", "boss_shrine", "wave_guards", "loop_level_step", "foe_skill_first_s", "wave_first_s", "death_penalty_presearing"]  # spec: read once, when the stage is laid out, the map loads or a foe is born (its level, its first skill's wait): applies to what is made after the change (next zone load). A number a living body holds follows its knob (body.gd reknob)

var cfg_path := "user://knobs.cfg"


func _init() -> void:
	load_cfg()


func load_cfg() -> int:
	## The saved overrides into Content.overrides (numbers, switches, text only); how many.
	return Content.load_knobs(cfg_path)


func save() -> void:
	var cfg := ConfigFile.new()
	for id in Content.overrides:
		cfg.set_value("knobs", id, Content.overrides[id])
	cfg.save(cfg_path)


static func whole(r: Dictionary) -> bool:
	return r.parity is int or (r.parity is float and r.parity == floorf(r.parity))  # JSON numbers parse as float


static func coerce(r: Dictionary, x: float):
	## A number for a row: whole when the row's default is whole.
	return int(round(x)) if whole(r) else x


func parse(r: Dictionary, text: String) -> Dictionary:
	## What typed text means for a row, as {value} or {error}: the kind, whole-ness and bounds the window's controls hold (the opengw command uses it).
	if r.kind == "bool":
		return {value = text == "true"} if text in ["true", "false"] else {error = "%s is on or off: use true or false" % r.id}
	if r.kind != "num":
		return {value = text}
	if not text.is_valid_float():
		return {error = "%s is a number" % r.id}
	var v = coerce(r, float(text))
	if r.get("bounded", false) and (float(v) < r.lo or float(v) > r.hi):
		return {error = "%s is %s to %s" % [r.id, r.lo, r.hi]}
	return {value = v}


func set_value(id: String, v) -> void:
	## Applies at once (Content.value reads it live) and saves.
	Content.overrides[id] = v
	Content.knob_bus.changed.emit(id)
	save()


func reset(id: String) -> void:
	Content.overrides.erase(id)
	Content.knob_bus.changed.emit(id)
	save()


func reset_all() -> void:
	Content.overrides.clear()
	Content.knob_bus.changed.emit("")
	save()


func chat_cmd(cmd: String, arg: String) -> String:
	## Hook (chatlog.gd): /knobs save <name> keeps the current setup as a package, /knobs <name> turns a package on.
	var w := arg.split(" ", false)
	if cmd != "knobs" or w.is_empty() or w.size() > 2 or (w.size() == 2 and w[0] != "save"):
		return "" if cmd != "knobs" else "usage: /knobs save <name>, or /knobs <name>"
	var name: String = w[-1]
	if RegEx.create_from_string(Content.Manifest.ID_RE).search(name) == null:
		return "/knobs: a name is lowercase letters, digits and _ (1 to 64)"
	if w.size() == 1:
		if Content.manifest(name).get("kind") != "package":
			return "/knobs: no package named %s" % name
		preload("res://setup.gd")._set_module(name, true)
		return "Package %s on." % name
	if FileAccess.file_exists("res://modules/%s/module.json" % name):
		return "/knobs: %s is a built-in module" % name
	if not Content.manifest(name).is_empty() and Content.manifest(name).get("kind") != "package":
		return "/knobs: %s is a module, not a package" % name
	var req := {}
	for m in Content.Game.mods:
		if Content.manifest(m).get("kind") != "package":
			req[m] = "*"
	var dir := "user://modules/" + name  # after the loop: modules() would read the empty folder
	DirAccess.make_dir_recursive_absolute(dir)
	var man := {format = 1, id = name, name = name, version = "1.0.0", description = "Saved from /knobs.", authentic = false,
		code = false, kind = "package", opengw = ">=0.3", requires = req}
	var rows := Content.overrides.keys().map(func(id):  # a patch keeps the core row's lo/hi/status; an id with no row (range_*) gets a whole one
		var r := {id = id, value = Content.overrides[id]}
		return r.merged({_patch = true}) if Content.has_knob(id) else r.merged({status = "design", where = "knobs", note = "Saved from /knobs."}))
	FileAccess.open(dir.path_join("module.json"), FileAccess.WRITE).store_string(JSON.stringify(man, " "))
	FileAccess.open(dir.path_join("constants.json"), FileAccess.WRITE).store_string(JSON.stringify(rows, " "))
	return "Saved package %s (%d modules, %d values)." % [name, req.size(), Content.overrides.size()]


func rows() -> Array:
	## Every constants.json row (but the readme) and every range_<name> knob read so far: {id, parity, status, note, kind num|bool|str|ro, lo, hi}.
	var out := []
	var seen := {}
	var from := Content.package_rows()
	for c in Content.data("constants"):
		if c.id == "_readme":
			continue
		seen[c.id] = true
		out.append(_row(c.id, c.value, c.get("status", ""), c.get("note", ""), c.get("where", ""), [c.lo, c.hi] if c.has("lo") else []))  # milestone: a module's dict row (bridge, demo_foes) has no status
		out[-1].from = from.get(c.id, "")
		out[-1].section = c.get("section", "")
	for id in Content.knob_ranges:
		if not seen.has(id):
			out.append(_row(id, Content.knob_ranges[id][0], "code default", "Read by the code through a knob; not in constants.json.", "", Content.knob_ranges[id].slice(1)))
	out.sort_custom(func(a, b): return _group(a) + " " + a.id < _group(b) + " " + b.id)
	return out


static func _group(r: Dictionary) -> String:
	## The header a row sits under: its section (constants.json "section"), else the id's first word.
	return r.section if r.get("section", "") != "" else r.id.get_slice("_", 0)


func _row(id: String, parity, status: String, note: String, where: String, bounds: Array) -> Dictionary:
	var r := {id = id, parity = parity, status = status, note = note + ("  [file: %s]" % where if where else ""), kind = "ro"}
	if id in NEXT_LOAD:
		r.note += "  (takes effect on the next zone load)"
	if parity is bool:
		r.kind = "bool"
	elif parity is String:
		r.kind = "str"
	elif parity is int or parity is float:
		r.kind = "num"
		if bounds:
			r.bounded = true
			r.lo = float(bounds[0])
			r.hi = float(bounds[1])
		else:
			r.lo = 0.0
			r.hi = maxf(1.0, 10.0 * absf(float(parity)))
	return r
