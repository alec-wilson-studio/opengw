extends RefCounted
## Module chests: every send of the chest path (jobs/wave-l-chests-wire.md, ledger F22-F27). A chest is a gadget as protocol notes's: one 0x107 for its row,
## a class-2 0x20 per chest, 0x115 states; it stays when opened. Nothing leaves until the bridge is ready.

const Actor := preload("res://actor.gd")
const Game := preload("res://game.gd")

var bridge  # the bridge node, or null (no bridge: no sends)
var rows: Dictionary  # items.json id -> {file, type, model, flags, tint}
var next_agent := 0
var ground: Array  # a ground item's 0x20 kind and field 10 (protocol notes, 3: kind 0, 0x34000000)
const OWNER_TIME := 1142292480  # 0x135's last field in protocol notes: 608.0 as a float
var gadget: Dictionary  # the chest's 0x107 row and its 0x20 kind and field 10 (protocol notes)
var named := true  # g4: a gadget row's name goes in its 0x107 (cfg.names.on); false: npc_name


func _init(b, weapons: Dictionary, first_agent: int, ground_0x20: Array, chest_gadget: Dictionary) -> void:
	bridge = b
	ground = ground_0x20
	gadget = chest_gadget
	rows = weapons
	next_agent = first_agent


func up() -> bool:
	return bridge != null and bridge.is_ready


func _send(h: int, v: Array, to := 0) -> bool:
	## to: 0 the world (chests and ground items every client sees), else one OT player id (wire.gd)
	return bridge.wire.send(to, h, v, Actor.game_s())


func _item(wid: int, r: Dictionary, owner, count := 1, name := "", val_override := -1, mods_override: Array = [], flags_override := -1) -> bool:
	## An item the client has not heard of: its 0x161, then 0x135 [item, owner, 608.0f] (protocol notes: 13 of 13 drops, right after the 0x161; the owner is the earning player's agent).
	## name: its shown name, sent (n_name and 64 words, a literal) when the row is named (cfg.loot_wire.named); else n_name 0.
	var z := range(64).map(func(_i): return 0)
	var mods: Array = mods_override.slice(0, 64) if not mods_override.is_empty() else r.get("mods", [])  # spec: the row's modifiers (a kit's tool: the client asserts on its use without one)
	var nm: Array = bridge._literal(name, 64) if r.get("named", false) and name != "" else [0] + z
	var val: int = val_override if val_override >= 0 else int(r.get("value", 0))
	var fl: int = flags_override if flags_override >= 0 else int(r.flags)
	if not _send(0x161, [wid, r.file, r.type, r.tint, 0, int(r.get("materials", 0)), int(r.get("unk1", 0)), fl, val, r.model, count] + nm + [mods.size()] + mods + z.slice(mods.size())):
		return false
	if owner != null and int(owner.wire_agent) > 0:  # owner: the Players entry the drop is for
		_send(0x135, [wid, int(owner.wire_agent), OWNER_TIME])
	if int(r.get("mark", 2)) > 0:
		_send(0x15A, [wid, int(r.get("mark", 2))])  # protocol notes: [item, 1 or 2] after the 0x135; weapons are 2 (the 0x161 types 5, 13, 16); a row with mark 0 has none
	return true


static func plane_of(at: Vector3) -> int:
	## The 0x20's plane (GW: the agent's pathing plane, as ally.gd sends the actor's): the nav plane under the spot, 0 without a mesh.
	return Game.nav.plane_at(at) if Game.nav != null else 0


func _agent_id() -> int:
	## Allocates a fresh gadget/drop agent id, never colliding with any id already sent on the bridge wire (F1).
	while bridge != null and bridge.wire.ever.has(next_agent):
		next_agent += 1
	var id := next_agent
	next_agent += 1
	return id


func spawn_ground(item: String, at: Vector3, wid: int, owner = null, plane := -1, name := "", val_override := -1, mods_override: Array = [], flags_override := -1) -> int:
	## A ground item (wid: its item id): the 0x161 once, then a type-4 0x20 with the id in the model field. The agent id, 0 when either was dropped.
	## plane: a foe's own (exact where floors overlap); -1 the nav plane under the spot.
	if not up() or not rows.has(item):
		return 0
	var r: Dictionary = rows[item]
	if not bridge.wire.items.has(wid) and not _item(wid, r, owner, 1, name, val_override, mods_override, flags_override):
		return 0
	var id := _agent_id()
	var q := Game.to_ref(at)
	return id if _send(0x20, [id, wid, 4, int(ground[0]), q.x, q.y, plane if plane >= 0 else plane_of(at), 1.0, 0.0, 1, 0.0, 1.0, int(ground[1]), 0, 0, 0, 0, 0, 0, 0.0, 0.0, INF, INF, 0, 0, INF, INF, 0]) else 0


func spawn_gadget(at: Vector3, row := {}) -> int:
	## A chest (row: another gadget's, a barrel's; default the chest's): its row's 0x107 once (index, file, flags, scale, a coded name), then a class-2 0x20 with the index as its model, then 0x115 [agent, closed].
	if not up():
		return 0
	var g: Dictionary = row if not row.is_empty() else gadget
	var nm: Array = bridge.name_words("gadget", int(g.file), String(g.get("name", "")) if named else "")  # g3: the file's words (bridge name_words); g4: else the row's name; else npc_name
	if not bridge.wire.gadgets.has(int(g.index)) and not _send(0x107, [int(g.index), int(g.file), int(g.flags), int(g.scale), nm.size()] + nm + range(32 - nm.size()).map(func(_i): return 0)):
		return 0
	var id := _agent_id()
	var q := Game.to_ref(at)
	if not _send(0x20, [id, int(g.index), 2, int(g.kind), q.x, q.y, plane_of(at), 1.0, 0.0, 1, 0.0, 1.0, int(g.field10), 0, 0, 0, 0, 0, 0, 0.0, 0.0, INF, INF, 0, 0, INF, INF, 0]):
		return 0
	state(id, int(g.states[0]))
	return id


func state(agent: int, s: int) -> void:
	if up() and agent > 0:
		_send(0x115, [agent, s])


func drop(item: String, at: Vector3, wid: int, chest: int, owner = null, opens := true, states := [], name := "", val_override := -1, mods_override: Array = [], flags_override := -1) -> int:
	## A chest's drop (protocol notes): the 0x161, 0x168 [item agent, chest], the item's 0x20, then its open states (states: its gadget row's, default the chest's;
	## opens false: a second drop of one opening, sent already). The chest stays.
	if not up() or not rows.has(item) or chest <= 0:
		return 0
	var r: Dictionary = rows[item]
	if not bridge.wire.items.has(wid) and not _item(wid, r, owner, 1, name, val_override, mods_override, flags_override):
		return 0
	var id := next_agent
	if not _send(0x168, [id, chest]):
		return 0
	var got := spawn_ground(item, at, wid)
	if opens:
		for s in (states if not states.is_empty() else gadget.states).slice(1):
			state(chest, int(s))
	return got


func remove(agent: int) -> void:
	if up() and agent > 0:
		_send(0x21, [agent])


func to_bag(wid: int, agent: int, e) -> void:
	## A pick: 0x159 [item, picker], the bag gets the item, then the ground agent goes (protocol notes, 3: 0x159, 0x13E, 0x21; the relay picks bag and slot).
	if up() and agent > 0:
		_send(0x159, [wid, int(e.wire_agent)], e.wire_player)  # the picker's (e: its Players entry): F66 drops a bag move with no owner
		_send(0x13E, [1, wid, 0, 0], e.wire_player)
		remove(agent)


func used(wid: int, e) -> void:
	## A used-up item leaves its owner's bag: 0x14D [stream, item] to that player alone (the relay clears the slot).
	if up():
		_send(0x14D, [1, wid], e.wire_player)


func upgrade_session(target: int, occupied: bool, e) -> void:
	## B9 (GUESS rows, reference only): the answer to the client's 0x80, to that player alone: 0x169 [0, item] asks to confirm when the piece already
	## carries an upgrade, else 0x16A [session 1, item, no ids] (salvage's 0x163 shape) opens; the client then sends its 0x7F by itself.
	if up():
		if occupied:
			_send(0x169, [0, target], e.wire_player)
		else:
			_send(0x16A, [1, target, 0, 0, 0, 0], e.wire_player)


func salvage(h: int, v: Array, e) -> void:
	## spec (GUESS rows, the fork's msgdefs only): the salvage session, to that player alone: 0x163 [session, item, count, 3 ids] opens, 0x164
	## cancels, 0x165 is done, 0x166 a success, 0x167 [u8] (1: the item is kept).
	if up():
		_send(h, v, e.wire_player)


func upgrade_end(e) -> void:
	## B9 (GUESS, by its place beside salvage's session end): 0x16B ends the upgrade session.
	if up():
		_send(0x16B, [], e.wire_player)


func show(wid: int, item: String, count := 1, name := "", val_override := -1, mods_override: Array = [], flags_override := -1) -> bool:
	## B10 O2: an item the client has not heard of, by its row, with no owner (a shelf item, a bought one): its 0x161.
	return up() and rows.has(item) and _item(wid, rows[item], null, count, name, val_override, mods_override, flags_override)  # spec: count, a stack's quantity (a material)


func bag_one(wid: int, e) -> bool:
	## B10 O2: an item into the player's bag: 0x13E [stream, item, 0, 0], the relay fills bag and slot.
	return up() and _send(0x13E, [1, wid, 0, 0], e.wire_player)
