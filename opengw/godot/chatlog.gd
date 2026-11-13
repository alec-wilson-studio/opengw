extends Node
## The chat log and its commands: dialogue, quest updates, loot, XP and system lines, plus combat lines (damage dealt and
## taken, conditions). Scrollback of the last chat_limits scrollback lines; the slash commands run from _send.
## Anything posts with ChatLog.post(kind, text): engine wording, names from the data.

const Content := preload("res://content.gd")

static var lines: Array = []  # [kind, text], oldest first (this run)
static var rev := 0  # bumps on every post
static var history: Array[String] = []  # CI-3: lines sent (newest last)
var _stuck_at := -100000  # ms of the last /stuck
var _req_id := ""  # the open /mod, /idea or /bugfix request id ("" when none)
var _req_kind := ""  # its kind: mod, idea or bugfix
var _req_dir := ""  # its absolute folder (request.txt, then the state files: queued, ready, failed, ...)
var _req_at := 0  # ms when it was sent
var _req_seq := 0  # makes ids unique within a second
var _req_poll := 0.0  # seconds since the last look at the open request
var _req_last := ""  # the last request's folder (/retry sends it again)
var _req_queued := false  # the queued line has been posted for the open request
const DEV_CMDS := ["mod", "idea", "bugfix", "status", "cancel", "retry", "rig"]  # dev builds only (devmenu)
const RIG_CAP := "chat_rig_cap"  # knob ids: turns a day (rig.cfg is not built yet) ...
const RIG_IDLE := "chat_rig_idle_s"  # ... the toggle turns off after this long (s) with no turn
const RIG_TIMEOUT := "chat_rig_timeout_s"  # ... a turn with no reply in this long (s) fails ("no answer"); the toggle stays on
const RIG_KEEP := "chat_rig_keep_s"  # ... a thread is resumed within this many seconds of its last turn
var _rig := false  # Rig on: plain lines go to the router seat (dev builds only)
var _rig_dir := ""  # the thread folder: rig_root()/<id>/ (absolute)
var _rig_open := 0  # the turn waiting for out-NNNN.txt or failed-NNNN.txt (0 when none)
var _rig_at := 0  # ms when that turn was sent
var _rig_last := 0  # ms of the last turn or toggle, for the idle timeout
var _rig_poll := 0.0  # seconds since the last look at the open turn
const REQ_LABEL := {"mod": "Mod request", "idea": "Idea", "bugfix": "Bugfix request"}  # the chat wording per kind
# a request ends in a state within knob chat_req_timeout_<kind> minutes of being sent
# CI-1: local commands (engine wording): opengw-core/chat_commands.json
static var COMMANDS: Dictionary:
	get: return Content.data("chat_commands")


static func limit(key: String, def: int, top: int) -> int:
	## constants.json chat_limits (scrollback, history): any count from 1 up to top.
	return clampi(int(Content.value("chat_limits", {}).get(key, def)), 1, top)


static func post(kind: Variant, text: String) -> void:
	## kind: a name (dialogue, quest, loot, xp, combat, system) or a channel number 0..14 (constants.json chat_channels; a row with "hidden": true is never shown).
	if kind is int:
		var rows: Array = Content.value("chat_channels", [])
		if kind >= 0 and kind < rows.size() and rows[kind].get("hidden", false):
			return
	lines.append([kind, text, Time.get_time_string_from_system().left(5)])  # CL-1: HH:MM it was posted
	while lines.size() > limit("scrollback", 512, 100000):
		lines.pop_front()
	rev += 1


static func template_line(code: String) -> String:
	## TM-4: the chat line for a template code (only base64 characters reach the links: decode() checked them).
	var tp := preload("res://template.gd").decode(code)
	if tp.is_empty():
		return code.replace("[", "[lb]")
	var C := preload("res://content.gd")
	var who: String = C.profession_name(int(tp.primary)) + ("/" + C.profession_name(int(tp.secondary)) if int(tp.secondary) else "")
	return "Template (%s): [url=load:%s]Load[/url]  [url=save:%s]Save[/url]" % [who, code, code]


static func age_line() -> String:
	## CI-2: /age, in whole minutes and hours.
	var Game := preload("res://game.gd")
	var here := int((Time.get_ticks_msec() - Game.zone_since) / 60000.0)
	var total := int(Game.me.played_s / 60.0)
	return "You have been in this area for %d minute%s. You have played this character for %d hour%s %d minute%s." % [
		here, "" if here == 1 else "s", total / 60, "" if total / 60 == 1 else "s", total % 60, "" if total % 60 == 1 else "s"]


func _send(text: String) -> void:
	text = text.strip_edges()
	if text.is_empty():
		return
	if history.is_empty() or history[-1] != text:  # CI-3: the same line twice is kept once
		history.append(text)
		while history.size() > limit("history", 50, 10000):
			history.pop_front()
	if not text.begins_with("/") and not " " in text and not preload("res://template.gd").decode(text).is_empty():
		post("template", text)  # TM-4: a template code pasted in chat (wiki "Skill template": shared in the chat window)
		return
	if not text.begins_with("/"):
		var who := String(preload("res://game.gd").me.look.get("name", ""))
		post("dialogue", "%s: %s" % [who if who else "You", text])  # local only: there is no one else to hear it
		if _rig:
			_rig_turn(text)  # S4: with Rig on, a plain line goes to the router seat
		return
	var cmd := text.substr(1).get_slice(" ", 0).to_lower()
	print("opengw ui: chat command /%s" % cmd)
	match cmd:
		"help":
			for c in COMMANDS:
				if c in DEV_CMDS and not Content.dev_build():  # listed only where it works
					continue
				post("system", "/%s: %s" % [c, COMMANDS[c]])
		"clear":
			lines.clear()
			rev += 1
		"stuck":
			_stuck()
		"resign":
			_resign()
		"restorestorage":  # SV-3: an unreadable storage.json from its newest backup, on request only
			post("system", preload("res://storage.gd").restore_backup())
		"age":
			post("system", age_line())
		"mod", "idea", "bugfix", "status", "cancel", "retry", "rig":
			_dev_cmd(cmd, text.substr(cmd.length() + 1).strip_edges())
		"roll":  # E-4: our own wording
			var top := int(text.get_slice(" ", 1)) if text.get_slice_count(" ") > 1 else 100
			top = clampi(top, 1, 1000000) if top > 0 else 100
			var who := String(preload("res://game.gd").me.look.get("name", ""))
			var got := preload("res://game.gd").roll_int(1, top)
			post("system", ("%s rolls %d (1 to %d)." % [who, got, top]) if who else "You roll %d (1 to %d)." % [got, top])
		"sit", "kneel", "cheer", "wave", "bow", "laugh", "dance":  # E-1/E-3/E-4 emotes: the same command again stands you up
			var p = get_tree().get_first_node_in_group("player")
			if p and p.get("sitting") and p.get("emote") == cmd:
				p.stand("/" + cmd)
			elif p and p.has_method("start_emote"):
				var why: String = p.start_emote(cmd)
				if why:
					post("system", "/%s: can't now, %s" % [cmd, why])
		_:
			var said: Array = preload("res://hooks.gd").each("chat_cmd", [cmd, text.substr(cmd.length() + 1).strip_edges()]).filter(func(s): return s)  # a module's command
			post("system", said[0] if said else "Unknown command /%s (try /help)" % cmd)


func _resign() -> void:
	## RS-1, as the original: in an explorable you resign; once every party member has, the party returns to the
	## last outpost. Heroes and henchmen always agree, so on your own it is at once. No death penalty here (an open
	## decision); health and energy fill on arrival as after any map change.
	var Game := preload("res://game.gd")
	var p = get_tree().get_first_node_in_group("player")
	if p == null:
		return
	if p.outpost:
		post("system", "/resign: only outside a town or outpost")
		return
	var to: String = Game.me.last_outpost if Game.me.last_outpost else (Game.me.visited[-1] if Game.me.visited else "")
	if to == "":
		post("system", "/resign: no outpost to return to")
		return
	var who := Content.txt(Game.me.look.get("name", ""))
	post("system", "%s has resigned." % who if who else "You have resigned.")
	print("opengw zone: /resign: the party has resigned, %s -> %s" % [Game.zone, to])
	post("system", "Your party has resigned. Returning to the outpost.")
	Game.me.carry = p.carry()
	Game.arrive = null  # main.gd puts you at the outpost's arrival point, as map travel does
	Game.zone = to
	get_tree().reload_current_scene.call_deferred()  # the loading screen left with the UI: the reload stays


func _stuck() -> void:
	var p = get_tree().get_first_node_in_group("player")
	if p == null:
		return
	if Time.get_ticks_msec() - _stuck_at < int(Content.knob("chat_stuck_s")) * 1000:
		post("system", "/stuck: wait %d s" % ceili((int(Content.knob("chat_stuck_s")) * 1000 - (Time.get_ticks_msec() - _stuck_at)) / 1000.0))
		return
	_stuck_at = Time.get_ticks_msec()
	var to: Vector3 = p.nearest_walkable(p.global_position)  # as a shrine respawn places you (player.gd)
	print("opengw ui: /stuck moved %.1f m to %s" % [p.global_position.distance_to(to), to])
	p.global_position = to
	p.velocity = Vector3.ZERO
	post("system", "Moved to the nearest walkable ground")


func _dev_cmd(cmd: String, arg: String) -> void:
	## The request commands are for dev builds only (devmenu), like the rest of the builder's work.
	if not Content.dev_build():
		post("system", "Unknown command /%s (try /help)" % cmd)
		return
	match cmd:
		"status":
			_status()
		"cancel":
			_cancel()
		"retry":
			_retry()
		"rig":
			_rig_cmd(arg)
		_:
			_req(cmd, arg)


func _req(kind: String, req: String) -> void:
	## /mod, /idea, /bugfix: spool the request in req_root()/<id>/ (tools/req.sh <kind>), then watch it.
	if req.is_empty():
		post("system", "usage: /%s <%s>" % [kind, "what you want changed" if kind == "mod" else "text"])
		return
	if req.length() > int(Content.knob("chat_req_max")):
		post("system", "/%s: too long (%d characters at most)" % [kind, int(Content.knob("chat_req_max"))])
		return
	if _req_id:
		post("system", "%s %s still open." % [REQ_LABEL[_req_kind], _req_id])
		return
	if tools_dir().is_empty():
		post("system", tools_missing())
		return
	_req_seq += 1
	var id := "%d-%d" % [int(Time.get_unix_time_from_system()), _req_seq]
	var dir := req_root().path_join(id)
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("request.txt"), FileAccess.WRITE)
	f.store_string(req)  # the text goes in a file only: never into a shell string
	f.close()
	FileAccess.open(dir.path_join("kind"), FileAccess.WRITE).store_string(kind)
	if kind == "mod":
		FileAccess.open(dir.path_join("profession"), FileAccess.WRITE).store_string(profession_text())
	var pk := newest_packet()  # D6: the newest bug packet (/dev packet), if any: one line, its folder
	if pk != "" and kind != "idea":
		FileAccess.open(dir.path_join("packet"), FileAccess.WRITE).store_string(pk + "\n")
	_spool(kind, id, dir)
	_req_id = id
	_req_kind = kind
	_req_dir = dir
	_req_last = dir
	_req_at = Time.get_ticks_msec()
	_req_queued = false
	var wait := "Queued for processing." if kind == "idea" else "Waiting for the builder."
	post("system", "%s %s sent. %s" % [REQ_LABEL[kind], id, wait])


## The /mod builder's profession file: the requester's primary id, then "<id> <name>" for 1..10 (names read at run time, never in git).
func profession_text() -> String:
	var lines := [str(preload("res://game.gd").profession())]
	for p in range(1, 11):
		lines.append("%d %s" % [p, Content.profession_name(p)])
	return "\n".join(lines) + "\n"


static func newest_packet() -> String:
	## D6: the absolute path of the newest user://packets/<time>/ folder made in the last 15 minutes (so an old one is not attached), or "".
	var all := Array(DirAccess.get_directories_at("user://packets"))
	all.sort()
	var root := ProjectSettings.globalize_path("user://packets")
	return root.path_join(all[-1]) if all and Time.get_unix_time_from_system() - FileAccess.get_modified_time(root.path_join(all[-1])) < 900 else ""


## Where the request folders live: OPENGW_REQ_DIR when set (a folder shared with the forge's rig), else user://req.
## The Rig threads go in its rig/ folder, so they keep its group and ACL; without it they are user://rig.
static func req_root() -> String:
	var env := OS.get_environment("OPENGW_REQ_DIR")
	return env.simplify_path() if not env.is_empty() else ProjectSettings.globalize_path("user://req")


static func rig_root() -> String:
	var env := OS.get_environment("OPENGW_REQ_DIR")
	return env.simplify_path().path_join("rig") if not env.is_empty() else ProjectSettings.globalize_path("user://rig")


## The tools folder, in order: OPENGW_TOOLS, the playtest layout (../tools beside the game folder), the repo checkout.
## "" when none of them has req.sh; tools_missing() says which were tried.
static func tools_dir() -> String:
	for dir in tools_candidates():
		if FileAccess.file_exists(dir.path_join("req.sh")):
			return dir
	return ""


static func tools_candidates() -> Array:
	var out: Array = []
	var env := OS.get_environment("OPENGW_TOOLS")
	if not env.is_empty():
		out.append(env.simplify_path())
	out.append(OS.get_executable_path().get_base_dir().path_join("../tools").simplify_path())
	out.append(ProjectSettings.globalize_path("res://../tools").simplify_path())
	return out


static func tools_missing() -> String:
	return "tools not found: %s" % ", ".join(tools_candidates())


static func _spool(kind: String, id: String, dir: String) -> void:
	OS.create_process("/bin/bash", [tools_dir().path_join("req.sh"), kind, id, dir])


func _req_has(name: String) -> bool:
	return FileAccess.file_exists(_req_dir.path_join(name))


func _req_file(name: String) -> String:
	return FileAccess.get_file_as_string(_req_dir.path_join(name)).strip_edges() if _req_has(name) else ""


func _req_close() -> void:
	_req_id = ""


func _req_watch() -> void:
	## Every 2 s while a request is open: failed or refused ends it, ready ends it (a mod applies; an idea or a bugfix is reported),
	## queued is posted once, and the timeout for its kind ends a request that never got that far.
	var label: String = REQ_LABEL[_req_kind]
	if _req_has("failed"):
		post("system", "%s %s failed: %s" % [label, _req_id, _req_file("failed")])
		_req_close()
	elif _req_has("refused"):
		post("system", "%s %s refused: %s" % [label, _req_id, _req_file("refused")])
		_req_close()
	elif _req_has("ready"):
		_req_ready()
	elif _req_has("queued") and not _req_queued:
		_req_queued = true
		post("system", "%s %s queued: %s" % [label, _req_id, _req_file("queued")])
	elif Time.get_ticks_msec() - _req_at > int(Content.knob("chat_req_timeout_" + _req_kind)) * 60 * 1000:
		post("system", "%s %s timed out" % [label, _req_id])
		FileAccess.open(_req_dir.path_join("failed"), FileAccess.WRITE).store_string("timed out")
		_req_close()


func _req_ready() -> void:
	var label: String = REQ_LABEL[_req_kind]
	var id := _req_id
	var text := _req_file("ready")
	var queued := _req_file("queued")
	var summary := _req_file("change.txt").get_slice("\n", 1)  # a bugfix's line 2: its one-line summary
	_req_close()
	match _req_kind:
		"mod":
			if text.is_empty() or Content.module_dir(text).is_empty():
				post("system", "Mod request %s failed: no module %s" % [id, text])
				return
			post("system", "Mod ready: %s. Applying." % text)
			preload("res://setup.gd")._set_module(text, true)  # opengw.cfg and this run's list; also clears the content cache
			if not FileAccess.file_exists(Content.module_dir(text).path_join("skills.json")):
				post("system", "UI registered: %s. Element types show once a screen places them." % text)  # no records to reload, so no rezone
				return
			get_tree().reload_current_scene.call_deferred()  # rezone: the open map reloads its data
		"idea":
			post("system", "%s %s queued: %s" % [label, id, queued])
		"bugfix":
			post("system", "Bugfix %s ready: %s (the forge lead merges it by hand)" % [id, summary])
		_:
			post("system", "%s %s ready: %s" % [label, id, text])


func _rig_cmd(arg: String) -> void:
	## /rig toggles Rig; /rig new starts a new thread (otherwise a thread from the last 24 h is resumed).
	if arg == "new":
		_rig_set(true, true)
	else:
		_rig_set(not _rig, false)


func _rig_set(on: bool, fresh: bool) -> void:
	if not on:
		_rig_off("Rig off.")
		return
	_rig = true
	_rig_dir = _rig_thread(fresh)
	_rig_last = Time.get_ticks_msec()
	post("system", "Rig on: plain lines go to the rig. Slash commands still work.")


func _rig_off(reason: String) -> void:
	## One line in chat: the reason says why (the toggle, the cap, the idle timeout).
	_rig = false
	_rig_open = 0
	post("system", reason)


func _rig_idle() -> void:
	## Rig turns itself off after chat_rig_idle_s with no turn and no reply pending.
	if _rig and not _rig_open and Time.get_ticks_msec() - _rig_last > int(Content.knob(RIG_IDLE)) * 1000:
		_rig_off("Rig off: no turn for %d minutes." % (int(Content.knob(RIG_IDLE)) / 60))


func _rig_tag() -> String:
	return "%d/%d" % [_rig_count_today(), int(Content.knob(RIG_CAP))]


func _rig_thread(fresh: bool) -> String:
	## The thread folder: the last one if it had a turn within a day, else a new folder named by its start time.
	var root := rig_root()
	DirAccess.make_dir_recursive_absolute(root)
	var last := root.path_join("last")
	var recent := FileAccess.file_exists(last) and Time.get_unix_time_from_system() - FileAccess.get_modified_time(last) < Content.knob(RIG_KEEP)
	if not fresh and recent:
		return FileAccess.get_file_as_string(last).strip_edges()
	var stamp := str(int(Time.get_unix_time_from_system() * 1000))  # ms: two threads can start in one second
	var dir := root.path_join(stamp)
	while DirAccess.dir_exists_absolute(dir):
		stamp += "_"
		dir = root.path_join(stamp)
	DirAccess.make_dir_recursive_absolute(dir)
	FileAccess.open(last, FileAccess.WRITE).store_string(dir)
	return dir


func _rig_count_today() -> int:
	## The daily turn count, kept in rig_root()/count.txt as "<date> <n>".
	var parts := FileAccess.get_file_as_string(rig_root().path_join("count.txt")).strip_edges().split(" ")
	if parts.size() == 2 and parts[0] == Time.get_date_string_from_system():
		return int(parts[1])
	return 0


func _rig_bump() -> void:
	DirAccess.make_dir_recursive_absolute(rig_root())
	FileAccess.open(rig_root().path_join("count.txt"), FileAccess.WRITE).store_string(
		"%s %d" % [Time.get_date_string_from_system(), _rig_count_today() + 1])


func _rig_next() -> int:
	var n := 0
	for f in DirAccess.get_files_at(_rig_dir):
		if f.begins_with("in-"):
			n += 1
	return n + 1


func _rig_turn(text: String) -> void:
	## One plain line to the router seat: in-NNNN.txt, then rig.sh. One turn open at a time; the cap turns Rig off.
	if _rig_open:
		post("system", "rig is answering... (one line at a time)")
		return
	if _rig_count_today() >= int(Content.knob(RIG_CAP)):
		_rig_off("rig: the daily cap of %d turns is reached; Rig is off until tomorrow." % int(Content.knob(RIG_CAP)))
		return
	var tools := tools_dir()
	if tools.is_empty():
		post("system", tools_missing())
		return
	var n := _rig_next()
	FileAccess.open(_rig_dir.path_join("in-%04d.txt" % n), FileAccess.WRITE).store_string(text.left(500))  # the text goes in a file only
	FileAccess.open(rig_root().path_join("last"), FileAccess.WRITE).store_string(_rig_dir)
	OS.create_process("/bin/bash", [tools.path_join("rig.sh"), _rig_dir, str(n)])
	_rig_open = n
	_rig_at = Time.get_ticks_msec()
	_rig_last = _rig_at
	_rig_poll = 0.0
	_rig_bump()
	post("system", "rig: working...")


func _rig_watch() -> void:
	## Every 2 s while a turn is open: out-NNNN.txt is the reply, failed-NNNN.txt the reason, else the 3-minute timeout.
	var out := _rig_dir.path_join("out-%04d.txt" % _rig_open)
	var failed := _rig_dir.path_join("failed-%04d.txt" % _rig_open)
	if FileAccess.file_exists(out):
		var reply := FileAccess.get_file_as_string(out).strip_edges()
		if reply.length() > int(Content.knob("chat_reply_max")):
			reply = reply.left(int(Content.knob("chat_reply_max"))) + " (more in %s)" % out
		post("system", "rig: " + reply)
		_rig_done()
	elif FileAccess.file_exists(failed):
		post("system", "rig: failed: %s" % FileAccess.get_file_as_string(failed).strip_edges())
		_rig_done()
	elif Time.get_ticks_msec() - _rig_at > int(Content.knob(RIG_TIMEOUT)) * 1000:
		post("system", "rig: failed: no answer")
		_rig_done()


func _rig_done() -> void:
	_rig_open = 0
	_rig_last = Time.get_ticks_msec()


static func _req_state(dir: String) -> String:
	## The newest state file in a request folder ("" when none yet): /status shows it.
	var best := ""
	var when := -1
	for s in ["queued", "building", "ready", "failed", "refused", "applied", "discarded"]:
		var p := dir.path_join(s)
		if FileAccess.file_exists(p) and FileAccess.get_modified_time(p) >= when:
			best = s
			when = FileAccess.get_modified_time(p)
	return best


static func _req_key(id: String) -> int:
	return int(id.get_slice("-", 0)) * 100000 + int(id.get_slice("-", 1))  # the unix time, then the count in that second


func _status() -> void:
	## /status: the open request and the last five, one line each: <id> <kind> <state> <age> <text, 40 characters>.
	var root := req_root()
	var ids := Array(DirAccess.get_directories_at(root)) if DirAccess.dir_exists_absolute(root) else []
	ids = ids.filter(func(i: String) -> bool: return i != "rig")  # the Rig threads live inside OPENGW_REQ_DIR
	ids.sort_custom(func(a: String, b: String) -> bool: return _req_key(a) < _req_key(b))
	ids = ids.slice(-int(Content.knob("chat_recent_requests")))
	if ids.is_empty():
		post("system", "No requests yet.")
	for id in ids:
		var dir: String = root.path_join(id)
		var kind := FileAccess.get_file_as_string(dir.path_join("kind")).strip_edges()
		var state := _req_state(dir)
		var age := int(Time.get_unix_time_from_system()) - int(id.get_slice("-", 0))
		var text := FileAccess.get_file_as_string(dir.path_join("request.txt")).left(40)
		post("system", "%s %s %s %ds %s" % [id, kind, state if state else "sent", age, text])


func _cancel() -> void:
	## /cancel: the open request's folder gets a cancel file (the seat stops), and the chat stops watching it.
	if _req_id.is_empty():
		post("system", "No open request.")
		return
	FileAccess.open(_req_dir.path_join("cancel"), FileAccess.WRITE).store_string("cancel")
	post("system", "%s %s cancelled." % [REQ_LABEL[_req_kind], _req_id])
	_req_close()


func _retry() -> void:
	## /retry: a failed request's folder is sent again, once; a retry file counts the attempts.
	if not _req_id.is_empty():
		post("system", "%s %s still open." % [REQ_LABEL[_req_kind], _req_id])
		return
	if _req_last.is_empty() or _req_state(_req_last) != "failed":
		post("system", "Nothing to retry.")
		return
	if FileAccess.file_exists(_req_last.path_join("retry")):
		post("system", "The last request was already retried once.")
		return
	if tools_dir().is_empty():
		post("system", tools_missing())
		return
	FileAccess.open(_req_last.path_join("retry"), FileAccess.WRITE).store_string("1")
	DirAccess.remove_absolute(_req_last.path_join("failed"))
	var kind := FileAccess.get_file_as_string(_req_last.path_join("kind")).strip_edges()
	var id := _req_last.get_file()
	_spool(kind, id, _req_last)  # the same folder and id
	_req_id = id
	_req_kind = kind
	_req_dir = _req_last
	_req_at = Time.get_ticks_msec()
	_req_queued = false
	post("system", "%s %s sent again." % [REQ_LABEL[kind], id])


func _process(dt: float) -> void:
	if _req_id:
		_req_poll += dt
		if _req_poll >= Content.knob("chat_poll_s"):
			_req_poll = 0.0
			_req_watch()
	if _rig_open:
		_rig_poll += dt
		if _rig_poll >= Content.knob("chat_poll_s"):
			_rig_poll = 0.0
			_rig_watch()
	_rig_idle()
