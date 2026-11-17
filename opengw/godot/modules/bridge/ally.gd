extends RefCounted
## Bridge ally: one party member (seat 0 the hero, a hired henchman after: bridge hire). The hero seat is empty (never started: stage 0, no actor, no owner, nothing on the wire) until its player
## takes a hero by her box (hero_pick.gd; cs/alone, author 11-30: "you load in alone"); from then each load starts it. At its start it joins the engine's party (PartyAI.respawn, the party row from constants.json "ally") and goes to
## the client in run-h2's order (live sent 0x73, we send 0x74); 0x56 (0x57), 0x20 (the player's token), 0x9F 42, 0x35; model_wait_s; 0x37, 0x72; row_wait_s; 0x1C3. The
## client's 0x1A 0x1B 0x15 0x16 call the engine's verbs and are echoed (0x66 0x67 0x62 0x63). Never in the foe map; never 0x21 or a second id.
## She is a roster row (heroes module; the first of her player's heroes, hero_pick.gd seat): her record from Heroes.hero (her level climbs with hero_xp), and
## her body as retail's heroes are, a player-class agent: 0x59 (her look row and --ally-name), 0x20 with class 0x30000000|player, a 0x161 per worn
## item, 0x6E; then the row's npc body worn by transmo as the player's is (look.body: its 0x56 and 0x57 before the 0x20, the 0xAE after it).
## A henchman (GWCA's PARTY_HENCHMAN_ADD; handler 00855470 ignores an unknown party or agent) is the same body from its record's roster row
## and the first appearance, a fresh agent id (the foes' counter: a removed id is never sent again, F1), seat-offset npc, player and item
## ids, and no hero messages (0x74, 0x72, 0x63, the client's commands): its party row is 0x1C0 to its player, 0x1C1 when it leaves.

const Game := preload("res://game.gd")
const Actor := preload("res://actor.gd")
const PartyAI := preload("res://party_ai.gd")
const Content := preload("res://content.gd")
const Heroes := preload("res://modules/heroes/heroes.gd")

var n  # the bridge node
var cfg: Dictionary = Content.value("ally", {}).duplicate()
var actor = null
var id := -1
const STREAM := 0x100  # spec: her item stream is STREAM + hero_id (unique per hero; the fork's own stream is 1): a GUESS, no protocol notesholds a hero's 0x144
var hero_id := 0  # the client's hero she wears (_client_hero): it names her panel and gives its class (milestone: the server cannot set the name); 0: none free, her row is a henchman's
var stage := 0  # 0 not sent, 1 spawned, 2 0x37 and 0x72 sent, 3 0x1C3 sent
var weapon_spec := []  # slot-0 [slot, tint, dye, model, file, flags, item_type] for drive weapon swap (bag 21 slot 0)
var down := false  # the client has it dead
var _born := 0.0
var _at := Vector2.ZERO
var _walk := {}  # the settle clock (bridge walk_due)
var _lock := 0  # the foe agent the client was last told it is locked on (0 none)
var _level := 0  # the level the client was last told (0: none yet, its party panel reads 0)
var owner = null  # the Link whose hero she is: the first player ready (one hero, listed); her party add goes to that player alone
var seat := 0  # 0 the hero; a henchman's place in the bridge's party
var row := ""  # the hero seat: the heroes row she was started as ("": the seat is empty)
var named := false  # her party row is a henchman's (0x1C0, the name literal) not the hero's (0x74 0x72 0x1C3)
var _row := ["", 0]  # [name, profession] of that row
var rec := {}  # a henchman's party record (Heroes.hero kind henchman), {} for the hero
const MERC_FIRST := 28  # the client's mercenary hero slots 28-35: named by the server's 0x74, appearance_bitmap in the record (GWCA HeroInfo; notes)
const NO_NAME := [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]  # 0x74's name: 32 zero chars
var sent_bar := []  # milestone: what the client last heard of her bar (0xD9), her max energy (0x9F 41) and regen (0xA2 43): the Link's fields, read by the bridge's sync_bar and tell_energy
var sent_learned = null  # null: a hero's bar teaches the account nothing (no 0xDC)
var based := false
var inst := {}  # cast.gd's, as the Link's: the press instance is 0 for a hero (the server casts for her), so it stays empty
var owed := {}
var selfq := {}
var timed := {}
var adr := {}
var casting := {}
var made := false  # her skillbar: 0xDA once after her 0x20 (sync_bar), again for a new body
var sent_max_energy := -1
var sent_points = null  # spec: what the client last heard of her attribute points [total, free] and ranks {attribute: rank}, driven only (tell_attrs); null: nothing yet
var sent_ranks := {}
var sent_regen := -1.0
const WORLD := 0  # wire.gd's: every client
const HIRED := "bridge_hench_"  # a henchman's record id, then its seat at the hire


func _init(node, at := 0, r := {}) -> void:
	n = node
	seat = at
	rec = r
	if seat > 0:
		cfg.npc = int(cfg.hench_npc) + seat
		cfg.player = int(cfg.player) + seat
		cfg.first_item = int(cfg.first_item) + 10 * seat


func _lock_id() -> int:
	var l = actor.get_node("PartyAI").locked
	var f: Array = n.agents.values().filter(func(e): return l != null and e.actor == l and not e.dead and is_instance_valid(l) and l.alive())
	return int(f[0].id) if not f.is_empty() else 0


func agent_id() -> int:
	return id


func body():
	return actor


func bar_body():
	return actor


func press(p: PackedByteArray, now: float) -> bool:
	## PC-3 / g13: a press of the client's main bar while it shows hers (its player drives her): queues behind an active cast
	## instead of cancelling it, unlocks a replaced queued slot with 0xE3, and returns false if refused so the slot never sticks.
	var skill := p.decode_u32(2)
	var ai = actor.get_node("PartyAI")
	var slot: int = ai.skills.bar.find(skill)
	if slot < 0 or ai.skills._recharge.get(skill, 0.0) > 0.0:
		return false
	var was_forced: int = int(ai.forced.get("id", 0))
	if was_forced != 0 and was_forced != skill and inst.has(was_forced):
		n.wire.send(to(), 0xE3, [id, was_forced, inst[was_forced]], now)
		inst.erase(was_forced)
	var was_casting: bool = ai.skills.casting()
	inst[skill] = p.decode_u32(6)
	ai.force(slot, n.actor_of(p.decode_u32(10)), true)
	if not was_casting and ai.forced.is_empty() and not ai.skills.casting() and ai.skills._recharge.get(skill, 0.0) <= 0.0:
		inst.erase(skill)
		return false
	return true


func client_bar() -> Array:
	return []  # the client has no bar for a hero row until it is told


func client_learned():
	return null


func to() -> int:
	return owner.to()  # the owner's panel alone (GW's co-op hero bars: GUESS, ledger "hero bar to the owner")


func pressed(_id: int) -> bool:
	return true  # no client presses her bar: every cast the engine starts is the server's


func adrenaline() -> Dictionary:
	return actor.get_node("Skills").adrenaline


func up() -> bool:
	return stage >= 2 and not down  # the client hears nothing about the hero before its 0x37 and 0x72


static func look_bits(a: Dictionary, pr: int) -> int:
	## The appearance dword, OT's Appearance bits: the 0x59's look and a mercenary record's appearance_bitmap (0x74) are this one value.
	return int(a.sex) | int(a.height) << 1 | int(a.skin_color) << 5 | int(a.hair_color) << 10 | int(a.face_style) << 15 | pr << 20 | int(a.hair_style) << 24


static func armour_bits(a: Dictionary) -> Array:
	## The 0x74 record's two 5-arrays (gwca read of the client, milestone round 1): per piece in the order chest, legs, head, boots, gloves (appearances row items of slots 2-6)
	## (file id & 0xFFFF) | (dye tint & 0xFF) << 16, as HeroEnable writes it, then the dye colours; a piece the row lacks is 0.
	var tint := [0, 0, 0, 0, 0]
	var dye := [0, 0, 0, 0, 0]
	for i in a.items:
		var k := int(i[0]) - 2
		if k >= 0 and k < 5:
			tint[k] = (int(i[4]) & 0xFFFF) | (int(i[1]) & 0xFF) << 16  # the client's own writer (HeroEnable 0081c490): the file low, the dye tint high
			dye[k] = int(i[2])
	return tint + dye


func _client_hero(row: Dictionary) -> int:
	## The row's client_hero (or its outpost-unlocked id from hero_pick), else the first client hero of its profession no other member wears, else a free merc slot; 0: none left
	var used: Array = n.party.filter(func(m): return m != self and m.hero_id > 0).map(func(m): return m.hero_id)
	var pinned: int = int(n.hero_pick.client_ids.get(String(row.id), 0))
	if pinned > 0 and not pinned in used:
		return pinned
	if row.get("merc", false):  # data on the heroes row: the first mercenary slot (28-35) no other member of the party wears
		var slots: Array = range(MERC_FIRST, MERC_FIRST + 8).filter(func(i): return not i in used)
		return int(slots[0]) if not slots.is_empty() else 0
	var want: Array = ([int(row.client_hero)] if row.has("client_hero") else []) + n.look.roster.client_heroes.filter(func(c): return int(c.profession) == int(row.profession)).map(func(c): return int(c.id))
	var free: Array = want.filter(func(i): return not i in used)
	if not free.is_empty():
		return int(free[0])
	var fallback: Array = range(MERC_FIRST, MERC_FIRST + 8).filter(func(i): return not i in used)
	return int(fallback[0]) if not fallback.is_empty() else 0


func _hero() -> Array:
	## [the heroes row she is, its appearances row]: rec.id when present, else owner's first hero (hero_pick.gd seat); the row's appearance, else the first
	var rid: String = String(rec.id) if rec.has("id") else n.hero_pick.seat(owner)
	var r: Dictionary = n.look.roster.heroes.filter(func(x): return x.id == rid)[0]
	return [r, (n.look.roster.appearances.filter(func(a): return a.id == r.get("appearance")) + n.look.roster.appearances)[0]]


func default_row() -> String:
	## The hero a launch with --hero starts with (hero_pick.gd heroes: the tests' and the automated runs' switch): cfg.row unless the player plays it, then the first other
	var rows: Array = n.look.roster.heroes.filter(func(r): return r.id != n.look.pick and not r.has("tbd"))
	return (rows.filter(func(x): return x.id == cfg.row) + rows)[0].id


func start(lk, now: float, onward := false) -> void:
	owner = lk
	inst.clear()
	owed.clear()
	selfq.clear()
	timed.clear()
	adr.clear()
	casting.clear()
	made = false  # a new body: the client has no skillbar for it, and nothing of her energy
	based = false
	sent_bar = []
	sent_points = null  # spec: a new body's attribute row knows nothing
	sent_ranks = {}
	sent_max_energy = -1
	sent_regen = -1.0
	var h := _hero()
	row = String(h[0].id) if is_hero() else ""
	var pr := int(h[0].profession)
	hero_id = _client_hero(h[0])
	named = named or hero_id == 0  # the client's heroes of her class are all in the party: a henchman's row
	var nm: String = n.look.name_of(h[0].id)
	if nm == "":  # no names file: --ally-name for the hero seat's default row, else the record's name, else the row id
		nm = (Array(OS.get_cmdline_user_args()).filter(func(s): return s.begins_with("--ally-name=") and seat == 0 and h[0].id == default_row()) + ["=" + String(rec.get("name", h[0].id))])[0].get_slice("=", 1).left(16)
	var r := rec if not rec.is_empty() else Heroes.hero(h[0], int(cfg.level)).merged({id = cfg.record, record = cfg.record, name = nm}, true)
	var was: Array = owner.e.state.party.filter(func(x): return is_hero() and x.get("record") == r.record and x.get("bar") is Array)
	if not was.is_empty():  # spec: her bar is her party record's (an outpost edit, a stage's snapshot), not the roster row's, on every way in (an outpost load, Onward, an act hop)
		r.bar = was[0].bar.map(func(i): return int(i))
		if onward:  # the same run's next stage with no carried body (an Onward into the stage's outpost): her level, xp and ranks are her record's, not the roster row's level 1
			for k in ["level", "xp", "attrs"]:
				if was[0].has(k):
					r[k] = was[0][k]
	var made: Array = n.get_tree().get_nodes_in_group("party").filter(func(a): return a.get_meta("record", "") == r.record)  # main.gd carried the body through a portal
	if made.is_empty():
		owner.e.state.party = owner.e.state.party.filter(func(m): return m.get("record") != r.record) + [r]
		made = PartyAI.respawn(n.get_parent(), owner.e.agent, [r])
	if made.is_empty():
		return
	actor = made[0]
	if not onward:  # Onward is the same run's next stage: she keeps her level and xp, as her player does (_go skips _kit)
		kit(lk)  # an act hop carries her body: its new node starts her after its _kit
	id = int(cfg.agent) if seat == 0 and (n.wire.live.has(int(cfg.agent)) or not n.wire.ever.has(int(cfg.agent))) else n.agent_id()  # the hero seat's id is known before the load's 0x90 (a load-time drive names it); a hero taken again after one left in this map gets a new one (F1: an id is never sent again)
	_born = now
	_at = n._ref(actor)
	var w = n.wire
	_row = [nm, pr]
	if not named and not w.heroes.has(hero_id):
		var merc: bool = hero_id >= MERC_FIRST  # a mercenary slot (28-35) is named and drawn by its record; a catalogue hero by its own data
		var label: Array = [nm.length()] + range(32).map(func(i): return nm.unicode_at(i) if i < nm.length() else 0) if merc else [0] + NO_NAME
		w.send(WORLD, 0x74, [hero_id, r.level, pr, 0, int(h[0].get("body", {}).get("file", h[0].get("portrait_file", 0))), int((h[0].get("body", {}).get("files", []) + [0])[0]), 0, 0, look_bits(h[1], pr) if merc else 1] + (armour_bits(h[1]) if merc else [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) + label, now)  # milestone: a mercenary record draws the portrait from its appearance and these five armour pieces; the name also goes by 0x9B
	var body: Array = n.look.body(h[0], int(cfg.npc), id)
	for b in body.slice(1):
		w.send(WORLD, b[0], b[1], now)
	var a: Dictionary = h[1]
	var look := look_bits(a, pr)
	w.send(WORLD, 0x59, [cfg.player, id, look, 0, 0, 0, nm.length()] + range(32).map(func(i): return nm.unicode_at(i) if i < nm.length() else 0), now)
	var worn := range(9).map(func(_i): return 0)  # 0x6E's fields by visual_slots: weapon, off-hand, chest, feet, legs, hands, head, two costume (F61)
	var z := range(64).map(func(_i): return 0)
	for i in h[1].items:  # [slot, dye tint, dye colours, model, file, flags, type], demo.sh's DB row; protocol notes: the 0x161s come before the body
		if int(i[0]) == 0:
			weapon_spec = i
		var wid: int = n.hero_item_id()
		if w.send(WORLD, 0x161, [wid, i[4], i[6], i[1], i[2], 0, 0, i[5], 0, i[3], 1, 0] + z + [0] + z, now):
			worn[int(cfg.visual_slots[int(i[0])])] = wid
	var yaw: float = actor.rotation.y
	if w.send(WORLD, 0x20, [id, 0x30000000 | int(cfg.player), int(n.cfg.class), int(n.cfg.agent_kind), _at.x, _at.y, actor.plane, cos(yaw), sin(yaw), 1,
			actor.run_speed / Game.SCALE, float(n.cfg.template.unk), int(n.cfg.template.flags), int(cfg.token), 0, 0, 0, 0, 0, 0.0, 0.0, INF, INF, 0, 0, INF, INF, 0], now):
		for b in body.slice(0, 1):  # GWToolbox's transmo: 0xAE on the agent once it exists
			w.send(WORLD, b[0], b[1], now)
		w.send(WORLD, 0x6E, [id] + worn, now)  # protocol notes: 0x6E in the body's own ms, straight after its 0x20
		w.send(WORLD, 0x9F, [42, id, actor.max_health], now)
		var h_spd := maxf(0.25, float(preload("res://mods.gd").weapon_of(actor).get("attack_interval_s", n.cfg.attack_speed)))
		w.send(WORLD, 0x35, [id, h_spd, float(n.cfg.weapon_modifier)], now)
		stage = 1


func is_hero() -> bool:
	## True for the hero seat (0) and any outpost-picked hero (bridge_pick_*); false for hired henchmen.
	return seat == 0 or String(rec.get("record", "")).begins_with(n.HeroPick.PICKED)


func kit(lk, gone := []) -> void:
	## A run's or act's start (bridge _kit and start): every hero is back at start_level, as her player is (author; GW heroes level with you). A henchman takes
	## its player's level: hired at it, and an act hop's _kit put the player back at start_level first (every act starts at level 1, coordinator 16:46Z).
	## gone: the skills the run start unlearned (spec): her bar draws on the run's skills menu (her player's learned), so each leaves her bar and her record,
	## as it leaves the player's kit_bar; the next poll's sync_bar tells the client.
	if lk == owner and is_instance_valid(actor):
		var l := int(n.cfg.start_level) if is_hero() else int(owner.e.agent.level)
		Heroes.set_hero_level(actor, l, int(Content.data("progression").levels[l].total_xp), owner.e.state.party)
	if lk == owner and is_instance_valid(actor) and is_hero() and not gone.is_empty():
		for b in [bar_body().bar, record().get("bar", [])]:
			for i in b.size():
				if gone.has(int(b[i])):
					b[i] = 0


func record() -> Dictionary:
	## Her party record (the save's copy: Heroes' rules read and write it), {} when she has none.
	var r: Array = owner.e.state.party.filter(func(m): return m.get("record") == actor.get_meta("record", "")) if owner != null and is_instance_valid(actor) else []
	return r[0] if r else {}


func tell_attrs(now: float, answer := false) -> void:
	## spec: the driven hero's attribute points and ranks in the client's own window, with the player's messages on her agent (her 0x37 made the row, poll): 0x39 [agent, the
	## level's points] when they change, 0x38 [agent, free], a 0x3B [agent, attribute, rank, combat rank] per changed rank (GUESSES "A driven hero's attribute messages"). answer: the
	## reply to her + or -, protocol notes's order for the player: 0x36 [agent, 0], 0x38, 0x3B. From the first drive on her points are the player's to spend (attrs_own: Heroes.auto_attrs).
	var m := record()
	if m.is_empty() or not m.has("profession"):
		return
	if not m.get("attrs_own", false):
		m.attrs_own = true
		print("opengw bridge: %s's attribute points are the player's to spend from here (driven); the engine spends none for her" % actor.display_name)
	var ranks := {}
	for a in m.get("attrs", {}):
		if int(m.attrs[a]) > 0:
			ranks[a] = int(m.attrs[a])
	var pts := [int(Content.data("progression").levels[clampi(actor.level, 1, Content.max_level())].attribute_points), maxi(0, Heroes.points_free(ranks, actor.level))]
	if sent_points == pts and sent_ranks == ranks:
		return
	var w = n.wire
	actor.set_meta("attrs", ranks.duplicate())  # skills.gd rank: her skills' numbers follow
	if answer:
		w.send(owner.to(), 0x36, [id, 0], now)
	if sent_points == null or sent_points[0] != pts[0]:
		w.send(owner.to(), 0x39, [id, pts[0]], now)
	if answer or sent_points == null or sent_points != pts:
		w.send(owner.to(), 0x38, [id, pts[1]], now)
	var Tpl := preload("res://template.gd")
	for a in ranks.keys() + sent_ranks.keys().filter(func(k): return not ranks.has(k)):
		if int(ranks.get(a, 0)) != int(sent_ranks.get(a, 0)):
			w.send(owner.to(), 0x3B, [id, Tpl.attr_id(a), int(ranks.get(a, 0)), actor.combat_rank(a)], now)  # the player's answer: the rank, then the rank in a fight
	sent_points = pts
	sent_ranks = ranks


func spend(attr: String, by: int, now: float) -> void:
	## spec: the client's + (0x0F) or - (0x0E) on the driven hero, by the engine's rules: an attribute of her professions (a secondary's primary is not hers), the points
	## and the cap by Heroes.set_hero_rank, a lower only in a town or outpost (player.gd set_rank's rule). A refusal changes nothing and sends nothing; it is said in the log.
	var m := record()
	var mine: Array = Content.attributes(int(m.get("profession", 0))) + Content.attributes(int(m.get("secondary", 0))).slice(1) if m.has("profession") else []
	var was := int(m.get("attrs", {}).get(attr, 0))
	var why := ""
	if not mine.has(attr):
		why = "not an attribute of hers"
	elif not up():
		why = "she is down"
	elif by < 0 and not owner.e.agent.outpost:
		why = "attributes can only be lowered in a town or outpost"
	elif was + by < 0 or was + by > int(Content.knob("attr_rank_max")):
		why = "rank %d is the end" % was
	else:
		why = Heroes.set_hero_rank(m, attr, was + by)
	if why != "":
		print("opengw bridge: %s's %s %s refused: %s" % [actor.display_name if is_instance_valid(actor) else "?", attr, "+" if by > 0 else "-", why])
		return
	tell_attrs(now, true)


func poll(now: float) -> void:
	if stage == 0 or not is_instance_valid(actor):
		return
	var w = n.wire
	if stage >= 2 and owner != null and owner.drive == self:
		tell_attrs(now)  # spec: while she is driven the client's window has her real points and ranks (a level-up's too)
	if stage == 1 and now >= _born + Content.knob("ally_model_wait_s"):
		w.send(WORLD, 0x37, [id, 0, 0], now)
		w.send(WORLD, 0xB7, [id, int(actor.get_meta("profession", 0)), int(actor.get_meta("secondary", 0)), 0], now)  # fix C, C2: her profession row, after her 0x37: the 0xB7 handler asserts on an agent with no attribute row, which only 0x37 makes (00818520 / 00818030; live: a pet's 0x37 then its lone 0xB7). Without the row a driven level-up's first-level-up frame asserts (gwca's read of run D)
		if not named:
			if not w.streams.has(STREAM + hero_id):  # once per load: a hero made again here (a dismiss and re-add) finds her stream open, and a second open asserts 0x7da (F30)
				w.send(WORLD, 0x144, [STREAM + hero_id, 1], now)  # spec: her item stream first (is_hero 1; the client empties its streams at each load), named by her 0x72
			w.send(WORLD, 0x72, [hero_id, id, STREAM + hero_id, cfg.modes.find(actor.get_node("PartyAI").mode)], now)  # inventory id 0 named no stream: her K-window tab asserted 'inventory' (ItCliApi 488)
			w.send(WORLD, 0x9B, [id] + n._literal(_row[0], 32), now)  # milestone round 3, step 1: her agent's name, as GW names a mercenary in an explorable (the cheap test: does the panel take it for hero 39?)
		stage = 2
	elif stage == 2 and now >= _born + Content.knob("ally_model_wait_s") + Content.knob("ally_row_wait_s"):
		if not named:
			w.send(owner.to(), 0x1C3, [0, 0, id, hero_id, actor.level], now)
		else:  # the relay fills the party id (the hirer's), as 0x1C3's
			w.send(owner.to(), 0x1C0, [0, id] + n._literal(String(rec.get("name", _row[0])), 20) + [int(rec.get("profession", _row[1])), actor.level], now)
		stage = 3
	if stage == 3 and actor.level != _level:  # her level as the player's (bridge _progress), at her party row (run he3: the panel read Me0 till 37) and each hero_xp level-up
		_level = actor.level
		w.send(WORLD, 0x9F, [37, id, _level], now)
		w.send(WORLD, 0x9F, [42, id, actor.max_health], now)
	if stage >= 2 and not named and _lock != _lock_id():
		_lock = _lock_id()  # the engine let go (its foe died) or the lock moved: the client's button follows the echo
		w.send(WORLD, 0x63, [id, _lock], now)
	var at: Vector2 = n._ref(actor)
	var held: bool = now - _born < Content.knob("bridge_move_hold_s")  # same smooth pattern as foes (bridge_node.gd): walk immediately, resend once after hold if walked early
	if up() and not (owner != null and owner.drive == self) and (n.walk_due(_walk, at, _at, now) or (_walk.get("early", false) and not held)):
		var dir: Vector2 = (at - _at).normalized()
		if w.send(WORLD, 0x29, [id, at.x, at.y, actor.plane, 0], now):
			_at = at
			_walk["early"] = held
			if dir != Vector2.ZERO:
				w.send(WORLD, 0x25, [id, dir.x, dir.y, 1], now)


func inbound(h: int, p: PackedByteArray, now: float) -> bool:
	## 0x1A [agent, x, y, plane], 0x1B [x, y, plane] (+inf x and y: clear), 0x15 [agent, behaviour], 0x16 [agent, target agent or 0], 0x1C [agent, skill, flag, target agent] (the hero panel's skill click:
	## GUESS ledger "hero skill click": the first u32 is the skill id as 0x46's is, found on her bar). True when this member is the one named (0x1B: the first).
	if stage < 2 or not is_instance_valid(actor) or (h != 0x1B and p.decode_u32(2) != id):
		return false
	var ai = actor.get_node("PartyAI")
	var w = n.wire
	if h == 0x1C:
		var slot: int = ai.skills.bar.find(int(p.decode_u32(6)))
		if slot >= 0:
			ai.force(slot, n.actor_of(p.decode_u32(14)))  # the forced skill: used as soon as it can be, on that target where it fits
	elif h == 0x15:
		var b := p.decode_u32(6)
		if b < cfg.modes.size():
			ai.set_mode(cfg.modes[b])
			w.send(WORLD, 0x62, [id, b], now)
	elif h == 0x16:
		lock_to(p.decode_u32(6), now, true)
	else:
		var o := 6 if h == 0x1A else 2
		var x := p.decode_float(o)
		var y := p.decode_float(o + 4)
		var clear := x == INF and y == INF  # -inf is no clear: the engine would drop the flag while F5 drops the echo
		if clear or (is_finite(x) and is_finite(y) and n.box.has_point(Vector2(x, y))):
			var pl = owner.e.agent
			var spot = null
			if not clear:
				spot = Game.to_world(x, y, 0.0)
				spot.y = pl.global_position.y
				spot = pl.nearest_walkable(spot)
			if h == 0x1A:
				ai.set_flag(spot)
				w.send(WORLD, 0x66, [id, x, y, 0], now)
			else:
				PartyAI.set_party_flag(spot)
				w.send(WORLD, 0x67, [x, y, 0], now)
	return true


func clear_flag(now: float) -> void:
	## The +inf clear (0x1A +inf +inf, as the hero panel's flag button clears): her own flag goes and the client's marker with it (0x66 +inf), so she follows the player again. milestone step 2: the end of a drive.
	if not is_instance_valid(actor):
		return
	actor.get_node("PartyAI").set_flag(null)  # F-4: before stage 2 too (a load-time drive that ends at once held her by _hold's flag)
	if stage >= 2:
		n.wire.send(WORLD, 0x66, [id, INF, INF, 0], now)


func lock_to(t: int, now: float, toggle: bool) -> void:
	## Lock her onto the foe with agent id t (0: let go), and tell the client's button (0x63). The hero panel's lock toggles (the same foe again lets go); a drive's Space (0x26) does not: milestone step 2.
	var foes: Array = n.agents.values().filter(func(e): return not e.dead and is_instance_valid(e.actor) and e.id == t)
	if t != 0 and foes.is_empty():
		return
	var ai = actor.get_node("PartyAI")
	if not toggle and t != 0 and ai.locked == foes[0].actor:
		return
	ai.lock_target(foes[0].actor if t != 0 else null)
	_lock = _lock_id()
	n.wire.send(WORLD, 0x63, [id, _lock], now)


func leave(now: float) -> void:
	## The run's end (bridge _next_loop) or a hero's Leave (hero_pick.gd _out): a member leaves its player's party: its row (0x75 + 0x1C4 for a hero, 0x1C1 for a henchman), its body (0x21), its record.
	if stage >= 3:
		if not named:
			n.wire.send(owner.to(), 0x75, [id], now)
		n.wire.send(owner.to(), 0x1C1 if named else 0x1C4, [0, 0, id] if not named else [0, id], now)
	if stage >= 1:
		n.wire.send(WORLD, 0x21, [id], now)
	PartyAI.dismiss(String(rec.get("record", cfg.record)), owner.e.state)
	if is_instance_valid(actor):
		actor.queue_free()
	stage = 0
	if seat == 0:  # the hero seat stays in party[0] and is empty again: a later Join starts it anew (hero_pick.gd _add)
		actor = null
		owner = null
		id = -1
		row = ""
		hero_id = 0
		named = false
		down = false
		_level = 0
		_lock = 0
		_row = ["", 0]


func restart(lk, now: float) -> void:
	## Her player is up at the start: the hero is too, beside them, with the same agent id (the client's body is moved, never removed).
	if stage == 0 or not is_instance_valid(actor) or lk != owner:
		return
	var pl = lk.e.agent
	raise(now)
	actor.global_position = pl.nearest_walkable(pl.global_position + pl.global_basis.z * 2.0)
	actor.get_node("PartyAI").lock_target(null)  # the foes come back under new agent ids: a kept lock would send the hero after one alone (flags stay, as in main's _on_death)
	if stage < 2:
		return  # nothing for the client in the model wait (its answer is unproven); poll's 0x29 catches up after 0x37
	_at = n._ref(actor)
	n.wire.send(WORLD, 0x2C, [id, _at.x, _at.y, 0], now)


func raise(now: float) -> void:
	## Up at full health where she lies (a restart; the Reaper's revive, decision 15): the engine's actor, and the client's body once it has her down.
	if not actor.alive():
		actor.revive(actor.max_health)
	if down and stage >= 2:
		down = false
		n.wire.send(WORLD, 0xF1, [id, 0], now)
		n.wire.send(WORLD, 0xA2, [34, id, 1.0], now)
		n.wire.send(WORLD, 0xA2, [33, id, 1.0], now)
		n.wire.send(WORLD, 0x9F, [21, id, 45], now)  # live resurrection visual FX
		n.tell_energy(self, now, true)  # restore energy regen arrows on revived hero
