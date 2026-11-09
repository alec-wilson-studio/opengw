extends RefCounted
## FO-1 (module foes, off by default, not authentic): an explorable area with no placed foes gets generated foe
## groups on its walkable pathing, spread over the map (seeded by the map, so a visit looks like the last one), away
## from the arrival point and portals. Bodies: creature models from models.json the cache has; label "Foe L<n>".
## They use the normal foe AI (aggro, chase, leash), die, give kill XP, and come back on every zone entry.
## ENC-1: who they are is sourced: each foe is one of the creatures the map's wiki page lists, at that page's level for
## it, with its profession and its skills (creatures.json, built by tools/gen/creatures.py from the wiki scrape; ids and
## numbers only). A map with no list gets none. Where the groups stand, how many to a group and the bodies are not
## sourced (GUESSES.md).

const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const Actor := preload("res://actor.gd")
const Nav := preload("res://nav.gd")
const CREATURES := "res://modules/foes/creatures.json"
static var _creatures = null


class Hunt extends Node:
	## B2-1 (milestone): on a hunt stage the waves come to the party for as long as the stage lasts, on the game clock (Actor.game_s: /pause holds it). The clock starts when the first client
	## is ready (+ wave_first_s); wave n is born at t_n (alforged.hunt_gap: the table's gap and breathers). Its members are generated.member() foes marked "wave": they are not a group
	## of the map and never go home. The boss group is placed by spawn() and is not a wave.
	var main: Node
	var table: Dictionary
	var spots: Array = []  # candidate spots, reference coordinates (the pathing's trapezoid centres, seeded order)
	var free: Callable  # a spot a wave may be born on (dry, clear of portals, shrines and towns, the arrival's region)
	var ground: Callable
	var ctx: Dictionary = {}  # looks, g, dm, map_id, hmult, cr (the creatures record), list ([[creature, level]])
	var rng := RandomNumberGenerator.new()
	var t0 := -1.0
	var n := 0  # waves born
	var next_at := 0.0  # stage time of the next wave
	var stopped := false
	var next_look := 0.0
	var next_track := 0.0
	var boss_dead := false
	var guarded := false
	var born_in := {}  # wave number -> members born so far
	var held := false  # a due wave waits for room (B2-5)
	var held_n := 0
	var held_size := 0
	var party := 0  # 2 or 4: the table rows this stage uses
	var queue: Array = []  # members still to be born: [stage s, creature id, level, spot, wave n, group]
	var trail: Array = []  # [[game s, anchor]], the last 3 s
	var last_dir := Vector2.ZERO  # the last wave's side from the anchor

	func _ready() -> void:
		for a in get_tree().get_nodes_in_group("actors"):  # B2-6.2: the boss's death stops the spawner; the wave foes alive fight on and are not replaced
			if a.has_meta("boss"):
				a.died.connect(_stop)

	func _stop() -> void:
		stopped = true
		boss_dead = true
		queue.clear()
		held = false
		print("opengw foes: (foes module) hunt: the boss is dead, no wave after wave %d" % n)

	func now() -> float:
		return Actor.game_s() - t0

	func bodies() -> Array:
		var out: Array = get_tree().get_nodes_in_group("players")  # the players' characters and the allies the party AI looks after (a pet is no body)
		for m in get_tree().get_nodes_in_group("party"):
			var ai = m.get_node_or_null("PartyAI")
			if not out.has(m) and (ai == null or ai.kind != "pet"):
				out.append(m)
		return out.filter(func(a): return a.alive())

	func row() -> Dictionary:
		## The setting's row for the party size at stage load (<= 2 living bodies: the party-2 rows; fixed at the first call), the knobs applied (B2-4).
		if party == 0:
			party = 2 if bodies().size() <= 2 else 4
		for r in table.settings:
			if int(r.party) == party and String(r.setting) == String(table.setting_names[clampi(int(Content.knob("wave_setting")), 0, 2)]):
				var gm := float(Content.knob("wave_gap_mult"))
				var add := int(Content.knob("wave_size_add"))
				return r.merged({ramp_s = float(Content.knob("wave_ramp_s")), gap_start_s = float(r.gap_start_s) * gm, gap_end_s = float(r.gap_end_s) * gm,
					wave_size = maxi(1, int(r.wave_size) + add), wave_size_late = maxi(1, int(r.wave_size_late) + add), breather_s = float(r.breather_s) * float(Content.knob("wave_breather_mult"))})
		return {}

	func _physics_process(_d: float) -> void:
		if stopped:
			return
		if t0 < 0.0:
			var br = main.get_node_or_null("Bridge")
			var ready_at := 0.0
			if br != null:
				var rs: Array = br.links.values().filter(func(lk): return lk.ready_at >= 0.0 and Actor.game_s() >= lk.ready_at)
				if rs.is_empty():
					return
				ready_at = rs.map(func(lk): return lk.ready_at).min()
			t0 = ready_at + float(Content.knob("wave_first_s"))
			next_at = 0.0
		if Actor.game_s() >= next_track and not bodies().is_empty():  # the anchor's trail is kept between births, or a wave never sees the party move
			next_track = Actor.game_s() + 0.25
			_track(_anchor())
		while not queue.is_empty() and now() >= float(queue[0][0]):
			_born(queue.pop_front())
		if Actor.game_s() >= next_look:  # once a second: a wave foe with no target (the give-up of a path-less chase, a dead target) turns on the nearest body again
			next_look = Actor.game_s() + 1.0
			for a in get_tree().get_nodes_in_group("actors"):
				if a.has_meta("wave") and a.alive() and not a.is_queued_for_deletion() and a.target == null:
					_hunt(a)
		var r := row()
		if r.is_empty() or bodies().is_empty():
			return
		if not guarded and int(Content.knob("wave_guards")) == 1:  # B2-6.5 (off): one opening group stands at each chest, no Patrol, no hunt
			guarded = true
			_guards(r)
		if held and live() + int(held_size) <= cap():  # B2-5: the held wave goes the moment the count has room
			held = false
			_wave(r, held_n)
		if now() < next_at:
			return
		var af = preload("res://modules/alforged/alforged.gd")
		n += 1
		var size: int = af.hunt_size(r, now())
		if live() + size > cap():  # a due wave that would pass the cap is held (the one held at most; a second due wave is dropped), the clock goes on
			if not held:
				held = true
				held_n = n
				held_size = size
				print("opengw foes: (foes module) hunt: wave %d held at the live cap %d (%d live)" % [n, cap(), live()])
		else:
			_wave(r, n)
		next_at = now() + af.hunt_gap(r, now()) + (float(r.breather_s) if n % int(r.breather_every) == 0 else 0.0)

	func _hunt(a: Node) -> void:
		## B2-3: the nearest living party body is this foe's target (the chase steers at its live position; no distance limit).
		var here: Vector2 = Game.to_ref(a.global_position)
		var near: Array = bodies()
		if near.is_empty():
			return
		near.sort_custom(func(x, y): return Game.to_ref(x.global_position).distance_squared_to(here) < Game.to_ref(y.global_position).distance_squared_to(here))
		a.aggro(near[0])

	func _guards(r: Dictionary) -> void:
		var chests = main.get_node_or_null("Chests")
		if chests == null:
			return
		var af = preload("res://modules/alforged/alforged.gd")
		for c in chests.chests:
			var at: Vector2 = Game.to_ref(c.at)
			var group: Array = []
			for k in af.hunt_pick(table, 1, int(r.party), false, rng).size():
				var who: Array = af.hunt_pick(table, 1, int(r.party), false, rng)
				var lv: int = int(ctx.list.filter(func(x): return int(x[0]) == int(who[k]))[0][1])
				var a = load("res://modules/foes/gen_foes.gd").member(main, [who[k], lv], ctx.cr.monsters[str(int(who[k]))], ctx.looks[rng.randi() % ctx.looks.size()] if ctx.looks else "", float(ctx.hmult) * float(Content.knob("foe_health_mult")), ctx.g, ctx.dm, int(ctx.map_id), ground, lv, at + Vector2(float(Content.knob("wave_spread")) / 2.0, 0).rotated(k * 2.4), group)
				group.append(a)

	func live() -> int:
		## Live wave foes plus the members waiting to be born.
		return get_tree().get_nodes_in_group("actors").filter(func(a): return a.has_meta("wave") and a.alive() and not a.is_queued_for_deletion()).size() + queue.size()

	func cap() -> int:
		return int(Content.knob("wave_live_cap_p2" if party <= 2 else "wave_live_cap_p4"))

	func _wave(r: Dictionary, no: int) -> void:
		var af = preload("res://modules/alforged/alforged.gd")
		var late: bool = af.hunt_size(r, now()) == int(r.wave_size_late) and int(r.wave_size_late) != int(r.wave_size)
		var who: Array = af.hunt_pick(table, no, int(r.party), late, rng)
		var mode := String(r.directions)
		var at: Vector2 = _spot(mode)
		if at == Vector2.INF or who.is_empty():
			print("opengw foes: (foes module) hunt: wave %d skipped (no spot)" % (no))
			return
		var group: Array = []
		var stagger := float(table.stagger_s.get(str(int(r.party)), 0.0))
		var split: Vector2 = Vector2.INF
		if mode == "any_split" and no >= 5 and who.size() >= 2:  # brutal: from wave 5 two halves from opposite sides, 2 s apart
			var first := last_dir
			split = _spot("opposite", first)
			last_dir = first
		for k in who.size():
			var half: bool = split != Vector2.INF and k >= who.size() / 2
			var lv: int = int(ctx.list.filter(func(x): return int(x[0]) == int(who[k]))[0][1])
			var due := now() + (2.0 if half else 0.0) + (k * stagger if mode != "any_split" else 0.0)
			queue.append([due, int(who[k]), lv, split if half else at, no, group, k])
		queue.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		while not queue.is_empty() and now() >= float(queue[0][0]):
			_born(queue.pop_front())
		print("opengw foes: (foes module) hunt: wave %d at %.0f s, %d foes at (%.0f, %.0f)%s" % [no, now(), who.size(), at.x, at.y, ", halves from opposite sides" if split != Vector2.INF else ""])

	func _born(e: Array) -> void:
		var c: Dictionary = ctx.cr.monsters[str(e[1])]
		var spread := float(Content.knob("wave_spread"))
		var a = load("res://modules/foes/gen_foes.gd").member(main, [e[1], e[2]], c, ctx.looks[rng.randi() % ctx.looks.size()] if ctx.looks else "", float(ctx.hmult) * float(Content.knob("foe_health_mult")), ctx.g, ctx.dm, int(ctx.map_id), ground, e[2], e[3] + Vector2(spread / 2.0, 0).rotated(int(e[6]) * 2.4), e[5])
		a.set_meta("wave", e[4])
		born_in[e[4]] = int(born_in.get(e[4], 0)) + 1
		a.leash = 0.0  # a wave never goes home: it hunts (B2-3)
		a.knob_base("run_speed", "wave_run_ranged" if a.has_meta("ranged") else "wave_run_melee", Game.SCALE)  # the calm run of a patrol, measured
		_hunt(a)
		e[5].append(a)

	func _anchor() -> Vector2:
		var bs := bodies()
		return bs.reduce(func(c, b): return c + Game.to_ref(b.global_position), Vector2.ZERO) / float(bs.size())

	func _heading(here: Vector2) -> Vector2:
		## The anchor's way over the last 3 s (ZERO: it moved less than 150 u, so any side does).
		_track(here)
		var d: Vector2 = here - trail[0][1]
		return d.normalized() if d.length() >= 150.0 else Vector2.ZERO

	func _track(here: Vector2) -> void:
		trail.append([Actor.game_s(), here])
		while trail.size() > 1 and Actor.game_s() - float(trail[0][0]) > 3.0:
			trail.pop_front()

	func _spot(mode := "front", ref := Vector2.ZERO) -> Vector2:
		## B2-2: a trapezoid centre 2000 to 2500 u (wave_spawn_min / _max) from the party's centre and at least the minimum from every body, the walk there no more than 1.5 times the straight line,
		## on the heading side (within 30 degrees of it, or a flank within 90 of the last wave's side) when it moved; one a wall hides (its walk 1.2 times the line or more) is preferred (all of them with wave_spawn_hidden 1).
		## No candidate: the band widens by 500 u a try up to 4000 u, then the wave is skipped.
		var at := _anchor()
		var head := _heading(at)
		var lo := float(Content.knob("wave_spawn_min"))
		var hi := float(Content.knob("wave_spawn_max"))
		var bs := bodies()
		var wa: Vector3 = bs[0].global_position
		var ok: Array = spots.filter(func(q): return free.call(q))
		for widen in 8:
			var cand: Array = []
			for q in ok:
				var d: float = q.distance_to(at)
				if d < lo or d > hi + 500.0 * widen or not bs.all(func(b): return Game.to_ref(b.global_position).distance_to(q) >= lo):
					continue
				var dir: Vector2 = (q - at).normalized()
				if mode == "opposite":
					if absf(ref.angle_to(dir)) < deg_to_rad(120.0):
						continue
				elif mode != "any_split" and head != Vector2.ZERO and absf(head.angle_to(dir)) > deg_to_rad(30.0):
					if not (mode == "front_flank" and last_dir != Vector2.ZERO and absf(last_dir.angle_to(dir)) <= deg_to_rad(90.0) and absf(head.angle_to(dir)) <= deg_to_rad(120.0)):
						continue
				var walk: float = Nav.length(wa, Game.nav.path(Game.to_world(q.x, q.y, wa.y), wa))
				if walk > 1.5 * d:
					continue
				cand.append([q, walk / d])
			var hidden: Array = cand.filter(func(c): return c[1] >= 1.2)
			if int(Content.knob("wave_spawn_hidden")) == 1:
				cand = hidden
			elif not hidden.is_empty():
				cand = hidden
			if not cand.is_empty():
				var q: Vector2 = cand[rng.randi() % cand.size()][0]
				last_dir = (q - at).normalized()
				return q
			if hi + 500.0 * widen >= maxf(hi, 6000.0):
				break
		return Vector2.INF


class Event extends Node:
	## G9 (author 8 Nov): the boss event of a stage with a shrine. The boss group is not placed at load: start() (a kneel at the shrine, or a click on it: the bridge's shrine_wire) begins it,
	## once. `waves` waves of the stage's own table are born at the boss spot, gap_s apart, then the boss group by spawn()'s own draw; its kill is the stage's boss kill as before.
	var main: Node
	var at := Vector2.ZERO  # the boss spot (reference coordinates)
	var shrine := Vector2.ZERO  # where the shrine stands: off the spot, toward the arrival
	var shrine_w := Vector3.ZERO  # the same, on the walkable ground
	var spots: Array = []  # G5/G6: where the stage's other shrines stand (walkable ground): off other group spots of the same draw
	var place: Callable  # spawn()'s boss group, by its own draw: -> the members
	var wave: Callable  # (k) -> the members of event wave k, born at the spot
	var waves := 0
	var gap := 0.0
	var t0 := -1.0  # game seconds it started; < 0: not yet
	var born := 0  # waves born
	var boss: Array = []  # the boss group once born
	var boss_dead := false  # its boss fell: the stage's way on is open (main.gd _portal_open)

	func start() -> bool:
		if t0 >= 0.0:
			return false
		t0 = Actor.game_s()
		print("opengw foes: (foes module) boss event: started at (%.0f, %.0f): %d waves %.0f s apart, then the boss" % [at.x, at.y, waves, gap])
		return true

	func over() -> bool:
		return not boss.is_empty()

	func _physics_process(_d: float) -> void:
		if t0 < 0.0 or over():
			return
		var t := Actor.game_s() - t0
		while born < waves and t >= born * gap:
			var n: int = wave.call(born).size()
			born += 1
			print("opengw foes: (foes module) boss event: wave %d of %d, %d foes" % [born, waves, n])
		if born >= waves and t >= waves * gap:
			boss = place.call()
			var hunt = main.get_meta("hunt") if main.has_meta("hunt") else null
			for a in boss:
				if a.has_meta("boss"):
					a.died.connect(func(_by = null): boss_dead = true)
					if hunt != null and is_instance_valid(hunt):
						a.died.connect(hunt._stop)  # B2-6.2, as Hunt._ready does for a boss placed at load
			print("opengw foes: (foes module) boss event: the boss group, %d foes" % boss.size())


class Patrol extends Node:
	## A group walking between two points: while nobody in it fights or walks home, every member's home moves to the
	## other point (actor.gd walks a foe to its home), keeping its place in the group.
	var group: Array = []
	var points: Array = []  # Vector3: its spawn, the far point
	var at := 0
	var wait := 0.0  # seconds at an end (the patrol row's wait_s)
	var _wait := 0.0

	func _ready() -> void:
		name = "Patrol"

	func _physics_process(dt: float) -> void:
		var live := group.filter(func(a): return is_instance_valid(a) and a.alive())
		if live.is_empty() or live.any(func(a): return a.target != null or a.returning):
			return
		var lead = live[0]
		if lead.global_position.distance_to(lead._home) > 2.0:
			return  # still walking there
		_wait -= dt
		if _wait > 0.0:
			return
		_wait = wait
		at = 1 - at
		var step: Vector3 = (points[1] - points[0]) * (1.0 if at == 1 else -1.0)
		for a in live:
			a._home = Game.nav.snap(a._home + step)
		print("opengw foes: patrol (%d foes) heads to point %d" % [live.size(), at])


static func patrol_at(poly: Array, wait: float, speed: float, t: float) -> Vector2:
	## CR, where a Patrol group stands t seconds after the load: it sets off along poly (game units, spot to far point) at once, waits `wait` at each end, and walks back (Patrol above;
	## the same clock, so the pace meter and the walk agree).
	var len := 0.0
	for i in range(1, poly.size()):
		len += poly[i - 1].distance_to(poly[i])
	var leg := len / speed
	var u := fposmod(t, 2.0 * (leg + wait))
	var d := 0.0
	if u < leg:
		d = u * speed
	elif u < leg + wait:
		d = len
	elif u < 2.0 * leg + wait:
		d = len - (u - leg - wait) * speed
	for i in range(1, poly.size()):
		var seg: float = poly[i - 1].distance_to(poly[i])
		if d <= seg or i == poly.size() - 1:
			return poly[i - 1].lerp(poly[i], clampf(d / seg, 0.0, 1.0) if seg > 0.0 else 0.0)
		d -= seg
	return poly[0]


static func _along(pts: Array, q: Vector2, lo: float, hi: float) -> Array:
	## CR, the points of a route (game units) lo to hi further on from the point nearest q (the way on, else back): where a road pack walks to.
	var near := 0
	for i in pts.size():
		if pts[i].distance_to(q) < pts[near].distance_to(q):
			near = i
	for dir in [1, -1]:
		var out: Array = []
		var acc := 0.0
		var i := near
		while i + dir >= 0 and i + dir < pts.size() and acc <= hi:
			acc += pts[i].distance_to(pts[i + dir])
			i += dir
			if acc >= lo and acc <= hi:
				out.append(pts[i])
		if not out.is_empty():
			return out
	return []


static func demo() -> Dictionary:
	## DEMO: the per-map rows of the demo_foes row (placed_off, group_size, level_cap, health_mult, no_healers, looks, boss), read only with the bridge module on.
	return Content.value("demo_foes", {}) if Content.feature("bridge") else {}


static func shrine_on(map_id: int) -> bool:
	## G9: this map's stage row has a shrine (modules/bridge stages), so its boss group waits for the event. Knob boss_shrine 0: the old layout, the boss group placed at load.
	return int(Content.knob("boss_shrine")) == 1 and Content.value("stages", []).any(func(r): return str(r.get("foes", "")) == str(map_id) and bool(r.get("shrine", false)))


static func party_near(tree: SceneTree, from: Vector3) -> Node:
	## The living party body nearest from (players, heroes and henchmen; a pet is no body), or null.
	var out: Array = tree.get_nodes_in_group("players")
	for m in tree.get_nodes_in_group("party"):
		var ai = m.get_node_or_null("PartyAI")
		if not out.has(m) and (ai == null or ai.kind != "pet"):
			out.append(m)
	out = out.filter(func(a): return a.alive())
	out.sort_custom(func(x, y): return x.global_position.distance_squared_to(from) < y.global_position.distance_squared_to(from))
	return out[0] if out else null


static func bodies() -> Array:
	## models.json keys that have a body size (self-contained creatures, no human bodies).
	var out := []
	var models: Dictionary = Content.data("models")
	for k in models:
		var m = models[k]
		if m is Dictionary and m.has("model") and not m.has("anim") \
				and Content.data("body_sizes").has(preload("res://convert.gd").model_key(m)):
			out.append(k)
	out.sort()
	return out


static func region(at: Vector3) -> int:
	## GR-1: the connected pathing region at `at` (NV-1 nav.gd region_of: >= 1, -1 off the pathing); 0 before NV-1.
	if Game.nav != null and Game.nav.has_method("region_of"):
		return int(Game.nav.region_of(at))
	return 0


const ARMOR_TYPES := ["blunt", "piercing", "slashing", "cold", "earth", "fire", "lightning"]  # creatures.json ar order


static func armor_table(ar: Array, level: int) -> Dictionary:
	## CT-5: a creature's armor by type from its page's table(s) (creatures.json ar: [[table level, 7 ratings], ...]):
	## the table at its level, else the nearest one moved 3 a level (wiki "Armor rating": 3 x level + a bonus; that the
	## per-type offsets stay put is GUESSES.md). {} without a table.
	var best = null
	for e in ar:
		if best == null or absi(int(e[0]) - level) < absi(int(best[0]) - level):
			best = e
	if best == null:
		return {}
	var out := {}
	for i in ARMOR_TYPES.size():
		out[ARMOR_TYPES[i]] = int(best[1][i]) + 3 * (level - int(best[0]))
	return out


static func creatures() -> Dictionary:
	## ENC-1: {maps: {client map id: [[creature id, level], ...]}, monsters: {creature id: {lvls, prof, boss, skills}},
	## placed}; {} without the file.
	if _creatures == null:
		var d = JSON.parse_string(FileAccess.get_file_as_string(CREATURES)) if FileAccess.file_exists(CREATURES) else null
		_creatures = d if d is Dictionary else {}
		var extra: Dictionary = Content.value("generated_foes", {}).get("extra_maps", {})  # DM-1: lists the scrape lacks
		if not _creatures.is_empty():
			for k in extra:
				if not _creatures.maps.has(k):
					_creatures.maps[k] = extra[k]
	return _creatures


static func foe(level: int, look: String, health_mult := 1.0):
	## One generated foe (not in the tree yet): "Foe L<n>", the creature health rule (level x 20 + 80) and the creature
	## default damage, a creature body if given.
	var a = load("res://actor.gd").new()
	a.setup({id = "gen_foe", name = "Foe L%d" % level, level = level, health = roundi(load("res://actor.gd").creature_health(level) * health_mult),  # FH-3: the Level table (DEMO: a map row may scale it)
		armor = {piercing = load("res://actor.gd").creature_armor(level, 0)}}, true)  # RE-1: 3 x level (+ a caster's bonus)
	if look:
		a.set_meta("model", look)  # actor.gd _ready: this body instead of the id's
	return a


static func boss_draw(run_seed: int, map_id: int, row: Dictionary, spots_far: int) -> Dictionary:
	## BS-1: the run's boss: which of the row's spots (the farthest first; spots_far: how many spots the map has) and which of its creatures. A pure function of the seed and the map, so a seed names its boss (milestone: tests and the recording checklist read it).
	var brng := RandomNumberGenerator.new()
	brng.seed = hash([run_seed, map_id, "boss"])
	var spot := brng.randi_range(0, mini(int(row.get("spots", 1)), spots_far) - 1)
	return {spot = spot, creature = int(row.creatures[brng.randi_range(0, row.creatures.size() - 1)])}


static func view_first(map_id: int) -> float:
	## milestone: how near the arrival (game units) a stage's first group stands: the demo_foes view_first row's default, a map's own number (0: none) over it.
	var v: Dictionary = demo().get("view_first", {})
	return float(v.get("maps", {}).get(str(map_id), v.get("default", 0)))


static func road(start: Vector3, boss: Vector3, exit_w: Vector3) -> PackedVector3Array:
	## CN: the demo route, one walk: the arrival to the boss group, then on to the stage's exit (nav points; spawn places the road packs on it, pace measures it).
	return Game.nav.path(start, boss) + Game.nav.path(boss, exit_w)


static func _sample(route: PackedVector3Array, from: Vector3) -> Dictionary:
	## Points every 250 u along a route and the run time (s, at the run_speed knob) at each: {pts (game units), at}.
	var pts: Array = [Game.to_ref(from)]
	var at: Array = [0.0]
	var speed := float(Content.knob("run_speed"))
	for q in route:
		var a: Vector2 = pts[-1]
		var b := Game.to_ref(q)
		var n := maxi(1, int(a.distance_to(b) / 250.0))
		var base: float = float(at[-1])
		for i in n:
			pts.append(a.lerp(b, float(i + 1) / n))
			at.append(base + a.distance_to(b) * float(i + 1) / n / speed)
	return {pts = pts, at = at}


static func pace(route: PackedVector3Array, from: Vector3, groups: Array, reach: float, merge_s := 0.0) -> Dictionary:
	## CJ/CN, the shared pace metric (any stage with a pace row), headless: a runner along route (nav points from `from`, at the run_speed knob) meets foe groups.
	## groups: ground (x, y) points in game units, or {poly, wait, speed} for a patrol (CR: its walk in game units, the wait at its ends and the foe's own run speed in u/s, patrol_at), the boss group not among them (the road ends on it); a group is met at the first point of the route within reach (the aggro range) of it;
	## met packs less than merge_s apart are one fight (as live's count did). Returns {met (fights), hits (the run second of each), secs (the run), median (seconds between one fight and the next, INF under two), longest (the longest stretch with no fight: the arrival to the first, between two, the last to the end; the whole run with none)}.
	var sm := _sample(route, from)
	var pts: Array = sm.pts
	var at: Array = sm.at
	var secs: float = float(at[-1])
	var raw: Array = []
	for g in groups:
		for i in pts.size():
			var where: Vector2 = patrol_at(g.poly, float(g.wait), float(g.speed), at[i]) if g is Dictionary else g  # CR: a patrol is where its clock has it when the runner is there
			if pts[i].distance_to(where) <= reach:
				raw.append(at[i])
				break
	raw.sort()
	var hits: Array = []
	for i in raw.size():
		if i == 0 or raw[i] - raw[i - 1] >= merge_s:
			hits.append(raw[i])
	var gaps: Array = []
	for i in range(1, hits.size()):
		gaps.append(hits[i] - hits[i - 1])
	gaps.sort()
	var edges: Array = [0.0] + hits + [secs]
	var longest := 0.0
	for i in range(1, edges.size()):
		longest = maxf(longest, edges[i] - edges[i - 1])
	return {met = hits.size(), hits = hits, secs = secs, median = gaps[gaps.size() / 2] if gaps.size() >= 1 else INF, longest = longest}


static func road_packs(route: PackedVector3Array, from: Vector3, every_s: float, within: float, spots: Array, taken: Array, spacing: float, reach: float, lead := 0.0, view := 0.0) -> Array:
	## CN, the shared road rule (any stage with a roads row): a pack every every_s seconds of the run along route, centred in the run (n = the run / every_s, rounded, at least 1, each at (k + 0.5) of its share),
	## the first one stands lead game units from the arrival (as the crow flies) when that is nearer (milestone's view: a foe in sight at the arrival), each on the spot of `spots` (game units, already free ground) nearest its place on the road and within `within` of it, spacing from the packs `taken` already stand. A place with no such spot gets no pack.
	var sm := _sample(route, from)
	var secs: float = float(sm.at[-1])
	var n := maxi(1, roundi(secs / every_s))
	var out: Array = []
	var first: Array = []  # per sample, the run second its ground is first within reach: a road walked twice (out to the boss, back to the exit) meets a pack on the first pass
	for i in sm.pts.size():
		var j := 0
		while sm.pts[j].distance_to(sm.pts[i]) > reach:
			j += 1
		first.append(sm.at[j])
	for k in n:
		var t := (k + 0.5) * secs / n
		var idx := 0
		for i in sm.pts.size():
			if absf(first[i] - t) < absf(first[idx] - t):
				idx = i
		var want: Vector2 = sm.pts[idx]
		var best := Vector2.INF
		if k == 0 and lead > 0.0:  # the free road spot nearest `lead` out from the arrival (as the crow flies), no further than lead + view
			for q in spots:
				if sm.pts.any(func(p): return p.distance_to(q) <= within) and absf(q.distance_to(sm.pts[0]) - lead) <= view \
						and (best == Vector2.INF or absf(q.distance_to(sm.pts[0]) - lead) < absf(best.distance_to(sm.pts[0]) - lead)):
					best = q
			if best != Vector2.INF:
				out.append(best)
				continue
		for q in spots:
			if q.distance_to(want) <= within and (best == Vector2.INF or q.distance_to(want) < best.distance_to(want)) \
					and not out.any(func(p): return q.distance_to(p) < spacing) and not taken.any(func(p): return q.distance_to(p) < spacing):
				best = q
		if best != Vector2.INF:
			out.append(best)
	return out


static func wave_draw(map_id: int, run_seed: int, boss: bool, table = null) -> Array:
	## WV-1: a map's waves from its budget (demo_foes waves) out of modules/alforged/waves_<map>.json. The same run seed draws the same.
	var af = load("res://modules/alforged/alforged.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, map_id])
	return af.draw_waves(table if table != null else af.table("waves_%d" % map_id), int(demo().waves.budget[str(map_id)]), boss, rng)


static func spawn(main: Node, paths: PackedFloat32Array, ground: Callable, dry: Callable, start: Vector3, _player_level: int,
		avoid: Array, map_id: int, shrine_pts := [], towns := [], groups := -1) -> Array:
	## towns: outpost polygons on this map file (game units): crossing one zones you into the town, so nothing goes there.
	## Returns the actors added. paths: trapezoids (yt, yb, xtl, xtr, xbl, xbr) in game units; avoid: portal points.
	var g: Dictionary = Content.value("generated_foes", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id
	var prng := RandomNumberGenerator.new()  # patrols roll apart, so they don't change the groups
	prng.seed = map_id + 1
	var dm := demo()
	var prow: Dictionary = {share = float(g.get("patrol_share", 0.0)), min = float(g.get("patrol_min", 0.0)), max = float(g.get("patrol_max", 0.0)), wait_s = float(Content.knob("foes_patrol_wait")), exempt = [], road_packs = "off"}
	prow.merge(dm.get("patrol", {}).get(str(map_id), {}), true)  # CR: a stage map's own demo_foes.patrol row (the stage gate covers it), else FO-3's generated_foes values
	var cr := creatures()
	var list: Array = cr.get("maps", {}).get(str(map_id), [])  # ENC-1: [creature id, its level on this map]
	var own: Array = dm.get("looks", {}).get(str(map_id), [])  # DEMO: the map's own bodies (a row), not a pick from every creature body
	var looks: Array = own if own else bodies()
	if str(map_id) in dm.get("no_healers", []):  # DEMO: no foe whose primary profession heals: a group that heals itself cannot be worn down
		list = list.filter(func(e): return int(cr.monsters[str(int(e[0]))].prof[0]) not in dm.get("healer_professions", []).map(func(x): return int(x)))
	var gsize: Array = dm.get("group_size", {}).get(str(map_id), [g.group_min, g.group_max])  # DEMO: a map's own group sizes
	var cap := int(dm.get("level_cap", {}).get(str(map_id), 0))  # DEMO: foes no higher than this (0: the map's own levels)
	var hmult := float(dm.get("health_mult", {}).get(str(map_id), 1.0))  # DEMO: a map's foes at this share of the Level table's health
	var boss_row: Dictionary = dm.get("boss", {}).get(str(map_id), {})  # DEMO: {creatures, spots, level}: the boss group's first foe
	if list.is_empty():
		print("opengw foes: (foes module) map %d has no sourced foe list: no generated foes" % map_id)
		return []
	var bosses: Array = list.filter(func(e): return int(cr.monsters[str(int(e[0]))].boss))
	var others: Array = list.filter(func(e): return not int(cr.monsters[str(int(e[0]))].boss))
	var s := Game.to_ref(start)
	var picks: Array[Vector2] = []
	var cands: Array[Vector2] = []
	for i in range(0, paths.size(), 6):
		cands.append(Vector2((paths[i + 2] + paths[i + 3] + paths[i + 4] + paths[i + 5]) / 4, (paths[i] + paths[i + 1]) / 2))
	for i in range(cands.size() - 1, 0, -1):  # seeded shuffle
		var j := rng.randi_range(0, i)
		var t := cands[i]
		cands[i] = cands[j]
		cands[j] = t
	var spacing := float(demo().get("spacing", {}).get(str(map_id), g.spacing))  # CJ: a stage map's own demo_foes.spacing row (the stage gate covers it), else FO-1's generated_foes.spacing
	var home := region(start)  # GR-1: only ground you can walk to from the arrival point (0: nav.gd has no regions)
	var cut := 0
	var free := func(q: Vector2) -> bool:  # CN: a spot a group may stand on (the arrival, water, portals, shrines, towns clear), the road packs choose from the same
		return q.distance_to(s) >= float(g.clear_spawn) and dry.call(q.x, q.y) \
				and not avoid.any(func(p): return q.distance_to(p) < float(g.clear_portal)) \
				and not shrine_pts.any(func(p): return q.distance_to(p) < float(g.get("clear_shrine", 0))) \
				and not _in_town(q, towns, float(g.clear_portal))
	var pin = boss_row.get("at")  # GG: optional [x, y] (reference units): the drawn boss spot moves to the free spot nearest it, the other groups as drawn; absent: BS-1 as before
	var pin_q = null
	if pin is Array and pin.size() == 2:
		var ap := Vector2(float(pin[0]), float(pin[1]))
		var by_near := cands.duplicate()
		by_near.sort_custom(func(a, b): return a.distance_to(ap) < b.distance_to(ap))
		for q in by_near:
			if (home <= 0 or region(Game.to_world(q.x, q.y, 0.0)) == home) and free.call(q):
				pin_q = q
				print("opengw foes: (foes module) boss pinned near (%.0f, %.0f): spot (%.0f, %.0f)" % [ap.x, ap.y, q.x, q.y])
				break
		if pin_q == null:
			print("opengw foes: (foes module) boss pin (%.0f, %.0f) found no free spot on the arrival's ground: the drawn far spot instead" % [ap.x, ap.y])
	for q in cands:
		if picks.size() >= (int(g.get("max_groups", 0)) if groups < 0 else groups):  # DM-1: a fill's own count
			break
		if home > 0 and region(Game.to_world(q.x, q.y, 0.0)) != home:
			cut += 1
			continue
		if not free.call(q) or picks.any(func(p): return q.distance_to(p) < spacing):
			continue
		picks.append(q)
	if home > 0:
		print("opengw foes: (foes module) region %d: %d spot(s) skipped on ground you can't walk to" % [home, cut])
	var out := []
	var boss_at := -1
	if boss_row and picks:  # BS-1 (author, decision 16): one of the row's spots picks farthest from the arrival point, and one of its creatures (the region's named bosses), drawn per run
		var far := range(picks.size())
		far.sort_custom(func(a, b): return picks[a].distance_to(s) > picks[b].distance_to(s))
		var draw := boss_draw(Game.rng.seed, map_id, boss_row, far.size())
		boss_at = far[draw.spot]
		if pin_q != null:  # GG: the boss group takes the pinned spot; a group within spacing of it takes the boss's drawn spot, any other there is dropped
			var old_q: Vector2 = picks[boss_at]
			picks[boss_at] = pin_q
			var crowd: Array = range(picks.size()).filter(func(i): return i != boss_at and picks[i].distance_to(pin_q) < spacing)
			if not crowd.is_empty() and old_q.distance_to(pin_q) >= spacing:
				picks[crowd.pop_front()] = old_q
			crowd.reverse()
			for i in crowd:
				picks.remove_at(i)
				if i < boss_at:
					boss_at -= 1
			if not crowd.is_empty():
				print("opengw foes: (foes module) boss pin: %d group(s) within spacing of it dropped" % crowd.size())
		boss_row = boss_row.merged({creature = draw.creature}, true)
	var hunt_name := ""  # B2-1: a stage with a hunt row (modules/bridge stages) places only its boss group; the waves come to the party (Hunt)
	if Content.feature("waves") and int(Content.knob("wave_hunt")) == 1:
		for r in Content.value("stages", []):
			if str(r.get("foes", "")) == str(map_id) and r.get("hunt") != null:
				hunt_name = String(r.hunt)
	if hunt_name != "" and boss_at >= 0:
		picks = [picks[boss_at]]
		boss_at = 0
	var road_n := 0  # CR: the first road_n picks are the road packs; road_pts the route they stand on (game units)
	var road_pts: Array = []
	var rrow: Dictionary = dm.get("roads", {}).get(str(map_id), {}) if Content.feature("waves") else {}  # CN (the waves mode, where the pace is judged; off: the old layout): a stage with a roads row puts its packs on the demo route (arrival -> boss -> exit), not spread over the map; none: today's spread
	var exits: Array = main._portals.filter(func(p): return str(p.get("to", "")) == str(rrow.get("exit", "")) and p.has("ref_xy")) if not rrow.is_empty() else []
	if not rrow.is_empty() and exits.is_empty():
		print("opengw foes: (foes module) map %d: roads row but no portal to %s: the old spread" % [map_id, rrow.get("exit", "")])
	if boss_at >= 0 and not exits.is_empty():
		var bw: Vector3 = Game.nav.snap(ground.call(picks[boss_at].x, picks[boss_at].y))
		var ew: Vector3 = Game.nav.snap(ground.call(exits[0].ref_xy[0], exits[0].ref_xy[1]))
		var route: PackedVector3Array = road(start, bw, ew)
		var spots: Array = (cands + _sample(route, start).pts).filter(func(q): return free.call(q) and (home <= 0 or region(Game.to_world(q.x, q.y, 0.0)) == home))  # the pathing's spots and the road itself (ground a runner walks)
		var on_road: Array = road_packs(route, start, float(rrow.every_s), float(rrow.within), spots, [picks[boss_at]], spacing, float(rrow.reach), (float(g.clear_spawn) + view_first(map_id)) / 2.0, (view_first(map_id) - float(g.clear_spawn)) / 2.0)
		var sm: Dictionary = _sample(route, start)
		var off := picks.filter(func(q): return q != picks[boss_at] and not sm.pts.any(func(p): return p.distance_to(q) <= float(rrow.off)))  # the spread's other packs keep off the road
		picks = Array(on_road + off + [picks[boss_at]], TYPE_VECTOR2, "", null)
		boss_at = picks.size() - 1
		road_n = on_road.size()
		road_pts = sm.pts
		print("opengw foes: (foes module) map %d roads: %d packs on the route (%.0f s run), %d off it" % [map_id, on_road.size(), sm.at[-1], off.size()])
	var wv: Array = []  # WV-1: the drawn wave rows (one per group but the boss group), a map's own waves table; off: today's groups
	if Content.feature("waves") and dm.get("waves", {}).get("budget", {}).has(str(map_id)):
		wv = wave_draw(map_id, Game.rng.seed, boss_at >= 0).slice(0, int(dm.waves.get("groups", {}).get(str(map_id), 99)))  # the wave groups a loop has (the row), the boss group besides
		var keep := range(picks.size()).filter(func(i): return i != boss_at).slice(0, wv.size())  # the boss group always stays, the farthest
		if boss_at >= 0:
			keep.append(boss_at)
		picks = Array(keep.map(func(i): return picks[i]), TYPE_VECTOR2, "", null)
		boss_at = picks.size() - 1 if boss_at >= 0 else -1
		wv = wv.slice(0, picks.size() - (1 if boss_at >= 0 else 0))  # the spots there were
		print("opengw foes: (foes module) waves seed %d: %d wave groups, cost %d of %d" % [Game.rng.seed, wv.size(), wv.reduce(func(a, r): return a + int(r.cost), 0), int(dm.waves.budget[str(map_id)])])
	var view := view_first(map_id) if hunt_name == "" else 0.0  # milestone: a stage's first group stands this near the arrival, so a foe is in view when it opens: if no group does, the non-boss spot nearest the arrival is replaced, in place (its wave row and the boss spot stay), by the nearest spot that passes the same filters
	if view > 0.0:
		var ni := -1
		for i in picks.size():
			if i != boss_at and (ni < 0 or picks[i].distance_to(s) < picks[ni].distance_to(s)):
				ni = i
		if ni >= 0 and picks[ni].distance_to(s) > view:
			var rest := picks.duplicate()
			rest.remove_at(ni)
			var best := Vector2.INF
			for q in cands:
				var d := q.distance_to(s)
				if d >= float(g.clear_spawn) and d < picks[ni].distance_to(s) and (best == Vector2.INF or d < best.distance_to(s)) and dry.call(q.x, q.y) and (home <= 0 or region(Game.to_world(q.x, q.y, 0.0)) == home) \
						and not avoid.any(func(p): return q.distance_to(p) < float(g.clear_portal)) and not shrine_pts.any(func(p): return q.distance_to(p) < float(g.get("clear_shrine", 0))) \
						and not _in_town(q, towns, float(g.clear_portal)) and not rest.any(func(p): return q.distance_to(p) < spacing):
					best = q
			if best != Vector2.INF:
				picks[ni] = best
	var place := func(qi: int) -> Array:  # one pick's group, placed (the boss group of a shrine stage: later, by its Event)
		var q := picks[qi]
		var look: String = looks[rng.randi_range(0, looks.size() - 1)] if looks else ""
		var group: Array = []
		var wave: Dictionary = wv[qi] if qi < wv.size() and qi != boss_at else {}  # WV-1
		var bsize: Array = dm.get("boss_group_size", {}).get(str(map_id), gsize)  # DEMO: the boss group's own size (a larger escort), else the map's
		for k in (int(wave.count) if wave else rng.randi_range(int(bsize[0]), int(bsize[1])) if qi == boss_at else rng.randi_range(int(gsize[0]), int(gsize[1]))):
			# a group's first member may be one of the map's bosses (each at most once); the rest are its other foes
			var pool: Array = (bosses + others) if k == 0 and bosses else others if others else bosses
			if pool.is_empty():
				break
			var e: Array = list.filter(func(x): return int(x[0]) == int(wave.foe))[0] if wave else pool[rng.randi_range(0, pool.size() - 1)]
			var c: Dictionary = cr.monsters[str(int(e[0]))]
			if qi == boss_at and k == 0:  # DEMO: the boss row replaces this group's first foe
				e = [int(boss_row.creature), int(boss_row.level)]
				c = cr.monsters[str(int(e[0]))].duplicate()
				c.boss = 1
			var a = member(main, e, c, look, (float(boss_row.get("health_mult", hmult)) if qi == boss_at and k == 0 else hmult) * float(Content.knob("foe_health_mult")), g, dm, map_id, ground,
				mini(int(e[1]), cap) if cap > 0 and qi != boss_at else int(e[1]), q + (Vector2(150, 0).rotated(k * 2.4) if k else Vector2.ZERO), group)  # the boss: its own share of health
			if a.has_meta("boss"):
				bosses.erase(e)
			group.append(a)
		if group.is_empty():
			return group
		if prng.randf() < float(prow.share) and not (qi == boss_at and "boss" in prow.exempt):  # FO-3, CR: walk to a second point and back
			var lo := float(prow.min)
			var hi := float(prow.max)
			var far: Array = _along(road_pts, q, lo, hi) if qi < road_n and prow.road_packs == "along" else cands.filter(func(c): return c.distance_to(q) > lo and c.distance_to(q) < hi)
			far = far.filter(func(c): return dry.call(c.x, c.y) and free.call(c) and (home <= 0 or region(Game.to_world(c.x, c.y, 0.0)) == home))  # FO-10; GR-1; CR: the spawn's own free rule (portal clear too)
			if far:
				var b: Vector2 = far[prng.randi_range(0, far.size() - 1)]
				var on := Game.to_ref(Game.nav.snap(ground.call(b.x, b.y)))
				var pt := Patrol.new()
				pt.group = group
				pt.wait = float(prow.wait_s)
				pt.points = [group[0]._home, ground.call(on.x, on.y)]
				group[0].add_child(pt)
				print("opengw foes: patrol (%d foes) between (%.0f, %.0f) and (%.0f, %.0f), %.0f units (planned %.0f)" % [group.size(),
					q.x, q.y, on.x, on.y, Game.to_ref(pt.points[0]).distance_to(on), q.distance_to(b)])
		return group
	var shrine: bool = boss_at >= 0 and shrine_on(map_id)
	for qi in picks.size():
		if not (shrine and qi == boss_at):
			out.append_array(place.call(qi))
	var old_ev = main.get_meta("boss_event") if main.has_meta("boss_event") else null
	if old_ev != null and is_instance_valid(old_ev):
		old_ev.queue_free()
	main.remove_meta("boss_event")
	if shrine:
		var ev := Event.new()
		var er: Dictionary = dm.get("event", {})
		var bq: Vector2 = picks[boss_at]
		var erng := RandomNumberGenerator.new()
		erng.seed = hash([Game.rng.seed, map_id, "event"])
		ev.main = main
		ev.at = bq
		var sq: Vector2 = bq + (s - bq).normalized() * float(er.shrine_off)
		ev.shrine_w = Game.nav.snap(ground.call(sq.x, sq.y))
		ev.shrine = Game.to_ref(ev.shrine_w)
		var srng := RandomNumberGenerator.new()  # G5/G6: the other shrines, by group spots this draw already made (its own stream: the waves' draws stay as they were)
		srng.seed = hash([Game.rng.seed, map_id, "shrines"])
		var rest: Array = range(picks.size()).filter(func(i): return i != boss_at)
		for _i in mini(int(er.get("extra", 0)), rest.size()):
			var op: Vector2 = picks[rest.pop_at(srng.randi() % rest.size())]
			var oq: Vector2 = op + (s - op).normalized() * float(er.shrine_off)
			ev.spots.append(Game.nav.snap(ground.call(oq.x, oq.y)))
		ev.place = place.bind(boss_at)
		ev.waves = int(er.waves)
		ev.gap = float(er.gap_s)
		ev.wave = func(k: int) -> Array:  # the stage's own wave rows: a hunt table's encounter for wave k + 1, or one row of its waves table
			var af = load("res://modules/alforged/alforged.gd")
			var who: Array = []
			if hunt_name != "":
				var h = main.get_meta("hunt") if main.has_meta("hunt") else null
				who = af.hunt_pick(af.table(hunt_name), k + 1, int(h.party) if h != null and is_instance_valid(h) and int(h.party) > 0 else 2, false, erng)
			elif dm.get("waves", {}).get("budget", {}).has(str(map_id)):
				var rows: Array = af.table("waves_%d" % map_id).rows
				var r: Dictionary = rows[erng.randi() % rows.size()]
				for _i in int(r.count):
					who.append(int(r.foe))
			var group: Array = []
			for i in who.size():
				var e: Array = list.filter(func(x): return int(x[0]) == int(who[i]))[0]
				var a = member(main, e, cr.monsters[str(int(e[0]))], looks[erng.randi() % looks.size()] if looks else "", hmult * float(Content.knob("foe_health_mult")), g, dm, map_id, ground,
					mini(int(e[1]), cap) if cap > 0 else int(e[1]), bq + (Vector2(150, 0).rotated(i * 2.4) if i else Vector2.ZERO), group)
				a.set_meta("event", k)
				a.leash = 0.0  # an event wave does not go home: it comes for the party
				var near := party_near(main.get_tree(), a.global_position)
				if near != null:
					a.aggro(near)
				group.append(a)
			return group
		main.add_child(ev)
		main.set_meta("boss_event", ev)
		print("opengw foes: (foes module) map %d: a shrine at (%.0f, %.0f), the boss group waits for its event" % [map_id, ev.shrine.x, ev.shrine.y])
	if hunt_name != "":
		var old = main.get_meta("hunt") if main.has_meta("hunt") else null
		if old != null and is_instance_valid(old):
			old.queue_free()
		var h := Hunt.new()
		h.main = main
		h.table = load("res://modules/alforged/alforged.gd").table(hunt_name)
		h.spots = cands
		h.ground = ground
		h.free = func(q: Vector2) -> bool:  # the spawn's own free rule without the arrival's clearance (a wave is born away from the party, wherever it stands)
			return dry.call(q.x, q.y) and not avoid.any(func(p): return q.distance_to(p) < float(g.clear_portal)) \
				and not shrine_pts.any(func(p): return q.distance_to(p) < float(g.get("clear_shrine", 0))) and not _in_town(q, towns, float(g.clear_portal)) \
				and (home <= 0 or region(Game.to_world(q.x, q.y, 0.0)) == home)
		h.ctx = {looks = looks, g = g, dm = dm, map_id = map_id, hmult = hmult, cr = cr, list = list}
		h.rng.seed = Game.rng.seed + map_id
		main.add_child(h)
		main.set_meta("hunt", h)
		print("opengw foes: (foes module) map %d: hunt %s, only the boss group placed" % [map_id, hunt_name])
	print("opengw foes: (foes module) %d with skills, %d bosses, %d ranged" % [out.filter(func(a): return a.has_node("FoeAI")).size(),
		out.filter(func(a): return a.has_meta("boss")).size(), out.filter(func(a): return a.has_meta("ranged")).size()])
	print("opengw foes: (foes module) %d generated foes in %d groups (L%s), %d bodies to pick from" % [out.size(), picks.size(),
		"-".join([str(out.map(func(a): return a.level).min()), str(out.map(func(a): return a.level).max())]) if out else "-", looks.size()])
	print("opengw foes: (foes module) group spots: %s" % Game.spots_text(range(picks.size()).map(func(i): return [picks[i], "boss" if i == boss_at else "group"])))
	return out


static func member(main: Node, e: Array, c: Dictionary, look: String, hmult: float, g: Dictionary, dm: Dictionary, map_id: int, ground: Callable, level: int, at: Vector2, group: Array) -> Node:
	## One foe of creature e = [id, level] (c: its creatures.json record) standing at `at` (reference coordinates): body, name, flags, profession, skills, armor, measured damage. A group member (spawn) or a wave member (Hunt).
	var op: Dictionary = dm.get("opening", {}).get(str(map_id), {})  # g4 (author 11-30: "lakeside starts you with lvl 0 enemies ... for the first 5 min"): a foe born in the run's opening window (loop 0 only), not a boss, stands at the row's level
	if not op.is_empty() and int(main.get_meta("loop", 0)) == 0 and int(Content.knob("foe_opening")) == 1 and not int(c.boss) and Actor.game_s() - float(main.get_meta("run_at", 0.0)) < float(op.window_s):
		level = mini(level, int(op.level))
	level += int(main.get_meta("loop", 0)) * int(Content.knob("loop_level_step"))  # decision 14: Again at the act's boss loops the zone with every foe this much higher per loop done (the bridge sets the loop)
	var a = foe(level, look, hmult)
	a.set_meta("creature", int(e[0]))  # its creatures.json id (tests)
	var fid: String = String(g.get("creature_foe", {}).get(str(int(e[0])), ""))
	if fid != "":  # DM-1: a species opengw-core has a record for: its name, body and behaviour
		var rec = Content.data("foes").filter(func(x): return x.id == fid)
		if rec:
			a.display_name = String(rec[0].name)
			var b := String(rec[0].get("behavior", ""))
			a.passive = (b.begins_with("Passive") or b.begins_with("Does not attack")) and not str(map_id) in dm.get("aggressive", [])  # CV: a stage in demo_foes.aggressive has no passive species (harder mode)
			if Content.data("models").has(fid):
				a.set_meta("model", fid)
			a.set_meta("foe_row", fid)
	if int(c.get("nr", 0)):
		a.set_meta("natural_resistance", true)  # NR-2: its page lists Natural Resistance (effects.gd resistance)
	if int(c.boss):
		a.set_meta("boss", true)  # FO-6: label Boss L<n>, kill XP x2, a bigger body
		if fid == "":
			a.display_name = "Boss L%d" % level  # the level it stands at, an Again's step in it (a named species keeps its name: DM-1)
	a.group = group  # the group array the caller fills: a member reads it when it acts
	main.add_child(a)
	for q in main.get_tree().get_nodes_in_group("quests"):
		q.spawned(a)  # a foe born after the quests loaded (the boss event's group, a wave): its kill counts (rev tb5); at load, setup watches it
	var on := Game.to_ref(Game.nav.snap(ground.call(at.x, at.y)))
	a.global_position = ground.call(on.x, on.y)
	a.reset_physics_interpolation()
	a._home = a.global_position
	if g.get("reset_heal", false):
		a.set_meta("reset_heal", true)  # FO-9: back home after a leash, at full health
	if g.get("chain_aggro", false):
		a.set_meta("chain_aggro", true)  # FO-12: same-body groups in earshot join in (actor.gd _chain_aggro)
	var raw_skills: Array = c.skills.duplicate()
	if int(c.boss):  # g8: optional elite/stage skills on demo_foes.boss.<map>
		for sid in dm.get("boss", {}).get(str(map_id), {}).get("skills", []):
			if not raw_skills.has(sid):
				raw_skills.append(sid)
	var bar: Array = raw_skills.map(func(x): return int(x)).filter(func(x): return Content._ref("skills").has(str(x))).slice(0, 8)
	var prof := int(c.prof[0])
	if bar:
		a.add_child(preload("res://modules/foes/foe_ai.gd").new(a, bar))
	if int(prof) > 0:  # none on its page: the creature defaults (melee, 2.0 s)
		set_professions(a, c.prof)  # RE-1: its energy (skill_user.gd) and armor bonus; T6: both gate its skills
		a.armor = load("res://actor.gd").creature_armor(int(a.level), int(prof))
		a.armors = {}  # CV-1: one rating, no typed record (actor.gd armor_vs then adds a warrior/ranger extra)
		if int(prof) in g.get("ranged_professions", []).map(func(x): return int(x)):  # FO-7: bows and casters fight from range
			a.melee = float(Content.knob("shortbow_range"))
			a.set_meta("ranged", true)
		a.use_weapon(a.weapon_of(int(prof)), a.has_meta("ranged"))  # FW-1: its profession's weapon interval
	var linked: String = a.apply_live(String(a.get_meta("foe_row", "")), int(a.get_meta("creature", 0)))  # a linked species (B1-4: by foe row or creature): its measured interval and damage
	print("opengw foes: (foes module) born: creature %d L%d, npc row %s, health %d, interval %.2f s" % [int(a.get_meta("creature", 0)), int(a.level), linked if linked != "" else "unlinked", a.max_health, a.attack_interval])  # M2: a take checks the measured values from this line
	var drops = Content.data("drops")
	if drops and main.has_method("_drop"):  # B9: the one birth of every foe the module bears (waves, hunt, placed groups): its drop on death, by the one shared path (main._drop)
		a.died.connect(main._drop.bind(a, drops))
	a.set_meta("damage_knob", "foe_damage_mult")  # B1-4: the owner's turn on every foe's damage; spec: on a living foe too; spec 3: its skills' damage too (applied where it lands, body.gd take_damage)
	a.knob_times("max_health", "foe_health_mult", true)  # the callers' hmult has it (and apply_live's measured health)
	var t := armor_table(c.get("ar", []), int(a.level))
	if t:  # CT-5: its own page's ratings by type (typed wins: no CV-1 extra on top)
		a.armors = t
		a.armor = int(t.piercing)
	return a


static func _in_town(q: Vector2, towns: Array, margin: float) -> bool:
	## Inside an outpost polygon on this map file, or within margin of its edge.
	for poly in towns:
		if Geometry2D.is_point_in_polygon(q, poly):
			return true
		for i in poly.size():
			if Geometry2D.get_closest_point_to_segment(q, poly[i], poly[(i + 1) % poly.size()]).distance_to(q) < margin:
				return true
	return false


static func shrine_points(paths: PackedFloat32Array, dry: Callable, start: Vector3, map_id: int, towns := []) -> Array[Vector2]:
	## FO-5: where resurrection shrines go on a map with none placed: one beside the arrival point, then dry pathing
	## spots at least shrine_spacing apart (seeded per map), up to shrine_max.
	var g: Dictionary = Content.value("generated_foes", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id + 2
	var s := Game.to_ref(start)
	var out: Array[Vector2] = [s + Vector2(300, 0)]
	var cands: Array[Vector2] = []
	for i in range(0, paths.size(), 6):
		cands.append(Vector2((paths[i + 2] + paths[i + 3] + paths[i + 4] + paths[i + 5]) / 4, (paths[i] + paths[i + 1]) / 2))
	for i in range(cands.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := cands[i]
		cands[i] = cands[j]
		cands[j] = t
	var home := region(start)  # GR-1: a shrine you can reach
	for q in cands:
		if out.size() >= int(g.get("shrine_max", 0)):
			break
		if home > 0 and region(Game.to_world(q.x, q.y, 0.0)) != home:
			continue
		if dry.call(q.x, q.y) and not _in_town(q, towns, 0.0) and not out.any(func(o): return q.distance_to(o) < float(g.get("shrine_spacing", 8000))):
			out.append(q)
	return out


static func set_professions(a: Node, prof: Array) -> void:
	## A generated foe's primary and secondary (creature record prof, 0 = none) as the T6 gate (skills.gd) reads them.
	a.set_meta("creature_profession", int(prof[0]))
	if prof.size() > 1 and int(prof[1]) > 0:
		a.set_meta("creature_profession2", int(prof[1]))
