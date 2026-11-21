extends SceneTree
## Targeted check of module.json format 1 (addons/modkit/manifest.gd, Content.resolve_mods). Headless, no game window:
##   godot --headless --audio-driver Dummy --path godot --script res://tests/manifest_test.gd
## Passes on every built-in module; fails on a bad manifest (unknown field, missing dependency, version out of range...).

const Content := preload("res://content.gd")
const Manifest := preload("res://addons/modkit/manifest.gd")

var _fails := 0


func _check(name: String, ok: bool) -> void:
	print("manifest test: %s %s" % ["ok  " if ok else "FAIL", name])
	if not ok:
		_fails += 1


func _p(m: Dictionary, folder := "t") -> Array:
	return Manifest.problems(m, folder)


func _plan(list: Array, mans: Dictionary) -> Dictionary:
	for id in mans:
		var bad := _p(mans[id], id)
		if bad:
			mans[id]._bad = "; ".join(bad)
	return Manifest.plan(list, mans, "0.3.0")


func _init() -> void:
	var all := Content.modules()
	_check("built-in modules found (%d)" % all.size(), all.size() >= 10)
	var bad := []
	for m in all:
		var man: Dictionary = m.duplicate()
		var dir: String = man.dir
		man.erase("dir")
		bad.append_array(_p(man, dir.get_file()).map(func(s): return "%s: %s" % [dir.get_file(), s]))
	_check("every built-in manifest is valid %s" % str(bad), bad.is_empty())
	var notes := []
	for m in all:
		notes.append_array(Manifest.override_problems(m, Array(DirAccess.get_files_at(m.dir)), Array(DirAccess.get_files_at("res://opengw-core"))).map(func(w): return "%s: %s" % [m.id, w]))
	_check("every built-in module's overrides match the core files it ships %s" % str(notes), notes.is_empty())
	_check("override_problems names a file that is not shipped", Manifest.override_problems({overrides = ["x.json"]}, [], []).size() == 1)
	_check("keys must be string rows", _p({id = "t", name = "T", keys = [["a", "b", "K"]]}).is_empty() and _p({id = "t", name = "T", keys = [["a"]]}).size() == 1)
	var ids := all.filter(func(m): return m.get("kind") != "package").map(func(m): return m.id)  # packages conflict with each other, so each is checked alone below
	var order: Array = Content.resolve_mods(ids)
	_check("all built-ins except packages resolve to a load order", order.size() == ids.size())
	var pkg_bad := []
	for m in all.filter(func(m): return m.get("kind") == "package"):
		var with_pkg: Array = Content.resolve_mods(ids + [m.id])
		if not with_pkg.has(m.id) or not Content.refused.is_empty():
			pkg_bad.append("%s: %s" % [m.id, str(Content.refused)])
	_check("each package on its own, with every other built-in, resolves with nothing refused %s" % str(pkg_bad), pkg_bad.is_empty())
	_check("a bare {id,name} manifest is valid", _p({id = "t", name = "T"}).is_empty())
	_check("unknown field is refused", _p({id = "t", name = "T", dependancies = {}}).size() == 1)
	_check("dev is a bool", _p({id = "t", name = "T", dev = true}).is_empty() and _p({id = "t", name = "T", dev = "yes"}).size() == 1)
	var listed := preload("res://setup.gd").listed().map(func(m): return m.id)
	_check("dev modules are not in the Modules menu", "mounts" in listed and listed.size() == all.filter(func(m): return not m.get("dev", false)).size())
	_check("x_ field is allowed", _p({id = "t", name = "T", x_tool = 1}).is_empty())
	_check("id must equal folder", _p({id = "u", name = "T"}).size() == 1)
	_check("future format is refused", _p({id = "t", name = "T", format = 2}).size() == 1)
	_check("wrong type is refused", _p({id = "t", name = "T", features = "jump"}).size() == 1)
	_check("range >=0.3 <1", Manifest.in_range("0.3.0", ">=0.3 <1") and not Manifest.in_range("1.0.0", ">=0.3 <1"))
	var a := {id = "a", name = "A", version = "1.2.0"}
	var p := _plan(["b"], {b = {id = "b", name = "B", requires = {a = ">=1"}}, a = a.duplicate()})
	_check("missing dependency (not enabled) is refused", p.refused.has("b") and "not enabled" in p.refused.b)
	p = _plan(["a", "b"], {b = {id = "b", name = "B", requires = {a = ">=2"}}, a = a.duplicate()})
	_check("dependency version out of range is refused", p.refused.has("b") and p.order == ["a"])
	p = _plan(["b", "a"], {b = {id = "b", name = "B", requires = {a = ">=1"}}, a = a.duplicate()})
	_check("requirement is loaded first", p.order == ["a", "b"])
	p = _plan(["a", "b"], {a = a.duplicate(), b = {id = "b", name = "B", conflicts = ["a"]}})
	_check("later of two conflicting modules is refused", p.order == ["a"] and p.refused.has("b"))
	p = _plan(["g", "c"], {g = {id = "g", name = "G"}, c = {id = "c", name = "C", kind = "content"}})
	_check("a content pack loads before gameplay modules", p.order == ["c", "g"])
	_check("unknown kind is refused", _p({id = "t", name = "T", kind = "x"}).size() == 1)
	p = _plan(["a"], {a = {id = "a", name = "A", opengw = ">=9"}})
	_check("opengw range not met is refused", p.refused.has("a"))
	p = _plan(["a", "b"], {a = {id = "a", name = "A", load_after = ["b"]}, b = {id = "b", name = "B", load_after = ["a"]}})
	_check("load order cycle is refused", p.order.is_empty() and p.refused.size() == 2)
	p = _plan(["gone"], {})
	_check("enabled id with no folder is refused", p.refused.has("gone"))
	_inspector_probes()
	print("manifest test: %s" % ("PASS" if _fails == 0 else "FAIL (%d)" % _fails))
	quit(1 if _fails else 0)


func _disk(files: Dictionary) -> Array:
	## Writes user://modules/<id>/module.json (raw text), resolves them all, removes them: the ids that loaded.
	for id in files:
		DirAccess.make_dir_recursive_absolute("user://modules/" + id)
		var f := FileAccess.open("user://modules/%s/module.json" % id, FileAccess.WRITE)
		f.store_string(files[id])
		f.close()
	var out: Array = Content.resolve_mods(files.keys())
	for id in files:
		DirAccess.remove_absolute("user://modules/%s/module.json" % id)
		DirAccess.remove_absolute("user://modules/" + id)
	return out


func _why(id: String) -> String:
	return str(Content.refused.get(id, ""))


func _inspector_probes() -> void:
	# i71: each probe goes through the real loader (files on disk) and must be REFUSED with a reason, never a script error.
	var out := _disk({
		mf_notdict = "[1, 2]", mf_broken = "{\"id\": ", mf_conf = "{\"name\": \"C\", \"conflicts\": \"x\"}",
		mf_after = "{\"name\": \"A\", \"load_after\": {}}", mf_req = "{\"name\": \"R\", \"requires\": {\"a\": 5}}",
		mf_fmt = "{\"name\": \"F\", \"format\": 1.5}", mf_id = "{\"id\": \"other\", \"name\": \"I\"}",
		mf_dir = "{\"name\": \"D\", \"dir\": \"res://x\"}", mf_codestr = "{\"name\": \"S\", \"code\": \"yes\"}", mf_codearr = "{\"name\": \"A\", \"code\": [true]}", mf_codedict = "{\"name\": \"D\", \"code\": {}}", mf_ok = "{\"name\": \"OK\"}",
		mf_neg = "{\"name\": \"N\", \"opengw\": \">=-1\"}", mf_junk = "{\"name\": \"J\", \"opengw\": \">=banana\"}",
		mf_ver = "{\"name\": \"V\", \"version\": \"1.-2\"}"})
	_check("a manifest with no id and a valid name loads (id = folder)", out.map(str) == ["mf_ok"])
	_check("non-object JSON is refused as such", "JSON object" in _why("mf_notdict"))
	_check("malformed JSON is refused as invalid JSON, not 'no module.json'", "not valid JSON" in _why("mf_broken"))
	_check("a wrong-typed code (string, array, dict) is refused, the others still load", "code" in _why("mf_codestr") and "code" in _why("mf_codearr") and "code" in _why("mf_codedict") and out.map(str) == ["mf_ok"])
	_check("conflicts given as a string is refused", "conflicts" in _why("mf_conf") and "wrong type" in _why("mf_conf"))
	_check("load_after given as a dictionary is refused", "load_after" in _why("mf_after"))
	_check("requires value 5 (not a range string) is refused", "requires" in _why("mf_req"))
	_check("format 1.5 is refused", "whole number" in _why("mf_fmt"))
	_check("id different from the folder is refused", "folder" in _why("mf_id"))
	_check("'dir' is refused as an unknown field", "unknown field 'dir'" in _why("mf_dir"))
	_check("negative range part is refused", "opengw" in _why("mf_neg"))
	_check("unparsable range is refused", "opengw" in _why("mf_junk"))
	_check("negative version part is refused", "version" in _why("mf_ver"))
	var a := {id = "a", name = "A", conflicts = ["b"]}
	var b := {id = "b", name = "B"}
	var p := Manifest.plan(["b", "a"], {a = a, b = b}, "0.3.0")
	_check("conflicts are symmetric: a names b, b loads first, a is refused", p.order == ["b"] and p.refused.has("a"))
	p = Manifest.plan(["a", "b"], {a = a, b = b}, "0.3.0")
	_check("conflicts are symmetric: a loads first, b is refused", p.order == ["a"] and p.refused.has("b"))
	# a cycle x <-> y plus z (load_after x) and w (requires y): only x and y are cycle members; w follows through requires
	var mans := {x = {id = "x", name = "X", load_after = ["y"]}, y = {id = "y", name = "Y", load_after = ["x"]},
		z = {id = "z", name = "Z", load_after = ["x"]}, w = {id = "w", name = "W", requires = {y = "*"}}}
	p = Manifest.plan(["x", "y", "z", "w"], mans, "0.3.0")
	_check("a cycle refuses its members and what requires them, not what only loads after", p.order == ["z"] and p.refused.size() == 3 and "cycle" in p.refused.x)
	_check("range_error names the bad term", "banana" in Manifest.range_error(">=banana") and Manifest.range_error(">=0.3 <1") == "")
