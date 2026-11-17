extends Node
## Module bridge: the node that follows the logic and speaks wire.gd. Waits for the client's 0x90 (a frame from the relay on its connection), ready_settle_s later
## sends the player's attack interval and every hostile agent (0x56 once per foe kind, 0x20, 0x9F 42, 0x35), then each events.gd
## attack / hit / death and a poll of moves, new foes, xp and level. Agent ids count up from first_agent and are never reused.

const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const Wire := preload("res://modules/bridge/wire.gd")
const Actor := preload("res://actor.gd")
const Ally := preload("res://modules/bridge/ally.gd")
const Stages := preload("res://modules/bridge/stages.gd")
const Look := preload("res://modules/bridge/look.gd")
const Cast := preload("res://modules/bridge/cast.gd")
const Order := preload("res://modules/bridge/order.gd")
const Players := preload("res://players.gd")
const Link := preload("res://modules/bridge/link.gd")
const QuestWire := preload("res://modules/bridge/quest_wire.gd")
const ProfessionWire := preload("res://modules/bridge/profession_wire.gd")
const PartyAI := preload("res://party_ai.gd")
const Heroes := preload("res://modules/heroes/heroes.gd")
const TomeWire := preload("res://modules/bridge/tome_wire.gd")
const CaptureWire := preload("res://modules/bridge/capture_wire.gd")
const TrainerWire := preload("res://modules/bridge/trainer_wire.gd")
const HeroPick := preload("res://modules/bridge/hero_pick.gd")
const ShrineWire := preload("res://modules/bridge/shrine_wire.gd")
const MerchantWire := preload("res://modules/bridge/merchant_wire.gd")
const ArmoryWire := preload("res://modules/bridge/armory_wire.gd")
const GauntletLoop := preload("res://modules/bridge/gauntlet_loop.gd")
const FrostHazard := preload("res://modules/bridge/frost_hazard.gd")
const SkillTrainerWire := preload("res://modules/bridge/skill_trainer_wire.gd")
const TomePage := preload("res://modules/bridge/tome_page.gd")
const SkillShop := preload("res://modules/bridge/skill_shop.gd")
const BridgePets := preload("res://modules/bridge/bridge_pets.gd")
const BridgeDrive := preload("res://modules/bridge/bridge_drive.gd")
const BridgeEffects := preload("res://modules/bridge/bridge_effects.gd")
const BridgeCombat := preload("res://modules/bridge/bridge_combat.gd")
const Knobs := preload("res://modules/knobs/knobs.gd")
const WORLD := Wire.WORLD

var box := Rect2()
var wire := Wire.new()
var party := [Ally.new(self)]  # the members on the wire (ally.gd): the hero seat (empty, stage 0, until its player takes a hero: hero_pick.gd), then each picked hero and hired henchman
var drive_ctl := BridgeDrive.new(self)  # /drive transitions, follow, unpredict, weapon swap (bridge_drive.gd)
var drive_lines: Array:
	get:
		return drive_ctl.drive_lines
var ally = party[0]  # the hero seat
var orders := Order.new(self)  # the pause takes orders (order.gd)
var cast := Cast.new(self)  # the players' skill presses (cast.gd; each player's state is its Link's)
var profession := ProfessionWire.new(self)  # the secondary pick (profession_wire.gd)
var quests := QuestWire.new(self)  # held quests into each player's quest log (quest_wire.gd)
var shrine := ShrineWire.new(self)  # G9: the boss spot's shrine npc and the start of the boss event (shrine_wire.gd)
var skill_trainer := SkillTrainerWire.new(self)  # B10 L6: the outpost skill trainer (skill_trainer_wire.gd)
var tome_page := TomePage.new(self)  # spec: a tome's cards in the client's capture dialog (tome_page.gd)
var skill_shop := SkillShop.new(self)  # spec: the trainer's stock and buy (skill_shop.gd; the window calls it)
var merchant := MerchantWire.new(self)  # B10 O2: the outpost merchant npc and its window (merchant_wire.gd)
var armory := ArmoryWire.new(self)  # g18 gamify: the outpost armory npc (weapon wall + keys + consumables)
var gauntlet := GauntletLoop.new(self)  # g18 gamify: kill-streak gold rain, bounties, bonus loot, boss pinata
var frost := FrostHazard.new(self)  # snow-chasm environmental frost slow (skill 493, 0.25x speed) and scout barks
var trainer := TrainerWire.new(self)  # the secondary profession's trainer npc in stage 1 (trainer_wire.gd)
var hero_pick := HeroPick.new(self)  # g4, cs/city: the heroes standing in the outpost, each one's box joins or leaves it (hero_pick.gd)
var capture := CaptureWire.new(self)  # Signet of Capture: the offer box and the pick (capture_wire.gd)
var tomes := TomeWire.new(self)  # a quest reward tome: the attribute box and the learn tick (tome_wire.gd)
var look := Look.new(self)  # the player's heroes row, by --look=<id> or the first 0x90's profession: its bar on the engine, its body as notes to the relay (look.gd)
var cfg: Dictionary = Content.value("bridge", {})
var combat := BridgeCombat.new(self)  # swings, shots, spell impacts, deferred damage, attack speed (bridge_combat.gd)
var swung: Dictionary:
	get:
		return combat.swung
var shots: Dictionary:
	get:
		return combat.shots
var primed: Dictionary:
	get:
		return combat.primed
var _shot_key: int:
	get:
		return combat._shot_key
	set(v):
		combat._shot_key = v
var spell_impacts: Array:
	get:
		return combat.spell_impacts
	set(v):
		combat.spell_impacts = v
var dmg_pending: Dictionary:
	get:
		return combat.dmg_pending
var fx := BridgeEffects.new(self)  # actor effect/aura/condition/stat tracking (bridge_effects.gd)
var fx_ids: Dictionary:
	get:
		return fx.fx_ids
var fx_pending: Dictionary:
	get:
		return fx.fx_pending
var pet_wire := BridgePets.new(self)  # animal companion wire lifecycle (bridge_pets.gd)
var pets: Dictionary:
	get:
		return pet_wire.pets
var world_at := -1.0  # game seconds the world went up (the first player's _go): the foes' spawns wait bridge_foes_after_s from it
var links := {}  # Players entry id -> Link (link.gd): one per player on the relay link, each its own 0x90, ready and state
var is_ready := false  # the world is up: the first player's ready (foes, the ally, chests)
var agents := {}  # actor instance id -> {id, actor, at: Vector2 last walked to, born: s, dead: bool}
var kinds := {}  # "file|profession|level" -> npc id
var unmodelled := 0  # hostile actors with no model file: gone from the logic too
## The logic wire (milestone): ONE TCP connection to the relay, which listens on relay_port. Every var is static: the node is freed at a zone reload, and a send buffer or a half-read frame
## that went with it is what lost the portal's 0x1A6 and the load's tail. Frames both ways are [u32 length LE][the datagram]. The engine writes with put_partial_data only and slices off
## exactly what it returned as sent, so a full relay stalls nothing: the rest waits in _obuf (loud, never capped, never dropped).
static var _conn := StreamPeerTCP.new()
static var _obuf := PackedByteArray()  # frames the socket has not taken yet
static var _ibuf := PackedByteArray()  # bytes read; the frame at _ioff may be partial
static var _ioff := 0
static var _wire_on := false
static var _wire_port := 0
static var _was_up := false
static var _said_gone := false  # the "connection is gone" line goes once per outage, not at each retry
static var _retry_at := 0.0  # real seconds (Time ticks): game time stops with the pause
static var _over := 0  # engine frames the buffer has stayed over wire_backlog_bytes
static var _next_report := 0
static var peak := 0  # the longest _obuf seen (demostream reads it)
var _next_agent: int
var _next_npc: int
var _acc := 0.0
var _gone: Array = []  # [agent id, game s] dead foes to remove
var bad_in := 0  # client datagrams refused for header, size or an unknown player
var loops := 0  # WV-2: bosses downed with module waves on (the loop number the line says)
var _loop_at := -1.0  # < 0: no loop due; INF: the hub box is due (a cleared run); else game s the box opened: it waits for the pick (GW: an npc's box never times out)
var leave_to: Callable = _leave  # the way out a Reaper button takes (a test puts its own here to see where a pick goes)
var warp_to: Callable = _warp_zone  # (zone, arrival) the way a /warp to another zone goes (a test puts its own here)
var reaper := -1  # the exit npc's agent (DEMO c): up at the boss's death, the hub box's speaker, gone at the next loop
var _calm := -1.0  # game s no live foe has been in aggro range since, while the hub box is due; < 0: not calm
signal dialog_pick(button_id: int)  # the contract's dialog_pick: the client's 0x3B
var paused := false  # milestone: the instance is paused (pause_set)
var _pause_scale := 1.0  # the time scale to give back
var _picker = null  # the Link whose 0x3B is being emitted as dialog_pick


func _ready() -> void:
	_links()
	_next_agent = int(cfg.first_agent)
	_next_npc = int(cfg.first_npc)
	wire.box = box
	wire.back_hold = Content.knob("bridge_handback_bar_s")
	wire.sink = _queue
	_wire_on = true
	_wire_port = int(cfg.relay_port)
	preload("res://events.gd").tap = _tap
	dialog_pick.connect(_picked)


func _exit_tree() -> void:
	preload("res://events.gd").tap = Callable()
	if Game.zone == get_parent()._zone_id:
		quests.marks.clear()  # the scene ends in the zone it loaded: a session end or a same-zone restart, not a hop (a hop changes Game.zone first); the next login starts with no marker
	var to: Dictionary = get_parent()._maps.get(Game.zone, {})
	if is_ready and Game.zone != get_parent()._zone_id and to.get("ref_map_id") != null:  # main.gd fired a portal row: the relay's 0x1A6 is the order (F50)
		var at = Game.arrive if Game.arrive else Content.start_of(Game.zone)  # spec: a hop with no portal from here (Onward, Return, map travel) names the engine's own start, so the server spawns the client by his hero
		at = at if at != null else [0.0, 0.0]
		wire.send(WORLD, 0x1A6, [at[0], at[1], 0, 0, 0, 0, 0, 0, int(to.ref_map_id), 0, 0, 0], Actor.game_s())
	_pump()  # the static buffer outlives this node; this write only gets the 0x1A6 on its way sooner


func listen(on: bool) -> void:
	## A test turns the relay connection off and puts its own sink on the wire.
	if not on:
		_wire_on = false
		_conn.disconnect_from_host()
		_lose()


static func _lose() -> void:
	_obuf.clear()
	_ibuf.clear()
	_ioff = 0
	_was_up = false


static func _queue(_h: int, bytes: PackedByteArray) -> void:
	## wire.sink: one frame on the end of the send buffer. Off (a test): nothing is kept.
	if not _wire_on:
		return
	var head := PackedByteArray()
	head.resize(4)
	head.encode_u32(0, bytes.size())
	_obuf.append_array(head)
	_obuf.append_array(bytes)
	peak = maxi(peak, _obuf.size())


static func _pump() -> void:
	## Once an engine frame (and at _exit_tree): poll, write what the socket takes, read what it has, find a lost relay and try again every wire_retry_s.
	if not _wire_on:
		return
	_conn.poll()
	var st := _conn.get_status()
	if st == StreamPeerTCP.STATUS_CONNECTED:
		_was_up = true
		_said_gone = false
		if not _obuf.is_empty():
			var w := _conn.put_partial_data(_obuf)  # [err, sent]
			if w[0] == OK and int(w[1]) > 0:
				_obuf = _obuf.slice(int(w[1]))  # exactly the bytes it took
		var n := _conn.get_available_bytes()
		if n > 0:
			var r := _conn.get_partial_data(n)
			if r[0] == OK:
				_ibuf.append_array(r[1])
	elif st != StreamPeerTCP.STATUS_CONNECTING:
		if _was_up or (st == StreamPeerTCP.STATUS_ERROR and not _obuf.is_empty()):
			if not _said_gone:
				print("opengw bridge: the relay connection is gone: %d B of frames not yet sent are dropped (they named instances that are dead); trying again every %.1f s" % [_obuf.size(), Content.knob("wire_retry_s")])
			_said_gone = true
			_lose()
		var now := Time.get_ticks_msec() / 1000.0
		if now >= _retry_at:
			_retry_at = now + Content.knob("wire_retry_s")
			_conn.disconnect_from_host()
			_conn.connect_to_host("127.0.0.1", _wire_port)
	var size := _obuf.size()
	var floor_b := int(Content.knob("wire_backlog_bytes"))
	if size <= floor_b:
		_over = 0
		_next_report = 0
		return
	_over += 1
	if _over >= int(Content.knob("wire_backlog_frames")) and size >= _next_report:
		print("opengw bridge: send backlog %d B (over %d B for %d frames): the relay is not reading; nothing is dropped, the frames wait" % [size, floor_b, _over])
		_next_report = size * 2


func fake_ready(prof := 1) -> void:
	for lk in _links():
		lk.e.state.look.profession = prof  # a test plays the profession the 0x90 would name (the Warrior)
		look.begin(lk.e)
		lk.ready_at = Actor.game_s()
		lk.e.wire_player = maxi(int(lk.e.wire_player), int(lk.e.id))  # as its 0x90 would: OT's players are 1 and up (0 is the world)


func _links() -> Array:
	## A Link per registry entry (one today; a co-op test adds its own).
	for id in Players.ids():
		if not links.has(id):
			links[id] = Link.new(Players.get_entry(id))
			links[id].e.wire_agent = int(cfg.player_agent)  # until its 0x90 names OT's
			links[id].e.wire_player = 0  # nor is the OT player the last load's: a hop rejoins as another (rh3: 24 notes to the old ids, F64); its notes go to 0 until its 0x90 binds it
	return links.values()


func link_of(who):
	## The Link whose player's avatar who is; null for any other actor.
	for lk in links.values():
		if lk.e.agent == who:
			return lk
	return null


var _words = null  # name_words' row with the local file over it, read once


func name_words(kind: String, file: int, text := "") -> Array:
	## g3 nameplates: the coded name of a foe's model file (kind "model": 1 to 7 words, wire.gd F14) or a container's gadget file ("gadget": 1 to 32): the name_words
	## row, user://name_words.json over it (a live session's words stay local); cfg.npc_name ("Foe") without words, or with words the wire would refuse.
	## g4: text, a name spelled out (a gadget row's), goes as a literal (_literal's words, at most 28 characters) when the file has no words; too long, npc_name.
	if _words == null:
		_words = Content.value("name_words", {}).duplicate(true)
		var d = JSON.parse_string(FileAccess.get_file_as_string("user://name_words.json")) if FileAccess.file_exists("user://name_words.json") else null
		for k in (d if d is Dictionary else {}):
			_words[k] = _words.get(k, {}).merged(d[k], true) if d[k] is Dictionary else _words.get(k, {})
	var got = _words.get(kind, {}).get(str(file)) if _words.get(kind) is Dictionary else null
	if got == null and text != "":
		var lit := _literal(text, 32)
		got = lit.slice(1, 1 + lit[0]) if text.length() <= 28 else text  # the literal cuts a longer text: refused below (not an array), not cut
	if got == null:
		return cfg.npc_name
	var word := func(x) -> bool: return (x is int or x is float and x == floorf(x)) and x >= 1 and x <= 0xFFFF  # JSON's numbers are floats
	var most := 7 if kind == "model" else 32
	if not got is Array or got.is_empty() or got.size() > most or not got.all(word) or (int(got[0]) & 0x7FFF) < 0x100:  # a hand-edited file: a typo is refused, never a script error
		print("opengw bridge: name_words %s %d refused (%s: an array of 1 to %d words, each 1 to 65535, the first 0x100 or more): npc_name instead" % [kind, file, JSON.stringify(got), most])
		return cfg.npc_name
	return got.map(func(x): return int(x))


func npc_def(npc: int, file: int, prof: int, level: int, flags := 0, name := []) -> Array:
	## 0x56's fields: the npc, its model file, the second file and fifth value (0), the scale token, flags (4: 0x57's files count, F20), profession, level and the
	## name, a coded string (F14: OT's literal, never empty; a row may give its own).
	var nm: Array = name if not name.is_empty() else cfg.npc_name
	var def := [npc, file, 0, int(cfg.scale_token), 0, flags, prof, level, nm.size()] + nm
	while def.size() < 17:
		def.append(0)
	return def


func _id(who) -> int:
	var lk = link_of(who)
	if lk != null:
		return int(lk.e.wire_agent)
	var m = member_of(who)
	if m != null:
		return m.id if m.up() else -1
	var e: Dictionary = agents.get(who.get_instance_id(), {})
	if not e.is_empty():
		return -1 if e.dead else int(e.id)
	return pet_wire.id_of(who)


func actor_of(id: int):
	## The body a wire agent id names (a player's, a party member's, a live foe's, a live pet's); null for none.
	for lk in _links():
		if int(lk.e.wire_agent) == id:
			return lk.e.agent
	for m in party:
		if m.id == id and m.up():
			return m.actor
	for e in agents.values():
		if not e.dead and e.id == id and is_instance_valid(e.actor):
			return e.actor
	return pet_wire.actor_of(id)


func caster_of(who):
	## The bar subject whose body who is (milestone): the Link of a player's avatar, else the party member's row; null for any other actor. The one cast path (cast.gd) takes it.
	var lk = link_of(who)
	return lk if lk != null else member_of(who)


func member_of(who):
	## The party member (ally.gd) whose actor who is; null for any other.
	for m in party:
		if who != null and m.actor == who:  # an empty hero seat has no actor
			return m
	return null


var _hero_wid := 20009  # monotonic item ids for hero worn 0x161s (starts at ally.cfg.first_item = 20010, never reused across re-hires)


func hero_item_id() -> int:
	_hero_wid += 1
	return _hero_wid


func agent_id() -> int:
	## A new agent id (the foes' and the henchmen's: never reused, never colliding with gadgets/drops in wire.ever).
	while wire.ever.has(_next_agent):
		_next_agent += 1
	_next_agent += 1
	return _next_agent - 1


func driving(lk) -> bool:
	return drive_ctl.driving(lk)


func set_drive(on: bool) -> void:
	drive_ctl.set_drive(on)


func hire(lk, pr: int, now: float) -> String:
	## A henchman of profession pr for lk's run gold (heroes constants hench_price: base + per_level x its level, lk's), in a free seat of the
	## zone's party size (PartyAI.party_size; every player and member counts). Its body is the first roster row of pr with one (no tbd, not a
	## starting hero). "" or why not. GW: the party window's Add, no gold (Step B: the client's own Add calls this).
	var rows: Array = look.roster.heroes.filter(func(r): return int(r.get("profession", 0)) == pr and r.has("body") and not r.has("tbd") and not r.get("default_unlocked"))
	if lk == null or not lk.is_ready or rows.is_empty():
		return "No henchman of profession %d here" % pr
	var lvl := int(lk.e.agent.level)
	var price: int = int(Content.value("hench_price").base) + int(Content.value("hench_price").per_level) * lvl
	if int(lk.e.state.gold) < price:
		return "Not enough gold (%d of %d)" % [lk.e.state.gold, price]
	var rec := Heroes.hero(rows[0], lvl, "henchman").merged({record = Ally.HIRED + str(_next_seat())}, true)
	var others: int = links.values().filter(func(o): return o != lk).reduce(func(t, o): return t + 1 + o.e.state.party.size(), 0)
	var why := PartyAI.recruit(rec, get_parent()._maps.get(Game.zone, {}), lk.e.state, others)
	if why != "":
		return why
	lk.e.state.gold -= price
	_join(lk, rec, now)
	return ""


func _next_seat() -> int:
	## Lowest unused seat index 1..7 so npc (hench_npc + seat), player (player + seat), and revive button ids never collide after dismiss + re-recruit.
	var used: Array = party.map(func(m): return int(m.seat))
	for s in range(1, 8):
		if not s in used:
			return s
	return party.size()


func _join(lk, rec: Dictionary, now: float, onward := false) -> void:
	## A party member (picked hero or hired henchman) on the wire: recruited, or carried through an act hop (its record in lk's party)
	var m := Ally.new(self, _next_seat(), rec)
	party.append(m)
	m.start(lk, now, onward)


func _process(_dt: float) -> void:
	_pump()
	if paused:  # milestone: game time is stopped (no physics frame), so the client's /pause and Resume are read here
		_drain(Actor.game_s())


func _drain(now: float) -> void:
	## The frames _pump has read: whole ones only, a partial one waits (also across a zone reload: _ibuf is static). A length of 0..1 or over wire_frame_max means the stream is out of step: close, connect again.
	var most := int(Content.knob("wire_frame_max"))
	while _ibuf.size() - _ioff >= 4:
		var len := _ibuf.decode_u32(_ioff)
		if len < 2 or len > most:
			print("opengw bridge: a frame of %d B from the relay (limit %d): the stream is out of step, the connection is closed and made again" % [len, most])
			_conn.disconnect_from_host()
			_lose()
			return
		if _ibuf.size() - _ioff < 4 + len:
			break
		var d := _ibuf.slice(_ioff + 4, _ioff + 4 + len)
		_ioff += 4 + len
		_datagram(d, now)
	if _ioff > 0:
		_ibuf = _ibuf.slice(_ioff)
		_ioff = 0


func pause_set(on: bool, now := Actor.game_s()) -> bool:
	## milestone, the active pause: game time stops (the engine runs no tick and no input, see _datagram), the fork stops the client's world clock (0x1E [0]; [1] on the resume,
	## the fork starts it from a small delta), and every client gets the native box "Paused" with one button, Resume. The box is the notice a refused press needs.
	if on == paused or on and not is_ready:
		return paused
	paused = on
	if on:
		_pause_scale = Engine.time_scale
	Engine.time_scale = 0.0 if on else _pause_scale
	wire.send(WORLD, 0x1E, [0 if on else 1], now)
	if on:  # the clock stops, the bodies would play on mid-swing: the swing's own end (0x9F [1], as every hit sends) for every agent the client draws, so its animation goes to idle
		for id in drawn():
			wire.send(WORLD, 0x9F, [1, id, 0], now)
	for lk in _links():
		if on:
			_pause_box(lk, now)
		else:
			close_dialog(lk, now)
			orders.replay(lk, now)  # every member starts its order in this tick
		_sync_state(lk, now)
	return paused


func _pause_input(lk, h: int, p: PackedByteArray, now: float) -> void:
	## The one place the pause meets a player's input (milestone; milestone's order hook): the engine holds input too. Resume ends the pause and starts the orders;
	## g13: double-clicking a party member (0x33/0x39) switches control live during pause so you can queue orders per hero, and Esc (0x28) cancels the controlled agent's queued action.
	if h == 0x3B and p.decode_u32(2) == int(cfg.pause_resume_id):
		pause_set(false, now)
		return
	if (h == 0x33 or h == 0x39) and drive_ctl.switch(lk, p.decode_u32(2), now):
		return
	if h == 0x28:
		if orders.cancel(lk, now):
			var who := _ctl_name(lk)
			notify("queue_clear", {who = who}, "Queue cleared: %s" % who, now, lk)
		return
	if orders.hold(lk, h, p, now):
		var sk: int = orders.skill_of(h, p)  # playtest 11-30: the client shows nothing on the slot of a held press, so the chat says it (one line per press)
		if sk > 0:
			var who := _ctl_name(lk) if h != 0x1C else _name_of(p.decode_u32(2))
			var snm := String(Cast.SkillUser.skill(sk).name)
			notify("queue_add", {who = who, skill = snm}, "Queued for Resume: %s, %s" % [who, snm], now, lk)
	if Time.get_ticks_msec() - lk.pause_box_ms >= Content.knob("bridge_pause_box_s") * 1000.0:
		_pause_box(lk, now)


func drawn() -> Array:
	## The wire ids of every agent the client draws and that fights: the players, the party on the wire (the hero, the henchmen: not in `agents`, which holds the foes) and the live foes.
	var ids: Array = _links().map(func(lk): return int(lk.e.wire_agent))
	ids.append_array(party.filter(func(m): return m.up()).map(func(m): return int(m.id)))
	ids.append_array(agents.values().filter(func(e): return not e.dead).map(func(e): return int(e.id)))
	return ids


func _ctl_name(lk) -> String:
	return String(lk.drive.actor.display_name) if lk.drive != null and is_instance_valid(lk.drive.actor) else "you"


func _name_of(id: int) -> String:
	var m: Array = party.filter(func(x): return int(x.id) == id and is_instance_valid(x.actor))
	return String(m[0].actor.display_name) if not m.is_empty() else "you"


func _pause_box(lk, now: float) -> void:
	## The Paused box: the client closes a box on a world click, the pause goes on, and Resume is gone; any input that the pause refuses or drops brings it back (at most one in bridge_pause_box_s real seconds
	## per player: game time is stopped, so the real clock throttles a held key's stream).
	lk.pause_box_ms = Time.get_ticks_msec()
	dialog(lk, reaper if reaper >= 0 else lk.ctl_id(), "Paused", [{"id": int(cfg.pause_resume_id), "text": "Resume"}], now)  # playtest 11-30: with no NPC up the box is spoken by the body the client controls (the driven hero's name in its title, not the player's)


func _physics_process(dt: float) -> void:
	var now := Actor.game_s()
	_drain(now)
	for lk in _links():
		var p0 = lk.e.agent
		if lk.ready_at < 0.0 and now >= lk.note_at and p0 != null and wire.sink.is_valid():  # protocol notes: a load tells the client these, the engine's, before the 0x90; F3 is the client's rule, not the relay's
			lk.note_at = now + Content.knob("bridge_note_every_s")  # run-ll1: the relay's port opens at Play, 1.2 s before the load, long after the engine starts: repeat until the 0x90
			var onward := _onward(lk)
			if not onward:  # an Onward hop keeps her level and xp
				lk.lowered = lk.lowered or p0.level != int(cfg.start_level)  # a hop's notes may lower it before _kit looks (notes on 4eda9b55)
				p0.set_level(int(cfg.start_level))
			lk.sent_max_energy = int(p0.max_energy)  # what the load will tell the client; _progress corrects it once the engine's differ (the kit, the armor)
			lk.sent_hp = int(p0.max_health)  # likewise: the load's note is what the client has
			lk.sent_regen = _regen(p0)
			var xp: int = int(lk.e.state.xp) if onward else 0  # an Onward load's level, attribute points, skill points and xp are the run's (live: a level 2 load has them), a new run's are level 1 and none
			var free: int = int(p0.points_free(p0.level)) if onward else 0
			for m in look.notes() + [[0x9F, [42, 0, p0.max_health]], [0x9F, [41, 0, p0.max_energy]], [0xA2, [43, 0, _regen(p0)]], [0x9F, [36, 0, p0.level]], [0x37, [0, free, (int(Content.data("progression").levels[p0.level].attribute_points) - free) if onward else 0]], [0xE9, _xp_rec(xp, p0.level, p0.skill_points_earned(xp), int(lk.e.state.skill_points_spent) if onward else 0)]] + ([[0x22, [int(ally.cfg.agent), 3]]] if driving(lk) else []) + [[0x9C, [0, int(cfg.morale)]]]:  # milestone: a 0x22 names the hero the client controls (the fork sends it as the load's, at her spawn); the 0x9C last: the relay holds a load until it, so the body is in too
				wire.sink.call(m[0], wire.frame(lk.to(), m[0], m[1]))  # the relay keeps them per player (0 before its 0x90: the default)
		if lk.ready_at >= 0.0 and not lk.is_ready and now >= lk.ready_at:
			_go(lk, now)
	if is_ready:
		_acc += dt
		if _acc >= Content.knob("bridge_poll_s"):
			_acc = 0.0
			_poll(now)


func _datagram(p: PackedByteArray, now: float) -> void:
	## One client frame from the relay: strict on size per header (cfg.in_sizes) plus the relay's u16 tag and u32 instance tag (the sender's OT player id), else counted
	## and dropped. The tag names the Link; a 0x90 from a player with none takes the entry that has no 0x90 yet in this scene (one today; its OT id follows a re-join), any other is dropped.
	var h := p.decode_u16(0) if p.size() >= 2 else -1
	var extra := int(cfg.in_extra.get(str(h), 0))  # milestone: a chat command's argument (the fork's /drive <name>) rides between the code and the player id
	if str(h) not in cfg.in_sizes or p.size() < int(cfg.in_sizes[str(h)]) + 6 or p.size() > int(cfg.in_sizes[str(h)]) + 6 + extra:
		bad_in += 1
		return
	var tag := p.decode_u16(p.size() - 6)
	var inst := p.decode_u32(p.size() - 4)  # milestone: the instance the client is in; the hello (0x65) at its join says it before the 0x90, a forward fills in a missing one
	p = p.slice(0, p.size() - 6)
	if h == 0x65 or wire.instance == 0:
		wire.instance = inst
	if h == 0x65:
		return
	var who = Players.of_wire_player(tag)
	for k in _links():
		if who == null and tag > 0 and h == int(cfg.ready_header) and k.ready_at < 0.0:  # a connection's first 0x90 in this scene takes an entry that has none yet; a re-join (a hop) may come back as another OT player id while the old one is still held, and the entry (kept across scenes) follows it
			who = k.e
	var lk = links.get(who.id) if who != null else null
	if lk == null:
		bad_in += 1
		print("opengw bridge: 0x%X from OT player %d, who has no entry: dropped" % [h, tag])
		return
	_message(lk, h, p, tag, now)


func _command(lk, code: int, arg: String, now: float) -> void:
	## A player's chat command (the fork's list: 1 /pause, 2 /drive [name], 3 /knob <id> <value>, 4 /warp [n]). /pause (milestone): a toggle, for the host or any player (bridge_pause_who).
	if code == 1:
		if lk == _links()[0] or Content.knob("bridge_pause_who") >= 1:
			pause_set(not paused, now)
	elif code == 2:
		drive_ctl.command(lk, arg, now)
	elif code == 3 and arg.strip_edges() == "overlay 1":  # the fork's overlay says it draws cues (_cue): any player's, no reply line; it rides /knob so the fork's command list stays as it is
		lk.overlay = true
		lk.sent_state = ""
		print("opengw bridge: player %d's overlay draws cues: %d held go now" % [lk.to(), lk.cues.size()])
		for text in lk.cues:
			wire.send(lk.to(), 0x5D, _literal(text, 122), now)
		lk.cues.clear()
		_sync_state(lk, now)
	elif code == 3:
		var said := _knob(lk, arg)
		print("opengw bridge: /knob %s from player %d: %s" % [arg, lk.to(), said])
		for line in said.split("\n", false):  # one chat line each (the dev verb list is several)
			_say(line, now, lk.to())
	elif code == 4:
		var said := _warp(lk, arg, now)
		print("opengw bridge: /warp %s from player %d: %s" % [arg, lk.to(), said])
		_say(said, now, lk.to())


func _warp(lk, arg: String, now: float) -> String:
	## GG warps (warp-spec.md): /warp alone lists the warp_spots rows; /warp <n> is a new run at row n, the host's only (the party goes as one).
	## Another zone: as the Reaper's Onward goes (quest.gd's zone verb), the row's point the arrival; the load's _go runs _kit, then _warp_kit.
	## This zone: as Again's new run (_next_loop: foes drawn again round the party, _kit, the restart's 0x2C), from the row's point; then _warp_kit.
	var rows: Array = Content.value("warp_spots", [])
	var bad := Stages.warp_problems(rows, Content.value("stages", []), Content.data("progression").levels)
	if not bad.is_empty():
		return "/warp: the warp_spots rows are refused (%d problems, the first: %s)" % [bad.size(), bad[0]]
	var w := arg.strip_edges()
	if w == "":  # a line a row: a chat line holds 122 characters (_say)
		for i in rows.size():
			_say("%d %s (%d, %d) L%d" % [i + 1, rows[i].map, int(rows[i].xy[0]), int(rows[i].xy[1]), int(rows[i].level)], now, lk.to())
		return "/warp <n> goes to one of these %d" % rows.size()
	if lk != _links()[0]:
		return "/warp: only the host warps the party"
	if not w.is_valid_int() or int(w) < 1 or int(w) > rows.size():
		return "/warp: usage /warp 1 to %d, or /warp for the list" % rows.size()
	var n := int(w)
	var row: Dictionary = rows[n - 1]
	var said := "warp %d: %s (%d, %d), level %d" % [n, row.map, int(row.xy[0]), int(row.xy[1]), int(row.level)]
	if String(row.map) != Game.zone:
		for l in _links():
			l.e.state.carry.erase("onward")
			l.e.state.carry["warp"] = n
		warp_to.call(String(row.map), [float(row.xy[0]), float(row.xy[1]), 0.0])
		return said
	var cn = get_parent().get_node_or_null("Chests")
	for l in _links():  # the restart's 0x2C names where each stands: the row's point, its floor and plane; the foes' new draw clears round it
		var pl = l.e.agent
		var at: Vector3 = cn.ctx.ground.call(float(row.xy[0]), float(row.xy[1])) if cn != null else Game.to_world(float(row.xy[0]), float(row.xy[1]), 0.0)  # rev: the heightmap's floor there, not his old y
		pl.global_position = pl.nearest_walkable(at)
		pl.plane = Game.nav.plane_at(pl.global_position) if Game.nav != null else 0
	get_parent().set_meta("loop", 0)  # a new run: the foes' own levels
	get_parent().set_meta("run_at", Actor.game_s())  # g4: the foes module's opening window counts from here
	for l in _links():
		l.e.state.carry["loop"] = 0
		l.e.state.carry["run_at"] = get_parent().get_meta("run_at")
	_next_loop(now, false, true)  # the hired henchmen stay (a portal hop keeps them too); the chests place anew on the seed bump (chest_node.gd _physics_process)
	for l in _links():
		_warp_kit(l, row, now)
	return said


func _warp_zone(to: String, arrive: Array) -> void:
	var q: Array = get_parent().get_children().filter(func(c): return c.get_script() == preload("res://quest.gd"))
	q[0]._zone(to, arrive)


func _warp_kit(lk, row: Dictionary, now: float) -> void:
	## After _kit: the row's level (its attribute points follow, progression.json), then the chests module's grant (gear, keys, tomes, gold; her and the henchmen's levels).
	lk.e.agent.set_level(int(row.level))
	var cn = get_parent().get_node_or_null("Chests")
	if cn != null:
		cn.grant(lk, row, now)


func knob_line() -> String:
	## K0-2: the saved knobs as one chat line for the load, "" when none.
	if Content.overrides.is_empty():
		return ""
	return "Your knobs: %s (/knob reset clears them)" % ", ".join(Content.overrides.keys().map(func(i): return "%s %s" % [i, str(Content.overrides[i])]))


func _knob(lk, arg: String) -> String:
	## milestone: /knob <id> <value>, the host's only (the instance's settings are one): checked as the opengw knob command checks it (knobs.gd parse), set live and saved; the answer line.
	if lk != _links()[0]:
		return "/knob: only the host turns knobs"
	var w := arg.strip_edges().split(" ", false)
	if w.size() >= 1 and w[0] == "dev":  # opengw-dev: /knob dev <verb> [args] is the host's dev verb (dev_verbs.json, as /dev in the engine's own chat), the Toolbox panel's Dev buttons; only a run with the dev menu module has them
		return _dev(Array(w.slice(1)))
	if w.size() == 1 and w[0] == "reset":  # K0-2: every saved knob back to this bundle's defaults
		var ids := Content.overrides.keys()
		Knobs.new().reset_all()
		return "knobs reset to this bundle's defaults (%d cleared)%s" % [ids.size(), " (some apply at the next load)" if ids.any(func(i): return i in Knobs.NEXT_LOAD) else ""]
	if w.size() != 2:
		return "/knob: usage /knob name value, or /knob reset"
	var k := Knobs.new()
	var row := k.rows().filter(func(r): return r.id == w[0])
	if row.is_empty() or row[0].kind == "ro":
		return "/knob: %s is not a knob that can be set" % w[0]
	var got: Dictionary = k.parse(row[0], w[1])
	if got.has("error"):
		return "/knob: " + got.error
	k.set_value(w[0], got.value)
	return "knob %s = %s%s" % [w[0], str(got.value), " (applies at the next load)" if w[0] in Knobs.NEXT_LOAD else ""]


func _dev(words: Array) -> String:
	## A dev verb for the host (the caller checked): the dev menu module's dispatcher (dev.gd run), its one answer line. No module (a play bundle without devmenu): refused, nothing runs.
	## Bare: the verb ids, no argument specs (the client's chat eats angle brackets as markup, K0 F1) and within one chat line.
	var dm = Content.kit._of("devmenu") if Content.feature("devmenu") else null
	var menu = dm.get("menu") if dm != null else null
	if menu == null or not is_instance_valid(menu):
		return "/knob dev: this run has no dev menu (start it with the devmenu module)"
	if words.is_empty():
		var lines := ["dev verbs:"]
		for r in menu.rows():
			if lines[-1].length() + 1 + String(r.id).length() > 110:
				lines.append("")
			lines[-1] = (lines[-1] + " " + String(r.id)).strip_edges()
		return "\n".join(lines)
	var said: String = menu.chat(" ".join(words))
	return said.replace("(/dev lists them)", "(/knob dev lists them)").replace("<", "(").replace(">", ")").get_slice("\n", 0).left(116)


func _message(lk, h: int, p: PackedByteArray, tag: int, now: float) -> void:
	## One client message of a known player (the tag and instance already taken off): the handlers. The pause's held orders come back through here at the resume (order.gd).
	var pl = lk.e.agent
	if h == 0x64:  # a chat line the fork forwards (GmChat.c PLAYER_COMMANDS, the one list): the code at 2, its argument (ascii, none for /pause) from 3 up to the player id (the relay's u16 tag)
		_command(lk, p.decode_u8(2), (p.slice(3) if p.size() > 3 else PackedByteArray()).get_string_from_ascii(), now)
		return
	if paused and h != int(cfg.ready_header):  # a load's 0x90 goes on (a player joining in a pause is taken in, made ready at the resume)
		_pause_input(lk, h, p, now)
		return
	if h == int(cfg.ready_header) and lk.ready_at < 0.0:
		var prof := p.decode_u8(19)  # the loaded character's primary profession (OT): 0 is none, and then there is nothing to play
		if prof < 1 or prof > 10:
			bad_in += 1
			print("opengw bridge: 0x90 with profession %d: not starting" % prof)
			return
		lk.e.state.look.profession = prof  # game.gd defaults to a Ranger (a bow), so the engine's player takes the client's own
		lk.e.wire_agent = p.decode_u32(20)  # OT's agent for the player (F58): 1 on a fresh server, the next free id on a return to an old one
		lk.e.wire_player = tag  # its sends go to this connection from now on
		lk.ready_at = now + Content.knob("bridge_ready_settle_s")
		look.begin(lk.e, prof)  # with no --look this profession chooses the row, before _go starts the ally (she is never the row played)
		print("opengw bridge: 0x90 from the client; ready in %d s" % Content.knob("bridge_ready_settle_s"))
	elif not lk.is_ready or pl._dead:
		if h == 0x46 or h == 0x27:
			cast.refuse(lk, p, now)  # a press before ready or while down: closed, or the client's slot waits for ever
		return
	elif h == 0x3E or h == 0x47 or h == 0x3D:  # a destination / the stop position / the position while walking by key (x, y at 2, 6)
		lk.in_map = true
		if lk.pending_tp:
			lk.pending_tp = false
			if Vector2(p.decode_float(2), p.decode_float(6)).distance_to(lk.pat) > float(cfg.move_step):  # client ignored a load-screen 0x2C and reported spawn: snap it to the tp spot now
				wire.send(WORLD, 0x2C, [int(lk.e.wire_agent), lk.pat.x, lk.pat.y, int(pl.plane)], now)
				for m in party:
					m.restart(lk, now)
				return
		if h == 0x3D or Vector2(p.decode_float(2), p.decode_float(6)).distance_to(trainer.at) > float(cfg.trainer.range):
			trainer.wants.erase(lk)  # a key walk, or a destination away from the trainer, cancels a double click still walking up to it (the client's own walk up to it stays)
		_cancel_autorun(lk)
		if lk.drive != null:  # milestone: the client's body is the hero's (its 0x22); the player's body follows her (drive_ctl.follow)
			drive_ctl.move(lk, h, p)
			return
		var w := Game.to_world(p.decode_float(2), p.decode_float(6), 0.0)
		w.y = pl.global_position.y
		w = pl.nearest_walkable(w)
		if h != 0x3E:
			pl.global_position = w
			pl.plane = p.decode_u16(10)  # F-5: his floor goes with him (the take's 0x2C sends it); the client's own, as the report sits on a trapezoid's edge and reads off it
			lk.pat = _ref(pl)  # the client is already there: no 0x29 back
		if h == 0x3D:
			var at := Vector2(p.decode_float(2), p.decode_float(6))
			var d := Vector2(p.decode_float(14), p.decode_float(18)).normalized()  # the key, not her motion
			lk.walk_speed = 288.0 if d.dot(lk.walk_dir) < 0.99 else clampf((at - lk.walk_from).dot(d) / maxf(now - lk.walk_seen, 0.01), 0.0, 288.0)  # a slide or a pin reads as 288 otherwise
			lk.walk_from = at
			lk.walk_dir = d
			lk.walk_plane = p.decode_u16(10)
			lk.walk_seen = now
			lk.walk_t = now
			lk.walk_stood = get_tree().get_nodes_in_group("actors").filter(func(a): return a != pl and a.alive()).map(func(a): return [a, _ref(a), a.target == pl])  # [actor, where, fighting him]
		else:  # a click or the stop closes the key walk
			lk.walk_t = -1.0
			lk.walk_dir = Vector2.ZERO
		pl.walk_to(w if h == 0x3E else pl.global_position)
	elif h == 0x0F or h == 0x0E:  # an attribute's + (agent at 2, a sequence at 6, the client's attribute id at 10): protocol notes answers 0x36 [p, 0], 0x38 [p, free], 0x3B [p, attr, rank, rank]. spec: 0x0E its - (the same fields: GUESSES), and the agent says whose
		var an: String = preload("res://template.gd").attr_key(p.decode_u32(10))  # the engine's key of the client's id
		var by := 1 if h == 0x0F else -1
		var pid := int(lk.e.wire_agent)
		var was := int(lk.e.state.attrs.get(an, 0))
		if lk.drive != null and int(p.decode_u32(2)) == int(lk.drive.id):
			lk.drive.spend(an, by, now)  # the driven hero's, by the heroes' rules (ally.gd)
		elif int(p.decode_u32(2)) != pid:
			print("opengw bridge: an attribute %s for agent %d, neither the player (%d) nor a member he drives: dropped" % ["+" if by > 0 else "-", p.decode_u32(2), pid])
		elif an != "" and pl.alive():
			pl.set_rank(an, was + by)  # player.gd's rule: the points, the cap, a lower only in a town or outpost
		if an != "" and int(lk.e.state.attrs.get(an, 0)) != was:
			wire.send(lk.to(), 0x36, [pid, 0], now)
			wire.send(lk.to(), 0x38, [pid, pl.points_free(pl.level)], now)
			wire.send(lk.to(), 0x3B, [pid, p.decode_u32(10), was + by, pl.combat_rank(an)], now)
	elif h == 0x3B and skill_trainer.picked(lk, p.decode_u32(2), now):  # spec: the trainer page's Accept (0x0A000000 | skill)
		pass
	elif h == 0x5B:  # spec: the capture dialog's OK, the skill picked (tome_page.gd)
		tome_page.picked(lk, p.decode_u32(2), now)
	elif h == 0x5A:  # spec: its Cancel
		tome_page.closed(lk)
	elif h == 0x3B:  # a dialog button: its 0x7E's id
		print("opengw bridge: dialog_pick %d" % p.decode_u32(2))
		_picker = lk
		dialog_pick.emit(p.decode_u32(2))
		_picker = null
	elif h == 0x39 and drive_ctl.switch(lk, p.decode_u32(2), now):  # spec: the interact (a double click on a figure or party row, Space on the target) on one's own member drives her, on one's own body gives him back
		pass
	elif h == 0x39:  # a double click on an npc (agent at 2): the trainer's box, or the Reaper's again (another box took its place)
		if reaper >= 0 and p.decode_u32(2) == reaper:  # what is owed comes first (the hub box waits for it): the REWARD, then a tome's dialog with its stored cards, else the hub box
			if quests.owing(lk):
				quests.offer(lk, now)
			elif capture.keeping(lk):
				capture.keep_box(lk, now)  # spec: the keep box closed (Esc): it comes back before the tome's
			elif not tomes.reopen(lk, now) and _loop_at >= 0.0 and _loop_at < INF:
				dialog(lk, reaper, String(cfg.hub.text), _reaper_rows(lk), now)
		var aid := p.decode_u32(2)
		trainer.talk(lk, aid, now)
		shrine.talk(lk, aid, now)
		merchant.talk(lk, aid, now)
		armory.talk(lk, aid, now)
		skill_trainer.talk(lk, aid, now)
		hero_pick.talk(lk, aid, now)
		var npc_pos = _npc_pending_pos(lk, aid)
		if npc_pos != null:
			if _click_autorun():
				_start_autorun(lk, {kind = "npc", id = aid, at = npc_pos}, now)
			else:
				_clear_npc_wants(lk)
	elif h == 0x28:
		_cancel_autorun(lk)
		if lk.drive != null and is_instance_valid(lk.drive.actor):
			var da = lk.drive.actor
			drive_ctl.hold(lk.drive)
			if da.has_node("Skills") and da.get_node("Skills").casting():
				da.get_node("Skills").cancel("cancel")
			da.get_node("PartyAI").forced = {}
			lk.drive.lock_to(0, now, false)
		else:
			lk.walk_t = -1.0
			pl.walk_to(pl.global_position)
	elif h in [0x15, 0x16, 0x1A, 0x1B, 0x1C]:
		for m in party:  # a hero command names its member (0x1B, the party flag, none: the first answers)
			if m.inbound(h, p, now):
				break
	elif h == 0x1E:  # GAME_CMSG_HERO_ADD [u16 hero_id]: Party Window & Party Widget dropdown
		hero_pick.client_add(lk, p.decode_u16(2), now)
	elif h == 0x1F:  # GAME_CMSG_HERO_KICK [u16 hero_id]: kick hero / kick all in outpost
		hero_pick.client_kick(lk, p.decode_u16(2), now)
	elif h == 0x23:  # call target [u8, agent]: the party attacks it (Ctrl+Space; party_ai leader_target)
		var t = actor_of(p.decode_u32(3))
		if t != null and t.get("hostile"):
			Game.called = t
	elif (h == 0x46 or h == 0x27) and lk.bar_body() != pl:  # PC-3: the main bar shows the driven member's (sync_bar): the press is hers
		if not lk.drive.press(p, now):
			cast.refuse(lk.drive, p, now)
	elif h == 0x46 or h == 0x27:  # a skill press: both carry [skill, instance, target, flag]
		_catch_up(lk, now)
		cast.inbound(lk, p, now)
	elif h == 0x80 or h == 0x7F:  # B9, from the client: an upgrade dropped on an item (0x80: u16, the item at 4, the relay's worn slot at 8) / applied (0x7F: slot at 2, the upgrade at 3); the dialog's 0x80 only goes out
		var cn = get_parent().get_node_or_null("Chests")
		if cn != null and h == 0x80:
			cn.upgrade_open(p.decode_u32(4), p.decode_u8(8), lk.e)
		elif cn != null:
			cn.upgrade_apply(p.decode_u32(3), lk.e)
	elif h == 0x4D or h == 0x4A:  # B10 O2: a merchant/armory buy or sell (TRANSACT; 0x4A its short form, every item whole: spec)
		var tx_type := p.decode_u8(2)
		var tx_at := 79 if h == 0x4A else 99
		var tx_got: Array = range(mini(p.decode_u32(tx_at), 16)).map(func(i): return p.decode_u32(tx_at + 4 + 4 * i))
		if tx_type == MerchantWire.BUY and armory.owns_buy(tx_got):
			armory.transact(lk, p, now)
		else:
			merchant.transact(lk, p, now)
	elif h == 0x6C:  # B10 O2: identify [kit, item]
		merchant.identify(lk, p)
	elif h >= 0x77 and h <= 0x7B:  # spec: the salvage session: open [u16 session, kit, item], cancel, done, materials, upgrade [u8 which]
		merchant.salvage(lk, h, p)
	elif h == 0x5C or h == 0x5D or h == 0x5E:  # B10 O4: the bar edit: set a slot, load a bar, swap two slots (agent at 2)
		_bar_edit(lk, h, p)
	elif h == 0x30 or h == 0x7E or h == 0x3F or h == 0x51:  # equip / use (item at 2) / pick up or click (agent at 2) / click a gadget: the chests module's
		var cn = get_parent().get_node_or_null("Chests")
		if cn != null:
			var aid := p.decode_u32(2)
			var handled: bool = cn.inbound(h, aid, lk.e)
			if not handled and (h == 0x3F or h == 0x51) and _click_autorun():
				var pos = cn.target_pos(aid)
				if pos != null:
					_start_autorun(lk, {kind = "interact", h = h, id = aid, at = pos}, now)
	elif h == 0x33 and drive_ctl.switch(lk, p.decode_u32(2), now):  # spec 1 (rev, out-t11b4): this client's double click on her figure or party row, and Space on her, send 0x33 naming her, never 0x39; an attack on one's own member or body means nothing, so it is the switch
		pass
	elif (h == 0x26 or h == 0x33) and lk.drive != null and is_instance_valid(lk.drive.actor):  # milestone: driving, Space is HER attack: her target lock, not the player's swing
		lk.drive.lock_to(p.decode_u32(2), now, false)
	elif h == 0x26 or h == 0x33:  # attack: both name the agent at byte 2 (0x33 is the no-weapon click)
		_catch_up(lk, now)
		for e in agents.values():
			if not e.dead and is_instance_valid(e.actor) and e.actor.alive() and e.id == p.decode_u32(2):
				pl.foe = e.actor
				pl.attack()


func _click_autorun() -> bool:
	return int(Content.knob("click_autorun")) == 1


func _clear_npc_wants(lk) -> void:
	for w in [trainer, shrine, merchant, armory, skill_trainer, hero_pick]:
		w.wants.erase(lk)


func _npc_pending_pos(lk, aid: int) -> Variant:
	## World position of an NPC that lk just clicked (0x39) and is still waiting to reach, or null.
	for w in [trainer, merchant, armory, skill_trainer]:
		if w.id == aid and w.wants.has(lk):
			var p: Vector3 = Game.to_world(w.at.x, w.at.y, 0.0)
			p.y = lk.ctrl_body().global_position.y
			return p
	if hero_pick.wants.get(lk, -1) == aid and hero_pick.stand.has(aid):
		var at: Vector2 = hero_pick.stand[aid].at
		var p: Vector3 = Game.to_world(at.x, at.y, 0.0)
		p.y = lk.ctrl_body().global_position.y
		return p
	if shrine.wants.get(lk, -1) == aid:
		for u in shrine.ups:
			if u.id == aid:
				var p: Vector3 = Game.to_world(u.at.x, u.at.y, 0.0)
				p.y = lk.ctrl_body().global_position.y
				return p
	return null


func _start_autorun(lk, target: Dictionary, now: float) -> void:
	## Walk the controlled character (player or driven hero) toward target.at and stream 0x29 to the client.
	var body = lk.ctrl_body()
	if not is_instance_valid(body) or not body.alive():
		return
	var dest: Vector3 = target.at
	dest.y = body.global_position.y
	dest = lk.e.agent.nearest_walkable(dest)
	target["at"] = dest
	lk.autorun = target
	if lk.drive != null and is_instance_valid(lk.drive.actor):
		lk.drive.actor.get_node("PartyAI").set_flag(dest)
	else:
		lk.walk_t = -1.0
		lk.walk_dir = Vector2.ZERO
		lk.e.agent.walk_to(dest)
	var ref: Vector2 = _ref(body)
	var dest_ref: Vector2 = Game.to_ref(dest)
	if ref.distance_to(dest_ref) > float(cfg.settle_step):
		var wid: int = int(lk.drive.id) if lk.drive != null else int(lk.e.wire_agent)
		wire.send(WORLD, 0x29, [wid, dest_ref.x, dest_ref.y, body.plane, 0], now)


func _stop_autorun(lk, now := -1.0) -> void:
	## Arrived at autorun target: clear state, hold current spot, and send one settle 0x29 if short of the destination.
	var prev: Dictionary = lk.autorun
	lk.autorun = {}
	if lk.drive != null and is_instance_valid(lk.drive.actor):
		drive_ctl.hold(lk.drive)
		var at := _ref(lk.drive.actor)
		lk.drive._at = at
		if now >= 0.0 and prev.has("at") and at.distance_to(Game.to_ref(prev.at)) > float(cfg.settle_step):
			wire.send(WORLD, 0x29, [int(lk.drive.id), at.x, at.y, lk.drive.actor.plane, 0], now)
	elif is_instance_valid(lk.e.agent):
		lk.e.agent.walk_to(lk.e.agent.global_position)
		var at := _ref(lk.e.agent)
		lk.pat = at
		if now >= 0.0 and prev.has("at") and at.distance_to(Game.to_ref(prev.at)) > float(cfg.settle_step):
			wire.send(WORLD, 0x29, [int(lk.e.wire_agent), at.x, at.y, lk.e.agent.plane, 0], now)


func _cancel_autorun(lk) -> void:
	## Manual move, Esc, or hero switch: cancel any pending click-to-target autorun or attack walk-in.
	lk.autorun = {}
	lk.atk_dest = Vector2.INF
	_clear_npc_wants(lk)


func _poll_autorun(lk, now: float) -> void:
	## Advance click-to-target autorun: complete loot/chest/barrel pickup on arrival; _start_autorun already sent one 0x29 to target.at.
	var body = lk.ctrl_body()
	if not is_instance_valid(body) or not body.alive():
		lk.autorun = {}
		return
	if not lk.autorun.is_empty():
		if lk.autorun.get("kind") == "interact":
			var cn = get_parent().get_node_or_null("Chests")
			var aid := int(lk.autorun.get("id", 0))
			if cn == null or cn.target_pos(aid) == null:
				_stop_autorun(lk, now)
			elif cn.inbound(int(lk.autorun.get("h", 0)), aid, lk.e):
				_stop_autorun(lk, now)
	elif lk.drive != null and _click_autorun() and body.target != null and is_instance_valid(body.target) and body.target.alive():
		var at := _ref(body)
		if walk_due(lk.drive._walk, at, lk.drive._at, now):
			lk.drive._at = at
			wire.send(WORLD, 0x29, [int(lk.drive.id), at.x, at.y, body.plane, 0], now)


func _catch_up(lk, now: float) -> void:
	## run-walk2: a key walk is open and the client walked on since its last 0x3D (the press sends none): the feet are the report plus the
	## direction at 288 u/s for at most 1.8 s, sent as one 0x2C before the attack or cast starts, so the walk-in starts where the client stands.
	## F-7d (rev out-f7s2): the 0x2C hard-sets the client's body (gwca 19:05Z), so a wrong guess is a snap. The march stops where the client's
	## own avoidance halts him: an agent within 85 u, +-60 deg ahead (gwca 16:44Z; blocked in melee he had not moved, and the guess put him 315 u on).
	if lk.walk_t < 0.0 or lk.drive != null:
		return
	var pl = lk.e.agent
	# f7m1: the march replays a path walked up to 1.8 s ago, so an agent there now may have come since (331 u back, twice). Only one that
	# stood at the report and still stands there can have held him.
	var others: Array = lk.walk_stood.filter(func(s): return is_instance_valid(s[0]) and s[0].alive() and _ref(s[0]).distance_to(s[1]) < 10.0).map(func(s): return s[1])
	# f7q1 #6: our melee foes stand anywhere 28-80 u off him, while the client holds them on its ~80 u ring, at a bearing of its own (gwca 20:18Z).
	# rev's engine table (44 places) splits blocked from walking with an 85 u cone OR anyone within 50 u of the report, any direction.
	var f: Vector2 = lk.walk_from
	var held: bool = others.any(func(o): return f.distance_to(o) < 50.0)
	for i in 0 if held else int(lk.walk_speed * minf(now - lk.walk_t, 1.8) / 5.0):  # stops at a gap in the pathing, as the client does
		if not range(1, 7).any(func(k): return pl.walkable(Game.to_world(f.x + lk.walk_dir.x * 5.0 * k, f.y + lk.walk_dir.y * 5.0 * k, 0.0))):
			break  # F-7d loop 6: a gap under 30 u is a sliver of our pathing the client walks through (map146 7348 3693), not his stop
		if others.any(func(o): return f.distance_to(o) < 85.0 and (o - f).dot(lk.walk_dir) > 0.5 * f.distance_to(o)):
			break
		f += lk.walk_dir * 5.0
	var near := []  # rev/rev 20:03-20:17Z: the engine's own view of every agent near the report, for the runs (the logger's is the client's)
	for st in lk.walk_stood:
		var o: Vector2 = st[1] - lk.walk_from
		if o.length() < 150.0:
			var now_at: String = "gone" if not is_instance_valid(st[0]) or not st[0].alive() else ("same" if _ref(st[0]).distance_to(st[1]) < 10.0 else "moved")
			near.append("%d at %.0f u %.0f deg (ahead %.0f, lateral %.0f)%s %s" % [int(agents.get(st[0].get_instance_id(), {}).get("id", -1)) if is_instance_valid(st[0]) else -1,
				o.length(), rad_to_deg(lk.walk_dir.angle_to(o)), o.dot(lk.walk_dir), lk.walk_dir.cross(o), (" on him" if st[2] else "") + (" cone" if o.length() < 85.0 and o.dot(lk.walk_dir) > 0.5 * o.length() else ""), now_at])
	print("opengw bridge: catch-up: marched %.0f u of %.0f owed; within 150 u of the report: %s" % [f.distance_to(lk.walk_from), lk.walk_speed * minf(now - lk.walk_t, 1.8), ", ".join(near) if not near.is_empty() else "none"])
	lk.walk_t = -1.0
	var w := Game.to_world(f.x, f.y, 0.0)
	w.y = pl.global_position.y
	var w0 := Game.to_world(lk.walk_from.x, lk.walk_from.y, 0.0)  # a wall between the report and the estimate (W pinned on it): she stops at the hit, not past it
	w0.y = pl.nearest_walkable(w0).y  # the ray follows the ground at both ends: rising ground is not a wall, a cliff still is
	w.y = pl.nearest_walkable(w).y
	var up := Vector3.UP * Actor.HEIGHT * Content.knob("unit_scale") * 0.7
	var q := PhysicsRayQueryParameters3D.create(w0 + up, w + up, 1 | Game.WALL_LAYER, [pl.get_rid()])
	q.hit_back_faces = false
	var hit: Dictionary = pl.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		w = w0 + (hit.position - (w0 + up)) * 0.9
		w.y = w0.y
	pl.global_position = pl.nearest_walkable(w)
	lk.pat = f if hit.is_empty() else _ref(pl)  # a report on a trapezoid's edge reads off it: the snap is 50 u (run-g1)
	wire.send(WORLD, 0x2C, [int(lk.e.wire_agent), lk.pat.x, lk.pat.y, lk.walk_plane], now)  # run-walk4: 0x2C, not 0x29: no hop back (8 snaps before, 0)


func _onward(lk) -> bool:
	## Whether this load is the same run's next stop: the Reaper's Onward, or (spec) a stage entered from its outpost's portal (the portal's hop keeps no flag; the outpost she last entered says it).
	var stages: Array = Content.value("stages", [])
	var post := Stages.entry(Game.zone, stages)
	return bool(lk.e.state.carry.get("onward", false)) or (post != Game.zone and lk.e.state.last_outpost == post)


func _go(lk, now: float) -> void:
	if lk.drive != null and not driving(lk):  # a mid-map drive ends at a load; a load-time one (its 0x22 named her) stands
		drive_ctl.say("drive: a map load while driving ends it")
		drive_ctl.end(lk, now, false)
	lk.is_ready = true
	var pid := int(lk.e.wire_agent)
	wire.adopt(pid, now)
	if look.owed == lk.e:  # this load's 0x90 chose the row (no --look): the relay had no notes of its body, so it goes now, on the agent the client has
		look.owed = null
		var worn: Array = look.body(look.row(), int(look.cfg.npc), pid)
		for m in worn.slice(1) + worn.slice(0, 1):  # the npc's 0x56 and 0x57, then the 0xAE (F21)
			wire.send(WORLD, m[0], m[1], now)
	var p = lk.e.agent
	var warp := int(lk.e.state.carry.get("warp", 0))  # GG: a /warp's load is a new run (_warp)
	lk.e.state.carry.erase("warp")
	var onward := _onward(lk) and warp == 0  # milestone: the Reaper's Onward is the same run's next stage: level, gold, bar and learned skills go with her
	lk.e.state.carry.erase("onward")
	if not onward:
		lk.e.state.carry["run_seed"] = Game.rng.seed  # CG: the tier pick reads the seed the run began with, not a loop's +1
		var lp := int(lk.e.state.carry.get("loop", 0)) if lk.e.state.carry.has("loop") and warp == 0 else 0
		lk.e.state.carry["loop"] = lp
		lk.e.state.carry["run_at"] = Actor.game_s()
		get_parent().set_meta("loop", lp)
		get_parent().set_meta("run_at", lk.e.state.carry["run_at"])  # g4: the foes module's opening window counts from here
		_gate_stages(lk, now)
		for m in Stages.unbuilt(Content.value("stages", []), Content.value("tiers", [])):
			print("opengw stage: %s is in a tier but has no stage row: the tier rule skips it" % m)
		_kit(lk, now)
	else:
		get_parent().set_meta("loop", int(lk.e.state.carry.get("loop", 0)))
		if lk.e.state.carry.has("run_at"):
			get_parent().set_meta("run_at", float(lk.e.state.carry["run_at"]))
	var w_spd := float(preload("res://mods.gd").weapon_of(lk.e.agent).get("attack_interval_s", cfg.attack_speed))
	wire.send(WORLD, 0x35, [pid, maxf(0.25, w_spd), float(cfg.weapon_modifier)], now)
	lk.pat = _ref(p)
	print("opengw bridge: ready, player agent %d" % pid)
	if lk.e.state.carry.has("won_line"):  # decision 14: Rest's won line, once, now that the hub has her
		_say(String(lk.e.state.carry["won_line"]), now, lk.to())
		_cue("act_won", {zone = String(lk.e.state.carry.get("won_zone", ""))}, now, lk)
		lk.e.state.carry.erase("won_line")
		lk.e.state.carry.erase("won_zone")
	if lk.e.state.carry.has("unlock_line"):  # g9: newly unlocked hero notice on Act clear
		_say(String(lk.e.state.carry["unlock_line"]), now, lk.to())
		_cue("hero_unlocked", {names = String(lk.e.state.carry.get("unlock_names", ""))}, now, lk)
		lk.e.state.carry.erase("unlock_line")
		lk.e.state.carry.erase("unlock_names")
	_say(String(cfg.seed_line).format({seed = Game.rng.seed}), now, lk.to())  # decision 6: the seed at each load, worded to type back (demo.sh's DEMO_SEED is main.gd's --seed)
	if lk == _links()[0] and knob_line() != "":  # K0-2: knobs.cfg is shared by every bundle, so a saved value beats a new bundle's default: the host hears them at each load
		_say(knob_line(), now, lk.to())
	if not is_ready:  # the world goes up with the first player: foes, the ally, chests
		is_ready = true
		world_at = now
		hero_pick.unlock_all(lk, now)  # send 0x74 for all unlocked heroes in outposts so Party Window & Party Widget dropdown list them
		if hero_pick.seat(lk) != "":  # cs/alone (author 11-30): she loads in alone until she takes a hero by its box
			ally.start(lk, now, onward)
		else:
			_alone(lk)
		trainer.spawn(lk, now)
		shrine.spawn(lk, now)
		merchant.spawn(lk, now)
		armory.spawn(lk, now)
		skill_trainer.spawn(lk, now)
		if driving(lk) and ally.actor != null:  # the load's 0x22 named her: the client's moves, clicks and attacks are hers
			drive_ctl.take(lk, ally)  # as at /drive (rev's review: the load-time drive and Onward, leading, missed it)
	for r in lk.e.state.party.filter(func(r): return String(r.get("record", "")).begins_with(Ally.HIRED)):
		_join(lk, r, now, onward)  # an act hop and a /warp keep them (a run's end drops them: _next_loop)
	hero_pick.spawn(lk, now)  # cs/city: each hero this player may take stands in the outpost (once; after the other npcs, whose spots it keeps clear of)
	hero_pick.join(lk, now, onward)  # g4: the heroes picked past the hero seat
	var drive_rec := String(lk.e.state.carry.get("drive_hero", ""))  # g9: Onward leading picked Hero #2
	lk.e.state.carry.erase("drive_hero")
	if drive_rec != "":
		for m in party.filter(func(x): return x.owner == lk and x.is_hero() and String(x.rec.get("record", "")) == drive_rec and is_instance_valid(x.actor)):
			drive_ctl.take(lk, m)
			break
	var spots: Array = Content.value("warp_spots", [])
	if warp > 0 and warp <= spots.size():  # her up too (ally.start): the grant sets her level
		_warp_kit(lk, spots[warp - 1], now)
	quests.sync(lk, now)  # the quests it already holds: an auto task starts before the client is up
	tome_page.closed(lk)  # rev (spec): the client's dialog went with the map
	capture.next_box(lk, now)  # an owed tome's box again: a hop or relog lost it (notes 17:27Z); spec: a REWARD first, then which elite stays (two lasted the zone), then the tome
	_poll(now)


func _alone(lk) -> void:
	## A load with no hero: nothing of the hero seat is left to follow her (a party record or a body an older state carried here), so the engine's party is the wire's.
	if lk.e.state.party.any(func(r): return r.get("record") == ally.cfg.record):
		PartyAI.dismiss(String(ally.cfg.record), lk.e.state)
	for a in get_tree().get_nodes_in_group("party").filter(func(a): return a.get_meta("record", "") == ally.cfg.record):
		a.queue_free()
	print("opengw bridge: player %d loads in alone (no hero taken)" % int(lk.e.wire_player))


func walk_due(st: Dictionary, at: Vector2, last: Vector2, now: float) -> bool:
	## Whether a walker's 0x29 is due: it went move_step from the last spot sent, or it stood still bridge_settle_s short of it (the client keeps it
	## where it last was; milestone). st holds the walker's seen/still clock: a foe's entry, an ally's own dict.
	if not st.has("seen") or at.distance_to(st.seen) > 1.0:  # still walking: the settle clock restarts
		st.seen = at
		st.still = now
	var d := at.distance_to(last)
	return d > float(cfg.move_step) or (d > float(cfg.settle_step) and now - float(st.still) >= Content.knob("bridge_settle_s"))


func _poll(now: float) -> void:
	var up: Array = links.values().filter(func(lk): return lk.is_ready)
	for a in get_tree().get_nodes_in_group("actors"):
		if link_of(a) == null and a.hostile and a.alive() and not agents.has(a.get_instance_id()) and now - world_at >= Content.knob("bridge_foes_after_s"):  # rh5: the client stalled 9 s on a 146 load; the ally and her row go ahead of the foes' flood
			_spawn(a, now)
	for k in agents.keys():
		var e: Dictionary = agents[k]
		if e.dead:
			continue
		if not is_instance_valid(e.actor):
			agents.erase(k)
			continue
		var at := _ref(e.actor)
		var held: bool = now - e.born < Content.knob("bridge_move_hold_s")  # the client may lose a 0x29 this soon after the 0x20 (F11, one run at 2 s)
		var sped := _speed(e, now)  # F-6: its 0x2B goes first, and a 0x29 always follows it (the client's STALE flag, set by each 0x2B, is cleared only by a 0x29)
		if walk_due(e, at, e.at, now) or (e.get("early", false) and not held) or sped:  # F-1: a walk, never a 0x2C (each was a move_step jump on the client)
			var dir: Vector2 = (at - e.at).normalized()
			if wire.send(WORLD, 0x29, [e.id, at.x, at.y, e.actor.plane, 0], now):
				e.at = at
				e.early = held  # a walk inside the hold goes once more after it: a lost one leaves the client a walk behind, not a jump
				if dir != Vector2.ZERO and wire.send(WORLD, 0x25, [e.id, dir.x, dir.y, e.ty], now):  # protocol notes: 551 of 660 0x25 follow an agent's 0x29, the unit vector of its heading
					e.yaw = e.actor.rotation.y
					e.turned = now
		_steer(e, now)
	for m in party:
		m.poll(now)
	pet_wire.poll(now)
	cast.poll(now)
	frost.tick(now)
	effects_poll(now)
	trainer.poll(now)
	hero_pick.poll(now)
	shrine.poll(now)
	merchant.poll(now)
	armory.poll(now)
	skill_trainer.poll(now)
	for g in _gone.duplicate():
		if now >= g[1]:
			wire.send(WORLD, 0x21, [g[0]], now)
			_gone.erase(g)
	for lk in up:
		var p = lk.e.agent
		if lk.drive != null and (not is_instance_valid(lk.drive.actor) or (not lk.drive.actor.alive() and not p._dead)):
			var dnm: String = String(lk.drive.actor.display_name) if is_instance_valid(lk.drive.actor) else "hero"
			drive_ctl.say("drive: %s fell or gone, the player again" % dnm)
			drive_ctl.end(lk, now)
			sync_bar(lk, now)
			notify("ally_fell", {name = dnm, sub = "Back to you"}, "%s fell: back to you" % dnm, now, lk)
		if lk.drive != null:  # the client's body is hers (a load's 0x22 or /drive's) and the player's is a plain agent to it: the client obeys a server walk of it once control is elsewhere (test CW)
			drive_ctl.follow(lk, now)
		if lk.drive != null and lk.drive.actor.get_meta("walked_back", false):  # PC-2: main.gd put HER back inside the right side of a town edge: her body is the client's (0x2C, run-walk4's lever), her flag goes so it walks her no further in
			lk.drive.actor.set_meta("walked_back", false)
			lk.drive.clear_flag(now)  # the client's marker goes; her engine flag comes back at her new spot (F-4: without it she circled again)
			drive_ctl.hold(lk.drive)
			var at := _ref(lk.drive.actor)
			wire.send(WORLD, 0x2C, [int(lk.drive.id), at.x, at.y, lk.drive.actor.plane], now)
		if p.get_meta("walked_back", false):  # main.gd put her back inside the town's edge: the server moves her, the client's body follows
			p.set_meta("walked_back", false)
			lk.pat = _ref(p)
			wire.send(WORLD, 0x29, [int(lk.e.wire_agent), lk.pat.x, lk.pat.y, p.plane, 0], now)
		if p.get_meta("placed", false):  # a dev verb put her elsewhere (devmenu tail/tp): the client's body snaps as at the restart (0x2C), her party beside her
			p.set_meta("placed", false)
			lk.pat = _ref(p)
			if not lk.in_map:
				lk.pending_tp = true
			wire.send(WORLD, 0x2C, [int(lk.e.wire_agent), lk.pat.x, lk.pat.y, int(p.plane)], now)
			for m in party:
				m.restart(lk, now)
		if lk.drive == null and p.attacking and p.foe != null and is_instance_valid(p.foe) and p.foe.alive() and not p._dead:
			if p._target != null:
				# Smooth attack walk-in: send one 0x29 to the stand-off point (re-sent only if target shifts > move_step), avoiding 10 Hz micro-hop loops.
				var pref := _ref(p)
				var fref := _ref(p.foe)
				var reach := float(p.weapon().range_inches)
				var stand: float = float(Content.knob("melee_stand")) if (p._los_blocked or reach <= float(Content.knob("melee_event_reach"))) else maxf(float(Content.knob("melee_stand")), reach - 30.0)
				var delta := pref - fref
				var dist := delta.length()
				var goal: Vector2 = (fref + delta.normalized() * minf(stand, dist)) if dist > 1.0 else fref
				goal = Game.to_ref(p.nearest_walkable(Game.to_world(goal.x, goal.y, 0.0)))
				if (lk.atk_dest == Vector2.INF or goal.distance_to(lk.atk_dest) > float(cfg.move_step)) and goal.distance_to(pref) > float(cfg.settle_step):
					lk.atk_dest = goal
					lk.pat = goal
					wire.send(WORLD, 0x29, [int(lk.e.wire_agent), goal.x, goal.y, p.plane, 0], now)
			elif lk.atk_dest != Vector2.INF:
				var at := _ref(p)
				if at.distance_to(lk.pat) > float(cfg.settle_step):
					lk.pat = at
					wire.send(WORLD, 0x29, [int(lk.e.wire_agent), at.x, at.y, p.plane, 0], now)
				lk.atk_dest = Vector2.INF
		else:
			lk.atk_dest = Vector2.INF
		_poll_autorun(lk, now)
		if lk.fell >= 0.0 and not p._dead:
			_restart(lk, now)
		elif cfg.death_mode == "run":
			if lk.fell >= 0.0:
				_wipe(lk, up, now)
				if lk.wipe < 0.0 and preload("res://party_ai.gd").rescuers(get_tree()).is_empty():
					_shrine_count(lk, now)  # B1-7: she stands but cannot raise him (her signet is spent): the shrine timer runs
		else:
			_shrine_count(lk, now)
	var standing: bool = up.all(func(lk): return not lk.e.agent._dead)
	var quiet: bool = standing and not agents.values().any(func(e): return not e.dead and is_instance_valid(e.actor) and e.actor.alive() and e.actor.hostile and up.any(func(lk): return lk.e.agent.dist(e.actor) < Actor.aggro_range()))
	if quiet:  # milestone: an owed tome's box shows once nothing else is owed and no foe is near (the boss's tome with no REWARD in front of it); the open box (its skill named) is not sent again
		for lk in up:
			if not quests.owing(lk) and not capture.keeping(lk) and lk.e.state.tome_cards.is_empty() and tomes.pending(lk):  # fix: an open tome dialog is not sent again; spec: nor over the keep box
				tomes.box(lk, now)
	var owed_box: bool = up.any(func(lk): return quests.owing(lk) or capture.keeping(lk) or tomes.pending(lk))  # milestone: no box hides another: the REWARD and the boss's tome come first, the hub box after their picks
	var calm: bool = _loop_at == INF and quiet and not owed_box
	_calm = (_calm if _calm >= 0.0 else now) if calm else -1.0
	if calm and now - _calm >= Content.knob("bridge_hub_grace_s"):  # run-m3: a key pressed in the fight's last moment would close a box opened at once
		_loop_at = now  # the fight is over (no live foe in aggro range): the box, and no loop until a pick (lead 11-08: no 6 s window)
		for lk in up:
			if reaper >= 0:  # CG: no Reaper up, no box (the hub ladder is cut: the Reaper after the boss is the way on)
				dialog(lk, speaker(lk), String(cfg.hub.text), _reaper_rows(lk), now)
	for lk in up:
		_progress(lk, now)
		_sync_state(lk, now)


func _regen(p) -> float:
	## 0xA2 43, the energy regen as live sends it: pips x cfg.energy_pip energy a second, over the maximum (protocol notes: 3 pips and 25 -> 0.0396, 2 pips and 20 -> 0.033).
	## A player keeps its pips (armor), any other body (a hero) asks its Skills.
	var pips: float = float(p.energy_pips) if p.get("energy_pips") != null else float(p.get_node("Skills").energy_pips())
	return pips * float(cfg.energy_pip) / maxf(1.0, float(p.max_energy))


func tell_energy(lk, now: float, again := false) -> void:
	## lk: a bar subject (a Link or an Ally: agent_id, body, to, sent_max_energy, sent_regen).
	## milestone, AO: the engine's max energy (0x9F 41) and regen (0xA2 43) as the client counts them, when they differ from what it last heard. The load's notes were read before the kit and
	## the worn armor (20 and 2 pips, then 25 and 3), and live sends them at each load; again: a respawn (protocol notes and 7: the server sets the regen to 0 at the death and sends it again at the
	## resurrect, 0xA2 43 right after the 0xF1 0): the client drops its regen at the death and a client never told it regenerates nothing.
	var p = lk.body()
	var pid: int = lk.agent_id()
	if int(p.max_energy) != lk.sent_max_energy:
		wire.send(lk.to(), 0x9F, [41, pid, int(p.max_energy)], now)
		lk.sent_max_energy = int(p.max_energy)
	if again or absf(_regen(p) - lk.sent_regen) > 0.0001:
		wire.send(lk.to(), 0xA2, [43, pid, _regen(p)], now)
		lk.sent_regen = _regen(p)


func _xp_rec(xp: int, lvl: int, sp := 0, spent := 0) -> Array:
	## The 0xE9 record: the same whole record in the note before the 0x90 (the relay puts it in OT's in-load 0xE9) and in the first progress, so the client sees no change.
	var rec := []
	rec.resize(15)
	rec.fill(0)
	rec[0] = xp
	rec[9] = lvl
	rec[13] = sp - spent  # live at level 2: 1 and 1 (the 0xEE 14 / 13 pairs at the level-up name the same fields); 13 the points left (a trainer's buy spends, 0xEE [13, -1]), 14 those earned
	rec[14] = sp
	rec[10] = 100  # protocol notes: every 0xE9 has 100 here (the 0xEE [10, 0] before an xp gain names the same field)
	return rec


func _progress(lk, now: float) -> void:
	## The player's xp and level as the client counts them (to that player alone; the level and max health every client sees).
	var p = lk.e.agent
	var st = lk.e.state
	var lvl: int = p.level
	if int(st.gold) != lk.sent_gold:  # the character's gold (a hire, a pickup, the run's start_gold) on the item stream its 0x144 opened: OT's is 1 (live's is 2; [2, n] here asserted 'inventory', runs hn1-hn4)
		wire.send(lk.to(), 0x140, [1, int(st.gold)], now)
		lk.sent_gold = int(st.gold)
	tell_energy(lk, now)
	sync_bar(lk, now)
	for m in party.filter(func(m): return m.owner == lk and m.stage >= 3 and is_instance_valid(m.actor)):  # milestone: each hero row's bar and energy, to the player whose panel it is, by the same two functions
		sync_bar(m, now)  # her skillbar first: the client keeps her energy and morale with it (rev: max energy 0 and morale -100 without)
		tell_energy(m, now)
	var size := 1 + party.filter(func(m): return m.owner == lk and m.stage >= 3).size()  # the player, then each member whose party row went out (hero, henchmen)
	if size != lk.sent_party:  # protocol notes: 0xB0 [player, size] then, with the first, 0xB1 [player, leader]; a lone player leads its own party
		wire.send(lk.to(), 0xB0, [lk.to(), size], now)
		if lk.sent_party < 0:
			wire.send(lk.to(), 0xB1, [lk.to(), lk.to()], now)
		lk.sent_party = size
	var sub = lk.drive.actor if lk.drive != null and is_instance_valid(lk.drive.actor) else null  # spec: the xp bar (one record the client keeps, to it alone) is the driven hero's: her own xp (hero_xp), then his again
	var bx: int = int(sub.get_meta("xp", Content.data("progression").levels[clampi(int(sub.level), 1, Content.max_level())].total_xp)) if sub != null else int(st.xp)  # her xp meta's default as heroes.gd's
	var bl: int = int(sub.level) if sub != null else lvl
	var of: int = sub.get_instance_id() if sub != null else 0
	if of != lk.bar_of or bx != lk.bar_xp or bl != lk.bar_level:
		var ee: Dictionary = cfg.xp_0xEE  # protocol notes: 0xEE adds a delta to one 0xE9 field
		if of != lk.bar_of or lk.bar_level < 0 or bl < lk.bar_level or bx < lk.bar_xp:  # the first, a switch, or a step down: the whole record
			wire.send(lk.to(), 0xE9, _xp_rec(bx, bl, p.skill_points_earned(bx), 0 if sub != null else int(st.skill_points_spent)), now)  # rev's spec review: his record keeps the points he spent (hers: none spent)
			wire.send(lk.to(), 0xEF, [255, 255], now)  # live: every 0xE9 (9 of 9, 6 logs) is followed at once by 0xEF [255, 255]; the xp bar came up empty at the hop without it
		else:  # protocol notes: a kill sends [10, 0] then [0, its xp]; a level-up [14, sp], [13, sp], [9, levels]
			wire.send(lk.to(), 0xEE, ee.before_xp, now)
			wire.send(lk.to(), 0xEE, [int(ee.xp), bx - lk.bar_xp], now)
			if bl > lk.bar_level:
				var sp: int = p.skill_points_earned(bx) - p.skill_points_earned(lk.bar_xp)
				for f in ee.skill_points if sp > 0 else []:
					wire.send(lk.to(), 0xEE, [int(f), sp], now)
				wire.send(lk.to(), 0xEE, [int(ee.level), bl - lk.bar_level], now)
		lk.bar_of = of
		lk.bar_xp = bx
		lk.bar_level = bl
	if st.xp != lk.sent_xp or lvl != lk.sent_level:
		var pid := int(lk.e.wire_agent)
		if lvl != lk.sent_level and (lk.sent_level >= 0 or lk.lowered):  # up, or down by _kit (a new run, or an act hop's new node: rr1d's client kept the old max health; a first start's load has them, run ll2): the points, the level and max health
			wire.send(lk.to(), 0x39, [pid, int(Content.data("progression").levels[lvl].attribute_points)], now)
			wire.send(lk.to(), 0x38, [pid, p.points_free(lvl)], now)
			wire.send(WORLD, 0x9F, [37, pid, lvl], now)
			wire.send(WORLD, 0x9F, [42, pid, p.max_health], now)  # the bar's max health follows the level
			lk.sent_hp = p.max_health
			if lk.sent_level >= 0 and lvl > lk.sent_level:
				_cue("level_up", {level = lvl}, now, lk)
		lk.sent_xp = st.xp
		lk.sent_level = lvl
	if lvl >= int(cfg.trainer.get("level", 5)) and not st.trained and int(st.secondary) == 0:
		trainer.offer(lk, now)
	if p.max_health != lk.sent_hp:  # a change of max health without a level (a morale boost from the boss kill, a buff, the kit's armor): the client's bar follows (protocol notes at 1153 s)
		wire.send(WORLD, 0x9F, [42, int(lk.e.wire_agent), p.max_health], now)
		lk.sent_hp = p.max_health


func _rest(lk, now: float) -> void:
	## Decision 14, Rest at the act's boss: the act is won (each player's saved acts_won, the unlock: nothing reads it yet), then the hub; the run is over (no Onward
	## is carried, so the next load starts a new run, as Return's). The won line is carried and said after her arrival in the hub (_go): said here, in the hop's own tick, the client never showed it.
	var end: Dictionary = cfg.hub.reaper.end
	var won := Stages.act(Game.zone, Content.value("stages", []))
	var won_zone := _zone_label()
	var newly_won := []
	for l in _links():
		if not l.e.state.acts_won.has(won):
			l.e.state.acts_won.append(won)
			newly_won.append(l)
	var unlocked: Array = look.roster.heroes.filter(func(r): return String(r.get("unlock_act", "")) == won and not r.has("tbd"))
	print("opengw bridge: the act %s is won (Rest): to %s" % [won, String(end.hub)])
	leave_to.call(String(end.hub))
	lk.e.state.carry["drive"] = false  # after the leave, as Onward's: the zone change makes the carried state anew
	for l in _links():
		l.e.state.carry["won_line"] = String(end.won_line)
		l.e.state.carry["won_zone"] = won_zone
		if l in newly_won and not unlocked.is_empty():
			var unames: Array = unlocked.map(func(r): var s: String = look.name_of(r.id); return s if s != "" else String(r.id))
			l.e.state.carry["unlock_line"] = "Hero unlocked: %s (now in the city: talk to them to have them join)." % ", ".join(unames)
			l.e.state.carry["unlock_names"] = ", ".join(unames)
		l.e.state.carry.erase("loop")
		l.e.state.carry.erase("run_at")


func _next_loop(now: float, keep := false, hired := false) -> void:
	## WV-2: the loop line was said: the foes left are cut down, a new seed draws the next waves (the foes module's spawn again) and each
	## player's restart takes them back to the start. The hero keeps her id (ally.restart). hired: a /warp's, the hired henchmen stay.
	_loop_at = -1.0
	var all := _links()
	for lk in all:
		close_dialog(lk, now)
	for e in agents.values():
		if not e.dead and is_instance_valid(e.actor) and e.actor.alive():
			e.actor.set_meta("revived", true)  # rev: the cut pays no xp, gold, drop or key (actor.gd's and main.gd _drop's no-reward mark)
			e.actor.take_damage(e.actor.max_health, all[0].e.agent)  # the first player's (listed: one killer for the cut)
	Game.rng.seed += 1
	if reaper >= 0:
		wire.send(WORLD, 0x21, [reaper], now)
		reaper = -1
	if tome_page.boss > 0:  # fix/loot: the boss's body goes with the Reaper
		if wire.live.has(tome_page.boss):
			wire.send(WORLD, 0x21, [tome_page.boss], now)
		tome_page.boss = 0
	if not keep:  # keep (decision 14's Again, knob again_keeps): the run goes on, with her party, secondary, level, gold and bar
		for m in party.slice(1).filter(func(m): return not (hired and String(m.rec.get("record", "")).begins_with(Ally.HIRED)) and not m.is_hero()):  # g4: picked heroes stay, as the hero seat does
			m.leave(now)  # GW's henchmen leave with the party; ours with the run (author: hired between zones)
			party.erase(m)
	spell_impacts.clear()
	frost.reset(now)
	for lk in all:
		if not keep:
			if int(lk.e.state.secondary) != 0:
				profession.pick(lk, 0, now)  # decision 13: the secondary is for the run; a new one starts with none
			lk.e.state.trained = false  # a new run: the trainer offers again
			trainer.wants.erase(lk)
			trainer.offered.erase(lk)
			_kit(lk, now)  # author: a new run starts at level 1 with the starter kit (we were wrong: the loop kept level, xp, ranks and bar)
		quests.offer(lk, now)  # the loop closed the box: an owed quest's REWARD again (quest_wire.gd)
		tome_page.closed(lk)  # rev (spec): the loop's load closed the dialog too
		tomes.box(lk, now)  # the loop closed it: an owed tome's box again (notes 17:27Z)
		_restart(lk, now, true)
	if get_parent().has_meta("foes_again"):
		get_parent().get_meta("foes_again").call()


func _kit(lk, now: float) -> void:
	## A run's start (_go, and each _next_loop): level 1 (start_level), no ranks, the starting gold (start_gold), the bar the first start had (the row's), act hops too. author: every run
	## starts so; a death's _restart keeps the climb. The client hears it as a level-up's own messages (_poll) and a rank's 0x3B.
	var p = lk.e.agent
	var st = lk.e.state
	var pid := int(lk.e.wire_agent)
	if p.kit_bar == null:  # the player's, not this node's: an act hop builds a new bridge node (we were wrong: it kept the carried bar); carry takes it through
		p.kit_bar = p.bar.duplicate()
	var kit: Array = p.kit_bar
	if p.kit_learned == null:
		p.kit_learned = st.learned.duplicate()
	var was: Array = st.learned
	st.learned = p.kit_learned + st.learned.filter(func(i): return Content.elite(int(i)) and not p.kit_learned.has(i))  # author: learned skills are per run (hubs-and-heroes.md); what was bought goes, and so do the points spent on it. A captured elite stays: elites unlocked grow across runs (coordinator 01:02Z ruling); it lives in learned until the saves-per-account seam
	st.skill_points_spent = 0
	st.shrine_uses = 0
	st.gold = int(cfg.start_gold)  # author: gold is per run, with level, xp, ranks and the bar (account-wide stays elites and records)
	var St := preload("res://storage.gd")  # author: outpost storage clears, gold and items, at every run start (only elites and records are account-wide)
	if not St.loaded:
		St.load_file()
	if St.gold != 0 or not St.items.is_empty():
		St.gold = 0
		St.items = []
		St.save_file()
	for an in st.attrs.keys().filter(func(a): return int(st.attrs[a]) > 0):
		st.attrs.erase(an)
		wire.send(lk.to(), 0x3B, [pid, preload("res://template.gd").attr_id(an), 0, p.combat_rank(an)], now)
	p.refresh_energy_max()
	lk.lowered = lk.lowered or p.level != int(cfg.start_level)
	p.set_level(int(cfg.start_level))  # author: start at level 1; the bar reads this level, the damage and health have to agree
	var unlearned := was.filter(func(i): return not st.learned.has(i))
	for m in party:
		m.kit(lk, unlearned)  # g6: every hero in the party (seat 0 and picked heroes), and their bars lose what the run unlearned
	var cn = get_parent().get_node_or_null("Chests")
	if cn != null:
		cn.run_start(lk.e)  # B10: the run's bag starts empty (the old run's items leave the client)
	for i in maxi(p.bar.size(), kit.size()):
		var id := int(kit[i]) if i < kit.size() else 0
		if i >= p.bar.size() or int(p.bar[i]) != id:
			set_skill(lk, i, id, now)


func _shrine_count(lk, now: float) -> void:
	if lk.fell >= 0.0 and not lk.counted and now - lk.fell >= Content.knob("death_count_after_s"):  # live: 0x180 2 s after the death, the label then the ms to the resurrect
		var left := int(1000.0 * (Content.knob("shrine_respawn") - Content.knob("death_count_after_s")))
		if left > 0:
			lk.counted = true  # only when the 0x180 goes: a respawn under 2 s sends no stray 0x17E
			var dc: Dictionary = cfg.death_countdown
			wire.send(lk.to(), 0x180, _literal(String(dc.text), 122) + [int(dc.kind), 0, left], now)


func _wipe(lk, up: Array, now: float) -> void:
	## death_mode run (B1-6): a fallen player stays down (main's shrine respawn is off, Game.mission_wipe) until her resurrection stands him up or nobody
	## is left: then one line, the countdown (0x180) 2 s on, and the run ends shrine_respawn s after the wipe by the Return button's own way out.
	if lk.wipe < 0.0:
		if not up.all(func(x): return preload("res://quest.gd").wiped(get_tree(), x.e.agent)):
			return
		lk.wipe = now
		lk.counted = false  # the wipe's own countdown follows a shrine one
		Game.mission_wipe = true  # she fell after him (his shrine timer was running): the run is over, no shrine respawn
		_say(String(cfg.wipe_line), now, lk.to())
		_cue("wipe", {}, now, lk)
	if not lk.counted and now - lk.wipe >= Content.knob("death_count_after_s"):
		var left := int(1000.0 * (Content.knob("shrine_respawn") - Content.knob("death_count_after_s")))
		if left > 0:
			lk.counted = true
			var dc: Dictionary = cfg.death_countdown
			wire.send(lk.to(), 0x180, _literal(String(dc.wipe_text), 122) + [int(dc.kind), 0, left], now)
	if not lk.left and now - lk.wipe >= Content.knob("shrine_respawn"):
		lk.left = true
		lk.e.state.carry.erase("onward")  # a new run: the next load runs _kit
		lk.e.state.carry.erase("loop")
		lk.e.state.carry.erase("run_at")
		_leave("map148")


func _leave(to: String) -> void:
	## The way out of the stage into `to` as a portal into it would (the Reaper's buttons, the wipe): quest.gd's zone verb.
	var p: Array = get_parent()._portals.filter(func(x): return x.to == to)
	var q: Array = get_parent().get_children().filter(func(c): return c.get_script() == preload("res://quest.gd"))
	q[0]._zone(to, [p[0].arrive_xy[0], p[0].arrive_xy[1], p[0].arrive_yaw] if p else null)


func _restart(lk, now: float, gather := false) -> void:
	## The player is on their feet again (main's shrine_respawn knob is the delay). death_mode restart: back at the start, every live foe
	## removed and re-sent whole (new agent ids, never reused); shrine: where main put them. The order is run-d2's.
	var p = lk.e.agent
	lk.fell = -1.0
	lk.wipe = -1.0
	Game.mission_wipe = false
	if lk.counted:  # live: 0x17E right before the spawn set and the 0xF1 0
		lk.counted = false
		wire.send(lk.to(), 0x17E, [], now)
	lk.walk_t = -1.0  # a key walk open at the fall is over
	combat.clear_non_party_shots()
	if cfg.death_mode == "restart":
		p.respawn(p.nearest_walkable(get_parent()._start))
	var at := _ref(p)
	lk.pat = at
	var pid := int(lk.e.wire_agent)
	wire.send(WORLD, 0x2C, [pid, at.x, at.y, int(p.plane)], now)  # before the 0xF1 0, as protocol notes's res (we were wrong: it came last)
	wire.send(WORLD, 0xF1, [pid, 0], now)
	wire.send(WORLD, 0xA2, [34, pid, 1.0], now)
	wire.send(WORLD, 0xA2, [33, pid, 1.0], now)
	tell_energy(lk, now, true)  # live's resurrect: the regen again (AO), from the load's own function
	wire.send(WORLD, 0x26, [pid, int(cfg.agent_kind)], now)  # protocol notes's res: the player's kind back to 5 (we were wrong: none)
	for m in party:
		if gather or cfg.death_mode == "restart":
			m.restart(lk, now)
		elif m != lk.drive and is_instance_valid(m.actor) and not m.actor.alive():
			m.raise(now)  # mid-run revive: never teleport living or driven party members to the revived player


func _zone_label() -> String:
	## This zone's name as the player's client has it (a cue's {zone}), else its id.
	var z: Dictionary = get_parent()._maps.get(Game.zone, {})
	return Content.zone_name(z) if z.has("id") else Game.zone


func _cue(id: String, with: Dictionary, now: float, only = null) -> void:
	## The overlay's event feed: the cues row `id` (constants.json, a cue line of the fork's kit player, {key}s filled from `with`) as a 0x5D alone
	## whose text starts "#kit|", to each player (or `only`) whose overlay said it draws cues (/knob overlay 1). The overlay takes the line away
	## before the client reads it, so no 0x5E follows; a player without the overlay is sent nothing (the line would stay in its chat buffer), its
	## last few held for an overlay that says so later in this load. No row: no cue.
	var row := String(cfg.get("cues", {}).get(id, ""))
	if row == "":
		return
	var vals := {}
	for k in with:
		vals[k] = str(with[k]).replace("|", "/")
	var text := "#kit|" + row.format(vals)
	for l in (_links() if only == null else [only]):
		if l.overlay:
			wire.send(l.to(), 0x5D, _literal(text, 122), now)
		elif l.cues.size() < 8:
			l.cues.append(text)


func notify(cue_id: String, vals: Dictionary, fallback: String, now: float, to_lk = null) -> void:
	## Presentation contract (P0.5): overlay clients receive the #kit| cue without duplicate chat spam,
	## while non-overlay clients receive the fallback chat line via _say().
	var targets: Array = _links() if to_lk == null else [to_lk]
	if targets.is_empty():
		if fallback != "":
			_say(fallback, now, WORLD)
		return
	for l in targets:
		if l.overlay:
			_cue(cue_id, vals, now, l)
		elif fallback != "":
			_say(fallback, now, l.to())


func _sync_state(lk, now: float) -> void:
	## Standing state channel (P0.5): #kit|s|v=1|st=<idx>/<total>|lp=<loops>|pt=<alive>/<total>|g=<gold>|sk=<streak>|p=<0|1>|z=<zone_short>
	## Sent only when lk.overlay is true and the formatted line changed; capped at 113 chars.
	if lk == null or not lk.overlay or lk.e == null or lk.e.state == null:
		return
	var tiers: Array = Content.value("tiers", [])
	var st_idx: int = Stages.tier_of(Game.zone, tiers)
	var st_tot: int = tiers.size()
	var pt_tot := 1
	var pt_alive := 1 if (is_instance_valid(lk.e.agent) and lk.e.agent.alive()) else 0
	for m in party:
		if m.owner == lk and is_instance_valid(m.actor):
			pt_tot += 1
			if m.actor.alive() and not m.down:
				pt_alive += 1
	var sk := int(gauntlet.streak) if (gauntlet.streak > 0 and now - gauntlet.last_kill <= GauntletLoop.STREAK_WINDOW_S) else 0
	var z_short := _zone_label().replace("|", "/").left(28)
	var line := "#kit|s|v=1|st=%d/%d|lp=%d|pt=%d/%d|g=%d|sk=%d|p=%d|z=%s" % [
		st_idx, st_tot, int(loops), pt_alive, pt_tot, int(lk.e.state.gold), sk, 1 if paused else 0, z_short
	]
	if line.length() > 113:
		line = line.left(113)
	if line == lk.sent_state:
		return
	lk.sent_state = line
	wire.send(lk.to(), 0x5D, _literal(line, 122), now)


func _say(text: String, now: float, to := WORLD) -> void:
	## 0x5D then 0x5E on the channel, to every client (or one).
	wire.send(to, 0x5D, _literal(text, 122), now)
	wire.send(to, 0x5E, [int(cfg.clear_speaker), int(cfg.clear_channel)], now)


func dialog(lk, npc: int, body: String, buttons: Array, now: float) -> void:
	## The contract's dialog, to one player: 0x80 the body, 0x81 the speaker shows it, then one 0x7E per {id, text}. A 0x7E before the 0x81 is
	## lost (the quest study, §2.4); the pick comes back as dialog_pick with the button's id.
	lk.box = npc
	wire.send(lk.to(), 0x80, _literal(body, 122), now)
	wire.send(lk.to(), 0x81, [npc], now)
	for b in buttons:
		wire.send(lk.to(), 0x7E, [int(b.get("kind", cfg.dialog_kind))] + _literal(String(b.text), 128) + [int(b.id), 0xFFFFFFFF], now)  # a row's own kind: REWARD is 23 (quest_wire.rewards)


func speaker(lk) -> int:
	## Whose name a box with no giver shows in its title (milestone). Live: every box is spoken by the NPC the player talked to (0x81 [that agent]: the quest giver, then its next box the same one; never a
	## party member), so the boss-end boxes (the quest's REWARD, the tomes, the capture) come from the Reaper standing at the boss's body, as the hub box does; with
	## no NPC up (the first chest's tome, a stage with no Reaper, the pause) the player's own agent speaks, never the hero (milestone round 3). One rule for every box.
	return reaper if reaper >= 0 else int(lk.e.wire_agent)


func close_dialog(lk, now: float) -> void:
	## A bare 0x81 (no 0x80 before it) closes the player's open box (the quest study).
	if lk.box >= 0:
		wire.send(lk.to(), 0x81, [lk.box], now)
		lk.box = -1


func set_skill(lk, slot: int, skill: int, now: float) -> void:
	## A skill onto the player's bar mid-run (the tomes), skill 0 empties the slot: the engine's bar (cast.gd finds a press there)
	## and the client's by 0xD9 (run-tome1: the slot's key then sends the new id).
	bar_base(lk)
	var held := wire.held(int(lk.e.wire_agent), now)  # spec (F32): just after a hand-back the client's bar waits: the engine's takes it now, sync_bar sends it after the hold
	if held and skill != 0 and not lk.sent_learned.has(skill):
		lk.sent_learned.append(skill)  # the caller's 0xDC already taught it (tome, capture): sync_bar sends no second
	if held or wire.send(lk.to(), 0xD9, [int(lk.e.wire_agent), slot, skill, 0], now):  # dropped (F6 slot > 7, an unborn agent): neither bar changes
		if not held:
			bar_told(lk, slot, skill)
		var pl = lk.e.agent
		while pl.bar.size() <= slot:  # a bar shorter than the slot: empty slots up to it, as dev.gd's
			pl.bar.append(0)
		pl.bar[slot] = skill


const BAR_SLOTS := 8  # the client's bar (wire.gd drops a 0xD9 past slot 7)


func bar_base(lk) -> void:
	## What the client has at a load is OT's character row, the run-start bar demo.sh wrote (kit_bar, kit_learned), not the engine's: after a hop that carries the bar (Onward) the difference is sent.
	## A hero row's client has nothing: the bar [], and no learned list (a hero's skills teach the account nothing: no 0xDC).
	if lk.based:
		return
	lk.sent_bar = lk.client_bar()
	lk.sent_learned = lk.client_learned()
	lk.based = true


func bar_told(lk, slot: int, skill: int) -> void:
	## The client has heard slot hold skill (0xD9): _progress sends no second one for it.
	bar_base(lk)
	while lk.sent_bar.size() <= slot:
		lk.sent_bar.append(0)
	lk.sent_bar[slot] = skill


func _bar_edit(lk, h: int, p: PackedByteArray) -> void:
	## B10 O4: the client's 0x5C [agent, slot, skill, u32], 0x5D [agent, count, 8 skills], 0x5E [agent, slot a, slot b, u32, u32]. The client
	## changes its own bar before it sends (0081f980), so what it was told takes the client's view first; then the engine's rules decide (set_slot:
	## an outpost, a learned skill, one elite), and the next sync_bar sends back each slot that differs: a refused edit is undone on the client.
	## spec: a hero's bar (her agent: the client's skills window or hero panel showing hers) goes by the same rules, with her professions; her party record
	## takes the result, so the next stage's body (PartyAI.respawn from the outpost's list) has it.
	var agent := p.decode_u32(2)
	var subj = lk if agent == lk.agent_id() else null
	for m in (party if subj == null else []):
		if m.owner == lk and m.stage >= 3 and m.agent_id() == agent:
			subj = m
	if subj == null:
		return
	var rules = lk.e.agent  # the player's set_slot: the outpost is hers
	var who = null if subj == lk else subj.bar_body()
	var mine: bool = is_instance_valid(rules) and rules.has_method("set_slot") and (who == null or (is_instance_valid(who) and subj.is_hero()))  # a henchman's bar is fixed (author 11 Nov): its edit is only undone
	var pl = rules if who == null else who
	var known = null if who == null or not mine else lk.e.state.learned + who.bar  # her own skills stay hers to put back mid-edit (a swap, a whole bar)
	bar_base(subj)
	if h == 0x5C and p.decode_u32(6) < BAR_SLOTS:
		bar_told(subj, p.decode_u32(6), p.decode_u32(10))
		if mine:
			rules.set_slot(p.decode_u32(6), p.decode_u32(10), who, known)
	elif h == 0x5D:  # a whole bar, slot by slot: a refused skill leaves its slot empty
		var ids: Array = range(mini(p.decode_u32(6), BAR_SLOTS)).map(func(i): return p.decode_u32(10 + 4 * i))
		for i in BAR_SLOTS:
			bar_told(subj, i, int(ids[i]) if i < ids.size() else 0)
		for i in (BAR_SLOTS if mine else 0):  # (set_slot refuses each outside an outpost)
			rules.set_slot(i, 0, who, known)
		for i in (ids.size() if mine else 0):
			rules.set_slot(i, int(ids[i]), who, known)
	elif h == 0x5E:
		var a: int = mini(p.decode_u32(6), BAR_SLOTS - 1)
		var b: int = mini(p.decode_u32(10), BAR_SLOTS - 1)
		var ta := int(subj.sent_bar[a]) if a < subj.sent_bar.size() else 0
		var tb := int(subj.sent_bar[b]) if b < subj.sent_bar.size() else 0
		bar_told(subj, a, tb)
		bar_told(subj, b, ta)
		if mine:
			var ia := int(pl.bar[a]) if a < pl.bar.size() else 0
			var ib := int(pl.bar[b]) if b < pl.bar.size() else 0
			if rules.set_slot(a, ib, who, known):
				rules.set_slot(b, ia, who, known)
	if mine and who != null and rules.outpost and String(who.get_meta("record", "")) != "":
		for r in lk.e.state.party.filter(func(r): return r.get("record", "") == who.get_meta("record", "")):
			r.bar = who.bar.duplicate()
	if mine and who == null and pl.outpost and pl.kit_bar != null:  # G4: the outpost is where the build is made: the edit is the next run's starting bar (_kit), less any skill the run start unlearns (learned per run)
		pl.kit_bar = pl.bar.map(func(i): return int(i) if int(i) == 0 or pl.kit_learned == null or pl.kit_learned.has(int(i)) or Content.elite(int(i)) else 0)

func sync_bar(lk, now: float) -> void:
	## milestone: any change of the engine's bar the client was not sent (a dev set_bar, a direct write) reaches it as a learn tick does: 0xDC for a skill it
	## has not heard of, then 0xD9 [agent, slot, skill, 0] per slot. The paths that send their own (set_skill, a capture, a new secondary) record it in bar_told.
	if wire.held(lk.agent_id(), now):  # spec (F32): just after a hand-back his bar waits a poll or two; it was her skills in his entry and his open K window asserted on the refill
		return
	var p = lk.bar_body()  # PC-3: a driving player's entry shows her bar
	bar_base(lk)
	if not lk.made:  # the client keeps a skillbar per agent and only 0xDA (create 1) makes it: 0xD9 does nothing for an agent without one. OT sends the player's at each load; a hero body has her real bar here, after her 0x20
		var skills: Array = range(BAR_SLOTS).map(func(i): return int(p.bar[i]) if i < p.bar.size() else 0)
		if not wire.send(lk.to(), 0xDA, [lk.agent_id(), BAR_SLOTS] + skills + [BAR_SLOTS] + range(BAR_SLOTS).map(func(_i): return 0) + [1], now):
			return
		lk.sent_bar = skills
		lk.made = true
		wire.send(lk.to(), 0x9C, [lk.agent_id(), 100], now)  # her morale at her spawn (the player's comes in the load's notes): the client shows -100 for an agent never told
	for i in mini(maxi(p.bar.size(), lk.sent_bar.size()), BAR_SLOTS):  # PC-3: past a shorter bar the slot empties (the switch back left her fourth icon)
		var id := int(p.bar[i]) if i < p.bar.size() else 0
		if i < lk.sent_bar.size() and int(lk.sent_bar[i]) == id:
			continue
		if id != 0 and lk.sent_learned != null and not lk.sent_learned.has(id):
			wire.send(lk.to(), 0xDC, [id, int(cfg.tome.count)], now)
			lk.sent_learned.append(id)
		if wire.send(lk.to(), 0xD9, [lk.agent_id(), i, id, 0], now):
			bar_told(lk, i, id)


func _picked(id: int) -> void:
	## The Reaper's buttons (cfg.hub.reaper.buttons): a row with a zone goes there as the portal into it from here would (quest.gd's zone verb; the
	## bridge's exit sends the 0x1A6); zone "" is the next loop here, now. A choice row (Q18, _choice_rows) is Onward into the stage it names. Any other button only closes the picker's box.
	var now := Actor.game_s()
	var picker = _picker
	if _picker != null:
		close_dialog(_picker, now)
	if quests.picked(_picker, id, now):  # a REWARD button: its quest pays (quest_wire.gd)
		return
	if trainer.picked(_picker, id, now):  # a profession of the trainer's box: the secondary is taken (trainer_wire.gd)
		return
	if hero_pick.picked(_picker, id, now):  # g4, cs/city: a standing hero's Join or Leave (hero_pick.gd)
		return
	if shrine.picked(_picker, id, now):  # a shrine's offer: paid (shrine_wire.gd)
		return
	if capture.picked(_picker, id, now):  # a skill of the signet's offer: it is captured (capture_wire.gd)
		return
	var leading := false
	var lead_rec := ""  # g9: record id when leading picked Hero #2
	var chosen := ""  # Q18: the stage of the choice row picked
	for c in (_choice_rows(_picker) if reaper >= 0 and _picker != null else []):
		if id in [int(c.id), int(c.lead)]:
			chosen = String(c.zone)
			leading = id == int(c.lead)  # milestone: Onward, leading her: the same Onward, and the next load names her
		elif id == int(c.lead) + 4:
			var h2: Array = party.filter(func(m): return m.owner == _picker and m.stage > 0 and m.seat > 0 and m.is_hero() and is_instance_valid(m.actor))
			if not h2.is_empty():
				chosen = String(c.zone)
				lead_rec = String(h2[0].rec.get("record", ""))
	if chosen != "":
		id = int(cfg.hub.reaper.buttons[0].id)
	var rev_seat: int = id - int(cfg.hub.reaper.revive.id)
	var rev_m: Array = party.filter(func(m): return m.owner == _picker and m.stage > 0 and m.seat == rev_seat) if reaper >= 0 and _picker != null and rev_seat >= 0 else []
	if not rev_m.is_empty():  # a revive row: paid, then the Reaper's box again
		var why := _revive(_picker, rev_m[0], now)
		dialog(_picker, reaper, why if why != "" else String(cfg.hub.text), _reaper_rows(_picker), now)  # why not: the box's text, to the picker alone
		return
	if reaper >= 0 and picker != null and Stages.boss_zone(Game.zone, Content.value("stages", [])):  # decision 14 / g6: the act's boss is down: Rest ends the act, Onward loops back to Tier 1 at loop + 1
		for b in cfg.hub.reaper.end.buttons.filter(func(b): return int(b.id) == id):
			if b.do == "rest":
				_rest(picker, now)
			elif _loop_at >= 0.0:
				var next_loop := int(picker.e.state.carry.get("loop", get_parent().get_meta("loop", 0))) + 1
				var keeps := int(Content.knob("again_keeps")) == 1
				var first_stage := Stages.first(int(picker.e.state.carry.get("run_seed", Game.rng.seed)), Content.value("stages", []), Content.value("tiers", []))
				if first_stage != "" and first_stage != Game.zone:
					if not keeps:
						_kit(picker, now)
					leave_to.call(first_stage)
					picker.e.state.carry["loop"] = next_loop
					picker.e.state.carry["onward"] = keeps
					picker.e.state.carry["drive"] = false
				else:
					get_parent().set_meta("loop", next_loop)
					picker.e.state.carry["loop"] = next_loop
					_next_loop(now, keeps)
			return
	for r in cfg.hub.reaper.buttons.filter(func(r): return int(r.id) == id):
		var to := String(r.zone)
		if to == "" and int(r.id) == int(cfg.hub.reaper.buttons[0].id):
			to = chosen if chosen != "" else _next_stage(picker)  # Onward: the stage picked (Q18), else the next loop here
		if to == "":
			if _loop_at >= 0.0:
				_next_loop(now)
			return
		if int(r.id) == int(cfg.hub.reaper.buttons[0].id):
			to = Stages.entry(to, Content.value("stages", []))  # spec: a stage with an outpost is entered through it
		leave_to.call(to)
		if int(r.id) == int(cfg.hub.reaper.buttons[0].id):
			picker.e.state.carry["onward"] = true  # the next load keeps the run (bridge _go); Return starts a new one
		picker.e.state.carry["drive"] = leading and int(r.id) == int(cfg.hub.reaper.buttons[0].id)  # milestone: the next load's 0x22 names the hero, or the player again
		if lead_rec != "" and int(r.id) == int(cfg.hub.reaper.buttons[0].id):
			picker.e.state.carry["drive_hero"] = lead_rec


func _gate_stages(lk, now: float) -> void:
	## CG: the table gate at a run's first load, in the game too: a bad stages/tiers row is said loud (error, log, chat) and the run has no Onward.
	lk.e.state.carry.erase("stages_bad")
	if not Content.feature("waves"):
		return
	var bad: Array = Stages.problems(Content.value("stages", []), Content.value("tiers", []), Stages.tables())
	if bad.is_empty():
		return
	lk.e.state.carry["stages_bad"] = true
	for line in bad:
		push_error("opengw stage: refused: " + line)
		print("opengw stage: refused: " + line)
	_say("The stage rows are refused (%d problems, the first: %s): this run has no Onward." % [bad.size(), bad[0]], now, lk.to())


func _next_stage(lk) -> String:
	## CG: the seed's own Onward map (the first choice), one rule over the stages and tiers rows and the run's seed; "" when this is the last stage.
	if lk.e.state.carry.get("stages_bad", false):
		return ""
	return Stages.next(Game.zone, int(lk.e.state.carry.get("run_seed", Game.rng.seed)), Content.value("stages", []), Content.value("tiers", []))


func _choice_rows(lk) -> Array:
	## Q18: the Reaper's stage choice, one row per stage Stages.choices() offers (the run's seed, so a seed gives the same rows): {id (choice.id + its place), lead (lead.id + its place),
	## zone, text (the stage's name from the user's cache, with the stage row's modifier when one is set), lead_text}. [] on the last stage and in a run whose rows are refused.
	if lk.e.state.carry.get("stages_bad", false):
		return []
	var ch: Dictionary = cfg.hub.reaper.choice
	var stages: Array = Content.value("stages", [])
	var out := []
	for z in Stages.choices(Game.zone, int(lk.e.state.carry.get("run_seed", Game.rng.seed)), stages, Content.value("tiers", [])):
		var name: String = Content.zone_name(get_parent()._maps.get(z, {id = z}))
		var mod := Stages.modifier(z, stages)
		var wrap := func(s: String) -> String: return s if mod == "" else String(ch.modifier_text) % [s, mod]
		out.append({id = int(ch.id) + out.size(), lead = int(cfg.hub.reaper.lead.id) + out.size(), zone = z, text = wrap.call(String(ch.text) % name), lead_text = String(ch.lead_text) % [name, "%s"]})
	return out


func _reaper_rows(lk) -> Array:
	## The Reaper's box: a row per stage on offer (Q18; Onward alone on the last stage, the next loop here), Return, and a revive row per member of lk's lying dead (decision 15: dead for the run, the Reaper revives at a high cost)
	var rv: Dictionary = cfg.hub.reaper.revive
	var offer: Array = _choice_rows(lk)
	var named: Array = offer.map(func(c): return {id = c.id, text = c.text}) + cfg.hub.reaper.buttons.filter(func(b): return not ((lk.e.state.carry.get("stages_bad", false) or not offer.is_empty()) and b == cfg.hub.reaper.buttons[0])).map(func(b): return b.merged({text = String(b.text).replace("%s", Content.zone_name(get_parent()._maps.get(String(b.zone), {id = b.zone})))}, true))  # Return to <the city's own name>
	if not offer.is_empty() and not party.is_empty() and party[0].stage > 0 and party[0].owner == lk and party[0].is_hero():  # milestone: the hero seat 0 (her agent id is known before the 0x90); the last stage has no next load to lead from
		named = named + offer.map(func(c): return {id = c.lead, text = String(c.lead_text) % party[0].actor.display_name})
	var h2: Array = party.filter(func(m): return m.owner == lk and m.stage > 0 and m.seat > 0 and m.is_hero() and is_instance_valid(m.actor)) if not offer.is_empty() else []
	if not h2.is_empty():  # g9: also offer leading picked Hero #2
		named = named + offer.map(func(c): return {id = int(c.lead) + 4, text = String(c.lead_text) % h2[0].actor.display_name})
	if Stages.boss_zone(Game.zone, Content.value("stages", [])):  # decision 14: the act's boss zone offers Rest and Again, not Onward and Return
		named = cfg.hub.reaper.end.buttons.map(func(b): return {id = int(b.id), text = String(b.text)})
	return named + party.filter(func(m): return m.owner == lk and m.stage > 0 and is_instance_valid(m.actor) and not m.actor.alive()).map(
		func(m): return {id = int(rv.id) + m.seat, text = String(rv.text) % [m.actor.display_name, _revive_price(lk)]})


func _revive_price(lk) -> int:
	return int(cfg.hub.reaper.revive.base) + int(cfg.hub.reaper.revive.per_level) * int(lk.e.agent.level)


func _revive(lk, m, now: float) -> String:
	## Party member m up again for lk's run gold (_revive_price); "" or why not.
	if m.owner != lk or not is_instance_valid(m.actor) or m.actor.alive():
		return ""
	if int(lk.e.state.gold) < _revive_price(lk):
		return "Not enough gold (%d of %d)" % [lk.e.state.gold, _revive_price(lk)]
	lk.e.state.gold -= _revive_price(lk)
	m.raise(now)
	return ""


func _literal(text: String, n: int) -> Array:
	## A string_16[n] as OT's literal: its length, then 0x108, 0x107, the characters, 0x1, zeros to n. n - 4 characters: F14 wants the length under n.
	var v := [0, 0x108, 0x107] + Array(text.left(n - 4).to_utf32_buffer().to_int32_array()) + [1]
	v[0] = v.size() - 1
	v.resize(n + 1)
	return v.map(func(c): return 0 if c == null else c)


func _ref(a) -> Vector2:
	var r := Game.to_ref(a.global_position)
	return Vector2(clampf(r.x, box.position.x, box.end.x), clampf(r.y, box.position.y, box.end.y))


func _spawn(a, now: float) -> void:
	var rec = Content.data("models").get(String(a.get_meta("model", a.id)))
	if not rec is Dictionary or not rec.has("model"):
		unmodelled += 1
		print("opengw bridge: no model file for %s (%s): removed, or it hits from nowhere" % [a.display_name, a.get_meta("model", a.id)])
		a.queue_free()
		return
	var prof := int(a.get_meta("creature_profession", 0))
	var is_boss: bool = a.has_meta("boss")
	var key := "%d|%d|%d|%d" % [int(rec.model), prof, a.level, 1 if is_boss else 0]
	if not kinds.has(key):
		kinds[key] = _next_npc
		_next_npc += 1
		var nw: Array = name_words("model", int(rec.model))
		if is_boss and nw == cfg.npc_name and cfg.has("boss_name"):
			nw = cfg.boss_name
		var def := npc_def(kinds[key], int(rec.model), prof, a.level, int(cfg.get("foe_npc_flags", 0)), nw)
		if is_boss and cfg.has("boss_scale_token"):
			def[3] = int(cfg.boss_scale_token)  # bosses draw 125% scale so they stand out in a pack
		wire.send(WORLD, 0x56, def, now)
	var id := agent_id()
	var at := _ref(a)
	var yaw: float = a.rotation.y
	var m0 := minf(speed_mult(a), 1.0)  # a 0x20 with f9 above 1 (a foe born to the client mid-boost) asserts the client at the load (moveSpeed <= AGENT_MAX_MOVE_SPEED, agent state); _speed sends the boost, as a 0x27
	var v := _npc_v(id, int(kinds[key]), at, a.plane, yaw, a.run_speed / Game.SCALE, m0, int(cfg.foe_team))  # f8 the base speed, f9 the speed multiplier (protocol notes: f9 takes 0x2B's values, not a scale)
	agents[a.get_instance_id()] = {id = id, actor = a, at = at, born = now, dead = false, home = a.global_position, mult = m0, ty = 1, yaw = yaw, turned = now}
	shots.erase(a.get_instance_id())  # a new agent id owes no landing from the old one
	if wire.send(WORLD, 0x20, v, now):
		wire.send(WORLD, 0x27, [id, a.run_speed / Game.SCALE], now)
		wire.send(WORLD, 0x9F, [42, id, a.max_health], now)
		wire.send(WORLD, 0xF0, [id, 0], now)  # live: every agent gets its initial effects flags; no effect on a new foe
		wire.send(WORLD, 0x35, [id, float(cfg.attack_speed), float(cfg.weapon_modifier)], now)
		combat.prime_shots(id, at, now)


func speed_mult(a) -> float:
	return a.effects.speed_mult() if a.get("effects") != null else 1.0


func _speed(e: Dictionary, now: float) -> bool:
	## Live's 0x2B on a speed change (the multiplier and its type); true: sent. The type is a player's movement key (2-8 strafe/back, 9 no key);
	## an NPC's is always 1, slowed or not (7 protocol notes: 322 of 322), so speed_types is all 1. F-6: the caller sends a 0x29 right after it
	## (each 0x2B sets the client's layer-0 STALE flag, only a 0x29 clears it, and a walk's arrival with it set asserts: agent state, gwca 11-13).
	## fix/cata: a multiplier above 1 asserts the client in a 0x20's f9 and in a 0x2B alike (moveSpeed <= AGENT_MAX_MOVE_SPEED, agent state: every load of
	## stage 3, whose warriors run their patrols under a boost). So the 0x2B carries the slow part alone, at most 1.0, and a boost goes as the agent's
	## base speed, a 0x27 (spawn's own message), with the same 0x29 after it.
	var full := speed_mult(e.actor)
	var up := maxf(full, 1.0)
	var boosted := false
	if not is_equal_approx(up, float(e.get("boost", 1.0))) and wire.send(WORLD, 0x27, [e.id, e.actor.run_speed / Game.SCALE * up], now):
		e.boost = up
		boosted = true
	var m := minf(full, 1.0)
	if is_equal_approx(m, e.mult):
		return boosted
	var ty: Dictionary = cfg.speed_types
	var t := int(ty.normal if m >= 1.0 else (ty.cripple if absf(m - 0.66) < 0.01 else ty.slow))
	if not wire.send(WORLD, 0x2B, [e.id, m, t], now):
		return boosted
	e.mult = m
	e.ty = t  # protocol notes: a 0x25's last byte is the agent's current 0x2B type (the same value in 551 + 109 of 660)
	return true


func _steer(e: Dictionary, now: float) -> void:
	## Live's 0x25 on a turn (log 7: x551 of 660 with byte 1).
	var a = e.actor
	var yaw: float = a.rotation.y
	if absf(angle_difference(yaw, e.yaw)) >= float(cfg.turn_step) and now - e.turned >= Content.knob("bridge_poll_s"):
		if wire.send(WORLD, 0x25, [e.id, cos(yaw), sin(yaw), e.ty], now):
			e.yaw = yaw
			e.turned = now


func effect_started(who, skill: int, now: float) -> void:
	fx.effect_started(who, skill, now)


func _damage_cause(a: int, target := -1) -> int:
	return combat.damage_cause(a, target)


func effects_poll(now: float) -> void:
	combat.poll_impacts(now)
	fx.effects_poll(now)


func _hexed(a) -> bool:
	return fx._hexed(a)


func effect_ended(who, skill: int, now: float) -> void:
	fx.effect_ended(who, skill, now)


func effect_renewed(who, skill: int, left: float, now: float) -> void:
	fx.effect_renewed(who, skill, left, now)


func _npc_v(id: int, npc: int, at: Vector2, plane: int, yaw: float, speed: float, mult: float, team: int) -> Array:
	## An npc's 0x20: foe_kind, foe_flags and the team every live foe's (F62); a neutral npc differs by its team alone (protocol notes)
	return [id, 0x20000000 | npc, int(cfg.class), int(cfg.foe_kind), at.x, at.y, plane, cos(yaw), sin(yaw), 1,
		speed, mult, int(cfg.foe_flags), team, 0, 0, 0, 0, 0, 0.0, 0.0, INF, INF, 0, 0, INF, INF, 0]


func _exit_npc(boss, now: float) -> void:
	## The exit at the boss's body (author: "reaper is a good idea"), to the world: its body (cfg.hub.reaper's npc wearing a roster row's look), then its 0x20.
	var r: Dictionary = cfg.hub.reaper
	var row: Array = Content.value("roster", {}).get("heroes", []).filter(func(h): return h.id == r.body)
	var body: Array = look.body(row[0], int(r.npc), 0, r.name) if row else []
	if body.is_empty():
		return
	reaper = agent_id()
	for b in body.slice(1):
		wire.send(WORLD, b[0], b[1], now)
	wire.send(WORLD, 0x20, _npc_v(reaper, int(r.npc), _ref(boss), boss.plane, boss.rotation.y, 0.0, 1.0, int(r.team)), now)


func sync_attack_speed(who, now: float) -> void:
	combat.sync_attack_speed(who, now)


func _tap(name: String, who, data: Dictionary) -> void:
	if not is_ready or who == null or not is_instance_valid(who):
		return
	var now := Actor.game_s()
	match name:
		"quest_active":  # quest.gd's accept: into that player's quest log
			quests.accepted(link_of(who), String(data.id), now)
		"quest_step":  # quest.gd's next objective: the log's objective and marker (quest_wire.gd)
			quests.stepped(link_of(who), String(data.id), now)
		"effect_start":  # protocol notes: 0x42 [agent, skill, 0, the agent's effect number, seconds as a float's bits]; its end is 0x44 [agent, that number]
			effect_started(who, int(data.skill_id), now)
		"effect_end":
			effect_ended(who, int(data.skill_id), now)
		"cast_start":
			cast.started(who, data, now)
		"cast_finish":
			cast.finished(who, data, now)
		"cast_interrupt":
			cast.interrupted(who, data, now)
		"attack_blocked", "attack_miss":
			combat.attack_blocked_or_miss(name, who, data, now)
		"attack_hit":
			combat.attack_hit(who, data, now)
		"swing_start":  # a ranged swing: the client times the release, so 0xA0 [4] then 0xA4 go together (run-a1)
			combat.swing_start(who, data, now)
		"message":  # a quest just done (quest.gd says its done text): the text in a box with one close button
			var lk = link_of(who)  # the player whose quest it is
			if lk != null and str(data.get("title", "")) == "Signet of Capture" and data.has("choices"):  # milestone: the signet's offer
				capture.offer(lk, data, now)
				return
			if lk != null and not data.has("slot") and String(data.get("text", "")) != "":  # milestone: a player's say() (the portal block "The foes here are still alive", a full bag, a party too large): a chat line to that player alone; the death countdown and the boxes carry a slot
				_say(String(data.text), now, lk.to())
				return
			var done: Array = lk.e.state.quests.keys().filter(func(k): return lk.e.state.quests[k].state in ["done", "turn_in"] and not lk.done.has(k)) if lk != null else []
			if str(data.get("slot")) == "dialogue" and not done.is_empty():
				lk.done.append_array(done.filter(func(k): return lk.e.state.quests[k].state == "done"))  # an owed one's box comes again till its pick
				var pay: Array = quests.rewards(lk, done)  # an owed quest's REWARD (quest_wire.gd), else the close button
				dialog(lk, speaker(lk), String(data.text), pay if not pay.is_empty() else [cfg.hub.close], now)
		"energy_gain":
			combat.energy_gain(who, data, now)
		"energy_loss":
			combat.energy_loss(who, data, now)
		"hp":
			combat.hp_changed(who, data, now)
		"death":
			if pet_wire.on_death(who, now):
				return
			var id := _id(who)
			if id < 0:
				return
			wire.send(WORLD, 0xF1, [id, 16], now)
			if member_of(who) == null and link_of(who) == null:  # a foe: protocol notes and 3 send 0x26 [foe, 8] with every kill's 0xF1 16 (its 0x20 kind, 9 alive; we were wrong)
				wire.send(WORLD, 0x26, [id, int(cfg.dead_kind)], now)
				gauntlet.on_foe_death(who, now)
				frost.on_foe_death(now)
			if member_of(who) != null:
				member_of(who).down = true
				for dl in _links().filter(func(x): return x.drive == member_of(who)):  # Q15/Q2: a driven member who dies gives the control back to her player's own body (rev run D: his client stayed on her dead body)
					drive_ctl.say("drive: %s fell while driven, player %d again" % [who.display_name, dl.to()])
					dl.e.state.carry["drive"] = false  # the next load names the player
					drive_ctl.end(dl, now)
					sync_bar(dl, now)
				if member_of(who).owner != null:
					notify("ally_fell", {name = String(who.display_name), sub = "Fallen in battle"}, "%s has fallen." % who.display_name, now, member_of(who).owner)  # B1-7: the owner hears it
				return
			if link_of(who) != null:  # protocol notes's death: 0x2D [p] and 0x26 [p, 4] (its kind 5 less one, as a foe's 9 to 8) with the 0xF1 16 (we were wrong: 0xF1 alone)
				wire.send(WORLD, 0x2D, [id], now)
				wire.send(WORLD, 0x26, [id, int(cfg.player_dead_kind)], now)
				link_of(who).fell = now
				link_of(who).counted = false
				Game.mission_wipe = cfg.death_mode == "run" and preload("res://quest.gd").wiped(get_tree(), who)  # B1-6: main's shrine respawn is off in a run once nobody stands; B1-7: while she stands, main waits for her resurrection or starts the shrine timer when her skill is spent
			elif who.has_meta("boss") and not who.has_meta("revived"):  # rev: a /warp's cut (revived: no reward) is no boss kill
				var wl := Content.feature("waves")  # WV-2: with module waves the boss down is a loop done; INF: the hub box is due (_poll)
				loops += 1
				_say((String(cfg.loop_line) % loops) if wl else String(cfg.clear_line), now)  # the boss is down: the clear line
				_cue("loop" if wl else "clear", {loops = loops, zone = _zone_label()}, now)
				tome_page.boss = id  # fix/loot: the capture dialog's boss row names him, not the player (tome_page.gd boss_row)
				for lk in _links():  # milestone (decision 10): the boss drops a tome, owed to each player; its box comes with the next load (the Reaper's box is the one open now). milestone (author 11-08): the boss drops an ELITE tome of HER professions instead (boss 0, boss_elite 1): learned at once
					tomes.boss_elite(lk, now)  # B13: the stage-end tome and the boss's one elite tome: owed now, their dialogs with the next load
				_loop_at = INF if wl else -1.0
				if wl:
					_exit_npc(who, now)
			if link_of(who) == null:  # 0x2D on the player shows nothing (run-d2): the restart (T5) is server-driven
				agents[who.get_instance_id()].dead = true
				if tome_page.boss != id:  # fix/loot: the fallen boss's body stays, as the Reaper by it does, till the next loop: its capture boxes' boss row names it (tome_page.gd boss_row)
					_gone.append([id, now + Content.knob("bridge_despawn_after_s")])
