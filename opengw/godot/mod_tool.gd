extends Node
## The engine side of the `opengw` command (tools/opengw): run headless as `<game> --headless -- --modtool --do=<verb> ...` (main.gd
## adds this node; an export takes no --script or scene argument), it answers with one line `opengw-tool: <json>`. It ships in the
## game (tests/ does not) because the built-in modules, the knob rows and the skill table live in the pck, and the module toggle,
## the package save, the knob store and the validators are the game's own code: this file only calls them.
## --do= inspect | toggle --id= --on=0|1 | knob --id= [--value=] | package --save=|--load= | manifest --dir= | skills --file= [--one=] | ui --file= | skilltest --ids= | table --kind=
## The module list is opengw.cfg's, or --mods=a,b. Exit 0 when the answer carries no "error".

const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const Setup := preload("res://setup.gd")
const Manifest := preload("res://addons/modkit/manifest.gd")
const Knobs := preload("res://modules/knobs/knobs.gd")

var _args := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var cfg := ConfigFile.new()
	preload("res://save.gd").cfg_load(cfg, "user://opengw.cfg")
	var list = Array(String(_args.mods).split(",", false)) if _args.has("mods") else cfg.get_value("modules", "enabled", [])
	Game.mods = Content.resolve_mods(list)
	Content.reset()
	var out: Dictionary = await _run(String(_args.get("do", "")))
	print("opengw-tool: " + JSON.stringify(out))
	get_tree().quit(1 if out.has("error") else 0)


func _run(verb: String) -> Dictionary:
	var knobs := Knobs.new()
	match verb:
		"inspect":
			var mods := Content.modules().map(func(m: Dictionary) -> Dictionary:
				return {id = m.id, name = m.get("name", m.id), kind = m.get("kind", "gameplay"), description = m.get("description", ""),
					version = m.get("version", ""), builtin = String(m.dir).begins_with("res://"), authentic = m.get("authentic", false),
					requires = m.get("requires", {}), conflicts = m.get("conflicts", []), files = Array(DirAccess.get_files_at(m.dir)),
					enabled = m.id in Game.mods, refused = Content.refused.get(m.id, "")})
			var rows := knobs.rows().map(func(r: Dictionary) -> Dictionary:
				var cur = Content.overrides.get(r.id, r.parity)
				return {id = r.id, value = cur, parity = r.parity, overridden = Content.overrides.has(r.id), kind = r.kind, status = r.status,
					lo = r.get("lo"), hi = r.get("hi"), bounded = r.get("bounded", false), from = r.get("from", ""), note = r.note})
			return {user_dir = ProjectSettings.globalize_path("user://"), enabled = Game.mods, modules = mods, knobs = rows}
		"toggle":
			var id := String(_args.get("id", ""))
			if Content.manifest(id).is_empty():
				return {error = "no module %s (opengw mods list)" % id}
			Setup._set_module(id, _args.get("on", "1") == "1")
			return {id = id, enabled = Game.mods}
		"knob":
			var id := String(_args.get("id", ""))
			var row = knobs.rows().filter(func(r): return r.id == id)
			if row.is_empty() or row[0].kind == "ro":
				return {error = "%s is not a knob that can be set (opengw knobs list)" % id}
			if not _args.has("value"):
				knobs.reset(id)
				return {id = id, reset = true}
			var got: Dictionary = knobs.parse(row[0], String(_args.value))
			if got.has("error"):
				return got
			var v = got.value
			knobs.set_value(id, v)
			return {id = id, value = v}
		"package":
			var msg: String = knobs.chat_cmd("knobs", "save " + String(_args.save)) if _args.has("save") else knobs.chat_cmd("knobs", String(_args.get("load", "")))
			return {message = msg} if msg.begins_with("Saved") or msg.begins_with("Package") else {error = msg}
		"manifest":
			var dir := String(_args.get("dir", ""))
			var folder := dir.trim_suffix("/").get_file()
			var js := JSON.new()
			if js.parse(FileAccess.get_file_as_string(dir.path_join("module.json"))) != OK or not js.data is Dictionary:
				return {problems = ["module.json is missing, not JSON, or not an object"]}
			var bad: Array = Manifest.problems(js.data, folder)
			if js.data.get("code") == true and not FileAccess.file_exists(dir.path_join(folder + ".gd")):
				bad.append("code is true but %s.gd is missing" % folder)
			var notes: Array = Manifest.override_problems(js.data, Array(DirAccess.get_files_at(dir)), Array(DirAccess.get_files_at("res://opengw-core")))  # notes: the game only logs them
			for f in DirAccess.get_files_at(Content.module_dir(folder)):  # row clashes with the modules it runs beside (--mods)
				if FileAccess.file_exists("res://opengw-core/" + f):
					Content.data(f.get_basename())
			for k in Content.clashes:
				if folder in Content.clashes[k]:
					notes.append("row %s: module %s replaces module %s's" % [k, Content.clashes[k][1], Content.clashes[k][0]])
			return {problems = bad, notes = notes}
		"table":  # a table as the game merges it with the enabled modules' (opengw dev list)
			return {rows = Content.data(String(_args.get("kind", "")))}
		"skills":  # the validator's own lines
			var r: Array = preload("res://skill_validate.gd").report("", String(_args.get("file", "")), int(_args.get("one", "-1")))
			return {ok = r[0] == 0, report = r[1]}
		"skilltest":
			await get_tree().process_frame
			await skilltest(get_tree().root, String(_args.get("ids", "")).split(",", false))
			return {}
	return {error = "unknown --do=%s" % verb}


static func skilltest(m: Node, ids: Array) -> void:
	## Each skill is cast by a fresh dummy caster at a fresh dummy foe at three ranks (the caster's level 0, 10, 20 give rank 0, 6, 12),
	## one line per rank: the table's energy, recharge and cast time, the health the foe lost and the caster gained, and what each side
	## carries afterwards. Same line on every run. tests/test.gd --skilltest calls it too.
	var A: GDScript = preload("res://actor.gd")
	var S: GDScript = preload("res://skills.gd")
	var D: GDScript = preload("res://skill_defs.gd")
	for sid in ids:
		var id := int(sid)
		var sk: Dictionary = S.skill(id)
		if sk.is_empty():
			print("opengw skills: (test) skilltest %d: no such skill" % id)
			continue
		for level in [0, 10, 20]:
			var caster = A.new()
			var foe = A.new()
			foe.hostile = true
			foe.level = 10
			caster.level = level
			for a in [caster, foe]:
				a.max_health = 1000
				a.health = 500
				m.add_child(a)
			var rank: int = S.rank(caster, sk.get("attribute"))
			S._finish(caster, id, foe)
			var carries := func(a) -> Array:
				var e = a.effects
				var out: Array = e.conditions.keys() + e.boosts.keys() + (["skill"] if e.has_skill(id) else []) + (["pips"] if e.sources.has(id) else [])
				out.sort()
				return out
			var num := func(k: String) -> float:
				return float(sk.get(k)) if sk.get(k) != null else 0.0
			print("opengw skills: (test) skilltest %d (%s) rank %d: energy %.1f, recharge %.1f s, cast %.2f s, foe %+d, caster %+d, caster has %s, foe has %s" % [
				id, D.run(id) if D.run(id) != "" else "no row", rank, num.call("energy_cost"), num.call("recharge_time"), num.call("activation_time"),
				foe.health - 500, caster.health - 500, str(carries.call(caster)), str(carries.call(foe))])
			caster.free()
			foe.free()
