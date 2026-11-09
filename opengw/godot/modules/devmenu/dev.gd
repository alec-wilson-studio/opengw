extends Node
## Dev verbs (module devmenu): the dispatcher. An action is a row of dev_verbs.json
## (this module's, with every enabled module's merged on top, as any table): {id, group, label, args, fn, note, feature}.
## args, one text per argument: "int lo hi default [step]", "id <list>" (a picker: an ids_<list> method here, else that table's ids;
## the first is the default), "text [default]", "bool [1|0]", "target" (your target). An int bound or default, or a bool default,
## may instead name a value read now (a now_<name> method here: max_level, level, god).
## fn: a public method here, or "<module id>.<method>".
## feature (optional): the verb needs that module feature. The menu's Verbs tab, /dev in chat and the tests all call run();
## each verb logs one "opengw dev:" line (say), as the Cheats page did (DEV-2).

const Game := preload("res://game.gd")  # by path, so a fresh checkout runs without an editor import
const Content := preload("res://content.gd")
const Hooks := preload("res://hooks.gd")
const PartyAI := preload("res://party_ai.gd")
const Players := preload("res://players.gd")
const KINDS := ["int", "id", "text", "bool", "target"]

var main  # main.gd
var last := ""  # the last line said
static var _tail: Tail  # D6: the last log lines, kept from the first dev menu on (the packet writes them)


func _init() -> void:
	if _tail == null:
		_tail = Tail.new()
		OS.add_logger(_tail)


func say(line: String) -> void:
	last = line
	print("opengw dev: " + line)


static func rows() -> Array:
	return Content.data("dev_verbs")


static func row(id: String) -> Dictionary:
	var r: Array = rows().filter(func(x): return x.id == id)
	return r[0] if r else {}


func run(id: String, args := []) -> Variant:
	## The verb with its arguments (values, or the words typed after /dev; missing ones take the row's defaults), checked by
	## the row, then its fn. -> what fn returns, or {error} (said).
	var r := row(id)
	var spec: Array = r.get("args", [])
	if r.is_empty() or args.size() > spec.size():
		return _fail("%s: %s" % [id, "no such verb (/dev lists them)" if r.is_empty() else "takes %d argument(s)" % spec.size()])
	var vals: Array = r.get("pre", []).duplicate()  # pre: constant leading arguments for fn
	for i in spec.size():
		var v = arg(spec[i], args[i] if i < args.size() else null)
		if v is Dictionary:
			return _fail("%s: %s" % [id, v.error])
		vals.append(v)
	var fn: String = r.fn.get_slice(".", r.fn.get_slice_count(".") - 1)
	var on: Object = Content.kit._of(r.fn.get_slice(".", 0)) if "." in r.fn else self
	if on == null or fn.begins_with("_") or not fn in methods(on.get_script()):  # a row reaches script functions only, never the engine's
		return _fail("%s: no function %s" % [id, r.fn])
	last = ""
	var out = on.callv(fn, vals)
	if last == "":
		say("%s: %s" % [id, "done" if out == null else str(out)])  # a verb that said nothing: its result (none: done)
	return out


var fails := 0  # verbs that failed, for a script run


func _fail(line: String) -> Dictionary:
	fails += 1
	say(line)
	return {error = line}


func arg(spec: String, x) -> Variant:
	## One argument by its spec: x (a value, typed text, or null for the default) -> the value, or {error}.
	var w := spec.split(" ", false)
	match w[0]:
		"int":
			var s := str(num(w[3]) if x == null else (int(x) if x is float and x == floorf(x) else x))  # (a JSON step's 3 is 3.0)
			var lo := num(w[1])
			var hi := num(w[2])
			return int(s) if s.is_valid_int() and int(s) >= lo and int(s) <= hi else {error = "%s is not a whole number %d to %d" % [s, lo, hi]}
		"bool":
			var s := str(x if x != null else w.size() > 1 and (w[1] == "1" or (not w[1].is_valid_int() and bool(call("now_" + w[1]))))).to_lower()
			return s in ["true", "on", "1"] if s in ["true", "on", "1", "false", "off", "0"] else {error = "%s is on or off" % s}
		"text":
			return str(x) if x != null else " ".join(w.slice(1))
		"id":
			var all := ids(w[1])
			var v = int(x) if x is float and x == floorf(x) else x  # (a JSON step's 146 is 146.0, as in "int")
			var hit := all.filter(func(e): return v == null or str(e[0]) == str(v))
			return hit[0][0] if hit else {error = "%s is not one of the %d %s" % [x, all.size(), w[1]]}
		"target":
			return main._player.foe
	return {error = "unknown argument kind %s" % w[0]}


func num(w: String) -> int:
	## An int spec's part: a whole number, or a now_<name> value.
	return int(w) if w.is_valid_int() else int(call("now_" + w))


func now_max_level() -> int:
	return Content.max_level()


func now_level() -> int:
	return main._player.level


func now_god() -> bool:
	return Game.god


static func methods(sc: Script) -> Array:
	## A script's own functions with its base scripts' (not the engine's).
	var out := []
	while sc:
		out.append_array(sc.get_script_method_list().map(func(m): return m.name))
		sc = sc.get_base_script()
	return out


func ids(src: String) -> Array:
	## A picker's entries [id, label]: ids_<src> here, else that table's rows by id (a dictionary table: its keys).
	if has_method("ids_" + src):
		return call("ids_" + src)
	var t = Content.data(src)
	return t.map(func(r): return [r.id, str(r.get("name", r.id))]) if t is Array else t.keys().map(func(k): return [k, k])


func ids_maps() -> Array:
	return entries().map(func(e): return [e[0], e[1]])




func travel(gid: int) -> void:
	main.dev_travel(gid)


func ids_runes() -> Array:
	return preload("res://runes.gd").all_for_you().map(func(k): return [k, preload("res://runes.gd").label(k)])


func ids_insignias() -> Array:
	return preload("res://insignias.gd").all_for_you().map(func(k): return [k, preload("res://insignias.gd").label(k)])


func chat(text: String) -> String:
	## /dev <id> [args]: runs the verb; the answer is its log line. /dev alone: the verbs by group.
	var w := text.split(" ", false)
	if w.is_empty():
		var by := {}
		for r in rows():
			by[r.group] = by.get(r.group, []) + [r.id + "".join(r.get("args", []).map(func(a): return " <%s>" % a))]
		return "\n".join(by.keys().map(func(g): return "%s: %s" % [g, ", ".join(by[g])]))
	var out = run(w[0], Array(w.slice(1)))
	return out.error if out is Dictionary and out.has("error") else last if last else "/dev %s: done" % w[0]


static func problems(table: Array) -> Array:
	## The table check (tests/tables_test.gd): ids unique and lowercase, group, label and fn set, each argument well formed,
	## an id list that exists, fn a method of the dev menu (or <module id>.<method>).
	var out := []
	var seen := {}
	var have := methods(load("res://modules/devmenu/dev.gd"))
	var part := func(t: String): return t.is_valid_int() or "now_" + t in have
	for r in table:
		if not (r is Dictionary and r.get("id") is String and RegEx.create_from_string("^[a-z0-9_]{1,64}$").search(r.id)):
			out.append("a row without a good id: %s" % [r])
			continue
		if seen.has(r.id):
			out.append("%s: twice" % r.id)
		seen[r.id] = true
		for k in ["group", "label", "fn"]:
			if not (r.get(k) is String and r[k] != ""):
				out.append("%s: no %s" % [r.id, k])
		if r.get("fn") is String and not "." in r.fn and (r.fn.begins_with("_") or not r.fn in have):
			out.append("%s: fn %s is not a dev menu method" % [r.id, r.fn])
		if r.get("fn") is String and "." in r.fn and (r.fn.get_slice_count(".") != 2 or Content.module_dir(r.fn.get_slice(".", 0)) == "" or r.fn.get_slice(".", 1).begins_with("_")):
			out.append("%s: fn %s names no module's method" % [r.id, r.fn])
		for a in r.get("args", []):
			var w: PackedStringArray = str(a).split(" ", false)
			var bad: bool = w.is_empty() or not w[0] in KINDS
			if not bad and w[0] == "int":
				bad = not w.size() in [4, 5] or not Array(w.slice(1)).all(part) or (w.size() == 5 and not w[4].is_valid_int())
				if not bad and Array(w.slice(1, 4)).all(func(t): return t.is_valid_int()):
					bad = not (int(w[1]) <= int(w[3]) and int(w[3]) <= int(w[2]))
			if not bad and w[0] == "bool":
				bad = w.size() > 2 or (w.size() == 2 and not (w[1] in ["0", "1"] or "now_" + w[1] in have))
			if not bad and w[0] == "target":
				bad = w.size() != 1
			if not bad and w[0] == "id":
				bad = w.size() != 2 or not ("ids_" + w[1] in have or FileAccess.file_exists("res://opengw-core/%s.json" % w[1]))
			if bad:
				out.append("%s: argument '%s'" % [r.id, a])
	return out


static func entries() -> Array:
	## Every map linked to a map file: [map id, label, zone id]. A maps.json zone (NPCs, portals) keeps its id.
	var story := {}
	for z in Content.data("maps"):
		if z.get("ref_map_id") != null:  # a zone with no known map id (yet) isn't offered by id
			story[int(z.ref_map_id)] = z
	var out := []
	for k in Content.data("map_files"):
		if not String(k).is_valid_int():
			continue  # notes
		var gid := String(k).to_int()
		var z = story.get(gid)
		var nm := Content.map_name(gid)
		var label := "%s  [%d]" % [nm if nm else "Map %d" % gid, gid]
		out.append([gid, label + ("  (%s)" % z.type if z else ""), z.id if z else ""])
	out.sort_custom(func(a, b): return a[2] != "" if (a[2] == "") != (b[2] == "") else a[1].to_lower() < b[1].to_lower())
	return out


func give_upgrade(rune: bool, key: String) -> bool:
	## RN-3: a rune or insignia into the bag (no trader or drops yet: GUESSES); use it from the bag.
	if key == "" or Game.me.bag.size() >= Content.knob_min1("bag_slots"):
		say("no room (or nothing picked)")
		return false
	var it: Dictionary = preload("res://runes.gd").item_for(key) if rune else preload("res://insignias.gd").item_for(key)
	Game.me.bag.append([it.name, 1])
	say("+%s" % it.name)
	return true


func set_level(n: int) -> void:
	main._player.set_level(n)
	say("level %d, xp %d" % [main._player.level, Game.me.xp])


func add_xp(n: int) -> void:
	main._player.gain_xp(n, "dev menu")
	say("+%d xp, level %d" % [n, main._player.level])


func god(on: bool) -> void:
	Game.god = on
	_god_party()
	say("god mode %s (you and your party)" % ("on" if on else "off"))


func _god_party() -> void:
	## God mode covers her party too (heroes, henchmen): an actor's own untouchable stamp (actor.gd _immune), marked as ours so off takes it back.
	## Each frame while on: a member who joins later, or whose stamp a shrine respawn rewrote, is covered again.
	if not is_inside_tree():
		return
	for a in get_tree().get_nodes_in_group("party"):
		if Game.god and float(a.get_meta("untouchable_until", -1.0)) < 1e17:
			a.set_meta("dev_god", true)
			a.set_meta("untouchable_until", 1e18)
		elif not Game.god and a.has_meta("dev_god"):
			a.remove_meta("dev_god")
			a.remove_meta("untouchable_until")


func full_heal() -> void:
	var p = main._player
	if p.get("_dead"):  # health on a body that is down: the client keeps her down at 0 (playtest 11-30)
		say("you are down: full_heal does nothing, use revive")
		return
	p.health = p.max_health
	p.energy = p.max_energy
	say("full health and energy (%d/%d, %d/%d)" % [p.health, p.max_health, p.energy, p.max_energy])


func add_gold(n: int) -> void:
	Game.me.gold += n
	say("+%d gold (%d)" % [n, Game.me.gold])


func give_armor_set() -> int:
	## AR-4: your profession's five pieces at its highest basic armor (crafters and drops: GUESSES).
	var n := 0
	for id in preload("res://armor_items.gd").set_for(Game.profession()):
		var it: Dictionary = Content.resolve_item(id, false)
		if it and Game.me.bag.size() < 20:
			Game.me.bag.append([String(it.name), 1])
			n += 1
	say("+%d armor pieces" % n)
	return n


func give_salvage_kit() -> bool:
	## KT-1: a full kit into the bag (its bag count is its uses left: 25).
	var K: Dictionary = preload("res://mods.gd").SALVAGE_KIT
	if Game.me.bag.size() >= Content.knob_min1("bag_slots"):
		say("no room for %s" % K.name)
		return false
	Game.me.bag.append([K.name, int(K.uses)])
	say("+%s (%d uses)" % [K.name, int(K.uses)])
	return true


const KIT_WEAPON := {1: "hammer", 2: "recurve"}  # DM-6: the starter weapon's kind (constants.json starter_weapon); casters: a wand


static func kit_skills(prof: int) -> Array:
	## DM-6: the profession's pre-war pool. Until impl3's pre-war list lands: its core / campaign 1 skills (the
	## skill table's first release, h0004 == 1; GUESSES).
	return Content.profession_skills(prof).filter(func(id): return Content._ref("skills").get(str(id), {}).get("first_release", false))


func area_kit() -> Dictionary:
	## DM-6 (the area starter kit, for testing any area without quests): your level becomes the median level of the
	## foes here (their own data; an outpost has none: unchanged); every skill of your profession's pool is learned and
	## the bar filled from it; the best weapon of your starter kind (requirement 9) and an off-hand (warrior: a Strength
	## shield; casters: a focus of your primary attribute) go on, with that weapon's attribute raised as far as the
	## points allow, then your primary. Armor stays the starter suit (no pre-war pieces between it and the top: GUESSES).
	var p = main._player
	var prof := Game.profession()
	var lv: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive()).map(func(a): return int(a.level))
	lv.sort()
	if lv:
		var to: int = clampi(lv[lv.size() / 2], 1, Content.max_level())
		if to > p.level:
			p.set_level(to)
	var pool := kit_skills(prof)
	for id in pool:
		if not Game.me.learned.has(id):
			Game.me.learned.append(id)
	if p.outpost:  # the bar changes in towns and outposts only (as the skills window)
		p.grant_skills(pool.filter(func(id): return not Content.elite(int(id))).slice(0, 8))
	var attrs: Array = Content.attributes(prof)
	var W := preload("res://weapons.gd")
	var kind: String = KIT_WEAPON.get(prof, "wand")
	var wattr: String = attrs[1] if attrs.size() > 1 else attrs[0]
	var w: Dictionary = W.item(kind, 9) if kind != "wand" else W.item("wand", 9, wattr, String(W.CASTER_DTYPE.get(wattr, ["fire"])[0]))
	var found := Content.resolve_item(String(w.get("id", "")), false)
	var gear := []
	if found and Game.me.bag.size() < 20:
		Game.me.bag.append([String(found.name), 1])
		if p.equip(String(found.name)):
			gear.append(found.name)
		wattr = String(found.get("attribute", wattr))
	var O := preload("res://offhands.gd")
	if prof != 2:
		var oh: Dictionary = O.item("shield", attrs[0], 9) if prof == 1 else O.item("focus", attrs[0], 9)
		var ohf := Content.resolve_item(String(oh.get("id", "")), false)
		if ohf and not found.get("two_handed", false) and Game.me.bag.size() < 20:
			Game.me.bag.append([String(ohf.name), 1])
			if p.equip(String(ohf.name)):
				gear.append(ohf.name)
	for a in [wattr, attrs[0]]:  # the weapon's attribute first (its requirement), then the primary
		for r in range(12, 0, -1):
			if p.rank(a) >= r:
				break
			p.set_rank(a, r)
			if p.rank(a) == r:
				break
	say("area kit: level %d, %d skills learned (bar %s), gear %s, %s %d, %s %d" % [p.level, pool.size(), p.bar, gear, wattr, p.rank(wattr), attrs[0], p.rank(attrs[0])])
	return {level = p.level, skills = pool.size(), gear = gear, bar = p.bar.duplicate()}


func unlock_skills() -> int:
	## Every skill of your profession in the user's skill table becomes learned: the skills window offers them for
	## the bar (set in a town or outpost, as usual). -> how many were new.
	var ids := Content.profession_skills(Game.profession()).filter(func(id): return not Game.me.learned.has(id))
	Game.me.learned.append_array(ids)
	say("learned %d more skills of profession %d (%d known)" % [ids.size(), Game.profession(), Game.me.learned.size()])
	return ids.size()


func spawn_group() -> Array:
	## Three generated foes at your level about 12 m from you (foes module: its stats and creature bodies).
	if not Content.feature("generated_foes"):
		say("spawning foes needs the module Stand-in foes everywhere")
		return []
	var G := preload("res://modules/foes/gen_foes.gd")
	var looks: Array = G.bodies()
	var look: String = looks[randi() % looks.size()] if looks else ""
	var lv: int = main._player.level
	var group: Array = range(3).map(func(_k): return G.foe(lv, look))
	say("spawned 3 foes L%d (%s) %.0f m ahead: they come at once" % [lv, look if look else "stand-in", _place(group)])
	return group


func _free_cell(centre: Vector3, along: float, placed: Array) -> Vector3:
	## The snapped cell for the next member: centre + along, or, when the snap carries it within APART of a member already placed (an
	## edge of the walkable ground collapses a row onto one point), the first free one on rings of 1.5 m steps around the centre.
	var best: Vector3 = Game.nav.snap(centre + Vector3(along, 0, 0))
	for ring in range(0, 5):
		for step in 8:
			var at: Vector3 = best if ring == 0 and step == 0 else Game.nav.snap(centre + Vector3(1.5 * ring, 0, 0).rotated(Vector3.UP, TAU * step / 8.0))
			if placed.all(func(o): return o.global_position.distance_to(at) >= APART):
				return at
			if ring == 0:
				break
	return best


func _place(group: Array, dist := 12.0, bearing := 0) -> float:
	## A row of actors dist m ahead (bearing degrees to the left of ahead; spawn's optional arguments, a scenario's foe groups), on the ground, one group on the compass; the distance of the first.
	var p = main._player
	var centre: Vector3 = p.global_position + Vector3(dist, 0, 0).rotated(Vector3.UP, p.rotation.y + deg_to_rad(bearing))
	for k in group.size():
		var a = group[k]
		main.add_child(a)
		var at: Vector3 = _free_cell(centre, 1.5 * k, group.slice(0, k))
		var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 50, at + Vector3.DOWN * 50))
		a.global_position = hit.get("position", at)
		a.reset_physics_interpolation()
		a._home = a.global_position
		a.group = group
		a._calm = 1e9 if _holding else 0.0
	return p.global_position.distance_to(group[0].global_position)


# D6: the bug packet and reload (one block)
class Tail extends Logger:
	var lines := []
	var _m := Mutex.new()

	func _log_message(message: String, _error: bool) -> void:
		_m.lock()
		lines.append(message.strip_edges(false, true))
		if lines.size() > 200:
			lines.pop_front()
		_m.unlock()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _n: bool, _t: int, _b: Array) -> void:
		_log_message("ERROR %s (%s:%d %s)" % [rationale if rationale else code, file, line, function], true)


func looked_at(t = null):
	## Your target (there is no cursor), else null.
	return t if is_instance_valid(t) and t.is_in_group("actors") else null


func what(t = null) -> int:
	## D3: the rows behind your target, else the ground under you: said. -> how many lines.
	var p = main._player
	var ls: Array = preload("res://modules/devmenu/inspect.gd").of(looked_at(t), p.global_position, p)
	say("what: " + " | ".join(ls.map(func(l): return l.t)))
	return ls.size()


func switch(name: String) -> void:
	## Play another saved character: it becomes the selected one and the world reloads for it (this one saved first).
	if name == Content.txt(Game.me.look.get("name", "")):
		return
	main.save_now("character switch")
	Game.selected = true
	preload("res://roster.gd").choose(name)
	Game.me = Game.CharState.new()  # a first load for the chosen character: its save picks the zone
	Game.zone = ""
	Game.explore = 0
	Game.arrive = null
	Game.loads = 0
	get_tree().reload_current_scene.call_deferred()


func ids_characters() -> Array:
	var Roster := preload("res://roster.gd")
	var cur := Content.txt(Game.me.look.get("name", ""))  # the one you play first: the default switch changes nothing
	return [[cur, cur + " (playing)"]] + Roster.names().filter(func(n): return n != cur).map(func(n): return [n, "%s, level %d" % [n, Roster.info(n).level]])


func packet() -> String:
	## A bug packet user://packets/<ts>/: zone.txt (zone id, position), mods.txt, knobs.txt (overrides), log.txt (the last 200
	## log lines), inspect.txt (the Inspect lines of what you look at), shot.png (the game's frame; none headless). /bugfix and
	## /mod name the newest one. -> the folder.
	var p = main._player
	if p == null:
		say("packet: no player yet")
		return ""
	var dir := "user://packets/%s-%03d" % [Time.get_datetime_string_from_system().replace(":", "-"), int(fmod(Time.get_unix_time_from_system(), 1.0) * 1000)]
	while DirAccess.dir_exists_absolute(dir):  # the same millisecond
		dir += "x"
	DirAccess.make_dir_recursive_absolute(dir)
	var old := Array(DirAccess.get_directories_at("user://packets"))  # keep the newest 20
	old.sort()
	for f in old.slice(0, maxi(0, old.size() - 20)):
		for g in DirAccess.get_files_at("user://packets/" + f):
			DirAccess.remove_absolute("user://packets/%s/%s" % [f, g])
		DirAccess.remove_absolute("user://packets/" + f)
	var put := func(name: String, lines: Array): FileAccess.open(dir.path_join(name), FileAccess.WRITE).store_string("\n".join(lines) + "\n")
	put.call("zone.txt", ["zone %s" % Game.zone, "position %.2f %.2f %.2f" % [p.global_position.x, p.global_position.y, p.global_position.z]])
	put.call("mods.txt", Game.mods)
	put.call("knobs.txt", Content.overrides.keys().map(func(k): return "%s = %s" % [k, Content.overrides[k]]) + ["(%d overrides)" % Content.overrides.size()])
	put.call("log.txt", _tail.lines)
	var seen: Array = preload("res://modules/devmenu/inspect.gd").of(looked_at(p.foe), p.global_position, p).map(func(l): return l.t)
	put.call("inspect.txt", seen if seen else ["no target"])
	var shot := "no screenshot (headless)"
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		shot = "shot.png" if get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(dir.path_join("shot.png"))) == OK else "screenshot failed"
	say("packet %s (%s)" % [ProjectSettings.globalize_path(dir), shot])
	return dir


func reload() -> Array:
	## D6: the tables again without a restart (Content.reload_tables: constants, knobs.cfg, skills, items, quests, every module's files).
	## Living bodies follow a changed knob (spec, body.gd reknob). -> the changed row ids, said.
	var ch := Content.reload_tables()
	say("reload: %d changed%s" % [ch.size(), ": " + ", ".join(ch.slice(0, 30)) + (" ..." if ch.size() > 30 else "") if ch else ""])
	return ch


# D4: the verbs a playtester keeps asking for. A verb that says nothing has its result said by run().
var _held := -1.0  # the time scale held while paused (-1: not paused)
var _applied := 1.0

func _process(_dt: float) -> void:
	_god_party()
	var k := Content.knob("time_scale")  # written on a change only, so a --timescale launch stands
	if k != _applied:
		_applied = k
		_held = k if _held >= 0 else _held
		Engine.time_scale = k if _held < 0 else 0.0

func ids_attributes() -> Array:
	return Content.attributes(Game.profession()).map(func(a): return [a, a])

func ids_spawns() -> Array:
	var groups: Array = Content.data("placements").placements.filter(func(p): return p.has("members"))
	return Content.data("foes").map(func(r): return [r.id, r.get("name", r.id)]) + groups.map(func(p): return [p.id, "group " + p.id])

func spawn(table: String, what: String, n: int, level: int, dist := 12, bearing := 0) -> Variant:
	var g: Array = Content.data("placements").placements.filter(func(p): return p.id == what and p.has("members"))  # a foes group id: its members
	var rows := {}
	Content.data(table).map(func(r): rows[r.id] = r)
	var group := []
	for m in g[0].members if g else [[what, n]]:
		for i in int(m[1]) if rows.has(m[0]) else 0:
			var a = load("res://actor.gd").new()
			a.setup(rows[m[0]].merged({level = level}, true) if level else rows[m[0]], table == "foes")
			group.append(a)
	if group.is_empty():
		return _fail("spawn: no such row")
	_place(group, dist, bearing)
	for a in group.filter(func(a): return rows[a.id].get("skill_ids") and table == "foes"):
		Content.foe_source("arm", [a, rows[a.id].skill_ids])  # its own skills, as a placed foe
	return group.size()

func foes(how: String, what: String) -> int:
	var hit: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile) if what == "all" else [main._player.foe].filter(is_instance_valid)  # what: all (every foe here) or target
	for a in hit:
		(a.take_damage.bind(1000000, main._player) if how == "kill" else a.queue_free).call()
	return hit.size()

func tp(at: String) -> Variant:
	var pl = main._player
	var t = pl.foe  # "x,y,z" (world metres), "target" (beside it) or "portal:<to>" (this zone's portal to that map, on the walkable ground nearest its point); none: stay
	if at == "boss":  # TEST ONLY (scenario boss_tome_capture): the live boss becomes her target, and she stands beside it
		var bs: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.has_meta("boss") and a.alive())
		if bs.is_empty():
			return _fail("tp: no live boss here")
		pl.foe = bs[0]
		t = bs[0]
		at = "target"
	var v := at.split_floats(",", false)
	if at == "target" and is_instance_valid(t):
		v = PackedFloat64Array([t.global_position.x + 2, t.global_position.y, t.global_position.z])
	if at.begins_with("portal:"):
		var g: Array = main._portals.filter(func(p): return p.to == at.get_slice(":", 1) and p.has("ref_xy"))
		if g.is_empty():
			return _fail("tp: no portal to %s here" % at.get_slice(":", 1))
		var w: Vector3 = pl.nearest_walkable(Game.to_world(g[0].ref_xy[0], g[0].ref_xy[1], -pl.global_position.y / Game.SCALE))
		v = PackedFloat64Array([w.x, w.y, w.z])
	if v.size() == 3:
		pl.global_position = Vector3(v[0], v[1], v[2])
		pl.plane = Game.nav.plane_at(pl.global_position) if Game.nav != null else 0
		pl.reset_physics_interpolation()
		pl.set_meta("placed", true)  # the bridge's poll: her client body snaps here (0x2C), her party beside her
		say("tp: %s" % ("beside your target" if at == "target" else "to %.0f, %.0f, %.0f" % [v[0], v[1], v[2]]))
	elif at in ["", "target"]:
		say("tp: no target, you stay")
	return pl.global_position if v.size() == 3 or at in ["", "target"] else _fail("tp: x,y,z, target or portal:<to>")

func marks(op: String, label: String) -> Variant:
	var c := ConfigFile.new()  # per map, in user://marks.cfg
	c.load("user://marks.cfg")
	if op == "goto":
		var at = c.get_value(str(Game.zone), label, null)
		return tp("%f,%f,%f" % [at.x, at.y, at.z]) if at else _fail("goto: no mark %s here" % label)
	c.set_value(str(Game.zone), label, main._player.global_position)
	c.save("user://marks.cfg")
	return label

func time(op: String, v, secs := 0) -> bool:
	var on: bool = op == "pause" and v  # step: run n frames (n / 60 s, real time) while paused, then pause again; pause with secs: resume after that many real seconds (milestone)
	var b = main.get_node_or_null("Bridge")
	if op == "pause" and b != null and b.is_ready:  # with a client the bridge pauses: the client's world clock and its input too, the box shows
		b.pause_set(on)
		if on and secs > 0:
			get_tree().create_timer(secs, true, false, true).timeout.connect(time.bind("pause", false))
		return b.paused
	if op == "step" and _held >= 0:
		get_tree().create_timer(v / 60.0, true, false, true).timeout.connect(time.bind("pause", true))
	if on != (_held >= 0):
		var was := _held
		_held = Engine.time_scale if on else -1.0
		Engine.time_scale = 0.0 if on else was
	return _held >= 0

func set_stat(which: String, v) -> Variant:
	var p = main._player  # an attribute (rank), bar (skill ids "1,2,3"), health or energy (percent), morale
	if which == "morale":
		p.set_morale(v, "dev menu")
	elif which in ["health", "energy"]:
		p.set(which, roundi(p.get("max_" + which) * v / 100.0))
	elif which == "bar":
		var want: Array = Array(v.split(",", false)).filter(func(s): return s.is_valid_int() and Content._ref("skills").has(s)).map(func(s): return int(s))
		if want:  # up to 8 learned (if need be) skills; none: unchanged
			Game.me.learned.append_array(want.filter(func(i): return not Game.me.learned.has(i)))
			p.bar = want.slice(0, 8) + [0, 0, 0, 0, 0, 0, 0, 0].slice(want.size())
		return p.bar
	else:
		p.set_rank(which, v)
		return p.rank(which)
	return v

func hire(profession: int, player := 1) -> Variant:
	## The bridge's hire for player n (the registry's order; a henchman of that profession for its run gold): the test hook until the client's Add (Step B).
	var b = main.get_node_or_null("Bridge")
	var lk = b._links()[player - 1] if b != null and player <= b._links().size() else null
	var why: String = "no bridge" if b == null else b.hire(lk, profession, preload("res://actor.gd").game_s())
	return b.party.size() if why == "" else _fail("hire: " + why)


func party(op: String, a, b = "") -> Variant:
	var n: int = Game.me.party.size()  # add <hench|hero> <record id>, drop <place>, ai <on>
	if op == "ai":
		get_tree().call_group("party", "set_process_mode", Node.PROCESS_MODE_INHERIT if a else Node.PROCESS_MODE_DISABLED)  # off: they stand still
		var cnt: int = get_tree().get_nodes_in_group("party").size()
		say("party AI %s (%d member%s)" % ["on" if a else "off", cnt, "" if cnt == 1 else "s"])
		return cnt
	if op == "drop":
		if a < 1 or a > n:
			return _fail("party_drop: no member %d" % a)
		var rec: String = Game.me.party[a - 1].record
		get_tree().get_nodes_in_group("party").filter(func(x): return x.get_meta("record", "") == rec).map(func(x): x.queue_free())
		PartyAI.dismiss(rec)
		return n - 1
	var tbl = Content.data("heroes" if a == "hero" else "henchmen")  # null when no module ships the table
	var found: Array = (tbl if tbl is Array else []).filter(func(r): return r.id == b)
	var why: String = "no such %s record %s" % [a, b] if found.is_empty() else PartyAI.recruit(found[0], main._maps.get(Game.zone, {}))
	if why == "" and not main._player.outpost:  # in the field it steps in at once
		PartyAI.respawn(main, main._player, [Game.me.party[-1]])
	return n + 1 if why == "" else _fail("party_add: " + why)

func quest(id: String, to) -> Variant:
	## to: none, active or done (the state is set: no rewards, no return trip), or n: objective n (from 1) done, the next begins.
	var q: Node = main.get_children().filter(func(c): return c.get_script() == preload("res://quest.gd"))[0]
	var r: Array = q.quests.filter(func(x): return x.id == id)
	var upto: int = to if to is int else {none = -1, active = 0, done = 999}.get(to, -2)
	if r.is_empty() or upto == -2 or (to is int and q.state(r[0]).state == "done"):
		return _fail("quest %s %s: no such quest or state, or it is done (set it none first)" % [id, to])
	if to is String:
		Game.me.quests.erase(id)
	var st: Dictionary = q.state(r[0])
	if upto == 999:
		st.state = "done"
		st.step = r[0].objectives.size()
	elif upto >= 0 and st.state != "active":
		st.state = "active"
		st.step = -1
		q._advance(r[0])
	while st.state == "active" and st.step < mini(upto, r[0].objectives.size() - 1):
		q._advance(r[0])
	return st


func target() -> void:
	main._player.target_nearest()


func cast(slot: int) -> void:  # bar slot 1-8
	main._player.use_skill(slot - 1)


func mount() -> void:
	if main._player.get("mount"):  # nothing without the module
		Content.kit._of("mounts").mount_toggle(main._player)


func equip(item_name: String) -> bool:  # a weapon or armor piece from the bag
	return main._player.equip(item_name)


func revive() -> void:  # back up where you fell (and any fallen party members; cancels a wipe countdown if one is running)
	var p = main._player
	var fallen: Array = get_tree().get_nodes_in_group("party").filter(func(a): return is_instance_valid(a) and not a.alive())
	if not p.get("_dead") and fallen.is_empty():
		say("revive: you are not down")
		return
	var was_wipe: bool = Game.mission_wipe
	if p.get("_dead"):
		p.revive(p.max_health)
	for a in fallen:
		a.revive(a.max_health)
	var br = main.get_node_or_null("Bridge")
	if br != null:
		var now: float = preload("res://actor.gd").game_s()
		for m in br.party:
			if is_instance_valid(m.actor) and m.down:
				m.raise(now)
	else:
		Game.mission_wipe = false
	say("you are up again (%d/%d)%s" % [p.health, p.max_health, " (wipe cancelled)" if was_wipe else ""])


func die() -> void:  # lethal damage, the way a foe's blow arrives
	var p = main._player
	if p.get("_dead") or Game.god:
		say("die: %s" % ("you are down already" if p.get("_dead") else "god mode is on, turn it off first"))
		return
	p.take_damage(p.max_health + 1, null)
	say("you fall (revive gets you up)" if p.get("_dead") else "die: something saved you (%d/%d)" % [p.health, p.max_health])


func drive(on: bool) -> Variant:
	var b = main.get_node_or_null("Bridge")
	if b == null:
		say("drive: no bridge in this zone")  # nothing to name a hero to
		return null
	if on and b._links().all(func(lk): return b.hero_pick.seat(lk) == ""):
		say("drive: no hero in your party (talk to one in the city and choose Join)")
		return null
	b.set_drive(on)
	say("next load: the client controls %s" % ("the hero" if on else "you"))
	return null


func tail(opened: int) -> Variant:  # TEST ONLY (scenario tail_test, never the demo's): the loop's tail without the walk. opened chests open the game's way (the task
	## credits them), the farthest from the boss first; she stands 4 m past the nearest one still shut, the boss's spot beyond it; the bridge snaps her and her party there (0x2C)
	var ch = main.get_node_or_null("Chests")
	var boss: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.has_meta("boss") and a.alive())
	var order: Array = range(ch.chests.size()).filter(func(i): return not ch.chests[i].locked) if ch != null else []  # a locked one needs a key (gauntlet): not the tail's
	if ch == null or boss.is_empty() or order.size() <= opened:
		return _fail("tail: needs the chests module, a live boss and more than %d unlocked chests here" % opened)
	var b: Vector3 = boss[0]._home if boss[0]._home != Vector3.ZERO else boss[0].global_position  # its spot, not where its patrol is now
	order.sort_custom(func(i, j): return ch.chests[i].at.distance_to(b) > ch.chests[j].at.distance_to(b))
	for i in order.slice(0, opened):
		ch.open(i, Players.local())
	var c: Vector3 = ch.chests[order.back()].at
	var p = main._player
	p.global_position = p.nearest_walkable(c + Vector3(c.x - b.x, 0.0, c.z - b.z).normalized() * 4.0)
	p.reset_physics_interpolation()
	p.set_meta("placed", true)  # the bridge's poll: 0x2C for her, her party beside her
	say("tail: %d chests open, she is %.0f m from chest %d (shut), the boss's spot %.0f m beyond it" % [opened, p.global_position.distance_to(c), order.back(), c.distance_to(b)])
	return order.back()

func condition(id: String, secs: String) -> void:  # a condition on you (conditions.json id) for secs
	if not main._player.effects.table().has(id):
		say("condition: no condition %s (%s)" % [id, ", ".join(main._player.effects.table().keys().slice(0, 10))])
		return
	main._player.effects.add_condition(id, float(secs))
	say("%s on you for %s s" % [id, secs])


var _marked := Vector3.ZERO  # where the player stood when run_list began


func check(what: String, arg: String) -> Variant:  # a script step's assertion on game state: moved (since the list began), dead, alive, target, condition <id>
	var p = main._player
	var ok = {"moved": p.global_position.distance_to(_marked) > Content.knob("eyes_moved_min"), "dead": p.get("_dead"), "alive": p.health > 0 and not p.get("_dead"),
			"target": p.foe != null, "condition": p.effects.conditions.has(arg)}.get(what)
	return true if ok else _fail("FAIL check %s %s" % [what, arg])


func run_list(file: String) -> int:  # {end, steps: [{t, verb, args}]}: each verb of dev_verbs.json at its second t (game time) until end; -> how many verbs or checks failed; the eyes run (test.gd _eyes_run quits on it)
	var d = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not d is Dictionary:
		say("script: %s is not a step list" % file)
		return 1
	return await _steps(d)


func scenario(id: String) -> Variant:  # a row of scenarios.json (devmenu): its step list on the dev verbs; the player fights here even in an outpost (the city): the outpost rules stay off until the next zone load (main.gd resets them)
	var r: Array = Content.data("scenarios").filter(func(s): return s.id == id)
	if r.is_empty():
		say("scenario: no row '%s'" % id)  # (said, not failed: the verbs test runs this one with no id)
		return 1
	main._player.outpost = false
	if r[0].get("hold", true):
		_hold()  # (not awaited: it ends at her first move or target)
	return await _steps(r[0])


const APART := 1.0  # metres: two members of a group closer than this are one body to the eye
var _holding := false  # a scenario's hold is on: _place sets each foe calm as it lands (it would aggro in its first frame)


func _hold() -> void:  # a scenario's foes stay calm (they still fight back when hit) until her first move or target: she is not downed before her first key
	var p = main._player
	var at: Vector3 = p.global_position
	_holding = true
	var tree := get_tree()
	while is_instance_valid(p) and p.foe == null and p.global_position.distance_to(at) < 0.5:
		await tree.process_frame
	_holding = false
	if not is_inside_tree():  # a zone change reloaded the dev node mid-hold: the new zone's scenario holds for itself
		return
	for a in get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile):
		a._calm = 0.0


func _steps(d: Dictionary) -> int:
	var now := 0.0
	_marked = main._player.global_position
	say("script: start frame %d" % Engine.get_frames_drawn())  # the movie's frame this t=0 is
	for s in d.steps:
		await get_tree().create_timer(maxf(0.0, s.t - now)).timeout
		now = maxf(now, s.t)
		run(s.verb, s.get("args", []))
	await get_tree().create_timer(maxf(0.0, d.end - now)).timeout
	say("%sscript: %d steps, %d failed" % ["FAIL " if fails else "", d.steps.size(), fails])
	return fails
