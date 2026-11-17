extends RefCounted
## Bridge shrine wire (G9, author 8 Nov: "Boss event = kneel at a shrine of Grenth. /kneel works and the shrine is interactive"): a stage whose row has a shrine keeps
## its boss group back (the foes module's Event, main's boss_event) and a shrine stands by the boss spot: a bridge-only npc, the trainer's form (a roster row's body, a
## 0x20). A double click on it (0x39, GWCA GoNPC, the trainer's path) or the kneel emote within its range starts the event, once per stage: the waves, then the boss
## group; the boss's kill brings the Reaper as before. The row is cfg.shrine.
## G5/G6 (author 8 Nov, roguelite-gaps 5 and 6): the same npc and path for a stage's other shrines, one cfg.shrine.rows row each with a kind. chance: pay gold (the price rises with
## each use this run), one roll gives a tome, a rune or nothing (drops.gd shrine). blood: Death Penalty for a tome, refused at the cap. A click opens the kind's offer box, its
## button or a kneel takes it. They stand by the generator's other spots (the Event's spots), in row order.

const Game := preload("res://game.gd")
const Content := preload("res://content.gd")
const Drops := preload("res://drops.gd")
const ZoneTriggers := preload("res://zone_triggers.gd")

var n  # the bridge node
var id := -1  # the boss shrine's agent; < 0: none up
var at := Vector2.ZERO  # where it stands (game ground)
var ups: Array = []  # every shrine standing: {row, id, at}
var zones := ZoneTriggers.new()  # circle trigger volume per live shrine (id -> u)
var ev = null  # the Event they stand for
var wants := {}  # Link -> the shrine agent its 0x39 named: the client is still walking up to it
var knelt := {}  # Link -> the shrine agent this kneel was taken at (one kneel, one use)


func _init(node) -> void:
	n = node


func event():
	var m = n.get_parent()
	var e = m.get_meta("boss_event") if m.has_meta("boss_event") else null
	return e if e != null and is_instance_valid(e) else null


func spawn(lk, now: float) -> void:
	## The npcs, to the world, once per event: a row's body, then its 0x20 at its point. A new loop's event (other spots): the old npcs go first.
	var e = event()
	if e != ev and not ups.is_empty():
		for u in ups:
			n.wire.send(n.WORLD, 0x21, [u.id], now)
		ups.clear()
		zones.clear()
		id = -1
		at = Vector2.ZERO
		wants.clear()
		knelt.clear()
	ev = e
	if e == null or not ups.is_empty():
		return
	var t: Dictionary = n.cfg.shrine
	var hero: Array = Content.value("roster", {}).get("heroes", []).filter(func(h): return h.id == t.body)
	var k := 0  # the generator's other spots, in row order
	for row in t.rows:
		if row.kind != "boss" and k >= e.spots.size():
			continue
		var p: Vector2 = e.shrine
		if row.kind != "boss":
			p = Game.to_ref(e.spots[k])
			k += 1
		var body: Array = n.look.body(hero[0], int(row.npc), 0, row.name) if hero else []
		if body.is_empty():
			continue
		var u := {row = row, id = n.agent_id(), at = p}
		for b in body.slice(1):
			n.wire.send(n.WORLD, b[0], b[1], now)
		n.wire.send(n.WORLD, 0x20, n._npc_v(u.id, int(row.npc), p, lk.e.agent.plane, PI, 0.0, 1.0, int(t.team)), now)
		ups.append(u)
		zones.add_circle(u.id, p, float(t.range), "shrine", u)
		if row.kind == "boss":
			id = u.id
			at = p


func near(lk, u = null) -> bool:
	if u == null and id < 0:
		return false
	var body = lk.ctrl_body()
	if body == null or not is_instance_valid(body):
		return false
	var pos: Vector2 = Game.to_ref(body.global_position)
	var vid: int = id if u == null else int(u.id)
	if zones.has(vid):
		return zones.contains(vid, pos)
	return pos.distance_to(at if u == null else u.at) <= float(n.cfg.shrine.range)


func talk(lk, agent: int, now: float) -> void:
	## The client's 0x39 on a shrine: its use when the player stands by it, else when the client's walk gets there (poll).
	if not ups.any(func(u): return u.id == agent):
		return
	wants[lk] = agent
	poll(now)


func poll(now: float) -> void:
	var up: Array = n._links().filter(func(lk): return lk.is_ready and is_instance_valid(lk.e.agent) and is_instance_valid(lk.ctrl_body()))
	if event() != ev and not up.is_empty():
		spawn(up[0], now)
	for lk in up:
		if String(lk.e.agent.get("emote")) != "kneel":
			knelt.erase(lk)
	var on_near := func(vol: Dictionary, lk) -> void:
		var u: Dictionary = vol.meta
		if wants.get(lk, -1) == u.id:
			wants.erase(lk)
			if lk.autorun.get("kind") == "npc" and int(lk.autorun.get("id", -1)) == u.id:
				n._stop_autorun(lk)
			use(lk, u, now, false)
		elif String(lk.e.agent.get("emote")) == "kneel" and knelt.get(lk, -1) != u.id:
			knelt[lk] = u.id
			use(lk, u, now, true)
	zones.poll(up, func(lk): return Game.to_ref(lk.ctrl_body().global_position), {on_enter = on_near, on_stay = on_near}, "shrine")


func use(lk, u: Dictionary, now: float, kneeling: bool) -> void:
	## A click or a kneel at shrine u. boss: the event. The others: a kneel takes the offer at once, a click opens its box (one button: base + the row's place).
	var row: Dictionary = u.row
	if row.kind == "boss":
		start(now)
	elif kneeling:
		act(lk, row, now)
	else:
		var v: int = price(lk, row) if row.kind == "chance" else int(row.dp)
		n.dialog(lk, u.id, String(row.text) % v, [{id = int(n.cfg.shrine.base) + n.cfg.shrine.rows.find(row), text = String(row.button) % v if row.kind == "chance" else String(row.button)}], now)


func picked(lk, button: int, now: float) -> bool:
	## The offer box's button: the offer is taken while she still stands by that shrine. False: not a shrine's button.
	var i: int = button - int(n.cfg.shrine.base)
	var rows: Array = n.cfg.shrine.rows
	if lk == null or i < 0 or i >= rows.size() or rows[i].kind == "boss":
		return false
	if ups.any(func(u): return u.row == rows[i] and near(lk, u)):
		act(lk, rows[i], now)
	return true


func price(lk, row: Dictionary) -> int:
	return int(row.price) + int(row.rise) * int(lk.e.state.shrine_uses)


func act(lk, row: Dictionary, now: float) -> void:
	## chance (G5): the price in gold, then one roll: a tome (the tome path's), a rune (the drop path's, to the ground by her) or nothing. blood (G6): row.dp percent of Death
	## Penalty (body.gd set_dp, the knob's cap) for a tome; at the cap it refuses.
	var st = lk.e.state
	var pl = lk.e.agent
	if row.kind == "chance":
		var cost := price(lk, row)
		if int(st.gold) < cost:
			n._say(String(row.poor) % [int(st.gold), cost], now, lk.to())
			return
		st.gold -= cost
		st.shrine_uses += 1
		var got: Array = Drops.shrine(Game.roll(), float(row.tome), float(row.rune))
		print("opengw bridge: shrine of chance, player %d: %d gold, use %d: %s" % [int(lk.e.wire_player), cost, int(st.shrine_uses), "nothing" if got.is_empty() else String(got[0])])
		if got.is_empty():
			n._say(String(row.got_none), now, lk.to())
		elif String(got[0]) == "tome":
			n._say(String(row.got_tome), now, lk.to())
			n.tomes.give(lk, now)
		else:
			var mark := Node3D.new()  # the drop path's source: where she stands, the drop hers
			mark.name = "Shrine"
			n.get_parent().add_child(mark)
			mark.global_position = pl.global_position
			mark.set_meta("earner", pl)
			n.get_parent().drop_items(mark, [got])
			mark.queue_free()
			n._say(String(row.got_rune), now, lk.to())
	elif row.kind == "blood":
		var cap := int(Content.knob("death_penalty_cap"))
		if int(pl.vit.dp) >= cap:
			n._say(String(row.full), now, lk.to())
			return
		pl.set_dp(int(pl.vit.dp) + int(row.dp), "shrine of blood")
		print("opengw bridge: shrine of blood, player %d: death penalty %d%%" % [int(lk.e.wire_player), int(pl.vit.dp)])
		n._say(String(row.took), now, lk.to())
		n.tomes.give(lk, now)


func start(now: float) -> void:
	## The event, once per stage (Event.start refuses a second one): its line to every player.
	if ev != null and ev.start():
		n._say(String(n.cfg.shrine.rows.filter(func(r): return r.kind == "boss")[0].line), now)
