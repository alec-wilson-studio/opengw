extends RefCounted
## The account ledger (L1, author 11-11 "tomes and ledger"): the skills this account has unlocked, kept in user://ledger.json (user://accounts/<account>/ledger.json for any
## account but the local one, beside storage.json), written whole to a temp file and renamed over the old one. Created on first use from the starter_pool rows
## (bridge constants); a set added to the rows later joins the file on the next load. A tome draws only from it. A file that can't be read is left alone and the ledger is the rows'
## starter alone for that run (never replaced by a fresh one). What a run learns stays run-only: only unlock() writes here (a capture, L3).

const Content := preload("res://content.gd")
const Save := preload("res://save.gd")

static var skills: Array = []  # unlocked skill ids, in the order unlocked
static var loaded := false
static var broken := ""  # why the file couldn't be read
static var override_path := ""  # test: its own file, the seat's real ledger.json is never touched


static func path_of(account := "") -> String:
	if not override_path.is_empty():
		return override_path
	account = Save.account_of(account)
	return "user://ledger.json" if account == "local" else "user://accounts/%s/ledger.json" % account.validate_filename()


static func starter() -> Array:
	## Every skill of the starter_pool rows (each set, then the elites), each id once.
	var out := []
	var v: Dictionary = Content.value("starter_pool", {})
	var lists: Array = v.get("sets", []).map(func(s): return s.skills)
	lists.append(v.get("elites", {}).get("skills", {}))
	for l in lists:
		for p in l:
			for id in l[p]:
				if not out.has(int(id)):
					out.append(int(id))
	return out


static func ensure() -> void:
	if not loaded:
		load_file()


static func load_file(path := "") -> bool:
	## Reads the ledger once (again with a test path or after a reset): no file makes it from the starter rows and writes it. False, with `broken` set, when unreadable.
	if path.is_empty():
		path = path_of()
	skills = []
	broken = ""
	loaded = true
	var p := ProjectSettings.globalize_path(path)
	var base := starter()
	if not FileAccess.file_exists(p):
		skills = base
		print("opengw ledger: none yet at %s: made from the starter rows (%d skills)" % [p, skills.size()])
		save_file(path)
		return true
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not (d is Dictionary and d.get("skills") is Array):
		broken = "ledger.json can't be read; it is left as it is"
		skills = base
		print("opengw ledger: %s unreadable: the starter rows alone this run, the file is not touched" % p)
		return false
	for id in d.skills:
		if (id is int or id is float) and not skills.has(int(id)):
			skills.append(int(id))
	var grew := false
	for id in base:
		if not skills.has(id):
			skills.append(id)
			grew = true
	if grew:
		save_file(path)
	print("opengw ledger: loaded %d skills from %s" % [skills.size(), p])
	return true


static func save_file(path := "") -> bool:
	if path.is_empty():
		path = path_of()
	if broken:
		return false
	var p := ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f == null:
		print("opengw ledger: can't write %s.tmp" % p)
		return false
	f.store_string(JSON.stringify({version = 1, skills = skills}, "  "))
	f.close()
	var err := DirAccess.rename_absolute(p + ".tmp", p)
	if err != OK:
		print("opengw ledger: rename to %s failed (%d)" % [p, err])
		return false
	return true


static func has(id: int) -> bool:
	ensure()
	return skills.has(id)


static func unlock(id: int) -> bool:
	## A skill into the ledger and the file; false when it was there already.
	ensure()
	if skills.has(id) or broken:  # an unreadable file can't take it: nothing is promised that isn't kept
		return false
	skills.append(id)
	save_file()
	return true


static func problems(rows: Array, tab: Dictionary) -> Array:
	## The gate for the starter_pool row (checkall): every set has an id and a source, skills map a profession 1-10 to existing skill ids, an elite list holds only elites,
	## a non-elite list no elite (tab: the client skill table by id), no set empty, the elites three per profession with every profession 1-10 present, a set id once, skill 2 not in a set beyond pre_searing's.
	var out := []
	var r: Array = rows.filter(func(x): return x.id == "starter_pool")
	if r.size() != 1:
		return ["starter_pool: %d rows, want 1" % r.size()]
	var v: Dictionary = r[0].value
	var seen := []
	var all: Array = v.get("sets", []).map(func(s): return [s, false])
	all.append([v.get("elites", {}), true])
	for e in all:
		var s: Dictionary = e[0]
		var nm := String(s.get("id", "elites"))
		if e[1] == false:
			if not (s.get("id") is String) or String(s.id).is_empty() or seen.has(s.id):
				out.append("starter_pool: a set without an id, or twice (%s)" % nm)
			seen.append(s.get("id"))
		if not (s.get("source") is String) or String(s.source).is_empty():
			out.append("%s: no source" % nm)
		if not (s.get("skills") is Dictionary):
			out.append("%s: skills is not a profession map" % nm)
			continue
		if s.skills.is_empty():  # spec: every set is sourced from data, none left empty
			out.append("%s: no skills" % nm)
		for p in s.skills:
			if not (p.is_valid_int() and int(p) >= 1 and int(p) <= 10) or not (s.skills[p] is Array):
				out.append("%s: %s is not a profession 1-10 with a list" % [nm, p])
				continue
			for id in s.skills[p]:
				var t = tab.get(str(int(id)))
				if t == null:
					out.append("%s: skill %s is not in the skill table" % [nm, str(id)])
				elif e[1] != ("elite" in t.get("special", [])):
					out.append("%s: skill %s is %san elite" % [nm, str(id), "not " if e[1] else ""])
				elif int(t.profession) != int(p) and int(id) != 2:
					out.append("%s: skill %s is of profession %d, listed under %s" % [nm, str(id), int(t.profession), p])
	var el: Dictionary = v.get("elites", {}).get("skills", {})  # L1b: the starter elites, three of each profession, none missing
	for p in range(1, 11):
		if not el.has(str(p)):
			out.append("elites: profession %d is missing" % p)
		elif el[str(p)].size() != 3:
			out.append("elites: profession %d has %d, want 3" % [p, el[str(p)].size()])
	return out
