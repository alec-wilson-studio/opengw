extends RefCounted
## Warp, waves, zone, stagehop and bosszone tests, split from demo_test.gd and delegated via demo_test.gd:run().

const Game := preload("res://game.gd")
const Actor := preload("res://actor.gd")
const Content := preload("res://content.gd")
const GenFoes := preload("res://modules/foes/gen_foes.gd")
const Players := preload("res://players.gd")

const ZONE_ROUTE := ["map146", "map162", "map146", "map148", "map146"]
static var zone_order := PackedByteArray()  # zone: the last 0x1A6: its sender is gone by the next load
const STAGE_ROUTE := ["map146", "map162"]
static var stage_ally_lvl := 1
static var stage_bar := []  # stagehop: the bar the player left 146 with
static var stage_seed := 0
static var stage_slot := -1
static var stage_hp := 0
static var stage_xp := 0
static var stage_lvl := 0
const OUTPOST_ROUTE := ["map146", "map163", "map160"]
static var outpost_seed := 0
static var outpost_gold := 0
static var outpost_order := PackedByteArray()  # spec: the 0x1A6 that left 146 by the Reaper's Onward (no portal from 146 into 163)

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


func _no_res(node) -> Array:
	return host._no_res(node)


func _res_back(saved: Array) -> void:
	host._res_back(saved)


func clear(t, sink := func(_h: int, _b: PackedByteArray) -> void: pass) -> bool:
	return await host.clear(t, sink)


func go_on(t, stop: String, next: String) -> void:
	await host.go_on(t, stop, next)


func take_owed(t, node) -> float:
	return await host.take_owed(t, node)


func waves(t) -> void:
	## WV-1 (--mods=foes,bridge,waves): map 146's groups are drawn from the budget. The draw alone (budget never passed, a seed repeats and
	## another differs, an empty table gives nothing), then the groups the run placed (the draw's, the boss group last and farthest, inside
	## the box, every agent sent, 0 dropped), then a whole run cleared over the fake wire.
	var p = t.m._player
	var mid := int(t.m._maps[t.m._zone_id].ref_map_id)  # the zone the row loads: 146, or 162 (the second zone)
	var node = t.m.get_node("Bridge")
	node.listen(false)
	node.wire.sink = func(_h: int, _b: PackedByteArray) -> void: pass
	var log := []  # [header, bytes]
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	node.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var tab: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/alforged/waves_%d.json" % mid))
	var budget := int(GenFoes.demo().waves.budget[str(mid)])
	var worst := 0
	var repeats := true
	var seeds := {}
	for sd in 200:
		var a := GenFoes.wave_draw(mid, sd, true)
		worst = maxi(worst, a.reduce(func(c, r): return c + int(r.cost), 0))
		repeats = repeats and str(a) == str(GenFoes.wave_draw(mid, sd, true))
		seeds[str(a)] = true
	ok("the budget is never passed: worst cost %d x boss_divisor %d <= budget %d, 200 seeds" % [worst, int(tab.boss_divisor), budget], worst * int(tab.boss_divisor) <= budget and worst > 0)
	ok("a seed draws the same waves again, and other seeds draw others (%d different in 200)" % seeds.size(), repeats and seeds.size() > 20)
	var live_cap := int(GenFoes.demo().waves.live_cap)  # rev's battle measure: the most live foes the engine keeps at real time
	var most := 0
	for sd in 200:
		var dr := GenFoes.wave_draw(mid, sd, true).slice(0, int(GenFoes.demo().waves.groups[str(mid)]))
		most = maxi(most, dr.reduce(func(c, r): return c + int(r.count), 0) + int(GenFoes.demo().boss_group_size.get(str(mid), GenFoes.demo().group_size[str(mid)])[1]))
	ok("the most foes alive at once in 200 seeds (%d, the boss group's escort included) stays at or under the cap %d" % [most, live_cap], most <= live_cap)
	ok("an empty table gives no waves", GenFoes.wave_draw(mid, 7, true, {"pick_cap": 48, "boss_divisor": 2, "rows": []}).is_empty())
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p)
	var start := Game.to_ref(p.global_position)
	var groups := []
	for a in foes:
		if a.group.is_empty() or a.group[0] == a:
			groups.append(a.group if a.group else [a])
	var bossg: Array = groups.filter(func(g): return g.any(func(a): return a.has_meta("boss")))
	var drawn := GenFoes.wave_draw(mid, Game.rng.seed, true)
	var sizes: Array = groups.filter(func(g): return not g in bossg).map(func(g): return g.size())
	sizes.sort()
	var spots := int(GenFoes.demo().waves.groups[str(mid)])  # the wave groups the row allows; the draw's first rows fill them
	var want: Array = drawn.slice(0, spots).map(func(r): return int(r.count))
	want.sort()
	ok("the groups are the draw's (seed %d): sizes %s, the draw %s, boss groups %d" % [Game.rng.seed, str(sizes), str(want), bossg.size()], sizes == want and bossg.size() == 1)
	ok("the placed wave groups number the draw's rows or the spots, whichever is fewer (%d of %d rows, %d allowed)" % [sizes.size(), drawn.size(), spots], sizes.size() == mini(drawn.size(), spots))
	var brow: Dictionary = GenFoes.demo().boss[str(mid)]  # BS-1: one of the row's spots farthest groups, one of its creatures (the region's bosses, own skills), drawn per run
	var bfoe = bossg[0].filter(func(a): return a.has_meta("boss"))[0] if bossg else null
	var rank: int = groups.filter(func(g): return Game.to_ref(g[0].global_position).distance_to(start) > Game.to_ref(bossg[0][0].global_position).distance_to(start) + 1.0).size() if bossg else 99
	var at := Vector2(float(brow.at[0]), float(brow.at[1])) if brow.has("at") else Vector2.INF  # GG: a pinned boss stands nearer its at than any other group
	var nearer: int = groups.filter(func(g): return bossg and Game.to_ref(g[0].global_position).distance_to(at) < Game.to_ref(bossg[0][0].global_position).distance_to(at) - 1.0).size() if brow.has("at") else 0
	ok("the boss group is among the row's %d farthest spots (%d farther), or nearest its pin (%d nearer), its boss creature %d one of %s with that creature's skills %s" % [int(brow.spots), rank, nearer, int(bfoe.get_meta("creature", -1)) if bfoe else -1, str(brow.creatures), str(bfoe.bar) if bfoe else "-"],
		(nearer == 0 and bossg.size() == 1 if brow.has("at") else rank < int(brow.spots)) and bfoe != null and int(bfoe.get_meta("creature", -1)) in brow.creatures.map(func(x): return int(x))
		and Array(bfoe.bar).filter(func(x): return int(x) > 0).all(func(x): return int(x) in (GenFoes.creatures().monsters[str(int(bfoe.get_meta("creature")))].skills + brow.get("skills", [])).map(func(y): return int(y))))
	ok("at least twice -k's three wave groups (%d), besides the boss group" % sizes.size(), sizes.size() >= 6)
	var cut := []  # a group the path tool cannot walk to from the arrival point (the north group of -j)
	for g in groups:
		var route: PackedVector3Array = Game.nav.path(p.global_position, g[0].global_position)
		if route.is_empty() or Game.to_ref(route[route.size() - 1]).distance_to(Game.to_ref(g[0].global_position)) > 3.0 * preload("res://nav.gd").cell():
			cut.append(Game.to_ref(g[0].global_position).round())
	ok("every group can be walked to from the arrival point (%d of %d cut off: %s)" % [cut.size(), groups.size(), str(cut)], cut.is_empty())
	var hm := (0.8 if mid == 146 else float(GenFoes.demo().health_mult.get(str(mid), 1.0))) * float(Content.knob("foe_health_mult"))  # B1-3 (live L1/L2/L3 medians 64/96/112 = 0.8 x the Level table): written out, so a row change is seen
	var bm := (1.0 if mid == 146 else float(brow.get("health_mult", 1.0))) * float(Content.knob("foe_health_mult"))
	var live: Array = Content.data("npc_live")
	var off := foes.filter(func(a):
		var row = live.filter(func(r): return r.get("creatures", []).any(func(c): return int(c) == int(a.get_meta("creature", 0))))  # a linked species has preforged's measured health (modal, times the knob), not the table's
		var hp: float = Actor._modal(Actor._preforged(int(row[0].npc)).get("max_health", {}).get("values"), 0.0) if not row.is_empty() and not a.has_meta("boss") and int(a.level) == int(row[0].level) else 0.0
		return a.max_health != (roundi(hp * Content.knob("foe_health_mult")) if hp > 0.0 else roundi(Actor.creature_health(int(a.level)) * (bm if a.has_meta("boss") else hm))))
	ok("every foe on %d has the Level table's health times its row and the knob (%.2f, boss %.2f): %d of %d off, levels %s" % [mid, hm, bm, off.size(), foes.size(), str(foes.map(func(a): return int(a.level)).filter(func(l): return l > 3))], off.is_empty() and not foes.is_empty() and foes.all(func(a): return int(a.level) <= 3 or a.has_meta("boss")))
	ok("every foe is inside the map box", foes.all(func(a): return node.wire.box.has_point(Game.to_ref(a.global_position))))
	ok("every foe went out under an agent id from first_agent (%d agents), none unmodelled" % node.agents.size(), node.agents.size() >= foes.size() and node.unmodelled == 0 and node.agents.values().all(func(e): return int(e.id) >= int(node.cfg.first_agent) or e.id == 1))
	var sent: Dictionary = node.wire.sent.duplicate()
	ok("a whole run clears over the fake wire", await clear(t, node.wire.sink))
	var up_by: float = Actor.game_s() + Content.knob("shrine_respawn") + 10.0  # CR fix 2: a player down at the boss kill (the bot's last death) is raised first; her boxes (the tome's) come once she is up and quiet
	var up_cap := 0
	while t.m._player._dead and Actor.game_s() < up_by and up_cap < 20000:
		await t.get_tree().physics_frame
		up_cap += 1
	var pre_tomes: Array = Game.me.learned.duplicate()  # B13: what the boss's tomes teach (the stage-end tome and the elite) is not the kit
	await take_owed(t, node)  # milestone: the boss's tome (and any REWARD) is taken before the hub box opens
	var cap := 0
	var box_by: float = Actor.game_s() + Content.knob("shrine_respawn") + Content.knob("bridge_hub_grace_s") + 10.0  # CR: the box waits for a poll with no live foe in aggro range, and for a player who is up: a player down at the boss kill is resurrected first (12 s), so the wait is game seconds, not frames
	while node._loop_at == INF and Actor.game_s() < box_by and cap < 20000:
		await t.get_tree().physics_frame
		cap += 1
	ok("the cleared run opened the hub box, and the next loop is due after it", node._loop_at < INF)
	var ex: Dictionary = node.cfg.hub.reaper  # DEMO c: the exit npc at the boss's body speaks the box, its buttons Onward and Return (to map148)
	var boss = bossg[0].filter(func(a): return a.has_meta("boss"))[0]
	var i20: int = range(log.size()).filter(func(i): return log[i][0] == 0x20 and log[i][1].decode_u32(2) == node.reaper).reduce(func(_a, i): return i, -1)
	var h81: Array = range(maxi(i20, 0), log.size()).filter(func(i): return log[i][0] == 0x81)  # milestone: the boss's tome box came first; the hub box is the last box
	var box: Array = range(h81.back() if not h81.is_empty() else 0, log.size()).filter(func(i): return log[i][0] in [0x81, 0x7E])
	var offer: Array = node._choice_rows(lk(node))  # Q18: a row per stage on offer stands in Onward's place
	var box_ids: Array = offer.map(func(c): return int(c.id)) + ex.buttons.slice(0 if offer.is_empty() else 1).map(func(b): return int(b.id))
	ok("the exit npc %d: a neutral npc (npc %d, team %d) at the boss's body (%s), then the box from it with its stage choices and Return (%s)" % [node.reaper, int(ex.npc), log[i20][1].decode_u32(43) if i20 >= 0 else -1, str(Game.to_ref(boss.global_position).round()) if is_instance_valid(boss) else "freed", str(box.map(func(i): return log[i][0]))],
		i20 >= 0 and log[i20][1].decode_u32(6) == 0x20000000 | int(ex.npc) and log[i20][1].decode_u32(43) == int(ex.team)
		and (not is_instance_valid(boss) or Vector2(log[i20][1].decode_float(12), log[i20][1].decode_float(16)).distance_to(Game.to_ref(boss.global_position)) < 1.0)
		and not offer.is_empty() and box.size() >= 1 + box_ids.size() and log[box[0]][1].decode_u32(2) == node.reaper and box.slice(1, 1 + box_ids.size()).map(func(i): return log[i][1].decode_u32(263)) == box_ids  # a fallen member adds a revive row after the two (milestone: foes now touch her, hero_03 can go down in this run)
		and ex.buttons.map(func(b): return b.zone) == ["", "map148"])
	var her_hp: int = node.ally.actor.max_health  # decision 15: a dead member gets a revive row at a high cost; paid, she is up and the box comes again
	node.ally.actor.take_damage(her_hp * 10, boss if is_instance_valid(boss) else null)
	var price: int = node._revive_price(lk(node))
	Game.me.gold = price - 1
	var lead: int = offer.size()  # the lead rows: one per stage on offer
	var rows: Array = node._reaper_rows(lk(node))
	node._picker = lk(node)
	node._picked(int(ex.revive.id))
	var short: bool = not node.ally.actor.alive() and Game.me.gold == price - 1
	Game.me.gold = price
	var at81 := log.size()
	node._picked(int(ex.revive.id))
	ok("the Reaper revives a dead ally for %d gold (rows %s; short of gold: still down %s), then its box again" % [price, str(rows.map(func(r): return r.text)), str(short)],
		rows.size() == box_ids.size() + 1 + lead and int(rows[-1].id) == int(ex.revive.id) + node.ally.seat and short and node.ally.actor.alive() and Game.me.gold == 0
		and log.slice(at81).any(func(e): return e[0] == 0x81 and e[1].decode_u32(2) == node.reaper) and node._reaper_rows(lk(node)).size() == box_ids.size() + lead)
	var gone := log.size()
	var kit_learned: Array = Game.me.learned.filter(func(i): return pre_tomes.has(i) or Content.elite(int(i)))  # the starter kit's learned skills (B13: less the stage-end tome's, which a new run forgets)
	var kit_bar: Array = p.bar.map(func(i): return 0 if Content.elite(int(i)) or not pre_tomes.has(i) and int(i) != 0 else i)  # the run's starter kit (milestone: less the boss's elite tome the kill just gave), then a climb the next run must not keep (author: every run starts at level 1)
	var an: String = p.get_script().ATTRS[0]
	p.set_level(3)
	Game.me.attrs[an] = 1
	node.set_skill(lk(node), 0, 356, Actor.game_s())  # a tome's skill (not the kit's first, 346)
	Game.me.learned.append(99999)  # a skill bought at a trainer, with a point
	var captured: int = Content.profession_skills(Game.profession()).filter(func(i): return Content.elite(int(i)) and not kit_learned.has(int(i)))[0]
	Game.me.learned.append(captured)  # an elite taken by a capture: an unlock, kept across runs
	Game.me.skill_points_spent += 1
	preload("res://storage.gd").gold = 777  # banked in storage too
	preload("res://storage.gd").items = [["Tester Trophy", 3]]  # and an item stored
	Game.me.gold = 321  # gold earned in the run: per run too (author), the next run starts with start_gold
	var her: int = node.ally.actor.level  # she climbed with the player (hero_xp)
	ok("the climb before the loop: level 3, %s 1, skill 356 in slot 1" % an, p.level == 3 and int(Game.me.attrs.get(an, 0)) == 1 and int(p.bar[0]) == 356)
	var due: float = node._loop_at + 8.0  # past the old 6 s window: in game s (the physics clock, which the timescale may not keep up with)
	cap = 0
	while Actor.game_s() < due and cap < 3000:
		await t.get_tree().physics_frame
		cap += 1
	ok("the Reaper's box waits for the pick (lead 11-08: an npc's box never times out): 8 s on, no loop, the Reaper still up", node.loops == 1 and node.reaper >= 0 and node._loop_at < INF and node._loop_at >= 0.0)
	var talk := PackedByteArray()  # another box took its place: the client's 0x39 on the Reaper opens its box again
	talk.resize(7)
	talk.encode_u16(0, 0x39)
	talk.encode_u32(2, node.reaper)
	var at39 := log.size()
	node._datagram(tg(talk), Actor.game_s())
	ok("a double click on the Reaper opens its box again", log.slice(at39).any(func(e): return e[0] == 0x81 and e[1].decode_u32(2) == node.reaper))
	node._next_loop(Actor.game_s())  # her pick: Onward with no next stage here, the next loop (_picked)
	due = Actor.game_s() + 1.0  # a game s for the new run to settle (as the old loop gave)
	cap = 0
	while Actor.game_s() < due and cap < 3000:
		await t.get_tree().physics_frame
		cap += 1
	var fresh: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p and a.alive())
	ok("the next loop takes the exit npc away (0x21), a new one comes with the next boss", node.reaper == -1 and log.slice(gone).any(func(e): return e[0] == 0x21 and e[1].decode_u32(2) == log[i20][1].decode_u32(2)))
	var loop_lines := 0  # the loop line itself: other chat (the portal's "still alive" when the walk brushes it) is not what this counts
	for e in log:
		if e[0] == 0x5D:
			var tx := said_of(e[1])
			if tx.contains("complete"):
				loop_lines += 1
	ok("the boss down said the loop line once (%d) and loops is %d" % [loop_lines, node.loops], node.loops == 1 and loop_lines == 1)
	ok("the next loop is on a new seed (%d) with live foes, a boss group among them (%d foes)" % [Game.rng.seed, fresh.size()], not fresh.is_empty() and fresh.any(func(a): return a.has_meta("boss")) and int(node.wire.sent.get(0x20, 0)) > int(sent.get(0x20, 0)))
	var lv1 := int(node.cfg.start_level)
	ok("the new run starts at level %d with the starter kit: level %d, xp %d, ranks %s, bar %s (was %s)" % [lv1, p.level, Game.me.xp, str(Game.me.attrs), str(p.bar), str(kit_bar)],
		p.level == lv1 and Game.me.xp == int(Content.data("progression").levels[lv1].total_xp) and Game.me.attrs.values().all(func(r): return int(r) == 0)
		and range(maxi(p.bar.size(), kit_bar.size())).all(func(i): return (int(p.bar[i]) if i < p.bar.size() else 0) == (int(kit_bar[i]) if i < kit_bar.size() else 0)))
	ok("the new run starts with the starting gold: %d (was 321, start_gold %d) and nothing banked in storage (%d gold, was 777; %d stacks, was 1)" % [Game.me.gold, int(node.cfg.start_gold), preload("res://storage.gd").gold, preload("res://storage.gd").items.size()], Game.me.gold == int(node.cfg.start_gold) and preload("res://storage.gd").gold == 0 and preload("res://storage.gd").items.is_empty())
	ok("the ally starts the new run at level %d too (she had climbed to L%d), and the client hears it (0x9F 37)" % [lv1, her], her > lv1 and node.ally.actor.level == lv1 and node.ally._level == lv1)
	node.set_skill(lk(node), 0, 356, Actor.game_s())  # an act hop next: the zone is built again, a new bridge node runs _kit at its _go
	p.set_level(2)
	her = node.ally.actor.level
	Game.me.attrs[an] = 1
	var hop = preload("res://modules/bridge/bridge_node.gd").new()
	node.get_parent().add_child(hop)
	hop.listen(false)
	hop.wire.sink = node.wire.sink
	hop.wire.adopt(int(node.cfg.player_agent), Actor.game_s())
	Game.me.gold = 55  # carried over the portal like the level
	preload("res://storage.gd").gold = 88
	preload("res://storage.gd").items = [["Tester Trophy", 2]]
	var through: Dictionary = p.carry()  # the portal: the player is built again from its carry (kit_bar too)
	p.kit_bar = null
	p.apply(through)
	hop._physics_process(0.0)  # the notes before its 0x90 run first, at level 2: they lower it before _kit looks
	hop._kit(lk(hop), Actor.game_s())
	hop.ally.start(lk(hop), Actor.game_s())  # her carried body (main.gd), started by the new node after its _kit
	ok("an act hop starts the ally at level %d too (she was L%d)" % [lv1, her], her > lv1 and hop.ally.actor == node.ally.actor and node.ally.actor.level == lv1)
	var hop_log := []
	hop.wire.sink = func(h: int, bytes: PackedByteArray) -> void: hop_log.append([h, bytes])
	lk(hop).is_ready = true  # as its _go would
	hop._poll(Actor.game_s())  # its first: rr1d's client kept level 3's max health (140) here
	var hop_hp: Array = hop_log.filter(func(e): return e[0] == 0x9F and e[1].decode_u32(2) == 42 and e[1].decode_u32(6) == int(node.cfg.player_agent))
	ok("the hop node's first poll tells the client the act's level and max health: 0x9F 42 %s for %d (0x39 %d, 0x38 %d)" % [str(hop_hp.map(func(e): return e[1].decode_u32(10))), p.max_health, hop_log.filter(func(e): return e[0] == 0x39).size(), hop_log.filter(func(e): return e[0] == 0x38).size()],
		hop_hp.size() == 1 and hop_hp[0][1].decode_u32(10) == p.max_health and hop_log.any(func(e): return e[0] == 0x39) and hop_log.any(func(e): return e[0] == 0x38))
	node.get_parent().remove_child(hop)
	hop.free()
	preload("res://events.gd").tap = node._tap  # the hop node's tap goes with it
	ok("an act hop's new bridge node starts the act with the starting gold: %d (was 55), storage %d gold (was 88), %d stacks (was 1)" % [Game.me.gold, preload("res://storage.gd").gold, preload("res://storage.gd").items.size()], Game.me.gold == int(node.cfg.start_gold) and preload("res://storage.gd").gold == 0 and preload("res://storage.gd").items.is_empty())
	ok("an act hop's new bridge node starts the act at level %d with the starter kit: level %d, ranks %s, bar %s (was %s)" % [lv1, p.level, str(Game.me.attrs), str(p.bar), str(kit_bar)],
		p.level == lv1 and Game.me.attrs.values().all(func(r): return int(r) == 0)
		and range(maxi(p.bar.size(), kit_bar.size())).all(func(i): return (int(p.bar[i]) if i < p.bar.size() else 0) == (int(kit_bar[i]) if i < kit_bar.size() else 0)))
	ok("a new run (and the act hop) forgets what was bought: learned %d skills (kit %d), skill points %d, never below 0" % [Game.me.learned.size(), kit_learned.size(), p.skill_points()],
		Game.me.learned == kit_learned + [captured] and p.skill_points() >= 0 and Game.me.skill_points_spent == 0)
	ok("the captured elite %d survives the new run and the act hop" % captured, Game.me.learned.has(captured))
	var ally_id := int(node.ally.id)
	ok("the hero is alive with her id, never created again (agent %d)" % ally_id, ally_id > 0 and is_instance_valid(node.ally.actor) and node.ally.actor.alive() and node.wire.live.has(ally_id) and not node.ally.down)
	var near: Node3D = fresh.filter(func(a): return not a.has_meta("boss"))[0]  # run-m1: one foe at the player's side, the rest (the boss among them) cut down
	near.global_position = p.global_position + Vector3(100.0 * Game.SCALE, 0, 0)
	var boxes := int(node.wire.sent.get(0x80, 0))
	for a in fresh.filter(func(a): return a != near):
		a.take_damage(a.max_health, p)
	for i in 30:
		await t.get_tree().physics_frame
	ok("the boss down with a live foe in aggro range: no box, the hub waits (loops %d)" % node.loops, node.loops == 2 and node._loop_at == INF and int(node.wire.sent.get(0x80, 0)) == boxes)
	near.take_damage(near.max_health, p)
	var calm: float = await take_owed(t, node)  # the second boss's tome (milestone: the hub box waits for it); the hub grace counts from its pick
	boxes = int(node.wire.sent.get(0x80, 0))
	cap = 0
	while node._loop_at == INF and cap < 600:
		await t.get_tree().physics_frame
		cap += 1
	var after: float = node._loop_at - calm  # the box's time after the death
	ok("the last near foe down: the box after hub_grace_s (%.2f s), once" % after, int(node.wire.sent.get(0x80, 0)) == boxes + 1 and after >= Content.knob("bridge_hub_grace_s") and after < Content.knob("bridge_hub_grace_s") + 0.5)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func zone(t) -> void:
	## XF-1 (--mods=foes,bridge,waves): out to both maps and back through the real portal rows, over the fake wire. Each load: the order that
	## left the last map (0x1A6, its map and arrival), the player there, a fresh wire, the one hero, the foes back whole, 0 dropped.
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	var stop: String = ZONE_ROUTE[zone_at]
	node.listen(false)
	node.wire.sink = func(h: int, b: PackedByteArray) -> void:
		if h == 0x1A6:
			zone_order = b
	ok("%d: on %s" % [zone_at, stop], Game.zone == stop)
	if zone_at > 0:
		var at := Vector2(zone_order.decode_float(2), zone_order.decode_float(6))
		ok("%d: 0x1A6 is %d B, map %d, the row's" % [zone_at, zone_order.size(), zone_order.decode_u16(31)], zone_order.size() == 39 + 6 and zone_order.decode_u16(31) == int(m._maps[stop].ref_map_id))
		ok("%d: the player stands where the order said, %d u off (%.0f, %.0f)" % [zone_at, Game.to_ref(p.global_position).distance_to(at), at.x, at.y], Game.to_ref(p.global_position).distance_to(at) < 400.0)
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p)
	var party: Array = t.get_tree().get_nodes_in_group("party").filter(func(a): return a.get_meta("record", "") == node.ally.cfg.record)
	print("opengw demo: (test) %s: seed %d, %d foes, %d agents sent, %d hero bodies, level %d" % [stop, Game.rng.seed, foes.size(), node.agents.size(), party.size(), p.level])
	ok("%d: ready, one hero body, agent %d" % [zone_at, node.ally.id], node.is_ready and party.size() == 1 and node.ally.id == int(node.ally.cfg.agent) and is_instance_valid(node.ally.actor))
	ok("%d: every foe whole and sent: %d of %d, unmodelled %d gone" % [zone_at, node.agents.size(), foes.size(), node.unmodelled], foes.all(func(a): return a.alive() and a.health == a.max_health) and node.agents.size() == foes.size())
	if stop == "map146":
		ok("%d: map 146 has its waves: %d foes, a boss among them" % [zone_at, foes.size()], foes.any(func(a): return a.has_meta("boss")))
	ok("%d: 0 dropped (%s)" % [zone_at, str(node.wire.dropped)], node.wire.dropped.is_empty())
	zone_fails += fails
	zone_at += 1
	if zone_at == ZONE_ROUTE.size():
		print("opengw demo: (test) %s" % ("PASS" if zone_fails == 0 else "FAIL (%d)" % zone_fails))
		return
	await go_on(t, stop, ZONE_ROUTE[zone_at])
	await t.get_tree().create_timer(3600.0).timeout  # the reload frees this test node first, and the next load's run goes on


func instance(t) -> void:
	## milestone (--zone=map146, --mods=foes,heroes,bridge): the instance tag on the logic wire. A frame ends with it (0 before any); the fork's hello (0x65) sets it before the 0x90; a later
	## forward from another instance does not move it; and the next scene's wire starts at 0 again (a hop's new instance is told by its own hello).
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	var f0: PackedByteArray = node.wire.frame(0, 0x9C, [0, 100])
	ok("milestone: a frame before any hello ends with instance 0 (%s)" % str(f0.slice(f0.size() - 4)), f0.decode_u32(f0.size() - 4) == 0)
	var hello := PackedByteArray([0x65, 0, 1]) + PackedByteArray([1, 0, 0x78, 0x56, 0x34, 0x12])  # the message (3 B), the player 1, the instance
	node._datagram(hello, Actor.game_s())
	var f1: PackedByteArray = node.wire.frame(1, 0x9C, [0, 100])
	ok("milestone: the hello sets the tag (0x12345678), the target stays the player (%d)" % f1.decode_u16(f1.size() - 6), f1.decode_u32(f1.size() - 4) == 0x12345678 and f1.decode_u16(f1.size() - 6) == 1)
	var other := hello.duplicate()
	other.encode_u32(other.size() - 4, 0x99)
	node._datagram(other, Actor.game_s())  # a hello is a hello: it moves the tag (a join into another instance)
	ok("milestone: a hello of another instance moves the tag", node.wire.instance == 0x99)
	var fwd := dg(0x3E, [["f", 0.0], ["f", 0.0], ["u", 0]]) + PackedByteArray([1, 0, 0x78, 0x56, 0x34, 0x12])
	node._datagram(fwd, Actor.game_s())
	ok("milestone: a forward does not move a set tag (%x)" % node.wire.instance, node.wire.instance == 0x99)


func stagehop(t) -> void:
	## milestone (--zone=map146, --mods=foes,heroes,bridge,waves): the run's foes fall, the Reaper's box opens, Onward (a button of the box) loads the second stage
	## map162 once: the zone, its seeded waves, the player's bar and the one hero carried, 0 dropped. 162's Onward is the next loop (no third stage).
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	var stop: String = STAGE_ROUTE[zone_at]
	node.listen(false)
	var log := []
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: log.append([h, b])
	ok("%d: on %s" % [zone_at, stop], Game.zone == stop)
	await t.get_tree().create_timer(0.3).timeout  # the notes go out before the 0x90 (the 0xE9 among them)
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p)
	var heroes: Array = t.get_tree().get_nodes_in_group("party").filter(func(a): return a.get_meta("record", "") == node.ally.cfg.record)
	ok("%d: %d foes with their waves, one hero body, 0 dropped (%s)" % [zone_at, foes.size(), str(node.wire.dropped)], foes.size() > 0 and heroes.size() == 1 and node.wire.dropped.is_empty())
	if zone_at == 0:
		stage_seed = Game.rng.seed
		p.grant_skills([356])  # learned onto the bar (a tome's grant, say): the hop must carry it
		stage_slot = p.bar.find(356)
		p.gain_xp(800, "stagehop")  # 40% of level 1's bar, as the frames
		Game.me.gold = 321
		stage_xp = Game.me.xp
		stage_bar = p.bar.duplicate()
		for a in foes:
			if is_instance_valid(a) and a.alive():
				a.take_damage(int(a.max_health) * 10, p)
		var cap := 0
		while node.reaper < 0 and cap < 900:
			await t.get_tree().physics_frame
			cap += 1
		ok("the run cleared: the Reaper (agent %d) stands at the boss's body" % node.reaper, node.reaper >= 0)
		await t.get_tree().create_timer(1.5).timeout  # a poll or two
		stage_hp = p.max_health
		var told := log.filter(func(e): return e[0] == 0x9F and e[1].decode_u32(2) == 42 and e[1].decode_u32(6) == int(lk(node).e.wire_agent)).map(func(e): return e[1].decode_u32(10))
		ok("the max health the client was told (%s) follows the engine's %d (a morale boost from the boss kill moved it, no level)" % [str(told), stage_hp], stage_hp > 100 and not told.is_empty() and told[-1] == stage_hp)
		p.gain_xp(1600, "stagehop")  # carry a level >= 2 (2400 xp), which the notes' level-1 reset used to drop
		stage_xp = Game.me.xp
		stage_lvl = p.level
		stage_ally_lvl = int(heroes[0].level)
		stage_hp = p.max_health  # level 2's
		var onward: int = int(node.cfg.hub.reaper.buttons[0].id)
		var seed_kept: int = int(lk(node).e.state.carry.run_seed)
		var by_seed: Array = ["map162", "map160"] if posmod(seed_kept, 2) == 0 else ["map160", "map162"]  # tier 2's row order, turned by the seed
		ok("Onward from 146: the seed's first is %s (tier 2, seed %d)" % [by_seed[0], seed_kept], node._next_stage(lk(node)) == by_seed[0])
		var tiers_row: Array = Content.value("tiers", [])  # CG: a refused stages/tiers row at run time is loud and the run has no Onward
		var tiers_kept: Array = tiers_row.duplicate(true)
		tiers_row.remove_at(1)  # tier 2 gone: 162 is in no tier
		node._gate_stages(lk(node), Actor.game_s())
		var onward_id: int = int(node.cfg.hub.reaper.buttons[0].id)
		ok("a stage row the table gate refuses: no Onward for the run (next stage '%s', its button %s)" % [node._next_stage(lk(node)), str(node._reaper_rows(lk(node)).any(func(r): return int(r.id) == onward_id))], lk(node).e.state.carry.get("stages_bad", false) and node._next_stage(lk(node)) == "" and not node._reaper_rows(lk(node)).any(func(r): return int(r.id) == onward_id))
		tiers_row.clear()
		tiers_row.append_array(tiers_kept)
		node._gate_stages(lk(node), Actor.game_s())
		ok("the whole rows pass the gate in the game: Onward is back (%s)" % node._next_stage(lk(node)), not lk(node).e.state.carry.get("stages_bad", false) and node._next_stage(lk(node)) == by_seed[0])
		var ch: Dictionary = node.cfg.hub.reaper.choice  # Q18: the Onward is a choice of the next tier's stages, one button each
		var offer: Array = node._choice_rows(lk(node))
		var shown: Array = node._reaper_rows(lk(node))
		ok("a choice offered: the Reaper's box has a button per tier 2 stage, the seed's first (%s; rows %s), and no bare Onward" % [str(offer.map(func(c): return c.zone)), str(shown.map(func(r): return int(r.id)))],
			offer.map(func(c): return c.zone) == by_seed and shown.slice(0, 2).map(func(r): return int(r.id)) == [int(ch.id), int(ch.id) + 1] and not shown.any(func(r): return int(r.id) == onward)
			and shown.slice(0, 2).map(func(r): return String(r.text)) == by_seed.map(func(z): return String(ch.text) % Content.zone_name(t.m._maps[z])))
		lk(node).e.state.carry["run_seed"] = seed_kept + 1
		var turned: Array = node._choice_rows(lk(node)).map(func(c): return c.zone)
		lk(node).e.state.carry["run_seed"] = seed_kept
		ok("the same seed gives the same choices (%s again), the next seed the other order (%s)" % [str(node._choice_rows(lk(node)).map(func(c): return c.zone)), str(turned)], node._choice_rows(lk(node)) == offer and turned == [by_seed[1], by_seed[0]])
		var srow: Dictionary = Content.value("stages", []).filter(func(r): return r.id == by_seed[1])[0]
		ok("no stage has a modifier yet (the owner's QUESTION): the choice text is the stage's name alone", Content.value("stages", []).all(func(r): return not r.has("modifier")))
		srow["modifier"] = "a test modifier"
		ok("a stage row with a modifier shows it on its choice, the other stage's row unchanged", node._choice_rows(lk(node))[1].text == String(ch.modifier_text) % [offer[1].text, "a test modifier"] and node._choice_rows(lk(node))[0].text == offer[0].text)
		srow.erase("modifier")
		var went := []
		var leave_kept: Callable = node.leave_to
		node.leave_to = func(z: String) -> void: went.append(z)
		node._picker = lk(node)
		node._picked(int(ch.id) + 1)
		var first_onward: bool = lk(node).e.state.carry.get("onward", false)
		lk(node).e.state.carry.erase("onward")
		node._picker = lk(node)
		node._picked(int(node.cfg.hub.reaper.lead.id) + 1)
		ok("the pick taken: the second button leaves for %s, not the seed's first, as an Onward (%s); its lead row the same stage, led (%s, drive %s)" % [by_seed[1], str(first_onward), str(went), str(lk(node).e.state.carry.get("drive"))], went == [by_seed[1], by_seed[1]] and first_onward and lk(node).e.state.carry.get("onward", false) and lk(node).e.state.carry.get("drive") == true)
		node.leave_to = leave_kept
		lk(node).e.state.carry.erase("onward")
		node._picker = lk(node)
		node._picked(int(offer.filter(func(c): return c.zone == "map162")[0].id))  # the player picks map162, whatever the seed put first
		zone_fails += fails
		zone_at += 1
		await t.get_tree().create_timer(3600.0).timeout  # the reload frees this node; the next load's run goes on
		return
	ok("the second stage: map162, the stage picked, not a repeat of 146 (seed %d, left 146 on %d)" % [Game.rng.seed, stage_seed], Game.zone == "map162")
	await t.get_tree().create_timer(12.0).timeout
	var near := 1.0e9
	for a2 in t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p):
		near = minf(near, Game.to_ref(a2.global_position).distance_to(Game.to_ref(p.global_position)))
	var e9 := []
	var n9 := []  # the relay's note: the 0xE9 right before the 0x9C note
	var i9 := -1
	for k in log.size():
		if log[k][0] != 0xE9:
			continue
		if k + 1 < log.size() and log[k + 1][0] == 0x9C:
			n9.append(log[k])
		else:
			e9.append(log[k])
			i9 = k if i9 < 0 else i9
	ok("the xp record: the pre-0x90 note and the 0xE9 after it are one record, with the xp (%d, left 146 with at least %d), the level and field 10 = 100 as live (0xE9 %s)" % [Game.me.xp, stage_xp, str(e9.map(func(e): return e[1].decode_u32(2)))], not n9.is_empty() and not e9.is_empty() and n9[-1][1].slice(0, 62) == e9[0][1].slice(0, 62) and e9[0][1].decode_u32(2) == Game.me.xp and Game.me.xp >= stage_xp and e9[0][1].decode_u32(2 + 4 * 10) == 100)
	ok("the 0xE9 is followed at once by 0xEF [255, 255], as every live one (9 of 9)", i9 >= 0 and i9 + 1 < log.size() and log[i9 + 1][0] == 0xEF and log[i9 + 1][1].decode_u32(2) == 255 and log[i9 + 1][1].decode_u32(6) == 255)
	var spawned := log.filter(func(e): return e[0] == 0x20 and e[1].decode_u32(2) != int(node.ally.id) and e[1].decode_u32(2) != int(lk(node).e.wire_agent))
	var told2 := log.filter(func(e): return e[0] == 0x9F and e[1].decode_u32(2) == 42 and e[1].decode_u32(6) in [0, int(lk(node).e.wire_agent)]).map(func(e): return e[1].decode_u32(10))
	ok("the max health at the load is stage 1's (%d, left with %d), and the client's last 0x9F 42 says so (%s)" % [p.max_health, stage_hp, str(told2.slice(-2))], p.max_health == stage_hp and not told2.is_empty() and told2[-1] == stage_hp)
	ok("all %d foes went out within 12 s (%d agents, %d unmodelled, %d 0x20s), the nearest %.0f u from her: none is in view at the arrival, nothing to fix" % [foes.size(), node.agents.size(), node.unmodelled, spawned.size(), near], node.agents.size() == foes.size() and node.unmodelled == 0 and spawned.size() >= foes.size())
	var n36 := log.filter(func(e): return e[0] == 0x9F and e[1].decode_u32(2) == 36 and e[1].decode_u32(6) == 0)
	var n37 := log.filter(func(e): return e[0] == 0x37 and e[1].decode_u32(2) == 0)
	ok("the notes carry the run's level (%d), its unused attribute points (%d) and skill points (%d) for OT's in-load agent, 0x37 and 0xE9" % [stage_lvl, p.points_free(stage_lvl), p.skill_points_earned(Game.me.xp)], not n36.is_empty() and n36[-1][1].decode_u32(10) == stage_lvl and not n37.is_empty() and n37[-1][1].decode_u8(6) == p.points_free(stage_lvl) and n9[-1][1].decode_u32(2 + 4 * 13) == p.skill_points_earned(Game.me.xp) and n9[-1][1].decode_u32(2 + 4 * 14) == n9[-1][1].decode_u32(2 + 4 * 13) and stage_lvl >= 2)
	ok("her hero keeps her level across the hop (%d, left at %d), as the player does (the Onward load skipped _kit but ally.start reset her to 1)" % [heroes[0].level, stage_ally_lvl], stage_ally_lvl >= 2 and heroes.size() == 1 and int(heroes[0].level) == stage_ally_lvl)
	ok("level %d (left 146 at %d, xp %d) and gold %d came with her (321)" % [p.level, stage_lvl, Game.me.xp, Game.me.gold], stage_lvl >= 2 and p.level == stage_lvl and Game.me.xp >= stage_xp and Game.me.gold == 321)
	ok("her bar came with her: %s" % str(p.bar), stage_slot >= 0 and p.bar == stage_bar and Game.me.learned.has(356))
	ok("162's Onward is tier 3, map161: one stage on offer, one button", node._next_stage(lk(node)) == "map161" and node._choice_rows(lk(node)).map(func(c): return c.zone) == ["map161"] and not lk(node).e.state.carry.get("drive", false))
	zone_fails += fails
	print("opengw demo: (test) %s" % ("PASS" if zone_fails == 0 else "FAIL (%d)" % zone_fails))


func outposthop(t) -> void:
	## spec (--zone=map146, --mods=foes,heroes,bridge,waves): the Reaper's pick of map160 lands in its outpost map163 first (no foes, no combat), whose portal leads to
	## map160 with the run kept (seed, gold, level); a pick of map162, which has no outpost, goes straight. By the real picks and the real portal.
	var m = t.m
	var p = m._player
	var node = m.get_node("Bridge")
	var stop: String = OUTPOST_ROUTE[zone_at]
	node.listen(false)
	ok("%d: on %s" % [zone_at, stop], Game.zone == stop)
	node.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 2.0).timeout
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != p)
	if zone_at == 0:
		outpost_seed = int(lk(node).e.state.carry.run_seed)
		outpost_gold = 321
		Game.me.gold = outpost_gold
		p.gain_xp(2400, "outposthop")
		for a in foes:
			if is_instance_valid(a) and a.alive():
				a.take_damage(int(a.max_health) * 10, p)
		var cap := 0
		while node.reaper < 0 and cap < 900:
			await t.get_tree().physics_frame
			cap += 1
		ok("the run cleared: the Reaper stands at the boss's body", node.reaper >= 0)
		var went := []
		var leave_kept: Callable = node.leave_to
		node.leave_to = func(z: String) -> void: went.append(z)
		var offer: Array = node._choice_rows(lk(node))
		for z in ["map162", "map160"]:
			lk(node).e.state.carry.erase("onward")
			node._picker = lk(node)
			node._picked(int(offer.filter(func(c): return c.zone == z)[0].id))
		ok("a pick of map162 leaves for map162 (no outpost), a pick of map160 for its outpost map163 (%s)" % str(went), went == ["map162", "map163"])
		node.leave_to = leave_kept
		var lands := {"map148": true}  # spec: every map a hop can land in (the Reaper's Return and the wipe: the hub; each stage and its outpost; every portal's far side)
		for r in Content.value("stages", []):
			lands[String(r.id)] = true
			lands[node.Stages.entry(String(r.id), Content.value("stages", []))] = true
		for r in Content.placements().filter(func(x): return x.kind == "portal"):
			lands[String(r.to)] = true
		var none: Array = lands.keys().filter(func(z): return Content.start_of(z) == null)
		ok("spec: each of the %d maps a hop lands in has the start a 0x1A6 names (none: %s)" % [lands.size(), str(none)], none.is_empty())
		node.wire.sink = func(h: int, b: PackedByteArray) -> void:
			if h == 0x1A6:
				outpost_order = b
		lk(node).e.state.carry.erase("onward")
		node._picker = lk(node)
		node._picked(int(offer.filter(func(c): return c.zone == "map160")[0].id))
		zone_fails += fails
		zone_at += 1
		await t.get_tree().create_timer(3600.0).timeout  # the reload frees this node; the next load's run goes on
		return
	var carry: Dictionary = lk(node).e.state.carry
	if stop == "map163":
		ok("the outpost map163: nothing hostile (%d foes), no wave, the run's seed kept (%d, left 146 on %d)" % [foes.size(), Game.rng.seed, outpost_seed], foes.is_empty() and Game.rng.seed == outpost_seed)
		ok("the run goes on from the outpost: the level (%d) and gold (%d, was %d) came with her" % [p.level, Game.me.gold, outpost_gold], Game.me.gold == outpost_gold and p.level >= 2)
		var at := Vector2(outpost_order.decode_float(2), outpost_order.decode_float(6)) if outpost_order.size() >= 10 else Vector2.ZERO
		ok("spec: the Onward's 0x1A6 names where the player stands in map163 (the server spawns the client there): %d u off (%.0f, %.0f)" % [Game.to_ref(p.global_position).distance_to(at), at.x, at.y], at != Vector2.ZERO and Game.to_ref(p.global_position).distance_to(at) < 400.0)
		var her: Array = t.get_tree().get_nodes_in_group("party").filter(func(a): return a.get_meta("record", "") == node.ally.cfg.record)
		ok("spec: her hero stands beside that point (%s u)" % str(her.map(func(a): return int(Game.to_ref(a.global_position).distance_to(at)))), her.size() == 1 and Game.to_ref(her[0].global_position).distance_to(at) < 800.0)
		zone_fails += fails
		await go_on(t, stop, OUTPOST_ROUTE[zone_at + 1])
		zone_at += 1
		await t.get_tree().create_timer(3600.0).timeout
		return
	ok("the outpost's portal landed in map160, the run kept: seed %d, gold %d, level %d" % [Game.rng.seed, Game.me.gold, p.level], Game.rng.seed == outpost_seed and Game.me.gold == outpost_gold and p.level >= 2)
	ok("map160 has its foes (%d), an ordinary stage after the outpost" % foes.size(), foes.size() > 0)
	print("opengw demo: (test) %s" % ("PASS" if fails == 0 and zone_fails == 0 else "FAIL (%d)" % (fails + zone_fails)))


func foesafter(t) -> void:
	## milestone (--zone=map146, --mods=foes,heroes,bridge): bridge_foes_after_s 3: the ally's body and party row go in the first polls, no foe 0x20 before 3 s after the world went up, then the foes come (the knob at 0 is today's order: every other demo row).
	var m = t.m
	var node = m.get_node("Bridge")
	node.listen(false)
	Content.overrides["bridge_foes_after_s"] = 3.0
	var log := []
	var stamps := []
	node.wire.sink = func(h: int, b: PackedByteArray) -> void:
		log.append([h, b])
		stamps.append(Actor.game_s())
	node.fake_ready()
	await t.get_tree().create_timer(1.5).timeout
	var ally_20 := log.find_custom(func(e): return e[0] == 0x20 and e[1].decode_u32(2) == int(node.ally.id))
	var row := log.find_custom(func(e): return e[0] == 0x1C3 and e[1].decode_u16(6) == int(node.ally.id))
	var foes20 := log.filter(func(e): return e[0] == 0x20 and e[1].decode_u32(2) != int(node.ally.id) and e[1].decode_u32(2) != int(Players.local().wire_agent) and e[1].decode_u32(2) != int(node.trainer.id)).size()
	ok("milestone: at 1.5 s the ally's body and row are out (%d, %d) and no foe 0x20 yet (%d), only her own 0x56 (%d)" % [ally_20, row, foes20, log.filter(func(e): return e[0] == 0x56 and e[1].decode_u32(2) != int(node.cfg.trainer.npc)).size()], ally_20 >= 0 and row >= 0 and foes20 == 0 and log.filter(func(e): return e[0] == 0x56 and e[1].decode_u32(2) != int(node.cfg.trainer.npc)).size() == 1)
	await t.get_tree().create_timer(2.5).timeout
	var first := log.find_custom(func(e): return e[0] == 0x20 and e[1].decode_u32(2) != int(node.ally.id) and e[1].decode_u32(2) != int(Players.local().wire_agent) and e[1].decode_u32(2) != int(node.trainer.id))
	ok("milestone: then the foes: the first foe 0x20 at %.2f s after the ally's body (>= 3 s), after her row, 0 dropped" % (stamps[first] - stamps[ally_20] if first >= 0 and ally_20 >= 0 else -1.0),
		first > row and first >= 0 and stamps[first] - stamps[ally_20] >= 2.9 and node.wire.dropped.is_empty())
	print("opengw demo: (test) %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))


func rehop(t) -> void:
	## milestone (--mods=foes,heroes,bridge): a hop reloads the scene (a new Bridge node, its Links unready) while the Players entry keeps the OT player id of the last
	## join. A re-join may come back as another OT player id (rh1a: 146 -> 148 -> 146 in 12 s came back as player 2, the old 1 still held): the entry follows it, the
	## bridge keeps ONE entry and its sends go to the new id, the client's messages are not dropped (26,058 drops). Pairs: fast (2, 3) and slow (back to 1).
	var node = t.m.get_node("Bridge")
	node.listen(false)
	var sent := []
	node.wire.sink = func(h: int, b: PackedByteArray) -> void: sent.append([h, b])
	var join := func(tag: int) -> void:  # the 0x90 of a (re)joined client, tagged with its OT player id
		var b := dg(0x90, [["u", 0], ["u", 0], ["u", 0], ["u", 0], ["b", 0], ["b", 0], ["b", 0], ["b", 0], ["b", 0]]).slice(0, 19) + PackedByteArray([1, 2, 0, 0, 0, tag & 0xFF, tag >> 8, 0, 0, 0, 0])
		node._datagram(b, Actor.game_s())
	var walk := func(tag: int) -> void:  # a 0x3E destination from that OT player
		var b := PackedByteArray()
		b.resize(int(node.cfg.in_sizes["62"]) + 6)
		b.encode_u16(0, 62)
		b.encode_u16(b.size() - 6, tag)
		node._datagram(b, Actor.game_s())
	Players.local().wire_player = 0
	node.links.clear()
	var tags := [1, 2, 3, 1]  # first join; a hop back as 2 within seconds; again as 3; a slow hop, the old ids freed, back as 1
	for i in tags.size():
		var tag: int = tags[i]
		node.links.clear()  # the reload: a new node, new Links, the entry kept
		var bad0: int = node.bad_in
		node._links()
		ok("milestone: before its 0x90 the new load speaks to the world (0), not to the last load's player (%d)" % Players.local().wire_player, Players.local().wire_player == 0 and node.links[Players.local().id].to() == 0)
		join.call(tag)
		walk.call(tag)
		var l = node.links[Players.local().id]
		ok("join %d as OT player %d: one entry (%d), the link is up and speaks to %d, nothing dropped (%d refused)" % [i, tag, Players.ids().size(), l.to(), node.bad_in - bad0],
			Players.ids().size() == 1 and l.ready_at >= 0.0 and l.to() == tag and Players.of_wire_player(tag) == Players.local() and node.bad_in == bad0)
		var n0: int = sent.size()
		node.wire.send(l.to(), 0x140, [1, 77], Actor.game_s())
		ok("and an engine send reaches the client's player: %d" % l.to(), sent.size() == n0 + 1)
		n0 = sent.size()
		await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 1.5).timeout
		var said := []  # the chat lines sent since the join (0x5D: the u16s after 0x108, 0x107, up to the 1)
		for e in sent.slice(n0).filter(func(m): return m[0] == 0x5D):
			said.append(said_of(e[1]))
		ok("and the seed line is said at this load too (rh1: lost at the re-hop): %s" % str(said.filter(func(x): return "--seed=" in x)), said.has(String(node.cfg.seed_line).format({seed = Game.rng.seed})) and l.is_ready)
	ok("0 dropped (%s)" % str(node.wire.dropped), node.wire.dropped.is_empty())


func stageup(t) -> void:
	## --demotest=stageup (fix-b8-map147): a stage that loads must also be playable: the arrival stands on the map's main piece of pathing, so the generator
	## seeds its wave groups and one boss on ground the party can walk to (an arrival on a cut-off piece skipped every spot: no boss, no Reaper, a dead end).
	await t.get_tree().create_timer(1.0).timeout
	var GenFoes = load("res://modules/foes/gen_foes.gd")
	var pl = t.m._player
	var home: int = GenFoes.region(pl.global_position)
	var gen: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.has_meta("creature"))
	var groups := []
	for a in gen:
		if not groups.any(func(g): return a in g):
			groups.append(a.group if a.group else [a])
	var bosses: Array = gen.filter(func(a): return a.has_meta("boss"))
	var off: Array = gen.filter(func(a): return GenFoes.region(a.global_position) != home)
	ok("the stage seeds its foes: %d generated in %d groups, %d boss" % [gen.size(), groups.size(), bosses.size()], groups.size() >= 2 and bosses.size() == 1)
	ok("on ground she can walk to: the arrival's piece of the pathing is region %d, %d of %d generated foes stand off it" % [home, off.size(), gen.size()], home >= 1 and not gen.is_empty() and off.is_empty())
	var path: PackedVector3Array = Game.nav.path(pl.global_position, bosses[0].global_position) if bosses else PackedVector3Array()
	ok("a route runs from the arrival to the boss (%d points)" % path.size(), path.size() >= 2)


func _boss_down(t, br, pl) -> void:
	## The stage's boss dies by her, then every foe left, until the Reaper stands (the box is due once no foe is near).
	var boss: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.has_meta("boss") and a.alive())
	if boss.is_empty():
		return
	pl.global_position = boss[0].global_position + Vector3(1.5, 0.0, 0.0)
	boss[0].take_damage(int(boss[0].max_health) * 10, pl)
	var w := 0.0
	while w < 12.0 and (br.reaper < 0 or br._loop_at < 0.0 or br._loop_at == INF):
		for a in t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != pl and a.alive()):
			a.take_damage(int(a.max_health) * 10, pl)
		lk(br).e.state.tomes_owed = 0  # the boss's tome boxes are not this claim's: the Reaper's box is the one that opens
		lk(br).e.state.elite_owed = 0
		await t.get_tree().create_timer(0.25).timeout
		w += 0.25


func warp(t) -> void:
	## GG warps (warp-spec.md): /warp (code 4) alone lists the warp_spots rows; /warp <n> to another zone goes as Onward goes, the row's point the arrival, and the
	## load is a new run at the row's level; to this zone it is Again's new run from the row's point. A bad row is refused by the gate, and no warp goes.
	roomy()
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready(1)
	await t.get_tree().create_timer(1.0).timeout
	var k = lk(br)
	var pl = k.e.agent
	var st = k.e.state
	var rows: Array = Content.value("warp_spots", [])
	var lv: Array = Content.data("progression").levels
	ok("the shipped warp_spots rows pass the gate (%d rows: %s)" % [rows.size(), str(br.Stages.warp_problems(rows, Content.value("stages", []), lv))],
		rows.size() == 6 and br.Stages.warp_problems(rows, Content.value("stages", []), lv).is_empty())
	var bad: Array = rows.map(func(r): return r.duplicate(true))
	bad[1].attr_points = 99
	bad[4].map = "map999"
	var why: Array = br.Stages.warp_problems(bad, Content.value("stages", []), lv)
	ok("a row whose points are not its level's, and one on no stage's zone, are refused (%s)" % str(why), why.size() == 2 and why[0].begins_with("warp 2: attr_points") and why[1].begins_with("warp 5: map"))
	var said := func(m: int) -> Array: return log.slice(m).filter(func(e): return e[0] == 0x5D).map(func(e): return said_of(e[1]))
	var m := log.size()
	br._command(k, 4, "", Actor.game_s())
	var list: Array = said.call(m)
	ok("/warp alone lists the 6 rows, a line each, then how to pick (%s)" % str(list), list.size() == 7 and list[0].begins_with("1 map146") and list[5].begins_with("6 map145") and list[6].begins_with("/warp <n>"))
	while br.ally.stage < 1 or not is_instance_valid(br.ally.actor):
		await t.get_tree().create_timer(0.1).timeout
	st.gold = 500
	var hired: String = br.hire(k, 1, Actor.game_s())  # a hired henchman goes with both warps, as through a portal (coordinator 08:52Z)
	await t.get_tree().create_timer(2.5).timeout
	var hench := func() -> Array: return st.party.filter(func(r): return String(r.get("record", "")).begins_with("bridge_hench_"))
	ok("a henchman is hired before the warps ('%s', %d in the party)" % [hired, br.party.size()], hired == "" and hench.call().size() == 1 and br.party.size() == 2)
	var went := []
	var kept: Callable = br.warp_to
	br.warp_to = func(z: String, at: Array) -> void:  # as the zone change does: the carried state is made anew from his body (main.gd)
		went.append([z, at])
		st.carry = pl.carry().merged({warp = st.carry.get("warp", 0)})
	pl.set_level(6)
	br._command(k, 4, "3", Actor.game_s())
	br.warp_to = kept
	ok("/warp 3 goes to the row's zone with its point the arrival (%s), a warp carried (%s)" % [str(went), str(st.carry.get("warp"))],
		went.size() == 1 and went[0][0] == String(rows[2].map) and went[0][1] == [float(rows[2].xy[0]), float(rows[2].xy[1]), 0.0] and int(st.carry.get("warp", 0)) == 3)
	st.carry["onward"] = true  # a warp is a new run even after an Onward
	st.shrine_uses = 3  # _kit's: a new run has none
	br.party.resize(1)  # the zone's new node knows only its hero; the records stay (as demohench's act hop)
	br._go(k, Actor.game_s())
	await t.get_tree().create_timer(2.5).timeout
	ok("the henchman comes along to the other zone: in the party again from its record (%d, %d records)" % [br.party.size(), hench.call().size()],
		br.party.size() == 2 and hench.call().size() == 1 and br.party[1].stage == 3)
	ok("the load after it is a new run (_kit: shrine uses %d) at the row's level: level %d (row %d), points %d, no warp or Onward left (%s)" % [int(st.shrine_uses), int(pl.level), int(rows[2].level), int(lv[pl.level].attribute_points), str(st.carry.keys())],
		int(st.shrine_uses) == 0 and int(pl.level) == int(rows[2].level) and not st.carry.has("warp") and not st.carry.has("onward"))
	for n in ["0", "7", "x"]:
		m = log.size()
		var lvl0 := int(pl.level)
		br._command(k, 4, n, Actor.game_s())
		ok("/warp %s is refused with the usage (%s), nothing moves" % [n, str(said.call(m))], said.call(m).size() == 1 and said.call(m)[0].begins_with("/warp: usage") and int(pl.level) == lvl0)
	var here: Array = range(rows.size()).filter(func(i): return String(rows[i].map) == Game.zone and i > 0)
	var r: Dictionary = rows[here[-1]]  # the zone's last: its before-the-boss spot
	m = log.size()
	var piles := func() -> int: return t.m.get_children().filter(func(c): return c.get_script() == preload("res://loot.gd")).size()
	var piles0: int = piles.call()
	var boss = br.agents.values().map(func(e): return e.actor).filter(func(a): return is_instance_valid(a) and a.hostile and a.alive())[0]
	boss.set_meta("boss", true)  # the boss up (the 1 -> 2 after the shrine): the cut is no boss kill (rev)
	var owed := [int(st.tomes_owed), int(st.elite_owed), br.loops]
	br._command(k, 4, str(here[-1] + 1), Actor.game_s())
	await t.get_tree().create_timer(1.0).timeout
	var lines: Array = said.call(m)
	ok("the cut of a live boss is no kill: tomes owed +%d (the row's %d), elite %d -> %d, loops %d -> %d, _loop_at %.0f, no loop or clear line (%s)" % [int(st.tomes_owed) - owed[0], int(r.tomes), owed[1], int(st.elite_owed), owed[2], br.loops, br._loop_at, str(lines)],
		int(st.tomes_owed) - owed[0] == int(r.tomes) and int(st.elite_owed) == owed[1] and br.loops == owed[2] and br._loop_at < 0 and not lines.any(func(x): return x.begins_with("Loop ") or x == String(br.cfg.clear_line)))
	ok("the cut pays nothing: no new drop on the ground (%d piles, %d before)" % [piles.call(), piles0], piles.call() == piles0)
	ok("the henchman stays through this zone's warp too (%d, %d records), beside him (%.0f u)" % [br.party.size(), hench.call().size(), Game.to_ref(br.party[1].actor.global_position).distance_to(Game.to_ref(pl.global_position)) if br.party.size() > 1 else -1.0],
		br.party.size() == 2 and hench.call().size() == 1 and is_instance_valid(br.party[1].actor) and Game.to_ref(br.party[1].actor.global_position).distance_to(Game.to_ref(pl.global_position)) < 500.0)
	var at := Game.to_ref(pl.global_position)
	var spot := Vector2(float(r.xy[0]), float(r.xy[1]))
	var moved: Array = log.slice(m).filter(func(e): return e[0] == 0x2C and e[1].decode_u32(2) == int(k.e.wire_agent))
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != pl and a.alive())
	var near: float = foes.map(func(a): return Game.to_ref(a.global_position).distance_to(at)).reduce(func(a, b): return minf(a, b), INF)
	ok("/warp %d in this zone: he stands at the row's point (%.0f u off), a 0x2C says so (%d), level %d (row %d), plane %d" % [here[-1] + 1, at.distance_to(spot), moved.size(), int(pl.level), int(r.level), Game.nav.plane_at(pl.global_position) if Game.nav != null else -1],
		at.distance_to(spot) < 200.0 and moved.size() >= 1 and int(pl.level) == int(r.level) and (Game.nav == null or int(pl.plane) == Game.nav.plane_at(pl.global_position)))
	ok("the boss is not up yet and no foe is in aggro range of the spot (the nearest %.0f u, %d foes)" % [near, foes.size()],
		not foes.any(func(a): return a.has_meta("boss")) and near > float(Content.range_in("earshot_aggro", 1000.0)))
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())


func bosszone(t) -> void:
	## Decision 14: on the act's boss zone (the stage row with boss_zone) the Reaper offers Rest and Again. Again: the zone again with every foe knob loop_level_step higher, and she
	## keeps her level, gold and bar (knob again_keeps 1; 0: a new run's kit). Rest: the won line, the act in her saved acts_won, the hub.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready(1)
	await t.get_tree().create_timer(1.0).timeout
	var k = lk(br)
	var pl = k.e.agent
	var st = k.e.state
	var end: Dictionary = br.cfg.hub.reaper.end
	var keeps := int(Content.knob("again_keeps")) == 1
	var step := int(Content.knob("loop_level_step"))
	st.acts_won = []
	pl.set_level(5)
	st.gold = 777
	var bar0: Array = pl.bar.duplicate()
	var foes := func() -> Array: return t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a != pl and a.alive() and a.has_meta("creature"))
	var was := {}  # creature id -> the levels it stands at on the first load
	for a in foes.call():
		was[int(a.get_meta("creature"))] = was.get(int(a.get_meta("creature")), []) + [int(a.level)]
	var boss_of := func() -> Array: return t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.has_meta("boss") and a.alive()).map(func(a): return [int(a.level), String(a.display_name)])
	var boss0: Array = boss_of.call()
	var b0_nodes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.has_meta("boss") and a.alive())
	ok("g8: Catacombs act boss is creature 3049 carrying Eviscerate (338): %s" % str(b0_nodes.map(func(a): return [int(a.get_meta("creature", 0)), a.bar])),
		b0_nodes.size() == 1 and int(b0_nodes[0].get_meta("creature", 0)) == 3049 and b0_nodes[0].bar.map(func(x): return int(x)).has(338))
	await _boss_down(t, br, pl)
	var rows: Array = br._reaper_rows(k)
	var i81: Array = range(log.size()).filter(func(i): return log[i][0] == 0x81)
	var lv0 := int(pl.level)
	var party0: int = br.party.size()
	var sent: Array = log.slice(i81.back() if not i81.is_empty() else log.size()).filter(func(e): return e[0] == 0x7E).map(func(e): return e[1].decode_u32(263))
	ok("the boss zone's Reaper offers Rest and Onward (171: the loop again; spec, author 12 Nov), not the Onward to a next stage or Return: rows %s, the box's buttons on the wire %s" % [str(rows.map(func(r): return int(r.id))), str(sent)],
		br.reaper >= 0 and rows.map(func(r): return int(r.id)) == end.buttons.map(func(b): return int(b.id)) and rows.map(func(r): return String(r.text)) == ["Rest", "Onward"]
		and sent.slice(0, 2) == end.buttons.map(func(b): return int(b.id)) and not sent.any(func(b): return br.cfg.hub.reaper.buttons.any(func(o): return int(o.id) == b)))
	var again_went := []
	var leave_kept: Callable = br.leave_to
	br.leave_to = func(z: String) -> void:  # g6: Onward (171) loops back to Tier 1 (map146) with loop + 1 carried
		again_went.append(z)
		st.carry = pl.carry()
	br._datagram(tg(dg(0x3B, [["u", int(end.buttons[1].id)]])), Actor.game_s())
	await t.get_tree().create_timer(0.4).timeout
	br.leave_to = leave_kept
	ok("g6: Onward (171) loops back to Tier 1 (%s) carrying loop %d and onward=%s" % [str(again_went), int(st.carry.get("loop", 0)), str(st.carry.get("onward", false))],
		again_went == ["map146"] and int(st.carry.get("loop", 0)) == 1 and bool(st.carry.get("onward", false)) == keeps)
	if keeps:
		ok("Again keeps her (knob again_keeps 1): level %d (%d at the pick), %d gold, bar %s, a party of %d" % [int(pl.level), lv0, int(st.gold), str(pl.bar), br.party.size()], lv0 >= 5 and int(pl.level) == lv0 and int(st.gold) == 777 and pl.bar == bar0 and br.party.size() == party0)
	else:
		ok("Again with knob again_keeps 0 starts a new run: level %d, %d gold" % [int(pl.level), int(st.gold)], int(pl.level) == int(br.cfg.start_level) and int(st.gold) == int(br.cfg.start_gold))
	t.m.set_meta("loop", int(st.carry.get("loop", 0)))  # verify foe & boss level scaling on loop 1
	br._next_loop(Actor.game_s(), keeps)
	await t.get_tree().create_timer(1.5).timeout
	var now_foes: Array = foes.call()
	var known: Array = now_foes.filter(func(a): return was.has(int(a.get_meta("creature"))))
	var up: Array = known.filter(func(a): return was[int(a.get_meta("creature"))].has(int(a.level) - step))
	ok("loop %d spawns every foe %d level(s) higher: %d of %d foes of a creature seen before stand a step above a level it had" % [int(t.m.get_meta("loop", 0)), step, up.size(), known.size()],
		br.reaper == -1 and int(t.m.get_meta("loop", 0)) == 1 and step > 0 and known.size() >= 5 and up.size() == known.size()
		and now_foes.any(func(a): return a.has_meta("boss")))
	var boss1: Array = boss_of.call()
	ok("the boss steps with its foes, and its label says the level it stands at: level and label %s on the first load, %s after Again (the step %d)" % [str(boss0.map(func(b): return [b[0], b[1].contains("L%d" % b[0])])), str(boss1.map(func(b): return [b[0], b[1].contains("L%d" % b[0])])), step],
		boss0.size() == 1 and boss1.size() == 1 and boss1[0][0] == boss0[0][0] + step and (not boss1[0][1].begins_with("Boss L") or boss1[0][1] == "Boss L%d" % boss1[0][0]) and boss0[0][1].begins_with("Boss L") == boss1[0][1].begins_with("Boss L"))
	await _boss_down(t, br, pl)
	var went := []
	br.leave_to = func(z: String) -> void:  # as the zone change does: the carried state is made anew from her body (main.gd)
		went.append(z)
		st.carry = pl.carry()
	var m := log.size()
	br._datagram(tg(dg(0x3B, [["u", int(end.buttons[0].id)]])), Actor.game_s())
	await t.get_tree().create_timer(0.4).timeout
	br.leave_to = leave_kept
	var said: Array = log.slice(m).filter(func(e): return e[0] == 0x5D).map(func(e): return said_of(e[1]))
	ok("Rest: the act in her acts_won (%s), then the hub (%s), no Onward carried; the won line is not said in the hop's tick (%s), it is carried" % [str(st.acts_won), str(went), str(said)],
		not said.has(String(end.won_line)) and st.carry.get("won_line", "") == String(end.won_line) and st.acts_won == ["act2"] and went == [String(end.hub)] and not st.carry.get("onward", false))
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())
	var loop_was := int(t.m.get_meta("loop", 0))
	m = log.size()
	br._go(k, Actor.game_s())  # the next run's start (no Onward carried): her arrival after the hop
	var at_hub: Array = log.slice(m).filter(func(e): return e[0] == 0x5D).map(func(e): return said_of(e[1]))
	m = log.size()
	br._go(k, Actor.game_s())
	var later: Array = log.slice(m).filter(func(e): return e[0] == 0x5D).map(func(e): return said_of(e[1]))
	ok("the won line goes out after the arrival, once: %d time(s) at the arrival's load, before the seed line (%s), %d at the load after it" % [at_hub.count(String(end.won_line)), str(at_hub.find(String(end.won_line)) < at_hub.find(String(br.cfg.seed_line).format({seed = Game.rng.seed}))), later.count(String(end.won_line))],
		at_hub.count(String(end.won_line)) == 1 and at_hub.has(String(br.cfg.seed_line).format({seed = Game.rng.seed})) and later.count(String(end.won_line)) == 0 and not st.carry.has("won_line"))
	var sv = load("res://save.gd")
	sv.write(pl, Game.zone, "bosszone test")
	st.acts_won = []
	sv.read({})
	ok("the won flag is saved: written and read back (%s)" % str(Game.me.acts_won), Game.me.acts_won == ["act2"])
	ok("a new run starts at the foes' own levels again: loop %d -> %d" % [loop_was, int(t.m.get_meta("loop", 0))], loop_was == 1 and int(t.m.get_meta("loop", 0)) == 0)


func boss_down(t) -> void:
	## --demotest=bossdown (milestone FIX 1; modules foes, heroes, bridge, chests, waves): a player who is DOWN when the boss dies still gets the Reaper and the Onward box: the Reaper stands at once,
	## the box waits for her (no box over a fallen player), and it comes after her resurrection (shrine_respawn, then the hub grace). The party wins, the dead are raised: no loop is lost to a death at the kill.
	var br = t.m.get_node("Bridge")
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(1.0).timeout
	var k = lk(br)
	var pl = t.m._player
	var boss: Node = t.get_tree().get_nodes_in_group("actors").filter(func(x): return x.hostile and x.has_meta("boss") and br.agents.has(x.get_instance_id()))[0]
	var no_res := _no_res(br)  # B1-7: her kit holds the resurrection signet and she would raise the fallen player under this row
	pl.take_damage(int(pl.max_health) * 10, boss)
	await t.get_tree().physics_frame
	ok("the player is down before the boss falls", pl._dead or pl.health <= 0)
	var m := log.size()
	boss.take_damage(int(boss.max_health) * 10, pl)
	await t.get_tree().physics_frame
	ok("the boss is down while she is down: the Reaper stands (agent %d) and the hub box is due (%s)" % [br.reaper, str(br._loop_at)], br.reaper >= 0 and br._loop_at == INF)
	await take_owed(t, br)  # CR fix 2: her REWARD and the boss's tome are taken while she is DOWN, so nothing owed holds the hub box: only her fall does (a mutant that ignores her fall opens the two buttons over her)
	await t.get_tree().create_timer(4.0).timeout
	var two := func(from: int) -> int: return log.slice(from).filter(func(e): return e[0] == 0x7E and e[1].decode_u32(263) in [139, 140, 160, 161]).size()  # Q18: 146's box is tier 2's two stage choices (160, 161) and Return (140); 139 the bare Onward
	ok("no hub box over a fallen player: none of the Reaper's two buttons after 4 s down (%d), the box is still due (%s)" % [two.call(m), str(br._loop_at)], pl._dead and two.call(m) == 0 and br._loop_at == INF)
	_res_back(no_res)  # B1-6: no shrine in a run: her signet stands her up
	var by: float = Actor.game_s() + 20.0
	var cap := 0
	while pl._dead and Actor.game_s() < by and cap < 20000:
		await t.get_tree().physics_frame
		cap += 1
	ok("she is resurrected (by her ally's signet) and the Reaper still stands (agent %d)" % br.reaper, not pl._dead and pl.health > 0 and br.reaper >= 0)
	by = Actor.game_s() + Content.knob("bridge_hub_grace_s") + 10.0
	cap = 0
	while br._loop_at == INF and Actor.game_s() < by and cap < 20000:
		await t.get_tree().physics_frame
		cap += 1
	await t.get_tree().create_timer(1.0).timeout
	ok("then the Onward box: the Reaper's stage choice (GG: map161 alone) and Return (%d), its open time kept (%s)" % [two.call(m), str(br._loop_at)], two.call(m) == 2 and br._loop_at < INF)
	var bid: int = br.tome_page.boss  # fix/loot: the fallen boss's body stays past the foes' despawn time, so a capture box's boss row can name it, not the player
	var d8: Array = log.slice(m).filter(func(e): return e[0] == 0xD8).map(func(e): return e[1].decode_u32(6))
	ok("fix/loot: long after the kill the boss's body (agent %d) is still the client's (no 0x21: %d), and every capture box since names it in its boss row (%s), not her (%d)" % [bid, log.slice(m).filter(func(e): return e[0] == 0x21 and e[1].decode_u32(2) == bid).size(), str(d8), int(k.agent_id())],
		bid > 0 and br.wire.live.has(bid) and log.slice(m).filter(func(e): return e[0] == 0x21 and e[1].decode_u32(2) == bid).is_empty() and not d8.is_empty() and d8.all(func(a): return a == bid))
	ok("0 dropped (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())
