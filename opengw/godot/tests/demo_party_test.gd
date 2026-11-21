extends RefCounted
## Hero, party, drive, cityheroes and heropick tests, split from demo_test.gd and delegated via demo_test.gd:run().

const Game := preload("res://game.gd")
const Actor := preload("res://actor.gd")
const Content := preload("res://content.gd")
const GenFoes := preload("res://modules/foes/gen_foes.gd")
const Skills := preload("res://skills.gd")
const SkillUser := preload("res://skill_user.gd")
const Players := preload("res://players.gd")
const PartyAI := preload("res://party_ai.gd")
const Heroes := preload("res://modules/heroes/heroes.gd")

const PARTY_ROUTE := ["map148", "map146", "map148", "map146"]
const HEROBAR_ROUTE := ["map148", "map146"]  # then the Reaper's Onward (the seed's stage), back into 148
static var herobar_kept: Array = []  # herobar: her bar as edited in 148
static var herobar_at := ""  # herobar: the stage Onward went to

var host

var fails: int:
	get: return host.fails

var zone_at: int:
	get: return host.zone_at
	set(v): host.zone_at = v

var zone_fails: int:
	get: return host.zone_fails
	set(v): host.zone_fails = v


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


func said_of(b: PackedByteArray) -> String:
	return host.said_of(b)


func heroloss_rule(br) -> bool:
	return host.heroloss_rule(br)


func go_on(t, stop: String, next: String) -> void:
	await host.go_on(t, stop, next)


func heroloss(t) -> void:
	## --demotest=heroloss (modules foes, heroes, bridge, waves, chests; milestone): the Lakeside load sends her 0x37, 0x72 and 0x9B before her skillbar, inside one 300+ datagram burst. They went
	## missing on a client's second zone (rev, ade35ab3): 146 has 16 groups, the burst is 300 datagrams, the relay's socket keeps 221 and its in-frame reader (one read per 250 ms load frame)
	## let the tail overflow, then her 0xDA reached a client with no hero link for her and asserted [GmCtlSkListContext.cpp(574)]. The root is the fork's reader (now its own thread, tested in
	## the fork); this row holds the engine's half: the burst is that big, and her intro is in it, before her skillbar, with nothing dropped by the wire's own checks.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var seq := []
	br.wire.sink = func(_h: int, b: PackedByteArray) -> void: seq.append([b.decode_u16(0), b.decode_u32(2) if b.size() >= 6 else 0, b.decode_u32(4) if b.size() >= 8 else 0])
	br.fake_ready()
	var waited := 0.0
	while (br.ally.stage < 3 or br.agents.size() < 30) and waited < 20.0:
		await t.get_tree().create_timer(0.1).timeout
		waited += 0.1
	await t.get_tree().create_timer(1.5).timeout
	var id: int = br.ally.id
	var first := func(h: int, field: int) -> int:
		for i in seq.size():
			if seq[i][0] == h and seq[i][field] == id:
				return i
		return -1
	var i37: int = first.call(0x37, 1)
	var i72: int = first.call(0x72, 2)
	var i9b: int = first.call(0x9B, 1)
	var ida: int = first.call(0xDA, 1)
	print("opengw demo: heroloss: %d sends, her 0x37 at %d, 0x72 at %d, 0x9B at %d, 0xDA at %d, %d foes" % [seq.size(), i37, i72, i9b, ida, br.agents.size()])
	ok("the load is a burst past what a socket keeps (%d sends, 221 fit)" % seq.size(), seq.size() > 250)
	ok("her 0x37, 0x72 and 0x9B are sent (%d %d %d), each before her skillbar (0xDA at %d)" % [i37, i72, i9b, ida], i37 >= 0 and i72 > i37 and i9b >= 0 and ida > i72 and ida > i9b)
	ok("the wire dropped nothing, F19 included (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())
	ok("the F19 rule: a skillbar for a live agent with no hero link is refused and says so, and so are its health and values", await heroloss_rule(br))


func herostream(t) -> void:
	## --demotest=herostream (--zone=map163, an outpost; spec, rev t11d6/t11d7): her K-window tab looks her items up by the stream her 0x72 names (00524540 -> the hero record
	## +8, 0081c100) and asserted 'inventory' [ItCliApi 488] on 0, which no 0x144 opens. Her load opens her own stream (0x144 [stream, is_hero 1]) before her 0x72, and the
	## 0x72 names it; the wire drops nothing (F29-F31).
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var seq := []
	br.wire.sink = func(h: int, b: PackedByteArray) -> void: seq.append([h, b])
	br.fake_ready()
	var waited := 0.0
	while br.ally.stage < 2 and waited < 20.0:
		await t.get_tree().create_timer(0.1).timeout
		waited += 0.1
	var id: int = br.ally.id
	var i72 := -1
	var i44 := -1
	for i in seq.size():
		if seq[i][0] == 0x72 and seq[i][1].decode_u32(4) == id:
			i72 = i
	var inv: int = seq[i72][1].decode_u32(8) if i72 >= 0 else -1
	for i in seq.size():
		if seq[i][0] == 0x144 and seq[i][1].decode_u16(2) == inv:
			i44 = i
	ok("163 (an outpost): her 0x72 (at %d) names her own stream %d, opened before it by 0x144 [%d, is_hero %d] (at %d)" % [i72, inv, inv, seq[i44][1].decode_u8(4) if i44 >= 0 else -1, i44],
		i72 >= 0 and inv > 1 and i44 >= 0 and i44 < i72 and seq[i44][1].decode_u8(4) == 1)
	ok("the wire dropped nothing (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func hero(t, warrior: bool) -> void:
	## --demotest=hero: the one hero over the fake wire. The order and ids; it walks, fights with its wand, takes a foe's blow, dies; each client
	## verb (0x1A 0x1B 0x15 0x16) moves the engine and is echoed; the player's restart brings it back with the same id. warrior: the ally is
	## the warrior row (--demotest=herowar): only the order and the body.
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	node.cfg.death_mode = "restart"  # B1-6: this row kills both bodies and brings them back; a run's wipe would leave the stage
	Content.overrides["ally_model_wait_s"] = 1.0
	Content.overrides["ally_row_wait_s"] = 0.5
	if warrior:
		node.ally.cfg.row = "hero_02"
	node.ally.named = false
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	node.fake_ready()
	while node.ally.stage < 1:
		await t.get_tree().create_timer(0.05).timeout
	node._restart(lk(node), Actor.game_s())  # the player falls and rises in the model wait: the client hears nothing of the hero until its 0x37
	node.ally.actor.take_damage(node.ally.actor.health + 100000, p)  # a death in the model wait is silent too, and the next restart stands the hero up
	await t.get_tree().create_timer(0.1).timeout
	node._restart(lk(node), Actor.game_s())
	var early := log.filter(func(e): return e[1].size() >= 6 and (e[0] == 0x2C or e[0] == 0xF1) and e[1].decode_u32(2) == 90 or e[0] == 0xA2 and e[1].size() >= 10 and e[1].decode_u32(6) == 90)
	ok("restart at stage 1: no 0x2C, 0xF1 or 0xA2 for agent 90 yet (%d)" % early.size(), early.is_empty() and node.ally.stage == 1 and node.ally.actor.alive() and not node.ally.down)
	await t.get_tree().create_timer(4.0).timeout
	var a = node.ally.actor
	var ai = a.get_node("PartyAI")
	var at := func(h: int, from := 0, agent := -1, off := 2) -> int:  # first message with this header (and the u32 at off) from `from`
		for i in range(from, log.size()):
			if log[i][0] == h and (agent < 0 or log[i][1].decode_u32(off) == agent):
				return i
		return -1
	var n := func(h: int, agent: int, off := 2, from := 0) -> int:
		return log.slice(from).filter(func(e): return e[0] == h and e[1].decode_u32(off) == agent).size()
	var i74: int = at.call(0x74)
	var i56: int = at.call(0x56, i74 + 1)
	var i20: int = at.call(0x20, i56 + 1, 90)
	var i9f: int = at.call(0x9F, i20 + 1, 42)
	var i35: int = at.call(0x35, i9f + 1, 90)
	var i37: int = at.call(0x37, i35 + 1, 90)
	var i72: int = at.call(0x72, i37 + 1)
	var i1c3 := -1
	for i in range(i72 + 1, log.size()):
		if log[i][0] == 0x1C3 and log[i][1].decode_u16(6) == 90:  # party, owner, agent: u16 each
			i1c3 = i
			break
	ok("order: 0x74 0x56 0x20 0x9F 0x35 0x37 0x72 0x1C3 (%s)" % str([i74, i56, i20, i9f, i35, i37, i72, i1c3]), i74 >= 0 and i56 > i74 and i20 > i56 and i9f > i20 and i35 > i9f and i37 > i35 and i72 > i37 and i1c3 > i72 and log.filter(func(e): return e[0] == 0x1C3).size() == 1)
	ok("the 0x20 wears the player's token and agent 90 (under the foes' 100)", i20 >= 0 and log[i20][1].decode_u32(43) == 0xBAADF00D and int(node.cfg.first_agent) > 90)
	ok("0x37 and 0x74 went out once each", n.call(0x37, 90) == 1 and log.filter(func(e): return e[0] == 0x74).size() == 1)
	ok("0x72 carries her hero id (her row's number), agent 90 and Guard (1)", i72 >= 0 and log[i72][1].decode_u16(2) == node.ally.hero_id and node.ally.hero_id > 0 and log[i72][1].decode_u32(4) == 90 and log[i72][1].decode_u32(12) == 1)
	var row: Dictionary = node.look.roster.heroes.filter(func(r): return r.id == node.ally.cfg.row)[0]
	var prof := int(row.profession)
	var b7: Array = log.filter(func(e): return e[0] == 0xB7 and e[1].decode_u32(2) == int(node.ally.id))
	ok("fix C2: her agent has its profession row: one 0xB7 [%d, %d, %d, 0], after her 0x37 (at %d; the 0x37 makes the attribute row the 0xB7 handler asserts on, 00818520; live: a pet's 0x37, then its lone 0xB7) (%s)" % [int(node.ally.id), prof, int(a.get_meta("secondary", 0)), i37, str(b7.map(func(e): return [log.find(e)] + Array(e[1].slice(6, 9))))],
		b7.size() == 1 and Array(b7[0][1].slice(6, 9)) == [prof, int(a.get_meta("secondary", 0)), 0] and i37 >= 0 and log.find(b7[0]) > i37)
	ok("the engine ally: profession %d, a hero, the row's bar, in the party, not a foe" % prof, a.get_meta("profession") == prof and ai.kind == "hero" and a.bar.slice(0, row.bar.size()) == row.bar.map(func(x): return int(x)) and a.is_in_group("party") and not a.hostile and not node.agents.has(a.get_instance_id()))
	ok("0x74 and her npc's 0x56 carry the row's body file %d (not the old stand-in's, F18)" % int(row.body.file), log[i74][1].decode_u32(7) == int(row.body.file) and log[i56][1].decode_u32(2) == int(node.ally.cfg.npc) and log[i56][1].decode_u32(6) == int(row.body.file))
	var i57: int = log.map(func(e): return e[0] == 0x57 and e[1].decode_u32(2) == int(node.ally.cfg.npc)).find(true)
	ok("milestone: the 0x74's second file (the portrait's, applied only if nonzero) is the first file of her 0x57 (%d)" % log[i74][1].decode_u32(11), i57 >= 0 and log[i74][1].decode_u32(11) != 0 and log[i74][1].decode_u32(11) == log[i57][1].decode_u32(10))
	var iae: int = at.call(0xAE, i20 + 1, 90)
	ok("her body by transmo: 0xAE [90, %d] after her 0x20 (%d > %d)" % [int(node.ally.cfg.npc), iae, i20], iae > i20 and iae < i9f and log[iae][1].decode_u32(6) == int(node.ally.cfg.npc))
	ok("0x74 and 0x56 name profession %d" % prof, log[i74][1].decode_u8(5) == prof and log[i56][1].decode_u8(2 + 24) == prof)
	var r74: PackedByteArray = log[i74][1]
	var app: Dictionary = node.look.roster.appearances.filter(func(x): return x.id == row.appearance)[0]
	var look: int = preload("res://modules/bridge/ally.gd").look_bits(app, prof)
	var i59: int = log.map(func(e): return e[0] == 0x59 and e[1].decode_u32(6) == int(node.ally.id)).find(true)
	var merc_arm: Array = preload("res://modules/bridge/ally.gd").armour_bits(app)
	ok("milestone: her armour is pinned to the client's layout, not our function: the chest (slot 2, file 0x8000019B, tint 33) is 411 | 33 << 16, the file low and the tint high (%s)" % str(merc_arm), not row.get("merc", false) or merc_arm[0] == 411 | 33 << 16 and merc_arm[1] == 413 | 33 << 16 and merc_arm[2] == 406 | 33 << 16 and merc_arm[3] == 410 | 33 << 16 and merc_arm[4] == 412 | 33 << 16 and merc_arm.slice(5).all(func(x): return int(x) == 11))
	var chars: String = "".join(range(r74.decode_u32(61)).map(func(c): return char(r74.decode_u16(65 + 2 * c))))
	ok("milestone: her row is a mercenary slot (hero %d in 28-35), the 0x74 names her (%s), carries her appearance dword (%d = %d) and her armour arrays" % [r74.decode_u16(2), chars, r74.decode_u32(17), look], not row.get("merc", false) and r74.decode_u32(61) == 0 and r74.decode_u32(17) == 1 or row.get("merc", false) and r74.decode_u16(2) >= 28 and r74.decode_u16(2) <= 35 and chars == node.ally._row[0] and r74.decode_u32(17) == look and i59 >= 0 and log[i59][1].decode_u32(10) == r74.decode_u32(17) and range(10).all(func(k): return r74.decode_u32(21 + 4 * k) == (merc_arm[k] if row.get("merc", false) else 0)))
	var i9b: int = at.call(0x9B, i72)
	var shown := ""  # the 0x9B name is the literal 0x108 0x107 <name> 0x1: the chars between
	for k in range(2, log[i9b][1].decode_u32(6) - 1):
		shown += char(log[i9b][1].decode_u16(10 + 2 * k))
	ok("milestone: her agent is named by a 0x9B after the 0x72 and before her 0x1C3, with the row's name '%s' (agent %d)" % [shown, int(node.ally.id)], i9b > i72 and i9b < i1c3 and log[i9b][1].decode_u32(2) == int(node.ally.id) and shown == String(node.ally._row[0]).left(16) and not shown.is_empty())
	ok("0 dropped so far (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())
	ok("her level on the client's party row: 0x9F 37 [90, L%d] after her 0x1C3 (run he3: Me0 without it)" % a.level, log.slice(i1c3).any(func(e): return e[0] == 0x9F and e[1].decode_u32(2) == 37 and e[1].decode_u32(6) == 90 and e[1].decode_u32(10) == a.level))
	var heroes: Array = preload("res://modules/heroes/heroes.gd").generated_offers(1).filter(func(o): return o.kind == "hero").map(func(o): return o.id)
	ok("the heroes offered are the roster's open rows, none generated (%s)" % str(heroes), heroes == ["hero_02", "hero_03", "hero_46", "hero_47", "hero_48", "hero_49"])  # g4: the four default heroes are rows now
	if warrior:
		ok("warrior: a melee weapon (reach %s)" % str(a.melee), a.melee <= 200.0)
		var lv: int = a.level
		p.gain_xp(100000, "demotest")
		await t.get_tree().create_timer(0.5).timeout
		var told: Array = log.filter(func(e): return e[0] == 0x9F and e[1].decode_u32(2) == 37 and e[1].decode_u32(6) == 90)
		ok("hero_xp: she earns the player's XP, L%d to L%d, and 0x9F 37 tells the client (%s)" % [lv, a.level, str(told.map(func(e): return e[1].decode_u32(10)))],
			a.level > lv and not told.is_empty() and told.back()[1].decode_u32(10) == a.level)
		ok("0 dropped", node.wire.dropped.is_empty())
		var H = preload("res://modules/heroes/heroes.gd")
		H.set_hero_level(a, 1, 0, [])  # Q15: down to level 1, killed, then a level earned while she lies dead
		a.take_damage(a.max_health * 2, null)
		var max1: int = a.max_health
		H.set_hero_level(a, 2, 0, [])
		ok("a dead hero who levels up stays down: L%d, health %d, max %d (was %d), alive %s" % [a.level, a.health, a.max_health, max1, str(a.alive())], a.level == 2 and a.health == 0 and not a.alive() and a.max_health > max1)
		a.revive(a.max_health / 2)
		ok("a resurrection raises her: health %d of %d" % [a.health, a.max_health], a.alive() and a.health == a.max_health / 2)
		return
	ok("caster: a ranged weapon (reach %s)" % str(a.melee), a.melee > 600.0)
	var dgs := func(h: int, vals: Array) -> void: node._datagram(tg(dg(h, vals)), Actor.game_s())
	var bad0: int = node.bad_in
	# walk: the player is moved off; the engine ally follows and 0x29 goes out for agent 90 (6 s after its 0x20)
	var start := Game.to_ref(p.global_position)
	var mark: int = log.size()
	await t.get_tree().create_timer(3.0).timeout  # the 6 s of F11 have passed
	p.global_position = p.nearest_walkable(p.global_position + Game.to_world(5000.0, 0.0, 0.0))  # 5000 game units east
	p.reset_physics_interpolation()
	var from := Game.to_ref(a.global_position)
	await t.get_tree().create_timer(5.0).timeout
	var last := -1
	for i in range(mark, log.size()):
		if log[i][0] == 0x29 and log[i][1].decode_u32(2) == 90:
			last = i
	var moved := Game.to_ref(a.global_position).distance_to(from)
	ok("walk: the engine walked the hero (%.0f game units) and 0x29 for 90 went out (%d), the last within %.0f of where it stands" % [moved, n.call(0x29, 90, 2, mark), Vector2(log[last][1].decode_float(6), log[last][1].decode_float(10)).distance_to(Game.to_ref(a.global_position)) if last >= 0 else -1.0],
		moved > 300.0 and last >= 0 and Vector2(log[last][1].decode_float(6), log[last][1].decode_float(10)).distance_to(Game.to_ref(a.global_position)) < 2.0 * float(node.cfg.move_step))
	# verbs
	var spot := Game.to_ref(a.global_position) + Vector2(300, 0)
	mark = log.size()
	dgs.call(0x1A, [["u", 90], ["f", spot.x], ["f", spot.y], ["u", 0]])
	ok("0x1A: the hero's flag is set at the point and 0x66 echoes it", ai.flag != null and Game.to_ref(ai.flag).distance_to(spot) < 60.0 and at.call(0x66, mark, 90) >= 0)
	dgs.call(0x1A, [["u", 91], ["f", spot.x], ["f", spot.y], ["u", 0]])
	ok("0x1A for another agent does nothing", n.call(0x66, 91, 2, mark) == 0)
	mark = log.size()
	dgs.call(0x1A, [["u", 90], ["f", INF], ["f", INF], ["u", 0]])
	var j: int = at.call(0x66, mark, 90)
	ok("0x1A +inf +inf clears the flag and 0x66 echoes +inf", ai.flag == null and j >= 0 and is_inf(log[j][1].decode_float(6)) and is_inf(log[j][1].decode_float(10)))
	mark = log.size()
	dgs.call(0x1B, [["f", spot.x], ["f", spot.y], ["u", 0]])
	ok("0x1B: the party flag is set and 0x67 echoes it", load("res://party_ai.gd").party_flag != null and Game.to_ref(load("res://party_ai.gd").party_flag).distance_to(spot) < 60.0 and at.call(0x67, mark) >= 0)
	mark = log.size()
	dgs.call(0x1B, [["f", INF], ["f", INF], ["u", 0]])
	ok("0x1B +inf +inf clears the party flag and 0x67 echoes", load("res://party_ai.gd").party_flag == null and at.call(0x67, mark) >= 0)
	# a bad point changes nothing and is not echoed: NaN, one +inf, -inf, off the map, on 0x1A and 0x1B alike
	dgs.call(0x1A, [["u", 90], ["f", spot.x], ["f", spot.y], ["u", 0]])
	dgs.call(0x1B, [["f", spot.x], ["f", spot.y], ["u", 0]])
	var flag0 = ai.flag
	var pflag0 = load("res://party_ai.gd").party_flag
	mark = log.size()
	for q in [[NAN, NAN], [INF, spot.y], [-INF, -INF], [1.0e6, 1.0e6]]:
		dgs.call(0x1A, [["u", 90], ["f", q[0]], ["f", q[1]], ["u", 0]])
		dgs.call(0x1B, [["f", q[0]], ["f", q[1]], ["u", 0]])
	ok("0x1A and 0x1B with NaN, one +inf, -inf or a point off the map: both flags stay, no 0x66 or 0x67", flag0 != null and pflag0 != null and ai.flag == flag0 and load("res://party_ai.gd").party_flag == pflag0 and log.slice(mark).filter(func(e): return e[0] == 0x66 or e[0] == 0x67).is_empty())
	dgs.call(0x1A, [["u", 90], ["f", INF], ["f", INF], ["u", 0]])
	dgs.call(0x1B, [["f", INF], ["f", INF], ["u", 0]])
	mark = log.size()
	dgs.call(0x15, [["u", 90], ["u", 3]])
	ok("0x15 behaviour 3 is refused: Guard stays, no echo", ai.mode == "guard" and at.call(0x62, mark) < 0)
	dgs.call(0x15, [["u", 90], ["u", 0]])
	ok("0x15 0: Fight is the engine's aggressive, 0x62 echoes 0", ai.mode == "aggressive" and at.call(0x62, mark, 90) >= 0 and log[at.call(0x62, mark, 90)][1].decode_u32(6) == 0)
	dgs.call(0x15, [["u", 90], ["u", 1]])
	ok("0x15 1 is Guard", ai.mode == "guard")
	# a fight: the player attacks a foe; the hero swings its wand; a foe hits the hero; avoid stops it fighting
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(x): return x.hostile and x != p and x.alive())
	foes.sort_custom(func(x, y): return p.dist(x) < p.dist(y))
	var f = foes[0]
	f.max_health = 100000
	f.health = 100000
	p.global_position = p.nearest_walkable(f.global_position + Vector3(10, 0, 0))
	a.global_position = p.nearest_walkable(f.global_position + Vector3(14, 0, 0))
	p.reset_physics_interpolation()
	a.reset_physics_interpolation()
	var fid: int = node.agents[f.get_instance_id()].id
	p.attacking = false  # milestone: Guard assists and answers a hit, it does not open (GW)
	p.foe = null
	f.target = p
	var opens = ai.pick_target(null)
	p.take_damage(1, f)
	var answers = ai.pick_target(null)
	f.set_meta("hit_party_at", -1.0e9)
	p.foe = f  # the client's path: her attack target reaches Guard through leader_target, not passed in
	p.attacking = true
	var joins = ai.pick_target(PartyAI.leader_target(p))
	p.attacking = false
	var idle = ai.pick_target(PartyAI.leader_target(p))
	p.foe = null
	ok("milestone: Guard does not open on a foe that has the player targeted but has not hit the party (%s), answers once it has (%s), joins the player's attack (%s), and not her target alone (%s)" % [str(opens), str(answers), str(joins), str(idle)],
		opens == null and answers == f and joins == f and idle == null)
	dgs.call(0x15, [["u", 90], ["u", 2]])
	ok("0x15 2 is Avoid, echoed", ai.mode == "avoid" and n.call(0x62, 90) == 3)
	mark = log.size()
	p.foe = f
	p.attack()
	await t.get_tree().create_timer(5.0).timeout
	var avoid_swings: int = n.call(0xA0, 90, 6, mark)
	ok("avoid: the player fought %d swings and the hero none (%d)" % [n.call(0xA0, 1, 6, mark), avoid_swings], n.call(0xA0, 1, 6, mark) > 0 and avoid_swings == 0)
	dgs.call(0x15, [["u", 90], ["u", 1]])
	mark = log.size()
	await t.get_tree().create_timer(6.0).timeout
	ok("guard: the hero swings its wand at the foe (%d 0xA0 from 90)" % n.call(0xA0, 90, 6, mark), n.call(0xA0, 90, 6, mark) > 0 and n.call(0xA4, 90, 2, mark) > 0 and n.call(0xA3, 90, 10, mark) > 0)
	mark = log.size()
	dgs.call(0x16, [["u", 90], ["u", 99999]])
	ok("0x16 naming no agent changes nothing, no echo", ai.locked == null and at.call(0x63, mark) < 0)
	dgs.call(0x16, [["u", 90], ["u", fid]])
	j = at.call(0x63, mark, 90)
	ok("0x16: the hero locks onto the foe and 0x63 echoes [90, %d]" % fid, ai.locked == f and j >= 0 and log[j][1].decode_u32(6) == fid)
	mark = log.size()
	dgs.call(0x16, [["u", 90], ["u", 0]])
	j = at.call(0x63, mark, 90)
	ok("0x16 target 0 lets go and 0x63 echoes [90, 0]", ai.locked == null and j >= 0 and log[j][1].decode_u32(6) == 0)
	ok("no datagram of the four was refused for size (%d)" % (node.bad_in - bad0), node.bad_in == bad0)
	# a foe hits the hero
	f.target = a
	f.global_position = a.global_position + Vector3(Game.SCALE * 1.0, 0, 0)
	mark = log.size()
	await t.get_tree().create_timer(5.0).timeout
	ok("a foe hits the hero: 0xA3 for agent 90 (%d)" % n.call(0xA3, 90, 6, mark), n.call(0xA3, 90, 6, mark) > 0 and n.call(0xA3, fid, 10, mark) > 0 and n.call(0xA0, fid, 6, mark) > 0)
	# the lock ends with its foe: 0x63 [90, 0] goes out with no click
	dgs.call(0x16, [["u", 90], ["u", fid]])
	mark = log.size()
	f.take_damage(f.health + 100000, a)
	await t.get_tree().create_timer(1.5).timeout
	j = at.call(0x63, mark, 90)
	ok("the locked foe dies: 0x63 [90, 0] unasked, the engine lock is gone", j >= 0 and log[j][1].decode_u32(6) == 0 and ai.locked == null)
	# it dies
	mark = log.size()
	a.take_damage(a.health + 100000, p)
	await t.get_tree().create_timer(1.0).timeout
	ok("death: 0xF1 [90, 16], the engine ally is down and the hero's corpse stays", n.call(0xF1, 90, 2, mark) == 1 and not a.alive() and node.ally.down and is_instance_valid(a))
	ok("no 0x21 for 90", n.call(0x21, 90) == 0)
	# the player falls and is back at the start: same agent, up
	mark = log.size()
	p.take_damage(p.health + 100000, a)
	var waited := 0.0
	while waited < 15.0 and (p._dead or p.health <= 0):
		await t.get_tree().create_timer(0.5).timeout
		waited += 0.5
	await t.get_tree().create_timer(1.0).timeout
	var r1: int = at.call(0xF1, mark, 90)
	var r2: int = at.call(0xA2, r1 + 1, 34) if r1 >= 0 else -1
	var r3: int = at.call(0xA2, r2 + 1, 33) if r2 >= 0 else -1
	var r4: int = at.call(0x2C, r3 + 1, 90) if r3 >= 0 else -1
	ok("restart: the hero is up with the same agent: 0xF1 0 / 0xA2 34 / 0xA2 33 / 0x2C for 90 (%s)" % str([r1, r2, r3, r4]), r4 >= 0 and a.alive() and not node.ally.down and log[r1][1].decode_u32(6) == 0)
	ok("restart: no 0x21 and no second 0x20 for 90; 0x37 and 0x72 once", n.call(0x21, 90) == 0 and n.call(0x20, 90) == 1 and n.call(0x37, 90) == 1 and log.filter(func(e): return e[0] == 0x72).size() == 1)
	ok("restart: the hero stands beside the player at the start (%.0f)" % a.global_position.distance_to(p.global_position), a.global_position.distance_to(p.global_position) < 400.0 and p.global_position.distance_to(m._start) < 6.0)
	# a Monk swing across a player restart: its shot in flight still lands, as one 0xA0 and one 0xA4 from 90 and an 0xA3 from 90
	var fe = node.agents.values().filter(func(e): return not e.dead and is_instance_valid(e.actor))[0].actor
	fe.global_position = a.global_position + Vector3(Game.SCALE * 600.0, 0, 0)
	ai.lock_target(fe)
	mark = log.size()
	waited = 0.0
	while waited < 10.0 and at.call(0xA4, mark, 90) < 0:
		await t.get_tree().create_timer(0.05).timeout
		waited += 0.05
	var s4: int = at.call(0xA4, mark, 90)
	ok("the hero's wand sent 0xA0 [4] then 0xA4 for agent 90 at swing start (%s)" % str(s4), s4 > 0 and log[s4 - 1][0] == 0xA0 and log[s4 - 1][1].decode_u32(6) == 90 and log[s4][1].decode_u32(2) == 90)
	node._restart(lk(node), Actor.game_s())
	if ai.locked != fe:
		ai.lock_target(fe)  # the restart lets the lock go (below); the shot in flight is what this leg follows
	await t.get_tree().create_timer(1.5).timeout
	var s3: int = at.call(0xA3, s4, 90, 10)
	ok("across the restart: the shot lands as an 0xA3 from 90 with no second 0xA0 for it (%s)" % str(s3), s3 > 0 and log.slice(mark, s3).filter(func(e): return e[0] == 0xA0 and e[1].decode_u32(2) == 4 and e[1].decode_u32(6) == 90).size() == 1)  # her own kit may cast too (B1-7: a 0xA0 [60, 90]); it is the attack that must not repeat
	# lock a foe, a flag set, the player falls and rises: the lock is gone with one 0x63 [90, 0] and none with a foe, the flag stays (as in main's _on_death)
	dgs.call(0x1A, [["u", 90], ["f", spot.x], ["f", spot.y], ["u", 0]])
	var flag1 = ai.flag
	var live: Array = node.agents.values().filter(func(e): return not e.dead and is_instance_valid(e.actor))
	dgs.call(0x16, [["u", 90], ["u", 0]])  # the same foe twice would be a release
	dgs.call(0x16, [["u", 90], ["u", live[0].id]])
	ok("a foe is locked before the fall", ai.locked == live[0].actor and node.ally._lock == live[0].id)
	await t.get_tree().create_timer(6.0).timeout  # the player's respawn from the leg above is untouchable for a while
	mark = log.size()
	p.take_damage(p.health + 100000, live[0].actor)
	waited = 0.0
	while waited < 15.0 and (p._dead or p.health <= 0):
		await t.get_tree().create_timer(0.5).timeout
		waited += 0.5
	await t.get_tree().create_timer(1.5).timeout
	var locks := log.slice(mark).filter(func(e): return e[0] == 0x63 and e[1].decode_u32(2) == 90)
	ok("restart: the hero is not locked, one 0x63 [90, 0] and none with a foe (%d)" % locks.size(), ai.locked == null and locks.size() == 1 and locks[0][1].decode_u32(6) == 0)
	ok("restart: the hero's flag stays, no 0x66 for it", ai.flag == flag1 and flag1 != null and n.call(0x66, 90, 2, mark) == 0)
	dgs.call(0x1A, [["u", 90], ["f", INF], ["f", INF], ["u", 0]])
	ok("0 dropped over the whole run (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func cityheroes(t) -> void:
	## --demotest=cityheroes (--zone=map148; alone, with --look=<row>, or with --charpick=<profession>: the 0x90 chooses the row played; cs/city, author 11-30: "make
	## unlocked heroes show as npcs in the city, you add them ... by dialogue"): each hero the player may take (default_unlocked, or its unlock_act won; not the row
	## played) stands in the outpost as its own npc: its own npc id, agent, spot, body (the row's 0x56 and 0x57 before its 0x20) and name. The interact on one opens
	## that hero's box: Join (or Leave when it is in the party) and Close; at most cfg.hero_pick.most heroes within the zone's party size, and a hero that cannot
	## join says why in its box. The one hero npc of g4 is gone.
	## cs/alone (author 11-30: "the idea is you load in alone and select your hero by talking to them. 2 party max in presearing"): no --hero on this row, so the
	## player arrives with nobody (no hero record, no hero agent or row on the wire, party size 1); a Join is in the party at once (her body, her row, size 2),
	## a second hero and a henchman are refused at the zone's 2, and a Leave down to nobody is allowed and takes her off the wire.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	var args := Array(OS.get_cmdline_user_args())
	var prof := int("".join(args.filter(func(a): return a.begins_with("--charpick="))).trim_prefix("--charpick="))
	var asked: String = "".join(args.filter(func(a): return a.begins_with("--look="))).trim_prefix("--look=")
	var all: Array = br.look.roster.heroes
	if prof > 0:  # the client's 0x90 (charpick's): the profession at 19, OT's agent (2) at 20, from OT player 1
		br._datagram(dg(0x90, [["u", 0], ["u", 0], ["u", 0], ["u", 0], ["b", 0], ["b", 0], ["b", 0], ["b", 0], ["b", 0]]).slice(0, 19) + PackedByteArray([prof, 2, 0, 0, 0, 1, 0, 0, 0, 0, 0]), Actor.game_s())
	else:
		br.fake_ready(1)
	Content.overrides["ally_model_wait_s"] = 1.0
	Content.overrides["ally_row_wait_s"] = 0.5
	while not lk(br).is_ready:
		await t.get_tree().create_timer(0.05).timeout
	await t.get_tree().create_timer(2.5).timeout  # past the two waits a hero's party row takes: one that was started would be whole by now
	var k = lk(br)
	var st = k.e.state
	var hp = br.get("hero_pick")
	var c: Dictionary = br.cfg.hero_pick
	var played: String = asked if asked != "" else (all.filter(func(r): return r.get("default_unlocked") and int(r.profession) == prof)[0].id if prof > 0 else "")
	var want: Array = all.filter(func(r): return r.get("default_unlocked") and not r.has("tbd") and r.id != played).map(func(r): return r.id)
	if hp.get("stand") == null:
		ok("cs/city: hero_pick has no standing heroes (the one npc of g4)", false)
		return
	var rows: Array = hp.stand.values().map(func(x): return x.row)
	ok("the row played is '%s' (pick '%s') and it does not stand; the %d other default heroes do (%s)" % [played, br.look.pick, want.size(), str(rows)],
		br.look.pick == played and not played in rows and rows == want and want.size() == (6 if played == "" else 5))
	var word := func(e: Array, at: int, n: int) -> String: return "".join(range(n).map(func(i): return char(e[1].decode_u16(at + 2 * i))))
	var seen := func(h: int, v: int) -> Array: return range(log.size()).filter(func(i): return log[i][0] == h and log[i][1].decode_u32(2) == v)
	var good := true
	var where := []
	for a in hp.stand:
		var s: Dictionary = hp.stand[a]
		var r: Dictionary = all.filter(func(x): return x.id == s.row)[0]
		var d56: Array = seen.call(0x56, int(s.npc))
		var d57: Array = seen.call(0x57, int(s.npc))
		var d20: Array = seen.call(0x20, int(a))
		var d9b: Array = seen.call(0x9B, int(a))
		var one: bool = d56.size() == 1 and d57.size() == 1 and d20.size() == 1 and d9b.size() == 1 and d56[0] < d57[0] and d57[0] < d20[0] and d20[0] < d9b[0]
		if one:
			var b: PackedByteArray = log[d56[0]][1]
			var v: PackedByteArray = log[d20[0]][1]
			var f: PackedByteArray = log[d57[0]][1]
			var to: Vector2 = (Game.to_ref(t.m._start) - s.at).normalized()
			one = b.decode_u32(6) == int(r.body.file) and b.decode_u32(22) == int(r.body.flags) and b.decode_u8(26) == int(r.profession) \
				and b.decode_u32(28) == 3 + mini(4, String(s.row).length()) and b.decode_u16(32) == 0x108 and word.call(log[d56[0]], 36, 4) == String(s.row).left(4) \
				and f.decode_u32(6) == r.body.files.size() and range(r.body.files.size()).all(func(i): return f.decode_u32(10 + 4 * i) == int(r.body.files[i])) \
				and (v.decode_u32(6) & 0xFFFFFFF) == int(s.npc) and is_equal_approx(v.decode_float(12), s.at.x) and is_equal_approx(v.decode_float(16), s.at.y) \
				and Vector2(v.decode_float(22), v.decode_float(26)).dot(to) > 0.99 \
				and word.call(log[d9b[0]], 14, String(s.row).length()) == String(s.row)
		good = good and one and int(s.npc) == int(c.npc_base) + all.find(r)
		where.append("%s agent %d npc %d at %.0f %.0f" % [s.row, a, s.npc, s.at.x, s.at.y])
	ok("each wears its own row's body, sent before it is referenced (0x56, 0x57, its 0x20, then its name 0x9B), named by its row id, facing the arrival %s: %s" % [str(Game.to_ref(t.m._start)), "; ".join(where)], good and not where.is_empty())
	var npcs: Array = hp.stand.values().map(func(x): return int(x.npc))
	var others: Array = [int(br.ally.cfg.npc), int(br.look.cfg.npc), int(br.cfg.merchant.npc), int(br.cfg.skill_trainer.npc), int(br.cfg.trainer.npc), int(br.cfg.hub.reaper.npc)] \
		+ range(8).map(func(i): return int(br.ally.cfg.hench_npc) + i) + br.kinds.values().map(func(x): return int(x)) + br.party.map(func(m): return int(m.cfg.npc))
	var agents: Array = hp.stand.keys() + br.party.map(func(m): return int(m.id)) + [int(k.e.wire_agent), int(br.merchant.id), int(br.skill_trainer.id)]
	ok("their npc ids (%s) are distinct, clear of the ally's, the player's, the henchmen's seats, the other npcs' and the foes'; so are their agents" % str(npcs),
		npcs.all(func(x): return npcs.count(x) == 1 and not x in others) and agents.all(func(x): return agents.count(x) == 1))
	var NpcPlace = load("res://modules/bridge/npc_place.gd")
	var spots: Array = hp.stand.values().map(func(x): return x.at)
	var taken: Array = spots + [br.merchant.at, br.skill_trainer.at]
	var gap := INF
	for i in taken.size():
		for j in i:
			gap = minf(gap, taken[i].distance_to(taken[j]))
	ok("no two stand together, nor on the merchant (%s) or the skill trainer (%s): nearest pair %.0f apart (gap %.0f), each on ground the arrival walks to within %.0f" % [str(br.merchant.at), str(br.skill_trainer.at), gap, float(c.gap), float(c.reach)],
		gap >= float(c.gap) and spots.all(func(p): return NpcPlace.fits(t.m._start, p, float(c.reach))))
	ok("the one hero npc of g4 is gone: the row names no npc of its own (%s)" % str(c.get("npc")), not c.has("npc") and hp.get("id") == null)
	var pl = k.e.agent
	var base := int(c.base)
	var close := int(br.cfg.hub.close.id)
	var send := func(h: int, v: int, size: int) -> void:
		var b := PackedByteArray()
		b.resize(size)
		b.encode_u16(0, h)
		b.encode_u32(2, v)
		br._datagram(tg(b), Actor.game_s())
	var agent_of := func(id: String) -> int: return hp.stand.keys().filter(func(x): return hp.stand[x].row == id)[0]
	var stand_at := func(id: String, off: float) -> void:
		var p: Vector2 = hp.stand[agent_of.call(id)].at + Vector2(off, 0.0)
		var w: Vector3 = Game.to_world(p.x, p.y, 0.0)
		w.y = pl.global_position.y
		pl.global_position = w
	var ix := func(id: String) -> int: return all.map(func(r): return r.id).find(id)
	var box := func(from: int) -> Array:  # [the headers, the speaker, the text, the buttons] of what was sent since
		var sl: Array = log.slice(from).filter(func(e): return e[0] in [0x80, 0x81, 0x7E])
		var b80: Array = sl.filter(func(e): return e[0] == 0x80)
		var b81: Array = sl.filter(func(e): return e[0] == 0x81)
		return [sl.map(func(e): return e[0]), b81[-1][1].decode_u32(2) if b81 else -1, word.call(b80[-1], 10, b80[-1][1].decode_u32(2) - 3) if b80 else "",
			sl.filter(func(e): return e[0] == 0x7E).map(func(e): return e[1].decode_u32(e[1].size() - 14))]
	var hero: int = int(br.ally.cfg.agent)
	var hero_msgs := func(from: int) -> Array: return log.slice(from).filter(func(e): return e[0] in [0x74, 0x72, 0x1C3, 0x1C0, 0x59] or (e[0] == 0x20 and e[1].decode_u32(2) == hero)).map(func(e): return e[0])
	var sizes := func() -> Array: return log.filter(func(e): return e[0] == 0xB0).map(func(e): return e[1].decode_u8(4))
	var bodies := func() -> Array: return t.get_tree().get_nodes_in_group("party").filter(func(a): return is_instance_valid(a) and not a.is_queued_for_deletion())
	var size: int = PartyAI.party_size(t.m._maps.get(Game.zone, {}))
	ok("cs/alone: she loads in alone: no heroes carried (%s), the hero seat not started (stage %d), no party record (%s), no body (%d), only 0x74 hero unlocks on the wire (%s), party size told %s" % [str(hp.heroes(k)), br.ally.stage, str(st.party.map(func(r): return r.get("record"))), bodies.call().size(), str(hero_msgs.call(0)), str(sizes.call())],
		hp.heroes(k).is_empty() and not st.carry.has("heroes") and hp.seat(k) == "" and br.ally.stage == 0 and br.ally.actor == null and br.ally.owner == null and st.party.is_empty() and bodies.call().is_empty()
		and hero_msgs.call(0).all(func(h): return h == 0x74) and not hero_msgs.call(0).is_empty() and sizes.call() == [1] and br.drawn() == [int(k.e.wire_agent)])
	ok("the zone's party size is %d (act_party: 2 on the built maps)" % size, size == 2 and int(c.most) == 2)
	st.carry["drive"] = true
	var f0 := log.size()
	br._command(k, 2, "nobody", Actor.game_s())
	var none: Array = log.slice(f0).filter(func(e): return e[0] == 0x5D).map(func(e): return said_of(e[1]))
	ok("with no hero a carried drive names nobody (driving %s), /drive <name> is refused in chat (%s) and sends no 0x22, and the hero commands find no member" % [str(br.driving(k)), str(none)],
		not br.driving(k) and none == ["no member named nobody in your party"] and k.drive == null and not log.slice(f0).any(func(e): return e[0] == 0x22) and br.member_of(null) == null and br.actor_of(hero) == null)
	st.carry.erase("drive")
	send.call(0x16, hero, 10)  # a hero panel's lock on the agent id a hero would have: nobody answers
	br._poll(Actor.game_s())
	var a1: String = want[0]
	var a2: String = want[1]
	f0 = log.size()
	stand_at.call(a1, float(c.range) + 200.0)
	send.call(0x39, agent_of.call(a1), 7)
	await t.get_tree().create_timer(0.3).timeout
	ok("the interact on %s from %.0f away opens nothing yet" % [a1, float(c.range) + 200.0], box.call(f0)[0].is_empty())
	ok("and the player is sent walking up to it (the client's 0x39 comes alone)", pl._target != null)
	stand_at.call(a1, 0.0)
	await t.get_tree().create_timer(0.3).timeout
	var b: Array = box.call(f0)
	ok("beside it the box opens, spoken by %s's own agent: '%s', Join and Close (%s)" % [a1, b[2], str(b[3])],
		b[0] == [0x80, 0x81, 0x7E, 0x7E] and b[1] == agent_of.call(a1) and b[2] == String(c.text_join) % a1 and not b[2].contains("leave the outpost") and b[3] == [base + ix.call(a1), close])
	f0 = log.size()
	send.call(0x3B, base + ix.call(a1), 6)
	b = box.call(f0)
	var said: Array = log.slice(f0).filter(func(e): return e[0] == 0x5D).map(func(e): return said_of(e[1]))
	ok("Join: the carry is %s; its box again says it is in ('%s') and offers Leave (%s); the chat says '%s'" % [str(st.carry.get("heroes")), b[2], str(b[3]), str(said)],
		st.carry.get("heroes") == [a1] and b[2] == String(c.text_in) % a1 and b[3] == [base + hp.LEAVE + ix.call(a1), close] and said == ["Party: you and %s" % a1])
	ok("and she is in the party at once: the hero seat started as %s for this player (stage %d, agent %d), her record %s, one body (%d), her 0x59 and 0x20 sent (%s)" % [br.ally.row, br.ally.stage, br.ally.id, str(st.party.map(func(r): return r.get("record"))), bodies.call().size(), str(hero_msgs.call(f0))],
		br.ally.row == a1 and br.ally.owner == k and br.ally.stage >= 1 and br.ally.id == hero and is_instance_valid(br.ally.actor) and st.party.map(func(r): return r.get("record")) == [br.ally.cfg.record]
		and bodies.call() == [br.ally.actor] and hero_msgs.call(f0) == [0x59, 0x20])
	while br.ally.stage < 3:
		await t.get_tree().create_timer(0.1).timeout
	await t.get_tree().create_timer(0.3).timeout
	ok("her party row follows (0x72, then 0x1C3 for agent %d) and the party size told is 2 (%s)" % [hero, str(sizes.call())],
		hero_msgs.call(f0) == [0x59, 0x20, 0x72, 0x1C3] and log.any(func(e): return e[0] == 0x1C3 and e[1].decode_u16(6) == hero) and sizes.call() == [1, 2])
	f0 = log.size()
	stand_at.call(a2, 0.0)
	send.call(0x39, agent_of.call(a2), 7)
	b = box.call(f0)
	ok("%s with the player and %s (%d of %d): its box words the refusal ('%s') and has Close alone (%s)" % [a2, a1, 1 + st.carry.heroes.size(), size, b[2], str(b[3])],
		b[1] == agent_of.call(a2) and b[2] == String(c.text_full) % a2 and b[2].contains("party is full") and b[3] == [close])
	f0 = log.size()
	send.call(0x3B, base + ix.call(a2), 6)
	ok("its Join sent all the same is refused: the carry stays %s, the refusal again, no second hero made" % str(st.carry.get("heroes")), st.carry.get("heroes") == [a1] and box.call(f0)[2] == String(c.text_full) % a2 and br.party.size() == 1 and hero_msgs.call(f0).is_empty())
	st.gold = 200
	var full: String = br.hire(k, 1, Actor.game_s())
	ok("a henchman beside the hero is refused by the same size: '%s', no gold taken (%d)" % [full, st.gold], full == "The party is full (2 of 2)" and st.gold == 200 and br.party.size() == 1)
	var was_actor = br.ally.actor
	f0 = log.size()
	stand_at.call(a1, float(c.range) + 200.0)
	send.call(0x39, agent_of.call(a1), 7)  # out of its range: the box waits for the walk (poll)
	stand_at.call(a1, 0.0)
	hp.poll(Actor.game_s())
	b = box.call(f0)
	ok("%s's box offers Leave, the only hero too (%s)" % [a1, str(b[3])], b[1] == agent_of.call(a1) and b[3] == [base + hp.LEAVE + ix.call(a1), close])
	f0 = log.size()
	send.call(0x3B, base + hp.LEAVE + ix.call(a1), 6)
	b = box.call(f0)
	said = log.slice(f0).filter(func(e): return e[0] == 0x5D).map(func(e): return said_of(e[1]))
	var gone: Array = log.slice(f0).filter(func(e): return e[0] in [0x1C4, 0x21]).map(func(e): return [e[0], e[1].decode_u16(6) if e[0] == 0x1C4 else e[1].decode_u32(2)])
	await t.get_tree().create_timer(0.3).timeout
	ok("Leave down to nobody: the carry is %s, '%s'; her party row and body go at once (%s), her record and body too (%s, %d), the seat is empty again (stage %d), the size told %s; her box offers Join again (%s)" % [str(st.carry.get("heroes")), str(said), str(gone), str(st.party.map(func(r): return r.get("record"))), bodies.call().size(), br.ally.stage, str(sizes.call()), str(b[3])],
		st.carry.get("heroes") == [] and said == ["Party: you alone"] and gone == [[0x1C4, hero], [0x21, hero]] and st.party.is_empty() and bodies.call().is_empty() and not is_instance_valid(was_actor)
		and br.ally.stage == 0 and br.ally.actor == null and br.ally.owner == null and sizes.call() == [1, 2, 1] and b[2] == String(c.text_join) % a1 and b[3] == [base + ix.call(a1), close] and br.drawn() == [int(k.e.wire_agent)])
	send.call(0x3B, base + hp.LEAVE + ix.call(a1), 6)
	ok("a Leave of a hero that is not in the party is refused (%s)" % str(st.carry.get("heroes")), st.carry.get("heroes") == [])
	var hired: String = br.hire(k, 1, Actor.game_s())
	f0 = log.size()
	stand_at.call(a2, 0.0)
	send.call(0x39, agent_of.call(a2), 7)
	b = box.call(f0)
	send.call(0x3B, base + ix.call(a2), 6)
	ok("alone she may hire one henchman ('%s', %d members); then a hero is refused by the same size: '%s', Close alone (%s), its Join sent all the same too (%s)" % [hired, br.party.size(), b[2], str(b[3]), str(st.carry.get("heroes"))],
		hired == "" and br.party.size() == 2 and b[2] == String(c.text_full) % a2 and b[3] == [close] and st.carry.get("heroes") == [] and br.ally.stage == 0)
	while br.party[1].stage < 3:
		await t.get_tree().create_timer(0.1).timeout
	var hench = br.party[1]
	hench.leave(Actor.game_s())  # as the run's end drops it (bridge _next_loop)
	br.party.erase(hench)
	f0 = log.size()
	send.call(0x3B, base + ix.call(a2), 6)
	var again: Array = log.slice(f0).filter(func(e): return e[0] == 0x20).map(func(e): return e[1].decode_u32(2))
	ok("the henchman gone, %s joins: the seat starts again as %s with a new agent id (%s: %d went with the first, F1), nothing dropped (%s)" % [a2, br.ally.row, str(again), hero, str(br.wire.dropped)],
		st.carry.get("heroes") == [a2] and br.ally.row == a2 and br.ally.stage >= 1 and again == [br.ally.id] and br.ally.id != hero and br.wire.live.has(br.ally.id) and br.wire.dropped.is_empty())
	while br.ally.stage < 3:
		await t.get_tree().create_timer(0.1).timeout
	await t.get_tree().create_timer(0.3).timeout
	ok("and her party row goes for that agent, the size told 2 again (%s)" % str(sizes.call()), log.slice(f0).any(func(e): return e[0] == 0x1C3 and e[1].decode_u16(6) == br.ally.id) and sizes.call()[-1] == 2)
	Content.overrides["act_party"] = [{"id": "act2", "party_size": 4, "maps": [Game.zone], "source": "test only"}]  # TEST ONLY: a zone of 4, for the second hero (no built zone has room for one)
	f0 = log.size()
	send.call(0x3B, base + ix.call(a1), 6)
	var second: Array = br.party.filter(func(m): return m.seat > 0 and m.rec.get("record") == hp.PICKED + a1)
	ok("in a zone of 4 (a test row) a second hero joins at once past the seat: the carry %s, its own record and member (%d), a new body sent (%s)" % [str(st.carry.get("heroes")), second.size(), str(log.slice(f0).filter(func(e): return e[0] == 0x20).size())],
		st.carry.get("heroes") == [a2, a1] and second.size() == 1 and second[0].stage >= 1 and st.party.any(func(r): return r.get("record") == hp.PICKED + a1) and log.slice(f0).filter(func(e): return e[0] == 0x20).size() == 1)
	f0 = log.size()
	send.call(0x3B, base + ix.call(want[2]), 6)
	ok("a third is refused by the most (%d): the carry stays %s, the party-full words" % [int(c.most), str(st.carry.get("heroes"))], st.carry.get("heroes") == [a2, a1] and box.call(f0)[2] == String(c.text_full) % want[2])
	f0 = log.size()
	send.call(0x3B, base + hp.LEAVE + ix.call(a1), 6)
	ok("its Leave takes that member off the wire and the party (%s, %d members, its record gone)" % [str(st.carry.get("heroes")), br.party.size()],
		st.carry.get("heroes") == [a2] and br.party.size() == 1 and not st.party.any(func(r): return r.get("record") == hp.PICKED + a1) and log.slice(f0).any(func(e): return e[0] == 0x21 and e[1].decode_u32(2) == second[0].id))
	Content.overrides.erase("act_party")
	send.call(0x3B, base + hp.LEAVE + ix.call(a2), 6)
	await t.get_tree().create_timer(0.3).timeout
	ok("and %s leaves: alone again (%s, stage %d, size told %s)" % [a2, str(st.carry.get("heroes")), br.ally.stage, str(sizes.call())], st.carry.get("heroes") == [] and br.ally.stage == 0 and bodies.call().is_empty() and sizes.call()[-1] == 1)
	var act: Array = all.filter(func(r): return r.has("unlock_act") and not r.has("tbd") and not r.get("default_unlocked"))
	ok("a hero unlocked by an act (%s) does not stand before its act is won" % str(act.map(func(r): return r.id)), not act.is_empty() and act.all(func(r): return not r.id in rows and seen.call(0x56, int(c.npc_base) + all.find(r)).is_empty()))
	if not act.is_empty():
		var u: Dictionary = act[0]
		st.acts_won = [String(u.unlock_act)]
		var n0: int = hp.stand.size()
		hp.spawn(k, Actor.game_s())
		var ua: Array = hp.stand.keys().filter(func(x): return hp.stand[x].row == u.id)
		var u56: Array = seen.call(0x56, int(c.npc_base) + all.find(u))
		ok("its act %s won: at the next arrival %s stands too, in its own body, apart from the rest (%s)" % [u.unlock_act, u.id, str(hp.stand[ua[0]].at) if ua else "-"],
			hp.stand.size() == n0 + 1 and ua.size() == 1 and u56.size() == 1 and log[u56[0]][1].decode_u32(6) == int(u.body.file) and seen.call(0x20, int(ua[0])).size() == 1
			and spots.all(func(p): return p.distance_to(hp.stand[ua[0]].at) >= float(c.gap)))
		f0 = log.size()
		hp.spawn(k, Actor.game_s())
		ok("and a later arrival sends none of them again", hp.stand.size() == n0 + 1 and log.slice(f0).filter(func(e): return e[0] in [0x20, 0x56, 0x57]).is_empty())
		st.acts_won = []
		f0 = log.size()
		stand_at.call(u.id, 0.0)
		send.call(0x39, ua[0], 7)
		ok("a player who has not won its act hears so in its box, Close alone (%s)" % str(box.call(f0)[3]), box.call(f0)[2] == String(c.text_locked) % u.id and box.call(f0)[3] == [close])
	var bare: Dictionary = all.filter(func(r): return not r.get("default_unlocked") and not r.has("unlock_act") and not r.has("tbd") and not r.get("body", {}).get("files", []).is_empty() and r.id != String(c.body))[0]
	var kept: Dictionary = bare.body
	bare.body = kept.merged({flags = int(kept.flags) | 4, files = []}, true)  # a body owing its 0x57 files (F20: sent alone it draws as a white box, so look.body sends none)
	bare["default_unlocked"] = true
	hp.spawn(k, Actor.game_s())
	bare.erase("default_unlocked")
	bare.body = kept
	var fb: Dictionary = all.filter(func(r): return r.id == String(c.body))[0]
	var ba: Array = hp.stand.keys().filter(func(x): return hp.stand[x].row == bare.id)
	var b56: Array = seen.call(0x56, int(c.npc_base) + all.find(bare))
	ok("a hero whose body owes its files (%s) still stands, in the plain body of %s (file %d) under its own name and npc id" % [bare.id, c.body, int(fb.body.file)],
		ba.size() == 1 and b56.size() == 1 and log[b56[0]][1].decode_u32(6) == int(fb.body.file) and log[b56[0]][1].decode_u8(26) == int(bare.profession)
		and word.call(log[b56[0]], 36, 4) == String(bare.id).left(4) and seen.call(0x57, int(c.npc_base) + all.find(bare)).size() == 1 and seen.call(0x20, int(ba[0])).size() == 1)
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func drivedeath(t) -> void:
	## Fix D (--drive): the driven hero dies: the drive ends, the client's control is the player's own body again (0x22 [his agent, 1]), one loud line; the next load names the player.
	var node = t.m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var l = lk(node)
	var hero = node.ally.actor
	ok("the client's link drives the hero", l.drive == node.ally and hero.controller == l)
	log.clear()
	var said: int = node.drive_lines.size()
	hero.take_damage(hero.max_health * 2, null)
	await t.get_tree().create_timer(1.0).timeout
	var n22 := log.filter(func(e): return e[0] == 0x22).map(func(e): return [e[1].decode_u32(2), e[1].decode_u32(6)])
	ok("the driven hero dies: control returns to the player's own body (drive %s, 0x22 %s, his agent %d, her controller %s)" % [str(l.drive), str(n22), int(l.e.wire_agent), str(hero.controller)],
		not hero.alive() and l.drive == null and n22 == [[int(l.e.wire_agent), 1]] and hero.controller == null and not t.m._player.has_meta("drives"))
	ok("one loud line says so (%s), and the next load names the player (carry %s)" % [str(node.drive_lines.slice(said)), str(l.e.state.carry.get("drive"))], node.drive_lines.size() == said + 1 and l.e.state.carry.get("drive") == false)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func drive(t) -> void:
	## milestone (--zone=map146, --mods=foes,heroes,bridge, --drive): the load's note names the hero (0x22 [90, 3]) before the 0x9C; the client's click walks her, not the player;
	## the player's body follows her and the client hears it (0x29 for the player's agent, none for hers; milestone only: a /drive does not follow); a key walk's position puts her where the client stands.
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	await t.get_tree().create_timer(0.3).timeout
	var n22 := log.filter(func(e): return e[0] == 0x22)
	ok("milestone: the notes name the hero the client controls (0x22 [%s]) before the 0x9C" % str(n22.map(func(e): return [e[1].decode_u32(2), e[1].decode_u32(6)])), n22.size() >= 1 and n22[0][1].decode_u32(2) == int(node.ally.cfg.agent) and log.find(n22[0]) < log.find(log.filter(func(e): return e[0] == 0x9C)[0]))
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var l = lk(node)
	var hero = node.ally.actor
	ok("milestone: the client's link drives the hero (%s)" % str(l.drive == node.ally), l.drive == node.ally and l.drive.actor == hero)
	ok("PC-4 fix 1: a load-time drive stands her AI down too (controller %s)" % str(hero.controller), hero.controller == l)
	var start := Game.to_ref(hero.global_position)
	var pstart := Game.to_ref(p.global_position)
	var dest := start + Vector2(900.0, 0.0)
	log.clear()
	node._datagram(tg(dg(0x3E, [["f", dest.x], ["f", dest.y], ["u", 0]])), Actor.game_s())
	await t.get_tree().create_timer(5.0).timeout
	var hero_moved := Game.to_ref(hero.global_position).distance_to(start)
	var player_moved := Game.to_ref(p.global_position).distance_to(pstart)
	ok("milestone: the click walks the hero (%.0f units), the player's body follows after her (%.0f)" % [hero_moved, player_moved], hero_moved > 200.0 and Game.to_ref(p.global_position).distance_to(dest) > 30.0)
	var m29 := log.filter(func(e): return e[0] == 0x29).map(func(e): return e[1].decode_u32(2))
	ok("milestone: the client hears 0x29 for the player's body (agent %d) and none for the hero it moves (%d): %s" % [int(l.e.wire_agent), int(node.ally.id), str(m29.slice(0, 4))], m29.has(int(l.e.wire_agent)) and not m29.has(int(node.ally.id)))
	var spot := Game.to_ref(hero.global_position) + Vector2(-300.0, 0.0)
	node._datagram(tg(dg(0x3D, [["f", spot.x], ["f", spot.y], ["u", 0], ["f", -1.0], ["f", 0.0], ["u", 0]])), Actor.game_s())
	ok("milestone: a key walk's position puts the hero where the client stands (%.0f units off)" % Game.to_ref(hero.global_position).distance_to(spot), Game.to_ref(hero.global_position).distance_to(spot) < 60.0)
	var ai = hero.get_node("PartyAI")  # milestone step 2 (rev nit 2): the 0x26 route is the load drive's too: Space was the player's hidden swing, now it is her lock
	var foes: Array = node.agents.values().filter(func(e): return not e.dead and is_instance_valid(e.actor) and e.actor.alive() and e.actor.hostile)
	node._datagram(tg(dg(0x26, [["u", foes[0].id], ["b", 0]])), Actor.game_s())
	ok("milestone: under the load drive Space locks her on foe %d (her lock %s, the player's foe %s)" % [foes[0].id, str(ai.locked), str(p.foe)], not foes.is_empty() and ai.locked == foes[0].actor and p.foe != foes[0].actor)
	var box: Array = node._reaper_rows(l)  # the default config (the party row is a hero row, seat 0 leadable); round 2: the row was gated on a named row and never showed
	var led: Array = node._choice_rows(l)
	ok("milestone: the Reaper box carries a lead row per stage on offer, \"Onward to <stage>, leading <hero>\" (rows %s)" % str(box.map(func(r): return int(r.id))), not led.is_empty() and led.all(func(c): return box.any(func(r): return int(r.id) == int(c.lead) and String(r.text) == String(c.lead_text) % hero.display_name))
		and int(led[0].lead) == int(node.cfg.hub.reaper.lead.id) and String(node.cfg.hub.reaper.choice.lead_text).ends_with(", leading %s"))


func drivehud(t) -> void:
	## spec (--zone=map146, --mods=foes,heroes,bridge): the xp bar is one record the client keeps (0xE9 sets it, 0xEE adds to a field; to that player alone), so it is the driven
	## hero's: three /drive switches each way, and after each the record the client folds is hers (her own xp, hero_xp) then his. Her xp gain while driven lands there; his agent
	## is told no level of hers (0x9F 37 / 0x39 / 0x38 for him only at his own level change).
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	await t.get_tree().create_timer(0.3).timeout
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var l = lk(node)
	var hero = node.ally.actor
	var ee: Dictionary = node.cfg.xp_0xEE
	var bar := {}  # the client's record: field -> value
	var fold := func() -> void:
		for e in log:
			if e[0] == 0xE9:
				bar.merge({xp = e[1].decode_u32(2), level = e[1].decode_u32(2 + 4 * 9), left = e[1].decode_u32(2 + 4 * 13)}, true)  # in place: a lambda's capture of bar is a copy of the reference
			elif e[0] == 0xEE and not bar.is_empty():
				var f: int = e[1].decode_u32(2)
				var d: int = e[1].decode_s32(6)
				if f == int(ee.xp):
					bar.xp += d
				elif f == int(ee.level):
					bar.level += d
				elif f == 13 and bar.has("left"):
					bar.left += d
		log.clear()
	fold.call()
	if bar.is_empty():  # the load's record went in the notes before the 0x90 (the relay's in-load 0xE9): what the client was told
		bar.merge({xp = l.sent_xp, level = l.sent_level, left = 0})
	var lv: Array = Content.data("progression").levels
	l.e.state.xp = int(lv[3].total_xp)  # rev's review: he stands at level 3 with a point bought, she at level 2 with xp of her own, so level and xp each tell her record from his
	p.level = 3
	l.e.state.skill_points_spent = 1
	await t.get_tree().create_timer(1.0).timeout
	fold.call()
	Heroes.set_hero_level(hero, 2, int(lv[2].total_xp) + 77, l.e.state.party)
	var his_left: int = p.skill_points_earned(int(l.e.state.xp)) - 1
	var pid := int(l.e.wire_agent)
	for i in 3:
		node._command(l, 2, hero.display_name, Actor.game_s())
		await t.get_tree().create_timer(1.0).timeout
		var told_him := log.filter(func(e): return (e[0] == 0x9F and e[1].decode_u32(2) == 37 and e[1].decode_u32(6) == pid) or (e[0] in [0x38, 0x39] and e[1].decode_u32(2) == pid))
		fold.call()
		ok("spec %d: driving her, the xp bar is hers (%s; she has xp %d level %d), his agent told no level (%d)" % [i, str(bar), int(hero.get_meta("xp")), hero.level, told_him.size()],
			bar.get("xp") == int(hero.get_meta("xp")) and bar.get("level") == int(hero.level) and told_him.is_empty())
		if i == 0:
			hero.set_meta("xp", int(hero.get_meta("xp")) + 50)  # a kill's share while driven (hero_xp)
			await t.get_tree().create_timer(1.0).timeout
			fold.call()
			ok("spec: her xp gain while driven reaches the bar (%s, she has %d)" % [str(bar), int(hero.get_meta("xp"))], bar.get("xp") == int(hero.get_meta("xp")))
		node._command(l, 2, "", Actor.game_s())
		await t.get_tree().create_timer(1.0).timeout
		fold.call()
		ok("spec %d: back on him, the xp bar is his (%s; he has xp %d level %d, %d points left after his buy)" % [i, str(bar), int(l.e.state.xp), p.level, his_left], bar.get("xp") == int(l.e.state.xp) and bar.get("level") == int(p.level) and bar.get("left") == his_left)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func driveclick(t) -> void:
	## spec (--zone=map146, --mods=foes,heroes,bridge): the client's own interact (0x39: a double click on a figure or a party row, or Space on the target) on a member of
	## one's own party switches the drive to her, as /drive <name>; on one's own body while driving, back to him. Three each way, mid-fight. A target change sends nothing
	## (no client message for it), and a call (0x23) on her only calls: neither switches.
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	await t.get_tree().create_timer(0.3).timeout
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var l = lk(node)
	var hero = node.ally.actor
	var pid := int(l.e.wire_agent)
	var foes: Array = node.agents.values().filter(func(e): return not e.dead and is_instance_valid(e.actor) and e.actor.alive() and e.actor.hostile)
	if not foes.is_empty():
		foes[0].actor.global_position = hero.global_position + Vector3(8.0, 0.0, 0.0)  # mid-fight
	node._datagram(tg(dg(0x23, [["b", 0], ["u", int(node.ally.id)]])), Actor.game_s())
	ok("spec: a call on her does not switch (drive %s)" % str(l.drive), l.drive == null)
	for i in 3:
		node._datagram(tg(dg(0x39, [["u", int(node.ally.id)], ["b", 0]])), Actor.game_s())
		await t.get_tree().create_timer(0.5).timeout
		ok("spec %d: the interact on her drives her (drive %s, her controller %s)" % [i, str(l.drive), str(hero.controller)], l.drive == node.ally and hero.controller == l)
		node._datagram(tg(dg(0x39, [["u", pid], ["b", 0]])), Actor.game_s())
		await t.get_tree().create_timer(0.5).timeout
		ok("spec %d: the interact on his own body gives him back (drive %s)" % [i, str(l.drive)], l.drive == null and hero.controller == null)
	for i in 3:  # spec 1 (rev, out-t11b4): this client's double click on her figure or party row, and Space on her as target, send 0x33 naming her agent, never 0x39
		node._datagram(tg(dg(0x33, [["u", int(node.ally.id)]])), Actor.game_s())
		await t.get_tree().create_timer(0.5).timeout
		ok("spec %d: 0x33 on her drives her (drive %s, her controller %s)" % [i, str(l.drive), str(hero.controller)], l.drive == node.ally and hero.controller == l)
		node._datagram(tg(dg(0x33, [["u", pid]])), Actor.game_s())
		await t.get_tree().create_timer(0.5).timeout
		ok("spec %d: 0x33 on his own body while driving gives him back (drive %s)" % [i, str(l.drive)], l.drive == null and hero.controller == null)
	if not foes.is_empty():
		node._datagram(tg(dg(0x33, [["u", int(foes[0].id)]])), Actor.game_s())
		await t.get_tree().create_timer(0.3).timeout
		ok("spec: 0x33 on a foe is still his attack (his foe %s, drive %s)" % [str(p.foe), str(l.drive)], p.foe == foes[0].actor and l.drive == null)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func drive3(t) -> void:
	## milestone step 2, gate take 3 (A): a flag she is far from walks her to it even with a foe in her range (the take: she kept shooting a foe 47 units off and her W flags never moved her, so
	## the player's body, which follows her, never moved either). No lock: a lock is the player's order to fight and stays past the flag (party_ai.gd). PC-2: /drive ends the player's own
	## attack (the body left is the server's now); the flag rule is checked on her as a hero after /drive alone (the hero panel's flag, the real game's way).
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	await t.get_tree().create_timer(0.3).timeout
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var l = lk(node)
	var hero = node.ally.actor
	var ai = hero.get_node("PartyAI")
	var foes: Array = node.agents.values().filter(func(e): return not e.dead and is_instance_valid(e.actor) and e.actor.alive() and e.actor.hostile)
	ok("milestone: a foe to fight (%d)" % foes.size(), foes.size() > 0)
	var foe = foes[0]
	foe.actor.global_position = p.global_position + Vector3(15.0, 0.0, 0.0)  # the player is attacking it, walking in: the walk-in sends the client a 0x29 for his body
	p.foe = foe.actor
	p.attacking = true
	log.clear()
	node._command(l, 2, hero.display_name, Actor.game_s())
	ok("PC-2: /drive ends the player's own attack (foe %s, attacking %s)" % [str(p.foe), str(p.attacking)], p.foe == null and not p.attacking)  # at the command: after it, PC-4's stand-in may take a foe on the party (demodriveai)
	await t.get_tree().create_timer(1.5).timeout
	node._command(l, 2, "", Actor.game_s())  # back to the player: she is a hero again, ordered by her flag
	foe.actor.max_health = 100000  # the foe and she must outlive the rows
	foe.actor.health = 100000
	hero.max_health = 100000
	hero.health = 100000
	foe.actor.global_position = hero.global_position + Vector3(2.0, 0.0, 0.0)
	await t.get_tree().create_timer(2.0).timeout
	ok("milestone: she is fighting it (target %s)" % str(hero.target), hero.target == foe.actor and ai.locked == null)
	var fw: Vector3 = p.nearest_walkable(hero.global_position + Vector3(14.0, 0.0, 0.0))  # a flag she can reach, about 14 m off
	var far := Game.to_ref(fw)
	var start := Game.to_ref(hero.global_position)
	ai.set_flag(fw)
	log.clear()
	await t.get_tree().create_timer(8.0).timeout
	var m29 := log.filter(func(e): return e[0] == 0x29).map(func(e): return e[1].decode_u32(2))
	var went := Game.to_ref(hero.global_position).distance_to(start)
	ok("milestone: a far flag walks her out of the fight (%.0f units of %.0f) and the client hears her (0x29 %s)" % [went, start.distance_to(far), str(m29.has(node.ally.id))],
		went > 0.8 * start.distance_to(far) and m29.has(node.ally.id))
	foe.actor.global_position = hero.global_position + Vector3(2.0, 0.0, 0.0)  # at her flag now: a foe in reach is fought from there
	ai.set_flag(hero.global_position)  # a flag under her feet: she is there
	hero.target = null
	var d0 := Game.to_ref(hero.global_position).distance_to(Game.to_ref(ai.flag))
	await t.get_tree().create_timer(3.0).timeout
	ok("milestone: at her flag (%.0f units from it) she fights what is in reach (target %s)" % [d0, str(hero.target)], d0 <= Content.knob("flag_arrive") and hero.target == foe.actor)
	foe.actor.global_position = hero.global_position + Vector3(2.0, 0.0, 0.0)
	var gone := Game.to_ref(hero.global_position) + Vector2(60000.0, 0.0)  # a flag no route reaches: she tries, comes no nearer, and fights in reach instead of standing passive for good
	ai.set_flag(Game.to_world(gone.x, gone.y, hero.global_position.y))
	foe.actor.global_position = hero.global_position + Vector3(2.0, 0.0, 0.0)
	foe.actor.aggro(hero)  # it was after the player: it is after her now, and stays by her
	hero.target = null
	await t.get_tree().create_timer(Content.knob("flag_stuck_s") + 6.0).timeout
	ok("milestone: a flag she cannot reach does not leave her passive (flag kept %s, target %s)" % [str(ai.flag != null), str(hero.target)], ai.flag != null and hero.target != null)
	ai.set_flag(null)
	ai.lock_target(foe.actor)
	var fw2: Vector3 = p.nearest_walkable(hero.global_position + Vector3(0.0, 0.0, 14.0))  # Space then W: a far flag beats the lock while she walks, the lock stays
	var s2 := Game.to_ref(hero.global_position)
	ai.set_flag(fw2)
	await t.get_tree().create_timer(3.0).timeout
	ok("milestone: an unreached flag beats her lock: she walks (%.0f units) and the lock stands (%s)" % [Game.to_ref(hero.global_position).distance_to(s2), str(ai.locked != null)], Game.to_ref(hero.global_position).distance_to(s2) > 150.0 and ai.locked == foe.actor)
	ai.set_flag(hero.global_position)
	foe.actor.global_position = hero.global_position + Vector3(2.0, 0.0, 0.0)
	hero.target = null
	await t.get_tree().create_timer(2.0).timeout
	ok("milestone: the flag reached (under her feet), the lock resumes (target %s)" % str(hero.target), hero.target == foe.actor and ai.locked == foe.actor)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func heroattrs(t) -> void:
	## spec (--zone=map146, --mods=foes,heroes,bridge): the driven hero's attribute points are hers to spend in the client's own window. /drive tells the client her real points
	## and ranks (0x39, 0x38, a 0x3B per rank) and the engine stops spending for her; her level-up leaves the new points free; the client's + (0x0F with her agent) spends one by
	## the engine's rule (Heroes.set_hero_rank) and is answered as the player's is (0x36, 0x38, 0x3B); its - (0x0E) follows the player's rule (only in a town or outpost).
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	await t.get_tree().create_timer(0.3).timeout
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var l = lk(node)
	var hero = node.ally.actor
	var hid := int(node.ally.id)
	var Heroes := preload("res://modules/heroes/heroes.gd")
	var Tpl := preload("res://template.gd")
	var lv: Array = Content.data("progression").levels
	var rec := func() -> Dictionary: return l.e.state.party.filter(func(r): return r.get("record") == hero.get_meta("record", ""))[0]
	var hers := func(from: int, hs: Array) -> Array: return log.slice(from).filter(func(e): return e[0] in hs and e[1].decode_u32(2) == hid)
	var free := func() -> int: return Heroes.points_free(rec.call().get("attrs", {}), hero.level)
	ok("spec: before a drive the client hears no points or ranks of hers (%d) and the engine spends for her" % hers.call(0, [0x38, 0x39, 0x3B]).size(), hers.call(0, [0x38, 0x39, 0x3B]).is_empty() and not rec.call().get("attrs_own", false))
	var n0 := log.size()
	node._command(l, 2, hero.display_name.to_lower(), Actor.game_s())
	await t.get_tree().create_timer(0.5).timeout
	var ranks: Dictionary = rec.call().get("attrs", {}).duplicate()
	var r3b: Array = hers.call(n0, [0x3B]).map(func(e): return [Tpl.attr_key(e[1][6]), int(e[1][7])])
	var want: Array = ranks.keys().filter(func(a): return int(ranks[a]) > 0).map(func(a): return [a, int(ranks[a])])
	var p38: Array = hers.call(n0, [0x38]).map(func(e): return int(e[1][6]))
	var p39: Array = hers.call(n0, [0x39]).map(func(e): return int(e[1][6]))
	ok("spec: /drive tells the client her points (0x39 %s want [%d], 0x38 %s want [%d]) and her ranks (0x3B %s want %s); she is the player's to spend now" % [str(p39), int(lv[hero.level].attribute_points), str(p38), free.call(), str(r3b), str(want)],
		l.drive == node.ally and p39 == [int(lv[hero.level].attribute_points)] and p38 == [free.call()] and r3b.size() == want.size() and want.all(func(w): return r3b.has(w)) and rec.call().get("attrs_own", false))
	n0 = log.size()
	var up: int = hero.level + 3
	Heroes.set_hero_level(hero, up, int(lv[up].total_xp), l.e.state.party)
	await t.get_tree().create_timer(0.5).timeout
	var f1: int = free.call()
	p38 = hers.call(n0, [0x38]).map(func(e): return int(e[1][6]))
	ok("spec: she levels to %d: her ranks stay (%s), the new points are free (%d), the client hears them (0x39 %d, 0x38 %s), no rank message (%d)" % [up, str(rec.call().attrs), f1, hers.call(n0, [0x39]).size(), str(p38), hers.call(n0, [0x3B]).size()],
		rec.call().attrs == ranks and f1 > 0 and hers.call(n0, [0x39]).size() == 1 and p38 == [f1] and hers.call(n0, [0x3B]).is_empty())
	var an: String = Content.attributes(int(hero.get_meta("profession")))[0]
	var aid: int = Tpl.attr_id(an)
	var was := int(rec.call().attrs.get(an, 0))
	var cost := int(Content.data("progression").attribute_costs[was].total) - (int(Content.data("progression").attribute_costs[was - 1].total) if was > 0 else 0)
	var num0: int = preload("res://skills.gd").rank(hero, an)
	n0 = log.size()
	node._datagram(tg(dg(0x0F, [["u", hid], ["u", 0], ["u", aid]])), Actor.game_s())
	var ans: Array = hers.call(n0, [0x36, 0x38, 0x3B])
	ok("spec: the client's + on her (0x0F [%d, 0, %d], %s): rank %d -> %d, %d points free (was %d, cost %d); answered as the player's: %s, 0x3B %s; her skills read rank %d (was %d)" % [hid, aid, an, was, int(rec.call().attrs.get(an, 0)), free.call(), f1, cost, str(ans.map(func(e): return e[0])), str(Array(ans[-1][1].slice(6, 9)) if ans else []), preload("res://skills.gd").rank(hero, an), num0],
		int(rec.call().attrs.get(an, 0)) == was + 1 and free.call() == f1 - cost and ans.map(func(e): return e[0]) == [0x36, 0x38, 0x3B] and int(ans[1][1][6]) == f1 - cost and Array(ans[2][1].slice(6, 9)) == [aid, was + 1, hero.combat_rank(an)]
		and preload("res://skills.gd").rank(hero, an) == num0 + 1 and hero.combat_rank(an) == was + 1)
	n0 = log.size()
	node._datagram(tg(dg(0x0E, [["u", hid], ["u", 0], ["u", aid]])), Actor.game_s())
	ok("spec: the client's - on her out of town (0x0E) is refused, as the player's rule (rank %d, sent %d)" % [int(rec.call().attrs.get(an, 0)), hers.call(n0, [0x36, 0x38, 0x3B]).size()], int(rec.call().attrs.get(an, 0)) == was + 1 and hers.call(n0, [0x36, 0x38, 0x3B]).is_empty())
	var other: Array = Content.attributes(int(hero.get_meta("profession")) % 6 + 1)
	node._datagram(tg(dg(0x0F, [["u", hid], ["u", 0], ["u", Tpl.attr_id(other[0])]])), Actor.game_s())
	ok("spec: an attribute of a profession she has not (%s) is refused (%s, sent %d)" % [other[0], str(rec.call().attrs), hers.call(n0, [0x36, 0x38, 0x3B]).size()], not rec.call().attrs.has(other[0]) and hers.call(n0, [0x36, 0x38, 0x3B]).is_empty())
	var p = m._player
	p.outpost = true
	n0 = log.size()
	node._datagram(tg(dg(0x0E, [["u", hid], ["u", 0], ["u", aid]])), Actor.game_s())
	p.outpost = false
	ans = hers.call(n0, [0x36, 0x38, 0x3B])
	ok("spec: in a town the - takes the point back (rank %d, %d free; %s)" % [int(rec.call().attrs.get(an, 0)), free.call(), str(ans.map(func(e): return e[0]))], int(rec.call().attrs.get(an, 0)) == was and free.call() == f1 and ans.map(func(e): return e[0]) == [0x36, 0x38, 0x3B] and Array(ans[2][1].slice(6, 8)) == [aid, was])
	node._datagram(tg(dg(0x0F, [["u", hid], ["u", 0], ["u", aid]])), Actor.game_s())
	node._command(l, 2, "", Actor.game_s())
	n0 = log.size()
	var kept: Dictionary = rec.call().attrs.duplicate()
	Heroes.set_hero_level(hero, up + 1, int(lv[up + 1].total_xp), l.e.state.party)
	await t.get_tree().create_timer(0.5).timeout
	ok("spec: the drive handed back, her next level: the point spent stays spent and the engine spends none for her (%s, %d free), the client hears nothing of hers (%d)" % [str(rec.call().attrs), free.call(), hers.call(n0, [0x38, 0x39, 0x3B]).size()],
		l.drive == null and rec.call().attrs == kept and int(kept.get(an, 0)) == was + 1 and free.call() > f1 - cost and hers.call(n0, [0x38, 0x39, 0x3B]).is_empty())
	var mine := int(l.e.wire_agent)
	node._datagram(tg(dg(0x0F, [["u", hid], ["u", 0], ["u", aid]])), Actor.game_s())
	ok("spec: not driven, a + naming her changes nothing, hers or the player's (%s, player %s)" % [str(rec.call().attrs), str(l.e.state.attrs)], rec.call().attrs == kept and not l.e.state.attrs.has(an) and log.slice(n0).filter(func(e): return e[0] in [0x36, 0x38, 0x3B] and e[1].decode_u32(2) in [hid, mine]).is_empty())


func drive2(t) -> void:
	## PC-2 (spec-gate-146.md, --zone=map146, --mods=foes,heroes,bridge, NO --drive): the chat line /drive <name> (the fork's 0x64, code 2) hands the client's control to her mid-map with
	## the game's own message, 0x22 [her agent, 1] (test CW: camera, W and clicks go to her), to that player only. The client's moves are hers (a key walk puts her where the client stands,
	## a click is her walk), the server walks the player's body after her (0x29 for the player's agent, which the client obeys once control is elsewhere) and holds her 0x29 (the client
	## owns her body). The portal body is hers. /drive alone hands control back with 0x22 [player agent, 1]; a map load ends the drive without one (the load's own 0x22 names the player).
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	await t.get_tree().create_timer(0.3).timeout
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var l = lk(node)
	var hero = node.ally.actor
	var ai = hero.get_node("PartyAI")
	var name: String = hero.display_name
	var own := int(l.e.wire_agent)
	var x22 := func(from: int) -> Array: return log.slice(from).filter(func(e): return e[0] == 0x22).map(func(e): return [e[1].decode_u32(2), e[1].decode_u32(6)])
	ok("milestone: the command's argument cap is the fork's PLAYER_CMD_ARG_MAX, 48 (in_extra %s)" % str(node.cfg.in_extra), int(node.cfg.in_extra["100"]) == 48)  # a longer one would be dropped as a bad size; the fork's tests.c pins its 48 (milestone: /knob's longest id and its value)
	ok("PC-2: the load names the player (no drive yet, drive %s)" % str(l.drive), l.drive == null and l.ctl_id() == own)
	node.drive_lines.clear()
	var n0 := log.size()
	node._datagram(tg(dg(0x64, [["b", 2]]) + name.to_lower().to_ascii_buffer()), Actor.game_s())
	ok("PC-2: /drive %s hands the control to her: 0x22 %s (want [%d, 1]), the link drives her body (ctl_id %d), one loud line (%s)" % [name.to_lower(), str(x22.call(n0)), node.ally.id, l.ctl_id(), str(node.drive_lines)],
		l.drive == node.ally and l.drive != null and l.ctl_id() == int(node.ally.id) and x22.call(n0) == [[int(node.ally.id), 1]] and node.drive_lines.size() == 1)
	var p_drives = p.get_meta("drives") if p.has_meta("drives") else null
	ok("PC-2: the portal body is hers (%s)" % str(p_drives), p_drives == hero)
	node.drive_lines.clear()
	n0 = log.size()
	node._command(l, 2, "Nobody", Actor.game_s())
	var chat := func(from: int) -> Array: return log.slice(from).filter(func(e): return e[0] == 0x5D).map(func(e): return said_of(e[1]))
	ok("PC-2: an unknown name says so, in the log and in the player's chat, and changes nothing (%s, chat %s)" % [str(node.drive_lines), str(chat.call(n0))], l.drive == node.ally and l.drive != null and node.drive_lines.size() == 2 and "no member named Nobody" in node.drive_lines[1] and x22.call(n0).is_empty() and chat.call(n0) == ["no member named Nobody in your party"])
	node._command(l, 2, "", Actor.game_s())
	node.ally.down = true  # as the death event marks her (bridge_node "death")
	node.drive_lines.clear()
	n0 = log.size()
	node._command(l, 2, name.to_lower(), Actor.game_s())
	ok("PC-7 a: /drive of a member who is down is refused and the player is told why in chat (the takes' 4 tries: she had died), no 0x22 (%s, chat %s)" % [str(node.drive_lines), str(chat.call(n0))],
		l.drive == null and x22.call(n0).is_empty() and chat.call(n0) == ["%s is down: /drive needs a member who stands" % name.to_lower()])
	node.ally.down = false
	node._command(l, 2, name.to_lower(), Actor.game_s())
	ok("PC-7 a: standing again, the same /drive takes her at once (drive %s)" % str(l.drive), l.drive == node.ally)
	var pstart := Game.to_ref(p.global_position)
	var far := Game.to_ref(hero.global_position) + Vector2(1500.0, 0.0)
	log.clear()
	node._datagram(tg(dg(0x3D, [["f", far.x], ["f", far.y], ["u", 0], ["f", 1.0], ["f", 0.0], ["u", 0]])), Actor.game_s())
	ok("PC-2: a key walk puts HER where the client stands (%s, want %s); the player's body is not moved by it (%s, was %s)" % [str(Game.to_ref(hero.global_position)), str(far), str(Game.to_ref(p.global_position)), str(pstart)],
		Game.to_ref(hero.global_position).distance_to(Game.to_ref(p.nearest_walkable(Game.to_world(far.x, far.y, hero.global_position.y)))) < 50.0 and Game.to_ref(p.global_position).distance_to(pstart) < 1.0)
	await t.get_tree().create_timer(4.0).timeout
	var m29 := log.filter(func(e): return e[0] == 0x29).map(func(e): return e[1].decode_u32(2))
	ok("PC-2: the server walks the player's body after her (0x29 for %d: %d) and holds hers (%d for %d)" % [own, m29.count(own), m29.count(int(node.ally.id)), node.ally.id], m29.has(own) and not m29.has(int(node.ally.id)))
	var dest := Game.to_ref(hero.global_position) + Vector2(400.0, 0.0)
	node._datagram(tg(dg(0x3E, [["f", dest.x], ["f", dest.y], ["u", 0]])), Actor.game_s())
	ok("PC-2: a click is her walk (her flag %s)" % str(ai.flag), ai.flag != null)
	var foes: Array = node.agents.values().filter(func(e): return not e.dead and is_instance_valid(e.actor) and e.actor.alive() and e.actor.hostile)
	if foes.size() > 0:
		node._datagram(tg(dg(0x26, [["u", foes[0].id], ["b", 0]])), Actor.game_s())
		ok("PC-2: Space is HER attack (locked on %d)" % foes[0].id, ai.locked == foes[0].actor and p.foe != foes[0].actor)
	n0 = log.size()
	var walked := Game.to_ref(p.global_position)
	node._command(l, 2, "", Actor.game_s())
	var l66 := log.slice(n0).filter(func(e): return e[0] == 0x66)
	var after: Array = log.slice(n0)
	var i22: int = after.map(func(e): return e[0]).find(0x22)
	var snaps: Array = after.slice(i22 + 1).filter(func(e): return e[0] == 0x2C and e[1].decode_u32(2) == own).map(func(e): return Vector2(e[1].decode_float(6), e[1].decode_float(10)))
	ok("PC-2 fix 1: with his control back the client is told where the logic walked him: 0x2C [%d] %s after the 0x22 (want %s, he was at %s when the drive began), the link's pat with it (%s)" % [own, str(snaps), str(walked), str(pstart), str(l.pat)],
		walked.distance_to(pstart) > 100.0 and i22 >= 0 and snaps.size() == 1 and snaps[0].distance_to(walked) < 1.0 and l.pat.distance_to(walked) < 1.0)  # take PC-2: without it the client kept his pre-drive spot and OT placed him back there (a 250 u jump)
	ok("PC-2: /drive alone hands control back: 0x22 %s (want [%d, 1]), her flag cleared (%s, 0x66 +inf %d), the portal body the player's" % [str(x22.call(n0)), own, str(ai.flag), l66.size()],
		l.drive == null and x22.call(n0) == [[own, 1]] and ai.flag == null and l66.size() == 1 and is_inf(l66[0][1].decode_float(6)) and not p.has_meta("drives"))
	n0 = log.size()
	node._command(l, 2, "", Actor.game_s())
	ok("PC-2: /drive alone with no drive sends nothing (0x22 %s)" % str(x22.call(n0)), x22.call(n0).is_empty())
	node._command(l, 2, name, Actor.game_s())
	n0 = log.size()
	node.drive_lines.clear()
	node._go(l, Actor.game_s())
	ok("PC-2: a map load while driving ends the drive (%s) with no 0x22 of its own (%s: the load's names the player)" % [str(node.drive_lines), str(x22.call(n0))], l.drive == null and x22.call(n0).is_empty() and not p.has_meta("drives"))
	l.drive = node.ally  # PC-6: the old no-body drive (the Toolbox's, milestone step 2) is gone: a drive is her body, no second state keeps the player's
	ok("PC-6: a drive is always her body: the link's drive alone gives her agent and her bar (ctl_id %d, want %d), no drive_body field" % [l.ctl_id(), int(node.ally.id)], l.ctl_id() == int(node.ally.id) and l.bar_body() == node.ally.actor and not ("drive_body" in l))
	l.drive = null
	var prev_wp := String(l.e.state.equipped.get("weapon", ""))
	l.e.state.equipped["weapon"] = "wp_shortbow_r0"
	var pspec: Array = node.drive_ctl.player_weapon_spec(l)
	ok("drive weapon restore reflects equipped loot bow (type %d, want 5)" % (int(pspec[6]) if pspec.size() >= 7 else -1), pspec.size() >= 7 and int(pspec[6]) == 5)
	l.e.state.equipped["weapon"] = prev_wp
	var far_foes: Array = node.agents.values().filter(func(e): return not e.dead and is_instance_valid(e.actor) and e.actor.alive() and e.actor.hostile and p.dist(e.actor) > 300.0)
	if not far_foes.is_empty():
		l.e.state.equipped["weapon"] = "starter_hammer"
		l.atk_dest = Vector2.INF
		var m0 := log.size()
		node._datagram(tg(dg(0x26, [["u", far_foes[0].id], ["b", 0]])), Actor.game_s())
		await t.get_tree().create_timer(0.8).timeout
		var p29: Array = log.slice(m0).filter(func(e): return e[0] == 0x29 and e[1].decode_u32(2) == own)
		ok("attack walk-in sends smooth destination 0x29 (<= 3 in 0.8 s, not 10 Hz micro-hop spam; got %d)" % p29.size(), p29.size() >= 1 and p29.size() <= 3)
		p.attacking = false
		p.walk_to(p.global_position)
		l.e.state.equipped["weapon"] = prev_wp


func drivehandback(t) -> void:
	## --demotest=drivehandback (--zone=map146; spec, rev R1-R5): while /drive holds her, her bar is in his own entry (PC-3, 0xD9 [player agent]); with HIS K window open, the
	## hand-back's refill of his bar (0xD9 x5 on him, sent at once after the 0x22 [player agent, 1]) asserted 'inventory' [ItCliApi 488], 5 of 5: the window's deck frames look
	## up his weapon stream inside that 0xD9 and got 0. His bar goes back only bridge_handback_bar_s after the 0x22 (wire rule F32), in full; the wire drops nothing.
	## The floor is fixed (FLOOR, not the knob: rev, the row must be red on a base without it); a tome's set_skill inside the hold is held too, not dropped.
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b, Actor.game_s()])
	await t.get_tree().create_timer(0.3).timeout
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var l = lk(node)
	var hero = node.ally.actor
	var own := int(l.e.wire_agent)
	p.bar = [346, 1, 331, 2]  # his bar in rev's R runs (331 is the one with the weapon flag, the asserting slot)
	await t.get_tree().create_timer(1.5).timeout
	const FLOOR := 0.25  # f4a31daa sent the refill at +0.000 s (rev R5)
	var hold := FLOOR
	ok("spec: the knob's hold is at least the floor (%.2f >= %.2f)" % [Content.knob("bridge_handback_bar_s"), FLOOR], Content.knob("bridge_handback_bar_s") >= FLOOR)
	for cycle in 2:
		node._command(l, 2, hero.display_name, Actor.game_s())
		await t.get_tree().create_timer(1.5).timeout
		var n0 := log.size()
		node._command(l, 2, "", Actor.game_s())
		if cycle == 1:
			node.set_skill(l, 4, 5, Actor.game_s())  # a learn inside the hold (tome, capture): held, then sent
		await t.get_tree().create_timer(maxf(Content.knob("bridge_handback_bar_s"), FLOOR) + 1.0).timeout
		var after: Array = log.slice(n0)
		var i22: int = after.map(func(e): return e[0]).find(0x22)
		var t22: float = after[i22][2] if i22 >= 0 else -1.0
		var d9: Array = after.filter(func(e): return e[0] == 0xD9 and e[1].decode_u32(2) == own)
		var soon: Array = d9.filter(func(e): return e[2] - t22 < hold - 0.01)
		var got := {}
		for e in d9:
			got[e[1].decode_u8(6)] = e[1].decode_u16(7)
		ok("spec %d: no 0xD9 on him within %.2f s of the hand-back's 0x22 (%d of %d were sooner)" % [cycle, hold, soon.size(), d9.size()], i22 >= 0 and l.drive == null and soon.is_empty())
		ok("spec %d: then his bar is back in his entry (%s, want %s)" % [cycle, str(got), str(p.bar)], range(p.bar.size()).all(func(i): return got.get(i, -1) == int(p.bar[i])))
		if cycle == 1:
			ok("spec: a set_skill inside the hold reaches both bars after it (engine %s, client slot 4: %d)" % [str(p.bar), got.get(4, -1)], p.bar.size() > 4 and int(p.bar[4]) == 5 and got.get(4, -1) == 5)
	ok("spec: 0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func drivecast(t) -> void:
	## PC-3 (spec-gate-146.md, --zone=map146, --mods=foes,heroes,bridge): skills follow control. While /drive holds her body, the client's main bar (the player's own agent's bar:
	## Q7, it is bound to him at the view's build) shows HER bar by 0xD9 [player agent, slot, her skill] (test CX: her icons, and keys 1-8 send her ids), a skill new to the client
	## taught first by 0xDC. A press (0x46) of her skill is her forced use (the hero panel's 0x1C twin, party_ai force): HER actor casts it, her energy drops, the answers go to the
	## player's connection with the press's instance. A press of a skill not on her bar is closed (0xE3). The player's engine bar is untouched; /drive alone puts his icons back.
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	await t.get_tree().create_timer(0.3).timeout
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var l = lk(node)
	var hero = node.ally.actor
	var ai = hero.get_node("PartyAI")
	var own := int(l.e.wire_agent)
	var to := int(l.to())
	var dest := func(b: PackedByteArray) -> int: return b.decode_u16(b.size() - 6)  # wire.frame: the message, the u16 target, the u32 instance
	p.bar = [346, 1, 331]  # his bar in the CX take (the headless run has no kit): a poll sends it
	await t.get_tree().create_timer(1.5).timeout
	var his: Array = p.bar.duplicate()
	var hers: Array = hero.bar.duplicate()
	var d9 := func(from: int) -> Dictionary:  # the player's bar entry as the client heard it since from: slot -> skill
		var r := {}
		for e in log.slice(from).filter(func(e): return e[0] == 0xD9 and e[1].decode_u32(2) == own):
			r[e[1].decode_u8(6)] = e[1].decode_u16(7)
		return r
	var want := func(bar: Array) -> Dictionary:
		var r := {}
		for i in mini(bar.size(), 8):
			r[i] = int(bar[i])
		return r
	ok("PC-3: her bar differs from his (hers %s, his %s)" % [str(hers), str(his)], hers != his and hers.size() > 0)
	var n0 := log.size()
	node._command(l, 2, hero.display_name, Actor.game_s())
	await t.get_tree().create_timer(1.5).timeout  # a poll
	var got: Dictionary = d9.call(n0)
	var taught := log.slice(n0).filter(func(e): return e[0] == 0xDC).map(func(e): return e[1].decode_u16(2))
	var shown := true
	for i in want.call(hers):
		shown = shown and got.get(i, -1) == want.call(hers)[i]
	ok("PC-3: driving her, the player's bar entry shows HER bar (0xD9 [%d, slot, skill] %s, want %s; 0xDC %s), to his connection only" % [own, str(got), str(want.call(hers)), str(taught)],
		l.drive != null and shown and not got.is_empty() and log.slice(n0).filter(func(e): return e[0] == 0xD9 and e[1].decode_u32(2) == own).all(func(e): return dest.call(e[1]) == to))
	ok("PC-3: every skill of hers new to the client is taught first (0xDC %s)" % str(taught), hers.filter(func(s): return int(s) != 0 and not his.has(s)).all(func(s): return taught.has(int(s))))
	ok("PC-3: the player's engine bar is untouched (%s, was %s)" % [str(p.bar), str(his)], p.bar == his)
	await t.get_tree().create_timer(1.5).timeout
	n0 = log.size()
	await t.get_tree().create_timer(1.5).timeout
	ok("PC-3: no 0xD9 back and forth while driving (%s since)" % str(d9.call(n0)), d9.call(n0).is_empty())
	var foes: Array = node.agents.values().filter(func(e): return not e.dead and is_instance_valid(e.actor) and e.actor.alive() and e.actor.hostile)
	ok("PC-3: a live foe to cast on (%d)" % foes.size(), foes.size() > 0)
	if foes.is_empty():
		return
	var foe = foes[0]
	foe.actor.global_position = hero.global_position + Vector3(2.0, 0.0, 0.0)  # in range of any spell of hers
	var sk = hero.get_node("Skills")
	var slot := -1
	for i in hers.size():
		var s: Dictionary = SkillUser.skill(int(hers[i]))
		if int(hers[i]) != 0 and float(s.get("energy_cost", 0)) > 0.0 and int(s.get("target_type", 0)) != 0 and sk._recharge.get(int(hers[i]), 0.0) <= 0.0:
			slot = i
			break
	ok("PC-3: one of her skills costs energy and takes a foe (slot %d)" % slot, slot >= 0)
	if slot < 0:
		return
	var id := int(hers[slot])
	sk.energy = sk.energy_max()
	ai.forced = {}
	var e0: float = sk.energy
	n0 = log.size()
	node._datagram(tg(dg(0x46, [["u", id], ["u", 77], ["u", foe.id], ["b", 0]])), Actor.game_s())
	ok("PC-3: the press (0x46 skill %d) is HER forced use, not the player's (forced %s, player casting %.2f)" % [id, str(ai.forced), p._casting], (ai.forced.get("id", 0) == id or sk.casting() or sk._recharge.get(id, 0.0) > 0.0) and p._casting <= 0.0)
	var cap := 0
	while (sk.casting() or sk._recharge.get(id, 0.0) <= 0.0) and cap < 900:  # a spell: its 0xE3 and 0xE5 come at the cast's end
		await t.get_tree().physics_frame
		cap += 1
	await t.get_tree().create_timer(1.0).timeout
	var ans := log.slice(n0).filter(func(e): return e[0] in [0xE3, 0xE5] and e[1].decode_u16(6) == id)
	ok("PC-3: HER actor cast it (recharge %.1f), her energy dropped (%.1f -> %.1f)" % [sk._recharge.get(id, 0.0), e0, sk.energy], sk._recharge.get(id, 0.0) > 0.0 and sk.energy < e0)
	ok("PC-3: the answers (0xE3/0xE5 for %d: %s) go to the player's connection (%d) with the press's instance 77" % [id, str(ans.map(func(e): return [e[0], e[1].decode_u32(2), e[1].decode_u32(8), dest.call(e[1])])), to],
		ans.filter(func(e): return e[0] == 0xE5).size() >= 1 and ans.all(func(e): return dest.call(e[1]) == to and e[1].decode_u32(8) == 77))
	var not_hers := -1
	for s in his:
		if int(s) != 0 and not hers.has(s):
			not_hers = int(s)
	n0 = log.size()
	node._datagram(tg(dg(0x46, [["u", not_hers], ["u", 78], ["u", foe.id], ["b", 0]])), Actor.game_s())
	var e3 := log.slice(n0).filter(func(e): return e[0] == 0xE3 and e[1].decode_u16(6) == not_hers and e[1].decode_u32(8) == 78)
	ok("PC-3: a press of a skill not on her bar (%d) is closed (0xE3 %d) and casts nothing (player casting %.2f)" % [not_hers, e3.size(), p._casting], not_hers > 0 and e3.size() == 1 and p._casting <= 0.0)
	n0 = log.size()
	node._command(l, 2, "", Actor.game_s())
	await t.get_tree().create_timer(1.5).timeout
	got = d9.call(n0)
	shown = true
	for i in want.call(his):
		shown = shown and got.get(i, -1) == want.call(his)[i]
	ok("PC-3: /drive alone puts his bar back in his entry and empties her fourth slot past his three (0xD9 %s, want %s and 3: 0)" % [str(got), str(want.call(his))], l.drive == null and shown and got.get(3, -1) == 0)  # the CX take: a ghost of her icon in slot 4
	ok("PC-3: 0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func driveai(t) -> void:
	## PC-4 (spec-gate-146.md, --zone=map146, --mods=foes,heroes,bridge): AI on the body you leave. Driving her into a pack, the player's body fights by itself within 5 s: a target,
	## a swing the client sees (0xA0 [4] from his agent), a bar skill used and seen (his recharge, a cast message naming his agent and the skill). Her own AI stands down while you
	## drive her (no skill of hers but your presses); /drive alone gives her back her AI: she casts within 5 s.
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	await t.get_tree().create_timer(0.3).timeout
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var l = lk(node)
	var hero = node.ally.actor
	var sk = hero.get_node("Skills")
	var own := int(l.e.wire_agent)
	p.bar = [346, 1, 331]  # his bar in the CX take (the headless run has no kit)
	await t.get_tree().create_timer(1.5).timeout
	node._command(l, 2, hero.display_name, Actor.game_s())
	ok("PC-4: driven, her AI stands down (controller %s)" % str(hero.controller), hero.controller == l)
	var foes: Array = node.agents.values().filter(func(e): return not e.dead and is_instance_valid(e.actor) and e.actor.alive() and e.actor.hostile).map(func(e): return e.actor)
	ok("PC-4: a pack (%d foes)" % foes.size(), foes.size() >= 3)
	if foes.size() < 3:
		return
	for i in 3:
		foes[i].global_position = hero.global_position + Vector3(1.5 + i, 0.0, 1.0)
	p.global_position = p.nearest_walkable(hero.global_position + Vector3(-1.0, 0.0, 0.0))
	p.energy = p.max_energy
	var her0: Dictionary = sk._recharge.duplicate()
	var n0 := log.size()
	var t0 := Actor.game_s()
	var used := -1
	var swung := false
	while Actor.game_s() - t0 < 5.0:
		await t.get_tree().physics_frame
		hero.health = maxi(int(hero.health), int(hero.max_health) / 2)  # B1's real fight kills her under three foes held on her: this row is about AI, not her survival
		swung = swung or log.slice(n0).any(func(e): return e[0] == 0xA0 and e[1].decode_u32(2) == 4 and e[1].decode_u32(6) == own)
		for id in p.bar:
			if p._recharge.get(id, 0.0) > 0.0:
				used = int(id)
		if swung and used > 0 and p.foe != null:
			break
	ok("PC-4: within 5 s the player's body has a target (%s) and swings at it (0xA0 [4, %d]: %s)" % [str(p.foe), own, swung], p.foe != null and p.foe.hostile and swung)
	var seen := log.slice(n0).filter(func(e): return e[0] in [0xA0, 0xE4] and own in [e[1].decode_u32(2), e[1].decode_u32(6)] and used > 0 and used in [e[1].decode_u32(6), e[1].decode_u32(10), e[1].decode_u32(14)])
	ok("PC-4: and uses a bar skill (%d) the client sees (%d cast messages naming him and it)" % [used, seen.size()], used > 0 and seen.size() >= 1)
	var signet := false
	var t1 := Actor.game_s()
	while Actor.game_s() - t1 < 3.0:  # past 346's aftercast: the next ready slot is Healing Signet's
		await t.get_tree().physics_frame
		hero.health = maxi(int(hero.health), int(hero.max_health) / 2)  # B1's real fight kills her under three foes held on her: this row is about AI, not her survival
		p.health = p.max_health
		signet = signet or p._recharge.get(1, 0.0) > 0.0
	ok("PC-4 fix 1: not hurt (%d/%d, above its heal rows' LessLife) the stand-in uses no self-heal in 3 s more (Healing Signet used %s; first used %d)" % [p.health, p.max_health, signet, used], not signet and used in [346, 331])
	var hers: Array = sk._recharge.keys().filter(func(id): return sk._recharge[id] > her0.get(id, 0.0) + 0.01)
	ok("PC-4: her AI used none of her skills while you drove her (%s)" % str(hers), hers.is_empty() and not sk.casting())
	p.health = int(p.max_health * 0.3)  # her AI surely casts now (rev's review: an ally heal due, her energy full, foes on her): only the stand-down holds her
	sk.energy = sk.energy_max()
	her0 = sk._recharge.duplicate()
	var healed := false
	t0 = Actor.game_s()
	while Actor.game_s() - t0 < 4.0:
		await t.get_tree().physics_frame
		hero.health = maxi(int(hero.health), int(hero.max_health) / 2)  # B1's real fight kills her under three foes held on her: this row is about AI, not her survival
		healed = healed or p._recharge.get(1, 0.0) > 0.0
		p.health = mini(p.health, int(p.max_health * 0.3))
	hers = sk._recharge.keys().filter(func(id): return sk._recharge[id] > her0.get(id, 0.0) + 0.01)
	ok("PC-4 fix 1: the player hurt (%d/%d) and her energy full, her AI still casts nothing while you drive her (%s, casting %s)" % [p.health, p.max_health, str(hers), sk.casting()], hers.is_empty() and not sk.casting())
	ok("PC-4 fix 1: hurt, the stand-in heals himself (Healing Signet's recharge %.1f)" % p._recharge.get(1, 0.0), healed)
	p.health = p.max_health
	var fid := -1
	for id in hero.bar:
		if fid < 0 and int(id) != 0 and sk._recharge.get(int(id), 0.0) <= 0.0 and float(SkillUser.skill(int(id)).get("energy_cost", 0)) > 0.0:
			fid = int(id)
	var ai = hero.get_node("PartyAI")
	sk.energy = 0.0
	var live: Array = node.agents.values().filter(func(e): return not e.dead and is_instance_valid(e.actor) and e.actor.alive() and e.actor.hostile)  # the pack may be dead by now: a live foe at her
	live[0].actor.global_position = hero.global_position + Vector3(2.0, 0.0, 0.0)
	node._datagram(tg(dg(0x46, [["u", fid], ["u", 0], ["u", live[0].id], ["b", 0]])), Actor.game_s())
	var waits: bool = int(ai.forced.get("id", 0)) == fid
	sk.energy = sk.energy_max()
	t0 = Actor.game_s()
	while Actor.game_s() - t0 < 3.0 and not (sk.casting() or sk._recharge.get(fid, 0.0) > 0.0):
		await t.get_tree().physics_frame
		hero.health = maxi(int(hero.health), int(hero.max_health) / 2)  # B1's real fight kills her under three foes held on her: this row is about AI, not her survival
	ok("PC-4: a press she cannot use yet (skill %d, energy 0) waits, and her AI tick fires it once she can, though it stands down for everything else (waited %s, casting %s, recharge %.1f)" % [fid, waits, sk.casting(), sk._recharge.get(fid, 0.0)],
		fid > 0 and waits and (sk.casting() or sk._recharge.get(fid, 0.0) > 0.0))
	t0 = Actor.game_s()
	while Actor.game_s() - t0 < 3.0:  # her cast ends
		await t.get_tree().physics_frame
		hero.health = maxi(int(hero.health), int(hero.max_health) / 2)
	her0 = sk._recharge.duplicate()
	node._command(l, 2, "", Actor.game_s())
	ok("PC-4: /drive alone gives her AI back (controller %s)" % str(hero.controller), hero.controller == null)
	sk.energy = sk.energy_max()
	live = node.agents.values().filter(func(e): return not e.dead and is_instance_valid(e.actor) and e.actor.alive() and e.actor.hostile)
	if not live.is_empty():
		live[0].actor.global_position = hero.global_position + Vector3(2.0, 0.0, 0.0)  # the pack may be dead by now (B1's fight): a foe for her AI to answer
	var cast := false
	t0 = Actor.game_s()
	while Actor.game_s() - t0 < 5.0 and not cast:
		await t.get_tree().physics_frame
		hero.health = maxi(int(hero.health), int(hero.max_health) / 2)  # B1's real fight kills her under three foes held on her: this row is about AI, not her survival
		cast = sk.casting() or sk._recharge.keys().any(func(id): return sk._recharge[id] > her0.get(id, 0.0) + 0.01)
	ok("PC-4: back to her AI, she casts within 5 s (%s)" % str(sk._recharge), cast)
	ok("PC-4: 0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func driveportal(t) -> void:
	## PC-2 / Q8 (--zone=map146, --mods=foes,heroes,bridge): while the player drives her (/drive), the body main.gd checks at the town edge and at a portal is HERS. At the edge she is
	## walked back to where she last stood on the right side (not him to his: rev's PC-2 take logged 15 walk-backs while she stood there), the client hears it by a 0x2C of her agent (the
	## controlled one) and her flag goes; with the zone's foes dead, her standing in a portal's region zones (the player far from it).
	var m = t.m
	var p = m._player
	var tree: SceneTree = t.get_tree()  # the zone change frees the test node: quit through the tree
	var node = m.get_node("Bridge")
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	await tree.create_timer(0.3).timeout
	node.fake_ready()
	await tree.create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var l = lk(node)
	var hero = node.ally.actor
	var her := int(node.ally.id)
	node._command(l, 2, hero.display_name, Actor.game_s())
	for i in 10:
		await tree.physics_frame
	var town: Array = m._zones.filter(func(z): return z.outpost != Game.zone)
	ok("PC-2 Q8: a town edge on this map file (%d)" % town.size(), not town.is_empty() and l.drive != null)
	if town.is_empty():
		tree.quit()
		return
	var poly: PackedVector2Array = town[0].poly
	var inside = null
	for i in poly.size():  # a point just inside the polygon: a vertex pulled toward the centroid until it is in
		var c := Vector2.ZERO
		for v in poly:
			c += v / poly.size()
		for f in [0.05, 0.1, 0.2, 0.4]:
			var q: Vector2 = poly[i].lerp(c, f)
			if inside == null and Geometry2D.is_point_in_polygon(q, poly):
				inside = q
	var hstart := Game.to_ref(hero.global_position)
	var pstart := Game.to_ref(p.global_position)
	var n0 := log.size()
	var w := Game.to_world(inside.x, inside.y, hero.global_position.y)
	hero.global_position = w
	for i in 10:
		await tree.physics_frame
	await tree.create_timer(1.0).timeout  # a poll
	var hat := Game.to_ref(hero.global_position)
	var c2 := log.slice(n0).filter(func(e): return e[0] == 0x2C and e[1].decode_u32(2) == her).map(func(e): return Vector2(e[1].decode_float(6), e[1].decode_float(10)))
	ok("PC-2 Q8: driven into the town edge (%s), SHE is walked back to her last spot (%s, want %s), the player is not moved (%s, was %s)" % [str(inside), str(hat), str(hstart), str(Game.to_ref(p.global_position)), str(pstart)],
		not Geometry2D.is_point_in_polygon(hat, poly) and hat.distance_to(hstart) < 50.0 and Game.to_ref(p.global_position).distance_to(pstart) < 50.0)
	var fl = hero.get_node("PartyAI").flag  # F-4 (coordinator's review of 8534e8e4): the old flag goes, a new one holds her at the walked-back spot while the drive goes on
	ok("PC-2 Q8: the client hears it by a 0x2C of her agent (%s) and her flag is at her new spot, not the old one (%s)" % [str(c2), str(Game.to_ref(fl)) if fl != null else "none"], c2.size() >= 1 and c2[-1].distance_to(hat) < 50.0 and fl != null and Game.to_ref(fl).distance_to(hat) < 50.0)
	for a in tree.get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p and a.alive()):
		a.take_damage(int(a.max_health) * 10, p)
	await tree.create_timer(0.5).timeout
	var portal: Dictionary = m._portals.filter(func(q): return q.to == "map162")[0]
	var pw := Game.to_world(portal.ref_xy[0], portal.ref_xy[1], hero.global_position.y)
	ok("PC-2 Q8: the player stands far from the portal (%.0f u)" % Game.to_ref(p.global_position).distance_to(Vector2(portal.ref_xy[0], portal.ref_xy[1])), Game.to_ref(p.global_position).distance_to(Vector2(portal.ref_xy[0], portal.ref_xy[1])) > 600.0)
	hero.global_position = pw
	var cap := 0
	while is_instance_valid(m) and not m._zoning and cap < 120:
		await tree.physics_frame
		cap += 1
	ok("PC-2 Q8: HER body in the portal's region zones (after %d frames)" % cap, not is_instance_valid(m) or m._zoning)
	tree.quit()


func herobarhold(t) -> void:
	## --demotest=herobarhold (--zone=map148, modules foes, heroes, bridge, waves; spec round 2): her bar edited in the outpost holds through every way into the
	## next stage, by her one party record: the portal (148 -> 146), the Reaper's Onward, Again, a new run, and a load back into the outpost (no body carried:
	## her start builds her again, as an act hop's).
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	var log := []
	node.listen(false)
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var her = node.ally
	var hb: Callable = func() -> Array: return her.bar_body().bar.duplicate() if her != null and is_instance_valid(her.actor) else []
	if zone_at == 0:
		var hp := int(her.actor.get_meta("profession", 0))
		var hers: Array = Content.profession_skills(hp).map(func(i): return int(i)).filter(func(i): return not Content.elite(i) and not her.bar_body().bar.has(i) and not Game.me.learned.has(i))
		Game.me.learned.append(hers[0])
		p.kit_learned.append(hers[0])
		node._datagram(tg(dg(0x5C, [["u", int(her.id)], ["u", 0], ["u", hers[0]], ["u", 0]])), Actor.game_s())
		await t.get_tree().create_timer(0.6).timeout
		herobar_kept = hb.call()
		ok("148: her slot 1 set in the outpost (%s)" % str(herobar_kept), not herobar_kept.is_empty() and int(herobar_kept[0]) == int(hers[0]))
		zone_at += 1
		zone_fails += fails
		await go_on(t, HEROBAR_ROUTE[0], HEROBAR_ROUTE[1])
		await t.get_tree().create_timer(3600.0).timeout
		return
	if zone_at == 1:
		ok("146 (the portal): her bar holds (%s, was %s)" % [str(hb.call()), str(herobar_kept)], hb.call() == herobar_kept)
		for a in t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p):
			if is_instance_valid(a) and a.alive():
				a.take_damage(int(a.max_health) * 10, p)
		var cap := 0
		while node.reaper < 0 and cap < 900:
			await t.get_tree().physics_frame
			cap += 1
		var offer: Array = node._choice_rows(lk(node))
		ok("the run cleared: the Reaper offers Onward (%s)" % str(offer.map(func(c): return c.zone)), node.reaper >= 0 and not offer.is_empty())
		herobar_at = String(offer[0].zone)
		zone_at += 1
		zone_fails += fails
		node._picker = lk(node)
		node._picked(int(offer[0].id))
		await t.get_tree().create_timer(3600.0).timeout
		return
	if zone_at == 2:
		ok("%s (the Reaper's Onward to %s: its outpost first, no body carried): her bar holds (%s, was %s)" % [Game.zone, herobar_at, str(hb.call()), str(herobar_kept)], Game.zone != HEROBAR_ROUTE[1] and hb.call() == herobar_kept)
		node._next_loop(Actor.game_s(), true)
		await t.get_tree().create_timer(2.0).timeout
		ok("Again: her bar holds (%s)" % str(hb.call()), hb.call() == herobar_kept)
		node._next_loop(Actor.game_s(), false)
		await t.get_tree().create_timer(2.0).timeout
		ok("a new run: her bar is the outpost's build (%s)" % str(hb.call()), hb.call() == herobar_kept)
		zone_at += 1
		zone_fails += fails
		node.leave_to.call(HEROBAR_ROUTE[0])
		await t.get_tree().create_timer(3600.0).timeout
		return
	ok("148 again (no body carried into an outpost: her start builds her): her bar holds (%s, was %s)" % [str(hb.call()), str(herobar_kept)], Game.zone == HEROBAR_ROUTE[0] and hb.call() == herobar_kept)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())
	print("opengw demo: (test) %s" % ("PASS" if fails == 0 and zone_fails == 0 else "FAIL (%d)" % (fails + zone_fails)))


func partyhop(t) -> void:
	## milestone (--zone=map148, --mods=foes,heroes,bridge): 148 -> 146 -> 148 -> 146 by the real gate, each load a new Bridge node on the Players entry the hop kept. The full party
	## (the player, hero_03, a hired henchman) is in the engine's party and on the client's wire at every load: a body (0x20), its party row (0x1C3 the hero, 0x1C0 the hench),
	## the party size 3 (0xB0), 0 dropped.
	roomy()
	var m = t.m
	var node = m.get_node("Bridge")
	var stop: String = PARTY_ROUTE[zone_at]
	var log := []
	node.listen(false)
	var stamps := []  # Actor.game_s() of each send, parallel to log
	node.wire.sink = func(h: int, b: PackedByteArray) -> void:
		log.append([h, b])
		stamps.append(Actor.game_s())
	ok("%d: on %s" % [zone_at, stop], Game.zone == stop)
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 3.0).timeout
	if zone_at == 0:
		Players.local().state.gold = 200
		ok("hired a henchman: '%s'" % node.hire(lk(node), 1, Actor.game_s()), node.party.size() == 2)
		while node.party.any(func(x): return x.stage < 3):
			await t.get_tree().create_timer(0.2).timeout
		await t.get_tree().create_timer(0.5).timeout
	var bodies: Array = t.get_tree().get_nodes_in_group("party").filter(func(a): return a.get_meta("record", "") == node.ally.cfg.record or String(a.get_meta("record", "")).begins_with(node.ally.HIRED))
	var k = lk(node)
	var sizes := log.filter(func(e): return e[0] == 0xB0).map(func(e): return e[1].decode_u8(4))
	var drawn: bool = node.party.all(func(x): return x.stage == 3 and is_instance_valid(x.actor) and log.any(func(e): return e[0] == 0x20 and e[1].decode_u32(2) == x.id))
	var rows := log.filter(func(e): return e[0] == 0x1C3 or e[0] == 0x1C0).size()
	ok("%d: the party is whole: hero and hench as bodies (%d), seats %d, all drawn with their rows (%d), size told %s" % [zone_at, bodies.size(), node.party.size(), rows, str(sizes)],
		bodies.size() == 2 and node.party.size() == 2 and drawn and rows == 2 and not sizes.is_empty() and sizes[-1] == 3)
	var hero_20 := log.find_custom(func(e): return e[0] == 0x20 and e[1].decode_u32(2) == int(node.ally.id))
	var hero_row := log.find_custom(func(e): return e[0] == 0x1C3 and e[1].decode_u16(6) == int(node.ally.id))
	var gap: float = stamps[hero_row] - stamps[hero_20] if hero_20 >= 0 and hero_row >= 0 else -1.0
	var named_ok: bool = hero_row >= 0 and log[hero_row][1].decode_u8(8) == node.ally.hero_id and log.any(func(e): return e[0] == 0x74 and e[1].decode_u16(2) == node.ally.hero_id) and not log.any(func(e): return e[0] == 0x1C0)
	ok("milestone, %d: her party row is a hero row (0x74, then 0x1C3 for agent %d, hero %d, no 0x1C0): the panel is the native hero panel; the client names it from its table" % [zone_at, node.ally.id, node.ally.hero_id], named_ok)
	ok("milestone, %d: the party row goes within 1 s of her body, as live's party members are whole within 10 ms of the load (%.2f s)" % [zone_at, gap], gap >= 0.0 and gap < 1.0)
	ok("%d: 0 dropped (%s)" % [zone_at, str(node.wire.dropped)], node.wire.dropped.is_empty() and k.is_ready)
	zone_at += 1
	if zone_at == PARTY_ROUTE.size():
		print("opengw demo: (test) %s" % ("PASS" if fails == 0 and zone_fails == 0 else "FAIL (%d)" % (fails + zone_fails)))
		return
	zone_fails += fails
	await go_on(t, stop, PARTY_ROUTE[zone_at])
	await t.get_tree().create_timer(3600.0).timeout  # the reload frees this node first; the next load's run goes on


func alonehop(t) -> void:
	## cs/alone (--zone=map148, --mods=foes,heroes,bridge, no --hero; author 11-30: "you load in alone and select your hero by talking to them"): 148 -> 146 -> 148 -> 146
	## by the real gate, each load a new Bridge node. 148: she arrives alone and takes a hero by its box's Join. 146: the stage holds exactly the player and that hero
	## (her record, one body, her hero row, party size 2). 148 again: her Leave. 146 again: the stage holds the player alone (no hero record, body, agent or row; size 1).
	var m = t.m
	var node = m.get_node("Bridge")
	var stop: String = PARTY_ROUTE[zone_at]
	Content.overrides["portal_block_while_foes"] = false  # the way back to the city is the test's route, not a won stage (partyhop's is a lost one)
	var log := []
	node.listen(false)
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	ok("%d: on %s" % [zone_at, stop], Game.zone == stop)
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 3.0).timeout
	var k = lk(node)
	var st = k.e.state
	var hp = node.hero_pick
	var c: Dictionary = node.cfg.hero_pick
	var hero: int = int(node.ally.cfg.agent)
	var all: Array = node.look.roster.heroes
	var pick: String = all.filter(func(r): return r.get("default_unlocked") and not r.has("tbd") and r.id != node.look.pick)[0].id
	var press := func(button: int) -> void:
		var b := PackedByteArray()
		b.resize(6)
		b.encode_u16(0, 0x3B)
		b.encode_u32(2, button)
		node._datagram(tg(b), Actor.game_s())
	var hero_msgs := func() -> Array: return log.filter(func(e): return e[0] in [0x74, 0x72, 0x1C3, 0x1C0, 0x59] or (e[0] == 0x20 and e[1].decode_u32(2) == hero)).map(func(e): return e[0])
	var sizes := func() -> Array: return log.filter(func(e): return e[0] == 0xB0).map(func(e): return e[1].decode_u8(4))
	var bodies := func() -> Array: return t.get_tree().get_nodes_in_group("party").filter(func(a): return is_instance_valid(a) and not a.is_queued_for_deletion())
	var alone := func() -> bool: return hp.heroes(k).is_empty() and node.ally.stage == 0 and node.ally.actor == null and st.party.is_empty() and bodies.call().is_empty() \
		and hero_msgs.call().is_empty() and sizes.call() == [1] and node.drawn().filter(func(i): return not node.agents.values().any(func(e): return int(e.id) == i)) == [int(k.e.wire_agent)]
	var with_her := func() -> bool: return hp.heroes(k) == [pick] and node.ally.stage == 3 and node.ally.row == pick and node.ally.id == hero and st.party.map(func(r): return r.get("record")) == [node.ally.cfg.record] \
		and bodies.call() == [node.ally.actor] and node.party.size() == 1 and hero_msgs.call() == [0x74, 0x59, 0x20, 0x72, 0x1C3] and sizes.call()[-1] == 2
	if zone_at == 0:
		ok("0: she arrives in the city alone: heroes %s, seat stage %d, records %s, bodies %d, hero messages %s, size told %s" % [str(hp.heroes(k)), node.ally.stage, str(st.party), bodies.call().size(), str(hero_msgs.call()), str(sizes.call())], alone.call())
		press.call(int(c.base) + all.find(all.filter(func(r): return r.id == pick)[0]))
		while node.ally.stage < 3:
			await t.get_tree().create_timer(0.2).timeout
		await t.get_tree().create_timer(0.5).timeout
		ok("0: %s's Join: in the party at once (stage %d, messages %s, size told %s)" % [pick, node.ally.stage, str(hero_msgs.call()), str(sizes.call())], with_her.call() and sizes.call() == [1, 2])
	elif zone_at == 1:
		var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile)
		ok("1: the stage holds exactly the player and %s: heroes %s, seat stage %d agent %d, records %s, bodies %d, messages %s, size told %s; %d foes" % [pick, str(hp.heroes(k)), node.ally.stage, node.ally.id, str(st.party.map(func(r): return r.get("record"))), bodies.call().size(), str(hero_msgs.call()), str(sizes.call()), foes.size()],
			with_her.call() and t.get_tree().get_nodes_in_group("players").size() == 1 and not foes.is_empty())
	elif zone_at == 2:
		ok("2: back in the city she is still with her (stage %d, size told %s)" % [node.ally.stage, str(sizes.call())], with_her.call())
		var f0 := log.size()
		press.call(int(c.base) + hp.LEAVE + all.find(all.filter(func(r): return r.id == pick)[0]))
		await t.get_tree().create_timer(0.5).timeout
		ok("2: her Leave: nobody (heroes %s, seat stage %d, records %s, bodies %d, 0x1C4 and 0x21 sent %s, size told %s)" % [str(hp.heroes(k)), node.ally.stage, str(st.party), bodies.call().size(), str(log.slice(f0).filter(func(e): return e[0] in [0x1C4, 0x21]).map(func(e): return e[0])), str(sizes.call())],
			st.carry.get("heroes") == [] and node.ally.stage == 0 and st.party.is_empty() and bodies.call().is_empty() and log.slice(f0).filter(func(e): return e[0] in [0x1C4, 0x21]).map(func(e): return e[0]) == [0x1C4, 0x21] and sizes.call()[-1] == 1)
	else:
		var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile)
		ok("3: the stage holds the player alone: heroes %s, seat stage %d, records %s, bodies %d, hero messages %s, size told %s; %d foes" % [str(hp.heroes(k)), node.ally.stage, str(st.party), bodies.call().size(), str(hero_msgs.call()), str(sizes.call()), foes.size()],
			alone.call() and st.carry.get("heroes") == [] and t.get_tree().get_nodes_in_group("players").size() == 1 and not foes.is_empty())
	ok("%d: 0 dropped (%s)" % [zone_at, str(node.wire.dropped)], node.wire.dropped.is_empty() and k.is_ready)
	zone_at += 1
	if zone_at == PARTY_ROUTE.size():
		print("opengw demo: (test) %s" % ("PASS" if fails == 0 and zone_fails == 0 else "FAIL (%d)" % (fails + zone_fails)))
		return
	zone_fails += fails
	await go_on(t, stop, PARTY_ROUTE[zone_at])
	await t.get_tree().create_timer(3600.0).timeout  # the reload frees this node first; the next load's run goes on


func hench(t) -> void:
	## --demotest=hench (henchmen for hire, Step A): the bridge's hire (the dev verb's) for run gold, the price row's, in a seat of the act's party
	## size (map146: act 2, 4). The client hears the gold (0x140 [1, n] on OT's item stream, to the player) and each henchman as a body and its party row (0x1C0 to
	## the hirer, after its 0x20); a poor, unknown or full hire is refused and costs nothing. An act hop's new node starts them again from the
	## records (here: the same node forgetting them, then its _go); the run's end drops them (0x1C1, then 0x21) and their records.
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	Content.overrides["ally_model_wait_s"] = 1.0
	Content.overrides["ally_row_wait_s"] = 0.5
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	node.fake_ready()
	while node.ally.stage < 1:
		await t.get_tree().create_timer(0.05).timeout
	await t.get_tree().create_timer(0.5).timeout
	var k = lk(node)
	var st = k.e.state
	var gold := func() -> Array: return log.filter(func(e): return e[0] == 0x140).map(func(e): return [e[1].decode_u16(2), e[1].decode_u32(4)])
	ok("the run's gold goes to the client: 0x140 [1, %d] (%s)" % [st.gold, str(gold.call())], gold.call() == [[1, int(st.gold)]])
	var hired := func() -> Array: return st.party.filter(func(r): return String(r.record).begins_with("bridge_hench_"))
	var sizes := func() -> Array: return log.filter(func(e): return e[0] == 0xB0).map(func(e): return [e[1].decode_u16(2), e[1].decode_u8(4)])
	var b0: int = log.map(func(e): return e[0]).find(0xB0)
	var b1: int = log.map(func(e): return e[0]).find(0xB1)
	ok("the party's size reaches the client as live's 0xB0 [player, 1] then 0xB1 [player, player] (protocol notes), once (%s)" % str(sizes.call()),
		sizes.call() == [[k.to(), 1]] and b0 >= 0 and b1 > b0 and log.filter(func(e): return e[0] == 0xB1).size() == 1 and log[b1][1].decode_u16(2) == k.to() and log[b1][1].decode_u16(4) == k.to())
	st.gold = 59
	var poor: String = node.hire(k, 1, Actor.game_s())
	ok("59 gold buys no level-1 henchman (50 + 10): '%s'" % poor, poor.begins_with("Not enough gold") and hired.call().is_empty() and st.gold == 59)
	ok("no henchman of a profession the roster has no body for: '%s'" % node.hire(k, 4, Actor.game_s()), hired.call().is_empty() and node.party.size() == 1)
	st.gold = 200
	var two_full: String = node.hire(k, 1, Actor.game_s())
	ok("the price and the act's size are rows: hench_price 50 + 10, act_party act 2 lists map146 (2: cs/alone, author 11-30, the player and one hero)", PartyAI.party_size({"id": "map146"}) == 2 and int(Content.value("hench_price").per_level) == 10)
	ok("beside the hero no henchman fits a party of 2: '%s', no gold taken (%d)" % [two_full, st.gold], two_full == "The party is full (2 of 2)" and st.gold == 200 and hired.call().is_empty() and node.party.size() == 1)
	roomy()  # TEST ONLY from here: a zone of 4, for the hires
	var one: String = node.hire(k, 1, Actor.game_s())
	var two: String = node.hire(k, 2, Actor.game_s())
	var full: String = node.hire(k, 3, Actor.game_s())
	ok("in a zone of 4 (a test row) two hires ('%s', '%s'): 60 gold each, then the party is full (the player, the hero, two): '%s'" % [one, two, full],
		one == "" and two == "" and full == "The party is full (4 of 4)" and st.gold == 80 and hired.call().size() == 2 and node.party.size() == 3)
	ok("coop: the other players' seats count: one more beside you is full (%s)" % PartyAI.recruit({id = "x", record = "x", profession = 1, name = "x", bar = []}, {"id": "map146"}, st, 1),
		PartyAI.recruit({id = "x", record = "x", profession = 1, name = "x", bar = []}, {"id": "map146"}, st, 1).begins_with("The party is full"))
	await t.get_tree().create_timer(2.5).timeout
	var h1 = node.party[1]
	var h2 = node.party[2]
	var at := func(h: int, agent: int, off: int, from := 0) -> int:
		for i in range(from, log.size()):
			if log[i][0] == h and log[i][1].size() >= off + 2 and log[i][1].decode_u16(off) == agent:
				return i
		return -1
	var i20: int = at.call(0x20, h1.id, 2)
	var row: int = at.call(0x1C3, h1.id, 6)
	ok("henchman 1: a fresh agent %d (the foes' counter, not 90), its 0x20 then its party row 0x1C3 (%d > %d)" % [h1.id, row, i20], h1.id >= int(node.cfg.first_agent) and i20 >= 0 and row > i20 and h1.stage == 3)
	ok("its 0x1C3: a hero row, hero %d at level %d; no 0x1C0 for it" % [h1.hero_id, h1.actor.level], row >= 0 and h1.hero_id > 0 and log[row][1].decode_u8(8) == h1.hero_id and log[row][1].decode_u8(9) == h1.actor.level and not log.any(func(e): return e[0] == 0x1C0 and e[1].decode_u16(4) == h1.id))
	var worn: Array = node.party.map(func(x): return x.hero_id)
	ok("the party wears a client hero each, once (%s), the Mesmer hero's row is a mercenary slot (milestone)" % str(worn), worn.all(func(x): return x > 0) and worn.size() == worn.filter(func(x): return worn.count(x) == 1).size() and worn[0] >= 28 and worn[0] <= 35)
	ok("henchman 2's row too (%s), the gold now 80: %s" % [h2.id, str(gold.call())], at.call(0x1C3, h2.id, 6) >= 0 and gold.call()[-1] == [1, 80])
	ok("each row moves the size: the hero's, then the hires' (%s)" % str(sizes.call()), sizes.call().map(func(x): return x[1]).slice(-1) == [4] and sizes.call().all(func(x): return x[0] == k.to()))
	ok("both in the engine's party, henchmen (fixed bars), beside the hero", [h1, h2].all(func(x): return is_instance_valid(x.actor) and x.actor.is_in_group("party") and x.actor.get_node("PartyAI").kind == "henchman"))
	var ids := [h1.id, h2.id]
	for x in [h1, h2]:  # they climbed (hired at a higher level): the act's start puts them back at 1 with the player
		Heroes.set_hero_level(x.actor, 3, int(Content.data("progression").levels[3].total_xp), st.party)
	node.party.resize(1)  # an act hop: the new node knows only its hero; the records and the carried bodies stay
	k.is_ready = false
	node._go(k, Actor.game_s())
	await t.get_tree().create_timer(2.5).timeout
	ok("an act hop keeps them: both start again from the records, new ids, new rows (%s)" % str(node.party.map(func(x): return x.id)),
		node.party.size() == 3 and hired.call().size() == 2 and node.party.slice(1).all(func(x): return x.stage == 3 and not x.id in ids and at.call(0x1C3, x.id, 6) >= 0))
	ok("every act starts at level 1: the carried henchmen (3 before the hop) are 1 again, in the engine and in their new 0x1C3 (%s)" % str(node.party.slice(1).map(func(x): return x.actor.level)),
		node.party.slice(1).all(func(x): return x.actor.level == int(node.cfg.start_level) and at.call(0x1C3, x.id, 6) >= 0 and log[at.call(0x1C3, x.id, 6)][1].decode_u8(9) == int(node.cfg.start_level)))
	ids = node.party.slice(1).map(func(x): return x.id)
	var bodies: Array = node.party.slice(1).map(func(x): return x.actor)
	var from := log.size()
	node._next_loop(Actor.game_s())
	await t.get_tree().create_timer(0.2).timeout
	await t.get_tree().create_timer(1.0).timeout
	ok("a kick moves it back: the size is 2 (the player, the hero) and no second 0xB1 (%s)" % str(sizes.call().slice(-2)), sizes.call().map(func(x): return x[1]).slice(-1) == [2] and log.filter(func(e): return e[0] == 0xB1).size() == 1)
	ok("the run's end drops them: a hero row's 0x1C4 then 0x21 for each, records gone, bodies gone, the hero stays",
		ids.all(func(a): return at.call(0x1C4, a, 6, from) >= 0 and at.call(0x21, a, 2, from) > at.call(0x1C4, a, 6, from)) and hired.call().is_empty()
		and node.party.size() == 1 and bodies.all(func(b): return not is_instance_valid(b)) and is_instance_valid(node.ally.actor))
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func herocast(t) -> void:
	## --demotest=herocast (milestone): a hero's cast is closed on her owner's panel by the player's own cast path (cast.gd takes the bar subject): her 0xE4 is followed by her 0xE3, 0xE5 and
	## 0xE6, each once, to the owner. Without them the client keeps the slot "activating" and the icon pulses (the cp2 play: 6 x 0xE4 for agent 90 and nothing after).
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	Content.overrides["ally_model_wait_s"] = 1.0
	Content.overrides["ally_row_wait_s"] = 0.5
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	node.fake_ready()
	while node.ally.stage < 3:
		await t.get_tree().create_timer(0.05).timeout
	await t.get_tree().create_timer(0.5).timeout
	var k = lk(node)
	var hero := int(node.ally.id)
	var ai = node.ally.actor.get_node("PartyAI")
	var skill := 0
	var q := log.size()
	for id in ai.skills.bar:
		if int(id) > 0 and ai.skills.ready_to(int(id)) and ai.skills.use(int(id), k.e.agent):
			skill = int(id)
			break
	var waited := 0.0
	while not node.ally.owed.has(skill) and waited < 6.0:  # her cast starts when she has walked into range
		await t.get_tree().create_timer(0.05).timeout
		waited += 0.05
	ai.skills._recharge[skill] = 1.5  # the test fixes the recharge so the 0xE5 is seen and the 0xE6 comes inside the row
	await t.get_tree().create_timer(4.0).timeout
	var seq: Array = log.slice(q).filter(func(e): return e[0] in [0xE4, 0xE3, 0xE5, 0xE6] and e[1].decode_u32(2) == hero and e[1].decode_u32(6) == skill).map(func(e): return e[0])
	var to_owner: bool = log.slice(q).filter(func(e): return e[0] in [0xE3, 0xE5, 0xE6] and e[1].decode_u32(2) == hero).all(func(e): return e[1].decode_u16(e[1].size() - 6) == k.to())
	ok("her skill %d was used" % skill, skill > 0)
	ok("one 0xE4, then 0xE3, 0xE5 and 0xE6 once each, none left open (%s)" % str(seq), seq.count(0xE4) == 1 and seq.count(0xE3) == 1 and seq.count(0xE5) == 1 and seq.count(0xE6) == 1 and seq.find(0xE4) < seq.find(0xE3) and seq.find(0xE5) < seq.find(0xE6) and seq.find(0xE3) < seq.find(0xE6))
	ok("the close goes to her owner alone", to_owner)


func herobar(t) -> void:
	## --demotest=herobar (milestone): a hero row's panel gets her bar, energy and regen by the player's own functions (bridge sync_bar, tell_energy), keyed by her agent and sent to the
	## player who owns her: one 0xDA (the client makes a skillbar only by it; read-hero-skillbar) with her bar after her 0x20 and before any 0xD9, 0x9F 41 and 0xA2 43; no 0xDC (her skills teach the account nothing); a swap on her bar is one 0xD9. The player's own
	## bar sends nothing new.
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	Content.overrides["ally_model_wait_s"] = 1.0
	Content.overrides["ally_row_wait_s"] = 0.5
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	node.fake_ready()
	while node.ally.stage < 3:
		await t.get_tree().create_timer(0.05).timeout
	await t.get_tree().create_timer(0.5).timeout
	var k = lk(node)
	var hero := int(node.ally.id)
	var to := func(e: Array) -> int: return e[1].decode_u16(e[1].size() - 6)
	var of := func(h: int, agent: int, off := 2) -> Array: return log.filter(func(e): return e[0] == h and e[1].decode_u32(off) == agent)
	var bar: Array = node.ally.actor.get_node("PartyAI").skills.bar
	var want := []
	for i in mini(bar.size(), 8):
		if int(bar[i]) != 0:
			want.append([i, int(bar[i])])
	var da: Array = of.call(0xDA, hero)
	var padded: Array = range(8).map(func(i): return int(bar[i]) if i < bar.size() else 0)
	var da_skills: Array = da.map(func(e): return range(8).map(func(i): return int(e[1].decode_u32(10 + 4 * i))))
	ok("her skillbar is made once: one 0xDA [her agent, 8, her bar, 8, masks 0, 1] (%s)" % str(da_skills), want.size() > 0 and da.size() == 1 and da_skills[0] == padded and da[0][1].decode_u32(6) == 8 and da[0][1].decode_u32(42) == 8 and da[0][1].decode_u8(78) == 1)
	var i20: int = log.map(func(e): return e[0] == 0x20 and e[1].decode_u32(2) == hero).find(true)
	var iDA: int = log.find(da[0]) if not da.is_empty() else -1
	var firsts: Array = log.map(func(e): return e[0] == 0xD9 and e[1].decode_u32(2) == hero)
	ok("after her 0x20 and before any 0xD9 of hers (0x20 at %d, 0xDA at %d, first 0xD9 at %d)" % [i20, iDA, firsts.find(true)], i20 >= 0 and iDA > i20 and (not firsts.has(true) or firsts.find(true) > iDA))
	var mo: Array = of.call(0x9C, hero)
	var iMo: int = log.find(mo[0]) if not mo.is_empty() else -1
	ok("her morale: one 0x9C [her agent, 100] after her 0xDA (%d at %d)" % [mo.size(), iMo], mo.size() == 1 and mo[0][1].decode_u32(6) == 100 and iMo > iDA)
	var me: Array = log.filter(func(e): return e[0] == 0x9F and e[1].decode_u32(2) == 41 and e[1].decode_u32(6) == hero)
	ok("her max energy: a 0x9F 41 after her 0xDA, equal to her body's (%s)" % str(me.map(func(e): return e[1].decode_u32(10))), not me.is_empty() and log.find(me[0]) > iDA and int(me[-1][1].decode_u32(10)) == int(node.ally.actor.max_energy) and int(node.ally.actor.max_energy) > 0)
	var d9: Array = of.call(0xD9, hero)
	ok("no 0xD9 at the load: the 0xDA carried her bar (%d)" % d9.size(), d9.is_empty())
	d9 = da
	ok("to the owner alone (%s, owner %d)" % [str(d9.map(to)), k.to()], d9.all(func(e): return to.call(e) == k.to()))
	var en: Array = log.filter(func(e): return e[0] == 0x9F and e[1].decode_u32(2) == 41 and e[1].decode_u32(6) == hero)
	var rg: Array = log.filter(func(e): return e[0] == 0xA2 and e[1].decode_u32(2) == 43 and e[1].decode_u32(6) == hero)
	ok("her max energy %d (0x9F 41) and regen %.4f (0xA2 43), once each, to the owner" % [int(node.ally.actor.max_energy), node._regen(node.ally.actor)], en.size() == 1 and rg.size() == 1 and int(en[0][1].decode_u32(10)) == int(node.ally.actor.max_energy) and absf(rg[0][1].decode_float(10) - node._regen(node.ally.actor)) < 0.0001 and to.call(en[0]) == k.to() and to.call(rg[0]) == k.to())
	ok("no 0xDC for her skills (the account learns nothing)", log.filter(func(e): return e[0] == 0xDC).is_empty())
	var pid := int(k.e.wire_agent)
	ok("the player's own bar sends nothing new (%d 0xD9, %d 0xDA, %d 0x9F 41 for agent %d)" % [of.call(0xD9, pid).size(), of.call(0xDA, pid).size(), log.filter(func(e): return e[0] == 0x9F and e[1].decode_u32(2) == 41 and e[1].decode_u32(6) == pid).size(), pid],
		of.call(0xD9, pid).is_empty() and of.call(0xDA, pid).is_empty() and log.filter(func(e): return e[0] == 0x9F and e[1].decode_u32(2) == 41 and e[1].decode_u32(6) == pid).size() <= 1)
	var mark := log.size()
	var ai = node.ally.actor.get_node("PartyAI")
	var other := int(bar[0])
	while ai.skills.bar.size() < 8:
		ai.skills.bar.append(0)
	ai.skills.bar[7] = other
	await t.get_tree().create_timer(0.5).timeout
	var swap: Array = log.slice(mark).filter(func(e): return e[0] == 0xD9)
	swap = swap.filter(func(e): return e[1].decode_u16(7) != 0)  # the test padded her bar to 8 slots: the empty ones are told too
	ok("a swap on slot 8 is one 0xD9 [her agent, 7, %d, 0] (%s)" % [other, str(swap.map(func(e): return [e[1].decode_u32(2), e[1].decode_u8(6), e[1].decode_u16(7)]))], swap.size() == 1 and swap[0][1].decode_u32(2) == hero and swap[0][1].decode_u8(6) == 7 and swap[0][1].decode_u16(7) == other)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func party8(t) -> void:
	## --demotest=party8 (milestone step 3): the party list is the act row's party_size, up to 8, through the one hire/recruit path. A TEST ONLY act_party row sizes map146 at 8
	## (the shipped row is 4): the hires fill it (the player counts), the next is refused; every member is its own agent, player, npc and worn items, has its party row and
	## moves the size on the wire (0xB0 up to 8); nothing is dropped.
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	Content.overrides["ally_model_wait_s"] = 1.0
	Content.overrides["ally_row_wait_s"] = 0.5
	Content.overrides["act_party"] = [{"id": "act2", "party_size": 8, "maps": ["map146"], "source": "test only"}]
	var log := []
	node.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	node.fake_ready()
	while node.ally.stage < 1:
		await t.get_tree().create_timer(0.05).timeout
	var k = lk(node)
	k.e.state.gold = 1000
	ok("the test row sizes map146 at 8", PartyAI.party_size({"id": "map146"}) == 8)
	var why := []
	for pr in [1, 2, 3, 6, 1, 2]:
		why.append(node.hire(k, pr, Actor.game_s()))
	var full: String = node.hire(k, 3, Actor.game_s())
	ok("six hires fill 8 with the player and the hero (%s), the next is refused: '%s'" % [str(why), full], why.all(func(w): return w == "") and full == "The party is full (8 of 8)")
	await t.get_tree().create_timer(3.0).timeout
	ok("every member is up with its party row (%s)" % str(node.party.map(func(x): return x.stage)), node.party.size() == 7 and node.party.all(func(x): return x.stage == 3))
	var uniq := func(a: Array) -> bool: return a.size() == a.filter(func(x): return a.count(x) == 1).size()
	ok("each is its own agent, player and npc", uniq.call(node.party.map(func(x): return x.id)) and uniq.call(node.party.map(func(x): return int(x.cfg.player))) and uniq.call(node.party.map(func(x): return int(x.cfg.npc))))
	var wearing: Array = node.party.map(func(x): return x.hero_id).filter(func(x): return x > 0)
	ok("the hero rows wear distinct client heroes (%s)" % str(wearing), wearing.size() >= 2 and uniq.call(wearing))
	var items := log.filter(func(e): return e[0] == 0x161).map(func(e): return e[1].decode_u32(2))
	ok("no worn item id is sent twice (%d)" % items.size(), uniq.call(items))
	var sizes := log.filter(func(e): return e[0] == 0xB0).map(func(e): return e[1].decode_u8(4))
	ok("the size on the wire reaches 8 (%s)" % str(sizes), sizes.size() > 0 and sizes[-1] == 8)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func heroai_table(t) -> void:
	## --demotest=heroaitable (milestone): HeroAI's own per-skill table (custom_skill_src, read in its format) loads whole: every block read, every skill name found in the user's text, the fields as the source says.
	var T = preload("res://heroai_table.gd")
	var tb: Dictionary = T.load_all()
	ok("the table reads %d skills of its 1362 blocks; %d names are not readable in this text (%s ...), their blocks are left out" % [tb.size(), T.unresolved().size(), str(T.unresolved().slice(0, 3))], tb.size() >= 1100 and tb.size() + T.unresolved().size() >= 1358 - 20)
	var seen := {}
	for id in tb:
		seen[tb[id].Nature] = true
	ok("natures and targets are enum values the loop knows (%d natures)" % seen.size(), seen.size() >= 8 and tb.values().all(func(s): return s.TargetAllegiance >= 0 and s.Nature >= 0 and s.SkillType >= 1))
	var any_hp = tb.values().filter(func(s): return s.Conditions.LessLife > 0.0)
	ok("conditions carry their numbers (%d with LessLife)" % any_hp.size(), any_hp.size() > 80 and tb.values().all(func(s): return s.Conditions.has("EnemiesInRange") and s.Conditions.IsAlive is bool))


func heroai_loop(t) -> void:
	## --demotest=heroailoop (milestone, modules foes, heroes): HeroAI's loop as ported (heroai.gd), on one Monk hero and one foe: the band order, a cast condition with a number, the one change from the
	## source (HasCondition is tested), the interrupt test's margin and reach, and Avoid Combat.
	var m = t.m
	var H = preload("res://heroai.gd")
	await t.get_tree().create_timer(1.0).timeout
	var p = m._player
	for a in t.get_tree().get_nodes_in_group("actors"):
		if a.hostile:
			a.process_mode = Node.PROCESS_MODE_DISABLED
			a.visible = false
	var hs: Array = PartyAI.respawn(m, p, [Heroes.hero({id = "gen_hero_3", profession = 3}, 10)])
	var f = GenFoes.foe(5, "")
	m.add_child(f)
	f.global_position = p.global_position + Vector3(3.0, 0.0, 0.0)
	f.add_child(preload("res://modules/foes/foe_ai.gd").new(f, [194]))
	await t.get_tree().physics_frame
	f.process_mode = Node.PROCESS_MODE_DISABLED
	var ai = hs[0].get_node("PartyAI")
	ai.set_physics_process(false)
	var tb: Dictionary = preload("res://heroai_table.gd").load_all()
	var pick := func(pred: Callable) -> int:
		var ids: Array = tb.keys().filter(func(i): return pred.call(tb[i]) and not SkillUser.skill(int(i)).is_empty())
		ids.sort()
		return int(ids[0]) if not ids.is_empty() else 0
	var intr: int = pick.call(func(d): return d.Nature == 10 and d.Conditions.IsCasting and d.SkillType == 5 and d.Conditions.RequireWeapon == "")
	var cl: int = pick.call(func(d): return d.Nature == 4 and d.Conditions.HasCondition and d.TargetAllegiance == 5)
	ok("the table gives an interrupt spell (%d) and a condition cleanse on an ally (%d)" % [intr, cl], intr > 0 and cl > 0)
	ai.skills.bar = [194, 281, intr]
	ok("PrioritizeSkills: the bar [offensive, heal, interrupt] is tried interrupt, heal, offensive (%s)" % str(H.order(ai)), H.order(ai) == [intr, 281, 194])
	ai.skills.bar = [281]
	ai.skills.energy = ai.skills.energy_max()
	p.health = p.max_health
	hs[0].health = hs[0].max_health
	var full: Array = H.find_castable(ai)
	p.health = int(p.max_health * 0.5)
	var hurt: Array = H.find_castable(ai)
	ok("LessLife 0.8: the heal waits at full health and goes on the hurt one (full %s, at half %s on the player %s)" % [str(full[0]), str(hurt[0]), str(hurt[1] == p)], full[0] == 0 and hurt[0] == 281 and hurt[1] == p)
	p.health = int(p.max_health * 0.85)
	var above: Array = H.find_castable(ai)
	p.health = int(p.max_health * 0.75)
	var below: Array = H.find_castable(ai)
	ok("LessLife 0.8, not the old flat 0.6: the heal waits at 85%% and goes on at 75%% (at 85%% %s, at 75%% %s)" % [str(above[0]), str(below[0])], above[0] == 0 and below[0] == 281)
	p.health = p.max_health
	var clean: bool = H.cast_conditions(ai, cl, p, H.data(cl))
	p.effects.conditions["bleeding"] = 5.0
	var bled: bool = H.cast_conditions(ai, cl, p, H.data(cl))
	p.effects.conditions.erase("bleeding")
	ok("HasCondition (the one change from the source): the cleanse is refused on a clean ally, met on a bleeding one (%s, %s)" % [clean, bled], not clean and bled)
	var fsu = f.get_node("Skills")
	var need: float = float(SkillUser.skill(intr).get("activation_time", 0.0)) * hs[0].effects.cast_mult()
	fsu._cast = {id = 194, target = p, left = need + 0.5}
	var in_time: bool = H.interrupt_ok(ai, intr, f)
	fsu._cast.left = need + 0.01
	var late: bool = H.interrupt_ok(ai, intr, f)
	fsu._cast.left = need + 0.06
	var edge: bool = H.interrupt_ok(ai, intr, f)
	fsu._cast.left = need + 0.5
	var at: Vector3 = f.global_position
	f.global_position = hs[0].global_position + Vector3(Game.to_world(3000.0, 0.0, 0.0).x, 0.0, 0.0)
	var far: bool = H.interrupt_ok(ai, intr, f)
	f.global_position = at
	fsu._cast = {}
	var idle: bool = H.interrupt_ok(ai, intr, f)
	ok("is_interrupt_feasible (ours needs %.2f s): 0.5 s to spare %s; 0.01 s to spare (under the 0.05 s margin) %s; 0.06 s to spare (over it) %s; out of spellcast range %s; not casting %s" % [need, in_time, late, edge, far, idle], in_time and not late and edge and not far and not idle)
	var seen: int = H.enemies(ai, 5000.0).size()
	ai.mode = "avoid"
	var avoided: int = H.enemies(ai, 5000.0).size()
	ai.mode = "guard"
	ok("Avoid Combat: the hero has no enemies (guard %d, avoid %d)" % [seen, avoided], seen == 1 and avoided == 0)


func hero_per_run(t) -> void:
	## --demotest=heroperrun (--zone=map148, modules heroes, bridge; spec, GUESSES "A hero's outpost edit"): her bar draws on the run's skills menu (the player's
	## learned) and her record keeps it; a new run takes back what it unlearns, from her bar as from the player's kit_bar. A skill the run start keeps stays on hers.
	var node = t.m.get_node("Bridge")
	var log := []
	node.listen(false)
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var p = t.m._player
	var her = node.ally
	var hb: Callable = func() -> Array: return her.bar_body().bar.duplicate() if her != null and is_instance_valid(her.actor) else []
	var rb: Callable = func() -> Array: return her.record().get("bar", []).duplicate() if her != null and is_instance_valid(her.actor) else []
	var hp := int(her.actor.get_meta("profession", 0))
	var hers: Array = Content.profession_skills(hp).map(func(i): return int(i)).filter(func(i): return not Content.elite(i) and not her.bar_body().bar.has(i) and not Game.me.learned.has(i))
	var run := int(hers[0])  # learned this run only: the menu's
	var kept := int(hers[1])  # learned, and kept by a run start (kit_learned)
	Game.me.learned.append(run)
	Game.me.learned.append(kept)
	p.kit_learned.append(kept)
	node._datagram(tg(dg(0x5C, [["u", int(her.id)], ["u", 0], ["u", run], ["u", 0]])), Actor.game_s())
	node._datagram(tg(dg(0x5C, [["u", int(her.id)], ["u", 1], ["u", kept], ["u", 0]])), Actor.game_s())
	await t.get_tree().create_timer(0.6).timeout
	ok("148: her slots 1, 2 take a skill of the run's menu (%d) and a kept one (%d): bar %s, record %s" % [run, kept, str(hb.call()), str(rb.call())],
		hb.call().slice(0, 2) == [run, kept] and rb.call().slice(0, 2) == [run, kept])
	var mark := log.size()
	node._next_loop(Actor.game_s(), false)
	await t.get_tree().create_timer(2.0).timeout
	var d9: Array = log.slice(mark).filter(func(e): return e[0] == 0xD9 and e[1].decode_u32(2) == int(her.id) and e[1].decode_u8(6) == 0)
	ok("a new run: %d leaves her bar (%s) and her record (%s), %d stays; the client hears slot 1 empty (%d 0xD9)" % [run, str(hb.call()), str(rb.call()), kept, d9.size()],
		not Game.me.learned.has(run) and hb.call().slice(0, 2) == [0, kept] and rb.call().slice(0, 2) == [0, kept] and d9.size() >= 1 and d9[-1][1].decode_u16(7) == 0)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func heropick(t) -> void:
	## --demotest=heropick (--zone=map148; g4, hero_pick.gd; cs/city: the one hero npc and its Take / Leave list became a npc per hero, each with its own
	## Join / Leave box, so the buttons here are a hero's own; cityheroes has the npcs' rows): each default hero stands in the outpost,
	## at most two heroes (in a zone of 4, a test row: roomy); a Join, then a third refused, a Leave of the hero seat: the carry is the party, there and at the next load (the seat's row, the rest joined
	## with their own appearance), and the four g4 rows are playable (a profession, an appearance, a bar; no tbd), and (g5) wear their captured npc bodies.
	roomy()
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready(1)
	while br.ally.stage < 1:
		await t.get_tree().create_timer(0.05).timeout
	var k = lk(br)
	var st = k.e.state
	var hp = br.get("hero_pick")
	ok("cs/city: each default hero stands in %s as its own npc (%s)" % [Game.zone, str(hp.stand.values().map(func(x): return x.row) if hp else null)], hp != null and hp.stand.size() == 6)
	if hp == null:
		return
	var pl = k.e.agent
	var base := int(br.cfg.hero_pick.base)
	var send := func(h: int, v: int, size: int) -> void:
		var b := PackedByteArray()
		b.resize(size)
		b.encode_u16(0, h)
		b.encode_u32(2, v)
		br._datagram(tg(b), Actor.game_s())
	var buttons := func(from: int) -> Array: return log.slice(from).filter(func(e): return e[0] == 0x7E).map(func(e): return e[1].decode_u32(e[1].size() - 14))
	var all: Array = br.look.roster.heroes.map(func(r): return r.id)
	var ix := func(id: String) -> int: return all.find(id)  # a hero's buttons (cs/city): base + its roster place joins, + hp.LEAVE leaves
	var talk := func(id: String) -> void:  # the player beside that hero's npc, then the client's interact on it
		var a: int = hp.stand.keys().filter(func(x): return hp.stand[x].row == id)[0]
		var w: Vector3 = Game.to_world(hp.stand[a].at.x, hp.stand[a].at.y, 0.0)
		w.y = pl.global_position.y
		pl.global_position = w
		send.call(0x39, a, 7)
	var close := int(br.cfg.hub.close.id)
	var f0 := log.size()
	talk.call("hero_47")
	await t.get_tree().create_timer(0.3).timeout
	ok("hero_47's box: its Join and Close (%s)" % str(buttons.call(f0)), buttons.call(f0) == [base + ix.call("hero_47"), close])
	f0 = log.size()
	send.call(0x3B, base + ix.call("hero_47"), 6)
	ok("Join hero_47: the carry is the seat's hero then hers (%s); the box again: her Leave (%s)" % [str(st.carry.get("heroes")), str(buttons.call(f0))],
		st.carry.get("heroes") == [br.ally.default_row(), "hero_47"] and buttons.call(f0) == [base + hp.LEAVE + ix.call("hero_47"), close])
	f0 = log.size()
	talk.call("hero_49")
	send.call(0x3B, base + ix.call("hero_49"), 6)
	ok("a third hero is refused (2 at most): %s, her box has Close alone (%s)" % [str(st.carry.get("heroes")), str(buttons.call(f0))], st.carry.get("heroes").size() == 2 and buttons.call(f0) == [close, close])
	send.call(0x3B, base + hp.LEAVE + ix.call(br.ally.default_row()), 6)
	send.call(0x3B, base + ix.call("hero_49"), 6)
	ok("Leave the hero seat's, Join hero_49: %s, the seat's record is gone (the load makes hers)" % str(st.carry.get("heroes")),
		st.carry.get("heroes") == ["hero_47", "hero_49"] and st.party.filter(func(r): return r.get("record") == br.ally.cfg.record).is_empty())
	ok("the hero seat is hero_47's now (%s, started as %s), as the next load makes it" % [hp.seat(k), br.ally.row], hp.seat(k) == "hero_47" and br.ally.row == "hero_47" and br.ally.stage >= 1)
	await t.get_tree().create_timer(0.5).timeout
	var m = br.party[-1]
	ok("hero_49 is a member past the seat from its Join on: %s, record %s, appearance %s, stage %d" % [m.rec.get("id"), m.rec.get("record"), m._hero()[1].id, m.stage],
		br.party.size() == 2 and m.rec.get("id") == "hero_49" and m.rec.get("record") == hp.PICKED + "hero_49" and m._hero()[1].id == "elementalist_f" and m.stage >= 1)
	var g4: Array = br.look.roster.heroes.filter(func(r): return r.id in ["hero_46", "hero_47", "hero_48", "hero_49"])
	ok("the four g4 rows are playable: professions %s, each an appearance and a bar, no tbd" % str(g4.map(func(r): return r.get("profession"))),
		g4.map(func(r): return int(r.get("profession"))) == [4, 2, 3, 6] and g4.all(func(r): return not r.has("tbd") and r.has("appearance") and r.get("bar") is Array))
	var bodies: Array = g4.map(func(r): return [int(r.get("body", {}).get("file", 0))] + r.get("body", {}).get("files", []).map(func(f): return int(f)))
	ok("g5: the four wear their captured npc bodies (preforged npc 1925, 2174, 1506, 1504), file and files %s" % str(bodies),
		bodies == [[116225, 129922], [16049, 129978], [116227, 129991], [116225, 129983]] and g4.all(func(r): return int(r.body.flags) == 524 and not r.has("portrait_file")))
	ok("g6: hero_46..49 all carry Resurrection Signet (2): %s" % str(g4.map(func(r): return r.bar)), g4.all(func(r): return r.bar.map(func(x): return int(x)).has(2)))
	br.Heroes.set_hero_level(m.actor, 5, 10000, st.party)
	br._kit(k, Actor.game_s())
	ok("g6: _kit resets picked hero #2 back to start_level (%d)" % int(m.actor.level), m.is_hero() and int(m.actor.level) == int(br.cfg.start_level))
	st.acts_won = ["act2"]
	ok("g9: clearing act2 unlocks hero_22 in hero_pick (%s)" % str(hp._rows(k).map(func(r): return r.id)), hp._rows(k).any(func(r): return r.id == "hero_22"))
	st.acts_won = []
	st.carry.merge(k.e.agent.carry(), true)
	ok("g10: portal carry.merge keeps picked heroes (%s)" % str(st.carry.get("heroes")), st.carry.get("heroes") == ["hero_47", "hero_49"])
	var kd_at := log.size()
	m.actor.effects.knock_down(2.0)
	br.effects_poll(Actor.game_s())
	var kd_pkts: Array = log.slice(kd_at).filter(func(e): return e[0] == 0xA2 and e[1].decode_u32(2) == 63 and e[1].decode_u32(6) == int(m.id))
	ok("g10: knockdown sends 0xA2 [63, agent, duration] (%d packet(s))" % kd_pkts.size(), kd_pkts.size() == 1 and kd_pkts[0][1].decode_float(10) > 0.0)
	var fx_at := log.size()
	m.actor.effects.add_condition("bleeding", 5.0)
	br.effects_poll(Actor.game_s())
	var f0_pkts: Array = log.slice(fx_at).filter(func(e): return e[0] == 0xF0 and e[1].decode_u32(2) == int(m.id))
	var r44_pkts: Array = log.slice(fx_at).filter(func(e): return e[0] == 0xA2 and e[1].decode_u32(2) == 44 and e[1].decode_u32(6) == int(m.id))
	ok("g11: bleeding updates 0xF0 flags (0x%X) and 0xA2 [44] health regen pips" % (f0_pkts[-1][1].decode_u32(6) if f0_pkts else 0),
		not f0_pkts.is_empty() and (f0_pkts[-1][1].decode_u32(6) & 0x0003) == 0x0003 and not r44_pkts.is_empty() and r44_pkts[-1][1].decode_float(10) < 0.0)
	ok("no --hero-names here: a name is the id's (name_of '%s')" % br.look.name_of("hero_46"), br.look.name_of("hero_46") == "")
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())
