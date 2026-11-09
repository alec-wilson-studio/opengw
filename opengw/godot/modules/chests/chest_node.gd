extends Node
## Module chests: the chests of a loop, placed on seeded reachable spots (spaced from each other, the foes and the start) on the first frame and whenever the
## run seed changes (a new loop). open(i) rolls a weapon from the loot row onto the ground beside it, and the chest stays (protocol notes); pick(j) bags it (stops at bag_stop of bag_slots); equip(k) swaps it
## into Players.local().state.equipped["weapon"]. A restart keeps all; a new loop clears chests and ground, the bag and weapon in hand stay. Clicks: inbound(); sends: chest_wire.gd.

const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const Players := preload("res://players.gd")
const GenFoes := preload("res://modules/foes/gen_foes.gd")
const Wire := preload("res://modules/chests/chest_wire.gd")
const Mods := preload("res://mods.gd")
const Inventory := preload("res://inventory.gd")

var cfg: Dictionary = Content.value("chests", {})
var main
var ctx: Dictionary  # zone_built's: the pathing boxes, the ground callable, the zone
var chests: Array = []  # {at: Vector3, open: bool, agent: int (0: not sent), locked: bool (a key opens it: cfg.locked)}
var barrels: Array = []  # gauntlet: {at, open, agent, rolls} as a chest's; a click breaks one (cfg.barrels); rolls: its seven, drawn at place
var floor_items: Array = []  # {item: String, at: Vector3, agent: int}
var wire
var _sent := false  # the chests and ground items of this loop went out to the client
var bag: Array = []  # {item, wid}: wid is the client's item id; a weapon has one of its own, so two swords can both be bagged
var held_wid := 0
var _wid: int = cfg.first_item
var _seed := -1
var _run  # B10: the run's state: its run_bag is this node's bag, its run_wid the id counter
var _leaving: Array = []  # B10: a run start's items still to take off the client (0x14D) once the wire is up
var salvaging: Dictionary = {}  # spec: the open salvage session {kit, item, parts} (wids; parts: the upgrade parts on offer, the client's order)
var _carried := false  # B10: the carried bag sent again to this zone's instance (rev fix round 1)
var _stock := {}  # B10 O2: the merchant's shelf: item id -> the client's item id (stock_wid)
var _opened := 0  # chests opened since this loop's place(): the bridge's tome row says which one holds a tome
var upgrading := {}  # B9: the client's 0x80, an upgrade dropped on an item: {target: its item id, piece: ARMOR_SLOTS index, -1 not her armor}
const WORN_PIECE := {2: 1, 3: 3, 4: 0, 5: 4, 6: 2}  # the relay's worn slot (OT's equipped bag: body, legs, head, boots, gloves) -> ARMOR_SLOTS


func setup(m, c: Dictionary) -> void:
	main = m
	ctx = c
	_run = Players.local().state
	bag = _run.run_bag  # B10: the run's bag, not a copy: it goes with the hop
	_wid = maxi(_wid, int(_run.run_wid))
	var rows: Dictionary = Inventory.build_wire_rows(cfg)
	wire = Wire.new(main.get_node_or_null("Bridge"), rows, int(cfg.first_agent), cfg.ground_0x20, cfg.gadget)
	wire.named = bool(cfg.names.on)  # g4: the gadget rows' names (cfg.names)


func _physics_process(_dt: float) -> void:
	if wire.bridge == null:
		wire.bridge = main.get_node_or_null("Bridge")
	if Game.rng.seed != _seed:
		_seed = Game.rng.seed
		place()
	if not _carried and wire.up():  # B10 (rev fix round 1): a hop's new instance loads its bags from the DB with no items, so each carried one goes again: its 0x161 and 0x13E (the relay fills OT's bag and slot)
		var owner = wire.bridge.links.values().filter(func(k): return k.e.state == _run)
		if not owner.is_empty():
			_carried = true
			for b in bag:
				var bi := String(b.item)
				wire.show(int(b.wid), wire_id(bi, false), int(b.get("count", 1)), display_label(bi), item_value(bi), item_mods(bi), item_flags(bi))
				wire.bag_one(int(b.wid), owner[0].e)
	if not _leaving.is_empty() and wire.up():
		for e in _leaving:
			wire.bridge.wire.items[int(e[0])] = true
			wire.used(int(e[0]), e[1])
		_leaving.clear()
	if not _sent and wire.up():  # the client is ready: the chests go out (a new loop sends its own)
		_sent = true
		for c in chests:
			c.agent = wire.spawn_gadget(c.at, cfg.gadget.merged(cfg.locked.gadget, true) if c.locked else {})  # g4: a locked chest is the shell's row with its own index and name
			if c.open:  # opened before the client was ready: it shows open
				for s in cfg.gadget.states.slice(1):
					wire.state(c.agent, int(s))
		for b in barrels:
			b.agent = wire.spawn_gadget(b.at, cfg.barrels.gadget)
			if b.open:
				for s in cfg.barrels.gadget.states.slice(1):
					wire.state(b.agent, int(s))
		for f in floor_items:
			f.agent = wire.spawn_ground(wire_id(f.item, false), f.at, f.wid, null, -1, display_label(f.item), item_value(f.item), item_mods(f.item), item_flags(f.item))


func place() -> void:
	for c in chests + barrels + floor_items:
		wire.remove(c.agent)
	_sent = false
	_opened = 0
	chests.clear()
	barrels.clear()
	floor_items.clear()
	if ctx.zone.get("type") != "explorable":
		return  # a town builds no chest (milestone); its node is the merchant's bag (B10 O2)
	var taken: Array[Vector2] = []
	var nl := int(cfg.locked.count)
	for at in _spots(int(cfg.count), float(cfg.spacing), float(cfg.clear_foe), "chests", taken):
		chests.append({"at": at, "open": false, "agent": 0, "locked": false})
	for i in range(maxi(0, chests.size() - nl), chests.size()):  # the last placed are locked: the spots are drawn at random, so these are too
		chests[i].locked = true
	var rr := RandomNumberGenerator.new()
	rr.seed = hash([_seed, ctx.zone.get("ref_map_id"), "barrel rolls"])  # one sequence for the zone's barrels (a seed per barrel gave correlated first draws)
	for at in _spots(int(cfg.barrels.count), float(cfg.barrels.spacing), float(cfg.barrels.clear_foe), "barrels", taken):
		barrels.append({"at": at, "open": false, "agent": 0, "rolls": range(7).map(func(_i): return rr.randf())})
	var tome: Dictionary = wire.bridge.cfg.tome if wire.bridge != null else {}
	print("opengw chests: seed %d: %d chests (%d locked) at %s" % [_seed, chests.size(), chests.filter(func(c): return c.locked).size(), Game.spots_text(chests.map(func(c): return [Game.to_ref(c.at), ("locked" if c.locked else "chest") + _planes_text(c.at)]))])
	print("opengw chests: seed %d: %d barrels at %s" % [_seed, barrels.size(), Game.spots_text(barrels.map(func(b): return [Game.to_ref(b.at), "barrel" + _planes_text(b.at)]))])
	print("opengw loot: chests %d, locked %d (loot %d, tome %d), barrels %d (loot %.2f), keys foe %.2f barrel %.2f, tomes chest_nth %d chest_every %d stage_end %d" % [int(cfg.count), nl, int(cfg.locked.loot), int(cfg.locked.tome), int(cfg.barrels.count), float(cfg.barrels.loot), float(cfg.keys.foe), float(cfg.keys.barrel), int(tome.get("chest_nth", 0)), int(tome.get("chest_every", 0)), int(tome.get("stage_end", 0))])


func _planes(at: Vector3) -> Array:
	## The pathing planes whose trapezoids hold the spot ([] off the mesh or without one).
	var m = Game.nav.mesh if Game.nav != null else null
	if m == null:
		return []
	m.mask = m.SHUT
	var r := Game.to_ref(at)
	return range(Array(m.planes).reduce(func(a, b): return maxi(a, b), 0) + 1).filter(func(k): return m.locate(r.x, r.y, k) >= 0)


func _planes_text(at: Vector3) -> String:
	## " p<k>" the spot's planes for the load prints (rev's floor check: "p0" on a one-floor spot; "p0,13>0" where floors overlap: the 0x20 sends the one after ">"); "" without a mesh.
	if Game.nav == null or Game.nav.mesh == null:
		return ""
	var ps := _planes(at)
	return " p" + (",".join(ps.map(str)) if not ps.is_empty() else "-") + (">%d" % wire.plane_of(at) if ps.size() > 1 else "")


func _spots(n: int, spacing: float, clear_foe: float, salt: String, taken: Array[Vector2]) -> Array:
	## n seeded reachable spots (in the start's region, clear of the start and the foes, spacing from every spot taken so far); each goes into taken.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, ctx.zone.get("ref_map_id"), salt])
	var cands: Array[Vector2] = []
	var paths: PackedFloat32Array = ctx.paths
	for i in range(0, paths.size(), 6):
		cands.append(Vector2((paths[i + 2] + paths[i + 3] + paths[i + 4] + paths[i + 5]) / 4, (paths[i] + paths[i + 1]) / 2))
	var home := GenFoes.region(main._start)
	var start := Game.to_ref(main._start)
	var foes: Array = get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and not a.is_queued_for_deletion()).map(func(a): return Game.to_ref(a._home if a._home != Vector3.ZERO else a.global_position))  # where a group stands, not where a patrol is now
	var out := []
	while out.size() < n and not cands.is_empty():
		var q: Vector2 = cands.pop_at(rng.randi_range(0, cands.size() - 1))  # drawn without replacement, seeded
		var at: Vector3 = ctx.ground.call(q.x, q.y)
		if (home > 0 and GenFoes.region(at) != home) or not Players.local().agent.walkable(at) or q.distance_to(start) < float(cfg.clear_start):
			continue
		if taken.any(func(o): return q.distance_to(o) < spacing) or foes.any(func(f): return q.distance_to(f) < clear_foe):
			continue
		var ps := _planes(at)
		if ps.size() > 1 or (ps.size() == 1 and int(ps[0]) != 0):  # floors overlap or stand on a non-ground plane (e.g. Lakeside p57, Catacombs p37): require ground plane 0
			continue
		if clearance(q, float(cfg.clear_ground)) < float(cfg.clear_ground):  # fix/loot: cramped ground (a ruin's inside, a wall's foot): the gadget stood in stonework, unseen (milestone, 146 locked chest 0)
			continue
		if _town_side(q):  # fix/loot: in (or within reach of) a town's ground on this map file: main.gd walks the player back at its edge, so she never gets there
			continue
		taken.append(q)
		out.append(at)
	return out


func _town_side(q: Vector2) -> bool:
	## q, or a point a reach from it, is on the wrong side of a town edge of this map file (main.gd _zones, its walk-back's own test): a spot the player is put back from.
	var r := float(cfg.reach)
	for o in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r), Vector2(r, r) * 0.7071, Vector2(-r, r) * 0.7071, Vector2(r, -r) * 0.7071, Vector2(-r, -r) * 0.7071]:
		if main._zones.any(func(z): return Geometry2D.is_point_in_polygon(q + o, z.poly) != (Game.zone == z.outpost)):
			return true
	return false


func clearance(q: Vector2, top := 600.0) -> float:
	## How far from q the ground is walkable on every side: the largest ring (steps of 50, 16 directions, at most top) whose points all lie on the pathing mesh.
	var pl = Players.local().agent
	var r := 50.0
	while r <= top:
		for k in 16:
			var p := q + Vector2.from_angle(TAU * k / 16.0) * r
			if not pl.walkable(Vector3(p.x, 0.0, -p.y) * Game.SCALE):
				return r - 50.0
		r += 50.0
	return top


func open(i: int, e = null) -> bool:
	## e: the opener's Players entry, whose the drop is (0x135)
	if i < 0 or i >= chests.size() or chests[i].open:
		return false
	if chests[i].locked:  # gauntlet: a key in the opener's bag opens it and is used up (the wiki's key page); none: it stays shut, and the opener is told
		var k: int = bag.map(func(b): return String(b.item)).find(String(cfg.locked.key))
		if k < 0 or e == null:  # e null: no opener to spend the key of (rev)
			var lk0 = wire.bridge.link_of(e.agent) if wire.bridge != null and e != null else null
			if lk0 != null:
				wire.bridge._say(String(cfg.locked.line), preload("res://actor.gd").game_s(), lk0.to())
			print("opengw chests: chest %d is locked and the bag has no key" % i)
			return false
		take(k, e)
		print("opengw chests: a key opens locked chest %d" % i)
	chests[i].open = true
	_opened += 1
	get_tree().call_group("quests", "_on_open", "chest")
	var br = wire.bridge
	var every := int(br.cfg.tome.get("chest_every", 0)) if br != null else 0
	var lk = br.link_of(e.agent) if br != null and e != null else null
	if lk != null and ((every > 0 and _opened % every == 0) or chests[i].locked):  # gauntlet: every chest_every-th chest, and each locked one (cfg.locked.tome), holds tomes too
		for _t in (int(cfg.locked.tome) if chests[i].locked else 1):
			br.tomes.give(lk, preload("res://actor.gd").game_s())
	if br != null and e != null and _opened == int(br.cfg.tome.get("chest_nth", 0)):  # milestone (decision 10): the stage's first chest holds a tome (a box of attributes, the pick learns a skill)
		lk = br.link_of(e.agent)
		if lk != null:
			br.tomes.give(lk, preload("res://actor.gd").game_s())
			for sid in br.cfg.tome.get("chest_also", []):  # milestone (reviewer, option a): the first chest also holds Signet of Capture, if the bar has none (the boss's elite is taken with it); a skill a player holds already is not given again
				if not lk.e.agent.bar.has(int(sid)) and not lk.e.state.learned.has(int(sid)) and br.tomes.slot(lk) >= 0:
					br.tomes.learn(lk, int(sid), preload("res://actor.gd").game_s())
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, i, "loot"])
	var dopa: bool = int(Content.knob("gauntlet_dopamine")) != 0
	var count := int(cfg.locked.loot) if chests[i].locked else 1
	var pr := int(e.state.look.get("profession", 1)) if e != null and e.state != null else 1
	var sec := int(e.state.look.get("secondary", 0)) if e != null and e.state != null else 0
	var lvl := int(e.agent.level) if e != null and is_instance_valid(e.agent) else 1
	for n in count:  # gauntlet g3 + g18 gamify: Shells roll Blue+, Locked Chests roll Gold + Purple weapons
		var min_rar := ("gold" if n == 0 else "purple") if chests[i].locked else "blue"
		var it: Dictionary = preload("res://drops.gd").make_gauntlet(pr, sec, lvl, rng, min_rar, false, true) if dopa else preload("res://drops.gd").make(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		if not it.is_empty() and wire_id(String(it.name)) != "":
			var cid := String(Content.resolve_item(String(it.name), true).id)
			_spill(cid, wire_id(String(it.name)), chests[i].at, n, chests[i].agent, e, cfg.gadget.states)
			if dopa and br != null and lk != null and Mods.rarity_of(it) in ["purple", "gold"]:
				var rar_u := Mods.rarity_of(it).to_upper()
				var lbl := display_label(cid)
				br.notify("rare_drop", {rarity = rar_u, item = lbl}, "%s DROP: %s" % [rar_u, lbl], preload("res://actor.gd").game_s(), lk)
	if dopa and e != null and e.state != null:
		var cgold: int = rng.randi_range(100, 220) if chests[i].locked else rng.randi_range(40, 90)
		e.state.gold += cgold
		if br != null and lk != null:
			var ckind := "Locked Chest" if chests[i].locked else "Shell"
			br.notify("chest_open", {kind = ckind, gold = cgold}, "%s opened! +%d Gold" % [ckind, cgold], preload("res://actor.gd").game_s(), lk)
	return true


func _spill(item: String, id: String, from: Vector3, n: int, src: int, e, states: Array) -> void:
	## One drop of an opening (a chest's, a barrel's) beside it: the n-th is set off a little further. item: the floor list's entry, id: its wire row.
	var at: Vector3 = from + Vector3(float(cfg.drop_offset) * (1 + n), 0.0, 0.0) * Game.SCALE
	_next_wid()
	floor_items.append({"item": item, "at": at, "wid": _wid, "agent": wire.drop(id, at, _wid, src, e, n == 0, states, display_label(item), item_value(item), item_mods(item), item_flags(item))})


func shown(item: String) -> String:
	return Inventory.shown(item, cfg)


func display_label(item: String) -> String:
	return Inventory.display_label(item, cfg)


func item_flags(item: String) -> int:
	return Inventory.item_flags(item, cfg)


func item_mods(item: String) -> Array:
	return Inventory.item_mods(item)


func item_value(item: String) -> int:
	return Inventory.item_value(item)


func item_rarity(item: String) -> String:
	return Inventory.item_rarity(item)


func break_barrel(i: int, e = null) -> bool:
	## gauntlet: a click breaks a barrel (it stays, open, as the chest): one seeded roll, a key (cfg.keys.barrel), else a weapon (cfg.barrels.loot,
	## drops.gd make), else nothing; g3: its own roll for gold (cfg.barrels.gold) into the breaker's gold. A barrel never holds a tome (tier 1: author 11-29).
	if i < 0 or i >= barrels.size() or barrels[i].open:
		return false
	var b: Dictionary = barrels[i]
	b.open = true
	var r: float = b.rolls[0]
	var kc := float(cfg.keys.barrel)
	var it: Dictionary = preload("res://drops.gd").make(b.rolls[1], b.rolls[2], b.rolls[3], b.rolls[4]) if r >= kc and r < kc + float(cfg.barrels.loot) else {}
	var key := String(cfg.locked.key)
	if r < kc:
		_spill(key, key, b.at, 0, b.agent, e, cfg.barrels.gadget.states)
	elif not it.is_empty() and wire_id(String(it.name)) != "":
		_spill(String(Content.resolve_item(String(it.name), true).id), wire_id(String(it.name)), b.at, 0, b.agent, e, cfg.barrels.gadget.states)
	elif wire.up():  # nothing inside: it still breaks open
		for s in cfg.barrels.gadget.states.slice(1):
			wire.state(int(b.agent), int(s))
	var g: Dictionary = cfg.barrels.gold
	var gold := mini(int(g.max), int(g.min) + int(b.rolls[6] * (int(g.max) - int(g.min) + 1))) if b.rolls[5] < float(g.chance) else 0
	var st = e.state if e != null else _run
	if st != null:
		st.gold += gold  # the bridge's gold line tells the client (0x140)
	print("opengw chests: barrel %d breaks: %s, gold %d" % [i, "a key" if r < kc else (String(it.name) if not it.is_empty() else "nothing"), gold])
	return true


func drop_key(at: Vector3, owner = null, plane := -1) -> void:
	## gauntlet: a key on the client's ground (a foe's, cfg.keys.foe), the floor list's as any drop.
	var key := String(cfg.locked.key)
	_next_wid()
	floor_items.append({"item": key, "at": at, "wid": _wid, "agent": wire.spawn_ground(key, at, _wid, owner, plane, display_label(key))})
	print("opengw chests: a foe drops a key")


func grant(lk, row: Dictionary, now: float) -> void:
	## warp (warp-spec, notes' /warp after the run start's _kit and the player's level): a spot row's kit. gold: the run's gold; keys: that many in
	## the bag; gear 1-4: a weapon of that rarity (white, blue, purple, gold) for the player (into the bag) and for each hero and henchman (wielded,
	## Heroes' own path), each of the receiver's profession at the highest requirement up to row.level (_kit_weapon), 0 the starters only;
	## tomes: that many owed (one box opens); the party to row.level, as the player.
	var e = lk.e
	if row.has("gold"):
		e.state.gold = int(row.gold)
	var keys := 0
	for _k in int(row.get("keys", 0)):
		keys += int(give(String(cfg.locked.key), 1, e))
	var gear := clampi(int(row.get("gear", 0)), 0, 4)
	var lvl := clampi(int(row.get("level", e.agent.level)), 1, Content.max_level())  # rev: a row beyond the table is its top level (max_level)
	var got := []
	var it := _kit_weapon(int(e.state.look.profession), lvl, gear, [row.get("id", ""), "player"])
	var w := wire_id(String(it.get("name", ""))) if not it.is_empty() else ""
	if w != "" and bag.size() < int(cfg.bag_stop):
		_next_wid()
		var wid_id := String(Content.resolve_item(String(it.name), true).id)
		if wire.show(_wid, w, 1, display_label(wid_id), item_value(wid_id), item_mods(wid_id), item_flags(wid_id)) and wire.bag_one(_wid, e):
			bag.append({"item": wid_id, "wid": _wid})
			got.append(String(it.name))
	var tomes := int(row.get("tomes", 0))
	var br = wire.bridge
	if tomes > 0 and br != null:
		e.state.tomes_owed += tomes - 1
		br.tomes.give(lk, now)  # the last one, with its box
	var party := 0
	if br != null and lvl >= 1:
		var H := load("res://modules/heroes/heroes.gd")
		for a in br.party:
			if a.owner != lk or not is_instance_valid(a.actor):
				continue
			H.set_hero_level(a.actor, lvl, int(Content.data("progression").levels[lvl].total_xp), e.state.party)
			party += 1
			var rec: Dictionary = a.record()
			var hw := _kit_weapon(int(rec.get("profession", 0)), lvl, gear, [row.get("id", ""), rec.get("record", "")]) if not rec.is_empty() else {}
			if hw.is_empty():
				continue
			var back = H.wield(rec, String(Content.resolve_item(String(hw.name), true).id), int(cfg.bag_stop) - bag.size())  # rev: mid-run, as give_weapon: the old weapon and a two-handed one's off-hand come back
			if back == null:
				print("opengw chests: warp: %s keeps its weapon (the bag has no room for what would come back)" % rec.get("name", "?"))
				continue
			for id in back:
				var sid := String(id)
				var bw := wire_id(sid, false)
				_next_wid()
				if bw != "" and wire.show(_wid, bw, 1, display_label(sid), item_value(sid), item_mods(sid), item_flags(sid)) and wire.bag_one(_wid, e):
					bag.append({"item": sid, "wid": _wid})
			got.append(String(hw.name))
	print("opengw chests: warp %s kit: gold %d, keys %d of %d, gear %d (%s), tomes %d, party %d at level %d" % [row.get("id", "?"), int(e.state.gold), keys, int(row.get("keys", 0)), gear, ", ".join(got) if got else "starters", tomes, party, lvl])


func _kit_weapon(pr: int, lvl: int, gear: int, salt: Array) -> Dictionary:
	## gear 1-4: a weapon of profession pr (its attribute is one of pr's) at the highest requirement up to lvl, the rarity's middle roll (drops.gd finish);
	## seeded by the run and salt. {} for gear 0 or no such weapon.
	if gear <= 0:
		return {}
	var D := preload("res://drops.gd")
	var attrs := Content.attributes(pr)
	var fit: Array = D.pool().values().reduce(func(a, l): return a + l, []).filter(func(it): return it.get("slot") == "weapon" and String(it.get("attribute", "")) in attrs and int(it.get("requirement", 0)) <= lvl)
	if fit.is_empty():
		return {}
	var top: int = fit.map(func(it): return int(it.get("requirement", 0))).max()
	fit = fit.filter(func(it): return int(it.get("requirement", 0)) == top)
	fit.sort_custom(func(a, b): return String(a.id) < String(b.id))
	var shares: Array = D.RARITY.map(func(r): return float(r[1]))
	var r_rar: float = shares.slice(0, gear - 1).reduce(func(a, b): return a + b, 0.0) + shares[gear - 1] / 2.0  # the middle of the tier's band
	var rr := RandomNumberGenerator.new()
	rr.seed = hash([_seed, "warp gear"] + salt)
	var it: Dictionary = D.finish(fit[mini(int(rr.randf() * fit.size()), fit.size() - 1)], r_rar, rr.randf())
	return Mods.identify(it)  # rev: a kit's weapon comes identified


func wire_id(item_name: String, by_name := true) -> String:
	return Inventory.wire_id(item_name, wire.rows, cfg, by_name)


func drop_from_foe(item_name: String, at: Vector3, owner = null, plane := -1) -> bool:
	## A foe's drop with a wire row (a weapon, a consumable, a rune or an upgrade by its name; a made weapon by its stand-in): on the ground as a chest's drop, the same floor list. False: not ours.
	## spec: the floor list keeps the item's own id (its upgrades, for a salvage kit); the client sees its row.
	var id := wire_id(item_name)
	if id == "":
		return false
	_next_wid()
	var item_id := String(Content.resolve_item(item_name, true).id)
	floor_items.append({"item": item_id, "at": at, "wid": _wid, "agent": wire.spawn_ground(id, at, _wid, owner, plane, display_label(item_id), item_value(item_id), item_mods(item_id), item_flags(item_id))})
	print("opengw chests: a foe's %s is on the client's ground" % id)
	return true


func pick(j: int, e) -> bool:
	## e: the picker's Players entry (the bag is one, listed: chests per player)
	if j < 0 or j >= floor_items.size():
		return false
	if wire.up() and floor_items[j].agent == 0:  # the wire dropped it: the client has nothing to pick
		return false
	if bag.size() >= int(cfg.bag_stop):
		print("opengw chests: the bag holds %d of %d slots (stop at %d): %s stays on the ground" % [bag.size(), int(cfg.bag_slots), int(cfg.bag_stop), floor_items[j].item])
		return false
	var f: Dictionary = floor_items.pop_at(j)
	bag.append(f)
	wire.to_bag(f.wid, f.agent, e)
	return true


func equip(k: int, e = null) -> bool:
	var res := Inventory.equip_from_bag(bag, _run, k, held_wid, cfg)
	if not res.ok:
		return false
	held_wid = int(res.held_wid)
	if res.slot_key == "weapon":
		var who = e.agent if e != null else (wire.bridge._links()[0].e.agent if wire != null and wire.up() and not wire.bridge._links().is_empty() else null)
		if who != null and is_instance_valid(who):
			if who.get("_next") != null:
				who._next = 0
			if who.get("_los_blocked") != null:
				who._los_blocked = false
			if wire != null and wire.up():
				wire.bridge.sync_attack_speed(who, preload("res://actor.gd").game_s())
	print("opengw chests: %s in %s, %s to its bag slot" % [res.item, res.slot_key, res.old if res.old != "" else "nothing"])  # the fork does the swap on the client's 0x30
	return true


func _consumable(item: String) -> Dictionary:
	return Inventory.consumable_row(item)


func use(k: int, e) -> bool:
	## A consumable in the bag: its effect (the item row's skill record) starts on the user e (a Players entry), and the item is used up.
	return Inventory.use_consumable(bag, k, e, wire)


func upgrade_open(target: int, worn: int, e) -> void:
	## B9: the client's 0x80 (target: an item id, worn: its slot in her equipped bag, 0xFF none): the session opens, or asks to confirm when that
	## armor piece already carries a rune or insignia (GUESS: the confirm is for any upgrade there).
	if int(Content.knob("apply_wire")) != 1:
		print("opengw chests: rune apply is off (knob apply_wire): 0x80 on item %d refused" % target)
		return
	var piece: int = WORN_PIECE.get(worn, -1)
	upgrading = {"target": target, "piece": piece}
	var R := preload("res://runes.gd")
	wire.upgrade_session(target, piece >= 0 and (String(R.slots_of()[piece]) != "" or String(preload("res://insignias.gd").slot_list()[piece]) != ""), e)


func upgrade_apply(wid: int, e) -> bool:
	## B9: the client's 0x7F (wid: the rune's or insignia's item id): it goes on the armor piece of the open session (the player's set_rune /
	## set_insignia, as apply_armor_upgrade); used up (0x14D). The session ends either way (0x16B). A weapon target is not handled yet.
	if int(Content.knob("apply_wire")) != 1:
		print("opengw chests: rune apply is off (knob apply_wire): 0x7F for item %d refused, it stays in the bag" % wid)
		return false
	var k: int = bag.map(func(b): return b.wid).find(wid)
	var it := String(bag[k].item) if k >= 0 else ""
	var key := it.substr(it.find(":") + 1)
	var piece: int = upgrading.get("piece", -1)
	var pl = e.agent if e != null and is_instance_valid(e.agent) and e.agent.has_method("set_rune") else null  # the sender's body (its Players entry)
	upgrading = {}
	var put := false
	if piece >= 0 and pl != null and it.begins_with("rune:"):
		put = pl.set_rune(piece, key)
	elif piece >= 0 and pl != null and it.begins_with("insignia:"):
		put = pl.set_insignia(piece, key)
	if put:
		bag.remove_at(k)
		wire.used(wid, e)
	print("opengw chests: %s on armor piece %d: %s" % [it, piece, "on" if put else "refused"])
	wire.upgrade_end(e)
	var br = wire.bridge if wire != null else null
	var lk = br.link_of(pl) if br != null and pl != null else null
	if lk != null:
		var now: float = preload("res://actor.gd").game_s()
		if put:
			var pid := int(lk.e.wire_agent)
			var Tpl := preload("res://template.gd")
			for an in Content.attributes(int(lk.e.state.look.get("profession", 0))):
				br.wire.send(lk.to(), 0x3B, [pid, Tpl.attr_id(an), int(lk.e.state.attrs.get(an, 0)), pl.combat_rank(an)], now)
			if int(pl.max_health) != lk.sent_hp:
				br.wire.send(br.WORLD, 0x9F, [42, pid, pl.max_health], now)
				br.wire.send(br.WORLD, 0xA2, [34, pid, clampf(float(pl.health) / maxf(1.0, float(pl.max_health)), 0.0, 1.0)], now)
				lk.sent_hp = int(pl.max_health)
			br.tell_energy(lk, now)
			var lbl := preload("res://runes.gd").label(key) if it.begins_with("rune:") else preload("res://insignias.gd").label(key)
			var slot_nm := String(pl.ARMOR_SLOTS[piece]).capitalize() if piece >= 0 and piece < pl.ARMOR_SLOTS.size() else "armor"
			br._say("Applied %s to %s." % [lbl, slot_nm], now, lk.to())
		else:
			var lbl := display_label(it) if it != "" else "upgrade"
			br._say("Could not apply %s (drag onto a matching armor piece)." % lbl, now, lk.to())
	return put


func _next_wid() -> int:
	## A new client item id, counted in the run's state.
	_wid += 1
	_run.run_wid = _wid
	return _wid


func run_start(e) -> void:
	## B10: a new run starts with an empty bag: each item of the old run's leaves the client (0x14D), now or once the wire is up.
	for b in bag:
		_leaving.append([int(b.wid), e])
	bag.clear()


func stock_wid(item: String) -> int:
	## B10 O2: the client's id of an item on the merchant's shelf, one per item for the zone; its 0x161 goes out once. 0: no wire row.
	if not wire.rows.has(item):
		return 0
	if not _stock.has(item):
		_next_wid()
		_stock[item] = _wid
	var wid: int = _stock[item]
	if wire.up() and not wire.bridge.wire.items.has(wid):
		wire.show(wid, item)
	return wid


func stock_wid_custom(item: String, price: int) -> int:
	## Armory shelf item (weapon, consumable, or key): allocates one wid per shelf entry and sends 0x161 with value = price / 2 so VnBuy displays the exact price.
	var wrow := wire_id(item, false)
	if wrow == "" or not wire.rows.has(wrow):
		return 0
	var key := "armory:" + item
	if not _stock.has(key):
		_next_wid()
		_stock[key] = _wid
	var wid: int = _stock[key]
	if wire.up() and not wire.bridge.wire.items.has(wid):
		var label := display_label(item)
		if label == "" and item == String(cfg.locked.key):
			label = "Chest Key"
		wire.show(wid, wrow, 1, label, maxi(1, int(price / 2)), item_mods(item), item_flags(item))
	return wid


func give_custom(item: String, uses: int, e) -> bool:
	## Buy a custom Armory item (weapon, consumable, or key) straight into the player's bag.
	var wrow := wire_id(item, false)
	if bag.size() >= int(cfg.bag_stop) or wrow == "" or not wire.rows.has(wrow):
		return false
	_next_wid()
	var label := display_label(item)
	if label == "" and item == String(cfg.locked.key):
		label = "Chest Key"
	if wire.up() and not (wire.show(_wid, wrow, 1, label, item_value(item), item_mods(item), item_flags(item)) and wire.bag_one(_wid, e)):
		return false
	bag.append({"item": item, "wid": _wid, "uses": uses})
	return true


func give(item: String, uses: int, e) -> bool:
	## B10 O2: a bought item into the client's bag: a new id, its 0x161, then 0x13E (the relay picks bag and slot). uses: a kit's uses left.
	if bag.size() >= int(cfg.bag_stop) or not wire.rows.has(item):
		return false
	_next_wid()
	if wire.up() and not (wire.show(_wid, item) and wire.bag_one(_wid, e)):
		return false
	bag.append({"item": item, "wid": _wid, "uses": uses})
	return true


func take(k: int, e) -> void:
	## B10 O2: a sold or used-up item leaves the client's bag (0x14D). An index not in the bag takes nothing (O2-1: pop_at(-1) took the last item).
	Inventory.take_from_bag(bag, k, e, wire)


func identify(kit_wid: int, wid: int, e) -> bool:
	## B10 O2: the client's 0x6C: one use of an identification kit in the bag reveals an unidentified item there (Mods.identify, IK-1); a kit
	## at 0 uses is gone (0x14D). The client is told nothing of the item's new name (a second 0x161 for an id is a crash rule, F22: GUESSES).
	return Inventory.identify_in_bag(bag, kit_wid, wid, e, wire)


func salvage_open(session: int, kit_wid: int, wid: int, e) -> void:
	## spec: the client's 0x77: an Expert Salvage Kit on an identified item with upgrades, both in the bag (KT-1): the session opens (0x163, an
	## id per part on offer: its component's place in Mods.components() + 1, GUESS); else it ends at once (0x164).
	var ids: Array = bag.map(func(b): return b.wid)
	var k: int = ids.find(kit_wid)
	var i: int = ids.find(wid)
	var w: Dictionary = Content.resolve_item(String(bag[i].item), false) if i >= 0 else {}
	var parts: Array = []
	if k >= 0 and not w.is_empty() and String(bag[k].item) == Mods.SALVAGE_KIT.id and not w.get("unidentified", false):
		parts = ["prefix", "suffix", "inscription"].filter(func(p): return not Mods.component_for(w, p).is_empty())
	var mats: Array = _materials_of(String(bag[i].item)) if i >= 0 else []
	if parts.is_empty() and k >= 0 and String(bag[k].item) == Mods.SALVAGE_KIT.id and not mats.is_empty():
		## spec: a plain item (no upgrade on offer) salvages into materials: 0x163 with no ids; the client opens no window and sends 0x7A itself
		## (004e8e20: no 0x800000, not purple or gold).
		salvaging = {"kit": kit_wid, "item": wid, "parts": [], "materials": mats}
		wire.salvage(0x163, [session, wid, 0, 0, 0, 0], e)
		return
	if parts.is_empty():
		salvaging = {}
		print("opengw chests: salvage of item %d with kit %d: nothing to salvage" % [wid, kit_wid])
		wire.salvage(0x164, [], e)
		return
	salvaging = {"kit": kit_wid, "item": wid, "parts": parts}
	var all: Array = Mods.components().map(func(c): return c.id)
	var up_ids: Array = parts.map(func(p): return all.find(Mods.component_for(w, p).id) + 1)
	wire.salvage(0x163, [session, wid, parts.size()] + up_ids + [0, 0, 0].slice(parts.size()), e)


func salvage_pick(which: int, e, roll := -1.0) -> bool:
	## spec: the client's 0x7B: one use of the kit takes that part's component off (Mods.salvage: the item kept without it, or destroyed: 0x14D);
	## the component goes into the bag (no wire row: the client is not shown it, GUESSES); 0x166, 0x167 [1] when kept, then 0x165.
	var s := salvaging
	salvaging = {}
	var ids: Array = bag.map(func(b): return b.wid)
	var k: int = ids.find(s.get("kit", -1))
	var i: int = ids.find(s.get("item", -1))
	if k < 0 or i < 0 or which >= s.parts.size() or bag.size() >= int(cfg.bag_stop):
		wire.salvage(0x164, [], e)
		return false
	var out := Mods.salvage(Content.resolve_item(String(bag[i].item), false), String(s.parts[which]), Game.roll() if roll < 0.0 else roll)
	if out.is_empty():
		wire.salvage(0x164, [], e)
		return false
	_next_wid()
	bag.append({"item": String(out.component.id), "wid": _wid})
	wire.salvage(0x166, [], e)
	if out.item:
		bag[i].item = String(out.item.id)
		wire.salvage(0x167, [1], e)
	print("opengw chests: salvaged %s from %d%s" % [out.component.id, s.item, "" if out.item else " (destroyed)"])
	bag[k].uses = int(bag[k].get("uses", 1)) - 1
	if not out.item:
		take(i, e)
		if k > i:
			k -= 1
	if int(bag[k].uses) <= 0:
		take(k, e)
	wire.salvage(0x165, [], e)
	return true


func salvage_end(h: int, e) -> void:
	## spec: the client's 0x78 cancel / 0x79 done: the session ends (0x164 / 0x165). spec: 0x7A (materials) in a materials session salvages
	## the item (salvage_materials), then 0x166, which makes the client send 0x79 (00846270); elsewhere 0x7A ends it (0x164).
	var s := salvaging
	salvaging = {}
	if h == 0x7A and salvage_materials(s, e):
		wire.salvage(0x166, [], e)  # the client's 0x79 then ends it (0x165)
		return
	if h == 0x7A:
		print("opengw chests: salvage for materials: nothing to salvage")
	wire.salvage(0x165 if h == 0x79 else 0x164, [], e)


func _materials_of(item: String) -> Array:
	## spec: what an item salvages into, by the 0x161 materials value its wire row sends (cfg.salvage_materials: [material, count, f]); [] none.
	return Inventory.materials_of(item, wire.rows, cfg)


func salvage_materials(s: Dictionary, e) -> bool:
	## spec: one use of the kit turns the item into its first material at its count (GUESS: the floats are not read): the item leaves (0x14D),
	## the material comes as a new stack (its 0x161 with the count, then 0x13E; no 0x139 onto a stack: the fork has no rule for it).
	if s.get("materials", []).is_empty():
		return false
	var ids: Array = bag.map(func(b): return b.wid)
	var k: int = ids.find(s.kit)
	var i: int = ids.find(s.item)
	if k < 0 or i < 0:
		return false
	var mat := "mat:" + String(s.materials[0][0])
	var n := int(s.materials[0][1])
	take(i, e)
	if k > i:
		k -= 1
	_next_wid()
	if wire.up() and not (wire.show(_wid, mat, n) and wire.bag_one(_wid, e)):
		return false
	bag.append({"item": mat, "wid": _wid, "count": n})
	bag[k].uses = int(bag[k].get("uses", 1)) - 1
	print("opengw chests: salvaged item %d into %d %s, the kit has %d use(s) left" % [s.item, n, mat, bag[k].uses])
	if int(bag[k].uses) <= 0:
		take(k, e)
	return true


func _near(at: Vector3, e) -> bool:
	var body = e.agent.get_meta("drives") if e.agent.has_meta("drives") else e.agent
	if body == null or not is_instance_valid(body):
		body = e.agent
	return Game.to_ref(body.global_position).distance_to(Game.to_ref(at)) <= float(cfg.reach)


func target_pos(v: int) -> Variant:
	## World position of a clickable chest, barrel or floor loot by agent id, or null.
	if v <= 0:
		return null
	for c in chests:
		if c.agent == v:
			return c.at
	for b in barrels:
		if b.agent == v:
			return b.at
	for f in floor_items:
		if f.agent == v:
			return f.at
	return null


func inbound(h: int, v: int, e) -> bool:
	## The client's 0x30 / 0x7E (v: an item id: equip / use), 0x3F / 0x51 (v: an agent id); returns true if handled/in reach, false if beyond reach.
	if h == 0x7E:
		if v > 0:
			use(bag.map(func(b): return b.wid).find(v), e)
		return true
	if h == 0x30:
		var ids := bag.map(func(b): return b.wid)
		var k: int = ids.find(v)
		if k < 0 and v > 0 and v < 20000 and v != held_wid:
			k = ids.find(0)  # her own weapon, which the client knows by its low id, sits in the slot with no item id of ours
		if k >= 0 and (String(bag[k].item).begins_with("rune:") or String(bag[k].item).begins_with("insignia:")):
			var br = wire.bridge if wire != null else null
			var lk = br.link_of(e.agent) if br != null and e != null else null
			if lk != null:
				br._say("Drag %s onto an armor piece to apply it." % display_label(String(bag[k].item)), preload("res://actor.gd").game_s(), lk.to())
			return true
		equip(k, e)
		return true
	for i in chests.size():
		if v > 0 and chests[i].agent == v and _near(chests[i].at, e):
			open(i, e)
			return true
	for i in barrels.size():
		if v > 0 and barrels[i].agent == v and _near(barrels[i].at, e):
			break_barrel(i, e)
			return true
	for j in floor_items.size():
		if v > 0 and floor_items[j].agent == v and _near(floor_items[j].at, e):
			pick(j, e)
			return true
	return false
