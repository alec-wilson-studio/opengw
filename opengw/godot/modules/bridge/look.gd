extends RefCounted
## Bridge look: --look=<id> says the player plays that heroes row (demo.sh passes the id it launched; the character itself, look, items and the bar's
## icons, is a DB row demo.sh writes from the same row, so the bridge sends nothing for it). From the 0x90 the row's bar ids and weapon go on the
## engine's player, so a press (cast.gd) finds its skill. An id with no row leaves the player's own.
## No --look: the character is chosen on the client's own screen, and the first 0x90's profession names the row, the default_unlocked one of that
## profession (one each for 1 to 6; another profession has none and the player keeps its own). It is kept for the process (chosen), so the later
## zone loads know it before their 0x90, as a launch arg's.
## A row with a body (an NPC's 0x56 file and flags, its 0x57 files; route 4) is worn from the zone's first frame: until the 0x90 the relay gets it
## as notes with the player's others (0xAE [0, npc], then that npc's 0x56 and 0x57) and sends it with the player's 0x20 at each load. Sent at ready,
## 5 s after the 0x90, a fast client drew the default body first (the -n0). The load whose 0x90 chose the row had no notes for it: there the
## bridge sends it itself, once the player's agent is adopted (owed; bridge _go). Flag 4 with no files sends nothing (F20: a shell alone draws as k2's
## white box). The character screen keeps the DB look (run look1).

const Content := preload("res://content.gd")
const Game := preload("res://game.gd")

var n  # the bridge node
var cfg: Dictionary = Content.value("look", {}).duplicate()
var roster: Dictionary = Content.value("roster", {})  # the heroes module's (bridge runs load it)
var pick := ""  # the heroes row id begin() took; "" is none
var _began := false
var owed = null  # the Players entry whose 0x90 chose the row at this load: its body went in no notes, so _go sends it (then null)
static var chosen := ""  # no --look: the row the first 0x90's profession took, for the process (a zone load builds a new bridge node)


func _init(node) -> void:
	n = node


func asked() -> Array:
	## The ids --look= names: none is no launch arg (the 0x90 chooses)
	return Array(OS.get_cmdline_user_args()).filter(func(a): return a.begins_with("--look=")).map(func(a): return a.trim_prefix("--look="))


func row() -> Dictionary:
	var ask := asked()
	for id in ask if not ask.is_empty() else [chosen]:
		for r in roster.get("heroes", []):
			if r.id == id and not r.has("tbd"):  # a tbd row (author has yet to record it) is no row to play
				return r
	return {}


func name_of(id: String) -> String:
	## A hero's shown name: its line "<id> <name>" in the file --hero-names= names (demo.sh: the bundle's hero-names.txt, local, never in git), else ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hero-names="):
			for line in FileAccess.get_file_as_string(a.trim_prefix("--hero-names=")).split("\n"):
				if line.get_slice(" ", 0) == id:
					return line.trim_prefix(id).strip_edges().left(16)
	return ""


func begin(e, prof := 0) -> void:
	## e: the Players entry whose 0x90 it is (its bar and weapon take the row); prof: that 0x90's profession (0: a test's fake one, which chooses nothing).
	if not _began and chosen == "" and prof > 0 and asked().is_empty():
		var open: Array = roster.get("heroes", []).filter(func(x): return x.get("default_unlocked") and not x.has("tbd") and int(x.profession) == prof)
		if not open.is_empty():
			chosen = open[0].id
			owed = e
			print("opengw bridge: no --look: the 0x90's profession %d plays heroes row %s" % [prof, chosen])
	var r := row()
	if _began or r.is_empty():
		if not _began and not asked().is_empty():
			print("opengw bridge: --look names no heroes row (or a tbd one), no bar set")
		_began = true
		return
	_began = true
	pick = r.id
	var p = e.agent
	if r.has("weapon"):
		e.state.equipped["weapon"] = r.weapon  # a bar of hammer skills needs the hammer in the engine's hand
	var bar: Array = r.get("bar", [])
	for i in bar.size():
		var id := int(bar[i])
		if not e.state.learned.has(id):
			e.state.learned.append(id)
		while p.bar.size() <= i:
			p.bar.append(0)
		p.bar[i] = id


func notes() -> Array:
	## The body's notes for the relay, [header, fields] each; [] with no body, or one owing its 0x57 files.
	return body(row(), int(cfg.npc), 0)


func body(r: Dictionary, npc: int, agent: int, name := []) -> Array:
	## heroes row r's body as npc on agent: 0xAE [agent, npc], 0x56, 0x57 (the player's, the ally's and the exit npc's, one path)
	var b: Dictionary = r.get("body", {})
	var files: Array = b.get("files", [])
	if b.is_empty() or (int(b.flags) & 4 and files.is_empty()):
		return []
	var def: Array = n.npc_def(npc, int(b.file), int(r.profession), int(b.level), int(b.flags), name)
	def[3] = int(b.get("scale", def[3]))  # live's own where it is not the default
	var out := [[0xAE, [agent, npc]], [0x56, def]]
	if not files.is_empty():
		out.append([0x57, [npc, files.size()] + files + [0, 0, 0, 0, 0, 0, 0, 0].slice(files.size())])
	return out
