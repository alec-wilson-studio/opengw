extends RefCounted
## Loot, chests, warp grant, gamify and g20 tests, split from demo_test.gd and delegated via demo_test.gd:run().

const Game := preload("res://game.gd")
const Actor := preload("res://actor.gd")
const Content := preload("res://content.gd")
const GenFoes := preload("res://modules/foes/gen_foes.gd")
const Players := preload("res://players.gd")

var host


func _init(h) -> void:
	host = h


func ok(label: String, good: bool) -> void:
	host.ok(label, good)


func roomy(n := 4) -> void:
	host.roomy(n)


func tg(b: PackedByteArray) -> PackedByteArray:
	return host.tg(b)


func dg(h: int, vals: Array) -> PackedByteArray:
	return host.dg(h, vals)


func lk(b):
	return host.lk(b)


func chests(t) -> void:
	## --demotest=chests (modules foes, bridge, chests): the chests of a loop on seeded reachable spots, open once, the drop, the bag, the swap, a new loop.
	var node = t.m.get_node("Chests")
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var cfg: Dictionary = node.cfg
	if int(t.m._maps[t.m._zone_id].ref_map_id) == 146:  # g4: the opening, the easing (146 rows); the barrel file on every map below
		var dm: Dictionary = GenFoes.demo()  # g4: the opening's level-0 foes, the easing, the barrel's file
		var op: Dictionary = dm.opening["146"]
		var placed: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.has_meta("creature") and not a.has_meta("wave") and not a.is_queued_for_deletion())
		var opfoes: Array = placed.filter(func(a): return not a.has_meta("boss"))
		ok("g4: map 146's placed foes (born in the %d s opening) are level %d (%d of them), the boss not held to it (%s)" % [int(op.window_s), int(op.level), opfoes.size(), str(placed.filter(func(a): return a.has_meta("boss")).map(func(a): return a.level))],
			int(op.level) == 0 and int(op.window_s) == 300 and not opfoes.is_empty() and opfoes.all(func(a): return int(a.level) == 0) and placed.filter(func(a): return a.has_meta("boss")).all(func(a): return int(a.level) > 0))
		ok("g4: slightly easier: 146's health_mult 0.7 (was 0.8), a placed foe's health %d of the table's %d" % [opfoes[0].max_health if opfoes else -1, load("res://actor.gd").creature_health(0)],
			is_equal_approx(float(dm.health_mult["146"]), 0.7) and opfoes.any(func(a): return a.max_health == roundi(load("res://actor.gd").creature_health(int(a.level)) * 0.7)))  # a foe with its own record keeps its health
		var cr: Dictionary = GenFoes.creatures()
		var e0: Array = cr.maps["146"].filter(func(x): return not int(cr.monsters[str(int(x[0]))].boss) and int(x[1]) > 0)[0]
		var keep: float = t.m.get_meta("run_at", 0.0)
		t.m.set_meta("run_at", Actor.game_s() - float(op.window_s) - 1.0)  # past the window: the map's own level
		var late = GenFoes.member(t.m, e0, cr.monsters[str(int(e0[0]))], "", 1.0, {}, dm, 146, node.ctx.ground, int(e0[1]), Game.to_ref(t.m._start), [])
		t.m.set_meta("run_at", Actor.game_s())
		var early = GenFoes.member(t.m, e0, cr.monsters[str(int(e0[0]))], "", 1.0, {}, dm, 146, node.ctx.ground, int(e0[1]), Game.to_ref(t.m._start), [])
		t.m.set_meta("run_at", keep)
		ok("g4: after the window a foe stands at its map level (%d), inside it at the opening's (%d)" % [late.level, early.level], int(late.level) == int(e0[1]) and int(early.level) == int(op.level))
		late.queue_free()
		early.queue_free()
	var bx: Array = log.filter(func(m): return m[0] == 0x107 and m[1].decode_u32(2) == int(cfg.barrels.gadget.index))
	ok("barrels use the Hidden Stash 0x107 file 86688 (%s)" % str(bx.map(func(m): return m[1].decode_u32(6))), bx.size() == 1 and bx[0][1].decode_u32(6) == 86688)
	var home := GenFoes.region(t.m._start)
	var ats: Array = node.chests.map(func(c): return Game.to_ref(c.at))
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and not a.is_queued_for_deletion()).map(func(a): return Game.to_ref(a._home if a._home != Vector3.ZERO else a.global_position))
	ok("%d chests (the knob says %d), each reachable from the start (region %d)" % [ats.size(), int(cfg.count), home], ats.size() == int(cfg.count) and node.chests.all(func(c): return home <= 0 or GenFoes.region(c.at) == home))
	var close := false
	for i in ats.size():
		close = close or foes.any(func(f): return ats[i].distance_to(f) < float(cfg.clear_foe)) or ats[i].distance_to(Game.to_ref(t.m._start)) < float(cfg.clear_start)
		for j in range(i + 1, ats.size()):
			close = close or ats[i].distance_to(ats[j]) < float(cfg.spacing)
	ok("a spacing from each other, the foes and the start", not close)
	var ix := [int(cfg.gadget.index), int(cfg.locked.get("gadget", {}).get("index", cfg.gadget.index))]  # g4: a locked chest is the shell's row with its own index
	var n := func(h: int, ty := -1) -> int:  # messages of a header (0x20: of this agent type; class 2: a chest's gadget alone, not a barrel's; 0x107: the shell's)
		return log.filter(func(m): return m[0] == h and (ty < 0 or m[1][10] == ty) and (ty != 2 or m[1].decode_u32(6) in ix) and (h != 0x107 or m[1].decode_u32(2) == int(cfg.gadget.index))).size()
	var first := int(cfg.first_agent)
	var st := func(a: int) -> Array:  # the 0x115 states of an agent, in order
		return log.filter(func(m): return m[0] == 0x115 and m[1].decode_u32(2) == a).map(func(m): return m[1].decode_u32(6))
	ok("the chests went out when the client was ready as protocol notes's gadgets: one 0x107, then %d class-2 0x20 from agent %d, each with 0x115 closed" % [n.call(0x20, 2), first], n.call(0x107) == 1 and log.filter(func(m): return m[0] == 0x161 and not m[1].decode_u32(2) in range(int(t.m.get_node("Bridge").ally.cfg.first_item), int(t.m.get_node("Bridge").ally.cfg.first_item) + 9)).is_empty() and n.call(0x20, 2) == ats.size() and node.chests.all(func(c): return c.agent >= first and st.call(c.agent) == [0]))
	var c3: Dictionary = node.chests[3]
	var pl = t.m._player
	var home_at: Vector3 = pl.global_position
	var click := func(h: int, v: int) -> void: br._datagram(tg(dg(h, [["u", v], ["b", 0]])), Actor.game_s())
	var names := func() -> Array: return node.bag.map(func(b): return b.item)
	var last := func(h: int, id := -1) -> int:  # index of the last message of a header (with this agent at byte 2; a 0x107: the chest's index)
		for i in range(log.size() - 1, -1, -1):
			if log[i][0] == h and (id < 0 or log[i][1].decode_u32(2) == id) and (h != 0x107 or log[i][1].decode_u32(2) == int(cfg.gadget.index)):
				return i
		return -1
	var g: Dictionary = cfg.get("gadget", {"index": 0, "file": 0, "flags": 0, "scale": 0, "kind": 0, "field10": 0, "states": [0, 0]})  # (the default: the old code red by value) the chest's 0x107, field by field (ledger F27, 83 bytes), and its 0x20
	var e := StreamPeerBuffer.new()
	e.put_u16(0x107)
	var nm: Array = [0x108, 0x107] + Array(String(g.name).to_utf32_buffer().to_int32_array()) + [0x1] if node.cfg.names.on and g.get("name", "") != "" else br.cfg.npc_name  # g4: the row's name as a literal
	for f in [[32, g.index], [32, g.file], [32, g.flags], [8, g.scale], [32, nm.size()]] + nm.map(func(w): return [16, w]) + range(32 - nm.size()).map(func(_i): return [16, 0]):
		match f[0]:
			8: e.put_u8(int(f[1]))
			16: e.put_u16(int(f[1]))
			32: e.put_u32(int(f[1]))
	ok("the chest's 0x107 is the row byte for byte (%d bytes)" % e.data_array.size(), e.data_array.size() == 83 and log[last.call(0x107)][1] == e.data_array + PackedByteArray([0, 0, 0, 0, 0, 0]))
	var c0: PackedByteArray = log[last.call(0x20, node.chests[0].agent)][1]
	ok("a chest's 0x20: model = the index %d, class 2, kind %d, field 10 0x%X (protocol notes)" % [c0.decode_u32(6), c0[11], c0.decode_u32(39)], c0.decode_u32(6) == int(g.index) and c0[10] == 2 and c0[11] == int(g.kind) and c0.decode_u32(39) == int(g.field10))
	Game.me.equipped["weapon"] = "starter_hammer"  # her own: the client's low id, so no item id of ours
	node.held_wid = 0
	click.call(0x3F, c3.agent)
	ok("a click from beyond reach opens nothing", not c3.open and n.call(0x21) == 0)
	pl.global_position = c3.at
	click.call(0x3F, c3.agent)
	var drop: Dictionary = node.floor_items[0] if node.floor_items.size() == 1 else {}
	var s168: int = log.find(log.filter(func(m): return m[0] == 0x168).back()) if n.call(0x168) > 0 else -1
	ok("a click in reach opens it as protocol notes: the chest stays (no 0x21), 0x168 [drop %s, chest], the drop's type-4 0x20, then 0x115 %s" % [str(drop.get("agent")), str(st.call(c3.agent))],
		c3.open and n.call(0x21) == 0 and n.call(0x20, 4) == 1 and drop.get("agent", 0) > c3.agent and s168 >= 0 and log[s168][1].decode_u16(2) == drop.agent and log[s168][1].decode_u16(4) == c3.agent
		and s168 < last.call(0x20, drop.agent) and last.call(0x20, drop.agent) < last.call(0x115, c3.agent) and st.call(c3.agent) == g.states.map(func(x): return int(x)))
	click.call(0x3F, c3.agent)
	ok("a second click on the open chest drops nothing", node.floor_items.size() == 1 and n.call(0x168) == 1)
	pl.global_position = home_at
	click.call(0x3F, drop.agent)
	ok("a click on the weapon from beyond reach picks nothing", node.bag.is_empty() and node.floor_items.size() == 1)
	pl.global_position = c3.at
	click.call(0x3F, drop.agent)
	var wid: int = node.bag[0].wid if node.bag.size() == 1 else 0
	ok("a click on the weapon picks it up: 0x159 [item, player], a 0x13E with its item id %d (20100 up), then its 0x21 (protocol notes, 3)" % wid, n.call(0x21) == 1 and n.call(0x13E) == 1 and wid >= 20100 and last.call(0x21, drop.agent) > last.call(0x13E)
		and last.call(0x159) >= 0 and last.call(0x159) < last.call(0x13E) and log[last.call(0x159)][1].decode_u32(2) == wid and log[last.call(0x159)][1].decode_u16(6) == int(br.cfg.player_agent))
	var g0: PackedByteArray = log[last.call(0x20, drop.agent)][1]
	ok("a ground item's 0x20 has live's kind 0 and field 10 0x34000000 (protocol notes, 3, every drop): %d, 0x%X" % [g0[11], g0.decode_u32(39)], g0[10] == 4 and g0[11] == 0 and g0.decode_u32(39) == 0x34000000)
	br._datagram(tg(dg(0x30, [["u", wid]])), Actor.game_s())
	ok("the client's 0x30 equips it, her hammer takes its slot", node.held_wid == wid and names.call() == ["starter_hammer"])
	var sword: String = Game.me.equipped["weapon"]
	br._datagram(tg(dg(0x30, [["u", 5]])), Actor.game_s())  # the client's low id for her hammer
	ok("her hammer back by its low id: the engine holds it again, %s is in the bag" % sword, Game.me.equipped["weapon"] == "starter_hammer" and names.call() == [sword] and node.bag[0].wid == wid)
	ok("no message of the chest path broke a crash rule (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())
	ok("a 0x161 with file id 0 is refused (F22)", not br.wire.send(0, 0x161, [20099, 0, 27, 0, 0, 0, 0, 0, 0, 0, 1, 0] + range(64).map(func(_i): return 0) + [0] + range(64).map(func(_i): return 0), 0.0) and br.wire.dropped.back()[0] == "F22")
	var lost: int = node.wire.spawn_ground("starter_sword", Vector3(1.0e8, 0.0, 0.0), 20999)
	node.floor_items.append({"item": "starter_sword", "at": c3.at, "wid": 20999, "agent": lost})
	ok("a ground item the wire dropped (off the map, F5) has no agent, and is not picked", lost == 0 and br.wire.dropped.back()[0] == "F5" and not node.pick(0, Players.local()))
	node.floor_items.clear()
	pl.global_position = home_at
	Game.me.equipped.erase("weapon")  # the legs below start with nothing in hand
	node.held_wid = 0
	node.bag.clear()
	var before: int = n.call(0x20, 2)
	node.place()
	var again: Array = node.chests.map(func(c): return Game.to_ref(c.at))
	ok("the same seed places them again, spot for spot (%d and %d)" % [ats.size(), again.size()], again == ats)
	node.chests[5].open = true
	await t.get_tree().create_timer(0.5).timeout  # the node sends on its next physics frame
	ok("a chest opened before it went out still goes out, shown open: %d new class-2 0x20 of %d, 0x115 %s" % [n.call(0x20, 2) - before, ats.size(), str(st.call(node.chests[5].agent))], n.call(0x20, 2) - before == ats.size() and st.call(node.chests[5].agent) == g.states.map(func(x): return int(x)))
	ok("a chest opens once and drops a made weapon beside it, by its kind's row (g3: not a starter; %s)" % str(node.floor_items.map(func(f): return f.item)), node.open(0) and not node.open(0) and node.floor_items.size() == 1 and not String(node.floor_items[0].item).begins_with("starter_") and node.wire_id(node.floor_items[0].item, false).begins_with("loot:") and node.floor_items[0].at.distance_to(node.chests[0].at) < 5.0)
	ok("pick up: the item is in the bag list and off the ground", node.pick(0, Players.local()) and node.bag.size() == 1 and node.floor_items.is_empty())
	var item: String = node.bag[0].item
	var old := String(Game.me.equipped.get("weapon", ""))
	ok("equip: %s is the weapon in hand, nothing before it, so the bag empties" % item, old == "" and node.equip(0) and Game.me.equipped["weapon"] == item and node.bag.is_empty())
	node.open(2)
	var second: String = node.floor_items[0].item
	node.pick(0, Players.local())
	ok("equip again: %s in hand, %s took its slot" % [second, item], node.equip(0) and names.call() == [item] and Game.me.equipped["weapon"] == second)
	while node.bag.size() < int(cfg.bag_stop):
		node.bag.append({"item": second, "wid": 0})
	node.open(1)
	var task: Node = t.get_tree().get_nodes_in_group("quests")[0]
	var tq: Dictionary = task.quests.filter(func(r): return r.id == "open_chests")[0]
	ok("four chests opened: the open-3-chests task is owed (its REWARD pick pays: quest-log step B)", task.state(tq).state == "turn_in")
	br._datagram(tg(dg(0x3B, [["u", 0x800000 | int(tq.wire_id) << 8 | 7]])), Actor.game_s())  # the client's REWARD pick
	ok("the REWARD pick: the task is done, with one chat line", task.state(tq).state == "done" and load("res://chatlog.gd").lines.filter(func(l): return String(l[1]) == "Quest complete: Open 3 chests").size() == 1)
	var plain: Node = t.get_tree().get_nodes_in_group("actors").filter(func(x): return x.hostile and x != pl and x.alive())[0]  # a boss on 146 (BS-1: the tasks' target is "boss")
	plain.set_meta("boss", true)
	var tb: Dictionary = task.quests.filter(func(r): return r.id == "slay_boss_2")[0]
	task._on_died(plain)
	if Game.zone == "map146":  # on map162 a 3047 is the boss itself (quest_test has both sides)
		ok("a boss killed on map146 does not count for the second boss (kill_map map162): the task is %s" % task.state(tb).state, task.state(tb).state == "active")
	var left: Dictionary = node.floor_items[0]
	pl.global_position = node.chests[1].at
	var sent: int = n.call(0x13E)
	click.call(0x3F, left.agent)
	ok("the bag stops pick-ups at %d of %d slots, through a click too: nothing leaves" % [int(cfg.bag_stop), int(cfg.bag_slots)], not node.pick(0, Players.local()) and node.bag.size() == int(cfg.bag_stop) and node.floor_items.size() == 1 and n.call(0x13E) == sent)
	var agents: Array = node.chests.filter(func(c): return c.agent > 0).map(func(c): return c.agent)
	var held := String(Game.me.equipped["weapon"])
	var removed := func() -> int: return log.filter(func(m): return m[0] == 0x21 and m[1].decode_u32(2) in agents).size()
	var gone: int = removed.call()
	var sent4: int = n.call(0x20, 4)
	br._restart(lk(br), Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	ok("a death's restart: the chests stay as sent (no 0x21, no new type-4 0x20), the weapon stays in hand", removed.call() == gone and n.call(0x20, 4) == sent4 and Game.me.equipped["weapon"] == held and node.chests.filter(func(c): return c.agent > 0).map(func(c): return c.agent) == agents)
	var top: int = node.wire.next_agent - 1
	var live: Array = agents + node.floor_items.map(func(f): return f.agent)
	Game.rng.seed += 1
	await t.get_tree().create_timer(1.0).timeout
	ok("a new loop (seed + 1): a 0x21 for each of its %d old agents, fresh agents above %d" % [live.size(), top], live.all(func(a): return log.any(func(m): return m[0] == 0x21 and m[1].decode_u32(2) == a)) and node.chests.all(func(c): return c.agent > top or c.open))
	ok("and other chests, the ground cleared, the bag (%d) and %s in hand stay" % [node.bag.size(), held], node.chests.map(func(c): return Game.to_ref(c.at)) != ats and node.floor_items.is_empty() and node.bag.size() == int(cfg.bag_stop) and Game.me.equipped["weapon"] == held)
	var foe = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and not a.is_queued_for_deletion())[0]
	var fl0: int = node.floor_items.size()
	var r0: int = n.call(0x161)
	var gr0: int = n.call(0x20, 4)
	foe.set_meta("earner", Players.local().agent)  # the killer (actor.gd sets it on a death): the 0x135 owner
	var kept: Array = preload("res://hooks.gd").ask("loot_roll", [foe, [["Sword", 1], ["", 7], ["Unknown Trophy", 2]]], [])
	ok("a foe's weapon drop reaches the client's ground (0x161 +%d, ground 0x20 +%d, agent %d); gold and an item with no row stay: %s" % [n.call(0x161) - r0, n.call(0x20, 4) - gr0, node.floor_items[-1].agent if node.floor_items.size() > fl0 else 0, str(kept)],
		kept == [["", 7], ["Unknown Trophy", 2]] and node.floor_items.size() == fl0 + 1 and node.floor_items[-1].agent > 0 and n.call(0x161) == r0 + 1 and n.call(0x20, 4) == gr0 + 1)
	var wid0: int = node.floor_items[-1].wid
	var i161 := range(log.size()).filter(func(i): return log[i][0] == 0x161 and log[i][1].decode_u32(2) == wid0)
	var i135 := range(log.size()).filter(func(i): return log[i][0] == 0x135 and log[i][1].decode_u32(2) == wid0)
	var i20 := range(log.size()).filter(func(i): return log[i][0] == 0x20 and log[i][1].decode_u32(6) == wid0)
	ok("milestone: the drop's 0x161, then its 0x135 owner [item, the player's agent, 608.0f], then the ground 0x20 (protocol notes)", i161.size() == 1 and i135.size() == 1 and i20.size() == 1 and i161[0] < i135[0] and i135[0] < i20[0] and log[i135[0]][1].decode_u16(6) == int(Players.local().wire_agent) and log[i135[0]][1].decode_u32(8) == 1142292480)
	var i15a := range(log.size()).filter(func(i): return log[i][0] == 0x15A and log[i][1].decode_u32(2) == wid0)
	ok("milestone: and its 0x15A [item, 2] between the 0x135 and the 0x20", i15a.size() == 1 and i135[0] < i15a[0] and i15a[0] < i20[0] and log[i15a[0]][1][6] == 2)
	node.wire.remove(node.floor_items[-1].agent)
	node.floor_items.pop_back()
	var other := Players.Entry.new()  # milestone: a second player earns a drop: the 0x135 names HER agent, not the local one
	other.id = 2
	other.wire_agent = int(br.wire.live.keys().filter(func(i): return i != int(Players.local().wire_agent))[0])  # another agent the client has
	var o0: int = log.size()
	node.drop_from_foe("Sword", foe.global_position, other)
	var own := log.slice(o0).filter(func(m): return m[0] == 0x135)
	ok("milestone: a drop earned by player 2 is owned by her agent (0x135 %s, not the local %d)" % [str(own.map(func(m): return m[1].decode_u16(6))), int(Players.local().wire_agent)], own.size() == 1 and own[0][1].decode_u16(6) == other.wire_agent)
	node.wire.remove(node.floor_items[-1].agent)
	node.floor_items.pop_back()
	var st2 := preload("res://char_state.gd").new()  # milestone: a secondary pick on another player's state leaves the local one alone
	st2.look = {"profession": 2}
	var me2: int = Game.secondary()
	Game.unlock_secondary(5, st2)
	ok("milestone: unlock_secondary on another state sets hers (%d) and not the local one (%d, was %d)" % [Game.secondary_of(st2), Game.secondary(), me2], Game.secondary_of(st2) == 5 and st2.secondaries.has(5) and Game.secondary() == me2)


func loot(t) -> void:
	## --demotest=loot (modules foes, bridge, chests; gauntlet): barrels and locked chests by their rows; a barrel breaks and spills; a locked chest
	## stays shut without a key and says so; a key (a foe's) picked up opens it, used up (0x14D), with its loot and tomes.
	var node = t.m.get_node("Chests")
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var cfg: Dictionary = node.cfg
	var n := func(h: int, ty := -1) -> int:
		return log.filter(func(m): return m[0] == h and (ty < 0 or m[1][10] == ty)).size()
	var locked: Array = node.chests.filter(func(c): return c.locked)
	ok("%d chests, %d locked, %d barrels (the rows say %d, %d, %d)" % [node.chests.size(), locked.size(), node.barrels.size(), int(cfg.count), int(cfg.locked.count), int(cfg.barrels.count)],
		node.chests.size() == int(cfg.count) and locked.size() == int(cfg.locked.count) and node.barrels.size() == int(cfg.barrels.count))
	ok("barrels went out as their own gadget row: a 0x107 (index %d) after the shell's and the locked chest's (g4), %d class-2 0x20 in all" % [int(cfg.barrels.gadget.index), n.call(0x20, 2)],
		n.call(0x107) == (3 if not locked.is_empty() else 2) and n.call(0x20, 2) == node.chests.size() + node.barrels.size() and node.barrels.all(func(b): return b.agent > 0) and br.wire.gadgets.has(int(cfg.barrels.gadget.index)))
	var spot := {}
	for c in node.chests + node.barrels:
		spot[int(c.agent)] = c.at
	var sent: Array = log.filter(func(m): return m[0] == 0x20 and m[1][10] == 2).map(func(m): return [m[1].decode_u16(20), node.wire.plane_of(spot[m[1].decode_u32(2)])])
	ok("each chest and barrel 0x20 carries the nav plane under it (rev's floor risk): %d of %d off plane 0" % [sent.filter(func(s): return s[1] != 0).size(), sent.size()],
		sent.size() == spot.size() and sent.all(func(s): return s[0] == s[1]))
	ok("g3: shells are rarer than barrels, the common tier 1 (rows: %d shells, %d barrels)" % [int(cfg.count), int(cfg.barrels.count)], int(cfg.count) < int(cfg.barrels.count))
	var pl = t.m._player
	var e = Players.local()
	var gold0: int = e.state.gold
	var owed0: int = e.state.tomes_owed
	var click := func(v: int) -> void: br._datagram(tg(dg(0x3F, [["u", v], ["b", 0]])), Actor.game_s())
	var b0: Dictionary = node.barrels[0]
	pl.global_position = b0.at
	var fl: int = node.floor_items.size()
	click.call(b0.agent)
	ok("a click breaks a barrel once (floor %d -> %d)" % [fl, node.floor_items.size()], b0.open and not node.break_barrel(0, e))
	var kb := float(cfg.keys.barrel)
	cfg.keys["barrel"] = 1.0  # the key branch, whatever the seed's rolls (rev: seed 7's twelve barrels gave none)
	var f1: int = node.floor_items.size()
	ok("at keys.barrel 1 a barrel drops a key, by the barrel row's open states", node.break_barrel(1, e) and node.floor_items.size() == f1 + 1 and String(node.floor_items.back().item) == String(cfg.locked.key) and node.floor_items.back().agent > 0)
	cfg.keys["barrel"] = kb
	var keys := 0
	for i in range(2, node.barrels.size()):
		node.break_barrel(i, e)
	keys = node.floor_items.filter(func(f): return f.item == String(cfg.locked.key)).size()
	ok("the barrels spill: %d drops of %d barrels, %d keys" % [node.floor_items.size(), node.barrels.size(), keys], node.floor_items.size() > 0 and node.floor_items.all(func(f): return f.agent > 0))
	var gr: Dictionary = cfg.barrels.gold
	var want := 0
	for b in node.barrels:
		want += mini(int(gr.max), int(gr.min) + int(b.rolls[6] * (int(gr.max) - int(gr.min) + 1))) if b.rolls[5] < float(gr.chance) else 0
	ok("g3: barrels give gold (row: %.2f of %d-%d): %d -> %d, %d by their rolls; never a tome (owed %d -> %d)" % [float(gr.chance), int(gr.min), int(gr.max), gold0, e.state.gold, want, owed0, e.state.tomes_owed],
		want > 0 and e.state.gold == gold0 + want and e.state.tomes_owed == owed0)
	var weap: Array = node.floor_items.filter(func(f): return node.wire_id(f.item, false).begins_with("loot:"))
	var named := func(f: Dictionary) -> String:  # the 0x161 of a floor item: its name's literal (n_name at 33, the words from 37), "" with none
		var m: Array = log.filter(func(x): return x[0] == 0x161 and x[1].decode_u32(2) == int(f.wid))
		if m.is_empty() or m[0][1].decode_u32(33) < 4 or m[0][1].decode_u16(37) != 0x108 or m[0][1].decode_u16(39) != 0x107:
			return ""
		var txt := ""
		for k in m[0][1].decode_u32(33) - 3:
			txt += char(m[0][1].decode_u16(41 + 2 * k))
		return txt
	ok("g3: each dropped weapon's 0x161 names it, a literal of its shown name (%s)" % ", ".join(weap.map(func(f): return named.call(f))),
		not weap.is_empty() and weap.all(func(f): return named.call(f) != "" and named.call(f) == node.shown(f.item).left(60)))
	var P: Dictionary = preload("res://drops.gd").pool()
	var looks := {}
	for k in P:
		looks[k] = node.wire_id(String(P[k][0].name))
	var files := {}
	for k in looks:
		files[int(node.wire.rows.get(looks[k], {}).get("file", 0))] = true
	ok("g3: every drop kind shows by its own kind's row (%s), %d looks, the staff a staff's (was: five kinds on the bow's row)" % [str(looks), files.size()],
		P.keys().all(func(k): return looks[k] == "loot:" + String(cfg.kind_rows.get(k, ""))) and files.size() >= 5 and looks.get("staff") == "loot:starter_caster")
	var M = preload("res://mods.gd")  # g3 fix 1 (rev LOW): a long blue and an unidentified name through the 64-word literal, nothing after n_name shifted
	var rb := 0.0
	while preload("res://drops.gd").rarity(rb) != "blue" and rb < 1.0:
		rb += 0.001
	var unid: Dictionary = preload("res://drops.gd").finish(P.sword[0].duplicate(true), rb, 0.0)  # a blue drops unidentified (IK-1)
	var blue: Dictionary = M.identify(unid).duplicate(true)
	blue.name = "Long ".repeat(12) + String(blue.name)  # identified, over 60 shown characters, its rarity tail kept
	var lr: Dictionary = node.wire.rows[looks.sword]
	var nsent := func(wid: int, nm: String) -> PackedByteArray:
		node.wire.show(wid, looks.sword, 1, nm)
		var m: Array = log.filter(func(x): return x[0] == 0x161 and x[1].decode_u32(2) == wid)
		return m.back()[1] if not m.is_empty() else PackedByteArray()
	var base: PackedByteArray = nsent.call(0xFFF0, "")
	for fx in [[0xFFF1, M.shown(String(blue.name))], [0xFFF2, M.shown(String(unid.name))]]:
		var nb: PackedByteArray = nsent.call(fx[0], fx[1])
		var cnt: int = nb.decode_u32(33) if nb.size() > 165 else -1
		var ntxt := ""
		for k in maxi(cnt - 3, 0):
			ntxt += char(nb.decode_u16(41 + 2 * k))
		ok("g3 fix 1: %s (%d chars) goes as a literal of %d (at most 63), 0x108 0x107, its first 60 characters, then 0x1; the bytes after n_name as with no name" % [fx[1], fx[1].length(), cnt],
			cnt >= 4 and cnt <= 63 and nb.decode_u16(37) == 0x108 and nb.decode_u16(39) == 0x107 and ntxt == fx[1].left(60) and nb.decode_u16(41 + 2 * (cnt - 3)) == 1
			and nb.size() == base.size() and nb.slice(165) == base.slice(165) and nb.slice(6, 33) == base.slice(6, 33))
	ok("g3 fix 1: the identified blue's shown name is over 60 characters (%d), its tail cut; the unidentified one says so (%s)" % [M.shown(String(blue.name)).length(), M.shown(String(unid.name))],
		M.shown(String(blue.name)).length() > 60 and String(blue.name).ends_with("#blue") and not M.shown(String(blue.name)).contains("#") and not M.shown(String(blue.name)).contains("unidentified") and M.shown(String(unid.name)).ends_with(" (unidentified)"))
	lr.named = false  # loot_wire.named false: the old form, n_name 0, and nothing else changed
	var off: PackedByteArray = nsent.call(0xFFF3, M.shown(String(blue.name)))
	lr.named = true
	ok("g3 fix 1: with loot_wire.named false, n_name 0 and its words zero, the rest as before", off.size() == base.size() and off.decode_u32(33) == 0 and off.slice(33, 165) == base.slice(33, 165) and off.slice(6) == base.slice(6))
	node.floor_items.clear()
	node.bag.clear()
	var c: Dictionary = locked[0]
	var ci: int = node.chests.find(c)
	pl.global_position = c.at
	var said: int = n.call(0x5D)
	click.call(c.agent)
	ok("a locked chest with no key in the bag stays shut and says so (0x5D)", not c.open and node.floor_items.is_empty() and n.call(0x5D) == said + 1)
	node.drop_key(c.at, e)
	ok("a foe's key is on the client's ground as type %d model %d" % [int(cfg.key_wire.type), int(cfg.key_wire.model)], node.floor_items.size() == 1 and node.floor_items[0].agent > 0 and node.wire_id(String(cfg.locked.key)) == String(cfg.locked.key))
	click.call(node.floor_items[0].agent)
	ok("picked: the key is in the bag", node.bag.map(func(b): return b.item) == [String(cfg.locked.key)])
	ok("a key is never held (0x30)", not node.equip(0))
	var owed: int = e.state.tomes_owed
	var used: int = n.call(0x14D)
	click.call(c.agent)
	ok("the key opens chest %d: used up (0x14D), %d drops (row %d), tomes owed %d -> %d (row %d, + chest_nth's 1: the stage's first chest opened)" % [ci, node.floor_items.size(), int(cfg.locked.loot), owed, e.state.tomes_owed, int(cfg.locked.tome)],
		c.open and node.bag.is_empty() and n.call(0x14D) == used + 1 and node.floor_items.size() == int(cfg.locked.loot) and e.state.tomes_owed == owed + int(cfg.locked.tome) + 1)
	ok("no message of the loot path broke a crash rule (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func loot_spots(t) -> void:
	## --demotest=lootspots (modules foes, bridge, chests; fix/loot): over a range of seeds, every chest and barrel stands where the player can: not in a town's ground of
	## this map file (main.gd's walk-back test: milestone's barrel 14 and locked chest 1 on 146, seed 26210), and with open ground about it (cfg.clear_ground: locked chest 0 of
	## that seed stood in a ruin's stonework, unseen and unclickable on the client).
	var node = t.m.get_node("Chests")
	await t.get_tree().create_timer(0.5).timeout
	var m = t.m
	var cfg: Dictionary = node.cfg
	var wrong := func(q: Vector2) -> bool: return m._zones.any(func(z): return Geometry2D.is_point_in_polygon(q, z.poly) != (Game.zone == z.outpost))
	var town := []
	var tight := []
	var off_plane := []
	var short := []
	var total := 0
	for s in range(26200, 26232):
		node._seed = s
		node.place()
		for c in node.chests + node.barrels:
			total += 1
			if wrong.call(Game.to_ref(c.at)):
				town.append([s, Game.to_ref(c.at)])
			if node.clearance(Game.to_ref(c.at)) < float(cfg.clear_ground):
				tight.append([s, Game.to_ref(c.at), node.clearance(Game.to_ref(c.at))])
			var ps: Array = node._planes(c.at)
			if not ps.is_empty() and ps != [0]:
				off_plane.append([s, Game.to_ref(c.at), ps])
		if node.chests.size() < int(cfg.count) or node.barrels.size() < int(cfg.barrels.count):
			short.append([s, node.chests.size(), node.barrels.size()])
	ok("32 seeds, %d spots on map %d (%d town polygons): none on the wrong side of a town edge (%s)" % [total, int(m._maps[m._zone_id].ref_map_id), m._zones.size(), str(town.slice(0, 4))], total > 0 and town.is_empty())
	ok("each with %d units of walkable ground on every side (clear_ground; %s)" % [int(cfg.clear_ground), str(tight.slice(0, 4))], tight.is_empty())
	ok("g14: every chest and barrel stands on ground plane 0 only (off_plane: %s)" % str(off_plane.slice(0, 4)), off_plane.is_empty())
	ok("the counts still fill (%d chests, %d barrels; short: %s)" % [int(cfg.count), int(cfg.barrels.count), str(short.slice(0, 4))], short.is_empty())
	node._seed = -1  # the run's own seed again at the next frame
	t.get_tree().quit()


func warp_grant(t) -> void:
	## --demotest=warp_grant (modules foes, heroes, bridge, chests; warp-spec): a spot row's kit on a fresh run: gold, keys and a gear-tier weapon in the
	## bag (each its 0x161 and 0x13E), tomes owed, the party at the row's level; a gear 0, no-key row bags nothing.
	roomy()
	var node = t.m.get_node("Chests")
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var e = Players.local()
	var lk = br.link_of(e.agent)
	while br.ally.stage < 1 or not is_instance_valid(br.ally.actor):
		await t.get_tree().create_timer(0.1).timeout
	e.state.gold = 500
	var hired: String = br.hire(lk, 1, Actor.game_s())  # a henchman too: the grant kits the whole party
	await t.get_tree().create_timer(2.5).timeout
	var n := func(h: int) -> int: return log.filter(func(m): return m[0] == h).size()
	var owed: int = e.state.tomes_owed
	var b0: int = node.bag.size()
	var put: int = n.call(0x13E)
	var row := {"id": "warp_test", "map": "map161", "level": 8, "attr_points": 0, "gear": 2, "keys": 2, "tomes": 3, "gold": 450}
	node.grant(lk, row, Actor.game_s())
	var keys: Array = node.bag.filter(func(b): return String(b.item) == String(node.cfg.locked.key))
	var weps: Array = node.bag.slice(b0).filter(func(b): return String(b.item) != String(node.cfg.locked.key))
	var wr: Dictionary = Content.resolve_item(String(weps[0].item), false) if weps.size() == 1 else {}
	var mine := Content.attributes(int(e.state.look.profession))
	ok("gold %d (row 450); %d keys in the bag (row 2); one weapon, %s %s req %d (gear 2 = blue, the player's profession, req <= 8); %d 0x13E" % [int(e.state.gold), keys.size(), wr.get("rarity", ""), wr.get("attribute", ""), int(wr.get("requirement", -1)), n.call(0x13E) - put],
		int(e.state.gold) == 450 and keys.size() == 2 and String(wr.get("rarity", "")) == "blue" and not wr.get("unidentified", false) and String(wr.get("attribute", "")) in mine and int(wr.get("requirement", 99)) == 8 and n.call(0x13E) - put == 3)
	ok("tomes owed %d -> %d (row 3)" % [owed, e.state.tomes_owed], e.state.tomes_owed == owed + 3)
	var mem: Array = br.party.filter(func(a): return a.owner == lk and is_instance_valid(a.actor))
	ok("the party, hero and hired henchman ('%s'), at the row's level: %s (row 8)" % [hired, str(mem.map(func(a): return a.actor.level))], hired == "" and mem.size() == 2 and mem.all(func(a): return a.actor.level == 8))
	var held := func(a) -> Dictionary: return Content.resolve_item(String(a.record().get("weapon", "")), false)
	ok("each member wields a blue weapon of its own profession, req <= 8: %s" % str(mem.map(func(a): return [a.record().get("profession"), held.call(a).get("rarity"), held.call(a).get("attribute"), held.call(a).get("requirement"), a.actor.weapon_type])),
		mem.all(func(a): return String(held.call(a).get("rarity", "")) == "blue" and String(held.call(a).get("attribute", "")) in Content.attributes(int(a.record().profession)) and int(held.call(a).get("requirement", 99)) <= 8 and String(a.actor.weapon_type) == String(held.call(a).get("weapon_type", "-"))))
	var was: Array = mem.map(func(a): return String(a.record().weapon))
	var b2: int = node.bag.size()
	node.grant(lk, {"id": "warp_again", "level": 999, "gear": 3}, Actor.game_s())  # rev: a button pressed mid-run, and a level beyond the table
	var top: int = Content.max_level()
	var back: Array = node.bag.slice(b2).map(func(b): return String(b.item))
	ok("mid-run: each member's old weapon comes back to the bag (%s), its new one purple and identified; level 999 is the table's top, %d: %s" % [str(back), top, str(mem.map(func(a): return [a.actor.level, held.call(a).get("rarity"), held.call(a).get("unidentified", false)]))],
		was.all(func(w): return w in back) and mem.all(func(a): return a.actor.level == top and String(held.call(a).get("rarity", "")) == "purple" and not held.call(a).get("unidentified", false)))
	var b1: int = node.bag.size()
	node.grant(lk, {"id": "warp_bare", "gear": 0, "keys": 0}, Actor.game_s())
	ok("a gear 0, no-key row bags nothing (%d -> %d)" % [b1, node.bag.size()], node.bag.size() == b1)
	ok("no message of the grant broke a crash rule (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func gamify(t) -> void:
	## --demotest=gamify (--zone=map148, modules foes, heroes, bridge, chests): Outpost Armory weapon wall, exact VnBuy
	## pricing (2 * value == price), buying & equipping weapons/offhands, rarity-scaled sell values, kill-streak gold
	## rain + milestone bounty, and Boss Loot Pinata (guaranteed Gold + Purple+ drops).
	var br = t.m.get_node("Bridge")
	var cn = t.m.get_node("Chests")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 1.5).timeout
	var lk = br._links()[0]
	var e = lk.e
	var aw = br.armory
	ok("Armory NPC spawned in outpost (agent %d)" % int(aw.id), int(aw.id) > 0)
	var pl = e.agent
	pl.global_position = Game.to_world(aw.at.x, aw.at.y, pl.global_position.y)
	var mark := log.size()
	br._datagram(tg(dg(0x39, [["u", int(aw.id)], ["b", 0]])), Actor.game_s())
	await t.get_tree().create_timer(0.4).timeout
	var since := func(m: int, h: int) -> Array: return log.slice(m).filter(func(x): return x[0] == h)
	var ids: Array = since.call(mark, 0x84)
	var shelf: Array = range(ids[0][1].decode_u32(2)).map(func(i): return ids[0][1].decode_u32(6 + 4 * i)) if ids.size() == 1 else []
	ok("Armory window opened with >= 10 items (%d) and Sell tab" % shelf.size(), shelf.size() >= 10 and since.call(mark, 0xCA).size() == 2)
	var shown_prices: Array = log.filter(func(x): return x[0] == 0x161 and x[1].decode_u32(2) in shelf).map(func(x): return 2 * x[1].decode_u32(21))
	var want_prices: Array = aw._shelf.map(func(s): return int(s.price))
	ok("Armory VnBuy prices match 2 x 0x161.value (%s)" % str(shown_prices.slice(0, 4)), shown_prices == want_prices)
	e.state.gold = 2000
	var wep_row: Dictionary = aw._shelf.filter(func(s): return String(s.item).begins_with("wp_"))[0]
	var bought_ok: bool = aw._buy(lk, [int(wep_row.wid)])
	ok("buy Armory weapon (%s for %d gold): gold 2000 -> %d, in bag" % [String(wep_row.item), int(wep_row.price), int(e.state.gold)],
		bought_ok and int(e.state.gold) == 2000 - int(wep_row.price) and not cn.bag.is_empty() and String(cn.bag[-1].item) == String(wep_row.item))
	ok("rarity-scaled sell value > 10 (%d), clean title (%s), and native 0x161 mods (%d)" % [cn.item_value(String(wep_row.item)), cn.display_label(String(wep_row.item)), cn.item_mods(String(wep_row.item)).size()],
		cn.item_value(String(wep_row.item)) >= 45 and not cn.display_label(String(wep_row.item)).contains("[") and not cn.item_mods(String(wep_row.item)).is_empty())
	var eq_ok: bool = cn.equip(cn.bag.size() - 1)
	ok("equip Armory weapon puts it in equipped['weapon']", eq_ok and String(e.state.equipped.get("weapon", "")) == String(wep_row.item))
	var oh_list: Array = preload("res://drops.gd").pool().get("shield", [])
	if not oh_list.is_empty():
		var oh_id := String(oh_list[0].id)
		cn.bag.append({"item": oh_id, "wid": 29990})
		var oh_ok: bool = cn.equip(cn.bag.size() - 1)
		ok("equip offhand puts it in equipped['offhand'] without overwriting weapon", oh_ok and String(e.state.equipped.get("offhand", "")) == oh_id and String(e.state.equipped.get("weapon", "")) == String(wep_row.item))
	# Kill-streak gold rain + milestone bounty + Boss Loot Pinata
	var g0 := int(e.state.gold)
	var fl0: int = cn.floor_items.size()
	var now := Actor.game_s()
	for k in 3:
		var dummy := Node3D.new()
		dummy.set_meta("earner", pl)
		br.gauntlet.on_foe_death(dummy, now + float(k))
		dummy.free()
	ok("3 rapid kills build streak x3 and award gold + milestone bounty (%d -> %d)" % [g0, int(e.state.gold)],
		br.gauntlet.streak == 3 and int(e.state.gold) >= g0 + 80)
	var g1 := int(e.state.gold)
	var fl1: int = cn.floor_items.size()
	var boss := Node3D.new()
	boss.set_meta("earner", pl)
	boss.set_meta("boss", true)
	br.gauntlet.on_foe_death(boss, now + 4.0)
	boss.free()
	var boss_drops: Array = cn.floor_items.slice(fl1)
	var boss_labels: Array = boss_drops.map(func(f): return cn.display_label(String(f.item)))
	var has_gold_flag: bool = boss_drops.any(func(f): return (cn.item_flags(String(f.item)) & 0x20000) != 0 and not cn.item_mods(String(f.item)).is_empty())
	ok("Boss Loot Pinata: +160+ gold (%d -> %d) and 3 drops with native Gold 0x161 flag+mods (%s)" % [g1, int(e.state.gold), str(boss_labels)],
		int(e.state.gold) >= g1 + 160 and boss_drops.size() >= 3 and has_gold_flag)
	ok("no wire crash rules broken (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func g20(t) -> void:
	## --demotest=g20 (--zone=map146, modules foes, heroes, bridge, chests): g20 skills FX spell projectiles (0xA4 on
	## cast_finish via skill_fx.json), weapon attack speed 0x35 sync on equip, spear 0xA4 projectiles, and expanded
	## per-zone enemy model coverage (146, 161, 145).
	var br = t.m.get_node("Bridge")
	var cn = t.m.get_node("Chests")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 1.5).timeout
	var lk = br._links()[0]
	var pl = lk.e.agent
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and br._id(a) > 0)
	ok("have a live foe on the wire (%d)" % foes.size(), not foes.is_empty())
	var foe = foes[0]
	# Position foe 600 game units away (inside shot_min..shot_max)
	foe.global_position = pl.global_position + Vector3(600.0 * Game.SCALE, 0.0, 0.0)
	var since := func(m: int, h: int) -> Array: return log.slice(m).filter(func(x): return x[0] == h)

	# 1. Spell projectile 0xA4 on cast_finish (skill 186 Fireball: live-mined row 343 + self FX 332)
	lk.casting[186] = 1
	var mark := log.size()
	br.cast.finished(pl, {"skill_id": 186, "target": foe}, Actor.game_s())
	var a4_spell: Array = since.call(mark, 0xA4)
	ok("projectile spell (186) launches 0xA4 live-mined row 343 with fly > 0 (sent %d)" % a4_spell.size(),
		a4_spell.size() == 1 and a4_spell[0][1].decode_u32(2) == lk.agent_id() and a4_spell[0][1].decode_float(16) > 0.0 and a4_spell[0][1].decode_u32(20) == 343)

	# 2. Weapon equip updates 0x35 attack speed on the wire (Hammer 1.75s, Bow 2.475s, Spear 1.5s)
	var speeds := {}
	for wid_item in [["wp_hammer_r0", 1.75], ["wp_recurve_r0", 2.475], ["wp_spear_r0", 1.5]]:
		cn.bag.append({"item": wid_item[0], "wid": 29800 + speeds.size()})
		mark = log.size()
		cn.equip(cn.bag.size() - 1)
		var m35: Array = since.call(mark, 0x35)
		var got_spd: float = m35[-1][1].decode_float(6) if not m35.is_empty() else -1.0
		speeds[wid_item[0]] = got_spd
		ok("equip %s sends 0x35 attack_speed %.3f (want %.3f)" % [wid_item[0], got_spd, float(wid_item[1])],
			not m35.is_empty() and is_equal_approx(got_spd, float(wid_item[1])))

	# 3. Spear swing_start fires 0xA4 projectile (bow shaft row 143)
	mark = log.size()
	br._tap("swing_start", pl, {"attacker": pl, "target": foe, "wt": "spear", "fly": 0.5, "hit_in": 0.8})
	var a4_spear: Array = since.call(mark, 0xA4)
	ok("spear swing_start sends 0xA4 projectile row %d (sent %d)" % [int(br.cfg.shot_rows.bow), a4_spear.size()],
		a4_spear.size() == 1 and a4_spear[0][1].decode_u32(20) == int(br.cfg.shot_rows.bow))

	# 4. Per-zone enemy model coverage (all looks exist in models.json, 648 & 2896 mapped)
	var models: Dictionary = Content.data("models")
	var gf: Dictionary = Content.value("generated_foes", {})
	var df: Dictionary = Content.value("demo_foes", {})
	ok("creature_foe maps 648 -> foe49996 and 2896 -> foe45433 (both in models.json)",
		String(gf.creature_foe.get("648", "")) == "foe49996" and String(gf.creature_foe.get("2896", "")) == "foe45433" and models.has("foe49996") and models.has("foe45433"))
	for pair in [["146", 15], ["161", 7], ["145", 7]]:
		var lk_list: Array = df.looks.get(pair[0], [])
		var all_ok: bool = lk_list.all(func(k): return models.has(String(k)))
		ok("map %s demo_foes.looks has %d >= %d distinct sourced models (all in models.json: %s)" % [pair[0], lk_list.size(), int(pair[1]), str(all_ok)],
			lk_list.size() >= int(pair[1]) and all_ok)
	ok("no wire crash rules broken (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())
