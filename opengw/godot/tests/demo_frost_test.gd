extends RefCounted
## Frost chasm & combat parity tests, split from demo_test.gd and delegated via demo_test.gd:run().

const Game := preload("res://game.gd")
const Actor := preload("res://actor.gd")
const Content := preload("res://content.gd")
const PartyAI := preload("res://party_ai.gd")

var host


func _init(h) -> void:
	host = h


func ok(label: String, good: bool) -> void:
	host.ok(label, good)


func tg(b: PackedByteArray) -> PackedByteArray:
	return host.tg(b)


func dg(h: int, vals: Array) -> PackedByteArray:
	return host.dg(h, vals)


func frost_chasm(t) -> void:
	## --demotest=frost_chasm (--mods=foes,heroes,bridge,knobs --zone=map161 --hero --knob=frost_hazards=1):
	## Verifies the snow-chasm protocol notes parity: environmental frost slow (skill 493, 0.25x speed -> 72 u/s) on player, hero, and foes,
	## 0x27 speed sync on player & hero + walk_speed lockstep, smooth 2.0 s pulse refresh without spurious 0x44, clean 5.0 s recovery (0x44 + 0x27 288 u/s),
	## and scout proximity/combat/clear barks (0x5D).
	var br = t.m.get_node_or_null("Bridge")
	ok("bridge loaded on map161", br != null and Game.zone == "map161")
	if br == null:
		return
	br.listen(false)
	var log := []
	br.wire.sink = func(h: int, bytes: PackedByteArray) -> void: log.append([h, bytes])
	br.fake_ready()
	await t.get_tree().create_timer(Content.knob("bridge_ready_settle_s") + 1.5).timeout
	var lk = br._links()[0]
	var pl = lk.e.agent
	var hero = br.ally.actor
	var foes: Array = t.get_tree().get_nodes_in_group("actors").filter(func(a): return a.hostile and a.alive() and br._id(a) > 0)
	ok("player, hero, and foes live on wire (foes=%d)" % foes.size(), pl != null and hero != null and br.ally.stage >= 2 and foes.size() >= 3)
	if pl == null or hero == null or foes.size() < 3:
		return
	var since := func(m: int, h: int) -> Array: return log.slice(m).filter(func(x): return x[0] == h)

	# 1. Place a frost patch right on the player + hero + foe[0] and tick
	var pat: Vector2 = br._ref(pl)
	hero.global_position = pl.global_position + Vector3(1.5, 0.0, 0.0)
	var f0 = foes[0]
	f0.global_position = pl.global_position + Vector3(3.0, 0.0, 0.0)
	var mark := log.size()
	br.frost.enable([{xy = pat, r = 650.0}], Actor.game_s())
	br.frost.tick(Actor.game_s())
	br.effects_poll(Actor.game_s())
	var m5d_entry: Array = since.call(mark, 0x5D)
	var m42: Array = since.call(mark, 0x42).filter(func(x): return x[1].decode_u16(6) == 493)
	var m27_pl: Array = since.call(mark, 0x27).filter(func(x): return x[1].decode_u32(2) == lk.agent_id())
	var m27_hero: Array = since.call(mark, 0x27).filter(func(x): return x[1].decode_u32(2) == int(br.ally.id))
	ok("scout entry bark sent via 0x5D (%d)" % m5d_entry.size(), not m5d_entry.is_empty())
	ok("frost 493 applied via 0x42 to player, hero, and foe (%d >= 3)" % m42.size(), m42.size() >= 3)
	ok("speed_mult dropped to 0.25 on player (%.2f), hero (%.2f), and foe (%.2f)" % [pl.effects.speed_mult(), hero.effects.speed_mult(), f0.effects.speed_mult()],
		is_equal_approx(pl.effects.speed_mult(), 0.25) and is_equal_approx(hero.effects.speed_mult(), 0.25) and is_equal_approx(f0.effects.speed_mult(), 0.25))
	var pl_spd: float = m27_pl[-1][1].decode_float(6) if not m27_pl.is_empty() else -1.0
	var hero_spd: float = m27_hero[-1][1].decode_float(6) if not m27_hero.is_empty() else -1.0
	ok("player 0x27 slowed to ~72 u/s (got %.1f, walk_speed %.1f)" % [pl_spd, lk.walk_speed],
		not m27_pl.is_empty() and absf(pl_spd - 72.0) < 1.5 and absf(lk.walk_speed - 72.0) < 1.5)
	ok("hero 0x27 slowed to ~72 u/s (got %.1f)" % hero_spd,
		not m27_hero.is_empty() and absf(hero_spd - 72.0) < 1.5)

	# 2. Smooth 2.0 s refresh: standing in patch refreshes duration via 0x43 + emits 0xA1 ground FX 769 without 0x44 tear-down
	mark = log.size()
	pl.effects.boosts["slow"][493][1] = 2.5
	br.frost._next_pulse = Actor.game_s() - 0.1
	br.frost.tick(Actor.game_s())
	br.effects_poll(Actor.game_s())
	var m44_refresh: Array = since.call(mark, 0x44)
	var m43_refresh: Array = since.call(mark, 0x43)
	var ma1_refresh: Array = since.call(mark, 0xA1)
	var ref_left: float = float(pl.effects.boosts["slow"][493][1])
	ok("2.0 s frost pulse refreshes via 0x43 (%d >= 3) + 0xA1 ground FX (%d) to 5.0 s (got %.2f) with zero 0x44 flicker (%d)" % [m43_refresh.size(), ma1_refresh.size(), ref_left, m44_refresh.size()],
		absf(ref_left - 5.0) < 0.05 and m44_refresh.is_empty() and m43_refresh.size() >= 3 and not ma1_refresh.is_empty())

	# 3. Clean recovery after leaving patch (simulate 5.1 s elapsed outside patch)
	br.frost.patches.clear()
	mark = log.size()
	pl.effects._physics_process(5.1)
	hero.effects._physics_process(5.1)
	br.effects_poll(Actor.game_s())
	var m44_end: Array = since.call(mark, 0x44)
	var m27_rec: Array = since.call(mark, 0x27).filter(func(x): return x[1].decode_u32(2) == lk.agent_id())
	var rec_spd: float = m27_rec[-1][1].decode_float(6) if not m27_rec.is_empty() else -1.0
	ok("exiting frost emits 0x44 (%d >= 2) and restores player speed_mult to 1.0 (%.2f)" % [m44_end.size(), pl.effects.speed_mult()],
		m44_end.size() >= 2 and is_equal_approx(pl.effects.speed_mult(), 1.0))
	ok("player 0x27 restored to ~288 u/s (got %.1f, walk_speed %.1f)" % [rec_spd, lk.walk_speed],
		not m27_rec.is_empty() and absf(rec_spd - 288.0) < 1.5 and absf(lk.walk_speed - 288.0) < 1.5)

	# 4. Combat engagement + 3-foe pack clear triggers scout barks
	mark = log.size()
	f0.target = pl
	br.frost.tick(Actor.game_s())
	var m5d_eng: Array = since.call(mark, 0x5D)
	ok("combat engagement triggers scout ambush bark (%d)" % m5d_eng.size(), not m5d_eng.is_empty())
	mark = log.size()
	for i in range(3):
		br.frost.on_foe_death(Actor.game_s())
	var m5d_clr: Array = since.call(mark, 0x5D)
	ok("clearing 3 foes triggers scout pack-clear bark (%d)" % m5d_clr.size(), not m5d_clr.is_empty())

	# 5. Live combat parity: 0xA3 [17] crit, 0xA3 [61] heal, 0x9F [32] max-HP-reached, 0x35 IAS modifier, 0x9F [21]/0xA0 [20] skill FX
	mark = log.size()
	br._tap("attack_hit", pl, {attacker = pl, target = f0, skill_id = 0, amount = 42, crit = true})
	var a3_crit: Array = since.call(mark, 0xA3).filter(func(x): return x[1].decode_u32(2) == 17)
	ok("critical attack_hit sends 0xA3 [17] crit popup (%d)" % a3_crit.size(), a3_crit.size() == 1)

	mark = log.size()
	pl.effects.sources["test_regen"] = 2
	br._tap("hp", pl, {hp = pl.max_health, max = pl.max_health, delta = 45, by = hero})
	var a3_heal: Array = since.call(mark, 0xA3).filter(func(x): return x[1].decode_u32(2) == 61)
	var f9_maxhp: Array = since.call(mark, 0x9F).filter(func(x): return x[1].decode_u32(2) == 32)
	ok("skill heal sends 0xA3 [61] green heal popup (%d) and 0x9F [32] max-HP-reached (%d)" % [a3_heal.size(), f9_maxhp.size()],
		a3_heal.size() == 1 and f9_maxhp.size() == 1)

	mark = log.size()
	pl.effects.boosts["attack"] = {346: [0.33, 8.0]}
	br.effects_poll(Actor.game_s())
	var m35_ias: Array = since.call(mark, 0x35).filter(func(x): return x[1].decode_u32(2) == lk.agent_id())
	var ias_mod: float = m35_ias[-1][1].decode_float(10) if not m35_ias.is_empty() else -1.0
	ok("33% IAS syncs 0x35 weapon_modifier to ~0.67 (got %.2f)" % ias_mod, not m35_ias.is_empty() and absf(ias_mod - 0.67) < 0.02)

	mark = log.size()
	lk.casting[26] = 1
	br.cast.finished(pl, {skill_id = 26, target = f0}, Actor.game_s())
	var a0_tfx: Array = since.call(mark, 0xA0).filter(func(x): return x[1].decode_u32(2) == 20 and x[1].decode_u32(14) == 47)
	ok("targeted skill 26 fires 0xA0 [20] target FX 47 (%d)" % a0_tfx.size(), Content.data("skill_wire_fx").is_empty() or a0_tfx.size() == 1)

	var models: Dictionary = Content.data("models")
	ok("5 snow-chasm enemy models registered in models.json",
		["foe6523", "foe6522", "foe6520", "foe6530", "foe5895"].all(func(k): return models.has(k)))

	# 6. General 0x43 recast renew, 0x9F [6/7] aura attach/detach, 0xA1 spell ground FX, 0xA7 spell impact, 0xA3 [52] energy gain, 0xF0 crippled bit 0x0008
	mark = log.size()
	pl.effects.boosts["armor"] = {169: [20, 10.0]}
	br.effect_started(pl, 169, Actor.game_s())
	br.effects_poll(Actor.game_s())
	var a6: Array = since.call(mark, 0x9F).filter(func(x): return x[1].decode_u32(2) == 6)
	mark = log.size()
	br.effect_started(pl, 169, Actor.game_s())
	br.effects_poll(Actor.game_s())
	var r43: Array = since.call(mark, 0x43)
	var r44: Array = since.call(mark, 0x44)
	mark = log.size()
	br.effect_ended(pl, 169, Actor.game_s())
	var a7_aura: Array = since.call(mark, 0x9F).filter(func(x): return x[1].decode_u32(2) == 7)
	ok("general recast sends 0x43 (%d) with no 0x44 (%d), and 0x9F [6/7] auras (%d/%d)" % [r43.size(), r44.size(), a6.size(), a7_aura.size()],
		r43.size() == 1 and r44.is_empty() and (Content.data("skill_wire_fx").is_empty() or (a6.size() >= 1 and a7_aura.size() >= 1)))

	mark = log.size()
	f0.global_position = pl.global_position + Vector3(600.0 * Game.SCALE, 0.0, 0.0)
	lk.casting[186] = 1
	br.cast.finished(pl, {skill_id = 186, target = f0}, Actor.game_s())
	br.effects_poll(Actor.game_s() + 2.0)
	var ma1_spell: Array = since.call(mark, 0xA1).filter(func(x): return x[1].decode_u16(16) == 344)
	var ma7_spell: Array = since.call(mark, 0xA7)
	ok("spell 186 emits 0xA1 ground FX 344 (%d) and 0xA7 projectile impact (%d)" % [ma1_spell.size(), ma7_spell.size()],
		Content.data("skill_wire_fx").is_empty() or (ma1_spell.size() == 1 and ma7_spell.size() >= 1))

	pl.energy = maxf(0.0, pl.energy_cap() - 10.0)
	mark = log.size()
	preload("res://fx.gd").gain_energy(pl, 5)
	var a3_en: Array = since.call(mark, 0xA3).filter(func(x): return x[1].decode_u32(2) == 52)
	pl.energy = pl.energy_cap()
	mark = log.size()
	preload("res://fx.gd").gain_energy(pl, 5)
	var a3_en_full: Array = since.call(mark, 0xA3).filter(func(x): return x[1].decode_u32(2) == 52)
	ok("gain_energy emits 0xA3 [52] when below cap (%d) and stays quiet at cap (%d)" % [a3_en.size(), a3_en_full.size()], a3_en.size() == 1 and a3_en_full.is_empty())

	pl.health = maxi(1, pl.max_health - 50)
	mark = log.size()
	preload("res://fx.gd").heal(pl, 25)
	var a3_fx_heal: Array = since.call(mark, 0xA3).filter(func(x): return x[1].decode_u32(2) == 61 and x[1].decode_float(14) > 0.0)
	mark = log.size()
	br._tap("hp", pl, {hp = pl.health + 2, max = pl.max_health, delta = 2, by = null})
	var a3_regen: Array = since.call(mark, 0xA3).filter(func(x): return x[1].decode_u32(2) == 61)
	ok("Fx.heal emits 0xA3 [61] green heal popup (%d) while passive regen stays quiet (%d)" % [a3_fx_heal.size(), a3_regen.size()],
		a3_fx_heal.size() == 1 and a3_regen.is_empty())

	pl.energy = maxf(pl.energy, 10.0)
	mark = log.size()
	preload("res://fx.gd").lose_energy(pl, 4)
	var a3_eloss: Array = since.call(mark, 0xA3).filter(func(x): return x[1].decode_u32(2) == 52 and x[1].decode_float(14) < 0.0)
	ok("Fx.lose_energy emits 0xA3 [52] negative energy drain popup (%d)" % a3_eloss.size(), a3_eloss.size() == 1)

	mark = log.size()
	pl.effects.conditions["crippled"] = 4.0
	br.effects_poll(Actor.game_s())
	var f0_crip: Array = since.call(mark, 0xF0).filter(func(x): return x[1].decode_u32(2) == lk.agent_id() and (x[1].decode_u32(6) & 0x0008) != 0)
	ok("crippled sets 0xF0 bit 0x0008 (%d)" % f0_crip.size(), not f0_crip.is_empty())

	# 7. Low-hanging 6: block/miss feedback, instant interrupt, hero rez FX, scout NPC body, Ranger pet on wire, hero_cap knob
	ok("live Scout NPC spawned on wire (id=%d)" % br.frost.scout_id, br.frost.scout_id > 0 and br.wire.live.has(br.frost.scout_id))
	mark = log.size()
	br._tap("attack_blocked", pl, {attacker = pl, target = f0, skill_id = 0})
	br._tap("attack_miss", pl, {attacker = pl, target = f0, skill_id = 0})
	var a0_blk: Array = since.call(mark, 0xA0).filter(func(x): return x[1].decode_u32(2) == 19)
	var f9_mis: Array = since.call(mark, 0x9F).filter(func(x): return x[1].decode_u32(2) == 3)
	ok("attack_blocked sends 0xA0 [19] (%d) and attack_miss sends 0x9F [3] (%d)" % [a0_blk.size(), f9_mis.size()], a0_blk.size() == 1 and f9_mis.size() == 1)

	mark = log.size()
	lk.casting[186] = 1
	br._tap("cast_interrupt", pl, {skill_id = 186, why = "test", real = true})
	var e2_int: Array = since.call(mark, 0xE2)
	var f9_int: Array = since.call(mark, 0x9F).filter(func(x): return x[1].decode_u32(2) == 59)
	ok("instant cast_interrupt sends 0x9F [59] (%d) and 0xE2 (%d)" % [f9_int.size(), e2_int.size()], f9_int.size() == 1 and e2_int.size() == 1)

	mark = log.size()
	br.ally.down = true
	br.ally.raise(Actor.game_s())
	var f9_rez: Array = since.call(mark, 0x9F).filter(func(x): return x[1].decode_u32(2) == 21 and x[1].decode_u32(10) == 45)
	ok("hero raise sends rez FX 0x9F [21, id, 45] (%d)" % f9_rez.size(), f9_rez.size() == 1)

	Content.overrides["hero_cap"] = 7
	ok("hero_cap=7 raises PartyAI.party_size to 8 (got %d)" % PartyAI.party_size({id = "map161"}), PartyAI.party_size({id = "map161"}) == 8)
	Content.overrides.erase("hero_cap")

	# 8. party_numbers toggle (default ON = 1): all live agents' outgoing damage, incoming damage, heals, and energy attribute cause to player agent so the client pops them
	var f1 = foes[1]
	mark = log.size()
	br._tap("attack_hit", hero, {attacker = hero, target = f0, skill_id = 0, amount = 25, crit = false})
	br._tap("attack_hit", f0, {attacker = f0, target = hero, skill_id = 0, amount = 18, crit = false})
	br._tap("hp", hero, {hp = hero.max_health, max = hero.max_health, delta = 30, by = hero})
	br._tap("attack_hit", f0, {attacker = f0, target = f1, skill_id = 0, amount = 19, crit = false})
	var a3_on: Array = since.call(mark, 0xA3)
	ok("party_numbers=1 (default) remaps hero and non-party foe causes to player agent %d (%d/4)" % [lk.agent_id(), a3_on.filter(func(x): return x[1].decode_u32(10) == lk.agent_id()).size()],
		a3_on.size() == 4 and a3_on.all(func(x): return x[1].decode_u32(10) == lk.agent_id()))
	Content.overrides["party_numbers"] = 0
	mark = log.size()
	br._tap("attack_hit", hero, {attacker = hero, target = f0, skill_id = 0, amount = 25, crit = false})
	br._tap("attack_hit", f0, {attacker = f0, target = f1, skill_id = 0, amount = 19, crit = false})
	var a3_off: Array = since.call(mark, 0xA3)
	ok("party_numbers=0 restores hero (%d) and foe (%d) own cause ids" % [int(br.ally.id), br._id(f0)],
		a3_off.size() == 2 and a3_off[0][1].decode_u32(10) == int(br.ally.id) and a3_off[1][1].decode_u32(10) == br._id(f0))
	Content.overrides.erase("party_numbers")

	# 9. Uniform multi-hero party[] (hero_cap=7): 4 recruited heroes each get distinct hero_id, 0x74/0x72/0x1C3, 0x144 stream, 0x37/0xB7/0xDA, /drive, 0x1A flag, and clean dismiss + re-recruit
	Content.overrides["hero_cap"] = 7
	var mh_mark := log.size()
	var mh_now := Actor.game_s()
	for extra_rid in ["hero_46", "hero_47", "hero_48"]:
		br.hero_pick._toggle(lk, extra_rid, true, mh_now)
	var mh_t := mh_now + Content.knob("ally_model_wait_s") + Content.knob("ally_row_wait_s") + 0.5
	for _step in range(4):
		br._poll(mh_t)
		mh_t += 0.2
	var heroes: Array = br.party.filter(func(m): return m.is_hero() and m.stage >= 3)
	var hids: Array = heroes.map(func(m): return int(m.hero_id))
	var aids: Array = heroes.map(func(m): return int(m.id))
	var npcs: Array = heroes.map(func(m): return int(m.cfg.npc))
	var plys: Array = heroes.map(func(m): return int(m.cfg.player))
	var uniq := func(arr: Array) -> bool: return arr.all(func(x): return arr.count(x) == 1)
	ok("multi-hero: 4 heroes at stage 3 with distinct hero_ids %s, agents %s, npcs %s, players %s" % [str(hids), str(aids), str(npcs), str(plys)],
		heroes.size() == 4 and hids.all(func(x): return x > 0) and uniq.call(hids) and uniq.call(aids) and uniq.call(npcs) and uniq.call(plys))
	var all_wire_ok := true
	for m in heroes.slice(1):
		var hid := int(m.hero_id)
		var aid := int(m.id)
		var sid: int = int(br.Ally.STREAM) + hid
		var has_74: bool = since.call(mh_mark, 0x74).any(func(x): return x[1].decode_u16(2) == hid)
		var has_144: bool = since.call(mh_mark, 0x144).any(func(x): return x[1].decode_u16(2) == sid)
		var has_72: bool = since.call(mh_mark, 0x72).any(func(x): return x[1].decode_u16(2) == hid and x[1].decode_u32(4) == aid and x[1].decode_u32(8) == sid)
		var has_1c3: bool = since.call(mh_mark, 0x1C3).any(func(x): return x[1].decode_u16(6) == aid and x[1].decode_u8(8) == hid)
		var has_37: bool = since.call(mh_mark, 0x37).any(func(x): return x[1].decode_u32(2) == aid)
		var has_b7: bool = since.call(mh_mark, 0xB7).any(func(x): return x[1].decode_u32(2) == aid)
		var has_da: bool = since.call(mh_mark, 0xDA).any(func(x): return x[1].decode_u32(2) == aid)
		all_wire_ok = all_wire_ok and has_74 and has_144 and has_72 and has_1c3 and has_37 and has_b7 and has_da
	ok("multi-hero: each recruited hero sent 0x74, 0x144 (STREAM+hero_id), 0x72, 0x1C3, 0x37, 0xB7, 0xDA", all_wire_ok)
	var h2 = heroes[1]
	var h3 = heroes[2]
	var drv_mark := log.size()
	br._command(lk, 2, String(h2.actor.display_name), mh_t)
	var drv2_ok: bool = lk.drive == h2 and since.call(drv_mark, 0x22).any(func(x): return x[1].decode_u32(2) == int(h2.id))
	drv_mark = log.size()
	br._command(lk, 2, String(h3.actor.display_name), mh_t + 0.1)
	var drv3_ok: bool = lk.drive == h3 and since.call(drv_mark, 0x22).any(func(x): return x[1].decode_u32(2) == int(h3.id))
	br._command(lk, 2, "", mh_t + 0.2)
	ok("multi-hero: /drive works on hero #2 (%s) and hero #3 (%s) and hands back cleanly" % [h2.row, h3.row], drv2_ok and drv3_ok and lk.drive == null)
	var flg_mark := log.size()
	var fp: Vector2 = br._ref(pl)
	br._datagram(tg(dg(0x1A, [["u", int(h2.id)], ["f", fp.x], ["f", fp.y], ["u", 0]])), mh_t + 0.3)
	br._datagram(tg(dg(0x1A, [["u", int(h3.id)], ["f", fp.x], ["f", fp.y], ["u", 0]])), mh_t + 0.3)
	var flg_ids: Array = since.call(flg_mark, 0x66).map(func(x): return int(x[1].decode_u32(2)))
	ok("multi-hero: 0x1A flag echoes 0x66 for hero #2 and hero #3 (%s)" % str(flg_ids), int(h2.id) in flg_ids and int(h3.id) in flg_ids)
	var seat_freed := int(h2.seat)
	br.hero_pick._toggle(lk, h2.row, false, mh_t + 0.4)
	br.hero_pick._toggle(lk, "hero_49", true, mh_t + 0.5)
	var h49 = br.party.filter(func(m): return m.is_hero() and m.row == "hero_49")
	ok("multi-hero: dismissing hero #2 and recruiting hero_49 reuses freed seat %d without colliding" % seat_freed,
		h49.size() == 1 and int(h49[0].seat) == seat_freed and uniq.call(br.party.map(func(m): return int(m.seat))) and uniq.call(br.party.map(func(m): return int(m.hero_id))))
	Content.overrides.erase("hero_cap")

	# 10. ZoneTriggers unit coverage: circle + box volumes, contains/matching/remove/clear, stateful poll on_enter/on_stay/on_exit
	var zt = preload("res://zone_triggers.gd").new()
	zt.add_circle("c1", Vector2(100.0, 200.0), 50.0, "hazard", {k = 1})
	zt.add_box("b1", Rect2(Vector2(200.0, 200.0), Vector2(100.0, 100.0)), "safe", {k = 2})
	var geom_ok: bool = zt.contains("c1", Vector2(120.0, 200.0)) and not zt.contains("c1", Vector2(160.0, 200.0)) \
		and zt.contains("b1", Vector2(250.0, 250.0)) and not zt.contains("b1", Vector2(199.0, 250.0)) \
		and zt.matching(Vector2(120.0, 200.0), "hazard").size() == 1 and zt.matching(Vector2(120.0, 200.0), "safe").is_empty()
	var zt_events := []
	var zt_pos := {e1 = Vector2(100.0, 200.0)}
	var zt_cb := {
		on_enter = func(v, e): zt_events.append("enter:%s:%s" % [str(v.id), str(e)]),
		on_stay = func(v, e): zt_events.append("stay:%s:%s" % [str(v.id), str(e)]),
		on_exit = func(v, e): zt_events.append("exit:%s:%s" % [str(v.id), str(e)]),
	}
	var pos_of := func(e): return zt_pos[e]
	zt.poll(["e1"], pos_of, zt_cb)
	zt.poll(["e1"], pos_of, zt_cb)
	zt_pos["e1"] = Vector2(250.0, 250.0)
	zt.poll(["e1"], pos_of, zt_cb)
	zt.remove("b1")
	var rem_ok: bool = not zt.has("b1") and zt.size() == 1
	zt.clear()
	ok("ZoneTriggers circle/box geometry, stateful poll enter/stay/exit, remove/clear (%s)" % str(zt_events),
		geom_ok and rem_ok and zt.size() == 0 and zt_events == ["enter:c1:e1", "stay:c1:e1", "exit:c1:e1", "enter:b1:e1"])
	ok("no wire crash rules broken (%s)" % str(br.wire.dropped), br.wire.dropped.is_empty())
