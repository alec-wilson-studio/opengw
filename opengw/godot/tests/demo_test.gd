extends RefCounted
## --demotest (--mods=foes,bridge --zone=map146): the bridge's fake wire. Part 1 breaks each crash rule of wire.gd once (a
## rule that does not drop fails). Part 2 runs a whole fight through the bridge with a recorder for the udp send: 0 dropped
## messages, and the groups, levels and boss printed. Sizes: tools/wire/fmt_check.py against msgdefs.c.

const Game := preload("res://game.gd")
const Wire := preload("res://modules/bridge/wire.gd")
const Actor := preload("res://actor.gd")
const Content := preload("res://content.gd")
const GenFoes := preload("res://modules/foes/gen_foes.gd")
const Events := preload("res://events.gd")
const Skills := preload("res://skills.gd")
const SkillUser := preload("res://skill_user.gd")
const Players := preload("res://players.gd")
const Nav := preload("res://nav.gd")
const PartyAI := preload("res://party_ai.gd")
const Heroes := preload("res://modules/heroes/heroes.gd")
const TEAM := 0x666F6521
const DemoFrost := preload("res://tests/demo_frost_test.gd")
const DemoLoot := preload("res://tests/demo_loot_test.gd")
const DemoParty := preload("res://tests/demo_party_test.gd")
const DemoWarp := preload("res://tests/demo_warp_test.gd")

var fails := 0


func ok(label: String, good: bool) -> void:
	print("opengw demo: (test) %s %s" % ["ok  " if good else "FAIL", label])
	if not good:
		fails += 1


func roomy(n := 4) -> void:
	## TEST ONLY: the built zones sized at n (heroes act_party; they are 2 since cs/alone, author 11-30: the player and one hero), for a test whose subject is a hero
	## and a henchman (or two heroes) together, not the size. Once a run: a hop's next load keeps it (the gate checks the next zone's size).
	if not Content.overrides.has("act_party"):
		Content.overrides["act_party"] = Content.value("act_party").map(func(a): return a.merged({party_size = n, source = "test only"}, true) if not a.maps.is_empty() else a)


func v20(id: int, x := 100.0, y := 100.0, team := TEAM) -> Array:
	return [id, 0x20000000 | 1, 1, 5, x, y, 0, 1.0, 0.0, 1, 300.0, 1.0, 0x41400000, team, 0, 0, 0, 0, 0, 0.0, 0.0, INF, INF, 0, 0, INF, INF, 0]


func rules() -> void:
	var w := Wire.new()
	w.box = Rect2(0, 0, 1000, 1000)
	w.adopt(1)
	var t := 100.0
	ok("0x35 for the player", w.send(0, 0x35, [1, 1.33, 1.0], t))
	ok("F14 an empty NPC name drops", not w.send(0, 0x56, [1, 5, 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0], t) and w.dropped.back()[0] == "F14")
	ok("F14 a name whose first word is below 0x100 drops", not w.send(0, 0x56, [1, 5, 0, 0, 0, 0, 1, 1, 2, 0x46, 1, 0, 0, 0, 0, 0, 0], t) and w.dropped.back()[0] == "F14")
	ok("0x56 once", w.send(0, 0x56, [1, 5, 0, 0, 0, 0, 1, 1, 6, 0x108, 0x107, 0x46, 0x6F, 0x65, 0x1, 0, 0], t))
	ok("0x20 a foe", w.send(0, 0x20, v20(100), t))
	ok("F1 same id again drops", not w.send(0, 0x20, v20(100), t) and w.dropped.back()[0] == "F1")
	ok("F1 id 0 drops", not w.send(0, 0x20, v20(0), t) and w.dropped.back()[0] == "F1")
	ok("F1 0x21 on an unknown id drops", not w.send(0, 0x21, [7], t) and w.dropped.back()[0] == "F1")
	ok("F1 0x35 on an unknown id drops", not w.send(0, 0x35, [7, 1.0, 1.0], t) and w.dropped.back()[0] == "F1")
	ok("F2 0xA0 4 before 0x35 drops", not w.send(0, 0xA0, [4, 100, 1, 0], t) and w.dropped.back()[0] == "F2")
	ok("F2 0x35 with a zero float drops", not w.send(0, 0x35, [100, 0.0, 1.0], t) and w.dropped.back()[0] == "F2")
	ok("0x9F 42", w.send(0, 0x9F, [42, 100, 50], t))
	ok("0x35 for the foe", w.send(0, 0x35, [100, 1.33, 1.0], t))
	ok("milestone: 0x27 0x2B 0x25 0x2E 0x2A on a live foe go out; on an unknown id, F1", w.send(0, 0x27, [100, 288.0], t) and w.send(0, 0x2B, [100, 0.66, 4], t) and w.send(0, 0x25, [100, 1.0, 0.0, 1], t) and w.send(0, 0x2E, [100, 0.5, 2.0], t) and w.send(0, 0x2A, [100, 1.0, 1.0, 0, 0, 0], t) and not w.send(0, 0x2B, [7, 1.0, 1], t) and w.dropped.back()[0] == "F1")
	ok("milestone: a foe's 0x2B/0x25 type is 1 at any multiplier (live: NPCs 322/322; 2-9 are a player's movement keys)", Content.value("bridge", {}).speed_types.values().all(func(v): return int(v) == 1))
	ok("0xA0 4 once both are flagged", w.send(0, 0xA0, [4, 100, 1, 0], t))
	ok("F3 0x9F 42 on agent 0 drops", not w.send(0, 0x9F, [42, 0, 50], t) and w.dropped.back()[0] == "F3")
	ok("F3 0xA3 16 with cause 0 drops", not w.send(0, 0xA3, [16, 1, 0, -0.1], t) and w.dropped.back()[0] == "F3")
	ok("F3 0xF1 on agent 0 drops", not w.send(0, 0xF1, [0, 16], t) and w.dropped.back()[0] == "F3")
	ok("F4 0xA2 34 on an unborn agent is kept by id", w.send(0, 0xA2, [34, 555, 0.5], t))
	ok("F4 0x9F 42 on an unborn agent drops", not w.send(0, 0x9F, [42, 555, 5], t) and w.dropped.back()[0] == "F4")
	ok("F5 0x20 outside the box drops", not w.send(0, 0x20, v20(101, 5000.0, 5.0), t) and w.dropped.back()[0] == "F5")
	ok("F5 0x20 at inf drops", not w.send(0, 0x20, v20(101, INF, INF), t) and w.dropped.back()[0] == "F5")
	ok("F5 0x20 at nan drops", not w.send(0, 0x20, v20(101, NAN, 5.0), t) and w.dropped.back()[0] == "F5")
	ok("F6 0xD9 slot 8 drops", not w.send(0, 0xD9, [1, 8, 5, 0], t) and w.dropped.back()[0] == "F6")
	ok("F32 0xD9 on the player's own agent goes before any hand-back", w.send(0, 0xD9, [1, 0, 5, 0], t))
	ok("F32 0x22 handing control back to the player's own agent", w.send(0, 0x22, [1, 1], t))
	ok("F32 a 0xD9 on him within back_hold of it drops (spec: his K window asserts 'inventory', ItCliApi 488)", not w.send(0, 0xD9, [1, 0, 5, 0], t + w.back_hold * 0.5) and w.dropped.back()[0] == "F32")
	ok("F32 after back_hold it goes", w.send(0, 0xD9, [1, 0, 5, 0], t + w.back_hold))
	ok("F7 0xE4 skill id with the top bits set drops", not w.send(0, 0xE4, [1, 0xF123, 0], t) and w.dropped.back()[0] == "F7")
	ok("F8 0xEE index 15 drops", not w.send(0, 0xEE, [15, 1], t) and w.dropped.back()[0] == "F8")
	ok("F9 0x5E channel 8 drops", not w.send(0, 0x5E, [5, 8], t) and w.dropped.back()[0] == "F9")
	ok("F9 0x5E id with the top bits set drops", not w.send(0, 0x5E, [0xF000, 3], t) and w.dropped.back()[0] == "F9")
	ok("F10 0x57 before its 0x56 drops", not w.send(0, 0x57, [9, 2] + [0, 0, 0, 0, 0, 0, 0, 0, 0], t) and w.dropped.back()[0] == "F10")
	ok("F11 (F-1): a 0x29 two seconds after 0x20 goes (a walk the client loses that soon is the bridge's to send again, not the wire's to drop)", w.send(0, 0x29, [100, 50.0, 50.0, 0, 0], t + 2.0))
	ok("0x29 six seconds after 0x20", w.send(0, 0x29, [100, 50.0, 50.0, 0, 0], t + 6.0))
	ok("F5 0x29 outside the box drops", not w.send(0, 0x29, [100, -50.0, 50.0, 0, 0], t + 7.0) and w.dropped.back()[0] == "F5")
	ok("F13 a float in v[14] above the one in v[12] drops", not w.send(0, 0x20, _with(v20(102), 14, 0x42000000), t) and w.dropped.back()[0] == "F13")
	ok("F13 class 3 drops", not w.send(0, 0x20, _with(v20(102), 2, 3), t) and w.dropped.back()[0] == "F13")
	ok("F27 class 2 (a gadget) with no 0x107 for its model drops", not w.send(0, 0x20, _with(v20(102), 2, 2), t) and w.dropped.back()[0] == "F27")
	var shot := [100, 50.0, 50.0, 0, 0.4, 143, 1, 1]
	ok("0xA4 a live shooter, a finite point, a row the client has, a flight above 0", w.send(0, 0xA4, shot, t))
	ok("F1 0xA4 from an unknown agent drops", not w.send(0, 0xA4, _with(shot.duplicate(), 0, 777), t) and w.dropped.back()[0] == "F1")
	ok("F15 0xA4 row above 0x81C drops", not w.send(0, 0xA4, _with(shot.duplicate(), 5, 0x81D), t) and w.dropped.back()[0] == "F15")
	ok("F5 0xA4 flight 0 drops", not w.send(0, 0xA4, _with(shot.duplicate(), 4, 0.0), t) and w.dropped.back()[0] == "F5")
	ok("F5 0xA4 at a point outside the box drops", not w.send(0, 0xA4, _with(shot.duplicate(), 1, 5000.0), t) and w.dropped.back()[0] == "F5")
	ok("F5 0xA4 at nan drops", not w.send(0, 0xA4, _with(shot.duplicate(), 2, NAN), t) and w.dropped.back()[0] == "F5")
	ok("0xA4 row 0x81C itself passes", w.send(0, 0xA4, _with(shot.duplicate(), 5, 0x81C), t))
	ok("0xF1 dead", w.send(0, 0xF1, [100, 16], t))
	ok("0x21 once", w.send(0, 0x21, [100], t))
	ok("F1 0x21 twice drops", not w.send(0, 0x21, [100], t) and w.dropped.back()[0] == "F1")
	ok("F1 0x20 on a removed id drops (ids are never reused)", not w.send(0, 0x20, v20(100), t) and w.dropped.back()[0] == "F1")
	hero_rules()
	look_rules()


func look_rules() -> void:
	## The look's crash rules (ledger F20, F21 below) on the fake wire: 0xAE needs a live agent, an earlier 0x56 for its npc, and its 0x57 when that 0x56 has flag 4.
	var w := Wire.new()
	w.box = Rect2(0, 0, 1000, 1000)
	var t := 100.0
	var shell := [902, 141267, 0, 1677721600, 0, 4, 1, 2, 2, 0x108, 0x107, 0, 0, 0, 0, 0, 0]
	ok("F1 0xAE on an agent that is not live drops", not w.send(0, 0xAE, [1, 902], t) and w.dropped.back()[0] == "F1")
	ok("F40 0xAC on an agent that is not live drops", not w.send(0, 0xAC, [1, 1], t) and w.dropped.back()[0] == "F40")
	w.adopt(1)
	ok("0xAC on a live agent", w.send(0, 0xAC, [1, 1], t))
	ok("F21 0xAE before any 0x56 for its npc drops", not w.send(0, 0xAE, [1, 902], t) and w.dropped.back()[0] == "F21")
	ok("0x56 with flag 4", w.send(0, 0x56, shell, t))
	ok("F21 0xAE before the 0x57 that flag 4 owes drops", not w.send(0, 0xAE, [1, 902], t) and w.dropped.back()[0] == "F21")
	ok("0x57 for the npc", w.send(0, 0x57, [902, 1, 116647, 0, 0, 0, 0, 0, 0, 0], t))
	ok("0xAE after both", w.send(0, 0xAE, [1, 902], t))
	ok("0xAE 0 (the human back) needs no npc", w.send(0, 0xAE, [1, 0], t))
	ok("F21 0xAE for an npc never sent drops", not w.send(0, 0xAE, [1, 903], t) and w.dropped.back()[0] == "F21")
	ok("a flag-0 0x56 owes no 0x57: its 0xAE passes", w.send(0, 0x56, _with(_with(shell.duplicate(), 0, 903), 5, 0), t) and w.send(0, 0xAE, [1, 903], t))


func hero_rules() -> void:
	## The hero's crash rules (ledger F16, F17) and its order on the fake wire; each rule is broken once and must drop.
	var w := Wire.new()
	w.box = Rect2(0, 0, 1000, 1000)
	var t := 100.0
	var pad := []  # the name's string_16[32]: a length (3), three chars, zeros after
	pad.resize(29)
	pad.fill(0)
	var hero := [3, 2, 3, 0, 82023, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 65, 66, 67] + pad
	ok("F16 0x72 before any 0x74 drops", not w.send(0, 0x72, [3, 90, 0, 1], t) and w.dropped.back()[0] == "F16")
	ok("F18 0x74 with a zero first file id drops", not w.send(0, 0x74, _with(hero.duplicate(), 4, 0), t) and w.dropped.back()[0] == "F18")
	ok("F16 0x74 with hero id 0x100 drops", not w.send(0, 0x74, _with(hero.duplicate(), 0, 0x100), t) and w.dropped.back()[0] == "F16")
	ok("0x74 first", w.send(0, 0x74, hero, t))
	ok("0x20 the hero with the player's token", w.send(0, 0x20, v20(90, 100.0, 100.0, 0xBAADF00D), t))
	ok("F1 0x37 on an unknown agent drops", not w.send(0, 0x37, [91, 0, 0], t) and w.dropped.back()[0] == "F1")
	ok("F17 0x72 without the agent's 0x37 drops", not w.send(0, 0x72, [3, 90, 0, 1], t) and w.dropped.back()[0] == "F17")
	ok("0x37 once", w.send(0, 0x37, [90, 0, 0], t))
	ok("F17 a second 0x37 for the agent drops", not w.send(0, 0x37, [90, 0, 0], t) and w.dropped.back()[0] == "F17")
	ok("F16 0x72 with behaviour 3 drops", not w.send(0, 0x72, [3, 90, 0, 3], t) and w.dropped.back()[0] == "F16")
	ok("F16 0x72 for a hero with no 0x74 drops", not w.send(0, 0x72, [4, 90, 0, 1], t) and w.dropped.back()[0] == "F16")
	ok("F1 0x72 for an unknown agent drops", not w.send(0, 0x72, [3, 91, 0, 1], t) and w.dropped.back()[0] == "F1")
	ok("F31 0x72 whose inventory id names no stream (0) drops (spec: her K-window tab asserts 'inventory', ItCliApi 488)", not w.send(0, 0x72, [3, 90, 0, 1], t) and w.dropped.back()[0] == "F31")
	ok("F29 0x144 for the fork's own stream (1) drops", not w.send(0, 0x144, [1, 1], t) and w.dropped.back()[0] == "F29")
	ok("F29 0x144 not a hero's (is_hero 0) drops", not w.send(0, 0x144, [0x103, 0], t) and w.dropped.back()[0] == "F29")
	ok("0x144 her stream (0x103, is_hero 1)", w.send(0, 0x144, [0x103, 1], t))
	ok("F30 a second 0x144 for the same stream drops (0x7da)", not w.send(0, 0x144, [0x103, 1], t) and w.dropped.back()[0] == "F30")
	ok("F31 0x72 naming a stream never opened drops", not w.send(0, 0x72, [3, 90, 0x104, 1], t) and w.dropped.back()[0] == "F31")
	ok("0x72 after 0x74, 0x37 and her 0x144", w.send(0, 0x72, [3, 90, 0x103, 1], t))
	ok("F1 0x1C3 on an unknown agent drops", not w.send(0, 0x1C3, [0, 0, 91, 3, 2], t) and w.dropped.back()[0] == "F1")
	ok("0x1C3 last", w.send(0, 0x1C3, [0, 0, 90, 3, 2], t))
	ok("F16 0x62 with behaviour 3 drops", not w.send(0, 0x62, [90, 3], t) and w.dropped.back()[0] == "F16")
	ok("F1 0x62 on an unknown agent drops", not w.send(0, 0x62, [91, 1], t) and w.dropped.back()[0] == "F1")
	ok("0x62", w.send(0, 0x62, [90, 2], t))
	ok("F1 0x63 on a target that is not live drops", not w.send(0, 0x63, [90, 77], t) and w.dropped.back()[0] == "F1")
	ok("0x63 with target 0 (clear)", w.send(0, 0x63, [90, 0], t))
	ok("F5 0x66 outside the box drops", not w.send(0, 0x66, [90, 5000.0, 5.0, 0], t) and w.dropped.back()[0] == "F5")
	ok("F5 0x66 with one infinite float drops", not w.send(0, 0x66, [90, INF, 5.0, 0], t) and w.dropped.back()[0] == "F5")
	ok("0x66 in the box, and +inf +inf clears", w.send(0, 0x66, [90, 50.0, 50.0, 0], t) and w.send(0, 0x66, [90, INF, INF, 0], t))
	ok("F5 0x67 outside the box drops", not w.send(0, 0x67, [5000.0, 5.0, 0], t) and w.dropped.back()[0] == "F5")
	ok("0x67 in the box, and +inf +inf clears", w.send(0, 0x67, [50.0, 50.0, 0], t) and w.send(0, 0x67, [INF, INF, 0], t))


func _with(v: Array, i: int, x) -> Array:
	v[i] = x
	return v


func fight(t, mode: String) -> void:
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	var rec := {}
	var log := []
	var dead := []  # [agent, the 0xF1 16 or 0x26 value], in send order
	var said := []  # the 0x5D lines' text
	var flags56 := []  # each foe kind's 0x56 flags (field 5; npc ids below 900 are foes)
	var shipped_flags: int = int(node.cfg.get("foe_npc_flags", -1))  # the row as shipped; rh4 (8) drew the foes bare in 3 of 5 fights, rh3 (0) in none: milestone
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void:
		rec[h] = int(rec.get(h, 0)) + 1
		log.append(h)
		if h == 0x56 and bytes.decode_u32(2) < 900:
			flags56.append(bytes.decode_u32(22))
		if h == 0xF1 and bytes.decode_u32(6) == 16 or h == 0x26:
			dead.append([h, bytes.decode_u32(2), bytes[6] if h == 0x26 else 16])
		if h == 0x5D:  # a chat line's text: the u16s after 0x108, 0x107, up to the 1
			said.append(said_of(bytes))
	node.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var line: String = String(node.cfg.seed_line).format({seed = Game.rng.seed})
	ok("decision 6: the load says the run's seed in chat, worded to type back (%s)" % str(said), said.has(line) and line.contains("--seed=%d" % Game.rng.seed))
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p)
	var groups := []
	for a in foes:
		if a.group.is_empty() or a.group[0] == a:
			groups.append(a.group if a.group else [a])
	print("opengw demo: (test) %d foes in %d groups, levels %s, bosses %d, agents sent %d, unmodelled %d" % [foes.size(), groups.size(),
		str(foes.map(func(a): return a.level).reduce(func(acc, l): return acc if l in acc else acc + [l], [])), foes.filter(func(a): return a.has_meta("boss")).size(),
		node.agents.size(), node.unmodelled])
	ok("milestone: every foe kind's 0x56 carries the foe_npc_flags row (%s)" % str(flags56), not flags56.is_empty() and flags56.all(func(f): return f == shipped_flags))
	ok("milestone: the shipped foe_npc_flags row is 0 (rh3: every foe drawn; rh4 at 8: 3 of 5 fights bare) (%d)" % shipped_flags, shipped_flags == 0)
	ok("every foe has a model: unmodelled %d" % node.unmodelled, node.unmodelled == 0)
	var gen: Array = foes.filter(func(a): return a.id == "gen_foe")
	var start := Game.to_ref(p.global_position)
	var bossg: Array = groups.filter(func(g): return g.any(func(a): return a.has_meta("boss")))
	var far: int = groups.filter(func(g): return bossg and Game.to_ref(g[0].global_position).distance_to(start) > Game.to_ref(bossg[0][0].global_position).distance_to(start) + 1.0).size()  # groups farther than the boss's
	ok("placed foes are off: every hostile is generated", gen.size() == foes.size())
	ok("4 to 6 groups (%d)" % groups.size(), groups.size() >= 4 and groups.size() <= 6)
	ok("foes at the map's own levels (B1-3, the cap is off): none above L5 but the boss (L6, B7), a level above 3 is drawn (%s)" % str(foes.map(func(a): return a.level).max()), foes.all(func(a): return a.level <= 5 or a.has_meta("boss")) and foes.any(func(a): return a.level > 3))
	ok("one boss group, among the boss row's farthest spots (%d farther)" % far, bossg.size() == 1 and far < int(GenFoes.demo().boss[str(int(t.m._maps[t.m._zone_id].ref_map_id))].spots))
	ok("no healer among the foes %s" % str(foes.filter(func(a): return int(a.get_meta("creature_profession", 0)) == 3).map(func(a): return a.display_name)), foes.all(func(a): return int(a.get_meta("creature_profession", 0)) != 3))
	var seen: String = str(groups.map(func(g): var r := Game.to_ref(g[0].global_position); return "%dx%d at (%.0f, %.0f) d%.0f%s" % [g.size(), g[0].level, r.x - start.x, r.y - start.y, r.distance_to(start), " BOSS" if g.any(func(a): return a.has_meta("boss")) else ""]))
	print("opengw demo: (test) groups from the player (game units, x east, y north): %s" % seen)
	var mid_int := int(t.m._maps[t.m._zone_id].ref_map_id)
	var mid := str(mid_int)
	var dm: Dictionary = GenFoes.demo()
	var clear_spawn := float(Content.value("generated_foes", {}).get("clear_spawn", 0.0))
	var non_boss_groups: Array = groups.filter(func(g): return not g.any(func(a): return a.has_meta("boss")))
	var min_non_boss_d: float = non_boss_groups.map(func(g): return Game.to_ref(g[0]._home if g[0]._home != Vector3.ZERO else g[0].global_position).distance_to(start)).min() if not non_boss_groups.is_empty() else 0.0
	ok("every non-boss group spawns >= clear_spawn (%.0f u) from start (min %.0f u)" % [clear_spawn, min_non_boss_d],
		not non_boss_groups.is_empty() and min_non_boss_d >= clear_spawn - 1.0)
	var non_boss_foes: Array = foes.filter(func(a): return not a.has_meta("boss"))
	var op_row: Dictionary = dm.get("opening", {}).get(mid, {})
	var op_active: bool = not op_row.is_empty() and Content.knob("foe_opening") > 0
	var lvl_ok: bool = non_boss_foes.all(func(a): return int(a.level) == int(op_row.level)) if op_active else non_boss_foes.all(func(a): return int(a.level) >= 0 and int(a.level) <= 5)
	ok("non-boss foe levels match %s bounds (%s)" % ["opening L%d" % int(op_row.get("level", 0)) if op_active else "zone L0..5", str(non_boss_foes.map(func(a): return a.level))],
		not non_boss_foes.is_empty() and lvl_ok)
	var boss_row: Dictionary = dm.get("boss", {}).get(mid, {})
	var draw1: Dictionary = GenFoes.boss_draw(Game.rng.seed, mid_int, boss_row, groups.size())
	var draw2: Dictionary = GenFoes.boss_draw(Game.rng.seed, mid_int, boss_row, groups.size())
	var boss_actor = bossg[0].filter(func(a): return a.has_meta("boss"))[0] if not bossg.is_empty() else null
	ok("deterministic seed %d: boss draw reproducible (%s) and matches spawned boss creature %s" % [Game.rng.seed, str(draw1), str(boss_actor.get_meta("creature", -1) if boss_actor != null else -1)],
		draw1 == draw2 and boss_actor != null and int(boss_actor.get_meta("creature", -1)) == int(draw1.creature)
		and groups.all(func(g): return not g.is_empty()))
	print("opengw demo: (test) boss group %s" % str(bossg.map(func(g): return g.map(func(a): return "%s L%d %d hp" % [a.display_name, a.level, a.max_health]))))
	foes.sort_custom(func(x, y): return p.dist(x) < p.dist(y))
	var weak := groups.filter(func(g): return not g.any(func(a): return a.has_meta("boss")))  # "one group": the one with the least health
	weak.sort_custom(func(x, y): return x.reduce(func(s, a): return s + a.max_health, 0) < y.reduce(func(s, a): return s + a.max_health, 0))
	var grp: Array = bossg[0] if mode == "boss" and bossg else (weak[0] if weak else foes[0].group)
	if grp.is_empty():
		grp = [foes[0]]
	p.global_position = p.nearest_walkable(grp[0].global_position + Vector3(8, 0, 0))
	p.reset_physics_interpolation()
	var secs := 0.0
	while secs < 120.0 and p.health > 0 and grp.any(func(a): return a.alive()):
		if p.foe == null or not p.foe.alive():
			var live: Array = grp.filter(func(a): return a.alive())
			live.sort_custom(func(x, y): return p.dist(x) < p.dist(y))
			p.foe = live[0]
			p.attack()
		await t.get_tree().create_timer(0.5).timeout
		secs += 0.5
	await t.get_tree().create_timer(1.0).timeout
	var end := "WIN" if p.health > 0 and not grp.any(func(a): return a.alive()) else ("LOSS" if p.health <= 0 else "unfinished")
	print("opengw demo: (test) fight %s after %.0f s: you %d/%d, group %s; sent %s" % [end, secs, p.health, p.max_health,
		str(grp.map(func(a): return "L%d %d/%d" % [a.level, a.health, a.max_health])), str(rec)])
	ok("0 dropped in the whole fight (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())
	ok("milestone: a 0x27 base speed went with the spawns (%s)" % str(rec.get(0x27, 0)), rec.get(0x27, 0) >= 1)
	ok("spawn, attack, hit and death went out", rec.has(0x56) and rec.has(0x20) and rec.has(0xA0) and rec.has(0xA3) and rec.has(0xF1))
	var kills := range(dead.size()).filter(func(i): return dead[i][0] == 0xF1 and dead[i][1] >= 100 and dead[i][1] != int(node.ally.id))
	ok("each foe's death 0xF1 [id, 16] goes with 0x26 [id, 8], as at every kill in protocol notes and 3 (%d kills: %s)" % [kills.size(), str(dead.slice(0, 6))],
		(mode == "boss" or not kills.is_empty()) and kills.all(func(i): return i + 1 < dead.size() and dead[i + 1] == [0x26, dead[i][1], 8]))
	ok("the fight ended" + ("" if mode == "boss" else " in a win"), end != "unfinished" if mode == "boss" else end == "WIN")


func said_of(b: PackedByteArray) -> String:
	## A 0x5D chat line's text: the u16s after the literal's 0x108, 0x107, up to its 1.
	var chars := PackedInt32Array()
	for o in range(10, b.size() - 1, 2):
		if b.decode_u16(o) == 1:
			break
		chars.append(b.decode_u16(o))
	return chars.to_byte_array().get_string_from_utf32()


func press_dg(skill: int, tgt: int, inst: int, h := 0x46) -> PackedByteArray:
	## A skill press (0x46, or the cast header h): the skill, the instance, the target, then its one spare byte.
	return dg(h, [["u", skill], ["u", inst], ["u", tgt], ["b", 0]])


func tg(b: PackedByteArray) -> PackedByteArray:
	## The relay's u16 tag on a client datagram: the sender's OT player id (the one entry's).
	var w := maxi(1, int(Players.local().wire_player))  # before its 0x90: OT's first player (0 is the world, refused)
	return b + PackedByteArray([w & 0xFF, w >> 8, 0, 0, 0, 0])  # the u16 player, then the u32 instance (milestone)


func stream(t) -> void:
	## --demotest=stream (milestone): the real TCP wire against a relay that stops reading. A TCPServer accepts and holds its reads. (1) A client frame split at every byte, and two bytes of the next one
	## left staged, is whole at the bridge (bad_in counts it); the staged bytes are the STATIC inbound buffer's and survive the node. (2) 40 MB of frames are sent past what the kernel keeps: the engine
	## frame never stalls, the engine buffer PEAKED above 0 (the proof the kernel was full, so the test is not passing on a buffer that took it all), the Bridge node is freed with the buffer non-empty (a
	## zone reload), and once the relay reads, every frame is there once in order. Red when the send buffer is per node: the freed node takes its frames with it.
	var br = t.m.get_node("Bridge")
	var B := preload("res://modules/bridge/bridge_node.gd")
	var server := TCPServer.new()
	ok("a test relay listens", server.listen(0, "127.0.0.1") == OK)
	B._lose()
	B._wire_port = server.get_local_port()
	B._wire_on = true
	B._conn.disconnect_from_host()
	B._retry_at = 0.0
	B.peak = 0
	br.wire.sink = B._queue
	var peer: StreamPeerTCP = null
	var waited := 0.0
	while peer == null and waited < 10.0:
		await t.get_tree().process_frame
		waited += t.get_process_delta_time()
		if server.is_connection_available():
			peer = server.take_connection()
	ok("the engine connected to the relay (%.1f s)" % waited, peer != null)
	if peer == null:
		return
	# (1) the inbound split: frames of an unknown header, which the bridge counts in bad_in
	var bad0: int = br.bad_in
	var junk := PackedByteArray([0xEE, 0xEE, 1, 2, 3, 4, 5, 6, 7, 8])  # header 0xEEEE: not in in_sizes
	var f := PackedByteArray()
	f.resize(4)
	f.encode_u32(0, junk.size())
	f.append_array(junk)
	for rep in 3:
		for k in f.size():
			peer.put_data(f.slice(k, k + 1))
			for _i in 2:
				await t.get_tree().physics_frame
	for _i in 10:
		await t.get_tree().physics_frame
	ok("three frames written a byte at a time are whole: bad_in +%d" % (br.bad_in - bad0), br.bad_in - bad0 == 3)
	peer.put_data(f.slice(0, 2))  # the head of a fourth, left staged
	for _i in 600:  # until the bytes are read (a deadline, not a count of frames)
		await t.get_tree().process_frame
		if B._ibuf.size() - B._ioff >= 2:
			break
	ok("two bytes of a frame are staged in the static inbound buffer (%d)" % (B._ibuf.size() - B._ioff), B._ibuf.size() - B._ioff == 2)
	# (2) the outbound burst past the kernel buffers, the relay not reading
	var body := PackedByteArray()
	body.resize(1000)
	var total := 40000
	var frames0 := Engine.get_process_frames()
	var started := Time.get_ticks_msec()
	for i in total:
		body.encode_u32(0, i)
		B._queue(0, body)
		if i % 4000 == 3999:
			await t.get_tree().process_frame
	for _i in 30:
		await t.get_tree().process_frame
	var peaked: int = B.peak
	var held: int = B._obuf.size()
	ok("the engine frames kept going while the relay held its reads (%d frames in %d ms)" % [Engine.get_process_frames() - frames0, Time.get_ticks_msec() - started], Engine.get_process_frames() - frames0 >= 40)
	ok("the engine buffer peaked above 0 (%d B, %d B still waiting): the kernel buffers were full" % [peaked, held], peaked > 0 and held > 0)
	br.queue_free()  # a zone reload frees the node with the buffer non-empty
	for _i in 3:
		await t.get_tree().process_frame
	ok("the buffer outlived the node (%d B)" % B._obuf.size(), B._obuf.size() > 0 and B._ibuf.size() - B._ioff == 2)
	var buf := PackedByteArray()
	var got := 0
	var in_order := true
	var deadline := Time.get_ticks_msec() + 60000
	while got < total and Time.get_ticks_msec() < deadline:
		B._pump()
		peer.poll()
		var n := peer.get_available_bytes()
		if n > 0:
			buf.append_array(peer.get_partial_data(n)[1])
		var off := 0
		while buf.size() - off >= 4:
			var len := buf.decode_u32(off)
			if buf.size() - off < 4 + len:
				break
			if len == 1000:  # the bridge's own frames (the foes it sends meanwhile) are in the stream too, other lengths
				if buf.decode_u32(off + 4) != got:
					in_order = false
				got += 1
			off += 4 + len
		if off > 0:
			buf = buf.slice(off)
		if n == 0:
			await t.get_tree().process_frame
	ok("all %d frames reached the relay, once, in order (%d)" % [total, got], got == total and in_order)
	ok("the send buffer is empty at the end (%d B)" % B._obuf.size(), B._obuf.size() == 0)
	B._wire_on = false
	B._conn.disconnect_from_host()
	B._lose()


func pair(t) -> void:
	## --demotest=pair (milestone; run by tools/demo/pairtest.sh against the REAL fork, not in the suite): the engine's own connection reaches the relay that is already up with no client and no instance
	## (the listener starts with the fork process), within a bound, and stays up through its first frames.
	var B := preload("res://modules/bridge/bridge_node.gd")
	var waited := 0.0
	while B._conn.get_status() != StreamPeerTCP.STATUS_CONNECTED and waited < 20.0:
		await t.get_tree().create_timer(0.1).timeout
		waited += 0.1
	ok("the engine is connected to the real relay (%.1f s)" % waited, B._conn.get_status() == StreamPeerTCP.STATUS_CONNECTED)
	await t.get_tree().create_timer(2.0).timeout
	ok("and stays connected through its first frames (backlog %d B)" % B._obuf.size(), B._conn.get_status() == StreamPeerTCP.STATUS_CONNECTED)


func heroloss_rule(br) -> bool:
	var a: int = br._next_agent + 5000
	br.wire.send(br.WORLD, 0x20, br._npc_v(a, 0, br.box.get_center(), 0, 0.0, 0.0, 1.0, 0), Actor.game_s())
	var n: int = br.wire.dropped.size()
	var sent: bool = br.wire.send(br.WORLD, 0xDA, [a, 8] + range(8).map(func(_i): return 1) + [8] + range(8).map(func(_i): return 0) + [1], Actor.game_s())
	var ruled: bool = br.wire.dropped.size() == n + 1 and br.wire.dropped[n][0] == "F19"
	var hp: bool = br.wire.send(br.WORLD, 0x9C, [a, 100], Actor.game_s())
	var v9f: bool = br.wire.send(br.WORLD, 0x9F, [41, a, 20], Actor.game_s())
	ruled = ruled and not hp and not v9f and br.wire.dropped.size() == n + 3 and br.wire.dropped[n + 1][0] == "F19" and br.wire.dropped[n + 2][0] == "F19"
	br.wire.dropped.clear()
	return not sent and ruled


func lk(b):
	## The one player's Link on bridge node b.
	return b.links[Players.local().id]


func cards_sent(log: Array, mark: int) -> Array:
	## spec: the cards of the last tome dialog sent since mark (0xD7 [n, ids]; tome_page.gd), [] when none.
	var d7: Array = log.slice(mark).filter(func(e): return e[0] == 0xD7)
	return [] if d7.is_empty() else range(d7[-1][1].decode_u32(2)).map(func(i): return d7[-1][1].decode_u32(6 + 4 * i))


func boss_rows(log: Array, me: int, boss := 0) -> Dictionary:
	## spec fix (rev out-b13tb1: createParam.bossCount asserts the client on a 0xD4 with no boss row): each 0xD4 in log, and those with no 0xD8 [n >= 1, me, ...] since the
	## last 0xD4 before it (0xD4 empties the list, 00812900). {opens, bad: the bad ones' log indices}.
	var opens := 0
	var bad := []
	var row := false
	for i in log.size():
		if log[i][0] == 0xD8:
			row = row or (log[i][1].decode_u32(2) >= 1 and (log[i][1].decode_u32(6) == me or (boss > 0 and log[i][1].decode_u32(6) == boss)))  # fix/loot: or the fallen boss (tome_page.gd boss_row)
		elif log[i][0] == 0xD4:
			opens += 1
			if not row:
				bad.append(i)
			row = false
	return {opens = opens, bad = bad}


func dg(h: int, vals: Array) -> PackedByteArray:
	## A client datagram: u16 header, then u32 / f32 (floats) / u16 / u8 per value (a [kind, value] pair).
	var s := StreamPeerBuffer.new()
	s.put_u16(h)
	for v in vals:
		match v[0]:
			"f": s.put_float(v[1])
			"u": s.put_u32(v[1])
			"h": s.put_u16(v[1])
			"b": s.put_u8(v[1])
	return s.data_array


func _no_res(node) -> Array:
	## B1-7: the allies of the bridge node lose the resurrection signet from their AI's bar, so a row about the player's own fall is not undone by her raise.
	## -> [skills, bar] of each, for _res_back.
	var saved := []
	for mem in node.party:
		if is_instance_valid(mem.actor) and mem.actor.has_node("PartyAI"):
			var sk = mem.actor.get_node("PartyAI").skills
			saved.append([sk, sk.bar])
			sk.bar = sk.bar.filter(func(i): return int(i) != 2)
	return saved


func _res_ready(node) -> void:
	## B1-6: the allies' resurrection signet is ready again (it recharges only with a new area).
	for mem in node.party:
		if is_instance_valid(mem.actor) and mem.actor.has_node("PartyAI"):
			mem.actor.get_node("PartyAI").skills._recharge[2] = 0.0


func _res_back(saved: Array) -> void:
	for x in saved:
		x[0].bar = x[1]


func full(t) -> void:
	## T5 end to end over the fake wire: walk, kill (0x26 then 0x33), xp, level, die, restart, clear. Reads the wire log, no client.
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []  # [header, bytes, game s]
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes, Actor.game_s()])
	node.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var at := func(h: int, from := 0) -> int:  # index of the first message with this header from `from`, -1 none
		for i in range(from, log.size()):
			if log[i][0] == h:
				return i
		return -1
	var start := Game.to_ref(p.global_position)
	node._datagram(tg(dg(0x3E, [["f", start.x + 400.0], ["f", start.y], ["u", 0]])), Actor.game_s())
	node._datagram(tg(PackedByteArray([0x3E, 0])), Actor.game_s())
	await t.get_tree().create_timer(4.0).timeout
	ok("0x3E walks the player (%.0f units); a short datagram is refused (%d)" % [Game.to_ref(p.global_position).distance_to(start), node.bad_in], Game.to_ref(p.global_position).distance_to(start) > 50.0 and node.bad_in == 1)
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p)
	var groups := []
	for a in foes:
		if a.group.is_empty() or a.group[0] == a:
			groups.append(a.group if a.group else [a])
	var bossg: Array = groups.filter(func(g): return g.any(func(a): return a.has_meta("boss")))[0]
	var weak := groups.filter(func(g): return not g.any(func(a): return a.has_meta("boss")))
	weak.sort_custom(func(x, y): return x.reduce(func(s, a): return s + a.max_health, 0) < y.reduce(func(s, a): return s + a.max_health, 0))
	var grp: Array = weak[0]
	p.global_position = p.nearest_walkable(grp[0].global_position + Vector3(8, 0, 0))
	p.reset_physics_interpolation()
	p.global_position = p.nearest_walkable(grp[0].global_position + Vector3(25, 0, 0))  # about 1000 units out: the engine walks the player in
	p.reset_physics_interpolation()
	await t.get_tree().create_timer(0.5).timeout
	node._datagram(tg(dg(0x26, [["u", 99999], ["b", 0]])), Actor.game_s())
	ok("0x26 naming no agent attacks nobody", p.foe == null)
	node._datagram(tg(dg(0x26, [["u", int(node.agents[grp[0].get_instance_id()].id)], ["b", 0]])), Actor.game_s())
	await t.get_tree().create_timer(1.5).timeout
	node._datagram(tg(dg(0x3E, [["f", start.x], ["f", start.y], ["u", 0]])), Actor.game_s())  # clicks away: walk_to drops attacking, the foe stays set
	await t.get_tree().create_timer(0.5).timeout
	var nclick: int = log.filter(func(e): return e[0] == 0x29 and e[1].decode_u32(2) == 1).size()
	await t.get_tree().create_timer(3.0).timeout
	ok("walk-off: no 0x29 for the player after a click away from the foe (%d)" % (log.filter(func(e): return e[0] == 0x29 and e[1].decode_u32(2) == 1).size() - nclick), log.filter(func(e): return e[0] == 0x29 and e[1].decode_u32(2) == 1).size() == nclick)
	p.global_position = p.nearest_walkable(grp[0].global_position + Vector3(25, 0, 0))
	p.reset_physics_interpolation()
	var xp0: int = Game.me.xp
	var n29: int = log.filter(func(e): return e[0] == 0x29 and e[1].decode_u32(2) == 1).size()
	var secs := 0.0
	var first := true
	while secs < 120.0 and p.health > 0 and grp.any(func(a): return a.alive()):
		var live: Array = grp.filter(func(a): return a.alive())
		live.sort_custom(func(x, y): return p.dist(x) < p.dist(y))
		if first:  # the first order names the foe (0x26); the rest are bare-hand (0x33)
			node._datagram(tg(dg(0x26, [["u", int(node.agents[live[0].get_instance_id()].id)], ["b", 0]])), Actor.game_s())
			first = false
		elif p.foe == null or not p.foe.alive():
			node._datagram(tg(dg(0x33, [["u", int(node.agents[live[0].get_instance_id()].id)]])), Actor.game_s())
		await t.get_tree().create_timer(0.5).timeout
		secs += 0.5
	await t.get_tree().create_timer(1.0).timeout
	ok("kill: the group is down after %.0f s, you %d/%d" % [secs, p.health, p.max_health], p.health > 0 and not grp.any(func(a): return a.alive()))
	ok("walk-in: 0x29 for the player went out while the engine walked it to the foe (%d)" % (log.filter(func(e): return e[0] == 0x29 and e[1].decode_u32(2) == 1).size() - n29), log.filter(func(e): return e[0] == 0x29 and e[1].decode_u32(2) == 1).size() > n29)
	var kit := []
	for k in range(1, 11):
		Game.me.look.profession = k
		var w: Dictionary = load("res://player.gd").weapon()
		kit.append("%d %s %s %s" % [k, w.get("id"), w.get("weapon_type"), w.get("range_inches")])
	Game.me.look.profession = 1
	ok("each of the ten has its starter weapon with a reach: %s" % str(kit), kit.size() == 10 and not kit.any(func(x): return "<null>" in x or " null" in x or x.ends_with(" 0")))
	var r0: float = lk(node).ready_at
	var bad0: int = node.bad_in
	lk(node).ready_at = -1.0
	node._datagram(tg(PackedByteArray([144, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])), Actor.game_s())  # 19 B: the old form
	node._datagram(tg(dg(0x90, [["u", 0], ["u", 0], ["u", 0], ["u", 0], ["b", 0], ["b", 0], ["b", 0], ["b", 0], ["b", 0]]).slice(0, 19) + PackedByteArray([0, 1, 0, 0, 0])), Actor.game_s())  # byte 19 = 0
	ok("0x90 refused: a 19 B form and profession 0 start nothing (%d refused)" % (node.bad_in - bad0), lk(node).ready_at < 0.0 and node.bad_in == bad0 + 2)
	var t90 := Actor.game_s()
	node._datagram(tg(dg(0x90, [["u", 0], ["u", 0], ["u", 0], ["u", 0], ["b", 0], ["b", 0], ["b", 0], ["b", 0], ["b", 0]]).slice(0, 19) + PackedByteArray([1, 2, 0, 0, 0])), t90)
	ok("0x90: the first send is due within live's 50 ms of it, not after a wait (ready in %.2f s; milestone)" % (lk(node).ready_at - t90), lk(node).ready_at - t90 <= 0.05)
	ok("0x90 with profession 1 starts it, the player is a Warrior and takes OT's agent id", lk(node).ready_at >= 0.0 and Game.profession() == 1 and int(Players.local().wire_agent) == 2)
	Players.local().wire_agent = 1
	lk(node).ready_at = r0
	var wp: Dictionary = load("res://player.gd").weapon()
	ok("warrior: the player's weapon is melee (%s, reach %s), no bow" % [str(wp.get("id")), str(wp.get("range_inches"))], int(Game.profession()) == 1 and wp.get("weapon_type") != "bow" and float(wp.get("range_inches", 0)) <= 200.0)
	var hits_a3: Array = log.filter(func(e): return e[0] == 0xA3 and e[1].decode_u32(2) in [16, 17])
	ok("0xA0 on every hit: %d swings for %d hits, foes' among them" % [log.filter(func(e): return e[0] == 0xA0).size(), hits_a3.size()], log.filter(func(e): return e[0] == 0xA0).size() >= hits_a3.size() and log.any(func(e): return e[0] == 0xA0 and e[1].decode_u32(2 + 4) != 1))
	var lead := []  # protocol notes: each of the player's melee hits follows its 0xA0 [4] by about 0.44 of the interval (0.77 s of 1.75)
	var a0 := -1.0
	for e in log:
		if e[0] == 0xA0 and e[1].decode_u32(2) == 4 and e[1].decode_u32(6) == 1:
			a0 = e[2]
		elif e[0] == 0xA4 and e[1].decode_u32(2) == 1:
			a0 = -1.0
		elif e[0] == 0xA3 and e[1].decode_u32(2) in [16, 17] and e[1].decode_u32(6) != 1 and e[1].decode_u32(10) == 1 and a0 >= 0.0:
			lead.append(snappedf(e[2] - a0, 0.01))
			a0 = -1.0
	ok("the player's melee 0xA0 [4] goes at swing start, before its hit: leads %s" % str(lead), not lead.is_empty() and lead.all(func(d): return d >= 0.3))
	var sf = t.get_tree().get_nodes_in_group("actors").filter(func(x): return x.hostile and x.alive())[0]
	var ns := log.size()
	node._tap("swing_start", p, {attacker = p, target = sf, wt = "melee", fly = 0.0, hit_in = -10.0})  # a swing whose hit was due 10 s ago: interrupted, or its target died
	node._tap("attack_hit", p, {attacker = p, target = sf, amount = 1})  # the next hit has no swing start of its own (a cleave's next target)
	ok("a melee swing left by an interruption does not eat the next hit's 0xA0 [4] (%s)" % str(log.slice(ns).map(func(e): return e[0])), log.slice(ns).filter(func(e): return e[0] == 0xA0).size() == 2)
	var note41 := log.filter(func(e): return e[0] == 0x9F and e[1].decode_u32(2) == 41 and e[1].decode_u32(6) == 0)
	var last41: int = note41.back()[1].decode_u32(10) if not note41.is_empty() else -1
	ok("the ready sends no 0x9F 42 or 0x9C for the player, and a 0x9F 41 only to correct the noted max energy (milestone): the load has them from the relay's notes (run ll2)",
		not log.any(func(e): return e[0] == 0x9C and e[1].decode_u32(2) == 1 or e[0] == 0x9F and e[1].decode_u32(6) == 1 and (e[1].decode_u32(2) == 42 or e[1].decode_u32(2) == 41 and e[1].decode_u32(10) == last41)))
	var k3d := Game.to_ref(p.global_position) + Vector2(60, 0)
	var t3d := Actor.game_s()
	node._datagram(tg(dg(0x3D, [["f", k3d.x], ["f", k3d.y], ["u", 0], ["f", 766.8], ["f", 0.0], ["u", 1]])), t3d)
	await t.get_tree().create_timer(0.5).timeout
	ok("0x3D is a position: the player stands at it", Game.to_ref(p.global_position).distance_to(k3d) < 150.0)
	var m29 := log.size()  # run-walk2: a press while the key walk is open (no 0x47 came): the feet are the report plus 288 u/s, one 0x29 first
	node._datagram(tg(dg(0x26, [["u", 0], ["b", 0]])), t3d + 1.0)
	node._datagram(tg(dg(0x26, [["u", 0], ["b", 0]])), t3d + 1.1)
	var w29: Array = log.slice(m29).filter(func(e): return e[0] == 0x2C and e[1].decode_u32(2) == int(Players.local().wire_agent))
	var dxy := Game.to_ref(p.global_position) - k3d
	ok("a press with a key walk open: one 0x2C of the player, %.0f u east of the report after 1 s (%d sent)" % [dxy.x, w29.size()], w29.size() == 1 and dxy.x > 100.0 and dxy.x < 330.0 and absf(dxy.y) < 120.0)
	# F-7d (rev out-f7s2): the press's 0x2C hard-sets the client's body (gwca 19:05Z). Body-blocked by a foe in front he had not moved, and the
	# guess put him 315 u on (loops 12, 15, 18). The march stops where the client's own avoidance halts him (an agent within 80 u, +-60 deg ahead).
	var me2c := func(from: int) -> Array:
		return log.slice(from).filter(func(e): return e[0] == 0x2C and e[1].decode_u32(2) == int(Players.local().wire_agent))
	var at2c := func(e) -> Vector2:
		return Vector2(e[1].decode_float(6), e[1].decode_float(10))
	var sf0: Vector3 = sf.global_position
	var kb := Game.to_ref(p.global_position)
	var g := Game.to_world(kb.x + 60.0, kb.y, 0.0)
	g.y = sf.global_position.y
	sf.global_position = g
	var mb := log.size()
	node._datagram(tg(dg(0x47, [["f", kb.x], ["f", kb.y], ["u", 0]])), t3d + 1.2)
	node._datagram(tg(dg(0x3D, [["f", kb.x], ["f", kb.y], ["u", 0], ["f", 766.8], ["f", 0.0], ["u", 1]])), t3d + 1.21)
	node._datagram(tg(dg(0x26, [["u", 0], ["b", 0]])), t3d + 2.21)
	var blk: Array = me2c.call(mb)
	sf.global_position = sf0
	ok("F-7d: a press with a foe 60 u ahead of his report: one 0x2C at the report (%s, %d sent)" % [str(at2c.call(blk[0]) - kb) if blk.size() == 1 else "-", blk.size()],
		blk.size() == 1 and at2c.call(blk[0]).distance_to(kb) < 5.0)
	g = Game.to_world(kb.x - 60.0, kb.y, 0.0)  # the same foe 60 u behind him: no block, he walked on
	g.y = sf.global_position.y
	sf.global_position = g
	var mbh := log.size()
	node._datagram(tg(dg(0x47, [["f", kb.x], ["f", kb.y], ["u", 0]])), t3d + 1.22)
	node._datagram(tg(dg(0x3D, [["f", kb.x], ["f", kb.y], ["u", 0], ["f", 766.8], ["f", 0.0], ["u", 1]])), t3d + 1.23)
	node._datagram(tg(dg(0x26, [["u", 0], ["b", 0]])), t3d + 2.23)
	var bh: Array = me2c.call(mbh)
	sf.global_position = sf0
	ok("F-7d: the same foe 60 u behind him: the 0x2C is the march's, not the report (%.0f u east, %d sent)" % [at2c.call(bh[0]).x - kb.x if bh.size() == 1 else -1.0, bh.size()],
		bh.size() == 1 and at2c.call(bh[0]).x - kb.x > 200.0)
	# f7m1 (rev, 331 u back twice): the agent test must be of agents that stood ahead of the report since it, not of who is there at the press
	var put := func(dx: float, dy: float) -> void:
		var q := Game.to_world(kb.x + dx, kb.y + dy, 0.0)
		q.y = sf.global_position.y
		sf.global_position = q
	put.call(0.0, 400.0)  # out of the way at the report
	var mar := log.size()
	node._datagram(tg(dg(0x47, [["f", kb.x], ["f", kb.y], ["u", 0]])), t3d + 1.24)
	node._datagram(tg(dg(0x3D, [["f", kb.x], ["f", kb.y], ["u", 0], ["f", 766.8], ["f", 0.0], ["u", 1]])), t3d + 1.25)
	put.call(60.0, 0.0)  # walks into the cone after he passed
	node._datagram(tg(dg(0x26, [["u", 0], ["b", 0]])), t3d + 2.25)
	var ar: Array = me2c.call(mar)
	ok("F-7d: a foe that came into the cone after the report: the 0x2C is the march's (%.0f u east, %d sent)" % [at2c.call(ar[0]).x - kb.x if ar.size() == 1 else -1.0, ar.size()],
		ar.size() == 1 and at2c.call(ar[0]).x - kb.x > 200.0)
	var m47 := log.size()  # shape A kept with one foe off the line (rev's table, f7d4 #5: 47 deg)
	put.call(60.0 * cos(deg_to_rad(47.0)), 60.0 * sin(deg_to_rad(47.0)))
	node._datagram(tg(dg(0x47, [["f", kb.x], ["f", kb.y], ["u", 0]])), t3d + 1.255)
	node._datagram(tg(dg(0x3D, [["f", kb.x], ["f", kb.y], ["u", 0], ["f", 766.8], ["f", 0.0], ["u", 1]])), t3d + 1.256)
	node._datagram(tg(dg(0x26, [["u", 0], ["b", 0]])), t3d + 2.256)
	var a47: Array = me2c.call(m47)
	ok("F-7d: one foe standing 60 u off at 47 deg since the report: one 0x2C at the report (%s)" % [str(at2c.call(a47[0]) - kb) if a47.size() == 1 else "-"],
		a47.size() == 1 and at2c.call(a47[0]).distance_to(kb) < 5.0)
	# f7q1 #6 (rev's engine table, 44 places): the engine's melee foes stand anywhere 28-80 u off, while the client holds them on its ~80 u ring
	# in front of him (gwca 20:18Z). So: in an 85 u cone, or within 50 u of the report in any direction.
	var place := func(dx: float, dy: float, t0: float) -> Array:  # a foe standing there since the report, a press 1 s on: his 0x2C
		put.call(dx, dy)
		var m0 := log.size()
		node._datagram(tg(dg(0x47, [["f", kb.x], ["f", kb.y], ["u", 0]])), t0)
		node._datagram(tg(dg(0x3D, [["f", kb.x], ["f", kb.y], ["u", 0], ["f", 766.8], ["f", 0.0], ["u", 1]])), t0 + 0.0001)
		node._datagram(tg(dg(0x26, [["u", 0], ["b", 0]])), t0 + 1.0001)
		return me2c.call(m0)
	for c in [[-26.0, 10.0, "28 u behind (f7q1 #6, 104)"], [0.0, 38.0, "38 u at his side (f7q1 #6, 106)"], [84.0 * cos(deg_to_rad(47.0)), 84.0 * sin(deg_to_rad(47.0)), "84 u at 47 deg (f7d4 #5)"]]:
		var r6: Array = place.call(c[0], c[1], t3d + 1.2551)
		ok("F-7d: a foe standing %s: one 0x2C at the report (%s)" % [c[2], str(at2c.call(r6[0]) - kb) if r6.size() == 1 else "-"], r6.size() == 1 and at2c.call(r6[0]).distance_to(kb) < 5.0)
	var r5: Array = place.call(75.0 * cos(deg_to_rad(76.0)), 75.0 * sin(deg_to_rad(76.0)), t3d + 1.2552)
	ok("F-7d: a foe standing 75 u off at 76 deg, he walks by (f7q1 #5): the march's 0x2C (%.0f u east)" % [at2c.call(r5[0]).x - kb.x if r5.size() == 1 else -1.0], r5.size() == 1 and at2c.call(r5[0]).x - kb.x > 200.0)
	var msp := log.size()  # rev 20:03Z: standing at the report's spot, not anywhere in the cone
	put.call(60.0, 0.0)
	node._datagram(tg(dg(0x47, [["f", kb.x], ["f", kb.y], ["u", 0]])), t3d + 1.257)
	node._datagram(tg(dg(0x3D, [["f", kb.x], ["f", kb.y], ["u", 0], ["f", 766.8], ["f", 0.0], ["u", 1]])), t3d + 1.258)
	put.call(60.0, 30.0)  # moved 30 u and stands again, still in the cone
	node._datagram(tg(dg(0x26, [["u", 0], ["b", 0]])), t3d + 2.258)
	var asp: Array = me2c.call(msp)
	ok("F-7d: a foe that moved 30 u within the cone after the report: the 0x2C is the march's (%.0f u east)" % [at2c.call(asp[0]).x - kb.x if asp.size() == 1 else -1.0],
		asp.size() == 1 and at2c.call(asp[0]).x - kb.x > 200.0)
	var mgo := log.size()
	node._datagram(tg(dg(0x47, [["f", kb.x], ["f", kb.y], ["u", 0]])), t3d + 1.26)
	node._datagram(tg(dg(0x3D, [["f", kb.x], ["f", kb.y], ["u", 0], ["f", 766.8], ["f", 0.0], ["u", 1]])), t3d + 1.27)  # the foe still 60 u ahead
	put.call(60.0, 300.0)  # walked off before the press (rev 20:02Z)
	node._datagram(tg(dg(0x26, [["u", 0], ["b", 0]])), t3d + 2.27)
	var go: Array = me2c.call(mgo)
	sf.global_position = sf0
	ok("F-7d: a foe in the cone at the report that walked off before the press: the 0x2C is the march's (%.0f u east, %d sent)" % [at2c.call(go[0]).x - kb.x if go.size() == 1 else -1.0, go.size()],
		go.size() == 1 and at2c.call(go[0]).x - kb.x > 200.0)
	node._datagram(tg(dg(0x47, [["f", kb.x], ["f", kb.y], ["u", 0]])), t3d + 1.28)
	var wall := StaticBody3D.new()  # W pinned on a wall: the estimate lies past it, the player stops at it
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.5, 10.0, 50.0)  # world units: 20 game units thick, 2 m tall, wide
	var cs := CollisionShape3D.new()
	cs.shape = bx
	wall.add_child(cs)
	wall.collision_layer = Game.WALL_LAYER
	t.add_child(wall)
	wall.global_position = Game.to_world(k3d.x + 140.0, k3d.y, 0.0)
	wall.global_position.y = p.global_position.y
	node._datagram(tg(dg(0x47, [["f", k3d.x], ["f", k3d.y], ["u", 0]])), t3d + 1.4)  # a new walk: its first report owes the full 288
	node._datagram(tg(dg(0x3D, [["f", k3d.x], ["f", k3d.y], ["u", 0], ["f", 766.8], ["f", 0.0], ["u", 1]])), t3d + 1.5)
	await t.get_tree().physics_frame
	node._datagram(tg(dg(0x26, [["u", 0], ["b", 0]])), t3d + 2.5)
	var dw := Game.to_ref(p.global_position) - k3d
	ok("the wall case: 288 u east would pass a wall at 140 u; she stops short of it (%.0f u east, %d 0x2C)" % [dw.x, log.slice(m29).filter(func(e): return e[0] == 0x2C).size()], dw.x < 140.0 and dw.x > -50.0)
	wall.queue_free()
	node._datagram(tg(dg(0x3D, [["f", k3d.x], ["f", k3d.y], ["u", 0], ["f", 766.8], ["f", 0.0], ["u", 1]])), t3d + 2.0)
	node._datagram(tg(dg(0x47, [["f", k3d.x], ["f", k3d.y], ["u", 0]])), t3d + 2.2)
	var m30 := log.size()
	node._datagram(tg(dg(0x26, [["u", 0], ["b", 0]])), t3d + 3.0)
	ok("after a 0x47 a press sends no 0x2C", log.slice(m30).filter(func(e): return e[0] == 0x2C and e[1].decode_u32(2) == int(Players.local().wire_agent)).is_empty())
	node._datagram(tg(dg(0x3D, [["f", k3d.x], ["f", k3d.y], ["u", 0], ["f", 766.8], ["f", 0.0], ["u", 1]])), t3d + 4.0)
	node._datagram(tg(dg(0x3E, [["f", k3d.x], ["f", k3d.y], ["u", 0]])), t3d + 4.2)
	var m31 := log.size()
	node._datagram(tg(dg(0x26, [["u", 0], ["b", 0]])), t3d + 5.0)
	ok("after a click (0x3E) a press sends no 0x2C either", log.slice(m31).filter(func(e): return e[0] == 0x2C and e[1].decode_u32(2) == int(Players.local().wire_agent)).is_empty())
	await t.get_tree().physics_frame  # the wall is gone
	var walk := func(dx: float, plane: int, s: float) -> void:
		node._datagram(tg(dg(0x3D, [["f", k3d.x + dx], ["f", k3d.y], ["u", plane], ["f", 766.8], ["f", 0.0], ["u", 1]])), s)
	var tap := func(s: float) -> float:  # a press, then how far east of k3d the feet stand
		node._datagram(tg(dg(0x26, [["u", 0], ["b", 0]])), s)
		return (Game.to_ref(p.global_position) - k3d).x
	walk.call(0.0, 7, t3d + 6.0)
	walk.call(45.0, 7, t3d + 7.0)
	var ms := log.size()
	var slide: float = tap.call(t3d + 8.0)
	var c2c: Array = log.slice(ms).filter(func(e): return e[0] == 0x2C and e[1].decode_u32(2) == int(Players.local().wire_agent))
	ok("W sliding on a wall, 45 u/s along the key: 1 s on is 90 u east, not 333 (%.0f), on the report's plane" % slide, absf(slide - 90.0) < 40.0 and c2c.size() == 1 and c2c[0][1].decode_u16(14) == 7)
	walk.call(45.0, 7, t3d + 9.0)
	var pin: float = tap.call(t3d + 10.0)
	walk.call(45.0, 7, t3d + 11.0)
	var pin2: float = tap.call(t3d + 11.5)
	ok("W pinned, step 0 between reports: both presses leave her at the report (%.0f, %.0f u east, 45 is the spot)" % [pin, pin2], absf(pin - 45.0) < 40.0 and absf(pin2 - 45.0) < 40.0)
	node._datagram(tg(dg(0x47, [["f", k3d.x], ["f", k3d.y], ["u", 0]])), t3d + 12.0)
	var traps0: Dictionary = p._traps
	p._traps = {floori(k3d.y / p.BUCKET): PackedFloat32Array([k3d.y + 5.0, k3d.y - 5.0, k3d.x - 500.0, k3d.x + 100.0, k3d.x - 500.0, k3d.x + 100.0])}
	walk.call(0.0, 0, t3d + 13.0)
	var gap: float = tap.call(t3d + 14.0)
	p._traps = traps0
	ok("a gap in the pathing 100 u on: the estimate stops at it (%.0f u east, 288 past it otherwise)" % gap, gap > 60.0 and gap < 105.0)
	node._datagram(tg(dg(0x47, [["f", k3d.x], ["f", k3d.y], ["u", 0]])), t3d + 14.5)
	p._traps = {floori(k3d.y / p.BUCKET): PackedFloat32Array([k3d.y + 5.0, k3d.y - 5.0, k3d.x + 45.0, k3d.x + 55.0, k3d.x + 45.0, k3d.x + 55.0])}
	walk.call(0.0, 0, t3d + 14.6)
	var me := log.size()
	tap.call(t3d + 15.0)
	p._traps = traps0
	var edge: Array = log.slice(me).filter(func(e): return e[0] == 0x2C and e[1].decode_u32(2) == int(Players.local().wire_agent))
	ok("a report just off the pathing: the 0x2C says the report, not the 50 u snap (run-g1)", edge.size() == 1 and absf(edge[0][1].decode_float(6) - k3d.x) < 1.0)
	node._datagram(tg(dg(0x47, [["f", k3d.x], ["f", k3d.y], ["u", 0]])), t3d + 15.5)
	# F-7d loop 6 (rev out-f7s2, 187 u back): the client walked through a sliver of the engine's pathing (a probe on map146: unwalkable from the
	# report for 15 u, then open), the march stopped at step 0, and the 0x2C put a walking body back on the report.
	p._traps = {floori(k3d.y / p.BUCKET): PackedFloat32Array([k3d.y + 5.0, k3d.y - 5.0, k3d.x + 15.0, k3d.x + 500.0, k3d.x + 15.0, k3d.x + 500.0])}
	walk.call(-96.0, 0, t3d + 15.6)
	walk.call(0.0, 0, t3d + 16.1)  # 96 u in 0.5 s: 192 u/s
	var msl := log.size()
	tap.call(t3d + 16.7)
	p._traps = traps0
	var sl: Array = log.slice(msl).filter(func(e): return e[0] == 0x2C and e[1].decode_u32(2) == int(Players.local().wire_agent))
	var slx: float = sl[0][1].decode_float(6) - k3d.x if sl.size() == 1 else -1.0
	ok("F-7d: a report in a 15 u sliver of the pathing, walking 192 u/s: the 0x2C is 0.6 s on past it (%.0f u east, 115 owed), not the report" % slx, sl.size() == 1 and slx > 90.0 and slx < 130.0)
	node._datagram(tg(dg(0x47, [["f", k3d.x], ["f", k3d.y], ["u", 0]])), t3d + 16.8)
	var ee := func(from: int) -> Array:  # the 0xEE [field, delta] pairs from a log index
		return log.slice(from).filter(func(e): return e[0] == 0xEE).map(func(e): return [e[1].decode_u32(2), e[1].decode_u32(6)])
	var e9: Array = log.filter(func(e): return e[0] == 0xE9)
	ok("xp: %d -> %d; one 0xE9 with the total, then each kill as 0xEE [10, 0], [0, its xp] (protocol notes): %s" % [xp0, Game.me.xp, str(ee.call(0))], Game.me.xp > xp0 and e9.size() == 1 and ee.call(0).filter(func(x): return x[0] == 0).reduce(func(a, x): return a + x[1], 0) == Game.me.xp - e9[0][1].decode_u32(2))
	ok("start at level %d (author): the first 0xE9 carries level %d (player L%d)" % [int(node.cfg.get("start_level", 1)), e9[0][1].decode_u32(2 + 4 * 9), p.level], e9[0][1].decode_u32(2 + 4 * 9) == 1)
	var lv0: int = p.level
	var n9f: int = log.size()
	p.gain_xp(100000, "demotest")
	await t.get_tree().create_timer(1.5).timeout
	var up: Array = log.slice(n9f).filter(func(e): return e[0] in [0xEE, 0x39, 0x38] or e[0] == 0x9F and e[1].decode_u32(6) == int(Players.local().wire_agent)).map(func(e): return e[0] if e[0] != 0x9F else 0x9F00 + e[1].decode_u32(2))
	var lvls: int = ee.call(n9f).filter(func(x): return x[0] == 9).reduce(func(a, x): return a + x[1], 0)
	ok("level: L%d -> L%d as protocol notes: 0xEE [9, %d], then 0x39, 0x38, 0x9F 37, 0x9F 42 (%s)" % [lv0, p.level, lvls, str(up)], p.level > lv0 and lvls == p.level - lv0 and up.find(0x39) > up.rfind(0xEE) and up.find(0x38) > up.find(0x39) and up.find(0x9F00 + 37) > up.find(0x38) and up.find(0x9F00 + 42) > up.find(0x9F00 + 37) and log.filter(func(e): return e[0] == 0xE9).size() == 1)
	var free0: int = p.points_free(p.level)
	var sid: int = preload("res://template.gd").attr_id("Strength")
	var n3b: int = log.size()
	node._datagram(tg(dg(0x0F, [["u", int(Players.local().wire_agent)], ["u", 0], ["u", sid]])), Actor.game_s())  # agent, sequence, attribute
	var sp: Array = log.slice(n3b).map(func(e): return e[0])
	var r3b: Array = log.slice(n3b).filter(func(e): return e[0] == 0x3B)
	ok("the client's attribute + (0x0F, Strength %d): rank %d, %d points free; 0x36, 0x38, 0x3B [p, attr, rank, rank] as protocol notes (%s)" % [sid, int(Game.me.attrs.get("Strength", 0)), p.points_free(p.level), str(sp)],
		sp == [0x36, 0x38, 0x3B] and int(Game.me.attrs.get("Strength", 0)) == 1 and p.points_free(p.level) == free0 - 1 and r3b[0][1][6] == sid and r3b[0][1][7] == 1)
	ok("level: 0x9F 42 re-sent with the new max health (%d)" % p.max_health, log.slice(n9f).any(func(e): return e[0] == 0x9F and e[1].decode_u32(2) == 42 and e[1].decode_u32(6) == 1 and e[1].decode_u32(10) == p.max_health))
	var mark: int = log.size()
	var live_foes: int = foes.filter(func(a): return a.alive()).size()
	var killer = foes.filter(func(a): return a.alive())[0]
	_res_ready(node)
	for mem in node.party:  # she stands beside him (the signet's cast range): the row is about the raise, not her walk
		mem.actor.global_position = p.nearest_walkable(p.global_position + Vector3(Game.SCALE * 80.0, 0, 0))
	p.take_damage(p.health + 100000, killer)
	await t.get_tree().create_timer(1.0).timeout
	var mine := func(from: int, to: int) -> Array:  # the player's 0xF1, 0x2D, 0x26 and 0x2C in send order: [header, value]
		return log.slice(from, to).filter(func(e): return e[0] in [0xF1, 0x2D, 0x26, 0x2C] and e[1].decode_u32(2) == 1).map(func(e): return [e[0], e[1].decode_u32(6) if e[0] == 0xF1 else (e[1][6] if e[0] == 0x26 else 0)])
	var fell: Array = mine.call(mark, log.size())
	ok("die: 0xF1 [1, 16], 0x2D [1], 0x26 [1, 4] in that order, as protocol notes's player death (%s)" % str(fell), fell == [[0xF1, 16], [0x2D, 0], [0x26, 4]])
	var mark2: int = log.size()
	var waited := 0.0
	while waited < 15.0 and (p._dead or p.health <= 0):
		await t.get_tree().create_timer(0.5).timeout
		waited += 0.5
	await t.get_tree().create_timer(1.0).timeout
	var i4: int = at.call(0x2C, mark2)
	var i1: int = at.call(0xF1, i4 + 1) if i4 >= 0 else -1
	var i2: int = at.call(0xA2, i1 + 1) if i1 >= 0 else -1
	var i3: int = at.call(0xA2, i2 + 1) if i2 >= 0 else -1
	var i5: int = at.call(0x26, i3 + 1) if i3 >= 0 else -1  # B1-6: her signet raises him where he fell (death_mode run): the foes stay as they are, no 0x21
	var rose: Array = mine.call(mark2, i5 + 1) if i5 >= 0 else []
	ok("raised: up after %.1f s where he fell, 0x2C / 0xF1 0 / 0xA2 34 / 0xA2 33 / 0x26 [1, 5] in that order, protocol notes's 0x2C first and its 0x26 5 (%s, %s)" % [waited, str([i4, i1, i2, i3, i5]), str(rose)],
		p.health > 0 and not p._dead and i5 >= 0 and log[i1][1].decode_u32(6) == 0 and log[i2][1].decode_u32(2) == 34 and log[i3][1].decode_u32(2) == 33
		and rose == [[0x2C, 0], [0xF1, 0], [0x26, 5]])
	ok("no countdown for a fall her signet answers (%d 0x180) and the foes were not sent again (%d 0x21)" % [log.slice(mark).filter(func(e): return e[0] == 0x180).size(), log.slice(i4).filter(func(e): return e[0] == 0x21).size()], not log.slice(mark).any(func(e): return e[0] == 0x180) and not log.slice(i4).any(func(e): return e[0] == 0x21))
	ok("the group killed before the death stays dead", grp.all(func(a): return not a.alive()))
	mark = log.size()
	var boss = bossg.filter(func(a): return a.has_meta("boss"))[0]
	boss.take_damage(boss.health + 100000, p)  # the plan: a boss death sends one clear line (the others in its group may stand)
	await t.get_tree().create_timer(1.0).timeout
	var s5d: int = at.call(0x5D, mark)
	ok("clear: 0x5D (literal) then 0x5E [0, 3] after the boss falls", s5d >= 0 and log[s5d][1].decode_u16(6) == 0x108 and log[s5d][1].decode_u16(8) == 0x107 and at.call(0x5E, s5d) > s5d)
	# The overlay's event feed (_cue): nothing tagged goes to a client whose overlay has not said so; its /knob overlay 1 brings the held cues, each a 0x5D alone
	var lk_cue = node._links()[0]
	var tagged := func(from: int) -> Array: return range(from, log.size()).filter(func(i): return log[i][0] == 0x5D and said_of(log[i][1]).begins_with("#kit|")).map(func(i): return said_of(log[i][1]))
	ok("cue feed: no tagged line before the overlay says it draws them (%s), the clear cue held (%s)" % [str(tagged.call(0)), str(lk_cue.cues)], tagged.call(0).is_empty() and lk_cue.cues.any(func(c): return c.begins_with("#kit|band|label=Stage cleared|title=")))
	mark = log.size()
	node._command(lk_cue, 3, "overlay 1", Actor.game_s())
	var n5e: int = log.slice(mark).filter(func(e): return e[0] == 0x5E).size()
	ok("cue feed: /knob overlay 1 sends the held cues as 0x5D alone (%s; %d 0x5E), with no reply line" % [str(tagged.call(mark)), n5e], tagged.call(mark).size() >= 1 and n5e == 0 and lk_cue.cues.is_empty() and log.slice(mark).all(func(e): return e[0] == 0x5D))
	mark = log.size()
	node._cue("level_up", {level = 7}, Actor.game_s(), lk_cue)
	node._cue("no_such_row", {}, Actor.game_s())
	ok("cue feed: a cue after that goes at once, its {key}s filled (%s); a row that is not there sends none" % str(tagged.call(mark)), tagged.call(mark) == ["#kit|toast|label=Level up|title=Level 7|sub=New attribute points|tint=green"] and log.size() == mark + 1)
	ok("cue feed: every cues row fits one chat text (113 characters after the tag)", node.cfg.cues.keys().all(func(k): return k == "note" or String(node.cfg.cues[k]).length() <= 113 - 20))
	mark = log.size()
	var picks := []
	node.dialog_pick.connect(func(id: int) -> void: picks.append(id))
	node.dialog(lk(node), int(Players.local().wire_agent), "Go on?", [{"id": 0x81, "text": "Yes"}, {"id": 0x82, "text": "No"}], Actor.game_s())
	var dl: Array = log.slice(mark).map(func(e): return e[0])
	ok("dialog: 0x80, 0x81, then a 0x7E per button, its id at byte 263 (%s)" % str(dl), dl == [0x80, 0x81, 0x7E, 0x7E] and log[mark + 3][1].decode_u32(263) == 0x82 and log[mark + 2][1].decode_u16(7) == 0x108)
	var icon := int(log[mark + 2][1].decode_u8(2))  # the first button's 0x7E kind
	node._datagram(tg(dg(0x3B, [["u", 0x82]])), Actor.game_s())
	ok("dialog_pick: a 0x3B gives the button's id (%s)" % str(picks), picks == [0x82])
	ok("a pick closes the box: a bare 0x81, nothing open", log.back()[0] == 0x81 and log[log.size() - 2][0] != 0x80 and lk(node).box < 0)
	mark = log.size()
	Game.me.quests["t"] = {state = "done"}
	node._tap("message", Players.local().agent, {text = "Done.", slot = "dialogue"})
	node._tap("message", Players.local().agent, {text = "Done.", slot = "dialogue"})
	ok("a quest done: its text in a box with one close button, once (%s)" % str(log.slice(mark).map(func(e): return e[0])), log.slice(mark).map(func(e): return e[0]) == [0x80, 0x81, 0x7E] and log.back()[1].decode_u32(263) == int(node.cfg.hub.close.id))
	ok("milestone #9: live's icons, a plain button 16 (accept), the close 17 (decline); live never sends 21 (%d, %d)" % [icon, log.back()[1].decode_u8(2)],
		icon == 16 and log.back()[1].decode_u8(2) == 17)
	Game.me.quests.erase("t")
	mark = log.size()
	node.set_skill(lk(node), 0, 53, Actor.game_s())
	ok("set_skill: one 0xD9 [player, slot 0, 53, 0] and the engine's slot 0 holds 53", log.slice(mark).map(func(e): return e[0]) == [0xD9] and log.back()[1].decode_u32(2) == int(Players.local().wire_agent) and log.back()[1].decode_u8(6) == 0 and log.back()[1].decode_u16(7) == 53 and Players.local().agent.bar[0] == 53)
	node.set_skill(lk(node), 0, 0, Actor.game_s())
	ok("set_skill: skill 0 empties the slot on both bars", log.back()[0] == 0xD9 and log.back()[1].decode_u16(7) == 0 and Players.local().agent.bar[0] == 0)
	ok("0 dropped over the whole run (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())
	ok("F1 a dialog from an agent the client lacks drops", not node.wire.send(0, 0x81, [99999], Actor.game_s()) and node.wire.dropped.back()[0] == "F1")
	var was: Array = Players.local().agent.bar.duplicate()
	node.set_skill(lk(node), 8, 53, Actor.game_s())
	ok("F6 set_skill to slot 8 drops, the engine's bar unchanged", node.wire.dropped.back() == ["F6", 0xD9] and Players.local().agent.bar == was)


func quiet_foe(node) -> Dictionary:
	## The nearest live plain foe with energy (the spells need a caster), the player beside it, alone: every other foe is switched off. These two cases press spells beside a foe and read the packets; since milestone the group nearest the arrival is in view of the party, and its foes would fight the cast.
	var pp = Players.local().agent
	var live: Array = node.agents.values().filter(func(e): return not e.dead and e.actor.alive() and not e.actor.has_meta("boss") and e.actor.energy > 0.0)
	live.sort_custom(func(x, y): return x.actor.global_position.distance_to(pp.global_position) < y.actor.global_position.distance_to(pp.global_position))
	var fe: Dictionary = live[0]
	fe.actor.max_health = 100000  # the ally is near it now and would kill a 10 hp foe between the presses
	fe.actor.health = fe.actor.max_health
	pp.global_position = fe.actor.global_position + Vector3(1.5, 0.0, 0.0)  # in range of it, as the first foe was
	Content.overrides["foe_skill_gap"] = 8.0  # B1-5: these rows press spells beside this foe and read the packets, and a hex waits for the foe to act; it keeps the old pacing (acts on its first tick, then 8 s between skills), not the 2 s default
	if fe.actor.has_node("FoeAI"):
		fe.actor.get_node("FoeAI")._gap = 0.0
	for a in node.get_tree().get_nodes_in_group("actors"):
		if a.hostile and a != fe.actor:
			a.process_mode = Node.PROCESS_MODE_DISABLED
	return fe


func look_spell(t) -> void:
	## --demotest=lookspell (--look, profession 5 = hero_03, the Mesmer kit bar 26 40 28 27): a press of a spell answers in run-s1's cast form, 0xA0 [60], 0xA2 [61, agent, activation],
	## and at the cast's end 0x9F [58], 0xE3, 0xE5; each of the four takes its effect (the kit's four are not all damage: Backfire hurts the foe, Empathy puts
	## 'deals less damage' on it, Ether Feast heals the caster, Shatter Delusions hurts a foe that bears a hex, so a hex goes on first).
	var node = t.m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes, Actor.game_s()])
	node.fake_ready(5)  # the 0x90 would name a Mesmer: the engine refuses another profession's skills
	var p = Players.local().agent
	var pid := int(Players.local().wire_agent)
	await t.get_tree().create_timer(2.0).timeout
	ok("the bar went out: %s" % str(p.bar.slice(0, 4)), p.bar.slice(0, 4) == [26, 40, 28, 27])
	var fe: Dictionary = quiet_foe(node)
	node.ally.actor.process_mode = Node.PROCESS_MODE_DISABLED  # this case counts every agent's cast packets: the ally (near the foe since milestone) stays out of it
	p.global_position = fe.actor.global_position + Vector3(1.5, 0.0, 0.0)
	var press := func(skill: int, tgt: int, inst: int) -> void: node._datagram(tg(press_dg(skill, tgt, inst)), Actor.game_s())
	var inst := 20
	for sk in [26, 40, 28, 27]:
		p.global_position = fe.actor.global_position + Vector3(1.5, 0.0, 0.0)
		fe.actor.health = fe.actor.max_health
		p.energy = p.max_energy
		var hp0: float = fe.actor.health
		if sk == 27:  # Shatter Delusions' damage waits on a hex it removes: Empathy goes on the foe first (its own cast, not counted below)
			var mh := log.size()
			press.call(26, int(fe.id), 90)
			var wh := 0.0
			while wh < 10.0 and log.slice(mh).filter(func(e): return e[0] == 0xE5).is_empty():
				await t.get_tree().create_timer(0.25).timeout
				wh += 0.25
			p.energy = p.max_energy
			hp0 = fe.actor.health
		if sk == 40:  # Ether Feast heals the caster: hurt first
			p.health = p.max_health * 0.5
		var php: float = p.health
		var m0 := log.size()
		inst += 1
		press.call(sk, int(fe.id), inst)
		var w := 0.0
		while w < 10.0 and log.slice(m0).filter(func(e): return e[0] == 0xE5).is_empty():
			await t.get_tree().create_timer(0.25).timeout
			w += 0.25
		var took: bool = (fe.actor.effects.deal_less() > 0) if sk == 26 else (p.health - php >= 5.0) if sk == 40 else true  # 26: the hex is on the foe, 40: the caster healed by 5 or more (read at the cast's end)
		await t.get_tree().create_timer(4.0).timeout  # a hex's damage lands when the foe next acts
		var fo := int(fe.id)  # g12: the foe's own casts are on the wire too (cast.gd started/finished); this row reads the presser's
		var seq: Array = log.slice(m0).filter(func(e): return (e[0] == 0xA0 and e[1].decode_u32(2) == 60 and e[1].decode_u32(6) != fo) or (e[0] == 0xA2 and e[1].decode_u32(2) == 61 and e[1].decode_u32(6) != fo) or (e[0] == 0x9F and e[1].decode_u32(2) == 58 and e[1].decode_u32(6) != fo) or e[0] in [0xE3, 0xE5]).map(func(e): return e[0])
		var a2 := log.slice(m0).filter(func(e): return e[0] == 0xA2 and e[1].decode_u32(2) == 61 and e[1].decode_u32(6) != fo)
		var e5 := log.slice(m0).filter(func(e): return e[0] == 0xE5)
		var hurt: bool = fe.actor.health < hp0 or not fe.actor.alive()
		hurt = hurt if sk in [28, 27] else took  # 28 and 27 hurt the foe; 26 and 40 take their effect (read above)
		ok("%d: 0xA0 [60], 0xA2 [61], 0x9F [58], 0xE3, 0xE5 with instance %d (%s); %s" % [sk, inst, str(seq), ("the foe was hurt" if hurt else "the foe was not hurt") if sk in [28, 27] else ("its effect took (healed %.1f)" % (p.health - php) if sk == 40 and hurt else "its effect took" if hurt else "its effect did not take")],
			seq == [0xA0, 0xA2, 0x9F, 0xE3, 0xE5] and a2.size() == 1 and absf(a2[0][1].decode_float(10) - float(p.skill(sk).get("activation_time", 0.0))) < 0.01 and e5[0][1].decode_u32(8) == inst and e5[0][1].decode_u16(6) == sk
			and hurt)
		if sk in [26, 28]:  # milestone: a cast hex's 0x42 carries its seconds (live: floats such as 13.0)
			var x42 := log.slice(m0).filter(func(e): return e[0] == 0x42 and e[1].decode_u32(2) == int(fe.id) and e[1].decode_u16(6) == sk)
			ok("%d's 0x42 on the foe carries its seconds (%d sent, %s s)" % [sk, x42.size(), str(x42[0][1].decode_float(16)) if not x42.is_empty() else "-"], x42.size() == 1 and x42[0][1].decode_float(16) > 1.0)
		if not fe.actor.alive():
			fe = quiet_foe(node)
		await t.get_tree().create_timer(1.0).timeout
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func cast_packets(t) -> void:
	## --demotest=castpkt (--look=hero_03, milestone): the packets of a dropped cast and of a recharge, in protocol notes's form. Live: 0xE2 [agent, skill, 0]
	## (the cast ends), 0xE5 [agent, skill, 0, seconds] to the presser only, 0xE6 [agent, skill, 0] when it ends; only the player's own skills carry a 0xE5.
	## Ours: a dropped cast is 0x9F [59] then 0xE2 for the player and for the ally; a finished one is 0xA2, 0x9F [58], 0xE3, 0xE5 and no 0xE2; the ally has no 0xE5.
	var node = t.m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes, Actor.game_s()])
	node.fake_ready(5)
	var p = Players.local().agent
	var pid := int(Players.local().wire_agent)
	await t.get_tree().create_timer(2.0).timeout
	var fe: Dictionary = quiet_foe(node)
	var press := func(skill: int, tgt: int, inst: int) -> void: node._datagram(tg(press_dg(skill, tgt, inst)), Actor.game_s())
	var seq := func(m0: int, agent: int, sk: int) -> Array:  # the cast packets about (agent, sk) after m0, in order, as [header, sub]
		var out := []
		for e in log.slice(m0):
			var b: PackedByteArray = e[1]
			if e[0] == 0x9F and b.decode_u32(6) == agent and b.decode_u32(10) == sk:
				out.append([0x9F, b.decode_u32(2)])
			elif e[0] in [0xE2, 0xE3, 0xE4, 0xE5, 0xE6] and b.decode_u32(2) == agent and b.decode_u16(6) == sk:
				out.append([e[0], 0])
		return out
	# the player: Backfire is dropped half way (an interrupt), its recharge runs on
	var sk := 28
	p.global_position = fe.actor.global_position + Vector3(1.5, 0.0, 0.0)
	p.energy = p.max_energy
	var m0 := log.size()
	press.call(sk, int(fe.id), 31)
	var w := 0.0
	while w < 5.0 and log.slice(m0).filter(func(e): return e[0] == 0xA2).is_empty():
		await t.get_tree().create_timer(0.1).timeout
		w += 0.1
	p.interrupt("castpkt")
	await t.get_tree().create_timer(1.5).timeout
	var q: Array = seq.call(m0, pid, sk)
	var e2 := log.slice(m0).filter(func(e): return e[0] == 0xE2)
	var e5 := log.slice(m0).filter(func(e): return e[0] == 0xE5)
	var rc := float(p.skill(sk).get("recharge_time", 0.0))
	ok("player, dropped: 0x9F [59] then 0xE2 [agent, skill, 0], once each, no 0x9F [58]; the recharge runs on: 0xE5 (%s)" % str(q),
		q.slice(0, 2) == [[0x9F, 59], [0xE2, 0]] and q.count([0x9F, 59]) == 1 and not q.has([0x9F, 58]) and e2.size() == 1 and e2[0][1].decode_u32(8) == 0 and q.has([0xE5, 0]))
	ok("player, dropped: 0xE5 [agent, skill, instance 31, ceil(recharge %.1f) = %d] (%s)" % [rc, ceili(rc), str(e5.map(func(e): return [e[1].decode_u32(8), e[1].decode_u32(12)]))],
		e5.size() == 1 and e5[0][1].decode_u32(8) == 31 and e5[0][1].decode_u32(12) == ceili(rc))
	# the player: Backfire finished, no 0xE2
	await t.get_tree().create_timer(rc + 1.0).timeout
	p.energy = p.max_energy
	m0 = log.size()
	press.call(sk, int(fe.id), 32)
	w = 0.0
	while w < 10.0 and log.slice(m0).filter(func(e): return e[0] == 0xE5).is_empty():
		await t.get_tree().create_timer(0.1).timeout
		w += 0.1
	q = seq.call(m0, pid, sk)
	ok("player, finished: 0xE4, 0x9F [58], 0xE3, 0xE5 and no 0xE2 (%s)" % str(q), q == [[0xE4, 0], [0x9F, 58], [0xE3, 0], [0xE5, 0]])
	# the ally: a cast the engine drops is 0x9F [59] then 0xE2, one finished is 0xE4 and 0x9F [58]; the ally never has a 0xE5 (live: only the player's)
	var tries := 0
	while (node.ally.stage < 1 or not is_instance_valid(node.ally.actor)) and tries < 100:
		await t.get_tree().create_timer(0.1).timeout
		tries += 1
	var al = node.ally.actor
	ok("an ally is there to cast", is_instance_valid(al) and node._id(al) > 0)
	if is_instance_valid(al) and node._id(al) > 0:
		var aid: int = node._id(al)
		m0 = log.size()
		node.cast.started(al, {skill_id = sk, target = fe.actor}, Actor.game_s())
		node.cast.poll(Actor.game_s())  # its engine body is not casting sk: dropped
		q = seq.call(m0, aid, sk)
		ok("ally, dropped: 0x9F [59] then 0xE2, then the 0xE3 that closes her slot (milestone), no 0xE5 (%s)" % str(q), q == [[0x9F, 59], [0xE2, 0], [0xE3, 0]])
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func ench_end(t) -> void:
	## --demotest=enchend (milestone): an enchantment (table type 6) on the player runs out on its own: one 0x42, then one 0x44 with its number (protocol notes, 3, 7: every 0x42 has its 0x44).
	var node = t.m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	node.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var p = Players.local().agent
	var pid := int(Players.local().wire_agent)
	var sid := 0
	for i in range(1, 1400):
		if p.effects.skill_type(i) == 6:
			sid = i
			break
	ok("an enchantment skill id from the table (%d)" % sid, sid > 0)
	var m0 := log.size()
	p.effects.boost("armor", sid, 0.1, 2.0, true)  # what an enchantment's boost does
	await t.get_tree().create_timer(3.5).timeout
	var x42 := log.slice(m0).filter(func(e): return e[0] == 0x42 and e[1].decode_u32(2) == pid and e[1].decode_u16(6) == sid)
	var x44 := log.slice(m0).filter(func(e): return e[0] == 0x44 and e[1].decode_u32(2) == pid)
	ok("one 0x42 (%d) and one 0x44 with its number (%s, the 0x42's %s)" % [x42.size(), str(x44.map(func(e): return e[1].decode_u32(6))), str(x42.map(func(e): return e[1].decode_u32(12)))],
		x42.size() == 1 and x44.size() == 1 and x44[0][1].decode_u32(6) == x42[0][1].decode_u32(12))
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func earner(t) -> void:
	## --demotest=earner (modules foes, heroes, bridge, chests; milestone): a foe killed through the fight path (take_damage -> _die) sets the drop's earner, and the weapon
	## drop's 0x135 names that player's agent: the player's own kill, the hero ally's and a henchman's all go to the player (the top of the master chain, as the xp;
	## protocol notes: 13 of 13 drops are owned by the player's agent, none by a party member). A stale earner on a foe that dies again with no killer and no engager is cleared.
	roomy()
	var node = t.m.get_node("Chests")
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	while br.ally.stage < 1 or not is_instance_valid(br.ally.actor):
		await t.get_tree().create_timer(0.1).timeout
	await t.get_tree().create_timer(1.0).timeout
	var k = lk(br)
	k.e.state.gold = 500
	var h: String = br.hire(k, 1, Actor.game_s())
	await t.get_tree().create_timer(2.5).timeout
	var pid := int(Players.local().wire_agent)
	var killers := [["the player", Players.local().agent], ["the hero ally", br.ally.actor]]
	var hench = br.party.slice(1).filter(func(m): return is_instance_valid(m.actor) and m.actor != br.ally.actor).map(func(m): return m.actor)
	ok("a henchman is hired ('%s', %d in the party)" % [h, br.party.size()], h == "" and not hench.is_empty())
	if not hench.is_empty():
		killers.append(["the henchman", hench[0]])
	var spare: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and not a.is_queued_for_deletion())
	var first = null
	for i in killers.size():
		var by = killers[i][1]
		var foe = spare[i]
		foe.take_damage(foe.health + 100000, by)
		await t.get_tree().create_timer(0.3).timeout
		var earner = foe.get_meta("earner") if foe.has_meta("earner") else null
		var o0: int = log.size()
		var kept: Array = preload("res://hooks.gd").ask("loot_roll", [foe, [["Sword", 1]]], [])
		var own := log.slice(o0).filter(func(m): return m[0] == 0x135)
		ok("%s kills a foe: the earner is the player, the 0x135 owner is agent %d (%s)" % [killers[i][0], pid, str(own.map(func(m): return m[1].decode_u16(6)))],
			earner == Players.local().agent and kept.is_empty() and own.size() == 1 and own[0][1].decode_u16(6) == pid)
		if first == null:
			first = foe
	var unengaged: Array = spare.filter(func(a): return is_instance_valid(a) and a.alive() and not a.has_meta("xp_to") and not a.has_meta("earner"))  # picked by what the claim needs, not by list order (the seed decides who was engaged)
	ok("a foe nobody engaged (no xp_to) is there (%d)" % unengaged.size(), not unengaged.is_empty())
	if unengaged.is_empty():
		return
	var stale = unengaged[0]  # it kept an earner from a death before a fade-retake: it dies again by no one
	stale.set_meta("earner", Players.local().agent)
	stale.take_damage(stale.health + 100000, null)
	await t.get_tree().create_timer(0.3).timeout
	var stale_earner = stale.get_meta("earner") if stale.has_meta("earner") else null
	ok("a retaken foe that dies with no killer and no engager keeps no earner (%s); an engaged one is the engager's (XP-5), as its xp" % str(stale_earner), stale_earner == null)
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func weapons(t) -> void:
	## --demotest=weapons (modules foes, heroes, bridge, chests; milestone): every weapon main.gd _drop can roll (a weapon_type item, not a wp_ one) reaches the wire
	## as a ground item (0x161, 0x135 to the earner, 0x15A, then the type-4 0x20) when a boss drops it, and the boss's own kill (a weapon at chance 1.0) puts one there.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var names: Array = Content.data("items").filter(func(it): return it.get("weapon_type") and not String(it.id).begins_with("wp_")).map(func(it): return String(it.name))
	t.m.get_node("Chests").cfg.keys["foe"] = 0.0  # gauntlet: no foe key on top of the weapon (demoloot has the keys)
	var boss = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.has_meta("boss"))[0]
	boss.set_meta("earner", Players.local().agent)
	var pid := int(Players.local().wire_agent)
	var bad := []
	for n in names:
		var o0: int = log.size()
		var kept: Array = preload("res://hooks.gd").ask("loot_roll", [boss, [[n, 1]]], [])
		var hs: Array = log.slice(o0).map(func(m): return m[0])
		var own := log.slice(o0).filter(func(m): return m[0] == 0x135)
		if not (kept.is_empty() and hs == [0x161, 0x135, 0x15A, 0x20] and own[0][1].decode_u16(6) == pid):
			bad.append("%s (kept %s, sent %s)" % [n, str(kept), str(hs.map(func(h): return "%X" % h))])
	ok("each of the %d rollable weapons goes to the ground (0x161, 0x135 to her, 0x15A, 0x20): %s" % [names.size(), str(bad)], names.size() >= 13 and bad.is_empty())
	var o1: int = log.size()
	boss.take_damage(boss.health + 100000, Players.local().agent)
	await t.get_tree().create_timer(0.5).timeout
	var items := log.slice(o1).filter(func(m): return m[0] == 0x161)
	ok("the boss's kill (an item at chance 1.0, B9) puts %d item(s) on the wire as a ground item (a made weapon by its stand-in's row)" % items.size(), items.size() >= 1 and log.slice(o1).any(func(m): return m[0] == 0x135))
	var made: Dictionary = preload("res://drops.gd").make(0.1, 0.1, 0.99, 0.5)  # B9-2: a gold made weapon (a modded, unidentified item with no row of its own)
	var o2: int = log.size()
	var kept2: Array = preload("res://hooks.gd").ask("loot_roll", [boss, [[String(made.name), 1]]], [])
	ok("B9-2: a made weapon (%s) goes to the ground by a stand-in row: 0x161, 0x135 to her, 0x15A, 0x20 (kept %s, sent %s)" % [made.name, str(kept2), str(log.slice(o2).map(func(m): return "%X" % m[0]))], kept2.is_empty() and log.slice(o2).map(func(m): return m[0]) == [0x161, 0x135, 0x15A, 0x20])
	var R := preload("res://runes.gd")
	var up: Dictionary = Content.data("items").filter(func(it): return it.get("slot") == "upgrade")[0]
	for row in [[R.item_for(R.all_keys()[0]).name, "a rune"], [String(up.name), "a weapon upgrade"]]:
		var o3: int = log.size()
		var kept3: Array = preload("res://hooks.gd").ask("loot_roll", [boss, [[String(row[0]), 1]]], [])
		var sent3: Array = log.slice(o3).map(func(m): return m[0])
		var type8: bool = log.slice(o3).any(func(m): return m[0] == 0x161 and m[1].decode_u32(10) == 8)
		ok("B9: %s (%s) goes to the ground as the wire's own item: 0x161 of type 8, 0x135 to her, 0x20, no 0x15A (kept %s, sent %s)" % [row[1], row[0], str(kept3), str(sent3.map(func(h): return "%X" % h))], kept3.is_empty() and sent3 == [0x161, 0x135, 0x20] and type8)
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func look_body(t, prof: int, file: int, part: int) -> void:
	## --demotest=lookbody (--look=hero_02), lookbody5 (--look=hero_03) (route 4, protocol notes; playable-roster step 1): the row's body goes to the relay
	## as notes before the 0x90, with the player's others: 0xAE [0, npc], 0x56 [npc, file, .., flags 524], 0x57 [npc, 1, part]. The relay sends them with
	## the player's 0x20 at load (the fork's tests.c, test_body_at_load). Owing its 0x57 files (flag 4, none) there are none; after the 0x90 the bridge sends none.
	var node = t.m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes, Actor.game_s()])
	var npc := int(node.look.cfg.npc)
	var body: Dictionary = node.look.row().get("body", {})
	var files: Array = body.get("files", [])
	body.files = []
	ok("%s: a body owing its 0x57 files has no notes" % node.look.row().get("id"), not files.is_empty() and node.look.notes().is_empty())
	body.files = files
	lk(node).note_at = 0.0
	for _f in 2:  # the tree's physics_frame comes before the nodes' own
		await t.get_tree().physics_frame
	var got: Array = log.filter(func(e): return e[0] in [0x56, 0x57, 0xAE])
	ok("before the 0x90 the relay gets the body's notes 0xAE, 0x56, 0x57 (%s)" % str(got.map(func(e): return "%X" % e[0])), got.map(func(e): return e[0]) == [0xAE, 0x56, 0x57])
	ok("the body's notes come before the morale, the burst's last (the relay holds the load until it)", log.size() >= 4 and log[3][0] == 0x9F and log[-1][0] == 0x9C)
	if got.size() == 3:
		ok("0xAE [0, %d], 0x56 [%d, %d, .., 0x64000000, .., flags 524, profession %d, level 5], 0x57 [%d, 1, %d]" % [npc, npc, file, prof, npc, part], got[0][1].decode_u32(2) == 0
			and got[0][1].decode_u32(6) == npc and got[1][1].decode_u32(2) == npc and got[1][1].decode_u32(6) == file and got[1][1].decode_u32(14) == 0x64000000
			and got[1][1].decode_u32(22) == 524 and got[1][1].decode_u8(26) == prof and got[1][1].decode_u8(27) == 5
			and got[2][1].decode_u32(2) == npc and got[2][1].decode_u32(6) == 1 and got[2][1].decode_u32(10) == part)
	log.clear()
	node.fake_ready(prof)
	await t.get_tree().create_timer(3.0).timeout
	ok("after the 0x90 the bridge sends no body (the relay did, at load)", log.filter(func(e): return (e[0] in [0x56, 0x57] and e[1].decode_u32(2) == npc) or (e[0] == 0xAE and e[1].decode_u32(2) != int(node.ally.cfg.agent))).is_empty())
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


const TOME_IDS := [2, 1, 330, 331, 336, 346, 382, 384, 394, 396, 407, 411, 431, 432, 436, 446, 247, 248, 252, 281, 288, 296, 299, 307, 83, 100, 105,
	109, 115, 135, 153, 156, 26, 27, 28, 31, 40, 76, 180, 194, 197, 200, 220, 230]  # the census's 44 presearing ids (the module's trainers plus a quest reward)


func tome_gate(t) -> void:
	## --demotest=tomegate (milestone of -n, a census, not a gate of its own): each presearing id alone in slot 0, pressed over the fake wire as the
	## client sends it (0x46: a foe for the table's target 5, the player for 0, else 0), with energy and adrenaline full. One line per id: the answer's
	## headers in order, 0xE6 at the recharge's end, the foe's or own change, and the engine's refusal line if any. run-s1's form is the measure.
	var node = t.m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes, Actor.game_s()])
	node.fake_ready(1)
	var p = Players.local().agent
	await t.get_tree().create_timer(2.0).timeout
	var inst := 100
	var done := 0
	for sk in TOME_IDS:
		var row: Dictionary = Content._ref("skills").get(str(sk), {})
		Game.me.look.profession = maxi(int(row.get("profession", 1)), 1)
		var live: Array = node.agents.values().filter(func(e): return not e.dead and e.actor.alive())
		if live.is_empty():
			break
		var fe: Dictionary = live[0]
		p.global_position = fe.actor.global_position + Vector3(1.5, 0.0, 0.0)
		fe.actor.health = fe.actor.max_health
		p.health = p.max_health
		p.energy = p.max_energy
		p.adrenaline[sk] = 100000
		p._recharge.erase(sk)
		p.bar[0] = sk
		var wt: Array = row.get("weapons", [])  # an attack row holds its own weapon: the first item of the table's first type
		var arm: Array = [] if wt.is_empty() else Content.data("items").filter(func(it): return it.get("weapon_type", "") == wt[0])
		Game.me.equipped["weapon"] = arm[0].id if not arm.is_empty() else ""
		var hp0: float = fe.actor.health
		var fx0: int = p.effects.get_child_count()
		var m0 := log.size()
		inst += 1
		var aim := int(row.get("target", 0))
		node._datagram(tg(press_dg(sk, int(fe.id) if aim == 5 else int(Players.local().wire_agent) if aim == 0 else 0, inst)), Actor.game_s())
		var wait: float = float(row.get("activation", 0.0)) + float(row.get("recharge", 0)) + 3.0
		var w := 0.0
		var hurt := false
		while w < wait and log.slice(m0).filter(func(e): return e[0] == 0xE6).is_empty():
			await t.get_tree().create_timer(0.25).timeout
			w += 0.25
			hurt = hurt or not fe.actor.alive() or fe.actor.health < hp0
			for e in node.agents.values().filter(func(e): return not e.dead and e.actor.alive()):
				e.actor.health = e.actor.max_health  # the foes stay up for the next ids (the party fights too)
			p.health = p.max_health
		var pid := int(Players.local().wire_agent)  # the player's own answers: 0xA0, 0xA2, 0x9F name the agent at byte 6, 0xE3, 0xE5, 0xE6 at byte 2
		var heads: Array = log.slice(m0).filter(func(e): return (e[0] in [0xA0, 0xA2, 0x9F] and e[1].decode_u32(6) == pid) or (e[0] in [0xE3, 0xE5, 0xE6] and e[1].decode_u32(2) == pid)) \
			.map(func(e): return "%X.%d" % [e[0], e[1].decode_u32(2)] if e[0] in [0xA0, 0xA2, 0x9F] else "%X" % e[0])
		print("opengw demo: tomegate %d p%d type%d target%d %s: %s; foe %s; own effects %+d; energy %d/%d" % [sk, int(row.get("profession", 0)), int(row.get("type", 0)), aim, p.weapon().get("weapon_type", ""),
			" ".join(heads), "hurt" if hurt else "same", p.effects.get_child_count() - fx0, p.energy, p.max_energy])
		p.bar[0] = 0
		done += 1
	ok("%d of %d ids pressed, 0 dropped (%s)" % [done, TOME_IDS.size(), str(node.wire.dropped)], done == TOME_IDS.size() and node.wire.dropped.is_empty())


func charpick(t) -> void:
	## --demotest=charpick --charpick=<profession> (--zone=map148; with or without --look): the character is chosen on the client's own screen, so no launch arg names
	## the row. The first 0x90's profession byte (19) takes the default_unlocked heroes row of that profession: its bar and weapon go on the engine's player before the
	## ally starts (she is never the row played), its body goes out once the player's agent is adopted (0x56, 0x57, then 0xAE [the player's agent, npc]: the relay had
	## no notes for it at this load), the row does not stand among the outpost's heroes (cs/city), and a later zone load (a new bridge node, the process kept) sends the body as notes
	## before its 0x90 and no body after it. With --look the launch arg's row stands whatever the 0x90 says, as before: notes before the 0x90, no body after.
	var node = t.m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes, Actor.game_s()])
	var args := Array(OS.get_cmdline_user_args())
	var prof := int("".join(args.filter(func(a): return a.begins_with("--charpick="))).trim_prefix("--charpick="))
	var asked: String = "".join(args.filter(func(a): return a.begins_with("--look="))).trim_prefix("--look=")
	var want: String = asked if asked != "" else ["", "hero_02", "hero_47", "hero_48", "hero_46", "hero_03", "hero_49"][prof]
	var row: Dictionary = node.look.roster.heroes.filter(func(r): return r.id == want)[0]
	var npc := int(node.look.cfg.npc)
	var e = Players.local()
	var bodies := func(from: int) -> Array: return log.slice(from).filter(func(m): return (m[0] in [0x56, 0x57] and m[1].decode_u32(2) == npc) or (m[0] == 0xAE and m[1].decode_u32(6) == npc)).map(func(m): return [m[0], m[1].decode_u32(2)])
	var join := func() -> void:  # the client's 0x90: the profession at 19, OT's agent (2) at 20, from OT player 1
		node._datagram(dg(0x90, [["u", 0], ["u", 0], ["u", 0], ["u", 0], ["b", 0], ["b", 0], ["b", 0], ["b", 0], ["b", 0]]).slice(0, 19) + PackedByteArray([prof, 2, 0, 0, 0, 1, 0, 0, 0, 0, 0]), Actor.game_s())
	lk(node).note_at = 0.0
	for _f in 2:  # the tree's physics_frame comes before the nodes' own
		await t.get_tree().physics_frame
	ok("before the first 0x90 %s (%s), and the notes end with the morale" % ["the launch arg's body is in the notes" if asked != "" else "no row is known: no body in the notes", str(bodies.call(0))],
		bodies.call(0) == ([[0xAE, 0], [0x56, npc], [0x57, npc]] if asked != "" else []) and not log.is_empty() and log[-1][0] == 0x9C and node.look.pick == "")
	var f0 := log.size()
	join.call()
	var p = e.agent
	ok("the 0x90's profession %d took the heroes row %s (pick '%s') before the bridge is ready" % [prof, want, node.look.pick], node.look.pick == want and not lk(node).is_ready)
	ok("its bar is the engine player's (%s, the row's %s), each skill learned, and its weapon (%s) is in hand" % [str(p.bar), str(row.bar), str(e.state.equipped.get("weapon"))],
		p.bar.slice(0, row.bar.size()).map(func(i): return int(i)) == row.bar.map(func(i): return int(i)) and row.bar.all(func(i): return e.state.learned.has(int(i))) and (not row.has("weapon") or e.state.equipped.get("weapon") == row.weapon))
	while not lk(node).is_ready or node.ally.stage < 1:
		await t.get_tree().create_timer(0.05).timeout
	await t.get_tree().create_timer(1.0).timeout
	var got: Array = bodies.call(f0)
	if asked == "":
		ok("ready: the player's body goes out once, 0x56 and 0x57 for npc %d, then 0xAE on the player's agent 2 (%s)" % [npc, str(got)], got == [[0x56, npc], [0x57, npc], [0xAE, 2]])
		var b56: Array = log.slice(f0).filter(func(m): return m[0] == 0x56 and m[1].decode_u32(2) == npc)
		ok("the 0x56 is the row's: file %d, flags %d, profession %d" % [int(row.body.file), int(row.body.flags), int(row.profession)],
			b56.size() == 1 and b56[0][1].decode_u32(6) == int(row.body.file) and b56[0][1].decode_u32(22) == int(row.body.flags) and b56[0][1].decode_u8(26) == int(row.profession))
		var at_ae: int = log.find(log.slice(f0).filter(func(m): return m[0] == 0xAE and m[1].decode_u32(6) == npc)[0]) if got.size() == 3 else -1
		ok("and it goes before anything of the ally's (her 0x59 comes after it)", at_ae >= 0 and log.slice(f0, at_ae).filter(func(m): return m[0] == 0x59).is_empty())
	else:
		ok("ready: the bridge sends no body for the player (the relay did, at load): %s" % str(got), got.is_empty())
	var seat: String = node.ally._hero()[0].id
	var def: String = String(node.ally.cfg.row)
	ok("the ally is %s: not the row played, and the default %s unless that is played" % [seat, def], seat != want and (seat == def or want == def) and node.party.all(func(m): return m._hero()[0].id != want))
	var hp = node.get("hero_pick")
	var open: Array = node.look.roster.heroes.filter(func(r): return r.get("default_unlocked")).map(func(r): return r.id)
	var offered: Array = hp._rows(lk(node)).map(func(r): return r.id)
	var standing: Array = hp.stand.values().map(func(x): return x.row)
	ok("cs/city: the other default heroes each stand in %s as an npc, not %s (%s; offered %s)" % [Game.zone, want, str(standing), str(offered)],
		open.size() == 6 and offered == open.filter(func(i): return i != want) and standing == offered)
	var Look = load("res://modules/bridge/look.gd")
	node.look = Look.new(node)  # the next zone load: the scene reloads, a new bridge node with a new look and new Links, the process and the Players entry kept
	node.links.clear()
	e.wire_player = 0
	node._links()
	lk(node).note_at = 0.0
	f0 = log.size()
	for _f in 2:
		await t.get_tree().physics_frame
	ok("the next zone load: the body is in the notes before its 0x90, 0xAE [0, %d], 0x56, 0x57, the morale last (%s)" % [npc, str(bodies.call(f0))],
		lk(node).ready_at < 0.0 and bodies.call(f0) == [[0xAE, 0], [0x56, npc], [0x57, npc]] and log[f0][0] == 0xAE and log[-1][0] == 0x9C)
	f0 = log.size()
	join.call()
	while not lk(node).is_ready:
		await t.get_tree().create_timer(0.05).timeout
	await t.get_tree().create_timer(0.5).timeout
	ok("and after that 0x90 the row is still %s and the bridge sends no body (the relay has the notes): %s" % [node.look.pick, str(bodies.call(f0))], node.look.pick == want and bodies.call(f0).is_empty())
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func look(t, pick: String, prof := 1) -> void:
	## --demotest=look (--look=hero_02), lookno (no --look), lookbad (--look=hero_99, no such row): the engine side of a hero. The look and the bar's icons are the character's
	## DB row, so nothing for them goes on the wire (no 0x57, 0xAE or 0xD9, and every foe's 0x56 is byte for byte what it was); a row puts its bar and weapon on
	## the engine's player from the 0x90 on, no row or an unknown id leaves the player's own.
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes, Actor.game_s()])
	Content.overrides["ally_model_wait_s"] = 1.0
	lk(node).note_at = 0.0
	for _f in 2:  # the tree's physics_frame comes before the nodes' own
		await t.get_tree().physics_frame
	var notes: Array = log.map(func(e): return [e[0], e[1].decode_u32(2), e[1].decode_u32(6)] + ([e[1].decode_u32(10)] if e[0] == 0x9F else []))
	var me = Players.local().agent
	ok("before any 0x90 the relay gets the player's max health, max energy, energy regen (0xA2 43) and morale for its loads, agent 0 (protocol notes, 7): %s" % str(notes),
		notes.slice(-7) == [[0x9F, 42, 0, int(me.max_health)], [0x9F, 41, 0, int(me.max_energy)], [0xA2, 43, 0], [0x9F, 36, 0, 1], [0x37, 0, 0], [0xE9, 0, 0], [0x9C, 0, int(node.cfg.morale)]] and me.max_health > 0 and me.max_energy > 0
		and notes.slice(0, -7).map(func(x): return x[0]) == ([0xAE, 0x56, 0x57] if pick != "" else []))  # a row's body first, the 0x9C last: the relay holds the load until the 0x9C (ro1c's race)
	log.clear()
	await t.get_tree().create_timer(Content.knob("bridge_note_every_s") * 1.5, false).timeout  # run-ll1: the relay's port opens only at Play, so one note at start is lost
	ok("with no 0x90 yet the notes repeat every note_every_s (%d sent in %.2f s)" % [log.size(), Content.knob("bridge_note_every_s") * 1.5], lk(node).ready_at < 0.0 and log.filter(func(e): return e[0] == 0x9C).size() >= 1)
	log.clear()
	node.fake_ready(prof)
	ok("the 0x90 profession %d with the launch arg took the heroes row '%s'" % [prof, pick], node.look.pick == pick)
	var p = Players.local().agent
	await t.get_tree().create_timer(4.0).timeout
	var pid := int(Players.local().wire_agent)
	var lvt: Array = Content.data("progression").levels
	ok("max health: the table gives 100 at level 1 and 120 at level 2 (protocol notes: 0x9F 42 100, then 120 at the level-up), the player at level %d has %d" % [p.level, p.max_health],
		int(lvt[1].base_health) == 100 and int(lvt[2].base_health) == 120 and (p.level != 1 or p.max_health == 100))
	if pick != "":
		var wp: Dictionary = p.weapon()
		ok("the kit's weapon swings every 1.75 s for 4 to 7 (B1 Q4: a player's hit on a level-1 foe, median 6, n=37, 1.75 s swing; protocol notes: median 1.75 s over 12 swings): %s %.2f s %s-%s" % [Game.me.equipped.get("weapon"), wp.attack_interval_s, wp.damage_min, wp.damage_max],
			absf(float(wp.attack_interval_s) - 1.75) < 0.001 and float(wp.damage_min) == 4.0 and float(wp.damage_max) == 7.0)
	var foes: Array = log.filter(func(e): return e[0] == 0x56 and not e[1].decode_u32(2) in [int(node.ally.cfg.npc), int(node.look.cfg.npc), int(node.cfg.trainer.npc)])  # the trainer is no foe
	var same := true
	for e in foes:
		var sc: int = e[1].decode_u32(14)
		var nm: Array = node.cfg.boss_name if sc == int(node.cfg.get("boss_scale_token", -1)) and node.cfg.has("boss_name") else node.cfg.npc_name
		var def := [e[1].decode_u32(2), e[1].decode_u32(6), 0, sc, 0, int(node.cfg.get("foe_npc_flags", 0)), e[1].decode_u8(26), e[1].decode_u8(27), nm.size()] + nm
		while def.size() < 17:
			def.append(0)
		same = same and sc in [int(node.cfg.scale_token), int(node.cfg.get("boss_scale_token", node.cfg.scale_token))] and e[1] == node.wire.frame(0, 0x56, def)  # a foe body is the world's
	ok("%d foe kinds sent 0x56, each byte for byte the old form (flags from the foe_npc_flags row; second file, fifth value 0)" % foes.size(), not foes.is_empty() and same)
	var worn: Array = log.filter(func(e): return (e[0] == 0xD9 and e[1].decode_u32(2) != int(node.ally.id)) or (e[0] in [0x56, 0x57] and e[1].decode_u32(2) == int(node.look.cfg.npc)) or (e[0] == 0xAE and e[1].decode_u32(2) != int(node.ally.cfg.agent))).map(func(e): return e[0])
	ok("after the 0x90 nothing of the player's look is on the wire, no body (the relay sends it at load) and no bar (%s)" % str(worn), worn.is_empty())
	var fa: Array = log.filter(func(e): return e[0] == 0x20 and e[1].decode_u32(6) & 0xF0000000 == 0x20000000 and e[1].decode_u32(2) != int(node.ally.id) and e[1].decode_u32(2) != node.trainer.id)
	ok("%d foe 0x20s carry live's kind 9, 12.0 and 'mon1' (F62)" % fa.size(), not fa.is_empty() and fa.all(func(e): return e[1].decode_u8(11) == 9 and e[1].decode_u32(39) == 0x41400000 and e[1].decode_u32(43) == 1836019249))
	var al = node.ally.actor
	var aid := int(node.ally.id)
	var body: Array = log.filter(func(e): return e[0] in [0x56, 0x57, 0x59, 0x20, 0xAE, 0x161, 0x6E] and (not e[0] in [0x20, 0xAE] or e[1].decode_u32(2) == aid) and (not e[0] in [0x56, 0x57] or e[1].decode_u32(2) == int(node.ally.cfg.npc)))
	var kinds: Array = body.map(func(e): return e[0])
	var her: Dictionary = node.look.roster.heroes.filter(func(r): return r.id == ("hero_02" if pick == "hero_03" else "hero_03"))[0]
	ok("her npc %d wears her row's body: 0x56 with file %d and its 0x57 before her 0x20, 0xAE [%d, %d] after it, never the old stand-in (%s)" % [int(node.ally.cfg.npc), int(her.body.file), aid, int(node.ally.cfg.npc), str(kinds)],
		kinds.slice(0, 3) == [0x56, 0x57, 0x59] and body[0][1].decode_u32(6) == int(her.body.file) and kinds.slice(-3) == [0x20, 0xAE, 0x6E] and body[-2][1].decode_u32(6) == int(node.ally.cfg.npc))
	if pick == "hero_02":  # the other row, hero_03: her bar on the engine, her body a player-class agent (0x59 first, F60), her worn items before 0x6E (F24)
		var wids := [20010, 20012, 20013, 20014, 20015, 20016]  # her npc's weapon (protocol notes), then her armour
		ok("the ally is the row not picked: bar %s, profession %d" % [str(al.bar.slice(0, 4)), int(al.get_meta("profession", 0))], al.bar.slice(0, 4) == [26, 40, 28, 27] and int(al.get_meta("profession", 0)) == 5)
		ok("her player-class body: 0x59 [100, %d], six 0x161 before the 0x20 with class 0x30000064 (protocol notes), 0x6E right after it with them in live's order (F61: weapon, chest, feet, legs, hands, head) (%s)" % [aid, str(kinds)], kinds == [0x56, 0x57, 0x59, 0x161, 0x161, 0x161, 0x161, 0x161, 0x161, 0x20, 0xAE, 0x6E]
			and body[2][1].decode_u32(2) == 100 and body[2][1].decode_u32(6) == aid and body[9][1].decode_u32(6) == 0x30000064 and body.slice(3, 9).map(func(e): return int(e[1].decode_u32(2))) == wids
			and range(9).map(func(k): return int(body[11][1].decode_u32(6 + 4 * k))) == [wids[0], 0, wids[1], wids[4], wids[2], wids[5], wids[3], 0, 0])
		while not node.ally.up():
			await t.get_tree().create_timer(0.25).timeout
		var fo: Dictionary = node.agents.values().filter(func(e): return not e.dead and e.actor.alive())[0]
		var mc := log.size()
		node._tap("cast_start", al, {skill_id = 26, target = fo.actor})
		node._tap("cast_finish", al, {skill_id = 26, target = fo.actor})
		var cs: Array = log.slice(mc).map(func(e): return [e[0], e[1].decode_u32(2), e[1].decode_u32(6)])
		ok("her spell shows as the player's do: 0xA0 [60], 0xA2 [61], 0xE4, 0x9F [58], and (milestone) the 0xE3 that closes the bar slot for %d (%s)" % [aid, str(cs)], cs == [[0xA0, 60, aid], [0xA2, 61, aid], [0xE4, aid, 26], [0x9F, 58, aid], [0xE3, aid, 26]])  # milestone's 0xE4 (live: the skill activates) sits before the cast's end
		var mf := log.size()  # a fight: the player attacks a foe; she takes his target, swings at it and casts from her own bar on her own AI
		p.global_position = fo.actor.global_position + Vector3(2.0, 0.0, 0.0)
		al.global_position = p.global_position + Vector3(0.0, 0.0, 2.0)
		p.foe = fo.actor
		p.attacking = true
		var on_foe := func(ids: Array) -> Array: return log.slice(mf).filter(func(e): return e[0] == 0xA0 and e[1].decode_u32(2) in ids and e[1].decode_u32(6) == aid and e[1].decode_u32(10) == int(fo.id))
		var wf := 0.0
		while wf < 15.0 and (on_foe.call([4]).is_empty() or on_foe.call([50, 60]).is_empty()):
			await t.get_tree().create_timer(0.25).timeout
			wf += 0.25
		ok("a fight: on his target %d she swings (%d 0xA0 [4]) and casts (%d 0xA0 [50/60]) within %.1f s" % [int(fo.id), on_foe.call([4]).size(), on_foe.call([50, 60]).size(), wf],
			not on_foe.call([4]).is_empty() and not on_foe.call([50, 60]).is_empty())
		p.attacking = false
	var hammer: bool = p.weapon().get("weapon_type") == "hammer"
	ok("the engine's bar %s, weapon %s" % [str(p.bar.slice(0, 4)), p.weapon().get("weapon_type")], (p.bar.slice(0, 3) == [346, 1, 331] and hammer and [346, 1, 331].all(func(i): return Game.me.learned.has(i))) if pick == "hero_02" else (not p.bar.has(346) and not hammer))
	if pick == "hero_02":  # the press path (0x46 / 0x27, one handler): 356 on a foe, a press while it recharges, a skill that is not on the bar
		# The kit (Frenzy, Healing Signet: self-cast; Hammer Bash: adrenaline, not pressable at the start) has no energy skill that takes a foe, so the
		# case's own two skills go on the engine's bar (slots 4 and 5, learned): 356 (a hammer attack, 5 energy, recharge 6) and 322 (any melee, recharge 3).
		# The claims below are the handler's, not the kit's; the kit's own press is the case after them.
		while p.bar.size() < 5:
			p.bar.append(0)
		p.bar[3] = 356
		p.bar[4] = 322
		lk(node).sent_bar = p.bar.duplicate()  # milestone: a bar edit reaches the client now; this fixture is its start, not what the restart is checked for
		for kid in [356, 322]:
			if not Game.me.learned.has(kid):
				Game.me.learned.append(kid)
		var press := func(skill: int, tgt: int, inst: int, h := 0x46) -> void: node._datagram(tg(press_dg(skill, tgt, inst, h)), Actor.game_s())
		var fe: Dictionary = node.agents.values().filter(func(e): return not e.dead and e.actor.alive())[0]
		p.global_position = fe.actor.global_position + Vector3(1.0, 0.0, 0.0)
		var m0 := log.size()
		press.call(356, int(fe.id), 7)
		var w := 0.0
		while w < 8.0 and log.slice(m0).filter(func(e): return e[0] == 0xE5).is_empty():
			await t.get_tree().create_timer(0.25).timeout
			w += 0.25
		var seq: Array = log.slice(m0).filter(func(e): return e[0] in [0xA0, 0x9F, 0xE3, 0xE5] and e[1].decode_u32(2) in [50, 46, pid]).map(func(e): return e[0])
		var e5 := log.slice(m0).filter(func(e): return e[0] == 0xE5 and e[1].decode_u32(2) == pid)
		ok("a press of 356 on agent %d: 0xA0 [50], 0x9F [46], 0xE3 then 0xE5 with the instance 7 and a recharge (%s)" % [int(fe.id), str(seq)],
			e5.size() == 1 and e5[0][1].decode_u16(6) == 356 and e5[0][1].decode_u32(8) == 7 and e5[0][1].decode_u32(12) >= 3 and seq.slice(0, 2) == [0xA0, 0x9F] and seq.slice(2) == [0xE3, 0xE5]
			and log.slice(m0).filter(func(e): return e[0] == 0xA0 and e[1].decode_u32(2) == 50 and e[1].decode_u32(6) == pid and e[1].decode_u32(10) == int(fe.id) and e[1].decode_u32(14) == 356).size() == 1)
		var m1 := log.size()
		press.call(356, int(fe.id), 8)
		press.call(999, int(fe.id), 9, 0x27)
		await t.get_tree().create_timer(0.5).timeout
		var rel: Array = log.slice(m1).filter(func(e): return e[0] in [0xE3, 0xE5] or (e[0] == 0xA0 and e[1].decode_u32(2) == 50))
		ok("a press while it recharges, and a skill not on the bar: 0xE3 alone each (instances 8, 9), no 0xE5 or 0xA0 (%d messages)" % rel.size(),
			rel.size() == 2 and rel.all(func(e): return e[0] == 0xE3 and e[1].decode_u32(2) == pid) and rel[0][1].decode_u32(8) == 8 and rel[1][1].decode_u32(8) == 9)
		var mp := log.size()
		press.call(999, 0, 10)
		var pair: Array = log.slice(mp).filter(func(e): return e[0] == 0xAC).map(func(e): return [e[1].decode_u32(2), e[1][6]])
		ok("a press with no target: 0xAC [foe, 1] then [own, 0] (%s)" % str(pair), pair.size() == 2 and pair[0][0] in node.agents.values().map(func(e): return int(e.id)) and pair[0][1] == 1 and pair[1] == [pid, 0])
		var mq := log.size()
		press.call(999, int(fe.id), 11)
		ok("a press on a target sends no 0xAC", log.slice(mq).filter(func(e): return e[0] == 0xAC).is_empty())
		var far := {}
		for e in node.agents.values():
			far[e.actor] = e.actor.global_position
			e.actor.global_position = p.global_position + Vector3((node.Actor.aggro_range() + 50.0) * Game.SCALE, 0.0, 0.0)
		var mr := log.size()
		press.call(999, 0, 12)
		for a in far:
			a.global_position = far[a]
		ok("a press with no target and every foe past earshot picks none: no 0xAC", log.slice(mr).filter(func(e): return e[0] == 0xAC).is_empty())
		w = 0.0
		while w < 12.0 and log.filter(func(e): return e[0] == 0xE6 and e[1].decode_u32(2) == pid).is_empty():
			await t.get_tree().create_timer(0.25).timeout
			w += 0.25
		var e6: Array = log.filter(func(e): return e[0] == 0xE6 and e[1].decode_u32(2) == pid)
		var e5t: float = log.filter(func(e): return e[0] == 0xE5 and e[1].decode_u32(2) == pid)[0][2]
		ok("the recharge ends: exactly one 0xE6 [%d, 356, instance 7], %.1f s after the 0xE5's %d s (%d)" % [pid, e6[0][2] - e5t if not e6.is_empty() else -1.0, e5[0][1].decode_u32(12), e6.size()], e6.size() == 1 and e6[0][1].decode_u16(6) == 356 and e6[0][1].decode_u32(8) == 7 and e6[0][2] - e5t >= float(e5[0][1].decode_u32(12)) - 1.0)
		var near_e: Dictionary = {}
		for e in node.agents.values().filter(func(e): return not e.dead and e.actor.alive()):
			if near_e.is_empty() or p.global_position.distance_to(e.actor.global_position) < p.global_position.distance_to(near_e.actor.global_position):
				near_e = e
		near_e.actor.global_position = p.global_position + Vector3(500.0 * Game.SCALE, 0.0, 0.0)  # in earshot: one 7396 u off is picked no more (run-g2)
		var m2 := log.size()
		press.call(322, 0, 10)  # a press with no target: the nearest foe
		await t.get_tree().create_timer(0.5).timeout
		var a0 := log.slice(m2).filter(func(e): return e[0] == 0xA0 and e[1].decode_u32(2) == 50 and e[1].decode_u32(14) == 322)
		ok("a press of 322 with target 0 takes the nearest foe (agent %d): its 0xA0 [50] names it (%d sent)" % [int(near_e.id), a0.size()], a0.size() == 1 and a0[0][1].decode_u32(10) == int(near_e.id))
		var mk := log.size()  # the kit's own press: Frenzy (a stance, self-cast, 5 energy, 4 s recharge), the kit's first. milestone: protocol notes and 3 (8 uses of 346) send no 0xA0 [50] at a self-target use, so none here
		p.energy = p.max_energy
		press.call(346, pid, 13)
		await t.get_tree().create_timer(0.5).timeout
		var kseq: Array = log.slice(mk).filter(func(e): return e[0] in [0xE3, 0xE5, 0xE6] or (e[0] == 0xA0 and e[1].decode_u32(2) == 50 and e[1].decode_u32(6) == pid)).map(func(e): return e[0])  # the foes' own 0xA0 swings are not the press's
		var k5 := log.slice(mk).filter(func(e): return e[0] == 0xE5)
		ok("a press of Frenzy (346), the kit's self-cast skill: 0xE5 then 0xE3 with instance 13 and a 4 s recharge (%s)" % str(kseq),
			kseq == [0xE5, 0xE3] and k5[0][1].decode_u16(6) == 346 and k5[0][1].decode_u32(8) == 13 and k5[0][1].decode_u32(12) == 4)
		var live_order: Array = log.slice(mk).filter(func(e): return (e[0] in [0xE4, 0xE5, 0xE3, 0x42] and e[1].decode_u32(2) == pid) or (e[0] == 0xA2 and e[1].decode_u32(2) == 62 and e[1].decode_u32(6) == pid) or (e[0] == 0x9F and e[1].decode_u32(6) == pid and e[1].decode_u32(2) in [48, 21, 46])).map(func(e): return [e[0], e[1].decode_u32(2)] if e[0] == 0x9F or e[0] == 0xA2 else e[0])
		ok("milestone: a self-target instant goes in live's order, 0xE4, 0xA2 [62], 0xE5, 0x9F [48], 0x9F [21], 0x42, 0xE3 (%s)" % str(live_order),
			live_order == [0xE4, [0xA2, 62], 0xE5, [0x9F, 48], [0x9F, 21], 0x42, 0xE3])
		var k42 := log.slice(mk).filter(func(e): return e[0] == 0x42 and e[1].decode_u32(2) == pid and e[1].decode_u16(6) == 346)  # milestone: live's 0x42 f4 is the seconds left as a float's bits (13.0 there)
		var kleft: float = k42[0][1].decode_float(16) if not k42.is_empty() else -1.0
		ok("Frenzy's 0x42 carries its real seconds, its 8 s at rank 0, less what has run (%d sent, %.2f s)" % [k42.size(), kleft], k42.size() == 1 and kleft > 7.0 and kleft <= 8.01)
		await t.get_tree().create_timer(8.5).timeout  # milestone: live sends one 0x44 [agent, the 0x42's number] 8 s after the use, with the stance's natural end (logs 1 and 3: 8 of 8)
		var k44 := log.slice(mk).filter(func(e): return e[0] == 0x44 and e[1].decode_u32(2) == pid and not k42.is_empty() and e[1].decode_u32(6) == k42[0][1].decode_u32(12))  # (an older effect of the player's may end in this window: its number is another)
		ok("Frenzy runs out on its own: one 0x44 [agent, the 0x42's number] (%d sent: %s, the 0x42's %s)" % [k44.size(), str(k44.map(func(e): return e[1].decode_u32(6))), str(k42.map(func(e): return e[1].decode_u32(12)))],
			k44.size() == 1 and not k42.is_empty() and k44[0][1].decode_u32(6) == k42[0][1].decode_u32(12))
		var live_e: Array = node.agents.values().filter(func(e): return not e.dead and is_instance_valid(e.actor) and e.actor.alive())
		if not live_e.is_empty():
			p.global_position = live_e[0].actor.global_position + Vector3(1.0, 0.0, 0.0)
		p.energy = p.max_energy
		p.attacking = false
		press.call(346, 0, 20)
		ok("milestone: Frenzy (a self skill, 0x46) pressed with target 0 does not attack", not live_e.is_empty() and not p.attacking)
		press.call(331, 0, 21, 0x27)
		ok("milestone: Hammer Bash (an attack skill, 0x27) pressed with target 0 at a foe in earshot takes it and attacks it (rh3: three strikes in all of it)", p.attacking and p.foe != null and p.foe.hostile)
	node._restart(lk(node), Actor.game_s())
	await t.get_tree().create_timer(2.0).timeout
	var after: Array = log.filter(func(e): return e[0] in [0x57, 0xAE, 0xD9] and not (e[0] == 0xD9 and e[1].decode_u32(2) == int(node.ally.id)) and e[1].decode_u32(2 if e[0] == 0x57 else 6) != int(node.ally.cfg.npc) and e[1].decode_u32(2 if e[0] == 0x57 else 6) != int(node.cfg.trainer.npc)).map(func(e): return [e[0], e[1].decode_u32(2 if e[0] == 0x57 else 6)])
	ok("after the player's restart: no bar and no body sent again (%s)" % str(after), after.is_empty())
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func look_wait(t) -> void:
	## --demotest=lookwait: a press before the bridge is ready (the bar's icons come with the zone load, 5 to 13 s after the 0x90, the bridge's ready 25 s)
	## is closed with 0xE3 alone, with its instance, and the engine casts nothing.
	var node = t.m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	Game.me.look.profession = 1
	node.look.begin(Players.local())
	Players.local().wire_player = 1  # its 0x90 came (OT player 1); the bridge is not ready yet
	node._datagram(tg(press_dg(346, 0, 5)), Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	var pid := int(Players.local().wire_agent)
	var note9 := []  # the relay's 0xE9 note is the entry right before a 0x9C note
	for k in range(log.size() - 1):
		if log[k][0] == 0xE9 and log[k + 1][0] == 0x9C and log[k + 1][1].decode_u32(2) == 0:
			note9.append(log[k])
	log = log.filter(func(e): return not note9.has(e))
	log = log.filter(func(e): return not (e[0] in [0x9F, 0xA2, 0x9C] and e[1].decode_u32(2 if e[0] == 0x9C else 6) == 0) and not e[0] in [0xAE, 0x56, 0x57] and not (e[0] == 0x37 and e[1].decode_u32(2) == 0))  # the relay's notes (agent 0, the body) are not the client's
	ok("before ready: the engine's bar is %s, the press of Frenzy gets 0xE3 [%d, 346, 5] alone (%s)" % [str(Players.local().agent.bar.slice(0, 3)), pid, str(log.map(func(e): return e[0]))],
		Players.local().agent.bar.slice(0, 3) == [346, 1, 331] and not node.is_ready and log.size() == 1 and log[0][0] == 0xE3 and log[0][1].decode_u32(2) == pid and log[0][1].decode_u16(6) == 346 and log[0][1].decode_u32(8) == 5)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func portal_block(t) -> void:
	## author (Grenth's Gauntlet, row portal_block_while_foes): a portal does not zone you while a live foe stands in the zone, and opens when they are all dead.
	var m = t.m
	var p = m._player
	var tree: SceneTree = t.get_tree()  # the zone change frees the test node: quit through the tree
	var node = m.get_node("Bridge")  # milestone: the client's side of the block: the line goes to its chat
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	node.fake_ready()
	while node.ally.stage < 1:
		await tree.create_timer(0.05).timeout
	await tree.create_timer(1.0).timeout
	var portal: Dictionary = m._portals.filter(func(q): return q.to == "map162")[0]
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p and a.alive())
	ok("foes stand in the zone (%d)" % foes.size(), not foes.is_empty())
	var at := Game.to_world(portal.ref_xy[0], portal.ref_xy[1], 0.0)
	at.y = p.global_position.y
	p.global_position = at
	for i in 20:
		await t.get_tree().physics_frame
	ok("in the portal's reach with foes alive: no zone change (zoning %s, notice for %s)" % [m._zoning, m._blocked], not m._zoning and Game.zone == "map146" and m._blocked == "map162")
	await tree.create_timer(0.5).timeout
	var texts: Array = log.filter(func(e): return e[0] == 0x5D).map(func(e): return said_of(e[1]))
	var n5e: int = log.filter(func(e): return e[0] == 0x5E).size()
	ok("the client is told why, in its chat: a 0x5D 'The foes here are still alive' (lines %s, %d 0x5E)" % [str(texts), n5e], texts.count("The foes here are still alive") == 1 and n5e == texts.size())
	for a in foes:
		if is_instance_valid(a) and a.alive():
			a.take_damage(int(a.max_health) * 10, p)
	var cap := 0
	while is_instance_valid(m) and not m._zoning and cap < 120:
		await tree.physics_frame
		cap += 1
	ok("the last foe dead: the portal zones (after %d frames)" % cap, not is_instance_valid(m) or m._zoning)
	tree.quit()


func clear(t, sink := func(_h: int, _b: PackedByteArray) -> void: pass) -> bool:
	## Not a check: a scripted player (auto-attack only, no granted xp) works through the groups nearest first, the boss group last, with
	## deaths and restarts as they fall. Prints whether it cleared, at what level, how long (game s) and how many deaths. --timescale speeds it.
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	Content.overrides["foe_skill_gap"] = 8.0  # B1-5: this bot has auto-attack only and clears for the wire flow, not the balance; the foes keep the old 8 s between skills for it (foe_skill_gap's default is 2)
	node.listen(false)
	node.cfg.death_mode = "restart"  # B1-6: this bot dies and goes on; a run's wipe would leave the stage under it
	_no_res(node)  # and her signet is once per area: with it spent a fall waits for her to fall too (the run's rule), which a bot that goes on cannot wait for
	node.wire.sink = sink  # a caller's recorder, or mute
	node.fake_ready()
	if OS.get_environment("DEMO_PROF") != "":
		Game.me.look.profession = int(OS.get_environment("DEMO_PROF"))  # a class check: the clear run as that class
	await t.get_tree().create_timer(1.0).timeout
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p)
	soften(foes)
	var start := Game.to_ref(p.global_position)
	var groups := []
	for a in foes:
		if a.group.is_empty() or a.group[0] == a:
			groups.append(a.group if a.group else [a])
	groups.sort_custom(func(x, y): return Game.to_ref(x[0].global_position).distance_to(start) < Game.to_ref(y[0].global_position).distance_to(start))
	var boss: Array = []
	for g in groups:
		if g.any(func(a): return a.has_meta("boss")):
			boss = g
	groups.erase(boss)
	groups.append(boss)
	print("opengw demo: (clear) class %d weapon %s" % [Game.profession(), str(load("res://player.gd").weapon().get("id"))])
	var t0 := Actor.game_s()
	var deaths := 0
	var was_dead := false
	var still_at := start
	var still_t := Actor.game_s()
	var cleared := -1.0
	var budget := float(OS.get_environment("DEMO_CLEAR_S") if OS.get_environment("DEMO_CLEAR_S") != "" else "1800")
	var log := []
	while Actor.game_s() - t0 < budget:
		var dead: bool = p._dead or p.health <= 0
		if dead and not was_dead:
			deaths += 1
			log.append("died %.0fs L%d in group %d" % [Actor.game_s() - t0, p.level, groups.find((groups.filter(func(g): return g.any(func(a): return a.alive())) + [[]])[0])])
		was_dead = dead
		if not dead and Game.to_ref(p.global_position).distance_to(still_at) > 600.0:  # CR: 600, not 200: a bot wedged on a wall wiggles by a few hundred units and must still count as stuck
			still_at = Game.to_ref(p.global_position)
			still_t = Actor.game_s()
		elif not dead and Actor.game_s() - still_t > 40.0:  # walled off from its foe (a long walk with no route): a restart from the start, as a death gives
			var wall: Array = groups.filter(func(g): return g.any(func(a): return a.alive()))
			var lead = wall[0].filter(func(a): return a.alive())[0] if not wall.is_empty() else null
			if lead != null and Game.to_ref(lead.global_position).distance_to(start) > 4000.0:  # CR: a walking group can lie beyond a detour the bot's steering wedges on: the bot is set down beside it, as a restart sets it at the start
				p.global_position = p.nearest_walkable(lead.global_position + Vector3(2.0 * Game.SCALE * 300.0, 0, 0))
				p.reset_physics_interpolation()
			else:
				p.global_position = Game.to_world(start.x, start.y, p.global_position.y)
			p.foe = null
			still_at = Game.to_ref(p.global_position)
			still_t = Actor.game_s()
		if dead:
			p.foe = null  # a restart: pick again (at level 1 the boss group can win a round; its foe stayed set and the player stood at the start)
		if int(Actor.game_s() - t0) % 60 == 0 and int(Actor.game_s() - t0) != int(log.size() * 0 - 1):
			print("opengw demo: (clear) t=%.0f L%d hp %d/%d deaths %d groups left %d" % [Actor.game_s() - t0, p.level, p.health, p.max_health, deaths, groups.filter(func(g): return g.any(func(a): return a.alive())).size()])
		var todo: Array = groups.filter(func(g): return g.any(func(a): return a.alive()))
		if todo.is_empty() or (boss and not boss.any(func(a): return a.alive())):
			cleared = Actor.game_s() - t0
			break
		if not dead and (p.foe == null or not p.foe.alive()):
			var live: Array = todo[0].filter(func(a): return a.alive())
			live.sort_custom(func(x, y): return p.dist(x) < p.dist(y))
			p.foe = live[0]
			p.attack()
		await t.get_tree().create_timer(0.5).timeout
	print("opengw demo: (clear) %s after %.0f game s, level %d (xp %d), %d deaths; groups left %d of %d; %s" % ["CLEARED" if cleared >= 0.0 else "NOT CLEARED", Actor.game_s() - t0, p.level, Game.me.xp, deaths, groups.filter(func(g): return g.any(func(a): return a.alive())).size(), groups.size(), str(log)])
	print("opengw demo: (clear) groups %s" % str(groups.map(func(g): return "%dx L%s %s" % [g.size(), g[0].level, "dead" if not g.any(func(a): return a.alive()) else "alive"])))
	return cleared >= 0.0


func _after(log: Array, from: int, h: int, id: int) -> int:  # index of the first message after `from` with this header and this agent (0x9F), -1 none
	for i in range(from + 1, log.size()):
		if log[i][0] == h and log[i][3].decode_u32(6) == id:
			return i
	return -1


func foesync(t) -> void:
	## milestone: a foe that closes to fight her is where the client draws it. Every frame the engine's ref position of the foe against the spot the
	## client has it (the last 0x29 we sent for it, the client holding there); the worst gap while the foe is in melee reach of her, and the longest
	## time the wire went without a move for a foe that moved.
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	var seen := {}  # agent id -> [the last 0x29 spot, game seconds]
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void:
		if h == 0x29 or h == 0x2C:
			seen[bytes.decode_u32(2)] = [Vector2(bytes.decode_float(6), bytes.decode_float(10)), Actor.game_s()]
	node.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p and a.alive() and node._id(a) >= 0)
	ok("foes in the zone (%d)" % foes.size(), foes.size() >= 3)
	foes.sort_custom(func(x, y): return p.dist(x) < p.dist(y))
	var f = foes.filter(func(a): return Game.to_ref(a.global_position).distance_to(Game.to_ref(p.global_position)) > GenFoes.view_first(146) + 1500.0 and float(a.melee) < 400.0)[0]  # B1-3: a melee foe (a bowman or a caster stands off and shoots: there is no closing to measure); milestone: the group within view of the arrival crowds the ally and each other; this case is one foe closing
	var id: int = node._id(f)
	await t.get_tree().create_timer(Content.knob("bridge_move_hold_s") + 1.0).timeout  # the move hold after its spawn is a row of its own
	seen[id] = [node._ref(f), Actor.game_s()]
	p.global_position = p.nearest_walkable(f.global_position + Vector3(0.7 * f.aggro_range() / Game.to_ref(Vector3(1, 0, 0)).length(), 0, 0))  # inside its aggro range, out of reach: it closes
	p.reset_physics_interpolation()
	var worst := 0.0
	var reach_at := -1.0
	var near := 0
	var stale := 0.0
	var tmax := 25.0
	var t0 := Actor.game_s()
	var track := []
	while Actor.game_s() - t0 < tmax and f.alive():
		await t.get_tree().physics_frame
		var eng: Vector2 = node._ref(f)
		var cl: Vector2 = seen[id][0]
		var melee: bool = f.dist(p) <= float(f.melee) * 2.0
		if not melee:
			reach_at = -1.0
		elif reach_at < 0.0:
			reach_at = Actor.game_s()
		if melee:
			near += 1
		if melee and Actor.game_s() - reach_at >= Content.knob("bridge_settle_s") + 1.0:  # it arrived and stood: the client must have caught up (settle + two polls)
			worst = maxf(worst, eng.distance_to(cl))
			stale = maxf(stale, Actor.game_s() - float(seen[id][1]))
		if track.size() < 400 and int(Engine.get_physics_frames()) % 30 == 0:
			track.append("%.1f:%.0f/%.0f" % [Actor.game_s() - t0, f.dist(p), eng.distance_to(cl)])
	print("opengw demo: (test) foesync speeds: engine run_speed %.1f units/s (ref %.1f), melee %.0f, wire 0x20 speed field %s" % [f.run_speed, f.run_speed / Game.SCALE, f.melee, str(node.agents.values().filter(func(e): return e.id == id).map(func(e): return e.get("mult")))])
	print("opengw demo: (test) foesync foe %d: %d frames in melee reach, worst engine-vs-client gap %.0f, longest silence %.1f s; sample (s:dist to her/gap): %s" % [id, near, worst, stale, " ".join(track.slice(0, 40))])
	ok("the foe fought her in melee reach (%d frames)" % near, near > 0)
	ok("milestone: while it is in melee reach the client has it within %d units of the engine (worst %.0f)" % [int(node.cfg.settle_step) * 2, worst], worst <= float(node.cfg.settle_step) * 2.0)
	# milestone: the ally is held to the same bound. She follows the player far off, stops short of the player, and the client's spot is where she stands.
	var al = node.ally
	while al.stage < 3:
		await t.get_tree().physics_frame
	await t.get_tree().create_timer(Content.knob("bridge_move_hold_s") + 1.0).timeout
	var aid: int = al.id
	seen[aid] = [node._ref(al.actor), Actor.game_s()]
	var t1 := Actor.game_s()
	al.actor.global_position += Vector3(0.0, 0, 60.0 * Game.SCALE)  # she steps 60 units and stops (closing on a foe): under move_step, so only the settle sends it
	p.global_position = al.actor.global_position + Vector3(30.0 * Game.SCALE, 0, 0)  # the leader beside her: she has no reason to walk back
	p.reset_physics_interpolation()
	var agap := 0.0
	while Actor.game_s() - t1 < 10.0:
		await t.get_tree().physics_frame
		if Actor.game_s() - t1 > 9.0:
			agap = maxf(agap, node._ref(al.actor).distance_to(seen[aid][0]))
	ok("milestone: the ally stopped 60 units from her last spot and the client has her within %d units (gap %.0f)" % [int(node.cfg.settle_step) * 2, agap], agap <= float(node.cfg.settle_step) * 2.0)
	var g12 := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void:
		if h in [0x9C, 0x2C]:
			g12.append([h, bytes.decode_u32(2), bytes.decode_u32(6)])
		elif h in [0x9F, 0xA0, 0xA2, 0xA3]:
			g12.append([h, bytes.decode_u32(2), bytes.decode_u32(6), bytes.decode_u32(10) if h in [0x9F, 0xA0, 0xA3] else 0, bytes.decode_float(14) if h == 0xA3 else 0.0])
	var f0 = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p and a.alive() and node._id(a) >= 0)[0]
	var fid: int = node._id(f0)
	var pid: int = node._id(p)
	var now12 := Actor.game_s()
	node.cast.started(f0, {"skill_id": 185, "target": p}, now12)
	node.cast.finished(f0, {"skill_id": 185}, now12 + 1.0)
	ok("g12: hostile foe spell cast sends 0xA0[60], 0xA2[61] and 0x9F[58] (%s)" % str(g12),
		g12.any(func(e): return e[0] == 0xA0 and e[1] == 60 and e[2] == fid) and g12.any(func(e): return e[0] == 0xA2 and e[1] == 61 and e[2] == fid) and g12.any(func(e): return e[0] == 0x9F and e[1] == 58 and e[2] == fid))
	p.set_dp(15, "g12")
	node.effects_poll(now12 + 1.5)
	p.set_dp(0, "g12")
	ok("g12: live DP change sends 0x9C [player, 85]", g12.any(func(e): return e[0] == 0x9C and e[1] == pid and e[2] == 85))
	node._tap("hp", f0, {"hp": maxi(1, f0.health - 20), "max": f0.max_health, "delta": -20, "by": p})
	ok("g12: a non-attack hp loss waits for the poll (no 0xA3 [55] at the tap)", not g12.any(func(e): return e[0] == 0xA3 and e[1] == 55))
	node.effects_poll(now12 + 1.6)
	ok("g12: non-attack spell/DoT hp loss sends floating damage 0xA3 [55]", g12.any(func(e): return e[0] == 0xA3 and e[1] == 55 and e[2] == fid and e[3] == pid))
	var n55: int = g12.filter(func(e): return e[0] == 0xA3 and e[1] == 55).size()
	node._tap("hp", f0, {"hp": maxi(1, f0.health - 20), "max": f0.max_health, "delta": -20, "by": p})  # a weapon hit: the engine lowers health, then says attack_hit
	node._tap("attack_hit", p, {"attacker": p, "target": f0, "skill_id": 0, "amount": 20})
	node.effects_poll(now12 + 1.7)
	ok("g12: a weapon hit shows one number, its own 0xA3, no second 0xA3 [55] (%d before, %d after)" % [n55, g12.filter(func(e): return e[0] == 0xA3 and e[1] == 55).size()], g12.filter(func(e): return e[0] == 0xA3 and e[1] == 55).size() == n55)
	var god0: bool = Game.god
	Game.god = true
	var n3: int = g12.size()
	f0._land(p, 2, false)
	node.effects_poll(now12 + 1.8)
	Game.god = god0
	var z3: Array = g12.slice(n3).filter(func(e): return e[0] == 0xA3)
	ok("fx2: a hit god mode swallows sends no 0xA3 damage number (%s)" % str(z3), z3.is_empty())
	n3 = g12.size()
	node._tap("hp", p, {"hp": maxi(1, p.health - 13), "max": p.max_health, "delta": -13, "by": f0})  # an AI's attack skill: the damage, then attack_hit with amount 0
	node._tap("attack_hit", f0, {"attacker": f0, "target": p, "skill_id": 322, "amount": 0})
	node._tap("attack_hit", f0, {"attacker": f0, "target": p, "skill_id": 322, "amount": 0})  # and one that took nothing
	node.effects_poll(now12 + 1.9)
	z3 = g12.slice(n3).filter(func(e): return e[0] == 0xA3)
	ok("fx2: an AI attack skill's hit shows its damage once, never a 0 (%s)" % str(z3), z3.size() == 1 and z3[0][2] == pid and absf(z3[0][4] + 13.0 / float(p.max_health)) < 0.0001)
	n3 = g12.size()
	var inst_id: int = Content._ref("skills").keys().filter(func(k): return int(k) > 0 and int(SkillUser.skill(int(k)).get("target_type", 1)) == 0 and (SkillUser.skill(int(k)).get("activation_time") == null or float(SkillUser.skill(int(k)).activation_time) <= 0.0)).map(func(k): return int(k))[0]
	node.cast.started(f0, {"skill_id": inst_id, "target": f0}, now12 + 2.0)
	var i3: Array = g12.slice(n3).filter(func(e): return e[0] == 0x9F and e[2] == fid).map(func(e): return e[1])
	var fi: Dictionary = node.cfg.foe_instant
	ok("g14: a foe's self-target instant %d sends only visual fx [21] and no stuck cast bar [48] (%s)" % [inst_id, str(i3)], int(fi.get("start_sub", 0)) == 0 and i3 == [21] and node.cast.foe_casting.is_empty())
	var hex_id: int = Content._ref("skills").keys().map(func(k): return int(k)).filter(func(k): return k > 0 and f0.effects.skill_type(k) == 4)[0]
	var Fx := preload("res://fx.gd")
	Fx.timed(al.actor, hex_id, 5.0, al.actor, 0)  # caster-side hook timer (as Empathy's record does)
	Fx.hex(f0, hex_id, 5.0, al.actor, 0)
	ok("g14: a hex's caster is not marked hexed by engine or bridge, its bearer is (skill %d: engine %s / %s, bridge %s / %s)" % [hex_id, str(al.actor.effects.hexed()), str(f0.effects.hexed()), str(node._hexed(al.actor)), str(node._hexed(f0))],
		not al.actor.effects.hexed() and f0.effects.hexed() and not node._hexed(al.actor) and node._hexed(f0) and al.actor.effects.lose("hex", 1) == 0)
	al.actor.effects.end_skill(hex_id)
	f0.effects.end_skill(hex_id)
	var bare_actor := Actor.new()  # g14 item 5: a bare actor (pet) has no Skills child -> Fx.revive sets no energy_cap error
	bare_actor.max_health = 80
	bare_actor.health = 0
	t.m.add_child(bare_actor)
	Fx.revive(bare_actor, 100.0, 50.0)
	ok("g14: bare actor revive succeeds without energy_cap error (hp=%d)" % bare_actor.health, bare_actor.alive() and bare_actor.health == 80)
	bare_actor.queue_free()
	var lk0 = lk(node)  # g14 item 3: load-screen tp before any post-ready client frame replays 0x2C on first stale spawn report
	var old_pos: Vector3 = p.global_position
	var tp_pos: Vector3 = p.nearest_walkable(old_pos + Vector3(30.0, 0.0, 0.0))
	lk0.in_map = false
	p.global_position = tp_pos
	p.set_meta("placed", true)
	node._poll(now12 + 2.05)
	var stale_ref: Vector2 = Game.to_ref(old_pos)
	var p3d := PackedByteArray(); p3d.resize(26); p3d.encode_u16(0, 0x3D); p3d.encode_float(2, stale_ref.x); p3d.encode_float(6, stale_ref.y); p3d.encode_float(14, 1.0); p3d.encode_float(18, 0.0)
	var n_tp := g12.size()
	node._message(lk0, 0x3D, p3d, int(lk0.e.wire_player), now12 + 2.08)
	ok("g14: a stale 0x3D after a load-screen tp replays 0x2C to the tp spot instead of snapping back (%s, dist %.0f)" % [str(g12.slice(n_tp).filter(func(e): return e[0] == 0x2C)), p.global_position.distance_to(tp_pos)],
		lk0.in_map and p.global_position.distance_to(tp_pos) < 1.0 and g12.slice(n_tp).any(func(e): return e[0] == 0x2C and e[1] == pid))
	p.global_position = old_pos
	ok("g12: mid-run outposts map164 and map165 use act2's party size (2: cs/alone, author 11-30)", PartyAI.party_size({"id": "map164"}) == 2 and PartyAI.party_size({"id": "map165"}) == 2)
	ok("g12: 0 wire drops (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())
	var lv3: Array = Content.data("progression").levels
	Heroes.set_hero_level(al.actor, 3, int(lv3[3].total_xp) + 7, lk(node).e.state.party)
	var body0 = al.actor
	body0.remove_from_group("party")
	al.start(lk(node), now12 + 2.1, true)  # after the drops row (this re-start of a live agent is the test's own): an Onward into an outpost: no body came through, she is made again from her record
	ok("fx2: an Onward with no carried body keeps her level and xp (level %d, xp %d; a new body %s)" % [int(al.actor.level), int(al.actor.get_meta("xp", 0)), str(al.actor != body0)], al.actor != body0 and int(al.actor.level) == 3 and int(al.actor.get_meta("xp", 0)) == int(lv3[3].total_xp) + 7)
	body0.queue_free()


func foehold(t) -> void:
	## milestone: a foe that charges inside bridge_move_hold_s has its move on the wire within 2.5 s of its start; on old it stayed drawn at its
	## spawn until the hold ran out. F-1 (the "foes teleporting"): that move is a 0x29 walk, never a 0x2C snap (each 0x2C was a jump of
	## move_step on the client, logger b13t2: 52 foe jumps, all inside the hold); a walk the client lost so soon after the 0x20 goes again after it.
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	var seen := {}  # agent id -> [header, spot, game seconds] of its latest move
	var seen29 := {}  # agent id -> the spot of its latest 0x29 alone
	var n29 := {}  # agent id -> how many 0x29 it got
	var snaps := []  # the agent of each 0x2C to a foe (an agent id from first_agent up): each is a jump on the client
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void:
		if h == 0x29:
			seen29[bytes.decode_u32(2)] = Vector2(bytes.decode_float(6), bytes.decode_float(10))
			n29[bytes.decode_u32(2)] = int(n29.get(bytes.decode_u32(2), 0)) + 1
		if h == 0x29 or h == 0x2C:
			seen[bytes.decode_u32(2)] = [h, Vector2(bytes.decode_float(6), bytes.decode_float(10)), Actor.game_s()]
		if h == 0x2C and bytes.decode_u32(2) >= int(node.cfg.first_agent):
			snaps.append(bytes.decode_u32(2))
	node.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p and a.alive() and node._id(a) >= 0)
	foes.sort_custom(func(x, y): return p.dist(x) < p.dist(y))
	var f = foes[0]
	var id: int = node._id(f)
	var home: Vector2 = node._ref(f)
	var t0 := Actor.game_s()
	p.global_position = p.nearest_walkable(f.global_position + Vector3(0.7 * f.aggro_range() / Game.to_ref(Vector3(1, 0, 0)).length(), 0, 0))
	p.reset_physics_interpolation()
	await t.get_tree().create_timer(2.5).timeout
	var mv = seen.get(id, null)
	var gap: float = node._ref(f).distance_to(mv[1]) if mv != null else 99999.0
	ok("milestone/BI: a foe that charges %.1f s after its spawn is told to the client inside 2.5 s of the start, within %d u of the engine, as a 0x29 walk (moved %.0f, gap %.0f, header %s)" % [Actor.game_s() - t0, int(node.cfg.settle_step) * 2, node._ref(f).distance_to(home), gap, "none" if mv == null else "0x%X" % mv[0]], mv != null and mv[0] == 0x29 and mv[2] - t0 < 2.5 and node._ref(f).distance_to(home) > float(node.cfg.move_step) and gap <= float(node.cfg.move_step))
	ok("and the wire dropped none (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())
	# the client may lose a walk this soon after the 0x20 (F11, the load window): the foe stands still before the hold ends (its settle walk goes
	# inside it), and a 0x29 must still come at the first poll after the hold (rev's m1, no resend, is red here)
	var late: Array = node.agents.values().filter(func(e): return e.id == id)
	f.set_physics_process(false)  # it stands where it is
	await t.get_tree().create_timer(Content.knob("bridge_settle_s") + 0.5).timeout
	var still_at: float = Actor.game_s() - float(late[0].born)
	var before: int = int(n29.get(id, 0))
	await t.get_tree().create_timer(maxf(0.0, float(late[0].born) + Content.knob("bridge_move_hold_s") + 1.0 - Actor.game_s())).timeout
	ok("F-1 review: a foe that walked inside the hold and stood still from %.1f s (the hold %.1f s) gets a 0x29 after it (%d before, %d after)" % [still_at, Content.knob("bridge_move_hold_s"), before, int(n29.get(id, 0))],
		before > 0 and still_at < Content.knob("bridge_move_hold_s") - 0.5 and int(n29.get(id, 0)) > before)
	var at29 = seen29.get(id, null)
	ok("milestone review: with the early walk lost, a 0x29 at the engine's spot follows the hold (gap %s)" % ("none" if at29 == null else "%.0f" % node._ref(f).distance_to(at29)), at29 != null and node._ref(f).distance_to(at29) <= float(node.cfg.settle_step))
	ok("F-1: no foe got a 0x2C, through the hold and after it (%d: %s)" % [snaps.size(), str(snaps.slice(0, 8))], snaps.is_empty())


func stairedge(t) -> void:
	## F-2 round 3 item 2 (the start stairs): a client report just off a slanted side of the pathing lands on the nearest point of it, not
	## a ring step away. nearest_walkable tried rings of 50 u (+x first, then -x), so a report 0-2 u off trapezoid 5659's slanted right side
	## ((7687, 3047) to (7747, 3058), map 146's stair head) moved 50 u: rev out-fs3, /drive takes' 0x2C 7743 -> 7693 and 7734 -> 7684.
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	node.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var p = m._player
	# (7734, 3132): t5660's corner, exactly on the pathing by the mesh but just off it by walkable's floats: rev out-f2sw-a1, his release
	# 0x47 there put his body at 7684 and the take placed him 50 u off.
	for r in [Vector2(7743.0, 3056.5), Vector2(7734.0, 3055.0), Vector2(7746.5, 3057.5), Vector2(7734.0, 3132.0)]:
		var w = p.nearest_walkable(Game.to_world(r.x, r.y, 0.0) + Vector3(0, p.global_position.y, 0))
		var got := Game.to_ref(w)
		ok("a report on or 0-2 u off the stair head's sides (%.1f, %.1f) lands on it: %.1f u (was 50)" % [r.x, r.y, got.distance_to(r)], got.distance_to(r) < 3.0 and p.walkable(w))
	var far := Vector2(7800.0, 3062.0)  # in the gap past the stair head: the rings still find ground
	var fw = p.nearest_walkable(Game.to_world(far.x, far.y, 0.0) + Vector3(0, p.global_position.y, 0))
	ok("a report in the gap still lands on the pathing (%.1f u)" % Game.to_ref(fw).distance_to(far), p.walkable(fw) and Game.to_ref(fw).distance_to(far) < 120.0)
	var k := Vector2(7743.0, 3056.5)
	node._datagram(tg(dg(0x3D, [["f", k.x], ["f", k.y], ["u", 24], ["f", 766.8], ["f", 0.0], ["u", 1]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("his 0x3D there puts his body there: %.1f u" % Game.to_ref(p.global_position).distance_to(k), Game.to_ref(p.global_position).distance_to(k) < 3.0)
	var v := Vector2(7734.0, 3132.0)
	node._datagram(tg(dg(0x3D, [["f", v.x], ["f", v.y], ["u", 24], ["f", 513.0], ["f", 569.8], ["u", 1]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("his 0x3D on t5660's corner puts his body there: %.1f u" % Game.to_ref(p.global_position).distance_to(v), Game.to_ref(p.global_position).distance_to(v) < 3.0)


func steerstale(t) -> void:
	## F-6 (gwca's client read 11-13 12:27Z): every 0x2B sets the client's layer-0 STALE flag (005fbb60 -> 00600b20) and only a 0x29 clears it (00600bd0); a walk's
	## arrival with it set asserts "!(m_flags & INTERNAL_FLAG_MOVEMENT_STALE)" (agent state, 005fe2d0). _steer sent a foe's slow 0x2B after its 0x29 in _poll,
	## or alone with no walk due. So: a foe crippled mid-walk and cured, and a standing one crippled and cured; each 0x2B's next message for its agent is a 0x29.
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	node.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p and a.alive() and node._id(a) >= 0)
	foes.sort_custom(func(x, y): return p.dist(x) < p.dist(y))
	var f = foes[0]
	var still = foes[foes.size() - 1]  # the farthest: it stands
	still.set_physics_process(false)
	await t.get_tree().create_timer(Content.knob("bridge_move_hold_s") + 0.5).timeout  # past both spawns' hold
	p.global_position = p.nearest_walkable(f.global_position + Vector3(0.7 * f.aggro_range() / Game.to_ref(Vector3(1, 0, 0)).length(), 0, 0))
	p.reset_physics_interpolation()
	await t.get_tree().create_timer(0.6).timeout  # it charges
	var at0: Vector2 = node._ref(f)
	f.effects.add_condition("crippled", 30.0)
	still.effects.add_condition("crippled", 30.0)
	await t.get_tree().create_timer(0.6).timeout
	f.effects.remove_condition("crippled")
	still.effects.remove_condition("crippled")
	await t.get_tree().create_timer(0.6).timeout
	var ids := [node._id(f), node._id(still)]
	var own := [0x1E, 0x21, 0x25, 0x27, 0x28, 0x29, 0x2A, 0x2B, 0x2C, 0x2D, 0x2E, 0x35]  # messages whose first field is the agent
	var lone := []  # [agent, the header after its 0x2B or -1 for none]
	var n2b := {}
	for i in log.size():
		if log[i][0] != 0x2B:
			continue
		var id: int = log[i][1].decode_u32(2)
		n2b[id] = int(n2b.get(id, 0)) + 1
		var nx := -1
		for j in range(i + 1, log.size()):
			if log[j][0] in own and log[j][1].decode_u32(2) == id:
				nx = log[j][0]
				break
		if nx != 0x29:
			lone.append([id, "none" if nx < 0 else "0x%X" % nx])
	ok("F-6: a foe crippled %.0f u into its charge and cured, a standing one crippled and cured: each 0x2B (%s) is followed by its agent's 0x29 (not: %s)" % [node._ref(f).distance_to(at0), str(ids.map(func(i): return n2b.get(i, 0))), str(lone)],
		ids.all(func(i): return int(n2b.get(i, 0)) >= 2) and lone.is_empty())


func boostborn(t) -> void:
	## fix/cata: a foe that holds a speed boost when the client first gets it (stage 3's warriors run their patrols under one) went out with 1.25 in its 0x20's
	## f9, and the client asserted at the load (moveSpeed <= AGENT_MAX_MOVE_SPEED, agent state; 10 of 10 loads). So: no 0x20 carries f9 above 1, and the
	## no 0x2B either (the same assert, take fx1a), and the boost goes as the agent's 0x27 base speed with its 0x29 (F-6).
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p and a.alive())
	for f in foes:
		if not f.effects.boosts.has("speed"):
			f.effects.boosts["speed"] = {}
		f.effects.boosts["speed"][0] = [0.25, 60.0]  # 25% faster for a minute, under no skill
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_foes_after_s") + 1.5).timeout
	var ids: Array = foes.filter(func(f): return is_instance_valid(f)).map(func(f): return node._id(f))
	var born := log.filter(func(e): return e[0] == 0x20 and e[1].decode_u32(2) in ids)
	var over := born.filter(func(e): return e[1].decode_float(35) > 1.0)
	var sped := {}
	for i in log.size():
		if log[i][0] == 0x27 and is_equal_approx(log[i][1].decode_float(6), 360.0):
			var id: int = log[i][1].decode_u32(2)
			for j in range(i + 1, log.size()):
				if log[j][0] in [0x29, 0x2B, 0x27, 0x25, 0x2C] and log[j][1].decode_u32(2) == id:
					sped[id] = log[j][0] == 0x29
					break
	var hot := log.filter(func(e): return e[0] == 0x2B and e[1].decode_float(6) > 1.0)
	ok("fix/cata: %d foes boosted before the client is in: %d 0x20s, none with f9 above 1 (over: %d), f8 288 on all; no 0x2B above 1 (%d)" % [foes.size(), born.size(), over.size(), hot.size()],
		foes.size() > 0 and born.size() > 0 and over.is_empty() and hot.is_empty() and born.all(func(e): return is_equal_approx(e[1].decode_float(31), 288.0)))
	ok("fix/cata: the boost follows as a 0x27 of 360 (288 x 1.25) then its 0x29 for each of them (%d of %d)" % [sped.values().count(true), born.size()],
		born.size() > 0 and sped.size() == born.size() and sped.values().all(func(v): return v))
	var one = foes.filter(func(f): return is_instance_valid(f) and node._id(f) in sped.keys())[0]
	var n0 := log.size()
	one.effects.boosts["speed"].erase(0)
	await t.get_tree().create_timer(0.5).timeout
	var back := log.slice(n0).filter(func(e): return e[0] == 0x27 and e[1].decode_u32(2) == node._id(one))
	ok("fix/cata: the boost's end sends its 0x27 of 288 again (%d)" % back.size(), back.size() == 1 and is_equal_approx(back[0][1].decode_float(6), 288.0))

func stalefloor(t) -> void:
	## F-5 (the stale floor): a key walk moves his body by the client's 0x3D/0x47 (bridge_node _message), and his plane goes with it. Only spawn,
	## respawn and his own route step wrote it, so after a key walk from the stair head (plane 24) onto plane 0 the take's 0x2C (_unpredict) still
	## said 24 while OT had 0 (rev out-f2sw-c1 86.375, out-g2sw 88.024: then a 168-196 u jump). The same for the driven hero and the hand-back's 0x2C of hers.
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	node.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var p = m._player
	var head := Vector2(7743.0, 3056.5)  # map 146's stair head (stairedge): plane 24
	var low := Vector2.ZERO  # the first spot west of it on plane 0
	for i in range(1, 80):
		var c := head + Vector2(-10.0 * i, 0.0)
		var cw := Game.to_world(c.x, c.y, 0.0) + Vector3(0, p.global_position.y, 0)
		if p.walkable(cw) and Game.nav.plane_at(cw) == 0:
			low = c
			break
	var at_head: int = Game.nav.plane_at(p.nearest_walkable(Game.to_world(head.x, head.y, 0.0) + Vector3(0, p.global_position.y, 0)))  # the head itself reads just off the trapezoid (stairedge)
	ok("the stair head is plane 24 (%d) and a spot west of it is plane 0 (%s)" % [at_head, str(low)], at_head == 24 and low != Vector2.ZERO)
	var l = lk(node)
	var own := int(l.e.wire_agent)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	p.global_position = p.nearest_walkable(Game.to_world(head.x, head.y, 0.0) + Vector3(0, p.global_position.y, 0))
	p.plane = Game.nav.plane_at(p.global_position)  # his own route step put him there
	var d := (low - head).normalized() * 767.0
	node._datagram(tg(dg(0x3D, [["f", head.x], ["f", head.y], ["u", 24], ["f", d.x], ["f", d.y], ["u", 1]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	node._datagram(tg(dg(0x47, [["f", low.x], ["f", low.y], ["u", 0]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	var hero = node.ally.actor
	var her := int(node.ally.id)
	var n0 := log.size()
	node._command(l, 2, String(hero.display_name).to_lower(), Actor.game_s())
	var his: Array = log.slice(n0).filter(func(e): return e[0] == 0x2C and e[1].decode_u32(2) == own)
	ok("F-5: a key walk from the stair head (plane 24) to %s (plane 0), then a take: his 0x2C carries plane 0 (%s; his plane %d)" % [str(low), str(his.map(func(e): return e[1].decode_u32(14))), p.plane],
		his.size() == 1 and his[0][1].decode_u32(14) == 0 and p.plane == 0)
	await t.get_tree().create_timer(1.0).timeout
	hero.global_position = p.nearest_walkable(Game.to_world(head.x, head.y, 0.0) + Vector3(0, hero.global_position.y, 0))
	hero.plane = Game.nav.plane_at(hero.global_position)
	node._datagram(tg(dg(0x3D, [["f", head.x], ["f", head.y], ["u", 24], ["f", d.x], ["f", d.y], ["u", 1]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	node._datagram(tg(dg(0x47, [["f", low.x], ["f", low.y], ["u", 0]])), Actor.game_s())
	var hp: int = hero.plane  # read before her AI's next route step can mend it
	var n1 := log.size()
	node._command(l, 2, "", Actor.game_s())
	var hers: Array = log.slice(n1).filter(func(e): return e[0] == 0x2C and e[1].decode_u32(2) == her)
	ok("F-5: the driven hero the same: her key walk to plane 0, then the hand-back: her plane %d at once, her 0x2C carries plane 0 (%s)" % [hp, str(hers.map(func(e): return e[1].decode_u32(14)))],
		hp == 0 and hers.size() == 1 and hers[0][1].decode_u32(14) == 0)


func idleturn(t) -> void:
	## F-3 (feel, idle spinning): with no input and no target, an agent sends no turns. Live sends a 0x25 to an agent idle 5 s or more about
	## 0.003 times a minute (10 protocol notes, ~1491 idle agent-minutes: 5); bubble b13t2's logger saw agents beside him turn 2.4-10 times a minute.
	## 60 game seconds with no input: an agent with no target that sent no move (0x29, 0x2A, 0x2C) counts, however far its engine body
	## drifted (notes 11-13: bodies that shove 5-20 u a poll stay under move_step, so the client sees only the turns). A foe walking
	## a patrol leg turns with its moves and does not count (first take of this row: two patrols, 108 turns with 103 moves).
	roomy()
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	var turns := {}  # agent id -> 0x25 count inside the window
	var moves := {}  # agent id -> 0x29/0x2A/0x2C count inside the window
	var on := [false]
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void:
		if not on[0]:
			return
		var id := bytes.decode_u32(2)
		if h == 0x25:
			turns[id] = int(turns.get(id, 0)) + 1
		elif h == 0x29 or h == 0x2A or h == 0x2C:
			moves[id] = int(moves.get(id, 0)) + 1
	node.fake_ready()
	await t.get_tree().create_timer(5.0).timeout
	var at := {}
	for e in node.agents.values():
		at[e.id] = node._ref(e.actor)
	on[0] = true
	await t.get_tree().create_timer(60.0).timeout
	on[0] = false
	var idle := 0
	var n := 0
	var rows := ""
	for e in node.agents.values():
		if not at.has(e.id) or e.actor.get("target") != null or moves.has(e.id):
			continue
		idle += 1
		var c := int(turns.get(e.id, 0))
		n += c
		if c > 0:
			rows += " %s:%d turns, %.0f u" % [e.actor.get("display_name"), c, node._ref(e.actor).distance_to(at[e.id])]
	ok("F-3: %d agents with no input, no target and no move sent for 60 s sent %d turns (0x25) between them (live ~0.003 an agent-minute);%s" % [idle, n, rows], idle > 0 and n == 0)
	# F-4 (notes, hero swap teleports): the same with /drive her and no input for 8 s. On 0dc227e7 her AI walked her to her follow slot by him
	# while he followed her (actor.gd _home; bridge_node _follow): both bodies circled 5-20 u a poll, his follow 0x29 never settled (walk_due), and the
	# hand-back's 0x2C snapped him by the gap (rev out-fs0b: 392 u; out-yf1b: 57 u), her first 0x29 after it too (367 u).
	var l = lk(node)
	var hero = node.ally.actor
	var own := int(l.e.wire_agent)
	var her := int(node.ally.id)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	var him0: Vector2 = node._ref(m._player)
	node._command(l, 2, String(hero.display_name).to_lower(), Actor.game_s())
	await t.get_tree().create_timer(3.0).timeout  # he walks to her side if he stood farther than lead.follow; then both stand
	var she: Vector2 = node._ref(hero)
	var him: Vector2 = node._ref(m._player)
	await t.get_tree().create_timer(5.0).timeout
	var her_drift: float = node._ref(hero).distance_to(she)
	var his_drift: float = node._ref(m._player).distance_to(him)
	hero.set_meta("walked_back", true)  # coordinator's review of 8534e8e4: a town edge's walk-back mid-drive cleared her flag, and the drive went on
	await t.get_tree().create_timer(0.5).timeout
	var back: Vector2 = node._ref(hero)
	await t.get_tree().create_timer(5.0).timeout
	var back_drift: float = node._ref(hero).distance_to(back)
	var told: Vector2 = l.dat  # the client's last word on his body: his follow 0x29
	var n0 := log.size()
	node._command(l, 2, "", Actor.game_s())
	var snap: Array = log.slice(n0).filter(func(e): return e[0] == 0x2C and e[1].decode_u32(2) == own).map(func(e): return Vector2(e[1].decode_float(6), e[1].decode_float(10)))
	var spins := log.filter(func(e): return e[0] == 0x25 and (e[1].decode_u32(2) == own or e[1].decode_u32(2) == her)).size()
	ok("F-4: a /drive with no input holds both bodies (her %.1f u, his %.1f u over 5 s, her %.1f u for 5 s after a walk-back; want < %d), his follow 0x29 told the client his spot (%s vs his %s), the hand-back's 0x2C moves him %s u from it (want < %d), no turns for him or her (%d)" % [
			her_drift, his_drift, back_drift, int(node.cfg.settle_step), str(told), str(node._ref(m._player)), str(snap.map(func(s): return snappedf(s.distance_to(told), 0.1))), int(node.cfg.settle_step), spins],
		her_drift < float(node.cfg.settle_step) and back_drift < float(node.cfg.settle_step) and his_drift < float(node.cfg.settle_step) and snap.size() == 1 and snap[0].distance_to(told) < float(node.cfg.settle_step) and spins == 0)
	# F-4 round 2 (A', gwca's client read 11-13 08:15Z): the client keeps the agent it controlled as predicted after a 0x22 moves control away (00604150), so
	# later 0x29s for it land on its server layer only and it stands, then jumps; a 0x2C clears that (005fbbe0 -> 00604100). So: right after the 0x22 [her, 1]
	# one 0x2C of his agent at his spot, then only walks (0x29) for him while she is driven; right after the hand-back's 0x22 [own, 1] one 0x2C of hers at her spot.
	var at22 := func(id: int, from: int, to: int) -> int:
		for i in range(from, to):
			if log[i][0] == 0x22 and log[i][1].decode_u32(2) == id:
				return i
		return -1
	var pos := func(e) -> Vector2: return Vector2(e[1].decode_float(6), e[1].decode_float(10))
	var i_take: int = at22.call(her, 0, n0)
	var his: Array = range(n0).filter(func(i): return log[i][0] == 0x2C and log[i][1].decode_u32(2) == own)
	var walks := log.slice(0, n0).filter(func(e): return e[0] == 0x29 and e[1].decode_u32(2) == own).size()
	var i_back: int = at22.call(own, n0, log.size())
	var hers: Array = range(n0, log.size()).filter(func(i): return log[i][0] == 0x2C and log[i][1].decode_u32(2) == her)
	ok("F-4 A': the take's 0x22 [her] (at %d) then one 0x2C of his at his spot (%s, %s u from it; want 1 right after, < 1 u) and %d walks (0x29) of his in the drive; the hand-back's 0x22 [own] (at %d) then one 0x2C of hers (%s, %s u from her; want 1 right after, < %d)" % [
			i_take, str(his), str(his.map(func(i): return snappedf(pos.call(log[i]).distance_to(him0), 0.1))), walks, i_back, str(hers), str(hers.map(func(i): return snappedf(pos.call(log[i]).distance_to(node._ref(hero)), 0.1))), int(node.cfg.settle_step)],
		i_take >= 0 and his.size() == 1 and his[0] == i_take + 1 and pos.call(log[his[0]]).distance_to(him0) < 1.0 \
			and i_back >= 0 and hers.size() == 1 and hers[0] > i_back and hers[0] <= i_back + 2 and pos.call(log[hers[0]]).distance_to(node._ref(hero)) < float(node.cfg.settle_step))
	# rev's review of 6090313a (ask 1): /drive her, then /drive a henchman: the 0x22 [his, 1] moves control away from HER, so one 0x2C of hers at her spot right after it.
	l.e.state.gold = 200
	var hired: String = node.hire(l, 1, Actor.game_s())
	await t.get_tree().create_timer(2.5).timeout  # his 0x20 and party row (stage 3)
	var hen = node.party[1] if node.party.size() > 1 else null
	node._command(l, 2, String(hero.display_name).to_lower(), Actor.game_s())
	await t.get_tree().create_timer(1.0).timeout
	var n1 := log.size()
	if hen != null:
		node._command(l, 2, String(hen.actor.display_name).to_lower(), Actor.game_s())
	var i_hen: int = at22.call(int(hen.id) if hen != null else -1, n1, log.size())
	var left: Array = range(n1, log.size()).filter(func(i): return log[i][0] == 0x2C and log[i][1].decode_u32(2) == her)
	ok("F-4 A' (rev ask 1): a henchman hired ('%s'), /drive her then /drive him: his 0x22 (at %d) then one 0x2C of hers (%s, %s u from her; want 1 right after, < 1 u), the drive his" % [
			hired, i_hen, str(left), str(left.map(func(i): return snappedf(pos.call(log[i]).distance_to(node._ref(hero)), 0.1)))],
		hen != null and hen.stage == 3 and i_hen >= 0 and left.size() == 1 and left[0] == i_hen + 1 and pos.call(log[left[0]]).distance_to(node._ref(hero)) < 1.0 and l.drive == hen)
	node._command(l, 2, "", Actor.game_s())


func ranged(t) -> void:
	## The ranged verb (wave/ranged) over the fake wire: a drawn shot sends 0xA0 [4] then 0xA4 at swing start and 0xA3 then 0x9F one release
	## and one flight later (the engine's own timing); a foe's shot goes the same way; a refused or dead shooter sends no 0xA4; 0 dropped.
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []  # [header, first field, game seconds]
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes.decode_u32(2), Actor.game_s(), bytes])
	node.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var rows: Dictionary = node.cfg.shot_rows
	var primers := log.filter(func(e): return e[0] == 0xA4)
	ok("one silent primer per row at the first spawn, none twice (%d for %d rows)" % [primers.size(), rows.size()], primers.size() == rows.size() and node.primed.size() == rows.size())
	var keys := {}
	var good := true
	for e in primers:
		var b: PackedByteArray = e[3]
		var sp: Array = node.agents.values().filter(func(x): return x.id == e[1])
		good = good and sp.size() == 1 and node._ref(sp[0].actor).distance_to(Vector2(b.decode_float(6), b.decode_float(10))) < 5.0 + sp[0].actor.run_speed / Game.SCALE * (Actor.game_s() - float(e[2])) and b.decode_u16(14) == 0 \
			and absf(b.decode_float(16) - Content.knob("bridge_prime_flight_s")) < 0.001 and rows.values().any(func(r): return int(r) == b.decode_u32(20)) and not keys.has(b.decode_u32(24)) and b.decode_u8(28) == 1
		keys[b.decode_u32(24)] = true
	ok("each primer is from a spawned foe at its own point (5 units, plus the walk it has made since: groups patrol, CR), plane 0, flight %s, a shot row, a unique key, is_attack 1" % str(Content.knob("bridge_prime_flight_s")), good)
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p and node._id(a) >= 0)
	ok("foes in the zone to shoot at (%d)" % foes.size(), foes.size() >= 3)
	var f: Actor = foes[0]
	Game.me.equipped["weapon"] = "starter_bow"
	p.global_position = f.global_position + Vector3(250.0 * Game.SCALE, 0, 0)
	p.reset_physics_interpolation()
	p.foe = f
	var n_swing := log.size()  # the primers went out before this
	p.attack()
	await t.get_tree().create_timer(3.0).timeout
	var at := func(h: int) -> int:  # index of the first message of the player's with this header after the primers, -1 none (a foe's hits are in the log too)
		for i in range(n_swing, log.size()):
			if log[i][0] == h and log[i][3].decode_u32({0xA4: 2, 0xA3: 10}[h]) == 1:
				return i
		return -1
	var i0: int = at.call(0xA4)
	ok("the player's bow sent 0xA0 [4] then 0xA4 together at swing start", i0 > 0 and log[i0 - 1][0] == 0xA0 and log[i0][1] == 1 and absf(log[i0][2] - log[i0 - 1][2]) < 0.01)
	var i3: int = at.call(0xA3)
	var want: float = p.weapon().attack_interval_s * p.effects.attack_interval_mult() * float(Content.knob("proj_launch_fraction")) + float(p.weapon().arrow_flight_time_s)
	ok("0xA3 then 0x9F one release and one flight after the batch (%.2f s, want %.2f)" % [log[i3][2] - log[i0][2], want] if i3 > 0 and i0 > 0 else "no 0xA3 followed the 0xA4",
		i3 > i0 and i0 > 0 and absf(log[i3][2] - log[i0][2] - want) < 0.2 and _after(log, i0, 0x9F, 1) == i3 + 1)
	var n4 := log.filter(func(e): return e[0] == 0xA4).size()
	node._tap("swing_start", p, {attacker = p, target = p, wt = "bow", fly = 0.4})  # a shot at one's own point: under 12 units, never sent
	node._tap("swing_start", p, {attacker = p, target = f, wt = "spear", fly = 0.5})  # a weapon type with no row (Paragon): never sent
	ok("a refused shot sends no 0xA4 (too near, no row)", log.filter(func(e): return e[0] == 0xA4).size() == n4)
	var g: Actor = foes[1]
	g.weapon_type = "bow"
	g.melee = Actor.melee_max() + 500.0
	g.target = p
	p.global_position = g.global_position + Vector3(200.0 * Game.SCALE, 0, 0)
	p.reset_physics_interpolation()
	var gid: int = node._id(g)
	var n_foe := log.size()
	g._strike()
	await t.get_tree().create_timer(2.0).timeout
	ok("a foe's bow sent its own 0xA4 on row %d" % rows.bow, log.slice(n_foe).any(func(e): return e[0] == 0xA4 and e[1] == gid))
	var sl := log.slice(n_foe)
	var ia := -1
	for i in sl.size():
		if sl[i][0] == 0xA4 and sl[i][1] == gid:
			ia = i
			break
	var ih := -1
	for i in range(maxi(ia, 0), sl.size()):
		if sl[i][0] == 0xA3 and sl[i][3].decode_u32(10) == gid:
			ih = i
			break
	var f_want: float = g._cooldown * 0.5 + float(g.shot_kit()[1])
	ok("a foe's drawn landing: 0xA3 then 0x9F one release and one flight after its 0xA4, no second 0xA0 (%s, want %.2f)" % [str(sl[ih][2] - sl[ia][2]) if ia >= 0 and ih >= 0 else "none", f_want],
		ia >= 0 and ih > ia and absf(sl[ih][2] - sl[ia][2] - f_want) < 0.2 and sl.slice(ia, ih).all(func(e): return not (e[0] == 0xA0 and e[3].decode_u32(6) == gid)) \
		and sl.size() > ih + 1 and sl[ih + 1][0] == 0x9F and sl[ih + 1][3].decode_u32(6) == gid)
	p.foe = null  # the landings below are told apart by the clock: the player's own swings stop first
	await t.get_tree().create_timer(1.5).timeout
	var hit := func() -> Array:  # the headers one landing of the player's hit on g sends
		var n0 := log.size()
		node._tap("attack_hit", p, {attacker = p, target = g, skill_id = 0, amount = 5})
		return log.slice(n0).map(func(e): return e[0])
	var swing := func(to, hit_in: float) -> void: node._tap("swing_start", p, {attacker = p, target = to, wt = "bow", fly = 0.4, hit_in = hit_in})
	var plain := [0xA0, 0x9F, 0xA3]
	var drawn := [0xA3, 0x9F]
	swing.call(g, 0.3)  # a shot that never lands (killing blow, dodge, interrupt, restart): its landing time passes
	await t.get_tree().create_timer(0.7).timeout
	swing.call(p, 0.3)  # then a refused swing (too near) draws nothing
	await t.get_tree().create_timer(0.3).timeout
	var refused: Array = hit.call()
	ok("a refused swing's landing sends its own 0xA0 first %s" % str(refused), refused == plain)
	swing.call(g, 0.3)
	await t.get_tree().create_timer(0.7).timeout
	var late: Array = hit.call()
	ok("a shot that never landed leaves the next landing on the plain path %s" % str(late), late == plain)
	swing.call(g, 0.6)
	await t.get_tree().create_timer(0.3).timeout
	swing.call(g, 0.6)
	await t.get_tree().create_timer(0.3).timeout
	var one: Array = hit.call()
	await t.get_tree().create_timer(0.3).timeout
	var two: Array = hit.call()
	ok("two overlapping shots each land drawn, a third landing is plain (%s %s)" % [str(one), str(two)], one == drawn and two == drawn and hit.call() == plain)
	node._tap("swing_start", g, {attacker = g, target = p, wt = "bow", fly = 0.4, hit_in = 1.0})  # a shot in flight, then g is re-sent under a new id (B1-6: no restart does it; _poll sends an unknown foe again)
	node.agents.erase(g.get_instance_id())
	await t.get_tree().create_timer(1.0).timeout
	var n_re := log.size()
	node._tap("attack_hit", g, {attacker = g, target = p, skill_id = 0, amount = 5})
	var re_path: Array = log.slice(n_re).map(func(e): return e[0])
	ok("a foe respawned under a new id owes no landing from the old one %s" % str(re_path), node._id(g) != gid and re_path == plain)
	var h: Actor = foes[2]
	node.agents[h.get_instance_id()].dead = true  # a dead shooter
	n4 = log.filter(func(e): return e[0] == 0xA4).size()
	node._tap("swing_start", h, {attacker = h, target = p, wt = "bow", fly = 0.4})
	ok("a dead shooter sends no 0xA4", log.filter(func(e): return e[0] == 0xA4).size() == n4)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


static var zone_at := 0  # zone: the next stop of ZONE_ROUTE
static var zone_fails := 0


func go_on(t, stop: String, next: String) -> void:
	## Leave `stop` for `next` by the real portal row: stood on in its region, once the zone's foes are dead (portal_block_while_foes).
	var m = t.m
	var p = m._player
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p)
	var row: Array = m._portals.filter(func(q): return q.to == next)
	var to := Game.to_world(row[0].ref_xy[0], row[0].ref_xy[1], 0.0)
	to.y = p.global_position.y
	for a in foes:
		if is_instance_valid(a) and a.alive():
			a.take_damage(int(a.max_health) * 10, p)
	await t.get_tree().physics_frame
	p.global_position = p.nearest_walkable(to)


func liveknobs(t) -> void:
	## spec (--zone=map146, --mods=foes,heroes,bridge): a knob the host turns (/knob) reaches the foes that are alive, by the one shared way (body.gd knob_times / knob_base, built again on
	## Content.knob_bus). One row per route: a multiplier on a built number (foe_damage_mult: the next hit; foe_health_mult: max health, the share of health kept), a number a body holds from its
	## default's knob (calm_time, leash, creature_reach, creature_speed) but not one other code set (a ranged foe's reach, a hero's speed), a knob given to a field later (a wave foe's run), a knob
	## read where it is used (aggro_range, foe_skill_gap), and /knob reset takes every one back.
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	node.wire.sink = func(_h: int, _b: PackedByteArray) -> void: pass
	await t.get_tree().create_timer(0.3).timeout
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var l = lk(node)
	var pl = Players.local().agent
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.has_meta("creature") and a.alive())
	for a in foes:
		a.set_physics_process(false)  # they stand: the rows call the hit themselves
	var melee: Array = foes.filter(func(a): return not a.has_meta("ranged") and a.melee <= Actor.melee_max())
	var ranged: Array = foes.filter(func(a): return a.has_meta("ranged"))
	ok("the map has generated foes to turn knobs on (%d, %d melee, %d ranged)" % [foes.size(), melee.size(), ranged.size()], melee.size() >= 2 and ranged.size() >= 1)
	if melee.size() < 2 or ranged.is_empty():
		return
	# route 1: a multiplier on a number the foe was built with: its next hit
	var f = melee[0]
	pl.max_health = 10000000
	pl.health = pl.max_health
	var got := []
	Events.subscribe(pl, 990011, ["damage_taken"], INF, func(_n, _w, d): got.append(int(d.amount)))
	var d0: Array = f.damage.duplicate()
	for i in 40:
		f._hit_one(pl)
	var before: Array = got.filter(func(x): return x > 0)
	got.clear()
	var said: String = node._knob(l, "foe_damage_mult 5")
	for i in 40:
		f._hit_one(pl)
	var after: Array = got.filter(func(x): return x > 0)
	ok("foe_damage_mult 1 to 5 on a living foe: its weapon numbers %s stay %s (the knob meets the hit where it lands, spec 3) (%s), and its next hits follow (before %s..%s, after %s..%s)" % [str(d0), str(f.damage), said, str(before.min()), str(before.max()), str(after.min()), str(after.max())],
		not before.is_empty() and not after.is_empty() and is_equal_approx(f.damage[0], d0[0]) and is_equal_approx(f.damage[1], d0[1]) and after.min() > before.max() and not "next load" in said)
	got.clear()
	preload("res://fx.gd").damage(pl, 12, f, "slashing")  # spec 3 (rev): a skill's own damage (Power Attack's +12) comes the one way every skill's does, not through the foe's weapon numbers
	ok("foe_damage_mult 5: a foe's skill damage follows too (12 dealt, %s taken)" % str(got), got == [60])
	node._knob(l, "foe_damage_mult 1")
	got.clear()
	preload("res://fx.gd").damage(pl, 12, f, "slashing")
	ok("and back at 1 its skill damage is its own (%s)" % str(got), got == [12])
	ok("and back at 1 it is %s again" % str(d0), is_equal_approx(f.damage[0], d0[0]) and is_equal_approx(f.damage[1], d0[1]))
	Events.unsubscribe(pl, 990011)
	# route 1 again: the stat it scales (max health; a hurt foe keeps its share)
	var h = melee[1]
	var mh0: int = h.max_health
	h.health = roundi(mh0 * 0.5)
	var hero_hp: Array = t.get_tree().get_nodes_in_group("party").map(func(a): return a.max_health)
	node._knob(l, "foe_health_mult 2")
	ok("foe_health_mult 1 to 2 on a living foe: max health %d is %d, a half-hurt foe has %d" % [mh0, h.max_health, h.health], h.max_health == mh0 * 2 and absi(h.health - mh0) <= 1)
	ok("the party's max health is not a foe's (%s)" % str(hero_hp), pl.max_health == 10000000 and hero_hp == t.get_tree().get_nodes_in_group("party").map(func(a): return a.max_health))
	node._knob(l, "foe_health_mult 1")
	ok("and back at 1 it is %d again (health %d)" % [mh0, h.health], h.max_health == mh0 and absi(h.health - roundi(mh0 * 0.5)) <= 1)
	# route 2: a number the body holds from its default's knob follows it; one that other code set does not
	var keep := func(field: String) -> Array: return foes.map(func(a): return a.get(field))
	var reach0: Array = keep.call("melee")
	var sp0: Array = keep.call("run_speed")
	var hero_sp: Array = t.get_tree().get_nodes_in_group("party").map(func(a): return a.run_speed)
	var c0: float = Content.knob("creature_reach")
	var s0: float = Content.knob("creature_speed")
	node._knob(l, "calm_time 3")
	node._knob(l, "leash 3000")
	node._knob(l, "creature_reach %d" % int(c0 + 20))
	node._knob(l, "creature_speed %d" % int(s0 - 40))
	ok("calm_time 3 and leash 3000 reach every living foe (%s, %s)" % [str(f.calm_time), str(f.leash)], foes.all(func(a): return is_equal_approx(a.calm_time, 3.0) and is_equal_approx(a.leash, 3000.0)))
	var moved := 0
	var wrong := []
	for i in foes.size():
		var own: bool = not is_equal_approx(reach0[i], c0) or foes[i].has_meta("ranged")
		if is_equal_approx(foes[i].melee, reach0[i] if own else c0 + 20.0):
			moved += 0 if own else 1
		else:
			wrong.append([reach0[i], foes[i].melee])
	ok("creature_reach +20: the %d foes at the default reach have it, a ranged foe keeps its bow's (%s; wrong %s)" % [moved, str(ranged[0].melee), str(wrong)], moved >= 1 and wrong.is_empty() and is_equal_approx(ranged[0].melee, float(Content.knob("shortbow_range"))))
	var ran: Array = foes.filter(func(a): return is_equal_approx(a.run_speed, (s0 - 40.0) * Game.SCALE))
	ok("creature_speed -40: %d foes that ran at the default run at it; the party, which another knob moves, does not (%s)" % [ran.size(), str(hero_sp)],
		ran.size() == range(foes.size()).filter(func(i): return is_equal_approx(sp0[i], s0 * Game.SCALE)).size() and ran.size() >= 1 and hero_sp == t.get_tree().get_nodes_in_group("party").map(func(a): return a.run_speed))
	# route 3: a knob given to a field after the build (a wave foe's run, gen_foes.gd Hunt._born)
	f.knob_base("run_speed", "wave_run_melee", Game.SCALE)
	node._knob(l, "wave_run_melee 300")
	node._knob(l, "creature_speed %d" % int(s0 - 60))
	ok("a wave foe's run follows wave_run_melee (300: %.0f), not creature_speed any more" % (f.run_speed / Game.SCALE), is_equal_approx(f.run_speed, 300.0 * Game.SCALE))
	# route 4: read where it is used
	node._knob(l, "aggro_range 1200")
	node._knob(l, "foe_skill_gap 6")
	var ai = foes.filter(func(a): return a.has_node("FoeAI"))
	ok("aggro_range and foe_skill_gap are read at each use (%s, %s)" % [str(Actor.aggro_range()), str(ai[0].get_node("FoeAI")._pace()) if ai else "no FoeAI"], is_equal_approx(Actor.aggro_range(), 1200.0) and (ai.is_empty() or is_equal_approx(ai[0].get_node("FoeAI")._pace(), 6.0)))
	# a knob that is read once says so
	said = node._knob(l, "loop_level_step 3")
	ok("a knob read once, at a foe's birth, still says so (%s)" % said, said == "knob loop_level_step = 3 (applies at the next load)")
	# and the reset
	node._knob(l, "reset")
	ok("/knob reset: the living foes have their build numbers again (calm %s, leash %s, reach as before %s, max health %d)" % [str(h.calm_time), str(h.leash), str(keep.call("melee") == reach0), h.max_health],
		is_equal_approx(h.calm_time, float(Content.knob("calm_time"))) and is_equal_approx(h.leash, float(Content.knob("leash"))) and keep.call("melee") == reach0 and h.max_health == mh0
		and foes.filter(func(a): return a != f).all(func(a): return is_equal_approx(a.run_speed, sp0[foes.find(a)])) and is_equal_approx(f.run_speed, float(Content.knob("wave_run_melee")) * Game.SCALE))


func knobcmd(t) -> void:
	## milestone (--zone=map146, --mods=foes,heroes,bridge): the chat line /knob <id> <value> (the fork's 0x64, code 3) sets a knob in game for the host: checked as the knobs window checks it
	## (knobs.gd parse: kind, whole-ness, bounds), live at once (Content.knob), saved, and ONE chat line to that player says what happened. A bad id, a bad value, a read-only row, a
	## bare /knob or another player's line changes nothing and says why. An id read only at actor setup (knobs.gd NEXT_LOAD) says it applies at the next load.
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	await t.get_tree().create_timer(0.3).timeout
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var l = lk(node)
	var id := "bridge_pause_box_s"
	var was = Content.knob(id)
	ok("milestone: the argument cap holds the longest knob id and a value (in_extra %s)" % str(node.cfg.in_extra), int(node.cfg.in_extra["100"]) == 48)
	var bad: int = node.bad_in
	var n0 := log.size()
	node._datagram(tg(dg(0x64, [["b", 3]]) + ("%s 2.5" % id).to_ascii_buffer()), Actor.game_s())
	var said := log.slice(n0).filter(func(e): return e[0] == 0x5D).size()
	ok("milestone: the fork's /knob %s 2.5 frame sets it live (%s, was %s) with one chat line (%d)" % [id, str(Content.knob(id)), str(was), said], node.bad_in == bad and is_equal_approx(float(Content.knob(id)), 2.5) and said == 1)
	var cfg := ConfigFile.new()
	ok("milestone: and saved (knobs.cfg %s)" % str(cfg.get_value("knobs", id, null) if cfg.load("user://knobs.cfg") == OK else "none"), cfg.load("user://knobs.cfg") == OK and is_equal_approx(float(cfg.get_value("knobs", id, 0.0)), 2.5))
	var a: String = node._knob(l, "%s 1" % id)
	ok("milestone: the answer names the knob and its value (%s)" % a, a == "knob %s = 1.0" % id and is_equal_approx(float(Content.knob(id)), 1.0))
	for bad_arg in ["%s 99" % id, "%s soon" % id, "no_such_knob 1", "demo_foes 1", "", id]:
		var before = Content.knob(id)
		var r: String = node._knob(l, bad_arg)
		ok("milestone: '/knob %s' changes nothing and says why (%s)" % [bad_arg, r], r.begins_with("/knob: ") and Content.knob(id) == before)
	var nodev: String = node._knob(l, "dev god true")
	ok("dev: a run without the dev menu module refuses /knob dev and runs nothing (%s)" % nodev, nodev.begins_with("/knob dev: this run has no dev menu") and not Game.god)
	var usage: String = node._knob(l, "")
	ok("K0 F1: the usage answer has no angle brackets (the client's chat eats them as markup: rev's take showed '/knob: usage /knob , or /knob reset') (%s)" % usage, usage == "/knob: usage /knob name value, or /knob reset" and not "<" in usage and not ">" in usage)
	a = node._knob(l, "leash 3000")
	ok("spec: an id a living actor holds is live, no next-load note (%s)" % a, a == "knob leash = 3000" and int(Content.knob("leash")) == 3000)
	a = node._knob(l, "loop_level_step 2")
	ok("milestone: an id read once at a foe's birth says so (%s)" % a, a == "knob loop_level_step = 2 (applies at the next load)")
	var other = load("res://modules/bridge/link.gd").new(Players.Entry.new())
	n0 = log.size()
	node._command(other, 3, "%s 3" % id, Actor.game_s())
	ok("milestone: another player's /knob is refused (%s), one line to that player" % str(Content.knob(id)), is_equal_approx(float(Content.knob(id)), 1.0) and log.slice(n0).filter(func(e): return e[0] == 0x5D).size() == 1)
	n0 = log.size()
	node._datagram(tg(dg(0x64, [["b", 3]]) + "creature_attack_interval_mult_x 12345.6789012345".to_ascii_buffer()), Actor.game_s())
	ok("milestone: a 48-byte argument passes the size gate (dropped %d) and is answered (%d)" % [node.bad_in - bad, log.slice(n0).filter(func(e): return e[0] == 0x5D).size()], node.bad_in == bad and log.slice(n0).filter(func(e): return e[0] == 0x5D).size() == 1)
	# K0-2: saved knobs are said at each load (knobs.cfg is shared by every bundle: a saved value beats a new bundle's default), and /knob reset clears them.
	node._knob(l, "%s 2" % id)
	ok("K0-2: the saved knobs give one load line naming each (%s)" % node.knob_line(), node.knob_line() == "Your knobs: %s 2.0, leash 3000, loop_level_step 2 (/knob reset clears them)" % id)
	n0 = log.size()
	node._go(l, Actor.game_s())
	var with_line: int = log.slice(n0).filter(func(e): return e[0] == 0x5D).size()
	var other2 = load("res://modules/bridge/link.gd").new(Players.Entry.new())
	var r2: String = node._knob(other2, "reset")
	ok("K0-2: another player's /knob reset is refused (%s), nothing cleared (%d)" % [r2, Content.overrides.size()], r2.begins_with("/knob: ") and Content.overrides.has(id) and Content.overrides.has("leash") and Content.overrides.has("loop_level_step"))
	r2 = node._knob(l, "reset")
	var cfg2 := ConfigFile.new()
	var saved: int = cfg2.get_section_keys("knobs").size() if cfg2.load("user://knobs.cfg") == OK and cfg2.has_section("knobs") else 0
	ok("K0-2: /knob reset clears every saved knob and saves (%s; %d left, %d in knobs.cfg)" % [r2, Content.overrides.size(), saved],
		r2 == "knobs reset to this bundle's defaults (3 cleared) (some apply at the next load)" and Content.overrides.is_empty() and saved == 0 and is_equal_approx(float(Content.knob(id)), float(was)))
	ok("K0-2: with none saved, no load line (%s)" % node.knob_line(), node.knob_line() == "")
	n0 = log.size()
	node._go(l, Actor.game_s())
	var without: int = log.slice(n0).filter(func(e): return e[0] == 0x5D).size()
	ok("K0-2: a load says the knob line only when some are saved (chat lines %d with, %d without)" % [with_line, without], with_line == without + 1)
	ok("no message broke a crash rule (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


const BAG_ROUTE := ["map146", "map165"]  # GG: 161 is tier 2, its outpost 165 (was 160 -> 163)
static var bag_wid := 0  # bagcarry: the client id of the item bagged in the stage


func bagcarry(t) -> void:
	## --demotest=bagcarry (--zone=map146, modules foes, heroes, bridge, waves, chests; B10 bag carry): the client's bag is the run's (char_state run_bag,
	## beside gold), so an item bagged in the stage is in the outpost's bag after the Reaper's pick of map161 lands in map165 (O1), with its id; it sells
	## there (0x4D type 11, 0x14D), and a new run starts with an empty bag, its old items taken off the client (0x14D each).
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	var cn = m.get_node("Chests")
	var stop: String = BAG_ROUTE[zone_at]
	var log := []
	node.listen(false)
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	ok("%d: on %s" % [zone_at, stop], Game.zone == stop)
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var me = lk(node).e
	if zone_at == 0:
		ok("146: a kit into the client's bag (0x161, 0x13E)", cn.give("kit_identification", 25, me) and cn.bag.size() == 1)
		bag_wid = int(cn.bag[0].wid)
		for a in t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p):
			if is_instance_valid(a) and a.alive():
				a.take_damage(int(a.max_health) * 10, p)
		var cap := 0
		while node.reaper < 0 and cap < 900:
			await t.get_tree().physics_frame
			cap += 1
		ok("the run cleared: the Reaper stands", node.reaper >= 0)
		lk(node).e.state.carry.erase("onward")
		node._picker = lk(node)
		node._picked(int(node._choice_rows(lk(node)).filter(func(c): return c.zone == "map161")[0].id))
		zone_fails += fails
		zone_at += 1
		await t.get_tree().create_timer(3600.0).timeout  # the reload frees this node; the next load's run goes on
		return
	var ids: Array = cn.bag.map(func(b): return int(b.wid))
	ok("165 (the outpost, the same run): the kit bagged in 146 is in the bag (%s), its id %d, the merchant stands (%d)" % [str(ids), bag_wid, node.merchant.id], ids == [bag_wid] and String(cn.bag[0].item) == "kit_identification" and node.merchant.id > 0)
	var again: Array = log.filter(func(e): return (e[0] == 0x161 and e[1].decode_u32(2) == bag_wid) or (e[0] == 0x13E and e[1].decode_u32(4) == bag_wid)).map(func(e): return e[0])
	ok("165: rev's fix round 1: the new instance's server loads the bag empty, so the carried kit is sent again (0x161 then 0x13E) before any sale (%s)" % str(again), again == [0x161, 0x13E])
	var b := StreamPeerBuffer.new()
	b.put_u16(0x4D)
	b.put_u8(11)
	b.put_u32(0)
	for list in [[bag_wid], []]:
		b.put_u32(list.size())
		for i in 16:
			b.put_u32(int(list[i]) if i < list.size() else 0)
		b.put_u32(list.size())
		for i in 16:
			b.put_u8(1 if i < list.size() else 0)
		if list.size() == 1:
			b.put_u32(50)
	var gold0 := int(me.state.gold)
	var mark := log.size()
	node._datagram(tg(b.data_array), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("165: it sells (0x4D type 11): +%d gold, off the bag, one 0x14D for it, 0xCC" % (int(me.state.gold) - gold0), int(me.state.gold) == gold0 + 50 and cn.bag.is_empty()
		and log.slice(mark).filter(func(e): return e[0] == 0x14D and e[1].decode_u32(4) == bag_wid).size() == 1 and log.slice(mark).any(func(e): return e[0] == 0xCC))
	cn.give("kit_identification", 25, me)
	var old := int(cn.bag[0].wid)
	ok("165: a new kit gets a new id (%d, not the carried %d)" % [old, bag_wid], old != bag_wid)
	mark = log.size()
	node._kit(lk(node), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("a new run (_kit) starts with an empty bag, the old kit taken off the client (0x14D)", cn.bag.is_empty() and log.slice(mark).filter(func(e): return e[0] == 0x14D and e[1].decode_u32(4) == old).size() == 1)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())
	print("opengw demo: (test) %s" % ("PASS" if fails == 0 and zone_fails == 0 else "FAIL (%d)" % (fails + zone_fails)))


const BAR_ROUTE := ["map148", "map146"]
static var bar_kept: Array = []  # baredit: the bar after the outpost's edits, checked in the stage
static var her_kept: Array = []  # baredit: the hero's bar after the outpost's edits (spec)


func baredit(t) -> void:
	## --demotest=baredit (--zone=map148, modules bridge; B10 O4): the client's bar edit reaches the engine's bar. The client changes its own bar before it
	## sends (0081f980), so a refused edit is undone on it by the engine's slot (0xD9). In the outpost (148): a learned skill set (0x5C) and two slots
	## swapped (0x5E) hold, an unlearned one is refused, a whole bar (0x5D) loads; the stage (146) keeps that bar and refuses any edit.
	roomy()
	var m = t.m
	var node = m.get_node("Bridge")
	var stop: String = BAR_ROUTE[zone_at]
	var log := []
	node.listen(false)
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var pl = m._player
	var me := int(lk(node).agent_id())
	var d9 := func(mark: int, slot: int) -> Array: return log.slice(mark).filter(func(e): return e[0] == 0xD9 and e[1].decode_u32(2) == me and e[1].decode_u8(6) == slot)
	var free: Array = Content.profession_skills(Game.profession()).map(func(i): return int(i)).filter(func(i): return not Content.elite(i) and not Game.me.learned.has(i))
	while pl.bar.size() < 8:
		pl.bar.append(0)  # a short bar: the client has 8 slots
	if zone_at == 0:
		var want: int = free[0]
		var never: int = free[1]
		Game.me.learned.append(want)  # learned, and kept by a run start (the account's: kit_learned)
		pl.kit_learned.append(want)
		var mark := log.size()
		node._datagram(tg(dg(0x5C, [["u", me], ["u", 7], ["u", want], ["u", 0]])), Actor.game_s())
		await t.get_tree().create_timer(0.3).timeout
		ok("148 (an outpost): 0x5C [me, slot 8, a learned skill]: on the engine's bar (%s), nothing sent back for it (the client has it)" % str(pl.bar), int(pl.bar[7]) == want and d9.call(mark, 7).is_empty())
		var was := int(pl.bar[6]) if pl.bar.size() > 6 else 0
		mark = log.size()
		node._datagram(tg(dg(0x5C, [["u", me], ["u", 6], ["u", never], ["u", 0]])), Actor.game_s())
		await t.get_tree().create_timer(0.3).timeout
		var back: Array = d9.call(mark, 6)
		ok("148: 0x5C with a skill not learned: refused, the slot stays %d, and one 0xD9 puts it back on the client" % was, int(pl.bar[6]) == was and back.size() == 1 and back[0][1].decode_u16(7) == was)
		var a := int(pl.bar[0])
		node._datagram(tg(dg(0x5E, [["u", me], ["u", 0], ["u", 7], ["u", 0], ["u", 0]])), Actor.game_s())
		await t.get_tree().create_timer(0.3).timeout
		ok("148: 0x5E swaps slots 1 and 8 (%s)" % str(pl.bar), int(pl.bar[0]) == want and int(pl.bar[7]) == a)
		var her = node.ally
		var hd9 := func(mark: int, slot: int) -> Array: return log.slice(mark).filter(func(e): return e[0] == 0xD9 and e[1].decode_u32(2) == int(her.id) and e[1].decode_u8(6) == slot)
		var hp := int(her.actor.get_meta("profession", 0))
		var hers: Array = Content.profession_skills(hp).map(func(i): return int(i)).filter(func(i): return not Content.elite(i) and not her.bar_body().bar.has(i) and not Game.me.learned.has(i))
		var hwant: int = hers[0]
		Game.me.learned.append(hwant)  # the run's learned skills are the party's (spec): one of her profession's
		pl.kit_learned.append(hwant)
		var hs := func(i: int) -> int: return int(her.bar_body().bar[i]) if i < her.bar_body().bar.size() else 0
		var hb: Array = her.bar_body().bar.duplicate()
		while hb.size() < 8:
			hb.append(0)
		mark = log.size()
		node._datagram(tg(dg(0x5C, [["u", int(her.id)], ["u", 7], ["u", hwant], ["u", 0]])), Actor.game_s())
		await t.get_tree().create_timer(0.6).timeout
		ok("spec, 148: 0x5C on the hero's bar (the client's skills window, agent %d): a learned skill of her profession %d holds on her slot 8 (%s), nothing sent back" % [int(her.id), hp, str(her.bar_body().bar)],
			hs.call(7) == hwant and hd9.call(mark, 7).is_empty())
		mark = log.size()
		node._datagram(tg(dg(0x5C, [["u", int(her.id)], ["u", 6], ["u", want], ["u", 0]])), Actor.game_s())
		await t.get_tree().create_timer(0.6).timeout
		ok("spec, 148: 0x5C on the hero's bar with the player's profession's skill (learned, not hers%s): refused, her slot 7 stays %d, one 0xD9 puts it back" % ["" if hp != Game.profession() else ": SAME PROFESSION, row void", int(hb[6])],
			hp != Game.profession() and hs.call(6) == int(hb[6]) and hd9.call(mark, 6).size() == 1 and hd9.call(mark, 6)[0][1].decode_u16(7) == int(hb[6]))
		node._datagram(tg(dg(0x5E, [["u", int(her.id)], ["u", 0], ["u", 7], ["u", 0], ["u", 0]])), Actor.game_s())
		await t.get_tree().create_timer(0.6).timeout
		ok("spec, 148: 0x5E swaps her slots 1 and 8 (%s)" % str(her.bar_body().bar), hs.call(0) == hwant and hs.call(7) == int(hb[0]))
		her_kept = her.bar_body().bar.duplicate()
		Players.local().state.gold = 200
		var hired: String = node.hire(lk(node), 1, Actor.game_s())
		var cap := 0
		while node.party.any(func(x): return x.stage < 3) and cap < 50:
			await t.get_tree().create_timer(0.2).timeout
			cap += 1
		var hen = node.party[1] if node.party.size() > 1 else null
		if hen != null:
			await t.get_tree().create_timer(0.6).timeout
			var nb: Array = hen.bar_body().bar.duplicate()
			var its: Array = Content.profession_skills(int(hen.actor.get_meta("profession", 0))).map(func(i): return int(i)).filter(func(i): return not Content.elite(i) and not nb.has(i))
			Game.me.learned.append(its[0])  # learned and of its profession: only its being a henchman refuses it
			mark = log.size()
			node._datagram(tg(dg(0x5C, [["u", int(hen.id)], ["u", 0], ["u", its[0]], ["u", 0]])), Actor.game_s())
			await t.get_tree().create_timer(0.6).timeout
			var nd9: Array = log.slice(mark).filter(func(e): return e[0] == 0xD9 and e[1].decode_u32(2) == int(hen.id) and e[1].decode_u8(6) == 0)
			ok("spec F2, 148: 0x5C on a henchman's bar (agent %d, named %s) with a learned skill of its profession: its bar stays %s (fixed), one 0xD9 puts its slot 1 back on the client" % [int(hen.id), str(hen.named), str(nb)],
				hen.bar_body().bar == nb and nd9.size() == 1 and nd9[0][1].decode_u16(7) == (int(nb[0]) if nb else 0))
		else:
			ok("spec F2: a henchman hired for the row ('%s')" % hired, false)
		mark = log.size()
		node._datagram(tg(dg(0x5D, [["u", me], ["u", 2], ["u", never], ["u", want], ["u", 0], ["u", 0], ["u", 0], ["u", 0], ["u", 0], ["u", 0]])), Actor.game_s())
		await t.get_tree().create_timer(0.3).timeout
		ok("148: 0x5D loads a bar [not learned, learned]: slot 1 refused (one 0xD9 empties it on the client), slot 2 holds, the rest empty (%s)" % str(pl.bar),
			int(pl.bar[0]) == 0 and int(pl.bar[1]) == want and pl.bar.slice(2).all(func(i): return int(i) == 0) and d9.call(mark, 0).size() == 1 and d9.call(mark, 0)[0][1].decode_u16(7) == 0 and d9.call(mark, 1).is_empty())
		bar_kept = pl.bar.duplicate()
		zone_at += 1
		zone_fails += fails
		await go_on(t, stop, BAR_ROUTE[zone_at])
		await t.get_tree().create_timer(3600.0).timeout
		return
	ok("146 (a stage): the bar edited in 148 holds (%s, was %s)" % [str(pl.bar), str(bar_kept)], pl.bar == bar_kept)
	var other := int(pl.bar[1])
	var mark := log.size()
	node._datagram(tg(dg(0x5C, [["u", me], ["u", 1], ["u", int(bar_kept[0])], ["u", 0]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("146: 0x5C is refused outside an outpost: the bar stays, one 0xD9 puts slot 2 back on the client", pl.bar == bar_kept and int(pl.bar[1]) == other and d9.call(mark, 1).size() == 1)
	var her = node.ally
	var hb: Array = her.bar_body().bar if her != null and is_instance_valid(her.actor) else []
	ok("spec, 146: the hero's bar edited in 148 holds (%s, was %s)" % [str(hb), str(her_kept)], not her_kept.is_empty() and hb == her_kept)
	var hwant := int(her_kept[0]) if not her_kept.is_empty() else -1
	ok("spec, 146: the skill set in 148 is hers to cast: on her AI's bar, her profession", her.actor.get_node("PartyAI").skills.bar.has(hwant) and preload("res://skills.gd").profession_ok(her.actor, preload("res://player.gd").skill(hwant)))
	mark = log.size()
	node._datagram(tg(dg(0x5C, [["u", int(her.id)], ["u", 0], ["u", 0], ["u", 0]])), Actor.game_s())
	await t.get_tree().create_timer(0.6).timeout
	var hd9: Array = log.slice(mark).filter(func(e): return e[0] == 0xD9 and e[1].decode_u32(2) == int(her.id) and e[1].decode_u8(6) == 0)
	ok("spec, 146: 0x5C on her bar is refused outside an outpost: her slot 1 stays, one 0xD9 puts it back", not hb.is_empty() and int(hb[0]) == hwant and hd9.size() == 1 and hd9[0][1].decode_u16(7) == hwant)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())
	print("opengw demo: (test) %s" % ("PASS" if fails == 0 and zone_fails == 0 else "FAIL (%d)" % (fails + zone_fails)))


static var city_sig := ""  # city: the run's signature (seed, foes, chests) at its first 146 load, from the launch in 148 or in 146


func city(t) -> void:
	## milestone (--zone=map148 or map146, --seed, --mods=foes,heroes,bridge,waves,chests): the demo opens in the city and walks out. On 148: the party is there (one hero
	## body, no foes), 0 dropped; the walk through the real portal lands in 146 with the run the same as a direct 146 launch with that seed (the signature line is
	## compared by the two rows: CITY_SIG).
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p)
	var party: Array = t.get_tree().get_nodes_in_group("party").filter(func(a): return a.get_meta("record", "") == node.ally.cfg.record)
	ok("%s: ready, one hero body, 0 dropped (%s)" % [Game.zone, str(node.wire.dropped)], node.is_ready and party.size() == 1 and node.wire.dropped.is_empty())
	if Game.zone == "map148":
		ok("the demo opens in the city: map148, %d foes, the player stands at (%.0f, %.0f)" % [foes.size(), Game.to_ref(p.global_position).x, Game.to_ref(p.global_position).y], foes.is_empty())
		var cn = m.get_node_or_null("Chests")
		ok("milestone: the city builds no seeded chest (the zone row says outpost): no chest placed (%s; B10 O2: the node is the merchant's bag)" % str(cn.chests if cn != null else null), cn == null or cn.chests.is_empty())
		var gate: Array = m._portals.filter(func(q): return q.to == "map146")
		var gp := Vector2(gate[0].ref_xy[0], gate[0].ref_xy[1])
		var poly: PackedVector2Array = m._zones.filter(func(z): return z.outpost == "map148")[0].poly
		var mid := Vector2.ZERO  # milestone: the town's edge far from the gate is a walk-back, not a zone line
		var cen := Vector2.ZERO
		for q in poly:
			cen += q / poly.size()
		for i in poly.size():
			var c := (poly[i] + poly[i - 1]) / 2.0
			if c.distance_to(gp) > mid.distance_to(gp):
				mid = c
		var out := mid + (mid - cen).normalized() * 150.0
		var back := []
		node.wire.sink = func(h: int, b: PackedByteArray) -> void: back.append([h, b])
		p.global_position = Game.to_world(out.x, out.y, 0.0) + Vector3(0, p.global_position.y, 0)
		await t.get_tree().create_timer(3.0).timeout
		var told: Array = back.filter(func(e): return e[0] == 0x29 and e[1].decode_u32(2) == int(Players.local().wire_agent))
		ok("milestone: the client is told (0x29 for her agent, back inside the town: %s)" % str(told.map(func(e): return Vector2(e[1].decode_float(6), e[1].decode_float(10)).round())),
			not told.is_empty() and Geometry2D.is_point_in_polygon(Vector2(told[0][1].decode_float(6), told[0][1].decode_float(10)), poly))
		ok("milestone: across the edge %.0f u from the gate (%.0f, %.0f) nothing loads: still %s, put back inside (%s)" % [mid.distance_to(gp), out.x, out.y, Game.zone, str(Game.to_ref(p.global_position).round())],
			Game.zone == "map148" and not m._zoning and Geometry2D.is_point_in_polygon(Game.to_ref(p.global_position), poly) and mid.distance_to(gp) > 800.0)
		p._target = Game.to_world(gp.x, gp.y, 0.0)  # and the real walk to the gate's region zones, once (the reload frees this node)
		await t.get_tree().create_timer(40.0).timeout
		ok("milestone: the walk to the gate's region loaded map146 (still %s)" % Game.zone, false)
		print("opengw demo: (test) FAIL (%d)" % fails)
		await t.get_tree().create_timer(3600.0).timeout  # the reload frees this node first; the next load's run goes on
		return
	var spots := foes.filter(func(a): return not a.has_meta("wave")).map(func(a): return "%s%s" % [str(Game.to_ref(a._home if a._home != Vector3.ZERO else a.global_position).round()), "B" if a.has_meta("boss") else ""])
	spots.sort()
	var chests: Array = t.m.get_node("Chests").chests.map(func(c): return str(Game.to_ref(c.at).round()))
	chests.sort()
	city_sig = "%d|%s|%s" % [Game.rng.seed, ",".join(spots), ",".join(chests)]
	var GF := preload("res://modules/foes/gen_foes.gd")
	ok("the party stands in the same pathing region as a direct 146 start (%d), not the gate's pocket" % GF.region(p.global_position), GF.region(p.global_position) == GF.region(p.nearest_walkable(Game.to_world(7319.0, 3343.0, p.global_position.y))))
	print("opengw demo: (test) citystart: seed %d, %d foes, %d chests, signature %s" % [Game.rng.seed, foes.size(), chests.size(), city_sig.md5_text().substr(0, 12)])
	ok("map146 has its run: foes with a boss among them, chests placed", foes.any(func(a): return a.has_meta("boss")) and not chests.is_empty())
	ok("and it is the run a direct 146 launch builds with seed 7 (signature %s, pinned from the direct row)" % city_sig.md5_text().substr(0, 12), city_sig.md5_text().substr(0, 12) == "1cf799331037")  # fix/loot 11-30: the chest spots off town and cramped ground (was 48a8ea3175a6; both rows, the 148 walk and the direct 146, gave it). g3 11-29: 6 shells (was 12). merge gg/loot+gg/stages 11-24 (12 chests + the pinned boss). GG: the 146 boss pinned by the map164 portal
	print("opengw demo: (test) %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))


static func soften(foes: Array) -> void:
	## B1-3: the rows that read the wire (a kill, a press, a walk) and the clear bot (auto-attack only, no skills, no healer) are not the balance: the foes stand as the old cap
	## made them (level 1 at 0.1 of the Level table, the boss 0.3) and strike for a quarter, so a fight ends in a hit or two and the run in time. demowaves reads the real numbers.
	for a in foes:
		a.max_health = maxi(1, roundi(Actor.creature_health(int(a.level) if a.has_meta("boss") else 1) * (0.3 if a.has_meta("boss") else 0.1)))  # a level-1 foe at 0.1 (8), the boss as it was (level 3 at 0.3)
		a.health = a.max_health
		a.damage = [float(a.damage[0]) * 0.25, float(a.damage[1]) * 0.25]


static func run(t, mode: String) -> void:
	var d := new()
	var own := ["zone", "foesafter", "stagehop", "instance", "drive", "drive2", "drivecast", "driveai", "drive3", "partyhop", "alonehop", "baredit", "herobarhold", "skillsmenu", "outposthop", "bagcarry", "citystart", "clear", "wipe"]  # their method prints its own verdict
	var calls := {
		"portalblock": func(): await d.portal_block(t),
		"zone": func(): await DemoWarp.new(d).zone(t),
		"foesafter": func(): await DemoWarp.new(d).foesafter(t),
		"stagehop": func(): await DemoWarp.new(d).stagehop(t),
		"outposthop": func(): await DemoWarp.new(d).outposthop(t),
		"instance": func(): await DemoWarp.new(d).instance(t),
		"drive": func(): await DemoParty.new(d).drive(t),
		"drivedeath": func(): await DemoParty.new(d).drivedeath(t),
		"drive2": func(): await DemoParty.new(d).drive2(t),
		"drivehud": func(): await DemoParty.new(d).drivehud(t),
		"driveclick": func(): await DemoParty.new(d).driveclick(t),
		"heroattrs": func(): await DemoParty.new(d).heroattrs(t),
		"drivecast": func(): await DemoParty.new(d).drivecast(t),
		"drivehandback": func(): await DemoParty.new(d).drivehandback(t),
		"hunt": func(): await d.hunt(t),
		"huntspawn": func(): await d.huntspawn(t),
		"huntboss": func(): await d.huntboss(t),
		"huntfront": func(): await d.huntfront(t),
		"huntmeter_still": func(): await d.huntmeter_still(t),
		"huntmeter_walk": func(): await d.huntmeter_walk(t),
		"xpmult": func(): await d.xpmult(t),
		"huntguards": func(): await d.huntguards(t),
		"huntstill": func(): await d.huntstill(t),
		"huntchase": func(): await d.huntchase(t),
		"huntcap": func(): await d.huntcap(t),
		"huntsched": func(): await d.huntsched(t),
		"driveportal": func(): await DemoParty.new(d).driveportal(t),
		"driveai": func(): await DemoParty.new(d).driveai(t),
		"drive3": func(): await DemoParty.new(d).drive3(t),
		"knobcmd": func(): await d.knobcmd(t),
		"liveknobs": func(): await d.liveknobs(t),
		"partyhop": func(): await DemoParty.new(d).partyhop(t),
		"alonehop": func(): await DemoParty.new(d).alonehop(t),
		"baredit": func(): await d.baredit(t),
		"herobarhold": func(): await DemoParty.new(d).herobarhold(t),
		"rehop": func(): await DemoWarp.new(d).rehop(t),
		"citystart": func(): await d.city(t),
		"foehold": func(): await d.foehold(t),
		"idleturn": func(): await d.idleturn(t),
		"stairedge": func(): await d.stairedge(t),
		"stalefloor": func(): await d.stalefloor(t),
		"steerstale": func(): await d.steerstale(t),
		"boostborn": func(): await d.boostborn(t),
		"foesync": func(): await d.foesync(t),
		"ranged": func(): await d.ranged(t),
		"clear": func(): await d.clear(t),
		"waves": func(): await DemoWarp.new(d).waves(t),
		"lookspell": func(): await d.look_spell(t),
		"castpkt": func(): await d.cast_packets(t),
		"enchend": func(): await d.ench_end(t),
		"warelites": func(): await d.war_elites(t),
		"earner": func(): await d.earner(t),
		"weapons": func(): await d.weapons(t),
		"lookbody": func(): await d.look_body(t, 1, 128780, 129988),
		"lookbody5": func(): await d.look_body(t, 5, 116225, 116781),
		"tomegate": func(): await d.tome_gate(t),
		"lookwait": func(): await d.look_wait(t),
		"coop2": func(): await d.coop2(t),
		"hench": func(): await DemoParty.new(d).hench(t),
		"herobar": func(): await DemoParty.new(d).herobar(t),
		"herocast": func(): await DemoParty.new(d).herocast(t),
		"party8": func(): await DemoParty.new(d).party8(t),
		"profession": func(): await d.profession(t),
		"marks": func(): await d.marks(t),
		"energy": func(): await d.energy(t),
		"trainer": func(): await d.trainer(t),
		"heropick": func(): await DemoParty.new(d).heropick(t),
		"quest1": func(): await d.quest1(t),
		"quest2": func(): await d.quest2(t),
		"tomes": func(): await d.tomes(t),
		"activepause": func(): await d.activepause(t),
		"bosstome": func(): await d.bosstome(t),
		"barsync": func(): await d.barsync(t),
		"tail": func(): await d.tail(t),
		"meleereach": func(): await d.meleereach(t),
		"viewfirst": func(): await d.viewfirst(t),
		"patrolengage": func(): await d.patrol_engage(t),
		"targetdown": func(): await d.target_down(t),
		"noleash": func(): await d.no_leash(t),
		"livelink": func(): await d.live_link(t),
		"foerhythm": func(): await d.foe_rhythm(t),
		"heroaitable": func(): await DemoParty.new(d).heroai_table(t),
		"heroailoop": func(): await DemoParty.new(d).heroai_loop(t),
		"killtime": func(): await d.kill_time(t),
		"allyres": func(): await d.ally_res(t),
		"pace": func(): await d.pace(t),
		"foemelee": func(): await d.foemelee(t),
		"gateline": func(): await d.gateline(t),
		"wipe": func(): await d.wipe(t),
		"dp": func(): await d.dp(t),
		"spent": func(): await d.spent(t, false),
		"spentwipe": func(): await d.spent(t, true),
		"deathcount": func(): await d.deathcount(t),
		"adrenaline": func(): await d.adrenaline(t),
		"capsig": func(): await d.capsig(t),
		"capledger": func(): await d.cap_ledger(t),
		"stageup": func(): await DemoWarp.new(d).stageup(t),
		"bosszone": func(): await DemoWarp.new(d).bosszone(t),
		"warp": func(): await DemoWarp.new(d).warp(t),
		"names": func(): await d.names(t),
		"shrinechance": func(): await d.shrinechance(t),
		"shrineblood": func(): await d.shrineblood(t),
		"shrine": func(): await d.shrine(t),
		"shrinegate": func(): await d.shrinegate(t),
		"shrineclick": func(): await d.shrine(t, true),
		"shrinequest": func(): await d.shrine(t, false, true),
		"boxorder": func(): await d.box_order(t),
		"fullbarboss": func(): await d.full_bar_boss(t),
		"tomeknown": func(): await d.tome_known(t),
		"skillsmenu": func(): await d.skills_menu(t),
		"heroperrun": func(): await DemoParty.new(d).hero_per_run(t),
		"bossdown": func(): await DemoWarp.new(d).boss_down(t),
		"tomeseeds": func(): await d.tome_seeds(t),
		"tomerows": func(): await d.tome_rows(t),
		"ledger": func(): await d.ledger(t),
		"starterelites": func(): await d.starter_elites(t),
		"chests": func(): await DemoLoot.new(d).chests(t),
		"loot": func(): await DemoLoot.new(d).loot(t),
		"lootspots": func(): await DemoLoot.new(d).loot_spots(t),
		"warp_grant": func(): await DemoLoot.new(d).warp_grant(t),
		"consumables": func(): await d.consumables(t),
		"upgradeapply": func(): await d.upgrade_apply(t),
		"merchant": func(): await d.merchant(t),
		"merchantoff": func(): await d.merchantoff(t),
		"gamify": func(): await DemoLoot.new(d).gamify(t),
		"g20": func(): await DemoLoot.new(d).g20(t),
		"frost_chasm": func(): await DemoFrost.new(d).frost_chasm(t),
		"bagcarry": func(): await d.bagcarry(t),
		"tomepage": func(): await d.tomepage(t),
		"tomeempty": func(): await d.tomeempty(t),
		"skilltrainer": func(): await d.skilltrainer(t),
		"npcplace": func(): await d.npcplace(t),
		"traineroff": func(): await d.traineroff(t),
		"upgradeoff": func(): await d.upgrade_off(t),
		"look": func(): await d.look(t, "hero_02", 1),
		"lookno": func(): await d.look(t, "", 1),
		"lookbad": func(): await d.look(t, "", 3),
		"charpick": func(): await d.charpick(t),
		"cityheroes": func(): await DemoParty.new(d).cityheroes(t),
		"hero": func(): await DemoParty.new(d).hero(t, false),
		"herowar": func(): await DemoParty.new(d).hero(t, true),
		"heroloss": func(): await DemoParty.new(d).heroloss(t),
		"herostream": func(): await DemoParty.new(d).herostream(t),
		"stream": func(): await d.stream(t),
		"pair": func(): await d.pair(t),
		"full": func(): await d.full(t),
	}
	if calls.has(mode):
		if mode in ["full", "foesync", "castpkt", "look"]:
			soften(t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != t.m._player))
		await calls[mode].call()
		if not own.has(mode):
			print("opengw demo: (test) %s" % ("PASS" if d.fails == 0 else "FAIL (%d)" % d.fails))
		return
	d.rules()
	await d.fight(t, mode)
	print("opengw demo: (test) %s" % ("PASS" if d.fails == 0 else "FAIL (%d)" % d.fails))


func coop2(t) -> void:
	## --demotest=coop2 (coop-wire.plan.md's guard): two players on the one relay link, faked at OT's boundary: datagrams in with the sender's tag,
	## the sink's tag out. The second is a registry entry with its own player.gd avatar (real play has no spawn path: the registry stays one).
	## Per player: its 0x90 claims an entry; a refused press, the bar and the xp record go to that player alone; its walk's 0x2C and its 0x35 to
	## the world. A third player with no entry and an untagged datagram are refused.
	roomy()
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []  # [header, tag, bytes]
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes.decode_u16(bytes.size() - 6), bytes])
	var two = load("res://player.gd").new()
	m.add_child(two)
	two.global_position = m._player.global_position + Vector3(3, 0, 0)
	var e1 = Players.local()
	var e2 := Players.Entry.new()  # real play has no second entry: the test makes it (notes: add was test-only)
	e2.id = Players.ids().max() + 1
	e2.agent = two
	Players._by_id[e2.id] = e2
	var hello := func(tag: int, agent: int) -> PackedByteArray:  # a 0x90 [.., profession 1 at 19, OT's agent at 20] from OT player tag
		return dg(0x90, [["u", 0], ["u", 0], ["u", 0], ["u", 0], ["b", 0], ["b", 0], ["b", 0]]).slice(0, 19) + PackedByteArray([1, agent, 0, 0, 0, tag, 0, 0, 0, 0, 0])
	var bad0: int = node.bad_in
	node._datagram(hello.call(0, 2), Actor.game_s())  # tag 0 is the world, never a sender: refused while an entry is free
	node._datagram(hello.call(1, 2), Actor.game_s())
	node._datagram(hello.call(2, 3), Actor.game_s())
	node._datagram(hello.call(9, 4), Actor.game_s())  # a third connection: no entry left
	node._datagram(PackedByteArray([0x28, 0]), Actor.game_s())  # a whole 0x28 (2 B) with no tag: refused by size
	ok("two 0x90s claim the two entries (OT players 1, 2; agents 2, 3); a third, one tagged 0 and an untagged one are refused (%d)" % (node.bad_in - bad0),
		e1.wire_player == 1 and e2.wire_player == 2 and e1.wire_agent == 2 and e2.wire_agent == 3 and node.bad_in - bad0 == 3 and node.links.size() == 2)
	for k in node.links.values():
		k.ready_at = Actor.game_s()  # the settle is the client's (25 s): not this test's
	await t.get_tree().create_timer(1.0).timeout
	var k2 = node.links[e2.id]
	ok("both ready, the world once", node.is_ready and node.links.values().all(func(k): return k.is_ready))
	var tags := func(h: int, agent: int, at := 2) -> Array: return log.filter(func(x): return x[0] == h and (agent < 0 or x[2].decode_u32(at) == agent)).map(func(x): return x[1])
	ok("each player's 0x35 goes to the world: %s %s" % [str(tags.call(0x35, 2)), str(tags.call(0x35, 3))], tags.call(0x35, 2) == [0] and tags.call(0x35, 3) == [0])
	ok("each player's xp record (0xE9) goes to that player alone: %s" % str(tags.call(0xE9, -1)), tags.call(0xE9, -1).count(1) == 1 and tags.call(0xE9, -1).count(2) == 1 and not tags.call(0xE9, -1).has(0))
	node._datagram(press_dg(99, 0, 7) + PackedByteArray([2, 0, 0, 0, 0, 0]), Actor.game_s())  # no slot holds skill 99: refused
	ok("player 2's refused press: one 0xE3 [3, 99, 7] to player 2 alone (%s)" % str(tags.call(0xE3, 3)), tags.call(0xE3, 3) == [2] and tags.call(0xE3, 2).is_empty())
	node.set_skill(k2, 0, 53, Actor.game_s())
	ok("player 2's bar: the 0xD9 to player 2 alone (%s)" % str(tags.call(0xD9, 3)), tags.call(0xD9, 3) == [2])
	var r2: Vector2 = Game.to_ref(two.global_position)
	var t0 := Actor.game_s()
	node._datagram(dg(0x3D, [["f", r2.x], ["f", r2.y], ["u", 0], ["f", 766.8], ["f", 0.0], ["u", 1]]) + PackedByteArray([2, 0, 0, 0, 0, 0]), t0)
	node._datagram(dg(0x26, [["u", 0], ["b", 0]]) + PackedByteArray([2, 0, 0, 0, 0, 0]), t0 + 1.0)  # an attack press: the walk catches up first
	ok("player 2's key walk: its 0x2C (agent 3) goes to the world, player 1's body is not moved (%s)" % str(tags.call(0x2C, 3)), tags.call(0x2C, 3) == [0] and tags.call(0x2C, 2).is_empty())
	var sp := 23  # hero_03's first, a spell (lookspell): the cast form, 0xA0 60 then 0x9F 58 at its end, 0x9F 59 when dropped
	var cast9f := func(sub: int) -> Array: return log.filter(func(x): return x[0] == 0x9F and x[2].decode_u32(2) == sub and x[2].decode_u32(6) == 3).map(func(x): return x[1])
	k2.inst[sp] = 5
	node.cast.started(two, {skill_id = sp, target = null}, Actor.game_s())
	node.cast.finished(two, {skill_id = sp}, Actor.game_s())
	k2.inst[sp] = 6
	node.cast.started(two, {skill_id = sp, target = null}, Actor.game_s())
	node.cast.poll(Actor.game_s())  # its engine body is not casting: dropped
	var a60: Array = log.filter(func(x): return x[0] == 0xA0 and x[2].decode_u32(2) == 60 and x[2].decode_u32(6) == 3).map(func(x): return x[1])
	ok("player 2's cast is the world's: 0xA0 60 %s, its end 0x9F 58 %s, dropped 0x9F 59 %s" % [str(a60), str(cast9f.call(58)), str(cast9f.call(59))],
		a60 == [0, 0] and cast9f.call(58) == [0] and cast9f.call(59) == [0])
	ok("nothing went to an OT player with no entry: %s" % str(log.map(func(x): return x[1]).filter(func(g): return g > 2)), not log.any(func(x): return x[1] > 2))
	# milestone step 2 (rev nit 1): a drive is its owner's. The hero is player 1's (her owner): player 2's /drive of her is refused and a bare /drive from player 2 leaves player 1's drive and her flag standing.
	var cap := 0
	while not node.ally.up() and cap < 300:
		await t.get_tree().create_timer(0.05).timeout
		cap += 1
	var hn: String = node.ally.actor.display_name
	node.drive_lines.clear()
	node._command(k2, 2, hn, Actor.game_s())
	ok("player 2 cannot drive player 1's hero (%s)" % str(node.drive_lines), k2.drive == null and node.drive_lines.size() == 2 and "no member named" in node.drive_lines[1])
	node._command(node.links[e1.id], 2, hn, Actor.game_s())
	node.ally.actor.get_node("PartyAI").set_flag(m._player.global_position + Vector3(5, 0, 0))
	node._command(k2, 2, "", Actor.game_s())
	ok("player 2's /drive stop leaves player 1's drive and her flag standing (drive %s, flag %s)" % [str(node.links[e1.id].drive == node.ally), str(node.ally.actor.get_node("PartyAI").flag)], node.links[e1.id].drive == node.ally and node.ally.actor.get_node("PartyAI").flag != null)
	# PC-6 (spec-gate-146.md): two links, two drivers: player 1 drives the hero, player 2 its own henchman; each switch, bar, controller and held order stays its own player's
	var k1 = node.links[e1.id]
	Content.overrides["ally_model_wait_s"] = 1.0
	Content.overrides["ally_row_wait_s"] = 0.5
	e2.state.gold = 200
	var hired: String = node.hire(k2, 1, Actor.game_s())
	var hm = node.party.back()
	cap = 0
	while not (hm.stage >= 3 and is_instance_valid(hm.actor)) and cap < 200:
		await t.get_tree().create_timer(0.05).timeout
		cap += 1
	Content.overrides.erase("ally_model_wait_s")
	Content.overrides.erase("ally_row_wait_s")
	ok("PC-6: player 2 hires a henchman of its own ('%s', owner player %d)" % [hired, hm.owner.to() if hm.owner != null else -1], hired == "" and hm != node.ally and hm.owner == k2 and hm.stage >= 3)
	var hero := int(node.ally.id)
	var hid := int(hm.id)
	var t22 := log.size()
	node._command(k2, 2, String(hm.actor.display_name), Actor.game_s())
	var sw: Array = log.slice(t22).filter(func(x): return x[0] == 0x22).map(func(x): return [x[1], x[2].decode_u32(2)])
	ok("PC-6: player 2's /drive of its henchman: one 0x22 [%d, 1] to player 2 alone (%s); player 1 still drives the hero" % [hid, str(sw)], sw == [[2, hid]] and k2.drive == hm and k1.drive == node.ally)
	ok("PC-6: each member's controller is its own driver's link (hero: player %s, henchman: player %s)" % [str(node.ally.actor.controller.to() if node.ally.actor.controller else -1), str(hm.actor.controller.to() if hm.actor.controller else -1)], node.ally.actor.controller == k1 and hm.actor.controller == k2)
	var bar_of := func(a) -> Array: return range(node.BAR_SLOTS).map(func(i): return int(a.bar[i]) if i < a.bar.size() else 0)
	var sent_of := func(k) -> Array: return range(node.BAR_SLOTS).map(func(i): return int(k.sent_bar[i]) if i < k.sent_bar.size() else 0)
	var d9: Array = log.slice(t22).filter(func(x): return x[0] == 0xD9).map(func(x): return [x[1], x[2].decode_u32(2)])
	ok("PC-6: each bar is its own driver's: player 1's entry has the hero's (%s = %s), player 2's the henchman's (%s = %s), and player 2's switch told player 2 alone, into its own agent (%s)" % [str(sent_of.call(k1)), str(bar_of.call(node.ally.actor)), str(sent_of.call(k2)), str(bar_of.call(hm.actor)), str(d9)],
		sent_of.call(k1) == bar_of.call(node.ally.actor) and sent_of.call(k2) == bar_of.call(hm.actor) and not d9.is_empty() and d9.all(func(x): return x == [2, 3]))
	var tag1 := PackedByteArray([1, 0, 0, 0, 0, 0])
	var tag2 := PackedByteArray([2, 0, 0, 0, 0, 0])
	var at1: Vector2 = Game.to_ref(node.ally.actor.global_position) + Vector2(200.0, 0.0)
	var at2: Vector2 = Game.to_ref(hm.actor.global_position) + Vector2(0.0, 200.0)
	node._command(k1, 1, "", Actor.game_s())
	node._datagram(dg(0x3E, [["f", at1.x], ["f", at1.y], ["u", 0]]) + tag1, Actor.game_s())
	node._datagram(dg(0x3E, [["f", at2.x], ["f", at2.y], ["u", 0]]) + tag2, Actor.game_s())
	ok("PC-6: in a pause each player's walk is held as its own driven member's order (player 1 %s, player 2 %s)" % [str(k1.orders.keys()), str(k2.orders.keys())], node.paused and k1.orders.keys() == ["%d:act" % hero] and k2.orders.keys() == ["%d:act" % hid])
	node.pause_set(false, Actor.game_s())
	var f1 = node.ally.actor.get_node("PartyAI").flag
	var f2 = hm.actor.get_node("PartyAI").flag
	ok("PC-6: at the resume each fires on its own member: the hero's flag by player 1's spot (%s, %s), the henchman's by player 2's (%s, %s)" % [str(Game.to_ref(f1)) if f1 != null else "none", str(at1), str(Game.to_ref(f2)) if f2 != null else "none", str(at2)],
		f1 != null and f2 != null and Game.to_ref(f1).distance_to(at1) < Game.to_ref(f1).distance_to(at2) and Game.to_ref(f2).distance_to(at2) < Game.to_ref(f2).distance_to(at1))
	node._command(k2, 2, "", Actor.game_s())
	ok("PC-6: player 2's /drive alone ends its own drive only (player 2 %s, player 1 still the hero %s; the henchman's controller %s)" % [str(k2.drive), str(k1.drive == node.ally), str(hm.actor.controller)], k2.drive == null and k1.drive == node.ally and hm.actor.controller == null and node.ally.actor.controller == k1)
	node._command(k1, 2, "", Actor.game_s())
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func profession(t) -> void:
	## --demotest=profession (bridge, profession_wire.gd; protocol notes report #7): a Ranger picks Mesmer as live's tick at 783 s shows it:
	## the three Mesmer skills on slots 2-4 leave (0xD9 slot 0, 0xDE skill), 0xB6 [agent, 32], 0xB7 [agent, 2, 5, 0], 0xA6 [agent, 2, 5],
	## 0xDB (bits of the unlocked skills), then 0xDC and 0xD9 give the three back. A pick of the primary is refused; Warrior takes the bar's
	## Mesmer skills away for good (nothing comes back).
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	node.fake_ready()
	while node.ally.stage < 1:
		await t.get_tree().create_timer(0.05).timeout
	var k = lk(node)
	var st = k.e.state
	var pl = k.e.agent
	st.look.profession = 2
	st.secondary = 0
	st.secondaries = []
	st.learned = [394, 446]
	pl.bar = [0, 0, 31, 40, 76, 0, 0, 0]
	var from := log.size()
	var did: bool = node.profession.pick(k, 5, Actor.game_s())
	var tick: Array = log.slice(from)
	var heads: Array = tick.map(func(e): return e[0])
	var live := [0xD9, 0xDE, 0xD9, 0xDE, 0xD9, 0xDE, 0xB6, 0xB7, 0xA6, 0xDB, 0xDC, 0xD9, 0xDC, 0xD9, 0xDC, 0xD9]
	ok("a Ranger takes Mesmer: protocol notes's 16 messages in its order (%s)" % str(heads.map(func(h): return "0x%X" % h)), did and heads == live)
	var f := func(h: int) -> Array: return tick.filter(func(e): return e[0] == h)
	var pid := int(k.e.wire_agent)
	ok("the three Mesmer skills are emptied from slots 2-4 (0xD9 [agent, slot, 0, 0], 0xDE 31, 40, 76)",
		f.call(0xD9).slice(0, 3).map(func(e): return [e[1].decode_u32(2), e[1].decode_u8(6), e[1].decode_u16(7)]) == [[pid, 2, 0], [pid, 3, 0], [pid, 4, 0]]
		and f.call(0xDE).map(func(e): return e[1].decode_u16(2)) == [31, 40, 76])
	var b6: PackedByteArray = f.call(0xB6)[0][1]
	var b7: PackedByteArray = f.call(0xB7)[0][1]
	var a6: PackedByteArray = f.call(0xA6)[0][1]
	ok("0xB6 [agent, 32], 0xB7 [agent, 2, 5, 0], 0xA6 [agent, 2, 5] as live's",
		b6.decode_u32(2) == pid and b6.decode_u32(6) == 32 and b7.decode_u32(2) == pid and b7.decode_u8(6) == 2 and b7.decode_u8(7) == 5 and b7.decode_u8(8) == 0
		and a6.decode_u32(2) == pid and a6.decode_u8(6) == 2 and a6.decode_u8(7) == 5)
	var db: PackedByteArray = f.call(0xDB)[0][1]
	ok("0xDB: 14 words, bit 394 (word 12: 1024) and bit 446 (word 13: 1073741824), the rest 0, as live's",
		db.decode_u32(2) == 14 and db.decode_u32(6 + 4 * 12) == 1024 and db.decode_u32(6 + 4 * 13) == 1073741824 and range(14).all(func(i): return i >= 12 or db.decode_u32(6 + 4 * i) == 0))
	ok("0xDC [skill, 1] then 0xD9 [agent, slot, skill, 0] for 31, 40, 76 on slots 2-4; the engine's bar keeps them (%s)" % str(pl.bar),
		f.call(0xDC).map(func(e): return [e[1].decode_u16(2), e[1].decode_u32(4)]) == [[31, 1], [40, 1], [76, 1]]
		and f.call(0xD9).slice(3).map(func(e): return [e[1].decode_u8(6), e[1].decode_u16(7)]) == [[2, 31], [3, 40], [4, 76]] and pl.bar == [0, 0, 31, 40, 76, 0, 0, 0])
	ok("the engine took it: secondary 5 (unlocked: %s)" % str(st.secondaries), int(st.secondary) == 5 and st.secondaries == [5])
	from = log.size()
	ok("the primary is no secondary: refused, nothing sent", not node.profession.pick(k, 2, Actor.game_s()) and log.size() == from and int(st.secondary) == 5)
	var back: bool = node.profession.pick(k, 1, Actor.game_s())
	var tick2: Array = log.slice(from)
	ok("Warrior instead: the three leave, 0xB6 [agent, 32 + 2] 0xB7 [agent, 2, 1, 0], none come back, the engine's bar loses them (%s)" % str(pl.bar),
		back and tick2.map(func(e): return e[0]) == [0xD9, 0xDE, 0xD9, 0xDE, 0xD9, 0xDE, 0xB6, 0xB7, 0xA6, 0xDB] and tick2[6][1].decode_u32(6) == 34 and tick2[7][1].decode_u8(7) == 1
		and pl.bar == [0, 0, 0, 0, 0, 0, 0, 0])
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func marks(t) -> void:
	## --demotest=marks (milestone): the quest markers survive a hop (the scene leaves for another zone: Game.zone changes first) and are gone at a session end
	## (the scene leaves in the zone it loaded), so a second login in the same process starts with none (milestone review, note 1).
	var br = t.m.get_node("Bridge")
	br.listen(false)
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: pass
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var n0: int = br.quests.marks.size()
	ok("the held quests set markers at ready (%d)" % n0, n0 >= 3)
	var z0: String = Game.zone
	Game.zone = "__hop"
	br._exit_tree()
	Game.zone = z0
	ok("a hop keeps them (%d)" % br.quests.marks.size(), br.quests.marks.size() == n0)
	br._exit_tree()
	ok("a session end clears them (%d)" % br.quests.marks.size(), br.quests.marks.is_empty())
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func energy(t) -> void:
	## --demotest=energy (milestone, rh2's frames: the client's energy bar fell 5 a Frenzy and never recovered): a load tells the client its max energy and its regen as
	## live does (log 7: 0x9F 41, 0xA2 43, 0x9F 42 before the player's 0x20: 3 pips and 25 -> 0.0396), from the engine's values; the notes read before the kit and the worn armor
	## (25 and 3 here, 20 and 2 after the kit), so _progress sends the corrected pair once they differ. What the client ends with is the engine's, and the regen is there.
	var node = t.m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	lk(node).note_at = 0.0
	for _f in 2:  # the notes go out while no 0x90 has come: before fake_ready
		await t.get_tree().physics_frame
	node.fake_ready(1)
	while node.ally.stage < 1:
		await t.get_tree().create_timer(0.05).timeout
	await t.get_tree().create_timer(2.0).timeout
	var k = lk(node)
	var p = k.e.agent
	var pid := int(k.e.wire_agent)
	var heads: Array = log.filter(func(e): return (e[0] == 0x9C or (e[0] in [0x9F, 0xA2] and e[1].decode_u32(2) in [41, 42, 43] and e[1].decode_u32(6) in [0, pid]))).map(func(e): return [e[0], e[1].decode_u32(2)])
	var load := heads.slice(0, 4)
	ok("the load's notes carry the regen after the max energy, before the morale (the relay sends them live's order): 0x9F 42, 0x9F 41, 0xA2 43, 0x9C (%s)" % str(load.map(func(x): return "0x%X/%d" % [x[0], x[1]])), load.size() == 4 and load[1] == [0x9F, 41] and load[2] == [0xA2, 43] and load[3][0] == 0x9C)
	var mx := -1
	var rg := -1.0
	for e in log:  # what the client ends with: the last of the notes (agent 0, the load) and the player's own after it
		if e[0] == 0x9F and e[1].decode_u32(2) == 41 and e[1].decode_u32(6) in [0, pid]:
			mx = e[1].decode_u32(10)
		if e[0] == 0xA2 and e[1].decode_u32(2) == 43 and e[1].decode_u32(6) in [0, pid]:
			rg = e[1].decode_float(10)
	var want: float = float(p.energy_pips) * 0.33 / maxf(1.0, float(p.max_energy))
	ok("the client ends with the engine's max energy (%d, engine %d) and regen (%.4f, engine %.4f: %d pips of %d)" % [mx, int(p.max_energy), rg, want, int(p.energy_pips), int(p.max_energy)], mx == int(p.max_energy) and absf(rg - want) < 0.0005 and rg > 0.0)
	var m := log.size()  # milestone: the player falls and is up again at the start (the restart): live sends the regen again right after the 0xF1 0 (log 5 at 109.5 s, log 7 at 624.7 s)
	node._restart(k, Actor.game_s())
	var res := log.slice(m)
	var i_up := -1
	var i_rg := -1
	var n_rg := 0
	for i in res.size():
		var e: Array = res[i]
		if e[0] == 0xF1 and e[1].decode_u32(2) == pid and e[1].decode_u32(6) == 0:
			i_up = i
		if e[0] == 0xA2 and e[1].decode_u32(2) == 43 and e[1].decode_u32(6) == pid:
			n_rg += 1
			i_rg = i
	ok("the respawn tells the client its regen again, right after the 0xF1 0 (0xF1 at %d, 0xA2 43 at %d, %d sent, %.4f)" % [i_up, i_rg, n_rg, res[i_rg][1].decode_float(10) if i_rg >= 0 else -1.0],
		i_up >= 0 and n_rg == 1 and i_rg > i_up and absf(res[i_rg][1].decode_float(10) - want) < 0.0005)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func trainer(t) -> void:
	## --demotest=trainer (bridge, trainer_wire.gd; decision 13): the trainer npc stands by the start in stage 1 (0x56, 0x20), the client's 0x39 on it
	## opens the box of the professions but the primary's once the player is by it, a pick is the milestone path (0xB7 [agent, 1, 5, 0]), the second
	## talk says the choice is made and a second pick changes nothing, and a new run offers it again.
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	node.cfg.trainer.zones = [Game.zone]  # the row is off for the demo (zones []): this test puts her in its own zone, before the first player's _go spawns her
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	node.fake_ready(1)
	while node.ally.stage < 1:
		await t.get_tree().create_timer(0.05).timeout
	var k = lk(node)
	var st = k.e.state
	var pl = k.e.agent
	var tr = node.trainer
	var tid: int = tr.id
	var npc := int(node.cfg.trainer.npc)
	var seen := log.filter(func(e): return e[0] == 0x20 and e[1].decode_u32(2) == tid)
	ok("the trainer (agent %d) is in the world: its body (0x56 for npc %d) and one 0x20 with that npc" % [tid, npc],
		tid >= 0 and seen.size() == 1 and seen[0][1].decode_u32(6) == (0x20000000 | npc) and not log.filter(func(e): return e[0] == 0x56 and e[1].decode_u32(2) == npc).is_empty())
	var talk := func() -> void:
		var b := PackedByteArray()
		b.resize(7)
		b.encode_u16(0, 0x39)
		b.encode_u32(2, tid)
		node._datagram(tg(b), Actor.game_s())
	var pick := func(id: int) -> void:
		var b := PackedByteArray()
		b.resize(6)
		b.encode_u16(0, 0x3B)
		b.encode_u32(2, id)
		node._datagram(tg(b), Actor.game_s())
	var boxes := func(from: int) -> Array:  # [body text id, [button ids]] of the box opened since from
		var sl := log.slice(from)
		return [sl.filter(func(e): return e[0] == 0x80).size(), sl.filter(func(e): return e[0] == 0x7E).map(func(e): return e[1].decode_u32(e[1].size() - 14))]
	var spot := func(d: float) -> void:
		var w: Vector3 = Game.to_world(tr.at.x + d, tr.at.y, 0.0)
		w.y = pl.global_position.y
		pl.global_position = w
	spot.call(5000.0)
	var f0 := log.size()
	talk.call()
	await t.get_tree().create_timer(0.6).timeout
	ok("a double click from far away opens no box yet (%d bodies)" % boxes.call(f0)[0], boxes.call(f0)[0] == 0)
	var mv := PackedByteArray()  # a move (0x28, a stop) cancels the click still walking up: walking up to it afterwards opens nothing
	mv.resize(2)
	mv.encode_u16(0, 0x28)
	node._datagram(tg(mv), Actor.game_s())
	spot.call(100.0)
	node._datagram(tg(mv), Actor.game_s())  # stopped here: the engine walks no more to where it stood
	await t.get_tree().create_timer(0.6).timeout
	ok("a move cancelled the far click: by the trainer afterwards, no box (%d bodies)" % boxes.call(f0)[0], boxes.call(f0)[0] == 0)
	talk.call()
	await t.get_tree().create_timer(0.6).timeout
	var bx: Array = boxes.call(f0)
	var base := int(node.cfg.trainer.base)
	ok("by it, the client's walk arrived: one box, Mesmer's 5 among the five professions but the Warrior's own, and Close (%s)" % str(bx),
		bx[0] == 1 and bx[1] == [base + 2, base + 3, base + 4, base + 5, base + 6, 1])
	f0 = log.size()
	pick.call(base + 5)
	await t.get_tree().create_timer(0.3).timeout
	var tick := log.slice(f0)
	var b7 := tick.filter(func(e): return e[0] == 0xB7)
	ok("the pick of Mesmer is milestone's: 0xB7 [agent, 1, 5, 0], secondary 5, this run's choice made (%d sent)" % b7.size(),
		b7.size() == 1 and b7[0][1].decode_u8(6) == 1 and b7[0][1].decode_u8(7) == 5 and int(st.secondary) == 5 and st.trained)
	f0 = log.size()
	talk.call()
	await t.get_tree().create_timer(0.3).timeout
	bx = boxes.call(f0)
	ok("the second talk says the choice is made: one box, Close alone (%s)" % str(bx), bx[0] == 1 and bx[1] == [1])
	f0 = log.size()
	pick.call(base + 3)
	await t.get_tree().create_timer(0.3).timeout
	ok("a second pick (Monk) is refused: nothing sent, the secondary stays 5", log.slice(f0).filter(func(e): return e[0] in [0xB6, 0xB7, 0xA6]).is_empty() and int(st.secondary) == 5)
	node._next_loop(Actor.game_s())
	await t.get_tree().create_timer(1.0).timeout
	ok("the loop took the secondary away: none now (was 5)", int(st.secondary) == 0)
	f0 = log.size()
	talk.call()
	await t.get_tree().create_timer(0.3).timeout
	bx = boxes.call(f0)
	ok("a new run offers it again (%s)" % str(bx), not st.trained and bx[0] == 1 and bx[1].size() == 6)
	var dest := func(x: float, y: float) -> void:  # a destination (0x3E): the point the client walks to
		var d := PackedByteArray()
		d.resize(14)
		d.encode_u16(0, 0x3E)
		d.encode_float(2, x)
		d.encode_float(6, y)
		node._datagram(tg(d), Actor.game_s())
	spot.call(5000.0)
	f0 = log.size()
	talk.call()
	dest.call(tr.at.x + 50.0, tr.at.y)  # the client's own walk up to the trainer: the click stands
	spot.call(100.0)
	await t.get_tree().create_timer(0.6).timeout
	ok("a destination by the trainer keeps the far click: arriving opens the box (%d)" % boxes.call(f0)[0], boxes.call(f0)[0] == 1)
	spot.call(5000.0)
	f0 = log.size()
	talk.call()
	dest.call(tr.at.x + 4000.0, tr.at.y)  # a destination away from it: the click is dropped
	spot.call(100.0)
	await t.get_tree().create_timer(0.6).timeout
	ok("a destination away from the trainer cancels it: arriving opens nothing (%d)" % boxes.call(f0)[0], boxes.call(f0)[0] == 0)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func _uniq_count(a: Array) -> int:
	var d := {}
	for x in a:
		d[x] = true
	return d.size()


func quest1(t) -> void:
	## --demotest=quest1 (modules foes, bridge, chests; quest-log Step A): a held quest goes to its player's quest log as protocol notes-6's accept,
	## 0x49 [wire id, marker, plane, map, log_state, three strings, map] then 0x4C x2 [wire id, ...]: each held one at ready, a new one at accept.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var qn = t.m.get_children().filter(func(c): return c.get_script() == preload("res://quest.gd"))[0]
	var me := int(Players.local().wire_player)
	var held: Array = qn.quests.filter(func(q): return q.has("wire_id") and qn.state(q).state == "active")
	var adds := func(id: int) -> Array:  # [the 0x49's index, then its 0x4Cs'] for a wire id
		var at := []
		for i in log.size():
			if log[i][0] in [0x49, 0x4C] and log[i][1].decode_u32(2) == id:
				at.append(i)
		return at
	var tag := func(i: int) -> int: return log[i][1].decode_u16(log[i][1].size() - 6)
	ok("%d held quests with a wire id (the chests' three tasks)" % held.size(), held.size() == 3)
	var map := int(t.m._maps[Game.zone].ref_map_id)
	var ls := int(br.cfg.get("quest_wire", {}).get("log_state", -1))  # (the default: the old code red by value)
	var good := true
	for q in held:
		var at: Array = adds.call(int(q.wire_id))
		if at.size() != 3 or log[at[0]][0] != 0x49 or log[at[1]][0] != 0x4C or log[at[2]][0] != 0x4C or not at.all(func(i): return tag.call(i) == me):
			good = false
			continue
		var b: PackedByteArray = log[at[0]][1]
		good = good and b.decode_u16(16) == map and b.decode_u32(18) == ls and b.decode_u16(b.size() - 8) == map
		good = good and [22, 42, 62].all(func(o): return b.decode_u32(o) > 0 and b.decode_u32(o) < 8)  # F14 at the relay: each short string's length under 8 (q1 try 2: 8 is dropped)
		var d: PackedByteArray = log[at[1]][1]
		good = good and [6, 266].all(func(o): return d.decode_u32(o) > 0 and d.decode_u32(o) < 128)  # F14: the 0x4C strings' lengths under 128
	ok("each went out at ready as 0x49 then 0x4C x2, to the player alone (tag %d), its map %d and log_state %d" % [me, map, ls], good and not held.is_empty())
	if held.is_empty():
		return  # (red already: no accept to try)
	var q0: Dictionary = held[0]
	qn.state(q0).state = "none"
	qn._offer = q0
	var before: int = adds.call(int(q0.wire_id)).size()
	qn.accept()
	var name_of := func(i: int) -> String:  # the 0x49's name literal (the second string_16[8]): 0x108, 0x107, characters, 1
		var w := ""
		for k in range(2, 8):
			var c: int = log[i][1].decode_u16(46 + 2 * k)
			if c <= 1:
				break
			w += char(c)
		return w
	ok("milestone: each 0x49 banner is the row's own short name (%s), not the label cut at 4" % str(held.map(func(q): return name_of.call(adds.call(int(q.wire_id))[0])).map(str)),
		not held.is_empty() and held.all(func(q): return q.has("banner") and name_of.call(adds.call(int(q.wire_id))[0]) == String(q.banner)))
	var banners: Array = held.map(func(q): return String(q.banner))
	ok("milestone: and they read differently, each a whole 4-letter word (no digits)", banners.size() == 1 or (banners.size() == _uniq_count(banners) and banners.all(func(w): return w.length() == 4 and RegEx.create_from_string("^[A-Za-z]+$").search(w) != null)))
	ok("an accept after ready sends its 0x49 + 0x4C x2 again", adds.call(int(q0.wire_id)).size() == before + 3)
	ok("a full 128 field stays under F14 (length %d, under 128: one more is dropped)" % br._literal("x".repeat(200), 128)[0], br._literal("x".repeat(200), 128)[0] == 127)
	ok("no quest message to the world (tag 0)", range(log.size()).all(func(i): return not log[i][0] in [0x49, 0x4C] or tag.call(i) != 0))
	# milestone (protocol notes #8): an objective step's 0x54, 0x4C, 0x51; a later load's 0x50 per held quest, the tracked one's 0x54, 0x4C, 0x51, 0x53 + 0x4C x2
	var hs := func(from: int) -> Array: return log.slice(from).map(func(e): return e[0])
	var q1: Dictionary = held[1]
	q1.objectives.append(q1.objectives[0].duplicate())  # the chests' tasks have one objective: a second, so a step is taken
	var mark := log.size()
	qn._advance(q1)
	ok("an objective step: 0x54, 0x4C, 0x51 (%s), the 0x51 on map %d" % [str(hs.call(mark).map(func(h): return "%X" % h)), map],
		hs.call(mark) == [0x54, 0x4C, 0x51] and log.back()[1].decode_u16(16) == map and range(mark, log.size()).all(func(i): return tag.call(i) == me))
	mark = log.size()
	br.quests.sync(lk(br), Actor.game_s())
	var got: Array = hs.call(mark)
	var l50: Array = log.slice(mark).filter(func(e): return e[0] == 0x50)
	ok("a later load: 0x50 per held quest (%d), no 0x49, the tracked quest's 0x54 0x4C 0x51, 0x53 + 0x4C x2 per marker here (%s)" % [l50.size(), str(got.map(func(h): return "%X" % h))],
		l50.size() == held.size() and not got.has(0x49) and got.slice(held.size(), held.size() + 3) == [0x54, 0x4C, 0x51] and got.count(0x53) == held.size()
		and l50.all(func(e): return [10, 30, 50].all(func(o): return e[1].decode_u32(o) > 0 and e[1].decode_u32(o) < 8) and e[1].decode_u32(6) == ls))


func quest2(t) -> void:
	## --demotest=quest2 (modules foes, bridge, chests; quest-log Step B): a held quest's last objective leaves it owed, the done box's one button
	## is REWARD (kind 23, id 0x800000 | wire id << 8 | 07, protocol notes); its pick pays and sends protocol notes's tick: 0x4D, 0x4C, 0x52, 0x52, 0x4A last.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var qn = t.m.get_children().filter(func(c): return c.get_script() == preload("res://quest.gd"))[0]
	var me := int(Players.local().wire_player)
	var q: Dictionary = qn.quests.filter(func(r): return r.has("wire_id") and qn.state(r).state == "active")[0]
	var xp := int(Game.me.xp)
	var mark := log.size()
	qn.state(q).step = q.objectives.size() - 1
	qn._say(qn._advance(q))  # the last objective done
	await t.get_tree().create_timer(0.5).timeout
	var pay := 0x800000 | int(q.wire_id) << 8 | 7
	var bt: Array = log.slice(mark).filter(func(e): return e[0] == 0x7E)
	ok("the last objective leaves %s owed (state %s), no xp yet" % [q.id, qn.state(q).state], qn.state(q).state == "turn_in" and int(Game.me.xp) == xp)
	ok("the done box's one button is REWARD: kind 23, id 0x%X" % pay, bt.size() == 1 and bt[0][1].decode_u8(2) == 23 and bt[0][1].decode_u32(263) == pay)
	mark = log.size()
	lk(br).is_ready = false  # a relog or hop: a new ready (_go, sync) while the quest is owed
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var again: Array = log.slice(mark).filter(func(e): return (e[0] in [0x49, 0x50] and e[1].decode_u32(2) == int(q.wire_id)) or e[0] == 0x7E)  # (the two still active come again too; milestone: a load's 0x50)
	ok("a new ready while owed: its log entry (0x49, or milestone's 0x50) and the REWARD box again (notes 06:38Z: the box was lost)", again.size() == 2 and again[0][0] in [0x49, 0x50] and again[0][1].decode_u32(2) == int(q.wire_id) and again[1][0] == 0x7E and again[1][1].decode_u32(263) == pay)
	mark = log.size()
	xp = int(Game.me.xp)  # (the old code paid at the last objective: the pick must pay)
	br._datagram(tg(dg(0x3B, [["u", pay]])), Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	var qs: Array = log.slice(mark).filter(func(e): return e[0] in [0x4A, 0x4C, 0x4D, 0x52] and e[1].decode_u32(2) == int(q.wire_id))
	ok("the pick pays: %s done, +%d xp" % [q.id, int(Game.me.xp) - xp], qn.state(q).state == "done" and int(Game.me.xp) > xp)
	ok("its tick as protocol notes's: 0x4D, 0x4C, 0x52, 0x52, 0x4A (%s)" % str(qs.map(func(e): return "%X" % e[0])), qs.map(func(e): return e[0]) == [0x4D, 0x4C, 0x52, 0x52, 0x4A])
	ok("each to the player alone (tag %d)" % me, not qs.is_empty() and qs.all(func(e): return e[1].decode_u16(e[1].size() - 6) == me))


func tomes(t) -> void:
	## --demotest=tomes (modules foes, bridge, chests; tomes): the chests task's REWARD pick pays, then opens the tome's capture dialog (spec: its cards
	## drawn from the pool); its OK (0x5B) on a card learns that skill into the next empty slot by protocol notes's tick:
	## 0xDC [skill, 1], 0xD9 [agent, slot, skill, 0], 0x1C [skill, 0], each to the player alone.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var qn = t.m.get_children().filter(func(c): return c.get_script() == preload("res://quest.gd"))[0]
	var me := int(Players.local().wire_player)
	br.cfg.tome["pool"] = "all"
	br.cfg.tome["from_ledger"] = false  # the pick's mechanism is tested on the whole pool; the ledger is demoledger's
	# the pick's mechanism and decision 9's pool (every non-elite skill) are tested on the full pool; the demo's is the engine's built skills (tomerows)
	var q: Dictionary = qn.quests.filter(func(r): return r.id == "open_chests")[0]
	q.rewards["tome"] = true  # milestone: the demo's row has no tome reward (the chest and the boss rows carry them); the REWARD path to a tome stays under test here
	qn.state(q).step = q.objectives.size() - 1
	qn._say(qn._advance(q))  # the last chest opened: owed
	await t.get_tree().create_timer(0.5).timeout
	var at: int = br.tomes.slot(lk(br))
	var mark := log.size()
	br._datagram(tg(dg(0x3B, [["u", 0x800000 | int(q.wire_id) << 8 | 7]])), Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	var cards: Array = cards_sent(log, mark)
	var shown: int = int(cards[0]) if not cards.is_empty() else 0
	ok("the REWARD pick pays and opens the tome's dialog: cards %s, the first %d picked" % [str(cards), shown], qn.state(q).state == "done" and cards.size() == 3 and shown > 0)
	mark = log.size()
	br._datagram(tg(dg(0x5B, [["u", shown]])), Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	var tick: Array = log.slice(mark).filter(func(e): return e[0] in [0xDC, 0xD9, 0x1C])
	var sk: int = tick[0][1].decode_u16(2) if not tick.is_empty() else -1
	ok("the pick's tick as protocol notes's: 0xDC, 0xD9, 0x1C (%s)" % str(tick.map(func(e): return "%X" % e[0])), tick.map(func(e): return e[0]) == [0xDC, 0xD9, 0x1C])
	ok("skill %d, the card picked, count 1, into slot %d (the next empty), notice 0" % [sk, at], tick.size() == 3 and sk == shown and tick[0][1].decode_u32(4) == 1 and tick[1][1].decode_u8(6) == at and tick[1][1].decode_u16(7) == sk and tick[2][1].decode_u16(2) == sk and tick[2][1].decode_u8(4) == 0)
	var tab: Dictionary = Content._ref("skills")
	var of: Array = br.tomes._pool(lk(br)) + [sk]
	ok("decision 9: skill %d from every non-elite skill of her attributes, any campaign (%d in the pool, %d past the first campaign's ids), no elite or PvP copy" % [sk, of.size(), of.filter(func(i): return i > 1000).size()],
		of.filter(func(i): return i > 1000).size() > 0 and of.all(func(i): return not "elite" in tab[str(i)].special and int(tab[str(i)].raw_bits.get("16", 0)) & 0x400000 == 0))
	ok("the engine's bar holds it (cast.gd finds the press)", at >= 0 and int(t.m._player.bar[at]) == sk)
	ok("each to the player alone (tag %d)" % me, not tick.is_empty() and tick.all(func(e): return e[1].decode_u16(e[1].size() - 6) == me))
	var st = lk(br).e.state
	ok("the skill is learned (an outpost's set_slot takes it), no tome owed now (%d)" % int(st.tomes_owed), st.learned.has(sk) and int(st.tomes_owed) == 0)
	mark = log.size()
	br._datagram(tg(dg(0x5B, [["u", shown]])), Actor.game_s())  # the same pick again: a double click or a replay
	await t.get_tree().create_timer(0.5).timeout
	ok("the same pick again learns nothing (none owed)", log.slice(mark).filter(func(e): return e[0] in [0xDC, 0xD9, 0x1C]).is_empty())
	var p = t.m._player
	p.kit_bar = p.kit_bar.slice(0, 3)  # the kits: 3 skills (notes' row), so the first tome fills slot 3 (shown 4)
	br.tomes.give(lk(br), Actor.game_s())  # a tome owed into the loop
	mark = log.size()
	br._next_loop(Actor.game_s())  # closes the box, _kit resets the bar to the kit
	await t.get_tree().create_timer(0.5).timeout
	var owed_q: Array = qn.quests.filter(func(r): return qn.state(r).state == "turn_in")
	ok("a REWARD owed after the loop comes first: no tome dialog yet (%d owed)" % owed_q.size(), owed_q.is_empty() or cards_sent(log, mark).is_empty())
	for r in owed_q:  # its pick, then the tome box (coordinator 17:29Z: no box hides another)
		mark = log.size()
		br._datagram(tg(dg(0x3B, [["u", 0x800000 | int(r.wire_id) << 8 | 7]])), Actor.game_s())
		await t.get_tree().create_timer(0.5).timeout
	var again: Array = cards_sent(log, mark)
	ok("an owed tome's dialog again after the loop (cards %s, owed %d)" % [str(again), int(st.tomes_owed)], not again.is_empty() and int(st.tomes_owed) >= 1)
	var owed_before := int(st.tomes_owed)
	mark = log.size()
	br._datagram(tg(dg(0x5B, [["u", int(again[0]) if not again.is_empty() else 0]])), Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	tick = log.slice(mark).filter(func(e): return e[0] == 0xD9)
	ok("with a 3-skill bar the tome's skill lands in slot 3 (shown 4), one tome spent (owed %d)" % int(st.tomes_owed), tick.size() == 1 and tick[0][1].decode_u8(6) == 3 and int(st.tomes_owed) == owed_before - 1)  # the test's own tome reward on the open-3-chests quest (the demo row has none): one per owed quest
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func tail(t) -> void:
	## --demotest=tail (modules foes, heroes, bridge, chests, devmenu; rev-tail-scenario): the TEST ONLY row tail_test's start state. 2 of the task's
	## 3 chests credited open, she just past the shut chest nearest the boss (the boss beyond it), her client body snapped there (0x2C), her party beside her.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var row: Array = Content.data("scenarios").filter(func(r): return r.id == "tail_test")
	ok("the row is a test row: tail_test, map 146, its note starts TEST ONLY", row.size() == 1 and int(row[0].map) == 146 and String(row[0].note).begins_with("TEST ONLY"))
	var dev = t.m.get_children().filter(func(c): return c.get_script() == preload("res://modules/devmenu/dev.gd"))[0]
	var node = t.m.get_node("Chests")
	var qn = t.m.get_children().filter(func(c): return c.get_script() == preload("res://quest.gd"))[0]
	var q: Array = qn.quests.filter(func(r): return r.id == "open_chests")
	var pl = t.m._player
	ok("the scenario runs with no failed step", await dev.scenario("tail_test") == 0)
	await t.get_tree().create_timer(0.3).timeout
	var boss: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.has_meta("boss") and a.alive())
	var shut: Array = node.chests.filter(func(c): return not c.open and not c.locked)  # a locked one needs a key (gauntlet): not the tail's
	ok("2 chests open, %d unlocked shut" % shut.size(), node.chests.filter(func(c): return c.open).size() == 2)
	var st: Dictionary = qn.state(q[0]) if q.size() == 1 else {}
	ok("the task counts them: open_chests %s, %s of 3" % [st.get("state"), st.get("count")], st.get("state") == "active" and int(st.get("count", -1)) == 2)
	var b: Vector3 = (boss[0]._home if boss[0]._home != Vector3.ZERO else boss[0].global_position) if not boss.is_empty() else Vector3.INF  # its spot (it patrols)
	shut.sort_custom(func(x, y): return x.at.distance_to(b) < y.at.distance_to(b))
	var c3: Vector3 = shut[0].at if not shut.is_empty() else Vector3.INF
	ok("she is beside the shut chest nearest the boss (%.1f m), the boss's spot beyond it (%.0f m from her, %.0f m from the chest)" % [pl.global_position.distance_to(c3), pl.global_position.distance_to(b), c3.distance_to(b)],
		pl.global_position.distance_to(c3) <= 6.0 and pl.global_position.distance_to(b) > c3.distance_to(b))
	var at: Vector2 = Game.to_ref(pl.global_position)
	var snap: Array = log.filter(func(m): return m[0] == 0x2C and m[1].decode_u32(2) == int(Players.local().wire_agent))
	ok("her client body snaps there: 0x2C [her agent, %s]" % str(at), snap.size() == 1 and Vector2(snap[0][1].decode_float(6), snap[0][1].decode_float(10)).distance_to(at) < 1.0)
	var mates: Array = br.party.filter(func(m): return is_instance_valid(m.actor))
	ok("her party (%d) stands beside her" % mates.size(), not mates.is_empty() and mates.all(func(m): return m.actor.global_position.distance_to(pl.global_position) <= 6.0))
	var cn: int = node.chests.find(shut[0]) if not shut.is_empty() else -1  # milestone: the scenario opens its two chests the game's way, so the stage's first (chest 1) already holds the tome at setup; the third completes the task and holds no second one
	var owed0 := int(lk(br).e.state.tomes_owed)
	var opened: bool = node.open(cn, Players.local())
	ok("one tome for the stage, from the scenario's first chest: owed %d at setup, %d after the third chest; the task %s" % [owed0, int(lk(br).e.state.tomes_owed), qn.state(q[0]).state], opened and owed0 == 1 and int(lk(br).e.state.tomes_owed) == 1 and qn.state(q[0]).state == "turn_in")
	ok("no message broke a crash rule (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func bosstome(t) -> void:
	## --demotest=bosstome (modules foes, heroes, bridge, chests, devmenu; milestone): the TEST ONLY row boss_tome_capture's start. God on, no chest open, Signet of Capture in slot 4,
	## she beside the live boss, targeting it; the row kills it by her hand: it is dead, she is not, and its tome is owed (the box claim waits for milestone).
	var r: Array = await _proof(t, "boss_tome_capture", 146)
	var br = r[0]
	var log: Array = r[1]
	var dev = r[2]
	var pl = t.m._player
	var boss: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.has_meta("boss") and a.alive())
	ok("a live boss to begin with (%d)" % boss.size(), boss.size() == 1)
	var owed0 := int(lk(br).e.state.tomes_owed)
	var elite0 := int(lk(br).e.state.elite_owed)
	var m := log.size()
	ok("the scenario runs with no failed step", await dev.scenario("boss_tome_capture") == 0)
	await t.get_tree().create_timer(0.5).timeout
	ok("the boss is dead and she is alive (god %s)" % str(Game.god), not boss.is_empty() and not boss[0].alive() and not pl.get("_dead") and Game.god)
	ok("Signet of Capture (3) is in slot 4 of her bar %s, learned" % str(pl.bar.slice(0, 5)), pl.bar.size() > 3 and pl.bar[3] == 3 and lk(br).e.state.learned.has(3))
	ok("B13: no chest was opened and the boss owes one elite tome and the stage-end regular tome: regular owed %d -> %d, elite owed %d -> %d" % [owed0, int(lk(br).e.state.tomes_owed), elite0, int(lk(br).e.state.elite_owed)], br.get_node("../Chests").chests.all(func(c): return not c.open) and int(lk(br).e.state.tomes_owed) == owed0 + int(br.cfg.tome.stage_end) and int(lk(br).e.state.elite_owed) == elite0 + int(br.cfg.tome.get("boss_elite", 0)))
	ok("no message broke a crash rule (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func barsync(t) -> void:
	## --demotest=barsync (modules foes, heroes, bridge, chests, devmenu; milestone, --look=hero_02): every way the engine's bar changes reaches the client as a 0xD9 [agent, slot, skill, 0]
	## (0xDC first for a skill it has not heard of), once: the first chest's signet grant, a tome learn, _kit, a dev set_bar and a direct write (red on old: the last two sent nothing).
	var node = t.m.get_node("Chests")
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready(1)
	await t.get_tree().create_timer(2.0).timeout
	var k = lk(br)
	var p = k.e.agent
	var pid := int(k.e.wire_agent)
	var dev = t.m.get_children().filter(func(c): return c.get_script() == preload("res://modules/devmenu/dev.gd"))[0]
	var d9 := func(m: int, slot: int, skill: int) -> int:  # how many 0xD9 [her agent, slot, skill] since log index m
		return log.slice(m).filter(func(e): return e[0] == 0xD9 and e[1].decode_u32(2) == pid and e[1].decode_u8(6) == slot and e[1].decode_u16(7) == skill).size()
	var d9all := func(m: int) -> int: return log.slice(m).filter(func(e): return e[0] == 0xD9).size()
	ok("her bar is the kit %s" % str(p.bar.slice(0, 4)), p.bar.slice(0, 3) == [346, 1, 331])
	var m := log.size()
	while p.bar.size() < 8:
		p.bar.append(0)
	node.open(0, Players.local())  # the first chest: the tome box and the signet in her next empty slot
	await t.get_tree().create_timer(0.8).timeout
	var slot: int = p.bar.find(3)
	ok("the first chest's signet grant: one 0xD9 for slot %d (bar %s)" % [slot, str(p.bar.slice(0, 5))], slot >= 3 and d9.call(m, slot, 3) == 1)
	m = log.size()
	await t.get_tree().create_timer(0.6).timeout
	ok("the poll adds no second one (%d 0xD9 in 0.6 s idle)" % d9all.call(m), d9all.call(m) == 0)
	m = log.size()
	dev.set_stat("bar", "346,1,331,2,370")  # a dev set_bar
	await t.get_tree().create_timer(0.8).timeout
	var dc := log.slice(m).filter(func(e): return e[0] == 0xDC)
	ok("a dev set_bar reaches the client: 0xD9 slot %d = 370 (replacing the signet) once, with its 0xDC (bar %s)" % [slot, str(p.bar.slice(0, 5))], d9.call(m, slot, 370) == 1 and d9all.call(m) == 1 and dc.size() == 1)
	m = log.size()
	p.bar[6] = 371  # any direct write
	await t.get_tree().create_timer(0.8).timeout
	var order: Array = log.slice(m).filter(func(e): return e[0] == 0xDC or e[0] == 0xD9).map(func(e): return e[0])
	ok("a direct write: 0xDC then 0xD9 for slot 6 = 371, once (%s)" % str(order), d9.call(m, 6, 371) == 1 and order == [0xDC, 0xD9])
	m = log.size()
	p.bar[6] = 0
	await t.get_tree().create_timer(0.8).timeout
	ok("and its removal: 0xD9 slot 6 = 0 once", d9.call(m, 6, 0) == 1 and d9all.call(m) == 1)
	m = log.size()
	var sl: int = br.tomes.slot(k)
	br.tomes.learn(k, 370 if not p.bar.has(370) else 371, Actor.game_s())  # a tome learn
	await t.get_tree().create_timer(0.8).timeout
	ok("a tome learn into slot %d: one 0xD9 (the poll does not repeat it; %d in all)" % [sl, d9all.call(m)], d9all.call(m) == 1)
	p.bar[2] = 0  # the kit's third skill gone: _kit puts it back
	m = log.size()
	br._kit(k, Actor.game_s())
	await t.get_tree().create_timer(0.8).timeout
	ok("_kit: its slots go out once each (%d 0xD9, bar %s)" % [d9all.call(m), str(p.bar.slice(0, 4))], d9all.call(m) >= 1 and d9all.call(m) <= 8 and d9.call(m, 2, 331) == 1)
	# a second load that keeps the bar (Onward): a new Link has the OT character row's bar (kit_bar), the engine carries another
	var carried: Array = p.bar.duplicate()
	carried[3] = 356
	p.kit_bar = [346, 1, 331, 0, 0, 0, 0, 0]
	p.kit_learned = k.e.state.learned.filter(func(i): return i != 356)
	p.bar = carried
	k.based = false
	k.sent_bar = []
	k.sent_learned = []
	m = log.size()
	await t.get_tree().create_timer(0.8).timeout
	ok("after a load that keeps the bar the carried slot 3 = 356 reaches the client once, 0xDC first (%d 0xD9)" % d9all.call(m), d9.call(m, 3, 356) == 1 and d9all.call(m) == 1)
	ok("no message broke a crash rule (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func activepause(t) -> void:
	## --demotest=activepause (modules foes, heroes, bridge, chests, devmenu; milestone): the chat line /pause (the fork's 0x64, 1) pauses the instance: game time stops, the client's
	## world clock too (0x1E [0]), the box "Paused" with one button; a skill pressed in it is HELD as her order (milestone: nothing answered, a newer one replaces it and closes the old press with 0xE3),
	## a hero's skill click (0x1C) and flag (0x1A) are the hero's orders, the walk is hers; Resume (0x3B) or /pause again ends it (0x1E [1], the box closed, the time scale back) and the orders start
	## through the unpaused handlers. Old: no /pause, no box, a press in a dev pause was used at once; a press in CA's pause was refused.
	roomy()
	var r: Array = await _proof(t, "active_pause_test", 148)
	var br = r[0]
	var log: Array = r[1]
	var scale := Engine.time_scale
	var of := func(h: int, from: int) -> Array: return log.slice(from).filter(func(e): return e[0] == h)
	var m := log.size()
	br._datagram(tg(dg(0x64, [["b", 1]])), Actor.game_s())
	ok("/pause: paused, game time stopped (scale %s)" % str(Engine.time_scale), br.paused and Engine.time_scale == 0.0)
	var held: Array = of.call(0x1E, m)
	ok("the client's world clock is held: one 0x1E, delta 0 (%d sent)" % held.size(), held.size() == 1 and held[0][1].decode_u32(2) == 0)
	var idle: Array = of.call(0x9F, m).filter(func(e): return e[1].decode_u32(2) == 1)
	var ids: Array = idle.map(func(e): return e[1].decode_u32(6))
	var want: Array = br.drawn()
	ok("every drawn agent's swing is ended for the client, once: 0x9F [1, id, 0] for %s (sent %s)" % [str(want), str(ids)], ids.size() == want.size() and want.all(func(i): return ids.has(i)) and br.party.any(func(x): return x.up() and ids.has(int(x.id))))
	var who = lk(br)
	var spk: Array = of.call(0x81, m)
	ok("the box's speaker is her own agent, never the hero (%s, hero %d)" % [str(spk.map(func(e): return e[1].decode_u32(2))), int(br.ally.id)], spk.size() == 1 and spk[0][1].decode_u32(2) == int(who.e.wire_agent) and int(who.e.wire_agent) != int(br.ally.id))
	var btn: Array = of.call(0x7E, m)
	ok("the box: body 0x80, speaker 0x81, one button 0x7E (%d, %d, %d)" % [of.call(0x80, m).size(), of.call(0x81, m).size(), btn.size()], of.call(0x80, m).size() == 1 and of.call(0x81, m).size() == 1 and btn.size() == 1)
	var k := log.size()
	br._datagram(tg(dg(0x46, [["u", 1], ["u", 1], ["u", 0], ["b", 0]])), Actor.game_s())
	ok("a skill pressed in the pause is held: no answer, no 0xA0, one order (%d 0xE3, %d 0xA0, %d held)" % [of.call(0xE3, k).size(), of.call(0xA0, k).size(), who.orders.size()], of.call(0xE3, k).size() == 0 and of.call(0xA0, k).size() == 0 and who.orders.size() == 1)
	br._datagram(tg(dg(0x46, [["u", 2], ["u", 1], ["u", 0], ["b", 0]])), Actor.game_s())
	ok("a second press replaces it: the first is closed (one 0xE3), still one order (%d, %d)" % [of.call(0xE3, k).size(), who.orders.size()], of.call(0xE3, k).size() == 1 and who.orders.size() == 1)
	var hero := int(br.ally.id)
	var ai = br.ally.actor.get_node("PartyAI")
	var spot: Vector2 = br.ally._at + Vector2(40.0, 0.0)
	var selfy: Array = ai.skills.bar.filter(func(i): return int(i) > 0 and not ai.ai_tags(int(i)).filter(func(g): return g in ["self", "heal", "cure", "prot", "battery", "buff"]).is_empty() and ai.skills.ready_to(int(i)))
	var skill := int(selfy[0]) if not selfy.is_empty() else int(ai.skills.bar[0])  # a skill that needs no foe, so the forced use is visible without one (a foe-less proof row)
	var mk := func(h: int, from: int, sk: int) -> Array: return of.call(h, from).filter(func(e): return e[1].decode_u32(2) == hero and e[1].decode_u32(6) == sk and e[1].decode_u32(10) == 0)  # milestone: a hero's mark, by agent, skill and copy
	var h0 := log.size()
	br._datagram(tg(dg(0x1C, [["u", hero], ["u", skill], ["u", 0], ["u", 0]])), Actor.game_s())
	ok("milestone: a held hero skill click marks her panel: one 0xE4 [hero, skill, 0] at the hold, no 0xE3 (%d, %d)" % [mk.call(0xE4, h0, skill).size(), mk.call(0xE3, h0, skill).size()], mk.call(0xE4, h0, skill).size() == 1 and mk.call(0xE3, h0, skill).size() == 0)
	br._datagram(tg(dg(0x1C, [["u", hero], ["u", skill], ["u", 0], ["u", 0]])), Actor.game_s())
	ok("milestone: a click that replaces it takes the first mark off before it puts its own on (0xE4 %d, 0xE3 %d)" % [mk.call(0xE4, h0, skill).size(), mk.call(0xE3, h0, skill).size()], mk.call(0xE4, h0, skill).size() == 2 and mk.call(0xE3, h0, skill).size() == 1)
	br._datagram(tg(dg(0x1A, [["u", hero], ["f", spot.x], ["f", spot.y], ["u", 0]])), Actor.game_s())
	br._datagram(tg(dg(0x15, [["u", hero], ["u", 0]])), Actor.game_s())
	br._datagram(tg(dg(0x16, [["u", hero], ["u", 0]])), Actor.game_s())
	br._datagram(tg(dg(0x23, [["b", 0], ["u", 0]])), Actor.game_s())
	br._datagram(tg(dg(0x1B, [["f", spot.x], ["f", spot.y], ["u", 0]])), Actor.game_s())
	ok("the hero's skill click, behaviour, lock and flag and the party's call and flag are each an order in their own slot: a lock or a flag never evicts the click (%d held, %s, none echoed: %d 0x66)" % [who.orders.size(), str(who.orders.keys()), of.call(0x66, k).size()], who.orders.size() == 7 and who.orders.has("%d:act" % hero) and who.orders.has("%d:lock" % hero) and who.orders.has("%d:flag" % hero) and of.call(0x66, k).size() == 0 and not ai.flag)
	br._datagram(tg(dg(0x3B, [["u", 1]])), Actor.game_s())
	ok("another button's pick does not resume", br.paused)
	who.pause_box_ms = 0  # the client closed the box on a world click (the pause goes on): the click is dropped and the box comes back, once in bridge_pause_box_s
	var q := log.size()
	br._datagram(tg(dg(0x3E, [["f", 0.0], ["f", 0.0], ["u", 0]])), Actor.game_s())
	br._datagram(tg(dg(0x3E, [["f", 0.0], ["f", 0.0], ["u", 0]])), Actor.game_s())
	ok("a click in the pause brings the box back, once for two (0x80 %d, 0x81 %d, 0x7E %d)" % [of.call(0x80, q).size(), of.call(0x81, q).size(), of.call(0x7E, q).size()], br.paused and of.call(0x80, q).size() == 1 and of.call(0x7E, q).size() == 1 and who.box >= 0)
	br._datagram(tg(dg(0x46, [["u", 1], ["u", 1], ["u", 0], ["b", 0]])), Actor.game_s())  # her last order: a press (it replaced the walk: one order per member)
	var j := log.size()
	var held_forced: bool = ai.forced.is_empty()
	br._datagram(tg(dg(0x3B, [["u", int(br.cfg.pause_resume_id)]])), Actor.game_s())
	var hero_body = br.ally.actor
	ok("Resume forces the held 0x1C: nothing forced in the pause, then her skill %d is forced or already used (forced %s, recharging %s, casting %d)" % [skill, str(ai.forced.get("id", -1)), str(hero_body._recharge.has(skill)), hero_body._cast_id],
		held_forced and (int(ai.forced.get("id", -1)) == skill or hero_body._recharge.has(skill) or hero_body._cast_id == skill))
	var e4: int = mk.call(0xE4, h0, skill).size()
	var e3: int = mk.call(0xE3, h0, skill).size()
	var first_e3: int = log.slice(j).find_custom(func(e): return e[0] == 0xE3 and e[1].decode_u32(2) == hero and e[1].decode_u32(6) == skill)
	var first_e4: int = log.slice(j).find_custom(func(e): return e[0] == 0xE4 and e[1].decode_u32(2) == hero and e[1].decode_u32(6) == skill)
	ok("milestone: Resume takes the held mark off before the order starts (its 0xE3 at %d, a cast's own 0xE4 at %d), and the counts balance for the hero's skill and copy 0 (0xE4 %d, 0xE3 %d; a cast still open at the check is one 0xE4 over)" % [first_e3, first_e4, e4, e3],
		first_e3 >= 0 and (first_e4 < 0 or first_e3 < first_e4) and (e4 == e3 or e4 == e3 + 1))
	var rel: Array = of.call(0x1E, j)
	ok("Resume: the orders started through the unpaused handlers: her press answered (%d 0xE3, %d 0x9F 46), the hero's flag set and echoed (%d 0x66), nothing held" % [of.call(0xE3, j).size(), of.call(0x9F, j).filter(func(e): return e[1].decode_u32(2) == 46).size(), of.call(0x66, j).size()], who.orders.is_empty() and of.call(0x66, j).size() == 1 and ai.flag != null and of.call(0xE3, j).size() + of.call(0x9F, j).filter(func(e): return e[1].decode_u32(2) == 46).size() >= 1)
	ok("Resume: running again, scale back (%s), one 0x1E delta 1 (%d), the box closed (0x81 %d)" % [str(Engine.time_scale), rel.size(), of.call(0x81, j).size()], not br.paused and Engine.time_scale == scale and rel.size() == 1 and rel[0][1].decode_u32(2) == 1 and of.call(0x81, j).size() == 1)
	br._datagram(tg(dg(0x64, [["b", 1]])), Actor.game_s())
	var l = who
	var was: float = l.ready_at
	var was_agent := int(l.e.wire_agent)  # the fake 0x90 below names agent 0 (byte 20): put the player's back after it (PC-5's steps name him)
	l.ready_at = -1.0  # a player loading in the pause: her 0x90 (profession byte 19 = 1) is taken in, not dropped
	var ready := dg(0x90, [["b", 0]])
	ready.resize(24)
	ready[19] = 1
	br._datagram(tg(ready), Actor.game_s())
	ok("a 0x90 in a pause is taken in (ready_at %s)" % str(l.ready_at), br.paused and l.ready_at >= 0.0)
	l.ready_at = was
	l.e.wire_agent = was_agent
	br._datagram(tg(dg(0x64, [["b", 1]])), Actor.game_s())
	ok("/pause twice is a pause and a resume", not br.paused and Engine.time_scale == scale and of.call(0x1E, j).size() == 3)
	var bad: int = br.bad_in
	br._datagram(tg(dg(0x1C, [["u", hero], ["u", skill], ["u", 0], ["u", 0]])), Actor.game_s())
	br._datagram(tg(dg(0x23, [["b", 0], ["u", 0]])), Actor.game_s())
	ok("unpaused, the hero skill click (0x1C) and the call target (0x23) pass the size gate (%d dropped)" % (br.bad_in - bad), br.bad_in == bad and br.orders != null and who.orders.is_empty())
	# PC-5 (spec-gate-146.md): the switch in a pause, any member: pause, a walk order for each of three members (him, the hero, a henchman), two switches, resume: all three fire, each as the body it was given for
	Content.overrides["ally_model_wait_s"] = 1.0
	Content.overrides["ally_row_wait_s"] = 0.5
	who.e.state.gold = 200
	var hired: String = br.hire(who, 1, Actor.game_s())
	var hm = br.party.back()
	for i in 100:
		if hm.stage >= 3 and is_instance_valid(hm.actor):
			break
		await t.get_tree().create_timer(0.1).timeout
	Content.overrides.erase("ally_model_wait_s")
	Content.overrides.erase("ally_row_wait_s")
	ok("PC-5: a henchman for the switch ('%s', stage %d)" % [hired, hm.stage], hired == "" and hm != br.ally and hm.stage >= 3 and is_instance_valid(hm.actor))
	var pl = who.e.agent
	var at0: Vector2 = Game.to_ref(pl.global_position)
	var spots: Array = [at0 + Vector2(250.0, 0.0), at0 + Vector2(0.0, 250.0), at0 + Vector2(-250.0, 0.0)]
	var drive := func(nm: String) -> void: br._datagram(tg(dg(0x64, [["b", 2]]) + nm.to_lower().to_ascii_buffer()), Actor.game_s())
	var walk := func(s: Vector2) -> void: br._datagram(tg(dg(0x3E, [["f", s.x], ["f", s.y], ["u", 0]])), Actor.game_s())
	var near := func(v, s: int) -> bool: return v != null and range(3).all(func(i): return i == s or Game.to_ref(v).distance_to(spots[s]) < Game.to_ref(v).distance_to(spots[i]))  # nearest the spot it was given, of the three
	br._datagram(tg(dg(0x64, [["b", 1]])), Actor.game_s())
	walk.call(spots[0])
	var d0 := log.size()
	drive.call(String(br.ally.actor.display_name))
	ok("PC-5: /drive in the pause switches: 0x22 [hero, 1], the link drives her (ctl_id %d)" % who.ctl_id(), br.paused and who.ctl_id() == int(br.ally.id) and of.call(0x22, d0).any(func(e): return e[1].decode_u32(2) == int(br.ally.id)))
	var her_bar: Array = range(br.BAR_SLOTS).map(func(i): return int(br.ally.actor.bar[i]) if i < br.ally.actor.bar.size() else 0)
	var told: Array = range(br.BAR_SLOTS).map(func(i): return int(who.sent_bar[i]) if i < who.sent_bar.size() else 0)
	ok("PC-5: the switch in the pause gives the client her bar at once, keys 1-8 send her skills (told %s, hers %s, %d 0xD9)" % [str(told), str(her_bar), of.call(0xD9, d0).size()], told == her_bar)
	walk.call(spots[1])
	drive.call(String(hm.actor.display_name))
	ok("PC-5: a henchman is driven by name in the pause (ctl_id %d, henchman %d)" % [who.ctl_id(), int(hm.id)], br.paused and who.ctl_id() == int(hm.id) and hm.actor.controller == who)
	walk.call(spots[2])
	ok("PC-5: three orders held, keyed agent:slot (%s)" % str(who.orders.keys()), who.orders.size() == 3 and [int(who.e.wire_agent), int(br.ally.id), int(hm.id)].all(func(a): return who.orders.has("%d:act" % a)))
	var hai = hm.actor.get_node("PartyAI")
	drive.call(String(br.ally.actor.display_name))  # PC-5 FIX 1 (rev's probe): the henchman is not the one driven at the resume, his walk still fires
	br._datagram(tg(dg(0x3B, [["u", int(br.cfg.pause_resume_id)]])), Actor.game_s())
	ok("PC-5: at the resume all three fire, each as its own body: him to the first spot (target %s), the hero's flag at the second (%s), the henchman's at the third (%s); spots %s" % [str(Game.to_ref(pl._target)) if pl._target != null else "none", str(Game.to_ref(ai.flag)) if ai.flag != null else "none", str(Game.to_ref(hai.flag)) if hai.flag != null else "none", str(spots)],
		not br.paused and who.orders.is_empty() and near.call(pl._target, 0) and near.call(ai.flag, 1) and near.call(hai.flag, 2))
	ok("PC-5: the drive is the last switch's, the hero, after the resume (ctl_id %d), and the henchman's AI is his own again (controller %s)" % [who.ctl_id(), str(hm.actor.controller)], who.ctl_id() == int(br.ally.id) and hm.actor.controller == null)
	drive.call("")
	# g13: double-click hero (0x33) switches live during pause, Esc (0x28) cancels queued act with hero's 0xE3, and level 5 triggers secondary profession picker
	br._datagram(tg(dg(0x64, [["b", 1]])), Actor.game_s())
	br._datagram(tg(dg(0x33, [["u", hero]])), Actor.game_s())
	ok("g13: double-click (0x33) on hero during pause switches control live (ctl_id %d)" % who.ctl_id(), br.paused and who.ctl_id() == hero)
	var c0 := log.size()
	br._datagram(tg(dg(0x46, [["u", int(br.ally.actor.bar[0])], ["u", 7], ["u", 0], ["b", 0]])), Actor.game_s())
	br._datagram(tg(dg(0x28, [])), Actor.game_s())
	ok("g13: Esc (0x28) in pause cancels driven hero's queued skill and sends 0xE3 on hero id (%d orders)" % who.orders.size(),
		who.orders.is_empty() and of.call(0xE3, c0).any(func(e): return e[1].decode_u32(2) == hero))
	br._datagram(tg(dg(0x33, [["u", int(who.e.wire_agent)]])), Actor.game_s())
	ok("g13: double-click (0x33) on own body during pause hands control back", who.drive == null)
	br._datagram(tg(dg(0x3B, [["u", int(br.cfg.pause_resume_id)]])), Actor.game_s())
	var base := int(br.cfg.trainer.base)
	var sec_pick := 2 if int(who.e.state.look.profession) != 2 else 3
	ok("g13: below level 5, secondary pick without NPC is refused", pl.level < 5 and not br.trainer.picked(who, base + sec_pick, Actor.game_s()) and int(who.e.state.secondary) == 0)
	var l5 := log.size()
	pl.set_level(5)
	br._progress(who, Actor.game_s())
	ok("g13: reaching level 5 pops the secondary profession dialog automatically", of.call(0x80, l5).size() >= 1 and of.call(0x7E, l5).any(func(e): return e[1].decode_u32(263) == base + sec_pick))
	br._datagram(tg(dg(0x3B, [["u", base + sec_pick]])), Actor.game_s())
	ok("g13: picking from level-5 dialog sets secondary profession (%d)" % int(who.e.state.secondary), int(who.e.state.secondary) == sec_pick and who.e.state.trained)
	# opengw-dev: /knob dev <verb> is the host's dev verb (the Toolbox panel's Dev buttons send it); this run has the dev menu module
	var dev0 := log.size()
	br._datagram(tg(dg(0x64, [["b", 3]]) + "dev god true".to_ascii_buffer()), Actor.game_s())
	ok("dev: the fork's /knob dev god true frame turns god mode on with one chat line (%d)" % of.call(0x5D, dev0).size(), Game.god and of.call(0x5D, dev0).size() == 1)
	ok("dev: god off again (%s)" % br._knob(who, "dev god false"), not Game.god)
	pl.health = maxi(1, int(pl.max_health / 2))
	var dsaid: String = br._knob(who, "dev full_heal")
	ok("dev: full_heal fills the host's health (%s)" % dsaid, pl.health == pl.max_health and dsaid.begins_with("full health"))
	dsaid = br._knob(who, "dev no_such_verb")
	ok("dev: an unknown verb changes nothing and says why, naming the line that lists them (%s)" % dsaid, "no such verb" in dsaid and "/knob dev lists them" in dsaid and not "(/dev" in dsaid)
	# playtest 11-30 (milestone): god covers the party, the null answers, full_heal on a body that is down, tp_target's raw vector
	var mates: Array = pl.get_tree().get_nodes_in_group("party").filter(func(a): return a.alive())
	br._knob(who, "dev god true")
	var mhp: Array = mates.map(func(a): return a.health)
	for a in mates:
		a.take_damage(7, null)
	ok("dev: god mode holds the party's health too (%d member(s))" % mates.size(), not mates.is_empty() and range(mates.size()).all(func(i): return mates[i].health == mhp[i]))
	dsaid = br._knob(who, "dev die")
	ok("dev: die under god mode is refused in words (%s)" % dsaid, not pl.get("_dead") and "god mode" in dsaid)
	br._knob(who, "dev god false")
	for a in mates:
		a.take_damage(7, null)
	ok("dev: god off, the party takes damage again", range(mates.size()).all(func(i): return mates[i].health < mhp[i]))
	dsaid = br._knob(who, "dev die")
	ok("dev: die answers in words, no null (%s)" % dsaid, pl.get("_dead") and not "null" in dsaid and dsaid != "")
	dsaid = br._knob(who, "dev full_heal")
	ok("dev: full_heal on a body that is down heals nothing and points at revive (%s)" % dsaid, pl.get("_dead") and pl.health == 0 and "revive" in dsaid)
	dsaid = br._knob(who, "dev revive")
	ok("dev: revive gets her up and says so, no null (%s)" % dsaid, not pl.get("_dead") and pl.health > 0 and not "null" in dsaid)
	dsaid = br._knob(who, "dev condition bleeding 5")
	ok("dev: condition answers in words, no null (%s)" % dsaid, not "null" in dsaid and "bleeding" in dsaid)
	dsaid = br._knob(who, "dev condition nonesuch 5")
	ok("dev: an unknown condition is refused in words (%s)" % dsaid, "no condition nonesuch" in dsaid)
	pl.foe = null
	dsaid = br._knob(who, "dev tp_target")
	ok("dev: tp_target with no target says she stays, no raw vector (%s)" % dsaid, "you stay" in dsaid and not "(" in dsaid)
	var tfoe: Array = pl.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	if not tfoe.is_empty():
		pl.foe = tfoe[0]
		dsaid = br._knob(who, "dev tp_target")
		ok("dev: tp_target says beside your target, no raw vector (%s), and she is there" % dsaid, "beside your target" in dsaid and not "(" in dsaid and pl.global_position.distance_to(tfoe[0].global_position) < 3.0)
	dsaid = br._knob(who, "dev")
	ok("dev: bare, the verb ids in chat lines of 110 at most, no angle brackets (%d lines)" % dsaid.split("\n").size(), dsaid.begins_with("dev verbs:") and " god" in dsaid and not "<" in dsaid and Array(dsaid.split("\n")).all(func(l): return l.length() <= 110))
	var guest = load("res://modules/bridge/link.gd").new(Players.Entry.new())
	dsaid = br._knob(guest, "dev god true")
	ok("dev: another player's line runs nothing (%s)" % dsaid, not Game.god and dsaid == "/knob: only the host turns knobs")
	# playtest 11-30 (rev out-ptd3, out-ptd5): the pause's box names the body the client controls, a held press says so in chat, Esc's own stop report moves nobody, and the player's body does not walk out of its own cast while she is driven
	var chat := func(from: int) -> Array: return of.call(0x5D, from).map(func(e): return "".join(range(2, e[1].size() - 1, 2).map(func(i): return e[1].decode_u16(i)).filter(func(c): return c >= 32 and c < 127).map(func(c): return char(c))))
	var first_id := 1  # this proof row gives her no bar: a press is held by its message alone, as above
	br._datagram(tg(dg(0x64, [["b", 1]])), Actor.game_s())
	var q0 := log.size()
	br._datagram(tg(dg(0x46, [["u", first_id], ["u", 1], ["u", 0], ["b", 0]])), Actor.game_s())
	ok("pause: a held press is told in chat, one line naming the skill (%s)" % str(chat.call(q0)), chat.call(q0).size() == 1 and "ueued" in chat.call(q0)[0] and String(SkillUser.skill(first_id).name) in chat.call(q0)[0])
	var b0 := log.size()
	br._datagram(tg(dg(0x33, [["u", hero]])), Actor.game_s())
	var spk2: Array = of.call(0x81, b0).map(func(e): return e[1].decode_u32(2))
	ok("pause: the switch sends the Paused box again, spoken by the driven hero (0x81 %s, hero %d)" % [str(spk2), hero], who.ctl_id() == hero and not spk2.is_empty() and spk2[-1] == hero and who.box == hero)
	var e0 := log.size()
	var stood: Vector3 = br.ally.actor.global_position
	var stood_pl: Vector3 = pl.global_position
	var far: Vector2 = Game.to_ref(stood) + Vector2(900.0, 700.0)
	br._datagram(tg(dg(0x28, [])), Actor.game_s())
	br._datagram(tg(dg(0x47, [["f", far.x], ["f", far.y], ["u", 0]])), Actor.game_s())
	ok("pause: Esc with nothing queued for her, then the client's stop report (0x47): no order, no body moved, the player's press still held (%s)" % str(who.orders.keys()),
		who.orders.size() == 1 and who.orders.has("%d:act" % int(who.e.wire_agent)) and br.ally.actor.global_position == stood and pl.global_position == stood_pl and of.call(0x2C, e0).is_empty() and of.call(0x29, e0).is_empty())
	br._datagram(tg(dg(0x28, [])), Actor.game_s())
	br._datagram(tg(dg(0x33, [["u", int(who.e.wire_agent)]])), Actor.game_s())
	var spk3: Array = of.call(0x81, e0).map(func(e): return e[1].decode_u32(2))
	ok("pause: the switch back sends the box as his own again (0x81 %s)" % str(spk3), who.drive == null and not spk3.is_empty() and spk3[-1] == int(who.e.wire_agent))
	var x0 := log.size()
	br._datagram(tg(dg(0x28, [])), Actor.game_s())
	ok("pause: Esc takes his held press off with one chat line (%s)" % str(chat.call(x0)), who.orders.is_empty() and chat.call(x0).size() == 1)
	br._datagram(tg(dg(0x3B, [["u", int(br.cfg.pause_resume_id)]])), Actor.game_s())
	br._datagram(tg(dg(0x33, [["u", hero]])), Actor.game_s())
	Game.god = true
	for e in br.agents.values():  # no foe for the stand-in to fight: the walk to her is what is tested
		if is_instance_valid(e.actor) and e.actor.alive():
			e.actor.global_position += Vector3(4000.0, 0.0, 4000.0) * Game.SCALE
	br.ally.actor.global_position = pl.global_position + Vector3(float(br.cfg.hub.reaper.lead.follow) * 3.0, 0.0, 0.0) * Game.SCALE
	br.ally.actor.target = null
	pl._target = null
	pl._casting = 5.0
	br._follow(who, Actor.game_s())
	ok("drive: the player's body does not walk after her out of its own cast (target %s, casting %s)" % [str(pl._target), str(pl._casting)], who.drive != null and pl._target == null and pl._casting > 0.0)
	pl._casting = 0.0
	br._follow(who, Actor.game_s())
	ok("drive: the cast over, it follows her (target %s)" % str(pl._target), pl._target != null)
	Game.god = false
	br._datagram(tg(dg(0x33, [["u", int(who.e.wire_agent)]])), Actor.game_s())
	ok("no message broke a crash rule (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func _proof(t, id: String, map: int) -> Array:
	## A proof row's start (rev-proof-scenarios): the bridge with a sink, the row checked as a TEST ONLY row of its map; -> [bridge, log, dev].
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var row: Array = Content.data("scenarios").filter(func(r): return r.id == id)
	ok("the row is a test row: %s, map %d, its note starts TEST ONLY" % [id, map], row.size() == 1 and int(row[0].map) == map and String(row[0].note).begins_with("TEST ONLY"))
	return [br, log, t.m.get_children().filter(func(c): return c.get_script() == preload("res://modules/devmenu/dev.gd"))[0]]


func meleereach(t) -> void:
	## --demotest=meleereach (modules foes, heroes, bridge, devmenu; milestone, --look=hero_02): a hammer attack skill pressed at a foe 5 m off: she closes in to the melee stand before the hit lands,
	## not to the 144 u reach edge (3.6 m), where a viewer saw a hammer hit from range.
	var r: Array = await _proof(t, "foe_melee_test", 148)
	var pl = t.m._player
	await r[2].scenario("foe_melee_test")
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	if foes.size() != 1:
		ok("one foe (%d)" % foes.size(), false)
		return
	var f = foes[0]
	f.set_physics_process(false)  # it stands where it is: the proof is her walk
	var home: Vector3 = pl.global_position
	while pl.bar.size() < 4:
		pl.bar.append(0)
	pl.bar[3] = 356  # a hammer attack that costs energy, not adrenaline
	Game.me.learned.append(356)
	var at := -1.0
	for a in 8:  # the first of eight directions she can walk 5 m along
		pl.global_position = home
		pl._target = null
		pl.attacking = false
		pl._recharge.clear()
		pl.energy = pl.max_energy
		f.global_position = home + Vector3(5.0, 0.0, 0.0).rotated(Vector3.UP, a * PI / 4.0)
		pl.set_foe(f)
		pl.use_skill(3)
		for i in 60:
			await t.get_tree().create_timer(0.05).timeout
			if pl._next == 0:  # her swing took the skill
				at = f.dist(pl)
				break
		if at > 0.0:
			break
	ok("the hammer attack skill swings %.0f u centre to centre (5 m = %.0f u at the press; the reach edge is %.0f)" % [at, 5.0 / Game.SCALE, pl.weapon().range_inches], at > 0.0 and at <= Content.knob("melee_stand") + 20.0)


func viewfirst(t) -> void:
	## --demotest=viewfirst (modules foes, waves; milestone, a stage at its arrival: 162, 161, 146 on both demo seeds): the nearest live foe stands within the stage's view_first distance of her, not 160 m off (rev stagehop3).
	await t.get_tree().create_timer(2.0).timeout
	var pl = t.m._player
	var near := 1e9
	var n := 0
	for a in t.get_tree().get_nodes_in_group("actors"):
		if a.hostile and a.alive():
			n += 1
			near = minf(near, Game.to_ref(a.global_position).distance_to(Game.to_ref(pl.global_position)))
	var lim := GenFoes.view_first(int(t.m._maps[t.m._zone_id].ref_map_id)) + 150.0  # a group member stands up to 150 u off its spot
	ok("the nearest of %d live foes is %.0f u (%.0f m) from the arrival, within %.0f (view_first + a group's spread)" % [n, near, near * Game.SCALE, lim], n > 0 and near <= lim)


func patrol_engage(t) -> void:
	## --demotest=patrolengage (modules foes, heroes, bridge, waves; milestone, author 11-10 "3 enemies ran past me"): every generated foe is aggressive (none passive: a passive species walks the patrol and never fights, the 3 that ran past), and a PATROL group walking past the player inside aggro_range targets her and fights, within a few
	## seconds of coming in range: the foes are set walking along a line that passes 600 u from her (the patrol's own walk: _home moved to the far point), 3 s of calm first, and she stands still.
	await t.get_tree().create_timer(2.0).timeout
	var pl = t.m._player
	var pats: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.has_node("Patrol") and not a.has_meta("boss"))
	ok("the stage has patrolling groups (%d foes)" % pats.size(), not pats.is_empty())
	var passive: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.passive)
	ok("no generated foe of the stage is passive (harder mode: all aggressive); %d passive: %s" % [passive.size(), str(passive.map(func(a): return "%s c%s" % [a.display_name, str(a.get_meta("creature", "?"))]))], passive.is_empty())
	var pt = pats[0].get_node("Patrol")
	var live: Array = pt.group.filter(func(a): return is_instance_valid(a) and a.alive())
	var scale := Game.SCALE
	var here: Vector3 = pl.global_position
	var from := here + Vector3(-1800 * scale, 0, 600 * scale)
	var to := here + Vector3(2400 * scale, 0, 600 * scale)
	for i in live.size():
		live[i].global_position = Game.nav.snap(from + Vector3(0, 0, 150 * scale * i))
		live[i].reset_physics_interpolation()
		live[i]._home = Game.nav.snap(to + Vector3(0, 0, 150 * scale * i))
		live[i]._calm = 0.0
	var hit := -1.0
	var near := 1e9
	for k in 300:  # up to 30 s: she is in their range for most of it
		await t.get_tree().create_timer(0.1).timeout
		for a in live:
			near = minf(near, a.dist(pl))
		if live.any(func(a): return a.target == pl):
			hit = k * 0.1
			break
	ok("a patrol passing %.0f u from her targets her (%s), nearest %.0f u" % [600.0, ("after %.1f s" % hit) if hit >= 0.0 else "never", near], hit >= 0.0)


func _pack(g: Array, moving: bool):
	## CR: a group for GenFoes.pace: where it stands, or (moving) its patrol's walk along the pathing and the wait at its ends (a group with no Patrol stands).
	var pt = g[0].get_node_or_null("Patrol")
	if not moving or pt == null:
		return Game.to_ref(g[0].global_position)
	var poly: Array = [Game.to_ref(pt.points[0])]
	for q in Game.nav.path(pt.points[0], pt.points[1]):
		poly.append(Game.to_ref(q))
	return {poly = poly, wait = pt.wait, speed = g[0].run_speed / Game.SCALE}


func pace(t) -> void:
	## --demotest=pace (modules foes, heroes, bridge, waves; milestone round 2): the shared pace metric on a stage's roads, headless, for the run seed of the row: the arrival to the boss group and to each portal, the boss group not counted, the
	## aggro range as reach, fights under merge_s apart one. The GATE (milestone): the median gap between fights, the longest stretch without one and the fight count meet the stage row's pace target (live Lakeside: a fight every 60 to 120 s,
	## none longer than 120 s apart, at least 2) on the ONE demo route (arrival, boss, exit). Seeds 26210, 7 and 1234 are one pack layout (gen_foes seeds the spots by the map) with only the boss spot moving.
	await t.get_tree().create_timer(2.0).timeout
	var pl = t.m._player
	var mid := int(t.m._maps[t.m._zone_id].ref_map_id)
	var srow: Dictionary = {}
	for r in Content.value("stages", []):
		if str(r.foes) == str(mid):
			srow = r
	var pc: Dictionary = srow.get("pace", {})
	ok("the stage row has a pace target", not pc.is_empty())
	var groups := []
	var seen := []
	for a in t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive()):
		var g: Array = a.group if not a.group.is_empty() else [a]
		if not g in seen:
			seen.append(g)
			groups.append(g)
	var bossg: Array = groups.filter(func(g): return g.any(func(a): return a.has_meta("boss")))
	var packs: Array = groups.filter(func(g): return not g in bossg).map(func(g): return _pack(g, bool(pc.get("moving", false))))
	var rrow: Dictionary = GenFoes.demo().get("roads", {}).get(str(mid), {})
	var prow: Dictionary = GenFoes.demo().get("patrol", {}).get(str(mid), {})
	var exits: Array = t.m._portals.filter(func(pt): return str(pt.get("to", "")) == str(rrow.get("exit", "")) and pt.has("ref_xy"))
	var road := 0
	var met := false
	if not bossg.is_empty() and not exits.is_empty():  # the one demo route: the arrival, the boss group, the exit
		var route := GenFoes.road(pl.global_position, bossg[0][0].global_position, Game.nav.snap(Game.to_world(float(exits[0].ref_xy[0]), float(exits[0].ref_xy[1]), 0.0)))
		var pm := GenFoes.pace(route, pl.global_position, packs, float(pc.get("reach", 1000)), float(pc.get("merge_s", 0)))
		road = 1
		var still := GenFoes.pace(route, pl.global_position, groups.filter(func(g): return not g in bossg).map(func(g): return _pack(g, false)), float(pc.get("reach", 1000)), float(pc.get("merge_s", 0)))
		print("opengw demo: (test) pace, the same packs standing at their spots: %d fights at %s s (median %.0f s)" % [still.met, str(still.hits.map(func(x): return roundi(x))), still.median])
		var sm: Dictionary = GenFoes._sample(route, pl.global_position)
		var near_road := func(q: Vector2) -> bool: return sm.pts.any(func(p): return p.distance_to(q) <= float(rrow.within))
		var roadies: Array = groups.filter(func(g): return g[0].get_node_or_null("Patrol") != null and near_road.call(Game.to_ref(g[0].get_node("Patrol").points[0])) and not g in bossg)
		ok("CR road_packs along: %d road packs, each walks to a far point that is still on the route" % roadies.size(), roadies.size() > 0 and roadies.all(func(g): return near_road.call(Game.to_ref(g[0].get_node("Patrol").points[1]))) or str(prow.get("road_packs", "off")) != "along")
		met = pm.median <= float(pc.get("max_s", 0)) and pm.longest <= float(pc.get("gap_s", 0)) and pm.met >= int(pc.get("packs", 0))
		print("opengw demo: (test) pace: seed %d, the demo route (arrival, boss, %s): %.0f s run, %d fights of %d packs within %d u (fights under %d s apart merged), median gap %.0f s, longest stretch %.0f s, fights at %s s (target median %d or less, longest %d, at least %d fights): %s" % [Game.rng.seed, rrow.get("exit", "-"), pm.secs, pm.met, packs.size(), int(pc.get("reach", 0)), int(pc.get("merge_s", 0)), pm.median, pm.longest, str(pm.hits.map(func(x): return roundi(x))), int(pc.get("max_s", 0)), int(pc.get("gap_s", 0)), int(pc.get("packs", 0)), "met" if met else "not met"])
	var walkers: Array = groups.filter(func(g): return g[0].get_node_or_null("Patrol") != null)
	ok("CR every group walks by the stage's patrol row (share %.1f, exempt %s): %d of %d, the boss group %s" % [float(prow.get("share", 0)), str(prow.get("exempt", [])), walkers.size(), groups.size(), "walks" if bossg.all(func(g): return g in walkers) else "holds"],
		not prow.is_empty() and float(prow.share) >= 1.0 and walkers.size() == groups.size() and (bossg.all(func(g): return g in walkers) == not ("boss" in prow.exempt)))
	var zone := float(Content.value("generated_foes", {}).clear_portal)
	var inside := 0
	for g in walkers:
		for q in g[0].get_node("Patrol").points:
			var qr: Vector2 = Game.to_ref(q)
			if t.m._portals.any(func(pt): return pt.has("ref_xy") and Vector2(float(pt.ref_xy[0]), float(pt.ref_xy[1])).distance_to(qr) < zone):
				inside += 1
	ok("CR no patrol end lies inside a portal's clear zone (%d u): %d of %d ends" % [int(zone), inside, walkers.size() * 2], inside == 0 and walkers.size() > 0)
	ok("the boss group is out of the count and a road was measured (%d roads, %d packs, %d boss groups)" % [road, packs.size(), bossg.size()], road > 0 and bossg.size() == 1 and packs.size() > 0)
	ok("Zone 1 pace: %s (seed %d)" % ["MET" if met else "NOT MET", Game.rng.seed], met)


func foemelee(t) -> void:
	## --demotest=foemelee (modules foes, heroes, bridge, devmenu): foe_melee_test's start (milestone's proof row): god on, one warrior 12 m out comes at
	## once and stops in her reach; once it stands, its last 0x29 is where the engine has it (the client's draw of it).
	var r: Array = await _proof(t, "foe_melee_test", 148)
	var br = r[0]
	var pl = t.m._player
	ok("the scenario runs with no failed step", await r[2].scenario("foe_melee_test") == 0)
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	ok("god mode on (%s), one foe (%d), %.1f m out at the row's end (spawned at 12, it comes at once)" % [Game.god, foes.size(), foes[0].global_position.distance_to(pl.global_position) if foes.size() == 1 else -1.0],
		Game.god and foes.size() == 1 and foes[0].global_position.distance_to(pl.global_position) <= 14.0)
	if foes.size() != 1:
		return
	var f = foes[0]
	var near := false
	var stand := 9999.0
	for i in 40:  # up to 10 s for the walk in, then a second standing
		await t.get_tree().create_timer(0.25).timeout
		if f.global_position.distance_to(pl.global_position) <= f.melee * Game.SCALE + 0.3 and f.velocity.length() < 0.05:  # its reach (creature_reach 144 u = 3.7 m)
			near = true
			stand = f.dist(pl)
			break
	ok("milestone: it runs in to touch her, %.0f u centre to centre (live melee attacks: 65-88), not to the reach edge (%.0f)" % [stand, f.melee], near and stand <= Content.knob("melee_stand") + 15.0)
	await t.get_tree().create_timer(Content.knob("bridge_move_hold_s") + Content.knob("bridge_settle_s") + 0.5).timeout  # the bridge holds a new agent's moves 6 s: its first 0x29 goes after
	var id: int = br._id(f)
	var moves: Array = r[1].filter(func(m): return m[0] == 0x29 and m[1].decode_u32(2) == id)
	var drawn: Vector2 = Vector2(moves.back()[1].decode_float(6), moves.back()[1].decode_float(10)) if not moves.is_empty() else Vector2.INF
	ok("it stops in its reach of her (%.1f m, reach %.1f) and its last 0x29 is where it stands (%.0f u off)" % [f.global_position.distance_to(pl.global_position), f.melee * Game.SCALE, drawn.distance_to(Game.to_ref(f.global_position))],
		near and drawn.distance_to(Game.to_ref(f.global_position)) <= 20.0)
	ok("she stands (god) and no message broke a crash rule (%s)" % str(br.wire.dropped), pl.health > 0 and br.wire.dropped.is_empty())
	var ally = br.ally.actor
	var hp0: int = f.health
	await t.get_tree().create_timer(6.0).timeout
	ok("milestone: in god mode (p1a: the hit stamp sat behind the immune check) the foe that hits her is answered by the Guard ally: it is her pick (%s) and it lost health (%d of %d)" % [str(ally.get_node("PartyAI").pick_target(null)), f.health, f.max_health] if is_instance_valid(f) and f.alive() else "milestone: the Guard ally killed the foe that hit her",
		not (is_instance_valid(f) and f.alive()) or (ally.get_node("PartyAI").pick_target(null) == f and f.health < hp0))


func target_down(t) -> void:
	## --demotest=targetdown (modules foes, heroes, bridge; milestone-1, author 10 Nov "3 enemies that ran past me"): a pack that took the ally and killed her turns on the player, who stands 600 u off and never hit them; none of them goes home ("leashes back"), with the leash at its default and with it off.
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	node.wire.sink = func(_h: int, _b: PackedByteArray) -> void: pass
	node.fake_ready()
	await t.get_tree().create_timer(2.0).timeout
	var pl = m._player
	var ally = node.ally.actor
	var pats: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.has_node("Patrol") and not a.has_meta("boss"))
	var pack: Array = pats[0].get_node("Patrol").group.filter(func(a): return is_instance_valid(a) and a.alive())
	for a in t.get_tree().get_nodes_in_group("actors"):
		if a.hostile and not pack.has(a):
			a.process_mode = Node.PROCESS_MODE_DISABLED
	ok("a pack of 2 or more to test (%d)" % pack.size(), pack.size() >= 2)
	var scale := Game.SCALE
	var at: Vector3 = pl.global_position + Vector3(2500 * scale, 0, 0)
	ally.global_position = Game.nav.snap(at)
	for i in pack.size():
		pack[i].process_mode = Node.PROCESS_MODE_INHERIT
		pack[i].global_position = Game.nav.snap(at + Vector3(500 * scale, 0, 150 * scale * i))
		pack[i].reset_physics_interpolation()
		pack[i]._calm = 0.0
		pack[i].max_health = 100000
		pack[i].health = 100000
	pack[0].aggro(ally)
	await t.get_tree().create_timer(0.5).timeout
	ok("the pack took the ally (%s)" % str(pack.map(func(a): return a.target == ally)), pack.all(func(a): return a.target == ally))
	pl.global_position = Game.nav.snap(ally.global_position + Vector3(-600 * scale, 0, 0))  # 600 u from her, behind
	ally.take_damage(ally.health + 1, pack[0])
	ok("she is down", not ally.alive())
	var turned := false
	var home := false
	for k in 20:
		await t.get_tree().create_timer(0.1).timeout
		home = home or pack.any(func(a): return a.returning)
		turned = pack.all(func(a): return a.target == pl)
		if turned:
			break
	ok("within 2 s every survivor turns on the player (targets %s)" % str(pack.map(func(a): return a.target.display_name if a.target else "none")), turned)
	ok("none of them went home (returning %s)" % str(pack.map(func(a): return a.returning)), not home)
	## the leash on (the run has it off, where the B1-2 hold alone turns the pack): the line that picks the nearest of the party is the only thing between the pack and the way home
	ally.revive(ally.max_health)
	ally.global_position = Game.nav.snap(at)
	for i in pack.size():
		pack[i].global_position = Game.nav.snap(at + Vector3(500 * scale, 0, 150 * scale * i))
		pack[i].reset_physics_interpolation()
		pack[i]._calm = 0.0
		pack[i].leash = 3000.0  # a foe reads the knob once, when it is made
		pack[i]._aggro_by.clear()  # nobody but her is on the list: only the nearest-of-the-party line can turn it
		pack[i].aggro(ally)
	await t.get_tree().create_timer(0.5).timeout
	ok("leash 3000: the pack took her again (%s)" % str(pack.map(func(a): return a.target == ally)), pack.all(func(a): return a.target == ally))
	var began: Array = pack.map(func(a): return a._aggro_at)
	pl.global_position = Game.nav.snap(ally.global_position + Vector3(-100 * scale, 0, 0))  # inside the earshot of the pack (600 u behind her is out of it: only the list could turn them)
	ally.take_damage(ally.health + 1, pack[0])
	for i in pack.size():
		pack[i].global_position += Vector3(200 * scale, 0, 0)  # the fight has moved on from where it began
	home = false
	turned = false
	for k in 120:  # every physics frame: a foe sent home is back and calm within a tenth of a second
		await t.get_tree().physics_frame
		home = home or pack.any(func(a): return a.returning or a.target == null)
		turned = pack.all(func(a): return a.target == pl)
		if turned and k > 10:
			break
	ok("leash 3000: every survivor turns on the player (targets %s) and none goes home" % str(pack.map(func(a): return a.target.display_name if a.target else "none")), turned and not home)
	ok("leash 3000: the leash still counts from where the fight began, not where it turned (AG-4)", range(pack.size()).all(func(i): return pack[i]._aggro_at == began[i]))


func no_leash(t) -> void:
	## --demotest=noleash (modules foes, heroes, bridge; milestone-2, author 7 Nov "no leash"): the bridge row sets leash 0 (off); a foe that aggroed the player from 3,000 u away keeps chasing and is, 20 s on, 2,024 u or more from where the fight began (the old leash sent it home there) and still on her.
	var m = t.m
	await t.get_tree().create_timer(2.0).timeout
	var pl = m._player
	ok("the bridge row sets the leash off (%s)" % str(Content.knob("leash")), Content.knob("leash") == 0)
	var pats: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and a.has_node("Patrol") and not a.has_meta("boss"))
	var f = pats[0]
	for a in t.get_tree().get_nodes_in_group("actors"):
		if a.hostile and a != f:
			a.process_mode = Node.PROCESS_MODE_DISABLED
	var scale := Game.SCALE
	var here: Vector3 = Game.nav.snap(pl.global_position)
	var spot := Vector3.INF  # a place 3,000 u off that the pathing reaches without a long detour
	for i in 16:
		var cand: Vector3 = Game.nav.snap(here + Vector3(3000 * scale, 0, 0).rotated(Vector3.UP, i * TAU / 16.0))
		var straight := Vector2(cand.x - here.x, cand.z - here.z).length() / scale
		if straight > 2500.0 and Nav.length(here, Game.nav.path(here, cand)) < straight * 1.2:
			spot = cand
			break
	ok("a place 3,000 u off that the pathing reaches (%s)" % str(spot != Vector3.INF), spot != Vector3.INF)
	if spot == Vector3.INF:
		return
	f.global_position = spot
	f.reset_physics_interpolation()
	f._calm = 0.0
	f.max_health = 100000
	f.health = 100000
	f.aggro(pl)
	var born: Vector3 = f.global_position
	await t.get_tree().create_timer(20.0).timeout
	var from_start := Vector2(f.global_position.x - born.x, f.global_position.z - born.z).length() / scale
	ok("20 s on it is still on her (target %s, returning %s)" % [str(f.target), str(f.returning)], f.target == pl and not f.returning)
	ok("and it moved %.0f u from where the fight began, past the old 2,024" % from_start, from_start > 2024.0)


func live_link(t) -> void:
	## --demotest=livelink (modules foes, heroes, bridge, waves; milestone-4): the live npc rows reach the foes by creature as well as by foe row: >= 8 of the creatures the map draws are in a row (3 on main), and every generated foe whose creature is in a row swings and hits as the row says (foe_damage_mult 1).
	await t.get_tree().create_timer(2.0).timeout
	var rows: Array = Content.data("npc_live")
	var pool := {}
	for e in GenFoes.creatures().maps.get("146", []):
		pool[int(e[0])] = true
	var linked := {}
	for r in rows:
		if not (r.has("attack_interval") or r.has("damage")):
			continue
		for c in r.get("creatures", []):
			if pool.has(int(c)):
				linked[int(c)] = r
		for f in r.get("foes", []):
			for c in Content.value("generated_foes", {}).get("creature_foe", {}):
				if Content.value("generated_foes", {}).creature_foe[c] == f and pool.has(int(c)):
					linked[int(c)] = r
	ok("%d of the creatures Lakeside draws are linked to a live npc row (%s)" % [linked.size(), str(linked.keys())], linked.size() >= 8)
	var bad := []
	var n := 0
	for a in t.get_tree().get_nodes_in_group("actors"):
		if not (a.hostile and a.has_meta("creature")) or not linked.has(int(a.get_meta("creature"))):
			continue
		n += 1
		var r: Dictionary = linked[int(a.get_meta("creature"))]
		if (r.has("attack_interval") and not is_equal_approx(a.attack_interval, float(r.attack_interval))) or (r.has("damage") and not (is_equal_approx(a.damage[0], float(r.damage[0])) and is_equal_approx(a.damage[1], float(r.damage[1])))):
			bad.append("%s c%d: %s %s, row %s" % [a.display_name, int(a.get_meta("creature")), str(a.attack_interval), str(a.damage), str(r.get("id"))])
	ok("%d generated foes of a linked creature, every one with its row's interval and damage (%s)" % [n, str(bad)], n > 0 and bad.is_empty())


var _rhythm := []  # foe_rhythm: [foe index, skill id, game seconds, physics frame] for each cast_start

func _rhythm_heard(_n, who, data) -> void:
	_rhythm.append([who.get_meta("rhythm_i"), int(data.skill_id), Actor.game_s(), Engine.get_physics_frames()])


func foe_rhythm(t) -> void:
	## --demotest=foerhythm (modules foes, heroes, bridge, waves; milestone-5): four casters of creature 648 on one target for 30 s: their first casts are spread (not one tick), each casts at least 4 times, and no skill repeats faster than its own recharge. Main: all four open in one tick, then 8 s of silence.
	var m = t.m
	await t.get_tree().create_timer(2.0).timeout
	var pl = m._player
	pl.max_health = 1000000
	pl.health = pl.max_health
	for a in t.get_tree().get_nodes_in_group("actors"):
		if a.hostile:
			a.process_mode = Node.PROCESS_MODE_DISABLED
	var rec: Dictionary = Content.foe_source("creatures", null, {}).monsters["648"]
	var bar: Array = rec.skills.map(func(x): return int(x)).filter(func(x): return Content._ref("skills").has(str(x))).slice(0, 8)
	var foes := []
	for i in 4:
		var f = GenFoes.foe(int(rec.get("level", 1)), "")
		f.set_meta("rhythm_i", i)
		m.add_child(f)
		f.global_position = pl.global_position + Vector3(3.0 + 0.5 * i, 0.0, 0.0)
		f.add_child(preload("res://modules/foes/foe_ai.gd").new(f, bar))
		GenFoes.set_professions(f, rec.prof)
		f.aggro(pl)
		Events.subscribe(f, 999001, ["cast_start"], INF, _rhythm_heard)
		foes.append(f)
	_rhythm.clear()
	var t0 := Actor.game_s()
	await t.get_tree().create_timer(30.0).timeout
	var first := {}
	var count := {}
	var last := {}
	var fast := []
	for e in _rhythm:
		if not first.has(e[0]):
			first[e[0]] = e
		count[e[0]] = int(count.get(e[0], 0)) + 1
		var k := "%d:%d" % [e[0], e[1]]
		if last.has(k) and e[2] - last[k] < float(SkillUser.skill(e[1]).get("recharge_time") if SkillUser.skill(e[1]).get("recharge_time") != null else 0.0) - 0.25:
			fast.append("%s %.2f s" % [k, e[2] - last[k]])
		last[k] = e[2]
	var times: Array = first.values().map(func(e): return e[2] - t0)
	var frames: Array = first.values().map(func(e): return e[3])
	var spread: float = (times.max() - times.min()) if times.size() > 1 else 0.0
	ok("the casters' first casts are spread over %.1f s (%s) and fall in %d different ticks, of %d casters that cast" % [spread, str(times), frames.size() - (frames.size() - Dictionary(frames.reduce(func(d, x): d[x] = 1; return d, {})).size()), first.size()], first.size() == 4 and spread >= 2.0 and Dictionary(frames.reduce(func(d, x): d[x] = 1; return d, {})).size() == 4)
	ok("each casts at least 4 times in 30 s (%s)" % str(count), count.size() == 4 and count.values().all(func(c): return c >= 4))
	ok("no skill repeats faster than its recharge (%s)" % str(fast), fast.is_empty())


func kill_time(t) -> void:
	## --demotest=killtime (--look=hero_02; modules foes, heroes, bridge, waves; milestone Q4): how long the hero's own kit takes to kill one level-1 foe at the real 80 health, before B1-3 turns the real health on. First by auto-attack alone, then with the bar's skills pressed whenever ready. Live: about 12 s for a level-1 player on an 80 to 100 health foe (report 04 i); over 20 s stops the lane (the weapon damage row is the fix, not health_mult).
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	node.wire.sink = func(_h: int, _b: PackedByteArray) -> void: pass
	node.fake_ready()  # the join: the hero's kit (weapon and bar) is granted
	await t.get_tree().create_timer(2.0).timeout
	var p = m._player
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p and a.alive() and int(a.level) == 1 and not a.has_meta("boss"))
	var took := []
	var pats: Array = [[], range(p.bar.size())]  # auto alone; every slot pressed; then each slot alone (Q4: which skill slows the kill)
	for k in p.bar.size():
		pats.append([k])
	pats.append([0, 2])  # the damage skills only (the stance and the adrenal hammer attack): what a player who reads the bar presses
	var rounds := 1  # the patterns take turns, so a run's leftovers (effects, adrenaline, the swing's luck) fall on all of them alike
	var sets: Array = []
	for r in rounds:
		sets.append_array(pats)
	node.ally.actor.process_mode = Node.PROCESS_MODE_DISABLED  # the player's own damage: her ally would join the fight after the first run
	for run in sets.size():
		var f = foes[0]  # one foe for every run: the same armor and the same swing; its health is the 80 to take off, not a kill
		for a in t.get_tree().get_nodes_in_group("actors"):
			if a.hostile and a != f and a != p:
				a.process_mode = Node.PROCESS_MODE_DISABLED
		f.max_health = 100000
		f.health = 100000
		p.max_health = 100000
		p.health = p.max_health
		p.energy = p.max_energy
		p.global_position = f.global_position + Vector3(1.5, 0.0, 0.0)
		p.reset_physics_interpolation()
		p.foe = f
		p.attack()
		var t0 := Actor.game_s()
		while f.health > 100000 - 80 and Actor.game_s() - t0 < 45.0:
			for slot in sets[run]:
				p.use_skill(slot)
			if p.foe != f:
				p.foe = f
				p.attack()
			await t.get_tree().create_timer(0.25).timeout
		took.append(Actor.game_s() - t0 if f.health <= 100000 - 80 else INF)
		print("opengw demo: (killtime) run %d slots %s: %.1f s" % [run, str(sets[run]), took[run]])
		p.energy = p.max_energy
	for k in pats.size():
		var xs := []
		for r in rounds:
			xs.append(took[r * pats.size() + k])
		var sum := 0.0
		for x in xs:
			sum += x
		print("opengw demo: (killtime) pressed slots %s (skills %s): mean %.1f s of %d runs, %s" % [str(pats[k]), str(pats[k].map(func(x): return p.bar[x])), sum / xs.size(), rounds, str(xs.map(func(x): return snappedf(x, 0.1)))])
	print("opengw demo: (killtime) profession %d weapon %s bar %s: auto-attack alone %.1f s, with the kit %.1f s" % [Game.profession(), str(load("res://player.gd").weapon().get("id")), str(p.bar), took[0], took[1]])
	var best: float = minf(took[0], took[1])
	print("opengw demo: (killtime) verdict: %s (best %.1f s; live about 12 s; over 20 s the weapon damage row is the fix, not health_mult)" % ["OVER 20 s" if best > 20.0 else "within 20 s", best])
	var dmg: float = took[pats.size() - 1]
	ok("the hero's own damage: 80 off one foe takes auto-attack alone %.1f s and the damage skills pressed %.1f s (patterns above; inf is over the 45 s cap; the ally is off, so only the player's hits count; a Healing Signet pressed on every recharge costs the swing its window)" % [took[0], dmg], is_finite(took[0]) and took[0] <= 30.0 and dmg < took[0] and dmg <= 24.0)  # one run each, so the damage rolls move it by a few seconds (24 and 27.5 on two draws): the old hammer takes 36 s alone. At 64 (0.8 x 80) it is about 3/4 of that: the live 12-15 s for the kit


func ally_res(t) -> void:
	## --demotest=allyres (--look=hero_02; milestone-7): she falls: one chat line to her owner, 0xF1 [her, 16], and she is down. The kit holds a resurrection skill (Q3: the base game's early one, built); the player presses it on her agent id: after the cast she is alive, 0xF1 [her, 0] went once, she is not down, and her next walk reaches the wire (0x29 for her).
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes, Actor.game_s()])
	node.fake_ready()
	await t.get_tree().create_timer(2.0).timeout
	var p = Players.local().agent
	for a in t.get_tree().get_nodes_in_group("actors"):
		if a.hostile:
			a.process_mode = Node.PROCESS_MODE_DISABLED
	var her = node.ally
	var res: Array = p.bar.filter(func(i): return int(i) != 0 and "resurrect" in Skills.purpose(int(i), []))
	ok("the kit holds a resurrection skill (%s), built (%s)" % [str(res), str(p.bar)], not res.is_empty() and node.tomes.built(int(res[0])))
	her.actor.global_position = p.global_position + Vector3(2.0, 0.0, 0.0)
	var m0 := log.size()
	her.actor.take_damage(int(her.actor.max_health) * 10, null)
	await t.get_tree().create_timer(0.6).timeout
	var tick := log.slice(m0)
	var lines: Array = tick.filter(func(e): return e[0] == 0x5D).map(func(e): return said_of(e[1])).filter(func(x): return x.contains("has fallen"))
	ok("she falls: one line to her owner (%s), 0xF1 [%d, 16] sent, down %s" % [str(lines), her.id, str(her.down)], lines.size() == 1 and tick.any(func(e): return e[0] == 0xF1 and e[1].decode_u32(2) == her.id and e[1].decode_u32(6) == 16) and her.down)
	if res.is_empty():
		return
	p.energy = p.max_energy
	p.global_position = her.actor.global_position + Vector3(1.0, 0.0, 0.0)
	m0 = log.size()
	node._datagram(tg(press_dg(int(res[0]), her.id, 40)), Actor.game_s())
	await t.get_tree().create_timer(5.0).timeout
	tick = log.slice(m0)
	var ups: Array = tick.filter(func(e): return e[0] == 0xF1 and e[1].decode_u32(2) == her.id and e[1].decode_u32(6) == 0)
	ok("the press on her agent id raised her: alive %s, 0xF1 [%d, 0] x%d, down %s" % [str(her.actor.alive()), her.id, ups.size(), str(her.down)], her.actor.alive() and ups.size() == 1 and not her.down)
	m0 = log.size()
	p.global_position += Vector3(12.0, 0.0, 0.0)
	await t.get_tree().create_timer(3.0).timeout
	ok("her next walk reaches the wire (0x29 for %d: %d)" % [her.id, log.slice(m0).filter(func(e): return e[0] == 0x29 and e[1].decode_u32(2) == her.id).size()], log.slice(m0).any(func(e): return e[0] == 0x29 and e[1].decode_u32(2) == her.id))


func huntsched(t) -> void:
	Game.god = true
	## B2-4: over 480 s the intended party-2 row spawns 14 +- 1 waves, the breathers follow waves 4, 8 and 12, and from the wave at 0.6 of ramp_s the waves are of 3.
	t.m.get_node("Bridge").fake_ready()
	var h = t.m.get_meta("hunt")
	var born: Array = []
	var last := 0
	var t0 := Actor.game_s()
	while Actor.game_s() - t0 < 480.0 + Content.knob("bridge_ready_settle_s"):
		await _gwait(t, 0.5)
		for a in _wave_members(t):  # the fight is not under test: the world stays light
			a.take_damage(100000, Players.local().agent)
		if h.n != last:
			last = h.n
			born.append(snappedf(h.now(), 0.5))
	var gaps: Array = []
	for i in born.size() - 1:
		gaps.append(born[i + 1] - born[i])
	print("opengw demo: (test) wave times %s" % str(born))
	var plain: Array = gaps.filter(func(g): return true)
	var br: Array = [gaps[3], gaps[7], gaps[11]] if gaps.size() > 11 else []
	for k in [11, 7, 3]:
		if gaps.size() > k:
			plain.remove_at(k)
	plain.sort()
	var med: float = plain[plain.size() / 2]
	var early: int = born.filter(func(b): return b < 435.0).size()
	ok("14 waves, plus or minus one, before ramp_s 435 (%d; the rule goes on after it: %d by 480 s)" % [early, born.size()], early >= 13 and early <= 15)
	ok("the gaps after waves 4, 8 and 12 carry the 18 s breather (%s against a median %.1f s)" % [str(br), med], br.size() == 3 and br.all(func(g): return g >= med + 12.0))
	ok("waves from wave 9 (272 s) hold 3 members, earlier ones 2", range(1, 15).all(func(w): return int(h.born_in.get(w, 0)) == (3 if w >= 9 else 2)))


func huntcap(t) -> void:
	## B2-5: nobody kills anything and the party cannot fall: live wave foes (born or waiting to be) never pass wave_live_cap (6 for a party of 2); after two die the held wave comes within 2 s.
	Game.god = true
	t.m.get_node("Bridge").fake_ready()
	var h = t.m.get_meta("hunt")
	var cap := int(Content.knob("wave_live_cap_p2"))
	var live := func() -> Array: return t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.has_meta("wave") and a.alive() and not a.is_queued_for_deletion())
	var peak := 0
	var t0 := Actor.game_s()
	while Actor.game_s() - t0 < 120.0:
		await _gwait(t, 0.5)
		peak = maxi(peak, live.call().size() + h.queue.size())
	ok("120 s with no kill: live wave foes peak at %d, cap %d" % [peak, cap], peak <= cap and peak >= cap - 1)
	var held: bool = h.held
	ok("a wave is held at the cap", held)
	var keep_rate: float = t.m._droprate
	t.m._droprate = 1.0
	var loot0: int = t.get_tree().get_nodes_in_group("loot").size()
	for a in live.call().slice(0, 2):
		a.take_damage(100000, Players.local().agent)
	var loot1: int = t.get_tree().get_nodes_in_group("loot").size()
	t.m._droprate = keep_rate
	ok("B9: two hunt-wave foes killed at drop chance 1.0 drop by the one shared path (%d loot before, %d after)" % [loot0, loot1], loot1 >= loot0 + 2)
	var t1 := Actor.game_s()
	while Actor.game_s() - t1 < 2.5 and h.held:
		await _gwait(t, 0.25)
	ok("two die: the held wave is born within 2 s (%.1f s later it is %s)" % [Actor.game_s() - t1, "still held" if h.held else "born"], not h.held and Actor.game_s() - t1 <= 2.5)
	while Actor.game_s() - t0 < 300.0:
		await _gwait(t, 0.5)
		peak = maxi(peak, live.call().size() + h.queue.size())
	ok("300 s: the peak is still at most the cap (%d)" % peak, peak <= cap)


func _wave_members(t) -> Array:
	return t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.has_meta("wave") and a.alive() and not a.is_queued_for_deletion())


func _party_bodies(t) -> Array:
	var out: Array = t.get_tree().get_nodes_in_group("players")
	for m in t.get_tree().get_nodes_in_group("party"):
		if not out.has(m):
			out.append(m)
	return out.filter(func(b): return b.alive())


func _near_body(t, a) -> float:
	## The ref-unit distance from a to the nearest living party body.
	var here := Game.to_ref(a.global_position)
	return _party_bodies(t).map(func(b): return Game.to_ref(b.global_position).distance_to(here)).min()


func huntmeter_still(t) -> void:
	await _huntmeter(t, false)


func huntmeter_walk(t) -> void:
	await _huntmeter(t, true)


func _huntmeter(t, walking: bool) -> void:
	## B2-9: the pace meter of a hunt stage over 480 s, the party standing or walking at 288 u/s toward the boss group: first contact <= 15 s, the longest stretch without a wave member in aggro range <= 62 s, the median contact interval within 20% of the median spawn gap, waves 14 +- 2 by ramp_s, the live cap never passed, level >= 2 by minute 4.
	Game.god = true
	var br = t.m.get_node("Bridge")
	br.fake_ready()
	var h = t.m.get_meta("hunt")
	var pl = Players.local().agent
	var boss: Vector3 = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.has_meta("boss"))[0].global_position
	var born := {}  # wave n -> spawn s
	var contact := {}  # wave n -> first s a member was in aggro range of a body
	var done := {}  # wave n -> s its members are cleared
	var last := 0
	var most := 0
	var lv_at_4 := 0
	var c0 := Actor.game_s()
	while Actor.game_s() - c0 < 480.0 + Content.knob("bridge_ready_settle_s"):
		await _gwait(t, 0.5)
		var now: float = h.now()
		if walking:
			var to: Vector3 = boss - pl.global_position
			to.y = 0.0
			if to.length() > 4000.0 * Game.SCALE:  # the boss is not under test: the walk stops 4,000 u short of it (turning away at the foes' own speed is a runner they never catch)
				pl.global_position += to.normalized() * 144.0 * Game.SCALE
		if h.n != last:
			last = h.n
			born[h.n] = now
		most = maxi(most, h.live())
		for a in _wave_members(t):
			var w := int(a.get_meta("wave"))
			if _party_bodies(t).any(func(b): return a.dist(b) < Actor.aggro_range() or (a.target == b and a.dist(b) <= float(a.melee) * 1.05)):  # a party body, as the spec says; GG: or the body it attacks from its own reach (a caster or bow at its range is in the fight)
				if not contact.has(w):
					contact[w] = now
				if now - float(contact[w]) > 3.0:
					a.take_damage(100000, pl)
		if lv_at_4 == 0 and now >= 240.0:
			lv_at_4 = t.m._player.level
	var cs: Array = contact.values()
	cs.sort()
	var gaps: Array = []
	for k in cs.size() - 1:
		gaps.append(float(cs[k + 1]) - float(cs[k]))
	var worst: float = float(cs[0]) if cs.size() > 0 else 480.0
	for g in gaps:
		worst = maxf(worst, g)
	worst = maxf(worst, 480.0 - (float(cs.back()) if cs.size() > 0 else 0.0))
	var bs: Array = born.values()
	bs.sort()
	var sg: Array = []
	for k in bs.size() - 1:
		sg.append(float(bs[k + 1]) - float(bs[k]))
	sg.sort()
	gaps.sort()
	var med_c: float = gaps[gaps.size() / 2] if gaps.size() > 0 else 0.0
	var med_s: float = sg[sg.size() / 2] if sg.size() > 0 else 1.0
	print("opengw demo: (test) meter %s: contacts %s, spawns %s" % ["walk" if walking else "still", str(cs.map(func(c): return snappedf(c, 0.5))), str(bs.map(func(c): return snappedf(c, 0.5)))])
	ok("first contact %.1f s after load (<= 15)" % (float(cs[0]) if cs.size() > 0 else -1.0), cs.size() > 0 and float(cs[0]) <= 15.0)
	ok("longest stretch without a wave member in aggro range %.1f s (<= 62)" % worst, worst <= 62.0)
	ok("median contact interval %.1f s within 20%% of the median spawn gap %.1f s" % [med_c, med_s], absf(med_c - med_s) <= 0.2 * med_s)
	ok("waves by ramp_s 435: %d (14 +- 2)" % bs.filter(func(b): return b < 435.0).size(), absi(bs.filter(func(b): return b < 435.0).size() - 14) <= 2)
	ok("the live cap %d never passed (most %d)" % [h.cap(), most], most <= h.cap() + int(Content.knob("wave_size_add")) + 3)
	ok("level >= 2 by minute 4 (level %d)" % lv_at_4, lv_at_4 >= 2)


func huntstill(t) -> void:
	## B2-3: the party never moves for 120 s: at least 3 waves come within bow range (1750 u) of a body ("stand still and they find you").
	Game.god = true
	t.m.get_node("Bridge").fake_ready()
	var reached := {}
	var t0 := Actor.game_s()
	while Actor.game_s() - t0 < 120.0:
		await _gwait(t, 0.5)
		for a in _wave_members(t):
			if _near_body(t, a) <= 1750.0:
				reached[int(a.get_meta("wave"))] = true
	ok("the party stands for 120 s: waves that came within 1750 u: %s" % str(reached.keys()), reached.size() >= 3)


func huntchase(t) -> void:
	## B2-3: one wave; the player is moved 4000 u away twice: every member's walk to the nearest body shrinks between samples and it is in range (melee 500 u, ranged 1750 u) within distance / speed + 5 s.
	Game.god = true
	t.m.get_node("Bridge").fake_ready()
	var h = t.m.get_meta("hunt")
	await _gwait(t, 8.0)
	h.stopped = true
	var pl = Players.local().agent
	for round in 2:
		var far: Vector2 = Vector2.INF
		for q in h.spots:
			if h.free.call(q) and Game.to_ref(pl.global_position).distance_to(q) >= 4000.0 and Game.to_ref(pl.global_position).distance_to(q) <= 7000.0:
				far = q
				break
		pl.global_position = Game.nav.snap(Game.to_world(far.x, far.y, pl.global_position.y))
		for b in _party_bodies(t):
			if b != pl:
				b.global_position = pl.global_position + Vector3(150, 0, 0)
		await _gwait(t, 1.0)
		var d0 := {}
		for a in _wave_members(t):
			d0[a] = _near_body(t, a)
		await _gwait(t, 4.0)
		var still: Array = d0.keys().filter(func(a): return is_instance_valid(a) and a.alive())
		ok("round %d: every member still up is closer to the party after 4 s (%d of %d up; %s)" % [round, still.size(), d0.size(), str(still.map(func(a): return [snappedf(d0[a], 1.0), snappedf(_near_body(t, a), 1.0)]))], not still.is_empty() and still.all(func(a): return _near_body(t, a) < d0[a]))
		var d1: Array = still.map(func(a): return _near_body(t, a))
		var left: float = d0.values().max() / 288.0 + 5.0
		await _gwait(t, left)
		var in_range: bool = _wave_members(t).all(func(a): return _near_body(t, a) <= (1750.0 if a.has_meta("ranged") else 500.0))
		ok("round %d: all are in range %.0f s later" % [round, left + 5.0], in_range)


func huntboss(t) -> void:
	## B2-6: at load no foe stands within 1500 u of a chest (wave_guards 0); a portal is refused while the boss lives and let through once it is dead even with wave foes about; the boss's death stops the spawner (no wave after it).
	Game.god = true
	var m = t.m
	var pl = Players.local().agent
	var chests: Array = m.get_node("Chests").chests
	var foes_at_load: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	ok("%d chests, no foe within 1500 u of one at load (guards off)" % chests.size(), chests.size() > 0 and foes_at_load.all(func(f): return chests.all(func(c): return Game.to_ref(f.global_position).distance_to(Game.to_ref(c.at)) >= 1500.0)))
	t.m.get_node("Bridge").fake_ready()
	var h = m.get_meta("hunt")
	await _gwait(t, 70.0)
	ok("the boss lives and wave foes are about: a portal is refused (%d wave foes)" % _wave_members(t).size(), not _wave_members(t).is_empty() and not m._portal_open("map148", pl))
	var boss: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.has_meta("boss") and a.alive())
	for b in boss:
		b.take_damage(1000000, pl)
	var n0: int = h.n
	await _gwait(t, 5.0)
	var live: int = _wave_members(t).size()
	ok("the boss is dead and wave foes still live (%d): the portal lets the party through" % live, live > 0 and m._portal_open("map148", pl))
	await _gwait(t, 80.0)
	ok("no wave after the boss's death (%d slots at its death, %d 80 s later)" % [n0, h.n], h.n == n0 and h.stopped)


func huntguards(t) -> void:
	## B2-6.5: with wave_guards 1 a group stands at each chest (no wave mark: not hunting).
	t.m.get_node("Bridge").fake_ready()
	await _gwait(t, 2.0)
	var chests: Array = t.m.get_node("Chests").chests
	var near: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and not a.has_meta("boss") and not a.has_meta("wave"))
	ok("%d guards for %d chests, one group each, none hunting" % [near.size(), chests.size()], near.size() >= chests.size() and chests.all(func(c): return near.any(func(f): return Game.to_ref(f.global_position).distance_to(Game.to_ref(c.at)) <= 600.0)))


func xpmult(t) -> void:
	## B2-7: one same-level kill in a party of 2 pays 100 x run_xp_mult / 2 (200 at 4); the client's 0xEE delta is the same.
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes, Actor.game_s()])
	node.fake_ready()
	await _gwait(t, 2.0)
	Game.god = true
	var foe = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and not a.has_meta("boss"))[0]
	foe.level = p.level
	var n: int = 100000 / p.kill_share(100000)  # the party size the split sees
	var xp0: int = Game.me.xp
	var m0 := log.size()
	foe.take_damage(1000000, p)
	await _gwait(t, 1.0)
	var paid: int = Game.me.xp - xp0
	var ee: Array = log.slice(m0).filter(func(e): return e[0] == 0xEE).map(func(e): return [e[1].decode_u32(2), e[1].decode_u32(6)])
	ok("party of %d (split %d): one same-level kill pays %d (knob %s): 200" % [n, n, paid, str(Content.knob("run_xp_mult"))], n == 2 and paid == 200)
	ok("the client's 0xEE xp delta equals it: %s" % str(ee), ee.any(func(x): return x[0] == 0 and x[1] == 200))


func huntfront(t) -> void:
	## B2-2 review fix: (1) the anchor's heading sees the party walk between births, and a front wave is born within 30 degrees of it; (2) a spot nearer than wave_spawn_min is never chosen (only near spots free: no spot).
	Game.god = true
	t.m.get_node("Bridge").fake_ready()
	var h = t.m.get_meta("hunt")
	var pl = Players.local().agent
	var walkable := func(r: float) -> Array:
		var out: Array = []
		var c: Vector2 = h._anchor()
		for k in 24:
			var q: Vector2 = c + Vector2(r, 0).rotated(deg_to_rad(15.0 * k))
			if pl.walkable(Game.to_world(q.x, q.y, pl.global_position.y)):
				out.append(q)
		return out
	h.free = func(_q): return true
	await _gwait(t, 2.0)
	h.spots = walkable.call(1200.0)
	ok("the 1200 u ring has walkable spots to test against (%d)" % h.spots.size(), h.spots.size() >= 3)
	ok("only spots nearer than wave_spawn_min 2000 u: none is chosen", h._spot() == Vector2.INF)
	var ring: float = float(Content.knob("wave_spawn_max")) + 400.0
	var dir := Vector2.ZERO  # the way to walk: the first of 8 compass ways with open ground for 1,150 u and a walkable spot ahead on the spawn ring
	for k in 8:
		var d := Vector2.RIGHT.rotated(deg_to_rad(45.0 * k))
		var c: Vector2 = h._anchor()
		var end: Vector2 = Game.to_ref(pl.global_position) + d * 1200.0
		var ahead: Array = walkable.call(ring).filter(func(q): return absf(d.angle_to((q - c).normalized())) <= deg_to_rad(25.0))
		if pl.walkable(Game.to_world(end.x, end.y, pl.global_position.y)) and ahead.size() >= 2:
			dir = d
			break
	ok("a way with open ground and a walkable spot ahead (%s)" % str(dir), dir != Vector2.ZERO)
	var walked := 0.0
	for k in 8:  # 4 s at 288 u/s, the party's way
		var step := Game.to_world(Game.to_ref(pl.global_position).x + dir.x * 144.0, Game.to_ref(pl.global_position).y + dir.y * 144.0, pl.global_position.y)
		pl.global_position = step
		walked += 144.0
		await _gwait(t, 0.5)
	var head: Vector2 = h._heading(h._anchor())
	ok("the party walked %.0f u along %s: the heading sees it (%s)" % [walked, str(dir), str(head)], head != Vector2.ZERO and head.dot(dir) > 0.8)
	h.spots = walkable.call(ring)  # the party spreads 600 u about its centre: a spot wave_spawn_min from every body is further than wave_spawn_max from the centre (the band widens)
	var seen := 0
	var out := 0
	for k in 30:
		h.last_dir = Vector2.ZERO
		var q: Vector2 = h._spot("front")
		if q == Vector2.INF:
			continue
		seen += 1
		if absf(head.angle_to((q - h._anchor()).normalized())) > deg_to_rad(35.0):
			out += 1
	ok("front: %d of 30 draws gave a spot, %d of them more than 35 degrees off the heading" % [seen, out], seen >= 10 and out == 0)


func huntspawn(t) -> void:
	Game.god = true
	## B2-2: a wave is born 2000 to 2500 u from the party's centre (the band widens to 4000 at most) and at least 2000 from every body, over a walk no longer than 1.5 times the line. Sampled as each wave's first member appears (the party fights on, so it moves).
	t.m.get_node("Bridge").fake_ready()
	var seen := {}
	var dists: Array = []
	var near := 0
	var homes: Array = []
	var longwalk := 0
	var wmin: float = float(Content.knob("wave_spawn_min"))
	var wmax: float = float(Content.knob("wave_spawn_max"))
	var wcap: float = maxf(wmax, 6000.0)
	var t0 := Actor.game_s()
	while Actor.game_s() - t0 < Content.knob("wave_first_s") + 200.0:
		await _gwait(t, 0.5)
		for a in _wave_members(t):
			var n := int(a.get_meta("wave"))
			if seen.has(n):
				continue
			seen[n] = true
			var bodies: Array = _party_bodies(t)
			var centre: Vector2 = bodies.reduce(func(c, b): return c + Game.to_ref(b.global_position), Vector2.ZERO) / float(bodies.size())
			var at: Vector2 = Game.to_ref(a._home)
			dists.append(snappedf(at.distance_to(centre), 1.0))
			homes.append(Vector2(snappedf(at.x, 10.0), snappedf(at.y, 10.0)))
			if not bodies.all(func(b): return Game.to_ref(b.global_position).distance_to(at) >= wmin - 300.0):  # a half second of the party's own walking
				near += 1
			var wp: Vector3 = bodies[0].global_position
			var walk: float = preload("res://nav.gd").length(wp, Game.nav.path(a._home, wp))
			if walk > 1.5 * at.distance_to(Game.to_ref(wp)) + 600.0:
				longwalk += 1
	print("opengw demo: (test) wave distances from the party's centre: %s" % str(dists))
	print("opengw demo: (test) wave birth spots (standing party): %d waves, %d distinct: %s" % [homes.size(), homes.reduce(func(m, q): return m if m.has(q) else m + [q], []).size(), str(homes)])
	ok("at least 4 waves in 200 s (%d)" % seen.size(), seen.size() >= 4)
	ok("every wave is born %.0f to %.0f u from the centre, give or take the party's half second (%s)" % [wmin, wcap, str(dists)], dists.all(func(d): return d >= wmin - 300.0 and d <= wcap + 300.0))
	ok("most waves (3 in 4) are inside the first band, %.0f to %.0f" % [wmin, wmax], dists.filter(func(d): return d <= wmax + 300.0).size() * 4 >= dists.size() * 3)
	ok("no wave is born within %.0f u of any body (%d)" % [wmin, near], near == 0)
	ok("no wave's walk to the party is over 1.5 times the line (%d)" % longwalk, longwalk == 0)


func hunt(t) -> void:
	## --demotest=hunt (--look=hero_02, mods foes, heroes, bridge, waves, --timescale=4; milestone-1): map146 is a hunt stage. At load the only hostile actors are the boss group; no wave is placed yet.
	## The first wave exists once wave_first_s and a second have passed since the client was ready: its members carry the wave mark, they are not the boss group, and the Hunt node holds the clock.
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	node.wire.sink = func(_h: int, _b: PackedByteArray) -> void: pass
	var p = Players.local().agent
	var hostile := func() -> Array: return t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and not a.is_queued_for_deletion())
	var boss_at_load: Array = hostile.call().filter(func(a): return a.has_meta("boss"))
	var at_load: Array = hostile.call()
	var in_group := at_load.all(func(a): return boss_at_load.size() == 1 and a.group == boss_at_load[0].group)
	ok("at load the only hostile actors are the boss group (%d hostile, %d boss)" % [at_load.size(), boss_at_load.size()], boss_at_load.size() == 1 and in_group)
	ok("the stage holds a Hunt node", m.has_meta("hunt") and is_instance_valid(m.get_meta("hunt")))
	node.fake_ready()
	await _gwait(t, Content.knob("wave_first_s") + 1.0 + Content.knob("bridge_ready_settle_s"))
	var wave: Array = hostile.call().filter(func(a): return a.has_meta("wave"))
	ok("the first wave begins %.0f s after ready: %d member with the wave mark, not the boss group (the second is stagger_s later)" % [Content.knob("wave_first_s") + 1.0 + Content.knob("bridge_ready_settle_s"), wave.size()], wave.size() == 1 and wave.all(func(a): return not a.has_meta("boss") and a.group != boss_at_load[0].group))
	await _gwait(t, 7.0)
	ok("the second member of the pair is born 6 s behind", int(m.get_meta("hunt").born_in.get(1, 0)) == 2)


func _gwait(t, secs: float) -> void:
	## Wait `secs` of the game clock (Actor.game_s: it does not run at a timer's pace under --timescale).
	var until := Actor.game_s() + secs
	while Actor.game_s() < until:
		if not is_instance_valid(t):  # the scene was reloaded under this wait
			return
		await t.get_tree().create_timer(0.1).timeout


static var wipe_at := 0
static var wipe_fails := 0


func wipe(t) -> void:
	## --demotest=wipe (--look=hero_02, mods foes,heroes,bridge; milestone-6, death_mode run): she falls first, the player stands: nothing is sent, no countdown. Then the player falls with
	## nobody standing: ONE line to him, the countdown 0x180 once, he is NOT stood up (no 0xF1 [him, 0]) when the old shrine respawn would have come, and the run leaves for map148
	## within shrine_respawn s. The next load is a new run: level 1, the kit's bar, no death penalty.
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes, Actor.game_s()])
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var p = Players.local().agent
	var kit := [346, 1, 331, 2]
	if wipe_at == 1:
		ok("the wipe sent the run to map148 (on %s)" % Game.zone, Game.zone == "map148")
		ok("a new run: level %d, the kit's bar %s, nothing learned beyond it (%s)" % [p.level, str(p.bar.slice(0, 5)), str(Game.me.learned)], p.level == 1 and p.bar.slice(0, 4) == kit and not p.bar.has(356))
		ok("no death penalty (%d)" % Game.me.dp, Game.me.dp == 0)
		wipe_fails += fails
		print("opengw demo: (test) %s" % ("PASS" if wipe_fails == 0 else "FAIL (%d)" % wipe_fails))
		return
	ok("on map146 (%s)" % Game.zone, Game.zone == "map146")
	for a in t.get_tree().get_nodes_in_group("actors"):
		if a.hostile:
			a.process_mode = Node.PROCESS_MODE_DISABLED
	p.set_level(3)
	p.grant_skills([356])
	p.set_dp(30, "wipe")
	var her = node.ally
	her.actor.global_position = p.global_position + Vector3(2.0, 0.0, 0.0)
	var m0 := log.size()
	her.actor.take_damage(int(her.actor.max_health) * 10, null)
	await _gwait(t, 3.0)
	var tick := log.slice(m0)
	ok("she is down and he stands: no run-over line, no countdown (%d lines, %d 0x180)" % [tick.filter(func(e): return e[0] == 0x5D and said_of(e[1]).contains("run is over")).size(), tick.filter(func(e): return e[0] == 0x180).size()],
		her.down and not p._dead and not tick.any(func(e): return e[0] == 0x5D and said_of(e[1]).contains("run is over")) and not tick.any(func(e): return e[0] == 0x180))
	m0 = log.size()
	var t0 := Actor.game_s()
	p.take_damage(int(p.max_health) * 10, null)
	await _gwait(t, 2.6)
	tick = log.slice(m0)
	var lines: Array = tick.filter(func(e): return e[0] == 0x5D).map(func(e): return said_of(e[1])).filter(func(x): return x.contains("run is over"))
	ok("the party is down: one line (%s)" % str(lines), lines.size() == 1)
	var cd: Array = tick.filter(func(e): return e[0] == 0x180)
	var dead_at: Array = tick.filter(func(e): return e[0] == 0x2D)
	var lag: float = cd[0][2] - dead_at[0][2] if not cd.is_empty() and not dead_at.is_empty() else -1.0
	ok("the countdown goes once, after the 0x2D: [literal label, 5, 0, ms left] as protocol notes and 7, %.2f s after the fall with %s ms (1.1-2.3 s, 10000 ms; %d sent)" % [lag, str(cd[0][1].decode_u32(255)) if not cd.is_empty() else "-", cd.size()],
		cd.size() == 1 and cd[0][1].decode_u16(6) == 0x108 and cd[0][1].decode_u8(250) == 5 and cd[0][1].decode_u32(251) == 0 and absi(cd[0][1].decode_u32(255) - 10000) < 50 and lag >= 1.0 and lag <= 2.4)
	await _gwait(t, t0 + Content.knob("shrine_respawn") - 1.0 - Actor.game_s())
	ok("no free respawn: he is still down and on map146 just before the old shrine respawn, no 0xF1 [him, 0] (%s)" % Game.zone, p._dead and Game.zone == "map146" and not log.slice(m0).any(func(e): return e[0] == 0xF1 and e[1].decode_u32(2) == int(Players.local().wire_agent) and e[1].decode_u32(6) == 0))
	wipe_at = 1
	wipe_fails = fails
	await _gwait(t, Content.knob("shrine_respawn") + 6.0)  # the reload frees this node; the next load's run goes on
	if not is_instance_valid(t) or Game.zone != "map146":
		return  # this coroutine outlived the reload (the new load's run reports)
	wipe_at = 0
	ok("the run left for map148 within shrine_respawn s (still on %s)" % Game.zone, false)
	print("opengw demo: (test) FAIL (%d)" % (wipe_fails + 1))


func spent(t, ally_falls: bool) -> void:
	## --demotest=spent (--look=hero_02, mods foes,heroes,bridge; milestone-7 fix round 2, death_mode run): her signet raises him once and is then spent for the area. He falls a second time with
	## her standing and the foes dead: nobody is capable of resurrection, so the shrine timer starts (the 0x180 countdown, the standard label, no run-over line) and he is on his feet at the
	## shrine when it ends, still on the stage. (Before: he lay dead for as long as she lived.) --demotest=spentwipe: she falls during his timer: the run is over (the wipe line, no shrine respawn for him).
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes, Actor.game_s()])
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var p = Players.local().agent
	for a in t.get_tree().get_nodes_in_group("actors"):
		if a.hostile:
			a.process_mode = Node.PROCESS_MODE_DISABLED
	var her = node.ally
	her.actor.global_position = p.global_position + Vector3(2.0, 0.0, 0.0)
	_res_ready(node)
	p.take_damage(int(p.max_health) * 10, null)
	var waited := 0.0
	while waited < 20.0 and p._dead:
		await _gwait(t, 0.5)
		waited += 0.5
	ok("the first fall: her signet raises him after %.1f s" % waited, not p._dead)
	var sk = her.actor.get_node("PartyAI").skills
	ok("her signet is spent for the area (recharge %s)" % str(sk._recharge.get(2, 0.0)), is_inf(float(sk._recharge.get(2, 0.0))))
	p._since_res = 1000.0
	p.untouchable = 0.0
	await _gwait(t, 1.0)
	var m0 := log.size()
	var t0 := Actor.game_s()
	p.take_damage(int(p.max_health) * 10, null)
	await _gwait(t, 2.8)
	var tick := log.slice(m0)
	var cd: Array = tick.filter(func(e): return e[0] == 0x180)
	ok("she stands, her signet is spent, the foes are dead: the countdown goes once (%d sent), the run-over line does not (%d)" % [cd.size(), tick.filter(func(e): return e[0] == 0x5D and said_of(e[1]).contains("run is over")).size()],
		p._dead and her.actor.alive() and cd.size() == 1 and cd[0][1].decode_u8(250) == int(node.cfg.death_countdown.kind) and not tick.any(func(e): return e[0] == 0x5D and said_of(e[1]).contains("run is over")))
	if ally_falls:
		her.actor.take_damage(int(her.actor.max_health) * 10, null)
		await _gwait(t, t0 + Content.knob("shrine_respawn") + 1.5 - Actor.game_s())
		tick = log.slice(m0)
		ok("she fell in his timer: the run-over line goes (%d), he is not raised at the shrine (dead %s, %d 0xF1)" % [tick.filter(func(e): return e[0] == 0x5D and said_of(e[1]).contains("run is over")).size(), str(p._dead), tick.filter(func(e): return e[0] == 0xF1 and e[1].decode_u32(2) == int(Players.local().wire_agent) and e[1].decode_u32(6) == 0).size()],
			p._dead and tick.filter(func(e): return e[0] == 0x5D and said_of(e[1]).contains("run is over")).size() == 1 and not tick.any(func(e): return e[0] == 0xF1 and e[1].decode_u32(2) == int(Players.local().wire_agent) and e[1].decode_u32(6) == 0))
		print("opengw demo: (test) %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
		return
	await _gwait(t, t0 + Content.knob("shrine_respawn") + 4.0 - Actor.game_s())
	ok("at the end of the timer he is on his feet, still on %s (dead %s)" % [Game.zone, str(p._dead)], not p._dead and Game.zone == "map146")
	print("opengw demo: (test) %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))


func dp(t) -> void:
	## --demotest=dp (--look=hero_02, mods foes,heroes,bridge; milestone-6): the death penalty is on in the run. He falls and her signet raises him: max health is 85% of the base and the client was
	## told (0x9F 42); a second death more than the grace after the raise is 70%; the cap (death_penalty_cap) holds it at 40% of the base.
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes, Actor.game_s()])
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var p = Players.local().agent
	for a in t.get_tree().get_nodes_in_group("actors"):
		if a.hostile:
			a.process_mode = Node.PROCESS_MODE_DISABLED
	var base: int = p.max_health
	ok("no penalty at the start (dp %d, max health %d)" % [Game.me.dp, base], Game.me.dp == 0 and base > 0)
	var cases := [[15, 85], [30, 70], [60, 40]]
	for c in cases:
		if c[0] == 60:
			p.set_dp(55, "dp")  # one death more than the cap
		p._since_res = 1000.0  # not within the grace of the last raise
		p.untouchable = 0.0
		_res_ready(node)  # the signet is once per area (its recharge is infinite after a use): this row is about the penalty, not the signet
		p.energy = p.max_energy
		var m0 := log.size()
		p.take_damage(int(p.max_health) * 10, null)
		var waited := 0.0
		while waited < 20.0 and p._dead:
			await t.get_tree().create_timer(0.5).timeout
			waited += 0.5
		await t.get_tree().create_timer(0.8).timeout
		var told: Array = log.slice(m0).filter(func(e): return e[0] == 0x9F and e[1].decode_u32(2) == 42 and e[1].decode_u32(6) == int(Players.local().wire_agent)).map(func(e): return e[1].decode_u32(10))
		var want := roundi(base * float(c[1]) / 100.0)
		ok("death to dp %d: up after %.1f s, dp %d, max health %d is %d%% of %d (%d), told %s" % [c[0], waited, Game.me.dp, p.max_health, c[1], base, want, str(told.slice(-1))], not p._dead and Game.me.dp == c[0] and absi(p.max_health - want) <= 1 and not told.is_empty() and absi(int(told[-1]) - want) <= 1)
	print("opengw demo: (test) %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))


func gateline(t) -> void:
	## --demotest=gateline (modules foes, heroes, bridge, devmenu, map146): gate_line_test's start (milestone's proof row): at 10 s she stands on the portal
	## to the city, her client body snapped there, the zone's foes alive: she does not zone, and her client gets the block's chat line.
	var r: Array = await _proof(t, "gate_line_test", 146)
	var br = r[0]
	var pl = t.m._player
	var foes := func(): return t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive()).size()
	var n0: int = r[1].filter(func(m): return m[0] == 0x5D).size()
	ok("foes alive in the zone (%d)" % foes.call(), foes.call() > 0)
	ok("the scenario runs with no failed step", await r[2].scenario("gate_line_test") == 0)
	await t.get_tree().create_timer(1.0).timeout
	var g: Array = t.m._portals.filter(func(p): return p.to == "map148")
	var at: Vector2 = Game.to_ref(pl.global_position)
	var d: float = at.distance_to(Vector2(g[0].ref_xy[0], g[0].ref_xy[1])) if g.size() == 1 else INF
	ok("she is on the portal to the city (%.0f u from its point, its radius %.0f) and still in %s" % [d, t.m.PORTAL_RANGE, Game.zone], d < t.m.PORTAL_RANGE and Game.zone == "map146")
	var snap: Array = r[1].filter(func(m): return m[0] == 0x2C and m[1].decode_u32(2) == int(Players.local().wire_agent))
	ok("her client body snaps there: 0x2C [her agent, %s]" % str(at), snap.size() == 1 and Vector2(snap[0][1].decode_float(6), snap[0][1].decode_float(10)).distance_to(at) < 1.0)
	var said := []
	for m in r[1].filter(func(m): return m[0] == 0x5D).slice(n0):
		said.append(said_of(m[1]))
	ok("her client gets the block's line once (%s)" % str(said), said == ["The foes here are still alive"])
	ok("no message broke a crash rule (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func deathcount(t) -> void:
	## --demotest=deathcount (modules foes, heroes, bridge, devmenu): death_count_test's start (milestone's proof row): at 4 s she falls with no foe
	## about; with her ally standing no countdown goes (B1-6: the run ends only on a wipe, demotest=wipe).
	var r: Array = await _proof(t, "death_count_test", 148)
	var br = r[0]
	var pl = t.m._player
	ok("she stands before the step (%d of %d)" % [pl.health, pl.max_health], pl.health > 0 and not pl.get("_dead"))
	ok("the scenario runs with no failed step", await r[2].scenario("death_count_test") == 0)
	ok("she has fallen (dead %s)" % pl.get("_dead"), pl.get("_dead") == true)
	var n0: int = r[1].filter(func(m): return m[0] == 0x180).size()
	await t.get_tree().create_timer(2.0).timeout
	ok("no countdown while her ally stands (%d 0x180: B1-6, a run ends only when the whole party is down; the wipe row has the countdown)" % (r[1].filter(func(m): return m[0] == 0x180).size() - n0), r[1].filter(func(m): return m[0] == 0x180).size() - n0 == 0)
	ok("no message broke a crash rule (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func names(t) -> void:
	## g3 nameplates (--demotest=names, modules foes, heroes, bridge, chests: no waves): a foe's 0x56 and a container's 0x107 carry the name words of its model file or
	## gadget file (bridge name_words: the row, user://name_words.json over it); a file with no words, or with words the wire refuses, carries npc_name.
	## g4: a container whose file has no words carries its gadget row's name as a literal: the shell, the barrel and the locked chest (its own index) each their own;
	## a name over 28 characters, or cfg.names.on false, gives npc_name.
	var br = t.m.get_node("Bridge")
	var cn = t.m.get_node("Chests")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	var file_of := func(a) -> int: return int(Content.data("models").get(String(a.get_meta("model", a.id)), {}).get("model", 0))
	var foe_w := [0x108, 0x107, 0x41, 0x42, 0x1]  # test words, not a name
	var foe_name: Array = Array(br.cfg.npc_name).map(func(x): return int(x))
	var box_w := [0x108, 0x107, 0x43, 0x44, 0x45, 0x1]
	var put := func(d: Dictionary) -> void:
		var f := FileAccess.open("user://name_words.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(d))
		f.close()
		br._words = null
	var models: Array = []  # without the waves module every placed foe goes out at the world's start
	for a in t.get_tree().get_nodes_in_group("actors"):
		if a.hostile and a.alive() and file_of.call(a) > 0 and not file_of.call(a) in models:
			models.append(file_of.call(a))
	var bad := {"999": [0x108, 0x107, 1, 2, 3, 4, 5, 0x1], "991": 264, "992": [[0x108, 0x107], 0x1], "993": [0x108, "A", 0x1], "994": [], "995": [0x108, 0x10000, 0x1], "996": [0x108, 1.5, 0x1], "997": [0x41, 0x1]}  # rev: a hand-edited file's typos
	var bad_gadget := {"991": "Box", "992": {"a": 1}}
	put.call({"model": bad.merged({str(models[0]): foe_w}), "gadget": bad_gadget.merged({"990": box_w})})
	var m := log.size()
	br.fake_ready(1)
	await t.get_tree().create_timer(3.0).timeout
	var words := func(b: PackedByteArray, at: int) -> Array: return range(b.decode_u32(at)).map(func(i): return b.decode_u16(at + 4 + 2 * i))
	var npcs: Array = log.slice(m).filter(func(e): return e[0] == 0x56 and e[1].decode_u32(6) in models)
	var named: Array = npcs.filter(func(e): return e[1].decode_u32(6) == models[0])
	var rest: Array = npcs.filter(func(e): return e[1].decode_u32(6) != models[0])
	ok("a foe whose model file has words shows them (model %d: %s)" % [models[0], str(named.map(func(e): return words.call(e[1], 28)))],
		not named.is_empty() and named.all(func(e): return words.call(e[1], 28) == foe_w))
	ok("a foe whose model has none shows npc_name (%d 0x56s of models %s)" % [rest.size(), str(models.slice(1))],
		not rest.is_empty() and rest.all(func(e): return words.call(e[1], 28) == foe_name))
	var boxes: Array = log.filter(func(e): return e[0] == 0x107)
	var spelled := func(text: String) -> Array:  # the literal's words, built here from the text: 0x108, 0x107, each character, 0x1
		var v := [0x108, 0x107]
		for i in text.length():
			v.append(text.unicode_at(i))
		return v + [0x1]
	var kinds := {"the shell": cn.cfg.gadget, "the barrel": cn.cfg.barrels.gadget, "the locked chest": cn.cfg.gadget.merged(cn.cfg.locked.get("gadget", {}), true)}
	var shown := {}
	for k in kinds:
		shown[k] = boxes.filter(func(e): return e[1].decode_u32(2) == int(kinds[k].index) and e[1].decode_u32(6) == int(kinds[k].file)).map(func(e): return words.call(e[1], 15))
	ok("g4: the shell, the barrel and the locked chest each show their row's name, one 0x107 each (%s)" % str(shown),
		cn.chests.any(func(c): return c.locked and c.agent > 0) and kinds.keys().all(func(k): return shown[k] == [spelled.call(String(kinds[k].get("name", "")))])
		and shown["the shell"] != shown["the locked chest"])
	ok("a gadget file's words go before its row's name, a name of 28 characters goes, one of 29 gives npc_name",
		br.name_words("gadget", 990, "Shell") == box_w and br.name_words("gadget", 0, "x".repeat(28)) == spelled.call("x".repeat(28))
		and br.name_words("gadget", 0, "x".repeat(29)) == br.cfg.npc_name)
	var m2 := log.size()  # cfg.names.on false (the way back): a container's 0x107 carries npc_name
	cn.wire.named = false
	br.wire.gadgets.erase(int(cn.cfg.barrels.gadget.index))
	cn.wire.remove(cn.wire.spawn_gadget(cn.barrels[0].at, cn.cfg.barrels.gadget))
	var off: Array = log.slice(m2).filter(func(e): return e[0] == 0x107).map(func(e): return words.call(e[1], 15))
	cn.wire.named = true
	ok("names.on false: the barrel's 0x107 again shows npc_name (%s)" % str(off), off == [foe_name])
	ok("words the wire would refuse or a wrong shape give npc_name (%s)" % str(bad.keys() + bad_gadget.keys()),
		bad.keys().all(func(k): return br.name_words("model", int(k)) == br.cfg.npc_name) and bad_gadget.keys().all(func(k): return br.name_words("gadget", int(k)) == br.cfg.npc_name))
	DirAccess.remove_absolute("user://name_words.json")
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func _shrine_setup(t, kind: String) -> Array:
	## The G5/G6 rows' start: the bridge up, every foe dead (a shrine stands by a group's spot), she by the shrine of this kind with no walk owed. [bridge, log, the shrine or null]
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready(1)
	await t.get_tree().create_timer(1.0).timeout
	var pl = lk(br).e.agent
	for a in t.get_tree().get_nodes_in_group("actors").filter(func(x): return x.hostile and x.alive()):
		a.take_damage(a.health + 100000, pl)
	var ev = t.m.get_meta("boss_event") if t.m.has_meta("boss_event") else null
	var sh = br.shrine
	var kinds: Array = sh.ups.map(func(u): return String(u.row.kind))
	var apart: bool = sh.ups.all(func(u): return sh.ups.all(func(o): return o == u or o.at.distance_to(u.at) > 2.0 * float(br.cfg.shrine.range)))
	var er: Dictionary = Content.value("demo_foes", {}).get("event", {})
	ok("one shrine of each kind stands (%s), each one 0x20, apart, the two others by spots the generator's event offers (%d, the row's extra %s)" % [str(kinds), ev.spots.size() if ev != null else -1, str(er.get("extra"))],
		ev != null and kinds == ["boss", "chance", "blood"] and apart and ev.spots.size() == int(er.get("extra", -1))
		and sh.ups.all(func(u): return log.filter(func(e): return e[0] == 0x20 and e[1].decode_u32(2) == u.id).size() == 1))
	var mine: Array = sh.ups.filter(func(u): return u.row.kind == kind)
	if ev == null or mine.is_empty():
		return [br, log, null]
	pl.global_position = ev.spots[kinds.find(kind) - 1]
	pl.velocity = Vector3.ZERO
	br._datagram(tg(dg(0x28, [])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	return [br, log, mine[0]]


func _shrine_click(t, br, log: Array, u: Dictionary, press := true) -> bool:
	## A double click on shrine u (0x39), and its box's one button pressed (0x3B). True: the box came with that button.
	var m := log.size()
	var id: int = int(br.cfg.shrine.base) + br.cfg.shrine.rows.find(u.row)
	br._datagram(tg(dg(0x39, [["u", u.id], ["b", 0]])), Actor.game_s())
	await t.get_tree().create_timer(0.2).timeout
	var box: bool = log.slice(m).filter(func(e): return e[0] == 0x81 and e[1].decode_u32(2) == u.id).size() == 1 and log.slice(m).filter(func(e): return e[0] == 0x7E).size() == 1
	if press:
		br._datagram(tg(dg(0x3B, [["u", id]])), Actor.game_s())
		await t.get_tree().create_timer(0.2).timeout
	return box


func shrinechance(t) -> void:
	## --demotest=shrinechance (G5, author 8 Nov: "pay gold at a statue, random tome / rune / nothing, price rises"): the shrine of chance takes its price in gold and gives one of the
	## three outcomes of one roll of the drops path; the price rises by the row's rise with every use of the run; with too little gold it takes nothing.
	var s: Array = await _shrine_setup(t, "chance")
	var br = s[0]
	var log: Array = s[1]
	if s[2] == null:
		return
	var u: Dictionary = s[2]
	var row: Dictionary = u.row
	var st = lk(br).e.state
	var pl = lk(br).e.agent
	var Drops = load("res://drops.gd")
	var chests = t.m.get_node_or_null("Chests")
	var ground := func() -> int: return (chests.floor_items.size() if chests != null else 0) + t.m.get_children().filter(func(c): return c.get_script() == load("res://loot.gd")).size()
	ok("the roll's bands, by the drops path: a tome below the tome share, then a rune, then nothing (%s)" % str([0.0, 0.3, 0.7].map(func(r): return Drops.shrine(r, 0.25, 0.35)).map(func(g): return "nothing" if g.is_empty() else String(g[0]).get_slice(":", 0))),
		Drops.shrine(0.0, 0.25, 0.35) == ["tome", 1] and Drops.shrine(0.3, 0.25, 0.35).size() == 2 and Drops.shrine(0.3, 0.25, 0.35) != ["tome", 1] and Drops.shrine(0.3, 0.25, 0.35) == Drops.rune(0.05 / 0.35) and Drops.shrine(0.7, 0.25, 0.35) == [])
	st.gold = int(row.price) - 1
	var owed0: int = st.tomes_owed
	var g0: int = ground.call()
	var m := log.size()
	var box: bool = await _shrine_click(t, br, log, u)
	ok("a click opens its box with one button; with %d gold (price %d) the press takes nothing and gives nothing, and she is told" % [int(st.gold), int(row.price)],
		box and st.gold == int(row.price) - 1 and st.shrine_uses == 0 and st.tomes_owed == owed0 and ground.call() == g0 and log.slice(m).any(func(e): return e[0] == 0x5D))
	st.gold = 100000
	var seen := {}
	var right := true
	var paid: Array = []
	for i in 12:
		var state: int = Game.rng.state
		var want: Array = Drops.shrine(Game.roll(), float(row.tome), float(row.rune))
		Game.rng.state = state  # the same roll again for the shrine
		var gold: int = st.gold
		var owed: int = st.tomes_owed
		var on: int = ground.call()
		await _shrine_click(t, br, log, u)
		var k := "nothing" if want.is_empty() else "tome" if want[0] == "tome" else "rune"
		seen[k] = int(seen.get(k, 0)) + 1
		paid.append(gold - int(st.gold))
		right = right and st.tomes_owed - owed == int(k == "tome") and ground.call() - on == int(k == "rune")
	ok("12 uses: each takes its price and gives what its one roll says, a tome (one more owed), a rune (one more on the ground) or nothing: %s" % str(seen), right and seen.size() == 3 and st.shrine_uses == 12)
	ok("the price rises by %d with each use of the run, from %d: paid %s" % [int(row.rise), int(row.price), str(paid)], range(12).all(func(i): return paid[i] == int(row.price) + int(row.rise) * i) and int(row.rise) > 0)
	var gold1: int = st.gold
	pl.start_emote("kneel")
	await t.get_tree().create_timer(0.6).timeout
	ok("a kneel by it takes the offer once, with no box (%d gold, the 13th price)" % (gold1 - int(st.gold)), gold1 - int(st.gold) == int(row.price) + int(row.rise) * 12 and st.shrine_uses == 13)


func shrineblood(t) -> void:
	## --demotest=shrineblood (G6, author 8 Nov: "take 15% Death Penalty (up to 60) for a tome"): the shrine of blood adds the row's Death Penalty, by the death's own store (max health
	## falls), and gives a tome; it stops at the knob's cap and refuses there.
	var s: Array = await _shrine_setup(t, "blood")
	var br = s[0]
	var log: Array = s[1]
	if s[2] == null:
		return
	var u: Dictionary = s[2]
	var row: Dictionary = u.row
	var st = lk(br).e.state
	var pl = lk(br).e.agent
	var cap := int(Content.knob("death_penalty_cap"))
	pl.set_dp(0, "test")
	var hp0: int = pl.max_health
	var owed0: int = st.tomes_owed
	var box: bool = await _shrine_click(t, br, log, u, false)
	ok("a click opens its box with one button; unpressed, nothing is taken (death penalty %d%%)" % int(pl.vit.dp), box and pl.vit.dp == 0 and st.tomes_owed == owed0)
	br._datagram(tg(dg(0x3B, [["u", int(br.cfg.shrine.base) + br.cfg.shrine.rows.find(row)]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("the press: death penalty %d%% (the row's %d), max health %d -> %d, one tome owed" % [int(pl.vit.dp), int(row.dp), hp0, pl.max_health], pl.vit.dp == int(row.dp) and int(row.dp) == 15 and pl.max_health < hp0 and st.tomes_owed == owed0 + 1)
	pl.set_dp(cap - 10, "test")
	pl.start_emote("kneel")
	await t.get_tree().create_timer(0.6).timeout
	ok("a kneel at %d%%: one use, up to the cap %d and no further (%d%%), a tome" % [cap - 10, cap, int(pl.vit.dp)], pl.vit.dp == cap and cap == 60 and st.tomes_owed == owed0 + 2)
	pl.stand("test")
	await t.get_tree().create_timer(0.3).timeout
	var m := log.size()
	await _shrine_click(t, br, log, u)
	pl.start_emote("kneel")
	await t.get_tree().create_timer(0.6).timeout
	ok("at the cap it refuses, by the press and by a kneel: %d%%, no tome, and she is told" % int(pl.vit.dp), pl.vit.dp == cap and st.tomes_owed == owed0 + 2 and log.slice(m).filter(func(e): return e[0] == 0x5D).size() == 2)


func shrinegate(t) -> void:
	## --demotest=shrinegate (G9 fix round 1, a waves stage): with every foe dead and the shrine untouched the way on stays shut (the boss cannot be skipped); the
	## event, then the boss's kill, opens it and brings the Reaper.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	br.wire.sink = func(_h: int, _b: PackedByteArray) -> void: pass
	br.fake_ready(1)
	await t.get_tree().create_timer(1.0).timeout
	var pl = lk(br).e.agent
	var foes := func() -> Array: return t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	var ev = t.m.get_meta("boss_event") if t.m.has_meta("boss_event") else null
	var n0: int = foes.call().size()
	for a in foes.call():
		a.take_damage(a.health + 100000, pl)
	await t.get_tree().create_timer(0.5).timeout
	ok("the portal rule is on, the stage has a boss event, and every one of its %d foes is dead (%d alive)" % [n0, foes.call().size()], bool(Content.value("portal_block_while_foes")) and ev != null and n0 > 0 and foes.call().is_empty())
	if ev == null:
		return
	ok("every foe dead, the shrine untouched: no way on, no Reaper", not t.m._portal_open("map161", pl) and br.reaper < 0 and ev.t0 < 0.0)
	ev.gap = 1.0  # the test's own gap
	pl.global_position = ev.shrine_w
	pl.velocity = Vector3.ZERO
	br._datagram(tg(dg(0x28, [])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	pl.start_emote("kneel")
	await t.get_tree().create_timer(float(ev.waves) + 1.0).timeout
	ok("the kneel brought the waves and the boss (%d foes), still no way on" % foes.call().size(), ev.over() and not t.m._portal_open("map161", pl))
	for a in foes.call().filter(func(x): return not x.has_meta("boss")):
		a.take_damage(a.health + 100000, pl)
	await t.get_tree().create_timer(0.3).timeout
	ok("every foe but the boss dead: no way on", foes.call().size() == 1 and not t.m._portal_open("map161", pl))
	for a in foes.call():
		a.take_damage(a.health + 100000, pl)
	await t.get_tree().create_timer(0.6).timeout
	ok("the boss's kill: the Reaper (agent %d) and the way on" % br.reaper, br.reaper > 0 and t.m._portal_open("map161", pl))


func shrine(t, click := false, quest := false) -> void:
	## --demotest=shrine (G9, author 8 Nov: "Boss event = kneel at a shrine"): the stage's boss group is not placed at load, a shrine npc stands by the boss spot; a double click on it
	## (0x39) or the kneel emote starts the event only within its range, once: the stage's own waves at the boss spot, then the boss group; the boss's kill brings the Reaper.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready(1)
	await t.get_tree().create_timer(1.0).timeout
	var pl = lk(br).e.agent
	var foes := func() -> Array: return t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive())
	var ev = t.m.get_meta("boss_event") if t.m.has_meta("boss_event") else null
	var er: Dictionary = Content.value("demo_foes", {}).get("event", {})
	ok("no boss before the kneel: no hostile with the boss mark at load (%d), and the stage holds a boss event" % foes.call().filter(func(a): return a.has_meta("boss")).size(),
		ev != null and foes.call().all(func(a): return not a.has_meta("boss")) and ev.t0 < 0.0 and not ev.over())
	if ev == null:
		return
	var sh = br.shrine
	var up := log.filter(func(e): return e[0] == 0x20 and e[1].decode_u32(2) == sh.id)
	ok("a shrine npc stands %.0f u off the boss spot (the row's %s), toward the arrival: one 0x20 for agent %d" % [ev.shrine.distance_to(ev.at), str(er.get("shrine_off")), sh.id],
		sh.id > 0 and up.size() == 1 and ev.shrine.distance_to(ev.at) > 100.0 and ev.shrine.distance_to(ev.at) <= float(er.shrine_off) + 200.0)
	ok("the event's numbers are the row's (%d waves, %.0f s apart)" % [ev.waves, ev.gap], ev.waves == int(er.waves) and ev.gap == float(er.gap_s) and ev.waves >= 1)
	var far: float = Game.to_ref(pl.global_position).distance_to(ev.shrine)
	br._datagram(tg(dg(0x39, [["u", sh.id], ["b", 0]])), Actor.game_s())
	pl.start_emote("kneel")
	await t.get_tree().create_timer(0.5).timeout
	ok("a click and a kneel %.0f u from the shrine (range %s) start nothing" % [far, str(br.cfg.shrine.range)], far > float(br.cfg.shrine.range) and ev.t0 < 0.0 and ev.born == 0)
	pl.stand("test")
	var m := log.size()
	var before: int = foes.call().size()
	ev.gap = 2.0  # the test's own gap (the row's is checked above)
	if click:  # --demotest=shrineclick: the click is still owed (the client walks her there), so arriving starts it
		pl.global_position = ev.shrine_w
		pl.velocity = Vector3.ZERO
	else:
		pl.global_position = ev.shrine_w
		pl.velocity = Vector3.ZERO
		br._datagram(tg(dg(0x28, [])), Actor.game_s())  # the walk to it is cancelled: she stands by it with no click owed
		await t.get_tree().create_timer(0.5).timeout
		ok("standing by the shrine alone starts nothing", ev.t0 < 0.0)
		m = log.size()
		ok("she kneels (the emote: %s)" % pl.emote, pl.start_emote("kneel") == "" and pl.emote == "kneel")
	await t.get_tree().create_timer(0.6).timeout
	var w0: Array = foes.call().filter(func(a): return a.has_meta("event"))
	ok("the %s starts the event (she is %.0f u from the shrine):" % ["click, once she is there," if click else "kneel", Game.to_ref(pl.global_position).distance_to(ev.shrine)] + " its line on the wire, wave 1 born at the boss spot (%d foes, %.0f u from it at most), no boss yet" % [w0.size(), w0.map(func(a): return Game.to_ref(a.global_position).distance_to(ev.at)).max() if w0 else -1.0],
		ev.t0 >= 0.0 and ev.born == 1 and not w0.is_empty() and foes.call().size() == before + w0.size() and log.slice(m).any(func(e): return e[0] == 0x5D)
		and w0.all(func(a): return Game.to_ref(a.global_position).distance_to(ev.at) < 600.0) and foes.call().all(func(a): return not a.has_meta("boss")))
	ok("the wave comes for the party (target set, no leash)", w0.all(func(a): return a.leash == 0.0 and a.target != null))
	var t0: float = ev.t0
	br._datagram(tg(dg(0x39, [["u", sh.id], ["b", 0]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("a second start is refused (once per stage)", ev.t0 == t0 and ev.born == 1)
	await t.get_tree().create_timer(2.2).timeout
	ok("wave 2 after the gap, still no boss (%d born)" % ev.born, ev.born == 2 and not ev.over() and foes.call().all(func(a): return not a.has_meta("boss")))
	await t.get_tree().create_timer(2.4).timeout
	var bosses: Array = foes.call().filter(func(a): return a.has_meta("boss"))
	ok("then the boss, last: the boss group is born at the boss spot (%d bosses in a group of %d)" % [bosses.size(), ev.boss.size()],
		ev.over() and bosses.size() == 1 and ev.boss.has(bosses[0]) and Game.to_ref(bosses[0].global_position).distance_to(ev.at) < 600.0)
	if bosses.is_empty():
		return
	await t.get_tree().create_timer(0.5).timeout
	ok("the boss reaches the client as a foe born late does (its agent registered)", br.agents.values().any(func(e): return e.actor == bosses[0]))
	ok("no Reaper before the kill", br.reaper < 0)
	bosses[0].take_damage(bosses[0].health + 100000, pl)
	await t.get_tree().create_timer(0.6).timeout
	ok("the kill gives the Reaper (agent %d, its 0x20 sent)" % br.reaper, br.reaper > 0 and log.any(func(e): return e[0] == 0x20 and e[1].decode_u32(2) == br.reaper))
	if quest:  # --demotest=shrinequest (chests: the boss task; rev tb5, coordinator 17:11Z): the boss born by the event, after the quests loaded, credits slay_boss
		var task: Node = t.get_tree().get_nodes_in_group("quests")[0]
		var q: Dictionary = task.quests.filter(func(r): return r.id == "slay_boss")[0]
		await t.get_tree().create_timer(1.0).timeout
		ok("the event's boss (born after the quests loaded) credits slay_boss: its REWARD is owed (%s, owing %s)" % [task.state(q).state, str(br.quests.owing(lk(br)))],
			task.state(q).state == "turn_in" and br.quests.owing(lk(br)))


func cap_ledger(t) -> void:
	## --demotest=capledger (L3, author 11-11 "tomes and ledger"; --look=hero_02, a warrior): the signet offers a dead boss's skill of ANOTHER profession than hers (a monk's), a pick takes it into the signet's slot and into the account ledger
	## (the file too), and the next run's ledger, read again from the file, holds it. Its own ledger file: the seat's real one is never touched.
	var Ledger = preload("res://modules/bridge/ledger.gd")
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready(1)
	await t.get_tree().create_timer(2.0).timeout
	var path := "user://capledger.json"
	var abs_path := ProjectSettings.globalize_path(path)
	DirAccess.remove_absolute(abs_path)
	Ledger.override_path = path
	Ledger.loaded = false
	Ledger.skills = []
	Ledger.ensure()
	var k = lk(br)
	var st = k.e.state
	var p = k.e.agent
	var pl = t.m._player
	var cap := int(br.cfg.capture.base)
	var mine: Array = Game.professions()
	var other := 0  # a monk elite no starter row holds: her profession is not its
	for id in Content.profession_skills(3):
		if Content.elite(int(id)) and not Ledger.has(int(id)) and not 3 in mine:
			other = int(id)
			break
	ok("a skill of another profession than hers (%s) outside the ledger to take: %d" % [str(mine), other], other > 0 and not Ledger.has(other))
	var slot := 4
	while p.bar.size() < 8:
		p.bar.append(0)
	p.bar[slot] = 3
	st.learned.append(3)
	var boss: Node = t.get_tree().get_nodes_in_group("actors").filter(func(x): return x.hostile and x != pl and x.alive() and br.agents.has(x.get_instance_id()))[0]
	boss.set_meta("boss", true)
	if boss.has_node("Skills"):
		boss.get_node("Skills").bar = [other]
	boss.set_meta("creature", 1473)  # the bar read at death is `bar` (a generated boss's), else the creature's: the bar names the monk skill
	if boss.get("bar") is Array:
		boss.bar = [other]
	pl.global_position = boss.global_position + Vector3(1.5, 0.0, 0.0)
	boss.take_damage(int(boss.max_health) * 10, pl)
	await t.get_tree().create_timer(0.5).timeout
	var m := log.size()
	p.energy = p.max_energy
	br._datagram(tg(press_dg(3, 0, 40)), Actor.game_s())
	var w := 0.0
	while w < 6.0 and log.slice(m).filter(func(e): return e[0] == 0x7E and e[1].decode_u32(263) >= cap).is_empty():
		await t.get_tree().create_timer(0.25).timeout
		w += 0.25
	var bt: Array = log.slice(m).filter(func(e): return e[0] == 0x7E and e[1].decode_u32(263) >= cap).map(func(e): return e[1].decode_u32(263) - cap)
	ok("the signet's box offers the boss's skill of another profession (buttons %s, %d among them)" % [str(bt), other], bt.has(other))
	m = log.size()
	br._datagram(tg(dg(0x3B, [["u", cap + other]])), Actor.game_s())
	await t.get_tree().create_timer(0.4).timeout
	ok("spec (1): off her professions the pick goes to the ledger only: not on the bar, not learned, the signet's slot %d empty (bar %s)" % [slot, str(p.bar.slice(0, 5))],
		not p.bar.has(other) and not st.learned.has(other) and p.bar[slot] == 0 and not p.bar.has(3) and not st.learned.has(3))
	ok("the client is told the signet left (0xDE [3], 0xD9 [agent, %d, 0, 0]) and is taught nothing (no 0xDC [%d])" % [slot, other], log.slice(m).any(func(e): return e[0] == 0xDE and e[1].decode_u16(2) == 3)
		and log.slice(m).any(func(e): return e[0] == 0xD9 and e[1].decode_u8(6) == slot and e[1].decode_u16(7) == 0) and not log.slice(m).any(func(e): return e[0] == 0xDC and e[1].decode_u16(2) == other))
	var d = JSON.parse_string(FileAccess.get_file_as_string(abs_path))
	ok("it is in the ledger and in its file now (%d skills)" % Ledger.skills.size(), Ledger.has(other) and d is Dictionary and d.skills.map(func(i): return int(i)).has(other))
	# spec (2): the slot takes it when she can use it: the same skill with monk her secondary
	st.secondary = 3
	p.bar[slot] = 3
	st.learned.append(3)
	await t.get_tree().create_timer(3.0).timeout  # the signet's recharge
	p.energy = p.max_energy
	m = log.size()
	br._datagram(tg(press_dg(3, 0, 40)), Actor.game_s())
	w = 0.0
	while w < 6.0 and log.slice(m).filter(func(e): return e[0] == 0x7E and e[1].decode_u32(263) >= cap).is_empty():
		await t.get_tree().create_timer(0.25).timeout
		w += 0.25
	br._datagram(tg(dg(0x3B, [["u", cap + other]])), Actor.game_s())
	await t.get_tree().create_timer(0.4).timeout
	ok("spec (2): with monk her secondary the pick is in slot %d, learned, the signet gone (bar %s)" % [slot, str(p.bar.slice(0, 5))], p.bar[slot] == other and st.learned.has(other) and not p.bar.has(3))
	Ledger.loaded = false  # the next run: the ledger read again from the file
	Ledger.skills = []
	Ledger.ensure()
	ok("the next run's ledger holds it (%d skills)" % Ledger.skills.size(), Ledger.has(other))
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())
	Ledger.override_path = ""


func capsig(t) -> void:
	## --demotest=capsig (milestone, the loop "boss dies, elite captured"; --look=hero_02, the kit 346 1 331 and the hammer): the stage's first chest also holds Signet of Capture (skill 3) in her next empty slot,
	## once; used near the dead boss it offers the boss row's elite for a warrior (379); the pick puts it where the signet was, learned, with the signet gone and the elite's xp; the elite stays for the next run.
	var node = t.m.get_node("Chests")
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready(1)
	await t.get_tree().create_timer(2.0).timeout
	var k = lk(br)
	var st = k.e.state
	var p = k.e.agent
	var pl = t.m._player
	var pid := int(k.e.wire_agent)
	var cap := int(br.cfg.capture.base)
	ok("her bar is the kit %s and she holds no signet" % str(p.bar.slice(0, 4)), p.bar.slice(0, 4) == [346, 1, 331, 2] and not p.bar.has(3) and not st.learned.has(3))
	var click := func(i: int) -> void:
		pl.global_position = node.chests[i].at
		br._datagram(tg(dg(0x3F, [["u", node.chests[i].agent], ["b", 0]])), Actor.game_s())
	var m := log.size()
	click.call(0)
	await t.get_tree().create_timer(0.4).timeout
	var slot: int = p.bar.find(3)
	var tick := log.slice(m)
	ok("the first chest also gives the signet: slot %d (shown %d), 0xDC [3, 1] and 0xD9 [agent, %d, 3, 0] sent, learned" % [slot, slot + 1, slot],
		slot == 4 and st.learned.has(3) and tick.any(func(e): return e[0] == 0xDC and e[1].decode_u16(2) == 3) and tick.any(func(e): return e[0] == 0xD9 and e[1].decode_u8(6) == slot and e[1].decode_u16(7) == 3))
	m = log.size()
	click.call(1)
	await t.get_tree().create_timer(0.4).timeout
	ok("a second chest gives none (the bar holds %d signet, %d 0xDC for it)" % [p.bar.count(3), log.slice(m).filter(func(e): return e[0] == 0xDC and e[1].decode_u16(2) == 3).size()], p.bar.count(3) == 1 and log.slice(m).filter(func(e): return e[0] == 0xDC and e[1].decode_u16(2) == 3).is_empty())
	var boss: Node = t.get_tree().get_nodes_in_group("actors").filter(func(x): return x.hostile and x != pl and x.alive() and br.agents.has(x.get_instance_id()))[0]
	boss.set_meta("boss", true)
	if boss.has_node("Skills"):
		boss.get_node("Skills").bar = Array(Content.foe_source("creatures", null, {}).monsters["1473"].skills).map(func(i): return int(i))  # its own bar, as the foes module arms a generated boss (foe_ai)
	boss.set_meta("creature", 1473)  # a warrior boss of the foes module's boss row: two real elites, 329 and 389
	pl.global_position = boss.global_position + Vector3(1.5, 0.0, 0.0)
	boss.take_damage(int(boss.max_health) * 10, pl)
	await t.get_tree().create_timer(0.5).timeout
	st.tomes_owed = 0  # the first chest's regular tome is not this claim's
	br._datagram(tg(dg(0x5A, [])), Actor.game_s())  # its dialog closed (Cancel), as the client does before the boss: one dialog up at a time (rev)
	br.tomes.box(k, Actor.game_s())  # the next load: the boss's elite tome dialog (spec), its first card picked
	await t.get_tree().create_timer(0.4).timeout
	br._datagram(tg(dg(0x5B, [["u", int(st.tome_cards[0]) if not st.tome_cards.is_empty() else 0]])), Actor.game_s())
	await t.get_tree().create_timer(0.4).timeout
	var dropped: Array = st.learned.filter(func(e): return Content.elite(int(e)) and not [346, 1, 331, 2, 3].has(e))  # milestone (author 11-08): the boss's elite tome of HER profession (built: 379), learned at death into the next empty slot
	var left := 389  # the boss's exact elite, which only the signet takes
	ok("the boss dropped one elite tome from the ledger (learned %s, on her bar) and the signet is still there (slot %d)" % [str(dropped), p.bar.find(3)], dropped.size() == 1 and preload("res://modules/bridge/ledger.gd").skills.has(int(dropped[0])) and p.bar.has(dropped[0]) and p.bar[slot] == 3)  # B1-7: the draw hashes the skills learned so far, and the kit now learns one more: 364 or 379, both her usable elites
	p.energy = p.max_energy
	m = log.size()
	br._datagram(tg(press_dg(3, 0, 40)), Actor.game_s())
	var w := 0.0
	while w < 6.0 and log.slice(m).filter(func(e): return e[0] == 0x7E and e[1].decode_u32(263) >= cap).is_empty():
		await t.get_tree().create_timer(0.25).timeout
		w += 0.25
	var bt: Array = log.slice(m).filter(func(e): return e[0] == 0x7E and e[1].decode_u32(263) >= cap).map(func(e): return e[1].decode_u32(263) - cap)
	ok("used by the dead boss the signet opens its box: buttons (skill ids) %s, its exact elites %d and 329 among them" % [str(bt), left], bt.has(left) and bt.has(329))
	var xp0 := int(st.xp)
	m = log.size()
	br._datagram(tg(dg(0x3B, [["u", cap + left]])), Actor.game_s())
	await t.get_tree().create_timer(0.4).timeout
	var got := log.slice(m)
	ok("the pick: %d is in slot %d where the signet was, learned, the signet gone (bar %s, learned %s)" % [left, slot, str(p.bar.slice(0, 5)), str(st.learned)], p.bar[slot] == left and st.learned.has(left) and not st.learned.has(3) and not p.bar.has(3))
	ok("the client is told: 0xDE [3], 0xDC [%d, 1], 0xD9 [agent, %d, %d, 0], 0x1C" % [left, slot, left], got.any(func(e): return e[0] == 0xDE and e[1].decode_u16(2) == 3) and got.any(func(e): return e[0] == 0xDC and e[1].decode_u16(2) == left)
		and got.any(func(e): return e[0] == 0xD9 and e[1].decode_u8(6) == slot and e[1].decode_u16(7) == left) and got.any(func(e): return e[0] == 0x1C and e[1].decode_u16(2) == left))
	await t.get_tree().create_timer(0.6).timeout
	ok("an elite pays xp: %d before, %d after (250 a level)" % [xp0, int(st.xp)], int(st.xp) - xp0 >= 250 * int(p.level))
	# spec (3): two elites last that zone; the next load asks which one stays (one elite on a bar), the other stays learned and in the ledger
	var two: int = int(dropped[0])
	ok("two elites on her bar for the rest of the zone (%d, %d; bar %s)" % [two, left, str(p.bar)], p.bar.has(two) and p.bar.has(left))
	var keep := int(br.cfg.capture.keep)
	var keeps := func(from: int) -> Array: return log.slice(from).filter(func(e): return e[0] == 0x7E and e[1].decode_u32(263) >= keep and e[1].decode_u32(263) < keep + 0x4000).map(func(e): return e[1].decode_u32(263) - keep)
	# one box at a time (coordinator 15:49Z): a REWARD and a tome owed at that load: the REWARD's box first, then the keep box, then the tome's dialog, then the hub
	var qn: Node = t.get_tree().get_nodes_in_group("quests")[0]
	var rq: Dictionary = qn.quests.filter(func(r): return r.has("wire_id"))[0]
	qn.state(rq).state = "turn_in"
	st.tomes_owed = 1
	st.carry["onward"] = true  # the same run's next stop
	m = log.size()
	br._go(k, Actor.game_s())
	var reward_id := 0x800000 | int(rq.wire_id) << 8 | int(br.cfg.quest_wire.reward.action)
	ok("the next load with a REWARD owed: its box, no keep box, no tome dialog (keep %s, 0xD4 %d)" % [str(keeps.call(m)), log.slice(m).filter(func(e): return e[0] == 0xD4).size()],
		log.slice(m).any(func(e): return e[0] == 0x7E and e[1].decode_u32(263) == reward_id) and keeps.call(m).is_empty() and not log.slice(m).any(func(e): return e[0] == 0xD4))
	m = log.size()
	br._datagram(tg(dg(0x3B, [["u", reward_id]])), Actor.game_s())
	await t.get_tree().create_timer(1.5).timeout  # the poll runs: it opens no tome dialog and no hub box over the keep box
	ok("the REWARD's pick opens the keep box, one button per elite on her bar (%s), no tome dialog and no hub box over it (0xD4 %d)" % [str(keeps.call(m)), log.slice(m).filter(func(e): return e[0] == 0xD4).size()],
		keeps.call(m).size() == 2 and keeps.call(m).has(two) and keeps.call(m).has(left) and not log.slice(m).any(func(e): return e[0] == 0xD4)
		and not log.slice(m).any(func(e): return e[0] == 0x7E and e[1].decode_u32(263) in br.cfg.hub.reaper.buttons.map(func(b): return int(b.id))))
	var two_at: int = p.bar.find(two)
	m = log.size()
	br._datagram(tg(dg(0x3B, [["u", keep + left]])), Actor.game_s())
	await t.get_tree().create_timer(0.4).timeout
	ok("kept %d: %d leaves slot %d (0xD9 [agent, %d, 0, 0]), still learned and in the ledger (bar %s)" % [left, two, two_at, two_at, str(p.bar)], p.bar.has(left) and not p.bar.has(two) and st.learned.has(two)
		and preload("res://modules/bridge/ledger.gd").has(two) and log.slice(m).any(func(e): return e[0] == 0xD9 and e[1].decode_u8(6) == two_at and e[1].decode_u16(7) == 0))
	ok("then the owed tome's dialog (0xD4 %d)" % log.slice(m).filter(func(e): return e[0] == 0xD4).size(), log.slice(m).any(func(e): return e[0] == 0xD4))
	br._datagram(tg(dg(0x5A, [])), Actor.game_s())  # its Cancel: the tome stays owed, this claim is done with it
	st.tomes_owed = 0
	st.carry["onward"] = true
	m = log.size()
	br._go(k, Actor.game_s())
	ok("one elite on the bar: a later load asks nothing (%s)" % str(keeps.call(m)), keeps.call(m).is_empty())
	br._next_loop(Actor.game_s())
	await t.get_tree().create_timer(1.0).timeout
	ok("the elites are on the account's ledger: a new run keeps them learned (%s), the bar back to the kit %s" % [str(st.learned), str(p.bar.slice(0, 4))], st.learned.has(dropped[0]) and st.learned.has(389) and p.bar.slice(0, 4) == [346, 1, 331, 2])
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())
	ok("the clear comes before 0xDE: 0xD9 [agent, %d, 0, 0] sits before 0xDE [3] in the pick's sends" % slot,
		got.size() > 2 and got.find(got.filter(func(e): return e[0] == 0xD9 and e[1].decode_u8(6) == slot and e[1].decode_u16(7) == 0)[0]) < got.find(got.filter(func(e): return e[0] == 0xDE)[0]))
	# run 2 (both elites known): each warrior boss of the row still offers her something she can take by its own bar (capture.gd's rule is the wiki's: her primary's or secondary's skills)
	var row: Dictionary = GenFoes.demo().boss["146"]
	var empty := []
	for cid in row.creatures:
		var b := Node3D.new()
		b.set_meta("creature", int(cid))
		if int(Content.foe_source("creatures", null, {}).monsters[str(int(cid))].prof[0]) == 1:
			var ids: Array = preload("res://capture.gd")._boss_skills(b).filter(func(s): return Content.profession_skills(1).has(int(s)) and not st.learned.has(int(s)) and not p.bar.has(int(s)))
			if ids.is_empty():
				empty.append(int(cid))
		b.free()
	ok("run 2: each warrior boss of the row %s offers a skill she can capture (none empty: %s)" % [str(row.creatures), str(empty)], empty.is_empty())


func take_owed(t, node) -> float:
	## A player takes what is owed before the hub box opens (milestone: no box hides another): the quest's REWARD, then each tome's first card (spec: the seam's take).
	var qn: Node = t.get_tree().get_nodes_in_group("quests")[0]
	var last := -1.0  # the game s of the last pick: the hub grace counts from it
	for _i in 8:
		var kk = lk(node)
		if node.quests.owing(kk):
			for r in qn.quests.filter(func(r): return qn.state(r).state == "turn_in"):
				node._picker = kk  # the client's 0x3B, as the bridge routes it (a hop test's player has no wire entry any more: the pick is dispatched directly)
				node._picked(0x800000 | int(r.wire_id) << 8 | 7)
				node._picker = null
		elif node.tomes.pending(kk):
			if kk.e.state.tome_cards.is_empty():
				node.tomes.box(kk, Actor.game_s())
			if not kk.e.state.tome_cards.is_empty():
				node.tomes.take(kk, int(kk.e.state.tome_cards[0]), Actor.game_s())
		else:
			break
		last = Actor.game_s()
		await t.get_tree().create_timer(0.6).timeout
	return last


func _card0(o: Dictionary) -> int:
	## B13: a tome offer's first card (the one-button box names it), 0 when it offers none.
	return int(o.skills[0]) if not o.skills.is_empty() else 0


func full_bar_boss(t) -> void:
	## --demotest=fullbarboss (spec fix round 1, coordinator's review 1; modules foes, heroes, bridge, chests, waves): with 8 skills on her bar the boss's two tomes are owed. spec: a full
	## bar holds neither back (not "nothing to learn" on every poll): the regular tome's capture dialog comes first, its OK puts the skill in the run's skills menu (the bar unchanged),
	## then the elite tome's dialog, its OK the same, then the hub box.
	var br = t.m.get_node("Bridge")
	br.cfg.tome["stage_end"] = 1  # gauntlet: the row is 2 now; these legs walk one regular box before the elite
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var k = lk(br)
	var pl = t.m._player
	var prof := int(k.e.state.look.profession)
	var eight: Array = Content.profession_skills(prof).map(func(i): return int(i)).filter(func(i): return not Content.elite(i)).slice(0, 8)
	for i in 8:
		br.set_skill(k, i, int(eight[i]), Actor.game_s())
	ok("her bar is full (%s): no free slot (%d)" % [str(pl.bar), br.tomes.slot(k)], br.tomes.slot(k) < 0 and pl.bar.size() == 8)
	var boss: Node = t.get_tree().get_nodes_in_group("actors").filter(func(x): return x.hostile and x.has_meta("boss") and br.agents.has(x.get_instance_id()))[0]
	var task: Node = t.get_tree().get_nodes_in_group("quests")[0]
	var q: Dictionary = task.quests.filter(func(r): return r.id == "slay_boss")[0]
	var said0: int = br.tomes.empty_said
	boss.take_damage(int(boss.max_health) * 10, pl)
	await t.get_tree().create_timer(4.0).timeout
	var st = k.e.state
	ok("the boss owes both tomes: regular %d, elite %d" % [int(st.tomes_owed), int(st.elite_owed)], int(st.tomes_owed) == 1 and int(st.elite_owed) == 1)
	var m := log.size()  # the REWARD pick opens the tome's box: count from before it
	if task.state(q).state == "turn_in":
		br._datagram(tg(dg(0x3B, [["u", 0x800000 | int(q.wire_id) << 8 | 7]])), Actor.game_s())  # the REWARD pick first
	for w in _wave_members(t):
		w.take_damage(100000, Players.local().agent)
	await t.get_tree().create_timer(3.0).timeout  # many quiet polls
	var dialogs: int = log.slice(m).filter(func(e): return e[0] == 0xD4).size()  # spec: a tome's capture dialog opened
	var rcards: Array = cards_sent(log, m)
	ok("the regular tome's dialog comes on a full bar (%d dialogs, cards %s; offer %s), 'nothing to learn' not said over the polls (%d)" % [dialogs, str(rcards), str(br.tomes.offer(k)), br.tomes.empty_said - said0],
		dialogs == 1 and rcards.size() == 3 and not rcards.any(func(i): return Content.elite(int(i))) and not bool(st.tome_elite) and br.tomes.empty_said == said0)
	var bar0: Array = pl.bar.duplicate()
	var learned0: Array = st.learned.duplicate()
	m = log.size()
	br._datagram(tg(dg(0x5B, [["u", int(rcards[0]) if not rcards.is_empty() else 0]])), Actor.game_s())  # its OK on the first card
	await t.get_tree().create_timer(1.0).timeout
	var ecards: Array = cards_sent(log, m)
	ok("its OK puts skill %s in the run's skills menu (learned %s), the bar unchanged (%s), the regular tome spent (%d); the elite tome's dialog next (cards %s)" % [str(rcards.slice(0, 1)), str(st.learned.filter(func(x): return not learned0.has(x))), str(pl.bar), int(st.tomes_owed), str(ecards)],
		not rcards.is_empty() and st.learned.has(int(rcards[0])) and pl.bar == bar0 and int(st.tomes_owed) == 0 and not ecards.is_empty() and ecards.all(func(i): return Content.elite(int(i))) and bool(st.tome_elite))
	learned0 = st.learned.duplicate()
	m = log.size()
	br._datagram(tg(dg(0x5B, [["u", int(ecards[0]) if not ecards.is_empty() else 0]])), Actor.game_s())  # its OK on the first card
	await t.get_tree().create_timer(4.0).timeout  # the hub grace and more
	var gained: Array = st.learned.filter(func(x): return not learned0.has(x))
	var hub: int = log.slice(m).filter(func(e): return e[0] == 0x7E and e[1].decode_u32(263) in [139, 140, 160, 161]).size()
	ok("its OK learns an elite into the run's skills (%s, elite owed %d), the bar unchanged, then the hub box opens (%d hub buttons, loop at %s)" % [str(gained), int(st.elite_owed), hub, str(br._loop_at)],
		gained.size() == 1 and Content.elite(int(gained[0])) and int(st.elite_owed) == 0 and pl.bar == bar0 and hub >= 1 and br._loop_at < INF)
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func tome_known(t) -> void:
	## --demotest=tomeknown (rev's review of 7ce30fac, 13:51Z; modules foes, heroes, bridge, chests): a kept offer meets the bar and the run's skills. A card that reaches
	## her bar (or her learned list) by another route is refused by take() and leaves the offer, the rest kept; all known, a new draw. A kept REGULAR offer meets a full
	## bar (the dialog closed, then the last slot was taken): spec, it is kept (its pick waits in the run's skills menu), and a double click on the Reaper brings ONE dialog, its.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	for a in t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile):
		if is_instance_valid(a) and a.alive():
			a.take_damage(int(a.max_health) * 10, t.m._player)
	await t.get_tree().create_timer(1.0).timeout
	var k = lk(br)
	var st = k.e.state
	var pl = t.m._player
	var Ledger := preload("res://modules/bridge/ledger.gd")
	Ledger.override_path = "user://ledgerknown.json"  # its own file, fresh: the starter pool
	Ledger.loaded = false
	Ledger.skills = []
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Ledger.override_path))
	br.cfg.tome["pool"] = "all"
	st.tomes_owed = 1
	st.elite_owed = 0
	var c: Array = br.tomes.offer(k).skills.duplicate()
	ok("a kept regular offer of three (%s), a free slot (%d)" % [str(c), br.tomes.slot(k)], c.size() == 3 and br.tomes.slot(k) >= 0)
	br.set_skill(k, br.tomes.slot(k), int(c[1]), Actor.game_s())  # card 2 onto her bar by another route (a capture)
	var took: bool = br.tomes.take(k, int(c[1]), Actor.game_s())
	ok("card 2 on her bar (%s): take() refuses it (%s), the tome stays owed (%d)" % [str(pl.bar), str(took), int(st.tomes_owed)], not took and int(st.tomes_owed) == 1)
	st.learned.append(int(c[0]))  # card 1 learned by another route
	var left: Array = br.tomes.offer(k).skills
	ok("cards 1 and 2 known: the kept offer is card 3 alone (%s), not a new draw" % str(left), left == [c[2]])
	took = br.tomes.take(k, int(c[0]), Actor.game_s())
	ok("card 1 learned: take() refuses it (%s), owed %d" % [str(took), int(st.tomes_owed)], not took and int(st.tomes_owed) == 1)
	st.learned.append(int(c[2]))
	var fresh: Array = br.tomes.offer(k).skills
	ok("all three known: a new draw (%s), none of them known" % str(fresh), not fresh.is_empty() and fresh.all(func(i): return not c.has(i) and not pl.bar.has(i) and not st.learned.has(i)))
	st.elite_owed = 1  # the kept regular offer stands; then her bar fills
	var keep: Array = br.tomes.offer(k).skills.duplicate()
	var prof := int(k.e.state.look.profession)
	var fill: Array = Content.profession_skills(prof).map(func(i): return int(i)).filter(func(i): return not Content.elite(i) and not keep.has(i) and not pl.bar.has(i))
	while br.tomes.slot(k) >= 0 and not fill.is_empty():
		br.set_skill(k, br.tomes.slot(k), int(fill.pop_front()), Actor.game_s())
	var pend: bool = br.tomes.pending(k)  # live, only pending() runs between the full bar and the Reaper's 0x39 (rev 14:11Z: no offer() here, it would store the elite cards)
	ok("a kept regular offer (%s), then a full bar (%s): pending %s, the kept regular cards kept (%s), the regular still owed (%d)" % [str(keep), str(pl.bar), str(pend), str(st.tome_cards), int(st.tomes_owed)],
		keep.size() >= 1 and br.tomes.slot(k) < 0 and pend and st.tome_cards == keep and not bool(st.tome_elite) and int(st.tomes_owed) == 1 and int(st.elite_owed) == 1)
	br._datagram(tg(dg(0x5A, [])), Actor.game_s())  # spec: the player closed the dialog (Cancel; the boss's tomes may have opened one)
	var m := log.size()
	br.tomes.reopen(k, Actor.game_s())
	var dialogs: int = log.slice(m).filter(func(e): return e[0] == 0xD4).size()
	var ecards: Array = cards_sent(log, m)
	var o: Dictionary = br.tomes.offer(k)  # after the 0x39: the offer it showed, kept
	ok("a double click on the Reaper brings ONE dialog, the kept regular offer's (%d opened, its cards %s, the offer %s)" % [dialogs, str(ecards), str(o)],
		dialogs == 1 and ecards == keep and ecards == o.get("skills") and not bool(o.get("elite", true)))
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


static var menu_stage := ""  # skillsmenu: the stage the Reaper's Onward went to (its outpost first)
static var menu_skill := 0  # skillsmenu: the ninth skill, learned in the field
static var menu_bar: Array = []  # skillsmenu: the bar after the outpost's swap


func skills_menu(t) -> void:
	## --demotest=skillsmenu (--zone=map146, modules foes, heroes, bridge, waves; spec): the run-wide skills menu. In the field (146) with eight skills on the bar a
	## tome's dialog still comes; its pick is learned into the run's skills (0xDC: the client's Skills window lists it) and not put on the bar. The Reaper's Onward
	## lands in the next stage's outpost (the same run; a portal back into 148 would start a new one, spec): there the player drags it onto the bar (0x5C) and
	## it holds; that stage keeps the bar for the run. The next run's starting bar does not (learned per run).
	var m = t.m
	var br = m.get_node("Bridge")
	var log := []
	br.listen(false)
	br.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	br.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var k = lk(br)
	var st = k.e.state
	var pl = m._player
	var me := int(k.agent_id())
	if zone_at == 0:
		var prof := int(st.look.profession)
		var eight: Array = Content.profession_skills(prof).map(func(i): return int(i)).filter(func(i): return not Content.elite(i)).slice(0, 8)
		for i in 8:
			br.set_skill(k, i, int(eight[i]), Actor.game_s())
		var full: Array = pl.bar.duplicate()
		st.tomes_owed = 1
		st.elite_owed = 0
		var mark := log.size()
		br.tomes.box(k, Actor.game_s())
		var cards: Array = cards_sent(log, mark)
		ok("146: a full bar (%s): the tome's dialog still comes (%d dialog, cards %s)" % [str(full), log.slice(mark).filter(func(e): return e[0] == 0xD4).size(), str(cards)],
			full.size() == 8 and not full.has(0) and cards.size() == 3 and log.slice(mark).filter(func(e): return e[0] == 0xD4).size() == 1)
		menu_skill = int(cards[0]) if not cards.is_empty() else 0
		mark = log.size()
		br._datagram(tg(dg(0x5B, [["u", menu_skill]])), Actor.game_s())  # its OK on card 1
		await t.get_tree().create_timer(0.6).timeout
		var dc: Array = log.slice(mark).filter(func(e): return e[0] == 0xDC and e[1].decode_u16(2) == menu_skill)
		var d9: Array = log.slice(mark).filter(func(e): return e[0] == 0xD9 and e[1].decode_u32(2) == me)
		ok("146: its OK learns skill %d into the run's skills (learned %s, %d 0xDC for the Skills window), not onto the bar (%s, %d 0xD9), the tome spent (%d)" % [menu_skill, str(st.learned.has(menu_skill)), dc.size(), str(pl.bar), d9.size(), int(st.tomes_owed)],
			menu_skill > 0 and st.learned.has(menu_skill) and dc.size() == 1 and pl.bar == full and d9.is_empty() and int(st.tomes_owed) == 0)
		var other := int(cards[1]) if cards.size() > 1 else 0
		mark = log.size()
		var took: bool = br.tomes.learn(k, other, Actor.game_s())  # rev's robustness note: learn() direct on a full bar
		ok("146: learn() refuses skill %d on a full bar (%s): the bar unchanged (%s), not learned, nothing sent (%d)" % [other, str(took), str(pl.bar), log.slice(mark).size()],
			other > 0 and not took and pl.bar == full and not st.learned.has(other) and log.slice(mark).filter(func(e): return e[0] in [0xDC, 0xD9, 0x1C]).is_empty())
		for a in t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != pl):
			if is_instance_valid(a) and a.alive():
				a.take_damage(int(a.max_health) * 10, pl)
		var cap := 0
		while br.reaper < 0 and cap < 900:
			await t.get_tree().physics_frame
			cap += 1
		var offer: Array = br._choice_rows(k)
		ok("146 cleared: the Reaper offers Onward (%s)" % str(offer.map(func(c): return c.zone)), br.reaper >= 0 and not offer.is_empty())
		menu_stage = String(offer[0].zone)
		zone_at += 1
		zone_fails += fails
		br._picker = k
		br._picked(int(offer[0].id))
		await t.get_tree().create_timer(3600.0).timeout
		return
	if zone_at == 1:
		ok("%s (the outpost Onward went to, before %s): skill %d is still in the run's skills, not on the bar (%s)" % [Game.zone, menu_stage, menu_skill, str(pl.bar)], Game.zone != menu_stage and pl.outpost and st.learned.has(menu_skill) and not pl.bar.has(menu_skill))
		br._datagram(tg(dg(0x5C, [["u", me], ["u", 7], ["u", 0], ["u", 0]])), Actor.game_s())  # slot 8 emptied: a free slot at the outpost
		await t.get_tree().create_timer(0.3).timeout
		var free: Array = pl.bar.duplicate()
		st.tomes_owed = maxi(int(st.tomes_owed), 1)  # the stage end's tome may be owed already: its dialog came with the load
		var owed := int(st.tomes_owed)
		br.tomes.box(k, Actor.game_s())
		var cards: Array = br.tomes.offer(k).skills  # the dialog on show (tome_page: one at a time)
		var here := int(cards[0]) if not cards.is_empty() else 0
		br._datagram(tg(dg(0x5B, [["u", here]])), Actor.game_s())  # its OK
		await t.get_tree().create_timer(0.6).timeout
		ok("the outpost, slot 8 free (%s): a regular tome's OK puts skill %d in the menu (learned %s), the bar unchanged (%s), one tome spent (%d of %d) (coordinator 15:12Z: the build is made by hand here)" % [str(free), here, str(st.learned.has(here)), str(pl.bar), int(st.tomes_owed), owed],
			int(free[7]) == 0 and here > 0 and st.learned.has(here) and pl.bar == free and int(st.tomes_owed) == owed - 1)
		var mark := log.size()
		br._datagram(tg(dg(0x5C, [["u", me], ["u", 7], ["u", menu_skill], ["u", 0]])), Actor.game_s())  # dragged from the Skills window onto slot 8
		await t.get_tree().create_timer(0.3).timeout
		menu_bar = pl.bar.duplicate()
		ok("the outpost: 0x5C swaps it into slot 8 (%s), no 0xD9 undoes it (%d)" % [str(menu_bar), log.slice(mark).filter(func(e): return e[0] == 0xD9 and e[1].decode_u32(2) == me).size()],
			menu_skill > 0 and menu_bar.size() == 8 and int(menu_bar[7]) == menu_skill and log.slice(mark).filter(func(e): return e[0] == 0xD9 and e[1].decode_u32(2) == me).is_empty())
		ok("the outpost: the next run's starting bar leaves it out (learned per run: %s)" % str(pl.kit_bar), pl.kit_bar is Array and not pl.kit_bar.has(menu_skill))
		zone_at += 1
		zone_fails += fails
		await go_on(t, Game.zone, menu_stage)
		await t.get_tree().create_timer(3600.0).timeout
		return
	var rows := boss_rows(log, me, int(br.tome_page.boss))
	ok("%s: every capture dialog open (%d 0xD4) has a 0xD8 boss row, his agent, first (bad at %s)" % [Game.zone, rows.opens, str(rows.bad)], rows.opens >= 1 and rows.bad.is_empty())
	ok("%s (the next stage): the swapped bar holds for the run (%s, was %s), skill %d learned" % [Game.zone, str(pl.bar), str(menu_bar), menu_skill], Game.zone == menu_stage and pl.bar == menu_bar and st.learned.has(menu_skill))
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())
	print("opengw demo: (test) %s" % ("PASS" if fails == 0 and zone_fails == 0 else "FAIL (%d)" % (fails + zone_fails)))


func box_order(t) -> void:
	## --demotest=boxorder (milestone; modules foes, heroes, bridge, chests, waves): the boss-end boxes in the order a player meets them, each spoken by the Reaper (live: every box is spoken by the NPC the player talks to, never a party member):
	## the quest's REWARD, then the boss's elite tome (spec: the capture dialog, 0xD7 then 0xD4), then the hub box (Exit, Where next?); the hub box does not open over an owed REWARD or tome (and a closed box comes back on a double click on the Reaper). bosstome frames: Reward, Exit, Reward, 35 s.
	var br = t.m.get_node("Bridge")
	br.cfg.tome["stage_end"] = 1  # gauntlet: the row is 2 now; these legs walk one regular box before the elite
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var k = lk(br)
	var pl = t.m._player
	var boss: Node = t.get_tree().get_nodes_in_group("actors").filter(func(x): return x.hostile and x.has_meta("boss") and br.agents.has(x.get_instance_id()))[0]
	var task: Node = t.get_tree().get_nodes_in_group("quests")[0]
	var q: Dictionary = task.quests.filter(func(r): return r.id == "slay_boss")[0]
	var m := log.size()
	boss.take_damage(int(boss.max_health) * 10, pl)
	await t.get_tree().create_timer(4.0).timeout  # the hub grace (1.5 s) and more
	var speakers := func(from: int) -> Array: return log.slice(from).filter(func(e): return e[0] == 0x81 and e[1].size() >= 6).map(func(e): return e[1].decode_u32(2))
	var boxes := func(from: int) -> Array: return log.slice(from).filter(func(e): return e[0] == 0x80)
	ok("the boss is down: the quest's REWARD is owed (%s) and the Reaper stands (agent %d)" % [task.state(q).state, br.reaper], task.state(q).state == "turn_in" and br.reaper >= 0)
	ok("one box so far, the REWARD, spoken by the Reaper %d, not the ally %d: speakers %s" % [br.reaper, int(br.ally.id), str(speakers.call(m))], boxes.call(m).size() == 1 and speakers.call(m) == [br.reaper])
	ok("the hub box does not open over the owed REWARD: it is still only due (%s)" % str(br._loop_at), br._loop_at == INF)
	await t.get_tree().create_timer(8.0).timeout  # the old 6 s wait and more: no second box comes
	ok("still one box and no hub box after 8 s more (%d boxes, hub %s)" % [boxes.call(m).size(), str(br._loop_at)], boxes.call(m).size() == 1 and br._loop_at == INF)
	var m1 := log.size()
	br.close_dialog(k, Actor.game_s())  # the client's box closed without a pick (Esc): a bare 0x81
	br._datagram(tg(dg(0x39, [["u", br.reaper], ["b", 0]])), Actor.game_s())  # a double click on the Reaper
	await t.get_tree().create_timer(0.5).timeout
	ok("a closed REWARD box comes back on a double click on the Reaper: one box again, spoken by the Reaper (boxes %d, speakers %s), still no hub box" % [boxes.call(m1).size(), str(speakers.call(m1))], boxes.call(m1).size() == 1 and speakers.call(m1).has(br.reaper) and br._loop_at == INF)
	var m2 := log.size()
	br._datagram(tg(dg(0x3B, [["u", 0x800000 | int(q.wire_id) << 8 | 7]])), Actor.game_s())  # the REWARD pick
	await t.get_tree().create_timer(0.6).timeout
	var regular: Array = cards_sent(log, m2)
	ok("B13: the REWARD pick opens the stage-end tome's dialog: a regular tome's cards %s (0xD7, 0xD4), no ally speaks (speakers %s)" % [str(regular), str(speakers.call(m2))], not regular.is_empty() and not bool(k.e.state.tome_elite) and not speakers.call(m2).has(int(br.ally.id)))
	m2 = log.size()
	br._datagram(tg(dg(0x5B, [["u", int(regular[0]) if not regular.is_empty() else 0]])), Actor.game_s())  # the stage-end tome dialog's OK
	await t.get_tree().create_timer(0.6).timeout
	var named: Array = cards_sent(log, m2)
	ok("its OK opens the boss's elite tome dialog: cards %s (0xD7, 0xD4), no ally speaks (speakers %s)" % [str(named), str(speakers.call(m2))], not named.is_empty() and bool(k.e.state.tome_elite) and log.slice(m2).filter(func(e): return e[0] == 0xD4).size() == 1 and not speakers.call(m2).has(int(br.ally.id)))
	var two := func(from: int) -> int: return log.slice(from).filter(func(e): return e[0] == 0x7E and e[1].decode_u32(263) in [139, 140, 160, 161]).size()  # Q18: 146's box is tier 2's two stage choices (160, 161) and Return (140); 139 the bare Onward
	ok("the hub box has not opened yet (%d hub buttons)" % two.call(m2), two.call(m2) == 0 and br._loop_at == INF)
	var m4 := log.size()
	br._datagram(tg(dg(0x5A, [])), Actor.game_s())  # the tome's dialog closed without a pick (its Cancel)
	br._datagram(tg(dg(0x39, [["u", br.reaper], ["b", 0]])), Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	ok("a closed tome dialog comes back on a double click on the Reaper: the same cards %s (now %s), no hub box" % [str(named), str(cards_sent(log, m4))], not named.is_empty() and cards_sent(log, m4) == named and two.call(m4) == 0)
	var m3 := log.size()
	for w in _wave_members(t):  # B2-6: the boss is dead, the spawner has stopped; the party finishes the stragglers (a hub box waits for a quiet field)
		w.take_damage(100000, Players.local().agent)
	br._datagram(tg(dg(0x5B, [["u", int(named[0]) if not named.is_empty() else 0]])), Actor.game_s())  # the tome dialog's OK on its first card
	await t.get_tree().create_timer(4.0).timeout
	ok("then the hub box: the Reaper's 'Where next?' with its stage choice (GG: tier 2 is map161 alone) and Return (%d), and its open time is kept (%s)" % [two.call(m3), str(br._loop_at)], two.call(m3) == 2 and speakers.call(m3).has(br.reaper) and br._loop_at < INF)
	var rows := boss_rows(log, int(k.agent_id()), int(br.tome_page.boss))
	ok("every capture dialog open (%d 0xD4, the Reaper's reopen too) has a 0xD8 boss row, his agent, first (bad at %s)" % [rows.opens, str(rows.bad)], rows.opens >= 2 and rows.bad.is_empty())
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func tome_seeds(t) -> void:
	## --demotest=tomeseeds (milestone, BL, BO; the second run: "other foes, boss elsewhere, other loot, other tome"; author 11-08 "One button, shown skill"): for each seed the stage's first chest's tome and the boss's
	## elite tome as skill ids. Each dialog (spec) offers cards drawn from the run seed and the skills learned so far, and the first is picked, so a seed names the same two skills on every run. The chest's tome is the usable
	## pool's draw, the boss's an elite of her professions (built, the weapon fits). The seeds are --tomeseeds=a,b,... (default the two recorded).
	var node = t.m.get_node("Chests")
	var br = t.m.get_node("Bridge")
	br.listen(false)
	br.cfg.tome["from_ledger"] = false  # the draw's seeds and weapon fit run on the pool as it was; the ledger is demoledger's
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var k = lk(br)
	var st = k.e.state
	var pl = t.m._player
	var seed0: int = Game.rng.seed  # the seed the zone was built with: its live boss
	var live_creature := -1
	for a in t.get_tree().get_nodes_in_group("actors"):
		if a.has_meta("boss") and a.has_meta("creature"):
			live_creature = int(a.get_meta("creature"))
	var seeds := [26210, 11656]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tomeseeds="):
			seeds = Array(a.trim_prefix("--tomeseeds=").split(",")).map(func(x): return int(x))
	var one := func(seed: int) -> Array:  # [chest tome skill, boss elite tome skill, the cards of each dialog, the chest's draw]
		Game.rng.seed = seed
		await t.get_tree().create_timer(0.4).timeout  # the chests node re-places them for the new seed
		br._kit(k, Actor.game_s())
		st.learned = st.learned.filter(func(x): return not Content.elite(int(x)))  # each seed starts with no elite known (the ledger would carry the last seed's)
		st.tomes_owed = 0
		var qn: Node = t.get_tree().get_nodes_in_group("quests")[0]
		var oq: Dictionary = qn.state(qn.quests.filter(func(r): return r.id == "open_chests")[0])
		oq.state = "active"  # the three chest opens of the legs would owe the open-3-chests REWARD first (its box comes before a tome's); a fresh run's quest is open
		oq.step = 0
		oq.count = 0
		await t.get_tree().create_timer(0.3).timeout
		var got := []
		var offered := []
		var drawn: Array = br.tomes.draw(k, false).skills  # the cards the chest's dialog will offer
		for leg in 2:
			var m := log.size()
			if leg == 0:
				pl.global_position = node.chests[0].at
				br._datagram(tg(dg(0x3F, [["u", node.chests[0].agent], ["b", 0]])), Actor.game_s())
			else:
				st.elite_owed += 1  # the boss's death (bridge: tomes.boss_elite): an elite tome owed; its dialog comes with the next load (box)
				br.tomes.box(k, Actor.game_s())
			await t.get_tree().create_timer(0.3).timeout
			var cards: Array = cards_sent(log, m)
			offered.append(cards)
			var m2 := log.size()
			br._datagram(tg(dg(0x5B, [["u", int(cards[0]) if not cards.is_empty() else 0]])), Actor.game_s())
			await t.get_tree().create_timer(0.3).timeout
			var ld: Array = log.slice(m2).filter(func(e): return e[0] == 0xDC)
			got.append(ld[0][1].decode_u16(2) if not ld.is_empty() else -1)
		return [got[0], got[1], offered, drawn]
	var by := {}
	for i in br.tomes._pool(k):
		by[br.tomes._attr(int(i))] = by.get(br.tomes._attr(int(i)), []) + [int(i)]
	print("opengw demo: tomeseeds the demo pool by attribute: %s" % str(by))
	var held := String(pl.weapon().get("weapon_type", ""))
	var unfit: Array = br.tomes._pool(k).filter(func(i): return not pl.weapon_fits(int(i), pl.skill(int(i))))
	ok("fix (coordinator 00:50Z, replacing milestone): the tome pool is not weapon-filtered: it keeps skills the held %s can't use (%s), and is not empty" % [held, str(unfit)], not br.tomes._pool(k).is_empty() and (held != "hammer" or not unfit.is_empty()))
	if held == "hammer":
		ok("a hammer kit's pool keeps the sword skills (382, 384 in) and the weaponless ones %s" % str(by), br.tomes._pool(k).has(382) and br.tomes._pool(k).has(384) and br.tomes._pool(k).has(370) and br.tomes._pool(k).has(371))
	st.learned = st.learned.filter(func(x): return not Content.elite(int(x)))
	var epool: Array = br.tomes.elite_pool(k)  # her usable elites: built, her professions', the weapon fits
	var res := {}
	for s in seeds:
		res[s] = await one.call(s)
		print("opengw demo: tomeseeds seed %d: chest 1 tome skill %d, boss elite tome skill %d (the dialogs' cards %s)" % [s, res[s][0], res[s][1], str(res[s][2])])
	ok("the chest's dialog offers the cards drawn for it, and its OK learns the one picked (%s)" % str(seeds.map(func(s): return [s, res[s][2][0], res[s][3], res[s][0]])), seeds.all(func(s): return not res[s][3].is_empty() and res[s][2][0] == res[s][3] and res[s][3][0] == res[s][0]))
	var again: Array = await one.call(seeds[0])
	ok("a seed names the same two tomes on a second run (seed %d: %s then %s)" % [seeds[0], str([res[seeds[0]][0], res[seeds[0]][1]]), str(again.slice(0, 2))], again.slice(0, 2) == res[seeds[0]].slice(0, 2) and res[seeds[0]][0] > 0 and res[seeds[0]][1] > 0)
	ok("the chest's and the boss's tome are two skills (not the same one twice)", seeds.all(func(s): return res[s][0] != res[s][1]))
	if seeds.size() >= 3:  # the recorded seeds (the first two) name the same pair; a third differs: the recording's "other tome" (a differing seed is named in the lane report)
		var other: Array = seeds.slice(1).filter(func(s): return res[s][3] != res[seeds[0]][3])  # the boss drops an elite tome (one usable warrior elite, 379, until more are built), so only the chest's tome is compared
		print("opengw demo: tomeseeds seeds whose chest tome differs from seed %d's (%d): %s" % [seeds[0], res[seeds[0]][0], str(other)])
		ok("seed(s) %s differ from seed %d at the chest (%d): the other tome (B13: its offer of three cards, %s vs %s)" % [str(other), seeds[0], res[seeds[0]][0], str(res[seeds[1]][3]), str(res[seeds[0]][3])], other.has(seeds[1]))
	var brow: Dictionary = GenFoes.demo().boss["146"]
	var boss_of := func(seed: int) -> Dictionary:  # the boss a seed draws (gen_foes boss_draw, a pure function of seed and map) and what its own bar offers a warrior
		var cid: int = GenFoes.boss_draw(seed, 146, brow, int(brow.spots)).creature
		var skills: Array = Array(Content.foe_source("creatures", null, {}).monsters[str(cid)].skills).map(func(i): return int(i)).filter(func(s): return Content.profession_skills(1).has(s) and Content.elite(s))
		return {creature = cid, elites = skills}
	ok("the zone's live boss (creature %s) is the one boss_draw names for the run's own seed %d (%d)" % [str(live_creature), seed0, int(boss_of.call(seed0).creature)], live_creature == int(boss_of.call(seed0).creature))
	var bosses := {}
	for s in seeds:
		bosses[s] = boss_of.call(s)
		print("opengw demo: tomeseeds seed %d: boss creature %d, elites it holds %s" % [s, bosses[s].creature, str(bosses[s].elites)])
	print("opengw demo: tomeseeds usable elite pool for this kit (built, the weapon fits): %s" % str(epool))
	ok("the boss elite tome is always one of her usable elites %s (built, the weapon fits)" % str(epool.map(func(e): return e)), seeds.all(func(s_): return epool.has(res[s_][1])) and not epool.is_empty())
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func starter_elites(t) -> void:
	## --demotest=starterelites (L1b): each of the 30 starter elites, on the bar and cast (target a foe, else herself): its effect is seen (energy spent or a recharge started), no script error. One line per skill: "cast <id> ok|none".
	var Ledger = preload("res://modules/bridge/ledger.gd")
	var br = t.m.get_node("Bridge")
	br.listen(false)
	br.wire.sink = func(_h: int, _bytes: PackedByteArray) -> void: pass
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var k = lk(br)
	var pl = t.m._player
	var foe: Node = t.get_tree().get_nodes_in_group("actors").filter(func(x): return x.hostile and x != pl and x.alive() and br.agents.has(x.get_instance_id()))[0]
	var ids: Array = []
	var rows: Dictionary = Content.value("starter_pool", {}).elites.skills
	for pr in rows:
		for i in rows[pr]:
			ids.append(int(i))
	ids.sort()
	var seen := 0
	var bad := []
	for id in ids:
		var done := false
		for target in [int(br.agents[foe.get_instance_id()].id), int(k.e.wire_agent)]:
			pl.health = pl.max_health
			foe.health = foe.max_health
			pl.energy = pl.max_energy
			pl._recharge.clear()
			pl._after = 0.0  # the last cast's aftercast is not this one's wait
			pl._casting = 0.0
			pl._queued = -1
			pl.bar = [id, 0, 0, 0, 0, 0, 0, 0]
			pl.set_meta("profession", int(Content._ref("skills")[str(id)].profession))  # her class is the skill's (the press is refused for another: T6); her bar is this one skill
			pl.set_meta("secondary", 0)
			pl.adrenaline[id] = pl.adrenaline_points(pl.skill(id))  # an adrenal skill's full strikes
			var req := int(pl.skill(id).get("weapon_req", 0))  # an attack's weapon: the first item whose type satisfies the requirement
			if req > 0:
				var held: Dictionary = preload("res://skills.gd").weapon_bits()
				for it in Content.data("items"):
					if it.has("weapon_type") and not String(it.weapon_type).is_empty() and int(held.get(String(it.weapon_type), 0)) & req != 0 and int(held.get(String(it.weapon_type), 0)) != 145:
						Game.me.equipped["weapon"] = it.id
						break
			foe.global_position = pl.global_position + Vector3(0.0, 0.0, 1.2)  # beside her: no walking in
			var e0: float = pl.energy
			br._datagram(tg(press_dg(id, target, 77)), Actor.game_s())
			await t.get_tree().create_timer(0.7).timeout
			if pl.energy < e0 or pl._recharge.has(id) or pl._next == id or pl._casting > 0.0:
				done = true
				break
		print("opengw demo: starterelites cast %d %s" % [id, "ok" if done else "none"])
		if done:
			seen += 1
		else:
			bad.append(id)
	ok("each of the 30 starter elites cast with an effect seen (%d of %d; none: %s)" % [seen, ids.size(), str(bad)], ids.size() == 30 and bad.is_empty())


func ledger(t) -> void:
	## --demotest=ledger (L1, author 11-11 tomes and ledger; modules foes, bridge, chests): the account ledger is made on first use from the starter rows, a tome draws only from it,
	## and a skill a tome teaches is gone next run while the ledger stays.
	var Ledger = preload("res://modules/bridge/ledger.gd")
	var br = t.m.get_node("Bridge")
	br.listen(false)
	br.wire.sink = func(_h: int, _bytes: PackedByteArray) -> void: pass
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var path := "user://ledgertest.json"  # its own file: the seat's real ledger.json is never touched
	var abs_path := ProjectSettings.globalize_path(path)
	Ledger.override_path = path
	Ledger.loaded = false
	Ledger.skills = []
	DirAccess.remove_absolute(abs_path)
	var base: Array = Ledger.starter()
	var sets: Dictionary = {}
	for s in Content.value("starter_pool", {}).sets:
		sets[s.id] = s.skills.values().reduce(func(a, l): return a + l.size(), 0)
	print("opengw demo: ledger spec starter pool from data: %d distinct skills (sets %s, 30 elites)" % [base.size(), str(sets)])
	ok("spec: the starter rows hold every pre-war, Istan and Shing Jea skill and the 30 starter elites, each once (%d; sets %s)" % [base.size(), str(sets)], base.size() == 395 and sets.get("istan", 0) > 0 and sets.get("shing_jea", 0) > 0 and sets.get("pre_searing", 0) > 0)
	Ledger.ensure()
	var d = JSON.parse_string(FileAccess.get_file_as_string(abs_path)) if FileAccess.file_exists(abs_path) else null
	ok("a fresh account gets ledger.json with the pool (%d skills in the file)" % (d.skills.size() if d is Dictionary else -1), d is Dictionary and d.version == 1 and d.skills.size() == base.size() and d.skills.all(func(i): return base.has(int(i))))
	var k = lk(br)
	var pool: Array = br.tomes._pool(k)
	ok("a tome's pool (%d skills) is all in the ledger" % pool.size(), not pool.is_empty() and pool.all(func(i): return Ledger.skills.has(int(i))))
	br.cfg.tome["pool"] = "all"
	var wide: Array = br.tomes._pool(k)
	ok("on the wide pool too (%d): never a skill outside the ledger" % wide.size(), not wide.is_empty() and wide.all(func(i): return Ledger.skills.has(int(i))))
	br.cfg.tome["from_ledger"] = false
	var open: Array = br.tomes._pool(k)
	br.cfg.tome["from_ledger"] = true
	ok("without the ledger the same pool is wider (%d against %d): the filter is what narrows it" % [open.size(), wide.size()], open.size() > wide.size())
	var el: Array = Ledger.skills.filter(func(i): return Content.elite(int(i)))
	var per := {}
	for i in el:
		per[int(Content._ref("skills")[str(int(i))].profession)] = per.get(int(Content._ref("skills")[str(int(i))].profession), 0) + 1
	ok("the ledger starts with the 30 elites: %d in it, three of each of ten professions (%s)" % [el.size(), str(per)], el.size() == 30 and per.size() == 10 and per.values().all(func(c): return c == 3))
	var here: Array = br.tomes.professions(k)
	var seeds_ok := true
	var drawn := {}
	for sd in range(1, 41):
		Game.rng.seed = sd
		var e: int = _card0(br.tomes.draw(k, true))
		drawn[e] = true
		if e == 0 or not Ledger.skills.has(e) or not Content.elite(e) or not int(Content._ref("skills")[str(e)].profession) in here:
			seeds_ok = false
	ok("an elite tome gives an elite from the ledger of one of her professions (%s), 40 seeds, %d different, never one outside" % [str(here), drawn.size()], seeds_ok and drawn.size() > 1)
	var outside: Array = el.filter(func(i): return not int(Content._ref("skills")[str(int(i))].profession) in here)
	Ledger.skills = outside.duplicate()
	ok("a ledger of elites none of whom her professions have offers none (draw 0, pool %d)" % br.tomes.elite_pool(k).size(), _card0(br.tomes.draw(k, true)) == 0 and br.tomes.elite_pool(k).is_empty())
	Ledger.skills = base.duplicate()
	var pl = k.e.agent
	var bar0: Array = pl.bar.duplicate()
	var pick: int = _card0(br.tomes.draw(k, true))
	var has_slot: bool = br.tomes.slot(k) >= 0
	br.tomes.learn_pick(k, pick, Actor.game_s())
	ok("in a combat zone with an empty slot the elite fills it (skill %d, bar %s to %s)" % [pick, str(bar0), str(pl.bar)], has_slot and pl.bar.has(pick) and k.e.state.learned.has(pick))
	var full: Array = pl.bar.duplicate()
	for sl in range(pl.bar.size()):
		if int(pl.bar[sl]) == 0:
			pl.bar[sl] = 1
	while pl.bar.size() < 8:
		pl.bar.append(1)
	var barfull: Array = pl.bar.duplicate()
	var pick2: int = _card0(br.tomes.draw(k, true))
	br.tomes.learn_pick(k, pick2, Actor.game_s())
	ok("with a full bar the elite goes to the run's learned skills, the bar unchanged (skill %d)" % pick2, pick2 > 0 and k.e.state.learned.has(pick2) and pl.bar == barfull)
	pl.bar = full
	pl.outpost = true
	var pick3: int = _card0(br.tomes.draw(k, true))
	br.tomes.learn_pick(k, pick3, Actor.game_s())
	pl.outpost = false
	ok("in an outpost it goes to the run's learned skills, not a slot (skill %d)" % pick3, pick3 > 0 and k.e.state.learned.has(pick3) and not pl.bar.has(pick3))
	var keep: Array = [wide[0]]
	Ledger.skills = keep.duplicate()
	ok("a ledger of one skill offers that skill alone", br.tomes._pool(k) == keep and _card0(br.tomes.draw(k, false)) == keep[0])
	Ledger.skills = []
	ok("an empty ledger offers nothing (draw 0)", br.tomes._pool(k).is_empty() and _card0(br.tomes.draw(k, false)) == 0)
	Ledger.load_file(path)
	var st = k.e.state
	var sk: int = _card0(br.tomes.draw(k, false))
	br.tomes.learn(k, sk, Actor.game_s())
	ok("a tome teaches skill %d for the run" % sk, st.learned.has(sk))
	var after = JSON.parse_string(FileAccess.get_file_as_string(abs_path))
	ok("the tome writes nothing to the ledger (%d skills)" % after.skills.size(), after.skills.size() == base.size())
	br._next_loop(Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	ok("next run: the learned skill is gone (learned %s), the ledger stays (%d)" % [str(st.learned), Ledger.skills.size()], not st.learned.has(sk) and Ledger.skills.size() == base.size())
	var fresh: Array = range(8, 4000).filter(func(i): return not base.has(i) and Content._ref("skills").has(str(i))).slice(0, 2)  # spec: skills outside the starter pool (8 and 9 are in it now)
	ok("an unlock (%d) is the ledger's and survives a reload" % int(fresh[0]), Ledger.unlock(int(fresh[0])) and (Ledger.load_file(path) and Ledger.skills.has(int(fresh[0]))) and not Ledger.unlock(int(fresh[0])))
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	f.store_string("not json")
	f.close()
	ok("an unreadable file: the starter alone this run, the file left as it is", not Ledger.load_file(path) and Ledger.skills.size() == base.size() and FileAccess.get_file_as_string(abs_path) == "not json" and not Ledger.unlock(int(fresh[1])))
	Ledger.override_path = ""
	Ledger.loaded = false
	Ledger.broken = ""
	DirAccess.remove_absolute(abs_path)


func tome_rows(t) -> void:
	## --demotest=tomerows (milestone, decision 10: "about one per stage plus one from the boss"): the tome comes from rows, not the open-3-chests reward. The stage's FIRST chest opened holds one
	## (the attribute box and one owed), the second does not, a new loop's first does again; the boss's death owes one; the demo pool is the skills the engine builds itself.
	var node = t.m.get_node("Chests")
	var br = t.m.get_node("Bridge")
	br.cfg.tome["stage_end"] = 1  # gauntlet: the row is 2 now; these legs test the boxes' order with one regular tome before the elite
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var k = lk(br)
	var st = k.e.state
	var pl = t.m._player
	var task: Node = t.get_tree().get_nodes_in_group("quests")[0]
	var tq: Dictionary = task.quests.filter(func(r): return r.id == "open_chests")[0]
	ok("the open-3-chests quest no longer grants a tome (rewards %s)" % str(tq.rewards), not tq.rewards.get("tome", false))
	var pool: Array = br.tomes._pool(k)
	br.cfg.tome["pool"] = "all"
	br.cfg.tome["from_ledger"] = false  # L1: the ledger narrows the pool alone (demoledger); built against all is this row's question
	var every: Array = br.tomes._pool(k)
	br.cfg.tome["from_ledger"] = true
	br.cfg.tome["pool"] = "built"
	ok("the demo pool (%d skills of %d) holds only skills the engine builds itself (a running record or opengw-core's own), and is a part of the full pool" % [pool.size(), every.size()],
		not pool.is_empty() and pool.all(func(i): return br.tomes.built(int(i))) and pool.size() < every.size() and pool.all(func(i): return every.has(i)))
	var click := func(i: int) -> void:
		pl.global_position = node.chests[i].at
		br._datagram(tg(dg(0x3F, [["u", node.chests[i].agent], ["b", 0]])), Actor.game_s())
	var boxes := func(from: int) -> Array: return log.slice(from).filter(func(e): return e[0] == 0xD4)  # spec: a tome's capture dialog opened
	var m := log.size()
	click.call(0)
	await t.get_tree().create_timer(0.3).timeout
	ok("the stage's first chest opened holds a tome: one owed (%d) and its dialog (%d opened)" % [int(st.tomes_owed), boxes.call(m).size()], int(st.tomes_owed) == 1 and not boxes.call(m).is_empty() and node.chests[0].open)
	ok("one dialog with its cards %s (0xD7), no button box and no skill-list window (0x7E, 0xC3, 0xE0: %d)" % [str(cards_sent(log, m)), log.slice(m).filter(func(e): return e[0] in [0x7E, 0xC3, 0xE0]).size()],
		boxes.call(m).size() == 1 and cards_sent(log, m) == st.tome_cards and not st.tome_cards.is_empty() and log.slice(m).all(func(e): return not e[0] in [0x7E, 0xC3, 0xE0]))
	m = log.size()
	click.call(1)
	await t.get_tree().create_timer(0.3).timeout
	ok("the second chest does not (owed %d, %d new dialogs)" % [int(st.tomes_owed), boxes.call(m).size()], node.chests[1].open and int(st.tomes_owed) == 1 and boxes.call(m).is_empty())
	node.place()  # a new loop's chests
	await t.get_tree().create_timer(0.5).timeout
	click.call(2)
	await t.get_tree().create_timer(0.3).timeout
	ok("a new loop's first chest holds one again (owed %d)" % int(st.tomes_owed), int(st.tomes_owed) == 2)
	# milestone (author 11-08, his last word: "elite tome drops should match a players prof or second prof, because cap signet fills the gap of exact match with boss prof"): the boss's death drops one elite tome of HER
	# professions, built and fitting her weapon, in place of its regular tome; she learns it and can cast it
	var epool: Array = br.tomes.elite_pool(k)
	print("opengw demo: tomerows her usable elite pool (built, the weapon fits): %s" % str(epool))
	ok("her elite pool is the ledger's elites of her own professions (%s of %s)" % [str(epool), str(br.tomes.professions(k))], not epool.is_empty() and epool.all(func(e): return Content.elite(int(e)) and int(Content._ref("skills")[str(int(e))].profession) in br.tomes.professions(k)))
	var foe: Node = t.get_tree().get_nodes_in_group("actors").filter(func(x): return x.hostile and x != pl and x.alive() and br.agents.has(x.get_instance_id()))[0]
	foe.set_meta("boss", true)
	st.tomes_owed = 0  # the chests' regular tomes are not this claim's: none owed, so the next box is the boss's elite one
	br._datagram(tg(dg(0x5A, [])), Actor.game_s())  # its dialog closed (Cancel), as the client does before the boss: one dialog up at a time (rev)
	var was := int(st.tomes_owed)
	var learned0: Array = st.learned.duplicate()
	var slot0: int = br.tomes.slot(k)
	var m2 := log.size()
	foe.take_damage(int(foe.max_health) * 10, pl)
	await t.get_tree().create_timer(0.5).timeout
	ok("B13: the boss's death ends the stage: its reward is a regular tome (owed %d, was %d) and the boss owes exactly one elite tome (elite_owed %d), nothing learned yet (%s)" % [int(st.tomes_owed), was, int(st.elite_owed), str(st.learned.filter(func(x): return not learned0.has(x)))], int(st.tomes_owed) == was + 1 and int(br.cfg.tome.stage_end) == 1 and int(st.elite_owed) == 1 and st.learned.filter(func(x): return not learned0.has(x)).is_empty())
	if task.state(tq).state == "turn_in":  # the three chests are done: its REWARD box comes first, and its pick asks for the next box
		br._datagram(tg(dg(0x3B, [["u", 0x800000 | int(tq.wire_id) << 8 | 7]])), Actor.game_s())
	else:
		br.tomes.box(k, Actor.game_s())  # the next load asks for an owed tome's box
	await t.get_tree().create_timer(0.5).timeout
	var ro: Dictionary = br.tomes.offer(k)  # review 1, 2: both of the boss's tomes as they come, the stage-end (regular) one first
	var rcards: Array = cards_sent(log, m2)
	ok("B13: the stage-end tome's dialog comes first: its cards %s are a regular offer %s of ONE of her professions (%d of %s)" % [str(rcards), str(ro.get("skills")), int(ro.get("profession", 0)), str(br.tomes.professions(k))],
		rcards == ro.get("skills") and not ro.get("elite", true) and ro.skills.size() == 3 and ro.skills.all(func(i): return ro.skills.count(i) == 1 and not Content.elite(int(i)) and int(Content._ref("skills")[str(int(i))].profession) == int(ro.profession)) and int(ro.profession) in br.tomes.professions(k))
	var r0: int = int(rcards[0]) if not rcards.is_empty() else 0
	m2 = log.size()
	br._datagram(tg(dg(0x5B, [["u", r0]])), Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	ok("its OK learns its first card %d (learned %s, regular owed %d, was %d)" % [r0, str(st.learned.filter(func(x): return not learned0.has(x))), int(st.tomes_owed), was], st.learned.has(r0) and int(st.tomes_owed) == was)
	learned0 = st.learned.duplicate()
	slot0 = br.tomes.slot(k)
	var eo: Dictionary = br.tomes.offer(k)
	ok("B13: the elite tome offers three distinct elite cards %s of ONE of her own professions (%d of %s), all in the ledger" % [str(eo.get("skills")), int(eo.get("profession", 0)), str(br.tomes.professions(k))],
		eo.get("elite", false) and eo.skills.size() == 3 and eo.skills.all(func(i): return eo.skills.count(i) == 1 and Content.elite(int(i)) and epool.has(int(i)) and int(Content._ref("skills")[str(int(i))].profession) == int(eo.profession)) and int(eo.profession) in br.tomes.professions(k))
	var ecards: Array = cards_sent(log, m2)
	ok("its dialog offers the elite drawn for it %s, from her elite pool %s" % [str(ecards), str(epool)], not ecards.is_empty() and ecards == eo.skills and st.tome_elite and ecards.all(func(e): return epool.has(int(e))))
	br._datagram(tg(dg(0x5B, [["u", int(ecards[0]) if not ecards.is_empty() else 0]])), Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	var gained: Array = st.learned.filter(func(x): return not learned0.has(x))
	ok("the OK learns that elite of her profession (learned %s, elite_owed %d)" % [str(gained), int(st.elite_owed)], gained.size() == 1 and epool.has(gained[0]) and int(st.elite_owed) == 0)
	ok("it shows on her bar in slot %d (0xDC and 0xD9 went)" % slot0, not gained.is_empty() and pl.bar.has(int(gained[0])) and log.slice(m2).any(func(e): return e[0] == 0xDC and e[1].decode_u16(2) == int(gained[0])) and log.slice(m2).any(func(e): return e[0] == 0xD9 and e[1].decode_u8(6) == slot0))
	pl.energy = pl.max_energy
	var e0: float = pl.energy
	br._datagram(tg(press_dg(int(gained[0]) if not gained.is_empty() else 0, int(k.e.wire_agent), 77)), Actor.game_s())
	await t.get_tree().create_timer(1.0).timeout
	ok("the press of it was answered without a drop (cast of every starter elite: demostarterelites)", not gained.is_empty())  # L1b: the ledger's elite may be any profession's; its cast is the starterelites row's question
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func war_elites(t) -> void:
	## --demotest=warelites (milestone): two more warrior elites built as records, so the boss elite tome draws from more than 379.
	## Each passes the demo pool's rules (built, her weapon fits), takes effect on a cast and ends. 318 Defy Pain: +max health,
	## +20 armor, less damage, an effect on her bar. 364 "Charge!": she and an ally in earshot lose Crippled and move faster.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var Defs := preload("res://skill_defs.gd")
	var D := preload("res://desc_rules.gd")
	var pl = t.m._player
	var pid := int(Players.local().wire_agent)
	for id in [318, 364]:
		ok("%d is in the demo pool's rules: built %s, her weapon fits %s" % [id, br.tomes.built(id), pl.weapon_fits(id, preload("res://skill_user.gd").skill(id))],
			br.tomes.built(id) and pl.weapon_fits(id, preload("res://skill_user.gd").skill(id)))
	var hp0 := int(pl.max_health)
	var ar0: int = pl.effects.armor_bonus()
	var m0 := log.size()
	Defs.cast(318, pl, pl, 12)
	await t.get_tree().create_timer(0.3).timeout
	var add := D.value(318, 1, 12)
	ok("Defy Pain: max health %d -> %d (+%d), armor bonus %d -> %d, %d less damage" % [hp0, pl.max_health, add, ar0, pl.effects.armor_bonus(), D.value(318, 2, 12)],
		int(pl.max_health) == hp0 + add and pl.effects.armor_bonus() == ar0 + 20 and int(pl.effects.boosts.get("reduce_first", {}).get(318, [0])[0]) == D.value(318, 2, 12))
	ok("Defy Pain shows on her effects bar (0x42 318)", log.slice(m0).any(func(e): return e[0] == 0x42 and e[1].decode_u32(2) == pid and e[1].decode_u16(6) == 318))
	var mates: Array = preload("res://generic_skill.gd").party_of(pl).filter(func(o): return o != pl and o.alive() and pl.dist(o) <= Content.range_in("earshot_aggro", 1000.0))
	ok("an ally in earshot (%d)" % mates.size(), not mates.is_empty())
	var al = mates[0] if not mates.is_empty() else pl
	for who in [pl, al]:
		preload("res://fx.gd").condition(who, "crippled", 30.0)
	var fast := func(who) -> float: return float(who.effects.boosts.get("speed", {}).get(364, [0.0])[0])
	Defs.cast(364, pl, pl, 12)
	await t.get_tree().create_timer(0.3).timeout
	ok("\"Charge!\": both lose Crippled (%s, %s) and move %.2f / %.2f faster" % [pl.effects.conditions.keys(), al.effects.conditions.keys(), fast.call(pl), fast.call(al)],
		not pl.effects.conditions.has("crippled") and not al.effects.conditions.has("crippled") and is_equal_approx(fast.call(pl), 0.33) and is_equal_approx(fast.call(al), 0.33))
	for i in 50:  # Defy Pain lasts 20 s at any rank; "Charge!" 11 s at 12
		if pl.effects.boosts.get("health", {}).is_empty() and fast.call(pl) == 0.0:
			break
		await t.get_tree().create_timer(0.5).timeout
	ok("both end: max health %d (was %d), armor bonus %d, no reduce or speed boost left, 0x44 sent" % [pl.max_health, hp0, pl.effects.armor_bonus()],
		int(pl.max_health) == hp0 and pl.effects.armor_bonus() == ar0 and not pl.effects.boosts.get("reduce_first", {}).has(318)
		and fast.call(pl) == 0.0 and fast.call(al) == 0.0 and log.slice(m0).any(func(e): return e[0] == 0x44 and e[1].decode_u32(2) == pid))
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


const NPC_ROUTE_MAX := 1500.0  # fix: an outpost npc is this many game units at most by the pathing from the arrival


func npcplace(t) -> void:
	## --demotest=npcplace (--zone=map148 / map163 / map165, modules foes, heroes, bridge, chests; fix, rev's 163 take): every bridge-only outpost npc
	## (the merchant, the skill trainer) is spawned (its 0x20 sent), stands on the arrival's own piece of the pathing, and the pathing walks from the
	## arrival to it in at most NPC_ROUTE_MAX units, ending on it (not behind a wall, not off the ground).
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var GenFoes := preload("res://modules/foes/gen_foes.gd")
	var start: Vector3 = t.m._start
	var home := GenFoes.region(start)
	var ids: Array = []  # rev: every bridge npc row's npc id (shrines, Reaper, trainers, merchant), each once
	for key in br.cfg.keys():
		var v = br.cfg[key]
		if v is Dictionary and v.has("npc"):
			ids.append(int(v.npc))
		if v is Dictionary and v.has("rows"):
			ids += v.rows.filter(func(r): return r is Dictionary and r.has("npc")).map(func(r): return int(r.npc))
	ok("each bridge npc row has its own npc id %s (rev: the shrines took 2395-2397, the merchant's and the skill trainer's)" % str(ids), ids.size() >= 5 and ids.all(func(i): return ids.count(i) == 1))
	for w in [br.merchant, br.skill_trainer]:
		var name := String(w.key)
		var sent: bool = log.any(func(e): return e[0] == 0x20 and e[1].decode_u32(2) == int(w.id))
		var at := Game.to_world(w.at.x, w.at.y, -start.y / Game.SCALE)  # at the arrival's height
		var route: PackedVector3Array = Game.nav.path(start, at)
		var length := 0.0  # from the arrival, its first leg too
		var last := Game.to_ref(start)
		for q in route:
			length += Game.to_ref(q).distance_to(last)
			last = Game.to_ref(q)
		var ends: float = Game.to_ref(route[-1]).distance_to(w.at) if not route.is_empty() else INF
		ok("%s, %s: spawned (agent %d, its 0x20 %s), at (%.0f, %.0f) on the arrival's piece (region %d, the arrival's %d), the pathing reaches it in %.0f units (at most %.0f), ending %.0f from it" % [Game.zone, name, int(w.id), "sent" if sent else "NOT sent", w.at.x, w.at.y, GenFoes.region(at), home, length, NPC_ROUTE_MAX, ends],
			int(w.id) > 0 and sent and home >= 1 and GenFoes.region(at) == home and not route.is_empty() and length <= NPC_ROUTE_MAX and ends <= 50.0)
		var rng := float(br.cfg[name].range)
		ok("%s, %s: within its talk range of the arrival (%.0f of %.0f; rev: the client does not walk up to a clicked npc)" % [Game.zone, name, Game.to_ref(start).distance_to(w.at), rng], Game.to_ref(start).distance_to(w.at) <= rng)
		var mark := log.size()
		w.wants.clear()
		br._datagram(tg(dg(0x39, [["u", int(w.id)], ["b", 0]])), Actor.game_s())  # the plain path: target + Space at the arrival
		await t.get_tree().create_timer(0.3).timeout
		var opener := 0xCB if w == br.skill_trainer else (0xCA if name == "merchant" else 0xC3)  # spec: the trainer's page opens with 0xCB [10]; spec: the merchant's list window by 0xCA
		ok("%s, %s: from the arrival, its 0x39 opens the window (0x%X)" % [Game.zone, name, opener], log.slice(mark).any(func(e): return e[0] == opener))


func traineroff(t) -> void:
	## --demotest=traineroff (--zone=map148 / map163 / map165, no knob set; spec, was jobs/spec): skill_trainer_wire's default is 1 now that its page
	## is the client's gold trainer page (type 10), so the skill trainer stands in each of its zones: its agent and one 0x20 of its npc; the merchant stands as before.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var npc := int(br.cfg.skill_trainer.npc)
	var its: int = log.filter(func(e): return e[0] == 0x20 and (e[1].decode_u32(6) & 0xFFFFFFF) == npc).size()
	ok("%s is one of the trainer's zones %s, skill_trainer_wire is %d by default: the trainer stands (agent %d, %d 0x20 of npc %d); the merchant stands (agent %d)" % [Game.zone, str(br.cfg.skill_trainer.zones), int(Content.knob("skill_trainer_wire")), int(br.skill_trainer.id), its, npc, int(br.merchant.id)],
		String(Game.zone) in br.cfg.skill_trainer.zones and int(Content.knob("skill_trainer_wire")) == 1 and int(br.skill_trainer.id) > 0 and its >= 1 and int(br.merchant.id) > 0)
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func skilltrainer(t) -> void:
	## --demotest=skilltrainer (--zone=map148, modules foes, heroes, bridge, chests; B10 L6, spec, spec): the outpost skill trainer on the client's own trainer page
	## (type 10, VnLearnSkill: gold, no faction): its 0x39 sends 0xC4 [the npc], 0xE0 [0, the shop's stock], 0xCB [10] (no 0xC3, no merchant_wire); the page's Accept,
	## 0x3B [0x0A000000 | skill], goes to the one call (n.skill_shop.buy): no point is refused (0xC6 [10, 0]); with a point the point and the gold go, the skill is
	## learned and in the ledger, the page comes again without it; one not offered is refused; any other 0x3B is still a dialog pick. spec (skill_shop.gd): the stock
	## is the outpost's row of trainer_stock at this buy's price, the price the client's table at the points spent this run, a refusal says why, the ledger file
	## keeps the skill after the run ends (_kit).
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var Ledger := preload("res://modules/bridge/ledger.gd")
	Ledger.override_path = "user://ledgertrainer.json"  # its own file, fresh: the seat's real ledger.json is never touched
	Ledger.loaded = false
	Ledger.skills = []
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Ledger.override_path))
	var Player := preload("res://player.gd")
	var tr = br.skill_trainer
	var k = lk(br)
	var st = k.e.state
	var pl = t.m._player
	var since := func(m: int, h: int) -> Array: return log.slice(m).filter(func(e): return e[0] == h)
	var pick := func(sk: int) -> PackedByteArray:
		var b := StreamPeerBuffer.new()
		b.put_u16(0x4D)
		b.put_u8(0xF)
		b.put_u32(0)
		for list in [[], [sk]]:
			b.put_u32(list.size())
			for i in 16:
				b.put_u32(int(list[i]) if i < list.size() else 0)
			b.put_u32(list.size())
			for i in 16:
				b.put_u8(1 if i < list.size() else 0)
			if list.is_empty():
				b.put_u32(0)
		return b.data_array
	var shop = br.skill_shop
	var pr: Array = br.cfg.skill_trainer.price
	var listed := func(m: int) -> Array:  # the skill ids of every 0xE0 since m, in order
		var out := []
		for e in since.call(m, 0xE0):
			out += range(e[1].decode_u32(3)).map(func(i): return e[1].decode_u32(7 + 4 * i))
		return out
	var accept := func(sk: int) -> void: br._datagram(tg(dg(0x3B, [["u", 0x0A000000 | sk]])), Actor.game_s())  # the page's Accept
	ok("148: the skill trainer stands there with no knob set (agent %d, skill_trainer_wire %d, merchant_wire %d)" % [tr.id, int(Content.knob("skill_trainer_wire")), int(Content.knob("merchant_wire"))], tr.id > 0)
	var lv2 := int(Content.data("progression").levels[2].total_xp)
	ok("a level-up gives a skill point (SP-1, as on main): %d at level 1, %d at level 2" % [Player.skill_points_earned(0), Player.skill_points_earned(lv2)], Player.skill_points_earned(lv2) == Player.skill_points_earned(0) + 1)
	st.xp = 0
	st.skill_points_spent = 0
	st.gold = 500
	var mark := log.size()
	pl.global_position = Game.to_world(tr.at.x, tr.at.y, pl.global_position.y)
	br._datagram(tg(dg(0x39, [["u", tr.id], ["b", 0]])), Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	var stock: Array = br.cfg.trainer_stock.map148.get(str(int(st.look.profession)), []).map(func(i): return int(i))
	var rows: Array = shop.stock(k)
	ok("spec: the shop's stock is the outpost's row (map148) for her profession, then the signet, each at this buy's price (%d) and one point (%d rows)" % [int(pr[0]), rows.size()],
		rows.size() == stock.filter(func(i): return not st.learned.has(i)).size() + 1 and int(rows[-1].skill) == 3 and rows.all(func(r): return int(r.gold) == int(pr[0]) and int(r.points) == 1))
	ok("spec: a refusal says why: not sold here, no skill point (%s, %s)" % [shop.buy(k, 999999, 0.0), shop.buy(k, 3, 0.0)],
		shop.buy(k, 999999, 0.0) == "not sold here" and shop.buy(k, 3, 0.0) == "no skill point" and int(st.gold) == 500 and int(st.skill_points_spent) == 0)
	var ids: Array = listed.call(mark)
	var seq: Array = log.slice(mark).map(func(e): return e[0]).filter(func(h): return h in [0xC3, 0xC4, 0xE0, 0xE1, 0xCB, 0x84, 0x85])
	var cb: Array = since.call(mark, 0xCB)
	ok("spec: by it, the trainer page (0xC4 the trainer, 0xE0 list 0 the shop's stock, 0xCB [10]; no 0xC3) %s (%s)" % [str(ids), str(seq)],
		seq.size() >= 3 and seq[0] == 0xC4 and seq[-1] == 0xCB and seq.slice(1, -1).all(func(h): return h == 0xE0) and since.call(mark, 0xC4)[0][1].decode_u32(2) == tr.id
		and since.call(mark, 0xE0).all(func(e): return e[1].decode_u8(2) == 0) and cb.size() == 1 and cb[0][1].decode_u8(2) == 10 and ids == rows.map(func(r): return int(r.skill)))
	var fresh: Array = ids.filter(func(i): return int(i) != 3 and not Ledger.has(int(i)))  # one the account has not unlocked
	var want: int = int((fresh if not fresh.is_empty() else ids.filter(func(i): return int(i) != 3 and not st.learned.has(int(i))))[0])  # spec: the pre-war stock may all be in the starter pool: then one not learned this run
	var had := Ledger.has(want)
	mark = log.size()
	accept.call(want)
	await t.get_tree().create_timer(0.3).timeout
	var c6: Array = since.call(mark, 0xC6)
	ok("spec: Accept on %d with no skill point (level 1): refused (0xC6 [10, 0]), nothing spent, not learned" % want,
		c6.size() == 1 and c6[0][1].decode_u8(2) == 10 and int(st.gold) == 500 and int(st.skill_points_spent) == 0 and Ledger.has(want) == had and not st.learned.has(want))
	st.xp = lv2
	mark = log.size()
	accept.call(want)
	await t.get_tree().create_timer(0.3).timeout
	var ee: Array = since.call(mark, 0xEE).filter(func(e): return e[1].decode_u32(2) == 13)  # the point; the xp set above sends its own 0xEEs
	var again: Array = listed.call(mark)
	ok("level 2, one point: Accept on %d spends the point and %d gold (%d left), unlocks it in the ledger, learns it for the run; 0xEE [13, -1], 0xDC, 0x1C; the page comes again without it %s (spent %d, ee %s)" % [want, int(pr[0]), int(st.gold), str(again), int(st.skill_points_spent), str(ee.map(func(e): return [e[1].decode_u32(2), e[1].decode_s32(6)]))],
		int(st.skill_points_spent) == 1 and int(st.gold) == 500 - int(pr[0]) and Ledger.has(want) and st.learned.has(want) and since.call(mark, 0xC6).is_empty()
		and ee.size() == 1 and ee[0][1].decode_s32(6) == -1 and since.call(mark, 0xDC).size() == 1 and since.call(mark, 0x1C).size() == 1
		and since.call(mark, 0xCB).size() == 1 and not again.is_empty() and not want in again)
	var other := 1
	while other in again or st.learned.has(other):  # one she neither has nor is offered
		other += 1
	mark = log.size()
	accept.call(other)
	await t.get_tree().create_timer(0.3).timeout
	ok("spec: Accept on %d, which the page did not offer: refused (0xC6), nothing spent" % other, since.call(mark, 0xC6).size() == 1 and int(st.gold) == 500 - int(pr[0]) and int(st.skill_points_spent) == 1 and not st.learned.has(other))
	var copies: int = st.learned.count(3)
	st.xp = int(Content.data("progression").levels[3].total_xp)
	mark = log.size()
	accept.call(3)
	await t.get_tree().create_timer(0.3).timeout
	st.xp = int(Content.data("progression").levels[4].total_xp)
	accept.call(3)
	await t.get_tree().create_timer(0.3).timeout
	ok("the Signet of Capture is bought the same way, twice: one more copy each (%d -> %d), in the ledger, the page again each" % [copies, st.learned.count(3)], st.learned.count(3) == copies + 2 and Ledger.has(3) and since.call(mark, 0xCB).size() == 2)
	var paid: int = int(pr[0]) + int(pr[1]) + int(pr[2])  # buys 1, 2 and 3: the table at 0, 1 and 2 points spent
	ok("spec: the price is the client's table at the points spent this run (%d spent, %d gold left of 500; next %d)" % [int(st.skill_points_spent), int(st.gold), shop.price(k)],
		int(st.skill_points_spent) == 3 and int(st.gold) == 500 - paid and shop.price(k) == int(pr[3]))
	st.gold = 0
	st.xp = int(Content.data("progression").levels[5].total_xp)
	ok("spec: a point but no gold: not enough gold (%s)" % shop.buy(k, 3, 0.0), shop.buy(k, 3, 0.0) == "not enough gold" and int(st.skill_points_spent) == 3)
	var picks := []
	br.dialog_pick.connect(func(id: int) -> void: picks.append(id))
	br._datagram(tg(dg(0x3B, [["u", 0x82]])), Actor.game_s())
	ok("spec: any other 0x3B is still a dialog pick (%s)" % str(picks), picks == [0x82])
	st.gold = 500
	var both: Array = br.tomes._pool(k).filter(func(i): return int(i) in shop.stock(k).map(func(r): return int(r.skill)))  # rev's probe: a skill the tome and the trainer both hold
	var gold0 := int(st.gold)
	var spent0 := int(st.skill_points_spent)
	br.tomes.give(k, Actor.game_s())
	if not both.is_empty() and not int(both[0]) in st.tome_cards:
		st.tome_cards = [int(both[0])] + st.tome_cards.slice(1)
	var owed0 := int(st.tomes_owed)
	var card: int = int(st.tome_cards[0]) if not st.tome_cards.is_empty() else 0
	br.tome_page.open[k] = st.tome_cards  # the dialog's cards, as forced above
	br._datagram(tg(dg(0x5B, [["u", card]])), Actor.game_s())  # spec: the tome dialog's OK (its own message, not the trainer page's 0x3B)
	await t.get_tree().create_timer(0.3).timeout
	ok("rev: a tome opened after the trainer's window owns the pick: card %d (the trainer stocks it too) spends the tome (%d -> %d), not a point or gold (gold %d -> %d, spent %d -> %d)" % [card, owed0, int(st.tomes_owed), gold0, int(st.gold), spent0, int(st.skill_points_spent)],
		card != 0 and card != 0 and int(st.tomes_owed) == owed0 - 1 and int(st.gold) == gold0 and int(st.skill_points_spent) == spent0)
	var ready0: float = k.ready_at
	var carry0: Dictionary = st.carry.duplicate()
	st.carry["onward"] = true  # the run's next stop: its load note carries the run's xp and points
	k.ready_at = -1.0
	k.note_at = 0.0
	mark = log.size()
	for _f in 2:  # the tree's physics_frame comes before the nodes' own
		await t.get_tree().physics_frame
	k.ready_at = ready0
	st.carry = carry0
	var e9: Array = since.call(mark, 0xE9)
	ok("spec: the next load's 0xE9 shows the points left where the client keeps them (field 13: %s, the shop's %d; field 14 earned %s)" % [str(e9[0][1].decode_u32(2 + 4 * 13)) if e9.size() > 0 else "none", shop.points(k), str(e9[0][1].decode_u32(2 + 4 * 14)) if e9.size() > 0 else "none"],
		e9.size() > 0 and e9[0][1].decode_u32(2 + 4 * 13) == shop.points(k) and e9[0][1].decode_u32(2 + 4 * 14) == Player.skill_points_earned(int(st.xp)))
	br._kit(k, Actor.game_s())
	var file = JSON.parse_string(FileAccess.get_file_as_string(Ledger.override_path))
	var kept: Array = (file.skills if file is Dictionary else []).map(func(i): return int(i))
	ok("spec: after the run ends (a new run's _kit) the bought skill %d is in the ledger file (%d skills), gone from the run's learned, the points reset (spent %d, price %d)" % [want, kept.size(), int(st.skill_points_spent), shop.price(k)],
		want in kept and 3 in kept and not st.learned.has(want) and int(st.skill_points_spent) == 0 and shop.price(k) == int(pr[0]))
	ok("no message of the path broke a crash rule (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func tomeempty(t) -> void:
	## --demotest=tomeempty (--zone=map146 --look=hero_02: a level-1 hammer Warrior; fix, rev's t10f): with a fresh ledger her tome offers three
	## cards (no weapon filter on tome draws: coordinator 00:50Z) and the dialog goes ONCE over many polls (the open dialog is not sent again; spec: the capture dialog); with an empty
	## pool, no dialog, and "nothing to learn" is said once, not every poll.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var Ledger := preload("res://modules/bridge/ledger.gd")
	Ledger.override_path = "user://ledgerempty.json"  # its own file, fresh: the starter pool
	Ledger.loaded = false
	Ledger.skills = []
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Ledger.override_path))
	for a in t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile):
		if is_instance_valid(a) and a.alive():
			a.take_damage(int(a.max_health) * 10, t.m._player)  # quiet: the poll's tome branch runs only with no foe near
	await t.get_tree().create_timer(1.0).timeout
	var k = lk(br)
	var mark := log.size()
	br.tomes.give(k, Actor.game_s())
	await t.get_tree().create_timer(3.0).timeout  # many polls
	var e0: Array = log.slice(mark).filter(func(e): return e[0] == 0xD7)
	var n: int = e0[0][1].decode_u32(2) if not e0.is_empty() else 0
	var tp := int(k.e.state.tome_profession)
	var have: int = br.tomes._pool(k, [tp]).size() if tp > 0 else 0
	ok("B13: a fresh hammer Warrior's tome: as many cards as the ledger has of its profession %d, up to three, never padded (%d cards of %d; the pool 'built' + ledger), the dialog sent once over 3 s of polls (%d times)" % [tp, n, have, e0.size()], n >= 1 and n == mini(3, have) and e0.size() == 1)
	k.e.state.tomes_owed = 0
	k.e.state.tome_cards = []
	k.e.state.tome_profession = 0
	Ledger.skills = Content.profession_skills(10).map(func(i): return int(i)).filter(func(i): return not Content.elite(i))  # B13: a ledger of a profession none of her party has (10): no card to offer
	print("opengw demo: tomeempty her professions %s" % str(br.tomes.professions(k)))
	Ledger.loaded = true
	var said0: int = br.tomes.empty_said
	mark = log.size()
	br.tomes.give(k, Actor.game_s())
	await t.get_tree().create_timer(3.0).timeout
	ok("no card to offer (the ledger holds no skill of her professions): no dialog over 3 s of polls (%d 0xD7), 'nothing to learn' said once (%d)" % [log.slice(mark).filter(func(e): return e[0] == 0xD7).size(), br.tomes.empty_said - said0],
		log.slice(mark).filter(func(e): return e[0] in [0xD7, 0xD4]).is_empty() and br.tomes.empty_said - said0 == 1)


func tomepage(t) -> void:
	## --demotest=tomepage (--zone=map146, modules foes, heroes, bridge, chests; spec): a tome opens the client's own capture dialog (DlgSkillCapture, 0050e3e0) fed its
	## three cards: one 0xD7 [3, ids] (0080fdc0 appends them) then 0xD4 [] (00812900 opens it), no button box (0x80/0x7E). The dialog's OK, 0x5B [skill] (0091f950), on the
	## 2nd card learns it into the bar; a 0x5B outside the three learns nothing; Cancel, 0x5A [] (0091f920), keeps the tome owed and the Reaper's 0x39 brings the same three back.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var k = lk(br)
	var st = k.e.state
	var Ledger := preload("res://modules/bridge/ledger.gd")
	Ledger.override_path = "user://ledgerpage.json"  # its own file, fresh: the starter pool (the seat's real ledger.json is never touched)
	Ledger.loaded = false
	Ledger.skills = []
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Ledger.override_path))
	br.cfg.tome["pool"] = "all"  # every ledger skill of her profession: three attributes to draw from
	var since := func(m: int, h: int) -> Array: return log.slice(m).filter(func(e): return e[0] == h)
	var ids_of := func(m: int) -> Array:
		var d7: Array = since.call(m, 0xD7)
		return range(d7[0][1].decode_u32(2)).map(func(i): return d7[0][1].decode_u32(6 + 4 * i)) if d7.size() == 1 else []
	var mark := log.size()
	br.tomes.give(k, Actor.game_s())
	var ids: Array = ids_of.call(mark)
	var order: Array = log.slice(mark).map(func(e): return e[0]).filter(func(h): return h in [0xD7, 0xD4, 0x80, 0x7E, 0xC3, 0xE0])
	ok("a tome: the capture dialog, one 0xD7 [3, %s] then 0xD4, no button box and no skill-list window (sent %s)" % [str(ids), str(order)], order == [0xD7, 0xD4] and ids.size() == 3)
	var tp := int(st.tome_profession)
	ok("B13: three distinct cards %s of ONE of his own professions (%d of %s), all in the ledger, and the offer names them" % [str(ids), tp, str(br.tomes.professions(k))],
		ids.size() == 3 and ids.filter(func(i): return ids.count(i) == 1).size() == 3 and tp in br.tomes.professions(k) and br.tomes.offer(k).skills == ids and not br.tomes.offer(k).elite
		and ids.all(func(i): return int(Content._ref("skills")[str(i)].profession) == tp and Ledger.has(int(i))))
	mark = log.size()
	br._datagram(tg(dg(0x5A, [])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("Cancel (0x5A): nothing learned, the tome still owed (%d)" % int(st.tomes_owed), int(st.tomes_owed) == 1 and ids.all(func(i): return not st.learned.has(int(i))))
	mark = log.size()
	br.tomes.reopen(k, Actor.game_s())
	ok("the dialog again after a Cancel: the same three (%s)" % str(ids_of.call(mark)), ids_of.call(mark) == ids and not ids.is_empty())
	mark = log.size()
	var held: bool = br.tomes.reopen(k, Actor.game_s())
	ok("rev (b): the Reaper's 0x39 with the dialog still up sends no second create (0xD7 %d, 0xD4 %d: 0050e3e0's create asserts on a set slot), the tome still held (%s)" % [since.call(mark, 0xD7).size(), since.call(mark, 0xD4).size(), str(held)],
		held and since.call(mark, 0xD7).is_empty() and since.call(mark, 0xD4).is_empty())
	br.tome_page.closed(k)  # what a load or the next loop does (bridge_node _go, _next_loop): the client's dialog is gone with the map
	mark = log.size()
	br.tomes.reopen(k, Actor.game_s())
	ok("after a load the dialog goes again: the same three (%s)" % str(ids_of.call(mark)), ids_of.call(mark) == ids)
	var dw := DropWire.new()
	var tp2 = preload("res://modules/bridge/tome_page.gd").new({wire = dw})
	var went: bool = tp2.open_cards(k, ids, Actor.game_s())
	ok("rev (a): a 0xD7 the wire refuses sends no 0xD4 (sent %s), and no dialog is held open (%s)" % [str(dw.sent), str(tp2.open.has(k))], not went and not 0xD4 in dw.sent and not tp2.open.has(k))
	var other: Array = br.tomes._pool(k).filter(func(i): return not int(i) in ids)
	var outside: int = int(other[0]) if not other.is_empty() else 1
	br._datagram(tg(dg(0x5B, [["u", outside]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("a 0x5B outside the three (%d): refused, nothing learned, the tome still owed" % outside, not st.learned.has(outside) and int(st.tomes_owed) == 1)
	var second: int = int(ids[1]) if ids.size() == 3 else 0
	var at: int = br.tomes.slot(k)
	mark = log.size()
	br._datagram(tg(dg(0x5B, [["u", second]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("OK on the 2nd card (0x5B [%d]): learned into slot %d (0xDC, then 0x1C), the tome spent" % [second, at],
		second > 0 and st.learned.has(second) and k.e.agent.bar.find(second) == at and int(st.tomes_owed) == 0 and since.call(mark, 0xDC).size() == 1 and since.call(mark, 0x1C).size() == 1)
	mark = log.size()
	br._datagram(tg(dg(0x5B, [["u", int(ids[0]) if ids.size() == 3 else 0]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("a second OK with no tome owed learns nothing", since.call(mark, 0xDC).is_empty())
	var mine := [int(st.look.profession), int(st.secondary)]
	var off: int = 0
	for key in Content._ref("skills"):
		if int(Content._ref("skills")[key].profession) > 0 and not int(Content._ref("skills")[key].profession) in mine:
			off = int(key)
			break
	mark = log.size()
	var sent_off: bool = br.tome_page.open_cards(k, [off], Actor.game_s())
	ok("grey case (0050ebe0: OK only for his own professions %s): an offer of only skill %d (profession %d) opens no dialog" % [str(mine), off, int(Content._ref("skills")[str(off)].profession) if off else -1],
		off > 0 and not sent_off and since.call(mark, 0xD7).is_empty() and since.call(mark, 0xD4).is_empty())
	mark = log.size()
	br.tome_page.open_cards(k, [int(ids[0]) if ids.size() == 3 else 0, off], Actor.game_s())
	ok("grey case: an offer of his card %d and %d sends his card alone (%s)" % [int(ids[0]) if ids.size() == 3 else 0, off, str(ids_of.call(mark))], ids.size() == 3 and ids_of.call(mark) == [ids[0]])
	br.tome_page.closed(k)
	var wa = k.e.wire_agent
	k.e.wire_agent = 0  # rev 16:50Z: the agent 0 a link has before its spawn: the wire refuses that 0xD8 (F1)
	mark = log.size()
	var opened: bool = br.tome_page.open_cards(k, ids, Actor.game_s())
	k.e.wire_agent = wa
	var d8drop: Array = br.wire.dropped.filter(func(d): return d[1] == 0xD8)
	ok("a refused 0xD8 (%s) opens nothing: open_cards %s, nothing sent (%s), nothing held open (%s)" % [str(d8drop), str(opened), str(log.slice(mark).map(func(e): return "0x%X" % e[0])), str(br.tome_page.open.has(k))],
		not d8drop.is_empty() and not opened and log.slice(mark).is_empty() and not br.tome_page.open.has(k))
	br.wire.dropped = br.wire.dropped.filter(func(d): return d[1] != 0xD8)  # the forced one: the crash-rule line below is about the path
	var foe9 := 990000 + 9  # fix/loot: a fallen boss whose body the client still has is the box's boss row; gone (0x21), his own agent again
	br.wire.live[foe9] = Actor.game_s()
	br.tome_page.boss = foe9
	mark = log.size()
	br.tome_page.open_cards(k, ids, Actor.game_s())
	var d8a: Array = since.call(mark, 0xD8).map(func(e): return [e[1].decode_u32(2), e[1].decode_u32(6)])
	br.tome_page.closed(k)
	br.wire.live.erase(foe9)
	mark = log.size()
	br.tome_page.open_cards(k, ids, Actor.game_s())
	var d8b: Array = since.call(mark, 0xD8).map(func(e): return [e[1].decode_u32(2), e[1].decode_u32(6)])
	br.tome_page.closed(k)
	br.tome_page.boss = 0
	ok("fix/loot: the boss row is the fallen boss while its body is on the client (%s, want [1, %d]), his own agent once it is gone (%s, want [1, %d])" % [str(d8a), foe9, str(d8b), int(k.agent_id())],
		d8a == [[1, foe9]] and d8b == [[1, int(k.agent_id())]])
	var rows := boss_rows(log, int(k.agent_id()), 990000 + 9)
	ok("every capture dialog open (%d 0xD4) has its boss row first: a 0xD8 [1, his agent %d] since the last 0xD4 (bad at %s; bossCount 0 asserts the client)" % [rows.opens, int(k.agent_id()), str(rows.bad)], rows.opens >= 2 and rows.bad.is_empty())
	ok("no message of the path broke a crash rule (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func merchantoff(t) -> void:
	## --demotest=merchantoff --knob=merchant_wire=0 (fix): the switch off: a 0x39 by the merchant sends nothing: no window. The fallback if the
	## window still asserts (round 2). The skill trainer's page is its own (spec: type 10 by 0xCB), not under this switch.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var pl = t.m._player
	for w in [br.merchant]:
		var mark := log.size()
		pl.global_position = Game.to_world(w.at.x, w.at.y, pl.global_position.y)
		br._datagram(tg(dg(0x39, [["u", int(w.id)], ["b", 0]])), Actor.game_s())
		await t.get_tree().create_timer(0.5).timeout
		var sent: Array = log.slice(mark).map(func(e): return e[0]).filter(func(h): return h in [0xC3, 0xC4, 0x84, 0xE0, 0xE1])
		ok("merchant_wire 0 (%d): a 0x39 by the %s sends no window (%s)" % [int(Content.knob("merchant_wire")), String(w.key), str(sent)], int(Content.knob("merchant_wire")) == 0 and w.id > 0 and sent.is_empty())


func merchant(t) -> void:
	## --demotest=merchant (--zone=map148, modules heroes, bridge, chests; B10 O2): the outpost merchant npc; the client's double click (0x39) opens its
	## window (0xC3, 0xC4, each shelf item's 0x161, 0x84 ids, 0xF9 prices, 0x85); a buy (0x4D type 1) takes the price and bags the kit (0x161, 0x13E),
	## then 0xCC; one too dear is refused (0xC6); a sell (0x4D type 11) pays sell_value and takes the item (0x14D); a kit identifies an item (0x6C).
	var node = t.m.get_node("Chests")
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var mw = br.merchant
	var me = Players.local()
	var pl = t.m._player
	var since := func(m: int, h: int) -> Array: return log.slice(m).filter(func(e): return e[0] == h)
	ok("148: the merchant stands there (agent %d), the outpost's Chests node places no chest" % mw.id, mw.id > 0 and node.chests.is_empty())
	var arrive: Vector3 = pl.global_position
	pl.global_position = Game.to_world(mw.at.x + 800.0, mw.at.y, pl.global_position.y)  # out of range (the merchant stands within range of the arrival: fix)
	var mark := log.size()
	br._datagram(tg(dg(0x39, [["u", mw.id], ["b", 0]])), Actor.game_s())
	ok("a double click from afar opens nothing yet", since.call(mark, 0xCA).is_empty() and since.call(mark, 0xC3).is_empty())
	pl.global_position = arrive
	pl.global_position = Game.to_world(mw.at.x, mw.at.y, pl.global_position.y)
	await t.get_tree().create_timer(0.5).timeout
	var ids: Array = since.call(mark, 0x84)
	var shelf: Array = range(ids[0][1].decode_u32(2)).map(func(i): return ids[0][1].decode_u32(6 + 4 * i)) if ids.size() == 1 else []
	var prices: Array = since.call(mark, 0xF9)
	var seq: Array = log.slice(mark).map(func(e): return e[0]).filter(func(h): return h in [0xC3, 0xCA, 0xC4, 0x161, 0x84, 0xF9, 0x85])
	ok("walked up: the window: a 0x161 per shelf item, 0x84 %s (into the shelf list 0xCA reads), 0xF9 [100, 400], 0xC4 [the merchant], 0xCA [1, 1.0] (008125b0: the list's count and ids, which 0xC3 never gives: spec), 0x85 [1], then 0xCA [11, 1.0] with no 0xC4 between (spec: the Sell tab; 004e60c0 adds a tab per open, its page the type: 00598b60), in that order, and no 0xC3 (%s)" % [str(shelf), str(seq)],
		seq == [0x161, 0x161, 0x84, 0xF9, 0xC4, 0xCA, 0x85, 0xCA] and since.call(mark, 0x85)[0][1].decode_u8(2) == 1 and since.call(mark, 0xCA)[1][1].decode_u8(2) == 11
		and since.call(mark, 0xCA)[0][1].decode_u8(2) == 1 and is_equal_approx(since.call(mark, 0xCA)[0][1].decode_float(3), 1.0)
		and since.call(mark, 0xC4)[0][1].decode_u32(2) == mw.id and shelf.size() == 2
		and prices.size() == 1 and prices[0][1].decode_u32(6) == 100 and prices[0][1].decode_u32(10) == 400)
	## spec (rev: the Buy shelf showed the kits at 0 gold, charged 100 / 400): the VnBuy page prices a row at 2 x its 0x161 value x 0xCA's float
	## (0058f780 / 0058f840, value from 00843990; 0xF9 is not read there), so each kit's value is half its stock row's price.
	var shown: Array = log.filter(func(e): return e[0] == 0x161 and e[1].decode_u32(2) in shelf).map(func(e): return 2 * e[1].decode_u32(21))
	ok("the shelf shows each kit at its stock price: 2 x its 0x161 value = %s, the stock row's %s" % [str(shown), str(br.cfg.merchant.stock.map(func(r): return int(r.price)))],
		shown == br.cfg.merchant.stock.map(func(r): return int(r.price)))
	mark = log.size()
	br._datagram(tg(dg(0x39, [["u", mw.id], ["b", 0]])), Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	seq = log.slice(mark).map(func(e): return e[0]).filter(func(h): return h in [0xC3, 0xCA, 0xC4, 0x161, 0x84, 0xF9, 0x85])
	ok("open it again: the list goes again before the open (0xCA empties it), no second 0x161 (%s)" % str(seq), seq == [0x84, 0xF9, 0xC4, 0xCA, 0x85, 0xCA])
	var tx := func(type: int, gold_give: int, give: Array, gold_get: int, get_ids: Array) -> PackedByteArray:
		var b := StreamPeerBuffer.new()
		b.put_u16(0x4D)
		b.put_u8(type)
		b.put_u32(gold_give)
		for list in [give, get_ids]:
			b.put_u32(list.size())
			for i in 16:
				b.put_u32(int(list[i]) if i < list.size() else 0)
			b.put_u32(list.size())
			for i in 16:
				b.put_u8(1 if i < list.size() else 0)
			if list == give:
				b.put_u32(gold_get)
		return b.data_array
	me.state.gold = 150
	mark = log.size()
	br._datagram(tg(tx.call(1, 100, [], 0, [shelf[0]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	var kit: Dictionary = node.bag[-1] if not node.bag.is_empty() else {}
	ok("buy the identification kit (0x4D type 1, 100 gold): gold 150 -> %d, in the bag with 25 uses, its 0x161 and 0x13E, then 0xCC [1]" % int(me.state.gold),
		int(me.state.gold) == 50 and String(kit.get("item", "")) == "kit_identification" and int(kit.get("uses", 0)) == 25 and since.call(mark, 0x13E).size() == 1
		and since.call(mark, 0xCC).size() == 1 and since.call(mark, 0xCC)[0][1].decode_u8(2) == 1)
	## spec (rev: the bought kit's double-click asserted itemTool != ITEM_TOOLS, InvBag.cpp 576): the client reads a kit's tool from its
	## 0x161's modifier 0x25E (00846f30 via 00844230; none = 10, ITEM_TOOLS): identify 1, expert salvage 2.
	var tool_mod := func(w: int, word: int) -> bool:
		var b := PackedByteArray()
		b.resize(4)
		b.encode_u32(0, word)
		return log.any(func(e): return e[0] == 0x161 and e[1].decode_u32(2) == w and e[1].slice(6).hex_encode().contains(b.hex_encode()))
	ok("the bought identification kit's 0x161 names its tool (modifier 0x25E80100); the salvage kit's row 0x25E80200",
		tool_mod.call(int(kit.get("wid", -1)), 0x25E80100) and node.wire.rows.get("kit_expert_salvage", {}).get("mods", []) == [0x25E80200])
	mark = log.size()
	br._datagram(tg(tx.call(1, 400, [], 0, [shelf[1]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("buy the salvage kit with 50 gold: refused (0xC6 [1, 0]), no gold or bag change", since.call(mark, 0xC6).size() == 1 and int(me.state.gold) == 50 and node.bag.size() == 1 and since.call(mark, 0xCC).is_empty())
	var weapons: Array = node.wire.rows.keys().filter(func(k): return not Content.resolve_item(String(k) + "~u", false).is_empty())
	var unid: String = String(weapons[0]) + "~u" if not weapons.is_empty() else ""
	node.bag.append({"item": unid, "wid": 20950})
	## spec round 1 (rev: Sell greyed at 0 gold, the salvage kit's click refused, nothing on the wire): a loot weapon's 0x161 is a real drop's,
	## not its starter stand-in's: value (00598ca0 enables Sell on value != 0; the row's price), materials != 0 (the formula; 0 = 0x5E5, which
	## 00524590 refuses), unk1 1, no flags 0x10000000 / 0x1000 / 0x100 (protocol notes's drops 0x22000040). The starter row stays as it was.
	mark = log.size()
	node.wire.show(20950, node.wire_id(unid, false))
	node.wire.show(20951, String(weapons[0]))
	var loot: Array = since.call(mark, 0x161)
	var f161 := func(e: Array) -> Array: return [e[1].decode_u16(14), e[1].decode_u8(16), e[1].decode_u32(17), e[1].decode_u32(21)]  # materials, unk1, flags, value
	ok("a loot weapon's 0x161 is a drop's: materials, unk1 1, flags without 0x10001100, value 10; the starter's not (%s)" % str(loot.map(f161)),
		loot.size() == 2 and f161.call(loot[0])[0] > 0 and f161.call(loot[0])[1] == 1 and f161.call(loot[0])[2] & 0x10001100 == 0 and f161.call(loot[0])[3] == 10
		and f161.call(loot[1])[0] == 0 and f161.call(loot[1])[3] == 0)
	br.wire.items[20950] = true  # in the client's bag, as its 0x13E left it
	br._datagram(tg(dg(0x6C, [["u", int(kit.wid)], ["u", 20950]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("identify (0x6C [the kit, %s]): the item is known (%s), the kit has 24 uses" % [unid, String(node.bag[-1].item)], unid != "" and not String(node.bag[-1].item).ends_with("~u") and int(node.bag[0].uses) == 24)
	mark = log.size()
	br._datagram(tg(tx.call(11, 0, [int(kit.wid), int(kit.wid)], 48, [])), Actor.game_s())  # O2-1 (rev): the same id twice in one sale
	await t.get_tree().create_timer(0.3).timeout
	ok("sell the kit, its id twice in one 0x4D (O2-1): paid once, sell_value 2 a use left, 24 -> +48 gold (%d), off the bag (one 0x14D), the other item kept (%s), 0xCC [11]" % [int(me.state.gold), str(node.bag.map(func(b): return b.item))],
		int(me.state.gold) == 98 and node.bag.size() == 1 and String(node.bag[0].item) == String(unid).trim_suffix("~u") and since.call(mark, 0x14D).size() == 1 and since.call(mark, 0xCC).size() == 1 and since.call(mark, 0xCC)[0][1].decode_u8(2) == 11)
	mark = log.size()
	br._datagram(tg(tx.call(11, 0, [20999], 0, [])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("sell an id not in the bag: refused (0xC6 [11, 0])", since.call(mark, 0xC6).size() == 1 and int(me.state.gold) == 98)
	## spec (rev: Sell sent 0x4A, the fork had no rule for it, nothing sold): 0x4A is TRANSACT's short form, sent when every item goes whole
	## (0091f300 via 00814d10: no count arrays): [u8 type, u32, n + 16 ids given, u32 gold, n + 16 ids received]; the same answer, 0xCC / 0xC6.
	var tx_whole := func(type: int, give: Array, gold: int) -> PackedByteArray:
		var b := StreamPeerBuffer.new()
		b.put_u16(0x4A)
		b.put_u8(type)
		b.put_u32(0)
		b.put_u32(give.size())
		for i in 16:
			b.put_u32(int(give[i]) if i < give.size() else 0)
		b.put_u32(gold)
		b.put_u32(0)
		for i in 16:
			b.put_u32(0)
		return b.data_array
	mark = log.size()
	var drop_wid := int(node.bag[0].wid) if node.bag.size() == 1 else -1
	br._datagram(tg(tx_whole.call(11, [drop_wid], 10)), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("sell the loot weapon by the Sell page's 0x4A (spec; spec: no rule prices it, so the row's sell_default %d): gold 98 -> %d, off the bag, one 0x14D, 0xCC [11]" % [int(br.cfg.merchant.sell_default), int(me.state.gold)],
		int(me.state.gold) == 98 + int(br.cfg.merchant.sell_default) and node.bag.is_empty() and since.call(mark, 0x14D).size() == 1 and since.call(mark, 0xCC).size() == 1)
	# spec: the salvage kit, bought and used by the client's own session (0x77 open, 0x7B pick; the replies' shapes are GUESS rows).
	var M := preload("res://mods.gd")
	var base: Dictionary = Content.resolve_item(String(weapons[0]), false) if not weapons.is_empty() else {}
	var comps: Array = M.components().filter(func(c): return c.part == "prefix" and M.kind_of(base) in c.kinds)
	var modded: Dictionary = M.with_slot(base, "prefix", String(comps[0].mod)) if not comps.is_empty() else {}
	node.drop_from_foe(String(modded.get("name", "")), Vector3.ZERO)
	ok("a foe's modded drop keeps its upgrade in the floor list (%s), shown by its row" % String(node.floor_items[-1].item if not node.floor_items.is_empty() else ""),
		not modded.is_empty() and not node.floor_items.is_empty() and String(node.floor_items[-1].item) == String(modded.id))
	me.state.gold = 500
	mark = log.size()
	br._datagram(tg(tx.call(1, 400, [], 0, [shelf[1]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	var skit: Dictionary = node.bag[-1] if not node.bag.is_empty() else {}
	ok("buy the salvage kit (400 gold): gold 500 -> %d, in the bag with 25 uses" % int(me.state.gold), int(me.state.gold) == 100 and String(skit.get("item", "")) == "kit_expert_salvage" and int(skit.get("uses", 0)) == 25)
	node.bag.append({"item": String(modded.get("id", "")), "wid": 20960})
	br.wire.items[20960] = true
	mark = log.size()
	br._datagram(tg(dg(0x77, [["h", 7], ["u", int(skit.get("wid", 0))], ["u", 20960]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	var op: Array = since.call(mark, 0x163)
	ok("open a salvage session (0x77 [7, the kit, the weapon]): 0x163 [7, the weapon, 1 upgrade] (%d)" % op.size(),
		op.size() == 1 and op[0][1].decode_u16(2) == 7 and op[0][1].decode_u32(4) == 20960 and op[0][1].decode_u32(8) == 1)
	mark = log.size()
	br._datagram(tg(dg(0x7B, [["b", 0]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	var names: Array = node.bag.map(func(b): return String(b.item))
	var kept: bool = names.any(func(n): return n == String(base.id))
	ok("salvage the prefix (0x7B [0]): its component in the bag, the kit at 24, 0x166, then the weapon %s (%s), 0x165 ends it (%s)" % ["kept bare (0x167 [1])" if kept else "destroyed (0x14D)", str(names), str(log.slice(mark).map(func(e): return e[0]))],
		names.has(String(comps[0].id)) and int(node.bag[node.bag.map(func(b): return b.wid).find(int(skit.get("wid", 0)))].uses) == 24
		and since.call(mark, 0x166).size() == 1 and since.call(mark, 0x165).size() == 1
		and ((kept and since.call(mark, 0x167).size() == 1 and since.call(mark, 0x167)[0][1].decode_u8(2) == 1) or (not kept and not names.has(String(modded.id)) and since.call(mark, 0x14D).size() == 1)))
	mark = log.size()
	br._datagram(tg(dg(0x77, [["h", 8], ["u", int(skit.get("wid", 0))], ["u", int(node.bag[-1].wid)]])), Actor.game_s())
	br._datagram(tg(dg(0x7A, [])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("the component has nothing to salvage: 0x77 on it ends at once (0x164, no 0x163); 0x7A with no session open: 0x164", since.call(mark, 0x163).is_empty() and since.call(mark, 0x164).size() == 2)
	## spec (rev: a plain drop's salvage said "nothing to salvage", 0x164): a plain item salvages into materials. 0x163 with no ids; the client
	## shows no window and sends 0x7A itself (004e8e20); the item goes (0x14D), its first material comes as a new stack (0x161 type 11 with the count,
	## 0x13E), a kit use goes, 0x166; the client's 0x79 (00846270) then ends it (0x165).
	var plain: String = String(weapons[0]) + "~u" if not weapons.is_empty() else ""
	var mrow: Array = node.cfg.salvage_materials.get(str(int(node.wire.rows.get(node.wire_id(plain, false), {}).get("materials", 0))), [])
	node.bag.append({"item": plain, "wid": 20970})
	br.wire.items[20970] = true
	var uses0 := int(skit.get("uses", 0))
	mark = log.size()
	br._datagram(tg(dg(0x77, [["h", 11], ["u", int(skit.get("wid", 0))], ["u", 20970]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	op = since.call(mark, 0x163)
	ok("open a salvage of a plain drop (0x77 [11, the kit, %s]): 0x163 [11, the drop, 0 upgrades], no 0x164" % plain,
		op.size() == 1 and op[0][1].decode_u16(2) == 11 and op[0][1].decode_u32(4) == 20970 and op[0][1].decode_u32(8) == 0 and since.call(mark, 0x164).is_empty())
	mark = log.size()
	br._datagram(tg(dg(0x7A, [])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	var mat: Array = since.call(mark, 0x161)
	var got_mat: Array = node.bag.filter(func(b): return String(b.item).begins_with("mat:"))
	ok("its materials (0x7A): the drop gone (0x14D), %s in the bag (%s), its 0x161 type 11 with that count and 0x13E, the kit %d -> %d, 0x166" % [str(mrow[0] if mrow else []), str(got_mat), uses0, int(skit.get("uses", 0))],
		not mrow.is_empty() and not node.bag.map(func(b): return b.wid).has(20970) and since.call(mark, 0x14D).size() == 1
		and got_mat.size() == 1 and String(got_mat[0].item) == "mat:" + String(mrow[0][0]) and int(got_mat[0].count) == int(mrow[0][1])
		and mat.size() == 1 and mat[0][1].decode_u8(10) == 11 and mat[0][1].decode_u32(29) == int(mrow[0][1]) and since.call(mark, 0x13E).size() == 1 and int(skit.get("uses", 0)) == uses0 - 1 and since.call(mark, 0x166).size() == 1)
	mark = log.size()
	br._datagram(tg(dg(0x79, [])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("the client's 0x79 ends it: 0x165", since.call(mark, 0x165).size() == 1)
	node.bag.append({"item": String(modded.get("id", "")), "wid": 20961})
	mark = log.size()
	node.salvage_open(9, int(skit.get("wid", 0)), 20961, me)
	var kept_ok: bool = node.salvage_pick(0, me, 0.9)
	var w_after: String = String(node.bag[node.bag.map(func(b): return b.wid).find(20961)].item) if node.bag.map(func(b): return b.wid).has(20961) else ""
	ok("a roll that keeps it (0.9): the weapon stays in the bag without its upgrade, its colour kept (RY-1: %s), 0x167 [1], no 0x14D for it" % w_after,
		kept_ok and M.slots_of(Content.resolve_item(w_after, false)).is_empty() and String(Content.resolve_item(w_after, false).get("base_id", "")) == String(base.id) and since.call(mark, 0x167).size() == 1 and since.call(mark, 0x14D).is_empty())
	node.bag.append({"item": String(modded.get("id", "")), "wid": 20962})
	mark = log.size()
	node.salvage_open(10, 20962, 20962, me)
	ok("not an Expert Salvage Kit as the kit (the weapon itself): 0x164, no session", since.call(mark, 0x164).size() == 1 and since.call(mark, 0x163).is_empty() and node.salvaging.is_empty())
	ok("no message of the path broke a crash rule (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func upgrade_off(t) -> void:
	## --demotest=upgradeoff --knob=apply_wire=0 (B9 apply fix round 1): the switch off: the client's 0x80 and 0x7F are refused with nothing sent (no 0x16A, 0x169,
	## 0x14D or 0x16B): the rune stays in the bag and the armor as it was. Bundle 10 ships with it off until a take applies a rune by the client's own drag.
	var node = t.m.get_node("Chests")
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var R := preload("res://runes.gd")
	var me = Players.local()
	var fit: Array = R.all_keys().filter(func(k): return R.fits(k) and R._row(k).get("best", false))
	node.bag.append({"item": R.item_for(fit[0]).id, "wid": 20900, "agent": 0})
	br.wire.items[20900] = true
	var before: Array = R.slots_of().duplicate()
	var mark := log.size()
	br._datagram(tg(dg(0x80, [["b", int(me.wire_agent) & 0xFF], ["b", 0], ["u", 7001], ["b", 2]])), Actor.game_s())
	br._datagram(tg(dg(0x7F, [["b", 1], ["u", 20900]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	var sent: Array = log.slice(mark).map(func(e): return e[0]).filter(func(h): return h in [0x16A, 0x169, 0x14D, 0x16B])
	ok("apply_wire 0 (%d): 0x80 and 0x7F refused, nothing sent (%s), the rune still in the bag, the armor as it was (%s)" % [int(Content.knob("apply_wire")), str(sent), str(R.slots_of())],
		int(Content.knob("apply_wire")) == 0 and sent.is_empty() and node.bag.size() == 1 and R.slots_of() == before)


func upgrade_apply(t) -> void:
	## --demotest=upgradeapply (modules foes, heroes, bridge, chests; B9): the client applies a rune to her armor. 0x80 [u16, the target, the relay's worn
	## slot] opens (0x16A, or 0x169 to confirm when that piece already carries an upgrade), 0x7F [slot, the rune] puts it on: her stats follow, the
	## rune is used up (0x14D), the session ends (0x16B). The message shapes are GUESS rows (reference only). The rune is given into the client's bag
	## as a pick leaves it (no rune drops on the client yet: milestone runes).
	var node = t.m.get_node("Chests")
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var R := preload("res://runes.gd")
	var me = Players.local()
	var fit: Array = R.all_keys().filter(func(k): return R.fits(k) and R._row(k).get("best", false))
	var give := func(key: String, wid: int) -> void:
		node.bag.append({"item": R.item_for(key).id, "wid": wid, "agent": 0})
		br.wire.items[wid] = true  # in the client's bag, as its 0x13E left it
	var since := func(m: int, h: int) -> Array: return log.slice(m).filter(func(e): return e[0] == h)
	var hp0: int = R.health()
	give.call(fit[0], 20900)
	var mark := log.size()
	br._datagram(tg(dg(0x80, [["b", int(me.wire_agent) & 0xFF], ["b", 0], ["u", 7001], ["b", 2]])), Actor.game_s())
	var open: Array = since.call(mark, 0x16A)
	ok("0x80 on her chest piece (worn slot 2), no upgrade there: 0x16A [session, the item, no ids] to her, no 0x169 (%s)" % str(log.slice(mark).map(func(e): return e[0])),
		open.size() == 1 and open[0][1].decode_u32(4) == 7001 and since.call(mark, 0x169).is_empty())
	mark = log.size()
	br._datagram(tg(dg(0x7F, [["b", 1], ["u", 20900]])), Actor.game_s())
	var gone: Array = since.call(mark, 0x14D)
	ok("0x7F [slot, the rune]: on her chest (%s), her max health +%d, the rune used up (0x14D [1, it]), the session ends (0x16B), 0x3B attr sync & 0x5D chat feedback sent" % [str(R.slots_of()), R.health() - hp0],
		String(R.slots_of()[1]) == fit[0] and R.health() > hp0 and node.bag.is_empty() and gone.size() == 1 and gone[0][1].decode_u32(4) == 20900 and since.call(mark, 0x16B).size() == 1 and not since.call(mark, 0x3B).is_empty() and since.call(mark, 0x5D).any(func(e): return "Applied " in said_of(e[1])))
	give.call(fit[-1], 20901)
	mark = log.size()
	br._datagram(tg(dg(0x80, [["b", int(me.wire_agent) & 0xFF], ["b", 0], ["u", 7001], ["b", 2]])), Actor.game_s())
	ok("0x80 on the same piece, now carrying a rune: 0x169 [0, the item] asks to confirm, no 0x16A", since.call(mark, 0x169).size() == 1 and since.call(mark, 0x169)[0][1].decode_u32(3) == 7001 and since.call(mark, 0x16A).is_empty())
	br._datagram(tg(dg(0x7F, [["b", 1], ["u", 20901]])), Actor.game_s())
	ok("0x7F after the confirm: the new rune replaces the old one, used up, the session ends", String(R.slots_of()[1]) == fit[-1] and node.bag.is_empty() and since.call(mark, 0x14D).size() == 1 and since.call(mark, 0x16B).size() == 1)
	give.call(fit[0], 20902)
	mark = log.size()
	br._datagram(tg(dg(0x80, [["b", int(me.wire_agent) & 0xFF], ["b", 0], ["u", 7002], ["b", 0xFF]])), Actor.game_s())
	br._datagram(tg(dg(0x7F, [["b", 1], ["u", 20902]])), Actor.game_s())
	ok("on an item she does not wear (worn slot 0xFF): refused, the rune stays in the bag, no 0x14D, the session ends, chat says why", String(R.slots_of()[1]) == fit[-1] and node.bag.size() == 1 and since.call(mark, 0x14D).is_empty() and since.call(mark, 0x16B).size() == 1 and since.call(mark, 0x5D).any(func(e): return "Could not apply " in said_of(e[1])))
	var was_wp := String(me.state.equipped.get("weapon", ""))
	mark = log.size()
	br._datagram(tg(dg(0x30, [["u", 20902]])), Actor.game_s())
	ok("0x30 double-click on a rune does not equip it as a weapon and gives drag hint (%s)" % String(me.state.equipped.get("weapon", "")),
		String(me.state.equipped.get("weapon", "")) == was_wp and node.bag.size() == 1 and since.call(mark, 0x5D).any(func(e): return "Drag " in said_of(e[1])))
	node.bag.append({"item": "wp_shortbow_r0", "wid": 20905, "agent": 0})
	br._datagram(tg(dg(0x30, [["u", 20905]])), Actor.game_s())
	ok("0x30 on a bow equips it with ranged reach (%.0f)" % float(me.agent.weapon().range_inches),
		String(me.state.equipped.get("weapon", "")) == "wp_shortbow_r0" and float(me.agent.weapon().range_inches) >= 1000.0)
	br._datagram(tg(dg(0x30, [["u", 20999]])), Actor.game_s())
	ok("0x30 with an unknown high wid (>= 20000) does not silently revert to starter weapon (%s)" % String(me.state.equipped.get("weapon", "")),
		String(me.state.equipped.get("weapon", "")) == "wp_shortbow_r0")
	ok("no message of the path broke a crash rule (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func consumables(t) -> void:
	## --demotest=consumables (modules foes, heroes, bridge, chests; bundle 6): the consumable rows (the Py4GW map), the drop share, then one item's whole path:
	## the drop, the pick, the client's use (0x7E), its effect on for the row's time (0x42), off (0x44), the item gone (0x14D).
	var node = t.m.get_node("Chests")
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var Drops := preload("res://drops.gd")
	var Defs := preload("res://skill_defs.gd")
	var items: Array = Content.data("items").filter(func(it): return it.get("slot") == "consumable")
	var covered: Array = Drops.consumables()
	var names: Array = covered.map(func(it): return String(it.name))
	ok("%d consumable rows, %d with an effect record on a skill row of the client's, the other %d listed" % [items.size(), covered.size(), items.size() - covered.size()], items.size() == 15 and covered.size() == 12
		and items.all(func(it): return it.has("listed") != (it in covered)) and covered.all(func(it): return Defs.run(int(it.effect)) == "effects" and not Skills.skill(int(it.effect)).is_empty()))
	var band: float = Drops.CHANCE * Drops.CONSUMABLE_SHARE
	ok("the drop roll's lowest %.3f is a consumable, each row in turn; above it none" % band, Drops.consumable(0.0, Drops.CHANCE) == [names[0], 1] and Drops.consumable(band - 0.00001, Drops.CHANCE) == [names[-1], 1] and Drops.consumable(band, Drops.CHANCE).is_empty())
	var foe = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and not a.is_queued_for_deletion() and not a.has_meta("boss"))[0]
	var state: int = Game.rng.state
	var hits := 0
	for i in 400:
		var d: Array = Drops.roll(foe, [], 1.0)
		hits += int(d.size() == 2 and String(d[0]) in names)
	foe.set_meta("boss", true)
	var boss_hits := 0
	for i in 100:
		var d: Array = Drops.roll(foe, [], 1.0)
		boss_hits += int(d.size() == 2 and String(d[0]) in names)
	foe.remove_meta("boss")
	Game.rng.state = state
	ok("of 400 item drops of a plain foe %d are consumables (the share %.2f), a foe that dropped something gets none, a boss none of 100 (%d)" % [hits, Drops.CONSUMABLE_SHARE, boss_hits], hits > 60 and hits < 140 and Drops.roll(foe, [["", 5]], 1.0).is_empty() and boss_hits == 0)
	var played := 0  # B9-2: the played path (main._drop on a module foe, the default rate): a consumable lands on the ground (the client's, a chest drop, or the engine's)
	var ch = t.m.get_node("Chests")
	var f0: int = ch.floor_items.size()
	var table = Content.data("drops")
	for i in 1500:
		var l0: int = t.get_tree().get_nodes_in_group("loot").size()
		t.m._drop(foe, table)
		for d in t.get_tree().get_nodes_in_group("loot").slice(l0):
			played += int(String(d.item) in names)
			d.queue_free()
	played += ch.floor_items.slice(f0).filter(func(f): return Content.resolve_item(String(f.item), false).get("slot") == "consumable").size()
	ok("1500 deaths of a module foe through main._drop at the default rate: %d consumables on the ground (the share %.2f of the 0.10 chance on the foes that rolled no gold)" % [played, Drops.CONSUMABLE_SHARE], played > 5)
	var rn := 0  # B9: a loose rune (an armor_upgrade item the bag resolves) and a loose weapon upgrade (an upgrade item), each their share of a plain foe's item drops; a boss none
	var up := 0
	for i in 400:
		var d: Array = Drops.roll(foe, [], 1.0)
		var rec: Dictionary = Content.resolve_item(String(d[0]), true) if d.size() == 2 else {}
		rn += int(rec.get("slot") == "armor_upgrade")
		up += int(rec.get("slot") == "upgrade")
	foe.set_meta("boss", true)
	var boss_up := 0
	for i in 100:
		var d: Array = Drops.roll(foe, [], 1.0)
		var rec: Dictionary = Content.resolve_item(String(d[0]), true) if d.size() == 2 else {}
		boss_up += int(rec.get("slot") in ["armor_upgrade", "upgrade"])
	foe.remove_meta("boss")
	Game.rng.state = state
	ok("of 400 item drops of a plain foe %d are runes (share %.2f) and %d weapon upgrades (share %.2f), each resolving to its bag item; a boss none of 100 (%d)" % [rn, Drops.RUNE_SHARE, up, Drops.UPGRADE_SHARE, boss_up], rn > 20 and rn < 65 and up > 20 and up < 65 and boss_up == 0)
	Game.rng.state = state
	var pl = t.m._player
	var me = Players.local()
	var kabob: Dictionary = items.filter(func(it): return int(it.model_id) == 17060)[0]
	var sid := int(kabob.effect)
	var sk: Dictionary = Content._ref("skills").get(str(sid), {})  # the client table's own row: scale, bonus, duration
	foe.set_meta("earner", me.agent)
	var kept: Array = preload("res://hooks.gd").ask("loot_roll", [foe, [[kabob.name, 1]]], [])
	var f: Dictionary = node.floor_items[-1] if not node.floor_items.is_empty() else {"wid": 0, "agent": 0, "at": Vector3.ZERO}
	var wid := int(f.wid)
	var of := func(h: int, at := 2) -> Array: return log.filter(func(m): return m[0] == h and m[1].decode_u32(at) == wid)
	var r161: Array = of.call(0x161)
	ok("the drop: a 0x161 with the row's model %d and the stand-in usable type, its 0x135 owner, no 0x15A (live: none on that type), a ground 0x20" % int(kabob.model_id), kept.is_empty() and f.agent > 0 and r161.size() == 1 and r161[0][1].decode_u32(25) == 17060
		and r161[0][1][10] == int(node.cfg.consumable.type) and of.call(0x135).size() == 1 and of.call(0x15A).is_empty() and of.call(0x20, 6).size() == 1)
	pl.global_position = f.at
	br._datagram(tg(dg(0x3F, [["u", int(f.agent)], ["b", 0]])), Actor.game_s())
	ok("the pick: in the bag (0x13E)", node.bag.size() == 1 and int(node.bag[0].wid) == wid and of.call(0x13E, 4).size() == 1)
	var held := String(Game.me.equipped.get("weapon", ""))
	br._datagram(tg(dg(0x30, [["u", wid]])), Actor.game_s())
	ok("a consumable is not equipped: the weapon in hand stays, the item stays in the bag", String(Game.me.equipped.get("weapon", "")) == held and node.bag.size() == 1 and node.held_wid != wid)
	ok("a 0x14D for an item that is in no bag is refused (F23)", not br.wire.send(int(me.wire_player), 0x14D, [1, 20999], Actor.game_s()) and br.wire.dropped.back()[0] == "F23")
	br.wire.dropped.clear()
	var armor0: float = pl.effects.boosts.get("armor", {}).size()
	br._datagram(tg(dg(0x7E, [["u", wid]])), Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	var on: Array = log.filter(func(m): return m[0] == 0x42 and m[1].decode_u16(6) == sid)
	var boost: Array = pl.effects.boosts.get("armor", {}).get(sid, [])
	var secs := float(sk.duration0)
	ok("the client's use (0x7E): effect %d is on: +%d armor for %d s (the skill row's numbers), 0x42 [her agent, the skill, its number, %.0f s]" % [sid, int(sk.scale0), int(secs), on[0][1].decode_float(16) if on.size() == 1 else -1.0],
		secs == 1800.0 and int(sk.scale0) == 5 and boost.size() >= 2 and float(boost[0]) == float(sk.scale0) and float(boost[1]) > secs - 2.0 and float(boost[1]) <= secs
		and on.size() == 1 and on[0][1].decode_u32(2) == int(me.wire_agent) and on[0][1].decode_float(16) > secs - 2.0 and on[0][1].decode_float(16) <= secs
		and absf(float(pl.get_meta("fx_end_%d" % sid, 0.0)) - Actor.game_s() - secs) < 2.0)
	var gone: Array = of.call(0x14D, 4)
	ok("and the item is used up: off the bag, one 0x14D [1, item] (the form is a GUESS)", node.bag.is_empty() and gone.size() == 1 and gone[0][1].decode_u16(2) == 1 and armor0 == 0.0)
	ok("a second 0x14D for the item is refused (F23: it left the bag)", not br.wire.send(int(me.wire_player), 0x14D, [1, wid], Actor.game_s()) and br.wire.dropped.back()[0] == "F23")
	br.wire.dropped.clear()
	br._datagram(tg(dg(0x7E, [["u", wid]])), Actor.game_s())
	await t.get_tree().create_timer(0.3).timeout
	ok("a second use of the same item does nothing (no new 0x42 or 0x14D, nothing dropped: %s)" % str(br.wire.dropped), log.filter(func(m): return m[0] == 0x42 and m[1].decode_u16(6) == sid).size() == 1 and of.call(0x14D, 4).size() == 1 and br.wire.dropped.is_empty())
	for c in pl.get_children():  # the test does not wait 30 minutes: the effect's own timer and boost are cut to 0.2 s, the end is theirs
		if c is Timer and absf(c.time_left - secs) < 2.0:
			c.start(0.2)
	pl.effects.boosts.armor[sid][1] = 0.2
	await t.get_tree().create_timer(0.8).timeout
	var off: Array = log.filter(func(m): return m[0] == 0x44 and on.size() == 1 and m[1].decode_u32(2) == int(me.wire_agent) and m[1].decode_u32(6) == on[0][1].decode_u32(12))
	ok("when its time is up the effect is off: the armor is gone, one 0x44 [her agent, its number]", not pl.effects.boosts.get("armor", {}).has(sid) and off.size() == 1)
	var take := func(model: int) -> Dictionary:  # an item of this model through the drop, the pick and the use
		var it: Dictionary = items.filter(func(x): return int(x.model_id) == model)[0]
		node.drop_from_foe(String(it.name), pl.global_position, me)
		node.pick(node.floor_items.size() - 1, me)
		node.use(node.bag.size() - 1, me)
		return Content._ref("skills").get(str(int(it.effect)), {})
	var e0: float = pl.max_energy
	var h0: float = pl.max_health
	var cake: Dictionary = take.call(22269)
	await t.get_tree().create_timer(0.3).timeout  # max health follows its boost on the effects' tick
	ok("a row with maximum Energy: the pool grows by the row's %d at once (%.0f to %.0f), maximum Health by %d" % [int(cake.bonus0), e0, pl.max_energy, int(cake.scale0)], int(cake.bonus0) == 10 and pl.max_energy == e0 + float(cake.bonus0) and pl.max_health == h0 + float(cake.scale0) and node.bag.is_empty())
	var a0: int = Skills.rank(pl, "any_attribute")
	var corn: Dictionary = take.call(28432)
	ok("a row with +%d to all attributes: an attribute's rank goes from %d to %d" % [int(corn.scale0), a0, Skills.rank(pl, "any_attribute")], int(corn.scale0) == 1 and Skills.rank(pl, "any_attribute") == a0 + 1)
	for model in [31151, 31152, 31153, 28436]:
		var row: Dictionary = take.call(model)
		var id := int(items.filter(func(x): return int(x.model_id) == model)[0].effect)
		var cast: Array = pl.effects.boosts.get("cast", {}).get(id, [])
		var atk: Array = pl.effects.boosts.get("attack", {}).get(id, [])
		ok("model %d: activation times x%.2f = 1 - the row's %d%%, attacks %d%% faster" % [model, float(cast[0]) if cast.size() > 0 else 0.0, int(row.bonus0), int(row.scale0)], cast.size() > 0 and is_equal_approx(float(cast[0]), 1.0 - float(row.bonus0) / 100.0) and atk.size() > 0 and is_equal_approx(float(atk[0]), float(row.scale0) / 100.0))
	var listed: Dictionary = items.filter(func(x): return x.has("listed"))[0]
	ok("a listed row (no record) has no wire row: it does not reach the client's ground", not node.drop_from_foe(String(listed.name), pl.global_position, me) and not node.wire.rows.has(listed.id))
	ok("no message of the path broke a crash rule (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func adrenaline(t) -> void:
	## --demotest=adrenaline (milestone; --look=hero_02, the kit 346 1 331): her bar's adrenaline reaches her client as live's 08:00Z log has it.
	## A landed hit's gain is one 0xCF [agent, 25], the drain one 0xD0 [agent], and Hammer Bash's use one 0xD2 [agent, 331, 0] just before its 0xA0 [50].
	var node = t.m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes, Actor.game_s()])
	node.fake_ready(1)
	await t.get_tree().create_timer(4.0).timeout
	var p = Players.local().agent
	var pid := int(Players.local().wire_agent)
	var adr := func(m: int) -> Array: return log.slice(m).filter(func(e): return e[0] in [0xCF, 0xD0, 0xD2]).map(func(e): return [e[0]] + ([e[1].decode_u32(6)] if e[0] == 0xCF else [e[1].decode_u16(6)] if e[0] == 0xD2 else []))
	var cost: int = preload("res://skills.gd").adrenaline_points(preload("res://skills.gd").skill(331))
	ok("her bar is the kit with Hammer Bash, %d adrenaline points, none yet (%s)" % [cost, str(p.adrenaline)], p.bar.slice(0, 3) == [346, 1, 331] and cost > 0 and p.adrenaline.get(331, 0) == 0)
	Content.overrides["adrenaline_drain_after_s"] = 1.0
	var m0 := log.size()
	p.gain_adrenaline()  # a landed hit (actor.gd and player.gd call it so)
	await t.get_tree().create_timer(2.0).timeout
	ok("a hit's 25, then the drain: 0xCF [her, 25], 0xD0 [her], nothing else (%s)" % str(adr.call(m0)), adr.call(m0) == [[0xCF, 25], [0xD0]] and p.adrenaline.get(331, 0) == 0)
	Content.overrides.erase("adrenaline_drain_after_s")
	var fe: Dictionary = node.agents.values().filter(func(e): return not e.dead and e.actor.alive())[0]
	p.global_position = fe.actor.global_position + Vector3(1.0, 0.0, 0.0)
	var m1 := log.size()
	while p.adrenaline.get(331, 0) < cost:
		p.gain_adrenaline()
	await t.get_tree().create_timer(0.5).timeout
	ok("filled to its %d: the gains sum to it (%s)" % [cost, str(adr.call(m1))], adr.call(m1).all(func(x): return x[0] == 0xCF) and adr.call(m1).reduce(func(s, x): return s + x[1], 0) >= cost)
	var m2 := log.size()
	var b := PackedByteArray()
	b.resize(15)
	b.encode_u16(0, 0x27)
	b.encode_u32(2, 331)
	b.encode_u32(6, 21)
	b.encode_u32(10, int(fe.id))
	node._datagram(tg(b), Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	var seq: Array = log.slice(m2).filter(func(e): return e[0] == 0xD2 or e[0] == 0xA0 and e[1].decode_u32(2) == 50).map(func(e): return e[0])
	var d2: Array = log.slice(m2).filter(func(e): return e[0] == 0xD2)
	ok("Hammer Bash used: one 0xD2 [her, 331, 0] just before its 0xA0 [50] (%s), no 0xD0, her pool spent (%s)" % [str(seq), str(p.adrenaline)],
		seq.slice(0, 2) == [0xD2, 0xA0] and d2.size() == 1 and d2[0][1].decode_u32(2) == pid and d2[0][1].decode_u16(6) == 331 and d2[0][1].decode_u32(8) == 0
		and not adr.call(m2).any(func(x): return x[0] == 0xD0))
	# review (gwca): a self-target instant adrenal skill (345, target 0) sends its 0xD2 too, before its 0xE4
	await t.get_tree().create_timer(2.0).timeout  # Hammer Bash's hit lands: "you lose all adrenaline"
	while p.bar.size() < 4:
		p.bar.append(0)
	p.bar[3] = 345
	var c345: int = preload("res://skills.gd").adrenaline_points(preload("res://skills.gd").skill(345))
	while p.adrenaline.get(345, 0) < c345:
		p.gain_adrenaline()
	await t.get_tree().create_timer(0.5).timeout
	var m3 := log.size()
	b.encode_u32(2, 345)
	b.encode_u32(10, 0)
	node._datagram(tg(b), Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	var seq3: Array = log.slice(m3).filter(func(e): return e[0] in [0xD2, 0xE4, 0xD0]).map(func(e): return [e[0], e[1].decode_u16(6) if e[0] != 0xD0 else 0])
	ok("345, a self-target instant: 0xD2 [her, 345] before its 0xE4, no 0xD0 (%s; Hammer Bash keeps %d)" % [str(seq3), p.adrenaline.get(331, 0)],
		seq3.slice(0, 2) == [[0xD2, 345], [0xE4, 345]] and not seq3.any(func(x): return x[0] == 0xD0))
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


class DropWire:
	## tomepage (rev (a)): a wire that refuses 0xD7, as a broken rule would (wire.gd send: false, nothing left).
	var sent := []
	func send(_to: int, h: int, _v: Array, _now: float) -> bool:
		if h == 0xD7:
			return false
		sent.append(h)
		return true
