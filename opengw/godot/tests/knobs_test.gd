extends SceneTree
## The constants table check: every knob id the code reads has a row, lo <= hi, and each value lies within lo..hi. Headless:
##   godot --headless --audio-driver Dummy --path godot --script res://tests/knobs_test.gd
## Reads the .gd sources and every constants.json (core and modules); a bad fixture must be refused (the last three checks).

var TEMPLATED := {  # ids built at run time: prefix -> suffixes
	"armor_hit_weight_": ["chest", "legs", "head", "hands", "feet"], "combat_creature_armor_bonus_p": range(0, 11),
	"armor_vs_bonus_p": [1, 2], "anim_ramp_in": ["", "_long"], "anim_ramp_out": ["", "_long"], "energy_code_": range(11, 19),
	"fx_group_": range(1, 30), "armor_energy_max_p": range(1, 11), "armor_energy_pips_p": range(1, 11),
	"starter_armor_rating_": range(1, 11), "creature_energy_p": range(1, 11), "chat_req_timeout_": ["mod", "idea", "bugfix"], "range_": []}  # range_<name>: Content.range_in, the one default taken from formulas.json or its caller
var _fails := 0


func _check(name: String, ok: bool) -> void:
	print("knobs test: %s %s" % ["ok  " if ok else "FAIL", name])
	if not ok:
		_fails += 1


func _files(dir: String, out: Array) -> Array:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if d != "tests" and d != "addons" and not d.begins_with("."):
			_files(dir.path_join(d), out)
	return out


func _rows() -> Array:
	var out := []
	for f in ["res://opengw-core/constants.json"] + Array(DirAccess.get_directories_at("res://modules")).map(func(m): return "res://modules/%s/constants.json" % m):
		if FileAccess.file_exists(f):
			out.append_array(JSON.parse_string(FileAccess.get_file_as_string(f)))
	return out


func problems(rows: Array, read: Array) -> Array:
	## What is wrong with the table: a read id with no row, lo > hi, a value outside lo..hi, a (module) row replacing a
	## bounded row without bounds (the whole row replaces, so its lo/hi would vanish).
	var by := {}
	var out := []
	for r in rows:
		if by.has(r.id) and (by[r.id].has("lo") or by[r.id].has("hi")) and not (r.has("lo") or r.has("hi")):
			out.append("%s: a later row drops the bounds" % r.id)
		by[r.id] = r
	for id in read:
		if not by.has(id):
			out.append("%s: read by the code, no row" % id)
	for r in rows:
		if r.has("lo") and r.has("hi") and float(r.lo) > float(r.hi):
			out.append("%s: lo %s > hi %s" % [r.id, r.lo, r.hi])
		elif (r.get("value") is float or r.get("value") is int) and ((r.has("lo") and float(r.value) < float(r.lo)) or (r.has("hi") and float(r.value) > float(r.hi))):
			out.append("%s: value %s outside lo..hi" % [r.id, r.value])
	return out


func _init() -> void:
	var read := {}
	var re := RegEx.create_from_string("\\.knob(?:_min1)?\\(\"([a-z0-9_]+)\"\\)")
	var dyn := RegEx.create_from_string("\\.knob(?:_min1)?\\(\"([a-z0-9_]+?)(?:%d)?\" *[%+]")
	for f in _files("res://", []):
		var s := FileAccess.get_file_as_string(f)
		for m in re.search_all(s):
			read[m.get_string(1)] = f
		for m in dyn.search_all(s):
			_check("templated id %s* is in the table here" % m.get_string(1), TEMPLATED.has(m.get_string(1)))
	var rows := _rows()
	for pre in TEMPLATED:
		for suf in TEMPLATED[pre]:
			read[pre + str(suf)] = "templated"
	read["fx_group_other"] = "content.gd"
	read["fx_group_unlisted"] = "content.gd"
	var bad := problems(rows, read.keys())
	for b in bad:
		print("knobs test: ", b)
	_check("%d ids read, %d rows, none refused" % [read.size(), rows.size()], bad.is_empty())
	var fixture := [{id = "a", value = 5, lo = 10, hi = 1}, {id = "b", value = 20, lo = 0, hi = 10}, {id = "c", value = 1}, {id = "d", value = 2, lo = 0, hi = 5}, {id = "d", value = 3}]
	var refused := problems(fixture, ["zz_no_row"])
	_check("fixture: a knob with no row is refused", refused.any(func(p): return p.begins_with("zz_no_row")))
	_check("fixture: lo > hi is refused", refused.any(func(p): return p.begins_with("a: lo")))
	_check("fixture: a value outside lo..hi is refused", refused.any(func(p): return p.begins_with("b: value")))
	_check("fixture: a later row dropping the bounds is refused", refused.any(func(p): return p.begins_with("d: a later")) and refused.size() == 4)
	print("knobs test: %d failed" % _fails)
	quit(1 if _fails else 0)
