extends Node
## First run (docs/INSTALLER.md): check the user's game install read-only, then convert on a worker thread. Nothing is
## written to the game folder; the cache goes under user:// (%APPDATA%\opengw or ~/.local/share/opengw).

const Dat := preload("res://archive.gd")

signal finished(ok: bool)

var _conv = null
var _convs := []  # PF-3: one converter per part group running at once (map | tables + text); _conv = [0]
var _shown = null  # the converter whose progress is logged
var _stamp_lock := Mutex.new()  # version.txt is read, changed and written per part, from the groups' threads
var _err := ""
var _thread: Thread = null


static func check(dir: String) -> String:
	## "" if dir holds a readable game archive (found by its magic, archive.gd find). Opens files for reading only.
	if dir.is_empty() or not DirAccess.dir_exists_absolute(dir):
		return "folder not found: %s" % dir
	if Dat.find(dir).is_empty():
		return "no game files in %s. Pick the folder with the game's .exe and .dat files." % dir
	return ""


static func inside(dir: String) -> String:
	## A folder directly inside dir that holds a game archive (the user picked one level too high, e.g. Steam's
	## steamapps/common), or "".
	if dir.is_empty() or not DirAccess.dir_exists_absolute(dir) or check(dir) == "":
		return ""
	for sub in DirAccess.get_directories_at(dir):
		if not Dat.find(dir.path_join(sub), true).is_empty():
			return dir.path_join(sub)
	return ""


static func detect() -> PackedStringArray:
	## Valid game installs found in the usual places, best first: every folder of every Steam library
	## (libraryfolders.vdf, steamapps/common/*/), then the top-level folders of Program Files (Wine on Linux).
	## Read-only; a folder counts when it holds a .dat archive (magic check), so no folder name is assumed.
	var steams: Array[String] = []
	var direct: Array[String] = []  # folders whose subfolders are candidates
	if OS.get_name() == "Windows":
		for pf in [OS.get_environment("ProgramFiles(x86)"), OS.get_environment("ProgramFiles")]:
			if pf:
				steams.append(pf.path_join("Steam"))
				direct.append(pf)
		steams.append(_reg("HKCU\\Software\\Valve\\Steam", "SteamPath"))
	else:
		var home := OS.get_environment("HOME")
		steams.append_array([home.path_join(".local/share/Steam"), home.path_join(".steam/steam"),
			home.path_join(".var/app/com.valvesoftware.Steam/.local/share/Steam")])
		for pf in ["Program Files (x86)", "Program Files"]:
			direct.append(home.path_join(".wine/drive_c").path_join(pf))
	var commons: Array[String] = []  # steamapps/common of every library, in order
	for s in steams:
		if s.is_empty():
			continue
		var libs: Array[String] = [s]
		var vdf := FileAccess.get_file_as_string(s.path_join("steamapps/libraryfolders.vdf"))
		for m in RegEx.create_from_string('"path"\\s+"([^"]+)"').search_all(vdf):
			libs.append(m.get_string(1).replace("\\\\", "\\"))
		for lib in libs:
			commons.append(lib.path_join("steamapps/common"))
	var out := PackedStringArray()
	var seen := {}  # ~/.steam/steam is usually a link to ~/.local/share/Steam: same archive size + date = same install
	for parent in commons + direct:
		if parent.is_empty() or not DirAccess.dir_exists_absolute(parent):
			continue
		for sub in DirAccess.get_directories_at(parent):
			var dir := parent.path_join(sub)
			var arcs := Dat.find(dir, true)
			if arcs.is_empty():
				continue
			var key := "%d/%d" % [FileAccess.get_size(arcs[0]), FileAccess.get_modified_time(arcs[0])]
			if not seen.has(key):
				seen[key] = true
				out.append(dir)
	return out


static func listed() -> Array:
	## The modules the Modules menu shows: not the dev-only ones (manifest dev: true), which --mods and the config still turn on.
	return preload("res://content.gd").modules().filter(func(m): return not m.get("dev", false))


static func _toggle(list: Array, id: String, on: bool) -> Array:
	## list with id on (last) or off. A package brings the modules it requires; off, it takes along those nothing else enabled requires,
	## and a module off takes the enabled packages that require it.
	var C := preload("res://content.gd")
	var out := list.filter(func(m): return m != id)
	var need: Array = C.manifest(id).get("requires", {}).keys() if C.manifest(id).get("kind") == "package" else []
	if on:
		out.append_array(need.filter(func(r): return not r in out))
		out.append(id)
	else:
		var gone := [id]  # a package needing a package needing the module goes too: repeat until nothing more drops
		var more := true
		while more:
			var deps := out.filter(func(o): return C.manifest(o).get("kind") == "package" and not o in gone and gone.any(func(g): return C.manifest(o).get("requires", {}).has(g)))
			for p in deps:
				print("opengw data: module %s off also turns off package %s (it requires %s)" % [id, p, gone.filter(func(g): return C.manifest(p).get("requires", {}).has(g))[0]])
			gone.append_array(deps)
			more = not deps.is_empty()
		out = out.filter(func(m): return not m in gone)
		out = out.filter(func(m): return not m in need or out.any(func(o): return C.manifest(o).get("requires", {}).has(m)))
	return out


static func _set_module(id: String, on: bool) -> void:
	## Remember a module checkbox in opengw.cfg, and turn it on or off for this run now (Game.mods, the list Content reads).
	## A --mods=a,b launch sets Game.mods for the run, so without this a tick would never reach it.
	var cfg := ConfigFile.new()
	preload("res://save.gd").cfg_load(cfg, "user://opengw.cfg")
	var mods: Array = cfg.get_value("modules", "enabled", preload("res://game.gd").mods.duplicate())  # first tick saves the --mods defaults too
	mods = _toggle(mods, id, on)
	cfg.set_value("modules", "enabled", mods)
	if preload("res://settings.gd").persist:  # a scripted run never writes the user's opengw.cfg
		preload("res://save.gd").cfg_save(cfg, "user://opengw.cfg")
	var session: Array = preload("res://game.gd").mods
	session.assign(preload("res://content.gd").resolve_mods(_toggle(session, id, on)))  # conflicts and order hold now, not at the next start
	preload("res://content.gd").reset()
	print("opengw data: module %s %s" % [id, "on" if on else "off"])


static func _reg(key: String, value: String) -> String:
	var out := []
	if OS.execute("reg", ["query", key, "/v", value], out) != 0:
		return ""
	var m := RegEx.create_from_string(value + "\\s+REG_\\w+\\s+(.+)").search("".join(out))
	return m.get_string(1).strip_edges() if m else ""


func _exit_tree() -> void:
	## Quitting mid-conversion: stop the worker and wait for it (a running Thread must not be freed). The cache
	## is incomplete then (terrain.json is written last), so the next start converts again.
	if _thread:
		for c in _convs:
			c.cancel = true
		_thread.wait_to_finish()


static func _peak_mb() -> int:  # process peak resident memory (VmHWM, Linux); else the allocator peak (0 in release)
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		return OS.get_static_memory_peak_usage() >> 20
	for line in f.get_buffer(65536).get_string_from_utf8().split("\n"):  # /proc reports length 0: get_as_text reads nothing
		if line.begins_with("VmHWM:"):
			return int(line.split(":")[1].strip_edges().split(" ")[0]) >> 10
	return 0


func _work(map_id: int, cache: String, map_only: bool, force: bool) -> void:
	## Worker thread: touches only the converters and files under the cache. Converts the map unless it is current, and
	## the cache-wide parts whose stamps are old (convert.gd PARTS, PF-2); force (--reconvert): everything. map_only: the
	## cache-wide parts are already current, so a newly visited zone converts just its map. PF-3: the map
	## and the client exe tables (then text, which converts the blocks they name) write separate files, so the two
	## groups run at once, each on its own converter (their per-instance state: memo, progress, perf).
	var parts: Array = _conv.CACHE_PARTS if force else [] if map_only else _conv.stale_parts(cache)
	var groups := []
	if force or not _conv.map_current(cache.path_join("maps/%d" % map_id)):
		groups.append([["map", "convert_map", [map_id, cache]]])
	var tables := []
	for p in ["skills", "maps", "attributes", "text"]:
		if p in parts:
			tables.append([p, "convert_" + p, [cache]])
	if tables:
		groups.append(tables)
	print("opengw data: converting %s" % " | ".join(groups.map(func(g): return ", ".join(g.map(func(s): return s[0])))))
	for k in groups.size():
		groups[k] = [_convs[k], groups[k]]
	var threads := []
	for k in range(1, groups.size()):
		var th := Thread.new()
		th.start(_group.bind(groups[k][0], groups[k][1], cache))
		threads.append(th)
	var errs := [_group(groups[0][0], groups[0][1], cache)] if groups else []
	for th in threads:
		errs.append(th.wait_to_finish())
	_err = ""
	for e in errs:
		if _err.is_empty() and not e.is_empty():
			_err = e


func _group(conv, steps: Array, cache: String) -> String:
	## One group's parts in order on one converter; a part's stamp once it converted (a map carries its own, terrain.json
	## map_stamp). The first error stops the group.
	for s in steps:
		var t := Time.get_ticks_msec()
		var err: String = conv.callv(s[1], s[2])
		print("opengw perf: convert %s %d ms, peak %d MB%s" % [s[0], Time.get_ticks_msec() - t, _peak_mb(), " (%s)" % ", ".join(conv.perf.keys().map(
			func(k): return "%s %d ms" % [k, conv.perf[k]])) if conv.perf else ""])
		conv.perf.clear()
		if not err.is_empty():
			return err
		if s[0] != "map":
			_stamp_lock.lock()
			conv.stamp_part(cache, s[0])
			_stamp_lock.unlock()
	return ""


func convert(dir: String, map_id: int, cache: String, map_only := false, force := false) -> String:
	## Convert the map and the character on a worker thread; the bar follows convert.gd's progress. "" or an error.
	_conv = load("res://convert.gd").open(dir)  # opened here, on the main thread (the archive's shared code table)
	_convs = [_conv, load("res://convert.gd").open(dir), load("res://convert.gd").open(dir)]
	_shown = _conv
	_thread = Thread.new()
	_thread.start(_work.bind(map_id, cache, map_only, force))
	var t0 := Time.get_ticks_msec()
	var last := -1
	while _thread.is_alive():
		if int(_shown.progress * 10) != last:  # a log line every 10 %
			last = int(_shown.progress * 10)
			print("opengw data: converting %d%%: %s" % [last * 10, _shown.step])
		await get_tree().create_timer(0.1).timeout
	_thread.wait_to_finish()
	_thread = null
	print("opengw data: converted in %.1f s on a worker thread (no Python)%s" % [(Time.get_ticks_msec() - t0) / 1000.0,
		"" if _err.is_empty() else ", error: " + _err])
	return _err
