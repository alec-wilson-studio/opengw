extends RefCounted
## Bridge quest wire (quest-log Step A): a held quest into its player's quest log as protocol notes-6's accept, 0x49 then 0x4C x2, each to that
## player alone. Layouts: OT's msgdefs (73, 76) read as GWCA's GW::Quest (quest_id, marker, map_to, log_state, location, name, npc, map_from;
## description, objectives). Only rows with a wire_id go out. A string_16[8] holds 4 characters as a literal (F14: its length under 8; bridge _literal).
## Step B: such a quest waits after its last objective (quest.gd's hold); the done box's REWARD button pays it with protocol notes's tick.
## milestone (protocol notes, report #8): a load sends 0x50 per held quest, then the tracked quest's 0x54, 0x4C, 0x51 and each marker of this map's 0x53,
## 0x4C x2; an objective step sends 0x54, 0x4C, 0x51. Layouts: OT msgdefs 80, 81, 83, 84.

const Actor := preload("res://actor.gd")
const Game := preload("res://game.gd")

var n  # the bridge node
static var marks := {}  # "<entry id>:<quest id>" -> [x, y, map] of the marker its 0x49 set (a hop's new bridge node keeps them; the bridge's _exit_tree clears them when the scene ends without a zone change)


func _init(node) -> void:
	n = node


func _node():
	## quest.gd's node beside the bridge, null with none.
	var q: Array = n.get_parent().get_children().filter(func(c): return c.get_script() == preload("res://quest.gd"))
	return q[0] if not q.is_empty() else null


func _quests() -> Array:
	return _node().quests if _node() != null else []


func sync(lk, now: float) -> void:
	## At ready: every quest the player already holds (an auto task starts before the client is up). One this client never had goes out as the
	## accept's 0x49 + 0x4C x2 (protocol notes shows no 0x50 for a quest the log lacks); one it had goes out as protocol notes's load: 0x50 per quest,
	## the tracked one's 0x54, 0x4C, 0x51, then 0x53 and 0x4C x2 per marker in this map.
	if _node() != null:
		_node().hold = true  # the client is up: its quest log's quests pay at the REWARD pick (rewards())
	var held := _quests().filter(func(q): return q.has("wire_id") and lk.e.state.quests.get(q.id, {}).get("state", "") in ["active", "turn_in"])  # an owed quest stays in the log till its pick
	var c: Dictionary = n.cfg.quest_wire
	var had := held.filter(func(q): return marks.has(_key(lk, q)))
	for q in held.filter(func(q): return not had.has(q)):
		add(lk, q, now)
	if lk != null and lk.is_ready and not had.is_empty():
		for q in had:
			n.wire.send(lk.to(), 0x50, [int(q.wire_id), int(c.log_state)] + n._literal(String(c.location), 8) + n._literal(_banner(q), 8) + n._literal("", 8) + [int(_mark(lk, q)[2])], now)
		var on := had.filter(func(q): return lk.e.state.quests[q.id].state == "active")
		if not on.is_empty():
			stepped(lk, String(on.back().id), now)  # the tracked quest: the last one taken that is still running
		for q in had.filter(func(q): return int(_mark(lk, q)[2]) == _map()):
			var m := _mark(lk, q)
			n.wire.send(lk.to(), 0x53, [int(q.wire_id), m[0], m[1], 0, _map()], now)
			for _i in 2:
				_text(lk, q, now)
	offer(lk, now)


func stepped(lk, id: String, now: float) -> void:
	## An objective step (and a load's tracked quest): protocol notes's 0x54 [quest, objective], 0x4C, 0x51 [quest, marker, plane, map].
	for q in _quests().filter(func(r): return r.id == id and r.has("wire_id")):
		if lk == null or not lk.is_ready:
			return
		var m := _mark(lk, q)
		n.wire.send(lk.to(), 0x54, [int(q.wire_id)] + n._literal(_objective(lk, q), 128), now)
		_text(lk, q, now)
		n.wire.send(lk.to(), 0x51, [int(q.wire_id), m[0], m[1], 0, int(m[2])], now)


func _mark(lk, q: Dictionary) -> Array:
	## The quest's marker [x, y, map] as its 0x49 set it; none known: no point (live's 0x51 [null, null]) on this map.
	return marks.get(_key(lk, q), [INF, INF, _map()])


func _key(lk, q: Dictionary) -> String:
	return "%d:%s" % [int(lk.e.id), q.id]


func _objective(lk, q: Dictionary) -> String:
	var st: Dictionary = lk.e.state.quests.get(q.id, {})
	return String(q.objectives[clampi(int(st.get("step", 0)), 0, q.objectives.size() - 1)].get("text_summary", ""))


func offer(lk, now: float) -> void:
	## The REWARD box for lk's owed quests: a hop, relog or loop lost the one their last objective opened (notes 06:38Z).
	var owed := _quests().filter(func(q): return lk.e.state.quests.get(q.id, {}).get("state", "") == "turn_in")
	var pay := rewards(lk, owed.map(func(q): return q.id))
	if not pay.is_empty():
		n.dialog(lk, n.speaker(lk), _node()._text(owed[0], "complete"), pay, now)


func accepted(lk, id: String, now: float) -> void:
	for q in _quests().filter(func(r): return r.id == id):
		add(lk, q, now)


func add(lk, q: Dictionary, now: float) -> void:
	if lk == null or not lk.is_ready or not q.has("wire_id"):
		return
	var c: Dictionary = n.cfg.quest_wire
	var id := int(q.wire_id)
	var map := _map()
	var at: Vector2 = lk.pat  # no giver for a task: the marker where the client last saw the player
	var w = n.wire
	marks[_key(lk, q)] = [at.x, at.y, map]
	w.send(lk.to(), 0x49, [id, at.x, at.y, 0, map, int(c.log_state)] + n._literal(String(c.location), 8) + n._literal(_banner(q), 8) + n._literal("", 8) + [map], now)
	for _i in 2:  # protocol notes-6: two 0x4C after each 0x49
		_text(lk, q, now)


func _banner(q: Dictionary) -> String:
	## The 0x49/0x50 name (the "Quest Added" banner): string_16[8] holds 4 literal characters, so a row gives its own short "banner" (milestone; live sends a coded
	## text id there, which no row has yet); without one the label's first 4 as before. The full name goes in the 0x4C.
	return String(q.get("banner", q.get("label", q.id)))


func _text(lk, q: Dictionary, now: float) -> void:
	## 0x4C: the full name as the description (the 0x49's is 4 characters), the objective as objectives.
	n.wire.send(lk.to(), 0x4C, [int(q.wire_id)] + n._literal(String(q.get("label", q.id)), 128) + n._literal(_objective(lk, q), 128), now)


func rewards(lk, ids: Array) -> Array:
	## The done box's buttons: a REWARD per quest in ids that lk owes a pick (GWToolbox's id form 0x800000 | quest << 8 | action).
	var c: Dictionary = n.cfg.quest_wire.reward
	var owed := _quests().filter(func(q): return q.id in ids and q.has("wire_id") and lk.e.state.quests.get(q.id, {}).get("state", "") == "turn_in")
	return owed.map(func(q): return {id = 0x800000 | int(q.wire_id) << 8 | int(c.action), text = String(c.text), kind = int(c.kind)})


func picked(lk, id: int, now: float) -> bool:
	## A REWARD pick: that quest pays, with protocol notes's tick (0x4D, 0x4C, 0x52, the reward's xp, 0x52, 0x4A last). False: not a REWARD id.
	if lk == null or id & 0xFF800000 != 0x800000 or id & 0xFF != int(n.cfg.quest_wire.reward.action):
		return false
	for q in _quests().filter(func(r): return int(r.get("wire_id", -1)) == (id >> 8) & 0x7FFF and lk.e.state.quests.get(r.id, {}).get("state", "") == "turn_in"):
		var w = n.wire
		w.send(lk.to(), 0x4D, [int(q.wire_id), lk.pat.x, lk.pat.y, 0, _map()], now)
		_text(lk, q, now)
		w.send(lk.to(), 0x52, [int(q.wire_id)], now)
		_node().reward(q)
		lk.done.append(q.id)  # paid: its done box is sent (the message path's mark)
		w.send(lk.to(), 0x52, [int(q.wire_id)], now)
		w.send(lk.to(), 0x4A, [int(q.wire_id)], now)
		if q.get("rewards", {}).get("tome", false):  # a tome reward: one more owed (tome_wire.gd)
			lk.e.state.tomes_owed += 1
	n.capture.next_box(lk, now)  # an owed tome's box after the REWARD pick (coordinator 17:29Z: no box hides another); spec: the keep box before it
	return true


func owing(lk) -> bool:
	## Whether lk has a quest owed (its REWARD box comes first).
	return _quests().any(func(q): return lk.e.state.quests.get(q.id, {}).get("state", "") == "turn_in")


func _map() -> int:
	return int(n.get_parent()._maps.get(Game.zone, {}).get("ref_map_id", 0))

