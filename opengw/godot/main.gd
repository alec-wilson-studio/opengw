extends Node3D
## Load a converted game map terrain from the per-user cache, add collision and a player.
## The cache is written by convert.gd (no Python). The game install folder is --gamedir, the one
## remembered in user://opengw.cfg, or with --yes the first one found; it is checked (read-only) and the converters run.
##
## User args (after `--`): --map=<file id> --cache=<dir> --spawn=<x>,<y>
##                         --fight[=<n>] (Tab + attack the nearest foe, n in turn) --timescale=<x> --yaw=<deg, 0 = north>
##                         --quest (scripted Ranger Test run) --skilltest (chain skills on a foe) --gamedir=<game install> --reconvert
##                         --wiki=<dir> (install names from a local wiki copy) --yes (first run: take the detected game install without a click) --mods=a,b (modules on)
##                         --droprate=<0-1> (override every drop chance)
##                         --xp=<n> --attrs=<Attribute>:<rank>,... (start XP / attribute ranks; K = attribute panel)
##                         --lang=<0-9> (text language, TEXT.md §3; else opengw.cfg [text] language)
##                         --explore=<map id> (any map linked in map_files.json: terrain, props, pathing, music; no NPCs)
##                         --hops=<zone>,<zone>... (walk to the portal into each zone in turn)
##                         --talk=<npc id> (walk to that NPC and talk, as a click would)
##                         --travel=<outpost id> (open the world map and map-travel there, after any --hops)
##                         --settings=<cfg> (settings file instead of user://opengw.cfg) --tune (log effective feel values)
##                         --set=<section>.<key>=<value>,... (change settings at start, as the Options sliders do)
##                         --knob=<id>=<number>,... (test: knob overrides for this run, as /knob sets them for the next load)
##                         --devtest (with --mods=devmenu --save: dev menu travel + character switch)
##                         --combattest (conditions, knockdown, adrenaline; an explorable zone)
##                         --save / --nosave (progress save on/off; scripted runs with --gamedir/--yes default to off; a save's
##                         zone is where you start, --zone overrides it) --savetest=1|2 (restart test: 1 sets a loadout and
##                         quits, 2 prints what was loaded and quits)

const Game := preload("res://game.gd")  # by path, so a fresh checkout runs without an editor import
const Content := preload("res://content.gd")
const Save := preload("res://save.gd")
const Hooks := preload("res://hooks.gd")
const Settings := preload("res://settings.gd")


var _bounds := {}  # the terrain's game-unit bounds (min_x, max_x, min_y, max_y)
var _player: CharacterBody3D:  # entry 1 of the players registry (players.gd)
	get: return preload("res://players.gd").local().agent
	set(v): preload("res://players.gd").local().agent = v
var _start: Vector3
var _maps := {}  # maps.json by id
var _settle := 2.0  # game seconds after a (re)load before zone lines count (hysteresis)
var _portals: Array = []  # placements.json portals in this zone
const SPAWN_CLEAR := 3.0  # metres of open ground a spawn wants ahead (_face_open)
var _zones: Array = []  # outposts on this map file: {poly (game x/y), outpost id}
var _safe = null  # where the player last stood on the right side of an outpost edge on this map file
var _safe_of = null  # PC-2: whose spot _safe is (the player's body, or the member the client drives): a new body starts without one
var _zoning := false
var _blocked := ""  # the portal whose refusal (foes alive) was said; cleared when it opens
var _droprate := -1.0  # --droprate test override (test.gd)
var _zone_id := ""  # the zone this scene loaded (Game.zone changes before a zone-change reload)
var _refused := ""  # zone a too-large party was last refused for (one message per approach)
const PORTAL_RANGE := 300.0  # game units from the portal point; the pathing stops the player about 200 short


var _stage_t := 0  # LD-1: the last _mark
var _stages := []  # LD-1: [stage, ms] of this zone load


func _mark(stage: String) -> void:
	## LD-1: time since the previous mark, for the zone load's stage table (printed with 'ready in').
	var now := Time.get_ticks_msec()
	_stages.append([stage, now - _stage_t])
	_stage_t = now


func _ready() -> void:
	preload("res://grid.gd").clear()  # SIM-1: nothing of the last zone survives in the per-frame indexes
	var ready_t := Time.get_ticks_msec()
	_stage_t = ready_t
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var cache: String = args.get("cache", ProjectSettings.globalize_path("user://cache"))
	Game.cache = cache
	var tests_gd := "res://tests/test.gd"  # not in an export: tests/ stays out of the pck
	var test_flags: Array = load(tests_gd).FLAGS if ResourceLoader.exists(tests_gd) else []
	if args.has("modtool"):  # the `opengw` command's door (mod_tool.gd): an export takes no --script or scene argument, only user args
		add_child(load("res://mod_tool.gd").new())
		return
	if not ResourceLoader.exists(tests_gd) and args.keys().any(func(k): return k.ends_with("test")):
		print("opengw: this build has no tests (tests/ is not shipped); nothing run")
		get_tree().quit()
		return
	_load_mods(args)
	for m in Content.data("maps"):
		_maps[m.id] = m
	if Game.loads == 0:
		if args.has("seed"):  # C-0r: the same gameplay rolls every run (repeatable fight tests)
			Game.rng.seed = int(args.seed)
			print("opengw rng: gameplay rolls seeded %d" % int(args.seed))
		else:
			Game.rng.randomize()
		Settings.tune = args.has("tune")
		Settings.load_cfg(args.get("settings", ""))
		Content.load_knobs()  # the knobs the opengw command or F10 saved, whether or not the knobs module is on
		for kv in Content.txt(args.get("knob", "")).split(",", false):  # test: --knob=foe_health_mult=2,... a knob's override for this run (what /knob does at the next load)
			var kk := kv.split("=")
			if kk.size() == 2 and kk[1].is_valid_float():
				Content.overrides[kk[0]] = float(kk[1])
		# Tests change options in memory, never in the user's file: off with a test flag or a test option
		# (--set, applied just below), even with saving on (a run on a remembered install), and with
		# saving off; on in normal play, or for a test's own --settings file.
		var testing := ["set"].any(func(k): return args.has(k)) \
			or args.keys().any(func(k): return k in test_flags)
		var saving: bool = args.has("save") or not (args.has("gamedir") or args.has("yes") or args.has("nosave"))
		Settings.persist = args.has("settings") or (saving and not testing)
		for kv in Content.txt(args.get("set", "")).split(",", false):  # test: --set=camera.turn_rate=1.5,... as a slider would
			var a := kv.split("=")
			var sk := a[0].split(".")
			Settings.set_value(sk[0], sk[1], float(a[1]) if a[1].is_valid_float() else (a[1] == "true" if a[1] in ["true", "false"] else a[1]))
		Game.saving = args.has("save") or not (args.has("gamedir") or args.has("yes") or args.has("nosave"))
		# TP-2: then roster, character.cfg, saves and sound_roles stay in memory; a test run too (a test flag), even with
		# saving on (a run on a copy of a real user dir: it reads the save, never writes it), unless it asks for --save
		Save.to_memory = not Game.saving or (testing and not args.has("save"))
		if Game.saving and not Game.creating:
			Save.read(_maps)
		if args.has("secondary"):  # SEC-1 dev flag: --secondary=<profession number> (0 clears it); after the save is read
			Game.unlock_secondary(int(String(args.secondary)))  # SEC-2: unlocked too
		if args.has("zone"):
			Game.zone = args.zone
			Game.arrive = null
	if args.has("explore") and Game.loads == 0:  # any linked map from the user's files (map_files.json, MECHANICS.md §8)
		Game.explore = int(args.explore)
		Game.zone = "explore"
		Game.arrive = null  # as --zone: its own spawn, not a save's resume spot (a town's spot on a shared file crossed back into the town)
	if Game.zone == "explore":  # --explore, or dev menu travel (Game.explore keeps it across reloads)
		var gid := Game.explore
		var link = Content.data("map_files").get(str(gid))
		if link:
			var nm := Content.map_name(gid)
			_maps["explore"] = {id = "explore", name = nm if nm else "map %d" % gid, type = "explorable",
				ref_map_id = gid, ref_file_id = int(link[0])}
			print("opengw map: explore map %d -> file %d (link score %s, %d same-size files)" % [gid, int(link[0]), link[1], int(link[2])])
		else:
			print("opengw map: explore map %d isn't linked to a file (map_files.json)" % gid)
			Game.zone = ""
	if Game.zone.is_empty():
		Game.zone = "map146"
	_zone_id = Game.zone
	var zone: Dictionary = _maps[Game.zone]
	var first := Game.loads == 0  # test flags act on the first load only; zoning reloads the scene
	Game.loads += 1
	var dir := cache.path_join("maps").path_join(args.get("map", str(int(zone.ref_file_id))))

	if not first:
		args.erase("reconvert")  # convert once per run; a later zone converts only if its cache is missing
		args["yes"] = ""  # and takes the remembered install without asking again
	if (first or not _map_current(dir)) and not await _ensure_data(args, cache, dir):
		get_tree().quit(2)
		return
	if first:
		_load_mods(args)  # the first-run screen may have changed them
		var cc := ConfigFile.new()  # the player character (user://character.cfg)
		if preload("res://save.gd").cfg_load(cc, "user://character.cfg") == OK:
			for key in (cc.get_section_keys("character") if cc.has_section("character") else []):
				Game.me.look[key] = cc.get_value("character", key)
			var clean: Array = preload("res://save.gd").clean_look(Game.me.look, "user://character.cfg")  # SV-5
			Game.me.look = clean[0]
			Game.me.look_bad = clean[1]
			for key in (cc.get_section_keys("unreadable") if cc.has_section("unreadable") else []):  # kept from before
				if not Game.me.look_bad.has(key):
					Game.me.look_bad[key] = cc.get_value("unreadable", key)
			var vis = cc.get_value("progress", "visited", [])
			Game.me.visited = (vis as Array).filter(func(z): return z is String) if vis is Array else []
		var oc := ConfigFile.new()
		oc.load("user://opengw.cfg")
		Game.lang = clampi(int(args.get("lang", oc.get_value("text", "language", 0))), 0, Content.TEXT_LANGS - 1)  # TEXT.md §3
		print("opengw data: text language %d" % Game.lang)
	if Game.zone == "explore":  # named before the language was set and before a conversion wrote its text: again
		Content.reset()
		var nm := Content.map_name(zone.ref_map_id)
		if nm:
			zone.name = nm
	for m in _maps.values():  # maps.json keeps no names (neutral ids): the user's text names each zone
		if m.id != "explore":
			m.name = Content.zone_name(m)
	print("opengw data: modules on: %s; %s" % [", ".join(Game.mods) if Game.mods else "none", Content.authentic_line()])
	print("opengw clean: asset cache %s (per-user data dir, outside the repo)" % cache)
	var meta = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("terrain.json")))
	var h := FileAccess.get_file_as_bytes(dir.path_join("terrain.f32")).to_float32_array()
	_mark("read terrain.json + heights")
	if meta == null or h.is_empty():
		print("opengw map: no terrain cache in %s (run with --reconvert)" % dir)
		get_tree().quit(1)
		return
	var w: int = meta.width
	var rows: int = meta.height
	var b: Dictionary = meta.bounds
	_bounds = b
	var sx: float = meta.spacing_x
	var sy: float = meta.spacing_y

	var t0 := Time.get_ticks_msec()
	_add_collision(h, w, rows, b, sx, sy)
	_mark("collision")
	var paths := FileAccess.get_file_as_bytes(dir.path_join("paths.f32")).to_float32_array()
	print("opengw map: loaded file %d (%dx%d, %s stream %d) in %d ms" % [
		meta.file_id, w, rows, meta.source.archive, meta.source.stream, Time.get_ticks_msec() - t0])
	# placements.json: entries without "map" belong to map146 (M1a).
	var all_placed: Array = Content.placements()
	_mark("placements data")
	var placed := all_placed.filter(func(p): return p.get("map", "map146") == Game.zone)
	_portals = placed.filter(func(p): return p.kind == "portal")
	# Spawn in game units: the portal arrival after zoning, else --spawn, else the zone's player start (or the
	# arrival of a portal into it), standing on the nearest height sample.
	var sp: PackedStringArray = Content.txt(args.get("spawn", "")).split(",")
	var yaw := float(args.get("yaw", "0"))
	if Game.arrive != null:
		sp = PackedStringArray([str(Game.arrive[0]), str(Game.arrive[1])])
		yaw = Game.arrive[2]
		Game.arrive = null
	elif sp.size() != 2 or not first:
		var start = Content.start_of(Game.zone)  # spec: the same point a hop's 0x1A6 names (bridge_node _exit_tree)
		if start != null:
			sp = PackedStringArray([str(start[0]), str(start[1])])
			if start.size() > 2:
				yaw = start[2]
		else:  # no start, no portal in (explore): the pathing point nearest the centre that's above the water
			var cx: float = (b.min_x + b.max_x) / 2
			var cy: float = (b.min_y + b.max_y) / 2
			var wl: float = meta.water if meta.get("water") != null else INF
			var best := Vector2(cx, cy)
			var bd := INF
			for i in range(0, paths.size(), 6):  # trapezoid centres (yt, yb, xtl, xtr, xbl, xbr)
				var q := Vector2((paths[i + 2] + paths[i + 3] + paths[i + 4] + paths[i + 5]) / 4, (paths[i] + paths[i + 1]) / 2)
				var c := clampi(int((q.x - b.min_x) / sx), 0, w - 1)
				var r := clampi(int((b.max_y - q.y) / sy), 0, rows - 1)
				if h[r * w + c] < wl and q.distance_to(Vector2(cx, cy)) < bd:  # height +down: smaller = higher
					bd = q.distance_to(Vector2(cx, cy))
					best = q
			sp = PackedStringArray([str(best.x), str(best.y)])
	var gx := float(sp[0])
	var gy := float(sp[1])
	var col := clampi(int((gx - b.min_x) / sx), 0, w - 1)
	var row := clampi(int((b.max_y - gy) / sy), 0, rows - 1)
	if zone.type == "outpost":  # RV-2: before the player is built, which sizes its health by the penalty
		if Game.me.dp > 0 and Content.value("death_penalty_outpost_reset"):  # DP-1: an outpost (or /resign to one) clears it
			print("opengw death: death penalty %d%% removed (outpost)" % Game.me.dp)
			Game.me.dp = 0
			Game.me.dp_xp = 0
		if Game.me.morale > 0:  # MO-1 (wiki "Morale Boost": it remains until the party enters an outpost)
			print("opengw death: morale boost %d%% ends (outpost)" % Game.me.morale)
			Game.me.morale = 0
		for m in Game.me.party:  # DP-2: the party's too
			if int(m.get("dp", 0)) > 0 and Content.value("death_penalty_outpost_reset"):
				print("opengw death: %s's death penalty removed (outpost)" % m.get("name", m.get("id", "?")))
				m.dp = 0
			if int(m.get("morale", 0)) > 0:  # MO-2: their boost too
				m.morale = 0
	_player = load("res://player.gd").new()
	_player.set_paths(paths)
	# Outposts on this map file (map148 and map164 share map146's): their ground is a polygon whose
	# edge is a zone line, not a wall. The town isn't closed off in the pathing, so a wall there would be invisible.
	for z in all_placed.filter(func(p): return p.kind == "zone" and _maps[p.map].ref_file_id == zone.ref_file_id):
		var poly := PackedVector2Array()
		for q in z.get("ref_poly", []):
			poly.append(Vector2(q[0], q[1]))
		if poly.is_empty():
			var r: Array = z.ref_box
			poly = PackedVector2Array([Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[2], r[3]), Vector2(r[0], r[3])])
		_zones.append({poly = poly, outpost = z.map})
	_player.outpost = zone.type == "outpost"
	_player.dp_free = Content.txt(zone.get("id", "")) != "explore" and Content.knob("death_penalty_presearing") == 0  # DP-1: the core's own maps (all set before the war) give none unless the knob says the penalty applies there too; others do
	if _player.outpost:
		Game.me.last_outpost = Game.zone
	Game.nav = load("res://nav.gd").new(paths, b, FileAccess.get_file_as_bytes(dir.path_join("paths.mesh")) if FileAccess.file_exists(dir.path_join("paths.mesh")) else PackedByteArray())
	Hooks.each("nav_built", [_zones, _player.outpost, Game.zone])  # modules close ground in the pathing (modules/pathing_zones)
	Game.nav.finish()  # the closures they asked for
	_mark("player + nav")
	add_child(_player)
	if Game.me.carry:
		var carry: Dictionary = Game.me.carry
		_player.apply(carry)
		if carry.has("loop"):
			set_meta("loop", int(carry["loop"]))
		if carry.has("run_at"):
			set_meta("run_at", float(carry["run_at"]))
	_player.global_position = Game.nav.snap(Game.to_world(gx, gy, h[row * w + col]) + Vector3.UP * 0.5)
	_player.plane = Game.nav.plane_at(_player.global_position)
	_player.reset_physics_interpolation()
	_player.rotation.y = deg_to_rad(yaw)
	if not args.has("yaw"):
		_face_open(_player)
	_start = _player.global_position
	var ground := func(x: float, y: float) -> Vector3:
		var c := clampi(int((x - b.min_x) / sx), 0, w - 1)
		var r := clampi(int((b.max_y - y) / sy), 0, rows - 1)
		return Game.to_world(x, y, h[r * w + c]) + Vector3.UP * 0.3
	var actors: Array = []
	var shrines: Array[Vector3] = []
	_mark("player placed + faced")
	_quest_npcs(placed, Vector2(float(sp[0]), float(sp[1])))  # QS-2: the quest module's NPCs for this map
	_spawn_placements(placed, ground, actors, shrines)
	_mark("NPCs/foes placed")
	Hooks.each("zone_built", [self, {zone = zone, meta = meta, paths = paths, h = h, w = w, rows = rows, b = b, sx = sx, sy = sy, all_placed = all_placed, ground = ground, actors = actors, shrines = shrines}])  # foes module: generated foes + shrines
	if args.has("pet") and first:  # test: --pet=<foe id>: start with this animal companion (L3)
		Game.me.pet = {id = args.pet, level = 3}
	if Game.me.pet and not _player.outpost:  # the animal companion travels with you into explorable zones
		for f in Content.data("foes").filter(func(f): return f.id == Game.me.pet.id):
			var p = preload("res://actor.gd").new()
			p.setup(f, false)
			add_child(p)
			p.global_position = _player.global_position + Vector3(1, 0, 1)
			p.level = int(Game.me.pet.level)  # PX-1: it keeps the level it earned
			p.make_pet(_player, true)  # PX-2: zoning in it is fresh, at its own level's full health
			_player.pet = p
	if Game.me.party and not _player.outpost:  # the AI party zones with you (PARTY.md)
		preload("res://party_ai.gd").respawn(self, _player, Game.me.party)
	var quest = load("res://quest.gd").new()
	add_child(quest)
	quest.setup(_player, Content.data("quests"), actors)
	_mark("generated foes + quest")
	_player.died.connect(_on_death.bind(shrines))
	var chatlog = preload("res://chatlog.gd").new()  # the chat log: lines and the opengw command door
	add_child(chatlog)
	chatlog.post("system", "You enter %s" % zone.name)
	Game.zone_since = Time.get_ticks_msec()  # CI-2: /age
	_mark("chat log")
	var devmenu = Hooks.each("zone_ui", [self]).filter(func(d): return d != null).pop_front()  # devmenu module: travel anywhere, switch characters (null when off)
	if Game.saving and not first:
		Save.write(_player, Game.zone, "zone change")
	print("opengw zone: in %s (%s), at (%.0f, %.0f), walkable %s, %d portal(s)" % [zone.name, zone.type, gx, gy,
		_player.walkable(_player.global_position), _portals.size()])
	if _player.outpost:
		print("opengw zone: outpost rules: no foes, no combat, no health regeneration")
		if Game.zone not in Game.me.visited:  # map travel unlocks on the first visit (saved with the character)
			Game.me.visited.append(Game.zone)
			Game.save_character()
			print("opengw map: %s visited, map travel open (%d outposts)" % [Game.zone, Game.me.visited.size()])
	var autosave := Timer.new()  # SV-2 (a child: a zone change frees it with the scene)
	autosave.wait_time = AUTOSAVE_S
	autosave.timeout.connect(_autosave)
	add_child(autosave)
	autosave.start()
	if Save.restored:  # SV-2: the save couldn't be read and a backup was loaded: say so once
		preload("res://chatlog.gd").post("system", Save.restored)
		_player.say.call_deferred(Save.restored)
		Save.restored = ""
	Game.in_world = true
	print("opengw perf: zone %s ready in %d ms (scene load)" % [Game.zone, Time.get_ticks_msec() - ready_t])    # before
	print("opengw perf: load stages: %s" % ", ".join(_stages.map(func(x): return "%s %d" % x)))
	# the tests (it printed after them: a long test read as a slow load, e.g. --mnttest '12502 ms')
	if args.keys().any(func(k): return k in test_flags):  # scripted tests and test views
		var t = load(tests_gd).new()
		add_child(t)
		await t.run(self, args, first, {quest = quest, actors = actors, ground = ground, devmenu = devmenu, chatlog = chatlog,
			zone = zone})
	if first:
		print("opengw move: spawn walkable %s" % _player.walkable(_start))


func _physics_process(dt: float) -> void:
	if _player == null or _zoning or not _maps.has(Game.zone):  # a character switch cleared the zone; the reload is deferred
		return
	var who = _player  # the actor at the portal: the player's body, or (PC-2, Q8) the member the client drives (the bridge sets the meta)
	var driven = who.get_meta("drives", who)
	if is_instance_valid(driven):
		who = driven
	_settle -= dt  # game time: follows time_scale and the physics clock, not the wall clock
	var at := Game.to_ref(who.global_position)
	if who != _safe_of:
		_safe = null
		_safe_of = who
	for p in _portals:
		if _settle > 0.0 and _maps[p.to].ref_file_id == _maps[Game.zone].ref_file_id and _zones:
			continue  # hysteresis: an arrival beside a gate on the same map file doesn't zone straight back
		if at.distance_to(Vector2(p.ref_xy[0], p.ref_xy[1])) < float(p.get("radius", PORTAL_RANGE)):  # the zone changes in the portal's own region, nowhere else
			if not _party_fits(p.to) or not _portal_open(p.to, who):
				continue
			_zoning = true
			print("opengw zone: %s -> %s through %s at (%.0f, %.0f)" % [_maps[Game.zone].name, _maps[p.to].name, p.id, at.x, at.y])
			Game.me.carry.merge(_player.carry(), true)
			Game.me.party = preload("res://party_ai.gd").snapshot(get_tree())
			if _maps[p.to].ref_file_id == _maps[Game.zone].ref_file_id:
				Game.me.carry.target = null  # a click on this side means nothing past the gate
			Game.arrive = [p.arrive_xy[0], p.arrive_xy[1], p.arrive_yaw]
			Game.zone = p.to
			get_tree().reload_current_scene.call_deferred()
			return
	# An outpost's edge on this map file is not a gate: out of the town (or into it) only by a portal's region. The player is walked back to where
	# she last stood on the right side (the town isn't closed off in the pathing, so a wall there would be invisible).
	var wrong := false
	for z in _zones:
		wrong = wrong or Geometry2D.is_point_in_polygon(at, z.poly) != (Game.zone == z.outpost)
	if wrong and _safe != null and not _zoning:
		print("opengw zone: walked back from (%.0f, %.0f) at the town edge: a portal is the way out" % [at.x, at.y])
		who.global_position = _safe  # PC-2: the body at the edge, the driven member too (rev's take: him put back each frame while she stood there)
		who.set_meta("walked_back", true)  # the bridge tells the client (0x29, or her 0x2C): its own movement drives the engine's player
		who.velocity = Vector3.ZERO
		if who == _player:
			_player._target = null
	elif not wrong:
		_safe = who.global_position


func dev_travel(gid: int) -> void:
	## Dev menu: to a map by game map id, as a zone change (party and carry come along) to its start; a maps.json zone
	## keeps its NPCs and portals, any other linked map loads as "explore".
	if _zoning or _player == null:
		return
	var z := _maps.values().filter(func(mp): return mp.id != "explore" and mp.get("ref_map_id") != null and int(mp.ref_map_id) == gid)
	_zoning = true
	Game.me.carry.merge(_player.carry(), true)
	Game.me.carry.target = null
	Game.me.party = preload("res://party_ai.gd").snapshot(get_tree())
	Game.arrive = null
	Game.explore = 0 if z else gid
	print("opengw zone: (dev menu) %s -> map %d (%s)" % [_maps[Game.zone].name, gid, z[0].id if z else "explore"])
	Game.zone = z[0].id if z else "explore"
	get_tree().reload_current_scene.call_deferred()


const AUTOSAVE_S := 120.0  # SV-2: a crash loses at most this much play


func _autosave() -> void:
	## SV-2: not while zoning (the zone change saves after its load); storage moves are synchronous (both files in one
	## call), so a timer can't fall between their writes.
	if Game.saving and Game.in_world and _player != null and Game.zone == _zone_id and not _zoning and not _player._dead:
		Save.write(_player, _zone_id, "autosave")


func save_now(why: String) -> void:
	## Dev menu: save before switching character (normal play saves; scripted runs don't).
	if Game.saving and Game.in_world and _player != null and Game.zone == _zone_id:
		Save.write(_player, _zone_id, why)


func _exit_tree() -> void:
	## Quit (Esc menu, window close, a test's quit): save where the player stands. A zone change saves after its load.
	if Game.saving and Game.in_world and _player != null and Game.zone == _zone_id and not _zoning:  # SL-2: not from select
		Save.write(_player, _zone_id, "quit")


func _load_mods(args: Dictionary) -> void:
	## Enabled modules (opengw.cfg, else --mods=a,b), re-read on every load so menu toggles apply on the next one.
	var cfg := ConfigFile.new()
	preload("res://save.gd").cfg_load(cfg, "user://opengw.cfg")
	# A module list saved from the menu wins; --mods=a,b is only the default until one is saved.
	Game.mods = Array(String(args.mods).split(",", false)) if args.has("mods") and not cfg.has_section_key("modules", "enabled") else cfg.get_value("modules", "enabled", [])
	Game.mods = Content.resolve_mods(Game.mods)  # format 1: requires, conflicts, order; refusals are logged
	Content.reset()


func _portal_open(to: String, who) -> bool:
	## Grenth's Gauntlet (author, row portal_block_while_foes): while any live foe stands in the zone a portal does not zone you; said once per approach.
	## g7: in a mid-run outpost (a stage row's `outpost`), only the forward stage portal is open so a back-portal (e.g. map164 -> map146) cannot wipe the run.
	if Content.value("portal_block_while_foes"):
		var stages: Array = Content.value("stages", [])
		for r in stages:
			if r.get("outpost") == Game.zone and String(r.get("id", "")) != "" and to != String(r.id):
				if _blocked != to:
					_blocked = to
					if who.has_method("say"):
						who.say("The way onward leads to %s" % Content.zone_name(_maps.get(String(r.id), {id = String(r.id)})))
				return false
	if not Content.value("portal_block_while_foes"):
		return true
	var ev = get_meta("boss_event") if has_meta("boss_event") else null  # G9: on a shrine stage the way on opens only on the shrine boss's kill (no foe alive is not enough: the boss is not born yet)
	if ev != null and is_instance_valid(ev) and not ev.boss_dead:
		if _blocked != to:
			_blocked = to
			if who.has_method("say"):  # a driven hero's body has no chat of its own
				who.say("The boss here has not fallen")
		return false
	var hunt = get_meta("hunt") if has_meta("hunt") else null  # B2-6.3: on a hunt stage the way on is open once the boss is dead, whatever wave foes are about
	if (hunt != null and is_instance_valid(hunt) and hunt.boss_dead) or not get_tree().get_nodes_in_group("actors").any(func(a): return a.hostile and a.alive()):
		_blocked = ""
		return true
	if _blocked != to:
		_blocked = to
		who.say("The foes here are still alive")
	return false


func _party_fits(to: String) -> bool:
	## Leaving into a zone with a smaller party size is refused (PARTY.md): said once per approach.
	var size: int = preload("res://party_ai.gd").party_size(_maps[to])
	var n: int = preload("res://party_ai.gd").count(get_tree())
	if n <= size:
		_refused = ""
		return true
	if _refused != to:
		_refused = to
		_player.say("Your party is too large for %s (%d of %d)" % [_maps[to].name, n, size])
	return false


func _on_death(shrines: Array[Vector3]) -> void:
	## PARTY.md: a dead member stays down while anyone in the party (not pets) still stands with a resurrection skill on
	## its bar (DH-1, wiki "Death": the timer starts when "there are no henchmen nor heroes ... capable of resurrection").
	## Then the entire party, "both living and dead", moves to the nearest shrine (no shrine: where you entered); the
	## dead get up at full health and energy, the living keep theirs.
	var standing := func(): return preload("res://party_ai.gd").rescuers(get_tree())
	if standing.call():
		print("opengw death: down; %d party member(s) still standing" % standing.call().size())
		preload("res://events.gd").emit("message", _player, {text = "You are down. Your party can still bring you back.", slot = "death"})
	while _player._dead and standing.call():
		await get_tree().create_timer(0.5).timeout
	if not _player._dead:
		return  # resurrected by the party
	var clock = preload("res://actor.gd")
	var until: float = clock.game_s() + float(Content.knob("shrine_respawn"))  # the game clock: 48 timers of 0.25 s each fire late, 12 s ran to 12.9 (milestone)
	while clock.game_s() < until and not Game.mission_wipe:
		var left: float = until - clock.game_s()
		preload("res://events.gd").emit("message", _player, {text = "You died. Back on your feet at the nearest shrine in %d s." % ceili(left), slot = "death"})
		await get_tree().create_timer(minf(left, 0.25)).timeout
	if Game.mission_wipe:
		print("opengw death: mission failed, no shrine respawn (the party goes to the outpost)")
		return
	var best := _start  # a zone with no shrine placed yet: back to where you entered
	for s in shrines:
		if best == _start or s.distance_to(_player.global_position) < best.distance_to(_player.global_position):
			best = s
	var by := "the nearest of %d shrines" % shrines.size()
	for a in get_tree().get_nodes_in_group("party"):  # the whole party gets up together
		if a == _player.pet or a == _player:
			continue
		a.global_position = best + Vector3(Game.roll_range(-2, 2), 0, Game.roll_range(-2, 2))  # DH-1: the living too, as they are
		if not a.alive():
			a.revive(a.max_health)
			a.set_meta("untouchable_until", preload("res://actor.gd").game_s() + 5.0)  # formulas.json death: 5 s at the shrine (RV-9b: game seconds)
			if a.has_node("Skills"):
				a.get_node("Skills").energy = a.get_node("Skills").energy_max()  # and full energy
	var fell: Vector3 = _player.global_position
	var side := Vector3(fell.x - best.x, 0, fell.z - best.z).normalized() * 2.0  # beside the shrine marker, not inside it
	_player.respawn(_player.nearest_walkable(best + side))
	print("opengw death: respawned by %s, (%.0f, %.0f), %.0f m from where you fell, walkable %s" % [
		by, Game.to_ref(best).x, Game.to_ref(best).y, fell.distance_to(best), _player.walkable(_player.global_position)])


# hills stood out as a fog-coloured band against the sky)


func _add_collision(h: PackedFloat32Array, w: int, rows: int, b: Dictionary, sx: float, sy: float) -> void:
	# HeightMapShape3D: unit spacing centred on its node; uniform node scale = sample spacing (sx == sy here).
	var s := Game.to_world(sx, 0, 0).x
	var data := PackedFloat32Array()
	data.resize(w * rows)
	for i in w * rows:
		data[i] = Game.to_world(0, 0, h[i]).y / s
	var shape := HeightMapShape3D.new()
	shape.map_width = w
	shape.map_depth = rows
	shape.map_data = data
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.add_child(cs)
	body.position = Game.to_world(b.min_x + (w - 1) * sx * 0.5, b.max_y - (rows - 1) * sy * 0.5, 0)
	body.scale = Vector3.ONE * s
	add_child(body)


func _face_open(p) -> void:
	## A spawn facing a wall (the pathing ends within SPAWN_CLEAR ahead; walls are holes in it) turns to the most open
	## of 16 directions, so the start shows the way on (map148's start faced an alley wall).
	var open := func(yaw: float) -> float:
		var d := Vector3(-sin(yaw), 0, -cos(yaw))
		var m := 0.0
		while m < 15.0 and p.walkable(p.global_position + d * (m + 0.5)):
			m += 0.5
		return m
	var ahead: float = open.call(p.rotation.y)
	if ahead >= SPAWN_CLEAR:
		return
	var best: float = p.rotation.y
	var most := ahead
	for k in range(1, 16):
		var m: float = open.call(p.rotation.y + k * TAU / 16)
		if m > most:
			most = m
			best = p.rotation.y + k * TAU / 16
	print("opengw zone: spawn faced a wall %.1f m ahead; turned %.0f degrees to %.1f m of open ground" % [ahead,
		rad_to_deg(wrapf(best - p.rotation.y, -PI, PI)), most])
	p.rotation.y = best


func _add_shrine(pos: Vector3, shrines: Array[Vector3]) -> void:
	shrines.append(pos)


func _quest_npcs(placed: Array, arrive: Vector2) -> void:
	## QS-2: npcs.json records with a "role" (the quest module's) on this map join this zone's placements: at their "at"
	## (map ref units), else seeded by id around the arrival point (givers near it, others farther: GUESSES); labelled by
	## role (no names in the repo), their body by "body" (models.json key).
	for n in Content.data("npcs"):
		if not n.has("role") or String(n.get("map", "")) != Game.zone or placed.any(func(p): return p.kind == "npc" and p.id == n.id):
			continue
		var at = n.get("at")
		if not (at is Array and at.size() >= 2):
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(String(n.id))
			var r: float = rng.randf_range(300.0, 600.0) if String(n.role) == "giver" else rng.randf_range(1500.0, 4000.0)
			at = arrive + Vector2(r, 0).rotated(rng.randf() * TAU)
		if not n.has("name"):
			n.name = {"giver": "Quest giver", "target": "Villager", "ally": "Companion", "trainer": "Trainer"}.get(String(n.role), "Villager")
		for k in [["level", 10], ["health", 280]]:  # (actor.setup needs these; a town NPC's numbers: GUESSES)
			if not n.has(k[0]):
				n[k[0]] = k[1]
		placed.append({kind = "npc", id = n.id, ref_xy = [float(at[0]), float(at[1])]})


func _spawn_placements(placed: Array, ground: Callable, actors: Array, shrines: Array[Vector3]) -> void:
	## This zone's placements.json entries: foes and NPCs, shrine positions.
	var foes := {}
	for f in Content.data("foes"):
		foes[f.id] = f
	var npcs := {}
	for n in Content.data("npcs"):
		npcs[n.id] = n
	var actor_script := load("res://actor.gd")
	var drops = Content.data("drops")
	var count := 0
	for p in placed:
		var members: Array = []
		if p.kind == "npc":
			members = [[p.id, 1]]
		elif p.kind in ["foe", "foe_group"]:
			members = p.members
		if p.kind == "shrine":
			_add_shrine(ground.call(p.ref_xy[0], p.ref_xy[1]), shrines)
			continue
		var group: Array = []
		for m in members:
			for i in int(m[1]):
				var a = actor_script.new()
				var rec: Dictionary = npcs[m[0]] if p.kind == "npc" else foes[m[0]]
				a.setup(rec, p.kind != "npc")
				a.set_meta("placement", p.id)  # D3: Inspect shows the placements.json row
				if rec.get("body"):
					a.set_meta("model", String(rec.body))  # QS-2: a quest NPC's body (models.json key)
				var k := group.size()  # spread a group on a small ring (placements are about +-500 units anyway)
				var off := Vector2(150, 0).rotated(k * 2.4) if k else Vector2.ZERO
				add_child(a)
				if p.kind != "npc" and not p.get("ally", false) and rec.get("skill_ids"):  # FK-1: its own skills
					Content.foe_source("arm", [a, rec.skill_ids])
				var at: Vector3 = ground.call(p.ref_xy[0] + off.x, p.ref_xy[1] + off.y)
				var on := Game.to_ref(Game.nav.snap(at))  # stand on the pathing, so home is reachable
				a.global_position = ground.call(on.x, on.y)
				a.reset_physics_interpolation()
				a._home = a.global_position
				group.append(a)
		for a in group:
			a.group = group
			if p.get("ally", false):  # mission allies (npc6 in the Academy) follow and fight
				a.master = _player
			if a.hostile and drops:
				a.died.connect(_drop.bind(a, drops))
		actors.append_array(group)
		count += group.size()
	print("opengw foes: spawned %d actors from placements.json (%d hostile), %d shrines" % [count,
		actors.filter(func(a): return a.hostile).size(), shrines.size()])


func _drop(foe, table: Dictionary) -> void:
	if foe.has_meta("revived"):  # LO-3 (wiki "Loot"): "Foes that have been resurrected ... do not drop items nor gold"
		print("opengw loot: %s was resurrected: no drop" % foe.display_name)
		return
	var got: Array = preload("res://loot.gd").roll(foe, table, _droprate)
	if foe.has_meta("boss"):  # FO-9: a boss's gold x boss_gold (foes module)
		for g in got.filter(func(x): return x[0] == ""):
			g[1] *= int(Content.value("generated_foes", {}).get("boss_gold", 1))
	var wx: Array = preload("res://drops.gd").roll(foe, got, _droprate)  # WX-1 (B9: for every foe, the foes module's too; its old stand-in weapon, FO-11, is this path now)
	if wx:
		got.append(wx)
	drop_items(foe, got)


func drop_items(foe: Node3D, got: Array) -> void:
	## The drop path's tail: what a foe dropped, or a shrine gave (G5: the bridge's shrine_wire, a marker where she stands), to the ground.
	got = Hooks.ask("loot_roll", [foe, got], got)  # a module may add to or change what this foe dropped
	for i in got.size():
		var d := Node3D.new()
		d.set_script(preload("res://loot.gd"))
		d.item = got[i][0]
		d.amount = got[i][1]
		d.reserved = d.owner_for(_player) if got[i][0] != "" else null  # LT-1: party loot; LO-1 (wiki "Loot"): gold drops are unassigned
		d.position = foe.global_position + Vector3(0.6 * i, 0, 0.4)
		add_child(d)
		print("opengw loot: %s drops %s%s" % [foe.display_name if "display_name" in foe else foe.name, d.label(), "" if d.free_for_you() else " (reserved)"])


func _map_current(map_dir: String) -> bool:
	return preload("res://convert.gd").map_current(map_dir)  # its terrain.json map stamp (convert.gd PARTS)


static func _writable(dir: String) -> bool:
	## A missing cache dir counts as writable (the first run makes it).
	if not DirAccess.dir_exists_absolute(dir):
		return true
	var probe := dir.path_join(".write_probe")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	DirAccess.remove_absolute(probe)
	return true


func _ensure_data(args: Dictionary, cache: String, map_dir: String) -> bool:
	## [data]: the remembered game install or --gamedir (--yes: else the first detected install); convert if the cache is
	## missing.
	var cfg := ConfigFile.new()
	preload("res://save.gd").cfg_load(cfg, "user://opengw.cfg")
	var dir: String = args.get("gamedir", cfg.get_value("data", "game_dir", ""))
	var Setup := load("res://setup.gd")
	# complete = every cache-wide part's stamp (CACHE/version.txt, setup.gd per part) and this map's own stamp
	var stamp_ok: bool = preload("res://convert.gd").stale_parts(cache).is_empty()
	var complete := _map_current(map_dir) and stamp_ok
	if Setup.check(dir) != "" and not args.has("gamedir") and args.has("yes"):  # no screen to ask: the first install found
		var found: PackedStringArray = Setup.detect()
		print("opengw data: detected %d game install(s): %s" % [found.size(), ", ".join(found)])
		dir = found[0] if found else ""
	if Setup.check(dir) != "":
		print("opengw data: error: %s (pass --gamedir=<install>, or --yes to take the first one found)" % Setup.check(dir))
		return false  # plain error and a clean exit
	if (not complete or args.has("reconvert")) and not _writable(cache):  # a read-only shared cache (--cache) can't convert
		print("opengw data: error: cache %s is read-only and stale for this build (refresh it, or run on a private copy)" % cache)
		return false
	var screen = null
	if not complete or args.has("reconvert"):
		screen = Setup.new()
		add_child(screen)
	var remember := Settings.persist and not args.has("settings")  # tests (Settings.persist) never write the user's opengw.cfg
	if remember:
		preload("res://save.gd").cfg_load(cfg, "user://opengw.cfg")  # the screen may have saved module choices meanwhile
		cfg.set_value("data", "game_dir", dir)
		preload("res://save.gd").cfg_save(cfg, "user://opengw.cfg")
	print("opengw data: game install %s checked read-only%s" % [dir, ", remembered in %s" % ProjectSettings.globalize_path("user://opengw.cfg") if remember else " (scripted run: not remembered)"])
	if not complete or args.has("reconvert"):
		print("opengw data: converting for map %s into %s (the parts it needs: setup.gd logs them)" % [map_dir.get_file(), cache])
		if not (await screen.convert(dir, int(map_dir.get_file()), cache, stamp_ok and not args.has("reconvert"),
				args.has("reconvert"))).is_empty():
			return false
	if screen:
		screen.queue_free()
	if args.has("wiki"):  # --wiki=<dir>: names for foes and NPCs from a local wiki copy into user://names.json (Content.install_names)
		print("opengw data: %d names read from the local wiki copy" % preload("res://content.gd").install_names(String(args.wiki)))
	return true
