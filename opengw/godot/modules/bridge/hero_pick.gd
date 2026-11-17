extends RefCounted
## Bridge hero pick (g4, author 11-30: the default heroes playable, up to cfg.hero_pick.most chosen in the outpost before the run; cs/city, author 11-30: "make
## unlocked heroes show as npcs in the city, you add them either like how players are invited to party in real game or by dialogue"): in the row's outposts
## each hero the player may take (_rows: default_unlocked, or its unlock_act won; not tbd; not the row played) stands as its own bridge-only npc, in its own
## body (its roster row's, look.body: the 0x56 and 0x57 before its 0x20, wire rule F21) under its own name. The client's interact on one (0x39) opens that
## hero's box: Join my party, or Leave my party when it is in, and Close; a hero that cannot join (the party is full) says so in its box. The player's heroes
## are its carry "heroes" (row ids; the first is the hero seat, ally.gd), none until it takes one (cs/alone, author 11-30: "the idea is you load in alone and
## select your hero by talking to them"): a Join or a Leave is the party's at once (_add, _out: her body and party row come or go there and then), and each
## load makes the carried heroes again (bridge _go the seat, join the rest). A hero in the party stands there still (its box is where it leaves; the npcs
## are the world's, a party is one player's).
## GW: the party window's Add Hero (GWCA HeroAdd, client 0x1E); ours: the relay forwards no 0x1E and no protocol notesholds an outpost add, so a box.
## Ids: a hero's npc is cfg.npc_base + its place in the roster (clear of the foes' from first_npc, the ally's, the player's, the henchmen's seats and the
## other npcs'); its buttons are cfg.base + that place (Join) and + LEAVE (Leave), so a button names its hero whatever is unlocked.

const Game := preload("res://game.gd")
const PartyAI := preload("res://party_ai.gd")
const NpcPlace := preload("res://modules/bridge/npc_place.gd")
const PICKED := "bridge_pick_"  # a picked hero's record (the hero seat's is the ally's own): this, then its row id
const LEAVE := 0x80  # a Leave button: base + LEAVE + the hero's roster place (the roster holds fewer rows)

var n  # the bridge node
var key := "hero_pick"  # the bridge constants row
var stand := {}  # a standing hero's agent -> {row: its roster row id, npc: its npc id, at: where it stands (game ground)}
var wants := {}  # Link -> the agent its 0x39 named: the box opens when the player stands by it (poll)
var client_ids := {}  # roster row id -> client hero_id (0x74 / 0x1E / 0x1F)
var by_client := {}  # client hero_id -> roster row id


func _init(node) -> void:
	n = node


func heroes(lk) -> Array:
	## lk's heroes: the ones it took by their boxes, none before the first. --hero is a launch switch of the tests and the automated runs that need a hero
	## from the first load (demo.sh never passes it): the launch's row (ally.gd default_row) as if taken.
	return lk.e.state.carry.get("heroes", [n.ally.default_row()] if OS.get_cmdline_user_args().has("--hero") else [])


func seat(lk) -> String:
	## The row of lk's hero seat (ally.gd): the first of its heroes; "": none, the seat is not started
	var have := heroes(lk)
	return String(have[0]) if not have.is_empty() and String(have[0]) != n.look.pick else ""


func _rows(lk = null) -> Array:
	var won: Array = lk.e.state.acts_won if lk != null else []
	return n.look.roster.heroes.filter(func(r): return (r.get("default_unlocked") or (r.has("unlock_act") and String(r.unlock_act) in won)) and not r.has("tbd") and r.id != n.look.pick)


func _room(lk, have: Array) -> bool:
	## Another hero fits: the most, and the zone's party size (the player, the heroes, the hired henchmen; and, as the bridge's hire counts them, every other
	## player with its members)
	var hired: int = lk.e.state.party.filter(func(r): return String(r.get("record", "")).begins_with(n.Ally.HIRED)).size()
	var others: int = n.links.values().filter(func(o): return o != lk).reduce(func(t, o): return t + 1 + o.e.state.party.size(), 0)
	var cap: int = int(n.Content.knob("hero_cap"))
	var most: int = cap if cap > 0 else int(n.cfg[key].most)
	return have.size() < most and 1 + have.size() + hired + others < PartyAI.party_size(n.get_parent()._maps.get(Game.zone, {}))


func shown(rid: String) -> String:
	## A hero's shown name: the names file's (look.name_of), else its row id
	var nm: String = n.look.name_of(rid)
	return nm if nm != "" else rid


func _place(rid: String) -> int:
	## The hero's place in the roster (its npc id and its buttons count from it); -1: no such row
	var all: Array = n.look.roster.heroes
	for i in all.size():
		if all[i].id == rid:
			return i
	return -1


func _agent(rid: String) -> int:
	for a in stand:
		if stand[a].row == rid:
			return a
	return -1


func spawn(lk, now: float) -> void:
	## Each of lk's heroes not standing yet, to the world, in one of the row's zones: its body, its 0x20, its name. Called at each player's arrival: a hero
	## stands once. The spots are an arc about the arrival, cfg.at its middle and cfg.arc_step degrees a place; a hero's place is its own among every row that
	## can ever stand, so it keeps its spot whoever is played and whatever is unlocked. Each on walkable ground (npc_place) cfg.gap clear of the others and of
	## the outpost's other npcs, facing the arrival.
	var t: Dictionary = n.cfg[key]
	if not String(n.get_parent()._zone_id) in t.zones:
		return
	var all: Array = n.look.roster.heroes
	var pool: Array = all.filter(func(r): return (r.get("default_unlocked") or r.has("unlock_act")) and not r.has("tbd"))
	var start: Vector3 = n.get_parent()._start
	var mid := Vector2(float(t.at[0]), float(t.at[1]))
	for r in _rows(lk):
		if _agent(r.id) >= 0:
			continue
		var npc: int = int(t.npc_base) + all.find(r)
		var nm := shown(r.id)
		var words: Array = [0x108, 0x107] + Array(nm.left(4).to_utf32_buffer().to_int32_array()) + [1]  # the 0x56's name holds 7 words (wire F14): a literal of 4 letters; the whole name goes by the 0x9B
		var body: Array = n.look.body(r, npc, 0, words)
		if body.is_empty():  # no body, or one owing its 0x57 files (F20: a white box): the row's plain body under the hero's own name, so it can be talked to
			var plain: Array = all.filter(func(x): return x.id == t.body)
			body = n.look.body(plain[0].merged({profession = r.get("profession", plain[0].profession)}, true), npc, 0, words) if plain else []
			print("opengw bridge: hero pick: %s has no body to send: it stands in %s's" % [r.id, t.body])
		if body.is_empty():
			continue
		var taken: Array = stand.values().map(func(s): return s.at)
		for o in [n.merchant, n.skill_trainer, n.trainer]:
			if o.id >= 0:
				taken.append(o.at)
		var at: Vector2 = NpcPlace.spot(start, mid.rotated(deg_to_rad(float(t.arc_step)) * (pool.find(r) - (pool.size() - 1) / 2.0)), float(t.reach), taken, float(t.gap))
		var id: int = n.agent_id()
		for b in body.slice(1):
			n.wire.send(n.WORLD, b[0], b[1], now)
		var to: Vector2 = Game.to_ref(start) - at
		n.wire.send(n.WORLD, 0x20, n._npc_v(id, npc, at, lk.e.agent.plane, to.angle() if to.length() > 1.0 else PI, 0.0, 1.0, int(t.team)), now)
		if int(t.name_wire) == 1:
			n.wire.send(n.WORLD, 0x9B, [id] + n._literal(nm, 32), now)  # GUESS (GUESSES.md): the agent's name as the ally's (ally.gd), on an npc agent
		stand[id] = {row = r.id, npc = npc, at = at}
		print("opengw bridge: hero pick: %s stands at %.0f %.0f (agent %d, npc %d)" % [r.id, at.x, at.y, id, npc])


func talk(lk, agent: int, now: float) -> void:
	## The client's 0x39 on a standing hero: its box when the player stands by it, else when the client's walk gets there (poll).
	if not stand.has(agent):
		return
	wants[lk] = agent
	var pl = lk.e.agent
	var at: Vector2 = stand[agent].at
	var me: Vector2 = Game.to_ref(pl.global_position)
	if lk.drive == null and me.distance_to(at) > float(n.cfg[key].range):  # take int3a: this client sends the 0x39 alone and walks nowhere (no 0x3E follows), so the walk up is ours
		var to: Vector2 = at + (me - at).normalized() * float(n.cfg[key].range) * 0.5
		var w: Vector3 = Game.to_world(to.x, to.y, 0.0)
		w.y = pl.global_position.y
		pl.walk_to(pl.nearest_walkable(w))
	poll(now)


func poll(now: float) -> void:
	for lk in wants.keys():
		var s: Dictionary = stand.get(wants[lk], {})
		if s.is_empty() or Game.to_ref(lk.e.agent.global_position).distance_to(s.at) <= float(n.cfg[key].range):
			wants.erase(lk)
			if not s.is_empty():
				box(lk, s.row, now)


func box(lk, rid: String, now: float) -> void:
	## That hero's box, spoken by its own npc: Join, or Leave when it is one of lk's (the last one too: the player is alone again), or why not; and Close.
	var t: Dictionary = n.cfg[key]
	var have := heroes(lk)
	var i := _place(rid)
	var text: String = t.text_full
	var btns: Array = []
	if rid in have:
		text = t.text_in
		btns.append({id = int(t.base) + LEAVE + i, text = String(t.leave)})
	elif not _rows(lk).any(func(r): return r.id == rid):
		text = t.text_locked  # co-op: it stands for a player who won its act, and this one has not
	elif _room(lk, have):
		text = t.text_join
		btns.append({id = int(t.base) + i, text = String(t.join)})
	var spk := _agent(rid)
	n.dialog(lk, spk if spk >= 0 else n.speaker(lk), text % shown(rid), btns + [n.cfg.hub.close], now)


func unlock_all(lk, now: float) -> void:
	## Send 0x74 (HeroInfo) on outpost load for every unlocked hero so the Party Window (Heroes tab) and Party Widget dropdown both list them natively.
	var t: Dictionary = n.cfg[key]
	if not String(n.get_parent()._zone_id) in t.zones:
		return
	var Ally := preload("res://modules/bridge/ally.gd")
	var used: Array = client_ids.values()
	var lvl: int = int(lk.e.agent.level)
	for r in _rows(lk):
		var rid := String(r.id)
		var hid: int = int(client_ids.get(rid, 0))
		if hid <= 0:
			if r.get("merc", false):
				var slots: Array = range(Ally.MERC_FIRST, Ally.MERC_FIRST + 8).filter(func(i): return not i in used)
				hid = int(slots[0]) if not slots.is_empty() else 0
			else:
				var want: Array = ([int(r.client_hero)] if r.has("client_hero") else []) + n.look.roster.client_heroes.filter(func(c): return int(c.profession) == int(r.profession)).map(func(c): return int(c.id))
				var free: Array = want.filter(func(i): return not i in used)
				if not free.is_empty():
					hid = int(free[0])
				else:
					var slots: Array = range(Ally.MERC_FIRST, Ally.MERC_FIRST + 8).filter(func(i): return not i in used)
					hid = int(slots[0]) if not slots.is_empty() else 0
			if hid <= 0:
				continue
			client_ids[rid] = hid
			by_client[hid] = rid
			used.append(hid)
		if n.wire.heroes.has(hid):
			continue
		var pr := int(r.profession)
		var app: Dictionary = (n.look.roster.appearances.filter(func(a): return a.id == r.get("appearance")) + n.look.roster.appearances)[0]
		var nm := shown(rid)
		var merc: bool = hid >= Ally.MERC_FIRST
		var label: Array = [nm.length()] + range(32).map(func(i): return nm.unicode_at(i) if i < nm.length() else 0) if merc else [0] + Ally.NO_NAME
		var body_file: int = int(r.get("body", {}).get("file", r.get("portrait_file", 0)))
		if body_file <= 0:
			continue
		var body_sub: int = int((r.get("body", {}).get("files", []) + [0])[0])
		n.wire.send(n.WORLD, 0x74, [hid, lvl, pr, 0, body_file, body_sub, 0, 0, Ally.look_bits(app, pr) if merc else 1] + (Ally.armour_bits(app) if merc else [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) + label, now)


func client_add(lk, hid: int, now: float) -> void:
	## Client CtoS 0x1E (GAME_CMSG_HERO_ADD [u16 hero_id]): from the larger Party Window or the smaller Party Widget dropdown.
	if not String(n.get_parent()._zone_id) in n.cfg[key].zones:
		return
	var rid := String(by_client.get(hid, ""))
	if rid == "":
		print("opengw bridge: hero add (0x1E): unknown hero_id %d" % hid)
		return
	_toggle(lk, rid, true, now)


func client_kick(lk, hid: int, now: float) -> void:
	## Client CtoS 0x1F (GAME_CMSG_HERO_KICK [u16 hero_id]): kick one hero or kick all (0 / 0xFFFF / >= 40).
	if not String(n.get_parent()._zone_id) in n.cfg[key].zones:
		return
	if hid == 0 or hid == 0xFFFF or hid >= 40:
		for rid in heroes(lk).duplicate():
			_toggle(lk, String(rid), false, now)
		return
	var rid := String(by_client.get(hid, ""))
	if rid == "":
		for m in n.party:
			if m.owner == lk and m.hero_id == hid and m.is_hero():
				rid = m.row
				break
	if rid == "":
		print("opengw bridge: hero kick (0x1F): unknown hero_id %d" % hid)
		return
	_toggle(lk, rid, false, now)


func _toggle(lk, rid: String, take: bool, now: float) -> bool:
	var st = lk.e.state
	var have: Array = heroes(lk).duplicate()
	if rid == "" or (take and (rid in have or not _rows(lk).any(func(r): return r.id == rid) or not _room(lk, have))) or (not take and not rid in have):
		print("opengw bridge: hero pick for player %d: %s %s refused" % [int(lk.e.wire_player), "add" if take else "kick", rid])
		return false
	var was := seat(lk)
	if take:
		have.append(rid)
	else:
		have.erase(rid)
		_out(lk, rid, now)
	st.carry["heroes"] = have
	var next := seat(lk)
	if next != was and st.party.any(func(r): return r.get("record") == n.ally.cfg.record):
		PartyAI.dismiss(String(n.ally.cfg.record), st)  # a new hero seat, or none: the old one's record goes, so a load makes the new one's (not the old body)
	if not take and next != was and next != "":  # the seat's hero left and another is next: she takes the seat now, as a load would make her (her own member goes first)
		_out(lk, next, now)
		_add(lk, next, now)
	for r in st.party.filter(func(r): return String(r.get("record", "")).begins_with(PICKED) and not String(r.record).trim_prefix(PICKED) in have.slice(1)):
		PartyAI.dismiss(String(r.record), st)
	if take:
		_add(lk, rid, now)
	n._say(("Party: you and %s" % ", ".join(have.map(func(h): return shown(h)))) if not have.is_empty() else "Party: you alone", now, lk.to())
	print("opengw bridge: hero pick: player %d's heroes %s" % [int(lk.e.wire_player), str(have)])
	return true


func picked(lk, button: int, now: float) -> bool:
	## A Join or Leave of a hero's box: the carry changes and the party with it, there and then; the box again. False: not a hero's button.
	var t: Dictionary = n.cfg[key]
	if lk == null or stand.is_empty() or button < int(t.base) or button >= int(t.base) + 2 * LEAVE:
		return false
	var all: Array = n.look.roster.heroes
	var i: int = (button - int(t.base)) % LEAVE
	var take := button < int(t.base) + LEAVE
	var rid: String = all[i].id if i < all.size() else ""
	_toggle(lk, rid, take, now)
	if rid != "":
		box(lk, rid, now)
	return true


func _add(lk, rid: String, now: float) -> void:
	## A Join, at once: the hero seat's start when rid is lk's first (the seat free: one seat a world, its first taker's), else its own party record (_member).
	## A hero that cannot be made here (the seat another player's) waits for a load, as the carry says.
	if seat(lk) != rid:
		_member(lk, rid, now)
	elif n.ally.stage == 0 and n.ally.owner == null:
		n.ally.start(lk, now)


func _out(lk, rid: String, now: float) -> void:
	## A Leave, at once: lk's member that is this hero goes from the wire (ally.gd leave: its party row, its body, its record); the client's control first, if
	## it drove her (the drive's one end).
	for m in n.party.filter(func(m): return m.owner == lk and m.stage > 0 and m.is_hero() and m.row == rid):
		if lk.drive == m:
			n._command(lk, 2, "", now)
		m.leave(now)
		if m.seat > 0:
			n.party.erase(m)


func _member(lk, rid: String, now: float, onward := false) -> void:
	## A hero past the hero seat: its party record (made once, then kept through hops), on the wire
	var was: Array = lk.e.state.party.filter(func(r): return r.get("record") == PICKED + rid)
	var row: Dictionary = n.look.roster.heroes.filter(func(r): return r.id == rid)[0]
	n._join(lk, was[0] if was else n.Heroes.hero(row, int(lk.e.agent.level)).merged({record = PICKED + rid, name = shown(rid)}, true), now, onward)


func join(lk, now: float, onward := false) -> void:
	## At a load: lk's heroes past the hero seat
	for rid in heroes(lk).slice(1):
		_member(lk, rid, now, onward)
