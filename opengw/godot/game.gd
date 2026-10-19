## The one game -> Godot transform. Data stays in game units; convert only here, at load.
## Game data: +x east, +y north, height +down: a left-handed frame (MAP.md, "Frame"), so the map below is a mirror.
## Godot: +x east, -z north, +y up. Terrain rows are stored north first (row 0 = max_y).

static var cache := ProjectSettings.globalize_path("user://cache")  # user dir opengw; main.gd: --cache
const WALL_LAYER := 8  # physics layer of prop walls (main.gd _add_props): the camera always, movement off the pathing (a move_step module)
const SEAT_LAYER := 16  # physics layer of the click shapes on a module's figures: no game body or ray uses it, only the module's own pick
const SCALE := 0.0254  # 1 game unit ~ 1 inch: a human body is 74 units tall (MODEL.md); change only here


static func lap(key: String, t0: int) -> void:
	## Adds the usec since t0 (Time.get_ticks_usec) to prof[key]; callers guard with `if Game.prof_on`.
	prof[key] = int(prof.get(key, 0)) + Time.get_ticks_usec() - t0


static func roll() -> float:
	## C-0r: a gameplay roll in [0, 1) (hits, crits, misses, drops). Cosmetic randomness (sounds) stays on randf().
	return rng.randf()


static func roll_range(a: float, b: float) -> float:
	return rng.randf_range(a, b)


static func roll_int(a: int, b: int) -> int:
	return rng.randi_range(a, b)


static func to_world(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, -h, -y) * SCALE


static func spots_text(spots: Array) -> String:
	## "x y kind; ..." (game ground units) for the load prints: a log reader walks to the nearest. spots: [[Vector2, kind], ...].
	return "; ".join(spots.map(func(s): return "%.0f %.0f %s" % [s[0].x, s[0].y, s[1]]))


static func to_ref(v: Vector3) -> Vector2:
	## Godot position -> game ground (x, y).
	return Vector2(v.x, -v.z) / SCALE


static func reaches(a: Node3D, b: Node3D, range_inches: float) -> bool:
	## MV-4: one reach rule for everyone: ground distance centre to centre within range_inches (game units; melee 144,
	## wiki "Range"), no body-edge bonus.
	return to_ref(a.global_position).distance_to(to_ref(b.global_position)) <= range_inches

# Session state that survives zoning (the scene reloads on every zone change).
static var zone := ""  # maps.json id of the zone being loaded
static var zone_since := 0  # CI-2: ticks (ms) when this zone was entered (/age)
static var arrive = null  # [x, y, yaw deg] where the next load puts the player, or null
static var loads := 0  # scene loads this run; test flags act on the first only
static var explore := 0  # game map id of zone "explore" (--explore, dev menu travel): a linked map with no maps.json entry
static var hops = null  # --hops: zone ids still to walk to, through this zone's portal (test)
static var mission_wipe := false  # a mission just failed on a party wipe: main.gd _on_death must not respawn the player here
static var test := ""  # step of a scripted test that spans zone changes
static var test_t0 := 0  # msec at the first load of a scripted test run (test.gd watchdog)
static var prof_on := false  # --stresstest: usec spent per system (AI, combat, pathing, effects), summed by lap()
static var prof := {}
static var nav = null  # nav.gd for the loaded zone (main.gd)
const CharState := preload("res://char_state.gd")
static var me: CharState:  # the local player's character (char_state.gd): entry 1 of the players registry (players.gd)
	get: return preload("res://players.gd").local().state
	set(v): preload("res://players.gd").local().state = v
static var rng := RandomNumberGenerator.new()  # C-0r: every gameplay roll (a co-op host owns it); --seed=N repeats a run
static var mods: Array = []  # enabled module ids, in order (opengw.cfg [modules] enabled, or --mods=a,b)

static var lang := 0  # text language (TEXT.md §3): 0 English .. 9; opengw.cfg [text] language or --lang
static var selected := false  # character select done this run (select.gd)
static var in_world := true  # SL-2: false while the character select screen is up: no saves, no play time
static var creating := false  # select.gd "Create": next first load opens character creation, reads no save
static var came_from := ""  # select.gd new_character: the character the creator's Back returns to ("" on a first start)
static var headless := DisplayServer.get_name() == "headless"  # no picture (scripted tests): textures stay as stored
static var called = null  # TG-2: the foe the player called (Ctrl+Space): the party attacks it (party_ai.gd leader_target)
static var god := false  # dev menu (module devmenu) cheat: the player takes no damage
static var saving := false  # save.gd on: normal play, or --save; scripted runs (--gamedir/--yes) and --nosave are off


static func profession() -> int:
	## The character's primary profession (1-6, the client exe numbering; look.profession), Ranger by default.
	return int(me.look.get("profession", 2))


static func secondary() -> int:
	## SEC-1: the character's secondary profession, 0 for none (never the primary).
	return secondary_of(me)


static func secondary_of(st) -> int:
	var s := int(st.secondary)
	return s if s > 0 and s != int(st.look.get("profession", 2)) else 0


static func set_secondary(prof: int, st = null) -> void:
	## SEC-1 (wiki "Secondary profession"): the engine hook content (a dialogue choice "secondary:<n>") or the dev flag
	## calls. The old secondary's attribute ranks go (their points come back: player.gd points_free sums ATTRS).
	st = st if st != null else me  # st: a character state (co-op: its own), me by default
	var old := secondary_of(st)
	if prof == int(st.look.get("profession", 2)):
		prof = 0
	if old > 0 and old != prof:
		for a in preload("res://content.gd").attributes(old).slice(1):
			st.attrs.erase(a)
	st.secondary = maxi(prof, 0)
	print("opengw player: secondary profession %d (%s)" % [secondary_of(st), preload("res://content.gd").profession_name(secondary_of(st)) if secondary_of(st) else "none"])


static func unlock_secondary(prof: int, st = null) -> void:
	## SEC-2: unlock prof as a secondary (the content hook, the dev flag) and take it.
	st = st if st != null else me
	if prof > 0 and prof != int(st.look.get("profession", 2)) and not st.secondaries.has(prof):
		st.secondaries.append(prof)
	set_secondary(prof, st)


static func can_switch_secondary(prof: int, in_town: bool) -> bool:
	## SEC-2 (wiki "Secondary profession"): "freely switch between all the unlocked secondary professions via the Skills
	## and Attributes Panel in any town or outpost".
	return in_town and me.secondaries.has(prof) and prof != secondary()


static func professions() -> Array:
	## SEC-1: your primary, then your secondary when you have one.
	return [profession()] + ([secondary()] if secondary() else [])


const THIRD := "third"  # CB-1: look.sex of the custom third body
const THIRD_PROF := 7  # the only profession that offers it
const THIRD_FILES := ["user://custom/assassin_third/assassin_third.gltf", "user://custom/assassin_third/assassin_third.glb",
	"user://custom/assassin_third.gltf", "user://custom/assassin_third.glb"]


static var third_dir := ""  # a test's own copy of the model to use instead (--custombodytest: never the user's files)


static func third_body() -> String:
	## CB-1: the user's own model for the third body (glTF, its PNGs beside it, read fresh at each load so a repainted
	## PNG shows on the next launch), "" when there is none. Only the player's own character wears it.
	var files: Array = THIRD_FILES if third_dir.is_empty() else ["gltf", "glb"].map(func(e): return third_dir.path_join(
		"assassin_third." + e))
	for f in files:
		if FileAccess.file_exists(f):
			return f
	return ""


static func base_sex(sex: String) -> String:
	## The sex whose data files a body uses: the third body's are the female ones.
	return "female" if sex == THIRD else sex


static func save_character() -> void:
	## The one writer of user://character.cfg: the look (create.gd) and progress (outposts visited).
	var cfg := ConfigFile.new()
	for key in me.look:
		cfg.set_value("character", key, me.look[key])
	for key in me.look_bad:  # SV-5: what couldn't be read stays in the file
		cfg.set_value("unreadable", key, me.look_bad[key])
	cfg.set_value("progress", "visited", me.visited)
	preload("res://save.gd").cfg_save(cfg, "user://character.cfg")
	if me.look.get("name", ""):
		preload("res://roster.gd").add(String(me.look.name))  # character select lists it
